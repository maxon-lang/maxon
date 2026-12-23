---
title: Functions
description: "Declaring and calling functions: named arguments, defaults, overloads, closures, and purity."
sidebar:
  order: 7
---

## Declaration

```text
function name(param Type, other Type = default) returns ReturnType throws ErrorType
	statements
end 'name'
```

```maxon
typealias Amount = int(i64.min to i64.max)

function add(a Amount, b Amount) returns Amount
	return try a + b otherwise panic("overflow")
end 'add'

function greet(name String)
	print("Hello, {name}\n")
end 'greet'
```

- The label after `end` repeats the function's name.
- A function that returns a value declares `returns Type`; one that returns nothing omits the clause.
- A parameter is written `name Type`. Parameter types follow the
  [typealias rule](/docs/language/types/#primitives-go-through-a-typealias).
- A function that can fail declares `throws ErrorType` (see
  [Error Handling](/docs/language/error-handling/)).
- Name a parameter `_` to accept and ignore an argument: `function onClick(_ MouseEvent)`.
- An unmarked function is visible to its directory; `export` widens it to the tree rooted at its directory's
  parent, and `public` to every file (see [Visibility](/docs/language/namespaces/#visibility)).

## Named Arguments

Maxon calls use a **first-positional, rest-named** rule:

- The first argument is positional. When the callee's first parameter has a default, the first argument
  may also be written `name: value`, naming that parameter or any later one. Labelling a first argument
  whose parameter is required is **E2052** (`the first argument cannot be named because its parameter
  has no default`). For a method the first parameter is the one after the receiver; for a service
  message, the one after `self`.
- Every later argument is written `name: value`; omitting a label is **E2053**.
- Named arguments may appear in any order, and parameters with defaults may be omitted. The arguments are
  [computed in the order they are written](/docs/language/expressions/#evaluation-order), and then the defaults of those left out.

```maxon
typealias Amount = int(i64.min to i64.max)

function connect(host String, port Amount, secure bool = false) returns String
	return "{host}:{port} secure={secure}"
end 'connect'

function main() returns ExitCode
	print("{connect("localhost", port: 8080)}\n") // localhost:8080 secure=false
	print("{connect("example.com", secure: true, port: 443)}\n") // example.com:443 secure=true
	return 0
end 'main'
```

## Default Values

A parameter may declare a default, used when the call omits that argument. The default is any expression —
a literal, an enum case, a factory call, a byte string — and is evaluated at each call that needs it, after
the arguments that the call writes.

```maxon
typealias Retries = int(0 to 10)

enum Priority
	low
	medium
	high
end 'Priority'

function greet(name String, title String = "Mr.")
	print("Hello, {title} {name}\n")
end 'greet'

function schedule(job String, retries Retries = 3, level Priority = Priority.medium, separator Character = '/')
	print("{job}{separator}{retries}{separator}{level.name}\n")
end 'schedule'

function main() returns ExitCode
	greet("Smith") // Hello, Mr. Smith
	greet("Smith", title: "Dr.") // Hello, Dr. Smith
	schedule("backup") // backup/3/medium
	schedule("sync", level: Priority.high) // sync/3/high
	return 0
end 'main'
```

A default may sit on any parameter, before or after the required ones. When the first parameter has a
default, a call may omit it and name a later argument first:

```maxon
typealias Port = int(0 to 65535)

typealias Retries = int(0 to 10)

function connect(port Port = 80, retries Retries = 3)
	print("port {port}, {retries} retries\n")
end 'connect'

function main() returns ExitCode
	connect() // port 80, 3 retries
	connect(8080) // port 8080, 3 retries
	connect(port: 8080) // port 8080, 3 retries
	connect(retries: 5) // port 80, 5 retries
	return 0
end 'main'
```

A required parameter after a defaulted first one is named: `function f(a Integer = 1, b Integer)` is
called `f(b: 2)` or `f(5, b: 2)`.

A default is built by the code that leaves it out, so a default cannot need itself: one that omits its own
argument (`function a(x Num = a())`), two that omit each other, or a field default that builds a record or
reads a constant which needs that field's default again, is **E2012**, reported at the default of the cycle
whose name (`a.x`, `Type.field`) is the least. Passing a value breaks the cycle, so `function a(x Num = a(1))` compiles. A default that no
compiled call leaves out is never built. A generic type's default that calls itself on an ever deeper type
argument is **E3906**.

What a default makes ends with the statement of the call, as an argument made there does. A default that leaves out an argument
of its own runs that one's default too, and what the inner one makes ends where what the outer one makes ends, the last made
first, whether it gives a value or lends one: so a coroutine that the inner one started, and whose promise a value it made
holds, is cancelled at the end of the statement, after the call. A binding that keeps any of what the inner one made keeps all
of it. A call that gives a place or an
iterator out of a defaulted argument can be read in its own statement (`print("{longest().count()}\n")`), and binding, returning or
storing what it gives is **E3927** (**E3926** in a function that `returns borrowed`). A place lies in a defaulted argument only
where the function may return a place in it (see [Returning a Borrowed Place](/docs/language/ownership-and-borrowing/#returning-a-borrowed-place)), so `s.trim()` is
kept and returned like `s` itself, while an iterator is taken to borrow the argument whatever the function does with it. Copy
a returned place with `.clone()`, or pass the argument a variable that holds the value (in a function that `returns borrowed`,
a place that the function was lent).

A coroutine that the statement does not await, a message and the factory of a service own the default that the call leaves out,
for a `let` parameter too. One that makes a value gives it to them, whether or not its type can be copied. One that lends a
place gives them a copy of it, and is **E3901** at the call where the type has no `clone()`: write the argument there.

## Caller-Location Defaults (`__line__`, `__file__`)

`__line__` and `__file__` are legal **only** as a parameter's default value. They expand at each **call
site**, so a helper — an assertion, a logger — can report where it was called from:

| Default | Value at the call site | Declare the parameter as |
|---------|------------------------|--------------------------|
| `__line__` | the line of the callee's name | `SourceLineNumber` |
| `__file__` | the calling file's path, relative to the compile root, with `/` separators | `String` |

```maxon
function check(ok bool, message String, from String = __file__, at SourceLineNumber = __line__)
	if not ok 'failed'
		print("{from}:{at}: {message}\n")
	end 'failed'
end 'check'

function main() returns ExitCode
	check(1 + 1 == 2, message: "arithmetic")
	check(2 + 2 == 5, message: "expected 5") // main.maxon:9: expected 5
	check(false, message: "forwarded", from: "other.maxon", at: 42) // other.maxon:42: forwarded
	return 0
end 'main'
```

- Declare both or neither: a line number without its file names a line in no particular file.
- An explicit argument replaces the default, which is how a helper forwards the location it was given:
  `check(ok, message: m, from: from, at: at)`.
- `__file__` is always relative, so the same source builds the same binary on any machine.
- Anywhere else — an ordinary expression, a struct field default — is **E2060**.

## Preconditions

A function states a precondition with `requires` lines before every other statement of its body, and every call proves
it at compile time. The body knows the lines from its first statement, and nothing tests them when the program runs. An
interface states the lines of a requirement indented under its signature.

```maxon
typealias Index = int(0 to 1000)

interface Slots
	function read(slot Index) returns Index
		requires slot < 4
end 'Slots'

type Four implements Slots
	var base as Index

	static function create() returns Self
		return Self{base: 10}
	end 'create'

	function read(slot Index) returns Index
		return slot
	end 'read'
end 'Four'

function span(from Index, until Index) returns Index
	requires from <= until

	return until - from
end 'span'

function ask(source Slots, slot Index) returns Index
	if slot < 4 'inRange'
		return source.read(slot)
	end 'inRange'
	return 0
end 'ask'

function main() returns ExitCode
	print("{span(2, until: 5)} {ask(Four.create(), slot: 3)}\n") // 3 3
	return 0
end 'main'
```

- A line compares, with `<`, `<=`, `>`, `>=` or `==`, integer parameters, integer fields of a parameter or of `self`,
  the `count()` of an array and integer constants, each side moved by a number or not; `and` joins comparisons, and
  several lines all hold. Any other line is **E3975**, and a `requires` anywhere but the start of the body is **E3974**
  (a `while` states its invariant with `requires` too).
- A call that the analysis cannot prove is **E3976**, which names the comparison. An `if` that tests it, or a
  `requires` line of the calling function, proves it. A call with no call syntax is held the same way: a comparison's
  `equals` or `compare`, an interpolation's `toString`, `Type from` a literal, a `for`'s iteration calls, and a case of
  a service's message union.
- A method that meets a requirement of an interface has exactly the requirement's preconditions and states none itself,
  so a call through the interface proves what the method's body relies on; a method that meets several requirements needs
  the same lines on each (**E3977**).
- A key parameter beside one [table](/docs/stdlib/collections/#table) of its key type requires `k < t.count()` with no line
  written, which every call proves.
- A function with preconditions is not a function value, and a message of a service states none of its own (**E3978**).

## One Declaration per Name

Maxon has no overloading. A function name is declared once per directory, a method name once per type, and
an interface requirement name once per interface. A second declaration is
**E3006**, reported at its name:

```text
error E3006: main.maxon:5:10: duplicate definition of 'measure' — already declared as `function measure`
```

Give each function its own name, or make the differing argument optional with a default parameter:

```maxon
typealias Tally = int(0 to u64.max)

function measureNumber(value Tally) returns Tally
	return try value * 2 otherwise panic("overflow")
end 'measureNumber'

function measureText(value String) returns Tally
	return value.count()
end 'measureText'

function main() returns ExitCode
	print("{measureNumber(21)} {measureText("hello")}\n") // 42 5
	return 0
end 'main'
```

- Fields, cases, instance methods, static functions, `static let` declarations and nested typealiases
  share one namespace on a type. Any two declarations of the same name conflict, even across kinds.
  Two nested typealiases have their own diagnostic, **E3061**. A case's payload fields belong to that case.
- The body takes precedence over an extension, even in another file or module. Two extensions in one
  module follow the same rule as two declarations in the body. An extension cannot take a name the
  compiler reserves for the type. A [hidden library member](/docs/language/namespaces/#visibility) is absent for a program.
- Extensions in different modules are scoped. A use that sees two competing declarations of the name
  is ambiguous (**E3942**). The [layer rules](/docs/language/namespaces/#bare-names-and-ambiguity) for extension typealiases apply.
- A requirement belongs to its interface. An implementation on a conforming type can have the same
  name and takes precedence over a default from an interface extension.
- A standard-library operation that varies by argument type has one name per form: `Array.containsSequence`,
  `Array.sortBy`, `String.containsCharacter`, `String.sliceLength` and the like. See
  [STDLIB_REFERENCE.md](/docs/stdlib/).

## Parameter Passing

A parameter is a `let` borrow by default: it reads the caller's value, and reassigning or changing it is **E2013**
(`'n' cannot be changed because 'n' is a let parameter; write 'mutates' before it to change the caller's value, or
copy it into a var`). The convention is written before the parameter's name (see
[Ownership and Borrowing](/docs/language/ownership-and-borrowing/) for the full rules):

- `mutates n T` borrows the caller's variable to change it; the caller writes no marker, and the write reaches its
  variable:

```maxon
typealias Tally = int(0 to u64.max)

function increment(mutates n Tally)
	n = try n + 1 otherwise panic("overflow")
end 'increment'

function main() returns ExitCode
	var x = 10 as Tally
	increment(x)
	print("{x}\n") // 11
	return 0
end 'main'
```

- `consumes n T` takes ownership: the caller's value moves in, and the callee may move it on (store it, return it).
- `sets n T` is initialised by the callee.
- A message parameter and a factory parameter take no marker: a message hands its arguments to another green thread
  and a `spawn` hands the factory's arguments to the service, which owns them.
- Passing a `var` lets the callee's writes propagate. Any place you could assign to at that point may be passed: a
  local `var`, a field of a `var` (`p.x`), a field of the receiver (`count` or `self.count`), and a chain of them.
  A `let`, a literal, another expression or a temporary is **E2013**: bind it to a `var` first.
- A function type spells the convention: `typealias Step = function(mutates Tally)`. A function fits a function type
  only when every parameter's convention is the same as the type's (**E3005**).
- The variable passed to a `mutates` parameter must have the parameter's type, alias identity included: a `Narrow`
  variable at a `mutates Wide` parameter is **E3005**, because the callee may write any `Wide` there.
- Two arguments of one call never reach one place, and a place a call changes is not read by another operand of the
  same statement (**E3186**).

## Function Types and Function Values

Functions are values: a bare function name (no parentheses) is a reference to it, and it can be stored,
passed and returned. A function type is written with `function` and is always named by a typealias; the
alias is what appears in parameters, returns, fields and generic arguments.

```maxon
typealias Score = int(i64.min to i64.max)

typealias UnaryOp = function(Score) returns Score

function double(x Score) returns Score
	return try x * 2 otherwise panic("overflow")
end 'double'

function apply(f UnaryOp, x Score) returns Score
	return f(x)
end 'apply'

function pickDouble() returns UnaryOp
	return double
end 'pickDouble'

function main() returns ExitCode
	let f = pickDouble()
	print("{f(21)} {apply(double, x: 4)}\n") // 42 8
	return 0
end 'main'
```

A function value fits a function type only by variance. A read-only parameter
may be wider than the type's (the function accepts every value the type's callers pass), a `mutates`
parameter must be the same type and carry the same convention, and the result may be narrower (everything the function
returns is something the type promises). A bare `int` in the type's declaration is an unranged integer, so
a function over a narrower alias does not fit it. That is checked wherever the value meets the type: a
variable, a global, a field, a tuple or container element, a union payload, an argument and a `return`
are **E3005**, and an `as` cast is **E3009**. A call through a function value is checked against the type
the value is held at, and dispatches to the function it holds.

Omit `returns` for a function type that returns nothing: `typealias Callback = function()`. A function type cannot express `throws`, so a
throwing function cannot be used as a value (**E3101**) — wrap it in a function that handles the error.
`Type.method` written without its call — a static method, an instance method read through its type, or a
static the compiler provides such as `int.fromString` — is **E2078**, and assigning to one (`Ops.twice = f`)
is **E2013**; pass a closure that calls it, `apply(function(n) gives Ops.twice(n), x: 4)`. A call through a
function value hands a promise argument over to the callee. A function type spells
the conventions of its parameters (`function(mutates Row)`) and ends in `mutates captures` when its values may change
what they captured.
Function-type aliases are [brands](/docs/language/ranged-typealiases/#generic-instance-and-function-type-aliases-are-brands).

## Closures

A closure is an anonymous function written `function(parameters) gives expression`:

```maxon
typealias Score = int(i64.min to i64.max)

typealias UnaryOp = function(Score) returns Score

function apply(f UnaryOp, x Score) returns Score
	return f(x)
end 'apply'

function main() returns ExitCode
	var offset = 10 as Score
	let addOffset = function(n Score) gives try n + offset otherwise panic("overflow")
	offset = 20
	print("{apply(addOffset, x: 5)} {offset}\n") // 15 20: the closure keeps the offset it captured
	return 0
end 'main'
```

**The result of a closure.** An expected function type supplies the result when the closure omits `returns`.
Otherwise the body determines it. An integer constant or unnamed integer range widens to a signed 64-bit word
(unsigned past `i64.max`), and a float constant widens to the unnamed float. The rule applies inside tuples,
arrays and maps. A named result keeps its type. After `var f = function() gives 0.5`, you may assign
`f = function() gives 2.0`. To return a particular alias, write `function() returns Ratio gives 0.5`.

**A closure owns what it captures.** What a capture does depends on what is captured:

| Captured | Effect |
|----------|--------|
| a scalar | copied into the closure; writes on either side do not reach the other |
| a local that holds a record, a `String`, an array or a promise | **moved** into the closure when the closure is created; reading the local afterwards is **E3102** (`its ownership moved to the closure that captures it`) |
| a parameter, `self`, a field, a match binding or a loop variable | borrowed: the closure reads the value where it lies, and cannot outlive it (**E3925**) |
| a name an enclosing closure captured | taken from that closure's captures |

Clone a local before the closure when the function still needs it (`let mine = word.clone()`). A local
captured inside a loop is moved on the first trip, so the second is **E3102**. A capture moves its local
before the call it is an argument of runs, so that call may not also consume the local, take it by
reference or write it as its receiver (**E3102**); a call that only reads it may. Inside a closure, a captured name is the closure's own
copy, so passing it to a parameter the callee writes is **E2013**; pass a `clone()`.

A closure borrows what it only reads and owns what it moves in; a closure that writes what it captured is
`mutates captures`, and a write to what it borrows is **E3210** or **E2013** (see
[Ownership and Borrowing](/docs/language/ownership-and-borrowing/)). A write to its copy of a scalar that a `mutates` match binding or a
`for mutates` lends is **E2013** too, since the place it is lent from would never see it.

While a closure lives, what it borrows is not replaced: a `mutates` parameter, a `mutates` match binding, the variable of a
`for mutates`, or the `self` of a union, which a method of the union may replace, is not assigned, passed `mutates` or
changed by a method of its own (**E3186**). Its fields may change, and so may the parts of a record's or an array's `self`,
since the closure reads them when it is called. What a `mutates captures` closure changes is not used at all while it lives.

**A closure can go anywhere a value can.** A function value is one reference to a record holding the code
and the captures, so a closure may be returned, stored in a field, a container or
a union payload, and passed to `async`. A plain function is a record that
lives for the whole program. Copies share: `var g = f`, `g = f` and `f.clone()` hold the same closure.
A module-level `let` may hold a function value: a function name or a closure that captures nothing.

**A closure may not be stored into what it captures.** The record would hold the closure and the closure the
record, and neither would ever be released, so storing a closure — directly, or inside a value holding it —
into a record it captures or a record that record reaches is an error. The store is followed through fields,
elements, payloads, tuples, literals, clones, returned values and the functions a
closure is handed to, in the order the stores run, and each cycle is reported once, at the store that closes
it. Two names for one record that only exist at run time are beyond what the compiler can follow.

- A parameter's type may be omitted when the closure is written directly as a call argument whose parameter
  is declared with a function type: the closure's parameters take that type's parameters, in order, each its
  type and its convention — `scores.sortBy(function(a, b) gives b.compare(a))`, and `function(s, n) gives
  s.record(n)` where `function(mutates Session, Count)` is expected. A convention written on such a parameter
  must be the expected one, and a parameter written with a type keeps the convention it writes; otherwise the
  closure does not fit (**E3005**). A parameter past that function type's arity is **E2003**,
  and an omitted type anywhere else is **E2015**. A member called on an undefined
  function's result accepts an untyped closure argument, and the call's
  **E3004** is the error reported.
- Write `_` for a closure parameter you do not use.
- Inside an instance method a closure may use `self`; elsewhere `self` is **E2001**.
- Assigning to a captured `let` is an error, as it is outside the closure.
- A captured value answers the same fields, methods and enum or union accessors it answers outside the
  closure.

## Discarded Results

A call on its own line is a statement and its result is dropped. `_ = expr` discards a value that something made
(a call's result); a bare name or other expression that is not a call cannot stand alone as a statement (**E2001**).
The purity and unused-result rules (`E3064`, `E3065`) are lint rules, which `maxon lint` checks and `build` and `check` leave out.
