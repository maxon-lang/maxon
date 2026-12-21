---
feature: generic-type-substitution
status: experimental
keywords: [type, uses, with, generic, Self, Iterable, substitution]
category: type-system
---

# Generic Type Substitution

## Documentation

Everything written inside `type Outer uses T` is written in terms of `T`, of `Self`, and of instances over those. A
concrete receiver fixes every one of them. This spec covers the case where the declaration reaches **another generic
type**.

### A bare generic type name inside a type-parameter scope

Inside the body of `type Outer uses T`, a bare reference to another generic type `Inner` whose parameters the scope
declares by name means `Inner with Outer.T`. The arguments are not absent: they are the enclosing scope's.

```text
type Inner uses T
	typealias TArr = Array with T
	var v as TArr
	export static function make(v TArr) returns Self
		return Self{v: v}
	end 'make'
end 'Inner'

type Outer uses T
	typealias OArr = Array with T
	var items as OArr
	export function wrap() returns Inner        // means: Inner with Outer.T
		return Inner.make(items)                 // parameter reads as Array with Outer.T
	end 'wrap'
end 'Outer'
```

This carries both halves of one rule:

- **the ARGUMENT.** `Inner.make`'s parameter is declared `Array with Inner.T`. A type parameter's identity is
  `(declaring type, parameter name)`, so `Array with Inner.T` and `Array with Outer.T` are two different instances, and
  the call is legal only because the bare `Inner` binds `Inner.T` to `Outer.T`, which makes the parameter read as
  `Array with Outer.T`.
- **the RETURN.** `wrap()` returns `Inner with Outer.T`, so at a call site where the receiver is an `Outer with Integer`
  the result is an `Inner with Integer`.

### The binding is by parameter NAME, and it is all-or-nothing

Each of the named type's own `uses` names must be a name the enclosing scope declares. A partial overlap binds nothing
rather than binding what it can: `type Pair uses A, B` named inside `type Outer uses A` has no `B` for the scope to
stand for, and the name is then a generic type written without its type arguments.

### A generic type written without its type arguments is refused where it is written

A bare name the scope does not bind, such as `Box uses Element` inside `type Outer uses T`, is a generic type with no
type arguments. It is refused (**E2056**) in a field, a parameter, a result and any other place it is written, whether or
not a call on it would hand it a value typed at the enclosing type's parameters or ask it for a layout. Name the instance
with a `typealias` that gives each parameter a type argument, `typealias Inner = Box with T`, and the same feed and the
same layout-needing call are ordinary.

Outside a generic type's body there is no scope to bind it, and a static call that fixes none of the type arguments,
`Holder.create()` in `main`, is refused (**E3162**) naming the `typealias` that gives the instance its arguments.

### The type's own name still means `Self`

`Self.make(x)`, and the type's own name written inside its own body, are the declaration's own type. The instance is
supplied at the call site.

### A generic type may conform to a generic interface

A generic type's `implements … with (…)` clause may bind an associated type to one of its own type parameters and to
another generic type of the program, and `for … in` walks it through the cursor protocol exactly as it walks a
non-generic conformer.

### The DROP CASCADE reads the instance

A bare generic name in a field position is an instance, and the instance is what owns the heap. So `Holder with String`'s
drop reaches the `Cell with String` its `cell` field holds, and through it that cell's `String`.

A drop that stopped at the base `Cell` would strand everything the type argument brought with it, as a leak (exit **101**,
the leak check), and it would be invisible to a test whose type argument is trivial: `Holder with Integer` has nothing for
a missing drop to strand, which is why the case above passes with either.

## Tests

<!-- test: bare-generic-name-in-a-generic-body -->
### A composite parameter of ANOTHER generic type, and its return
Both bodies spell the composite as `TArr`: an alias is a brand, and the value `Outer` hands to
`Inner.make` must carry the name `make` declares (`nominal-generic-alias.md`).
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner uses T
	export typealias TArr = Array with T
	var v as TArr

	static function make(v TArr) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function first() returns T throws ArrayError where T implements Copyable
		return try v.get(0).clone()
	end 'first'
end 'Inner'

type Outer uses T
	typealias TArr = Array with T
	var items as TArr

	static function create(items TArr) returns Self where T implements Copyable
		return Self{items: items.clone()}
	end 'create'

	function wrap() returns Inner where T implements Copyable
		return Inner.make(items)
	end 'wrap'
end 'Outer'

typealias O = Outer with Integer

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(7)
	let o = O.create(a)
	let w = o.wrap()
	return try (try w.first() otherwise 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: bare-generic-name-as-a-field-type -->
### A bare generic name is a field's type, at the enclosing scope's parameters
```maxon
typealias Integer = int(i64.min to i64.max)

type Cell uses T
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function get() returns T where T implements Copyable
		return self.v.clone()
	end 'get'
end 'Cell'

type Holder uses T
	export var cell as Cell

	static function create(cell Cell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'create'

	function value() returns T where T implements Copyable
		return self.cell.get()
	end 'value'
end 'Holder'

typealias IntCell = Cell with Integer

typealias IntHolder = Holder with Integer

function main() returns ExitCode
	let h = IntHolder.create(IntCell.make(9))
	return try h.value() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: bare-generic-name-as-a-managed-field-type -->
### A bare generic name holding a MANAGED type argument is dropped through its instance
The `Integer` case above cannot see this: with a `String` argument, a drop that stopped at the base `Cell` would
strand a heap record, exit 101 from the leak check, while the program prints the right answer.
```maxon
type Cell uses T
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function get() returns T where T implements Copyable
		return self.v.clone()
	end 'get'
end 'Cell'

type Holder uses T
	export var cell as Cell

	static function create(cell Cell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'create'

	function value() returns T where T implements Copyable
		return self.cell.get()
	end 'value'
end 'Holder'

typealias StrCell = Cell with String

typealias StrHolder = Holder with String

function main() returns ExitCode
	let h = StrHolder.create(StrCell.make("a string long enough to force a heap allocation"))
	return try h.value().count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
47
```

<!-- test: inner-alias-nested-instance-is-dropped-through-its-substituted-instance -->
### The same nesting reached through an INNER TYPEALIAS
`typealias Inner = Cell with T` inside `type Holder uses T` is the other spelling of the same field, and it is the
spelling the library's `Array` uses for its own buffer. Reading the alias as the `Cell` of `Holder`'s own parameter,
rather than as `Cell with String`, would strand the string (exit 101).
```maxon
type Cell uses T
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function get() returns T where T implements Copyable
		return self.v.clone()
	end 'get'
end 'Cell'

type Holder uses T
	export typealias Inner = Cell with T
	export var cell as Inner

	static function create(cell Inner) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'create'

	function value() returns T where T implements Copyable
		return self.cell.get()
	end 'value'
end 'Holder'

typealias StrCell = Cell with String

typealias StrHolder = Holder with String

function main() returns ExitCode
	let h = StrHolder.create(StrCell.make("a string long enough to force a heap allocation"))
	return try h.value().count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
47
```

<!-- test: bare-generic-name-nested-three-levels -->
### THREE levels of bare generic nesting all cascade
Each level's field is a bare generic name at the level above's parameters, so the drop has to descend
`Top with String` → `Mid with String` → `Cell with String` → the `String`.
```maxon
type Cell uses T
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function get() returns T where T implements Copyable
		return self.v.clone()
	end 'get'
end 'Cell'

type Mid uses T
	export var cell as Cell

	static function create(cell Cell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'create'

	function value() returns T where T implements Copyable
		return self.cell.get()
	end 'value'
end 'Mid'

type Top uses T
	export var mid as Mid

	static function create(mid Mid) returns Self where T implements Copyable
		return Self{mid: mid.clone()}
	end 'create'

	function value() returns T where T implements Copyable
		return self.mid.value()
	end 'value'
end 'Top'

typealias StrCell = Cell with String

typealias StrMid = Mid with String

typealias StrTop = Top with String

function main() returns ExitCode
	let t = StrTop.create(StrMid.create(StrCell.make("a string long enough to force a heap allocation")))
	return try t.value().count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
47
```

<!-- test: bare-generic-name-managed-field-reassigned -->
### Reassigning the field through a CONCRETE receiver releases the OLD instance exactly once
The receiver fixes the argument, so the write drops the displaced value: a missing release leaks the first string and a
doubled one drives the allocation count negative, and both are exit 101.
```maxon
type Cell uses T
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function get() returns T where T implements Copyable
		return self.v.clone()
	end 'get'
end 'Cell'

type Holder uses T
	export var cell as Cell

	static function create(cell Cell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'create'

	function value() returns T where T implements Copyable
		return self.cell.get()
	end 'value'
end 'Holder'

typealias StrCell = Cell with String

typealias StrHolder = Holder with String

function main() returns ExitCode
	var h = StrHolder.create(StrCell.make("first string long enough to force a heap allocation"))
	h.cell = StrCell.make("second string, longer still, and also heap allocated")
	return try h.value().count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
52
```

<!-- test: bare-generic-name-field-reassigned-in-the-shared-body -->
### A generic body reassigns such a field, releasing the displaced value
`self.cell = next` inside `Holder`'s body releases the displaced cell and the string it holds at every instantiation.
```maxon
type Cell uses T
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'
end 'Cell'

type Holder uses T
	export var cell as Cell

	static function create(cell Cell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'create'

	function replace(mutates self, next Cell) where T implements Copyable
		self.cell = next.clone()
	end 'replace'
end 'Holder'

typealias StrCell = Cell with String

typealias StrHolder = Holder with String

function main() returns ExitCode
	var h = StrHolder.create(StrCell.make("first string long enough to force a heap allocation"))
	h.replace(StrCell.make("second string, longer still, and also heap allocated"))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-bare-field-reassignment-reserves-the-descriptor-it-releases-through -->
### …and so does the bare spelling of the reassignment
`one = b` names the field without `self.`; the displaced record is released exactly as `self.one = b` releases it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner uses U
	let x as U

	function value() returns U where U implements Copyable
		return x.clone()
	end 'value'

	static function create(x U) returns Self where U implements Copyable
		return Self{x: x.clone()}
	end 'create'
end 'Inner'

type Box uses T
	typealias TInner = Inner with T
	let inner as TInner
	export let tag as Integer

	function value() returns T where T implements Copyable
		return inner.value()
	end 'value'

	static function create(x T, tag Integer) returns Self where T implements Copyable
		return Self{inner: TInner.create(x), tag: tag}
	end 'create'
end 'Box'

type Bag uses Element
	typealias EBox = Box with Element
	typealias BoxArray = Array with EBox
	var items as BoxArray
	export var one as EBox

	function add(mutates self, x Element, tag Integer) where Element implements Copyable
		items.push(EBox.create(x, tag: tag))
	end 'add'

	function first() returns Element throws ArrayError where Element implements Copyable
		let slot = try self.items.first() otherwise 'e'
			throw ArrayError.indexOutOfBounds
		end 'e'
		return slot.value()
	end 'first'

	static function create(x Element) returns Self where Element implements Copyable
		return Self{items: BoxArray{}, one: EBox.create(x, tag: 0)}
	end 'create'

	function replaceWith(mutates self, b EBox) where Element implements Copyable
		one = b.clone()
	end 'replaceWith'

	function probe(mutates self, x Element) returns Integer where Element implements Copyable
		let b = EBox.create(x, tag: 3)
		self.one = EBox.create(x, tag: 4)
		return try b.tag + self.one.tag otherwise panic("out of range")
	end 'probe'
end 'Bag'

typealias StrBag = Bag with String

function fill(mutates b StrBag)
	var sb = ""
	sb = "{sb}hello "
	sb = "{sb}heap world"
	let s = sb
	b.add(s, tag: 7)
end 'fill'

function main() returns ExitCode
	var b = StrBag.create("seed")
	fill(b)
	let got = try b.first() otherwise 'e'
		return 9
	end 'e'
	var total = 0 as Integer
	for i in 0 upto 50 'eachRound'
		var sb = ""
		sb = "{sb}a heap string of some length {i}"
		total = try total + b.probe(sb) otherwise panic("out of range")
	end 'eachRound'
	b.replaceWith(b.one.clone())
	print("{got} {total} {b.one.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello heap world 350 a heap string of some length 49
```

<!-- test: bare-generic-name-managed-field-as-array-element -->
### The same cascade reached through an array element
An `Array with (Holder with String)` releases each element as a `Holder with String`, as the direct scope-exit drop
does, so the element walk strands the same string when the cascade stops at the base.
```maxon
type Cell uses T
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'
end 'Cell'

type Holder uses T
	export var cell as Cell

	static function create(cell Cell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'create'
end 'Holder'

typealias StrCell = Cell with String

typealias StrHolder = Holder with String

typealias HolderArray = Array with StrHolder

function main() returns ExitCode
	var a = HolderArray.create(0)
	a.push(StrHolder.create(StrCell.make("a string long enough to force a heap allocation")))
	a.push(StrHolder.create(StrCell.make("another string long enough to force a heap allocation")))
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: bare-generic-name-nesting-is-deep-cloneable -->
### The CLONE direction CASCADES two instances deep, and is not silently shallow
Its subject is the clone cascade. The drop side of a nested bare generic name cascades, and the clone side cascades the
same levels: a copy of the outer value clones its `cell`, whose clone copies its `v` string, the same three levels the drop
releases. The source array is built and dropped inside the helper, so what `main` reads is the clone alone: a shallow
copy at any of the three levels would leave it pointing at a freed record, and the leak check would see the other half
of the same mistake.
```maxon
type Cell uses T
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'
end 'Cell'

type Holder uses T
	export var cell as Cell

	static function create(cell Cell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'create'
end 'Holder'

typealias StrCell = Cell with String

typealias StrHolder = Holder with String

typealias HolderArray = Array with StrHolder

function detached() returns HolderArray
	var a = HolderArray.create(0)
	a.push(StrHolder.create(StrCell.make("a string long enough to force a heap allocation")))
	return a.clone()
// a, its Holder box, its Cell box and their String are freed when this function returns
end 'detached'

function main() returns ExitCode
	let b = detached()
	let h = try b.get(0) otherwise return 91
	if not h.cell.v.equals("a string long enough to force a heap allocation") 'lostTheString'
		return 92
	end 'lostTheString'
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: bare-generic-name-trivial-argument-stays-inert -->
### A trivial type argument gets NO release, with the leak gate live
The control for the four cases above: `Cell with Integer` owns nothing but its box, so its drop releases nothing else.
A spurious release of the `Integer` would be a wild free, or an over-release the leak check reports. The `String` local
is what keeps that check meaningful rather than vacuous.
```maxon
typealias Integer = int(i64.min to i64.max)

type Cell uses T
	export var v as T

	static function make(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function get() returns T where T implements Copyable
		return self.v.clone()
	end 'get'
end 'Cell'

type Holder uses T
	export var cell as Cell

	static function create(cell Cell) returns Self where T implements Copyable
		return Self{cell: cell.clone()}
	end 'create'

	function value() returns T where T implements Copyable
		return self.cell.get()
	end 'value'
end 'Holder'

typealias IntCell = Cell with Integer

typealias IntHolder = Holder with Integer

function main() returns ExitCode
	let s = "a string long enough to force a heap allocation"
	if s.count() != 47 'unexpectedLength'
		return 1
	end 'unexpectedLength'
	let h = IntHolder.create(IntCell.make(9))
	return try h.value() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: bare-generic-name-with-two-parameters -->
### Two parameters bind by NAME, not by position
```maxon
typealias Integer = int(i64.min to i64.max)

type Slot uses Key, Value
	export var k as Key
	export var v as Value

	static function make(k Key, v Value) returns Self where Key implements Copyable, Value implements Copyable
		return Self{k: k.clone(), v: v.clone()}
	end 'make'

	function value() returns Value where Value implements Copyable
		return self.v.clone()
	end 'value'
end 'Slot'

type Table uses Key, Value
	export var one as Slot

	static function create(one Slot) returns Self where Key implements Copyable, Value implements Copyable
		return Self{one: one.clone()}
	end 'create'

	function only() returns Slot where Key implements Copyable, Value implements Copyable
		return self.one.clone()
	end 'only'
end 'Table'

typealias IntSlot = Slot with (Integer, Integer)

typealias IntTable = Table with (Integer, Integer)

function main() returns ExitCode
	let t = IntTable.create(IntSlot.make(1, v: 5))
	return try t.only().value() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.a-bare-generic-name-the-scope-does-not-bind-is-refused-where-it-is-written -->
### A bare generic name is refused where it is written, whatever the scope declares
`Inner uses U` inside `type Outer uses T` has no `U` for the scope to stand for, and a generic type is named with its type arguments, so the bare `Inner` is refused at each place it is written: `wrap`'s result and `takes`'s parameter. Name the instance with a `typealias` that gives `U` a type argument.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner uses U
	export typealias UArr = Array with U
	var v as UArr

	static function make(v UArr) returns Self where U implements Copyable
		return Self{v: v.clone()}
	end 'make'

	function first() returns U throws ArrayError where U implements Copyable
		return try v.get(0).clone()
	end 'first'
end 'Inner'

type Outer uses T
	export typealias OArr = Array with T
	var items as OArr

	static function create(items OArr) returns Self where T implements Copyable
		return Self{items: items.clone()}
	end 'create'

	function wrap() returns Inner where T implements Copyable
		return Inner.make(items)
	end 'wrap'
end 'Outer'

typealias O = Outer with Integer

typealias IntArray = Array with Integer

function takes(_ Inner) returns ExitCode
	return 7
end 'takes'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(7)
	let o = O.create(a)
	return takes(o.wrap())
end 'main'
```
```maxoncstderr
error E2056: specs/generic-type-substitution/error.a-bare-generic-name-the-scope-does-not-bind-is-refused-where-it-is-written.maxon:25:26: 'Inner' declares 1 type parameter(s) and is given 0: write 'Inner with U'
error E2056: specs/generic-type-substitution/error.a-bare-generic-name-the-scope-does-not-bind-is-refused-where-it-is-written.maxon:34:18: 'Inner' declares 1 type parameter(s) and is given 0: write 'Inner with U'
```

<!-- test: error.a-bare-generic-field-is-refused-where-it-is-written-before-it-is-fed -->
### A bare generic field type is refused before any value of the scope's parameter reaches it
`inner` is written as the bare `Box` inside `type Outer uses T`, so the field's type is refused where it is written, and `Box.create(first)` is never asked to take a `T`. Name the instance with `typealias Inner = Box with T` and the same feed is accepted (the control below).
```maxon
type Box uses Element
	export var saved as Element

	static function create(first Element) returns Self where Element implements Copyable
		return Self{saved: first.clone()}
	end 'create'

	function replace(mutates self, next Element) where Element implements Copyable
		self.saved = next.clone()
	end 'replace'
end 'Box'

type Outer uses T
	export var inner as Box

	static function create(first T) returns Self where T implements Copyable
		return Self{inner: Box.create(first)}
	end 'create'
end 'Outer'

typealias OuterStr = Outer with String

function main() returns ExitCode
	var o = OuterStr.create("alpha")
	o.inner.replace("beta")
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/generic-type-substitution/error.a-bare-generic-field-is-refused-where-it-is-written-before-it-is-fed.maxon:15:22: 'Box' declares 1 type parameter(s) and is given 0: write 'Box with Element'
```

<!-- test: error.a-bare-generic-field-is-refused-where-a-layout-needing-static-would-be-called -->
### A bare generic field type is refused where its type needs a layout
`Holder.create` builds an `Array with Element`, which needs `Element`'s layout, and `holder` is written as the bare `Holder`: the field's type is refused where it is written.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder uses Element
	typealias Slot = Array with Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create(0)}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

type Outer uses T
	var holder as Holder

	static function create() returns Self
		return Self{holder: Holder.create()}
	end 'create'

	function size() returns Int
		return holder.size()
	end 'size'
end 'Outer'

typealias StrOuter = Outer with String

function main() returns ExitCode
	let o = StrOuter.create()
	return o.size()
end 'main'
```
```maxoncstderr
error E2056: specs/generic-type-substitution/error.a-bare-generic-field-is-refused-where-a-layout-needing-static-would-be-called.maxon:18:16: 'Holder' declares 1 type parameter(s) and is given 0: write 'Holder with Element'
```

<!-- test: error.a-bare-generic-field-is-refused-where-its-receiver-would-be-fed -->
### A bare generic field type is refused before its receiver is fed
`tag` is written as the bare `Tag`, so the field's type is refused where it is written, and `tag.accepts(x)`, which would hand its receiver a `T`, is not reached.
```maxon
typealias Int = int(i64.min to i64.max)

type Tag uses Element
	var n as Int

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function accepts(_ Element) returns Int
		return n
	end 'accepts'
end 'Tag'

type Outer uses T
	var tag as Tag

	static function create() returns Self
		return Self{tag: Tag.create()}
	end 'create'

	function probe(x T) returns Int
		return tag.accepts(x)
	end 'probe'
end 'Outer'

typealias StrOuter = Outer with String

function main() returns ExitCode
	let o = StrOuter.create()
	return o.probe("a")
end 'main'
```
```maxoncstderr
error E2056: specs/generic-type-substitution/error.a-bare-generic-field-is-refused-where-its-receiver-would-be-fed.maxon:17:13: 'Tag' declares 1 type parameter(s) and is given 0: write 'Tag with Element'
```

<!-- test: error.a-bare-generic-field-is-refused-where-its-receiver-would-take-a-layout-needing-call -->
### A bare generic field type is refused before its receiver takes a layout-needing call
`tag` is written as the bare `Tag`, so the field's type is refused where it is written, and `tag.width()`, which sizes an `Element`, is not reached.
```maxon
typealias Int = int(i64.min to i64.max)

type Tag uses Element
	var n as Int

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function width() returns Int
		return sizeof(Element)
	end 'width'
end 'Tag'

type Outer uses T
	var tag as Tag

	static function create() returns Self
		return Self{tag: Tag.create()}
	end 'create'

	function width() returns Int
		return tag.width()
	end 'width'
end 'Outer'

typealias StrOuter = Outer with String

function main() returns ExitCode
	let o = StrOuter.create()
	return o.width()
end 'main'
```
```maxoncstderr
error E2056: specs/generic-type-substitution/error.a-bare-generic-field-is-refused-where-its-receiver-would-take-a-layout-needing-call.maxon:17:13: 'Tag' declares 1 type parameter(s) and is given 0: write 'Tag with Element'
```

<!-- test: error.a-static-call-that-fixes-no-type-argument-is-refused-outside-a-generic-body -->
### Outside a generic body a static call that fixes no type argument is refused
`main` has no type parameters to bind `Holder` over and `create` takes no argument that could fix `Element`, so the call is refused, naming the `typealias` that gives the instance its type arguments.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder uses Element
	typealias Slot = Array with Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create(0)}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	return h.size()
end 'main'
```
```maxoncstderr
error E3162: <fragment>:18:17: the type argument 'Element' of '(Holder with Element).create' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance
```

<!-- test: error.a-static-constructor-that-fixes-no-type-argument-is-refused-outside-a-generic-body -->
### Outside a generic body a constructor that fixes no type argument is refused before its receiver is used
`Tag.create()` fixes no type argument of `Tag`, since it takes no argument and `main` has no type to bind it by, so it is refused there, and `t.width()` is not reached.
```maxon
typealias Int = int(i64.min to i64.max)

type Tag uses Element
	var n as Int

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function width() returns Int
		return sizeof(Element)
	end 'width'
end 'Tag'

function main() returns ExitCode
	let t = Tag.create()
	return t.width() as ExitCode
end 'main'
```
```maxoncstderr
error E3162: <fragment>:17:14: the type argument 'Element' of '(Tag with Element).create' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance
```

<!-- test: error.a-bare-generic-field-is-refused-whatever-the-member-a-call-names -->
### A bare generic field type is refused whatever member a call names
`inner` is written as the bare `Box`, so the field's type is refused where it is written. `Box.create(items)` and `Box.createFrom` are not the subject: the written type is.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

type Box uses Element
	export var n as Int

	static function create(_ Element) returns Self
		return Self{n: 1}
	end 'create'

	static function createFrom(first IntArray) returns Self
		return Self{n: first.count() as Int}
	end 'createFrom'
end 'Box'

type Outer uses T
	typealias TArr = Array with T
	export var inner as Box

	static function create(first T) returns Self
		var items = TArr.create(0)
		items.push(first)
		return Self{inner: Box.create(items)}
	end 'create'
end 'Outer'

typealias OuterStr = Outer with String

function main() returns ExitCode
	let o = OuterStr.create("alpha {1}")
	return o.inner.n as ExitCode
end 'main'
```
```maxoncstderr
error E2056: specs/generic-type-substitution/error.a-bare-generic-field-is-refused-whatever-the-member-a-call-names.maxon:20:22: 'Box' declares 1 type parameter(s) and is given 0: write 'Box with Element'
```

<!-- test: a-base-written-with-the-enclosing-parameter-is-fed-and-released -->
### The control: the same feed through `typealias Inner = Box with T`
The instance is spelled, so `inner` holds a `Box with String` at `Outer with String` and its `String` is
released with it — exit 0 rather than 101.
```maxon
type Box uses Element
	export var saved as Element

	static function create(first Element) returns Self where Element implements Copyable
		return Self{saved: first.clone()}
	end 'create'

	function replace(mutates self, next Element) where Element implements Copyable
		self.saved = next.clone()
	end 'replace'
end 'Box'

type Outer uses T
	typealias Inner = Box with T
	export var inner as Inner

	static function create(first T) returns Self where T implements Copyable
		return Self{inner: Inner.create(first)}
	end 'create'
end 'Outer'

typealias OuterStr = Outer with String

function main() returns ExitCode
	var o = OuterStr.create("alpha")
	o.inner.replace("beta")
	print("{o.inner.saved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
beta

```

<!-- test: a-base-written-with-the-enclosing-parameter-takes-a-layout-needing-call -->
### The control: the same layout-needing call through `typealias Held = Holder with T`
The instance is spelled, so `holder` holds a `Holder with Int` at `Outer with Int`, whose `FixedArray with 4 Element` is made for `Int`, each of its four slots filled from the value `create` is handed.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder uses Element where Element implements Copyable
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create(value Element) returns Self
		return Self{slot: Slot.create(value: value.clone())}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

type Outer uses T where T implements Copyable
	typealias Held = Holder with T
	var holder as Held

	static function create(value T) returns Self
		return Self{holder: Held.create(value)}
	end 'create'

	function size() returns Int
		return holder.size()
	end 'size'
end 'Outer'

typealias IntOuter = Outer with Int

function main() returns ExitCode
	let o = IntOuter.create(7)
	print("{o.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: error.a-managed-instantiation-a-later-body-mints-refuses-the-fixed-array-body-first -->
### …and at a MANAGED argument the fixed array is refused, though the instance is minted below the body that asks
`Holder with String` is written nowhere: `Outer`'s body mints it, below `Holder`'s. A fixed array of a managed element is
refused, and the answer is the whole program's rather than that of what is written above the use: admitted, this program
would compile and a `for … in` read of a published slot would dereference a null.
```maxon
typealias Int = int(i64.min to i64.max)

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'

type Outer uses T
	typealias Held = Holder with T
	var holder as Held

	static function create() returns Self
		return Self{holder: Held.create()}
	end 'create'

	function size() returns Int
		return holder.size()
	end 'size'
end 'Outer'

typealias StrOuter = Outer with String

function main() returns ExitCode
	let o = StrOuter.create()
	print("{o.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3106: specs/generic-type-substitution/error.a-managed-instantiation-a-later-body-mints-refuses-the-fixed-array-body-first.maxon:9:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: error.a-managed-instantiation-a-later-body-mints-refuses-the-fixed-array-use-first -->
The same program with the minting body above the fixed array's.
```maxon
typealias Int = int(i64.min to i64.max)

type Outer uses T
	typealias Held = Holder with T
	var holder as Held

	static function create() returns Self
		return Self{holder: Held.create()}
	end 'create'

	function size() returns Int
		return holder.size()
	end 'size'
end 'Outer'

typealias StrOuter = Outer with String

function main() returns ExitCode
	let o = StrOuter.create()
	print("{o.size()}\n")
	return 0
end 'main'

type Holder uses Element
	typealias Slot = FixedArray with 4 Element
	var slot as Slot

	static function create() returns Self
		return Self{slot: Slot.create()}
	end 'create'

	function size() returns Int
		return slot.count()
	end 'size'
end 'Holder'
```
```maxoncstderr
error E3106: specs/generic-type-substitution/error.a-managed-instantiation-a-later-body-mints-refuses-the-fixed-array-use-first.maxon:30:21: 'FixedArray.create' cannot publish slots of a type parameter: 'Element' may be instantiated with a type that has no zero value (a managed type, an enum or union whose raw values include no 0, or a ranged alias that excludes 0), and every slot is zero. Create it with 'create(value: v)', or hold the elements in an 'Array' and append with 'push(value)'
```

<!-- test: own-name-in-a-generic-body-is-still-Self -->
### The type's own name inside its own body is the declaration's own type
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var v as T

	static function make(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'make'

	static function twice(x T) returns Box where T implements Copyable
		return Box.make(x)
	end 'twice'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	return try IntBox.twice(6).v as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: for-in-over-a-generic-instance -->
### `for … in` walks a generic instance through the cursor protocol
The loop reads the cursor's `current()` and `advance()` from the generic type and the element type from the instance's
argument.
```maxon
typealias Integer = int(i64.min to i64.max)

type Walker uses T
	export typealias TArr = Array with T
	var items as TArr
	var at = 0 as Count

	static function create(items TArr) returns Self where T implements Copyable
		return Self{items: items.clone()}
	end 'create'

	function current() returns T where T implements Copyable
		return try items.get(at).clone() otherwise panic("oob")
	end 'current'

	function advance(mutates self) throws IterationError
		at = try at + 1 otherwise panic("out of range")
		if at >= items.count() 'done'
			throw IterationError.exhausted
		end 'done'
	end 'advance'
end 'Walker'

typealias IntArray = Array with Integer

typealias IntWalker = Walker with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(3)
	a.push(4)
	var w = IntWalker.create(a)
	var total = 0 as Integer
	for x in w 'walk'
		total = try total + x otherwise panic("out of range")
	end 'walk'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: substituted-return-of-a-built-record-is-already-owned -->
### A generic method's built result is owned by the caller alone
A generic method whose return type is a freshly built tuple of its type parameter hands the caller an owned record: the
caller releases it once and takes no reference of its own. Co-owning it anyway leaks the record once per call, which only
the leak check sees: the answer stays correct either way, so the case asserts an exit code that is only reachable through
the leak check. The reaching program needs no loop, no iterator and no `Map`: one generic method whose return type is a
freshly built tuple, called once. Returns `42`, and exits 101 if the record is leaked.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder uses T
	export typealias Pair = (T, T)
	export typealias Items = Array with T
	var items as Items

	static function create(items Items) returns Self where T implements Copyable
		return Self{items: items.clone()}
	end 'create'

	function pair() returns Pair where T implements Copyable
		let a = try items.get(0) otherwise panic("oob")
		let b = try items.get(1) otherwise panic("oob")
		return (a.clone(), b.clone())
	end 'pair'
end 'Holder'

typealias IntHolder = Holder with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(11)
	a.push(31)
	let h = IntHolder.create(a)
	let (x, y) = h.pair()
	return try x + y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: substituted-return-of-a-managed-element-tuple-is-already-owned -->
### The same, with a managed element
A tuple with a managed element is not copyable, since a shallow copy would free one `String` twice, and the caller still
owns the one record the body built and releases it once. A second reference taken and dropped would leave the body's own
record adopted by nobody. Returns `42`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Labeller uses T
	export typealias Tagged = (String, T)
	export typealias Items = Array with T
	var items as Items

	static function create(items Items) returns Self where T implements Copyable
		return Self{items: items.clone()}
	end 'create'

	function tagged() returns Tagged where T implements Copyable
		let v = try items.get(0) otherwise panic("oob")
		return ("ab{items.count()}", v.clone())
	end 'tagged'
end 'Labeller'

typealias IntLabeller = Labeller with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(39)
	let l = IntLabeller.create(a)
	let (name, v) = l.tagged()
	return try v + (name.count() as Integer) otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: generic-type-conforming-to-Iterable -->
### A generic type conforming to `Iterable`
```maxon
typealias Integer = int(i64.min to i64.max)

type BoxIter uses T implements Iterator with T
	export typealias TArr = Array with T
	var items as TArr
	var at = 0 as Count

	static function create(items TArr) returns Self throws IterationError where T implements Copyable
		if items.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items.clone()}
	end 'create'

	function current() returns borrowed T
		return try items.get(at) otherwise panic("oob")
	end 'current'

	function advance(mutates self) throws IterationError
		at = try at + 1 otherwise panic("out of range")
		if at >= items.count() 'done'
			throw IterationError.exhausted
		end 'done'
	end 'advance'
end 'BoxIter'

type Box uses T implements Iterable with (T, BoxIter) where T implements Copyable
	typealias TArr = Array with T
	var items as TArr

	static function create(items TArr) returns Self where T implements Copyable
		return Self{items: items.clone()}
	end 'create'

	function createIterator() returns BoxIter throws IterationError
		return try BoxIter.create(items.clone())
	end 'createIterator'
end 'Box'

typealias IntArray = Array with Integer

typealias B = Box with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(3)
	a.push(4)
	let b = B.create(a)
	var total = 0 as Integer
	for x in b 'walk'
		total = try total + x otherwise panic("out of range")
	end 'walk'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```
