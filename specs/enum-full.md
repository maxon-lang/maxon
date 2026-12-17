---
feature: enum-full
status: experimental
keywords: [enum, enumeration, associated values]
category: type-system
---

# Enums

## Documentation

# Enums

Enums define a type with a fixed set of named variants called cases. Maxon enums support simple enums and enums with associated values.

### Simple Enums

The simplest form of enum defines named cases with no additional data:

```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'
```

Create enum values using dot notation:

```maxon
let dir = Direction.north
```

### Associated Values

Cases can carry additional data called associated values:

```maxon
typealias ID = int(i64.min to i64.max)

union Result
	success(value ID)
	failure(code ID, message String)
	pending
end 'Result'
```

Contype cases with associated values:

```maxon
let r1 = Result.success(42)

let r2 = Result.failure(404, message: "Not found")

let r3 = Result.pending
```

### Pattern Matching with Value Extraction

Use `match` statements to extract associated values from enum cases:

```maxon
match result 'handle'
	success(value) then return value
	failure(code, msg) then print(msg)
	pending then print("waiting...")
end 'handle'
```

Each binding name becomes a local variable within the case body, with the type inferred from the enum case definition.

### Discarding Associated Values

When matching a case with associated values, you can discard them in two ways:

Use `_` to explicitly discard:

```maxon
match container 'check'
	value then return 1
	empty then return 0
end 'check'
```

Or omit the parentheses entirely when you don't need the associated value:

```maxon
match container 'check'
	value then return 1
	empty then return 0
end 'check'
```

Both forms match the case without binding the associated value to a variable.

Match expressions also support value extraction using `gives`:

```maxon
let extracted = match container 'get'
	empty gives 0
	value(n) gives n
end 'get'
```

### Enum Methods

Enums can have methods, similar to structs:

```maxon
enum Direction
	north
	south
	east
	west

	function opposite() returns Direction
		match self 'check'
			north then return Direction.south
			south then return Direction.north
			east then return Direction.west
			west then return Direction.east
		end 'check'
	end 'opposite'

	function isVertical() returns bool
		let result = match self 'check'
			north gives true
			south gives true
			east gives false
			west gives false
		end 'check'
		return result
	end 'isVertical'
end 'Direction'
```

Call methods using instance-dot-method syntax:

```maxon
let dir = Direction.north

let opp = dir.opposite() // Direction.south

let vert = dir.isVertical() // true
```

## Tests

<!-- test: simple-enum -->
```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'

function main() returns ExitCode
	let dir = Direction.north
	let result = match dir 'check'
		north gives 1
		south gives 0
		east gives 0
		west gives 0
	end 'check'
	return result
end 'main'
```
```exitcode
1
```

<!-- test: enum-assignment -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	var c = Color.red
	c = Color.blue
	let result = match c 'check'
		red gives 0
		green gives 0
		blue gives 1
	end 'check'
	return result
end 'main'
```
```exitcode
1
```

<!-- test: enum-not-equal -->
```maxon
enum Status
	pending
	active
	done
end 'Status'

function main() returns ExitCode
	let s = Status.pending
	let result = match s 'check'
		active gives 0
		pending gives 1
		done gives 1
	end 'check'
	return result
end 'main'
```
```exitcode
1
```

<!-- test: enum-comparison -->
```maxon
enum Status
	pending
	active
	done
end 'Status'

function main() returns ExitCode
	let s1 = Status.pending
	match s1 'check'
		pending then return 1
		active then return 0
		done then return 0
	end 'check'
end 'main'
```
```exitcode
1
```

<!-- test: enum-function-param -->
```maxon
enum Status
	on
	off
end 'Status'

function isOn(s Status) returns bool
	let result = match s 'check'
		on gives true
		off gives false
	end 'check'
	return result
end 'isOn'

function main() returns ExitCode
	let status = Status.on
	if isOn(status) 'test'
		return 1
	end 'test'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: enum-return-type -->
```maxon
enum Result
	success
	failure
end 'Result'

function getResult(succeed bool) returns Result
	if succeed 'check'
		return Result.success
	end 'check'
	return Result.failure
end 'getResult'

function main() returns ExitCode
	let r = getResult(true)
	let result = match r 'handle'
		success gives 1
		failure gives 0
	end 'handle'
	return result
end 'main'
```
```exitcode
1
```

<!-- test: associated-value-construction -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.value(42)
	match c 'check'
		value then return 1
		empty then return 0
	end 'check'
end 'main'
```
```exitcode
1
```

<!-- test: associated-value-function-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function process(c Container) returns Integer
	match c 'handle'
		empty then return 0
		value(n) then return n
	end 'handle'
end 'process'

function main() returns ExitCode
	let c = Container.value(42)
	return try process(c) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: associated-value-function-param-empty -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function process(c Container) returns Integer
	match c 'handle'
		empty then return 0
		value(n) then return n
	end 'handle'
end 'process'

function main() returns ExitCode
	let c = Container.empty
	return try process(c) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: associated-value-function-return -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Result
	success(value Integer)
	failure(code Integer)
end 'Result'

function getResult(succeed bool) returns Result
	if succeed 'check'
		return Result.success(42)
	end 'check'
	return Result.failure(99)
end 'getResult'

function main() returns ExitCode
	let r = getResult(true)
	match r 'handle'
		success(v) then return try v as ExitCode otherwise panic("out of range")
		failure(c) then return try c as ExitCode otherwise panic("out of range")
	end 'handle'
end 'main'
```
```exitcode
42
```

<!-- test: associated-value-function-param-multi -->
```maxon

typealias Integer = int(i64.min to i64.max)

union TwoParts
	none
	values(a Integer, b Integer)
end 'TwoParts'

function sum(p TwoParts) returns Integer
	match p 'handle'
		none then return 0
		values(a, b) then return try a + b otherwise panic("out of range")
	end 'handle'
end 'sum'

function main() returns ExitCode
	let p = TwoParts.values(10, b: 20)
	return try sum(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: associated-value-named-second-arg -->
```maxon

typealias Integer = int(i64.min to i64.max)

union TwoParts
	none
	values(a Integer, b Integer)
end 'TwoParts'

function sum(p TwoParts) returns Integer
	match p 'handle'
		none then return 0
		values(a, b) then return try a + b otherwise panic("out of range")
	end 'handle'
end 'sum'

function main() returns ExitCode
	let p = TwoParts.values(10, b: 20)
	return try sum(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: error.associated-value-positional-second-arg -->
⚠ **A DEDICATED CODE, AT THE ARGUMENT.** This is not reported as a general `E3005` type mismatch at the
CALLEE: the rule has a dedicated code (`E2053 ParserCallArgMissingLabel`, which every call site shares),
anchored at the ARGUMENT the author has to move. A dedicated code is greppable and a general one is not, and the anchor is where the fix goes.
```maxon

typealias Integer = int(i64.min to i64.max)

union TwoParts
	none
	values(a Integer, b Integer)
end 'TwoParts'

function main() returns ExitCode
	let _p = TwoParts.values(10, 20)
	return 0
end 'main'
```
```maxoncstderr
error E2053: <fragment>:11:31: the second and later arguments must be named ('name: value')
```

<!-- test: error.associated-value-unknown-param -->
⚠ **THE NOUN IS THE POINT.** A payload is a positional slot of ONE CASE, not a
member of the union. `unknown parameter name` (E3003) is the code for a name with no binding in
scope, and calling it a FIELD points the fix at the
wrong declaration. The compiler names the case, and the code (`E3144`) says which of the two mistakes this is.
```maxon

typealias Integer = int(i64.min to i64.max)

union TwoParts
	none
	values(a Integer, b Integer)
end 'TwoParts'

function main() returns ExitCode
	let _p = TwoParts.values(10, z: 20)
	return 0
end 'main'
```
```maxoncstderr
error E3144: <fragment>:11:31: case 'values' of `union TwoParts` has no payload named 'z'
```

<!-- test: associated-value-array-push -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Item
	empty
	value(n Integer)
end 'Item'

typealias ItemArray = Array with Item

function main() returns ExitCode
	var items = ItemArray.create(0)
	items.push(Item.value(10))
	items.push(Item.value(20))
	items.push(Item.empty)
	let first = items.get(0)
	match first 'check'
		empty then return 0
		value(n) then return try n as ExitCode otherwise panic("out of range")
	end 'check'
end 'main'
```
```exitcode
10
```

<!-- test: associated-value-for-iterator -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Item
	empty
	value(n Integer)
end 'Item'

typealias ItemArray = Array with Item

function main() returns ExitCode
	var items = ItemArray.create(0)
	items.push(Item.value(10))
	items.push(Item.value(20))
	items.push(Item.value(12))
	var total = 0 as Integer
	for item in items 'loop'
		match item 'add'
			empty then break
			value(n) then total = try total + n otherwise panic("out of range")
		end 'add'
	end 'loop'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: associated-value-for-iterator-mixed -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Slot
	none
	val(n Integer)
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var slots = SlotArray.create(0)
	slots.push(Slot.val(5))
	slots.push(Slot.none)
	slots.push(Slot.val(3))
	var total = 0 as Integer
	for e in slots 'loop'
		match e 'check'
			none then total = try total + 100 otherwise panic("out of range")
			val(n) then total = try total + n otherwise panic("out of range")
		end 'check'
	end 'loop'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
108
```

<!-- test: associated-value-for-iterator-single -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Box
	empty
	full(n Integer)
end 'Box'

typealias BoxArray = Array with Box

function main() returns ExitCode
	var boxes = BoxArray.create(0)
	boxes.push(Box.full(42))
	var result = 0 as Integer
	for b in boxes 'loop'
		match b 'check'
			empty then result = 0
			full(n) then result = n
		end 'check'
	end 'loop'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: enum-method -->
```maxon
enum Direction
	north
	south

	function isNorth() returns bool
		let result = match self 'check'
			north gives true
			south gives false
		end 'check'
		return result
	end 'isNorth'
end 'Direction'

function main() returns ExitCode
	let d = Direction.north
	if d.isNorth() 'test'
		return 1
	end 'test'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: enum-method-returns-enum -->
```maxon
enum Toggle
	on
	off

	function flip() returns Toggle
		let result = match self 'check'
			on gives Toggle.off
			off gives Toggle.on
		end 'check'
		return result
	end 'flip'
end 'Toggle'

function main() returns ExitCode
	let t = Toggle.on
	let flipped = t.flip()
	let result = match flipped 'check'
		off gives 1
		on gives 0
	end 'check'
	return result
end 'main'
```
```exitcode
1
```

<!-- test: enum-method-export-same-file -->
```maxon
enum Toggle
	on
	off

	function isOn() returns bool
		return match self 'check'
			on gives true
			off gives false
		end 'check'
	end 'isOn'
end 'Toggle'

function main() returns ExitCode
	let t = Toggle.on
	if t.isOn() 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: enum-method-private-helper -->
```maxon
enum Signal
	red
	green
	yellow

	function isStop() returns bool
		return match self 'check'
			red gives true
			green gives false
			yellow gives false
		end 'check'
	end 'isStop'

	function action() returns bool
		return self.isStop()
	end 'action'
end 'Signal'

function main() returns ExitCode
	let s = Signal.red
	if s.action() 'isRed'
		return 1
	end 'isRed'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: enum-method-export-cross-file -->
```maxon
// --- file: signal/signal.maxon
export enum Signal
	on
	off

	export function isOn() returns bool
		return match self 'check'
			on gives true
			off gives false
		end 'check'
	end 'isOn'
end 'Signal'

// --- file: main.maxon
function main() returns ExitCode
	let s = signal.Signal.on
	if s.isOn() 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: error.enum-method-non-exported-cross-file -->
```maxon
// --- file: signal/signal.maxon
export enum Signal
	on
	off

	function isOn() returns bool
		return match self 'check'
			on gives true
			off gives false
		end 'check'
	end 'isOn'
end 'Signal'

// --- file: main.maxon
function main() returns ExitCode
	let s = signal.Signal.on
	if s.isOn() 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```maxoncstderr
error E3008: specs/enum-full/error.enum-method-non-exported-cross-file.maxon:18:7: 'Signal.isOn' is not exported from module signal: mark it 'export' to use it from the project root
```

<!-- test: union-method-no-assoc-values -->
```maxon
union Status
	pending
	active
	closed

	function isActive() returns bool
		return match self 'check'
			pending gives false
			active gives true
			closed gives false
		end 'check'
	end 'isActive'
end 'Status'

function main() returns ExitCode
	let s = Status.active
	if s.isActive() 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: union-method-with-assoc-values -->
```maxon

typealias Code = int(0 to 1000)

union Outcome
	ok
	failure(code Code)

	function statusCode() returns Code
		return match self 'check'
			ok gives 0
			failure(code) gives code
		end 'check'
	end 'statusCode'
end 'Outcome'

function main() returns ExitCode
	let o = Outcome.failure(42)
	return try o.statusCode() as ExitCode otherwise panic("o.statusCode() is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: union-method-export-cross-file -->
```maxon
// --- file: outcome/outcome.maxon

public typealias Code = int(0 to 1000)

export union Outcome
	ok
	failure(code Code)

	export function statusCode() returns Code
		return match self 'check'
			ok gives 0
			failure(code) gives code
		end 'check'
	end 'statusCode'
end 'Outcome'

// --- file: main.maxon
function main() returns ExitCode
	let o = outcome.Outcome.failure(7)
	return try o.statusCode() as ExitCode otherwise panic("o.statusCode() is not an exit code")
end 'main'
```
```exitcode
7
```

<!-- test: error.duplicate-case -->
```maxon
enum Color
	red
	red
end 'Color'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3030: specs/enum-full/error.duplicate-case.maxon:4:2: duplicate enum case: 'red'
```

<!-- test: error.unknown-enum-case -->
```maxon
enum Color
	red
	blue
end 'Color'

function main() returns ExitCode
	let _c = Color.green
	return 0
end 'main'
```
```maxoncstderr
error E3034: specs/enum-full/error.unknown-enum-case.maxon:8:11: unknown enum case: 'green'
```

<!-- test: error.associated-value-wrong-count -->
A surplus argument is the SAME mistake one door over — the second argument carries no label — so it is the
same `E2053` at the same anchor, and `error.associated-value-positional-second-arg` carries the reason.
```maxon

typealias Integer = int(i64.min to i64.max)

union Result
	success(value Integer)
	failure
end 'Result'

function main() returns ExitCode
	let _r = Result.success(1, 2)
	return 0
end 'main'
```
```maxoncstderr
error E2053: <fragment>:11:29: the second and later arguments must be named ('name: value')
```

<!-- test: error.associated-value-type-mismatch -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let _c = Container.value("hello")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.associated-value-type-mismatch.maxon:10:34: type mismatch: 'expected Integer, got String'
```

<!-- test: match-enum-binding-simple -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.value(42)
	match c 'extract'
		empty then return 0
		value(n) then return try n as ExitCode otherwise panic("out of range")
	end 'extract'
end 'main'
```
```exitcode
42
```

<!-- test: match-enum-binding-multiple -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Result
	success(value Integer)
	failure(code Integer)
end 'Result'

function main() returns ExitCode
	let r = Result.failure(99)
	match r 'handle'
		success(v) then return try v as ExitCode otherwise panic("out of range")
		failure(c) then return try c as ExitCode otherwise panic("out of range")
	end 'handle'
end 'main'
```
```exitcode
99
```

<!-- test: match-expr-enum-binding -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.value(10)
	let result = match c 'get'
		empty gives 0
		value(n) gives try n * 2 otherwise panic("out of range")
	end 'get'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
20
```

<!-- test: match-enum-no-binding -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.empty
	match c 'check'
		empty then return 1
		value(n) then return try n as ExitCode otherwise panic("out of range")
	end 'check'
end 'main'
```
```exitcode
1
```

<!-- test: error.match-enum-wrong-binding-count -->
Both arity directions — too many bindings and too few — carry `E3035` at the CASE name, and the sentence
says which way it disagrees, naming both counts.
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.value(42)
	match c 'extract'
		value(a, b) then return a
	end 'extract'
end 'main'
```
```maxoncstderr
error E3035: <fragment>:12:3: wrong binding count: 'value' expects 1 associated value(s), got 2
```

<!-- test: error.match-enum-unknown-case -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.value(42)
	match c 'extract'
		unknown(x) then return x
	end 'extract'
end 'main'
```
```maxoncstderr
error E3034: specs/enum-full/error.match-enum-unknown-case.maxon:13:3: unknown union case: 'unknown'
```

<!-- test: error.match-discarded-bindings -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.value(42)
	match c 'check'
		empty then return 1
		value(_) then return 0
	end 'check'
end 'main'
```
```maxoncstderr
error E3081: specs/enum-full/error.match-discarded-bindings.maxon:14:3: use 'value' instead of 'value(_)' to ignore associated values
```

<!-- test: implicit-string-backed -->
<!-- skip: language difference: minimaxon does not yet read an enum whose cases are written as string or character literals, until after the cutover (docs/DIFFERENCES.md: After the cutover: an enum whose cases are written as string or character literals) -->
```maxon
enum StringBacked
	"North"
	"South"
	"East"
end 'StringBacked'

function main() returns ExitCode
	let dir = StringBacked.North
	let result = match dir 'check'
		North gives 1
		South gives 0
		East gives 0
	end 'check'
	return result
end 'main'
```
```exitcode
1
```

<!-- test: implicit-char-backed -->
<!-- skip: language difference: minimaxon does not yet read an enum whose cases are written as string or character literals, until after the cutover (docs/DIFFERENCES.md: After the cutover: an enum whose cases are written as string or character literals) -->
```maxon
enum CharBacked
	'N'
	'S'
	'E'
end 'CharBacked'

function main() returns ExitCode
	let dir = CharBacked.N
	let result = match dir 'check'
		N gives 1
		S gives 0
		E gives 0
	end 'check'
	return result
end 'main'
```
```exitcode
1
```

<!-- test: explicit-char-backed -->
```maxon
enum Direction
	North = 'n'
	South = 's'
	East = 'e'
end 'Direction'

function main() returns ExitCode
	let d = Direction.North
	let result = match d 'check'
		North gives 1
		South gives 0
		East gives 0
	end 'check'
	return result
end 'main'
```
```exitcode
1
```

<!-- test: explicit-string-raw-value-decodes-escapes -->
### An explicit string raw value is read like every other string literal
`\{` and `\}` are the literal braces (see string-interpolation.md) and `\n` is a newline, in a raw
value exactly as in an expression, and one reader decodes both arms. Keeping the raw token slice for a
string raw value (while decoding a char raw value) would make `"\{"` reach the binary as TWO bytes — and
the compiler's own `Lexer.maxon` names its `{` token that way, so every diagnostic naming it would print `\{` under
a compiler built one way and `{` under one built the other: a self-hosting fixed-point violation the
byte-identical gate cannot see.
```maxon
enum Tok
	leftBrace = "\{"
	rightBrace = "\}"
	twoLines = "a\nb"
end 'Tok'

function main() returns ExitCode
	print("[{Tok.leftBrace.rawValue}] {Tok.leftBrace.rawValue.byteLength()}\n")
	print("[{Tok.rightBrace.rawValue}] {Tok.rightBrace.rawValue.byteLength()}\n")
	print("[{Tok.twoLines.rawValue}] {Tok.twoLines.rawValue.byteLength()}\n")
	return 0
end 'main'
```
```stdout
[{] 1
[}] 1
[a
b] 3
```

<!-- test: float-backed -->
```maxon
enum FloatBacked
	North = 1.1
	South = 2.2
	East = 3.3
end 'FloatBacked'

function main() returns ExitCode
	let f = FloatBacked.North
	let result = match f 'check'
		North gives 1
		South gives 0
		East gives 0
	end 'check'
	return result
end 'main'
```
```exitcode
1
```

<!-- test: error.duplicate-raw-value -->
```maxon
enum Status
	ok = 200
	success = 200
end 'Status'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3031: specs/enum-full/error.duplicate-raw-value.maxon:4:2: duplicate raw value: '200'
```

<!-- test: error.raw-value-type-mismatch -->
```maxon
enum Status
	ok = 100
	fail = "error"
end 'Status'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.raw-value-type-mismatch.maxon:4:2: raw value type mismatch: 'expected int, got String'
```

<!-- test: error.mixed-backing-types -->
```maxon
enum Mixed
	first = 1
	second = "two"
end 'Mixed'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.mixed-backing-types.maxon:4:2: raw value type mismatch: 'expected int, got String'
```

<!-- test: fromName-associated-compile-time -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.fromName("value", 42)
	match c 'check'
		value(n) then return try n as ExitCode otherwise panic("out of range")
		empty then return 0
	end 'check'
end 'main'
```
```exitcode
42
```

<!-- test: fromName-associated-empty-case -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = try Container.fromName("empty") otherwise Container.value(99)
	match c 'check'
		empty then return 1
		value then return 0
	end 'check'
end 'main'
```
```exitcode
1
```

<!-- test: error.fromName-invalid-case -->
```maxon
enum Direction
	north
	south
end 'Direction'

function main() returns ExitCode
	let _d = try Direction.fromName("invalid_case_name_that_does_not_exist") otherwise Direction.north
	return 0
end 'main'
```
```maxoncstderr
error E3034: specs/enum-full/error.fromName-invalid-case.maxon:8:25: unknown enum case: 'invalid_case_name_that_does_not_exist'
```

<!-- test: error.fromName-wrong-arg-count -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let _c = try Container.fromName("value") otherwise Container.value(0)
	return 0
end 'main'
```
```maxoncstderr
error E3036: specs/enum-full/error.fromName-wrong-arg-count.maxon:10:25: wrong argument count: 'case 'value' requires 1 associated value(s)'
```

<!-- test: fromName-associated-runtime-empty -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function getName() returns String
	return "empty"
end 'getName'

function main() returns ExitCode
	let name = getName()
	let c = try Container.fromName(name) otherwise Container.value(99)
	match c 'check'
		empty then return 1
		value then return 0
	end 'check'
end 'main'
```
```exitcode
1
```

<!-- test: error.fromRawValue-associated-values -->
```maxon

typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let _c = try Container.fromRawValue(0) otherwise Container.empty
	return 0
end 'main'
```
```maxoncstderr
error E3034: specs/enum-full/error.fromRawValue-associated-values.maxon:11:15: unknown union case: 'fromRawValue'
```

### An undefined call feeding `fromName` or `fromRawValue` is named by E3004 first

A call no file declares is reported as E3004 and its result is typed `unresolved` — a DEFERRAL, not
a type. Every door that meets one must neither refuse nor complain, because a refusal here ends the
file's parse before the undefined call is ever reported, and a complaint would be a second diagnostic
about the one call: the program is then told that a `string` or an `int` was expected, on a line that is
correct, as well as the line that is wrong. Both enum lookup members are such a door, and each reports
the E3004 that causes it and nothing else.

<!-- test: error.fromName-argument-is-an-undefined-call -->
```maxon
enum Direction
	north
	south
end 'Direction'

function main() returns ExitCode
	let _d = try Direction.fromName(nosuchFn()) otherwise Direction.north
	return 0
end 'main'
```
```maxoncstderr
error E3004: specs/enum-full/error.fromName-argument-is-an-undefined-call.maxon:8:34: call to undefined function 'nosuchFn'
```

<!-- test: error.fromRawValue-argument-is-an-undefined-call -->
```maxon
enum Direction
	north = 1
	south = 2
end 'Direction'

function main() returns ExitCode
	let _d = try Direction.fromRawValue(nosuchFn()) otherwise Direction.north
	return 0
end 'main'
```
```maxoncstderr
error E3004: specs/enum-full/error.fromRawValue-argument-is-an-undefined-call.maxon:8:38: call to undefined function 'nosuchFn'
```

<!-- test: enum-member-constant -->
```maxon
enum Color
	Red
	Green
	Blue
end 'Color'

let DEFAULT_COLOR = Color.Green

function main() returns ExitCode
	match DEFAULT_COLOR 'check'
		Red then return 1
		Green then return 2
		Blue then return 3
	end 'check'
end 'main'
```
```exitcode
2
```

<!-- test: match-enum-binding-string -->
```maxon

typealias Integer = int(i64.min to i64.max)

union StringResult
	ok(value Integer)
	err(message String)
end 'StringResult'

function main() returns ExitCode
	let r = StringResult.err("bad")
	match r 'handle'
		ok(v) then return try v as ExitCode otherwise panic("out of range")
		err(msg) then return try msg.byteLength() as ExitCode otherwise panic("out of range")
	end 'handle'
end 'main'
```
```exitcode
3
```

<!-- test: match-enum-binding-struct -->
```maxon

typealias Integer = int(i64.min to i64.max)

type EnumPoint
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'EnumPoint'

union Shape
	circle(radius Integer)
	rect(origin EnumPoint)
end 'Shape'

function main() returns ExitCode
	let s = Shape.rect(EnumPoint.create(10, y: 20))
	match s 'handle'
		circle(r) then return try r as ExitCode otherwise panic("out of range")
		rect(p) then return try p.x + p.y otherwise panic("out of range")
	end 'handle'
end 'main'
```
```exitcode
30
```
