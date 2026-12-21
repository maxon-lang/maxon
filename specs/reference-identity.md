---
feature: reference-identity
status: experimental
keywords: [move, clone, copy, equality, owner, constant]
category: operators
---

# Moves and Copies of Records

## Documentation

### Overview

A value has one owner. Binding one name to another (`let b = a`) moves the value, so the first name cannot be read
afterwards (**E3102**). To get a second, independent value, copy the first with `.clone()`: a write to the copy leaves
the original as it was. Two records built by two calls are two records. The `==` operator compares **contents** (value
equality via `Equatable`); there is no operator that asks whether two names stand for one object, because a value has one
owner and no second name can.

### Rules

- A binding of a record to another name moves it; reading the old name is E3102.
- `.clone()` makes a record of its own; a write to the clone or to its source never shows in the other.
- One record handed to two parameters that only read it is read through both.
- A module-level `let` is a constant. Storing it into a container takes a copy, so a write to the stored element leaves
  the constant as it was, and a `.clone()` stored is a copy of its own as well.

## Tests

<!-- test: error.a-binding-moves-the-value-out-of-its-name -->
Binding one name to another moves the value, so the first name cannot be read afterwards: E3102.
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
	let a = Point.create(1, y: 2)
	let b = a
	return try a.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:13: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: two-calls-build-two-records -->
Two records built by two calls are two records: a write to one leaves the other as it was.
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
	let a = Point.create(1, y: 2)
	var b = Point.create(1, y: 2)
	b.x = 99
	return try a.x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: one-record-handed-twice-to-reading-parameters -->
One record handed to two reading parameters is read through both, and the parameters see the same value; a second, different record is read beside it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function total(a Box, b Box) returns Integer
	return try a.value + b.value otherwise panic("out of range")
end 'total'

function main() returns ExitCode
	let x = Box.create(42)
	let y = Box.create(7)
	let same = total(x, b: x)
	let diff = total(x, b: y)
	return try (same + diff) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
133
```

<!-- test: clone-isolates-mutation -->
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
	let a = Point.create(1, y: 2)
	var b = a.clone()
	b.x = 99
	return try a.x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: static-array-of-literals -->
An array of string literals is joined by a `for` loop and indexed with `get`, and its elements stay valid: the program
ends without a leak.
```maxon
function main() returns ExitCode
	let colors = ["red", "green", "blue"]
	var joined = ""
	for c in colors 'each'
		joined = "{joined}{c} "
	end 'each'
	let mid = try colors.get(1) otherwise "?"
	print("{joined}| {mid} | {colors.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
red green blue | green | 3
```

<!-- test: a-durable-store-of-a-constant-copies-it -->
A module-level `let` is a constant. Storing it into a container takes a copy of it, so a write to the stored element leaves the constant as it was.
```maxon
typealias Num = int(0 to 1000)

typealias NumArray = Array with Num

typealias Holder = Array with NumArray

let Anchor = NumArray.create(0)

function main() returns ExitCode
	var h = Holder.create(0)
	h.push(Anchor)
	var element = h.remove(0)
	element.push(5)
	h.push(element)
	print("{Anchor.count()} {h.count()} {h.get(0).count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 1 1
```

<!-- test: a-durable-store-of-a-cloned-constant-is-its-own-object -->
A clone of a constant is a record of its own, and the container's element is that copy: writing the stored element leaves the constant as it was.
```maxon
typealias Num = int(0 to 1000)

typealias NumArray = Array with Num

typealias Holder = Array with NumArray

let Anchor = NumArray.create(0)

function main() returns ExitCode
	var h = Holder.create(0)
	h.push(Anchor.clone())
	var element = h.remove(0)
	element.push(5)
	h.push(element)
	print("{Anchor.count()} {h.count()} {h.get(0).count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 1 1
```

<!-- test: an-immutable-container-accepts-a-constant -->
A module-level constant is pushed into an array and read back through `get`: the array holds a copy of it, and the
program answers the counts.
```maxon
typealias Num = int(0 to 1000)

typealias NumArray = Array with Num

typealias Holder = Array with NumArray

let Anchor = NumArray.create(0)

function main() returns ExitCode
	var h = Holder.create(0)
	h.push(Anchor)
	let stored = h.get(0)
	return try (h.count() as ExitCode) + (stored.count() as ExitCode) otherwise panic("out of range")
end 'main'
```
```exitcode
1
```
