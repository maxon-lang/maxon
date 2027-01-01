---
feature: common-subexpression-elimination
status: experimental
keywords: [optimizer, codegen, cse, dominance, purity, register-pressure]
category: codegen
---
# Reusing a value the program already computed

## Documentation

`eliminateCommonSubexpressions` is the Std→Std pass that replaces a PURE computation whose operator
and operands the program has already evaluated on the way here with a read of that earlier result.
`x * 31 + y` written three times stops being three `imul`/`lea` pairs into three simultaneously-live
registers and becomes one.

It pays twice: fewer instructions, and a narrower live set for the chordal register allocator. ⚠ And
it can cost in that second column, which is what the call rule below is about.

### The operands have to be RUNTIME values, or the case tests the wrong pass

`foldConstants` runs two passes earlier and evaluates `const <op> const` outright, so a
repeated expression over literals is gone before this pass sees it. Every case below therefore feeds
its expression a value the compiler cannot see through — a parameter, a loop counter, an argument —
which is the only spelling that reaches this pass at all.

### What is a subject, and what is not

The roster is the dialect's — `classifyArithOperands`, shared with the two constant-folding passes —
plus the dialect's own `isPure`, which this pass is the first reader of:

- **`binOp`, `binOpImm`, `unaryOp`, `cmp`, `cmpImm`** are subjects. Two of them compute the same
  value when their operands, opcode/predicate and operand type all agree.
- **`div` and `mod` are NOT**, and the flag is honoured rather than reasoned around. They carry
  `isPure: false` because x64 `idiv` faults on a zero divisor and on `i64.min / -1`. Two divisions
  with equal operands do fault identically, so dropping the second is arguably safe — and a pass that
  special-cases its way past a purity flag is a pass that will be wrong about the next impure op
  somebody adds. ⚠ **There is no runtime discriminator for this one and the case below says so**: the
  only difference a wrong answer would make is how many times the program traps, and one trap ends it.
  The emitted code (`--emit-ir`) shows the two `idivReg`; nothing in the suite pins them.
- **A LOAD IS IN, as far as nothing may have written what it reads.** Two loads of one place are one across
  a store that writes another place and share a value with a store that writes that place: what a store
  may touch is told by its address alone, never by its type. A call, a join whose ways in disagree and
  the header of a loop that writes end what is known. A load that is merged keeps its value past the
  store, and where no register holds that value the place may be read again, as long as nothing on any
  path to its uses writes it, frees it or is a call.
- **FLOATS ARE IN**, and unlike constant folding that needs no argument about NaNs or signed zero:
  CSE changes no value, it reuses one the program already computed, so the bits are the bits the
  second `mulsd` would have produced.

### Dominance decides where a value is available, and a CALL decides whether reusing it is worth it

A candidate is compared only against expressions computed in blocks that DOMINATE it — exactly the
set whose values are available on every path reaching it. Sibling arms of an `if` do not dominate each
other, so an expression computed in one is not reused in the other.

⚠ **A CALL IS A BARRIER, and that rule is what keeps this pass from turning a compile into an
`E5001`.** The compiler REFUSES rather than spills when a loop needs more registers than the target has, so a
CSE that lengthens a live range is not "slower code", it is a compile error — and the ranges that cost
most are those crossing a call, which are confined to the five callee-saved registers x64-windows
leaves. Without the rule,
`generic-hash-table-regalloc/generic-hash-table-regalloc.witness-dispatch-inside-a-pressured-loop`
fails with `E5001 … needs 1 more register`, for ONE reused expression.

### Commutativity is a canonical ORDER, and it stops at the opcodes that have one

`a + b` and `b + a` are one expression; the pass puts the lower `ValueId` on the left so the two
compare equal. `a - b` and `b - a` are NOT, and the case below is what makes that a wrong ANSWER
rather than a wrong comment. Float `add`/`mul` are excluded from the reordering even though they are
commutative on real numbers: x64's `addsd`/`mulsd` answer with the destination operand's NaN, so a
swap can change which payload propagates.

## Tests

<!-- test: a-repeated-expression-is-computed-once -->
Three occurrences of `x * 31 + y` over runtime operands: the emitted code (`--emit-ir`) carries ONE
`imulRegRegImm32` where the source spells three, and the answer is the same either way, which is the
point.
```maxon
typealias Word = int(i64.min to i64.max)

function work(x Word, y Word) returns Word
	let a = try x * 31 + y otherwise panic("out of range")
	let b = try x * 31 + y otherwise panic("out of range")
	let c = try x * 31 + y otherwise panic("out of range")
	return try a + b + c otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	var seed = 0 as Word
	for i in 0 upto 4 'feed'
		seed = try seed + work(i, y: i + 1) otherwise panic("out of range")
	end 'feed'
	if seed != 588 'wrongSum'
		return 1
	end 'wrongSum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-dominating-block-supplies-the-value -->
The second occurrence is in a block the first DOMINATES, so it is reused across the block boundary —
and BOTH arms reuse it, which is what says the entry block's value is available on either path. The
loop is what keeps `x` and `y` runtime values; called with literals the whole function folds to a
`mov` and the case would pass without ever reaching this pass.
```maxon
typealias Word = int(i64.min to i64.max)

function pick(x Word, y Word) returns Word
	let base = try x * 31 + y otherwise panic("out of range")
	if y > 0 'positive'
		return try base + x * 31 + y otherwise panic("out of range")
	end 'positive' else 'negative'
		return try base * 2 - (x * 31 + y) otherwise panic("out of range")
	end 'negative'
end 'pick'

function main() returns ExitCode
	var seed = 0 as Word
	for i in 0 upto 4 'feed'
		seed = try seed + pick(i, y: i - 2) otherwise panic("out of range")
	end 'feed'
	if seed != 278 'wrongSum'
		return 1
	end 'wrongSum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-sibling-arm-does-not-supply-the-value -->
Neither arm of an `if` dominates the other, so the expression computed in one is NOT reused in the
other — both arms compute it. A pass that reused across siblings would be reading a value that is
not defined on the path it landed on; here the two arms differ in what they do with it, so the
answers are what would move.
```maxon
typealias Word = int(i64.min to i64.max)

function branchy(x Word, y Word) returns Word
	var out = 0 as Word
	if y > 0 'positive'
		out = try (x * 31 + y) * 2 otherwise panic("out of range")
	end 'positive' else 'negative'
		out = try (x * 31 + y) * 3 otherwise panic("out of range")
	end 'negative'
	return out
end 'branchy'

function main() returns ExitCode
	var seed = 0 as Word
	for i in 0 upto 4 'feed'
		seed = try seed + branchy(i, y: i - 2) otherwise panic("out of range")
	end 'feed'
	if seed != 458 'wrongSum'
		return 1
	end 'wrongSum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-commutative-pair-is-one-expression-and-a-subtraction-is-not -->
⭐ **THE DISCRIMINATING CASE FOR THE CANONICAL ORDER.** `a + b` and `b + a` are the same expression
and may be computed once. `a - b` and `b - a` are not, and reordering their operands would return one
where the other was asked for — so the second half fails with a distinct code if the commutativity
rule ever grows a `sub` arm.
```maxon
typealias Word = int(i64.min to i64.max)

function sums(a Word, b Word) returns Word
	return try (a + b) + (b + a) otherwise panic("out of range")
end 'sums'

function differences(a Word, b Word) returns Word
	return try (a - b) * 10 + (b - a) otherwise panic("out of range")
end 'differences'

function main() returns ExitCode
	var total = 0 as Word
	for i in 0 upto 4 'feed'
		total = try total + sums(i, b: i + 3) + differences(i, b: i + 3) otherwise panic("out of range")
	end 'feed'
	// `sums` is `4i + 6`; `differences` is `-30 + 3`, and it is `-33` rather than `-27` exactly when
	// `b - a` has been rewritten to `a - b`.
	if total != -60 'wrongTotal'
		return 1
	end 'wrongTotal'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-load-across-a-store-is-not-reused -->
⭐ **THE DISCRIMINATING CASE FOR MEMORY.** The same field is read, WRITTEN, and read again. A pass
that treated the second read as a recomputation of the first would hand back the stale value and the
sum would be 2 instead of 3 — which is why memory being `isPure: false` is a rule the roster enforces
rather than a note.
```maxon
typealias Word = int(i64.min to i64.max)

type Cell
	export var slot as Word

	static function create(slot Word) returns Cell
		return Self{slot: slot}
	end 'create'
end 'Cell'

function main() returns ExitCode
	var c = Cell.create(1)
	let before = c.slot
	c.slot = 2
	let after = c.slot
	if (try before + after otherwise panic("out of range")) != 3 'staleRead'
		return 1
	end 'staleRead'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-division-is-never-reused -->
Two identical divisions and two identical remainders over runtime operands. ⚠ **NOTHING AT RUN TIME
CAN TELL THE TWO ANSWERS APART, AND SAYING SO IS THE HONEST VERSION**: `div` is excluded because it
TRAPS, and the only observable difference a wrong reuse would make is how many times a faulting
program faults — which is once either way, because the first one ends it. The case checks the
arithmetic; the emitted code (`--emit-ir`) shows TWO `idivReg`, and nothing in the suite pins the exclusion.
```maxon
typealias Word = int(i64.min to i64.max)

// The divisor's type excludes zero, but a NEGATIVE dividend needs a signed division, which is spelled only
// through a `Word` divisor the compiler must treat as possibly zero — hence the `try`. The op is still impure.
typealias NonZeroWord = int(1 to i64.max)

function halves(a Word, b NonZeroWord) returns Word
	return try ((a / (b as Word))) + ((a / (b as Word))) + ((a mod (b as Word))) + ((a mod (b as Word))) otherwise panic("out of range")
end 'halves'

function main() returns ExitCode
	if halves(17, b: 5) != 10 'quotientAndRemainder'
		return 1
	end 'quotientAndRemainder'
	if halves(-17, b: 5) != -10 'negativeTruncatesTowardZero'
		return 2
	end 'negativeTruncatesTowardZero'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-float-expression-is-reused -->
Floats are subjects: CSE changes no value, it reuses one the program already computed, so the bits
are the bits the second `mulsd` would have produced. The answer is printed rather than only compared,
so a reuse that produced a different double would show in the output.
```maxon
typealias Real = float(f64.min to f64.max)

function energy(m Real, v Real) returns Real
	return (m * v * v) + (m * v * v)
end 'energy'

function main() returns ExitCode
	print("{energy(2.0, v: 3.0)}\n")
	print("{energy(0.5, v: -4.0)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
36.0
16.0
```

<!-- test: an-expression-across-a-call-is-recomputed -->
The register-pressure rule, in the shape it exists for: the two occurrences are separated by a CALL,
so the value is recomputed rather than carried across it in a callee-saved register. Nothing at run
time distinguishes the two codegens — the answer is the same — so only the emitted code (`--emit-ir`)
shows TWO `imulRegRegImm32` either side of the `callDirect`, and nothing in the suite pins it. What the case pins here is that the
program still answers correctly under the rule.
```maxon
typealias Word = int(i64.min to i64.max)

// RECURSIVE, so `inlineLeaves` refuses it and the call in `across` survives to be a barrier. A
// non-recursive body would be spliced into the caller and the case would silently lose its call —
// measured on the first cut of this spec, whose fragment showed no `callDirect` at all.
function noise(v Word) returns Word
	if v <= 0 'base'
		return 0
	end 'base'
	return try v + noise(v - 1) otherwise panic("out of range")
end 'noise'

function across(x Word, y Word) returns Word
	let first = try x * 31 + y otherwise panic("out of range")
	let middle = noise(first)
	return try first + middle + (x * 31 + y) otherwise panic("out of range")
end 'across'

function main() returns ExitCode
	var seed = 0 as Word
	for i in 0 upto 3 'feed'
		seed = try seed + across(i, y: i + 1) otherwise panic("out of range")
	end 'feed'
	if seed != 2905 'wrongSum'
		return 1
	end 'wrongSum'
	return 0
end 'main'
```
```exitcode
0
```
