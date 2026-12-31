---
feature: builtins-mm-counters
status: stable
keywords: [builtins, __Builtins, memory, allocator, counters, instrumentation, HeapStats]
category: system
---

# The `__Builtins.mm*()` memory-traffic counters

## Documentation

`__Builtins` is the compiler's builtin TYPE, whose static methods are INTRINSICS rather than
functions any file declares. This spec pins the three that read the heap's own counters of what the program allocated:

| Intrinsic | Meaning |
|---|---|
| `__Builtins.mmAllocTotal()` | cumulative count of allocations since process start |
| `__Builtins.mmAllocLive()` | allocations currently live |
| `__Builtins.mmAllocBytes()` | cumulative bytes handed out by those allocations |

⭐ **AND THREE MORE THAT ASK THE SAME QUESTION OF ONE THREAD**, because the three above are
process-wide and a POOL cannot be measured with a process-wide column — a bracket opened inside a worker
counts every other worker's traffic:

| Intrinsic | Meaning |
|---|---|
| `__Builtins.threadAllocTotal()` | cumulative allocations by the CALLING thread |
| `__Builtins.threadFreeTotal()` | cumulative frees by the calling thread |
| `__Builtins.threadAllocBytes()` | cumulative bytes handed to the calling thread |

They count frees rather than a live figure, because a live count per thread would mean nothing — a thread does not own
the boxes it allocated and may exit with them alive. A program with no other threads answers all three from the
process-wide totals below: single-threaded, *"what did this thread allocate"* and *"what did this process allocate"*
are one question.

⭐⭐ **AND THREE THAT ASK IT OF THE WHOLE PROCESS, AS TOTALS THAT ONLY RISE:**

| Intrinsic | Meaning |
|---|---|
| `__Builtins.processAllocTotal()` | cumulative allocations by every thread |
| `__Builtins.processFreeTotal()` | cumulative frees by every thread |
| `__Builtins.processAllocBytes()` | cumulative bytes handed out to every thread |

Each heap counts its own thread's allocations with a plain add and a reading sums the heaps, so every word summed only
rises and a reading never stands below an earlier one whatever other threads are doing — which is the one property a
bracket needs, because the difference of two readings is then never negative. The three at the top cannot give a bracket
that property: a live figure is a total less its frees, two columns stepped at two different instants.

All nine take no arguments and answer an `int`. A program reads the same counters through `HeapStats`
(`HeapStats.allocationsMade()`, `allocationsLive()`, `bytesAllocated()`, `HeapStats.thread()` and `HeapStats.process()`).

### What is counted

The heap counts the allocations a program asks for: a record, a buffer, a string. A buffer that grows counts one
allocation of its new size and one free of the box it leaves, so the counts are a function of the program's requests and
never of where the heap placed them. The runtime's own records, which the program never allocated, are left out: a
behaviour's record (the record of a message), a posted record, a timer's record and the like, since such a record is freed by
whichever thread lets it go last and a count of it would land in the process total inside another thread's window by chance.

In a program where one thread runs, `freed = Δtotal − Δlive` over any interval, and every count is reproducible on the same
input — which is what lets a suite gate on memory where it cannot gate on wall time. A free path that walked a cumulative
counter back would report a phase that allocated and released a million boxes as having done nothing, so no free touches
a total.

### The counters are LIVE, so the cases assert PROPERTIES

The byte figures depend on the heap's own sizes, so the cases assert what cannot vary: monotonicity, an invariant between
two columns, a DELTA across a known allocation, a figure that scales with the request, and a return to a floor across a
scope exit.

Every `__Builtins` member is library-tier: only a source file under `stdlib/` or `runtime/` may call one,
and a call from anywhere else is E3185. The cases below call the intrinsics themselves, so they compile in
the library tier (`<!-- tier: stdlib -->`).

## Tests

<!-- test: builtins-mm-counters.total-is-monotonic-and-moves -->
<!-- tier: stdlib -->
The cumulative counter never decreases, and a real allocation moves it. The second half is what a
lowering that summed the wrong column — or answered a constant — fails first.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	let before = __Builtins.mmAllocTotal()
	var buf = ByteArray.create(0)
	buf.push(1)
	let after = __Builtins.mmAllocTotal()
	var score = 0 as Count
	if after >= before 'monotonic'
		score = score + 1
	end 'monotonic'
	if after > before 'moved'
		score = score + 2
	end 'moved'
	return score as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: builtins-mm-counters.live-returns-to-its-floor -->
<!-- tier: stdlib -->
**THE CASE THAT SEPARATES THE TWO TRACKED COLUMNS.** An array built and dropped inside a called
function leaves the LIVE count exactly where it was, while the CUMULATIVE count is strictly higher.
It is the leak gate's own invariant read at a finer granularity, and it fails three different ways:
a live counter the free path never decrements, a cumulative counter the free path DOES decrement,
and either intrinsic wired to the other's slot.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function fill()
	var buf = ByteArray.create(0)
	for _ in 0 upto 64 'push'
		buf.push(3)
	end 'push'
end 'fill'

function main() returns ExitCode
	let liveBefore = __Builtins.mmAllocLive()
	let totalBefore = __Builtins.mmAllocTotal()
	fill()
	let liveAfter = __Builtins.mmAllocLive()
	let totalAfter = __Builtins.mmAllocTotal()
	var score = 0 as Count
	if liveAfter == liveBefore 'liveCameBack'
		score = score + 3
	end 'liveCameBack'
	if totalAfter > totalBefore 'totalDidNotComeBack'
		score = score + 4
	end 'totalDidNotComeBack'
	return score as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: builtins-mm-counters.bytes-scale-with-the-request -->
<!-- tier: stdlib -->
**THE CASE THAT SAYS A BYTE COLUMN IS BYTES AND NOT A COUNT.** Filling 1024 elements moves the volume by
more than filling 16 does, and by at least the payload asked for; a counter that ticked once per
allocation would move by roughly the same small number both times.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

typealias PushCount = int(0 to 65536)

function volume() returns BytePos
	return __Builtins.mmAllocBytes() as BytePos
end 'volume'

function fill(n PushCount)
	var buf = ByteArray.create(0)
	for _ in 0 upto n 'push'
		buf.push(3)
	end 'push'
end 'fill'

function main() returns ExitCode
	let before = volume()
	fill(16)
	let afterSmall = volume()
	fill(1024)
	let afterLarge = volume()
	let small = try afterSmall - before otherwise panic("a cumulative counter falls")
	let large = try afterLarge - afterSmall otherwise panic("a cumulative counter falls")
	var score = 0 as Count
	if large > small 'bytesScaleWithTheRequest'
		score = score + 2
	end 'bytesScaleWithTheRequest'
	if large >= 1024 'atLeastThePayloadAsked'
		score = score + 3
	end 'atLeastThePayloadAsked'
	return score as ExitCode
end 'main'
```
```exitcode
5
```

<!-- test: builtins-mm-counters.total-is-never-below-live -->
<!-- tier: stdlib -->
The invariant that must hold at every observation point: an allocation must be counted before it can be live. It is what a
cumulative counter that had been wired to the free path — or a live counter that double-counted — breaks.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function main() returns ExitCode
	var buf = ByteArray.create(0)
	buf.push(1)
	let total = __Builtins.mmAllocTotal()
	let live = __Builtins.mmAllocLive()
	var score = 0 as Count
	if total >= live 'trackedInvariant'
		score = score + 1
	end 'trackedInvariant'
	return score as ExitCode
end 'main'
```
```exitcode
1
```

<!-- test: builtins-mm-counters.a-known-box-pattern-moves-each-column-by-its-exact-figure -->
<!-- tier: stdlib -->
**THE EXACT FIGURES FOR A KNOWN ALLOCATION PATTERN, AND THE ONLY CASE HERE THAT PINS A COLUMN TO A NUMBER.**
Inside a window, one hundred rounds each make an empty array, which is the shared empty array and costs nothing, and a second
that one byte is pushed into, and drop both. The push costs two requests, the array's box of 24 bytes and its first buffer
of 16, the smallest box of the heap, so the window moves the tracked total by 200, its live count by 0 and its byte column by
4000, and the three per-thread columns by 200, 200 and 4000. A box credited to the wrong column, or twice to one, fails exactly one of the seven.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function churn(rounds Count) returns Count
	var seen = 0 as Count
	for _ in 0 upto rounds 'each'
		let empty = ByteArray.create(0)
		var one = ByteArray.create(0)
		one.push(1)
		seen = try seen + empty.count() + one.count() otherwise panic("out of range")
	end 'each'
	return seen
end 'churn'

function main() returns ExitCode
	let totalBefore = __Builtins.mmAllocTotal()
	let liveBefore = __Builtins.mmAllocLive()
	let bytesBefore = __Builtins.mmAllocBytes()
	let threadAllocsBefore = __Builtins.threadAllocTotal()
	let threadFreesBefore = __Builtins.threadFreeTotal()
	let threadBytesBefore = __Builtins.threadAllocBytes()
	let seen = churn(100)
	var score = 0 as Count
	if (try __Builtins.mmAllocTotal() - totalBefore otherwise panic("a cumulative counter falls")) == 200 'trackedTotal'
		score = score + 1
	end 'trackedTotal'
	if (try __Builtins.mmAllocLive() - liveBefore otherwise panic("a cumulative counter falls")) == 0 'trackedLive'
		score = score + 2
	end 'trackedLive'
	if (try __Builtins.mmAllocBytes() - bytesBefore otherwise panic("a cumulative counter falls")) == 4000 'trackedBytes'
		score = score + 4
	end 'trackedBytes'
	if (try __Builtins.threadAllocTotal() - threadAllocsBefore otherwise panic("a cumulative counter falls")) == 200 'threadAllocs'
		score = score + 16
	end 'threadAllocs'
	if (try __Builtins.threadFreeTotal() - threadFreesBefore otherwise panic("a cumulative counter falls")) == 200 'threadFrees'
		score = score + 32
	end 'threadFrees'
	if (try __Builtins.threadAllocBytes() - threadBytesBefore otherwise panic("a cumulative counter falls")) == 4000 'threadBytes'
		score = score + 64
	end 'threadBytes'
	if seen == 100 'theLoopRan'
		score = score + 128
	end 'theLoopRan'
	return score as ExitCode
end 'main'
```
```exitcode
247
```

<!-- test: builtins-mm-counters.an-oversize-box-moves-each-column-by-its-request -->
<!-- tier: stdlib -->
**A BOX FAR PAST ANY SMALL SIZE IS COUNTED AS ONE REQUEST.** An empty array reserved to 300000 bytes and dropped in a window
moves the tracked total by 2 (the record and the buffer), its live count by 0, and its byte column by at least the 300000
bytes asked for; the per-thread columns move by 2, 2 and at least 300000.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function reserveAndDrop(bytes Count) returns Count
	var big = ByteArray.create(0)
	big.reserve(bytes)
	return big.count() + 1
end 'reserveAndDrop'

function main() returns ExitCode
	let totalBefore = HeapStats.allocationsMade()
	let liveBefore = HeapStats.allocationsLive()
	let bytesBefore = HeapStats.bytesAllocated()
	let threadAllocsBefore = HeapStats.threadAllocations()
	let threadFreesBefore = HeapStats.threadFrees()
	let threadBytesBefore = HeapStats.threadBytes()
	let seen = reserveAndDrop(300000)
	var score = 0 as Count
	if (try HeapStats.allocationsMade() - totalBefore otherwise panic("a cumulative counter falls")) == 2 'trackedTotal'
		score = score + 1
	end 'trackedTotal'
	if HeapStats.allocationsLive() == liveBefore 'trackedLive'
		score = score + 2
	end 'trackedLive'
	if (try HeapStats.bytesAllocated() - bytesBefore otherwise panic("a cumulative counter falls")) >= 300000 'trackedBytes'
		score = score + 4
	end 'trackedBytes'
	if (try HeapStats.threadAllocations() - threadAllocsBefore otherwise panic("a cumulative counter falls")) == 2 'threadAllocs'
		score = score + 16
	end 'threadAllocs'
	if (try HeapStats.threadFrees() - threadFreesBefore otherwise panic("a cumulative counter falls")) == 2 'threadFrees'
		score = score + 32
	end 'threadFrees'
	if (try HeapStats.threadBytes() - threadBytesBefore otherwise panic("a cumulative counter falls")) >= 300000 'threadBytes'
		score = score + 64
	end 'threadBytes'
	if seen == 1 'theWindowRan'
		score = score + 128
	end 'theWindowRan'
	return score as ExitCode
end 'main'
```
```exitcode
247
```

<!-- test: builtins-mm-counters.each-box-moves-each-column-by-its-own-request -->
**EVERY ARRAY MOVES EACH COLUMN BY ITS OWN REQUESTS.** An empty array that one byte is pushed into, created and dropped in a
window, moves the tracked total by 2, its box and its buffer, its live count by 0 and the per-thread allocation and free columns
by 2 each; its byte columns move by what the heap was asked for, whatever that is. Eight of them move every column by exactly
eight times that: the counts are a function of the program's requests, so a column wired to another's slot, or one that kept a
figure from an earlier window, fails.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function churn(rounds Count) returns Count
	var seen = 0 as Count
	for _ in 0 upto rounds 'each'
		var one = ByteArray.create(0)
		one.push(1)
		seen = try seen + one.count() otherwise panic("out of range")
	end 'each'
	return seen
end 'churn'

function gap(after HeapCount, before HeapCount) returns HeapCount
	return try after - before otherwise panic("a cumulative counter falls")
end 'gap'

function byteGap(after HeapBytes, before HeapBytes) returns HeapBytes
	return try after - before otherwise panic("a cumulative counter falls")
end 'byteGap'

function main() returns ExitCode
	let totalA = HeapStats.allocationsMade()
	let liveA = HeapStats.allocationsLive()
	let bytesA = HeapStats.bytesAllocated()
	let threadAllocsA = HeapStats.threadAllocations()
	let threadFreesA = HeapStats.threadFrees()
	let threadBytesA = HeapStats.threadBytes()
	let one = churn(1)
	let totalB = HeapStats.allocationsMade()
	let liveB = HeapStats.allocationsLive()
	let bytesB = HeapStats.bytesAllocated()
	let threadAllocsB = HeapStats.threadAllocations()
	let threadFreesB = HeapStats.threadFrees()
	let threadBytesB = HeapStats.threadBytes()
	let eight = churn(8)
	let totalC = HeapStats.allocationsMade()
	let liveC = HeapStats.allocationsLive()
	let bytesC = HeapStats.bytesAllocated()
	let threadAllocsC = HeapStats.threadAllocations()
	let threadFreesC = HeapStats.threadFrees()
	let threadBytesC = HeapStats.threadBytes()
	let oneBytes = byteGap(bytesB, before: bytesA)
	let oneThreadBytes = byteGap(threadBytesB, before: threadBytesA)
	var score = 0 as Count
	if gap(totalB, before: totalA) == 2 and gap(totalC, before: totalB) == 16 'trackedTotal'
		score = score + 1
	end 'trackedTotal'
	if liveB == liveA and liveC == liveB 'trackedLive'
		score = score + 2
	end 'trackedLive'
	if oneBytes > 0 and byteGap(bytesC, before: bytesB) == (try oneBytes * 8 otherwise panic("a small figure")) 'trackedBytes'
		score = score + 4
	end 'trackedBytes'
	if gap(threadAllocsB, before: threadAllocsA) == 2 and gap(threadAllocsC, before: threadAllocsB) == 16 'threadAllocs'
		score = score + 16
	end 'threadAllocs'
	if gap(threadFreesB, before: threadFreesA) == 2 and gap(threadFreesC, before: threadFreesB) == 16 'threadFrees'
		score = score + 32
	end 'threadFrees'
	if oneThreadBytes > 0 and byteGap(threadBytesC, before: threadBytesB) == (try oneThreadBytes * 8 otherwise panic("a small figure")) 'threadBytes'
		score = score + 64
	end 'threadBytes'
	if one == 1 and eight == 8 'theLoopRan'
		score = score + 128
	end 'theLoopRan'
	return score as ExitCode
end 'main'
```
```exitcode
247
```

<!-- test: builtins-mm-counters.a-message-moves-no-tracked-allocation -->
<!-- tier: stdlib -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐⭐ **A MESSAGE IS COPIED INTO ITS MAILBOX, SO SENDING ONE MOVES NO TRACKED COLUMN.** The sender fills its
green thread's staging buffer and `__cown_send` copies it into a behaviour record linked into the cown's queue; the
runner reads it from there. Nothing is boxed, so `mmAllocTotal` does not move per message. The case
compares two windows on one service whose messages carry only `Integer`s: ONE awaited `read`, and
eight `add`s that return nothing followed by the same awaited `read`. The two must move the tracked count by
the same amount — whatever an awaited reply costs, it costs it once in each window — so a message that
allocated a tracked box would put the second window eight above the first, and nothing else can.

⚠ **THE WARM-UP `read` IS WHAT MAKES THE WINDOWS COMPARABLE.** It is sent before either window, so every
one-time cost of a first message is paid before the first reading. The behaviour records and `main`'s staging
buffer are scaffolding the counts leave out, so neither can
move the column this case reads.
```maxon
typealias Integer = int(i64.min to i64.max)

service Adder has stopPolicy Drain
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Integer)
		self.total = try self.total + n otherwise panic("a small total")
	end 'add'

	export function read() returns Integer
		return self.total
	end 'read'
end 'Adder'

let queuedMessages = 8

let sumOfQueued = 28

function main() returns ExitCode
	let c = spawn Adder.create()
	let warm = try await c.read() otherwise -1
	let oneBefore = __Builtins.mmAllocTotal()
	let one = try await c.read() otherwise -1
	let oneAfter = __Builtins.mmAllocTotal()
	let manyBefore = __Builtins.mmAllocTotal()
	for i in 0 upto queuedMessages 'queue'
		try c.add(i) otherwise panic("an open mailbox with room takes the send")
	end 'queue'
	let many = try await c.read() otherwise -1
	let manyAfter = __Builtins.mmAllocTotal()
	c.stop()
	var score = 0 as Count
	if warm == 0 and one == 0 and many == sumOfQueued 'everyMessageWasHandled'
		score = score + 1
	end 'everyMessageWasHandled'
	if (try manyAfter - manyBefore otherwise panic("a count falls")) == (try oneAfter - oneBefore otherwise panic("a count falls")) 'aMessageMovesNoTrackedAllocation'
		score = score + 2
	end 'aMessageMovesNoTrackedAllocation'
	return score as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: builtins-mm-counters.the-counters-run-on-wasm -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
**THE ACCEPTANCE HALF OF THE TARGET PAIR.** The three counters this compiler has (`mmAllocTotal`, `mmAllocLive` and
`mmAllocBytes`, the heap's own totals) reach no OS, so they lower on every target the compiler emits and are refused
nowhere. Pinned on the lane that REFUSES `__Builtins.threadCpuTicks()` (`builtins-clock.md`'s `thread-cpu-ticks-rejected-on-wasm`),
because that refusal alone cannot tell a narrow gate from a compiler that has stopped serving the whole instrumentation
family there. The raw columns of maxon's allocator (`mmRawAllocTotal`, `mmRawAllocLive` and `mmRawAllocBytes`) have no
counterpart here (docs/DIFFERENCES.md), so the case names the three there are.
```maxon
function main() returns ExitCode
	var buf = ByteArray.create(0)
	buf.push(1)
	var score = 0 as Count
	if __Builtins.mmAllocTotal() > 0 'total'
		score = score + 1
	end 'total'
	if __Builtins.mmAllocLive() > 0 'live'
		score = score + 1
	end 'live'
	if __Builtins.mmAllocBytes() > 0 'bytes'
		score = score + 1
	end 'bytes'
	return score as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: builtins-mm-counters.a-thread-is-billed-only-its-own-allocations -->
<!-- tier: stdlib -->
⭐⭐⭐ **THE CASE THE POOL NEEDS, AND THE ONE THE SIX ABOVE STRUCTURALLY CANNOT BE.** Every column above is
summed over every row, so each answers for the whole PROCESS — exact while ONE thread allocates and
worthless the moment several do: a bracket opened inside a worker counts every other worker's traffic for
the whole of its span.

The three per-thread columns answer the same question of the CALLING GREEN THREAD. Both halves below are
necessary and neither alone is enough:

* **SERIAL, they must AGREE TO THE DIGIT.** A per-thread column that merely moved could be anything; what
  makes it a memory figure is that it equals the process's own when the process is one thread. This is also
  what keeps a main-thread phase row and the run total commensurable.
* **CONCURRENT, they must DIVERGE.** The service allocates tens of thousands of times inside an interval in
  which `main` is parked on `await` and allocates almost nothing. A per-thread column that was secretly the
  process-wide one passes the first half and fails here.

⚠ The spawn comes FIRST so both readings are taken with a scheduler already installed — it comes up lazily,
and before it there is no green thread for a per-thread column to be about. `main` awaits a `ready` reply
before the serial window, because the factory runs on the service's own green thread and its allocation
would otherwise land inside that window.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

service Churn has stopPolicy Drain
	var rounds as Integer

	static function create() returns Self
		return Self{rounds: 0}
	end 'create'

	export function ready() returns Integer
		return self.rounds
	end 'ready'

	export function churn(mutates self, n Integer) returns Integer
		var buf = Bytes.create(0)
		for _ in 0 upto n 'push'
			buf.push(3)
		end 'push'
		self.rounds = try self.rounds + 1 otherwise panic("a count of rounds past the range")
		return buf.count() as Integer
	end 'churn'
end 'Churn'

function processWide() returns Count
	return __Builtins.mmAllocTotal()
end 'processWide'

function gap(after Count, before Count) returns Count
	return try after - before otherwise panic("a cumulative counter falls")
end 'gap'

function main() returns ExitCode
	let h = spawn Churn.create()
	_ = try await h.ready() otherwise panic("an open mailbox with room takes the send")
	let serialThreadBefore = __Builtins.threadAllocTotal()
	let serialProcessBefore = processWide()
	var warm = Bytes.create(0)
	for _ in 0 upto 4096 'warm'
		warm.push(1)
	end 'warm'
	let serialThread = gap(__Builtins.threadAllocTotal(), before: serialThreadBefore)
	let serialProcess = gap(processWide(), before: serialProcessBefore)
	let busyThreadBefore = __Builtins.threadAllocTotal()
	let busyProcessBefore = processWide()
	let reply = try h.churn(60000) otherwise panic("an open mailbox with room takes the send")
	_ = await reply
	let busyThread = gap(__Builtins.threadAllocTotal(), before: busyThreadBefore)
	let busyProcess = gap(processWide(), before: busyProcessBefore)
	h.stop()
	var score = 0 as Count
	if serialThread > 0 and serialThread == serialProcess 'serialSourcesAgree'
		score = score + 1
	end 'serialSourcesAgree'
	if busyProcess > busyThread 'theServiceIsNotBilledToMain'
		score = score + 2
	end 'theServiceIsNotBilledToMain'
	if __Builtins.threadFreeTotal() > 0 and __Builtins.threadAllocBytes() > 0 'theOtherTwoColumnsMove'
		score = score + 4
	end 'theOtherTwoColumnsMove'
	return score as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: builtins-mm-counters.process-totals-agree-with-the-counted-columns-while-one-thread-runs -->
<!-- tier: stdlib -->
⭐⭐ **THE CASE THAT SAYS WHAT EACH PROCESS-WIDE TOTAL IS.** With one thread running, the allocation count and the live count
are exact, so the allocation total must equal the count and the free total must equal that count less the live count — to the
digit. Each half fails a reader wired to the wrong column.

It spawns nothing, so it runs on every lane — including wasm32-wasi, which makes it the acceptance half of
the target pair for these three as `all-six-run-on-wasm` is for the six.
```maxon
typealias Byte = int(0 to u8.max)

typealias ByteArray = Array with Byte

function fillAndDrop()
	var buf = ByteArray.create(0)
	for _ in 0 upto 64 'push'
		buf.push(3)
	end 'push'
end 'fillAndDrop'

function main() returns ExitCode
	fillAndDrop()
	let allocs = __Builtins.processAllocTotal()
	let frees = __Builtins.processFreeTotal()
	let total = __Builtins.mmAllocTotal()
	let live = __Builtins.mmAllocLive()
	var score = 0 as Count
	if allocs > 0 and allocs == total 'allocsAreTheCount'
		score = score + 1
	end 'allocsAreTheCount'
	if frees > 0 and frees == (try total - live otherwise panic("a live count above its total")) 'freesAreTotalLessLive'
		score = score + 2
	end 'freesAreTotalLessLive'
	return score as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: builtins-mm-counters.process-totals-agree-with-the-calling-thread-while-it-is-the-only-one -->
<!-- tier: stdlib -->
**THE PROCESS-WIDE TOTALS AND THE PER-THREAD COLUMNS ARE ONE QUANTITY**, so a reading of one sits beside
a reading of the other in one table. While `main` is the only thread allocating, all three
deltas must agree to the digit — the byte pair included, because both count a box's header with its payload.
A process total that answered the header-free volume fails the byte half; one wired to a tracked column
fails the count halves.

⚠ The spawn comes FIRST so `main` runs on a green thread with columns of its own. The factory runs on the
service's own green thread, so `main` awaits one reply before the window opens: the service has then built
itself and is idle throughout.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

service Idle has stopPolicy Drain
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function ping(mutates self, n Integer) returns Integer
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return try n + 1 otherwise panic("out of range")
	end 'ping'
end 'Idle'

function fillAndDrop()
	var buf = Bytes.create(0)
	for _ in 0 upto 4096 'push'
		buf.push(1)
	end 'push'
end 'fillAndDrop'

function main() returns ExitCode
	let h = spawn Idle.create()
	var score = try await h.ping(0) otherwise 0
	let threadAllocsBefore = __Builtins.threadAllocTotal()
	let threadFreesBefore = __Builtins.threadFreeTotal()
	let threadBytesBefore = __Builtins.threadAllocBytes()
	let allocsBefore = __Builtins.processAllocTotal()
	let freesBefore = __Builtins.processFreeTotal()
	let bytesBefore = __Builtins.processAllocBytes()
	fillAndDrop()
	let allocs = try __Builtins.processAllocTotal() - allocsBefore otherwise panic("out of range")
	let frees = try __Builtins.processFreeTotal() - freesBefore otherwise panic("out of range")
	let bytes = try __Builtins.processAllocBytes() - bytesBefore otherwise panic("out of range")
	let threadAllocs = try __Builtins.threadAllocTotal() - threadAllocsBefore otherwise panic("out of range")
	let threadFrees = try __Builtins.threadFreeTotal() - threadFreesBefore otherwise panic("out of range")
	let threadBytes = try __Builtins.threadAllocBytes() - threadBytesBefore otherwise panic("out of range")
	if allocs > 0 and allocs == threadAllocs 'allocsAgree'
		score = try score + 2 otherwise panic("out of range")
	end 'allocsAgree'
	if frees > 0 and frees == threadFrees 'freesAgree'
		score = try score + 4 otherwise panic("out of range")
	end 'freesAgree'
	if bytes > allocs and bytes == threadBytes 'bytesAgree'
		score = try score + 8 otherwise panic("out of range")
	end 'bytesAgree'
	let result = try score as ExitCode otherwise panic("out of range")
	h.stop()
	return result
end 'main'
```
```exitcode
15
```

<!-- test: builtins-mm-counters.process-totals-only-rise-while-another-thread-allocates -->
<!-- tier: stdlib -->
⭐⭐⭐ **THE PROPERTY A BRACKET RESTS ON: NO READING STANDS BELOW AN EARLIER ONE, WHATEVER ELSE IS RUNNING.**
`main` reads all three totals over and over while a service allocates and frees a hundred thousand arrays
on another thread, and counts every reading that came in below the one before it. The count must be 0, and
the free total must have moved by at least the service's frees, so the watched traffic really was counted.

⚠ **NO RUN CAN MAKE A REGRESSION HERE GO RED ON DEMAND.** A figure derived by subtracting two walks — the
shape of the crash described under *AND THREE THAT ASK IT OF THE WHOLE PROCESS* above — goes backwards
only when an allocation lands between its walks, which is timing. This case can catch that by chance and
can never pass it by design; the deterministic definitions are pinned by the two cases above.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

typealias Bytes = Array with Byte

service Churn has stopPolicy Drain
	var rounds as Integer

	static function create() returns Self
		return Self{rounds: 0}
	end 'create'

	export function churn(mutates self, n Integer) returns Integer
		for _ in 0 upto n 'round'
			var buf = Bytes.create(0)
			buf.push(3)
		end 'round'
		self.rounds = try self.rounds + 1 otherwise panic("out of range")
		return n
	end 'churn'
end 'Churn'

function main() returns ExitCode
	let h = spawn Churn.create()
	let freesBefore = __Builtins.processFreeTotal()
	let reply = try h.churn(100000) otherwise panic("an open mailbox with room takes the send")
	var lastAllocs = __Builtins.processAllocTotal()
	var lastFrees = __Builtins.processFreeTotal()
	var lastBytes = __Builtins.processAllocBytes()
	var backwards = 0 as Count
	for _ in 0 upto 20000 'watch'
		let allocs = __Builtins.processAllocTotal()
		let frees = __Builtins.processFreeTotal()
		let bytes = __Builtins.processAllocBytes()
		if allocs < lastAllocs or frees < lastFrees or bytes < lastBytes 'wentBackwards'
			backwards = backwards + 1
		end 'wentBackwards'
		lastAllocs = allocs
		lastFrees = frees
		lastBytes = bytes
	end 'watch'
	let rounds = await reply
	var score = 0 as Count
	if backwards == 0 'onlyRose'
		score = score + 1
	end 'onlyRose'
	if rounds == 100000 and (try __Builtins.processFreeTotal() - freesBefore otherwise panic("out of range")) >= (rounds as Count) 'theServiceWasCounted'
		score = score + 2
	end 'theServiceWasCounted'
	let result = score as ExitCode
	h.stop()
	return result
end 'main'
```
```exitcode
3
```

<!-- test: builtins-mm-counters.alloc-total-arity-checked -->
<!-- tier: stdlib -->
Every one of the nine takes no arguments. An intrinsic has no signature for the ordinary arity check
to read, so each is refused by the same `builtinArity` check `currentProcessId`/`cpuCount` use —
and each names ITSELF, which is what a copy-pasted dispatch arm carrying its neighbour's name would
fail. These cases are front-end only and target-neutral, so they carry no marker.
```maxon
function main() returns ExitCode
	return __Builtins.mmAllocTotal(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-mm-counters/builtins-mm-counters.alloc-total-arity-checked.maxon:3:20: '__Builtins.mmAllocTotal' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-mm-counters.alloc-live-arity-checked -->
<!-- tier: stdlib -->
The live tracked counter, refused the same way and naming itself.
```maxon
function main() returns ExitCode
	return __Builtins.mmAllocLive(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-mm-counters/builtins-mm-counters.alloc-live-arity-checked.maxon:3:20: '__Builtins.mmAllocLive' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-mm-counters.alloc-bytes-arity-checked -->
<!-- tier: stdlib -->
The tracked byte volume, refused the same way and naming itself.
```maxon
function main() returns ExitCode
	return __Builtins.mmAllocBytes(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-mm-counters/builtins-mm-counters.alloc-bytes-arity-checked.maxon:3:20: '__Builtins.mmAllocBytes' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-mm-counters.thread-alloc-total-arity-checked -->
<!-- tier: stdlib -->
The calling thread's allocation column, refused the same way and naming itself.
```maxon
function main() returns ExitCode
	return __Builtins.threadAllocTotal(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-mm-counters/builtins-mm-counters.thread-alloc-total-arity-checked.maxon:3:20: '__Builtins.threadAllocTotal' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-mm-counters.thread-free-total-arity-checked -->
<!-- tier: stdlib -->
The calling thread's free column, refused the same way and naming itself.
```maxon
function main() returns ExitCode
	return __Builtins.threadFreeTotal(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-mm-counters/builtins-mm-counters.thread-free-total-arity-checked.maxon:3:20: '__Builtins.threadFreeTotal' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-mm-counters.thread-alloc-bytes-arity-checked -->
<!-- tier: stdlib -->
The calling thread's byte column, refused the same way and naming itself.
```maxon
function main() returns ExitCode
	return __Builtins.threadAllocBytes(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-mm-counters/builtins-mm-counters.thread-alloc-bytes-arity-checked.maxon:3:20: '__Builtins.threadAllocBytes' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-mm-counters.process-alloc-total-arity-checked -->
<!-- tier: stdlib -->
The process-wide allocation total, refused the same way and naming itself.
```maxon
function main() returns ExitCode
	return __Builtins.processAllocTotal(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-mm-counters/builtins-mm-counters.process-alloc-total-arity-checked.maxon:3:20: '__Builtins.processAllocTotal' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-mm-counters.process-free-total-arity-checked -->
<!-- tier: stdlib -->
The process-wide free total, refused the same way and naming itself.
```maxon
function main() returns ExitCode
	return __Builtins.processFreeTotal(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-mm-counters/builtins-mm-counters.process-free-total-arity-checked.maxon:3:20: '__Builtins.processFreeTotal' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-mm-counters.process-alloc-bytes-arity-checked -->
<!-- tier: stdlib -->
The process-wide byte total, refused the same way and naming itself.
```maxon
function main() returns ExitCode
	return __Builtins.processAllocBytes(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-mm-counters/builtins-mm-counters.process-alloc-bytes-arity-checked.maxon:3:20: '__Builtins.processAllocBytes' expects 0 argument(s) but 1 were provided
```
