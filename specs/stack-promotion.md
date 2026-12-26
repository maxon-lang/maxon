---
feature: stack-promotion
status: experimental
keywords: [stack, allocation, escape-analysis, optimization]
category: optimization
---

# Stack Promotion for Structs

## Documentation

A record that does not outlive its function may live in the function's frame, and a record that does outlive it is
heap storage. Each case pins its exit code, and the cases that count allocations pin the counts; `specs/stack-promotion-escape.md`
pins the routes by which a record leaves its function.

## Tests

## Tests

<!-- test: stack-local-primitive-struct -->
A record of two integer fields, built and read in one function: the fields read back as built.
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
	let p = Point.create(10, y: 20)
	return try p.x + p.y otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: stack-local-field-mutation -->
A record's field written after construction reads back as written.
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
	p.x = 100
	return p.x
end 'main'
```
```exitcode
100
```

<!-- test: stack-when-aliased -->
A record moved to a second name with `let b = a` reads back through the new name.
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
	return try b.x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: stack-when-passed-to-readonly-function -->
A record handed to a function that only reads it reads back as built.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function readX(p Point) returns Integer
	return p.x
end 'readX'

function main() returns ExitCode
	let p = Point.create(42, y: 0)
	return try readX(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: heap-when-stored-in-container -->
A record pushed into an array reads back from the array as built.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemArray = Array with Item

function main() returns ExitCode
	var arr = ItemArray.create(0)
	let item = Item.create(7)
	arr.push(item)
	let got = arr.get(0)
	return try got.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: heap-when-returned -->
A record returned from a function reads back as built.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function makePoint(x Integer, y Integer) returns Point
	return Point.create(x, y: y)
end 'makePoint'

function main() returns ExitCode
	let p = makePoint(5, y: 10)
	return try p.x as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-var-handed-to-a-mutable-value-parameter-costs-no-allocation -->
`bump` reassigns its parameter, so `count` lives in a parameter cell. The cell never outlives the call and nothing captures it, so it is frame storage: the thread makes no allocation at all.

```maxon
typealias Count = int(0 to 1000)

function bump(mutates count Count) returns Count
	count = try count + 1 otherwise panic("out of range")
	return count
end 'bump'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	var count = 1 as Count
	let first = bump(count)
	let second = bump(count)
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("out of range")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("out of range")
	print("{first} {second} {count} {allocs} {frees}\n")
	return 0
end 'main'
```
```stdout
2 3 3 0 0
```
```exitcode
0
```

<!-- test: a-var-captured-by-a-closure-and-handed-by-reference-keeps-its-heap-cell -->
The closure holds the cell's address after `bump` returns, so the cell is heap storage: it is allocated and freed, and the counts balance.

```maxon
typealias Count = int(0 to 1000)

function bump(mutates count Count) returns Count
	count = try count + 1 otherwise panic("out of range")
	return count
end 'bump'

function main() returns ExitCode
	let liveBefore = HeapStats.allocationsLive()
	var count = 1 as Count
	let first = bump(count)
	let read = function() gives count
	let second = read()
	let live = try HeapStats.allocationsLive() - liveBefore otherwise panic("out of range")
	print("{first} {second} {live > 0}\n")
	return 0
end 'main'
```
```stdout
2 2 true
```
```exitcode
0
```

<!-- test: a-cell-lent-to-a-coroutine-stays-in-the-callers-frame -->
`async` hands the coroutine the caller's own cell for a `mutates` parameter. The cell lies in the area of the caller's stack, which never moves though the stack may, and allocates nothing: no allocation is live after the await, and the coroutine's write is the caller's `count`.

```maxon
typealias Count = int(0 to 1000)

function bump(mutates count Count) returns Count
	Scheduler.yield()
	count = try count + 1 otherwise panic("out of range")
	return count
end 'bump'

function main() returns ExitCode
	let liveBefore = HeapStats.allocationsLive()
	var count = 1 as Count
	let pending = async bump(count)
	let result = await pending
	let live = try HeapStats.allocationsLive() - liveBefore otherwise panic("out of range")
	print("{result} {count} {live}\n")
	return 0
end 'main'
```
```stdout
2 2 0
```
```exitcode
0
```
