---
feature: extension-publication
status: stable
keywords: [extension, method, sibling, implicit-self, corpus, conformer]
category: type-system
---

# What an `extension` PUBLISHES onto its conformer

## Documentation

An `extension` publishes its methods onto a conformer, and from that moment they are **the conformer's
methods** — indistinguishable, at every call site, from the ones the conformer's own body declares. Two
readers have to honour that sentence, and each is described below.

### A bare call inside an extension body

Inside a method body, a bare `name(…)` resolves to a **sibling method of the enclosing type** before it
resolves to a free function. Inside an `extension` body the enclosing type is the CONFORMER — so the
siblings of `extension Box`'s methods are every method `Box` has, wherever it was declared.

The sibling walk is a token walk, and it begins at the **extension's** member list, because a bare call
here may name a sibling extension method. That walk therefore cannot see the conformer's own body: it is
a different declaration, possibly in a different file. The conformer's methods have to come from the
whole-program declaration index instead, which is the only reader that has them all.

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

Two facts are needed per declaration, and the index publishes both under the same
`<Conformer>.<method>` key: that the declaration EXISTS, and whether it takes a **receiver**. The second
is not a refinement — a `static` handed a `self` it never declared fails its own arity check, and an
instance method denied one is called on nothing.

### A member the corpus declares, reached through the fall-through

A receiver whose surface the compiler still synthesizes (`String`, `Character`, `StringIndex`) asks its roster
first and the CORPUS second: a member the roster does not carry, and a listed module declares, becomes an
ordinary call to an ordinary declared function. That door has to ask **"is this member declared on this
type?"** — and it asked *"does the conformer declare it in its own body?"*, which is a different question
with a different answer for every method an `extension` published.

`stdlib/String.maxon` declares `type String implements … Iterable`, and `stdlib/Interfaces.maxon`'s
`extension Iterable` publishes `map`, `filter` and `withIterator` onto it. All three are `String`
methods; none is declared in `String`'s own body.

### The question the two doors must NOT share

*"Does the conformer declare this in its OWN body?"* is still asked, by exactly one caller: the extension
fold, deciding whether a conformer's own declaration **shadows** the extension's. That verdict must
exclude what an extension published, and the exclusion is what makes it independent of FOLD ORDER — two
extensions publishing one `<Conformer>.<method>` are a genuine duplicate definition and stay `E3006`
whichever of them folds first, because neither of them is the conformer's own declaration. The doors
above ask about EXISTENCE and must not inherit that exclusion.

### An extension publishes a CONFORMANCE too, and it JOINS the conformer's own

`extension X implements I` publishes a conformance onto `X` exactly as an extension method publishes a
method: from that moment `X` implements `I` **as well as** everything its own `implements` clause named.
The two declarations are a union, never a replacement, and which of them the author wrote first decides
nothing.

That is worth a pair of cases because the two are recorded as two separate declarations under one
conformer name — a `type` clause's and an extension's — and a reader that files the second over the first
answers *"type 'X' does not implement interface 'I'"* about a program that plainly declares it, for
whichever of the two happens to be written earlier.

## Tests

<!-- test: a-bare-call-inside-a-type-extension-reaches-the-conformers-own-method -->
The headline case. `self.tag()` compiled and bare `tag()` was
**`E3004: call to undefined function 'tag'`** — two spellings of one call, one of which the language says
are the same. Nothing about generics is involved; the conformer is generic here only because that is the
shape the gap was found on.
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
⚠ **THE RECEIVER HALF IS A SEPARATE FACT AND GETTING IT WRONG IS A WRONG REFUSAL.** `Box.of` is
`static`, so a bare `of(7)` must be called with NO instance; handed the enclosing `self` it would fail
the arity check on a parameter its author never wrote. The index publishes staticness per declaration for
exactly this, beside the declaration's visibility and its file.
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

<!-- test: a-bare-call-inside-an-interface-extension-reaches-a-non-requirement-of-the-conformer -->
<!-- skip: language difference: a generic body is checked once against its bounds, never per instance, so what its bounds do not give is refused in the body (docs/DIFFERENCES.md: Generics are checked once against their bounds, never per instantiation) -->
The same rule where the enclosing declaration is an INTERFACE extension. An interface's own requirements
already reach this body — they are added to the sibling map from the requirement list — so the case that
distinguishes the two readers is a conformer method the interface does **not** require: `Five.bonus`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged
	function tag() returns Integer
end 'Tagged'

extension Tagged
	function score() returns Integer
		return tag() + bonus()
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
	return f.score() as ExitCode
end 'main'
```
```exitcode
35
```

<!-- test: a-bare-call-inside-an-extension-reaches-a-method-a-sibling-extension-published -->
A published method IS the conformer's, so a second extension's body reaches it by the same rule and
through the same index entry. Nothing here can be answered by reading either extension's own member list.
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
The same gap seen from the other side, and it is the same one sentence: the walk reads ONE declaration's
member list, so a `type` body could not see what an `extension` published onto it either. `self.tripled()`
compiled here too; bare `tripled()` was **`E3004: call to undefined function 'tripled'`**.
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

<!-- test: a-bare-call-reaches-the-conformers-own-body-where-it-shadows-an-extensions -->
<!-- skip: language difference: an extension of an interface is checked once, generic over the conformer, and its methods are dispatched statically, so a bare call inside it runs the extension's method where maxon's copy for a conformer calls the conformer's own method of that name (docs/DIFFERENCES.md: extension) -->
The shadow rule, seen from the bare-call door. `Bag` declares its own `has`, so `extension Holder`'s
`has` is never published onto it and its body is never emitted — a bare `has()` inside a sibling
extension body must therefore reach `Bag.has`, the only declaration there is. `40 + 3`.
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
		return has() + only()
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
	return b.report() as ExitCode
end 'main'
```
```exitcode
43
```

<!-- test: error.a-bare-call-to-a-name-no-declaration-carries-is-still-refused -->
⛔ **THE REFUSAL MUST SURVIVE.** Widening what a bare call inside an extension body may reach is worth
nothing if a name nothing declares becomes a silent no-op or a call to something else. `Box` declares no
`missing`, no extension publishes one, and no free function of that name exists.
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
<!-- skip: language difference: a loop over a String gives each grapheme cluster as a String, a view of its bytes, where maxon's gives a Character (docs/DIFFERENCES.md: for loops) -->
⭐ **`String.filter` IS A `String` METHOD, AND THE FALL-THROUGH REFUSED IT.** It is published onto
`String` by `stdlib/Interfaces.maxon`'s `extension Iterable`, so `String`'s own body does not declare it
— and the door asked whether the conformer declares it in its own body. The refusal read
**`E2015 … 'filter' — the compiler provides hash/equals/compare; that list IS the surface, so nothing else is served
here`**, about a method the program plainly has.
```maxon
function main() returns ExitCode
	let s = "hello"
	let ells = s.filter(function(c Character) gives c == 'l')
	return ells.count() as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: error.a-corpus-receiver-member-no-declaration-carries-still-meets-the-roster -->
⛔ **THE OTHER HALF OF THAT DOOR.** The fall-through admits any declaration rather than only
the type's own, so the case that shows it is not *"admit everything"* is a member no declaration
anywhere carries: the roster refusal is what a program gets, naming the list it checks
against.
```maxon
function main() returns ExitCode
	let s = "hello"
	return s.reticulate() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:4:11: Unsupported: `String` member 'reticulate' — the compiler provides hash/equals/compare; that list IS the surface, so nothing else is served here
```

### A conformance an extension adds

<!-- test: an-extension-conformance-joins-the-conformers-own-rather-than-replacing-it -->
⛔ **THE UNION IS NOT A REPLACE, AND THE LAST DECLARATION DOES NOT WIN.** `Thing` declares `Shower` on its
own body and `Sizer` on an extension; the declared-conformance index joins them into one set. A fresh set
per declaration would let the extension's entry overwrite the type's and refuse `display(t)` with
**`E3005 … type 'Thing' does not implement interface 'Shower'`** — about the clause written three lines
above it.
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
⚠ **THE ORDER CONTROL, AND IT IS THE HALF THAT PROVES THE CAUSE.** The same program with the extension
written FIRST refused the other interface — `E3005 … does not implement interface 'Sizer'` — so the
verdict was decided by declaration order rather than by what the program declares. A case pinning only
one order would pass on a reader that kept the FIRST declaration instead of the last, which is the same
bug facing the other way.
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
`T is Sizer` is decided from the declarations, and an `implements` an `extension` declares is one of them.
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
`extension Container where Element is Sizer` is available on `Container with Tag` when
`extension Tag implements Sizer` is what makes `Tag` a `Sizer`.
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
`extension HasItems where Element is Sizer` is available on a conformer that binds `Element` to `Tag`.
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
