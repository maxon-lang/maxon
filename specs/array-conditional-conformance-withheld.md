---
feature: array-conditional-conformance-withheld
status: experimental
keywords: [array, hashable, equatable, conditional, extension, where, map, set, diagnostics]
category: type-system
---

# `Array`'s `Hashable`/`Equatable` is CONDITIONAL — what a withheld one is refused with

## Documentation

`Array` conforms to `Hashable` and `Equatable` only `where Element is Hashable and Equatable`
(`stdlib/collections/array/Array.maxon`, and `specs/array-hashable.md` for what the conformance DOES). An array whose
element does not satisfy that clause has no `hash`, no `equals` and no `==`/`!=`, and cannot be a `Map` or
`Set` key.

This file is the WITHHELD half; the positive cases are `array-hashable.md`'s.

**One clause, three doors.** The element's conformance is one clause, and three doors consume its verdict:

- the METHOD surface — `arr.hash()` / `a.equals(b)` — refused with **E4006**, the sentence a user's own
  conditional extension is withheld with, naming the unmet interface and the element that failed it;
- the `==` / `!=` OPERATOR, which IS `Array.equals`, so it is refused with the same sentence at the
  operator's own span;
- a `Map` KEY or a `Set` ELEMENT. `Map` and `Set` are ordinary generics with no container-specific key gate: the refusal
  is the ordinary **E3017**, at the instantiation, and it names the constraint the argument failed.

A door that read the clause differently would admit an array as a key that `a == b` refuses, or the reverse, and neither is
a failing program by itself, which is why the cases below hold all three doors to one clause.

An array whose element satisfies the clause is a key whatever that element is — `Array with String`
included — because `hash` and `equals` work element by element (`array-hashable.md`).

A bound of a generic type's `where` clause that an `extension` declares is met like one the type declares: when another bound
is unmet, the instantiation is refused for that bound alone.

## Tests

<!-- test: error.hash-is-withheld-for-a-non-conforming-element -->
### `hash()` on an array of a non-conforming element names the unmet interface
```maxon
typealias Val = int(i64.min to i64.max)

type Opaque
	export var x as Val

	static function create(x Val) returns Self
		return Self{x: x}
	end 'create'
end 'Opaque'

typealias OpaqueArr = Array with Opaque

function main() returns ExitCode
	var a = OpaqueArr.create(0)
	a.push(Opaque.create(1))
	let h = a.hash()
	return h
end 'main'
```
```maxoncstderr
error E4006: specs/array-conditional-conformance-withheld/error.hash-is-withheld-for-a-non-conforming-element.maxon:17:12: Type 'Array' has no field named 'hash' ('hash' is available as a conditional extension where Element implements Hashable and Equatable, but 'Opaque' does not implement 'Hashable')
```

<!-- test: error.equality-operator-is-withheld-for-a-non-conforming-element -->
### `==` on two such arrays is refused as the `equals` it dispatches to
```maxon
typealias Val = int(i64.min to i64.max)

type Opaque
	export var x as Val

	static function create(x Val) returns Self
		return Self{x: x}
	end 'create'
end 'Opaque'

typealias OpaqueArr = Array with Opaque

function main() returns ExitCode
	var a = OpaqueArr.create(0)
	a.push(Opaque.create(1))
	var b = OpaqueArr.create(0)
	b.push(Opaque.create(1))
	if a == b 'same'
		return 1
	end 'same'
	return 0
end 'main'
```
```maxoncstderr
error E4006: specs/array-conditional-conformance-withheld/error.equality-operator-is-withheld-for-a-non-conforming-element.maxon:19:7: Type 'Array' has no field named 'equals' ('equals' is available as a conditional extension where Element implements Hashable and Equatable, but 'Opaque' does not implement 'Hashable')
```

<!-- test: the-cloneable-witness-route-is-opened-by-the-instance-dictionary -->
### An existential `Cloneable` reaches `Array.clone`'s body with no concretely-typed call site

The concrete type `Nested` implements `Cloneable` because each inner array can be cloned.
`copyIt` sees only the interface. Its call to `clone` must still use the element layout and
ownership operations for this particular array. A heap-allocated inner array makes a shallow
copy observable when both copies are dropped.

The corresponding direct call appears in
`array-clone-managed-elements.clone-of-an-array-of-string-arrays-is-deep`.
```maxon
typealias StrArr = Array with String

typealias Nested = Array with StrArr

function copyIt(c Cloneable) returns Cloneable
	return c.clone()
end 'copyIt'

function main() returns ExitCode
	var src = Nested.create(0)
	var inner = StrArr.create(0)
	inner.push("ab")
	src.push(inner)
	_ = copyIt(src)
	print("cloned\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
cloned
```

<!-- test: error.an-unmet-copyable-bound-is-reported-though-an-extension-meets-the-other-bound -->
<!-- tier: stdlib -->
### A `where` clause met by an EXTENSION still refuses the instance whose other bound is unmet

`Container`'s clause has two bounds. `Element implements Sizer` is met by `extension Handle implements Sizer`, a conformance that an
extension declares and not the type; `Element implements Copyable` is not met, because `Handle` holds an open file, which cannot be
copied. `Container with Handle` is refused at the typealias that writes it, for the `Copyable` bound alone (E3017): the extension's
conformance counts as met and is not named. The body's `self.items.clone()` is legal because the clause gives `Copyable`, so no
array of handles is ever copied.
```maxon
typealias ExitCode = int(0 to 125)

typealias Integer = int(i64.min to i64.max)

type Handle
	export var f as __ManagedFile

	static function create(consumes f __ManagedFile) returns Self
		return Self{f: f}
	end 'create'
end 'Handle'

interface Sizer
	function size() returns Integer
end 'Sizer'

extension Handle implements Sizer
	function size() returns Integer
		return 3
	end 'size'
end 'Handle'

type Container uses Element where Element implements Sizer, Element implements Copyable
	typealias ElementArray = Array with Element
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	function push(mutates self, consumes item Element)
		self.items.push(item)
	end 'push'

	function duplicate() returns Self
		return Self{items: self.items.clone()}
	end 'duplicate'
end 'Container'

typealias NestedContainer = Container with Handle

function main() returns ExitCode
	var nc = NestedContainer.create()
	let dup = nc.duplicate()
	print("{dup.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: <fragment>:41:11: the type argument 'Handle' for 'Element' must be Copyable, but 'Handle' holds '__ManagedFile' in its field 'f'; '__ManagedFile' has a destructor: a '__ManagedFile' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.a-map-key-array-is-refused-for-its-element -->
### A `Map` key array is refused for its ELEMENT, not as an unserved key type

⭐⭐ **WHAT DECIDES THIS CASE IS *WHICH REGISTRY ROWS A REFUSAL MAY READ* — NOT THE COPY GATE'S
SUBJECT.** Were `Parser.requireOpaqueArrayCopyable` to speak first, its refusal is a `ParseError`: the file
would stop, `checkWhereConstraints` would short-circuit on `projectHasErrors`, and the two E3017s below — the
user's actual mistake — would never speak. A consequence would not merely out-word its cause, it would
SILENCE it.

The gate's offender is `Array with (Array with Opaque)`, an instance no author wrote: `Map`'s own
`typealias KeyArray = Array with Key` substituted with this key. And the instantiation that mints it —
`Map with (OpaqueArr, Val)` — is the very one E3017 owns. An instantiation the constraint check refuses
describes a program that will not exist, so the inner aliases it substitutes are not facts about the
program, and a REFUSAL may not read them (`ProgramSignatures.kindIsARefusal`, whose other bullet is the
speculative rows — same consequence, unrelated origin).

`Map` requires its key to implement both `Hashable` and `Equatable`. The ordinary check of a
generic declaration's `where` clause reports the unmet constraint at the instantiation.

⚠ **BOTH constraints are reported, and that is the clause count rather than a duplicate.** `Key` is
constrained twice; `OpaqueArr` discharges neither, so `checkOneInstantiation` reports each. The
`Array`-element reasoning this case is named for is why `OpaqueArr`
reduces to a conformer name nothing claims (`instanceConformerName`'s conditional `Array` arm), and
the sibling `E4006` cases above state it in full.

⭐ **A KEY THAT SATISFIES THE CLAUSE IS SERVED WHATEVER ITS ELEMENT.** `Map with (Array with String, Val)` is
`array-hashable`'s `string-array-map-key`, running: two arrays each holding equal strings are equal and
hash equal, because both members work element by element.
```maxon
typealias Val = int(i64.min to i64.max)

type Opaque
	export var x as Val

	static function create(x Val) returns Self
		return Self{x: x}
	end 'create'
end 'Opaque'

typealias OpaqueArr = Array with Opaque

typealias OpaqueArrMap = Map with (OpaqueArr, Val)

function main() returns ExitCode
	var m = OpaqueArrMap.create()
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/array-conditional-conformance-withheld/error.a-map-key-array-is-refused-for-its-element.maxon:14:11: 'Array with Opaque' must be Equatable for 'Key', but the extension that says 'Array' implements stdlib.core.Equatable says it only where its type arguments meet its 'where', and those of 'Array with Opaque' do not: give it type arguments that do, or wrap it in a type of your own that implements stdlib.core.Equatable
error E3017: specs/array-conditional-conformance-withheld/error.a-map-key-array-is-refused-for-its-element.maxon:14:11: 'Array with Opaque' must be Hashable for 'Key', but the extension that says 'Array' implements stdlib.core.Hashable says it only where its type arguments meet its 'where', and those of 'Array with Opaque' do not: give it type arguments that do, or wrap it in a type of your own that implements stdlib.core.Hashable
```

<!-- test: error.a-set-key-array-spelled-inline-is-refused-the-same-way -->
### A `Set` key array is refused by the ORDINARY `where`-constraint rule, at the instantiation

`Set` requires its element to implement both `Hashable` and `Equatable`. As for a `Map` key,
the compiler checks these constraints at the instantiation.

⚠ **BOTH constraints are reported, and that is the clause count rather than a duplicate.** `Element` is
constrained twice and this key discharges neither, so `checkOneInstantiation` reports each. The
`Array`-element reasoning this case is named for is why an array of `Opaque`
reduces to a conformer name nothing claims (`instanceConformerName`'s conditional `Array` arm), and the
sibling `E4006` cases above state it in full.

⭐ **THE KEY IS NAMED IN THE FORM THE AUTHOR WROTE IT.** It is spelled INLINE, so no `typealias` names the
instance, and the diagnostic quotes it as source — `Array with Opaque` — where the `Map` twin above, whose
key is aliased, prints `OpaqueArr`. A diagnostic never shows an internal spelling of an instance; the same
holds with no array anywhere, so `typealias S = Set with (Box with Opaque)` over a user `type Box uses T`
names `Box with Opaque`.
```maxon
typealias Val = int(i64.min to i64.max)

type Opaque
	export var x as Val

	static function create(x Val) returns Self
		return Self{x: x}
	end 'create'
end 'Opaque'

typealias OpaqueArrSet = Set with (Array with Opaque)

function main() returns ExitCode
	var s = OpaqueArrSet.create()
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/array-conditional-conformance-withheld/error.a-set-key-array-spelled-inline-is-refused-the-same-way.maxon:12:11: 'Array with Opaque' must be Equatable for 'Element', but the extension that says 'Array' implements stdlib.core.Equatable says it only where its type arguments meet its 'where', and those of 'Array with Opaque' do not: give it type arguments that do, or wrap it in a type of your own that implements stdlib.core.Equatable
error E3017: specs/array-conditional-conformance-withheld/error.a-set-key-array-spelled-inline-is-refused-the-same-way.maxon:12:11: 'Array with Opaque' must be Hashable for 'Element', but the extension that says 'Array' implements stdlib.core.Hashable says it only where its type arguments meet its 'where', and those of 'Array with Opaque' do not: give it type arguments that do, or wrap it in a type of your own that implements stdlib.core.Hashable
```

<!-- test: error.a-key-type-nothing-conforms-for-still-reads-as-a-later-slice -->
### A key that is not an array at all is refused by its CONSTRAINT

⚠⚠ **THIS CASE'S ID IS FALSE IN ITS SECOND HALF — read the heading, not the name.** No key type is "a
later slice": **any `Hashable + Equatable` type is a `Map` key** — `map.md`'s `a-user-type-can-be-a-map-key`
pins a user `Point` doing exactly that. What is refused here is a type that implements NEITHER, which the
ordinary `where`-constraint check reports against `Map`'s own declared clause.

The heading and this note carry the true reading; see `spec-marker-can-be-a-sentence` for why the wording is called out at all rather than left to be
believed.
```maxon
typealias Val = int(i64.min to i64.max)

type Opaque
	export var x as Val

	static function create(x Val) returns Self
		return Self{x: x}
	end 'create'
end 'Opaque'

typealias OpaqueMap = Map with (Opaque, Val)

function main() returns ExitCode
	var m = OpaqueMap.create()
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/array-conditional-conformance-withheld/error.a-key-type-nothing-conforms-for-still-reads-as-a-later-slice.maxon:12:11: 'Opaque' must be Equatable for 'Key': declare 'type Opaque implements stdlib.core.Equatable' and add the method(s) equals
error E3017: specs/array-conditional-conformance-withheld/error.a-key-type-nothing-conforms-for-still-reads-as-a-later-slice.maxon:12:11: 'Opaque' must be Hashable for 'Key': declare 'type Opaque implements stdlib.core.Hashable' and add the method(s) hash
```

<!-- test: error.an-array-of-non-conforming-arrays-names-the-inner-array -->
### A nested array whose INNER array is withheld reports the inner spelling
```maxon
typealias Val = int(i64.min to i64.max)

type Opaque
	export var x as Val

	static function create(x Val) returns Self
		return Self{x: x}
	end 'create'
end 'Opaque'

typealias OpaqueArr = Array with Opaque

typealias OpaqueArrArr = Array with OpaqueArr

function main() returns ExitCode
	var outer = OpaqueArrArr.create(0)
	let h = outer.hash()
	return h
end 'main'
```
```maxoncstderr
error E4006: specs/array-conditional-conformance-withheld/error.an-array-of-non-conforming-arrays-names-the-inner-array.maxon:18:16: Type 'Array' has no field named 'hash' ('hash' is available as a conditional extension where Element implements Hashable and Equatable, but 'Array with Opaque' does not implement 'Hashable')
```

<!-- test: an-array-of-arrays-decides-the-inner-conformance-first -->
### A nested array's conformance is decided element-first
```maxon
typealias Val = int(i64.min to i64.max)

typealias IntArr = Array with Val

typealias IntArrArr = Array with IntArr

function main() returns ExitCode
	var outer = IntArrArr.create(0)
	var inner = IntArr.create(0)
	inner.push(3)
	outer.push(inner)
	var other = IntArrArr.create(0)
	var innerOther = IntArr.create(0)
	innerOther.push(3)
	other.push(innerOther)
	let h = outer.hash()
	if h == 0 'hashIsZero'
		return 1
	end 'hashIsZero'
	return 42
end 'main'
```
```exitcode
42
```
