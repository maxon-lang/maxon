---
feature: slab-census
status: stable
keywords: [allocator, heap, counters, live, frees, memory, runtime]
category: system
---

# The heap's counters — what the process has made, freed and holds

## Documentation

A program reads what the heap counts through `HeapStats` (module `heap`): the allocations made and freed and their
bytes, for the running thread (`threadAllocations()`, `threadFrees()`, `threadBytes()`) and for the process
(`processAllocations()`, `processFrees()`, `processBytes()`), and the number of boxes live now (`allocationsLive()`).
Each heap counts its own thread's allocations and frees with a plain add, and a reading sums the heaps. The runtime's own
records, which the program never allocated, are left out of the counts.

Every other memory figure this language exposes is cumulative: `allocationsMade()` and the bytes say what a program has
asked for since it started, and move exactly as far for a program that allocates a gigabyte and frees it as for one that
keeps it. The live count answers how many boxes are out right now.

| Reading | What it counts |
|---|---|
| `allocationsLive()` | boxes allocated and not yet freed |
| `processAllocations()` less `processFrees()` | the same figure, from the two counters |

⭐ **THE TWO DERIVATIONS MUST AGREE.** The live count and the difference of the two counters come from one heap by two
different walks, so on a quiescent heap they are equal to the box: no box is counted twice and none is dropped. The cases
below ask it of a heap one thread built, of a heap several processors built, with boxes freed by a thread that did not
allocate them, and of a heap whose services have stopped after churning under a reader.

⚠ **A READING IS TAKEN BETWEEN TWO STATEMENTS THAT ALLOCATE NOTHING.** `allocationsLive()` and the counters return numbers
and allocate nothing, but a green thread still running would allocate between two readings, so a case that asks for an
equality awaits its workers first and takes its readings as adjacent statements. A heap that is being allocated from has no
exact total, so a reading taken under load is asserted only to return.

The heap has no per-class census, no count of free or parked slots and no count of the memory it holds committed, so no
case here reads one.

## Tests

<!-- test: slab-census.dropping-a-population-lowers-the-live-count-and-raises-the-frees -->
<!-- preempt: off -->
A population is built, read, dropped and read again. Dropping it must lower the process's live count by at least the population and raise its count of frees by at least the population: a box that is freed leaves the live count and enters the frees, and neither the live count nor the frees may stay where the build left them.

The population is 2000 buffers, each an array record and an element buffer, so each of the two readings moves by more than 2000.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Seed = int(0 to 65536)

let Population = 2000

function build(seed Seed) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(96)
	for i in 0 upto 96 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var held = Bufs.create(0)
	for k in 0 upto Population 'alloc'
		held.push(build(k as Seed))
	end 'alloc'
	let liveBuilt = HeapStats.allocationsLive()
	let freesBuilt = HeapStats.processFrees()
	held = Bufs.create(0)
	let liveDropped = HeapStats.allocationsLive()
	let freesDropped = HeapStats.processFrees()
	if liveDropped >= liveBuilt 'liveDidNotFall'
		return 1
	end 'liveDidNotFall'
	if (liveBuilt - liveDropped) < Population 'liveFellTooLittle'
		return 2
	end 'liveFellTooLittle'
	if (try freesDropped - freesBuilt otherwise panic("out of range")) < Population 'freesDidNotRise'
		return 3
	end 'freesDidNotRise'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-census.the-counted-allocations-less-the-counted-frees-are-the-live-count -->
The allocations the process has made less the frees it has made are the live count, to the box: the live count and the two counters are derived from one heap by two different walks, so no box may be counted twice and none dropped. The program builds 16000 buffers and keeps them, so the live count is well above its start when the three readings are taken, and no statement between the readings allocates.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Seed = int(0 to 65536)

let Population = 16000

let PayloadBytes = 96

function build(seed Seed) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(PayloadBytes)
	for i in 0 upto PayloadBytes 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function main() returns ExitCode
	var bufs = Bufs.create(0)
	for k in 0 upto Population 'alloc'
		bufs.push(build((k mod 65536) as Seed))
	end 'alloc'
	let made = HeapStats.processAllocations()
	let freed = HeapStats.processFrees()
	let live = HeapStats.allocationsLive()
	if live < Population 'liveLost'
		return 1
	end 'liveLost'
	if (try made - freed otherwise panic("out of range")) != live 'theCountersDisagreeWithTheLevel'
		return 2
	end 'theCountersDisagreeWithTheLevel'
	if bufs.count() != Population 'populationLost'
		return 3
	end 'populationLost'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-census.the-counted-allocations-less-the-counted-frees-are-the-live-count-on-several-processors -->
<!-- procs: 4 -->
The same equality, asked of a heap that several processors built. Every survivor is cut inside a green thread and moved to the main thread, so boxes of other threads' heaps are live at the reading; half of them are then dropped on main, which is a free by a thread that did not allocate them. A counter that credited such a free to the wrong heap, or lost it, moves the difference off the live count by exactly those boxes.

The workers are all awaited before the readings, and the three readings are adjacent statements: a green thread still running would allocate between them, and the equality would be asserting the scheduler's timing rather than the counters.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Seed = int(0 to 65536)

typealias BufPromise = Promise with ByteArray

typealias PromiseArray = Array with BufPromise

let Workers = 32

let Churn = 200

let PayloadBytes = 96

function build(seed Seed) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(PayloadBytes)
	for i in 0 upto PayloadBytes 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function churn(idx Seed) returns ByteArray
	let survivor = build(idx)
	for j in 0 upto Churn 'innerChurn'
		let tmp = build(try (idx + j) as Seed otherwise panic("out of range"))
		if tmp.count() != PayloadBytes 'short'
			return ByteArray.create(0)
		end 'short'
	end 'innerChurn'
	return survivor
end 'churn'

function main() returns ExitCode
	var spawned = PromiseArray.create(0)
	for i in 0 upto Workers 'spawn'
		spawned.push(async churn(i))
	end 'spawn'
	var kept = Bufs.create(0)
	for p in spawned.drain() 'awaitAll'
		kept.push(await p)
	end 'awaitAll'
	if kept.count() != Workers 'populationLost'
		return 1
	end 'populationLost'
	for k in 0 upto Workers 'dropHalfOnMain'
		if (k mod 2) == 0 'even'
			kept.set(k, value: ByteArray.create(0))
		end 'even'
	end 'dropHalfOnMain'
	let made = HeapStats.processAllocations()
	let freed = HeapStats.processFrees()
	let live = HeapStats.allocationsLive()
	if (try made - freed otherwise panic("out of range")) != live 'theCountersDisagreeWithTheLevel'
		return 2
	end 'theCountersDisagreeWithTheLevel'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-census.a-counter-read-while-classes-churn-returns-and-one-after-the-join-is-exact -->
<!-- procs: 4 -->
The counters read while six services churn six size classes (the ring of `services-churning-different-size-classes-keep-their-sums`), and the equality once they have stopped. While every round runs, the main thread reads the live count and the process's allocation count once per round: 120 reads that must each return, with a non-zero live heap, and nothing else is asserted of them, because a heap that is being allocated from has no exact total. After every service has answered its last message nothing allocates, and the case asks what `the-counted-allocations-less-the-counted-frees-are-the-live-count-on-several-processors` asks: the process's allocations less its frees equal the live count (exit 5). The three readings are adjacent statements for that case's reason.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

typealias StringArray = Array with String

typealias ChurnHandleArray = Array with Churn.owner

typealias TallyPromise = Promise with Tally

typealias TallyPromiseArray = Array with TallyPromise

let ServiceCount = 6

let Rounds = 120

let FramingBytes = 10

let FramingSum = 500

let FirstFillByte = 97

function digitSum(k Tally) returns Tally
	return (k / 1000) + ((k / 100) mod 10) + ((k / 10) mod 10) + (k mod 10)
end 'digitSum'

function holds(s String, key Tally, fillByte Tally, padLength Tally) returns bool
	if (s.byteLength() as Tally) != (try padLength + FramingBytes otherwise panic("out of range")) 'length'
		return false
	end 'length'
	var sum = 0 as Tally
	for b in s.bytes() 'sum'
		sum = try sum + (b as Tally) otherwise panic("out of range")
	end 'sum'
	return sum == (try FramingSum + (2 * digitSum(key)) + (fillByte * padLength) otherwise panic("out of range"))
end 'holds'

function makePad(fill String, length Tally) returns String
	var sb = ""
	var left = length
	while left > 0 'build'
		sb = "{sb}{fill}"
		left = left - 1
	end 'build'
	return sb
end 'makePad'

service Churn drains
	var pad as String
	var padLength as Tally
	var fillByte as Tally
	var population as Tally
	var built as Tally
	var absorbed as Tally
	var wrong as Tally

	static function create(fill String, fillByte Tally, padLength Tally, population Tally) returns Self
		return Self{pad: makePad(fill, length: padLength), padLength: padLength, fillByte: fillByte, population: population, built: 0, absorbed: 0, wrong: 0}
	end 'create'

	export function round(mutates self, next Churn.handle) returns Tally
		var keep = StringArray.create(0)
		var made = 0 as Tally
		for k in 0 upto self.population 'make'
			let s = "{k:04}:{self.pad}:{k:04}"
			if not holds(s, key: k, fillByte: self.fillByte, padLength: self.padLength) 'badBuild'
				self.wrong = try self.wrong + 1 otherwise panic("out of range")
			end 'badBuild'
			made = try made + (s.byteLength() as Tally) otherwise panic("out of range")
			if (k mod 2) == 0 'handOver'
				try next.absorb(s, key: k, senderFill: self.fillByte, senderPad: self.padLength) otherwise panic("churn: the neighbour's mailbox holds a round's hand-overs")
			end 'handOver' else 'keepIt'
				keep.push(s)
			end 'keepIt'
		end 'make'
		self.built = try self.built + made otherwise panic("out of range")
		return made
	end 'round'

	export function absorb(mutates self, s String, key Tally, senderFill Tally, senderPad Tally)
		self.absorbed = try self.absorbed + (s.byteLength() as Tally) otherwise panic("out of range")
		if not holds(s, key: key, fillByte: senderFill, padLength: senderPad) 'badAbsorb'
			self.wrong = try self.wrong + 1 otherwise panic("out of range")
		end 'badAbsorb'
	end 'absorb'

	export function builtBytes() returns Tally
		return self.built
	end 'builtBytes'

	export function absorbedBytes() returns Tally
		return self.absorbed
	end 'absorbedBytes'

	export function wrongCount() returns Tally
		return self.wrong
	end 'wrongCount'
end 'Churn'

function main() returns ExitCode
	let fills = StringArray from ["a", "b", "c", "d", "e", "f"]
	let pads = TallyArray from [3, 185, 1000, 3700, 9900, 30000]
	let populations = TallyArray from [1600, 800, 360, 120, 48, 16]
	var handles = ChurnHandleArray.create(0)
	for i in 0 upto ServiceCount 'spawnEach'
		let fill = try fills.get(i) otherwise panic("churn: fills.get OOB at {i}")
		let pad = try pads.get(i) otherwise panic("churn: pads.get OOB at {i}")
		let population = try populations.get(i) otherwise panic("churn: populations.get OOB at {i}")
		let churn = spawn Churn.create(fill.clone(), fillByte: (FirstFillByte + i) as Tally, padLength: pad, population: population)
		handles.push(churn)
	end 'spawnEach'
	var roundBytes = 0 as Tally
	var reads = 0 as Tally
	var emptyReads = 0 as Tally
	for _ in 0 upto Rounds 'eachRound'
		var replies = TallyPromiseArray.create(0)
		for i in 0 upto ServiceCount 'sendEach'
			let mine = (try handles.get(i as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			let next = (try handles.get((i + 1) mod ServiceCount as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			replies.push(try mine.round(next) otherwise panic("churn: a service's mailbox holds a round"))
		end 'sendEach'
		let liveNow = HeapStats.allocationsLive()
		let madeNow = HeapStats.processAllocations()
		reads = try reads + 1 otherwise panic("out of range")
		if liveNow == 0 or madeNow == 0 'emptyRead'
			emptyReads = try emptyReads + 1 otherwise panic("out of range")
		end 'emptyRead'
		for p in replies.drain() 'join'
			roundBytes = try roundBytes + (await p) otherwise panic("out of range")
		end 'join'
	end 'eachRound'
	var built = 0 as Tally
	var absorbed = 0 as Tally
	var wrong = 0 as Tally
	for i in 0 upto ServiceCount 'collect'
		let h = (try handles.get(i as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
		let b = try await h.builtBytes() otherwise 0
		let a = try await h.absorbedBytes() otherwise 0
		let w = try await h.wrongCount() otherwise 1
		print("service {i}: built={b} absorbed={a} wrong={w}\n")
		built = try built + b otherwise panic("out of range")
		absorbed = try absorbed + a otherwise panic("out of range")
		wrong = try wrong + w otherwise panic("out of range")
	end 'collect'
	print("total built={built} absorbed={absorbed} wrong={wrong} rounds={roundBytes}\n")
	let made = HeapStats.processAllocations()
	let freed = HeapStats.processFrees()
	let live = HeapStats.allocationsLive()
	print("reads={reads} empty={emptyReads}\n")
	var verdict = 0 as ExitCode
	if wrong != 0 'corrupted'
		verdict = 3
	end 'corrupted' else if emptyReads != 0 'aReadCameBackEmpty'
		verdict = 4
	end 'aReadCameBackEmpty' else if (try made - freed otherwise panic("out of range")) != live 'theCountersDisagreeWithTheLevel'
		verdict = 5
	end 'theCountersDisagreeWithTheLevel'
	for churn2 in handles.drain() 'handlesDrained'
		churn2.handle.shutdown()
		churn2.wait()
	end 'handlesDrained'
	return verdict
end 'main'
```
```exitcode
0
```
```stdout
service 0: built=2496000 absorbed=28809600 wrong=0
service 1: built=18720000 absorbed=1248000 wrong=0
service 2: built=43632000 absorbed=9360000 wrong=0
service 3: built=53424000 absorbed=21816000 wrong=0
service 4: built=57081600 absorbed=26712000 wrong=0
service 5: built=57619200 absorbed=28540800 wrong=0
total built=232972800 absorbed=116486400 wrong=0 rounds=232972800
reads=120 empty=0
```
