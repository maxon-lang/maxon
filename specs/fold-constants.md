---
feature: fold-constants
status: experimental
keywords: [optimizer, codegen, constant, fold, overflow, shift, branch]
category: codegen
---
# Evaluating `const <op> const`

## Documentation

The fold pass is the optimizer's pass that evaluates an operation whose operands are all constant and
replaces it with the answer, and that folds a branch on a known condition into a jump. `3 * 31 + 4` stops
being a multiplication and an addition and becomes the constant 97.

The invariant the pass keeps is that **a program that is folded fails exactly where and as it failed
before.** Arithmetic is checked, and which check fires first, and so which error a `try` sees, is part of
the program's meaning. A check is removed only where its operands are constants that pass it; where they
fail it, the failure is taken where it was.

### The expressions it exists for are the ones the parser never saw

`2 + 3 * 4` written as such is a constant of the front end long before this pass. What the pass folds is
what inlining makes constant: a call of a small function is replaced by a copy of its body with the
caller's literal arguments for the parameters, so `scale(3, b: 4)` becomes `3 * 31 + 4` in the caller:
three constant operations that were parameters when the program was parsed.

Every case below therefore hands its literals to a **small function** and checks the answer. That is not
decoration: it is the spelling that reaches this pass.

### A wrong fold is a wrong exit code, not a silent pass

Each case compares the folded answer against the value the operation produces and returns a distinct
non-zero code when the two disagree, so a fold that computed the wrong number picks the arm that fails
rather than passing quietly.

### What it must not answer for, and why each is separate

- **`/` and `mod` by zero fail.** A folder that answered for `10 / 0` would replace a catchable failure with
  a number; the division stays, and its failure is `divisionByZero`.
- **Overflow fails.** Signed arithmetic does not wrap, saturate or widen: `i64.max + 1` is past the
  range of its type and fails with `overflow`, and a fold that answered `i64.min` would be a wrong answer
  that is invisible on every input but the edges.
- **A shift whose result is past its type fails, and a negative count fails as `negativeShift`.** Inside the
  type, the answer is the shift's own. A negative count has no answer to fold.
- **A range check still runs.** Folding produces a value; it does not decide whether that value meets a
  ranged typealias, and the failure of the cast must still come at the same place.

### Floats fold, and a fold answers what the instruction answers

A float operation on constants is evaluated to the bits the instruction would produce: `+ - * /`,
the comparisons, `min` and `max`, `abs`, `sqrt` and the rounding functions, and the conversions between
integers and floats. A float division by zero does not fail: it answers the signed infinity, `inf` for
`+0.0` and `-inf` for `-0.0`. An operation that passes the largest float answers infinity, and the sign of
a zero is kept (`-0.0 + 0.0` is `+0.0`, and a negation flips the sign bit). A truncation whose answer is no `i64`, of a
NaN, an infinity or a magnitude at or above `2^63`, answers `i64.min` on every target, which is what the instruction
answers there too (`a-truncation-past-the-i64-range-answers-the-least-word`).

### The constant `if` costs nothing

A branch on a known condition becomes a jump and the arm that is not taken is removed. The program does
what the taken arm does; a fold that picked the wrong arm returns another exit code.

## Tests

<!-- test: an-expression-inlining-made-constant-is-evaluated -->
The shape the row was opened for: three constant operations the parser could not see, because at
parse time they were a parameter, a literal and a parameter.
```maxon
typealias Word = int(i64.min to i64.max)

function scale(a Word, b Word) returns Word
	return try a * 31 + b otherwise panic("out of range")
end 'scale'

function main() returns ExitCode
	if scale(3, b: 4) != 97 'value'
		return 1
	end 'value'
	if scale(0, b: 0) != 0 'zero'
		return 2
	end 'zero'
	if scale(-2, b: 5) != -57 'negative'
		return 3
	end 'negative'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: overflow-at-the-word-edges-fails-exactly-where-the-operation-does -->
The four edges. Signed arithmetic does not wrap: a result past `i64.max` or below `i64.min` fails with
`overflow`, even at the full word. A fold that wrapped (`i64.max + 1` as `i64.min`), saturated at
`i64.max`, or widened to a bigger type would answer where the operation fails, and the `otherwise` arm
would stop firing. `i64.max * 3` is the one that is neither a saturation nor a sign flip. The three
operations just inside each edge still answer.
```maxon
typealias Word = int(i64.min to i64.max)

function add(a Word, b Word) returns Word throws ArithmeticError
	return try a + b
end 'add'

function sub(a Word, b Word) returns Word throws ArithmeticError
	return try a - b
end 'sub'

function mul(a Word, b Word) returns Word throws ArithmeticError
	return try a * b
end 'mul'

function main() returns ExitCode
	if (try add(i64.max, b: 1) otherwise -77) != -77 'addPastTheMaximumFails'
		return 1
	end 'addPastTheMaximumFails'
	if (try sub(i64.min, b: 1) otherwise -77) != -77 'subPastTheMinimumFails'
		return 2
	end 'subPastTheMinimumFails'
	if (try mul(i64.min, b: -1) otherwise -77) != -77 'negateMinFails'
		return 3
	end 'negateMinFails'
	if (try mul(i64.max, b: 3) otherwise -77) != -77 'mulPastTheMaximumFails'
		return 4
	end 'mulPastTheMaximumFails'
	if (try add(9223372036854775806, b: 1) otherwise -77) != i64.max 'addToTheMaximumAnswers'
		return 5
	end 'addToTheMaximumAnswers'
	if (try sub(-9223372036854775807, b: 1) otherwise -77) != i64.min 'subToTheMinimumAnswers'
		return 6
	end 'subToTheMinimumAnswers'
	if (try mul(3074457345618258602, b: 3) otherwise -77) != 9223372036854775806 'mulJustInsideAnswers'
		return 7
	end 'mulJustInsideAnswers'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-negation-of-a-constant-is-evaluated -->
`-a` and `not a` are the one-operand shapes: a parameter that a small function negates becomes a
constant once the call is inlined with the caller's literal. The answer is the operation's own, so
`-42` is `-42` and `not 0` is `-1`. `i64.min` negated is past `i64.max` and fails with `overflow`, as
the operation does, where a wrapping fold would answer `i64.min`.
```maxon
typealias Word = int(i64.min to i64.max)

function negate(a Word) returns Word throws ArithmeticError
	return try -a
end 'negate'

function complement(a Word) returns Word
	return not a
end 'complement'

function main() returns ExitCode
	if (try negate(42) otherwise 77) != -42 'negative'
		return 1
	end 'negative'
	if (try negate(-9223372036854775808) otherwise 77) != 77 'minimumFails'
		return 2
	end 'minimumFails'
	if complement(0) != -1 'allOnes'
		return 3
	end 'allOnes'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-shift-gives-its-value-inside-its-range-and-fails-outside-it -->
The two readings of a shift, in one program. Counts 62 and 63 are inside the 64-bit word, but `1 shl 62`
is the last result that `Word` holds: `1 shl 63` is past `i64.max` and fails with `overflow`, as do
the counts 64 and 100, where a wrapping or a masking fold would answer `i64.min` or `0`. **The fold and the
shift at run time must give the same answer**: every failure below is the failure of the operation.

The full unsigned range holds `1 shl 63`, as does a shift between two constants. The signed
minimum is also an exact constant result. A zero left operand fits at every nonnegative count.

The right shifts fill with the sign: `-8 shr 70` is the sign, `-1`, and `8 shr 70` is `0`. A count past
the width never fails there.

The negative count is the check that discriminates, and it lives in the sibling case below, since a
negative count is a failure of its own (`negativeShift`) and not an overflow.
```maxon
typealias Word = int(i64.min to i64.max)

typealias ShiftCount = int(0 to 200)

typealias Quantity = int(0 to u64.max)

function shiftUnsigned(v Quantity, n ShiftCount) returns Quantity throws ArithmeticError
	return try v shl n
end 'shiftUnsigned'

function shiftLeft(v Word, n ShiftCount) returns Word throws ArithmeticError
	return try v shl n
end 'shiftLeft'

function shiftRight(v Word, n ShiftCount) returns Word
	return v shr n
end 'shiftRight'

function main() returns ExitCode
	if (try shiftLeft(1, n: 62) otherwise 77) != 4611686018427387904 'inRange'
		return 1
	end 'inRange'
	if (try shiftLeft(1, n: 63) otherwise 77) != 77 'pastTheMaximumFails'
		return 2
	end 'pastTheMaximumFails'
	if (try shiftLeft(1, n: 64) otherwise 77) != 77 'firstCountPastTheWidthFails'
		return 3
	end 'firstCountPastTheWidthFails'
	if (try shiftLeft(1, n: 100) otherwise 77) != 77 'wellPastTheWidthFails'
		return 4
	end 'wellPastTheWidthFails'
	if shiftRight(-8, n: 1) != -4 'signFillingInWindow'
		return 5
	end 'signFillingInWindow'
	if shiftRight(-8, n: 70) != -1 'signFillingPastTheWidth'
		return 6
	end 'signFillingPastTheWidth'
	if shiftRight(8, n: 70) != 0 'zeroFillingPastTheWidth'
		return 7
	end 'zeroFillingPastTheWidth'
	let top = 1 shl 63
	if top != 9223372036854775808 or (try shiftUnsigned(1, n: 63) otherwise 0) != top 'unsigned'
		return 8
	end 'unsigned'
	if (-1) shl 63 != i64.min or (-1) shl 0 != -1 'signed'
		return 9
	end 'signed'
	if 0 shl 64 != 0 or 0 shl u64.max != 0 'zero'
		return 10
	end 'zero'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-negative-count-is-not-folded-and-fails-at-run-time -->
The other half of the shift rule, and the discrimination is that this program compiles at all. A
negative literal becomes a constant once the call is inlined, and a folder must not answer for it: the
shift by `-1` fails with `negativeShift`, which a `try` block hands to its handler. The handler names
the failure, so an `overflow` or a computed answer would print another line.
```maxon
typealias Word = int(i64.min to i64.max)

function shiftLeft(v Word, n Word) returns Word throws ArithmeticError
	return try v shl n
end 'shiftLeft'

function main() returns ExitCode
	try 'shift'
		print("{shiftLeft(1, n: -1)}\n")
	end 'shift' otherwise (e) 'failed'
		match e 'why'
			overflow then print("overflow\n")
			divisionByZero then print("division by zero\n")
			negativeShift then print("negative shift\n")
		end 'why'
	end 'failed'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
negative shift
```

<!-- test: a-division-by-a-constant-zero-is-not-folded -->
⭐ **THE TRAP CASE, AND IT DISCRIMINATES.** Both operands are constant after inlining, so a folder
that treated `/` and `mod` as ordinary arithmetic would have to invent an answer for `10 / 0` — and
whatever it invented, the `otherwise` arm would stop firing and this program would return 1 instead
of 0. The division stays a real instruction that faults into a catchable throw.
```maxon
typealias Word = int(i64.min to i64.max)

function pick(a Word) returns Word
	return a
end 'pick'

function main() returns ExitCode
	let ten = pick(10)
	let zero = pick(0)
	if (try (ten / zero) otherwise -77) != -77 'quotientByZeroStillThrows'
		return 1
	end 'quotientByZeroStillThrows'
	if (try (ten mod zero) otherwise -78) != -78 'remainderByZeroStillThrows'
		return 2
	end 'remainderByZeroStillThrows'
	if (try (ten / pick(3)) otherwise -79) != 3 'anOrdinaryDivisionStillDivides'
		return 3
	end 'anOrdinaryDivisionStillDivides'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: the-remainder-at-the-overflow-pair-is-zero -->
`i64.min mod -1`. The QUOTIENT is unrepresentable there and the REMAINDER is 0. Nothing here folds
the operation itself (a `mod` is never folded), so what this
pins is that the runtime answer and the constant domain agree about the one input where they
could differ.
```maxon
typealias Word = int(i64.min to i64.max)

function pick(a Word) returns Word
	return a
end 'pick'

function main() returns ExitCode
	if (try (pick(i64.min) mod pick(-1)) otherwise -79) != 0 'remainderAtTheOverflowPair'
		return 1
	end 'remainderAtTheOverflowPair'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: comparisons-fold-signed-at-the-machine-word -->
Every Std integer comparison is SIGNED at 64 bits on all three targets, so the folder is
`TypeRules.foldIntCompare` and nothing else. A folder that read the operands unsigned would answer
`false` for `-1 < 0` — the first check here — and `true` for `0 < -1`.
```maxon
typealias Word = int(i64.min to i64.max)

function less(a Word, b Word) returns bool
	return a < b
end 'less'

function equal(a Word, b Word) returns bool
	return a == b
end 'equal'

function main() returns ExitCode
	if not less(-1, b: 0) 'negativeIsLessThanZero'
		return 1
	end 'negativeIsLessThanZero'
	if less(0, b: -1) 'zeroIsNotLessThanNegative'
		return 2
	end 'zeroIsNotLessThanNegative'
	if not less(i64.min, b: i64.max) 'theWholeSpan'
		return 3
	end 'theWholeSpan'
	if not equal(-1, b: -1) 'equality'
		return 4
	end 'equality'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-constant-condition-costs-nothing -->
The `condBranch` fold, end to end. Each folded condition costs the taken arm's ops and NOTHING
ELSE: the condition folds to a constant, the branch becomes unconditional, the arm that can no
longer be reached is dropped here, and `EC11`'s jump elision removes the jump that is left. In the
emitted code (`--emit-ir`) `thenArm` stores 7 and `ifelse` stores 11 with no compare, no `jcc` and no block
between them. A fold that picked the WRONG arm returns 1 or 2 rather than 0.

⚠ **The two `cmpRegImm32`/`jcc` pairs that DO survive are the assertions** (`taken != 7`,
`other != 11`), and they survive on purpose: this pass is not a constant PROPAGATOR. It folds what a
`const` op materializes, and `taken` is a value merged from two arms, not a materialized constant —
so it stays a real comparison. That boundary is the pass header's, stated here because a reader
counting compares in the emitted code will find these two and should know which question they answer.
```maxon
typealias Word = int(i64.min to i64.max)

function pick(a Word) returns Word
	return a
end 'pick'

function main() returns ExitCode
	var taken = 0 as Word
	if pick(5) > 3 'thenArm'
		taken = 7
	end 'thenArm' else 'elseArm'
		taken = 11
	end 'elseArm'
	if taken != 7 'thenArmRan'
		return 1
	end 'thenArmRan'
	var other = 0 as Word
	if pick(5) < 3 'falseThenArm'
		other = 7
	end 'falseThenArm' else 'falseElseArm'
		other = 11
	end 'falseElseArm'
	if other != 11 'elseArmRan'
		return 2
	end 'elseArmRan'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-float-constant-expression-is-evaluated -->
⭐ **THE CONTROL, AND WHAT A SABOTAGE OF IT BREAKS — one field along.** The three multiplications
and the addition below leave no `mulsd`/`addsd` in the emitted code (`--emit-ir`): each is one
`movsd xmm, [rip + __fconst_…]`. What discriminates the fold is the MINTED TYPE. Carry the folded
float on a `const` typed `FoldedArithType` (i64) rather than `FoldedFloatType` (f64) and the value
lands in the wrong register file: on this very program,
`x64 emitter: rax is in the gpr register file where the xmm file is required`; on wasm the same
mistake declares an i64 local that every `f64.*` consumer fails validation against.
```maxon
typealias Real = float(f64.min to f64.max)

function scaleF(a Real, b Real) returns Real
	return a * b
end 'scaleF'

function addF(a Real, b Real) returns Real
	return a + b
end 'addF'

function main() returns ExitCode
	if scaleF(2.5, b: 4.0) != 10.0 'product'
		return 1
	end 'product'
	if addF(0.5, b: 0.25) != 0.75 'sum'
		return 2
	end 'sum'
	if scaleF(-1.5, b: 2.0) != -3.0 'negativeProduct'
		return 3
	end 'negativeProduct'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: signed-zero-arithmetic-folds-to-the-right-zero -->
⭐ **THE FIRST OF THE THREE REASONS THIS FOLD WAS DEFERRED, ANSWERED BY MEASUREMENT.** `-0.0 + 0.0`
is `+0.0` and `-0.0 + -0.0` is `-0.0`; the sign flip of `+0.0` is `-0.0` and never `+0.0`, because a
float negate is a sign-bit FLIP and not `0.0 - x`. Every answer here is asserted through `"{…}"`
rather than `==`, deliberately: `-0.0 == 0.0` is TRUE in IEEE-754, so a comparison cannot tell the
two zeros apart and a case written that way would pass over the exact wrong answer it exists to
catch.
```maxon
typealias Real = float(f64.min to f64.max)

function addF(a Real, b Real) returns Real
	return a + b
end 'addF'

function negF(a Real) returns Real
	return -a
end 'negF'

function main() returns ExitCode
	if "{addF(-0.0, b: 0.0)}" != "0.0" 'oppositeZerosMakePositive'
		return 1
	end 'oppositeZerosMakePositive'
	if "{addF(-0.0, b: -0.0)}" != "-0.0" 'twoNegativeZerosStayNegative'
		return 2
	end 'twoNegativeZerosStayNegative'
	if "{negF(0.0)}" != "-0.0" 'theFlipMakesNegativeZero'
		return 3
	end 'theFlipMakesNegativeZero'
	if "{negF(-0.0)}" != "0.0" 'andFlipsBack'
		return 4
	end 'andFlipsBack'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-float-division-by-a-constant-zero-answers-the-signed-infinity -->
A float division by zero is IEEE's and does not fail: `1.0 / 0.0` is `inf` and `1.0 / -0.0` is `-inf`.
After `pickF` inlines, both operands of each divide are constants, so a folder that answered with
anything else (a finite number, or the same infinity for both zeros) would be a wrong answer. `-0.0`
is the second half and is not a duplicate: a bit test for a zero divisor reads the negative zero as the
ordinary number `i64.min` and would let it through as a divisor. The third check is the control on the
control: an ordinary divisor divides.
```maxon
typealias Real = float(f64.min to f64.max)

function pickF(a Real) returns Real
	return a
end 'pickF'

function main() returns ExitCode
	let one = pickF(1.0)
	if "{one / pickF(0.0)}" != "inf" 'positiveZeroAnswersInfinity'
		return 1
	end 'positiveZeroAnswersInfinity'
	if "{one / pickF(-0.0)}" != "-inf" 'negativeZeroAnswersNegativeInfinity'
		return 2
	end 'negativeZeroAnswersNegativeInfinity'
	if one / pickF(4.0) != 0.25 'anOrdinaryDivisionDivides'
		return 3
	end 'anOrdinaryDivisionDivides'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-overflowing-float-fold-answers-infinity -->
The float edge that the integer `overflow-at-the-word-edges-fails-exactly-where-the-operation-does` is the twin of:
where an integer `add` past the word fails with `overflow`, a float `mul` past `f64.max` goes to `+inf` and stays there. A folder
that refused the operation, saturated at `f64.max`, or computed in a wider format would disagree with
`mulsd` on exactly this input. The emitted code (`--emit-ir`) shows the answer arriving as a `.rdata` load of
the infinity pattern, which is also what says the constant pool can NAME a value no literal spells.
```maxon
typealias Real = float(f64.min to f64.max)

function scaleF(a Real, b Real) returns Real
	return a * b
end 'scaleF'

function main() returns ExitCode
	let big = scaleF(1.0e308, b: 10.0)
	if "{big}" != "inf" 'overflowsToInfinity'
		return 1
	end 'overflowsToInfinity'
	if big != big * 2.0 'infinityIsAbsorbing'
		return 2
	end 'infinityIsAbsorbing'
	if "{scaleF(-1.0e308, b: 10.0)}" != "-inf" 'andTheNegativeEnd'
		return 3
	end 'andTheNegativeEnd'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-computed-nan-keeps-its-instruction -->
⭐⭐ **THE SECOND DEFERRAL REASON, AND THE ONE THAT IS STILL A DECLINE.** `inf - inf` and
`sqrt(-4.0)` are NaN, and a NaN's PAYLOAD is the machine's to choose — x64's indefinite is
`0xFFF8000000000000`, arm64's default NaN is `0x7FF8000000000000`, and wasm does not promise one at
all. Folding either would bake THE COMPILING HOST's payload into a cross-compiled binary, so both
keep their instructions and the machine that runs them picks.

⚠ **WHAT THE CHECKS BELOW PIN IS THAT THE ANSWER IS *A* NaN — NOT THAT THE FOLD DECLINED**, and the
difference is worth being exact about. `y != y` is true of every NaN on every target, so it stays true
whichever payload the program ends up holding; this case stays GREEN with the
decline removed. **What shows the decline is this case's emitted code (`--emit-ir`)**, where removing it
deletes the `subsd` — and nothing in the suite pins it, for the reason the Documentation gives: a payload
divergence is between two MACHINES, and no assertion runnable on one host can stage it.
```maxon
typealias Real = float(f64.min to f64.max)

function scaleF(a Real, b Real) returns Real
	return a * b
end 'scaleF'

function subF(a Real, b Real) returns Real
	return a - b
end 'subF'

function sqrtF(a Real) returns Real
	return sqrt(a)
end 'sqrtF'

function main() returns ExitCode
	let inf = scaleF(1.0e308, b: 10.0)
	let notANumber = subF(inf, b: inf)
	if notANumber == notANumber 'infinityMinusInfinityIsNan'
		return 1
	end 'infinityMinusInfinityIsNan'
	let root = sqrtF(-4.0)
	if root == root 'rootOfANegativeIsNan'
		return 2
	end 'rootOfANegativeIsNan'
	if "{notANumber}" != "nan" 'andItPrintsAsOne'
		return 3
	end 'andItPrintsAsOne'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: min-and-max-fold-to-the-compare-and-select-definition -->
⭐⭐ **THE FOUR SIGNED-ZERO INPUTS `StdBinOpcode`'s `min`/`max` HEADER TABULATES, ASKED OF THE
FOLDER.** `min(a, b)` is `a` when `a < b` and `b` otherwise; `max(a, b)` is `a` when `a > b` and `b`
otherwise. Two zeros of opposite sign compare EQUAL, so the strict test is false in every direction
and BOTH ops answer with their SECOND operand — which is why the `min` and `max` rows below are
identical and why that is the definition being honest rather than a copy-paste. **A fold that
commuted the operands would invert all four**, and `binOpcodeIsCommutative` answers `false` for both
precisely so that nothing may. Asserted through `"{…}"` for the reason
`signed-zero-arithmetic-folds-to-the-right-zero` gives.
```maxon
typealias Real = float(f64.min to f64.max)

function minF(a Real, b Real) returns Real
	return min(a, b)
end 'minF'

function maxF(a Real, b Real) returns Real
	return max(a, b)
end 'maxF'

function main() returns ExitCode
	if "{minF(0.0, b: -0.0)}" != "-0.0" 'minTakesTheSecond'
		return 1
	end 'minTakesTheSecond'
	if "{minF(-0.0, b: 0.0)}" != "0.0" 'minTakesTheSecondEitherWay'
		return 2
	end 'minTakesTheSecondEitherWay'
	if "{maxF(0.0, b: -0.0)}" != "-0.0" 'maxTakesTheSecondToo'
		return 3
	end 'maxTakesTheSecondToo'
	if "{maxF(-0.0, b: 0.0)}" != "0.0" 'maxTakesTheSecondEitherWay'
		return 4
	end 'maxTakesTheSecondEitherWay'
	if minF(2.5, b: 4.0) != 2.5 'minOrdersDistinctOperands'
		return 5
	end 'minOrdersDistinctOperands'
	if maxF(2.5, b: 4.0) != 4.0 'maxOrdersDistinctOperands'
		return 6
	end 'maxOrdersDistinctOperands'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-comparison-on-float-constants-folds -->
The float twin of `comparisons-fold-signed-at-the-machine-word`, and it exists for the same reason:
one bit pattern, two readings. A folder that compared the raw `FullRangeInt`s would get `-1.0 > -2.0`
BACKWARDS — a double's pattern is sign-and-magnitude, so the negative side orders the wrong way round
— and it would call `-0.0 == 0.0` false where IEEE-754 calls it true. The last pair is the payoff: a
folded float `cmp` is a known condition, so `foldConstantBranches` folds the `if` on it and drops the
arm not taken — `elseArm` is absent from the emitted code (`--emit-ir`) entirely, and `andNotBackwards`'
whole check with it.

⚠ **THE `xorRegImm32`/`cmpRegImm32` PAIRS THAT SURVIVE ARE THE `not`s, AND THEY SURVIVE FOR THE
BOUNDARY `a-constant-condition-costs-nothing` ALREADY NAMES**, not for want of a folder. `not X` over a
constant DOES fold — `if not (2 > 1)` compiles to no instructions at all — but a leaf call's result
reaches the caller as a BLOCK ARG of the inliner's continuation (`__il_cont`), and this pass reads only
what a `const` op materializes. So `not greater(…)` sees a phi where `not (…)` sees a constant. What
each `movRegImm32 rax, 1` above IS, is the float comparison this case exists for, already folded.
```maxon
typealias Real = float(f64.min to f64.max)

function greater(a Real, b Real) returns bool
	return a > b
end 'greater'

function equal(a Real, b Real) returns bool
	return a == b
end 'equal'

function main() returns ExitCode
	if not greater(-1.0, b: -2.0) 'negativesOrderAsNumbers'
		return 1
	end 'negativesOrderAsNumbers'
	if greater(-2.0, b: -1.0) 'andNotBackwards'
		return 2
	end 'andNotBackwards'
	if not equal(-0.0, b: 0.0) 'theTwoZerosCompareEqual'
		return 3
	end 'theTwoZerosCompareEqual'
	var taken = 0 as ExitCode
	if greater(2.5, b: 1.5) 'thenArm'
		taken = 7
	end 'thenArm' else 'elseArm'
		taken = 11
	end 'elseArm'
	if taken != 7 'thenArmRan'
		return 4
	end 'thenArmRan'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: math-intrinsics-over-constants-fold -->
The six f64 → f64 unary shapes, folded. `sqrt` is the one IEEE-754 requires to be CORRECTLY ROUNDED,
so the host and all three targets answer the same bits; `floor`/`ceil` are exact; `round` is
**ties-to-even** on every target this compiler emits for (`roundsd 0`, `frintn`, `f64.nearest`) and
`round(2.5)` is 2 rather than 3 — which is the check that would go red if a folder reached for a
ties-away-from-zero routine instead. `abs` and `-x` are the two pure bit operations, and their
signed-zero answers are what say so.
```maxon
typealias Real = float(f64.min to f64.max)

function sqrtF(a Real) returns Real
	return sqrt(a)
end 'sqrtF'

function floorF(a Real) returns Real
	return floor(a)
end 'floorF'

function ceilF(a Real) returns Real
	return ceil(a)
end 'ceilF'

function roundF(a Real) returns Real
	return round(a)
end 'roundF'

function absF(a Real) returns Real
	return abs(a)
end 'absF'

function negF(a Real) returns Real
	return -a
end 'negF'

function main() returns ExitCode
	if sqrtF(2.25) != 1.5 'squareRoot'
		return 1
	end 'squareRoot'
	if floorF(-2.5) != -3.0 'floorGoesDown'
		return 2
	end 'floorGoesDown'
	if ceilF(-2.5) != -2.0 'ceilingGoesUp'
		return 3
	end 'ceilingGoesUp'
	if roundF(2.5) != 2.0 'tiesGoToEven'
		return 4
	end 'tiesGoToEven'
	if roundF(3.5) != 4.0 'andEvenIsNotAlwaysDown'
		return 5
	end 'andEvenIsNotAlwaysDown'
	if "{absF(-0.0)}" != "0.0" 'absClearsTheSignBit'
		return 6
	end 'absClearsTheSignBit'
	if "{negF(2.5)}" != "-2.5" 'negFlipsIt'
		return 7
	end 'negFlipsIt'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-promotion-of-a-constant-folds -->
`siToFp` — the int→f64 conversion `1 + 2.0` needs, folded to the double the instruction would have
computed. It is total over `i64` and correctly rounded to nearest-even on the host and on all three
targets, which the second check is the discriminating input for: `2^53 + 1` has no exact double, and
round-to-nearest-EVEN answers `9007199254740992`, one below the integer written. A folder that
truncated or rounded away from zero would answer `9007199254740994`.
```maxon
typealias Real = float(f64.min to f64.max)

typealias Word = int(i64.min to i64.max)

function mix(i Word, f Real) returns Real
	return i as Real + f
end 'mix'

function main() returns ExitCode
	if mix(3, f: 0.5) != 3.5 'anOrdinaryPromotion'
		return 1
	end 'anOrdinaryPromotion'
	if "{mix(9007199254740993, f: 0.0)}" != "9007199254740992.0" 'roundsToNearestEven'
		return 2
	end 'roundsToNearestEven'
	if mix(-2, f: -0.5) != -2.5 'andTheNegativeSide'
		return 3
	end 'andTheNegativeSide'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-truncation-of-a-constant-folds-inside-the-i64-range -->
`fpToSi` — `trunc` toward zero, folded. Inside the range the targets and the host agree exactly, which is what
these checks pin; the case after this one pins the answer past it.
```maxon
typealias Real = float(f64.min to f64.max)

typealias Word = int(i64.min to i64.max)

function truncF(a Real) returns Word
	return trunc(a)
end 'truncF'

function main() returns ExitCode
	if truncF(3.99) != 3 'towardZeroFromAbove'
		return 1
	end 'towardZeroFromAbove'
	if truncF(-3.99) != -3 'towardZeroFromBelow'
		return 2
	end 'towardZeroFromBelow'
	if truncF(-0.5) != 0 'andTheFractionBelowZero'
		return 3
	end 'andTheFractionBelowZero'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-truncation-past-the-i64-range-answers-the-least-word -->
`trunc` of a magnitude at or above `2^63`, of an infinity and of a NaN answers `i64.min` on every target: the IR's
`FloatToInt` is total, x64's `cvttsd2si` answers that word as its indefinite integer, and the wasm emitter selects it where
`i64.trunc_f64_s` would trap. The argument is a parameter, so the instruction runs; the fold of a constant gives the same word.
```maxon
typealias Real = float(f64.min to f64.max)

typealias Word = int(i64.min to i64.max)

function truncF(a Real) returns Word
	return trunc(a)
end 'truncF'

function main() returns ExitCode
	let least = i64.min as Word
	if truncF(1.0e300) != least 'pastTheTop'
		return 1
	end 'pastTheTop'
	if truncF(-1.0e300) != least 'pastTheBottom'
		return 2
	end 'pastTheBottom'
	if truncF(9223372036854775808.0) != least 'atTwoToThe63'
		return 3
	end 'atTwoToThe63'
	if (trunc(1.0e300) as Word) != least 'foldAgrees'
		return 4
	end 'foldAgrees'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-folded-value-still-meets-its-range-check -->
Folding produces a value; it does not decide whether that value meets a ranged typealias. `50 * 4`
is 200 and `Small` stops at 100, so the cast fails with `overflow` at its own line, after the `print`
that precedes it, so the check is still at the position the value comes to rest at rather than
hoisted to the top. The handler returns there, and the `print` of the value after it never runs.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Small = int(0 to 100)

function scale(a Word, b Word) returns Word
	return try a * b otherwise panic("out of range")
end 'scale'

function main() returns ExitCode
	print("before\n")
	let v = try scale(50, b: 4) as Small otherwise return 0
	print("{v}\n")
	return 1
end 'main'
```
```stdout
before
```
```exitcode
0
```

<!-- test: a-folded-value-inside-its-range-passes-the-check -->
The other half: an in-range folded value passes the guard and is used.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Small = int(0 to 100)

function scale(a Word, b Word) returns Word
	return try a * b otherwise panic("out of range")
end 'scale'

function main() returns ExitCode
	let v = try scale(25, b: 2) as Small otherwise panic("out of range")
	if v != 50 'value'
		return 1
	end 'value'
	return 0
end 'main'
```
```exitcode
0
```
