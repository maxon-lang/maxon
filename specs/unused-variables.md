---
feature: unused-variables
status: stable
keywords: [variables, unused, diagnostics, errors]
category: diagnostics
---

# Unused Variable Detection

## Documentation

A local `let` or `var` that nothing reads is reported (`E3219`) by `lint`, by the spec runner and by the language server, not by `build`. Every such local of a function is reported, in source order. Parameters, loop variables, caught `(e)` bindings, match payload binders and closure parameters that go unread are accepted.

### Example Error

```maxon
function main() returns ExitCode
	let x = 42 // Error: 'x' is unused
	return 0
end 'main'
```
```maxoncstderr
error E3219: specs/unused-variables/docs-example-1.maxon:2:6: unused local: 'x' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

### Discarding Return Values

Use `_ =` to discard a function's return value:

```maxon
typealias Integer = int(i64.min to i64.max)

function sideEffect() returns Integer
	print("hello\n")
	return 42
end 'sideEffect'

function main() returns ExitCode
	_ = sideEffect() // OK: underscore discards return value
	return 0
end 'main'
```

## Tests

<!-- test: unused-var -->
```maxon

function main() returns ExitCode
	var x = 42 as FullRangeInt
	return 0
end 'main'
```
```maxoncstderr
error E3219: <fragment>:4:6: unused local: 'x' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

<!-- test: unused-let -->
```maxon

function main() returns ExitCode
	let x = 42
	return 0
end 'main'
```
```maxoncstderr
error E3219: <fragment>:4:6: unused local: 'x' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

<!-- test: used-var -->
```maxon

function main() returns ExitCode
	let x = 42
	return x
end 'main'
```
```exitcode
42
```

<!-- test: used-let -->
```maxon

function main() returns ExitCode
	let x = 10
	return x
end 'main'
```
```exitcode
10
```

<!-- test: underscore-discard -->
```maxon

function main() returns ExitCode
	_ = 42
	return 0
end 'main'
```
```maxoncstderr
error E3067: <fragment>:4:2: '_ =' of a value that already exists does nothing: it neither uses the value nor ends it, and an owned value lives on until its scope ends. Delete the line for a plain value; to end an owned one, pass it to a function that consumes it, close it if it is linear, or let its scope end
```

<!-- test: used-in-nested-scope -->
```maxon

function main() returns ExitCode
	let x = 42
	if x > 0 'check'
		return x
	end 'check'
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: tuple-destructuring-unused -->
```maxon

typealias Small = int(0 to 100)

function makePair() returns (Small, Small)
	return (10, 20)
end 'makePair'

function main() returns ExitCode
	let (a, b) = makePair()
	return a
end 'main'
```
```maxoncstderr
error E3219: <fragment>:10:10: unused local: 'b' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

<!-- test: multiple-unused-each-reported -->
```maxon

function main() returns ExitCode
	let x = 1
	let y = 2
	return 0
end 'main'
```
```maxoncstderr
error E3219: <fragment>:4:6: unused local: 'x' is bound and nothing reads it; delete it, or discard its value with '_ = '
error E3219: <fragment>:5:6: unused local: 'y' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

<!-- test: only-an-unused-let-and-var-are-reported-of-the-unused-names-of-one-function -->
An unused parameter, body `let`, body `var`, loop variable, caught `(e)` and match-arm payload binder in one
function: the body `let` and `var` are reported, in source order, and the parameter, the loop variable, the
caught binding and the payload binder are not.
```maxon

typealias Integer = int(i64.min to i64.max)

enum MyError implements Error
	failed
end 'MyError'

union Container
	empty
	value(n Integer)
end 'Container'

function mayFail() returns Integer throws MyError
	throw MyError.failed
end 'mayFail'

function tally(limit Integer) returns Integer
	let spare = 7
	var idle = 0 as Integer
	var count = 0 as Integer
	for i in 0 upto 3 'loop'
		count = count + 1
	end 'loop'
	try mayFail() otherwise (e) 'handler'
		count = count + 10
	end 'handler'
	let c = Container.value(42)
	match c 'check'
		empty then count = count + 100
		value(n) then count = count + 1000
	end 'check'
	return count
end 'tally'

function main() returns ExitCode
	return try tally(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3219: <fragment>:19:6: unused local: 'spare' is bound and nothing reads it; delete it, or discard its value with '_ = '
error E3219: <fragment>:20:6: unused local: 'idle' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

<!-- test: two-functions-each-report-their-own-unused-locals -->
```maxon

function first() returns ExitCode
	let a = 1
	let b = 2
	return 0
end 'first'

function second() returns ExitCode
	let c = 3
	let d = 4
	return first()
end 'second'

function main() returns ExitCode
	return second()
end 'main'
```
```maxoncstderr
error E3219: <fragment>:4:6: unused local: 'a' is bound and nothing reads it; delete it, or discard its value with '_ = '
error E3219: <fragment>:5:6: unused local: 'b' is bound and nothing reads it; delete it, or discard its value with '_ = '
error E3219: <fragment>:10:6: unused local: 'c' is bound and nothing reads it; delete it, or discard its value with '_ = '
error E3219: <fragment>:11:6: unused local: 'd' is bound and nothing reads it; delete it, or discard its value with '_ = '
```

<!-- test: a-for-in-variable-the-body-never-reads-is-accepted -->
A loop variable that is named and never read is accepted: the body runs once per element.
```maxon

function main() returns ExitCode
	let arr = [1, 2, 3]
	var count = 0 as FullRangeInt
	for s in arr 'loop'
		count = try count + 1 otherwise panic("out of range")
	end 'loop'
	return try count as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: used-for-in-variable -->
```maxon

function main() returns ExitCode
	let arr = [10, 20, 30]
	var total = 0 as FullRangeInt
	for s in arr 'loop'
		total = try total + s otherwise panic("out of range")
	end 'loop'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
60
```

<!-- test: discard-for-in-variable -->
```maxon

function main() returns ExitCode
	let arr = [1, 2, 3]
	var count = 0 as FullRangeInt
	for _ in arr 'loop'
		count = try count + 1 otherwise panic("out of range")
	end 'loop'
	return try count as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-for-range-variable-the-body-never-reads-is-accepted -->
A range loop's variable that is named and never read is accepted: the body runs once per value of the range.
```maxon

function main() returns ExitCode
	var count = 0 as FullRangeInt
	for i in 0 upto 3 'loop'
		count = count + 1
	end 'loop'
	return count
end 'main'
```
```exitcode
3
```

<!-- test: a-match-binding-the-arm-never-reads-is-accepted -->
A payload binder that the arm never reads is accepted: the arm of `value(n)` is taken and returns 0, where the `empty` arm would return 1.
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
		value(n) then return 0
	end 'check'
end 'main'
```
```exitcode
0
```

<!-- test: used-match-binding -->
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
		value(n) then return try n as ExitCode otherwise panic("out of range")
	end 'check'
end 'main'
```
```exitcode
42
```

<!-- test: discard-match-binding -->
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
		value then return 0
	end 'check'
end 'main'
```
```exitcode
0
```

<!-- test: a-closure-parameter-the-body-never-reads-is-accepted -->
A closure parameter that the closure never reads is accepted: the closure gives 42 whatever it is called with.
```maxon

typealias Integer = int(i64.min to i64.max)

typealias FnTypeAlias1 = function(Integer) returns Integer

function apply(f FnTypeAlias1, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let result = apply(function(n Integer) gives 42, x: 10)
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: used-closure-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias FnTypeAlias1 = function(Integer) returns Integer

function apply(f FnTypeAlias1, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let result = apply(function(n Integer) gives try n + 1 otherwise panic("out of range"), x: 10)
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: discard-closure-param -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias FnTypeAlias1 = function(Integer) returns Integer

function apply(f FnTypeAlias1, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let result = apply(function(_ Integer) gives 42, x: 10)
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-otherwise-binding-the-handler-never-reads-is-accepted -->
The `(e)` binding on `try expr otherwise (e) 'h' ... end 'h'` may go unread in the handler body: the handler runs and sets `x`.
```maxon

typealias Score = int(0 to 100)

enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Score throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	var x = 0 as Score
	try mayFail() otherwise (e) 'handler'
		x = 42
	end 'handler'
	return x
end 'main'
```
```exitcode
42
```

<!-- test: used-otherwise-binding -->
A `try expr otherwise (e) 'h' ... end 'h'` handler that matches on the binding is allowed.
```maxon

typealias Score = int(0 to 100)

enum MyError implements Error
	failed
end 'MyError'

function mayFail() returns Score throws MyError
	throw MyError.failed
end 'mayFail'

function main() returns ExitCode
	var x = 0 as Score
	try mayFail() otherwise (e) 'handler'
		match e 'kind'
			failed then x = 42
		end 'kind'
	end 'handler'
	return x
end 'main'
```
```exitcode
42
```
