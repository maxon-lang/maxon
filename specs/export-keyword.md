---
feature: export-keyword
status: stable
keywords: [export, visibility, module, function, type]
category: infrastructure
---

# Export Keyword

## Documentation

### Export Keyword

All declarations — functions, types, enums, typealiases, and top-level bindings — are visible by default to every file in their declaring directory and its subdirectories. The `export` keyword makes them visible to every file. Without `export`, a file in another directory cannot use the declaration.

```text
export function publicApi() returns Integer
  return privateHelper()
end 'publicApi'

function privateHelper() returns Integer
  return 42
end 'privateHelper'
```

A file outside the declaring directory's subtree that names an unexported declaration is refused with E3008.

### Exporting Types

Types can be exported to make them available to every file. Without `export`, a type is usable only within its directory's subtree:

```text
export type Point
  export var x as Integer
  export var y as Integer
end 'Point'
```

### Exporting Enums

Enums follow the same visibility rules as types:

```text
export enum Color
  red
  green
  blue
end 'Color'
```

Without `export`, an enum is visible only within its declaring directory's subtree.

### Exporting Type Aliases

Typealiases are also directory-scoped by default. Use `export` for visibility in every file:

```text
export typealias Score = int(0 to 100)
```

The standard library makes its commonly-used aliases `public`, such as `ExitCode`, `Byte`, `ElementIndex` and `ByteArray`. A library declaration without `public` is hidden from author code, bare and qualified. An author cannot edit the file that declares it, so for a program it does not exist: naming it is refused as naming what nothing declares (an undefined function or variable, an unknown type, a member the type lacks), and no refusal suggests it. Inside the library, and between a program's own modules, a hidden name is `E3008` (`E3014` for a field), which says what to mark.

### Exporting Methods

Methods within types can be individually exported:

```text
export type Calculator
  var result as Integer

  export function add(n Integer)
    result = result + n
  end 'add'

  function internalReset()
    result = 0
  end 'internalReset'
end 'Calculator'
```

### Namespace Disambiguation

A file's namespace is the directory it lives in (see `specs/namespaces.md`). When two files in different directories both export a function with the same bare name, an unqualified call from a third file is ambiguous and must be rewritten with the directory-qualified form:

```text
// math/ops.maxon and text/ops.maxon both export 'add'.
// In app/main.maxon:
let result1 = math.add(1, 2)         // calls math/ops.maxon's add
let result2 = text.add("hi", "lo")   // calls text/ops.maxon's add
```

A bare `add(...)` from `app/main.maxon` is rejected by the self-hosted compiler with E3095:

```text
error E3095: Ambiguous bare-name call to 'add': more than one visible declaration matches it.
  Qualify it as one of: math.add, text.add
```

When there is no collision, unqualified cross-file calls continue to work via the cross-file fallback. See `specs/namespaces.md` for the canonical resolution rules and the `error.cross-file-bare-name-ambiguous` test that pins this diagnostic.

The same model applies to **type names** — typealiases, types, enums, unions and interfaces: two exported declarations of one bare name in different directories are accepted at decl time, and a bare reference from a third file is rejected with **E3063** (`Ambiguous type name 'Score': more than one visible declaration matches it. Qualify it as one of: api.Score, legacy.Score`). The user writes `api.Score` or `legacy.Score` to disambiguate; a project-root declaration is `export.Score` and the standard library's is `stdlib.Score`. A file whose own directory declares one means that one by its bare name, and so does a file elsewhere when the project root declares one; the standard library's declarations never make a bare name ambiguous, and a visible author declaration is what the bare name means. Two typealiases of one name in one directory are E3061 — qualification cannot tell them apart. See `specs/typealias-collision.md` for the canonical tests.

Qualification never bypasses visibility: a file cannot write the name of a type hidden from it, bare or qualified (E3008). It may still hold a value of such a type, since an exported function's result may be less visible than the function, and through that value it reaches the type's exported members: a field, a method, an extension method, an accessor, and the calls the compiler makes on the value's behalf (interpolation's `toString`, `match`). A member that is not exported is refused there too (E3008), the `==` and ordering operators and `for` iteration included. An exported field, parameter or typealias target may not name a hidden type (E3167). A value held at an exported interface answers that interface's requirements whatever type stands behind it.

## Tests

<!-- test: export-function-basic -->
```maxon
// --- file: api/lib.maxon
export typealias Integer = int(i64.min to i64.max)

export function helper() returns Integer
	return 21
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	return try api.helper() + api.helper() otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: export-type-basic -->
```maxon
// --- file: api/shapes.maxon
export typealias Integer = int(i64.min to i64.max)

export type Point
	var x as Integer
	var y as Integer

	export function sum() returns Integer
		return try x + y otherwise panic("out of range")
	end 'sum'

	export static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

// --- file: app/main.maxon
function main() returns ExitCode
	let p = api.Point.create(20, y: 22)
	return try p.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: non-export-function-works -->
```maxon

typealias Integer = int(i64.min to i64.max)

function helper() returns Integer
	return 42
end 'helper'

function main() returns ExitCode
	return try helper() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: mixed-export-and-non-export -->
```maxon
// --- file: api/lib.maxon
export typealias Integer = int(i64.min to i64.max)

export function publicFunc() returns Integer
	return try privateFunc() + 20 otherwise panic("out of range")
end 'publicFunc'

function privateFunc() returns Integer
	return 22
end 'privateFunc'

// --- file: app/main.maxon
function main() returns ExitCode
	return try api.publicFunc() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: export-typealias-basic -->
⚠ This gates the `Array with T` TYPEALIAS reaching another file, and the `export` keyword is
load-bearing in it: strip `export` and the alias is unreachable from `app/main.maxon`, so the
declaring file is told `E3062: unused typealias: 'IntArray'` and the use site loses its type name.
`error.non-exported-typealias-cross-file` below pins both halves of that refusal.
```maxon
// --- file: api/types.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias IntArray = Array with Integer

// --- file: app/main.maxon
function main() returns ExitCode
	var arr = api.IntArray.create(0)
	arr.push(42)
	return try (arr.get(0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: export-typealias-in-type-field -->
```maxon
// --- file: api/types.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias IntArray = Array with Integer

export type Container
	export var items as IntArray

	export static function create() returns Self
		return Container{items: IntArray.create(0)}
	end 'create'

	export function add(mutates self, n Integer)
		items.push(n)
	end 'add'

	export function sum() returns Integer
		var total = 0 as Integer
		for item in items 'loop'
			total = try total + item otherwise panic("out of range")
		end 'loop'
		return total
	end 'sum'
end 'Container'

// --- file: app/main.maxon
function main() returns ExitCode
	var c = api.Container.create()
	c.add(20)
	c.add(22)
	return try c.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: export-typealias-as-return-type -->
The same reach in RETURN position — and the same caveat as `export-typealias-basic`:
the `export` keyword is inert here, so what this gates is the instance typealias
resolving to one type across a file boundary.
```maxon
// --- file: api/types.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias IntArray = Array with Integer

export function makeArray() returns IntArray
	var arr = IntArray.create(0)
	arr.push(42)
	return arr
end 'makeArray'

// --- file: app/main.maxon
function main() returns ExitCode
	let arr = api.makeArray()
	return try (try arr.get(0) otherwise 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: non-export-typealias-in-same-file -->
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(42)
	return try (arr.get(0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: exported-function-cross-file -->
```maxon
// --- file: api/helper.maxon
export typealias Integer = int(i64.min to i64.max)

export function helper() returns Integer
	return 42
end 'helper'

// --- file: app/main.maxon
function main() returns ExitCode
	return try api.helper() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: non-exported-function-same-file -->
```maxon

typealias Integer = int(i64.min to i64.max)

function privateHelper() returns Integer
	return 99
end 'privateHelper'

function main() returns ExitCode
	return try privateHelper() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: error.non-exported-function-cross-file -->
```maxon
// --- file: lib/helper.maxon
typealias Integer = int(i64.min to i64.max)

function privateHelper() returns Integer
	return 99
end 'privateHelper'

// --- file: main.maxon
function main() returns ExitCode
	return privateHelper()
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.non-exported-function-cross-file.maxon:11:9: 'privateHelper' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.typealias-with-unknown-element-type -->
```maxon
typealias BadArray = Array with UnknownType

type Container
	var items as BadArray
end 'Container'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/export-keyword/error.typealias-with-unknown-element-type.maxon:2:33: Unknown type 'UnknownType'
```

<!-- test: exported-type-cross-file -->
```maxon
// --- file: api/point.maxon
export typealias Integer = int(i64.min to i64.max)

export type Point
	export var x as Integer
	export var y as Integer

	export static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

// --- file: app/main.maxon
function main() returns ExitCode
	let p = api.Point.create(20, y: 22)
	return try p.x + p.y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.non-exported-type-cross-file -->
```maxon
// --- file: lib/point.maxon
typealias Integer = int(i64.min to i64.max)

type InternalPoint
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'InternalPoint'

// --- file: main.maxon
function main() returns ExitCode
	let p = InternalPoint.create(42)
	return p.x
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.non-exported-type-cross-file.maxon:15:10: 'InternalPoint' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.a-hidden-type-written-in-a-parameter-is-refused-once -->
A parameter typed with a type its file may not name is refused at the written name, and every use of the value
it binds is that one refusal.
```maxon
// --- file: lib/point.maxon
type InternalPoint
	export var x as ExitCode

	export function get() returns ExitCode
		return self.x
	end 'get'
end 'InternalPoint'

export function helper() returns ExitCode
	return 0
end 'helper'

// --- file: main.maxon
function total(p InternalPoint) returns ExitCode
	return p.x + p.get()
end 'total'

function main() returns ExitCode
	return lib.helper()
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.a-hidden-type-written-in-a-parameter-is-refused-once.maxon:16:18: 'InternalPoint' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.a-hidden-generic-typealias-written-in-a-parameter-is-refused-once -->
A parameter typed with a typealias its file may not name is refused at that name. Reading a field of the value
is no second refusal, of the type the alias denotes.
```maxon
// --- file: lib/alias.maxon
type Box uses T
	export var v as T
end 'Box'

typealias StrBox = Box with String

export function helper() returns ExitCode
	let unused = 0 as ExitCode
	return unused
end 'helper'

// --- file: main.maxon
function total(b StrBox) returns ExitCode
	print("{b.v}\n")
	return 0
end 'total'

function main() returns ExitCode
	return lib.helper()
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.a-hidden-generic-typealias-written-in-a-parameter-is-refused-once.maxon:15:18: 'StrBox' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.a-non-exported-types-static-is-refused-across-files -->
Calling a static names its type, and the type's tier is what refuses the name: an exported static of a type that is
not exported cannot be called from another file.
```maxon
// --- file: lib/point.maxon
type InternalPoint
	export static function answer() returns ExitCode
		return 42
	end 'answer'
end 'InternalPoint'

// --- file: main.maxon
function main() returns ExitCode
	return InternalPoint.answer()
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.a-non-exported-types-static-is-refused-across-files.maxon:11:9: 'InternalPoint' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: a-hidden-generic-types-field-is-read-through-a-value -->
A file that may not name a type still holds a value of it that an exported function returned, and reads the
exported fields of that value.
```maxon
// --- file: lib/lib.maxon
type Box uses T
	export var v as T

	static function make(consumes v T) returns Self
		return Self{v: v}
	end 'make'
end 'Box'

typealias StrBox = Box with String

export function boxed() returns StrBox
	return StrBox.make("boxed")
end 'boxed'

// --- file: main.maxon
function main() returns ExitCode
	let b = lib.boxed()
	print("{b.v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
boxed
```

<!-- test: a-hidden-types-field-is-written-through-a-value -->
An exported field of a type another file may not name is written through a value the file holds, and the
write is the value's.
```maxon
// --- file: lib/lib.maxon
type Box uses T
	export var v as T

	static function make(consumes v T) returns Self
		return Self{v: v}
	end 'make'
end 'Box'

typealias StrBox = Box with String

export function boxed() returns StrBox
	return StrBox.make("boxed")
end 'boxed'

// --- file: main.maxon
function main() returns ExitCode
	var b = lib.boxed()
	b.v = "changed"
	print("{b.v}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
changed
```

<!-- test: a-hidden-types-method-is-called-through-a-value -->
An exported method of a type another file may not name is called through a value the file holds.
```maxon
// --- file: lib/lib.maxon
type Box uses T
	var v as T

	static function make(consumes v T) returns Self
		return Self{v: v}
	end 'make'

	export function get() returns T where T implements Copyable
		return self.v.clone()
	end 'get'
end 'Box'

typealias StrBox = Box with String

export function boxed() returns StrBox
	return StrBox.make("boxed")
end 'boxed'

// --- file: main.maxon
function main() returns ExitCode
	let b = lib.boxed()
	print("{b.get()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
boxed
```

<!-- test: a-hidden-types-extension-method-is-called-through-a-value -->
An extension's exported method belongs to the type it extends, and is called through a value of that type the
file holds without naming it.
```maxon
// --- file: lib/lib.maxon
export typealias Integer = int(i64.min to i64.max)

type Inner
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Inner'

extension Inner
	export function doubled() returns Integer
		return try self.n * 2 otherwise panic("out of range")
	end 'doubled'
end 'Inner'

export function inner() returns Inner
	return Inner.make(21)
end 'inner'

// --- file: main.maxon
function main() returns ExitCode
	let i = lib.inner()
	print("{i.doubled()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: a-hidden-enums-method-is-called-through-a-value -->
```maxon
// --- file: lib/lib.maxon
enum Mode
	fast
	slow

	export function isFast() returns bool
		return self == Mode.fast
	end 'isFast'
end 'Mode'

export function mode() returns Mode
	return Mode.fast
end 'mode'

// --- file: main.maxon
function main() returns ExitCode
	let m = lib.mode()
	if m.isFast() 'fast'
		return 42
	end 'fast'
	return 0
end 'main'
```
```exitcode
42
```

<!-- test: a-hidden-enums-accessor-is-read-through-a-value -->
A case's `name`, `ordinal` and `rawValue` are members of the enum, and are read through a value of it that the
file holds without naming the enum.
```maxon
// --- file: lib/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export function mode() returns Mode
	return Mode.slow
end 'mode'

// --- file: main.maxon
function main() returns ExitCode
	let m = lib.mode()
	print("{m.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
slow
```

<!-- test: a-hidden-type-answers-through-an-exported-interface -->
A value held at an exported interface is that interface's surface, so its requirements stay callable whatever type
stands behind it.
```maxon
// --- file: lib/lib.maxon
export typealias Integer = int(i64.min to i64.max)

export interface Answer
	function answer() returns Integer
end 'Answer'

type Hidden implements Answer
	var value as Integer

	static function make() returns Self
		return Self{value: 42}
	end 'make'

	export function answer() returns Integer
		return self.value
	end 'answer'
end 'Hidden'

export function pick() returns Answer
	return Hidden.make()
end 'pick'

// --- file: main.maxon
function main() returns ExitCode
	let a = lib.pick()
	print("{a.answer()}\n")
	return 0
end 'main'
```
```stdout
42
```

<!-- test: a-hidden-interfaces-method-is-called-through-a-value -->
A value held at an interface the reading file may not name exposes that interface's requirements.
```maxon
// --- file: lib/lib.maxon
export typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Square implements Shape
	var side as Integer

	static function make(side Integer) returns Self
		return Self{side: side}
	end 'make'

	export function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

export function shape() returns Shape
	return Square.make(6)
end 'shape'

// --- file: main.maxon
function main() returns ExitCode
	let s = lib.shape()
	print("{s.area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
36
```

<!-- test: a-hidden-types-to-string-is-called-through-interpolation -->
Interpolating a value calls its type's `toString`, which the file reaches through a value of a type it may not
name.
```maxon
// --- file: lib/lib.maxon
typealias Integer = int(i64.min to i64.max)

type Point implements Stringable
	var x as Integer

	static function make(x Integer) returns Self
		return Self{x: x}
	end 'make'

	export function toString() returns String
		return "p{self.x}"
	end 'toString'
end 'Point'

export function point() returns Point
	return Point.make(4)
end 'point'

// --- file: main.maxon
function main() returns ExitCode
	let p = lib.point()
	print("{p}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
p4
```

<!-- test: error.a-hidden-types-equals-is-refused-through-the-equality-operator -->
`==` on two values calls their type's `equals`, which the type does not export.
```maxon
// --- file: lib/lib.maxon
export typealias Integer = int(i64.min to i64.max)

type Point implements Equatable
	var x as Integer

	static function make(x Integer) returns Self
		return Self{x: x}
	end 'make'

	function equals(other Self) returns bool
		return self.x == other.x
	end 'equals'
end 'Point'

export type Pair
	export var first as Point
	export var second as Point

	export static function make() returns Self
		return Self{first: Point.make(4), second: Point.make(4)}
	end 'make'
end 'Pair'

// --- file: main.maxon
function main() returns ExitCode
	let pair = lib.Pair.make()
	if pair.first == pair.second 'same'
		return 42
	end 'same'
	return 0
end 'main'
```
```maxoncstderr
error E3167: lib/specs/export-keyword/error.a-hidden-types-equals-is-refused-through-the-equality-operator.maxon:18:22: exported field 'lib.Pair.first' names unexported type 'Point' in its type
error E3167: lib/specs/export-keyword/error.a-hidden-types-equals-is-refused-through-the-equality-operator.maxon:19:23: exported field 'lib.Pair.second' names unexported type 'Point' in its type
error E3008: specs/export-keyword/error.a-hidden-types-equals-is-refused-through-the-equality-operator.maxon:29:16: 'Point.equals' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.a-hidden-types-compare-is-refused-through-an-ordering-operator -->
`<` on two values calls their type's `compare`, which the type does not export.
```maxon
// --- file: lib/lib.maxon
export typealias Integer = int(i64.min to i64.max)

type Point implements Comparable
	var x as Integer

	static function make(x Integer) returns Self
		return Self{x: x}
	end 'make'

	function compare(other Self) returns Ordering
		if self.x < other.x 'lower'
			return Ordering.lessThan
		end 'lower'
		if self.x > other.x 'higher'
			return Ordering.greaterThan
		end 'higher'
		return Ordering.equalTo
	end 'compare'
end 'Point'

export type Pair
	export var first as Point
	export var second as Point

	export static function make() returns Self
		return Self{first: Point.make(3), second: Point.make(4)}
	end 'make'
end 'Pair'

// --- file: main.maxon
function main() returns ExitCode
	let pair = lib.Pair.make()
	if pair.first < pair.second 'ordered'
		return 42
	end 'ordered'
	return 0
end 'main'
```
```maxoncstderr
error E3167: lib/specs/export-keyword/error.a-hidden-types-compare-is-refused-through-an-ordering-operator.maxon:24:22: exported field 'lib.Pair.first' names unexported type 'Point' in its type
error E3167: lib/specs/export-keyword/error.a-hidden-types-compare-is-refused-through-an-ordering-operator.maxon:25:23: exported field 'lib.Pair.second' names unexported type 'Point' in its type
error E3008: specs/export-keyword/error.a-hidden-types-compare-is-refused-through-an-ordering-operator.maxon:35:16: 'Point.compare' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.a-hidden-types-iteration-is-refused-through-a-for-loop -->
A `for` loop over a value calls its type's `createIterator`, which the type does not export.
```maxon
// --- file: lib/lib.maxon
export typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Cursor
	var items as IntArray
	var pos as Integer

	static function create(items IntArray) returns Self throws IterationError
		if items.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items.clone(), pos: 0}
	end 'create'

	function current() returns Integer
		return try self.items.get(try self.pos as ElementIndex otherwise panic("out of range")) otherwise panic("oob")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try self.pos + 1 otherwise panic("out of range")) >= (self.items.count() as Integer) 'atEnd'
			throw IterationError.exhausted
		end 'atEnd'
		self.pos = try self.pos + 1 otherwise panic("out of range")
	end 'advance'
end 'Cursor'

type Seq
	var items as IntArray

	static function make() returns Self
		return Self{items: [10, 20, 12]}
	end 'make'

	function createIterator() returns Cursor throws IterationError
		return try Cursor.create(self.items)
	end 'createIterator'
end 'Seq'

export type Holder
	export var seq as Seq

	export static function make() returns Self
		return Self{seq: Seq.make()}
	end 'make'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let seq = lib.Holder.make().seq
	var sum = 0 as lib.Integer
	for v in seq 'each'
		sum = sum + v
	end 'each'
	return sum as ExitCode
end 'main'
```
```maxoncstderr
error E3167: lib/specs/export-keyword/error.a-hidden-types-iteration-is-refused-through-a-for-loop.maxon:43:20: exported field 'lib.Holder.seq' names unexported type 'Seq' in its type
error E3008: specs/export-keyword/error.a-hidden-types-iteration-is-refused-through-a-for-loop.maxon:54:2: 'Seq.createIterator' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: a-hidden-enum-is-matched-through-a-value -->
Matching a value reads its case, which the file does through a value of an enum it may not name.
```maxon
// --- file: lib/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export function mode() returns Mode
	return Mode.fast
end 'mode'

// --- file: main.maxon
function main() returns ExitCode
	let m = lib.mode()
	match m 'mode'
		fast then return 42
		slow then return 0
	end 'mode'
end 'main'
```
```exitcode
42
```

<!-- test: a-hidden-unions-payload-is-bound-through-a-match -->
```maxon
// --- file: lib/lib.maxon
typealias Integer = int(i64.min to i64.max)

union Reading
	value(n Integer)
	missing
end 'Reading'

export function reading() returns Reading
	return Reading.value(42)
end 'reading'

// --- file: main.maxon
function main() returns ExitCode
	let r = lib.reading()
	match r 'reading'
		value(n) then print("{n}\n")
		missing then print("none\n")
	end 'reading'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: a-hidden-enum-is-interpolated-through-a-value -->
Interpolating a case prints its name, which the file does through a value of an enum it may not name.
```maxon
// --- file: lib/lib.maxon
enum Mode
	fast
	slow
end 'Mode'

export function mode() returns Mode
	return Mode.slow
end 'mode'

// --- file: main.maxon
function main() returns ExitCode
	let m = lib.mode()
	print("{m}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
slow
```

<!-- test: a-hidden-types-values-sort-through-the-librarys-comparable-witness -->
Sorting an array of a hidden type's values calls `compare` through the `Comparable` witness the library's sort
dispatches on, which is the interface's surface rather than the type's, so it stays legal.
```maxon
// --- file: lib/lib.maxon
export typealias Integer = int(i64.min to i64.max)

type Point implements Comparable
	export var x as Integer

	static function make(x Integer) returns Self
		return Self{x: x}
	end 'make'

	function compare(other Self) returns Ordering
		if self.x < other.x 'lower'
			return Ordering.lessThan
		end 'lower'
		if self.x > other.x 'higher'
			return Ordering.greaterThan
		end 'higher'
		return Ordering.equalTo
	end 'compare'
end 'Point'

typealias PointArray = Array with Point

export type Points
	var items as PointArray

	export static function make() returns Self
		return Self{items: [Point.make(3), Point.make(1), Point.make(2)]}
	end 'make'

	export function sort(mutates self)
		self.items.sort()
	end 'sort'

	export function firstX() returns Integer
		let first = try self.items.get(0) otherwise panic("empty")
		return first.x
	end 'firstX'
end 'Points'

// --- file: main.maxon
function main() returns ExitCode
	var points = lib.Points.make()
	points.sort()
	print("{points.firstX()}\n")
	return 0
end 'main'
```
```stdout
1
```

<!-- test: exported-enum-cross-file -->
```maxon
// --- file: api/color.maxon
export enum Color
	red
	green
	blue
end 'Color'

// --- file: app/main.maxon
function main() returns ExitCode
	let c = api.Color.blue
	match c 'check'
		blue then return 42
		red then return 0
		green then return 0
	end 'check'
end 'main'
```
```exitcode
42
```

<!-- test: error.non-exported-enum-cross-file -->
```maxon
// --- file: lib/status.maxon
enum InternalStatus
	ok
	err
end 'InternalStatus'

// --- file: main.maxon
function main() returns ExitCode
	let s = InternalStatus.ok
	return 0
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.non-exported-enum-cross-file.maxon:10:10: 'InternalStatus' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.a-non-exported-unions-case-spawned-across-files -->
```maxon
// --- file: lib/shape.maxon
typealias Radius = int(0 to 100)

union Shape
	circle(r Radius)
	dot
end 'Shape'

// --- file: main.maxon
function main() returns ExitCode
	let p = async Shape.circle(3)
	_ = await p
	return 0
end 'main'
```
```maxoncstderr
error E3008: <fragment>:12:16: 'Shape' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.a-non-exported-unions-case-construction-across-files -->
```maxon
// --- file: lib/shape.maxon
typealias Radius = int(0 to 100)

union Shape
	circle(r Radius)
	dot
end 'Shape'

// --- file: main.maxon
function main() returns ExitCode
	let s = Shape.circle(3)
	match s 'shape'
		circle(r) then return r as ExitCode
		dot then return 0
	end 'shape'
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.a-non-exported-unions-case-construction-across-files.maxon:12:10: 'Shape' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: exported-typealias-cross-file -->
```maxon
// --- file: api/types.maxon
export typealias Score = int(0 to 100)

// --- file: app/main.maxon
function main() returns ExitCode
	let s = 42 as api.Score
	return s
end 'main'
```
```exitcode
42
```

<!-- test: error.non-exported-typealias-cross-file -->
```maxon
// --- file: types/types.maxon
typealias InternalScore = int(0 to 100)

// --- file: main.maxon
function main() returns ExitCode
	let s = 42 as InternalScore
	return s
end 'main'
```
```maxoncstderr
error E3008: <fragment>:7:16: 'InternalScore' is not exported from module types: mark it 'export' to use it from the project root
```

<!-- test: error.duplicate-typealias-same-file -->
```maxon
typealias Score = int(0 to 100)

typealias Score = int(0 to 200)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3061: specs/export-keyword/error.duplicate-typealias-same-file.maxon:4:11: Duplicate typealias 'Score'
```

<!-- test: non-exported-type-same-file -->
```maxon

typealias Integer = int(i64.min to i64.max)

type InternalPoint
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'InternalPoint'

function main() returns ExitCode
	let p = InternalPoint.create(20, y: 22)
	return try p.x + p.y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: exported-var-cross-file -->
Cross-file access to an exported module-level var with a simple constant value.
```maxon
// --- file: api/counter.maxon
export let counter = 10 as ExitCode

// --- file: app/main.maxon
function main() returns ExitCode
	return api.counter
end 'main'
```
```exitcode
10
```

<!-- test: exported-array-let-cross-file -->
Cross-file access to an exported module-level array.
```maxon
// --- file: api/state.maxon
export typealias SmallInt = int(0 to u8.max)

export let shared = [42 as SmallInt]

// --- file: app/main.maxon
function main() returns ExitCode
	return try api.shared.get(0) otherwise 0
end 'main'
```
```exitcode
42
```

<!-- test: error.non-exported-var-cross-file -->
Non-exported module-level var should not be accessible from another file.
```maxon
// --- file: lib/state.maxon
let secret = 99 as ExitCode

// --- file: main.maxon
function main() returns ExitCode
	return secret
end 'main'
```
```maxoncstderr
error E2004: specs/export-keyword/error.non-exported-var-cross-file.maxon:7:9: Undefined variable 'secret': 'secret' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: non-exported-enum-same-file -->
```maxon
enum Direction
	up
	down
end 'Direction'

function main() returns ExitCode
	let d = Direction.up
	match d 'check'
		up then return 42
		down then return 0
	end 'check'
end 'main'
```
```exitcode
42
```

### A hidden alias is judged against EVERY declaration of the name, not the last one recorded

Whether `7 as Score` is legal in a file that declares no `Score` depends on whether ANY declaration of
`Score` is visible to it — not on whichever declaration happened to be recorded last, so the answer does
not depend on the order files are walked, which is alphabetical. **The paths below are load-bearing** —
`lib/a.maxon` sorts before `zz/b.maxon`, so `zz/`'s declaration is the one recorded last, and `lib/`'s
must still be found. `zz/` is outside `lib/`, so `zz/b.maxon` cannot see `lib/`'s alias and is not
ambiguous, and `lib/main.maxon` cannot see `zz/`'s.

<!-- test: exported-alias-found-past-a-later-private-one -->
```maxon
// --- file: lib/a.maxon
typealias Score = int(0 to 100)

// --- file: zz/b.maxon
typealias Score = int(0 to 50)

public function fromB() returns ExitCode
	let s = 3 as Score
	return s
end 'fromB'

// --- file: lib/main.maxon
function main() returns ExitCode
	let s = 7 as Score
	return s
end 'main'
```
```exitcode
7
```

### A hidden alias reached from BOTH a top-level constant and a body

The top-level-constant spelling of the hidden-cast rejection is raised from a transient parser whose
artifact is discarded, so it cannot join the deferred queue the body spelling is drained from, and it
therefore lands ahead of the unused-typealias diagnostic. Same code, same message, same anchor as the
body spelling — only the position in the list differs. This case exists to pin that order so it
cannot drift unnoticed; the body-only order is pinned by
`error.non-exported-typealias-cross-file` above.

<!-- test: error.hidden-alias-const-and-body-cast -->
```maxon
// --- file: types/types.maxon
typealias Dead = int(0 to 100)

// --- file: main.maxon
let K = 5 as Dead

function main() returns ExitCode
	let v = 7 as Dead
	return v + K
end 'main'
```
```maxoncstderr
error E3008: <fragment>:6:14: 'Dead' is not exported from module types: mark it 'export' to use it from the project root
error E3008: <fragment>:9:15: 'Dead' is not exported from module types: mark it 'export' to use it from the project root
```

### A hidden alias of every form is refused in every type position

A non-exported typealias is unreachable from another file whatever its form and wherever another file
writes its name: a parameter type, a return type, a field type, or the head of a static call. Each
spelling gets the hidden-name refusal at the name. The declaring file uses its own alias, so the
declaration is not unused.

<!-- test: error.hidden-ranged-alias-in-every-type-position -->
```maxon
// --- file: lib/probe.maxon
typealias Score = int(0 to 100)

export function probeScore() returns ExitCode
	let s = 3 as Score
	return s
end 'probeScore'

// --- file: main.maxon
type Holder
	var best as Score

	static function create() returns Self
		return Self{best: 0}
	end 'create'

	function isZero() returns bool
		return self.best == 0
	end 'isZero'
end 'Holder'

function kept(s Score) returns Score
	return s
end 'kept'

function main() returns ExitCode
	let h = Holder.create()
	if h.isZero() and kept(4) == 4 'bothHold'
		return probeScore()
	end 'bothHold'
	return 1
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.hidden-ranged-alias-in-every-type-position.maxon:12:14: 'Score' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-ranged-alias-in-every-type-position.maxon:23:17: 'Score' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-ranged-alias-in-every-type-position.maxon:23:32: 'Score' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.hidden-generic-alias-in-every-type-position -->
```maxon
// --- file: lib/probe.maxon
typealias Score = int(0 to 100)

typealias ScoreArray = Array with Score

export function probeScores() returns ExitCode
	var held = ScoreArray.create(0)
	held.push(3)
	return 0 if held.isEmpty() else 3
end 'probeScores'

// --- file: main.maxon
type Holder
	var scores as ScoreArray

	static function create() returns Self
		return Self{scores: ScoreArray.create(0)}
	end 'create'

	function isEmpty() returns bool
		return self.scores.isEmpty()
	end 'isEmpty'
end 'Holder'

function kept(scores ScoreArray) returns ScoreArray
	return scores
end 'kept'

function main() returns ExitCode
	let h = Holder.create()
	let k = kept(ScoreArray.create(0))
	if h.isEmpty() and k.isEmpty() 'bothEmpty'
		return probeScores()
	end 'bothEmpty'
	return 1
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.hidden-generic-alias-in-every-type-position.maxon:15:16: 'ScoreArray' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-generic-alias-in-every-type-position.maxon:18:23: 'ScoreArray' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-generic-alias-in-every-type-position.maxon:26:22: 'ScoreArray' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-generic-alias-in-every-type-position.maxon:26:42: 'ScoreArray' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-generic-alias-in-every-type-position.maxon:32:15: 'ScoreArray' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.hidden-function-alias-in-every-type-position -->
```maxon
// --- file: lib/probe.maxon
typealias Flip = function(bool) returns bool

function same(b bool) returns bool
	return b
end 'same'

function applied(op Flip, b bool) returns bool
	return op(b)
end 'applied'

export function probeFlip() returns ExitCode
	return 2 if applied(same, b: false) else 0
end 'probeFlip'

// --- file: main.maxon
function negate(b bool) returns bool
	return not b
end 'negate'

type Holder
	var op as Flip

	static function create() returns Self
		return Self{op: negate}
	end 'create'

	function run(b bool) returns bool
		return self.op(b)
	end 'run'
end 'Holder'

function chosen(op Flip) returns Flip
	return op
end 'chosen'

function main() returns ExitCode
	let h = Holder.create()
	let f = chosen(negate)
	if h.run(true) or f(true) 'eitherHolds'
		return 1
	end 'eitherHolds'
	return lib.probeFlip()
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.hidden-function-alias-in-every-type-position.maxon:23:12: 'Flip' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-function-alias-in-every-type-position.maxon:34:20: 'Flip' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-function-alias-in-every-type-position.maxon:34:34: 'Flip' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.hidden-tuple-alias-in-every-type-position -->
```maxon
// --- file: lib/probe.maxon
typealias Pair = (bool, bool)

function made() returns Pair
	return (false, true)
end 'made'

export function probePair() returns ExitCode
	let p = made()
	return 1 if p.0 else 0
end 'probePair'

// --- file: main.maxon
type Holder
	var pair as Pair

	static function create() returns Self
		return Self{pair: (true, false)}
	end 'create'

	function first() returns bool
		return self.pair.0
	end 'first'
end 'Holder'

function flipped(p Pair) returns Pair
	return (p.1, p.0)
end 'flipped'

function main() returns ExitCode
	let h = Holder.create()
	let f = flipped((true, false))
	if h.first() and f.1 'bothHold'
		return probePair()
	end 'bothHold'
	return 1
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.hidden-tuple-alias-in-every-type-position.maxon:16:14: 'Pair' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-tuple-alias-in-every-type-position.maxon:27:20: 'Pair' is not exported from module lib: mark it 'export' to use it from the project root
error E3008: specs/export-keyword/error.hidden-tuple-alias-in-every-type-position.maxon:27:34: 'Pair' is not exported from module lib: mark it 'export' to use it from the project root
```

### A member the COMPILER wrote crosses a file boundary

<!-- test: synthesized-clone-crosses-an-exported-type-s-file-boundary -->
⭐ **A RATCHET, NOT A GATE.** `clone` is synthesized for a type whose fields all conform, so nobody
writes it and nobody writes a visibility modifier for it. A stub registered as unexported would be visible
only in `lib/`, and this exact program would be refused with
`E3008: function 'Holder.clone' is not exported` while `a == b` over the identical pair compiled and
ran — one operation, two spellings, disagreeing. The case is here so a change to how a synthesized
member is registered cannot introduce that split silently.

⚠ The `.equals()` sibling is deliberately NOT here: The compiler synthesizes no `equals` at all and answers
`E3004: call to undefined function 'Holder.equals'`. That is a different gap and belongs to its own
row, not to this one.
```maxon
// --- file: lib/holder.maxon
export typealias Integer = int(i64.min to i64.max)

export type Holder
	export var count as Integer
	export var scale as Integer

	export static function make(c Integer, s Integer) returns Holder
		return Holder{count: c, scale: s}
	end 'make'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let h = lib.Holder.make(3, s: 4)
	let c = h.clone()
	return try c.count + c.scale otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

### A STATIC FIELD obeys the export rule its type does

`export` on the type publishes the type, not every slot inside it. A `static var` without its own
`export` is unmarked exactly as a top-level function is, and reading or writing it from another
file is the same refusal with a different noun — `function 'x' is not exported` and
`static 'T.x' is not exported` are one rule.

<!-- test: error.non-exported-static-read-cross-file -->
```maxon
// --- file: lib/holder.maxon
export typealias Count = int(0 to u64.max)

export type Holder
	static let cached = Holder{value: 7}
	export var value as Count
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let a = lib.Holder.cached
	return a.value
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.non-exported-static-read-cross-file.maxon:12:21: 'Holder.cached' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.non-exported-static-constant-assign-cross-file -->
The write is refused at the same token for the same reason. Assignment reaches the member through the
same qualified-name lookup a read does, so a refusal that fired only on the read would be a rule
written once and applied in one of the two places it belongs.

The initializer is a constant because a call-built one cannot express this: a global holding a
SCALAR has its value written into the `.data` image before any code runs, so a factory-built global
must return a record (E2015). `error.non-exported-static-read-cross-file` above carries the call-built
form, whose `Holder.build()` returns one. A call-built SCALAR global would need a guard word per scalar
static rather than the in-band pointer sentinel a record slot allows.
```maxon
// --- file: lib/counter.maxon
export type Counter
	static let hits = 7 as FullRangeInt
end 'Counter'

// --- file: main.maxon
function main() returns ExitCode
	lib.Counter.hits = 9
	return 0
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.non-exported-static-constant-assign-cross-file.maxon:9:14: 'Counter.hits' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.hidden-alias-as-a-top-level-container-create -->
A top-level `<alias>.create()` names the alias, so another directory's unmarked one is refused there as it is in
a body.
```maxon
// --- file: lib/types.maxon
typealias Smalls = Array with ExitCode

export function emptySmalls() returns ExitCode
	let xs = Smalls.create(0)
	print("{xs.count()}")
	return 0
end 'emptySmalls'

// --- file: main.maxon
let G = Smalls.create(0)

function main() returns ExitCode
	print("{G.count()}")
	return lib.emptySmalls()
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.hidden-alias-as-a-top-level-container-create.maxon:12:9: 'Smalls' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.hidden-alias-as-a-top-level-set-from-head -->
A top-level `<alias> from […]` names the alias, so another directory's unmarked one is refused there as it is in
a body.
```maxon
// --- file: lib/types.maxon
typealias Counts = Set with ExitCode

export function probeCounts() returns ExitCode
	let s = Counts from [1, 2]
	print("{s.count()}")
	return 0
end 'probeCounts'

// --- file: main.maxon
let S = Counts from [3, 4]

function main() returns ExitCode
	print("{S.count()}")
	return lib.probeCounts()
end 'main'
```
```maxoncstderr
error E3008: specs/export-keyword/error.hidden-alias-as-a-top-level-set-from-head.maxon:12:9: 'Counts' is not exported from module lib: mark it 'export' to use it from the project root
```
