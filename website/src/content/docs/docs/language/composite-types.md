---
title: Composite Types
description: Structs, methods, interfaces, extensions, conditional conformance, and tuples.
sidebar:
  order: 4
---

## Composite Types

A `type` declares a record with named fields and methods. A value of a type is a reference to a heap
record (see [Memory Model](/docs/language/memory-model/#memory-model)), unless the type's whole shape fits one machine word — see
[Inline Packed Records](#inline-packed-records).

### Declaration

```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Point
		return Point{x: x, y: y}
	end 'create'
end 'Point'

function main() returns ExitCode
	let p = Point.create(10, y: 20)
	print("{p.x}, {p.y}\n")
	return 0
end 'main'
```

- `var` fields can be reassigned after construction; `let` fields cannot (**E2013**, `'version' is a let field
  and cannot be reassigned`). A `let` field is a read-only place: `self.columns.push(x)` on a `let columns`
  array is **E2013** too (see [`let` Is a Read-Only Place](/docs/language/ownership-and-borrowing/#let-is-a-read-only-place)); declare it `var`. It is
  read-only however it is reached, through a method that lends it included (see
  [Returning a Borrowed Place](/docs/language/ownership-and-borrowing/#returning-a-borrowed-place)).
- A field without a default names its type after `as` (`var x as Coord`); a field with a default takes its
  type from the default (see [Required Field Initialization](#required-field-initialization)). The type is an
  alias, `bool`, a type, or another named type — a bare `int` or `float` is refused. A default may name any type of
  the module, whichever is declared first, and the ones the compiler makes for a service
  (`var kind = Calc.request.unionCases.add`, `var error = Calc.add.awaitError.serviceStopped`).
- **An unmarked field is visible to its type's declaring directory**:
  a method of another type, a free function and an `extension` written there all read and write it. Reading
  or writing it from any other directory, a subdirectory included, is **E3014** (`field 'Box.v' is not exported`).
- A type may contain itself, directly or through other types, whenever a value of it can exist
  ([Recursive Types](#recursive-types)); `var next as Node` inside `Node` is **E4014**.

### Construction

A type literal `Point{x: 1, y: 2}` — or `Self{...}` — is legal only inside the type's own body. Code elsewhere
constructs through a `static` factory, which is where invariants are established. A literal outside the
type is **E3076** (`type 'Point' can only be constructed from within its own methods; use a static factory
method instead`).

### Required Field Initialization

Every field must have a value when a record is constructed. A field is initialized when:

1. **The declaration supplies a default**, evaluated each time a literal omits the field, after the fields that
   the literal writes. The field's type
   comes from the default, which takes one of three shapes:
   - a `true`/`false` literal (`bool`) or a string literal (`String`): `var enabled = true`;
   - `Type.member` or `Type.member(...)` — an enum case or a static factory — typed `Type` and checked
     against it: `var level = Priority.low`, `var items = IntArray.create(0)`. `Type` is a name or
     `Owner.member` that names a type (`var items = Catalog.Items.create(0)`). Where the member is a `static let`
     (`var width = Self.width`), the field's type is the one the static's value is written with: these shapes, or a
     record literal. A static of another module, or one whose value has none of them (`Self.width + 1`), takes a
     cast, `Self.wider as Tally`;
   - an expression whose outermost node is a cast, typed by the cast: `var count = 0 as Tally`,
     `var span = NoSpan as SpanId`, `var total = (1 + 2) as Tally`.

   A number has no type of its own, so `var count = 0` is **E2004**, as is any other default, such as a
   bare global (`var span = NoSpan`) or `1 + 2 as Tally` (whose outermost node is the `+`). A field declares
   its type after `as` only when it has no default: `var count as Tally = 0` is **E2010**. A cast that gives
   the field its type is legal even on a value that already has it (`NoSpan as SpanId`).
2. **The literal supplies it**: `Counter{value: 5}`. A supplied value always wins over the default.
3. **A static factory assigns it** with `self.field = expr` on every path before `return Self{}` (or the
   type's own literal).

A literal that leaves a field uninitialized is **E3086**, listing the fields.

```maxon
typealias Tally = int(0 to u64.max)

type Counter
	export var value as Tally
	export var version = 0 as Tally

	static function create(initial Tally) returns Self
		self.value = initial // rule 3
		return Self{} // version comes from its default
	end 'create'
end 'Counter'
```

Rule 3 requires **definite assignment**: a write on only one branch of an `if`, or only inside a loop body,
does not count.

### Methods

Methods are declared inside the type body. Inside a method, fields and sibling methods are reachable by
bare name; `self` names the receiver explicitly.

```maxon
typealias Coord = int(i64.min to i64.max)

type Point
	export var x as Coord
	export var y as Coord

	static function create(x Coord, y Coord) returns Point
		return Point{x: x, y: y}
	end 'create'

	function add(other Point) returns Point throws ArithmeticError
		return try Point.create(x + other.x, y: y + other.y)
	end 'add'

	function manhattan() returns Coord throws ArithmeticError
		return try magnitudeOf(x) + magnitudeOf(y) // sibling call: self.magnitudeOf(x)
	end 'manhattan'

	function magnitudeOf(v Coord) returns Coord throws ArithmeticError
		return v if v >= 0 else try -v
	end 'magnitudeOf'
end 'Point'

function main() returns ExitCode
	let p = try Point.create(3, y: -4).add(Point.create(1, y: 1)) otherwise panic("overflow")
	print("{try p.manhattan() otherwise 0}\n") // 7
	return 0
end 'main'
```

- An unmarked method is visible to its declaring directory, like a top-level declaration; its
  visibility does not inherit from the type's. Calling it from another directory is **E3008**.
- A local declaration inside a method (a `let`/`var`, parameter, pattern binding or loop variable) may not
  reuse a field's name (**E3006**).
- `self` cannot be bound by any declaration (**E2051** / **E2010**).

### Static Methods

A `static function` belongs to the type rather than an instance. It has no `self` and is called as
`Type.method()`. Factories are static methods.

| | Instance method | Static method |
|---|---|---|
| Declaration | `function name()` | `static function name()` |
| Receiver | `self` (implicit) | none |
| Call | `value.name()` | `Type.name()` |

An instance method called with no receiver is **E3193**:
a bare call to it from a static method or a file-scope initializer, or
`Type.name()` with no arguments. `Type.name(value, …)` calls it on `value`.

A type has one [namespace for its members](/docs/language/functions/#one-declaration-per-name). For example, a field named
`count` rules out a `static let count` and a method `count()`, even in an extension in another module.
An [interface extension](#interface-extensions)'s method is a default. A conforming type may declare
its own method of that name, and its values call that one.

### Static Fields

`static let` declares one constant per type, read as `Type.name`:

```maxon
typealias Byte = int(0 to u8.max)

type Limits
	static let MAX_COUNT = 1000
	static let SEPARATOR = 61 as Byte
end 'Limits'

function main() returns ExitCode
	print("{Limits.MAX_COUNT} {Limits.SEPARATOR}\n") // 1000 61
	return 0
end 'main'
```

A `static` member is a function or a `let`: `var` after `static` is a syntax error. State a function updates
belongs in a local `var` passed to a `mutates` parameter, in a field of a value the caller holds, or in a
[service](/docs/language/async/#services--spawn).

- A static field needs an initializer. Assigning to a `static let` is **E2013**; naming a static the type
  does not declare is **E2073**.
- An initializer is a value known before the program runs, read as though written inside the type's body: a
  literal, an array or map literal, `Type from [...]`, another constant, or a struct literal of the enclosing
  type. It **calls nothing**: `static let shared = Cache.create()` is **E3220**, and a call in the initializer
  of a scalar static is **E2045**. A closure literal's body is not part of the initializer, since it runs only
  when the closure is called, but what it names is read for the cycles below
  ([Top-Level Bindings](/docs/language/variables/#top-level-bindings)). A struct literal of *another* type is **E3076**.
- **A `static let` is image data, laid down before `main`.** Nothing runs to build it, whether or not the field is
  ever read, and an initializer that reads another static follows it in dependency order, whatever the
  declaration order. Initializers that depend on each other in a cycle, or one that reads its own field, are **E2012**. Its
  bytes sit in read-only memory as one copy that every function and thread reads, and it is constant data (see
  [Constant Data](/docs/language/ownership-and-borrowing/#constant-data)); `.clone()` gives a copy that can be changed.
- A static declared in `stdlib/` is kept only when reachable code reads it; one nothing reads is not emitted,
  and neither is its initializer.
- A static field is a top-level binding whose name carries the type as a qualifier, so what its initializer
  may reach follows the [Top-Level Bindings](/docs/language/variables/#top-level-bindings) rules: a `spawn` in a global initializer is
  **E3220** like any call — a [`default` declaration](/docs/language/async/#shared-state-without-locks) starts a
  program-wide service before `main`.
- A `let` without `static` in a type body is an ordinary field with a default.

### Recursive Types

A type may contain itself, directly or through other types, whenever a value of it can exist:

```maxon
typealias Amount = int(i64.min to i64.max)

union Tree
	leaf
	node(left Tree, value Amount, right Tree)
end 'Tree'

type Task
	export var name as String
	export var next as Option with Task

	static function create(consumes name String, consumes next Option with Task) returns Self
		return Self{name: name, next: next}
	end 'create'
end 'Task'

function sum(t Tree) returns Amount
	return match t 'tree'
		leaf gives 0 as Amount
		node(left, value, right) gives try sum(left) + value + sum(right) otherwise panic("overflow")
	end 'tree'
end 'sum'

function main() returns ExitCode
	let tree = Tree.node(Tree.node(Tree.leaf, value: 1, right: Tree.leaf), value: 2, right: Tree.leaf)
	let todo = Task.create("write", next: Option.some(Task.create("ship", next: Option.none)))
	print("{sum(tree)} {todo.name}\n") // 3 write
	return 0
end 'main'
```

A value is made of values that already exist, so which types have one follows from their parts:

| Type | A value of it can exist when |
|---|---|
| a number, `bool`, `String`, an enum with a case | always |
| an `Array`, `Map`, `Set`, `List`, a view, a `FixedArray` sized at run time | always: it may be empty |
| an interface value, a function value, a service handle, a promise, a type parameter | always |
| a record, a tuple | every field's type has a value; a default does not help |
| a union, `Option` included | some case has a value for each of its payloads |
| `frozen with T`, `FixedArray with N T` (N of 1 or more), `SideTable with (K, T)` | `T` has a value |
| a typealias | the type it names has a value |

A type that no value can exist of, because making one needs another of it first, is **E4014**, reported once for each
such cycle with the path back to the type:

```maxon error
type Node
	export var next as Node // E4014: no value of 'Node' can exist: making one needs another first (via Node → next: Node)
end 'Node'
```

Hold it in a union that has a case without it, as `Option with Node` does, or in an `Array`. A type that only needs a
refused type, or a union with no case, is on no cycle and is not refused. A generic type is judged once, at its
declaration, and one that holds itself over a larger type argument each time is **E3184**.

**Depth.** A list of any length is freed and cloned in constant stack: where values are linked by a field, a tuple
element or a union payload, the drop and the `clone()` loop on the last part that leads back to the type. Every other way
down takes a stack frame for each level: a tree's other children, and whatever is held through an array, an interface
value or a closure. So a tree millions of levels deep along another side, or a chain that long through arrays, ends in
`panic: stack overflow` when it is freed or cloned. On WebAssembly the stack is far smaller, and a few thousand levels
fill it.

### Equality and Copying

- `a == b` and `a != b` on two records call the type's own `equals(other)` method, which must return `bool`.
  Two values of one generic instance (`Box with Score`) compare the same way, through the generic type's
  `equals`. Declaring `implements Equatable` is not required. A type with no `equals` cannot be compared:
  **E3005** (`cannot compare two values of 'Box' with '==': 'Box' declares no 'equals', ...`, naming the type); an
  `equals` that does not return `bool` is **E3005** too (`Operator '==' dispatches 'Box.equals', which returns 'String' ...`).
  Ordering (`<`) on records with no usable `compare` is refused as `cannot compare Box with Box`.
- `a == b` on two arrays of one type compares them element by element, through the element's own `equals`.
  It needs an element that is `Hashable` and `Equatable` (**E4006** otherwise).
- `a is b` asks whether two names refer to the **same record**
  (see [Reference Identity](/docs/language/expressions/#reference-identity-operators)).
- A type whose fields are all cloneable gets `clone()` automatically, producing an independent deep copy
  (see [Memory Model](/docs/language/ownership-and-borrowing/#copies-clone)).

### Inline Packed Records

A `type` whose whole shape fits one machine word is not a heap record: its value **is** the word. The
qualification is inferred — there is no syntax and no annotation for it. A type qualifies when:

- **every** field is `let`;
- **every** field's declared type is an unsigned zero-based ranged alias (`int(0 to N)`), a `bits(n)`
  alias, or `bool` — resolved as the file declaring the `type` sees the name;
- it takes no type parameters and carries no `where` clause;
- it has at least one field;
- the fields' storage widths sum to **64 bits or fewer**.

A type the program `spawn`s is a heap record whatever its fields: it is the state its service loop owns.

A field's storage width is the array-element ladder under [Storage](/docs/language/types/#storage): `bool` and `int(0 to 1)`
take 1 bit, `int(0 to 3)` 2, `int(0 to 15)` 4, `int(0 to u8.max)` 8, `int(0 to u16.max)` 16,
`int(0 to u32.max)` 32, anything wider 64, and `bits(n)` takes its own `n`.

The word is laid out **first field in the low bits**: the first field occupies bits `0 .. w0-1`, the
second `w0 .. w0+w1-1`, and so on. A `Self{…}` shifts each field into its place, range-checked at its
door exactly as a heap record's field is, and a field read extracts it with a shift and a mask.

```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Pair
		return Pair{lo: lo, hi: hi}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let p = Pair.create(7, hi: 9)
	print("{p.lo} {p.hi} {sizeof(Pair)}\n") // 7 9 8
	return 0
end 'main'
```

Because the value is a word and not a box:

- `sizeof(T)` is **8**, whatever the fields sum to.
- A local, a parameter and a return are the word itself. A field of a heap record is one 8-byte slot,
  and `Array with T` is a dense 8-byte element.
- Nothing is allocated, retained, released or destroyed. A module-level `let` of one always
  holds a scalar word: an initializer the compiler folds is baked in and nothing runs before `main`,
  while one it cannot fold runs its factory before `main` and stores the word into that slot.
- `clone()` is the **identity** — the copy is the same word.
- `is` and `is not` are refused with an error, the diagnostic every value gets: there is no record for
  two names to share (see [Reference Identity](/docs/language/expressions/#reference-identity-operators)).
- `==` is unchanged — it calls the type's own `equals`, and a type without one is **E3005**. `Hashable`
  and `Equatable` conformance is unchanged, so an inline record is a `Map` key like any other.

**An enum field is not admitted.** A type with one stays a heap record, as does every type that fails any
part of the rule above — a `var` field, a signed or non-zero-based range, a type parameter, or fields
summing past 64 bits. Nothing about those types changes.

### Interfaces

An interface lists method signatures a type promises to provide:

```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Square implements Shape
	export let side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try side * side otherwise 0
	end 'area'
end 'Square'

function describe(item Shape) returns String
	return "area {item.area()}"
end 'describe'

function main() returns ExitCode
	print("{describe(Square.create(3))}\n") // area 9
	return 0
end 'main'
```

- A type lists every interface it conforms to: `type Foo implements A, B`. An `enum` or a `union` declares
  conformance the same way and on the same terms — see
  [Enum Interface Conformance](/docs/language/enums-unions/#enum-interface-conformance). A missing or mis-typed method is **E3016**.
- A method with type parameters of its own meets no requirement (**E3016**), whether the type declares it or an
  extension of an interface adds it: only a call written out gives those parameters, from its arguments and result.
- A requirement's parameter and return types are matched as declared: a typealias is its own type, and a
  typealias of a generic instance is a [brand](/docs/language/ranged-typealiases/#generic-instance-and-function-type-aliases-are-brands), so
  `make() returns IntArray` is not met by `make() returns Other` over the same instance (**E3016**). A call
  through an interface value or a `where` constraint checks each argument against the requirement's
  declared type as a direct call does (**E3005**), and its result carries the requirement's typealias.
- `Self` in a requirement means the conforming type.
- A requirement may be `static function`; the conforming type provides it as a static method.
- `interface Derived extends Base` inherits `Base`'s requirements; a type implementing `Derived` provides
  both, and satisfies parameters typed `Base`.
- A requirement reads its receiver unless it says `mutates self` (or `consumes self`), and takes its parameters
  with the conventions it writes. A conformer must declare the same conventions (**E3016**).

**Interface-typed parameters, returns and fields.** An interface can be used as a type, as `describe`
does above: a parameter typed `Shape` accepts any conforming type, `enum` and `union` conformers
included, a function may return an interface,
and a field may hold one. A function that returns an interface may `return match …` with a different
conformer in each `gives` arm. A struct literal (`Self{shape: Square.create(3)}`) or an assignment
(`self.shape = Strip.create(5)`) stores a conforming value straight into such a field, exactly as passing it
to a `Shape` parameter would; assigning a different conformer releases the one the field held. A value that
does not conform is **E3005**, and a conformer whose associated-type binding contradicts the field's
`with` clause is **E3127**. Where the compiler can see the concrete type, calls dispatch statically;
otherwise they dispatch through a witness table at run time. A record holding such a field is cloneable
on the terms [Explicit Cloning](/docs/language/ownership-and-borrowing/#copies-clone) states.

**The standard interfaces** (declared in the standard library):

| Interface | Requirement |
|-----------|-------------|
| `Equatable` | `function equals(other Self) returns bool` |
| `Hashable` | `function hash() returns HashValue` |
| `Comparable` | `function compare(other Self) returns Ordering` |
| `Cloneable` | `function clone() returns Self` |
| `Stringable` | `function toString() returns String` |
| `FormattedStringable` | `function toString(format String) returns String` |
| `Error` | none — a marker for thrown values |
| `Iterable uses Element, Iter` | `function createIterator() returns Iter throws IterationError` |
| `Parsable` | `static function fromString(input String) returns Self throws Error` |

A type used in string interpolation needs a `toString()` method; one used with a format specifier
(`{value:spec}`) needs `toString(format String)`. A type declares `toString` once, so it implements
`Stringable` or `FormattedStringable`. A `toString` that takes `mutates self` changes the interpolated value, which
must be one that may change, as for the written call `{value.toString()}`. One that takes `consumes self` is
**E3187** there. One that returns a borrowed place (`returns borrowed String`) lends its text until the string is built,
so a later part that changes or moves the value is **E3186**, as it is after the written call. The method may also be one that
an extension adds: to the type, to an interface that the type implements, or to the interface that bounds a type
parameter or that the value is held as.

An enum, a union, a number, a `bool`, a `Character` and a `String` are written by the interpolation itself, whatever `toString`
their type has: `"{color}"` is the name or the raw value of the case, and `"{color.toString()}"` calls the method. A value whose type is a
type parameter, or which is held as an interface, calls the `toString` that its bound or its interface gives, an enum's too.

### Hashable and Hasher

A type used as a `Map` key or `Set` element implements `Hashable` and `Equatable`:

```maxon
typealias Score = int(i64.min to i64.max)

type Cell implements Hashable, Equatable
	export let row as Score
	export let col as Score

	static function create(row Score, col Score) returns Self
		return Self{row: row, col: col}
	end 'create'

	function hash() returns HashValue
		var hasher = Hasher.create()
		hasher.combine(row.hash() as HashDigest)
		hasher.combine(col.hash() as HashDigest)
		return hasher.finalize()
	end 'hash'

	function equals(other Self) returns bool
		return row == other.row and col == other.col
	end 'equals'
end 'Cell'

typealias CellNames = Map with (Cell, String)

function main() returns ExitCode
	var names = CellNames.create()
	names.upsert(Cell.create(1, col: 2), value: "b1")
	let found = try names.get(Cell.create(1, col: 2)) otherwise "missing"
	print("{found}\n") // b1
	return 0
end 'main'
```

Payload-free enums are `Hashable` and `Equatable` automatically; unions are not (see
[Unions](/docs/language/enums-unions/#comparing-union-values)).

The `hash()` of an integer, a float, a `String`, a `Character` or an `Array` is a seeded fold, and a type's own
`hash()` folds its fields with the standard library's [`Hasher`](/docs/stdlib/data/#hasher), as `Cell`'s does.
Every process draws its own seed at startup, so such a hash value is a property of one process: it differs
between runs, and a `Map`'s or `Set`'s iteration order with it. A digest the program keeps is a
[`KeyedHasher`](/docs/stdlib/data/#keyedhasher) fold from a `HashSeed` of its own, and a value that must be
the same in every process is a SHA-256 digest (`sha256`).

```maxon
function main() returns ExitCode
	let seed = HashSeed.random()
	var a = KeyedHasher.create(seed)
	a.combineBytes("ab".toByteArray())
	a.combineBytes("c".toByteArray())
	var b = KeyedHasher.create(seed)
	b.combineBytes("abc".toByteArray())
	let again = KeyedHasher.combinedBytes(KeyedHasher.combinedBytes(KeyedHasher.empty(seed), bytes: "ab".toByteArray()), bytes: "c".toByteArray())
	print("{a.finalize() == b.finalize()} {a.finalize() == again}\n") // false true
	return 0
end 'main'
```

Each step's state seeds the next, so the steps are delimited: `"ab"` then `"c"` reaches a digest apart from
`"abc"`. `KeyedHasher.empty(seed)` and `KeyedHasher.combinedBytes(state, bytes:)` are the same fold as pure
functions.

### Parsable

`Parsable` is the interface for types that parse themselves from text. `int`, `float` and `bool` provide
`fromString`, which throws `ParseError.invalidFormat`:

```maxon
function main() returns ExitCode
	let n = try int.fromString("42") otherwise 0
	let f = try float.fromString("2.5") otherwise 0.0
	print("{n} {f}\n") // 42 2.5
	return 0
end 'main'
```

A type conforms with a static `fromString` that throws an error type:

```maxon
typealias Cents = int(0 to i64.max)

type Money implements Parsable
	export let cents as Cents

	static function fromString(input String) returns Self throws ParseError
		let value = try int.fromString(input)
		if value < 0 'negative'
			throw ParseError.invalidFormat
		end 'negative'
		return Self{cents: value as Cents}
	end 'fromString'
end 'Money'
```

A `fromString` that does not throw `ParseError` is **E3016**.

### Initializing From Literals

A type can be written from a string literal with `Type from "…"`, which calls its
`static function init(value String) returns Self`. The type must declare the conformance, in its
declaration or in an extension that the module sees, and either may declare the `init`:

| Interface | Literal | Requirement |
|-----------|---------|-------------|
| `InitableFromStringLiteral` | `T from "text"` | `static function init(value String) returns Self` |

`Type from 'c'` is not supported: `from` takes a string literal (**E3005**).

```maxon
type Wrapper implements InitableFromStringLiteral
	export let value as String

	static function init(consumes value String) returns Wrapper
		return Wrapper{value: value}
	end 'init'
end 'Wrapper'

let greeting = Wrapper from "hello"

function main() returns ExitCode
	print("{greeting.value}\n")
	return 0
end 'main'
```

`Type from "…"` is also allowed as a module-level initializer. Using it on a type without the conformance is
**E3005** (`Type 'Wrapper' does not conform to InitableFromStringLiteral`), and so is an `init` that takes anything but
a `String`. An `init` that throws makes `Type from "…"` throw, as the written call would: it needs a `try` (**E3057**).

The standard collections accept bracketed literals: a plain `[1, 2, 3]` is an `Array`, `["a": 1]` is a
`Map`, and `Array`, `Set`, `List` and `FixedArray` aliases take `Alias from [ ... ]`, for example
`CharSet from ['a', 'e']`; the alias states the element type, and a `FixedArray` alias's literal must write
exactly as many elements as the alias holds (a [runtime-sized](/docs/language/expressions/#runtime-sized-fixed-arrays) alias holds
as many as its literal writes). When that element is itself an array alias, each element is a
value of it: another `Alias from [ ... ]`, a bare `[ ... ]` that takes its element type from the alias, or
a local of the inner alias — `Rows from [Ints from [1, 2], [3], row]` over `typealias Rows = Array with
Ints`. `Set` and `List` take the literal itself, under the bare name or an alias: an `Array` value after `from`
(`Set from names`) is **E3005**, and a set or list is filled from one by inserting or appending each element.
An `Array` or `FixedArray` alias head takes an array literal. A type that declares `implements InitableFromArrayLiteral with
Element` takes `Type from [ ... ]`, which is `Type.init(value ElementArray)` over the literal:

```maxon
typealias Digit = int(0 to 9)

typealias DigitArray = Array with Digit

typealias Number = int(0 to i64.max)

type Digits implements InitableFromArrayLiteral with Digit
	export var value as Number

	static function init(digits DigitArray) returns Self
		var total = 0 as Number
		for d in digits 'each'
			total = try total * 10 + d as Number otherwise panic("overflow")
		end 'each'
		return Self{value: total}
	end 'init'
end 'Digits'

function main() returns ExitCode
	let n = Digits from [4, 0, 7]
	print("{n.value}\n")
	return 0
end 'main'
```

### Generic Types

`uses` declares type parameters. A generic type is instantiated with `with`, through a typealias:

```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function get() returns borrowed T
		return item
	end 'get'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.create(42)
	let inferred = Box.create("hi") // Box with String, from the argument
	print("{b.get()} {inferred.get()}\n") // 42 hi
	return 0
end 'main'
```

- Several parameters: `type Pair uses A, B`, instantiated `Pair with (Integer, String)`.
- A static called on the bare generic name infers the arguments from its parameters: a parameter written
  at a type parameter, or at an instance over one (`Array with T`, or the generic itself). A call whose result is
  written over a parameter that no argument fixes (`Holder.make()` declared `returns T`) has no type and is
  **E3162**; inside the generic's own body the enclosing instance types it.
- One compiled body serves every instantiation. A method learns how its type arguments are laid out and
  owned from the instance it is called on, and that includes instances the body composes over its own
  parameters — `Array with (Pair with T)`, `Box with (T, Integer)`. A closure uses what the function it is
  written in received.
- A `static function` learns it from the instance its call names: the typealias it is called through
  (`IntBox.create(42)`), the instance its arguments fix on the bare generic name, or, called from a method
  of the same generic, what that method received. This covers every static, whatever it returns, that
  needs its instance's layout, its `countof(Self)` or the tables of a `where` constraint, itself or through
  what it calls. A call that names no instance, from a function holding none to hand on, is **E3162** when
  the static needs an argument that nothing gives (below), and **E2015** when it needs the count.
- A generic type whose methods reach an instance of itself through an ever-growing type argument
  (`Node with (Pair with T)` inside `Node`) has no finite set of instances, and is **E3906** at the call that asks for one nested more
  than 16 levels deep. So is a method
  that widens such an instance to an interface (`Gen with T` returned as a `Sink` inside `type Wrap uses T`)
  when the instance's methods reach the enclosing type again: give the type argument a concrete type, or pass
  the value it wraps as a type parameter of its own.
- A concrete instance widened to an interface releases and clones through its own witness table whenever its
  type arguments change how it is released; a widening over the enclosing type's own parameter reads that table
  from the layout descriptor the enclosing instantiation hands down, so `Wrap with String` releases a
  `Gen with String` and `Wrap with Tally` a `Gen with Tally`.
- Wrong argument count is **E2056**; a bare `int` argument is **E2061**; a type argument to a non-generic
  type, or to an interface that declares no `uses`, is **E2055**. A `with` list names at most 64 type
  arguments; a longer one is **E2015**.
- A `float` type argument, bare or through a ranged float alias such as `FullRangeFloat`, is **E2062**
  (`Box with FullRangeFloat`). The element of an `Array` or a `FixedArray` is the exception, because it is stored
  inline in a buffer: `Array with FullRangeFloat` and `FixedArray with 2 FullRangeFloat` compile, and there a bare `float` is
  **E2061**.
- A container element at an interface type (`Array with Named`, `Box with Named`) is **E2015**: an element
  slot is one machine word, and a value at an interface type is two (the value and its witness table).
  It is reported once, where the instance is written, however many uses the typealias that names it has.
  An interface base's arguments bind its associated types instead; one bound to an interface is
  **E2015** only where a requirement takes that associated type as a parameter.
- A base may be written through the directory that declares it: `typealias Good = lib.Pair with (Integer,
  Integer)` instantiates the generic type `lib/` exports, and `Array with (lib.Pair with (Integer, Integer))`
  nests it as an argument. The qualifier names that directory's type whatever the bare name means in the
  reading file, so two directories that each declare a `Pair` are told apart by it, and each alias takes the
  type parameters of the one it names. A type the directory does not export is
  **E3008** at the base.
- A bare base is the declaration the bare name resolves to in the reading file (see
  [Bare Names and Ambiguity](/docs/language/namespaces/#bare-names-and-ambiguity)). Where that declaration is a `typealias` — the file's
  own, a sibling file's in its directory, or the project root's — the base is an alias, which has no type
  parameters, and the `with` is **E2055** (`Type 'Pair' has no associated types`) even when another directory
  exports a generic type of that name. Write the qualified base (`a.Pair with …`) to name that type.

A generic type written where a type is written, without its type arguments, is **E2056**, inside another generic
type as outside it: name the instance with a typealias, `typealias Inner = Box with T`.

A static called through the bare name may fix only some of its type's parameters, and a message of a generic
service may be made where nothing names its instance: a parameter so left open has no type. A value of it moves,
drops, clones, is stored and is collected as any other. Code that needs the argument is **E3162**, at the use that
chose it rather than in the generic body: `sizeof` of the argument or the size of an array element of it, a call
through a bound on a value of it (an operator and an interpolation among them), and putting a value whose type
names it into an interface value, or recovering one as such a type. The use may be a static, a method or a free
function. Name the instance with a typealias that gives the parameter a type argument.

A message left open takes the instance of a message it is joined with. The parts of a literal, the branches of a
conditional, the arms of a `match`, a `try`'s result and its `otherwise` value, and the arguments of one type parameter
are joined whatever their order and depth, inside arrays, tuples, maps, function types and the arguments of any generic: an
instance that one part names types the open parts of the others, their payloads included
(`[BoolBox.Message.put(Tag.make()), Box.Message.put(Tag.make())]` is an array of `BoolBox`'s messages, in either order). A
message written after an instance names it wherever its payload mentions a type parameter, whatever the payload leaves
open; one whose payload mentions none is open. Parts that name two instances are refused, naming both (**E3005**; **E2028** at a conditional expression, **E3059** at a `try`). A
variable, field or collection that already holds open messages is not changed, and takes no message of an instance
(**E3005**). A closure written among the parts is typed by the result they join at; a variable that holds one is not.

### Where Clauses

`where` constrains a type parameter to conform to interfaces, which lets the body call their methods:

```maxon
typealias Code = int(i64.min to i64.max)

interface Digest
	function digest() returns Code
end 'Digest'

type Tagged uses T where T implements Digest
	export var item as T

	export static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function itemDigest() returns Code
		return item.digest()
	end 'itemDigest'
end 'Tagged'
```

- Several interfaces on one parameter: `where T implements Hashable and Equatable`.
- Several parameters: `where K implements Hashable, V implements Cloneable`.
- An instantiation whose argument does not conform is **E3017** (`Type 'X' does not satisfy constraint
  'Digest' required by type parameter 'T' of 'Tagged'`). Each written `Base with Args` is judged once, where it
  is written: at a `typealias`'s name, at the base name of an instance written inside its arguments
  (`typealias Tallies = Array with (Map with (Unhashable, Tally))` reports at `Map`), at a literal, or at a bare
  generic name that the enclosing generic type binds. An alias used as an argument is judged only at its own
  declaration.
- `sendable` and `isolated` are **region bounds**: `where T implements sendable` admits a type argument whose values
  may cross between threads, a plain value (a scalar, `String`, `Character`, `cstring`, an enum, a record packed in a
  word), a service handle or `frozen with` data that can be shared and is not `noncopyable`; `where T implements
  isolated` admits a plain value, a service handle or a `noncopyable` type. The word is the bound whatever the program
  declares, so an interface of either name bounds nothing. A type parameter meets one only where its own type's `where`
  declares it. Each written `Base with Args` is judged against them at the sites above, a typealias that a body, an
  extension or a conformer gives (`Pool with Digits.Items`) included, and an argument that fails is **E3215** there. Only
  a generic type's own `where` writes one: a function's, a method's or an extension's is **E3215**.
- A region bound on an argument over an interface's associated type (`Pool with Item`, in the interface or in an extension of
  it) is judged for each conformer, where a module sees the conformer and the extension together. It is judged too at each
  call of a method that an extension adds, at the type the call's receiver binds `Item` to, with **E3215** at the call: for
  what the method writes, for the typealiases it names (a type written `Owner.member` names `Owner` too), and for the added
  methods it calls. Where methods call one another and a call among them passes a type argument on in another place than its
  own, or wrapped or replaced, what the called method holds over the changed types is judged at that call, where an
  associated type carries no bound. A `for` (its
  `createIterator`, `current` and `advance`), an interpolation (its `toString`) and a call written out are judged alike,
  whether or not the module that makes the call names the conformer's module. A failure already reported at the conformer is
  not reported again at a call on it. Bind `Item` to a value, a service handle or a `frozen with` type to meet `sendable`.
- A constraint can bind an associated type: `where S implements Cursor with E`.
- In the body, `T.member` reaches a member through the parameter, whatever top-level type or alias shares
  its spelling. A `static` requirement dispatches on a concrete type, so calling one through `T`
  (`T.make()`) is **E3116**, and naming one without its call is **E2078**. An instance requirement called
  through `T` (`T.id()`) and an undeclared member are **E2073**: call an instance requirement on a value of
  type `T`.

### Generic Functions

A free function or a `static` method declares type parameters with `uses` after its parameter list, and
constrains them with `where` at the end of the declaration line. So does an instance method of a type that has no type
parameters, and one that an [extension of an interface](#interface-extensions) adds, which a call on a value infers
beside what the receiver gives:

```maxon
typealias Score = int(0 to 100)

function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function main() returns ExitCode
	print("{larger(30 as Score, b: 70)} {larger("pear", b: "apple")}\n") // 70 pear
	return 0
end 'main'
```

A call infers `T` from the arguments whose parameters are declared `T`:

- Arguments of one alias give that alias. An argument with no alias (a literal, arithmetic over literals)
  adopts the other arguments' alias. Two different aliases give their nearest common ancestor under
  [`implements`](/docs/language/ranged-typealiases/#subtypes-with-implements), and two with none are **E3180**.
- A type parameter binds a number, `String`, `bool`, `Character`, a typealias, a record or an enum; any
  other argument is an error. A type parameter no parameter is declared with is **E3179**.
- An inferred type that does not conform to a `where` interface is **E3017**.

Each distinct inferred type compiles its own copy of the function in the declaring file, and the body is
checked against that type. Every integer and float type, every alias of one, `String`, `bool` and
`Character` conform to `Equatable` and `Comparable` (see [Primitive Conformances](/docs/language/types/#primitive-conformances)),
and a record that implements `Comparable` is ordered by `<`, `>`, `<=` and `>=` through its `compare`.

A copy may call its argument type's `where` requirements — `compare`, `equals`, any method of the
constraining interface, and a method an extension of that interface declares — whatever their visibility,
because the caller granted the conformance by passing the type. The grant reaches a closure written inside
the copy too. The calls the language makes on the author's behalf over a value of a type parameter —
interpolation's conversion to text (`"{a}"`, `"{a:q}"`), a record's `==` and `<`, and the iteration a `for`
performs — are judged for the caller that instantiated the copy, so a generic declared in another file, such
as `Expect.equal`, accepts the caller's unexported type. Every other member of the type, and a `match`,
accessor or `.rawValue` the body writes over a value of it, needs ordinary visibility from the declaring
file. A generic
function is itself visible like any function: an unmarked one called from another directory is **E3008**.

A generic function and a non-generic one of the same name in one directory are two declarations of one name
(**E3006**); name each its own.

A generic body is checked against the bound of `T` only, so it never reassigns a parameter declared `T`,
marked `mutates` or not (**E2013**, `'item' is a generic parameter and cannot be reassigned; return the new
value`); see [Parameter Passing](/docs/language/functions/#parameter-passing).

A `var` of type `T` in a generic body owns its value and moves like any owned value of a concrete type
(see [Moves and Sharing](/docs/language/ownership-and-borrowing/#moves)): `var b = a`, `let b = a` and `b = a` out of an owned `var a` move
it, and reading `a` afterwards is **E3102** at every instantiation. Read the new name,
bind from the original value again, or `clone()` where both names must stay live.

### Associated Types

An interface can declare associated types with `uses`; a conforming type binds them with `with`:

```maxon
typealias Slot = int(0 to u64.max)

typealias Score = int(i64.min to i64.max)

interface Container uses Element
	function at(index Slot) returns Element
end 'Container'

type Scores implements Container with Score
	export var base as Score

	static function create(base Score) returns Self
		return Self{base: base}
	end 'create'

	function at(index Slot) returns Score
		return try base + (index as Score) otherwise panic("overflow")
	end 'at'
end 'Scores'
```

Several associated types bind positionally: `implements Iterable with (Entry, MapIterator)`. A method
whose types disagree with the binding is **E3016**. A `with` that gives an interface another number of arguments than
its `uses` declares, none included, is **E2056**, and any at all where it declares none is **E2055**: an
interface with no `uses` takes no `with`. An interface that
takes the argument of the generic one it extends declares the parameter and passes it on, `interface
BidirectionalIterator uses Element extends Iterator with Element`, and a type that implements it implements the parent
at the same argument. A generic interface named bare after `extends` or `implements` is **E2056**, whatever the
interface that names it declares: `'Iterator' declares 1 type parameter(s) and is given 0: write 'Iterator with Element'`.

### Parameterized Existentials

An alias over an interface with its associated types bound — `typealias IntegerSeq = Seq with Integer` —
is a value type that holds **any** conforming value and dispatches at run time:

```maxon
typealias Integer = int(i64.min to i64.max)

interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

type Upto implements Seq with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{pos: 1, limit: limit}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'

	export function advance(mutates self) throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'Upto'

typealias IntegerSeq = Seq with Integer

function total(mutates source IntegerSeq) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("overflow")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	var seq = Upto.create(4) as IntegerSeq
	print("{total(seq)}\n") // 10
	return 0
end 'main'
```

The `with` arguments are a claim checked against every conformer that reaches the existential; a conformer
binding the associated type differently is an error.

### The `Self` Type

Inside a type, interface or extension body, `Self` names the enclosing type. It is legal in signatures
(`returns Self`), in literals (`Self{...}`), and as the base of a member expression: `Self.create(…)`,
`Self.someCase`, `Self.MAX` mean exactly what the type's own name would. `Self` outside a type declaration
is **E2015**.

Inside `type Box uses T`, `Self` or `Box` written as a type argument is the instance over the type's own
parameters, `Box with T`. A member `typealias Peers = Array with Self` is therefore one type per
instantiation: an `IntBox`'s `Peers` is an `Array with IntBox` and is **E3005** where a `FlagBox`'s is
expected, and an element read out of it is a `Self`.

### Extension Targets

`extension Name` names a declared `type`, `enum`, `union` or `interface`, or a primitive. A name that
declares none of these is refused: an unknown name is
**E3011**, and a `typealias` is **E2015**, to be replaced
by the declaration it names. An extension of an `enum` or a `union` adds methods and may declare
`implements`; see [Enum Methods](/docs/language/enums-unions/#enum-methods).

The target is `int` or a name, with its module in front where another module declares the type, and takes no `with`: an
extension of a generic type extends every instance of it (`extension Array`), and a `where` limits its methods to the
instances whose type arguments meet it. A `with`, an `int(...)` range, a tuple, a function type or `Self` after `extension`
is a syntax error (**E2010**).

### Interface Extensions

`extension InterfaceName` adds methods to **every** type that conforms to the interface, with one
implementation:

```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

extension Shape
	function doubledArea() returns Tally
		return try self.area() * 2 otherwise 0
	end 'doubledArea'
end 'Shape'
```

- `self` is the conforming value; the extension may call any requirement of the interface, including one a
  conformer implements with an unexported function.
- Associated types resolve to each conformer's binding. A member may take or return an associated type a
  conformer binds to an interface: for that conformer the parameter or result is held at the interface,
  as in a plain function declared with it.
- A conformer's binding of an associated type to an interface is **E2015** where an extension of the
  interface holds that associated type in a one-word slot. A container element (`typealias ItemArray = Array with Item`)
  is **E2015** at the conformer's binding (`type Impl implements Source with Named`); a function type's
  parameter or result and a tuple element are **E2015** at the extension's alias. Each is reported once,
  however many bodies use the alias. The standard library's extensions count:
  `extension Iterable` holds `Element` as a container element (`ElementArray`) and as a function type's
  parameter (`ElementTransform`, `ElementPredicate`), so a conformer that binds `Element` to an interface
  is **E2015** at that binding and at the library's alias. Bind a concrete type that implements the
  interface.
- Extensions of a parent interface apply to types conforming to a derived one.
- An extension's member is a default. A conforming type that declares the member keeps its own, and so does
  a conforming type the compiler supplies the member to, which for a `type` is its `clone`. The compiler's
  member is the one every call reaches, whatever layer declares the extension and whatever layer declares
  the type. A conformer the compiler supplies nothing to takes the default. An `enum` and a `union` take the
  defaults as a `type` does, and the members the compiler supplies them outrank a default of the same
  name: the `hash` and `equals` of a payload-free enum that declares none of its own, and the
  [members read on the enum or union's name](/docs/language/enums-unions/#enum-properties): the lookups `fromName` and `fromRawValue` and
  the lists `allCases` and `allCaseNames`. Those are the compiler's alone: an enum that declares its own of
  any of the four, or a union that declares its own `fromName` or `allCaseNames`, as a method or a static let,
  in its body or in an extension, is **E3006**. A method, static let, field or nested typealias named
  `clone` also conflicts with the compiler's member.
  A lookup meets an interface's `static` requirement of its name when the requirement declares the lookup's
  signature, `static function fromName(name String) returns Self throws __EnumLookupError` (a raw value in
  place of the `String` for `fromRawValue`); a requirement of that name with any other signature is
  **E3016**, and so is a `static` requirement of a list's name, since a list is read and never called.

### Conditional Extensions

A `where` clause restricts an extension to conformers whose associated types satisfy it. With the `Seq`
interface above:

```text
extension Seq where Element implements Equatable
	function has(mutates self, target Element) returns bool
		for item in self 'loop'
			if item == target 'found'
				return true
			end 'found'
		end 'loop'

		return false
	end 'has'
end 'Seq'
```

`has` is available on an `Upto` because `Integer` is `Equatable`. Several constraints on one
parameter join with `and`: `where Key implements Hashable and Equatable`.

The method belongs to the conformers that satisfy the clause; calling it on any other is **E4006**, which
names the unmet constraint. A conformer that declares its own method of that name calls its own, whether
its binding satisfies the clause or not.

### Conditional Interface Conformance

An extension can also add a conformance under a condition:

```text
extension Array implements Hashable, Equatable where Element implements Hashable and Equatable
	function hash() returns HashValue
		// ...
	end 'hash'

	function equals(other Self) returns bool
		// ...
	end 'equals'
end 'Array'
```

The constraint is checked wherever an instantiation is created: an explicit typealias
(`typealias IntArr = Array with Integer`), a bracketed literal (`[1, 2]`, `["a": 1]`), or a static factory
call on the bare generic name (`Box.create("hi")`). If `Integer` is `Hashable` and `Equatable`, `Array with
Integer` is too and can be a `Map` key; if not, an instantiation used where the conformance is required is
**E3017**.

### Extensions Over Primitives

`extension int`, `extension float` and `extension bool` add methods to a primitive, and may declare
conformances. Inside, `self` is the value and `Self` the primitive: for `int`, the integer type of the receiver (a
`Port` where the method is called on a `Port`, so `other Self` takes a `Port` and `returns Self` gives one back). The body
is checked once for every integer type, so it compares `self`, writes it in an interpolation and converts it with `as`,
and takes no arithmetic on it (**E2004**): convert it first.

```maxon
typealias Integer = int(i64.min to i64.max)

extension int
	function doubled() returns Integer
		let value = try self as Integer otherwise panic("out of range")
		return try value * 2 otherwise panic("overflow")
	end 'doubled'
end 'int'

function main() returns ExitCode
	let n = 21
	print("{n.doubled()}\n") // 42
	return 0
end 'main'
```

A constant that a method is called on (`limit.toString()`), or that is boxed as an interface value, is a value of the
64-bit word its number takes: the signed word up to `i64.max`, the unsigned word past it. That word is the `Self` a method
of an extension of an interface binds, so with `let limit = u64.max - 5`, a `Self` parameter of such a method takes `limit`
and refuses `-1` (**E3005**).

A `hash`, `equals`, `compare`, `toString`, `clone` or `fromString` the primitive already has is
**E3006** at its name in such an extension; a member it
lacks, `hash` for `bool` say, is yours to declare. An extension body cannot declare stored `var`/`let` members
(**E2015**).

## Tuples

A tuple is a fixed-size, ordered group of values that may have different types. Tuples are written with
parentheses, both as values and as types.

```maxon
typealias Amount = int(i64.min to i64.max)

function sum(t (Amount, Amount)) returns Amount
	return try t.0 + t.1 otherwise 0
end 'sum'

function makePair(a Amount, b Amount) returns (Amount, Amount)
	return (a, b)
end 'makePair'

function main() returns ExitCode
	var t = makePair(0, b: 0)
	t.0 = 20
	t.1 = 22
	print("{sum(t)}\n") // 42
	let mixed = (42, "hello")
	print("{mixed.0} {mixed.1}\n") // 42 hello
	let (x, y) = makePair(10, b: 32)
	print("{x} {y}\n") // 10 32
	return 0
end 'main'
```

### Literals and Element Access

- `(a, b)` builds a tuple; a tuple has at least two elements. `(expr)` is just a parenthesized expression.
- Elements are read and written by position: `t.0`, `t.1`, `t.2`.
- A tuple type in a signature is a parenthesized type list: `(Amount, String)`. It can also be named:
  `typealias Span = (Amount, Amount)`.
- A tuple literal written where a tuple type is declared — a parameter, a field, a variable, a return, an
  element of a typed array literal, a `match` or ternary arm, or an element of an enclosing tuple — takes
  that type's element types, so a closure literal as an element takes the declared function type.
- Each element keeps its own alias, so a tuple type is its element aliases in order: `(Tally, Tally)` and
  `(Score, Score)` are two types even over one range, an element is checked against its alias's range,
  and an element of an unsigned alias stays unsigned through a parameter, a nested tuple or a destructuring.

### Destructuring Declarations

`let (a, b) = expr` and `var (a, b) = expr` bind each element to a new name. `_` discards an element:

```maxon fragment
let (first, _) = makePair(1, b: 2)
```

### Tuple Assignment

A tuple pattern on the left of `=` assigns to existing `var`s, and may declare new names in the same pattern:

```maxon fragment
var p = 0 as Amount
var q = 0 as Amount
(p, q) = makePair(1, b: 2) // both existing
(p, let r) = makePair(3, b: 4) // p existing, r newly declared
(q, _) = makePair(5, b: 6) // discard the second element
```

- A name without `var`/`let` must already be a `var`; a `let` target is **E2013**.
- The number of names must match the element count (**E3005**).

### Destructuring in For Loops

A `for` loop over tuples can destructure each one — a `Map` yields `(key, value)` pairs:

```maxon
function main() returns ExitCode
	let ages = ["ada": 36, "alan": 41]
	var total = 0 as Count
	for (_, age) in ages 'loop'
		total = try total + age otherwise panic("overflow")
	end 'loop'
	return 0
end 'main'
```

### Tuple Casts

`t as T` between two tuple types converts element by element, and each element converts exactly as
`element as T` would, with the same refusals and diagnostics. That covers an integer element fitting its
column's range, an integer element into a float column, a float element fitting a float column, an element
boxed into an interface or widened into an interface handle, a function element recast to another function
shape, an interface element recovered into a type that implements it, and a nested tuple element, which
converts the same way. So `(1, 2, big) as MyTriple` is **E3005** when the constant `big` is outside an
element's range, a value computed at run time can fail there (so it needs a `try`), and
`(Color, Wide) as (Wide, Wide)` is **E3009**, as `Color.green as Wide` is. A recovery fails with `CastError`
as the scalar recovery does, so it needs a `try`.

An element whose two types denote the same type, such as an alias spelled from two modules over one range,
only rebrands and is not converted.

A cast takes its operand, as `let` does, whatever the operand's form and at any depth, a tuple as a scalar
alike. A cast that converts an element converts the operand it took and makes no copy of it, and
a cast whose every element only rebrands gives the operand's value, moved. A cast between two brands of one
place reads it and takes nothing. A number is copied when it is consumed, so casting a number leaves its source
usable. After a cast that converts an element the source cannot be used (**E3102**, use after move), and a
borrowed tuple cannot be cast (**E3900**). The fix for both is to cast a copy, `t.clone() as T`, so a write
through either name reaches only that name's tuple:

```maxon
typealias Small = int(0 to 100)

typealias Big = int(0 to 100000)

typealias SmallPair = (Small, Small)

typealias BigPair = (Big, Big)

function main() returns ExitCode
	var wide = (1 as Big, 2 as Big)
	let narrow = try wide.clone() as SmallPair otherwise panic("out of range")
	wide.0 = 5000
	print("{narrow.0}\n") // 1
	let small = (1 as Small, 2 as Small)
	var widened = small.clone() as BigPair
	widened.1 = 70000
	print("{small.1}\n") // 2
	return 0
end 'main'
```

- A cast that can fail (an element that may not fit, or a recovery) runs every one of those tests on the whole
  operand before it converts or moves any element. When one fails, an owned local that is the whole operand
  keeps its value, and any other operand is dropped.
- A cast whose every element only rebrands converts nothing: it gives the operand's value, moved as binding a
  place does. No cast copies, and none shares a record.
- A cast written on a tuple literal (`(a, b) as T`) checks each element as `element as T` does, and builds
  the literal as the target type. A constant element out of range is **E3005**, and a literal enum case
  into an integer column is **E3009**, as `Color.green as Wide` is.
- The two tuples have the same number of elements: `(a, b) as (A, B, C)` is **E3009** (`a tuple converts
  only to a tuple with the same number of elements`).
- A cast neither freezes nor thaws an element. A cast between `T` and `frozen with T`, at any depth, is
  **E3005** as an assignment between them is, and its message names the fix: `freeze(x)` or `thaw(x)`.

### Memory Semantics

A tuple is a record with one owner, like a `type`. Assigning a tuple moves it, and so does a cast between tuple
types, which builds a new one only when an element converts (see [Tuple Casts](#tuple-casts)); a tuple holding
managed values (strings, records) releases them when its owner drops it. A tuple whose every element is a
word with nothing to drop (an integer, a float, a `bool`, an enum) is held in place, whatever its length, and
allocates nothing: a function that returns one writes its words to an area in its caller's frame, whether or
not the function throws, and every holder that keeps the value copies the words. A tuple with any other
element is a heap record, and so is the result of an `async` call, whose caller has no frame to lend.
