---
feature: type-casting
status: stable
keywords: [cast, as, type, conversion, widening, narrowing]
category: type-system
---

# Type Casting

## Documentation

The `as` keyword performs safe type casting between Maxon's primitive types (`int`, `float`, `bool`).

### Safe Casts (Allowed)

Only widening casts that never lose data are permitted:

```text
int -> float      // 64-bit signed to 64-bit double (may lose precision for large values)
```

A cast to the type the value already has converts nothing and is accepted (see "Casts That Convert Nothing", below).

Casts between ranged-int typealiases (e.g. `int(0 to u8.max)` to `int(i64.min to i64.max)`) are
always permitted, and they are REQUIRED: every `typealias` is a nominally distinct type, and `as` is
the only door between two of them, in both directions (`nominal-typealias.md`). Out-of-range literals
are rejected at compile time; out-of-range expressions are rejected at runtime by the target's range
check, which a widening cast provably cannot fail and so does not emit. An int-to-float cast to a ranged
float alias is checked against that range the same way: a constant out of range is E3005, and any other
value is checked at run time.

### Tuple Casts

A cast between two tuple types converts element by element, and each element converts exactly as
`element as T` would, with every refusal, diagnostic and range check that cast has: an integer fit, an
integer into a float, a float fit, an interface box, a handle widening, a recovery that fails with
`CastError`, a function-shape rebrand, and a nested tuple. An
element that only rebrands (it denotes the same type) is not converted. A tuple cast takes its operand, as
`let` does: the source cannot be used after it (E3102), a borrowed tuple cannot be cast (E3900), and a cast
of a copy, `t.clone() as T`, keeps the source. A cast that can fail checks every element of the whole operand
before it converts or moves any, so a failure leaves an owned local that is the whole operand with its value.
No tuple cast copies. A cast written on a tuple literal checks each element as `element as T` does, so a constant element
out of range is E3005 and a literal enum element into an integer column is E3009. A cast between tuples of
different numbers of elements is E3009. A cast between `T` and `frozen with T`, at any depth, is E3005 with
the `freeze` or `thaw` fix, as an assignment is.

### Syntax

```text
expression as TargetType
```

### Examples

```text
typealias Byte = int(0 to u8.max)
typealias Integer = int(i64.min to i64.max)
typealias Real = float(f64.min to f64.max)
let b = 42 as Byte       // int literal in range (OK)
let i = b as Integer     // ranged int -> wider ranged int (OK)
let g = 100 as Real      // int -> float widening (OK)

// A cast TARGET must name a ranged typealias. The bare keyword is legal only as
// a `typealias` RHS, so `b as int` / `100 as float` are E3005, not casts:
//   Cannot cast to bare 'int'. Define a typealias with range constraints, ...
```

### Unsafe Casts (Compile Error E3009)

Lossy conversions are not allowed. The compiler reports error E3009:

```text
let i = 5.0 as Integer   // ERROR: use trunc/round/floor/ceil instead
let i = true as Integer  // ERROR: bool -> int not allowed
let f = true as Real     // ERROR: bool -> float not allowed
let b = 0 as bool        // ERROR: int -> bool not allowed
let b = 0.0 as bool      // ERROR: float -> bool not allowed

// Each target names a declared alias. A BARE `int`/`float` target is refused
// earlier and by a different rule (E3005), so it never reaches E3009 at all.
```

For float-to-integer conversion, use the explicit conversion functions:
- `trunc(x)` -- truncate toward zero
- `round(x)` -- round to nearest
- `floor(x)` -- round toward negative infinity
- `ceil(x)` -- round toward positive infinity

## Tests

### Safe Casts

<!-- test: int-literal-to-byte -->
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let b = 42 as Byte
	return b
end 'main'
```
```exitcode
42
```

<!-- test: int-literal-zero-to-byte -->
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let b = 0 as Byte
	return b
end 'main'
```
```exitcode
0
```

<!-- test: int-literal-max-to-byte -->
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let b = 255 as Byte
	return b
end 'main'
```
```exitcode
255
```

<!-- test: byte-to-int -->
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let b = 100 as Byte
	return b
end 'main'
```
```exitcode
100
```

<!-- test: byte-to-float -->
```maxon

typealias Float = float(f64.min to f64.max)

typealias Byte = int(0 to u8.max)

function toFloat(b Byte) returns Float
	return b + 0.0
end 'toFloat'

function seed() returns Byte
	return 50
end 'seed'

function main() returns ExitCode
	let b = seed()
	let f = toFloat(b)
	return try trunc(f) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

<!-- test: int-to-float -->
```maxon

typealias Float = float(f64.min to f64.max)

function main() returns ExitCode
	let x = 42
	let f = x as Float
	return try trunc(f) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: int-literal-to-float -->
```maxon

typealias Float = float(f64.min to f64.max)

function main() returns ExitCode
	let f = 99 as Float
	return try trunc(f) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: cast-in-expression -->
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let b = 10 as Byte
	let result = b + 32
	return result
end 'main'
```
```exitcode
42
```

<!-- test: chained-byte-int-float -->
```maxon

typealias Float = float(f64.min to f64.max)

typealias Byte = int(0 to u8.max)

function toFloat(b Byte) returns Float
	return b + 0.0
end 'toFloat'

function seed() returns Byte
	return 25
end 'seed'

function main() returns ExitCode
	let b = seed()
	let f = toFloat(b)
	return try trunc(f) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
25
```

### Unsafe Casts (Compile Errors)

<!-- test: error.int-literal-out-of-range -->
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let x = 256 as Byte
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-casting/error.int-literal-out-of-range.maxon:6:14: Value 256 is outside the range of 'Byte' (int(0 to 255))
```

<!-- test: error.negative-literal-to-byte -->
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let x = -1 as Byte
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-casting/error.negative-literal-to-byte.maxon:6:13: Value -1 is outside the range of 'Byte' (int(0 to 255))
```

<!-- test: error.float-to-int -->
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let x = 5.0 as Integer
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/type-casting/error.float-to-int.maxon:6:14: Cannot cast from float to int
```

<!-- test: error.bool-to-int -->
```maxon

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let b = true
	let x = b as Integer
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/type-casting/error.bool-to-int.maxon:7:12: Cannot cast from bool to int
```

<!-- test: error.bool-to-float -->
```maxon

typealias Float = float(f64.min to f64.max)

function main() returns ExitCode
	let b = true
	let x = b as Float
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/type-casting/error.bool-to-float.maxon:7:12: Cannot cast from bool to float
```

<!-- test: error.bool-to-byte -->
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let b = true
	let x = b as Byte
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/type-casting/error.bool-to-byte.maxon:7:12: Cannot cast from bool to int
```

<!-- test: error.int-to-bool -->
```maxon
function main() returns ExitCode
	let x = 0 as bool
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/type-casting/error.int-to-bool.maxon:3:12: Cannot cast from int to bool
```

<!-- test: error.float-to-bool -->
```maxon
function main() returns ExitCode
	let x = 0.0 as bool
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/type-casting/error.float-to-bool.maxon:3:14: Cannot cast from float to bool
```

<!-- test: error.byte-to-bool -->
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let b = 42 as Byte
	let x = b as bool
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/type-casting/error.byte-to-bool.maxon:7:12: Cannot cast from Byte to bool
```

### Casts That Convert Nothing

A cast whose target names the value's OWN alias converts nothing, and it is accepted: the value passes
through. So is a numeric literal cast to exactly the type its destination already declares — a call
argument's parameter, a `return`'s declared result, a struct-literal field or a stored field — and a
literal cast in an untyped `let`.
A cast naming a DIFFERENT alias is real work whichever way the two ranges run — it
re-declares the value's type and carries the target's range check.

<!-- test: a-cast-to-the-type-an-integer-has-is-accepted -->
A cast to the alias the value already has converts nothing, and it is accepted: the value passes through.
```maxon

typealias Integer = int(i64.min to i64.max)

function identity(x Integer) returns Integer
	return x
end 'identity'

function main() returns ExitCode
	let x = identity(42)
	let y = x as Integer
	print("{y}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: a-cast-to-the-type-a-byte-has-is-accepted -->
The same cast of a `Byte`: accepted, and four casts in a row each pass the value through.
```maxon

typealias Byte = int(0 to u8.max)

function main() returns ExitCode
	let a = 42 as Byte
	let b = a as Byte
	let c = b as Byte
	let d = c as Byte
	return d
end 'main'
```
```exitcode
42
```

<!-- test: a-literal-cast-to-the-type-of-its-named-parameter-is-accepted -->
A literal cast to the type its parameter declares is accepted, and the argument is the literal.
```maxon
typealias ByteCount = int(1 to 8)

typealias Address = int(0 to 4096)

function readMemory(address Address, bytes ByteCount) returns ByteCount
	if address == 0 'start'
		return bytes
	end 'start'
	return 1
end 'readMemory'

function main() returns ExitCode
	return readMemory(0, bytes: 3 as ByteCount)
end 'main'
```
```exitcode
3
```

<!-- test: a-negative-literal-cast-to-the-type-of-its-positional-parameter-is-accepted -->
A positional argument, and a negative literal: the minus is part of the literal.
```maxon
typealias Delta = int(-10 to 10)

function shift(by Delta) returns Delta
	return by
end 'shift'

function main() returns ExitCode
	if shift(-3 as Delta) == -3 'shifted'
		return 0
	end 'shifted'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: a-float-literal-cast-to-the-type-of-its-parameter-is-accepted -->
A float literal cast to the type its parameter declares is accepted. A float is checked against a narrower alias at run time, so each cast to `Real` is under a `try`.
```maxon
typealias Real = float(0.0 to 100.0)

function half(x Real) returns Real
	return try (x / 2.0) as Real otherwise panic("out of range")
end 'half'

function main() returns ExitCode
	if half(try 2.5 as Real otherwise panic("out of range")) == 1.25 'halved'
		return 0
	end 'halved'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: an-integer-literal-cast-to-a-float-parameter-type-is-accepted -->
An integer literal meets a float parameter without a cast, and the cast converts it to the same float.
```maxon
typealias Real = float(0.0 to 100.0)

function half(x Real) returns Real
	return try (x / 2.0) as Real otherwise panic("out of range")
end 'half'

function main() returns ExitCode
	if half(try 5 as Real otherwise panic("out of range")) == 2.5 'halved'
		return 0
	end 'halved'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: a-top-level-let-keeps-its-cast -->
A top-level `let` is visible to its whole directory, so it keeps its cast whatever its uses take.
```maxon
typealias Score = int(0 to 100)

let passMark = 50 as Score

function bonus(score Score) returns Score
	return try score + 1 otherwise panic("out of range")
end 'bonus'

function main() returns ExitCode
	return bonus(passMark) as ExitCode
end 'main'
```
```exitcode
51
```

<!-- test: a-literal-let-cast-that-a-var-starts-from-is-not-unneeded -->
A `var` starts from a value of an alias, so a `let` it starts from needs its cast.
```maxon
typealias Count = int(0 to 1000)

function main() returns ExitCode
	let start = 3 as Count
	var n = start
	n = n + start
	if n == 6 'six'
		return 0
	end 'six'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: a-literal-let-cast-again-to-another-alias-is-accepted -->
A cast of a `let` that holds a cast literal, to another alias, is accepted.
```maxon
typealias Small = int(0 to 9)

function main() returns ExitCode
	let k = 3 as Small
	return k as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: a-literal-let-cast-whose-derived-value-outgrows-its-destination-is-not-unneeded -->
The constant product 120 does not fit `Score`, so without the cast the argument would be refused at compile time instead of checked where it runs.
```maxon
typealias Score = int(0 to 100)

function show(score Score) returns Score
	return score
end 'show'

function main() returns ExitCode
	let half = 60 as Score
	if CommandLine.args().count() > 5 'many'
		if show(try half * 2 otherwise panic("out of range")) > 0 'shown'
			return 1
		end 'shown'
	end 'many'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: distinct-nested-aliases-with-one-member-name-are-not-unneeded -->
Two inner aliases that share a member name are still two aliases, so a cast from one to the other is real work.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

type Meter
	let reading as Integer

	static function create() returns Self
		return Self{reading: 7}
	end 'create'

	function raw() returns Integer
		return self.reading
	end 'raw'
end 'Meter'

extension Meter
	typealias Level = int(0 to 10)

	function level() returns Level
		return try self.raw() as Level otherwise panic("out of range")
	end 'level'
end 'Meter'

extension Array
	typealias Level = int(0 to 64)

	function levelOf(meter Meter) returns Level
		return meter.level() as Level
	end 'levelOf'
end 'Array'

function main() returns ExitCode
	let values = IntegerArray.create(0)
	return values.levelOf(Meter.create())
end 'main'
```
```exitcode
7
```

<!-- test: a-nested-alias-and-a-file-scope-alias-of-one-name-are-not-unneeded -->
An alias declared inside an extension body is a different alias from a file-scope one that shares its member name.
```maxon
typealias Level = int(0 to 64)

typealias Integer = int(i64.min to i64.max)

type Meter
	let reading as Integer

	static function create() returns Self
		return Self{reading: 7}
	end 'create'

	function raw() returns Integer
		return self.reading
	end 'raw'
end 'Meter'

extension Meter
	typealias Level = int(0 to 10)

	function level() returns Level
		return try self.raw() as Level otherwise panic("out of range")
	end 'level'
end 'Meter'

function main() returns ExitCode
	let meter = Meter.create()
	let narrow = try meter.raw() as Meter.Level otherwise panic("out of range")
	let wide = narrow as Level
	return wide
end 'main'
```
```exitcode
7
```

<!-- test: a-cast-to-the-alias-a-value-has-is-accepted-where-two-files-share-its-name -->
Two files declaring one alias name with different ranges leave each file's alias its own, and a cast to the alias a value already has is accepted in either. The call of the other file's function is written with its module.
```maxon
// --- file: a.maxon
typealias Byte = int(0 to 255)

typealias Bytes = Array with Byte

function main() returns ExitCode
	var values = Bytes.create(0)
	values.push(7)
	if b.atLimit() 'limit'
		return 1
	end 'limit'
	for b in values 'each'
		let c = b as Byte
		return c
	end 'each'
	return 0
end 'main'

// --- file: b/b.maxon
typealias Byte = int(0 to 200)

export function atLimit() returns bool
	let top = 199 as Byte
	return top == 200
end 'atLimit'
```
```exitcode
7
```

<!-- test: a-cast-between-same-named-aliases-of-two-files-is-not-unneeded -->
This file's `Codepoint` is a different type from the library's of that name, so a value of it reaches the
library's `Codepoint` parameter only through an explicit conversion, and that conversion is not unneeded.
```maxon
typealias Codepoint = int(0 to 200)

function seed() returns ExitCode
	return 32
end 'seed'

function main() returns ExitCode
	let space = try seed() as Codepoint otherwise panic("out of range")
	if Unicode.isWhitespace(space as stdlib.Codepoint) 'space'
		return 5
	end 'space'
	return 1
end 'main'
```
```exitcode
5
```

<!-- test: widening-byte-to-integer-is-a-real-cast -->
`Byte` fits inside `Integer`, and that is not what decides: the two are different types, so `b as
Integer` is the cast that lets a `Byte` reach an `Integer` parameter at all.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

function asInteger(x Integer) returns Integer
	return x
end 'asInteger'

function seed() returns Byte
	return 42
end 'seed'

function main() returns ExitCode
	let b = seed()
	let i = b as Integer
	return try asInteger(i) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### A RANGE-CONTESTED alias is quoted as SOURCE spells it, here as everywhere

`typealias Byte = int(0 to 200)` beside an `Array with Byte` declares a `Byte` of the program's own beside the
standard library's, and a diagnostic quotes an alias name as the source spells it: "quoted as source spells it" is a
property of the diagnostic VOCABULARY and not of one E-code. A cast of an element to that alias is accepted.

<!-- test: a-contested-alias-cast-to-another-alias-is-a-real-cast -->
The legal twin: the contested `Byte` reaches a `Wide` through the one door there is.
```maxon

typealias Byte = int(0 to 200)

typealias Bytes = Array with Byte

typealias Wide = int(0 to 1000)

function takes(b Bytes) returns Wide
	return (try b.get(0) otherwise 0) as Wide
end 'takes'

function main() returns ExitCode
	var a = Bytes.create(0)
	a.push(7)
	return try takes(a) as ExitCode otherwise panic("takes(a) is not an exit code")
end 'main'
```
```exitcode
7
```

<!-- test: widening-int-to-float-is-a-real-cast -->
An `Integer` into a float alias is a conversion AND a change of type, and `as` is how both are spelled.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias JsonFloat = float(f64.min to f64.max)

function identity(x Integer) returns Integer
	return x
end 'identity'

function main() returns ExitCode
	let i = identity(42)
	let f = i as JsonFloat
	return try trunc(f) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### Cast applied to a control-flow expression

<!-- test: cast-on-ternary-expression -->
```maxon
typealias Mask = int(i64.min to i64.max)

// The cast operand is a ternary whose result is defined in a merge block, so
// `currentBlock` advances past the block the cast started in. The `convert`
// (and its `castCheck`) must emit into the merge block where the operand value
// is bound — emitting into the original block referenced the value before its
// definition and tripped E3013 "unresolved value name" at lowering.
function maskFor(negate bool) returns Mask
	return (1 if negate else (-1)) as Mask
end 'maskFor'

function main() returns ExitCode
	let m = maskFor(false)
	if m < 0 'neg'
		return 2
	end 'neg'
	return 1
end 'main'
```
```exitcode
2
```

### A cast of a MERGED BINDING — the two joins whose incoming set is complete

⭐⭐ **A MERGE MAY NOT SPEND ITS DECLARED ALIAS AS A PROOF, BUT IT MUST STILL SPEND IT WHERE EVERY
EDGE PROVES IT — AND THESE TWO CASES ARE THE DIFFERENCE.** A LOOP HEADER phi is denied the ranged-alias
claim because it cannot answer: its back edge is not parsed when it is minted, so nothing at the mint can
see what will reach it. An `if` continuation and a `match`'s carried binding are not loop headers — both
predecessors are branched in one statement after the phi is minted — and withholding there would cost two
things at once, neither visible in a green suite: the `return` below would grow a range cascade over a
value the two entry guards already proved. The two cases below pin a cast to the alias such a join
carries.

### The SOURCES that state a declared alias — a field read and a `try` result

⭐⭐ **A cast to the value's OWN alias is accepted, and the question is WHICH EXPRESSIONS STATE ONE.** The
cases above all read a local. A struct field states the alias it is DECLARED with, and a `try … otherwise`
result states its callee's declared return type. Each door is pinned twice: the same-alias cast, and the
cross-alias cast through the same door that is the one way across.

<!-- test: a-struct-field-read-cast-to-another-alias-is-a-real-cast -->
```maxon
typealias Narrow = int(0 to u32.max)

typealias Wide = int(i64.min to i64.max)

type Segment
	export let base as Narrow

	static function create(base Narrow) returns Self
		return Self{base: base}
	end 'create'
end 'Segment'

function main() returns ExitCode
	let seg = Segment.create(7)
	let w = seg.base as Wide
	return try w as ExitCode otherwise panic("w is not an exit code")
end 'main'
```
```exitcode
7
```

<!-- test: a-try-otherwise-result-cast-to-another-alias-is-a-real-cast -->
```maxon
typealias Wide = int(i64.min to i64.max)

function main() returns ExitCode
	let bytes = b"A"
	let ch = try bytes.get(0) otherwise panic("get")
	let w = ch as Wide
	return try (w - 23) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### An int alias and a float alias are two types, and the promotion does not cross them

<!-- test: error.an-int-alias-does-not-reach-a-float-alias-parameter -->
An `Integer` is not a `Ratio`. The int→float promotion is a conversion of the VALUE; it does not change
which type the argument carries, so the argument door refuses it as it refuses any other alias mismatch.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Ratio = float(f64.min to f64.max)

function identity(n Integer) returns Integer
	return n
end 'identity'

function showRatio(r Ratio)
	print("r={r}")
end 'showRatio'

function main() returns ExitCode
	showRatio(identity(42))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-casting/error.an-int-alias-does-not-reach-a-float-alias-parameter.maxon:15:2: argument type mismatch for 'r': expected 'Ratio', got 'Integer' — 'Ratio' does not hold every value of 'Integer': cast it with 'as Ratio', which fails or converts a value outside 'Ratio', or give it a type that 'Ratio' holds
```

<!-- test: an-int-alias-reaches-a-float-alias-parameter-through-as -->
The legal twin, both kinds of crossing: an `Integer` into a `Ratio` parameter, and a `Narrow` into an
`Integer` one. The int→float cast converts the value AND re-declares its type; the int→int cast re-declares
only.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Ratio = float(f64.min to f64.max)

typealias Narrow = int(0 to u32.max)

function identity(n Integer) returns Integer
	return n
end 'identity'

function showRatio(r Ratio)
	print("r={r}")
end 'showRatio'

function showWide(v Integer)
	print("v={v}")
end 'showWide'

function narrow(n Narrow) returns Narrow
	return n
end 'narrow'

function main() returns ExitCode
	showRatio(identity(42) as Ratio)
	showWide(narrow(7) as Integer)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
r=42.0v=7
```

## A DIFFERENT CONTAINER INSTANCE IS NOT A CAST TARGET

A cast to another alias of the value's OWN generic instance is a re-brand and costs nothing
(`nominal-generic-alias.md`). A cast to a DIFFERENT instance is refused, and it cannot be a retagging:
`Array with int(0 to u64.max)` strides EIGHT bytes per element and `Array with int(0 to 63)` strides ONE (an element
is stored in the bytes its range needs), so retagging one as the other hands every later read a stride the buffer was not
written at — the silent wrong answer `bytearray-element-size.md` measures at length. Converting instead would
mean a second buffer and a range check per element: a real operation, and not one an `as` should perform in
silence.


<!-- test: error.a-generic-instance-is-not-a-cast-target -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 63)

typealias WideCol = Array with Wide

typealias NarrowCol = Array with Narrow

function widthOf(c NarrowCol) returns ExitCode
	return try c.count() as ExitCode otherwise panic("out of range")
end 'widthOf'

function main() returns ExitCode
	var w = WideCol.create(0)
	w.push(5)
	let n = w as NarrowCol
	return widthOf(n)
end 'main'
```
```maxoncstderr
error E3131: specs/type-casting/error.a-generic-instance-is-not-a-cast-target.maxon:17:12: Cannot cast to 'Array with Narrow': a container's elements have a storage layout of their own, so 'Array with Wide' cannot be retagged as one — build the container with the element type you need, or convert it element by element
```

<!-- test: a-scalar-alias-is-still-a-cast-target -->
⭐ **THE CONTROL.** A ranged alias — the overwhelmingly common `as` target — is a cast target in both
directions: the narrowing leg (`w as Narrow`) keeps its guard, and the widening leg (`n as Wide`) is a real
cast between two types.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 63)

function seed() returns Wide
	return 5
end 'seed'

function main() returns ExitCode
	let w = seed()
	let n = try w as Narrow otherwise panic("out of range")
	let back = n as Wide
	print("n={n} back={back}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=5 back=5
```

<!-- test: a-widening-cast-names-the-wider-alias -->
A widening cast gives its value the wider alias: `hi` is an `ElementIndex`, not the `Count` that `count()`
returns, so an `ElementIndex` stores into it.
```maxon
typealias Values = Array with FullRangeInt

function middle(lo ElementIndex, hi ElementIndex) returns ElementIndex
	return try (lo + hi) shr 1 otherwise panic("out of range")
end 'middle'

function firstAtLeast(xs Values, target FullRangeInt) returns ElementIndex
	var lo = 0 as ElementIndex
	var hi = xs.count() as ElementIndex
	while lo < hi 'halve'
		let mid = middle(lo, hi: hi)
		let v = try xs.get(mid) otherwise panic("test invariant: mid in bounds")
		if v < target 'right'
			lo = try mid + 1 otherwise panic("out of range")
		end 'right' else 'left'
			hi = mid
		end 'left'
	end 'halve'
	return lo
end 'firstAtLeast'

function main() returns ExitCode
	let xs = Values from [1, 3, 5, 7, 9]
	print("{firstAtLeast(xs, target: 6)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: error.a-full-range-cast-names-its-value -->
A cast gives its value the alias even when the alias spans the full range.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Other = int(i64.min to i64.max)

function show(o Other)
	print("{o}\n")
end 'show'

function main() returns ExitCode
	let x = 10 as Integer
	show(x)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/type-casting/error.a-full-range-cast-names-its-value.maxon:12:2: argument type mismatch for 'o': expected 'Other', got 'Integer' — cast the argument with 'as Other'
```

<!-- test: a-struct-cast-to-its-own-type-is-accepted -->
A cast of a struct value to its own type is accepted.
```maxon
type Gauge
	export var level = 0 as Count

	static function make() returns Self
		return Self{}
	end 'make'
end 'Gauge'

function main() returns ExitCode
	let g = Gauge.make() as Gauge
	print("{g.level}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: a-string-cast-to-string-is-accepted -->
A cast of a `String` to `String` is accepted.
```maxon
function main() returns ExitCode
	let t = "x" as String
	print("{t}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
x
```

<!-- test: error.a-cast-of-a-cast-is-refused -->
A cast takes a value, never the result of another cast: cast directly to the type you want.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 100)

typealias Tiny = int(0 to 10)

function shrink(x Integer) returns Tiny
	return x as Small as Tiny
end 'shrink'

function main() returns ExitCode
	return shrink(5) as ExitCode
end 'main'
```
```maxoncstderr
error E2079: specs/type-casting/error.a-cast-of-a-cast-is-refused.maxon:9:20: a cast cannot take another cast as its operand — cast directly to 'Tiny'
```

<!-- test: error.a-parenthesized-cast-of-a-cast-is-refused -->
Parentheses do not change it: the operand is still a cast.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 100)

typealias Tiny = int(0 to 10)

function shrink(x Integer) returns Tiny
	return (x as Small) as Tiny
end 'shrink'

function main() returns ExitCode
	return shrink(5) as ExitCode
end 'main'
```
```maxoncstderr
error E2079: specs/type-casting/error.a-parenthesized-cast-of-a-cast-is-refused.maxon:9:22: a cast cannot take another cast as its operand — cast directly to 'Tiny'
```

<!-- test: error.a-top-level-cast-of-a-cast-is-refused -->
A file-scope initialiser is held to the same rule.
```maxon
typealias Small = int(0 to 100)

typealias Tiny = int(0 to 10)

let Limit = 5 as Small as Tiny

function main() returns ExitCode
	return Limit as ExitCode
end 'main'
```
```maxoncstderr
error E2079: specs/type-casting/error.a-top-level-cast-of-a-cast-is-refused.maxon:6:24: a cast cannot take another cast as its operand — cast directly to 'Tiny'
```

<!-- test: error.a-top-level-parenthesized-cast-of-a-cast-is-refused -->
```maxon
typealias Small = int(0 to 100)

typealias Tiny = int(0 to 10)

let Limit = (5 as Small) as Tiny

function main() returns ExitCode
	return Limit as ExitCode
end 'main'
```
```maxoncstderr
error E2079: specs/type-casting/error.a-top-level-parenthesized-cast-of-a-cast-is-refused.maxon:6:26: a cast cannot take another cast as its operand — cast directly to 'Tiny'
```

<!-- test: a-top-level-cast-of-a-negated-cast-is-allowed -->
The operand of the outer cast is a negation, not a cast, so this is no chain: at file scope as in a body, `-(x as A) as B` casts the negated value.
```maxon
typealias Small = int(0 to 100)

typealias Signed = int(-100 to 100)

let Back = -(7 as Small) as Signed

function main() returns ExitCode
	return (Back + 10) as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: error.a-top-level-negated-constant-is-range-checked-after-the-negation -->
A cast applies to the whole negation, so `-K as Small` checks `-5`, at file scope as in a body.
```maxon
typealias Small = int(0 to 100)

let K = 5 as Small

let M = -K as Small

function main() returns ExitCode
	return (K + M) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/type-casting/error.a-top-level-negated-constant-is-range-checked-after-the-negation.maxon:6:12: Value -5 is outside the range of 'Small' (int(0 to 100))
```

