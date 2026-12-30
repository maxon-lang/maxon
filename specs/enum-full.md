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

<!-- test: enum-full.match-discarded-bindings-are-accepted -->
A `match` arm that writes `value(_)` where `value` would do is accepted (maxon's style rule E3081 is not checked here): the arm is taken for `value(42)` and the program returns `0`.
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
```exitcode
0
```

<!-- test: implicit-string-backed -->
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

<!-- test: error.arithmetic-of-an-enum-value-outside-the-alias-it-goes-to -->
An enum value read as a number is any raw value of its cases, so arithmetic over it is held to its place by all of them: an
index, a result, a divisor, a raw value the enum counts itself, and a branch that gives the enum.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Four = FixedArray with 4 Count

enum Wide
	zero = 0
	big = 98

	function next() returns Index
		return self + 1
	end 'next'
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Five
	a
	b
	c
	d
	e
end 'Five'

function indexed(v Wide, t Four) returns Count
	return t.get((v + 1) as ElementIndex)
end 'indexed'

function divided(v Low) returns Word
	return 10 / (v + 1)
end 'divided'

function negated(v Low) returns Index
	return -v
end 'negated'

function counted(v Five, t Four) returns Count
	return t.get((v * 1) as ElementIndex)
end 'counted'

function ordered(v Ordering) returns Index
	return v + 2
end 'ordered'

function branched(v Wide, w Wide, first bool) returns Index
	return (v if first else w) + 1
end 'branched'

function main() returns ExitCode
	let t = Four.create(value: 7)
	print("{indexed(Wide.big, t: t)} {Wide.big.next()} {divided(Low.minus)} {negated(Low.minus)}\n")
	print("{counted(Five.e, t: t)} {ordered(5.compare(3))} {branched(Wide.big, w: Wide.zero, first: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-outside-the-alias-it-goes-to.maxon:13:15: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-outside-the-alias-it-goes-to.maxon:31:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-outside-the-alias-it-goes-to.maxon:35:12: the divisor of '/' may be 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-outside-the-alias-it-goes-to.maxon:43:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-outside-the-alias-it-goes-to.maxon:47:11: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-outside-the-alias-it-goes-to.maxon:51:29: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.a-variable-keeps-the-range-of-the-enum-value-assigned-to-it -->
A variable of an integer alias that an enum value is assigned to holds any raw value of the enum.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Four = FixedArray with 4 Count

enum Wide
	zero = 0
	big = 98
end 'Wide'

function pick(v Wide, t Four) returns Count
	var w = 1 as Word
	w = v
	return t.get(w as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(Wide.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.a-variable-keeps-the-range-of-the-enum-value-assigned-to-it.maxon:14:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: arithmetic-of-an-enum-value-fits-where-every-raw-value-does -->
Where every raw value fits, the arithmetic needs no `try`, and a condition on the number narrows it as one on an integer does.
```maxon
typealias Index = int(0 to 3)

typealias Four = FixedArray with 4 Count

enum Tok
	first = 'a' + 1
	second
end 'Tok'

enum Wide
	two = 2
	three
	big = 98
end 'Wide'

function show(v Index)
	print("{v}\n")
end 'show'

function below(v Wide, t Four) returns Count
	if v + 1 < 5 then return t.get((v * 1) as ElementIndex)
	return 0
end 'below'

function named(v Wide) returns Index
	if v > 3 then return 0
	return v + 1 if v < 3 else v * 1
end 'named'

function main() returns ExitCode
	let t = Tok.second
	print("{t + 97} {Tok.first + 97} {t < 98} {Tok.first == 98}\n")
	show((t - 97) as Index)
	show(Tok.first - 97)
	let f = Four.create(value: 7)
	print("{below(Wide.two, t: f)} {below(Wide.three, t: f)} {below(Wide.big, t: f)}\n")
	print("{named(Wide.two)} {named(Wide.three)} {named(Wide.big)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
196 195 false true
2
1
7 7 0
3 3 0
```

<!-- test: error.a-condition-on-an-enum-value-does-not-outlive-the-value -->
What a condition says of the number behind an enum value holds until the variable or the field has another value.
```maxon
typealias Index = int(0 to 3)

enum Wide
	zero = 0
	big = 98
end 'Wide'

type Holder
	export var kind as Wide

	static function create(kind Wide) returns Self
		return Self{kind: kind}
	end 'create'

	function turn(mutates self)
		kind = Wide.big
	end 'turn'
end 'Holder'

function change(mutates v Wide)
	v = Wide.big
end 'change'

function assigned(v Wide, n Wide) returns Index
	var w = v
	if w > 3 then return 0
	w = n
	return w * 1
end 'assigned'

function mutated(v Wide) returns Index
	var w = v
	if w > 3 then return 0
	change(w)
	return w * 1
end 'mutated'

function field(v Wide, n Wide) returns Index
	var h = Holder.create(v)
	if h.kind > 3 then return 0
	h.kind = n
	return h.kind * 1
end 'field'

function turned(v Wide) returns Index
	var h = Holder.create(v)
	if h.kind > 3 then return 0
	h.turn()
	return h.kind * 1
end 'turned'

function looped(n Wide) returns Index
	var w = Wide.zero
	if w > 3 then return 0
	for _ in 0 upto 2 'each'
		print("{(w * 1) as Index}\n")
		w = n
	end 'each'
	return 0
end 'looped'

function main() returns ExitCode
	print("{assigned(Wide.zero, n: Wide.big)} {mutated(Wide.zero)} {field(Wide.zero, n: Wide.big)} {turned(Wide.zero)}\n")
	return looped(Wide.big)
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.a-condition-on-an-enum-value-does-not-outlive-the-value.maxon:29:11: the result of '*' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a-condition-on-an-enum-value-does-not-outlive-the-value.maxon:36:11: the result of '*' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a-condition-on-an-enum-value-does-not-outlive-the-value.maxon:43:16: the result of '*' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a-condition-on-an-enum-value-does-not-outlive-the-value.maxon:50:16: the result of '*' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a-condition-on-an-enum-value-does-not-outlive-the-value.maxon:57:19: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.computed-raw-values-that-no-integer-type-holds -->
One integer type holds the raw values of an enum, so a computed -1 beside a computed value above `i64.max` is refused at the
case that makes the two meet, once, however the enum is used elsewhere.
```maxon
enum Code
	first = u64.max - 97
	second = 0 - 1
end 'Code'

function rank(c Code) returns ExitCode
	if c.rawValue > 3 then return 1
	return match c 'c'
		first gives 2
		second gives 3
	end 'c'
end 'rank'

function main() returns ExitCode
	return rank(Code.second)
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.computed-raw-values-that-no-integer-type-holds.maxon:4:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.literal-raw-values-that-no-integer-type-holds -->
The same of literals, where the value above `i64.max` is the one that comes second, and nothing follows from it where the
enum is used.
```maxon
enum Code
	first = -1
	second = 18446744073709551615
end 'Code'

function main() returns ExitCode
	print("{Code.second.rawValue} {Code.second > Code.first}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.literal-raw-values-that-no-integer-type-holds.maxon:4:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'first' and 18446744073709551615 of 'second'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.a-raw-value-of-another-module-that-no-integer-type-holds-with-the-others -->
The same of a constant that another module declares.
```maxon
// --- file: limits/limits.maxon
export let highest = u64.max

// --- file: main.maxon
enum Code
	low = -1
	high = limits.highest
end 'Code'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.a-raw-value-of-another-module-that-no-integer-type-holds-with-the-others.maxon:8:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'low' and 18446744073709551615 of 'high'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.a-character-among-raw-values-that-no-integer-type-holds -->
A computed character literal between the two is an integer as any other: the error names the negative value and the one above
`i64.max`.
```maxon
enum Code
	neg = 0 - 1
	ch = 'a' + 0
	big = u64.max - 97
end 'Code'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.a-character-among-raw-values-that-no-integer-type-holds.maxon:5:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551518 of 'big'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.a-case-counts-past-i64-max-beside-a-negative-one -->
A case that counts up above `i64.max` is refused beside a negative one, as a written value is.
```maxon
enum Code
	low = -1
	first = 9223372036854775807
	next
end 'Code'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.a-case-counts-past-i64-max-beside-a-negative-one.maxon:5:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'low' and 9223372036854775808 of 'next'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.a-case-counts-past-u64-max -->
No integer is above `u64.max`, so a case does not count past it.
```maxon
enum Code
	first = 18446744073709551615
	next
end 'Code'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.a-case-counts-past-u64-max.maxon:4:2: raw value type mismatch: 'next' counts up to 18446744073709551616, which is above u64.max; write its raw value
```

<!-- test: error.a-case-counts-past-a-computed-u64-max -->
The same after a computed raw value.
```maxon
enum Code
	first = u64.max - 0
	next
end 'Code'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.a-case-counts-past-a-computed-u64-max.maxon:4:2: raw value type mismatch: 'next' counts up to 18446744073709551616, which is above u64.max; write its raw value
```

<!-- test: error.union-tags-that-no-integer-type-holds -->
One integer type holds the tags of a union too.
```maxon
typealias Amount = int(0 to 10)

union Part
	a(x Amount) = -1
	b = 18446744073709551615
end 'Part'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.union-tags-that-no-integer-type-holds.maxon:6:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'a' and 18446744073709551615 of 'b'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: raw-values-that-span-the-unsigned-or-the-signed-word -->
Raw values from 0 to `u64.max`, and from `i64.min` to `i64.max`, are each the values of one integer type, also where a case
counts up to the last of them.
```maxon
enum Wide
	least = 0
	most = 18446744073709551615
end 'Wide'

enum Signed
	least = -9223372036854775808
	most = 9223372036854775807
end 'Signed'

enum Counted
	before = 18446744073709551614
	last
end 'Counted'

enum SignedCounted
	low = -1
	before = 9223372036854775806
	last
end 'SignedCounted'

function show(w Wide, s Signed, c Counted, d SignedCounted)
	print("{w.rawValue} {s.rawValue} {c.rawValue} {d.rawValue}\n")
end 'show'

function main() returns ExitCode
	show(Wide.least, s: Signed.least, c: Counted.before, d: SignedCounted.low)
	show(Wide.most, s: Signed.most, c: Counted.last, d: SignedCounted.last)
	return 0
end 'main'
```
```stdout
0 -9223372036854775808 18446744073709551614 -1
18446744073709551615 9223372036854775807 18446744073709551615 9223372036854775807
```

<!-- test: from-raw-value-compares-numbers-and-not-words -->
A lookup finds a case by its number: `u64.max` is not the case of -1, nor -1 that of `u64.max`, though the 64 bits are the
same. A number that both types hold is found through either.
```maxon
typealias Natural = int(0 to u64.max)

typealias Whole = int(i64.min to i64.max)

enum Signed
	below = -1
	five = 5
end 'Signed'

enum Wide
	most = 18446744073709551615
	five = 5
end 'Wide'

function signedOfNatural(n Natural) returns String
	let found = try Signed.fromRawValue(n) otherwise return "none"
	return found.name
end 'signedOfNatural'

function signedOfWhole(n Whole) returns String
	let found = try Signed.fromRawValue(n) otherwise return "none"
	return found.name
end 'signedOfWhole'

function wideOfNatural(n Natural) returns String
	let found = try Wide.fromRawValue(n) otherwise return "none"
	return found.name
end 'wideOfNatural'

function wideOfWhole(n Whole) returns String
	let found = try Wide.fromRawValue(n) otherwise return "none"
	return found.name
end 'wideOfWhole'

function main() returns ExitCode
	print("{signedOfNatural(u64.max)} {signedOfNatural(5)} {signedOfWhole(-1)} {signedOfWhole(5)}\n")
	print("{wideOfWhole(-1)} {wideOfWhole(5)} {wideOfNatural(u64.max)} {wideOfNatural(5)}\n")
	return 0
end 'main'
```
```stdout
none five below five
none five most five
```

<!-- test: error.a-constant-of-an-enum-is-held-to-its-raw-value -->
A constant whose value is a case is the raw value of that case wherever it is read as a number: in an index, a result, a
`let`, a divisor, a bound, a sum, a loop that adds it up, another constant, and as a static of a type; one whose value is
chosen is any raw value of the enum.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Words = Array with Word

typealias Four = FixedArray with 4 Count

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

let top = Wide.big

let same = top

let chosen = Wide.big if 1 < 2 else Wide.zero

let down = Low.minus

type Config
	export static let limit = Wide.big

	export static function next() returns Index
		return Config.limit + 1
	end 'next'
end 'Config'

function index(t Four) returns Count
	return t.get((top + 1) as ElementIndex)
end 'index'

function result() returns Index
	return same + 1
end 'result'

function bound() returns Index
	let w = top * 1
	return w
end 'bound'

function divisor() returns Word
	return 10 / (down + 1)
end 'divisor'

function guarded(n Word) returns Index
	if n >= 0 and n < top then return n
	return 0
end 'guarded'

function condition(t Four) returns Count
	return t.get((chosen + 1) as ElementIndex)
end 'condition'

function moved(n Count, t Four) returns Count
	if n < 4 then return t.get((n + top) as ElementIndex)
	return 0
end 'moved'

function movedInArray(n Count, xs Words) returns Word
	if n < xs.count() then return xs.get(n + top)
	return 0
end 'movedInArray'

function added(t Four) returns Count
	var sum = 0 as Count
	for _ in 0 upto 2 'each'
		sum = sum + top
	end 'each'
	return t.get(sum as ElementIndex)
end 'added'

function main() returns ExitCode
	let t = Four.create(value: 7)
	print("{index(t)} {result()} {bound()} {divisor()} {guarded(50)} {condition(t)}\n")
	print("{moved(0, t: t)} {movedInArray(0, xs: [1 as Word])} {added(t)} {Config.next()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:32:23: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3005: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:37:25: Value 99 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
error E3057: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:41:14: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:46:9: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:50:12: the divisor of '/' may be 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:54:36: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:59:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:63:28: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3057: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:68:38: 'xs.get(n + top)' needs n + top < xs.count(), which is not known here: guard it with 'if n + top < xs.count()', or check it with 'try xs.get(n + top) otherwise …'
error E3057: specs/enum-full/error.a-constant-of-an-enum-is-held-to-its-raw-value.maxon:77:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.a-constant-cast-from-a-constant-of-an-enum-is-held-to-its-raw-value -->
```maxon
typealias Index = int(0 to 3)

enum Wide
	zero = 0
	big = 98
end 'Wide'

let top = Wide.big

let next = (top + 1) as Index

function main() returns ExitCode
	print("{next}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.a-constant-cast-from-a-constant-of-an-enum-is-held-to-its-raw-value.maxon:11:22: Value 99 is outside the range of 'Index' (int(0 to 3))
```

<!-- test: error.a-constant-of-an-enum-of-another-module-is-held-to-its-raw-value -->
```maxon
// --- file: lib/lib.maxon
export enum Tok
	zero = 0
	big = 98
end 'Tok'

export let top = Tok.big

// --- file: main.maxon
typealias Four = FixedArray with 4 Count

function main() returns ExitCode
	print("{Four.create(value: 7).get((lib.top + 1) as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.a-constant-of-an-enum-of-another-module-is-held-to-its-raw-value.maxon:14:50: Value 99 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.a-precondition-moved-by-a-constant-of-an-enum-is-proven-of-its-raw-value -->
```maxon
typealias Four = FixedArray with 4 Count

enum Wide
	zero = 0
	big = 98
end 'Wide'

let top = Wide.big

function pick(n Count, t Four) returns Count requires n + top < 102
	return t.get(n as ElementIndex)
end 'pick'

function main() returns ExitCode
	let t = Four.create(value: 7)
	print("{pick(3, t: t)} {pick(4, t: t)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3976: specs/enum-full/error.a-precondition-moved-by-a-constant-of-an-enum-is-proven-of-its-raw-value.maxon:17:30: this call of 'pick' does not prove 'n + top < 102' of its precondition 'requires n + top < 102', where 'n' is '4': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: a-constant-of-an-enum-is-exactly-the-raw-value-of-its-case -->
What fits the raw value of the constant's own case needs no `try`, whatever the other cases are, in a precondition, a loop
invariant, a division, an index and a sum, whether the raw value is written, counted or a constant declared below.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Four = FixedArray with 4 Count

enum Limit
	two = 2
	four = 4
	far = step * 49
end 'Limit'

enum Turn
	first
	second
	third
end 'Turn'

let cap = Limit.four

let least = Limit.two

let second = Turn.second

let far = Limit.far

let step = 2

type Config
	static let top = Limit.two
end 'Config'

function at(n Count) returns Count requires n < cap requires n + second < 5
	return n
end 'at'

function far98(n Word) returns Index requires n >= far and n <= 100
	return n - far
end 'far98'

function main() returns ExitCode
	let t = Four.create(value: 7)
	print("{at(2)} {100 / cap} {t.get((least + 1) as ElementIndex)} {t.get((second + second) as ElementIndex)}\n")
	print("{far98(100)} {(far - 96) as Index} {(Config.top + 1) as Index} {try far + i64.max otherwise 5}\n")
	var i = 0 as Word
	while i < 4 requires i >= 0 and i <= cap 'each'
		print("{t.get(i as ElementIndex)}")
		i = i + 1
	end 'each'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 25 7 7
2 2 3 5
7777
```

<!-- test: error.arithmetic-of-an-enum-value-in-a-parallel-loop-and-in-a-message -->
An enum value that a parallel loop reads or walks, or that a message takes, holds and answers, is any of its raw values.
```maxon
typealias Index = int(0 to 3)

typealias Indexes = Array with Index

export enum Wide
	zero = 0
	big = 98
end 'Wide'

typealias Wides = Array with Wide

service Keeper has stopPolicy Discard
	var held as Wide

	static function create() returns Self
		return Self{held: Wide.zero}
	end 'create'

	export function keep(v Wide)
		print("{(v + 1) as Index}\n")
		held = v
	end 'keep'

	export function answer() returns Wide
		print("{(held + 1) as Index}\n")
		return held
	end 'answer'
end 'Keeper'

function around(w Wide)
	var xs = Indexes.filled(2, value: 0)
	parallel x in xs 'each'
		x = w + 1
	end 'each'
	print("{xs.count()}\n")
end 'around'

function walked(ws Wides) returns Index
	var out = ws.clone()
	parallel w in out 'each'
		print("{(w + 1) as Index}\n")
	end 'each'
	return 0
end 'walked'

function main() returns ExitCode
	around(Wide.big)
	var ws = Wides.create(0)
	ws.push(Wide.big)
	print("{walked(ws)}\n")
	let k = spawn Keeper.create()
	try k.keep(Wide.big) otherwise return 1
	let reply = try await k.answer() otherwise return 1
	print("{(reply + 1) as Index}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-in-a-parallel-loop-and-in-a-message.maxon:21:19: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-in-a-parallel-loop-and-in-a-message.maxon:26:22: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-in-a-parallel-loop-and-in-a-message.maxon:34:9: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-in-a-parallel-loop-and-in-a-message.maxon:42:19: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.arithmetic-of-an-enum-value-in-a-parallel-loop-and-in-a-message.maxon:55:22: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.a-constant-of-an-enum-whose-raw-values-are-refused-is-no-number -->
A constant of an enum whose raw values are refused stands for no number: its reads as one, in an expression and in a
`requires` clause of this module or of another, follow from the refusal and report nothing more, and a call proves nothing of
such a line.
```maxon
// --- file: codes/codes.maxon
export enum Code
	first = -1
	second = 18446744073709551615
end 'Code'

export let far = Code.second

// --- file: main.maxon
typealias Word = int(i64.min to i64.max)

typealias Index = int(0 to 3)

let near = codes.Code.first

function own(i Word) returns Word requires i <= near
	return i
end 'own'

function other(i Word) returns Word requires i + codes.far >= 0
	return i
end 'other'

function sum() returns Index
	return near + 1
end 'sum'

function main() returns ExitCode
	print("{own(5)} {other(-5)} {sum()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: codes/specs/enum-full/error.a-constant-of-an-enum-whose-raw-values-are-refused-is-no-number.maxon:5:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'first' and 18446744073709551615 of 'second'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.the-raw-value-of-a-case-of-an-enum-whose-raw-values-are-refused-is-no-number -->
The raw value of a case of an enum or a union whose raw values are refused is no number, nor is a String of one: its reads,
in a body, in a constant, in the raw values of another enum written or counted, in `fromRawValue`, in a comparison and in
an interpolation, follow from the refusal and report nothing more, and a constant or an enum built from one is refused with it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

enum Mixed
	neg = -1
	big = 18446744073709551615
end 'Mixed'

enum Text
	a = "x"
	b = "x"
end 'Text'

union Tagged
	one(n Word) = -1
	two = 18446744073709551615
end 'Tagged'

enum Wave
	low = 1.5
	high = 1.5
end 'Wave'

let S = Mixed.big.rawValue + 1

let T = Mixed.neg.rawValue as Index

enum Derived
	x = Mixed.neg.rawValue
	y = 5000000000000000000
	z = 18446744073709551615
end 'Derived'

enum Counted
	c = Mixed.big.rawValue
	d
end 'Counted'

let K = Mixed.neg.rawValue

enum Named
	p = K
	q = 18446744073709551615
end 'Named'

function body(m Mixed) returns Index
	let r = m.rawValue
	return r
end 'body'

function payload() returns Index
	return Tagged.one.rawValue
end 'payload'

function unionValue(t Tagged) returns Index
	return t.rawValue
end 'unionValue'

function lookup() returns Index
	let m = try Mixed.fromRawValue(5) otherwise Mixed.neg
	return m.ordinal
end 'lookup'

function text(t Text) returns bool
	return t == "x"
end 'text'

function textRaw(t Text) returns Index
	return t.rawValue.byteLength()
end 'textRaw'

function main() returns ExitCode
	print("{S} {T} {Derived.y.rawValue} {Counted.d.rawValue} {Named.q.rawValue} {body(Mixed.neg)} {Mixed.big.rawValue + 1}\n")
	print("{payload()} {unionValue(Tagged.two)} {lookup()} {text(Text.a)} {textRaw(Text.b)} {Tagged.two.rawValue}\n")
	print("{Derived.y + 1} {Derived.z == 5} {Counted.d * 2} {Wave.low * 2.0} {Wave.high.rawValue}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.the-raw-value-of-a-case-of-an-enum-whose-raw-values-are-refused-is-no-number.maxon:8:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
error E3031: specs/enum-full/error.the-raw-value-of-a-case-of-an-enum-whose-raw-values-are-refused-is-no-number.maxon:13:2: duplicate raw value: 'x'
error E3032: specs/enum-full/error.the-raw-value-of-a-case-of-an-enum-whose-raw-values-are-refused-is-no-number.maxon:18:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'one' and 18446744073709551615 of 'two'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
error E3031: specs/enum-full/error.the-raw-value-of-a-case-of-an-enum-whose-raw-values-are-refused-is-no-number.maxon:23:2: duplicate raw value: '1.5'
```

### Programs of the adversarial reviews

<!-- test: error.h1-enum-assigned -->
A program of the review of constant fits, `review-char/holes/h1-enum-assigned.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, t Four) returns Count
	var w = 1 as Word
	w = v
	return t.get(w as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.h1-enum-assigned.maxon:40:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: h1-enum-condition-crash -->
A program of the review of constant fits, `review-char/holes/h1-enum-condition-crash.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	one = 2
	two = 3
end 'Tok'

function pick(v Tok) returns Word
	if v + 1 < 4 then return 1
	return 2
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.two)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: error.h1-enum-divisor -->
A program of the review of constant fits, `review-char/holes/h1-enum-divisor.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	minus = -1
	zero = 0
end 'Tok'

function pick(v Tok) returns Word
	return 10 / (v + 1)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.minus)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.h1-enum-divisor.maxon:38:12: the divisor of '/' may be 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.h1-enum-operand-oob -->
A program of the review of constant fits, `review-char/holes/h1-enum-operand-oob.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98
end 'Tok'

function pick(v Tok, t Four) returns Count
	return t.get((v + 1) as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(Tok.big, t: Four.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.h1-enum-operand-oob.maxon:38:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.h1-enum-self-return -->
A program of the review of constant fits, `review-char/holes/h1-enum-self-return.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	zero = 0
	big = 98

	function next() returns Index
		return self + 1
	end 'next'
end 'Tok'

function main() returns ExitCode
	print("{Tok.big.next()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.h1-enum-self-return.maxon:37:15: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.h1-ordering -->
A program of the review of constant fits, `review-char/holes/h1-ordering.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

typealias Two = FixedArray with 2 Count

function pick(v Ordering, t Two) returns Count
	return t.get((v * 1) as ElementIndex)
end 'pick'

function main() returns ExitCode
	print("{pick(5.compare(3), t: Two.create(value: 7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.h1-ordering.maxon:35:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 2 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 1)`
```

<!-- test: h1-right-program-refused -->
A program of the review of constant fits, `review-char/holes/h1-right-program-refused.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

enum Tok
	first = 'a' + 1
	second
end 'Tok'

function main() returns ExitCode
	let t = Tok.second
	print("{t + 97} {Tok.first + 97} {t < 98} {Tok.first == 98}\n")
	print("{idx((t - 97) as Index)} {idx(Tok.first - 97)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
196 195 false true
2 1
```

<!-- test: error.raw-num2 -->
A program of the review of constant fits, `review-char/holes/raw-num2.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function idx(v Index) returns Index
	return v
end 'idx'

function run(f MakeIndex) returns Index
	return f()
end 'run'

enum Tok
	first = u64.max - 97
	second = 0 - 1
end 'Tok'

function main() returns ExitCode
	let t = Tok.first
	let u = Tok.second
	print("{t.rawValue} {u.rawValue} {t.rawValue > u.rawValue}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.raw-num2.maxon:34:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'second' and 18446744073709551518 of 'first'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: raw-num3 -->
A program of the review of constant fits, `review-char/holes/raw-num3.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Pat = bits(64)

typealias Pat8 = bits(8)

typealias Byt = int(0 to 255)

typealias Real = float(0.0 to 1.0)

typealias Four = FixedArray with 4 Count

typealias Indexes = Array with Index

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tok
	first = u64.max - 97
	second = 1
end 'Tok'

function main() returns ExitCode
	let t = Tok.first
	let u = Tok.second
	print("{t.rawValue} {Tok.first.rawValue} {t.rawValue > u.rawValue} {t.rawValue / 2}\n")
	let w = t.rawValue as Full
	print("{w}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551518 18446744073709551518 true 9223372036854775759
18446744073709551518
```

<!-- test: error.accumulate -->
A program of the review of constant fits, `review-char2/b/accumulate.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(w Wide) returns Index
	var t = 0 as Word
	for i in 0 upto 2 'l'
		t = t + w
	end 'l'
	return t
end 'f'

function main() returns ExitCode
	print("{f(Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.accumulate.maxon:48:9: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.array-index-arg -->
A program of the review of constant fits, `review-char2/b/array-index-arg.maxon`, is refused: 'xs.get(wideOf(1))' needs wideOf(1) < xs.count(), which is not known here, and a guard that computes it again proves nothing of it: bind what is computed with a 'let' first and guard that, or check it with 'try xs.get(wideOf(1)) otherwise …'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	let xs = [1 as Word, 2, 3, 4]
	print("{xs.get(wideOf(1))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.array-index-arg.maxon:45:16: 'xs.get(wideOf(1))' needs wideOf(1) < xs.count(), which is not known here, and a guard that computes it again proves nothing of it: bind what is computed with a 'let' first and guard that, or check it with 'try xs.get(wideOf(1)) otherwise …'
```

<!-- test: error.async-read -->
A program of the review of constant fits, `review-char2/b/async-read.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function get(n Word) returns Wide
	return wideOf(n)
end 'get'

function main() returns ExitCode
	let p = async get(1)
	let i = ((await p) + 1) as Index
	print("{i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.async-read.maxon:49:26: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.bits -->
A program of the review of constant fits, `review-char2/b/bits.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(w Wide) returns Index
	return w and 127
end 'f'

function main() returns ExitCode
	print("{f(Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.bits.maxon:44:11: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.closure-plain -->
A program of the review of constant fits, `review-char2/b/closure-plain.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let w = wideOf(1)
	print("{run(function() gives w)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.closure-plain.maxon:49:31: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(0 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: error.closure-reads -->
A program of the review of constant fits, `review-char2/b/closure-reads.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	let w = wideOf(1)
	let f = function() gives w + 1
	let g = f() as Index
	print("{g}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.closure-reads.maxon:46:14: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.closure-typed -->
A program of the review of constant fits, `review-char2/b/closure-typed.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function run(f MakeIndex) returns Index
	return f()
end 'run'

function main() returns ExitCode
	let w = wideOf(1)
	print("{run(function() gives w + 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.closure-typed.maxon:49:33: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.counter-step -->
A program of the review of constant fits, `review-char2/b/counter-step.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	let w = wideOf(1)
	var i = 0 as Count
	while i < 4 'l'
		print("{four().get(i as ElementIndex)}\n")
		i = i + w
	end 'l'
	print("{i as Index}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.counter-step.maxon:50:12: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.field-assign-whole -->
A program of the review of constant fits, `review-char2/b/field-assign-whole.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

type H
	export var k as Wide

	static function create(k Wide) returns Self
		return Self{k: k}
	end 'create'
end 'H'

function main() returns ExitCode
	var h = H.create(Wide.zero)
	if h.k < 4 'in'
		h = H.create(Wide.big)
		print("{four().get((h.k * 1) as ElementIndex)}\n")
	end 'in'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.field-assign-whole.maxon:55:21: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.field-read -->
A program of the review of constant fits, `review-char2/b/field-read.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

type H
	export var k as Wide

	static function create(k Wide) returns Self
		return Self{k: k}
	end 'create'
end 'H'

function change(mutates h H)
	h.k = Wide.big
end 'change'

function main() returns ExitCode
	var h = H.create(Wide.zero)
	if h.k < 4 'in'
		change(h)
		print("{four().get((h.k * 1) as ElementIndex)}\n")
	end 'in'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.field-read.maxon:59:21: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.for-mutates -->
A program of the review of constant fits, `review-char2/b/for-mutates.maxon`, is refused: 'Wides.create()' needs a capacity: write 'create(0)' for an empty array, 'create(n)' for n zero elements, or 'create(n, zeroed: false)' for an empty array with room for n.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias Wides = Array with Wide

function main() returns ExitCode
	var xs = Wides.create()
	xs.push(Wide.zero)
	for mutates x in xs 'e'
		if x < 4 'in'
			x = Wide.big
			print("{four().get((x * 1) as ElementIndex)}\n")
		end 'in'
	end 'e'
	return 0
end 'main'
```
```maxoncstderr
error E3195: specs/enum-full/error.for-mutates.maxon:46:17: 'Wides.create()' needs a capacity: write 'create(0)' for an empty array, 'create(n)' for n zero elements, or 'create(n, zeroed: false)' for an empty array with room for n
```

<!-- test: error.generic-array -->
A program of the review of constant fits, `review-char2/b/generic-array.maxon`, is refused: 'Wides.create()' needs a capacity: write 'create(0)' for an empty array, 'create(n)' for n zero elements, or 'create(n, zeroed: false)' for an empty array with room for n.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias Wides = Array with Wide

function main() returns ExitCode
	var xs = Wides.create()
	xs.push(Wide.big)
	for x in xs 'e'
		let i = (x + 1) as Index
		print("{i}\n")
	end 'e'
	return 0
end 'main'
```
```maxoncstderr
error E3195: specs/enum-full/error.generic-array.maxon:46:17: 'Wides.create()' needs a capacity: write 'create(0)' for an empty array, 'create(n)' for n zero elements, or 'create(n, zeroed: false)' for an empty array with room for n
```

<!-- test: error.generic-enum -->
A program of the review of constant fits, `review-char2/b/generic-enum.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function same(v T) uses T returns T where T implements Copyable
	return v.clone()
end 'same'

function main() returns ExitCode
	let w = same(wideOf(1)) + 1
	print("{w as Index}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.generic-enum.maxon:49:12: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.iface-value -->
A program of the review of constant fits, `review-char2/b/iface-value.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

interface Kinded
	function kind() returns Wide
end 'Kinded'

type A implements Kinded
	export var k as Wide

	static function create() returns Self
		return Self{k: Wide.big}
	end 'create'

	function kind() returns Wide
		return k
	end 'kind'
end 'A'

function f(x Kinded) returns Index
	return x.kind() + 1
end 'f'

function main() returns ExitCode
	print("{f(A.create())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.iface-value.maxon:60:18: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.loop-bound -->
A program of the review of constant fits, `review-char2/b/loop-bound.maxon`, is refused: Unsupported: a counted `for … in <lo> to|upto <hi>` range needs INTEGER bounds.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	let w = wideOf(1)
	for i in 0 upto w 'l'
		print("{four().get(i as ElementIndex)}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/enum-full/error.loop-bound.maxon:45:13: Unsupported: a counted `for … in <lo> to|upto <hi>` range needs INTEGER bounds — got a 'Wide'. The loop variable is a counter stepped by 1, which no other domain has a meaning for; iterate a `float`/`String` by indexing an `Array` over it
```

<!-- test: error.loop-forget-unsound -->
A program of the review of constant fits, `review-char2/b/loop-forget-unsound.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var w = Wide.zero
	if w < 4 'in'
		for i in 0 upto 3 'l'
			print("{i} {four().get((w * 1) as ElementIndex)}\n")
			w = Wide.big
		end 'l'
	end 'in'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.loop-forget-unsound.maxon:47:26: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: loop-forget -->
A program of the review of constant fits, `review-char2/b/loop-forget.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Small
	two = 2
	three = 3
end 'Small'

function f(n Word) returns Index
	var v = Small.two as Small
	var w = Wide.zero
	var out = 0 as Index
	if w < 4 'in'
		for i in 0 upto n 'l'
			out = try (w + 0) as Index otherwise 3
			w = Wide.big
		end 'l'
	end 'in'
	print("{v}\n")
	return out
end 'f'

function main() returns ExitCode
	print("{f(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
3
```

<!-- test: error.loop-from -->
A program of the review of constant fits, `review-char2/b/loop-from.maxon`, is refused: Unsupported: a counted `for … in <lo> to|upto <hi>` range needs INTEGER bounds.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	let w = wideOf(1)
	for i in w to 99 'l'
		print("{four().get((i / 50) as ElementIndex)} {10 / (i as Word)}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/enum-full/error.loop-from.maxon:45:11: Unsupported: a counted `for … in <lo> to|upto <hi>` range needs INTEGER bounds — got a 'Wide'. The loop variable is a counter stepped by 1, which no other domain has a meaning for; iterate a `float`/`String` by indexing an `Array` over it
```

<!-- test: error.neg -->
A program of the review of constant fits, `review-char2/b/neg.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(w Wide) returns Word
	return 10 / -w
end 'f'

function main() returns ExitCode
	print("{f(Wide.zero)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.neg.maxon:44:12: the divisor of '/' may be 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.not -->
A program of the review of constant fits, `review-char2/b/not.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(w Wide) returns Word
	return 10 / (not w + 1)
end 'f'

function main() returns ExitCode
	print("{f(Wide.zero)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.not.maxon:44:12: the divisor of '/' may be 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.optional-read -->
A program of the review of constant fits, `review-char2/b/optional-read.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function maybe() returns Slot with Wide
	return Slot.some(Wide.big)
end 'maybe'

function main() returns ExitCode
	match maybe() 'm'
		some(w) then print("{four().get((w + 1) as ElementIndex)}\n")
		none then break
	end 'm'
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```maxoncstderr
error E3057: specs/enum-full/error.optional-read.maxon:49:34: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.optional-unwrap -->
A program of the review of constant fits, `review-char2/b/optional-unwrap.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function maybe() returns Slot with Wide
	return Slot.some(Wide.big)
end 'maybe'

function f() returns Index
	return maybe().unwrap() + 1
end 'f'

function main() returns ExitCode
	print("{f()}\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none

	function unwrap(consumes self) returns T
		match consumes self 'slot'
			some(v) then return v
			none then panic("empty slot")
		end 'slot'
	end 'unwrap'
end 'Slot'
```
```maxoncstderr
error E3057: specs/enum-full/error.optional-unwrap.maxon:48:26: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.related-right -->
A program of the review of constant fits, `review-char2/b/related-right.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(w Wide) returns Index
	var n = 5 as Word
	n = w
	if n < 4 then return w + 1
	return 0
end 'f'

function main() returns ExitCode
	print("{f(Wide.zero)} {f(Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.related-right.maxon:46:25: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.related-stale -->
A program of the review of constant fits, `review-char2/b/related-stale.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var w = wideOf(0)
	var n = 5 as Word
	n = w
	w = Wide.big
	if n < 4 'in'
		print("{four().get((w * 1) as ElementIndex)}\n")
	end 'in'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.related-stale.maxon:49:21: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: return-match-right -->
A program of the review of constant fits, `review-char2/b/return-match-right.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Small
	two = 2
	three = 3
end 'Small'

function f(n Word, w Small) returns Index
	return match n 'n'
		0 gives w
		default gives Small.two
	end 'n'
end 'f'

function g(n Word, w Small) returns Index
	return match n 'n'
		0 gives w
		1 gives w + 0
		default gives 1
	end 'n'
end 'g'

function h(w Small, b bool) returns Index
	let i = w if b else Small.two
	let j = (w if b else Small.two) + 0
	return i + 0 if j > 2 else w
end 'h'

function main() returns ExitCode
	print("{f(0, w: Small.three)} {g(0, w: Small.three)} {h(Small.two, b: true)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3 2
```

<!-- test: error.return-match -->
A program of the review of constant fits, `review-char2/b/return-match.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(n Word, w Wide) returns Index
	return match n 'n'
		0 gives w
		default gives Wide.zero
	end 'n'
end 'f'

function main() returns ExitCode
	print("{f(0, w: Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.return-match.maxon:45:11: Value 98 is outside the range of 'Index' (int(0 to 3)) — 'Index' does not hold every value of 'int(0 to 98)': cast it with 'as Index', which fails or converts a value outside 'Index', or give it a type that 'Index' holds
```

<!-- test: error.mutates-param-forgets-a-guard -->
What a guard said of a variable is forgotten where a `mutates` parameter is given it: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function give(mutates w Wide)
	w = Wide.big
end 'give'

function main() returns ExitCode
	var w = Wide.zero
	if w < 4 'in'
		give(w)
		print("{four().get((w * 1) as ElementIndex)}\n")
	end 'in'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.mutates-param-forgets-a-guard.maxon:51:21: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.shifts -->
A program of the review of constant fits, `review-char2/b/shifts.maxon`, is refused: the result of 'shl' may be above the maximum of int(-9223372036854775808 to 9223372036854775807), 9223372036854775807.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(w Wide) returns Index
	return 1 shl w
end 'f'

function main() returns ExitCode
	print("{f(Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.shifts.maxon:44:11: the result of 'shl' may be above the maximum of int(-9223372036854775808 to 9223372036854775807), 9223372036854775807; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.shifts.maxon:44:11: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.throwing-read-panic -->
A program of the review of constant fits, `review-char2/b/throwing-read-panic.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Bad implements Error
	bad
end 'Bad'

function get(n Word) returns Wide throws Bad
	if n < 0 then throw Bad.bad
	return Wide.big
end 'get'

function f() returns Index
	return (try get(1) otherwise panic("no")) + 1
end 'f'

function main() returns ExitCode
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.throwing-read-panic.maxon:53:44: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.throwing-read -->
A program of the review of constant fits, `review-char2/b/throwing-read.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Bad implements Error
	bad
end 'Bad'

function get(n Word) returns Wide throws Bad
	if n < 0 then throw Bad.bad
	return Wide.big
end 'get'

function f() returns Index
	return (try get(1) otherwise Wide.zero) + 1
end 'f'

function main() returns ExitCode
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.throwing-read.maxon:53:42: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.tuple-assign -->
A program of the review of constant fits, `review-char2/b/tuple-assign.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var w = Wide.zero
	var u = Wide.zero
	if w < 4 'in'
		(w, u) = (Wide.big, w)
		print("{u} {four().get((w * 1) as ElementIndex)}\n")
	end 'in'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.tuple-assign.maxon:48:25: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.tuple-read -->
A program of the review of constant fits, `review-char2/b/tuple-read.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f() returns Index
	let t = (wideOf(1), 2)
	let (a, _) = t
	if t.0 > 3 and a < 4 then return 0
	return a + 1
end 'f'

function main() returns ExitCode
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.tuple-read.maxon:47:11: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.two-enums -->
A program of the review of constant fits, `review-char2/b/two-enums.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(a Wide, b Low) returns Word
	return 10 / (a * b)
end 'f'

function main() returns ExitCode
	print("{f(Wide.zero, b: Low.minus)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.two-enums.maxon:44:12: the divisor of '/' may be 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.while-bound -->
A program of the review of constant fits, `review-char2/b/while-bound.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	let w = wideOf(1)
	var i = 0 as Count
	while i < w 'l'
		print("{four().get(i as ElementIndex)}\n")
		i = i + 50
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.while-bound.maxon:47:21: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.c-for-mutates -->
A program of the review of constant fits, `review-char2/c/for-mutates.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias Wides = Array with Wide

function main() returns ExitCode
	var xs = Wides.create(0)
	xs.push(Wide.zero)
	for mutates x in xs 'e'
		if x < 4 'in'
			x = Wide.big
			print("{four().get((x * 1) as ElementIndex)}\n")
		end 'in'
	end 'e'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.c-for-mutates.maxon:51:22: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.c-generic-array -->
A program of the review of constant fits, `review-char2/c/generic-array.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias Wides = Array with Wide

function main() returns ExitCode
	var xs = Wides.create(0)
	xs.push(Wide.big)
	for x in xs 'e'
		print("{four().get((x + 1) as ElementIndex)}\n")
	end 'e'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.c-generic-array.maxon:49:21: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.all-cases -->
A program of the review of constant fits, `review-char2/e/all-cases.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	for c in Wide.allCases 'l'
		print("{four().get((c * 1) as ElementIndex)}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.all-cases.maxon:45:21: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.big-raw-mixed-word -->
A program of the review of constant fits, `review-char2/e/big-raw-mixed-word.maxon`, is refused: no 64-bit word holds both int(0 to 18446744073709551615) and Word: one may be negative and the other is past i64.max.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Big
	zero = 0
	top = 18446744073709551615
end 'Big'

function f(v Big, w Word) returns bool
	return v < w
end 'f'

function g(v Big) returns Word
	return v * 1
end 'g'

function main() returns ExitCode
	print("{f(Big.top, w: -1)} {g(Big.top)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.big-raw-mixed-word.maxon:49:11: no 64-bit word holds both int(0 to 18446744073709551615) and Word: one may be negative and the other is past i64.max; cast one with 'as <Alias>' to a range that is not negative, or that stays within i64.max
error E3057: specs/enum-full/error.big-raw-mixed-word.maxon:53:11: the result of '*' may be above the maximum of Word, 9223372036854775807; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.big-raw -->
A program of the review of constant fits, `review-char2/e/big-raw.maxon`, is refused: the result of '+' may be above the maximum of Full, 18446744073709551615.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Big
	zero = 0
	top = 18446744073709551615
end 'Big'

function f(v Big) returns Full
	return v + 1
end 'f'

function main() returns ExitCode
	print("{f(Big.top)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.big-raw.maxon:49:11: the result of '+' may be above the maximum of Full, 18446744073709551615; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.bits8 -->
A program of the review of constant fits, `review-char2/e/bits8.maxon`, is refused: Cannot cast from enum to int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias Pat8 = bits(8)

function f(w Low) returns Pat8
	return w as Pat8
end 'f'

function main() returns ExitCode
	print("{f(Low.minus)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/enum-full/error.bits8.maxon:46:11: Cannot cast from enum to int
```

<!-- test: error.case-eq-does-not-narrow -->
A program of the review of constant fits, `review-char2/e/case-eq-does-not-narrow.maxon`, is refused: the result of '*' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(a Wide) returns Index
	if a == Wide.zero then return 1
	return a * 1
end 'f'

function main() returns ExitCode
	print("{f(Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.case-eq-does-not-narrow.maxon:45:11: the result of '*' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.cast-float -->
A program of the review of constant fits, `review-char2/e/cast-float.maxon`, is refused: Cannot cast from enum to float.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias Real = float(0.0 to 1.0)

function main() returns ExitCode
	let w = wideOf(1)
	print("{w as Real}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/enum-full/error.cast-float.maxon:47:12: Cannot cast from enum to float
```

<!-- test: error.char-enum-int -->
A program of the review of constant fits, `review-char2/e/char-enum-int.maxon`, is refused: Cannot operate on Ch and int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Ch
	a = 'a'
	b = 'b'
end 'Ch'

function f(v Ch) returns Index
	return v + 1
end 'f'

function main() returns ExitCode
	print("{f(Ch.a)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/enum-full/error.char-enum-int.maxon:49:11: Cannot operate on Ch and int
```

<!-- test: char-enum -->
A program of the review of constant fits, `review-char2/e/char-enum.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Ch
	a = 'a'
	b = 'b'
end 'Ch'

function f(v Ch) returns Word
	if v == 'b' then return 1
	if v > 'a' then return 2
	return 3
end 'f'

function main() returns ExitCode
	print("{f(Ch.a)} {f(Ch.b)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 1
```

<!-- test: error.default-param-enum -->
A program of the review of constant fits, `review-char2/e/default-param-enum.maxon`, is refused: the result of '*' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(w Wide = Wide.big) returns Index
	return w * 1
end 'f'

function main() returns ExitCode
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.default-param-enum.maxon:44:11: the result of '*' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.default-param -->
A program of the review of constant fits, `review-char2/e/default-param.maxon`, is refused: the result of '*' may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(i Word = Wide.big) returns Index
	return i * 1
end 'f'

function main() returns ExitCode
	print("{f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.default-param.maxon:44:11: the result of '*' may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.enum-vs-enum-order -->
A program of the review of constant fits, `review-char2/e/enum-vs-enum-order.maxon`, is refused: the result of '-' may be below the minimum of Index, 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(a Wide, b Wide) returns Index
	if a < b then return b - a - 97
	return 0
end 'f'

function main() returns ExitCode
	print("{f(Wide.zero, b: Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.enum-vs-enum-order.maxon:44:29: the result of '-' may be below the minimum of Index, 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.enum-vs-enum-unsound -->
A program of the review of constant fits, `review-char2/e/enum-vs-enum-unsound.maxon`, is refused: the result of '-' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(a Wide, b Wide) returns Index
	if a < b then return b - 1
	return 0
end 'f'

function main() returns ExitCode
	print("{f(Wide.zero, b: Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.enum-vs-enum-unsound.maxon:44:25: the result of '-' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.exitcode-low -->
A program of the review of constant fits, `review-char2/e/exitcode-low.maxon`, is refused: the result of '*' may be below the minimum of ExitCode, 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	let v = Low.minus if wideOf(1) > 4 else Low.zero
	return v * 1
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.exitcode-low.maxon:45:11: the result of '*' may be below the minimum of ExitCode, 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: exitcode -->
A program of the review of constant fits, `review-char2/e/exitcode.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	return wideOf(1)
end 'main'
```
```exitcode
98
```

<!-- test: extremes-right -->
A program of the review of constant fits, `review-char2/e/extremes-right.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Ext
	low = -9223372036854775808
	top = 9223372036854775807
end 'Ext'

function f(v Ext) returns Word
	if v < 0 then return v + 1
	return v - 1
end 'f'

function main() returns ExitCode
	print("{f(Ext.low)} {f(Ext.top)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-9223372036854775807 9223372036854775806
```

<!-- test: error.extremes-wrong -->
A program of the review of constant fits, `review-char2/e/extremes-wrong.maxon`, is refused: the result of '-' may be below the minimum of int(-9223372036854775807 to 9223372036854775807), -9223372036854775807.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Ext
	low = -9223372036854775808
	top = 9223372036854775807
end 'Ext'

function main() returns ExitCode
	let v = Ext.low if wideOf(1) > 5 else Ext.top
	print("{-v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.extremes-wrong.maxon:50:10: the result of '-' may be below the minimum of int(-9223372036854775807 to 9223372036854775807), -9223372036854775807; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.float-enum-int -->
A program of the review of constant fits, `review-char2/e/float-enum-int.maxon`, is refused: type mismatch: 'cannot compare Fl with Wide'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Fl
	half = 0.5
	big = 98.5
end 'Fl'

function f(v Fl) returns Word
	if v < 4 then return 1
	return 2
end 'f'

function main() returns ExitCode
	print("{f(Fl.half)} {f(Fl.big)} {Fl.big > wideOf(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.float-enum-int.maxon:54:42: type mismatch: 'cannot compare Fl with Wide'
```

<!-- test: error.float-enum -->
A program of the review of constant fits, `review-char2/e/float-enum.maxon`, is refused: Cannot cast from float to int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Fl
	half = 0.5
	big = 98.5
end 'Fl'

function f(v Fl) returns Word
	if v < 4.0 then return 1
	if v + 1.0 > 99.0 then return 2
	return 3
end 'f'

function g(v Fl) returns Index
	return try (v * 1.0) as Index otherwise 3
end 'g'

function main() returns ExitCode
	print("{f(Fl.half)} {f(Fl.big)} {g(Fl.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/enum-full/error.float-enum.maxon:55:23: Cannot cast from float to int
```

<!-- test: error.join-narrowed -->
A program of the review of constant fits, `review-char2/e/join-narrowed.maxon`, is refused: the result of '*' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(v Wide, b bool) returns Index
	var w = v
	if b 'b'
		if w > 3 then return 0
	end 'b' else 'c'
		w = v
	end 'c'
	return w * 1
end 'f'

function main() returns ExitCode
	print("{f(Wide.big, b: false)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.join-narrowed.maxon:50:11: the result of '*' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.map-key -->
A program of the review of constant fits, `review-char2/e/map-key.maxon`, is refused: throwing function requires try: 'insert'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias M = Map with Wide, Wide

function main() returns ExitCode
	var m = M.create()
	m.insert(Wide.big, value: Wide.big)
	let v = try m.get(Wide.big) otherwise Wide.zero
	print("{four().get((v * 1) as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.map-key.maxon:47:4: throwing function requires try: 'insert'
error E3057: specs/enum-full/error.map-key.maxon:49:20: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.mixed-arms-int-first -->
A program of the review of constant fits, `review-char2/e/mixed-arms-int-first.maxon`, is refused: ternary expression type mismatch: true branch is 'Index' but false branch is 'Wide'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(b bool, w Wide, n Index) returns Index
	let x = n if b else w
	return x * 1
end 'f'

function main() returns ExitCode
	print("{f(false, w: Wide.big, n: 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2028: specs/enum-full/error.mixed-arms-int-first.maxon:44:12: ternary expression type mismatch: true branch is 'Index' but false branch is 'Wide'
```

<!-- test: error.mixed-arms -->
A program of the review of constant fits, `review-char2/e/mixed-arms.maxon`, is refused: ternary expression type mismatch: true branch is 'Wide' but false branch is 'int'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(b bool, w Wide) returns Index
	let x = w if b else 2
	return x + 1
end 'f'

function main() returns ExitCode
	print("{f(true, w: Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2028: specs/enum-full/error.mixed-arms.maxon:44:12: ternary expression type mismatch: true branch is 'Wide' but false branch is 'int'
```

<!-- test: error.mixed-match -->
A program of the review of constant fits, `review-char2/e/mixed-match.maxon`, is refused: match arms give incompatible types: 'Wide' vs 'Index'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(b Word, w Wide, n Index) returns Index
	let x = match b 'b'
		0 gives n
		1 gives w
		default gives 2
	end 'b'
	return x * 1
end 'f'

function main() returns ExitCode
	print("{f(1, w: Wide.big, n: 1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.mixed-match.maxon:44:10: match arms give incompatible types: 'Wide' vs 'Index'
```

<!-- test: error.no-raw-enum -->
A program of the review of constant fits, `review-char2/e/no-raw-enum.maxon`, is refused: the result of '*' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Plain
	a
	b
	c
	d
	e
end 'Plain'

let KP = Plain.e

function f(v Plain) returns Index
	return v * 1
end 'f'

function main() returns ExitCode
	print("{f(KP)} {four().get((KP * 1) as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.no-raw-enum.maxon:54:11: the result of '*' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3005: specs/enum-full/error.no-raw-enum.maxon:58:38: Value 4 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.not-equal-write -->
A program of the review of constant fits, `review-char2/e/not-equal-write.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Tri
	m = -1
	z = 0
	p = 1
end 'Tri'

function main() returns ExitCode
	var v = Tri.p if wideOf(1) > 3 else Tri.m
	if v != 0 'in'
		v = Tri.z
		print("{10 / v}\n")
	end 'in'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.not-equal-write.maxon:53:14: the divisor of '/' may be 0; guard it with 'if v != 0', or handle the failure with 'try'
```

<!-- test: not-equal-zero -->
A program of the review of constant fits, `review-char2/e/not-equal-zero.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Tri
	m = -1
	z = 0
	p = 1
end 'Tri'

function f(v Tri) returns Word
	if v != 0 then return 10 / v
	return 0
end 'f'

function g(v Tri) returns Index
	if v != 0 then return v + 1
	return 0
end 'g'

function main() returns ExitCode
	print("{f(Tri.m)} {f(Tri.z)} {f(Tri.p)} {g(Tri.m)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-10 0 10 0
```

<!-- test: error.one-case-right -->
A program of the review of constant fits, `review-char2/e/one-case-right.maxon`, is refused: Cannot cast from enum to int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum One
	only = 2
end 'One'

function f(v One) returns Index
	let i = v as Index
	if v != 2 then return 3
	return 100 / v - 49 + (i - 2)
end 'f'

function main() returns ExitCode
	print("{f(One.only)} {four().get((One.only * 1) as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/enum-full/error.one-case-right.maxon:48:12: Cannot cast from enum to int
```

<!-- test: error.one-case -->
A program of the review of constant fits, `review-char2/e/one-case.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum One
	only = 98
end 'One'

function f(v One) returns Index
	return v + 1
end 'f'

function main() returns ExitCode
	print("{f(One.only)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.one-case.maxon:48:11: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.panic-arg -->
A program of the review of constant fits, `review-char2/e/panic-arg.maxon`, is refused: 'xs.get(9)' needs 9 < xs.count(), which is not known here: guard it with 'if 9 < xs.count()', or check it with 'try xs.get(9) otherwise …'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	let xs = [1 as Word]
	let n = idx(panic("x"))
	print("{n} {xs.get(9)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.panic-arg.maxon:46:20: 'xs.get(9)' needs 9 < xs.count(), which is not known here: guard it with 'if 9 < xs.count()', or check it with 'try xs.get(9) otherwise …'
```

<!-- test: panic-cond -->
A program of the review of constant fits, `review-char2/e/panic-cond.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function f(n Word) returns Index
	let i = n if n >= 0 and n < 3 else panic("no")
	return i + 1
end 'f'

function main() returns ExitCode
	print("{f(2)} {f(50)}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at <fragment>:17: no
```

<!-- test: error.panic-or -->
A program of the review of constant fits, `review-char2/e/panic-or.maxon`, is refused: operator 'or' requires both operands to be the same type (both bool or both int).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var xs = [1 as Word]
	let n = xs.count() as Word
	let ok = n > 5 or panic("x")
	print("{ok} {xs.get(9)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.panic-or.maxon:46:17: operator 'or' requires both operands to be the same type (both bool or both int)
```

<!-- test: error.panic-pop -->
A program of the review of constant fits, `review-char2/e/panic-pop.maxon`, is refused: 'xs.first()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.first() otherwise …'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var xs = [1 as Word, 2, 3, 4]
	print("{xs.first()} {xs.pop()} {xs.last()}\n")
	while not xs.isEmpty() 'l'
		print("{xs.pop()}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.panic-pop.maxon:45:18: 'xs.first()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.first() otherwise …'
error E3057: specs/enum-full/error.panic-pop.maxon:45:29: 'xs.pop()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.pop() otherwise …'
error E3057: specs/enum-full/error.panic-pop.maxon:45:41: 'xs.last()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.last() otherwise …'
```

<!-- test: string-enum -->
A program of the review of constant fits, `review-char2/e/string-enum.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum St
	a = "alpha"
	b = "beta"
end 'St'

let KS = St.b

function f(v St) returns Word
	if v == "beta" then return 1
	if "alpha" == v then return 2
	if v < "b" then return 3
	return 4
end 'f'

function main() returns ExitCode
	print("{f(St.a)} {f(St.b)} {KS == "beta"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 1 true
```

<!-- test: error.widest-alias -->
A program of the review of constant fits, `review-char2/e/widest-alias.maxon`, is refused: Mismatched type bounds: 'i64.min' and 'u64.max' must reference the same type.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias All = int(i64.min to u64.max)

function main() returns ExitCode
	let a = 5 as All
	print("{a}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.widest-alias.maxon:43:17: Mismatched type bounds: 'i64.min' and 'u64.max' must reference the same type
```

<!-- test: error.word-bits -->
A program of the review of constant fits, `review-char2/e/word-bits.maxon`, is refused: Cannot cast from enum to int.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias Pat = bits(64)

typealias Pat8 = bits(8)

function f(w Low) returns Index
	let p = w as Pat
	return p shr 60
end 'f'

function main() returns ExitCode
	print("{f(Low.minus)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/enum-full/error.word-bits.maxon:48:12: Cannot cast from enum to int
```

<!-- test: error.closure-mutates -->
A program of the review of constant fits, `review-char2/g/closure-mutates.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

typealias Grow = function() mutates captures

function run(mutates g Grow)
	g()
end 'run'

type H
	export var k as Wide

	static function create(k Wide) returns Self
		return Self{k: k}
	end 'create'

	function turn(mutates self)
		k = Wide.big
	end 'turn'
end 'H'

function main() returns ExitCode
	var h = H.create(Wide.zero)
	if h.k > 3 then return 1
	run(function() gives h.turn())
	print("{four().get((h.k * 1) as ElementIndex)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.closure-mutates.maxon:65:20: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.mod -->
A program of the review of constant fits, `review-char2/mod`, is refused: Value 99 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3)).
```maxon
// --- file: main.maxon
typealias Four = FixedArray with 4 Count

function main() returns ExitCode
	print("{Four.create(value: 7).get((lib.K + 1) as ElementIndex)}\n")
	return 0
end 'main'

// --- file: lib/lib.maxon
export enum Tok
	zero = 0
	big = 98
end 'Tok'

export let K = Tok.big
```
```maxoncstderr
error E3005: specs/enum-full/error.mod.maxon:6:48: Value 99 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.pre -->
A program of the review of constant fits, `review-char2/pre.maxon`, is refused: .
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'
```
```maxoncstderr
error E3001: No 'main' function found
```

<!-- test: error.a1 -->
A program of the review of constant fits, `review-num/a1.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

enum Wide
	low = 1
	big = 98
end 'Wide'

type H
	var w as Wide

	static function create() returns Self
		return Self{w: Wide.low}
	end 'create'

	function fieldWrite(mutates self) returns Index
		if w < 4 'a'
			w = Wide.big
			return try w + 0 otherwise 1
		end 'a'
		return 0
	end 'fieldWrite'
end 'H'

function localWrite(c bool) returns Index
	var v = Wide.low
	if v < 4 'a'
		if c then v = Wide.big
		return try v + 0 otherwise 1
	end 'a'
	return 0
end 'localWrite'

function matched(v Wide) returns Index
	return match v 'm'
		low gives v + 2
		big gives 0
	end 'm'
end 'matched'

function loop() returns Index
	var v = Wide.low
	var out = 0 as Index
	for i in 0 upto 3 'e'
		if v < 4 then out = v + 0
		v = Wide.big
	end 'e'
	return out
end 'loop'

function main() returns ExitCode
	var h = H.create()
	print("{h.fieldWrite()} {localWrite(true)} {matched(Wide.low)} {loop()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.a1.maxon:36:15: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.a2 -->
A program of the review of constant fits, `review-num/a2.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

enum Wide
	low = 1
	big = 98
end 'Wide'

type H
	export var w as Wide

	static function create() returns Self
		return Self{w: Wide.low}
	end 'create'
end 'H'

function setBig(mutates v Wide)
	v = Wide.big
end 'setBig'

function fieldOfLocal() returns Index
	var h = H.create()
	if h.w < 4 'a'
		h.w = Wide.big
		return h.w + 0
	end 'a'
	return 0
end 'fieldOfLocal'

function viaCall() returns Index
	var v = Wide.low
	if v < 4 'a'
		setBig(v)
		return v + 0
	end 'a'
	return 0
end 'viaCall'

function viaExchange() returns Index
	var v = Wide.low
	if v < 4 'a'
		_ = exchange(v, value: Wide.big)
		return v + 0
	end 'a'
	return 0
end 'viaExchange'

function viaField() returns Index
	var h = H.create()
	if h.w < 4 'a'
		setBig(h.w)
		return h.w + 0
	end 'a'
	return 0
end 'viaField'

function viaWhole() returns Index
	var h = H.create()
	if h.w < 4 'a'
		h = H{w: Wide.big}
		return h.w + 0
	end 'a'
	return 0
end 'viaWhole'

function main() returns ExitCode
	print("{fieldOfLocal()} {viaCall()} {viaExchange()} {viaField()} {viaWhole()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.a2.maxon:25:14: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a2.maxon:34:12: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a2.maxon:43:12: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.a2.maxon:52:14: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3076: specs/enum-full/error.a2.maxon:60:9: type 'H' can only be constructed from within its own methods; use a static factory method instead
```

<!-- test: error.d1 -->
A program of the review of constant fits, `review-num/d1.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Four = FixedArray with 4 Word

enum Wide
	low = 1
	big = 98
end 'Wide'

enum Huge
	top = 18446744073709551518
	one = 1
end 'Huge'

let K = Wide.big

let H = Huge.top

function divK(n Word) returns Word
	return n / (K - 98)
end 'divK'

function divV(n Word, v Wide) returns Word
	return n / (v - 98)
end 'divV'

function divH(n Word) returns Word
	return n / (H - 18446744073709551518)
end 'divH'

function idx(xs Four, v Wide) returns Word
	return xs.get(v - 1)
end 'idx'

function idxH(xs Four) returns Word
	return xs.get(H - 18446744073709551518 + 4)
end 'idxH'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.d1.maxon:23:11: the divisor of '/' may be 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.d1.maxon:27:11: the divisor of '/' may be 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.d1.maxon:31:11: the divisor of '/' may be 0; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.d1.maxon:35:15: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3005: specs/enum-full/error.d1.maxon:39:41: Value 4 is outside the range of the indices of 'FixedArray with 4' (int(0 to 3))
```

<!-- test: error.e1 -->
A program of the review of constant fits, `review-num/e1.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'.
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

typealias Index = int(0 to 3)

typealias Four = Array with Count

enum Mixed
	neg = -1
	big = 18446744073709551615
	after
end 'Mixed'

let M = Mixed.big

let N = Mixed.big.rawValue

let S = M + 1

function needs(n Word) returns Word requires n < M
	return n
end 'needs'

function twice(consumes x T) uses T returns T
	return x
end 'twice'

function main() returns ExitCode
	let v = Mixed.after
	let w = v + 1
	let i = try v as Index otherwise 0
	print("{v} {w} {v.rawValue} {M} {N} {S} {Mixed.big.rawValue + 1}\n")
	match v 'm'
		Mixed.neg then print("neg\n")
		Mixed.big then print("big\n")
		Mixed.after then print("after\n")
	end 'm'
	for k in 0 upto v 'r'
		print("{k}\n")
	end 'r'
	let f = try Mixed.fromRawValue(5) otherwise Mixed.neg
	print("{f} {needs(3)} {twice(v)} {twice(M)}\n")
	var xs = Four.create(0)
	xs.push(1)
	print("{try xs.get(v) otherwise 0} {10 / v} {i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.e1.maxon:12:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.e2 -->
A program of the review of constant fits, `review-num/e2.maxon`, is refused: duplicate raw value: '5'.
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

typealias Index = int(0 to 3)

typealias Four = Array with Count

enum Mixed
	neg = 5
	big = 5
	after
end 'Mixed'

let M = Mixed.big

let N = Mixed.big.rawValue

let S = M + 1

function needs(n Word) returns Word requires n < M
	return n
end 'needs'

function twice(consumes x T) uses T returns T
	return x
end 'twice'

function main() returns ExitCode
	let v = Mixed.after
	let w = v + 1
	let i = try v as Index otherwise 0
	print("{v} {w} {v.rawValue} {M} {N} {S} {Mixed.big.rawValue + 1}\n")
	match v 'm'
		Mixed.neg then print("neg\n")
		Mixed.big then print("big\n")
		Mixed.after then print("after\n")
	end 'm'
	for k in 0 upto v 'r'
		print("{k}\n")
	end 'r'
	let f = try Mixed.fromRawValue(5) otherwise Mixed.neg
	print("{f} {needs(3)} {twice(v)} {twice(M)}\n")
	var xs = Four.create(0)
	xs.push(1)
	print("{try xs.get(v) otherwise 0} {10 / v} {i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3031: specs/enum-full/error.e2.maxon:12:2: duplicate raw value: '5'
```

<!-- test: error.e3 -->
A program of the review of constant fits, `review-num/e3.maxon`, is refused: raw value type mismatch: 'expected float, got int'.
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

typealias Index = int(0 to 3)

typealias Four = Array with Count

enum Mixed
	neg = 1.5
	big = 98
	after
end 'Mixed'

let M = Mixed.big

let N = Mixed.big.rawValue

let S = M + 1

function needs(n Word) returns Word requires n < M
	return n
end 'needs'

function twice(consumes x T) uses T returns T
	return x
end 'twice'

function main() returns ExitCode
	let v = Mixed.after
	let w = v + 1
	let i = try v as Index otherwise 0
	print("{v} {w} {v.rawValue} {M} {N} {S} {Mixed.big.rawValue + 1}\n")
	match v 'm'
		Mixed.neg then print("neg\n")
		Mixed.big then print("big\n")
		Mixed.after then print("after\n")
	end 'm'
	for k in 0 upto v 'r'
		print("{k}\n")
	end 'r'
	let f = try Mixed.fromRawValue(5) otherwise Mixed.neg
	print("{f} {needs(3)} {twice(v)} {twice(M)}\n")
	var xs = Four.create(0)
	xs.push(1)
	print("{try xs.get(v) otherwise 0} {10 / v} {i}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.e3.maxon:12:2: raw value type mismatch: 'expected float, got int'
```

<!-- test: error.e4 -->
A program of the review of constant fits, `review-num/e4.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'.
```maxon
enum Mixed
	neg = -1
	big = 18446744073709551615
	after
end 'Mixed'

enum Derived
	x = Mixed.big.rawValue
	y
end 'Derived'

let K = Mixed.neg.rawValue + 1

enum Named
	p = K
	q
end 'Named'

union Tagged
	a(n Count) = -1
	b = 18446744073709551615
	c
end 'Tagged'

function main() returns ExitCode
	print("{Derived.y.rawValue} {Named.q} {K} {Tagged.c.rawValue}\n")
	let t = Tagged.c
	match t 'm'
		a(n) then print("{n}\n")
		b then print("b\n")
		c then print("c\n")
	end 'm'
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.e4.maxon:4:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
error E3032: specs/enum-full/error.e4.maxon:22:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'a' and 18446744073709551615 of 'b'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.e5 -->
A program of the review of constant fits, `review-num/e5.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'.
```maxon
enum Mixed
	neg = -1
	big = 18446744073709551615
end 'Mixed'

enum Derived
	x = Mixed.neg.rawValue
	y = 5000000000000000000
	z = 18446744073709551615
end 'Derived'

let K = Mixed.neg.rawValue

enum Named
	p = K
	q = 18446744073709551615
end 'Named'

let I = Mixed.neg.rawValue + 1

typealias Index = int(0 to 3)

function pick(i Index) returns Index
	return i
end 'pick'

function main() returns ExitCode
	print("{Derived.y.rawValue} {Named.q} {K} {pick(I)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.e5.maxon:4:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.e6 -->
A program of the review of constant fits, `review-num/e6.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'.
```maxon
typealias Index = int(0 to 3)

enum Mixed
	neg = -1
	big = 18446744073709551615
end 'Mixed'

let S = Mixed.big.rawValue + 1

let T = Mixed.neg.rawValue as Index

function main() returns ExitCode
	print("{S} {T}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.e6.maxon:6:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.p1 -->
A program of the review of constant fits, `review-num/p1.maxon`, is refused: the value may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Thunk = function() returns Word

typealias Four = FixedArray with 4 Word

function run(t Thunk) returns Word
	return t()
end 'run'

function viaClosure(n Word) returns Index
	let g = (function() gives panic("never")) as Thunk
	print("{run(g)}\n")
	return n
end 'viaClosure'

function viaClosureArg(n Word, xs Four) returns Word
	print("{run((function() gives panic("never")) as Thunk)}\n")
	return xs.get(n)
end 'viaClosureArg'

function main() returns ExitCode
	print("{viaClosure(98)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.p1.maxon:17:9: the value may not fit Index (0 to 3); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3005: specs/enum-full/error.p1.maxon:22:12: argument type mismatch for 'index': expected 'ElementIndex', got 'Word' — 'ElementIndex' does not hold every value of 'Word': cast it with 'as ElementIndex', which fails or converts a value outside 'ElementIndex', or give it a type that 'ElementIndex' holds
```

<!-- test: p2 -->
A program of the review of constant fits, `review-num/p2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Four = FixedArray with 4 Word

function cond(c bool, xs Four) returns Word
	let i = 2 if c else panic("no")
	return xs.get(i)
end 'cond'

function cond2(c bool) returns Index
	let i = 2 if c else panic("no")
	return i + 1
end 'cond2'

function main() returns ExitCode
	var xs = Four.create()
	print("{cond(true, xs: xs)} {cond2(true)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 3
```

<!-- test: r1 -->
A program of the review of constant fits, `review-num/r1.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

typealias Index = int(0 to 3)

enum Wide
	low = 1
	big = 98
end 'Wide'

enum Huge
	top = 18446744073709551518
	one = 1
end 'Huge'

let K = Wide.big

let Top = 18446744073709551000

let HugeTop = Huge.top

function belowK(n Word) returns Word requires n < K
	return n
end 'belowK'

function aboveTop(n Full) returns Full requires n > Top
	return n
end 'aboveTop'

function belowTop(n Word) returns Word requires n < Top
	return n
end 'belowTop'

function belowHuge(n Full) returns Full requires n < HugeTop
	return n
end 'belowHuge'

function main() returns ExitCode
	print("{belowK(97)} {belowK(-5)}\n")
	print("{aboveTop(18446744073709551001)} {aboveTop(u64.max)}\n")
	print("{belowTop(-1)} {belowTop(i64.max)}\n")
	print("{belowHuge(18446744073709551517)} {belowHuge(0)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
97 -5
18446744073709551001 18446744073709551615
-1 9223372036854775807
18446744073709551517 0
```

<!-- test: error.s1 -->
A program of the review of constant fits, `review-num/s1.maxon`, is refused: the result of '+' may be above the maximum of Index, 3.
```maxon
typealias Index = int(0 to 3)

typealias Four = FixedArray with 4 Count

enum Wide
	low = 1
	big = 98

	function plus() returns Index
		return self + 0
	end 'plus'

	function at(xs Four) returns Count
		return xs.get(self)
	end 'at'
end 'Wide'

function main() returns ExitCode
	print("{Wide.big.plus()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/enum-full/error.s1.maxon:11:15: the result of '+' may be above the maximum of Index, 3; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/enum-full/error.s1.maxon:15:16: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
```

<!-- test: error.x1 -->
A program of the review of constant fits, `review-num/x1`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'.
```maxon
// --- file: main.maxon
typealias Index = int(0 to 3)

function main() returns ExitCode
	let v = codes.Mixed.after
	print("{v} {v + 1} {codes.M} {codes.M + 1} {codes.needs(3)}\n")
	return 0
end 'main'

// --- file: codes/codes.maxon
export typealias Word = int(i64.min to i64.max)

export enum Mixed
	neg = -1
	big = 18446744073709551615
	after
end 'Mixed'

export let M = Mixed.big

export let W = Wide.big

export enum Wide
	low = 1
	big = 98
end 'Wide'

export let Top = 18446744073709551000

export function needs(n Word) returns Word requires n < M
	return n
end 'needs'
```
```maxoncstderr
error E3032: codes/specs/enum-full/error.x1.maxon:16:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
```

<!-- test: error.r12-refused -->
A program of the review of constant fits, `review-num2/r12_refused.maxon`, is refused: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Real = float(-1000.0 to 1000.0)

enum Mixed
	neg = -1
	big = 18446744073709551615
end 'Mixed'

enum Wave
	low = 1.5
	high = 1.5
end 'Wave'

let C = Mixed.neg

let D = C

typealias Ranged = int(0 to 10)

function takeWord(w Word) returns Word
	return w
end 'takeWord'

function takeReal(r Real) returns Real
	return r
end 'takeReal'

function defaulted(w Word = Mixed.neg.rawValue) returns Word
	return w
end 'defaulted'

type Holder
	export var w as Word
end 'Holder'

function cast(m Mixed) returns Word
	return 0
end 'cast'

function cmp(m Mixed) returns bool
	return m < Mixed.big
end 'cmp'

function arith(m Mixed) returns Word
	return m + 1
end 'arith'

function pass(m Mixed) returns Word
	return takeWord(m)
end 'pass'

function passCase() returns Word
	return takeWord(Mixed.neg)
end 'passCase'

function constPass() returns Word
	return takeWord(C)
end 'constPass'

function waves(w Wave) returns Real
	return takeReal(w)
end 'waves'

function waveCase() returns Real
	return takeReal(Wave.low) + Wave.high
end 'waveCase'

function matchRaw(m Mixed) returns Index
	return match m.rawValue 'r'
		0 gives 1
		default gives 2
	end 'r'
end 'matchRaw'

function matchCase(m Mixed) returns Index
	return match m 'c'
		neg gives 1
		big gives 2
	end 'c'
end 'matchCase'

function loop() returns Word
	var n = 0 as Word
	for i in 0 to Mixed.neg 'each'
		n = n + 1
	end 'each'
	return n
end 'loop'

function index(xs Array with Word) returns Word
	return try xs.get(Mixed.neg) otherwise 0
end 'index'

function hashOf(m Mixed) returns bool
	return m.hash() == m.hash()
end 'hashOf'

function equalsOf(m Mixed) returns bool
	return m == Mixed.neg and m.equals(Mixed.big)
end 'equalsOf'

function shown(m Mixed) returns String
	return "{m} {Mixed.neg} {D}"
end 'shown'

function main() returns ExitCode
	print("{cast(Mixed.neg)} {cmp(Mixed.neg)} {arith(Mixed.neg)} {pass(Mixed.neg)} {passCase()} {constPass()}\n")
	print("{matchRaw(Mixed.neg)} {matchCase(Mixed.big)} {loop()} {hashOf(Mixed.neg)} {equalsOf(Mixed.neg)} {shown(Mixed.neg)}\n")
	print("{defaulted()} {waves(Wave.low)} {waveCase()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3032: specs/enum-full/error.r12-refused.maxon:10:2: raw value type mismatch: no 64-bit integer type holds both -1 of 'neg' and 18446744073709551615 of 'big'; change one, so that every raw value is within i64.min to i64.max or every one is within 0 to u64.max
error E3031: specs/enum-full/error.r12-refused.maxon:15:2: duplicate raw value: '1.5'
error E2015: specs/enum-full/error.r12-refused.maxon:88:13: Unsupported: a counted `for … in <lo> to|upto <hi>` range needs INTEGER bounds — got a 'Mixed'. The loop variable is a counter stepped by 1, which no other domain has a meaning for; iterate a `float`/`String` by indexing an `Array` over it
```

<!-- test: error.r13-goodraws -->
A program of the review of constant fits, `review-num2/r13_goodraws.maxon`, is refused: argument type mismatch for 'r': expected 'Real', got 'FullRangeFloat'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Real = float(-1000.0 to 1000.0)

enum Mixed
	neg = -1
	big = 5
end 'Mixed'

enum Wave
	low = 1.5
	high = 2.5
end 'Wave'

let C = Mixed.neg

let D = C

typealias Ranged = int(0 to 10)

function takeWord(w Word) returns Word
	return w
end 'takeWord'

function takeReal(r Real) returns Real
	return r
end 'takeReal'

function defaulted(w Word = Mixed.neg.rawValue) returns Word
	return w
end 'defaulted'

type Holder
	export var w as Word
end 'Holder'

function cast(m Mixed) returns Word
	return 0
end 'cast'

function cmp(m Mixed) returns bool
	return m < Mixed.big
end 'cmp'

function arith(m Mixed) returns Word
	return m + 1
end 'arith'

function pass(m Mixed) returns Word
	return takeWord(m)
end 'pass'

function passCase() returns Word
	return takeWord(Mixed.neg)
end 'passCase'

function constPass() returns Word
	return takeWord(C)
end 'constPass'

function waves(w Wave) returns Real
	return takeReal(w)
end 'waves'

function waveCase() returns Real
	return takeReal(Wave.low) + Wave.high
end 'waveCase'

function matchRaw(m Mixed) returns Index
	return match m.rawValue 'r'
		0 gives 1
		default gives 2
	end 'r'
end 'matchRaw'

function matchCase(m Mixed) returns Index
	return match m 'c'
		neg gives 1
		big gives 2
	end 'c'
end 'matchCase'

function loop() returns Word
	var n = 0 as Word
	for i in 0 to Mixed.neg 'each'
		n = n + 1
	end 'each'
	return n
end 'loop'

function index(xs Array with Word) returns Word
	return try xs.get(Mixed.neg) otherwise 0
end 'index'

function hashOf(m Mixed) returns bool
	return m.hash() == m.hash()
end 'hashOf'

function equalsOf(m Mixed) returns bool
	return m == Mixed.neg and m.equals(Mixed.big)
end 'equalsOf'

function shown(m Mixed) returns String
	return "{m} {Mixed.neg} {D}"
end 'shown'

function main() returns ExitCode
	print("{cast(Mixed.neg)} {cmp(Mixed.neg)} {arith(Mixed.neg)} {pass(Mixed.neg)} {passCase()} {constPass()}\n")
	print("{matchRaw(Mixed.neg)} {matchCase(Mixed.big)} {loop()} {hashOf(Mixed.neg)} {equalsOf(Mixed.neg)} {shown(Mixed.neg)}\n")
	print("{defaulted()} {waves(Wave.low)} {waveCase()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/enum-full/error.r13-goodraws.maxon:65:9: argument type mismatch for 'r': expected 'Real', got 'FullRangeFloat' — 'Real' does not hold every value of 'FullRangeFloat': cast it with 'as Real', which fails or converts a value outside 'Real', or give it a type that 'Real' holds
error E3005: specs/enum-full/error.r13-goodraws.maxon:69:9: argument type mismatch for 'r': expected 'Real', got 'FullRangeFloat' — 'Real' does not hold every value of 'FullRangeFloat': cast it with 'as Real', which fails or converts a value outside 'Real', or give it a type that 'Real' holds
error E2015: specs/enum-full/error.r13-goodraws.maxon:88:13: Unsupported: a counted `for … in <lo> to|upto <hi>` range needs INTEGER bounds — got a 'Mixed'. The loop variable is a counter stepped by 1, which no other domain has a meaning for; iterate a `float`/`String` by indexing an `Array` over it
error E3005: specs/enum-full/error.r13-goodraws.maxon:95:16: Value -1 is outside the range of 'ElementIndex' (int(0 to 18446744073709551615))
```
