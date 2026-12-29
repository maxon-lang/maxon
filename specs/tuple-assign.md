---
feature: tuple-assign
status: stable
keywords: [tuple, assignment, destructuring, multi-return]
category: statements
---

# Tuple Assignment

## Documentation

### Overview

Tuple assignment allows assigning multiple return values from a function call (or a tuple expression) to existing mutable variables in a single statement.

```text
function demo()
	var pos = 0
	var block = ""
	(pos, block) = parseNext(input, pos)
end 'demo'
```

This is different from tuple destructuring declaration (`var (a, b) = ...`), which creates new variables. Tuple assignment requires the variables to already exist and be mutable (`var`).

### Syntax

```text
(name1, name2, ...) = expression
```

Where `expression` evaluates to a tuple with the same number of elements as there are names.

### Discard with `_`

Use `_` to discard individual elements:

```text
(result, _) = compute()
(_, status) = fetch()
(_, _) = sideEffect()
```

### Rules

- All named variables must already be declared with `var`
- Immutable (`let`) variables cannot be targets
- The number of names must match the tuple size
- `_` discards the corresponding element without assignment

## Tests

<!-- test: basic-tuple-assign -->
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	var x = 0 as Integer
	var y = 0 as Integer
	(x, y) = makePair(10, b: 32)
	return try x + y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: tuple-assign-in-loop -->
```maxon
typealias Integer = int(i64.min to i64.max)

function step(n Integer) returns (Integer, Integer)
	return (try n + 1 otherwise panic("out of range"), try n * 2 otherwise panic("out of range"))
end 'step'

function main() returns ExitCode
	var a = 0 as Integer
	var b = 0 as Integer
	var i = 0 as Integer
	while i < 3 'loop'
		(a, b) = step(a)
		i = i + 1
	end 'loop'
	return try b as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: tuple-assign-discard -->
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	var x = 0 as Integer
	(x, _) = makePair(42, b: 99)
	return try x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: tuple-assign-discard-all -->
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	(_, _) = makePair(10, b: 32)
	return 0
end 'main'
```
```maxoncstderr
error E3064: specs/tuple-assign/tuple-assign-discard-all.maxon:9:2: result of pure function 'makePair' must be used
```

<!-- test: tuple-assign-error-immutable -->
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	let x = 0
	let y = 0
	(x, y) = makePair(10, b: 32)
	return x + y
end 'main'
```
```maxoncstderr
error E2013: specs/tuple-assign/tuple-assign-error-immutable.maxon:11:3: 'x' is a let and cannot be reassigned
```

<!-- test: tuple-assign-mixed-var-decl -->
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	var x = 0 as Integer
	(x, let y) = makePair(10, b: 32)
	return try x + y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: tuple-assign-all-new-var-decl -->
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	(let x, let y) = makePair(10, b: 32)
	return try x + y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: tuple-assign-let-decl -->
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	var x = 0 as Integer
	(x, let y) = makePair(10, b: 32)
	return try x + y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: tuple-assign-error-assign-to-let-decl -->
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	var x = 0 as Integer
	(x, let y) = makePair(10, b: 32)
	(x, y) = makePair(1, b: 2)
	return try x + y otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: specs/tuple-assign/tuple-assign-error-assign-to-let-decl.maxon:11:6: 'y' is a let and cannot be reassigned
```

<!-- test: tuple-assign-error-count-mismatch -->
A target list with more names than the tuple has elements is refused (E3005), whatever the extra names are.
```maxon
typealias Integer = int(i64.min to i64.max)

function makePair(a Integer, b Integer) returns (Integer, Integer)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	var x = 0 as Integer
	(x, _, _) = makePair(10, b: 32)
	return x
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:2: Tuple has 2 elements but destructuring has 3 bindings
```

<!-- test: from-and-to-are-targets-of-a-tuple-assignment -->
`from` and `to` name a value, so each is a target of a tuple assignment: an existing `var`, or a new `let` or `var`.

```maxon
typealias Count = int(0 to 100)

function pair() returns (Count, Count)
	return (2, 40)
end 'pair'

function declared() returns Count
	var kept = 0 as Count
	(kept, let from) = pair()
	(var to, kept) = (from, kept)
	return try to + kept otherwise panic("out of range")
end 'declared'

function main() returns ExitCode
	var from = 0 as Count
	var to = 0 as Count
	(from, to) = pair()
	(to, from) = (from, to)
	if declared() != from + to then return 1
	return (from + to) as ExitCode
end 'main'
```
```exitcode
42
```
