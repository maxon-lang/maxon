# Maxon Language Style Guide

A comprehensive guide to writing idiomatic and consistent Maxon code.

## Table of Contents

1. [Indentation](#indentation)
2. [Line Endings](#line-endings)
3. [Naming Conventions](#naming-conventions)
4. [Function Declaration](#function-declaration)
5. [Control Flow](#control-flow)
6. [Comments](#comments)
7. [Whitespace](#whitespace)
8. [Formatting](#formatting)

---

## Indentation

### Use Tabs

Always use **tabs for indentation**. One level per nested block.

```maxon
function main() returns ExitCode
	let x = 5
	if x > 0 'check'
		print("{x}\n")
	end 'check'
	return 0
end 'main'
```

### Consistent Indentation Levels

Each block increases indentation by one level:
- `function`, `if`, `while`, `for`, `else` increase indentation
- `end` statements decrease indentation

```maxon
typealias Amount = int(0 to i64.max)

function calculate(start Amount) returns Amount
	var value = start
	if value > 0 'positive'
		while value > 5 'loop'
			value = value - 1
		end 'loop'
	end 'positive' else 'zero'
		value = 0
	end 'zero'
	return value
end 'calculate'
```

---

## Line Endings

### Use LF (Unix-style)

All Maxon source files should use **LF (line feed, `\n`)** line endings, not CRLF.

**Why:** LF is the standard across most development environments and version control systems.

---

## Naming Conventions

### Function Names

Use **camelCase** for function names. Start with a lowercase letter.

```maxon
function calculateSum(a Count, b Count) returns Count throws ArithmeticError
	return try a + b
end 'calculateSum'

function printGreeting(name String) returns ExitCode
	print(name)
	return 0
end 'printGreeting'
```

### Variable Names

Use **camelCase** for variable names.

```maxon
function main() returns ExitCode
	let myValue = 42
	let userCount = 100
	let isValid = true
	print("{myValue} {userCount} {isValid}\n")
	return 0
end 'main'
```

### Constants

Use **UPPER_CASE** with underscores for top-level constants.

```maxon
let MAX_ITERATIONS = 1000

let DEFAULT_TIMEOUT = 30
```

### Block Identifiers

Block identifiers (for `if`, `while`, `for`, `end`) should be descriptive and use **lowercase with hyphens or camelCase**.

```text
if value > 0 'check-positive'
	...
end 'check-positive'

while count < 10 'mainLoop'
	...
end 'mainLoop'
```

---

## Function Declaration

### Format

```text
function name(parameters) returns ReturnType
	...
end 'name'
```

### With Multiple Parameters

Parameters are on the same line:

```maxon
function processData(input String, offset Count, length Count) returns Count
	return input.byteLength()
end 'processData'
```

A line break inside `()`, `[]` or `{}` is whitespace, so a parameter list or a call may be written across lines;
`maxon fmt` writes it on one line ([Line Breaks Inside Brackets](LANGUAGE_REFERENCE.md#line-breaks-inside-brackets)).

### Single Responsibility

Each function should have a single, well-defined purpose. Keep functions focused and concise.

---

## Control Flow

### If Statements

Place the block identifier immediately after the condition:

```text
if condition 'check'
	...
end 'check'
```

Always include a matching block identifier for the `end` statement. A labelled block may not repeat the label of
a block that encloses it, or the name of its function (`E2081`).

An `if` whose body is one simple statement is written on one line, with `then` and no label or `end`
(`maxon rewrite --single-line-if` writes it so):

```maxon
function main() returns ExitCode
	let count = 0
	if count == 0 then return 1
	return 0
end 'main'
```

### If-Else

The `else` follows the `end` of the `if` and takes its own identifier:

```maxon
function main() returns ExitCode
	let x = 3
	if x > 0 'positive'
		print("{x}\n")
	end 'positive' else 'zero'
		print("0\n")
	end 'zero'
	return 0
end 'main'
```

### While Loops

```text
while condition 'loop'
	...
end 'loop'
```

### For Loops

```maxon
function main() returns ExitCode
	for i in 0 to 10 'count'
		print("{i}\n")
	end 'count'
	return 0
end 'main'
```

A loop that changes the elements of an array says so: `for mutates x in xs`.

### Break Statement

Use `break` to exit loops early, with its corresponding block identifier nearby:

```maxon
function main() returns ExitCode
	var n = 0 as Count
	while true 'processLoop'
		n = try n + 1 otherwise 6
		if n > 5 then break
	end 'processLoop'
	return 0
end 'main'
```

---

## Comments

Write a comment only where the code cannot carry the point by itself, and keep it short. Comments say **why**,
never how, describe the code as it is now, never what it used to be (version control holds that), and are
rewritten when the code they describe changes. The default is no comment, and most declarations have none.

### The default is no comment

Most lines need none.

<!-- within:
function main() returns ExitCode
	var index = 0 as Count
	var count = 1 as Count
	...
		index = count
		count = 0
	end 'loop'
	return 0 if index > 0 else 1
end 'main'
-->
```maxon fragment
// Bad: restates the code
let i = 0 // set i to zero

// Bad: narrates the block below
// Loop over the items and add them up
while count > 0 'loop'
```

### Comment the constraint, not the mechanism

<!-- within:
function main() returns ExitCode
	var index = 0 as Count
	var count = 1 as Count
	...
		index = count
		count = 0
	end 'scan'
	return 0 if index > 0 else 1
end 'main'
-->
```maxon fragment
// Good: the reason this bound is correct, which the code cannot say
// Callers pass unsorted ids, so the scan cannot early-exit.
while index < count 'scan'
```

### No history

```maxon
// Bad: history
// We used to hash the name here; switched to the interned id in the parser rewrite.

// Good: the invariant that still binds
// Keyed by interned id: two spellings of one name must land on the same entry.
```

### Comment style

Write `//`. A `/* ... */` comment is whitespace to the compiler, and `maxon fmt` rewrites it as `//` lines. A comment
is on a line of its own, indented like the line after it, or after code, separated from it by one space. A comment-only
block is still an empty block (`E3082`): give the block a statement or delete it.

```maxon
function main() returns ExitCode
	// Line comment
	let x = 5 // Trailing comment
	print("{x}\n")
	return 0
end 'main'
```

---

## Whitespace

Layout is what `maxon fmt` writes: the compiler requires only indentation, one statement per line, labels, directives
at the start of their line, the blank line after `requires` clauses that stand below their declaration, and the encoding
rules, and accepts any other spacing and blank lines.

### Blank Lines

There are no blank lines inside a function body. Where a declaration's `requires` clauses stand on lines below it, one
blank line follows the last of them, unless `end` follows, and a requirement of an interface written so has one before
it too, unless it is the interface's first line. A comment above a statement says what a group of statements is for:

```maxon
function initialize() returns ExitCode
	// Setup phase
	let config = 1
	let data = 2
	// Execution phase
	return 0
end 'initialize'
```

### Single Blank Line Between Top-Level Items

Exactly one blank line separates two top-level declarations, and, inside a type, an enum or a union, one blank
line comes before each function unless it is the first line of the body:

```maxon
function first() returns Count
	return 1
end 'first'

function second() returns Count
	return 2
end 'second'
```

### One Space Between Tokens

Tokens on a line are separated by exactly one space, or by none after `(`, before `)` and `,`, and before the
`(` of a call. Spaces are never lined up in columns, and a line has no trailing whitespace.

### The Formatter Enforces All Of This

`maxon fmt` writes the layout, so run it rather than keeping it by hand; `maxon fmt --check` lists the files
that are not in it. Indentation stays strict, since a wrong depth would change the program: `fmt` reports it and
leaves the file alone.

---

## Formatting

### Line Length

Keep lines reasonably short for readability. `maxon fmt` writes what a bracket holds on one line, so bind a long
argument to a name first. A declaration's `requires` clauses are the one thing `fmt` places by width: on the
declaration's line where that is at most 120 columns, a tab counted as four, and else each on a line of its own
([Preconditions](LANGUAGE_REFERENCE.md#preconditions)).

```maxon
function squared(x Count) returns Count throws ArithmeticError
	return try x * x
end 'squared'

function main() returns ExitCode
	let side = 7
	let area = try squared(side) otherwise 0
	print("{area}\n")
	return 0
end 'main'
```

### Operator Spacing

Use spaces around binary operators:

<!-- within:
function main() returns ExitCode
	let a = 1
	let b = 2
	let x = 3
	let y = 4
	...
	print("{result} {comparison} {product}\n")
	return 0
end 'main'
-->
```maxon fragment
let result = a + b
let comparison = x > y
let product = a * b
```

### Function Calls

No space before the opening parenthesis:

<!-- within:
typealias Amount = int(0 to 1000)

function calculateSum(a Amount, b Amount) returns Amount
	return try a + b otherwise 0
end 'calculateSum'

function main() returns ExitCode
	let value = "total"
	let a = 1
	let b = 2
	...
	print("{x}\n")
	return 0
end 'main'
-->
```maxon fragment
print(value)
let x = calculateSum(a, b: b)
```

### Block Structure

Always use block identifiers with `end` statements:

```maxon
// Good
function main() returns ExitCode
	let condition = true
	var count = 0 as Count
	if condition 'check'
		count = 1
		print("{count}\n")
	end 'check'
	return 0
end 'main'
```

<!-- within:
function main() returns ExitCode
	let condition = true
	...
	return 0
end 'main'
-->
```maxon error
// Avoid: missing identifier
if condition // E2010: Expected a label
	print("yes\n")
end
```

---

## Formatting Tool

`maxon fmt <path>...` puts the `.maxon`, `.maxtest`, `.maxproj` and `.maxtasks` files and the Maxon code blocks of `.md` files under the
paths in the layout, leaving a spec case's blocks as written: it normalizes the spacing between tokens, removes trailing
whitespace and extra blank lines, places `requires` clauses, and ensures files end with a newline.

---

## Example: Complete Program

Here's a complete program following all style guide conventions:

```maxon
// Adds the integers from 1 to n; the sum may overflow, so the function throws
function sum(n Count) returns Count throws ArithmeticError
	var result = 0 as Count
	for i in 1 to n 'loop'
		result = try result + i
	end 'loop'
	return result
end 'sum'

// Checks whether a number is even
function isEven(num Count) returns bool
	if num mod 2 == 0 then return true
	return false
end 'isEven'

function main() returns ExitCode
	let total = try sum(10) otherwise 0
	print("{total}\n")
	let even = isEven(total)
	print("{even}\n")
	return 0
end 'main'
```

---

## Summary

Key takeaways:

- **Indentation:** tabs, one level per block
- **Line Endings:** LF only
- **Names:** camelCase for variables and functions
- **Functions:** Single responsibility, clear names
- **Comments:** only where the code cannot say it; why not how, present state only, no history
- **Whitespace:** one space between tokens, one blank line between declarations and after `requires` clauses that stand
  below, none inside a function body
- **Formatting:** run `maxon fmt`
- **Block Identifiers:** Always use descriptive identifiers with `end`

Following these conventions ensures your Maxon code is:
- **Readable:** Easy to understand and follow
- **Consistent:** Matches the style of other Maxon code
- **Maintainable:** Easier to modify and debug
- **Professional:** Suitable for team collaboration
