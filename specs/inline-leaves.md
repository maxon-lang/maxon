---
feature: inline-leaves
status: experimental
keywords: [optimizer, inliner, leaf, codegen, panic, runtime]
category: codegen
---
# Inlining Tiny Leaf Functions

## Documentation

`inlineLeaves` is the Std→Std pass that replaces a direct call to a TINY LEAF function with a copy of
that function's body. It runs after `insertRangeChecks` and after `inlineManagedPrimitives` — last of
the three Std→Std splicing passes, for the reason below.

A callee is eligible when ALL of the following hold — computed ONCE per callee, on the body as it
stands BEFORE any splice, and memoised:

- its body contains **no call outside a cold block** (`call`, `tryCall`, `callIndirect`, `witnessCall`,
  `witnessTryCall`), and no terminator that calls — except that a **wrapper**, a body whose only such
  calls go to callees that stand (too large to splice, or settled as not a leaf), is eligible, and is
  spliced at a site only where the caller's frame and register pressure allow (`judgeSites`, shared with
  the called-once rule). A cold block is one reached only when a guard
  refuses, such as the slow arm `inlineManagedPrimitives` leaves in a checked `get` or `set`; its calls
  are copied verbatim, as the called-once rule copies every call. A retain, a release and a scope drop
  are parser-emitted calls, so the same rule covers them;
- it contains **no op the dialect marks `isUnsupportedInInlineBody`** except the two PANIC ops, which
  are copied like any other block (see `THE PANIC RULE` below) — so a `stackRecordAddr`, a `covPoint`
  and every OS primitive refuse the callee, and so does an `errorReturn` anywhere but a block's exit. The OS band carries the
  mark because it is `isCall: true` and `inlineOpRole` classifies it off the flag, where the only two
  answers are "body op" and "refused": a system op that is NOT a call is a body op like any other, which
  is what admits `memFill`, the two atomics and the per-OS-thread slot read;
- it has **no more than 24 body ops** (over all its blocks, terminators counted, the `param` ops not),
  or **no more than 32** when it holds a call in a cold block, cold ops counted. Raising the call-free
  budget to 32 grows code with no speed gain, and leaving cold ops uncounted leaves a body's cold part
  unbounded. 24 is measured rather than chosen: `regMaskContains` — the function this pass exists for — is 23 Std
  ops, because a shift whose count the compiler cannot fold carries the 6-op saturation `THE SHIFT RULE`
  emits at the Maxon tier, and its `int(0 to 63)` parameter adds a 9-op entry guard on top of that;
- it takes **no by-reference parameter**, and it does not run user code on its caller's stack;
- **its body was actually lowered.** A stdlib function no path from `main` reaches keeps its relocated
  blocks and gets none of its ops — not even its `param` ops — so it looks exactly like a zero-op leaf.
  A block still in `Terminator.unset` is what says "never written";
- it is **not the caller** — a self-recursive function is refused, and a mutually recursive pair is
  already refused by the leaf rule.

A direct `call` or `tryCall` site is rewritten; a `callIndirect`, `witnessCall` or `witnessTryCall` never
is. A site is refused when the callee's exits leave through a different return convention than it reads:
a `ret` read by a `tryCall`, an `errorReturn` read by a `call`, or both kinds of exit in one body.

### ⭐⭐ `__Raw.splicedAtEverySite()` — a body that overrules the BUDGET and nothing that would break it

A `runtime/` body may declare `__Raw.splicedAtEverySite()`. It says the body has no frame worth keeping:
the inliner must splice it into every one of its call sites whatever its size. It exists so a family a
BUILDER would emit inline can live in tier source instead — a builder splices its code at each site and
pays nothing, and a tier body reached by a call would pay the frame, the argument moves and the `ret` the
builder never paid.

**What it waives** is every judgement about what inlining is WORTH:

- the op budgets above;
- the called-once rule's register-pressure budget;
- the inline-frame-record rule, on the ground that a builder's spliced code never carried a frame record
  either — so a panic inside a copy prints the caller's frame on a target without them;
- the leaf rule's refusal of a call outside a cold block for ONE edge: a call into another body that
  declares the row.
  Those are spliced away callees-first, before either body is copied anywhere, which is bounded by the
  graph of declared rows being a DAG.

**What it may never waive** is every judgement about what inlining would BREAK, and each still refuses:
`splicingWouldWidenTheSafePoint`, a by-reference parameter, the green-thread stack guard, `ownFrame` (a
contradiction, refused at the declaration as E3157), an `isUnsupportedInInlineBody` op, and a
`RequiredFunctions` request for the body itself.

**A refusal is never silent.** `requireAlwaysSplicedBodiesAreGone` reads the SURVIVING module in
`BackendDispatch.buildBackend` and reports **E3158** at the body's declaration, naming the reference that
survived and the rule that refused — a cycle of declared rows among them. It is asked there rather than
inside this pass because a check the pass performs can see only the sites the pass reached.

The leaf rule is one of the inliner's TWO admission rules. The other — a function with exactly one
direct call site in the program is spliced regardless of size — is `specs/inline-called-once.md`,
which also holds the trace mechanism both rules share.

### ⭐ WHY IT RUNS AFTER `inlineManagedPrimitives`

`__managed_count(a)` is the one managed primitive `inlineManagedPrimitives` rewrites IN PLACE — into a
single `loadIndirect` of the record's `length@8`. Every accessor whose whole body is that one call is
therefore a body **holding a call** on its hot path until that pass has run, and the leaf rule refuses
one. Run
the other way round, this pass would refuse them one pass before the call stops existing, and on the
compiler's own self-compile accessors such as `Array.isEmpty`, `Parser.advance` and `String.byteLength`
— with about a hundred more `count`/`size` accessors of the same shape — would keep hundreds of direct
calls.

⭐ **THE ORDER COSTS THIS PASS NO CALLEE WHOSE `__managed_*` CALL IS ON ITS HOT PATH.**
`inlineManagedPrimitives` rewrites only bodies that hold a `__managed_*` CALL, and the leaf rule refuses
a call outside a cold block, so no such body is one this pass would have accepted. A body whose
`__managed_*` calls all sit in cold blocks can be a leaf before that pass runs, and its expansion can
grow the body past the 32-op budget.

**FOLLOW-UP ROUNDS, BOUNDED.** Eligibility is first decided on the pre-splice body. A function whose only
refusal was a direct call to another module function is re-measured once its calls have been spliced or
are known to stand,
and if it now fits it becomes a leaf in the next round and is spliced at the call sites the first walk
recorded — at most `MaxLeafFollowRounds` rounds. The budget is applied to the grown body, so a chain of
helpers can never pull a body larger than one leaf through it, and an eligible leaf is never spliced
into, so every copy of it is the body its eligibility was measured on.

### ⭐ THE PANIC RULE — how a ranged-parameter leaf is inlined without moving a stack trace

A ranged parameter's entry guard ends in an `osPanic` block, so nearly every small function with a
narrowed parameter or return would be excluded by a rule that refused to copy one. It is not refused:
a leaf's panic blocks are **copied with the rest of its body**, and every copied block carries its
INLINE SITE — the callee it came out of. The backend turns those tags into inline range records in
the `__inlframes` table behind `__symtable` and the frame printers walk them, so a panic from a copied block still prints
`in clampPct / in main / in mrt_start` off a frame that belongs to `main`. The mechanism is
`specs/inline-called-once.md`'s, and its cases are the gate on the trace; the two stderr cases below
are the leaf rule's own pins on it.

Stores make no difference to eligibility: a leaf with a store and a panic is copied whole, exactly as
one with stores and no panic is. `/` and `mod` are admitted for the same reason — a hardware fault's
address falls inside a range record too.

### What the splice does

The call's block is split at the site. The head keeps everything before the call; a CONTINUATION takes
everything after it, plus the block's whole exit; and the continuation's single block arg **IS the
call's original result id**, so no op after the site changes. The callee's blocks are copied as fresh
blocks tagged with the site, its `param i` maps to the site's argument `i` (a generic callee's trailing
layout / count / witness parameters are ordinary parameters and map the same way), and every `ret v`
becomes a branch to the continuation carrying `v`. At a `tryCall` its two block args are the result and
error-flag ids, and every `errorReturn(v, f)` becomes a branch carrying `(v, f)`.

## Tests

<!-- test: a-pure-leaf-is-inlined -->
A `regMaskContains`-shaped leaf: a ranged parameter (so it carries an entry guard and a panic block),
a shift and a mask, called from a loop. The mask 5 has bits 0 and 2 set, so two of the eight
iterations count.

```maxon
typealias RegNum = int(0 to 63)

typealias RegMask = int(0 to u64.max)

function maskContains(mask RegMask, regNum RegNum) returns bool
	return ((mask shr regNum) and 1) != 0
end 'maskContains'

function main() returns ExitCode
	let mask = 5
	var count = 0 as Count
	var i = 0 as Count
	while i < 8 'each'
		if maskContains(mask, regNum: i as RegNum) 'set'
			count = try count + 1 otherwise panic("out of range")
		end 'set'
		i = i + 1
	end 'each'
	return try count as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: the-inlined-guard-still-panics-with-the-callees-frame -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
⭐ **THE PANIC RULE'S GATE.** `clampPct` is a leaf whose entry guard panics, and the argument is the sum of
two `Percent`s — a value the compile-time half cannot fold, which wears `Percent` without proving it and
so reaches the parameter with no cast, crossing no door on the way: the guard that refuses it is the
CALLEE's own. The inlined guard
refuses the value from a panic block copied into `main`, and the block's inline site is what prints
`in clampPct` above `in main` — which is why this stderr is byte-identical to what the same program
prints with the pass disabled.

```maxon
typealias Percent = int(1 to 100)

function clampPct(x Percent) returns Percent
	return x
end 'clampPct'

function main() returns ExitCode
	let low = (CommandLine.args().count() + 59) as Percent
	return clampPct(low + low) as ExitCode
end 'main'
```
```exitcode
2
```
```stderr
panic at the-inlined-guard-still-panics-with-the-callees-frame.test:4: Range check failed: value outside typealias 'Percent'
Stack trace:
  in clampPct
  in main
  in mrt_start
```

<!-- test: a-leaf-relying-on-declined-cascades-keeps-them-at-an-unproven-site -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
A leaf that fits its op budget only because its entry cascades are not counted is spliced where the caller
proves every argument and stays a call anywhere else, so the cascade it keeps is still the one that refuses.
`blend` is called twice, so the called-once rule does not admit it. The first call passes literals the `Stride`
range contains. In the second, `p` is the sum of five `Stride`s: a value the compiler wears `Stride` on without
proving it, which is at least `5` at run time. That call is not spliced, and the callee's own guard refuses the
argument from `blend`'s frame.

```maxon
typealias Word = bits(64)

typealias Stride = int(1 to 4)

function blend(a Word, b Word, p Stride, q Stride, r Stride) returns Word
	let x = (a shl p) xor (b shr q)
	let y = (b shl q) xor (a shr r)
	let z = (x and y) or (x xor y)
	return (z shl r) xor ((x shr p) and (y shr q))
end 'blend'

function main() returns ExitCode
	let s = (CommandLine.args().count() + 1) as Stride
	let wide = s + s + s + s + s
	if blend(0xF0, b: 0x0F, p: 1, q: 2, r: 3) != 3864 'proven'
		return 2
	end 'proven'
	if blend(0xF0, b: 0x0F, p: wide, q: 2, r: 3) == 0 'zero'
		return 3
	end 'zero'
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-leaf-relying-on-declined-cascades-keeps-them-at-an-unproven-site.test:5: Range check failed: value outside typealias 'Stride'
Stack trace:
  in blend
  in main
  in mrt_start
```

<!-- test: a-leaf-with-a-store-is-copied-whole -->
A `ValueMinter.mint`-shaped leaf — read a field, add one, write it back — has a store and no panic, so
it is copied whole. Called three times in ONE block, which is also the shape a carve-then-rewalk splice
would copy the block's tail three times for.

```maxon
typealias Integer = int(i64.min to i64.max)

type Minter
	export var next as Integer

	static function create() returns Self
		return Self{next: 0}
	end 'create'

	function mint(mutates self) returns Integer
		let id = self.next
		self.next = try self.next + 1 otherwise panic("out of range")
		return id
	end 'mint'
end 'Minter'

function main() returns ExitCode
	var m = Minter.create()
	let a = m.mint()
	let b = m.mint()
	let c = m.mint()
	return try (a + b + c + 39) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-leaf-with-a-store-and-a-panic-is-inlined -->
`record` writes a field AND carries a ranged parameter's panic block. The panic block is copied with
its inline site rather than re-run through the call, so the store runs once and the leaf is spliced
at both sites like any other.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Percent = int(0 to 100)

type Meter
	export var level as Integer

	static function create() returns Self
		return Self{level: 0}
	end 'create'

	function record(mutates self, p Percent) returns Integer
		self.level = try self.level + (p as Integer) otherwise panic("out of range")
		return self.level
	end 'record'
end 'Meter'

function main() returns ExitCode
	var m = Meter.create()
	let first = m.record(40)
	let second = m.record(2)
	return try (second - first + 40) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-identity-leaf-returns-its-argument -->
`return a` — the result is a PARAMETER, so the continuation's block arg carries the site's ARGUMENT
value rather than anything the copy defines.

```maxon
typealias Integer = int(i64.min to i64.max)

function identity(a Integer) returns Integer
	return a
end 'identity'

function main() returns ExitCode
	return try identity(42) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-void-leaf -->
A void leaf writes a module-level `var`. Its continuation takes NO block arg — there is no result to
carry — and its `retVoid` becomes a bare branch.

```maxon
typealias Integer = int(i64.min to i64.max)

function bump(n Integer, mutates total Integer)
	total = try total + n otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var total = 0 as Integer
	bump(40, total: total)
	bump(2, total: total)
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: two-returns -->
A branchy leaf with two `return`s gives the continuation TWO incoming edges, each carrying its own
value into the same block arg. Two sites in one block as well.

```maxon
typealias Integer = int(i64.min to i64.max)

function pick(a Integer) returns Integer
	if a > 10 'big'
		return 4
	end 'big'
	return 2
end 'pick'

function main() returns ExitCode
	return try (pick(50) * 10 + pick(1)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-recursive-tiny-function-is-not-inlined -->
A self-call is a call, so the function is not a leaf and nothing is spliced — into its caller or into
itself. It still runs.

```maxon
typealias Integer = int(i64.min to i64.max)

function countDown(n Integer) returns Integer
	if n <= 0 'done'
		return 0
	end 'done'
	return try countDown(n - 1) + 1 otherwise panic("out of range")
end 'countDown'

function main() returns ExitCode
	return try countDown(42) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-throwing-tiny-function-is-inlined -->
A throwing body leaves through `errorReturn` and its sites are `tryCall`s; the splice carries the result
and the error flag to the continuation, so the caller's `otherwise` still sees the success value or the
thrown case, whichever way the copied body left.

```maxon
typealias Integer = int(i64.min to i64.max)

enum HalveError implements Error
	negative
	tooLarge
end 'HalveError'

function halve(n Integer) returns Integer throws HalveError
	if n < 0 'negative'
		throw HalveError.negative
	end 'negative'
	if n > 1000 'large'
		throw HalveError.tooLarge
	end 'large'
	return n / 2
end 'halve'

function classify(n Integer) returns Integer
	let half = try halve(n) otherwise (e) 'refused'
		match e 'which'
			negative then return 1000
			tooLarge then return 2000
		end 'which'
	end 'refused'
	return half
end 'classify'

function main() returns ExitCode
	let direct = try halve(84) otherwise 0
	if direct != 42 'directWrong'
		return 1
	end 'directWrong'
	if classify(10) != 5 'successWrong'
		return 2
	end 'successWrong'
	if classify(-3) != 1000 'negativeWrong'
		return 3
	end 'negativeWrong'
	if classify(5000) != 2000 'largeWrong'
		return 4
	end 'largeWrong'
	return direct as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: a-generic-leaf -->
A `Map.count`-shaped accessor on a type declared with `uses`: ONE shared body, reached from two
instantiations. Its trailing LAYOUT-DESCRIPTOR parameter is an ordinary parameter and maps to the
site's argument like any other — which is what the two `__il_body` blocks in the emitted code say, one per
instantiation, each carrying that instantiation's own `__layout_Box_*` address in.

⚠ **IT READS A FIELD OF A CONCRETE TYPE, AND THAT IS THE WHOLE DIFFERENCE FROM `get() returns T`.**
Handing back the type PARAMETER makes the body retain it — `call __retain_type_param`, since `T` may be
managed — and a body with a call is not a leaf. So the shape that inlines is the accessor whose ANSWER
is concrete, however generic the record holding it is; on the self-compile, `Map.count` and
`Set.count` are exactly this and both reach zero call sites.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

type Box uses T
	export var value as T
	export var weight as Integer

	static function create(v T, weight Integer) returns Self where T implements Copyable
		return Self{value: v.clone(), weight: weight}
	end 'create'

	function weightOf() returns Integer
		return self.weight
	end 'weightOf'
end 'Box'

typealias IntBox = Box with Integer

typealias ByteBox = Box with Byte

function main() returns ExitCode
	let a = IntBox.create(7, weight: 40)
	let b = ByteBox.create(2 as Byte, weight: 2)
	return try (a.weightOf() + b.weightOf()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-byte-typed-leaf -->
A narrow `StdType` through the value column: the parameter is a `Byte`, so the callee carries the
two-bound entry guard and its panic block, and it is pure.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

function doubled(b Byte) returns Integer
	return b + b
end 'doubled'

function main() returns ExitCode
	return try doubled(21) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: a-float-leaf -->
An `f64` parameter and an `f64` return travel through the same column and the same continuation block
arg — whose TYPE is the callee's return type, which is what puts the value in the right register file.

```maxon
function scale(x Real) returns Real
	return x * 2.0
end 'scale'

function main() returns ExitCode
	return try trunc(scale(21.0)) as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
42
```

<!-- test: a-function-whose-calls-are-all-spliced-away-is-a-leaf-in-the-next-round -->
`inner` is a leaf and is spliced into `outer`. `outer` held a call when eligibility was first decided, and
holds none once `inner` is spliced into it, so a follow-up round takes it for a leaf and splices it into
`main` too.

```maxon
typealias Integer = int(i64.min to i64.max)

function inner(a Integer) returns Integer
	return try a + 1 otherwise panic("out of range")
end 'inner'

function outer(a Integer) returns Integer
	return try inner(a) * 2 otherwise panic("out of range")
end 'outer'

function main() returns ExitCode
	return try outer(20) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-accessor-that-becomes-a-leaf-after-the-managed-rewrite-is-inlined -->
⭐ **THE PASS ORDER DECIDES IT.** `Array.isEmpty`'s whole body is one call to `__managed_count`, which
`inlineManagedPrimitives` rewrites in place into a single `loadIndirect`. Ordered before that pass this
one would see a body holding a call and refuse it; ordered after, the accessor is a two-op leaf and both
call sites are spliced. The emitted code (`--emit-ir`) shows it, and nothing in the suite pins it: `main`
holds no `callDirect Array.isEmpty`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	if not a.isEmpty() 'startsEmpty'
		return 1
	end 'startsEmpty'
	a.push(42)
	if a.isEmpty() 'nowHoldsOne'
		return 2
	end 'nowHoldsOne'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: a-whole-loop-over-an-array-becomes-a-leaf -->
⭐ The order reaches further than the `count` accessors: a `for v in a` over a concrete
`Array with Integer` is CALL-FREE (a known stride needs no fork and no slow arm), so a function whose only
calls were the loop's own element access is a leaf too. `total` is spliced into `main`, frame and all.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function total(a IntArray) returns Integer
	var t = 0 as Integer
	for v in a 'each'
		t = try t + v otherwise panic("out of range")
	end 'each'
	return t
end 'total'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(20)
	a.push(22)
	return try total(a) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: the-panic-rule-holds-when-the-argument-is-an-inlined-element -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
⭐ **THE PANIC RULE, UNDER THAT ORDER.** The value the inlined guard tests is an ELEMENT, produced
by the access `inlineManagedPrimitives` has already expanded into this loop — so the splice reads a
value that pass wrote, in a block it shaped. The guard still refuses it, the copied panic block still
carries `clampPct` as its inline site, and the trace still names `clampPct` above `main`.

The argument is an element added to itself: the element is a `Percent`, and `v + v` wears `Percent` without
proving it, so the only guard it meets is the callee's.

```maxon
typealias Percent = int(0 to 100)

function clampPct(x Percent) returns Percent
	return x
end 'clampPct'

function main() returns ExitCode
	let a = [60 as Percent, 50 as Percent]
	var last = 0 as Percent
	for v in a 'each'
		last = clampPct(v + v)
	end 'each'
	return last as ExitCode
end 'main'
```
```exitcode
2
```
```stderr
panic at the-panic-rule-holds-when-the-argument-is-an-inlined-element.test:4: Range check failed: value outside typealias 'Percent'
Stack trace:
  in clampPct
  in main
  in mrt_start
```

<!-- test: a-panic-inside-a-body-spliced-twice-names-every-frame -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
`clampPct` is a leaf spliced into `doubled`; `doubled` then holds no call, is taken for a leaf in the next round and is spliced into `main`'s two sites. The `Percent` guard of `clampPct` fires in the twice-spliced copy, and the trace still names `clampPct`, `doubled` and `main`, exactly as the calls did.

```maxon
typealias Percent = int(0 to 100)

function clampPct(x Percent) returns Percent
	return x
end 'clampPct'

function doubled(x Percent) returns Percent
	return clampPct(x + x)
end 'doubled'

function main() returns ExitCode
	let values = [20 as Percent, 30 as Percent, 60 as Percent]
	var last = 0 as Percent
	for v in values 'each'
		last = doubled(v)
	end 'each'
	let again = doubled(last)
	return again as ExitCode
end 'main'
```
```exitcode
2
```
```stderr
panic at a-panic-inside-a-body-spliced-twice-names-every-frame.test:4: Range check failed: value outside typealias 'Percent'
Stack trace:
  in clampPct
  in doubled
  in main
  in mrt_start
```

<!-- test: a-pair-leaf-with-two-returns-gives-the-same-pair-through-either-exit -->
`pick` returns a pair on two exits. Its pair must come back the same through either one, whether `pick` is a call or is spliced.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerPair = (Integer, Integer)

function pick(flag Integer, a Integer, b Integer) returns IntegerPair
	if flag > 0 'first'
		return (try a + 1 otherwise panic("out of range"), b)
	end 'first'
	return (b, try a + 2 otherwise panic("out of range"))
end 'pick'

function main() returns ExitCode
	var lo = 1 as Integer
	var hi = 2 as Integer
	for step in 0 upto 100 'rounds'
		let (x, y) = pick(step - 50, a: lo, b: hi)
		lo = y
		hi = x
	end 'rounds'
	let (p, q) = pick(lo, a: hi, b: lo)
	return ((try p + q otherwise panic("out of range")) and 127) as ExitCode
end 'main'
```
```exitcode
27
```

<!-- test: error.an-inlined-element-of-a-let-literal-outside-the-callee-range-is-refused -->
The element of a `let` literal is checked at each use like the literal it was written as, whichever way the loop over it is expanded: `101` reaches `clampPct`'s `Percent` slot and is refused where it is written.
```maxon
typealias Percent = int(0 to 100)

function clampPct(x Percent) returns Percent
	return x
end 'clampPct'

function main() returns ExitCode
	let a = [101]
	var last = 0 as Percent
	for v in a 'each'
		last = clampPct(v)
	end 'each'
	return last as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:10: Value 101 is outside the range of 'Percent' (int(0 to 100)) — 'Percent' does not hold every value of 'int(101 to 101)': cast it with 'as Percent', which fails or converts a value outside 'Percent', or give it a type that 'Percent' holds
```

<!-- test: a-loop-whose-element-access-keeps-a-slow-arm-is-not-a-leaf -->
⛔ **THE CONTROL, AND IT IS THE SAME SOURCE AS `a-whole-loop-over-an-array-becomes-a-leaf` WITH ONE
TYPE CHANGED.** A `Byte` element is stamped 1, and the element-access plan for a byte stamp is `runtimeFork` — both
width arms AND the slow arm holding `__managed_get_unchecked`. So this loop still holds a call after the
managed rewrite, `totalBytes` is not a leaf, and `main` calls it. What the order decides is which
bodies stop holding a call, not what a leaf is.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Bytes = Array with Byte

function totalBytes(b Bytes) returns Integer
	var t = 0 as Integer
	for v in b 'each'
		t = try t + (v as Integer) otherwise panic("out of range")
	end 'each'
	return t
end 'totalBytes'

function main() returns ExitCode
	var b = Bytes.create(0)
	b.push(20 as Byte)
	b.push(22 as Byte)
	return try totalBytes(b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.a-body-that-asks-to-be-spliced-where-it-may-not-be-is-refused -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
<!-- positions: moved -->
⛔⛔ **THE ROW OVERRIDES WHAT INLINING IS WORTH AND NEVER WHAT IT WOULD BREAK, AND THIS IS THE CASE THAT
HOLDS THE SECOND HALF.** `__probe_unowned` is compiler-owned scaffolding and `probeUnowned` is not, so
`InlineLeaves.splicingWouldWidenTheSafePoint` refuses the splice: `__symtable` carries ONE safe-point flag
per SYMBOL, and the copied bytes would sit inside a symbol the predicate answers PREEMPTIBLE for. The row
does not lift that, and must not.

⛔⛔ **WHAT IS UNDER TEST IS THAT THE REFUSAL IS LOUD.** A compiler that quietly left the call would be
green on every case in this file, and a family ported on the strength of the
row would ship at exactly the cost the port was written to remove — with nothing anywhere saying so. The
report names the body, the reference that survived and the rule that refused, and it is positioned at the
declaration that has to change.

⚠ **`probeUnowned` IS CALLED TWICE SO THE REPORT NAMES THE SAME CALLER ON EVERY LANE.** With one site the
called-once rule moves it into `main` where the target records inline frames and leaves it where the target
does not, and the sentence would then differ between x64 and wasm for a reason that has nothing to do with
the row. The report reads the module as it IS rather than as it was written, which is the point of asking
after the last round — so a case pinning it has to fix what that module looks like.

⚠ **IT IS ASKED OF THE FINISHED MODULE** (`InlineLeaves.requireAlwaysSplicedBodiesAreGone`, called from
`BackendDispatch.buildBackend` beside the emitted-call arity gate), not inside the inliner. A check the
pass performs can see only the sites the pass reached, so the next narrowing of an optimization would take
the detector away with it.
```maxon
// --- runtime-file: Probe.maxon
function __probe_unowned(seed ExitCode) returns ExitCode
	__Raw.splicedAtEverySite()
	return seed + 1
end '__probe_unowned'
// --- stdlib-overlay: core/Interfaces.maxon
export function probeUnowned(seed ExitCode) returns ExitCode
	return __probe_unowned(seed)
end 'probeUnowned'
// --- file: main.maxon
function main() returns ExitCode
	return probeUnowned(0) + probeUnowned(1)
end 'main'
```
```maxoncstderr
error E3158: <fragment>:3:10: '__probe_unowned' declares '__Raw.splicedAtEverySite()', so it must be left at no call site, but 'probeUnowned' still calls it: it is the compiler's own scaffolding and its caller is not, so the spliced bytes could be stopped where the callee never may be. The row overrides the inliner's cost rules — the op budget, the pressure budget, the inline-frame-record rule — and never its correctness rules, so a body one of those refuses is a body that must not declare it
```

<!-- test: error.a-cycle-of-bodies-that-ask-to-be-spliced-is-refused -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
<!-- positions: moved -->
⛔⛔ **THE ROW BUYS ONE CASCADE — A BODY DECLARING IT MAY CALL ANOTHER — AND A CYCLE IS WHERE THAT
CASCADE HAS NO END.** Splicing any member of one would nest a body inside itself, so no member can be
spliced away and every one of them keeps a call its author was promised would not exist.

⛔ **IT IS DETECTED EXACTLY AND REFUSED, NEVER CAPPED.** A fixpoint with an iteration limit would splice
some number of levels, leave a call standing at the boundary and report nothing — a silent wrong answer at
precisely the edge this row cannot afford one. The search is over the graph of declared rows alone, which
is the tier's own handful of bodies, and the report renders the ring.

⚠ Neither body is called once, so the called-once rule does not collapse the pair ahead of the leaf rule
and the cycle the report names is the one the source wrote.
```maxon
// --- runtime-file: Probe.maxon
function __probe_cycle_a(seed MachineWord) returns MachineWord
	__Raw.splicedAtEverySite()
	return __probe_cycle_b(seed) + __probe_cycle_b(seed + 1)
end '__probe_cycle_a'

function __probe_cycle_b(seed MachineWord) returns MachineWord
	__Raw.splicedAtEverySite()
	return __probe_cycle_a(seed) + 2
end '__probe_cycle_b'

function __probe_cycle_entry(seed ExitCode) returns ExitCode
	return __probe_cycle_a(seed as MachineWord) as ExitCode
end '__probe_cycle_entry'
// --- stdlib-overlay: core/Interfaces.maxon
export function probeCycle(seed ExitCode) returns ExitCode
	return __probe_cycle_entry(seed)
end 'probeCycle'
// --- file: main.maxon
function main() returns ExitCode
	return probeCycle(0)
end 'main'
```
```maxoncstderr
error E3158: <fragment>:9:10: '__probe_cycle_b' declares '__Raw.splicedAtEverySite()', so it must be left at no call site, but '__probe_cycle_a' still calls it: it lies on a cycle of bodies declaring the row — '__probe_cycle_b' calls '__probe_cycle_a' calls '__probe_cycle_b' — so splicing any member would nest a body inside itself. The row overrides the inliner's cost rules — the op budget, the pressure budget, the inline-frame-record rule — and never its correctness rules, so a body one of those refuses is a body that must not declare it
```

<!-- test: error.a-body-holding-an-op-the-splice-cannot-copy-is-refused -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
<!-- positions: moved -->
⛔ **THE THIRD CORRECTNESS RULE THE ROW DOES NOT LIFT: the dialect's own `isUnsupportedInInlineBody`.**
`__Raw.scratch` lowers to a `stackRecordAddr`, which names a slot of the function that OWNS it — copied
into a caller it would address the caller's frame instead. That is a wrong answer rather than a cost, so
the splice refuses and the promise cannot be kept.

⚠ The reason the report gives is the op's own refusal, not a generic one: the body is walked and the first
op that puts it outside the rule is what the sentence names.
```maxon
// --- runtime-file: Probe.maxon
function __probe_unhonourable(seed MachineWord) returns MachineWord
	__Raw.splicedAtEverySite()
	return __Raw.loadWord(__Raw.scratch(8), offset: 0) + seed
end '__probe_unhonourable'

function __probe_unhonourable_entry(seed ExitCode) returns ExitCode
	return __probe_unhonourable(seed as MachineWord) as ExitCode
end '__probe_unhonourable_entry'
// --- stdlib-overlay: core/Interfaces.maxon
export function probeUnhonourable(seed ExitCode) returns ExitCode
	return __probe_unhonourable_entry(seed)
end 'probeUnhonourable'
// --- file: main.maxon
function main() returns ExitCode
	return probeUnhonourable(0)
end 'main'
```
```maxoncstderr
error E3158: <fragment>:3:10: '__probe_unhonourable' declares '__Raw.splicedAtEverySite()', so it must be left at no call site, but '__probe_unhonourable_entry' still calls it: it holds an op the splice cannot copy. The row overrides the inliner's cost rules — the op budget, the pressure budget, the inline-frame-record rule — and never its correctness rules, so a body one of those refuses is a body that must not declare it
```

<!-- test: a-body-that-asks-to-be-spliced-may-try-another-that-does -->
<!-- skip: language difference: modules are Go's, so an unmarked declaration is its module's alone and an export reaches the tree of its module's parent, where maxon's unmarked declaration reaches its directory's subtree and its export the whole project (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
A `tryCall` is a site the splice rewrites, so a throwing body declaring the row may `try` another: the
edge is spliced away callees-first like a plain call's, and the thrown case still reaches the caller.
Each body has two sites, so the called-once rule does not collapse the pair ahead of the leaf rule.
```maxon
// --- runtime-file: Probe.maxon
enum ProbeError implements Error
	tooLarge
end 'ProbeError'

function __probe_checked(seed MachineWord) returns MachineWord throws ProbeError
	__Raw.splicedAtEverySite()
	if seed > 1000 'tooLarge'
		throw ProbeError.tooLarge
	end 'tooLarge'
	return seed + 1
end '__probe_checked'

function __probe_checked_twice(seed MachineWord) returns MachineWord throws ProbeError
	__Raw.splicedAtEverySite()
	let low = try __probe_checked(seed)
	let high = try __probe_checked(seed + 1)
	return low + high - seed - 1
end '__probe_checked_twice'

function __probe_checked_entry(seed Count) returns ExitCode
	let first = try __probe_checked_twice(seed as MachineWord) otherwise 99
	let second = try __probe_checked_twice(seed as MachineWord) otherwise 99
	if first != second 'disagree'
		return 0
	end 'disagree'
	return first as ExitCode
end '__probe_checked_entry'
// --- stdlib-overlay: core/Interfaces.maxon
export function probeChecked(seed Count) returns ExitCode
	return __probe_checked_entry(seed)
end 'probeChecked'
// --- file: main.maxon
function main() returns ExitCode
	if probeChecked(2000) != 99 'thrownCaseLost'
		return 1
	end 'thrownCaseLost'
	return probeChecked(40)
end 'main'
```
```exitcode
42
```
