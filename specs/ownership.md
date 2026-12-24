---
feature: ownership
status: experimental
keywords: [memory, ownership, move, scope, cycle, destructor]
category: memory-safety
---

# Ownership & Memory Management

## Documentation

### One owner, freed once

A record, a union, a `String` or a container has one owner, and it is freed once, when that owner goes. No
garbage collector and no scope frame is involved.

**Rules summary:**

- `var p = Point{x: 1}` — `p` owns the value.
- `let q = p` — moves the value to `q`; `p` is not read again until it is assigned.
- `let q = p.clone()` — a second value of its own; each is freed once.
- `p = Point{x: 2}` — the old Point is dropped at once, and the new one is owned by `p`.
- Block exit — every variable declared in that block is dropped.
- Return — the returned value moves to the caller.
- Struct field assignment — drops the old field value and moves the new one in.
- Container `push` — moves the element in; the container owns it.
- Container `remove` or `pop` — moves the element out to the caller.
- Container overwrite (`set`) — drops the old element and moves the new one in.
- `clear()` and a container freed at scope exit — drop all elements.

### Cycles

A value has one owner, so a type may hold itself, and a tree of such values is freed from its root down. A type that
holds itself must be one a value of which can exist: a union needs a case that holds none of it, and a container, an
interface value or a function value holds it without needing one. Where making a value needs another of the same type
first, the compiler reports `E4014` with the path back to it.

## Tests

<!-- test: local-struct-freed -->
Struct created and used inside a function; no leaks.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function testLocal()
	let p = Point.create(1, y: 2)
	print("{p.x}\n")
end 'testLocal'

function main() returns ExitCode
	testLocal()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: local-alias -->
A clone is a second value of its own; each of the two is freed once when the scope ends.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function testAlias()
	let p = Point.create(3, y: 4)
	let q = p.clone()
	print("{q.x}\n")
	print("{p.y}\n")
end 'testAlias'

function main() returns ExitCode
	testAlias()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
4
```

<!-- test: reassignment-frees-old -->
Reassigning a var decrefs the old object; new object lives until block exit.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function testReassign()
	var x = Box.create(1)
	x = Box.create(2)
	print("{x.value}\n")
end 'testReassign'

function main() returns ExitCode
	testReassign()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: nested-block-frees -->
Struct created inside an if-block is freed when that block exits.
```maxon
typealias Integer = int(i64.min to i64.max)

type Widget
	export var id as Integer

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'
end 'Widget'

function testNestedBlock(cond bool)
	var result = 0 as Integer
	if cond 'check'
		let w = Widget.create(42)
		result = w.id
	end 'check'
	print("{result}\n")
end 'testNestedBlock'

function main() returns ExitCode
	testNestedBlock(true)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: return-local-struct -->
Returning a struct moves it to the caller, which frees it at its own scope exit.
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
	let p = Point.create(x, y: y)
	return p
end 'makePoint'

function main() returns ExitCode
	let p = makePoint(10, y: 20)
	print("{p.x}\n")
	print("{p.y}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
```

<!-- test: return-container-element-get -->
Returning a container element (`get`) keeps the element alive past container scope.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemArray = Array with Item

function getFirst(arr ItemArray) returns Item
	let elem = try arr.get(0) otherwise Item.create(-1)
	return elem.clone()
end 'getFirst'

function main() returns ExitCode
	var arr = ItemArray.create(0)
	arr.push(Item.create(99))
	let result = getFirst(arr)
	print("{result.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99
```

<!-- test: return-container-element-remove -->
Removing and returning an element moves it to the caller.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemArray = Array with Item

function popFirst(mutates arr ItemArray) returns Item throws ArrayError
	return try arr.remove(0)
end 'popFirst'

function main() returns ExitCode
	var arr = ItemArray.create(0)
	arr.push(Item.create(77))
	arr.push(Item.create(88))
	let first = try popFirst(arr) otherwise 'err'
		return 99
	end 'err'
	print("{first.value}\n")
	print("{arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
77
1
```

<!-- test: return-struct-with-field-ref -->
Returning a struct whose field references another heap object keeps that object alive.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	static function create(inner Inner) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function makeOuter(v Integer) returns Outer
	let inner = Inner.create(v)
	let outer = Outer.create(inner)
	return outer
end 'makeOuter'

function main() returns ExitCode
	let o = makeOuter(55)
	print("{o.inner.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
55
```

<!-- test: return-param-borrow -->
Returning a field from a parameter; parameter outlives the call so the field stays valid.
```maxon
typealias Integer = int(i64.min to i64.max)

type Data
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Data'

type Wrapper
	export var data as Data

	static function create(data Data) returns Self
		return Self{data: data.clone()}
	end 'create'
end 'Wrapper'

function extractData(w Wrapper) returns Data
	return w.data.clone()
end 'extractData'

function main() returns ExitCode
	let d = Data.create(42)
	let w = Wrapper.create(d)
	let result = extractData(w)
	print("{result.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: container-push-incref -->
After pushing a struct into a container, the element stays alive past the push site's scope.
```maxon
typealias Integer = int(i64.min to i64.max)

type Node
	export var id as Integer

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'
end 'Node'

typealias NodeArray = Array with Node

function main() returns ExitCode
	var arr = NodeArray.create(0)
	var count = 0 as Count
	if true 'scope'
		let n = Node.create(10)
		arr.push(n)
		count = arr.count()
	end 'scope'
	print("{count}\n")
	let elem = try arr.get(0) otherwise Node.create(-1)
	print("{elem.id}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
10
```

<!-- test: container-remove-decref -->
Removing an element and assigning it to a var; var owns it and frees it at scope exit.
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
	arr.push(Item.create(1))
	arr.push(Item.create(2))
	arr.push(Item.create(3))
	let removed = arr.remove(1)
	print("{removed.value}\n")
	print("{arr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
2
```

<!-- test: container-push-remove-cycle -->
Many push/remove cycles with no leaks.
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
	var i = 0 as Integer
	while i < 10 'push'
		arr.push(Item.create(i))
		i = i + 1
	end 'push'
	var total = 0 as Integer
	while arr.count() > 0 'remove'
		let elem = arr.remove(0)
		total = try total + elem.value otherwise panic("out of range")
	end 'remove'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
45
```

<!-- test: container-overwrite-decrefs-old -->
Setting an element at an existing index drops the old element.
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
	arr.push(Item.create(100))
	arr.set(0, value: Item.create(200))
	let elem = arr.get(0)
	print("{elem.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
200
```

<!-- test: container-freed-decrefs-elements -->
When a container goes out of scope all its elements are freed.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemArray = Array with Item

function fillArray() returns Integer
	var arr = ItemArray.create(0)
	arr.push(Item.create(1))
	arr.push(Item.create(2))
	arr.push(Item.create(3))
	return arr.count()
end 'fillArray'

function main() returns ExitCode
	let count = fillArray()
	print("{count}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: struct-field-assign-incref -->
Storing a clone of a struct in a field: the outer and the inner are separate values and both live until scope exit.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	static function create(inner Inner) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let inner = Inner.create(7)
	let outer = Outer.create(inner)
	print("{outer.inner.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: struct-field-overwrite -->
Overwriting a struct field drops the old value and moves the new value in.
```maxon
typealias Integer = int(i64.min to i64.max)

type Data
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Data'

type Container
	export var data as Data

	function setData(mutates self, newData Data)
		data = newData.clone()
	end 'setData'

	static function create(data Data) returns Self
		return Self{data: data.clone()}
	end 'create'
end 'Container'

function main() returns ExitCode
	let old = Data.create(10)
	var c = Container.create(old)
	c.setData(Data.create(20))
	print("{c.data.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
20
```

<!-- test: list-prepend-moves-the-value-in -->
Prepending a struct to a `List` moves it in; the list owns the value and holds one element.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemList = List with Item

function main() returns ExitCode
	var list = ItemList.create()
	list.prepend(Item.create(99))
	let first = try list.first() otherwise panic("empty")
	print("{first.value}\n")
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99
1
```

<!-- test: list-remove-and-discard-frees-the-value -->
Removing an element from a `List` and discarding the result frees the value; the list is empty.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemList = List with Item

function main() returns ExitCode
	var list = ItemList.create()
	list.prepend(Item.create(50))
	_ = try list.removeFirst() otherwise panic("empty")
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: list-clear-drops-all-values -->
Clearing a `List` drops every element; each value is freed once.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemList = List with Item

function main() returns ExitCode
	var list = ItemList.create()
	list.prepend(Item.create(1))
	list.append(Item.create(2))
	list.append(Item.create(3))
	list.clear()
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: by-reference-container-push-local -->
Pushing a local struct into a `mutates` container parameter keeps it alive beyond the local scope.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemArray = Array with Item

function pushLocal(mutates kept ItemArray)
	let item = Item.create(123)
	kept.push(item)
end 'pushLocal'

function main() returns ExitCode
	var globalArr = ItemArray.create(0)
	pushLocal(globalArr)
	let elem = try globalArr.get(0) otherwise Item.create(-1)
	print("{elem.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
123
```

<!-- test: container-remove-frees -->
Removing from a container transfers ownership; element freed at scope exit.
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
	var globalArr = ItemArray.create(0)
	globalArr.push(Item.create(10))
	globalArr.push(Item.create(20))
	let removed = globalArr.remove(0)
	print("{removed.value}\n")
	print("{globalArr.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
1
```

<!-- test: container-many-push-remove -->
Many push/remove cycles on a container leave no leaks.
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
	var globalArr = ItemArray.create(0)
	var i = 0 as Integer
	while i < 20 'push'
		globalArr.push(Item.create(i))
		i = i + 1
	end 'push'
	var total = 0 as Integer
	while globalArr.count() > 0 'remove'
		let elem = globalArr.remove(0)
		total = try total + elem.value otherwise panic("out of range")
	end 'remove'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
190
```

<!-- test: if-then-block-cleanup -->
A struct created in an if-block is freed when the block exits.
```maxon
typealias Integer = int(i64.min to i64.max)

type Widget
	export var id as Integer

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'
end 'Widget'

function main() returns ExitCode
	var result = 0 as Integer
	if true 'check'
		let w = Widget.create(5)
		result = w.id
	end 'check'
	print("{result}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: if-else-both-assign -->
Both branches of an if/else assign to an outer var; the correct value survives.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function choose(flag bool) returns Integer
	var result = Box.create(0)
	if flag 'branch'
		result = Box.create(1)
	end 'branch'
	if flag == false 'branch2'
		result = Box.create(2)
	end 'branch2'
	return result.value
end 'choose'

function main() returns ExitCode
	print("{choose(true)}\n")
	print("{choose(false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
2
```

<!-- test: while-loop-iteration-cleanup -->
A struct created each loop iteration is freed before the next iteration begins.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var val as Integer

	static function create(val Integer) returns Self
		return Self{val: val}
	end 'create'
end 'Counter'

function main() returns ExitCode
	var total = 0 as Integer
	var i = 0 as Integer
	while i < 5 'loop'
		let c = Counter.create(i)
		total = try total + c.val otherwise panic("out of range")
		i = i + 1
	end 'loop'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
```

<!-- test: for-loop-elem-borrow -->
The for-loop element is lent to the body on each iteration; no leaks.
```maxon
typealias Integer = int(i64.min to i64.max)

type Score
	export var points as Integer

	static function create(points Integer) returns Self
		return Self{points: points}
	end 'create'
end 'Score'

typealias ScoreArray = Array with Score

function main() returns ExitCode
	var scores = ScoreArray.create(0)
	scores.push(Score.create(10))
	scores.push(Score.create(20))
	scores.push(Score.create(30))
	var total = 0 as Integer
	for s in scores 'loop'
		total = try total + s.points otherwise panic("out of range")
	end 'loop'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
60
```

<!-- test: match-case-cleanup -->
A struct created in a match arm is freed when the arm's block exits.
```maxon
typealias Integer = int(i64.min to i64.max)

enum Color
	red
	blue
end 'Color'

type Paint
	export var id as Integer

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'
end 'Paint'

function main() returns ExitCode
	let c = Color.red
	var result = 0 as Integer
	var p = Paint.create(0)
	match c 'pick'
		red then p = Paint.create(7)
		blue then p = Paint.create(0)
	end 'pick'
	result = p.id
	print("{result}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: break-cleanup -->
A struct created before a break is freed when the break exits the loop block.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var val as Integer

	static function create(val Integer) returns Self
		return Self{val: val}
	end 'create'
end 'Counter'

function main() returns ExitCode
	var total = 0 as Integer
	var i = 0 as Integer
	while i < 5 'loop'
		let c = Counter.create(i)
		if i == 3 'brk'
			total = try total + c.val otherwise panic("out of range")
			break
		end 'brk'
		total = try total + c.val otherwise panic("out of range")
		i = i + 1
	end 'loop'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: continue-cleanup -->
A struct created before a continue is freed before the loop restarts.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

function main() returns ExitCode
	var total = 0 as Integer
	var i = 0 as Integer
	while i < 5 'loop'
		let item = Item.create(i)
		i = i + 1
		if item.value == 2 'skip'
			continue
		end 'skip'
		total = try total + item.value otherwise panic("out of range")
	end 'loop'
	// 0+1+3+4 = 8
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8
```

<!-- test: closure-env-freed -->
A closure is freed at block exit like any other value, together with what it owns.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias FnTypeAlias1 = function(Integer) returns Integer

function apply(f FnTypeAlias1, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let offset = 5
	let result = apply(function(n Integer) gives try n + offset otherwise panic("out of range"), x: 10)
	print("{result}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
15
```

<!-- test: closure-captures-borrow -->
A closure that reads a struct variable it captures; the original var still owns the struct.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias FnTypeAlias1 = function(Integer) returns Integer

type Config
	export var level as Integer

	static function create(level Integer) returns Self
		return Self{level: level}
	end 'create'
end 'Config'

function apply(f FnTypeAlias1, x Integer) returns Integer
	return f(x)
end 'apply'

function main() returns ExitCode
	let cfg = Config.create(3)
	let result = apply(function(_ Integer) gives cfg.level, x: 0)
	print("{result}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: no-leak-nested-structs -->
A struct containing a struct field; both are freed with no leaks.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var val as Integer

	static function create(val Integer) returns Self
		return Self{val: val}
	end 'create'
end 'Inner'

type Outer
	export var child as Inner

	static function create(child Inner) returns Self
		return Self{child: child.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(Inner.create(42))
	print("{o.child.val}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: no-leak-nested-containers -->
A container holding another container; all freed with no leaks.
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Row'

typealias RowArray = Array with Row

type Table
	export var rows as RowArray

	static function create(rows RowArray) returns Self
		return Self{rows: rows.clone()}
	end 'create'
end 'Table'

typealias TableArray = Array with Table

function main() returns ExitCode
	var tables = TableArray.create(0)
	var rows1 = RowArray.create(0)
	rows1.push(Row.create(1))
	rows1.push(Row.create(2))
	tables.push(Table.create(rows1))
	var rows2 = RowArray.create(0)
	rows2.push(Row.create(3))
	tables.push(Table.create(rows2))
	print("{tables.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: no-leak-returned-list -->
Build a `List` in a function, return it to the caller, caller frees it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Item
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Item'

typealias ItemList = List with Item

function buildList() returns ItemList
	var list = ItemList.create()
	list.append(Item.create(10))
	list.append(Item.create(20))
	list.append(Item.create(30))
	return list
end 'buildList'

function main() returns ExitCode
	let list = buildList()
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: cycle-direct-self-ref -->
A struct with a field of its own type is a compile error.
```maxon
typealias Integer = int(i64.min to i64.max)

type Node
	export var value as Integer
	export var next as Node
end 'Node'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4014: specs/ownership/cycle-direct-self-ref.maxon:4:6: no value of 'Node' can exist: making one needs another first (via Node → next: Node); hold it in a union that has a case without it, or in an Array
```

<!-- test: a-union-may-hold-itself-beside-a-case-that-does-not -->
`Link` holds a `Link` in its `link` case, and `tail` holds none, so a value of it can be made: a list of any length, ended
by `tail`.
```maxon
typealias Integer = int(i64.min to i64.max)

union Link
	tail
	link(value Integer, next Link)
end 'Link'

function sum(list Link) returns Integer
	return match list 'list'
		tail gives 0 as Integer
		link(value, next) gives try value + sum(next) otherwise panic("overflow")
	end 'list'
end 'sum'

function main() returns ExitCode
	print("{sum(Link.link(1, next: Link.link(2, next: Link.tail)))}\n")
	return 0
end 'main'
```
```stdout
3
```

<!-- test: cycle-union-with-no-case-that-ends-it -->
Every case of `Loop` holds a `Loop`, so making one needs another first.
```maxon
union Loop
	once(next Loop)
	twice(first Loop, second Loop)
end 'Loop'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4014: specs/ownership/cycle-union-with-no-case-that-ends-it.maxon:2:7: no value of 'Loop' can exist: making one needs another first (via Loop → once.next: Loop); hold it in a union that has a case without it, or in an Array
```

<!-- test: a-type-may-hold-itself-through-a-container -->
A struct with a container of itself is accepted: a value has one owner, so a tree of folders is freed from its
root down and no cycle can be built. The tree below holds a folder in a folder in a folder.
```maxon
typealias FolderArray = Array with Folder

type Folder
	export var name as String
	export var children as FolderArray

	static function create(consumes name String) returns Self
		return Self{name: name, children: FolderArray.create(0)}
	end 'create'
end 'Folder'

function main() returns ExitCode
	var leaf = Folder.create("leaf")
	var branch = Folder.create("branch")
	branch.children.push(leaf)
	var root = Folder.create("root")
	root.children.push(branch)
	let first = root.children.get(0)
	print("{root.name} {root.children.count()} {first.name} {first.children.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
root 1 branch 1
```

<!-- test: error.a-union-that-lost-a-case-is-not-refused-for-its-cycle -->
The case that would have ended `U` is lost to its own error, which alone is reported: what a refused type would have held is
unknown, so it is taken as given.
```maxon
typealias Small = int(0 to 10)

union U
	b(u U)
	b(x Small)
end 'U'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3030: specs/ownership/error.a-union-that-lost-a-case-is-not-refused-for-its-cycle.maxon:6:2: duplicate enum case: 'b'
```

<!-- test: error.types-that-lost-members-to-their-own-errors-are-not-refused-for-their-cycles -->
Each type here lost a member to its own error: a field twice, an unknown type, a refused typealias, a payload, and a
message's send error whose parameter names no type.
```maxon
typealias Small = int(0 to 10)

typealias Unknown = Nope with Small

type Twice
	export var next as Twice
	export var a as Small
	export var a as Small
end 'Twice'

type Named
	export var next as Named
	export var a as Nope
end 'Named'

type Aliased
	export var next as Aliased
	export var a as Unknown
end 'Aliased'

union Lost
	b(u Lost)
	a(x Nope)
end 'Lost'

type Token
	var id as Small

	function end(destructs self)
		print("ended {self.id}\n")
	end 'end'
end 'Token'

service Store has stopPolicy Drain
	var puts as Small

	static function create() returns Self
		return Self{puts: 0}
	end 'create'

	export function put(mutates self, consumes previous Store.put.sendError, consumes token Token, x Nope)
		self.puts = 1
	end 'put'
end 'Store'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/ownership/error.types-that-lost-members-to-their-own-errors-are-not-refused-for-their-cycles.maxon:4:21: Unknown type 'Nope'
error E3006: specs/ownership/error.types-that-lost-members-to-their-own-errors-are-not-refused-for-their-cycles.maxon:9:13: Duplicate field 'a' in type 'Twice'
error E3011: specs/ownership/error.types-that-lost-members-to-their-own-errors-are-not-refused-for-their-cycles.maxon:14:18: Unknown type 'Nope'
error E3011: specs/ownership/error.types-that-lost-members-to-their-own-errors-are-not-refused-for-their-cycles.maxon:24:6: Unknown type 'Nope'
error E3011: specs/ownership/error.types-that-lost-members-to-their-own-errors-are-not-refused-for-their-cycles.maxon:42:99: Unknown type 'Nope'
```

<!-- test: error.a-union-of-an-enum-refused-with-no-case-is-not-refused-for-its-cycle -->
`E` is refused and has no case, so whether a value of it could have existed is unknown, and `U` is not refused for
holding one.
```maxon
enum E implements Nope
end 'E'

union U
	a(e E)
	b(u U)
end 'U'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3015: specs/ownership/error.a-union-of-an-enum-refused-with-no-case-is-not-refused-for-its-cycle.maxon:2:6: type 'E' implements unknown interface 'Nope'
```

<!-- test: cycle-mutual-recursion -->
Two structs that reference each other is a compile error.
```maxon
type A
	export var b as B
end 'A'

type B
	export var a as A
end 'B'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4014: specs/ownership/cycle-mutual-recursion.maxon:2:6: no value of 'A' can exist: making one needs another first (via A → b: B → a: A); hold it in a union that has a case without it, or in an Array
```

<!-- test: a-type-may-reach-itself-through-an-interface-conformer -->
A conformer of an interface that holds a type holding that interface is accepted: `Holder` is a `Backref` and
holds a `Cell`, and a `Cell` holds a `Backref`, so a `Cell` reaches a `Cell`. A value has one owner, so
the chain is finite and is freed from its outermost value in: no program here can close it into a loop.
```maxon
typealias Small = int(0 to 255)

interface Backref
	function tag() returns Small
end 'Backref'

type Plain implements Backref
	let mark as Small

	static function create(m Small) returns Self
		return Self{mark: m}
	end 'create'

	function tag() returns Small
		return self.mark
	end 'tag'
end 'Plain'

type Cell
	var back as Backref

	static function create(consumes b Backref) returns Self
		return Self{back: b}
	end 'create'

	function tag() returns Small
		return self.back.tag()
	end 'tag'
end 'Cell'

type Holder implements Backref
	var cell as Cell

	static function create(consumes cell Cell) returns Self
		return Self{cell: cell}
	end 'create'

	function tag() returns Small
		return self.cell.tag()
	end 'tag'
end 'Holder'

function main() returns ExitCode
	let c = Cell.create(Holder.create(Cell.create(Plain.create(6))))
	return c.tag() as ExitCode
end 'main'
```
```exitcode
6
```

<!-- test: error.a-loop-through-a-generic-instance-conformer-cannot-be-closed -->
A generic base's fields are opaque type parameters, and the argument that would close a loop lives in the
instance: `HolderBox` is a `Box with Holder`, and a `Holder` holds a `Tagged` that `HolderBox` is. Handing
the `Holder` to the box moves it, so the statement that would store the box back into the `Holder` it came
from reads a value that is gone and is refused: no cycle of owned values can be built.
```maxon
typealias Small = int(0 to 255)

typealias HolderBox = Box with Holder

interface Tagged
	function tag() returns Small
end 'Tagged'

type Box uses T implements Tagged
	var payload as T

	static function create(consumes p T) returns Self
		return Self{payload: p}
	end 'create'

	function tag() returns Small
		return 3
	end 'tag'
end 'Box'

type Holder
	var t as Tagged

	static function create(consumes t Tagged) returns Self
		return Self{t: t}
	end 'create'

	function retarget(mutates self, consumes next Tagged)
		self.t = next
	end 'retarget'

	function go() returns Small
		return self.t.tag()
	end 'go'
end 'Holder'

type Leaf implements Tagged
	let n as Small

	static function create(n Small) returns Self
		return Self{n: n}
	end 'create'

	function tag() returns Small
		return self.n
	end 'tag'
end 'Leaf'

function main() returns ExitCode
	var h = Holder.create(Leaf.create(1))
	var b = HolderBox.create(h)
	h.retarget(b)
	return h.go() as ExitCode
end 'main'
```
```maxoncstderr
error E3102: <fragment>:53:2: use of moved value 'h': its ownership moved to parameter 'p'
```

<!-- test: an-interface-field-is-legal-when-no-conformer-reaches-back -->
An interface-typed field is ordinary, and a conformer that holds the holder's type is accepted too (a value has
one owner, so the chain is finite): `Plain` reaches nothing, and this must keep compiling and keep answering.
```maxon
typealias Small = int(0 to 255)

interface Backref
	function tag() returns Small
end 'Backref'

type Plain implements Backref
	let mark as Small

	static function create(m Small) returns Self
		return Self{mark: m}
	end 'create'

	function tag() returns Small
		return self.mark
	end 'tag'
end 'Plain'

type Cell
	var back as Backref

	static function create(consumes b Backref) returns Self
		return Self{back: b}
	end 'create'

	function tag() returns Small
		return self.back.tag()
	end 'tag'
end 'Cell'

function main() returns ExitCode
	let c = Cell.create(Plain.create(7))
	return c.tag() as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: local-shadowing-a-consumed-parameter -->
A local that rebinds a parameter's name takes the name with it: the store below moves the LOCAL into the field,
so the parameter is never moved, and the caller keeps it and frees it at its own scope exit. Were the store read
as a move of the parameter, the callee and the caller would each free a different value, and the argument's
allocation would outlive the program.
```maxon
type Wrap
	export var v as String

	static function make(p String) returns Wrap
		let p = "local value"
		return Wrap{v: p}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	let w = Wrap.make("the argument")
	return try w.v.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: local-shadowing-a-parameter-ends-with-its-block -->
The scope half of the rule above: the loop variable below shadows `p` only inside the loop, so the clone after it
names the parameter again.
```maxon
typealias Tally = int(0 to 1000)

type Wrap
	export var v as String
	export var mark as Tally

	static function make(p String) returns Wrap
		var mark = 0 as Tally
		for p in 0 upto 2 'digits'
			mark = mark + p
		end 'digits'
		return Wrap{v: p.clone(), mark: mark}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	let w = Wrap.make("outer")
	return try ((w.v.count() as Tally) + w.mark) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: a-destructuring-binder-takes-a-parameters-name -->
A binder list takes the name exactly as `let p = …` does, and its keyword stands in front of the `(` rather than
in front of each name. That is the whole difference between the destructure below and a call, whose arguments
bind nothing. The store moves the LOCAL `p` into the field; the parameter is never moved, and the caller drops
`"the argument"` itself.
```maxon
typealias Tally = int(0 to 1000)

function pairOf() returns (String, String)
	return ("first", "second")
end 'pairOf'

type Wrap
	export var v as String
	export var n as Tally

	static function make(p String) returns Wrap
		let (p, q) = pairOf()
		return Wrap{v: p, n: try q.count() as Tally otherwise panic("out of range")}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	let w = Wrap.make("the argument")
	return try ((w.v.count() as Tally) + w.n) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: a-handler-binder-takes-a-parameters-name -->
A `try … otherwise (e)` handler binder is the fourth keyword that can stand in front of a binder list's `(`,
and it shadows for its handler block. `boom` always throws, so the store that runs is the handler's: it moves
the caught error into `why`, and the parameter is not touched.
```maxon
enum Fail implements Error
	nope
end 'Fail'

function boom() throws Fail
	throw Fail.nope
end 'boom'

type Wrap
	export var v as String
	export var why as Fail

	static function make(p String) returns Wrap
		try boom() otherwise (p) 'caught'
			return Wrap{v: "handled", why: p}
		end 'caught'
		return Wrap{v: "unreached", why: Fail.nope}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	let w = Wrap.make("the argument")
	return try w.v.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-match-arm-payload-binds-for-its-line-only -->
An arm's payload binds for its own line, not for the `match`'s block. `filled(p)` takes the name on its own line
and gives it back at the next, so the sibling arm's `p = "replaced"` is a write to the `mutates` PARAMETER, which
the caller reads back out of `s`. A payload carried at the match's own depth would still be shadowing that write,
and the compiler would refuse the program at it.
```maxon
union Slot
	filled(text String)
	empty
end 'Slot'

type Wrap
	export var v as String

	static function make(mutates p String, s Slot) returns Wrap
		match s 'choose'
			filled(p) then return Wrap{v: p.clone()}
			empty then p = "replaced"
		end 'choose'
		return Wrap{v: p.clone()}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	var s = "outer"
	let a = Wrap.make(s, s: Slot.filled("inner"))
	let b = Wrap.make(s, s: Slot.empty)
	return try (a.v.count() + b.v.count() + s.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
21
```

<!-- test: a-parameter-reassigned-then-consumed-releases-each-value-once -->
A `mutates` parameter the callee reassigns is the caller's own variable: the caller reads what the callee wrote
(`s` is `"replaced"` here, so the sum is `8 + 8`) and still frees it. The field store takes a clone, and
`"outer"` is freed exactly once by the assignment that displaced it.
```maxon
type Wrap
	export var v as String

	static function make(mutates p String) returns Wrap
		p = "replaced"
		return Wrap{v: p.clone()}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	var s = "outer"
	let w = Wrap.make(s)
	return try (w.v.count() + s.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
16
```

<!-- test: a-parameter-reassigned-from-another-parameter-then-consumed -->
The assigned value is a clone of another parameter, so three values end spelling the same text (the caller's `s`,
the field and the caller's `t`) and each owes exactly one release. `"second"` is 6 bytes and all three spell it.
```maxon
type Wrap
	export var v as String

	static function make(mutates p String, q String) returns Wrap
		p = q.clone()
		return Wrap{v: p.clone()}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	var s = "outer"
	let t = "second"
	let w = Wrap.make(s, q: t)
	return try (w.v.count() + s.count() + t.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
18
```

<!-- test: a-parameter-reassigned-in-a-loop-then-consumed -->
The assignment runs N times, so N-1 intermediate values are displaced and freed before the clone is stored, and
the accounting cannot be settled once at the text of the store. `"x"` grows to `"x012"`, which the caller sees too.
```maxon
type Wrap
	export var v as String

	static function make(mutates p String) returns Wrap
		for i in 0 upto 3 'grow'
			p = "{p}{i}"
		end 'grow'
		return Wrap{v: p.clone()}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	var s = "x"
	let w = Wrap.make(s)
	return try (w.v.count() + s.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: a-caller-may-rebind-what-a-consuming-callee-wrote-through-its-cell -->
The argument was not moved, so reading it after the call is not E3102 and assigning it is an ordinary `var`
assignment. The caller still owns what the callee wrote, so the assignment below is what frees `"replaced"`, and
`w.v`'s own clone is why its text is still there to be counted afterwards.
```maxon
type Wrap
	export var v as String

	static function make(mutates p String) returns Wrap
		p = "replaced"
		return Wrap{v: p.clone()}
	end 'make'
end 'Wrap'

function main() returns ExitCode
	var s = "outer"
	let w = Wrap.make(s)
	s = "{s}-again"
	return try (w.v.count() + s.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
22
```

<!-- test: a-binding-moved-out-of-an-isolated-local-is-readable-after-an-alias -->
`let a = r` moves `r` into `a`. `let z = h` then moves `h` into `z`, which owns the value and reads it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function main() returns ExitCode
	let h = Box.create(1) as Box
	let r = Box.create(2)
	let a = r
	let z = h
	print("{z.value} {a.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: a-binding-moved-out-of-a-var-is-readable-after-an-alias -->
The same move from a `var` source: `z` owns the value `h` held.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function main() returns ExitCode
	var h = Box.create(1)
	h = Box.create(3)
	let r = Box.create(2)
	let a = r
	let z = h
	print("{z.value} {a.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 2
```

<!-- test: a-discard-moved-out-of-an-isolated-local-after-an-alias-releases-it -->
`release(h)` moves `h` into a parameter, which frees the value, in a function that also moved another value into `a`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

function release(consumes b Box)
end 'release'

function main() returns ExitCode
	let h = Box.create(1) as Box
	let r = Box.create(2)
	let a = r
	release(h)
	print("{a.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```
