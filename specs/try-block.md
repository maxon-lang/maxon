---
feature: try-block
status: experimental
keywords: [try, otherwise, block, error, match]
category: error-handling
---

# Try Block (Multi-Call Error Handling)

## Documentation

The `try { } otherwise (e) { match e { } }` block construct lets you wrap a sequence of statements containing several throwing operations under a single error handler. Within the `try` block, a call to a throwing function, a call to a throwing interface method and an `await` of a throwing promise do **not** require the `try` keyword; the parser implicitly routes their errors to the shared `otherwise` clause.

The `otherwise (e)` clause receives the one error type that every throwing operation in the block fails with. It must contain a `match` on `e` somewhere in its body; the match arms name the cases of that error directly, with no qualification, and must cover every case. A block whose operations fail with two different error types is refused (`E3991`) when its handler names the error with `(e)`, since `e` has one type: handle one of the calls on its own with `try f() otherwise ...`, pass its error on with `let v = try f()`, or leave `(e)` out, since a block whose handler names no error takes every error.

```maxon
try 'reading'
    let raw = readFile("config.json")
    let port = parsePort(raw)
    print(port)
end 'reading'
otherwise (e) 'handler'
    match e 'kind'
        notFound         then print("missing")
        permissionDenied then print("perm")
    end 'kind'
end 'handler'
```

Inside the block, an explicit `try expr otherwise ...` form still works — its error is consumed by its own `otherwise` and does not reach the block's handler. An explicit `try` covers every throwing operation of its expression, a throwing argument, operand, chain receiver or range bound inside it included, and those operations must fail with one error type.

Blocks nest, and a throwing operation routes to the innermost block around it. Inside a `test` body, the test's implied handler (`specs/test-uncaught-throw.md`) takes only what no enclosing block catches.

## Tests

<!-- test: try-block.single-enum-success-path -->
Single error type, all calls succeed; otherwise body is not entered.
```maxon
typealias Score = int(0 to 100)

enum MyError implements Error
	failed
end 'MyError'

function maybeFail(x bool) returns Score throws MyError
	if x 'check'
		throw MyError.failed
	end 'check'
	return 7
end 'maybeFail'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = maybeFail(false)
		let b = maybeFail(false)
		sum = try a + b otherwise panic("out of range")
	end 'work' otherwise (e) 'h'
		match e 'k'
			failed then sum = 99
		end 'k'
	end 'h'
	return sum
end 'main'
```
```exitcode
14
```

<!-- test: try-block.single-enum-error-path -->
Single error type, second call throws; otherwise body fires.
```maxon
typealias Score = int(0 to 100)

enum MyError implements Error
	failed
end 'MyError'

function maybeFail(x bool) returns Score throws MyError
	if x 'check'
		throw MyError.failed
	end 'check'
	return 7
end 'maybeFail'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = maybeFail(false)
		let b = maybeFail(true)
		sum = try a + b otherwise panic("out of range")
	end 'work' otherwise (e) 'h'
		match e 'k'
			failed then sum = 42
		end 'k'
	end 'h'
	return sum
end 'main'
```
```exitcode
42
```

<!-- test: try-block.a-block-over-two-error-types-is-refused -->
Two distinct error types in one block whose handler names the error, `otherwise (e)`: the block is refused whichever
call would throw, since `e` has the one type its calls fail with. Each call is handled on its own with
`try f() otherwise ...`, or its error is passed on with `let v = try f()` and handled on the value, or `(e)` is left out.
```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	kaboom
end 'ErrA'

enum ErrB implements Error
	splat
end 'ErrB'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.kaboom
	end 'c'
	return 5
end 'callA'

function callB(x bool) returns Score throws ErrB
	if x 'c'
		throw ErrB.splat
	end 'c'
	return 6
end 'callB'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(true)
		let b = callB(false)
		sum = a + b
	end 'work' otherwise (e) 'h'
		match e 'k'
			kaboom then sum = 11
			splat then sum = 22
		end 'k'
	end 'h'
	return sum
end 'main'
```
```maxoncstderr
error E3991: specs/try-block/try-block.a-block-over-two-error-types-is-refused.maxon:30:11: 'callA(true)' fails with 'ErrA' and 'callB(false)' fails with 'ErrB', but a 'try' handles one error type: give 'callA(true)' a 'try' of its own, with its own 'otherwise', or drop '(e)', since a 'try' block whose handler names no error takes every error
```

<!-- test: try-block.a-name-less-handler-takes-the-second-of-two-error-types -->
A handler that names no error takes every error, so a block over two error types is legal with one: the second call
throws and the handler runs.
```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	kaboom
end 'ErrA'

enum ErrB implements Error
	splat
end 'ErrB'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.kaboom
	end 'c'
	return 5
end 'callA'

function callB(x bool) returns Score throws ErrB
	if x 'c'
		throw ErrB.splat
	end 'c'
	return 6
end 'callB'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(false)
		let b = callB(true)
		sum = a + b
	end 'work' otherwise 'h'
		sum = 22
	end 'h'
	return sum
end 'main'
```
```exitcode
22
```

<!-- test: try-block.a-name-less-handler-is-skipped-when-neither-of-two-error-types-throws -->
The same block when no call throws: the handler does not run and the body's sum is the result.
```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	kaboom
end 'ErrA'

enum ErrB implements Error
	splat
end 'ErrB'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.kaboom
	end 'c'
	return 5
end 'callA'

function callB(x bool) returns Score throws ErrB
	if x 'c'
		throw ErrB.splat
	end 'c'
	return 6
end 'callB'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(false)
		let b = callB(false)
		sum = a + b
	end 'work' otherwise 'h'
		sum = 99
	end 'h'
	return sum
end 'main'
```
```exitcode
11
```

<!-- test: try-block.a-name-less-handler-takes-a-boxed-union-error-of-two-error-types -->
The first of two error types is a union with a payload: its throw is boxed, and the name-less handler that takes it
releases the box. Nothing leaks.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(code Score)
end 'ErrA'

enum ErrB implements Error
	splat
end 'ErrB'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad(50)
	end 'c'
	return 5
end 'callA'

function callB(x bool) returns Score throws ErrB
	if x 'c'
		throw ErrB.splat
	end 'c'
	return 6
end 'callB'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(true)
		let b = callB(false)
		sum = a + b
	end 'work' otherwise 'h'
		sum = 50
	end 'h'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
50
```

<!-- test: try-block.a-name-less-handler-takes-the-enum-error-beside-a-union-error -->
The enum sibling of the same two error types throws, not the union with the payload: the handler runs and no box
exists to release.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(code Score)
end 'ErrA'

enum ErrB implements Error
	splat
end 'ErrB'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad(50)
	end 'c'
	return 5
end 'callA'

function callB(x bool) returns Score throws ErrB
	if x 'c'
		throw ErrB.splat
	end 'c'
	return 6
end 'callB'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(false)
		let b = callB(true)
		sum = a + b
	end 'work' otherwise 'h'
		sum = 99
	end 'h'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: try-block.a-name-less-handler-is-skipped-when-neither-of-a-union-and-an-enum-error-throws -->
No call throws: the handler is skipped and the block constructs nothing it has to release.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(code Score)
end 'ErrA'

enum ErrB implements Error
	splat
end 'ErrB'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad(50)
	end 'c'
	return 5
end 'callA'

function callB(x bool) returns Score throws ErrB
	if x 'c'
		throw ErrB.splat
	end 'c'
	return 6
end 'callB'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(false)
		let b = callB(false)
		sum = a + b
	end 'work' otherwise 'h'
		sum = 99
	end 'h'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: error.try-block-no-throws -->
A try block with no throwing calls is a compile error.
```maxon
function main() returns ExitCode
	try 'work'
		print("hi")
	end 'work' otherwise (e) 'h'
		match e 'k'
			default panic("unreachable")
		end 'k'
	end 'h'
	return 0
end 'main'
```
```maxoncstderr
error E3944: <fragment>:3:2: nothing in this 'try' block can fail, so its handler never runs; remove the 'try' and the 'end' around the body, and the handler
```

<!-- test: error.try-block-no-match -->
The otherwise body must match on the binding.
```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	kaboom
end 'ErrA'

function callA() returns Score throws ErrA
	throw ErrA.kaboom
end 'callA'

function main() returns ExitCode
	var x = 0 as Score
	try 'work'
		let a = callA()
		x = a
	end 'work' otherwise (e) 'h'
		print("oops")
	end 'h'
	return x
end 'main'
```
```maxoncstderr
error E3084: specs/try-block/error.try-block-no-match.maxon:14:2: otherwise block must contain a match on the error binding 'e'
```

<!-- test: error.try-block-non-exhaustive-handler-match -->
A handler's `match` on the block's error that does not name every case is refused, with the list of the cases it misses.
```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	kaboom
	bang
end 'ErrA'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.kaboom
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var x = 0 as Score
	try 'work'
		let a = callA(false)
		x = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			kaboom then x = 1
		end 'k'
	end 'h'
	return x
end 'main'
```
```maxoncstderr
error E2026: <fragment>:24:3: match on enum 'ErrA' is not exhaustive, missing: bang
```

<!-- test: error.try-block-default-plain-handler-match -->
A plain `default then ...` arm in the match of a block's error is refused. Adding a case to the error must surface as a compile error so handlers stay honest; only `default throws` and `default panic` opt out.
```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	kaboom
end 'ErrA'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.kaboom
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var x = 0 as Score
	try 'work'
		let a = callA(false)
		x = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			default then x = 1
		end 'k'
	end 'h'
	return x
end 'main'
```
```maxoncstderr
error E2046: <fragment>:22:4: on an enum or union, 'default' is 'default throws ...' or 'default panic(...)'
```

<!-- test: try-block.array-get-success -->
Bare `Array.get` calls inside a try block route to the shared handler — happy path.
```maxon
typealias Score = int(0 to 100)

typealias ScoreArray = Array with Score

function main() returns ExitCode
	var arr = ScoreArray.create(0)
	arr.push(7)
	arr.push(11)
	var sum = 0 as Score
	let a = arr.get(0)
	let b = arr.get(1)
	sum = try a + b otherwise panic("out of range")
	return sum
end 'main'
```
```exitcode
18
```

<!-- test: try-block.single-enum-assoc-value -->
A try block whose only throwing-error enum has associated values: the binding `e` is
the typed enum, and pattern bindings extract the payload via the legacy single-enum
match path.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(code Score)
end 'ErrA'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad(50)
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(true)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad(code) then sum = code
		end 'k'
	end 'h'
	return try sum as ExitCode otherwise panic("sum is not an exit code")
end 'main'
```
```exitcode
50
```

<!-- test: try-block.union-assoc-default -->
A `default panic` arm in a handler over an error with a payload case: the handler names none of the cases, the payload case throws, and the default fires. The error is released before the panic: no leak, no underflow.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(code Score)
end 'ErrA'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad(50)
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(true)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			default panic("unhandled error variant")
		end 'k'
	end 'h'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stderr
panic at try-block.union-assoc-default.test:22: unhandled error variant
Stack trace:
  in export::main
```

<!-- test: try-block.union-assoc-discard-bindings -->
A payload case matched without payload bindings (the case name alone). The error is still released.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(code Score)
end 'ErrA'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad(50)
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(true)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad then sum = 77
		end 'k'
	end 'h'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
77
```

<!-- test: try-block.union-assoc-multiple-payloads -->
A payload case of the handler's error carrying TWO payloads. Both bindings extract correctly.
```maxon
typealias Score = int(0 to 1000)

typealias Msg = int(0 to 100)

union ErrA implements Error
	bad(code Score, msg Msg)
end 'ErrA'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad(50, msg: 7)
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(true)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad(code, msg) then sum = try code + (msg as Score) otherwise panic("out of range")
		end 'k'
	end 'h'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
57
```

<!-- test: try-block.union-assoc-mixed-bindings -->
A payload case matched with its binding and another payload case matched bare, in one match. The case matched bare still releases its error.
```maxon
typealias Score = int(0 to 1000)

typealias Sel = int(0 to 2)

union ErrA implements Error
	bad(code Score)
	worse(level Score)
end 'ErrA'

function callA(x Sel) returns Score throws ErrA
	if x == 1 'c1'
		throw ErrA.bad(50)
	end 'c1'
	if x == 2 'c2'
		throw ErrA.worse(200)
	end 'c2'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(2)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad(code) then sum = code
			worse then sum = 120
		end 'k'
	end 'h'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
120
```

<!-- test: error.try-block-union-assoc-wrong-binding-count -->
A pattern that binds a different number of values than the payload case carries is refused with E3035.
```maxon
typealias Score = int(0 to 1000)

typealias Msg = int(0 to 100)

union ErrA implements Error
	bad(code Score, msg Msg)
end 'ErrA'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.bad(50, msg: 1)
	end 'c'
	return 5
end 'callA'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = callA(false)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad(code) then sum = code
		end 'k'
	end 'h'
	return sum
end 'main'
```
```maxoncstderr
error E3035: <fragment>:24:4: wrong binding count: 'bad' expects 2 associated value(s), got 1
```

<!-- test: try-block.array-many-ops -->
A try block wrapping several Array operations — the typical "I know none of these
can fail" use case the construct was designed for. Uses a narrow ranged element
type (int(0..100), one byte per element) to also exercise width-correct
load/store.
```maxon
typealias Score = int(0 to 100)

typealias ScoreArray = Array with Score

function main() returns ExitCode
	var arr = ScoreArray.create(0)
	arr.push(0)
	arr.push(0)
	arr.push(0)
	var sum = 0 as Score
	arr.set(0, value: 10)
	arr.set(1, value: 20)
	arr.set(2, value: 30)
	let a = arr.get(0)
	let b = arr.get(1)
	let c = arr.get(2)
	sum = try a + b + c otherwise panic("out of range")
	return sum
end 'main'
```
```exitcode
60
```

<!-- test: try-block.array-narrow-signed -->
Signed narrow element types (int(-50..50), stored as i8) round-trip negative
values correctly through Array.get — the load must sign-extend, not zero-extend.
```maxon
typealias Signed = int(-50 to 50)

typealias SignedArray = Array with Signed

function main() returns ExitCode
	var arr = SignedArray.create(0)
	arr.push(-7)
	arr.push(11)
	arr.push(-25)
	var sum = 100 as FullRangeInt
	let a = arr.get(0)
	let b = arr.get(1)
	let c = arr.get(2)
	sum = sum + a as FullRangeInt + b as FullRangeInt + c as FullRangeInt
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
79
```

<!-- test: try-block.array-get-out-of-bounds -->
Bare `Array.get` triggers the shared otherwise handler on out-of-bounds.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(7)
	arr.push(11)
	var sum = 0 as Integer
	try 'work'
		let a = arr.get(0)
		let b = arr.get(99)
		sum = try a + b otherwise panic("out of range")
	end 'work' otherwise (e) 'h'
		match e 'k'
			indexOutOfBounds then sum = 42
			emptySlot then sum = 99
		end 'k'
	end 'h'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: try-block.nested -->
A try block nested inside another try block: the inner block absorbs its own throws,
the outer block sees only what its own bare calls throw.
```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	kaboom
end 'ErrA'

enum ErrB implements Error
	splat
end 'ErrB'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.kaboom
	end 'c'
	return 5
end 'callA'

function callB(x bool) returns Score throws ErrB
	if x 'c'
		throw ErrB.splat
	end 'c'
	return 6
end 'callB'

function main() returns ExitCode
	var sum = 0 as Score
	try 'outer'
		try 'inner'
			let a = callA(true)
			sum = sum + a
		end 'inner' otherwise (ie) 'ih'
			match ie 'ik'
				kaboom then sum = sum + 1
			end 'ik'
		end 'ih'
		let b = callB(true)
		sum = try sum + b otherwise panic("out of range")
	end 'outer' otherwise (e) 'h'
		match e 'k'
			splat then sum = try sum + 40 otherwise panic("out of range")
		end 'k'
	end 'h'
	return sum
end 'main'
```
```exitcode
41
```

<!-- test: try-block.explicit-try-otherwise-shadows -->
Inside a try block, an explicit `try expr otherwise ...` consumes its own call's error.
```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	kaboom
end 'ErrA'

enum ErrB implements Error
	splat
end 'ErrB'

function callA(x bool) returns Score throws ErrA
	if x 'c'
		throw ErrA.kaboom
	end 'c'
	return 5
end 'callA'

function callB(x bool) returns Score throws ErrB
	if x 'c'
		throw ErrB.splat
	end 'c'
	return 6
end 'callB'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let a = try callA(true) otherwise 0
		let b = callB(false)
		sum = try a + b otherwise panic("out of range")
	end 'work' otherwise (e) 'h'
		match e 'k'
			splat then sum = 99
		end 'k'
	end 'h'
	return sum
end 'main'
```
```exitcode
6
```

<!-- test: try-block.bare-throw-routed -->
A bare `throw Enum.case` statement inside the try body must route to the enclosing
`otherwise` handler — not escape to the function exit. Covers both paths: a direct
`throw` statement, and a `default throws` arm in a `match` inside the body.
```maxon
typealias Count = int(0 to 1000)

enum Kind
	alpha
	beta
	gamma
end 'Kind'

enum MyError implements Error
	fooErr
	barErr
end 'MyError'

function dispatch(k Kind) returns Count throws MyError
	var result = 0 as Count
	try 'd'
		match k 'm'
			alpha then result = 1
			beta then throw MyError.barErr
			default throws MyError.fooErr
		end 'm'
	end 'd' otherwise (e) 'h'
		match e 'he'
			fooErr then result = 40
			barErr then result = 80
		end 'he'
	end 'h'
	if result == 0 'unset'
		throw MyError.fooErr
	end 'unset'
	return result
end 'dispatch'

function main() returns ExitCode
	let a = try dispatch(Kind.alpha) otherwise panic("alpha escaped")
	let b = try dispatch(Kind.beta) otherwise panic("beta escaped")
	let c = try dispatch(Kind.gamma) otherwise panic("gamma escaped")
	return try (a + b + c) as ExitCode otherwise panic("a + b + c is not an exit code")
end 'main'
```
```exitcode
121
```

<!-- test: try-block.managed-var-success-path -->
A `var` of a managed (heap-allocated) type declared inside a try block body, bound
from a bare throwing call, drops its allocation exactly once at the body's success-path
tail: the routed call's result is owned by the binding, so it is neither leaked nor
released a second time.
```maxon
typealias Score = int(-1000 to 1000)

typealias Inner = Array with Score

enum BuildError implements Error
	refused
end 'BuildError'

function build(fail bool) returns Inner throws BuildError
	if fail 'no'
		throw BuildError.refused
	end 'no'
	return Inner.create(0)
end 'build'

function main() returns ExitCode
	var seen = 0 as Score
	try 'work'
		var inner = build(false)
		inner.push(7)
		seen = inner.get(0)
	end 'work' otherwise (e) 'h'
		match e 'k'
			refused then panic("refused")
		end 'k'
	end 'h'
	return try seen as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: try-block.managed-var-in-nested-if -->
When an inner construct (here, an `if` block) sits inside a try block and declares a
`var` of a managed type via a bare throwing call, the inner construct's scope end
releases the routed call's result exactly once — the scope that owns it is the
innermost construct, not the try block itself.
```maxon
typealias Score = int(-1000 to 1000)

typealias Inner = Array with Score

enum BuildError implements Error
	refused
end 'BuildError'

function build(fail bool) returns Inner throws BuildError
	if fail 'no'
		throw BuildError.refused
	end 'no'
	return Inner.create(0)
end 'build'

function main() returns ExitCode
	var seen = 0 as Score
	try 'wrap'
		if true 'gate'
			var inner = build(false)
			inner.push(7)
			seen = inner.get(0)
		end 'gate'
	end 'wrap' otherwise (e) 'h'
		match e 'k'
			refused then panic("refused")
		end 'k'
	end 'h'
	return try seen as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: try-block.inline-managed-arg-throws -->
A bare throwing call inside a try-block whose argument is an
inline allocation (`workFunc(IntArray.create(0))`) releases the
argument's allocation when the call throws. The argument is owned by
the calling statement, so a routed error edge that branched to the shared
error block without dropping it would leak the IntArray and its backing
__ManagedMemory on every error-path throw.
```maxon
typealias Idx = int(0 to u64.max)

typealias IntArray = Array with Idx

enum MyError implements Error
	failed
end 'MyError'

function workFunc(mutates arr IntArray) throws MyError
	if arr.count() == 0 'empty'
		throw MyError.failed
	end 'empty'
	arr.push(1)
end 'workFunc'

function main() returns ExitCode
	var sum = 0 as Idx
	try 'work'
		var array = IntArray.create(0)
		workFunc(array)
	end 'work' otherwise (e) 'h'
		match e 'k'
			failed then sum = 42
		end 'k'
	end 'h'
	return sum as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: try-block.bare-throw-in-nested-if -->
A bare `throw` routed to the block handler from inside a NESTED construct
(`if`/`while`/`match`) within the try body. The throw routes to the shared
error block from the nested block, not from the body's entry block, so the
edge is built from whichever block the throw sits in. Flat bodies (no nested
construct) cannot reach this shape.
```maxon
enum MyError implements Error
	failed
end 'MyError'

function main() returns ExitCode
	var sum = 0 as FullRangeInt
	try 'work'
		if true 'gate'
			throw MyError.failed
		end 'gate'
	end 'work' otherwise (e) 'h'
		match e 'k'
			failed then sum = 5
		end 'k'
	end 'h'
	return sum as ExitCode
end 'main'
```
```exitcode
5
```

<!-- test: try-block.routed-union-result-is-released -->
### A routed call returning an associated-value union releases its result

A bare throwing call inside a `try` block receives the callee's *transferred* reference to its
success value on the ok edge. That reference is owned, and it is released at scope end exactly as
the single-statement `try` forms release theirs — an associated-value union included.

This test is that shape and nothing more: the success path leaks a `Shape` if the routed
result's reference is never released, and the leak checker fails the run with exit 101. Both
paths are walked because on the error path the result was never written, and releasing it
there would fault.

```maxon
typealias Num = int(0 to 1000)

union Shape
	circle(r Num)
	square(s Num)
end 'Shape'

union ShapeError
	tooBig(limit Num)
end 'ShapeError'

function makeShape(r Num) returns Shape throws ShapeError
	if r > 500 'tooBig'
		throw ShapeError.tooBig(500)
	end 'tooBig'
	return Shape.circle(r)
end 'makeShape'

function classify(r Num) returns Num
	var out = 0 as Num
	// The success path must FALL OUT of the try block rather than return from inside it.
	// An early return runs the function-exit cleanup, which released the routed temp anyway;
	// only falling through reaches the try block's own inner scope-end, which is the one that
	// dropped it.
	try 'blk'
		let s = makeShape(r)
		match s 'm'
			circle(v) then out = v
			square(v) then out = 0
		end 'm'
	end 'blk' otherwise (e) 'h'
		match e 'k'
			tooBig(limit) then out = try limit - 499 otherwise panic("out of range")
		end 'k'
	end 'h'
	return out
end 'classify'

function main() returns ExitCode
	var total = 0 as Num
	total = total + classify(3)
	total = try total + classify(4) otherwise panic("out of range")
	total = try total + classify(900) otherwise panic("out of range")
	return try total as ExitCode otherwise panic("total is not an exit code")
end 'main'
```
```exitcode
8
```


<!-- test: error.mismatched-try-end-label -->
A label written after `end` must repeat the `try` block's opening label.
```maxon
enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns ExitCode throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	var result = 0 as ExitCode
	try 'work'
		result = mayFail()
	end 'job' otherwise (e) 'handler'
		match e 'kind'
			failed then result = 7
		end 'kind'
	end 'handler'
	return result
end 'main'
```
```maxoncstderr
error E2008: <fragment>:14:2: Mismatched end label: expected 'work', got 'job'
```

<!-- test: try-block.or-arm-joins-cases-of-a-boxed-error -->
An arm of a handler's `match` joins cases with `or`, a case that carries a payload beside one that does not. `ErrA`
is a union, so its error arrives as a box: the arm naming `bad` beside `splat` cannot keep it, and releases it on the
path where `bad` is the error in flight — a leak exits 101, a double release faults.
```maxon
typealias Score = int(0 to 1000)

typealias Which = int(0 to 4)

union ErrA implements Error
	bad(code Score)
	worse
	splat
	crash
end 'ErrA'

function callA(which Which) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad(50)
	end 'bad'
	if which == 2 'splat'
		throw ErrA.splat
	end 'splat'
	if which == 3 'worse'
		throw ErrA.worse
	end 'worse'
	if which == 4 'crash'
		throw ErrA.crash
	end 'crash'
	return 5
end 'callA'

function classify(which Which) returns Score
	var sum = 0 as Score
	try 'work'
		let a = callA(which)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad or
			splat then sum = 100
			worse or
			crash then sum = 200
		end 'k'
	end 'h'
	return sum
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	print("{classify(3)}\n")
	print("{classify(4)}\n")
	print("{classify(0)}\n")
	return 0
end 'main'
```
```stdout
100
100
200
200
5
```
```exitcode
0
```

<!-- test: error.try-block-or-arm-reads-a-payload-one-alternative-lacks -->
An arm that joins cases of the error with `or` is held to the ordinary `or`-arm rule: `worse` binds nothing at slot 0, so on its path the body would read a `code` no pattern bound, and the arm is refused.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(code Score)
	worse
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad(50)
	end 'bad'
	if which == 2 'worse'
		throw ErrA.worse
	end 'worse'
	return 5
end 'callA'

function classify(which Score) returns Score
	var sum = 0 as Score
	try 'work'
		let a = callA(which)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad(code) or
			worse then sum = code + 1
		end 'k'
	end 'h'
	return sum
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3129: <fragment>:26:4: an arm that binds a payload covers exactly one case, since on another case's path it would read a value no pattern bound; give each case an arm of its own
```


<!-- test: try-block.split-arms-of-a-union-bind-their-payload -->
Alternatives that disagree about a payload take an arm each, and the arm that names `bad` binds its `code`.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(code Score)
	worse
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad(50)
	end 'bad'
	if which == 2 'worse'
		throw ErrA.worse
	end 'worse'
	return 5
end 'callA'

function classify(which Score) returns Score
	var sum = 0 as Score
	try 'work'
		let a = callA(which)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad(code) then sum = try code + 1 otherwise panic("out of range")
			worse then sum = 1
		end 'k'
	end 'h'
	return sum
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
51
1
```

<!-- test: try-block.fallthrough-between-arms-of-a-boxed-error -->
`and fallthrough` between arms of a handler's `match` over a boxed error (a `union` with a payload case) releases the
error exactly once on every path: out of the arm that named the payload case into an arm naming several cases or into
a `default throws`, and from an arm of a case without a payload into the arm that names the payload case. A leak exits
101; a double release, or a release of a plain case's ordinal as though it were a box, faults.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(code Score)
	worse
	splat
	crash
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad(50)
	end 'bad'
	if which == 2 'worse'
		throw ErrA.worse
	end 'worse'
	if which == 3 'splat'
		throw ErrA.splat
	end 'splat'
	if which == 4 'crash'
		throw ErrA.crash
	end 'crash'
	return 5
end 'callA'

function intoSeveral(which Score) returns Score
	var sum = 0 as Score
	try 'work'
		let a = callA(which)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad then sum = 1 and fallthrough
			worse or
			splat then sum = sum + 10
			crash then sum = 500
		end 'k'
	end 'h'
	return sum
end 'intoSeveral'

function intoBoxedArm(which Score) returns Score
	var sum = 0 as Score
	try 'work'
		let a = callA(which)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			splat then sum = 3 and fallthrough
			bad then sum = sum + 30
			worse or
			crash then sum = 700
		end 'k'
	end 'h'
	return sum
end 'intoBoxedArm'

enum Gave implements Error
	up
end 'Gave'

function intoDefault(which Score) returns Score throws Gave
	var sum = 0 as Score
	try 'work'
		let a = callA(which)
		sum = a
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad then sum = 4 and fallthrough
			default throws Gave.up
		end 'k'
	end 'h'
	return sum
end 'intoDefault'

function main() returns ExitCode
	print("{intoSeveral(1)}\n")
	print("{intoSeveral(2)}\n")
	print("{intoSeveral(3)}\n")
	print("{intoBoxedArm(3)}\n")
	print("{intoBoxedArm(1)}\n")
	print("{try intoDefault(1) otherwise 99}\n")
	print("{try intoDefault(2) otherwise 98}\n")
	print("{try intoDefault(4) otherwise 97}\n")
	print("{try intoDefault(0) otherwise 96}\n")
	return 0
end 'main'
```
```stdout
11
10
10
33
30
99
98
97
5
```
```exitcode
0
```

<!-- test: try-block.a-boxed-error-matched-again-inside-an-or-arm -->
A `match e` inside an arm of the `match e` that already ran is a second match on the boxed error the handler owns. The
arm naming several cases is entered with the error still held, so the inner match reads it and the error is released
once.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
	worse
	splat
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	if which == 2 'worse'
		throw ErrA.worse
	end 'worse'
	if which == 3 'splat'
		throw ErrA.splat
	end 'splat'
	return 5
end 'callA'

function classify(which Score) returns String
	var said = "none"
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad or
			splat then said = match e 'inner'
				bad(msg) gives msg.clone()
				worse or
				splat gives "other"
			end 'inner'
			worse then said = "worse"
		end 'k'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	print("{classify(3)}\n")
	print("{classify(0)}\n")
	return 0
end 'main'
```
```stdout
bad 1
worse
other
sum 5
```
```exitcode
0
```

<!-- test: try-block.a-boxed-error-matched-again-inside-its-arm -->
A second `match e` inside the arm that names a boxed case is a match on the error the arm still holds: the inner match
reads the payload and the error is released once.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
	worse
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	if which == 2 'worse'
		throw ErrA.worse
	end 'worse'
	return 5
end 'callA'

function classify(which Score) returns String
	var said = "none"
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad then said = match e 'inner'
				bad(msg) gives "{msg}!"
				default panic("not bad")
			end 'inner'
			worse then said = "other"
		end 'k'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	print("{classify(0)}\n")
	return 0
end 'main'
```
```stdout
bad 1!
other
sum 5
```
```exitcode
0
```

<!-- test: try-block.fallthrough-chain-through-a-boxed-errors-payload-arm -->
A chain of `and fallthrough` arms over a boxed error, starting at an arm that moves a payload `String` out, releases
the error once on every path, and each later arm's own dispatch edge releases its own.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
	worse(note String)
	splat
	crash
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	if which == 2 'worse'
		throw ErrA.worse("worse {which}")
	end 'worse'
	if which == 3 'splat'
		throw ErrA.splat
	end 'splat'
	if which == 4 'crash'
		throw ErrA.crash
	end 'crash'
	return 5
end 'callA'

function classify(which Score) returns String
	var said = ""
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		match e 'k'
			bad(msg) then said = msg.clone() and fallthrough
			splat then said = "{said}+splat" and fallthrough
			worse then said = "{said}+worse"
			crash then said = "crash"
		end 'k'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	print("{classify(3)}\n")
	print("{classify(4)}\n")
	print("{classify(0)}\n")
	return 0
end 'main'
```
```stdout
bad 1+splat+worse
+worse
+splat+worse
crash
sum 5
```
```exitcode
0
```

<!-- test: try-block.a-boxed-error-matched-twice-in-sequence -->
Two `match e` statements in sequence match the boxed error the handler owns twice on one path. The first reads the payload, the second matches the same error again, and the error is released once.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function classify(which Score) returns String
	var said = ""
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		match e 'first'
			bad(msg) then said = msg.clone()
		end 'first'
		match e 'second'
			bad(msg) then said = "{said}/{msg}"
		end 'second'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bad 1/bad 1
sum 5
```

<!-- test: try-block.a-boxed-error-matched-on-one-path-only -->
A boxed error matched on only one path through its handler is released at the end of the handler on the other path.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 or which == 2 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function classify(which Score) returns String
	var said = "quiet"
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		if which == 1 'loud'
			match e 'k'
				bad(msg) then said = msg.clone()
			end 'k'
		end 'loud'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bad 1
quiet
```

<!-- test: try-block.a-boxed-error-matched-inside-a-loop -->
A `match e` inside a loop the handler opened runs once per iteration, on the error the handler still owns, and the error is released once when the handler ends.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function classify(which Score, tries Score) returns String
	var said = ""
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		for _ in 0 upto tries 'again'
			match e 'k'
				bad(msg) then said = "{said}{msg};"
			end 'k'
		end 'again'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1, tries: 2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bad 1;bad 1;
```

<!-- test: try-block.a-boxed-error-returned-past-before-its-match -->
A `return` that leaves the handler before its `match e` releases the boxed error in flight.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function classify(which Score, quiet bool) returns String
	var said = ""
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		if quiet 'early'
			return "quiet"
		end 'early'
		match e 'k'
			bad(msg) then said = msg.clone()
		end 'k'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1, quiet: true)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
quiet
```

<!-- test: try-block.a-boxed-error-broken-out-past-before-its-match -->
A `break` out of a loop around the whole `try` leaves the handler too, and before its `match e` it releases the boxed error in flight.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function main() returns ExitCode
	var said = ""
	for which in 0 upto 3 'each'
		try 'work'
			let a = callA(which)
			said = "{said}{a};"
		end 'work' otherwise (e) 'h'
			if which == 1 'stop'
				break
			end 'stop'
			match e 'k'
				bad(msg) then said = "{said}{msg};"
			end 'k'
		end 'h'
	end 'each'
	print("{said}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5;
```

<!-- test: try-block.a-boxed-error-matched-once-after-other-statements -->
A handler over a boxed error may do other work before its `match e` — a nested `try` block, an `if` — and may match `e` on each arm of an `if`/`else`. Every path releases the box exactly once: a leak exits 101, a double release faults.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

enum ErrC implements Error
	late
end 'ErrC'

function callA(which Score) returns Score throws ErrA
	if which == 1 or which == 2 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function callC(which Score) returns Score throws ErrC
	if which == 2 'late'
		throw ErrC.late
	end 'late'
	return 7
end 'callC'

function classify(which Score) returns String
	var said = ""
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		var extra = 0 as Score
		try 'inner'
			extra = callC(which)
		end 'inner' otherwise (f) 'innerHandler'
			match f 'lateness'
				late then extra = 1
			end 'lateness'
		end 'innerHandler'
		if extra == 1 'loud'
			match e 'k'
				bad(msg) then said = "{msg}!"
			end 'k'
		end 'loud' else 'soft'
			match e 'k2'
				bad(msg) then said = "{msg}+{extra}"
			end 'k2'
		end 'soft'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	print("{classify(3)}\n")
	print("{classify(0)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bad 1+7
bad 2!
sum 5
sum 5
```

<!-- test: try-block.a-boxed-error-matched-on-the-right-of-and -->
A `match e` on the right of `and` runs only when the left is true; the path that skips it releases the boxed error unmatched.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 or which == 2 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function classify(which Score) returns String
	var said = "quiet"
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		let loud = which == 1 and match e 'k'
			bad gives true
		end 'k'
		said = "{loud}"
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
false
```

<!-- test: try-block.a-boxed-error-matched-in-a-while-condition -->
A `match e` in a `while` condition runs on every trip, on the error the handler still owns.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function classify(which Score) returns Score
	var trips = 0 as Score
	try 'work'
		let a = callA(which)
		trips = a
	end 'work' otherwise (e) 'h'
		while trips < 3 and match e 'k'
			bad(msg) gives msg.byteLength() > 0
		end 'k' 'again'
			trips = trips + 1
		end 'again'
	end 'h'
	return trips
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: try-block.a-boxed-error-matched-between-two-calls-of-an-inner-try -->
A `match e` between two throwing calls of a `try` block inside the handler runs on the second call's path and not on the first's, which reaches the inner handler; the boxed error is released once on both.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

enum ErrC implements Error
	boom
end 'ErrC'

function callA(which Score) returns Score throws ErrA
	if which == 1 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function callC(which Score) returns Score throws ErrC
	if which == 1 'boom'
		throw ErrC.boom
	end 'boom'
	return 7
end 'callC'

function classify(which Score) returns String
	var said = ""
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		try 'inner'
			let first = callC(which)
			said = match e 'k'
				bad(msg) gives msg.clone()
			end 'k'
			let second = callC(first)
			said = "{said}{second}"
		end 'inner' otherwise (f) 'ih'
			match f 'fk'
				boom then said = "boom"
			end 'fk'
		end 'ih'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
boom
```

<!-- test: try-block.a-boxed-error-matched-in-an-arm-another-arm-falls-from -->
An `and fallthrough` arm reached both from an arm that matched `e` and straight from the dispatch: the boxed error is matched on one edge and not on the other, and released once on both.
```maxon
typealias Score = int(0 to 1000)

union ErrA implements Error
	bad(msg String)
end 'ErrA'

function callA(which Score) returns Score throws ErrA
	if which == 1 or which == 2 'bad'
		throw ErrA.bad("bad {which}")
	end 'bad'
	return 5
end 'callA'

function classify(which Score) returns String
	var said = ""
	try 'work'
		let a = callA(which)
		said = "sum {a}"
	end 'work' otherwise (e) 'h'
		match which 'w'
			1 then said = match e 'k'
				bad(msg) gives msg.clone()
			end 'k' and fallthrough
			default then said = "{said}!"
		end 'w'
	end 'h'
	return said
end 'classify'

function main() returns ExitCode
	print("{classify(1)}\n")
	print("{classify(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bad 1!
!
```

<!-- test: implied-try-block-witness-dispatch -->
A bare throwing witness dispatch inside a try block routes to the block's handler, as a bare direct call
does. A `Point` of 3 throws `tooSmall`, so the handler's 55 is the answer; a dropped error flag would return the
impl's throw-path primary instead.
```maxon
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

type Box uses T where T implements Digest
	let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemDigest() returns Code
		var result = 0 as Code
		try 'work'
			result = self.item.digest()
		end 'work' otherwise (e) 'h'
			match e 'k'
				tooSmall then result = 55
			end 'k'
		end 'h'
		return result
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let b = PointBox.create(Point.create(3))
	return try b.itemDigest() as ExitCode otherwise panic("b.itemDigest() is not an exit code")
end 'main'
```
```exitcode
55
```

<!-- test: implied-try-block-await -->
A bare `await` of a throwing promise inside a try block routes the awaited error to the block's handler.
The thunk throws, so the handler's 42 is the answer; the success value is 10.
```maxon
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

function main() returns ExitCode
	var result = 0 as Integer
	let p = async mayFail(false)
	try 'work'
		result = await p
	end 'work' otherwise (e) 'h'
		match e 'k'
			failed then result = 42
		end 'k'
	end 'h'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: implied-try-block-an-explicit-try-over-two-error-types-is-refused -->
An explicit `try … otherwise` inside a try block covers every throwing call of its expression, the throwing call in
its target's ARGUMENT list included, and covers them with one handler. `inner(true)` in the argument list fails with
`ErrA` and `outer` fails with `ErrB`, so the explicit `try` is refused for handling two error types, wherever the
block's own handler stands.
```maxon
typealias Score = int(0 to 100)

enum ErrA implements Error
	kaboom
end 'ErrA'

enum ErrB implements Error
	splat
end 'ErrB'

function inner(fail bool) returns Score throws ErrA
	if fail 'c'
		throw ErrA.kaboom
	end 'c'
	return 5
end 'inner'

function outer(n Score) returns Score throws ErrB
	if n > 50 'big'
		throw ErrB.splat
	end 'big'
	return n
end 'outer'

function main() returns ExitCode
	var sum = 0 as Score
	try 'work'
		let v = try outer(inner(true)) otherwise 0
		let w = inner(false)
		sum = try v + w otherwise panic("out of range")
	end 'work' otherwise (e) 'h'
		match e 'k'
			kaboom then sum = 42
		end 'k'
	end 'h'
	return sum
end 'main'
```
```maxoncstderr
error E3991: specs/try-block/implied-try-block-an-explicit-try-over-two-error-types-is-refused.maxon:29:20: 'inner(true)' fails with 'ErrA' and 'outer(inner(true))' fails with 'ErrB', but a 'try' handles one error type: give 'inner(true)' a 'try' of its own, with its own 'otherwise'
```

<!-- test: implied-try-block-explicit-try-of-a-rebranded-call -->
An explicit `try … otherwise` on a parenthesized call renamed to another brand of the same instance, inside
a try block, keeps its own error: the rebrand emits no op, so the author's `otherwise` owns the call. The
answer is the fallback's empty count plus 7, not the block handler's 55.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

typealias Scores = Array with Integer

typealias Tally = int(0 to 100)

enum ApiError implements Error
	notFound
end 'ApiError'

enum OtherError implements Error
	failed
end 'OtherError'

function items(hit bool) returns IntArray throws ApiError
	if not hit 'miss'
		throw ApiError.notFound
	end 'miss'
	var found = IntArray.create(0)
	found.push(4)
	return found
end 'items'

function other(fail bool) returns Tally throws OtherError
	if fail 'boom'
		throw OtherError.failed
	end 'boom'
	return 7
end 'other'

function main() returns ExitCode
	var result = 0 as Tally
	try 'work'
		let s = try (items(false) as Scores) otherwise Scores.create(0)
		let extra = other(false)
		result = try (s.count() as Tally) + extra otherwise panic("out of range")
	end 'work' otherwise (e) 'h'
		match e 'k'
			failed then result = 55
		end 'k'
	end 'h'
	return result
end 'main'
```
```exitcode
7
```

<!-- test: a-statement-after-a-try-block-whose-both-edges-leave -->
```maxon
enum Failure implements Error
	bad
end 'Failure'

function main() returns ExitCode
	try 'work'
		throw Failure.bad
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			bad then return 3
		end 'kind'
	end 'handler'
	return 0
end 'main'
```
```maxoncstderr
error E3229: specs/try-block/a-statement-after-a-try-block-whose-both-edges-leave.maxon:14:2: unreachable code after the try 'work', which leaves on every path
```

<!-- test: an-error-binding-copied-into-a-let-after-a-boxed-arm -->
The handler's error is a boxed `union` value it owns: a `let` copy made after the arm that read the payload is a value
of its own, matched again, and every copy is released once.
```maxon
typealias Tally = int(0 to 1000)

union BoxErr implements Error
	boxed(text String)
	flat
	sharp
end 'BoxErr'

function fa(n Tally) returns Tally throws BoxErr
	if n > 5 'big'
		throw BoxErr.boxed("big {n}")
	end 'big'
	if n == 1 'one'
		throw BoxErr.sharp
	end 'one'
	return 1
end 'fa'

function probe(n Tally) returns Tally
	var total = 0 as Tally
	try 'work'
		total = fa(n)
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			boxed(text) then total = try text.byteLength() as Tally otherwise panic("out of range")
			flat then total = 100
			sharp then print("sharp\n")
		end 'kind'
		let again = e
		match again 'second'
			boxed then total = try total + 1 otherwise panic("out of range")
			flat then total = try total + 2 otherwise panic("out of range")
			sharp then total = try total + 3 otherwise panic("out of range")
		end 'second'
	end 'handler'
	return total
end 'probe'

function main() returns ExitCode
	print("{probe(9)} {probe(1)} {probe(4)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sharp
6 3 1
```

<!-- test: an-error-binding-copied-into-a-var-after-a-boxed-arm -->
A `var` copy of the handler's boxed error, made after the arm that read the payload, is matched as a value of its own.
```maxon
typealias Tally = int(0 to 1000)

union BoxErr implements Error
	boxed(text String)
	flat
	sharp
end 'BoxErr'

function fa(n Tally) returns Tally throws BoxErr
	if n > 5 'big'
		throw BoxErr.boxed("big {n}")
	end 'big'
	if n == 1 'one'
		throw BoxErr.sharp
	end 'one'
	return 1
end 'fa'

function probe(n Tally) returns Tally
	var total = 0 as Tally
	try 'work'
		total = fa(n)
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			boxed(text) then total = try text.byteLength() as Tally otherwise panic("out of range")
			flat then total = 100
			sharp then print("sharp\n")
		end 'kind'
		var again = e
		match again 'second'
			boxed then total = try total + 1 otherwise panic("out of range")
			flat then total = try total + 2 otherwise panic("out of range")
			sharp then total = try total + 3 otherwise panic("out of range")
		end 'second'
	end 'handler'
	return total
end 'probe'

function main() returns ExitCode
	print("{probe(9)} {probe(1)} {probe(4)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sharp
6 3 1
```

<!-- test: an-error-binding-copied-into-a-var-reassigned-on-one-path -->
A `var` copy of the handler's boxed error that one path reassigns to another error releases the copy it held there,
and the other path releases it at the end of the handler: each path matches the value it ends with.
```maxon
typealias Tally = int(0 to 1000)

union BoxErr implements Error
	boxed(text String)
	flat
	sharp
end 'BoxErr'

function fa(n Tally) returns Tally throws BoxErr
	if n > 5 'big'
		throw BoxErr.boxed("big {n}")
	end 'big'
	if n == 1 'one'
		throw BoxErr.sharp
	end 'one'
	return 1
end 'fa'

function probe(n Tally) returns Tally
	var total = 0 as Tally
	try 'work'
		total = fa(n)
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			boxed(text) then total = try text.byteLength() as Tally otherwise panic("out of range")
			flat then total = 100
			sharp then print("sharp\n")
		end 'kind'
		var again = e
		if n == 9 'swap'
			again = BoxErr.flat
		end 'swap'
		match again 'second'
			boxed then total = try total + 1 otherwise panic("out of range")
			flat then total = try total + 2 otherwise panic("out of range")
			sharp then total = try total + 3 otherwise panic("out of range")
		end 'second'
	end 'handler'
	return total
end 'probe'

function main() returns ExitCode
	print("{probe(9)} {probe(1)} {probe(4)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sharp
7 3 1
```

<!-- test: an-error-binding-assigned-to-an-outer-var-after-a-boxed-arm -->
The handler's boxed error assigned to a `var` of the enclosing function outlives the handler: the arm that read the
payload does not release it, and the outer `var` releases it once, matched after the `try` block.
```maxon
typealias Tally = int(0 to 1000)

union BoxErr implements Error
	boxed(text String)
	flat
	sharp
end 'BoxErr'

function fa(n Tally) returns Tally throws BoxErr
	if n > 5 'big'
		throw BoxErr.boxed("big {n}")
	end 'big'
	if n == 1 'one'
		throw BoxErr.sharp
	end 'one'
	return 1
end 'fa'

function probe(n Tally) returns Tally
	var total = 0 as Tally
	var kept = BoxErr.flat
	try 'work'
		total = fa(n)
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			boxed(text) then total = try text.byteLength() as Tally otherwise panic("out of range")
			flat then total = 100
			sharp then print("sharp\n")
		end 'kind'
		kept = e
	end 'handler'
	match kept 'after'
		boxed then total = try total + 1 otherwise panic("out of range")
		flat then total = try total + 2 otherwise panic("out of range")
		sharp then total = try total + 3 otherwise panic("out of range")
	end 'after'
	return total
end 'probe'

function main() returns ExitCode
	print("{probe(9)} {probe(1)} {probe(4)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sharp
6 3 3
```

<!-- test: a-handler-match-gives-a-value-from-a-boxed-error -->
A handler's `match` that gives a value reads a boxed error's payload in one arm and none in the others, and the error
is released once on each path.
```maxon
typealias Tally = int(0 to 1000)

union BoxErr implements Error
	boxed(text String)
	flat
	sharp
end 'BoxErr'

function fa(n Tally) returns Tally throws BoxErr
	if n > 5 'big'
		throw BoxErr.boxed("big {n}")
	end 'big'
	if n == 1 'one'
		throw BoxErr.sharp
	end 'one'
	return 1
end 'fa'

function probe(n Tally) returns Tally
	var total = 0 as Tally
	try 'work'
		total = fa(n)
	end 'work' otherwise (e) 'handler'
		let got = match e 'kind'
			boxed(text) gives text.byteLength()
			flat gives 100
			sharp gives 7
		end 'kind'
		total = try got as Tally otherwise panic("out of range")
	end 'handler'
	return total
end 'probe'

function main() returns ExitCode
	print("{probe(9)} {probe(1)} {probe(4)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 7 1
```

<!-- test: a-closure-in-a-boxed-arm-matches-a-payload-named-like-the-handlers-error -->
A closure made in the arm that names the handler's boxed error is called while the error is held. A `match` in the
closure binds the payload as `e`, the handler's own name: inside the closure `e` is that payload, a `String`, so its
`match` takes string patterns, and the handler's error is the closure's argument.
```maxon
typealias Tally = int(0 to 1000)

typealias Measure = function() returns Tally

union BoxErr implements Error
	boxed(text String)
	flat
	sharp
end 'BoxErr'

function fa(n Tally) returns Tally throws BoxErr
	if n > 5 'big'
		throw BoxErr.boxed("big {n}")
	end 'big'
	if n == 1 'one'
		throw BoxErr.sharp
	end 'one'
	return 1
end 'fa'

function run(m Measure) returns Tally
	return m()
end 'run'

function inArm(n Tally) returns Tally
	var total = 0 as Tally
	let measure = function(b BoxErr) gives match b 'outer'
		boxed(e) gives match e 'inner'
			"big 9" gives 1 as Tally
			default gives 2 as Tally
		end 'inner'
		flat gives 3 as Tally
		sharp gives 4 as Tally
	end 'outer'
	try 'work'
		total = fa(n)
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			boxed then total = run(function() gives measure(e))
			flat then total = 100
			sharp then total = 7
		end 'kind'
	end 'handler'
	return total
end 'inArm'

function main() returns ExitCode
	let a = inArm(9)
	let b = inArm(1)
	let c = inArm(0)
	print("inArm {a} {b} {c}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
inArm 1 7 1
```

<!-- test: a-closure-in-a-scalar-arm-matches-a-payload-named-like-the-handlers-error -->
The same closure made in an arm that holds no payload: it matches a boxed value of its own whose payload is bound as
`e`, the handler's own name, and the handler's error is released as the arm is left.
```maxon
typealias Tally = int(0 to 1000)

typealias Measure = function() returns Tally

union BoxErr implements Error
	boxed(text String)
	flat
	sharp
end 'BoxErr'

function fa(n Tally) returns Tally throws BoxErr
	if n > 5 'big'
		throw BoxErr.boxed("big {n}")
	end 'big'
	if n == 1 'one'
		throw BoxErr.sharp
	end 'one'
	return 1
end 'fa'

function run(m Measure) returns Tally
	return m()
end 'run'

function inArm(n Tally) returns Tally
	var total = 0 as Tally
	let s = BoxErr.boxed("big 9")
	let measure = function() gives match s 'outer'
		boxed(e) gives match e 'inner'
			"big 9" gives 1 as Tally
			default gives 2 as Tally
		end 'inner'
		flat gives 3 as Tally
		sharp gives 4 as Tally
	end 'outer'
	try 'work'
		total = fa(n)
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			boxed then total = 50
			flat then total = 100
			sharp then total = run(measure)
		end 'kind'
	end 'handler'
	return total
end 'inArm'

function main() returns ExitCode
	let a = inArm(9)
	let b = inArm(1)
	let c = inArm(0)
	print("inArm {a} {b} {c}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
inArm 50 1 1
```

<!-- test: a-closure-in-a-boxed-arm-captures-the-error -->
A closure made in the arm that names the handler's boxed error captures the error, reads its payload when it is
called inside the arm, and the error is released once when the arm is left.
```maxon
typealias Tally = int(0 to 1000)

typealias Reader = function() returns String

typealias TextArray = Array with String

union BoxErr implements Error
	boxed(text String)
	flat
	sharp
end 'BoxErr'

function fa(n Tally) returns Tally throws BoxErr
	if n > 5 'big'
		throw BoxErr.boxed("big {n}")
	end 'big'
	if n == 1 'one'
		throw BoxErr.sharp
	end 'one'
	return 1
end 'fa'

function textOf(b BoxErr) returns String
	return match b 'k'
		boxed(text) gives text.clone()
		flat gives "flat"
		sharp gives "sharp"
	end 'k'
end 'textOf'

function applyReader(r Reader, mutates into TextArray) returns Tally
	let t = r()
	let length = try t.byteLength() as Tally otherwise panic("out of range")
	into.push(t)
	return length
end 'applyReader'

function captured(n Tally, mutates readers TextArray) returns Tally
	var sink = 0 as Tally
	try 'work'
		sink = fa(n)
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			boxed then sink = applyReader(function() gives textOf(e), into: readers)
			flat then sink = 100
			sharp then sink = 7
		end 'kind'
	end 'handler'
	return sink
end 'captured'

function main() returns ExitCode
	var readers = TextArray.create(0)
	let c9 = captured(9, readers: readers)
	let c1 = captured(1, readers: readers)
	let c7 = captured(7, readers: readers)
	print("captured {c9} {c1} {c7} {readers.count()}\n")
	for r in readers 'eachReader'
		print("  {r}\n")
	end 'eachReader'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
captured 5 7 5 2
  big 9
  big 7
```

<!-- test: a-payload-binding-named-like-the-handlers-error-in-a-boxed-arm -->
A payload bound as `e` in the arm that names the handler's boxed error is that payload, a `String`, for the arm's body.
```maxon
typealias Tally = int(0 to 1000)

union BoxErr implements Error
	boxed(text String)
	flat
	sharp
end 'BoxErr'

function fa(n Tally) returns Tally throws BoxErr
	if n > 5 'big'
		throw BoxErr.boxed("big {n}")
	end 'big'
	if n == 1 'one'
		throw BoxErr.sharp
	end 'one'
	return 1
end 'fa'

function payloadNamedE(n Tally) returns Tally
	var total = 0 as Tally
	try 'work'
		total = fa(n)
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			boxed(e) then total = try e.byteLength() as Tally otherwise panic("out of range")
			flat then total = 100
			sharp then total = 7
		end 'kind'
	end 'handler'
	return total
end 'payloadNamedE'

function main() returns ExitCode
	let a = payloadNamedE(9)
	let b = payloadNamedE(1)
	let c = payloadNamedE(0)
	print("payloadNamedE {a} {b} {c}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
payloadNamedE 5 7 1
```

<!-- test: a-character-handler-in-an-array-leaves-a-later-character-an-element -->
A handler that is a character literal is a value, and no block, where a bracket holds it: the `'z'` after `otherwise` ends no header, so the character `'b'` that ends the next line of the array is an element and the line break after it is whitespace.
```maxon
enum Bad implements Error
	invalid
end 'Bad'

function letter(ok bool) returns Character throws Bad
	if not ok then throw Bad.invalid
	return 'q'
end 'letter'

function main() returns ExitCode
	let cs = [
		try letter(false) otherwise 'z',
		'b'
	]
	print("{cs.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: a-value-handler-before-an-argument-that-ends-the-line-is-no-block -->
A handler that is a value ends no header, so a later argument whose character literal ends the line, with the bracket closing on the next, goes on in the same call.
```maxon
typealias Num = int(0 to 100)

function pick(a Num, b Character) returns Num
	return a
end 'pick'

function main() returns ExitCode
	let xs = [1, 2]
	let x = pick(try xs.get(5) otherwise 7, b: 'a'
		)
	print("{x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-character-handler-in-the-subject-of-a-match-in-brackets-opens-the-matchs-block-only -->
A `match` written inside brackets whose subject has a handler that is a character literal opens one block, the match's, at the break after its label, and the character `'b'` that ends the line after the match's `end` is an argument.
```maxon
typealias Score = int(0 to 100)

enum Bad implements Error
	invalid
end 'Bad'

function letter(ok bool) returns Character throws Bad
	if not ok then throw Bad.invalid
	return 'q'
end 'letter'

function total(base Score, tail Character) returns Score
	if tail == 'b' then return base
	return 0
end 'total'

function main() returns ExitCode
	let n = total(match try letter(false) otherwise 'z' 'pick'
		'z' gives 40
		default gives 90
	end 'pick', tail: 'b'
	)
	print("{n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
40
```

<!-- test: error.distinguishes-two-failures-that-share-a-name -->
```maxon
// --- file: remote/request.maxon
export enum Failure implements Error
	lost
end 'Failure'

export function fetch() throws Failure
	throw Failure.lost
end 'fetch'

// --- file: main.maxon
enum Failure implements Error
	stopped
end 'Failure'

function save() throws Failure
	throw Failure.stopped
end 'save'

function main() returns ExitCode
	try 'work'
		remote.fetch()
		save()
	end 'work' otherwise (e) 'handle'
		match e 'kind'
			lost then return 1
			stopped then return 2
		end 'kind'
	end 'handle'
	return 0
end 'main'
```
```maxoncstderr
error E3991: specs/try-block/error.distinguishes-two-failures-that-share-a-name.maxon:23:3: 'remote.fetch()' fails with 'remote.Failure' and 'save()' fails with 'Failure', but a 'try' handles one error type: give 'remote.fetch()' a 'try' of its own, with its own 'otherwise', or drop '(e)', since a 'try' block whose handler names no error takes every error
```
