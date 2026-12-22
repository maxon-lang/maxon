---
feature: extension-publication
status: stable
keywords: [extension, method, sibling, implicit-self, corpus, conformer]
category: type-system
---

# What an `extension` publishes onto its conformer

## Documentation

An `extension` publishes its methods onto a conformer, and from that moment they are the conformer's methods:
indistinguishable, at every call site, from the ones the conformer's own body declares.

### A bare call inside an extension body

Inside a method body, a bare `name(...)` resolves to a sibling method of the enclosing type before it resolves to a free
function. Inside the body of an extension of a `type` the enclosing type is the conformer, so the siblings are every method it
has, wherever it was declared.

```maxon
type Box
	export function tag() returns Integer
		return 5
	end 'tag'
end 'Box'

extension Box
	export function doubled() returns Integer
		return tag() * 2        -- `Box.tag`, exactly as `self.tag()` means
	end 'doubled'
end 'Box'
```

The body of an extension of an interface is checked once, generic over the conformer: a bare call inside it reaches what the
interface requires and the methods its extensions declare, and a method that only a conformer has is refused. Its methods are
dispatched statically, so a bare call to a name that both the extension and a conformer declare runs the extension's.

### A member of the library reached through an extension

A method the library's extension of an interface publishes onto a type is that type's method: `String` implements `Iterable`,
and the extension of `Iterable` publishes `map`, `filter` and `withIterator` onto it, so a receiver of the corpus reaches them
though `String`'s own body declares none.

Two extensions publishing one method name onto one conformer are a duplicate definition, whichever of them is read first.

### An extension publishes a conformance too, and it joins the conformer's own

`extension X implements I` publishes a conformance onto `X` as an extension method publishes a method: `X` implements `I` as
well as everything its own `implements` clause named. The two declarations are a union, never a replacement, and which of them
the author wrote first decides nothing.

## Tests

<!-- test: a-bare-call-inside-a-type-extension-reaches-the-conformers-own-method -->
The headline case: a bare `tag()` inside an extension of a type is `self.tag()`, two spellings of one call. The conformer is generic here, and nothing about generics is involved.
```maxon
typealias Idx = int(0 to u64.max)

type Box uses T
	export var slot as T

	static function make(v T) returns Self where T implements Copyable
		return Self{slot: v.clone()}
	end 'make'

	function tag() returns Idx
		return 5
	end 'tag'
end 'Box'

export extension Box
	function bareCall() returns Idx
		return tag()
	end 'bareCall'

	function qualifiedCall() returns Idx
		return self.tag()
	end 'qualifiedCall'
end 'Box'

function main() returns ExitCode
	let b = Box.make(1 as Idx)
	return try (b.bareCall() + b.qualifiedCall() * 2) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
15
```

<!-- test: a-bare-call-inside-a-type-extension-reaches-a-conformer-declared-static -->
`Box.of` is `static`, so a bare `of(7)` is called with no instance: handed the enclosing `self` it would fail the arity check on a parameter its author never wrote.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var v as Integer

	static function of(v Integer) returns Self
		return Self{v: v}
	end 'of'
end 'Box'

extension Box
	function twin() returns Integer
		return try of(7).v + self.v otherwise panic("out of range")
	end 'twin'
end 'Box'

function main() returns ExitCode
	let b = Box.of(4)
	return try b.twin() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: error.a-bare-call-inside-an-interface-extension-cannot-reach-a-non-requirement-of-the-conformer -->
The body of an interface's extension is checked once, generic over the conformer, so a bare call inside it reaches what the interface requires and nothing else: `Five.bonus` is a conformer method the interface does not require, and the call is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

extension Tagged
	function score() returns Integer
		return try tag() + bonus() otherwise panic("out of range")
	end 'score'
end 'Tagged'

type Five implements Tagged
	static function make() returns Self
		return Self{}
	end 'make'

	function tag() returns Integer
		return 5
	end 'tag'

	function bonus() returns Integer
		return 30
	end 'bonus'
end 'Five'

function main() returns ExitCode
	let f = Five.make()
	return try f.score() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3004: <fragment>:10:22: call to undefined function 'bonus'
```

<!-- test: a-bare-call-inside-an-extension-reaches-a-method-a-sibling-extension-published -->
A published method is the conformer's, so a second extension's body reaches it by the same rule.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var v as Integer

	static function of(v Integer) returns Self
		return Self{v: v}
	end 'of'
end 'Box'

extension Box
	function tripled() returns Integer
		return try self.v * 3 otherwise panic("out of range")
	end 'tripled'
end 'Box'

extension Box
	function reported() returns Integer
		return try tripled() + 1 otherwise panic("out of range")
	end 'reported'
end 'Box'

function main() returns ExitCode
	let b = Box.of(5)
	return try b.reported() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
16
```

<!-- test: a-bare-call-inside-the-type-body-reaches-a-method-an-extension-published -->
The same seen from the other side: a bare `tripled()` inside the `type` body reaches what an extension published onto it, as `self.tripled()` does.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var v as Integer

	static function of(v Integer) returns Self
		return Self{v: v}
	end 'of'

	function viaBare() returns Integer
		return tripled()
	end 'viaBare'

	function viaSelf() returns Integer
		return self.tripled()
	end 'viaSelf'
end 'Box'

extension Box
	function tripled() returns Integer
		return try self.v * 3 otherwise panic("out of range")
	end 'tripled'
end 'Box'

function main() returns ExitCode
	let b = Box.of(5)
	return try (b.viaBare() + b.viaSelf()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: a-bare-call-inside-an-extension-runs-the-extensions-method-though-the-conformer-declares-one -->
`Bag` declares its own `has`, and `extension Holder` declares one too. The extension's body is checked once, generic over the conformer, and its methods are dispatched statically, so the bare `has()` inside the sibling `report` runs the extension's `has` (1) and not `Bag.has` (40): `1 + 3`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Holder
	function only() returns Integer
end 'Holder'

extension Holder
	function has() returns Integer
		return 1
	end 'has'

	function report() returns Integer
		return try has() + only() otherwise panic("out of range")
	end 'report'
end 'Holder'

type Bag implements Holder
	static function make() returns Self
		return Self{}
	end 'make'

	function only() returns Integer
		return 3
	end 'only'

	function has() returns Integer
		return 40
	end 'has'
end 'Bag'

function main() returns ExitCode
	let b = Bag.make()
	return try b.report() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: error.a-bare-call-to-a-name-no-declaration-carries-is-still-refused -->
A name nothing declares is refused, not a silent no-op or a call to something else: `Box` declares no `missing`, no extension publishes one, and no free function of that name exists.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var v as Integer

	static function of(v Integer) returns Self
		return Self{v: v}
	end 'of'
end 'Box'

extension Box
	function broken() returns Integer
		return missing() + self.v
	end 'broken'
end 'Box'

function main() returns ExitCode
	let b = Box.of(4)
	return try b.broken() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3004: <fragment>:14:10: call to undefined function 'missing'
```

### The corpus fall-through

<!-- test: an-extension-published-method-is-reachable-on-a-corpus-receiver -->
`String.filter` is a `String` method published by the library's extension of `Iterable`, so `String`'s own body does not declare it, and a receiver of the corpus reaches it all the same. The loop over a `String` gives each cluster as a `String`, so the predicate takes one.
```maxon
function main() returns ExitCode
	let s = "hello"
	let ells = s.filter(function(c String) gives c == "l")
	return try ells.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: error.a-corpus-receiver-member-no-declaration-carries-still-meets-the-roster -->
A member that no declaration anywhere carries is refused with the list a receiver of that kind supplies.
```maxon
function main() returns ExitCode
	let s = "hello"
	return s.reticulate() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:4:11: Unsupported: `String` member 'reticulate' — the compiler provides addressableBytes/byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hasSingleByteGraphemes/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```
```Maxoncstderr:x64-linux
error E2015: specs/extension-publication/error.a-corpus-receiver-member-no-declaration-carries-still-meets-the-roster.maxon:4:11: Unsupported: `String` member 'reticulate' — the compiler provides byteAt/byteAtOrPanic/byteLength/bytes/charAt/clone/codepoints/compare/contains/containsCharacter/containsWhere/count/createIterator/cstr/endIndex/endsWith/equals/filter/findFirst/findLast/hash/indexAfter/isAscii/isEmpty/map/readWord16/readWord32/readWord64/replace/replaceFirst/slice/sliceBytes/sliceLength/startIndex/startsWith/toByteArray/toLower/toString/toUpper/utf16; that list IS the surface, so nothing else is served here
```

### A conformance an extension adds

<!-- test: an-extension-conformance-joins-the-conformers-own-rather-than-replacing-it -->
`Thing` declares `Shower` on its own body and `Sizer` on an extension, and both hold, so `display(t)` is accepted.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shower
	function show() returns Integer
end 'Shower'

interface Sizer
	function size() returns Integer
end 'Sizer'

type Thing implements Shower
	let value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'

	function show() returns Integer
		return try value * 10 otherwise panic("out of range")
	end 'show'
end 'Thing'

extension Thing implements Sizer
	function size() returns Integer
		return value
	end 'size'
end 'Thing'

function display(s Shower) returns Integer
	return s.show()
end 'display'

function measure(s Sizer) returns Integer
	return s.size()
end 'measure'

function main() returns ExitCode
	let t = Thing.create(3)
	return try (display(t) + measure(t)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
33
```

<!-- test: an-extension-conformance-written-before-the-type-joins-it-too -->
The same program with the extension written first: both conformances hold, whichever the author wrote first.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shower
	function show() returns Integer
end 'Shower'

interface Sizer
	function size() returns Integer
end 'Sizer'

extension Thing implements Sizer
	function size() returns Integer
		return value
	end 'size'
end 'Thing'

type Thing implements Shower
	let value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'

	function show() returns Integer
		return try value * 10 otherwise panic("out of range")
	end 'show'
end 'Thing'

function display(s Shower) returns Integer
	return s.show()
end 'display'

function measure(s Sizer) returns Integer
	return s.size()
end 'measure'

function main() returns ExitCode
	let t = Thing.create(4)
	return try (display(t) + measure(t)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
44
```

### An extension of a type named through its directory

<!-- test: an-extension-of-a-type-named-through-its-directory-publishes-onto-it -->
`extension sub.Calc` extends the `Calc` that `sub/` declares, so its `doubled` is a method of that type
at a call through the same chain (20 × 2 + 2).
```maxon
// --- file: sub/calc.maxon
export type Calc
	export let v as ExitCode

	export static function make() returns Calc
		return Calc{v: 20}
	end 'make'
end 'Calc'

// --- file: main.maxon
extension sub.Calc
	function doubled() returns ExitCode
		return try self.v * 2 otherwise panic("out of range")
	end 'doubled'
end 'Calc'

function main() returns ExitCode
	return try sub.Calc.make().doubled() + 2 otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

### An extension's conformance is the type's conformance to every reader

<!-- test: a-type-extension-conformance-satisfies-a-generic-constraint -->
`T implements Sizer` is decided from the declarations, and an `implements` an `extension` declares is one of them.
```maxon
interface Sizer
	function size() returns ExitCode
end 'Sizer'

type Tag
	let v as ExitCode

	static function create(v ExitCode) returns Self
		return Self{v: v}
	end 'create'
end 'Tag'

extension Tag implements Sizer
	function size() returns ExitCode
		return self.v
	end 'size'
end 'Tag'

function sizeOf(item T) uses T returns ExitCode where T implements Sizer
	return item.size()
end 'sizeOf'

function main() returns ExitCode
	return sizeOf(Tag.create(42))
end 'main'
```
```exitcode
42
```

<!-- test: a-type-extension-conformance-satisfies-a-conditional-type-extension -->
`extension Container where Element implements Sizer` is available on `Container with Tag` when `extension Tag implements Sizer` is what makes `Tag` a `Sizer`.
```maxon
interface Sizer
	function size() returns ExitCode
end 'Sizer'

type Tag
	let v as ExitCode

	static function create(v ExitCode) returns Self
		return Self{v: v}
	end 'create'
end 'Tag'

extension Tag implements Sizer
	function size() returns ExitCode
		return self.v
	end 'size'
end 'Tag'

type Container uses Element
	var item as Element

	static function create(item Element) returns Self where Element implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Container'

extension Container where Element implements Sizer
	function total() returns ExitCode
		return try self.item.size() + 2 otherwise panic("out of range")
	end 'total'
end 'Container'

typealias TagContainer = Container with Tag

function main() returns ExitCode
	let c = TagContainer.create(Tag.create(40))
	return c.total()
end 'main'
```
```exitcode
42
```

<!-- test: a-type-extension-conformance-satisfies-a-conditional-interface-extension -->
`extension HasItems where Element implements Sizer` is available on a conformer that binds `Element` to `Tag`.
```maxon
interface Sizer
	function size() returns ExitCode
end 'Sizer'

type Tag
	let v as ExitCode

	static function create(v ExitCode) returns Self
		return Self{v: v}
	end 'create'
end 'Tag'

extension Tag implements Sizer
	function size() returns ExitCode
		return self.v
	end 'size'
end 'Tag'

interface HasItems uses Element
	function current() returns Element
end 'HasItems'

extension HasItems where Element implements Sizer
	function currentSize() returns ExitCode where Element implements Droppable
		return self.current().size()
	end 'currentSize'
end 'HasItems'

type TagList implements HasItems with Tag
	let first as Tag

	static function create(first Tag) returns Self
		return Self{first: first.clone()}
	end 'create'

	function current() returns Tag
		return self.first.clone()
	end 'current'
end 'TagList'

function main() returns ExitCode
	let list = TagList.create(Tag.create(42))
	return list.currentSize()
end 'main'
```
```exitcode
42
```

<!-- test: a-type-conformer-through-an-extension-writing-a-let-argument-is-written -->
The requirement's `mutable` reaches a `type` conformer that an extension declares, as it reaches one its own
clause declares (`where-clauses.md`'s `witness-mutation-of-let-argument-is-written`). A `let` forbids only
reassigning `a`, so the push lands in the array it names and the read finds `9`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

interface Grower
	function grow(mutates dest IntArray)
end 'Grower'

type Step
	let n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Step'

extension Step implements Grower
	function grow(mutates dest IntArray)
		dest.push(9)
	end 'grow'
end 'Step'

function through(g Grower, mutates dest IntArray)
	g.grow(dest)
end 'through'

function main() returns ExitCode
	var a = IntArray.create(0)
	through(Step.create(), dest: a)
	return try (try a.get(0) otherwise 55) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

### What the extensions of other modules add, where a module names them

What an extension of another module adds is seen where code names that module, and nowhere else: two such
modules that add one member to a type are ambiguous wherever both are named, a module named only through
another adds nothing, and a member its own module hides is found only to be refused.

<!-- test: error.two-named-modules-that-add-one-method-to-a-type-are-ambiguous -->
`alpha` and `zeta` both add `label` to `Counter`, and the root names both: the call names neither, and the
refusal names the two modules in the order of the modules.
```maxon
// --- file: shapes/shapes.maxon
export type Counter
	export var n as ExitCode

	export static function make(n ExitCode) returns Self
		return Self{n: n}
	end 'make'
end 'Counter'

// --- file: zeta/zeta.maxon
extension shapes.Counter
	export function label() returns ExitCode
		return 2
	end 'label'
end 'Counter'

export function two() returns ExitCode
	return 2
end 'two'

// --- file: alpha/alpha.maxon
extension shapes.Counter
	export function label() returns ExitCode
		return 1
	end 'label'
end 'Counter'

export function one() returns ExitCode
	return 1
end 'one'

// --- file: main.maxon
function main() returns ExitCode
	let c = shapes.Counter.make(21)
	return try zeta.two() + alpha.one() + c.label() otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3942: <fragment>:36:42: 'Counter.label' is ambiguous here: an extension in module alpha and an extension in module zeta both add 'label' to 'Counter', and the project root sees both; a call cannot name the method through its module, so rename or remove one of the two
```

<!-- test: error.two-named-modules-that-add-one-typealias-to-a-type-are-ambiguous -->
The same for a typealias that two named modules nest in one type.
```maxon
// --- file: shapes/shapes.maxon
export type Counter
	export var n as ExitCode

	export static function make(n ExitCode) returns Self
		return Self{n: n}
	end 'make'
end 'Counter'

// --- file: zeta/zeta.maxon
extension shapes.Counter
	export typealias Step = int(0 to 99)
end 'Counter'

export function two() returns ExitCode
	return 2
end 'two'

// --- file: alpha/alpha.maxon
extension shapes.Counter
	export typealias Step = int(0 to 9)
end 'Counter'

export function one() returns ExitCode
	return 1
end 'one'

// --- file: main.maxon
function main() returns ExitCode
	let step = 3 as shapes.Counter.Step
	return try zeta.two() + alpha.one() + step otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3942: <fragment>:31:18: 'Counter.Step' is ambiguous here: an extension in module alpha and an extension in module zeta both add the typealias 'Step' to 'Counter', and the project root sees both; a type cannot name it through its module, so rename or remove one of the two
```

<!-- test: error.an-extension-of-a-module-named-only-through-another-is-not-seen -->
The root names `near`, and `near` names `far`, whose extension adds `label`: the root does not name `far`, so
`Counter` has no `label` there.
```maxon
// --- file: shapes/shapes.maxon
export type Counter
	export var n as ExitCode

	export static function make(n ExitCode) returns Self
		return Self{n: n}
	end 'make'
end 'Counter'

// --- file: far/far.maxon
extension shapes.Counter
	export function label() returns ExitCode
		return 2
	end 'label'
end 'Counter'

export function two() returns ExitCode
	return 2
end 'two'

// --- file: near/near.maxon
export function three() returns ExitCode
	return try far.two() + 1 otherwise panic("out of range")
end 'three'

// --- file: main.maxon
function main() returns ExitCode
	let c = shapes.Counter.make(21)
	return try near.three() + c.label() otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E4006: <fragment>:30:30: Type 'Counter' has no method named 'label'
```

<!-- test: error.a-hidden-extension-method-of-a-named-module-is-refused-as-not-exported -->
The only `label` the root sees is one its module does not export: it is found, to be refused by name.
```maxon
// --- file: shapes/shapes.maxon
export type Counter
	export var n as ExitCode

	export static function make(n ExitCode) returns Self
		return Self{n: n}
	end 'make'
end 'Counter'

// --- file: inner/inner.maxon
extension shapes.Counter
	function label() returns ExitCode
		return 2
	end 'label'
end 'Counter'

export function two() returns ExitCode
	return 2
end 'two'

// --- file: main.maxon
function main() returns ExitCode
	let c = shapes.Counter.make(21)
	return try inner.two() + c.label() otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3008: <fragment>:25:29: 'Counter.label' is not exported from module inner: mark it 'export' to use it from the project root
```

<!-- test: a-typealias-the-modules-own-extension-adds-is-named-by-its-own-typealiases -->
A typealias that an extension nests in a type of the same module is a typealias of that type as the module's
own typealiases are given their types, so one of them may name it.
```maxon
type Box
	export var n as ExitCode

	static function make(n ExitCode) returns Self
		return Self{n: n}
	end 'make'
end 'Box'

extension Box
	typealias Step = int(0 to 9)
end 'Box'

typealias Steps = Array with Box.Step

function main() returns ExitCode
	var steps = Steps.create(0)
	steps.push(4)
	let first = steps.get(0)
	return try (first as ExitCode) + Box.make(3).n otherwise panic("out of range")
end 'main'
```
```exitcode
7
```
