---
feature: list
status: experimental
keywords: [list, linked list, doubly linked, collection, prepend, append]
category: collections
---
# List

## Documentation

A `List` is a doubly linked list collection. It provides O(1) insertion and removal at both ends, and O(n) indexed access.

Internally, List is backed by a `__ManagedList` — a doubly linked list of nodes that supports O(1) insertion and removal at both ends.

### Creating a List

Use the `List from` syntax with an array literal. `List from` takes the literal itself: an `Array` value after `from` is refused (`E3005`).

```maxon
let list = List from [1, 2, 3]
```

Or create an empty list with an explicit type:

```text
typealias Integer = int(i64.min to i64.max)
typealias IntList = List with Integer
let empty = IntList.create()
```

### Methods

#### count() returns Count

Get the number of elements.

#### isEmpty() returns bool

Check if the list is empty.

#### first() returns Element throws ArrayError

Get the first element. Throws if empty.

#### last() returns Element throws ArrayError

Get the last element. Throws if empty.

#### get(index Index) returns Element throws ArrayError

Get element at index (0-based, front to back). Throws if out of bounds.

#### prepend(value Element)

Add an element to the front of the list. O(1).

#### append(value Element)

Add an element to the back of the list. O(1).

#### insert(at Index, value Element) throws ArrayError

Insert an element at the given index. O(n). Valid range is `[0, count]` —
passing `count` appends at the end. An index greater than `count` is out of
bounds and throws `ArrayError.indexOutOfBounds`.

#### removeFirst() returns Element throws ArrayError

Remove and return the first element. Throws if empty. O(1).

#### removeLast() returns Element throws ArrayError

Remove and return the last element. Throws if empty. O(1).

#### remove(at Index) returns Element throws ArrayError

Remove and return the element at the given index. Throws if out of bounds. O(n).

#### clear()

Remove all elements from the list.

### Iteration

List implements `Iterable`, so it can be used with for-in loops:

```text
for item in list 'loop'
    print("{item}\n")
end 'loop'
```

Elements are iterated front to back. Iteration uses a cached cursor on the underlying managed list for O(n) total traversal (O(1) per element).

## Tests

<!-- test: basic.creation -->
```maxon
function main() returns ExitCode
	let list = List from [10, 20, 30]
	return try list.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: basic.empty -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	let list = IntList.create()
	if list.isEmpty() 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: basic.first-last -->
```maxon
function main() returns ExitCode
	let list = List from [10, 20, 30]
	let f = (try list.first() otherwise 0) as FullRangeInt
	let l = (try list.last() otherwise 0) as FullRangeInt
	print("{f}\n")
	print("{l}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
30
```

<!-- test: basic.first-empty -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	let list = IntList.create()
	let f = try list.first() otherwise 99
	return try f as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: basic.last-empty -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	let list = IntList.create()
	let l = try list.last() otherwise 99
	return try l as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: prepend.single -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	var list = IntList.create()
	list.prepend(42)
	let f = try list.first() otherwise 0
	return try f as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: prepend.multiple -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	var list = IntList.create()
	list.prepend(3)
	list.prepend(2)
	list.prepend(1)
	let f = try list.first() otherwise 0
	let l = try list.last() otherwise 0
	print("{f}\n")
	print("{l}\n")
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
3
3
```

<!-- test: append.single -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	var list = IntList.create()
	list.append(42)
	let f = try list.first() otherwise 0
	return try f as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: append.multiple -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	var list = IntList.create()
	list.append(1)
	list.append(2)
	list.append(3)
	let f = try list.first() otherwise 0
	let l = try list.last() otherwise 0
	print("{f}\n")
	print("{l}\n")
	print("{list.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
3
3
```

<!-- test: get.valid -->
```maxon
function main() returns ExitCode
	let list = List from [10, 20, 30, 40]
	let v0 = (try list.get(0) otherwise 0) as FullRangeInt
	let v1 = (try list.get(1) otherwise 0) as FullRangeInt
	let v2 = (try list.get(2) otherwise 0) as FullRangeInt
	let v3 = (try list.get(3) otherwise 0) as FullRangeInt
	print("{v0}\n")
	print("{v1}\n")
	print("{v2}\n")
	print("{v3}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
30
40
```

<!-- test: get.out-of-bounds -->
```maxon
function main() returns ExitCode
	let list = List from [10, 20, 30]
	let v = (try list.get(5) otherwise 99) as FullRangeInt
	return try v as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: insert.at-beginning -->
```maxon
function main() returns ExitCode
	var list = List from [20, 30]
	try list.insert(0, value: 10) otherwise 'err'
		return 1
	end 'err'
	let v0 = (try list.get(0) otherwise 0) as FullRangeInt
	let v1 = (try list.get(1) otherwise 0) as FullRangeInt
	let v2 = (try list.get(2) otherwise 0) as FullRangeInt
	print("{v0}\n")
	print("{v1}\n")
	print("{v2}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
30
```

<!-- test: insert.at-middle -->
```maxon
function main() returns ExitCode
	var list = List from [10, 30]
	try list.insert(1, value: 20) otherwise 'err'
		return 1
	end 'err'
	let v0 = (try list.get(0) otherwise 0) as FullRangeInt
	let v1 = (try list.get(1) otherwise 0) as FullRangeInt
	let v2 = (try list.get(2) otherwise 0) as FullRangeInt
	print("{v0}\n")
	print("{v1}\n")
	print("{v2}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
30
```

<!-- test: insert.at-end -->
```maxon
function main() returns ExitCode
	var list = List from [10, 20]
	try list.insert(2, value: 30) otherwise 'err'
		return 1
	end 'err'
	let v0 = (try list.get(0) otherwise 0) as FullRangeInt
	let v1 = (try list.get(1) otherwise 0) as FullRangeInt
	let v2 = (try list.get(2) otherwise 0) as FullRangeInt
	print("{v0}\n")
	print("{v1}\n")
	print("{v2}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
30
```

<!-- test: insert.out-of-bounds -->

An index past `count` is out of bounds and throws `ArrayError.indexOutOfBounds`.
Only `at == count` may append; `at > count` must throw and leave the list
unchanged, rather than clamp the index to the tail and grow the list.

```maxon
function main() returns ExitCode
	var list = List from [10]
	try list.insert(5, value: 99) otherwise 'oob'
		print("threw\n")
		print("{list.count()}\n")
		return 0
	end 'oob'
	print("no throw\n")
	return 1
end 'main'
```
```exitcode
0
```
```stdout
threw
1
```

<!-- test: remove-first -->
```maxon
function main() returns ExitCode
	var list = List from [10, 20, 30]
	let removed = (try list.removeFirst() otherwise 0) as FullRangeInt
	print("{removed}\n")
	print("{list.count()}\n")
	let f = (try list.first() otherwise 0) as FullRangeInt
	print("{f}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
2
20
```

<!-- test: remove-last -->
```maxon
function main() returns ExitCode
	var list = List from [10, 20, 30]
	let removed = (try list.removeLast() otherwise 0) as FullRangeInt
	print("{removed}\n")
	print("{list.count()}\n")
	let l = (try list.last() otherwise 0) as FullRangeInt
	print("{l}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
30
2
20
```

<!-- test: remove.at-index -->
```maxon
function main() returns ExitCode
	var list = List from [10, 20, 30, 40]
	let removed = (try list.remove(1) otherwise 0) as FullRangeInt
	print("{removed}\n")
	print("{list.count()}\n")
	let v0 = (try list.get(0) otherwise 0) as FullRangeInt
	let v1 = (try list.get(1) otherwise 0) as FullRangeInt
	let v2 = (try list.get(2) otherwise 0) as FullRangeInt
	print("{v0}\n")
	print("{v1}\n")
	print("{v2}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
20
3
10
30
40
```

<!-- test: iteration.for-in -->
```maxon
function main() returns ExitCode
	let list = List from [10, 20, 30]
	for item in list 'loop'
		print("{item}\n")
	end 'loop'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
20
30
```

<!-- test: iteration.large-list -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	var list = IntList.create()
	for i in 1 to 100 'build'
		list.append(i)
	end 'build'
	var sum = 0 as Integer
	for item in list 'loop'
		sum = try sum + item otherwise panic("out of range")
	end 'loop'
	return try sum - 5050 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: iteration.two-loops -->
```maxon
function main() returns ExitCode
	let list = List from [1, 2, 3]
	var sum1 = 0 as FullRangeInt
	for item in list 'loop1'
		sum1 = try sum1 + item otherwise panic("out of range")
	end 'loop1'
	var sum2 = 0 as FullRangeInt
	for item in list 'loop2'
		sum2 = try sum2 + item otherwise panic("out of range")
	end 'loop2'
	if sum1 == sum2 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: mixed-operations -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntList = List with Integer

function main() returns ExitCode
	var list = IntList.create()
	list.append(2)
	list.append(3)
	list.prepend(1)
	list.append(4)
	let removed1 = try list.removeFirst() otherwise 0
	let removed2 = try list.removeLast() otherwise 0
	print("{removed1}\n")
	print("{removed2}\n")
	print("{list.count()}\n")
	let v0 = try list.get(0) otherwise 0
	let v1 = try list.get(1) otherwise 0
	print("{v0}\n")
	print("{v1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
4
2
2
3
```

<!-- test: strings -->
```maxon
typealias StringList = List with String

function main() returns ExitCode
	var list = StringList.create()
	list.append("hello")
	list.append("world")
	let f = try list.first() otherwise "none"
	let l = try list.last() otherwise "none"
	print("{f}\n")
	print("{l}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello
world
```

<!-- test: clear -->
```maxon
function main() returns ExitCode
	var list = List from [1, 2, 3]
	list.clear()
	if list.isEmpty() 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: memory.remove-frees-strings -->
```maxon
typealias StringList = List with String

function testRemove()
	var list = StringList.create()
	list.append("hello world!!!!!!!!!!!!!!")
	list.append("goodbye world!!!!!!!!!!!!!")
	let removed = try list.removeFirst() otherwise "none"
	print("{removed}\n")
	print("{list.count()}\n")
end 'testRemove'

function main() returns ExitCode
	testRemove()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello world!!!!!!!!!!!!!!
1
```

<!-- test: memory.remove-returns-string -->
```maxon
typealias StringList = List with String

function testRemove() returns String
	var list = StringList.create()
	list.append("hello world!!!!!!!!!!!!!!")
	list.append("goodbye world!!!!!!!!!!!!!")
	return try list.removeFirst() otherwise "none"
end 'testRemove'

function main() returns ExitCode
	let removed = testRemove()
	print("{removed}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello world!!!!!!!!!!!!!!
```

<!-- test: memory.clear-frees-strings -->
```maxon
typealias StringList = List with String

function testClear()
	var list = StringList.create()
	list.append("alpha string!!!!!!!!!!!!!!!")
	list.append("beta string!!!!!!!!!!!!!!!!")
	list.append("gamma string!!!!!!!!!!!!!!!")
	list.clear()
	print("{list.count()}\n")
end 'testClear'

function main() returns ExitCode
	testClear()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: memory.clear-passed-list -->
```maxon
typealias StringList = List with String

function clearList(mutates list StringList)
	list.clear()
end 'clearList'

function main() returns ExitCode
	var list = StringList.create()
	list.append("alpha string!!!!!!!!!!!!!!!")
	list.append("beta string!!!!!!!!!!!!!!!!")
	list.append("gamma string!!!!!!!!!!!!!!!")
	clearList(list)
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

<!-- test: memory.value-survives-clear-and-return -->
### The value survives the clear, in a helper function too
The helper twin of `memory.value-survives-clear`, and it carries the same ruling: `first()` is
corpus-served, so the value it returns is the callee's `+1` and outlives the `clear()` that follows —
across a function boundary as much as inside one.
```maxon
typealias StringList = List with String

function clearList(mutates list StringList) returns String
	let val = (try list.first() otherwise "none").clone()
	list.clear()
	return val.clone()
end 'clearList'

function main() returns ExitCode
	var list = StringList.create()
	list.append("hello world {40 + 2}!!!!!!!!!!!!!!")
	let result = clearList(list)
	print("{result}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello world 42!!!!!!!!!!!!!!
```

<!-- test: memory.value-survives-clear-error -->
### The value survives a clear one indirection out
The third shape of the same ruling — the mutation happens inside a callee that takes the list as a
parameter. The route to the `clear()` changes nothing, because the safety was established at the `first()`:
`val` is an owned `String`, and no path can free it out from under the print.
```maxon
typealias StringList = List with String

function clearList(mutates list StringList)
	list.clear()
end 'clearList'

function main() returns ExitCode
	var list = StringList.create()
	list.append("hello world {40 + 2}!!!!!!!!!!!!!!")
	let val = (try list.first() otherwise "none").clone()
	clearList(list)
	print("{val}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello world 42!!!!!!!!!!!!!!
```

<!-- test: memory.value-survives-clear -->
### The value survives the clear
The value `first()` returns holds its own reference, so the `clear()` cannot reach it. This program and
the two above, which move the `clear()` into a helper, run correctly at exit 0 with no leak — the same
answer `Array`'s `get` + `clear` gives. Each builds its string at run time, because a literal is an
immortal record no `clear()` could free.
```maxon
typealias StringList = List with String

function main() returns ExitCode
	var list = StringList.create()
	list.append("hello world {40 + 2}!!!!!!!!!!!!!!")
	let val = (try list.first() otherwise "none").clone()
	list.clear()
	print("{val}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello world 42!!!!!!!!!!!!!!
```

<!-- test: memory.get-in-loop-no-over-release -->
### Repeated get() in a loop does not over-release the walked node
`List.get(i)` inlines `List.walkTo`, whose loop-carried `current` node is both
released inside the inlined body and returned on the exit path. The refcount
inserter must not add a *second* release on the loop's continue/error edges, or
the walked node is double-freed (the self-hosted `rewriteUnresolvedOpsPerFunction`
over-release). Summing every element via `get(i)` in a loop must complete cleanly.
```maxon
typealias N = int(0 to u64.max)

typealias NList = List with N

function walkSum(list NList, n N) returns N
	var sum = 0 as N
	var i = 0 as N
	while i < n 'loop'
		let v = try list.get(i as ElementIndex) otherwise panic("oob")
		sum = try sum + v otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return sum
end 'walkSum'

function main() returns ExitCode
	var list = NList.create()
	var k = 0 as N
	while k < 12 'build'
		list.append(k * 10)
		k = k + 1
	end 'build'
	let s = walkSum(list, n: list.count() as N)
	print("sum={s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sum=660
```

<!-- test: memory.mutating-the-list-inside-for-in-is-refused -->
### Clearing a list from inside `for … in` is refused
`l.clear()` under a live walk is refused (`E3186`): the loop holds the list it walks and lends its elements while the body
runs, so the body may not change it. The fix is the one the message names, looping over a copy (`for x in l.clone()`) or
changing the list after the loop.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntList = List with Int

function main() returns ExitCode
	var l = IntList.create()
	l.append(1)
	l.append(2)
	l.append(3)
	for x in l 'each'
		print("[{x}]\n")
		l.clear()
	end 'each'
	print("count={l.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:13:3: 'l' is borrowed by the enclosing loop over 'l', which lends its elements while the body runs; loop over a copy: 'for x in l.clone()', or change it after the loop
```

<!-- test: an-all-scalar-struct-element -->
### A `List` element may be a plain struct
⚠⚠ **THIS CASE IS PLAIN COVERAGE, NOT A GUARD.** No gate refuses an all-scalar struct element — the
chain's element gate (`requireListElementType`) admits any managed or word-sized element.

⇒ **It is kept because nothing else covers the shape**, and it is documented as coverage so that a
reader does not mistake it for a guard.

⚠ **The element here owns no heap**, which is deliberately the EASY half — a managed-element struct
walks `element_drop@24` and is covered by the `array-clone-managed-elements` and
`union-managed-payload` families. This case pins the half that has no cleanup at all, where a spurious
drop would be a fault rather than a leak.
```maxon
typealias Int = int(i64.min to i64.max)

type Point
	export var x as Int
	export var y as Int

	static function at(x Int, y Int) returns Self
		return Self{x: x, y: y}
	end 'at'
end 'Point'

typealias PointList = List with Point

function main() returns ExitCode
	var l = PointList.create()
	l.append(Point.at(3, y: 4))
	l.append(Point.at(5, y: 6))
	let p = try l.first() otherwise Point.at(0, y: 0)
	print("[{p.x},{p.y}] count={l.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[3,4] count=2
```

<!-- test: error.a-list-from-head-another-file-keeps-private-is-refused -->
A `List` instance alias at the head of `from […]` is a type name, and another directory's unexported one is refused.
```maxon
// --- file: probe/probe.maxon
typealias Readings = List with ExitCode

export function probeReadings() returns ExitCode
	let r = Readings from [1, 2]
	print("{r.count()}")
	return 0
end 'probeReadings'

// --- file: main.maxon
function main() returns ExitCode
	let r = Readings from [3]
	print("{r.count()}")
	return probeReadings()
end 'main'
```
```maxoncstderr
error E3008: specs/list/error.a-list-from-head-another-file-keeps-private-is-refused.maxon:13:10: 'Readings' is not exported from module probe: mark it 'export' to use it from the project root
```

<!-- test: from-an-array-variable-is-refused-for-an-alias-head -->
An alias head takes an array literal as the source of `from`; an array held in a variable is refused (`E3005`).
```maxon
typealias Code = int(0 to 100)

typealias Codes = Array with Code

typealias CodeList = List with Code

function main() returns ExitCode
	let codes = Codes.create(0)
	codes.push(30)
	codes.push(10)
	codes.push(30)
	let list = CodeList from codes
	print("{list.count()}\n")
	for item in list 'loop'
		print("{item}\n")
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:27: 'List with Code from' takes an array literal: 'List with Code from [a, b]'
```

<!-- test: from-a-call-result-is-refused-for-a-bare-head -->
A bare `List` head takes its element type from an array literal; the array a call returns is refused (`E3005`).
```maxon
typealias Code = int(0 to 100)

typealias Codes = Array with Code

function makeCodes() returns Codes
	var codes = Codes.create(0)
	codes.push(8)
	codes.push(4)
	return codes
end 'makeCodes'

function main() returns ExitCode
	let list = List from makeCodes()
	for item in list 'loop'
		print("{item}\n")
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:14:23: 'List from' takes an array literal: 'List from [a, b]'
```

<!-- test: error.from-a-value-that-is-not-an-array-literal-is-refused -->
A bare `List` head needs an array literal to take its element type from; any other value, here a `Code`, is refused with the same message as an array value (`E3005`).
```maxon
typealias Code = int(0 to 100)

function main() returns ExitCode
	let n = 3 as Code
	let list = List from n
	return list.count()
end 'main'
```
```maxoncstderr
error E3005: <fragment>:6:23: 'List from' takes an array literal: 'List from [a, b]'
```

<!-- test: from-a-string-array-variable-is-refused -->
`List from <array>` over an array of `String` the program holds is refused (`E3005`), whatever the elements are.
```maxon
typealias Names = Array with String

typealias NameList = List with String

function main() returns ExitCode
	let names = Names.create(0)
	names.push("a{2}")
	names.push("b")
	let list = NameList from names
	names.push("c")
	for name in list 'each'
		print("{name}\n")
	end 'each'
	print("{names.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:27: 'List with String from' takes an array literal: 'List with String from [a, b]'
```

<!-- test: from-a-call-to-a-function-declared-later-is-refused -->
A bare `List` head over a call to a function declared further down the file is refused (`E3005`) like any call result.
```maxon
typealias Names = Array with String

function main() returns ExitCode
	let list = List from laterNames()
	for name in list 'each'
		print("{name}\n")
	end 'each'
	return 0
end 'main'

function laterNames() returns Names
	var names = Names.create(0)
	names.push("p")
	names.push("q")
	return names
end 'laterNames'
```
```maxoncstderr
error E3005: <fragment>:5:23: 'List from' takes an array literal: 'List from [a, b]'
```

<!-- test: from-an-array-of-buffers-is-refused -->
`List from` over an array whose elements are byte buffers is refused (`E3005`), as it is for any array value.
```maxon
typealias Octet = int(0 to 255)

typealias Buffer = Array with Octet

typealias Buffers = Array with Buffer

typealias BufferList = List with Buffer

function main() returns ExitCode
	let buffer = Buffer.create(0)
	buffer.push(1)
	let buffers = Buffers.create(0)
	buffers.push(buffer)
	let list = BufferList from buffers
	buffer.push(2)
	let first = try list.first() otherwise return 9
	return first.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:15:29: 'List with (Array with Octet) from' takes an array literal: 'List with (Array with Octet) from [a, b]'
```

<!-- test: a-list-built-from-strings-keeps-them-when-the-source-var-grows -->

A `String` is a value: growing the `var` that a list member was copied from, by writing it again with a suffix, changes that `var` alone, so the list built from the array holds what the array held.
```maxon
typealias Names = Array with String

typealias NameList = List with String

function main() returns ExitCode
	var name = "a{1}"
	var names = Names.create(0)
	names.push(name.clone())
	var list = NameList.create()
	for member in names 'copy'
		list.append(member.clone())
	end 'copy'
	name = "{name}z"
	for item in list 'each'
		print("{item}\n")
	end 'each'
	print("{name} {names.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a1
a1z 1
```
