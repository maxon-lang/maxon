---
feature: unused-variables
status: stable
keywords: [variables, unused, diagnostics, errors]
category: diagnostics
---

# Unused Variable Detection

## Documentation

Maxon requires all local variables to be used. Declaring a variable with `var` or `let` and never referencing it causes a compilation error. Every unused variable of a function is reported, in source order.

### Example Error

```maxon
function main() returns ExitCode
	var x = 42  // Error: 'x' is unused
	return 0
end 'main'
```
```maxoncstderr
error E3012: specs/unused-variables/docs-example-1.maxon:3:6: unused variable: 'x'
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
	_ = sideEffect()  // OK: underscore discards return value
	return 0
end 'main'
```

## Tests

<!-- test: unused-var -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
```maxon

function main() returns ExitCode
	var x = 42 as FullRangeInt
	return 0
end 'main'
```
```maxoncstderr
error E3012: specs/unused-variables/unused-var.maxon:4:6: unused variable: 'x'
```

<!-- test: unused-let -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
```maxon

function main() returns ExitCode
	let x = 42
	return 0
end 'main'
```
```maxoncstderr
error E3012: specs/unused-variables/unused-let.maxon:4:6: unused variable: 'x'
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
<!-- skip: language difference: E3067 refuses only a discard here, of any value that no call, send, await or panic made, a bare name too, where maxon's also refuses a self-assignment and admits a bare name, a let _ and a value it constructs (README, Where it differs from Maxon: A discard takes a value something made) -->
<!-- positions: moved -->
```maxon

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3067: specs/unused-variables/underscore-discard.maxon:4:2: expected a function call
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
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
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
error E3012: specs/unused-variables/tuple-destructuring-unused.maxon:10:10: unused variable: 'b'
```

<!-- test: multiple-unused-each-reported -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
```maxon

function main() returns ExitCode
	let x = 1
	let y = 2
	return 0
end 'main'
```
```maxoncstderr
error E3012: specs/unused-variables/multiple-unused-each-reported.maxon:4:6: unused variable: 'x'
error E3012: specs/unused-variables/multiple-unused-each-reported.maxon:5:6: unused variable: 'y'
```

<!-- test: every-unused-kind-in-one-function-is-reported -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
An unused parameter, body `let`, body `var`, loop variable, caught `(e)` and match-arm payload binder in one
function are each reported, in source order.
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
	return tally(3)
end 'main'
```
```maxoncstderr
error E3012: specs/unused-variables/every-unused-kind-in-one-function-is-reported.maxon:18:16: unused variable: 'limit'
error E3012: specs/unused-variables/every-unused-kind-in-one-function-is-reported.maxon:19:6: unused variable: 'spare'
error E3012: specs/unused-variables/every-unused-kind-in-one-function-is-reported.maxon:20:6: unused variable: 'idle'
error E3012: specs/unused-variables/every-unused-kind-in-one-function-is-reported.maxon:22:6: unused variable: 'i'
error E3012: specs/unused-variables/every-unused-kind-in-one-function-is-reported.maxon:25:27: unused variable: 'e'
error E3012: specs/unused-variables/every-unused-kind-in-one-function-is-reported.maxon:31:9: unused variable: 'n'
```

<!-- test: two-functions-each-report-their-own-unused-locals -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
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
error E3012: specs/unused-variables/two-functions-each-report-their-own-unused-locals.maxon:4:6: unused variable: 'a'
error E3012: specs/unused-variables/two-functions-each-report-their-own-unused-locals.maxon:5:6: unused variable: 'b'
error E3012: specs/unused-variables/two-functions-each-report-their-own-unused-locals.maxon:10:6: unused variable: 'c'
error E3012: specs/unused-variables/two-functions-each-report-their-own-unused-locals.maxon:11:6: unused variable: 'd'
```

<!-- test: unused-for-in-variable -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
```maxon

function main() returns ExitCode
	let arr = [1, 2, 3]
	var count = 0 as FullRangeInt
	for s in arr 'loop'
		count = count + 1
	end 'loop'
	return count
end 'main'
```
```maxoncstderr
error E3012: specs/unused-variables/unused-for-in-variable.maxon:6:6: unused variable: 's'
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

<!-- test: unused-for-range-variable -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
```maxon

function main() returns ExitCode
	var count = 0 as FullRangeInt
	for i in 0 upto 3 'loop'
		count = count + 1
	end 'loop'
	return count
end 'main'
```
```maxoncstderr
error E3012: specs/unused-variables/unused-for-range-variable.maxon:5:6: unused variable: 'i'
```

<!-- test: unused-match-binding -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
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
```maxoncstderr
error E3012: specs/unused-variables/unused-match-binding.maxon:14:9: unused variable: 'n'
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

<!-- test: unused-closure-param -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
<!-- positions: moved -->
```maxon

typealias Integer = int(i64.min to i64.max)

typealias FnTypeAlias1 = function(Integer) returns Integer

function apply(f FnTypeAlias1, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let result = apply(function(n Integer) gives 42, x: 10)
	return result
end 'main'
```
```maxoncstderr
error E3012: specs/unused-variables/unused-closure-param.maxon:11:30: unused variable: 'n'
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

<!-- test: unused-otherwise-binding -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (README, Where it differs from Maxon: It checks only the rules that the generated code depends on) -->
The `(e)` binding on `try expr otherwise (e) 'h' ... end 'h'` is a local variable.
Declaring it without referencing it inside the handler body is a compile error.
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
```maxoncstderr
error E3012: specs/unused-variables/unused-otherwise-binding.maxon:15:27: unused variable: 'e'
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
