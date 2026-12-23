---
feature: let-union-payloads
status: experimental
keywords: [union, enum, payload, let, immutable, match, let field]
category: memory
---

# Union payloads are `let`

## Documentation

Every payload of an `enum` or `union` case is a `let`, exactly as a record's `let` field is, and `let` is not
a word a payload accepts:

```text
union Op
	call(result Integer, callee ByteArray)
	nop
end 'Op'
```

The payload's declaration takes no convention; a payload is changed only through a binding that says so
(`port(mutates p)`, the spec of `match-mutates`):

- A `match` binding of a payload with no `mutates` borrows the match subject, whatever the scrutinee: assigning to it is
  `E2013`, and so is a field store through it, a receiver-writing method on it and passing it to a parameter that writes it.
- The value stored into it at construction is moved in: a `var` handed to it is read again only as a copy
  (`.clone()`), and reading the `var` itself afterwards is `E3102`.
- A read of the payload may be bound to a `var` as a copy.

## Tests

<!-- test: a-read-only-value-stored-into-a-let-payload -->
The immutable `source.title` is stored into the `let` payload `callee`, which is declared `immutable` to take it.

```maxon
typealias Integer = int(i64.min to i64.max)

union Op
	call(callee ByteArray, weight Integer)
	nop
end 'Op'

type Source
	export let title as frozen with ByteArray

	static function create() returns Self
		return Self{title: freeze(b"title")}
	end 'create'
end 'Source'

function size(op Op) returns Integer
	return match op 'shape'
		call(callee, _) gives callee.count() as Integer
		nop gives 0
	end 'shape'
end 'size'

function main() returns ExitCode
	let source = Source.create()
	let op = Op.call(thaw(source.title), weight: 1)
	return try size(op) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-var-at-its-last-use-moves-into-a-let-payload -->
`name` is a `var` that nothing reads after the construction, so it moves into the payload.

```maxon
typealias Integer = int(i64.min to i64.max)

union Op
	call(callee ByteArray, weight Integer)
	nop
end 'Op'

function size(op Op) returns Integer
	return match op 'shape'
		call(callee, _) gives callee.count() as Integer
		nop gives 0
	end 'shape'
end 'size'

function main() returns ExitCode
	var name = ByteArray.create(0)
	name.push(65)
	name.push(66)
	let op = Op.call(name, weight: 1)
	return try size(op) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: a-still-shared-var-stored-into-a-let-payload -->
`name` is read again after the construction, and the `let` payload names the same record.

```maxon
typealias Integer = int(i64.min to i64.max)

union Op
	call(callee ByteArray, weight Integer)
	nop
end 'Op'

function main() returns ExitCode
	var name = ByteArray.create(0)
	name.push(65)
	let op = Op.call(name.clone(), weight: 1)
	name.push(66)
	match op 'shape'
		call(_, weight) then return try weight as ExitCode otherwise panic("out of range")
		nop then return 0
	end 'shape'
end 'main'
```
```exitcode
1
```

<!-- test: error.a-field-write-through-the-binding-of-a-payload-is-refused -->
`cell` is bound out of a payload and borrows the match subject, so a field write through it is refused, E2013.


```maxon
typealias Integer = int(i64.min to i64.max)

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 0}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell)
	empty
end 'Holder'

function main() returns ExitCode
	let holder = Holder.held(Cell.create())
	match holder 'write'
		held(cell) then cell.level = 5
		empty then return 1
	end 'write'
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:20:19: 'cell' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = cell.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.a-writing-method-on-the-binding-of-a-payload-is-refused -->
`items.push` writes the array bound out of a payload, which borrows the match subject, so it is refused, E2013.
```maxon
union Holder
	held(items ByteArray)
	empty
end 'Holder'

function main() returns ExitCode
	let holder = Holder.held(ByteArray.create(0))
	match holder 'write'
		held(items) then items.push(1)
		empty then return 1
	end 'write'
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:10:20: 'items' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = items.clone()', or change the subject itself instead of a binding of it
```

<!-- test: error.assigning-to-the-binding-of-a-let-payload -->
Assigning to a binding that lacks `mutates` is refused, and the refusal offers the marker.

```maxon
typealias Integer = int(i64.min to i64.max)

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 0}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell)
	empty
end 'Holder'

function main() returns ExitCode
	var holder = Holder.held(Cell.create())
	match holder 'write'
		held(cell) then cell = Cell.create()
		empty then return 1
	end 'write'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-union-payloads/error.assigning-to-the-binding-of-a-let-payload.maxon:20:19: 'cell' cannot be changed because 'cell' is bound without 'mutates', which only reads the payload; write 'mutates cell' in the pattern to change the payload in place
```

<!-- test: error.assigning-to-the-binding-of-a-payload-under-a-var-scrutinee -->
A `var` scrutinee does not make a binding writable by itself: the binding says `mutates`.

```maxon
typealias Integer = int(i64.min to i64.max)

union Holder
	held(level Integer)
	empty
end 'Holder'

function main() returns ExitCode
	var holder = Holder.held(1)
	match holder 'write'
		held(level) then level = 5
		empty then return 1
	end 'write'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/let-union-payloads/error.assigning-to-the-binding-of-a-payload-under-a-var-scrutinee.maxon:12:20: 'level' cannot be changed because 'level' is bound without 'mutates', which only reads the payload; write 'mutates level' in the pattern to change the payload in place
```

<!-- test: error.let-before-a-payload -->
`let` is not a word a payload accepts.

```maxon
union Op
	call(let callee ByteArray)
	nop
end 'Op'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/let-union-payloads/error.let-before-a-payload.maxon:3:7: Expected ')' but got 'let'
```

<!-- test: a-let-payload-read-into-a-var -->
A `var` may name the record a `let` payload holds.

```maxon
typealias Integer = int(i64.min to i64.max)

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 0}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell)
	empty
end 'Holder'

function main() returns ExitCode
	let holder = Holder.held(Cell.create())
	var copy = Cell.create()
	match holder 'read'
		held(cell) then copy = cell.clone()
		empty then return 1
	end 'read'
	return try copy.level as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: error.the-binding-of-a-payload-is-not-passed-to-a-callee-that-writes-it -->
`bump` writes its parameter, and the record bound out of a payload only borrows the match subject, so passing it on is refused, E2013.


```maxon
typealias Integer = int(i64.min to i64.max)

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 0}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell)
	empty
end 'Holder'

function bump(mutates cell Cell)
	cell.level = try cell.level + 1 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	let holder = Holder.held(Cell.create())
	match holder 'write'
		held(cell) then bump(cell)
		empty then return 1
	end 'write'
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:24:24: 'cell' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = cell.clone()', or change the subject itself instead of a binding of it
```

<!-- test: the-binding-of-a-let-payload-passed-to-a-parameter-kept-in-a-var-field -->
`keep` stores its parameter into a `var` field, and the record bound out of the `let` payload may be passed to it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 0}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell)
	empty
end 'Holder'

type Pocket
	export var kept as Cell

	static function create() returns Self
		return Self{kept: Cell.create()}
	end 'create'

	function keep(mutates self, cell Cell)
		self.kept = cell.clone()
	end 'keep'
end 'Pocket'

function main() returns ExitCode
	let holder = Holder.held(Cell.create())
	var pocket = Pocket.create()
	match holder 'read'
		held(cell) then pocket.keep(cell)
		empty then return 1
	end 'read'
	return try pocket.kept.level as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: a-let-payload-returned-by-a-call-is-read-into-a-var -->
A function that hands the payload back hands back the record, and the result may be bound to a `var`.

```maxon
typealias Integer = int(i64.min to i64.max)

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 0}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell)
	empty
end 'Holder'

function payloadOf(holder Holder) returns Cell
	return match holder 'read'
		held(cell) gives cell.clone()
		empty gives Cell.create()
	end 'read'
end 'payloadOf'

function main() returns ExitCode
	let holder = Holder.held(Cell.create())
	var copy = payloadOf(holder)
	copy.level = 4
	return copy.level as ExitCode
end 'main'
```
```exitcode
4
```

<!-- test: a-let-payload-binding-goes-to-a-parameter-kept-in-a-let-payload -->
A record bound out of one `let` payload is stored into another, and the new holder names the same record.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias HolderArray = Array with Holder

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 3}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell)
	empty
end 'Holder'

type Shelf
	var holders as HolderArray

	static function create() returns Self
		return Self{holders: HolderArray.create(0)}
	end 'create'

	function shelve(mutates self, cell Cell)
		self.holders.push(Holder.held(cell.clone()))
	end 'shelve'

	function count() returns Integer
		return self.holders.count() as Integer
	end 'count'
end 'Shelf'

function main() returns ExitCode
	var shelf = Shelf.create()
	let source = Holder.held(Cell.create())
	match source 'copy'
		held(cell) then shelf.shelve(cell)
		empty then return 1
	end 'copy'
	return try shelf.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-var-read-again-after-it-is-passed-to-a-parameter-kept-in-a-let-payload -->
`shelve` keeps its parameter in a `let` payload, and a `var` handed to it and read again names the same record.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias HolderArray = Array with Holder

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 3}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell)
	empty
end 'Holder'

type Shelf
	var holders as HolderArray

	static function create() returns Self
		return Self{holders: HolderArray.create(0)}
	end 'create'

	function shelve(mutates self, cell Cell)
		self.holders.push(Holder.held(cell.clone()))
	end 'shelve'

	function count() returns Integer
		return self.holders.count() as Integer
	end 'count'
end 'Shelf'

function main() returns ExitCode
	var shelf = Shelf.create()
	var cell = Cell.create()
	shelf.shelve(cell)
	cell.level = 9
	return try shelf.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: an-all-let-record-and-a-scalar-go-into-let-payloads -->
A record whose fields are all `let` is a value type and a scalar owns no storage, so a `var` of either goes into a
`let` payload and stays usable afterwards.

```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export let x as Integer
	export let y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

union Mark
	at(point Point, tick Integer)
	cleared
end 'Mark'

function main() returns ExitCode
	let point = Point.create(3, y: 4)
	var tick = 5 as Integer
	let mark = Mark.at(point.clone(), tick: tick)
	tick = try tick + point.x otherwise panic("out of range")
	return match mark 'read'
		at(p, t) gives try (p.x + p.y + t + tick) as ExitCode otherwise panic("out of range")
		cleared gives 0
	end 'read'
end 'main'
```
```exitcode
20
```

<!-- test: error.a-var-is-moved-by-a-wrapper-that-stores-it-into-a-payload -->
`wrapOp` hands its parameter on to a function that stores it in a payload, so the call moves `scratch`, and the push to it after is refused, E3102.


```maxon
union Op
	call(callee ByteArray)
	nop
end 'Op'

function makeOp(consumes callee ByteArray) returns Op
	return Op.call(callee)
end 'makeOp'

function wrapOp(consumes callee ByteArray) returns Op
	return makeOp(callee)
end 'wrapOp'

function main() returns ExitCode
	var scratch = ByteArray.create(0)
	scratch.push(1)
	let op = wrapOp(scratch)
	scratch.push(2)
	return match op 'shape'
		call(callee) gives try callee.count() as ExitCode otherwise panic("out of range")
		nop gives 0
	end 'shape'
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:2: use of moved value 'scratch': its ownership moved to parameter 'callee'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-let-payload-of-an-aliased-array-stored-into-a-tuple -->
`Bytes` names the payload type, so the tuple column the two payloads are stored into is declared `Bytes`. `let (a, b)` binds both payloads' records, so the store is accepted.
```maxon
typealias Bytes = Array with Byte

union Parts
	parts(prefix Bytes, member Bytes)
	none
end 'Parts'

function split() returns Parts
	let a = Bytes.create(0)
	let b = Bytes.create(0)
	return Parts.parts(a, member: b)
end 'split'

function main() returns ExitCode
	let (a, b) = match split() 'm'
		parts(x, y) gives (x.clone(), y.clone())
		none panic("none")
	end 'm'
	return try (a.count() + b.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: a-let-payload-of-a-contested-alias-stored-into-a-tuple -->
The same program where `Bytes` is also declared, over another instance, in a second file. The name is contested, so it brands nothing and the tuple column is declared without a brand; the payloads are accepted the same way.
```maxon
// --- file: a.maxon
typealias Bytes = Array with Byte

union Parts
	parts(prefix Bytes, member Bytes)
	none
end 'Parts'

function split() returns Parts
	let a = Bytes.create(0)
	let b = Bytes.create(0)
	return Parts.parts(a, member: b)
end 'split'

function main() returns ExitCode
	let (a, b) = match split() 'm'
		parts(x, y) gives (x.clone(), y.clone())
		none panic("none")
	end 'm'
	return try (a.count() + b.count()) as ExitCode otherwise panic("out of range")
end 'main'

// --- file: b/b.maxon
typealias Bytes = Array with String

public function names() returns Count
	let xs = Bytes.create(0)
	return xs.count()
end 'names'
```
```exitcode
0
```

<!-- test: error.a-var-is-moved-by-a-wrapper-that-stores-it-into-a-payload-of-an-alias-over-an-alias -->
The payload's type `Grid` is an array of `Row`, which is itself an alias of an instance, so the payload's kind is spelled through both aliases; a `var` stored into it by a wrapper is moved, and the push to it after is refused, E3102.


```maxon
typealias Row = Array with Byte

typealias Grid = Array with Row

union Op
	call(grid Grid)
	nop
end 'Op'

function makeOp(consumes grid Grid) returns Op
	return Op.call(grid)
end 'makeOp'

function wrapOp(consumes grid Grid) returns Op
	return makeOp(grid)
end 'wrapOp'

function main() returns ExitCode
	var scratch = Grid.create(0)
	scratch.push(Row.create(0))
	let op = wrapOp(scratch)
	scratch.push(Row.create(0))
	return match op 'shape'
		call(grid) gives try grid.count() as ExitCode otherwise panic("out of range")
		nop gives 0
	end 'shape'
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:2: use of moved value 'scratch': its ownership moved to parameter 'grid'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-let-payload-passed-to-a-constructor-that-stores-it -->
`Shape.create` stores its parameter into a `var` field, and the record bound out of the `let` payload may be passed to it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 0}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell)
	empty
end 'Holder'

type Shape
	export var cell as Cell

	static function create(cell Cell) returns Self
		return Self{cell: cell.clone()}
	end 'create'
end 'Shape'

function shapeOf(holder Holder) returns Shape
	match holder 'which'
		held(cell) then return Shape.create(cell)
		empty then return Shape.create(Cell.create())
	end 'which'
end 'shapeOf'

function main() returns ExitCode
	let holder = Holder.held(Cell.create())
	let shape = shapeOf(holder)
	return try shape.cell.level as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: a-let-payload-projected-into-a-tuple-is-read-by-the-caller -->
A tuple lends its items: the projection returns the payload's record and the caller reads it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Cell
	export var level as Integer

	static function create() returns Self
		return Self{level: 4}
	end 'create'
end 'Cell'

union Holder
	held(cell Cell, tag Integer)
	empty
end 'Holder'

function partsOf(holder Holder) returns (Cell, Integer)
	match holder 'which'
		held(cell, tag) then return (cell.clone(), tag)
		empty then return (Cell.create(), 0)
	end 'which'
end 'partsOf'

function main() returns ExitCode
	let holder = Holder.held(Cell.create(), tag: 3)
	let parts = partsOf(holder)
	print("{parts.0.level} {parts.1}\n")
	return 0
end 'main'
```
```stdout
4 3
```
```exitcode
0
```
