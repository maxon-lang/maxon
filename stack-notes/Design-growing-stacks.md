# A green thread's stack starts small and grows, and what may be borrowed from it never moves

STATUS: APPROVED 2026-12-24
REV: 1
BASE: 3af0ccff, tree clean, 2026-12-24

Issue: [#993](https://github.com/maxon-lang/maxon/issues/993). Paths are from the repository's root. Go's paths are under `src/runtime` of Go 1.27.5 unless they start with `cmd/`.
Marks: **[S]** taken from a survey of the sources and not read a second time. **[A]** assumed, not read. **[derived]** follows from the cited lines. **[not established]** unknown. A figure marked **not yet measured** follows as an amendment. Only the entry check and the take and give of areas were built, as probes that are not kept.

**In one paragraph.** A green thread gets two parts. Its **stack** is contiguous, starts small, is replaced by a copy of twice the size and is halved again, as Go's is. Its **area stack** is a chain of blocks that hold every frame object whose address can outlive the instruction that uses it. **Areas are linked and never moved.** This bends the words of the issue, which expects every address into the stack to be found and changed. A program behaves the same; the way there is not Go's. That is accepted (M1).

## 1. The problem

Each green thread's stack is a fixed reserve of 256 MiB with a guard page, and never moves (`runtime/green.maxon:9`, `runtime/README.md:356`, `maxon-bin/backend/abi.tsv:1245`). Figures are from the issue, at 375d7d9c.

| program | expected | actual |
|---|---|---|
| `coroutine-churn` on x64 Windows with 10, 20, 40, 80 thousand coroutines | time linear in the count, near Go's (97 ms at 80 thousand) | 498, 1104, 3201, 11307 ms |
| more than about 32,000 parked green threads on x64 Linux | they park | `cannot guard a green thread's stack` |
| one parked green thread on x64 Linux | near Go's 2.6 KB | about 9.8 KB with page tables |

## 2a. Source facts

### Q1. What Go does

- **Check at entry.** A function compares sp with a guard word of its goroutine: 2, 3 or 5 instructions on amd64 and 3, 4 or 5 on arm64, by frame size (`cmd/internal/obj/x86/obj6.go:975-1070`, `cmd/internal/obj/arm64/obj7.go:150-240`). Small leaves and `nosplit` functions have no check, and the linker proves their depth fits in 800 bytes (`cmd/link/internal/ld/stackcheck.go`).
- **Growth.** `newstack` runs on the thread's system stack, doubles until the frame fits, copies the used bytes and resumes at the check (`stack.go:1055`, `stack.go:929`).
- **What is changed in the copy.** Words that precise per-call maps call pointers, stack objects, saved frame pointers, the closure context, defers, panics and channel wait records (`stack.go:610-860`).
- **Pointers from one stack into another** cannot exist through language values: escape analysis forbids a stack address in the heap (`cmd/compile/internal/escape/escape.go:25-33`). The exception is a blocked channel operation, handled under the channel locks (`stack.go:864-925`).
- **Shrinking** halves a stack that uses under a quarter, once per collection (`stack.go:1286`, `mgcmark.go:944-950`). It is refused in a system call, at an asynchronous stop and while parking on a channel (`stack.go:1245`).
- **Asynchronous stop.** A stack is never moved at one, since the saved registers have no map (`preempt.go:317`, `stack.go:1252`).
- **System stack.** The scheduler, stack allocation and copy, and foreign code run on it (`asm_amd64.s:489`, `asm_amd64.s:919`).
- **Sizes.** First stack 2 KiB on Linux and macOS, 8 KiB on Windows; no guard page; maximum 1,000,000,000 bytes on 64-bit (`stack.go:78-89`, `proc.go:164`).
- **Test mode.** `-d=maymorestack=runtime.mayMoreStackMove` copies to a stack of the same size at every checked call (`debug.go:228`).

Adopted: the check, doubling, halving, the room of 800+128, the forced move, the system stack for foreign calls, no move at an asynchronous stop. Not adopted: stack maps and "no stack address in the heap", because Maxon lends places of a frame to coroutines, closures and loops and proves their lifetime.

### Maxon today

- No type or class says "frame address" at any level. In the IR it is an ordinary scalar or managed word, and in MIR only general or vector register survives (`maxon-bin/ir/function.maxon:11-18`, `maxon-bin/backend/mir.maxon:101`).
- There is no stack map (`runtime/README.md`, "The scheduler and Go's"). One word can hold a frame address or a heap address at one point, decided by the caller.
- Addresses into a stack are held outside it: in closure boxes, coroutine argument images, a parallel loop's job, and the frames and registers of other green threads.
- Nothing calls a function on the scheduler thread's own stack (the "worker's stack" below), and every foreign call of a green thread runs on the green stack.

The old compiler (at 385da0e54^) moved stacks by copying them and adjusting only the frame-pointer chain. It could, because it put no frame address on a stack that moved: `promoteStackRecords` "promotes nothing in a program that runs green threads". This design is that rule, with an area stack in place of the heap boxes the old compiler paid for.

### Q2. Every address into a stack

In the table, **area** means the object lies in the area stack, so the address does not point into the moving stack. **Copy** means the copy adds the distance to a word it knows by name. **Stays** is the property of section 3.3: a runtime function that runs with a stack that cannot move.

| source | where the address can be | why it is safe, or how it is found |
|---|---|---|
| `mutates`/`sets` argument, `let` argument held in place (`maxon-bin/ir/lower_expr.maxon:969`) | registers, spills, pushed arguments, areas, heap | area |
| records and tuples held in place, views, lent tuples, results written into the caller's area, `returns borrowed` | registers, spills, areas, heap | area |
| interface value in a frame box; array made a frame area, whose header points at its own buffer (`maxon-bin/opt/arrayframes.maxon:396-397`) | registers, areas, the area itself | area |
| bytes of an inline String, a heap or frame address in one register (`maxon-bin/backend/strings.maxon:279-296`) | registers, spills (hoisted) | area when the address is held over a moving call; then neither arm of the join ever moves |
| iterator, cursor, match payload slot, error out-word, other out-slots | registers, spills, areas | area if it outlives its use; used in place it stays in the frame |
| closure capture of a borrow or of a changed variable (`maxon-bin/ir/closures.maxon:10-13`) | heap box | area |
| `async` argument words and lent result area (`maxon-bin/ir/startbody.maxon:368-390`) | green record or heap image, then another stack | area |
| parallel loop environment and what its chunks copy (`runtime/parallel.maxon:69-126`) | heap job, helpers' registers on other processors | area |
| borrow held in a heap record, iterator or error of the program [derived] | heap | area |
| tagged or optional word | managed places | no path was found that tags a frame address [derived]; nothing asserts it |
| zeroing of slots by `rep stosq` (`maxon-bin/backend/isel_x64.maxon:169-183`) | one register, no call between | used in place; owning slots that move to an area need the same zeroing there |
| saved frame pointers and return addresses | the stack | copy, along the chain; the innermost caller's is in rbp or x29 at the check |
| callee-saved and vector registers holding a caller's values | registers, saved areas | the caller obeys the check, so none is an address of a moving slot; no path was found that puts an address in a vector register |
| x64 pushed arguments | above the return address | the copy takes them; the callee reads them by its new rbp, and no address is made |
| arm64 stack arguments through x16 (`maxon-bin/backend/encode_arm64.maxon:445-447`) | x16, read at once [S] | the entry check comes before the prologue, so x16 is set after it |
| slot address made late by spilling | spill slot | a frame address is spilled as any value and never made again [S]; the check follows it |
| changed return's slot, `greenReturnSlotOffset` (`runtime/green.maxon:1493-1497`) | green record | copy: one known word, adjusted when it lies in the old stack. The mark for arm64's x30 is not an address |
| switch record sp, rbp and callee-saved registers (`maxon-bin/backend/green.maxon:64-93`) | green record | copy for sp and the chain; the registers obey the check |
| switch record stack bounds; TEB bounds on Windows | green record, TEB | rewritten with the new stack; the TEB bounds stop moving (section 3.6) |
| registers of stopped code in `rt.asyncPreempt`'s frame (`maxon-bin/backend/green.maxon:294`) | the stack | such a stack is never moved (Q4) |
| saved rsp of a host call; the thread's system record {sp, fp} (`maxon-bin/backend/isel.maxon:1327`) | register, spill, thread context | nothing moves the caller's stack during a call into the system |
| `__Raw.framePointer()`, five sites (`runtime/trace.maxon:231`, `runtime/heapprofile.maxon:218`, `runtime/sanitize.maxon:698`, `runtime/dump.maxon:126`, `runtime/dump.maxon:340`) | registers, the walker | stays, including `runningFrames` (`runtime/trace.maxon:530`); the check would refuse them |
| bounds or sp read from a stack's record: `stackFloor` (`runtime/green.maxon:1354`), `returnHeld`, `runningStack`, `switchedStackTop` | `Count` words; wipes in aes, chacha, sha and sha512 pass them on | the check cannot see these, as they come from a load. The words get one reader's door, and a function that names them is stays |
| `__Raw.addressOf` and `frameBuffer` in `runtime/` (366 sites [S]), for example the waiter that another thread writes (`runtime/Process.maxon:421-446`) | heap lists, semaphore tables, registers, frames | area, unless the function is stays. A semaphore queued by address keeps its address |
| child of the clone on Linux (`runtime/linux_subprocess.maxon:454-462`) | runs on its parent's stack | `cloneExec` runs on the worker's stack, so no growth publishes a new stack into shared memory |
| hand-written routines (`maxon-bin/backend/routine_asm.maxon`) | routine operands | none gives a frame's address today, but `move`, `addImm` and `passArg` accept `frame` and `stack`. `RoutineOp.emit` will refuse them as value operands. Not every routine body was read [A] |
| thunks and table stubs shifting argument words | registers, their frame | the words are what the caller passed, so area addresses |
| entry stubs (`maxon-bin/backend/entry.maxon:728-1073`) | thread and signal stacks | those never move |
| stale and uninitialised words | frames, areas, spills | never read, and no word is patched by its value |
| debugger, profiler, dump | another process or thread | they hold sp from one stop to the next; see Q7 |

Not established: whether a `copyInto` routine is ever given a frame destination, and whether macOS or Windows libraries keep an address past the call. An address in an area is unaffected by either.

#### What proves completeness

A **check after register allocation**, in every compile, on each function. A word made from the frame or stack pointer by anything but a load or a store is *tainted*. Taint follows moves, arithmetic, merges and spills. A tainted word may not be stored outside a spill slot, returned, live across a call that can move the stack, or passed to one. It may be passed to a system call, a host call or a stays function: none of them moves the stack, and none may keep the address. No load can give back a tainted word, because none was stored. So the check is inductive and local, and it replaces "the maps are complete". **It is complete for compiled code whose frame address starts at rsp, rbp, sp or x29, and for nothing else.** It does not see an address computed from a record's word, nor hand-written code; the rows above close those by name, with a refusal at build or link time each.

#### How a miss would show

| tool | would it show a missed address? |
|---|---|
| interpreter | **No.** It has no byte stack; its frame addresses are symbolic references and there is nothing to move (`maxon-bin/interp/vm.maxon:14-18`) [derived] |
| sanitizer | **No.** It does not know frame addresses: an address with no page record passes (`runtime/sanitize.maxon:371-375`) |
| fuzz lanes `stacks` and `concurrent` | Only when the miss changes a result or crashes. They run deep climbs and async lends natively |
| machine model | It runs the x64 Linux image. It can express a move, but its executor keeps frame and sp words of its own that must follow (`maxon-bin/model/frames.maxon:8-20`) [derived] |
| **move at every check** | **Yes, at once.** A run-time variable (a `variable` row of `maxon-bin/backend/abi.tsv`) makes every entry check take the slow path, copy to a stack of the same size, fill the old one and protect it. Each stack is then a mapping of its own. Every area take goes to the slow path, which fills what was given back |

The mode runs the specs that use green threads and `tests/runtime` in the gate's nightly part, and a small set in every gate.

### Q3. An address from one stack into another

Programs do this today and keep doing it unchanged. An `async` call lends a place to a `let` or `mutates` parameter until the await; a closure that changes a variable holds its address; `parallel` helpers read the caller's frame on other processors while the caller runs chunks itself (`runtime/parallel.maxon:69-126`). All of these are in an area, which never moves. So no program is refused and nothing is boxed.

By a text scan [derived]: of the spec cases that contain `async`, 171 in 35 files `async`-call a function with a `mutates` parameter (`specs/async-as-call.md`, `specs/regions-async-lend.md`, `specs/regions-tied.md`). In `stdlib/` and `maxon-bin/` there are about 40 `async` sites and no `mutates` lend; `stdlib/net/net/dnsclient.maxon:478-479` lends two heap values to read, and whether `ident` at `maxon-bin/lsp/server.maxon:1414` is held in place is not established. Parallel loops there were not counted.

### Q4. Asynchronous preemption

- **A stopped stack is never moved.** `rt.asyncPreempt` saves every register of arbitrary code on the green stack (`maxon-bin/backend/green.maxon:294`). Growth happens only at entry checks, and the code called under that frame stays; the link already bounds it and refuses recursion there (`maxon-bin/backend/linker.maxon:1087-1112`). A thread parked by preemption is never shrunk.
- **Stop inside the entry check.** Program code is stopped at any instruction (`maxon-bin/backend/codemap.maxon:5-8`) and may resume on another thread. Reading the thread pointer and then a limit, split in the middle, would read another thread's limit. So the entry reaches **the record of the running stack** in one step, and the record belongs to the stack, not to the thread.
- **Stop between reading and writing the area top.** Only the owner writes its record. The stop runs stays code, which takes no area, and resumes with the same record. One store takes, one gives.
- **Signal handlers and threads with no context** put a record of their own (limit 0, own area block) in the running-stack word and put the old one back. The Windows console control handler's thread is stays.
- **Room of a stop.** `stopHasRoom` wants 2,048 bytes below sp (`runtime/green.maxon:1328-1330`, `maxon-bin/backend/abi.tsv:314`). On a 2 KiB stack no thread could ever be preempted. A stop must need under 800 bytes first (piece P2).

### Q6. Foreign code and the runtime's own functions

- **Foreign calls.** Every host call of a green thread runs on the worker's stack (Windows, macOS), in one place for each architecture (`maxon-bin/backend/isel_x64.maxon:438-461` and its arm64 twin). The system record keeps the green sp and fp, where the walks start. `stopFinding` (`runtime/green.maxon:1316-1325`) must judge a thread with a system record by the record, or an ask during a short DLL call is lost. The TEB bounds then stay the worker's. Linux makes raw system calls, which stay as they are; its one host call, the clock through the vDSO (#1003), goes through the same door. That every library function accepts the worker's stack is [A].
- **Runtime functions** are checked like any other unless they stay. These must stay or run on the worker's stack: the sites of `__Raw.framePointer()`; readers of a stack's bounds; code under `rt.asyncPreempt`; `cloneExec`; and the slow paths of the page heap and central lists. By the counted depths (Q5), 800 bytes do not hold the fatal traces, the dumps, the heap profile's sample and the lock holders, so these go to the worker's stack; the wipes in sha256 and AES-GCM first make room, as below.
- **A growth allocates.** The page heap and central lists take `pagesLock` and `pagesCentralLock`, so their slow paths run on the worker's stack, and `rt.moreStack` ends the program with a named fatal if its thread holds one of those locks. Other locks may be held, as in Go (`runtime/sched.maxon:1879-1906`).
- **Wipes.** No copy may happen while secrets are on the stack. A wipe's wrapper first makes room for its callees' stack and areas, so no callee grows or links a block, and at the end wipes below sp and above the area top. `stackFloor` goes.

### Q7. Debugger, profiler, unwinder, faults, wasm

- **Debugger and profiler** remember a frame by sp between stops (`maxon-bin/debugger/engine.maxon:191-198`, `maxon-bin/debugger/engine.maxon:978`). They will use the **distance from the stack's high end**, with the green thread's id, as Delve's `FrameOffset` does [A]. The types change, so no caller can compare a bare sp. A local in an area is found by the area's base, kept in one fixed frame word when debug information is written.
- **Unwinder.** Walks follow the frame-pointer chain within a stack's bounds (`runtime/trace.maxon:517-545`); the copy keeps the chain true. The bounds today assume a fixed reserve (`runtime/green.maxon:1670`, `runtime/trace.maxon:163`) and will come from the record. A thread inside `rt.moreStack` is listed from its record, as one inside `rt.stackSwitch` is (`runtime/trace.maxon:203`). The changed return of a stop must know the check's bytes before `push rbp`, or it goes to the next return out.
- **Crash dump** can read a stack that a thread missed by the freeze is replacing. The look at the freeze in `unmapStack` (`runtime/green.maxon:1090`) moves to where a stack goes back to the page heap, and that memory stays mapped or reads as 0. That the page heap never unmaps memory while a dump reads it is [A].
- **Faults on Windows (#147, #148).** The first stack is 8 KiB with 4 KiB of room for the system, every mapping keeps writable headroom below it for the widest host, and a dispatch that passes a stack's bottom is the fatal `exception dispatched below green thread stack bottom`. The fatal is decided by sp against the record's low before any other word is trusted, flushes nothing and lists no other thread. Today the guard is instead sized from the host (`runtime/green.maxon:1617-1630`), which #147 rules out; this returns to the ruling and changes what an AMX host prints (M4). DLL exceptions leave the green stack with the host calls; an APC of a tool is Go's exposure too.
- **wasm32-wasi: nothing changes.** Its shadow stack never moves and has its own check in every prologue (`maxon-bin/backend/wasm_link.maxon:13`, `maxon-bin/backend/wasm_emit.maxon:338`). It has no green threads (#824).

## 2b. Spec surface

- **Stay green, prose changes:** `specs/async-stack-growth.md`, `specs/async-scheduler.md:731` (and the cases at :1033 and :1091), `specs/safety.md:969-1089`, `specs/stack-guard-pages.md:2758`, `specs/stack-promotion.md:231`, `specs/stack-promotion-escape.md:351`, `specs/sched-preempt.md:115`.
- **Pin allocation counts around lends**, which hold because nothing is boxed: `specs/stack-promotion.md:231`, `specs/tuples.md:219`.
- **Pin what goes** (guard pages, trims, the fixed reserve), in `tests/runtime`: `a-pooled-stack-that-grew-gives-its-pages-back`, `a-processor-taken-from-a-blocking-call-gives-its-pooled-stacks-pages-back`, `a-new-green-stack-has-guard-pages...`, `a-fault-whose-frame-reaches-past...`, `a-green-thread-just-above-its-guard-is-not-stopped-there`, `green-deep-preempt`.
- No case found parks more than about 1,000 green threads.

## 3. The approach

### 3.1 Cause
"May this stack move now, and who holds an address into it?" has no owner today, because the answer was "never". One place decides where an address-taken slot lives (`frameAddressInto`, `maxon-bin/backend/strings.maxon:573-580`, plus the address patterns of the rules files), the check holds every function to it, and "stays" is the one exception, which the link proves.

### 3.2 Two parts
- **Stack:** return addresses, chain, saved registers, spills, pushed arguments, and slots whose address is used in place.
- **Area stack:** blocks that never move, linked. Prior art: LLVM's SafeStack (Kuznetsov and others, OSDI 2014) splits frames this way, at well under 1% on average on SPEC [A]; wasm's shadow stack is the same shape.
- **One predicate.** An address stays in the frame when it is only loaded from, stored to, offset, or passed to a call that is not a *moving call*, and no moving call is reached while it is live. A moving call is one that is neither a system or host call nor of a stays symbol. A function with none takes no area.
- **Take and give.** At entry `base = top`, then `next = base + n`, the slow path if `next > end`, else `top = next`. At exit `top = base`, just before the frame is given back.
- **Edge of a block.** The function whose take linked a block has `base` equal to the block's first address. Its exit sees that and takes the slow path back to the block below, keeping one spare, so a call at the edge does not allocate each time. A block is twice the one below, up to 1 MiB; a larger need gets a block of its size.

### 3.3 The property "stays"
A function that stays has no check and no area (its slots are in its frame whatever takes their address), calls only functions that stay, and never parks. The link proves the depth of each chain with `StackDepths` (`maxon-bin/backend/linker.maxon:1012-1080`), which already refuses recursion and code that says nothing of its stack. A chain deeper than the room is a link error that names the chain. A stays function may be passed an address into the moving stack; it may not keep it. The mark is a row of the runtime's entry table or a declaration in `runtime/`; which form the grammar accepts is [A], not compiled.

**Which program functions have no check.** A function needs none when the unchecked code from it down fits in 128 bytes, where a checked callee counts as its return address only, since its own check grows the stack. A function that calls through a register keeps its check, and each recursion keeps one. The link computes this. 128 is Go's figure for unchecked leaves; it is apart from the 800 bytes, so a loop at the bottom of such a chain can still be stopped.

### 3.4 `onWorkerStack`
One runtime door runs a function on the stack the worker saved when it switched to the green thread (`runtime/green.maxon:597`), and sets the running-stack word to the worker's record for the duration. It is Go's `systemstack`. `rt.moreStack`, host calls, `cloneExec` and the allocator's slow paths use it.

### 3.5 Where the limit lives, and growth
- One word per thread names the running stack's record (limit, area top, end, block start, high). x64 Linux reads it at `fs:[8]`; x64 Windows from a second TLS slot; arm64 from **x28, reserved**, since reading the thread pointer takes two steps on Linux and six on macOS. The switch writes it.
- The check comes before the prologue. `rt.moreStack` puts the argument registers aside on the worker's stack, takes a stack of twice the size until the frame fits, copies from sp up, adjusts the chain, the saved frame pointer and the return slot, writes the record, frees the old stack and returns to the check. All stack tops are equal mod 2,048. Below the limit: 800 bytes for stays chains and 128 for unchecked leaves. Stacks come from a per-processor cache by size class, else the page heap.
- **Maximum (M2):** 256 MiB for the stack and 256 MiB for areas, each ending in `panic: stack overflow` before anything is allocated. A recursion that fits 256 MiB today fits, since its frames are split between the two. `main` without the scheduler, and the interpreter's `maxCallDepth`, keep today's figure. Peak during the last copy is 384 MiB. `specs/safety.md:24`, `docs/SPECS.md:268` and #878 say 1 GiB.
- **Shrinking:** when a thread parks, in `leaveGreen` before the status turns to waiting (`runtime/green.maxon:731`). Halve when less than a quarter is used (plus the room), never below the first size. Under 32 KiB only when the size has stood for a second by the scheduler's clock; from 32 KiB up, at once and to the size that fits. The spare area block goes back there too. A finished thread keeps a stack only of the first size. `trimStack`, `stackKeptBytes`, `stackGrew` and `releaseStackPages` go.
- **`main` and workers:** `main` on a green thread has a growing stack. Without the scheduler it runs on the thread's stack with a static record of limit 0, so the guard page and fault are as today. All have an area stack; a worker's is given back when it goes idle.
- **First size:** 2,048 bytes on Linux and macOS, 8,192 on Windows (#148 ruling 1, confirmed by #993). First area block: 512 bytes, taken when first needed, unless the figures say otherwise. Expected per parked thread on Linux: record 808 B plus 2 KiB, about 2.9 KB, or 3.4 KB with a block, against Go's 2.6 KB.

### Rejected alternatives

| alternative | why not |
|---|---|
| **A. Stack maps, as Go** | a pointer kind through IR, MIR and selection; maps for two architectures; types for the raw sites of `runtime/`. Maps cannot fix addresses outside the stack (closures, argument images, helpers that read while the owner runs), so A would first box every lent local: it contains B's classification, plus maps, plus boxes. A missed word is silent corruption. A is better on one point: one allocation per thread |
| chain-only copy with heap boxes (the old compiler) | allocates at every lend |
| segments for both parts | a loop at a segment's edge pays at each call; the ruling says "replaced" |
| patch every word in range | corrupts integers |
| limit in the thread's context; r14 reserved on x64; the TEB's StackLimit | a read a stop can split; one of 16 registers for what `fs` gives in one load; the system uses it. The limit itself in `fs:16` may follow if the figures say it is worth it |
| no checks in `runtime/`; a room set per caller | its depth is not bounded; one fixed room is Go's and each violation names itself |
| a list of host calls known to be shallow | nobody can prove a library's depth |
| sizing from the host; a guard page per stack | #147 rules out the first; the second is what made 32,000 the limit |
| wipe every old stack; mark a thread as holding secrets | a cost for all; state to get wrong |
| shrink at a preemption, on return, or by the monitor | registers; Go does not; parking threads are already reached |
| a second code generation for programs without the scheduler; a register for the area top | a unit is compiled before the link knows; it would be saved at each foreign call |
| the area stack alone on main first | slower code that serves nothing yet |

Left out: Go's adaptive first size, until a figure asks for it.

### Q5. The cost

| figure | what it decides | value |
|---|---|---|
| entry check, run time | the price all programs pay | x64 Linux, a virtual machine that resolves about 3 to 5%: self compile +2.4% and +0.3% in two sessions; 12 programs between -3.0% and +2.7%, where a control with the same layout and the checks nopped reads -1.6% to +4.5%. No cost above the noise |
| entry check, text size | size and self compile time (#106) | +941,593 bytes of the compiler's text, +4.6%, with a check in 36,615 of 38,626 functions. Under the rule of 3.3 about 16,700 checks are left and about 499 KB of it goes (counted, not built) |
| area take and give, run time (5 instructions at entry, 3 at exit) | B's only cost over A | together with the check: self compile -1.9%, 12 programs between -3.4% and +3.0%, so none above the noise. The slots stayed where they are, so the cache lines and the zeroing of a second piece of memory are not in it |
| area take and give, text size | size | +648,960 bytes; check and areas +7.9% as measured, about +5.4% with the rule of 3.3 |
| share of functions and of calls that take an area | the same | 5,099 of 32,354 compiled functions (15.8%). Of all function entries: self compile 6.6%, concurrency programs 3 to 5%, fib, binary trees, map and sort 0.1% or less |
| stack depth at a park, areas not split out | 2 KiB or 4 KiB (M3) | at most 576 bytes in five concurrency programs and in `main` of an HTTP server; coroutines in `HttpClient.send` a median of 1,400, at most 1,464 |
| depth of the chains that stay, and which recurse | whether 800 bytes hold; what must move to the worker's stack | counted on x64 Linux: none recurses. Past 800 bytes: the fatal traces (1,168 to 1,776), the dumps (816 to 1,680), `heapProfileSample` (880), `capturedStack` (1,264, its panics counted), the holders of the page heap's and the central lists' locks (864 to 1,248, panics counted), `sha256KeyedBlocks` (824) and the AES-GCM ranges (888, panics counted) |
| doubling up to 256 MiB, time and peak memory | nothing now: M2 is settled without it | not measured |
| a call at a block's edge | worst case of areas | not yet measured |
| clock read and 1-byte write, before and after P1 | P1 on the hottest host calls | x64 Windows 11, ns for each: a call of nothing 1.35 to 4.6, a clock read 27.5 to 30.1, a 1-byte write 310 to 317, so about 3 ns for each host call |
| x28 reserved: spills, text, self compile on arm64 | the arm64 limit word | a hot loop that needs all 25 registers of today is refused (E5001); the compiler for arm64 Linux has 31% more spills (19,715 to 25,778) and 0.11% less text; no difference in time on an Apple M3 |

The chain depth is counted for x64 Linux only; the other targets are counted in P4, where the link refuses a chain too deep; P1 and arm64 need theirs before their pieces.

### What is won, measured

"After" is a scratch build whose stacks are small fixed slots cut from shared mappings, with the entry check and no guard. Its stacks cannot grow, so it stands in for the design and is not it. A 2 KiB slot runs the concurrency programs; the HTTP client needs 4 KiB, which in the design is one growth. On x64 Linux, system defaults, `vm.max_map_count` 65,530:

| | today | after, 2 KiB | after, 4 KiB |
|---|---|---|---|
| memory of one parked green thread, page tables included | 10.1 KB | 2.9 KB | 5.0 KB |
| 10,000 parked | 99 MB, 20,031 mappings | | 49 MB |
| 100,000 parked | panics near 32,000 | 286 MB | 485 MB, 37 mappings |
| `coroutine-churn`, 10,000 | 0.226 s | 0.025 s | 0.036 s |
| `coroutine-churn`, 30,000 | 0.679 s | 0.071 s | 0.106 s |
| `coroutine-churn`, 80,000 | panics | 0.195 s | 0.268 s |

On x64 Windows 11, 16 processors, the same stand-in with slots of 16 KiB and without the entry check; median of 3 runs, lowest and highest in brackets. Every run gave the right sum.

| `coroutine-churn` | today | after, 16 KiB |
|---|---|---|
| 10,000 | 391 ms (381-444) | 44 ms (42-48) |
| 20,000 | 1,153 ms (1,057-1,234) | 68 ms (62-73) |
| 40,000 | 2,951 ms (2,728-3,153) | 112 ms (108-113) |
| 80,000 | 11,984 ms (11,226-12,348) | 229 ms (215-265) |

So the time no longer grows faster than the count there, and is 52 times less at 80,000.

## 4. Blast radius

`maxon-bin/backend/` (selection, encoders, `strings`, the spill caller, `routine_asm`, `routines`, `linker`, `entry*`, `targets.tsv`, `abi.tsv`); `runtime/` (`green`, `trace`, `heap`, `pages`, `posix`, `linux_green`, `macos_green`, `linux_subprocess`, the aes, sha and chacha wrappers); `maxon-bin/debugger/`; `maxon-bin/model/`; `tools/gate`; docs and specs. The interpreter is unchanged.

## 5. Obligations

- **Targets:** x64 Linux and Windows, arm64 Linux and macOS; wasm unchanged.
- **Model evidence:** `hasStopRoom` holds fixed figures (`maxon-bin/model/stops.maxon:244`) and the executor's frames keep base and sp words; both must follow a move, or its harnesses fail. Owed: a harness for growth, one for a shrink against a ready, one for a stop inside each, and a mutation of each (return slot not patched; shrink after the status store; the record read through the context).
- **Go's names:** each change to preemption or allocation in `runtime/` names the Go file and function it copies (wiki `Design-Runtime`).
- **Release notes:** an entry in `RELEASE_NOTES.md` if a released program compiles or runs differently; depth and the Windows fatal do.

### Docs and specs to correct

| where | what is wrong after the change |
|---|---|
| `runtime/README.md:356-364`, `runtime/README.md:458`; `runtime/green.maxon:9` | "Stacks never move"; no prologue looks; pages committed one at a time |
| `docs/LANGUAGE_REFERENCE.md:7979`, `:9166`, `:9231-9233` | fixed stack, guard page on every stack, never moves |
| `docs/DIFFERENCES.md:41-45`, `:582-585`, `:993-1003`, `:2431` | overflow by guard; never moves; no check in compiled code; system stack |
| `docs/COMPILER.md:6160`, `:8197-8214`, `:8373`, `:8520`, `:8576`, `:8708`, `:8823-8835` | reserve, guard pages, host-sized guard, frame buffer and wipe promises |
| `docs/SPECS.md:268`; `docs/CLI_REFERENCE.md:257`, `:951-992`, `:1822` | 1 GiB (stale today); what the sanitizer and overflow report; new test mode |
| `bench/concurrency/README.md:96-117` | about 9 KB per stack; the mapping limit |
| spec prose: `specs/async-stack-growth.md:14-16`, `specs/safety.md:23-28`, `:995-996`, `:1087-1089`, `specs/stack-guard-pages.md:12`, `:2760`, `specs/stack-promotion.md:232`, `specs/stack-promotion-escape.md:26`, `:352`, `specs/sched-preempt.md:15`, `specs/sched-processor.md:125`, `specs/wide-spill-frames.md:55-75`, `:8927`, `specs/lazy-static-observable.md:406`, `specs/async-scheduler.md:732` | "never moves", or the old compiler's growth, several wrong already today |
| wiki `Design-Runtime-Audit`, `Design-stop-at-a-runtime-return` | fixed stacks and async-only preemption are superseded; the changed-return slot is adjusted when a stack moves |

The website's pages are generated from the docs and are regenerated, not edited.

## 6. Acceptance

Where a row names no file, the file is not chosen yet.

| # | file | case and assertion | why it fails today |
|---|---|---|---|
| P1 | `tests/runtime`, new | during a call into the system sp is not in the green stack; a thread looping over short DLL calls is still stopped | host calls run on the green stack |
| P2 | the link | `asyncPreemptStackBytes` under 800 links | lower the constant and the link refuses |
| P3 | `maxon-bin/debugger/engine.maxtest` | the same frame after its stack's bounds changed is still "the same return" | frames are compared by sp |
| 1 | new | x64 Linux, default `vm.max_map_count`: 100,000 coroutines parked at once; by hand, a million, with the memory of each | guard failure near 32,000 |
| 2 | `bench/concurrency` `coroutine-churn` | Windows: time per coroutine flat at 10, 20, 40, 80 thousand | 49.8 to 141.3 us |
| 3 | `tests/runtime`, new, under the test mode | a local lent by `mutates`, the caller recurses deep, awaits and reads the write; the same with a mutating closure, a `parallel` body reading the caller's record while the caller grows, a lent view, an interface frame box, inline String bytes held over a call, a frame array | the mode does not exist; with stacks that never move the programs themselves are expected to pass [derived] |
| 4 | new, with a test door reading the record | a thread that recursed 8 MB and parks shallow holds under 32 KiB | no such record; no shrinking |
| 5 | new, Linux, test mode | a subprocess started with 100 bytes of room | the mode does not exist |
| 6 | new, test mode | `--heap-profile` and `--sanitize`: each sample's stack names its real callers | the mode does not exist |
| 7 | new, unit and link tests | MIR with a slot's address stored, passed, returned and live over a call: four refusals. A stays chain that recurses and one too deep: two refusals | neither the check nor the mark exists |
| 8 | new, test mode | a wipe with 100 bytes of room, then a scan of freed stacks finds no secret | no stack is ever copied or freed this way |
| 9 | new | endless recursion with only frames, and with only areas: exit 2, `panic: stack overflow`, trace unchanged | there are no areas; the exit and text are a pin, not a red case |

Also required: the specs of 2b stay green; `tests/runtime` cases that pin guards, trims and the reserve go, each named in the commit with why; those that pin the overflow's text stay. The old compiler's `tests/debug/next-over-a-call-that-grows-the-green-thread-stack.maxtest` comes back through the converter.

## 7. Q8. The pieces and their order

| piece | goal | after | may land early |
|---|---|---|---|
| **P1** | host calls of a green thread on the worker's stack; `onWorkerStack`; `cloneExec` on it | - | **yes**, alone and useful with fixed stacks |
| **P2** | a stop needs under 800 bytes: `rt.asyncPreempt` saves and goes to the worker, where the ask is judged. arm64's frame is 784 bytes alone (`maxon-bin/backend/green_arm64.maxon:255-300`), so its vector registers must leave the stack, as Go's do | P1 | **yes** |
| **P3** | debugger and profiler know a frame by its distance from the stack's end | P1 | **yes** |
| **P4** | the growing stack, one landing made of five commits: the record and x28; stays and its proof; the area stack, predicate and check; the entry check, `rt.moreStack`, size classes, fatal and headroom; shrinking, wipes, removal of guards and trims, docs, specs | P1, P2, P3 | no |
| **P5** | the move-at-every-check mode and its gate step | with P4 | no; P4 is not accepted without it |

P4 is one commit on main: the area stack alone costs time for nothing, and the entry check without it corrupts. P1 goes first, then P2 and P3 side by side. P1 to P3 are built now, one commit each. Before P4 lands, an adversarial review of the stays predicate alone looks for a value borrowed from a frame that does not lie in an area, and each hole it finds becomes a shape of the fuzzer. The move-at-every-check mode runs over the concurrency corpus and the fuzz lane on x64 and arm64.

## 8. Open questions

### The points that needed a ruling

- **M1. Settled: yes.** Two parts, with areas linked and never moved, in place of "every address into it found and changed".
- **M2. Settled:** 256 MiB for the stack and 256 MiB for areas. #878's sentence and the specs' prose are made to agree in the same commit.
- **M3. Not needed.** Threads park shallow enough for a first stack of 2 KiB; #148 stands as it is.
- **M4. Settled: yes.** On a Windows host with AMX, a fault on a stack still at 8 KiB ends with #148's named fatal.
- **M5. Settled: yes.** The price is accepted: no run time above the noise, text about 5.4% larger (7.9% before the rule of 3.3), paid also by programs with no green thread, since the code is the same. If the text of the compiler grows by more than 6% with the rule of 3.3, that is reported before P4 lands.

### Not yet settled
- The written form of the stays mark, and whether the compiler that builds `runtime/` first accepts it.
- The name of the test mode's variable, and whether any fuzz lane runs under it.

## 9. Amendments

**2026-12-24, after an adversarial review of the rule in 3.1 to 3.5, before any code of P4.** The approach stands. The rule trusted the functions that stay and the system's calls, and nothing checked them. Where this section and an earlier one differ, this section holds.

The address rule:
1. **The check also runs in every function that stays**, with its parameters tainted from the start. It may not store one outside a spill slot, into another frame object neither, nor pass it on but to a function that stays or a system call. A parameter that is no address is declared so on the function's row.
2. **The result of a stays, system or host call that was given a tainted word is tainted**, unless the callee's row says that its result is no address. A host or system call that may keep an address it is given, or write it back, says so on its row; one without a row counts as keeping it, which puts the object in an area.
3. **The home of a slot, frame or area, is decided once for the whole slot, before selection.** One function gives the base for every access: loads, stores, addresses, zeroing, wiping, drops and the bytes of an inline String. The check also refuses a frame access that falls into an object that lies in an area.
4. **A function that stays calls nothing through a register** unless its row names the possible targets, each of which stays; the link adds the deepest. It calls no import but through `onWorkerStack`.
5. **"Stays" and "switches" are two marks.** A function that stays has no way to `parkGreen`. The chain under `rt.asyncPreempt` and `rt.returnPreempt` that leaves for the scheduler is marked `switches`. A word in the green record, set by those two routines, says that a stopped frame is on the stack, and shrinking asks that word as well as the reason for the park.
6. **Each compiled unit records which callees it took to stay.** The link refuses a unit where the final body of one, after the link's replacements, is not proven to stay. The set of functions without a check under the 128-byte rule is never used as the set that stays.
7. The store of sp and the frame pointer into the thread's system record is the one named exception of the check, for that sequence alone.

The runtime:

8. **`onWorkerStack`** switches only from a green stack, and is a plain call on the worker's. It saves the green sp and frame pointer where the walks and the dump look, and `rt.moreStack` rewrites those two after the copy.
9. **Room on Windows** below the limit is 4,096 bytes for the system's dispatch frame and the 928 bytes, so 3,168 of the first 8 KiB are for frames. A CONTEXT alone is 1,232 bytes. A host whose frame is larger than 4,096 has the headroom of Q7 under the mapping, and the named fatal.
10. **A stack's top and its size class are one word**, read once, since the low end no longer follows from the top.
11. **Every release of a stack**, by growth and by shrinking, into a cache as well as to the system, goes by the look at the freeze that `unmapStack` makes today.
12. **Shrinking runs on the worker's stack inside `parkGreen`, before the switch**, not in `leaveGreen`, where nothing may lock or call the system.
13. **An entry that wipes keys** has a check that asks for the whole depth it wipes, so nothing under it moves the stack. `stackFloor` answers by the running stack, the worker's included. What a caller of such an entry leaves in its own frames is not wiped, today or after.

Added acceptance: units that return, offset, store and cross-store a frame address in a function that stays (refused); short Strings, frame boxes and owning slots used in place and also passed on, with areas filled at each take and give; a stays function with a call through a loaded word, with an import, and with a way to `parkGreen` (refused by the link); on Windows, special user APCs queued at threads that stand at their limit, with a red zone under each stack; dumps at random times under forced growth and shrinking, with freed stacks protected; a panic, a dump and a nested host call inside each function run by `onWorkerStack`. The first, second, fourth and fifth are shapes of the fuzz lanes.

Attacks that failed, not to be repeated: late addresses made by spilling, SSA destruction or address modes; zeroing by `rep stosq`; arguments on the stack; `async` lends that outlive the frame; `parallel` helpers after the caller has left; a changed return; a stop inside `rt.moreStack` or between the two steps of a take; overlapped records kept by the kernel. The language's own constructs gave no hole. Not read in that review: every routine body, the macOS libraries, and most of the 366 raw address sites of `runtime/`.

**2026-12-24, from planning P4 in detail on top of P1, before any code of P4.** Where this part and an earlier one differ, this part holds.

1. **No compiled function stays.** What had to stay runs on the worker's stack: the traces, dumps and samples, the slow paths of the allocator, the judging of a stop (P2), the clone's child (P1). So the marks `stays` and `switches`, the tainted parameters, the callees recorded for each unit and the rows for library calls (items 1, 2, 4, 6 and the marks of item 5 above) have no user and are not built. An address passed to any call, a system or host call too, puts its object in an area. That is the rule under which the areas were measured. Only hand-written code runs unchecked on a green stack; the link adds up its chains and refuses more than 800 bytes by name. If a compiled function is ever to stay, those items are built with it.
2. **The home of an object is decided once, after selection and before register allocation**, over the machine code, where every access names its object by its distance from the frame pointer. Item 3 above says before selection; its purpose, one home for each object, is kept and checked.
3. **The 128-byte rule is computed by the link, which cuts out the head and the tail of a check that is not needed.** The body of a function and the kept unit are the same in both cases, so the build cache and a change in one module are not touched. Nops would save no byte.
4. **`rt.moreStack` returns to the body, past the check.** A return to the check never ends in the mode that moves at every check.
5. **A stack's top and its size class are one word, `span`:** a top is a multiple of 2,048, and the low 11 bits hold the class.
6. **A growth between `enterBlocking` and `exitBlocking` does not use the stack cache of the processor**, which the thread may have lost.
7. **A thread that moves its stack says so in a word**, which `stopFinding` reads before the system record. The review above counts a stop inside `rt.moreStack` among the attacks that failed; since P1 a thread is judged by its system record, and that attack would succeed.
8. **Shrinking has a door of its own**, `rt.moveStack`: `rt.onWorkerStack` comes back by a kept frame pointer, so no function that it runs may move the stack.
9. **Stack and area pages are counted apart** from the heap's in `HeapStats` and the scavenger's goal, and the sanitizer knows that they hold no box.
10. **The mode is `MAXON_MOVE_STACKS=<n>`**, a move at every nth check, 1 for each. Programs for it are linked with every check kept.

Probed since: taking x28 from arm64's allocator, and the growth of the text; see the last part.

**2026-12-25, from a probe on Windows 11 (x64, AVX2) of a hand-made 8 KiB stack outside the TEB's bounds, with no guard page.**

1. **Windows dispatches a fault from such a stack.** The program's trace and exit are as today. The TEB's bounds stay the worker's while program code runs on a small stack.
2. **The fault handlers go to the worker's stack before they claim the exit and trace.** The system's dispatch takes about 2,600 bytes below the fault and fits the 4,096 of room; the handler, the fatal door and the trace bring it to as much as 4,928, which does not.
3. **An overflow without a check is silent:** the process ends with no line. Only the entry check can name it.
4. **Stack and area blocks lie above every worker's stack in the address space.** A library's code that runs on a green stack all the same, such as another library's vectored handler, probes its stack against the TEB's StackLimit, and dies where the green stack lies below it.
5. **Special user APCs.** The runtime queues none: it stops a thread by SuspendThread and SetThreadContext, and it waits nowhere alertably. A burst of them from a foreign tool, each given before the last is over, has no bound, so it ends a program on a small stack. That is Go's exposure too, and is accepted. Measured: one takes 2,112 to 2,144 bytes below the stack pointer, and two queued at once 3,840 to 3,872, so each more takes about 1,730. The 4,096 of room holds two; the 928 of the other systems holds none.

**2026-12-25, from the probes of x28 and of the text's size.**

1. **x28 is reserved on arm64.** A hot loop that holds 25 values in registers at once is refused now (E5001), since 24 are left: one that turns 23 variables round compiled and does not, one of 22 does. The probe had missed it: none of its 37 programs, 775 spec tests and 21 refused loops lies at that edge, and `tests/run` has a case that does. The release notes say so. It costs no time that shows: on an Apple M3, a quiet machine and 7 rounds, nbody, fannkuch-redux, spectral-norm, binary-trees, four concurrency programs and the compiler's check of itself are within 1% with and without it.
2. **The text of the compiler**, with the check in its record form, the areas, and the checks that the 128-byte rule cuts taken out by count: +5.50% on x64 Linux and +6.50% on x64 Windows.
3. **On Windows the image keeps the offset of the running stack's slot with the start of the TEB's slots (0x1480) added.** The read is then shorter, and the growth 5.87%, computed. Short branches where they reach would save 0.13 points more. The chain limit stays 128.
