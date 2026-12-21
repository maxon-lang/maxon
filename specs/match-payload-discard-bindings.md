---
feature: match-payload-discard-bindings
status: experimental
keywords: [union, match, payload, discard, underscore]
category: type-system
---

# A payload binding list of `_` is accepted, whole or in part

## Documentation

An arm may bind a case's payload with a list of names, and `_` discards one slot:

- **A PARTIAL discard** (`two(_, b)`) binds `b` and ignores the first slot.
- **An ALL-DISCARD list** (`two(_, _)`, `value(_)`) is accepted too: it binds nothing, and means what the
  bare case name means. No diagnostic recommends the shorter spelling, since the generated code does not
  depend on which one is written.
- **A BARE case name** (`value then …` on a payload-carrying case) ignores the payload.
- The binding list reads the same in a `gives` (expression) arm and in a `then` (statement) arm.
- A case spelled with a KEYWORD (`end(_, _)`) is an arm, not a block closer: a keyword followed by a payload
  binding list is a case name.

## Tests

<!-- test: all-discard-two-payloads-is-accepted -->
A list in which every binding is `_` is accepted, and the arm runs as the bare case name would.
```maxon
typealias Integer = int(i64.min to i64.max)

union Container
	empty
	two(a Integer, b Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.two(1, b: 2)
	match c 'check'
		empty then return 1
		two(_, _) then return 0
	end 'check'
end 'main'
```
```exitcode
0
```

<!-- test: all-discard-in-a-gives-arm-is-accepted -->
A list of one `_` is accepted in an arm of a `match` expression, and the arm gives its value as the bare case name would.
```maxon
typealias Integer = int(i64.min to i64.max)

union Container
	empty
	value(n Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.value(42)
	let r = match c 'check'
		empty gives 1
		value(_) gives 7
	end 'check'
	print("{r}\n")
	return r as ExitCode
end 'main'
```
```stdout
7
```
```exitcode
7
```

<!-- test: all-discard-on-a-keyword-named-case-is-accepted -->
A keyword-named case with an all-discard list is read as an arm: `end(_, _)` does not close the match.
```maxon
typealias Integer = int(i64.min to i64.max)

union Kw
	alpha(n Integer)
	end(a Integer, b Integer)
end 'Kw'

function main() returns ExitCode
	let k = Kw.end(1, b: 2)
	match k 'check'
		alpha(n) then return 1
		end(_, _) then return 0
	end 'check'
end 'main'
```
```exitcode
0
```

<!-- test: partial-discard-is-legal -->
```maxon
typealias Integer = int(i64.min to i64.max)

union Container
	empty
	two(a Integer, b Integer)
end 'Container'

function main() returns ExitCode
	let c = Container.two(1, b: 2)
	match c 'check'
		empty then return 1
		two(_, b) then return try b as ExitCode otherwise panic("out of range")
	end 'check'
end 'main'
```
```exitcode
2
```

<!-- test: bare-case-name-ignores-the-payload -->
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
		value then return 7
	end 'check'
end 'main'
```
```exitcode
7
```
