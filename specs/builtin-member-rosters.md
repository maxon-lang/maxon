---
feature: builtin-member-rosters
status: experimental
keywords: [character, roster, diagnostics, unsupported, members]
category: language
---

# A builtin type's member roster is COMPUTED from what the compiler serves

## Documentation

Every builtin type the compiler carries methods for — `String`, `Character`, `StringIndex`, `Array`,
`__ManagedMemory`, `__ManagedMemoryCursor` — refuses an unknown member with a sentence that names the members it *does*
serve. The list is computed: the names that a call on the type finds a method for, built in or the library's, that the
calling module can name, the views of the type that the module's tier reads, and `clone`, which every receiver is served.
So no refusal offers a member that another refuses, and nothing that is served is left out.

A member that maxon serves and this compiler does not is never in the list: it is a row of the table of members not
provided (`maxon-bin/ast/builtins_functions.tsv`), whose refusal says why and what to write instead.

`String`'s half is pinned in `specs/stdlib-only-string-methods.md`: its roster names `addressableBytes`
and `byteAtOrPanic`, two real methods, so the case that names them lives beside the visibility
rule they are refused under.
`StringIndex`'s is pinned by `string-index.md`'s `error.a-string-index-has-two-methods`.

`Character`'s is pinned here.

⚠ The member the case names has to be one **NEITHER SIDE SUPPLIES**, and that is not a free choice: with
`stdlib/Character.maxon` listed, the corpus fall-through serves every member the corpus declares, so a name
like `codepoint` (`stdlib/Character.maxon:123`) is RESOLVED rather than refused — which is the listing
working, not the roster failing. `isUpperCase` is declared by neither the roster nor the corpus, so it still
reaches the refusal this case is about.

## Tests

<!-- test: error.unknown-character-method-gets-the-roster -->
### An unknown `Character` member is answered with the roster of what is served
```maxon
function main() returns ExitCode
	let s = "hi"
	var n = 0 as ExitCode
	for c in s 'eachCharacter'
		n = n + c.isUpperCase()
	end 'eachCharacter'
	return n
end 'main'
```
```maxoncstderr
error E2015: specs/builtin-member-rosters/error.unknown-character-method-gets-the-roster.maxon:6:13: Unsupported: `String` member 'isUpperCase' — the compiler provides addressableBytes/byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hasSingleByteGraphemes/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```
```Maxoncstderr:x64-linux
error E2015: specs/builtin-member-rosters/error.unknown-character-method-gets-the-roster.maxon:6:13: Unsupported: `String` member 'isUpperCase' — the compiler provides byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```

<!-- test: error.a-buffer-member-this-compiler-does-not-provide-says-what-to-write -->
<!-- tier: stdlib -->
### A buffer member that maxon provides and this compiler does not is refused with what to write instead
The buffer's raw operations that an array operation replaces here (`docs/DIFFERENCES.md`, raw memory) are refused as
`E2015`, each in the words of its row of the members that are not provided: why, and the call to write instead.
```maxon
typealias ByteMemory = __ManagedMemory with Byte

function writesByte(mutates mm ByteMemory)
	mm.setByte(0, value: 7)
end 'writesByte'

function fills(mutates mm ByteMemory)
	mm.fill(0, count: 4, value: 7)
end 'fills'

function slidesDown(mutates mm ByteMemory)
	mm.shiftLeft(1, count: 2)
end 'slidesDown'

function slidesUp(mutates mm ByteMemory)
	mm.shiftRight(0, count: 2)
end 'slidesUp'

function pointsAtBytes(mm ByteMemory)
	_ = mm.toCString()
end 'pointsAtBytes'

function makesCharacter(mm ByteMemory)
	_ = mm.makeCharFromBytes(0, length: 1)
end 'makesCharacter'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/builtin-member-rosters/error.a-buffer-member-this-compiler-does-not-provide-says-what-to-write.maxon:5:5: Unsupported: `__ManagedMemory` member 'setByte' is not provided: it writes a buffer under another type than its element's; write the element with 'set(index, value:)'
error E2015: specs/builtin-member-rosters/error.a-buffer-member-this-compiler-does-not-provide-says-what-to-write.maxon:9:5: Unsupported: `__ManagedMemory` member 'fill' is not provided: it is maxon's window write under 'refill' and 'growFilled', which are built in here and take one length; refill the array with 'refill(n, value:)' or 'growFilled(n, value:)'
error E2015: specs/builtin-member-rosters/error.a-buffer-member-this-compiler-does-not-provide-says-what-to-write.maxon:13:5: Unsupported: `__ManagedMemory` member 'shiftLeft' is not provided: it slides the elements of a buffer, which an array's 'remove(at:)' does here; remove the element with the array's 'remove(at:)'
error E2015: specs/builtin-member-rosters/error.a-buffer-member-this-compiler-does-not-provide-says-what-to-write.maxon:17:5: Unsupported: `__ManagedMemory` member 'shiftRight' is not provided: it slides the elements of a buffer, which an array's 'insert(at:, value:)' does here; insert the element with the array's 'insert(at:, value:)'
error E2015: specs/builtin-member-rosters/error.a-buffer-member-this-compiler-does-not-provide-says-what-to-write.maxon:21:9: Unsupported: `__ManagedMemory` member 'toCString' is not provided: it hands out a pointer into a buffer's bytes; take the String's 'cstr()'
error E2015: specs/builtin-member-rosters/error.a-buffer-member-this-compiler-does-not-provide-says-what-to-write.maxon:25:9: Unsupported: `__ManagedMemory` member 'makeCharFromBytes' is not provided: it makes a character of a buffer's bytes; use 'String.fromCString' or a String's characters
```

<!-- test: error.a-buffer-roster-offers-no-member-that-is-refused -->
<!-- tier: stdlib -->
### The roster a buffer refusal prints is what the buffer is served
`byteAt` stays in it, since a buffer of bytes is read by byte; `setByte`, `fill`, `toCString`, `makeCharFromBytes`,
`shiftRight` and `shiftLeft` are refused by their own rows and so are never offered. `clone`, which every receiver is
served, is offered.
```maxon
typealias ByteMemory = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteMemory.create(4, elementSize: 1) otherwise return 1
	mm.push(7)
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/builtin-member-rosters/error.a-buffer-roster-offers-no-member-that-is-refused.maxon:6:5: Unsupported: `__ManagedMemory` member 'push' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: a-buffer-is-cloned-though-maxon-lists-no-clone-on-its-surface -->
<!-- tier: stdlib -->
### A buffer's `clone` is served, and the roster says so
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	_ = mm.clone()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-buffer-of-another-element-than-a-byte-is-not-read-by-byte -->
<!-- tier: stdlib -->
### `byteAt` of a buffer whose element is not a byte is refused in the words of its row
```maxon
typealias Small = int(0 to 100)

typealias SmallMemory = __ManagedMemory with Small

function main() returns ExitCode
	let mm = try SmallMemory.create(4, elementSize: 1) otherwise return 1
	let b = try mm.byteAt(0) otherwise return 2
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/builtin-member-rosters/error.a-buffer-of-another-element-than-a-byte-is-not-read-by-byte.maxon:8:17: Unsupported: `__ManagedMemory` member 'byteAt' is not provided: only a buffer of bytes is read by byte; read the element with 'get(index)'
```

<!-- test: error.a-buffer-has-one-static-and-createcursor-is-no-static -->
<!-- tier: stdlib -->
### The buffer's static is `create`, and the refusal of another offers only it
```maxon
function main() returns ExitCode
	let mm = __ManagedMemory.createCursor()
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/builtin-member-rosters/error.a-buffer-has-one-static-and-createcursor-is-no-static.maxon:3:27: `__ManagedMemory` static 'createCursor' — the compiler provides `create(capacity, elementSize)`; `createCursor` is an INSTANCE method, so write it on a receiver
```

<!-- test: error.a-buffer-static-this-compiler-does-not-provide-says-what-to-write -->
<!-- tier: stdlib -->
### A static of the buffer that maxon provides and this compiler does not is refused with what to write instead
```maxon
function main() returns ExitCode
	let mm = __ManagedMemory.fromCString("a".cstr())
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/builtin-member-rosters/error.a-buffer-static-this-compiler-does-not-provide-says-what-to-write.maxon:3:27: `__ManagedMemory` static 'fromCString' is not provided: it makes a buffer over the bytes of a NUL-terminated pointer; copy the bytes with 'String.fromCString'
```

<!-- test: error.a-string-has-no-append -->
### `append` of a String is refused with the interpolation that replaces it
```maxon
function main() returns ExitCode
	var s = "a"
	s.append("b")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/builtin-member-rosters/error.a-string-has-no-append.maxon:4:4: Unsupported: `String` member 'append' is not provided: a String is built by interpolation; write 's = "{s}{x}"'
```

<!-- test: error.a-character-member-it-lacks-is-answered-with-what-it-is-served -->
### A `Character` member it lacks is answered with the members it is served
```maxon
function main() returns ExitCode
	let c = 'a'
	return c.isUpperCase()
end 'main'
```
```maxoncstderr
error E2015: specs/builtin-member-rosters/error.a-character-member-it-lacks-is-answered-with-what-it-is-served.maxon:4:11: Unsupported: `Character` member 'isUpperCase' — the compiler provides advanceBy/asciiValue/byteLength/bytes/clone/codepoint/codepoints/compare/equals/hash; that list IS the surface, so nothing else is served here
```

<!-- test: error.an-array-roster-names-what-the-library-gives-it -->
### An array member it lacks is answered with the members the library gives it, and no view
The roster is what a call on the array finds, so `swapRemove` and the elementwise methods are in it, and `managed`, which only a library tier reads, is not.
```maxon
typealias Small = int(0 to 100)

typealias Smalls = Array with Small

function main() returns ExitCode
	var a = Smalls.create(0)
	a.frobnicate()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/builtin-member-rosters/error.an-array-roster-names-what-the-library-gives-it.maxon:8:4: Unsupported: `Array` member 'frobnicate' — the compiler provides append/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: error.an-array-roster-names-managed-to-the-library-tiers -->
<!-- tier: stdlib -->
### An array member it lacks is answered with the members that include its view in a library tier
```maxon
typealias Small = int(0 to 100)

typealias Smalls = Array with Small

function main() returns ExitCode
	var a = Smalls.create(0)
	a.frobnicate()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/builtin-member-rosters/error.an-array-roster-names-managed-to-the-library-tiers.maxon:8:4: Unsupported: `Array` member 'frobnicate' — the compiler provides append/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/managed/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: error.a-roster-names-the-librarys-array-with-its-module-beside-the-programs-own -->
A program that declares a type of its own named `Array` writes the library's with its module, so a refusal that names the library's
`Array` names it `stdlib.Array`, never a bare `Array` that the author's own type answers to.

```maxon
typealias Int = int(i64.min to i64.max)

type Array
	export var n as Int
end 'Array'

typealias Ints = stdlib.Array with Int

function main() returns ExitCode
	var xs = Ints.create(0)
	xs.frobnicate()
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:12:5: Unsupported: `stdlib.Array` member 'frobnicate' — the compiler provides append/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: error.a-buffer-member-roster-leaves-out-the-members-its-rows-refuse -->
<!-- tier: stdlib -->
### The members a buffer's refusal offers are the ones it serves, none that a row of unprovided members refuses
```maxon
typealias Bytes = Array with Byte

function main() returns ExitCode
	var arr = Bytes.create(0)
	var mm = arr.managed
	mm.nosuch(0, 1)
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/builtin-member-rosters/error.a-buffer-member-roster-leaves-out-the-members-its-rows-refuse.maxon:7:5: Unsupported: `__ManagedMemory` member 'nosuch' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.a-buffer-static-roster-spells-the-declared-parameters -->
<!-- tier: stdlib -->
### The statics a buffer's refusal offers are spelled from the table that declares them
```maxon
function main() returns ExitCode
	let mm = __ManagedMemory.nosuch(1, 1)
	return 0
end 'main'
```
```maxoncstderr
error E2073: specs/builtin-member-rosters/error.a-buffer-static-roster-spells-the-declared-parameters.maxon:3:27: `__ManagedMemory` static 'nosuch' — the compiler provides `create(capacity, elementSize)`; `createCursor` is an INSTANCE method, so write it on a receiver
```

<!-- test: error.a-program-declaring-its-own-string-is-told-the-bare-name-is-the-compilers -->
### A program's own `String` does not make `String.create` its static: the refusal says so
```maxon
type String
	export var value as ExitCode

	static function create(value ExitCode) returns Self
		return Self{value: value}
	end 'create'
end 'String'

function main() returns ExitCode
	let mine = String.create(3)
	return mine.value
end 'main'
```
```maxoncstderr
error E2073: specs/builtin-member-rosters/error.a-program-declaring-its-own-string-is-told-the-bare-name-is-the-compilers.maxon:11:20: 'stdlib.String' has no static method named 'create' — the compiler owns that type name, so the bare name means the compiler's type even where this module declares a type of that name, and a static of the compiler's type can only come from an `extension` of it
```
