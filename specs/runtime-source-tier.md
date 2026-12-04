---
feature: runtime-source-tier
status: stable
keywords: [runtime, raw-intrinsics, compiler-internals, source-tier, reserved-identifier]
category: diagnostics
---

# The Runtime Source Tier

## Documentation

A `runtime/` directory sits at the checkout root beside `stdlib/`, and its `.maxon` files are a
PRIVILEGED SOURCE TIER. They load as ordinary sources — parsed, type-checked and lowered like any
other file — but the rules that hold the reserved space shut for user code are lifted inside that
cone, and two rules that hold nowhere else are imposed on it.

The tier exists so that the runtime the compiler emits into every program becomes INPUT the compiler
READS FROM THE TREE rather than compiler code that BUILDS IR. A runtime written as IR-building code
lives inside the compiler, so changing it needs the two self-compiles that `maxon-bin/AGENTS.md`
spells out: the first build fixes the emitter, the second gives the compiler its own new runtime. A
runtime written as SOURCE the compiler reads is just another input — the compiler that reads it is
already correct — so a runtime change needs ONE self-compile, and the runtime becomes readable,
formattable and diffable as Maxon instead of as string-valued IR.

The privileges are what a runtime needs and nothing else:

- **It may DECLARE a `__`-prefixed name.** The reserved prefix is the runtime's own name space, so the
  E2051 reservation that stops user code from declaring into it is lifted across the whole cone.
  ⚠ One tier entry wears no prefix and cannot take one, because its name is a FRAME a backtrace prints:
  `maxon_force_segfault` (`specs/safety.md`). It is reserved by NAME in the free-function name space under
  the same E2051, and that reservation is what keeps a second free function of it from making the name
  contested across directories and renaming the tier's own symbol.
- **It may CALL a `__Raw.*` intrinsic.** `__Raw` is the closed table of raw machine and OS operations
  — the floor a runtime is written on top of, and the one surface below which there is no Maxon.

⭐ **THE BODIES ARE COMPILED, AND THE CASE THAT SAYS SO IS `builtins-clock.md`'s.** Every test below
stops at the parser: each asserts what the tier ADMITS or REFUSES, and every one would still pass if the
compiler threw the body away immediately afterwards. What proves otherwise is a REAL family — the wall
clock, `runtime/Clock.maxon`'s `__clock_now_unix_s` — reached from a user program through
`WallClock.nowUnixSeconds()`, whose body is the `__Builtins.currentUnixTimeSeconds()` intrinsic, and pinned
there under a ```RequiredFunctions block. No source file
outside the tier may CALL a runtime entry, so a call the compiler emits is the only root a program can
deliberately reach one through, and a family that has one is the only honest way to watch the far end.

⛔ **THE PROTECTION TAKES TWO REFUSALS, BECAUSE A NAME CAN BE REACHED THROUGH TWO DOORS.** A user file
CALLING a runtime entry earns E3004 and one NAMING it in value position — `let f = __parallel_boundary`,
which would otherwise resolve to the tier's declaration and reach it through a synthesized `__fnref_` thunk
— earns E3155. Both are conjoined with the same tier test, so the property is *"no source file outside the
tier may CALL or NAME a runtime entry"* rather than a rule about call syntax.

The restrictions are what a runtime cannot have:

- **No managed value may be admitted.** The reference-counting pass emits calls into the very runtime
  this tier DEFINES, so a managed local here is a runtime function that calls itself into existence.
  The rule is asked of the TYPE a runtime file spells — a field, a return, a parameter, a cast target —
  and of every VALUE the file builds, whatever names it or leaves it unnamed. Asking it of the value is
  what reaches a `for` element, a caught error, a `match` payload and a temporary no binding form sees; a
  CAPTURING closure is asked separately, because its heap is an environment block rather than the type of
  any value. A non-capturing closure, and a caught error whose enum owns nothing, are both admitted.
- **Nothing wider than an unmarked declaration.** `runtime/` is loaded into every program, so a declaration
  visible outside the tier contests names with the programs it is linked into, and the compiler compiling
  itself is one of them. An unmarked declaration is the widest visibility the tier's own file-to-file sharing
  needs.

⛔⛔ **AND ONE RESTRICTION IS NOT A RULE OF THE TIER AT ALL BUT A PROPERTY OF WHAT A BUILDER CAN DO THAT
SOURCE CANNOT — AND IT IS THE BOUNDARY: A FAMILY'S BODIES CAN BE TIER SOURCE IFF THE BUILDER THAT EMITS THEM
IS A CONSTANT FUNCTION OF `RuntimeUsage`.** A builder can emit a lock acquire only where the program has a
second thread, or a per-P TLS read only where there are processors to shard by. Tier source is compiled once
and reads no usage record, so such a body would have to spell every arm unconditionally — which is a
different body, not a harder one.

⚠ **A LITERAL A BUILDER'S CALLER PASSES IS NOT SUCH AN ARGUMENT.** `zeroed` never reaches `RuntimeUsage`:
`SlabRuntime.installSlabRuntime` passes a literal to each of the two allocation doors, and an argument
that is fixed per ENTRY POINT is one tier source spells as a `bool` parameter on one helper. That is a cost.
⚠ **AND A TARGET FACT IS THE SAME KIND OF BLOCKER.** The allocator reads no usage bit — its sharding and
its traffic columns are in every heap program, gated at run time by the scheduler word in its state head —
but the walk to "which processor am I" is a `tlsSlotLoad` on four lanes and a constant on wasm
(`TargetFacilities.machineModel`), and tier source is compiled once for every lane.

⇒ **A FAMILY'S PARTITION IS DECIDED BY ITS BUILD-TIME ARGUMENTS BEFORE ITS CALL GRAPH IS EVEN CONSULTED, AND
THE SECOND-SPELLING TEST IS ASKED AFTER BOTH.** Most of the object layer's entry points are blocked by the
machine model; two more by the second-spelling rule (`__slab_rounded_size` and `__slab_span_destroy` each
share a walk with a body that stays); and the ones that moved take neither.

## Tests

<!-- test: runtime-file-may-declare-a-reserved-name -->
**P1 — THE DECLARATION PRIVILEGE, WIDENED FROM TWO NAMED FILES TO A CONE.** Before the tier, exactly
one file could declare into the reserved space (`<stdlibDir>/Builtins.maxon`, by IDENTITY — see
`reserved-double-underscore.md`, which pins both halves of that exemption). The tier is the same
permission keyed on a DIRECTORY instead of on a file name, and this is the positive control on it:
the declaration compiles rather than raising E2051.

`main` deliberately does not call `__probe_answer`. What is under test is the DECLARATION door, and a
call would drag the call door (case two) into the same case; two doors pinned by one case is a case
that cannot say which one moved.
```maxon
// --- runtime-file: Probe.maxon
function __probe_answer() returns ExitCode
	return 7
end '__probe_answer'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-call-a-raw-intrinsic -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**P2 — THE CALL PRIVILEGE, AND IT IS A SEPARATE DOOR FROM P1.** Declaring a `__` name and CALLING one
are decided at different sites (`Parser.requireUnreservedName` and
`Parser.requireCalleeIsNotReservedName`), which is exactly the asymmetry the older stdlib exemption
shipped with: the declaration door opened first and the call door stayed shut, so the one file that
could declare `__int_fromString` could not then call it.

`__Raw.osTickCountMs` is the intrinsic under the privilege here and it takes no argument, so nothing
about the case turns on argument lowering.
```maxon
// --- runtime-file: Probe.maxon
function probeTicks() returns MachineWord
	return __Raw.osTickCountMs()
end 'probeTicks'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-keep-its-own-frame -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**⭐⭐ A RUNTIME BODY WHOSE CONTRACT IS THE CALL ITSELF, AND THE ROW THAT SAYS SO.** Nearly every `__Raw`
row is an operation; `ownFrame` is one of the two that are INSTRUCTIONS TO THE COMPILER (its opposite,
`splicedAtEverySite`, is the case below), and each earns that exception by stating something a runtime body
cannot otherwise say at all. A tier body flows through the ordinary pipeline, so `InlineLeaves` splices a
small one into each of its call sites and dead-function elimination then drops it — which is correct for a
body that computes an answer and destroys a body whose whole product is a FRAME: a checkpoint a profile
attaches to, a stack-walk entry a backtrace prints.

⚠ It appends no Std op and costs no instruction. What it does is set a fact about the enclosing function
(`IrFunction.keepsItsOwnFrame`), which `InlineLeaves.functionShape` refuses to splice for the reason it
already refuses a green-thread stack guard: the frame is load-bearing.

Under test here is the DECLARATION door alone — that the row exists and a runtime file may spell it. That
the frame then survives is measured where a compiler-emitted call reaches one, in
`builtins-parallel-boundary.md`.
```maxon
// --- runtime-file: Probe.maxon
function __probe_marked()
	__Raw.ownFrame()
end '__probe_marked'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-ask-to-be-spliced-at-every-site -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**⭐⭐ `ownFrame`'s OPPOSITE, AND THE SECOND DIRECTIVE.** `splicedAtEverySite` says this body has no frame
worth keeping: the inliner must splice it into every one of its call sites whatever its size. It is what
lets a family a BUILDER would emit inline live in `runtime/` source instead — a builder splices its
code at each site, and a tier body reached by a call pays the frame, the argument moves and the `ret` a
builder never pays.

⚠ It appends no Std op either. What it does is set a fact about the enclosing function
(`IrFunction.mustBeSplicedAtEverySite`), which waives the inliner's COST rules — the op budget, the
called-once pressure budget, the inline-frame-record rule — and no correctness rule at all. A body a
correctness rule then refuses ends the compile rather than quietly becoming a call again.

Under test here is the DECLARATION door alone — that the row exists and a runtime file may spell it. That
the body is then actually spliced past the budget is measured in `inline-leaves.md`.
```maxon
// --- runtime-file: Probe.maxon
function __probe_spliced(seed MachineWord) returns MachineWord
	__Raw.splicedAtEverySite()
	return seed + 1
end '__probe_spliced'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-runtime-body-may-not-both-keep-and-disclaim-its-frame -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
<!-- positions: moved -->
⛔⛔ **THE TWO DIRECTIVES CONTRADICT EACH OTHER, AND THE CONTRADICTION IS REFUSED AT THE DECLARATION THAT
MAKES IT.** `ownFrame` says the frame IS this body's product and nothing may splice the body away;
`splicedAtEverySite` says the body has no frame worth keeping and must exist at no call site. There is no
body both can be true of.

⚠ **RESOLVING IT BY PRECEDENCE IS THE ANSWER THAT MUST NOT BE GIVEN.** Whichever row won, the compiler
would answer one of the two questions the author asked and say nothing at all about the other — and the
row that lost is the one whose whole point is that it cannot lose silently. The position is the SECOND
directive, which is the one that has to go.
```maxon
// --- runtime-file: Probe.maxon
function __probe_contradictory(seed MachineWord) returns MachineWord
	__Raw.ownFrame()
	__Raw.splicedAtEverySite()
	return seed + 1
end '__probe_contradictory'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3157: <fragment>:5:8: a runtime body may not spell both '__Raw.ownFrame()' and '__Raw.splicedAtEverySite()': the first says this function's frame is its product and nothing may splice the body away, the second that it has none worth keeping and the inliner must splice it into every call site
```

<!-- test: error.an-exit-code-naming-no-runtime-abort-is-refused -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
<!-- positions: moved -->
⛔⛔ **AN EXIT THE TIER TAKES IS ONE THE COMPILER CAN NAME.** `osExit` ends the process after writing the
abort's message, and the message belongs to a `RuntimeAbort` case. A code no case carries has no message to
write, so the process would end silently — the exact defect the row exists to remove — and the refusal is
at the call that spells it.
```maxon
// --- runtime-file: Probe.maxon
function __probe_unnamed_abort() returns MachineWord
	__Raw.osExit(1000)
	return 0
end '__probe_unnamed_abort'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:4:8: '__Raw.osExit' requires the exit code of a RuntimeAbort case, but its argument is 1000
```

<!-- test: error.a-computed-exit-code-is-refused -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
<!-- positions: moved -->
⛔⛔ **THE CODE IS A COMPILE-TIME CONSTANT, BECAUSE THE MESSAGE IS CHOSEN AT COMPILE TIME.** A computed code
would leave the compiler no `RuntimeAbort` case to take a message from.
```maxon
// --- runtime-file: Probe.maxon
function __probe_computed_abort(code MachineWord) returns MachineWord
	__Raw.osExit(code)
	return 0
end '__probe_computed_abort'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:4:8: '__Raw.osExit' requires a compile-time integer constant, but its argument is MachineWord
```

<!-- test: runtime-file-may-ask-the-machine-for-its-cpu-count -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**AN OS ROW WHOSE FACILITY ONLY SOME LANES PROVIDE.** `osCpuCount` is the raw floor's spelling of the one
question `__cpu_count` exists to answer, and it is the row that carries `HostFacility.cpuCount` — so a lane
without the read has nothing to lower it onto.

⚠ The probe is uncalled, so dead-function elimination drops the body before instruction selection and the
case runs on every lane. What is under test is the TABLE: the row exists, the tier may spell it, and its
result is a machine word.
```maxon
// --- runtime-file: Probe.maxon
function probeCpuCount() returns MachineWord
	return __Raw.osCpuCount()
end 'probeCpuCount'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-read-a-compiler-owned-global -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐⭐ **A `.data` WORD THE COMPILER LAID OUT, ADDRESSED BY A ROW AND READ BY ANOTHER.** A runtime body that
answers a scheduler counter needs the word's ADDRESS, and an address is not something the tier can compute:
the label is minted by the compiler and resolved by the linker. So each readable word is its own row,
answering an address, and the existing `loadWord` row turns that address into the value — the same two-step
`__Raw.scratch` and `loadWord` already make over a frame slot.

⛔ **WHICH WORDS ARE READABLE IS THE TABLE'S QUESTION AND NOT THE `.data` SECTION'S.** Every global the
emitted runtime lays out would otherwise be in reach of a tier body by NAME, which is a wider privilege than
anything else on this floor and wider than any family needs. A row per readable word keeps the roster closed
by construction: an address row that does not exist cannot be spelled, and the lowering's exhaustive match
means a row that exists names a LABEL. That the label is LAID OUT is a separate argument the family owes:
the `.data` slot is laid out where a surviving body names it, and the call site the compiler emits for the
`__Builtins` spelling is the edge dead function elimination keeps the body alive for.

⚠ **THAT LAST ARGUMENT IS THE CPU-PARALLEL QUERIES' AND NOT EVERY FAMILY'S.** The slab arena's two words
(`slabArenaListAddr`, `slabArenaMapL1Addr`) are read by tier bodies whose callers are `StdOp.call` sites an
INSTALLER mints, so there is no call site in any Maxon body to set a bit from. Their slot rides no bit at
all: each is `DataReach.walked` and is laid out exactly where a SURVIVING arena body names it, which is a
fact about the emitted module rather than about the usage record. What makes that sound is that the only
minter of a call into the family — `SlabRuntime.installSlabRuntime` — returns before emitting anything
unless `usesHeap`, so a program that cannot allocate keeps neither the bodies nor the words.
⇒ **a family whose entry points the compiler reaches by minting a call cannot be gated by a DISCOVERED
bit, and owes an argument of its own — not this paragraph's coincidence.**
```maxon
// --- runtime-file: Probe.maxon
function probeProcessorCount() returns MachineWord
	return __Raw.loadWord(__Raw.schedNumProcsAddr(), offset: 0)
end 'probeProcessorCount'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-ask-the-os-for-its-process-id -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**AN OS ROW WHOSE ANSWER IS AN IDENTITY THE KERNEL ALREADY HOLDS.** `osGetPid` is the raw floor's spelling
of the read behind `__proc_pid`, and it carries `HostFacility.processInfo` — so a lane without the read has
nothing to lower it onto.

⚠ The probe is uncalled, so dead-function elimination drops the body before instruction selection and the
case runs on every lane. What is under test is the TABLE: the row exists, the tier may spell it, and its
result is a machine word.
```maxon
// --- runtime-file: Probe.maxon
function probePid() returns MachineWord
	return __Raw.osGetPid()
end 'probePid'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-enter-background-priority -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐ **THE ONE OS ROW ON THIS FLOOR THAT CHANGES THE PROCESS RATHER THAN REPORTING ON IT**, and it still
answers a machine word: the op sets the priority and then READS IT BACK, so what a tier body receives is a
second reading rather than an echo of the value written (`StdOp.osEnterBackgroundPriority`). Its facility is
`HostFacility.processPriority`, which is its own row and not `processInfo`'s — a lane can serve the identity
reads long before it can serve this write.

⚠ The probe is uncalled, so nothing here changes the priority of the process running the suite: the body is
dropped before instruction selection. What is under test is the TABLE.
```maxon
// --- runtime-file: Probe.maxon
function probeBackgroundPriority() returns MachineWord
	return __Raw.osEnterBackgroundPriority()
end 'probeBackgroundPriority'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-address-a-single-byte -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**THE WORD ROWS HAVE A BYTE-WIDE TWIN, AND A BYTE IS NOT A NARROW WORD.** `loadWord`/`storeWord` move
the machine's own unit; an allocator's bitmaps, headers and poison bytes are addressed one byte at a
time, and a tier body cannot get at one by masking — a `storeWord` of a masked value writes the seven
neighbours too. So the floor carries `loadByte`/`storeByte`, which lower to the same `loadIndirect`
/`storeIndirect` the word rows do under `StdType.u8`.

The probe reaches a byte through the frame address `__Raw.scratch` answers, which is the only address
a tier body can obtain without asking the OS for one.

⚠ The probe is uncalled, so dead-function elimination drops the body before instruction selection and
the case runs on every lane. What is under test is the TABLE: the two rows exist, the tier may spell
them, and a load answers a machine word while a store answers nothing.
```maxon
// --- runtime-file: Probe.maxon
let ProbeScratchBytes = 8

let ProbeByte = 255 as MachineWord

function probeBytes() returns MachineWord
	let addr = __Raw.scratch(ProbeScratchBytes)
	__Raw.storeByte(addr, offset: 0, value: ProbeByte)
	return __Raw.loadByte(addr, offset: 0)
end 'probeBytes'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-update-a-word-atomically -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐⭐ **THE TWO ATOMICS, AND THEY ANSWER IN OPPOSITE CONVENTIONS ON PURPOSE.** `atomicAddWord` answers the
PRIOR value, which is what both ISAs' read-modify-write instructions leave behind and what a caller
wanting the new one recovers with a single add; `atomicCas` answers 1 on success and 0 on failure, which
is what both ISAs leave in their flags and what every compare-and-swap loop tests. A caller written for
one convention against an op implementing the other loops for ever on a legitimately failing swap, so the
two rows are read here together.

⛔ **NEITHER TAKES AN OFFSET, AND THAT IS THE STD OPS' RULE RATHER THAN AN OMISSION** — an atomic names
ONE word and nothing else, so a caller addressing a field computes `addr + k` itself. That is why their
shapes are `twoWords` and `threeWords` where the byte and word accessors carry a constant displacement.

⚠ The probe is uncalled, so dead-function elimination drops the body before instruction selection and the
case runs on every lane. What is under test is the TABLE.
```maxon
// --- runtime-file: Probe.maxon
let ProbeAtomicBytes = 8

let ProbeDelta = 1 as MachineWord

let ProbeExpected = 0 as MachineWord

let ProbeReplacement = 7 as MachineWord

function probeAtomics() returns MachineWord
	let addr = __Raw.scratch(ProbeAtomicBytes)
	let prior = __Raw.atomicAddWord(addr, delta: ProbeDelta)
	let swapped = __Raw.atomicCas(addr, expected: ProbeExpected, replacement: ProbeReplacement)
	return prior + swapped
end 'probeAtomics'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-fill-a-range-with-one-byte -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐ **THE FILL IS A ROW BECAUSE THE THING IT BECOMES IS A SIZE LADDER, AND A TIER BODY CANNOT WRITE ONE.**
Spelled out of `storeByte`, zeroing a recycled slot is one store, one add, one compare and one branch per
byte; the backend picks overlapping stores, a block loop or `rep stosq` by SIZE, and choosing an
instruction sequence by size is not something this floor has the vocabulary to say.

⛔ **THE FILL BYTE IS A COMPILE-TIME CONSTANT AND THE ROW'S SHAPE SAYS SO.** Every producer of a fill
knows its pattern at compile time — zero to restore the zeroing contract, a poison byte to mark a dead
payload — and a constant is what lets the instruction selector broadcast the byte across a 64-bit
immediate for free. A value operand would buy a generality no caller asks for and charge every fill a
runtime multiply.

⚠ The probe is uncalled, so dead-function elimination drops the body before instruction selection and the
case runs on every lane. What is under test is the TABLE.
```maxon
// --- runtime-file: Probe.maxon
let ProbeFillBytes = 16

let ProbeFillByte = 0

function probeFill()
	let addr = __Raw.scratch(ProbeFillBytes)
	__Raw.memFill(addr, byteCount: ProbeFillBytes as MachineWord, value: ProbeFillByte)
end 'probeFill'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-take-pages-from-the-os -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐⭐ **FIVE PAGE ROWS, AND THEY ARE FIVE BECAUSE RESERVING ADDRESS SPACE AND BACKING IT ARE DIFFERENT
QUESTIONS.** `osAllocPages` does both at once, which charges an allocator for every byte of the arena it
wants to OWN on the day it maps it. `osReservePages` takes address space with no backing and
`osCommitPages` backs a range inside it, so an arena can be sized for the address space it wants while a
hello-world commits a fraction of it. `osDecommitPages` gives the backing back and KEEPS the reservation,
so the base stays valid; `osFreePages` gives both back and the base does not.

⛔ **`osCommitPages` DESTROYS THE CONTENTS OF THE RANGE IT COMMITS ON THE THREE POSIX LANES.** POSIX has
no commit call — the mapping IS the commitment, so a commit is a `MAP_FIXED` mapping that REPLACES
whatever was there with fresh zeroed pages, where Windows keeps every byte. A caller may therefore commit
only a range it holds no data in.

⚠ The probe is uncalled, so dead-function elimination drops the body before instruction selection: no
page is taken, none is leaked, and the case runs on every lane. What is under test is the TABLE.
```maxon
// --- runtime-file: Probe.maxon
let ProbePageBytes = 65536 as MachineWord

function probePages() returns MachineWord
	let reserved = __Raw.osReservePages(ProbePageBytes)
	let committed = __Raw.osCommitPages(reserved, size: ProbePageBytes)
	__Raw.osDecommitPages(committed, size: ProbePageBytes)
	__Raw.osFreePages(reserved, size: ProbePageBytes)
	let whole = __Raw.osAllocPages(ProbePageBytes)
	__Raw.osFreePages(whole, size: ProbePageBytes)
	return committed
end 'probePages'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-guard-a-word-with-an-os-lock -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**THE THREE LOCK ROWS, OVER A REGION THE CALLER OWNS RATHER THAN A HANDLE THE OS HANDS BACK.** Each takes
the ADDRESS of a region the caller has set aside and nothing else: the OS objects behind them differ in
size and shape per platform, so the region is the lock and the row carries no result to store. A tier
body's own frame is a region it owns, which is what `__Raw.scratch` answers here.

⚠ The probe is uncalled, so dead-function elimination drops the body before instruction selection — no
lock is initialised and none is entered — and the case runs on every lane. What is under test is the
TABLE.
```maxon
// --- runtime-file: Probe.maxon
let ProbeLockBytes = 64

function probeLock()
	let lock = __Raw.scratch(ProbeLockBytes)
	__Raw.osLockInit(lock)
	__Raw.osLockEnter(lock)
	__Raw.osLockLeave(lock)
end 'probeLock'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-read-its-machines-tls-slot -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**THE "WHICH MACHINE AM I" READ, AND IT IS THE ONE ROW WHOSE ABSENCE IS A PROPERTY OF THE LANE.** `tlsSlotLoad` takes the TEB/TCB offset the scheduler published and answers the word stored
there for THIS OS thread. Every allocation and every free begins with it, which is why it carries a host
facility of its own: a lane with one thread has no per-thread storage to read, and a constant would hand
every reader the same slot rather than answer the question.

⚠ The probe is uncalled, so dead-function elimination drops the body before instruction selection and the
case runs on every lane. What is under test is the TABLE: the row exists, the tier may spell it, its
argument is an ordinary word and its result is a machine word. That a lane WITHOUT the facility refuses a
program which reaches one is the pair of cases below.
```maxon
// --- runtime-file: Probe.maxon
function probeMachine(tebOffset MachineWord) returns MachineWord
	return __Raw.tlsSlotLoad(tebOffset)
end 'probeMachine'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-reached-tls-slot-read-compiles-where-the-lane-has-the-slot -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (README, Where it differs from Maxon: Modules are Go's, not Maxon's) -->
⭐⭐ **THE CONTROL ON THE REFUSAL BELOW, AND IT IS WHAT MAKES THAT REFUSAL EVIDENCE.** Without it the rule
could be *"refuse every program that reaches a `__Raw` row"* and the wasm case would still be green. Here a
lane that HAS per-thread storage compiles the same program and runs it.

⭐ **IT IS ALSO THE ONLY WAY A SPEC CAN REACH A TIER BODY IT WROTE.** A `runtime/` file's unreserved
declarations are visible only inside `runtime/` and its reserved ones may be called only from a file that may spell reserved
names — so the crossing goes through a `stdlib/Builtins.maxon` overlay, which is such a file
(`Parser.fileMayUseReservedNames`). `main` then calls an ordinary stdlib function, which is exactly the
edge `LibraryFacts.substrateEntries` reports on.

⚠ The op is behind a test `main` never satisfies, so no lane ever executes a TLS read against an offset the
scheduler did not publish. What travels is the BODY, and the body is what the gate reads.

⚠ It carries NO `unsupported-targets` marker on purpose: wasm32-wasi answers E3104, which the harness counts
as a SKIP naming this case, and a marker would make that skip invisible.
```maxon
// --- runtime-file: Probe.maxon
function __probe_tls_slot(tebOffset ExitCode) returns ExitCode
	if tebOffset == 0 'neverAMachine'
		return 0
	end 'neverAMachine'
	return __Raw.tlsSlotLoad(tebOffset as MachineWord) as ExitCode
end '__probe_tls_slot'
// --- stdlib-overlay: core/Interfaces.maxon
export function probeTlsSlot(tebOffset ExitCode) returns ExitCode
	return __probe_tls_slot(tebOffset)
end 'probeTlsSlot'
// --- file: main.maxon
function main() returns ExitCode
	return probeTlsSlot(0)
end 'main'
```
```exitcode
0
```

<!-- test: error.a-tls-slot-read-is-refused-where-the-lane-has-no-thread-local -->
<!-- positions: moved -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-macos, arm64-linux -->
⛔⛔ **A `__Raw` ROW'S HOST FACILITY REACHES A REFUSABLE SITE, AND THE SITE IS THE CROSSING.** A
`rawIntrinsic` op names no callee, so the door that meets a runtime entry BY NAME
(`TargetFacilities.calleeHostFacility`) can never meet one — which alone would leave a lane missing the
facility reaching instruction selection and panicking there. `StdlibSource.stdlibSubstrateEntries` seeds the
fixpoint with the ROW itself, so a library body that reaches the op carries that need out to the first
call from user code, exactly as a body reaching `__gt_now_ns` does.

⚠ **THE SENTENCE NAMES NO RUNTIME ENTRY, AND THAT IS THE WHOLE OF WHAT `__Raw` IS.** There is no symbol
between a raw row and the machine, so the ordinary E3104 wording — *"lowers to the runtime entry X"* —
would send the reader looking for something that does not exist.

⚠ A WASI component has ONE thread, so this refusal is of the permanent kind rather than the not-yet kind:
per-OS-thread storage answers a question the lane cannot ask, and a constant would silently hand every
reader the same slot.
```maxon
// --- runtime-file: Probe.maxon
function __probe_tls_slot(tebOffset ExitCode) returns ExitCode
	if tebOffset == 0 'neverAMachine'
		return 0
	end 'neverAMachine'
	return __Raw.tlsSlotLoad(tebOffset as MachineWord) as ExitCode
end '__probe_tls_slot'
// --- stdlib-overlay: core/Interfaces.maxon
export function probeTlsSlot(tebOffset ExitCode) returns ExitCode
	return __probe_tls_slot(tebOffset)
end 'probeTlsSlot'
// --- file: main.maxon
function main() returns ExitCode
	return probeTlsSlot(0)
end 'main'
```
```maxoncstderr
error E3104: <fragment>:16:9: 'probeTlsSlot' reaches '__Raw.tlsSlotLoad', a raw machine operation the wasm32-wasi lane does not provide
```

<!-- test: runtime-file-may-address-the-size-class-tables -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐ **THE ALLOCATOR'S THREE `.rdata` TABLES, EACH ADDRESSED BY ITS OWN ROW.** A size-class ladder is a pure
function of the class index and is baked into the read-only image, so a tier body needs the table's ADDRESS
and not its bytes — and an address is not something the tier can compute. The argument is
`slabStateAddr`'s, unchanged: a label ARGUMENT would put every constant the emitted runtime registers
within reach of a runtime file, so a row per readable table keeps the roster closed by construction.

⚠ **WHAT KEEPS A SURVIVING BODY FROM NAMING A TABLE THE IMAGE OMITTED IS ONE BIT READ TWICE.**
`SlabRuntime.installSlabRuntime` registers all three behind `usage.usesHeap`, and
`LibraryFacts.withCompilerCalledTierUnreached` files every name of `runtime/SlabRuntime.maxon` unreached on
that same bit — so a program with no allocator registers no table AND lowers no body that could name one.
⇒ **A ROW ADDRESSING A BUILDER-REGISTERED CONSTANT OWES THAT COINCIDENCE OF GATES, stated where the row is.**

⚠ The probe is uncalled, so dead-function elimination drops the body and the case runs on every lane. What
is under test is the TABLE: the three rows exist, the tier may spell them, and each answers a machine word.
```maxon
// --- runtime-file: Probe.maxon
function probeClassTables() returns MachineWord
	let small = __Raw.slabSizeToClass8Addr()
	let large = __Raw.slabSizeToClass128Addr()
	let geom = __Raw.slabClassGeomAddr()
	return __Raw.loadByte(small, offset: 0) + __Raw.loadByte(large, offset: 0) + __Raw.loadWord(geom, offset: 0)
end 'probeClassTables'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-address-the-debugstream-words -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐ **THE TWO WORDS AN ALLOCATION EVENT IS WRITTEN THROUGH — the ring's base and the allocation-id
counter.** `__ds_base` is the run-time gate itself: zero means no monitor is attached, and every event site
tests it before it computes anything. The counter is the id the monitor reads events back by.

⚠ **BOTH ARE `DataReach.walked` IN AN UNCONDITIONAL ROSTER** (`DebugStreamRuntime.debugStreamRuntimeGlobals`,
reached from `BackendDispatch.dataSectionRoster` with no usage argument), so each is laid out exactly where
a SURVIVING function names it — in a traced build and in an untraced one alike. A tier body spelling either
row therefore cannot address a word the image omitted, whichever way `#if debugstream(…)` resolved; and in
an untraced build `__ds_init` never runs, so the base a body reads is its `.data` zero and the body's own
gate bails. That is the same two-part contract `MmRuntime`'s four event emitters are written against.

⚠ The probe is uncalled, so dead-function elimination drops the body and the case runs on every lane.
```maxon
// --- runtime-file: Probe.maxon
function probeDebugStreamWords() returns MachineWord
	return __Raw.loadWord(__Raw.dsBaseAddr(), offset: 0) + __Raw.loadWord(__Raw.dsAllocIdAddr(), offset: 0)
end 'probeDebugStreamWords'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-not-bind-a-managed-value-in-a-loop -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
<!-- positions: moved -->
⛔⛔ **R1's VALUE HALF IS ASKED OF THE VALUE, NOT OF THE BINDING FORM — AND A LOOP IS WHY IT HAS TO BE.**
A `for` element is bound by neither `declareInitializedBinding` nor `bindParameters`, so a rule stated at
those two doors admits the element of a `String` walk in a file whose whole premise is that the
reference-counting pass must never reach it. The refusal is raised off the parser's value type columns
instead — `mintValue` and `retypeValue`, which every value passes whatever binds it or leaves it unbound.

⚠ The anchor is the STRING, not the element name. A `String` walk builds the managed value at its
iterable and the `Character` element out of it, and the first one the file builds is the one reported: it
is the construct the author has to remove, and the element goes with it.
```maxon
// --- runtime-file: Probe.maxon
function probeWalk() returns MachineWord
	var seen = 0 as MachineWord
	for c in "abc" 'eachByte'
		seen = seen + (c.byteLength() as MachineWord)
	end 'eachByte'
	return seen
end 'probeWalk'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3153: <fragment>:6:11: a managed value of type 'String' is built in a runtime source file: the reference-counting pass would emit calls into the very runtime this tier defines
```

<!-- test: runtime-file-may-not-build-an-unnamed-managed-temporary -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐⭐ **THE DOOR NO BINDING FORM CAN EVER REACH: A MANAGED VALUE NOTHING NAMES.** Here every name in the
file is a machine word and every type it spells is one — the `String` exists only as the receiver of a
method call, for the length of one expression. A rule asked at bindings sees nothing to ask about, and a
rule asked at spelled types sees nothing written down; the value is still allocated, still refcounted, and
still emits `__mm_decref` into the tier that defines it.

⚠ This is the case that makes the value columns the RIGHT site rather than a convenient one. There is no
name to hang a diagnostic on and no type to point at, so the only thing that can be refused is the value —
which is exactly what the columns hold.
```maxon
// --- runtime-file: Probe.maxon
function probeLength() returns MachineWord
	return "abc".count() as MachineWord
end 'probeLength'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3153: <fragment>:4:9: a managed value of type 'String' is built in a runtime source file: the reference-counting pass would emit calls into the very runtime this tier defines
```

<!-- test: runtime-file-may-not-build-an-interpolated-string -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**A SECOND PRODUCER OF THE SAME REFUSAL, AND IT IS THE ONE THAT ALLOCATES.** A string LITERAL can be an
immortal `.rdata` record; an interpolation is a fresh heap record built at run time by the very allocator
this tier is being written to define. So the two are not one case with two spellings — the refusal has to
hold for a value the compiler mints rather than one it lays out, and this is the half where a hole would
cost a real `__mm_alloc`.
```maxon
// --- runtime-file: Probe.maxon
function probeInterpolated() returns MachineWord
	return "a{1}b".count() as MachineWord
end 'probeInterpolated'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3153: <fragment>:4:9: a managed value of type 'String' is built in a runtime source file: the reference-counting pass would emit calls into the very runtime this tier defines
```

<!-- test: runtime-file-may-walk-raw-words-in-a-loop -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐⭐ **THE CONTROL, AND WITHOUT IT THE RULE COULD BE *"REFUSE EVERY LOOP IN `runtime/`"*.** That answer
passes all three refusals above and is the dangerous direction: the allocator is the next family to
migrate and it is the first tier code written out of counted loops, bit-run walks and copy ranges. A rule
that refused a `for` — rather than refusing a MANAGED VALUE that a `for` can happen to build — would make
that port impossible while every case above stayed green.

Both loop forms are here because they bind their induction variables differently: a `for` element is bound
by the loop's own door and a `while` condition binds nothing at all. Every value the body builds is a
machine word, so the file is legal and compiles.
```maxon
// --- runtime-file: Probe.maxon
function probeWords() returns MachineWord
	var total = 0 as MachineWord
	for i in 0 upto 4 'eachIndex'
		total = total + (i as MachineWord)
	end 'eachIndex'
	var bits = total
	var runs = 0 as MachineWord
	while bits > 0 'eachRun'
		runs = runs + (bits and 1)
		bits = bits shr 1
	end 'eachRun'
	return runs
end 'probeWords'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-not-capture-a-mutable-local-in-a-closure -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
<!-- positions: moved -->
A capturing closure is a refcounted record, so a runtime file may not bind one; a plain function value is an
immortal record and owes no count.
```maxon
// --- runtime-file: Probe.maxon
function probeClosure() returns MachineWord
	var total = 0 as MachineWord
	let bump = function(x MachineWord) gives total + x
	total = bump(1 as MachineWord)
	return total
end 'probeClosure'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3153: <fragment>:5:6: 'bump' has managed type 'function': a runtime source file may not name a managed value, because the reference-counting pass would emit calls into the very runtime this tier defines
```

<!-- test: runtime-file-may-catch-an-unmanaged-error -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐⭐ **THE SECOND CONTROL, OVER THE TWO DOORS A REFUSAL KEYED ON SYNTAX WOULD HAVE SHUT NEXT.** A caught
error and a `match` payload are the other two bindings no spelled type and no `let` reaches, and the rule
must admit both whenever what they bind owns no heap. The divide's error enum carries no payload and is
not boxed, so `e` is a tag in a register and the tier may catch it, discriminate it and act on it.

⚠ **THE DIVISOR IS A HOST READING BECAUSE A CONSTANT ONE NEVER REACHES THE HANDLER.** A literal zero is
E3103 at compile time and a literal non-zero elides the check, so neither would put the caught-error
binding under a case at all.

⚠ A NON-capturing closure belongs to this control's family for the same reason and is not written here: it
would need its own file, and the refusal above already states the line between the two.
```maxon
// --- runtime-file: Probe.maxon
function probeCaught() returns MachineWord
	let ticks = __Raw.osTickCountMs()
	var answer = 0 as MachineWord
	try (100 / ticks) otherwise (e) 'handle'
		match e 'kind'
			divisionByZero then answer = 1 as MachineWord
		end 'kind'
	end 'handle'
	return answer
end 'probeCaught'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-abort-the-process -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐⭐ **THE TIER'S ONLY WAY OUT, AND IT IS AN EXIT RATHER THAN A PANIC.** A `panic` builds a message and
walks a stack, and both allocate — which the allocator cannot do while reporting that allocation has
failed. So a runtime body that has established it cannot continue leaves by the same door the Std-tier
builders use: a code, and the process ends.

⚠ **THE ROW ANSWERS NOTHING AND THE BODY STILL NEEDS A TERMINATOR.** `osExit` does not return, but a
block without a terminator is not a block, so the `return` below it is emitted and never runs — the
shape `RuntimeAbort.emitRuntimeAbort` already has one tier down.

⚠ The code is restated here rather than named across the boundary, because no name crosses it — the
restatement `runtime/Clock.maxon` makes of the FILETIME constants, for the same reason.

⚠ The probe is uncalled, so dead-function elimination drops the body before instruction selection and
nothing exits: what is under test here is the TABLE. The LOWERING is measured instead by spelling the row
inside a reached tier body, which reaches `ExitProcess` on x64-windows, `_exit` on arm64-macos,
`syscall 231` / `svc 94` on the two Linux lanes and `exit-with-code` on wasm32-wasi.
```maxon
// --- runtime-file: Probe.maxon
let ProbeAbortCode = 93

function __probe_abort() returns MachineWord
	__Raw.osExit(ProbeAbortCode)
	return 0
end '__probe_abort'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: raw-intrinsic-refused-outside-the-runtime-tier -->
⭐⭐ **THE NEGATIVE CONTROL ON P2, AND IT IS THE HALF THAT MATTERS.** The positive cases above prove the
privileges are not EMPTY. Neither proves they are not UNIVERSAL — a compiler that let ANY file call
`__Raw.osTickCountMs` would pass both of them, and would hand every program a direct call to the raw
machine floor with no runtime between.

⚠ **THIS CASE CARRIES NO `// --- runtime-file:` SECTION ON PURPOSE.** It is an ordinary program, so
its answer is its OWN rather than the harness refusing a marker. A case that needed the runtime-file
marker to be RED could not tell a missing privilege from a missing harness.

The wording is deliberate and does not say the name is undefined — `__Raw.osTickCountMs` IS defined,
and telling this author "no such function" would send them looking for a typo instead of telling them
the intrinsic exists and their file is not allowed to reach it.
```maxon
function main() returns ExitCode
	return __Raw.osTickCountMs() as ExitCode
end 'main'
```
```maxoncstderr
error E3152: <fragment>:3:15: call to '__Raw.osTickCountMs' from outside the runtime source tier: '__Raw' names a raw runtime intrinsic, callable only from a source file under runtime/
```

<!-- test: unlisted-raw-intrinsic-refused-inside-the-runtime-tier -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**THE ROSTER IS A CLOSED TABLE, AND THE PRIVILEGE IS TO CALL WHAT IS IN IT — NOT TO WRITE `__Raw`.**
A tier that admitted any `__Raw.<anything>` from a runtime file would turn a misspelled intrinsic into
a link-time failure or, worse, a call to a symbol the emitted runtime happens to have.

⚠ The refusal is the EXISTING machinery, not a second one: `reservedCalleeReasonOf` classifies
`__Raw.nope` as `unknownCompilerIntrinsic` and the ordinary E3004 sentence answers. A second error
code for "an intrinsic of that name does not exist" would be the same rule numbered twice, which is
the disease one level up.
```maxon
// --- runtime-file: Probe.maxon
function probeNope() returns MachineWord
	return __Raw.nope()
end 'probeNope'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:4:15: call to undefined function '__Raw.nope': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: runtime-file-may-not-name-a-managed-value -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**R1 — THE RESTRICTION THAT IS NOT A STYLE RULE.** A managed local makes the reference-counting pass
emit `__mm_incref` / `__mm_decref` calls around it — into the very runtime this tier defines. The
result is not a link error but a circularity with no fixed point: the runtime function that manages a
`String` would be lowered with managed-value bookkeeping of its own, calling the function being
lowered.

⚠ The refusal is at the NAME, which is why the case binds a local rather than passing one: it must
fire before any later stage decides whether the reference-counting pass has anything to do, or the
legality of a runtime file would turn on which optimizations happened to elide its retains.
```maxon
// --- runtime-file: Probe.maxon
function probeManaged() returns ExitCode
	let s = "hello"
	return s.count() as ExitCode
end 'probeManaged'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3153: <fragment>:4:6: 's' has managed type 'String': a runtime source file may not name a managed value, because the reference-counting pass would emit calls into the very runtime this tier defines
```

<!-- test: runtime-file-may-not-declare-public -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**R2 — THERE IS NO API SURFACE TO EXPORT.** The compiler reaches a runtime entry BY NAME, from its own
emitted code; nothing in user source ever names one, and nothing could — the names carry the reserved
prefix that no ordinary file may write. So `public` on a runtime declaration states a contract with a
caller that cannot exist, and the refusal says which of the two halves is wrong.

⚠ The refusal is a CEILING on visibility rather than a banned word, so its sibling below asks the same
rule of `export`. An unmarked declaration is where the ceiling sits: the tier's own files still share with each other.
```maxon
// --- runtime-file: Probe.maxon
public function probePublic() returns ExitCode
	return 7
end 'probePublic'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3154: <fragment>:3:1: 'public' is not allowed in a runtime source file: runtime/ is loaded into every program, so a declaration visible outside the tier contests names with the programs it is linked into — the compiler compiling itself among them; an unmarked declaration is the widest visibility the tier's own file-to-file sharing needs
```

<!-- test: runtime-file-may-not-export -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**R2's SECOND HALF.** `export` mints GLOBAL visibility, so an `export`
declaration in a file the compiler loads into EVERY program it builds is a name offered to every one of
them — including to the compiler compiling ITSELF, where a `runtime/` alias and the compiler's own of
that name make each other ambiguous (E3063) and the self-compile stops.

⚠ An unmarked declaration stays legal and must: `runtime/Word.maxon` declares its word roster unmarked, and
the tier resolves those names across its own files. The rule is a CEILING, which is why one code and one
sentence answer for both halves.
```maxon
// --- runtime-file: Probe.maxon
export function probeExported() returns ExitCode
	return 7
end 'probeExported'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3154: <fragment>:3:1: 'export' is not allowed in a runtime source file: runtime/ is loaded into every program, so a declaration visible outside the tier contests names with the programs it is linked into — the compiler compiling itself among them; an unmarked declaration is the widest visibility the tier's own file-to-file sharing needs
```

<!-- test: runtime-file-may-not-declare-a-managed-field -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
**R1 ASKED OF A TYPE NOBODY NAMES.** A `String` FIELD binds no local and names no parameter, so the
value-level refusal above never sees it — and a runtime `type` holding one is exactly the circularity
that rule exists to forbid, deferred to whatever function first constructs the box.

⚠ The anchor is the field's TYPE and not its name, because the type is what the author has to change.
The refusal is asked at the one door every type a file spells comes through (`Parser.parseTypeReference`),
so a field, a return, a parameter and a cast target are one rule rather than four.
```maxon
// --- runtime-file: Probe.maxon
type ProbeBox
	var label as String
end 'ProbeBox'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3153: <fragment>:4:15: managed type 'String' is not allowed in a runtime source file: the reference-counting pass would emit calls into the very runtime this tier defines
```

<!-- test: runtime-file-unreserved-declaration-is-still-directory-scoped -->
<!-- skip: language difference: the runtime is written on a __Raw of minimaxon's own and is a module whose names are always qualified, where maxon's runtime tier has a row for each OS operation, MachineWord, a scratch area and its own refusals of managed values and of visible declarations (E3153, E3154) (README, Where it differs from Maxon: The runtime's source is written on a `__Raw` of minimaxon's own) -->
⭐⭐ **THE NEGATIVE CONTROL ON THE ONE RULE THAT LETS A COMPILER-EMITTED CALL REACH THE TIER.** A runtime
entry point answers to no directory's scope: `stdlib/Clock.maxon`'s `nowUnixSeconds` becomes a call
to `runtime/Clock.maxon`'s `__clock_now_unix_s`, from a different directory, and visibility has nothing to
refuse there because no file could have NAMED it — the callee is RESERVED, which is what makes the name
unwritable (`SemanticCheck.calleeVisibleFrom`).

⛔ **BEING RESERVED IS HALF THAT TEST, AND THIS IS THE HALF THAT MEASURES IT.** Keyed on the tier alone, the
exemption would make every declaration in `runtime/` callable from every file in the program — the tier is
loaded into all of them — so an UNRESERVED runtime declaration would become a global name in everything the
compiler builds, which is the contest E3154's ceiling exists to prevent. It stays visible only in its
directory, and the directory is `runtime/`.

⚠ **RESERVED IS NOT THE SAME AS `__`-PREFIXED, AND ONE TIER ENTRY IS THE DIFFERENCE.**
`maxon_force_segfault` wears no prefix and is admitted by that same arm, because the DECLARATION door
reserves the word in the free-function name space (`specs/safety.md`). The rule the case below measures is
therefore *"a runtime declaration the compiler has not reserved stays directory-scoped"*, and `probeHelper` is
one of those.
```maxon
// --- runtime-file: Probe.maxon
function probeHelper() returns ExitCode
	return 7
end 'probeHelper'
// --- file: main.maxon
function main() returns ExitCode
	return probeHelper()
end 'main'
```
```maxoncstderr
error E3008: <fragment>:8:9: function 'probeHelper' is not exported
```
