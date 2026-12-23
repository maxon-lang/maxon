---
feature: string-views
status: experimental
keywords: [string, bytes, toByteArray, codepoints, utf16, clone, isEmpty, replaceFirst, from]
category: types
---

# String views, copies and the one `String` static

## Documentation

Three `String` methods hand back a LAZY VIEW of what the receiver holds, three hand back a COPY, and one
`String` static builds a `String` out of one:

```text
bytes()       returns ByteView
codepoints()  returns CodepointView
utf16()       returns UTF16View

toByteArray() returns ByteArray
clone()       returns String
isEmpty()     returns bool
replaceFirst(old String, with String) returns String

String.from(bytes ByteArray) returns String
```

Four properties are what these tests pin, and each is a decision rather than an accident:

- **THE THREE VIEWS ARE LAZY.** A view holds the `String` itself and reads one unit per step. `.count()` and
  `for u in <view>` answer what a materialized array would, which is what the cases below pin, but a view is
  **not** an `Array`.
- **`bytes()` AND `toByteArray()` ARE TWO ANSWERS, DISTINGUISHED BY LAZINESS AND BY NOTHING ELSE.** `bytes()` is
  a view over the receiver's bytes and `toByteArray()` is a COPY, so the array outlives the receiver's growth.
- **A copy is INDEPENDENT.** `clone()` is a second string with its own bytes, and `replaceFirst`'s two no-op
  cases, an empty needle and a needle that is absent, answer with a clone for the same reason.
  `toByteArray()` makes the same promise about its array, and `clone-outlives-a-growing-source` is the shape
  that would catch either breaking it.
- **`String.from` COPIES the array's bytes** rather than sharing them, and takes a `ByteArray`: an array of
  another element type, or a user alias over `Byte`, is refused at the argument.

The UTF-16 helpers (`utf16DecodeSurrogates` and its predicates) are the library's own functions in
`stdlib/text/json`, so the cases that call them are staged in that module. `Codepoint` is the library's ranged
alias `int(0 to 1114111)`, and a program may declare a type of its own under that name.

## Tests

<!-- test: codepoints-and-utf16-are-different-lengths -->
### A supplementary codepoint is ONE codepoint and TWO UTF-16 code units
The one string where all four counts differ, which is what tells a real UTF-16 encode from a
codepoint list wearing its name: `A😀B` is 3 graphemes, 3 codepoints, 4 code units and 6 bytes.
```maxon
function main() returns ExitCode
	let s = "A😀B"
	print("{s.count()} {s.codepoints().count()} {s.utf16().count()} {s.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3 4 6
```

<!-- test: utf16-encodes-a-surrogate-pair-in-order -->
### The lead surrogate precedes the trail, and the walk resumes past the whole sequence
A four-byte UTF-8 sequence pushes TWO code units and then advances the source cursor by four — so a
character after the emoji still lands in the right place.
```maxon
function main() returns ExitCode
	let s = "😀A"
	for u in s.utf16() 'each'
		print("{u},")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
55357,56832,65,
```

<!-- test: empty-string-views-are-empty -->
### Every view of an empty string is empty, and every copy of one is empty
The zero-length walk of each of the three materializers, plus the two copies, in one program: a loop
whose bound is `0` must push nothing, and a fresh record of zero bytes must still be a valid String.
```maxon
function main() returns ExitCode
	let e = ""
	let copy = e.clone()
	let replaced = e.replaceFirst("x", with: "y")
	print("{e.isEmpty()} {e.toByteArray().count()} {e.codepoints().count()} {e.utf16().count()} {copy.byteLength()} {replaced.byteLength()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true 0 0 0 0 0
```

<!-- test: replacefirst-replaces-only-the-first -->
### `replaceFirst` leaves every later occurrence alone
```maxon
function main() returns ExitCode
	let s = "aXbXc"
	print("{s.replaceFirst("X", with: "--")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a--bXc
```

<!-- test: replacefirst-no-match-and-empty-needle-clone -->
### Both no-op cases answer with an independent copy, not with the receiver
An empty needle matches at every position and an absent needle at none; both mean "nothing to do", and
both must hand back a String the caller may own and drop without touching the receiver's bytes.
```maxon
function main() returns ExitCode
	var s = "aXbXc"
	let empty = s.replaceFirst("", with: "Q")
	let missing = s.replaceFirst("zz", with: "Q")
	s = "{s}!"
	print("{empty} {missing} {s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
aXbXc aXbXc aXbXc!
```

<!-- test: from-round-trips-non-ascii-bytes -->
### `String.from` rebuilds a multi-byte string from its own bytes
The bytes go out through `toByteArray()` and back in through `String.from`, and the result must be
EQUAL to the source and carry its grapheme count — which is the ASCII classification being computed
from the bytes rather than assumed.
```maxon
function main() returns ExitCode
	let src = "中文字"
	let back = String.from(src.toByteArray())
	print("{back} {back.count()} {back.byteLength()} {back == src}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
中文字 3 9 true
```

<!-- test: clone-outlives-a-growing-source -->
### A clone of a heap String survives its source growing
`append` may reallocate the receiver's buffer, so a clone that VIEWED it would read freed memory. The
string is long enough to be heap-backed, which is the only case where the difference is observable.
```maxon
function main() returns ExitCode
	var a = "HELLOWORLDLONGENOUGH"
	let c = a.clone()
	a = "{a}TAIL"
	print("{a} {c}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
HELLOWORLDLONGENOUGHTAIL HELLOWORLDLONGENOUGH
```

<!-- test: error.from-rejects-a-non-byte-array -->
### `String.from`'s argument must be a `ByteArray`
An `Array with integer` strides EIGHT bytes per element, so reading it as bytes would hand back every
eighth byte of a slot's worth of padding, a silent wrong answer, and it is refused at the argument instead.

**The sentence is the ordinary parameter check's.** `String.from(bytes ByteArray)` has no door of its own: its
argument answers to the check every other call's argument answers to, and the refusal is anchored at the call.

**The array is built and not written as a `[...]`, and the difference is this case's subject.** The refusal is
about a STRIDE, and a bare literal has no stride of its own to be wrong about: it is built at the element type of
the slot receiving it, as a bare `3` is built at a `Count` parameter. So `String.from([1, 2, 3])` lays down three
BYTES and is the case below; what this one refuses is a value that already IS an eight-byte-strided array and
says so by its type.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(1)
	let s = String.from(a)
	return s.byteLength()
end 'main'
```
```maxoncstderr
error E3005: specs/string-views/error.from-rejects-a-non-byte-array.maxon:9:17: argument type mismatch for 'bytes': expected 'ByteArray', got 'IntArray'
```

<!-- test: from-takes-a-bare-literal -->
### …and a bare `[…]` written at that parameter IS an `Array with Byte`
The elements are laid down one byte apart because the parameter is what states their type, so `byteLength`
counts the three bytes the source wrote rather than the twenty-four an inferred `Array with integer` would
have occupied.
```maxon
function main() returns ExitCode
	let s = String.from([1, 2, 3])
	return try s.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: error.from-rejects-a-string -->
### …and it is the ELEMENT TYPE that is checked, not merely "some container"
```maxon
function main() returns ExitCode
	let s = String.from("abc")
	return s.byteLength()
end 'main'
```
```maxoncstderr
error E3005: <fragment>:3:17: argument type mismatch for 'bytes': expected 'ByteArray', got 'String'
```

<!-- test: error.string-unknown-static-is-named-where-it-is-written -->
### An unknown `String` static is named where it is written
`fromOwnedBytes` is deliberately not exported by the library ("take these bytes and trust me about them" is not
a promise the library can let arbitrary code make), and there is no `String.from(codepoints)`.

**The case name says what the body checks, not how many statics there are**: an unknown static is refused
**at its own span**, where the author wrote it, and the sentence names both the type and the member. It names no
roster, because `String`'s statics are whatever the library declares plus whatever an `extension String` adds.
```maxon
function main() returns ExitCode
	let s = String.create()
	return s.byteLength()
end 'main'
```
```maxoncstderr
error E2073: <fragment>:3:17: 'String' has no static method named 'create' — the compiler owns that type name, so a static of its own can only come from the module that declares it or from an `extension` of it, and no declaration of that name exists
```

<!-- test: a-program-may-declare-its-own-codepoint-type -->
### A declaration may bind `Codepoint` to a nominal identity of its own
`Codepoint` is the library's ranged alias (`stdlib/text/character`), and the program's module is its own namespace, so a `type Codepoint` of the program is a second type under the name and captures nothing of the library's: `codepoints()` still hands back the library's codepoints, and the program's `Codepoint` is its own record.
```maxon
typealias Integer = int(i64.min to i64.max)

type Codepoint
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Codepoint'

function main() returns ExitCode
	let mine = Codepoint.create(42)
	let library = "A😀".codepoints().count()
	print("{mine.value} {library}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42 2
```

<!-- test: error.a-literal-counter-past-a-stdlib-parameters-alias-is-refused -->
### A loop counter between two literals is refused at a stdlib parameter its range overruns, naming the alias
A counter whose bounds are both literals is plain, and its range `[start, end]` is checked at each use the way a literal is. `Strconv.quoteRune(rune Codepoint)` is handed a counter that is `1,000,000,000`, outside `Codepoint` (`int(0 to 1114111)`), so the call is the compile-time E3005 and the message names the parameter's alias.
```maxon
function main() returns ExitCode
	var quoted = ""
	for i in 1000000000 to 1000000000 'once'
		quoted = Strconv.quoteRune(i)
	end 'once'
	return 7 if quoted.count() > 1 else 9
end 'main'
```
```maxoncstderr
error E3005: <fragment>:5:20: Value 1000000000 is outside the range of 'Codepoint' (int(0 to 1114111)) — 'Codepoint' does not hold every value of 'int(1000000000 to 1000000000)': cast it with 'as Codepoint', which fails or converts a value outside 'Codepoint', or give it a type that 'Codepoint' holds
```

<!-- test: error.a-sum-of-two-codepoints-handed-to-a-stdlib-parameter-is-refused -->
### A sum of two `Codepoint`s is refused at a stdlib parameter of that alias
The sum of two `Codepoint`s may be above the largest one, so it cannot be handed to `Strconv.quoteRune(rune Codepoint)` unproven: the call is refused at compile time (E3057). The cast that makes `near` a `Codepoint` is spelled with `try ... otherwise panic`, so the sum is the one statement refused.
```maxon
function main() returns ExitCode
	let near = try (CommandLine.args().count() + 1114109) as Codepoint otherwise panic("out of range")
	let quoted = Strconv.quoteRune(near + near)
	return 7 if quoted.count() > 1 else 9
end 'main'
```
```maxoncstderr
error E3057: <fragment>:4:38: the result of '+' may be above the maximum of Codepoint, 1114111; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: truncated-sequences-stop-at-the-buffer-end -->
### A lead byte may not promise more bytes than the buffer holds
`String.from(bytes)` is the FIRST door arbitrary bytes reach the UTF-8 decoders through: every earlier
producer of a `String` is well-formed by construction (a literal is validated, a slice is
grapheme-aligned, `replace`/`split` rebuild from valid pieces). A truncated lead could therefore make a
decoder read the byte PAST the allocation, and answer rather than fault, which is the worst version: at
the end of a slab the same read crosses a page.

**A sequence the buffer cannot complete decodes as its own lead byte and advances ONE**, so no read
leaves the buffer. The last row is the well-formed control: it must be untouched. `codepoints()` and `utf16()`
follow the same rule, and one pinned output holds for both.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteSeq = Array with Byte

function show(label String, bytes ByteSeq)
	let s = String.from(bytes as ByteArray)
	var cps = ""
	for c in s.codepoints() 'eachCp'
		cps = "{cps}{c},"
	end 'eachCp'
	var units = ""
	for u in s.utf16() 'eachUnit'
		units = "{units}{u},"
	end 'eachUnit'
	print("{label} len={s.byteLength()} count={s.count()} cps=[{cps}] utf16=[{units}]\n")
end 'show'

function main() returns ExitCode
	show("lead2-alone", bytes: b"\xC3")
	show("lead3-one-continuation", bytes: b"\xE4\xB8")
	show("lead4-two-continuations", bytes: b"\xF0\x9F\x98")
	show("well-formed-3byte", bytes: b"\xE4\xB8\xAD")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
lead2-alone len=1 count=1 cps=[195,] utf16=[195,]
lead3-one-continuation len=2 count=2 cps=[228,184,] utf16=[228,184,]
lead4-two-continuations len=3 count=2 cps=[240,2008,] utf16=[240,2008,]
well-formed-3byte len=3 count=1 cps=[20013,] utf16=[20013,]
```

<!-- test: utf16-decode-refuses-two-non-surrogates -->
<!-- tier: stdlib/text/json -->
### `utf16DecodeSurrogates` refuses two code units that are not surrogates
The pair arithmetic over two non-surrogates is **-56613888**, a number outside `Codepoint`'s range. The helper
checks `utf16IsValidSurrogatePair` first and panics naming the two units, so no call hands back a value that is
not the pair's codepoint.
```maxon
function main() returns ExitCode
	let cp = utf16DecodeSurrogates(0, low: 0)
	print("{cp}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at utf16.maxon:31: utf16DecodeSurrogates: 0 and 0 are not a lead surrogate followed by a trail surrogate
Stack trace:
  in stdlib.text.json::utf16DecodeSurrogates
  in export::main
```

<!-- test: utf16-decode-refuses-a-lead-followed-by-a-lead -->
<!-- tier: stdlib/text/json -->
### A lead surrogate followed by another lead surrogate is not a pair
Both units are surrogates, so only the lead/trail split refuses it: the pair arithmetic over `(55296, low: 55296)`
is U+FC00 (64512), a valid-looking codepoint belonging to neither unit.
```maxon
function main() returns ExitCode
	let cp = utf16DecodeSurrogates(55296, low: 55296)
	print("{cp}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at utf16.maxon:31: utf16DecodeSurrogates: 55296 and 55296 are not a lead surrogate followed by a trail surrogate
Stack trace:
  in stdlib.text.json::utf16DecodeSurrogates
  in export::main
```

<!-- test: utf16-decode-refuses-a-lead-followed-by-a-non-surrogate -->
<!-- tier: stdlib/text/json -->
### A lead surrogate followed by a unit below the trail range is not a pair
The pair arithmetic over `(55296, low: 46080)` is 55296, a codepoint inside the surrogate block, which no `Character` can hold.
```maxon
function main() returns ExitCode
	let cp = utf16DecodeSurrogates(55296, low: 46080)
	print("{cp}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at utf16.maxon:31: utf16DecodeSurrogates: 55296 and 46080 are not a lead surrogate followed by a trail surrogate
Stack trace:
  in stdlib.text.json::utf16DecodeSurrogates
  in export::main
```

<!-- test: utf16-decode-refuses-a-pair-in-the-wrong-order -->
<!-- tier: stdlib/text/json -->
### A trail surrogate followed by a lead surrogate is not a pair
`(56320, low: 55296)` is both units in the wrong places; the pair arithmetic over it is U+10FC00 (1113088).
```maxon
function main() returns ExitCode
	let cp = utf16DecodeSurrogates(56320, low: 55296)
	print("{cp}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at utf16.maxon:31: utf16DecodeSurrogates: 56320 and 55296 are not a lead surrogate followed by a trail surrogate
Stack trace:
  in stdlib.text.json::utf16DecodeSurrogates
  in export::main
```

<!-- test: utf16-decode-accepts-the-first-and-last-pair -->
<!-- tier: stdlib/text/json -->
### The first and last pairs decode to the ends of the supplementary planes
The refusal leaves the whole valid range alone.
```maxon
function main() returns ExitCode
	print("{utf16DecodeSurrogates(55296, low: 56320)}\n")
	print("{utf16DecodeSurrogates(56319, low: 57343)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
65536
1114111
```

<!-- test: ranged-codepoint-alias-stays-legal -->
### A RANGED `typealias Codepoint` is legal
A program may declare a ranged alias under the name `Codepoint`, as it may over `ExitCode`: a value cast to it
flows to `main`'s return as that alias, and there is nothing to refuse. `a-program-may-declare-its-own-codepoint-type`
is the other legal declaration, a `type` of the program's own under the name.
```maxon
typealias Codepoint = int(0 to 1114111)

function main() returns ExitCode
	let c = 128512 as Codepoint
	return c - 128512
end 'main'
```
```exitcode
0
```

<!-- test: a-byte-read-back-through-a-literal-is-still-a-byte -->
### An element read out of an `Array with Byte` rebuilds an `Array with Byte`
An array literal takes its element type from its first element, so an element that `get` hands back as a bare
`int` would make `[b.get(0), ...]` an eight-byte-strided `Array with integer`, and the byte array could not be
rebuilt from its own elements. `String.from` is what makes the stride observable.
```maxon
function main() returns ExitCode
	let src = b"Hi!"
	let x = try src.get(0) otherwise 0
	let y = try src.get(1) otherwise 0
	let z = try src.get(2) otherwise 0
	print("{String.from([x, y, z])}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
Hi!
```

<!-- test: a-user-ranged-alias-element-keeps-its-name -->
### The same rule for a USER-declared ranged alias
An element read out of an `OctetArray` keeps the name `Octet`, so a literal `[x, y]` of such elements is an
`OctetArray` and not an eight-byte-strided `Array with integer`.

**The assertion is the parameter type, not `String.from`.** `String.from` cannot be asked, because `Octet` is a
different type from `Byte` and `OctetArray` a different instance from `ByteArray`: see
`error.from-refuses-a-user-ranged-byte-alias` below. A `readBack(bytes OctetArray)` parameter admits an argument
whose element kept the name `Octet` and refuses an `Array with integer`, and reading the two elements back
THROUGH that parameter proves the stride as well as the name. It prints `177`.
```maxon
typealias Octet = int(0 to u8.max)

typealias OctetArray = Array with Octet

typealias OctetSum = int(0 to 510)

function readBack(bytes OctetArray) returns OctetSum
	let p = try bytes.get(0) otherwise 0
	let q = try bytes.get(1) otherwise 0
	return p + q
end 'readBack'

function main() returns ExitCode
	var a = OctetArray.create(0)
	a.push(72)
	a.push(105)
	let x = a.get(0)
	let y = a.get(1)
	print("{readBack([x, y])}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
177
```

<!-- test: error.from-refuses-a-user-ranged-byte-alias -->
### `String.from` takes a `ByteArray`, and a user's own byte alias is not one
`Octet` is declared over `Byte`'s exact range and still names a different type, so `Array with Octet` is a
different instance from `Array with Byte` and neither a pushed `OctetArray` nor a literal of its elements
reaches `String.from(bytes ByteArray)`. A rebrand cannot cross instances and no door converts an array
element-wise, so there is no cast that makes this program legal.

⇒ **What a user must do instead: build the array as a `ByteArray` — stdlib's own alias, not a user alias
over `Byte`** (the two cases below). `error.from-rejects-a-non-byte-array` is the same parameter check
refusing a different instance for a different reason (an eight-byte stride).
```maxon
typealias Octet = int(0 to u8.max)

typealias OctetArray = Array with Octet

function main() returns ExitCode
	var a = OctetArray.create(0)
	a.push(72)
	a.push(105)
	let x = try a.get(0) otherwise 0
	let y = try a.get(1) otherwise 0
	let pushed = String.from(a)
	let literal = String.from([x, y])
	print("pushed={pushed} literal={literal} len={pushed.byteLength()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/string-views/error.from-refuses-a-user-ranged-byte-alias.maxon:12:22: argument type mismatch for 'bytes': expected 'ByteArray', got 'OctetArray'
error E3005: specs/string-views/error.from-refuses-a-user-ranged-byte-alias.maxon:13:29: argument type mismatch for 'value': expected 'Byte', got 'Octet' — cast the argument with 'as Byte'
```

<!-- test: from-admits-a-byte-array-by-both-routes -->
### The legal program: the array is a `ByteArray`
A pushed `ByteArray` and a literal of its elements both reach `String.from`, and both keep the one-byte
stride: `Hi`, two bytes.
```maxon
function main() returns ExitCode
	var a = ByteArray.create(0)
	a.push(72)
	a.push(105)
	let x = a.get(0)
	let y = a.get(1)
	let pushed = String.from(a)
	let literal = String.from([x, y])
	print("pushed={pushed} literal={literal} len={pushed.byteLength()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
pushed=Hi literal=Hi len=2
```

<!-- test: error.from-refuses-a-user-alias-over-byte -->
### A user alias over `Byte` is the same instance but a different BRAND
`Bytes = Array with Byte` names the instance `ByteArray` names, and is still refused: two aliases of one
instance are two brands, and a brand fits only its own slot. Declaring over `Byte` is not enough; the
array must be a `ByteArray`.
```maxon
typealias Bytes = Array with Byte

function main() returns ExitCode
	var a = Bytes.create(0)
	a.push(72)
	a.push(105)
	let pushed = String.from(a)
	print("pushed={pushed} len={pushed.byteLength()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:8:22: argument type mismatch for 'bytes': expected 'ByteArray', got 'Bytes'
```
