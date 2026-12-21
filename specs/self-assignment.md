---
feature: self-assignment
status: stable
keywords: [assignment, diagnostics, errors]
category: diagnostics
---

# Self-Assignment

## Documentation

Assigning a variable to itself has no effect, and it is accepted: `x = x` keeps the value of `x`, whatever the type is, and
an owned value, a `String` or an array, is neither dropped nor ended twice. The compiler checks only the rules that the generated
code depends on, and this is a style rule. A scalar field assigned to itself is accepted too; a `String` or array field is
`E3186`, because the field is the target of an assignment whose value is still being computed from it.

A discard is checked: `_ =` takes a value something made, so the right-hand side holds a call, a send, an `await` or a
`panic`. A discard of a value that already exists, a literal here, is `E3067`: it does nothing, and for an owned value it
reads as a drop that does not happen.

### Example

```maxon
function main() returns ExitCode
	var x = 42 as FullRangeInt
	x = x
	return 0
end 'main'
```

```maxon
function main() returns ExitCode
	_ = 0
	return 0
end 'main'
```
```maxoncstderr
error E3067: specs/self-assignment/docs-example-2.maxon:3:2: '_ =' of a value that already exists does nothing: it neither uses the value nor ends it, and an owned value lives on until its scope ends. Delete the line for a plain value; to end an owned one, pass it to a function that consumes it, close it if it is linear, or let its scope end
```

## Tests

<!-- test: self-assignment.basic -->
Assigning an owned value to itself leaves it whole: the `String` is not dropped before it is read.
```maxon
function main() returns ExitCode
	let n = 3
	var s = "item {n}"
	s = s
	print(s)
	return 0
end 'main'
```
```stdout
item 3
```
```exitcode
0
```

<!-- test: self-assignment.different-var -->
```maxon

function main() returns ExitCode
	var x = 10 as FullRangeInt
	let y = 20
	x = y
	return x
end 'main'
```
```exitcode
20
```

<!-- test: self-assignment.expr-not-flagged -->
```maxon

function main() returns ExitCode
	var x = 10 as FullRangeInt
	x = x + 1
	return x
end 'main'
```
```exitcode
11
```

<!-- test: self-assignment.field-self-assign -->
Assigning a scalar field to itself leaves the field as it was.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	var p = Point.create(1, y: 2)
	p.x = p.x
	print("{p.x} {p.y}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: self-assignment.error.field-self-assign-of-an-owned-field -->
Assigning an owned field to itself is refused: the field is the target of an assignment whose value is still being computed from it.
```maxon
type Item
	export var name as String

	static function create(consumes name String) returns Self
		return Self{name: name}
	end 'create'
end 'Item'

function main() returns ExitCode
	let n = 3
	var p = Item.create("item number {n} is long enough to be on the heap")
	p.name = p.name
	print(p.name)
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:13:13: 'p.name' is the target of an assignment whose value is still being computed, and this changes it; compute the value into a variable first
```

<!-- test: self-assignment.discard-literal -->
```maxon

function main() returns ExitCode
	_ = 0
	return 0
end 'main'
```
```maxoncstderr
error E3067: <fragment>:4:2: '_ =' of a value that already exists does nothing: it neither uses the value nor ends it, and an owned value lives on until its scope ends. Delete the line for a plain value; to end an owned one, pass it to a function that consumes it, close it if it is linear, or let its scope end
```
