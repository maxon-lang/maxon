---
feature: enum
status: experimental
keywords: [enum, named constants]
category: type-system
---

## Documentation

# Enum

Enum define a named group of typed constant values. Unlike enums, enum support direct `==` and `!=` comparison and have no methods.

### Integer Enum

Cases without explicit values auto-increment from 0 (or from the previous explicit value + 1):

```text
enum Color
  red       // 0
  green     // 1
  blue      // 2
end 'Color'

enum HttpStatus
  ok = 200
  notFound = 404
  serverError = 500
end 'HttpStatus'

enum Priority
  low         // 0
  medium      // 1
  high = 10
  critical    // 11
end 'Priority'
```

### Float Enum

```text
enum Threshold
  low = 0.1
  medium = 0.5
  high = 0.9
end 'Threshold'
```

### String Enum

```text
enum ContentType
  json = "application/json"
  html = "text/html"
  plain = "text/plain"
end 'ContentType'
```

### Character Enum

```text
enum Escape
  newline = '\n'
  tab = '\t'
  null = '\0'
end 'Escape'
```

### Raw Value Access

All enum support `.rawValue` access. Simple enum return their ordinal (0, 1, 2...), while backed enum return their explicit value.

```text
enum Color
  red       // rawValue = 0
  green     // rawValue = 1
  blue      // rawValue = 2
end 'Color'

let c = Color.green
let ordinal = c.rawValue  // 1
```

```text
enum HttpStatus
  ok = 200
  notFound = 404
end 'HttpStatus'

let status = HttpStatus.ok
let code = status.rawValue    // 200
```

### name

All enum have a `.name` property that returns the member's name as a String:

```text
enum Color
  red
  green
  blue
end 'Color'

let c = Color.green
let n = c.name  // "green"
```

This is different from `rawValue` for backed enum - `name` always returns the case name:

```text
enum HttpStatus
  ok = 200
  notFound = 404
end 'HttpStatus'

let s = HttpStatus.notFound
let code = s.rawValue  // 404
let n = s.name         // "notFound"
```

### fromRawValue

The `fromRawValue` static method converts a raw value back to an enum. It returns an error enum that succeeds with the enum value if the raw value matches a case, or fails if no match is found.

For simple enum (no explicit backing values), the raw value is the ordinal (0, 1, 2, ...):

```text
enum Color
  red     // ordinal 0
  green   // ordinal 1
  blue    // ordinal 2
end 'Color'

let c = try Color.fromRawValue(1) otherwise Color.red  // Color.green
```

For backed enum, the raw value is the explicit backing value:

```text
enum HttpStatus
  ok = 200
  notFound = 404
end 'HttpStatus'

let status = try HttpStatus.fromRawValue(404) otherwise HttpStatus.ok
// status is HttpStatus.notFound
```

### fromName

The `fromName` static method converts a string name back to an enum. It returns an error enum that succeeds with the enum value if the name matches a case, or fails if no match is found.

```text
enum Color
  red
  green
  blue
end 'Color'

let c = try Color.fromName("green") otherwise Color.red  // Color.green
```

### Comparison

Enum support `==` and `!=` directly:

```text
let status = HttpStatus.ok
if status == HttpStatus.ok 'check'
  // ...
end 'check'
```

### Export

```text
export enum Permission
  none = 0
  read = 1
  write = 2
end 'Permission'
```

## Tests

<!-- test: basic-int -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	let c = Color.green
	if c == Color.green 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: explicit-int-values -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'

function main() returns ExitCode
	let s = HttpStatus.notFound
	if s == HttpStatus.notFound 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: auto-increment -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	let c = Color.blue
	let result = match c 'check'
		red gives 10
		green gives 20
		blue gives 30
	end 'check'
	return result
end 'main'
```
```exitcode
30
```

<!-- test: mixed-values -->
```maxon
enum Priority
	low
	medium
	high = 10
	critical
end 'Priority'

function main() returns ExitCode
	let result = match Priority.critical 'check'
		low gives 0
		medium gives 1
		high gives 10
		critical gives 11
	end 'check'
	return result
end 'main'
```
```exitcode
11
```

<!-- test: negative-int -->
```maxon
enum Temperature
	freezing = 0
	cold = -10
	warm = 25
end 'Temperature'

function main() returns ExitCode
	let result = match Temperature.warm 'check'
		freezing gives 0
		cold gives -10
		warm gives 25
	end 'check'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
25
```

<!-- test: not-equal -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	let c = Color.red
	if c != Color.blue 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: assignment -->
```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'

function main() returns ExitCode
	var d = Direction.north
	d = Direction.west
	if d == Direction.west 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: function-param -->
```maxon
enum Status
	on
	off
end 'Status'

function isOn(s Status) returns bool
	if s == Status.on 'check'
		return true
	end 'check'
	return false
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

<!-- test: return-type -->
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
	if r == Result.success 'test'
		return 1
	end 'test'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: keyword-as-case-name -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
Keywords can be used as enum case names.
```maxon
enum TokenKind
	function
	return
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	if
end 'TokenKind'

function main() returns ExitCode
	let t = TokenKind.function
	if t == TokenKind.function 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: float-backed -->
```maxon
enum Threshold
	low = 0.1
	medium = 0.5
	high = 0.9
end 'Threshold'

function main() returns ExitCode
	let t = Threshold.medium
	if t == Threshold.medium 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: string-backed -->
```maxon
enum ContentType
	json = "application/json"
	html = "text/html"
	plain = "text/plain"
end 'ContentType'

function main() returns ExitCode
	let ct = ContentType.json
	if ct == ContentType.json 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: char-backed -->
```maxon
enum Escape
	newline = '\n'
	tab = '\t'
end 'Escape'

function main() returns ExitCode
	let e = Escape.newline
	if e == Escape.newline 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: top-level-constant -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

let DEFAULT_COLOR = Color.green

function main() returns ExitCode
	if DEFAULT_COLOR == Color.green 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: export -->
```maxon
// --- file: defs/defs.maxon
export enum Permission
	none = 0
	read = 1
	write = 2
end 'Permission'

// --- file: main.maxon
function main() returns ExitCode
	let p = defs.Permission.read
	if p == defs.Permission.read 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: match-with-default -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'

function main() returns ExitCode
	let s = HttpStatus.notFound
	let result = match s 'check'
		ok gives 1
		notFound gives 2
		serverError gives 3
	end 'check'
	return result
end 'main'
```
```exitcode
2
```

<!-- test: string-interpolation -->
Integer enum interpolate as their backing value, not their case name.
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
end 'HttpStatus'

function main() returns ExitCode
	let s = HttpStatus.notFound
	let msg = "status: {s}"
	if msg == "status: 404" 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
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
error E3030: specs/constants/error.duplicate-case.maxon:4:2: duplicate enum case: 'red'
```

<!-- test: error.duplicate-value -->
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
error E3031: specs/constants/error.duplicate-value.maxon:4:2: duplicate raw value: '200'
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
error E3032: specs/constants/error.mixed-backing-types.maxon:4:2: raw value type mismatch: 'expected int, got String'
```

<!-- test: arithmetic-with-int -->
Integer-backed enum can be used in arithmetic expressions with integers.
```maxon
enum Step
	first
	second
	third
end 'Step'

function main() returns ExitCode
	let stride = 10
	let offset = Step.second * stride
	return offset
end 'main'
```
```exitcode
10
```

<!-- test: arithmetic-as-array-index -->
Integer-backed enum can be used to compute array indices.
```maxon
enum Slot
	a
	b
	c
end 'Slot'

let NUM_SLOTS = 3

function main() returns ExitCode
	let idx = Slot.b * NUM_SLOTS + Slot.a
	return idx
end 'main'
```
```exitcode
3
```

<!-- test: comparison-with-int -->
Integer-backed enum can be compared with integer values.
```maxon
enum State
	idle
	running
	done
end 'State'

function main() returns ExitCode
	let s = State.running
	if s >= State.idle and s <= State.done 'inRange'
		return 1
	end 'inRange'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: float-arithmetic -->
Float-backed enum can be used in arithmetic with floats.
```maxon
enum Weight
	light = 0.5
	heavy = 2.0
end 'Weight'

function main() returns ExitCode
	let scale = 4.0
	let result = Weight.light * scale
	if result == 2.0 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: float-comparison -->
Float-backed enum can be compared with float values.
```maxon
enum Threshold
	low = 0.1
	high = 0.9
end 'Threshold'

function main() returns ExitCode
	let val = 0.5
	if val > Threshold.low and val < Threshold.high 'inRange'
		return 1
	end 'inRange'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: string-comparison -->
String-backed enum can be compared with string values.
```maxon
enum ContentType
	json = "application/json"
	html = "text/html"
end 'ContentType'

function main() returns ExitCode
	let ct = "application/json"
	if ct == ContentType.json 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: char-comparison -->
Character-backed enum can be compared with character values.
```maxon
enum Escape
	newline = '\n'
	tab = '\t'
end 'Escape'

function main() returns ExitCode
	let ch = '\n'
	if ch == Escape.newline 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: error.unknown-case -->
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
error E3034: specs/constants/error.unknown-case.maxon:8:11: unknown enum case: 'green'
```

### Raw Value Access Tests

<!-- test: simple-enum-rawvalue -->
```maxon
enum Direction
	north
	south
	east
end 'Direction'

function main() returns ExitCode
	let d = Direction.south
	return try d.rawValue as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: int-backed-rawvalue -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'

function main() returns ExitCode
	let status = HttpStatus.notFound
	// Binding `.rawValue` to a name and using it as data (here, printing) is
	// fine; comparing that value with `==` is still E3097.
	let code = status.rawValue
	print("{code}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
404
```

<!-- test: raw-value-int -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'

function main() returns ExitCode
	let status = HttpStatus.ok
	// `.rawValue` may be observed as data but not compared (E3097); print it.
	print("{status.rawValue}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
200
```

<!-- test: raw-value-int-comparison -->
```maxon
enum Priority
	low = 1
	medium = 5
	high = 10
end 'Priority'

function main() returns ExitCode
	let p = Priority.high
	if p.rawValue > 5 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: float-backed-rawvalue -->
```maxon
enum Weights
	light = 1.5
	medium = 2.5
	heavy = 3.5
end 'Weights'

function main() returns ExitCode
	let w = Weights.medium
	let rawVal = w.rawValue
	if rawVal > 2.0 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: explicit-string-backed-rawvalue -->
```maxon
enum Planet
	earth = "Earth"
	mars = "Mars"
end 'Planet'

function main() returns ExitCode
	let p = Planet.mars
	// Binding `.rawValue` and using it as data (printing) is fine; comparing
	// that value with `==` is E3097.
	let name = p.rawValue
	print("{name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
Mars
```

<!-- test: explicit-char-backed-rawvalue -->
```maxon
enum CardSuit
	Hearts = 'H'
	Diamonds = 'D'
	Spades = 'S'
end 'CardSuit'

function main() returns ExitCode
	let suit = CardSuit.Diamonds
	let ch = suit.rawValue
	print("{ch}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
D
```

<!-- test: string-rawvalue-dynamic-comparison -->
```maxon
enum Planet
	earth = "Earth"
	mars = "Mars"
end 'Planet'

function getName() returns String
	return "Mars"
end 'getName'

function main() returns ExitCode
	let p = Planet.mars
	// Print the `.rawValue` and the dynamically-computed string; identical
	// output shows they match (comparing the accessor with `==` is E3097).
	let name = p.rawValue
	let expected = getName()
	print("{name}\n{expected}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
Mars
Mars
```

<!-- test: string-rawvalue-after-reassign -->
```maxon
enum Planet
	earth = "Earth"
	mars = "Mars"
end 'Planet'

function main() returns ExitCode
	var p = Planet.earth
	p = Planet.mars
	let name = p.rawValue
	print("{name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
Mars
```

<!-- test: float-rawvalue-in-function -->
```maxon

typealias Float = float(f64.min to f64.max)

enum Weights
	light = 1.5
	medium = 2.5
end 'Weights'

function getRaw(w Weights) returns Float
	return w.rawValue
end 'getRaw'

function main() returns ExitCode
	let w = Weights.medium
	let raw = getRaw(w)
	if raw > 2.0 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: int-rawvalue-in-function -->
```maxon

typealias Integer = int(i64.min to i64.max)

enum HttpStatus
	ok = 200
	notFound = 404
end 'HttpStatus'

function getCode(s HttpStatus) returns Integer
	return try s.rawValue as Integer otherwise panic("out of range")
end 'getCode'

function main() returns ExitCode
	let status = HttpStatus.notFound
	let code = getCode(status)
	if code == 404 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: string-rawvalue-function-param -->
```maxon
enum Planet
	earth = "Earth"
	mars = "Mars"
	venus = "Venus"
end 'Planet'

function getName(p Planet) returns String
	return p.rawValue
end 'getName'

function main() returns ExitCode
	let planet = Planet.mars
	let name = getName(planet)
	if name == "Mars" 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: char-rawvalue-function-param -->
```maxon
enum Grade
	excellent = 'A'
	good = 'B'
	average = 'C'
end 'Grade'

function getLetter(g Grade) returns Character
	return g.rawValue
end 'getLetter'

function main() returns ExitCode
	let grade = Grade.good
	let letter = getLetter(grade)
	if letter == 'B' 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

### Name Property Tests

<!-- test: name-simple -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	let c = Color.green
	let n = c.name
	print("{n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
green
```

<!-- test: name-int-backed -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
end 'HttpStatus'

function main() returns ExitCode
	let s = HttpStatus.notFound
	// `.name` may be observed as data but not compared (E3097); print it.
	print("{s.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
notFound
```

<!-- test: name-string-backed -->
```maxon
enum Planet
	earth = "Earth"
	mars = "Mars"
end 'Planet'

function main() returns ExitCode
	let p = Planet.mars
	// rawValue is "Mars", name is "mars" — print the name (comparing it is E3097).
	print("{p.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
mars
```

<!-- test: name-from-function -->
```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'

function getName(d Direction) returns String
	return d.name
end 'getName'

function main() returns ExitCode
	let d = Direction.west
	let n = getName(d)
	if n == "west" 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: name-reassign -->
```maxon
enum Status
	pending
	active
	done
end 'Status'

function main() returns ExitCode
	var s = Status.pending
	s = Status.done
	print("{s.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
done
```

<!-- test: name-float-backed -->
```maxon
enum Weights
	light = 1.5
	medium = 2.5
	heavy = 3.5
end 'Weights'

function main() returns ExitCode
	let w = Weights.heavy
	print("{w.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
heavy
```

<!-- test: name-char-backed -->
```maxon
enum CardSuit
	Hearts = 'H'
	Diamonds = 'D'
	Spades = 'S'
end 'CardSuit'

function main() returns ExitCode
	let s = CardSuit.Diamonds
	print("{s.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
Diamonds
```

### Accessor Comparison Is Rejected

Comparing an enum/union value's `.name`, `.ordinal`, or `.rawValue` accessor
with `==`/`!=` is a compile error (E3097). Checking which case a value is must
be done on the value itself (`value == Type.case` for a payload-free case) or
via `match` for a union — so adding a case forces every site to handle it
rather than silently slipping through. The accessors remain available to
*observe* a case's name/position/backing as data (print, serialize, etc.).

<!-- test: error.enum-accessor-comparison -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	let c = Color.green
	if c.ordinal == 1 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```maxoncstderr
error E3097: specs/constants/error.enum-accessor-comparison.maxon:10:15: cannot compare an enum's '.ordinal' with '==' — compare the value directly (e.g. `value == Type.case`), or use `match` for a union variant
```

### fromRawValue Tests

<!-- test: fromRawValue-simple -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function main() returns ExitCode
	let c = try Color.fromRawValue(1) otherwise Color.red
	if c == Color.green 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: fromRawValue-int-backed -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'

function main() returns ExitCode
	let status = try HttpStatus.fromRawValue(404) otherwise HttpStatus.ok
	if status == HttpStatus.notFound 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: fromRawValue-float-backed -->
```maxon
enum Weights
	light = 1.5
	medium = 2.5
	heavy = 3.5
end 'Weights'

function main() returns ExitCode
	let w = try Weights.fromRawValue(2.5) otherwise Weights.light
	if w == Weights.medium 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: fromRawValue-string-backed -->
```maxon
enum Planet
	earth = "Earth"
	mars = "Mars"
end 'Planet'

function main() returns ExitCode
	let p = try Planet.fromRawValue("Mars") otherwise Planet.earth
	if p == Planet.mars 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: fromRawValue-char-backed -->
```maxon
enum Grade
	excellent = 'A'
	good = 'B'
	average = 'C'
end 'Grade'

function main() returns ExitCode
	let g = try Grade.fromRawValue('B') otherwise Grade.average
	if g == Grade.good 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: fromRawValue-runtime -->
```maxon

typealias Integer = int(i64.min to i64.max)

enum HttpStatus
	ok = 200
	notFound = 404
end 'HttpStatus'

function getCode() returns Integer
	return 404
end 'getCode'

function main() returns ExitCode
	let code = getCode()
	let status = try HttpStatus.fromRawValue(code) otherwise HttpStatus.ok
	if status == HttpStatus.notFound 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: fromRawValue-failure -->
```maxon

typealias Integer = int(i64.min to i64.max)

enum HttpStatus
	ok = 200
	notFound = 404
end 'HttpStatus'

function getCode() returns Integer
	return 999
end 'getCode'

function main() returns ExitCode
	let code = getCode()
	let status = try HttpStatus.fromRawValue(code) otherwise HttpStatus.ok
	if status == HttpStatus.ok 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: error.fromRawValue-invalid-literal -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
end 'HttpStatus'

function main() returns ExitCode
	_ = try HttpStatus.fromRawValue(999) otherwise HttpStatus.ok
	return 0
end 'main'
```
```maxoncstderr
error E3034: <fragment>:8:21: no enum case with raw value '999': 'HttpStatus'
```

<!-- test: error.fromRawValue-type-mismatch -->
⚠ **THE ANCHOR IS THE OFFENDING ARGUMENT, not the member name.** Same code and
same sentence; the argument is the token that has to change.
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
end 'HttpStatus'

function main() returns ExitCode
	_ = try HttpStatus.fromRawValue("404") otherwise HttpStatus.ok
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:8:34: type mismatch: 'expected int, got String'
```

### fromName Tests

<!-- test: fromName-simple-success -->
```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'

function main() returns ExitCode
	let dir = try Direction.fromName("south") otherwise Direction.north
	if dir == Direction.south 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: fromName-simple-failure -->
```maxon
enum Direction
	north
	south
end 'Direction'

function getInvalidName() returns String
	return "invalid"
end 'getInvalidName'

function main() returns ExitCode
	let name = getInvalidName()
	let dir = try Direction.fromName(name) otherwise Direction.north
	if dir == Direction.north 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: fromName-int-backed -->
```maxon
enum HttpStatus
	ok = 200
	notFound = 404
end 'HttpStatus'

function main() returns ExitCode
	let status = try HttpStatus.fromName("notFound") otherwise HttpStatus.ok
	// fromName resolved to notFound (rawValue 404); the `otherwise` fallback
	// would print 200 instead. Comparing `.rawValue` directly is E3097.
	print("{status.rawValue}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
404
```

<!-- test: fromName-dynamic -->
```maxon
enum Color
	red
	green
	blue
end 'Color'

function getName() returns String
	return "green"
end 'getName'

function main() returns ExitCode
	let name = getName()
	let color = try Color.fromName(name) otherwise Color.red
	if color == Color.green 'check'
		return 1
	end 'check'
	return 0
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
error E3034: specs/constants/error.fromName-invalid-case.maxon:8:25: unknown enum case: 'invalid_case_name_that_does_not_exist'
```

<!-- test: keyword-case-rawvalue -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
Keyword-named enum cases have correct ordinal raw values.
```maxon
enum TokenType
	function
	return
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	if
end 'TokenType'

function main() returns ExitCode
	let t = TokenType.end
	return t.rawValue
end 'main'
```
```exitcode
2
```

<!-- test: keyword-case-with-method-rawvalue -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
Keyword-named enum cases can use rawValue.
```maxon
enum TokenType
	function
	return
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end
	if
end 'TokenType'

function main() returns ExitCode
	let t = TokenType.function
	return t.rawValue
end 'main'
```
```exitcode
0
```

### Programs of the adversarial reviews

<!-- test: h3-constant-2pow63 -->
A program of the review of constant fits, `review-char/holes/h3-constant-2pow63.maxon`: it compiles, and runs as the interpreter runs it.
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

function main() returns ExitCode
	print("{0 - i64.min} {i64.min / -1} {i64.min * -1}\n")
	let z = 0 - i64.min
	print("{z} {z > 0} {z < 5}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 9223372036854775808 9223372036854775808
9223372036854775808 true false
```

<!-- test: c1 -->
A program of the review of constant fits, `review-num/c1.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

let Big = u64.max - 5

let Neg = 0 - 9223372036854775807 - 1

function same(consumes x T) uses T returns T
	return x
end 'same'

function show(x T) uses T returns String where T implements Stringable
	return "<{x}>"
end 'show'

function greater(a T, b T) uses T returns bool where T implements Comparable
	return a > b
end 'greater'

function main() returns ExitCode
	print("{same(Big)} {same(u64.max)} {show(Big)} {show(u64.max - 1)}\n")
	print("{greater(Big, b: 1)} {greater(1, b: Big)} {Big > 1} {Big < 1}\n")
	let w = 0
	let f = Big as Full
	print("{w} {f} {f > 1}\n")
	var n = 0 as Full
	for i in f to u64.max 'e'
		n = try n + 1 otherwise 0
	end 'e'
	print("{n}\n")
	let v = u64.max as Full
	let m = match v 'm'
		18446744073709551615 gives "max"
		default gives "other"
	end 'm'
	print("{m} {Neg} {Neg < 0} {same(Neg)}\n")
	print("{Big:x} {Big:22} {Big + 0.0:.1} {Big.toString()} {Big.hash() == f.hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551610 18446744073709551615 <18446744073709551610> <18446744073709551614>
true false true false
0 18446744073709551610 true
6
max -9223372036854775808 true -9223372036854775808
fffffffffffffffa   18446744073709551610 18446744073709551616.0 18446744073709551610 true
```

<!-- test: c2 -->
A program of the review of constant fits, `review-num/c2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

let Big = u64.max - 5

function greater(a T, b T) uses T returns bool where T implements Comparable
	return a > b
end 'greater'

function main() returns ExitCode
	let f = Big as Full
	let one = 1 as Full
	print("{greater(Big, b: 1)} {greater(f, b: one)} {greater(Big, b: Big - 1)} {greater(18446744073709551610 as Full, b: one)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true true true true
```

<!-- test: c3 -->
A program of the review of constant fits, `review-num/c3.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

typealias Small = int(0 to 10)

let Big = u64.max - 1

let Half = 9223372036854775808

function main() returns ExitCode
	let s = 3 as Small
	let f = 5 as Full
	print("{Big > s} {s < Big} {Half > s} {Big == f} {Big > f} {Half - 1} {Half / 2}\n")
	let g = Big as Full
	print("{g > Half} {g mod Half} {Big mod 7} {Big xor Half} {Big shr 1}\n")
	let arr = [Big, Half]
	print("{try arr.get(0) otherwise 0} {try arr.get(1) otherwise 0}\n")
	let mx = Big if s > 2 else Half
	print("{mx}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true true true false true 9223372036854775807 4611686018427387904
true 9223372036854775806 0 9223372036854775806 9223372036854775807
18446744073709551614 9223372036854775808
18446744073709551614
```
