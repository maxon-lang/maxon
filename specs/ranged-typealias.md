---
feature: Ranged Typealias
status: implemented
tracking_issue: null
---

## Notes

Ranged typealiases require every use of `int`, `float`, and `byte` in type positions to go through a `typealias` with mandatory range constraints. This creates a stronger type system where every numeric value has a documented domain.

- `bool` is exempt
- Syntax: `typealias Age = int(0 to 150)` or `int(0 upto 150)` (exclusive upper bound)
- Type-qualified `min`/`max` bounds: `typealias FullInt = int(i64.min to i64.max)`
- Type-qualified bounds: `typealias Handle = int(0 to u32.max)`
- Construction: `42 as Age` (compile-time checked for literals, runtime checked for expressions); a literal reaching a slot that declares its type (argument, `return`, field) takes no cast, and casting it there is E3010
- Every typealias is a nominally distinct type: a value of one alias reaches a slot of another only through `as`, in either direction (`nominal-typealias.md`)
- `int / int` produces `int` (truncating), not `float`
- The standard library exports the cross-cutting aliases `ExitCode`, `HashValue` and `Codepoint`; every other alias is declared by the module that owns it, named for its purpose

## Docs

### Declaring ranged typealiases

```maxon
typealias Age = int(0 to 150)

typealias Percentage = float(0.0 to 100.0)

typealias Pixel = int(0 to u8.max)

typealias Temperature = int(-273 to 1000)
```

The `to` keyword makes the upper bound inclusive. The `upto` keyword makes it exclusive.

### Min/max bounds

Use `type.min` and `type.max` for a type's full range:

```maxon
typealias FullInt = int(i64.min to i64.max)

typealias FullFloat = float(f64.min to f64.max)

typealias FullByte = int(0 to u8.max)
```

### Construction

Cast values into a ranged type with `as TypeName`:

```maxon
typealias Age = int(0 to 150)

let myAge = 25 as Age
```

A literal needs no cast — when it flows into a slot that already has a
known ranged type (a function parameter, struct field, or function
return), the literal is checked against that target type directly, and
a cast to exactly that type there is refused as unneeded (E3010). Between
two ALIASES the cast is required: an `Age` is not a `Year` whatever their
ranges, and `as` is the one door between them. A narrowing cast carries a
runtime range check; a widening cast provably cannot fail one and emits
none.

### Runtime range checks

When the value is a computed expression, the cast can fail, so the compiler asks for a `try` (`E3057`) and the `otherwise` takes the failure at run time:

```maxon
typealias Year = int(i64.min to i64.max)

typealias Age = int(0 to 150)

function makeAge(n Year) returns Year throws ArithmeticError
	let a = try n as Age // fails if n < 0 or n > 150
	return a
end 'makeAge'
```

### Return value range checks

Functions with a ranged return type have their return values checked:

- **Compile time**: returning a literal outside the range is a compile error
- **Computed**: returning an expression the compiler cannot prove inside the range is a compile error (`E3057`) at the `return`; the author proves it with an `if` or casts it with `try ... as`
- A value of ANOTHER alias reaches the return only through `as`, and the cast is where its check
  lands: elided where the value's declared range provably fits the target's (`range-check-panic.md`),
  which a type whose range covers its full representation satisfies against everything; emitted
  otherwise. ⚠ **`ExitCode` is NOT such a type in general** — its range is the compile TARGET's,
  `int(0 to u32.max)` on Windows but `int(0 to 255)` on Linux, macOS and WASI (`stdlib/Process.maxon`),
  and on those three it is far narrower than the `u32` it rides in. A computed `returns ExitCode` is
  checked there like any other narrow alias.

```maxon
typealias Score = int(0 to 100)

function half(s Score) returns Score
	return s / 2 // proven: half of a Score is a Score
end 'half'

function bad() returns Score
	return 200 // compile error: outside range
end 'bad'
```

### Type-qualified min/max bounds

Use `type.min` and `type.max` to reference bounds of specific numeric types:

```maxon
typealias FileHandle = int(0 to u32.max)

typealias SmallSigned = int(i8.min to i8.max)

typealias Port = int(0 to u16.max)
```

Supported types: `u8`, `u16`, `u32`, `u64`, `i8`, `i16`, `i32`, `i64`, `f32`, `f64`.

### Range validation

The compiler validates that ranges are representable:

- Lower bound must be less than upper bound
- When both bounds use type qualifiers, they must reference the same type (e.g., `i64.min to i64.max`, not `i8.min to i32.max`)
- A type-qualified bound may be paired with a literal — `0 to u32.max` and `0 to i64.max` are both valid ranges
- Integer ranges cannot span both negative and above `i64.max` (no single 64-bit type can represent this)
- Byte ranges must have bounds within 0 to u8.max


## Tests

### Basic ranged typealias declaration and construction

<!-- test: basic-declaration -->
```maxon
typealias Score = int(0 to 100)

function main() returns ExitCode
	let s = 42 as Score
	return s
end 'main'
```
```exitcode
42
```

### Literal range check at compile time

<!-- test: literal-in-range -->
```maxon
typealias SmallInt = int(0 to 10)

function main() returns ExitCode
	let x = 7 as SmallInt
	return x
end 'main'
```
```exitcode
7
```

### Negative range bounds

<!-- test: negative-range -->
```maxon
typealias Temp = int(-50 to 50)

function main() returns ExitCode
	let t = -10 as Temp
	return t + 60
end 'main'
```
```exitcode
50
```

### Type-qualified min/max keyword bounds

<!-- test: min-max-bounds -->
```maxon
typealias FullInt = int(i64.min to i64.max)

function main() returns ExitCode
	let x = 42 as FullInt
	return x
end 'main'
```
```exitcode
42
```


### Float ranged typealias

<!-- test: float-range -->
```maxon
typealias Pct = float(0.0 to 100.0)

function main() returns ExitCode
	let p = 75.5 as Pct
	return try trunc(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
75
```

### Float range check: literal out of range

A float alias narrows exactly as an integer one does, and an out-of-range float
LITERAL is the same compile-time E3005 an out-of-range integer literal gets.

<!-- test: error.float-cast-out-of-range -->
```maxon
typealias Pct = float(0.0 to 100.0)

function main() returns ExitCode
	let p = 500.0 as Pct
	return trunc(p)
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.float-cast-out-of-range.maxon:5:16: Value 500 is outside the range of 'Pct' (float(0 to 100))
```

### Float range check: NEGATIVE bounds

A double's BIT PATTERN does not order like its value once a sign bit is
involved — among negatives the integer order is REVERSED. Two positive bounds
would pass under an integer compare, so these two cases (an all-negative range
and one straddling zero) are what actually hold the float comparison honest.

<!-- test: error.float-negative-bound-out-of-range -->
```maxon
typealias Neg = float(-100.0 to -1.0)

function main() returns ExitCode
	let p = -200.0 as Neg
	return trunc(-p)
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.float-negative-bound-out-of-range.maxon:5:17: Value -200 is outside the range of 'Neg' (float(-100 to -1))
```

<!-- test: float-negative-bound-in-range -->
```maxon
typealias Neg = float(-100.0 to -1.0)

function main() returns ExitCode
	let p = -50.0 as Neg
	return try trunc(-p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

<!-- test: error.float-straddling-zero-out-of-range -->
```maxon
typealias Unit = float(-1.0 to 1.0)

function main() returns ExitCode
	let u = -2.5 as Unit
	return trunc(-u)
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.float-straddling-zero-out-of-range.maxon:5:15: Value -2.5 is outside the range of 'Unit' (float(-1 to 1))
```

<!-- test: float-straddling-zero-in-range -->
```maxon
typealias Unit = float(-1.0 to 1.0)

typealias Wide = float(f64.min to f64.max)

function scale(x Wide) returns Wide
	return x * 2.0
end 'scale'

function main() returns ExitCode
	let u = try scale(-0.25) as Unit otherwise panic("out of range")
	return try trunc(-u * 100.0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

### Float range check: a non-literal fails at its cast

<!-- test: a-float-cast-above-its-range-fails -->
A float computed at run time and above a ranged float alias fails at the cast: 600.0 is not a `Pct`, so the cast takes its `otherwise` and the program never reads `p`.
```maxon
typealias Pct = float(0.0 to 100.0)

typealias Wide = float(f64.min to f64.max)

function scale(x Wide) returns Wide
	return x * 2.0
end 'scale'

function main() returns ExitCode
	let big = scale(300.0)
	let p = try big as Pct otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("{p}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

<!-- test: a-float-cast-below-a-negative-range-fails -->
A float computed at run time and below a wholly negative float alias fails at the cast: -400.0 is not a `Neg` (-100.0 to -1.0).
```maxon
typealias Neg = float(-100.0 to -1.0)

typealias Wide = float(f64.min to f64.max)

function scale(x Wide) returns Wide
	return x * 2.0
end 'scale'

function main() returns ExitCode
	let v = scale(-200.0)
	let n = try v as Neg otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("{n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

<!-- test: float-runtime-negative-bound-in-range -->
```maxon
typealias Neg = float(-100.0 to -1.0)

typealias Wide = float(f64.min to f64.max)

function scale(x Wide) returns Wide
	return x * 2.0
end 'scale'

function main() returns ExitCode
	let v = scale(-25.0)
	let n = try v as Neg otherwise panic("out of range")
	return try trunc(-n) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

### Float range check: f64 narrowed to f32 bounds

An `f32`-bounded alias holds fewer values than an `f64`-bounded one: a value an f64 holds comfortably but an f32 cannot is refused where a function returns it as the narrower alias.

<!-- test: error.a-return-of-a-wider-float-alias-that-may-not-fit-is-refused -->
A float alias bounded by `f32` is narrower than the `f64` range, so a `return` of a `Wide` value from a function that returns `Narrow` is refused where it is written (`E3057`), however small the values passed to it turn out to be.
```maxon
typealias Wide = float(f64.min to f64.max)

typealias Narrow = float(f32.min to f32.max)

function narrow(x Wide) returns Narrow
	return x
end 'narrow'

function main() returns ExitCode
	print("{narrow(1.0e300)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:7:9: the value may not fit Narrow (-3.4028234663852886E+38 to 3.4028234663852886E+38); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

### Float range check: a full-range alias is NOT guarded

`float(f64.min to f64.max)` admits every finite double, so no guard is emitted
at all — the `as Wide` here is a cast from an unproven `Pct`-typed product, and
it is still guard-free. A guard that compared the f64 BIT PATTERNS as signed
integers would reject this value; the elision is what stops it.

<!-- test: float-full-range-guard-elided -->
```maxon
typealias Pct = float(0.0 to 100.0)

typealias Wide = float(f64.min to f64.max)

function widen(x Pct) returns Wide
	return x * 1.0e299
end 'widen'

function main() returns ExitCode
	let big = widen(10.0)
	if big > 1.0e299 'huge'
		return 42
	end 'huge'
	return 0
end 'main'
```
```exitcode
42
```

### Error: return float literal out of range

<!-- test: error.return-float-literal-out-of-range -->
```maxon
typealias Pct = float(0.0 to 100.0)

function getPct() returns Pct
	return 500.0
end 'getPct'

function main() returns ExitCode
	return try trunc(getPct()) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.return-float-literal-out-of-range.maxon:5:2: Value 500 is outside the range of 'Pct' (float(0 to 100))
```

### Error: top-level let float cast out of range

<!-- test: error.top-level-float-cast-out-of-range -->
```maxon
typealias Pct = float(0.0 to 100.0)

let BAD = 500.0 as Pct

function main() returns ExitCode
	return trunc(BAD)
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.top-level-float-cast-out-of-range.maxon:4:17: Value 500 is outside the range of 'Pct' (float(0 to 100))
```

<!-- test: top-level-float-cast-in-range -->
```maxon
typealias Pct = float(0.0 to 100.0)

let GOOD = 50.0 as Pct

function main() returns ExitCode
	return try trunc(GOOD) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

### Exclusive upper bound with upto

<!-- test: upto-exclusive -->
```maxon
typealias Idx = int(0 upto 10)

function main() returns ExitCode
	let i = 9 as Idx
	return i
end 'main'
```
```exitcode
9
```

### Arithmetic between same-type ranged values

<!-- test: same-type-arithmetic -->
```maxon
typealias Score = int(0 to 100)

function main() returns ExitCode
	let a = 30 as Score
	let b = 12 as Score
	return a + b
end 'main'
```
```exitcode
42
```

### Ranged type as function parameter and return

<!-- test: function-param-return -->
```maxon
typealias Score = int(0 to 100)

function double(s Score) returns Score
	return try s * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	return double(21)
end 'main'
```
```exitcode
42
```

### Runtime range check passes

<!-- test: runtime-check-pass -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Age = int(0 to 150)

function makeAge(n Integer) returns Integer
	let a = try n as Age otherwise panic("out of range")
	return a
end 'makeAge'

function main() returns ExitCode
	return try makeAge(50) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

### Runtime range check fails

<!-- test: a-runtime-cast-above-the-range-fails -->
A cast of a runtime value above its range fails: 200 is not an `Age`, so `makeAge` fails and `main` takes its `otherwise`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Age = int(0 to 150)

function makeAge(n Integer) returns Integer throws ArithmeticError
	let a = try n as Age
	return a
end 'makeAge'

function main() returns ExitCode
	let age = try makeAge(200) otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("{age}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

### Byte ranged typealias

<!-- test: byte-range -->
```maxon
typealias AsciiCode = int(0 to 127)

function main() returns ExitCode
	let c = 65 as AsciiCode
	return c
end 'main'
```
```exitcode
65
```

### Integer division truncates

<!-- test: int-division-truncates -->
```maxon
function main() returns ExitCode
	let a = 7
	let b = 2
	return a / b
end 'main'
```
```exitcode
3
```

### A `/` runs at a width and signedness valid for BOTH operands

⭐ **A RANGED TYPEALIAS ON ONE OPERAND MAY NOT DECIDE THE ARITHMETIC DONE TO THE OTHER.** A ranged
type is what lets the compiler select a narrower or an unsigned machine operation, and for `+`, `-`,
`and`, `or` the answer survives taking it from whichever operand happens to carry one — a "32-bit"
binop is emitted at 64 bits on both backends. `idiv`/`div`/`sdiv`/`udiv` is the one family whose
width and signedness are REAL, so it is the one family that shortcut could reach. Two NAMED operands
of different aliases never meet in a `/` at all (`nominal-typealias.md`); the pair that can is a named
divisor beside an UNNAMED dividend, which adopts the divisor's alias as its TYPE and must not adopt its
range as the machine width.

**No ranged type does not mean "no constraint" — it means "the whole of `i64`".** Reading it as
"no constraint" is what lets the OTHER operand narrow a 64-bit dividend into a 32-bit divide, and read
a negative one as unsigned.

`stdlib`'s own integer formatter is what found it. It divides a 64-bit pattern by a
`HalfRadix = int(1 to 8)` — a range chosen so the divisor is provably non-zero, see
`specs/safety.md` — and got `0xFFFFFFFF / 8`, so `"{u:x}"` printed `1ffffffff` for the same
`u64.max` that `"{u}"` printed in full.

<!-- test: div-divisor-range-does-not-narrow-the-dividend -->
#### A narrow divisor does not narrow the dividend
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Positive = int(1 to i64.max)

typealias HalfRadix = int(1 to 8)

function ident(v Positive) returns Positive
	return v
end 'ident'

function quotient(halfRadix HalfRadix, bits Positive) returns Integer
	let half = try bits shr 1 otherwise panic("out of range")
	return half / (halfRadix as Positive)
end 'quotient'

function main() returns ExitCode
	let bits = ident(i64.max)
	print("{quotient(8, bits: bits)}\n")
	return 0
end 'main'
```
```stdout
576460752303423487
```
```exitcode
0
```

<!-- test: div-divisor-range-does-not-narrow-an-unnamed-dividend -->
#### A narrow divisor does not narrow a dividend that names no alias
The dividend is `(1 shl shifts) - 1`, a number of unknown range that names no alias, so the divisor's `int(1 to 8)` is the only range in the division. At 62 shifts it is `2^62 - 1`, and a divide narrowed to the divisor's width would answer from its low 32 bits.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias HalfRadix = int(1 to 8)

function quotient(halfRadix HalfRadix, shifts Count) returns Integer
	let dividend = try (1 shl shifts) - 1 otherwise panic("out of range")
	return (dividend / halfRadix) as Integer
end 'quotient'

function main() returns ExitCode
	print("{quotient(8, shifts: CommandLine.args().count() + 61)}\n")
	return 0
end 'main'
```
```stdout
576460752303423487
```
```exitcode
0
```

<!-- test: div-divisor-range-does-not-make-the-divide-unsigned -->
#### A non-negative divisor range does not make a NEGATIVE dividend unsigned
`/` truncates toward zero and a remainder takes the DIVIDEND's sign, so `-10 / 3` is `-3` and
`-10 mod 3` is `-1`. Read unsigned, that same dividend is `18446744073709551606`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias HalfRadix = int(1 to 8)

function ident(v Integer) returns Integer
	return v
end 'ident'

function quotient(bits Integer, halfRadix HalfRadix) returns Integer
	let half = bits shr 1
	return (half / (halfRadix as Integer))
end 'quotient'

function remainder(bits Integer, halfRadix HalfRadix) returns Integer
	let half = bits shr 1
	return (half mod (halfRadix as Integer))
end 'remainder'

function main() returns ExitCode
	let n = ident(-20)
	print("q={quotient(n, halfRadix: 3)} r={remainder(n, halfRadix: 3)}\n")
	return 0
end 'main'
```
```stdout
q=-3 r=-1
```
```exitcode
0
```

<!-- test: div-dividend-range-does-not-make-a-negative-divisor-unsigned -->
#### The same rule read from the other end — a non-negative DIVIDEND range
An operand's range bounds ITS operand and nothing else, so the direction the knowledge travels in
cannot change the answer. Here the dividend is the one with the non-negative range and the divisor
is the one that would be misread.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 255)

typealias NegativeOnly = int(i64.min to -1)

function ident(v Integer) returns Integer
	return v
end 'ident'

function quotient(a Small, b NegativeOnly) returns Integer
	return ((a as Integer) / (b as Integer))
end 'quotient'

function remainder(a Small, b NegativeOnly) returns Integer
	return ((a as Integer) mod (b as Integer))
end 'remainder'

function main() returns ExitCode
	let a = try ident(100) as Small otherwise panic("out of range")
	let b = try ident(-3) as NegativeOnly otherwise panic("out of range")
	print("q={quotient(a, b: b)} r={remainder(a, b: b)}\n")
	return 0
end 'main'
```
```stdout
q=-33 r=1
```
```exitcode
0
```

<!-- test: div-both-operands-non-negative-stays-unsigned -->
#### Two non-negative ranges still buy the UNSIGNED divide
Answering the width question by giving up on the signedness one would be the same defect wearing a
fix's clothes. An `int(0 to u64.max)` dividend over a non-negative divisor is an unsigned divide,
and a value with bit 63 set is what says so: read signed, `u64.max / 8` is `0`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias MachineWord = bits(64)

typealias HalfRadix = int(1 to 8)

function ident(v Integer) returns Integer
	return v
end 'ident'

function quotient(w MachineWord, halfRadix HalfRadix) returns MachineWord
	return (w / (halfRadix as MachineWord))
end 'quotient'

function main() returns ExitCode
	let w = ident(-1) as MachineWord
	print("{quotient(w, halfRadix: 8)} {w / 8}\n")
	return 0
end 'main'
```
```stdout
2305843009213693951 2305843009213693951
```
```exitcode
0
```

<!-- test: div-a-cast-to-a-zero-admitting-unsigned-alias-is-still-a-declaration -->
#### A cast to a non-negative alias that ADMITS ZERO still asks for the unsigned divide
⭐⭐ **THE OPERAND THAT CANNOT ITSELF BE MISREAD IS THE ONE THAT MISREADS THE OTHER.** `int(0 to 255)`
cannot reach bit 63, so nothing about *that* operand depends on the reading — but a divide runs at ONE
signedness for BOTH operands, so an `int(0 to 255)` read as "the whole of `i64`" drags the divide
signed and the `int(0 to u64.max)` beside it is then read as `-1`.

That matters here because a cast to such an alias is a representational NO-OP: it moves no bits, so it
mints no value and the operand's type column still says what the SOURCE was. The alias has to be found
some other way — and both spellings must find it, the cast of a CALL RESULT and the cast of a BARE
LOCAL, which are recorded differently because the second leaves one value under two names.
`ExitCode` is the same shape with a BUILTIN's name, and both spellings are exercised against it too, for
that reason. ⚠ Its range is the compile TARGET's — `int(0 to u32.max)` on Windows, `int(0 to 255)` on
Linux, macOS and WASI (`stdlib/Process.maxon`) — and this case is portable across that difference
because what it needs from the alias is the SHAPE and not the bounds: non-negative, admitting zero, and
unable to reach bit 63. Every one of those is true of both ranges, and the value cast through it is `8`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias MachineWord = bits(64)

typealias Small = int(0 to 255)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let w = ident(-1) as MachineWord
	// The operand is a CALL RESULT — a value no binding shares.
	let s = try ident(8) as Small otherwise panic("out of range")
	print("q={try (w / (s as MachineWord)) otherwise 999} r={try (w mod (s as MachineWord)) otherwise 999}\n")
	// The operand is a BARE LOCAL — `b` and `a` would be one value, so the cast has to mint.
	let a = ident(8)
	let b = try a as Small otherwise panic("out of range")
	print("q={try (w / (b as MachineWord)) otherwise 999} r={try (w mod (b as MachineWord)) otherwise 999}\n")
	// ⚠ And `a` itself must be UNTOUCHED by that mint: it is still a plain signed `int`.
	print("a={ident(-20) / 3}\n")
	let e = try ident(8) as ExitCode otherwise panic("out of range")
	print("q={try (w / (e as MachineWord)) otherwise 999}\n")
	let a2 = ident(8)
	let e2 = try a2 as ExitCode otherwise panic("out of range")
	print("q={try (w / (e2 as MachineWord)) otherwise 999}\n")
	return 0
end 'main'
```
```stdout
q=2305843009213693951 r=7
q=2305843009213693951 r=7
a=-6
q=2305843009213693951
q=2305843009213693951
```
```exitcode
0
```

<!-- test: div-narrowed-signed-divide-sign-extends-its-result -->
#### A narrowing that IS licensed still owes a SIGN-EXTENDED result
Two ranges that both fit `i32` genuinely do license the narrower divide, and on x64 that is a real
`idiv r/m32` — an instruction that defines only `EAX`/`EDX`. Every 32-bit write ZERO-extends into its
64-bit register, so a NEGATIVE quotient comes back as `0x00000000FFFFFFF8`: `4294967288`, not `-8`,
for anything that reads the value at 64 bits. A remainder is the same instruction and the same hazard.

⚠ **THE SAME VALUE CAN READ CORRECTLY AT ONE CONSUMER AND WRONGLY AT THE NEXT**, which is what kept
this hidden: an interpolation sign-extends before formatting, so the number PRINTS as `-8` while the
call one line later receives `4294967288`. That is why these cases hand the quotient to a 64-bit
consumer instead of asserting on what it prints.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Imm32 = int(i32.min to i32.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function widen(v Integer) returns Integer
	return v
end 'widen'

function quotient(byteOffset Imm32) returns Integer
	return widen((byteOffset / 8) as Integer)
end 'quotient'

function remainder(byteOffset Imm32) returns Integer
	return widen((byteOffset mod 8) as Integer)
end 'remainder'

function main() returns ExitCode
	let offset = try ident(-65) as Imm32 otherwise panic("out of range")
	print("q={quotient(offset)} r={remainder(offset)}\n")
	return 0
end 'main'
```
```stdout
q=-8 r=-1
```
```exitcode
0
```

<!-- test: div-narrowed-signed-divide-result-is-in-range-for-its-own-type -->
#### …and `-8` is inside the `int(i32.min to i32.max)` it was divided out of
The zero-extended reading is not, so a consumer that RANGE-CHECKS the quotient rejects a value
plainly inside the range. That is the shape this was first found as — a compiler that printed the
offset as `-8` and panicked on the very next parameter bind.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Imm32 = int(i32.min to i32.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function magnitude(imm Imm32) returns Integer
	if imm >= 0 'nonNeg'
		return imm
	end 'nonNeg'
	return -imm
end 'magnitude'

function main() returns ExitCode
	let offset = try ident(-64) as Imm32 otherwise panic("out of range")
	let units = (offset / 8) as Imm32
	print("units={units}\n")
	print("magnitude={magnitude(units)}\n")
	return 0
end 'main'
```
```stdout
units=-8
magnitude=8
```
```exitcode
0
```

### A narrow value SURVIVES A VARIABLE, in both signednesses

⭐ **A LOCAL'S SLOT RECORDS A WIDTH AND NOT A SIGNEDNESS, SO A NARROW VALUE IS WIDENED ON THE WAY
IN.** The rule above chooses the machine operation a `/` runs at; it does not license a narrow PLACE
to keep the answer. A slot that holds 32 bits is a slot whose contents are neither reading of
themselves, and it answers wrongly in BOTH directions: the 4-byte store paired with a ZERO-extending
4-byte load (`mov r32, [rbp+d]` on x64, `ldr w` on arm64) loses a negative value's sign, and the load's
result cannot say an UNSIGNED value has been stored, so the next consumer that widens sign-extends
a `u32` above `i32.max`.

⚠ **AND IT IS NOT ABOUT DIVISION.** `/` is the one operator whose emitted WIDTH is real, but `+`,
`-`, `*`, `and`, `or` and `xor` between narrow operands produce a narrow VALUE just the same, and it
reaches the same slot. The second case below is a subtraction.

⚠ **WHICH CONSUMER READS THE VALUE DECIDES WHETHER THE ANSWER LOOKS RIGHT**, which is what kept
this hidden and is why the two signednesses need opposite cases. A consumer that sign-extends first
— an interpolation does — undoes the zero-extending load and prints a NEGATIVE narrow value
correctly, so the signed cases hand the value to a 64-bit consumer instead. For an UNSIGNED value that
same interpolation is the consumer that gets it wrong, so the third case prints directly.

<!-- test: narrow-local-keeps-a-negative-quotient -->
#### A quotient assigned to a local is still `-8` when the local is read
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Imm32 = int(i32.min to i32.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function widen(v Integer) returns Integer
	return v
end 'widen'

function main() returns ExitCode
	let offset = try ident(-65) as Imm32 otherwise panic("out of range")
	let q = offset / 8
	let r = offset mod 8
	if offset < 0 'neg'
		print("q={widen(q as Integer)} r={widen(r as Integer)}\n")
	end 'neg'
	return 0
end 'main'
```
```stdout
q=-8 r=-1
```
```exitcode
0
```

<!-- test: narrow-local-keeps-a-negative-difference -->
#### …and a SUBTRACTION owes the same, with no narrowed instruction involved at all
`-` is emitted at 64 bits whatever its operands' ranged types say, so the register holding
`offset - 1` already reads `-66`. The slot is what lost it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Imm32 = int(i32.min to i32.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function widen(v Integer) returns Integer
	return v
end 'widen'

function main() returns ExitCode
	let offset = try ident(-65) as Imm32 otherwise panic("out of range")
	let difference = offset - 1
	if offset < 0 'neg'
		print("difference={widen(difference as Integer)}\n")
	end 'neg'
	return 0
end 'main'
```
```stdout
difference=-66
```
```exitcode
0
```

<!-- test: narrow-local-keeps-an-unsigned-value-above-i32-max -->
#### The other direction — a value the slot must NOT sign-extend
`int(0 to u32.max)` admits values with bit 31 set. Sign-extending one is as wrong as failing to
sign-extend a negative, and the same slot did both, so an unsigned case has to stand beside a signed
one.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Unsigned32 = int(0 to u32.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let big = try ident(4000000000) as Unsigned32 otherwise panic("out of range")
	let difference = big - 1
	if big > 0 'pos'
		print("difference={difference}\n")
	end 'pos'
	return 0
end 'main'
```
```stdout
difference=3999999999
```
```exitcode
0
```

### Ranged type in struct field

<!-- test: struct-field -->
```maxon
typealias Score = int(0 to 100)

type Player
	export var name as String
	export var score as Score

	static function create(name String, score Score) returns Self
		return Self{name: name.clone(), score: score}
	end 'create'
end 'Player'

function main() returns ExitCode
	let p = Player.create("Alice", score: 42)
	return p.score
end 'main'
```
```exitcode
42
```

### Return value range check: literal in range

<!-- test: return-literal-in-range -->
```maxon
typealias Score = int(0 to 100)

function getScore() returns Score
	return 42
end 'getScore'

function main() returns ExitCode
	return getScore()
end 'main'
```
```exitcode
42
```

### Return value range check: runtime pass

<!-- test: return-runtime-check-pass -->
```maxon
typealias Score = int(0 to 100)

function half(s Score) returns Score
	return s / 2
end 'half'

function main() returns ExitCode
	return half(84)
end 'main'
```
```exitcode
42
```

### Return value range check: float return

<!-- test: return-float-range-check -->
```maxon
typealias Float = float(f64.min to f64.max)

typealias Pct = float(0.0 to 100.0)

function clampedPct(x Float) returns Pct
	return try x as Pct otherwise panic("out of range")
end 'clampedPct'

function main() returns ExitCode
	return try trunc(clampedPct(42.5)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### Error: return literal out of range

<!-- test: error.return-literal-out-of-range -->
```maxon
typealias SmallInt = int(0 to 10)

function getVal() returns SmallInt
	return 15
end 'getVal'

function main() returns ExitCode
	return getVal()
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.return-literal-out-of-range.maxon:5:2: Value 15 is outside the range of 'SmallInt' (int(0 to 10))
```

### Error: literal out of range

<!-- test: error.literal-out-of-range -->
```maxon
typealias SmallInt = int(0 to 10)

function main() returns ExitCode
	let x = 15 as SmallInt
	return x
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.literal-out-of-range.maxon:5:13: Value 15 is outside the range of 'SmallInt' (int(0 to 10))
```

### Error: negative literal out of range

<!-- test: error.negative-out-of-range -->
```maxon
typealias Positive = int(1 to 100)

function main() returns ExitCode
	let x = -5 as Positive
	return x
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.negative-out-of-range.maxon:5:13: Value -5 is outside the range of 'Positive' (int(1 to 100))
```

### Type-qualified bound: u32.max

<!-- test: type-qualified-u32-max -->
```maxon
typealias Handle = int(0 to u32.max)

function main() returns ExitCode
	let h = 42 as Handle
	return h
end 'main'
```
```exitcode
42
```

### Type-qualified bound: u64.max

A typealias with `int(0 to u64.max)` covers all 64-bit values and should not emit runtime range checks.

<!-- test: type-qualified-u64-max -->
```maxon
typealias BigId = int(0 to u64.max)

function getValue() returns BigId
	return u64.max
end 'getValue'

function main() returns ExitCode
	let v = getValue()
	if v == u64.max 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

### Type-qualified bound: i8 range

<!-- test: type-qualified-i8-range -->
```maxon
typealias SmallSigned = int(i8.min to i8.max)

function main() returns ExitCode
	let s = 100 as SmallSigned
	return s
end 'main'
```
```exitcode
100
```

### Type-qualified bound: u16.max

<!-- test: type-qualified-u16-max -->
```maxon
typealias Port = int(0 to u16.max)

function main() returns ExitCode
	let p = 200 as Port
	return p
end 'main'
```
```exitcode
200
```

### u32 range alias

<!-- test: u32-range -->
```maxon
typealias Handle = int(0 to u32.max)

function main() returns ExitCode
	let h = 42 as Handle
	return h
end 'main'
```
```exitcode
42
```

### i8 range alias

<!-- test: i8-range -->
```maxon
typealias SmallInt = int(i8.min to i8.max)

function main() returns ExitCode
	let s = 100 as SmallInt
	return s
end 'main'
```
```exitcode
100
```

### f32 range alias with float operations

<!-- test: f32-range -->
```maxon
typealias SmallFloat = float(f32.min to f32.max)

function main() returns ExitCode
	let x = 3.5 as SmallFloat
	let y = 1.5 as SmallFloat
	return try trunc(x + y) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

### F32 arithmetic

<!-- test: f32-arithmetic -->
```maxon
typealias F = float(f32.min to f32.max)

function main() returns ExitCode
	let a = 10.0 as F
	let b = 3.0 as F
	let sum = a + b
	let diff = a - b
	let prod = a * b
	let quot = a / b
	return try trunc(sum + diff + prod + quot) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
53
```

### F32 comparison

<!-- test: f32-comparison -->
```maxon
typealias F = float(f32.min to f32.max)

function main() returns ExitCode
	let a = 3.0 as F
	let b = 5.0 as F
	if a < b 'less'
		return 1
	end 'less'
	return 0
end 'main'
```
```exitcode
1
```

### F32 function parameter and return

<!-- test: f32-function-param-return -->
```maxon
typealias F = float(f32.min to f32.max)

function double(x F) returns F
	return try (x * 2.0) as F otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	return try trunc(double(21.0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### F32 truncation to int

<!-- test: f32-to-int -->
```maxon
typealias F = float(f32.min to f32.max)

function main() returns ExitCode
	let x = 42.9 as F
	return try trunc(x) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### Hex literal in range bound

<!-- test: hex-range-bound -->
```maxon
typealias Handle = int(0 to 0xFFFF)

function main() returns ExitCode
	let h = 255 as Handle
	return h
end 'main'
```
```exitcode
255
```

### Unused local typealias

<!-- test: an-unused-typealias-is-accepted -->
The compiler checks only the rules the generated code depends on, so a typealias nothing uses is accepted.
```maxon
typealias Score = int(0 to 100)

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

### Unused typealias with used typealias

### Error: unrepresentable range

<!-- test: error.unrepresentable-range -->
```maxon
typealias Bad = int(i64.min to u64.max)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.unrepresentable-range.maxon:2:17: Mismatched type bounds: 'i64.min' and 'u64.max' must reference the same type
```

### Error: negative literal lower with u64.max upper

A negative-literal lower paired with `u64.max` upper cannot be represented in 64 bits — the upper bound exceeds `i64.max`, so no single 64-bit type can hold both ends. Without this check the parser would silently collapse the range to `-1..-1` (because `u64.max` is stored as the signed long `-1`).

<!-- test: error.negative-low-u64-max -->
```maxon
typealias Bad = int(-1 to u64.max)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.negative-low-u64-max.maxon:2:17: Integer range cannot span both negative values and above i64.max: 'int(-1 to 18446744073709551615)' is not representable in 64 bits; use 'i64.min to i64.max' or '0 to u64.max' instead
```

### Error: mismatched type bounds

<!-- test: error.mismatched-type-bounds -->
```maxon
typealias Bad = int(i8.min to i32.max)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.mismatched-type-bounds.maxon:2:17: Mismatched type bounds: 'i8.min' and 'i32.max' must reference the same type
```

### Range identifier in variable assignment

<!-- test: range-id-assign -->
```maxon
function main() returns ExitCode
	let x = u16.max
	return x - 65500
end 'main'
```
```exitcode
35
```

### Range identifier in comparison

<!-- test: range-id-comparison -->
```maxon
function main() returns ExitCode
	let x = i32.max
	if x == 2147483647 'isMax'
		return 1
	end 'isMax'
	return 0
end 'main'
```
```exitcode
1
```

### Range identifier i8.min in expression

<!-- test: range-id-i8-min -->
```maxon
function main() returns ExitCode
	let x = i8.min
	return x + 178
end 'main'
```
```exitcode
50
```

### Range identifier in arithmetic

<!-- test: range-id-arithmetic -->
```maxon
function main() returns ExitCode
	let x = u8.max + 1
	return x - 206
end 'main'
```
```exitcode
50
```

### Error: otherwise value outside the callee's ranged return type

A `try … otherwise <literal>` default is bound to the callee's return type. When
that return type is a ranged alias, the default must lie inside the range —
otherwise the error path produces a binding that violates its own type's
invariant, which is the one thing a ranged type exists to guarantee. The literal
is therefore rejected at compile time, exactly as an out-of-range literal is at a
cast or a ranged `return`.

<!-- test: error.otherwise-outside-ranged-return -->
```maxon
typealias Score = int(0 to 100)

enum MyError implements Error
	failed
end 'MyError'

function getScore() returns Score throws MyError
	throw MyError.failed
end 'getScore'

function main() returns ExitCode
	let v = try getScore() otherwise -1
	return v
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.otherwise-outside-ranged-return.maxon:13:10: otherwise value -1 is outside the range of 'Score' (int(0 to 100))
```

The same check must fire on a value that overruns the range's **upper** end. This twin is not
redundant with the one above: a check that reaches the literal through a path handling only a
*negated* literal rejects `otherwise -1` while `otherwise 101` compiles clean and returns 50. A single-signed case cannot see that.

<!-- test: error.otherwise-above-ranged-return -->
```maxon
typealias Score = int(0 to 100)

enum MyError implements Error
	failed
end 'MyError'

function getScore() returns Score throws MyError
	throw MyError.failed
end 'getScore'

function main() returns ExitCode
	let v = try getScore() otherwise 101
	return v
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.otherwise-above-ranged-return.maxon:13:10: otherwise value 101 is outside the range of 'Score' (int(0 to 100))
```

### Error: bare sized type shorthand not allowed

<!-- test: error.bare-shorthand -->
```maxon
typealias Integer = i64

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2003: specs/ranged-typealias/error.bare-shorthand.maxon:2:21: Bare sized type 'i64' is not allowed. Use explicit range syntax, e.g. 'int(i64.min to i64.max)'
```

### ⭐⭐ A DECLARED LOWER BOUND OF 0 REFUSES A WRITTEN NEGATIVE — the upper being `u64.max` does not repeal it

`int(0 to u64.max)` admits every 64-bit PATTERN, so no RUNTIME guard on it can ever fail. It still
declares `≥ 0`, and a literal the source wrote as a negative number is below that bound. The two
questions are different: a full-range test that short-circuited the COMPILE-TIME literal check as well
as the runtime one would let `take(-1)` compile clean into such a parameter and print
**18446744073709551615**.

⚠⚠ **A LITERAL IS THE NUMBER IT DENOTES, NOT ITS BIT PATTERN.** `-1`, `u64.max` and `0xFFFFFFFFFFFFFFFE` are the SAME
64 bits; the first denotes a negative number and the other two denote the two largest non-negative
ones. A range holds its bounds as exact numbers, so the check reads the number the source wrote — and the two acceptances
below are as load-bearing as the refusal: they are what says the check reads the number and not the
bit pattern.

⛔ **`(-1) as Slot` IS NOT A SENTINEL IDIOM.** It does not wrap to `u64.max`: it is out of range. The
honest spelling of that sentinel is `u64.max`, which is what the source means and what the case below
writes.

<!-- test: error.written-negative-into-unsigned-full-alias -->
```maxon
typealias Slot = int(0 to u64.max)

function take(s Slot) returns Slot
	return s
end 'take'

function main() returns ExitCode
	return take(-1) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.written-negative-into-unsigned-full-alias.maxon:9:9: Value -1 is outside the range of 'Slot' (int(0 to 18446744073709551615))
```

### The unsigned extreme, written as `u64.max`, is admitted

The half of the rule that stops it being too wide: `u64.max` is the largest number the range holds, and it is in range.

<!-- test: unsigned-full-alias-admits-the-unsigned-extreme -->
```maxon
typealias Slot = bits(64)

let NO_SLOT = u64.max as Slot

function isSentinel(s Slot) returns bool
	return s == NO_SLOT
end 'isSentinel'

function main() returns ExitCode
	if isSentinel(NO_SLOT) 'yes'
		return 7
	end 'yes'
	return 0
end 'main'
```
```exitcode
7
```

### A bit-63-set HEX literal is admitted

The other half. `0xFFFFFFFFFFFFFFFE` is 18446744073709551614 — a non-negative number whose stored
pattern is the negative `-2`. Nothing about it was written with a sign, so it is in range.

<!-- test: unsigned-full-alias-admits-a-bit-63-hex-literal -->
```maxon
typealias Slot = bits(64)

function take(s Slot) returns Slot
	return s
end 'take'

function main() returns ExitCode
	if take(0xFFFFFFFFFFFFFFFE) == 0xFFFFFFFFFFFFFFFE 'ok'
		return 7
	end 'ok'
	return 3
end 'main'
```
```exitcode
7
```

### ⛔⛔ A written negative in one function does not reach the default of another

A parameter's default is judged by its own number, whatever else the file writes: a negative literal written in one function
of the file must not change the verdict on a literal in another function's default.

⛔ `let written = -1` in `main` leaves the bit-63 hex default of the function above it legal, though the default's bit
pattern is that of a negative number: *"`error E3005: Value -9223372036854775808 is outside the range of 'Wide'`"* would be the
wrong verdict, on a number that is 9223372036854775808. The legal default this case pins is the same one
`unsigned-full-alias-admits-a-bit-63-hex-literal` above pins as an argument; what this case adds is that
a line in an UNRELATED function cannot take it away.


<!-- test: a-written-negative-in-one-function-does-not-reach-another-functions-default -->
```maxon
typealias Wide = bits(64)

function withDefault(p Wide = 0x8000000000000000) returns Wide
	return p
end 'withDefault'

function main() returns ExitCode
	// ⚠ THE SUBJECT OF THIS CASE IS THIS LINE. It must be in the LAST function of the file, because
	// that is the one whose marks a drained default helper inherits.
	let written = -1
	print("default={withDefault()} written={written}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
default=9223372036854775808 written=-1
```

### The refusal is about the LOWER bound, not about the number 0

A partial unsigned range refuses a written negative for the same reason, and its low bound is 5.

<!-- test: error.written-negative-into-a-partial-unsigned-alias -->
```maxon
typealias Big = int(5 to u64.max)

function main() returns ExitCode
	let x = -1 as Big
	return x as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.written-negative-into-a-partial-unsigned-alias.maxon:5:13: Value -1 is outside the range of 'Big' (int(5 to 18446744073709551615))
```

### Every door owes the same verdict — the RETURN, and a TOP-LEVEL `let`

The compile-time half is one decision asked at every position that names a ranged alias, so a
`return` into an unsigned-full alias refuses a written negative exactly as a call argument does.

<!-- test: error.written-negative-returned-into-unsigned-full-alias -->
```maxon
typealias Slot = int(0 to u64.max)

function make() returns Slot
	return -1
end 'make'

function main() returns ExitCode
	return try make() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.written-negative-returned-into-unsigned-full-alias.maxon:5:2: Value -1 is outside the range of 'Slot' (int(0 to 18446744073709551615))
```

⛔ **THE TOP-LEVEL `let` DOOR REACHES THE SAME VERDICT, FOR EVERY RANGE — not just the unsigned ones.**
A top-level initializer is parsed by the body's expression parser, which binds a trailing `as` to the
whole negated literal (`(-1) as Narrow`). Binding it to the OPERAND of the unary minus (`-(1 as Narrow)`)
would compile **`let A = -1 as int(0 to 100)` clean and produce -1** while the identical cast inside a
function is E3005.

<!-- test: error.written-negative-in-a-top-level-let -->
```maxon
typealias Slot = int(0 to u64.max)

let NO_SLOT = -1 as Slot

function main() returns ExitCode
	let s = NO_SLOT
	return s as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.written-negative-in-a-top-level-let.maxon:4:18: Value -1 is outside the range of 'Slot' (int(0 to 18446744073709551615))
```

### A NARROW range's top-level `let` gets the same repair

The precedence fix is not about the unsigned shape — it is about where the cast binds. `int(0 to 100)`
refuses a written `-1` in a top-level `let` for the ordinary lower-bound reason.

<!-- test: error.written-negative-in-a-top-level-let-narrow -->
```maxon
typealias Narrow = int(0 to 100)

let LOW = -1 as Narrow

function main() returns ExitCode
	let n = LOW
	return n as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.written-negative-in-a-top-level-let-narrow.maxon:4:14: Value -1 is outside the range of 'Narrow' (int(0 to 100))
```

### A SIGNED range still takes its negatives

The rule is the declared LOWER bound, and `int(-10 to 10)` declares one that admits `-5`.

<!-- test: signed-range-admits-a-written-negative -->
```maxon
typealias Offset = int(-10 to 10)

function take(o Offset) returns Offset
	return o
end 'take'

function main() returns ExitCode
	if take(-5) == -5 'ok'
		return 7
	end 'ok'
	return 3
end 'main'
```
```exitcode
7
```

<!-- test: cast-to-stdlib-internal-typealias -->
A typealias declared inside the stdlib is reachable as a cast target from any
file, regardless of its source-level visibility modifier. The stdlib's internal
ranged aliases (`ElementIndex`, `EntryCount`, …) appear in the public collection
API, so user code must be able to name them in an `as` cast — `seed() as ElementIndex`
resolves rather than being refused as a typealias that is not exported.
```maxon
function seed() returns FullRangeInt
	return 5
end 'seed'

function main() returns ExitCode
	let i = try seed() as ElementIndex otherwise panic("out of range")
	return try i as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

### Unsigned-max upper: runtime cast of a bit-63-set value

An `int(N>0 to u64.max)` range is UNSIGNED — a value with bit 63 set is a huge
unsigned that the range admits, not a negative below the low bound. The runtime
cascade tests `value < 0 → in range` before `value < N → panic`, so a bit-63-set
value passes rather than tripping the naive signed lower check.

<!-- test: unsigned-max-upper-runtime-pass -->
```maxon
typealias Big = int(5 to u64.max)

function main() returns ExitCode
	let big = 1 shl 63
	let r = big as Big
	if r == 1 shl 63 'ok'
		return 7
	end 'ok'
	return 3
end 'main'
```
```exitcode
7
```

### Unsigned-max upper: the unsigned extreme is in range, and a written negative is not

A bit-63-set value is a huge unsigned that `int(5 to u64.max)` admits — which is what makes the
RUNTIME cascade above sign-plus-lower rather than a signed upper compare. Spelling that value
`u64.max` is in range; spelling it `-1` is not, and the two are the same 64 bits. See the
lower-bound section above for the mark that tells them apart, and
`error.written-negative-into-a-partial-unsigned-alias` for this alias's refusal.

⛔ **THIS CASE PINNED `-1 as Big` AS IN RANGE**, on the argument that it "wraps to a huge unsigned
inside the range". The wrap is real; the claim that the source asked for it was not.

<!-- test: unsigned-max-upper-literal-in-range -->
```maxon
typealias Big = int(5 to u64.max)

function main() returns ExitCode
	let x = u64.max as Big
	if x == u64.max 'ok'
		return 7
	end 'ok'
	return 3
end 'main'
```
```exitcode
7
```

### An upper bound above `i64.max` that is not `u64.max` is unsigned

Any upper bound above `i64.max` makes the range unsigned, so its compares, range checks and literal checks read every value as unsigned.

<!-- test: unsigned-upper-below-u64-max-admits-its-top -->
```maxon
typealias Half = int(0 to 9223372036854775808)

function main() returns ExitCode
	let v = 9223372036854775808 as Half
	if v > (1 as Half) 'above'
		print("{v}\n")
		return 0
	end 'above'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: error.unsigned-upper-below-u64-max-refuses-a-literal-above -->
```maxon
typealias Half = int(0 to 9223372036854775808)

function main() returns ExitCode
	let v = 9223372036854775809 as Half
	print("{v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.unsigned-upper-below-u64-max-refuses-a-literal-above.maxon:5:30: Value 9223372036854775809 is outside the range of 'Half' (int(0 to 9223372036854775808))
```

<!-- test: an-upper-bound-below-u64-max-fails-the-cast-above-it -->
`Half` ends one above `i64.max`, below `u64.max`: 9223372036854775808 is the last value it holds, so the cast takes it and fails on the next one.
```maxon
typealias Half = int(0 to 9223372036854775808)

typealias Wide = int(0 to u64.max)

function narrow(w Wide) returns Half throws ArithmeticError
	return try w as Half
end 'narrow'

function main() returns ExitCode
	let top = try narrow(9223372036854775808) otherwise panic("out of range")
	print("{top}\n")
	let past = try narrow(9223372036854775809) otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("{past}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
refused
```

### Error: unsigned-max upper literal below the low bound

A small non-negative literal below the low bound is still out of range for
`int(5 to u64.max)` — the unsigned upper does not admit `3`.

<!-- test: error.unsigned-max-upper-literal-out-of-range -->
```maxon
typealias Big = int(5 to u64.max)

function main() returns ExitCode
	let x = 3 as Big
	return x as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.unsigned-max-upper-literal-out-of-range.maxon:5:12: Value 3 is outside the range of 'Big' (int(5 to 18446744073709551615))
```

### ⭐⭐ A NEGATIVE UPPER BOUND IS A REAL BOUND — only an UNSIGNED range has an upper above `i64.max`

⚠⚠ **AN UPPER BOUND ABOVE `i64.max` BELONGS TO A RANGE OF NON-NEGATIVE NUMBERS ONLY.** An
`int(N>=0 to H)` with `H` above `i64.max` is unsigned: `u64.max` needs
no upper compare at all. A **wholly NEGATIVE** range — `int(-100 to -1)`, `int(i64.min to -2)` — has its upper bound
below zero, and there the bound is an ordinary one: `-1` is the largest value it
admits and `0` is out of range. The range holds its bounds as exact numbers, and both halves of the rule read them — the COMPILE-TIME
literal check and the RUNTIME check alike. A runtime check that tested only the bound's sign would disagree with the literal check
about the same alias: a literal `0 as int(-100 to -1)` is **E3005**, while a runtime `0` cast into it
would be admitted, and `-1` would reach an `int(i64.min to -2)` binding through a plain `as`.

⚠ It matters beyond the binding, because `specs/safety.md`'s division proof reads a divisor's
DECLARED range: `int(-100 to -1)` excludes `0` (so `/` makes no zero check) and `int(i64.min to -2)`
excludes `-1` as well (so `mod` makes none either). Both consequences are pinned there.

<!-- test: a-cast-above-a-wholly-negative-range-fails -->
`0` is above `-1`, so the cast is the violation and it fails at its own place: the program printed `start` and never reads `a`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NegativeOnly = int(-100 to -1)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	print("start\n")
	let a = try ident(0) as NegativeOnly otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("a={a}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
start
refused
```

<!-- test: error.a-return-above-a-wholly-negative-range-is-refused -->
The ranged-RETURN door tests the upper bound of `int(i64.min to -2)` too: `ident(-1)` is a value the range does not hold, so the `return` is refused where it is written (`E3057`).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias BelowMinusOne = int(i64.min to -2)

function ident(v Integer) returns Integer
	return v
end 'ident'

function narrow() returns BelowMinusOne
	return ident(-1)
end 'narrow'

function main() returns ExitCode
	print("v={narrow()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:11:14: the value may not fit BelowMinusOne (-9223372036854775808 to -2); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: negative-upper-bound-in-range-control -->
#### The in-range control — the new check must not fire on a value the range admits
Both bounds of a wholly-negative range, exercised through the cast and the return door with admissible
values. A guard added to the shape must cost nothing where the value is legal.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NegativeOnly = int(-100 to -1)

function ident(v Integer) returns Integer
	return v
end 'ident'

function pick() returns NegativeOnly
	return try ident(-100) as NegativeOnly otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	let a = try ident(-1) as NegativeOnly otherwise panic("out of range")
	let b = try ident(-50) as NegativeOnly otherwise panic("out of range")
	print("a={a} b={b} c={pick()}\n")
	return 0
end 'main'
```
```stdout
a=-1 b=-50 c=-100
```
```exitcode
0
```

<!-- test: error.negative-bound-renders-signed -->
#### The message names the bound the author WROTE, on both bounds and on the value
The `-1`-means-`u64.max` reinterpretation is the same one-shape fact, and E3005's renderer applied it to
any `-1` it was handed. `int(-1 to -1)` therefore reported itself as
`int(18446744073709551615 to 18446744073709551615)` — a sentence about a declaration nobody wrote — and a
`-1` VALUE out of range reported `Value 18446744073709551615`, contradicting the signed bounds printed
in the same line.
```maxon
typealias NegativeOne = int(-1 to -1)

function main() returns ExitCode
	let a = 3 as NegativeOne
	return a as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:5:12: Value 3 is outside the range of 'NegativeOne' (int(-1 to -1))
```

<!-- test: error.negative-value-renders-signed -->
The second diagnostic is `ExitCode`'s, and its range is the compile TARGET's — `int(0 to u32.max)` on
Windows, `int(0 to 255)` on Linux, macOS and WASI (`stdlib/Process.maxon`). Only the rendered bounds
move; **what this case pins is the SIGNED rendering of the first line's negative bounds**, which no
target argues about.
```maxon
typealias BelowMinusOne = int(i64.min to -2)

function main() returns ExitCode
	let a = -1 as BelowMinusOne
	return a
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.negative-value-renders-signed.maxon:5:13: Value -1 is outside the range of 'BelowMinusOne' (int(-9223372036854775808 to -2))
error E3005: specs/ranged-typealias/error.negative-value-renders-signed.maxon:6:2: Value -1 is outside the range of 'ExitCode' (int(0 to 255))
```
```Maxoncstderr:x64-windows
error E3005: <fragment>:5:13: Value -1 is outside the range of 'BelowMinusOne' (int(-9223372036854775808 to -2))
error E3005: <fragment>:6:2: Value -1 is outside the range of 'ExitCode' (int(0 to 4294967295))
```

### Error: top-level let cast out of range

A top-level `let` is a compile-time constant, so an out-of-range cast in its
initializer is caught with the same E3005 a body cast gets — even though a
top-level `let` is not a function and records no runtime-guard site.

<!-- test: error.top-level-cast-out-of-range -->
```maxon
typealias SmallByte = int(0 to 10)

let BAD = 300 as SmallByte

function main() returns ExitCode
	return BAD as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.top-level-cast-out-of-range.maxon:4:15: Value 300 is outside the range of 'SmallByte' (int(0 to 10))
```

### Top-level let cast in range

An in-range top-level `let` cast compiles and its value is usable.

<!-- test: top-level-cast-in-range -->
```maxon
typealias SmallByte = int(0 to 10)

let GOOD = 7 as SmallByte

function main() returns ExitCode
	var value = GOOD
	value = value + 0
	return value as ExitCode
end 'main'
```
```exitcode
7
```

### Every position a value meets a ranged alias

`range-check-panic.md` states the rule: wherever a value reaches a place declared with a ranged
typealias, the bounds are enforced — a compile-time E3005 when the value is known, a runtime check
where the value lands when it is not. The cases below cover the STORAGE positions (a struct field's
declared default, a field store, an array element) and the u64-upper shape that the extra check
sites must not break.

### Error: field default out of range

A declared default is a literal in a slot the alias governs, so it is refused at compile time. The
diagnostic is anchored on the struct literal that took the default (`Self`), not on the field
declaration — a default may be declared in another file, and a source span is an offset into the
file being parsed.

<!-- test: error.field-default-out-of-range -->
```maxon
typealias Percent = int(0 to 100)

type Box
	export var v = 500 as Percent

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = Box.create()
	return b.v
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.field-default-out-of-range.maxon:8:10: Value 500 is outside the range of 'Percent' (int(0 to 100))
```

### Error: field store out of range

<!-- test: error.field-store-out-of-range -->
```maxon
typealias Percent = int(0 to 100)

type Box
	export var v as Percent

	static function create() returns Self
		return Self{v: 1}
	end 'create'
end 'Box'

function main() returns ExitCode
	var b = Box.create()
	b.v = 500
	return b.v
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.field-store-out-of-range.maxon:14:4: Value 500 is outside the range of 'Percent' (int(0 to 100))
```

### Error: array element out of range

An `Array with Percent` element is a storage slot the alias governs exactly as a struct field is,
so `push` of an out-of-range literal is the same compile error.

<!-- test: error.array-push-out-of-range -->
```maxon
typealias Percent = int(0 to 100)

typealias PA = Array with Percent

function main() returns ExitCode
	var a = PA.create(0)
	a.push(500)
	return a.count()
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.array-push-out-of-range.maxon:8:4: Value 500 is outside the range of 'Percent' (int(0 to 100))
```

### Field store: a computed value

The half a literal cannot reach. `grow(5)` is a call result, so nothing folds it: the cast `as Percent` is where it is checked, and a cast that fails stops the store.

<!-- test: a-cast-stored-into-a-field-fails-before-the-store -->
A cast of a computed value into a field of a narrower alias fails at the cast, so the store never happens: the field still holds its first value when the handler reads it.
```maxon
typealias Wide = int(0 to 1000)

typealias Percent = int(0 to 100)

type Box
	export var v as Percent

	static function create() returns Self
		return Self{v: 1}
	end 'create'
end 'Box'

function grow(n Wide) returns Wide
	return try n * 101 otherwise panic("out of range")
end 'grow'

function main() returns ExitCode
	var b = Box.create()
	b.v = try grow(5) as Percent otherwise 'refused'
		print("refused {b.v}\n")
		return 0
	end 'refused'
	print("{b.v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused 1
```

### Array element: a computed value

The array-element door's other half. An element is a storage slot the alias governs exactly as a field is, so a value that is not known at compile time owes a proof where it lands. A value that carries no alias (`-grow(5)`) is refused at the `push` that stores it (`range-check-panic.md` pins that case); a value cast `as Percent` is checked at the cast (next case); a value of another named alias is refused as E3005.

<!-- test: a-cast-pushed-into-an-array-fails-before-the-push -->
A value cast `as Percent` fails at the cast, so the `push` never runs and the array stays empty.
```maxon
typealias Wide = int(0 to 1000)

typealias Percent = int(0 to 100)

typealias PA = Array with Percent

function grow(n Wide) returns Wide
	return try n * 101 otherwise panic("out of range")
end 'grow'

function main() returns ExitCode
	var a = PA.create(0)
	let p = try grow(5) as Percent otherwise 'refused'
		print("refused {a.count()}\n")
		return 0
	end 'refused'
	a.push(p)
	print("{a.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused 0
```

### Array `set`: a computed value

`push` is not the only way in. `set` and `insert` reach the same slot, so all three owe the same two halves: a value that carries no alias is refused where it lands or taken by the `try` that covers it, and a value cast `as Percent` is checked at its cast.

⚠ **AND THE COMPILE-TIME HALF OF `set`.** `push` and `insert` each have their literal refusal above; this is `set`'s literal refusal.

<!-- test: error.array-set-out-of-range -->
```maxon
typealias Percent = int(0 to 100)

typealias PA = Array with Percent

function main() returns ExitCode
	var a = PA.create(0)
	a.push(3)
	try a.set(0, value: 500) otherwise 'oob'
		return 9
	end 'oob'
	return a.count()
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.array-set-out-of-range.maxon:9:8: Value 500 is outside the range of 'Percent' (int(0 to 100))
```

<!-- test: a-negated-value-set-into-an-array-fails-before-the-set -->
A value that carries no alias (`-grow(5)`) is checked where it is computed: the `try` around the `set` takes the failure, and the slot keeps the 3 pushed first.
```maxon
typealias Wide = int(0 to 1000)

typealias Percent = int(0 to 100)

typealias PA = Array with Percent

function grow(n Wide) returns Wide
	return try n * 101 otherwise panic("out of range")
end 'grow'

function main() returns ExitCode
	var a = PA.create(0)
	a.push(3)
	try a.set(0, value: -grow(5)) otherwise 'refused'
		let kept = a.get(0)
		print("refused {kept}\n")
		return 0
	end 'refused'
	print("set\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused 3
```

<!-- test: a-cast-set-into-an-array-fails-before-the-set -->
A value cast `as Percent` and set into a slot: the cast fails first, and the slot keeps the 3 pushed first.
```maxon
typealias Wide = int(0 to 1000)

typealias Percent = int(0 to 100)

typealias PA = Array with Percent

function grow(n Wide) returns Wide
	return try n * 101 otherwise panic("out of range")
end 'grow'

function main() returns ExitCode
	var a = PA.create(0)
	a.push(3)
	try a.set(0, value: grow(5) as Percent) otherwise 'refused'
		let kept = a.get(0)
		print("refused {kept}\n")
		return 0
	end 'refused'
	print("set\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused 3
```

### Array `insert`: the third spelling

`insert` takes its element as `push` and `set` do: a literal outside the range is refused at compile time, a value that carries no alias is refused where it lands, and a value cast `as Percent` is checked at its cast.

<!-- test: error.array-insert-out-of-range -->
```maxon
typealias Percent = int(0 to 100)

typealias PA = Array with Percent

function main() returns ExitCode
	var a = PA.create(0)
	a.push(3)
	a.insert(0, value: 500)
	return a.count()
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.array-insert-out-of-range.maxon:9:4: Value 500 is outside the range of 'Percent' (int(0 to 100))
```

<!-- test: a-cast-inserted-into-an-array-fails-before-the-insert -->
A value cast `as Percent` and inserted: the cast fails first, so the array still holds only the 3 pushed first.
```maxon
typealias Wide = int(0 to 1000)

typealias Percent = int(0 to 100)

typealias PA = Array with Percent

function grow(n Wide) returns Wide
	return try n * 101 otherwise panic("out of range")
end 'grow'

function main() returns ExitCode
	var a = PA.create(0)
	a.push(3)
	let p = try grow(5) as Percent otherwise 'refused'
		print("refused {a.count()}\n")
		return 0
	end 'refused'
	a.insert(0, value: p)
	print("{a.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused 1
```

<!-- test: error.an-insert-of-a-negated-value-into-a-narrower-array-is-refused -->
The `insert` spelling of the negated value: it carries no alias, and its range `-1000 to 0` is not inside `Percent`, so the insert is refused where it is written (`E3057`).
```maxon
typealias Wide = int(0 to 1000)

typealias Percent = int(0 to 100)

typealias PA = Array with Percent

function grow(n Wide) returns Wide
	return try n * 101 otherwise panic("out of range")
end 'grow'

function main() returns ExitCode
	var a = PA.create(0)
	a.push(3)
	a.insert(0, value: -grow(5))
	print("{a.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:15:21: the result of '-' may be below the minimum of Percent, 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

### An argument at an OPAQUE type parameter is checked against what the INSTANCE bound it to

⭐⭐ The rule the three `Array` spellings above are one instance of, stated where it actually lives: **it is not about containers at all.** A generic body is compiled once, so a parameter declared `value T` carries no range; the call site is the one place that knows what `T` was bound to, and it holds the argument to that range: a literal is E3005, and a computed value is checked at the cast that makes it one or refused where it lands.

`Box with Percent` has no container in it, and `b.put(505)` is refused all the same.

<!-- test: error.type-parameter-argument-out-of-range -->
```maxon
typealias Percent = int(0 to 100)

type Box uses T
	export var v as T

	static function create(seed T) returns Self where T implements Copyable
		return Self{v: seed.clone()}
	end 'create'

	function put(mutates self, value T) where T implements Copyable
		self.v = value.clone()
	end 'put'
end 'Box'

typealias PB = Box with Percent

function main() returns ExitCode
	var b = PB.create(1)
	b.put(505)
	return b.v
end 'main'
```
```maxoncstderr
error E3005: <fragment>:20:4: Value 505 is outside the range of 'Percent' (int(0 to 100))
```

### A STATIC factory's type-parameter argument is the same door

The factory has no receiver, so the instance is named by its RESULT rather than its first argument — a different way
to reach the same substitution, and the rule may not depend on which one a call took.

<!-- test: error.type-parameter-constructor-argument-out-of-range -->
```maxon
typealias Percent = int(0 to 100)

type Box uses T
	export var v as T

	static function create(seed T) returns Self where T implements Copyable
		return Self{v: seed.clone()}
	end 'create'
end 'Box'

typealias PB = Box with Percent

function main() returns ExitCode
	let b = PB.create(505)
	return b.v
end 'main'
```
```maxoncstderr
error E3005: <fragment>:15:13: Value 505 is outside the range of 'Percent' (int(0 to 100))
```

### Type-parameter argument: a computed value

The half a literal cannot reach. ⚠ A check keyed on the parameter's declared type, the opaque `T`, would admit `b.put(grow(5))`; the case is written against the language: the argument is held to `Percent`, so a cast `as Percent` that fails stops the call.

<!-- test: a-cast-passed-to-an-opaque-type-parameter-fails-before-the-call -->
A value cast `as Percent` fails at the cast, so `put` never runs and the field of the `Box with Percent` keeps its first value.
```maxon
typealias Wide = int(0 to 1000)

typealias Percent = int(0 to 100)

type Box uses T
	export var v as T

	static function create(seed T) returns Self where T implements Copyable
		return Self{v: seed.clone()}
	end 'create'

	function put(mutates self, value T) where T implements Copyable
		self.v = value.clone()
	end 'put'
end 'Box'

typealias PB = Box with Percent

function grow(n Wide) returns Wide
	return try n * 101 otherwise panic("out of range")
end 'grow'

function main() returns ExitCode
	var b = PB.create(1)
	let p = try grow(5) as Percent otherwise 'refused'
		print("refused {b.v}\n")
		return 0
	end 'refused'
	b.put(p)
	print("{b.v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused 1
```

### An IN-RANGE value at an opaque type parameter still compiles and runs

The control for the three cases above: the guard must refuse the values the alias forbids and nothing
else. A check that passed by rejecting everything would be green on all three and would be caught here.

<!-- test: type-parameter-argument-in-range -->
```maxon
typealias Wide = int(0 to 1000)

typealias Percent = int(0 to 100)

type Box uses T
	export var v as T

	static function create(seed T) returns Self where T implements Copyable
		return Self{v: seed.clone()}
	end 'create'

	function put(mutates self, value T) where T implements Copyable
		self.v = value.clone()
	end 'put'
end 'Box'

typealias PB = Box with Percent

function grow(n Wide) returns Wide
	return try n * 11 otherwise panic("out of range")
end 'grow'

function main() returns ExitCode
	var b = PB.create(1)
	b.put(try grow(5) as Percent otherwise panic("out of range"))
	return b.v as ExitCode
end 'main'
```
```exitcode
55
```

### A type argument with NO narrowed range is untouched

`FullInt` spans the whole `int` domain, so there is nothing for a check to test and nothing for a
literal to violate — the same as a full-range alias at every other position. This is the case that says the new site is decided by the RANGE and not merely by
the parameter being opaque.

<!-- test: type-parameter-argument-unranged-type-argument -->
```maxon
typealias FullInt = int(i64.min to i64.max)

type Box uses T
	export var v as T

	static function create(seed T) returns Self where T implements Copyable
		return Self{v: seed.clone()}
	end 'create'

	function put(mutates self, value T) where T implements Copyable
		self.v = value.clone()
	end 'put'
end 'Box'

typealias IB = Box with FullInt

function main() returns ExitCode
	var b = IB.create(1)
	b.put(1000000)
	return 42
end 'main'
```
```exitcode
42
```

### A MANAGED type argument reaches no range rule at all

A `String` type argument names no ranged alias, so the door declines before it looks for bounds — the
site must not fire on a type argument that carries no numeric domain.

<!-- test: type-parameter-argument-managed-type-argument -->
```maxon
type Box uses T
	export var v as T

	static function create(seed T) returns Self where T implements Copyable
		return Self{v: seed.clone()}
	end 'create'

	function put(mutates self, value T) where T implements Copyable
		self.v = value.clone()
	end 'put'
end 'Box'

typealias SB = Box with String

function main() returns ExitCode
	var b = SB.create("a")
	b.put("hello")
	return try b.v.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

### A method declared twice is refused whichever declaration takes the opaque parameter

A method name is declared once per type, so the second `put` is E3006 at its own name whether it is the
declaration that takes `value T` or the one that does not. The call still resolves against the kept first
declaration, and no range guard is built from the refused one.

<!-- test: error.a-second-method-taking-an-opaque-parameter-is-refused -->
```maxon
typealias Percent = int(0 to 100)

type Box uses T
	export var v as T

	static function create(seed T) returns Self where T implements Copyable
		return Self{v: seed.clone()}
	end 'create'

	function put(count ExitCode) returns ExitCode
		return count
	end 'put'

	function put(value T)
		self.v = value
	end 'put'
end 'Box'

typealias PB = Box with Percent

function main() returns ExitCode
	var b = PB.create(1)
	return b.put(5)
end 'main'
```
```maxoncstderr
error E3006: specs/ranged-typealias/error.a-second-method-taking-an-opaque-parameter-is-refused.maxon:15:11: Duplicate method 'put' in type 'Box', first declared at specs/ranged-typealias/error.a-second-method-taking-an-opaque-parameter-is-refused.maxon:11:11
```

<!-- test: error.a-second-method-without-an-opaque-parameter-is-refused -->
```maxon
typealias Percent = int(0 to 100)

type Box uses T
	export var v as T

	static function create(seed T) returns Self where T implements Copyable
		return Self{v: seed.clone()}
	end 'create'

	function put(mutates self, value T) where T implements Copyable
		self.v = value.clone()
	end 'put'

	function put(count ExitCode) returns ExitCode
		return count
	end 'put'
end 'Box'

typealias PB = Box with Percent

function main() returns ExitCode
	var b = PB.create(1)
	b.put(5)
	return 0
end 'main'
```
```maxoncstderr
error E3006: specs/ranged-typealias/error.a-second-method-without-an-opaque-parameter-is-refused.maxon:15:11: Duplicate method 'put' in type 'Box', first declared at specs/ranged-typealias/error.a-second-method-without-an-opaque-parameter-is-refused.maxon:11:11
```

### The `Array` half: an element reached through a shared body's `Element` parameter

⭐ This is `push`/`set`/`insert`'s shape with nothing struck to reach it. An `extension Array` method
declaring `value Element` is compiled ONCE — exactly as `stdlib/Array.maxon`'s own three mutators are —
so the element's range is invisible inside it and visible only at the call; without the call-site check
the program **compiles clean, stores 300 twice and exits 2.** The roster-served `insert` beside it
refuses the same literal; were `insert` struck from the roster, this is the door it would arrive at.

<!-- test: error.array-extension-element-argument-out-of-range -->
```maxon
typealias Byte = int(0 to 255)

typealias BA = Array with Byte

export extension Array
	function pushTwice(mutates self, value Element) where Element implements Copyable
		push(value.clone())
		push(value.clone())
	end 'pushTwice'
end 'Array'

function main() returns ExitCode
	var a = BA.create(0)
	a.pushTwice(300)
	return a.count()
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.array-extension-element-argument-out-of-range.maxon:15:4: Value 300 is outside the range of 'Byte' (int(0 to 255))
```

### Error: a call argument is checked against the CALLEE's declaration of the alias

A parameter's range is the one its FUNCTION was declared with, so `narrow(500)` is refused against
`lib/lib.maxon`'s `int(0 to 10)` even though the file that wrote the call has a wider alias of its own that
would admit it. The diagnostic still points at the line that wrote the argument: the range comes from one
file and the error belongs to the other, and conflating them reported a caller's line and column against
the callee's path.

<!-- test: error.crossfile-call-argument-uses-callee-range -->
```maxon
// --- file: lib/lib.maxon
export typealias Limit = int(0 to 10)

export function narrow(x Limit) returns Limit
	return x
end 'narrow'

// --- file: main.maxon
typealias Ceiling = int(0 to 1000)

function wide(x Ceiling) returns Ceiling
	return x
end 'wide'

function main() returns ExitCode
	let w = wide(500)
	if w == 500 'ok'
		return lib.narrow(500)
	end 'ok'
	return 1
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.crossfile-call-argument-uses-callee-range.maxon:19:14: Value 500 is outside the range of 'Limit' (int(0 to 10))
```

### Error: float literal call argument out of range

The call-argument door in the FLOAT domain. It is a separate case because a float literal's range is judged apart from an
integer's: the call refuses it where the literal is written, at compile time, `E3005`.

<!-- test: error.float-call-argument-out-of-range -->
```maxon
typealias Pct = float(0.0 to 100.0)

function take(p Pct) returns Pct
	return p
end 'take'

function main() returns ExitCode
	return trunc(take(500.0))
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.float-call-argument-out-of-range.maxon:9:15: Value 500 is outside the range of 'Pct' (float(0 to 100))
```

### Float call argument in range

The control for the case above: an in-range float literal at the same door still compiles and runs.

<!-- test: float-call-argument-in-range -->
```maxon
typealias Pct = float(0.0 to 100.0)

function take(p Pct) returns Pct
	return p
end 'take'

function main() returns ExitCode
	return try trunc(take(42.5)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### Unsigned-max upper: a call argument and a return are unguarded

⚠ **THE GUARD ON `int(0 to u64.max)`'s UPPER BOUND.** The upper stores as `-1`, so a
signed `value > u64.max` test compares against `-1` and every valid value fails it. This shape's guard
is a LOWER check and nothing else — the unsigned upper is unbounded, so
there is nothing above to test — and that has to hold at every position a check site is recorded.

<!-- test: unsigned-max-upper-call-argument -->
```maxon
typealias Idx = int(0 to u64.max)

function identity(i Idx) returns Idx
	return i
end 'identity'

function main() returns ExitCode
	return try identity(7) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

### In range at every position

The control the out-of-range cases above are only meaningful against: one program that puts an
IN-RANGE value at each of the five positions — a declared default (`Self{}` takes `v = 7`), a
struct-literal field (`Self{v: p}`), a field store (`b.v = 42`), an array element (`a.push(3)`) and
a call argument, both as a literal (`Box.make(5)`) and as a computed value (`take(b.v)`). It must
compile and run: `42 + 1 + 5`.

<!-- test: in-range-at-every-position -->
```maxon
typealias Percent = int(0 to 100)

typealias PA = Array with Percent

type Box
	export var v = 7 as Percent

	static function create() returns Self
		return Self{}
	end 'create'

	static function make(p Percent) returns Self
		return Self{v: p}
	end 'make'
end 'Box'

function take(p Percent) returns Percent
	return p
end 'take'

function main() returns ExitCode
	var b = Box.create()
	b.v = 42
	var a = PA.create(0)
	a.push(3)
	let s = Box.make(5)
	return try take(b.v) + (a.count() as Percent) + s.v otherwise panic("out of range")
end 'main'
```
```exitcode
48
```

### Casts in one block fail in SOURCE order

Two casts of out-of-range values, one line apart. The FIRST one in the source is the one that fails.

<!-- test: casts-fail-in-source-order -->
Two casts of values above `Small`: the first one in the source fails first and the second is never reached.
```maxon
typealias Small = int(0 to 10)

typealias Wide = int(0 to 100000)

function widen(n Wide) returns Wide
	return try n + 1 otherwise panic("out of range")
end 'widen'

function main() returns ExitCode
	let a = widen(500)
	let b = widen(900)
	let x = try a as Small otherwise 'first'
		print("first refused\n")
		return 0
	end 'first'
	let y = try b as Small otherwise 'second'
		print("second refused\n")
		return 0
	end 'second'
	print("{x + y}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first refused
```

### A failed cast stops what follows it

The cases below pin the one thing an exit code cannot see: WHERE in the body a cast fails. What separates a cast that fails at its own place from one that fails later is the output the program produced before it and the statements that did not run after it.

#### A store waits for its cast

<!-- test: a-cast-stored-into-a-field-fails-before-anything-after-it-runs -->
`bad` is 500 and the slot is a `Percent`, so the store never happens: the lines after it do not run, and the field still reads 1.
```maxon
typealias Percent = int(0 to 100)

typealias Wide = int(0 to 100000)

type Box
	export var v = 1 as Percent

	static function make() returns Box
		return Self{}
	end 'make'
end 'Box'

function widen(n Wide) returns Wide
	return try n + 400 otherwise panic("out of range")
end 'widen'

function main() returns ExitCode
	var b = Box.make()
	let bad = widen(100)
	b.v = try bad as Percent otherwise 'refused'
		print("refused v={b.v}\n")
		return 0
	end 'refused'
	print("stored\n")
	print("v={b.v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused v=1
```

#### A division waits for the cast that makes its divisor safe

<!-- test: a-failed-cast-comes-before-the-division-that-needed-it -->
`z` is 0 and `NonZero` starts at 1, so the cast is the violation. It fails before the division is reached, so the divide by zero never happens.
```maxon
typealias NonZero = int(1 to 1000)

typealias Wide = int(0 to 100000)

function pick(n Wide) returns Wide
	return try n - 7 otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	let z = pick(7)
	let d = try z as NonZero otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	let q = 100 / d
	print("q={q}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

#### Three casts in ONE block, each at its own place

<!-- test: casts-fail-at-their-own-site-in-source-order -->
Three casts in one block, and only the third value is out of range: the statements after the first two casts have printed, and the third cast's handler runs before anything after it.
```maxon
typealias Small = int(0 to 10)

typealias Wide = int(0 to 100000)

function widen(n Wide) returns Wide
	return try n + 1 otherwise panic("out of range")
end 'widen'

function main() returns ExitCode
	let a = widen(1)
	let b = widen(2)
	let c = widen(5000)
	print("start\n")
	let x = try a as Small otherwise 'refusedX'
		print("refused x\n")
		return 0
	end 'refusedX'
	print("after-x\n")
	let y = try b as Small otherwise 'refusedY'
		print("refused y\n")
		return 0
	end 'refusedY'
	print("after-y\n")
	let z = try c as Small otherwise 'refusedZ'
		print("refused z\n")
		return 0
	end 'refusedZ'
	print("after-z\n")
	print("{x + y + z}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
start
after-x
after-y
refused z
```

#### The in-range control through every position a cast reaches

The same five shapes the three cases above violate — a field DEFAULT, a field STORE, a struct-LITERAL field, a cast feeding a division, and a plain cast — with every value inside its range. Every line of output must appear, in order, with a clean exit.

<!-- test: in-range-through-every-guarded-position -->
```maxon
typealias Percent = int(0 to 100)

typealias NonZero = int(1 to 1000)

typealias Wide = int(0 to 100000)

type Box
	export var v = 7 as Percent

	static function make() returns Box
		return Self{}
	end 'make'

	static function holding(n Percent) returns Box
		return Self{v: n}
	end 'holding'
end 'Box'

function widen(n Wide) returns Wide
	return try n + 1 otherwise panic("out of range")
end 'widen'

function main() returns ExitCode
	var b = Box.make()
	print("default={b.v}\n")
	let a = widen(9)
	b.v = try a as Percent otherwise panic("out of range")
	print("stored={b.v}\n")
	let c = Box.holding(try a as Percent otherwise panic("out of range"))
	print("literal={c.v}\n")
	let d = try widen(3) as NonZero otherwise panic("out of range")
	print("q={100 / d}\n")
	let e = try widen(41) as Percent otherwise panic("out of range")
	print("cast={e}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
default=7
stored=10
literal=10
q=25
cast=42
```

### Many guarded casts of SIMULTANEOUSLY LIVE values

24 distinct values, each guarded and each still live afterwards (the sum reads every one), so all 24
are in registers together across all 24 guards. Every guard's `cmp` must be the last op before the
branch that reads it — otherwise it materializes through `setcc` and holds a register across the rest
of the chain, and 24 compiler-introduced values overflow the 14-GPR file. That overflowed at 16 and
tripped the register allocator's RULE 3 backstop, on a program with nothing wrong with it. 24 is
chosen for headroom above that 16.

`widen(i)` returns `i + 1`, so the sum is 1 + 2 + ... + 24 = 300.

<!-- test: many-live-guarded-casts -->
```maxon
typealias Small = int(0 to 1000)

typealias Wide = int(0 to 100000)

function widen(n Wide) returns Wide
	return try n + 1 otherwise panic("out of range")
end 'widen'

function main() returns ExitCode
	var acc = 0 as Small
	let w0 = widen(0)
	let w1 = widen(1)
	let w2 = widen(2)
	let w3 = widen(3)
	let w4 = widen(4)
	let w5 = widen(5)
	let w6 = widen(6)
	let w7 = widen(7)
	let w8 = widen(8)
	let w9 = widen(9)
	let w10 = widen(10)
	let w11 = widen(11)
	let w12 = widen(12)
	let w13 = widen(13)
	let w14 = widen(14)
	let w15 = widen(15)
	let w16 = widen(16)
	let w17 = widen(17)
	let w18 = widen(18)
	let w19 = widen(19)
	let w20 = widen(20)
	let w21 = widen(21)
	let w22 = widen(22)
	let w23 = widen(23)
	let s0 = try w0 as Small otherwise panic("out of range")
	let s1 = try w1 as Small otherwise panic("out of range")
	let s2 = try w2 as Small otherwise panic("out of range")
	let s3 = try w3 as Small otherwise panic("out of range")
	let s4 = try w4 as Small otherwise panic("out of range")
	let s5 = try w5 as Small otherwise panic("out of range")
	let s6 = try w6 as Small otherwise panic("out of range")
	let s7 = try w7 as Small otherwise panic("out of range")
	let s8 = try w8 as Small otherwise panic("out of range")
	let s9 = try w9 as Small otherwise panic("out of range")
	let s10 = try w10 as Small otherwise panic("out of range")
	let s11 = try w11 as Small otherwise panic("out of range")
	let s12 = try w12 as Small otherwise panic("out of range")
	let s13 = try w13 as Small otherwise panic("out of range")
	let s14 = try w14 as Small otherwise panic("out of range")
	let s15 = try w15 as Small otherwise panic("out of range")
	let s16 = try w16 as Small otherwise panic("out of range")
	let s17 = try w17 as Small otherwise panic("out of range")
	let s18 = try w18 as Small otherwise panic("out of range")
	let s19 = try w19 as Small otherwise panic("out of range")
	let s20 = try w20 as Small otherwise panic("out of range")
	let s21 = try w21 as Small otherwise panic("out of range")
	let s22 = try w22 as Small otherwise panic("out of range")
	let s23 = try w23 as Small otherwise panic("out of range")
	acc = acc + s0
	acc = try acc + s1 otherwise panic("out of range")
	acc = try acc + s2 otherwise panic("out of range")
	acc = try acc + s3 otherwise panic("out of range")
	acc = try acc + s4 otherwise panic("out of range")
	acc = try acc + s5 otherwise panic("out of range")
	acc = try acc + s6 otherwise panic("out of range")
	acc = try acc + s7 otherwise panic("out of range")
	acc = try acc + s8 otherwise panic("out of range")
	acc = try acc + s9 otherwise panic("out of range")
	acc = try acc + s10 otherwise panic("out of range")
	acc = try acc + s11 otherwise panic("out of range")
	acc = try acc + s12 otherwise panic("out of range")
	acc = try acc + s13 otherwise panic("out of range")
	acc = try acc + s14 otherwise panic("out of range")
	acc = try acc + s15 otherwise panic("out of range")
	acc = try acc + s16 otherwise panic("out of range")
	acc = try acc + s17 otherwise panic("out of range")
	acc = try acc + s18 otherwise panic("out of range")
	acc = try acc + s19 otherwise panic("out of range")
	acc = try acc + s20 otherwise panic("out of range")
	acc = try acc + s21 otherwise panic("out of range")
	acc = try acc + s22 otherwise panic("out of range")
	acc = try acc + s23 otherwise panic("out of range")
	if acc == 300 'summed'
		return 24
	end 'summed'
	return 1
end 'main'
```
```exitcode
24
```

### Many guarded field stores of SIMULTANEOUSLY LIVE values

The same pressure through the FIELD STORE door rather than the `as` cast: 24 distinct call results,
all live until their stores. Both doors reach the same guard emitter, and both must stay clear of the
register file.

<!-- test: many-live-guarded-field-stores -->
```maxon
typealias Small = int(0 to 1000)

typealias Wide = int(0 to 100000)

type Box
	export var f0 = 1 as Small
	export var f1 = 1 as Small
	export var f2 = 1 as Small
	export var f3 = 1 as Small
	export var f4 = 1 as Small
	export var f5 = 1 as Small
	export var f6 = 1 as Small
	export var f7 = 1 as Small
	export var f8 = 1 as Small
	export var f9 = 1 as Small
	export var f10 = 1 as Small
	export var f11 = 1 as Small
	export var f12 = 1 as Small
	export var f13 = 1 as Small
	export var f14 = 1 as Small
	export var f15 = 1 as Small
	export var f16 = 1 as Small
	export var f17 = 1 as Small
	export var f18 = 1 as Small
	export var f19 = 1 as Small
	export var f20 = 1 as Small
	export var f21 = 1 as Small
	export var f22 = 1 as Small
	export var f23 = 1 as Small

	static function make() returns Box
		return Self{}
	end 'make'
end 'Box'

function widen(n Wide) returns Wide
	return try n + 1 otherwise panic("out of range")
end 'widen'

function main() returns ExitCode
	var b = Box.make()
	let v0 = widen(0)
	let v1 = widen(1)
	let v2 = widen(2)
	let v3 = widen(3)
	let v4 = widen(4)
	let v5 = widen(5)
	let v6 = widen(6)
	let v7 = widen(7)
	let v8 = widen(8)
	let v9 = widen(9)
	let v10 = widen(10)
	let v11 = widen(11)
	let v12 = widen(12)
	let v13 = widen(13)
	let v14 = widen(14)
	let v15 = widen(15)
	let v16 = widen(16)
	let v17 = widen(17)
	let v18 = widen(18)
	let v19 = widen(19)
	let v20 = widen(20)
	let v21 = widen(21)
	let v22 = widen(22)
	let v23 = widen(23)
	b.f0 = try v0 as Small otherwise panic("out of range")
	b.f1 = try v1 as Small otherwise panic("out of range")
	b.f2 = try v2 as Small otherwise panic("out of range")
	b.f3 = try v3 as Small otherwise panic("out of range")
	b.f4 = try v4 as Small otherwise panic("out of range")
	b.f5 = try v5 as Small otherwise panic("out of range")
	b.f6 = try v6 as Small otherwise panic("out of range")
	b.f7 = try v7 as Small otherwise panic("out of range")
	b.f8 = try v8 as Small otherwise panic("out of range")
	b.f9 = try v9 as Small otherwise panic("out of range")
	b.f10 = try v10 as Small otherwise panic("out of range")
	b.f11 = try v11 as Small otherwise panic("out of range")
	b.f12 = try v12 as Small otherwise panic("out of range")
	b.f13 = try v13 as Small otherwise panic("out of range")
	b.f14 = try v14 as Small otherwise panic("out of range")
	b.f15 = try v15 as Small otherwise panic("out of range")
	b.f16 = try v16 as Small otherwise panic("out of range")
	b.f17 = try v17 as Small otherwise panic("out of range")
	b.f18 = try v18 as Small otherwise panic("out of range")
	b.f19 = try v19 as Small otherwise panic("out of range")
	b.f20 = try v20 as Small otherwise panic("out of range")
	b.f21 = try v21 as Small otherwise panic("out of range")
	b.f22 = try v22 as Small otherwise panic("out of range")
	b.f23 = try v23 as Small otherwise panic("out of range")
	return try b.f23 as ExitCode otherwise panic("b.f23 is not an exit code")
end 'main'
```
```exitcode
24
```

### A closure body's cast belongs to the CLOSURE, not to the function that wrote it

A cast written in a closure's body is checked in the closure, against the closure's own values, and not against those of the function around it. Two things go wrong if it is not:

- **A correct program fails.** Here every value is in range — `605 - 600 = 5` — and the enclosing `j` is 600; a check that read the enclosing function's `j` in place of the closure's would fail a cast whose value is in range.
- **An out-of-range closure cast goes unchecked**, because the check that should be in the closure is somewhere else.

<!-- test: closure-body-site-guards-the-closures-own-value -->
```maxon
typealias Small = int(0 to 10)

typealias Wide = int(0 to 100000)

typealias Fn1 = function(Wide) returns Wide

function apply(f Fn1, x Wide) returns Wide
	return f(x)
end 'apply'

function pad(a Wide, b Wide, c Wide) returns Wide
	return try a + b + c otherwise panic("out of range")
end 'pad'

function main() returns ExitCode
	let j = pad(100, b: 200, c: 300)
	return try apply(function(n Wide) gives try (n - j) as Small otherwise panic("out of range"), x: 605) as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
5
```

<!-- test: a-cast-in-a-closure-body-fails-inside-the-closure -->
The cast belongs to the closure's body, so it is the closure that takes the `otherwise` for 606, and the caller receives the closure's answer.
```maxon
typealias Small = int(0 to 10)

typealias Wide = int(0 to 100000)

typealias Fn1 = function(Wide) returns Wide

function apply(f Fn1, x Wide) returns Wide
	return f(x)
end 'apply'

function main() returns ExitCode
	let answer = apply(function(n Wide) gives try (n + 1) as Small otherwise 7, x: 605)
	print("{answer}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

### Many `return` sites in ONE function

A ranged return type is declared once, and a body may `return` through it from as many places as it has branches, so each site is judged on its own: by the condition it sits under and by the value it returns.

⭐ **A refusal names the line of the `return` it is for.** The cases below that are refused pin the line of each site, and the one that is not refused pins that every site was proven.

#### Six `return` sites, every value in range

The control: six sites, six distinct unfoldable values, each selected in turn. `pick(n)` returns `n + 1` for n = 0, `n + 2` for n = 1, and so on through `n + 6` for anything past 4, so the sum is 1 + 3 + 5 + 7 + 9 + 15 = 40. Six admissible values produce six clean returns.

<!-- test: many-guarded-return-sites-in-range -->
```maxon
typealias Small = int(0 to 100)

typealias Wide = int(0 to 100000)

function pick(n Wide) returns Small
	if n == 0 'a'
		return n + 1
	end 'a'
	if n == 1 'b'
		return n + 2
	end 'b'
	if n == 2 'c'
		return n + 3
	end 'c'
	if n == 3 'd'
		return n + 4
	end 'd'
	if n == 4 'e'
		return n + 5
	end 'e'
	return try n + 6 otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	var acc = 0 as Small
	acc = acc + pick(0)
	acc = try acc + pick(1) otherwise panic("out of range")
	acc = try acc + pick(2) otherwise panic("out of range")
	acc = try acc + pick(3) otherwise panic("out of range")
	acc = try acc + pick(4) otherwise panic("out of range")
	acc = try acc + pick(9) otherwise panic("out of range")
	return acc as ExitCode
end 'main'
```
```exitcode
40
```

#### The FOURTH site is the one refused, after three sites that are proven

<!-- test: error.a-product-returned-after-three-proven-returns-is-refused -->
Four `return`s in one function: the three that return `n + 1`, `n + 2` and `n + 3` under the conditions `n == 0`, `n == 1` and `n == 2` are proven by those conditions, so only the last, `n * 60`, is refused where it is written (`E3057`).
```maxon
typealias Small = int(0 to 100)

typealias Wide = int(0 to 100000)

function pick(n Wide) returns Small
	if n == 0 'a'
		return n + 1
	end 'a'
	if n == 1 'b'
		return n + 2
	end 'b'
	if n == 2 'c'
		return n + 3
	end 'c'
	return n * 60
end 'pick'

function main() returns ExitCode
	print("a={pick(0)}\n")
	print("b={pick(1)}\n")
	print("c={pick(2)}\n")
	print("d={pick(9)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:16:11: the result of '*' may be above the maximum of Small, 100; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

#### THE SAME VALUE returned from three places is three sites, each judged on its own

<!-- test: error.the-same-value-returned-from-two-places-is-refused-at-each -->
`n` is returned from three places. After the two `if`s that return it only `n <= 100` is left, so the last `return` is proven; the other two sit under conditions (`n > 1000`, `n > 100`) that do not put `n` inside `Small`, and each is refused where it is written (`E3057`).
```maxon
typealias Small = int(0 to 100)

typealias Wide = int(0 to 100000)

function pick(n Wide) returns Small
	if n > 1000 'high'
		return n
	end 'high'
	if n > 100 'mid'
		return n
	end 'mid'
	return n
end 'pick'

function main() returns ExitCode
	print("low={pick(7)}\n")
	print("mid={pick(200)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:8:10: the value may not fit Small (0 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: <fragment>:11:10: the value may not fit Small (0 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

#### The last of those three sites, against a range with a floor

<!-- test: error.each-of-three-returns-of-one-value-is-refused-where-it-is-written -->
The same three returns of `n` against `Narrow` (10 to 100): the last one is no longer proven, because `n <= 100` leaves room below 10, so all three are refused, each at its own line (`E3057`).
```maxon
typealias Narrow = int(10 to 100)

typealias Wide = int(0 to 100000)

function pick(n Wide) returns Narrow
	if n > 1000 'high'
		return n
	end 'high'
	if n > 100 'mid'
		return n
	end 'mid'
	return n
end 'pick'

function main() returns ExitCode
	print("first={pick(7)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:8:10: the value may not fit Narrow (10 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: <fragment>:11:10: the value may not fit Narrow (10 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: <fragment>:13:9: the value may not fit Narrow (10 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

### Each `return` is refused at its own line, whatever order the code is built in

The two shapes below put a `return` where the order of the branches and the order of the code can differ: inside a loop, and after a cast in the same branch. Each `return` is refused at its own line, and no site speaks for another.

#### A `return` inside a LOOP BODY and the `return` after the loop

<!-- test: error.a-return-in-a-loop-and-the-return-after-it-are-each-refused -->
The `return` in the loop's body sits under `n > 100`, which does not put `n` inside `Small`, and the `return` after the loop follows no condition at all: each is refused at its own line (`E3057`), the loop's first.
```maxon
typealias Small = int(0 to 100)

typealias Wide = int(0 to 100000)

function pick(n Wide) returns Small
	var i = 0 as Count
	while i < 3 'spin'
		if n > 100 'big'
			return n
		end 'big'
		i = i + 1
	end 'spin'
	return n
end 'pick'

function main() returns ExitCode
	print("small={pick(7)}\n")
	print("big={pick(400)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:10:11: the value may not fit Small (0 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: <fragment>:14:9: the value may not fit Small (0 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

#### A `return` that follows a cast in the same branch

<!-- test: error.a-return-after-a-cast-in-the-same-branch-is-refused -->
A `return` that follows a cast in the same branch is refused on its own terms: the cast carries its own `try`, and the `return n` under `n > 100` and the one under `n > 1000` are each refused at their own line (`E3057`).
```maxon
typealias Small = int(0 to 100)

typealias Wide = int(0 to 100000)

function pick(n Wide, m Wide) returns Small
	if n > 1000 'high'
		return n
	end 'high'
	if n > 100 'mid'
		let c = try m as Small otherwise panic("out of range")
		print("c={c}\n")
		return n
	end 'mid'
	return n
end 'pick'

function main() returns ExitCode
	print("low={pick(7, m: 5)}\n")
	print("mid={pick(200, m: 5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:8:10: the value may not fit Small (0 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: <fragment>:13:10: the value may not fit Small (0 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

## A RANGED ALIAS'S TYPE IDENTITY IS ITS DECLARATION, NOT ITS RANGE

⭐⭐ **TWO RANGED ALIASES OVER ONE RANGE ARE TWO TYPES, SO THEIR GENERIC INSTANCES ARE TWO INSTANCES.**
`typealias DenseInt = int(0 to u64.max)` and `typealias RegCount = int(0 to u64.max)` are two declarations,
so `Array with DenseInt` and `Array with RegCount` name two types. Two aliases over DIFFERENT ranges are two
types for the same reason: the element alias's declaration decides, and the range never enters into it.

<!-- test: error.two-aliases-over-one-range-are-two-instances -->
Two ranged aliases over one range are two element types, so the containers over them are two instances: a
value built through one alias does not reach a parameter declared with the other.
```maxon
typealias DenseInt = int(0 to u64.max)

typealias RegCount = int(0 to u64.max)

typealias DenseColumn = Array with DenseInt

typealias RegCountColumn = Array with RegCount

function widthOf(c RegCountColumn) returns DenseInt
	return c.count()
end 'widthOf'

function main() returns ExitCode
	var d = DenseColumn.create(0)
	d.push(7)
	d.push(9)
	let w = widthOf(d)
	print("width={w}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.two-aliases-over-one-range-are-two-instances.maxon:18:10: argument type mismatch for 'c': expected 'RegCountColumn', got 'DenseColumn'
```

<!-- test: error.two-aliases-over-different-ranges-are-still-two-types -->
The same refusal when the two ranges differ as well: the element alias's NAME decides, and the range never
enters into it.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 63)

typealias WideColumn = Array with Wide

typealias NarrowColumn = Array with Narrow

function takesNarrow(c NarrowColumn) returns Wide
	return c.count()
end 'takesNarrow'

function main() returns ExitCode
	var w = WideColumn.create(0)
	w.push(7)
	return takesNarrow(w) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.two-aliases-over-different-ranges-are-still-two-types.maxon:17:9: argument type mismatch for 'c': expected 'NarrowColumn', got 'WideColumn'
```

<!-- test: error.a-diagnostic-names-the-alias-the-site-wrote -->
### A diagnostic names the alias the SITE wrote, not the first one declared
`WideCol` and `OtherCol` are declared over one range, in that order; the value was built through `OtherCol`,
and the diagnostic says so. The value is read back through a `var`, deliberately: a case that passed the
factory result straight into the call would not say whether the name survives a binding, and the binding is
the shape a real program writes.
```maxon
typealias Wide = int(0 to u64.max)

typealias Other = int(0 to u64.max)

typealias WideCol = Array with Wide

typealias OtherCol = Array with Other

typealias Narrow = int(0 to 63)

typealias NarrowCol = Array with Narrow

function widthOf(c WideCol) returns ExitCode
	return try c.count() as ExitCode otherwise panic("out of range")
end 'widthOf'

function takesNarrow(c NarrowCol) returns ExitCode
	return try c.count() as ExitCode otherwise panic("out of range")
end 'takesNarrow'

function main() returns ExitCode
	var w = WideCol.create(0)
	w.push(1)
	let a = widthOf(w)
	var o = OtherCol.create(0)
	o.push(2)
	return takesNarrow(o) + a
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.a-diagnostic-names-the-alias-the-site-wrote.maxon:28:9: argument type mismatch for 'c': expected 'NarrowCol', got 'OtherCol'
```

<!-- test: error.a-call-results-type-is-named-by-its-callees-returns-clause -->
### A CALL RESULT is named by the alias its callee's `returns` clause wrote
⭐⭐ **THE OTHER HALF OF THE PROVENANCE.** The case above builds its value through a factory; this one
arrives from a plain call, and its only spelling is the one the CALLEE's `returns` clause wrote, so the
diagnostic names `OtherCol`.

⚠ `returns Array with Integer` writes no alias and is left EMPTY rather than being stamped with the base name —
`Array` names no instance, and a value stamped with it would file a per-instance question under a name no
per-instance registry answers.
```maxon
typealias Wide = int(0 to u64.max)

typealias Other = int(0 to u64.max)

typealias WideCol = Array with Wide

typealias OtherCol = Array with Other

typealias Narrow = int(0 to 63)

typealias NarrowCol = Array with Narrow

function makeOther() returns OtherCol
	return OtherCol.create(0)
end 'makeOther'

function widthOf(c WideCol) returns ExitCode
	return try c.count() as ExitCode otherwise panic("out of range")
end 'widthOf'

function takesNarrow(c NarrowCol) returns ExitCode
	return try c.count() as ExitCode otherwise panic("out of range")
end 'takesNarrow'

function main() returns ExitCode
	let w = widthOf(WideCol.create(0))
	return takesNarrow(makeOther()) + w
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.a-call-results-type-is-named-by-its-callees-returns-clause.maxon:28:9: argument type mismatch for 'c': expected 'NarrowCol', got 'OtherCol'
```

## A bare `int`/`float` is not a type — the ranged-typealias rule at every position

`int` and `float` name a DOMAIN and no RANGE, and every reader in this language asks a ranged alias for
its bounds. So the keyword is legal in exactly one place — the RHS of a `typealias` — and every other
type position must name a declared alias. `bool` and `cstring` are exempt: they are already constrained
types with nothing to range.

`docs/LANGUAGE_REFERENCE.md` states this rule. What these cases pin is that it holds at **both** cast
doors — the body cast and the
top-level `let`'s, which are two different walks over two different code paths.

<!-- test: error.bare-int-parameter -->
A parameter is an ordinary type position, so the keyword is refused there and the diagnostic is anchored
on the keyword itself — the token that has to change, not the name to its left.
```maxon
function add(a int, b int) returns ExitCode
	return 0
end 'add'

function main() returns ExitCode
	return add(1, b: 2)
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.bare-int-parameter.maxon:2:16: Cannot use bare 'int' as a type. Define a typealias with range constraints, e.g., typealias MyInt = int(0 to 100)
```

<!-- test: error.bare-float-return -->
The float half, which carries its own example range (`float(0.0 to 1.0)`) rather than the int's.
```maxon
function half() returns float
	return 0.5
end 'half'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.bare-float-return.maxon:2:25: Cannot use bare 'float' as a type. Define a typealias with range constraints, e.g., typealias MyFloat = float(0.0 to 1.0)
```

<!-- test: error.bare-int-struct-field -->
A struct field is the third spelling of a declared type, and it takes the same refusal. (`var x as int`
is the FIELD form; a local is always `let x = expr` and has no annotation to refuse.)
```maxon
type Holder
	export var v as int
end 'Holder'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.bare-int-struct-field.maxon:3:18: Cannot use bare 'int' as a type. Define a typealias with range constraints, e.g., typealias MyInt = int(0 to 100)
```

<!-- test: error.cast-to-bare-int -->
A CAST TARGET gets its own sentence, because the rewrite it needs is shaped differently: a declaration
site is told to declare an alias, a cast site is shown the cast that would work.
```maxon
typealias Score = int(0 to 100)

function main() returns ExitCode
	let s = 5 as Score
	let n = s as int
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.cast-to-bare-int.maxon:6:15: Cannot cast to bare 'int'. Define a typealias with range constraints, e.g., 'value as MyInt' where 'typealias MyInt = int(0 to 100)'
```

<!-- test: error.top-level-const-cast-to-bare-int -->
⭐ **THE SECOND CAST DOOR.** A top-level `let`'s initializer is folded during the declaration sweep, by the
body's expression parser. A top-level door that accepted the bare keyword as an "identity cast" would
compile this exact program and refuse the identical cast inside a function: one mistake with two verdicts,
decided by nothing but where the `let` was written. Both doors give the same sentence at the same anchor.
```maxon
let SENTINEL = 5 as int

function main() returns ExitCode
	return SENTINEL as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.top-level-const-cast-to-bare-int.maxon:2:21: Cannot cast to bare 'int'. Define a typealias with range constraints, e.g., 'value as MyInt' where 'typealias MyInt = int(0 to 100)'
```

<!-- test: the-typealias-rhs-admits-the-keyword -->
⭐ **THE ONE POSITION WHERE THE BARE KEYWORD IS LEGAL IS THE WHOLE RHS — not just the ranged form.** A FUNCTION
alias's parameters and return and a TUPLE alias's elements are inside the RHS too, and all three are
accepted. `bool` stays bare everywhere. A bare `int` there is an unranged integer and no wildcard: a
function stands for the alias only when its own types fit it, so `dbl` takes and returns the full-range
`Whole`. Read this with the case below: the tuple spelling that is legal HERE is refused one position over,
which is what says the exemption is the RHS rather than the construct.
```maxon
typealias Small = int(0 to 100)

typealias Whole = int(i64.min to i64.max)

typealias IntOp = function(int) returns int

typealias Pair = (int, int)

function dbl(n Whole) returns Whole
	return try n + n otherwise panic("out of range")
end 'dbl'

function apply(f IntOp, p Pair, flag bool) returns Small
	return (try f(p.0) + p.1 otherwise panic("out of range")) if flag else 0
end 'apply'

function main() returns ExitCode
	let p = (3, 4)
	return apply(dbl, p: p, flag: true)
end 'main'
```
```exitcode
10
```

<!-- test: error.a-tuple-in-a-parameter-is-not-an-rhs -->
The negative half of the pair above, and the reason the exemption had to be stated as a POSITION rather
than as a construct: the identical `(int, int)` that a `typealias` RHS accepts is refused in a parameter,
because a parameter is not an RHS.
```maxon
typealias Small = int(0 to 100)

function first(t (int, int)) returns Small
	return t.0
end 'first'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/ranged-typealias/error.a-tuple-in-a-parameter-is-not-an-rhs.maxon:4:19: Cannot use bare 'int' as a type. Define a typealias with range constraints, e.g., typealias MyInt = int(0 to 100)
```

<!-- test: sizeof-admits-the-keyword -->
`sizeof` asks about a REPRESENTATION, not about a value's domain, so there is no range for an alias to
carry and the keyword is admitted. 8 + 8 = 16.
```maxon
function main() returns ExitCode
	return (sizeof(int) + sizeof(float)) as ExitCode
end 'main'
```
```exitcode
16
```
