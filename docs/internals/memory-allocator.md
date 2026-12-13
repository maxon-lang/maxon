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
   `spinLock` (`pagesLockOffset`). Supports whole-page allocation (`pageAlloc`), freeing (`pageFree`), and
   in-place extension (`pageExtend`).
2. **Per-thread heap (`runtime/heap.maxon`).** Each OS thread owns a 512-byte-aligned heap record
   (`heapAlignBytes = 512`, `heapRecordBytes = 2592`) reachable from `contextHeapOffset`. Every allocated
   box begins with an 8-byte header (`boxHeaderBytes = 8`) packing `heapRecordAddress | classKey`
   (`heapLargeKey = 504` for large runs).

Runtime entry points (`maxon-bin/ir/runtime_entries.tsv`) are `alloc` (`rt.alloc`), `allocUnzeroed`,
`allocUncounted`, `free`, and `freeUncounted`.

## Small and large boxes

- **Small boxes (`<= largestSmallBytes`, 8192 bytes).** Divided into 52 size classes (`smallestBoxBytes = 16`,
  linear 8..256 by 8 bytes, then 4 classes per doubling up to 8192 bytes, `lastKey = 416`). Each class has a
  non-intrusive per-thread free stack (`firstStackBytes = 4096`, doubling on overflow via `growStack`).
  When a class stack is empty (`classMiss`), the thread drains its remote free list (`takeRemote`), or carves
  from a per-heap bump chunk (`firstChunkBytes = 16384` doubling up to `chunkBytes = 1048576`) backed by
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

## Counters and leak checking

`HeapStats` reads per-heap plain counters (`heapAllocsOffset`, `heapFreesOffset`, `heapAllocBytesOffset`).
Under `--count-allocations`, `liveBoxes()` (`runtime/heap.maxon`) runs after `quiesceForCount` parks all
worker threads and sums `heapOutOffset` minus stacked, remote, and batched slots across all thread heaps.
