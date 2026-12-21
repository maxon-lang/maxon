---
feature: struct-array-get-refcount
status: experimental
keywords: [array, struct, get, ownership, try, otherwise, memory]
category: memory-safety
---

# Struct Array Get Refcount

## Documentation

`get()` on an array of structs lends the element: the array keeps owning it and the caller reads it for as long as
the array lives. A struct read in a loop inside a function, or read twice, is still valid afterwards, and under
`--count-allocations` the program frees each box exactly once.

A `try arr.get(i) otherwise <value>` merges two edges that own differently: the success edge yields a **borrow** of
an element the array owns, the error edge a **fresh owned** box. They flow into one binding, which is read after the
`try` and released once at its scope exit, so the fallback box lives until that read and is not freed on the error
edge. A fallback that is a live binding (`otherwise fallback`) merges the same way, and with an owned try-result
(`pop` moves the element out) the fallback's box moves into the merged binding: it is read through the result, and
each box is freed once on either edge.

An `otherwise` fallback that builds a temporary it does not hand back, such as `[1, 2].count()`, releases it on the
error edge only.

## Tests

<!-- test: struct-array-get-survives-scope -->
Struct elements retrieved from an array in a loop inside a function must survive after the function returns.
```maxon
typealias Integer = int(i64.min to i64.max)

type Node
	export var value as Integer
	export var next as Integer

	static function create(value Integer, next Integer) returns Self
		return Self{value: value, next: next}
	end 'create'
end 'Node'

typealias NodeArray = Array with Node

type List
	export var nodes as NodeArray
	export var head as Integer

	function pushFront(mutates self, value Integer)
		let node = Node.create(value, next: self.head)
		self.nodes.push(node)
		self.head = (self.nodes.count() as Integer) - 1
	end 'pushFront'

	function walk()
		var current = self.head
		while current != -1 'w'
			let node = try self.nodes.get(try current as ElementIndex otherwise panic("out of range")) otherwise Node.create(0, next: -1)
			current = node.next
		end 'w'
	end 'walk'

	static function create(nodes NodeArray, head Integer) returns Self
		return Self{nodes: nodes.clone(), head: head}
	end 'create'
end 'List'

function main() returns ExitCode
	var list = List.create(NodeArray.create(0), head: -1)
	list.pushFront(10)
	list.pushFront(20)
	list.walk()
	list.pushFront(30)
	let n1 = try list.nodes.get(1) otherwise Node.create(0, next: -1)
	return try n1.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
20
```

<!-- test: struct-array-get-loop-function -->
Struct elements in array survive after being read in a loop inside a standalone function.
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair
	export var a as Integer
	export var b as Integer

	static function create(a Integer, b Integer) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Pair'

typealias PairArray = Array with Pair

function sumAll(pairs PairArray) returns Integer
	var total = 0 as Integer
	for pair in pairs 'loop'
		total = try total + pair.a + pair.b otherwise panic("out of range")
	end 'loop'
	return total
end 'sumAll'

function main() returns ExitCode
	var pairs = PairArray.create(0)
	pairs.push(Pair.create(1, b: 2))
	pairs.push(Pair.create(3, b: 4))
	pairs.push(Pair.create(5, b: 6))
	let sum = sumAll(pairs)
	// After sumAll, elements should still be valid
	let p1 = pairs.get(1)
	if sum == 21 'ok'
		return try p1.a + p1.b otherwise panic("out of range")
	end 'ok'
	return 0
end 'main'
```
```exitcode
7
```

<!-- test: struct-array-get-multiple-reads -->
Multiple reads of the same struct array element in a function don't corrupt data.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var id as Integer

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'
end 'Item'

typealias ItemArray = Array with Item

function readTwice(items ItemArray) returns Integer
	let a = try items.get(0) otherwise Item.create(0)
	let b = try items.get(0) otherwise Item.create(0)
	return try a.id + b.id otherwise panic("out of range")
end 'readTwice'

function main() returns ExitCode
	var items = ItemArray.create(0)
	items.push(Item.create(21))
	let result = readTwice(items)
	let check = items.get(0)
	return try check.id + result otherwise panic("out of range")
end 'main'
```
```exitcode
63
```

<!-- test: try-otherwise-error-fallback-outlives-read -->
The `otherwise` fallback of a `try` over a borrowing accessor is a fresh owned box that must live until the merged binding is READ, not be freed on the error edge. Here index 1 is past the end (only slot 0 was pushed), so the error edge runs and the binding is the fallback `Slot.create(-7)`; `result.value` must read `-7`. What matters is that `get` takes its ERROR edge, not which failure sent it there.
```maxon
typealias Integer = int(i64.min to i64.max)

type Slot
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var arr = SlotArray.create(0)
	arr.push(Slot.create(10))
	let result = try arr.get(1) otherwise Slot.create(-7)
	return try result.value + 8 otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: otherwise-value-expression-allocates -->
The `otherwise <value>` fallback is an expression, so it may build its OWN owned temporary that it does not hand back: `[1, 2].count()` builds an array and yields a scalar. That temporary exists on the error edge only and is released there, not at the statement tail that the ok edge reaches too. The program returns the fallback's count, 2.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(10)
	arr.push(20)
	arr.push(30)
	let v = try arr.get(9) otherwise [1, 2].count() as Integer
	return try v as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: otherwise-live-binding-not-double-freed -->
When the `otherwise` fallback is a live owned BINDING that is read again after the `try`, the merged binding `r` and the source binding `fallback` must each end with a box that is dropped once: a double free exits 101 under the leak check, and `fallback` must still read `99` after the `try`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Node
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Node'

typealias NodeArray = Array with Node

function main() returns ExitCode
	var a = NodeArray.create(0)
	a.push(Node.create(10))
	let fallback = Node.create(99)
	let r = try a.get(9) otherwise fallback
	return try r.value + fallback.value otherwise panic("out of range")
end 'main'
```
```exitcode
198
```

<!-- test: otherwise-live-binding-moves-into-an-owned-result -->
The merge of an OWNED try-result (`pop` moves the element out) with a live-binding fallback. On the error edge the fallback's box is MOVED into the merged binding, and on the success edge it is dropped unused, so each box is freed exactly once on either edge: a program that freed the fallback twice on the error edge exits 101, and one that dropped it on neither leaks (exit 99). The fallback is not read after the `try`; reading it is refused, because its ownership moved to the result.
```maxon
typealias Integer = int(i64.min to i64.max)

type Node
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Node'

typealias NodeArray = Array with Node

function pick(mutates a NodeArray) returns Integer
	let fallback = Node.create(99)
	let r = try a.pop() otherwise fallback
	return r.value
end 'pick'

function main() returns ExitCode
	var empty = NodeArray.create(0)
	var full = NodeArray.create(0)
	full.push(Node.create(10))
	return try (pick(empty) + pick(full)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
109
```
