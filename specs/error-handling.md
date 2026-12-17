---
feature: error-handling
status: experimental
keywords: [error, throw, try, otherwise, throws, Error]
category: error-handling
---

# Error Handling

## Documentation

### Defining Error Types

Error types must be enums that conform to the `Error` interface:

```maxon
// Simple enum error
enum FileError implements Error
	notFound
	permissionDenied
	alreadyExists
end 'FileError'

// Int-backed enum error (for error codes)
enum HttpError implements Error
	badRequest = 400
	notFound = 404
	serverError = 500
end 'HttpError'

// String-backed enum error (for messages)
enum ValidationError implements Error
	emptyField = "Field cannot be empty"
	invalidFormat = "Invalid format"
end 'ValidationError'
```

### Throwing Functions

Annotate functions that can throw with `throws ErrorType`:

```maxon
function readFile(path string) returns string throws FileError
	if not exists(path) 'check'
		throw FileError.notFound
	end 'check'
	return contents
end 'readFile'
```

### Error Handling with `otherwise`

The `otherwise` keyword provides unified error handling for throwing expressions. There are five forms:

#### Default Value Form

Provide a default value when an error occurs:

```maxon
let value = try mayFail() otherwise 42
```

If `mayFail()` throws, `value` is assigned `42`. The default expression must match the return type.

#### Ignore Form

Discard errors when you don't need the result:

```maxon
try mayFail() otherwise ignore
```

This silently ignores any thrown error. Use sparingly.

#### Single-Statement Form

Run a single `return`, `break`, `continue`, or `throw` statement on the error path:

```maxon
let value = try mayFail() otherwise return -1
```

Each of these statements terminates the error path, so the success value still flows out of the `try` expression normally. Use the block form instead when the error handler needs more than one statement.

#### Block Handler Form

Execute a block of code when an error occurs:

```maxon
try readFile("config.json") otherwise 'handler'
	print("File not found, using defaults")
	useDefaults()
end 'handler'
```

The block executes only if an error is thrown.

#### Block with Error Binding

Capture the error for inspection:

```maxon
try readFile("config.json") otherwise (e) 'handler'
	match e 'check'
		notFound then print("File not found")
		permissionDenied then print("Permission denied")
		alreadyExists then print("Already exists")
	end 'check'
end 'handler'
```

The error is bound to `e` as a typed enum value within the block. You can use `match` to dispatch on specific error cases. For error enums with associated values, you can extract the payload:

```maxon
typealias Score = int(i64.min to i64.max)

union MyError implements Error
	notFound(code Score)
	failed
end 'MyError'

try doWork() otherwise (e) 'handler'
	match e 'check'
		notFound(code) then print(code)
		failed then print("failed")
	end 'check'
end 'handler'
```

### Error Propagation

Use `try` without `otherwise` to propagate errors to the caller (only valid in functions with `throws`):

```maxon
function loadConfig() returns Config throws FileError
	let contents = try readFile("config.json")
	return parse(contents)
end 'loadConfig'
```

## Tests

<!-- test: error.enum-simple-error -->
```maxon
// Simple enum error type
public enum MyError implements Error
	invalidInput
	notFound
end 'MyError'

function main() returns ExitCode
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: error.enum-int-backed-error -->
```maxon
// Int-backed enum error type (type inferred from values)
public enum MyError implements Error
	invalidInput = 1
	notFound = 404
end 'MyError'

function main() returns ExitCode
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: error.parse-throws-function-signature -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Functions can declare they throw a specific error type
enum MyError implements Error
	failed
end 'MyError'

// This function signature declares it throws MyError
function mayFail(n Integer) returns Integer throws MyError
	if n > 1000 'big'
		throw MyError.failed
	end 'big'
	return n
end 'mayFail'

function main() returns ExitCode
	return try (try mayFail(42) otherwise 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.throw-and-return-success -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test that throwing function can return success value
enum MyError implements Error
	failed
end 'MyError'

function mayFail(shouldFail bool) returns Integer throws MyError
	if shouldFail 'check'
		throw MyError.failed
	end 'check'
	return 42
end 'mayFail'

function main() returns ExitCode
	return try (try mayFail(false) otherwise 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.propagate-error-to-caller -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test error propagation: inner function throws, middle propagates, outer handles with otherwise
enum MyError implements Error
	failed
end 'MyError'

function inner() returns Integer throws MyError
	throw MyError.failed
end 'inner'

function middle() returns Integer throws MyError
	let x = try inner()
	return x
end 'middle'

function main() returns ExitCode
	let x = try middle() otherwise 99
	return try x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: error.otherwise-default-value -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test try otherwise with default value
enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	let val = try mayFail() otherwise 42
	return try val as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.otherwise-default-success -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test try otherwise when no error occurs
enum MyError implements Error
	failed
end 'MyError'

function mayFail(shouldFail bool) returns Integer throws MyError
	if shouldFail 'check'
		throw MyError.failed
	end 'check'
	return 100
end 'mayFail'

function main() returns ExitCode
	let val = try mayFail(false) otherwise 42
	return try val as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
100
```

<!-- test: error.otherwise-ignore -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test try otherwise ignore
enum MyError implements Error
	failed
end 'MyError'

function mayFail(mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	try mayFail(counter) otherwise ignore
	return 42
end 'main'
```
```exitcode
42
```

<!-- test: error.otherwise-block -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test try otherwise block handler
enum MyError implements Error
	failed
end 'MyError'

function mayFail(mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var result = 0 as Integer
	try mayFail(counter) otherwise 'err'
		result = 42
	end 'err'
	return result
end 'main'
```
```exitcode
42
```

<!-- test: error.otherwise-block-success -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test try otherwise block when no error
enum MyError implements Error
	failed
end 'MyError'

function mayFail(shouldFail bool, mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	if shouldFail 'check'
		throw MyError.failed
	end 'check'
	return 100
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var result = 0 as Integer
	try mayFail(false, counter: counter) otherwise 'err'
		result = 42
	end 'err'
	return result
end 'main'
```
```exitcode
0
```

<!-- test: error.otherwise-block-with-binding -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test try otherwise block with error binding - block is entered on error
enum MyError implements Error
	failed
end 'MyError'

function mayFail(mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var caught = 0 as Integer
	try mayFail(counter) otherwise (e) 'handler'
		match e 'kind'
			failed then caught = 42
		end 'kind'
	end 'handler'
	return caught
end 'main'
```
```exitcode
42
```

<!-- test: error.propagate-from-non-throwing-function -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, which minimaxon asks for before what maxon reports (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
```maxon
// A bare `try` (the PROPAGATE form) needs somewhere to re-publish the caught flag, and a function
// declaring no `throws` has nowhere: `propagateError` writes an error register the caller never reads,
// so the error is silently discarded and the callee's throw-path primary (0) comes back as a real
// answer. Accepted, this program exited 0. The runnable oracle refuses it too.
typealias Integer = int(i64.min to i64.max)

enum MyError implements Error
	failed
end 'MyError'

function inner() returns Integer throws MyError
	throw MyError.failed
end 'inner'

function outer() returns Integer
	return try inner()
end 'outer'

function main() returns ExitCode
	return outer() as ExitCode
end 'main'
```
```maxoncstderr
error E3059: specs/error-handling/error.propagate-from-non-throwing-function.maxon:17:9: type mismatch: 'try propagates 'MyError' but the enclosing function declares no 'throws' — the error has nowhere to go and would be dropped; add 'otherwise' to handle it, or declare 'throws MyError''
```

<!-- test: error.main-cannot-throw -->
```maxon
// main cannot be declared with throws
enum MyError implements Error
	failed
end 'MyError'

function main() returns ExitCode throws MyError
	return 42
end 'main'
```
```maxoncstderr
error E3054: specs/error-handling/error.main-cannot-throw.maxon:7:10: main cannot throw: 'main'
```

<!-- test: error.throws-but-can-never-throw -->
<!-- skip: language difference: a throws that nothing can make fail is allowed, so a sharper analysis never breaks a program (docs/DIFFERENCES.md: Errors) -->
A function that declares `throws` must be able to throw. This one only returns, so every caller is made to
handle an error that can never arrive.
```maxon
enum Failure implements Error
	broken
end 'Failure'

typealias Code = int(0 to 255)

function answer() returns Code throws Failure
	return 42
end 'answer'

function main() returns ExitCode
	return try answer() otherwise 1
end 'main'
```
```maxoncstderr
error E3168: <fragment>:8:10: 'throws Failure' is declared but nothing in the body throws — no 'throw', no bare 'try' and no 'otherwise throw' reaches a caller. Remove the clause
```

<!-- test: error.throws-but-every-call-it-makes-is-handled -->
<!-- skip: language difference: a throws that nothing can make fail is allowed, so a sharper analysis never breaks a program (docs/DIFFERENCES.md: Errors) -->
Calling a throwing function is not throwing. `careful`'s one throwing call handles its error with
`otherwise`, so nothing leaves the body.
```maxon
enum Failure implements Error
	broken
end 'Failure'

typealias Code = int(0 to 255)

function risky(n Code) returns Code throws Failure
	if n > 10 'big'
		throw Failure.broken
	end 'big'
	return n
end 'risky'

function careful(n Code) returns Code throws Failure
	return try risky(n) otherwise 0
end 'careful'

function main() returns ExitCode
	return try careful(3) otherwise 1
end 'main'
```
```maxoncstderr
error E3168: <fragment>:15:10: 'throws Failure' is declared but nothing in the body throws — no 'throw', no bare 'try' and no 'otherwise throw' reaches a caller. Remove the clause
```

<!-- test: error.throws-but-its-only-throw-is-caught-by-a-try-block -->
<!-- skip: language difference: a throws that nothing can make fail is allowed, so a sharper analysis never breaks a program (docs/DIFFERENCES.md: Errors) -->
A `throw` inside a block-form `try` goes to that block's handler, not to the caller. The handler here
returns, so the function's error can never reach a caller.
```maxon
enum Failure implements Error
	broken
end 'Failure'

typealias Code = int(0 to 255)

function guarded(n Code) returns Code throws Failure
	try 'work'
		if n > 10 'big'
			throw Failure.broken
		end 'big'
	end 'work' otherwise (e) 'handled'
		match e 'kind'
			broken then return 0
		end 'kind'
	end 'handled'
	return n
end 'guarded'

function main() returns ExitCode
	return try guarded(3) otherwise 1
end 'main'
```
```maxoncstderr
error E3168: <fragment>:8:10: 'throws Failure' is declared but nothing in the body throws — no 'throw', no bare 'try' and no 'otherwise throw' reaches a caller. Remove the clause
```

<!-- test: error.throws-method-can-never-throw -->
<!-- skip: language difference: a throws that nothing can make fail is allowed, so a sharper analysis never breaks a program (docs/DIFFERENCES.md: Errors) -->
The rule covers methods as well as top-level functions.
```maxon
enum Failure implements Error
	broken
end 'Failure'

typealias Code = int(0 to 255)

type Gauge
	var level as Code

	static function create() returns Self
		return Self{level: 7}
	end 'create'

	function read() returns Code throws Failure
		return self.level
	end 'read'
end 'Gauge'

function main() returns ExitCode
	let g = Gauge.create()
	return try g.read() otherwise 1
end 'main'
```
```maxoncstderr
error E3168: <fragment>:15:11: 'throws Failure' is declared but nothing in the body throws — no 'throw', no bare 'try' and no 'otherwise throw' reaches a caller. Remove the clause
```

<!-- test: error.throws-service-message-can-never-throw -->
<!-- skip: language difference: a throws that nothing can make fail is allowed, so a sharper analysis never breaks a program (docs/DIFFERENCES.md: Errors) -->
A service message is checked like any other function. A `throws` clause gives the message a reply slot, but a
body that cannot throw still makes the clause false.
```maxon
enum Failure implements Error
	broken
end 'Failure'

typealias Integer = int(i64.min to i64.max)

service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function wipe() throws Failure
		self.n = 0
	end 'wipe'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	_ = try h.wipe() otherwise panic("send wipe")
	return 0
end 'main'
```
```maxoncstderr
error E3168: <fragment>:15:18: 'throws Failure' is declared but nothing in the body throws — no 'throw', no bare 'try' and no 'otherwise throw' reaches a caller. Remove the clause
```

<!-- test: error.otherwise-type-mismatch -->
```maxon

typealias Integer = int(i64.min to i64.max)

// otherwise expression type must match the success type
enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	let val = try mayFail() otherwise 5.0
	return val
end 'main'
```
```maxoncstderr
error E3059: specs/error-handling/error.otherwise-type-mismatch.maxon:15:12: type mismatch: 'otherwise type 'float' does not match expected type 'Integer''
```

<!-- test: error.void-try-otherwise-value -->
A void-returning throwing call has no success value, so an `otherwise <value>`
fallback is ill-formed — there is nothing for the fallback to stand in for. This is
the statement-position twin of the value-position void-`try` reject (`parseTry`);
both are E3059. (The valueless forms a void `try` DOES take — `otherwise ignore`, an
`otherwise 'block' … end`, a single-statement `otherwise return`/`throw` — compile.)
```maxon
enum Fault implements Error
	broken
end 'Fault'

function doIt(n Integer) throws Fault
	if n > 5 'big'
		throw Fault.broken
	end 'big'
end 'doIt'

function main() returns ExitCode
	try doIt(9) otherwise 0
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3059: <fragment>:13:2: type mismatch: 'a void `try` (its call returns nothing) cannot take an `otherwise <value>` fallback — the success path yields no value for the fallback to stand in for; use `otherwise ignore`, an `otherwise 'block' … end`, or a single-statement `otherwise return`/`throw`'
```

<!-- test: error.throwing-function-requires-try -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Calling a throwing function without try is an error
enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	return try int.fromString("42") otherwise throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	let val = mayFail()
	return try val as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3057: specs/error-handling/error.throwing-function-requires-try.maxon:15:12: throwing function requires try: 'mayFail'
```

<!-- test: error.throwing-method-requires-try -->
```maxon
typealias Integer = int(i64.min to i64.max)

enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	return try int.fromString("42") otherwise throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	let val = mayFail()
	return try val as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3057: specs/error-handling/error.throwing-method-requires-try.maxon:13:12: throwing function requires try: 'mayFail'
```

<!-- test: error.try-on-non-throwing-function -->
<!-- skip: language difference: a try that covers nothing that can fail is E3944 whatever it covers (a call that does not throw, a try block, an operation or an access the range analysis proves), where maxon names two of those with E3055 and E3083 (docs/DIFFERENCES.md: A `get`, a `set` or a `remove` of an array at an index that the range analysis proves inside the count) -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Using try on a non-throwing function is an error
function noFail() returns Integer
	return 42
end 'noFail'

function main() returns ExitCode
	let val = try noFail() otherwise 0
	return val
end 'main'
```
```maxoncstderr
error E3055: specs/error-handling/error.try-on-non-throwing-function.maxon:11:12: try requires a throwing function: 'noFail' does not throw'
```

<!-- test: error.try-on-non-throwing-method -->
<!-- skip: language difference: a try that covers nothing that can fail is E3944 whatever it covers (a call that does not throw, a try block, an operation or an access the range analysis proves), where maxon names two of those with E3055 and E3083 (docs/DIFFERENCES.md: A `get`, a `set` or a `remove` of an array at an index that the range analysis proves inside the count) -->
```maxon
typealias Int = int(i64.min to i64.max)

function foo() returns Int
	return 42
end 'foo'

// Using try on a non-throwing method is an error
function main() returns ExitCode
	let val = try foo() otherwise 0
	return val
end 'main'
```
```maxoncstderr
error E3055: specs/error-handling/error.try-on-non-throwing-method.maxon:10:12: try requires a throwing function: 'foo' does not throw'
```

<!-- test: error.try-on-non-throwing-instance-method -->
<!-- skip: language difference: a try that covers nothing that can fail is E3944 whatever it covers (a call that does not throw, a try block, an operation or an access the range analysis proves), where maxon names two of those with E3055 and E3083 (docs/DIFFERENCES.md: A `get`, a `set` or a `remove` of an array at an index that the range analysis proves inside the count) -->

Regression: `try recv.method()` on a non-throwing **instance method** must also
report E3055. The error-handling check inspects `tryMethodCall` (the op a method
receiver produces) as well as `call` / `tryCall`: it resolves the method's qualified
callee via `resolvedCallees` and reports E3055 when it is registered non-throwing.

```maxon
typealias Int = int(i64.min to i64.max)

type Counter
	export var value = 0 as Int

	static function create() returns Self
		return Self{}
	end 'create'

	function bump() returns Int
		return self.value + 1
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create()
	let v = try c.bump() otherwise 0
	return v
end 'main'
```
```maxoncstderr
error E3055: specs/error-handling/error.try-on-non-throwing-instance-method.maxon:18:10: try requires a throwing function: 'Counter.bump' does not throw'
```

<!-- test: error.otherwise-without-try -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
typealias Integer = int(i64.min to i64.max)

enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	let val = mayFail() otherwise 0
	return val
end 'main'
```
```maxoncstderr
error E3058: specs/error-handling/error.otherwise-without-try.maxon:13:22: otherwise requires try expression
```

<!-- test: error.otherwise-without-try-after-a-return -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
A stray `otherwise` after a `return`'s value is still E3058: it ends the `return`, it is not a statement after one.
```maxon
typealias Integer = int(i64.min to i64.max)

enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function pick() returns Integer
	return mayFail() otherwise 0
end 'pick'

function main() returns ExitCode
	return pick()
end 'main'
```
```maxoncstderr
error E3058: specs/error-handling/error.otherwise-without-try-after-a-return.maxon:13:19: otherwise requires try expression
```

<!-- test: error.otherwise-without-try-after-an-assignment -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
The same stray `otherwise` after a reassignment is still E3058, not a complaint about the line.
```maxon
typealias Integer = int(i64.min to i64.max)

enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	var val = 0 as Integer
	val = mayFail() otherwise 0
	return val
end 'main'
```
```maxoncstderr
error E3058: specs/error-handling/error.otherwise-without-try-after-an-assignment.maxon:14:18: otherwise requires try expression
```

<!-- test: error.otherwise-ignore-in-assignment -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Using 'otherwise ignore' in an assignment is an error
enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	let val = try mayFail() otherwise ignore
	return val
end 'main'
```
```maxoncstderr
error E3059: specs/error-handling/error.otherwise-ignore-in-assignment.maxon:15:12: type mismatch: 'a `try` used for its value needs a value on the error path too, but this `otherwise` handler catches the error without producing one (`otherwise ignore`, or a handler block that runs off its end) — give it a fallback value with `otherwise <expr>`, or make every path of the handler terminate (`return`/`throw`/`break`/`continue`)'
```

<!-- test: error.otherwise-block-fallthrough-in-assignment -->
```maxon

typealias Integer = int(i64.min to i64.max)

// A block-form `otherwise` that runs off its end catches the error but yields NO value, so it cannot
// stand in a value position — the same rule `otherwise ignore` obeys, enforced at the one `fellThrough`
// gate. Before the fix a managed result here LEAKED (the ok edge dropped the result, then the binding
// read the freed box); a scalar silently bound an undefined value.
enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	let val = try mayFail() otherwise (e) 'handler'
		let note = 1
	end 'handler'
	return val
end 'main'
```
```maxoncstderr
error E3059: specs/error-handling/error.otherwise-block-fallthrough-in-assignment.maxon:18:12: type mismatch: 'a `try` used for its value needs a value on the error path too, but this `otherwise` handler catches the error without producing one (`otherwise ignore`, or a handler block that runs off its end) — give it a fallback value with `otherwise <expr>`, or make every path of the handler terminate (`return`/`throw`/`break`/`continue`)'
```

<!-- test: error.void-try-in-assignment -->
```maxon
// Assigning from a void-returning try call is an error
enum MyError implements Error
	failed
end 'MyError'

function mayFail() throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	let val = try mayFail() otherwise 'handler'
		return 1
	end 'handler'
	return 0
end 'main'
```
```maxoncstderr
error E3059: specs/error-handling/error.void-try-in-assignment.maxon:12:12: type mismatch: ''mayFail' does not return a value'
```

<!-- test: error.binding-match-single-case -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test matching on typed error binding
enum MyError implements Error
	failed
end 'MyError'

function mayFail(mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var result = 0 as Integer
	try mayFail(counter) otherwise (e) 'handler'
		match e 'check'
			failed then result = 42
		end 'check'
	end 'handler'
	return result
end 'main'
```
```exitcode
42
```

<!-- test: error.binding-match-multi-case -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test matching on error binding with multiple cases
enum MyError implements Error
	failed
	timeout
	notFound
end 'MyError'

function mayFail(code Integer, mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	if code == 1 'c1'
		throw MyError.failed
	end 'c1'
	if code == 2 'c2'
		throw MyError.timeout
	end 'c2'
	throw MyError.notFound
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var result = 0 as Integer
	try mayFail(2, counter: counter) otherwise (e) 'handler'
		match e 'check'
			failed then result = 10
			timeout then result = 20
			notFound then result = 30
		end 'check'
	end 'handler'
	return result
end 'main'
```
```exitcode
20
```

<!-- test: error.binding-success-no-block -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test that error binding block is skipped on success
enum MyError implements Error
	failed
end 'MyError'

function mayFail(shouldFail bool, mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	if shouldFail 'check'
		throw MyError.failed
	end 'check'
	return 100
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var result = 0 as Integer
	try mayFail(false, counter: counter) otherwise (e) 'handler'
		match e 'kind'
			failed then result = 99
		end 'kind'
	end 'handler'
	return result
end 'main'
```
```exitcode
0
```

<!-- test: error.assoc-value-throw-catch -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test error enum with associated value - throw and catch
union MyError implements Error
	notFound(code Integer)
	failed
end 'MyError'

function mayFail(mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	throw MyError.notFound(42)
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var result = 0 as Integer
	try mayFail(counter) otherwise (e) 'handler'
		match e 'check'
			notFound(code) then result = code
			failed then result = 1
		end 'check'
	end 'handler'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.assoc-value-throw-catch-2 -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Test error enum with associated value - second case
union MyError implements Error
	notFound(code Integer)
	failed
end 'MyError'

function mayFail(mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	throw MyError.notFound(42)
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var result = 0 as Integer
	try mayFail(counter) otherwise (e) 'handler'
		match e 'check'
			notFound(code) then result = code
			failed then result = 0
		end 'check'
	end 'handler'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.union-caught-cross-file-declared-in-the-forward-file -->
An error union declared in the FORWARD file (`liberr.maxon` sorts before
`main.maxon`, so it is folded into the signatures index before the catch site is
parsed) is caught across files. Its `bad(code Code)` payload type crosses by NAME
through the union-payload adopt door, so `(e)` recovers `LibErr` and
`match e` dispatches. The backward ordering is
`error.cross-file-throws-caught-later-file`; this is the one that reaches the door
with the declaration already in the index.
```maxon
// --- file: liberr.maxon
typealias Code = int(i64.min to i64.max)

// The catch site in another file learns this type through `risky`'s `throws`
// clause, which is what the union-payload adopt door re-interns by name.
union LibErr implements Error
	bad(code Code)
end 'LibErr'

function risky(n Code) returns Code throws LibErr
	if n > 5 'big'
		throw LibErr.bad(42)
	end 'big'
	return n
end 'risky'

// --- file: main.maxon
function main() returns ExitCode
	var result = 0 as Code
	try risky(9) otherwise (e) 'handler'
		match e 'check'
			bad(code) then result = code
		end 'check'
	end 'handler'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.cross-file-throws-caught-later-file -->
BACKWARD ordering: `risky`/`Woe` are declared in `zzz.maxon`, which sorts AFTER
the catch site in `app.maxon`. The whole-program signature sweep
(`queryProgramSignatures` → `foldDeclaredSignaturesInto` → `foldFile`) folds every
file's union LAYOUTS and `throws` clauses into the shared index BEFORE any body is
parsed, so `Woe`'s layout is already seeded when `app.maxon`'s body is parsed; the
union-payload adopt doors then re-intern the payload type by name into the reader
file's interner: a declaration-order union-layout prescan.
```maxon
// --- file: app.maxon
// The throwing callee `risky` is declared in `zzz.maxon`, which sorts AFTER
// this file. The single-pass parser parses `app.maxon` first, so a project-wide
// throws-clause prescan is what lets the `(e)` binding here recover `risky`'s
// error union `Woe` (rather than falling back to `integer`, which would make the
// `match e` below report E3005 "match scrutinee must be an enum-typed value").
// Seeding every file's `throws` clause before any body is parsed keeps `e` typed
// as `Woe`.
function main() returns ExitCode
	var result = 0 as Code
	try risky(9) otherwise (e) 'handler'
		match e 'check'
			tooBig(by) then result = by
			negative then result = 1
		end 'check'
	end 'handler'
	return try result as ExitCode otherwise panic("out of range")
end 'main'

// --- file: zzz.maxon
typealias Code = int(i64.min to i64.max)

union Woe implements Error
	tooBig(by Code)
	negative
end 'Woe'

function risky(n Code) returns Code throws Woe
	if n > 5 'big'
		throw Woe.tooBig(7)
	end 'big'
	return n
end 'risky'
```
```exitcode
7
```

<!-- test: error.cross-file-throws-string-payload-later-file -->
BACKWARD ordering with a MANAGED (String) payload: `Woe.bad(msg String)` is
declared in `zzz.maxon` (sorts after `app.maxon`), thrown by `risky`, and caught
in `app.maxon` where `match e` binds and reads the String payload. The payload's
own drop (`__str_decref` at the handler `end`) must route through the union's
destructor cascade — resolved against the reader file's interner via the adopt
door — so a wrong-interner misread here would be a leak or a wild-free, not just a
wrong number. This pins the managed backward path the scalar case above cannot.
```maxon
// --- file: app.maxon
function main() returns ExitCode
	var result = 0 as BytePos
	try risky(9) otherwise (e) 'handler'
		match e 'check'
			bad(msg) then result = msg.byteLength() as BytePos
			ok then result = 1
		end 'check'
	end 'handler'
	return try result as ExitCode otherwise panic("out of range")
end 'main'

// --- file: zzz.maxon
typealias Code = int(i64.min to i64.max)

union Woe implements Error
	bad(msg String)
	ok
end 'Woe'

function risky(n Code) returns Code throws Woe
	if n > 5 'big'
		throw Woe.bad("hello")
	end 'big'
	return n
end 'risky'
```
```exitcode
5
```

<!-- test: error.cross-file-throws-struct-payload-later-file -->
BACKWARD ordering with a MANAGED (struct) payload: `Woe.bad(p Payload)` and the
struct `Payload` are declared in `zzz.maxon` (sorts after `app.maxon`). The catch
site in `app.maxon` binds the struct payload and reads `p.mass`. Classifying the
`named` payload `Payload` at the reader's match-bind site resolves its type id
against `app.maxon`'s interner (via the adopt door) — the exact interner-mismatch
family that `classifyUnionPayload` panics on without the doors.
```maxon
// --- file: app.maxon
function main() returns ExitCode
	var result = 0 as Code
	try risky(9) otherwise (e) 'handler'
		match e 'check'
			bad(p) then result = p.mass
			ok then result = 1
		end 'check'
	end 'handler'
	return try result as ExitCode otherwise panic("out of range")
end 'main'

// --- file: zzz.maxon
typealias Code = int(i64.min to i64.max)

type Payload
	var mass as Code

	static function create(m Code) returns Self
		return Self{mass: m}
	end 'create'
end 'Payload'

union Woe implements Error
	bad(p Payload)
	ok
end 'Woe'

function risky(n Code) returns Code throws Woe
	if n > 5 'big'
		throw Woe.bad(Payload.create(7))
	end 'big'
	return n
end 'risky'
```
```exitcode
7
```

<!-- test: error.cross-file-union-constructed-later-file -->
BACKWARD ordering with the earlier file DECLARING DECOY types that SHIFT its
interner: `app.maxon` constructs and matches `Woe.bad(Payload.create(7))` whose
`Woe`/`Payload` live in `zzz.maxon` (sorts later), but first declares `Decoy1`
(three fields) and `Decoy2` (one field) so `app.maxon`'s type interner is offset
from `zzz.maxon`'s. If the payload type id were resolved against the wrong
interner it would name a decoy (a wrong layout / wrong field offset → a wrong
answer or crash), not `Payload`. This is the adversarial interner-robustness pin.
```maxon
// --- file: app.maxon
public typealias Tiny = int(0 to 7)

public type Decoy1
	export var alpha as Tiny
	export var beta as Tiny
	export var gamma as Tiny
end 'Decoy1'

public type Decoy2
	export var only as Tiny
end 'Decoy2'

function main() returns ExitCode
	let w = Woe.bad(Payload.create(7))
	var result = 0 as Code
	match w 'check'
		bad(p) then result = p.mass
		ok then result = 1
	end 'check'
	return try result as ExitCode otherwise panic("out of range")
end 'main'

// --- file: zzz.maxon
typealias Code = int(i64.min to i64.max)

type Payload
	var mass as Code

	static function create(m Code) returns Self
		return Self{mass: m}
	end 'create'
end 'Payload'

union Woe implements Error
	bad(p Payload)
	ok
end 'Woe'
```
```exitcode
7
```

<!-- test: error.otherwise-block-reused-binding -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Regression: two sibling `try ... otherwise (e) 'label' ... end 'label'`
// blocks reusing the same binding name `e` but with different error types
// (one associated-value enum, one simple enum). Without per-block scoping,
// the first block's managed-type registration of `e` persists and the
// function epilogue incorrectly decrefs the second block's integer `e`.
union AssocError implements Error
	withCode(code Integer)
	plain
end 'AssocError'

enum SimpleError implements Error
	broken
end 'SimpleError'

function mayFailAssoc() returns Integer throws AssocError
	throw AssocError.withCode(7)
end 'mayFailAssoc'

function mayFailSimple() returns Integer throws SimpleError
	throw SimpleError.broken
end 'mayFailSimple'

function main() returns ExitCode
	var result = 0 as Integer
	try mayFailAssoc() otherwise (e) 'handler1'
		match e 'check1'
			withCode(code) then result = result + code
			plain then result = result + 1
		end 'check1'
	end 'handler1'
	try mayFailSimple() otherwise (e) 'handler2'
		match e 'check2'
			broken then result = try result + 35 otherwise panic("out of range")
		end 'check2'
	end 'handler2'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.otherwise-return -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Single-statement otherwise: return on error
enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function runIt() returns Integer
	let value = try mayFail() otherwise return -1
	return value
end 'runIt'

function main() returns ExitCode
	let v = runIt()
	if v == -1 'check'
		return 99
	end 'check'
	return 0
end 'main'
```
```exitcode
99
```

<!-- test: error.otherwise-return-in-assignment -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Single-statement otherwise: success path still yields a value
enum MyError implements Error
	failed
end 'MyError'

function maybeFail(flag bool) returns Integer throws MyError
	if flag 'check'
		throw MyError.failed
	end 'check'
	return 42
end 'maybeFail'

function runIt(flag bool) returns Integer
	let value = try maybeFail(flag) otherwise return -1
	return value
end 'runIt'

function main() returns ExitCode
	let good = runIt(false)
	if good == 42 'checkGood'
		let bad = runIt(true)
		if bad == -1 'checkBad'
			return 7
		end 'checkBad'
	end 'checkGood'
	return 0
end 'main'
```
```exitcode
7
```

<!-- test: error.otherwise-return-managed-struct -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Regression: when a try call returns a heap-managed struct and the otherwise
// branch returns early, the uninitialized __try_result_ slot must not be
// decref'd on the error path (would crash mm_decref with garbage pointer).
enum MyError implements Error
	failed
end 'MyError'

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function makeBox(flag bool) returns Box throws MyError
	if flag 'check'
		throw MyError.failed
	end 'check'
	return Box.create(7)
end 'makeBox'

function getBoxValue(flag bool) returns Integer
	let box = try makeBox(flag) otherwise return -1
	return box.value
end 'getBoxValue'

function main() returns ExitCode
	let good = getBoxValue(false)
	if good == 7 'g'
		let bad = getBoxValue(true)
		if bad == -1 'b'
			return 0
		end 'b'
	end 'g'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: error.otherwise-return-string -->
```maxon

// Regression: try returning String + otherwise return <string literal>.
// Mirrors the shape of the original maxonOpIdxToString segfault in the
// self-hosted compiler.
enum MyError implements Error
	failed
end 'MyError'

function tryIt(flag bool) returns String throws MyError
	if flag 'c'
		throw MyError.failed
	end 'c'
	return "ok"
end 'tryIt'

function wrap(flag bool) returns String
	let s = try tryIt(flag) otherwise return "??"
	return s
end 'wrap'

function main() returns ExitCode
	let a = wrap(false)
	let b = wrap(true)
	if a == "ok" 'x'
		if b == "??" 'y'
			return 0
		end 'y'
	end 'x'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: error.otherwise-value-managed-string -->
```maxon

// A managed String try-result with a fallback STRING LITERAL. The result phi merges the owned ok
// result with the immortal `otherwise` literal, which must be PROMOTED to an owned copy so the phi
// drops exactly once on every edge (no decref of read-only rdata, no leak, no NULL decref on the throw).
enum MyError implements Error
	failed
end 'MyError'

function tryIt(flag bool) returns String throws MyError
	if flag 'c'
		throw MyError.failed
	end 'c'
	return "ok"
end 'tryIt'

function pick(flag bool) returns String
	let s = try tryIt(flag) otherwise "fallback"
	return s
end 'pick'

function main() returns ExitCode
	let a = pick(false)
	let b = pick(true)
	if a == "ok" 'x'
		if b == "fallback" 'y'
			return 0
		end 'y'
	end 'x'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: error.otherwise-value-managed-string-call -->
```maxon

// A managed String try-result whose `otherwise` fallback is itself an OWNED String from a call — both
// phi edges are owned, so the phi drops once with no promotion, on the ok AND the error edge alike.
enum MyError implements Error
	failed
end 'MyError'

function tryIt(flag bool) returns String throws MyError
	if flag 'c'
		throw MyError.failed
	end 'c'
	return "ok"
end 'tryIt'

function fallback() returns String
	return "fb"
end 'fallback'

function pick(flag bool) returns String
	let s = try tryIt(flag) otherwise fallback()
	return s
end 'pick'

function main() returns ExitCode
	let a = pick(false)
	let b = pick(true)
	if a == "ok" 'x'
		if b == "fb" 'y'
			return 0
		end 'y'
	end 'x'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: error.discard-managed-result -->
```maxon

typealias Integer = int(i64.min to i64.max)

// A managed String try-result whose value is DISCARDED (`_ = try` propagate). On the ok edge the box
// must drop on the ok path (statement drain); on the error edge the result register is NULL and the
// propagate must not touch it. makeStr writes through `made`, an effect, so its result may be discarded (E3064).
enum MyError implements Error
	failed
end 'MyError'

function makeStr(flag bool, mutates made bool) returns String throws MyError
	if flag 'c'
		throw MyError.failed
	end 'c'
	made = true
	return "hi"
end 'makeStr'

function runIt(flag bool) returns Integer throws MyError
	var made = false
	_ = try makeStr(flag, made: made)
	return 5
end 'runIt'

function main() returns ExitCode
	let good = try runIt(false) otherwise return 1
	let bad = try runIt(true) otherwise return try good as ExitCode otherwise panic("out of range")
	return try bad as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.propagate-managed-return -->
```maxon

// A throwing function that RETURNS a managed String, binding a propagated try-result and handing it
// back. The ok path moves the box out to the caller; the error path propagates (result NULL, untouched),
// and the caller's own live owned binding still drops on its `otherwise return`.
enum MyError implements Error
	failed
end 'MyError'

function inner(flag bool) returns String throws MyError
	if flag 'c'
		throw MyError.failed
	end 'c'
	return "value"
end 'inner'

function outer(flag bool) returns String throws MyError
	let s = try inner(flag)
	return s
end 'outer'

function main() returns ExitCode
	let a = try outer(false) otherwise return 1
	if a == "value" 'x'
		let b = try outer(true) otherwise return 0
		print("{b}")
		return 2
	end 'x'
	return 3
end 'main'
```
```exitcode
0
```

<!-- test: error.otherwise-ignore-managed -->
```maxon

typealias Integer = int(i64.min to i64.max)

// A managed String try-result discarded via `otherwise ignore` (the fell-through path). On the ok edge
// the box drops in the ok block before the merge; on the error edge nothing is owned. No leak, no NULL
// decref in the shared continuation.
enum MyError implements Error
	failed
end 'MyError'

function makeStr(flag bool) returns String throws MyError
	if flag 'c'
		throw MyError.failed
	end 'c'
	return "hi"
end 'makeStr'

function run(flag bool) returns Integer
	try makeStr(flag) otherwise ignore
	return 9
end 'run'

function main() returns ExitCode
	let a = run(false)
	let b = run(true)
	if a == 9 'x'
		if b == 9 'y'
			return 0
		end 'y'
	end 'x'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: error.otherwise-break -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Single-statement otherwise: break out of enclosing loop on error
enum MyError implements Error
	failed
end 'MyError'

function mayFail(mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	if counter == 3 'check'
		throw MyError.failed
	end 'check'
	return counter
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var total = 0 as Integer
	while true 'loop'
		let v = try mayFail(counter) otherwise break
		total = try total + v otherwise panic("out of range")
	end 'loop'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: error.otherwise-continue -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Single-statement otherwise: continue to next iteration on error
enum MyError implements Error
	failed
end 'MyError'

function mayFail(mutates counter Integer) returns Integer throws MyError
	counter = try counter + 1 otherwise panic("out of range")
	if counter == 2 'check'
		throw MyError.failed
	end 'check'
	return counter
end 'mayFail'

function main() returns ExitCode
	var counter = 0 as Integer
	var total = 0 as Integer
	var iter = 0 as Integer
	while iter < 4 'loop'
		iter = iter + 1
		let v = try mayFail(counter) otherwise continue
		total = try total + v otherwise panic("out of range")
	end 'loop'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: error.otherwise-throw -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Single-statement otherwise: rethrow a different error type
enum InnerError implements Error
	low
end 'InnerError'

enum OuterError implements Error
	high
end 'OuterError'

function inner() returns Integer throws InnerError
	throw InnerError.low
end 'inner'

function outer() returns Integer throws OuterError
	let v = try inner() otherwise throw OuterError.high
	return v
end 'outer'

function main() returns ExitCode
	let v = try outer() otherwise 77
	return try v as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
77
```

<!-- test: error.rethrow-caught-binding -->
```maxon

typealias Integer = int(i64.min to i64.max)

// Re-throw a caught `(e)` binding from an expression-form `try ... otherwise (e)`
// handler. `outer` catches `inner`'s error into `e`, then `throw e` re-publishes
// the SAME error to `outer`'s caller. The propagated variant must survive the
// hop: `main` distinguishes `low` (1) from `high` (7) by re-throwing it again
// and matching at the top, proving the ordinal carries through every re-throw.
enum Fault implements Error
	low
	high
end 'Fault'

function inner() returns Integer throws Fault
	throw Fault.high
end 'inner'

function outer() returns Integer throws Fault
	return try inner() otherwise (e) 'h'
		throw e
	end 'h'
end 'outer'

function main() returns ExitCode
	var code = 0 as ExitCode
	try outer() otherwise (e) 'top'
		match e 'm'
			low then code = 1
			high then code = 7
		end 'm'
	end 'top'
	return code
end 'main'
```
```exitcode
7
```


<!-- test: error.string-payload-throw-catch -->
```maxon

// A MANAGED (String) payload NESTED in an error union — the only shape that proves the
// caught box's cascade drops the payload before freeing the box. `throw E.failed("boom")`
// hands the box to the caller; `otherwise (e)` adopts it; `match e { failed(m) ... }` binds
// the String by RETAIN — a caught box is a CO-OWNER, because the thrower may have retained
// it out of a container it still holds (`retainBorrowedAggregate`) and the flag register carries
// no note of which transfer ran — so the binding drops its own reference at the arm's end
// and `__destruct_E` drops the slot's. A leak or double-free of either the String or the box
// is exit 101; a clean `"boom".byteLength()` is 4.
union E implements Error
	failed(msg String)
end 'E'

function mk() returns ExitCode throws E
	throw E.failed("boom")
end 'mk'

function main() returns ExitCode
	var n = 0 as ExitCode
	try mk() otherwise (e) 'h'
		match e 'm'
			failed(msg) then n = try msg.byteLength() as ExitCode otherwise panic("out of range")
		end 'm'
	end 'h'
	return n
end 'main'
```
```exitcode
4
```

<!-- test: error.otherwise-no-binding-boxed-decref -->
```maxon

typealias Integer = int(i64.min to i64.max)

// A binding-less `otherwise` block catching a BOXED (associated-value) error must decref the
// transferred box exactly once — the handler names no `e`, so the release is implicit. (Positional
// twin of throw-transfers-ownership.md's `propagate-throw-otherwise-no-binding-decrefs`, which the
// corpus writes with a labeled union-case argument the compiler does not yet parse.) A leak or double-free
// of the box is exit 101; a clean fall-through returns 5.
union LexErr implements Error
	problem(code Integer)
end 'LexErr'

function tokenize() returns Integer throws LexErr
	throw LexErr.problem(13)
end 'tokenize'

function main() returns ExitCode
	var ran = 0 as ExitCode
	try tokenize() otherwise 'noBinding'
		ran = 5
	end 'noBinding'
	return ran
end 'main'
```
```exitcode
5
```

<!-- test: throw-borrowed-union-co-owns -->
### Throwing a BORROWED union CO-OWNS its box — it does not move it
⛔⛔ **A BORROWED AGGREGATE CROSSES A CALL BOUNDARY WITHOUT A CROSS-CALL CONSUME, AND A `throw` IS NO
EXCEPTION.** `Parser.valueIsNonTextAggregate`'s header states it for the RETURN door: the callee increfs before
the `ret`, the caller adopts and decrefs once, and the borrow's own owner never notices. **What genuinely needs
the cross-call consume is a MOVE**, where the source must be poisoned so exactly one owner remains.

⭐ **A `throw` IS A HAND-OFF, NOT A MOVE.** Nothing is poisoned, so nothing needs the consume — the thrown
reference is a SECOND owner, the catch consumes it, and the borrow's own owner drops its own. The mechanism is the
one a borrowed union FIELD takes one bullet up: `retainBorrowedAggregate` is an incref and a co-own mark, and
**neither is about a field**. The only throw that MOVES is `moveOutThrownField`'s — a field read by the throw
itself, out of a container this frame solely owns, on a throw that leaves the function — and a borrowed binding
is none of those.

⚠ **THE ASSERTION IS THE SURVIVAL OF THE ORIGINAL, NOT MERELY THAT IT COMPILES.** The caught throw is followed by
a READ of the very binding that was thrown, and `useAfterRethrow` is called TWICE on ONE box: a move would leave
the second call reading a freed box, and a missing incref would free it twice. A leak is exit 101. Only a balanced
refcount prints `a=7 b=7` and exits 0.
```maxon
typealias Integer = int(i64.min to i64.max)

union Fault implements Error
	bad(code Integer)
end 'Fault'

function rethrow(e Fault) returns Integer throws Fault
	throw e.clone()
end 'rethrow'

function useAfterRethrow(e Fault) returns Integer
	let got = try rethrow(e) otherwise 'caught'
		return match e 'stillLive'
			bad(code) gives code
		end 'stillLive'
	end 'caught'
	return got
end 'useAfterRethrow'

function main() returns ExitCode
	let f = Fault.bad(7)
	let a = useAfterRethrow(f)
	let b = useAfterRethrow(f)
	print("a={a} b={b}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=7 b=7
```

<!-- test: throw-borrowed-union-leaves-a-sibling-path-borrowing -->
```maxon
typealias Tally = int(0 to 1000)

union Fault implements Error
	bad(text String, at Tally)
end 'Fault'

type Kept
	export let fault as Fault

	static function create(fault Fault) returns Kept
		return Self{fault: fault.clone()}
	end 'create'
end 'Kept'

typealias KeptArray = Array with Kept

type Keeper
	var kept as KeptArray

	static function create() returns Keeper
		return Keeper{kept: KeptArray.create(0)}
	end 'create'

	function keepUnlessLate(mutates self, fault Fault, at Tally) throws Fault
		if at > 500 'late'
			throw fault.clone()
		end 'late'
		self.kept.push(Kept.create(fault))
	end 'keepUnlessLate'

	function keep(mutates self, at Tally) throws Fault
		let fault = Fault.bad("at {at}", at: at)
		try self.keepUnlessLate(fault, at: at)
	end 'keep'

	function keptBytes() returns Tally
		var total = 0 as Tally
		for k in self.kept 'each'
			match k.fault 'fault'
				bad(text, _) then total = try total + text.byteLength() as Tally otherwise panic("out of range")
			end 'fault'
		end 'each'
		return total
	end 'keptBytes'
end 'Keeper'

function main() returns ExitCode
	var keeper = Keeper.create()
	try keeper.keep(3) otherwise return 1
	try keeper.keep(40) otherwise return 2
	try keeper.keep(900) otherwise (e) 'late'
		match e 'fault'
			bad(_, at) then print("late {at}\n")
		end 'fault'
	end 'late'
	print("kept {keeper.keptBytes()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
late 900
kept 9
```

<!-- test: throw-sole-owned-field-leaves-a-sibling-path-borrowing -->
```maxon
typealias Tally = int(0 to 1000)

union Fault implements Error
	bad(text String, at Tally)
end 'Fault'

typealias FaultArray = Array with Fault

type Holder
	export let fault as Fault

	static function keepInto(mutates kept FaultArray, at Tally) throws Fault
		let holder = Self{fault: Fault.bad("at {at}", at: at)}
		let fault = holder.fault
		if at > 500 'late'
			throw fault
		end 'late'
		kept.push(fault)
	end 'keepInto'
end 'Holder'

function keptBytes(kept FaultArray) returns Tally
	var total = 0 as Tally
	for f in kept 'each'
		match f 'fault'
			bad(text, _) then total = try total + text.byteLength() as Tally otherwise panic("out of range")
		end 'fault'
	end 'each'
	return total
end 'keptBytes'

function main() returns ExitCode
	var kept = FaultArray.create(0)
	try Holder.keepInto(kept, at: 3) otherwise return 1
	try Holder.keepInto(kept, at: 40) otherwise return 2
	try Holder.keepInto(kept, at: 900) otherwise (e) 'late'
		match e 'fault'
			bad(_, at) then print("late {at}\n")
		end 'fault'
	end 'late'
	print("kept {keptBytes(kept)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
late 900
kept 9
```

<!-- test: throw-sole-owned-field-to-a-try-block-leaves-the-field -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (docs/DIFFERENCES.md: A value has one owner) -->
```maxon
typealias Tally = int(0 to 1000)

union Fault implements Error
	bad(text String, at Tally)
end 'Fault'

type Holder
	export var fault as Fault

	static function probe(at Tally) returns Tally
		let holder = Self{fault: Fault.bad("at {at}", at: at)}
		var caught = 0 as Tally
		try 'work'
			if at > 500 'late'
				throw holder.fault
			end 'late'
			caught = check(at)
		end 'work' otherwise (e) 'handler'
			match e 'fault'
				bad(_, n) then caught = n
			end 'fault'
		end 'handler'
		match holder.fault 'again'
			bad(text, _) then return caught + text.byteLength() as Tally
		end 'again'
	end 'probe'
end 'Holder'

function check(at Tally) returns Tally throws Fault
	if at > 999 'never'
		throw Fault.bad("never", at: at)
	end 'never'
	return 1
end 'check'

function main() returns ExitCode
	print("{Holder.probe(900)} {Holder.probe(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
906 5
```

<!-- test: error.throw-payload-expr-temp-decref -->
```maxon

typealias Integer = int(i64.min to i64.max)

// A throw whose PAYLOAD expression builds an owned temporary it does NOT hand to the box: the
// interpolation `"val={x}"` is borrowed by `len` (which returns only its byte count), so the buffer
// belongs to this statement and must drop on the throw edge — exactly as a `return len("val={x}")`
// drops it. The throw and return exits share ONE hand-off cleanup for that reason; a throw that dropped
// its bindings but not this leftover temporary leaked the buffer (exit 101). A clean throw/catch of
// `"val=7".byteLength()` is 5.
union E implements Error
	problem(code Integer)
end 'E'

function len(s String) returns Integer
	return s.byteLength()
end 'len'

function mk(x Integer) returns Integer throws E
	throw E.problem(len("val={x}"))
end 'mk'

function main() returns ExitCode
	var n = 0 as ExitCode
	try mk(7) otherwise (e) 'h'
		match e 'm'
			problem(code) then n = try code as ExitCode otherwise panic("out of range")
		end 'm'
	end 'h'
	return n
end 'main'
```
```exitcode
5
```

<!-- test: error.otherwise-wrong-struct -->
An `otherwise` fallback of a DIFFERENT named aggregate than the try's result would merge into the
owned result phi and be dropped under the RESULT's destructor — a wild free (unchecked, this program
compiles clean and exits 139). The scalar checks below cannot see it: `BoxA` and
`BoxB` share the `structRef` tag. Identity is the interned name, exact.
```maxon
typealias Integer = int(i64.min to i64.max)

enum Err implements Error
	bad
end 'Err'

type BoxA
	export var s as String

	static function create(x Integer) returns Self
		return Self{s: "v{x}"}
	end 'create'
end 'BoxA'

type BoxB
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'BoxB'

function makeA(x Integer) returns BoxA throws Err
	if x > 5 'guard'
		throw Err.bad
	end 'guard'
	return BoxA.create(x)
end 'makeA'

function main() returns ExitCode
	let a = try makeA(9) otherwise BoxB.create(9)
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3059: specs/error-handling/error.otherwise-wrong-struct.maxon:32:10: type mismatch: 'otherwise type 'BoxB' does not match expected type 'BoxA''
```

<!-- test: error.throwing-float-return -->
A THROWING function that RETURNS a float. The OK edge places the real double in the return register;
the THROW edge's family-default primary value — which the caller ignores once the error flag is
set — must be classed for the SAME register file, an XMM zero rather than a GPR zero. An i64 GPR zero
there would be routed to XMM0 by the backend's `errorReturn` move for the float return type, which panics
(`move from rax to xmm0 crosses register files`), so the throw-edge default is typed to the function's
return type. `safeRoot(-1)` throws (caught → 0.0) and `safeRoot(5)` returns
2.0, so `trunc(bad) + trunc(ok)` is 0 + 2.
```maxon
enum MathError implements Error
	negative
end 'MathError'

typealias Float = float(f64.min to f64.max)

function safeRoot(n Integer) returns Float throws MathError
	if n < 0 'neg'
		throw MathError.negative
	end 'neg'
	return 2.0
end 'safeRoot'

function main() returns ExitCode
	let bad = try safeRoot(-1) otherwise 0.0
	let ok = try safeRoot(5) otherwise 0.0
	return try trunc(bad) + trunc(ok) otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
2
```

<!-- test: error.try-binding-block-in-while -->
A block-form `try … otherwise (e) 'label' … end` STATEMENT nested inside a `while`
loop. The loop's carried-variable pre-scan re-derives block structure at the token
level (`opensBlockAt`), and must recognize the block-form `otherwise` as opening a
block — else it mis-predicts the loop's closing `end` and the drift guard panics.
`i` is assigned AFTER the try-block, so it is exactly the carried var a
too-short extent would lose. `risky` always throws, so the handler runs each
iteration: `acc` counts the 4 iterations.
```maxon
typealias Code = int(i64.min to i64.max)

enum Fault implements Error
	broken
end 'Fault'

function risky(_ Code) returns Code throws Fault
	throw Fault.broken
end 'risky'

function main() returns ExitCode
	var acc = 0 as Code
	var i = 0 as Code
	while i < 4 'loop'
		try risky(i) otherwise (e) 'h'
			match e 'f'
				broken then acc = try acc + 1 otherwise panic("out of range")
			end 'f'
		end 'h'
		i = i + 1
	end 'loop'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: error.try-label-block-in-while -->
The no-binding block form `try … otherwise 'label' … end` (a bare charLiteral label
after `otherwise`, no `(e)`) nested in a `while`. Exercises the other `opensBlockAt`
branch. `i` increments after the try-block.
```maxon
typealias Code = int(i64.min to i64.max)

enum Fault implements Error
	broken
end 'Fault'

function risky(_ Code) returns Code throws Fault
	throw Fault.broken
end 'risky'

function main() returns ExitCode
	var acc = 0 as Code
	var i = 0 as Code
	while i < 4 'loop'
		try risky(i) otherwise 'h'
			acc = try acc + 1 otherwise panic("out of range")
		end 'h'
		i = i + 1
	end 'loop'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: error.try-block-in-if -->
A block-form `try … otherwise (e) 'label' … end` inside an `if` body, with a var
assigned AFTER the try-block. `parseIfStatement` shares the same carried-variable
pre-scan + drift guard as `parseWhileStatement`, so without the `opensBlockAt` check it
would panic identically. `acc` is set to 7 in the handler then incremented to 8.
```maxon
typealias Code = int(i64.min to i64.max)

enum Fault implements Error
	broken
end 'Fault'

function risky(_ Code) returns Code throws Fault
	throw Fault.broken
end 'risky'

function main() returns ExitCode
	var acc = 0 as Code
	if acc < 5 'guard'
		try risky(3) otherwise (e) 'h'
			match e 'f'
				broken then acc = 7
			end 'f'
		end 'h'
		acc = acc + 1
	end 'guard'
	return acc
end 'main'
```
```exitcode
8
```

<!-- test: error.throws-interface-on-a-plain-function -->
⭐⭐ **A PLAIN FUNCTION'S `throws` CLAUSE MUST NAME A DECLARED ENUM OR UNION, AND THIS IS THE PROGRAM THE
RULE EXISTS FOR.** The error-flag ABI has two shapes — `ordinal + ErrorFlagOrdinalBias` for a
payload-free enum, a heap BOX POINTER for a payload-carrying union — and the two ends of a throw derive which
one is in play from different places: the THROW site from the value it actually throws, the CATCH site from
the DECLARED clause. `Error` is an interface, so it is in no enum registry, so the catch would decode a
heap pointer as an ordinal and never release the box: **exit 101 — a leak, `MM leak: 1 allocation(s)
remain`.** Nothing reconciles the two derivations, and nothing can: a clause with no declared cases has no flag shape to reconcile to. The
abstract `throws Error` an INTERFACE REQUIREMENT declares is a different door, dispatched through the witness
ABI and guarded by E3016 — see `specs/interface-conformance.md`.
```maxon
typealias Code = int(0 to u32.max)

union BoxedError implements Error
	withMessage(msg String)
end 'BoxedError'

function f(x Code) returns Code throws Error
	if x < 10 'small'
		throw BoxedError.withMessage("nope")
	end 'small'
	return x
end 'f'

function main() returns ExitCode
	return try f(3) otherwise 55
end 'main'
```
```maxoncstderr
error E3113: <fragment>:8:10: 'throws Error' names an INTERFACE. A caught error is decoded off the DECLARED clause, and an interface declares no case to decode — a payload-carrying conformer arrives as a heap box pointer that would be read back as an ordinal and never released. Name the error enum or union this function actually throws
```

<!-- test: throws-concrete-union-is-untouched -->
⭐ **THE CONTROL: WHAT IS REFUSED ABOVE IS THE CLAUSE, NOT THE PROGRAM.** The identical program with the
CONCRETE clause — the only difference is `throws BoxedError` for `throws Error` — compiles, catches the boxed
error, and releases the box. This is the bisection the refusal above rests on: same union, same throw,
same catch, only the declared clause differs.
```maxon
typealias Code = int(0 to u32.max)

union BoxedError implements Error
	withMessage(msg String)
end 'BoxedError'

function f(x Code) returns Code throws BoxedError
	if x < 10 'small'
		throw BoxedError.withMessage("nope")
	end 'small'
	return x
end 'f'

function main() returns ExitCode
	return try (try f(3) otherwise 55) as ExitCode otherwise panic("try f(3) otherwise 55 is not an exit code")
end 'main'
```
```exitcode
55
```

<!-- test: error.throws-unresolvable-type-on-a-plain-function -->
⭐ **THE SIBLING THROUGH THE SAME DOOR: A `throws` CLAUSE NAMING NOTHING AT ALL.** `throws Bogus` names no
declared enum, no union, and no interface — and before the check it COMPILED AND RAN, the author's typo read
as a licence for an untyped error channel. It is the same argument
`ConformanceCheck.throwsRequirementIsAbstract` makes one door over: an error type is something a function
DECLARES, not something a name fails to be.
```maxon
typealias Code = int(0 to u32.max)

union BoxedError implements Error
	withMessage(msg String)
end 'BoxedError'

function f(x Code) returns Code throws Bogus
	if x < 10 'small'
		throw BoxedError.withMessage("nope")
	end 'small'
	return x
end 'f'

function main() returns ExitCode
	return try f(3) otherwise 55
end 'main'
```
```maxoncstderr
error E3113: <fragment>:8:10: 'throws Bogus' names no declared enum or union. A caught error is decoded off the DECLARED clause, so the clause has to name the type whose cases it decodes into
```

<!-- test: error.throws-interface-on-a-method -->
⭐ **THE RULE REACHES A METHOD AND A STATIC, NOT ONLY A TOP-LEVEL FUNCTION** — every function with a BODY
declares its own clause and every one of them is caught the same way, so the check walks the merged module's
functions rather than the top-level declarations. `Holder` implements nothing, so no conformance rule is in
play: this is the plain-function refusal reaching a method.
```maxon
typealias Code = int(0 to u32.max)

union BoxedError implements Error
	withMessage(msg String)
end 'BoxedError'

type Holder
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function get() returns Code throws Error
		if self.x < 10 'small'
			throw BoxedError.withMessage("nope")
		end 'small'
		return self.x
	end 'get'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(3)
	return try h.get() otherwise 55
end 'main'
```
```maxoncstderr
error E3113: <fragment>:15:11: 'throws Error' names an INTERFACE. A caught error is decoded off the DECLARED clause, and an interface declares no case to decode — a payload-carrying conformer arrives as a heap box pointer that would be read back as an ordinal and never released. Name the error enum or union this function actually throws
```

<!-- test: error.throws-a-struct-type -->
⭐ **A STRUCT IS NOT AN ERROR TYPE EITHER, AND THE CHECK ASKS ONE QUESTION TO SAY SO.** The rule is "names a
declared enum or union" — the registry the catch DECODE itself consults — rather than a list of things a
clause may not be, so a `type`, a ranged alias and a primitive are all refused by the same arm, with no
per-shape case to add today or to forget tomorrow.
```maxon
typealias Code = int(0 to u32.max)

type Payload
	export var v as Code

	static function create(v Code) returns Self
		return Self{v: v}
	end 'create'
end 'Payload'

function f(x Code) returns Code throws Payload
	return x
end 'f'

function main() returns ExitCode
	return try f(55) otherwise 1
end 'main'
```
```maxoncstderr
error E3113: <fragment>:12:10: 'throws Payload' names no declared enum or union. A caught error is decoded off the DECLARED clause, so the clause has to name the type whose cases it decodes into
```

<!-- test: throws-a-stdlib-error-the-compiler-synthesizes -->
⭐ **A `throws StringError` CLAUSE NAMES A DECLARED ENUM.**
`StringError` is declared in `stdlib/String.maxon`, and the compiler **synthesizes** the declaration —
`Project.builtinStringErrorEnum`, seeded with `implements Error`, exactly as it synthesizes `ArrayError`
from `stdlib/Array.maxon:6`. The synthesized declaration is what this case's expectation rests on. The
compiler compiles this program and it exits **2** — the byte position of the space in `"ab cd"`.

⚠ **AND THE BILL `ArrayError` CARRIES IS NOT CHARGED HERE.** `ArrayError` is reserved program-wide
(`TypeResolution.isCompilerOwnedTypeName`) because `verifyManagedMemoryRuntimeOrdinals` holds a runtime's
literal error flags against its declared case order, and a user declaration displacing it would reroute every
handler arm. Nothing transcribes `StringError`'s ordinals, so it is an ordinary library nominal name: a user
program may declare its own, and `SignatureIndex.contestStdlibTypeName` shadows the library's to `__StringError`
exactly as it does for any other contested one. `throws-a-stdlib-error-has-a-user-declared-spelling` below is
the control and answers 2 — an author's own error enum is the spelling that can be `match`ed.
```maxon
typealias Num = int(0 to 1000)

function firstSpace(s String) returns Num throws StringError
	let idx = try s.findFirst(" ")
	return try idx.bytePos() as Num otherwise panic("out of range")
end 'firstSpace'

function main() returns ExitCode
	return try ((try firstSpace("ab cd") otherwise 99)) as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
2
```

<!-- test: throws-a-stdlib-error-has-a-user-declared-spelling -->
⭐ **THE CONTROL FOR THE CASE ABOVE**: the author's own `enum SearchFailed implements Error` compiles and
answers 2 — the byte position of the space in `"ab cd"` — so nothing E3113 refuses leaves a program with
no way to say what it meant.

⛔⛔ **THE `otherwise` IS REQUIRED.** `let idx = try s.findFirst(" ")` with NO `otherwise` under a
`throws SearchFailed` clause propagates a `StringError` out of a function that declares it throws
something else, and the compiler refuses exactly that:
`error E3059: try propagates 'StringError' but enclosing function throws 'SearchFailed' — add 'otherwise'
to convert`. `findFirst` is declared in `stdlib/String.maxon`, so E3059's `try` gate reads the thrown type
off its DECLARED signature.
⇒ **The `otherwise` the diagnostic asks for is what converts a stdlib error into the author's own
spelling**, which is the whole point of the control. The program below answers 2.
```maxon
typealias Num = int(0 to 1000)

enum SearchFailed implements Error
	notFound
end 'SearchFailed'

function firstSpace(s String) returns Num throws SearchFailed
	let idx = try s.findFirst(" ") otherwise throw SearchFailed.notFound
	return try idx.bytePos() as Num otherwise panic("out of range")
end 'firstSpace'

function main() returns ExitCode
	return try ((try firstSpace("ab cd") otherwise 99)) as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
2
```

<!-- test: a-user-declared-string-error-shadows-the-library-one -->
⭐⭐ **`StringError` IS NOT RESERVED, AND THIS IS WHAT KEEPS THAT FROM OPENING A HOLE.**
The name is a library nominal one, so the user declaration below shadows `stdlib/String.maxon`'s to
`__StringError` (`SignatureIndex.contestStdlibTypeName`) rather than DISPLACING it. Two enums stand at once
and neither can see the other, which is the third of `Project.typeNamePairMayCoexist`'s coexistence routes.

⚠ **THE DISCRIMINATING HALF IS THE `otherwise`, NOT THE DECLARATION.** A program that merely declares the
name proves nothing — it would compile under a displacement too. Here `findFirst` throws the LIBRARY's enum
and the clause names the USER's, so the two must be different types for `otherwise throw` to be the required
conversion; and the miss path has to reach `another` rather than whichever case ordinal 0 lands on. The
program answers **9** = 2 (the space in `"ab cd"`) + 7 (the miss).

⚠ `ArrayError` keeps its reservation and this is not an argument against it: a runtime transcribes that
enum's ordinals as literal error flags and `verifyManagedMemoryRuntimeOrdinals` holds them to the declared
case order, so a displacement there reroutes handler arms. Nothing transcribes `StringError`'s.
```maxon
typealias Num = int(0 to 1000)

enum StringError implements Error
	somethingElse
	another
end 'StringError'

function firstSpace(s String) returns Num throws StringError
	let idx = try s.findFirst(" ") otherwise throw StringError.another
	return try idx.bytePos() as Num otherwise panic("out of range")
end 'firstSpace'

function main() returns ExitCode
	let hit = try firstSpace("ab cd") otherwise 99
	let miss = try firstSpace("abcd") otherwise 7
	return try (hit + miss) as ExitCode otherwise panic("hit + miss is not an exit code")
end 'main'
```
```exitcode
9
```

<!-- test: error.throw-a-boxed-union-under-a-scalar-clause -->
⭐⭐ **THE SIBLING DOOR TO `error.throws-interface-on-a-plain-function`: A CLAUSE THAT NAMES A DIFFERENT
DECLARED ENUM.** The mechanism is identical and so is the failure it prevents: the THROW site stamps boxedness
off the value it actually throws (a heap BOX POINTER for this payload-carrying union), the CATCH site derives
it off the DECLARED clause (`ScalarError`, an ordinal), and the box would be decoded as an ordinal and never
released — **`exit 101`, `MM leak: 1 allocation(s) remain`**, the same signature as the interface clause's.
An error leaves a function by exactly two doors, and the `try` door refuses this (E3059,
`try propagates 'X' but enclosing function throws 'Y'`); this is that one rule reaching its other door.
```maxon
typealias Code = int(0 to u32.max)

union BoxedError implements Error
	withMessage(msg String)
end 'BoxedError'

enum ScalarError implements Error
	plain
end 'ScalarError'

function f(x Code) returns Code throws ScalarError
	if x < 10 'small'
		throw BoxedError.withMessage("nope")
	end 'small'
	return x
end 'f'

function main() returns ExitCode
	return try (try f(3) otherwise 55) as ExitCode otherwise panic("try f(3) otherwise 55 is not an exit code")
end 'main'
```
```maxoncstderr
error E3059: <fragment>:14:3: type mismatch: 'throw of 'BoxedError' but the enclosing function throws 'ScalarError' — the caller decodes the error flag against 'ScalarError', so one enum's ordinals would be read as another's tags, and a payload-carrying union arriving where a scalar is expected leaks its box; throw a 'ScalarError' case, or declare 'throws BoxedError''
```

<!-- test: error.throw-a-different-scalar-error-than-declared -->
⭐⭐ **THE SAME HOLE WITH NO LEAK IN IT — A SILENT WRONG ANSWER, which is why the rule is about the TYPE and
not about boxedness.** Both enums are scalar, so nothing is allocated and the `exit 101` gate above is blind.
The caller still decodes the flag against the DECLARED clause: **accepted, `throw ErrB.bOne` under
`throws ErrA` would run the handler's `aOne` arm** — one enum's ordinals read as another's tags. A refusal
that only asked "do the two agree about a box?" would let this through.
```maxon
typealias Code = int(0 to 255)

enum ErrA implements Error
	aZero
	aOne
end 'ErrA'

enum ErrB implements Error
	bZero
	bOne
end 'ErrB'

function f(x Code) returns Code throws ErrA
	if x < 10 'small'
		throw ErrB.bOne
	end 'small'
	return x
end 'f'

function main() returns ExitCode
	return try f(3) otherwise (e) 'caught'
		match e 'which'
			aZero then return 1
			aOne then return 2
		end 'which'
	end 'caught'
end 'main'
```
```maxoncstderr
error E3059: <fragment>:16:3: type mismatch: 'throw of 'ErrB' but the enclosing function throws 'ErrA' — the caller decodes the error flag against 'ErrA', so one enum's ordinals would be read as another's tags, and a payload-carrying union arriving where a scalar is expected leaks its box; throw a 'ErrA' case, or declare 'throws ErrB''
```

<!-- test: error.throw-with-no-enclosing-throws -->
⭐ **A `throw` IN A FUNCTION THAT DECLARES NO `throws` HAS NOWHERE TO PUBLISH THE FLAG, so accepted, the
error would be silently discarded — the program would exit 0 where the answer is the error path**.
`rejectPropagateAgainstEnclosing`'s `none` arm refuses exactly this discard at the
`try` door; the `throw` door is the same rule's other half, and the `none` case is that mismatch at its
limit — there is no there to fit into.
```maxon
typealias Code = int(0 to u32.max)

enum ErrA implements Error
	aZero
end 'ErrA'

function f(x Code) returns Code
	if x < 10 'small'
		throw ErrA.aZero
	end 'small'
	return x
end 'f'

function main() returns ExitCode
	return try f(3) as ExitCode otherwise panic("f(3) is not an exit code")
end 'main'
```
```maxoncstderr
error E3059: <fragment>:10:3: type mismatch: 'throw of 'ErrA' but the enclosing function declares no 'throws' — the error flag has nowhere to be published and would be silently dropped, the throw path handing back the primary register's 0 as a real answer; declare 'throws ErrA', or handle it here with a `try … otherwise`'
```

<!-- test: error.throw-a-value-that-is-not-an-error -->
⭐ **THE THIRD SHAPE THE FLAG HAS NO ENCODING FOR: a value that is not an error type at all.** The error flag
carries an enum ORDINAL or a union BOX POINTER and has no third shape, so `throw 1` would produce a flag
nothing could decode. It is refused with **E3005**.
```maxon
typealias Code = int(0 to u32.max)

enum ErrA implements Error
	aZero
end 'ErrA'

function f(x Code) returns Code throws ErrA
	if x < 10 'small'
		throw 1
	end 'small'
	return x
end 'f'

function main() returns ExitCode
	return try (try f(3) otherwise 55) as ExitCode otherwise panic("try f(3) otherwise 55 is not an exit code")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:3: throw requires an error enum value
```

<!-- test: throw-matching-the-declared-clause-is-untouched -->
⭐ **THE CONTROL FOR ALL FOUR REFUSALS ABOVE.** The same two error types, the same throw, the same catch —
only the thrown type IS the declared one, and it compiles, runs, and decodes `bOne` as `bOne`, answering
2. Nothing those refusals refuse leaves an author without a spelling for what they meant.
```maxon
typealias Code = int(0 to 255)

public enum ErrA implements Error
	aZero
	aOne
end 'ErrA'

enum ErrB implements Error
	bZero
	bOne
end 'ErrB'

function f(x Code) returns Code throws ErrB
	if x < 10 'small'
		throw ErrB.bOne
	end 'small'
	return x
end 'f'

function main() returns ExitCode
	return try f(3) otherwise (e) 'caught'
		match e 'which'
			bZero then return 1
			bOne then return 2
		end 'which'
	end 'caught'
end 'main'
```
```exitcode
2
```

<!-- test: error.default-throws-arm-a-different-error-than-declared -->
⭐⭐ **THE SPELLING THAT FOUND A MISSED DOOR.** A match's `default throws <E.case>` publishes the enclosing
function's error flag exactly as a `throw` statement does, so it owes the declared clause the same debt.
Before this rule reached it, the arm quietly accepted `default throws ErrB.bZero` inside `throws ErrA`.
The compiler has one emission site, so this arm inherits the rule. Pinned so a fourth spelling cannot reopen it.
```maxon
typealias Code = int(0 to u32.max)

enum Kind
	alpha
	beta
end 'Kind'

enum ErrA implements Error
	aZero
end 'ErrA'

enum ErrB implements Error
	bZero
end 'ErrB'

function f(k Kind) returns Code throws ErrA
	match k 'm'
		alpha then return 1
		default throws ErrB.bZero
	end 'm'
end 'f'

function main() returns ExitCode
	return try (try f(Kind.beta) otherwise 55) as ExitCode otherwise panic("try f(Kind.beta) otherwise 55 is not an exit code")
end 'main'
```
```maxoncstderr
error E3059: <fragment>:20:11: type mismatch: 'throw of 'ErrB' but the enclosing function throws 'ErrA' — the caller decodes the error flag against 'ErrA', so one enum's ordinals would be read as another's tags, and a payload-carrying union arriving where a scalar is expected leaks its box; throw a 'ErrA' case, or declare 'throws ErrB''
```

<!-- test: error.default-throws-arm-with-no-enclosing-throws -->
⭐⭐ **THE `default` ARM IS THE "UNREACHABLE" MARKER THE ENUM-`match` GRAMMAR DEMANDS, and in a function that
declares no `throws` it has to be spelled `default panic(...)`** — there is no error channel for a `throws` to
publish into. Accepted, it is the SAME leak by another door: **with a payload-carrying union, `exit 101` /
`MM leak: 1 allocation(s) remain`**, because the arm mints a heap box no caller ever adopts.
```maxon
typealias Code = int(0 to u32.max)

enum Kind
	alpha
	beta
end 'Kind'

union BoxedError implements Error
	withMessage(msg String)
end 'BoxedError'

function f(k Kind) returns Code
	match k 'm'
		alpha then return 1
		default throws BoxedError.withMessage("reached")
	end 'm'
end 'f'

function main() returns ExitCode
	return try f(Kind.beta) as ExitCode otherwise panic("f(Kind.beta) is not an exit code")
end 'main'
```
```maxoncstderr
error E3059: <fragment>:16:11: type mismatch: 'throw of 'BoxedError' but the enclosing function declares no 'throws' — the error flag has nowhere to be published and would be silently dropped, the throw path handing back the primary register's 0 as a real answer; declare 'throws BoxedError', or handle it here with a `try … otherwise`'
```

<!-- test: error.mismatched-otherwise-end-label -->
A label written after `end` must repeat the `otherwise` block's opening label.
```maxon
typealias Integer = int(i64.min to i64.max)

enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	var result = 0 as Integer
	try mayFail() otherwise 'recover'
		result = 42
	end 'handler'
	return result
end 'main'
```
```maxoncstderr
error E2008: <fragment>:16:2: Mismatched end label: expected 'recover', got 'handler'
```

<!-- test: a-throws-clause-names-an-error-enum-through-its-directory -->
`checked` declares `throws sub.Err`, the error enum `sub/` declares, and throws its `tooBig` case; the
caller's handler decodes the error into that enum and matches it (4 + 20).
```maxon
// --- file: sub/err.maxon
export enum Err implements Error
	tooBig
	tooSmall
end 'Err'

// --- file: main.maxon
function checked(n ExitCode) returns ExitCode throws sub.Err
	if n > 10 'big'
		throw sub.Err.tooBig
	end 'big'
	return n
end 'checked'

function main() returns ExitCode
	let fine = try checked(4) otherwise 0
	let refused = try checked(50) otherwise (e) 'failed'
		match e 'which'
			tooBig then return try fine + 20 otherwise panic("out of range")
			tooSmall then return 1
		end 'which'
	end 'failed'
	return refused
end 'main'
```
```exitcode
24
```
