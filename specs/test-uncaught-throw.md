---
feature: test-uncaught-throw
status: experimental
keywords: [test, TestFailure, __TestReport, try, uncaught, foreign error, propagation]
category: infrastructure
---

# Uncaught Throws Inside a Test

## Documentation

### The rule

Outside a `test`, a throwing call, a throwing interface call and an `await` of a throwing promise
must each be written with `try`, and a bare `try` — one with no `otherwise` — propagates, so the
callee's `throws` type must be the enclosing function's own. A call that throws something else is
E3059, and the fix is to write an `otherwise` that converts it.

Inside a **`test` body** both requirements are dropped. Such an operation needs no `try` at all:
the body behaves as if wrapped in an implied bare `try`, and each throwing operation gets exactly
the handler an explicit bare `try` gets there. A bare `try` on **any** error type compiles too.
Either way, an error that reaches the handler **fails that test**:

```text
test 'returns 404 when the user is missing'
	let response = Api.lookup("nobody")     // throws ApiError — uncaught, FAILS the test
	Expect.equal(response.status(), expected: 404)
end 'returns 404 when the user is missing'
```

The test author writes neither `try` nor `otherwise`, no conversion to `TestFailure`, and no error
type repeated in a place it adds nothing — a test that meets an unexpected error has exactly one
correct outcome, and the language supplies it. An explicit `try` stays legal and means the same.

### What a failure that ends the test may leave

A failure of a test's body that no handler catches ends the test, and a bare call, a `try`, a `throw` and a `try` block
with no handler are checked alike: each may leave a value that only a destructor or an end takes (E3919 anywhere else:
a linear value, a service's owner, a pin) or a live promise (E3213, or E3212 for a tied one, whose coroutine is
cancelled and waited for before what it was lent is dropped). A failed test is the last that its process runs, so no later test meets what such a value
holds. A `return`, a scope's end and an overwrite run in a test that passes, and a failure that a handler
catches leaves the test running, so these are checked as in any function, as are the `try` and `throw` of a function
that a test calls.

A failure in the body of a `parallel` loop of a test ends its iteration, not yet the test: the iterations below it run
on and can wait for what it left. So what the iteration began is checked as in a function, for a bare call, a `try` and
a `throw` alike, and what the test began before the loop may be left.

### What it compiles to

For each throwing operation, the compiler substitutes the handler the author would otherwise have
had to write:

```text
try Api.lookup("nobody") otherwise (e) 'uncaught throw in test'
	__TestReport.threw("ApiError", errorCase: "{e}", file: "api.maxtest", line: 12)
	throw TestFailure.assertion
end 'uncaught throw in test'
```

Three things follow from that shape, and they are the reasons for it:

- **A test still throws exactly `TestFailure`.** The foreign error is reported and dropped; only
  the test's own error type ever leaves the test, so the runner has one type to handle.
- **The report reaches the runner before the failure does**, so a test that fails on an unexpected
  error says which error, rather than only that an assertion failed.
- **`file` and `line` locate the operation that threw** — the call, interface call or `await`
  itself, or the explicit `try` — the line a reader has to open, not the test's first line and not
  anything inside the callee.

`"{e}"` renders the error by the language's own interpolation rule, which is the same rule a reader
gets by writing `otherwise (e) … print("{e}")` themselves: the live **case name** for a union and
for a plain enum, and the declared **raw value** for an enum that has one. A report does not get a
second way to spell an error value.

### It applies to a `test` body and to nothing else

An ordinary `function` in the same file is unchanged: a throwing call there without `try` is E3057,
and a bare `try` on a foreign error is E3059.

A **closure** written inside a test body is likewise not a test body. It is a separate function,
its errors go to whoever calls it — which may be nobody, and may be long after the test finished —
so there is nothing for the test to fail on its behalf. A throwing call inside one still needs a
`try` (E3057), and since a function type cannot express `throws` at all (E3101), a bare `try` inside
one is refused as well.

Every construct that *is* part of the test's own body — a loop, an `if`, a `match` arm — is covered,
because the rule is about which function is being parsed and not about how deeply nested the
operation is. So is `await`: an awaited thunk's `throws` type is the type of the error exactly as a
call's is, and one check reads both.

> The `line` in the reports below counts from the top of the file the report NAMES — here
> `suite.maxtest`, the file this spec's `// --- file:` marker creates — so it does not match the
> line of the surrounding `.test` fragment, which carries a header and the marker itself. The pair
> is self-consistent, which is what a reader opening the named file needs.

### An explicit `otherwise` wins

Nothing here is reached for an operation an explicit `try` with an `otherwise` covers. Every
`otherwise` form keeps working exactly as it does in a `function`, including one that swallows the
error and lets the test go on to pass. An enclosing block-form `try` likewise takes its body's
throwing operations before the implied handler does.

An explicit `try` covers only the operation that produces its value. A throwing call among its
arguments or operands, a throwing receiver of its chain, or a throwing bound of a range it builds
goes to the enclosing handler — in a test body, the implied one. So does a `for` loop's source
expression, with one exception: a call that produces the loop's cursor and throws `IterationError`
is absorbed by the loop, so an empty collection runs zero trips rather than failing the test.

Likewise an operation that throws `TestFailure` itself — an assertion — is not foreign, so it
propagates plainly, with no report. That is what makes a report mean *"something unexpected"*.

### What this does not cover

`panic` is uncatchable — there is no `recover()` (`specs/safety.md`) — so a panicking test takes the
process down with it and no handler runs, this one included. Nothing here changes that or pretends
to: the rule is about THROWN errors, which have a value and an error channel. Surviving a panicking
test is a property of whatever launched the binary, not of the binary.

### `__TestReport`

`__TestReport` (`stdlib/testing/testing/Testing.maxon`) is the surface a test binary reports to its runner through,
and `threw` is the only method on it the compiler emits calls to. Its `__` prefix marks it as
compiler-owned: no program writes either call.

Every byte the runner matches on arrives as an argument. The generated dispatcher calls
`__TestReport.useWireFormat(wrapper, separator:)` once before the first test runs, so the wire
protocol is written down once — in the code that emits the dispatcher and parses what the binary
printed — rather than once there and once in the stdlib, where the two would drift. Both default to
empty, which is a real setting rather than an unconfigured one: a runner that wants bare fields asks
for exactly that, so nothing guesses a marker on a caller's behalf.

The report goes to **stderr**, which is why a wrapper exists at all — a test may print whatever it
likes, and the runner has to find its own lines among it. The whole surface a program can see is
those two functions; the compiler emits `threw` and nothing else, and no program writes either.

⚠ **AND the compiler ENFORCES THAT LAST SENTENCE, SO NO CASE IN THIS FILE CAN INVOKE A TEST.**
*"No program writes either call"* is a rule here, not a convention: `requireCalleeIsNotReservedName`
refuses a `__` callee whose bytes an author typed, wherever it stands, and scopes its exemptions to the
head's PROVENANCE rather than to a spelling —
`stdlib-user-shadows.error.the-mint-is-not-reachable-from-user-code` pins that. A program that
hand-rolls a dispatcher, writing `__TestReport.useWireFormat(...)` and the mangled `__test_<name>()`
in its own source, is therefore refused; the dispatcher `maxon test` generates is compiler-minted and
passes. Nothing about the RULE depends on who calls the test; what depends on it is whether a spec can
invoke one without the runner, and here it cannot.

## Tests

⇒ What is pinned here is the relaxation's COMPILE-TIME half, which is all of it that a program can
observe without a runner: it admits a bare `try` on a foreign error inside a `test`, and it admits
one NOWHERE ELSE. The runtime half — the `__TestReport.threw` report itself — is visible in the
emitted code of the first TWO cases below, and is pinned end to end through `maxon test` by
`tests/testCommand`'s `uncaught-throw` and `implied-try` fixtures.

<!-- test: bare-try-on-a-foreign-error-compiles -->
The whole relaxation in one program, and the exact counterpart of `error.function-does-not-relax`
below: the SAME `try lookup()` over the SAME foreign error, moved from an ordinary `function` into
a `test`. There it is E3059; here it compiles. Nothing else distinguishes the two, so this pair is
the narrowing stated as a difference rather than as a description.

⚠ **THE EMITTED CODE IS WHERE THE SUBSTITUTED HANDLER IS VISIBLE.** The exit code cannot see it — `main`
returns 0 and nothing invokes the test — so the emitted code is what shows that
`__test_tolerates_a_foreign_error` reports through `__TestReport.threw` and then throws
`TestFailure.assertion`, rather than propagating `ApiError`.
```maxon
// --- file: suite.maxtest
enum ApiError implements Error
	notFound
end 'ApiError'

function lookup() throws ApiError
	throw ApiError.notFound
end 'lookup'

test 'tolerates a foreign error'
	try lookup()
end 'tolerates a foreign error'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: bare-try-on-a-boxed-foreign-error-compiles -->
The same relaxation over a **payload-carrying union**, which is a different mechanism and not a second
spelling of the case above. A payload-free enum's error arrives as an `ordinal + bias` in the flag
register and owns nothing; a union's arrives as a BOX POINTER the catcher now owns, so the substituted
handler has to enrol it, release it on the way out, and — the half a compile can get wrong silently —
un-enrol it again, because the enrolment belongs to the terminated error edge and to nothing after it.

⛔ **WITHOUT THAT LAST STEP THIS PROGRAM DOES NOT COMPILE AT ALL: the compiler PANICS** in
`restoreMoveMark`, whose owned-binding height no longer matches the mark `finishTerminatedTry` rewinds
to. The scalar case above cannot see it — it enrols nothing — which is exactly why this case exists.

The callee can RETURN as well as throw, so the ok edge is reachable and the emitted code shows both edges: the
report, the `__str_decref` of the interpolation, the `__destruct_ApiError` of the box and the
`TestFailure` throw on one; the statement after the `try`, with no drop of anything, on the other.
```maxon
// --- file: suite.maxtest
union ApiError implements Error
	notFound(detail String)
end 'ApiError'

function lookup(hit bool) throws ApiError
	if not hit 'miss'
		throw ApiError.notFound("nobody")
	end 'miss'
end 'lookup'

test 'tolerates a boxed foreign error'
	try lookup(true)
	print("reached the end of the test\n")
end 'tolerates a boxed foreign error'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.function-does-not-relax -->
The most important test in this spec. The identical `try` inside an ordinary `function` — same
file, same callee — still gets the propagation-type error. The relaxation is a narrowing of that
one check, so there is nowhere else it could leak from.
```maxon
// --- file: suite.maxtest
enum ApiError implements Error
	notFound
end 'ApiError'

enum OwnError implements Error
	bad
end 'OwnError'

function lookup() throws ApiError
	throw ApiError.notFound
end 'lookup'

function notATest() throws OwnError
	try lookup()
end 'notATest'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3059: specs/test-uncaught-throw/error.function-does-not-relax.maxon:16:2: type mismatch: 'try propagates 'ApiError' but enclosing function throws 'OwnError' — add 'otherwise' to convert'
```

<!-- test: error.closure-in-a-test-is-not-a-test -->
A closure inside a test body is a separate function, and a function type cannot express `throws`
(E3101) — so there is no error channel to relax and a bare `try` inside one is refused, exactly as
it is anywhere else. The relaxation does not follow the `test` keyword down into nested functions.
```maxon
// --- file: suite.maxtest
enum ApiError implements Error
	notFound
end 'ApiError'

function lookup() returns Tally throws ApiError
	throw ApiError.notFound
end 'lookup'

typealias Tally = int(0 to 100)

typealias Producer = function() returns Tally

function callIt(produce Producer) returns Tally
	return produce()
end 'callIt'

test 'runs a closure'
	let got = callIt(function() gives try lookup())
	print("got {got}\n")
end 'runs a closure'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2001: specs/test-uncaught-throw/error.closure-in-a-test-is-not-a-test.maxon:20:36: try without otherwise requires the enclosing function to have 'throws'
```

<!-- test: implied-try-foreign-error -->
The no-`try` twin of `bare-try-on-a-foreign-error-compiles`: the test body is an implied `try`, so a
bare throwing call compiles to the same handler. The emitted code shows the same `__TestReport.threw`
report and `TestFailure` throw as the `try` form.
```maxon
// --- file: suite.maxtest
enum ApiError implements Error
	notFound
end 'ApiError'

function lookup() throws ApiError
	throw ApiError.notFound
end 'lookup'

test 'tolerates a foreign error'
	lookup()
end 'tolerates a foreign error'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-boxed-foreign-error -->
The no-`try` twin of `bare-try-on-a-boxed-foreign-error-compiles`: a payload-carrying union reaches the
implied handler as a box the handler owns, releases, and un-enrols on the terminated error edge.
```maxon
// --- file: suite.maxtest
union ApiError implements Error
	notFound(detail String)
end 'ApiError'

function lookup(hit bool) throws ApiError
	if not hit 'miss'
		throw ApiError.notFound("nobody")
	end 'miss'
end 'lookup'

test 'tolerates a boxed foreign error'
	lookup(true)
	print("reached the end of the test\n")
end 'tolerates a boxed foreign error'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-value-position -->
A bare throwing call in value position: the implied handler guards the binding's initializer, and the
ok edge binds the returned value.
```maxon
// --- file: suite.maxtest
typealias Tally = int(0 to 100)

enum ApiError implements Error
	notFound
end 'ApiError'

function lookup(hit bool) returns Tally throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	return 7
end 'lookup'

test 'binds a value from a throwing call'
	let got = lookup(true)
	print("got {got}\n")
end 'binds a value from a throwing call'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-managed-temporary -->
The throwing call is an ARGUMENT evaluated after a managed `String` temporary already exists in the same
statement, so the implied handler's error edge must release that temporary before it reports.
```maxon
// --- file: suite.maxtest
typealias Tally = int(0 to 100)

enum ApiError implements Error
	notFound
end 'ApiError'

function lookup(hit bool) returns Tally throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	return 7
end 'lookup'

function prefix(word String) returns String
	return "{word}: "
end 'prefix'

function describe(label String, n Tally) returns String
	return "{label}{n}"
end 'describe'

test 'owns a temporary when the call throws'
	print(describe(prefix("value"), n: lookup(true)))
end 'owns a temporary when the call throws'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-runtime-callee -->
A throwing compiler-owned callee, the array accessor, written bare in a test body takes the implied
handler exactly as a user function does.
```maxon
// --- file: suite.maxtest
test 'reads an element bare'
	let a = [10, 20, 30]
	let x = a.get(1)
	print("{x}\n")
end 'reads an element bare'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-witness-dispatch -->
A throwing interface requirement dispatched through an existential in a test body, with no `try`: the
witness dispatch takes the implied handler exactly as a direct call does.
```maxon
// --- file: suite.maxtest
typealias Code = int(0 to u32.max)

enum DigestError implements Error
	tooSmall
end 'DigestError'

interface Digest
	function digest() returns Code throws DigestError
end 'Digest'

type Point implements Digest
	let x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws DigestError
		if self.x < 10 'small'
			throw DigestError.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

function make(x Code) returns Digest
	return Point.create(x)
end 'make'

test 'dispatches a throwing requirement'
	let d = make(42)
	let v = d.digest()
	print("digest {v}\n")
end 'dispatches a throwing requirement'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-await -->
An `await` of a throwing promise written without `try` in a test body takes the implied handler, as a
`try await` does.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)

enum WorkError implements Error
	failed
end 'WorkError'

function mayFail(succeed bool) returns Integer throws WorkError
	Scheduler.yield()
	if succeed 'ok'
		return 10
	end 'ok'
	throw WorkError.failed
end 'mayFail'

test 'awaits a throwing promise'
	let p = async mayFail(false)
	let r = await p
	print("awaited {r}\n")
end 'awaits a throwing promise'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-argument-of-explicit-try -->
An explicit `try` covers its own target call only. A throwing call in that target's ARGUMENT list is a
separate call, so its foreign error goes to the test body's implied handler.
```maxon
// --- file: suite.maxtest
typealias Tally = int(i64.min to i64.max)

enum ApiError implements Error
	notFound
end 'ApiError'

function count(hit bool) returns Tally throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	return 3
end 'count'

test 'asserts on a counted value'
	try Expect.equal(count(true), expected: 3)
end 'asserts on a counted value'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-operand-of-a-parenthesized-target -->
A parenthesized `try` target claims the operation that produces the group's value, which here is the
division. The throwing call that is an OPERAND of that division is a separate call, so its foreign
error goes to the test body's implied handler.
```maxon
// --- file: suite.maxtest
typealias Tally = int(i64.min to i64.max)

enum ApiError implements Error
	notFound
end 'ApiError'

function count(hit bool) returns Tally throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	return 12
end 'count'

function divisor() returns Tally
	return 4
end 'divisor'

test 'divides a counted value'
	let counted = try count(true)
	let share = try (counted / divisor()) otherwise 0
	Expect.equal(share, expected: 3)
end 'divides a counted value'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-iteration-error-in-a-for-range-bound -->
A `for` loop absorbs the `IterationError` of the call that hands it its cursor, and nothing else. Here the
source is a RANGE whose lower bound is `peek`, which throws `IterationError` but hands the loop no cursor, so
the loop has nothing to absorb and the call takes the test body's implied handler like any other.
```maxon
// --- file: suite.maxtest
test 'counts up from a peeked bound'
	let steps = [1, 2, 3]
	let it = steps.cursor()
	var total = 0 as FullRangeInt
	for i in it.peek(1) upto 4 'each'
		total = total + i
	end 'each'
	Expect.equal(total, expected: 5)
end 'counts up from a peeked bound'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-await-as-a-for-range-bound -->
An `await` that is a range's lower bound hands the loop no cursor, so the loop absorbs nothing and the
awaited error takes the test body's implied handler, as a bare `await` does anywhere else in the body.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)

enum WorkError implements Error
	failed
end 'WorkError'

function start(succeed bool) returns Integer throws WorkError
	Scheduler.yield()
	if succeed 'ok'
		return 2
	end 'ok'
	throw WorkError.failed
end 'start'

test 'counts up from an awaited bound'
	let p = async start(true)
	var total = 0 as Integer
	for i in await p upto 5 'each'
		total = total + i
	end 'each'
	Expect.equal(total, expected: 9)
end 'counts up from an awaited bound'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-await-receiver-of-an-explicit-try -->
An explicit `try` on `(await p).check()` covers the chain's last call. The awaited promise is the
RECEIVER, a separate throwing operation, so its error goes to the test body's implied handler.
```maxon
// --- file: suite.maxtest
typealias Tally = int(0 to 100)

enum WorkError implements Error
	failed
end 'WorkError'

type Holder
	let total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'

	function check() throws TestFailure
		if self.total != 3 'wrong'
			throw TestFailure.assertion
		end 'wrong'
	end 'check'
end 'Holder'

function make(succeed bool) returns Holder throws WorkError
	Scheduler.yield()
	if succeed 'ok'
		return Holder.create(3)
	end 'ok'
	throw WorkError.failed
end 'make'

test 'checks an awaited holder'
	let p = async make(true)
	try (await p).check()
end 'checks an awaited holder'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-true-arm-of-a-for-source-ternary -->
A ternary `for` source hands the loop the value of whichever arm ran. Neither arm's call is the loop's
cursor, so the TRUE arm's throwing call takes the test body's implied handler exactly as the false arm's does.
```maxon
// --- file: suite.maxtest
typealias Tally = int(0 to 100)

typealias TallyArray = Array with Tally

enum ApiError implements Error
	notFound
end 'ApiError'

function items(hit bool) returns TallyArray throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	var found = TallyArray.create(0)
	found.push(1)
	found.push(2)
	return found
end 'items'

test 'walks the chosen items'
	let useFirst = true
	var total = 0 as Tally
	for x in items(true) if useFirst else items(true) 'each'
		total = total + x
	end 'each'
	Expect.equal(total, expected: 3)
end 'walks the chosen items'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-bounds-of-a-parenthesized-range-target -->
An explicit `try` on `(a upto b).createIterator()` covers the chain's last call. The range's BOUNDS are
operands of the range operator, so a throwing call in either takes the test body's implied handler.
```maxon
// --- file: suite.maxtest
enum ApiError implements Error
	notFound
end 'ApiError'

function first(hit bool) returns RangeBound throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	return 2
end 'first'

function last(hit bool) returns RangeBound throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	return 5
end 'last'

test 'iterates a range built from throwing bounds'
	let it = try (first(true) upto last(true)).createIterator()
	Expect.equal(it.current(), expected: 2)
end 'iterates a range built from throwing bounds'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-reinterpreted-element-as-a-for-range-bound -->
A narrow signed enum element is read back through a sign extension the accessor appends after its call.
That extension is part of the call's result, so when the element read is the receiver of `.rawValue` in a
range's lower bound, the receiver is still the throwing call and it takes the test body's implied handler.
```maxon
// --- file: suite.maxtest
enum Level
	low = -1
	high = 2
end 'Level'

typealias LevelArray = Array with Level

test 'counts up from a stored level'
	var levels = LevelArray.create(0)
	levels.push(Level.high)
	var total = 0 as FullRangeInt
	for i in levels.get(0).rawValue upto 4 'each'
		total = total + i
	end 'each'
	Expect.equal(total, expected: 5)
end 'counts up from a stored level'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-for-source-iteration-error-is-absorbed -->
The call that hands a `for` loop its cursor throws `IterationError` for an EMPTY collection, and the loop
absorbs it: the loop runs zero trips and the test goes on. The implied handler must not claim that call.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

test 'an empty traversal runs no trips'
	var total = 0 as Integer
	for (_, value) in IntArray.create(0).enumerated() 'each'
		total = total + value
	end 'each'
	Expect.equal(total, expected: 0)
end 'an empty traversal runs no trips'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-for-source-iteration-error-is-absorbed-parenthesized -->
The same loop with its source written in parentheses. A group is transparent, so the loop still absorbs
the empty collection's `IterationError` and runs zero trips.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

test 'an empty parenthesized traversal runs no trips'
	var total = 0 as Integer
	for (_, value) in IntArray.create(0).enumerated() 'each'
		total = total + value
	end 'each'
	Expect.equal(total, expected: 0)
end 'an empty parenthesized traversal runs no trips'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-cast-operand-as-a-for-range-bound -->
A cast that emits an op makes its operand an operand like any other. The throwing call under the cast is a
range's lower bound, so it takes the test body's implied handler.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 100)

enum ApiError implements Error
	notFound
end 'ApiError'

function first(hit bool) returns Integer throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	return 2
end 'first'

test 'counts up from a cast bound'
	var total = 0 as Small
	for i in first(true) as Small upto 5 'each'
		total = total + i
	end 'each'
	Expect.equal(total, expected: 9)
end 'counts up from a cast bound'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-chain-receiver -->
An explicit `try` on a postfix chain covers the chain's last call. The RECEIVER is a separate throwing
call, so its foreign error goes to the test body's implied handler.
```maxon
// --- file: suite.maxtest
typealias Tally = int(0 to 100)

enum ApiError implements Error
	notFound
end 'ApiError'

type Holder
	let total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'

	function check() throws TestFailure
		if self.total != 3 'wrong'
			throw TestFailure.assertion
		end 'wrong'
	end 'check'
end 'Holder'

function make(hit bool) returns Holder throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	return Holder.create(3)
end 'make'

test 'checks a made holder'
	try make(true).check()
end 'checks a made holder'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.implied-try-closure-still-needs-try -->
The implied `try` belongs to the test body alone. A closure inside it is a separate function with no
error channel, so a bare throwing call there is still E3057.
```maxon
// --- file: suite.maxtest
enum ApiError implements Error
	notFound
end 'ApiError'

function lookup() returns Tally throws ApiError
	throw ApiError.notFound
end 'lookup'

typealias Tally = int(0 to 100)

typealias Producer = function() returns Tally

function callIt(produce Producer) returns Tally
	return produce()
end 'callIt'

test 'runs a closure'
	let got = callIt(function() gives lookup())
	print("got {got}\n")
end 'runs a closure'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/test-uncaught-throw/error.implied-try-closure-still-needs-try.maxon:20:36: throwing function requires try: 'lookup'
```
<!-- test: implied-try-explicit-try-of-a-rebranded-call -->
An explicit `try` on a parenthesized call renamed to another brand of the same instance claims the call:
the rebrand emits no op, so the call IS the value the group produces, and the author's `otherwise` owns its
error.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Scores = Array with Integer

enum ApiError implements Error
	notFound
end 'ApiError'

function items(hit bool) returns IntArray throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	var found = IntArray.create(0)
	found.push(4)
	found.push(5)
	return found
end 'items'

test 'rebrands the fetched items'
	let s = try (items(true) as Scores) otherwise Scores.create(0)
	Expect.equal(s.count(), expected: 2)
end 'rebrands the fetched items'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-explicit-try-of-a-range-checked-division -->
An explicit `try` on a parenthesized checked division narrowed to a ranged alias whose representation is
the division's own: the cast emits no op and only records its range site, so the division IS the value the
group produces and the author's `otherwise` owns its divide-by-zero.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Wide = int(-1000000000000 to 1000000000000)

test 'divides by a counted value'
	let d = IntArray.create(0).count()
	let n = try ((8 / d) as Wide) otherwise 5
	Expect.equal(n, expected: 5)
end 'divides by a counted value'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: implied-try-for-source-rebranded-cursor-is-absorbed -->
A cursor-producing call renamed to another brand of the same instance is still the call that hands the loop
its cursor: the rebrand emits no op, so the loop absorbs the empty collection's `IterationError`.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Walk = ArrayIterator with Integer

test 'an empty rebranded traversal runs no trips'
	var total = 0 as Integer
	for x in IntArray.create(0).cursor() as Walk 'each'
		total = total + x
	end 'each'
	Expect.equal(total, expected: 0)
end 'an empty rebranded traversal runs no trips'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-test-s-try-and-throw-may-leave-a-value-that-must-be-ended -->
Each test holds a value that only its destructor ends where a failure can end the test: a `try`, a `throw`
and a `try` block outside any handler, as a bare call. The iteration of a parallel loop holds its value only where
nothing can fail.
```maxon
// --- file: suite.maxtest
enum Boom implements Error
	bang
end 'Boom'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

type Row
	export var count as Count

	static function make() returns Self
		return Self{count: 0}
	end 'make'
end 'Row'

typealias Rows = Array with Row

function risky(fail bool) returns Count throws Boom
	if fail then throw Boom.bang
	return 1
end 'risky'

function nothing(fail bool) throws Boom
	if fail then throw Boom.bang
end 'nothing'

function take(consumes t Token, n Count)
	print("{n}\n")
	t.end()
end 'take'

test 'a bare call'
	let t = Token.make()
	nothing(true)
	t.end()
end 'a bare call'

test 'a try'
	let t = Token.make()
	let n = try risky(true)
	print("{n}\n")
	t.end()
end 'a try'

test 'a throw'
	let t = Token.make()
	let fail = true
	if fail then throw Boom.bang
	t.end()
end 'a throw'

test 'a try block with no handler'
	let t = Token.make()
	try 'body'
		nothing(true)
	end 'body'
	t.end()
end 'a try block with no handler'

test 'a try in a loop, a branch and a match arm'
	let t = Token.make()
	var laps = 0 as Count
	while laps < 3 'laps'
		for k in 0 upto 2 'each'
			if k == 1 'second'
				match laps 'lap'
					2 then try nothing(true)
					default then try nothing(false)
				end 'lap'
			end 'second'
		end 'each'
		laps = laps + 1
	end 'laps'
	t.end()
end 'a try in a loop, a branch and a match arm'

test 'a try of an argument after one that takes the value'
	take(Token.make(), n: try risky(true))
end 'a try of an argument after one that takes the value'

test 'a try before an assignment'
	let t = Token.make()
	var rows = Rows.create(0)
	try rows.get(0).count = 5
	t.end()
end 'a try before an assignment'

test 'a bare call in a parallel loop'
	parallel i in 0 upto 8 'each'
		nothing(i == 3)
		let t = Token.make()
		t.end()
	end 'each'
end 'a bare call in a parallel loop'

test 'a try in a handler'
	let t = Token.make()
	try nothing(true) otherwise 'failed'
		try nothing(true)
	end 'failed'
	t.end()
end 'a try in a handler'

test 'a handler that throws'
	let t = Token.make()
	try nothing(true) otherwise throw Boom.bang
	t.end()
end 'a handler that throws'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-test-s-try-and-throw-may-leave-a-service-s-owner-or-a-pin -->
The owner of a service is never dropped and a pin is never dropped, except where a failure ends the test.
```maxon
// --- file: suite.maxtest
enum Boom implements Error
	bang
end 'Boom'

service Meter has stopPolicy Drain
	var count as Count

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function total() returns Count
		return self.count
	end 'total'
end 'Meter'

typealias Meters = Array with Meter.owner

union Held implements Error
	pinned(pin MachinePin)
	owned(meter Meter.owner)
end 'Held'

function risky(fail bool) throws Boom
	if fail then throw Boom.bang
end 'risky'

test 'a try with an owner and a pin'
	let meter = spawn Meter.create()
	let pin = MachinePin.acquire()
	try risky(true)
	pin.release()
	meter.stop()
end 'a try with an owner and a pin'

test 'a throw with an owner and a pin'
	let meter = spawn Meter.create()
	let pin = MachinePin.acquire()
	let fail = true
	if fail then throw Boom.bang
	pin.release()
	meter.stop()
end 'a throw with an owner and a pin'

test 'a try with an array of owners'
	var meters = Meters.create(0)
	meters.push(spawn Meter.create())
	try risky(true)
	for meter in meters.drain() 'each'
		meter.stop()
	end 'each'
end 'a try with an array of owners'

test 'a throw of an error that holds a pin'
	let fail = true
	if fail then throw Held.pinned(MachinePin.acquire())
end 'a throw of an error that holds a pin'

test 'a throw of an error that holds an owner'
	let meter = spawn Meter.create()
	let fail = true
	if fail then throw Held.owned(spawn Meter.create())
	meter.stop()
end 'a throw of an error that holds an owner'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-test-s-try-and-throw-may-leave-a-promise -->
A failure that ends the test may leave a live promise: one that holds the data its coroutine was lent, which the
test cancels and waits for before it drops the data, and one that holds none.
```maxon
// --- file: suite.maxtest
typealias Words = Array with String

enum Boom implements Error
	bang
end 'Boom'

function length(words Words) returns Count
	return words.count()
end 'length'

function failing(fail bool) returns Count throws Boom
	Scheduler.yield()
	if fail then throw Boom.bang
	return 1
end 'failing'

test 'a try'
	var words = Words.create(0)
	words.push("lent")
	let pending = async length(words)
	let n = try failing(true)
	print("{n} {await pending}\n")
end 'a try'

test 'a try await'
	var words = Words.create(0)
	words.push("lent")
	let pending = async length(words)
	let other = async failing(true)
	let n = try await other
	print("{n} {await pending}\n")
end 'a try await'

test 'a throw'
	var words = Words.create(0)
	words.push("lent")
	let pending = async length(words)
	let fail = true
	if fail then throw Boom.bang
	print("{await pending}\n")
end 'a throw'

test 'a try past a promise that holds nothing lent'
	let pending = async failing(false)
	let n = try failing(true)
	let m = await pending
	print("{n} {m}\n")
end 'a try past a promise that holds nothing lent'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-test-ends-what-it-holds-on-every-way-out-that-is-no-failure -->
A `return`, the end of a scope and an overwrite lose the value in a test that passes, so they are judged.
```maxon
// --- file: suite.maxtest
typealias Words = Array with String

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

function length(words Words) returns Count
	return words.count()
end 'length'

function one() returns Count
	Scheduler.yield()
	return 1
end 'one'

test 'a return'
	let t = Token.make()
	let early = true
	if early then return
	t.end()
end 'a return'

test 'the end of a scope'
	let t = Token.make()
end 'the end of a scope'

test 'an overwrite'
	var t = Token.make()
	t = Token.make()
	t.end()
end 'an overwrite'

test 'a return past a promise'
	var words = Words.create(0)
	words.push("lent")
	let pending = async length(words)
	let early = true
	if early then return
	print("{await pending}\n")
end 'a return past a promise'

test 'a return past a promise that holds nothing lent'
	let pending = async one()
	let early = true
	if early then return
	print("{await pending}\n")
end 'a return past a promise that holds nothing lent'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-test-ends-what-it-holds-on-every-way-out-that-is-no-failure.maxon:29:16: 't' still holds its value at this 'return', which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-test-ends-what-it-holds-on-every-way-out-that-is-no-failure.maxon:34:2: 't' still holds its value when its scope ends, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-test-ends-what-it-holds-on-every-way-out-that-is-no-failure.maxon:39:2: this assignment drops the value that 't' holds, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3212: specs/test-uncaught-throw/error.a-test-ends-what-it-holds-on-every-way-out-that-is-no-failure.maxon:48:16: this exit leaves 'pending' neither awaited nor cancelled, and the coroutine of the `async` call at 44:16 still holds the data it was given: `await pending` or call `pending.cancel()` before this exit
error E3213: specs/test-uncaught-throw/error.a-test-ends-what-it-holds-on-every-way-out-that-is-no-failure.maxon:55:16: this drops 'pending', which was never awaited, cancelled, stored or returned: `await pending`, call `pending.cancel()`, store it or return it
```

<!-- test: error.a-test-ends-what-a-failure-that-it-handles-would-lose -->
A failure that a handler of the test catches does not end the test, so what it loses is judged: a value
declared in the `try` block, also where a `try` block with no handler stands inside it, and a promise.
```maxon
// --- file: suite.maxtest
typealias Words = Array with String

enum Boom implements Error
	bang
end 'Boom'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

function risky(fail bool) throws Boom
	if fail then throw Boom.bang
end 'risky'

function length(words Words) returns Count
	return words.count()
end 'length'

test 'a try inside a handled try'
	try 'body'
		let t = Token.make()
		try risky(true)
		t.end()
	end 'body' otherwise 'failed'
		print("caught\n")
	end 'failed'
end 'a try inside a handled try'

test 'a throw inside a try block with no handler inside a handled one'
	try 'outer'
		let t = Token.make()
		try 'inner'
			let fail = true
			if fail then throw Boom.bang
		end 'inner'
		t.end()
	end 'outer' otherwise 'failed'
		print("caught\n")
	end 'failed'
end 'a throw inside a try block with no handler inside a handled one'

test 'a promise'
	var words = Words.create(0)
	words.push("lent")
	try 'body'
		let pending = async length(words)
		try risky(true)
		print("{await pending}\n")
	end 'body' otherwise 'failed'
		print("caught\n")
	end 'failed'
end 'a promise'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-test-ends-what-a-failure-that-it-handles-would-lose.maxon:32:7: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-test-ends-what-a-failure-that-it-handles-would-lose.maxon:44:17: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3212: specs/test-uncaught-throw/error.a-test-ends-what-a-failure-that-it-handles-would-lose.maxon:57:7: this exit leaves 'pending' neither awaited nor cancelled, and the coroutine of the `async` call at 54:17 still holds the data it was given: `await pending` or call `pending.cancel()` before this exit
```

<!-- test: error.a-function-that-a-test-calls-ends-what-its-try-and-throw-leave -->
The rule is of a `test`'s body alone: a failure that leaves a function leaves it to a caller that goes on.
```maxon
// --- file: suite.maxtest
enum Boom implements Error
	bang
end 'Boom'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

function risky(fail bool) throws Boom
	if fail then throw Boom.bang
end 'risky'

function passesOn() throws Boom
	let t = Token.make()
	try risky(true)
	t.end()
end 'passesOn'

function throwsIt(fail bool) throws Boom
	let t = Token.make()
	if fail then throw Boom.bang
	t.end()
end 'throwsIt'

test 'calls them'
	passesOn()
	throwsIt(true)
end 'calls them'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-function-that-a-test-calls-ends-what-its-try-and-throw-leave.maxon:25:6: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-function-that-a-test-calls-ends-what-its-try-and-throw-leave.maxon:31:15: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-failure-that-ends-a-test-may-carry-an-error-that-borrows -->
The test reports the case of the error and drops the error where it failed, before anything the error borrows ends, so an
error that borrows a local of the test or a temporary is no E3927, for a bare call, a `try` and a `throw` alike.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)
typealias Ints = Array with Integer
typealias Walk = ArrayIterator with Integer

union Bad implements Error
	plain
	held(w Walk)
end 'Bad'

function numbers() returns Ints
	return [7, 8]
end 'numbers'

function walk(items Ints) returns Walk
	return try items.createIterator() otherwise panic("it")
end 'walk'

function check(items Ints) returns Integer throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

test 'throw borrows a local'
	let items = numbers()
	if items.count() > 1 then throw Bad.held(walk(items))
end 'throw borrows a local'

test 'try borrows a local'
	let items = numbers()
	let n = try check(items)
	print("{n}\n")
end 'try borrows a local'

test 'bare borrows a local'
	let items = numbers()
	let n = check(items)
	print("{n}\n")
end 'bare borrows a local'

test 'try borrows a temporary'
	let n = try check(numbers())
	print("{n}\n")
end 'try borrows a temporary'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-test-s-uncaught-failure-is-judged-alike-wherever-it-stands -->
A failure in a cast, a loop's source, bound or condition, a conditional, a fallback, an argument after one that takes a
value, the body of a walk of a drain or an `if try`, each while the test holds a value that must be ended.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)
typealias Digit = int(0 to 9)
typealias Tokens = Array with Token

enum Boom implements Error
	bang
end 'Boom'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

type Pair
	export var a as Token
	export var b as Count

	static function make(consumes a Token, b Count) returns Self
		return Self{a: a, b: b}
	end 'make'


	function end(consumes self)
		self.a.end()
	end 'end'
end 'Pair'

function risky(fail bool) returns Count throws Boom
	if fail then throw Boom.bang
	return 1
end 'risky'

type Cursor
	var left as Integer

	static function from(left Integer) returns Self
		return Self{left: left}
	end 'from'

	function current() returns Integer
		return self.left
	end 'current'

	function advance(mutates self) throws IterationError
		if self.left <= 1 then throw IterationError.exhausted
		self.left = self.left - 1
	end 'advance'
end 'Cursor'

type Source
	var left as Integer

	static function create(left Integer) returns Self throws Boom
		if left == 5 then throw Boom.bang
		return Self{left: left}
	end 'create'

	function createIterator() returns Cursor throws IterationError
		if self.left == 0 then throw IterationError.exhausted
		return Cursor.from(self.left)
	end 'createIterator'
end 'Source'

test 'for source bare'
	let t = Token.make()
	for x in Source.create(5) 'l'
		print("{x}\n")
	end 'l'
	t.end()
end 'for source bare'

test 'for source try'
	let t = Token.make()
	for x in try Source.create(5) 'l'
		print("{x}\n")
	end 'l'
	t.end()
end 'for source try'

test 'a fallback that tries'
	let t = Token.make()
	let n = try risky(true) otherwise try risky(true)
	print("{n}\n")
	t.end()
end 'a fallback that tries'

test 'if try else throws'
	let t = Token.make()
	if let n = try risky(true) 'ok'
		print("{n}\n")
	end 'ok' else 'bad'
		throw Boom.bang
	end 'bad'
	t.end()
end 'if try else throws'

test 'if try body fails'
	let t = Token.make()
	if let n = try risky(false) 'ok'
		print("{try risky(n == 1)}\n")
	end 'ok' else 'bad'
		throw Boom.bang
	end 'bad'
	t.end()
end 'if try body fails'

test 'conditional'
	let t = Token.make()
	let yes = true
	let n = try risky(true) if yes else 0
	print("{n}\n")
	t.end()
end 'conditional'

test 'C1 record literal'
	let p = Pair.make(Token.make(), b: try risky(true))
	p.end()
end 'C1 record literal'

test 'C9 while condition'
	let t = Token.make()
	while try risky(true) == 1 'l'
		print("l\n")
	end 'l'
	t.end()
end 'C9 while condition'

test 'D1 range bound'
	let t = Token.make()
	for i in 0 upto try risky(true) 'l'
		print("{i}\n")
	end 'l'
	t.end()
end 'D1 range bound'

test 'D2 short circuit'
	let t = Token.make()
	if t.id == 1 and try risky(true) == 1 'l'
		print("l\n")
	end 'l'
	t.end()
end 'D2 short circuit'

test 'D3 overwrite by a failing value'
	var p = Pair.make(Token.make(), b: 1)
	p.b = try risky(true)
	p.end()
end 'D3 overwrite by a failing value'

test 'a cast'
	let t = Token.make()
	let n = t.id as Integer + 41
	let d = try n as Digit
	print("{d}\n")
	t.end()
end 'a cast'

test 'the body of a walk of a drain'
	var tokens = Tokens.create(0)
	tokens.push(Token.make())
	tokens.push(Token.make())
	for t in tokens.drain() 'each'
		print("{try risky(true)}\n")
		t.end()
	end 'each'
end 'the body of a walk of a drain'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-handler-that-leaves-a-test-s-scope-ends-what-it-holds -->
A handler that returns, breaks or continues has handled the failure and the test runs on, so what it leaves is judged,
also in a `try` block with no handler and in a closure.
```maxon
// --- file: suite.maxtest
typealias Words = Array with String

enum Boom implements Error
	bang
end 'Boom'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

function risky(fail bool) returns Count throws Boom
	if fail then throw Boom.bang
	return 1
end 'risky'

function nothing(fail bool) throws Boom
	if fail then throw Boom.bang
end 'nothing'

function length(words Words) returns Count
	return words.count()
end 'length'

test 'A1 handler returns'
	let t = Token.make()
	let n = try risky(true) otherwise return
	print("{n}\n")
	t.end()
end 'A1 handler returns'

test 'A2 handler breaks out of the scope'
	for i in 0 upto 3 'each'
		let t = Token.make()
		let n = try risky(i == 1) otherwise break
		print("{n}\n")
		t.end()
	end 'each'
end 'A2 handler breaks out of the scope'

test 'A3 handler continues'
	for i in 0 upto 3 'each'
		let t = Token.make()
		let n = try risky(i == 1) otherwise continue
		print("{n}\n")
		t.end()
	end 'each'
end 'A3 handler continues'

test 'B4 a closure in a test'
	let f = function() gives try risky(true) otherwise 'failed'
		let t = Token.make()
		_ = try risky(true) otherwise return 0
		t.end()
		return 1
	end 'failed'
	print("{f()}\n")
end 'B4 a closure in a test'

test 'B5 a promise, handler falls through'
	for i in 0 upto 2 'each'
		let words = Words.create(0)
		let p = async length(words)
		try nothing(i == 1) otherwise continue
		print("{await p}\n")
	end 'each'
end 'B5 a promise, handler falls through'

test 'F a try block with no handler, its body fails in a handled call'
	try 'body'
		let t = Token.make()
		let n = try risky(true) otherwise return
		t.end()
		print("{n}\n")
	end 'body'
end 'F a try block with no handler, its body fails in a handled call'

test 'G else of if try leaves'
	for i in 0 upto 2 'each'
		let t = Token.make()
		if let n = try risky(i == 1) 'ok'
			print("{n}\n")
		end 'ok' else 'bad'
			break 'each'
		end 'bad'
		t.end()
	end 'each'
end 'G else of if try leaves'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-handler-that-leaves-a-test-s-scope-ends-what-it-holds.maxon:36:36: 't' still holds its value at this 'return', which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-handler-that-leaves-a-test-s-scope-ends-what-it-holds.maxon:44:39: 't' still holds its value at this 'break', which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-handler-that-leaves-a-test-s-scope-ends-what-it-holds.maxon:53:39: 't' still holds its value at this 'continue', which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-handler-that-leaves-a-test-s-scope-ends-what-it-holds.maxon:62:33: 't' still holds its value at this 'return', which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3212: specs/test-uncaught-throw/error.a-handler-that-leaves-a-test-s-scope-ends-what-it-holds.maxon:73:33: this exit leaves 'p' neither awaited nor cancelled, and the coroutine of the `async` call at 70:11 still holds the data it was given: `await p` or call `p.cancel()` before this exit
error E3919: specs/test-uncaught-throw/error.a-handler-that-leaves-a-test-s-scope-ends-what-it-holds.maxon:81:37: 't' still holds its value at this 'return', which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-handler-that-leaves-a-test-s-scope-ends-what-it-holds.maxon:93:4: 't' still holds its value at this 'break', which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: error.an-iteration-of-a-test-s-parallel-loop-ends-what-its-try-and-throw-leave -->
A failure in a `parallel` loop ends its iteration alone, and the iterations below it run on and can wait for what it left,
so what a `try` and a `throw` there leave of the iteration is checked as in a function.
```maxon
// --- file: suite.maxtest
enum Boom implements Error
	bang
end 'Boom'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

function nothing(fail bool) throws Boom
	if fail then throw Boom.bang
end 'nothing'

test 'a try in a parallel loop'
	parallel i in 0 upto 8 'each'
		let t = Token.make()
		try nothing(i == 3)
		t.end()
	end 'each'
end 'a try in a parallel loop'

test 'a throw in a parallel loop'
	parallel i in 0 upto 8 'each'
		let t = Token.make()
		if i == 3 then throw Boom.bang
		t.end()
	end 'each'
end 'a throw in a parallel loop'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.an-iteration-of-a-test-s-parallel-loop-ends-what-its-try-and-throw-leave.maxon:26:7: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.an-iteration-of-a-test-s-parallel-loop-ends-what-its-try-and-throw-leave.maxon:34:18: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-test-s-parallel-loop-may-fail-with-an-error-that-borrows-what-its-iteration-declares -->
An iteration drops the error it fails with before its locals end, so the error of a `throw` or a `try`, as of a bare call,
may borrow one of them.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)
typealias Ints = Array with Integer
typealias Walk = ArrayIterator with Integer

union Bad implements Error
	plain
	held(w Walk)
end 'Bad'

function walk(items Ints) returns Walk
	return try items.createIterator() otherwise panic("it")
end 'walk'

function check(items Ints, i Integer) returns Integer throws Bad
	if i > 2 then throw Bad.held(walk(items))
	return i
end 'check'

test 'parallel throw borrows an iteration local'
	parallel i in 0 upto 8 'each'
		let items = [7, 8] as Ints
		if i > 2 then throw Bad.held(walk(items))
	end 'each'
end 'parallel throw borrows an iteration local'

test 'parallel try borrows an iteration local'
	parallel i in 0 upto 8 'each'
		let items = [7, 8] as Ints
		let n = try check(items, i: i)
		print("{n}\n")
	end 'each'
end 'parallel try borrows an iteration local'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-handler-in-a-test-s-parallel-loop-names-no-error-that-borrows-what-its-try-declares -->
The handler reads the error once the locals of its `try` block have ended, in a loop of a test as in any function.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)
typealias Ints = Array with Integer
typealias Walk = ArrayIterator with Integer

union Bad implements Error
	plain
	held(w Walk)
end 'Bad'

function walk(items Ints) returns Walk
	return try items.createIterator() otherwise panic("it")
end 'walk'

test 'a named handler in a parallel loop'
	parallel i in 0 upto 8 'each'
		try 'body'
			let items = [7, 8] as Ints
			if i > 2 then throw Bad.held(walk(items))
		end 'body' otherwise (e) 'failed'
			match e 'error'
				plain then print("plain\n")
				held(w) then print("{w.current()}\n")
			end 'error'
		end 'failed'
	end 'each'
end 'a named handler in a parallel loop'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/test-uncaught-throw/error.a-handler-in-a-test-s-parallel-loop-names-no-error-that-borrows-what-its-try-declares.maxon:20:28: the thrown error borrows 'items', which ends before the handler that names the error runs; declare what it borrows before the 'try', handle the failure inside the scope of 'items', or leave the error unnamed where the handler does not read it
```

<!-- test: error.a-bare-call-in-a-test-s-parallel-loop-leaves-no-lock-held -->
The iteration that fails would keep the lock, and the ones below it would wait for it for good.
```maxon
// --- file: suite.maxtest
typealias Order = int(0 to 1)

enum StockError implements Error
	soldOut
end 'StockError'

function reserve(order Order) throws StockError
	if order == 1 then throw StockError.soldOut
end 'reserve'

function ledger() returns FilePath
	return try FilePath.from("ledger.lock") otherwise panic("a valid path")
end 'ledger'

test 'every order is reserved'
	parallel order in 0 upto 2 'orders'
		if order == 0 then sleep(50)
		let lock = try FileLock.acquire(ledger(), kind: FileLockKind.exclusive) otherwise panic("lock")
		reserve(order)
		try lock.release() otherwise panic("release")
	end 'orders'
end 'every order is reserved'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-bare-call-in-a-test-s-parallel-loop-leaves-no-lock-held.maxon:21:3: 'lock' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'FileLock' cannot be dropped ('FileLock' has a destructor); a 'FileLock' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-test-s-parallel-loop-ends-its-lock-before-a-failure-or-holds-it-around-the-loop -->
```maxon
// --- file: suite.maxtest
typealias Order = int(0 to 1)

enum StockError implements Error
	soldOut
end 'StockError'

function reserve(order Order) throws StockError
	if order == 1 then throw StockError.soldOut
end 'reserve'

function ledger() returns FilePath
	return try FilePath.from("ledger.lock") otherwise panic("a valid path")
end 'ledger'

test 'the iteration ends its lock in a handler'
	parallel order in 0 upto 2 'orders'
		let lock = try FileLock.acquire(ledger(), kind: FileLockKind.exclusive) otherwise panic("lock")
		try reserve(order) otherwise (e) 'refused'
			try lock.release() otherwise panic("release")
			throw e
		end 'refused'
		try lock.release() otherwise panic("release")
	end 'orders'
end 'the iteration ends its lock in a handler'

test 'the lock is held around the loop'
	let lock = try FileLock.acquire(ledger(), kind: FileLockKind.exclusive) otherwise panic("lock")
	parallel order in 0 upto 2 'orders'
		reserve(order)
	end 'orders'
	try lock.release() otherwise panic("release")
end 'the lock is held around the loop'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-failure-in-a-test-s-parallel-loop-ends-what-its-iteration-began -->
A bare call, a value in flight in the failing statement, a tied promise, one that holds nothing lent, a drain that the
iteration walks, and a value of an iteration of a loop that lends its elements: the element is not the iteration's to end.
```maxon
// --- file: suite.maxtest
typealias Words = Array with String
typealias Tokens = Array with Token

enum Boom implements Error
	bang
end 'Boom'

type Token
	export var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

function risky(fail bool) returns Count throws Boom
	if fail then throw Boom.bang
	return 1
end 'risky'

function nothing(fail bool) throws Boom
	if fail then throw Boom.bang
end 'nothing'

function take(consumes t Token, n Count)
	print("{n}\n")
	t.end()
end 'take'

function length(words Words) returns Count
	return words.count()
end 'length'

function one() returns Count
	Scheduler.yield()
	return 1
end 'one'

test 'a bare call'
	parallel i in 0 upto 8 'each'
		let t = Token.make()
		nothing(i == 3)
		t.end()
	end 'each'
end 'a bare call'

test 'a bare call of an argument after one that takes the value'
	parallel i in 0 upto 2 'each'
		take(Token.make(), n: risky(i == 1))
	end 'each'
end 'a bare call of an argument after one that takes the value'

test 'a try of an argument after one that takes the value'
	parallel i in 0 upto 2 'each'
		take(Token.make(), n: try risky(i == 1))
	end 'each'
end 'a try of an argument after one that takes the value'

test 'a tied promise'
	parallel i in 0 upto 2 'each'
		var words = Words.create(0)
		words.push("lent")
		let pending = async length(words)
		nothing(i == 1)
		print("{await pending}\n")
	end 'each'
end 'a tied promise'

test 'a promise that holds nothing lent'
	parallel i in 0 upto 2 'each'
		let pending = async one()
		nothing(i == 1)
		print("{await pending}\n")
	end 'each'
end 'a promise that holds nothing lent'

test 'a drain that the iteration walks'
	parallel i in 0 upto 2 'each'
		var tokens = Tokens.create(0)
		tokens.push(Token.make())
		for t in tokens.drain() 'walk'
			t.end()
			nothing(i == 1)
		end 'walk'
		tokens.dropEmpty()
	end 'each'
end 'a drain that the iteration walks'

test 'a loop that lends its elements'
	var tokens = Tokens.create(0)
	tokens.push(Token.make())
	parallel held in tokens 'each'
		let t = Token.make()
		nothing(held.id == 1)
		t.end()
	end 'each'
	for t in tokens.drain() 'walk'
		t.end()
	end 'walk'
	tokens.dropEmpty()
end 'a loop that lends its elements'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-ends-what-its-iteration-began.maxon:48:3: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-ends-what-its-iteration-began.maxon:55:14: a failure at line 53 would drop this value before what takes it runs, but 'Token' cannot be dropped ('Token' has a destructor); compute what can fail first, into a variable
error E3919: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-ends-what-its-iteration-began.maxon:61:14: a failure at line 59 would drop this value before what takes it runs, but 'Token' cannot be dropped ('Token' has a destructor); compute what can fail first, into a variable
error E3212: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-ends-what-its-iteration-began.maxon:70:3: this exit leaves 'pending' neither awaited nor cancelled, and the coroutine of the `async` call at 67:17 still holds the data it was given: `await pending` or call `pending.cancel()` before this exit
error E3213: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-ends-what-its-iteration-began.maxon:78:3: this drops 'pending', which was never awaited, cancelled, stored or returned: `await pending`, call `pending.cancel()`, store it or return it
error E3919: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-ends-what-its-iteration-began.maxon:89:4: 'tokens' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Array with Token' cannot be dropped ('Array with Token' holds 'Token' as its elements; 'Token' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-ends-what-its-iteration-began.maxon:89:4: a walk of 'tokens.drain()' that ends early, by a 'break', a 'return' or a failure, drops the elements it has not reached, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-ends-what-its-iteration-began.maxon:100:3: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands -->
A loop inside the iteration, whose failure and whose header end the outer iteration; a failing call and a `throw` in a
handler of the iteration; a loop in a handler of the test, in a loop and a branch, and in a `try` block with no handler;
a `try` block with no handler in the loop; a closure written before the failure; and a value in flight since before the
loop, which only the `return` that leaves it is asked about.
```maxon
// --- file: suite.maxtest
enum Boom implements Error
	bang
end 'Boom'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

function risky(fail bool) returns Count throws Boom
	if fail then throw Boom.bang
	return 1
end 'risky'

function nothing(fail bool) throws Boom
	if fail then throw Boom.bang
end 'nothing'

function take(consumes t Token, n Count)
	print("{n}\n")
	t.end()
end 'take'

test 'an inner loop fails the outer iteration'
	parallel i in 0 upto 2 'outer'
		let t = Token.make()
		parallel j in 0 upto 2 'inner'
			nothing(i == j)
		end 'inner'
		t.end()
	end 'outer'
end 'an inner loop fails the outer iteration'

test 'the header of an inner loop'
	parallel i in 0 upto 2 'outer'
		let t = Token.make()
		parallel j in 0 upto risky(i == 1) 'inner'
			print("{j}\n")
		end 'inner'
		t.end()
	end 'outer'
end 'the header of an inner loop'

test 'a failing call in a handler of the iteration'
	parallel i in 0 upto 2 'each'
		let t = Token.make()
		try nothing(i == 1) otherwise 'failed'
			nothing(true)
		end 'failed'
		t.end()
	end 'each'
end 'a failing call in a handler of the iteration'

test 'a throw in a handler of the iteration'
	parallel i in 0 upto 2 'each'
		let t = Token.make()
		try nothing(i == 1) otherwise throw Boom.bang
		t.end()
	end 'each'
end 'a throw in a handler of the iteration'

test 'a loop in a handler of the test'
	try nothing(true) otherwise 'failed'
		parallel i in 0 upto 2 'each'
			let t = Token.make()
			nothing(i == 1)
			t.end()
		end 'each'
	end 'failed'
end 'a loop in a handler of the test'

test 'a loop in a loop and a branch'
	var laps = 0 as Count
	while laps < 2 'laps'
		if laps == 1 'second'
			parallel i in 0 upto 2 'each'
				let t = Token.make()
				nothing(i == 1)
				t.end()
			end 'each'
		end 'second'
		laps = laps + 1
	end 'laps'
end 'a loop in a loop and a branch'

test 'a loop in a try block with no handler'
	try 'body'
		parallel i in 0 upto 2 'each'
			let t = Token.make()
			nothing(i == 1)
			t.end()
		end 'each'
	end 'body'
end 'a loop in a try block with no handler'

test 'a try block with no handler in a loop'
	parallel i in 0 upto 2 'each'
		let t = Token.make()
		try 'body'
			nothing(i == 1)
		end 'body'
		t.end()
	end 'each'
end 'a try block with no handler in a loop'

test 'a bare call after a closure'
	parallel i in 0 upto 2 'each'
		let t = Token.make()
		let f = function() gives try risky(true) otherwise 0
		print("{f()}\n")
		nothing(i == 1)
		t.end()
	end 'each'
end 'a bare call after a closure'

test 'a value in flight since before the loop'
	take(Token.make(), n: try risky(true) otherwise 'failed'
		parallel i in 0 upto 2 'each'
			try nothing(i == 1)
		end 'each'
		return
	end 'failed')
end 'a value in flight since before the loop'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:37:4: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:46:24: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:57:4: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:66:33: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:75:4: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:87:5: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:99:4: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:109:4: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:120:3: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-failure-ends-an-iteration-of-a-test-s-parallel-loop-wherever-it-stands.maxon:126:13: the 'return' at line 128 would drop this value before what takes it runs, but 'Token' cannot be dropped ('Token' has a destructor); compute what can fail first, into a variable
```

<!-- test: a-failure-in-a-test-s-parallel-loop-may-leave-what-the-test-began-before-it -->
An iteration that holds nothing may fail by a bare call, a `try` or a `throw`. A value, a promise and a drain begun
before the loop may be left, and so may the element an iteration is lent; the header of the loop and a test's own
failures are the test's. A bare call passes no error on, so its error may borrow what ends there.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)
typealias Ints = Array with Integer
typealias Walk = ArrayIterator with Integer
typealias Words = Array with String
typealias Tokens = Array with Token

enum Boom implements Error
	bang
end 'Boom'

union Bad implements Error
	plain
	held(w Walk)
end 'Bad'

type Token
	export var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

function risky(fail bool) returns Count throws Boom
	if fail then throw Boom.bang
	return 1
end 'risky'

function nothing(fail bool) throws Boom
	if fail then throw Boom.bang
end 'nothing'

function length(words Words) returns Count
	return words.count()
end 'length'

function walk(items Ints) returns Walk
	return try items.createIterator() otherwise panic("it")
end 'walk'

function check(items Ints, fail bool) returns Integer throws Bad
	if fail then throw Bad.held(walk(items))
	return 1
end 'check'

test 'an iteration that holds nothing'
	parallel i in 0 upto 4 'each'
		nothing(i == 1)
		try nothing(i == 2)
		if i == 3 then throw Boom.bang
		let t = Token.make()
		t.end()
		nothing(i == 1)
	end 'each'
end 'an iteration that holds nothing'

test 'a value, a promise and a drain from before the loop'
	let t = Token.make()
	var words = Words.create(0)
	words.push("lent")
	let pending = async length(words)
	var tokens = Tokens.create(0)
	tokens.push(Token.make())
	for held in tokens.drain() 'walk'
		parallel i in 0 upto 4 'each'
			nothing(i == 1)
			try nothing(i == 2)
			if i == 3 then throw Boom.bang
		end 'each'
		held.end()
	end 'walk'
	tokens.dropEmpty()
	print("{await pending}\n")
	t.end()
end 'a value, a promise and a drain from before the loop'

test 'the element an iteration is lent'
	var tokens = Tokens.create(0)
	tokens.push(Token.make())
	parallel held in tokens 'each'
		nothing(held.id == 1)
		try nothing(held.id == 2)
		if held.id == 3 then throw Boom.bang
	end 'each'
	for t in tokens.drain() 'walk'
		t.end()
	end 'walk'
	tokens.dropEmpty()
end 'the element an iteration is lent'

test 'a bare call after the loops'
	let t = Token.make()
	parallel i in 0 upto 2 'first'
		print("{i}\n")
	end 'first'
	parallel i in 0 upto 2 'second'
		parallel j in 0 upto 2 'inner'
			print("{i}{j}\n")
		end 'inner'
	end 'second'
	nothing(true)
	t.end()
end 'a bare call after the loops'

test 'the header of the loop'
	let t = Token.make()
	parallel i in 0 upto risky(true) 'each'
		print("{i}\n")
	end 'each'
	t.end()
end 'the header of the loop'

test 'a handled try in an iteration'
	parallel i in 0 upto 2 'each'
		let t = Token.make()
		try nothing(i == 1) otherwise ignore
		t.end()
	end 'each'
end 'a handled try in an iteration'

test 'a bare call whose error borrows'
	var outer = [7, 8] as Ints
	outer.push(9)
	parallel i in 0 upto 2 'each'
		var items = [7, 8] as Ints
		items.push(i)
		let n = check(items, fail: i == 1)
		let m = check(outer, fail: i == 1)
		print("{n} {m}\n")
	end 'each'
end 'a bare call whose error borrows'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-failure-in-a-test-s-parallel-loop-drops-no-error-that-holds-a-lock -->
An iteration drops the error it fails with, so a lock in that error would stay held, and the iterations below would wait
for it for good: a `throw` of it, a bare call that fails with it, and a send whose error gives the lock back.
```maxon
// --- file: suite.maxtest
typealias Order = int(0 to 1)

union StockError implements Error
	soldOut(lock FileLock)
	closed
end 'StockError'

function ledger() returns FilePath
	return try FilePath.from("ledger.lock") otherwise panic("a valid path")
end 'ledger'

function hold() returns FileLock
	return try FileLock.acquire(ledger(), kind: FileLockKind.exclusive) otherwise panic("lock")
end 'hold'

function reserve(order Order) throws StockError
	let lock = hold()
	if order == 1 then throw StockError.soldOut(lock)
	try lock.release() otherwise panic("release")
end 'reserve'

service Clerk has stopPolicy Drain
	var count as Count

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function file(mutates self, consumes lock FileLock)
		try lock.release() otherwise panic("release")
		self.count = 1
	end 'file'
end 'Clerk'

test 'a throw'
	parallel order in 0 upto 2 'orders'
		if order == 0 then sleep(50)
		let lock = hold()
		if order == 1 then throw StockError.soldOut(lock)
		try lock.release() otherwise panic("release")
	end 'orders'
end 'a throw'

test 'a bare call'
	parallel order in 0 upto 2 'orders'
		if order == 0 then sleep(50)
		reserve(order)
	end 'orders'
end 'a bare call'

test 'a send'
	let clerk = spawn Clerk.create()
	let desk = clerk.handle
	desk.requestStop()
	clerk.stop()
	parallel order in 0 upto 2 'orders'
		if order == 0 then sleep(50)
		desk.file(hold())
	end 'orders'
end 'a send'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-drops-no-error-that-holds-a-lock.maxon:38:2: an iteration of this parallel loop drops the error it fails with, but 'StockError' cannot be dropped ('StockError' holds 'FileLock' in the payload 'lock' of its case 'soldOut'; 'FileLock' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
error E3919: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-drops-no-error-that-holds-a-lock.maxon:47:2: an iteration of this parallel loop drops the error it fails with, but 'StockError' cannot be dropped ('StockError' holds 'FileLock' in the payload 'lock' of its case 'soldOut'; 'FileLock' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
error E3919: specs/test-uncaught-throw/error.a-failure-in-a-test-s-parallel-loop-drops-no-error-that-holds-a-lock.maxon:58:2: an iteration of this parallel loop drops the error it fails with, but 'Clerk.file.sendError' cannot be dropped ('Clerk.file.sendError' holds 'FileLock' in the payload 'lock' of its case 'serviceStopped'; 'FileLock' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
```

<!-- test: error.a-test-s-parallel-loop-drops-no-error-that-must-be-ended -->
Every way an iteration fails: a `try`, an `await`, a `try` block with no handler, a loop inside the loop, a `match
consumes` that throws the part, a handler that throws the error it names, and an error that holds a service's owner. A
`try` block around the loop that names no error drops it too, and is the one refused.
```maxon
// --- file: suite.maxtest
union Held implements Error
	plain
	held(t Token)
end 'Held'

union OwnerErr implements Error
	plain
	held(m Meter.owner)
end 'OwnerErr'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

union Box
	full(t Token)
	empty
end 'Box'

service Meter has stopPolicy Drain
	var count as Count

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function total() returns Count
		return self.count
	end 'total'
end 'Meter'

function fails(fail bool) throws Held
	if fail then throw Held.held(Token.make())
end 'fails'

function later(fail bool) returns Count throws Held
	Scheduler.yield()
	if fail then throw Held.held(Token.make())
	return 1
end 'later'

test 'a try'
	parallel i in 0 upto 2 'each'
		try fails(i == 1)
	end 'each'
end 'a try'

test 'an await'
	parallel i in 0 upto 2 'each'
		let pending = async later(i == 1)
		print("{await pending}\n")
	end 'each'
end 'an await'

test 'a try block with no handler'
	parallel i in 0 upto 2 'each'
		try 'body'
			fails(i == 1)
		end 'body'
	end 'each'
end 'a try block with no handler'

test 'a loop in a loop'
	parallel i in 0 upto 2 'outer'
		parallel j in 0 upto 2 'inner'
			fails(i == j)
		end 'inner'
	end 'outer'
end 'a loop in a loop'

test 'a match that throws the part'
	parallel i in 0 upto 2 'each'
		let box = Box.full(Token.make())
		match consumes box 'what'
			full(t) then throw Held.held(t)
			empty then print("{i}\n")
		end 'what'
	end 'each'
end 'a match that throws the part'

test 'a handler that throws the error it names'
	parallel i in 0 upto 2 'each'
		try fails(i == 1) otherwise (e) 'failed'
			throw e
		end 'failed'
	end 'each'
end 'a handler that throws the error it names'

test 'a service\'s owner'
	parallel i in 0 upto 2 'each'
		if i == 1 then throw OwnerErr.held(spawn Meter.create())
	end 'each'
end 'a service\'s owner'

test 'a try around the loop that names no error'
	try 'body'
		parallel i in 0 upto 2 'each'
			fails(i == 1)
		end 'each'
	end 'body' otherwise 'failed'
		print("failed\n")
	end 'failed'
end 'a try around the loop that names no error'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-test-s-parallel-loop-drops-no-error-that-must-be-ended.maxon:53:2: an iteration of this parallel loop drops the error it fails with, but 'Held' cannot be dropped ('Held' holds 'Token' in the payload 't' of its case 'held'; 'Token' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
error E3919: specs/test-uncaught-throw/error.a-test-s-parallel-loop-drops-no-error-that-must-be-ended.maxon:59:2: an iteration of this parallel loop drops the error it fails with, but 'Held' cannot be dropped ('Held' holds 'Token' in the payload 't' of its case 'held'; 'Token' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
error E3919: specs/test-uncaught-throw/error.a-test-s-parallel-loop-drops-no-error-that-must-be-ended.maxon:66:2: an iteration of this parallel loop drops the error it fails with, but 'Held' cannot be dropped ('Held' holds 'Token' in the payload 't' of its case 'held'; 'Token' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
error E3919: specs/test-uncaught-throw/error.a-test-s-parallel-loop-drops-no-error-that-must-be-ended.maxon:75:3: an iteration of this parallel loop drops the error it fails with, but 'Held' cannot be dropped ('Held' holds 'Token' in the payload 't' of its case 'held'; 'Token' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
error E3919: specs/test-uncaught-throw/error.a-test-s-parallel-loop-drops-no-error-that-must-be-ended.maxon:82:2: an iteration of this parallel loop drops the error it fails with, but 'Held' cannot be dropped ('Held' holds 'Token' in the payload 't' of its case 'held'; 'Token' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
error E3919: specs/test-uncaught-throw/error.a-test-s-parallel-loop-drops-no-error-that-must-be-ended.maxon:92:2: an iteration of this parallel loop drops the error it fails with, but 'Held' cannot be dropped ('Held' holds 'Token' in the payload 't' of its case 'held'; 'Token' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
error E3919: specs/test-uncaught-throw/error.a-test-s-parallel-loop-drops-no-error-that-must-be-ended.maxon:100:2: an iteration of this parallel loop drops the error it fails with, but 'OwnerErr' cannot be dropped ('OwnerErr' holds 'Meter.owner' in the payload 'm' of its case 'held'; 'Meter.owner' is the owner of a service, the one value that ends it): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
error E3919: specs/test-uncaught-throw/error.a-test-s-parallel-loop-drops-no-error-that-must-be-ended.maxon:106:2: this try drops the error it catches without naming it, but 'Held' cannot be dropped ('Held' holds 'Token' in the payload 't' of its case 'held'; 'Token' has a destructor): name it, 'otherwise (e)', and end what it holds, as 'match consumes e' with an arm that ends the value
```

<!-- test: error.a-test-s-parallel-loop-judges-the-error-it-drops-by-its-type -->
As in a function, the type decides whatever case is thrown: the iteration ended its lock and throws `closed`, which holds
nothing, and `StockError` cannot be dropped.
```maxon
// --- file: suite.maxtest
typealias Order = int(0 to 1)

union StockError implements Error
	soldOut(lock FileLock)
	closed
end 'StockError'

function ledger() returns FilePath
	return try FilePath.from("ledger.lock") otherwise panic("a valid path")
end 'ledger'

function hold() returns FileLock
	return try FileLock.acquire(ledger(), kind: FileLockKind.exclusive) otherwise panic("lock")
end 'hold'

test 'a case written after the lock is ended'
	parallel order in 0 upto 2 'orders'
		if order == 0 then sleep(50)
		let lock = hold()
		if order == 1 'sold'
			try lock.release() otherwise panic("release")
			throw StockError.closed
		end 'sold'
		try lock.release() otherwise panic("release")
	end 'orders'
end 'a case written after the lock is ended'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-test-s-parallel-loop-judges-the-error-it-drops-by-its-type.maxon:19:2: an iteration of this parallel loop drops the error it fails with, but 'StockError' cannot be dropped ('StockError' holds 'FileLock' in the payload 'lock' of its case 'soldOut'; 'FileLock' has a destructor): end it in the loop's body, with a handler of its own, or throw an error that can be dropped
```

<!-- test: an-iteration-of-a-test-s-parallel-loop-ends-what-its-error-would-hold -->
An iteration ends its lock before it fails, and fails with an error of a type that can be dropped, at once or from the
handler that ends the lock of the error it names. What began before the loop is the test's.
```maxon
// --- file: suite.maxtest
typealias Order = int(0 to 1)
typealias Words = Array with String
typealias Tokens = Array with Token

union StockError implements Error
	soldOut(lock FileLock)
	closed
end 'StockError'

union Refused implements Error
	soldOut(why String)
	closed
end 'Refused'

enum Boom implements Error
	bang
end 'Boom'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

service Meter has stopPolicy Drain
	var count as Count

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function total() returns Count
		return self.count
	end 'total'
end 'Meter'

service Clerk has stopPolicy Drain
	var count as Count

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function file(mutates self, consumes lock FileLock)
		try lock.release() otherwise panic("release")
		self.count = 1
	end 'file'
end 'Clerk'

function ledger() returns FilePath
	return try FilePath.from("ledger.lock") otherwise panic("a valid path")
end 'ledger'

function hold() returns FileLock
	return try FileLock.acquire(ledger(), kind: FileLockKind.exclusive) otherwise panic("lock")
end 'hold'

function reserve(order Order) throws StockError
	let lock = hold()
	if order == 1 then throw StockError.soldOut(lock)
	try lock.release() otherwise panic("release")
end 'reserve'

function nothing(fail bool) throws Boom
	if fail then throw Boom.bang
end 'nothing'

function slow(words Words) returns Count
	sleep(20)
	return words.count()
end 'slow'

test 'an error of its own after the lock is ended'
	parallel order in 0 upto 2 'orders'
		let lock = hold()
		if order == 1 'sold'
			try lock.release() otherwise panic("release")
			throw Refused.soldOut("order {order}")
		end 'sold'
		try lock.release() otherwise panic("release")
	end 'orders'
end 'an error of its own after the lock is ended'

test 'a handler that ends the lock of the error it names'
	parallel order in 0 upto 2 'orders'
		try reserve(order) otherwise (e) 'refused'
			match consumes e 'why'
				soldOut(lock) then try lock.release() otherwise panic("release")
				closed then print("closed\n")
			end 'why'
			throw Refused.closed
		end 'refused'
	end 'orders'
end 'a handler that ends the lock of the error it names'

test 'a handler that ends the lock a send gives back'
	let clerk = spawn Clerk.create()
	let desk = clerk.handle
	desk.requestStop()
	clerk.stop()
	parallel _ in 0 upto 2 'orders'
		try desk.file(hold()) otherwise (e) 'refused'
			match consumes e 'why'
				serviceStopped(lock) then try lock.release() otherwise panic("release")
				cancelled(lock) then try lock.release() otherwise panic("release")
			end 'why'
			throw Refused.closed
		end 'refused'
	end 'orders'
end 'a handler that ends the lock a send gives back'

test 'a token, a promise, an owner and a drain from before the loop'
	let t = Token.make()
	let words = ["a", "b"] as Words
	let pending = async slow(words)
	let meter = spawn Meter.create()
	var tokens = Tokens.create(0)
	tokens.push(Token.make())
	tokens.push(Token.make())
	for held in tokens.drain() 'walk'
		parallel i in 0 upto 64 'each'
			if i == 5 then try nothing(true)
			if i == 6 then nothing(true)
			if i == 7 then throw Boom.bang
			let own = Token.make()
			own.end()
			print("{await meter.total()}\n")
		end 'each'
		held.end()
	end 'walk'
	tokens.dropEmpty()
	meter.stop()
	print("{await pending}\n")
	t.end()
end 'a token, a promise, an owner and a drain from before the loop'

test 'a loop in a loop whose handler ends its token'
	let t = Token.make()
	parallel i in 0 upto 4 has workers 1 'outer'
		parallel j in 0 upto 4 'inner'
			let u = Token.make()
			try nothing(j == 1) otherwise (e) 'failed'
				u.end()
				throw e
			end 'failed'
			u.end()
		end 'inner'
		print("{i}\n")
	end 'outer'
	t.end()
end 'a loop in a loop whose handler ends its token'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-handler-around-a-parallel-loop-or-a-drain-in-a-test-judges-its-failures -->
A failure that leaves an iteration or a walk for a handler of the test is caught: a value the iteration holds, the elements
the walk has not reached and a value in flight are judged.
```maxon
// --- file: suite.maxtest
typealias Tokens = Array with Token

enum Boom implements Error
	bang
end 'Boom'

type Token
	var id as Count

	static function make() returns Self
		return Self{id: 1}
	end 'make'

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

function risky(fail bool) returns Count throws Boom
	if fail then throw Boom.bang
	return 1
end 'risky'

function nothing(fail bool) throws Boom
	if fail then throw Boom.bang
end 'nothing'

function take(consumes t Token, n Count) returns Count throws Boom
	t.end()
	return n
end 'take'

test 'A4 argument in flight, failure handled'
	let n = try take(Token.make(), n: try risky(true)) otherwise 0
	print("{n}\n")
end 'A4 argument in flight, failure handled'

test 'A9 parallel loop inside a handled try'
	try 'outer'
		parallel i in 0 upto 8 'each'
			let t = Token.make()
			try nothing(i == 3)
			t.end()
		end 'each'
	end 'outer' otherwise 'caught'
		print("caught\n")
	end 'caught'
end 'A9 parallel loop inside a handled try'

test 'B1 a drain inside a handled try'
	var tokens = Tokens.create(0)
	tokens.push(Token.make())
	try 'outer'
		for t in tokens.drain() 'each'
			t.end()
			try nothing(true)
		end 'each'
	end 'outer' otherwise 'caught'
		print("caught\n")
	end 'caught'
end 'B1 a drain inside a handled try'

test 'C a handled try in a parallel loop'
	parallel i in 0 upto 4 'each'
		try 'body'
			let t = Token.make()
			let n = risky(i == 1)
			t.end()
			print("{n}\n")
		end 'body' otherwise 'ig'
			print("ignored\n")
		end 'ig'
	end 'each'
end 'C a handled try in a parallel loop'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/test-uncaught-throw/error.a-handler-around-a-parallel-loop-or-a-drain-in-a-test-judges-its-failures.maxon:36:25: a failure at line 34 would drop this value before what takes it runs, but 'Token' cannot be dropped ('Token' has a destructor); compute what can fail first, into a variable
error E3919: specs/test-uncaught-throw/error.a-handler-around-a-parallel-loop-or-a-drain-in-a-test-judges-its-failures.maxon:44:8: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-handler-around-a-parallel-loop-or-a-drain-in-a-test-judges-its-failures.maxon:53:2: 'tokens' still holds its value when its scope ends, which drops it, but 'Array with Token' cannot be dropped ('Array with Token' holds 'Token' as its elements; 'Token' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
error E3919: specs/test-uncaught-throw/error.a-handler-around-a-parallel-loop-or-a-drain-in-a-test-judges-its-failures.maxon:58:8: a walk of 'tokens.drain()' that ends early, by a 'break', a 'return' or a failure, drops the elements it has not reached, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/test-uncaught-throw/error.a-handler-around-a-parallel-loop-or-a-drain-in-a-test-judges-its-failures.maxon:69:12: 't' still holds its value where this can fail, and a failure leaves its scope, which drops it, but 'Token' cannot be dropped ('Token' has a destructor); a 'Token' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: error.an-error-that-a-handler-in-a-test-names-borrows-nothing-that-has-ended -->
The handler reads the error once the locals of the `try` block have ended, so the borrow is refused as in any function.
```maxon
// --- file: suite.maxtest
typealias Integer = int(i64.min to i64.max)
typealias Ints = Array with Integer
typealias Walk = ArrayIterator with Integer

union Bad implements Error
	plain
	held(w Walk)
end 'Bad'

function numbers() returns Ints
	return [7, 8]
end 'numbers'

function walk(items Ints) returns Walk
	return try items.createIterator() otherwise panic("it")
end 'walk'

test 'a borrow in a handled try'
	try 'body'
		let items = numbers()
		if items.count() == 2 then throw Bad.held(walk(items))
	end 'body' otherwise (e) 'failed'
		match e 'error'
			plain then print("plain\n")
			held(w) then print("{w.current()}\n")
		end 'error'
	end 'failed'
end 'a borrow in a handled try'

// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/test-uncaught-throw/error.an-error-that-a-handler-in-a-test-names-borrows-nothing-that-has-ended.maxon:23:40: the thrown error borrows 'items', which ends before the handler that names the error runs; declare what it borrows before the 'try', handle the failure inside the scope of 'items', or leave the error unnamed where the handler does not read it
```
