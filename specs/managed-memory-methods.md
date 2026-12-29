---
feature: managed-memory-methods
status: stable
keywords: [managed-memory, methods, builtin, buffer, setlength, shrink, leak]
category: dev
---

# __ManagedMemory Methods

## Documentation

`__ManagedMemory` is a compiler builtin type providing heap-backed buffer storage. It has instance methods for element access, mutation, and buffer management, as well as static methods for creation. All element-access and mutation methods perform runtime bounds checking and throw on invalid access.

`__ManagedMemory`, `__ManagedMemoryCursor`, a value's `.managed` buffer, `cstring` and `String.cstr()` are library-tier: only a source file under `stdlib/` or `runtime/` may name them (E3185 anywhere else). Every case below that reaches the buffer compiles in the library tier (`<!-- tier: stdlib -->`); the cases without the marker pin the `Array` surface over it.

### Instance Methods

A buffer is made for one element type, `__ManagedMemory with T`, and has these members:

- `length()` returns int
- `capacity()` returns int
- `elementSize()` returns int — the size of one element in bytes
- `setLength(n)` — set the element count, as an array's `resize` does. Growing exposes zeroed slots, so an element type with no zero value (a `String`, a struct) is refused (E3106). Shrinking (n < current length) vacates the dropped slots [n, length): each managed element is released (so a shrink never leaks) and the slot is then erased.
- `get(index)` returns Element — fails unless 0 <= index < length
- `set(index, value)` — fails unless 0 <= index < length; a managed element that is refused is released
- `grow(newCapacity)` — reserves capacity and changes nothing a program sees
- `clear()` — releases every element and sets the length to 0, keeping the capacity
- `remove(index)` returns Element — removes the element at `index`, shifting the rest left (fails unless 0 <= index < length)
- `swap(i, j:)` — exchanges the elements at `i` and `j` (fails unless both are below the length)
- `byteAt(index)` returns Byte — of a buffer of bytes only, and fails unless 0 <= index < length; a buffer of managed elements is refused, because its bytes are addresses (E3110), and a buffer of any other element is refused
- `append(other)` — append another buffer's elements in place
- `slice(start, end)` returns a buffer holding a copy of the elements (fails if end > length or start > end)
- `createCursor()` returns a cursor over the elements, with `current()`, `index()`, `advance()`, `retreat()`, `seek(index)` and `peek(ahead)`

Any other member of an array, and any member that is not on this list, is refused with the list (E2015).

### Static Methods

- `__ManagedMemory.create(capacity, elementSize:)` returns a buffer of the element type its declaration or its use gives it; one that neither gives is refused (E3162)

## Tests

<!-- test: array-via-methods -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	arr.push(40)
	arr.push(50)
	return try arr.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: array-get-set -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	arr.set(1, value: 99)
	let v = arr.get(1)
	return try v as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: array-slice -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	arr.push(40)
	arr.push(50)
	let sliced = arr.slice(1, endIndex: 4)
	return try sliced.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: array-insert-remove -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(10)
	arr.push(30)
	arr.insert(1, value: 20)
	let removed = arr.remove(0)
	return try removed + (arr.count() as Int) otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: string-operations -->
```maxon
function main() returns ExitCode
	let s = "hello world"
	return try s.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: string-append -->
```maxon
function main() returns ExitCode
	var s = "hello"
	s = "{s} world"
	return try s.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: empty-bstring-push -->
An empty byte string is immutable image data, so the pushes go to its `.clone()`.
```maxon
function main() returns ExitCode
	var v = b"".clone()
	v.push(7)
	v.push(8)
	return try v.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: empty-string-bytes-push -->
```maxon
function main() returns ExitCode
	let s = ""
	var v = s.toByteArray()
	v.push(65)
	return try v.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: array-literal -->
```maxon
function main() returns ExitCode
	let arr = [10, 20, 30, 40]
	let v = try arr.get(2) otherwise 'err'
		return 0
	end 'err'
	return v
end 'main'
```
```exitcode
30
```

<!-- test: array-growth -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	var i = 0 as Int
	while i < 100 'fill'
		arr.push(i)
		i = i + 1
	end 'fill'
	return try arr.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
100
```

### Bounds checking

<!-- test: bounds-get-oob -->
<!-- tier: stdlib -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	arr.push(2)
	arr.push(3)
	arr.push(4)
	let v = try arr.managed.get(10) otherwise 42
	return try v as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: bounds-set-oob -->
<!-- tier: stdlib -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	arr.push(2)
	arr.push(3)
	arr.push(4)
	try arr.managed.set(10, 99) otherwise 'oob'
		return 7
	end 'oob'
	return 0
end 'main'
```
```exitcode
7
```

<!-- test: set-length-above-the-capacity-grows-the-buffer -->
<!-- tier: stdlib -->

`setLength` is the array's `resize`: asked for more than the capacity it grows the buffer, so it neither fails nor
leaves the length unchanged.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	arr.managed.setLength(100)
	if arr.managed.length() == 100 'grown'
		return 7
	end 'grown'
	return 0
end 'main'
```
```exitcode
7
```

<!-- test: bounds-byte-oob -->
<!-- tier: stdlib -->

`byteAt` of a byte buffer past its length fails, and the `otherwise` value is used.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1 as Byte)
	arr.push(2 as Byte)
	let b = try arr.managed.byteAt(100) otherwise 7
	return b as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: bounds-slice-oob -->
<!-- tier: stdlib -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	arr.push(2)
	arr.push(3)
	arr.push(4)
	let sliced = try arr.managed.slice(0, 10) otherwise 'oob'
		return 7
	end 'oob'
	return try sliced.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: bounds-valid-operations -->
<!-- tier: stdlib -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.managed.grow(8)
	arr.managed.setLength(4)
	try arr.managed.set(0, 10) otherwise panic("set OOB")
	try arr.managed.set(1, 20) otherwise panic("set OOB")
	try arr.managed.set(2, 30) otherwise panic("set OOB")
	try arr.managed.set(3, 40) otherwise panic("set OOB")
	let v0 = try arr.managed.get(0) otherwise panic("get OOB")
	let v1 = try arr.managed.get(1) otherwise panic("get OOB")
	let v2 = try arr.managed.get(2) otherwise panic("get OOB")
	let v3 = try arr.managed.get(3) otherwise panic("get OOB")
	let sum = try v0 + v1 + v2 + v3 otherwise panic("out of range")
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
100
```

<!-- test: error.a-negative-constant-index-into-the-managed-buffer-is-refused -->
<!-- tier: stdlib -->

A negative constant index is refused where it is written, whatever the receiver: the index type holds no negative value.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	let arr = IntArray.create(0)
	arr.push(1)
	arr.push(2)
	arr.push(3)
	arr.push(4)
	let v = try arr.managed.get(-1) otherwise 7
	return v as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:26: Value -1 is outside the range of 'ElementIndex' (int(0 to 18446744073709551615))
```

### Shrinking frees dropped elements

Shrinking a buffer of managed elements (via `setLength`/`Array.resize` to a smaller
length) must release the elements leaving the live range, or they leak. Every test
below runs under the leak gate (no compiler stderr expected → leak-checked), so a
dropped element that is not freed fails the test.

<!-- test: shrink-managed-elements-no-leak -->
Push three heap strings, then `resize(1)`. The two dropped strings must be freed.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("first heap string long enough to require an allocation")
	xs.push("second heap string long enough to require an allocation")
	xs.push("third heap string long enough to require an allocation")
	xs.truncate(1)
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: shrink-struct-elements-no-leak -->
Elements are structs carrying a heap `String` field; shrinking must cascade the
teardown into each dropped struct's field.
```maxon
type Box
	var payload as String

	static function create(payload String) returns Self
		return Self{payload: payload.clone()}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function main() returns ExitCode
	var boxes = BoxArray.create(0)
	boxes.push(Box.create("box one with a heap string payload long enough"))
	boxes.push(Box.create("box two with a heap string payload long enough"))
	boxes.push(Box.create("box three with a heap string payload long enough"))
	boxes.push(Box.create("box four with a heap string payload long enough"))
	boxes.truncate(2)
	return try boxes.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: shrink-to-zero-no-leak -->
Shrinking all the way to zero frees every element (equivalent to `clear`).
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("only string payload long enough to need a heap allocation")
	xs.push("other string payload long enough to need a heap allocation")
	xs.truncate(0)
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: shrink-then-regrow-empty-slots -->
After shrinking and regrowing over the same slots, the regrown slots read as empty
(the stale, already-freed pointers must not reappear). Pushing a fresh element after
the regrow must not double-free or leak.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("first string payload long enough to need a heap allocation")
	xs.push("second string payload long enough to need a heap allocation")
	xs.push("third string payload long enough to need a heap allocation")
	xs.truncate(1)
	xs.push("replacement payload long enough to need a heap allocation here")
	let v = try xs.get(1) otherwise ""
	return try v.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
62
```

### Regrowing exposes zeroed slots

Growing the length of a buffer or an array exposes zeroed slots, whether they are fresh capacity or slots the array
used before and gave up, because every operation that vacates a slot (`clear`, `remove`, `pop` and a shrinking
`setLength`) erases it. An element type with no zero value, such as a `String` or a struct, is never grown: `resize`
and `setLength` refuse it (E3106), so a slot of such an element is never exposed empty.

The tests below vacate a slot of a scalar element and grow back over it.

<!-- test: clear-then-resize-scalar-reads-zeros -->
`clear()` then `resize()` back over the SAME slots. Every slot must read 0, not the
value it held before the clear.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var a = IntArray.create(0)
	var i = 0 as Count
	while i < 8 'fill'
		a.push(77)
		i = i + 1
	end 'fill'
	a.clear()
	a.resize(8)
	var stale = 0 as Count
	var j = 0 as Count
	while j < 8 'read'
		let v = try a.get(j) otherwise -1
		print("{v}\n")
		if v != 0 'garbage'
			stale = try stale + 1 otherwise panic("out of range")
		end 'garbage'
		j = j + 1
	end 'read'
	return try stale as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
0
0
0
0
0
0
0
0
```

<!-- test: remove-then-resize-scalar-reads-zero -->
`remove()` shifts the tail down, which leaves the old last slot holding a stale
duplicate of the element now one position lower. Growing back over it must read 0.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(11)
	a.push(22)
	a.push(33)
	let removed = a.remove(0)
	a.resize(3)
	var i = 0 as Count
	while i < 3 'read'
		let v = try a.get(i) otherwise -1
		print("{v}\n")
		i = i + 1
	end 'read'
	return try removed as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```
```stdout
22
33
0
```

<!-- test: clear-then-resize-bool-reads-false -->
Sub-byte-packed elements take the same invariant: a `bool` array's vacated bits are
cleared, so regrown slots read `false`.
```maxon
typealias BoolArray = Array with bool

function main() returns ExitCode
	var b = BoolArray.create(0)
	b.push(true)
	b.push(true)
	b.push(true)
	b.clear()
	b.resize(3)
	var stale = 0 as Count
	var i = 0 as Count
	while i < 3 'read'
		let v = try b.get(i) otherwise true
		print("{v}\n")
		if v 'set'
			stale = try stale + 1 otherwise panic("out of range")
		end 'set'
		i = i + 1
	end 'read'
	return try stale as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
false
false
false
```

### `__ManagedMemoryError` is discriminable, not just thrown

A buffer's `create` has an error enum of its own rather than `ArrayError`, because `invalidAllocation` names a condition `ArrayError` has no case for. `otherwise (e)` binds `e` with that enum, so the `match` below resolves its arms, and the case pins that the failure lands on `invalidAllocation` and on no other.

<!-- test: create-with-an-element-size-of-zero-reports-invalid-allocation -->
<!-- tier: stdlib -->
`create` of a typed buffer with an element size that is not the size of its element fails with the case `invalidAllocation`, and `otherwise (e)` binds `e` with the buffer's error enum, so the `match` names every case of it and the arm that counts is the one the failure lands on.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	var seen = 0 as Count
	try ByteBuffer.create(4, 0) otherwise (e) 'zeroElementSize'
		match e 'k'
			invalidAllocation then seen = seen + 1
			indexOutOfBounds or
			emptySlot or
			sliceOutOfBounds or
			invalidLength or
			invalidCapacity or
			shiftOutOfBounds or
			invalidByteRange then panic("create(4, 0) must report invalidAllocation")
		end 'k'
	end 'zeroElementSize'
	if seen == 1 'reported'
		return 42
	end 'reported'
	return 1
end 'main'
```
```exitcode
42
```

### Probes — the buffer surface at its edges

One case per boundary the buffer surface decides.

<!-- test: buffer-surface-does-not-leak-onto-a-byte-array -->

⭐⭐ **THE GUARD IS PROVENANCE, NOT AN ELEMENT TEST.** Answering "is this a `__ManagedMemory`?" with an ELEMENT
test (`giid == internArrayByteInstance()`) would make every buffer member visible on a user's own `ByteArray`
too. The compiler answers with PROVENANCE instead (`Parser.bufferSurfaceValues`), and this program is what
says so: `"ab".toByteArray()` is byte-elemented, so an element gate would ADMIT `setLength` on it. The sibling
case below pins the same refusal for a non-byte array, which an element gate refuses too — together they show
the gate is provenance rather than a narrower element test.
```maxon
function main() returns ExitCode
	var b = "ab".toByteArray()
	try b.setLength(1) otherwise return 1
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:4:8: Unsupported: `Array` member 'setLength' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: byte-at-on-a-word-buffer-is-refused -->
<!-- tier: stdlib -->

`byteAt` addresses bytes and `get` addresses elements, and only a buffer of bytes is read by byte: `byteAt` on a buffer of
words is refused and the message points to `get`.
```maxon
typealias WordBuffer = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	let mm = try WordBuffer.create(2, elementSize: 8) otherwise return 1
	try mm.setLength(1) otherwise return 2
	try mm.set(0, value: 258) otherwise return 3
	let lo = try mm.byteAt(0) otherwise return 4
	let hi = try mm.byteAt(1) otherwise return 5
	return (lo + hi) as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/byte-at-on-a-word-buffer-is-refused.maxon:8:18: Unsupported: `__ManagedMemory` member 'byteAt' is not provided: only a buffer of bytes is read by byte; read the element with 'get(index)'
```

<!-- test: byte-at-stops-at-the-live-length -->
<!-- tier: stdlib -->

`byteAt` of a byte buffer is bounded by the live length: with four slots and a length of two, offset 2 fails and the `otherwise` value is used.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	mm.setLength(2)
	let v = try mm.byteAt(2) otherwise 7
	return v as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: grow-to-the-same-capacity-then-below-it -->
<!-- tier: stdlib -->

`grow` is a request for room. Asked for the capacity the buffer already has it changes nothing, and asked for less it
keeps the capacity it has, so a request to lower the capacity neither fails nor shrinks the buffer.
```maxon
typealias WordBuffer = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try WordBuffer.create(8, elementSize: 8) otherwise return 1
	mm.grow(8)
	if mm.capacity() != 8 'cap'
		return 3
	end 'cap'
	mm.grow(4)
	if mm.capacity() == 8 'kept'
		return 42
	end 'kept'
	return 5
end 'main'
```
```exitcode
42
```

### The `__ManagedMemory` mutators are not `Array` methods, and a `let` receiver says so

<!-- test: error.managed-memory-mutator-is-not-an-array-method -->

`setLength` is a member of the buffer, not of an array. Called on an `Array with Int` through a `let` receiver it is refused for the reason that is true of it, that the array has no such member (E2015), and not for the read-only receiver (E3159); the same program with a `var` is refused the same way.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	let a = IntArray.create(0)
	try a.setLength(2) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.managed-memory-mutator-is-not-an-array-method.maxon:8:8: Unsupported: `Array` member 'setLength' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-buffer-created-with-a-width-that-is-not-its-elements-is-refused -->
<!-- tier: stdlib -->
`create`'s `elementSize` is the width of one element of the buffer, so a word buffer asked for a width of 4 is refused when it is created, and the `otherwise` runs: the program stops with 1 before it can store a value that a four-byte slot would truncate.
```maxon
typealias Words = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try Words.create(4, elementSize: 4) otherwise return 1
	mm.setLength(2)
	try mm.set(0, value: 5000000000) otherwise return 3
	return 0
end 'main'
```
```exitcode
1
```

### The buffer's `set` is bounded by the length

A buffer's `set` and `get` are bounded by its length, as an array's are: a write past the length fails, so no element
is stored in capacity that no length has published. A buffer of managed elements that is refused a write releases the
element it was given.

<!-- test: a-set-past-the-live-length-of-a-buffer-is-refused -->
<!-- tier: stdlib -->

A buffer's `set` is bounded by its length, as an array's is. The buffer has room for four words and a length of two,
so the write at index 2 is refused and the program stops with 4 before it publishes a third element.
```maxon
typealias WordBuffer = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var mm = try WordBuffer.create(4, elementSize: 8) otherwise return 1
	mm.setLength(2)
	try mm.set(0, value: 1) otherwise return 3
	try mm.set(1, value: 2) otherwise return 3
	try mm.set(2, value: 39) otherwise return 4
	mm.setLength(3)
	let v = try mm.get(2) otherwise return 6
	return try v as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: a-string-set-at-the-length-through-managed-fails-and-leaks-nothing -->
<!-- tier: stdlib -->

`managed.set` is bounded by the length, so it cannot write a `String` into a slot that no length has published: the
write at index 2 of a two-element array fails and the program returns 2. The string handed to the failed `set`
is released, which the leak check of the run enforces.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("first published string, long enough to require an allocation")
	xs.push("second published string, long enough to require an allocation")
	try xs.managed.set(2, value: "staged heap string number one, long enough to require an allocation") otherwise return 2
	return 0
end 'main'
```
```exitcode
2
```

<!-- test: a-struct-set-at-the-length-through-managed-fails-and-leaks-nothing -->
<!-- tier: stdlib -->

The bound does not depend on the element being a `String`: a struct element is boxed on the heap as a string is, and
`managed.set` at the length of a one-element array with reserved room fails and returns 1. The struct handed to the
failed `set` is released, which the leak check of the run enforces.
```maxon
typealias Integer = int(i64.min to i64.max)

type Slot
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var xs = SlotArray.create(0)
	xs.push(Slot.create(7))
	xs.reserve(4)
	try xs.managed.set(1, value: Slot.create(9)) otherwise return 1
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-set-is-still-bounded-by-the-live-length -->

An array's `set` is bounded by the live length: with room in the capacity, a write at the length is refused, as a buffer's is.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	arr.push(2)
	if arr.capacity() < 4 'needsASlotPastTheLength'
		return 1
	end 'needsASlotPastTheLength'
	try arr.set(2, value: 3) otherwise 'pastLength'
		return 42
	end 'pastLength'
	return 5
end 'main'
```
```exitcode
42
```

<!-- test: set-on-a-view-detaches-before-it-reads-a-capacity -->
<!-- tier: stdlib -->

⚠ **A VIEW CARRIES A NEGATIVE CAPACITY** (`BufferOwnership.ViewBufferCapacity` is exactly `-1`), so a capacity
bound read off one before the detach refuses EVERY index — `0 >= -1`. The detach republishes `capacity@16` as
the live length, so on a detached view the two bounds coincide: index 1 lands, index 2 does not. The parent is
read back to prove the write went to the view's own private buffer.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(11)
	arr.push(22)
	arr.push(33)
	var sub = arr.slice(0, endIndex: 2).toArray()
	try sub.managed.set(1, value: 99) otherwise return 1
	try sub.managed.set(2, value: 99) otherwise 'pastTheDetachedCapacity'
		let parent = arr.get(1)
		return try ((sub.managed.length() as Int) + parent) as ExitCode otherwise panic("out of range")
	end 'pastTheDetachedCapacity'
	return 5
end 'main'
```
```exitcode
24
```

<!-- test: a-refused-set-does-not-leak-the-element-it-was-given -->

⭐⭐ **A REFUSED `set` ON THE `Array` SURFACE DESTROYS THE ELEMENT IT WAS GIVEN.** The parser MOVES
a managed element into `set` (`moveElementIntoArray`), so the callee owns it from the call onward and the
caller's scope-exit drop is suppressed. On the success path the array becomes the owner — and on the
out-of-range path the callee must destroy it, or it leaks: without that destroy the first `try` below exits
**101**, while the identical program over an `Array with Int` exits 0 (the control that says this is
the managed move-in, not the throw). `__managed_mem_set` carries the same destroy.

⚠ **IT ASSERTS ONLY THE ARRAY SURFACE, AND THE MISSING HALF IS NOT AN OMISSION.** The buffer half is a
COMPILE error (E3109 — a managed element cannot reach `managed.set` at all),
which is a strictly stronger guarantee than "the refusal does not leak". The consequence is worth stating
where a sabotage-runner will look: `__managed_mem_set`'s own `emitDestroyRejectedElement` call is unreachable
from any spelling the front end admits, so no test can redden it. It is kept deliberately — see
`buildManagedMemSet` — and this line is why breaking it is silent.

⚠ **THE NEGATIVE-INDEX HALF IS NOT IN THIS CASE, BECAUSE `ElementIndex` IS HONEST.** A negative index and a
past-the-length index would be the same refusal arriving at the same `otherwise` — and a
refusal that runs is a refusal that can leak the element it declined to store. But `ElementIndex` is
`int(0 to i64.max)`, so a negative is refused at the DOOR and `set`'s body never runs: there is no rejected
element to destroy, and therefore nothing for this case to assert. The two cases below carry the
negative half, and the managed-element flavour is kept in the laundered one, because that is the
half where an element still gets allocated before the refusal.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var refused = 0 as Count
	var xs = StrArray.create(0)
	xs.push("a published string, long enough to require an allocation")
	try xs.set(99, value: "a string the array setter refuses, long enough to allocate") otherwise 'arraySurface'
		refused = refused + 1
	end 'arraySurface'
	if refused == 1 'refusedOnce'
		return 42
	end 'refusedOnce'
	return 5
end 'main'
```
```exitcode
42
```

<!-- test: error.a-negative-index-into-a-managed-array-is-refused -->
The literal half: refused where it is written, and the element type has nothing to do with it.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("a published string, long enough to require an allocation")
	try xs.set(-1, value: "a string refused for a negative index, long enough to allocate") otherwise 'negativeIndex'
		return 42
	end 'negativeIndex'
	return 5
end 'main'
```
```maxoncstderr
error E3005: <fragment>:7:9: Value -1 is outside the range of 'ElementIndex' (int(0 to 18446744073709551615))
```

<!-- test: error.a-laundered-negative-index-cast-must-be-handled -->

A negative index that reaches `set` through a function is converted with a cast that can fail, and a cast that can fail must be handled: the program is refused until it is.
```maxon
typealias StrArray = Array with String

typealias Signed = int(i64.min to i64.max)

function launder(n Signed) returns Signed
	return n
end 'launder'

function main() returns ExitCode
	let xs = StrArray.create(0)
	xs.push("a published string, long enough to require an allocation")
	try xs.set(launder(-1) as ElementIndex, value: "a string refused for a negative index, long enough to allocate") otherwise 'negativeIndex'
		return 42
	end 'negativeIndex'
	return 5
end 'main'
```
```maxoncstderr
error E3991: specs/managed-memory-methods/error.a-laundered-negative-index-cast-must-be-handled.maxon:13:12: 'launder(-1) as ElementIndex' fails with 'ArithmeticError' and 'xs.set(launder(-1) as ElementIndex, value: "a string refused for a negative index, long enough to allocate")' fails with 'ArrayError', but a 'try' handles one error type: give 'launder(-1) as ElementIndex' a 'try' of its own, with its own 'otherwise'
```

<!-- test: set-through-a-viewed-owner-detaches-first -->
<!-- tier: stdlib -->

A `set` through the owner's buffer does not reach a slice taken before it: the slice keeps the element it was cut with (11), the owner holds the new one (99), and the two add to 110.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(11)
	arr.push(22)
	arr.push(33)
	let sub = arr.slice(0, endIndex: 2).toArray()
	try arr.managed.set(0, value: 99) otherwise panic("set: index 0 of a length-3 buffer")
	let viewed = try sub.get(0) otherwise panic("get: index 0 of a length-2 view")
	let owner = arr.get(0)
	return try (viewed + owner) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
110
```

<!-- test: byte-at-reads-every-byte-receiver -->
<!-- tier: stdlib -->
`byteAt` reads a byte from each of the three receivers that have bytes: a byte buffer made by `create` and written with `set`, the `.managed` of an `Array with Byte` and the `.managed` of a byte-string literal. The three reads add to 178, so the program stops with 42.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	var total = 0 as Count
	var mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	mm.setLength(4)
	try mm.set(3, value: 70) otherwise return 3
	total = total + ((try mm.byteAt(3) otherwise return 5) as Count)
	var ys = ByteArray.create(0)
	ys.push(7 as Byte)
	total = total + ((try ys.managed.byteAt(0) otherwise return 11) as Count)
	let s = b"hello"
	total = total + ((try s.managed.byteAt(1) otherwise return 12) as Count)
	return try (total - 136) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### A managed element's bytes are a pointer, so `byteAt` is refused

`byteAt` addresses the buffer at byte granularity. A managed element is stored as a pointer to a heap allocation, so
its bytes are an address, and `byteAt` of a buffer of managed elements is refused.

<!-- test: error.byte-at-on-a-managed-element-buffer-is-refused -->
<!-- tier: stdlib -->

⭐⭐ **THE HALF A REFUSAL OF THE WRITER ALONE WOULD MISS, WHICH IS WHY IT HAS ITS OWN CASE.** `byteAt`
returns a value: it corrupts nothing, leaks nothing, and raises no error, so no gate in this project could see
it. Without the refusal, offsets 0 and 1 of a live `String` pointer both return **NONZERO** — the
program is handed fragments of a heap address as though they were data. A silent wrong answer, and an
information disclosure. It is pinned separately so a narrowing of the rule to writers cannot pass.
```maxon
typealias StrArray = Array with String

function main() returns ExitCode
	var xs = StrArray.create(0)
	xs.push("a published string, long enough to require an allocation")
	let b = try xs.managed.byteAt(0) otherwise return 1
	return b as ExitCode
end 'main'
```
```maxoncstderr
error E3110: <fragment>:7:25: 'managed.byteAt' cannot address the bytes of an element of 'String': a managed element is stored as a POINTER, so those bytes are a heap ADDRESS, not data — reading them discloses one and writing them corrupts it. Raw byte access is for a buffer of trivial elements
```

### A throwing buffer read written without `try` names the buffer method

<!-- test: error.byte-at-without-try -->
<!-- tier: stdlib -->

`byteAt` throws when the offset is past the length, so a call written without `try` is refused and the message names `byteAt`.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1 as Byte)
	_ = arr.managed.byteAt(100)
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:9:18: throwing function requires try: 'byteAt'
```

### The buffer surface is the roster its refusal names

A buffer serves the members its refusal lists and no others: a member of an array that is not on the list, such as
`push` or `count`, is refused with the list. The list is the one place that says what a buffer has, so a value the
compiler knows is a buffer is never handed a member the list denies.

A value declared with the buffer type (a parameter, a struct field, a return type, a tuple slot, an array element, a
union payload, a type alias or a generic argument) is a buffer and has exactly that list, even though the buffer type
and `Array with Byte` are one type. The cases refuse each member an array has and a buffer does not, and each position
also has a case that computes a value through a member of the list, because a refusal alone hides a false refusal one
level below the position it tests.

The buffers are made by `__ManagedMemory.create`, by `slice` of a buffer, by `__ManagedDirectory.filename` and
`currentPath`, and by an array's `.managed`.

<!-- test: buffer-surface-serves-every-member-its-roster-names -->
<!-- tier: stdlib -->

One program uses the members of a buffer of words and of a buffer of bytes (`set`, `get`, `setLength`, `grow`, `capacity`, `slice`, `length`, `append`, `clear`, `byteAt`) and adds what each answers.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias WordBuffer = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var total = 0 as Count
	var words = try WordBuffer.create(2, elementSize: 8) otherwise return 1
	words.setLength(2)
	try words.set(0, value: 11) otherwise return 3
	try words.set(1, value: 22) otherwise return 4
	words.grow(8)
	if words.capacity() != 8 'grownExactly'
		return 6
	end 'grownExactly'
	total = try total + ((try words.get(0) otherwise return 7) as Count) otherwise panic("out of range")
	let part = try words.slice(1, 2) otherwise return 8
	total = try total + ((try part.get(0) otherwise return 9) as Count) otherwise panic("out of range")
	total = try total + part.length() otherwise panic("out of range")
	var more = try WordBuffer.create(1, elementSize: 8) otherwise return 10
	more.setLength(1)
	try more.set(0, value: 33) otherwise return 12
	words.append(more)
	total = try total + words.length() otherwise panic("out of range")
	words.clear()
	total = try total + words.length() otherwise panic("out of range")
	var bytes = try ByteBuffer.create(4, elementSize: 1) otherwise return 14
	bytes.setLength(2)
	try bytes.set(1, value: 5) otherwise return 16
	total = try total + ((try bytes.byteAt(1) otherwise return 17) as Count) otherwise panic("out of range")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.try-on-the-buffers-append -->
<!-- tier: stdlib -->

`append` of a buffer cannot fail, so a `try` on it is refused: there is no failure for its handler to handle.
```maxon
typealias WordBuffer = __ManagedMemory with FullRangeInt

function main() returns ExitCode
	var a = try WordBuffer.create(2, elementSize: 8) otherwise return 1
	let b = try WordBuffer.create(2, elementSize: 8) otherwise return 2
	try a.append(b) otherwise return 3
	return 0
end 'main'
```
```maxoncstderr
error E3944: <fragment>:7:2: 'a.append(b)' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: buffer-append-deep-clones-a-managed-element -->
<!-- tier: stdlib -->

⭐⭐ **THE BUFFER'S `append` AND THE `Array`'s ARE ONE OPERATION.** A byte-blit of the receiver's elements
whatever they are would make appending through the `.managed` surface of an `Array with String` duplicate
every heap pointer and double-free it at teardown — correct output, then SIGSEGV on the way out. The `Array`
spelling picks its emission by element kind, and both spellings ride that one door, which is what makes the
surfaces agree.

⚠ The receiver keeps its own copies, which is the deep clone's whole point: `b` is dropped at its last use
here and `a`'s second element must survive it.
```maxon
typealias Strings = Array with String

function main() returns ExitCode
	var a = Strings.create(0)
	a.push("alpha is long enough to be heap allocated")
	var b = Strings.create(0)
	b.push("beta is also long enough to be heap allocated")
	a.managed.append(b.managed)
	if a.count() != 2 'badCount'
		return 90
	end 'badCount'
	let second = a.get(1)
	print("{second}\n")
	return 0
end 'main'
```
```stdout
beta is also long enough to be heap allocated
```
```exitcode
0
```

<!-- test: error.buffer-has-no-push -->
<!-- tier: stdlib -->

`push` is an array member and not a buffer member: a buffer is refused it, and the message lists the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	mm.push(7)
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-push.maxon:6:5: Unsupported: `__ManagedMemory` member 'push' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-has-no-push-in-value-position -->
<!-- tier: stdlib -->

`push` written as a value on a buffer is refused as it is written as a statement.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	let x = mm.push(7)
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-push-in-value-position.maxon:6:13: Unsupported: `__ManagedMemory` member 'push' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: the-buffer-does-have-remove -->
<!-- tier: stdlib -->

A buffer has `remove`: it takes out the element at an index and answers it. With three published elements and the first removed, the removed value, 7, and the remaining length, 2, are added.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	mm.setLength(3)
	try mm.set(0, 7) otherwise return 3
	let gone = try mm.remove(0) otherwise return 4
	return try ((gone as Count) + mm.length()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: error.buffer-has-no-count -->
<!-- tier: stdlib -->

`count` is an array member and not a buffer member: a buffer answers `length`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	let x = mm.count()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-count.maxon:6:13: Unsupported: `__ManagedMemory` member 'count' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-has-no-appendMemory -->
<!-- tier: stdlib -->

`appendMemory` is an array member and not a buffer member: a buffer has `append`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	let piece = try ByteBuffer.create(2, elementSize: 1) otherwise return 2
	try mm.appendMemory(piece) otherwise return 3
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-appendMemory.maxon:7:9: Unsupported: `__ManagedMemory` member 'appendMemory' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-has-no-managed-field -->
<!-- tier: stdlib -->

`.managed` is the array's field: a buffer has no field of that name.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	try mm.managed.setLength(1) otherwise return 2
	return 0
end 'main'
```
```maxoncstderr
error E3018: <fragment>:6:9: type '__ManagedMemory with Byte' has no field named 'managed'
```

<!-- test: buffer-reports-its-element-size -->
<!-- tier: stdlib -->

`elementSize()` answers the width of the buffer's element: 1 for a buffer of bytes.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	return try mm.elementSize() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: error.buffer-has-no-pop -->
<!-- tier: stdlib -->

`pop` is an array member and not a buffer member.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	let x = try mm.pop() otherwise return 2
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-pop.maxon:6:17: Unsupported: `__ManagedMemory` member 'pop' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-has-no-first -->
<!-- tier: stdlib -->

`first` is an array member and not a buffer member.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	let x = try mm.first() otherwise return 2
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-first.maxon:6:17: Unsupported: `__ManagedMemory` member 'first' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-has-no-last -->
<!-- tier: stdlib -->

`last` is an array member and not a buffer member.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	let x = try mm.last() otherwise return 2
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-last.maxon:6:17: Unsupported: `__ManagedMemory` member 'last' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-has-no-insert -->
<!-- tier: stdlib -->

`insert` is an array member and not a buffer member.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	try mm.insert(0, value: 1) otherwise return 2
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-insert.maxon:6:9: Unsupported: `__ManagedMemory` member 'insert' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-has-no-reserve -->
<!-- tier: stdlib -->

`reserve` is an array member and not a buffer member: a buffer has `grow`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	mm.reserve(8)
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-reserve.maxon:6:5: Unsupported: `__ManagedMemory` member 'reserve' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-has-no-resize -->
<!-- tier: stdlib -->

`resize` is an array member and not a buffer member: a buffer has `setLength`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	mm.resize(2)
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-resize.maxon:6:5: Unsupported: `__ManagedMemory` member 'resize' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-has-no-is-empty -->
<!-- tier: stdlib -->

`isEmpty` is an array member and not a buffer member.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	let mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	let x = mm.isEmpty()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-has-no-is-empty.maxon:6:13: Unsupported: `__ManagedMemory` member 'isEmpty' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.buffer-of-a-slice-has-no-array-members-either -->
<!-- tier: stdlib -->

A slice of a buffer is a buffer: it is refused the array's `count()` as its parent is.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	var mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	try mm.setLength(4) otherwise return 2
	let part = try mm.slice(0, 2) otherwise return 3
	let x = part.count()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.buffer-of-a-slice-has-no-array-members-either.maxon:8:15: Unsupported: `__ManagedMemory` member 'count' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: array-members-still-work-through-a-managed-field-hop -->
<!-- tier: stdlib -->

⭐ **THE OTHER HALF OF THE NESTING GUARD: the surface must not leak the OTHER way.** `.managed` sets the
buffer surface for the ONE hop the source wrote it on, so the `Array` around it keeps every `Array` member
— including on the same binding, in the same statement sequence, before and after a buffer call. If the
mark ever outlived its hop, this program's `push`/`count`/`pop` would be refused with the buffer's roster.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(10)
	arr.push(20)
	try arr.managed.set(0, value: 12) otherwise return 1
	arr.push(30)
	let popped = arr.pop()
	let head = arr.first()
	return try ((arr.count() as Int) + popped + head) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
44
```


### A value declared `__ManagedMemory` is the buffer, at a parameter, a return type and a field

Each of the three positions has a case that is refused an array member and a case that computes a value through a
member of the buffer's list. The receiver in every one is a plain `"hello".toByteArray()`, an ordinary
`Array with Byte`, so the declaration alone makes it a buffer.

<!-- test: error.declared-parameter-has-the-buffer-surface -->
<!-- tier: stdlib -->

A parameter declared with the buffer type is refused the array's `count()`, and the message lists the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function abuse(m ByteBuffer) returns Integer
	let n = m.count()
	let e = m.capacity()
	return n + e
end 'abuse'

function main() returns ExitCode
	let bytes = "hello".toByteArray()
	return try abuse(bytes.managed) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.declared-parameter-has-the-buffer-surface.maxon:5:12: Unsupported: `__ManagedMemory` member 'count' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: declared-parameter-serves-the-roster -->
<!-- tier: stdlib -->

A parameter declared with the buffer type is served the buffer's own members: `length()` answers on it. The argument is the `.managed` of a `ByteArray`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function shown(m ByteBuffer) returns Integer
	return m.length()
end 'shown'

function main() returns ExitCode
	let bytes = "hello".toByteArray()
	return try shown(bytes.managed) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
5
```

<!-- test: error.declared-return-type-has-the-buffer-surface -->
<!-- tier: stdlib -->

A function declared to return the buffer type returns a value that is refused the array's `count()`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function makeBuf() returns ByteBuffer
	return "hello".toByteArray().managed
end 'makeBuf'

function main() returns ExitCode
	let m = makeBuf()
	return m.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.declared-return-type-has-the-buffer-surface.maxon:10:11: Unsupported: `__ManagedMemory` member 'count' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: declared-return-type-serves-the-roster -->
<!-- tier: stdlib -->

A function declared to return the buffer type hands back a value that serves the buffer's members: `slice` and `length` both answer on it.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function makeBuf() returns ByteBuffer
	return "hello".toByteArray().managed
end 'makeBuf'

function main() returns ExitCode
	let m = makeBuf()
	let part = try m.slice(1, 4) otherwise return 1
	return try (m.length() + part.length()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: error.declared-field-has-the-buffer-surface -->
<!-- tier: stdlib -->

A field declared with the buffer type is refused the array's `count()`.
```maxon
type Holder
	export var buf as __ManagedMemory with Byte

	static function create(consumes buf __ManagedMemory with Byte) returns Self
		return Self{buf: buf}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray().managed)
	return try h.buf.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.declared-field-has-the-buffer-surface.maxon:12:19: Unsupported: `__ManagedMemory` member 'count' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: declared-field-serves-the-roster -->
<!-- tier: stdlib -->

A field declared with the buffer type serves the buffer's members, read from outside the type and from a method of it.
```maxon
type Holder
	export var buf as __ManagedMemory with Byte

	static function create(consumes buf __ManagedMemory with Byte) returns Self
		return Self{buf: buf}
	end 'create'

	function size() returns Integer
		return self.buf.length()
	end 'size'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray().managed)
	return try ((h.buf.length() as Integer) + h.size()) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
10
```

### The `Array` roster is DERIVED from the arms it describes

<!-- test: error.array-roster-names-managed-and-not-create -->

⭐⭐ **THE CASE WHOSE PURPOSE IS THE LIST ITSELF**, so an edit to `arraySurfaceMemberNames` has a
test that speaks for it rather than only `maxoncstderr` blocks that happen to quote it. A HAND-WRITTEN refusal literal can
be false in both directions at once — naming **`create`**, which `dispatchArrayMethod` does not serve as a
member, and omitting **`managed`**, which that dispatch does serve. The refusal is joined from the very
constants the arms match on — so it names `managed`, does not name `create` among the members, and says
separately where `create` actually lives — and the fall-through past the arms is a compiler PANIC naming the
list.

⭐⭐ **THE PROBE IS AN UNKNOWN MEMBER, NOT `create`.** The corpus declares
`export static function create() returns Self` (`stdlib/Array.maxon:127`), so `memberBelongsToTheCorpus`
answers first and that name never reaches `requireSurfaceMember` at all. What this case exists to pin — that
the sentence is JOINED from the roster constants, names `managed`, and omits `create` — is read straight off
the message below. An unknown member is the BETTER vehicle for it: `create` can only probe the roster while
no declaration claims it, so a case built on it is one listing away from silently testing a different door.

⚠ **`create`'s own answer is pinned by the case directly below** — the roster claim and the
static-through-instance claim are two facts and have one case each.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	return arr.frobnicate() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.array-roster-names-managed-and-not-create.maxon:9:13: Unsupported: `Array` member 'frobnicate' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: error.a-static-through-an-instance-answers-the-same-for-array-and-for-a-user-type -->

⭐⭐ **`Array` AND A USER `type` GIVE THE IDENTICAL ANSWER TO A STATIC REACHED THROUGH AN INSTANCE.**
`arr.create()` is an ordinary call to a corpus `static` and takes the ordinary door: the receiver is prepended
like any other member call's and the arity check refuses it. Both spellings, side by side:

| program | answer |
|---|---|
| `arr.create()` on an `Array with Int` | `E3036 'Array.create' expects 0 argument(s) but 1 were provided` |
| `p.make()` on a user `type P` with a 0-arg static | `E3036 'P.make' expects 0 argument(s) but 1 were provided` |
| `p.make(9)` on a 1-arg static | `E3036 'P.make' expects 1 argument(s) but 2 were provided` |

⛔⛔ **AN APPARENT DISAGREEMENT BETWEEN THE TWO IS TWO DIFFERENT PROGRAMS, AND THE TRAP IS GENERAL.** With an
`as ExitCode` on the ARRAY probe alone, `Array` appears to *resolve* `arr.create()` and fail later at
`E3009`, against a user type's `E3036`. The `E3009` comes from the cast: `return p.make() as
ExitCode` is an `E3009` cast refusal too. A cast error is a `ParseError`, which
stops the file before the pipeline and discards its artifact diagnostics, so it PRE-EMPTS the semantic arity
check — such a comparison measures the cast, not the dispatch.

⚠ **NEITHER ANSWER IS IDEAL AND THAT IS A SEPARATE, DOCUMENTED RULING.** E3036 blames an argument COUNT for
what is really "a `static` has no receiver"; `ErrorCodeRegistry.maxon`'s `E3116` entry reasons about exactly
this and deliberately scopes the honest refusal to the type-parameter case, naming E3036 as what a CONCRETE
receiver gets. This case pins the AGREEMENT, not the wording — so a change that improves the wording moves one
expectation here and is told immediately if it moves only one of the two.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

type P
	export var x as Int

	static function make() returns Self
		return Self{x: 1}
	end 'make'
end 'P'

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	_ = arr.create()
	var p = P.make()
	_ = p.make()
	return 0
end 'main'
```
```maxoncstderr
error E3036: specs/managed-memory-methods/error.a-static-through-an-instance-answers-the-same-for-array-and-for-a-user-type.maxon:17:10: 'Array.create' is a static function, which has no receiver: call it on the type, not on a value
error E3036: specs/managed-memory-methods/error.a-static-through-an-instance-answers-the-same-for-array-and-for-a-user-type.maxon:19:8: 'P.make' is a static function, which has no receiver: call it on the type, not on a value
```

### The buffer surface rides a slot, so a tuple element and an array element carry it

A buffer in the slot of a tuple, or an element of an array of buffers, serves the buffer's list at a tuple return, a
tuple destructuring, a tuple parameter, an array element and an array element behind a struct field. A tuple of
`ByteArray` and an array of `ByteArray` keep the members of an array and are refused the buffer's, though they
are the same type as the buffer's: each case that serves the buffer has its `ByteArray` twin that does not.

<!-- test: tuple-element-serves-the-roster -->
<!-- tier: stdlib -->

A buffer in the first slot of a returned tuple serves the buffer's members: `p.0.length()` answers.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function pair() returns (ByteBuffer, Int)
	return ("hello".toByteArray().managed, 7)
end 'pair'

function main() returns ExitCode
	let p = pair()
	return try p.0.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: tuple-destructuring-serves-the-roster -->
<!-- tier: stdlib -->

A buffer bound by destructuring a returned tuple serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function pair() returns (ByteBuffer, Int)
	return ("hello".toByteArray().managed, 7)
end 'pair'

function main() returns ExitCode
	let (m, _) = pair()
	return try m.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: tuple-parameter-serves-the-roster -->
<!-- tier: stdlib -->

A buffer in the slot of a tuple parameter serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function shown(t (ByteBuffer, Int)) returns Int
	return t.0.length()
end 'shown'

function main() returns ExitCode
	return try shown(("hello".toByteArray().managed, 7)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: tuple-through-a-struct-field-serves-the-roster -->
<!-- tier: stdlib -->

A buffer in a tuple held by a struct field serves the buffer's members when it is read through the field.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

type Holder
	export var p as (ByteBuffer, Int)

	static function create(consumes p (ByteBuffer, Int)) returns Self
		return Self{p: p}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(("hello".toByteArray().managed, 7))
	return try h.p.0.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: array-element-serves-the-roster -->
<!-- tier: stdlib -->

An element of an array of buffers serves the buffer's members: `length()` answers on the element read with `get`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	let m = a.get(0)
	return try m.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: array-element-through-a-struct-field-serves-the-roster -->
<!-- tier: stdlib -->

An element of an array of buffers held by a struct field serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

type Holder
	export var bufs as BufArray

	static function create(consumes bufs BufArray) returns Self
		return Self{bufs: bufs}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	let h = Holder.create(a)
	let m = try h.bufs.get(0) otherwise return 1
	return try m.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.tuple-element-has-the-buffer-surface -->
<!-- tier: stdlib -->

A buffer in the slot of a returned tuple is refused the array's `count()`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function pair() returns (ByteBuffer, Int)
	return ("hello".toByteArray().managed, 7)
end 'pair'

function main() returns ExitCode
	let p = pair()
	return p.0.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.tuple-element-has-the-buffer-surface.maxon:12:13: Unsupported: `__ManagedMemory` member 'count' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.array-element-has-the-buffer-surface -->
<!-- tier: stdlib -->

An element of an array of buffers is refused the array's `count()`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	let m = try a.get(0) otherwise return 1
	return m.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.array-element-has-the-buffer-surface.maxon:10:11: Unsupported: `__ManagedMemory` member 'count' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.a-tuple-of-byte-arrays-keeps-the-array-surface -->

⭐⭐ **THE OVER-ACCEPTANCE CONTROL FOR THE TUPLE, and it is the case this mechanism is graded on.**
`(ByteArray, Int)` and `(__ManagedMemory, Int)` are ONE interned tuple type sharing ONE `StructLayout`, so
populating that layout's surface column would hand the buffer's roster to BOTH — the direction no diagnostic
reports, decided by whichever spelling interned first. The mask rides the VALUE instead, so this stays
refused with the `Array` roster.
```maxon
typealias Int = int(i64.min to i64.max)

function pair() returns (ByteArray, Int)
	return ("hello".toByteArray(), 7)
end 'pair'

function main() returns ExitCode
	let p = pair()
	return p.0.length() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:10:13: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-tuple-of-byte-arrays-still-serves-count -->

The control's positive half — the same tuple type, still answering the `Array` roster it belongs to. A
refusal case alone would pass just as well if the element had lost BOTH surfaces.
```maxon
typealias Int = int(i64.min to i64.max)

function pair() returns (ByteArray, Int)
	return ("hello".toByteArray(), 7)
end 'pair'

function main() returns ExitCode
	let p = pair()
	return try p.0.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.an-array-of-byte-arrays-keeps-the-array-surface -->

⭐⭐ **THE OVER-ACCEPTANCE CONTROL FOR THE ARRAY ELEMENT.** `Array with ByteArray` and
`Array with __ManagedMemory` share one `GenericInstanceId`, so the element surface may not be keyed on the
instance. It is keyed on the ALIAS NAME the declaration wrote, and this alias did not write the buffer's.
```maxon
typealias BufArray = Array with ByteArray

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray())
	let m = try a.get(0) otherwise return 1
	return m.length() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:8:11: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: an-array-of-byte-arrays-still-serves-count -->

The array control's positive half, for the reason its tuple twin has one.
```maxon
typealias BufArray = Array with ByteArray

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray())
	let m = a.get(0)
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-byte-array-tuple-slot-keeps-the-array-surface-beside-a-buffer-tuple-slot-in-another-function -->
<!-- tier: stdlib -->

A function returns a tuple holding a buffer and another returns a tuple holding a `ByteArray`: the buffer's slot answers `length()` and the array's slot is refused it.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function bufferPair() returns (ByteBuffer, Int)
	return ("hello".toByteArray().managed, 7)
end 'bufferPair'

function arrayPair() returns (ByteArray, Int)
	return ("hi".toByteArray(), 3)
end 'arrayPair'

function useBufferPair() returns Int
	let p = bufferPair()
	return p.0.length()
end 'useBufferPair'

function main() returns ExitCode
	let q = arrayPair()
	return try (q.0.length() + useBufferPair()) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.a-byte-array-tuple-slot-keeps-the-array-surface-beside-a-buffer-tuple-slot-in-another-function.maxon:21:18: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/managed/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

### The `.managed` field: chained, as a value, alone and inside a loop

An array's `.managed` serves the buffer's list when it is chained to a member, bound to a value and used as the value
of a receiver, and it does not make the array it came from a buffer. It is not a statement of its own, and a value
that holds it releases it once in every region that forks the program.

<!-- test: managed-field-chained-serves-the-buffer-roster -->
<!-- tier: stdlib -->

The CHAINED `arr.managed.<member>()` is an IDENTITY read that passes the buffer surface along the dispatch
rather than minting a value, so it reaches the buffer's roster with no allocation and no runtime call. (The
bare VALUE form, `let m = arr.managed`, is a different door and mints a value — see the cases below it.)
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1 as Byte)
	arr.push(2 as Byte)
	return try arr.managed.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.managed-field-chain-does-not-mark-the-array -->
<!-- tier: stdlib -->

And the surface does NOT flow back onto the receiver: after `arr.managed.length()`, `arr` is still an
`Array` and still refused `length`. The identity read passes the surface to ONE dispatch, not to the value.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1 as Byte)
	arr.push(2 as Byte)
	let n = arr.managed.length()
	return (n + arr.length()) as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.managed-field-chain-does-not-mark-the-array.maxon:11:18: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/managed/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: managed-field-as-a-value-binds-lends-and-returns-the-array-once -->
<!-- tier: stdlib -->
`arr.managed` in value position, at three doors in one program: a call argument that lends the buffer, a `let` binding that takes the array as the buffer (the array is its buffer, so the binding is the array's one owner) and lends it to a loop, and a `consumes` parameter that returns another array's buffer. The lengths add to 12 and the buffer returned holds 1, and nothing is dropped twice.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Buf = __ManagedMemory with Byte

function bufLength(m Buf) returns Count
	return m.length()
end 'bufLength'

function bufferOf(consumes a ByteArray) returns Buf
	return a.managed
end 'bufferOf'

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1 as Byte)
	arr.push(2 as Byte)
	let n = bufLength(arr.managed)
	let m = arr.managed
	var total = try m.length() + n otherwise panic("out of range")
	var i = 0 as Count
	while i < 4 'round'
		total = try total + bufLength(m) otherwise panic("out of range")
		i = i + 1
	end 'round'
	var other = ByteArray.create(0)
	other.push(3 as Byte)
	let back = bufferOf(other)
	print("{total} {back.length()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
12 1
```

<!-- test: error.a-buffer-returned-out-of-a-borrowed-array-is-refused -->
<!-- tier: stdlib -->
`a.managed` of an array the function only borrows cannot be handed back: the buffer is the array, which the function does not own, so the return is refused (E3900) and the fix named is a copy.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Buf = __ManagedMemory with Byte

function bufferOf(a ByteArray) returns Buf
	return a.managed
end 'bufferOf'

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1 as Byte)
	let back = bufferOf(arr)
	print("{back.length()}")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:9:9: 'a' is borrowed, not owned, so it cannot be moved into the return value; use 'a.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.binding-managed-moves-the-array -->
<!-- tier: stdlib -->
`let m = arr.managed` binds the array as its buffer, so the array has moved: reading `arr` afterwards is refused (E3102) and the fix named is a copy.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1 as Byte)
	let m = arr.managed
	print("{m.length()} {arr.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:10:23: use of moved value 'arr': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.managed-field-as-a-value-does-not-mark-the-array -->
<!-- tier: stdlib -->

The VALUE form's surface mark rides the value `.managed` MINTS, never the receiver — the same property the
chained form has, for the same reason, and the one a pass-through `ValueId` would break in both directions at
once (the array would answer the buffer's roster, and the two would be one owner). After `let m =
arr.managed`, `arr` is still an `Array` and still refused `length`.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1 as Byte)
	let m = arr.managed
	return (m.length() + arr.length()) as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.managed-field-as-a-value-does-not-mark-the-array.maxon:10:27: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/managed/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: managed-field-on-a-value-receiver-binds-and-serves-the-roster -->
<!-- tier: stdlib -->

The OTHER door onto the same arm: a VALUE receiver, whose record the STATEMENT already owns. It takes no
retain — a second owner of a temporary nobody else will drop is a retain and a release that cancel — and the
binding takes the statement's one obligation over exactly as it would for any other owned temporary. The
SURFACE is the same either way, which is what makes the two doors agree: `m.length()` is the buffer's member,
not the `Array`'s.
```maxon
function main() returns ExitCode
	let m = "abcd".toByteArray().managed
	return try m.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: error.managed-field-alone-is-not-a-statement -->
<!-- tier: stdlib -->

The value form is claimed in EXPRESSION position only. A statement of it would build a buffer reference and
discard it on the same line, so the statement dispatcher keeps asking for the chained `.<member>(` spelling
(`Parser.arrayManagedMemberCallAt`) and a bare one falls through refused.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var arr = ByteArray.create(0)
	arr.push(1 as Byte)
	arr.managed
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.managed-field-alone-is-not-a-statement.maxon:9:2: Unsupported: identifier statement: only a call can stand alone as a statement; bind the value with 'let', or discard it with '_ ='
```

<!-- test: managed-field-as-a-value-releases-in-every-forking-region -->
<!-- tier: stdlib -->

An array's `.managed` lent to a function in the condition of an `if` and of a `while`, and iterated by a `for`, leaves the array whole: the array is assigned another array afterwards.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function bufLength(m ByteBuffer) returns Integer
	return m.length()
end 'bufLength'

function main() returns ExitCode
	var a = ByteArray.create(0)
	a.push(1 as Byte)
	a.push(2 as Byte)
	var total = 0 as Integer
	if bufLength(a.managed) > 1 'big'
		total = total + 1
	end 'big'
	while bufLength(a.managed) > total 'spin'
		total = total + 1
	end 'spin'
	for b in a.managed 'each'
		total = try total + (b as Integer) otherwise panic("out of range")
	end 'each'
	a = "xyz".toByteArray()
	total = try total + bufLength(a.managed) + (a.count() as Integer) otherwise panic("out of range")
	print("{total}")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
11
```

<!-- test: buffer-surface-survives-a-var-reassignment -->
<!-- tier: stdlib -->

A `var` bound to a buffer keeps serving the buffer's members after it is assigned another buffer.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	var v = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	v.setLength(4)
	var w = try ByteBuffer.create(2, elementSize: 1) otherwise return 3
	w.setLength(2)
	v = w
	return try v.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: buffer-surface-survives-a-var-reassigned-from-a-slice -->
<!-- tier: stdlib -->

A `var` bound to a buffer keeps serving the buffer's members after it is assigned a slice of itself.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function main() returns ExitCode
	var v = try ByteBuffer.create(6, elementSize: 1) otherwise return 1
	v.setLength(6)
	v = try v.slice(1, 4) otherwise return 3
	return try v.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

### Every door out of an array of buffers, and every copy of one

An element read has
SIX spellings and a whole-array copy has TWO, and a mark that reached some of them would be the same
inverted roster at the spellings it missed.

<!-- test: every-element-reading-member-serves-the-buffer-roster -->
<!-- tier: stdlib -->

`get`, `first` and `last` of an array of buffers each give an element that serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	a.push("ab".toByteArray().managed)
	let g = a.get(0)
	let f = a.first()
	let l = a.last()
	return try (g.length() + f.length() + l.length()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: a-popped-element-serves-the-buffer-roster -->
<!-- tier: stdlib -->

An element taken out of an array of buffers with `pop` serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	let p = a.pop()
	return try p.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-for-loop-element-serves-the-buffer-roster -->
<!-- tier: stdlib -->

The loop variable of a `for` over an array of buffers serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	a.push("ab".toByteArray().managed)
	var total = 0 as Count
	for m in a 'each'
		total = try total + m.length() otherwise panic("out of range")
	end 'each'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-clone-of-an-array-of-buffers-still-holds-buffers -->
<!-- tier: stdlib -->

A clone of an array of buffers holds buffers: an element of the clone serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	let b = a.clone()
	let m = try b.get(0) otherwise return 1
	return try m.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-slice-of-an-array-of-buffers-still-holds-buffers -->
<!-- tier: stdlib -->

A slice of an array of buffers holds buffers: an element of the slice serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	a.push("ab".toByteArray().managed)
	let b = a.slice(1, endIndex: 2)
	let m = try b.get(0) otherwise return 2
	return try m.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

### A tuple slot carries a whole surface at any depth

A buffer in a slot of a tuple serves the buffer's list however deep the slot is nested, beside slots of any other
type and in a tuple of any width. A slot spelled with an array-of-buffers alias is served through a parameter.

<!-- test: a-nested-tuple-slot-serves-the-roster -->
<!-- tier: stdlib -->

A buffer in a slot nested in a returned tuple serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function nested() returns ((ByteBuffer, Int), Int)
	return (("hello".toByteArray().managed, 7), 9)
end 'nested'

function main() returns ExitCode
	let p = nested()
	return try p.0.0.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-nested-tuple-of-byte-arrays-keeps-the-array-surface -->

⭐⭐ **THE OVER-ACCEPTANCE CONTROL AT DEPTH, and it matters more than the positive case above.**
`((ByteArray, Int), Int)` and `((__ManagedMemory, Int), Int)` canonicalize to the SAME two interned tuples
sharing the same two layouts, so a surface written onto either layout would reach both spellings at both
depths. It rides the value, so this stays refused.
```maxon
typealias Int = int(i64.min to i64.max)

function nested() returns ((ByteArray, Int), Int)
	return (("hello".toByteArray(), 7), 9)
end 'nested'

function main() returns ExitCode
	let p = nested()
	return p.0.0.length() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:10:15: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-nested-tuple-of-byte-arrays-still-serves-count -->

The depth control's positive half — the same nested slot, still answering the `Array` roster it belongs to.
```maxon
typealias Int = int(i64.min to i64.max)

function nested() returns ((ByteArray, Int), Int)
	return (("hello".toByteArray(), 7), 9)
end 'nested'

function main() returns ExitCode
	let p = nested()
	return try p.0.0.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-tuple-slot-of-buffers-serves-the-roster -->
<!-- tier: stdlib -->

An array of buffers in the slot of a tuple parameter serves the buffer's members on its elements.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

typealias BufArray = Array with ByteBuffer

function slotted(t (BufArray, Int)) returns Int
	let m = try t.0.get(0) otherwise return 0
	return m.length()
end 'slotted'

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	return try slotted((a, 7)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-tuple-slot-of-byte-arrays-keeps-the-array-surface -->

⭐⭐ **THE OVER-ACCEPTANCE CONTROL FOR THE ALIAS SLOT.** `Array with ByteArray` and
`Array with __ManagedMemory` share one `GenericInstanceId`, so the slot's element surface may not be keyed on
the tuple, the layout or the instance — only on the ALIAS NAME the declaration wrote, and this one did not
write the buffer's.
```maxon
typealias Int = int(i64.min to i64.max)

typealias BufList = Array with ByteArray

function slotted(t (BufList, Int)) returns Int
	let m = try t.0.get(0) otherwise return 0
	return m.length()
end 'slotted'

function main() returns ExitCode
	var a = BufList.create(0)
	a.push("hello".toByteArray())
	return try slotted((a, 7)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.a-tuple-slot-of-byte-arrays-keeps-the-array-surface.maxon:8:11: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-tuple-slot-of-byte-arrays-still-serves-count -->

The alias-slot control's positive half, for the reason its two siblings have one.
```maxon
typealias Int = int(i64.min to i64.max)

typealias BufList = Array with ByteArray

function slotted(t (BufList, Int)) returns Int
	let m = try t.0.get(0) otherwise return 0
	return m.count()
end 'slotted'

function main() returns ExitCode
	var a = BufList.create(0)
	a.push("hello".toByteArray())
	return try slotted((a, 7)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-nested-tuple-parameter-serves-the-roster -->
<!-- tier: stdlib -->

A buffer in a slot nested in a tuple parameter serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function shownNested(t ((ByteBuffer, Int), Int)) returns Int
	return t.0.0.length()
end 'shownNested'

function main() returns ExitCode
	return try shownNested((("hello".toByteArray().managed, 7), 9)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

### The array-of-buffers alias across a file boundary, in both orders

An array-of-buffers alias declared in one file serves the buffer's list in another, whichever of the two files is
listed first, and each case is written twice with its two files swapped: the order of the files a program lists is the
order they are compiled in, and the answer must not depend on it. A slot of a tuple spelled with such an alias serves
the list in both orders.

<!-- test: a-sibling-files-array-of-buffers-alias-serves-the-roster -->
<!-- tier: stdlib -->

An array-of-buffers alias declared in one file serves the buffer's members on the elements read through a struct field in another file. The alias file is listed first.
```maxon
// --- file: alias.maxon
typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function seed(x BufArray) returns Int
	return x.count() as Int
end 'seed'

// --- file: main.maxon
type Holder
	export var bufs as BufArray

	static function create() returns Holder
		var a = BufArray.create(0)
		a.push("hello".toByteArray().managed)
		return Self{bufs: a}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	let m = try h.bufs.get(0) otherwise return 1
	return try ((m.length() as Int) + seed(BufArray.create(0))) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-sibling-files-array-of-buffers-alias-serves-the-roster-either-order -->
<!-- tier: stdlib -->

The same program with its files listed the other way round: the alias file comes last and the result is the same.
```maxon
// --- file: main.maxon
type Holder
	export var bufs as BufArray

	static function create() returns Holder
		var a = BufArray.create(0)
		a.push("hello".toByteArray().managed)
		return Self{bufs: a}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	let m = try h.bufs.get(0) otherwise return 1
	return try ((m.length() as Int) + seed(BufArray.create(0))) as ExitCode otherwise panic("out of range")
end 'main'

// --- file: alias.maxon
typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function seed(x BufArray) returns Int
	return x.count() as Int
end 'seed'
```
```exitcode
5
```

<!-- test: a-sibling-files-alias-in-a-tuple-slot-serves-the-roster-alias-file-first -->
<!-- tier: stdlib -->

An array-of-buffers alias written in another file serves the buffer's `length` when the alias is used in the tuple slot
of a return type; the alias file is listed first.
```maxon
// --- file: alias.maxon
typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function seed(x BufArray) returns Int
	return x.count() as Int
end 'seed'

// --- file: main.maxon
function make() returns (BufArray, Int)
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	return (a, 7)
end 'make'

function main() returns ExitCode
	let t = make()
	let m = try t.0.get(0) otherwise return 0
	return try ((m.length() as Int) + seed(BufArray.create(0))) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-sibling-files-alias-in-a-tuple-slot-serves-the-roster-alias-file-last -->
<!-- tier: stdlib -->

The same program with its files listed the other way round: the alias file comes last and the result is the same.
```maxon
// --- file: main.maxon
function make() returns (BufArray, Int)
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	return (a, 7)
end 'make'

function main() returns ExitCode
	let t = make()
	let m = try t.0.get(0) otherwise return 0
	return try ((m.length() as Int) + seed(BufArray.create(0))) as ExitCode otherwise panic("out of range")
end 'main'

// --- file: alias.maxon
typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function seed(x BufArray) returns Int
	return x.count() as Int
end 'seed'
```
```exitcode
5
```

### Depth, sibling order and width of a tuple

A buffer is read from a later sibling of a nested slot, from three tuples deep and from the last of seventy slots.

<!-- test: a-buffer-three-tuples-deep-serves-the-roster -->
<!-- tier: stdlib -->

A buffer three tuples deep serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function deep() returns (Int, (Int, (ByteBuffer, Int)), Int)
	return (1, (2, ("hello".toByteArray().managed, 7)), 9)
end 'deep'

function main() returns ExitCode
	let p = deep()
	return try p.1.1.0.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: two-nested-slots-of-one-tuple-take-their-own-surfaces -->
<!-- tier: stdlib -->

One tuple holds a `ByteArray` in one nested slot and a buffer in another: the buffer's slot answers `length()` and the array's slot answers `count()`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function mixed() returns ((ByteArray, Int), (Int, ByteBuffer), Int)
	return (("hello".toByteArray(), 1), (2, "abcd".toByteArray().managed), 9)
end 'mixed'

function main() returns ExitCode
	let p = mixed()
	return try (p.1.1.length() + p.0.0.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: error.a-byte-array-slot-beside-a-buffer-slot-keeps-the-array-surface -->
<!-- tier: stdlib -->

One tuple holds a `ByteArray` in one nested slot and a buffer in another: the array's slot is still refused `length()`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function mixed() returns ((ByteArray, Int), (Int, ByteBuffer), Int)
	return (("hello".toByteArray(), 1), (2, "abcd".toByteArray().managed), 9)
end 'mixed'

function main() returns ExitCode
	let p = mixed()
	return p.0.0.length() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.a-byte-array-slot-beside-a-buffer-slot-keeps-the-array-surface.maxon:12:15: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/managed/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-seventy-element-tuple-carries-its-last-slots-surface -->
<!-- tier: stdlib -->

The last slot of a seventy-element tuple holds a buffer and serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function wide() returns (Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, Int, ByteBuffer)
	return (1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, "hello".toByteArray().managed)
end 'wide'

function main() returns ExitCode
	let p = wide()
	return try p.69.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

### A union-case payload

A payload declared `__ManagedMemory` is a buffer when a `match` binds it: the bound value serves the buffer's list and
is refused an array member. A payload declared as a `ByteArray` keeps an array's members, and a payload declared as an
array of buffers serves the list at its elements.

<!-- test: union-payload-declared-managed-memory-serves-the-roster -->
<!-- tier: stdlib -->

A union payload declared with the buffer type serves the buffer's members when it is matched.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

union Held
	mem(m ByteBuffer)
	nothing
end 'Held'

function size(h Held) returns Int
	return match h 'k'
		mem(x) gives x.length()
		nothing gives 0
	end 'k'
end 'size'

function main() returns ExitCode
	let h = Held.mem("hello".toByteArray().managed)
	return try size(h) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.union-payload-declared-managed-memory-refuses-an-array-member -->
<!-- tier: stdlib -->

A buffer matched out of a union payload is refused the array's `count()`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

union Held
	mem(m ByteBuffer)
	nothing
end 'Held'

function size(h Held) returns Int
	return match h 'k'
		mem(x) gives x.count()
		nothing gives 0
	end 'k'
end 'size'

function main() returns ExitCode
	let h = Held.mem("hello".toByteArray().managed)
	return try size(h) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.union-payload-declared-managed-memory-refuses-an-array-member.maxon:13:18: Unsupported: `__ManagedMemory` member 'count' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: union-payload-declared-managed-memory-serves-a-shared-member -->
<!-- tier: stdlib -->

A buffer matched out of a union payload answers `capacity()`: the buffer holds four slots and a length of two.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

union Held
	mem(m ByteBuffer)
	nothing
end 'Held'

function room(h Held) returns Int
	return match h 'k'
		mem(x) gives x.capacity()
		nothing gives 0
	end 'k'
end 'room'

function main() returns ExitCode
	var mm = try ByteBuffer.create(4, elementSize: 1) otherwise return 1
	mm.setLength(2)
	let h = Held.mem(mm)
	return try room(h) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: error.a-byte-array-payload-keeps-the-array-surface -->

⭐⭐ **THE OVER-ACCEPTANCE CONTROL, and it is the load-bearing one.** `__ManagedMemory` is a generic ALIAS
of `Array with Byte`, so a payload declared `ByteArray` resolves to the IDENTICAL `MaxonType` — the surface
cannot be keyed on it. A fix that handed the buffer roster to every payload would accept this program, and
nothing would report it.
```maxon
typealias Int = int(i64.min to i64.max)

union Held
	mem(m ByteArray)
	nothing
end 'Held'

function size(h Held) returns Int
	return match h 'k'
		mem(x) gives x.length()
		nothing gives 0
	end 'k'
end 'size'

function main() returns ExitCode
	let h = Held.mem("hello".toByteArray())
	return try size(h) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2015: <fragment>:11:18: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-byte-array-payload-still-serves-count -->

The over-acceptance control's positive half, for the reason its tuple and array twins have one: a refusal alone would
also be satisfied by a payload binding that lost its `Array` surface without gaining the buffer's.
```maxon
typealias Int = int(i64.min to i64.max)

union Held
	mem(m ByteArray)
	nothing
end 'Held'

function size(h Held) returns Int
	return match h 'k'
		mem(x) gives x.count()
		nothing gives 0
	end 'k'
end 'size'

function main() returns ExitCode
	let h = Held.mem("hello".toByteArray())
	return try size(h) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: union-payload-declared-an-array-of-buffers-serves-the-roster -->
<!-- tier: stdlib -->

A union payload declared as an array of buffers serves the buffer's members on its elements.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

union Held
	bufs(b BufArray)
	nothing
end 'Held'

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	let h = Held.bufs(a)
	match h 'k'
		bufs(x) then return try (try x.get(0) otherwise return 1).length() as ExitCode otherwise panic("out of range")
		nothing then return 0
	end 'k'
end 'main'
```
```exitcode
5
```

<!-- test: error.a-byte-array-tuple-slot-keeps-the-array-surface-in-a-parameter-default -->
<!-- tier: stdlib -->

A parameter default reads `length()` of a `ByteArray` held in a tuple, which is refused, while another function takes a tuple holding a buffer.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

typealias Int = int(i64.min to i64.max)

function arrayPair() returns (ByteArray, Int)
	return ("hi".toByteArray(), 3)
end 'arrayPair'

function withDefault(k Int = arrayPair().0.length()) returns Int
	return k
end 'withDefault'

function main() returns ExitCode
	return try withDefault() as ExitCode otherwise panic("out of range")
end 'main'

function useBufferPair(p (ByteBuffer, Int)) returns Int
	return p.0.length()
end 'useBufferPair'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.a-byte-array-tuple-slot-keeps-the-array-surface-in-a-parameter-default.maxon:10:44: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/managed/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-sibling-files-buffer-array-payload-serves-the-roster-alias-file-first -->
<!-- tier: stdlib -->

A union payload declared with an array-of-buffers alias from another file serves the buffer's members on its elements. The alias file is listed first.
```maxon
// --- file: alias.maxon
typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function seed(x BufArray) returns Int
	return x.count() as Int
end 'seed'

// --- file: main.maxon
union Held
	bufs(b BufArray)
	nothing
end 'Held'

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	let h = Held.bufs(a)
	match h 'k'
		bufs(x) then return try (((try x.get(0) otherwise return 1).length() as Int) + seed(BufArray.create(0))) as ExitCode otherwise panic("out of range")
		nothing then return 0
	end 'k'
end 'main'
```
```exitcode
5
```

<!-- test: a-sibling-files-buffer-array-payload-serves-the-roster-alias-file-last -->
<!-- tier: stdlib -->

The same program with its files listed the other way round: the alias file comes last and the result is the same.
```maxon
// --- file: main.maxon
union Held
	bufs(b BufArray)
	nothing
end 'Held'

function main() returns ExitCode
	var a = BufArray.create(0)
	a.push("hello".toByteArray().managed)
	let h = Held.bufs(a)
	match h 'k'
		bufs(x) then return try (((try x.get(0) otherwise return 1).length() as Int) + seed(BufArray.create(0))) as ExitCode otherwise panic("out of range")
		nothing then return 0
	end 'k'
end 'main'

// --- file: alias.maxon
typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

typealias BufArray = Array with ByteBuffer

function seed(x BufArray) returns Int
	return x.count() as Int
end 'seed'
```
```exitcode
5
```

### A `typealias` for the buffer carries the surface at every declared position

`typealias KeyMemory = __ManagedMemory with Key` denotes the buffer: a value declared with it serves the buffer's list
at a struct field, a declared return and a union payload as it does at a parameter, in the file that declares the alias
and in a sibling file that is listed before or after it. An alias for an array keeps an array's members at the same
positions.

<!-- test: a-buffer-alias-serves-the-roster-at-a-struct-field -->
<!-- tier: stdlib -->

A typealias for the buffer type at a struct field serves the buffer's members, read from outside the type and from a method of it.
```maxon
typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

type Holder
	export var buf as ByteBuffer

	static function create(consumes buf ByteBuffer) returns Self
		return Self{buf: buf}
	end 'create'

	function size() returns Int
		return self.buf.length()
	end 'size'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray().managed)
	return try ((h.buf.length() as Int) + h.size()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: error.a-buffer-alias-at-a-struct-field-refuses-an-array-member -->
<!-- tier: stdlib -->

A typealias for the buffer type at a struct field is refused the array's `count()`.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

type Holder
	export var buf as ByteBuffer

	static function create(consumes buf ByteBuffer) returns Self
		return Self{buf: buf}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray().managed)
	return try h.buf.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.a-buffer-alias-at-a-struct-field-refuses-an-array-member.maxon:14:19: Unsupported: `__ManagedMemory` member 'count' — the compiler provides append/byteAt/capacity/clear/clone/createCursor/elementSize/get/grow/length/remove/set/setLength/slice/swap/swapRemove; that list IS the surface, so nothing else is served here
```

<!-- test: error.an-array-alias-at-a-struct-field-keeps-the-array-surface -->

⭐⭐ **THE OVER-ACCEPTANCE CONTROL, and it is the load-bearing one.** `__ManagedMemory with Byte` and
`Array with Byte` intern to the IDENTICAL instance, so this field's `MaxonType` is the very one the case
above declares — the surface cannot be keyed on it, and only the alias NAME tells the two apart. A fix that
derived the bit from the resolved type, or that handed the buffer roster to every alias-typed field, would
accept this program and nothing would report it.
```maxon
type Holder
	export var buf as ByteArray

	static function create(buf ByteArray) returns Self
		return Self{buf: buf.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray())
	return h.buf.length() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:12:15: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: an-array-alias-at-a-struct-field-still-serves-count -->

The positive control for the case above — the `Array`-aliased field is still USABLE, so its refusal of
`length` is a surface decision and not a broken field read.
```maxon
type Holder
	export var buf as ByteArray

	static function create(buf ByteArray) returns Self
		return Self{buf: buf.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray())
	return try h.buf.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-buffer-alias-serves-the-roster-at-a-declared-return -->
<!-- tier: stdlib -->

A function declared to return a typealias for the buffer type returns a value that serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

function makeBuf() returns ByteBuffer
	return "hello".toByteArray().managed
end 'makeBuf'

function main() returns ExitCode
	return try makeBuf().length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.an-array-alias-at-a-declared-return-keeps-the-array-surface -->

The return door's over-acceptance control, for the field control's exact reason: the two return types are one
`MaxonType`.
```maxon
function makeBuf() returns ByteArray
	return "hello".toByteArray()
end 'makeBuf'

function main() returns ExitCode
	return makeBuf().length() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:7:19: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-buffer-alias-serves-the-roster-at-a-union-payload -->
<!-- tier: stdlib -->

A typealias for the buffer type at a union payload serves the buffer's members when it is matched.
```maxon
typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

union Held
	mem(m ByteBuffer)
	nothing
end 'Held'

function size(h Held) returns Int
	return match h 'k'
		mem(x) gives x.length()
		nothing gives 0
	end 'k'
end 'size'

function main() returns ExitCode
	let h = Held.mem("hello".toByteArray().managed)
	return try size(h) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: an-inner-buffer-alias-serves-the-roster-at-a-struct-field -->
<!-- tier: stdlib -->

A typealias for the buffer declared inside a type serves the buffer's members at the type's field.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder
	export typealias Mem = __ManagedMemory with Byte
	export var buf as Mem

	static function create(consumes buf Mem) returns Self
		return Self{buf: buf}
	end 'create'

	function size() returns Int
		return self.buf.length()
	end 'size'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray().managed)
	return try h.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-cast-of-an-array-to-a-qualified-inner-buffer-alias-is-refused -->
<!-- tier: stdlib -->

A `ByteArray` cannot be retagged as the buffer with `as` when the target is an alias declared inside a type: the message says to build the container with the element type needed.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder
	export typealias Mem = __ManagedMemory with Byte
	export var buf as Mem

	static function create(consumes buf Mem) returns Self
		return Self{buf: buf}
	end 'create'

	function size() returns Int
		return self.buf.length()
	end 'size'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray() as Holder.Mem)
	return try ((h.buf.length() as Int) + h.size()) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3131: <fragment>:18:46: Cannot cast to '__ManagedMemory with Byte': a container's elements have a storage layout of their own, so 'Array with Byte' cannot be retagged as one — build the container with the element type you need, or convert it element by element
```

<!-- test: a-sibling-files-buffer-alias-serves-the-roster-alias-file-first -->
<!-- tier: stdlib -->

A typealias for the buffer declared in one file serves the buffer's members at a struct field and at a parameter in another file. The alias file is listed first.
```maxon
// --- file: alias.maxon

typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

function seed(x ByteBuffer) returns Int
	return x.length()
end 'seed'

// --- file: main.maxon
type Holder
	export var buf as ByteBuffer

	static function create(consumes buf ByteBuffer) returns Self
		return Self{buf: buf}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray().managed)
	return try ((h.buf.length() as Int) + seed("hi".toByteArray().managed)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-sibling-files-buffer-alias-serves-the-roster-alias-file-last -->
<!-- tier: stdlib -->

The same program with its files listed the other way round: the alias file comes last and the result is the same.
```maxon
// --- file: main.maxon
type Holder
	export var buf as ByteBuffer

	static function create(consumes buf ByteBuffer) returns Self
		return Self{buf: buf}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create("hello".toByteArray().managed)
	return try ((h.buf.length() as Int) + seed("hi".toByteArray().managed)) as ExitCode otherwise panic("out of range")
end 'main'

// --- file: alias.maxon

typealias Int = int(i64.min to i64.max)

typealias ByteBuffer = __ManagedMemory with Byte

function seed(x ByteBuffer) returns Int
	return x.length()
end 'seed'
```
```exitcode
7
```

### A buffer alias belongs to its directory

A plain `typealias` is local to its directory, so two directories may each declare `B`, one as the buffer and one as
an array, and each directory's `B` has the members of its own type: neither takes the other's list.

<!-- test: a-contested-alias-takes-each-files-own-buffer-spelling -->
<!-- tier: stdlib -->

Two modules declare `B`, one as the buffer and one as an array, and each module's `B` has its own members: `bufferWidth`'s parameter answers `length` and `arrayWidth`'s answers `count`.
```maxon
// --- file: buffer/buffer.maxon
export typealias Int = int(i64.min to i64.max)

typealias B = __ManagedMemory with Byte

function bufferWidth(m B) returns Int
	return m.length()
end 'bufferWidth'

export function textWidth(t String) returns Int
	return bufferWidth(t.toByteArray().managed)
end 'textWidth'

// --- file: main.maxon
typealias Int2 = int(i64.min to i64.max)

typealias B = Array with Int2

function arrayWidth(xs B) returns Int2
	return xs.count()
end 'arrayWidth'

function main() returns ExitCode
	var xs = B.create(0)
	xs.push(7 as Int2)
	return try ((buffer.textWidth("hello") as Int2) + arrayWidth(xs)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: a-contested-alias-takes-each-files-own-buffer-spelling-at-a-struct-field -->
<!-- tier: stdlib -->

Two modules declare `B`, one as the buffer and one as an array, each at the field of a struct: the buffer answers `length` and the array answers `count`.
```maxon
// --- file: buffer/buffer.maxon
export typealias Int = int(i64.min to i64.max)

typealias B = __ManagedMemory with Byte

type Holder
	export var buf as B

	static function create(consumes buf B) returns Self
		return Self{buf: buf}
	end 'create'
end 'Holder'

export function seed() returns Int
	let h = Holder.create("hello".toByteArray().managed)
	return h.buf.length()
end 'seed'

// --- file: main.maxon
typealias Int2 = int(i64.min to i64.max)

typealias B = Array with Int2

typealias Nums = Array with Int2

type Bag
	export var items as B

	static function create(consumes items Nums) returns Self
		return Self{items: items as B}
	end 'create'
end 'Bag'

function main() returns ExitCode
	var xs = Nums.create(0)
	xs.push(7 as Int2)
	let b = Bag.create(xs)
	return try ((buffer.seed() as Int2) + (b.items.count() as Int2)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

### A generic type argument

`Cell with __ManagedMemory` and `Cell with ByteArray` are one instance, and a `returns U` read through either gives
the value the list of the spelling its argument was written with. Each pair below is the same program in the two
spellings: the buffer spelling reaches `length`, and the `ByteArray` spelling is refused it and answers `count`.

<!-- test: a-generic-arguments-buffer-spelling-reaches-a-substituted-return -->
<!-- tier: stdlib -->

A generic type instantiated with the buffer type returns its parameter's value from a method, and the result serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

type Cell uses U
	export var slot as U

	static function make(consumes slot U) returns Self
		return Self{slot: slot}
	end 'make'

	function get() returns borrowed U
		return slot
	end 'get'
end 'Cell'

typealias BufCell = Cell with ByteBuffer

function main() returns ExitCode
	let c = BufCell.make("hello".toByteArray().managed)
	return try c.get().length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-generic-arguments-array-spelling-keeps-the-array-surface -->

⭐⭐ **THE OVER-ACCEPTANCE CONTROL, and the whole reason the fact may not live on the instance.** This is
the identical program at the identical `GenericInstanceId`; only the ARGUMENT's spelling differs, and it
alone decides the roster.
```maxon
type Cell uses U
	export var slot as U

	static function make(slot U) returns Self where U implements Copyable
		return Self{slot: slot.clone()}
	end 'make'

	function get() returns U where U implements Copyable
		return slot.clone()
	end 'get'
end 'Cell'

typealias BytesCell = Cell with ByteArray

function main() returns ExitCode
	let c = BytesCell.make("hello".toByteArray())
	return c.get().length() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:18:17: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-byte-array-generic-argument-still-serves-count -->

The refusal's positive half — the `Array` roster is not merely withheld from the other spelling, it is
served to this one.
```maxon
type Cell uses U
	export var slot as U

	static function make(slot U) returns Self where U implements Copyable
		return Self{slot: slot.clone()}
	end 'make'

	function get() returns U where U implements Copyable
		return slot.clone()
	end 'get'
end 'Cell'

typealias BytesCell = Cell with ByteArray

function main() returns ExitCode
	let c = BytesCell.make("hello".toByteArray())
	return try c.get().count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-declared-parameter-carries-the-argument-spelling-into-a-substituted-return -->
<!-- tier: stdlib -->

A parameter declared with an instance of a generic type over the buffer type returns a value that serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

type Cell uses U
	export var slot as U

	static function make(consumes slot U) returns Self
		return Self{slot: slot}
	end 'make'

	function get() returns borrowed U
		return slot
	end 'get'
end 'Cell'

typealias BufCell = Cell with ByteBuffer

function peek(c BufCell) returns ExitCode
	return try c.get().length() as ExitCode otherwise panic("out of range")
end 'peek'

function main() returns ExitCode
	let c = BufCell.make("hello".toByteArray().managed)
	return peek(c)
end 'main'
```
```exitcode
5
```

<!-- test: a-generic-field-read-carries-the-argument-spelling -->
<!-- tier: stdlib -->

A field of a generic type instantiated with the buffer type serves the buffer's members when it is read.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

type Cell uses U
	export var slot as U

	static function make(consumes slot U) returns Self
		return Self{slot: slot}
	end 'make'

	function get() returns borrowed U
		return slot
	end 'get'
end 'Cell'

typealias BufCell = Cell with ByteBuffer

function main() returns ExitCode
	let c = BufCell.make("hello".toByteArray().managed)
	return try c.slot.length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: an-inner-alias-return-carries-the-argument-spelling-one-hop-further -->
<!-- tier: stdlib -->

A generic type holding an instance of another generic type over its own parameter is read through a holder and a cell, and the buffer serves the buffer's members.
```maxon
typealias ByteBuffer = __ManagedMemory with Byte

type Cell uses U
	export var slot as U

	static function make(consumes slot U) returns Self
		return Self{slot: slot}
	end 'make'

	function get() returns borrowed U
		return slot
	end 'get'
end 'Cell'

type Holder uses T
	export typealias TCell = Cell with T
	export var cell as TCell

	static function make(consumes cell TCell) returns Self
		return Self{cell: cell}
	end 'make'

	function inner() returns borrowed TCell
		return cell
	end 'inner'
end 'Holder'

typealias BufCell = Cell with ByteBuffer

typealias BufHolder = Holder with ByteBuffer

function main() returns ExitCode
	let h = BufHolder.make(BufCell.make("hello".toByteArray().managed))
	return try h.inner().get().length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.an-inner-alias-return-over-a-byte-array-keeps-the-array-surface -->

The two-hop over-acceptance control. Both hops are the same one `GenericInstanceId` pair as the one-hop
case, so a rule that leaked at either of them would serve the buffer's roster here.
```maxon
type Cell uses U
	export var slot as U

	static function make(slot U) returns Self where U implements Copyable
		return Self{slot: slot.clone()}
	end 'make'

	function get() returns U where U implements Copyable
		return slot.clone()
	end 'get'
end 'Cell'

type Holder uses T
	export typealias TCell = Cell with T
	export var cell as TCell

	static function make(cell TCell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'make'

	function inner() returns TCell where T implements Copyable
		return cell.clone()
	end 'inner'
end 'Holder'

typealias BufCell = Cell with ByteArray

typealias BufHolder = Holder with ByteArray

function main() returns ExitCode
	let h = BufHolder.make(BufCell.make("hello".toByteArray()))
	return h.inner().get().length() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/managed-memory-methods/error.an-inner-alias-return-over-a-byte-array-keeps-the-array-surface.maxon:33:25: Unsupported: `Array` member 'length' — the compiler provides append/appendString/appendWord16/appendWord32/appendWord64/awaitAny/capacity/clear/clone/contains/containsSequence/containsWhere/count/createIterator/cursor/dropEmpty/equals/filter/first/get/growFilled/hash/insert/isEmpty/last/map/pop/push/readWord16/readWord32/readWord64/refill/remove/reserve/resize/set/slice/swapRemove/truncate/writeWord16/writeWord32/writeWord64; that list IS the surface, so nothing else is served here
```

<!-- test: a-two-hop-byte-array-argument-still-serves-count -->

And its positive half, so the two-hop refusal is a roster boundary rather than a lost value.
```maxon
type Cell uses U
	export var slot as U

	static function make(slot U) returns Self where U implements Copyable
		return Self{slot: slot.clone()}
	end 'make'

	function get() returns U where U implements Copyable
		return slot.clone()
	end 'get'
end 'Cell'

type Holder uses T
	export typealias TCell = Cell with T
	export var cell as TCell

	static function make(cell TCell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'make'

	function inner() returns TCell where T implements Copyable
		return cell.clone()
	end 'inner'
end 'Holder'

typealias BufCell = Cell with ByteArray

typealias BufHolder = Holder with ByteArray

function main() returns ExitCode
	let h = BufHolder.make(BufCell.make("hello".toByteArray()))
	return try h.inner().get().count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

## The two buffer members the corpus keeps to itself

<!-- test: error.buffer-toCString-is-library-tier -->
### `toCString()` is LIBRARY-TIER

A user file never reaches this member: the `.managed` read that would hand it a buffer is refused first, with
**E3185**, because a raw buffer is reachable only from a source file under `stdlib/` or `runtime/`.

⭐⭐ **A `cstring` IS A RAW ADDRESS WITH NO OWNER, AND THAT IS THE TYPE'S CONTRACT RATHER THAN A GAP** —
no length, no capacity, no refcount, and no drop that could reclaim it. `__mm_to_cstring` hands the
receiver's own buffer back when `buffer[length]` is already 0 and COPIES otherwise, and the copy is the
half nothing owns. A zero-copy view is exactly the receiver whose next byte belongs to its parent, so the
slice below takes the copy path on ordinary input, and the copy is never reclaimed.

⇒ The member stays on the buffer roster, because the corpus DOES call it (`stdlib/String.maxon`'s
`cstr()`), and only library code can name a buffer to call it on. The ownership question belongs to whatever
gives `cstring` a producer and a consumer; while nothing does, no user program can be the one that asks it.
```maxon
function main() returns ExitCode
	let bytes = "abcd".toByteArray()
	let sub = try bytes.slice(0, endIndex: 2).toArray() otherwise panic("slice: 0..2 of a length-4 array")
	let p = sub.managed
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:5:14: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
```

<!-- test: error.buffer-makeCharFromBytes-is-library-tier -->
### `makeCharFromBytes(pos, len)` is LIBRARY-TIER

A user file is refused at the first raw door it names — here the `__ManagedMemory` type — with **E3185**.

The same gate, and the second member behind it. Its corpus declaration is an unmarked function
(`stdlib/String.maxon:321`) whose stated contract is *"callers must guarantee `pos + len <=
byteLength()`"* — a PRECONDITION, so the graph it forwards to (`__char_at`, the one door a `Character` is
born through) copies the window without checking it. `__char_at` is shared with `for c in s`, whose window
comes from the segmenter and is in range by construction, so the check does not belong inside it. The window
below runs a billion bytes past a two-byte buffer, and the copy would walk off it; library code is trusted
with the precondition, and a user file cannot name a buffer to break it.
```maxon
function main() returns ExitCode
	let mm = try __ManagedMemory.create(4, elementSize: 1) otherwise return 1
	try mm.setLength(2) otherwise return 2
	let c = mm.makeCharFromBytes(0, len: 1000000000)
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:3:15: '__ManagedMemory' named outside the library tiers: the raw buffer type is nameable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use 'Array'
```

## A Bare `managed` Is The Receiver's Buffer

<!-- test: error.a-buffer-appended-to-itself-through-self-is-refused -->
<!-- tier: stdlib -->
The receiver's buffer appended to itself, the receiver spelled `self.managed` and the argument bare: the argument is the
receiver's own buffer, which the call changes, so the two names reach one place (`E3186`), and the bare field is lent, not
owned, so the call cannot take it (`E3900`).
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

extension Array
	function doubled(mutates self) returns Int
		self.managed.append(managed)
		return managed.length() as Int
	end 'doubled'
end 'Array'

function main() returns ExitCode
	var a = Ints.create(0)
	a.push(1)
	a.push(2)
	return try a.doubled() as ExitCode otherwise panic("a count of two elements doubled fits an exit code")
end 'main'
```
```maxoncstderr
error E3186: specs/managed-memory-methods/error.a-buffer-appended-to-itself-through-self-is-refused.maxon:8:23: 'self' and 'self' overlap, and 'self' is passed mutates, so the callee would reach one place through two names; pass separate values
error E3900: specs/managed-memory-methods/error.a-buffer-appended-to-itself-through-self-is-refused.maxon:8:23: 'self' is borrowed, not owned, so it cannot be moved into parameter 'other'; use 'self.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-buffer-appended-to-itself-bare-is-refused-as-through-self -->
<!-- tier: stdlib -->
The same append with the receiver spelled bare: a bare `managed` is the receiver's own buffer, read as `self.managed` is, so
the call is refused in the same words and at the same place.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

extension Array
	function doubled(mutates self) returns Int
		managed.append(managed)
		return managed.length() as Int
	end 'doubled'
end 'Array'

function main() returns ExitCode
	var a = Ints.create(0)
	a.push(1)
	a.push(2)
	return try a.doubled() as ExitCode otherwise panic("a count of two elements doubled fits an exit code")
end 'main'
```
```maxoncstderr
error E3186: specs/managed-memory-methods/error.a-buffer-appended-to-itself-bare-is-refused-as-through-self.maxon:8:18: 'self' and 'self' overlap, and 'self' is passed mutates, so the callee would reach one place through two names; pass separate values
error E3900: specs/managed-memory-methods/error.a-buffer-appended-to-itself-bare-is-refused-as-through-self.maxon:8:18: 'self' is borrowed, not owned, so it cannot be moved into parameter 'other'; use 'self.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-byte-read-of-a-buffer-of-the-element-is-refused-bare-and-through-self -->
<!-- tier: stdlib -->
`byteAt` of the receiver's buffer in an extension of `Array`, bare and through `self`: the element is the extension's type
parameter, which may be stored as a pointer, so both spellings are refused (`E3110`). Their `length()` answers alike, as
`a-bare-managed-answers-as-self-managed-in-an-extension-of-array` pins.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

extension Array
	function survey() returns Int
		let bare = managed.length() as Int
		let viaSelf = self.managed.length() as Int
		let bareByte = (try managed.byteAt(0) otherwise 255) as Int
		let selfByte = (try self.managed.byteAt(0) otherwise 255) as Int
		print("len={bare}/{viaSelf} byte={bareByte}/{selfByte}\n")
		return 0
	end 'survey'
end 'Array'

function main() returns ExitCode
	var a = Ints.create(0)
	a.push(7)
	a.push(9)
	return try a.survey() as ExitCode otherwise panic("the survey returns 0")
end 'main'
```
```maxoncstderr
error E3110: <fragment>:10:31: 'managed.byteAt' cannot address the bytes of an element of 'Element': a managed element is stored as a POINTER, so those bytes are a heap ADDRESS, not data — reading them discloses one and writing them corrupts it. Raw byte access is for a buffer of trivial elements
error E3110: <fragment>:11:36: 'managed.byteAt' cannot address the bytes of an element of 'Element': a managed element is stored as a POINTER, so those bytes are a heap ADDRESS, not data — reading them discloses one and writing them corrupts it. Raw byte access is for a buffer of trivial elements
```

<!-- test: a-bare-managed-answers-as-self-managed-in-an-extension-of-array -->
<!-- tier: stdlib -->
A view of the receiver's type is read as a field of it is, bare or through `self`: the two spellings are one read, so they answer
alike, and the bare one has no door of its own.
```maxon
typealias Counts = Array with Count

extension Array
	function survey() returns Count
		let bare = managed.length()
		let viaSelf = self.managed.length()
		print("{bare}/{viaSelf}\n")
		return bare
	end 'survey'
end 'Array'

function main() returns ExitCode
	var a = Counts.create(0)
	a.push(7)
	a.push(9)
	_ = a.survey()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2/2
```

<!-- test: a-bare-managed-is-the-receivers-buffer-in-a-closure-of-an-extension -->
<!-- tier: stdlib -->
A closure in a method captures the receiver as it does for `self` written out, and a bare name of a view of it reads the view of what
the closure captured.
```maxon
typealias Counts = Array with Count

typealias Reader = function() returns Count

function apply(f Reader) returns Count
	return f()
end 'apply'

extension Array
	function lengths() returns Count
		let bare = apply(function() gives managed.length())
		let viaSelf = apply(function() gives self.managed.length())
		print("{bare}/{viaSelf}\n")
		return bare
	end 'lengths'
end 'Array'

function main() returns ExitCode
	var a = Counts.create(0)
	a.push(7)
	a.push(9)
	_ = a.lengths()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2/2
```

<!-- test: a-bare-managed-writes-through-the-receivers-buffer -->
<!-- tier: stdlib -->
The bare view is the receiver's own buffer, so a write through it is a write of the receiver, as `self.managed` is.
```maxon
typealias Counts = Array with Count

extension Array
	function grown(mutates self) returns bool
		managed.grow(16)
		return managed.capacity() >= 16
	end 'grown'
end 'Array'

function main() returns ExitCode
	var a = Counts.create(0)
	a.push(7)
	print("{a.grown()} {a.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true 1
```

<!-- test: error.a-bare-managed-outside-the-library-tiers-is-refused-as-self-managed-is -->
A bare name of a view of the receiver is refused outside the library tiers with the refusal of the member read through `self`, since
one predicate decides which members of the receiver's type a field read names.
```maxon
typealias Counts = Array with Count

extension Array
	function survey() returns Count
		return managed.length()
	end 'survey'

	function surveyAgain() returns Count
		return self.managed.length()
	end 'surveyAgain'
end 'Array'

function main() returns ExitCode
	var a = Counts.create(0)
	_ = a.survey()
	_ = a.surveyAgain()
	return 0
end 'main'
```
```maxoncstderr
error E3185: <fragment>:6:10: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
error E3185: <fragment>:10:15: '.managed' read from outside the library tiers: a value's raw '__ManagedMemory' buffer is reachable only from a source file in the stdlib/ or runtime/ the running compiler compiles with, or in the maxon-bin/ of the checkout that built it or pins it as its seed — use the 'Array' methods
```

<!-- test: a-bare-inner-answers-as-self-inner-in-an-extension-of-promise -->
<!-- tier: stdlib -->
The view of a promise, its green thread's handle, is read bare as it is through `self`, from the same predicate, and answers alike.
```maxon
function make(n Count) returns Count
	return n
end 'make'

extension Promise
	function agrees() returns bool
		return inner == self.inner and inner != 0
	end 'agrees'
end 'Promise'

function main() returns ExitCode
	let p = async make(1)
	print("{p.agrees()}\n")
	_ = await p
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```
