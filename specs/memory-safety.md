---
feature: memory-safety
status: experimental
keywords: [clone, cloneable, deep-copy, move, equatable, union, array, shared-record, field]
category: core
---

# Memory Safety

## Documentation

### `.clone()` is the only copy

A record, a union, a `String` or a container has one owner. Binding one name to another moves the value, so
no second name stands for it. `.clone()` is the one construct that makes a second, independent value:

```text
function demo()
	let a = Point.create(1, y: 2)
	var b = a.clone()   // b is a new, independent copy
	b.x = 99            // a.x is still 1
end 'demo'
```

A struct can be cloned once every field can be, and a union once every case payload can be. A field held
at an interface type can be cloned when the interface `extends Copyable`; a conformer that cannot be
copied, because it holds a value with a destructor, cannot implement such an interface (`E3918`).

### A clone must reach every heap record the value owns

The copy is only independent if it stops sharing at every level, and the shapes an
aggregate can take are what make that non-trivial:

- an **Array of structs** must copy each element record, or a write through the
  clone's element lands on the original's, and a growth then frees a buffer of
  pointers nobody owns twice;
- an **Array of arrays** must reach one level further down, so growing the clone's
  inner array leaves the original's at its old length;
- a **clone of a clone** must take its own buffer rather than share the buffer the
  first clone just filled;
- an **Array of strings** must copy the string records, so extending a clone's string
  leaves the original's as it was;
- an **Array of unions** must rebuild each live case from independent payloads, so
  a payload-carrying arm copies its payload and a payload-less arm rebuilds as
  itself;
- a **struct with a union field** carries the conformance in through that field,
  so its own clone must reach through it;
- a **field held at an interface type** is copied through the conformer it holds,
  at any depth, and a conformer that holds its own interface is a chain, not a cycle.

An element of a clone is changed by taking it out (`pop`, `remove`), changing it
and putting it back; the original's element, read afterwards, still holds what it did.

### Equality

`==` compares contents and requires the operand type to support it. There is no operator that asks
whether two names denote the same record, since a value has one owner: the cases ask about the COPY
through a write to it, and through each of the two values being released once.

### A shared immortal record may never be written through

A never-mutated literal and an empty container are each emitted once, as a shared
immortal record. That is safe only while nothing can write through them, and a
value stored into a heap PLACE (a struct field, a container slot, a union payload)
can always be fetched back out and written through. Such a value gets its own
record: the write would otherwise grow the shared one in place, so an untouched
occurrence of the same value elsewhere would read the mutated bytes, and the grown
buffer would leak because an immortal record has no destructor.

### A field's record has one owner

A struct field holding a managed value is owned by the struct. Binding the field to a name moves
the record out of the struct (`E3102` on the next use of the whole), and a call that is handed the
field and the struct that holds it, with the struct passed `mutates`, is refused (`E3186`), so no
second name can see a write made through the field.

## Tests

<!-- test: assignment-creates-alias -->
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
	var a = Point.create(1, y: 2)
	var b = a
	b.x = 99
	a = b
	print("{a.x}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99
```

<!-- test: auto-cloneable -->
A struct all of whose fields can be cloned can be cloned itself: `clone()` makes a second `Point`, and a
write to the copy leaves the original as it was.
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
	let a = Point.create(10, y: 20)
	var b = a.clone()
	b.x = 99
	return try (a.x + a.y) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: string-clone -->
A `String` clone is a record of its own with the same text. The source is read after the clone is made, and
each of the two is released once.
```maxon
function main() returns ExitCode
	let a = "hello"
	let b = a.clone()
	if a == b 'same'
		return 1
	end 'same'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-clone -->
An `Array` clone is an array of its own: pushing onto the copy leaves the source at the length it had.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(1)
	a.push(2)
	a.push(3)
	var b = a.clone()
	b.push(4)
	print("{a.count()} {b.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 4
```

<!-- test: clone-of-struct-array-survives-a-write-and-a-growth -->
### A cloned Array of STRUCTS is independent under both mutation and growth
Growth is the half that a shared element makes fatal rather than merely wrong: pushing past the
clone's capacity copies its buffer, and a buffer of element pointers nobody owns twice is freed
twice. The write takes the clone's element out with `pop`, changes it and pushes it back, so a record the
two arrays shared would be changed in the original too.
```maxon
typealias Integer = int(i64.min to i64.max)

type Leaf
	export var label as String
	export var value as Integer

	static function create(consumes label String, value Integer) returns Self
		return Self{label: label, value: value}
	end 'create'
end 'Leaf'

typealias Leaves = Array with Leaf

function main() returns ExitCode
	var a = Leaves.create(0)
	a.push(Leaf.create("original label long enough for a heap record", value: 10))
	var b = a.clone()
	var cloned = try b.pop() otherwise panic("no leaf")
	cloned.label = "mutated"
	b.push(cloned)
	b.push(Leaf.create("second label long enough for a heap record", value: 20))
	let kept = a.get(0)
	let reread = b.get(0)
	print("{a.count()}:{kept.label}\n")
	print("{b.count()}:{reread.label}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1:original label long enough for a heap record
2:mutated
```

<!-- test: clone-of-nested-array-copies-the-inner-array -->
### Cloning an Array of ARRAYS copies the inner arrays
The element is itself a container, so the copy has to reach one level further down: growing the
clone's inner array must leave the original's inner array at the length it had.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Row = Array with Integer

typealias Grid = Array with Row

function main() returns ExitCode
	var a = Grid.create(0)
	var row = Row.create(0)
	row.push(1)
	a.push(row)
	let b = a.clone()
	var clonedRow = (try b.get(0) otherwise panic("no row")).clone()
	clonedRow.push(2)
	let keptRow = a.get(0)
	print("{keptRow.count()} {clonedRow.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: clone-of-a-clone-is-independent-of-both -->
### Cloning a CLONE copies the elements again
The second clone's source is itself a clone, and it has to take a buffer of its own and copy the
elements into it, so that `a.clone().clone()` shares no element with the first clone.
```maxon
typealias Integer = int(i64.min to i64.max)

type Leaf
	export var label as String
	export var value as Integer

	static function create(label String, value Integer) returns Self
		return Self{label: label.clone(), value: value}
	end 'create'
end 'Leaf'

typealias Leaves = Array with Leaf

function main() returns ExitCode
	var a = Leaves.create(0)
	a.push(Leaf.create("original label long enough for a heap record", value: 10))
	let b = a.clone()
	let c = b.clone()
	var cloned = (try c.get(0) otherwise panic("no leaf")).clone()
	cloned.label = "mutated"
	let fromA = a.get(0)
	let fromB = try b.get(0) otherwise panic("no leaf")
	print("{fromA.label}\n{fromB.label}\n{cloned.label}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
original label long enough for a heap record
original label long enough for a heap record
mutated
```

<!-- test: clone-of-string-array-copies-its-strings -->
### Cloning an Array of STRINGS copies the strings
A `String` element is as writable as a struct one — `append` mutates the record the element slot
points at — so sharing it makes the clone and the original one string.
```maxon
typealias Words = Array with String

function main() returns ExitCode
	var a = Words.create(0)
	a.push("original word long enough for a heap record")
	let b = a.clone()
	var cloned = (try b.get(0) otherwise panic("no word")).clone()
	cloned = "{cloned} and a tail"
	let kept = a.get(0)
	print("{kept}\n{cloned}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
original word long enough for a heap record
original word long enough for a heap record and a tail
```

<!-- test: clone-of-union-array-copies-the-payload -->
### Cloning an Array of UNIONS copies each live case's payload
A union with a payload is a heap box holding heap pointers, so a copied element slot is a second
name for the SAME box and the same payload record; uncopied, a write through the clone's payload
would be a write to the original's. The clone's element is taken out with `remove`, and its payload is
changed by a function that owns it.
```maxon
type Item
	export var label as String

	static function create(consumes label String) returns Item
		return Self{label: label}
	end 'create'

	function rename(mutates self, consumes to String)
		self.label = to
	end 'rename'
end 'Item'

union Op
	holds(item Item)
	none
end 'Op'

typealias Ops = Array with Op

function renamed(consumes item Item) returns Item
	var changed = item
	changed.rename("MUTATED")
	return changed
end 'renamed'

function main() returns ExitCode
	var a = Ops.create(0)
	a.push(Op.holds(Item.create("original label long enough for a heap record")))
	var b = a.clone()
	let bOp = try b.remove(0) otherwise panic("no op")
	match consumes bOp 'mut'
		holds(it) then print("b holds: {renamed(it).label}\n")
		none then return 3
	end 'mut'
	let aOp = a.get(0)
	match aOp 'read'
		holds(it) then print("a holds: {it.label}\n")
		none then return 4
	end 'read'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
b holds: MUTATED
a holds: original label long enough for a heap record
```

<!-- test: clone-of-union-array-with-string-payload -->
### A union payload that is a String is copied too
`String` is the payload a union carries most often. The clone's element is taken out and read while
the original keeps its own: the two arrays hold two payload records, each released once.
```maxon
union Word
	spelled(text String)
	blank
end 'Word'

typealias Words = Array with Word

function payloadOf(w Word) returns String
	match w 'p'
		spelled(text) then return text.clone()
		blank then return "blank"
	end 'p'
end 'payloadOf'

function main() returns ExitCode
	var a = Words.create(0)
	a.push(Word.spelled("original word long enough for a heap record"))
	var b = a.clone()
	let wb = try b.pop() otherwise Word.blank
	print("independent: {payloadOf(wb)}\n")
	print("kept: {payloadOf(a.get(0))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
independent: original word long enough for a heap record
kept: original word long enough for a heap record
```

<!-- test: clone-of-union-array-mixes-payload-and-payload-less-arms -->
### A payload-less arm survives the copy as itself
The cloner dispatches on the tag, so an arm carrying nothing has to rebuild as that arm rather
than fall into a neighbour's payload rebuild. Both arms sit in one array here, so a single copy
walks both paths, and the filled one still has to come out with a payload record of its own.
```maxon
union Slot
	filled(text String)
	empty
end 'Slot'

typealias Slots = Array with Slot

function textOf(s Slot) returns String
	match s 'kind'
		filled(text) then return text.clone()
		empty then return "empty"
	end 'kind'
end 'textOf'

function main() returns ExitCode
	var a = Slots.create(0)
	a.push(Slot.filled("filled with a heap record"))
	a.push(Slot.empty)
	var b = a.clone()
	let b1 = try b.pop() otherwise Slot.filled("wrong")
	let b0 = try b.pop() otherwise Slot.empty
	print("{textOf(b0)}|{textOf(b1)}\n")
	print("{textOf(a.get(0))}|{textOf(a.get(1))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
filled with a heap record|empty
filled with a heap record|empty
```

<!-- test: clone-of-a-union-value-is-independent -->
### `.clone()` on a union value hands back an independent box
A union is cloneable once every payload is, so the method `u.clone()` resolves to has to exist and has to
deep-copy: a clone sharing the payload would make the two boxes one value.
```maxon
type Item
	export var label as String

	static function create(consumes label String) returns Item
		return Self{label: label}
	end 'create'
end 'Item'

union Op
	holds(item Item)
	none
end 'Op'

function mutated(consumes item Item) returns Item
	var changed = item
	changed.label = "MUTATED"
	return changed
end 'mutated'

function main() returns ExitCode
	let a = Op.holds(Item.create("original label long enough for a heap record"))
	let b = a.clone()
	match consumes b 'mut'
		holds(it) then print("b holds: {mutated(it).label}\n")
		none then return 3
	end 'mut'
	match a 'read'
		holds(it) then print("a holds: {it.label}\n")
		none then return 4
	end 'read'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
b holds: MUTATED
a holds: original label long enough for a heap record
```

<!-- test: clone-of-a-record-holding-an-interface-value-is-deep -->
### A clone reaches through a field held at an interface type
Which conformer such a field holds is a run-time fact, so the copy goes through a clone word in the
witness table the value carries. Copying the two words alone would leave the clone and the original
owning one box. The interface extends `Copyable`, so every conformer can be cloned and the record that
holds one is cloneable.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape extends Copyable
	function area() returns Integer
	function grow(mutates self)
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'

	function grow(mutates self)
		self.side = try self.side + 1 otherwise panic("out of range")
	end 'grow'
end 'Square'

type Holder
	export var shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let a = Holder.create(Square.create(2))
	var b = a.clone()
	b.shape.grow()
	print("{a.shape.area()} {b.shape.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 9
```

<!-- test: clone-of-an-array-of-records-holding-an-interface-value-is-deep -->
### An array of such records copies each element's interface-typed field
The array's clone copies every element record, and each element's own cloner reaches its
interface-typed field the same way. A record HOLDING a value at an interface type is a cloneable
element when the interface extends `Copyable`; a fat pointer as the element itself is not one, because
an element slot is one word. The write takes the clone's element out with `pop` and puts it back, so a box
that the two arrays shared would be grown in the original too.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape extends Copyable
	function area() returns Integer
	function grow(mutates self)
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'

	function grow(mutates self)
		self.side = try self.side + 1 otherwise panic("out of range")
	end 'grow'
end 'Square'

type Holder
	export var shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

typealias Holders = Array with Holder

function main() returns ExitCode
	var a = Holders.create(0)
	a.push(Holder.create(Square.create(2)))
	var b = a.clone()
	var grown = try b.pop() otherwise panic("no holder")
	grown.shape.grow()
	b.push(grown)
	let kept = a.get(0)
	let reread = b.get(0)
	print("{kept.shape.area()} {reread.shape.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 9
```

<!-- test: error.clone-of-a-record-holding-an-interface-whose-conformer-owns-a-handle-is-refused -->
### The clone is admitted only if EVERY conformer can be copied
The conformer a field holds is not known until it runs, so the interface is what has to promise the copy:
a `Shape` that extends `Copyable` admits only conformers that can be copied. `Tap`, which holds a
`TcpClient`, cannot be, so it cannot implement such a `Shape`, although the only `Holder` the program
builds holds a `Square`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape extends Copyable
	function area() returns Integer
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

type Tap implements Shape
	var client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'

	function area() returns Integer
		return 1
	end 'area'
end 'Tap'

type Holder
	export var shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function areaOfACopy(a Holder) returns ExitCode
	let b = a.clone()
	return try b.shape.area() as ExitCode otherwise panic("out of range")
end 'areaOfACopy'

function main() returns ExitCode
	return areaOfACopy(Holder.create(Square.create(2)))
end 'main'
```
```maxoncstderr
error E3918: <fragment>:20:6: 'Tap' cannot implement Shape, which extends Copyable: 'Tap' holds 'TcpClient' in its field 'client'; 'TcpClient' has a destructor; a 'TcpClient' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.clone-of-a-record-holding-an-interface-whose-conformer-owns-a-machine-pin-is-refused -->
### The clone is admitted only if EVERY conformer can be copied
The conformer a field holds is not known until it runs, so the interface is what has to promise the copy:
a `Shape` that extends `Copyable` admits only conformers that can be copied. `Tap`, which holds a
`MachinePin`, cannot be, so it cannot implement such a `Shape`, although the only `Holder` the program
builds holds a `Square`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape extends Copyable
	function area() returns Integer
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

type Tap implements Shape
	var pin as MachinePin

	static function create(consumes pin MachinePin) returns Self
		return Self{pin: pin}
	end 'create'

	function area() returns Integer
		return 1
	end 'area'
end 'Tap'

type Holder
	export var shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function areaOfACopy(a Holder) returns ExitCode
	let b = a.clone()
	return try b.shape.area() as ExitCode otherwise panic("out of range")
end 'areaOfACopy'

function main() returns ExitCode
	return areaOfACopy(Holder.create(Square.create(2)))
end 'main'
```
```maxoncstderr
error E3918: <fragment>:20:6: 'Tap' cannot implement Shape, which extends Copyable: 'Tap' holds 'MachinePin' in its field 'pin'; 'MachinePin' has a destructor; a 'MachinePin' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: clone-of-a-record-holding-a-record-that-holds-an-interface-value-is-deep -->
### A nested record's interface-typed field is reached too
The field is found at any depth: a record whose field is a record whose field is held at an interface
type clones deeply, and the gate that admits the clone walks the same nesting.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape extends Copyable
	function area() returns Integer
	function grow(mutates self)
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'

	function grow(mutates self)
		self.side = try self.side + 1 otherwise panic("out of range")
	end 'grow'
end 'Square'

type Holder
	export var shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Outer
	export var holder as Holder

	static function create(consumes holder Holder) returns Self
		return Self{holder: holder}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let a = Outer.create(Holder.create(Square.create(2)))
	var b = a.clone()
	b.holder.shape.grow()
	print("{a.holder.shape.area()} {b.holder.shape.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 9
```

<!-- test: a-conformer-that-holds-its-own-interface-clones-through-every-level -->
### A conformer holding its own interface is a tree, and its clone reaches every level
A type that conforms to `Shape` and holds a `Shape` is accepted: a value has one owner, so the holding
is a chain and not a cycle. The clone gate walks the conformers of `Shape`, one of which holds a `Shape`
again, and has to terminate on that shape; the copy then reaches the inner box, so growing the clone's
inner `Dot` leaves the original's alone.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape extends Copyable
	function area() returns Integer
	function grow(mutates self)
end 'Shape'

type Dot implements Shape
	var v as Integer

	static function create(v Integer) returns Self
		return Self{v: v}
	end 'create'

	function area() returns Integer
		return self.v
	end 'area'

	function grow(mutates self)
		self.v = try self.v + 1 otherwise panic("out of range")
	end 'grow'
end 'Dot'

type Scaled implements Shape
	var inner as Shape

	static function create(consumes inner Shape) returns Self
		return Self{inner: inner}
	end 'create'

	function area() returns Integer
		return try self.inner.area() * 2 otherwise panic("out of range")
	end 'area'

	function grow(mutates self)
		self.inner.grow()
	end 'grow'
end 'Scaled'

type Holder
	export var shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let a = Holder.create(Scaled.create(Dot.create(2)))
	var b = a.clone()
	b.shape.grow()
	print("{a.shape.area()} {b.shape.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 6
```

<!-- test: error.clone-of-a-record-holding-an-interface-a-handle-owner-conforms-to-through-an-extension-is-refused -->
### A conformance by extension counts, and follows `extends`
A conformance declared by `extension T implements I` is a conformance, and an interface that `extends`
`Shape` carries the promise of `Shape`: a `Drawable` is a `Copyable` too, so a type that holds a handle
cannot take it on by an extension either, although the only `Holder` the program builds holds a `Square`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape extends Copyable
	function area() returns Integer
end 'Shape'

interface Drawable extends Shape
	function draw() returns Integer
end 'Drawable'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

type Tap
	var client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'
end 'Tap'

extension Tap implements Drawable
	function area() returns Integer
		return 1
	end 'area'

	function draw() returns Integer
		return 2
	end 'draw'
end 'Tap'

type Holder
	export var shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function areaOfACopy(a Holder) returns ExitCode
	let b = a.clone()
	return try b.shape.area() as ExitCode otherwise panic("out of range")
end 'areaOfACopy'

function main() returns ExitCode
	return areaOfACopy(Holder.create(Square.create(2)))
end 'main'
```
```maxoncstderr
error E3918: <fragment>:32:11: 'Tap' cannot implement Drawable, which extends Copyable: 'Tap' holds 'TcpClient' in its field 'client'; 'TcpClient' has a destructor; a 'TcpClient' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: clone-of-struct-with-union-field-copies-the-payload -->
### Cloning a struct whose FIELD is a union copies that union
A struct is cloneable once every field is, so a union field is what carries the conformance
into the struct, and the struct's own clone has to reach through it. Copying the field by
pointer leaves the clone and the original sharing one box.
```maxon
type Item
	export var label as String

	static function create(consumes label String) returns Item
		return Self{label: label}
	end 'create'

	function rename(mutates self, consumes to String)
		self.label = to
	end 'rename'
end 'Item'

union Op
	holds(item Item)
	none
end 'Op'

type Decl
	export var op as Op

	static function create(consumes op Op) returns Decl
		return Self{op: op}
	end 'create'
end 'Decl'

function renamed(consumes item Item) returns Item
	var changed = item
	changed.rename("MUTATED")
	return changed
end 'renamed'

function main() returns ExitCode
	let a = Decl.create(Op.holds(Item.create("original label long enough for a heap record")))
	var b = a.clone()
	match consumes b.op 'mut'
		holds(it) then print("b holds: {renamed(it).label}\n")
		none then return 3
	end 'mut'
	match a.op 'read'
		holds(it) then print("a holds: {it.label}\n")
		none then return 4
	end 'read'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
b holds: MUTATED
a holds: original label long enough for a heap record
```

<!-- test: error.a-match-over-the-union-field-of-a-let-clone-cannot-write-its-payload -->
The twin of the case above: the match binding borrows the payload from the clone's field, so `rename`
through it is refused whether the clone is a `let` or a `var`. The payload is changed by taking it out,
with `match consumes`, as the case above does.
```maxon
type Item
	export var label as String

	static function create(consumes label String) returns Item
		return Self{label: label}
	end 'create'

	function rename(mutates self, consumes to String)
		self.label = to
	end 'rename'
end 'Item'

union Op
	holds(item Item)
	none
end 'Op'

type Decl
	export var op as Op

	static function create(consumes op Op) returns Decl
		return Self{op: op}
	end 'create'
end 'Decl'

function main() returns ExitCode
	let a = Decl.create(Op.holds(Item.create("original label long enough for a heap record")))
	let b = a.clone()
	match b.op 'mut'
		holds(it) then it.rename("MUTATED")
		none then return 3
	end 'mut'
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:31:18: 'it' borrows part of the match subject and cannot be changed; copy it into a var first: 'var x = it.clone()', or change the subject itself instead of a binding of it
```

<!-- test: clone-of-a-many-case-union-dispatches-every-tag -->
### Every arm of a many-case union rebuilds as itself
Enough cases to take the JUMP TABLE rather than a compare chain — the dispatch strategy is chosen by
interval count, so a union with two arms never reaches the one a union with five does. The arms here
are deliberately unalike: a nested UNION payload, an ARRAY payload, a TWO-payload arm, a payload-less arm
and a scalar arm, so a tag landing in the wrong block shows up as the wrong text rather than as a crash.
The clone is read beside the original, and both arrays release a nested payload of their own.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Words = Array with String

union Inner
	text(s String)
	none
end 'Inner'

union Outer
	wraps(i Inner)
	holds(w Words)
	pair(flag bool, n Integer)
	blank
	plain(n Integer)
end 'Outer'

typealias Outers = Array with Outer

function innerTextOf(i Inner) returns String
	match i 'j'
		text(s) then return s.clone()
		none then return "inner-none"
	end 'j'
end 'innerTextOf'

function describe(o Outer) returns String
	match o 'k'
		wraps(i) then return "wraps:{innerTextOf(i)}"
		holds(w) then return "holds:{w.count()}"
		pair(flag, n) then return "pair:{flag}:{n}"
		blank then return "blank"
		plain(n) then return "plain:{n}"
	end 'k'
end 'describe'

function main() returns ExitCode
	var w = Words.create(0)
	w.push("inner element long enough for a heap record")
	var a = Outers.create(0)
	a.push(Outer.wraps(Inner.text("nested payload long enough for a heap record")))
	a.push(Outer.holds(w))
	a.push(Outer.pair(true, n: 3))
	a.push(Outer.blank)
	a.push(Outer.plain(7))
	let b = a.clone()
	var out = ""
	for o in b 'each'
		out = "{out}{describe(o)}|"
	end 'each'
	print("{out}\n")
	let b0 = try b.get(0) otherwise panic("no element")
	print("{describe(a.get(0))}\n{describe(b0)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wraps:nested payload long enough for a heap record|holds:1|pair:true:3|blank|plain:7|
wraps:nested payload long enough for a heap record
wraps:nested payload long enough for a heap record
```

<!-- test: eq-requires-equatable -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias FnTypeAlias1 = function() returns Integer

type Callback
	export var fn as FnTypeAlias1

	static function create(consumes fn FnTypeAlias1) returns Self
		return Self{fn: fn}
	end 'create'
end 'Callback'

function main() returns ExitCode
	let a = Callback.create(main)
	let b = Callback.create(main)
	if a == b 'eq'
		return 1
	end 'eq'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/memory-safety/eq-requires-equatable.maxon:17:7: cannot compare two values of 'Callback' with '==': 'Callback' declares no 'equals', so the comparison would be answered by the two values' addresses; declare 'equals', or compare the contents explicitly
```

<!-- test: shared-record-not-written-through-an-append-to-an-empty-string -->
An empty `String` literal is one shared record. `a = "{a}AAA"` appends in place when `a` owns its buffer, so
if `a` still named the shared empty record the append would publish its length to every other empty
string: the two reads below say it did not.
```maxon
function main() returns ExitCode
	var a = ""
	let b = ""
	let before = a.clone()
	a = "{a}AAA"
	print("a={a.byteLength()} b={b.byteLength()} before=[{before}]")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=3 b=0 before=[]
```

<!-- test: shared-record-not-written-through-a-union-payload -->
A union payload is a place too. The `String` reading of it: a `var` that took the payload matched out of
one union and then grows must not reach an untouched literal of the same text.
```maxon
union Tagged
	named(name String)
end 'Tagged'

function main() returns ExitCode
	let boxed = Tagged.named("tag")
	var grown = ""
	match boxed 'grow'
		named(n) then grown = n.clone()
	end 'grow'
	grown = "{grown}!"
	let untouched = "tag"
	print("grown={grown} untouched={untouched}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
grown=tag! untouched=tag
```

<!-- test: mutated-payload-bound-inside-the-arm-frees-its-record -->
The same accounting one binding-shape over: a `var` takes the payload bound inside the arm, is appended to,
and never escapes. The grown record is freed with the `var`, so a leak fails the case.
```maxon
union Word
	spelled(text String)
	blank
end 'Word'

function main() returns ExitCode
	let a = Word.spelled("head, long enough to be a real heap allocation")
	var grown = ""
	match a 'm'
		spelled(text) then grown = text.clone()
		blank then return 1
	end 'm'
	grown = "{grown} tail"
	print(grown)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
head, long enough to be a real heap allocation tail
```

### A field's record has one owner

A struct field holding a managed value is owned by the struct, so no second name can see a write made
through the field. Both cases below refuse the two places a second name could come from: a binding taken
before the write, and a parameter of a function that performs the write by another route to the same
object. The refusals bound what an optimizer may assume about such a field: with no second name, swapping
the field's record at a write needs no proof that another handle is dead.

<!-- test: error.a-binding-of-a-field-moves-its-record-out-of-the-holder -->
A field's record has one owner: `let borrowed = h.sites` moves it out of `h`, so the holder cannot be used as
a whole until the field is assigned again, and no second name can see the write that `h.add(1)` makes.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder
	export var sites as IntArray

	static function create() returns Self
		return Self{sites: IntArray.create(0)}
	end 'create'

	function add(mutates self, x Integer)
		sites.push(x)
	end 'add'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	let borrowed = h.sites
	h.add(1)
	print("borrowed={borrowed.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:21:2: 'h' lost 'h.sites', which was moved into variable 'borrowed' at line 20, so it cannot be used as a whole; use its other fields, or assign 'h.sites' again first
```

<!-- test: error.a-field-and-its-holder-are-not-both-passed-when-the-holder-is-mutated -->
`through` is handed the column and the holder separately and writes through the holder. Were the column the
record that write lands on, the callee would reach one place through two names, so the call is refused;
nothing in `through` or in `add` has to name the column and the field together for the call to be wrong.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder
	export var sites as IntArray

	static function create() returns Self
		return Self{sites: IntArray.create(0)}
	end 'create'

	function add(mutates self, x Integer)
		sites.push(x)
	end 'add'
end 'Holder'

function through(col IntArray, mutates holder Holder) returns Integer
	holder.add(1)
	return col.count()
end 'through'

function main() returns ExitCode
	var h = Holder.create()
	let seen = through(h.sites, holder: h)
	print("param saw={seen}")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:25:38: 'h.sites' and 'h' overlap, and 'h' is passed mutates, so the callee would reach one place through two names; pass separate values, or pass a copy of the borrowed one: 'h.sites.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```
