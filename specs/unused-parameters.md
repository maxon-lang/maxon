---
feature: unused-parameters
status: selfhosted
keywords: [parameters, warnings, errors, unused]
category: diagnostics
---

# Unused Parameter Detection

## Documentation

A parameter that the body never reads is accepted: the compiler checks no style rule of unused names for parameters,
and the generated code does not depend on one. A local `let` or `var` that nothing reads is reported by `lint` (`E3219`),
which a parameter is not.

```maxon
typealias Score = int(i64.min to i64.max)

function add(a Score, b Score) returns Score
	return a // accepted: 'b' is never read
end 'add'
```

A method that implements an interface declares every parameter the contract names, whether or not its body reads one.

## Tests

<!-- test: an-unused-parameter-is-accepted -->
A parameter that the body never reads is accepted, and the call runs: `add` returns its first argument and the second changes nothing.
```maxon

typealias Integer = int(i64.min to i64.max)

function add(a Integer, b Integer) returns Integer
	return a
end 'add'

function main() returns ExitCode
	return try add(5, b: 10) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: all-used-ok -->
```maxon

typealias Integer = int(i64.min to i64.max)

function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return try add(5, b: 10) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
15
```


<!-- test: none-unused -->
```maxon

typealias Integer = int(i64.min to i64.max)

function multiply(a Integer, b Integer) returns Integer
	return try a * b otherwise panic("out of range")
end 'multiply'

function main() returns ExitCode
	return try multiply(7, b: 6) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: void-function-unused -->
⚠ **A FINDING IS REPORTED ONLY WHEN NOTHING ELSE IS.** The unnamed second argument is `E2053`, so `main`
is abandoned, and the one diagnostic is that error: `doNothing`, which is read in full, has a local that nothing
reads, and it is not reported beside it.
```maxon

typealias Integer = int(i64.min to i64.max)

function doNothing(x Integer, y Integer)
	let z = 42
end 'doNothing'

function main() returns ExitCode
	doNothing(1, 2)
	return 0
end 'main'
```
```maxoncstderr
error E2053: specs/unused-parameters/void-function-unused.maxon:10:15: the second and later arguments must be named ('name: value')
```

<!-- test: a-method-parameter-the-body-never-reads-is-accepted -->
A method of a type that implements no interface may leave a parameter unread too: `helper` returns the field and `unused` changes nothing.
```maxon

typealias Integer = int(i64.min to i64.max)

type Plain
	let value as Integer

	function helper(unused Integer) returns Integer
		return value
	end 'helper'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Plain'

function main() returns ExitCode
	let p = Plain.create(1)
	return try p.helper(5) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```
