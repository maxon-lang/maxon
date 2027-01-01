---
title: Register Allocation
description: SSA-based spilling, colouring, verification and SSA destruction on x64 and arm64.
sidebar:
  order: 3
---

x64 and arm64 share an SSA-based register allocator in `maxon-bin/backend/` with no live intervals and no
explicit interference graph. All allocator passes live under `maxon-bin/backend/` (`liveness.maxon`,
`pressure.maxon`, `spill.maxon`, `regalloc.maxon`, `ssa_destruction.maxon`, `colour_check.maxon`,
`branches.maxon`, `isel.maxon`, `mir.maxon`, `emit_clock.maxon`, `targets.tsv`).

## Pipeline

Compilation parallelizes per module through the driver's `Station` task graph (`maxon-bin/driver/executor.maxon`,
`tasks.maxon` calling `backend.emitModule`). Within a module, `emitModule` (`maxon-bin/backend/isel.maxon`)
lowers functions sequentially while reusing one `Allocator` (`Spiller` + `Colourer`).

For each function, `selectFunction` (`maxon-bin/backend/isel.maxon`) runs:

1. Instruction selection (`x64.rules` / `arm64.rules`), `legalizeClasses`, `vexify` (when AVX2 is used), and
   dead machine-instruction removal (`sel.dead.remove`).
2. `sel.allocator.allocate` (`maxon-bin/backend/regalloc.maxon`):
   - **Spilling (`spillFunction`, `maxon-bin/backend/spill.maxon`):** `prepareBlocks` (RPO, splits critical
     edges and multi-successor edges with arguments, inserts loop preheaders, computes loop depths and cold
     blocks in `liveness.maxon`) -> `paramsToMemory` -> `loopTier` -> `sweepRounds` (`constants`, `calls`,
     `lengthened` when `fn.lengthened` is non-empty, `stacked` and `round`) -> `E5001` hot-loop check (`refuseHotLoops`,
     when `rule != HotLoops.spill`) -> `sweepRounds(all)` (when unrefused and `rule` asks for more than the
     verdict, which `HotLoops.test` and `HotLoops.trace` do not) -> sets `fn.spillSlots`.
   - **Pressure verification (`--verify-ir`):** `verifyPressureUnder` (`maxon-bin/backend/pressure.maxon`).
   - **Colouring (`colourFunction`, `maxon-bin/backend/regalloc.maxon`):** `s.analyze` -> `c.start` ->
     `c.findHints` -> `c.survey` -> `c.sweepBlock` in RPO -> `c.rewrite` (physical rewrite + parallel-copy
     SSA destruction via `sequenceCopies` in `ssa_destruction.maxon`).
   - **Colouring verification (`--verify-ir`):** `checkColouring` (`maxon-bin/backend/colour_check.maxon`),
     which symbolically simulates the coloured function against the original.
3. Block layout (`BlockLayout` in `maxon-bin/backend/branches.maxon`: jump-chain folding, exit/cold placement,
   fallthrough elision) and encoding (`encode_x64.maxon` / `encode_arm64.maxon`).

Phase timings are recorded under `EmitPhase` (`selection`, `blocks`, `graph`, `liveness`, `pressure`,
`spilling`, `colouring`, `rewrite`, `verification`, `encoding` in `maxon-bin/backend/emit_clock.maxon`) and
printed by `--timings`.

## Register files and calling conventions

Register pools and calling conventions are defined in `maxon-bin/backend/targets.tsv` (and generated into
`regs_x64_gen.maxon`, `regs_arm64_gen.maxon`, `machine_gen.maxon`). GPR and float/vector registers share one
`RegMask` bitmask masked by `RegClass` (`gpr`, `xmm`).

| Role | x64 | arm64 |
| --- | --- | --- |
| Allocatable GPRs | 14 (`rax, rcx, rdx, rsi, rdi, r8..r11` caller-saved; `rbx, r12..r15` callee-saved) | 24 (`x0..x14` caller-saved; `x19..x27` callee-saved) |
| Allocatable float/vector | 16 (`xmm0..xmm5` caller-saved; `xmm6..xmm15` callee-saved) | 32 (`d0..d7, d16..d31` caller-saved; `d8..d15` callee-saved) |
| Never allocated | `rsp`, `rbp` | `x15`, `x16`, `x17`, `x18`, `x28`, `x29`, `x30`, `sp` |
| Internal integer args | `rcx, rdx, rax, r9, rsi, rdi` | `x0..x7` |
| Internal float args | `xmm0..xmm5` | `d0..d7` |
| Result / float result / second result / error flag | `r8` / `xmm0` / `r9` / `r10` | `x0` / `d0` / `x1` / `x9` |

The internal calling convention is identical across OSes for each ISA; host calls use Win64 on Windows,
System V on Linux x64, AAPCS64 on Linux arm64, Apple's AAPCS64 (variadic arguments on the stack) on macOS
arm64, and Linux syscall conventions (`rax` on x64, `x8` on arm64) for kernel calls
(`maxon-bin/backend/targets.tsv`).

## Invariants and the `E5001` contract

- **Rule 1 (SSA dominance-closed live ranges).** Spilling keeps the program in SSA: each reload defines a
  fresh virtual register dominating its uses, so the interference graph remains chordal.
- **Rule 2 (Loop-free reload placement).** A store is placed once after the definition; reloads are hoisted to
  the preheader of enclosing loops containing neither cut nor definition, so values idle across a loop add no
  spill traffic inside the loop body.
- **Rule 3 (`E5001` hot-loop refusal).** `E5001` (`ErrRegisterPressure`, `maxon-bin/diag/codes.tsv`) is
  decided for each loop and register class: a hot loop is refused only where its own code is over the target's
  full pool of the class in the optimized form and in the source form (the rule, and the origins that tell one
  loop's code in the two forms, are in `docs/COMPILER.md`, "E5001 and the optimizations"). A point counts only where
  the program does work (`isProgramWork`): spilling's stores, reloads, restores and values read again from their places, copies, constants, unconditional
  jumps and coverage counters only keep or pass on values, which count where an instruction of the program needs them.
  `refuseHotLoops` (`maxon-bin/backend/pressure.maxon`) makes one `PressureRefusal` per loop nest and class, reported at
  the function's declaration: the message asks for at least as many values to be removed as there are registers over at
  the worst point, which is seldom more than would do, and more may be asked once it is compiled again (see
  "Liveness, spilling and E5001" in `docs/COMPILER.md`). Where a hot loop of the optimized IR is over, `selectOrRefuse`
  (`isel.maxon`) selects it once more with each instruction's origin (`HotLoops.trace`) and tests the source form, giving it the source
  blocks of the code that was over (`HotLoops.test`), so that it judges the loops that hold that code and no other;
  where it refuses none, the optimized function is spilled as any other code. A function with the checks of `--sanitize` is
  traced without them (`SourceForms.uncheckedOf`), so the registers they take refuse nothing.
  A value that the program did not hold in a register is not part of the working set either: at a point of a hot block
  over its pool, `Relief.lengthened` splits each value that a pass moved out of a loop, kept for a later computation
  merged into it, or holds in a register only because a call gives it back there (`IrFunction.lengthened`).
  A value that only waits to be stored as a stacked argument is not part of the working set: at a point of a hot
  block over its pool, `Relief.stacked` splits each value defined inside the loop whose every hot use still ahead,
  one that a path from the point reaches with no edge back, puts it in an argument that the call's convention
  passes on the stack (`stackedArgumentOf` in `machine.maxon`), storing it after its definition and reloading it
  for that push or store: right before it, or in the preheader of an inner loop that holds the push but not the
  definition. The arguments that go in registers do count. So on x64 a loop that carries ten floats across a call with seven or more float
  arguments is refused, one xmm register over whatever the number of arguments: the call keeps ten registers,
  six arguments go in the other six, and the value that the next is pushed from needs one more.
  Nor is a value that goes round a hot loop in memory anyway: `Relief.round` splits, at a point still over its pool, a
  value that every hot path stores before reading it, or a parameter still unread that every hot edge of the loop
  reloads for it (`maxon-bin/backend/backedge.maxon`). A call or an inner loop has it in memory; only the back edge would hold it in
  a register.
  Nor is a register that holds the base of the stack's area (`MKind.areaBase`), which spilling drops and reads again from
  the frame.

## Liveness, spilling and rematerialization

`Liveness` (`maxon-bin/backend/liveness.maxon`) walks backward from uses to definitions with no fixpoint
(`compute`) and updates incrementally across spill rounds (`recompute` over `moved` + `touched`).

`spillFunction` (`maxon-bin/backend/spill.maxon`) runs up to eight ordered stages (`loopTier`, `Relief.constants`,
`Relief.calls`, `Relief.lengthened` when `fn.lengthened` is non-empty, `Relief.stacked`, `Relief.round`, `refuseHotLoops` when
`rule != HotLoops.spill`, and `Relief.all` when unrefused and the verdict alone is not asked) with dirty-block
skipping and a safety cap `roundLimit(fn) = fn.blocks.count() + 64`. Victims are ranked by tier
(`tierConstant`, `tierStored`, `tierPlain`, `tierHotInLoop`), breaking ties by farthest next use.

Constants matching the generated `rematerializable(form)` table (`isRematerializable` in `machine.maxon`,
e.g. `MovRegImm32`, `MovRegImm32Signed`, `MovRegImm64` on x64 and arm64 immediate forms) are rematerialized
instead of spilled, and cold blocks are bracketed with `spill`/`restore` during spilling.

After the last split `rereadPlaces` (`maxon-bin/backend/reread.maxon`) turns the reloads of a value into copies of the load that made it
(`MKind.reread`) and deletes its store. The value has a mark in `MirFunction.rereads`, which says that its place holds it still at every
use, its load is of a form of the generated `rereadable(form)` table, and at every reload the registers that the load reads are in
registers, or the one that is not can be read again first, which one reload of a value may need. The innermost loop of each reload holds
the store too, so that the store that goes ran at least as often. It is all of a value's reloads or none, and no mark changes which
value leaves its register. See "Liveness, spilling and E5001" in `docs/COMPILER.md`.

Spill slot sizes (`maxon-bin/backend/mir.maxon`): 1 word (8 bytes) for GPRs, 2 words (16 bytes, even-aligned)
for 128-bit `xmm`, and 4 words (32 bytes, even-aligned) for 256-bit wide `ymm`.

## Colouring, two-address reuse and SSA destruction

`Colourer.choose` (`maxon-bin/backend/regalloc.maxon`) picks a register in four steps: fixed hint -> coloured
partner's register -> uncoloured partner's fixed hint -> lowest free caller-saved register avoiding
`contested` partners. For two-address forms where `reuses(x)` (`maxon-bin/backend/machine.maxon`) holds,
`Colourer.colourReuse` reuses the first input's register (or swaps operands on commutative forms, recording
the swap in `Colourer.commuted`).

When all allowed registers for a value are occupied during `sweepBlock`, `Colourer.repair` resolves the
conflict via augmenting-path BFS over values dying in the block, moving each along the path with a copy
before the instruction and opening a temporary window (`winValue` / `winReg`).

`Colourer.rewrite` and `sequenceCopies` (`maxon-bin/backend/ssa_destruction.maxon`) lower parallel copies at
block edges, breaking cycles with a spare register (caller-saved first) or a 3-XOR exchange (`exchangeForm`,
including 256-bit `VxorpsYmmRegRegReg` when `fn.holdsWide`).

## Verification and tests

- `--verify-ir` enables `verifyPressureUnder` (post-spill) and `checkColouring` (post-colouring).
- `--timings` prints per-`EmitPhase` durations; `--emit-ir` and MCP `dump_ir` print the mid-level IR.
- Backend unit tests live in `maxon-bin/backend/` (`colour.maxtest`, `spill.maxtest`, `layout.maxtest`,
  `codegen.maxtest`, `golden.maxtest`, `arm64.maxtest`, `vector256.maxtest`) alongside the register specs in
  `specs/` (`register-*.md`, `regalloc.md`, `cold-call-spilling.md`, `float-register-pressure.md`,
  `generic-hash-table-regalloc.md`, `wide-spill-frames.md`, `two-address-regression.md`).
