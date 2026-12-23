---
title: Error Handling
description: Throwing functions, try ... otherwise, try blocks, and error propagation.
sidebar:
  order: 10
---

Maxon has two kinds of failure:

- **Errors** are expected outcomes — a missing file, invalid input. A function declares the error type it
  `throws`, and every caller handles it with `try`. There are no exceptions that unwind silently, no null
  values and no optional types.
- **Panics** are bugs — a broken invariant, an out-of-range value reaching a checked place. A panic stops
  the program with a message and its source location, and cannot be caught.

## Defining Error Types

An error type is an `enum` or a `union` that implements `Error`:

```maxon
typealias HttpCode = int(100 to 599)

enum FileError implements Error
	notFound
	permissionDenied
	alreadyExists
end 'FileError'

union FetchError implements Error
	timedOut
	status(code HttpCode)
end 'FetchError'
```

A union error carries data about the failure, read back with `match`. Only enum and union values can be
thrown; throwing a record is **E3005** (`throw requires an error enum value`).

## Throwing Functions

A function that can fail declares its error type with `throws`, after any `returns`:

```maxon
typealias Amount = int(i64.min to i64.max)

enum ParseError implements Error
	empty
	invalidSyntax
end 'ParseError'

function parseDigit(s String) returns Amount throws ParseError
	if s.isEmpty() 'empty'
		throw ParseError.empty
	end 'empty'
	return match s 'digit'
		"0" gives 0
		"1" gives 1
		"2" gives 2
		default throws ParseError.invalidSyntax
	end 'digit'
end 'parseDigit'

function requireName(name String) throws ParseError
	if name.isEmpty() 'missing'
		throw ParseError.empty
	end 'missing'
end 'requireName'
```

`throw` is legal only in a function that declares `throws`, and the value must be of the declared type.

A function that declares `throws` must be able to throw: its body needs a `throw`, a `default throws`, an
`otherwise` that throws, or a bare `try` that passes an error on (see [Error Propagation](#error-propagation)).
A clause with none of these is an error, since every
caller would handle an error that cannot arrive. A handled `try … otherwise`, an `if try`, and a `throw`
caught by a [`try` block](#try-blocks) keep the error inside the function. A method implementing an interface
requirement keeps the clause the requirement fixes (**E3016**).

## Panic

`panic("message")` stops the program. The message may be interpolated. The program writes the message with
its source location to stderr and exits with code **2**:

```maxon
typealias Amount = int(i64.min to i64.max)

function processValue(x Amount) returns Amount
	if x < 0 'negative'
		panic("processValue: negative input, got {x}")
	end 'negative'
	return try x * 2 otherwise panic("overflow")
end 'processValue'

function main() returns ExitCode
	print("{processValue(-3)}\n")
	return 0
end 'main'
```

```text
panic at main.maxon:5: processValue: negative input, got -3
stack trace, build 142f07ab6490cc72
main thread: 0x3772 0x3745 0x370d 0x3665 0x36a1 0x88ba 0x88f2 0x338 0x352 0x2bb
main thread:
  in export::processValue at main.maxon:5:3
  in export::main at main.maxon:11:2
```

The first line says what happened. The next two are the build ID of the executable and the calls that led there, as offsets
in the program's code. The lines after them name those calls, which the program reads from its `.mxdbg` sidecar: they are
written where the sidecar is beside the executable, as `maxon build` leaves it and as `maxon execute`, `maxon run <task>` and
`maxon test` run a program. Without it the offsets stand alone, and `maxon debug --symbolize` names them from a copy of the
build's sidecar (see [Stack traces](/docs/cli/#stack-traces)). A `wasm32-wasi` program writes the first line only.
A panic ends the process at once, and a value still alive is not ended: no destructor runs and nothing is dropped. A
recursion that outgrows its thread's stack stops with `panic: stack overflow at rip=0x<address> diag_base=0x<address>`, a stack trace and exit code 2 on
every native target: `diag_base` is where the program's code starts in memory, against which `maxon debug --symbolize` maps
`rip` to its line. A range failure, a negative shift count and
`i64.min / -1` are not panics: they are `ArithmeticError` failures covered by `try` (see [Range Checks](/docs/language/ranged-typealiases/#range-checks)).

Use `panic` for invariant violations and unreachable paths; use `throw` for conditions a caller should
handle.

## Calling Throwing Functions

Every call to a throwing function — including a call to a throwing interface method and an `await` of a
throwing promise — is marked with `try`, except inside a [`try` block](#try-blocks) or a
[`test` body](/docs/language/testing/#uncaught-errors-in-tests), whose handler takes it. Anywhere else a call without it is
**E3057** (`throwing function requires try`), naming the function as it was declared
(`'stdlib.Expect.equal'`). `try` is followed by exactly one of:

- **nothing** — propagate the error to the caller ([Error Propagation](#error-propagation)), or
- an **`otherwise`** clause that handles it.

## Handling Errors with `otherwise`

### Default Value

```maxon fragment
let digit = try parseDigit(text) otherwise 0
```

If the call throws, the expression takes the fallback value, which must have the call's result type.

### Ignore

```maxon fragment
try requireName(name) otherwise ignore
```

Discards the error. Reserve it for best-effort work such as cleanup.

### Panic

```maxon fragment
let slot = try slots.get(index) otherwise panic("unreachable: index was validated")
```

Turns an error that cannot happen into a panic, instead of hiding it behind a made-up default.

### Single Statement

`return`, `break`, `continue` or `throw` on the error path:

```maxon fragment
typealias Amount = int(i64.min to i64.max)

typealias StringArray = Array with String

enum AppError implements Error
	badInput
end 'AppError'

function firstDigitOrMinusOne(text String) returns Amount
	let value = try parseDigit(text) otherwise return -1
	return value
end 'firstDigitOrMinusOne'

function sumDigits(parts StringArray) returns Amount
	var total = 0 as Amount
	for part in parts 'each'
		let d = try parseDigit(part) otherwise continue // skip bad parts
		total = total + d
	end 'each'
	return total
end 'sumDigits'

function strictDigit(text String) returns Amount throws AppError
	return try parseDigit(text) otherwise throw AppError.badInput // convert the error
end 'strictDigit'
```

Each statement follows its usual rules: `break` and `continue` need a loop, `throw` needs a `throws` clause,
and `return` needs an enclosing function (see [Top-Level Bindings](/docs/language/variables/#top-level-bindings) for a handler in an
initializer).

### Block Handler

```maxon fragment
try parseDigit(text) otherwise 'failed'
	print("could not parse {text}\n")
	return 1
end 'failed'
```

### Block with Error Binding

`otherwise (e)` binds the error value for a `match`:

```maxon fragment
try parseDigit(text) otherwise (e) 'failed'
	match e 'kind'
		empty then print("no input\n")
		invalidSyntax then print("not a digit\n")
	end 'kind'
end 'failed'
```

If the kind of error does not matter, use the plain block form.

### One Error Type per `try`

A `try` expression and an `if try` cover the failures of **one** error type, whatever their handler is:
`otherwise <value>`, `panic`, `ignore`, `return`, `break`, `continue`, `throw`, or a block with or without
`(e)`, and `if try` with or without `else (e)`. A handler answers an error type, and one that named no error
would otherwise take a failure it was never written for. Every failure a `try` covers has a type:

- a call's or an `await`'s declared `throws` (an awaited send and its reply count as one failure);
- `ArithmeticError` for arithmetic and a narrowing numeric cast;
- `ArrayError` and the like for an access the range analysis does not prove;
- `CastError` for an interface recovery;
- the type of the value, for a `throw`.

Several operations that fail with one type are legal under one `try`: in
`try total * 10 + d as Number otherwise panic("overflow")` the multiplication, the addition and the cast all fail with
`ArithmeticError`. So is a call of a function that `throws ArithmeticError` followed by a cast.

A failure of a second type is **E3991**, reported at the second source and naming both expressions with their
error types:

```maxon fragment
let byte = try parseDigit(text) as Byte otherwise panic("out of range") // E3991: ParseError and ArithmeticError
```

Handle each type on its own. Bind the call, which passes its error on, and then convert under a second `try`:

```maxon fragment
let digit = try parseDigit(text) // a ParseError propagates to our caller
let byte = try digit as Byte otherwise panic("out of range")
```

or give the call a handler of its own:

```maxon fragment
let byte = try (try parseDigit(text) otherwise 0) as Byte otherwise panic("out of range")
```

`try (try parseDigit(text)) as Byte otherwise panic("out of range")` is still **E3991**: the inner `try` passes
its error to the outer handler, so the outer `try` covers both types. A [`try` block](#try-blocks) whose handler
names no error still takes every error; that is what the block is for.

## Error Propagation

A bare `try` passes the error on to the caller. It is legal only in a function that declares `throws` with
the **same** error type:

```maxon fragment
function doubleDigit(text String) returns Amount throws ParseError
	let d = try parseDigit(text) // a ParseError propagates to our caller
	return d * 2
end 'doubleDigit'
```

- In a function with no `throws` clause it is **E3059** (`the error has nowhere to go`).
- When the callee's error type differs from the function's, it is **E3059** (`try propagates 'E' but
  enclosing function throws 'Other' — add 'otherwise' to convert`); convert with
  `otherwise throw Other.case`.
- Inside a [test](/docs/language/testing/#uncaught-errors-in-tests), a bare `try` on any error type is allowed, and so is
  leaving the `try` out: an error that reaches it fails the test.

## Try Blocks

A `try` block runs several statements and sends every error to one handler. Inside the block, calls to
throwing functions, calls to throwing interface methods and `await`s of throwing promises need no `try` of
their own:

```maxon
typealias Amount = int(i64.min to i64.max)

enum FileError implements Error
	notFound
	badPort
end 'FileError'

function readConfig(name String) returns String throws FileError
	if name == "missing" 'absent'
		throw FileError.notFound
	end 'absent'
	return "port=80"
end 'readConfig'

function parsePort(text String) returns Amount throws FileError
	if text == "port=80" 'ok'
		return 80
	end 'ok'
	throw FileError.badPort
end 'parsePort'

function load(name String)
	try 'reading'
		let raw = readConfig(name)
		let port = parsePort(raw)
		print("port {port}\n")
	end 'reading' otherwise (e) 'handler'
		match e 'kind'
			notFound then print("missing\n")
			badPort then print("bad config\n")
		end 'kind'
	end 'handler'
end 'load'

function main() returns ExitCode
	load("app") // port 80
	load("missing") // missing
	return 0
end 'main'
```

- The block must contain at least one operation that can fail (**E3944** otherwise).
- The `otherwise` clause is one of:
  - a **handler block** `otherwise (e) 'label' … end 'label'`, which must `match` on the binding (**E3084**);
  - **`otherwise [(e)] panic("message")`**, which panics if the block throws;
  - **`otherwise [(e)] throws ErrorType.case`**, which throws a fixed error to the caller — the binding
    can be wrapped as a payload: `otherwise (e) throws AppError.wrap(e)`.
- A handler that names the error, `otherwise (e)`, takes one error type, and `e` has that type: arms use bare
  case names. A failure of a second type in the block is **E3991** (see
  [One Error Type per `try`](#one-error-type-per-try)): give it a `try … otherwise` of its own, or drop `(e)`, since a
  handler that names no error takes every error.
- When that type is a union with payloads, every path through the handler must match `e` exactly
  once (an error): not twice, not inside a loop the handler opens (its `while` condition included), and not
  on only some paths — a `return`, `throw`, `break`, `continue` or propagated error before the match is
  refused, as is a match on one branch of an `if`, on the right of `and`/`or`, or in an arm another arm falls
  through into, where the other path continues without one.
  Statements before the match are fine, and so is one match on each branch of an `if`/`else`. Match `e`
  once and bind what the rest of the handler needs in its arms.
- A call inside the block with its own `try … otherwise` handles its own error, which does not reach the
  block's handler. Nested try blocks compose the same way: an error goes to the innermost block around it.
- An explicit `try` covers its whole expression. A throwing argument, operand, method receiver or range bound
  inside it — `h()` in `try g(h()) otherwise 0` — is handled by that `try`'s `otherwise`, not by the block's handler,
  and fails with the same error type as `g` (a second type is **E3991**).

## Conditional Try (`if let … = try`)

`if let` runs a block only when a throwing call succeeds, binding its result:

```maxon fragment
if let value = try parseDigit(text) 'parsed'
	print("got {value}\n")
end 'parsed' else (e) 'failed'
	match e 'kind'
		empty then print("no input\n")
		invalidSyntax then print("not a digit\n")
	end 'kind'
end 'failed'
```

- `if var value = try …` makes the binding reassignable inside the block.
- The `else` block is optional, and so is its `(e)` binding.
- `if let _ = try call() 'label'` (or `if var _`) runs the block when the call succeeds and binds nothing: the call's
  result is dropped where the block starts, as `_ = call()` drops it. A call that returns nothing has no result to take
  (**E3059**), and a call of a function with no effect is **E3064**, as under `_ =`.
- `if try call() 'label'`, with no binding, is only for a call that returns nothing; testing a call that
  returns a value that way discards the value and is **E3124**: bind it with `if let name = try …`, or discard it with
  `if let _ = try …`.

## Errors in Other Positions

- A match arm or match expression can throw with `throws ErrorType.case` or `default throws` (see
  [Default Throws and Default Panic](/docs/language/statements/#default-throws-and-default-panic)).
- A promise from a throwing `async` call is awaited with `try await` (see
  [Concurrency](/docs/language/async/#throwing-async-functions)).
- A division whose divisor might be zero throws `DivisionByZero` (see
  [Division by Zero](/docs/language/expressions/#division-by-zero)).
- A function type cannot declare `throws`, so a throwing function cannot be used as a function value
  (**E3101**).

## Standard Library Error Types

| Error | Cases | Thrown by |
|-------|-------|-----------|
| `ArrayError` | `indexOutOfBounds`, `emptySlot` | `Array` element access |
| `MapError` | `keyNotFound`, `keyAlreadyExists` | `Map.get`, `Map.insert` |
| `IterationError` | `exhausted`, `atStart` | iterators |
| `StringError` | `notFound`, `invalidIndex` | `String` search and indexing |
| `ParseError` | `invalidFormat` | `int.fromString`, `float.fromString`, `bool.fromString` |
| `DivisionByZero` | `divisionByZero` | `/` and `mod` with a divisor that may be zero |
| enum lookups | `noSuchCaseName`, `noSuchRawValue` | `fromName`, `fromRawValue` |

The [standard library reference](/docs/stdlib/) lists the error types of each module.
