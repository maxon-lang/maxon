---
feature: tuple-assign-var-target
status: stable
keywords: [tuple, assignment, destructuring, var, mutable]
category: statements
---

# Tuple Assignment — the `var` declaring target

## Documentation

`specs/tuple-assign.md` shows three shapes of target: a bare name that rebinds an existing `var`, a
`let <name>` that declares a fresh immutable binding, and `_` which discards. The compiler admits a fourth,
`var <name>`, which declares a fresh **mutable** binding at that position:

```text
(let a, var b) = pair()
b = 10
```

It is the per-element spelling of what `var (a, b) = t` already means for the declaring destructure, so
the assignment form admits it too. Refusing it would be an invented restriction.

A `var` target is a declaration like any other, so it is a writable place that is declared at that position, and it is
accepted whether or not the program ever writes it.

## Tests

`tuple-assign.md` spells its declaring target `(x, let y)` and never the `var`-qualified one, so the `var` target is
exercised only by the cases here.

<!-- test: var-target-declares-a-mutable-binding -->
The declared `b` is reassignable afterwards, which is the whole of what `var` adds over `let`.
```maxon
typealias Integer = int(i64.min to i64.max)

function pair(n Integer) returns (Integer, Integer)
	return (n, try n + 1 otherwise panic("out of range"))
end 'pair'

function main() returns ExitCode
	(let a, var b) = pair(5)
	b = try b + 10 otherwise panic("out of range")
	return try a + b otherwise panic("out of range")
end 'main'
```
```exitcode
21
```

<!-- test: var-target-beside-a-rebind -->
A `var` target sits beside a bare rebinding target in one statement: `x` already exists and is written,
`y` is declared here and then written again.
```maxon
typealias Integer = int(i64.min to i64.max)

function pair(n Integer) returns (Integer, Integer)
	return (try n * 2 otherwise panic("out of range"), try n * 3 otherwise panic("out of range"))
end 'pair'

function main() returns ExitCode
	var x = 0 as Integer
	(x, var y) = pair(7)
	y = try y - 1 otherwise panic("out of range")
	return try x + y otherwise panic("out of range")
end 'main'
```
```exitcode
34
```

<!-- test: var-target-never-reassigned-is-accepted -->
A `var` target that is never reassigned is accepted: whether a binding could be a `let` is not checked, so `(let a, var b) = pair(5)` declares `b` as it declares any `var`, and the program runs.
```maxon
typealias Integer = int(i64.min to i64.max)

function pair(n Integer) returns (Integer, Integer)
	return (n, try n + 1 otherwise panic("out of range"))
end 'pair'

function main() returns ExitCode
	(let a, var b) = pair(5)
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: var-target-in-a-loop-carries -->
A `var` target declared inside a loop body is fresh each trip, while a bare target rebinds the binding the loop carries. Both spellings in one loop, so the per-trip declaration and the carried binding are read together.
```maxon
typealias Integer = int(i64.min to i64.max)

function step(n Integer) returns (Integer, Integer)
	return (try n + 1 otherwise panic("out of range"), try n * 2 otherwise panic("out of range"))
end 'step'

function main() returns ExitCode
	var acc = 0 as Integer
	var total = 0 as Integer
	var i = 0 as Integer
	while i < 4 'loop'
		(acc, var doubled) = step(acc)
		doubled = try doubled + 1 otherwise panic("out of range")
		total = try total + doubled otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
16
```
