---
feature: stdlib-only-string-methods
status: experimental
keywords: [string, stdlib, visibility, module, addressableBytes, byteAtOrPanic, setByte]
category: language
---

# Stdlib-only String methods

## Documentation

Three of `String`'s methods belong to the library tier alone, and are not `public`:
`addressableBytes()`, which hands out a copy of the string's UTF-8 bytes as a buffer for the library's byte walkers;
`setByte(index, value:)`, the only one that WRITES; and `hasSingleByteGraphemes()`, which reports a private field
of the record. None is part of the language a user program may write, and for a program none of them exists: a call of
one is refused as a call of a member `String` does not have (`E2015`), and the roster that refusal names leaves them out.

The byte operations a program may use are `byteLength()`, `byteAt(index)`, `byteAtOrPanic(index)` and
`sliceBytes`, which are public for every program: `byteAtOrPanic` is `byteAt` under the name Maxon's library
calls it. User code that wants a string's bytes as a buffer uses `toByteArray()`, which COPIES, so nothing it is
handed can alias the string.

The `String` members that the compiler itself serves are `hash`, `equals` and `compare`. An unknown member is
refused by naming that roster (`E2015`): the roster lists only what the compiler serves, never what a `String`
HAS, and every other member is served by the library. `startsWith("x")`, `toLower()`, `byteLength()` and
`isEmpty()` all work; `string-methods-ascii`, `string-type` and `string-type-2` pin their answers.

## Tests

<!-- test: error.addressable-bytes-is-stdlib-only -->
```maxon
function main() returns ExitCode
	_ = "abc".addressableBytes()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/stdlib-only-string-methods/error.addressable-bytes-is-stdlib-only.maxon:3:12: Unsupported: `String` member 'addressableBytes' — the compiler provides byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```

<!-- test: byte-at-or-panic-is-served-to-every-program -->
`byteAtOrPanic` is a public byte read: `"abc"` holds `a` (97) at index 0.
```maxon
function main() returns ExitCode
	return "abc".byteAtOrPanic(0)
end 'main'
```
```exitcode
97
```

<!-- test: byte-at-is-served-to-every-program -->
`byteAt` is a public byte read too: `"abc"` holds `b` (98) at index 1. The index is in range for the literal, so
the call cannot fail and needs no `try`.
```maxon
function main() returns ExitCode
	return "abc".byteAt(1)
end 'main'
```
```exitcode
98
```

<!-- test: error.has-single-byte-graphemes-is-stdlib-only -->
```maxon
function main() returns ExitCode
	if "abc".hasSingleByteGraphemes() 'flagged'
		return 1
	end 'flagged'
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/stdlib-only-string-methods/error.has-single-byte-graphemes-is-stdlib-only.maxon:3:11: Unsupported: `String` member 'hasSingleByteGraphemes' — the compiler provides byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```

<!-- test: error.set-byte-is-stdlib-only -->
The one of the three that WRITES. Its refusal matters most: reading a private byte is a privacy question,
writing one is a MUTATION through a receiver the caller may only have borrowed. The receiver here is a `let`,
so the visibility is what refuses it first.
```maxon
function main() returns ExitCode
	let s = "abc"
	try s.setByte(0, value: 65) otherwise 'oob'
		return 1
	end 'oob'
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/stdlib-only-string-methods/error.set-byte-is-stdlib-only.maxon:4:8: Unsupported: `String` member 'setByte' — the compiler provides byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```

<!-- test: error.addressable-bytes-on-a-string-variable-is-stdlib-only -->
```maxon
function main() returns ExitCode
	let s = "abc"
	let t = s.trim()
	_ = t.addressableBytes()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/stdlib-only-string-methods/error.addressable-bytes-on-a-string-variable-is-stdlib-only.maxon:5:8: Unsupported: `String` member 'addressableBytes' — the compiler provides byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/splitOn/startIndex/startsWith/toByteArray/toLower/toString/toUpper/trim/trimEnd/trimStart/utf16; that list IS the surface, so nothing else is served here
```

A NEAR MISS of one of the three — `addressableByte` for `addressableBytes` — is answered as the name itself is:
both are off the roster, and nobody is told they lack permission for a method they cannot have.

<!-- test: unknown-string-method-still-gets-the-roster -->
```maxon
function main() returns ExitCode
	return "abc".addressableByte()
end 'main'
```
```maxoncstderr
error E2015: <fragment>:3:15: Unsupported: `String` member 'addressableByte' — the compiler provides addressableBytes/byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hasSingleByteGraphemes/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```
```Maxoncstderr:x64-linux
error E2015: specs/stdlib-only-string-methods/unknown-string-method-still-gets-the-roster.maxon:3:15: Unsupported: `String` member 'addressableByte' — the compiler provides byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```

The roster is the same sentence for every unknown member, whichever name was written.

<!-- test: error.unknown-string-method-roster-leaves-out-the-stdlib-only-members -->
```maxon
function main() returns ExitCode
	return "abc".frobnicate()
end 'main'
```
```maxoncstderr
error E2015: <fragment>:3:15: Unsupported: `String` member 'frobnicate' — the compiler provides addressableBytes/byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hasSingleByteGraphemes/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```
```Maxoncstderr:x64-linux
error E2015: specs/stdlib-only-string-methods/error.unknown-string-method-roster-leaves-out-the-stdlib-only-members.maxon:3:15: Unsupported: `String` member 'frobnicate' — the compiler provides byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```
