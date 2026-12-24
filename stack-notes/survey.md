# Survey: green-thread stacks (main at e57b5f7d)

Paths are relative to the checkout. Tags: [code] read in source; [doc] a comment/doc/commit says so; [derived] my arithmetic; [kernel] Linux/OS knowledge not in the repo, not verified here.

## 0. Premise correction
**No native target has a stack check at function entry.** There is no limit word, no growth and no split stack. Overflow is caught only by hardware: the guard page (Linux, macOS) or the end of the reserve (Windows).
- x64 prologue maxon-bin/backend/encode_x64.maxon:256-283; arm64 encode_arm64.maxon:421-455. Neither compares anything.
- runtime/README.md:360-361 "maxon's guard-word checks in prologues are not ported"; wiki Design-stop-at-a-runtime-return.md:55 "Maxon's stacks have no prologue check".
- Only wasm32 checks (shadow stack 2 MiB, wasm_link.maxon:13; wasm_emit.maxon:338-362, wasm_routines.maxon:289-305). Wasm has no green threads (issue #824).
- `limit` in a stack record (pooledStackLimitOffset, abi.tsv:1036) is the lowest committed address (the TEB StackLimit on Windows), not a check word. On Linux/macOS it equals low.
- Stale texts still describing a prologue guard word (old compiler): specs/wide-spill-frames.md:55-75.

## 1. Stacks per target
Common [code]: stackReserveBytes = 268,435,456 (256 MiB; abi.tsv:1245). Stacks never move and never "grow" by the runtime; a fixed reserve (green.maxon:9-10; README:354-356). Record (48 B, pooledStackBytes 6 words) at the top of the stack's own reserve (green.maxon stackRecord ~1688). Kept bytes stackKeptBytes = 65,536 (green.maxon:~66). Pools: 16 free stacks per processor (freeStacksKept), 64 on the scheduler (schedStacksKept), records 64 per processor and never freed. Stack taken at first run (giveStack, green.maxon:955), given back at finish (putFreeStack ~1045), released beyond the pool bound (unmapStack ~1090).

| | reserve | first commit | guard | trim | release |
|---|---|---|---|---|---|
| x64-windows | VirtualAlloc MEM_RESERVE (green.maxon:1634) | 4,096 at top (:1580) | host-sized PAGE_GUARD pages under committed part (stackGuardBytesOfHost :1617) | none; a stack that committed >64 KiB is freed on put (stackGrew ~1657) | VirtualFree MEM_RELEASE |
| x64-linux, arm64-linux | mmap RW, PRIVATE\|ANON\|NORESERVE (0x22\|0x4000) (linux_green.maxon:44) | none | mprotect NONE, lowest 4,096 (linuxPageBytes) (posix.maxon:658-663) | idle processor: pages between guard and top-64K, madvise DONTNEED (posix.maxon:670; linux.maxon:289) | munmap whole reserve |
| arm64-macos | mmap RW, MAP_ANON\|PRIVATE\|NORESERVE (macos_green.maxon:48) | none | mprotect NONE, 16,384 | same, by MAP_FIXED remap (macos.maxon:539) | munmap |

Windows growth: the kernel grows through the guard by the TEB bounds, which rt.stackSwitch moves (backend/green.maxon:118-134). **On Windows the guard page is the growth mechanism, not only protection.** Guard size = round_up(context-with-XSTATE + 208 (dispatchOverheadBytes) + 4096 (untouchedFrameBytes), 4096): 2 pages on AVX2, 4 on AMX [doc: commit 383080e69].
stackGrew is false on Linux/macOS (linux_green.maxon:36).

### Cost of one PARKED green thread
Record: greenBytes = 101 words = 808 B (abi.tsv:996), carved from page-heap blocks (sched.maxon:2721-2748); no mapping of its own.
- Measured, x64-windows [doc, commit 383080e69, AVX2 host]: commit charge 18.6 KB per parked thread (14.5 KB with one guard page); 100,000 threads 1.73 GB.
- Doc, bench/concurrency/README.md:96-97: "a Maxon service or coroutine costs about 9 KB of stack, so a million of either asks for 9 GB" (reference host is an i7-8700; which metric is not said).
- Windows [derived]: address space 256 MiB; committed 4 KB (more if frames at park are deeper, never decommitted while parked) + guard 8-16 KB (guard pages are charged); resident >= 1 page + page tables; no mapping limit.
- Linux [derived]: address space 256 MiB; commit charge 0 under NORESERVE (under vm.overcommit_memory=2 the kernel ignores NORESERVE and charges 256 MiB each [kernel]); resident >= 4 KB (record page; more by frame depth at park, not measured); mappings **2 VMAs** (PROT_NONE guard + RW). Page tables [kernel]: stacks 256 MiB apart each need their own 4 KB PTE page, plus about 1 KB share of a PMD page. So about 9-10 KB resident per thread.
- macOS [derived]: 256 MiB; >= 16 KB resident; 2 map entries. Kernel page-table cost and map limits not established.
- 32,000 threads x 2 VMAs ~ vm.max_map_count 65,530; panic text at posix.maxon:661 "cannot guard a green thread's stack" (an mmap failure at :660 would instead be out of memory).
- **Address-space ceiling, independent of the guard** [derived, kernel]: 128 TiB / 256 MiB = 524,288 stacks (x64-linux, Windows); arm64-linux 48-bit VA 1,048,576; 39-bit VA 2,048. A million green threads does not fit x64 with this reserve.
- **Not established (needs measurement)**: transparent huge pages. No MADV_NOHUGEPAGE is used. Recent kernels 2 MiB-align large anonymous maps [kernel]; with THP=always the top page of a stack may be backed by a 2 MiB page. Denser packing makes this matter more.

## 2. What protects against overflow (instead of a check)
- Probes: x64 touches each page only when the frame (slots+saved) > 4096 (encode_x64.maxon:263-270); arm64 when size > 4096 (encode_arm64.maxon:436-445; arm64ProbeBytes :11). Frames <= 4096 and leaves are not probed. Routines written by hand (routine_asm.maxon x64EnterFrame) use a plain sub; their sizes were not audited.
- So the guard must be at least about one page: the gap between consecutive touches. This bound is argued in comments (green.maxon untouchedFrameBytes; wide-spill-frames spec), not proved. No check adds up unchecked frames against the guard.
- Link-time stack-depth analysis exists (the nearest thing to Go's nosplit check): StackDepths, linker.maxon:1011-1070 (per-section stackBytes + deepest callee; refuses recursion; **imports count as 0**, :1013). Two uses only:
  - requireAsyncPreemptRoom (linker.maxon:1080-1115): rt.asyncPreempt + rt.asyncPreempted chain <= asyncPreemptStackBytes = 2,048 (abi.tsv:314); link fails otherwise.
  - __Raw.calleeStackDepth for wiping crypto residue (copyAndPatch ~1215; COMPILER.md:8139-8140).
  - Tests: maxon-bin/backend/stackdepth.maxtest, tests/runtime/a-stack-depth-counts-no-chain-that-never-comes-back, a-wipe-reaches-the-deepest-chain-...
- Run time: stopHasRoom (green.maxon:1327): no preemption or return-stop with sp < guard top + 2,048.

## 3. What runs on a green thread's stack unchecked
Since nothing is checked, everything does. Depth bounds:

| what | depth |
|---|---|
| program code, runtime functions, drop/copy routines, panic/fatal path, trace writer, sanitizer/heap-profile/coverage/debuggee hooks | unbounded or not known; rely on the guard. heapprofile.maxon:153 notes exit door may run with little stack |
| rt.asyncPreempt and what it calls | <= 2,048, link-checked |
| rt.returnPreempt | same room (linker comment :1077) |
| rt.stackWipe | writes down to stackFloor at most (green.maxon:1354) |
| macOS libSystem: getaddrinfo (macos_socket.maxon:171), SecTrustEvaluateWithError (macos_trust.maxon:109), posix_spawn, file calls | **not known**; no switch to another stack found (enterBlocking only marks) |
| Windows kernel32/ws2_32/crypt32 etc. | **not known**; same, call on current stack |
| Linux | raw syscalls; no libc, no vDSO (linux.maxon:416-418): nothing foreign |
| user FFI | none found in maxon-bin/syntax/Maxon.g4 (grep for extern/foreign/dll only) |
| Linux/macOS signal handlers | on per-thread sigaltstack: fault flags abi.tsv:1419,1905 and preempt/interrupt :1420,1907 have SA_ONSTACK. Signal frames do not land on the green stack. Handlers installed by foreign libraries: not known |
| Windows exception dispatch | on the faulting stack, below sp. Needs context+XSTATE (3,247 B AVX-512; 11,567 B AMX) + 208 [doc 383080e69]; covered by the guard pages. SetThreadStackGuarantee 32,768 (entry.maxon:736-745; abi.tsv:330) is per thread and keeps room for the overflow handler. First-chance exceptions inside DLLs dispatch there too |
| interpreter | runs in the compiler process, not on program green threads; models 256 B/frame, maxCallDepth = 256 MiB/256 (interp/vm.maxon:14-18) |
| external debugger writes | only into committed, non-guard pages (wiki Design-debugger-hosts.md:93) |

Signal stack: 32 KiB (faultStackGuarantee) + its own guard page, per thread (entry_linux.maxon:184-205; entry_arm64.maxon:308-345; released posix.maxon:678).

## 4. Where the guard is relied on
Handlers:
- Linux/macOS: fault is "stack overflow" iff address within stackFaultReach (0x10000) of sp AND sp within it of the guard of the thread's own stack or running green stack (target/faults.maxon:214-268; entry_linux.maxon:238-300; arm64 entry_arm64.maxon ~392). Green guard address is read from the switch record (switchStackLowOffset), not from the stack. Naming needs only an address; the fault itself needs something unmapped/PROT_NONE there.
- Windows: by STATUS_STACK_OVERFLOW (exits.maxon:115; DIFFERENCES.md:45-46).
- Debugger repeats the rule: debugger/threads.maxon:89-122; machine model: maxon-bin/model/handlers.maxon:306-329, intrinsics.maxon:232-315 (models guarded maps); model/stops.maxon:258 assumes low + 4096 + 2048.
- switchedStackFloor/pastGuard = low + stackGuardBytes (green.maxon:1340-1377), used by stop, wipe, trim, dump.

Tests and verbatim expectations:
- maxon-bin/backend/codegen.maxtest:30-53: stderr starts "panic: stack overflow at rip=0x" + diag_base, exit panic code.
- maxon-bin/driver/panictrace.maxtest:244 'a stack overflow lists its calls' (main and green).
- maxon-bin/interp/interp.maxtest:2198.
- tests/run/a-recursion-with-no-end-on-a-green-thread-is-a-stack-overflow: exit 2, stderr "panic: stack overflow".
- tests/run/a-stack-overflow-without-the-scheduler-is-a-fault-that-exits-with-2: "panic: stack overflow at rip=0x", "main thread: 0x".
- specs/safety.md:969, 993 (unbounded-recursion[-on-a-green-thread]-panics-with-stack-overflow): stderr "panic: stack overflow"; :18 "exits 2 on every native lane".
- specs/stack-guard-pages.md:29, 2758 (a-guarded-recursion-on-a-green-threads-stack-...; "The recursion commits the whole reserve before it stops"; runs: alone).
- specs/wide-spill-frames.md (8372, 8925); specs/fault-log-flush.md:18; specs/stack-trace-frames.md:184.
- tests/runtime/a-stack-overflow-is-found-though-the-pooled-stack-s-record-is-unmapped: exit 2, "panic: stack overflow".
- a-fault-beside-the-stack-pointer-of-a-stack-far-from-its-guard-is-no-stack-overflow: exit 2, "panic: nil pointer or invalid memory access".
- a-green-thread-just-above-its-guard-is-not-stopped-there (//> every worker spun beside its guard).
- a-thread-s-signal-stack-has-a-guard-page-below-it.
- a-new-green-stack-has-guard-pages-that-hold-the-host-s-fault-frame-below-an-untouched-frame (Windows; counts guard pages exactly).
- a-fault-whose-frame-reaches-past-a-new-green-stack-s-first-guard-page-goes-through-the-fatal-door (Windows; "panic: nil pointer or invalid memory access at rip=0x", exit 2).
- a-pooled-stack-that-grew-gives-its-pages-back (8 MB deep).

Docs that promise it: specs/stack-guard-pages.md:12-23 ("A green thread's stack is a fixed reserve with a guard page below it, and a recursion on it stops at the guard"); runtime/README.md:354-356; green.maxon:9-10; docs/DIFFERENCES.md:41-55 (the fault rule; signal-stack guard); wiki Design-Runtime-Audit.md:637 lists "Fixed stacks with a guard page" among rows recorded as justified differences from Go (:46 "Stack map plus guard: J (fixed stacks)").

## Recorded rulings
- **#148 (closed; maintainer ruling 1 and 2) and #147's 2026-11-16 ruling are about the OLD compiler**: 8 KiB Go-sized seed, stackSystem, mrt_fault_thunk, pool chunks, tests/emittedRuntime. commit 385da0e54 (2026-12-04) replaced that compiler outright; none of those mechanisms or the "exception dispatched below green thread stack bottom" fatal exists in the tree (grep). Read literally, #148 says "Any change to the seed size, or sizing from the host's processor state ... is the maintainer's decision"; the current runtime has 256 MiB reserves and sizes the Windows guard from the host's processor state (383080e69, whose message says the old reserve "was never carried into the rewrite's runtime"). Whether #148 still binds is a maintainer question; I found no explicit retraction. Its intent ("a fault dispatched below a stack's bottom is never a bare 0xC0000005") is what 383080e69 serves today.
- The current recorded design: runtime/README.md:354-356 (stacks never move; reserve + guard) and the audit's J row above. I found no ruling that says the Linux guard must be kept.
- Related issues: #676 (pooled pages; folded into #678), #716, #703. Guard commits: 383080e69, 7a6735497; the original guard code came in the snapshot 385da0e54, its history is in maxon-rewrite-bootstrap (not read).

## 5. Coroutines, services, other mappings
- Coroutines (async) are green threads of a strand (strand.maxon:1-12, :91): same pooled stacks, one each once run; a waiting coroutine holds its stack.
- Services: a behaviour gets a green thread and stack only when it starts (green.maxon greenOf ~713; README:457-460); queued messages and idle services hold none; a behaviour parked in an await holds one. A green thread runs up to 64 behaviours per turn. Reply cells are records with no stack (newCell).
- Per green thread: 1 record (no mapping) + 1 stack (2 VMAs on Linux). No per-green-thread signal stack or timer mapping.
- Per OS thread: worker stack (256 MiB + guard, 2 VMAs; linux.maxon:1081-1095; pthread on macOS) and signal stack (32 KiB + guard, 2 VMAs).

## 6. Would unguarded stacks merge on Linux?
[code] The stack mmap is prot RW, flags 0x4022 (PRIVATE|ANON|NORESERVE), no MAP_GROWSDOWN, no MAP_STACK, no file, no hint. No prctl(PR_SET_VMA) naming anywhere (only PR_SET_CHILD_SUBREAPER etc.). Trim is madvise DONTNEED, which changes no VMA flags.
[kernel] So adjacent stacks without mprotect would be eligible to merge into one VMA (equal flags; anon_vma of a fresh mapping does not block). Not tested.
With today's guard they cannot merge: RW of one stack borders PROT_NONE of the next.
Things that would split or cost VMAs in a merged design:
- unusedPages' fallback when madvise is refused (seccomp, locked range) remaps MAP_FIXED **without** NORESERVE (linux.maxon:282; fallback near :289): different flag, splits.
- releaseStack munmaps one stack; from the middle of a merged VMA that adds one VMA and can fail ENOMEM at the limit, which panics "a green thread's stack cannot be given back to the system" (posix.maxon:684-687).
- Page-heap maps have no NORESERVE (and reserves are PROT_NONE), so would not merge with stacks.
- Placement adjacency is the kernel's choice; not guaranteed.
- macOS merging behaviour: not established.
- Merged without guards, the neighbour below a stack is another stack's top: its record and live frames. The fault classification in section 4 would see no fault until 256 MiB further.

## 7. Tests with many green threads / overflow
Overflow tests: see section 4. Deep but not overflowing: tests/runtime/a-green-thread-that-recurses-half-a-million-calls-deep-runs-on-the-model (~16 MB), a-pooled-stack-that-grew (2,048 frames x 4 KiB), green-deep-preempt; maxon-bin/fuzz/stacksections.maxon (climbs up to a quarter of 256 MB).
Many threads:
- bench/concurrency/spawn-many.maxon and coroutine-churn.maxon default 100,000 (harness passes 200,000; README:105-108); bench, not a gate test. spawn-many holds stacks only while behaviours run/wait, so it need not park that many at once.
- tests/servers/cli/execute-benchmark-concurrency-spawn-many-matches-answer.maxtest: 1,000.
- tests/run/a-kept-handle-...: 500 later services; tests/run/a-timer-cancelled-or-reset-...: 8,000 timers (not threads).
- **No test found that holds more than about 1,000 green threads parked at once**, and none near 32,000 (grep by loop bounds and constant names; computed sizes could be missed). Commit 383080e69's 10,000 / 100,000 parked figures are a Windows measurement, not a test.

## Not established by reading
Resident stack depth of a parked thread; THP effect; VMA merging on a live kernel; macOS map limits/merging; foreign-call stack depths (libSystem, Windows DLLs); a proof that unprobed frames can never step past one page; hand-written routine frame sizes; whether #148's ruling is considered superseded; which targets CI runs each spec on.
