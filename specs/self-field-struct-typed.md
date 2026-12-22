---
feature: self-field-struct-typed
status: stable
keywords: field, self, struct, receiver, E2015, ownership, unsupported, constructible
category: type-system
---
# A Struct-Typed Field Used As A Base Is MATERIALIZED — And Refused Only When No Value Of Its Type Can Exist

## Documentation

A struct-typed field of a type is read, called through and written through by its bare name inside the
type's own methods: `inner.value`, `inner.get()` and `inner.value = 7` do what `self.inner.value`,
`self.inner.get()` and `self.inner.value = 7` do. The write is allowed where `inner` is a `let` field as well: a
`let` field forbids reassigning `inner`, not writing the record it names.

A field whose type holds the enclosing type again, `var next as Node` inside `type Node`, makes a type no value of which
can exist (`E4014`): no program could build a `Node` to put there. Its use as a base, `next.a`,
`next.readA()` and `next.a = 99`, is also `E2015`, reported at the base, the name that cannot be addressed. It is
`E2015` wherever the field's record has no value, one that holds a union with no case among them, though no type is
on a cycle and nothing is `E4014`.

A scalar field is not a base: `count.x` is `E2015` ("not a struct type"), and it is not told that it is a
struct-typed field.

A `for` over a container reached through such a base holds that container while the body runs, so a body that
rebinds it through the same base is `E3186`.

## Tests

<!-- test: error.struct-typed-field-read -->
`next.a` inside `type Node`'s own method. Refused at the BASE token — `next` is what cannot be
addressed, not `a`.

This case and the two below pin the E2015 beside the E4014 refusal of the type: both are reported.
```maxon

typealias Integer = int(i64.min to i64.max)

type Node
	export var a as Integer
	export var next as Node

	function readNextA() returns Integer
		return next.a
	end 'readNextA'
end 'Node'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:5:6: no value of 'Node' can exist: making one needs another first (via Node → next: Node); hold it in a union that has a case without it, or in an Array
error E2015: <fragment>:10:10: Unsupported: a field access through 'next', which is a struct-typed FIELD of the enclosing type (its box has to be loaded out of the receiver before it can be addressed)
```

<!-- test: error.struct-typed-field-method-call -->
The METHOD-CALL path reaches `requireStructBase` through a different caller (`parseMethodCall`) and
must refuse identically — it passed the alias's 0 as the RECEIVER, which is why the unguarded build
emitted a `callDirect` with no argument setup whatsoever.
```maxon

typealias Integer = int(i64.min to i64.max)

type Node
	export var a as Integer
	export var next as Node

	function callNext() returns Integer
		return next.readA()
	end 'callNext'

	function readA() returns Integer
		return a
	end 'readA'
end 'Node'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:5:6: no value of 'Node' can exist: making one needs another first (via Node → next: Node); hold it in a union that has a case without it, or in an Array
error E2015: <fragment>:10:10: Unsupported: a field access through 'next', which is a struct-typed FIELD of the enclosing type (its box has to be loaded out of the receiver before it can be addressed)
```

<!-- test: error.struct-typed-field-write -->
The WRITE path, anchored at the base token. It is not E2013 *"cannot assign to immutable variable:
'next'"*, which would be a rejection by accident (a self-field alias is built `mutable: false`, which
is the BINDING's mutability and says nothing about the field's) and a message that is simply false of
an `export var` field.
```maxon

typealias Integer = int(i64.min to i64.max)

type Node
	export var a as Integer
	export var next as Node

	function writeNextA()
		next.a = 99
	end 'writeNextA'
end 'Node'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:5:6: no value of 'Node' can exist: making one needs another first (via Node → next: Node); hold it in a union that has a case without it, or in an Array
error E2015: <fragment>:10:3: Unsupported: a field access through 'next', which is a struct-typed FIELD of the enclosing type (its box has to be loaded out of the receiver before it can be addressed)
```

<!-- test: error.struct-typed-field-of-a-record-no-value-of-which-can-exist -->
`Row` holds a union with no case, so no `Row` can exist though no type is on a cycle: nothing is E4014, and reading a field of
`row` is refused at its base.
```maxon
typealias Integer = int(i64.min to i64.max)

union Nothing
end 'Nothing'

type Row
	export var a as Integer
	export var none as Nothing
end 'Row'

type Holder
	export var row as Row

	function read() returns Integer
		return row.a
	end 'read'
end 'Holder'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/self-field-struct-typed/error.struct-typed-field-of-a-record-no-value-of-which-can-exist.maxon:16:10: Unsupported: a field access through 'row', which is a struct-typed FIELD of the enclosing type (its box has to be loaded out of the receiver before it can be addressed)
```

<!-- test: error.scalar-field-base-is-not-a-struct -->
**The ORDER inside `requireStructBase`, which is the half a reader would get wrong.** A SCALAR
field's alias is not a struct base either, but it is not a struct-typed field and must not be told
it is: the `structRef` gate is asked FIRST, so `count.x` reports what is actually wrong with it.
Move the `isSelfField` arm above the `structRef` gate — the tidy-looking edit, since both reject —
and this case goes red while the three above stay green: the hoisted arm fails this one alone,
with `count` told
*"a field access through 'count', which is a struct-typed FIELD of the enclosing type"* — a scalar
blamed on a struct it is not.
```maxon

typealias Integer = int(i64.min to i64.max)

type Counter
	export var count as Integer

	function bad() returns Integer
		return count.x
	end 'bad'
end 'Counter'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:9:10: Unsupported: a field access on 'count', which is declared 'int' and not a struct type (only a struct has fields)
```

<!-- test: constructible-field-read -->
**The capability the narrowing opens, READ side.** `inner.value` inside `Outer`'s own method,
where `Inner` is an ordinary type a program can build — so the box is loaded out of the receiver and
addressed, rather than refused. The sibling spelling `inner.get()` goes through the METHOD door;
both are here so the two cannot come to disagree about one access.
```maxon

typealias Integer = int(i64.min to i64.max)

type Inner
	export var value as Integer

	function get() returns Integer
		return value
	end 'get'

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	function readIt() returns Integer
		return inner.value
	end 'readIt'

	function callIt() returns Integer
		return inner.get()
	end 'callIt'

	static function create(inner Inner) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(Inner.create(20))
	return try o.readIt() + o.callIt() otherwise panic("out of range")
end 'main'
```
```exitcode
40
```

<!-- test: constructible-field-write -->
**The WRITE side, which is where the permission column matters.** A self-field alias is built
`mutable: false` and is not a parameter, so asking the BINDING refuses this program with E2013
*"cannot assign to immutable variable: 'inner'"* — false of an `export var` field. The materialized
binding answers off `layout.fieldIsMutable` instead, which is the same column the bare `value = 7`
spelling asks one indirection in. Sabotage it by threading the scope's binding into
`resolveFieldChainFrom` instead of `baseBindingOf`'s and this case goes red while
`error.let-field-base-is-immutable` below stays green — the two together are what pin the column.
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

	function writeIt(mutates self, v Integer)
		inner.value = v
	end 'writeIt'

	function readIt() returns Integer
		return inner.value
	end 'readIt'

	static function create(inner Inner) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	var o = Outer.create(Inner.create(3))
	o.writeIt(7)
	return try o.readIt() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-let-field-base-is-written-through -->
The other half of the column: the SAME write, through a base field declared `let`. It is accepted: a `let`
field forbids reassigning `inner`, not writing the record it names, and the write lands in that record.
Without this case a permission that always answered "read-only" would look correct.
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

	function writeIt(mutates self, v Integer)
		inner.value = v
	end 'writeIt'

	static function create(inner Inner) returns Self
		return Self{inner: inner.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	var o = Outer.create(Inner.create(3))
	o.writeIt(7)
	return try o.inner.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: managed-field-write-through-the-base -->
**THE WRITE PATH WITH A MANAGED FIELD AT THE END OF IT, which is where a materialized base could
lose a refcount and nothing else in this file would notice.** `inner.name = n` reaches
`parseFieldAssignment`'s `emitFieldWrite` through the box loaded out of the receiver, and that store
MOVES the new `String` in before dropping the one it displaces. The bare-self-field twin
(`heap-field-assignment.md`'s `memory.self-field-overwrite-frees-old`) pins the same store one
indirection IN; this case pins it through a struct-typed base. The
`self.`-spelled write is here beside it so the two cannot come to disagree, and the field is
overwritten twice so a missed decref is a leak (exit 101) rather than a number that still reads
right. Returns `112` — `11` after the alias write, `2` after the `self.` one.

⭐ **THE EMITTED CODE IS WHERE THE REAL CLAIM SHOWS: `Outer.setViaAlias` and `Outer.setViaSelf` emit
BYTE-IDENTICAL BODIES**, instruction for instruction and register for register — one
`loadRegBaseDisp [rcx + 0]` for the box (spilled to `slot0` across the allocation), the new `String`
built, `__str_decref` on the one it displaces, then the store. Move-in-then-drop, one load, no
refcount taken on the borrowed struct box. Diff those two functions in `--emit-ir`'s output: the
two spellings coming apart is the failure this case is watching for, and the exit code alone cannot
see it.
```maxon

typealias Small = int(0 to 1000)

type Inner
	export var name as String

	static function create(n String) returns Self
		return Self{name: n.clone()}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	function setViaAlias(mutates self, n String)
		inner.name = n.clone()
	end 'setViaAlias'

	function setViaSelf(mutates self, n String)
		self.inner.name = n.clone()
	end 'setViaSelf'

	function lenViaAlias() returns Small
		return try inner.name.byteLength() as Small otherwise panic("out of range")
	end 'lenViaAlias'

	static function create(i Inner) returns Self
		return Self{inner: i.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	var o = Outer.create(Inner.create("abc"))
	o.setViaAlias("hello world")
	let a = o.lenViaAlias()
	o.setViaSelf("hi")
	let b = o.lenViaAlias()
	return try (a * 10 + b) as ExitCode otherwise panic("a * 10 + b is not an exit code")
end 'main'
```
```exitcode
112
```

<!-- test: error.an-iterated-container-rebound-through-the-base-is-refused -->
**A `for` over a container reached through a materialized base holds that container while the body runs**, so a
body that rebinds it through the same base is refused. Every case in `for-iterated-self-field` uses a BARE self
field; this is the one whose source and write both cross a materialized base.
```maxon
typealias Small = int(0 to 1000)

typealias StringArray = Array with String

type Inner
	export var items as StringArray

	static function create() returns Self
		var a = StringArray.create(0)
		a.push("first iterated text")
		a.push("second iterated text")
		return Self{items: a}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	function probe(mutates self) returns Small
		var n = 0 as Small
		for it in inner.items 'loop'
			inner.items = StringArray.create(0)
			print("{it}\n")
		end 'loop'
		return n
	end 'probe'

	static function create(consumes i Inner) returns Self
		return Self{inner: i}
	end 'create'
end 'Outer'

function main() returns ExitCode
	var o = Outer.create(Inner.create())
	return try o.probe() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3186: <fragment>:23:4: 'self.inner.items' is borrowed by the enclosing loop over 'self.inner.items', which lends its elements while the body runs; loop over a copy: 'for x in self.inner.items.clone()', or change it after the loop
```
