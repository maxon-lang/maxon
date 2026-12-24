---
feature: slab-sharding
status: stable
keywords: [allocator, heap, green-threads, services, scavenge, concurrency, runtime]
category: system
---

# The heap under green threads and services

## Documentation

Every thread has a heap of its own, made by its first allocation, so an allocation and a free take no lock. A green
thread runs on whichever thread holds a processor when it runs, so it can free a box that another thread's heap
allocated. A free slot belongs to the thread that freed it, whichever thread allocated the box. What a thread frees past two
batches of a size class goes to a central record, where any thread whose class runs out takes a batch. A box of a small size class is a slot of that class;
a larger box is a run of pages of its own.

| Mechanism | What it decides |
|---|---|
| **the thread's heap** | each thread allocates from its own heap, so a green thread's allocations go through the heap of whichever thread runs it |
| **the central record** | a thread gives it the oldest batch of a full class, and every free slot it holds when it stops for want of work after that, and another thread takes a batch before it carves new memory |
| **the scavenge** | `HeapStats.scavenge()` gives kept runs and the pages that only free slots of the central record lie in back to the page heap and releases the free page groups that were already free at the previous pass |

What the cases below observe is what a program can see of these: a green-thread program's strings and buffers are
never corrupted or lost, a box allocated before the scheduler exists is freed correctly after it, a size class that is
emptied wholesale is filled again, the pages of a population dropped inside a green thread reach the scavenger,
and the process's allocation counters (`HeapStats.allocationsMade()` and `allocationsLive()`) step by the same amount
for two identical waves. The `services-churning-*` cases check every byte they read, so a box
handed to two objects or read after it was recycled is a wrong answer, not a passing program; the exit code of each is
pinned to 0, which is also the leak check of `--count-allocations`.

A case cannot make two processors contend. A case sets its processor count with a `procs` marker, and the
`services-churning-*` cases run at four, but whether the operating system runs a second machine at the moment that
matters is not the program's to decide: those cases are green whether or not it did, so a contention bug shows as a
failure rate across runs, not as a red on every run. `probes multicore` sweeps the processor count for that reading.

The heap counts the allocations it makes, the frees it makes and the bytes (`HeapStats`). It does not keep a per-class
census, a count of the frees that crossed threads or a count of parked runs, so no case reads one.

## Tests

## Tests

<!-- test: slab-sharding.a-green-thread-program-allocates-through-its-processor-row -->
Thousands of short-lived Strings are built and dropped inside green threads, and then a population built the same way is
verified, so a box handed to two objects or released while it was still live shows up as corrupted survivors rather than
as a passing program.

The survivors are built inside green threads too, and read back on the main thread after every one of them has completed:
that is what makes the check see the boxes of the green threads' heaps rather than only main's own.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringArray = Array with String

typealias StringPromise = Promise with String

typealias PromiseArray = Array with StringPromise

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function churn(idx Integer) returns Integer
	var acc = 0 as Integer
	for j in 0 upto 60 'alloc'
		let tmp = "shard-{idx}-slot-{j}"
		if not tmp.isEmpty() 'nonEmpty'
			acc = acc + 1
		end 'nonEmpty'
	end 'alloc'
	return acc
end 'churn'

function survivor(idx Integer) returns String
	return "keep-{idx}-{idx}"
end 'survivor'

function main() returns ExitCode
	var churns = IntPromiseArray.create(0)
	for i in 0 upto 40 'spawnChurn'
		churns.push(async churn(i))
	end 'spawnChurn'
	var kept = PromiseArray.create(0)
	for k in 0 upto 24 'spawnKeep'
		kept.push(async survivor(k))
	end 'spawnKeep'
	var total = 0 as Integer
	for c in churns.drain() 'awaitChurn'
		total = try total + await c otherwise panic("out of range")
	end 'awaitChurn'
	if total != 2400 'churnLost'
		return 1
	end 'churnLost'
	var strings = StringArray.create(0)
	for p in kept.drain() 'awaitKeep'
		strings.push(await p)
	end 'awaitKeep'
	for (iter, s) in strings.enumerated() 'check'
		let idx = iter
		if s != "keep-{idx}-{idx}" 'corrupted'
			return 2
		end 'corrupted'
	end 'check'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-sharding.a-slot-allocated-before-the-scheduler-is-freed-after-it -->
Everything allocated before the first `async` is allocated before the scheduler exists. Once the scheduler is up, those
boxes are freed by a green thread's machine rather than by the thread that allocated them.

The order is the whole case. The population built before the scheduler is built first, is still live when the scheduler
starts, and is only released afterwards, so its frees are frees of boxes allocated outside the scheduler's threads, and the
program reads it back before it drops it. A corrupted box, or one lost on the way, is a wrong answer.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Seed = int(0 to 65536)

typealias Integer = int(i64.min to i64.max)

function build(seed Seed) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(48)
	for i in 0 upto 48 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function work() returns Integer
	var acc = 0 as FullRangeInt
	for j in 0 upto 200 'alloc'
		let tmp = "post-scheduler-{j}"
		if not tmp.isEmpty() 'nonEmpty'
			acc = acc + 1
		end 'nonEmpty'
	end 'alloc'
	return acc
end 'work'

function main() returns ExitCode
	// Allocated before the scheduler exists.
	var early = Bufs.create(0)
	for k in 0 upto 3000 'preScheduler'
		early.push(build(k as Seed))
	end 'preScheduler'
	// The scheduler comes up here.
	let p = async work()
	if await p != 200 'workLost'
		return 1
	end 'workLost'
	// Read the pre-scheduler population back, THEN drop it: every one of these frees is of a box
	// allocated before the scheduler, with a scheduler running.
	var bad = 0 as FullRangeInt
	for (iter, b) in early.enumerated() 'check'
		let seed = iter
		if b.count() != 48 'length'
			bad = try bad + 1 otherwise panic("out of range")
		end 'length'
		for i in 0 upto 48 'bytes'
			let got = try b.get(i) otherwise return 2
			if (got as ElementIndex) != (try (seed + i) mod 251 otherwise panic("out of range")) 'value'
				bad = try bad + 1 otherwise panic("out of range")
			end 'value'
		end 'bytes'
	end 'check'
	early = Bufs.create(0)
	if bad != 0 'corrupted'
		return 3
	end 'corrupted'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-sharding.a-parked-span-is-taken-back-and-re-owned -->
A size class's boxes are released wholesale and the same class is then filled again, twice over, so every run of boxes
of the class is emptied and taken again several times. The cycle runs inside a green thread, and the survivors built
afterwards are checked byte by byte: a box taken again while still owned, or one handed out twice, changes a byte, and a
runtime abort on a bad free fails the case on its own exit code.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Seed = int(0 to 65536)

function build(seed Seed) returns ByteArray
	var b = ByteArray.create(0)
	b.reserve(80)
	for i in 0 upto 80 'fill'
		b.push(((seed + i) mod 251) as Byte)
	end 'fill'
	return b
end 'build'

function cycle(rounds Seed) returns Seed
	var seen = 0 as Seed
	for r in 0 upto rounds 'round'
		var wave = Bufs.create(0)
		for k in 0 upto 4000 'alloc'
			wave.push(build(try ((r * 4000) + k) as Seed otherwise panic("out of range")))
		end 'alloc'
		seen = try (seen + (wave.count() as Seed)) as Seed otherwise panic("out of range")
		// Dropping the whole wave empties the size class: the next round's allocations must take its boxes
		// again without handing one out twice.
		wave = Bufs.create(0)
	end 'round'
	return seen
end 'cycle'

function main() returns ExitCode
	// The whole cycle runs inside a green thread, so its boxes belong to the heap of the thread that runs it
	// and are released and taken again there.
	let p = async cycle(3)
	if await p != 12000 'lostBuffers'
		return 1
	end 'lostBuffers'
	// The survivors are cut from boxes that have each been released and taken again several times over.
	var keep = Bufs.create(0)
	for k in 0 upto 200 'survivors'
		keep.push(build((k + 900) as Seed))
	end 'survivors'
	var bad = 0 as FullRangeInt
	for (iter, b) in keep.enumerated() 'check'
		let seed = try iter + 900 otherwise panic("out of range")
		if b.count() != 80 'length'
			bad = try bad + 1 otherwise panic("out of range")
		end 'length'
		for i in 0 upto 80 'bytes'
			let got = try b.get(i) otherwise return 2
			if (got as ElementIndex) != (try (seed + i) mod 251 otherwise panic("out of range")) 'value'
				bad = try bad + 1 otherwise panic("out of range")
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

<!-- test: slab-sharding.a-parked-span-still-reaches-the-scavenger -->
A population of buffers is built and dropped inside a green thread, and two calls of `HeapStats.scavenge()` give back at
least the bytes the buffers held: the pages of boxes that a green thread's heap owned reach the scavenger.

A program with a scheduler also has the monitor, whose release pass the clock makes due. A pass leaves a tenth as many
free pages committed as are in use, so while the program holds a large block the pages of the buffers are within that
tenth and only the program's own calls give them back. Which of the two calls gives them back depends on whether a pass
ran before the first, so the case asks for their sum.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias Bufs = Array with ByteArray

typealias Integer = int(i64.min to i64.max)

let Buffers = 16000

let BufferBytes = 96

let HeldBytes = 67108864

function fill() returns Integer
	var bufs = Bufs.create(0)
	for k in 0 upto Buffers 'alloc'
		var b = ByteArray.create(0)
		b.reserve(BufferBytes)
		for i in 0 upto BufferBytes 'bytes'
			b.push(((k + i) mod 251) as Byte)
		end 'bytes'
		bufs.push(b)
	end 'alloc'
	let n = bufs.count()
	bufs = Bufs.create(0)
	return n as Integer
end 'fill'

function main() returns ExitCode
	var held = ByteArray.create(0)
	held.reserve(HeldBytes)
	held.push(1)
	let p = async fill()
	if await p != Buffers 'lost'
		return 1
	end 'lost'
	let first = HeapStats.scavenge()
	let second = HeapStats.scavenge()
	if (try first + second otherwise panic("out of range")) < Buffers * BufferBytes 'notGivenBack'
		return 2
	end 'notGivenBack'
	if held.count() != 1 'heldLost'
		return 3
	end 'heldLost'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: slab-sharding.the-traffic-counters-are-exact-across-green-threads -->
Two identical waves of green-thread allocations are driven past a warm-up wave, and the process's allocation counters are asked the only questions that are exact: the live count comes back to the number it started at, and two identical waves add the same amount to the cumulative count.

The warm-up wave is load-bearing: the first `async` in a process brings the scheduler up, and bring-up allocates. Measuring from after it is what makes `first == second` an equality.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Count = int(0 to 65536)

typealias StringArray = Array with String

function churn(seed Count) returns Integer
	var held = StringArray.create(0)
	for j in 0 upto 400 'alloc'
		held.push("count-{seed}-{j}")
	end 'alloc'
	return held.count() as Integer
end 'churn'

function wave(base Count) returns Integer
	let a = async churn(base)
	let b = async churn(try base + 1 otherwise panic("out of range"))
	return try (await a) + (await b) otherwise panic("out of range")
end 'wave'

function main() returns ExitCode
	// Bring the scheduler up before anything is measured.
	if wave(0) != 800 'warmupLost'
		return 1
	end 'warmupLost'
	let liveBefore = HeapStats.allocationsLive()
	let totalBefore = HeapStats.allocationsMade()
	if wave(10) != 800 'firstLost'
		return 2
	end 'firstLost'
	let totalMid = HeapStats.allocationsMade()
	if wave(20) != 800 'secondLost'
		return 3
	end 'secondLost'
	let totalAfter = HeapStats.allocationsMade()
	let liveAfter = HeapStats.allocationsLive()
	let first = try totalMid - totalBefore otherwise panic("out of range")
	let second = try totalAfter - totalMid otherwise panic("out of range")
	var score = 0 as Integer
	if liveAfter == liveBefore 'liveCameBack'
		score = score + 1
	end 'liveCameBack'
	if first == second 'wavesAgree'
		score = score + 2
	end 'wavesAgree'
	if first > 0 'itMoved'
		score = score + 4
	end 'itMoved'
	return score as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: slab-sharding.services-churning-different-size-classes-keep-their-sums -->
<!-- procs: 4 -->
Six services each build a population of `String`s of one fixed size per round, hand every second one to the next service of a ring to drop, and drop the rest at the end of the round, over four processors, so a service fills whole runs of its own size class, frees boxes another service allocated, and frees boxes onto runs another processor holds. Every refill, every free of a box another thread allocated and every release of an emptied run shares the heap's structures, and a change to how they are guarded must leave this program's answers where they are.

The pad lengths are 3, 185, 1000, 3700, 9900 and 30000 bytes, which spread the six services over small, medium, large and page-sized boxes: 120 rounds over, the refill, the return of an emptied run and the free of a box another thread allocated run thousands of times per class, on different classes at the same moment.

Each object carries its own key and fill byte, and the check reads every byte. A string is `{key:04}:<pad of the service's fill letter>:{key:04}`, and both the builder and the receiver compare its length and the sum of all its bytes with what the key and the sender's fill letter say it must be. A box handed to two objects, or a box read after it was recycled, changes a sum; `wrong` counts them and must be 0. The printed totals are functions of the rounds and the sizes alone, so they are the same at every interleaving.

This is a safety net for the heap's locking, not a discriminator for it: it is green whatever guards the shared structures, and a race shows as a failure rate across runs, a corrupted sum, a runtime abort or a leak at exit (the exit code is pinned to 0).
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

service Churn has stopPolicy Drain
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
	for _ in 0 upto Rounds 'eachRound'
		var replies = TallyPromiseArray.create(0)
		for i in 0 upto ServiceCount 'sendEach'
			let mine = (try handles.get(i as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			let next = (try handles.get((i + 1) mod ServiceCount as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			replies.push(try mine.round(next) otherwise panic("churn: a service's mailbox holds a round"))
		end 'sendEach'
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
	if wrong != 0 'corrupted'
		for churn2 in handles.drain() 'handlesDrained'
			churn2.stop()
		end 'handlesDrained'
		return 3
	end 'corrupted'
	for churn3 in handles.drain() 'handlesDrained'
		churn3.stop()
	end 'handlesDrained'
	return 0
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
```

<!-- test: slab-sharding.the-same-churn-keeps-its-sums-while-another-service-scavenges -->
<!-- procs: 4 -->
**THE CHURN OF THE CASE ABOVE, WITH THE SCAVENGER RUNNING UNDER IT.** The same six services, the same six
size classes (8, 19, 33, 44, 54 and 67) and the same checks, plus a seventh service that calls
`HeapStats.scavenge()` three times per round and yields between the calls, so the scavenger walks every class's
list, destroys the spans the churn has just emptied and hands their chunks back to the arena WHILE the six
refill from those lists and from the same arena. A span the scavenger destroys must not be one a refill has just
taken, and a chunk it returns must not be one a refill is cutting a span from.

What is asserted is what the churn asserts: no object is corrupted (`wrong=0`), the totals are the rounds' and
the sizes' own, every scavenger pass ran (`sweeps=360`), and the program exits 0, which is the leak gate and the
allocator's own aborts. The number of bytes a scavenge released is NOT printed or asserted: it depends on what
the churn had emptied at that instant.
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

let SweepsPerRound = 3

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

service Churn has stopPolicy Drain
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

service Scavenger has stopPolicy Drain
	var passes as Tally

	static function create() returns Self
		return Self{passes: 0}
	end 'create'

	export function sweep(mutates self, count Tally) returns Tally
		for _ in 0 upto count 'passes'
			_ = HeapStats.scavenge()
			self.passes = try self.passes + 1 otherwise panic("out of range")
			Scheduler.yield()
		end 'passes'
		return self.passes
	end 'sweep'
end 'Scavenger'

function main() returns ExitCode
	let scavenger = spawn Scavenger.create()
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
	var sweeps = 0 as Tally
	for _ in 0 upto Rounds 'eachRound'
		var replies = TallyPromiseArray.create(0)
		let sweeping = try scavenger.sweep(SweepsPerRound) otherwise panic("churn: the scavenger's mailbox holds a round")
		for i in 0 upto ServiceCount 'sendEach'
			let mine = (try handles.get(i as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			let next = (try handles.get((i + 1) mod ServiceCount as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			replies.push(try mine.round(next) otherwise panic("churn: a service's mailbox holds a round"))
		end 'sendEach'
		for p in replies.drain() 'join'
			roundBytes = try roundBytes + (await p) otherwise panic("out of range")
		end 'join'
		sweeps = await sweeping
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
	print("total built={built} absorbed={absorbed} wrong={wrong} rounds={roundBytes} sweeps={sweeps}\n")
	if wrong != 0 'corrupted'
		for churn2 in handles.drain() 'handlesDrained'
			churn2.stop()
		end 'handlesDrained'
		scavenger.stop()
		return 3
	end 'corrupted'
	for churn3 in handles.drain() 'handlesDrained'
		churn3.stop()
	end 'handlesDrained'
	scavenger.stop()
	return 0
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
total built=232972800 absorbed=116486400 wrong=0 rounds=232972800 sweeps=360
```

<!-- test: slab-sharding.services-churning-one-size-class-keep-their-sums -->
<!-- procs: 4 -->
Six services build 1000-byte pads, so every box of every service lives in one size class. Each service builds a population of `String`s per round, hands every second one to the next service of a ring to drop, and drops the rest at the end of the round, over four processors, so the one class's refills, its frees of boxes another service allocated and its releases of emptied runs meet each other on the one list.

Each object carries its own key and fill byte, and the check reads every byte, as in the case above: `wrong` counts a changed length or sum and must be 0. The printed totals are functions of the rounds and the sizes alone.

This is a safety net for the heap's locking, not a discriminator for it: a race shows as a failure rate across runs, a corrupted sum, a runtime abort or a leak at exit (the exit code is pinned to 0).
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

service Churn has stopPolicy Drain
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
	let pads = TallyArray from [1000, 1000, 1000, 1000, 1000, 1000]
	let populations = TallyArray from [360, 360, 360, 360, 360, 360]
	var handles = ChurnHandleArray.create(0)
	for i in 0 upto ServiceCount 'spawnEach'
		let fill = try fills.get(i) otherwise panic("churn: fills.get OOB at {i}")
		let pad = try pads.get(i) otherwise panic("churn: pads.get OOB at {i}")
		let population = try populations.get(i) otherwise panic("churn: populations.get OOB at {i}")
		let churn = spawn Churn.create(fill.clone(), fillByte: (FirstFillByte + i) as Tally, padLength: pad, population: population)
		handles.push(churn)
	end 'spawnEach'
	var roundBytes = 0 as Tally
	for _ in 0 upto Rounds 'eachRound'
		var replies = TallyPromiseArray.create(0)
		for i in 0 upto ServiceCount 'sendEach'
			let mine = (try handles.get(i as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			let next = (try handles.get((i + 1) mod ServiceCount as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			replies.push(try mine.round(next) otherwise panic("churn: a service's mailbox holds a round"))
		end 'sendEach'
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
	if wrong != 0 'corrupted'
		for churn2 in handles.drain() 'handlesDrained'
			churn2.stop()
		end 'handlesDrained'
		return 3
	end 'corrupted'
	for churn3 in handles.drain() 'handlesDrained'
		churn3.stop()
	end 'handlesDrained'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
service 0: built=43632000 absorbed=21816000 wrong=0
service 1: built=43632000 absorbed=21816000 wrong=0
service 2: built=43632000 absorbed=21816000 wrong=0
service 3: built=43632000 absorbed=21816000 wrong=0
service 4: built=43632000 absorbed=21816000 wrong=0
service 5: built=43632000 absorbed=21816000 wrong=0
total built=261792000 absorbed=130896000 wrong=0 rounds=261792000
```

<!-- test: slab-sharding.services-churning-one-size-class-keep-their-sums-while-another-service-scavenges -->
<!-- procs: 4 -->
The churn of the one-class case with a seventh service that calls `HeapStats.scavenge()` three times per round and yields between the calls, so the release pass runs over the one class's runs while the six services refill from them. A run the pass releases must not be one a refill has just taken.

What is asserted is what the churn asserts: no object is corrupted (`wrong=0`), the totals are the rounds' and the sizes' own, every scavenger pass ran (`sweeps=360`), and the program exits 0, which is the leak check and the runtime's own aborts. The number of bytes a scavenge released is not printed or asserted: it depends on what the churn had emptied at that instant.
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

let SweepsPerRound = 3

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

service Churn has stopPolicy Drain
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

service Scavenger has stopPolicy Drain
	var passes as Tally

	static function create() returns Self
		return Self{passes: 0}
	end 'create'

	export function sweep(mutates self, count Tally) returns Tally
		for _ in 0 upto count 'passes'
			_ = HeapStats.scavenge()
			self.passes = try self.passes + 1 otherwise panic("out of range")
			Scheduler.yield()
		end 'passes'
		return self.passes
	end 'sweep'
end 'Scavenger'

function main() returns ExitCode
	let scavenger = spawn Scavenger.create()
	let fills = StringArray from ["a", "b", "c", "d", "e", "f"]
	let pads = TallyArray from [1000, 1000, 1000, 1000, 1000, 1000]
	let populations = TallyArray from [360, 360, 360, 360, 360, 360]
	var handles = ChurnHandleArray.create(0)
	for i in 0 upto ServiceCount 'spawnEach'
		let fill = try fills.get(i) otherwise panic("churn: fills.get OOB at {i}")
		let pad = try pads.get(i) otherwise panic("churn: pads.get OOB at {i}")
		let population = try populations.get(i) otherwise panic("churn: populations.get OOB at {i}")
		let churn = spawn Churn.create(fill.clone(), fillByte: (FirstFillByte + i) as Tally, padLength: pad, population: population)
		handles.push(churn)
	end 'spawnEach'
	var roundBytes = 0 as Tally
	var sweeps = 0 as Tally
	for _ in 0 upto Rounds 'eachRound'
		var replies = TallyPromiseArray.create(0)
		let sweeping = try scavenger.sweep(SweepsPerRound) otherwise panic("churn: the scavenger's mailbox holds a round")
		for i in 0 upto ServiceCount 'sendEach'
			let mine = (try handles.get(i as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			let next = (try handles.get((i + 1) mod ServiceCount as Count) otherwise panic("churn: handles.get OOB at {i}")).handle
			replies.push(try mine.round(next) otherwise panic("churn: a service's mailbox holds a round"))
		end 'sendEach'
		for p in replies.drain() 'join'
			roundBytes = try roundBytes + (await p) otherwise panic("out of range")
		end 'join'
		sweeps = await sweeping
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
	print("total built={built} absorbed={absorbed} wrong={wrong} rounds={roundBytes} sweeps={sweeps}\n")
	if wrong != 0 'corrupted'
		for churn2 in handles.drain() 'handlesDrained'
			churn2.stop()
		end 'handlesDrained'
		scavenger.stop()
		return 3
	end 'corrupted'
	for churn3 in handles.drain() 'handlesDrained'
		churn3.stop()
	end 'handlesDrained'
	scavenger.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
service 0: built=43632000 absorbed=21816000 wrong=0
service 1: built=43632000 absorbed=21816000 wrong=0
service 2: built=43632000 absorbed=21816000 wrong=0
service 3: built=43632000 absorbed=21816000 wrong=0
service 4: built=43632000 absorbed=21816000 wrong=0
service 5: built=43632000 absorbed=21816000 wrong=0
total built=261792000 absorbed=130896000 wrong=0 rounds=261792000 sweeps=360
```
