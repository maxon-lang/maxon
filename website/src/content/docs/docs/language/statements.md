---
title: Statements & Control Flow
description: Control flow, loops, match statements and expressions, and named blocks with labels.
sidebar:
  order: 9
---

Maxon statements are newline-delimited: one statement per line, no semicolons. Every block — `if`,
`else`, `while`, `for`, `match`, `try` — opens with a quoted **block label** and closes with `end` and the
same label. A missing label is **E2010** (`Expected a label`), and an `end` that names a different label is **E2008**.

## Line Breaks Inside Brackets

Layout is what `maxon fmt` writes; the compiler requires only indentation, one statement per line, labels, directives
at the start of their line, and the encoding rules. A line break inside parentheses, brackets or braces is whitespace:
a call, a parameter list, a tuple, a literal and a parenthesized expression may be written across lines, and `fmt` writes
what they hold on one line. A line break joins only inside brackets that close later in the file: after one that never
closes, the line ends there, as if the bracket were not there, so that line is refused and the declarations after it are
read.
A code line indented with a space, or more than one tab deeper than the line above, is **E2001**. Spacing and blank
lines are not checked: the compiler accepts several spaces or a tab between tokens, trailing whitespace and blank lines
anywhere, and `fmt` writes the normal form:

- A line is indented with tabs, one per level; a blank line holds nothing.
- Tokens on a line are separated by exactly one space, or by none (after `(`, before `)` and `,`, before the `(` of a
  call). A comment after code is separated from it by one space.
- One blank line separates two top-level declarations and comes before each function of a type, an enum or a union;
  there are no other blank lines, none inside a function body.

`fmt` turns `add(`, `1,`, `b: 2` and `)` on four lines into `add(1, b: 2)`, and a comment between them into a `//`
comment after the line.

A `match` expression or a block handler inside brackets, as in an argument, keeps its lines: the break after the label that
ends its header opens a block whose arms or statements stand one per line, one tab deeper than the code line the statement
starts on, and whose closing `end` stands at that indentation and goes on in the brackets (`f(match a 'm'`, the arms,
`end 'm', 2)`). The condition of a `#if` or `#elseif` is written on one line.

## Expression Statements

A call on its own line is a statement, a method call on a parenthesized receiver (`(b).bump()`) included.
Its result must be used or explicitly discarded (see
[Discarded Results](/docs/language/functions/#discarded-results)):

```maxon fragment
print("hello\n")
_ = incrementAndGet()
```

## Return

```text
return <expression>
return
```

A function with a `returns` clause must return a value on every path; a path that falls off the end is
**E3013** (`missing return statement`). A `while true` loop that no `break` targets has no end to fall
off, so a function whose `return`s are all inside such a loop is missing none. A function without `returns`
uses a bare `return`, or none.

## Variable Declaration and Assignment

```maxon
function main() returns ExitCode
	var count = 10 as Count
	let limit = 20
	count = count + limit
	return 0
end 'main'
```

Assigning to a `let` is **E2013**. Assigning a variable to itself (`x = x`, `p.x = p.x`) has no effect
and is **E3067**. See [Variables](/docs/language/variables/) for the full rules.

## Tuple Assignment

Assign the elements of a tuple to existing `var`s, declare new names in the same pattern, or discard
elements with `_`:

```maxon fragment
var x = 0 as Amount
var y = 0 as Amount
(x, y) = makePair(10, b: 32) // x = 10, y = 32
(x, let z) = makePair(3, b: 4) // x existing, z newly declared
(y, _) = makePair(5, b: 6) // discard the second element
```

- Every name without `var`/`let` must already be a `var`; a `let` target is **E2013**.
- The number of names must match the tuple's element count (**E3005**).

## If Statement

```text
if <condition> 'label'
	<statements>
end 'label'
```

`else` follows the closing `end` on the same line and opens its own labelled block. An else-if chain
nests another `if` in that position:

```maxon fragment
if size == 0 'zero'
	print("empty\n")
end 'zero' else if size < 10 'small'
	print("small\n")
end 'small' else 'large'
	print("large\n")
end 'large'
```

- The condition must be `bool`; there is no implicit truthiness.
- An empty block is **E3082**. A block holding only a comment is empty too, since a comment is not a
  statement. This applies to every `if`, `else`, `while`, `for` and `try … otherwise` block.

## While Loop

```maxon
function main() returns ExitCode
	var i = 0 as Count
	while i < 10 'loop'
		print("{i}\n")
		i = i + 1
	end 'loop'
	return 0
end 'main'
```

A `while` whose condition is the literal `true` is left only by a `break`, or by a `return`, a `throw` or a panic in it. Any other
condition is one that may fail, though it is always true: after `while always` or `while not false` the end of the loop counts as
reached.

## For Loop

`for … in` iterates anything that implements `Iterable`: arrays, strings, maps, sets, lists, ranges and
your own types.

```maxon
function main() returns ExitCode
	let numbers = [1, 2, 3, 4, 5]
	for num in numbers 'loop'
		print("{num}\n")
	end 'loop'
	return 0
end 'main'
```

The element of a `let` array, map, tuple or `FixedArray` literal keeps the range its literal elements span, so
it fits any alias that admits all of them.

**Ranges.** `a to b` is inclusive and `a upto b` excludes `b`. Integer and `Character` ranges are both
supported:

```maxon
function main() returns ExitCode
	for i in 1 to 5 'inclusive' // 1, 2, 3, 4, 5
		print("{i}")
	end 'inclusive'
	for i in 1 upto 5 'exclusive' // 1, 2, 3, 4
		print("{i}")
	end 'exclusive'
	for c in 'a' to 'z' 'letters'
		print("{c}")
	end 'letters'
	return 0
end 'main'
```

A character range visits scalar values, so one whose bounds straddle U+D800 to U+DFFF skips that block.

In a `for` header a range compiles to a counted loop with no allocation. The counter is immutable inside
the body (assigning it is **E2013**) and takes its type from the bounds: a literal bound adopts the other
bound's alias, so `for i in 0 upto xs.count()` counts in `Count`. Between two literal bounds the counter
is a value whose range is known — `[0, 10)` for `0 upto 10` — and each use is checked at compile time
against the alias it reaches, as a literal is, under the conditions that lead to that use; a `let`
computed from it carries the computed range the same way.

Anywhere else an integer range is
a value: `a to b` is a `Range` and `a upto b` an `OpenRange`, both `Iterable`, so a range can be stored,
passed and iterated later:

```maxon
function main() returns ExitCode
	let r = 1 upto 4
	for x in r 'loop'
		print("{x}") // 1, 2, 3
	end 'loop'
	return 0
end 'main'
```

**Destructuring.** When the elements are tuples — a map yields `(key, value)` — the loop variable can be
a tuple pattern:

```maxon
function main() returns ExitCode
	let ages = ["ada": 36, "alan": 41]
	for (name, age) in ages 'loop'
		print("{name}: {age}\n")
	end 'loop'
	return 0
end 'main'
```

**Positions.** `for (i, x) in xs.enumerated()` binds each element's index, an `ElementIndex`, to `i`. It and
`drain()` are forms of the `for` over a value; written on a type's name, each calls the type's static function.

```maxon fragment
let names = ["Alice", "Bob", "Charlie"]
for (i, name) in names.enumerated() 'loop'
	print("{i}: {name}\n")
end 'loop'
```

**Notes:**
- The loop variable is a `let` that lends each element read-only: reassigning it, calling a `mutates` method on it
  or storing into a field of it is **E2013**. `for mutates x in xs` lends each element to change in place, and needs
  a source that is a `var`, a `mutates` parameter or a field of a mutable `self`.
- The loop holds its source while the body runs where its iterator borrows the collection, as every library collection's
  does, so a body that changes the collection itself is **E3186**. An iterator that holds only values of its own leaves the
  collection free to change.
- The type's own `createIterator()` or one that an extension of it adds makes the iterator.
- Where `createIterator()` returns an iterator of its own (`returns Iter`, as every library collection's does), each loop
  obtains a fresh one, so a collection can be re-iterated and nested loops over one collection are safe.
- Where `createIterator()` lends an iterator that the collection holds (`returns borrowed Iter`), the loop moves that
  iterator on in place: the next loop goes on where the last one stopped. An `advance(mutates self)` then changes the
  collection, which must be a `var`, a `mutates` parameter or a field of a mutable `self` (**E2013**, and **E3197** for a
  frozen value; an interface's requirement must be `createIterator(mutates self)`), and a loop over the same collection
  inside the body is **E3186**. An iterator that is lent only to be read, as one in a `let` field is, cannot be moved on
  (**E2013**; see [Returning a Borrowed Place](/docs/language/ownership-and-borrowing/#returning-a-borrowed-place)).
- Write `_` for a variable you do not need: `for _ in items 'loop'`, `for (key, _) in pairs 'loop'`.

## Break and Continue

```text
break              // leave the innermost loop
break 'label'      // leave the labelled enclosing loop
continue           // next iteration of the innermost loop
continue 'label'   // next iteration of the labelled enclosing loop
```

```maxon fragment
var total = 0 as Count
for i in 0 upto 3 'rows'
	for j in 0 upto 3 'cols'
		if j == 2 'skip'
			continue 'rows'
		end 'skip'

		total = total + i + j
	end 'cols'
end 'rows'
```

A label may name the construct a bare `break` or `continue` already leaves. It is needed to reach an outer
loop, including from inside a `match` arm (where a bare `break` leaves the `match`).

A jump written in a `match`'s subject, a `while`'s condition or what a `for` walks, as the `break` of a
`try` there is, belongs to what is around that statement. A `match` that a `break` leaves may be followed
by more code even where every arm returns, so a function that returns a value needs a `return` after it.

## Match Statement

`match` compares a value against patterns, one arm per line. Each arm is `pattern then <statement>` — a
single statement.

```maxon
typealias Score = int(i64.min to i64.max)

typealias Category = int(0 to 3)

function classify(n Score) returns Category
	match n 'check'
		0 then return 1
		1 to 5 then return 2
		6 upto 10 then return 3
		default then return 0
	end 'check'
end 'classify'
```

**Patterns:**

| Pattern | Matches |
|---------|---------|
| `42`, `2.5`, `"text"`, `'c'` | a single value |
| `a to b` | an inclusive range: `1 to 5` is 1 through 5 |
| `a upto b` | a range excluding `b`: `1 upto 5` is 1 through 4 |
| `min upto b`, `min to b`, `a to max` | an open-ended range: `min upto 0` is every negative value |
| `caseName` | an enum or union case (bare name, never `Type.case`) |
| `caseName(x, y)` | a union case, binding its associated values |
| `p1 or` ⏎ `p2` | any of several patterns, one per line |
| `default` | anything not matched above; must be the last arm |

Range patterns work on integers, floats and `Character`. Each bound is a
literal, or `min`/`max` for an open end. On an integer `min` and `max` are the type's own bounds; on a float or a `Character` an open end compares nothing on that side. A range covering exactly one value (`5 to 5`, `'a' upto 'b'`) is an error — write the
value. Covering a value or case twice is also an error.

A float pattern compares as `==` and `<=` do, so `0.0` matches `-0.0` and a NaN matches no pattern and reaches `default`. An integer
literal on a float subject is its double (`1 to 5`, `0 then`), and a pattern outside the range of a ranged float subject (`float(0.0 to 1.0)`)
is **E3005**, as it is for an integer. A bound of a range is held to the subject's type as a value pattern is: `-1 to 2` over a
`Count`, a `bits(64)` value or an `int(0 to u64.max)` is **E3005** at `-1`.

**Alternatives.** An arm covering several patterns joins them with `or`, **one alternative per line**; the
last alternative carries `then` and the body. Two alternatives on one line are an error.

```maxon fragment
match score 'grade'
	90 to 100 or
	85 to 89 then print("A\n")
	70 to 84 then print("B\n")
	default then print("C\n")
end 'grade'
```

**Exhaustiveness.** A match on an enum or union must name every case (**E2026** lists the missing ones).
A plain `default` arm on an enum or union is **E2046**: when a case is added later, a silent default would
absorb it. To ignore some cases, name them in an `or`-chain ending in `break`; to treat them as a bug or an
error, use `default panic("…")` or `default throws` (below). Matches on other types (integers, floats,
strings, characters) always need a `default` arm (**E2026**), whatever their patterns cover.

```maxon
enum Level
	trace
	info
	warning
	error
end 'Level'

function report(level Level)
	match level 'filter'
		error then print("error!\n")
		trace or
		info or
		warning then break
	end 'filter'
end 'report'
```

There is no range over enum or union cases (`trace to warning` is an error): a case declared inside the
span later would be absorbed without anyone deciding about it.

**Break and fallthrough.** `break` in an arm leaves the `match`; `break 'label'` leaves an enclosing loop.
`<statement> and fallthrough` runs the arm and then the next arm's body without testing its pattern:

```maxon fragment
var result = 0 as Count
match x 'cascade'
	1 then result = result + 10 and fallthrough
	2 then result = result + 20
	default then result = 100
end 'cascade'
// x == 1 gives 30, x == 2 gives 20
```

**Union payloads.** `caseName(a, b)` binds a union case's associated values for that arm, and
`caseName(mutates a, b)` lends `a` to be [changed in place](/docs/language/enums-unions/#changing-a-payload-in-place):

```maxon
typealias Amount = int(i64.min to i64.max)

union Outcome
	success(value Amount)
	failure(code Amount, message String)
	pending
end 'Outcome'

function show(r Outcome)
	match r 'handle'
		success(v) then print("ok {v}\n")
		failure(_, message) then print("failed: {message}\n")
		pending then print("waiting\n")
	end 'handle'
end 'show'
```

**Notes:**
- An arm body is one statement. Block-opening statements (`if`, `while`, `for`, a nested `match`, a
  multi-line `try`) are **E2049** — call a function instead. Every single-line `try` form is allowed.
- Arms use bare case names; `Level.trace` in an arm is **E3075**.
- Discard a binding with `_`: `pair(_, second)`. To ignore all of a case's
  payload, omit the parentheses (`success then …`).
- `and fallthrough` cannot follow `return`.

## Match Expression

A match that produces a value uses `gives` instead of `then`:

```maxon fragment
let points = match letterGrade 'convert'
	"A" gives 4
	"B" gives 3
	"C" gives 2
	default gives 0
end 'convert'
```

Every `gives` arm must produce the same type. `and fallthrough` is not allowed in a match expression, and
a match expression is no target of `break`, since every arm must yield a value or leave: a `break` in an
arm, bare or naming the expression's label, is **E2001** unless a loop or `match` statement inside the arm
takes it. A labelled `break` may leave a loop or `match` statement around the expression
(`otherwise break 'each'`).

**Diverging arms.** An arm may leave instead of producing a value, with `panic("…")` or
`throws ErrorType.case`. The result type comes from the `gives` arms; a diverging arm still counts toward
exhaustiveness. `throws` requires the enclosing function to declare that error type.

```maxon fragment
function weight(c Color) returns Amount
	return match c 'weigh'
		red panic("red has no weight")
		green gives 1
		blue gives 2
	end 'weigh'
end 'weight'
```

## Default Throws and Default Panic

`default throws ErrorType.case` and `default panic("message")` are the two `default` forms allowed on an
enum or union, in both match statements and match expressions:

- **`default throws`** throws the error when no arm matches. The enclosing function must declare
  `throws ErrorType`, and the caller handles it with `try`.
- **`default panic("…")`** stops the program with that message (see
  [Panic](/docs/language/error-handling/#panic)). Use it for cases that indicate a bug.

```maxon
typealias Amount = int(i64.min to i64.max)

union Shape
	circle(radius Amount)
	square(side Amount)
	triangle(base Amount, height Amount)
end 'Shape'

union ShapeError implements Error
	unsupported(name String)
end 'ShapeError'

function area(shape Shape) returns Amount throws ShapeError
	return match shape 'calc'
		circle(r) gives try 3 * r * r otherwise panic("overflow")
		square(s) gives try s * s otherwise panic("overflow")
		default throws ShapeError.unsupported("triangle")
	end 'calc'
end 'area'

function main() returns ExitCode
	let a = try area(Shape.square(4)) otherwise 0
	print("{a}\n") // 16
	return 0
end 'main'
```
