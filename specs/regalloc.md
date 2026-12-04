---
feature: regalloc
status: in-progress
keywords: regalloc, rematerialization, spill, register-allocation
category: backend
---
# Register Allocator

## Documentation

This spec exercises specific register-allocator behaviors that are easy
to exhibit but hard to gate via regular feature tests.

The tests are primarily behavioral: they compile a small handwritten
Maxon program, run it, and check the exit code against the deterministic
value the program produces.

## Tests

<!-- test: many-constants -->
<!-- Args: 4 -->
Constant-rematerialization gating test: forces the allocator to materialize many distinct
integer constants in arithmetic against a large number of working values
kept live across calls. Without rematerialization each constant would take a
register or a spill slot, inflating pressure / stack usage. Instead,
constants are re-emitted at each use via `movRegImm` and never enter the
live set, so pressure stays bounded and no constant gets a stack slot.

Shape: a runtime seed feeds 8 working values via opaque function calls
(so the optimizer cannot constant-fold them away), then a body that
combines each working value with many distinct constants. The output
is the deterministic value `total mod 256` for total = sum of all the
per-constant arithmetic operations.

```maxon
typealias Integer = int(i64.min to i64.max)

function ident(x Integer) returns Integer
	return x
end 'ident'

function main() returns ExitCode
	let args = CommandLine.args()
	let seed = (try int.fromString(try args.get(1) otherwise "0") otherwise 0) as Integer
	// 4 working values that live across the body — opaque w.r.t. the
	// constant folder thanks to the runtime seed. The body below uses
	// each one with many distinct constants; pre-Phase-1 each constant
	// would compete with the working values for a register slot,
	// inflating pressure. Post-Phase-1 each constant rematerializes at
	// its use site, so v1..v4 + a couple of scratch reg are enough.
	let v1 = ident(try seed + 11 otherwise panic("out of range"))
	let v2 = ident(try seed + 22 otherwise panic("out of range"))
	let v3 = ident(try seed + 33 otherwise panic("out of range"))
	let v4 = ident(try seed + 44 otherwise panic("out of range"))
	// Many distinct constants combined with the working values.
	var total = 0 as Integer
	total = total + (v1 and 255)
	total = total + (v2 and 61680)
	total = total + (v3 and 1193046)
	total = total + (v4 and 286265908)
	total = try total + (v1 or 256) otherwise panic("out of range")
	total = try total + (v2 or 8192) otherwise panic("out of range")
	total = try total + (v3 or 196608) otherwise panic("out of range")
	total = try total + (v4 or 4194304) otherwise panic("out of range")
	total = try total + (v1 xor 21930) otherwise panic("out of range")
	total = try total + (v2 xor 2147483647) otherwise panic("out of range")
	total = try total + (v3 + 65536) otherwise panic("out of range")
	total = try total + (v4 + 131072) otherwise panic("out of range")
	total = try total + (v1 + 1234567) otherwise panic("out of range")
	total = try total + (v2 + 7654321) otherwise panic("out of range")
	total = try total + (v3 - 1048576) otherwise panic("out of range")
	total = try total + (v4 - 2097152) otherwise panic("out of range")
	let masked = total and 255
	return masked as ExitCode
end 'main'
```
```exitcode
102
```

<!-- test: dialect-roundtrip -->
<!-- Args: 0 -->
Gating test for the X64 dialect's memory- and immediate-operand ALU variants
(addRegMem / subRegMem / andRegMem / orRegMem / xorRegMem / imulRegMem /
cmpRegMem and andRegImm / orRegImm / xorRegImm / imulRegImm).

What this test gates:

1. The variants exist in the `X64Op` union. Every match site on `X64Op`
   in the regalloc / backend / slot projection / op query files needs an
   arm for each variant, so a missing variant surfaces as a
   "match is not exhaustive" build error and the self-hosted
   compiler cannot build itself. (Compile-time gate.)
2. The printer arms for the variants compile (covered by the build).
3. The encoder dispatch routes the variants to their encoders
   (covered by the build).
4. The end-to-end pipeline works on a normal program — an ALU mix using
   the reg-reg and reg-imm forms must compile, run, and produce the
   expected exit code with the dialect variants in place.

The program is the and/or/xor/cmp shape the spill fold rewrites into
reg-mem ALU forms when the source operands spill. The test asserts the
exit code.

```maxon
typealias Integer = int(i64.min to i64.max)

function ident(x Integer) returns Integer
	return x
end 'ident'

function main() returns ExitCode
	let args = CommandLine.args()
	let seed = (try int.fromString(try args.get(1) otherwise "0") otherwise 0) as Integer
	// Two values defined via opaque calls so the constant folder cannot
	// see through them. Each combines with a small set of distinct masks
	// using and/or/xor/cmp — the exact ALU mix that Phase 3 will eventually
	// fold into addRegMem / andRegMem / xorRegMem when the values spill.
	let v1 = ident(try seed + 7 otherwise panic("out of range"))
	let v2 = ident(try seed + 13 otherwise panic("out of range"))
	var acc = 0 as Integer
	acc = acc + (v1 and 255)
	acc = try acc + (v2 or 4096) otherwise panic("out of range")
	acc = try acc + (v1 xor 21845) otherwise panic("out of range")
	acc = try acc + (v2 + 1) otherwise panic("out of range")
	let masked = acc and 255
	return masked as ExitCode
end 'main'
```
```exitcode
116
```

<!-- test: many-call-crossing -->
<!-- Args: 0 -->
Spill-slot read fold gating test: a function with several i64 values live across
multiple helper calls inside a loop body. Without the fold, every spilled-
source use of a reg-reg ALU op would materialize a fresh reload vreg; with
enough such uses chained in close proximity the reload-vreg pressure
exhausts the GPR pool and the allocator panics. With
`tryFoldReadFromSlot` plumbed through `SpillCodeInsertion`, the reg-reg
ALU ops rewrite themselves to read directly from the spill slot
(`addRegMem`, `xorRegMem`, etc.) — fold-eligible source uses mint no
reload vreg, and the in-block reload pressure stays below the
GPR pool size.

What this test gates:

1. The fold dispatcher (`X64RegAllocTarget.tryFoldReadFromSlot`) accepts
   the addRegReg / subRegReg / andRegReg / orRegReg / xorRegReg /
   imulRegReg / cmpRegReg / movRegReg shapes and produces the
   corresponding `*Mem` variant.
2. The capability flag `TargetRegAlloc.hasMemOperandAlu` reaches the
   spill code insertion path through `desc`, so `processOp` actually
   probes the fold on x64.
3. The Pass A / Pass B split in `insertSpillCode` preserves correct
   behavior on a non-trivial program with branches and a loop.
4. The per-block reload-vreg cache reuses the same fresh reload vreg
   across consecutive in-block uses of the same spilled value
   (invalidated at calls and defs), trimming the simultaneous-live
   reload set in tight write chains.

The exit code is the deterministic value `total mod 256` after four
iterations of the loop body.

```maxon
typealias Integer = int(i64.min to i64.max)

function ident(x Integer) returns Integer
	return x
end 'ident'

function add2(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add2'

function main() returns ExitCode
	let args = CommandLine.args()
	let seed = (try int.fromString(try args.get(1) otherwise "0") otherwise 0) as Integer
	// 6 working values live across the loop body. Each `ident`-produced
	// value is opaque to the constant folder, so all 6 land in the live
	// set crossing the helper calls below. The body's reg-reg ALU mix
	// is the fold-eligible shape that Phase 3's tryFoldReadFromSlot
	// rewrites into `*Mem` variants when its source operand spills.
	let v1 = ident(try seed + 1 otherwise panic("out of range"))
	let v2 = ident(try seed + 2 otherwise panic("out of range"))
	let v3 = ident(try seed + 3 otherwise panic("out of range"))
	let v4 = ident(try seed + 4 otherwise panic("out of range"))
	let v5 = ident(try seed + 5 otherwise panic("out of range"))
	let v6 = ident(try seed + 6 otherwise panic("out of range"))
	var total = 0 as Integer
	var i = 0 as Integer
	while i < 4 'loop'
		// Each iteration's ALU mix uses every v_i. Spilled-source uses
		// of these reg-reg forms are exactly the fold-eligible shape for
		// Phase 3.
		total = try total + add2(v1, b: v2) otherwise panic("out of range")
		total = try total + (v3 xor v4) otherwise panic("out of range")
		total = try total + (v5 and v6) otherwise panic("out of range")
		total = try total + (v1 + v3 + v5) otherwise panic("out of range")
		total = try total + (v2 or v4 or v6) otherwise panic("out of range")
		i = i + 1
	end 'loop'
	let masked = total and 255
	return masked as ExitCode
end 'main'
```
```exitcode
116
```

<!-- test: eviction-required -->
<!-- Args: 0 -->
Eviction gating test: forces the colorer into a scenario where greedy
first-fit assigns cold values to limited callee-saved registers first,
then a hot loop body's higher-spill-weight values can't find callee-
saved slots and either spill or get evicted. With the eviction
fixup, the high-weight reloads displace the cold occupants of the
callee-saved tier instead, and the spill picker only has to spill the
cold values whose use sites are outside the hot loop body.

What this test gates:

1. `SSAColoring.runEvictionFixup` runs after first-fit and only fires
   on infinite-weight reload vregs (normal-weight uncolored ranges
   fall through to the spill loop unchanged — that's the
   "no eviction needed → identical to baseline" invariant).
2. `LiveRange.cascade` is loaded from `FunctionRegAllocator.cascadeByValueId`
   on every liveness rebuild, so evictee cascade bumps survive across
   spill iterations and the MAX_CASCADE bound provably terminates the
   PQ-driven eviction loop.
3. `pickEvictionVictim` rejects fixed-reg and infinite-weight neighbors
   so the freed register goes to a range the spill loop can actually
   re-color or spill (no panic-into-panic).
4. The picker class-safety check still rejects caller-saved register
   freed by eviction when the evictor is a call-crossing range — the
   evicted neighbor was caller-saved-OK but the evictor isn't.

The exit code is the deterministic sum-mod-256 of the program output.

```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(x Integer) returns Integer
	return x + 0
end 'opaque'

function combine(a Integer, b Integer, c Integer) returns Integer
	return try (a xor b) + c otherwise panic("out of range")
end 'combine'

function main() returns ExitCode
	let args = CommandLine.args()
	let seed = (try int.fromString(try args.get(1) otherwise "0") otherwise 0) as Integer
	// 6 cold values defined early via opaque calls — the constant folder
	// cannot see through `opaque` so each lives as a real working scalar.
	// Each is used once at the end of the function, so its spill weight
	// is low and its live range is long (spans the entire body).
	let c1 = opaque(try seed + 100 otherwise panic("out of range"))
	let c2 = opaque(try seed + 200 otherwise panic("out of range"))
	let c3 = opaque(try seed + 300 otherwise panic("out of range"))
	let c4 = opaque(try seed + 400 otherwise panic("out of range"))
	let c5 = opaque(try seed + 500 otherwise panic("out of range"))
	let c6 = opaque(try seed + 600 otherwise panic("out of range"))
	// Hot inner loop: 4 high-weight values that benefit from being in
	// callee-saved registers (they survive the inner `combine` call).
	// In total the loop body keeps 4 hot scalars live across each call.
	var sum = 0 as Integer
	var i = 0 as Integer
	while i < 10 'hot'
		let h1 = combine(seed, b: i, c: 1)
		let h2 = combine(seed, b: i, c: 2)
		let h3 = combine(seed, b: i, c: 3)
		let h4 = combine(seed, b: i, c: 4)
		sum = try sum + h1 + h2 + h3 + h4 otherwise panic("out of range")
		i = i + 1
	end 'hot'
	let cold = try c1 + c2 + c3 + c4 + c5 + c6 otherwise panic("out of range")
	let total = try sum + cold otherwise panic("out of range")
	let masked = total and 255
	return masked as ExitCode
end 'main'
```
```exitcode
76
```

<!-- test: scheduler-pressure -->
<!-- Args: 0 -->
List-scheduler gating test: forces the bottom-up list scheduler to make a
pressure-vs-critical-path choice. `kernel` defines four "early" values
(a, b, c, d) at the top of its body, then runs a long chain of
intermediate computations that do not reference a..d, then consumes
all four at the end. The kernel body is a single basic block so all
the reordering decisions happen within one ready set.

What this test gates:

1. By critical-path weight alone, the def-only ops that mint a..d
   weigh roughly the same as the intermediate chain's ops, so a
   critical-path-only bottom-up scheduler tends to pick them early
   in bottom-up order (= late in top-down order, near the consume
   point) only when their critical paths dominate. Many shapes
   instead leave a..d at the top of the schedule, where they pin
   four registers across the whole intermediate phase.
2. `selectBestReady` has explicit high-pressure and
   low-pressure modes. At/above `pressureThreshold` the picker
   prefers ops whose pressure-delta is most negative: a..d's def-only
   ops have delta +1 (one def, nothing dies), the intermediate
   chain's `(prev op '+' k)`-style steps have delta 0 (one def,
   one use that dies). Bottom-up, the picker therefore prefers the
   intermediate chain over the a..d defs, which defers the a..d
   defs toward the bottom of the block (top-down: closer to the
   consume point). Peak live count drops by approximately the
   number of deferred defs.
3. `estimatePressureDelta` correctly handles ops whose use list
   contains the same valueId multiple times (e.g. `x xor x`) — the
   value dies once regardless of how many slots read it. Without
   the dedup, such ops would over-credit pressure relief and the
   picker would mis-rank them.

The exit code is the deterministic `(a + b + c + d + i12) mod 256`
for seed = 0.

```maxon
typealias Integer = int(i64.min to i64.max)

function kernel(seed Integer) returns Integer
	// Four "early" values, defined at the top of the source. Each is
	// a small computation rather than a call so the scheduler can
	// freely reorder them — calls would form a barrier chain that
	// pins relative ordering.
	let a = try (seed xor 305419896) + 1 otherwise panic("out of range")
	let b = try (seed xor 2271560481) + 2 otherwise panic("out of range")
	let c = try (seed xor 3735928559) + 3 otherwise panic("out of range")
	let d = try (seed xor 4275878552) + 4 otherwise panic("out of range")
	// Long intermediate chain that does not reference a..d. Each
	// step has pressure delta 0 (defines one value, consumes one
	// previous value that then dies). A pressure-aware scheduler
	// can freely interleave these with the deferred a..d defs.
	let i1 = (try seed + 17 otherwise panic("out of range")) xor 11
	let i2 = try (i1 * 3) + 5 otherwise panic("out of range")
	let i3 = try (i2 xor 12345) + 7 otherwise panic("out of range")
	let i4 = try (i3 * 5) + 9 otherwise panic("out of range")
	let i5 = try (i4 xor 54321) + 11 otherwise panic("out of range")
	let i6 = try (i5 * 7) + 13 otherwise panic("out of range")
	let i7 = try (i6 xor 98765) + 15 otherwise panic("out of range")
	let i8 = try (i7 * 11) + 17 otherwise panic("out of range")
	let i9 = try (i8 xor 13579) + 19 otherwise panic("out of range")
	let i10 = try (i9 * 13) + 21 otherwise panic("out of range")
	let i11 = try (i10 xor 24680) + 23 otherwise panic("out of range")
	let i12 = try (i11 * 17) + 25 otherwise panic("out of range")
	// Consume a..d together with the intermediate chain's final
	// value. The naive schedule keeps a..d live across the i1..i12
	// chain; the pressure-aware schedule defers their defs to here.
	return try a + b + c + d + i12 otherwise panic("out of range")
end 'kernel'

function main() returns ExitCode
	let args = CommandLine.args()
	let seed = (try int.fromString(try args.get(1) otherwise "0") otherwise 0) as Integer
	let result = kernel(seed)
	// Mask to 0..127 so the value fits both POSIX (0..255) and wasi
	// (0..125 strict) exit-code ranges. The test gates on the
	// deterministic value being produced, not on its specific bit width.
	let masked = result and 127
	return masked as ExitCode
end 'main'
```
```exitcode
61
```

<!-- test: call-arg-parallel-copy -->
<!-- Args: 0 -->
Sequentialized call-arg setup test. Each ABI parameter slot is moved
into one-by-one by `emitDirectCall`; unsequentialized, an
earlier-arg `mov physArg, virtual(srcId)` can clobber a register that
a later-arg mov still needs to read from. The exact coloring layout
that triggers the clobber depends on the regalloc's pressure
heuristics, so this test pushes the allocator into a shape where:

1. Several live values cross a call that takes many args.
2. The args' source-virtuals tend to live in caller-saved registers
   that overlap the ABI parameter slots, so the colorer's choice
   for the arg's source lands naturally in the parameter set —
   exactly the shape where the next arg's mov would clobber it
   under unsequentialized emission.

`ApplyColoring`'s buffered walk recognizes the run of
`mov physArg, virtual(_)` ops preceding the `callDirect`, hands them
to `sequentializeCallArgSetup`, and either topologically orders the
moves (no conflict) or inserts an `xchg` / cycle-break-via-scratch
when the move graph has a cycle.

What this test gates:

1. `RegAllocTarget.classifyCallArgSetup` recognizes
   `movRegReg(physArg, virtual)` and `reloadFromStack(physArg, ...)`
   patterns ahead of `callDirect` / `callIndirect`.
2. `sequentializeCallArgSetup` partitions GPR / FP moves and runs
   the existing two-phase (topo + cycle-break) sequencer from
   `CopyResolution.maxon` on each class.
3. Spill-source reloads (where an arg's source was spilled and the
   target's `tryFoldReadFromSlot` rewrote it to
   `reloadFromStack(physArg, offset)`) are deferred until no pending
   reg-to-reg move sources from the reload's destination — a reload
   doesn't write into a register the parallel copy still reads from.
4. Stack-write args (`movRspOffsetReg(slot, src)`) are emitted before
   any reg-to-reg moves clobber the source register holding the
   outgoing value.

The exit code is the deterministic sum-mod-256 of the helper outputs
plus the post-call uses of the live values.

```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(x Integer) returns Integer
	return x + 0
end 'opaque'

function combine6(a Integer, b Integer, c Integer, d Integer, e Integer, f Integer) returns Integer
	return try ((a xor b) + (c xor d)) + ((e xor f) + 1) otherwise panic("out of range")
end 'combine6'

function main() returns ExitCode
	let args = CommandLine.args()
	let seed = (try int.fromString(try args.get(1) otherwise "0") otherwise 0) as Integer
	// Six values live across the helper call. Each comes from an opaque
	// helper so the constant folder cannot fold them out. They are all
	// used after the call (the final `total` consumes each), forcing
	// them into long live ranges that cross the call boundary.
	let v1 = opaque(try seed + 11 otherwise panic("out of range"))
	let v2 = opaque(try seed + 22 otherwise panic("out of range"))
	let v3 = opaque(try seed + 33 otherwise panic("out of range"))
	let v4 = opaque(try seed + 44 otherwise panic("out of range"))
	let v5 = opaque(try seed + 55 otherwise panic("out of range"))
	let v6 = opaque(try seed + 66 otherwise panic("out of range"))
	// Call with six args in a permuted order — combine6(v6, v5, v4,
	// v3, v2, v1) forces a reverse mapping at the ABI boundary, which
	// is exactly the shape that pre-sequentialization emitDirectCall
	// could miscompile when the colorer aligned several of v1..v6 to
	// ABI parameter registers. The args are also reused after the
	// call so the colorer cannot collapse them into the ABI slots
	// permanently.
	let reversed = combine6(v6, b: v5, c: v4, d: v3, e: v2, f: v1)
	// Second call in a different rotation. With two calls back-to-back
	// the colorer's choices get exercised again under different live
	// sets — catches a fix that happens to work for the first call
	// but not when the post-call values land in different colorings.
	let rotated = combine6(v3, b: v1, c: v2, d: v6, e: v4, f: v5)
	let total = try reversed + rotated + v1 + v2 + v3 + v4 + v5 + v6 otherwise panic("out of range")
	let masked = total and 127
	return masked as ExitCode
end 'main'
```
```exitcode
33
```
