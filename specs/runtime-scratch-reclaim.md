---
feature: runtime-scratch-reclaim
status: stable
keywords: [runtime, green-threads, record, free list, recycle, memory, reclaim]
category: system
---

# A finished green thread's record is RECYCLED

## Documentation

The green-thread scheduler needs a record for each thread, a region the language cannot name. A finished
thread's record goes onto its processor's free list and serves the next spawn, zeroed, before a fresh one is
carved from the scheduler's record arena, so the records are type-stable: a read through a handle whose thread is
gone lands in a record, never in memory that has been given to something else.

The records a program ever carves number at most its peak concurrent population plus what other processors'
lists hold, and a processor's list holds fewer than 64. A loop that spawns and awaits one thread at a time
cycles one record.

The runtime's own records are outside what the heap counts (`HeapStats` counts what the program allocated), so a
spawn that is served by the free list moves neither `HeapStats.allocationsMade()` nor
`HeapStats.allocationsLive()`, and `Scheduler.counters().recycledThreads` counts the spawns the free list served.

The case warms the scheduler first: the record the first thread leaves on its processor's free list is the one
the window reuses, so the window contains only recycled spawns. It runs at one processor, because a reuse count
is exact only while every reclaim and spawn share one processor's list.

## Tests

<!-- test: runtime-scratch-reclaim.spawn-await-loop-is-bounded -->
<!-- procs: 1 -->
**THE GT RECORD ITSELF, AND IT IS RECYCLED RATHER THAN RETURNED.** `__gt_reclaim` puts a finished
thread's record on its processor's free list (Go's `gfput`), and `__gt_spawn` takes the next one from
there, zeroed, before it carves a fresh one from the scheduler's record arena (Go's `gfget`). The records
are TYPE-STABLE, as Go's `g` records are: a read through a handle whose thread is gone — `awaitAny()` over
a promise already awaited (`await-any.md`) — lands in a GT record rather than in memory that has been
given to something else.

⭐ **THE MEMORY IS STILL BOUNDED.** Every record on a list was live at some moment, and a fresh one is
carved only when the spawning processor's list and the global list are both empty. So the records a
program ever carves number at most its peak concurrent population plus what other processors' lists
hold, and a processor's list holds fewer than 64 — Go's bound for its `gFree` lists. A loop that spawns
and awaits one thread at a time cycles ONE record.

Eight spawn/await pairs after a warm-up whose struct is already on the list: every spawn is served
by the free list (`Scheduler.counters().recycledThreads` grows by exactly 8), none asks the allocator
(`HeapStats.allocationsMade()` does not move — a green thread's record comes from the scheduler's arena and its
stack from `osAllocPages`, and the heap counts neither), and nothing is left live
(`HeapStats.allocationsLive()` does not move). The case runs at one processor: a reuse count is exact only
while every reclaim and spawn share one processor's list, and a preempted `main` can resume on another.
```maxon
// native-only: scheduler
function work(n Integer) returns Integer
	return try n + 1 otherwise panic("out of range")
end 'work'

function spawnAndAwait(seed Integer) returns Integer
	let p = async work(seed)
	return await p
end 'spawnAndAwait'

function main() returns ExitCode
	var acc = spawnAndAwait(0)
	let totalBefore = HeapStats.allocationsMade()
	let liveBefore = HeapStats.allocationsLive()
	let recycledBefore = Scheduler.counters().recycledThreads
	acc = spawnAndAwait(acc)
	acc = spawnAndAwait(acc)
	acc = spawnAndAwait(acc)
	acc = spawnAndAwait(acc)
	acc = spawnAndAwait(acc)
	acc = spawnAndAwait(acc)
	acc = spawnAndAwait(acc)
	acc = spawnAndAwait(acc)
	let totalGrew = try HeapStats.allocationsMade() - totalBefore otherwise panic("out of range")
	let liveGrew = try HeapStats.allocationsLive() - liveBefore otherwise panic("out of range")
	let recycled = try Scheduler.counters().recycledThreads - recycledBefore otherwise panic("out of range")
	var score = 0 as Integer
	if acc == 9 'everyThreadRanExactlyOnce'
		score = score + 1
	end 'everyThreadRanExactlyOnce'
	if totalGrew == 0 and recycled == 8 'everySpawnReusedAStruct'
		score = score + 2
	end 'everySpawnReusedAStruct'
	if liveGrew == 0 'andNothingWasLeftLive'
		score = score + 4
	end 'andNothingWasLeftLive'
	return score as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```
