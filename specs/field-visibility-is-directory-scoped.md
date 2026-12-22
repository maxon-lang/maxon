---
feature: field-visibility-is-directory-scoped
status: stable
keywords: field, visibility, export, E3014, directory-scope, encapsulation
category: type-system
---
# Field Visibility Is Scoped To The Type's DIRECTORY

## Documentation

An unexported field is reachable from every file in the directory that declares its type: a method of another type,
a free function and an `extension` written there all read and write it. A reader in any other directory, a
subdirectory of that directory included, is refused with `E3014`, `field 'T.f' is not exported`, at the field token,
whether it reaches the field through a value, through `self` in an `extension`, or by its bare name. The standard
library's types are declared under `stdlib/`, outside every program directory, and a program is told of no declaration
there that it cannot name: an unexported field of a library type does not exist for it. Naming one is `E3018`, `type 'T'
has no field named 'f'`, and by its bare name `E2004`, `Undefined variable 'f'`.

The gate is the declaring type's directory, never the reading body's type and never its file. A compiler that
asked "am I inside the declaring type?" would refuse the same-directory readers below, and one that asked "am I
inside any type?" would let another directory's methods reach the field.

Every spelling of the field is refused alike, because each asks the one field resolution: `value.field`, `self.field`,
the bare name in an extension and in a closure inside it, `self.field = value` in a static function of an extension, a
field that a `Self{...}` literal of an extension gives, and a field of an enum's raw value. The read and the write are
pinned separately, and each spelling has a case of its own. A bare name that is an unmarked static let or typealias of
a type of the program, declared in its body or in an extension in the type's directory, is `E3008`, as `Self.limit` is,
and never reads as undefined or as another declaration of the module: the member outranks the module's own declaration of its name,
exported or not, and the refusal says so.

## Tests

<!-- test: another-type-in-the-same-file-reads-an-unmarked-field -->
`type B`'s method reads `type A`'s unmarked field. Same file, different type: the directory is the gate, so the
read is legal.
```maxon

typealias Integer = int(i64.min to i64.max)

type A
	var secret as Integer

	static function create() returns Self
		return A{secret: 17}
	end 'create'
end 'A'

type B
	var n as Integer

	static function create() returns Self
		return B{n: 0}
	end 'create'

	function peek() returns Integer
		let a = A.create()
		return try a.secret + n otherwise panic("out of range")
	end 'peek'
end 'B'

function main() returns ExitCode
	let b = B.create()
	return try b.peek() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
17
```

<!-- test: another-type-in-the-same-file-writes-an-unmarked-field -->
The WRITE half of the same access, pinned separately.
```maxon

typealias Integer = int(i64.min to i64.max)

type A
	var secret as Integer

	static function create() returns Self
		return A{secret: 0}
	end 'create'
end 'A'

type B
	var n as Integer

	static function create() returns Self
		return B{n: 0}
	end 'create'

	function poke() returns Integer
		var a = A.create()
		a.secret = 42
		return try a.secret + n otherwise panic("out of range")
	end 'poke'
end 'B'

function main() returns ExitCode
	let b = B.create()
	return try b.poke() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: own-type-reaches-its-own-private-field -->
`type A`'s own method reaches A's unexported field through a LOCAL of its own type, not through `self`.
```maxon

typealias Integer = int(i64.min to i64.max)

type A
	var secret as Integer

	static function create(v Integer) returns Self
		return A{secret: v}
	end 'create'

	function sumWith() returns Integer
		let other = A.create(20)
		return try secret + other.secret otherwise panic("out of range")
	end 'sumWith'
end 'A'

function main() returns ExitCode
	let a = A.create(22)
	return try a.sumWith() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.a-type-in-another-directory-cannot-read-an-unmarked-field -->
`Box` is exported and its field `v` is unmarked, so a method of a type in another directory may name `Box` and
may not read `v`. The diagnostic points at the FIELD token, never at the value it is read from.
```maxon
// --- file: lib/box.maxon
export type Box
	var v as ExitCode

	export static function create(v ExitCode) returns Self
		return Self{v: v}
	end 'create'
end 'Box'

// --- file: app/main.maxon
type Reader
	var n as ExitCode

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function peek() returns ExitCode
		let b = lib.Box.create(5)
		return b.v + n
	end 'peek'
end 'Reader'

function main() returns ExitCode
	return Reader.create().peek()
end 'main'
```
```maxoncstderr
error E3014: app/specs/field-visibility-is-directory-scoped/error.a-type-in-another-directory-cannot-read-an-unmarked-field.maxon:21:12: field 'Box.v' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.a-type-in-another-directory-cannot-write-an-unmarked-field -->
The WRITE half, refused at the same token for the same reason.
```maxon
// --- file: lib/box.maxon
export type Box
	var v as ExitCode

	export static function create(v ExitCode) returns Self
		return Self{v: v}
	end 'create'
end 'Box'

// --- file: app/main.maxon
type Writer
	var n as ExitCode

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function poke() returns ExitCode
		let b = lib.Box.create(5)
		b.v = 9
		return n
	end 'poke'
end 'Writer'

function main() returns ExitCode
	return Writer.create().poke()
end 'main'
```
```maxoncstderr
error E3014: app/specs/field-visibility-is-directory-scoped/error.a-type-in-another-directory-cannot-write-an-unmarked-field.maxon:21:5: field 'Box.v' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-read-an-unmarked-field-of-the-extended-type -->
`Map` is declared in the standard library, so its unmarked field `tableDirectory` does not exist for a program: in an
`extension Map`, `self.tableDirectory` is a field the type lacks.

```maxon
typealias Index = Map with (String, Count)

extension Map
	function slots() returns Count
		return self.tableDirectory.count()
	end 'slots'
end 'Map'

function main() returns ExitCode
	var index = Index.create()
	index.upsert("key", value: 1)
	return try index.slots() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3018: specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-read-an-unmarked-field-of-the-extended-type.maxon:6:15: type 'Map with (Key, Value)' has no field named 'tableDirectory'
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-write-an-unmarked-field-of-the-extended-type -->
A write of an unmarked field would break the type's invariants, and it is refused the same way.

```maxon
typealias Index = Map with (String, Count)

extension Map
	function corrupt()
		self.globalDepth = 0
	end 'corrupt'
end 'Map'

function main() returns ExitCode
	var index = Index.create()
	index.corrupt()
	return 0
end 'main'
```
```maxoncstderr
error E3018: specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-write-an-unmarked-field-of-the-extended-type.maxon:6:8: type 'Map with (Key, Value)' has no field named 'globalDepth'
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-read-an-unmarked-field-by-its-bare-name -->
The bare spelling of the same read is an undefined name.

```maxon
typealias Index = Map with (String, Count)

extension Map
	function slots() returns Count
		return tableDirectory.count()
	end 'slots'
end 'Map'

function main() returns ExitCode
	var index = Index.create()
	index.upsert("key", value: 1)
	return try index.slots() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2004: specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-read-an-unmarked-field-by-its-bare-name.maxon:6:10: Undefined variable 'tableDirectory'
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-write-an-unmarked-field-by-its-bare-name -->
The bare spelling of the write.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	function poke(mutates self)
		hidden = 3
	end 'poke'
end 'Box'

function main() returns ExitCode
	var b = lib.Box.create(7)
	b.poke()
	return 0
end 'main'
```
```maxoncstderr
error E3014: app/specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-write-an-unmarked-field-by-its-bare-name.maxon:14:3: field 'Box.hidden' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-read-an-unmarked-field-by-its-bare-name-in-a-closure -->
A closure inside the extension's method names the field by its bare name as the method does.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	function probe() returns ExitCode
		let f = function() gives hidden
		return f()
	end 'probe'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.create(7)
	return b.probe()
end 'main'
```
```maxoncstderr
error E3014: app/specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-read-an-unmarked-field-by-its-bare-name-in-a-closure.maxon:14:28: field 'Box.hidden' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-give-an-unmarked-field-in-a-static-factory -->
A static function of the extension gives a field of the value it returns with `self.field = value`, which names the
field as `self.hidden` names it anywhere else.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'

	export function value() returns ExitCode
		return hidden
	end 'value'
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	static function make() returns Self
		self.hidden = 2
		return Self{}
	end 'make'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.make()
	return b.value()
end 'main'
```
```maxoncstderr
error E3014: app/specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-give-an-unmarked-field-in-a-static-factory.maxon:18:8: field 'Box.hidden' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-give-an-unmarked-field-in-a-record-literal -->
A record literal that an extension writes with `Self` names the field it sets, so an unmarked one is refused at the
field, whoever writes the literal.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden = 0 as ExitCode
	export var shown = 0 as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	static function make() returns Self
		return Self{hidden: 2}
	end 'make'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.make()
	return b.shown
end 'main'
```
```maxoncstderr
error E3014: app/specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-give-an-unmarked-field-in-a-record-literal.maxon:15:15: field 'Box.hidden' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.a-module-cannot-read-an-unmarked-field-of-the-raw-value-of-an-enum-of-another-directory -->
A field of the record that backs an enum's raw values is read off the case by its name, which is the field's own
spelling, so its visibility is the field's.

```maxon
// --- file: lib/op.maxon
export type Meta
	var hidden as ExitCode
	export var shown as ExitCode
end 'Meta'

export enum Op
	add = Meta{hidden: 1, shown: 2}
end 'Op'

// --- file: app/main.maxon
function main() returns ExitCode
	let op = lib.Op.add
	return op.hidden
end 'main'
```
```maxoncstderr
error E3014: app/specs/field-visibility-is-directory-scoped/error.a-module-cannot-read-an-unmarked-field-of-the-raw-value-of-an-enum-of-another-directory.maxon:15:12: field 'Meta.hidden' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-name-an-unmarked-static-let-by-its-bare-name -->
A bare name in the extension names the static let whether or not the module may name it, and an unmarked one is refused
as `Self.limit` is.

```maxon
// --- file: lib/box.maxon
export type Box
	static let limit = 4 as ExitCode

	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	function probe() returns ExitCode
		return limit
	end 'probe'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.create(7)
	return b.probe()
end 'main'
```
```maxoncstderr
error E3008: app/specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-name-an-unmarked-static-let-by-its-bare-name.maxon:16:10: 'Box.limit' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-name-an-unmarked-typealias-by-its-bare-name -->
A typealias that the type's body declares is a member of the type, which a bare name in the extension names and the
module may not.

```maxon
// --- file: lib/box.maxon
export type Box
	typealias Inner = int(0 to 9)

	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	function probe() returns ExitCode
		let i = 3 as Inner
		return i as ExitCode
	end 'probe'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.create(7)
	return b.probe()
end 'main'
```
```maxoncstderr
error E3008: app/specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-name-an-unmarked-typealias-by-its-bare-name.maxon:16:16: 'Box.Inner' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-name-an-unmarked-static-let-as-a-parameter-default -->
The default of a parameter of the extension's method is a bare name in the extension too.

```maxon
// --- file: lib/box.maxon
export type Box
	static let limit = 4 as ExitCode

	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	function probe(n ExitCode = limit) returns ExitCode
		return n
	end 'probe'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.create(7)
	return b.probe()
end 'main'
```
```maxoncstderr
error E3008: app/specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-name-an-unmarked-static-let-as-a-parameter-default.maxon:15:30: 'Box.limit' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: an-extension-outside-the-types-directory-names-an-exported-static-let-that-another-extension-declares-by-its-bare-name -->
A static let that another extension of the type declares, in the type's directory, is a member of the type as one of its
body is: an exported one is named by its bare name in an extension of another module, as `Self.extra` names it.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: lib/ext.maxon
extension Box
	export static let extra = 3 as ExitCode
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	function probe() returns ExitCode
		return extra
	end 'probe'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.create(7)
	return b.probe()
end 'main'
```
```exitcode
3
```

<!-- test: error.an-extension-outside-the-types-directory-cannot-name-an-unmarked-static-let-that-another-extension-declares-by-its-bare-name -->
An unmarked static let that another extension of the type declares is refused by its bare name as one of the type's body
is: the name is the member's whether or not the module may name it.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: lib/ext.maxon
extension Box
	static let quiet = 2 as ExitCode
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	function probe() returns ExitCode
		return quiet
	end 'probe'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.create(7)
	return b.probe()
end 'main'
```
```maxoncstderr
error E3008: app/specs/field-visibility-is-directory-scoped/error.an-extension-outside-the-types-directory-cannot-name-an-unmarked-static-let-that-another-extension-declares-by-its-bare-name.maxon:19:10: 'Box.quiet' is not exported from module lib: mark it 'export' to use it from module app
```

<!-- test: error.a-hidden-static-let-of-another-extension-outranks-the-modules-own-let-of-its-name -->
The member the bare name means outranks the module's own declaration of that name, so the refusal is the member's, never
the module's value; the message names the declaration that is outranked and how to reach it.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: lib/ext.maxon
extension Box
	static let quiet = 2 as ExitCode
end 'Box'

// --- file: app/main.maxon
let quiet = 9 as ExitCode

extension lib.Box
	function probe() returns ExitCode
		return quiet
	end 'probe'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.create(7)
	return b.probe()
end 'main'
```
```maxoncstderr
error E3008: app/specs/field-visibility-is-directory-scoped/error.a-hidden-static-let-of-another-extension-outranks-the-modules-own-let-of-its-name.maxon:21:10: 'Box.quiet' is not exported from module lib: mark it 'export' to use it from module app; the bare name 'quiet' means that member, which outranks module app's own 'quiet': rename the module's declaration, or write it 'app.quiet'
```

<!-- test: an-exported-static-let-of-another-extension-outranks-the-modules-own-let-of-its-name -->
An exported member outranks the module's own declaration of its name in an extension of the type: the bare name reads the
member, and the module's own let is read by its module's name.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: lib/ext.maxon
extension Box
	export static let extra = 3 as ExitCode
end 'Box'

// --- file: app/main.maxon
let extra = 9 as ExitCode

extension lib.Box
	function probe() returns ExitCode
		return extra + app.extra
	end 'probe'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.create(7)
	return b.probe()
end 'main'
```
```exitcode
12
```

<!-- test: error.a-hidden-typealias-outranks-the-modules-own-typealias-of-its-name -->
The same rule for a typealias: the member's refusal says that the module's own typealias of the name is outranked.

```maxon
// --- file: lib/box.maxon
export type Box
	typealias Inner = int(0 to 9)

	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: app/main.maxon
typealias Inner = int(0 to 3)

extension lib.Box
	function probe() returns ExitCode
		let x = 2 as Inner
		return x as ExitCode
	end 'probe'
end 'Box'

function main() returns ExitCode
	let b = lib.Box.create(7)
	return b.probe()
end 'main'
```
```maxoncstderr
error E3008: app/specs/field-visibility-is-directory-scoped/error.a-hidden-typealias-outranks-the-modules-own-typealias-of-its-name.maxon:18:16: 'Box.Inner' is not exported from module lib: mark it 'export' to use it from module app; the bare name 'Inner' means that member, which outranks module app's own 'Inner': rename the module's declaration, or write it 'app.Inner'
```

<!-- test: error.an-extension-in-a-subdirectory-of-the-types-directory-cannot-read-an-unmarked-field-by-its-bare-name -->
A subdirectory is a module of its own: an extension written there reaches no unmarked member of the type, and its bare
field name is refused as another directory's is.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: lib/sub/probe.maxon
extension lib.Box
	function probe() returns ExitCode
		return hidden
	end 'probe'
end 'Box'

// --- file: app/main.maxon
function main() returns ExitCode
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3014: lib/sub/specs/field-visibility-is-directory-scoped/error.an-extension-in-a-subdirectory-of-the-types-directory-cannot-read-an-unmarked-field-by-its-bare-name.maxon:14:10: field 'Box.hidden' is not exported from module lib: mark it 'public' to use it from module lib.sub, which lies under module lib's directory: an 'export' that only a module there names is unused (E3092)
```

<!-- test: an-extension-in-the-types-own-directory-names-its-unmarked-static-let-and-typealias-by-their-bare-names -->
An extension in another file of the type's directory names the type's unmarked static let and typealias bare, as it
names its unmarked field.

```maxon
// --- file: box.maxon
type Box
	typealias Inner = int(0 to 9)

	static let limit = 4 as ExitCode

	var hidden as ExitCode

	static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Box'

// --- file: probe.maxon
extension Box
	function probe(n ExitCode = limit) returns ExitCode
		let i = 3 as Inner
		return try (n + i as ExitCode + hidden) otherwise panic("out of range")
	end 'probe'
end 'Box'

// --- file: main.maxon
function main() returns ExitCode
	let b = Box.create(7)
	return b.probe()
end 'main'
```
```exitcode
14
```

<!-- test: an-extension-outside-the-types-directory-names-an-exported-field-by-its-bare-name-and-in-a-literal -->
The refusals above are of the unmarked field alone: an exported field is read and written by its bare name, in a
closure, in a static factory with `self.field = value` and in a record literal of the extension, and an unmarked field
that has a default is left to it.

```maxon
// --- file: lib/box.maxon
export type Box
	var hidden = 0 as ExitCode
	export var shown as ExitCode
	export static let limit = 4 as ExitCode

	export static function create(hidden ExitCode) returns Self
		return Self{hidden: hidden, shown: 0}
	end 'create'
end 'Box'

// --- file: app/main.maxon
extension lib.Box
	static function make() returns Self
		self.shown = 3
		return Self{}
	end 'make'

	static function literal() returns Self
		return Self{shown: 10}
	end 'literal'

	function probe(mutates self) returns ExitCode
		shown = try shown + 1 otherwise panic("out of range")
		let f = function() gives shown
		return try f() + limit otherwise panic("out of range")
	end 'probe'
end 'Box'

function main() returns ExitCode
	var a = lib.Box.make()
	var b = lib.Box.literal()
	let total = a.probe() + b.probe()
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
23
```

<!-- test: an-extension-in-the-types-own-file-reaches-its-unmarked-field -->
An extension in the file that declares the type reaches its unmarked field, by `self.hidden` and by the bare
`hidden`.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	var hidden as Integer

	static function create(hidden Integer) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Counter'

extension Counter
	function peek() returns Integer
		return self.hidden
	end 'peek'

	function bump(mutates self)
		self.hidden = try self.hidden + 1 otherwise panic("out of range")
		hidden = try hidden + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.create(40)
	c.bump()
	return try c.peek() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: an-extension-in-a-sibling-file-reaches-an-unmarked-field-by-self-and-by-its-bare-name -->
An extension in another file of the type's directory reaches the unmarked field exactly as one in the type's own
file does.

```maxon
// --- file: counter.maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	var hidden as Integer

	static function create(hidden Integer) returns Self
		return Self{hidden: hidden}
	end 'create'
end 'Counter'

// --- file: bump.maxon
extension Counter
	function peek() returns Integer
		return self.hidden
	end 'peek'

	function bump(mutates self)
		self.hidden = try self.hidden + 1 otherwise panic("out of range")
		hidden = try hidden + 1 otherwise panic("out of range")
	end 'bump'
end 'Counter'

// --- file: main.maxon
function main() returns ExitCode
	var c = Counter.create(40)
	c.bump()
	return try c.peek() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```
