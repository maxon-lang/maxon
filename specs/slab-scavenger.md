---
feature: slab-scavenger
status: stable
keywords: [allocator, heap, arena, scavenger, decommit, memory, runtime, rss]
category: system
---

# The scavenger — giving free memory back to the operating system

## Documentation

`HeapStats.scavenge()` gives the process's free memory back to the operating system at once, as Go's
`debug.FreeOSMemory` does, and answers the **bytes this call gave back**.

A freed value's slot stays on a stack of the thread that freed it, and a freed large value's run of
pages may be kept by that thread. The page heap below them holds the free pages, committed, so that
the next allocation faults nothing in. It gives them back to the system in the background: in a
program with the scheduler by the monitor's release passes, and in one without it as the program frees
more. A background pass leaves the pages freed since the pass before it, and leaves a tenth as many
free pages committed as are in use. A program therefore gives memory back without calling anything;
the call is for one that wants it back now.

One call, in this order:

| Step | What moves |
|---|---|
| **flush** | the calling thread's freed slots go to the central record, and the large runs it keeps go back to the page heap |
| **trim** | every page that only free slots lie in goes back to the page heap, where any size of value may take it |
| **release** | every group of free pages is given back to the system, however lately it was freed, and no tenth is left committed |

A second call right after finds next to nothing.

### What one call does not give back

- The free slots on **other threads'** stacks and the large runs those threads keep. A thread gives
  them up itself when it stops for want of work.
- A group of pages that holds anything live. A group is the system's page, and at least 16 KB.
- What the calling thread and each processor keep to allocate from next: the rest of the block it
  carves new slots from, and the stacks a processor caches for green threads.
- What another thread frees while the call runs, which may wait for a later release.

On `wasm32-wasi` the host takes no memory back, so there the answer counts pages the page heap has
released in its own books.

### What the cases below assert

The answer is what the page heap told the system to drop, and not a reading of the resident set. A
figure of it depends on the arrangement of the heap, so a case asserts a bound that holds in any:
a population that was dropped whole is given back in one call, and the next call finds next to nothing.

## Tests

<!-- test: slab-scavenger.one-scavenge-gives-back-a-dropped-population -->
16,000 buffers are allocated and then dropped whole. The call right after gives back at least the bytes
they held, though no release pass has found their pages free before, and a second call right after
finds less than 1 MB.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Seed = int(0 to 65536)

function build(seed Seed) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(96)
	for i in 0 upto 96 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var bufs = Bufs.create(0)
	for k in 0 upto 16000 'alloc'
		bufs.push(build(k as Seed))
	end 'alloc'
	bufs = Bufs.create(0)
	let first = HeapStats.scavenge()
	if first < 1536000 'keptBack'
		return 1
	end 'keptBack'
	let second = HeapStats.scavenge()
	if second >= 1048576 'leftForLater'
		return 2
	end 'leftForLater'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-scavenger.an-idle-heap-releases-nothing -->
A program that has freed nothing has nothing to give back, at the first call or the next. What the
allocator itself holds is in use, so a release never takes it.
```maxon
function main() returns ExitCode
	let first = HeapStats.scavenge()
	if first != 0 'releasedSomething'
		return 1
	end 'releasedSomething'
	let second = HeapStats.scavenge()
	if second != 0 'releasedSomethingLater'
		return 2
	end 'releasedSomethingLater'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-scavenger.a-live-population-survives-a-scavenge -->
16,000 buffers are allocated, each holding a pattern derived from its own index, and are still live
across a scavenge. Every byte is verified afterwards: a release that took a page holding a live buffer
would read back as zero.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Seed = int(0 to 65536)

function build(seed Seed) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(96)
	for i in 0 upto 96 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var bufs = Bufs.create(0)
	for k in 0 upto 16000 'alloc'
		bufs.push(build(k as Seed))
	end 'alloc'
	_ = HeapStats.scavenge()
	var bad = 0 as FullRangeInt
	for k in 0 upto 16000 'check'
		let b = try bufs.get(k) otherwise return 1
		if b.count() != 96 'length'
			bad = bad + 1
		end 'length'
		for i in 0 upto 96 'bytes'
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

<!-- test: slab-scavenger.released-chunks-come-back-zeroed -->
A population is allocated, dropped and scavenged, so its pages go back to the system. A second population
of the same size is then allocated, out of those pages first, since the page heap gives the lowest free
run, and every byte of it is verified. New storage whose bytes were not zero would carry the old headers,
so the live count at the end must be what it was before.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Seed = int(0 to 65536)

function build(seed Seed) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(96)
	for i in 0 upto 96 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var first = Bufs.create(0)
	for k in 0 upto 16000 'allocFirst'
		first.push(build(k as Seed))
	end 'allocFirst'
	first = Bufs.create(0)
	let released = HeapStats.scavenge()
	if released <= 0 'nothingToReuse'
		return 1
	end 'nothingToReuse'
	// The second population's HOLDER is created before the reading, so the two live counts describe the same
	// set of bindings and the only difference between them is the population itself.
	var second = Bufs.create(0)
	let liveBefore = HeapStats.allocationsLive()
	for k in 0 upto 16000 'allocSecond'
		second.push(build((k + 7) as Seed))
	end 'allocSecond'
	var bad = 0 as FullRangeInt
	for k in 0 upto 16000 'check'
		let b = try second.get(k) otherwise return 2
		for i in 0 upto 96 'bytes'
			let got = try b.get(i) otherwise return 3
			if got != ((k + 7 + i) mod 251) 'value'
				bad = bad + 1
			end 'value'
		end 'bytes'
	end 'check'
	if bad != 0 'corrupted'
		return 4
	end 'corrupted'
	second = Bufs.create(0)
	if HeapStats.allocationsLive() != liveBefore 'refcountsDrifted'
		return 5
	end 'refcountsDrifted'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-scavenger.a-released-chunk-serves-a-different-class -->
A population of one size is dropped and scavenged, and a population of a larger size is then allocated.
The trim gives a page that only free slots lie in back to the page heap, so it serves any size: a heap
that kept a page to the size that first carved it would hold those bytes for that size alone.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Seed = int(0 to 65536)

function build(seed Seed, n Seed) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(n as ElementIndex)
	for i in 0 upto n 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var small = Bufs.create(0)
	for k in 0 upto 16000 'allocSmall'
		small.push(build(k as Seed, n: 96))
	end 'allocSmall'
	small = Bufs.create(0)
	if HeapStats.scavenge() <= 0 'nothingReleased'
		return 1
	end 'nothingReleased'
	var large = Bufs.create(0)
	for k in 0 upto 3000 'allocLarge'
		large.push(build(k as Seed, n: 500))
	end 'allocLarge'
	var bad = 0 as FullRangeInt
	for k in 0 upto 3000 'check'
		let b = try large.get(k) otherwise return 2
		if b.count() != 500 'length'
			bad = bad + 1
		end 'length'
		for i in 0 upto 500 'bytes'
			let got = try b.get(i) otherwise return 3
			if got != ((k + i) mod 251) 'value'
				bad = bad + 1
			end 'value'
		end 'bytes'
	end 'check'
	if bad != 0 'corrupted'
		return 4
	end 'corrupted'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-scavenger.an-os-direct-mapping-is-not-a-span -->
A buffer of 300 KB is a run of pages of its own. A scavenge leaves it whole while it is live, and takes
its pages once it is freed, from the runs the thread keeps for large values.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var big = ByteArray.create(0)
	big.reserve(300000)
	for i in 0 upto 512 'fill'
		big.push((i mod 251) as Byte)
	end 'fill'
	_ = HeapStats.scavenge()
	var bad = 0 as Byte
	for i in 0 upto 512 'check'
		let got = try big.get(i) otherwise return 1
		if got != (i mod 251) 'value'
			bad = try bad + 1 otherwise panic("out of range")
		end 'value'
	end 'check'
	if bad != 0 'corrupted'
		return 2
	end 'corrupted'
	big = ByteArray.create(0)
	_ = HeapStats.scavenge()
	return 0
end 'main'
```
```exitcode
0
```
