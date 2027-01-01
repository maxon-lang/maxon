---
feature: managed-memory-builtin
status: selfhosted
keywords: [managed_memory, builtin, slab, allocator, memory]
category: memory-safety
---

# `__ManagedMemory` builtin

End-to-end tests for the `__ManagedMemory with T` buffer and its method dispatch: a buffer has an element type,
named by an alias, and the cases exercise its methods (`create`, `length`, `capacity`, `setLength`, `get`, `set`,
`grow`, `append`, `slice`, `clear`) plus the throw-on-bounds-error path through `try ... otherwise`.

`__ManagedMemory` is library-tier: only a source file under `stdlib/` or `runtime/` may name it (E3185
anywhere else), so every case here compiles in the library tier (`<!-- tier: stdlib -->`).

## Tests

<!-- test: create-and-length -->
<!-- tier: stdlib -->
`create(4, elementSize: 8)` on a `__ManagedMemory with FullRangeInt` allocates a struct with capacity at
least 4 and length 0. We verify both fields read back through the `length()` and
`capacity()` getters (which lower to inline `loadIndirect` ops). Small requests
hold their elements inline in the record's own slab slot and report ALL the
size-class slack as spare capacity, so `capacity()` may exceed the requested
count — the invariant is `capacity >= requested`, not exact equality.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	let mm = try Words.create(4, elementSize: 8) otherwise return 1
	if mm.length() != 0 'badLen'
		return 2
	end 'badLen'
	if mm.capacity() < 4 'badCap'
		return 3
	end 'badCap'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: set-and-get -->
<!-- tier: stdlib -->
After `setLength(3)` we set three values and read them back; all three must
match. Exercises both the `set` and `get` runtime helpers' word path
(elementSize=8).
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try Words.create(3, elementSize: 8) otherwise return 1
	mm.setLength(3)
	try mm.set(0, value: 11) otherwise return 3
	try mm.set(1, value: 22) otherwise return 3
	try mm.set(2, value: 33) otherwise return 3
	let a = try mm.get(0) otherwise return 4
	let b = try mm.get(1) otherwise return 4
	let c = try mm.get(2) otherwise return 4
	if a != 11 'badA'
		return 5
	end 'badA'
	if b != 22 'badB'
		return 6
	end 'badB'
	if c != 33 'badC'
		return 7
	end 'badC'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: setlength-then-get -->
<!-- tier: stdlib -->
`create(8) + setLength(3)` makes length 3 while capacity stays at least 8 (the
small-array inline path may report more than the requested count as spare
capacity). After three sets, length and capacity are independently observable.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try Words.create(8, elementSize: 8) otherwise return 1
	mm.setLength(3)
	try mm.set(0, value: 100) otherwise return 3
	try mm.set(1, value: 200) otherwise return 3
	try mm.set(2, value: 300) otherwise return 3
	if mm.length() != 3 'badLen'
		return 4
	end 'badLen'
	if mm.capacity() < 8 'badCap'
		return 5
	end 'badCap'
	let v = try mm.get(2) otherwise return 6
	if v != 300 'badVal'
		return 7
	end 'badVal'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: grow -->
<!-- tier: stdlib -->
`grow(8)` raises capacity from 2 to 8. Values written before the grow must still be
readable through the (potentially relocated) buffer.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try Words.create(2, elementSize: 8) otherwise return 1
	mm.setLength(2)
	try mm.set(0, value: 77) otherwise return 3
	try mm.set(1, value: 88) otherwise return 3
	mm.grow(8)
	if mm.capacity() != 8 'badCap'
		return 5
	end 'badCap'
	let a = try mm.get(0) otherwise return 6
	let b = try mm.get(1) otherwise return 6
	if a != 77 'badA'
		return 7
	end 'badA'
	if b != 88 'badB'
		return 8
	end 'badB'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: append -->
<!-- tier: stdlib -->
Appending another `__ManagedMemory` concatenates its bytes onto the end of the
receiver. Length grows by `other.length`, capacity grows automatically if
needed.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var a = try Words.create(4, elementSize: 8) otherwise return 1
	a.setLength(2)
	try a.set(0, value: 1) otherwise return 3
	try a.set(1, value: 2) otherwise return 3
	var b = try Words.create(4, elementSize: 8) otherwise return 4
	b.setLength(2)
	try b.set(0, value: 3) otherwise return 6
	try b.set(1, value: 4) otherwise return 6
	a.append(b)
	if a.length() != 4 'badLen'
		return 8
	end 'badLen'
	let v0 = try a.get(0) otherwise return 9
	let v1 = try a.get(1) otherwise return 9
	let v2 = try a.get(2) otherwise return 9
	let v3 = try a.get(3) otherwise return 9
	if v0 != 1 'badV0'
		return 10
	end 'badV0'
	if v1 != 2 'badV1'
		return 11
	end 'badV1'
	if v2 != 3 'badV2'
		return 12
	end 'badV2'
	if v3 != 4 'badV3'
		return 13
	end 'badV3'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slice -->
<!-- tier: stdlib -->
`slice(1, endIndex: 4)` produces a fresh `__ManagedMemory` of length 3 (and
capacity 3), holding a copy of indices 1..3 of the source.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try Words.create(5, elementSize: 8) otherwise return 1
	mm.setLength(5)
	try mm.set(0, value: 10) otherwise return 3
	try mm.set(1, value: 20) otherwise return 3
	try mm.set(2, value: 30) otherwise return 3
	try mm.set(3, value: 40) otherwise return 3
	try mm.set(4, value: 50) otherwise return 3
	let s = try mm.slice(1, endIndex: 4) otherwise return 4
	if s.length() != 3 'badLen'
		return 5
	end 'badLen'
	let v0 = try s.get(0) otherwise return 6
	let v1 = try s.get(1) otherwise return 6
	let v2 = try s.get(2) otherwise return 6
	if v0 != 20 'badV0'
		return 7
	end 'badV0'
	if v1 != 30 'badV1'
		return 8
	end 'badV1'
	if v2 != 40 'badV2'
		return 9
	end 'badV2'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: byte-at-reads-back-each-byte-a-byte-buffer-was-given -->
<!-- tier: stdlib -->
Each byte of a byte buffer is independently addressable: `set` writes one byte and `byteAt` reads it back, whichever
index it is at.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteBuffer.create(8, elementSize: 1) otherwise return 1
	mm.setLength(8)
	try mm.set(0, 11) otherwise return 3
	try mm.set(1, 22) otherwise return 3
	try mm.set(7, 99) otherwise return 3
	let a = try mm.byteAt(0) otherwise return 4
	let b = try mm.byteAt(1) otherwise return 4
	let z = try mm.byteAt(7) otherwise return 4
	if a != 11 'badA'
		return 5
	end 'badA'
	if b != 22 'badB'
		return 6
	end 'badB'
	if z != 99 'badZ'
		return 7
	end 'badZ'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: clear -->
<!-- tier: stdlib -->
`clear()` sets length to 0 without touching capacity. After clear, `length()`
must read 0 and `capacity()` must still report the original allocated capacity
(at least the requested count — the inline path reports the full size-class slack).
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try Words.create(4, elementSize: 8) otherwise return 1
	mm.setLength(3)
	try mm.set(0, value: 42) otherwise return 3
	try mm.set(1, value: 43) otherwise return 3
	try mm.set(2, value: 44) otherwise return 3
	mm.clear()
	if mm.length() != 0 'badLen'
		return 4
	end 'badLen'
	if mm.capacity() < 4 'badCap'
		return 5
	end 'badCap'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: out-of-bounds-get -->
<!-- tier: stdlib -->
`get(99)` on a length-1 `__ManagedMemory` triggers the index-out-of-bounds
error path. The `try ... otherwise` branch must execute and the function
must return 0; a `get` that answered would reach the checks after it and return 5 or 6.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try Words.create(2, elementSize: 8) otherwise return 1
	mm.setLength(1)
	try mm.set(0, value: 7) otherwise return 3
	let got = try mm.get(99) otherwise return 0
	if got == 7 'unchanged'
		return 5
	end 'unchanged'
	return 6
end 'main'
```
```exitcode
0
```

<!-- test: out-of-bounds-set -->
<!-- tier: stdlib -->
`set(99, value: 0)` on a length-1 `__ManagedMemory` triggers the OOB path.
The `try ... otherwise return 0` branch executes; the trailing return must not
fire.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try Words.create(2, elementSize: 8) otherwise return 1
	mm.setLength(1)
	try mm.set(99, value: 42) otherwise return 0
	return 5
end 'main'
```
```exitcode
0
```

<!-- test: slice-out-of-bounds -->
<!-- tier: stdlib -->
`slice(0, endIndex: 99)` triggers the slice-out-of-bounds error path (error
2). The `otherwise return 0` branch must execute.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try Words.create(4, elementSize: 8) otherwise return 1
	mm.setLength(2)
	_ = try mm.slice(0, endIndex: 99) otherwise return 0
	return 5
end 'main'
```
```exitcode
0
```

<!-- test: a-typed-managed-memory-buffer-binds-to-a-var -->
<!-- tier: stdlib -->
A buffer created through an alias of `__ManagedMemory with T` binds to a `var` with no cast, as the bare
builtin does.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var w = try Words.create(2, elementSize: 8) otherwise return 1
	w.setLength(2)
	try w.set(1, value: 7) otherwise return 3
	let v = try w.get(1) otherwise return 4
	print("{v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: create-takes-the-stride-that-element-size-gives -->
<!-- tier: stdlib -->
`elementSize()` is the bytes from one element to the next in the buffer, and `create(n, elementSize:)` takes that
number for the same element: one byte for a `bool` and for a `Byte`, a `String`'s two words,
the words of both `Point`s for a `Segment`, which is held in place, and a word for a `Named`, which is held by its
address.
```maxon
typealias Byte = int(0 to u8.max)

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer
	export var z as Integer
end 'Point'

type Segment
	export var head as Point
	export var tail as Point
end 'Segment'

type Named
	export var name as String
	export var id as Integer
end 'Named'

typealias Flags = Array with bool

typealias FlagMemory = __ManagedMemory with bool

typealias Names = Array with String

typealias NameMemory = __ManagedMemory with String

typealias Octets = Array with Byte

typealias OctetMemory = __ManagedMemory with Byte

typealias Segments = Array with Segment

typealias SegmentMemory = __ManagedMemory with Segment

typealias NamedList = Array with Named

typealias NamedMemory = __ManagedMemory with Named

function main() returns ExitCode
	let flags = Flags.create(0)
	let flagSize = try flags.managed.elementSize() as Count otherwise panic("a stride below 0")
	print("bool {flagSize}\n")
	let flagRoom = try FlagMemory.create(2, elementSize: flagSize) otherwise return 1

	let names = Names.create(0)
	let nameSize = try names.managed.elementSize() as Count otherwise panic("a stride below 0")
	print("String {nameSize}\n")
	let nameRoom = try NameMemory.create(2, elementSize: nameSize) otherwise return 2

	let octets = Octets.create(0)
	let octetSize = try octets.managed.elementSize() as Count otherwise panic("a stride below 0")
	print("Byte {octetSize}\n")
	let octetRoom = try OctetMemory.create(2, elementSize: octetSize) otherwise return 3

	let segments = Segments.create(0)
	let segmentSize = try segments.managed.elementSize() as Count otherwise panic("a stride below 0")
	print("Segment {segmentSize}\n")
	let segmentRoom = try SegmentMemory.create(2, elementSize: segmentSize) otherwise return 4

	let named = NamedList.create(0)
	let namedSize = try named.managed.elementSize() as Count otherwise panic("a stride below 0")
	print("Named {namedSize}\n")
	let namedRoom = try NamedMemory.create(2, elementSize: namedSize) otherwise return 5

	print("{flagRoom.capacity()} {nameRoom.capacity()} {octetRoom.capacity()} {segmentRoom.capacity()} {namedRoom.capacity()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bool 1
String 16
Byte 1
Segment 48
Named 8
2 2 2 2 2
```

<!-- test: an-element-takes-the-bytes-that-hold-its-value -->
<!-- tier: stdlib -->
A buffer strides by the bytes of its element: a number by those of its range, a union by those of the value it is held as, a record held in place by its parts with their padding, and a String by 16.
```maxon
typealias Byte8 = int(0 to 255)

typealias Signed8 = int(-128 to 127)

typealias Half = int(0 to 65535)

typealias SignedHalf = int(-32768 to 32767)

typealias Word32 = int(0 to u32.max)

typealias Signed32 = int(i32.min to i32.max)

typealias Unsigned = int(0 to u64.max)

typealias Wide = int(i64.min to i64.max)

typealias Spared = int(0 to 254)

typealias Signed8s = Array with Signed8

typealias Bytes8 = Array with Byte8

typealias Halves = Array with Half

typealias SignedHalves = Array with SignedHalf

typealias Words = Array with Word32

typealias SignedWords = Array with Signed32

typealias Unsigneds = Array with Unsigned

typealias Wides = Array with Wide

typealias Flags = Array with bool

union SparedByte
	some(value Spared)
	none
end 'SparedByte'

union FullByte
	some(value Byte8)
	none
end 'FullByte'

union FullHalf
	some(value Half)
	none
end 'FullHalf'

type Padded
	export var a as Byte8
	export var b as Word32
	export var c as Byte8
end 'Padded'

type Close
	export var a as Byte8
	export var b as Half
	export var c as Byte8
end 'Close'

typealias SparedBytes = Array with SparedByte

// lint: accept W3001, the stride measures a full byte plus the empty case
typealias FullBytes = Array with FullByte

// lint: accept W3001, the stride measures a full halfword plus the empty case
typealias FullHalves = Array with FullHalf

typealias PaddedRecords = Array with Padded

typealias CloseRecords = Array with Close

typealias Texts = Array with String

function main() returns ExitCode
	print("{Bytes8.create(1).managed.elementSize()} {Signed8s.create(1).managed.elementSize()} {Halves.create(1).managed.elementSize()} {SignedHalves.create(1).managed.elementSize()} ")
	print("{Words.create(1).managed.elementSize()} {SignedWords.create(1).managed.elementSize()} {Unsigneds.create(1).managed.elementSize()} {Wides.create(1).managed.elementSize()}\n")
	print("{Flags.create(1).managed.elementSize()} {SparedBytes.create(0).managed.elementSize()} {FullBytes.create(0).managed.elementSize()} {FullHalves.create(0).managed.elementSize()} ")
	print("{PaddedRecords.create(0).managed.elementSize()} {CloseRecords.create(0).managed.elementSize()} {Texts.create(0).managed.elementSize()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1 2 2 4 4 8 8
1 1 2 4 12 6 16
```
