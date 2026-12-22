---
title: Memory Allocator
description: The runtime heap — per-thread heaps, the page heap, remote frees, scavenging and the zeroing contract.
sidebar:
  order: 4
---

The runtime heap is written in Maxon in `runtime/heap.maxon` and `runtime/pages.maxon`, with layout constants
generated into `runtime/layout_gen.maxon` from `maxon-bin/backend/abi.tsv`. Every build runs the same
allocator code.

## Layers

1. **Page heap (`runtime/pages.maxon`).** Manages OS virtual memory in 8 KiB pages (`pageBytes = 8192`,
   `pageShift = 13`), reserving 64 MiB arenas (`arenaPages = 8192`) from the OS. Protected by a single
   `lock` (`pagesLockOffset`). Supports whole-page allocation (`pageAlloc`), freeing (`pageFree`), and
   in-place extension (`pageExtend`).
2. **Per-thread heap (`runtime/heap.maxon`).** Each OS thread owns a 1024-byte-aligned heap record
   (`heapAlignBytes = 1024`, `heapRecordBytes = 2592`) reachable from `contextHeapOffset`. Every allocated
   box begins with an 8-byte header (`boxHeaderBytes = 8`) packing `heapRecordAddress | sampledBit | classKey`:
   the key in the low 9 bits (`heapKeyMask = 0x1F8`, `heapLargeKey = 504` for large runs), whose lowest bit, which
   no key has, marks an array that is the runtime's own (`heapScaffoldBit = 1`, the log's scratch bytes), the heap
   profile's mark above it (`heapSampledBit = 0x200`), and the record's address above both (`heapRecordMask`), which
   is why the record is aligned to 1024 bytes.

Runtime entry points (`maxon-bin/ir/runtime_entries.tsv`) are `alloc` (`rt.alloc`), `allocUnzeroed`,
`allocUncounted`, `free`, and `freeUncounted`.

## Small and large boxes

- **Small boxes (`<= largestSmallBytes`, 8192 bytes).** Divided into 52 size classes (`smallestBoxBytes = 16`,
  linear 8..256 by 8 bytes, then 4 classes per doubling up to 8192 bytes, `lastKey = 416`). Each class has a
  non-intrusive per-thread free stack (`firstStackBytes = 4096`, doubling on overflow via `growStack`), which
  holds at most two batches of the class (`batchBytes = 16384` of slots, 2 to 256 of them): a free into a full
  stack first moves the oldest batch to the page heap's central record (`spillBatch`, under
  `pagesCentralLockOffset`), as Go's `mcache` returns a span to its `mcentral`. When a class stack is empty
  (`classMiss`), the thread drains its remote free list (`takeRemote`), then takes a batch from the central record
  (`takeCentral`, which writes its own heap into each slot's header), or carves from a per-heap bump chunk (`firstChunkBytes = 16384` doubling up to `chunkBytes = 1048576`) backed by
  `pageAlloc`.
- **Large boxes (`> 8192` bytes).** Allocated as whole-page runs via `allocLarge` (`runtime/heap.maxon`),
  backed by `pageAlloc` (`runtime/pages.maxon`).
  Freed runs up to `largeKeptBytes` (512 KiB) are cached per thread in 32 slots (`heapLargeSlotsOffset`),
  and growable buffers can extend in place via `growInPlace` / `pageExtend`.

## Owning-thread and remote frees

- **Owning thread.** `free` and `freeUncounted` compare the box header's masked heap address against the
  current thread's heap. Matching frees run `freeOwned` with no lock and no atomic, pushing onto the class's
  free stack (growing the stack via `freeFull` when full).
- **Remote thread.** Small boxes freed on another thread go to `freeOther`, which batches up to
  `remoteBatchBoxes` (64) boxes for one owner and flushes the batch onto the owner's `heapRemoteOffset` list
  with a single compare-and-swap (`flushBatch`). The owner drains the whole list with one `atomicExchange`
  in `takeRemote`. Remote large frees are placed in the freeing thread's kept large-run cache.

## Scavenging

`runtime/pages.maxon` tracks `bitmapRecent` across scavenging passes and releases committed free pages that
stayed free for two passes, scanning from highest page down in aligned pairs (`releasePages = 2`, 16 KiB)
until free committed pages drop to `1/retainDivisor` (10% of in-use pages). Scavenging is paced by the
scheduler monitor every `scavengePeriodNanos` (1 second), or every `scavengeFreedPages` (1024) freed pages
when no monitor runs, plus `releaseForGrowth` on commit.

OS page release returns zeroed pages on all three hosts: Windows `VirtualFree(MEM_DECOMMIT)`
(`runtime/pages.maxon`), Linux `MADV_DONTNEED` (`runtime/linux.maxon`), and macOS `mmap` over the run
(`runtime/macos.maxon`).

## Zeroing contract and fills

- `alloc` and `allocUncounted` always return zeroed memory. Fresh bump-chunk slots (`newChunk` -> `pageAlloc`)
  start zeroed without extra writes; recycled small slots are zeroed by `zeroSlot` (two unconditional word
  stores for `smallestBoxBytes = 16`, then a word loop); kept large runs are zeroed by `zeroRange`.
- `allocUnzeroed` and `grownBox` return unzeroed memory for callers that initialize every byte before reading
  (array buffers and strings).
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
  with no allocation and no lock, since it runs on a fault's signal stack and where a stopped green thread has
  `asyncPreemptStackBytes` of stack left.

## Counters and leak checking

`HeapStats` reads per-heap plain counters (`heapAllocsOffset`, `heapFreesOffset`, `heapAllocBytesOffset`).
Under `--count-allocations`, `liveBoxes()` (`runtime/heap.maxon`) runs after `quiesceForCount` parks all
worker threads and sums `heapOutOffset` minus stacked, remote, and batched slots across all thread heaps. When the sum is not 0,
`checkLeaks` writes each of those figures per heap from the same functions (`heapStackedSlots`, `heapRemoteSlots`) after the
count's line.
