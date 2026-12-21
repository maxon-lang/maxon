---
feature: slab-allocator
status: stable
keywords: [allocator, heap, size-class, page-heap, free-list, memory, runtime]
category: system
---

# The heap's size classes and large boxes

## Documentation

Every heap byte of a Maxon program comes from the runtime's heap, which is asked for each managed box whole (header and
payload, one request). A box of up to several KiB is a slot of a size class, cut from a chunk the heap took from the page
heap; a larger box is a run of pages of its own. A freed slot goes onto its class's stack and is the next allocation of
that class, and a freed run is kept for the next large box or given back to the page heap.

| Layer | What it does |
|---|---|
| **size classes** | a request is rounded up to the size of its class, classes being a word apart at the small end and four to a doubling above |
| **slots** | a class's boxes, taken from the end of the heap's chunk when the class's stack is empty and pushed back when a box is freed |
| **large boxes** | above the largest size class a request is a run of pages of its own, grown in place when the pages after it are free |
| **page heap** | the runs and chunks every box of every heap come from |

### Why these cases are stress programs and not assertions about the heap

Nothing in the language can name a class, a slot or a chunk. A Maxon program sees only the addresses it is handed and
the bytes it reads back out of them, so every case here works the same way: allocate a population whose members would
collide if the heap got a size, a class or a routing decision wrong, write a distinct pattern into each, and read every
byte back. A class lookup one index low hands out a box too small for the request, so the tail of one object lands in
the next one; a free that pushes the wrong box hands one box to two objects. Every one of those is a wrong answer in a
program that verifies what it wrote, and none of them is visible any other way.

### Green here is a correctness claim, not a liveness one

Every case in this file would also pass against a bump allocator that never reuses a byte, since such an allocator cannot
hand one box to two objects. A green run does not prove the heap's free stacks served the program; what the cases are is
a regression net that goes red when the class lookup, the carve of a chunk or the free routing is wrong.

The release of memory to the operating system is observable, and it has its own files: `slab-scavenger.md` drives
`HeapStats.scavenge()`.

### The one thing a case here must never do

Allocate a population that fits in one stack of one class. Then the class lookup is never exercised past one entry and
the carve of a chunk never repeats, and the case passes against a heap that knows one size. Every case below either
sweeps a range of sizes or allocates past what one class holds, and says which.

## Tests

## Tests

<!-- test: slab-allocator.every-size-class-keeps-its-own-bytes -->
260 buffers whose capacities sweep every byte length from 1 to 260, each holding a pattern derived from its own length,
all live at once and all verified afterwards. The sweep is dense on purpose: consecutive lengths fall in the same size
class for a while and then step to the next, so it crosses many class boundaries, and a class lookup that answered one
class low hands a buffer a box too short, whose tail then lands in a neighbour and reads back wrong.

Buffers are verified only after all of them exist, which is what makes an overlap visible: a case that checked each
buffer immediately would read the right bytes back before the neighbour that overwrites them had been allocated.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Len = int(0 to 4096)

function build(n Len) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(n as ElementIndex)
	for i in 0 upto n 'fill'
		b.push(((i + n) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var bufs = Bufs.create(0)
	for n in 1 upto 261 'alloc'
		bufs.push(build(n as Len))
	end 'alloc'
	var bad = 0 as FullRangeInt
	for n in 1 upto 261 'check'
		let b = try bufs.get(n - 1) otherwise return 1
		if b.count() != n 'length'
			bad = bad + 1
		end 'length'
		for i in 0 upto n 'bytes'
			let got = try b.get(i) otherwise return 2
			if got != ((i + n) mod 251) 'value'
				bad = bad + 1
			end 'value'
		end 'bytes'
	end 'check'
	if bad != 0 'corrupted'
		return 3
	end 'corrupted'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-allocator.a-span-fills-and-the-next-one-refills -->
3000 buffers of ONE small size, live at once. A size class holds far fewer boxes than 3000 on its stack, so the heap
carves new boxes from its chunk, and takes new chunks from the page heap, many times over. A box handed out twice, or a
carve that ran past the end of its chunk, shows as a buffer whose pattern is not its own.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Index = int(0 to 65536)

function build(seed Index) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(24)
	for i in 0 upto 24 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var bufs = Bufs.create(0)
	for k in 0 upto 3000 'alloc'
		bufs.push(build(k as Index))
	end 'alloc'
	var bad = 0 as FullRangeInt
	for k in 0 upto 3000 'check'
		let b = try bufs.get(k) otherwise return 1
		for i in 0 upto 24 'bytes'
			let got = try b.get(i) otherwise return 2
			if got != ((k + i) mod 251) 'value'
				bad = bad + 1
			end 'value'
		end 'bytes'
	end 'check'
	if bad != 0 'corrupted'
		return 3
	end 'corrupted'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-allocator.an-os-direct-buffer-round-trips -->
A 300 KB buffer is far past the largest box a size class serves, so it is a run of pages of its own, and when it dies
the run is kept for the next large box or given back to the page heap. Sixty-four round trips, each writing and
verifying its own pattern: a run released while still in use, or handed out twice, shows as a wrong byte.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Round = int(0 to 255)

function roundTrip(r Round) returns Integer
	var big = ByteArray.create(0)
	big.reserve(300000)
	for i in 0 upto 512 'fill'
		big.push(((r + i) mod 251) as Byte)
	end 'fill'
	var wrong = 0 as Integer
	for i in 0 upto 512 'check'
		let got = try big.get(i) otherwise return 1
		if (got as Round) != ((r + i) mod 251) 'value'
			wrong = wrong + 1
		end 'value'
	end 'check'
	return wrong
end 'roundTrip'

function main() returns ExitCode
	var bad = 0 as Integer
	for r in 0 upto 64 'rounds'
		bad = try bad + roundTrip(r as Round) otherwise panic("out of range")
	end 'rounds'
	if bad != 0 'corrupted'
		return 3
	end 'corrupted'
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: slab-allocator.os-direct-mappings-coexist -->
40 large buffers of different sizes (about 280 KB to 440 KB) are live at once, each stamped with its own pattern, and
every one is read back after all 40 exist. That is the half the round-trip case above cannot see: it holds one at a
time, so a release of the wrong run would still leave the next allocation working.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Index = int(0 to 255)

function build(k Index) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve((280000 + k * 4096) as ElementIndex)
	for i in 0 upto 64 'fill'
		b.push(((k * 7 + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var bufs = Bufs.create(0)
	for k in 0 upto 40 'alloc'
		bufs.push(build(k as Index))
	end 'alloc'
	var bad = 0 as FullRangeInt
	for k in 0 upto 40 'check'
		let b = try bufs.get(k) otherwise return 1
		for i in 0 upto 64 'bytes'
			let got = try b.get(i) otherwise return 2
			if got != ((k * 7 + i) mod 251) 'value'
				bad = bad + 1
			end 'value'
		end 'bytes'
	end 'check'
	if bad != 0 'corrupted'
		return 3
	end 'corrupted'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-allocator.a-fresh-slot-reads-zero -->
A fresh array of 4096 bytes reads all zero, even when the box it is cut from was last held by a buffer filled with `0xFF`: eight rounds fill a same-sized array with 255 and let it go, and then a fresh one is scanned without a byte having been written to it.

Both arrays are returned from their makers, so each is a heap box that outlives its function rather than a frame area.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Integer = int(i64.min to i64.max)

function fresh() returns ByteArray
	return ByteArray.create(4096)
end 'fresh'

function dirty() returns ByteArray
	var arr = fresh()
	for i in 0 upto 4096 'fill'
		try arr.set(i, value: 255) otherwise panic("a byte of the array is in range")
	end 'fill'
	return arr
end 'dirty'

function countNonZero(arr ByteArray) returns Integer
	var seen = 0 as Integer
	for got in arr 'scan'
		if got != 0 'nonZero'
			seen = try seen + 1 otherwise panic("out of range")
		end 'nonZero'
	end 'scan'
	return seen
end 'countNonZero'

function main() returns ExitCode
	var filled = 0 as Integer
	for _ in 0 upto 8 'rounds'
		filled = try filled + countNonZero(dirty()) otherwise panic("out of range")
	end 'rounds'
	if filled != 32768 'notFilled'
		return 2
	end 'notFilled'
	if countNonZero(fresh()) != 0 'dirtySlot'
		return 3
	end 'dirtySlot'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-allocator.allocation-and-release-interleave -->
A population is built and dropped four times over at changing sizes while 120 survivors stay live, so boxes are handed
back and taken again around them. A box pushed onto the wrong stack, or handed out twice, corrupts a survivor rather than
the object being rebuilt, which is why the survivors are what this case reads.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Len = int(0 to 4096)

function build(n Len, seed Len) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(n as ElementIndex)
	for i in 0 upto n 'fill'
		b.push(((i + seed) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function verify(b ByteArray, n Len, seed Len) returns Integer
	if (try b.count() as Len otherwise panic("out of range")) != n 'length'
		return 1
	end 'length'
	var wrong = 0 as Integer
	for i in 0 upto n 'bytes'
		let got = try b.get(i as ElementIndex) otherwise return 1
		if (got as Len) != ((i + seed) mod 251) 'value'
			wrong = wrong + 1
		end 'value'
	end 'bytes'
	return wrong
end 'verify'

function main() returns ExitCode
	var keep = Bufs.create(0)
	for k in 0 upto 120 'survivors'
		keep.push(build((k + 8) as Len, seed: k as Len))
	end 'survivors'
	// Four waves of churn. Each wave builds and drops its own population, so the boxes it takes come
	// from, and go back to, the size classes the survivors were cut from.
	for wave in 0 upto 4 'waves'
		var churn = Bufs.create(0)
		for k in 0 upto 200 'build'
			churn.push(build(((k mod 97) + wave * 13 + 1) as Len, seed: (k + wave) as Len))
		end 'build'
	end 'waves'
	var bad = 0 as Integer
	for k in 0 upto 120 'check'
		let b = try keep.get(k) otherwise return 1
		bad = try bad + verify(b, n: (k + 8) as Len, seed: k as Len) otherwise panic("out of range")
	end 'check'
	if bad != 0 'corrupted'
		return 3
	end 'corrupted'
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: slab-allocator.empty-buffers-go-back-to-their-span -->
Two thousand copies of an empty byte string each take a push and are dropped, so the smallest box a buffer owns is released and taken again thousands of times, and a run of survivors built the same way, from an empty literal grown by pushes to different lengths, is verified afterwards: a box handed to two buffers changes a survivor's bytes.

The shape is `b"".clone()` and a grow: the clone of an empty literal is the buffer that the first push replaces, which is what a program that builds an array or a String from empty does.
```maxon
typealias Bufs = Array with ByteArray

typealias Len = int(0 to 256)

function emptyThenGrow(n Len) returns ByteArray
	var b = b"".clone()
	for i in 0 upto n 'fill'
		b.push(((i + n) mod 251) as Byte)
	end 'fill'
	return b
end 'emptyThenGrow'

function main() returns ExitCode
	var keep = Bufs.create(0)
	for k in 0 upto 40 'survivors'
		keep.push(emptyThenGrow((k + 1) as Len))
	end 'survivors'
	for _ in 0 upto 2000 'churn'
		var scratch = b"".clone()
		scratch.push(1)
		if scratch.count() != 1 'lost'
			return 4
		end 'lost'
	end 'churn'
	var bad = 0 as Integer
	for k in 0 upto 40 'check'
		let b = try keep.get(k) otherwise return 1
		let n = k + 1
		if b.count() != n 'length'
			bad = try bad + 1 otherwise panic("out of range")
		end 'length'
		for i in 0 upto n 'bytes'
			let got = try b.get(i) otherwise return 2
			if got != ((i + n) mod 251) 'value'
				bad = try bad + 1 otherwise panic("out of range")
			end 'value'
		end 'bytes'
	end 'check'
	if bad != 0 'corrupted'
		return 3
	end 'corrupted'
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: slab-allocator.the-header-decides-which-side-of-the-os-direct-boundary-a-box-lands -->
26 buffers of 32,700 to 32,800 bytes, four bytes apart, are live at once and every byte is verified after all of them
exist. Then they are all dropped and the identical sweep is rebuilt, so the second round asks for the same sizes with the
first round's runs released. Every size here is above the largest box a size class serves, so each buffer is a run of
pages of its own placed beside runs of nearly its own size.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Len = int(0 to 65536)

let FirstLen = 32700

let LenStep = 4

let SweepCount = 26

function build(n Len) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(n as ElementIndex)
	for i in 0 upto n 'fill'
		b.push(((i + n) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function sweep() returns Integer
	var bufs = Bufs.create(0)
	for k in 0 upto SweepCount 'alloc'
		bufs.push(build((FirstLen + k * LenStep) as Len))
	end 'alloc'
	var bad = 0 as FullRangeInt
	for k in 0 upto SweepCount 'check'
		let n = FirstLen + k * LenStep
		let b = try bufs.get(k) otherwise return 1
		if b.count() != n 'length'
			bad = bad + 1
		end 'length'
		for i in 0 upto n 'bytes'
			let got = try b.get(i) otherwise return 1
			if got != ((i + n) mod 251) 'value'
				bad = bad + 1
			end 'value'
		end 'bytes'
	end 'check'
	return bad
end 'sweep'

function main() returns ExitCode
	if sweep() != 0 'firstRound'
		return 3
	end 'firstRound'
	// The first sweep's buffers are all dead by now, so this one re-asks for the same sizes with the
	// first sweep's runs already released and taken again.
	if sweep() != 0 'secondRound'
		return 4
	end 'secondRound'
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: slab-allocator.multi-page-spans-place-every-slot -->
96 buffers of 9,000 to about 30,000 bytes, each a run of pages of its own, are live at once. Each is stamped with a
pattern of its own and all are read back after all 96 exist: a run placed over another's pages, or released early, shows
as a wrong byte.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Len = int(0 to 65536)

function build(n Len, seed Len) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(n as ElementIndex)
	for i in 0 upto 32 'fill'
		b.push(((i + seed) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var bufs = Bufs.create(0)
	for k in 0 upto 96 'alloc'
		bufs.push(build((9000 + k * 220) as Len, seed: k as Len))
	end 'alloc'
	var bad = 0 as FullRangeInt
	for k in 0 upto 96 'check'
		let b = try bufs.get(k) otherwise return 1
		for i in 0 upto 32 'bytes'
			let got = try b.get(i) otherwise return 2
			if got != ((i + k) mod 251) 'value'
				bad = bad + 1
			end 'value'
		end 'bytes'
	end 'check'
	if bad != 0 'corrupted'
		return 3
	end 'corrupted'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-allocator.the-arena-hands-out-hundreds-of-chunk-runs -->
640 buffers of sixteen sizes spread from 1,000 to 28,000 bytes, forty of each, are live at once. Small sizes are slots
of a size class and large ones are runs of pages of their own, so the heap takes many chunks and runs from the page heap
and places them side by side. Each buffer is stamped with a pattern and read back after all of them exist: a box or run
that overlapped another shows as a wrong byte.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Len = int(0 to 65536)

function build(n Len, seed Len) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(n as ElementIndex)
	for i in 0 upto 16 'fill'
		b.push(((i + seed) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var bufs = Bufs.create(0)
	// Sixteen sizes spread across the ladder, forty buffers of each: the heap takes a box or a run for
	// each, and the sizes are sixteen different lengths.
	for k in 0 upto 640 'alloc'
		let size = (1000 + (k mod 16) * 1800) as Len
		bufs.push(build(size, seed: k as Len))
	end 'alloc'
	var bad = 0 as FullRangeInt
	for k in 0 upto 640 'check'
		let b = try bufs.get(k) otherwise return 1
		for i in 0 upto 16 'bytes'
			let got = try b.get(i) otherwise return 2
			if got != ((i + k) mod 251) 'value'
				bad = bad + 1
			end 'value'
		end 'bytes'
	end 'check'
	if bad != 0 'corrupted'
		return 3
	end 'corrupted'
	return 0
end 'main'
```
```exitcode
0
```
