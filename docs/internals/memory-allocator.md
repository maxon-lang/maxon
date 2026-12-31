---
title: Memory Allocator
description: The runtime heap — per-thread heaps, the page heap, the central record, scavenging and the zeroing contract.
sidebar:
  order: 4
---

The runtime heap is written in Maxon in `runtime/heap.maxon` and `runtime/pages.maxon`, with layout constants
generated into `runtime/layout_gen.maxon` from `maxon-bin/backend/abi.tsv`. Every build runs the same
allocator code.

## Layers

1. **Page heap (`runtime/pages.maxon`).** Manages OS virtual memory in 8 KiB pages (`pageBytes = 8192`,
   `pageShift = 13`), reserving 64 MiB arenas (`arenaPages = 8192`) from the OS. Protected by a single
   `lock` (`pagesLockOffset`). Supports whole-page allocation (`pageAlloc`, and `chunkAlloc` for a chunk, which
   takes the lowest free run that is long enough at whatever length it has), freeing (`pageFree`), and in-place
   extension (`pageExtend`). An arena's header holds its bitmaps and a 16-bit count for each page, the bytes of the
   page that counted free slots of the central record cover (`coveredPlace`).
2. **Per-thread heap (`runtime/heap.maxon`).** Each OS thread owns a 1024-byte-aligned heap record
   (`heapAlignBytes = 1024`, `heapRecordBytes = 2448`) reachable from `contextHeapOffset`. Every allocated
   box begins with an 8-byte header (`boxHeaderBytes = 8`) packing `centralRecordAddress | sampledBit | classKey`:
   the key in the low 9 bits (`heapKeyMask = 0x1F8`, `heapLargeKey = 504` for large runs), whose lowest bit, which
   no key has, marks an array that is the runtime's own (`heapScaffoldBit = 1`, the log's scratch bytes), the heap
   profile's mark above it (`heapSampledBit = 0x200`), and above both (`heapRecordMask`) the address of the process's
   central record (`pagesCentralOffset`), which is why a record is aligned to 1024 bytes. The header names no thread, and
   no reuse of a slot writes it: `boxCapacity` finds the class's size by it.
3. **Central record (`pagesCentralOffset`).** Holds the freed slots that threads give up, one stack for each class, under its own lock
   (`pagesCentralLockOffset`). A stack lies in *segments*, one page each: two words that link it to the segments below and above, then 1022
   slot addresses. Every segment but the top one is full and none is empty, so nothing is copied as a stack grows, and a hold of
   the lock is bounded by the batch it moves, whatever the record holds. The page for a segment is taken before the
   hold that needs it and given back after the hold that empties it, and up to 4 spares (`mostSpareSegments`) save both where slots
   that threads pass to one another raise and lower a stack by a few segments again and again. Go's `mcentral` keeps its spans in blocks too (`spanSet`, `mspanset.go`), named by a spine that
   grows by a copy and never goes back to the system; links need no spine. The stacks' own words (`centralStacksOffset`) are in the
   page of the central record, a heap's record that no thread owns.

## The locks of the slow paths

The page heap's lock (`pagesLockOffset`) and the central record's (`pagesCentralLockOffset`) are taken by `lockHeap`, or by
`tryLockHeap` which never waits (`runtime/pages.maxon`), under two rules:

- **No lock under them.** A thread may take one while it holds any other lock of the runtime's, a trim's and a release pass's
  among them, and takes none while it holds one, the other of the two among them: a lock may be held by a thread that needs a
  run of pages, so these are the last a thread takes. Every lock of the runtime's ends the program with a fatal error for a
  thread that holds one of the two (the exit claim alone, the fatal door's, is taken under any).
- **Never on a green thread's stack**, as Go takes `mheap.lock` on the system stack alone (`mheap.go`): `lockHeap` ends the program
  with a fatal error there (`requireOffGreenStack`). What takes one of them for code that may be on a green thread (`pageAlloc`, `chunkAlloc`, `pageFree`,
  `pageExtend`, `newChunk`, `takeCentral`, `giveCentral`, `trimCentral`, `pagesMonitored`, `HeapStats.scavenge()`) goes to its
  thread's own stack first, through `callOnWorkerStack` (`rt.onWorkerStack`, which calls where it stands on any other stack).
  The fast paths of `alloc` and `free`, which take neither, stay where they are.

The second rule holds for every lock that the growth of a green thread's stack may take. An entry check may find the stack too short
in any function, the one that gives a lock back among them, and the growth then takes the lock of the scheduler's lists of free stacks
(`schedStackLockOffset`), the page heap's, or, where a run of pages goes back, the release's (`pagesReleaseLockOffset`). Under a lock
that it needs, it would wait for its own thread, for good. A thread's own stack never grows. So each of these locks is taken by a
function that ends the program with a fatal error on a green thread's stack, and names the lock there: `lockHeap` and `tryLockHeap`,
`lockRelease` and `tryLockRelease`, and `lockStacks` (`runtime/stackpool.maxon`). Code that is on no green thread's stack goes on: a thread
with no green thread, the monitor, the scheduler's loop, a handler of a signal, and what `callOnWorkerStack` runs. A growth never takes the
central record's lock, which has the rule all the same, nor a trim's, so a trim's may be held on any stack.

A run meets such a wait only where a stack has too little room left at that one place, so two checks look for a taker that breaks the
rule instead. The refusal finds one that a run comes to, however much room there is. `runtimestacks.maxtest` finds the rest: it follows the calls
of `stackGrown` and `stackShrunk` for the locks they take, and refuses each line of the runtime and of its tests that takes one of these, or
the central record's, by `lock` or `tryLock`. A place of a lock that is handed on in a variable is seen by the refusal alone. The
schedules of `fuzz --scheduler` that move stacks (`MAXON_MOVE_STACKS`) do not see one: a stack that moves there has a mapping of its own, and takes
none of these locks.

Runtime entry points (`maxon-bin/ir/runtime_entries.tsv`) are `alloc` (`rt.alloc`), `allocUnzeroed`,
`allocUncounted`, `allocUncountedUnzeroed`, `free`, and `freeUncounted`.

## Small and large boxes

- **Small boxes (`<= largestSmallBytes`, 8192 bytes).** Divided into 52 size classes (`smallestBoxBytes = 16`,
  linear 8..256 by 8 bytes, then 4 classes per doubling up to 8192 bytes, `lastKey = 416`). Each class has a
  non-intrusive per-thread free stack (`firstStackBytes = 4096`, doubling on overflow via `growStack`), which
  holds at most two batches of the class (`batchBytes = 16384` of slots, 2 to 256 of them): a free into a full
  stack first moves the oldest batch to the page heap's central record (`spillBatch`, under
  `pagesCentralLockOffset`), as Go's `mcache` returns a span to its `mcentral`. When a class stack is empty
  (`classMiss`), the thread takes a batch from the central record (`takeCentral`, one hold of its lock), or carves from a per-heap bump chunk (`firstChunkBytes = 16384` doubling up to `chunkBytes = 1048576`, or a shorter
  free run that holds at least `fewestChunkSlots = 8` slots of the class) backed by `chunkAlloc`. A slot is at most a word longer
  than a page, so it lies in one page or two.
- **Large boxes (`> 8192` bytes).** Allocated as whole-page runs via `allocLarge` (`runtime/heap.maxon`),
  backed by `pageAlloc` (`runtime/pages.maxon`). The box starts `largeBoxPadBytes` (64) into its run, after the run's length and
  the box's header: a cache line, and past the 1 to 31 bytes after a page boundary at which an AMD Zen 3 copies a file's cached
  pages into a buffer at a quarter of its speed.
  Freed runs up to `largeKeptBytes` (512 KiB) are cached per thread in 32 slots (`heapLargeSlotsOffset`),
  and growable buffers can extend in place via `growInPlace` / `pageExtend`.

## A free slot has no owner

- **Any thread.** `free` and `freeUncounted` push the box onto the class's stack of the thread that runs them
  (`freeOwned`), with no lock and no atomic, whichever thread carved the slot; a full stack grows or spills a batch
  (`freeFull`). A large box's run goes to that thread's kept runs. A thread that has no heap yet makes one first
  (`freeFirst`).
- **From one thread to another.** Slots move only through the central record, a batch for each hold of its lock: the
  boxes of a service's messages, allocated by the senders and freed where the service runs, come back to the senders so.
- **A thread that stops.** Before a thread joins the scheduler's idle list (`stopThread`), it gives the central record
  every slot on its stacks if it has spilled since it last did (`flushSpilled`), so that what an idle thread freed is there
  for the others, as Go's `mcache.releaseAll` flushes a processor's spans. One that has not spilled keeps at most two
  batches of each class. `HeapStats.scavenge()` flushes the calling thread's stacks whether or not it has spilled.

## Trimming the central record

A page that only free slots on the central record lie in goes back to the page heap, where any class, large box or stack
can take it and a release pass can give it to the system. It is Go's `sweepLocked.sweep` (`mgcsweep.go`), which gives
a span with no live object to `mheap.freeSpan`; a page here holds slots of any class, so its covered bytes are counted, not
its objects.

- **The count.** Each page has a count of covered bytes, which changes only under the central lock (`coverBytes`). Each stack of the
  central record has a *mark*: the slots below it are in the counts of their pages, headers included, and those above it are not. With the
  monitor in charge, a spill or a flush puts its slots above the mark and counts none (`giveCentral`), and a refill takes the top ones, so the
  slots that threads pass to one another are never counted; only a refill that reaches below the mark takes slots out of the
  counts (`takeCentral`). Without the monitor the give moves the mark over its slots in the same hold, since a spill
  there decides by the counts whether to trim. A heap that leaves a chunk
  adds the end that no thread will carve (`newChunk`). A slot that is live, on a thread's stack, above a mark or uncarved is not counted, so
  a count of 8192 proves that the page holds none. `alloc` and `free` touch no count.
- **The trim** is a sequence of steps (`trimStep`) under its own lock (`pagesTrimLockOffset`), whose state is in the page heap's
  header, so that one thread can begin it and another go on with it. It has four phases (`pagesTrimPhaseOffset`):
  - *Count* (`countStep`): the marks move up over `trimSlots` (512) slots in one hold (`countSlots`), of each class as many as lay above its mark
    when the phase came to it. Classes with none are passed over, so a trim of a record that was given nothing new costs one hold here.
  - *Claim* (`claimStep`): the covered pages of up to `trimPages` (8192) pages of one arena, in one hold of the central lock.
  - *Drop* (`dropStep`): `trimSlots` slots of a class in one hold, those that touch a claimed page taken off the stack. The
    walk of a class ends at the mark its stack had as the walk began, and no higher than a refill has lowered it since (`boundWalk`): a slot
    that is not counted touches no claimed page. The last counted slot fills a dropped one's place and the top slot that one's, so the
    counted slots stay the lowest.
  - *Give* (`giveStep`): the claimed pages of up to `trimPages` pages of one arena go back to the page heap, without the central lock.

  While pages are claimed, `takeCentral` drops the counted slots of its one batch that touch one, so no slot of a claimed page leaves the
  record; where none of the batch is left, the caller carves. The trim holds its own lock and at most one of the two others at a time.
- **Letting a waiter in.** An unlock hands the lock to nobody, so a trim that locked again at once would keep a waiter out hold
  after hold. A thread that finds the central lock held counts its wait, and that it was served once it has the lock
  (`lockCentral`); after each hold the trim stays off the lock while the two counts differ, until one waiter has had it or 100 µs
  have passed (`unlockTrimmed`), as Go's `bgsweep` yields between batches of spans (`goschedIfBusy`).
- **When, with the monitor** (a program with the scheduler). The round with a release pass due begins a trim first (`trimRound`). Once
  its first phase has counted what the record holds, it goes on only
  where the covered pages are at least `1/roundTrimDivisor` (1/64) of the pages in use, since a trim looks at every free slot of
  the central record, and with the committed free pages more than a pass leaves. A round runs steps for `trimSliceNanos` (1 ms,
  Go's `minScavWorkTime`) and leaves the rest to the next, 20 µs later, so that the monitor's other work does not wait for the
  whole. The release pass waits for the trim's end, and the round that ends a trim then runs pieces of the pass for a slice of
  their own. A round that finds another thread trimming runs no step.
- **When, without it.** There is no clock, so nothing goes back in the background: the spill that finds `scavengeFreedPages` (1024)
  covered pages, and at least a tenth of those in use, trims (`spillBatch`), and the run freed last stays committed until the
  program frees more or scavenges.
- **On request.** `HeapStats.scavenge()` always trims: it finishes the trim under way, whose claims may hold none of the caller's
  pages, and runs a whole one (`trimCentral`). It then releases every free page ("Scavenging").

## From an address to its arena

A count is found from a slot's address, by a lookup (`arenaOf`) that costs the same however many arenas there are. It runs under the
central lock, once for the slots of a batch that follow one another in one arena (`coverSlots`). It is Go's `mheap.arenas`, with two levels as Go has on Windows, where a table is charged whole
as it is made: a root of 512 words (`arenaRootLeaves`) and leaves of 8192 (`arenaLeafRanges`), made with the second arena; a
program of one arena has no table. An entry stands for 64 MiB of address space, the shortest arena's length, and names the arena
that holds the range's *last* byte, since an arena starts at any page: at most one starts in a range, so an address below that
arena's start is in the arena of the range before.

## Scavenging

A release pass gives back the committed free pages that were free at the pass before as well, from the highest page down,
in aligned groups (`releasePages = 2`, 16 KiB, or the system's page where it is larger), until free committed pages drop to
`1/retainDivisor` (10% of in-use pages). `bitmapRecent` marks the pages freed since the last pass began; a pass that begins
moves them to `bitmapPassRecent` and leaves the groups with a page in either, so it gives back no page freed since the pass
before began, however long either took. A pass is due once none is under way and the monitor's clock is
`scavengePeriodNanos` (1 second) past the last one's start, or, without the monitor, once `scavengeFreedPages` (1024) pages are
freed (the pass that a long run's own free makes due finds that run just freed, and leaves it). A take that commits released
pages while the heap retains more than the goal gives back as many at once, recent or not (`releaseForGrowth`): as Go's
`scavenge(nbytes)`, it counts what it gave back itself and stops at what the take committed, but for the rest of its last
group, whatever other threads free or release meanwhile.

`HeapStats.scavenge()` releases every group of free pages, however lately it was freed, and leaves no tenth: Go's
`debug.FreeOSMemory` (`scavengeAll`). Its own pass is begun twice in one hold of the page heap's lock (`scavengeNow`): a pass
leaves what was freed since the one before it began, which for the second is nothing. The age of a page is in the two bitmaps
alone, so every thread that takes a piece of a pass reads the same rule from them, and no background pass's rule changes: one
under way when the call comes is finished first, down to its goal and leaving what it leaves, and the call's own pass then
gives that back. A release pass after the call leaves what was freed since it, as any does.

A take commits its released pages (`sysUsed`: `VirtualAlloc` on Windows, nothing elsewhere) with the page heap's lock let
go, after that release, as Go's `allocSpan` does, so no other thread waits for a commit, whose length grows with the run
(`takeRunAndUnlock`). The run is marked given out and counted under the lock, so no take, extension or release has its pages
meanwhile. A refused commit ends the process. The map of an arena as it grows (`sysMap`) and the commit of a new arena's
header stay under the lock, as in Go's `mheap.grow`.

Memory goes back a piece at a time, as Go's `scavengeOne` does it: at most `releasePiecePages` (512 pages, 4 MB) of
neighbouring groups are marked given out under the page heap's lock, the system is called with the lock let go, and the pages
are then marked free and released. A take meanwhile finds them in use and goes on to the next free run, and an extension into
them fails. A hold of the page heap's lock examines at most `releasePiecePages` pages of groups of one arena, as Go's
`scavengeOne` looks at one chunk, so a pass over pages all freed lately holds it no longer at a time than one that gives pages
back; a hold may find no piece.

The pieces of a release pass are taken one at a time under the release's lock (`pagesReleaseLockOffset`), which guards the
pass's place. It comes before the page heap's lock, and no thread that holds that one or the central record's takes it: whoever holds it takes no
other lock but the page heap's, and no thread that holds the page heap's takes it. A take's release for growth takes the page
heap's lock alone, as Go's `allocSpan` scavenges, so no take waits for another release's system call; several pieces may then
be away at once, and `pagesAwayOffset` sums their committed pages.

The pass under way is in the page heap's header: its number, whether the monitor's rounds run it (timed) or the thread that
began it (untimed), its goal and the arena and group it goes on from, so it examines no group twice.

A round of the monitor holds the page heap's lock for its pass again and again for `trimSliceNanos` (1 ms), at least once,
giving back at most one piece for each hold, and leaves the rest to the next round, which is due at once, so that the monitor's
other work waits for a slice and not for the whole release. Go's `sysmon` only wakes the background scavenger (`bgscavenge`), a
goroutine of its own; this monitor runs the pieces itself, as it runs a trim's steps. It only tries the release lock: where
another release holds it, the pass stays under way for the next round.
Every other release runs to its end. `HeapStats.scavenge()` waits for the lock a piece at a time, finishes a pass under way down
to that pass's goal, then runs its own down to none, and answers the bytes of the pieces it gave back itself; a piece that a
take's release for growth has away meanwhile is that take's, and a piece that another thread takes of a pass is counted by
that thread. A take's release for growth, and the pass that a free's count makes due, run once the page heap's lock is let go.

What one call leaves committed: the free slots and kept large runs that other threads hold (each gives them up as it stops for
want of work); a release group that holds a page in use; the rest of the chunk the calling thread carves from and the stacks that
processors cache; and what other threads free while its pass runs, above where the pass has looked or lately freed to it.

While a thread runs `HeapStats.scavenge()`, none of the pages it takes or frees decides a release: the flush of
its stacks may commit released pages, and giving back its kept runs and the pages its trim empties may reach the count of
freed pages, and none of them runs a release there. The pass that ends the call releases alone, so the answer counts all the call
gives back (`contextScavengingOffset`; Go's `scavengeAll` marks its M for the duration). Other threads that grow the heap
meanwhile release for growth as ever.

OS page release returns zeroed pages on all three hosts: Windows `VirtualFree(MEM_DECOMMIT)`
(`runtime/pages.maxon`), Linux `MADV_DONTNEED` (`runtime/linux.maxon`), and macOS `mmap` over the run
(`runtime/macos.maxon`).

## Zeroing contract and fills

- `alloc` and `allocUncounted` always return zeroed memory. Fresh bump-chunk slots (`newChunk` -> `pageAlloc`)
  start zeroed without extra writes; recycled small slots are zeroed by `zeroSlot` (two unconditional word
  stores for `smallestBoxBytes = 16`, then a word loop); kept large runs are zeroed by `zeroRange`.
- `allocUnzeroed` and `grownBox` return unzeroed memory for callers that initialize every byte before reading
  (array buffers and strings), and so does `allocUncountedUnzeroed` for the compiled code (the record of a sent message and the
  argument words of a coroutine).
- `runtime/pages.maxon` does not zero on free; it tracks `bitmapDirty` and `bitmapReleased` per page and
  zeroes only the dirty slice `[zeroFrom, zeroTo)` on `pageAlloc`.
- Bulk byte and word fills in the runtime live in `fillBytes` and `fillWords` (`runtime/arrays.maxon`),
  written in Maxon over 16-byte `__Raw.vectorStore` loops.

## The heap profile's hooks

Every counted door calls a hook of the heap profile (`runtime/heapprofile.maxon`): `alloc` and `allocUnzeroed`
at each return (`heapProfileAlloc`), `free` after the poison and before the box goes on any list
(`heapProfileFree`), and `grownBox` as a free and an allocation of the box it grows in place, or an allocation
of the box it moves to. The hooks are empty; a build given `--heap-profile` lowers each call of one to its
profiled form (`ir.heapProfileSwaps`), so no other build carries a branch of the profile.

- **Sampling.** Each heap counts its thread's bytes down to the next sample (`heapProfileCountdownOffset`,
  Go's `nextSample`), drawn from an exponential of mean `MAXON_HEAP_PROFILE_RATE` (Go's `fastexprand`, over
  the heap's own random state, `heapProfileRandomOffset`, Go's `cheaprand`); the countdown's test is copied
  into the door, and only a box past it calls `heapProfileSample`. A heap joins the process's profile, which
  the main thread's heap holds (`heapProfileOffset`), at its thread's first sample.
- **Buckets.** A sampled box's stack is walked along its frame records (`runningFrames`, the walk the dump
  takes too) into the heap's room (`heapProfileStackOffset`, Go's `m.profStack`), at most 128 frames, bounded
  by the stack that holds the sampler's own record: the running green thread's, or else the thread's own, from
  its guard up to its root (`contextStackRootOffset`), below which lies every record it keeps: the last names
  the return into the runtime's start of the thread, and none the system's code that started that. It is
  charged to its bucket under the profile's one lock (Go's `mProf_Malloc`). Buckets are carved from 64 KiB
  blocks of `keep`'s memory and found by a fixed table of chains; the box is marked with `heapSampledBit`
  and put in an open-addressed table keyed by its address, so that its free, on any thread, finds its bucket
  (Go's `mProf_Free` and its `setprofilebucket` special). None of this memory is the program's heap.
- **Peak.** The profile keeps the sampled bytes in use and their highest value. A new peak records the
  profile's clock, and a bucket's first change after it saves its figures in use as its figures at the peak,
  so the peak costs O(1) a change.
- **The file.** The exit door writes the `.mxheap` file (`heapProfileWriteFile`) from a room kept at the start,
  with no allocation and no lock, since it runs on a fault's signal stack.

## Counters and leak checking

`HeapStats` reads per-heap plain counters (`heapAllocsOffset`, `heapFreesOffset`, `heapAllocBytesOffset`).
Under `--count-allocations`, `liveBoxes()` (`runtime/heap.maxon`) runs after `quiesceForCount` parks all
worker threads and stops the monitor between two of its rounds (`stopMonitor`), and sums `heapOutOffset` minus stacked slots (`heapStackedSlots`) across all thread heaps. A heap's `heapOutOffset` counts the
slots it carves and takes from the central record, less those it gives to it, so the slots on the central record are in no
heap's figure, and one heap's figure is below 0 where its thread freed what others allocated. When the sum is not 0,
`checkLeaks` writes those figures per heap after the count's line.
