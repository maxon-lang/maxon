---
feature: function-declaration
status: stable
keywords: [function, return, parameters]
category: functions
---

# Function Declaration

## Documentation

Functions in Maxon are declared using the `function` keyword. Each function has:
- A name (identifier)
- Zero or more parameters in parentheses
- An optional `returns` clause with a return type (omit for void functions)
- A body with statements
- An `end` keyword with the function name as a block identifier

### Syntax

```maxon
// Function with return value
function compute(param1 type1, param2 type2) returns returnType
	// statements
	return value
end 'compute'

// Function with no return value (implicit void)
function perform(param1 type1, param2 type2)
	// statements
end 'perform'

// Function with discard parameter (unused parameter)
function ignoreFirst(_ type1, param2 type2) returns returnType
	// param2 is usable, _ is discarded
	return value
end 'ignoreFirst'
```

### Discard Parameters

Use `_` as a parameter name to indicate an unused parameter. This is useful when:
- Implementing an interface method where you don't need all parameters
- Callback functions where some arguments are unused
- Future-proofing function signatures for API compatibility

Multiple discard parameters can be declared using names that start with `_`:

```maxon

typealias ID = int(i64.min to i64.max)
typealias Weight = float(f64.min to f64.max)

function callback(_a ID, _b String, value Weight) returns Weight
	return value * 2.0
end 'callback'
```

Discard parameters:
- Names starting with `_` indicate unused parameters
- Cannot be referenced in the function body (compile error)
- Do not generate "unused parameter" warnings
- Each discard parameter must have a unique name (e.g., `_a`, `_b`)
### Example

```maxon

typealias Score = int(i64.min to i64.max)

function add(a Score, b Score) returns Score
	return a + b
end 'add'

function main() returns ExitCode
	return add(3, b: 4)
end 'main'
```
```exitcode
7
```


## Tests

<!-- test: simple-function -->
```maxon

typealias Integer = int(i64.min to i64.max)

function add() returns Integer
	return 3 + 4
end 'add'

function main() returns ExitCode
	return try add() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```


<!-- test: with-parameters -->
```maxon

typealias Integer = int(i64.min to i64.max)

function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return try add(10, b: 20) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```


<!-- test: nested-calls -->
```maxon

typealias Integer = int(i64.min to i64.max)

function double(x Integer) returns Integer
	return try x * 2 otherwise panic("out of range")
end 'double'

function quadruple(x Integer) returns Integer
	return double(double(x))
end 'quadruple'

function main() returns ExitCode
	return try quadruple(3) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```


<!-- test: void-return-type -->
```maxon
function doNothing()
end 'doNothing'

function main() returns ExitCode
	doNothing()
	return 0
end 'main'
```
```exitcode
0
```


<!-- test: missing-returns-keyword-error -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (README, Where it differs from Maxon: A syntax error is the grammar's) -->
```maxon
function foo() int
	return 0
end 'foo'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2001: specs/function-declaration/missing-returns-keyword-error.maxon:2:16: unexpected token: 'int'
```


<!-- test: discard-single-parameter -->
```maxon

typealias Integer = int(i64.min to i64.max)

function useSecond(_ Integer, b Integer) returns Integer
	return b
end 'useSecond'

function main() returns ExitCode
	return try useSecond(10, b: 42) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: error.mismatched-function-end-label -->
A label written after `end` must repeat the function's name.
```maxon
function answer() returns ExitCode
	return 7
end 'question'

function main() returns ExitCode
	return answer()
end 'main'
```
```maxoncstderr
error E2008: <fragment>:4:1: Mismatched end label: expected 'answer', got 'question'
```
