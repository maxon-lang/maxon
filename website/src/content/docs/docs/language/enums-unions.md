---
title: Enums & Unions
description: Simple and struct-backed enums, raw-value enums, and tagged unions with pattern matching.
sidebar:
  order: 5
---

## Enums

An `enum` declares a fixed set of named cases. Enum cases carry no associated data — a type whose cases
carry data is a [union](#unions). A case may have a **raw value** (see
[Raw-Value Enums](#raw-value-enums)).

### Simple Enums

```maxon
enum Direction
	north
	south
	east
	west
end 'Direction'

function main() returns ExitCode
	let dir = Direction.north
	if dir == Direction.north 'up'
		print("{dir.name}\n") // north
	end 'up'
	return 0
end 'main'
```

A case is written `Type.case`. Enum values compare with `==` and `!=`, and every payload-free enum is
automatically `Equatable` and `Hashable`, so it can be a `Map` key or `Set` element. Inside `match` arms,
cases are written bare (see [Match Statement](/docs/language/statements/#match-statement)).

### Enum Methods

An enum can declare instance methods after its cases. Inside one, `self` is the case value; inspect it with
`match self`. `Self.case` names a case of the enclosing enum.

```maxon
enum Direction
	north
	south

	function opposite() returns Direction
		return match self 'flip'
			north gives Self.south
			south gives Self.north
		end 'flip'
	end 'opposite'
end 'Direction'

function main() returns ExitCode
	print("{Direction.north.opposite().name}\n") // south
	return 0
end 'main'
```

- A method carries its own visibility — `export` or `public` — and is visible to its declaring directory
  without one, whatever the enum's own visibility. Calling an unmarked method from another directory
  is **E3008**.
- Inside a method, `self.name`, `self.ordinal` and `self.rawValue` read the case, and a
  [struct-backed](#struct-backed-enums) enum's backing field reads through `self` (`self.latency`). Any other
  `self.x`, and any assignment through `self`, is **E2015**.
- A `static function` is called through the type (`Direction.parse(text)`), with no `self`.

An `extension` of an enum adds methods the same way, in any file, and each is the enum's own at every
call:

```maxon
typealias Width = int(0 to 9)

enum Suite
	hearts
	spades
end 'Suite'

extension Suite
	function width() returns Width
		return 3
	end 'width'
end 'Suite'
```

A method name belongs to the enum once, so an extension method that repeats one the enum declares is
**E3006**. An extension may add a `static function` as well, and a nested `typealias` in one is **E2010**. The header may declare [`implements`](#enum-interface-conformance), which joins the
enum's own.

### Enum Properties

Every enum case has:

| Property | Result |
|----------|--------|
| `.name` | the case name as a `String` |
| `.ordinal` | the zero-based declaration position, an `ElementIndex` |
| `.rawValue` | the case's raw value (the ordinal when none is declared), of the backing type — for an integer backing a `Count`, or a `FullRangeInt` where a case is negative |

and every enum type has:

| Member | Result |
|--------|--------|
| `Type.allCases` | an `Array` of every case, in declaration order |
| `Type.allCaseNames` | an `Array with String` of every case name |
| `Type.fromName(name)` | the case with that name; throws `noSuchCaseName` when none matches |
| `Type.fromRawValue(raw)` | the case with that raw value; throws `noSuchRawValue` when none matches. An integer is compared as a number, so -1 is never the case of `u64.max` |

These four are built in: a method or a static let of one of their names that the enum declares, in its body
or in an extension, is **E3006**. So is a case of one of their names, with or without a raw value: a name
written after the type's name reads the built-in member, never the case. `clone`, `name`, `ordinal` and
`rawValue` are read from a value, so a case may take them. A case cannot take the name of a `hash` or
`equals` method the compiler grants to its enum or to a union's companion enum. Those methods can also
be called through the type, as in `Color.hash(value)`.

In both enums and unions a case and a `static let`, a static function or an instance method of the same
name are **E3006**. For example, `Listing.entry(value)` can call an instance method on `value` or construct
a payload case. Give the method and the case different names.

```maxon
enum Color
	red
	green
	blue
end 'Color'

function lookup(name String) returns Color
	return try Color.fromName(name) otherwise Color.red
end 'lookup'

function main() returns ExitCode
	for color in Color.allCases 'each'
		print("{color.name}={color.ordinal} ") // red=0 green=1 blue=2
	end 'each'
	print("\n{lookup("blue").name} {lookup("purple").name}\n") // blue red
	return 0
end 'main'
```

A literal name or raw value that matches no case is caught at compile time (**E3034**). Both lookups throw,
so they need `try`.

### Struct-Backed Enums

A case's raw value can be a record of compile-time constants, which attaches metadata to each case. Read
it through `.rawValue`:

```maxon
typealias Latency = int(0 to 50)

type OpMeta
	export let latency as Latency
	export let isMemory as bool
end 'OpMeta'

enum Instruction
	add = OpMeta{latency: 1, isMemory: false}
	load = OpMeta{latency: 4, isMemory: true}
	store = OpMeta{latency: 3, isMemory: true}
end 'Instruction'

function main() returns ExitCode
	let op = Instruction.load
	print("{op.rawValue.latency} {op.rawValue.isMemory}\n") // 4 true
	return 0
end 'main'
```

- Every case uses the same struct type and provides a value.
- Field values are compile-time constants: numbers, booleans, enum cases, top-level constants.
- The enum is stored as its ordinal; `.rawValue` builds the record on demand. `fromRawValue` is not
  available for a struct-backed enum.
- A backing field also reads directly off the value: `op.latency` is `op.rawValue.latency`. A field named
  `name`, `ordinal` or `rawValue` is reached only as `op.rawValue.name`, because the case accessors take
  those spellings.

### Enum Interface Conformance

An enum or a union can declare conformances after its name, and the clause means exactly what a `type`'s
means — most often `Error`, which has no requirements:

```maxon
enum FileError implements Error
	notFound
	permissionDenied
end 'FileError'

enum HttpError implements Error
	badRequest = 400
	notFound = 404
end 'HttpError'
```

The header is only `enum Name` and an optional `implements` clause; the backing type is inferred from the
raw values, never written. Anything else on the header line — `enum Colour int` — is **E2001**
(`unexpected token: 'int'`), and the same holds for a `union` header.

**An enum satisfies requirements with its own methods, and its values widen.** Any interface may be named,
not only `Error`: the enum's [methods](#enum-methods) are checked against the interface's requirements the
same way a type's are, and a value of the enum is then accepted wherever that interface is the declared
type — an interface-typed parameter, an interface-typed return, or an interface-typed field. Calls on it
dispatch through the witness table, as they do for any other conformer:

```maxon
typealias Integer = int(0 to 255)

interface Greeter
	function greet() returns Integer
end 'Greeter'

enum Step implements Greeter
	one
	two

	function greet() returns Integer
		return match self 'which'
			one gives 41
			two gives 7
		end 'which'
	end 'greet'
end 'Step'

function callGreet(g Greeter) returns Integer
	return g.greet()
end 'callGreet'

function main() returns ExitCode
	return callGreet(Step.one) // 41
end 'main'
```

A union conformer carrying a payload widens the same way; the widened value releases its box when it drops.

A requirement no method of the enum matches is **E3016**, and a clause naming an interface that does not
exist is **E3015** — both reported at the enum's name, exactly as for a `type`.

`extension Step implements Greeter` declares the same conformance from an extension, on an enum or a union,
and it is checked and dispatched like the enum's own clause. The extension's methods, or the enum's, satisfy
the requirements, and a requirement none matches is **E3016**.

A payload-free enum may also name [`Hashable`](/docs/language/composite-types/#hashable-and-hasher) or `Equatable` explicitly. The
compiler grants both to every payload-free enum already, and the granted implementation satisfies the
declared requirement; writing the clause is a statement of intent, not a demand for a hand-written
`hash()`.

## Raw-Value Enums

A raw value gives each case a constant: an integer, a float, a string, a character, a record, or a
function.

### Declaration

```maxon
enum HttpStatus
	ok = 200
	notFound = 404
	serverError = 500
end 'HttpStatus'
```

Cases without a value count up from 0, or from the previous explicit integer value plus one. Negative values
are allowed:

```maxon
enum Priority
	low // 0
	medium // 1
	high = 10
	critical // 11
end 'Priority'

enum Temperature
	cold = -10
	freezing = 0
	warm = 25
end 'Temperature'
```

Counting up applies only to integer raw values; a case without a value beside non-integer values is an
error.

### Backing Types

The raw values decide the backing type:

```maxon
enum Threshold
	low = 0.1
	high = 0.9
end 'Threshold'

enum ContentType
	json = "application/json"
	html = "text/html"
end 'ContentType'

enum Escape
	newline = '\n'
	tab = '\t'
end 'Escape'
```

`.rawValue` has the backing type — `ContentType.json.rawValue` is the `String` `"application/json"`.

A raw value that is a record or a function is built where it is read, the body of a closure in it included, so
a raw value whose closure reads what holds it, `one = function(n Count) gives apply(n, step:
Steps.one.rawValue)`, depends on itself and is **E2012**, as two or more that read each other are, and as one whose code
reads it again through a default it leaves out. Naming a case reads no raw value, so `one = Named{kind: Kinds.one}` is
no cycle. A closure in
a constant or a raw value that reads raw values through a value, `function(s Steps) gives s.rawValue`, names no
case to order them by. Where they have no type yet when it is checked — the raw values of `Steps` lead back to
that closure, or an enum or a union declared before `Steps` needs it first — it is **E3902**, and reading them
in a function makes it legal.

An integer or float raw value that a branch gives, `low = 1 + (1 if base > 5 else panic("x"))`, or that names a
constant that one does, is built at each read of that case's raw value, by `.rawValue`, a comparison, a
conversion to a number, interpolation or `fromRawValue`, which reads those it compares: a branch that panics
panics there. A case counted up from such a case is built with it.

One integer type holds the integer raw values of all the cases, so they lie all within `i64.min to i64.max` or all within
`0 to u64.max`, whether they are written, named, computed or counted up. A negative one beside one above `i64.max`, and a
case that counts up past `u64.max`, is **E3032** at the case that makes it so.

A raw value of an integer, float, string or character backing may be a named constant instead of a literal, and has every
rule a literal has: two cases whose constants hold the same value are a duplicate (**E3031**), a constant `"x"` beside a
literal `"x"` too; `fromRawValue` finds the case; and interpolating it writes the raw value.

A part of a constant is as known as a constant that holds it alone: an element of a tuple, a field of a record that a
literal factory fills from its parameters and literals, and the parts of those (`pair.0`, `info.n`, `nest.0.1`,
`Info.of(7).n`). So `first = pair.0` is that number whatever alias the element has, and a cast, an index or a `requires`
that the number meets needs no `try`.

```maxon
let json = "application/json"

enum ContentType
	structured = json
	page = "text/html"
end 'ContentType'
```
[Struct-backed enums](#struct-backed-enums) attach a record per case.

A string or a character written alone where a case's name goes names the case by its raw value: `"North"` is
`North = "North"`, and the text is the name, whatever it is. A case written so takes no `=` and no payload.

```maxon
enum Direction
	"North"
	"South"
end 'Direction'

enum City
	"New York"
	"Los Angeles"
end 'City'

enum Grade
	'A'
	'B'
end 'Grade'

function main() returns ExitCode
	let city = try City.fromName("New York") otherwise panic("no such case")
	print("{Direction.North} {city.rawValue} {Grade.B}\n") // North New York B
	return 0
end 'main'
```

**Function backing** attaches a function to each case; all cases share one signature, and `.rawValue` is
the function value:

```maxon
typealias Operand = int(i64.min to i64.max)

function doubleFn(x Operand) returns Operand
	return try x * 2 otherwise 0
end 'doubleFn'

function tripleFn(x Operand) returns Operand
	return try x * 3 otherwise 0
end 'tripleFn'

enum Op
	doubleOp = doubleFn
	tripleOp = tripleFn
end 'Op'

function main() returns ExitCode
	let f = Op.tripleOp.rawValue
	print("{f(14)}\n") // 42
	return 0
end 'main'
```

`fromRawValue` is available for integer, float, string and character backings, not for struct or function
backings.

### Comparison

Cases compare with `==` and `!=`. A string-backed case also compares directly with a `String`, and a
character-backed case with a `Character`, by its raw value:

```maxon
enum ContentType
	json = "application/json"
	html = "text/html"
end 'ContentType'

function isJson(c ContentType) returns bool
	return c == "application/json"
end 'isJson'
```

Comparing `.rawValue` itself with `==` is an error — compare the case (`value == Type.case`) instead.

### Match

A match on an enum names every case, bare (**E2026** lists any that are missing). `Type.case` in an arm is
**E3075**, a plain `default` arm is **E2046**, and covering a case twice is an error. An arm covering
several cases lists them with `or`, one per line:

```maxon
enum Priority
	low
	medium
	high = 10
	critical
end 'Priority'

function urgency(p Priority) returns String
	return match p 'check'
		low or
		medium gives "not urgent"
		high or
		critical gives "urgent"
	end 'check'
end 'urgency'
```

### Implicit Coercion to the Backing Primitive

A case of a simple, integer-backed or float-backed enum is used as its raw value wherever a number is
expected — a function argument, a collection element, a comparison, a `return`, a struct field — with no
`.rawValue`:

```maxon
enum JsonByte
	lBracket = 0x5B
	space = 0x20
end 'JsonByte'

function main() returns ExitCode
	var out = ByteArray.create(0)
	out.push(JsonByte.lBracket) // pushes 0x5B
	out.push(JsonByte.space)
	let first = out.get(0)
	print("{first == JsonByte.lBracket}\n") // true
	return 0
end 'main'
```

String-, character-, struct- and function-backed enums do not coerce; use `.rawValue`.

### Keywords as Case Names

A keyword can be a case name, since cases are always written qualified (`TokenKind.end`) or bare inside a
match arm:

```maxon
enum TokenKind
	function
	return
	end
	if
end 'TokenKind'
```

### Error Conditions

| Code | Cause |
|------|-------|
| E3030 | duplicate case name |
| E3031 | duplicate raw value |
| E3032 | raw values of different backing types in one enum, or integers that no one 64-bit integer type holds |
| E3034 | an unknown case (`Color.purple`), or a literal `fromName`/`fromRawValue` argument that matches no case |
| *(refused)* | comparing `.rawValue` with `==` |

## Unions

A `union` declares a fixed set of cases, each of which may carry **associated values**. A value of a union
is exactly one case with its payload, and `match` is how you read it.

```maxon
typealias Amount = int(i64.min to i64.max)

union Outcome
	success(value Amount)
	failure(code Amount, message String)
	pending
end 'Outcome'

function describe(r Outcome) returns String
	return match r 'show'
		success(v) gives "ok {v}"
		failure(code, message) gives "failed {code}: {message}"
		pending gives "waiting"
	end 'show'
end 'describe'

function main() returns ExitCode
	print("{describe(Outcome.success(42))}\n")
	print("{describe(Outcome.failure(404, message: "not found"))}\n")
	print("{describe(Outcome.pending)}\n")
	return 0
end 'main'
```

### Constructing Cases

A case with a payload is constructed like a call — first argument positional, the rest named after the
payload fields: `Outcome.failure(404, message: "not found")`. A case without a payload is written like an
enum case: `Outcome.pending`.

Payloads may be integers, floats, booleans, strings, records, unions and collections, the union itself among them
where another case holds none of it ([Recursive Types](/docs/language/composite-types/#recursive-types)). An integer
literal passed for a `float` payload widens to the float: `Reading.celsius(21)` carries `21.0`.

### Payload Declarations

A payload is declared by its name and type. A match binding of it is a `let`: assigning it is **E2013**
(`'callee' is a let and cannot be reassigned`). The binding is a read-only place: a field store into it, a `push` on the
array it holds, a `mutates self` method on it or passing it to a `mutates` parameter is **E2013** too, whose message says
the binding borrows part of the match subject and cannot be changed. To change a payload where it lies, mark the binding
`mutates` ([Changing a Payload in Place](#changing-a-payload-in-place)); to give a union a new case, assign it one:
`b = Box.full(42)`. A union whose payloads are all value types is itself a value type.

```maxon
typealias Weight = int(0 to 100)

union Op
	call(callee ByteArray, weight Weight)
	nop
end 'Op'

function main() returns ExitCode
	let op = Op.call(b"emit", weight: 3)
	match op 'show'
		call(callee, weight) then print("{callee.count()} {weight}\n") // 4 3
		nop then print("nop\n")
	end 'show'
	return 0
end 'main'
```

### Pattern Matching

In a `match`, `caseName(a, b)` binds the payload for that arm; the bindings are local to the arm.

- The number of bindings matches the case's payload fields.
- Discard one binding with `_`: `failure(_, message)`.
- To ignore the whole payload, omit the parentheses: `success then …`.
- `mutates` before a binding lends that payload to be [changed in place](#changing-a-payload-in-place).
- An `or`-chain can list payload cases bare; their payloads are not accessible in that arm.
- An arm that binds a payload covers exactly one case: every case in the arm's `or`-chain must bind the
  slots the arm reads, so a binding beside a payload-less or bare case (`stay or walk(dir)`) is **E3129**.
  Give each case its own arm.
- A match on a union must cover every case (**E2026**); use `default throws` or `default panic(…)` for a
  deliberate catch-all (see [Statements](/docs/language/statements/#default-throws-and-default-panic)).

### Payload Bindings

A match binding names the payload the matched union holds. With no marker it is a `let`, a read-only place whatever
the scrutinee is: writing a field of a payload record in place (`value.count = value.count + 1`) or handing the record to
a function that writes it is **E2013**. A plain `match` borrows its subject, so an arm that moves a payload out needs
`match consumes` (see [Ownership and Borrowing](/docs/language/ownership-and-borrowing/)).

### Changing a Payload in Place

`case(mutates name)` lends a payload to the arm to change, with no copy. `name` stands for the payload where it lies in
the subject: a `mutates self` method, a `mutates` argument or a store into a field changes it there, and `name = value`
writes `value` into it and drops what it held. A number or other scalar bound so is written through too, where an
unmarked binding of one is a copy. The marker stands before each binding that changes.

```maxon
typealias Count = int(0 to 1000)

type Port
	export var waits as Count

	static function create() returns Port
		return Port{waits: 0}
	end 'create'

	function wait(mutates self)
		self.waits = try self.waits + 1 otherwise 0
	end 'wait'
end 'Port'

union Link
	port(p Port)
	retries(left Count)
end 'Link'

function advance(mutates link Link)
	match link 'step'
		port(mutates p) then p.wait()
		retries(mutates left) then left = try left - 1 otherwise 0
	end 'step'
end 'advance'

function show(link Link)
	match link 'each'
		port(p) then print("waited {p.waits}\n")
		retries(left) then print("{left} left\n")
	end 'each'
end 'show'

function main() returns ExitCode
	var a = Link.port(Port.create())
	var b = Link.retries(3)
	advance(a)
	advance(b)
	show(a) // waited 1
	show(b) // 2 left
	return 0
end 'main'
```

- The subject is a place the function may change: a `var`, a `mutates` parameter, `self` in a `mutates self` method, a
  `var` field, an element or what a call lends to be changed. The marker on a `let`, a temporary or any other read-only
  place is **E2013**, and on a frozen value **E3197**.
- A marked arm does not use its subject: reading it, changing it or matching it again there is **E3186**, also where
  the marked payload is a scalar. A place disjoint from the subject stays usable, to read and to assign (`self.other` in a
  match on `self.link`). The payloads of one case are separate places, so two marked ones can be passed `mutates` to one call.
- The subject's place is found once, before the arm is chosen: an arm of a match on
  `try links.get(i) otherwise panic("no link")` that assigns `i` still writes the element that was matched.
- A marked binding is not moved out (**E3900**); `exchange(name, value: v)` puts `v` in the payload's place and gives
  back what it held.
- Each write takes effect as it is made, so what an arm wrote stays when a `throw`, a `break` or a `return` leaves it.
- The arms of a `match consumes` own their payloads, and the marker is refused there.
- In a `mutates self` method, a change of a payload of `self` reaches the caller's value however the union is held, also
  where the method is called through an interface value. A union held as one value rather than in a box, such as one with
  a single payload case beside one without, is replaced by such a change, so a `self` of one that is passed by value is
  not held across a call that changes it: `self.show(self.renew())` is **E3186** where `show` reads its `self`, and allowed
  where `show` is `mutates self`, which is given the place.

### Comparing Union Values

Unions have no `==` or `!=` (**E3066** `cannot compare union values using '==', use 'match' instead`).
Inspecting a union through `match` means that adding a case later flags every place that must decide what
to do with it. For the same reason unions are not automatically `Equatable` or `Hashable`; a union may
still declare `implements Equatable` with its own `equals` method and call it explicitly.

A union value is not a number: an arithmetic, bitwise or shift operator, unary `-` or `not` refuses a union
operand (**E2004** `Cannot operate on Shape and int`, or **E3005**), and so do a condition and a counted
`for` range bound. Read the case through `match`, or its tag through `.ordinal` or `.rawValue`.

### Union Properties

A union value has `.name`, `.ordinal` and `.rawValue`, and a union type has `Type.allCaseNames` and
`Type.fromName(name)`. `fromName` takes the payload as extra arguments when the name is a literal
(`Container.fromName("value", 42)`); with a run-time string it only produces cases without a payload.
There is no `.allCases`, because a payload case has no single value — use `.unionCases` below.

For a user-declared generic union, `fromName` infers the type arguments just as the case constructor does. For example,
`Choice.fromName("empty")` has no payload to infer from. An `as Choice with String` annotation, a parameter,
a field or a return type can supply the instance. You can also declare `typealias StringChoice = Choice with String`
and call `StringChoice.fromName("empty")`. If any type argument remains unknown, the call is **E3179**, even
when that argument has a `Droppable` bound.

A union's case takes no name that is read from the type: `fromName`, `allCaseNames`, `unionCases`, or
`fromRawValue` and `allCases`, which its `.unionCases` enum reads for the same cases. Each is **E3006**, with
or without a payload. A method or a static let named `fromName` or `allCaseNames` is **E3006** too; one named
`fromRawValue` or `allCases` is the union's own. A [service](/docs/language/async/#services--spawn)'s message union and request
union have a case for each message, so the same names are **E3006** for a message at each
`Service.Message` and each `Service.request` written. A service that writes neither may declare them.
No `extension` adds a member named `Message` or `request` to a service that has that union: **E3006**.

A case can declare an explicit integer tag, which becomes its `.rawValue` (the `.ordinal` is still the
declaration position). One integer type holds all the tags, as it does an enum's integer raw values
([Backing Types](#backing-types)):

```maxon
typealias Id = int(0 to 255)

union Instr
	add(dest Id, src Id) = 5
	neg(dest Id) = 9
end 'Instr'
```

### Union Methods

A union can declare instance methods; inspect `self` with `match`:

```maxon
typealias Amount = int(i64.min to i64.max)

union Shape
	circle(radius Amount)
	square(side Amount)
	point

	function area() returns Amount
		return match self 'calc'
			circle(r) gives try 3 * r * r otherwise 0
			square(s) gives try s * s otherwise 0
			point gives 0
		end 'calc'
	end 'area'
end 'Shape'

function main() returns ExitCode
	print("{Shape.square(4).area()}\n") // 16
	return 0
end 'main'
```

As with enums, a method carries its own visibility, and a union may declare a `static function`. An `extension`
of a union adds methods under the rules of an [enum's extension](#enum-methods). Through
`self`, a method reads `self.name`, `self.ordinal`, `self.rawValue` and a
[struct-backed](#struct-backed-unions) union's backing field; a case's payload (`self.radius`) is
**E2015**, and `match self` binds it.

### Representation

A union with no payload is a bare tag. A union of two cases, one that carries a value and one that carries
nothing, is that value alone where the value's type has a bit pattern that no value of it has (a record, an
array, a `String`, an integer with room below its range, an enum or a `bool`, among others): the pattern stands
for the empty case, as in `Option with Point`. Otherwise, a union of at most seven cases, each with no payload
or exactly one heap value (a record, an array, a map, a function value, an interface value, a frozen value, a
service handle or a promise), is one machine word: the payload's address with the case's key in its low three
bits, or the key alone for a case with no payload. Making such a case allocates nothing beyond the payload,
and dropping the union releases the payload its key names. Every other union with a payload is a heap box that
holds the case and its payload: for example one with eight or more cases, one with a case of two payloads, or
one with a payload that is a number, a `bool`, an enum, a `String`, a `Character` or another union. A case
with no payload of such a union is one shared value in the program's data, so making it allocates nothing
(a service's message union excepted, whose box is the queued message). An
instance of a generic union is judged by its type arguments. The forms behave alike: the same ownership, the
same `match`, the same diagnostics.

### Union Interface Conformance

```maxon
typealias HttpCode = int(100 to 599)

union FetchError implements Error
	notFound
	status(code HttpCode)
end 'FetchError'
```

Unions and enums are the types that can be thrown (see
[Error Handling](/docs/language/error-handling/#defining-error-types)).

### Struct-Backed Unions

Each case can also carry a compile-time record, exactly like a
[struct-backed enum](#struct-backed-enums). The payload and the record are
independent: `match` reads the payload and `.rawValue` reads the record.

```maxon
typealias Latency = int(0 to 50)

typealias Slot = int(0 to 255)

type OpMeta
	export let latency as Latency
	export let isMemory as bool
end 'OpMeta'

union MachineOp
	movImm(dest Slot, value Slot) = OpMeta{latency: 1, isMemory: false}
	load(dest Slot, addr Slot) = OpMeta{latency: 4, isMemory: true}
	store(addr Slot, src Slot) = OpMeta{latency: 3, isMemory: true}
end 'MachineOp'

function main() returns ExitCode
	let op = MachineOp.load(1, addr: 2)
	print("{op.rawValue.latency} {op.rawValue.isMemory}\n") // 4 true
	return 0
end 'main'
```

Every case uses the same record type and provides a value of compile-time constants.

### Union Cases (Discriminant as an Enum)

A union `U` with a case that carries a payload has a companion enum `U.unionCases` with one bare case per union case, in
declaration order. It is an ordinary enum — `.allCases`, `.allCaseNames`, `.fromRawValue`, `.fromName`, `.name`,
`.ordinal`, `.rawValue` — and a `match` over it is exhaustiveness-checked. So does every union the compiler makes, whatever
its cases carry: a [service](/docs/language/async/#services--spawn)'s message union and request union, the error of a send
(`Store.put.sendError.unionCases`) and the built-in `WaitDeadline` and `FileCreatedTime`. The companion holds no type
parameter, so a generic union's and a generic service's are named bare, `Box.Message.unionCases`, in a type as in a value.

That makes serialization safe to extend: write a case's `rawValue` next to its payload, and on reading, lift
the stored tag back with `fromRawValue` and `match` on it. Adding a case to `U` adds it to `U.unionCases`,
so both the writer's and the reader's `match` stop compiling until they handle it.

```maxon
typealias Amount = int(i64.min to i64.max)

union Shape
	circle(radius Amount)
	square(side Amount)
	point
end 'Shape'

function kindOf(tag Amount) returns String
	let kind = try Shape.unionCases.fromRawValue(tag) otherwise panic("unknown Shape tag {tag}")
	return match kind 'kind'
		circle gives "circle"
		square gives "square"
		point gives "point"
	end 'kind'
end 'kindOf'

function main() returns ExitCode
	let s = Shape.square(3)
	print("{kindOf(try s.rawValue as Amount otherwise 0)}\n") // square
	return 0
end 'main'
```

The tags are declaration positions unless a case declares its own, so reordering cases changes stored
tags; treat a persisted union as append-only.
