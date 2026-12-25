# P4 with P5: the growing stack, planned as local commits (#993)

Read: the design whole, round1.md, ruling.md 1, 2, 5, 6, probes.md, check-cost.md, the probe `proto`, and the source of `p1run` (P1). Nothing was built or run.
Paths are from the repository's root: `b/` = maxon-bin/backend/, `rt/` = runtime/. **[A]** = assumed, not read. Bytes and percentages marked **[calc]** are computed from
check-cost.md, not measured. P2 and P3 are taken as their briefs promise. The old compiler is not in this shallow clone (`git show 385da0e54d^` fails), so only the design's word on it was used.
Go was read at `/usr/local/go1.27.5/src/runtime` (stack.go:114, 141, 380, 509, 1078, 1183-1203; proc.go:4678, 5063).

## 0. Verdict and what differs from the design

The approach stands. **No seed renewal is needed** (2.1). Six points of the design are wrong, incomplete or needlessly large. Each is ruled in section 2:

1. **No compiled function has to stay.** After P1 and P2, everything that had to stay can run on the worker's stack instead. The `stays` mark, its proof, parameters tainted from the start, the list of
   callees per unit and the rows for library calls then have no user. They are not built. This removes most of the holes H1, H2, H3, H5, H6, H14 of round 1, since each was a hole of trusting a stays callee.
2. **"Return to the check" loops for ever in the move mode**, whose limit is above every sp. The slow path returns past the check, to the body.
3. **Growth inside a blocking bracket.** Between `enterBlocking` and `exitBlocking` the monitor may have taken the processor (rt/green.maxon:1152-1170), so `rt.moreStack` may not touch the processor's
   stack cache there. The design does not say so. Go refuses the growth (`throwsplit`, proc.go:4678, stack.go:1078) and uses the shared pool where there is no P (stack.go:380, 509).
4. **A stop inside `rt.moreStack` is no longer harmless.** Round 1 lists it as an attack that failed, because sp was off both stacks. Since P1, `stopFinding` judges a thread by its system record
   (rt/green.maxon:1336, rt/trace.maxon:184-195), so an ask during a move would be "armed", and `stopAtReturn` would write a return slot of the stack being copied: the write is lost or lands in freed memory.
5. **E5001 can change.** A register for the area's base in a hot loop, and x28 taken from arm64's allocator, can each make a program that compiles today be refused. The design does not name it.
6. **A drop of a check's bytes must be real.** Nops at link would leave +7.9% (M5's limit is 6%). The link must cut them out, which the code layout allows (2.4).

## 1. The local commits

Each one builds and passes its own cases alone. "Off" says what the final code path does not yet do. `M` = `./maxon-bin/.maxon/maxon` after `./tools/gate.sh build`.
Unit tests: `$M test maxon-bin/backend --filter=<name>`; programs: `$M corpus tests/runtime/<case>.maxon` (add `--target=...` for a cross run). Never a whole suite.

| | commit | after | side by side with | model |
|---|---|---|---|---|
| K1 | the record of the running stack, its word, x28 | P1-P3 | K2, K3, K4 | **Opus** |
| K2 | traces, dumps and samples run on the worker's stack | P1-P3 | K1, K3, K4 | Sonnet |
| K3 | the page heap and the central lists run on the worker's stack | P1 | K1, K2, K4 | Sonnet |
| K4 | the address check, as a function with unit tests, not called yet | - | K1, K2, K3, K5a | **Opus** |
| K5a | the link's choice of checks and the cut of a section's head and tail, on hand-made units | - | K1-K4, K5b | **Opus** |
| K5b | the area stack: homes, take, give, slow paths, the check called in every compile | K1, K2, K3, K4 | K5a | **Opus** |
| K6 | the entry check emitted everywhere, limit 0 | K5a, K5b | - | **Opus** |
| K7 | growth, and the move mode (P5) | K6 | K8 | **Opus** |
| K8 | wipes: the check that asks for a whole depth | K6 | K7 | Sonnet |
| K9 | small stacks on; guards, reserves and trims go | K7, K8 | - | **Opus** |
| K10 | shrinking | K9 | K11 | **Opus** |
| K11 | fuzz shapes, gate and nightly steps; docs, specs, release notes (two agents) | K9 (docs: K10) | K10 | Sonnet |

**Shared files.** `b/abi.tsv` and its generated files are touched by K1, K5b, K7, K9, K10. K1 writes the rows of the whole record at once, so K2 to K6 add none but K5b's constants. K5a and K5b
meet in no file if K5a owns `linker.maxon`, `lines.maxon`, `codemap.maxon` and a new `entrychecks.maxon`, and K5b owns `isel*`, `strings`, `encode_*`, `unit*`. K5b, K6, K7, K9, K10 are one line: each edits
the code of the one before it. Side by side work needs a worktree each and the coordinator's cherry-pick; regenerate after every pick.

### K1. The record and its word
- **Files:** b/abi.tsv, b/targets.tsv, b/green.maxon, b/green_arm64.maxon, b/workerstack.maxon, b/entry.maxon, entry_linux, entry_arm64, entry_macos, b/interrupt.maxon, b/start.maxon, rt/green, rt/sched
  (thread start), rt/linux, rt/macos, rt/monitor; model/intrinsics.maxon, model/threads.maxon.
- **Mechanism.** One record type, *stack record*: limit, area top, area end, area block start, area spare, span (2.6). The green record, each thread's block and each thread's signal state hold one, and
  the image one static for the main thread before it has a context. One word per thread names the record in use (2.7). It is written by one emitter, called from: `rt.stackSwitch`, the two doors of
  workerstack.maxon (both ways), the thread starts, the entry, every signal handler and Windows' two vectored handlers. A handler saves the word, puts the signal record in, and gives the old one back;
  where the signal record is in use already it goes on with it. The handlers of Windows run on the failing green stack (b/entry.maxon:712-733), so they put in a record with limit 0
  before they call `rt.exitClaim` or `rt.fatalEnd`: a growth there would move the CONTEXT they were given. The console's control handler calls no compiled code (b/interrupt.maxon:334-378) and needs none.
- **Off:** nobody reads the word; every limit is 0. The switch record's bounds stay as they are.
- **Carries:** 3.5 first point, Q4 "stop inside the entry check" and "signal handlers", 9.8 (P1 did most of it).
- **Red:** new `tests/runtime/the-running-stack-s-record-is-the-one-of-the-stack-in-use.maxon` (test door `__Raw.runningStackRecord`: on a green thread, inside a door, on the scheduler, after a park that resumes on
  another worker); `...-in-a-signal-s-handler...` for the handler; `b/workerstack.maxtest`: the word is written after sp on the way out and before it on the way back; `b/machine.maxtest`: no value of arm64 is given x28.
- **Run:** `$M test maxon-bin/backend --filter=workerstack`, the new cases, `stack-switch.maxon`, `green-preempt*.maxon`, a foreign-stub case; the same on arm64 by `--target`.
- **Opus:** eight entry paths on four targets; one missed writer reads another thread's limit much later.

### K2. Diagnostics on the worker's stack
- **Files:** rt/trace, rt/dump, rt/output (the listing's call), rt/heapprofile, rt/sanitize.
- **Mechanism.** `fatalTraceback`, `fatalTracebackAlone`, `heapProfileSample`, `capturedStack` and `dumpAndExit` are entered through `__Raw.onWorkerStack`. Their walks start from the system record {sp, fp, pc}
  that the door writes (it writes it also where it calls in place, b/workerstack.maxon header), so none passes its own frame pointer on. The five sites of `__Raw.framePointer()` go
  (rt/trace.maxon:267, rt/dump.maxon:126, 340, rt/heapprofile.maxon:218, rt/sanitize.maxon:698). The builtin stays for the tests that read a frame record.
- **Carries:** Q6 second point, rows `framePointer` and bounds of Q2, H10.
- **Red:** a new unit test that the runtime's source names `framePointer` nowhere (beside `runtimedoors.maxtest`); a new case that a heap profile's sample is taken off the green stack (test door on the sp). Pins that must stay: the exact traces of
  `a-nil-read-on-a-green-thread-...`, `a-quit-signal-*`, `a-dump-lists-...`, driver `panictrace`, `heapprofile`, `sanitize`.
- **Run:** `$M test maxon-bin/driver --filter=panictrace` (heapprofile, sanitize), the cases above. **Sonnet:** the door exists and the traces are pinned to the byte. A thread with no context has no record: today's behaviour must be kept, and pinned.

### K3. The allocator's slow paths on the worker's stack
- **Files:** rt/heap, rt/pages (sanitize.maxon's five calls go by the same functions).
- **Mechanism.** One function takes the page heap's lock and the central lock, and ends the program with a named fatal where the thread stands on a green stack. `takeCentral`, `giveCentral`, `trimCentral`, `newChunk`,
  `pageAlloc`, `chunkAlloc`, `pageFree`, `pageExtend` and `heapScavenge` go through a door; the fast paths `alloc`, `free`, `classPop` do not. A door takes one word, so the arguments go by a small image (as `cloneExec` does, rt/linux_subprocess.maxon:422).
- **Carries:** Q6 "a growth allocates", R6. **Red:** new case: the test door that asks whether the page lock can be taken on a green stack ends in the named fatal. **Pins:** the runtime cases of scavenge, trim, central lists.
- **Run:** those cases, and probe R4. **Sonnet.** The one trap: `newHeapRecord` before the main thread has a context.

### K4. The address check
- **Files:** new `b/addresscheck.maxon` and `.maxtest`; one column in b/x64.tsv and b/arm64.tsv; b/routine_asm.maxon (refuse `frame` and `stack` as value operands of `move`, `addImm`, `passArg`).
- **Mechanism:** 2.3. **Off:** called by its tests only. **Carries:** 3.1, "What proves completeness", 9.1's test (without the parameters), 9.3's last sentence, 9.7.
- **Red:** the four refusals of acceptance 7 (stored, passed, returned, live over a call); a rbp access that falls in an area object; an address through a spill, an edge's copy, an exchange, `cmov`, a difference of two addresses (allowed).
- **Run:** `$M test maxon-bin/backend --filter=addresscheck`. **Opus:** it is the one proof of the design.

### K5a. The choice of checks and the cut
- **Files:** new `b/entrychecks.maxon` and `.maxtest`; b/linker.maxon, b/lines.maxon, b/codemap.maxon, b/linked.maxon.
- **Mechanism:** 2.4. **Off:** no unit has a head yet, so every image is byte-identical (that is a test). **Red:** hand-made units: a chain of 128 loses its checks and one of 136 keeps one; a recursion keeps one; a call through a
  register keeps it; a symbol whose head is cut resolves to the body; a map row, a line row and the trace facts after a cut; a chain of hand-written code past 800 is a link error that names the chain. **Opus**, since every place that turns a section offset into an address must go through one function.

### K5b. The area stack, on today's stacks
- **Files:** new `b/homes.maxon`; b/isel.maxon, isel_x64, isel_arm64, b/strings.maxon, b/slotzero.maxon, b/encode_x64, encode_arm64, b/regalloc and spill (the base), b/unit.maxon, unitfile.maxon, b/locals.maxon, b/statements.maxon; new `rt/areas.maxon`;
  rt/sanitize (an address in an area block is no heap box), rt/green (blocks at start and finish); model/frames.maxon, machine.maxon, intrinsics.maxon.
- **Mechanism:** 2.2 and 2.5. The check of K4 is called on every compiled function, in every compile. The fill of what is given back and a slow path at each take exist here under `MAXON_MOVE_STACKS`, the areas' half of the move mode.
- **Off:** nothing moves. The first block is 512 bytes; the edge, spare and 1 MiB rules are the final ones. **Carries:** 3.2, Q2's "area" rows, 9.3, half of P5.
- **Red:** `b/homes.maxtest` (one slot used in place and passed on has one home; owning slots zeroed in the area; a String's 0 to 15 inline bytes read back after a call; `frameWipe` in an area; more than 6 owning slots, the `rep stosq` form);
  new runtime cases: a take that crosses a block's edge in a loop allocates once; a frame object larger than a block; endless recursion of areas alone ends in `panic: stack overflow` (acceptance 9). Under the mode: acceptance 3's seven programs
  (their stack half turns real in K7).
- **Run:** `--filter=homes`, those cases, `specs/stack-promotion.md` and `specs/tuples.md` by `spec-test --only`, then `gate build` twice and compare C2 with C3. **Opus.**

### K6. The entry check, with a limit that nothing meets
- **Files:** b/encode_x64, encode_arm64, b/routine_asm and routines (a step for the head), b/unit, unitfile, samebody, b/locals; model/routineexec, frames; rt/green (`x64OwnReturn` reads the head); debugger prologue reading.
- **Mechanism:** 2.4. `rt.moreStack` is written as a fatal, "stack check failed", which no program can reach. **Carries:** 3.3's last paragraph, 3.5 first half of the second point.
- **Red:** `b/codegen.maxtest`: the bytes of the small, big and huge forms and of the tail, x64 and arm64; a test limit set by a door makes a program end in that fatal; a stop at each instruction of a head finds the function's own return (model harness, and `green-preempt-runtime`).
- **M5 is decided here:** `--timings`' size of the compiler's text against the commit before K1, on all four targets. Past +6%: stop and report. **Opus.**

### K7. Growth and the move mode
- **Files:** new `b/morestack.maxon` (both architectures), new `rt/stacks.maxon`; rt/green (`stopFinding`, `stopAtReturn`, bounds), rt/trace, rt/dump, rt/pages (stack pages counted apart); target/faults.maxon; debugger/threads.maxon; model/intrinsics, stops.
- **Mechanism.** `rt.moreStack` saves the argument registers (6 general, 6 vector; x0-x7, d0-d7, x30 on arm64) in its frame on the worker's stack, sets the thread's word "moving", and calls `stackGrown(record, need)`. That takes a stack, copies
  from sp up, adds the distance to the chain of frame pointers, the caller's frame pointer, and the changed return's slot where it lies in the old stack, writes the record, clears "moving", and gives the old stack back by the look of `unmapStack`. Then it returns to
  the body. `stopFinding` answers unsafe while "moving" is set, ahead of its look at the system record. A second door, `rt.moveStack`, does the same for a call by the runtime (K10 uses it); no function run by `rt.onWorkerStack` may
  move the stack, since that door comes back by a kept frame pointer (b/workerstack.maxon, `emitX64DoorBack`). In a blocking bracket (`contextSyscallOffset` set) the stack caches of the processor are not touched. A stopped frame on the stack (the word of 9.5) makes a move a fatal.
- **Off:** without the variable a green thread has today's 256 MiB, guard page and trims, with a real limit at low + guard + room, which only endless recursion meets. **With `MAXON_MOVE_STACKS`** it starts on a 64 KiB stack and moves at every check.
- **Carries:** 3.5, Q4, 9.8, 9.10, 9.11, P5. **Red:** acceptance 3, 5, 6 and 8's mode, in `tests/runtime`; a growth inside `enterBlocking` whose processor was taken; an ask at each step of a move (model); a growth with a changed return; dumps during moves.
- **Run:** each new case with and without the variable, on x64 and arm64 Linux natively. **Opus.**

### K8. Wipes
- **Files:** rt/aes, sha, sha512, chacha; b/green*.maxon (`rt.stackWipe`), b/routines; b/entrychecks.maxon (one form); `maxon-bin/ir/runtime_entries.tsv`'s `wipes` text; driver/runtimewipes.maxtest.
- **Mechanism.** An entry with a `wipes` row gets the *asked* form of the check: need = its depth, read from the word the link already fills (`StackDepthWord`, b/linker.maxon:1213-1222), and it first makes room in the area block for the area depth below it, which the link adds up the same way. So nothing under it moves the
  stack or links a block, but in the move mode, which fills what it leaves. `rt.stackWipe` reads the record itself for the floor and wipes above the area top too. `stackFloor` goes.
- **Carries:** Q6 wipes, 9.13. **Red:** acceptance 8 needs K7 to be real; here: `a-gcm-seal-wipes-its-scratch`, the four `a-wipe-*` cases extended with an area object, and a unit test of the form. **Sonnet**, with K6's author's form in place.

### K9. Small stacks
- **Files:** rt/stacks, rt/green (giveStack, finished, the pooled record, `putFreeStack`, trims go), rt/posix, linux_green, macos_green, rt/os (none [A]), b/green.maxon (the TEB moves go from the switch), b/entry*.maxon (Windows' fatal, faults beside a guard), target/faults, model/stops and mappings, tests that pin guards.
- **Mechanism:** first size 2,048 or 8,192; doubling to 256 MiB, then `panic: stack overflow`; per-processor cache by class below 32 KiB, page heap above; no guard and no mapping per stack; Windows' room of 4,096 more and the named fatal, headroom under each arena mapping. TEB bounds stay the worker's.
- **Carries:** 3.5, Q7 faults, 9.9, M2, M4. **Red:** acceptance 1, 2, 9 (frames alone), 5; `async-stack-growth.md` cases with the prose changed. The gone cases are those of 2b, each named in the message.
- **Run:** 1, 9 and the concurrency benchmarks; the whole move mode set again. Windows on a real host. **Opus.**

### K10. Shrinking
- **Files:** rt/stacks, rt/green (`parkGreen`), rt/areas (the spare). **Mechanism:** in `parkGreen` before `switchToScheduler`, a test in place (span, sp, time the size has stood) and only then `rt.moveStack` with a smaller class. **Carries:** 3.5 shrinking, 9.5's word, 9.12. **Red:** acceptance 4; a ready that comes during the shrink (model harness, with the mutation "shrink after the status store"); a shrink with a lent place and a parallel helper reading. **Opus.**

### K11. Shapes, gate, docs
- (a) maxon-bin/fuzz/stacks and concurrent (shapes 1, 2, 4, 5 of section 9), tools/fuzzshards/lanes.tsv, tools/gate, model harnesses not yet made. (b) the tables of the design's section 5, `RELEASE_NOTES.md`, `docs/CLI_REFERENCE.md` for the variable, website regenerated. The debugger's old test comes back by the converter. **Sonnet** both.

The coordinator squashes K1 to K11 to one commit. After K9 a build of every target and probe R2's figure are due again.

## 2. The open points, ruled

### 2.1 The marks, and the seed
**No mark in the source and no `stays` set of compiled functions. No seed renewal.**
- *Why none is needed.* The table of section 3 leaves nobody that must hold a frame address across a call on a green stack: diagnostics (K2), the allocator (K3), the judged part of a stop (P2) and the clone's child (P1) run on the worker's stack, where the limit is 0 and nothing moves. For all others an address that
  leaves by any call puts the object in an area. The probe's figures (15.8% of functions take an area, no time above the noise) were taken under exactly this rule: "No runtime function is taken to be one that stays" (proto/b/areaprobe.maxon).
- *What remains of 3.3:* the hand-written code (sections of kind `intrinsic`) has no check; the link adds up its chains on a green stack (doors, `rt.asyncPreempt`, `rt.returnPreempt`, `rt.moreStack`'s first steps, the wipe) and refuses more than 800 bytes by name. An intrinsic section that calls compiled code on a green stack must be on a short list in entrychecks.maxon (`rt.greenStart`; the doors calling in place are not on a green stack); any other is a link error.
- *`switches`:* after P2 the only code that switches away over a stopped frame is `rt.asyncPreempt` and `rt.returnPreempt`, both hand-written, so they need no mark: they set the word in the green record. If P2 leaves compiled code on the green stack for this, that code needs the row below. Check P2 before K7.
- *If a compiled function must stay later* (for speed: a leaf that is given an inline String's bytes), the form is a row `stays <symbol> <why>` in `maxon-bin/ir/runtime_entries.tsv`, as `wipes` and `unwiped` are, with sections 9.1, 9.2, 9.4 and 9.6 built in that commit.
- *The seed.* `runtime/` is compiled only by C1 and what follows it, never by the seed (maxon-bin/AGENTS.md:132, `.claude/skills/write-self/SKILL.md:87`). A table row is data that tools/gen reads. New `__Raw` functions are rows of `ast/builtins_raw.tsv`, as P1's `onWorkerStack` is, which landed in P1 with no renewal. So nothing here meets the seed.
- *Refused:* a keyword or attribute in `runtime/` (a change of the grammar for no user); a list in a comment, which nothing checks.
- *This amends 3.3 and 9.1, 9.2, 9.4, 9.5, 9.6. It accepts nothing the design refused.*

### 2.2 Where the home of a slot is decided
**After selection and before allocation, once per object, in one pass over the machine code (`b/homes.maxon`). Nothing has to be carried through selection.**
- Every frame object lies at a known distance from the frame pointer: slots first, then frame boxes (b/rules.maxon:98-116, b/isel.maxon:2415), and spill slots do not exist yet. So an access whose base is rbp or x29 and whose displacement falls in an object's range names the object, whoever wrote it: rules, `frameAddressInto`, `emitStrBytes`,
  `emitFrameWipe`, `opOwnSlot`, drops, `slotzero`. That is H4's whole list, with no edit at the sites.
- The pass follows each object's addresses (the probe's `AreaTaint`, with the taint kept per object), decides frame or area for the object, and then rewrites base and displacement of all its accesses. An address made from the area's base is no frame address, so K4's check stays simple.
- It also gives the table object to home that `locals`, `statements` and the model's `FrameLayout` read in place of `slotDisp`.
- Three spots need care: x64's `rep stosq` clears all slots at once (b/isel_x64.maxon:169-183): owning slots in an area get their zeros by stores after the take; arm64 slots past the immediate's reach, where selection adds the address up first (`arm64Access`, b/isel_arm64.maxon:112-115), so that the object is no longer named by one instruction: with x29 as the base it must keep one form and leave the widening to the encoder, as `arm64FrameAccess` does for spills; frame areas of several boxes are one object.
- *The design says "before selection".* Refused: a pass on the IR needs a second list of which IR operations call, which selection may contradict; the purpose of 9.3, one home for each slot, is kept and is checked by K4.
- *Refused:* a pseudo base register in every rule (two rule files and all helpers change); a decision per address (H4).
- **The base's register.** It is stored in one fixed frame word at the take, always. The value may be loaded again from there at any use, and it is the first to be spilled in a hot loop (as `lengthened` values are, docs/COMPILER.md:5207-5215). It never counts in E5001's verdict.

### 2.3 The address check
**One forward walk over the allocated code, with one table of effects, for compiled code of both architectures.**
- *Places:* the general registers and the spill slots. *Sources:* a definition that is no load and has rbp, rsp, x29 or sp as an operand. *Effect of a form:* a column `address` in x64.tsv and arm64.tsv, read by the generator: `keeps` (the result may be the address: move, add, lea, cmov, exchange), `none` (loads, compares, flags, and, shifts), `difference`
  (subtract: two addresses give none). A form with no cell fails the generator, so a new form cannot be forgotten.
- *Refused:* a tainted word that is stored anywhere but a spill slot; is among `callUses` (b/machine.maxon:323) of any call, host and system calls too; is in a result register at a return; is live after a call; or is given to a vector register. And any access through rbp or x29 inside an object whose home is an area.
- Liveness is asked only for tainted places, backward, and only in a function that has a source, so most functions cost one scan. Merges join by union to a fixed point.
- *Exceptions:* none for the thread's record (9.7), since after P1 only the doors write it and they are hand-written. The prologue and epilogue are kinds of their own and not walked.
- Hand-written routines cannot be walked this way. They are held at the writer (`RoutineOp.emit`) and by the list in 2.1.
- *Parameters tainted from the start* is a flag that K4 does not build. It is one line at the entry state when the first `stays` row comes.
- A finding is an internal error that names function, instruction and rule. No program can cause it, so it is no diagnostic code.
- *Refused:* the check before allocation (it would not see spills, copies and the encoder's choices); a sampled check (`--verify-ir` only), since a miss is silent corruption.

### 2.4 The 128-byte rule: computed at the link, by cutting
**Each checked section is head, body, tail. The link keeps or cuts head and tail together. The body is the same in both cases.**
- *Head* (x64 Linux, 19 bytes [calc]): `mov r11, fs:[8]`, `cmp rsp, [r11+limit]`, `jbe tail`. A frame over 128 bytes compares `lea r10, [rsp-(F-128)]` instead; past 4,096 it subtracts and tests the borrow. *Tail:* `call rt.moreStack` (`moreStackBig` where r10 holds the lowest sp wanted), `jmp body`. arm64: `ldr x16, [x28]`, `cmp sp, x16`, `b.ls`.
- *Return to the body, not to the check.* `rt.moreStack` knows the need (128, or r10), so the frame fits when it comes back. In the move mode a return to the check would never end.
- *Why the body does not depend on the choice.* All branches of the body are inside it. A cut moves no fixup of the body and changes no frame. The body is aligned as today and the head lies before that boundary, in what is often padding; where the head goes, the section starts at the body. The loop heads keep their place in a line (b/align.maxon), which a head inside the aligned code would shift.
- *The link's walk* is over live sections after the last mark: need(F) = F's stack + the most over its callees of (8 for a checked one, its need for an unchecked one). A section with a call through a register keeps its check; each recursion keeps one; where F is past 128, the check goes first to its deepest callee with at least 4 callers (probes.md: 16,682 of 36,622 are left). Hand-written callees count
  in full, so a caller of one deeper than 128 is checked. The walk follows the fixed order of the sections, so an image is deterministic. A final walk proves the result and refuses.
- *Cache and incremental builds.* A kept unit always holds head and tail and knows only their lengths (two counts in `CodeSection`, next to `stackBytes`). The choice lives in the link's own `LinkUnit`, never in the unit, so units shared by many links ("ready", b/linker.maxon `LinkUnits`) stay read only, and a change in one module cuts differently with no recompile. It costs a walk of about 38,000 sections per link; measure it in K5a [not established].
- *What must go through one function* "where a section's offset lies": `codeOffset` (offset 0 is the head if kept, else the body), `place`, `copyAndPatch`, the map of the code, line rows (rows of a cut tail are left out), `writeStubRange`, `linked.maxon:361`, the symbol map.
- *Size [calc]:* the probe's +5.4% was for `cmp rsp, fs:[8]`, 15 bytes. Reading through the record adds 4 bytes to about 16,700 heads, 67 KB, and takes about 30 KB off the areas' code: **about +5.6% on x64 Linux. On x64 Windows** the word takes two loads, 26 bytes, so **about +6.2%**. Reserves, in this order: the limit itself in `fs:[16]` (design 3.5 allows it; the form that was timed);
  a chain limit of 256 with the room raised by 128 (178 KB less, 0.9%, probes.md), which changes a figure of the design; short branches.
- *Refused:* nops at link (no byte saved, and +7.9%); a decision at compile time (a callee's depth is unknown there, only 5% are leaves by themselves); two bodies per function; recompiling after the link.
- The set of unchecked functions is never used for anything else (9.6).

### 2.5 The area stack
- *Take:* after the prologue, before the parameters are copied. *Give:* last before the frame is given back. On x64 the give may not use r10, r8 or r9: they hold the error and the results (b/targets.tsv, internal convention); r11 and rcx are free there. At the take r10 and r11 are free.
- The three slow paths (`rt.moreStack`, `rt.areaMore`, `rt.areaLess`) share one hand-written frame that saves arguments and results and goes to the worker's stack. One implementation, three entries.
- **System stacks.** Compiled code also runs on the worker's and the signal stack and takes areas there. A worker's record starts with a block of 64 KiB, a signal's with one of 16 KiB, made with the thread. Past it a worker links blocks as usual, but where the thread holds a lock of the page heap, or on a signal's record, the slow path is a named fatal: it could only lock again. The link adds up the area depth under
  `stackGrown`, the area slow paths and the signal handlers, and refuses one that is past its block. *Refused:* areas off on these stacks (two versions of a function).
- **All calls count as able to move the stack, host and system calls too:** an object whose address goes to one lies in an area. *Refused:* rows that say which library function keeps an address. The price is one take per such call, against a call into the system.

### 2.6 A stack's top and size class
**One word, `span` = top + class. A top is a multiple of 2,048; the low 11 bits hold the class; size = 2,048 shifted by the class.** 256 MiB is class 17, exactly `stackReserveBytes` (268,435,456), so today's stacks fit the same word in K7. Low = top - size. 0 means no stack and replaces `greenStack` and `noStack`.
It is stored with release and read once with acquire. The pooled record at a stack's top goes; the link of a free stack lies in the word below its top, which is free then and touched anyway. The switch record's base, limit and low go in K9 with the TEB moves.
*Refused:* a table from address to stack (a lock or a search in a signal's handler); two words (torn, H8); the size in the stack (freed memory, H8).

### 2.7 The word for the running stack
| target | where | read | written by |
|---|---|---|---|
| x64 Linux | `fs:[8]`, the word past the context at `fs:[0]`; the main thread's block and the word pair at a new thread's stack top must have room for it (rt/linux.maxon:1189 keeps two words) | 1 instruction | the emitter of K1 |
| x64 Windows | a second slot of `TlsAlloc`, offset in `rt.tlsStackOffset`, refused past the 64 slots inside the TEB as the first is (b/entry.maxon:339-351) | 2 | the same |
| arm64 Linux, macOS | **x28**, `reserved` in b/targets.tsv; the switch no longer keeps x28 but writes it | 0 | the same |

- C code keeps x28 (AAPCS64), and P1's doors are the only way into it. A callback from C and a signal handler must set x28 themselves: C may hold anything in it then. rt.asyncPreempt's frame must not give back a stale x28: the thread that resumes loads the green record's.
- A thread the runtime did not make has 0 there on Windows and Linux and anything on arm64. Every entry from the system that can reach compiled code sets the word first; the link holds this by the list of intrinsic sections that call compiled code.
- *Refused:* limit or area top in thread words (a stop between two reads, R5); a register on x64.

### 2.8 Smaller points
- **Locks.** A growth may happen with any lock of the runtime held but the two of K3. So no code may take another lock while it holds one of those two. K3 writes that order down and its lock function checks it.
- **Memory counted.** Stack and area pages come from the page heap now and would show in `HeapStats` and in the scavenger's goal. They are counted apart, as Go's `stacks_inuse`. The sanitizer must know such a run is no box (rt/sanitize.maxon:371-375).
- **`thunk` and drop routines** recurse and get a head like compiled code, written as a step so that `requireRoutineSteps` holds (b/linker.maxon:195).

## 3. Who stays, who switches, who goes to the worker's stack

"Checked" = an ordinary function: head, areas, may grow. "followed" = I read the calls that matter; "part" = read in part; "no" = from probes.md or a comment only.

| function | today on | in P4 | read |
|---|---|---|---|
| **Hand-written, unchecked, on the green stack** | | | |
| `rt.stackSwitch`, `rt.greenStart`, `rt.stackWipe` | green | stays as code; greenStart calls `greenMain` with no address held | followed |
| `rt.hostCall`, `rt.onWorkerStack` | green, then worker | the same; also write the word | followed |
| `rt.moreStack`, `rt.moveStack`, `rt.areaMore`, `rt.areaLess` | - | green for a few steps, then worker | new |
| `rt.asyncPreempt`, `rt.returnPreempt` | green | **the only ones that switch**; set the word "stopped frame" | today's form followed; P2's **no** |
| drop, copy, thunk, table stubs (routines.maxon) | green | checked; tail jumps (:1219, 1655-1692, 1752, 1784) only shift words | part: calls read, not every body |
| the fatal stub, Windows' vectored handlers | failing stack | record of limit 0; then the door | part |
| **To the worker's stack** | | | |
| `stackGrown`, `areaGrown`, release of a stack | - | worker | new |
| `asyncPreempted`, `honourAsk`, `stopAsked`, `leaveForScheduler`, `switchStacks` for a stop | green | worker (P2) | followed; P2's way **no** |
| the same for `parkGreen`, `greenYield`, `exitBlocking` | green | checked; they pass no frame address | followed |
| `fatalTraceback`, `fatalTracebackAlone`, `dumpTraces`, `dumpAndExit` | failing or signal stack | worker, or the signal's record | part |
| `heapProfileSample`, `capturedStack`, `runningFrames` | green | worker | part |
| `takeCentral`, `giveCentral`, `trimCentral`, `newChunk`, `pageAlloc`, `chunkAlloc`, `pageFree`, `pageExtend`, `releasePass` under them | green | worker | followed to the locks; `trimCentral` part |
| `cloneChild` | worker (P1) | worker; its child leaves the area top of the shared record moved, which the caller's give puts right | followed |
| shrinking | - | worker by `rt.moveStack` | new |
| **Checked, though the design feared for them** | | | |
| `lookedPair`, `listPush`, `semQueue`, `greenSemAcquireUntil`, `startsAwaited`, `confirmStopped` | green | checked; the buffers lie in areas | followed (round 1, runtime.md); the rest of the 366 sites **no** |
| `alloc`, `free`, `allocFresh`, `growStack` of a class | green | checked; a growth inside them uses only the page heap and the stack caches, never `alloc` | followed |
| wiping entries of aes, sha, sha512, chacha | green | checked by the asked form | part |
| `stackFloor` | green | gone | followed |
| `takeFreeStack`, `putFreeStack` | scheduler | scheduler, and `stackGrown` on the worker | followed |
| **Never on a green stack** | | | |
| `preemptSignal`, `stopFinding`, `stopAtReturn`, `dumpSignalled`, `dumpGreenStack` | signal stack, or the monitor's | the same | followed; `dumpSignalled` part |
| scheduler loop, monitor, `workerMain` | thread's own | record of limit 0 | part |
| Windows' console handler | system's thread | calls no compiled code | followed |

K4's check called in K5b proves the rest: a site I did not follow becomes an area or fails the compile. It cannot pass in silence, except an address that comes from a record's word (section 6, R5).

## 4. Model, interpreter, sanitizer, coverage, the compiler by itself

| | breaks at | what is owed there |
|---|---|---|
| **Machine model.** It runs compiled functions by their IR and stands in for intrinsic code by its symbol (model/intrinsics.maxon) | K1 | the stand-ins of switch, thread start and entry write `fs:[8]` |
| | K5b | `displaced(base, slotDisp)` (model/machine.maxon:678) and `FrameLayout.stackBytes` (frames.maxon:152) read the table of homes; stand-ins for the area paths |
| | K6 | the routine step of the head; the model does not see a head of an IR function, so at a call it asks the section's check (kept or cut, its need) itself, or it would never grow |
| | K7 | a stand-in for `rt.moreStack` that moves real memory; frame words `baseWord` and `callSpWord` in the old range get the distance; `hasStopRoom` reads the span (stops.maxon:244). Harnesses: a growth, a stop in a growth; mutations: slot not patched, "moving" not looked at |
| | K9, K10 | bounds from the span; harness for a shrink against a ready |
| **Interpreter** | never | no byte stack. `maxCallDepth` is `stackReserveBytes / 256` (interp/vm.maxon:18): the constant stays, as the maximum |
| **Sanitizer** | K3 | its page takes go through the doors |
| | K5b | an address in an area block now lies in an arena of the page heap; the check must let it pass, and `sanitizeRunFreed` must not report it |
| **Coverage** | K6 | the head and tail have no counter and no source row of their own; a cut tail leaves no row |
| **Heap profile, HeapStats** | K2, K7 | the sample's callers; stack pages counted apart |
| **Debugger** (P3) | K5b, K6, K7 | locals in areas by the base's frame word; the prologue starts after the head; bounds from the span |
| **Byte identity C2 = C3** | none | the link's choice is a fixed order; compare after K5a, K5b, K6 |

**The compiler by itself.** C1 is made by the seed and runs on the seed's runtime, with today's stacks, to the end: it is always the way back. `maxon-bin/.maxon/maxon`, which C1 builds, is the first that runs P4's code:
1. K5b: the compiler takes areas. Order: `fib`; `tests/run`'s small cases; `selftest`; it builds `maxon-bin/`, and the image is that of C1. Any difference stops the line.
2. K6: the same with heads (limit 0). Text size is read here.
3. K7: the same with the variable set to every 1,000th check (every check would take hours for a self build [calc]: about 10^9 checks, at least a microsecond a move).
4. K9: first run on its own small stacks, in the same order, first with `MAXON_MAX_PROCS=1`, then all processors, then with the variable. Keep the compiler of K8 in `temp/<task>/`: it builds the next try when the new one fails.

## 5. The move mode
- **Name: `MAXON_MOVE_STACKS`**, constant `moveStacksVariable`, a `variable` row of b/abi.tsv beside `MAXON_PREEMPT` (abi.tsv:2624-2638) for `runtime`. **Value: a count n**, move at every nth check of a thread; 1 is Go's `stackForceMove`. Anything else is a fatal that names the variable, as `MAXON_PREEMPT` has. Read once by the main thread before the first green thread; also where there is no scheduler, for the areas' half.
  *Refused:* a build switch (a second runtime, and the code tested is then not the code shipped); on and off alone (the self build could not run under it); "stack check" or "GC" in the name.
- **What it does.** The limit is the top of the address space, so each kept check is slow. With n > 1 the slow path counts and moves each nth. The new stack is a mapping of its own of the same class; the old one is filled with one byte and protected, and a ring of the last 64 stays protected before it is unmapped (a fresh mapping per move for ever would meet `vm.max_map_count`). Each area take goes to
  the slow path, and a give fills what it gives back. Stacks in the ring go by the look at the freeze.
- **What it does not show:** calls whose check the link cut. So an executable for this mode is linked with every head kept, by a hidden link option used by the tests and lanes; the same lanes also run normal executables.
- **Exists from:** areas' half K5b, whole K7. From then on each later commit runs: its own cases; acceptance 3, 5, 6, 8; `green-*.maxon`; `specs/async-*.md` with the variable at 1. Every gate runs that small set; the nightly runs the specs that use green threads and all of `tests/runtime`.
- **Fuzz lanes.** Two rows in tools/fuzzshards/lanes.tsv flags, not two new lanes: `concurrent` and `stacks` get `--move-stacks=<n>`, which puts the variable in the child's environment, by the way `stacks` sets `MAXON_MAX_PROCS` today (driver/fuzzstacks.maxon:89-92, `executedGenerated`). Every fourth seed runs so, by the seed's number, so a failure is reproduced from the seed alone. `concurrent` has no nightly row today (its cell
  nightly-hosts is `-`) and gets one. A lane reports a protected address apart from a wrong answer.
- **x64 and arm64.** The nightly runs a job per row of the targets table with the role `nightly-fuzz` (nightly-fuzz.yml:77), and all four targets have it (tools/scripts/targets/targets.tsv:2-5), arm64 Linux on a native runner. In development arm64 runs natively only on the arm64 runner; qemu serves for the first run, not for races.

## 6. What could stop P4, worst first

| | risk | cheapest probe, before |
|---|---|---|
| R1 | **Windows' exception dispatch on a stack outside the TEB's bounds**, with 4,096 bytes of room and no guard: does the vectored handler run, and does an APC fit? Go relies on it, but Maxon's fatal door, `rt.lastFault` and debugger do more there | before K9, best now: in P1's tree on a real Windows, a hand-made 8 KiB stack in a committed block, TEB bounds of the worker, one nil read, one overflow, 10,000 special user APCs; look at a filled zone below. An hour. If it fails, the bounds must move with the stack as today, at six moves a switch |
| R2 | **Text past +6%**, likely on Windows (2.4) | with `proto`: change the head to the record form, print the size with the 16,682 heads counted out; the same count for Windows' form. Half a day, no run needed. Before K5a |
| R3 | **E5001 refuses programs that compile today**: x28 on arm64 (one register of the pool), the area's base on both | x28 first: one word in targets.tsv, then compile `maxon-bin/`, `stdlib/`, `bench/` and the spec files that pin loops for arm64 and list new E5001; count spills and text. An hour. Before K1. The base: the same in K5b with the rule of 2.2 |
| R4 | **The allocator's slow path through a door** costs time in the self compile (about 4 ns a door under wine, stack-notes/p1-run.md) or the lock order of 2.8 does not hold | build K3 first; self compile and binary-trees, interleaved with P1; a run of the runtime cases with the lock function's check on |
| R5 | **An address into the stack that comes from a loaded word**, which no check sees: readers of sp, fp and bounds in records | a list by search of every reader of the record's and the switch record's fields, made a unit test over the runtime's source (allowed functions by name). Half a day, with K2 |
| R6 | **P2 does not free the green stack of compiled code** under a stop, or its resume holds a green address on the worker's stack | read P2's landing before K7; a case that moves the stack right after a resume on another worker |
| R7 | **Areas are slower when real**: cache lines, zeroing, the base spilled in loops. The probe left the objects where they were | K5b's own figure: 12 programs of allbench.sh and the self compile against K4. If a program loses more than 5%, look at its base in loops before the block sizes |
| R8 | **A thread with no processor or no context** meets the slow path (bracket, handlers, foreign threads, the start) | K1's test that every entry from the system sets the word; a unit test that lists the intrinsic sections which call compiled code |
| R9 | **The model cannot follow a move** without a second look at its frames | read model/frames.maxon and memory.maxon for host copies of addresses; two hours, during K5b |
| R10 | **The link gets slower** by the walk | K5a times it on the compiler's link; it runs once after the last mark |

**Assumed, not read:** P2's and P3's results; macOS's use of x28 at a callback; that the kernel leaves `fs:[8]` alone; `rt.moveStack` with a pinned thread; every routine body; most raw sites of `runtime/`.
