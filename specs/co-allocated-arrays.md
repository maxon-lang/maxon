---
feature: co-allocated-arrays
status: stable
keywords: [array, fixed array, buffer, allocation, co-allocation, copy-on-write, view, clone, leak, element destructor]
category: memory
---
# Co-allocated array buffers

## Documentation

An array created with a known capacity whose elements take at most 232 bytes holds its element buffer in the same
allocation as its record, which is three words: creating it is one allocation and dropping it is one free, and a capacity
past that is two. The deep copy of an array of managed elements and a `__ManagedMemory` created with a capacity are such
creations. A `FixedArray` created by `create()` or `create(n)` follows the same bound. One built from a literal, and the
result of `clone` or a copy-before-write of one, follows it too.

An array or a fixed array of a constant size that a function only reads and writes lives in the function's frame and
allocates nothing.

The buffer stays an ordinary buffer to everything that reads the record. Writing it in place, growing it past its
capacity (which moves it to an allocation of its own), detaching it and releasing it all behave as they do for an
array whose buffer is separate. A slice of an array is a view that borrows the array, so it cannot outlive it and the array
cannot change while it is held; `toArray()` copies the window into a new array, and `clone` copies the whole.

## Tests

<!-- test: a-fixed-array-of-a-constant-size-made-in-a-function-allocates-nothing -->
A fixed array of a constant size that a function makes only to read and write allocates nothing
`Planes.create()` read and written only in `churn` lives in the function's frame, so the window around the call counts no
allocation and no free.
```maxon
typealias Word = bits(64)

typealias Planes = FixedArray with 8 Word

function churn() returns Word
	var planes = Planes.create()
	planes.set(3, value: 40)
	return planes.get(3)
end 'churn'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let value = churn()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if value != 40 'value'
		return 1
	end 'value'
	if allocs != 0 'allocs'
		return 2
	end 'allocs'
	if frees != 0 'frees'
		return 3
	end 'frees'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-larger-fixed-array-of-a-constant-size-lives-in-the-frame-as-well -->
…and a larger one, of 512 bytes, lives in the frame as well
A fixed array of a constant size is a frame area at 512 bytes as it is at 64, so the window counts no allocation and no free.
```maxon
typealias Word = bits(64)

typealias Wide = FixedArray with 64 Word

function churn() returns Word
	var wide = Wide.create()
	wide.set(63, value: 7)
	return wide.get(63)
end 'churn'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let value = churn()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if value != 7 'value'
		return 1
	end 'value'
	if allocs != 0 'allocs'
		return 2
	end 'allocs'
	if frees != 0 'frees'
		return 3
	end 'frees'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-runtime-sized-fixed-array-past-232-bytes-is-a-box-and-a-buffer -->
A runtime-sized fixed array past 232 bytes is a box and a buffer, at any size
A fixed array made for a count the program is told keeps its box and its buffer in one allocation only while the elements
take at most 232 bytes. At 352 bytes, and at 40000, past the largest of the heap's classes, the box and the buffer are two
allocations and two frees. Both ends of the large one are zero and writable.
```maxon
typealias Bytes = FixedArray with Byte

function churn(count Count) returns Byte
	var bytes = Bytes.create(count)
	let first = try bytes.get(0) otherwise panic("first")
	let lastIndex = try (count - 1) as ElementIndex otherwise panic("last index")
	let last = try bytes.get(lastIndex) otherwise panic("last")
	try bytes.set(lastIndex, value: 9) otherwise panic("set")
	return try first + last + (try bytes.get(lastIndex) otherwise panic("read")) otherwise panic("a byte sum")
end 'churn'

function allocationsOf(count Count) returns (Byte, HeapCount, HeapCount)
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let value = churn(count)
	return (value, try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls"), try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls"))
end 'allocationsOf'

function main() returns ExitCode
	let (smallValue, smallAllocs, smallFrees) = allocationsOf(352)
	let (largeValue, largeAllocs, largeFrees) = allocationsOf(40000)
	if smallValue != 9 or largeValue != 9 'value'
		return 1
	end 'value'
	if smallAllocs != 2 or largeAllocs != 2 'allocs'
		return 2
	end 'allocs'
	if smallFrees != 2 or largeFrees != 2 'frees'
		return 3
	end 'frees'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-recycled-fixed-array-reads-zero-at-a-slab-class-and-past-the-slabs -->
A freed fixed array's allocation is handed to the next creation. At 400 bytes it is a slab class and at 40000 bytes
it is an operating-system mapping; either way the new array must not see the old one's elements.
```maxon
typealias Word = bits(64)

typealias Cells = FixedArray with Word

function dirty(count ElementIndex) returns Word
	var cells = Cells.create(count)
	try cells.set(0, value: 0xFFFF) otherwise panic("set")
	try cells.set(try count - 1 otherwise panic("out of range"), value: 0xEEEE) otherwise panic("set")
	return try cells.get(0) otherwise panic("get")
end 'dirty'

function seenInFresh(count ElementIndex) returns Word
	let cells = Cells.create(count)
	var seen = 0 as Word
	for at in 0 upto count 'each'
		seen = seen or (try cells.get(at) otherwise panic("get"))
	end 'each'
	return seen
end 'seenInFresh'

function check(count ElementIndex) returns ExitCode
	var round = 0 as Count
	while round < 20 'rounds'
		if dirty(count) != 0xFFFF 'dirty'
			return 1
		end 'dirty'
		if seenInFresh(count) != 0 'fresh'
			return 2
		end 'fresh'
		round = round + 1
	end 'rounds'
	return 0
end 'check'

function main() returns ExitCode
	let slabClass = check(50)
	if slabClass != 0 'slabClass'
		return slabClass
	end 'slabClass'
	return check(5000)
end 'main'
```
```exitcode
0
```

<!-- test: a-clone-of-a-record-holding-a-large-fixed-array-copies-its-elements -->
A clone of a record holding a fixed array copies the elements rather than viewing them, at 400 bytes and at 40000:
writing either side leaves the other alone.
```maxon
typealias Word = bits(64)

typealias Cells = FixedArray with Word

type Holder
	export var cells as Cells

	static function around(count ElementIndex) returns Self
		var cells = Cells.create(count)
		try cells.set(1, value: 5) otherwise panic("set")
		let last = try (count - 1) as ElementIndex otherwise panic("last index")
		try cells.set(last, value: 6) otherwise panic("set")
		return Self{cells: cells}
	end 'around'
end 'Holder'

function check(count ElementIndex) returns ExitCode
	let last = try (count - 1) as ElementIndex otherwise panic("last index")
	var original = Holder.around(count)
	var copy = original.clone()
	try copy.cells.set(1, value: 99) otherwise panic("set")
	try original.cells.set(last, value: 77) otherwise panic("set")
	if (try original.cells.get(1) otherwise 0) != 5 or (try original.cells.get(last) otherwise 0) != 77 'original'
		return 1
	end 'original'
	if (try copy.cells.get(1) otherwise 0) != 99 or (try copy.cells.get(last) otherwise 0) != 6 'copy'
		return 2
	end 'copy'
	return 0
end 'check'

function main() returns ExitCode
	let slabClass = check(50)
	if slabClass != 0 'slabClass'
		return slabClass
	end 'slabClass'
	return check(5000)
end 'main'
```
```exitcode
0
```

<!-- test: a-large-fixed-array-a-service-holds-is-copied-before-a-reader-writes-it -->
A fixed array that a service holds reaches a reader as a copy, at 400 bytes and at 40000: the reader writes its copy and the
service's array keeps its elements.
```maxon
typealias Word = bits(64)

typealias Cells = FixedArray with Word

service Settings has stopPolicy Drain
	var cells as Cells

	static function create(count ElementIndex) returns Self
		var cells = Cells.create(count)
		try cells.set(1, value: 5) otherwise panic("set")
		return Self{cells: cells}
	end 'create'

	export function snapshot() returns Cells
		return self.cells.clone()
	end 'snapshot'

	export function at(index ElementIndex) returns Word
		return try self.cells.get(index) otherwise 0
	end 'at'
end 'Settings'

function check(count ElementIndex) returns ExitCode
	let settings = spawn Settings.create(count)
	var mine = try await settings.snapshot() otherwise panic("snapshot")
	try mine.set(1, value: 9) otherwise panic("set")
	try mine.set(2, value: 4) otherwise panic("set")
	let held1 = try await settings.at(1) otherwise 99
	let held2 = try await settings.at(2) otherwise 99
	settings.stop()
	if held1 != 5 or held2 != 0 'frozen'
		return 1
	end 'frozen'
	if (try mine.get(1) otherwise 0) != 9 or (try mine.get(2) otherwise 0) != 4 'copy'
		return 2
	end 'copy'
	return 0
end 'check'

function main() returns ExitCode
	let slabClass = check(50)
	if slabClass != 0 'slabClass'
		return slabClass
	end 'slabClass'
	return check(5000)
end 'main'
```
```exitcode
0
```

<!-- test: a-large-fixed-array-crosses-to-a-service-and-is-written-there -->
A move proves the record sole, so a fixed array of 400 bytes or of 40000 crosses to a service with its elements, the
service writes it in place, and it is released there once.
```maxon
typealias Word = bits(64)

typealias Cells = FixedArray with Word

service Keeper has stopPolicy Drain
	var cells as Cells

	static function create() returns Self
		return Self{cells: Cells.create(1)}
	end 'create'

	export function adopt(mutates self, consumes incoming Cells, last ElementIndex) returns Word
		self.cells = incoming
		try self.cells.set(last, value: 7) otherwise panic("set")
		return (try self.cells.get(1) otherwise 0) + (try self.cells.get(last) otherwise 0)
	end 'adopt'
end 'Keeper'

function check(count ElementIndex) returns ExitCode
	let keeper = spawn Keeper.create()
	var cells = Cells.create(count) as Cells
	let lastIndex = try (count - 1) as ElementIndex otherwise panic("last index")
	try cells.set(1, value: 5) otherwise panic("set")
	let total = try await keeper.adopt(cells, last: lastIndex) otherwise 0
	keeper.stop()
	if total != 12 'total'
		return 1
	end 'total'
	return 0
end 'check'

function main() returns ExitCode
	let slabClass = check(50)
	if slabClass != 0 'slabClass'
		return slabClass
	end 'slabClass'
	return check(5000)
end 'main'
```
```exitcode
0
```

<!-- test: a-recycled-co-allocated-array-reads-zero -->
A freed array's box is handed to the next creation; the new array must not see the old one's elements, in the
buffer or in the record.
```maxon
typealias Word = bits(64)

typealias Planes = FixedArray with 8 Word

function dirty() returns Word
	var planes = Planes.create()
	planes.set(0, value: 0xFFFF)
	planes.set(7, value: 0xEEEE)
	return planes.get(0)
end 'dirty'

function sumOfFresh() returns Word
	let planes = Planes.create()
	return planes.get(0) or planes.get(1) or planes.get(2) or planes.get(3) or planes.get(4) or planes.get(5) or planes.get(6) or planes.get(7)
end 'sumOfFresh'

function main() returns ExitCode
	var round = 0 as Word
	while round < 200 'rounds'
		if dirty() != 0xFFFF 'dirty'
			return 1
		end 'dirty'
		if sumOfFresh() != 0 'fresh'
			return 2
		end 'fresh'
		round = round + 1
	end 'rounds'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-packed-fixed-array-made-in-a-function-allocates-nothing -->
A packed fixed array that a function makes only to read and write allocates nothing
A fixed array of sixteen `bool` elements that `churn` makes and reads lives in the frame, so the window around the call
counts no allocation.
```maxon
typealias Flags = FixedArray with 16 bool

function churn() returns bool
	var flags = Flags.create()
	flags.set(3, value: true)
	flags.set(15, value: true)
	return flags.get(3) and flags.get(15) and not flags.get(4)
end 'churn'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let ok = churn()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if not ok 'bits'
		return 1
	end 'bits'
	if allocs != 0 'allocs'
		return 2
	end 'allocs'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-sized-byte-fixed-array-is-as-large-as-its-bytes -->
A fixed array whose type states its length of 300 bytes asks the heap for as many bytes as a runtime-sized `create(300)`
does, and at least its 300 elements. **If the sized form's record is larger than the runtime-sized one's, its elements are
not one byte each.** Each array is moved into a holder, so neither is a frame area.
```maxon
typealias Wide = FixedArray with 300 Byte

typealias Runtime = FixedArray with Byte

typealias WideHolder = Array with Wide

typealias RuntimeHolder = Array with Runtime

function sized() returns Wide
	var wide = Wide.create()
	wide.set(299, value: 5)
	return wide
end 'sized'

function launder(n ElementIndex) returns ElementIndex
	return n
end 'launder'

function runtime() returns Runtime
	var bytes = Runtime.create(launder(300))
	try bytes.set(299, value: 5) otherwise panic("set")
	return bytes
end 'runtime'

function main() returns ExitCode
	var wides = WideHolder.create(0)
	var runtimes = RuntimeHolder.create(0)
	let before = HeapStats.threadBytes()
	wides.push(sized())
	let afterSized = HeapStats.threadBytes()
	runtimes.push(runtime())
	let afterRuntime = HeapStats.threadBytes()
	let sizedBytes = try afterSized - before otherwise panic("a counter falls")
	let runtimeBytes = try afterRuntime - afterSized otherwise panic("a counter falls")
	let wide = wides.get(0)
	let bytes = runtimes.get(0)
	if wide.get(299) != 5 or (try bytes.get(299) otherwise 0) != 5 'values'
		return 1
	end 'values'
	if sizedBytes < 300 'elements'
		return 2
	end 'elements'
	if sizedBytes != runtimeBytes 'same'
		return 3
	end 'same'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-sized-fixed-array-is-as-large-as-its-elements-at-every-width -->
A sized fixed array asks the heap for its elements at their own width: a `bool` and a range that fits a byte take one byte,
a 16-bit integer two and a 32-bit integer four. A hundred 16-bit elements take 100 bytes more than a hundred of one byte,
and a hundred 32-bit ones 300 more, and elements of one width take the same bytes whatever their range. Each array is moved into a holder, so none
is a frame area.
```maxon
typealias Half = int(0 to 65535)

typealias Wide = int(0 to u32.max)

typealias Crumb = int(0 to 3)

typealias Nibble = int(0 to 15)

typealias Halves = FixedArray with 100 Half

typealias Wides = FixedArray with 100 Wide

typealias Flags = FixedArray with 100 bool

typealias Crumbs = FixedArray with 100 Crumb

typealias Nibbles = FixedArray with 100 Nibble

typealias HalvesHolder = Array with Halves

typealias WidesHolder = Array with Wides

typealias FlagsHolder = Array with Flags

typealias CrumbsHolder = Array with Crumbs

typealias NibblesHolder = Array with Nibbles

function halves() returns Halves
	var cells = Halves.create()
	cells.set(99, value: 7)
	return cells
end 'halves'

function wides() returns Wides
	var cells = Wides.create()
	cells.set(99, value: 7)
	return cells
end 'wides'

function flags() returns Flags
	var cells = Flags.create()
	cells.set(99, value: true)
	return cells
end 'flags'

function crumbs() returns Crumbs
	var cells = Crumbs.create()
	cells.set(99, value: 3)
	return cells
end 'crumbs'

function nibbles() returns Nibbles
	var cells = Nibbles.create()
	cells.set(99, value: 15)
	return cells
end 'nibbles'

function main() returns ExitCode
	var halvesHeld = HalvesHolder.create(0)
	var widesHeld = WidesHolder.create(0)
	var flagsHeld = FlagsHolder.create(0)
	var crumbsHeld = CrumbsHolder.create(0)
	var nibblesHeld = NibblesHolder.create(0)
	let start = HeapStats.threadBytes()
	halvesHeld.push(halves())
	let afterHalves = HeapStats.threadBytes()
	widesHeld.push(wides())
	let afterWides = HeapStats.threadBytes()
	flagsHeld.push(flags())
	let afterFlags = HeapStats.threadBytes()
	crumbsHeld.push(crumbs())
	let afterCrumbs = HeapStats.threadBytes()
	nibblesHeld.push(nibbles())
	let afterNibbles = HeapStats.threadBytes()
	let halfBytes = try afterHalves - start otherwise panic("a counter falls")
	let wideBytes = try afterWides - afterHalves otherwise panic("a counter falls")
	let flagBytes = try afterFlags - afterWides otherwise panic("a counter falls")
	let crumbBytes = try afterCrumbs - afterFlags otherwise panic("a counter falls")
	let nibbleBytes = try afterNibbles - afterCrumbs otherwise panic("a counter falls")
	if halvesHeld.get(0).get(99) != 7 or widesHeld.get(0).get(99) != 7 or not flagsHeld.get(0).get(99) or crumbsHeld.get(0).get(99) != 3 or nibblesHeld.get(0).get(99) != 15 'values'
		return 1
	end 'values'
	if flagBytes != crumbBytes or nibbleBytes != crumbBytes 'bytes'
		return 2
	end 'bytes'
	if (try halfBytes - crumbBytes otherwise 0) != 100 'halves'
		return 3
	end 'halves'
	if (try wideBytes - crumbBytes otherwise 0) != 300 'wides'
		return 4
	end 'wides'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-generic-born-array-is-as-large-as-its-elements-at-every-width -->
An array a shared generic body creates with a known capacity asks the heap for its elements at the width the instantiation
binds, the bytes the same array takes when a concrete body creates it: a hundred `Byte`s, a hundred `bool`s and a hundred
2-bit-range elements take the same bytes, and a hundred 16-bit elements take 100 more.
**If a shared body stamps a machine word per element instead, the byte-sized elements take as many bytes as the words.**
Each record is moved into a holder, so none is a frame area.
```maxon
typealias Half = int(0 to 65535)

typealias Crumb = int(0 to 3)

type Cells uses Element
	typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(100, zeroed: false)}
	end 'create'
end 'Cells'

typealias ByteCells = Cells with Byte

typealias HalfCells = Cells with Half

typealias FlagCells = Cells with bool

typealias CrumbCells = Cells with Crumb

typealias ByteHolder = Array with ByteCells

typealias HalfHolder = Array with HalfCells

typealias FlagHolder = Array with FlagCells

typealias CrumbHolder = Array with CrumbCells

function main() returns ExitCode
	var byteHeld = ByteHolder.create(0)
	var halfHeld = HalfHolder.create(0)
	var flagHeld = FlagHolder.create(0)
	var crumbHeld = CrumbHolder.create(0)
	let start = HeapStats.threadBytes()
	byteHeld.push(ByteCells.create())
	let afterBytes = HeapStats.threadBytes()
	halfHeld.push(HalfCells.create())
	let afterHalves = HeapStats.threadBytes()
	flagHeld.push(FlagCells.create())
	let afterFlags = HeapStats.threadBytes()
	crumbHeld.push(CrumbCells.create())
	let afterCrumbs = HeapStats.threadBytes()
	let byteBytes = try afterBytes - start otherwise panic("a counter falls")
	let halfBytes = try afterHalves - afterBytes otherwise panic("a counter falls")
	let flagBytes = try afterFlags - afterHalves otherwise panic("a counter falls")
	let crumbBytes = try afterCrumbs - afterFlags otherwise panic("a counter falls")
	if byteHeld.get(0).items.capacity() < 100 or halfHeld.get(0).items.capacity() < 100 or flagHeld.get(0).items.capacity() < 100 or crumbHeld.get(0).items.capacity() < 100 'capacities'
		return 1
	end 'capacities'
	if crumbBytes != byteBytes or flagBytes != byteBytes 'widths'
		return 2
	end 'widths'
	if (try halfBytes - byteBytes otherwise 0) != 100 'wider'
		return 3
	end 'wider'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-sized-memory-is-one-allocation -->
<!-- tier: stdlib -->
A buffer of a stated element type, `Mem.create(capacity, elementSize: n)`, is the sized creation the standard library's own buffers use, and is one allocation with its one free.
```maxon
typealias Mem = __ManagedMemory with Byte

function churn() returns ExitCode
	var memory = try Mem.create(16, elementSize: 1) otherwise return 1
	memory.setLength(16)
	let bytes = ByteArray.init(memory)
	return try bytes.count() as ExitCode otherwise panic("a small count")
end 'churn'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let result = churn()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if result != 16 'length'
		return 1
	end 'length'
	if allocs != 1 'allocs'
		return 2
	end 'allocs'
	if frees != 1 'frees'
		return 3
	end 'frees'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: growing-past-the-co-allocated-capacity-moves-the-buffer-and-frees-cleanly -->
<!-- tier: stdlib -->
The record keeps its identity while its buffer leaves the allocation it was born in; the elements survive the move
and the whole thing is released with no leak.
```maxon
typealias Mem = __ManagedMemory with Byte

typealias Total = int(0 to u64.max)

function main() returns ExitCode
	var memory = try Mem.create(8, elementSize: 1) otherwise return 1
	memory.setLength(8)
	var bytes = ByteArray.init(memory)
	var index = 0 as Total
	while index < 8 'fill'
		try bytes.set(index as ElementIndex, value: index as Byte) otherwise return 3
		index = index + 1
	end 'fill'
	while index < 200 'grow'
		bytes.push(index as Byte)
		index = index + 1
	end 'grow'
	if bytes.count() != 200 'count'
		return 4
	end 'count'
	var total = 0 as Total
	for byte in bytes 'sum'
		total = try total + (byte as Total) otherwise panic("a small total")
	end 'sum'
	if total != 19900 'total'
		return 5
	end 'total'
	bytes.reserve(5000)
	bytes.push(1)
	if bytes.count() != 201 'last'
		return 6
	end 'last'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-clone-of-a-co-allocated-array-is-independent-in-both-directions -->
<!-- tier: stdlib -->
`clone` copies a co-allocated array rather than viewing it, so a write on either side never reaches the other.
```maxon
typealias Mem = __ManagedMemory with Byte

function main() returns ExitCode
	var memory = try Mem.create(8, elementSize: 1) otherwise return 1
	memory.setLength(8)
	var original = ByteArray.init(memory)
	try original.set(0, value: 10) otherwise return 3
	try original.set(1, value: 11) otherwise return 3
	var copy = original.clone()
	try copy.set(0, value: 99) otherwise return 4
	try original.set(1, value: 77) otherwise return 5
	let originalFirst = try original.get(0) otherwise return 6
	let originalSecond = try original.get(1) otherwise return 6
	let copyFirst = try copy.get(0) otherwise return 7
	let copySecond = try copy.get(1) otherwise return 7
	if originalFirst != 10 or originalSecond != 77 'original'
		return 8
	end 'original'
	if copyFirst != 99 or copySecond != 11 'copy'
		return 9
	end 'copy'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-clone-of-a-co-allocated-array-is-one-allocation -->
<!-- tier: stdlib -->
```maxon
typealias Mem = __ManagedMemory with Byte

function main() returns ExitCode
	var memory = try Mem.create(8, elementSize: 1) otherwise return 1
	memory.setLength(8)
	let original = ByteArray.init(memory)
	let allocsBefore = HeapStats.threadAllocations()
	let copy = original.clone()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if copy.count() != 8 'count'
		return 3
	end 'count'
	if allocs != 1 'allocs'
		return 4
	end 'allocs'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-copied-slice-outlives-the-array-it-was-cut-from -->
<!-- tier: stdlib -->
A copied slice outlives the array it was cut from
`toArray()` of a slice is a copy that owns its bytes. The array that the slice was cut from is released before the copy is
read and written.
```maxon
typealias Mem = __ManagedMemory with Byte

function cut() returns ByteArray
	var memory = try Mem.create(8, elementSize: 1) otherwise panic("create")
	memory.setLength(8)
	var source = ByteArray.init(memory)
	try source.set(2, value: 20) otherwise panic("set")
	try source.set(3, value: 30) otherwise panic("set")
	try source.set(4, value: 40) otherwise panic("set")
	return (try source.slice(2, endIndex: 5) otherwise panic("slice")).toArray()
end 'cut'

function main() returns ExitCode
	var part = cut()
	if part.count() != 3 'count'
		return 1
	end 'count'
	let first = part.get(0)
	let last = part.get(2)
	if first != 20 or last != 40 'bytes'
		return 3
	end 'bytes'
	part.push(50)
	part.set(0, value: 21)
	let pushed = part.get(3)
	let rewritten = part.get(0)
	if pushed != 50 or rewritten != 21 'written'
		return 6
	end 'written'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.writing-an-array-while-a-slice-of-it-is-held-is-refused -->
<!-- tier: stdlib -->
Writing an array while a slice of it is held is refused
A slice holds a borrow of the array it was cut from until its scope ends, so a `set` or a `push` on `source` while `part` is
still held is refused (E3186), and the elements `part` reads cannot change under it.
```maxon
typealias Mem = __ManagedMemory with Byte

function main() returns ExitCode
	var memory = try Mem.create(8, elementSize: 1) otherwise return 1
	memory.setLength(8)
	var source = ByteArray.init(memory)
	try source.set(1, value: 5) otherwise return 3
	let part = try source.slice(0, endIndex: 4) otherwise return 4
	try source.set(1, value: 6) otherwise return 5
	source.push(9)
	let seen = try part.get(1) otherwise return 6
	if seen != 5 'sliceUnchanged'
		return 7
	end 'sliceUnchanged'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:10:6: 'source' is borrowed by 'part', which holds a borrow of it until its scope ends, so 'source' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: <fragment>:11:2: 'source' is borrowed by 'part', which holds a borrow of it until its scope ends, so 'source' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
```

<!-- test: an-immortal-literal-array-clones-and-detaches-as-before -->
A constant array literal is image data, not a co-allocation; cloning it and writing the clone still copies.
```maxon
function main() returns ExitCode
	let literal = b"hello"
	var copy = literal.clone()
	try copy.set(0, value: 72) otherwise return 1
	let original = try literal.get(0) otherwise return 2
	let changed = try copy.get(0) otherwise return 3
	if original != 104 or changed != 72 'bytes'
		return 4
	end 'bytes'
	copy.push(33)
	if copy.count() != 6 'count'
		return 5
	end 'count'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-deep-clone-of-managed-elements-is-one-allocation-plus-its-elements -->
The deep copy of an array of Strings longer than 15 bytes is its record and buffer, which are one allocation, and one
allocation per String. The clone owns its Strings: replacing one leaves the original's untouched, and every String is
released once.
```maxon
typealias Names = Array with String

function build() returns Names
	var names = Names.create(0)
	var index = 0 as ElementIndex
	while index < 6 'each'
		names.push("heap name of the element number {index}")
		index = index + 1
	end 'each'
	return names
end 'build'

function main() returns ExitCode
	var original = build()
	let allocsBefore = HeapStats.threadAllocations()
	var copy = original.clone()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if allocs != 7 'allocs'
		return 1
	end 'allocs'
	try copy.set(0, value: "replaced {original.count()}") otherwise return 2
	let first = try original.get(0) otherwise return 3
	let changed = try copy.get(0) otherwise return 4
	if first != "heap name of the element number 0" 'untouched'
		return 5
	end 'untouched'
	if changed != "replaced 6" 'replaced'
		return 6
	end 'replaced'
	let last = try copy.pop() otherwise return 7
	if last != "heap name of the element number 5" or copy.count() != 5 'popped'
		return 8
	end 'popped'
	copy.clear()
	if original.count() != 6 'originalCount'
		return 9
	end 'originalCount'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-slice-of-managed-elements-owns-its-elements-and-frees-them-once -->
```maxon
typealias Names = Array with String

function build() returns Names
	var names = Names.create(0)
	var index = 0 as ElementIndex
	while index < 6 'each'
		names.push("name number {index}")
		index = index + 1
	end 'each'
	return names
end 'build'

function cut() returns Names
	let source = build()
	return try source.slice(1, endIndex: 4).toArray() otherwise panic("slice")
end 'cut'

function main() returns ExitCode
	var part = cut()
	if part.count() != 3 'count'
		return 1
	end 'count'
	let first = part.get(0)
	if first != "name number 1" 'first'
		return 3
	end 'first'
	part.push("tail")
	if part.count() != 4 'grown'
		return 4
	end 'grown'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-co-allocated-array-crosses-to-a-service-and-is-released-there -->
A move proves the record sole and detaches it; a co-allocated buffer is already private, so the record crosses with
its elements and the service releases it once.
```maxon
typealias Word = bits(64)

typealias Planes = FixedArray with 4 Word

type Holder
	export let planes as Planes

	static function around() returns Self
		var planes = Planes.create()
		planes.set(1, value: 5)
		planes.set(3, value: 9)
		return Self{planes: planes}
	end 'around'
end 'Holder'

service Reader has stopPolicy Drain
	var reads as Word

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function read(consumes holder Holder) returns Word
		return holder.planes.get(1) + holder.planes.get(3)
	end 'read'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	let holder = Holder.around() as Holder
	let total = try await reader.read(holder) otherwise 0
	if total != 14 'total'
		reader.stop()
		return 1
	end 'total'
	reader.stop()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: the-co-allocation-limit-is-232-bytes-of-words -->
A record with 29 words, 232 bytes, of elements is one allocation with its elements, and one word more is two. The counts
come from a loop, so no array is a frame area.
```maxon
typealias Word = bits(64)

typealias Planes = Array with Word

function made(count Count) returns Word
	let planes = Planes.create(count)
	return try planes.get(0) otherwise 1
end 'made'

function main() returns ExitCode
	var count = 29 as Count
	var atLimitAllocations = 0 as HeapCount
	var pastLimitAllocations = 0 as HeapCount
	while count < 31 'each'
		let before = HeapStats.threadAllocations()
		let word = made(count)
		let allocations = try HeapStats.threadAllocations() - before otherwise panic("a counter falls")
		if word != 0 'zero'
			return 1
		end 'zero'
		if count == 29 'atLimit'
			atLimitAllocations = allocations
		end 'atLimit'
		if count == 30 'past'
			pastLimitAllocations = allocations
		end 'past'
		count = count + 1
	end 'each'
	if atLimitAllocations != 1 'atLimit'
		return 2
	end 'atLimit'
	if pastLimitAllocations != 2 'pastLimit'
		return 3
	end 'pastLimit'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: the-co-allocation-limit-is-232-bytes-of-bytes -->
<!-- tier: stdlib -->
The same boundary at a one-byte element: a byte array of 232 bytes is one allocation and one of 233 is two. The counts come
from a loop, so no buffer is a frame area.
```maxon
typealias Mem = __ManagedMemory with Byte

function made(count Count) returns Count
	var memory = try Mem.create(count, elementSize: 1) otherwise panic("create")
	memory.setLength(count)
	let bytes = ByteArray.init(memory)
	return bytes.count()
end 'made'

function main() returns ExitCode
	var count = 232 as Count
	var atLimitAllocations = 0 as HeapCount
	var pastLimitAllocations = 0 as HeapCount
	while count < 234 'each'
		let before = HeapStats.threadAllocations()
		let length = made(count)
		let allocations = try HeapStats.threadAllocations() - before otherwise panic("a counter falls")
		if length != count 'length'
			return 1
		end 'length'
		if count == 232 'atLimit'
			atLimitAllocations = allocations
		end 'atLimit'
		if count == 233 'past'
			pastLimitAllocations = allocations
		end 'past'
		count = count + 1
	end 'each'
	if atLimitAllocations != 1 'atLimit'
		return 2
	end 'atLimit'
	if pastLimitAllocations != 2 'pastLimit'
		return 3
	end 'pastLimit'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-small-capacity-is-exact-and-still-one-allocation -->
<!-- tier: stdlib -->
A buffer asked for one element reports a capacity of one and is one allocation. A capacity of 0 reports 0 and is the shared
empty array, which has no box or buffer of its own and allocates nothing. The capacity is a run-time argument of `measure`, so
the buffer is no frame area, which would allocate nothing. The lines read: the capacity asked for, the capacity reported, the
allocations.
```maxon
typealias Mem = __ManagedMemory with Byte

function measure(capacity ElementIndex)
	let before = HeapStats.threadAllocations()
	let memory = try Mem.create(capacity, elementSize: 1) otherwise panic("a small buffer")
	let allocations = try HeapStats.threadAllocations() - before otherwise panic("a counter falls")
	print("{capacity} {memory.capacity()} {allocations}\n")
end 'measure'

function main() returns ExitCode
	measure(1)
	measure(0)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1 1
0 0 0
```

<!-- test: growing-a-co-allocated-memory-keeps-its-bytes-and-frees-cleanly -->
<!-- tier: stdlib -->
`grow` is the exact-capacity reallocation of the buffer surface; the bytes written before it are still there after.
```maxon
typealias Mem = __ManagedMemory with Byte

function main() returns ExitCode
	var memory = try Mem.create(8, elementSize: 1) otherwise return 1
	memory.setLength(8)
	var index = 0 as ElementIndex
	while index < 8 'fill'
		try memory.set(index, value: (index + 1) as Byte) otherwise return 3
		index = index + 1
	end 'fill'
	memory.grow(1000)
	if memory.capacity() != 1000 or memory.length() != 8 'shape'
		return 5
	end 'shape'
	let first = try memory.get(0) otherwise return 6
	let last = try memory.get(7) otherwise return 6
	if first != 1 or last != 8 'bytes'
		return 7
	end 'bytes'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: swap-insert-and-remove-work-in-place-on-a-co-allocated-buffer -->
<!-- tier: stdlib -->
`swap` exchanges two slots, and `remove(at:)` and `insert(at:, value:)` move the entries after their index down and up, all in
the array's co-allocated buffer, whose length stays within its capacity. The eight entries 1 to 8 become 8, 2, 3, 4, 5, 6, 7, 1 by the swap, then 2, 3, 4, 5, 6, 7, 1 by removing the
first, then 2, 3, 4, 0, 5, 6, 7, 1 by inserting a 0 at index 3, and the count is 8 again.
```maxon
function main() returns ExitCode
	var bytes = ByteArray.create(8)
	var index = 0 as ElementIndex
	while index < 8 'fill'
		try bytes.set(index, value: (index + 1) as Byte) otherwise return 3
		index = index + 1
	end 'fill'
	try bytes.managed.swap(0, j: 7) otherwise return 4
	let removed = try bytes.remove(0) otherwise return 5
	if removed != 8 'removed'
		return 6
	end 'removed'
	bytes.insert(3, value: 0)
	var seen = ""
	for byte in bytes 'each'
		seen = "{seen}{byte} "
	end 'each'
	print("{seen}{bytes.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 3 4 0 5 6 7 1 8
```

<!-- test: a-clone-of-a-packed-fixed-array-copies-its-bits -->
A clone of a fixed array of `bool` is a copy: writing it leaves the elements of the fixed array alone, and the other way round.
```maxon
typealias Flags = FixedArray with 16 bool

function ones(flags Flags) returns ElementIndex
	var total = 0 as ElementIndex
	var at = 0 as ElementIndex
	while at < 16 'each'
		if flags.get(at) 'set'
			total = try total + 1 otherwise panic("a small count")
		end 'set'
		at = at + 1
	end 'each'
	return total
end 'ones'

function main() returns ExitCode
	var flags = Flags.create()
	flags.set(2, value: true)
	flags.set(3, value: true)
	flags.set(9, value: true)
	flags.set(15, value: true)
	var copy = flags.clone()
	if ones(copy) != 4 'clone'
		return 1
	end 'clone'
	copy.set(2, value: false)
	copy.set(5, value: true)
	copy.set(6, value: true)
	if ones(flags) != 4 or flags.get(5) 'untouched'
		return 2
	end 'untouched'
	if ones(copy) != 5 or copy.get(2) 'written'
		return 3
	end 'written'
	flags.set(0, value: true)
	if copy.get(0) 'independent'
		return 4
	end 'independent'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-small-fixed-array-a-service-holds-is-copied-before-a-reader-writes-it -->
A fixed array that a service holds reaches a reader as a copy: the reader writes its copy, which owns a buffer of its own,
and the service's array keeps its elements.
```maxon
typealias Word = bits(64)

typealias Planes = FixedArray with 4 Word

service Settings has stopPolicy Drain
	var planes as Planes

	static function create() returns Self
		var planes = Planes.create()
		planes.set(1, value: 5)
		return Self{planes: planes}
	end 'create'

	export function snapshot() returns Planes
		return self.planes.clone()
	end 'snapshot'

	export function at(index ElementIndex) returns Word
		return try self.planes.get(index) otherwise 0
	end 'at'
end 'Settings'

function main() returns ExitCode
	let settings = spawn Settings.create()
	var mine = try await settings.snapshot() otherwise panic("snapshot")
	mine.set(1, value: 9)
	mine.set(2, value: 4)
	let held1 = try await settings.at(1) otherwise 99
	let held2 = try await settings.at(2) otherwise 99
	settings.stop()
	if held1 != 5 or held2 != 0 'frozen'
		return 1
	end 'frozen'
	if mine.get(1) != 9 or mine.get(2) != 4 'copy'
		return 2
	end 'copy'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-co-allocated-array-grown-by-resize-keeps-its-prefix -->
<!-- tier: stdlib -->
`resize` past the capacity reallocates; the part below the old length is carried across.
```maxon
typealias Mem = __ManagedMemory with Byte

function main() returns ExitCode
	var memory = try Mem.create(4, elementSize: 1) otherwise return 1
	memory.setLength(4)
	var bytes = ByteArray.init(memory)
	try bytes.set(0, value: 1) otherwise return 3
	try bytes.set(3, value: 4) otherwise return 3
	bytes.resize(100)
	let first = try bytes.get(0) otherwise return 4
	let fourth = try bytes.get(3) otherwise return 4
	let tail = try bytes.get(99) otherwise return 4
	if first != 1 or fourth != 4 or tail != 0 'bytes'
		return 5
	end 'bytes'
	bytes.resize(2)
	bytes.resize(4)
	let cleared = try bytes.get(3) otherwise return 6
	if cleared != 0 'shrunk'
		return 7
	end 'shrunk'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-separate-buffer-allocated-right-behind-its-record-is-released-with-it -->
A growable array whose buffer was allocated separately, in the same size class as its record and right behind it,
is released as a separate buffer: the record tells a co-allocated buffer from a separate one by a field it carries, and
never by where the buffer sits. **If the buffer behind a record is taken for a co-allocated one, dropping the array
leaks it and the run exits 101.**
```maxon
typealias Word = bits(64)

typealias Words = Array with Word

typealias Rows = Array with Words

function main() returns ExitCode
	var rows = Rows.create(0)
	for row in 0 upto 64 'eachRow'
		var words = Words.create(0)
		words.reserve(6)
		words.push(row as Word)
		rows.push(words)
	end 'eachRow'
	var total = 0 as Word
	for words in rows 'eachWords'
		total = total + (try words.get(0) otherwise return 1)
	end 'eachWords'
	if total != 2016 'total'
		return 2
	end 'total'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-array-created-at-a-constant-capacity-reads-zero-in-a-slot-an-earlier-array-left-filled -->
An array created at a capacity the compiler knows takes its record and its buffer from the allocator at the creating
function, with no call. The slot it takes may be one an earlier array released with every byte set, and it still reads
zero: the zeroing contract holds on that road as on the call's. **If the recycled slot is not cleared, the second array
reads the first one's bytes.**
```maxon
function leaveFilled() returns Count
	var bytes = ByteArray.create(16)
	for i in 0 upto 16 'fill'
		try bytes.set(i, value: 255) otherwise panic("set")
	end 'fill'
	return bytes.count()
end 'leaveFilled'

function sumOfFresh() returns Count
	let fresh = ByteArray.create(16)
	var total = 0 as Count
	for i in 0 upto 16 'eachByte'
		total = total + (try fresh.get(i) otherwise panic("get")) as Count
	end 'eachByte'
	return try total + fresh.count() + (fresh.capacity() as Count) otherwise panic("out of range")
end 'sumOfFresh'

function main() returns ExitCode
	for _ in 0 upto 4 'eachRound'
		if leaveFilled() != 16 'filled'
			return 1
		end 'filled'
		if sumOfFresh() != 32 'zero'
			return 2
		end 'zero'
	end 'eachRound'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-array-made-with-room-past-the-largest-run-ends-out-of-memory -->
`create(n)` asks for room of 2^64 - 8 bytes: a word holds the size, so no size overflows, but no run of the heap is that long, so the executable ends at once out of memory. **If the run's length wraps past a word, the heap gives a short run and the first write lands outside it.**

```maxon
// An array made with room for 2^61 - 1 words: the bytes, 2^64 - 8, fit a word, so no size overflows, but they pass the
// largest run the native heap gives (its pagesFor), so the executable ends at once with `runtime: out of memory`, whatever
// the machine's memory.
typealias Counts = Array with Count

function huge(k Count) returns Count
	return try (1 shl 61) - k otherwise 0
end 'huge'

function main() returns ExitCode
	let n = huge(1)
	var a = Counts.create(n)
	a.push(1)
	print("count {a.count()}\n")
	return 0
end 'main'
```
```stderr
fatal error: runtime: out of memory
```
```exitcode
2
```

<!-- test: a-byte-array-made-with-room-past-the-largest-run-ends-out-of-memory -->
`ByteArray.create(n)` asks for 2^64 - 8 bytes, one for each element: a word holds the size, so no size overflows, but no run of the heap is that long, so the executable ends at once out of memory. **If the run's length wraps past a word, the heap gives a short run and the fill writes outside it.**

```maxon
// A byte array made with 2^64 - 8 bytes: they fit a word but pass the largest run the native heap gives, so the executable
// ends at once with `runtime: out of memory`, whatever the machine's memory.
function huge(k Count) returns Count
	return u64.max - k
end 'huge'

function main() returns ExitCode
	let bytes = ByteArray.create(huge(7))
	print("count {bytes.count()}\n")
	return 0
end 'main'
```
```stderr
fatal error: runtime: out of memory
```
```exitcode
2
```

<!-- test: a-byte-array-made-with-more-bytes-than-an-address-space-holds-ends-out-of-memory -->
`ByteArray.create(n)` asks for 2^61 + 1 bytes, which a word holds and no process's address space does: the run is refused by the heap's own bound, so the executable ends out of memory on every target whatever its system answers a request for that many pages. **If the bound is the system's answer alone, a system that reserves address space it cannot back gives the run.**

```maxon
function huge(k Count) returns Count
	return try (1 shl 61) + k otherwise 0
end 'huge'

function main() returns ExitCode
	let bytes = ByteArray.create(huge(1))
	print("count {bytes.count()}\n")
	return 0
end 'main'
```
```stderr
fatal error: runtime: out of memory
```
```exitcode
2
```

<!-- test: a-fixed-array-made-with-room-past-the-largest-run-ends-out-of-memory -->
`create(n)` of a fixed array of words asks for 2^64 - 8 bytes in all: a word holds the size, so no size overflows, but no run of the heap is that long, so the executable ends at once out of memory. **If the run's length wraps past a word, the heap gives a short run and the first write lands outside it.**

```maxon
// A fixed array made with room for 2^61 - 1 words: the bytes, 2^64 - 8, fit a word but pass the largest run the native
// heap gives, so the executable ends at once with `runtime: out of memory`, whatever the machine's memory.
typealias Word = bits(64)

typealias Cells = FixedArray with Word

function huge(k Count) returns Count
	return try (1 shl 61) - k otherwise 0
end 'huge'

function main() returns ExitCode
	var cells = Cells.create(huge(1))
	try cells.set(0, value: 1) otherwise panic("set")
	print("first {try cells.get(0) otherwise panic("get")}\n")
	return 0
end 'main'
```
```stderr
fatal error: runtime: out of memory
```
```exitcode
2
```
