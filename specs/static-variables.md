---
feature: static-variables
status: experimental
keywords: [static, let, global, module, type]
category: language
---
# Static Members and Top-Level Bindings

## Documentation

### Top-Level `let` Declarations

A top-level binding is a `let`. A module-level `var` and a `static var` do not exist (`specs/module-var-removed.md`): mutable state belongs in a local `var`, a record or a service. A top-level `let` whose value is decided at compile time is image data and lives in read-only memory.

#### Syntax

```maxon
let LIMIT = 100

export let Greeting = "hello"
```

#### Features

- **Runtime storage**: A value decided at compile time is image data; any other is built before `main`
- **Initialization**: Every initializer runs before `main`, exactly once, in dependency order, whether or not anything reads the binding (`specs/lazy-static-observable.md`)
- **Type inference**: Type is inferred from the initializer
- **Export support**: Use `export let` to make bindings available to other modules

#### Initializer Requirements

A top-level `let` initializer is any expression a function body accepts, parsed by the body's
expression parser with the same meaning and the same diagnostics. A scalar binding must have a value known at
compile time (E2045 names a call of a non-generic function that returns one; any other call is E3220). A record whose value is decided at compile time is
laid down as read-only data. A struct
literal is refused at file scope (E3076); inside a `type` body a static member may be initialized by a struct
literal of that type (`specs/lazy-static.md`). An initializer calls nothing but a literal factory, a `create` of an `Array` or a `FixedArray` and a case of a union (E3220 otherwise), so what a call may reach is not a question for it.

A top-level `let`'s record is a constant, and a write to it is refused wherever it is attempted. Calling a method that
writes its receiver on it, or on a field of it, is E2013; passing it, or a field of it, to a parameter the callee takes
`mutates` is E2013; assigning to the binding is E2013. A `var` bound to the whole record holds a copy, which may be
written. Binding a field of it to a `var` is E3901: the field is part of a value built where it is read, so
`.clone()` makes the copy. A function cannot hand the record back as a `frozen with T` result, since it is no frozen
value (E3005), and a write through a `var` bound to a frozen result is E3197.

### Static Fields in Types

Types can have static fields that are shared across all instances. A static field is written `static let`.

#### Syntax

```maxon
typealias Score = int(i64.min to i64.max)

type Counter
	static let MAX = 100 // Static field
	export var value as Score // Instance field

	static function create(value Score) returns Self
		return Self{value: value}
	end 'create'
end 'Counter'
```

#### Features

- **Shared storage**: One copy exists for the type, not per instance
- **Direct access**: Access via `TypeName.fieldName` syntax
- **Static let**: Immutable (E2013 on assignment); image data when its value is decided at compile time, otherwise built before `main` (same as top-level `let`)
- **Initializer**: The top-level initializer grammar above, plus a struct literal of the declaring type

#### Access Patterns

```maxon
function main() returns ExitCode
	var c = Counter.create(10) // Create instance
	c.value = 20 // Access instance field
	print("{c.value} {Counter.MAX}") // Access static field
	return 0
end 'main'
```

## Tests

<!-- test: static-let-basic -->
```maxon
type Config
	static let MAX_SIZE = 42
end 'Config'

function main() returns ExitCode
	return Config.MAX_SIZE
end 'main'
```
```exitcode
42
```

<!-- test: static-let-multiple-types -->
```maxon
type TypeA
	static let value = 32
end 'TypeA'

type TypeB
	static let value = 10
end 'TypeB'

function main() returns ExitCode
	return TypeA.value + TypeB.value
end 'main'
```
```exitcode
42
```

<!-- test: static-and-instance-fields -->
```maxon

typealias Integer = int(i64.min to i64.max)

type Thing
	static let base = 2
	export var id as Integer

	static function make(n Integer) returns Thing
		return Thing{id: n}
	end 'make'
end 'Thing'

function main() returns ExitCode
	let a = Thing.make(10)
	let b = Thing.make(20)
	return try Thing.base + a.id + b.id otherwise panic("out of range")
end 'main'
```
```exitcode
32
```

### A static member IS a top-level binding whose name carries a dot

the compiler makes `static let MAX = 100` inside `type Config` a top-level binding named `Config.MAX`.
Everything below follows from that one sentence rather
than from machinery of its own: per-type identity is the qualifier, the initializer obeys the top-level
initializer grammar exactly, a `static let` refuses a write through the same E2013 door a file-scope `let`
does, and a static member takes no slot in the instance layout because it never joins one.

<!-- test: error.static-let-reassign -->
Assigning to a `static let` is E2013, in the same words a top-level `let` gets
(`top-level-let-scalar-reassign-error`) and naming the qualified binding the author actually wrote.
```maxon
type Config
	static let MAX_SIZE = 42
end 'Config'

function main() returns ExitCode
	Config.MAX_SIZE = 7
	return Config.MAX_SIZE
end 'main'
```
```maxoncstderr
error E2013: <fragment>:7:2: 'Config.MAX_SIZE' is a let and cannot be reassigned
```

<!-- test: error.static-member-undeclared -->
⭐ **THE NEGATIVE CONTROL FOR THE STATIC-MEMBER ARM**: a member the type never declared must NOT be
claimed by it. The declaring type is right there, so a probe keyed on the BASE alone would have taken this
and then had no binding to read; keying on the QUALIFIED name is what makes the arm decline.

Declining is not the same as falling through to the numeric-bound reading. The base is a `type` the
author declared, so the honest sentence is about that type's static roster rather than about `min` and
`max` — words for a base this program does not have. The refusal names the MEMBER token, which is the
name that is missing.

```maxon
type Config
	static let MAX_SIZE = 42
end 'Config'

function main() returns ExitCode
	return Config.MIN_SIZE
end 'main'
```
```maxoncstderr
error E2073: <fragment>:7:16: type 'Config' has no static member named 'MIN_SIZE'
```

<!-- test: static-let-cross-file -->
Cross-file: the storage key is the qualified name and nothing else, so an `export static let` read from
another file resolves through the very probe an `export let` at file scope does. This is where a
name-keying mistake would show — a key that carried the declaring FILE would make the reader's lookup
miss, and one that dropped the type would make two types' `MAX_SIZE` one slot.
```maxon
// --- file: api/limits.maxon
export type Config
	export static let MAX_SIZE = 40
	export static let used = 2
end 'Config'

// --- file: app/main.maxon
function main() returns ExitCode
	return api.Config.used + api.Config.MAX_SIZE
end 'main'
```
```exitcode
42
```

<!-- test: error.static-binding-in-an-extension -->
An `extension` body declares no storage. Its members are re-parsed once per conforming type, so a binding
written there has no declaration to belong to — and the declaration sweep, which is what builds the
conformer list, cannot know that list while it is reading the extension. Refused at the keyword rather
than admitted into a slot the sweep never recorded.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged
end 'Tagged'

type Widget implements Tagged
	export var v as Integer
end 'Widget'

extension Tagged
	static let LIMIT = 4

	function tag() returns Integer
		return 1
	end 'tag'
end 'Tagged'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/static-variables/error.static-binding-in-an-extension.maxon:12:9: Unsupported: a `static let` in an extension of the interface 'Tagged' — such an extension adds methods to the values of the types that implement 'Tagged', and a static belongs to no value; declare it in each type, or make it a function
```

### A static member's initializer is the TOP-LEVEL initializer grammar, not a subset of it

Nothing about a static member's initializer is its own: it is read by the body's expression parser, as
though written inside its type's body, so every form a file-scope `let`/`var` admits a static member admits,
and every form it refuses a static member refuses in the same words. In particular the initializer is **not
restricted to literals** — a user static FACTORY CALL is built by `__module_init` before `main` exactly as
`top-level-factory-globals.md` describes it, and a managed one is released by `__maxon_global_cleanup`
(these cases are leak-gated: a missed drop is exit 101).

⭐ **THE ONE FORM WHOSE ANSWER DEPENDS ON *WHICH* BODY THE BINDING WAS DECLARED IN IS A STRUCT LITERAL**, and
that is E3076's ordinary constructor restriction rather than a rule of the initializer grammar. A static
member is written inside the `type` body that declares it, so `static let origin = Pair{a: 1, b: 2}` inside
`type Pair` is admitted for the same reason `Self{…}` is admitted in a method; the identical initializer at
FILE scope is written inside no type body and stays refused. `specs/lazy-static.md` holds the cases for both
halves.

⛔ **A STRUCT LITERAL IS NEVER REFUSED FOR STANDING IN AN INITIALIZER.** Every refusal it meets there is one
the same literal meets in a method body: E3076 for the wrong body, and the field refusals the sections below
pin.

### A struct-literal initializer's field refusals are the LITERAL's own, not the initializer grammar's

The construction reaches the same three deciders a literal written in a method body reaches — the field
roster, the "every slot must end up initialized" rule and the constructor restriction — so a bad field is
refused for what is wrong with it rather than for standing in an initializer.

⚠ **THE TWO CASES BELOW ARE HERE, AND NOT IN `specs/lazy-static.md`, BECAUSE THEY ARE PINNED AGAINST
the compiler's OWN WORDING OF THESE TWO DIAGNOSTICS** — which is the arrangement `error.static-let-reassign`
above already makes for E2013, and for the same reason.

<!-- test: error.static-struct-literal-unknown-field -->
```maxon
typealias Count = int(0 to u64.max)

type Pair
	export var a as Count
	export var b as Count
	static let origin = Pair{a: 1, b: 2, c: 3}

	static function get() returns Pair
		return Pair.origin
	end 'get'
end 'Pair'

function main() returns ExitCode
	let p = Pair.get()
	print("{p.a} {p.b}")
	return 0
end 'main'
```
```maxoncstderr
error E3018: specs/static-variables/error.static-struct-literal-unknown-field.maxon:7:39: type 'Pair' has no field named 'c'
```

<!-- test: error.static-struct-literal-missing-field -->
```maxon
typealias Count = int(0 to u64.max)

type Pair
	export var a as Count
	export var b as Count
	static let origin = Pair{a: 1}

	static function get() returns Pair
		return Pair.origin
	end 'get'
end 'Pair'

function main() returns ExitCode
	let p = Pair.get()
	print("{p.a} {p.b}")
	return 0
end 'main'
```
```maxoncstderr
error E3086: specs/static-variables/error.static-struct-literal-missing-field.maxon:7:26: Field 'b' of type 'Pair' is not initialized (provide in literal, add a default value on the declaration, or assign via self.field in a static factory)
```

<!-- test: error.struct-literal-missing-field-in-a-static-method -->
The same literal in a static method's body, reported at the same token, its opening brace.
```maxon
typealias Count = int(0 to u64.max)

type Pair
	export var a as Count
	export var b as Count

	static function get() returns Pair
		let origin = Pair{a: 1}
		return origin
	end 'get'
end 'Pair'

function main() returns ExitCode
	let p = Pair.get()
	print("{p.a} {p.b}")
	return 0
end 'main'
```
```maxoncstderr
error E3086: <fragment>:9:20: Field 'b' of type 'Pair' is not initialized (provide in literal, add a default value on the declaration, or assign via self.field in a static factory)
```

### A struct-literal initializer's field must suit the slot it fills

The tag comparison is what makes the STORE right: a pointer written into a scalar slot reads back as a
number, and a number written into a managed one is a wild pointer. The range half is the body's: a constant
field value outside the field's range is refused at compile time, as the same literal in a function body is.

<!-- test: error.static-struct-literal-field-type-mismatch -->
```maxon
typealias Count = int(0 to u64.max)

type Pair
	export var a as Count
	export var b as Count
	static let origin = Pair{a: "hi", b: 2}

	static function get() returns Pair
		return Pair.origin
	end 'get'
end 'Pair'

function main() returns ExitCode
	let p = Pair.get()
	print("{p.a} {p.b}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.static-struct-literal-field-type-mismatch.maxon:7:27: cannot assign a value of type 'String' to field 'a' of 'Pair', which holds 'Count'
```

<!-- test: error.static-struct-literal-field-out-of-range -->
```maxon
typealias Percent = int(0 to 100)

type Pair
	export var a as Percent
	static let origin = Pair{a: 500}

	static function get() returns frozen with Pair
		return Pair.origin
	end 'get'
end 'Pair'

function main() returns ExitCode
	let p = Pair.get()
	print("{p.a}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.static-struct-literal-field-out-of-range.maxon:6:27: Value 500 is outside the range of 'Percent' (int(0 to 100))
```

### The slot a field's constant must suit is the one the field DECLARES, never the width it is STORED at

⛔ **A STORE WIDTH IS A LOSSY PROJECTION OF A TYPE, AND TWO SLOT KINDS PROJECT ONTO A BARE MACHINE WORD.** A
declared `enum`/`union` field stores its tag in one word and an `interface`-typed field accesses each half of
its fat pointer as one word, so a check written against the WIDTH sees `int` at both and admits any integer
constant. Neither admission is a refusal the language makes anywhere else: the same two literals written in a
method BODY are refused.

The two cases below are pinned against the compiler's own wording, for the reason the pair above is.

<!-- test: error.static-struct-literal-enum-field -->
```maxon
typealias Count = int(0 to u64.max)

enum Color
	red
	green
	blue
end 'Color'

type Paint
	export let c as Color
	export let n as Count
	static let one = Paint{c: 7, n: 1}

	static function get() returns Paint
		return Paint.one
	end 'get'
end 'Paint'

function main() returns ExitCode
	let p = Paint.get()
	print("{p.n}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.static-struct-literal-enum-field.maxon:13:25: cannot assign a value of type 'int' to field 'c' of 'Paint', which holds 'Color'
```

An `interface`-typed field is a widening site at module scope exactly as it is in a function body:
`__module_init` stores the conformer and, beside it, the address of its witness table, which the field's
declared interface names. Such a record is never laid down as image data, because that second word is an
address only the lowering can name.

<!-- test: static-struct-literal-interface-field-built-by-a-literal-factory -->
A `static let` record whose interface field is filled by `Square.create(4)`: the call of a literal factory is the literal `Square{side: 4}` widened to `Sized`, so the field answers `size()` as 16 beside the tag 77.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Sized extends Copyable
	function size() returns Integer
end 'Sized'

type Square implements Sized
	export let side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function size() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'size'
end 'Square'

type Holder
	export let s as Sized
	export let tag as Integer
	static let one = Holder{s: Square.create(4), tag: 77}

	static function get() returns Holder
		return Holder.one
	end 'get'
end 'Holder'

function main() returns ExitCode
	let h = Holder.get()
	print("{h.s.size()} {h.tag}")
	return 0
end 'main'
```
```stdout
16 77
```
```exitcode
0
```

<!-- test: error.a-static-let-record-holding-an-interface-that-is-not-copyable-is-refused -->
<!-- tier: stdlib/core -->
A `static let` record with a `Hashable` field is refused (E3918): a constant is read any number of times, so each read clones its record, and `Hashable` does not extend `Copyable`, so the field may hold a value that cannot be cloned. The case is staged in `stdlib/core`, where `hashString` is visible, so the refusal of the constant is the only diagnostic.
```maxon
type Holder
	export let key as Hashable
	static let one = Holder{key: "ab1cd"}

	static function get() returns frozen with Holder
		return Holder.one
	end 'get'
end 'Holder'

function main() returns ExitCode
	let h = Holder.get()
	print("{h.key.hash() == hashString("ab1cd")}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3918: <fragment>:4:13: constant 'Holder.one' has type 'Holder', which is not Copyable, and a constant is read any number of times: 'Holder' holds 'Hashable' in its field 'key'; a 'Hashable' value holds a value of any type that implements 'Hashable', which need not be Copyable; declare 'interface Hashable extends Copyable', so that only a Copyable type implements it
```

<!-- test: error.static-struct-literal-interface-field-non-conformer -->
A value that does not conform to the interface of a field is refused in the record literal of a `static let` as it is in a body.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Sized extends Copyable
	function size() returns Integer
end 'Sized'

type Holder
	export let s as Sized
	export let tag as Integer
	static let one = Holder{s: 5, tag: 77}

	static function get() returns Holder
		return Holder.one
	end 'get'
end 'Holder'

function main() returns ExitCode
	let h = Holder.get()
	print("{h.s.size()} {h.tag}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:19: cannot assign to field 's' of 'Holder': type 'int' does not implement interface 'Sized'
```

<!-- test: static-let-initialized-by-a-literal-factory-of-another-type -->
The initializer of a `static let` calls `Row.create(42)`, a literal factory of another type: the call is the literal `Row{n: 42}` filled by its argument, so `Cache.head.n` reads 42.
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

type Cache
	static let head = Row.create(42)
end 'Cache'

function main() returns ExitCode
	print("{Cache.head.n}\n")
	return 0
end 'main'
```
```stdout
42
```
```exitcode
0
```

<!-- test: static-managed-members -->
A `String` static and an array static in one type: both materialize once before `main`, both are read
through their qualified names, and both are freed at exit.
```maxon
type Names
	static let GREETING = "hi"
	static let items = FullRangeIntArray from [1, 2, 3]
end 'Names'

function main() returns ExitCode
	print("{Names.GREETING}{Names.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hi3
```

<!-- test: error.static-let-array-mutate -->
A receiver-writing method on a `static let` array is refused (E2013): the array is a constant, so `pop` has no variable to write, whichever name reaches it. Were it accepted, the `pop` would take the last element out of the constant and the count read after it would be 2, not 3.
```maxon
type Cache
	static let xs = [1, 2, 3]
end 'Cache'

function main() returns ExitCode
	let v = try Cache.xs.pop() otherwise 0
	print("{v} {Cache.xs.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/static-variables/error.static-let-array-mutate.maxon:7:14: 'xs' is a module-level let, so the 'mutates' parameter 'self' cannot change it; bind a copy to a `var` and change that
```

<!-- test: top-level-let-enum-initializer-cross-file -->
Cross-file: enum defined in one file, top-level `let` initialized with it in another.
```maxon
// --- file: api/defs.maxon
export enum CpuArch
	x64
	arm64
	wasm32
end 'CpuArch'

// --- file: app/main.maxon
let currentCpu = api.CpuArch.x64

function main() returns ExitCode
	let result = match currentCpu 'check'
		x64 gives 42
		arm64 gives 1
		wasm32 gives 2
	end 'check'
	return result
end 'main'
```
```exitcode
42
```

### An array binding has STORAGE

A top-level array is a HEAP record with a `.data` pointer slot, built by `__module_init` before `main`
and released by `__maxon_global_cleanup` after it. A `let` refuses the write, both at an assignment (E2013)
and at a receiver-writing method (E2013).

A never-mutated `let` array is NOT promoted to an immortal shared static record: an `Array`'s own methods
rewrite its record (a `push` detaches the buffer by writing `buffer@0`/`capacity@16`/`length@8`), and a
`.rdata` record cannot be written — so immortality would need an enforced never-mutated guarantee and a
real COPY promotion for `var b = <borrowed array>`, neither of which exists. Heap is what can be
stated truthfully.

<!-- test: top-level-let-array-literal -->
```maxon
let NUMS = [10, 20, 30]

function main() returns ExitCode
	let a = try NUMS.get(0) otherwise 0
	let b = try NUMS.get(2) otherwise 0
	return a + b
end 'main'
```
```exitcode
40
```

<!-- test: top-level-array-const-element -->
An array literal's elements are body expressions, so a reference to another top-level *scalar* constant —
and arithmetic on it — is an element.
```maxon
let BASE = 20

let xs = FullRangeIntArray from [BASE, BASE + 2]

function main() returns ExitCode
	let a = try xs.get(0) otherwise 0
	let b = try xs.get(1) otherwise 0
	return try a + b otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: top-level-let-array-string-elements -->
A String-element array global owns its elements: each literal is CLONED into the record, and
`__managed_decref`'s walk `__str_decref`s every live slot at exit. Leak-gated — a missed clone double-frees
the immortal `.rdata` record and a missed stamp leaks all of them.
```maxon
let names = ["ab", "cde"]

function main() returns ExitCode
	let a = try names.get(0) otherwise ""
	let b = try names.get(1) otherwise ""
	print("{a}{b}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
abcde
```

<!-- test: error.top-level-let-array-mutate -->
A receiver-writing method on a module-level `let` array is refused (E2013): a `let` array cannot be pushed to, so the push is no more legal than the push on a `let` String or Set.
```maxon
let fixed = [4, 5, 6]

function main() returns ExitCode
	fixed.push(5)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/static-variables/error.top-level-let-array-mutate.maxon:5:2: 'fixed' is a module-level let, so the 'mutates' parameter 'self' cannot change it; bind a copy to a `var` and change that
```

<!-- test: error.top-level-let-array-reassign -->
Reassigning a `let` array is E2013, not "undefined variable": having a `.data` slot is not permission to
write one, and the name is very much defined.
```maxon
let xs = [1, 2]

function main() returns ExitCode
	xs = [3, 4]
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:5:2: 'xs' is a let and cannot be reassigned
```

<!-- test: a-top-level-array-let-names-another-global -->
A `let` initializer may name another `let` global, as a body's `let b = A` does: `B` reads the same
array.
```maxon
let A = [1, 2]

let B = A

function main() returns ExitCode
	return ((try B.get(0) otherwise 0) + (try B.get(1) otherwise 0)) as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: a-top-level-array-let-names-another-global-forward -->
The same, written the other way round: declaration order does not matter.
```maxon
let B = A

let A = [1, 2]

function main() returns ExitCode
	return ((try B.get(0) otherwise 0) + (try B.get(1) otherwise 0)) as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: top-level-let-array-bound-to-a-var-is-a-copy -->
A module-level `let` array is read-only data, and a `var` bound to it holds a copy of it: `b.push(9)` grows the copy to 3 elements and `A` still counts 2. The same holds through every door that hands a `var` the array, each pinned below: a reassignment, a ternary, a `match` arm, and a join with a fresh array.
```maxon
let A = FullRangeIntArray from [1, 2]

function main() returns ExitCode
	var b = A
	b.push(9)
	print("{A.count()} {b.count()}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```

<!-- test: top-level-let-array-assigned-to-a-var-is-a-copy -->
The same through a reassignment: `b = A` gives the already-owned `var` a copy of the array, so `b.push(9)` grows the copy to 3 and `A` still counts 2.
```maxon
let A = FullRangeIntArray from [1, 2]

function main() returns ExitCode
	var b = FullRangeIntArray from [0]
	b = A
	b.push(9)
	print("{A.count()} {b.count()}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```

<!-- test: error.top-level-let-field-map-bound-to-a-var-is-refused -->
A `var` bound to the map field of a module-level `let` record would be a second name for the constant's map while it is written: the field is part of a value built where it is read, so it cannot be moved out of it (E3901), and `H.index.clone()` is the copy that may be written.
```maxon
typealias Key = int(0 to 1000)

typealias Items = Array with Key

typealias ItemIndex = Map with (Key, Items)

type Holder
	export let index as ItemIndex

	static function create(consumes index ItemIndex) returns Self
		return Self{index: index}
	end 'create'
end 'Holder'

let H = Holder.create([1: [7]])

function main() returns ExitCode
	var m = H.index
	m.upsert(2, value: [9])
	print("{H.index.count()} {m.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:19:12: a part of a temporary value cannot be moved out of it into variable 'm', because the temporary is dropped when the statement ends; copy it with '.clone()'
```

<!-- test: error.top-level-let-field-returned-as-a-frozen-result-is-refused -->
A function that declares a `frozen with ItemIndex` result cannot hand back the map field of a module-level `let` record as it is: the field is an ordinary `ItemIndex`, and a frozen value is a type of its own (E3005). `freeze` makes the frozen value.
```maxon
typealias Key = int(0 to 1000)

typealias Items = Array with Key

typealias ItemIndex = Map with (Key, Items)

type Holder
	export let index as ItemIndex

	static function create(consumes index ItemIndex) returns Self
		return Self{index: index}
	end 'create'
end 'Holder'

let H = Holder.create([1: [7]])

function index() returns frozen with ItemIndex
	return H.index
end 'index'

function main() returns ExitCode
	let found = index()
	print("{found.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.top-level-let-field-returned-as-a-frozen-result-is-refused.maxon:19:2: Cannot return 'ItemIndex' from function declared to return 'frozen with ItemIndex'
```

<!-- test: error.top-level-let-field-accessor-result-write -->
The accessor declares its result frozen, so the `var` that receives it holds a frozen value, and `upsert` on it is refused (E3197), beside the return of a field that is no frozen value (E3005).
```maxon
typealias Key = int(0 to 1000)

typealias Items = Array with Key

typealias ItemIndex = Map with (Key, Items)

type Holder
	export let index as ItemIndex

	static function create(consumes index ItemIndex) returns Self
		return Self{index: index}
	end 'create'
end 'Holder'

let H = Holder.create([1: [7]])

function index() returns frozen with ItemIndex
	return H.index
end 'index'

function main() returns ExitCode
	var m = index()
	m.upsert(2, value: [9])
	return H.index.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.top-level-let-field-accessor-result-write.maxon:19:2: Cannot return 'ItemIndex' from function declared to return 'frozen with ItemIndex'
error E3197: specs/static-variables/error.top-level-let-field-accessor-result-write.maxon:24:4: 'upsert' takes its receiver as mutates, and the contents of a frozen value are immutable and owned by it; call it on a copy: 'thaw(x).upsert(...)' gives an owned value
```

<!-- test: top-level-let-array-picked-by-a-ternary-into-a-var-is-a-copy -->
The same through a ternary: `pick` holds a copy of `A`, the arm the condition selects, so `pick.push(9)` grows the copy to 3 and `A` still counts 2.
```maxon
let A = FullRangeIntArray from [1, 2]

let M = FullRangeIntArray from [5, 5]

function main() returns ExitCode
	var pick = A if M.count() == 2 else M
	pick.push(9)
	print("{A.count()} {pick.count()}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```

<!-- test: top-level-let-array-picked-by-a-match-into-a-var-is-a-copy -->
The same through a `match` expression: the arm that gives `A` hands `pick` a copy, so `pick.push(9)` grows the copy to 3 and `A` still counts 2.
```maxon
let A = FullRangeIntArray from [1, 2]

let M = FullRangeIntArray from [5, 5]

enum Which
	fixed
	live
end 'Which'

function main() returns ExitCode
	let w = Which.fixed
	var pick = match w 'w'
		fixed gives A
		live gives M
	end 'w'
	pick.push(9)
	print("{A.count()} {pick.count()}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```

<!-- test: top-level-let-array-handed-back-as-a-map-miss-fallback-is-a-copy -->
A call whose `otherwise` fallback is the module-level `let` array hands back a copy of it when the lookup misses, so `mine.push(3)` grows the copy to 1 element and `Empty` still counts 0.
```maxon
typealias Count = int(0 to 1000)

typealias Items = Array with Count

typealias ItemIndex = Map with (Count, Items)

let Empty = Items.create(0)

function pick(index ItemIndex, k Count) returns Items
	return try index.get(k).clone() otherwise Empty
end 'pick'

function main() returns ExitCode
	var index = ItemIndex.create()
	var stored = Items.create(0)
	stored.push(7)
	index.upsert(1, value: stored)
	var mine = pick(index, k: 9)
	mine.push(3)
	print("{Empty.count()} {mine.count()}\n")
	return 0
end 'main'
```
```stdout
0 1
```
```exitcode
0
```

<!-- test: top-level-let-array-let-alias -->
A `let` binding of a `let` array is fine and stays fine: it can only read, so there is nothing to
launder. This is the remedy the refusal above names, so it has to work. A `let` binding of a MERGE that
includes one is legal for the same reason — it can only read.
```maxon
let A = [1, 2]

function main() returns ExitCode
	let b = A
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.static-let-record-returned-as-a-frozen-result-is-refused -->
A function that declares a `frozen with Box` result cannot hand back a `static let` record as it is: the record is an ordinary `Box`, and a frozen value is a type of its own (E3005).
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count
	static let shared = Box.make()

	static function make() returns Box
		return Box{n: 1}
	end 'make'

	static function get() returns frozen with Box
		return Box.shared
	end 'get'
end 'Box'

function main() returns ExitCode
	let a = Box.get()
	print("{a.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:3: Cannot return 'Box' from function declared to return 'frozen with Box'
```

<!-- test: error.let-global-accessor-result-field-write -->
The accessor declares its result frozen, so the `var` that receives it holds a frozen `Box`, and writing its field `a.n` is refused (E3197), beside the return of a record that is no frozen value (E3005).
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count
	static let shared = Box.make()

	static function make() returns Box
		return Box{n: 1}
	end 'make'

	static function get() returns frozen with Box
		return Box.shared
	end 'get'
end 'Box'

function main() returns ExitCode
	var a = Box.get()
	a.n = 99
	print("{Box.shared.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:3: Cannot return 'Box' from function declared to return 'frozen with Box'
error E3197: <fragment>:19:2: 'a.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.let-global-accessor-result-two-hops-of-return -->
A frozen result that a second accessor hands on is still frozen: `a.n = 99` through the `var` that receives it is refused (E3197), beside the E3005 of the first accessor's return.
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count
	static let shared = Box.make()

	static function make() returns Box
		return Box{n: 1}
	end 'make'

	static function inner() returns frozen with Box
		return Box.shared
	end 'inner'

	static function get() returns frozen with Box
		return Box.inner()
	end 'get'
end 'Box'

function main() returns ExitCode
	var a = Box.get()
	a.n = 99
	print("{Box.shared.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:3: Cannot return 'Box' from function declared to return 'frozen with Box'
error E3197: <fragment>:23:2: 'a.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.let-global-passed-to-field-writing-callee -->
A module-level `let` record is a constant, so it cannot be handed to a parameter the callee takes `mutates` to write its field: there is no variable for the callee to write (E2013). The refusal is at the call, whatever the callee does with the parameter: writing a field of it, calling a method of it that writes `self`, or calling a method of a field of it.
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count

	static function make() returns Box
		return Box{n: 1}
	end 'make'
end 'Box'

let G = Box.make()

function bump(mutates b Box)
	b.n = 99
end 'bump'

function main() returns ExitCode
	bump(G)
	print("{G.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/static-variables/error.let-global-passed-to-field-writing-callee.maxon:19:7: 'G' is a module-level let, so the 'mutates' parameter 'b' cannot change it; bind a copy to a `var` and change that
```

<!-- test: error.let-global-to-a-callee-that-calls-a-self-writing-method-on-a-field -->
A module-level `let` record handed to a callee that takes it `mutates` and calls a receiver-writing method on one of its fields is refused at the call (E2013): the record is a constant, so there is no variable for the callee to write, however far down the callee writes.
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count

	static function make() returns Box
		return Box{n: 1}
	end 'make'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Box'

type Holder
	export var inner as Box

	static function make(consumes inner Box) returns Holder
		return Holder{inner: inner}
	end 'make'
end 'Holder'

let G = Holder.make(Box.make())

function nudge(mutates t Holder)
	t.inner.bump()
end 'nudge'

function main() returns ExitCode
	nudge(G)
	print("{G.inner.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/static-variables/error.let-global-to-a-callee-that-calls-a-self-writing-method-on-a-field.maxon:31:8: 'G' is a module-level let, so the 'mutates' parameter 't' cannot change it; bind a copy to a `var` and change that
```

<!-- test: error.a-callee-hands-back-no-field-of-its-parameter-to-push-into -->
A function cannot hand back a field of its plain parameter (E3900), so no call gives a caller a name for the array inside a module-level `let` record to push into; and a push into the result of a call has no variable to write (E2013).
```maxon
typealias Count = int(0 to u64.max)

typealias CountArray = Array with Count

type Holder
	export var items as CountArray

	static function make(consumes items CountArray) returns Holder
		return Holder{items: items}
	end 'make'
end 'Holder'

let G = Holder.make(CountArray.create(0))

function pick(t Holder) returns CountArray
	return t.items
end 'pick'

function poke(h Holder)
	pick(h).push(1)
end 'poke'

function main() returns ExitCode
	poke(G)
	print("{G.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:17:11: 't.items' is borrowed, not owned, so it cannot be moved into the return value; use 't.items.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:21:2: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: error.a-field-of-a-field-of-a-parameter-is-not-moved-into-a-var-in-a-branch -->
A variable that a branch of the callee assigns the array inside a field of its plain parameter would be a second name for the array of the module-level `let` record the caller passed: the field of a field of a parameter cannot be moved into a variable (E3900), so the `push` through the variable cannot reach it.
```maxon
typealias Count = int(0 to u64.max)

typealias CountArray = Array with Count

type Inner
	export var items as CountArray

	static function make(consumes items CountArray) returns Inner
		return Inner{items: items}
	end 'make'
end 'Inner'

type Holder
	export var inner as Inner

	static function make(consumes inner Inner) returns Holder
		return Holder{inner: inner}
	end 'make'
end 'Holder'

let G = Holder.make(Inner.make(CountArray.create(0)))

function poke(t Holder, deep bool)
	var list = CountArray.create(0)
	if deep 'fromInner'
		list = t.inner.items
	end 'fromInner'
	list.push(1)
end 'poke'

function main() returns ExitCode
	poke(G, deep: true)
	print("{G.inner.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:27:18: 't.inner.items' is borrowed, not owned, so it cannot be moved into variable 'list'; use 't.inner.items.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-module-let-record-is-refused-by-a-frozen-parameter -->
A module-level `let` record is an ordinary `Guards`, and a frozen value is a type of its own, so `mint(Shared)` is refused where the parameter is `frozen with Guards` (E3005): the record that `mint` builds around its parameter never holds the constant, whatever it writes of its own field.
```maxon
typealias Count = int(0 to u64.max)

typealias CountArray = Array with Count

type Guards
	export var cols as CountArray

	static function make(consumes cols CountArray) returns Guards
		return Guards{cols: cols}
	end 'make'
end 'Guards'

let Shared = Guards.make(CountArray.create(0))

type Blocks
	export var subst as CountArray
	export var guards as frozen with Guards

	static function create(consumes guards frozen with Guards) returns Blocks
		return Blocks{subst: CountArray.create(0), guards: guards}
	end 'create'
end 'Blocks'

function mint(consumes guards frozen with Guards) returns Blocks
	var blocks = Blocks.create(guards)
	blocks.subst.push(1)
	return blocks
end 'mint'

function main() returns ExitCode
	let b = mint(Shared)
	print("{b.subst.count()} {Shared.cols.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:32:10: argument type mismatch for 'guards': expected 'frozen with Guards', got 'Guards'
```

<!-- test: error.let-global-accessor-result-to-field-writing-callee -->
The frozen result of the accessor is refused by a callee's `mutates Box` parameter (E3005): a frozen value is a type of its own, so no callee that writes a `Box` is handed the record behind `Box.shared`. The return of the accessor is refused for the same reason: the record is no frozen value.
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count
	static let shared = Box.make()

	static function make() returns Box
		return Box{n: 1}
	end 'make'

	static function get() returns frozen with Box
		return Box.shared
	end 'get'
end 'Box'

function bump(mutates b Box)
	b.n = 99
end 'bump'

function main() returns ExitCode
	var a = Box.get()
	bump(a)
	print("{Box.shared.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.let-global-accessor-result-to-field-writing-callee.maxon:13:3: Cannot return 'Box' from function declared to return 'frozen with Box'
error E3197: specs/static-variables/error.let-global-accessor-result-to-field-writing-callee.maxon:23:7: the mutates parameter 'b' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: let-global-given-out-of-a-closure-is-a-copy -->
A closure hands out a read of a module-level `let` array, and the `var` bound to what the closure returns holds a copy: `b.push("zz")` grows the copy to 3 and `A` still counts 2.
```maxon
let A = ["a", "b"]

function main() returns ExitCode
	let f = function() gives A
	var b = f()
	b.push("zz")
	print("{A.count()} {b.count()}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```

<!-- test: error.let-global-alias-captured-by-a-closure -->
A closure passes the frozen result of `expose()` to `grow`, whose parameter is `mutates`: the call inside the closure is refused (E3005), so no write of `grow` reaches the module-level `let` array. The return of `expose()` is refused for the same reason: the array is no frozen value.
```maxon
typealias Names = Array with String

typealias IntThunk = function() returns Integer

let A = ["a", "b"]

function expose() returns frozen with Names
	return A
end 'expose'

function grow(mutates xs Names) returns Integer
	xs.push("zz")
	return xs.count()
end 'grow'

function callThunk(f IntThunk) returns Integer
	return f()
end 'callThunk'

function main() returns ExitCode
	let n = callThunk(function() gives grow(expose()))
	print("{A.count()} {n}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: specs/static-variables/error.let-global-alias-captured-by-a-closure.maxon:9:2: Cannot return 'Array with String' from function declared to return 'frozen with Names'
error E3197: specs/static-variables/error.let-global-alias-captured-by-a-closure.maxon:22:42: the mutates parameter 'xs' of 'grow' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.a-frozen-result-is-not-assigned-to-a-var-in-a-branch -->
A `var` that holds a plain array and that a branch rebinds to the frozen result of `expose()` is refused at the assignment (E3005): a frozen value is a type of its own, so no branch gives `grow(b)` the array of the module-level `let`. The return of `expose()` is refused for the same reason: the array is no frozen value.
```maxon
typealias Names = Array with String

let A = ["a", "b"]

function expose() returns frozen with Names
	return A
end 'expose'

function grow(mutates xs Names) returns Integer
	xs.push("zz")
	return xs.count()
end 'grow'

function main() returns ExitCode
	var b = ["q"]
	if A.count() > 1 'sometimes'
		b = expose()
	end 'sometimes'
	let n = grow(b)
	print("{A.count()} {n}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: specs/static-variables/error.a-frozen-result-is-not-assigned-to-a-var-in-a-branch.maxon:7:2: Cannot return 'Array with String' from function declared to return 'frozen with Names'
error E3005: specs/static-variables/error.a-frozen-result-is-not-assigned-to-a-var-in-a-branch.maxon:18:3: cannot assign a value of type 'frozen with Names' to variable 'b', which holds 'Array with String'
```

<!-- test: error.a-frozen-result-is-not-assigned-to-a-var-in-a-loop -->
The same in a loop: a `var` that holds a plain array and that the body rebinds to the frozen result of `expose()` is refused at the assignment (E3005), whether or not the body runs, so `grow(b)` is never handed the array of the module-level `let`.
```maxon
typealias Names = Array with String

let A = ["a", "b"]

function expose() returns frozen with Names
	return A
end 'expose'

function grow(mutates xs Names) returns Integer
	xs.push("zz")
	return xs.count()
end 'grow'

function main() returns ExitCode
	var b = ["q"]
	for _ in 0 upto 2 'each'
		b = expose()
	end 'each'
	let n = grow(b)
	print("{A.count()} {n}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: specs/static-variables/error.a-frozen-result-is-not-assigned-to-a-var-in-a-loop.maxon:7:2: Cannot return 'Array with String' from function declared to return 'frozen with Names'
error E3005: specs/static-variables/error.a-frozen-result-is-not-assigned-to-a-var-in-a-loop.maxon:18:3: cannot assign a value of type 'frozen with Names' to variable 'b', which holds 'Array with String'
```

<!-- test: error.top-level-array-empty -->
An empty array literal has no element to infer a type from, so it is refused with the diagnostic a
function body's `[]` gets (`arrays/multi-line-literal-empty-still-rejected`).
```maxon
let items = []

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:2:13: Unsupported: an empty array literal `[]` — its element type cannot be inferred; use `Array with T` + `.create()` for an empty typed array
```

<!-- test: error.top-level-array-mixed-elements -->
The elements of a literal have one type, found from all of them — the same rule, in the same words, a
literal in a function body gets.
```maxon
let xs = [1, "a"]

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.top-level-array-mixed-elements.maxon:2:14: the elements of this literal are 'String' and 'int', and no one type holds both: give them one type
```

<!-- test: a-body-array-bool-element -->
```maxon
function main() returns ExitCode
	var flags = [true, false].clone()
	flags.push(true)
	return try flags.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: top-level-array-bool-element -->
A top-level array literal of `bool` elements is what a body's is.
```maxon
let flags = [true, false, true]

function main() returns ExitCode
	return try flags.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: top-level-let-string-literal -->
```maxon
let name = "Ada"

function main() returns ExitCode
	print(name)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
Ada
```

### A `let` initializer may not reach a managed `var`

<!-- test: error.a-let-initializer-may-read-another-let -->
A module-level `let` initializer may not call `Box.current`, which reads another `let`: only a literal factory is called there (E3220). The accessor's return of the record as a frozen result is refused too (E3005): the record is no frozen value.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	static function current() returns frozen with Self
		return a
	end 'current'
end 'Box'

let a = Box.create()

let b = Box.current()

function main() returns ExitCode
	print("a={a.n} b={b.n}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: <fragment>:10:3: Cannot return 'Box' from function declared to return 'frozen with Box'
error E3220: <fragment>:16:9: the initializer of 'b' calls 'Box.current': a raw value calls nothing but a static `create`-style function whose body is one `return Self{...}` of its parameters and constants, and a module-level or static `let` initializer calls nothing but such a function, `create` of an Array or a FixedArray and a case of a union, so write a literal, or build the value where it is used
```

### A write through a record a call hands back out of a `let`

A function cannot hand the record of a module-level `let` back as a `frozen with T` result: the record is no frozen
value (E3005). A write through a local `var` bound to a frozen result is E3197, and a frozen result passed to a
parameter the callee takes `mutates` is E3005.

<!-- test: error.a-lets-record-a-call-handed-back-may-not-go-to-a-writing-parameter -->
The frozen result of `Box.current()` is refused as the argument of a parameter the callee takes `mutates` (E3005): a frozen value is a type of its own, so `bump` is never handed the record behind the module-level `let`. The return of the accessor is refused for the same reason: the record is no frozen value.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	static function current() returns frozen with Self
		return a
	end 'current'
end 'Box'

let a = Box.create()

function bump(mutates b Box)
	b.n = 9
end 'bump'

function show() returns Integer
	return a.n
end 'show'

function main() returns ExitCode
	bump(Box.current())
	print("a={show()}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: specs/static-variables/error.a-lets-record-a-call-handed-back-may-not-go-to-a-writing-parameter.maxon:10:3: Cannot return 'Box' from function declared to return 'frozen with Box'
error E3197: specs/static-variables/error.a-lets-record-a-call-handed-back-may-not-go-to-a-writing-parameter.maxon:25:11: the mutates parameter 'b' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: error.a-local-var-may-not-write-through-a-lets-record-an-await-hands-back -->
A frozen result that an `await` hands back is still frozen: the write `b.n = 9` through the `var` bound to it is refused (E3197), beside the E3005 of the accessor's return.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	static function current() returns frozen with Self
		return a
	end 'current'
end 'Box'

let a = Box.create()

function fetch() returns frozen with Box
	return Box.current()
end 'fetch'

function show() returns Integer
	return a.n
end 'show'

function main() returns ExitCode
	var pending = async fetch()
	var b = await pending
	b.n = 9
	print("a={show()}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: <fragment>:10:3: Cannot return 'Box' from function declared to return 'frozen with Box'
error E3197: <fragment>:27:2: 'b.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-lets-record-handed-back-by-a-map-miss-is-a-copy -->
A function whose lookup misses hands back the record of a module-level `let`; the `var` bound to the result holds a copy, so `b.n = 9` changes the copy and the `let` still reads 7.
```maxon
type Box
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias BoxIndex = Map with (Integer, Box)

let a = Box.create(7)

function pick(index BoxIndex, k Integer) returns Box
	return try index.get(k).clone() otherwise a
end 'pick'

function show() returns Integer
	return a.n
end 'show'

function main() returns ExitCode
	var index = BoxIndex.create()
	index.upsert(1, value: Box.create(1))
	var b = pick(index, k: 9)
	b.n = 9
	print("a={show()} b={b.n}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
a=7 b=9
```
```exitcode
0
```

### A top-level `let` and a type of one name are one name declared twice

A directory declares a name once, whatever its kind: a top-level `let` beside a `type`, `union` or
`typealias` of the same name is E3006 at the later declaration, in one file or in two
(`specs/top-level-name-scope.md`).

<!-- test: error.top-level-let-and-type-of-one-name -->
```maxon
typealias Integer = int(i64.min to i64.max)

let Widget = "abcdefghij"

type Widget
	export var v as Integer

	static function byteLength() returns Integer
		return 42
	end 'byteLength'
end 'Widget'

function main() returns ExitCode
	return Widget.byteLength() as ExitCode
end 'main'
```
```maxoncstderr
error E3006: <fragment>:6:6: duplicate definition of 'Widget' — already declared as `let Widget`
```

<!-- test: error.top-level-let-and-union-of-one-name -->
```maxon
typealias Integer = int(i64.min to i64.max)

let Move = "shadow"

union Move
	walk(steps Integer)
	stop
end 'Move'

function main() returns ExitCode
	let m = Move.walk(5)
	let n = match m 'k'
		walk(s) gives s
		stop gives 0
	end 'k'
	return n as ExitCode
end 'main'
```
```maxoncstderr
error E3006: <fragment>:6:7: duplicate definition of 'Move' — already declared as `let Move`
```

<!-- test: error.top-level-let-and-array-alias-of-one-name -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

let IntArray = "shadow"

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(1)
	return a.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3006: specs/static-variables/error.top-level-let-and-array-alias-of-one-name.maxon:6:5: duplicate definition of 'IntArray' — already declared as `typealias IntArray`
```

<!-- test: top-level-let-scalar-reassign-error -->
Assigning to an immutable top-level `let` is E2013 — and the diagnostic names the `let` the
author actually wrote, rather than reporting a name that is defined two lines up as undefined.

That distinction is the whole reason the assignment path probes for a constant at all: a name
that is not a local would otherwise fall through to "undefined
variable", sending the reader hunting for a typo instead of at the `let` they assigned. The struct twin below pins the same arm for a struct `let`.

```maxon
let origin = 5

function main() returns ExitCode
	origin = 6
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:5:2: 'origin' is a let and cannot be reassigned
```

<!-- test: top-level-let-function-call-error -->
Function calls are not allowed in module-level `let` initializers.
```maxon
typealias Integer = int(i64.min to i64.max)

function getDefault() returns Integer
	return 42
end 'getDefault'

let value = getDefault()

function main() returns ExitCode
	return value
end 'main'
```
```maxoncstderr
error E2045: <fragment>:8:13: Function calls are not allowed in global variable initializers; 'getDefault()' is not a constant expression
```

<!-- test: top-level-let-duplicate-declaration-error -->
Declaring the same top-level `let` name twice is a duplicate definition (E3006), positioned at the
LATER declaration — the top-level twin of the duplicate-function check. `recordDecl` is first-wins, so
the first declaration keeps the name and the diagnostic names the redeclaration to remove. A duplicate
FUNCTION is rejected the same way, and refusing the duplicate `let` is deliberate.

```maxon
let A = 1

let A = 2

function main() returns ExitCode
	return A
end 'main'
```
```maxoncstderr
error E3006: specs/static-variables/top-level-let-duplicate-declaration-error.maxon:4:5: duplicate definition of 'A' — already declared as `let A`
```

<!-- test: top-level-let-array-joined-with-a-fresh-array-into-a-var-is-a-copy -->
The same through a conditional whose other arm is a fresh array: the arm that gives `A` hands `pick` a copy, so `pick.push("qq")` grows the copy to 3 and `A` still counts 2.
```maxon
typealias Names = Array with String

let A = ["ab", "cde"]

function fresh() returns Names
	var n = Names.create(0)
	n.push("zz")
	return n
end 'fresh'

function main() returns ExitCode
	let c = true
	var pick = A if c else fresh()
	pick.push("qq")
	print("{A.count()} {pick.count()}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```

### A `return` whose value is an INLINE CONDITIONAL may hand back a `let`'s record

⭐⭐ **A `return` WHOSE VALUE IS AN INLINE CONDITIONAL HAS TWO ARMS, AND EITHER MAY BE A GLOBAL'S RECORD.**
A function may return a module-level `let`'s record on one arm and another value on the other: each call
hands back the arm its condition selects.

<!-- test: a-returned-inline-conditional-may-hand-back-a-global -->
Both arms are exercised — one call takes the global, the other takes the parameter.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Names = Array with Integer

let sharedEmptyNames = Names.create(0)

function pairable(bound Names, wanted Names) returns Names
	return sharedEmptyNames if bound.count() < wanted.count() else wanted.clone()
end 'pairable'

function main() returns ExitCode
	var a = Names.create(0)
	a.push(1)
	var b = Names.create(0)
	b.push(2)
	b.push(3)
	let short = pairable(a, wanted: b)
	let long = pairable(b, wanted: a)
	print("short={short.count()} long={long.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
short=0 long=1
```

### A returned name is the `let` global unless the body binds that name ABOVE the `return`

⭐⭐ **A `return` OF A BARE NAME HANDS BACK WHAT THE NAME RESOLVES TO AT THE `return`.** A function may
return a module-level `let`'s record bare on one path and pass that same name to a call on another:
a call argument binds nothing. A local the body declares above the `return` takes the name, and the value
handed back is then the local's, which the caller may write through.

<!-- test: a-returned-global-is-not-shadowed-by-a-later-call-argument -->
The global is returned bare on one path and passed as an argument on the next line. Both paths are
exercised.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Bits = Array with Integer

let sharedEmptyBits = Bits.create(0)

function withRootBits(base Bits, bits Integer) returns Bits
	var out = Bits.create(0)
	out.push(try (base.count() as Integer) + bits otherwise panic("out of range"))
	return out
end 'withRootBits'

function surfaceOfRootBits(bits Integer) returns Bits
	if bits == 0 'namesNothing'
		return sharedEmptyBits
	end 'namesNothing'
	return withRootBits(sharedEmptyBits, bits: bits)
end 'surfaceOfRootBits'

function main() returns ExitCode
	let empty = surfaceOfRootBits(0)
	let one = surfaceOfRootBits(5)
	print("empty={empty.count()} one={one.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
empty=0 one=1
```

<!-- test: a-returned-name-IS-shadowed-by-a-binder-above-it -->
⭐ **THE CONTROL, AND IT IS THE HALF THAT MUST NOT BREAK.** This program binds a local of the global's
name ABOVE the return — so the local wins, and the value handed back is the LOCAL's and not the global's.
**It WRITES through the returned value, and that is what makes it discriminating**: a result taken for
the global's record would have the `push` refused on a program that touches no global at all. A
read-only version of this case passes either way.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Bits = Array with Integer

let bits = Bits.create(0)

function localWins() returns Bits
	var bits = Bits.create(0)
	bits.push(7)
	bits.push(9)
	return bits
end 'localWins'

function main() returns ExitCode
	var got = localWins()
	got.push(11)
	print("global={bits.count()} local={got.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
global=0 local=3
```

### A PARAMETER DEFAULT IS THE LANGUAGE'S OTHER `return`

⭐⭐ **A DEFAULT VALUE IS A SYNTHESIZED NULLARY FUNCTION WHOSE ENTIRE BODY IS `return <the expression>`**
(`Parser.parseDefaultHelperBody`), so `f(p T = A)` hands its caller exactly what `f(A)` hands it. A default
that names a module-level `let`, bare or through an accessor, is accepted where the written-out argument is. A callee
that writes the parameter takes it `mutates`, and a `mutates` parameter takes no default (E2015).

<!-- test: a-parameter-default-may-name-a-let-global -->
All three spellings of the same argument are exercised side by
side — omitted, written out, and a value of the caller's own — because "the default agrees with the
written-out argument" is the property, not "the default compiles".
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Names = Array with Integer

let sharedEmptyNames = Names.create(0)

function describe(names Names = sharedEmptyNames) returns Integer
	return names.count()
end 'describe'

function main() returns ExitCode
	var given = Names.create(0)
	given.push(7)
	given.push(9)
	print("omitted={describe()} written={describe(sharedEmptyNames)} given={describe(given)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
omitted=0 written=0 given=2
```

<!-- test: a-parameter-default-may-call-an-accessor-that-returns-a-global -->
The transitive half: the default is a CALL to an accessor that hands back the global's record.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Names = Array with Integer

let sharedEmptyNames = Names.create(0)

function shared() returns frozen with Names
	return freeze(sharedEmptyNames)
end 'shared'

function describe(names Names = thaw(shared())) returns Integer
	return names.count()
end 'describe'

function main() returns ExitCode
	print("omitted={describe()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
omitted=0
```

<!-- test: a-defaulted-global-may-not-reach-a-mutating-parameter -->
⭐ **THE CONTROL FOR THE NAME, AND IT IS THE HALF THAT MUST NOT BREAK.** The callee pushes, so its parameter is
`mutates`, which takes a place of the caller's. A default is no such place: filled in, it would hand the callee the
global's own record to change. The refusal is at the default, where it is written, and it is the only one: the call
that leaves the argument out is not refused again for the parameter that was.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Names = Array with Integer

let sharedEmptyNames = Names.create(0)

function grow(mutates names Names = sharedEmptyNames) returns Integer
	names.push(1)
	return names.count()
end 'grow'

function main() returns ExitCode
	print("a={grow()}")
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:8:37: Unsupported: a default value on the mutates parameter 'names': it passes a place of the caller's, which a default is not; remove the default and pass the place at each call
```

<!-- test: a-defaulted-accessor-call-may-not-reach-a-mutating-parameter -->
⭐⭐ **THE CONTROL FOR THE ACCESSOR.** Identical to the case above but for the default naming the global through
`shared()`: the default is refused for the same reason, whatever spelling reaches the record, and the call that leaves the
argument out adds nothing.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Names = Array with Integer

let sharedEmptyNames = Names.create(0)

function shared() returns Names
	return sharedEmptyNames.clone()
end 'shared'

function grow(mutates names Names = shared()) returns Integer
	names.push(1)
	return names.count()
end 'grow'

function main() returns ExitCode
	print("a={grow()}")
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:12:37: Unsupported: a default value on the mutates parameter 'names': it passes a place of the caller's, which a default is not; remove the default and pass the place at each call
```

<!-- test: a-field-default-naming-a-let-global-holds-a-copy -->
A field default that names a module-level `let` gives the field a copy of the `let` array: a `push` through the field of a `var` record grows the copy to 1 element and the `let` array still counts 0.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Names = Array with Integer

let sharedEmptyNames = Names.create(0)

type Holder
	export var names = sharedEmptyNames as Names

	static function make() returns Holder
		return Self{}
	end 'make'
end 'Holder'

function main() returns ExitCode
	var h = Holder.make()
	h.names.push(1)
	print("{h.names.count()} {sharedEmptyNames.count()}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

### `<Type> from "…"` AS A TOP-LEVEL INITIALIZER

The compiler's own `Compiler/Project.maxon` declares `export let CompilerOwnedDeclFilePath = FilePath from ""`.
The initializer is the body's `FilePath from ""`: a call to the type's own `init` static, which
`__module_init` makes before `main` as it does for `Database.create(…)`.

⛔⛔ **AND THE CONFORMANCE IS CHECKED.** **A `type Tag` with an `init` static and NO
`implements InitableFromStringLiteral`** is `E3005 Type 'Tag' does not conform to InitableFromStringLiteral`
at file scope, with the code and sentence the body spelling gets. A silent acceptance is the costly
direction: the record would be built by a type that never declared it can be.

<!-- test: a-top-level-let-built-by-a-string-literal-init -->
Both a `""` and a non-empty literal, so the argument is carried and not merely accepted.
```maxon
interface InitableFromStringLiteral
end 'InitableFromStringLiteral'

type Tag implements InitableFromStringLiteral
	export let text as String

	static function init(text String) returns Self
		return Self{text: text.clone()}
	end 'init'
end 'Tag'

let emptyTag = Tag from ""

let namedTag = Tag from "hello"

function main() returns ExitCode
	print("empty={emptyTag.text.byteLength()} named={namedTag.text}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
empty=0 named=hello
```

<!-- test: a-top-level-let-built-by-a-string-literal-init-of-a-library-type-whose-init-is-not-exported -->
`FilePath.init` constructs a path from a string. The global initializer exercises that conversion without an
explicit call to `init`.
```maxon
let source = FilePath from "input.txt"

function main() returns ExitCode
	print("{source.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
input.txt
```

<!-- test: error.a-top-level-string-literal-init-still-needs-the-conformance -->
⭐ **THE CONTROL, AND IT IS THE HALF A SILENT ACCEPTANCE WOULD COST.** The only difference from the
case above is the missing `implements` clause. Same code, same sentence, same anchor as the body
spelling.
```maxon
type Tag
	export let text as String

	static function init(text String) returns Self
		return Self{text: text.clone()}
	end 'init'
end 'Tag'

let namedTag = Tag from "hello"

function main() returns ExitCode
	print("n={namedTag.text}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.a-top-level-string-literal-init-still-needs-the-conformance.maxon:10:16: Type 'Tag' does not conform to InitableFromStringLiteral
```

### A PAYLOAD-FREE ENUM CASE IS A CONSTANT

⭐⭐ **ITS VALUE IS ITS TAG — a number fixed at declaration — so it folds like any other.** The compiler's
own backends declare six such constants: `let JumpTableBaseReg = X64Register.r10`
(`Targets/X64/X64Backend.maxon:1135`), `let GtSwitchFromReg = X64Register.rcx`, and the four register
tables written as array literals.

⚠ **THE NUMBER ALONE IS A WRONG ANSWER ABOUT IT, WHICH IS THE WHOLE OF WHY THIS IS NOT A ONE-LINE FOLD.**
A constant folded to a bare `integer` cannot be passed where the enum is declared —
`argument type mismatch for 'r': expected 'Reg', got 'int'`. So the fold is tagged `named` and carries the
enum's declared layout NAME — its identity, not a spelling a file wrote — which then rides the whole chain a
constant travels: `ConstValue` → `TopLevelConstant` → `ConstEvalOutcome` → `TopLevelConstantLookup` → the
use site. Each of those arms is WIDENED rather than
joined by a parallel one: a folded enum case is not a second kind of scalar constant, it is a scalar
constant that names its type.

⚠ **BYTES, NOT AN INTERNED ID.** Ids are minted per PARSER; the constant is folded by a throwaway parser
built per declaration and the use site is a third one, so an id minted during the fold means nothing where it is
read. The reader interns the bytes into its own table — `fieldTypeOf(…, into:)`'s discipline.

⚠ **AND THE USE SITE EMITS THROUGH `emitEnumTagLiteral`, THE DOOR THE BODY SPELLING TAKES**: the value is
TAGGED `named(E)` while the op it emits carries `integer`. Emitting the literal AT `MaxonType.named`
instead is a compiler panic — *"a `named` type must be resolved to a primitive before lowering"* — because
the op's valueType is a STORAGE question and `named` is not an answer to it.

⭐⭐ **A BOXED UNION'S PAYLOAD-FREE CASE IS A CONSTANT TOO — AND THE KEYWORD DECIDES WHERE ITS BOX LIVES.**
`carriesPayloads` means SOME case carries a payload, and then EVERY case — payload-free ones included — is a box
rather than a bare tag; the compiler's own `SemanticCheck.maxon:719` says so about its own binding (*"a payload-free
union case is still a heap object in Maxon"*). But that settles what the value IS, never where it comes
from, and the two keywords answer that differently:

  * a **`var`** is BUILT: `__module_init` allocates `boxSizeBytes()` bytes before `main`, stores the tag at
    offset 0, ZEROES the payload slots, and writes the box into the `.data` slot; `__maxon_global_cleanup`
    releases it. That is the path an empty container and a `create()`-style factory already took.
  * a **`let` is IMAGE DATA** (⚖ *a `let` is image data*): the record holds a tag and nothing else, so the
    compiler lays those bytes down in `.rdata` behind an immortal allocation header
    (`ProgramSignatures.boxedUnionCaseImageBytes`). No `.data` slot, no `__module_init` construction, no
    cleanup drop, and every incref and decref reaching it is sent home by `MmRuntime.emitBoxIsImmortal`.

⭐ **THE ADMISSION READS THE CASE, NOT THE UNION** (`boxedUnionCaseIsImageData`). A union whose OTHER case
carries an `Array` is still imageable at the cases that carry nothing, because a `let` bound to one can never
become the other. A case that DOES declare a payload is a construction and keeps the built path.

⛔ **SO EVERY `let` CASE IN THIS SECTION MEASURES THE IMAGE, AND ITS `var` TWIN MEASURES THE BUILD.** Read
each pair as one claim: the twin is not a duplicate, it is the only case on this page that still reaches
`ModuleInit.builtUnionCaseBox` at all.

⛔ The one refusal here is a case the union does not declare.

<!-- test: a-payload-free-enum-case-is-a-top-level-constant -->
A plain enum, and a constant that REFERENCES another constant — which is the path through
`ConstEvalOutcome`, the one arm a reader might think the use site does not need.
```maxon
typealias Integer = int(i64.min to i64.max)

enum Reg
	rcx
	rdx
	rax
end 'Reg'

let baseReg = Reg.rdx

let aliasOfBase = baseReg

function ordinalOf(r Reg) returns Integer
	return try r.ordinal as Integer otherwise panic("out of range")
end 'ordinalOf'

function main() returns ExitCode
	let local = baseReg
	print("base={ordinalOf(baseReg)} alias={ordinalOf(aliasOfBase)} name={local.name}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
base=1 alias=1 name=rdx
```

<!-- test: a-backed-enum-case-constant-keeps-both-accessors -->
⭐ **THE BACKED CASE, AND IT IS THE ONE THAT SAYS *WHICH* NUMBER IS FOLDED.** `Status.notFound` has
ordinal 1 and raw value 404; the fold stores the TAG and the accessors derive the rest from the layout, so
a fold that had stored the raw value would answer `ord=404` here.
```maxon
typealias Integer = int(i64.min to i64.max)

enum Status
	ok = 200
	notFound = 404
end 'Status'

let backed = Status.notFound

function rawOf(s Status) returns Integer
	return try s.rawValue as Integer otherwise panic("out of range")
end 'rawOf'

function ordOf(s Status) returns Integer
	return try s.ordinal as Integer otherwise panic("out of range")
end 'ordOf'

function main() returns ExitCode
	print("raw={rawOf(backed)} ord={ordOf(backed)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
raw=404 ord=1
```

<!-- test: a-boxed-unions-payload-free-case-is-a-constant -->
⭐⭐ **THE BOXED-UNION CONTROL.**
`Boxed` has a payload-carrying case among three, so `plain` is a box rather than a bare tag; it is a
constant all the same, and as a `let` its box is laid down in `.rdata` rather than folded to a number.
```maxon
typealias Integer = int(i64.min to i64.max)

union Boxed
	plain
	withPayload(n Integer)
	other
end 'Boxed'

let boxedCase = Boxed.plain

function valueOf(b Boxed, repeat bool) returns ExitCode
	let value = match b 'k'
		plain gives 0
		other gives 1
		withPayload(n) gives try n as ExitCode otherwise panic("out of range")
	end 'k'
	if repeat and valueOf(b, repeat: false) != value then panic("unstable value")
	return value
end 'valueOf'

function main() returns ExitCode
	return valueOf(boxedCase, repeat: true)
end 'main'
```
```exitcode
0
```

<!-- test: a-boxed-union-constant-stores-its-tag-and-zeroes-the-payload -->
⚠ **WHICH NUMBER GOES IN THE BOX, AND WHAT SITS BESIDE IT.** `beta` is tag 1 with a payload-free case on
either side of it, so an image that stamped the wrong case's tag answers something other than 20 — and one
that folded the constant to a bare tag instead of laying a box down would hand `match` the number 1 to
dereference. The tag is read off the layout at one door (`unionCaseLayoutOf`), which is the same door
`__module_init` builds a union box through, so the image and the built box cannot disagree about which
number goes in.

Reading the same `let` three times must give ONE answer. It is not a slot load: each read is a `lea` at the
one `.rdata` object the image table pooled, so "one answer" here means the reads reach ONE record — the
property byte-dedup buys and a per-read rematerialization would lose.
```maxon
typealias Integer = int(i64.min to i64.max)

union Boxed
	alpha
	beta
	withPayload(n Integer)
end 'Boxed'

let konst = Boxed.beta

function tagOf(b Boxed, repeat bool = true) returns Integer
	let tag = match b 'k'
		alpha gives 10
		beta gives 20
		withPayload(n) gives n
	end 'k'
	if repeat and tagOf(b, repeat: false) != tag then panic("unstable tag")
	return tag
end 'tagOf'

function main() returns ExitCode
	let copy = konst
	print("direct={tagOf(konst)} copy={tagOf(copy)} again={tagOf(konst)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
direct=20 copy=20 again=20
```

<!-- test: a-boxed-union-constant-shared-across-many-reads-frees-cleanly -->
⭐ **THE SHAPE THE COMPILER'S OWN SOURCE USES, AND WHAT AN IMAGED SENTINEL COSTS TO SHARE: NOTHING.** One
payload-free sentinel read and stored many times is exactly `Parser.sharedUnreadParamType` and
`Project.NoPayloadStorage` — a single record for the whole program instead of one allocation per site.

⚠ **THE EXIT CODE HERE IS NOT A REFCOUNT GATE, AND SAYING IT WAS IS WHAT MADE THIS CASE STOP MEASURING ITS
OWN SUBJECT.** A `let` of this shape is image data: there is no `.data` slot, no `__module_init` box and no
cleanup drop, and the `__mm_incref` each `push` emits into the array is routed straight home by
`emitBoxIsImmortal` — so no incref/decref pair EXISTS here to be unbalanced, and a sabotage of one could not
turn this program red. What it does hold is that the co-ownership road is TAKEN and is harmless on an
immortal box: four pushes into a durable `Array`, a read back out of it, and the array's own destructor
running over four slots that all name one read-only record.

⭐⭐ **THE BALANCE IS THE `var` TWIN'S, DIRECTLY BELOW, AND IT IS THE ONLY CASE ON THIS PAGE THAT CAN SEE
ONE.** Read the two together: this case says an imaged sentinel is free to share, the twin says a built one
is released exactly once.
```maxon
typealias Integer = int(i64.min to i64.max)

// lint: accept W3001, the pushes must share the boxed sentinel
typealias BoxedArray = Array with Boxed

union Boxed
	plain
	withPayload(n Integer)
	other
end 'Boxed'

let sentinel = Boxed.plain

function tagOf(b Boxed) returns Integer
	return match b 'k'
		plain gives 7
		other gives 8
		withPayload(n) gives n
	end 'k'
end 'tagOf'

function main() returns ExitCode
	var xs = BoxedArray.create(0)
	var i = 0 as Integer
	var sum = 0 as Integer
	while i < 4 'each'
		xs.push(sentinel)
		sum = try sum + tagOf(sentinel) otherwise panic("out of range")
		i = i + 1
	end 'each'
	let first = try xs.get(0) otherwise Boxed.plain
	print("count={xs.count()} sum={sum} first={tagOf(first)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
count=4 sum=28 first=7
```

<!-- test: error.a-boxed-union-constant-cannot-be-read-through-a-payload-less-alternative -->
An `or` pattern binds a payload only on the alternative that names it. `none or some(n)` reads `n` on the
`none` path too, where no pattern bound it, so the arm is refused (E3129) — for a union constant as for any
other scrutinee. Give `none` an arm of its own.
```maxon
typealias Integer = int(i64.min to i64.max)

union Counter
	none
	some(n Integer)
	other
end 'Counter'

let sentinel = Counter.none

function valueOf(c Counter) returns Integer
	return match c 'k'
		none or
		some(n) gives n
		other gives 0
	end 'k'
end 'valueOf'

function main() returns ExitCode
	return try valueOf(sentinel) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3129: specs/static-variables/error.a-boxed-union-constant-cannot-be-read-through-a-payload-less-alternative.maxon:15:3: an arm that binds a payload covers exactly one case, since on another case's path it would read a value no pattern bound; give each case an arm of its own
```

<!-- test: error.a-case-the-union-does-not-declare-is-still-refused -->
⛔ **THE BOUNDARY THAT REMAINS.** Admitting a boxed union's cases does not admit any member name at all:
`noSuchCase` is not a case of `Boxed`, so it is reported where the author wrote it with the diagnostic a body
gives (E3034, *unknown union case*). This refusal is a RULE, which is the whole reason it is the one kept as the
control.
```maxon
typealias Integer = int(i64.min to i64.max)

union Boxed
	plain
	withPayload(n Integer)
	other
end 'Boxed'

let stillRefused = Boxed.noSuchCase

function main() returns ExitCode
	return match stillRefused 'k'
		plain gives 0
		other gives 1
		withPayload(n) gives n as ExitCode
	end 'k'
end 'main'
```
```maxoncstderr
error E3034: <fragment>:10:20: unknown union case: 'noSuchCase'
```

<!-- test: error.a-case-the-union-does-not-declare-is-refused-in-a-body -->
```maxon
typealias Integer = int(i64.min to i64.max)

union Boxed
	plain
	withPayload(n Integer)
	other
end 'Boxed'

function main() returns ExitCode
	let stillRefused = Boxed.noSuchCase
	return match stillRefused 'k'
		plain gives 0
		other gives 1
		withPayload(n) gives n as ExitCode
	end 'k'
end 'main'
```
```maxoncstderr
error E3034: <fragment>:11:21: unknown union case: 'noSuchCase'
```

### AN ARRAY LITERAL OF ENUM CASES

⭐⭐ **AND SO IS AN ARRAY OF THEM.** The scalar half above folds `let JumpTableBaseReg = X64Register.r10`;
this is the same fact one level down — `let calleeSavedOrder = [X64Register.rbx, X64Register.r12, …]`
(`Targets/X64/X64PrologueEpilogue.maxon:117`), which is how three of the compiler's own backends write their
register tables, plus the lexer's 256-entry `charClassTable`.

⚠ **THE ELEMENT CARRIES THE ENUM'S NAME AND THE KIND DOES NOT, which is not an arbitrary split.** The KIND
says which FAMILY the array belongs to; the enum's name lives on the ELEMENT because that is where the
walk has it. `constArrayValueType` reads it off element 0 — the first element fixes the instance — and the
homogeneity test compares the name as well as the kind.

⛔ **A KIND COMPARISON ALONE WOULD ACCEPT A PROGRAM WITH NO TYPE.**
A test of `constArrayElementKindOf(elem) != element` alone is a KIND comparison:
`[Reg.rcx, CharClass.tab]` is two enums and ONE kind, so it would be accepted and then typed from
whichever element the walk saw first. `constArrayElementsAgree` compares the name for the enum kind and
for no other, because no other element kind has one.

⛔⛔ **AND THE CONTENT HASH NEEDS THE NAME TOO.** An array global's readers depend on its LABEL and its
element TYPE and deliberately NOT on its values — so the elements are not hashed, and without the name
`[Reg.rcx]` and `[CharClass.other]` have the same kind and the same label, hash identically, and a file
edited from one to the other is answered from the other's parse. Its two neighbours can hash a shape alone
because their kind IS their element type; `enumCase` is a family.

<!-- test: an-array-literal-of-enum-cases-is-a-top-level-constant -->
Read three ways — iterated, counted, and indexed — because the instance is what the element name decides and each
reads it differently.
```maxon
typealias Integer = int(i64.min to i64.max)

enum Reg
	rcx
	rdx
	rax
	r10
end 'Reg'

let calleeSaved = [Reg.rcx, Reg.rdx, Reg.r10]

function ordinalOf(r Reg) returns Integer
	return try r.ordinal as Integer otherwise panic("out of range")
end 'ordinalOf'

function main() returns ExitCode
	var total = 0 as Integer
	for r in calleeSaved 'each'
		total = try total + ordinalOf(r) otherwise panic("out of range")
	end 'each'
	let first = try calleeSaved.get(0) otherwise panic("get")
	print("count={calleeSaved.count()} total={total} first={ordinalOf(first)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
count=3 total=4 first=0
```

<!-- test: error.an-array-literal-may-not-mix-two-enums -->
⭐ **THE CASE A KIND-ONLY COMPARISON WOULD LET THROUGH.** Two enums, one kind. Accepted, this array
would be typed `Array with Reg` and hold a `CharClass` in its second slot.
```maxon
enum Reg
	rcx
	rdx
end 'Reg'

enum CharClass
	other
	tab
end 'CharClass'

let mixed = [Reg.rcx, CharClass.tab]

function main() returns ExitCode
	return mixed.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.an-array-literal-may-not-mix-two-enums.maxon:12:23: the elements of this literal are 'CharClass' and 'Reg', and no one type holds both: give them one type
```

### A STATIC MEMBER'S VISIBILITY IS THE MEMBER'S, NOT ITS TYPE'S

<!-- test: error.an-unmarked-static-read-from-another-directory -->
An unmarked static member is visible in the declaring directory's subtree only, while the type
around it stays exported and nameable everywhere. A reader outside the subtree may therefore write
`Config` and must still be refused `used`, at the member token — the base is not the problem here and a
sentence about it sends the author to a name that is perfectly visible.

```maxon
// --- file: dir_a/config.maxon
export type Config
	static let used = 42 as FullRangeInt
end 'Config'

// --- file: dir_b/main.maxon
function main() returns ExitCode
	return dir_a.Config.used
end 'main'
```
```maxoncstderr
error E3008: dir_b/specs/static-variables/error.an-unmarked-static-read-from-another-directory.maxon:9:22: 'Config.used' is not exported from module dir_a: mark it 'export' to use it from module dir_b
```

<!-- test: error.static-bound-name-on-a-struct-base -->
⭐ **THE ONE SHAPE WHERE THE DOOR MUST CHOOSE.** The member is spelled like a numeric bound, but the
base is a type the author declared and a declared type has a static roster to answer from. The roster
wins: the honest sentence is about what `Box` does not have, and it is anchored on the member.

⚠ Answered as a bound, the refusal lands on the BASE token and reads `Expected 'a sized numeric type
(u8/u16/u32/u64/i8/i16/i32/i64/f32/f64)' but got 'Box'` — a demand the author
never made of a name that resolved perfectly well. Nothing in either suite pins the alternative, which
is why this case exists.

⚠ A ranged ALIAS base is a different question and keeps the bound reading;
`specs/type-name-collision.md` holds that case and this arm deliberately does not claim it.
```maxon
typealias Num = int(0 to 100)

type Box
	export var n as Num
end 'Box'

function main() returns ExitCode
	return Box.min
end 'main'
```
```maxoncstderr
error E2073: <fragment>:9:13: type 'Box' has no static member named 'min'
```

<!-- test: global-union-array-literal -->
A union case's payload operand is read only by the enum-construct op, so a dead-op scan that
cannot see that read deletes the literal the case was built from.
```maxon
typealias Val = int(-100 to 100)

union Op
	add(value Val)
	nop
	skip
end 'Op'

let globalOps = [Op.add(7), Op.nop]

function main() returns ExitCode
	let first = try globalOps.get(0) otherwise Op.nop
	return match first 'check'
		add(v) gives try v as ExitCode otherwise panic("out of range")
		nop gives 99
		skip gives 98
	end 'check'
end 'main'
```
```exitcode
7
```

<!-- test: global-bytestring-map-with-union-array -->
A module-level `let` map keyed by byte strings whose values are records a literal factory builds, in a program that also builds an array of union cases: the lookup of `if` finds kind 1 and the map counts 2, so `main` exits 0.
```maxon
typealias Kind = int(0 to 100)

typealias Val = int(-100 to 100)

type KeywordInfo
	export var kind as Kind
	export var helpText as String

	static function create(kind Kind, consumes helpText String) returns KeywordInfo
		return Self{kind: kind, helpText: helpText}
	end 'create'
end 'KeywordInfo'

union Op
	add(value Val)
	nop
	skip
end 'Op'

typealias OpArray = Array with Op

let keywordMap = [b"if": KeywordInfo.create(1, helpText: "Conditional statement."), b"else": KeywordInfo.create(2, helpText: "Alternative branch.")]

function main() returns ExitCode
	var ops = OpArray.create(0)
	ops.push(Op.add(1))
	ops.push(Op.nop)
	let info = try keywordMap.get(b"if") otherwise KeywordInfo.create(0, helpText: "")
	if info.kind != 1 'badLookup'
		return 1
	end 'badLookup'
	return 0 if ops.count() == 2 and keywordMap.count() == 2 else 2
end 'main'
```
```exitcode
0
```

<!-- test: global-map-with-union-values -->
The enum-construct sits directly inside the map literal's value buffer, so the payload read and
the map's element-assign chain are pruned by one and the same pass.
```maxon
typealias Val = int(-100 to 100)

union Op
	add(value Val)
	nop
	skip
end 'Op'

let opMap = [b"add": Op.add(5), b"nop": Op.nop]

function main() returns ExitCode
	let op = try opMap.get(b"add") otherwise Op.nop
	return match op 'check'
		add(v) gives try v as ExitCode otherwise panic("out of range")
		nop gives 99
		skip gives 98
	end 'check'
end 'main'
```
```exitcode
5
```

<!-- test: error.live-global-survives-dead-global-pruning -->
The initializer of a module-level `let` map calls `describe`, which is no literal factory, so the call is refused (E3220) at the call itself, whichever globals the program reads and whichever it leaves unread.
```maxon
typealias Kind = int(0 to 100)

type KeywordInfo
	export var kind as Kind
	export var helpText as String

	static function create(kind Kind, consumes helpText String) returns KeywordInfo
		return Self{kind: kind, helpText: helpText}
	end 'create'
end 'KeywordInfo'

function describe(n Kind) returns String
	return "kind {n}"
end 'describe'

let keywordMap = [b"if": KeywordInfo.create(1, helpText: describe(1)), b"else": KeywordInfo.create(2, helpText: describe(2))]

public let unusedNames = StringArray.create(0)

function main() returns ExitCode
	let info = try keywordMap.get(b"else") otherwise KeywordInfo.create(0, helpText: "")
	if info.helpText != "kind 2" 'badHelp'
		return 1
	end 'badHelp'
	return 0 if keywordMap.count() == 2 and info.kind == 2 else 2
end 'main'
```
```maxoncstderr
error E3220: <fragment>:17:58: the initializer of 'keywordMap' calls 'describe': a raw value calls nothing but a static `create`-style function whose body is one `return Self{...}` of its parameters and constants, and a module-level or static `let` initializer calls nothing but such a function, `create` of an Array or a FixedArray and a case of a union, so write a literal, or build the value where it is used
```

<!-- test: module-union-read-initializer -->
The declared initializer reaches `main` neither read nor written on the way, so the tag read must
find the case the declaration named.
```maxon
typealias Small = int(0 to 100)

union Hold
	unowned
	owned(v Small)
end 'Hold'

let hold = Hold.owned(9)

function main() returns ExitCode
	return match hold 'm'
		unowned gives 0
		owned(v) gives v
	end 'm'
end 'main'
```
```exitcode
9
```

⭐⭐ **A CONSTANT'S TAG IS NOT ITS IDENTITY.** `named` covers every declared `enum` AND every boxed `union`;
`genericInstance` covers every container. A slot check that compared only the tag would admit a `Status` case
into a `Colour` field and a `Map` box into an `Array` field. Both cases below are `E3005`, reported where and
as the same call in a function body reports it — at the factory's name — and each is followed by that body
twin.

<!-- test: error.const-fold-union-case-into-enum-field -->
A union case is not an enum case: `Status.idle` passed where `Mixed.create` takes a `Colour` is refused (E3005) in the initializer of a module-level `let`, as it is in a body.
```maxon
typealias Num = int(0 to 1000)

enum Colour
	red
	green
end 'Colour'

union Status
	idle
	busy(n Num)
end 'Status'

type Mixed
	export var c as Colour
	export var n as Num

	static function create(c Colour, n Num) returns Mixed
		return Self{c: c, n: n}
	end 'create'
end 'Mixed'

let Bad = Mixed.create(Status.idle, n: 4)

function main() returns ExitCode
	return Bad.n as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:23:17: argument type mismatch for 'c': expected 'Colour', got 'Status'
```

<!-- test: error.union-case-into-enum-field-in-a-function-body -->
```maxon
typealias Num = int(0 to 1000)

enum Colour
	red
	green
end 'Colour'

union Status
	idle
	busy(n Num)
end 'Status'

type Mixed
	export var c as Colour
	export var n as Num

	static function create(c Colour, n Num) returns Mixed
		return Self{c: c, n: n}
	end 'create'
end 'Mixed'

function main() returns ExitCode
	let Bad = Mixed.create(Status.idle, n: 4)
	return Bad.n as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:24:18: argument type mismatch for 'c': expected 'Colour', got 'Status'
```

The container half of the same rule. A `Map`'s box and an `Array`'s record are both `genericInstance`, and
they are not the same record at all: read back through the array surface, `H.xs.count()` loads a `Map` box's
second word as a `__ManagedMemory` length.

<!-- test: error.const-fold-map-into-array-field -->
A `Map` built by `Counts.create()` in the initializer of a module-level `let` is refused (E3220): of the `create` functions only those of an `Array` and a `FixedArray` are called there, so no map is handed to a factory that takes an array.
```maxon
typealias Num = int(0 to 1000)

typealias NumArray = Array with Num

typealias Counts = Map with (String, Num)

type Holder
	export var xs as NumArray

	static function create(consumes xs NumArray) returns Holder
		return Self{xs: xs}
	end 'create'
end 'Holder'

let H = Holder.create(Counts.create())

function main() returns ExitCode
	return H.xs.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3220: <fragment>:16:23: the initializer of 'H' calls 'Map.create': a raw value calls nothing but a static `create`-style function whose body is one `return Self{...}` of its parameters and constants, and a module-level or static `let` initializer calls nothing but such a function, `create` of an Array or a FixedArray and a case of a union, so write a literal, or build the value where it is used
```

<!-- test: error.map-into-array-field-in-a-function-body -->
```maxon
typealias Num = int(0 to 1000)

typealias NumArray = Array with Num

typealias Counts = Map with (String, Num)

type Holder
	export var xs as NumArray

	static function create(xs NumArray) returns Holder
		return Self{xs: xs.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let H = Holder.create(Counts.create())
	return H.xs.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/static-variables/error.map-into-array-field-in-a-function-body.maxon:17:17: argument type mismatch for 'xs': expected 'NumArray', got 'Counts'
```

<!-- test: a-var-copy-of-a-let-global-receives-a-push-on-a-container-field -->
A `var` bound to a module-level `let` record holds a copy: a `push` on its container field grows the copy to 1 element and the `let` record still counts 0.
```maxon
typealias Count = int(0 to u64.max)

typealias CountArray = Array with Count

type Holder
	export var items as CountArray

	static function make(consumes items CountArray) returns Holder
		return Holder{items: items}
	end 'make'
end 'Holder'

let G = Holder.make(CountArray.create(0))

function main() returns ExitCode
	var v = G
	v.items.push(1)
	print("{G.items.count()} {v.items.count()}\n")
	return 0
end 'main'
```
```stdout
0 1
```
```exitcode
0
```

<!-- test: error.let-global-field-passed-to-a-writing-callee -->
A field of a module-level `let` record handed to a callee that writes it is refused at the call (E2013): the callee takes the field `mutates`, and a constant has no variable to write.
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count

	static function make() returns Box
		return Box{n: 1}
	end 'make'
end 'Box'

type Holder
	export var inner as Box

	static function make(consumes inner Box) returns Holder
		return Holder{inner: inner}
	end 'make'
end 'Holder'

let G = Holder.make(Box.make())

function bump(mutates b Box)
	b.n = 99
end 'bump'

function main() returns ExitCode
	bump(G.inner)
	print("{G.inner.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:27:9: the 'mutates' parameter 'b' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: a-var-copy-of-a-let-global-field-handed-to-a-writing-callee -->
A `var` bound to a module-level `let` record holds a copy: the callee that writes the copy's field sets it to 99 and the `let` record still reads 1.
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count

	static function make() returns Box
		return Box{n: 1}
	end 'make'
end 'Box'

type Holder
	export var inner as Box

	static function make(consumes inner Box) returns Holder
		return Holder{inner: inner}
	end 'make'
end 'Holder'

let G = Holder.make(Box.make())

function bump(mutates b Box)
	b.n = 99
end 'bump'

function main() returns ExitCode
	var v = G
	bump(v.inner)
	print("{G.inner.n} {v.inner.n}\n")
	return 0
end 'main'
```
```stdout
1 99
```
```exitcode
0
```

<!-- test: error.let-global-field-receives-a-self-writing-method -->
A receiver-writing method called on a field of a module-level `let` record is refused (E2013): the field is part of a constant, so `bump` has no variable to write.
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count

	static function make() returns Box
		return Box{n: 1}
	end 'make'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Box'

type Holder
	export var inner as Box

	static function make(consumes inner Box) returns Holder
		return Holder{inner: inner}
	end 'make'
end 'Holder'

let G = Holder.make(Box.make())

function main() returns ExitCode
	G.inner.bump()
	print("{G.inner.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:27:4: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: a-var-copy-of-a-let-global-receives-a-self-writing-method-on-a-field -->
A `var` bound to a module-level `let` record holds a copy: `bump` on its field takes the copy to 2 and the `let` record still reads 1.
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count

	static function make() returns Box
		return Box{n: 1}
	end 'make'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Box'

type Holder
	export var inner as Box

	static function make(consumes inner Box) returns Holder
		return Holder{inner: inner}
	end 'make'
end 'Holder'

let G = Holder.make(Box.make())

function main() returns ExitCode
	var v = G
	v.inner.bump()
	print("{G.inner.n} {v.inner.n}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: error.let-global-container-field-passed-to-a-pushing-callee -->
A container field of a module-level `let` record handed to a callee that pushes is refused at the call (E2013): the callee takes the array `mutates`, and a constant has no variable to write.
```maxon
typealias Count = int(0 to u64.max)

typealias CountArray = Array with Count

type Holder
	export var items as CountArray

	static function make(consumes items CountArray) returns Holder
		return Holder{items: items}
	end 'make'
end 'Holder'

let G = Holder.make(CountArray.create(0))

function fill(mutates xs CountArray)
	xs.push(1)
end 'fill'

function main() returns ExitCode
	fill(G.items)
	print("{G.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:21:9: the 'mutates' parameter 'xs' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: a-var-copy-of-a-let-global-container-field-handed-to-a-pushing-callee -->
A `var` bound to a module-level `let` record holds a copy: the callee that pushes grows the copy's array to 1 element and the `let` record's array still counts 0.
```maxon
typealias Count = int(0 to u64.max)

typealias CountArray = Array with Count

type Holder
	export var items as CountArray

	static function make(consumes items CountArray) returns Holder
		return Holder{items: items}
	end 'make'
end 'Holder'

let G = Holder.make(CountArray.create(0))

function fill(mutates xs CountArray)
	xs.push(1)
end 'fill'

function main() returns ExitCode
	var v = G
	fill(v.items)
	print("{G.items.count()} {v.items.count()}\n")
	return 0
end 'main'
```
```stdout
0 1
```
```exitcode
0
```

<!-- test: error.let-binding-of-a-let-global-field-receives-a-self-writing-method -->
A `let` bound to a field of a module-level `let` record would be a second name for a part of the constant while `bump` writes it: the field is part of a value built where it is read, so it cannot be moved out of it (E3901).
```maxon
typealias Count = int(0 to u64.max)

type Box
	export var n as Count

	static function make() returns Box
		return Box{n: 1}
	end 'make'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Box'

type Holder
	export var inner as Box

	static function make(consumes inner Box) returns Holder
		return Holder{inner: inner}
	end 'make'
end 'Holder'

let G = Holder.make(Box.make())

function main() returns ExitCode
	let i = G.inner
	i.bump()
	print("{G.inner.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:27:12: a part of a temporary value cannot be moved out of it into variable 'i', because the temporary is dropped when the statement ends; copy it with '.clone()'
```

<!-- test: a-let-global-stored-into-a-var-field-is-a-copy -->
Storing a module-level `let` record into the `var` field of a record a function takes `mutates` stores a copy: the later write through the field changes the copy to 99 and the `let` record still reads 1.
```maxon
typealias Count = int(0 to u64.max)

type Config
	export var level as Count

	static function make() returns Config
		return Config{level: 1}
	end 'make'
end 'Config'

type Bag
	export var cfg as Config

	static function make() returns Bag
		return Bag{cfg: Config.make()}
	end 'make'
end 'Bag'

let G = Config.make()

function adopt(mutates b Bag)
	b.cfg = G
end 'adopt'

function poke(mutates b Bag)
	b.cfg.level = 99
end 'poke'

function main() returns ExitCode
	var b = Bag.make()
	adopt(b)
	poke(b)
	print("{G.level} {b.cfg.level}\n")
	return 0
end 'main'
```
```stdout
1 99
```
```exitcode
0
```

<!-- test: a-clone-of-a-let-global-stored-into-a-var-field-may-be-written -->
The explicit `clone()` of a module-level `let` record stored into a `var` field gives the same result: the field holds its own copy, written to 99, and the `let` record reads 1.
```maxon
typealias Count = int(0 to u64.max)

type Config
	export var level as Count

	static function make() returns Config
		return Config{level: 1}
	end 'make'
end 'Config'

type Bag
	export var cfg as Config

	static function make() returns Bag
		return Bag{cfg: Config.make()}
	end 'make'
end 'Bag'

let G = Config.make()

function adopt(mutates b Bag)
	b.cfg = G.clone()
end 'adopt'

function poke(mutates b Bag)
	b.cfg.level = 99
end 'poke'

function main() returns ExitCode
	var b = Bag.make()
	adopt(b)
	poke(b)
	print("{G.level} {b.cfg.level}\n")
	return 0
end 'main'
```
```stdout
1 99
```
```exitcode
0
```

<!-- test: a-top-level-let-map-with-cast-values-reads-back-typed -->
A cast names its type at file scope too, so a top-level `let` map built from `as Count` values is a typed map that reads back as `Count`.
```maxon
let Tally = [b"one": 1 as Count, b"two": 2 as Count, b"three": 3 as Count]

function show(v Count)
	print("{v}\n")
end 'show'

function main() returns ExitCode
	let one = try Tally.get(b"one") otherwise 0
	show(one)
	print("{Tally.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
3
```

<!-- test: error.a-top-level-let-map-values-keep-their-alias -->
The alias a file-scope cast names is the column's type, so a read of it does not pass where another alias is declared.
```maxon
typealias Score = int(0 to 100)

let Tally = [b"one": 1 as Count]

function show(v Score)
	print("{v}\n")
end 'show'

function main() returns ExitCode
	let one = try Tally.get(b"one") otherwise 0
	show(one)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:2: argument type mismatch for 'v': expected 'Score', got 'Count' — 'Score' does not hold every value of 'Count': cast it with 'as Score', which fails or converts a value outside 'Score', or give it a type that 'Score' holds
```

<!-- test: a-top-level-character-is-a-record-slot -->
A character initializer is the expression a body would write, so the global holds a `Character` record that
is read as it was built.
```maxon
let c = 'x'

let d = 'é'

function main() returns ExitCode
	print("{c}{d}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
xé
```

### A static member's initializer ends at the line holding the closing bracket of a kept `match` block

<!-- test: error.a-match-expression-in-a-call-argument-of-a-static-let -->
The initializer of a module-level or `static` `let` calls `tag`, and a module-level initializer calls nothing, so the program is refused (E3220).
```maxon
enum Mode
	quiet
	loud
end 'Mode'

function tag(text String, tail String) returns String
	return "{text}{tail}"
end 'tag'

type Holder
	static let LABEL = tag(match Mode.loud 'm'
		quiet gives "quiet"
		loud gives "loud"
	end 'm', tail: "!")
	static let NEXT = "next"
end 'Holder'

function main() returns ExitCode
	print("{Holder.LABEL} {Holder.NEXT}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3220: specs/static-variables/error.a-match-expression-in-a-call-argument-of-a-static-let.maxon:12:21: the initializer of 'Holder.LABEL' calls 'tag': a raw value calls nothing but a static `create`-style function whose body is one `return Self{...}` of its parameters and constants, and a module-level or static `let` initializer calls nothing but such a function, `create` of an Array or a FixedArray and a case of a union, so write a literal, or build the value where it is used
```

<!-- test: error.a-return-in-a-handler-block-of-a-static-let-names-the-initializer -->
```maxon
enum ParseError implements Error
	bad
end 'ParseError'

function parse(n Count) returns Count throws ParseError
	if n > 5 'big'
		throw ParseError.bad
	end 'big'
	return n
end 'parse'

type Config
	static let LEVEL = try parse(3) otherwise (e) 'h'
		return 3
	end 'h'
end 'Config'

function main() returns ExitCode
	print("{Config.LEVEL}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2080: specs/static-variables/error.a-return-in-a-handler-block-of-a-static-let-names-the-initializer.maxon:15:3: `return` has no function to leave in the initializer of 'LEVEL' — end a handler there with `panic(…)`, or give the `try` a fallback value with `otherwise <expr>`
```

<!-- test: error.a-return-in-a-handler-block-of-a-static-record-let-names-the-initializer -->
```maxon
enum ParseError implements Error
	bad
end 'ParseError'

type Config
	export let level as Count

	static function create(level Count) returns Config
		return Self{level: level}
	end 'create'
end 'Config'

function makeConfig(n Count) returns Config throws ParseError
	if n > 5 'big'
		throw ParseError.bad
	end 'big'
	return Config.create(n)
end 'makeConfig'

type Settings
	static let CONFIG = try makeConfig(3) otherwise (e) 'h'
		return Config.create(4)
	end 'h'
end 'Settings'

function main() returns ExitCode
	print("{Settings.CONFIG.level}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2080: specs/static-variables/error.a-return-in-a-handler-block-of-a-static-record-let-names-the-initializer.maxon:23:3: `return` has no function to leave in the initializer of 'CONFIG' — end a handler there with `panic(…)`, or give the `try` a fallback value with `otherwise <expr>`
```

### A closure's body names the type's parameters

A static let whose closure names the type's parameters, by a call on a typealias of them or of one of the type's own
statics, is one for each instance of the type, as one that writes them outside a closure is.

<!-- test: static-variables.a-closure-that-calls-on-an-alias-of-the-instance-is-one-per-instance -->
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function noop() returns String
		return "r"
	end 'noop'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B
	typealias P = Each with B

	static let f = function() gives "{P.sizeU()}"

	static function go() returns String
		return f()
	end 'go'
end 'Third'

typealias Q = Third with Quiet

typealias L = Third with Loud

function main() returns ExitCode
	print("{Q.go()} {L.go()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
u8 u16
```

<!-- test: static-variables.a-closure-that-calls-on-an-alias-of-the-instance-is-one-per-instance-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function noop() returns String
		return "r"
	end 'noop'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B
	export typealias P = Each with B

	export static let f = function() gives "{P.sizeU()}"

	export static function go() returns String
		return f()
	end 'go'
end 'Third'

// --- file: main.maxon
typealias Q = lib.Third with lib.Quiet

typealias L = lib.Third with lib.Loud

function main() returns ExitCode
	print("{Q.go()} {L.go()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
u8 u16
```

<!-- test: static-variables.a-closure-that-calls-through-a-bound-on-an-alias-is-one-per-instance -->
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function noop() returns String
		return "r"
	end 'noop'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B where B implements Tap, B implements Droppable
	typealias P = Each with B

	static let f = function() gives "{P.size()}"

	static function go() returns String
		return f()
	end 'go'
end 'Third'

typealias Q = Third with Quiet

typealias L = Third with Loud

function main() returns ExitCode
	print("{Q.go()} {L.go()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s8 s16
```

<!-- test: static-variables.a-closure-that-calls-through-a-bound-on-an-alias-is-one-per-instance-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function noop() returns String
		return "r"
	end 'noop'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B where B implements Tap, B implements Droppable
	export typealias P = Each with B

	export static let f = function() gives "{P.size()}"

	export static function go() returns String
		return f()
	end 'go'
end 'Third'

// --- file: main.maxon
typealias Q = lib.Third with lib.Quiet

typealias L = lib.Third with lib.Loud

function main() returns ExitCode
	print("{Q.go()} {L.go()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s8 s16
```

<!-- test: static-variables.a-closure-that-calls-on-an-alias-is-read-through-an-instance -->
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function noop() returns String
		return "r"
	end 'noop'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B
	typealias P = Each with B

	static let f = function() gives "{P.sizeU()}"

	static function go() returns String
		return f()
	end 'go'
end 'Third'

typealias Q = Third with Quiet

typealias L = Third with Loud

function main() returns ExitCode
	print("{Q.f()} {L.f()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
u8 u16
```

<!-- test: static-variables.a-closure-that-calls-on-an-alias-is-read-through-an-instance-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function noop() returns String
		return "r"
	end 'noop'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B
	export typealias P = Each with B

	export static let f = function() gives "{P.sizeU()}"

	export static function go() returns String
		return f()
	end 'go'
end 'Third'

// --- file: main.maxon
typealias Q = lib.Third with lib.Quiet

typealias L = lib.Third with lib.Loud

function main() returns ExitCode
	print("{Q.f()} {L.f()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
u8 u16
```

<!-- test: static-variables.a-closure-that-calls-a-static-of-its-type-is-one-per-instance -->
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function noop() returns String
		return "r"
	end 'noop'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B
	typealias P = Each with B

	static let f = function() gives "{own()}{Self.own()}"

	static function go() returns String
		return f()
	end 'go'

	static function own() returns String
		return "o{sizeof(B)}"
	end 'own'
end 'Third'

typealias Q = Third with Quiet

typealias L = Third with Loud

function main() returns ExitCode
	print("{Q.go()} {L.go()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
o8o8 o16o16
```

<!-- test: static-variables.a-closure-that-calls-a-static-of-its-type-is-one-per-instance-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function noop() returns String
		return "r"
	end 'noop'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B
	export typealias P = Each with B

	export static let f = function() gives "{own()}{Self.own()}"

	export static function go() returns String
		return f()
	end 'go'

	export static function own() returns String
		return "o{sizeof(B)}"
	end 'own'
end 'Third'

// --- file: main.maxon
typealias Q = lib.Third with lib.Quiet

typealias L = lib.Third with lib.Loud

function main() returns ExitCode
	print("{Q.go()} {L.go()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
o8o8 o16o16
```

<!-- test: static-variables.error.a-closure-that-names-a-parameter-is-read-through-an-instance -->
`noop` reads no parameter. The value names one all the same, so nothing says which instance `Third.f` is.
```maxon
interface Tap
	function tap() returns String
end 'Tap'

type Quiet implements Tap
	var n as FullRangeInt

	static function make() returns Self
		return Self{n: 5}
	end 'make'

	function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

type Loud implements Tap
	var n as FullRangeInt
	var s as String

	static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

type Each uses U
	var k as FullRangeInt

	static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	static function noop() returns String
		return "r"
	end 'noop'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

type Third uses B
	typealias P = Each with B

	static let f = function() gives "{P.noop()}"
end 'Third'

function main() returns ExitCode
	print("{Third.f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/static-variables/static-variables.error.a-closure-that-names-a-parameter-is-read-through-an-instance.maxon:54:10: 'Third.f' is one for each instance of 'Third', since its value names the type's parameters, and nothing here says which: read it through an instance, as 'Items.f' after `typealias Items = Third with ...`
```

<!-- test: static-variables.error.a-closure-that-names-a-parameter-is-read-through-an-instance-across-modules -->
```maxon
// --- file: lib/lib.maxon
export interface Tap
	function tap() returns String
end 'Tap'

export type Quiet implements Tap
	export var n as FullRangeInt

	export static function make() returns Self
		return Self{n: 5}
	end 'make'

	export function tap() returns String
		return "q"
	end 'tap'
end 'Quiet'

export type Loud implements Tap
	export var n as FullRangeInt
	export var s as String

	export static function make() returns Self
		return Self{n: 9, s: "x"}
	end 'make'

	export function tap() returns String
		return "L"
	end 'tap'
end 'Loud'

export type Each uses U
	export var k as FullRangeInt

	export static function size() returns String where U implements Tap
		return "s{sizeof(U)}"
	end 'size'

	export static function noop() returns String
		return "r"
	end 'noop'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

export type Third uses B
	export typealias P = Each with B

	export static let f = function() gives "{P.noop()}"
end 'Third'

// --- file: main.maxon
function main() returns ExitCode
	print("{lib.Third.f()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/static-variables/static-variables.error.a-closure-that-names-a-parameter-is-read-through-an-instance-across-modules.maxon:56:10: 'Third.f' is one for each instance of 'Third', since its value names the type's parameters, and nothing here says which: read it through an instance, as 'Items.f' after `typealias Items = Third with ...`
```

<!-- test: static-variables.a-static-lets-value-names-a-parameter-wherever-it-is-written -->
Each of these names the type's parameters, so each is read through an instance: through `Self`'s typealias, a closure
inside the closure, a static whose default names them, another such static let, by its bare name or through the type's own,
a generic call whose type argument is inferred from a value of one, a `sizeof`, and a handler's statements. A call's type
arguments and a cast are inferred from, or write, a type that the value names.
```maxon
typealias Tag = int(0 to 1000000)

type Wide
	var a as Tag
	var b as Tag
end 'Wide'

type Each uses U
	var k as Tag

	static function make() returns Self
		return Self{k: 7}
	end 'make'

	static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

typealias Sizer = function() returns String

function apply(g Sizer) returns String
	return g()
end 'apply'

function shown(x T) uses T returns String
	return "w{sizeof(T)}"
end 'shown'

enum Failure implements Error
	bad
end 'Failure'

function passes() returns String throws Failure
	return "x"
end 'passes'

type Third uses B
	typealias P = Each with B

	static let member = function() gives Self.P.sizeU()
	static let nested = function() gives apply(function() gives P.sizeU())
	static let omitted = function() gives defaulted()
	static let read = function() gives omitted()
	static let named = function() gives Third.read()
	static let inferred = function() gives shown(P.make())
	static let sized = function() gives apply(function() gives "n{sizeof(B)}")
	static let handled = function() gives try passes() otherwise 'recover'
		panic("{P.sizeU()}")
	end 'recover'

	static function defaulted(n String = P.sizeU()) returns String
		return n.clone()
	end 'defaulted'
end 'Third'

typealias Q = Third with Tag

typealias L = Third with Wide

function main() returns ExitCode
	print("{Q.member()} {Q.nested()} {Q.omitted()} {Q.read()} {Q.named()} {Q.inferred()} {Q.sized()} {Q.handled()}\n")
	print("{L.member()} {L.nested()} {L.omitted()} {L.read()} {L.named()} {L.inferred()} {L.sized()} {L.handled()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
u4 u4 u4 u4 u4 w4 n4 x
u8 u8 u8 u8 u8 w4 n8 x
```

<!-- test: static-variables.a-static-lets-value-names-a-parameter-wherever-it-is-written-across-modules -->
```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Wide
	export var a as Tag
	export var b as Tag
end 'Wide'

export type Each uses U
	export var k as Tag

	export static function make() returns Self
		return Self{k: 7}
	end 'make'

	export static function sizeU() returns String
		return "u{sizeof(U)}"
	end 'sizeU'
end 'Each'

typealias Sizer = function() returns String

function apply(g Sizer) returns String
	return g()
end 'apply'

function shown(x T) uses T returns String
	return "w{sizeof(T)}"
end 'shown'

enum Failure implements Error
	bad
end 'Failure'

function passes() returns String throws Failure
	return "x"
end 'passes'

export type Third uses B
	typealias P = Each with B

	export static let member = function() gives Self.P.sizeU()
	export static let nested = function() gives apply(function() gives P.sizeU())
	export static let omitted = function() gives defaulted()
	export static let read = function() gives omitted()
	export static let named = function() gives Third.read()
	export static let inferred = function() gives shown(P.make())
	export static let sized = function() gives apply(function() gives "n{sizeof(B)}")
	export static let handled = function() gives try passes() otherwise 'recover'
		panic("{P.sizeU()}")
	end 'recover'

	export static function defaulted(n String = P.sizeU()) returns String
		return n.clone()
	end 'defaulted'
end 'Third'

// --- file: main.maxon
typealias Q = lib.Third with lib.Tag

typealias L = lib.Third with lib.Wide

function main() returns ExitCode
	print("{Q.member()} {Q.nested()} {Q.omitted()} {Q.read()} {Q.named()} {Q.inferred()} {Q.sized()} {Q.handled()}\n")
	print("{L.member()} {L.nested()} {L.omitted()} {L.read()} {L.named()} {L.inferred()} {L.sized()} {L.handled()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
u4 u4 u4 u4 u4 w4 n4 x
u8 u8 u8 u8 u8 w4 n8 x
```

<!-- test: static-variables.a-unions-or-an-extensions-static-named-bare-names-the-parameters -->
A union's static and an extension's are named by their bare names too. `fixed` names a concrete instance and no
parameter, so it is one value, read through the type.
```maxon
typealias Tag = int(0 to 1000000)

type Wide
	var a as Tag
	var b as Tag
end 'Wide'

union Pick uses T
	none

	static function own() returns String
		return "p{sizeof(T)}"
	end 'own'

	static let f = function() gives own()
end 'Pick'

type Third uses B
	static let fixed = function() gives Fixed.extra()
end 'Third'

typealias Fixed = Third with Tag

extension Third
	static function extra() returns String
		return "e{sizeof(B)}"
	end 'extra'

	static let g = function() gives extra()
end 'Third'

typealias N = Pick with Tag

typealias W = Pick with Wide

typealias Q = Third with Tag

typealias L = Third with Wide

function main() returns ExitCode
	print("{N.f()} {W.f()} {Q.g()} {L.g()} {Third.fixed()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
p4 p8 e4 e8 e4
```

<!-- test: static-variables.a-unions-or-an-extensions-static-named-bare-names-the-parameters-across-modules -->
```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Wide
	export var a as Tag
	export var b as Tag
end 'Wide'

export union Pick uses T
	none

	export static function own() returns String
		return "p{sizeof(T)}"
	end 'own'

	export static let f = function() gives own()
end 'Pick'

export type Third uses B
	export static let fixed = function() gives Fixed.extra()
end 'Third'

typealias Fixed = Third with Tag

extension Third
	export static function extra() returns String
		return "e{sizeof(B)}"
	end 'extra'

	export static let g = function() gives extra()
end 'Third'

// --- file: main.maxon
typealias N = lib.Pick with lib.Tag

typealias W = lib.Pick with lib.Wide

typealias Q = lib.Third with lib.Tag

typealias L = lib.Third with lib.Wide

function main() returns ExitCode
	print("{N.f()} {W.f()} {Q.g()} {L.g()} {lib.Third.fixed()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
p4 p8 e4 e8 e4
```
