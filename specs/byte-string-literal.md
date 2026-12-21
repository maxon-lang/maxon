---
feature: byte-string-literal
status: stable
keywords: [byte, string, literal, bytebuffer]
category: types
---

# Byte String Literal

## Documentation

A byte string literal uses the `b"..."` prefix to create a `ByteArray` (`Array with Byte`) directly from a string, without allocating a `String`. This is useful when working with raw bytes or APIs that expect byte arrays.

### Syntax

```text
let bytes = b"hello"           // ByteArray containing [104, 101, 108, 108, 111]
let empty = b""                // Empty ByteArray
let escaped = b"line\n"        // Supports escape sequences
```

The byte string literal supports the same escape sequences as regular string literals (`\n`, `\t`, `\\`, `\0`, etc.), including the `\xNN` hex escape (see the `hex-escape` spec) and the `\uNNNN` unicode escape.

### Non-ASCII characters and byte values

Unlike a regular string literal — where a source character is stored as its multi-byte UTF-8 encoding — a byte string literal is a raw byte sequence. A literal character (or a `\uNNNN` escape) whose codepoint is in the range `0x00`–`0xFF` (Latin-1) contributes exactly **one** byte equal to that codepoint. So `b"À"` (U+00C0) and `b"\xc0"` produce the identical single byte `0xC0` (192), and `b"é"` (U+00E9) produces the single byte `0xE9` (233).

```text
let a = b"À"        // one byte: [192]
let b = b"\xc0"     // one byte: [192] — identical to b"À"
```

A codepoint above `0xFF` cannot be represented as a single byte, so a literal character or `\uNNNN` escape that names one is rejected at compile time with **E1004**. Use a `\xNN` hex escape to embed a specific raw byte regardless of its Unicode interpretation.

### Use Cases

Byte string literals are particularly useful as map keys when the map uses `ByteArray` keys, avoiding the overhead of `String` construction and `toByteArray()` conversion:

```text
typealias KeywordMap = Map with (ByteArray, int)
let keywords = [b"if": 1, b"else": 2, b"while": 3]
```

### Methods

Byte string literals produce a standard `ByteArray`, so all `Array` methods are available:

```text
let data = b"hello"
data.count()       // 5
data.get(0)        // 104 (ASCII 'h')
```

### Identical to `String.toByteArray()`

A byte string literal has *exactly* the type `String.toByteArray()` returns — `ByteArray`, whose
element is the ranged `Byte` (`int(0 to u8.max)`). The two are therefore interchangeable in every
position, including when `let`-bound, and elements read out of one may be ordered-compared against
elements read out of the other.

### A literal is a writable array

A byte string literal is a fresh `ByteArray` each time it is evaluated, copied from its bytes in the executable's data, and
the program may write it: a `var` bound to a literal can be written (`push`, `set`, `remove`, `resize`, ...), and
passing the literal to a parameter its callee writes is the callee's own. `.clone()` of a literal, `ByteArray.create`
with `push`, and `"text".toByteArray()` build the same kind of array.

```text
var copy = b"hi".clone()       // a writable array of its own
copy.push(88)
```

### At module scope

A byte string literal is a constant, so it may initialize a module-scope `let`. Every reference to the constant reads
it, and a write goes to a copy: a constant pushed into a container, handed to a factory that keeps it, or appended to a
list leaves the constant as it was.

```text
let Keyword = b"critsplit"     // one ByteArray constant for the whole program
```

`let X = "lit".toByteArray()` is refused at module scope: an initializer of a module-level `let` calls nothing but a
literal factory, so write `let X = b"lit"`, or build the array where it is used.

### A raw newline ends the literal

A raw newline written inside `b"..."` ends the literal unterminated (`E1002`), as it does in a string literal. Write the
escape `\n` for the byte.

## Tests

<!-- test: byte-string-literal.basic -->

```maxon
function main() returns ExitCode
	let bytes = b"hello"
	return try bytes.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: byte-string-literal.empty -->

```maxon
function main() returns ExitCode
	let bytes = b""
	return try bytes.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: byte-string-literal.escape-sequences -->

```maxon
function main() returns ExitCode
	let bytes = b"a\nb"
	return try bytes.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: byte-string-literal.content -->

```maxon
function main() returns ExitCode
	let bytes = b"AB"
	let a = try bytes.get(0) otherwise 0
	let b = try bytes.get(1) otherwise 0
	print("{a} {b}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
65 66
```

<!-- test: byte-string-literal.map-key -->


```maxon
function main() returns ExitCode
	let m = [b"hello": 1, b"world": 2]
	let v1 = try m.get(b"hello") otherwise 0
	let v2 = try m.get(b"world") otherwise 0
	print("{v1} {v2}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: byte-string-literal.local-map -->

```maxon
function main() returns ExitCode
	let m = [b"hello": 1 as Count, b"world": 2 as Count]
	let v1 = try m.get(b"hello") otherwise 0
	let v2 = try m.get(b"world") otherwise 0
	print("{v1} {v2}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: byte-string-literal.local-map-struct -->

```maxon
typealias Integer = int(i64.min to i64.max)

type Info
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Info'

function main() returns ExitCode
	let m = [b"hello": Info.create(10), b"world": Info.create(20)]
	let v1 = try m.get(b"hello") otherwise Info.create(0)
	let v2 = try m.get(b"world") otherwise Info.create(0)
	print("{v1.value} {v2.value}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10 20
```

<!-- test: byte-string-literal.top-level-let -->

A byte string literal initializes a module-scope `let`, and the global is a `ByteArray`.
```maxon
let Keyword = b"critsplit"

function takes(b ByteArray) returns ExitCode
	return 0 if b.count() == 9 else 1
end 'takes'

function main() returns ExitCode
	return takes(Keyword)
end 'main'
```
```exitcode
0
```

<!-- test: byte-string-literal.local-var -->

A `var` holds a byte string literal and can be reassigned to another one.
```maxon
function main() returns ExitCode
	var Buffer = b""
	if Buffer.count() != 0 'notEmpty'
		return 1
	end 'notEmpty'
	Buffer = b"filled"
	return try Buffer.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: byte-string-literal.tobytearray-ordered-compare -->

A `let`-bound byte string literal has the same element type as `String.toByteArray()`, so bytes
read out of the two can be ordered-compared.
```maxon
function main() returns ExitCode
	let fromString = "9223372036854775807".toByteArray()
	let fromLiteral = b"9223372036854775807"
	let a = try fromString.get(0) otherwise panic("oob")
	let b = try fromLiteral.get(0) otherwise panic("oob")
	if a > b or a < b 'differ'
		return 1
	end 'differ'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: byte-string-literal.dead-global-not-leaked -->

A byte string global whose only reader is eliminated as dead code must not be allocated and
then left unreleased — dead-code elimination drops the literal along with the global it fed.
```maxon
public typealias Integer = int(i64.min to i64.max)

let Live = b"aa"

public let Dead = b"bbbb"

public function readDead() returns Integer
	return Dead.count()
end 'readDead'

function main() returns ExitCode
	return try Live.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: byte-string-literal.tobytearray-in-a-body -->

```maxon
function main() returns ExitCode
	let b = "critsplit".toByteArray()
	let first = try b.get(0) otherwise panic("oob")
	print("{first} {b.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99 9
```

<!-- test: byte-string-literal.error.tobytearray-global-is-refused -->

A global's initializer calls nothing, so a method call whose result is a record is refused there; the `ByteArray`
is built where it is used.
```maxon
let B = "critsplit".toByteArray()

function main() returns ExitCode
	let first = try B.get(0) otherwise panic("oob")
	print("{first} {B.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3220: <fragment>:2:9: the initializer of 'B' calls 'String.toByteArray': a raw value calls nothing but a static `create`-style function whose body is one `return Self{...}` of its parameters and constants, and a module-level or static `let` initializer calls nothing but such a function, `create` of an Array or a FixedArray and a case of a union, so write a literal, or build the value where it is used
```

<!-- test: byte-string-literal.tobytearray-local -->

A method call whose result is a record initializes a body's `let`: the `ByteArray` is built when `main` runs.
```maxon
function main() returns ExitCode
	let b = "critsplit".toByteArray()
	let first = try b.get(0) otherwise panic("oob")
	print("{first} {b.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99 9
```

<!-- test: byte-string-literal.field-access -->

```maxon
function main() returns ExitCode
	let len = b"test".count()
	return try len as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: byte-string-literal.try-literal-accessor -->

A throwing `.get()` applied directly to a byte-string literal, with no intermediate binding — the
`try` target parse must accept the byte-string literal exactly as it accepts an array literal, and the
literal's owned temp must drop on both the in-bounds and the caught out-of-bounds path.
```maxon
function main() returns ExitCode
	let ok = try b"AB".get(1) otherwise 0
	let oob = try b"AB".get(9) otherwise 200
	print("{ok} {oob}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
66 200
```

<!-- test: byte-string-literal.push-grows-off-rdata -->
The writable array is the `.clone()` of a literal, an array of its own. Pushing onto it grows it, the run reports no leak, and the grown array drops leak-free.
```maxon
function main() returns ExitCode
	var a = b"hi".clone()
	a.push(88)
	let g = try a.get(2) otherwise 0
	print("{a.count()} {g}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 88
```

<!-- test: byte-string-literal.latin1-char -->

```maxon
function main() returns ExitCode
	let bytes = b"À"
	let b0 = try bytes.get(0) otherwise 0
	print("{bytes.count()} {b0}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 192
```

<!-- test: byte-string-literal.latin1-two -->

```maxon
function main() returns ExitCode
	let bytes = b"Àé"
	let b0 = try bytes.get(0) otherwise 0
	let b1 = try bytes.get(1) otherwise 0
	print("{bytes.count()} {b0} {b1}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 192 233
```

<!-- test: byte-string-literal.latin1-hex-equivalent -->

```maxon
function main() returns ExitCode
	let literal = b"À"
	let hex = b"\xc0"
	let a = try literal.get(0) otherwise 0
	let b = try hex.get(0) otherwise 1
	if a == b 'equal'
		print("{a}")
		return 0
	end 'equal'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
192
```

<!-- test: byte-string-literal.latin1-mixed -->

```maxon
function main() returns ExitCode
	let bytes = b"AÀB"
	let b0 = try bytes.get(0) otherwise 0
	let b1 = try bytes.get(1) otherwise 0
	let b2 = try bytes.get(2) otherwise 0
	print("{bytes.count()} {b0} {b1} {b2}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 65 192 66
```

<!-- test: byte-string-literal.set-detaches-from-rdata -->
An in-place `set` on the `.clone()` of a byte-string literal writes that array, and the other elements survive the write.
```maxon
function main() returns ExitCode
	var a = b"hi".clone()
	try a.set(0, value: 88) otherwise panic("test invariant: index 0 is in bounds")
	let v = try a.get(0) otherwise 0
	let w = try a.get(1) otherwise 0
	print("{v} {w} {a.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
88 105 2
```

<!-- test: byte-string-literal.clear-detaches-from-rdata -->
`clear` on the `.clone()` of a literal empties it. The cleared array must remain a usable, writable array: the push below lands in it.
```maxon
function main() returns ExitCode
	var a = b"hey".clone()
	a.clear()
	a.push(65)
	let z = a.get(0)
	print("{a.count()} {z}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 65
```

<!-- test: byte-string-literal.remove-detaches-from-rdata -->
`remove` shifts the tail down one slot, an in-place write, so it runs on the `.clone()`. The removed element is read out and the survivors are compacted.
```maxon
function main() returns ExitCode
	var a = b"hey".clone()
	let r = try a.remove(0) otherwise panic("test invariant: index 0 is in bounds")
	let f = try a.get(0) otherwise 0
	print("{r} {a.count()} {f}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
104 2 101
```

<!-- test: byte-string-literal.pop-detaches-from-rdata -->
`pop` takes the last element out of the `.clone()`, and the rest of the array is as it was.
```maxon
function main() returns ExitCode
	var a = b"yo".clone()
	let p = try a.pop() otherwise panic("test invariant: a two-element array is not empty")
	let f = try a.get(0) otherwise 0
	print("{p} {a.count()} {f}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
111 1 121
```

<!-- test: byte-string-literal.detach-happens-once -->
Two writes and a grow on one clone land in the same array: the three earlier bytes are carried forward by the grow, and the leak check reports nothing.
```maxon
function main() returns ExitCode
	var a = b"abc".clone()
	try a.set(0, value: 88) otherwise panic("test invariant: index 0 is in bounds")
	try a.set(2, value: 90) otherwise panic("test invariant: index 2 is in bounds")
	a.push(89)
	let v0 = a.get(0)
	let v1 = try a.get(1) otherwise 0
	let v2 = try a.get(2) otherwise 0
	let v3 = try a.get(3) otherwise 0
	print("{v0} {v1} {v2} {v3} {a.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
88 98 90 89 4
```

<!-- test: byte-string-literal.detached-literal-drops-clean -->
Five clone-and-drop rounds: each clone is written and read, and a clone that were not freed would leak and fail the leak check. The element of a `b"…"` literal is a `Byte`, so the `Integer` that is set into it is converted with `try … as Byte`.
```maxon
function detachAndRead(n Integer) returns Integer
	var a = b"hi".clone()
	try a.set(0, value: try n as Byte otherwise panic("out of range")) otherwise panic("test invariant: index 0 is in bounds")
	return try a.get(0) otherwise 0
end 'detachAndRead'

function main() returns ExitCode
	var total = 0 as Integer
	var i = 0 as Integer
	while i < 5 'round'
		total = try total + detachAndRead(i) otherwise panic("out of range")
		i = i + 1
	end 'round'
	print("{total}")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
10
```

<!-- test: byte-string-literal.untouched-literal-drops-clean -->
A literal that is only read: three rounds bind it, read its first byte and drop it, and nothing leaks.
```maxon
function main() returns ExitCode
	var total = 0 as Count
	var i = 0 as Count
	while i < 3 'round'
		let a = b"hi"
		let v = try a.get(0) otherwise 0
		total = try total + (v as Count) otherwise panic("out of range")
		i = i + 1
	end 'round'
	print("{total}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
312
```

<!-- test: byte-string-literal.empty-literal-detaches -->
The clone of `b""` has no writable in-place mutator (`set`, `remove` and `pop` all throw on an empty array), so the writes are reached through the grow: `resize` publishes two zero-filled slots that the `set`s below then write.
```maxon
function main() returns ExitCode
	var a = b"".clone()
	a.resize(2)
	try a.set(0, value: 65) otherwise panic("test invariant: index 0 is in bounds")
	try a.set(1, value: 66) otherwise panic("test invariant: index 1 is in bounds")
	let v0 = try a.get(0) otherwise 0
	let v1 = try a.get(1) otherwise 0
	print("{a.count()} {v0} {v1}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 65 66
```

<!-- test: byte-string-literal.constant-pushed-into-a-container-leaves-the-constant-as-it-was -->
A module-scope constant pushed into a container is stored as a copy of its own: the element is borrowed when read, so a write goes to a clone of it, and the constant keeps its nine bytes. Prints `10 9 99`.
```maxon
typealias ByteArrayArray = Array with ByteArray

let Keyword = b"critsplit"

function main() returns ExitCode
	var a = ByteArrayArray.create(0)
	a.push(Keyword)
	var e = a.get(0).clone()
	e.push(88)
	let k = try Keyword.get(0) otherwise 0
	print("{e.count()} {Keyword.count()} {k}")
	return 0
end 'main'
```
```stdout
10 9 99
```
```exitcode
0
```

<!-- test: byte-string-literal.constant-handed-to-a-factory-that-keeps-it-leaves-the-constant-as-it-was -->
The other durable sink: a field of a record a factory builds. `Holder.create` keeps a clone of its argument in the field, so the writes through `h.b` land in the record's own array and the constant is as it was. Prints `10 9 99`.
```maxon
let Keyword = b"critsplit"

type Holder
	export var b as ByteArray

	static function create(b ByteArray) returns Self
		return Self{b: b.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create(Keyword)
	h.b.push(88)
	let k = try Keyword.get(0) otherwise 0
	print("{h.b.count()} {Keyword.count()} {k}")
	return 0
end 'main'
```
```stdout
10 9 99
```
```exitcode
0
```

<!-- test: byte-string-literal.constant-appended-to-a-list-leaves-the-constant-as-it-was -->
A constant appended to a `List` of `ByteArray`: the element taken back out is owned, so pushing to it changes that array alone, and the constant keeps its nine bytes. Prints `10 9 99`.
```maxon
typealias ByteArrayList = List with ByteArray

let Keyword = b"critsplit"

function main() returns ExitCode
	var l = ByteArrayList.create()
	l.append(Keyword)
	var e = try l.removeFirst() otherwise panic("test invariant: the list holds one element")
	e.push(88)
	let k = try Keyword.get(0) otherwise 0
	print("{e.count()} {Keyword.count()} {k}")
	return 0
end 'main'
```
```stdout
10 9 99
```
```exitcode
0
```

<!-- test: byte-string-literal.a-var-bound-to-a-literal-is-writable -->
A `var` bound to a literal is writable: the push grows a buffer of its own, as the push onto the `.clone()` of a literal does. Returns `3`, the two bytes of `hi` and the one pushed.
```maxon
function main() returns ExitCode
	var a = b"hi"
	a.push(88)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: error.byte-string-literal.negative-resize-is-refused -->

A NEGATIVE `resize` is the one mutator that could write outside its buffer entirely. With the
`__ManagedMemory` guard stubbed out, `resize(-2)` on the clone of a byte-string literal takes a private
buffer at the head of the grow, the growth check is then satisfied (`3 >= -2`) so nothing reallocates, and
the shrink zeroes from `buffer + n·element_size` — two bytes BELOW the freshly allocated private buffer —
over the allocation header. Then the process exits 0, the leak gate stays green, `capacity()` reads 3 and
`count()` publishes -2.

⚠ **TWO REFUSALS STAND IN FRONT OF THAT, AND THE OUTER ONE IS THE ONE THAT FIRES.** `Array.resize` takes
an `ElementIndex`, declared `int(0 to i64.max)`, so a negative is refused at the DOOR — a literal at compile
time, as below, and a laundered one at the callee-entry guard (exit **1**, not 73). The buffer-level abort
is unreachable from any spelling a program can write. It is kept deliberately, as defence in depth: it
is the layer that would still be there if a future caller reached `__managed_memory` without passing through
`Array`, and this line is why nothing can redden it.
```maxon
function main() returns ExitCode
	var a = b"hey".clone()
	a.resize(-2)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/byte-string-literal/error.byte-string-literal.negative-resize-is-refused.maxon:4:4: Value -2 is outside the range of 'ElementIndex' (int(0 to 18446744073709551615))
```

<!-- test: byte-string-literal.laundered-negative-resize-panics-at-the-door -->
The laundered twin: the conversion to an `ElementIndex` refuses it at run time, and its `otherwise panic` handler runs, before any `resize` is reached.
```maxon
typealias Signed = int(i64.min to i64.max)

function launder(n Signed) returns Signed
	return n
end 'launder'

function main() returns ExitCode
	var a = b"hey".clone()
	let n = try launder(-2) as ElementIndex otherwise panic("out of range")
	a.resize(n)
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at byte-string-literal.laundered-negative-resize-panics-at-the-door.test:10: out of range
Stack trace:
  in main
  in mrt_start
```

<!-- test: byte-string-literal.error.a-raw-newline-in-the-body-ends-the-literal-unterminated -->
A raw newline written inside `b"..."` ends the literal unterminated, as in a string literal: the three-line literal below is refused at the first line it spans. The escape `\n` spells the byte.
```maxon
let Spanning = b"a
b
c"

function main() returns ExitCode
	let first = try Spanning.get(0) otherwise panic("get(0)")
	let nl = try Spanning.get(1) otherwise panic("get(1)")
	let last = try Spanning.get(4) otherwise panic("get(4)")
	print("count={Spanning.count()} first={first} nl={nl} last={last}")
	return 0
end 'main'
```
```maxoncstderr
error E1002: <fragment>:2:16: Unterminated string literal
```

