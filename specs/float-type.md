---
feature: float-type
status: stable
keywords: [float, floating-point, double, f64]
category: types
---

# Float Type

## Documentation

The `float` type stores 64-bit double-precision floating-point numbers.

### Syntax

```maxon
let pi = 3.14159 as FullRangeFloat

let ratio = 2.5
```
Float literals must include a decimal point:
- Valid: `3.14`, `2.0`, `0.5`
- Invalid: `3` (this is an int)

### Example

```maxon
typealias Radius = float(f64.min to f64.max)

function circleArea(radius Radius) returns Radius
	return 3.14159 * radius * radius
end 'circleArea'

function main() returns ExitCode
	let area = circleArea(5.0)
	return try trunc(area) as ExitCode otherwise panic("out of range") // Returns 78
end 'main'
```
```exitcode
78
```


## Tests

<!-- test: basic-float -->
```maxon
function main() returns ExitCode
	let x = 3.14
	let y = 2.0
	let z = x + y
	let result = trunc(z)
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```


<!-- test: float-comparison -->
```maxon
function main() returns ExitCode
	let x = 3.5
	let y = 2.1
	if x > y 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```


<!-- test: float-arithmetic -->
```maxon
function main() returns ExitCode
	let a = 10.0
	let b = 3.0
	let result = a / b
	return try trunc(result) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```


<!-- test: float-promotion -->
```maxon
function main() returns ExitCode
	let x = 5
	let y = 2.0
	let result = x + y
	return try trunc(result) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```


<!-- test: float-phi-loop-carried -->
A float ACCUMULATOR — the commonest float idiom there is. The loop header takes a phi whose
value is a float, so the phi's own register class must be XMM. Every other float test in this
suite keeps its floats in straight-line code, where no phi is minted at all.
```maxon
function main() returns ExitCode
	var f = 0.0 as FullRangeFloat
	var i = 0 as Count
	while i < 4 'loop'
		f = f + 2.5
		i = i + 1
	end 'loop'
	return try trunc(f) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```


<!-- test: float-phi-through-branch -->
An if-merge phi carrying a float, guarded by an INT compare. The int guard is the point: it
isolates the phi's class from the float-compare lowering, so a failure here can only be the
phi. `float-compare-branch.md` puts a phi on a float compare's edges, but the value it carries
is an `int` — so a float-TYPED phi was covered by nothing.
```maxon
function work(a Integer) returns Integer
	var f = a as FullRangeFloat + 0.0
	if a > 5 'gt'
		f = f + 1.5
	end 'gt'
	return try trunc(f) otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	return try work(19) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
20
```


<!-- test: float-phi-both-arms -->
Both arms assign the float, so the merge phi has two real incoming values rather than one
incoming plus the fall-through definition.
```maxon
function work(a Integer) returns Integer
	var f = a as FullRangeFloat + 0.0
	if a > 100 'big'
		f = f * 2.0
	end 'big' else 'small'
		f = f - 4.5
	end 'small'
	return try trunc(f) otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	return try work(19) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
14
```


<!-- test: float-return-from-function -->
```maxon
typealias Float = float(f64.min to f64.max)

function computePi() returns Float
	return 3.14
end 'computePi'

function main() returns ExitCode
	let x = computePi()
	let result = try trunc(x) otherwise panic("out of range")
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```


<!-- test: float-struct-field -->
⭐ **A STRUCT FIELD DECLARED `float`** — stored at construction, overwritten by a write, and read back
into an arithmetic expression. Nothing in this suite had a float FIELD before, which is exactly why
the field doors were the last place an int reached an f64 slot unconverted: every float test kept its
floats in locals, parameters and returns.
```maxon
type Particle
	export var mass as Real
	export var velocity as Real

	static function make(mass Real, velocity Real) returns Self
		return Self{mass: mass, velocity: velocity}
	end 'make'

	function momentum() returns Real
		return self.mass * self.velocity
	end 'momentum'
end 'Particle'

function main() returns ExitCode
	var p = Particle.make(2.5, velocity: 4.0)
	p.velocity = 6.0
	return try trunc(p.momentum()) as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
15
```


<!-- test: float-alias-struct-field -->
The same struct with its fields declared through a ranged FLOAT typealias. It is not a spelling
variant: a `float(low to high)` alias reaches a field as a bare NAME, and a name is the one form the
whole-program declaration sweep cannot resolve — it is handed the index it is still building. Read as
an ordinary `named` type the alias is an INTEGER, so this exact program was `E3009: cannot implicitly
convert 'float' to 'int'` on the perfectly legal `Self{mass: 2.5}`.
```maxon

typealias Weight = float(f64.min to f64.max)

type Particle
	export var mass as Weight
	export var velocity as Weight

	static function make(mass Weight, velocity Weight) returns Self
		return Self{mass: mass, velocity: velocity}
	end 'make'

	function momentum() returns Weight
		return self.mass * self.velocity
	end 'momentum'
end 'Particle'

function main() returns ExitCode
	var p = Particle.make(2.5, velocity: 4.0)
	p.velocity = 6.0
	return try trunc(p.momentum()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
15
```


<!-- test: float-alias-struct-field-int-default -->
The two halves of that alias meeting each other: the field's type resolves to `float`, so its
DECLARED DEFAULT — recorded by the same sweep, against the same unresolved name — must be widened to
the f64 bit pattern before it fills the slot. Fixing the field's TYPE alone turns this program from a
clean rejection into a silent 1.5e-323.

⭐ **THIS IS THE CASE WHOSE ANSWER IS DECIDED BY THE RECORDED LITERAL'S TAG**, and its pair below is
what proves the decision is self-supporting: the two defaults differ ONLY in the tag, and each must
reach the slot as `3.0` and `2.5` respectively. Break the tag and exactly one of them goes wrong.
```maxon

typealias Weight = float(f64.min to f64.max)

type Particle
	export var mass = 3 as Weight

	static function make() returns Self
		return Self{}
	end 'make'
end 'Particle'

function main() returns ExitCode
	let p = Particle.make()
	if p.mass == 3.0 'exact'
		return try trunc(p.mass * 14.0) as ExitCode otherwise panic("out of range")
	end 'exact'
	return 7
end 'main'
```
```exitcode
42
```


<!-- test: float-alias-struct-field-float-default -->
The pair: a FLOAT literal default through the same alias, which must NOT be widened a second time, nor
refused with a false `E3009: cannot implicitly convert 'float' to 'int'` — a lossy-conversion rejection of a
float meeting a float. The declaration sweep reads an unresolved alias NAME as an integer, so the
verdict waits for the whole-program index; the widening decision is a separate question the
recorded tag answers, so neither half stands on the other.
```maxon

typealias Weight = float(f64.min to f64.max)

type Particle
	export var mass = 2.5 as Weight

	static function make() returns Self
		return Self{}
	end 'make'
end 'Particle'

function main() returns ExitCode
	let p = Particle.make()
	if p.mass == 2.5 'exact'
		return try trunc(p.mass * 8.0) as ExitCode otherwise panic("out of range")
	end 'exact'
	return 7
end 'main'
```
```exitcode
20
```


<!-- test: float-alias-struct-field-zero-defaults -->
`= 0` and `= 0.0` are the one pair the payload CANNOT tell apart — zero is the single fixed point of
the int→f64 bit conversion — so they are the sharpest statement of why the literal's tag is recorded
rather than inferred. Both must reach the slot as `0.0`.
```maxon

typealias Weight = float(f64.min to f64.max)

type Particle
	export var mass = 0 as Weight
	export var vel = 0.0 as Weight

	static function make() returns Self
		return Self{}
	end 'make'
end 'Particle'

function main() returns ExitCode
	let p = Particle.make()
	if p.mass == 0.0 'zeroMass'
		if p.vel == 0.0 'zeroVel'
			return try trunc((p.mass + p.vel + 4.2) * 10.0) as ExitCode otherwise panic("out of range")
		end 'zeroVel'
	end 'zeroMass'
	return 7
end 'main'
```
```exitcode
42
```


<!-- test: float-print-negative-and-repeat -->
```maxon
function main() returns ExitCode
	let a = 3.14159
	let b = 2.71828
	// Print `a` twice so its value must survive across the first print's
	// mrt_f64_to_string call, then print a negative and a zero. Regression for
	// an x64 SSA-destruction bug: an f64 compare lowers to a two-conditional-jump
	// else edge (`jp` + `jae`), and only one jump was routed through the phi-copy
	// trampoline. The other bypassed the copy that zeroed mrt_f64_to_string's
	// is_negative flag, so on the second call a positive value was formatted as
	// negative (a stray '-' plus a runaway digit loop that spewed megabytes).
	print("{a}\n")
	print("{a}\n")
	print("{b}\n")
	print("{a + b}\n")
	print("{-a}\n")
	print("{0.0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3.14159
3.14159
2.71828
5.85987
-3.14159
0.0
```

<!-- test: float.panic-in-a-float-returning-function -->
**THE CONSTRUCT `float.fromString` IS BUILT ON, PINNED IN USER CODE.** `stdlib/Builtins.maxon`'s
`__float_fromString` divides under `try (digit / fracDiv) otherwise panic(…)`, so `parsable.float-fromstring`
reaches a `panic()` inside a FLOAT-returning function.

A diverging `panic()` still owes its block a terminator, and `Parser.emitDeadReturn` emits a `ret` whose
value is dead. Its BITS are dead; its REGISTER FILE is not — `ret` moves the value into the return register,
which is XMM0 here, so an integer zero would be a register-to-register move from rax to xmm0 across register
files. `LowerMaxonToStd`'s `emitZeroConstOfReturnType` states this rule for the THROW edge, and the
parser's dead return reads the same fact (through `floatResolvedTag`, so a `returns FullRangeFloat` ranged
alias is XMM-classed too).

⚠ **IT NEEDS NO `try` AND NO `Parsable` — THE REPRODUCER IS BELOW, AND THAT IS WHY IT LIVES HERE.** It
reaches the compiler through `float.fromString` only because `stdlib/Builtins.maxon` happens to write
that shape; the property is a float function's DEAD RETURN, which every `panic()` in one emits.
```maxon
function scaled(x Real) returns Real
	if x < 0.0 'negative'
		panic("scaled: negative input")
	end 'negative'
	return x * 2.0
end 'scaled'

function main() returns ExitCode
	return try trunc(scaled(21.0)) as ExitCode otherwise panic("out of range")
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
42
```

<!-- test: error.a-float-alias-local-does-not-pass-as-another-alias -->
A float alias is nominal: a local of one alias does not pass where another is expected.
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias Weight = float(0.0 to 1.0)

function show(w Weight)
	print("{w}\n")
end 'show'

function main() returns ExitCode
	let half = 0.5 as Ratio
	show(half)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float-type/error.a-float-alias-local-does-not-pass-as-another-alias.maxon:12:2: argument type mismatch for 'w': expected 'Weight', got 'Ratio'
```

<!-- test: error.a-float-alias-parameter-does-not-pass-as-another-alias -->
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias Weight = float(0.0 to 1.0)

function show(w Weight)
	print("{w}\n")
end 'show'

function relay(r Ratio)
	show(r)
end 'relay'

function main() returns ExitCode
	relay(0.5)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float-type/error.a-float-alias-parameter-does-not-pass-as-another-alias.maxon:11:2: argument type mismatch for 'w': expected 'Weight', got 'Ratio'
```

<!-- test: error.a-float-alias-field-does-not-pass-as-another-alias -->
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias Weight = float(0.0 to 1.0)

type Mix
	export var share = 0.5 as Ratio

	static function create() returns Self
		return Self{}
	end 'create'
end 'Mix'

function show(w Weight)
	print("{w}\n")
end 'show'

function main() returns ExitCode
	let m = Mix.create()
	show(m.share)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float-type/error.a-float-alias-field-does-not-pass-as-another-alias.maxon:20:2: argument type mismatch for 'w': expected 'Weight', got 'Ratio'
```

<!-- test: error.a-float-alias-mutated-parameter-does-not-pass-as-another-alias -->
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias Weight = float(0.0 to 1.0)

function show(w Weight)
	print("{w}\n")
end 'show'

function settle(mutates r Ratio)
	r = 0.25
	show(r)
end 'settle'

function main() returns ExitCode
	var level = 0.5 as Ratio
	settle(level)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float-type/error.a-float-alias-mutated-parameter-does-not-pass-as-another-alias.maxon:12:2: argument type mismatch for 'w': expected 'Weight', got 'Ratio'
```

<!-- test: error.a-captured-float-alias-does-not-pass-as-another-alias -->
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias Weight = float(0.0 to 1.0)

function describe(w Weight) returns String
	return "{w}"
end 'describe'

function main() returns ExitCode
	let half = 0.5 as Ratio
	let later = function() gives describe(half)
	print("{later()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float-type/error.a-captured-float-alias-does-not-pass-as-another-alias.maxon:12:31: argument type mismatch for 'w': expected 'Weight', got 'Ratio'
```

<!-- test: error.a-float-alias-array-element-does-not-pass-as-another-alias -->
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias Weight = float(0.0 to 1.0)

typealias RatioArray = Array with Ratio

function show(w Weight)
	print("{w}\n")
end 'show'

function main() returns ExitCode
	var rs = RatioArray.create(0)
	rs.push(0.5)
	let first = try rs.get(0) otherwise return 1
	show(first)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float-type/error.a-float-alias-array-element-does-not-pass-as-another-alias.maxon:16:2: argument type mismatch for 'w': expected 'Weight', got 'Ratio'
```

<!-- test: unsigned-values-convert-to-float-at-runtime -->
A runtime value of an unsigned range converts to float as its unsigned value, rounding to nearest even.
```maxon
typealias Wide = int(0 to u64.max)

typealias Real = float(f64.min to f64.max)

function widen(w Wide) returns Real
	return w as Real
end 'widen'

function main() returns ExitCode
	if widen(u64.max) != 18446744073709551616.0 'top'
		return 1
	end 'top'
	if widen(9223372036854776832) != 9223372036854775808.0 'tieToEven'
		return 2
	end 'tieToEven'
	if widen(9223372036854776833) != 9223372036854777856.0 'pastTheTie'
		return 3
	end 'pastTheTie'
	if widen(5) != 5.0 'small'
		return 4
	end 'small'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-unsigned-literal-argument-to-a-float-parameter-stays-positive -->
A literal above `i64.max` handed to a float parameter converts as the unsigned value it is.
```maxon
typealias Real = float(f64.min to f64.max)

function positive(r Real) returns bool
	return r > 0.0
end 'positive'

function main() returns ExitCode
	if positive(9223372036854775808) 'p'
		return 7
	end 'p'
	return 3
end 'main'
```
```exitcode
7
```

<!-- test: a-float-array-read-is-range-known -->
An element read from a `let` float array carries the interval of the elements written, and fits a float alias that admits the whole interval.
```maxon
typealias Unit = float(0.0 to 1.0)

function take(v Unit) returns Unit
	return v
end 'take'

function main() returns ExitCode
	let xs = [0.25, 0.75]
	let r = try xs.get(0) otherwise 0.5
	print("{take(try r as Unit otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0.25
```

<!-- test: error.a-float-array-read-outside-a-narrower-alias -->
A float read whose interval reaches past the alias is refused at the use, naming the extreme that does.
```maxon
typealias Unit = float(0.0 to 1.0)

function take(v Unit) returns Unit
	return v
end 'take'

function main() returns ExitCode
	let xs = [0.25, 2.5]
	let r = try xs.get(0) otherwise 0.5
	let s = take(r)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:10: argument type mismatch for 'v': expected 'Unit', got 'FullRangeFloat' — 'Unit' does not hold every value of 'FullRangeFloat': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
```

<!-- test: a-for-in-over-a-float-array-is-range-known -->
The element a `for … in` binds over a `let` float array carries the array's interval, and float arithmetic over it carries a computed one.
```maxon
typealias Span = float(0.0 to 10.0)

function take(v Span) returns Span
	return v
end 'take'

function main() returns ExitCode
	let xs = [1.5, 2.5]
	for x in xs 'each'
		print("{take(try (x * 2.0) as Span otherwise panic("out of range"))}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3.0
5.0
```

<!-- test: a-literal-counter-times-a-float-is-range-known -->
A both-literal counter promoted to float carries its range, so `i * 2.0` fits an alias that admits `[2.0, 6.0]`.
```maxon
typealias Span = float(0.0 to 10.0)

function take(v Span) returns Span
	return v
end 'take'

function main() returns ExitCode
	for i in 1 upto 4 'each'
		print("{take(try (i * 2.0) as Span otherwise panic("out of range"))}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2.0
4.0
6.0
```

<!-- test: error.a-literal-counter-times-a-float-outside-an-alias -->
The same counter times 4.0 reaches 12.0, which the alias refuses at compile time.
```maxon
typealias Span = float(0.0 to 10.0)

function take(v Span) returns Span
	return v
end 'take'

function main() returns ExitCode
	for i in 1 upto 4 'each'
		print("{take(i * 4.0)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:11: argument type mismatch for 'v': expected 'Span', got 'FullRangeFloat' — 'Span' does not hold every value of 'FullRangeFloat': cast it with 'as Span', which fails or converts a value outside 'Span', or give it a type that 'Span' holds
```

<!-- test: a-float-merge-of-literals-is-range-known -->
A ternary of two float literals joins their values, so the result fits an alias that admits both.
```maxon
typealias Unit = float(0.0 to 1.0)

function take(v Unit) returns Unit
	return v
end 'take'

function main() returns ExitCode
	let flag = 3 > 2
	let r = 0.25 if flag else 0.75
	print("{take(r)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0.25
```

<!-- test: error.a-try-over-a-float-merge-of-literals-that-an-alias-holds-covers-nothing -->
The range of a merge of float literals is known, so a cast of it to an alias that holds it cannot fail.
```maxon
typealias Unit = float(0.0 to 1.0)

function main() returns ExitCode
	let flag = 3 > 2
	let r = 0.25 if flag else 0.75
	let u = try r as Unit otherwise panic("out of range")
	print("{u}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: <fragment>:7:10: 'r as Unit' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: a-float-quotient-by-an-interval-holding-zero-is-unknown -->
A divisor whose interval holds zero leaves the quotient with no known range, so it wears the full-range float alias and a narrower slot refuses it.
```maxon
typealias Unit = float(0.0 to 1.0)

function take(v Unit) returns Unit
	return v
end 'take'

function main() returns ExitCode
	let ds = [0.0, 1.0]
	let d = try ds.get(1) otherwise 1.0
	let q = try (1.0 / d) otherwise 0.5
	let s = take(q)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:10: argument type mismatch for 'v': expected 'Unit', got 'FullRangeFloat' — 'Unit' does not hold every value of 'FullRangeFloat': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
```

<!-- test: a-float-interval-flows-through-arithmetic -->
Float arithmetic over range-known operands computes an interval, so every result below fits an alias that admits it.
```maxon
typealias Span = float(0.0 to 10.0)

function take(v Span) returns Span
	return v
end 'take'

function main() returns ExitCode
	let xs = [1.5, 2.5]
	let r = try xs.get(0) otherwise 2.0
	let q = (4.5 / r)
	print("{take(try (r + r) as Span otherwise panic("out of range"))} {take(try (r * r) as Span otherwise panic("out of range"))} {take(try (r - 1.0) as Span otherwise panic("out of range"))} {take(try q as Span otherwise panic("out of range"))} {take(try (5.0 - r) as Span otherwise panic("out of range"))} {take(try abs(-r) as Span otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3.0 2.25 0.5 3.0 3.5 1.5
```

<!-- test: a-float-interval-flows-through-the-math-builtins -->
The rounding builtins, `sqrt`, `min` and `max` map an interval to an interval.
```maxon
typealias Span = float(0.0 to 10.0)

function take(v Span) returns Span
	return v
end 'take'

function main() returns ExitCode
	let xs = [4.0, 9.0]
	let r = try xs.get(0) otherwise 4.0
	print("{take(try sqrt(r) as Span otherwise panic("out of range"))} {take(try floor(r) as Span otherwise panic("out of range"))} {take(try ceil(r) as Span otherwise panic("out of range"))} {take(try round(r) as Span otherwise panic("out of range"))} {take(try min(r, 5.0) as Span otherwise panic("out of range"))} {take(try max(r, 6.0) as Span otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2.0 4.0 4.0 4.0 4.0 6.0
```

<!-- test: a-float-absolute-value-folds-an-interval-across-zero -->
`abs` of an interval holding zero is non-negative, so it fits an alias that the interval itself does not.
```maxon
typealias Span = float(0.0 to 10.0)

function take(v Span) returns Span
	return v
end 'take'

function main() returns ExitCode
	let xs = [-3.0, 2.0]
	let r = try xs.get(0) otherwise 0.0
	print("{take(try abs(r) as Span otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3.0
```

<!-- test: error.a-float-product-interval-reaches-past-an-alias -->
A product's interval is taken at its corners, so the largest corner is the extreme the diagnostic names.
```maxon
typealias Span = float(0.0 to 10.0)

function take(v Span) returns Span
	return v
end 'take'

function main() returns ExitCode
	let xs = [2.0, 6.0]
	let r = try xs.get(0) otherwise 3.0
	let s = take(r * r)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:10: argument type mismatch for 'v': expected 'Span', got 'FullRangeFloat' — 'Span' does not hold every value of 'FullRangeFloat': cast it with 'as Span', which fails or converts a value outside 'Span', or give it a type that 'Span' holds
```

<!-- test: error.a-float-difference-interval-reaches-below-an-alias -->
The low end of an interval is refused as well as the high end, and it is the one named when it is the one outside.
```maxon
typealias Span = float(0.0 to 10.0)

function take(v Span) returns Span
	return v
end 'take'

function main() returns ExitCode
	let xs = [2.0, 6.0]
	let r = try xs.get(0) otherwise 3.0
	let s = take(r - 4.0)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:10: argument type mismatch for 'v': expected 'Span', got 'FullRangeFloat' — 'Span' does not hold every value of 'FullRangeFloat': cast it with 'as Span', which fails or converts a value outside 'Span', or give it a type that 'Span' holds
```

<!-- test: a-float-root-of-an-interval-holding-negatives-is-unknown -->
The root of an interval that reaches below zero has no known range, so it wears the full-range float alias and a narrower slot refuses it.
```maxon
typealias Span = float(0.0 to 10.0)

function take(v Span) returns Span
	return v
end 'take'

function main() returns ExitCode
	let xs = [-1.0, 4.0]
	let r = try xs.get(1) otherwise 4.0
	let s = take(sqrt(r))
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:10: argument type mismatch for 'v': expected 'Span', got 'FullRangeFloat' — 'Span' does not hold every value of 'FullRangeFloat': cast it with 'as Span', which fails or converts a value outside 'Span', or give it a type that 'Span' holds
```

<!-- test: a-let-tuple-float-fields-are-range-known -->
A float field of a `let` tuple is the number written there, or the interval of the value written there.
```maxon
typealias Unit = float(0.0 to 1.0)

function take(v Unit) returns Unit
	return v
end 'take'

function main() returns ExitCode
	let xs = [0.25, 0.75]
	let r = try xs.get(0) otherwise 0.5
	let t = (r, 0.5)
	print("{take(try t.0 as Unit otherwise panic("out of range"))} {take(try t.1 as Unit otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0.25 0.5
```

<!-- test: error.a-let-tuple-float-field-outside-an-alias -->
A float tuple field written as a literal outside the alias is refused where it is used.
```maxon
typealias Unit = float(0.0 to 1.0)

function take(v Unit) returns Unit
	return v
end 'take'

function main() returns ExitCode
	let t = (0.25, 2.0)
	let s = take(t.1)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:10: argument type mismatch for 'v': expected 'Unit', got 'FullRangeFloat' — 'Unit' does not hold every value of 'FullRangeFloat': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
```

<!-- test: error.a-folded-float-arithmetic-outside-an-alias -->
Float arithmetic over literals folds, and the folded value is checked against the alias like a literal.
```maxon
typealias Unit = float(0.0 to 1.0)

function take(v Unit) returns Unit
	return v
end 'take'

function main() returns ExitCode
	let s = take(0.5 * 4.0)
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:10: Value 2 is outside the range of 'Unit' (float(0 to 1))
```

<!-- test: a-constant-that-a-float-alias-holds-is-cast-without-try -->
A literal, a negated one, a named constant, constant arithmetic and an integer constant that a float alias holds are cast
with no `try`, wherever a cast stands.
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias Signed = float(-1.0 to 1.0)

typealias Positive = float(0.0 to f64.max)

typealias Single = float(f32.min to f32.max)

let Half = 0.5

let Whole = 1

let Quarter = 0.25 as Ratio

let Shares = [0.125 as Ratio, Half as Ratio]

type Mix
	static let share = 0.75 as Ratio
	export var level = 0.375 as Ratio

	static function create() returns Self
		return Self{}
	end 'create'
end 'Mix'

function show(v Ratio = 0.0625 as Ratio)
	print("{v}\n")
end 'show'

function held() returns Ratio
	return 0.625 as Ratio
end 'held'

function main() returns ExitCode
	let local = 0.1
	let count = 1
	print("{0.5 as Ratio} {-0.5 as Signed} {-0.0 as Ratio} {Half as Ratio} {(Half + 0.25) as Ratio}\n")
	print("{1 as Ratio} {Whole as Ratio} {(0 + 1) as Ratio} {local as Ratio} {count as Ratio}\n")
	print("{Quarter} {Mix.share} {Mix.create().level} {held()}\n")
	for share in Shares 'top'
		print("{share} ")
	end 'top'
	for share in [0.875 as Ratio, 1.0 as Ratio] 'local'
		print("{share} ")
	end 'local'
	print("\n")
	print("{1000000.0 as Positive} {3.4028234663852886e38 as Single} {0.1 as Single}\n")
	show()
	show(0.9375 as Ratio)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0.5 -0.5 -0.0 0.5 0.75
1.0 1.0 1.0 0.1 1.0
0.25 0.75 0.375 0.625
0.125 0.5 0.875 1.0 
1000000.0 340282346638528860000000000000000000000.0 0.1
0.0625
0.9375
```

<!-- test: error.a-constant-that-a-float-alias-does-not-hold-is-refused-at-the-cast -->
The bounds are doubles: a literal above `f32.max` is outside an `f32` range though it rounds to `f32.max` as an f32. A
NaN and an infinity are outside every range but the full one.
```maxon
typealias Ratio = float(0.0 to 1.0)

typealias Positive = float(0.0 to f64.max)

typealias Single = float(f32.min to f32.max)

function main() returns ExitCode
	let above = 1.5 as Ratio
	let whole = 2 as Ratio
	let nan = (0.0 / 0.0) as Ratio
	let infinite = (1.0 / 0.0) as Positive
	let rounded = 3.4028235e38 as Single
	print("{above} {whole} {nan} {infinite} {rounded}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:18: Value 1.5 is outside the range of 'Ratio' (float(0 to 1))
error E3005: <fragment>:10:16: Value 2 is outside the range of 'Ratio' (float(0 to 1))
error E3005: <fragment>:11:24: Value 0xfff8000000000000 is outside the range of 'Ratio' (float(0 to 1))
error E3005: <fragment>:12:29: Value 0x7ff0000000000000 is outside the range of 'Positive' (float(0 to 1.7976931348623157E+308))
error E3005: <fragment>:13:29: Value 3.4028235E+38 is outside the range of 'Single' (float(-3.4028234663852886E+38 to 3.4028234663852886E+38))
```

<!-- test: error.a-try-over-a-float-constant-cast-covers-nothing -->
```maxon
typealias Ratio = float(0.0 to 1.0)

let Half = 0.5

function main() returns ExitCode
	let literal = try 0.5 as Ratio otherwise panic("out of range")
	let named = try Half as Ratio otherwise 0.0
	let whole = try 1 as Ratio otherwise return 1
	print("{literal} {named} {whole}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: <fragment>:7:16: '0.5 as Ratio' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: <fragment>:8:14: 'Half as Ratio' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: <fragment>:9:14: '1 as Ratio' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.a-value-that-is-not-a-constant-needs-try-for-a-float-alias -->
A conditional of two constants and a `var` are not constants.
```maxon
typealias Ratio = float(0.0 to 1.0)

function main() returns ExitCode
	var half = 0.5 as FullRangeFloat
	half = 0.25
	let either = (0.5 if half > 0.0 else 1.25) as Ratio
	let held = half as Ratio
	print("{either} {held}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:7:45: the value may not fit Ratio (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: <fragment>:8:18: the value may not fit Ratio (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: float-builtins-accept-an-integer-alias -->
`sqrt`, `floor`, `ceil`, `round`, `abs`, `min` and `max` take an integer alias, convert it, and answer a `FullRangeFloat`; the mixed arithmetic `count + 1.5` converts the same way.
```maxon
function echo(v FullRangeFloat) returns FullRangeFloat
	return v
end 'echo'

function main() returns ExitCode
	let n = CommandLine.args().count() + 8
	print("{echo(sqrt(n as FullRangeFloat))} {echo(floor(n as FullRangeFloat))} {echo(ceil(n as FullRangeFloat))} {echo(round(n as FullRangeFloat))} {echo(abs(n as FullRangeFloat))} {echo(min(n as FullRangeFloat, 4.5))} {echo(max(n as FullRangeFloat, 4.5))} {echo(n + 1.5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3.0 9.0 9.0 9.0 9.0 4.5 9.0 10.5
```

<!-- test: tuple-cast-keeps-nonfinite-full-range-floats -->
A tuple cast can narrow one element while another accepts every double.
```maxon
typealias Real = float(f64.min to f64.max)

typealias Input = (FullRangeFloat, Count)

typealias Output = (Real, Byte)

function convert(consumes pair Input) returns Output
	return try pair as Output otherwise (0.0, 0)
end 'convert'

function main() returns ExitCode
	let infinite = convert((1.0 / 0.0, 1))
	let unordered = convert((0.0 / 0.0, 2))
	let failed = convert((1.0 / 0.0, 256))
	print("{infinite.0} {infinite.1} {unordered.0} {unordered.1} {failed.1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
inf 1 nan 2 0
```
