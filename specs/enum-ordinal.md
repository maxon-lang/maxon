---
feature: enum-ordinal
status: experimental
keywords: [enum, ordinal, position]
category: type-system
---

## Documentation

# Enum Ordinal

All enum have an `.ordinal` property that returns the zero-based position of the case in its declaration order, always as an `int`.

This is different from `.rawValue` for backed enum — `.ordinal` always returns the declaration position:

```text
enum HttpStatus
  ok = 200
  notFound = 404
  serverError = 500
end 'HttpStatus'

let s = HttpStatus.notFound
let pos = s.ordinal    // 1 (second case declared)
let code = s.rawValue  // 404 (the backing value)
```

For simple enum (no explicit values), `.ordinal` and `.rawValue` are identical:

```text
enum Color
  red       // ordinal 0, rawValue 0
  green     // ordinal 1, rawValue 1
  blue      // ordinal 2, rawValue 2
end 'Color'
```

## Tests

### Simple Enum

<!-- test: enum-ordinal.simple -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	let c = Color.green
	// `.ordinal` may only be observed as data, not compared (E3097) — surface
	// it as the exit code; green is the second case, so ordinal 1.
	return try c.ordinal as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

### All Cases

<!-- test: enum-ordinal.all-cases -->
```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'

function main() returns ExitCode
	let n = Direction.north
	let s = Direction.south
	let e = Direction.east
	let w = Direction.west
	// Ordinals follow declaration order; print all four (comparing them is E3097).
	print("{n.ordinal}{s.ordinal}{e.ordinal}{w.ordinal}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0123
```

### Int-Backed Enum

<!-- test: enum-ordinal.int-backed -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'

function main() returns ExitCode
	let s = HttpStatus.serverError
	// ordinal is 2 (third case), not 500 (the raw value)
	return try s.ordinal as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

### Float-Backed Enum

<!-- test: enum-ordinal.float-backed -->
```maxon
enum Threshold
	low = 0.1
	medium = 0.5
	high = 0.9
end 'Threshold'

function main() returns ExitCode
	let t = Threshold.high
	return try t.ordinal as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

### String-Backed Enum

<!-- test: enum-ordinal.string-backed -->
```maxon
enum ContentType
	json = "application/json"
	html = "text/html"
	plain = "text/plain"
end 'ContentType'

function main() returns ExitCode
	let ct = ContentType.html
	return try ct.ordinal as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

### Char-Backed Enum

<!-- test: enum-ordinal.char-backed -->
```maxon
enum Grade
	a = 'A'
	b = 'B'
	c = 'C'
end 'Grade'

function main() returns ExitCode
	let g = Grade.c
	return try g.ordinal as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

### Ordinal in Arithmetic

<!-- test: enum-ordinal.arithmetic -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	let c = Color.blue
	let result = try c.ordinal + 10 otherwise panic("out of range")
	if result == 12 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

### Bare Enum Case in Arithmetic Yields int

An enum case used directly as an arithmetic operand (no `.ordinal`) is its
ordinal — an integer — so the `*` / `+` result is `int`, NOT the enum type. The
result must flow into an int-typed parameter (here a table index): a row-major
table lookup `state * COUNT + col` is the canonical DFA-transition-table idiom.
If the binop result kept the operand's enum type, the `lookup(index Idx)` call
would reject it.

<!-- test: enum-ordinal.bare-case-arithmetic-index -->
```maxon
typealias Idx = int(0 to u64.max) implements ElementIndex

typealias IdxArray = Array with Idx

enum Col
	a
	b
	c
	COUNT
end 'Col'

enum Row
	x
	y
	COUNT
end 'Row'

function lookup(table IdxArray, index Idx) returns Idx
	return try table.get(index) otherwise 0
end 'lookup'

function main() returns ExitCode
	var table = IdxArray.create(0)
	var i = 0 as Idx
	while i < 100 'fill'
		table.push(i)
		i = i + 1
	end 'fill'
	let col = Col.b
	let idx = Row.y * Col.COUNT + col
	return try lookup(table, index: idx) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

### Ordinal from Function

<!-- test: enum-ordinal.from-function -->
```maxon
enum Priority
	low
	medium
	high
end 'Priority'

typealias OrdinalValue = int(0 to 100)

function getOrdinal(p Priority) returns OrdinalValue
	return try p.ordinal as OrdinalValue otherwise panic("out of range")
end 'getOrdinal'

function main() returns ExitCode
	let p = Priority.high
	if getOrdinal(p) == 2 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

### Ordinal on Simple Enum

`.ordinal` is available on all enums.

<!-- test: enum-ordinal.error-enum-ordinal -->
```maxon
enum Shape
	circle
	square
end 'Shape'

function main() returns ExitCode
	let s = Shape.square
	return try s.ordinal as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

### An accessor read off a struct FIELD of enum type

⛔⛔ **THE THREE ACCESSORS ARE MEMBERS OF THE VALUE, SO A FIELD HOLDING ONE SERVES THEM TOO — and the compiler
refused that on its own source.** `token.kind.rawValue` (`Compiler/Lexer.maxon:336`, where `kind` is
declared `as TokenKind`) was `E2015: a field access through 'Token.kind', which is declared 'int' and not
a struct`. The message is true of the ERASURE — a declared enum erases to an integer, which is why
`typeTagName` prints its `named` tag as `int` — and false of the program: the field-chain walk had
consumed `rawValue` as if it were a second FIELD and asked what struct it lived in.

⭐ **THE MACHINERY WAS ALL THERE; ONLY THE ROUTING WAS MISSING.** `match b.c`, `b.c == Color.green` and
`let x = b.c` followed by `x.name` all already worked, because the loaded field value carries the
enum's `named(X)` tag. What did not work was reading the accessor directly off the field, and the cure
is the rule the walk already states for a `.member(` call: **a member that is not a FIELD ends the
chain** — the caller loads the field and the accessor is read off the loaded value, through the same
`emitEnumInstanceAccessor` the binding spelling (`s.ordinal`) and the type-qualified spelling
(`Op.doubleOp.rawValue`) hand their tag to. Three spellings, one answer.

⚠ **A `(` STILL MEANS A METHOD**, so an enum's real method is untouched: the admission rule excludes a
call, exactly as the type-qualified door does. And the field's DECLARED type is what decides — a struct
field is not diverted, which the last case below pins with a field literally named `name`.

<!-- test: enum-ordinal.accessors-on-a-struct-field -->
All three accessors, off a field of an int-backed enum, where `.ordinal` and `.rawValue` differ.
```maxon
enum Status
	ok = 200
	notFound = 404
end 'Status'

type Holder
	export let s as Status

	static function create(s Status) returns Self
		return Self{s: s}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Status.notFound)
	print("name={h.s.name} ord={h.s.ordinal} raw={h.s.rawValue}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
name=notFound ord=1 raw=404
```

<!-- test: enum-ordinal.accessor-through-a-two-hop-field-chain -->
The chain still WALKS every struct field; it stops only at the enum-typed one, so a hop through an
intermediate struct is unchanged.
```maxon
enum Color
	red
	green
end 'Color'

type Inner
	export let c as Color

	static function create(c Color) returns Self
		return Self{c: c}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create(inner Inner) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(Inner.create(Color.red))
	print("chained={o.inner.c.name} ord={o.inner.c.ordinal}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
chained=red ord=0
```

<!-- test: enum-ordinal.a-struct-field-spelled-name-is-still-a-field -->
⭐ **THE DISJOINTNESS CASE, and it is the one that says the divert is keyed on the field's TYPE rather
than on the member's spelling.** `h.n.name` reads an ordinary `Integer` field that happens to be called
`name`, in the same program as `h.s.name` reading an enum accessor. Key the divert on the member and
this program answers `Named` for the second one.
```maxon
typealias Integer = int(i64.min to i64.max)

enum Status
	ok = 200
	notFound = 404
end 'Status'

type Named
	export let name as Integer

	static function create(name Integer) returns Self
		return Self{name: name}
	end 'create'
end 'Named'

type Holder
	export let s as Status
	export let n as Named

	static function create(s Status, n Named) returns Self
		return Self{s: s, n: n.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(Status.notFound, n: Named.create(7))
	print("enumAccessor={h.s.name} plainField={h.n.name}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
enumAccessor=notFound plainField=7
```

<!-- test: enum-ordinal.ordinal-is-an-element-index -->
`.ordinal` is the position of a case, never negative, and it is typed `ElementIndex`, so it indexes an array with no cast.
```maxon
enum Color
	red
	green
	blue
end 'Color'

function colorFor(n Count) returns Color
	if n > 1 'second'
		return Color.blue
	end 'second'
	return Color.green
end 'colorFor'

function main() returns ExitCode
	let table = [10 as Count, 20 as Count, 30 as Count]
	let c = colorFor(CommandLine.args().count())
	let at = try table.get(c.ordinal) otherwise 0
	return try at as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
20
```

<!-- test: enum-ordinal.error.an-ordinal-is-not-a-narrower-alias -->
An `ElementIndex` is its own type: handing it to a narrower alias is the mismatch every two aliases are, and `as` is the door.
```maxon
typealias Small = int(0 to 100)

enum Color
	red
	green
end 'Color'

function take(v Small) returns Small
	return v
end 'take'

function colorFor(n Count) returns Color
	if n > 1 'second'
		return Color.green
	end 'second'
	return Color.red
end 'colorFor'

function main() returns ExitCode
	let c = colorFor(2)
	return take(c.ordinal) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/enum-ordinal/enum-ordinal.error.an-ordinal-is-not-a-narrower-alias.maxon:22:9: argument type mismatch for 'v': expected 'Small', got 'Count' — 'Small' does not hold every value of 'Count': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: enum-ordinal.rawvalue-of-an-integer-enum-is-a-full-range-int -->
An integer-backed enum's `.rawValue` is a `FullRangeInt`, the backing type the raw values decide, so it reaches a `FullRangeInt` slot with no cast and any narrower alias only through `as`.
```maxon
typealias Small = int(0 to 100)

enum Step
	small = 10
	large = 90
end 'Step'

function stepFor(n Count) returns Step
	if n > 1 'second'
		return Step.large
	end 'second'
	return Step.small
end 'stepFor'

function total(v FullRangeInt) returns FullRangeInt
	return try v + v otherwise panic("out of range")
end 'total'

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	let s = stepFor(CommandLine.args().count())
	let doubled = total(try s.rawValue as FullRangeInt otherwise panic("out of range"))
	return try (take(try s.rawValue as Small otherwise panic("out of range")) as ExitCode) + (doubled as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: enum-ordinal.error.a-rawvalue-is-not-a-narrower-alias -->
The backing type is `FullRangeInt` and no narrower alias: the mismatch names it.
```maxon
typealias Small = int(0 to 100)

enum Step
	small = 10
	large = 90
end 'Step'

function take(v Small) returns Small
	return v
end 'take'

function stepFor(n Count) returns Step
	if n > 1 'second'
		return Step.large
	end 'second'
	return Step.small
end 'stepFor'

function main() returns ExitCode
	let s = stepFor(2)
	return take(s.rawValue) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/enum-ordinal/enum-ordinal.error.a-rawvalue-is-not-a-narrower-alias.maxon:22:9: argument type mismatch for 'v': expected 'Small', got 'Count' — 'Small' does not hold every value of 'Count': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```
