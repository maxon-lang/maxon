---
feature: stack-promotion-escape
status: experimental
keywords: [stack, allocation, escape-analysis, optimization, memory-safety]
category: optimization
---

# Stack Promotion: the escape routes, as behaviour

## Documentation

A record that does not outlive the function that builds it may live in that function's frame. A record that does outlive
it must not: a wrong choice is not a slow program, it is a dangling pointer, and nothing else would report it. These cases
pin the behaviour: each program's exit code is what it is only if the record is still intact where the program reads it,
and each pins `exitcode`, never stdout alone, because an unpinned exit code leaves the leak gate disarmed and a leak is how
a wrong choice shows up when it does not corrupt anything outright.

The first group builds records that stay in their function and reads them back whole. The second group names one way a record
leaves its function each: merged by a branch, handed to a callee that keeps a copy, stored into a field of a record the caller
owns, pushed into an array, captured by a closure that is returned. Each program calls a function that fills the frame the
building function used, so a record left in a dead frame reads back wrong.

A record captured by a closure is stored into the closure's own record, and a closure may be returned or stored, so the captured
record can outlive the frame that built it.

A green thread's stack grows by being copied. A record of a frame whose address something else holds lies in the stack's
area, which never moves, so it keeps that address through a deep recursion.

## Tests

### A record that stays in its function

<!-- test: promoted-record-in-a-loop-reuses-one-slot -->
A record built inside a loop is read in the same iteration that built it, and each iteration's record is as the loop wrote it: the program sums the two fields of each of six records.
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
	var total = 0 as Integer
	for i in 0 upto 6 'each'
		let p = Point.create(i, y: i + 1)
		total = try total + p.x + p.y otherwise panic("out of range")
	end 'each'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
36
```

<!-- test: promoted-record-reads-back-every-field -->
A record's fields all hold what its construction wrote: four fields with distinct bit values are read back and summed, so a field left unwritten or read from the wrong place is a wrong exit code.
```maxon
typealias Integer = int(i64.min to i64.max)

type Quad
	export var a as Integer
	export var b as Integer
	export var c as Integer
	export var d as Integer

	static function create(a Integer, b Integer, c Integer, d Integer) returns Self
		return Self{a: a, b: b, c: c, d: d}
	end 'create'
end 'Quad'

function main() returns ExitCode
	let q = Quad.create(1, b: 2, c: 4, d: 8)
	return try q.a + q.b + q.c + q.d otherwise panic("out of range")
end 'main'
```
```exitcode
15
```

<!-- test: promoted-record-survives-register-pressure -->
A record that stays live while the function holds enough other values to spill keeps its fields: sixteen values are live at once beside the record, and the sum reads them all back.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function spread(seed Integer) returns Integer
	let p = Point.create(1000, y: 2000)
	let v0 = try seed + 1 otherwise panic("out of range")
	let v1 = try seed + 2 otherwise panic("out of range")
	let v2 = try seed + 3 otherwise panic("out of range")
	let v3 = try seed + 4 otherwise panic("out of range")
	let v4 = try seed + 5 otherwise panic("out of range")
	let v5 = try seed + 6 otherwise panic("out of range")
	let v6 = try seed + 7 otherwise panic("out of range")
	let v7 = try seed + 8 otherwise panic("out of range")
	let v8 = try seed + 9 otherwise panic("out of range")
	let v9 = try seed + 10 otherwise panic("out of range")
	let v10 = try seed + 11 otherwise panic("out of range")
	let v11 = try seed + 12 otherwise panic("out of range")
	let v12 = try seed + 13 otherwise panic("out of range")
	let v13 = try seed + 14 otherwise panic("out of range")
	let v14 = try seed + 15 otherwise panic("out of range")
	let v15 = try seed + 16 otherwise panic("out of range")
	let total = try v0 + v1 + v2 + v3 + v4 + v5 + v6 + v7 + v8 + v9 + v10 + v11 + v12 + v13 + v14 + v15 otherwise panic("out of range")
	return try total + p.x + p.y otherwise panic("out of range")
end 'spread'

function main() returns ExitCode
	return try spread(0) - 3094 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### A record that leaves its function, one way each

<!-- test: escape-across-a-branch-merge -->
Two records merged by a branch reach one binding, and the one that is dropped is the one the branch chose: `pick(false)` reads the first record, `pick(true)` the second, and the program ends with no leak.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function pick(other bool) returns Integer
	var p = Point.create(11, y: 2)
	if other 'takeTheOther'
		p = Point.create(31, y: 4)
	end 'takeTheOther'
	return p.x
end 'pick'

function main() returns ExitCode
	return try pick(false) + pick(true) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: escape-into-a-retaining-callee -->
A record handed to a callee that returns a copy of it is still the caller's own afterwards: the two records and their copies are read back, 18 in all, and the program ends with no leak.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function keep(p Point) returns Point
	return p.clone()
end 'keep'

function main() returns ExitCode
	let a = Point.create(3, y: 4)
	let b = Point.create(5, y: 6)
	let ka = keep(a)
	let kb = keep(b)
	return try ka.x + ka.y + kb.x + kb.y otherwise panic("out of range")
end 'main'
```
```exitcode
18
```

<!-- test: escape-into-a-parameters-field -->
A record stored into a field of a record its caller owns outlives the function that built it. `churn` is called between the store and the read so that the frame the building function used has been reused by then: the read still gives 11.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function churn(seed Integer) returns Integer
	let v0 = try seed + 1 otherwise panic("out of range")
	let v1 = try seed + 2 otherwise panic("out of range")
	let v2 = try seed + 3 otherwise panic("out of range")
	let v3 = try seed + 4 otherwise panic("out of range")
	let v4 = try seed + 5 otherwise panic("out of range")
	let v5 = try seed + 6 otherwise panic("out of range")
	let v6 = try seed + 7 otherwise panic("out of range")
	let v7 = try seed + 8 otherwise panic("out of range")
	let v8 = try seed + 9 otherwise panic("out of range")
	let v9 = try seed + 10 otherwise panic("out of range")
	let v10 = try seed + 11 otherwise panic("out of range")
	let v11 = try seed + 12 otherwise panic("out of range")
	let v12 = try seed + 13 otherwise panic("out of range")
	let v13 = try seed + 14 otherwise panic("out of range")
	let v14 = try seed + 15 otherwise panic("out of range")
	let v15 = try seed + 16 otherwise panic("out of range")
	return try v0 + v1 + v2 + v3 + v4 + v5 + v6 + v7 + v8 + v9 + v10 + v11 + v12 + v13 + v14 + v15 otherwise panic("out of range")
end 'churn'

type Keeper
	export var point as Point

	static function create() returns Self
		return Self{point: Point.create(0, y: 0)}
	end 'create'
end 'Keeper'

function stash(mutates keeper Keeper)
	let p = Point.create(11, y: 22)
	keeper.point = p
end 'stash'

function main() returns ExitCode
	var keeper = Keeper.create()
	stash(keeper)
	let noise = churn(1000)
	return try (keeper.point.x if noise > 0 else 1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: escape-into-a-container -->
A record pushed into an array outlives the function that built it. `churn` is called between the push and the read so that the building function's frame has been reused by then: the read still gives 42.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemArray = Array with Item

function churn(seed Integer) returns Integer
	let v0 = try seed + 1 otherwise panic("out of range")
	let v1 = try seed + 2 otherwise panic("out of range")
	let v2 = try seed + 3 otherwise panic("out of range")
	let v3 = try seed + 4 otherwise panic("out of range")
	let v4 = try seed + 5 otherwise panic("out of range")
	let v5 = try seed + 6 otherwise panic("out of range")
	let v6 = try seed + 7 otherwise panic("out of range")
	let v7 = try seed + 8 otherwise panic("out of range")
	let v8 = try seed + 9 otherwise panic("out of range")
	let v9 = try seed + 10 otherwise panic("out of range")
	let v10 = try seed + 11 otherwise panic("out of range")
	let v11 = try seed + 12 otherwise panic("out of range")
	let v12 = try seed + 13 otherwise panic("out of range")
	let v13 = try seed + 14 otherwise panic("out of range")
	let v14 = try seed + 15 otherwise panic("out of range")
	let v15 = try seed + 16 otherwise panic("out of range")
	return try v0 + v1 + v2 + v3 + v4 + v5 + v6 + v7 + v8 + v9 + v10 + v11 + v12 + v13 + v14 + v15 otherwise panic("out of range")
end 'churn'

function fill(mutates arr ItemArray)
	let item = Item.create(42)
	arr.push(item)
end 'fill'

function main() returns ExitCode
	var arr = ItemArray.create(0)
	fill(arr)
	let noise = churn(1000)
	let got = try arr.get(0) otherwise Item.create(0)
	return try (got.value if noise > 0 else 1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: escape-into-a-returned-closure -->
A record captured by a closure lives as long as the closure, which is returned. `churn` is called after the closure is made so that the frame that built it has been reused by then: calling the closure still gives 42.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Reader = function() returns Integer

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

function churn(seed Integer) returns Integer
	let v0 = try seed + 1 otherwise panic("out of range")
	let v1 = try seed + 2 otherwise panic("out of range")
	let v2 = try seed + 3 otherwise panic("out of range")
	let v3 = try seed + 4 otherwise panic("out of range")
	let v4 = try seed + 5 otherwise panic("out of range")
	let v5 = try seed + 6 otherwise panic("out of range")
	let v6 = try seed + 7 otherwise panic("out of range")
	let v7 = try seed + 8 otherwise panic("out of range")
	let v8 = try seed + 9 otherwise panic("out of range")
	let v9 = try seed + 10 otherwise panic("out of range")
	let v10 = try seed + 11 otherwise panic("out of range")
	let v11 = try seed + 12 otherwise panic("out of range")
	let v12 = try seed + 13 otherwise panic("out of range")
	let v13 = try seed + 14 otherwise panic("out of range")
	let v14 = try seed + 15 otherwise panic("out of range")
	let v15 = try seed + 16 otherwise panic("out of range")
	return try v0 + v1 + v2 + v3 + v4 + v5 + v6 + v7 + v8 + v9 + v10 + v11 + v12 + v13 + v14 + v15 otherwise panic("out of range")
end 'churn'

function makeReader(seed Integer) returns Reader
	let item = Item.create(seed)
	return function() gives item.value
end 'makeReader'

function main() returns ExitCode
	let read = makeReader(42)
	let noise = churn(1000)
	return (try read() as ExitCode otherwise panic("out of range")) if noise > 0 else 1
end 'main'
```
```exitcode
42
```

<!-- test: green-threads-disable-promotion -->
A record that is live across a deep recursion on a green thread keeps its fields, though the stack is copied to a larger one as it grows: a record whose address something holds lies in the stack's area, which never moves. `deep(400)` runs while the record is live and the result is 42.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function deep(n Integer) returns Integer
	if n <= 0 'bottom'
		return 0
	end 'bottom'
	return try 1 + deep(n - 1) otherwise panic("out of range")
end 'deep'

function onTheGreenThread() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	let p = Point.create(41, y: 1)
	let depth = deep(400)
	return try p.x + p.y - depth otherwise panic("out of range")
end 'onTheGreenThread'

function main() returns ExitCode
	let promise = async onTheGreenThread()
	return try await promise + 400 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```
