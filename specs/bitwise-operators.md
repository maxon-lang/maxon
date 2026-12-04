---
feature: bitwise-operators
status: implemented
keywords: [bitwise, and, or, xor, shift, not, shl, shr, operators]
category: operators
---

# Bitwise Operators

## Documentation

Maxon provides bitwise operators for manipulating individual bits of integer values. The `and`, `or`, `xor`, and `not` keywords are context-dependent: they perform bitwise operations on integers and logical operations on booleans.

### Bitwise AND (`and`)

Returns 1 for each bit position where both operands have 1:

```maxon
let a = 12       // 1100 in binary
let b = 10       // 1010 in binary
let c = a and b  // 1000 = 8
```

### Bitwise OR (`or`)

Returns 1 for each bit position where either operand has 1:

```maxon
let a = 12      // 1100 in binary
let b = 10      // 1010 in binary
let c = a or b  // 1110 = 14
```

### Bitwise XOR (`xor`)

Returns 1 for each bit position where operands differ:

```maxon
let a = 12       // 1100 in binary
let b = 10       // 1010 in binary
let c = a xor b  // 0110 = 6
```

### Bitwise NOT (`not`)

Flips all bits of an integer value:

```maxon
let a = 5        // ...0101 in binary
let b = not a    // ...1010 = -6
```

### Left Shift (`shl`)

Shifts bits left by the specified amount, filling with zeros:

```maxon
let a = 1
let b = a shl 3  // 1000 = 8
```

### Right Shift (`shr`)

**The LEFT operand's type decides how a right shift fills, and nothing else does.** This is Go's
rule: *arithmetic* (sign-propagating) when the left operand is signed, *logical* (zero-filling) when
it is unsigned. A shift is not symmetric in its operands — the right one is a **distance**, and its
type says nothing about how the shift fills.

A bare `int` is a signed 64-bit integer, so `shr` sign-propagates by default:

```maxon
let a = 16
let b = a shr 2       // 4       — a non-negative value fills with zeros either way
let c = (-8) shr 1 // -4, not 9223372036854775804
```

**A LOW BOUND OF 0 IS WHAT MAKES A TYPE UNSIGNED HERE**, and a right shift of one **zero-fills**.
Two spellings carry that low bound over the whole word and they differ at the DOOR, not at the shift:
`bits(64)` is a raw PATTERN, so every value of a signed type is one of its values; `int(0 to u64.max)`
is a checked QUANTITY, whose door refuses a negative that arrives from a signed type. The cases below
are written over `bits(64)` because a top-bit operand is the only thing that tells the two shift
readings apart, and a pattern admits one from any source.

```maxon
typealias Wide = bits(64)

function shiftIt(v Wide) returns Wide
	return v shr 60
end 'shiftIt'

shiftIt(u64.max)      // 15 — NOT -1. An unsigned left operand fills with zeros.
```

A zero low bound with a 64-bit top is the *only* shape on which the two readings can be told
apart: a value of `int(0 to 100)` is provably non-negative, so an arithmetic and a logical shift of it
agree bit for bit. Any case that means to pin this rule has to use it — which is why `8 shr 2` cannot.

**`and` always hands its operands' ranged alias down to its result; `or`, `xor`, `not` and unary `-` hand it
down only where the alias is CLOSED under the operator.** `and` can only CLEAR bits, so
`0 <= (a and b) <= a` over a non-negative operand: the AND of two `int(0 to u64.max)` values is still an
`int(0 to u64.max)`, and the `shr` after it still zero-fills. `or` and `xor` SET bits — `0x0F or 0xF0` is
`0xFF`, above both operands' high bound — and `not` and `-` leave a non-negative range altogether, so over an
`int(0 to 100)` their result is an UNNAMED SIGNED value carrying the interval it computes (`-b` is
`[-100, 0]`) and needs `as` to reach an alias slot. A full-width unsigned alias (`int(0 to u64.max)`,
`bits(64)`) wraps modulo 2^64 and is closed under all four, so it keeps its name.

The inheritance holds only where the range is CLOSED under `and`, which means a **low bound of 0**.
`int(1 to 100)` is not closed (`1 and 2` is `0`), and neither is a signed range (`-3 and -9` is
`-11`); those hand nothing down, so an `and` result is never mistaken for a proof of a bound the
operator can break.

**A shift is 64 bits wide.** A ranged left operand decides a shift's *fill*; it never decides its
*width*. `x shl 29` on an `int(-2147483648 to 2147483647)` needs 61 bits to hold its answer, and it
gets them — the operand is not truncated to its declared type's storage size, and the count is not
masked to that size's shift width.


### Shift Count

Maxon's shift semantics are **Go's**, and they are deliberately not the hardware's.

**The count is not masked.** There is no upper limit on a shift count: a shift by `n` behaves as
if the value were shifted one place `n` times. So a count of 64 or more shifts *every bit out*,
and that is legal, not an error:

```maxon
let a = 1
let b = a shl 64      // 0 — every bit shifted out
let c = a shl 100     // 0
let d = (-1) shr 100  // -1 — a sign-filling shift leaves the sign
let e = 8 shr 100        // 0
```

This matters because the hardware **masks** the count into `0..63` instead of rejecting it, which
produces a plausible-looking wrong answer: unguarded, `a shl 64` would compute `a shl 0` (leaving
`a` *unchanged*) and `a shl 100` would compute `a shl 36`. The compiler saturates the count so
that never happens — folding it when it can see it, and guarding it at run time when it cannot.

**A negative count is an error.** It is not a shift the other way: masked, `a shl -1` would
silently compute `a shl 63` — the *maximum left shift*, a wrong answer with the opposite sign. A
count the compiler can fold — a literal, a named `let`, or constant arithmetic — is a compile
error (**E2054**); a count that only appears at run time **panics**.

```maxon
let a = 1
let b = a shl -1      // E2054: shift count -1 is negative
let SHIFT = -1
let c = a shl SHIFT   // E2054 — a named constant is a constant
```

A negative count that only appears at run time panics — `panic at <file>:<line>: negative shift count`,
then the stack trace, exit 1 (`panic.md`), with the line of the shift.

The check is `count < 0` and nothing wider: a count of 64 or more is legal and saturates, as below.

A shift by a **runtime value** is legal and is guarded, not masked:

```maxon
let count = 64
let d = a shl count   // 0 — the same answer the folded form gives
```

## Tests

<!-- test: bitwise-and -->
```maxon
function main() returns ExitCode
	let a = 12
	let b = 10
	return a and b
end 'main'
```
```exitcode
8
```

<!-- test: bitwise-or -->
```maxon
function main() returns ExitCode
	let a = 12
	let b = 10
	return a or b
end 'main'
```
```exitcode
14
```

<!-- test: bitwise-xor -->
```maxon
function main() returns ExitCode
	let a = 12
	let b = 10
	return a xor b
end 'main'
```
```exitcode
6
```

<!-- test: left-shift -->
```maxon
function main() returns ExitCode
	let a = 1
	return a shl 3
end 'main'
```
```exitcode
8
```

<!-- test: right-shift -->
```maxon
function main() returns ExitCode
	let a = 16
	return a shr 2
end 'main'
```
```exitcode
4
```

<!-- test: shift-chained -->
```maxon
function main() returns ExitCode
	let a = 1
	return a shl 4 shr 2
end 'main'
```
```exitcode
4
```

<!-- test: bitwise-and-or-precedence -->
```maxon
function main() returns ExitCode
	// and has higher precedence than or
	// 12 and 10 = 8, then 8 or 1 = 9
	return 12 and 10 or 1
end 'main'
```
```exitcode
9
```

<!-- test: bitwise-xor-precedence -->
```maxon
function main() returns ExitCode
	// and has higher precedence than xor
	// 12 and 10 = 8, then 8 xor 3 = 11
	return 12 and 10 xor 3
end 'main'
```
```exitcode
11
```

<!-- test: shr-is-arithmetic -->
⚠ Go: "the shift operators implement arithmetic shifts if the left operand is a signed
integer". A bare Maxon `int` IS signed, so `shr` sign-propagates on one: `sar` is emitted and
`(0-8) shr 60` is -1, not 15.

⚠ And "here" was the whole of it. The clause the rule turns on is *"if the left operand is a signed
integer"*, and the compiler read it as though every left operand were — see `shr-unsigned-operand-zero-fills`
below, which is the same sentence's OTHER half and which the compiler got wrong for exactly as long as this
one went unpinned.
```maxon
function main() returns ExitCode
	let neg = -8
	if neg shr 60 != -1 'sixtyWrong'
		return 1
	end 'sixtyWrong'
	if neg shr 1 != -4 'oneWrong'
		return 2
	end 'oneWrong'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shr-signedness-is-the-left-operand-only -->
A shift is NOT symmetric in its operands: the right one is a DISTANCE, and its declared type says
nothing about how the shift fills. Only the value being SHIFTED decides that.

This is easy to get wrong. A shift that took its optimal type from `lhs ?? rhs` would read a count
declared `int(0 to 63)` — an *unsigned* optimal type, and the most natural way there is to declare a
shift distance — as making the whole shift unsigned, and a signed `shr` would ZERO-fill: `(0-8) shr 60`
would answer **15**. It answers -1, whatever the count's declared type.

```maxon
typealias Num = int(i64.min to i64.max)

typealias ShiftBits = int(0 to 63)

function shiftRight(value Num, distance ShiftBits) returns Num
	return value shr distance
end 'shiftRight'

function main() returns ExitCode
	if shiftRight(-8, distance: 60) != -1 'rangedDistance'
		return 1
	end 'rangedDistance'
	if shiftRight(-1, distance: 63) != -1 'allSign'
		return 2
	end 'allSign'
	if shiftRight(8, distance: 2) != 2 'nonNegative'
		return 3
	end 'nonNegative'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shr-nonnegative-zero-fills -->
The other half of the same rule: an arithmetic shift of a NON-NEGATIVE value fills with a sign bit
that is 0, so it zero-fills naturally. Making `shr` arithmetic did not change this.
```maxon
function main() returns ExitCode
	return 8 shr 2
end 'main'
```
```exitcode
2
```

<!-- test: shl-count-negative -->
A negative shift count reads as "shift the other way" and is not that at all: masked, `shl -1`
silently becomes `shl 63` — the MAXIMUM left shift, a wrong answer with the opposite sign. The
compiler is holding the count, so it rejects it.
```maxon
function main() returns ExitCode
	let a = 1
	return a shl -1
end 'main'
```
```maxoncstderr
error E2054: specs/bitwise-operators/shl-count-negative.maxon:4:15: Shift count -1 is negative: a shift distance must be 0 or greater (a count of 64 or more is legal — it shifts every bit out)
```

<!-- test: shr-count-negative -->
The same rule, asked of `shr`.
```maxon
function main() returns ExitCode
	let a = 128
	return a shr -1
end 'main'
```
```maxoncstderr
error E2054: specs/bitwise-operators/shr-count-negative.maxon:4:15: Shift count -1 is negative: a shift distance must be 0 or greater (a count of 64 or more is legal — it shifts every bit out)
```

<!-- test: shl-count-negative-named -->
⚠ THE CASE THE CHECK'S OWN MOTIVATING EXAMPLE MISSED. The count is the same -1; only its SPELLING
differs. A check that asks "is this token span a literal?" does not see it. A check that asks the
CONSTANT FOLDER — which is holding the value — does.
```maxon
function main() returns ExitCode
	let a = 1
	let SHIFT = -1
	return a shl SHIFT
end 'main'
```
```maxoncstderr
error E2054: specs/bitwise-operators/shl-count-negative-named.maxon:5:15: Shift count -1 is negative: a shift distance must be 0 or greater (a count of 64 or more is legal — it shifts every bit out)
```

<!-- test: shl-count-negative-parenthesized -->
`-(1)` is -1 written so that a paren-stripping loop runs BEFORE the `-` is ever tested, and so
never finds a literal to reject. The folder has no such blind spot.
```maxon
function main() returns ExitCode
	let a = 1
	return a shl -(1)
end 'main'
```
```maxoncstderr
error E2054: specs/bitwise-operators/shl-count-negative-parenthesized.maxon:4:15: Shift count -1 is negative: a shift distance must be 0 or greater (a count of 64 or more is legal — it shifts every bit out)
```

<!-- test: shl-count-64 -->
⚠ NOT AN ERROR. 64 shifts every bit out, which is exactly what Go says it means — "there is no
upper limit on the shift count". Rejecting it (which this compiler briefly did) OVER-rejects a
correct program; MASKING it (which the hardware does) computes `a shl 0` and leaves `a` UNCHANGED,
the least likely thing the author meant. It is 0.
```maxon
function main() returns ExitCode
	let a = 1
	if a shl 64 != 0 'wrong'
		return 1
	end 'wrong'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shl-count-100 -->
The commit message's own example — `1 shl 100` — through both a named constant and a literal.
Masked, it was `1 shl 36` = 68719476736.
```maxon
function main() returns ExitCode
	let a = 1
	let SHIFT = 100
	if a shl SHIFT != 0 'namedWrong'
		return 1
	end 'namedWrong'
	if a shl 100 != 0 'literalWrong'
		return 2
	end 'literalWrong'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shr-count-past-width -->
A right shift past the width saturates to the SIGN, not to zero — because a sign-filling shift that
moves every bit out leaves the sign behind. `x shr 63` already IS the sign, which is why the
compiler saturates the COUNT here rather than selecting the result.
```maxon
function main() returns ExitCode
	if (-1) shr 100 != -1 'negWrong'
		return 1
	end 'negWrong'
	if 8 shr 100 != 0 'posWrong'
		return 2
	end 'posWrong'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shift-count-arithmetic -->
A count the compiler can fold is a count it can check, however it is spelled. All three of these
are a count of 64, and none of them is a literal.
```maxon
function main() returns ExitCode
	let a = 1
	if a shl 63 + 1 != 0 'addWrong'
		return 1
	end 'addWrong'
	if a shl 2 * 32 != 0 'mulWrong'
		return 2
	end 'mulWrong'
	if a shl 128 / 2 != 0 'divWrong'
		return 3
	end 'divWrong'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shift-by-variable-count -->
⚠ THE GUARD AGAINST OVER-REJECTING, AND THE PROOF THE FOLD AND THE CODEGEN AGREE. A count that
arrives as a VALUE is still legal — and it must give the SAME answer the folded form gives. The
hardware masks the `cl` count to its low 6 bits, so an unguarded `7 shl 64` would be `7 shl 0` = 7.
It is 0.
```maxon
function main() returns ExitCode
	let a = 7
	let count = 64
	if a shl count != 0 'wrong'
		return 1
	end 'wrong'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shift-by-parameter-count -->
<!-- skip: language difference: a shift whose result is past the range of its type fails with overflow, where maxon's gives 0 (README, Where it differs from Maxon: A shift past the width overflows) -->
The same, with a count the PARSER cannot see: a parameter. This is the case the GUARD exists for —
unguarded, 65 masks to 1 and `7 shl 65` is 14; 100 masks to 36. Every answer here matches the
constant-folded one above, which is the whole point: one rule, two readings.

⚠ **A PASS CAN SEE THE COUNT, AND THAT IS WHY THESE ANSWERS MUST AGREE.** `shiftLeft` is a tiny leaf,
so `inlineLeaves` substitutes the caller's literal for `count`, and `foldConstants` then evaluates the
shift itself — but ONLY for a count inside the window the instruction takes as written (`0..63`).
`count: 3` is folded; `count: 65` and `count: 100` are not, because the fold declines outside that
window and the saturation cascade the parser emitted computes them at run time. So the two readings
this case pins are both present, in ONE program.
`specs/fold-constants.md` carries the same split with the negative counts added.
```maxon
typealias Num = int(i64.min to i64.max)

function shiftLeft(value Num, count Num) returns Num
	return value shl count
end 'shiftLeft'

function shiftRight(value Num, count Num) returns Num
	return value shr count
end 'shiftRight'

function main() returns ExitCode
	if shiftLeft(7, count: 65) != 0 'shlPastWidth'
		return 1
	end 'shlPastWidth'
	if shiftLeft(7, count: 3) != 56 'shlInRange'
		return 2
	end 'shlInRange'
	if shiftRight(-1, count: 100) != -1 'shrNegPastWidth'
		return 3
	end 'shrNegPastWidth'
	if shiftRight(8, count: 100) != 0 'shrPosPastWidth'
		return 4
	end 'shrPosPastWidth'
	if shiftRight(-8, count: 1) != -4 'shrInRange'
		return 5
	end 'shrInRange'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shift-by-negative-runtime-count-panics -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (README, Where it differs from Maxon: Arithmetic that can fail needs a proof or a `try`) -->
Go: *"if the shift count is negative at run time, a run-time panic occurs"*. A COMPILE-TIME negative count is
E2054 (`shl-count-negative`, above); a run-time one reaches
`Parser.emitNegativeShiftCountGuard` — a compare, a two-way branch and a panic block, emitted AHEAD of the
out-of-range saturation.

⚠ **THE GUARD IS `count < 0`, WHICH IS NARROWER THAN THE SATURATION'S "out of range".** A count of 64 or
more is LEGAL and shifts every bit out — `4 shl 70` exits 0 — so the mask goes
on serving that case and only this one aborts.
```maxon
typealias Num = int(i64.min to i64.max)

function shiftLeft(value Num, count Num) returns Num
	return value shl count
end 'shiftLeft'

function main() returns ExitCode
	let bad = -1
	return shiftLeft(4, count: bad)
end 'main'
```
```stderr
panic at shift-by-negative-runtime-count-panics.test:5: negative shift count
Stack trace:
  in shiftLeft
  in main
  in mrt_start
```
```exitcode
1
```

<!-- test: shift-vs-comparison -->
```maxon
function main() returns ExitCode
	// Shift has higher precedence than comparison
	// 1 shl 3 = 8, then 8 > 5 = true
	if 1 shl 3 > 5 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: bitwise-with-logical -->
```maxon
function main() returns ExitCode
	let a = 5 and 3 // 1
	if a > 0 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: bit-masking -->
```maxon
function main() returns ExitCode
	let flags = 5 // binary 101 (bit 0 and bit 2 set)
	return flags and 4 // returns 4 (bit 2 is set)
end 'main'
```
```exitcode
4
```

<!-- test: bit-clear -->
```maxon
function main() returns ExitCode
	var flags = 7 as ExitCode // binary 111
	// Clear bit 1 using xor
	flags = flags xor 2
	return flags // 5 (binary 101)
end 'main'
```
```exitcode
5
```

<!-- test: power-of-two -->
```maxon
function main() returns ExitCode
	// Calculate 2^n using shift
	let n = 5
	return 1 shl n // 32
end 'main'
```
```exitcode
32
```

<!-- test: divide-by-power-of-two -->
```maxon
function main() returns ExitCode
	// Divide by 4 using shift
	let value = 100
	return value shr 2 // 25
end 'main'
```
```exitcode
25
```

<!-- test: multiply-by-power-of-two -->
```maxon
function main() returns ExitCode
	// Multiply by 8 using shift
	let value = 13
	return value shl 3 // 104
end 'main'
```
```exitcode
104
```

<!-- test: bitwise-not-basic -->
```maxon
function main() returns ExitCode
	print("{not 0}\n")
	return 0
end 'main'
```
```stdout
-1
```
```exitcode
0
```

<!-- test: bitwise-not-value -->
```maxon
function main() returns ExitCode
	let a = 5
	print("{not a}\n")
	return 0
end 'main'
```
```stdout
-6
```
```exitcode
0
```

<!-- test: bitwise-not-double -->
```maxon
function main() returns ExitCode
	let a = 42
	return not not a
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-not-masking -->
```maxon
function main() returns ExitCode
	let value = 125 // 0x7D
	// Clear lower 4 bits: 125 and not 15 = 112
	return value and not 15
end 'main'
```
```exitcode
112
```

<!-- test: bitwise-not-const -->
```maxon
let MASK = not 0xFF

function main() returns ExitCode
	print("{MASK}\n")
	return 0
end 'main'
```
```stdout
-256
```
```exitcode
0
```

<!-- test: shr-in-method-call-arg -->
```maxon
function main() returns ExitCode
	var buf = [0 as FullRangeInt, 0].clone()
	buf.push(42)
	let x = 0xABCD
	buf.push(x shr 9)
	return try (try buf.get(3) otherwise 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
85
```

<!-- test: shr-consecutive-method-calls -->
```maxon
function main() returns ExitCode
	var buf = [0 as FullRangeInt].clone()
	let value = 0xAABBCCDD
	buf.push(value and 0xFF)
	buf.push((value shr 8) and 0xFF)
	buf.push((value shr 16) and 0xFF)
	buf.push((value shr 24) and 0xFF)
	let b0 = buf.get(1)
	let b1 = buf.get(2)
	let b2 = buf.get(3)
	let b3 = try buf.get(4) otherwise 0
	if b0 != 0xDD 'c0'
		return 10
	end 'c0'
	if b1 != 0xCC 'c1'
		return 20
	end 'c1'
	if b2 != 0xBB 'c2'
		return 30
	end 'c2'
	if b3 != 0xAA 'c3'
		return 40
	end 'c3'
	return 0
end 'main'
```
```exitcode
0
```


<!-- test: logical-or-and-on-bool-fields -->
`or` / `and` / `xor` are LOGICAL when their operands are `bool` (and bitwise on
ints). A logical word-op over `bool` struct fields produces a `bool`, so its
result flows into a `bool` parameter — the op must NOT silently type as `int`.
Here `flags.a or flags.b` and `flags.a and flags.c` are passed to
`consume(flag bool)`; both must type-check and dispatch the right branch.
```maxon
typealias Tag = int(0 to 100)

type Flags
	export var a as bool
	export var b as bool
	export var c as bool

	static function make(a bool, b bool, c bool) returns Flags
		return Flags{a: a, b: b, c: c}
	end 'make'
end 'Flags'

function consume(flag bool) returns Tag
	if flag 'isTrue'
		return 1
	end 'isTrue'
	return 0
end 'consume'

function main() returns ExitCode
	let f = Flags.make(true, b: false, c: true)
	let orResult = consume(f.a or f.b)
	let andResult = consume(f.a and f.c)
	let bothFalse = consume(f.b or f.b)
	return orResult * 4 + andResult * 2 + bothFalse
end 'main'
```
```exitcode
6
```

<!-- test: shr-unsigned-operand-zero-fills -->
⭐ **THE CASE THAT DISCRIMINATES.** `u64.max shr 60` is **15** under the logical reading and **-1**
under the arithmetic one, so it is the one shift that can tell the two readings apart — and until
it was written down, the compiler answered **-1** for this program.

`8 shr 2` cannot catch this, and neither can any shift of a value that fits in 63 bits: such a value
is non-negative, so both readings agree bit for bit and **the test passes under the wrong rule**. A
spec that cannot fail is what let this through, and only an operand whose top bit is set fixes that —
which is what `bits(64)` is for.

The count is shifted both as a **constant** (which the compiler folds) and as a **parameter** (which
it cannot see, and must guard at run time). Both must give 15: the fold and the codegen are two
readings of one rule, and a rule with two readers is a rule that will be read two ways.
```maxon
typealias Wide = bits(64)

typealias Num = int(i64.min to i64.max)

function shrConst(v Wide) returns Wide
	return v shr 60
end 'shrConst'

function shrDynamic(v Wide, d Num) returns Wide
	return try v shr d otherwise panic("out of range")
end 'shrDynamic'

function shrPastWidth(v Wide) returns Wide
	return v shr 64
end 'shrPastWidth'

function main() returns ExitCode
	// An UNSIGNED left operand zero-fills. Folded count, then a count the compiler cannot see.
	if shrConst(u64.max) != 15 'foldedCount'
		return 1
	end 'foldedCount'
	if shrDynamic(u64.max, d: 60) != 15 'dynamicCount'
		return 2
	end 'dynamicCount'
	// Zero-filling, so shifting every bit out leaves 0 — NOT the sign, and NOT the masked shift
	// the hardware would have performed.
	if shrPastWidth(u64.max) != 0 'foldedPastWidth'
		return 3
	end 'foldedPastWidth'
	if shrDynamic(u64.max, d: 100) != 0 'dynamicPastWidth'
		return 4
	end 'dynamicPastWidth'
	// A count of 0 is the identity, under either fill.
	if shrDynamic(u64.max, d: 0) != u64.max 'zeroCount'
		return 5
	end 'zeroCount'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shr-signed-operand-still-sign-fills -->
The other half of the same sentence, and the reason the unsigned case above is a *narrowing* of the
rule rather than a reversal of it: a **signed** left operand still shifts arithmetically. Both
compilers must keep answering -1 here while answering 15 above — the operand's type is the only
thing that differs.
```maxon
typealias Num = int(i64.min to i64.max)

function shrConst(v Num) returns Num
	return v shr 60
end 'shrConst'

function shrDynamic(v Num, d Num) returns Num
	return try v shr d otherwise panic("out of range")
end 'shrDynamic'

function shrPastWidth(v Num) returns Num
	return v shr 100
end 'shrPastWidth'

function main() returns ExitCode
	if shrConst(-8) != -1 'foldedCount'
		return 1
	end 'foldedCount'
	if shrDynamic(-8, d: 60) != -1 'dynamicCount'
		return 2
	end 'dynamicCount'
	// A sign-filling shift saturates to the SIGN, not to 0: `x shr 63` already IS the sign.
	if shrPastWidth(-8) != -1 'foldedPastWidth'
		return 3
	end 'foldedPastWidth'
	if shrDynamic(-8, d: 100) != -1 'dynamicPastWidth'
		return 4
	end 'dynamicPastWidth'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shl-zero-fills-whatever-the-operand-signedness -->
A LEFT shift vacates the *low* bits and always fills them with zeros — an unsigned left operand
changes nothing about it. Pinned so that "the left operand's type decides the fill" is not
over-applied to the one shift whose fill is not in question.
```maxon
typealias Wide = bits(64)

typealias Num = int(i64.min to i64.max)

function shlDynamic(v Wide, d Num) returns Wide
	return try v shl d otherwise panic("out of range")
end 'shlDynamic'

function shlPastWidth(v Wide) returns Wide
	return v shl 64
end 'shlPastWidth'

function main() returns ExitCode
	if shlDynamic(u64.max, d: 63) != i64.min 'topBitOnly'
		return 1
	end 'topBitOnly'
	if shlPastWidth(u64.max) != 0 'everyBitOut'
		return 2
	end 'everyBitOut'
	if shlDynamic(u64.max, d: 100) != 0 'everyBitOutDynamic'
		return 3
	end 'everyBitOutDynamic'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shift-signedness-survives-a-branch -->
⚠ A shift's fill is a property of its LEFT OPERAND'S TYPE, so it cannot depend on **which block the
operand is read in**. It is easy to lose: reading a variable outside the block that assigned
it mints a fresh SSA value, and resolving a ranged type by *searching for a variable
currently bound to that value* finds nothing, concludes "not a ranged type", and therefore
"signed" — `u64.max shr 60` then reads **15** in the entry block and **-1** after an `if`.

The same shift, on the same variable, in two blocks. It must give one answer.
```maxon
typealias Wide = bits(64)

typealias Num = int(i64.min to i64.max)

function afterBranch(v Wide, flag bool) returns Wide
	if flag 'taken'
		return v shr 60
	end 'taken'
	return 0
end 'afterBranch'

function insideLoop(v Wide, n Num) returns Wide
	var acc = 0 as Wide
	var i = 0 as Num
	while i < n 'each'
		acc = v shr 60
		i = i + 1
	end 'each'
	return acc
end 'insideLoop'

function main() returns ExitCode
	if afterBranch(u64.max, flag: true) != 15 'branch'
		return 1
	end 'branch'
	if insideLoop(u64.max, n: 3) != 15 'loop'
		return 2
	end 'loop'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shift-ranged-operand-is-64-bit -->
<!-- skip: language difference: a shift is done in its left operand's type, so a narrow operand shifted past that type's range fails with overflow, where maxon's computes it in the 64-bit word and checks the destination; a program widens the operand first (b as Count shl n) (README, Where it differs from Maxon: A shift past the width overflows) -->
⭐ **A RANGED LEFT OPERAND DECIDES A SHIFT'S FILL, NEVER ITS WIDTH.** A shift whose operands fit a
narrow ranged type is still a 64-bit op, because a **32-bit** lowering truncates the shift's *value*:
`(0-8) shl 29` on an `int(-2147483648 to 2147483647)` needs 61 bits to hold its answer, and at 32 it
would answer **0** — while the identical shift by a count the compiler cannot fold answers
**-4294967296**. That would be the folded path and the emitted path holding two opinions.

A bare `int` never narrows, so only a ranged operand can tell the two apart. Each case below compares the
two paths *against each other* — a folded count against a count passed as a parameter — so it fails if
they ever diverge, whatever they diverge to.
```maxon
typealias I32 = int(-2147483648 to 2147483647)

typealias U32 = int(0 to 4294967295)

typealias Num = int(i64.min to i64.max)

function shlBy(v Num, d Num) returns Num
	return v shl d
end 'shlBy'

function shrBy(v Num, d Num) returns Num
	return v shr d
end 'shrBy'

function main() returns ExitCode
	// NARROW SIGNED. The shift moves bits out of the declared type's width; that is legal, and the
	// answer needs all 64.
	let narrow = -8 as I32
	if (narrow shl 29) as Num != shlBy(-8, d: 29) 'signedFoldVsEmitted'
		return 1
	end 'signedFoldVsEmitted'
	if (narrow shl 29) as Num != -4294967296 'signedValue'
		return 2
	end 'signedValue'
	// A count above the narrow type's width. A 32-bit shift instruction takes its count mod 32, so
	// `shr 33` would have quietly become `shr 1`.
	if (narrow shr 33) as Num != shrBy(-8, d: 33) 'signedCountFoldVsEmitted'
		return 3
	end 'signedCountFoldVsEmitted'
	if narrow shr 33 != -1 'signedCountValue'
		return 4
	end 'signedCountValue'
	// NARROW UNSIGNED. Zero-filling, and still 64 bits wide.
	let wide = 4294967295 as U32
	if (wide shl 33) as Num != shlBy(4294967295, d: 33) 'unsignedFoldVsEmitted'
		return 5
	end 'unsignedFoldVsEmitted'
	if (wide shr 4) as Num != shrBy(4294967295, d: 4) 'unsignedShrFoldVsEmitted'
		return 6
	end 'unsignedShrFoldVsEmitted'
	if wide shr 4 != 268435455 'unsignedShrValue'
		return 7
	end 'unsignedShrValue'
	// A bare `int`, which never narrowed and so was always right. Here to show the ranged cases now
	// agree with it rather than merely with each other.
	let plain = -8 as Num
	if plain shl 29 != (narrow shl 29) as Num 'rangedAgreesWithPlain'
		return 8
	end 'rangedAgreesWithPlain'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shift-signedness-follows-the-cast -->
⚠ A cast to a ranged type emits no op, so `let w = p as Wide` leaves `w` and `p` **sharing one SSA
value** with two different declared types. Resolving a shift's ranged type by searching for a variable
bound to that value returns whichever the search reaches first — `p`'s — so `w shr 60` would sign-fill
a type declared unsigned and answer **-1**, where the same shift on a parameter declared `Wide`
answers **15**.

The cast is the whole of what the programmer wrote to say "treat this as unsigned". It has to be
what the shift reads.
```maxon
typealias Wide = bits(64)

typealias Num = int(i64.min to i64.max)

function viaCast(p Num) returns Wide
	let w = p as Wide
	return w shr 60
end 'viaCast'

function viaParam(w Wide) returns Wide
	return w shr 60
end 'viaParam'

function main() returns ExitCode
	if viaParam(u64.max) != 15 'declaredParam'
		return 1
	end 'declaredParam'
	if viaCast(-1) != 15 'castLocal'
		return 2
	end 'castLocal'
	if viaCast(-1) != viaParam(u64.max) 'twoRoutesOneType'
		return 3
	end 'twoRoutesOneType'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: shift-signedness-follows-the-cast-in-both-directions -->
The case above pins that the CAST decides the fill; these two pin what that costs, and the compiler got both
wrong in opposite directions for the same reason — `as` produced no value at all, so `w` and `p`
shared one SSA value and one tag.

**The SOURCE keeps its own type.** Making the cast decide the fill must not make it decide the
source's: after `let w = p as Wide`, `p` is still `Num`, and `p shr 60` must still sign-fill. An
in-place re-tag passes `shift-signedness-follows-the-cast` and fails here, which is exactly why that
case cannot pin this one — `15 - (-1)` is 16, `15 - 15` is 0, and `-1 - (-1)` is 0 too.

**And the cast runs the other way.** `v as Num` on an unsigned parameter has to make the shift
*sign*-fill, not merely stop it zero-filling: a rule stated only as "an unsigned target zero-fills"
leaves the unsigned→signed direction reading the SOURCE, and the compiler answered 15 where it must
answer -1.
```maxon
typealias Wide = bits(64)

typealias Num = int(i64.min to i64.max)

function sourceKeepsItsOwnType(p Num) returns Num
	let w = p as Wide
	return try ((w shr 60) as Num) - (p shr 60) otherwise panic("out of range")
end 'sourceKeepsItsOwnType'

function castToSigned(v Wide) returns Num
	let n = v as Num
	return n shr 60
end 'castToSigned'

function main() returns ExitCode
	if sourceKeepsItsOwnType(-1) != 16 'sourceKeeps'
		return 1
	end 'sourceKeeps'
	if castToSigned(u64.max) != -1 'toSigned'
		return 2
	end 'toSigned'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: and-hands-its-operands-ranged-alias-down -->
⭐ **`and` CAN ONLY CLEAR BITS, SO THE AND OF TWO `Wide`s IS A `Wide` — and a compiler that forgets
that has not lost one instruction, it has lost the value's TYPE.** `let m = a and b` over two
`bits(64)` parameters produces a value the program never named a type for, so every later
question about it falls back to the bare `int` default, which is SIGNED: `m shr 60` sign-fills,
`m / 3` divides signed, and `"{m}"` prints `-1`. All three are the same wrong answer, read three
ways, and they are not hypothetical — the AArch64 logical-immediate encoder *is* this expression
(`imm = value and mask`, then `imm shr rotationStart`), and a sign-filled shift made its `imms` come
out `63`, the RESERVED encoding, instead of `47`.

**`or` and `xor` hand the alias down where it is closed under them, and prove nothing by it.** They SET
bits, so `0x0F or 0xF0` is `0xFF` — a result above both operands' high bound — but over a full-width alias
such as `Wide` the result is still a value of its operands' type, so `m shr 60` over two `Wide`s fills with
zeros as it does for `and`. Over a narrower alias the result is an unnamed signed number. Only `and` is
bounded by its operands.
```maxon
typealias Wide = bits(64)

typealias Num = int(i64.min to i64.max)

function andThenShift(a Wide, b Wide) returns Wide
	let m = a and b
	return m shr 60
end 'andThenShift'

function andThenDivide(a Wide, b Wide) returns Wide
	let m = a and b
	return m / 3
end 'andThenDivide'

function orThenShift(a Wide, b Wide) returns Num
	let m = a or b
	return m shr 60
end 'orThenShift'

function xorThenShift(a Wide, b Wide) returns Num
	let m = a xor b
	return m shr 60
end 'xorThenShift'

function main() returns ExitCode
	if andThenShift(u64.max, b: u64.max) != 15 'andKeepsUnsigned'
		return 1
	end 'andKeepsUnsigned'
	if andThenDivide(u64.max, b: u64.max) != 6148914691236517205 'andDividesUnsigned'
		return 2
	end 'andDividesUnsigned'
	if orThenShift(u64.max, b: 0) != 15 'orCarriesTheAlias'
		return 3
	end 'orCarriesTheAlias'
	if xorThenShift(u64.max, b: 0) != 15 'xorCarriesTheAlias'
		return 4
	end 'xorCarriesTheAlias'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: an-and-result-is-no-proof-of-a-low-bound-above-zero -->
⚠ **THE INHERITANCE IS A PROOF ONLY WHERE THE RANGE IS CLOSED UNDER `and`, AND `int(1 to 100)` IS
NOT.** `1 and 2` is `0` — below the low bound — so an `and` over two `Small`s may produce a value
`Small` forbids. A compiler that stamped the alias on anyway would let the divide-by-zero proof read
a `neverZero` that is false, compile a BARE divide, and turn a catchable `DivisionByZero` into an
uncatchable hardware fault. The `try` below is what must still be needed, and `7` is what must still
come back.
```maxon
typealias Small = int(1 to 100)

typealias Num = int(i64.min to i64.max)

function guarded(a Small, b Small) returns Num
	return try (100 / (a and b)) otherwise 7
end 'guarded'

function main() returns ExitCode
	if guarded(1, b: 2) != 7 'zeroIsCaught'
		return 1
	end 'zeroIsCaught'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: an-and-does-not-launder-an-unproven-merge-into-a-proof -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (README, Where it differs from Maxon: Arithmetic that can fail needs a proof or a `try`) -->
⛔⛔ **AN `and` THAT CHANGES NOTHING MUST NOT CHANGE WHAT IS PROVEN.** The inheritance above hands an
operand's ranged alias to the `and`'s result, so the operand must really be inside that alias. A loop's
merge of a ranged `var` is: every rebind is a range door, so `n = n + 10` is checked against `Bits` at the
store. The seventh step would make `n` **71**, and the program panics there — `m = n and 127` never sees a
count its alias does not admit, and `1 shl m` can never differ from `1 shl n`.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Bits = int(0 to 63)

function main() returns ExitCode
	var n = 1 as Bits
	var i = 0 as Num
	while i < 7 'step'
		n = n + 10
		i = i + 1
	end 'step'
	if n != 71 'reached'
		return 1
	end 'reached'
	let m = n and 127
	if m != 71 'laundered'
		return 2
	end 'laundered'
	if 1 shl m != 0 'shl'
		return 3
	end 'shl'
	return 42
end 'main'
```
```exitcode
1
```
```stderr
panic at an-and-does-not-launder-an-unproven-merge-into-a-proof.test:9: Range check failed: value outside typealias 'Bits'
Stack trace:
  in main
  in mrt_start
```

<!-- test: proven-count-at-the-boundary -->
<!-- skip: language difference: a shift whose result is past the range of its type fails with overflow, where maxon's gives 0 (README, Where it differs from Maxon: A shift past the width overflows) -->
⭐ **A COUNT WHOSE DECLARED TYPE CANNOT PUT IT OUT OF RANGE NEEDS NO RUNTIME GUARD — AND MUST STILL
ANSWER THE SAME.** The saturation a shift by an unfoldable count carries exists to fold a count
outside `0..63` back to the answer the folded form gives. A count declared `int(0 to 63)` can never
BE outside `0..63`, so the whole of it computes a mask that is always zero, and the compiler hands the
operand straight to the instruction (`Parser.shiftCountIsProvenUnguarded`). The answers below are
what makes that sound rather than merely cheaper: **both ends of the range, all three fills.**

The count reaches the shift as a PARAMETER, which is where the proof lives — the declared type, not
the argument. `boundary` is what stops the caller's side folding, so no shift here is a folded one.

⚠ `shr-signedness-is-the-left-operand-only` above already declares this exact `int(0 to 63)` and is
the shape this builds on; it pins the FILL a ranged count must not decide, and this pins the OPS a
ranged count does decide.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Word = bits(64)

typealias Bits = int(0 to 63)

function shlBy(value Num, n Bits) returns Num
	return value shl n
end 'shlBy'

function shrBy(value Num, n Bits) returns Num
	return value shr n
end 'shrBy'

function shrWordBy(value Word, n Bits) returns Word
	return value shr n
end 'shrWordBy'

function boundary(step Num) returns Bits
	return (step * 63) as Bits
end 'boundary'

function main() returns ExitCode
	let low = boundary(0)
	let high = boundary(1)
	if shlBy(1, n: low) != 1 'shlZero'
		return 1
	end 'shlZero'
	if shlBy(1, n: high) != -9223372036854775807 - 1 'shlTop'
		return 2
	end 'shlTop'
	if shrBy(-8, n: low) != -8 'shrZero'
		return 3
	end 'shrZero'
	if shrBy(-8, n: high) != -1 'shrTop'
		return 4
	end 'shrTop'
	if shrWordBy(u64.max, n: low) != u64.max 'shrWordZero'
		return 5
	end 'shrWordZero'
	if shrWordBy(u64.max, n: high) != 1 'shrWordTop'
		return 6
	end 'shrWordTop'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: a-count-whose-alias-reaches-64-keeps-the-guard -->
<!-- skip: language difference: a shift whose result is past the range of its type fails with overflow, where maxon's gives 0 (README, Where it differs from Maxon: A shift past the width overflows) -->
⚠ **THE BOUND IS `0..63`, NOT "SOMETHING SMALL", AND ONE PAST IT IS THE WHOLE DIFFERENCE.** `int(0
to 64)` differs from `int(0 to 63)` by exactly one value, and that value is the one the hardware
masks: unguarded, `7 shl 64` is `7 shl 0` — **7**, the operand UNCHANGED — and `u64.max shr 64` is
`u64.max`. Every answer here is the saturated one, which is the same answer the folded `shl 64`
gives above.

This is the case that fails if the elision reads its upper bound off anything but the count the
instruction takes as written.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Word = bits(64)

typealias UpTo64 = int(0 to 64)

function shlBy(value Num, n UpTo64) returns Num
	return value shl n
end 'shlBy'

function shrBy(value Num, n UpTo64) returns Num
	return value shr n
end 'shrBy'

function shrWordBy(value Word, n UpTo64) returns Word
	return value shr n
end 'shrWordBy'

function widen(step Num) returns UpTo64
	return (step * 64) as UpTo64
end 'widen'

function main() returns ExitCode
	let past = widen(1)
	if shlBy(7, n: past) != 0 'shl'
		return 1
	end 'shl'
	if shrBy(-1, n: past) != -1 'shrSign'
		return 2
	end 'shrSign'
	if shrWordBy(u64.max, n: past) != 0 'shrZeroFill'
		return 3
	end 'shrZeroFill'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: a-bare-int-count-keeps-the-guard -->
<!-- skip: language difference: a shift whose result is past the range of its type fails with overflow, where maxon's gives 0 (README, Where it differs from Maxon: A shift past the width overflows) -->
**A VALUE THAT DECLARES NO BOUNDS PROVES NOTHING**, and a loop counter is the commonest one: `n`
here is a bare `int`, so nothing states where it can reach and the guard stays exactly where it was.
Masked, `7 shl 68` would be `7 shl 4` = **112** and `1024 shr 68` would be `1024 shr 4` = **64**;
both are 0.

⚠ Its twin is `shift-by-parameter-count` above, which keeps the guard for the OTHER reason — a count
declared `int(i64.min to i64.max)` states bounds, and they reach far outside what the instruction
takes. Two different arms of one question, and neither implies the other.
```maxon
function main() returns ExitCode
	var seen = 0 as Count
	for n in 68 upto 72 'each'
		if 7 shl n != 0 'shl'
			return 1
		end 'shl'
		if 1024 shr n != 0 'shr'
			return 2
		end 'shr'
		seen = seen + 1
	end 'each'
	if seen != 4 'iterations'
		return 3
	end 'iterations'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: a-byte-operand-with-a-proven-count-is-still-64-bit -->
<!-- skip: language difference: a shift is done in its left operand's type, so a narrow operand shifted past that type's range fails with overflow, where maxon's computes it in the 64-bit word and checks the destination; a program widens the operand first (b as Count shl n) (README, Where it differs from Maxon: A shift past the width overflows) -->
⭐ **A PROVEN COUNT CHANGES THE COUNT'S OPS, NEVER THE SHIFT'S WIDTH.**
`shift-ranged-operand-is-64-bit` pins that a narrow ranged LEFT operand decides a shift's fill and
never its width; this is that rule under a count whose declared type let the compiler drop the
saturation. Losing the width here would be the same wrong answer arriving by a new route: `200 shl
10` needs 18 bits and `255 shl 56` needs all 64, so an 8-bit shift would answer 0 for both.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

typealias Bits = int(0 to 63)

function shlLowByte(n Bits) returns Num
	let b = 200 as Byte
	return b shl n
end 'shlLowByte'

function shlTopByte(n Bits) returns Num
	let b = 255 as Byte
	return b shl n
end 'shlTopByte'

function shrLowByte(n Bits) returns Num
	let b = 200 as Byte
	return b shr n
end 'shrLowByte'

function bits(step Num) returns Bits
	return step as Bits
end 'bits'

function main() returns ExitCode
	if shlLowByte(bits(10)) != 204800 'tenBits'
		return 1
	end 'tenBits'
	if shlTopByte(bits(56)) != -72057594037927936 'topByte'
		return 2
	end 'topByte'
	if shrLowByte(bits(3)) != 25 'shrByte'
		return 3
	end 'shrByte'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: a-proven-count-through-a-cast-site -->
<!-- skip: language difference: a shift whose result is past the range of its type fails with overflow, where maxon's gives 0 (README, Where it differs from Maxon: A shift past the width overflows) -->
**THE CAST SITE IS THE PROOF.** A parameter is guarded at the callee's entry; an `as` is guarded at
the cast. Both leave a value that denotes its alias and is inside it, so a count minted by `i as
Bits` inside a loop is as proven as one that arrived declared — and if it were not, the cast's own
range check would have refused the value before the shift ever saw it.

The counts are the loop's, so no shift here is folded; the sums are the answers, and the second one
reaches the top of the range.
```maxon
typealias Bits = int(0 to 63)

function main() returns ExitCode
	var acc = 0 as FullRangeInt
	for i in 0 upto 8 'lowBits'
		let n = i as Bits
		acc = acc + (1 shl n)
	end 'lowBits'
	if acc != 255 'sum'
		return 1
	end 'sum'
	var top = 0 as FullRangeInt
	for i in 0 upto 2 'boundary'
		let n = (i * 63) as Bits
		top = top + (1 shl n)
	end 'boundary'
	if top != -9223372036854775807 'topSum'
		return 2
	end 'topSum'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: a-count-whose-alias-reaches-below-zero-keeps-the-guard -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (README, Where it differs from Maxon: Arithmetic that can fail needs a proof or a `try`) -->
⚠ **THE OTHER END OF THE BOUND.** An alias may
reach below 0 as well as above 63, and `int(-1 to 5)` is small in every direction but one. A count
of -1 masks to **63** in the hardware, so an elision that checked only the upper bound would turn
`1 shl -1` into `1 shl 63` — the MAXIMUM left shift — and `u64.max shr -1` into **1**.

⭐⭐ **WHAT THIS CASE PINS IS THE SHIFT PANIC.** The first negative shift aborts, in `shlBy` — the callee,
not `main`, which is what says the guard rides the shift and not the call site.

⚠ **AND IT SEES THE LOWER BOUND, WHICH IS THE WHOLE REASON IT EXISTS.** `int(-1 to 5)` is small in
every direction but one, and an elision that checked only the upper bound would hand `1 shl -1` straight to
the hardware — which masks it to `1 shl 63`, the MAXIMUM left shift, and returns 42 with every comparison
below satisfied. The panic is what an elision would silently remove.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Word = bits(64)

typealias Small = int(-1 to 5)

function shlBy(value Num, n Small) returns Num
	return value shl n
end 'shlBy'

function shrBy(value Num, n Small) returns Num
	return value shr n
end 'shrBy'

function shrWordBy(value Word, n Small) returns Word
	return value shr n
end 'shrWordBy'

function below(step Num) returns Small
	return (-step) as Small
end 'below'

function main() returns ExitCode
	let negative = below(1)
	if shlBy(1, n: negative) != 0 'shl'
		return 1
	end 'shl'
	if shrBy(-4, n: negative) != -1 'shrSign'
		return 2
	end 'shrSign'
	if shrWordBy(u64.max, n: negative) != 0 'shrZeroFill'
		return 3
	end 'shrZeroFill'
	// The in-range end of the same alias, so the case cannot pass by refusing the whole type.
	if shlBy(1, n: below(-5)) != 32 'shlInRange'
		return 4
	end 'shlInRange'
	return 42
end 'main'
```
```stderr
panic at a-count-whose-alias-reaches-below-zero-keeps-the-guard.test:7: negative shift count
Stack trace:
  in shlBy
  in main
  in mrt_start
```
```exitcode
1
```

<!-- test: a-rebound-count-is-proven-around-a-loop -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (README, Where it differs from Maxon: Arithmetic that can fail needs a proof or a `try`) -->
⛔⛔ **A SHIFT COUNT REACHED THROUGH A LOOP'S MERGE IS PROVEN BY THE REBIND DOOR.** The cases above
prove a count through a PARAMETER (guarded at the callee's entry) and through an `as` (guarded at the
cast). A `var` reassigned around a loop is proven the same way: every rebind of a ranged `var` is a range
door, so `n = n + 10` is checked against `Bits` at the store and the loop's header phi never holds a
value outside `int(0 to 63)`. The seventh step would make `n` **71**, and the program panics there — an
elided saturation below it can never meet a count the hardware would mask.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Word = bits(64)

typealias Bits = int(0 to 63)

function main() returns ExitCode
	var n = 1 as Bits
	var i = 0 as Num
	while i < 7 'step'
		n = n + 10
		i = i + 1
	end 'step'
	if n != 71 'reached'
		return 1
	end 'reached'
	if 1 shl n != 0 'shl'
		return 2
	end 'shl'
	let negative = -4
	if negative shr n != -1 'shrSign'
		return 3
	end 'shrSign'
	let w = u64.max as Word
	if w shr n != 0 'shrZeroFill'
		return 4
	end 'shrZeroFill'
	return 42
end 'main'
```
```exitcode
1
```
```stderr
panic at a-rebound-count-is-proven-around-a-loop.test:10: Range check failed: value outside typealias 'Bits'
Stack trace:
  in main
  in mrt_start
```

<!-- test: a-merged-count-is-not-proven-through-a-fallback -->
<!-- skip: language difference: a shift whose result is past the range of its type fails with overflow, where maxon's gives 0 (README, Where it differs from Maxon: A shift past the width overflows) -->
⚠ **A MERGE THAT CAN CARRY A COUNT ITS ALIAS NEVER ADMITTED: `try … otherwise <computed value>`.**
The ok edge is the callee's own guarded `return`, so a `try f() otherwise 0` merge IS provable and
keeps its elision — but a computed fallback is not range-checked, so the merge below denotes `Bits`
while holding **100**. One rule covers both: the edge proves, or the claim is withheld. The fallback is
the sum of two opaque calls rather than a literal, because `requireOtherwiseInRangedReturn` refuses an
out-of-range literal fallback outright.

Masked, `1 shl 100` would be `1 shl 36` = **68719476736**. It is 0 here.
```maxon
typealias Bits = int(0 to 63)

union Missing implements Error
	nothing
end 'Missing'

function firstBit(ok bool) returns Bits throws Missing
	if not ok 'absent'
		throw Missing.nothing
	end 'absent'
	return 3
end 'firstBit'

function opaque(v Bits) returns Bits
	return v
end 'opaque'

function main() returns ExitCode
	let wide = opaque(50) + opaque(50)
	let n = try firstBit(false) otherwise wide
	if n != 100 'reached'
		return 1
	end 'reached'
	if 1 shl n != 0 'shl'
		return 2
	end 'shl'
	let negative = -4
	if negative shr n != -1 'shrSign'
		return 3
	end 'shrSign'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: a-runtime-narrow-operand-under-a-proven-count -->
<!-- skip: language difference: a shift is done in its left operand's type, so a narrow operand shifted past that type's range fails with overflow, where maxon's computes it in the 64-bit word and checks the destination; a program widens the operand first (b as Count shl n) (README, Where it differs from Maxon: A shift past the width overflows) -->
⚠ **THE OPERAND THE COMPILER CANNOT FOLD, WHICH IS THE HALF EVERY OTHER WIDTH CASE HERE MISSES.**
`shift-ranged-operand-is-64-bit` and `a-byte-operand-with-a-proven-count-is-still-64-bit` both hold a
narrow ranged operand the parser can FOLD (`let b = 200 as Byte`), so both are answered by the
folding path. Here the operand ARRIVES as a `Byte` parameter and the count as a `Bits` parameter, so
neither is folded and the emitted instruction is the whole answer: `200 shl 10` is **204800** and
`200 shr 5` is **6**, at 64 bits, whatever the two declared ranges are.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

typealias Bits = int(0 to 63)

function shlByteByBits(b Byte, n Bits) returns Num
	return b shl n
end 'shlByteByBits'

function shrByteByBits(b Byte, n Bits) returns Num
	return b shr n
end 'shrByteByBits'

function byteOf(step Num) returns Byte
	return (step * 100) as Byte
end 'byteOf'

function bitsOf(step Num) returns Bits
	return (step * 5) as Bits
end 'bitsOf'

function main() returns ExitCode
	if shlByteByBits(byteOf(2), n: bitsOf(2)) != 204800 'shl'
		return 1
	end 'shl'
	if shrByteByBits(byteOf(2), n: bitsOf(0)) != 200 'shrZero'
		return 2
	end 'shrZero'
	if shrByteByBits(byteOf(2), n: bitsOf(1)) != 6 'shr'
		return 3
	end 'shr'
	return 42
end 'main'
```
```exitcode
42
```


<!-- test: bitwise-operators.a-counted-loop-count-is-proven -->
<!-- skip: language difference: a shift whose result is past the range of its type fails with overflow, where maxon's gives 0 (README, Where it differs from Maxon: A shift past the width overflows) -->
A counted loop's counter denotes no alias, but the loop proves it an interval, and `i` here is `0 … 63`,
exactly the counts the instruction takes as written. The shift is emitted bare, and the answer is the
same one the saturating form gives: all 64 bits set.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	var t = 0 as Integer
	for i in 0 upto 64 'l'
		t = t + (1 shl i)
	end 'l'
	print("t={t}\n")
	return 0
end 'main'
```
```stdout
t=-1
```

<!-- test: bitwise-operators.a-count-computed-from-ranged-operands-is-proven-by-their-ranges -->
<!-- skip: language difference: a shift whose result is past the range of its type fails with overflow, where maxon's gives 0 (README, Where it differs from Maxon: A shift past the width overflows) -->
A count that is a product, sum or difference of ranged operands lies in the interval their ranges give, and the shift is bare exactly when that interval is inside `0 … 63`. `row * 16` is `16 … 48`, `16 - nibbles * 4` is `4 … 12` and `a + b` is `0 … 40`: all three run bare and give the plain answers. `a * 4` over `0 … 20` reaches 80, so its guard stays and a count of 80 or 64 shifts every bit out (masked, `1 shl 80` would be `1 shl 16` and `1 shl 64` would be 1).
```maxon
typealias Num = int(i64.min to i64.max)

typealias Row = int(1 to 3)

typealias Nibbles = int(1 to 3)

typealias Steps = int(0 to 20)

function rowShift(value Num, row Row) returns Num
	return value shl (row * 16)
end 'rowShift'

function nibbleShift(value Num, nibbles Nibbles) returns Num
	return value shr (16 - nibbles * 4)
end 'nibbleShift'

function sumShift(value Num, a Steps, b Steps) returns Num
	return value shl (a + b)
end 'sumShift'

function pastShift(value Num, a Steps) returns Num
	return value shl (a * 4)
end 'pastShift'

function main() returns ExitCode
	if rowShift(1, row: 3) != 281474976710656 'row'
		return 1
	end 'row'
	if rowShift(1, row: 1) != 65536 'rowOne'
		return 2
	end 'rowOne'
	if nibbleShift(65536, nibbles: 1) != 16 'nibble'
		return 3
	end 'nibble'
	if nibbleShift(65536, nibbles: 3) != 4096 'nibbleThree'
		return 4
	end 'nibbleThree'
	if sumShift(1, a: 20, b: 20) != 1099511627776 'sum'
		return 5
	end 'sum'
	if pastShift(1, a: 15) != 1152921504606846976 'pastEdge'
		return 6
	end 'pastEdge'
	if pastShift(1, a: 16) != 0 'pastSixtyFour'
		return 7
	end 'pastSixtyFour'
	if pastShift(1, a: 20) != 0 'pastEighty'
		return 8
	end 'pastEighty'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.a-negation-over-a-narrow-alias-is-a-signed-number -->
⛔⛔ **A RESULT WEARS AN OPERAND'S ALIAS ONLY WHERE THE ALIAS IS CLOSED UNDER THE OPERATOR.** `-b` over an
`int(0 to 100)` is `[-100, 0]`, a number the alias cannot hold, so it is an UNNAMED SIGNED value: the
quotient and the right shift after it read the sign, not the alias's `0` low bound. A compiler that let the
negation keep the name divides it UNSIGNED and answers a number near 2^63.
```maxon
typealias Small = int(0 to 100)

typealias Num = int(i64.min to i64.max)

function negatedHalf(b Small) returns Num
	return (-b) / 2
end 'negatedHalf'

function negatedShift(b Small) returns Num
	return (-b) shr 1
end 'negatedShift'

function main() returns ExitCode
	if negatedHalf(7) != -3 'divide'
		return 1
	end 'divide'
	if negatedShift(7) != -4 'shift'
		return 2
	end 'shift'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.a-complement-over-a-narrow-alias-is-a-signed-number -->
⛔⛔ **`not` IS `-1 - x`, SO IT LEAVES A NON-NEGATIVE ALIAS FOR EVERY OPERAND.** `not b` over an `int(0 to 100)`
is `[-101, -1]`.
```maxon
typealias Small = int(0 to 100)

typealias Num = int(i64.min to i64.max)

function complementHalf(b Small) returns Num
	return (not b) / 2
end 'complementHalf'

function complementShift(b Small) returns Num
	return (not b) shr 1
end 'complementShift'

function main() returns ExitCode
	if complementHalf(7) != -4 'divide'
		return 1
	end 'divide'
	if complementShift(7) != -4 'shift'
		return 2
	end 'shift'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.an-xor-with-minus-one-over-a-narrow-alias-is-a-signed-number -->
⛔⛔ **AN `xor` WITH A NEGATIVE OPERAND IS NEGATIVE, AND THE OPERAND'S ALIAS CANNOT HOLD IT.** `b xor -1` is
`not b`.
```maxon
typealias Small = int(0 to 100)

typealias Num = int(i64.min to i64.max)

function flippedHalf(b Small) returns Num
	return (b xor -1) / 2
end 'flippedHalf'

function main() returns ExitCode
	if flippedHalf(7) != -4 'divide'
		return 1
	end 'divide'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.a-difference-over-a-narrow-alias-divides-signed -->
⛔⛔ **A DIFFERENCE WEARS ITS OPERANDS' NAME AND PROVES NOTHING ABOUT IT, SO THE NAME DECIDES NO SIGNEDNESS.**
`b - 10` over an `int(0 to 100)` is `-3` at `b = 7`; the quotient is `-1`, not the unsigned quotient of the bit
pattern.
```maxon
typealias Small = int(0 to 100)

typealias Num = int(i64.min to i64.max)

function differenceHalf(b Small) returns Num
	return (b - 10) / 2
end 'differenceHalf'

function differenceShift(b Small) returns Num
	return (b - 10) shr 1
end 'differenceShift'

function differenceIsLess(b Small) returns bool
	return (b - 10) < 5
end 'differenceIsLess'

function main() returns ExitCode
	if differenceHalf(7) != -1 'divide'
		return 1
	end 'divide'
	if differenceShift(7) != -2 'shift'
		return 2
	end 'shift'
	if not differenceIsLess(7) 'compare'
		return 3
	end 'compare'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.a-full-width-unsigned-alias-keeps-its-name-under-complement-and-a-pattern-wraps-under-negation -->
**A FULL-WIDTH UNSIGNED ALIAS IS CLOSED UNDER `not`, `or` AND `xor`, AND A `bits(64)` PATTERN UNDER `-` TOO** —
they wrap modulo 2^64 and every result is a value of the alias. The result keeps the name, so the quotient and
the shift after it are UNSIGNED. (`-c` over a `Count` is refused: see `range-check-panic`.)
```maxon
typealias Count = int(0 to u64.max)

typealias Wide = bits(64)

function complementShift(c Count) returns Count
	return (not c) shr 1
end 'complementShift'

function flippedHalf(c Count) returns Count
	return (c xor 18446744073709551615) / 2
end 'flippedHalf'

function wideComplementShift(w Wide) returns Wide
	return (not w) shr 60
end 'wideComplementShift'

function wideNegatedShift(w Wide) returns Wide
	return (-w) shr 60
end 'wideNegatedShift'

function main() returns ExitCode
	if complementShift(0) != 9223372036854775807 'complementShift'
		return 2
	end 'complementShift'
	if flippedHalf(0) != 9223372036854775807 'flippedHalf'
		return 3
	end 'flippedHalf'
	if wideComplementShift(0) != 15 'wideComplementShift'
		return 4
	end 'wideComplementShift'
	if wideNegatedShift(1) != 15 'wideNegatedShift'
		return 5
	end 'wideNegatedShift'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.a-ternary-merge-of-a-difference-reads-signed -->
⛔⛔ **A VALUE'S SIGNEDNESS DOES NOT DEPEND ON WHICH EDGE MADE IT.** `b - 10` wears `Small` without proving it, and a merge of that value with a `Small` is a new value wearing the same name: it must read signed too, for the divide, the shift and the decimal renderer.
```maxon
typealias Small = int(0 to 100)

typealias Num = int(i64.min to i64.max)

function half(b Small, c bool) returns Num
	let d = (b - 10) if c else b
	return (d / 2) as Num
end 'half'

function shifted(b Small, c bool) returns Num
	let d = (b - 10) if c else b
	return (d shr 1) as Num
end 'shifted'

function shown(b Small, c bool) returns String
	let d = (b - 10) if c else b
	return "{d}"
end 'shown'

function main() returns ExitCode
	if half(5, c: true) != -2 'divide'
		return 1
	end 'divide'
	if shifted(5, c: true) != -3 'shift'
		return 2
	end 'shift'
	if shown(5, c: true) != "-5" 'render'
		return 3
	end 'render'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.a-match-merge-of-a-difference-reads-signed -->
The same through a `match` expression's merge.
```maxon
typealias Small = int(0 to 100)

typealias Num = int(i64.min to i64.max)

function half(b Small, n Count) returns Num
	let d = match n 'pick'
		0 gives b - 10
		default gives b
	end 'pick'
	return (d / 2) as Num
end 'half'

function main() returns ExitCode
	if half(5, n: 0) != -2 'divide'
		return 1
	end 'divide'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.a-try-otherwise-merge-of-a-difference-reads-signed -->
The same through the fallback of a `try … otherwise`.
```maxon
typealias Small = int(0 to 100)

typealias Num = int(i64.min to i64.max)

function fetch(b Small) returns Small throws ArrayError
	if b < 200 'always'
		throw ArrayError.indexOutOfBounds
	end 'always'
	return b
end 'fetch'

function half(b Small) returns Num
	let d = try fetch(b) otherwise b - 10
	return (d / 2) as Num
end 'half'

function main() returns ExitCode
	if half(5) != -2 'divide'
		return 1
	end 'divide'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.a-closure-captures-a-difference-as-signed -->
A closure that captures the difference reads it signed: the capture is neither a proof of the alias nor a reason to read it unsigned.
```maxon
typealias Small = int(0 to 100)

typealias Num = int(i64.min to i64.max)

typealias Thunk = function() returns Num

function make(b Small) returns Thunk
	let d = b - 10
	return function() gives (d / 2) as Num
end 'make'

function main() returns ExitCode
	let g = make(5)
	if g() != -2 'divide'
		return 1
	end 'divide'
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: bitwise-operators.a-closure-capturing-a-difference-still-meets-the-parameter-door -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (README, Where it differs from Maxon: Arithmetic that can fail needs a proof or a `try`) -->
A captured value that wears `Small` without proving it is checked where it enters a `Small` parameter inside the closure.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

typealias Thunk = function() returns Small

function make(b Small) returns Thunk
	let d = b - 10
	return function() gives take(d)
end 'make'

function main() returns ExitCode
	let g = make(5)
	return g() as ExitCode
end 'main'
```
```exitcode
1
```
```stderr
panic at bitwise-operators.a-closure-capturing-a-difference-still-meets-the-parameter-door.test:4: Range check failed: value outside typealias 'Small'
Stack trace:
  in take
  in make$closure_0
  in main
  in mrt_start
```
