---
feature: field-initialization
status: stable
keywords: struct, field, initialization, factory, self
category: semantics
---
# Field Initialization

## Documentation

Every field of a struct must be initialized when the struct is constructed. A
field is considered initialized if any of the following is true:

1. The field declaration supplies a default value: `var count = 0 as Integer`.
2. The struct literal provides a value for the field: `Counter{count: 5}`.
3. The literal appears as the direct return expression of a `static` factory
   function whose return type is the enclosing type, and the field is assigned
   via `self.field = expr` on every control-flow path that reaches the literal.

A literal-provided value always overrides a declared default.

Writing `Self{}` with any non-default field triggers compile error
**E3086 `SemanticFieldNotInitialized`**. Writing a literal that omits a
non-default, non-self-assigned field is also E3086.

```text
type Counter
	export var value = 0 as Integer // default: rule 1
	export var version as Integer // no default
end 'Counter'
```

The literal must then provide `version`:

```text
let c = Counter{version: 1}  // OK — value defaults to 0, version provided
```

Inside a static factory returning `Self`, the assignment form can supply the
value:

```text
type Counter
	export var value as Integer
	export var version as Integer

	export static function create(initial Integer) returns Self
		self.value = initial
		self.version = 1
		return Self{}
	end 'create'
end 'Counter'
```

The compiler proves that each field is assigned on every path to the return; a
conditional write that reaches the return only on some paths is rejected.

## Tests

<!-- test: all-in-literal -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function make(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'make'
end 'Point'

function main() returns ExitCode
	let p = Point.make(1, y: 41)
	return try p.x + p.y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: all-defaults -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Defaults
	export var a = 10 as Integer
	export var b = 32 as Integer

	static function make() returns Self
		return Self{}
	end 'make'
end 'Defaults'

function main() returns ExitCode
	let d = Defaults.make()
	return try d.a + d.b otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: literal-overrides-default -->
```maxon
type Thing
	export var value = 7 as Integer

	static function make(value Integer) returns Self
		return Self{value: value}
	end 'make'
end 'Thing'

typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let t = Thing.make(42)
	return try t.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: mixed-default-and-literal -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Mixed
	export var a = 10 as Integer
	export var b as Integer

	static function make(b Integer) returns Self
		return Self{b: b}
	end 'make'
end 'Mixed'

function main() returns ExitCode
	let m = Mixed.make(32)
	return try m.a + m.b otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: string-literal-field-default -->
A field default supplies the field's type as well as its value, so a string-literal default types the
field `String` (`specs/field-defaults.md` lists every shape a default may take).
```maxon

type Box
	export var name = "hello"

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = Box.create()
	print("{b.name}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello
```

### Error: a field declared at a TYPE PARAMETER may not carry a default, of either form

A default value is produced by a function the compiler synthesizes ONCE, from the generic type's shared
body — where the type parameter is an opaque word. Nothing written there can produce a value *of* it: the
concrete type is not known until an instantiation, and two instantiations may bind it differently. So the
default is refused at the declaration.

⚠ Without this rule both cases below would **compile**, and both are memory-unsafe rather
than merely wrong: instantiated as `Box with String`, the field read treats the integer the default produced
as a String record, and the compiler access-violates (`0xC0000005`). A compiler that crashes on a program is
not a definition of what that program means.

<!-- test: type-parameter-field-expression-default-errors -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StrBox = Box with String

type Box uses T
	export var value = makeIt() as T

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

function makeIt() returns Integer
	return 9
end 'makeIt'

function main() returns ExitCode
	let b = StrBox.create()
	print("{b.value}")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/field-initialization/type-parameter-field-expression-default-errors.maxon:7:19: Unsupported: a default value on field 'value' of `type Box`, whose declared type is the type parameter 'T' — a default is produced by a function compiled ONCE from this type's shared body, where 'T' is an opaque word, so nothing written there can produce a value of it, and each instantiation may bind it to a different type. Declare the field at a concrete type, or give it a value at every struct literal of 'Box'
```

A cast LITERAL is the identical fault, so the rule is stated once, against the field's TYPE, before the
default's expression is read.

<!-- test: type-parameter-field-literal-default-errors -->
```maxon
typealias StrBox = Box with String

type Box uses T
	export var value = 0 as T

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = StrBox.create()
	print("{b.value}")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/field-initialization/type-parameter-field-literal-default-errors.maxon:5:19: Unsupported: a default value on field 'value' of `type Box`, whose declared type is the type parameter 'T' — a default is produced by a function compiled ONCE from this type's shared body, where 'T' is an opaque word, so nothing written there can produce a value of it, and each instantiation may bind it to a different type. Declare the field at a concrete type, or give it a value at every struct literal of 'Box'
```

<!-- test: empty-literal-no-defaults-errors -->
```maxon

typealias Integer = int(i64.min to i64.max)

type P
	export var x as Integer
	export var y as Integer

	static function make() returns Self
		return Self{}
	end 'make'
end 'P'

function main() returns ExitCode
	_ = P.make()
	return 0
end 'main'
```
```maxoncstderr
error E3086: specs/field-initialization/empty-literal-no-defaults-errors.maxon:10:14: Field 'x' of type 'P' is not initialized (provide in literal, add a default value on the declaration, or assign via self.field in a static factory)
```

<!-- test: missing-field-errors -->
```maxon

typealias Integer = int(i64.min to i64.max)

type P
	export var x as Integer
	export var y as Integer

	static function make(x Integer) returns Self
		return Self{x: x}
	end 'make'
end 'P'

function main() returns ExitCode
	_ = P.make(0)
	return 0
end 'main'
```
```maxoncstderr
error E3086: specs/field-initialization/missing-field-errors.maxon:10:14: Field 'y' of type 'P' is not initialized (provide in literal, add a default value on the declaration, or assign via self.field in a static factory)
```

<!-- test: missing-non-exported-errors -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Q
	var hidden as Integer
	export var shown as Integer

	static function make(s Integer) returns Self
		return Self{shown: s}
	end 'make'
end 'Q'

function main() returns ExitCode
	_ = Q.make(0)
	return 0
end 'main'
```
```maxoncstderr
error E3086: specs/field-initialization/missing-non-exported-errors.maxon:10:14: Field 'hidden' of type 'Q' is not initialized (provide in literal, add a default value on the declaration, or assign via self.field in a static factory)
```

<!-- test: abandoned-factory-body-reports-only-its-own-error -->
```maxon

typealias EntryArray = Array with Entry

type Label
	export let text as ByteArray

	static function create(text ByteArray) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Label'

type Entry
	export var flag as bool
	export let name as ByteArray

	static function make(name ByteArray) returns Self
		return Self{name: name}
	end 'make'

	static function wrapped(name ByteArray) returns Self
		return Self.make(name)
	end 'wrapped'
end 'Entry'

type Registry
	var entries as EntryArray

	static function create() returns Self
		return Self{entries: EntryArray.create(0)}
	end 'create'

	function declare(mutates self, name ByteArray) returns Entry
		var entry = Entry.wrapped(name)
		self.entries.push(entry.clone())
		return entry
	end 'declare'
end 'Registry'

function main() returns ExitCode
	let label = Label.create(ByteArray.create(0))
	var registry = Registry.create()
	var entry = registry.declare(label.text)
	entry.flag = true
	return 0
end 'main'
```
```maxoncstderr
error E3086: specs/field-initialization/abandoned-factory-body-reports-only-its-own-error.maxon:18:14: Field 'flag' of type 'Entry' is not initialized (provide in literal, add a default value on the declaration, or assign via self.field in a static factory)
```

<!-- test: factory-self-assign-straight-line -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Counter
	export var value as Integer
	export var version as Integer

	static function make(initial Integer) returns Self
		self.value = initial
		self.version = 1
		return Self{}
	end 'make'
end 'Counter'

function main() returns ExitCode
	let c = Counter.make(41)
	return try c.value + c.version otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: factory-self-assign-both-branches -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Branched
	export var value as Integer

	static function make(sign bool) returns Self
		if sign 'br'
			self.value = 42
		end 'br' else 'other'
			self.value = -42
		end 'other'
		return Self{}
	end 'make'
end 'Branched'

function main() returns ExitCode
	let b = Branched.make(true)
	return try b.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: factory-self-assign-one-branch-errors -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Broken
	export var value as Integer

	static function make(sign bool) returns Self
		if sign 'br'
			self.value = 42
		end 'br'
		return Self{}
	end 'make'
end 'Broken'

function main() returns ExitCode
	let b = Broken.make(true)
	return try b.value as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3086: specs/field-initialization/factory-self-assign-one-branch-errors.maxon:12:14: field 'value' of type 'Broken' is not definitely assigned: the 'self.value = ...' assignment does not reach this Self{...} literal on all control-flow paths
```

<!-- test: factory-self-assign-loop-only-errors -->
```maxon

typealias Integer = int(i64.min to i64.max)

type LoopOnly
	export var value as Integer

	static function make(limit Integer) returns Self
		var i = 0 as Integer
		while i < limit 'loop'
			self.value = i
			i = i + 1
		end 'loop'
		return Self{}
	end 'make'
end 'LoopOnly'

function main() returns ExitCode
	let l = LoopOnly.make(1)
	return try l.value as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3086: specs/field-initialization/factory-self-assign-loop-only-errors.maxon:14:14: field 'value' of type 'LoopOnly' is not definitely assigned: the 'self.value = ...' assignment does not reach this Self{...} literal on all control-flow paths
```

<!-- test: factory-multiple-returns -->
```maxon

typealias Integer = int(i64.min to i64.max)

type TwoReturns
	export var value as Integer

	static function make(sign bool) returns Self
		if sign 'br'
			self.value = 42
			return Self{}
		end 'br' else 'other'
			self.value = -42
			return Self{}
		end 'other'
	end 'make'
end 'TwoReturns'

function main() returns ExitCode
	let t = TwoReturns.make(true)
	return try t.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: literal-field-init-with-try-otherwise -->
A `Self{...}` literal whose field initializer contains control flow — here a
`try … otherwise panic(…)` nested in a constructor call argument — splits the
enclosing block: the `structAlloc` lands in one block and that field's
`fieldStore` in a continuation block (after the `try` resolves). The
field-initialization pass collects fieldStores on the literal's SSA-unique
alloc pointer across the whole function, so the continuation-block store counts
and no E3086 is reported for a field that IS provided.
Returns `7`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var a as Integer
	export var b as Integer

	static function create(a Integer, b Integer) returns Inner
		return Self{a: a, b: b}
	end 'create'
end 'Inner'

enum ParseFailure implements Error
	badDigit
end 'ParseFailure'

type Outer
	export var found as bool
	export var inner as Inner

	static function miss() returns Outer
		return Self{found: false, inner: Inner.create(0, b: try parseB() otherwise panic("miss: parseB failed"))}
	end 'miss'
end 'Outer'

function parseB() returns Integer throws ParseFailure
	return try int.fromString("7") otherwise throw ParseFailure.badDigit
end 'parseB'

function main() returns ExitCode
	let o = Outer.miss()
	return try o.inner.b as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: error.an-owner-stores-what-a-factory-with-an-unknown-field-returns -->
A factory that an error refused says nothing of what its literal holds: a store of what it returns into an owner
of keys adds no error to its own.
```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

type Node
	export var key as NodeKey

	static function make(key NodeKey) returns Self
		return Self{nope: key}
	end 'make'
end 'Node'

type Tree
	export var nodes as Table with (NodeKey, Node)

	static function make() returns Tree
		return Tree{nodes: Table.create()}
	end 'make'
end 'Tree'

function main() returns ExitCode
	var t = Tree.make()
	_ = t.nodes.push(Node.make(0 as NodeKey))
	return 0
end 'main'
```
```maxoncstderr
error E3018: <fragment>:8:15: type 'Node' has no field named 'nope'
```

<!-- test: error.an-owner-stores-what-another-module-s-factory-with-an-unknown-field-returns -->
```maxon
// --- file: nodes/node.maxon
export typealias NodeKey = int(0 to i64.max) implements TableKey

export type Node
	export var key as NodeKey

	export static function make(key NodeKey) returns Self
		return Self{nope: key}
	end 'make'
end 'Node'

// --- file: main.maxon
type Tree
	export var nodes as Table with (nodes.NodeKey, nodes.Node)

	static function make() returns Tree
		return Tree{nodes: Table.create()}
	end 'make'
end 'Tree'

function main() returns ExitCode
	var t = Tree.make()
	_ = t.nodes.push(nodes.Node.make(0 as nodes.NodeKey))
	return 0
end 'main'
```
```maxoncstderr
error E3018: nodes/<fragment>:9:15: type 'Node' has no field named 'nope'
```

<!-- test: error.an-owner-stores-what-a-factory-returns-as-a-literal-of-another-type -->
```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

type Other
	export var what as NodeKey
end 'Other'

type Node
	export var key as NodeKey

	static function make(key NodeKey) returns Self
		return Other{what: key}
	end 'make'
end 'Node'

type Tree
	export var nodes as Table with (NodeKey, Node)

	static function make() returns Tree
		return Tree{nodes: Table.create()}
	end 'make'
end 'Tree'

function main() returns ExitCode
	var t = Tree.make()
	_ = t.nodes.push(Node.make(0 as NodeKey))
	return 0
end 'main'
```
```maxoncstderr
error E3076: <fragment>:12:16: type 'Other' can only be constructed from within its own methods; use a static factory method instead
```

<!-- test: error.an-owner-stores-what-another-module-s-factory-returns-as-a-literal-of-another-type -->
```maxon
// --- file: nodes/node.maxon
export typealias NodeKey = int(0 to i64.max) implements TableKey

export type Other
	export var what as NodeKey
end 'Other'

export type Node
	export var key as NodeKey

	export static function make(key NodeKey) returns Self
		return Other{what: key}
	end 'make'
end 'Node'

// --- file: main.maxon
type Tree
	export var nodes as Table with (nodes.NodeKey, nodes.Node)

	static function make() returns Tree
		return Tree{nodes: Table.create()}
	end 'make'
end 'Tree'

function main() returns ExitCode
	var t = Tree.make()
	_ = t.nodes.push(nodes.Node.make(0 as nodes.NodeKey))
	return 0
end 'main'
```
```maxoncstderr
error E3076: nodes/<fragment>:13:16: type 'Other' can only be constructed from within its own methods; use a static factory method instead
```

<!-- test: error.an-owner-stores-what-a-factory-of-a-type-with-a-refused-field-returns -->
```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

type Node
	export var key as NodeKey
	export var bad as Missing

	static function make(key NodeKey) returns Self
		return Self{nope: key}
	end 'make'
end 'Node'

type Tree
	export var nodes as Table with (NodeKey, Node)

	static function make() returns Tree
		return Tree{nodes: Table.create()}
	end 'make'
end 'Tree'

function main() returns ExitCode
	var t = Tree.make()
	_ = t.nodes.push(Node.make(0 as NodeKey))
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:6:20: Unknown type 'Missing'
```

<!-- test: error.an-owner-stores-what-a-factory-with-a-refused-value-returns -->
```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

type Node
	export var key as NodeKey

	static function make(key NodeKey) returns Self
		return Self{key: nope}
	end 'make'
end 'Node'

type Tree
	export var nodes as Table with (NodeKey, Node)

	static function make() returns Tree
		return Tree{nodes: Table.create()}
	end 'make'
end 'Tree'

function main() returns ExitCode
	var t = Tree.make()
	_ = t.nodes.push(Node.make(0 as NodeKey))
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:20: Undefined variable 'nope'
```

<!-- test: error.an-owner-stores-what-another-module-s-factory-with-a-refused-value-returns -->
```maxon
// --- file: nodes/node.maxon
export typealias NodeKey = int(0 to i64.max) implements TableKey

export type Node
	export var key as NodeKey

	export static function make(key NodeKey) returns Self
		return Self{key: nope}
	end 'make'
end 'Node'

// --- file: main.maxon
type Tree
	export var nodes as Table with (nodes.NodeKey, nodes.Node)

	static function make() returns Tree
		return Tree{nodes: Table.create()}
	end 'make'
end 'Tree'

function main() returns ExitCode
	var t = Tree.make()
	_ = t.nodes.push(nodes.Node.make(0 as nodes.NodeKey))
	return 0
end 'main'
```
```maxoncstderr
error E2004: nodes/<fragment>:9:20: Undefined variable 'nope'
```

<!-- test: error.an-owner-stores-what-another-module-s-factory-with-an-unread-body-returns -->
```maxon
// --- file: nodes/node.maxon
export typealias NodeKey = int(0 to i64.max) implements TableKey

export type Node
	export var key as NodeKey

	export static function make(key NodeKey) returns Self
		return Self{key: key
	end 'make'
end 'Node'

// --- file: main.maxon
type Tree
	export var nodes as Table with (nodes.NodeKey, nodes.Node)

	static function make() returns Tree
		return Tree{nodes: Table.create()}
	end 'make'
end 'Tree'

function main() returns ExitCode
	var t = Tree.make()
	_ = t.nodes.push(nodes.Node.make(0 as nodes.NodeKey))
	return 0
end 'main'
```
```maxoncstderr
error E2010: nodes/<fragment>:9:23: Expected '}' but got '\n'
```

<!-- test: error.an-owner-stores-what-a-function-with-a-refused-statement-returns -->
A function that is no literal factory is judged by its syntax whether an error refused it or not: a store of what it
returns into an owner of keys stays unproven.
```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

type Node
	export var key as NodeKey

	static function make(key NodeKey) returns Self
		print("made {nope}")
		return Self{key: key}
	end 'make'
end 'Node'

type Tree
	export var nodes as Table with (NodeKey, Node)

	static function make() returns Tree
		return Tree{nodes: Table.create()}
	end 'make'
end 'Tree'

function main() returns ExitCode
	var t = Tree.make()
	_ = t.nodes.push(Node.make(5 as NodeKey))
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:8:16: Undefined variable 'nope'
error E3057: <fragment>:23:18: 't.nodes.push(Node.make(5 as NodeKey))' stores 'Node.make(5 as NodeKey)' in 't', which holds only keys of its table 't.nodes', and the range analysis does not know it is one here: a key is the table's where its push gave it, after a 'try t.nodes.check(k)' that leaves on a failure, and where it is read out of 't'; convert it with 'try t.nodes.check(Node.make(5 as NodeKey))'
```
