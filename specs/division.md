---
feature: division
status: selfhosted
keywords: [arithmetic, division, modulo, idiv, register-allocator, fixed-register]
category: operators
---

# Integer division and modulo

## Documentation

Maxon's `/` (division) and `mod` (modulo) are signed integer operations that
truncate toward zero. They bind at the MULTIPLICATIVE precedence level — the same
as `*` — so `10 + 20 / 4` groups as `10 + (20 / 4)` = 15, and `2 * 6 mod 4` (all
left-associative at one level) groups as `((2 * 6) mod 4)` = 0.

They are the first operations to need a HARD fixed-physical-register constraint.
x64's divide takes its dividend in `RDX:RAX`, or in the low 32 bits of each, and leaves the QUOTIENT in `RAX` and the
REMAINDER in `RDX`. So the register allocator must keep the divisor, and every value live across the divide, out of both:
the liveness pass takes them from the forms' implicit-register masks, and forbids them for the divisor operand too, which
dies at the divide. The cases below whose operands nothing folds hold that: a divisor colored into `RDX`, or a value the
divide overwrites, changes what they print or exit with.

Where the ranges put both operands in the signed or in the unsigned values of 32 bits, x64 divides them in 32. A signed
divide tests its divisor for `-1` only where the ranges allow the least value of the width it divides in over `-1`; an
unsigned one never does.

⭐ **DIVIDE-BY-ZERO IS A LANGUAGE-LEVEL THROW, NOT A HARDWARE TRAP.** `/` and `mod` are FALLIBLE: a divisor the compiler cannot prove non-zero makes the
divide a throwing operation, so it must sit in a `try (a / b) otherwise …` or the program is refused
with E3057; a divisor it holds as the constant 0 is refused outright with E3103; and a divisor it
proves non-zero — a non-zero literal, or a ranged type whose range excludes 0 — is divided with no check against 0 and no
call. `specs/safety.md` owns the rule and its tests. A divide of this file that has no `try` is over a provably non-zero
divisor.

⚠ **`/` AND `mod` PART WAYS AT `i64.min` BY `-1`.** `a mod -1` is `0` for every `a`, so `mod` answers `0` and cannot fail.
`i64.min / -1` has no representable quotient: the divide fails with an overflow, which the `try` around it
catches as it does a zero divisor. `specs/safety.md` owns both rules and their cases. Wherever the divisor's type or value rules
`-1` out, the divide cannot overflow.

A divide that can fail carries its failures in the IR (`--emit-ir`): a `guard` of the divisor against `0` ahead of the
`div`, and, for a signed quotient whose divisor might be `-1` and whose dividend might be `i64.min`, an `else` edge on the `div`
itself. So a checked divide is still a divide under the `RAX`/`RDX` constraint described above and not a call, and a
fixed-register case tests it as well as one with no `try`.

⚠ **THE PROOF IS WHAT KEEPS A FAILURE EDGE OFF THE COMMON PATH.** A divisor that is a literal other than `0` and `-1`,
or a ranged type whose range excludes `0` and `-1` — `int(1 to 1000)` included — makes the `div` bare: no `guard`, no
`else`.

⚠ **A LITERAL `-1` DIVISOR OF `mod` ANSWERS `0` FOR ANY DIVIDEND.** `100 / (10 mod -1)` is E3103, a division by a constant zero,
rather than a run-time throw. `safety.md`'s `mod-by-a-minus-one-literal-is-zero` pins the answer for a dividend the
compiler cannot see.

⚠ **A DIVISOR THAT IS LIVE AFTER A CHECKED DIVIDE COMES BACK UNCHANGED.** The register allocator may reuse the divisor's register
for the divide's result whenever the divisor is dead after it, which is the correct thing to do and looks alarming.
`divisor-is-read-after-a-checked-divide` below is what turns that from a reading of the emitted code into a checked claim: a divisor
still live afterwards must come back UNCHANGED, including the zero that took the error edge.

## Tests

<!-- test: div-simple -->
`20 / 4` = 5.
```maxon
function main() returns ExitCode
	return 20 / 4
end 'main'
```
```exitcode
5
```

<!-- test: mod-simple -->
`17 mod 5` = 2.
```maxon
function main() returns ExitCode
	return 17 mod 5
end 'main'
```
```exitcode
2
```

<!-- test: div-truncates -->
`100 / 7` = 14 — integer division truncates toward zero (14.28… → 14).
```maxon
function main() returns ExitCode
	return 100 / 7
end 'main'
```
```exitcode
14
```

<!-- test: mod-remainder -->
`100 mod 7` = 2 (100 = 14·7 + 2).
```maxon
function main() returns ExitCode
	return 100 mod 7
end 'main'
```
```exitcode
2
```

<!-- test: div-precedence -->
`/` binds tighter than `+`: `10 + 20 / 4` is `10 + (20 / 4)` = 10 + 5 = 15, not
`(10 + 20) / 4` = 7.
```maxon
function main() returns ExitCode
	return 10 + 20 / 4
end 'main'
```
```exitcode
15
```

<!-- test: mod-precedence -->
`mod` sits at the multiplicative level alongside `*`, left-associative: `2 * 6 mod 4`
is `((2 * 6) mod 4)` = `12 mod 4` = 0, not `2 * (6 mod 4)` = 4.
```maxon
function main() returns ExitCode
	return 2 * 6 mod 4
end 'main'
```
```exitcode
0
```

<!-- test: div-mod-variables -->
`/` and `mod` over VARIABLES, both dividing the same `a` by the same `b`, which are elements of an array, so that
nothing folds them. `a` and `b` are each live across BOTH divides, and the first quotient across the second, so the
allocator keeps all three out of `RAX` and `RDX`. `q = 100 / 7 = 14`, `r = 100 mod 7 = 2`, `q + r = 16`.
```maxon
typealias Operand = int(1 to 1000)

typealias Operands = Array with Operand

function main() returns ExitCode
	let given = [100, 7] as Operands
	let a = try given.get(0) otherwise panic("no dividend")
	let b = try given.get(1) otherwise panic("no divisor")
	let q = a / b
	let r = a mod b
	return try (q + r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
16
```

<!-- test: div-in-loop -->
Division inside a loop, where the divisor is the loop-carried counter `i`. `i` is live across every divide AND updated
each iteration, so it MUST be colored to a register that is neither `RAX` (the dividend) nor `RDX` (which the divide
overwrites). Sum of `100 / i` for `i = 1..6`: 100 + 50 + 33 + 25 + 20 + 16 = 244. The last `i` is an element of an array,
so that nothing folds the loop.

⚠ The counter is cast into `Positive` at the divide: a loop-carried divisor is no constant, so an unguarded `100 / i` is
E3057, and a range that excludes 0 is what buys back a divide with no check against 0.
```maxon
typealias Positive = int(1 to i64.max)

typealias Last = int(1 to 100)

typealias Lasts = Array with Last

function main() returns ExitCode
	let given = [6] as Lasts
	let last = try given.get(0) otherwise panic("no last divisor")
	var sum = 0 as FullRangeInt
	var i = 1 as FullRangeInt
	while i <= (last as FullRangeInt) 'loop'
		sum = try sum + (100 / (i as Positive)) as FullRangeInt otherwise panic("out of range")
		i = try i + 1 otherwise panic("out of range")
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
244
```

### The fallible-division rule, at the instruction level

`specs/safety.md` owns the RULE — what throws, what is refused, what is caught. These own what a divide is made of: an exit
code cannot tell a bare divide from a guarded one, which the IR (`--emit-ir`) shows, by a `guard` of the divisor and by
what each `div` or `mod` says is proven of it: `proven`, that both operands lie in 32 bits, and `fits`, that a signed
divide cannot meet the pair that overflows the width it divides in.

<!-- test: ranged-divisor-is-a-bare-idiv -->
A divisor whose declared range EXCLUDES 0 is the escape hatch, and this is what it buys: the divide has no check against
0, no branch and no error flag. The operands are elements of an array, so that nothing folds them: the range is doing all
the work. Both lie in 32 bits and are never negative. `100 / 7 = 14`, `100 mod 7 = 2`, `14 + 2 = 16`.
```maxon
typealias NonZero = int(1 to 1000)

typealias NonZeros = Array with NonZero

function divide(n NonZero, d NonZero) returns Integer
	return (n / d + n mod d) as Integer
end 'divide'

function main() returns ExitCode
	let given = [100, 7] as NonZeros
	let n = try given.get(0) otherwise panic("no dividend")
	let d = try given.get(1) otherwise panic("no divisor")
	return try divide(n, d: d) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
16
```

<!-- test: checked-divide-keeps-the-idiv -->
And this is what a CHECKED divide buys: the divide is still there, behind a guard of the divisor against 0, rather than a
call or a skipped divide. That is why the fixed-register cases in this file could have been written either way. `d` is an
element of an array, so that nothing folds it; `100 / 7 = 14`.
```maxon
typealias Integers = Array with Integer

function main() returns ExitCode
	let given = [7] as Integers
	let d = try given.get(0) otherwise panic("no divisor")
	let q = try (100 / d) otherwise 99
	return try q as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
14
```

<!-- test: checked-divide-in-a-loop -->
The checked division occurs inside the expression that updates the loop's running sum.
The sum must survive both branches of the check. Adding `100 / i` for `i` from 1 through 6
with integer division yields 244.
```maxon
typealias Integers = Array with Integer

function main() returns ExitCode
	var sum = 0 as Integer
	for d in [1, 2, 3, 4, 5, 6] as Integers 'loop'
		sum = try sum + (try (100 / d) otherwise 0) otherwise panic("out of range")
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
244
```

<!-- test: checked-divide-with-a-managed-value-live-across-the-fork -->
An OWNED String is live when the divide forks, so it flows to BOTH edges — and each edge must release
it exactly once. Getting that wrong is a
leak (exit 101) or a double free (a poison fault), never a wrong answer, which is why an exit code
alone would not catch it. The divisor is non-zero, so the OK edge is the one taken.
```maxon
typealias Integers = Array with Integer

function main() returns ExitCode
	let given = [4] as Integers
	let d = try given.get(0) otherwise panic("no divisor")
	let held = "held d={d}\n"
	let q = try (100 / d) otherwise 0
	print(held)
	print("q={q}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
held d=4
q=25
```
```exitcode
0
```

<!-- test: checked-divide-error-edge-reassigns-a-managed-var -->
The ERROR edge is the one taken here, and its handler REASSIGNS an owned String — dropping the one
the var held and taking a new one — inside the handler's own scope frame. The `(e)` binding
discriminates `divisionByZero`, so the caught error is a typed one and not an untyped flag.
```maxon
typealias Integers = Array with Integer

function main() returns ExitCode
	let given = [0] as Integers
	let z = try given.get(0) otherwise panic("no divisor")
	var label = "not caught\n"
	try (100 / z) otherwise (e) 'handle'
		match e 'kind'
			divisionByZero then label = "caught divisionByZero\n"
			overflow or
			negativeShift then panic("out of range")
		end 'kind'
	end 'handle'
	print(label)
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
caught divisionByZero
```
```exitcode
0
```

<!-- test: ranged-divisor-excluding-minus-one-is-still-a-bare-idiv -->
⭐ **A `mod` IS NOT TESTED FOR `-1` WHEN THE RANGE RULES `-1` OUT**, and only the code can say so: an exit code cannot tell
a test that is absent from one that never fires. `ranged-divisor-is-a-bare-idiv` above covers a POSITIVE range; this one
is wholly NEGATIVE (`int(i64.min to -2)`), which is the case that would be tested if the proof had been written as "the
range is positive" instead of "the range excludes `-1`". `-13 mod -5` is `-3` (the remainder takes the DIVIDEND's sign),
and `-3 + 45 = 42`.
```maxon
typealias BelowMinusOne = int(i64.min to -2)

typealias BelowMinusOnes = Array with BelowMinusOne

function remainder(n BelowMinusOne, d BelowMinusOne) returns Integer
	return (n mod d) as Integer
end 'remainder'

function main() returns ExitCode
	let given = [-13, -5] as BelowMinusOnes
	let n = try given.get(0) otherwise panic("no dividend")
	let d = try given.get(1) otherwise panic("no divisor")
	return try (remainder(n, d: d) + 45) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: divisor-is-read-after-a-checked-divide -->
⭐ **THE DIVISOR SURVIVES THE DIVIDE.** The register allocator may reuse the divisor's register wherever the divisor dies at
the divide, so the only way to know that it does so there alone is to keep the divisor LIVE past the divide and read it
back. Both paths are exercised: `d = 7` takes the ok edge and must still read 7, and `z = 0` takes the ERROR edge and must
still read 0. `14 + 7 + 0 + 0 = 21`.
```maxon
typealias Integers = Array with Integer

function main() returns ExitCode
	let given = [7, 0] as Integers
	let d = try given.get(0) otherwise panic("no divisor")
	let z = try given.get(1) otherwise panic("no zero")
	let q = try (100 / d) otherwise 99
	let r = try (100 / z) otherwise 0
	return try (q + d + r + z) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
21
```

<!-- test: divide-a-value-whose-declared-type-is-narrower-than-a-machine-word -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
⚠ **A WINDOWS-LANE READING.** `return 4000000000` is E3005 on every other target —
`ExitCode` is `int(0 to 255)` there — so those lanes cannot express this program, which is what the
`unsupported-targets:` restriction says. The six cases that pin a value above the POSIX range, and why no other
type can carry them, are listed in `exit-code-range.md`'s *"What the narrowing costs the other lanes"*.

⭐⭐ **A NARROW OPERAND IS DIVIDED AS THE UNSIGNED VALUE IT IS.** An `ExitCode` is an unsigned 32-bit value here, and
`4000000000` has its top bit set: `4000000000 / 7` answers `571428571`, and a divide that read the dividend as a signed
value of 32 bits would answer something else.

⚠ **THE REMAINDER IS ASSERTED TOO**, as each of the two is read from a register of its own.
```maxon
typealias ExitCodes = Array with ExitCode

function main() returns ExitCode
	let given = [4000000000, 7] as ExitCodes
	let e = try given.get(0) otherwise panic("no dividend")
	let d = try given.get(1) otherwise panic("no divisor")
	print("q={try (e / d) otherwise 0}\n")
	print("r={try (e mod d) otherwise 0}\n")
	return 0
end 'main'
```
```stdout
q=571428571
r=3
```
```exitcode
0
```

### An UNSIGNED divide keeps every one of the fallible rule's routes (X10)

`specs/ranged-typealias.md` owns the SIGNEDNESS rule — what makes a `/` unsigned, and that a
ranged typealias on one operand may not decide the arithmetic done to the other. These own the
INTERSECTION of that rule with the fallible-division one, which is where the two could have come
apart: the signedness is decided in the parser and has to survive a desugar that reconstructs the
whole divide from a CALLEE NAME.

<!-- test: an-unsigned-divide-survives-the-throwing-desugar -->
An unsigned divisor whose range ADMITS zero — `bits(64)` is every 64-bit pattern, so it cannot
exclude one — takes the THROWING expansion rather than the bare divide. The expansion rebuilds
the divide from the callee it was handed, so a signedness that did not ride that name would silently
come back signed here and nowhere else: `u64.max / 3` would answer `0` inside a `try` while answering
`6148914691236517205` outside one, from one source operator. Both operators, because the remainder
takes a different callee and a different guard.
```maxon
typealias Word = bits(64)

typealias Any64 = int(i64.min to i64.max)

typealias Any64s = Array with Any64

function main() returns ExitCode
	let given = [-1, 3, 0] as Any64s
	let w = (try given.get(0) otherwise panic("no dividend")) as Word
	let d = (try given.get(1) otherwise panic("no divisor")) as Word
	let zero = (try given.get(2) otherwise panic("no zero")) as Word
	print("q={try (w / d) otherwise 0}\n")
	print("r={try (w mod d) otherwise 0}\n")
	print("z={try (w / zero) otherwise 111}\n")
	return 0
end 'main'
```
```stdout
q=6148914691236517205
r=0
z=111
```
```exitcode
0
```

<!-- test: an-unsigned-remainder-at-u64-max-is-not-the-overflow-case -->
⭐⭐ **AN UNSIGNED `mod` HAS NO `-1` CASE.** A signed value `mod -1` is `0`. Read UNSIGNED the same bit pattern is `u64.max`,
and `5 mod u64.max` is **5**: the divisor is simply larger than the dividend. So testing an unsigned remainder's divisor
for `-1` is not merely unnecessary, it is a WRONG ANSWER, and it is excluded by its signedness rather than by a second
reading of the operand ranges.

The divisor is `u64.max` as an element of an array, so that nothing folds it, and its range excludes 0: there is no
`try`, no error flag and no check against 0.
```maxon
typealias NonZeroWord = int(1 to u64.max)

typealias NonZeroWords = Array with NonZeroWord

function main() returns ExitCode
	let given = [u64.max] as NonZeroWords
	let big = try given.get(0) otherwise panic("no divisor")
	print("r={5 mod big}\n")
	print("q={5 / big}\n")
	return 0
end 'main'
```
```stdout
r=5
q=0
```
```exitcode
0
```

<!-- test: bits64-divides-by-a-divisor-above-i64-max -->
A non-zero range reaching `u64.max` divides unsigned, and a divisor above `i64.max` is a large positive number: `u64.max / (2^63 + 1)` is `1`, remainder `2^63 - 2`.
```maxon
typealias NonZeroWord = int(1 to u64.max)

function word(d NonZeroWord) returns NonZeroWord
	return d
end 'word'

function main() returns ExitCode
	let n = word(18446744073709551615)
	let d = word(9223372036854775809)
	print("q={n / d}\n")
	print("r={n mod d}\n")
	return 0
end 'main'
```
```stdout
q=1
r=9223372036854775806
```
```exitcode
0
```

<!-- test: bits64-divides-by-a-divisor-whose-upper-is-below-u64-max -->
A range whose upper bound is above `i64.max` is unsigned even when that bound is not `u64.max`, so its divide is unsigned: `(2^63 + 1) / 2` is `2^62`, remainder `1`.
```maxon
typealias Divisor = int(1 to 9223372036854775809)

function divisor(d Divisor) returns Divisor
	return d
end 'divisor'

function main() returns ExitCode
	let n = divisor(9223372036854775809)
	let d = divisor(2)
	print("q={n / d}\n")
	print("r={n mod d}\n")
	return 0
end 'main'
```
```stdout
q=4611686018427387904
r=1
```
```exitcode
0
```

<!-- test: unsigned-divisors-at-or-above-two-to-the-63 -->
Unsigned constant divisors from 2^63 up agree with the hardware divide.
```maxon
typealias Unsigned = bits(64)

typealias UnsignedArray = Array with Unsigned

typealias UBigDivisor = int(2 to u64.max)

function refUDiv(n Unsigned, d UBigDivisor) returns Unsigned
	var held = UnsignedArray.create(0)
	held.push(d as Unsigned)
	return try n / held.get(0) otherwise panic("a divisor that is never zero")
end 'refUDiv'

function refUMod(n Unsigned, d UBigDivisor) returns Unsigned
	var held = UnsignedArray.create(0)
	held.push(d as Unsigned)
	return try n mod held.get(0) otherwise panic("a divisor that is never zero")
end 'refUMod'

function dividendsAround(d UBigDivisor) returns UnsignedArray
	var ns = UnsignedArray.create(0)
	let top = (9223372036854775807 as Unsigned) + 1
	let dw = d as Unsigned
	ns.push(0)
	ns.push(1)
	ns.push(top - 1)
	ns.push(top)
	ns.push(top + 1)
	ns.push(dw - 1)
	ns.push(dw)
	ns.push(dw + 1)
	ns.push(u64.max as Unsigned)
	ns.push((u64.max as Unsigned) - 1)
	ns.push(dw + dw)
	return ns
end 'dividendsAround'

function main() returns ExitCode
	for u in dividendsAround(9223372036854775808) 'd9223372036854775808'
		if u / 9223372036854775808 != refUDiv(u, d: 9223372036854775808) 'q9223372036854775808'
			return 1
		end 'q9223372036854775808'
		if u mod 9223372036854775808 != refUMod(u, d: 9223372036854775808) 'r9223372036854775808'
			return 2
		end 'r9223372036854775808'
	end 'd9223372036854775808'
	for u in dividendsAround(9223372036854775809) 'd9223372036854775809'
		if u / 9223372036854775809 != refUDiv(u, d: 9223372036854775809) 'q9223372036854775809'
			return 3
		end 'q9223372036854775809'
		if u mod 9223372036854775809 != refUMod(u, d: 9223372036854775809) 'r9223372036854775809'
			return 4
		end 'r9223372036854775809'
	end 'd9223372036854775809'
	for u in dividendsAround(13835058055282163711) 'd13835058055282163711'
		if u / 13835058055282163711 != refUDiv(u, d: 13835058055282163711) 'q13835058055282163711'
			return 5
		end 'q13835058055282163711'
		if u mod 13835058055282163711 != refUMod(u, d: 13835058055282163711) 'r13835058055282163711'
			return 6
		end 'r13835058055282163711'
	end 'd13835058055282163711'
	for u in dividendsAround(18446744073709551600) 'd18446744073709551600'
		if u / 18446744073709551600 != refUDiv(u, d: 18446744073709551600) 'q18446744073709551600'
			return 7
		end 'q18446744073709551600'
		if u mod 18446744073709551600 != refUMod(u, d: 18446744073709551600) 'r18446744073709551600'
			return 8
		end 'r18446744073709551600'
	end 'd18446744073709551600'
	for u in dividendsAround(18446744073709551614) 'd18446744073709551614'
		if u / 18446744073709551614 != refUDiv(u, d: 18446744073709551614) 'q18446744073709551614'
			return 9
		end 'q18446744073709551614'
		if u mod 18446744073709551614 != refUMod(u, d: 18446744073709551614) 'r18446744073709551614'
			return 10
		end 'r18446744073709551614'
	end 'd18446744073709551614'
	for u in dividendsAround(18446744073709551615) 'd18446744073709551615'
		if u / 18446744073709551615 != refUDiv(u, d: 18446744073709551615) 'q18446744073709551615'
			return 11
		end 'q18446744073709551615'
		if u mod 18446744073709551615 != refUMod(u, d: 18446744073709551615) 'r18446744073709551615'
			return 12
		end 'r18446744073709551615'
	end 'd18446744073709551615'
	for u in dividendsAround(13835058055282163712) 'd13835058055282163712'
		if u / 13835058055282163712 != refUDiv(u, d: 13835058055282163712) 'q13835058055282163712'
			return 13
		end 'q13835058055282163712'
		if u mod 13835058055282163712 != refUMod(u, d: 13835058055282163712) 'r13835058055282163712'
			return 14
		end 'r13835058055282163712'
	end 'd13835058055282163712'
	for u in dividendsAround(10000000000000000000) 'd10000000000000000000'
		if u / 10000000000000000000 != refUDiv(u, d: 10000000000000000000) 'q10000000000000000000'
			return 15
		end 'q10000000000000000000'
		if u mod 10000000000000000000 != refUMod(u, d: 10000000000000000000) 'r10000000000000000000'
			return 16
		end 'r10000000000000000000'
	end 'd10000000000000000000'
	for u in dividendsAround(12345678901234567891) 'd12345678901234567891'
		if u / 12345678901234567891 != refUDiv(u, d: 12345678901234567891) 'q12345678901234567891'
			return 17
		end 'q12345678901234567891'
		if u mod 12345678901234567891 != refUMod(u, d: 12345678901234567891) 'r12345678901234567891'
			return 18
		end 'r12345678901234567891'
	end 'd12345678901234567891'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: signed-divisors-near-two-to-the-62-point-5-and-i64-min -->
Signed constant divisors near the edges of the word divide as a reference divide by a divisor proven non-zero does. A dividend that would not fit the word is left out of the list, as a sum or difference that overflows fails.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

typealias PosDivisor = int(2 to i64.max)

typealias NegDivisor = int(i64.min to -2)

function refDiv(n Word, d PosDivisor) returns Word
	var held = WordArray.create(0)
	held.push(d as Word)
	return try n / held.get(0) otherwise panic("a divisor that is never zero")
end 'refDiv'

function refMod(n Word, d PosDivisor) returns Word
	var held = WordArray.create(0)
	held.push(d as Word)
	return try n mod held.get(0) otherwise panic("a divisor that is never zero")
end 'refMod'

function refDivNeg(n Word, d NegDivisor) returns Word
	var held = WordArray.create(0)
	held.push(d as Word)
	return try n / held.get(0) otherwise panic("a divisor that is never zero")
end 'refDivNeg'

function refModNeg(n Word, d NegDivisor) returns Word
	var held = WordArray.create(0)
	held.push(d as Word)
	return try n mod held.get(0) otherwise panic("a divisor that is never zero")
end 'refModNeg'

function pushSum(mutates ns WordArray, a Word, b Word)
	let sum = try a + b otherwise return
	ns.push(sum)
end 'pushSum'

function pushDifference(mutates ns WordArray, a Word, b Word)
	let difference = try a - b otherwise return
	ns.push(difference)
end 'pushDifference'

function dividends(d Word) returns WordArray
	var ns = WordArray.create(0)
	let m = i64.min as Word
	let x = i64.max as Word
	ns.push(0)
	ns.push(1)
	ns.push(-1)
	ns.push(m)
	pushSum(ns, a: m, b: 1)
	ns.push(x)
	pushDifference(ns, a: x, b: 1)
	ns.push(d)
	pushDifference(ns, a: d, b: 1)
	pushSum(ns, a: d, b: 1)
	pushDifference(ns, a: 0, b: d)
	pushDifference(ns, a: 1, b: d)
	pushDifference(ns, a: -1, b: d)
	pushDifference(ns, a: x, b: d)
	pushSum(ns, a: m, b: d)
	pushSum(ns, a: d, b: d)
	ns.push(m / 2)
	ns.push(x / 2)
	return ns
end 'dividends'

function main() returns ExitCode
	for n in dividends(6521908912666391107) 'p6521908912666391107'
		if n / 6521908912666391107 != refDiv(n, d: 6521908912666391107) 'q6521908912666391107'
			return 1
		end 'q6521908912666391107'
		if n mod 6521908912666391107 != refMod(n, d: 6521908912666391107) 'r6521908912666391107'
			return 2
		end 'r6521908912666391107'
	end 'p6521908912666391107'
	for n in dividends(6521908912666391106) 'p6521908912666391106'
		if n / 6521908912666391106 != refDiv(n, d: 6521908912666391106) 'q6521908912666391106'
			return 3
		end 'q6521908912666391106'
		if n mod 6521908912666391106 != refMod(n, d: 6521908912666391106) 'r6521908912666391106'
			return 4
		end 'r6521908912666391106'
	end 'p6521908912666391106'
	for n in dividends(6521908912666391109) 'p6521908912666391109'
		if n / 6521908912666391109 != refDiv(n, d: 6521908912666391109) 'q6521908912666391109'
			return 5
		end 'q6521908912666391109'
		if n mod 6521908912666391109 != refMod(n, d: 6521908912666391109) 'r6521908912666391109'
			return 6
		end 'r6521908912666391109'
	end 'p6521908912666391109'
	for n in dividends(4611686018427387905) 'p4611686018427387905'
		if n / 4611686018427387905 != refDiv(n, d: 4611686018427387905) 'q4611686018427387905'
			return 7
		end 'q4611686018427387905'
		if n mod 4611686018427387905 != refMod(n, d: 4611686018427387905) 'r4611686018427387905'
			return 8
		end 'r4611686018427387905'
	end 'p4611686018427387905'
	for n in dividends(4611686018427387907) 'p4611686018427387907'
		if n / 4611686018427387907 != refDiv(n, d: 4611686018427387907) 'q4611686018427387907'
			return 9
		end 'q4611686018427387907'
		if n mod 4611686018427387907 != refMod(n, d: 4611686018427387907) 'r4611686018427387907'
			return 10
		end 'r4611686018427387907'
	end 'p4611686018427387907'
	for n in dividends(9223372036854775807) 'p9223372036854775807'
		if n / 9223372036854775807 != refDiv(n, d: 9223372036854775807) 'q9223372036854775807'
			return 11
		end 'q9223372036854775807'
		if n mod 9223372036854775807 != refMod(n, d: 9223372036854775807) 'r9223372036854775807'
			return 12
		end 'r9223372036854775807'
	end 'p9223372036854775807'
	for n in dividends(9223372036854775806) 'p9223372036854775806'
		if n / 9223372036854775806 != refDiv(n, d: 9223372036854775806) 'q9223372036854775806'
			return 13
		end 'q9223372036854775806'
		if n mod 9223372036854775806 != refMod(n, d: 9223372036854775806) 'r9223372036854775806'
			return 14
		end 'r9223372036854775806'
	end 'p9223372036854775806'
	for n in dividends(9223372036854775805) 'p9223372036854775805'
		if n / 9223372036854775805 != refDiv(n, d: 9223372036854775805) 'q9223372036854775805'
			return 15
		end 'q9223372036854775805'
		if n mod 9223372036854775805 != refMod(n, d: 9223372036854775805) 'r9223372036854775805'
			return 16
		end 'r9223372036854775805'
	end 'p9223372036854775805'
	for n in dividends(7766279631452241920) 'p7766279631452241920'
		if n / 7766279631452241920 != refDiv(n, d: 7766279631452241920) 'q7766279631452241920'
			return 17
		end 'q7766279631452241920'
		if n mod 7766279631452241920 != refMod(n, d: 7766279631452241920) 'r7766279631452241920'
			return 18
		end 'r7766279631452241920'
	end 'p7766279631452241920'
	for n in dividends(3037000500) 'p3037000500'
		if n / 3037000500 != refDiv(n, d: 3037000500) 'q3037000500'
			return 19
		end 'q3037000500'
		if n mod 3037000500 != refMod(n, d: 3037000500) 'r3037000500'
			return 20
		end 'r3037000500'
	end 'p3037000500'
	for n in dividends(4294967297) 'p4294967297'
		if n / 4294967297 != refDiv(n, d: 4294967297) 'q4294967297'
			return 21
		end 'q4294967297'
		if n mod 4294967297 != refMod(n, d: 4294967297) 'r4294967297'
			return 22
		end 'r4294967297'
	end 'p4294967297'
	for n in dividends(6148914691236517205) 'p6148914691236517205'
		if n / 6148914691236517205 != refDiv(n, d: 6148914691236517205) 'q6148914691236517205'
			return 23
		end 'q6148914691236517205'
		if n mod 6148914691236517205 != refMod(n, d: 6148914691236517205) 'r6148914691236517205'
			return 24
		end 'r6148914691236517205'
	end 'p6148914691236517205'
	for n in dividends(-6521908912666391107) 'n6521908912666391107'
		if n / (-6521908912666391107) != refDivNeg(n, d: -6521908912666391107) 'qn6521908912666391107'
			return 25
		end 'qn6521908912666391107'
		if n mod (-6521908912666391107) != refModNeg(n, d: -6521908912666391107) 'rn6521908912666391107'
			return 26
		end 'rn6521908912666391107'
	end 'n6521908912666391107'
	for n in dividends(-6521908912666391106) 'n6521908912666391106'
		if n / (-6521908912666391106) != refDivNeg(n, d: -6521908912666391106) 'qn6521908912666391106'
			return 27
		end 'qn6521908912666391106'
		if n mod (-6521908912666391106) != refModNeg(n, d: -6521908912666391106) 'rn6521908912666391106'
			return 28
		end 'rn6521908912666391106'
	end 'n6521908912666391106'
	for n in dividends(-6521908912666391109) 'n6521908912666391109'
		if n / (-6521908912666391109) != refDivNeg(n, d: -6521908912666391109) 'qn6521908912666391109'
			return 29
		end 'qn6521908912666391109'
		if n mod (-6521908912666391109) != refModNeg(n, d: -6521908912666391109) 'rn6521908912666391109'
			return 30
		end 'rn6521908912666391109'
	end 'n6521908912666391109'
	for n in dividends(-4611686018427387905) 'n4611686018427387905'
		if n / (-4611686018427387905) != refDivNeg(n, d: -4611686018427387905) 'qn4611686018427387905'
			return 31
		end 'qn4611686018427387905'
		if n mod (-4611686018427387905) != refModNeg(n, d: -4611686018427387905) 'rn4611686018427387905'
			return 32
		end 'rn4611686018427387905'
	end 'n4611686018427387905'
	for n in dividends(-4611686018427387907) 'n4611686018427387907'
		if n / (-4611686018427387907) != refDivNeg(n, d: -4611686018427387907) 'qn4611686018427387907'
			return 33
		end 'qn4611686018427387907'
		if n mod (-4611686018427387907) != refModNeg(n, d: -4611686018427387907) 'rn4611686018427387907'
			return 34
		end 'rn4611686018427387907'
	end 'n4611686018427387907'
	for n in dividends(-9223372036854775807) 'n9223372036854775807'
		if n / (-9223372036854775807) != refDivNeg(n, d: -9223372036854775807) 'qn9223372036854775807'
			return 35
		end 'qn9223372036854775807'
		if n mod (-9223372036854775807) != refModNeg(n, d: -9223372036854775807) 'rn9223372036854775807'
			return 36
		end 'rn9223372036854775807'
	end 'n9223372036854775807'
	for n in dividends(-9223372036854775806) 'n9223372036854775806'
		if n / (-9223372036854775806) != refDivNeg(n, d: -9223372036854775806) 'qn9223372036854775806'
			return 37
		end 'qn9223372036854775806'
		if n mod (-9223372036854775806) != refModNeg(n, d: -9223372036854775806) 'rn9223372036854775806'
			return 38
		end 'rn9223372036854775806'
	end 'n9223372036854775806'
	for n in dividends(-9223372036854775805) 'n9223372036854775805'
		if n / (-9223372036854775805) != refDivNeg(n, d: -9223372036854775805) 'qn9223372036854775805'
			return 39
		end 'qn9223372036854775805'
		if n mod (-9223372036854775805) != refModNeg(n, d: -9223372036854775805) 'rn9223372036854775805'
			return 40
		end 'rn9223372036854775805'
	end 'n9223372036854775805'
	for n in dividends(-7766279631452241920) 'n7766279631452241920'
		if n / (-7766279631452241920) != refDivNeg(n, d: -7766279631452241920) 'qn7766279631452241920'
			return 41
		end 'qn7766279631452241920'
		if n mod (-7766279631452241920) != refModNeg(n, d: -7766279631452241920) 'rn7766279631452241920'
			return 42
		end 'rn7766279631452241920'
	end 'n7766279631452241920'
	for n in dividends(-3037000500) 'n3037000500'
		if n / (-3037000500) != refDivNeg(n, d: -3037000500) 'qn3037000500'
			return 43
		end 'qn3037000500'
		if n mod (-3037000500) != refModNeg(n, d: -3037000500) 'rn3037000500'
			return 44
		end 'rn3037000500'
	end 'n3037000500'
	for n in dividends(-4294967297) 'n4294967297'
		if n / (-4294967297) != refDivNeg(n, d: -4294967297) 'qn4294967297'
			return 45
		end 'qn4294967297'
		if n mod (-4294967297) != refModNeg(n, d: -4294967297) 'rn4294967297'
			return 46
		end 'rn4294967297'
	end 'n4294967297'
	for n in dividends(-6148914691236517205) 'n6148914691236517205'
		if n / (-6148914691236517205) != refDivNeg(n, d: -6148914691236517205) 'qn6148914691236517205'
			return 47
		end 'qn6148914691236517205'
		if n mod (-6148914691236517205) != refModNeg(n, d: -6148914691236517205) 'rn6148914691236517205'
			return 48
		end 'rn6148914691236517205'
	end 'n6148914691236517205'
	for n in dividends(-9223372036854775808) 'n9223372036854775808'
		if n / (-9223372036854775808) != refDivNeg(n, d: -9223372036854775808) 'qn9223372036854775808'
			return 49
		end 'qn9223372036854775808'
		if n mod (-9223372036854775808) != refModNeg(n, d: -9223372036854775808) 'rn9223372036854775808'
			return 50
		end 'rn9223372036854775808'
	end 'n9223372036854775808'
	return 0
end 'main'
```
```exitcode
0
```

### A division whose operands lie in 32 bits

Where both operands of a `/` or a `mod` are proved to lie in 32 bits, unsigned or signed, a target may divide at that
width. What the program computes does not change: each line below is exact integer division truncated toward zero, the
remainder taking the dividend's sign. The operands come from lists through parameters, so no pass folds them. `none` is
a division that failed, for a divisor of 0 or for `i64.min` over `-1`.

<!-- test: divisions-of-unsigned-operands-at-the-edges-of-32-bits -->
Operands from 0 to 4294967295, whose quotients and remainders may have bit 31 set, and one past that range, whose
operands no 32-bit division holds.
```maxon
typealias Low = int(0 to 4294967295)

typealias LowList = Array with Low

typealias LowDivisor = int(1 to 4294967295)

typealias LowDivisorList = Array with LowDivisor

typealias PastLow = int(0 to 4294967296)

typealias PastLowList = Array with PastLow

typealias PastLowDivisor = int(1 to 4294967296)

typealias PastLowDivisorList = Array with PastLowDivisor

function lowQuotient(a Low, b Low) returns String
	let value = try a / b otherwise return "none"
	return "{value}"
end 'lowQuotient'

function lowRemainder(a Low, b Low) returns String
	let value = try a mod b otherwise return "none"
	return "{value}"
end 'lowRemainder'

function from1Quotient(a Low, b LowDivisor) returns String
	return "{a / (b as Low)}"
end 'from1Quotient'

function from1Remainder(a Low, b LowDivisor) returns String
	return "{a mod (b as Low)}"
end 'from1Remainder'

function pastQuotient(a PastLow, b PastLow) returns String
	let value = try a / b otherwise return "none"
	return "{value}"
end 'pastQuotient'

function pastRemainder(a PastLow, b PastLow) returns String
	let value = try a mod b otherwise return "none"
	return "{value}"
end 'pastRemainder'

function pastFrom1Quotient(a PastLow, b PastLowDivisor) returns String
	return "{a / (b as PastLow)}"
end 'pastFrom1Quotient'

function pastFrom1Remainder(a PastLow, b PastLowDivisor) returns String
	return "{a mod (b as PastLow)}"
end 'pastFrom1Remainder'

function main() returns ExitCode
	for a in [0, 1, 2147483647, 2147483648, 4294967294, 4294967295] as LowList 'dividends'
		for b in [0, 1, 7, 2147483648, 4294967294, 4294967295] as LowList 'divisors'
			print("low {a} {b}: {lowQuotient(a, b: b)} {lowRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	for a in [0, 1, 2147483647, 2147483648, 4294967294, 4294967295] as LowList 'dividends'
		for b in [1, 2, 4294967295] as LowDivisorList 'divisors'
			print("from1 {a} {b}: {from1Quotient(a, b: b)} {from1Remainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	for a in [0, 4294967295, 4294967296] as PastLowList 'dividends'
		for b in [0, 1, 7, 4294967295, 4294967296] as PastLowList 'divisors'
			print("past {a} {b}: {pastQuotient(a, b: b)} {pastRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	for a in [1, 4294967296] as PastLowList 'dividends'
		for b in [3, 4294967296] as PastLowDivisorList 'divisors'
			print("pastFrom1 {a} {b}: {pastFrom1Quotient(a, b: b)} {pastFrom1Remainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	return 0
end 'main'
```
```stdout
low 0 0: none none
low 0 1: 0 0
low 0 7: 0 0
low 0 2147483648: 0 0
low 0 4294967294: 0 0
low 0 4294967295: 0 0
low 1 0: none none
low 1 1: 1 0
low 1 7: 0 1
low 1 2147483648: 0 1
low 1 4294967294: 0 1
low 1 4294967295: 0 1
low 2147483647 0: none none
low 2147483647 1: 2147483647 0
low 2147483647 7: 306783378 1
low 2147483647 2147483648: 0 2147483647
low 2147483647 4294967294: 0 2147483647
low 2147483647 4294967295: 0 2147483647
low 2147483648 0: none none
low 2147483648 1: 2147483648 0
low 2147483648 7: 306783378 2
low 2147483648 2147483648: 1 0
low 2147483648 4294967294: 0 2147483648
low 2147483648 4294967295: 0 2147483648
low 4294967294 0: none none
low 4294967294 1: 4294967294 0
low 4294967294 7: 613566756 2
low 4294967294 2147483648: 1 2147483646
low 4294967294 4294967294: 1 0
low 4294967294 4294967295: 0 4294967294
low 4294967295 0: none none
low 4294967295 1: 4294967295 0
low 4294967295 7: 613566756 3
low 4294967295 2147483648: 1 2147483647
low 4294967295 4294967294: 1 1
low 4294967295 4294967295: 1 0
from1 0 1: 0 0
from1 0 2: 0 0
from1 0 4294967295: 0 0
from1 1 1: 1 0
from1 1 2: 0 1
from1 1 4294967295: 0 1
from1 2147483647 1: 2147483647 0
from1 2147483647 2: 1073741823 1
from1 2147483647 4294967295: 0 2147483647
from1 2147483648 1: 2147483648 0
from1 2147483648 2: 1073741824 0
from1 2147483648 4294967295: 0 2147483648
from1 4294967294 1: 4294967294 0
from1 4294967294 2: 2147483647 0
from1 4294967294 4294967295: 0 4294967294
from1 4294967295 1: 4294967295 0
from1 4294967295 2: 2147483647 1
from1 4294967295 4294967295: 1 0
past 0 0: none none
past 0 1: 0 0
past 0 7: 0 0
past 0 4294967295: 0 0
past 0 4294967296: 0 0
past 4294967295 0: none none
past 4294967295 1: 4294967295 0
past 4294967295 7: 613566756 3
past 4294967295 4294967295: 1 0
past 4294967295 4294967296: 0 4294967295
past 4294967296 0: none none
past 4294967296 1: 4294967296 0
past 4294967296 7: 613566756 4
past 4294967296 4294967295: 1 1
past 4294967296 4294967296: 1 0
pastFrom1 1 3: 0 1
pastFrom1 1 4294967296: 0 1
pastFrom1 4294967296 3: 1431655765 1
pastFrom1 4294967296 4294967296: 1 0
```
```exitcode
0
```

<!-- test: divisions-of-signed-operands-at-the-edges-of-32-bits -->
Operands from -2147483648 to 2147483647, where -2147483648 over -1 is 2147483648 with a remainder of 0, and one past
that range on each side.
```maxon
typealias Mid = int(-2147483648 to 2147483647)

typealias MidList = Array with Mid

typealias BelowMid = int(-2147483649 to 2147483647)

typealias BelowMidList = Array with BelowMid

typealias AboveMid = int(-2147483648 to 2147483648)

typealias AboveMidList = Array with AboveMid

function midQuotient(a Mid, b Mid) returns String
	let value = try a / b otherwise return "none"
	return "{value}"
end 'midQuotient'

function midRemainder(a Mid, b Mid) returns String
	let value = try a mod b otherwise return "none"
	return "{value}"
end 'midRemainder'

function belowMidQuotient(a BelowMid, b BelowMid) returns String
	let value = try a / b otherwise return "none"
	return "{value}"
end 'belowMidQuotient'

function belowMidRemainder(a BelowMid, b BelowMid) returns String
	let value = try a mod b otherwise return "none"
	return "{value}"
end 'belowMidRemainder'

function aboveMidQuotient(a AboveMid, b AboveMid) returns String
	let value = try a / b otherwise return "none"
	return "{value}"
end 'aboveMidQuotient'

function aboveMidRemainder(a AboveMid, b AboveMid) returns String
	let value = try a mod b otherwise return "none"
	return "{value}"
end 'aboveMidRemainder'

function main() returns ExitCode
	for a in [-2147483648, -2147483647, -7, -1, 0, 1, 7, 2147483647] as MidList 'dividends'
		for b in [-2147483648, -2, -1, 0, 1, 2, 2147483647] as MidList 'divisors'
			print("mid {a} {b}: {midQuotient(a, b: b)} {midRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	for a in [-2147483649, -2147483648, -7, 7, 2147483647] as BelowMidList 'dividends'
		for b in [-2147483649, -2, -1, 0, 2] as BelowMidList 'divisors'
			print("belowMid {a} {b}: {belowMidQuotient(a, b: b)} {belowMidRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	for a in [-2147483648, -7, 2147483648] as AboveMidList 'dividends'
		for b in [-1, 0, 2, 2147483648] as AboveMidList 'divisors'
			print("aboveMid {a} {b}: {aboveMidQuotient(a, b: b)} {aboveMidRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	return 0
end 'main'
```
```stdout
mid -2147483648 -2147483648: 1 0
mid -2147483648 -2: 1073741824 0
mid -2147483648 -1: 2147483648 0
mid -2147483648 0: none none
mid -2147483648 1: -2147483648 0
mid -2147483648 2: -1073741824 0
mid -2147483648 2147483647: -1 -1
mid -2147483647 -2147483648: 0 -2147483647
mid -2147483647 -2: 1073741823 -1
mid -2147483647 -1: 2147483647 0
mid -2147483647 0: none none
mid -2147483647 1: -2147483647 0
mid -2147483647 2: -1073741823 -1
mid -2147483647 2147483647: -1 0
mid -7 -2147483648: 0 -7
mid -7 -2: 3 -1
mid -7 -1: 7 0
mid -7 0: none none
mid -7 1: -7 0
mid -7 2: -3 -1
mid -7 2147483647: 0 -7
mid -1 -2147483648: 0 -1
mid -1 -2: 0 -1
mid -1 -1: 1 0
mid -1 0: none none
mid -1 1: -1 0
mid -1 2: 0 -1
mid -1 2147483647: 0 -1
mid 0 -2147483648: 0 0
mid 0 -2: 0 0
mid 0 -1: 0 0
mid 0 0: none none
mid 0 1: 0 0
mid 0 2: 0 0
mid 0 2147483647: 0 0
mid 1 -2147483648: 0 1
mid 1 -2: 0 1
mid 1 -1: -1 0
mid 1 0: none none
mid 1 1: 1 0
mid 1 2: 0 1
mid 1 2147483647: 0 1
mid 7 -2147483648: 0 7
mid 7 -2: -3 1
mid 7 -1: -7 0
mid 7 0: none none
mid 7 1: 7 0
mid 7 2: 3 1
mid 7 2147483647: 0 7
mid 2147483647 -2147483648: 0 2147483647
mid 2147483647 -2: -1073741823 1
mid 2147483647 -1: -2147483647 0
mid 2147483647 0: none none
mid 2147483647 1: 2147483647 0
mid 2147483647 2: 1073741823 1
mid 2147483647 2147483647: 1 0
belowMid -2147483649 -2147483649: 1 0
belowMid -2147483649 -2: 1073741824 -1
belowMid -2147483649 -1: 2147483649 0
belowMid -2147483649 0: none none
belowMid -2147483649 2: -1073741824 -1
belowMid -2147483648 -2147483649: 0 -2147483648
belowMid -2147483648 -2: 1073741824 0
belowMid -2147483648 -1: 2147483648 0
belowMid -2147483648 0: none none
belowMid -2147483648 2: -1073741824 0
belowMid -7 -2147483649: 0 -7
belowMid -7 -2: 3 -1
belowMid -7 -1: 7 0
belowMid -7 0: none none
belowMid -7 2: -3 -1
belowMid 7 -2147483649: 0 7
belowMid 7 -2: -3 1
belowMid 7 -1: -7 0
belowMid 7 0: none none
belowMid 7 2: 3 1
belowMid 2147483647 -2147483649: 0 2147483647
belowMid 2147483647 -2: -1073741823 1
belowMid 2147483647 -1: -2147483647 0
belowMid 2147483647 0: none none
belowMid 2147483647 2: 1073741823 1
aboveMid -2147483648 -1: 2147483648 0
aboveMid -2147483648 0: none none
aboveMid -2147483648 2: -1073741824 0
aboveMid -2147483648 2147483648: -1 0
aboveMid -7 -1: 7 0
aboveMid -7 0: none none
aboveMid -7 2: -3 -1
aboveMid -7 2147483648: 0 -7
aboveMid 2147483648 -1: -2147483648 0
aboveMid 2147483648 0: none none
aboveMid 2147483648 2: 1073741824 0
aboveMid 2147483648 2147483648: 1 0
```
```exitcode
0
```

<!-- test: divisions-of-32-bits-that-cannot-meet-the-pair-that-overflows -->
A divisor that cannot be -1 and a dividend that cannot be -2147483648 each rule out the one pair whose quotient leaves
32 bits, and a divisor that is always negative does not.
```maxon
typealias Mid = int(-2147483648 to 2147483647)

typealias MidList = Array with Mid

typealias BelowMinusOne = int(-2147483648 to -2)

typealias BelowMinusOneList = Array with BelowMinusOne

typealias Negative = int(-2147483648 to -1)

typealias NegativeList = Array with Negative

typealias Positive = int(1 to 2147483647)

typealias PositiveList = Array with Positive

typealias AboveLeast = int(-2147483647 to 2147483647)

typealias AboveLeastList = Array with AboveLeast

function belowMinusOneQuotient(a Mid, b BelowMinusOne) returns String
	return "{a / (b as Mid)}"
end 'belowMinusOneQuotient'

function belowMinusOneRemainder(a Mid, b BelowMinusOne) returns String
	return "{a mod (b as Mid)}"
end 'belowMinusOneRemainder'

function negativeQuotient(a Mid, b Negative) returns String
	return "{a / (b as Mid)}"
end 'negativeQuotient'

function negativeRemainder(a Mid, b Negative) returns String
	return "{a mod (b as Mid)}"
end 'negativeRemainder'

function positiveQuotient(a Mid, b Positive) returns String
	return "{a / (b as Mid)}"
end 'positiveQuotient'

function positiveRemainder(a Mid, b Positive) returns String
	return "{a mod (b as Mid)}"
end 'positiveRemainder'

function aboveLeastQuotient(a AboveLeast, b Mid) returns String
	let value = try (a as Mid) / b otherwise return "none"
	return "{value}"
end 'aboveLeastQuotient'

function aboveLeastRemainder(a AboveLeast, b Mid) returns String
	let value = try (a as Mid) mod b otherwise return "none"
	return "{value}"
end 'aboveLeastRemainder'

function main() returns ExitCode
	for a in [-2147483648, -7, 0, 7, 2147483647] as MidList 'dividends'
		for b in [-2147483648, -3, -2] as BelowMinusOneList 'divisors'
			print("belowMinusOne {a} {b}: {belowMinusOneQuotient(a, b: b)} {belowMinusOneRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	for a in [-2147483648, -2147483647, -7, 0, 7, 2147483647] as MidList 'dividends'
		for b in [-2147483648, -2, -1] as NegativeList 'divisors'
			print("negative {a} {b}: {negativeQuotient(a, b: b)} {negativeRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	for a in [-2147483648, -7, -1, 7, 2147483647] as MidList 'dividends'
		for b in [1, 2, 3, 2147483647] as PositiveList 'divisors'
			print("positive {a} {b}: {positiveQuotient(a, b: b)} {positiveRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	for a in [-2147483647, -7, 7, 2147483647] as AboveLeastList 'dividends'
		for b in [-2147483648, -2, -1, 0, 2] as MidList 'divisors'
			print("aboveLeast {a} {b}: {aboveLeastQuotient(a, b: b)} {aboveLeastRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	return 0
end 'main'
```
```stdout
belowMinusOne -2147483648 -2147483648: 1 0
belowMinusOne -2147483648 -3: 715827882 -2
belowMinusOne -2147483648 -2: 1073741824 0
belowMinusOne -7 -2147483648: 0 -7
belowMinusOne -7 -3: 2 -1
belowMinusOne -7 -2: 3 -1
belowMinusOne 0 -2147483648: 0 0
belowMinusOne 0 -3: 0 0
belowMinusOne 0 -2: 0 0
belowMinusOne 7 -2147483648: 0 7
belowMinusOne 7 -3: -2 1
belowMinusOne 7 -2: -3 1
belowMinusOne 2147483647 -2147483648: 0 2147483647
belowMinusOne 2147483647 -3: -715827882 1
belowMinusOne 2147483647 -2: -1073741823 1
negative -2147483648 -2147483648: 1 0
negative -2147483648 -2: 1073741824 0
negative -2147483648 -1: 2147483648 0
negative -2147483647 -2147483648: 0 -2147483647
negative -2147483647 -2: 1073741823 -1
negative -2147483647 -1: 2147483647 0
negative -7 -2147483648: 0 -7
negative -7 -2: 3 -1
negative -7 -1: 7 0
negative 0 -2147483648: 0 0
negative 0 -2: 0 0
negative 0 -1: 0 0
negative 7 -2147483648: 0 7
negative 7 -2: -3 1
negative 7 -1: -7 0
negative 2147483647 -2147483648: 0 2147483647
negative 2147483647 -2: -1073741823 1
negative 2147483647 -1: -2147483647 0
positive -2147483648 1: -2147483648 0
positive -2147483648 2: -1073741824 0
positive -2147483648 3: -715827882 -2
positive -2147483648 2147483647: -1 -1
positive -7 1: -7 0
positive -7 2: -3 -1
positive -7 3: -2 -1
positive -7 2147483647: 0 -7
positive -1 1: -1 0
positive -1 2: 0 -1
positive -1 3: 0 -1
positive -1 2147483647: 0 -1
positive 7 1: 7 0
positive 7 2: 3 1
positive 7 3: 2 1
positive 7 2147483647: 0 7
positive 2147483647 1: 2147483647 0
positive 2147483647 2: 1073741823 1
positive 2147483647 3: 715827882 1
positive 2147483647 2147483647: 1 0
aboveLeast -2147483647 -2147483648: 0 -2147483647
aboveLeast -2147483647 -2: 1073741823 -1
aboveLeast -2147483647 -1: 2147483647 0
aboveLeast -2147483647 0: none none
aboveLeast -2147483647 2: -1073741823 -1
aboveLeast -7 -2147483648: 0 -7
aboveLeast -7 -2: 3 -1
aboveLeast -7 -1: 7 0
aboveLeast -7 0: none none
aboveLeast -7 2: -3 -1
aboveLeast 7 -2147483648: 0 7
aboveLeast 7 -2: -3 1
aboveLeast 7 -1: -7 0
aboveLeast 7 0: none none
aboveLeast 7 2: 3 1
aboveLeast 2147483647 -2147483648: 0 2147483647
aboveLeast 2147483647 -2: -1073741823 1
aboveLeast 2147483647 -1: -2147483647 0
aboveLeast 2147483647 0: none none
aboveLeast 2147483647 2: 1073741823 1
```
```exitcode
0
```

<!-- test: a-word-division-by-minus-one-fails-and-its-remainder-is-zero -->
Operands of a whole word: `i64.min` over `-1` has no quotient and fails, `i64.min mod -1` is 0, and a dividend whose
type leaves out `i64.min` over a negative divisor cannot fail.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordList = Array with Word

typealias AboveWordLeast = int(-9223372036854775807 to i64.max)

typealias AboveWordLeastList = Array with AboveWordLeast

typealias WordNegative = int(i64.min to -1)

typealias WordNegativeList = Array with WordNegative

function wordQuotient(a Word, b Word) returns String
	let value = try a / b otherwise return "none"
	return "{value}"
end 'wordQuotient'

function wordRemainder(a Word, b Word) returns String
	let value = try a mod b otherwise return "none"
	return "{value}"
end 'wordRemainder'

function aboveLeastQuotient(a AboveWordLeast, b WordNegative) returns String
	return "{(a as Word) / (b as Word)}"
end 'aboveLeastQuotient'

function aboveLeastRemainder(a AboveWordLeast, b WordNegative) returns String
	return "{(a as Word) mod (b as Word)}"
end 'aboveLeastRemainder'

function main() returns ExitCode
	for a in [i64.min, -9223372036854775807, -2147483648, -7, 7, i64.max] as WordList 'dividends'
		for b in [i64.min, -2, -1, 0, 1, 2, i64.max] as WordList 'divisors'
			print("word {a} {b}: {wordQuotient(a, b: b)} {wordRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	for a in [-9223372036854775807, -7, 7, i64.max] as AboveWordLeastList 'dividends'
		for b in [i64.min, -2, -1] as WordNegativeList 'divisors'
			print("aboveLeast {a} {b}: {aboveLeastQuotient(a, b: b)} {aboveLeastRemainder(a, b: b)}\n")
		end 'divisors'
	end 'dividends'
	return 0
end 'main'
```
```stdout
word -9223372036854775808 -9223372036854775808: 1 0
word -9223372036854775808 -2: 4611686018427387904 0
word -9223372036854775808 -1: none 0
word -9223372036854775808 0: none none
word -9223372036854775808 1: -9223372036854775808 0
word -9223372036854775808 2: -4611686018427387904 0
word -9223372036854775808 9223372036854775807: -1 -1
word -9223372036854775807 -9223372036854775808: 0 -9223372036854775807
word -9223372036854775807 -2: 4611686018427387903 -1
word -9223372036854775807 -1: 9223372036854775807 0
word -9223372036854775807 0: none none
word -9223372036854775807 1: -9223372036854775807 0
word -9223372036854775807 2: -4611686018427387903 -1
word -9223372036854775807 9223372036854775807: -1 0
word -2147483648 -9223372036854775808: 0 -2147483648
word -2147483648 -2: 1073741824 0
word -2147483648 -1: 2147483648 0
word -2147483648 0: none none
word -2147483648 1: -2147483648 0
word -2147483648 2: -1073741824 0
word -2147483648 9223372036854775807: 0 -2147483648
word -7 -9223372036854775808: 0 -7
word -7 -2: 3 -1
word -7 -1: 7 0
word -7 0: none none
word -7 1: -7 0
word -7 2: -3 -1
word -7 9223372036854775807: 0 -7
word 7 -9223372036854775808: 0 7
word 7 -2: -3 1
word 7 -1: -7 0
word 7 0: none none
word 7 1: 7 0
word 7 2: 3 1
word 7 9223372036854775807: 0 7
word 9223372036854775807 -9223372036854775808: 0 9223372036854775807
word 9223372036854775807 -2: -4611686018427387903 1
word 9223372036854775807 -1: -9223372036854775807 0
word 9223372036854775807 0: none none
word 9223372036854775807 1: 9223372036854775807 0
word 9223372036854775807 2: 4611686018427387903 1
word 9223372036854775807 9223372036854775807: 1 0
aboveLeast -9223372036854775807 -9223372036854775808: 0 -9223372036854775807
aboveLeast -9223372036854775807 -2: 4611686018427387903 -1
aboveLeast -9223372036854775807 -1: 9223372036854775807 0
aboveLeast -7 -9223372036854775808: 0 -7
aboveLeast -7 -2: 3 -1
aboveLeast -7 -1: 7 0
aboveLeast 7 -9223372036854775808: 0 7
aboveLeast 7 -2: -3 1
aboveLeast 7 -1: -7 0
aboveLeast 9223372036854775807 -9223372036854775808: 0 9223372036854775807
aboveLeast 9223372036854775807 -2: -4611686018427387903 1
aboveLeast 9223372036854775807 -1: -9223372036854775807 0
```
```exitcode
0
```

<!-- test: a-flow-guard-proves-what-a-division-s-types-do-not -->
The declared types hold any word, so it is the tests above each division that say what its operands are: both in the
unsigned values of 32 bits, a divisor above 0, or both in the signed values of 32 bits with a divisor that may be -1.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Mid = int(-2147483648 to 2147483647)

typealias WordPair = (Word, Word)

typealias WordPairs = Array with WordPair

typealias MidPair = (Mid, Mid)

typealias MidPairs = Array with MidPair

function guarded(x Word, y Word) returns String
	if x >= 0 and x <= 4294967295 and y > 0 and y <= 4294967295 then return "both {x / y} {x mod y}"
	if y > 0 then return "positive {x / y} {x mod y}"

	if x >= -2147483648 and x <= 2147483647 and y >= -2147483648 and y < 0 'negative'
		return "negative {x / y} {x mod y}"
	end 'negative'

	return "neither"
end 'guarded'

function afterZeroTest(x Mid, y Mid) returns String
	if y > 0 then return "{x / y} {x mod y}"

	return "not above 0"
end 'afterZeroTest'

function main() returns ExitCode
	for (x, y) in [(0, 1), (1, 1), (7, 2), (4294967295, 1), (4294967295, 2), (4294967295, 4294967295), (4294967296, 2), (-7, 2), (-7, 4294967296), (i64.min, 3), (-2147483648, -1), (-2147483648, -2), (-7, -1), (-7, -2), (7, -2), (2147483647, -1), (-2147483649, -1), (i64.min, -1), (i64.min, -2), (7, 0), (4294967296, -1)] as WordPairs 'words'
		print("{x} {y}: {guarded(x, y: y)}\n")
	end 'words'
	for (x, y) in [(0, 1), (7, 2), (-7, 2), (-2147483648, 3), (2147483647, 2147483647), (-7, 0), (7, -1)] as MidPairs 'mids'
		print("mid {x} {y}: {afterZeroTest(x, y: y)}\n")
	end 'mids'
	return 0
end 'main'
```
```stdout
0 1: both 0 0
1 1: both 1 0
7 2: both 3 1
4294967295 1: both 4294967295 0
4294967295 2: both 2147483647 1
4294967295 4294967295: both 1 0
4294967296 2: positive 2147483648 0
-7 2: positive -3 -1
-7 4294967296: positive 0 -7
-9223372036854775808 3: positive -3074457345618258602 -2
-2147483648 -1: negative 2147483648 0
-2147483648 -2: negative 1073741824 0
-7 -1: negative 7 0
-7 -2: negative 3 -1
7 -2: negative -3 1
2147483647 -1: negative -2147483647 0
-2147483649 -1: neither
-9223372036854775808 -1: neither
-9223372036854775808 -2: neither
7 0: neither
4294967296 -1: neither
mid 0 1: 0 0
mid 7 2: 3 1
mid -7 2: -3 -1
mid -2147483648 3: -715827882 -2
mid 2147483647 2147483647: 1 0
mid -7 0: not above 0
mid 7 -1: not above 0
```
```exitcode
0
```

<!-- test: error.a-division-of-32-bit-operands-by-a-divisor-that-may-be-zero-without-try -->
A divisor of a type that holds 0 is refused at the division, however few bits its operands have.
```maxon
typealias Low = int(0 to 4294967295)

function divide(a Low, b Low) returns Low
	return a / b
end 'divide'

function main() returns ExitCode
	for b in [1, 2] as LowList 'divisors'
		print("{divide(7, b: b)}\n")
	end 'divisors'
	return 0
end 'main'

typealias LowList = Array with Low
```
```maxoncstderr
error E3057: <fragment>:5:11: the divisor of '/' may be 0; guard it with 'if b != 0', or handle the failure with 'try'
```
