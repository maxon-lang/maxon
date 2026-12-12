---
feature: implicit-type-conversion
status: stable
keywords: [types, conversion, implicit, coercion, int, float]
category: type-system
---

# Implicit Type Conversion

## Documentation

Maxon implicitly converts a numeric value to the type its context demands — **but only when the
conversion loses nothing.** A conversion that would discard information is never performed behind
your back; the compiler rejects it and asks you to say what you meant.

### Supported Implicit Conversions

| From    | To      | Behavior                                                          |
|---------|---------|-------------------------------------------------------------------|
| `int`   | `float` | Convert integer to floating point — **widening, loses nothing**   |
| `float` | `int`   | **Compile error (E3009)** — lossy; use `trunc`/`round`/`floor`/`ceil` |

### Why `float` -> `int` is an error

A `float` holds a fraction and an `int` does not, so every `float` -> `int` conversion throws part
of the value away. Which part is a *decision* — truncate toward zero, round to nearest, floor,
ceil — and Maxon makes you state it, because the four answers disagree (`trunc(-2.5)` is -2,
`floor(-2.5)` is -3) and no compiler should pick for you silently:

```maxon
function takeInt(x Integer) returns Integer ... end

takeInt(3.7)          // ERROR E3009: lossy, and which rounding did you mean?
takeInt(trunc(3.7))   // OK -- 3, and it says so
```

The other direction is fine and needs no ceremony: every `int` is exactly representable as a
`float`, so `int` -> `float` loses nothing and happens automatically.

### This is the same rule as an explicit cast -- see `type-casting.md`

**There is one conversion rule, and `as` does not change it.** `type-casting.md` rejects the
explicit `5.0 as Count` (a declared int alias) with the same E3009 and the same advice, and blesses the explicit
`100 as Real` (over a declared `typealias Real = float(...)` — the bare keyword is not a cast target).
The implicit and explicit forms agree exactly, in both directions:

| Conversion       | Explicit (`as`)          | Implicit (argument/return/assignment) |
|------------------|--------------------------|----------------------------------------|
| `int` -> `float` | `100 as Real` -- OK      | `takeFloat(100)` -- OK                 |
| `float` -> `int` | `5.0 as Count` -- **E3009** | `takeInt(5.0)` -- **E3009**          |

The explicit column is a cast where nothing declares the type, such as `let r = 100 as Real`. Where the
destination already declares it — `takeFloat(100 as Real)` against a `Real` parameter — the cast is
redundant and refused as unneeded (E3010); the implicit spelling is the one to write there.

That agreement is the point: E3009 is emitted for both spellings. An implicit `float` -> `int`
truncation beside `type-casting.md`'s rejection of the identical explicit cast would mean writing
`as` gets you an error telling you to use `trunc`, and writing nothing at all gets you the
truncation the error has just forbidden — one rule stated twice, with opposite answers.

### Where implicit conversion applies

Everywhere a value meets a **declared type** — the rule is not special to arguments:

- a call argument, against its parameter's type
- a `return` value, against the function's declared return type
- an assignment, against the binding's declared type

The same E3009 is reported at each; a conversion that is refused as an argument is refused as a
`return`.

### Function Arguments

Function arguments are implicitly converted to match parameter types:

```maxon
typealias Score = int(i64.min to i64.max)

typealias Weight = float(f64.min to f64.max)

function takeFloat(x Weight) returns Score
	return trunc(x)
end 'takeFloat'

function main() returns ExitCode
	return takeFloat(42)
end 'main'
```
```exitcode
42
```

## Tests

<!-- test: int-literal-to-float-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

function takeFloat(x Float) returns Integer
	return trunc(x)
end 'takeFloat'

function main() returns ExitCode
	return try takeFloat(42) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: int-var-to-float-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

function takeFloat(x Float) returns Integer
	return trunc(x)
end 'takeFloat'

function main() returns ExitCode
	let i = 42
	return try takeFloat(i) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: float-to-int-param-rejected -->
A `float` argument to an `int` parameter is a compile error, not a silent truncation. The fix the
message names is `trunc(f)` -- which `float-to-int-param-explicit-trunc` below then compiles.
```maxon

typealias Integer = int(i64.min to i64.max)

function takeInt(x Integer) returns Integer
	return x
end 'takeInt'

function main() returns ExitCode
	let f = 3.7
	return takeInt(f)
end 'main'
```
```maxoncstderr
error E3009: specs/implicit-type-conversion/float-to-int-param-rejected.maxon:11:9: argument 'x': cannot implicitly convert 'float' to 'Integer': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```

<!-- test: float-to-int-param-explicit-trunc -->
The half that works, and the reason the rejection above costs nothing: say which rounding you
meant and the same program compiles. `trunc` truncates toward zero, so `3.7` is `3` -- the very
value a silent implicit conversion would produce.
```maxon

typealias Integer = int(i64.min to i64.max)

function takeInt(x Integer) returns Integer
	return x
end 'takeInt'

function main() returns ExitCode
	let f = 3.7
	return try takeInt(trunc(f) as Integer) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: float-to-int-return-rejected -->
The rule is not special to arguments: a `float` meeting a declared `int` RETURN type is the same
E3009. A rule drawn only at the call boundary would leave this one silent.
```maxon

typealias Integer = int(i64.min to i64.max)

function narrow() returns Integer
	let f = 3.7
	return f
end 'narrow'

function main() returns ExitCode
	return try narrow() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3009: specs/implicit-type-conversion/float-to-int-return-rejected.maxon:7:2: cannot implicitly convert 'float' to 'Integer': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```

<!-- test: expression-to-float-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Float = float(f64.min to f64.max)

function takeFloat(x Float) returns Integer
	return trunc(x)
end 'takeFloat'

function main() returns ExitCode
	let a = 20
	let b = 22
	return try takeFloat(a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: math-intrinsic-int-promotion -->
```maxon
function main() returns ExitCode
	let result = sqrt(16)
	return try trunc(result) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: no-string-to-int -->
```maxon

typealias Integer = int(i64.min to i64.max)

function takeInt(x Integer) returns Integer
	return x
end 'takeInt'

function main() returns ExitCode
	let s = "hello"
	return takeInt(s)
end 'main'
```
```maxoncstderr
error E3005: specs/implicit-type-conversion/no-string-to-int.maxon:11:9: argument type mismatch for 'x': expected 'Integer', got 'String'
```

<!-- test: no-bool-to-int -->
```maxon

typealias Integer = int(i64.min to i64.max)

function takeInt(x Integer) returns Integer
	return x
end 'takeInt'

function main() returns ExitCode
	let b = true
	return takeInt(b)
end 'main'
```
```maxoncstderr
error E3005: specs/implicit-type-conversion/no-bool-to-int.maxon:11:9: argument type mismatch for 'x': expected 'Integer', got 'bool'
```

<!-- test: no-int-to-bool -->
```maxon

typealias Integer = int(i64.min to i64.max)

function takeBool(x bool) returns Integer
	if x 'check'
		return 1
	end 'check'
	return 0
end 'takeBool'

function main() returns ExitCode
	let i = 1
	return takeBool(i)
end 'main'
```
```maxoncstderr
error E3005: specs/implicit-type-conversion/no-int-to-bool.maxon:14:9: argument type mismatch for 'x': expected 'bool', got 'int'
```

<!-- test: int-literal-to-float-return -->
⭐ **THE DOC STATES THE RULE FOR THREE SITES AND EVERY CASE ABOVE EXERCISES ONE.** Each widening test
above goes through a call ARGUMENT; the one return-direction case is the NARROWING half. So the
`return` half of "the rule is not special to arguments" is exercised here: an unconverted value
would reach the backend as a raw i64 where the f64 return register is, a register-to-register move
from rax to xmm0 across register files.

Every case below asserts a computed VALUE and not merely that the program compiles, because that is
the shape of the bug — `42` here is `3.0 * 14.0`, which an unconverted `3` cannot produce.
```maxon

typealias Float = float(f64.min to f64.max)

function widen() returns Float
	return 3
end 'widen'

function main() returns ExitCode
	return try trunc(widen() * 14.0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: int-expression-to-float-return -->
The returned value need not be a literal: an integer EXPRESSION meets the declared `float` under the
same rule, exactly as `expression-to-float-param` does at the argument site.
```maxon

typealias Float = float(f64.min to f64.max)

function widen(a Integer, b Integer) returns Float
	return try a + b otherwise panic("out of range")
end 'widen'

function main() returns ExitCode
	return try trunc(widen(20, b: 22) + 0.5) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: int-literal-to-float-field-literal -->
A struct LITERAL is a coercion site: the field declares the type and the value has to meet it.
Without the conversion the integer's raw bytes would land in an f64 slot — `3` read back as
1.5e-323, so `r.raw() == 3.0` would be false and the program would return 7.
```maxon
type Reading
	export var value as Real

	static function make() returns Self
		return Self{value: 3}
	end 'make'

	function raw() returns Real
		return self.value
	end 'raw'
end 'Reading'

function main() returns ExitCode
	let r = Reading.make()
	if r.raw() == 3.0 'exact'
		return try trunc(r.raw() * 14.0) as ExitCode otherwise panic("out of range")
	end 'exact'
	return 7
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
42
```

<!-- test: int-literal-to-float-field-write -->
The same field, reached by a WRITE rather than by construction. It is the same rule and it must not
answer differently for the way the source spelled it.
```maxon
type Reading
	export var value = 0.0 as Real

	static function make() returns Self
		return Self{}
	end 'make'
end 'Reading'

function main() returns ExitCode
	var r = Reading.make()
	r.value = 3
	if r.value == 3.0 'exact'
		return try trunc(r.value * 14.0) as ExitCode otherwise panic("out of range")
	end 'exact'
	return 7
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
42
```

<!-- test: int-literal-to-float-self-field -->
And the third spelling of that one write: the bare field name inside an instance method.
```maxon
type Reading
	export var value = 0.0 as Real

	function bump(mutates self) returns FullRangeInt
		value = 3
		return 0
	end 'bump'

	static function make() returns Self
		return Self{}
	end 'make'
end 'Reading'

function main() returns ExitCode
	var r = Reading.make()
	let done = r.bump()
	if r.value == 3.0 'exact'
		return try trunc(r.value * 14.0) + done otherwise panic("out of range")
	end 'exact'
	return 7
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
42
```

<!-- test: int-literal-to-float-field-default -->
A field DEFAULT is a coercion site too, and the one that holds a parse-time constant rather than a
value: `as float = 3` records the f64 bit pattern of 3.0, not the integer 3.
```maxon
type Reading
	export var value = 3 as Real

	static function make() returns Self
		return Self{}
	end 'make'
end 'Reading'

function main() returns ExitCode
	let r = Reading.make()
	if r.value == 3.0 'exact'
		return try trunc(r.value * 14.0) as ExitCode otherwise panic("out of range")
	end 'exact'
	return 7
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
42
```

<!-- test: int-literal-to-float-local -->
A LOCAL `var` keeps its declared type across a rebind for the same reason. Without the coercion the
binding would silently become an int — `scale == 3.0` on the very next line would report "cannot
compare int with float" against a legal program, and the same rebind inside a loop would feed an i64
and an f64 into one header phi.
```maxon
function main() returns ExitCode
	var scale = 0.0 as FullRangeFloat
	scale = 3
	if scale == 3.0 'exact'
		return try trunc(scale * 14.0) as ExitCode otherwise panic("out of range")
	end 'exact'
	return 7
end 'main'
```
```exitcode
42
```

<!-- test: float-to-int-field-literal-rejected -->
<!-- positions: moved -->
⭐ **THE OTHER DIRECTION IS STILL REFUSED AT EVERY ONE OF THOSE DOORS**, and that is what makes the
widening above safe to add: a rule that promoted in both directions would be a far worse bug than the
one it replaced. Seven rejections, one message.
```maxon
type Reading
	export var value as Integer

	static function make() returns Self
		return Self{value: 3.7}
	end 'make'
end 'Reading'

function main() returns ExitCode
	let r = Reading.make()
	return try r.value as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3009: specs/implicit-type-conversion/float-to-int-field-literal-rejected.maxon:6:15: cannot implicitly convert 'float' to 'Integer': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```

<!-- test: float-to-int-field-write-rejected -->
<!-- positions: moved -->
```maxon
type Reading
	export var value = 0 as Integer

	static function make() returns Self
		return Self{}
	end 'make'
end 'Reading'

function main() returns ExitCode
	var r = Reading.make()
	r.value = 3.7
	return r.value
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3009: specs/implicit-type-conversion/float-to-int-field-write-rejected.maxon:12:4: cannot implicitly convert 'float' to 'Integer': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```

<!-- test: float-to-int-self-field-rejected -->
<!-- positions: moved -->
```maxon
type Reading
	export var value = 0 as Integer

	function bump() returns Integer
		value = 3.7
		return 0
	end 'bump'

	static function make() returns Self
		return Self{}
	end 'make'
end 'Reading'

function main() returns ExitCode
	var r = Reading.make()
	return try r.bump() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3009: specs/implicit-type-conversion/float-to-int-self-field-rejected.maxon:6:3: cannot implicitly convert 'float' to 'Integer': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```

<!-- test: float-to-int-field-default-rejected -->
<!-- positions: moved -->
```maxon
type Reading
	export var value = 3.7 as Integer

	static function make() returns Self
		return Self{}
	end 'make'
end 'Reading'

function main() returns ExitCode
	let r = Reading.make()
	return try r.value as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3009: specs/implicit-type-conversion/float-to-int-field-default-rejected.maxon:3:13: cannot implicitly convert 'float' to 'Integer': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```

<!-- test: float-to-int-alias-field-default-rejected -->
The field-default door reached through a ranged INT alias. It is the case the widening one is most
easily confused with — the same syntax, the same unresolved NAME at the declaration — and it must
still refuse: `Count` is an `int` alias, so a float default is the lossy direction however the type
was spelled. A field default is exactly where a silent narrowing would hide, because nothing at the
construction site mentions the value at all.
```maxon

typealias Count = int(i64.min to i64.max)

type Bag
	export var n = 2.5 as Count

	static function make() returns Self
		return Self{}
	end 'make'
end 'Bag'

function main() returns ExitCode
	let b = Bag.make()
	return try b.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3009: specs/implicit-type-conversion/float-to-int-alias-field-default-rejected.maxon:6:13: cannot implicitly convert 'float' to 'Count': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```

<!-- test: float-to-int-local-rejected -->
<!-- positions: moved -->
```maxon
function main() returns ExitCode
	var counter = 0 as Integer
	counter = 3.7
	return counter
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3009: specs/implicit-type-conversion/float-to-int-local-rejected.maxon:4:2: cannot implicitly convert 'float' to 'Integer': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```
