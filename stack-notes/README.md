# Green-thread stacks: what was measured before stacks that grow

This branch is not for main. It keeps the probes and the figures taken on 2026-12-24 for the work on stacks that grow, as
Go's do. A design of fixed slots carved from shared mappings was considered and not built.

- `survey.md`: how each target reserves, guards, pools and gives back a stack, what runs on it without a check, what pins
  the guard. Read from the sources, not run.
- `profile.md`: what a coroutine costs on x64-linux, beside Go, and what was proved by taking parts out.
- `probes/`: `guardprobe.c` (Linux: guards by mprotect and by `MADV_GUARD_INSTALL`), `vaprobe/` (Windows: the calls of
  `newStack` alone), `split.maxon` and `gosplit/` (one coroutine's start, park, resume and end).

## The findings that bind a new design

1. **Native functions do not check their stack at entry.** The guard page, with probes in frames over 4,096 bytes, is all
   that catches an overflow. On Windows it is also how a stack grows, and the kernel dispatches a fault on the faulting stack.
2. **A stack reserves 256 MiB**, so x64 holds at most 524,288; mmap failed here at about 524,273.
3. **x64-linux is linear**, 13.3 us a coroutine at 20,000 with one processor (Go 2.1). About 95% is mmap, mprotect, madvise
   and munmap for each stack. Slots from shared mappings, without guards, took 3.4 us at 80,000 (Go 1.9).
4. **Linux stops at about 32,000 stacks**, since a guard made by mprotect splits its mapping and `vm.max_map_count` is 65,530.
   `MADV_GUARD_INSTALL` (in the kernel's headers of v6.13, not of v6.12) splits none: 300,000 guarded stacks in 26 mappings on
   kernel 6.18, 1.24 us each. An overflow still faulted, also after the pages were given back.
5. **x64-windows grows faster than the count** because each `VirtualAlloc` searches for a free 256 MiB range. Measured on an
   i7-8700, ns for each stack with 10, 40 and 80 thousand alive: 19,404 / 123,183 / 450,333. With a 1 MiB reserve: 1,892 / 786 /
   630. Commit, guard and first touch stayed under 10 us, release under 27 us.
6. **A parked coroutine on x64-linux** costs 4.8 KB resident, 5.0 KB of page tables and two mappings; Go's 2.6 KB. The page
   tables come from stacks that lie further apart than 2 MiB.

Not measured: macOS, arm64, and how deep foreign calls go on a green thread's stack.
