---
feature: memory-safety
status: experimental
keywords: [clone, cloneable, deep-copy, alias, equatable, union, array, shared-record, field]
category: core
---

# Memory Safety

## Documentation

### `.clone()` is the only copy

Everything managed in Maxon is a reference. Binding one name to another never
duplicates the value it names — see `specs/moves.md` for what a bare-reference
bind does with the ownership instead. `.clone()` is the one construct that makes a
second, independent value:

```text
function demo()
	let a = Point.create(1, y: 2)
	var b = a.clone()   // b is a new, independent copy
	b.x = 99            // a.x is still 1
end 'demo'
```

Conformance to `Cloneable` is auto-generated: a struct conforms once every field
does, and a union conforms once every case payload does. Resolution is a fixpoint
over members that already conform, so a type reachable from its own members — a
struct or a union that holds itself — never enters the set.

### A clone must reach every heap record the value owns

The copy is only independent if it stops sharing at every level, and the shapes an
aggregate can take are what make that non-trivial:

- an **Array of structs** must copy each element record, or a write through the
  clone's element lands on the original's — and a growth then frees a buffer of
  pointers nobody owns twice;
- an **Array of arrays** must reach one level further down, so growing the clone's
  inner array leaves the original's at its old length;
- a **clone of a clone** must take its own buffer rather than share the buffer the
  first clone just filled;
- an **Array of strings** must copy the string records, because `append` writes
  the record the element slot points at;
- an **Array of unions** must rebuild each live case from independent payloads, so
  a payload-carrying arm copies its payload and a payload-less arm rebuilds as
  itself;
- a **struct with a union field** carries the conformance in through that field,
  so its own cloner must reach through it.

### Equality

`==` compares contents and requires the operand type to support it; `is` compares
reference identity — whether two names denote the same heap record. `is` is what
these cases ask when the question is about the COPY rather than about the value,
because it cannot be satisfied by two records that merely agree.

### A shared immortal record may never be written through

A never-mutated literal and an empty container are each emitted once, as a shared
immortal record. That is safe only while nothing can write through them, and a
value stored into a heap PLACE — a struct field, a container slot, a union payload
— can always be fetched back out and written through. Such a value gets its own
record: the write would otherwise grow the shared one in place, so an untouched
occurrence of the same value elsewhere would read the mutated bytes, and the grown
buffer would leak because an immortal record's destructor is 0.

### A field's record is reachable by more than the field

A struct field holding a managed value hands the SAME record to everything that
reads it, and that record keeps answering after a write through the field, whoever
performed the write. This bounds what an optimizer may do with such a field:
swapping the field's record at a write would require proving no other handle is
live, and a handle need not even be bound to a name — it can be an argument.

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
<!-- skip: minimaxon has no identity operator -->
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
	let b = a.clone()
	b.x = 99
	// TODO: minimaxon has no identity operator
	if a is not b 'diff'
		return a.x + a.y
	end 'diff'
	return 0
end 'main'
```
```exitcode
30
```

<!-- test: string-clone -->
<!-- skip: minimaxon has no identity operator -->
```maxon
function main() returns ExitCode
	let a = "hello"
	let b = a.clone()
	// TODO: minimaxon has no identity operator
	if a is not b 'diff'
		return 1
	end 'diff'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: array-clone -->
<!-- skip: minimaxon has no identity operator -->
```maxon
function main() returns ExitCode
	let a = [1, 2, 3]
	let b = a.clone()
	// TODO: minimaxon has no identity operator
	if a is not b 'diff'
		return 1
	end 'diff'
	return 0
end 'main'
```
```exitcode
1
```

<!-- test: clone-of-struct-array-survives-a-write-and-a-growth -->
<!-- skip: language difference: a value has one owner, so the copy of an element that the conversion binds to a var (var x = a.get(i).clone(), which fix writes) changes alone and the array's element keeps its value, where maxon's binding shares the element's record by a reference count and sees the write (README, Where it differs from Maxon: A value has one owner) -->
### A cloned Array of STRUCTS is independent under both mutation and growth
Growth is the half that a shared element makes fatal rather than merely wrong: pushing past the
clone's capacity copies its buffer, and a buffer of element pointers nobody owns twice is freed
twice.
```maxon
typealias Integer = int(i64.min to i64.max)

type Leaf
	export var label as String
	export var value as Integer

	static function create(label String, value Integer) returns Self
		return Self{label: label, value: value}
	end 'create'
end 'Leaf'

typealias Leaves = Array with Leaf

function main() returns ExitCode
	let a = Leaves.create(0)
	a.push(Leaf.create("original label long enough for a heap record", value: 10))
	let b = a.clone()
	let cloned = try b.get(0) otherwise panic("no leaf")
	cloned.label = "mutated"
	b.push(Leaf.create("second label long enough for a heap record", value: 20))
	let kept = try a.get(0) otherwise panic("no leaf")
	let reread = try b.get(0) otherwise panic("no leaf")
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
`Array.clone` hands back a view onto the buffer it just filled, so the second clone's source is a
view rather than an owned buffer — and a view has no buffer of its own to put element copies in.
The second clone has to take its own buffer for exactly that reason; taking the view arm made
`a.clone().clone()` share the first clone's elements.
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
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
### Cloning an Array of UNIONS copies each live case's payload
A union with a payload is a heap box holding heap pointers, so a copied element slot is a second
name for the SAME box and the same payload record; uncopied, a write through the clone's payload
would be a write to the original's.
```maxon
type Item
	export var label as String

	static function create(label String) returns Item
		return Self{label: label}
	end 'create'

	function rename(to String)
		self.label = to
	end 'rename'
end 'Item'

union Op
	holds(item Item)
	none
end 'Op'

typealias Ops = Array with Op

function main() returns ExitCode
	let a = Ops.create(0)
	a.push(Op.holds(Item.create("original label long enough for a heap record")))
	let b = a.clone()
	let bOp = try b.get(0) otherwise Op.none
	match bOp 'mut'
		holds(it) then it.rename("MUTATED")
		none then return 3
	end 'mut'
	let aOp = try a.get(0) otherwise Op.none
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
a holds: original label long enough for a heap record
```

<!-- test: clone-of-union-array-with-string-payload -->
<!-- skip: minimaxon has no identity operator -->
### A union payload that is a String is copied too
`String` is the payload a union carries most often. Reference identity is what the copy is
ABOUT, so it is what the case asks: a retained element leaves both arrays' payloads as one heap
record, and `is` says so without mutating anything.
```maxon
union Word
	spelled(text String)
	blank
end 'Word'

typealias Words = Array with Word

function payloadOf(w Word) returns String
	match w 'p'
		spelled(text) then return text
		blank then return "blank"
	end 'p'
end 'payloadOf'

function main() returns ExitCode
	let a = Words.create(0)
	a.push(Word.spelled("original word long enough for a heap record"))
	let b = a.clone()
	let wa = try a.get(0) otherwise Word.blank
	let wb = try b.get(0) otherwise Word.blank
	// TODO: minimaxon has no identity operator
	if payloadOf(wa) is payloadOf(wb) 'shared'
		print("shared\n")
		return 0
	end 'shared'
	print("independent: {payloadOf(wb)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
independent: original word long enough for a heap record
```

<!-- test: clone-of-union-array-mixes-payload-and-payload-less-arms -->
<!-- skip: minimaxon has no identity operator -->
### A payload-less arm survives the copy as itself
The cloner dispatches on the tag, so an arm carrying nothing has to rebuild as that arm rather
than fall into a neighbour's payload rebuild. Both arms sit in one array here, so a single copy
walks both paths — and the filled one still has to come out independent.
```maxon
union Slot
	filled(text String)
	empty
end 'Slot'

typealias Slots = Array with Slot

function textOf(s Slot) returns String
	match s 'kind'
		filled(text) then return text
		empty then return "empty"
	end 'kind'
end 'textOf'

function main() returns ExitCode
	let a = Slots.create(0)
	a.push(Slot.filled("filled with a heap record"))
	a.push(Slot.empty)
	let b = a.clone()
	let a0 = try a.get(0) otherwise Slot.empty
	let b0 = try b.get(0) otherwise Slot.empty
	let b1 = try b.get(1) otherwise Slot.filled("wrong")
	// TODO: minimaxon has no identity operator
	if textOf(a0) is textOf(b0) 'shared'
		print("shared|{textOf(b1)}\n")
		return 0
	end 'shared'
	print("{textOf(b0)}|{textOf(b1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
filled with a heap record|empty
```

<!-- test: clone-of-a-union-value-is-independent -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
### `.clone()` on a union value hands back an independent box
Auto-conformance is what makes `u.clone()` resolve at all, so the method it resolves TO has to
exist and has to deep-copy: a clone sharing the payload would make the two boxes one value.
```maxon
type Item
	export var label as String

	static function create(label String) returns Item
		return Self{label: label}
	end 'create'
end 'Item'

union Op
	holds(item Item)
	none
end 'Op'

function mutate(item Item)
	item.label = "MUTATED"
end 'mutate'

function main() returns ExitCode
	let a = Op.holds(Item.create("original label long enough for a heap record"))
	let b = a.clone()
	match b 'mut'
		holds(it) then mutate(it)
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
a holds: original label long enough for a heap record
```

<!-- test: clone-of-a-record-holding-an-interface-value-is-deep -->
<!-- skip: language difference: clone() of a record that holds an interface value needs the interface to extend Copyable (E3918), where maxon clones the value the interface holds (README, Where it differs from Maxon) -->
### A clone reaches through a field held at an interface type
Which conformer such a field holds is a run-time fact, so the copy goes through a clone word in the
witness table the value carries. Copying the two words alone would leave the clone and the original
owning one box.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
	function grow(mutates self)
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return self.side * self.side
	end 'area'

	function grow()
		self.side = self.side + 1
	end 'grow'
end 'Square'

type Holder
	export var shape as Shape

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let a = Holder.create(Square.create(2))
	let b = a.clone()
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
<!-- skip: language difference: clone() of a record that holds an interface value needs the interface to extend Copyable (E3918), where maxon clones the value the interface holds (README, Where it differs from Maxon) -->
### An array of such records copies each element's interface-typed field
The array's clone copies every element record, and each element's own cloner reaches its
interface-typed field the same way. A record HOLDING a value at an interface type is a cloneable
element; a fat pointer as the element itself is not one, because an element slot is one word.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
	function grow(mutates self)
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return self.side * self.side
	end 'area'

	function grow()
		self.side = self.side + 1
	end 'grow'
end 'Square'

type Holder
	export var shape as Shape

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

typealias Holders = Array with Holder

function main() returns ExitCode
	let a = Holders.create(0)
	a.push(Holder.create(Square.create(2)))
	let b = a.clone()
	let grown = try b.get(0) otherwise panic("no holder")
	grown.shape.grow()
	let kept = try a.get(0) otherwise panic("no holder")
	let reread = try b.get(0) otherwise panic("no holder")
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
<!-- skip: language difference: clone() of a record that holds an interface value needs the interface to extend Copyable (E3918), where maxon clones the value the interface holds (README, Where it differs from Maxon) -->
<!-- positions: moved -->
### The clone is admitted only if EVERY conformer can be copied
The conformer a field holds is not known until it runs, so the gate is the whole program's roster of
conformers. One that cannot be duplicated refuses the clone at compile time, naming the field, the
interface and the conformer that fails it — here `Tap`, which holds a `TcpClient`, although the only
`Holder` the program builds holds a `Square`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return self.side * self.side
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

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function areaOfACopy(a Holder) returns ExitCode
	let b = a.clone()
	return b.shape.area() as ExitCode
end 'areaOfACopy'

function main() returns ExitCode
	return areaOfACopy(Holder.create(Square.create(2)))
end 'main'
```
```maxoncstderr
error E2015: <fragment>:41:12: Unsupported: `clone` on `Holder`, whose field `shape` holds a `Shape` value that may be a `Tap`, which owns an OS handle (`__ManagedSocket`) and cannot be duplicated
```

<!-- test: error.clone-of-a-record-holding-an-interface-whose-conformer-owns-a-machine-pin-is-refused -->
<!-- skip: language difference: clone() of a record that holds an interface value needs the interface to extend Copyable (E3918), where maxon clones the value the interface holds (README, Where it differs from Maxon) -->
<!-- unsupported-targets: wasm32-wasi -->
### The clone is admitted only if EVERY conformer can be copied
The conformer a field holds is not known until it runs, so the gate is the whole program's roster of
conformers. One that cannot be duplicated refuses the clone at compile time, naming the field, the
interface and the conformer that fails it — here `Tap`, which holds a `MachinePin`, although the only
`Holder` the program builds holds a `Square`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return self.side * self.side
	end 'area'
end 'Square'

type Tap implements Shape
	var pin as MachinePin

	static function create(pin MachinePin) returns Self
		return Self{pin: pin}
	end 'create'

	function area() returns Integer
		return 1
	end 'area'
end 'Tap'

type Holder
	export var shape as Shape

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function areaOfACopy(a Holder) returns ExitCode
	let b = a.clone()
	return b.shape.area() as ExitCode
end 'areaOfACopy'

function main() returns ExitCode
	return areaOfACopy(Holder.create(Square.create(2)))
end 'main'
```
```maxoncstderr
error E2015: <fragment>:41:12: Unsupported: `clone` on `Holder`, whose field `shape` holds a `Shape` value that may be a `Tap`, which owns a machine pin (`__ManagedPin`) and cannot be duplicated
```

<!-- test: clone-of-a-record-holding-a-record-that-holds-an-interface-value-is-deep -->
<!-- skip: language difference: clone() of a record that holds an interface value needs the interface to extend Copyable (E3918), where maxon clones the value the interface holds (README, Where it differs from Maxon) -->
### A nested record's interface-typed field is reached too
The field is found at any depth: a record whose field is a record whose field is held at an interface
type clones deeply, and the gate that admits the clone walks the same nesting.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
	function grow(mutates self)
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return self.side * self.side
	end 'area'

	function grow()
		self.side = self.side + 1
	end 'grow'
end 'Square'

type Holder
	export var shape as Shape

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Outer
	export var holder as Holder

	static function create(holder Holder) returns Self
		return Self{holder: holder}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let a = Outer.create(Holder.create(Square.create(2)))
	let b = a.clone()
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

<!-- test: error.a-conformer-that-holds-the-same-interface-is-a-type-cycle-and-the-clone-gate-terminates -->
<!-- skip: language difference: a type may hold itself through a container or an interface value, which maxon refuses as a reference cycle (E4014) and this compiler accepts (README, Where it differs from Maxon) -->
<!-- positions: moved -->
### A conformer holding its own interface is a reference cycle
A type that conforms to `Shape` and holds a `Shape` is undeclarable: `TypeCycleCheck` refuses it with
E4014, which is the output pinned here. The case exists for the walk that runs BEFORE that check —
the clone gate has to terminate on this shape for E4014 to be reachable at all, so this is not an
E4014 control.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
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

	function grow()
		self.v = self.v + 1
	end 'grow'
end 'Dot'

type Scaled implements Shape
	var inner as Shape

	static function create(inner Shape) returns Self
		return Self{inner: inner}
	end 'create'

	function area() returns Integer
		return self.inner.area() * 2
	end 'area'

	function grow()
		self.inner.grow()
	end 'grow'
end 'Scaled'

type Holder
	export var shape as Shape

	static function create(shape Shape) returns Self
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
```maxoncstderr
error E4014: <fragment>:25:6: type 'Scaled' contains a reference cycle (via Scaled → inner: Shape → Scaled); recursive type references are not allowed
```

<!-- test: error.clone-of-a-record-holding-an-interface-a-handle-owner-conforms-to-through-an-extension-is-refused -->
<!-- skip: language difference: clone() of a record that holds an interface value needs the interface to extend Copyable (E3918), where maxon clones the value the interface holds (README, Where it differs from Maxon) -->
<!-- positions: moved -->
### The roster counts extensions, and follows `extends`
A conformance declared by `extension T implements I` is a conformance, and a conformer of an
interface that `extends` `Shape` is a conformer of `Shape`. A roster reading only the type
declarations' own `implements` clauses would admit this clone.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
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
		return self.side * self.side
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

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function areaOfACopy(a Holder) returns ExitCode
	let b = a.clone()
	return b.shape.area() as ExitCode
end 'areaOfACopy'

function main() returns ExitCode
	return areaOfACopy(Holder.create(Square.create(2)))
end 'main'
```
```maxoncstderr
error E2015: <fragment>:51:12: Unsupported: `clone` on `Holder`, whose field `shape` holds a `Shape` value that may be a `Tap`, which owns an OS handle (`__ManagedSocket`) and cannot be duplicated
```

<!-- test: clone-of-struct-with-union-field-copies-the-payload -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
### Cloning a struct whose FIELD is a union copies that union
A struct auto-conforms once every field does, so a union field is what carries the conformance
into the struct — and the struct's own cloner has to reach through it. Copying the field by
pointer leaves the clone and the original sharing one box.
```maxon
type Item
	export var label as String

	static function create(label String) returns Item
		return Self{label: label}
	end 'create'

	function rename(to String)
		self.label = to
	end 'rename'
end 'Item'

union Op
	holds(item Item)
	none
end 'Op'

type Decl
	export var op as Op

	static function create(op Op) returns Decl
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
a holds: original label long enough for a heap record
```

<!-- test: a-match-over-the-union-field-of-a-let-clone-is-written -->
<!-- skip: language difference: a let, a let field, a let parameter and a match binding are read-only places, where maxon's let only forbids rebinding the name (README, Where it differs from Maxon: A `let` is a read-only place) -->
The twin of the case above: the match binding names the record the payload holds, and a `let` clone forbids only
reassigning `b`, so over a `let` clone `rename` writes the payload as it does over a `var` clone.
```maxon
type Item
	export var label as String

	static function create(label String) returns Item
		return Self{label: label}
	end 'create'

	function rename(to String)
		self.label = to
	end 'rename'
end 'Item'

union Op
	holds(item Item)
	none
end 'Op'

type Decl
	export var op as Op

	static function create(op Op) returns Decl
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
	match b.op 'read'
		holds(it) then return it.label.byteLength() as ExitCode
		none then return 4
	end 'read'
end 'main'
```
```exitcode
7
```

<!-- test: clone-of-a-many-case-union-dispatches-every-tag -->
<!-- skip: minimaxon has no identity operator -->
### Every arm of a many-case union rebuilds as itself
Enough cases to take the JUMP TABLE rather than a compare chain — the dispatch strategy is chosen by
interval count (`MaxonToStandardConversion.SwitchDispatch`), so a union with two arms never reaches
the one a union with five does. The arms here are deliberately unalike: a nested UNION payload, an
ARRAY payload, a TWO-payload arm, a payload-less arm and a scalar arm, so a tag landing in the wrong
block shows up as the wrong text rather than as a crash.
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
		text(s) then return s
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

// Hands back the `wraps` payload's String ITSELF, so `is` asks about the copy rather than about a
// freshly interpolated description.
function nestedTextOf(o Outer) returns String
	match o 'k'
		wraps(i) then return innerTextOf(i)
		holds(w) then return "holds:{w.count()}"
		pair(flag, n) then return "pair:{flag}:{n}"
		blank then return "blank"
		plain(n) then return "plain:{n}"
	end 'k'
end 'nestedTextOf'

function main() returns ExitCode
	let w = Words.create(0)
	w.push("inner element long enough for a heap record")
	let a = Outers.create(0)
	a.push(Outer.wraps(Inner.text("nested payload long enough for a heap record")))
	a.push(Outer.holds(w))
	a.push(Outer.pair(true, n: 3))
	a.push(Outer.blank)
	a.push(Outer.plain(7))
	let b = a.clone()
	var out = ""
	for o in b 'each'
		out.append(describe(o))
		out.append("|")
	end 'each'
	print("{out}\n")
	let a0 = try a.get(0) otherwise Outer.blank
	let b0 = try b.get(0) otherwise Outer.blank
	// TODO: minimaxon has no identity operator
	if nestedTextOf(a0) is nestedTextOf(b0) 'shared'
		print("nested payload SHARED\n")
		return 8
	end 'shared'
	print("nested payload independent\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wraps:nested payload long enough for a heap record|holds:1|pair:true:3|blank|plain:7|
nested payload independent
```

<!-- test: eq-requires-equatable -->
<!-- positions: moved -->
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
error E3005: specs/memory-safety/eq-requires-equatable.maxon:16:7: type mismatch: 'cannot compare Callback with Callback'
```

<!-- test: shared-record-not-written-through-a-field-assign -->
<!-- skip: language difference: a String is built by interpolation, so there is no StringBuilder (README, Where it differs from Maxon: A String is built by interpolation) -->
`StringBuilder.build()` hands its buffer to the finished `String` and resets itself with an empty one.
If that empty buffer were the shared record, two builders would share it, and appending to either
would publish the other's length.
```maxon
function main() returns ExitCode
	let a = StringBuilder.create()
	let b = ""
	let fromA = a.build()
	let fromB = b
	a.append("AAA")
	print("a={a.byteLength()} b={b.byteLength()} fromA=[{fromA}] fromB=[{fromB}]")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=3 b=0 fromA=[] fromB=[]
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
The same accounting one binding-shape over, which is the shape the defect was first seen in: a `var`
takes the payload bound inside the arm, is appended to, and never escapes. The grown record is freed
with the `var`, so a leak exits 101.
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

### A field's record is reachable by more than the field

A struct field holding a managed value hands out the SAME record to everything that reads it, and that
record keeps answering after a write through the field, whoever performed the write. Both cases below
say so, from the two places a second handle can come from: a binding taken before the write, and a
parameter of a function that performs the write by another route to the same object.

They are language facts, not compiler bookkeeping, and they are pinned because they bound what an
optimizer may do with such a field. A compiler that swapped the field's record at a write — the way a
copy-on-write anchor does by hand — would have to prove neither handle exists, which means proving a
handle is DEAD at the write, not merely that it is the only one visible from where the write is
written. In the second case the handle is not even bound to a name: it is an argument.

<!-- test: field-record-is-seen-through-a-binding-taken-before-the-write -->
<!-- skip: minimaxon has no identity operator -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder
	export var sites as IntArray

	static function create() returns Self
		return Self{sites: IntArray.create(0)}
	end 'create'

	function add(x Integer)
		sites.push(x)
	end 'add'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	let borrowed = h.sites
	h.add(1)
	// TODO: minimaxon has no identity operator
	print("borrowed={borrowed.count()} field={h.sites.count()} same={borrowed is h.sites}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed=1 field=1 same=true
```

<!-- test: field-record-is-seen-through-a-parameter-across-the-write -->
<!-- skip: language difference: a value has one owner, so where maxon's two names share one record by a reference count and each sees the other's writes, the converted program's .clone(), which fix writes where the names would overlap, is a copy that changes alone (README, Where it differs from Maxon: A value has one owner) -->
`through` is handed the column and the holder separately, and writes through the holder. The column it
was given is the very record that write lands on, so it reads the new count — and nothing in `through`
or in `add` names the column and the field together.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder
	export var sites as IntArray

	static function create() returns Self
		return Self{sites: IntArray.create(0)}
	end 'create'

	function add(x Integer)
		sites.push(x)
	end 'add'
end 'Holder'

function through(col IntArray, holder Holder) returns Integer
	holder.add(1)
	return col.count()
end 'through'

function main() returns ExitCode
	let h = Holder.create()
	let seen = through(h.sites, holder: h)
	print("param saw={seen} field={h.sites.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
param saw=1 field=1
```
