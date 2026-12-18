---
title: Patterns & Common Errors
description: Common code patterns, compile-time and runtime error examples, and best practices for writing Maxon.
sidebar:
  order: 17
---

## Common Patterns

### Program Template

```maxon
function main() returns ExitCode
	print("Hello, world!\n")
	return 0
end 'main'
```

### Loop With an Early Exit

```maxon
function main() returns ExitCode
	var i = 0 as Count
	while true 'forever'
		if i >= 3 'done'
			break
		end 'done'
		print("{i}\n")
		i = i + 1
	end 'forever'
	return 0
end 'main'
```

### Iterating With an Index

```maxon
function main() returns ExitCode
	let names = ["ada", "alan", "grace"]
	for (i, name) in names.enumerated() 'each'
		print("{i}: {name}\n")
	end 'each'
	return 0
end 'main'
```

### Recursion

```maxon
typealias Operand = int(i64.min to i64.max)

function factorial(n Operand) returns Operand
	if n <= 1 'base'
		return 1
	end 'base'
	return try n * factorial(n - 1) otherwise panic("overflow")
end 'factorial'

function main() returns ExitCode
	print("{factorial(5)}\n") // 120
	return 0
end 'main'
```

### Building a String

`String` has no `+` and no `append`; interpolate, and assign the result back to build in place:

```maxon
function main() returns ExitCode
	var csv = ""
	for n in 1 to 3 'each'
		csv = "{csv}{n},"
	end 'each'
	print("{csv}\n") // 1,2,3,
	return 0
end 'main'
```

### A Lookup With a Fallback

```maxon
typealias Age = int(0 to 150)

typealias Ages = Map with (String, Age)

function main() returns ExitCode
	var ages = Ages.create()
	ages.upsert("ada", value: 36)
	let known = try ages.get("ada") otherwise 0
	let unknown = try ages.get("bob") otherwise 0
	print("{known} {unknown}\n") // 36 0
	return 0
end 'main'
```

### A Factory That Validates

```maxon
typealias Percent = int(0 to 100)

enum PercentError implements Error
	outOfRange
end 'PercentError'

type Progress
	export let done as Percent

	static function create(done Percent) returns Self
		return Self{done: done}
	end 'create'

	static function parse(text String) returns Self throws PercentError
		let value = try int.fromString(text) otherwise throw PercentError.outOfRange
		if value < 0 or value > 100 'range'
			throw PercentError.outOfRange
		end 'range'
		return Self{done: value as Percent}
	end 'parse'
end 'Progress'

function main() returns ExitCode
	let p = try Progress.parse("42") otherwise Progress.create(0)
	print("{p.done}%\n") // 42%
	return 0
end 'main'
```

## Common Errors

### Compile-Time Errors

A compile reports every independent error in the program at once. An error that follows from another is
covered by it: a call to a function whose declaration was refused, an argument typed by that function's
result, a closure written for its parameter, a conformance a refused `extension` would supply, or a use
of a binding whose initializer was refused, is reported through that refusal. A parse error abandons the
function body, initializer, member or declaration it is in, and the rest of its file is checked: a type,
union, interface or extension keeps its other members, and a use of the abandoned one, or a conformance
it was to supply, is reported through that error. One inside a
generic function's body, or one that leaves the file's block structure unreadable, fails the whole file. A
generic function's body is parsed for each instantiation, so it is checked once something instantiates it;
a generic type's methods are parsed with the type. An
abandoned body is unknown: what it waits for, writes and returns fits every check made of its callers and
its results. A type name that denotes nothing is reported where it is written, and a value of that type
is unresolved, so each use of it is covered by that report. An error inside one method's body covers that
method, and the rest of its type is checked. Dropped promises (**E3212**, **E3213**), target
refusals and the checks made while generating code are reported once the program has no other error, so
fixing every reported error can surface more.

Each example below is refused with the diagnostic shown.

**Type mismatch**

```maxon error
let x = 5 + "string" // E2004: Cannot operate on int and String
```

**Missing return**

```maxon error
function compute() returns Tally
	print("working
")
end 'compute' // E3013: missing return statement: 'compute'
```

**Assigning to a `let`, or changing what it holds**

```maxon error
let x = 5
x = 10 // E2013: 'x' is a let and cannot be reassigned
```

**A `var` started from a bare number**

```maxon error
var total = 0 // E2004: A var cannot start from a bare number: write 'var name = expr as Type'.
```

**A value that stands alone as a statement**

```maxon error
let z = 3
z // E2001: only a call can stand alone as a statement; bind the value with 'let', or discard it with '_ ='
```

**A missing `try`**

```maxon error
let d = parseDigit("7") // E3057: throwing function requires try: 'parseDigit'
```

**An arithmetic operation that can fail, with no `try`**

```maxon error
function bump(s Score) returns Score
	return s + 1 // E3057: the result of '+' may be above the maximum of Score, 100; handle the failure with 'try', or check the operands first with an 'if' that rules it out
end 'bump'
```

**Using a moved value**

```maxon error
var a = Point.create(1)
var b = a
print("{a.x}
") // E3102: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment
```

**Reaching raw memory from a program**

```maxon error
let pid = __Builtins.currentProcessId() // E3185: call to '__Builtins.currentProcessId' from outside the library tiers: ... use 'Process.id()'
```

**A bare primitive type**

```maxon error
function half(n int) returns int // E3005: Cannot use bare 'int' as a type. Define a typealias with range constraints, e.g., typealias MyInt = int(0 to 100)
```

**Mixing typealiases**

```maxon error
let bad = score + meters // E3005: operator '+' requires both operands to be the same type: 'Score' and 'Meters' are different typealiases — cast one side with 'as'
```

**A mismatched block label**

```maxon error
match x 'check'
	1 then print("one
")
	default then print("other
")
end 'wrong' // E2008: Mismatched end label: expected 'check', got 'wrong'
```

**An empty block**

```maxon error
if x > 0 'check'
end 'check' // E3082: empty block: 'check'
```

A block holding only a comment is empty too.

**A non-exhaustive match**

```maxon error
match level 'filter'
	error then print("error!
")
end 'filter' // E2026: match on enum 'Level' is not exhaustive, missing: trace, info
```

### Run-Time Behavior

Nothing in Maxon is undefined behaviour. An operation that can fail is covered by a `try` or proven safe at compile time (see [Range Checks](/docs/language/ranged-typealiases/#range-checks)), so the events below are what is left at run time:

| Event | Behavior |
|-------|----------|
| `panic("…")` | the program prints `panic at <file>:<line>: <message>` to stderr and exits with code **2** |
| a green-thread stack past 1 GiB, or a recursion that overflows an OS stack | a panic: `stack overflow` |
| an index that may be past the end of a collection | `get`/`set` throw `ArrayError.indexOutOfBounds`, handled with `try`; an index the compiler proves inside needs no `try` |
| division or `mod` by zero, an integer result outside its range | throws `ArithmeticError`, handled with `try` |
| a second green thread calling `Scheduler.quiesce()` while another is waiting in it | `fatal error: runtime abort 123 (schedulerQuiesceWaiterTaken)` and exit code **2** |
| a broken runtime invariant — a bug in the compiler or its runtime | the program prints `fatal error: <reason>` to stderr and exits with code **2** |
| deadlock | `fatal error: all green threads are asleep - deadlock!`, a blank line and a line for each green thread that waits, naming what it waits for (`main awaits a reply of Keeper.later`), and exit code **2** |

`maxon execute` and `maxon test` report these exit codes; see the [CLI reference](/docs/cli/).

## Best Practices for AI Agents

These rules cover the mistakes code generators make most often when writing Maxon.

1. **Label every block and repeat the label on `end`.** `if x > 0 'positive'` … `end 'positive'`. Choose
   labels that say what the block does.

2. **Never use bare `int` or `float` in a declaration.** Declare a typealias named for the purpose and use
   it for parameters, returns, fields and type arguments:

   ```maxon
   typealias Tally = int(0 to u64.max)

   typealias TallyArray = Array with Tally
   ```

3. **Pass the first argument positionally and name the rest.** `connect("localhost", port: 8080)`. The
   first argument may be named only when its parameter has a default.

4. **Construct records through a static factory.** `Point{x: 1}` is legal only inside `Point`'s own body;
   elsewhere call `Point.create(1)`.

5. **Prefer `let`.** Make a name a `var` only when it is reassigned: writing through a name (`push`, a field store)
   is not a reassignment. The compiler reports neither a `var` that is never reassigned nor a name that is never used,
   so this is the author's discipline; write `_` for a value you do not need.

6. **Handle every throwing call.** Write `try call() otherwise <fallback>`, `otherwise panic("why")` when
   failure is impossible, or a bare `try` inside a function that `throws` the same error type.

7. **Access collections through methods, with `try`.** There is no `items[i]`:

   ```maxon fragment
   let value = try items.get(index) otherwise 0
   ```

8. **Guard divisions.** Use `try (a / b) otherwise …`, or give the divisor a range that excludes zero.

9. **Build strings with interpolation.** `"{name}: {count}"`; there is no `+` on `String`.

10. **Match exhaustively.** Name every enum or union case; put several on one arm with `or`, one per line;
    use `default panic("…")` or `default throws` instead of a plain `default`.

11. **Cast between typealiases explicitly.** Two different aliases never mix; write `value as Target`.

12. **Use `clone()` for an independent copy.** Assigning a record shares it.

13. **Keep tests in `*.maxtest` files.** A test body calls assertions without `try`:

    ```maxon
    test 'adds two numbers'
    	Expect.equal(2 + 2, expected: 4)
    end 'adds two numbers'
    ```
