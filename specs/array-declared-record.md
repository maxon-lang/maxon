---
feature: array-declared-record
status: stable
keywords: [array, __ManagedMemory, BuiltinArrayLiteral, Self, generic, envelope-collapse, corpus]
category: types
---

# A declared `type Array` IS the record the compiler already owns

## Documentation

`stdlib/Array.maxon` opens

```
export type Array uses Element implements BuiltinArrayLiteral, Iterable with (Element, ArrayIter), Cloneable
	typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory
```

and the compiler admits that declaration, although the same shape under another name is refused with
**`E2015 '<name>' implements 'BuiltinArrayLiteral' … the compiler mints that record only for the two names
it owns the record FOR — String and Character`.** That refusal is about a real hazard (see the two
`error.` cases below) — it simply does not apply to this one shape, and the whole of why is one
sentence: **an `Array` IS its `__ManagedMemory`.**

`SignatureIndex.canonicalGenericBaseName` maps `__ManagedMemory with T` onto `Array with T`, one
`GenericInstanceId`, told apart only by a per-value PROVENANCE mark (`Parser.markBufferSurface`).
So the sole field this declaration has is not a slot inside a box — it is the box. There is nothing
for a construction to discard, which is precisely what the refusal protects against.

### What that costs the compiler: `Self` is the INSTANCE, not the base

An ordinary generic type's body is compiled ONCE over its base, and `Self` there is
`structRef(Base)`; the concrete instance is put back at the CALL SITE
(`retypeGenericAliasConstructorResult`). That is right for `stdlib/Map.maxon`, whose record really is
a box built from declared fields.

It is wrong here, and wrong in the direction the sibling refusal names: a `structRef(Array)` value
whose bytes are the buffer record is *bytes of one record, identity of another*, so its drop would
be a struct cascade over a `__ManagedMemory`. A non-generic byte record already avoids this by
answering `Self` with its TAG (`String`, `Character`); `Array` is that same fact with a type
parameter on it, so `Parser.enclosingSelfType` answers with the instance over the declaration's own
parameters (`ProgramSignatures.ownRecordSelfInstance`).

Four readers must know the second spelling, and a miss in each is a hard failure rather than a wrong
answer, which is why they are all pinned here:

| reader | the reading that misses it | symptom |
|---|---|---|
| `Parser.returnsEnclosingType` | testing `structRef` only | `E2015 … a static that needs the type parameter's layout descriptor must return `Self`` — on a static that returns `Self` |
| `IrInterface.renderDeclaredTypeName` | rendering the mangled instance | three `E3016`s at once, against `Cloneable`, `Equatable` and `BuiltinArrayLiteral` |
| the descriptor-need pre-scan | seeing `<Alias>{}`, not `Self{}` | `panic … appendOpaqueArrayCreate: … the parser's descriptor-need seed and this lowering disagree` |
| `Parser.emitFieldLoad`'s inline-`managed` arm | minting a BYTE view | `panic … opaqueTypeParamPosition: asked for the `uses`-list position of a `int`` |

The last of those is the one worth reading twice, because the byte view is also a **stride lie**: it
stamps `element_size@24 = 1` on a record whose slots are 8 bytes wide. `String` and `Character` are
byte buffers so the view is correct for them; an `Array with Element` is not, and its `managed` read
is simply the surface flip — the same answer `arr.managed` gets from `Parser.bufferSurfaceOf`, and
it allocates nothing where the String path allocates a record.

### The two halves of the refusal

The hazard `requireFusedWrapperTag` documents is that construction DISCARDS every declared field the
fused record has no slot for, and the drop and clone cascades then read past the record's end. Both
`error.` cases below are that hazard:

- **another NAME** — the compiler owns no record for it, so there is no identity to perform.
- **a SECOND FIELD under the name `Array`** — the identity would drop it silently. `Array` is
  deliberately absent from `TypeResolution.isCompilerOwnedTypeName` (exactly as `Map` is), so a user
  program may declare its own container and this is the shape that must not be admitted. The
  admission is therefore STRUCTURAL and not a name whitelist: sole field, and that field the buffer.

### ⚠ The admission covers the record AND the members, and the boundary is exact

The declaration is admitted and its record, its `Self`, its literals, its statics and its
conformances are correct — pinned here on a user-written one. The **MEMBERS** are served too, as the
cases at the end of this file show: a name the roster carries is the synthesized arm's in both
spellings, and a name only the declaration carries is an ordinary call to an ordinary declared function.

⛔ **THE MEMBER ADMISSION IS NOT `ProgramSignatures.genericInstanceHasBaseLayout`.** That gate also
decides the FIELD WALK the drop cascade reads, and widening it to admit a declared `Array` base is
INERT there: the walk it opens enumerates one field, the buffer, whose drop callee is
`__managed_decref`, which is already the callee `genericInstanceBoxDropCallee` gives the record; both
cascade readers filter a non-`__destruct_` leaf out. The door that admits the member is
`Parser.structLayoutOfType`, which reads that gate as one of its inputs, so the admission is spent
there — a layout to NAME a member is not a layout to ENUMERATE fields.

### ⭐⭐ TWO `Array` DECLARATIONS IN ONE COMPILE — what is scoped, and what deliberately is not

`stdlib/Array.maxon` is listed, so declaring a `type Array` does not replace the corpus's: it
CONTESTS it. `SignatureIndex.contestStdlibTypeName` moves the library's declaration into the reserved
space, and the compile then holds **two** `Array`s at once — the program's under the bare name, the
library's under a name this compile minted and no author may write. ⚖ **The rule is directory-scoped
resolution: a stdlib body resolves `Array` to the STDLIB declaration, and the program's `Array` wins in
the directory that declares it.** Any other author file that can see both must qualify one (E3063).

The two consequences point in opposite directions, and neither is an accident:

- **MEMBER RESOLUTION IS SCOPED — to the RECEIVER, not to whoever holds the six bytes `Array`.**
  `Parser.memberBelongsToTheCorpus` reads the declaration off the receiver's own instance, so a member
  only the program declares is not served on a value the library produced, and a member only the
  library declares is not served on the program's own. Both are refused, and the refusal says which
  side of the split the value is on rather than reciting the synthesized roster at a reader whose own
  declaration plainly has the member (`Parser.refuseArrayMemberTheOtherDeclarationCarries`).
- **A VALUE IS *NOT* SCOPED, AND THAT IS THE `Array`-IS-ITS-BUFFER THESIS RATHER THAN A HOLE.**
  `declarationIsTheManagedRecord` admits a declaration only in the SOLE-FIELD-AND-THAT-FIELD-THE-BUFFER
  shape, so any two admitted `Array` declarations over one element denote ONE record — same bytes, same
  stride, same drop, same clone, because there is nothing else in either of them. So an `Array with T`
  is accepted at the other declaration's `Array with T` position, which is what lets a program with its
  own container go on calling `String.from`, `String.split` and `toByteArray` at all.

⚠ **The two do not contradict each other: the RECORD is shared and the SURFACE is not.** Each side
reaches the value through its own declaration's members, and there is nothing IN the value for the
other side's members to be missing from. A member is a compile-time question about a declaration; a
value is a run-time record, and here the record is one thing under two names.

`__ManagedMemory`, `__ManagedMemoryCursor` and `.managed` are library-tier: only a source file under
`stdlib/` or `runtime/` may name them (E3185 anywhere else). A declared `Array` record is built over a
`__ManagedMemory`, so the cases below that declare one, or read a buffer through `.managed`, compile in
the library tier (`<!-- tier: stdlib -->`).

## Tests

<!-- test: the-empty-literal-is-the-empty-container -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
`Self{}` inside `type Array` builds the EMPTY container, which is the answer `<InnerAlias>{}` already
gets: the sole field IS the record, so an empty literal leaves no slot unwritten.

⚠ **THE EMPTINESS IS ASKED THROUGH `count()`, THE NAME ON THE SYNTHESIZED SURFACE.** Which surface
member the program asks through is the INCIDENTAL half of the declared-own question
(`Parser.arraySurfaceMemberNames` carries the ruling). A declaration of its own
would have worked too and would have tested the declaration rather than the literal.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	if a.count() != 0 'notEmpty'
		return 1
	end 'notEmpty'
	a.push(7 as Num)
	a.push(9 as Num)
	return a.count() as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: the-literal-is-an-identity-on-the-buffer -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
`Self{managed: m}` allocates nothing — it is the buffer, renamed. The adopted array and the buffer
therefore agree on `length@8` because it is the same word, and the refcount balances: a run that
took one owner too few or too many would exit **101**, not print.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(4 as Num)
	a.push(5 as Num)
	a.push(6 as Num)
	let b = NumArray.init(a.managed)
	if b.count() != a.count() 'disagree'
		return 1
	end 'disagree'
	return b.count() as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: a-static-returning-self-is-the-instance -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐ **A `static function … returns Self` that builds the container needs the enclosing instance's
layout descriptor, and it may only source one by returning `Self`.** With `Self` resolving to the
base `structRef` the static was told it returned something else —
`E2015 … must return 'Self' so the caller can source the descriptor from the instance the static
builds` — about a declaration whose return clause says exactly that. Both statics are exercised, so
the answer is a real one and not merely a compile.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let built = NumArray.create(0)
	built.push(20 as Num)
	built.push(22 as Num)
	let adopted = NumArray.init(built.managed)
	let head = try adopted.get(0) otherwise return 1
	let tail = try adopted.get(1) otherwise return 2
	return (head + tail) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: clone-through-the-inline-buffer-gives-independent-storage -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐ **THE STRIDE.** `clone()`'s body reads `managed` and slices it, and the inline-`managed` read used
to mint a BYTE view of an 8-byte-wide buffer. The copy is exercised at a width where that lie is
observable — the elements read back, and the two arrays grow independently.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral, Cloneable
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function clone() returns Self
		let len = managed.length()
		let copy = try managed.slice(0, len) otherwise panic("clone: 0..len is always in range")
		return Self{managed: copy}
	end 'clone'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(300 as Num)
	a.push(301 as Num)
	let b = a.clone()
	b.push(302 as Num)
	let borrowed = try b.get(1) otherwise return 1
	if borrowed != 301 'stride'
		return 2
	end 'stride'
	if a.count() != 2 'sourceGrew'
		return 3
	end 'sourceGrew'
	return b.count() as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: a-managed-element-clones-and-balances -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
The same clone over a MANAGED element. Every element is a refcounted pointer, so a copy that took
the wrong number of references exits **101** rather than answering — which is what makes the printed
answer the leak check as well as the value check.
```maxon
type Array uses Element implements BuiltinArrayLiteral, Cloneable
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function clone() returns Self
		let len = managed.length()
		let copy = try managed.slice(0, len) otherwise panic("clone: 0..len is always in range")
		return Self{managed: copy}
	end 'clone'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha")
	a.push("beta")
	let b = a.clone()
	b.push("gamma")
	let first = try b.get(0) otherwise "?"
	let last = try b.get(2) otherwise "?"
	print("{a.count()} {b.count()} {first} {last}")
	return 0
end 'main'
```
```stdout
2 3 alpha gamma
```

<!-- test: self-in-an-interface-requirement-matches-the-declaration -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
`Cloneable.clone() returns Self` and `BuiltinArrayLiteral.init(…) returns Self` are matched against a
declaration whose `Self` is an INSTANCE. The comparison and the diagnostic both spell it as the
declaration writes it.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral, Cloneable
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function clone() returns Self
		let len = managed.length()
		let copy = try managed.slice(0, len) otherwise panic("clone: 0..len is always in range")
		return Self{managed: copy}
	end 'clone'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(9 as Num)
	return a.clone().count() as ExitCode
end 'main'
```
```exitcode
1
```

<!-- test: error.a-second-field-under-the-name-array -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⛔ **THE HAZARD THE ADMISSION IS STRUCTURAL FOR.** The identity hands back the buffer, so a second
declared field would be dropped at construction and then read past the record's end by the clone and
drop cascades. The refusal names the SHAPE, because the name is not what is wrong here.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory
	export var frozen as bool

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed, frozen: false}
	end 'init'
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:8:10: Unsupported: `Array` implements `BuiltinArrayLiteral`, and a record whose first field IS its `__ManagedMemory` is that buffer — one record under two names — so its literal is an identity on the buffer that field names. This declaration has 2 field(s), and every one past the buffer would be silently dropped at construction and then read back past the record's end when the value is cloned or destroyed. Declare the buffer alone, or drop the literal marker so the declaration keeps the box its fields describe
```

<!-- test: error.a-sole-field-that-is-not-the-buffer -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
⛔ **THE OTHER HALF OF THE SAME HAZARD, AND THE ONE A NAME-KEYED ADMISSION LETS THROUGH.** An
admission of `isArrayBaseName(name)` plus a sole field the layout calls inline-managed asks about the
field's NAME and the declaration's MARKER, never about its TYPE. It would ADMIT this declaration and the
identity would hand the raw `Num` back as the container; the only thing left to refuse it would be a
later type compare, whose sentence is about a return
(`E3005 … Cannot return 'int' from function declared to return 'struct'`). The admission is the SHAPE,
so the refusal is positioned at the literal and names the field.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export var managed as Num

	static function init(mutates value ByteArray) returns Self
		return Self{managed: 0}
	end 'init'
end 'Array'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:8:10: Unsupported: `Array` implements `BuiltinArrayLiteral` over the parameter `Element` it declares, so its record IS a `__ManagedMemory with Element` and its literal is an identity on that buffer — but its first field is not one. A value whose bytes are the buffer's and whose declared fields say otherwise has those fields discarded at construction and read back past the record's end when it is cloned or destroyed. Declare exactly one field, `managed as __ManagedMemory with Element`, or drop the marker so the declaration keeps the box its fields describe
```

<!-- test: a-generic-conformer-of-another-name-is-the-record-too -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **THE STRUCTURAL ADMISSION'S BOUNDARY, AND THE NAME IS NOT WHERE IT LIES.** This
declaration is generic over one parameter and its sole field IS a `__ManagedMemory` over that parameter
— the whole shape — so it IS the record, and it is admitted although nothing about it is spelled
`Array`. The fold learns its target from the conformance — inside a `BuiltinArrayLiteral` conformer's
body a written `__ManagedMemory` is that conformer — so the field's instance IS `Bag`'s and the shape
test is the whole test. A `canonicalGenericBaseName` that mapped a written `__ManagedMemory` onto a
CONSTANT would resolve `Bag`'s own field to the record declaration's instance rather than to `Bag`'s,
and the identity would hand back a value of a type `Self` is not.
```maxon
typealias Num = int(0 to 1000)

type Bag uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Bag'

typealias NumBag = Bag with Num

function main() returns ExitCode
	let b = NumBag.create()
	b.push(4 as Num)
	b.push(5 as Num)
	let second = try b.get(1) otherwise panic("get: index 1 was just pushed")
	return (b.count() + second as Count) as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-conformer-of-another-name-owns-its-managed-elements -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐ **AND ITS OWNERSHIP CASCADE IS ITS OWN.** The record identity decides the drop callee and the element
descriptor, so a conformer admitted by SHAPE has to carry managed elements as correctly as the corpus's
does — `__destruct_Bag_String` is a distinct symbol from the corpus array's and is built from `Bag`'s own
instance. A leak or a double free here would exit 101 rather than fail an expectation, which is why the
case pushes owned strings and reads one back.
```maxon
type Bag uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Bag'

typealias StringBag = Bag with String

function main() returns ExitCode
	let b = StringBag.create()
	b.push("alpha")
	b.push("beta")
	let second = try b.get(1) otherwise panic("get: index 1 was just pushed")
	print(second)
	return (b.count() + second.byteLength()) as ExitCode
end 'main'
```
```stdout
beta
```
```exitcode
6
```

<!-- test: a-conformer-of-another-name-and-the-library-array-are-two-records-in-one-program -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **TWO RECORDS, TWO GIDS, ONE PROGRAM — which is what the fold being per-DECLARATION rather than
per-compile buys.** `Bag with String` is `Bag`'s own instance and `"a,bb,ccc".split(",")` is the corpus
array's, and both carry the compiler's synthesized surface because both declarations carry the marker. A
single canonical fold target would merge them.
```maxon
type Bag uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Bag'

typealias StringBag = Bag with String

function main() returns ExitCode
	let mine = StringBag.create()
	mine.push("xy")
	var total = mine.count()
	for part in "a,bb,ccc".split(",") 'librarysLoop'
		total = total + part.byteLength()
	end 'librarysLoop'
	return total as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: error.a-conformer-of-another-name-is-still-refused -->
<!-- skip: language difference: a raw buffer has an element type here, and a field of maxon's bare __ManagedMemory in a program that never says what the buffer holds has none to take (README, Modules: The raw surface is the library tiers') -->
<!-- positions: moved -->
<!-- tier: stdlib -->
The refusal. The identity rests on `Array with T` and `__ManagedMemory with T` being one
instance, which is a fact about that base name and no other — so a conformer of any other name
gets the sentence about the two names the compiler owns a record for.
```maxon
type Holder implements BuiltinArrayLiteral
	// TODO: language difference: a raw buffer has an element type here, and a field of maxon's bare __ManagedMemory in a program that never says what the buffer holds has none to take (README, Modules: The raw surface is the library tiers')
	export var managed as __ManagedMemory

	static function init(mutates managed __ManagedMemory) returns Self
		return Self{managed: managed}
	end 'init'
end 'Holder'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:6:10: Unsupported: `Holder` implements `BuiltinArrayLiteral`, one of `stdlib/Builtins.maxon`'s literal markers, so its record would be the compiler's own fused byte record rather than the fields it declares. The compiler mints that record only for the two names it owns the record FOR — `String` and `Character` — because a conformer of any other name gets a VALUE whose bytes are a byte record's and whose IDENTITY is a struct's: every declared field the fused record has no slot for is discarded at construction, and the struct cascade that later drops or clones it reads past the record's end
```

<!-- test: a-declared-member-off-the-roster-is-served-from-the-corpus -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐ **A MEMBER THE DECLARATION CARRIES AND THE ROSTER DOES NOT IS AN ORDINARY CALL TO AN ORDINARY DECLARED
FUNCTION.** `at` is not one of the members the compiler synthesizes, and the call is served from the declaration
rather than refused with the roster sentence — the program plainly has the method, sitting in the very
declaration whose record the compiler owns.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function at(i Num) returns Element
		return try managed.get(i) otherwise panic("at: the caller checked the bound")
	end 'at'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(17 as Num)
	a.push(25 as Num)
	return (a.at(0) + a.at(1)) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: the-self-spelling-of-a-corpus-served-member-reaches-the-same-body -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
The `self.` spelling of the call above, made from inside the declaration's own body. It is the spelling
that reaches `dispatchMethodOnReceiver`, and it is served exactly as the call above is — the two
spellings of one member agree about whether the member exists at all.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function at(i Num) returns Num
		return try managed.get(i) otherwise panic("at: the caller checked the bound")
	end 'at'

	function headPlusTail() returns Num
		return self.at(0) + self.at(1)
	end 'headPlusTail'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(30 as Num)
	a.push(12 as Num)
	return a.headPlusTail()
end 'main'
```
```exitcode
42
```

<!-- test: a-bare-call-to-a-roster-member-takes-the-roster -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **THE ROSTER-WINS ORDER APPLIES TO THE BARE SPELLING TOO.** `self.get(i)` reaches the synthesized
arm, and so does a BARE `get(i)` in the same body, so one member has one meaning however it is written.
The two bodies are made to DISAGREE on
purpose — the declared `count` answers 99 and the buffer holds 3 — so the case reports WHICH one the bare
call took rather than merely that it compiled. `count` is the discriminator and `get` is not, because the
roster's `get` hands back the ELEMENT, which in the shared generic body is an opaque `Element` no concrete
return type can be compared against.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function count() returns Num
		return 99
	end 'count'

	function bareCount() returns Num
		return count()
	end 'bareCount'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(41 as Num)
	a.push(42 as Num)
	a.push(43 as Num)
	return a.bareCount()
end 'main'
```
```exitcode
3
```

<!-- test: a-bare-roster-member-inside-an-extension-body-resolves -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
An `extension` body's bare `count()` / `get(i)` is the same rule one declaration over, and it is what
`stdlib/Array.maxon`'s `containsSequence(sequence)` is written in. The sibling walk cannot see them — they belong
to the type's OWN body — so the call was `E3004 call to undefined function 'get'`, a diagnostic no reader
ever saw because the `E3005` the untyped result then caused is THROWN and discards the file's recorded
diagnostics. The extension member is not called: The compiler compiles every declared body, so the compile IS the
assertion, and `main` reports through the roster.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

export extension Array
	function total() returns Num
		let slots = count()
		var sum = 0 as Num
		for i in 0 upto slots 'eachSlot'
			sum = sum + (try get(i) otherwise 0 as Num)
		end 'eachSlot'
		return sum
	end 'total'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(19 as Num)
	a.push(23 as Num)
	return a.count() as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: a-managed-element-through-a-corpus-served-member-balances -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **THE OWNERSHIP HALF, AND IT PINS THE EXIT CODE BECAUSE THE PRINT ALONE COULD NOT SEE THE BUG.** The
corpus-served member hands back a MANAGED element, which is a `+1` the CALLEE owes
(`Parser.emitOwnedValueReturn`'s opaque arm) and takes through the enclosing instance's descriptor
`retainFunc@64`. A record-collapsed `type Array` is the case where the record is the compiler's AND the
methods are a shared body, so a gate that decided whether a descriptor carries ownership words by asking
*"is there a shared body that reads this block?"* would stamp that word ZERO for an `Array with String`, and
the caller would be handed a BORROW it then released: **the program would print `alpha beta 2` and
SEGFAULT at teardown.**

⛔ **A CASE PINNING ONLY `stdout` WOULD PASS WHILE DOING EXACTLY THAT.** An
unpinned exit code asserts nothing (`SpecTestRunner.runAssertions` says so deliberately, for the
spec cases that pin only what a program prints) — so a fault or a **101** AFTER the last `print` is
invisible to a stdout-only case. Any authored case whose subject is OWNERSHIP must pin the exit code too.
```maxon
typealias Slot = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function at(i Slot) returns Element
		return try managed.get(i) otherwise panic("at: the caller checked the bound")
	end 'at'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha")
	a.push("beta")
	let head = a.at(0)
	let tail = a.at(1)
	print("{head} {tail} {a.count()}")
	return 0
end 'main'
```
```stdout
alpha beta 2
```
```exitcode
0
```

<!-- test: a-buffer-member-off-the-old-six-takes-the-record -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **A BARE `managed.<member>(…)` HANDS OVER THE RECEIVER'S OWN RECORD FOR *EVERY* MEMBER.**
`Parser.fusedManagedMemberTakesTheRecord` admits `clear`, `get`, `set`, `setLength`, `capacity`, `grow`,
`slice`, `remove`, `fill`, `shiftRight` and `elementSize` exactly as it admits `length`, `byteAt`,
`setByte`, `append`, `toCString` and `makeCharFromBytes`, so none of them goes through the
`managed`-as-a-VALUE door, which pays an `__mm_retain`/`__managed_decref` pair around the call. **The
entry receives the SAME POINTER either way** — an `Array`'s buffer IS the `Array`, and `__str_bytes_view`
is an `__mm_incref` that hands the receiver's own record straight back — so the pair decides nothing but
whether it is paid, and the receiver here is `self`, a parameter the CALLER owns for the whole frame,
which nothing a buffer entry does can free. `stdlib/Array.maxon`'s `clear()` — whose whole body is
`managed.clear()` — opens no frame and saves no register.

⚠ **THE ELEMENT IS A `String` AND THE EXIT CODE IS PINNED, WHICH IS WHAT MAKES THIS A GATE RATHER THAN A
READING.** `clear()` runs the element-destroy walk over the two `String`s: a reference LOST here is a double
free, a reference GAINED is a leak and **exit 101**, and neither is visible to a stdout-only case. The array
is refilled after the clear and read back, so the walk must have destroyed exactly the two it was given.

⚠ **THE COST SHOWS ONLY IN THE EMITTED CODE (`--emit-ir`), AND NOTHING PINS IT.** A six-name whitelist on
the door's condition changes this case's emitted code — its frame grows a callee-saved register, which is
where the `__mm_retain`'s result has to live across `__managed_clear` — while
`the-value-spelling-of-the-same-field-keeps-its-reference` below stays **byte-identical**, which is what
says the two doors are separate and not merged. Nothing in the suite goes red either way: this is a cost,
not a semantics.
```maxon
typealias Slot = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function wipe()
		managed.clear()
	end 'wipe'

	function at(i Slot) returns Element
		return try managed.get(i) otherwise panic("at: the caller checked the bound")
	end 'at'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha")
	a.push("beta")
	print("{a.at(0)} {a.at(1)} {a.count()}\n")
	a.wipe()
	a.push("gamma")
	print("{a.at(0)} {a.count()}")
	return 0
end 'main'
```
```stdout
alpha beta 2
gamma 1
```
```exitcode
0
```

<!-- test: the-value-spelling-of-the-same-field-keeps-its-reference -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐ **THE CONTROL FOR THE CASE ABOVE — `managed` USED AS A VALUE STILL MINTS ITS REFERENCE.** The door
the case above takes is gated on a member call FOLLOWING the field (`Parser.memberCallFollows`), which is
exactly *"the only consumer is a call in the same statement"*. A `return managed` has no such consumer: the
buffer outlives the statement, so `Parser.bufferSurfaceOf` co-owns it and the two names release one box each.
Handing back the receiver's own `ValueId` uncounted here is the double free that function's header names,
and this case is what says the door does not reach it.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function buffer() returns ElementMemory
		return managed
	end 'buffer'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha")
	a.push("beta")
	let b = a.buffer()
	print("{b.length()} {a.count()}")
	return 0
end 'main'
```
```stdout
2 2
```
```exitcode
0
```

<!-- test: error.a-member-no-declaration-carries-is-still-refused -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⛔ **THE FALL-THROUGH MAY NOT BECOME A SILENT NO-OP.** The corpus door admits only a name the declaration
actually carries; anything else meets the roster sentence unchanged, which is the answer for a member that
exists nowhere.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	var a = NumArray.create(0)
	return a.nosuch() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:22:11: Unsupported: `Array` member 'nosuch' — the compiler provides managed/get/set/first/count/push/resize/append/appendMemory; that list IS the surface, so nothing else is served here
```

<!-- test: a-corpus-served-managed-element-balances-across-a-loop -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐ **THE SAME ARITHMETIC, FIFTY TIMES OVER, WITH A CLONE IN THE MIDDLE.** One call can be one reference
wrong and still look right; a loop cannot. Every round takes an element out through the corpus door in
BOTH spellings — `b.at(0)` and, inside `lastOne`, `self.at(…)` over a BARE `count()` — and drops a clone,
so a miscount is 50 chances to fault or to exit **101**. The exit code is pinned for the reason the case
above it records.
```maxon
typealias Slot = int(0 to 1000)

// The record-collapsed `Array`, exercised through a CORPUS-SERVED member that hands back a managed
// element, in a loop, alongside a clone. Any reference taken one too few or one too many times exits 101.
type Array uses Element implements BuiltinArrayLiteral, Cloneable
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function clone() returns Self
		let len = managed.length()
		let copy = try managed.slice(0, len) otherwise panic("clone: 0..len is always in range")
		return Self{managed: copy}
	end 'clone'

	// Off the roster, so this is the corpus door's own path.
	function at(i Slot) returns Element
		return try managed.get(i) otherwise panic("at: the caller checked the bound")
	end 'at'

	// The `self.` spelling of the same, plus a BARE roster call in the same body.
	function lastOne() returns Element
		return self.at((count() - 1) as Slot)
	end 'lastOne'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha")
	a.push("beta")
	a.push("gamma")
	var seen = 0 as Slot
	for _ in 0 upto 50 'rounds'
		let b = a.clone()
		b.push("delta")
		let head = b.at(0)
		let tail = b.lastOne()
		if head.byteLength() + tail.byteLength() > 0 'nonEmpty'
			seen = (seen + 1) as Slot
		end 'nonEmpty'
	end 'rounds'
	print("{seen} {a.count()} {a.lastOne()} {a.at(0)}")
	return 0
end 'main'
```
```stdout
50 3 gamma alpha
```
```exitcode
0
```

<!-- test: a-buffer-member-keeps-its-meaning-when-the-record-declares-the-name -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **`managed.<m>()` MEANS THE BUFFER'S `<m>`, EVEN WHEN THE RECORD AROUND IT DECLARES ONE TOO.**
`Array with T` and `__ManagedMemory with T` are ONE record with TWO surfaces, so nothing about the
receiver's TYPE tells them apart — only the buffer mark does. A corpus door that read the type alone
would ask the **`Array`** roster about a receiver denoting the **buffer**: `elementSize` is off the
`Array` roster and the record declares one, so the call would be handed to the record's own method. It
would compile, link and RUN, returning **99** where the buffer's answer is **8** — a silent wrong
answer with no diagnostic anywhere, which is why this case pins a VALUE rather than a refusal.

**Both directions are pinned, because the rule must not swap the collision round.** The three
buffer-denoting spellings (bare `managed.`, `self.managed.`, and `a.managed.` from outside) all mean
the BUFFER; the three record-denoting spellings (bare `elementSize()`, `self.elementSize()` and
`a.elementSize()`) all mean the RECORD. Declaring the name on the record changes neither: this
program prints exactly what the same program prints with the record's method renamed.
```maxon
typealias Slot = int(0 to u64.max)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	// A name the BUFFER surface also has. It is off the `Array` roster, so it is the corpus door's own.
	function elementSize() returns Slot
		return 99
	end 'elementSize'

	// The buffer, reached bare — the spelling `stdlib/Array.maxon` writes throughout.
	function bufferBare() returns Slot
		return managed.elementSize()
	end 'bufferBare'

	// The buffer, reached through the explicit `self.` — the same receiver, one token longer.
	function bufferViaSelf() returns Slot
		return self.managed.elementSize()
	end 'bufferViaSelf'

	// THE REVERSE DIRECTION: a bare sibling call still means the RECORD's own method.
	function ownBare() returns Slot
		return elementSize()
	end 'ownBare'

	// And so does the `self.` spelling of it.
	function ownViaSelf() returns Slot
		return self.elementSize()
	end 'ownViaSelf'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha")
	// The third buffer spelling, from OUTSIDE the declaration, and the third record one beside it.
	let outsideBuffer = a.managed.elementSize()
	let outsideOwn = a.elementSize()
	print("{a.bufferBare()} {a.bufferViaSelf()} {outsideBuffer} {a.ownBare()} {a.ownViaSelf()} {outsideOwn}")
	return 0
end 'main'
```
```stdout
8 8 8 99 99 99
```
```exitcode
0
```

<!-- test: a-managed-swap-through-the-buffer-is-not-the-records-own -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **THE SAME COLLISION ON A THROWING MEMBER.**
`stdlib/helpers/sort/smallSort.maxon:32` is `try managed.swap(i, j: j)` inside an `export extension
Array` that declares a `swap` of its own — a bare call resolved to the extension's own method would stop
the build at **`E3055 … 'Array.swap' does not throw`**, about a call whose real target throws.
`swap` is off the `Array` roster and on the buffer's, exactly as `elementSize` is; the only thing the
throws-mismatch adds is a diagnostic where the case above would get silence.

**The element is a `String`, so the ownership is exercised and not merely the routing.** A buffer
`swap` MOVES ownership between slots with refcounts unchanged — the reason it may not be built from
`get`+`set` — so a swap that took one reference too many or too few faults or exits **101** rather
than printing. Fifty-one reversals run it 102 times over four managed elements, and the exit code is
pinned because a leak lands after the last `print`.
```maxon
typealias Slot = int(0 to u64.max)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	// `smallSort.maxon`'s own body: the record declares `swap`, and its `swap` calls the BUFFER's.
	// Resolving the inner call to THIS method would be unbounded recursion, which is what the
	// throws-mismatch was really reporting.
	function swap(i Slot, j Slot)
		try managed.swap(i, j: j) otherwise panic("swap: the caller pre-bounded i and j")
	end 'swap'

	// THE REVERSE DIRECTION, through `self.`: the record's own `swap` above, not the buffer's.
	function reverseRange(lo Slot, hi Slot)
		if hi <= lo + 1 'trivial'
			return
		end 'trivial'
		var i = lo
		var j = hi - 1
		while i < j 'loop'
			self.swap(i, j: j)
			i = i + 1
			j = j - 1
		end 'loop'
	end 'reverseRange'

	// THE REVERSE DIRECTION, bare: a sibling call to a name the buffer also has still means the record.
	function swapEnds()
		swap(0, j: (count() - 1) as Slot)
	end 'swapEnds'

	function reverseAll()
		reverseRange(0, hi: count() as Slot)
	end 'reverseAll'
end 'Array'

typealias StrArray = Array with String

function main() returns ExitCode
	let a = StrArray.create(0)
	a.push("alpha")
	a.push("beta")
	a.push("gamma")
	a.push("delta")
	for _ in 0 upto 51 'rounds'
		a.reverseAll()
	end 'rounds'
	a.swapEnds()
	let w = try a.get(0) otherwise panic("0 is in range")
	let x = try a.get(1) otherwise panic("1 is in range")
	let y = try a.get(2) otherwise panic("2 is in range")
	let z = try a.get(3) otherwise panic("3 is in range")
	print("{w} {x} {y} {z} {a.count()}")
	return 0
end 'main'
```
```stdout
alpha gamma beta delta 4
```
```exitcode
0
```

<!-- test: a-library-array-value-reaches-a-declared-own-array-parameter -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **A VALUE CROSSES THE SPLIT, AND THE ELEMENT IS MANAGED SO THE CROSSING IS AN OWNERSHIP CLAIM AND
NOT ONLY A TYPE ONE.** `String.split` hands back the LIBRARY's `Array with String`; `takesMine` declares
the PROGRAM's. They are two declarations, and the argument is admitted because both are the
sole-field-buffer shape over one element and therefore one record — see the section above. The exit code
is the count, and the three `String` records are freed by the same `__managed_decref` walk whichever
declaration named the array (a leak exits 101).
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias MyStrings = Array with String

function takesMine(parts MyStrings) returns Integer
	return parts.count()
end 'takesMine'

function main() returns ExitCode
	let s = "a,b,c"
	return takesMine(s.split(",")) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
3
```

<!-- test: a-declared-own-array-value-reaches-a-library-parameter -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐ **THE SAME CROSSING THE OTHER WAY, INTO `stdlib/` ITSELF.** `String.from(bytes ByteArray)` is
declared over the library's `Array with Byte`; the argument is the program's own. It is the direction
that matters most, because the library body then goes on to call `reserve`, `count` and `appendMemory`
on it — members served from the library's declaration, on a record the program built.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias MyBytes = Array with Byte

function main() returns ExitCode
	let mine = MyBytes.create(0)
	mine.push(72 as Byte)
	mine.push(105 as Byte)
	mine.push(33 as Byte)
	let s = String.from(mine)
	print(s)
	return s.byteLength() as ExitCode
end 'main'
```
```stdout
Hi!
```
```exitcode
3
```

<!-- test: for-in-walks-both-arrays-in-one-program -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐ **`for … in` ADMITS BOTH, AND BY DIFFERENT ROUTES.** The library's array declares `createIterator()`,
so it is rewritten to its `ArrayIterator` and walked as a cursor; the program's own declares none, so it
takes the COUNTED form off `count`/`get` (`Parser.requireIterableSource`'s array arm exists for exactly
this declaration). One program, one loop keyword, two lowerings.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let mine = NumArray.create(0)
	mine.push(4 as Num)
	mine.push(5 as Num)
	var total = 0 as Count
	for n in mine 'ownLoop'
		total = total + n as Count
	end 'ownLoop'
	for part in "a,bb,ccc".split(",") 'librarysLoop'
		total = total + part.byteLength()
	end 'librarysLoop'
	return total as ExitCode
end 'main'
```
```exitcode
15
```

<!-- test: error.a-library-only-member-is-not-served-on-the-programs-own-array -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⛔ **THE SCOPING, SEEN FROM THE PROGRAM'S SIDE.** `truncate` is declared on `stdlib/Array.maxon`'s
`Array` and on nothing else in this program, so it is not served on a value of the program's own
container. The refusal names the split rather than reciting the synthesized roster at a reader who can
see a `truncate` in the library source: *"that list IS the surface"* is true of the surface and useless
here.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias MyBytes = Array with Byte

function main() returns ExitCode
	var mine = MyBytes.create(0)
	mine.push(72 as Byte)
	mine.truncate(0)
	return mine.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:21:7: Unsupported: `Array` member 'truncate' — this value's type is the `type Array` this program declares, and 'truncate' is declared on the `Array` the standard library declares. Declaring an `Array` of your own does not replace the library's: yours answers for the bare name in YOUR files, the library's goes on answering inside `stdlib/`, and they are two different types — so a member declared on one is not served on a value of the other. What both share is the compiler's synthesized surface, which provides managed/get/set/first/count/push/resize/append/appendMemory
```

<!-- test: error.a-program-only-member-is-not-served-on-a-library-array -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⛔ **AND FROM THE LIBRARY'S SIDE, WHICH IS THE HALF A READER MEETS BY SURPRISE.** `at` is declared two
lines up, in this program's own `type Array`, and `s.split(",")` is not a value of it. The receiver-scoped
lookup says so; the roster sentence alone would be about a method the reader is looking straight at.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function at(i Integer) returns Element
		return try managed.get(i) otherwise panic("at: the caller checked the bound")
	end 'at'
end 'Array'

function main() returns ExitCode
	let parts = "a,b,c".split(",")
	print(parts.at(1))
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2015: <fragment>:22:14: Unsupported: `Array` member 'at' — this value's type is the `Array` the standard library declares, and 'at' is declared on the `type Array` this program declares. Declaring an `Array` of your own does not replace the library's: yours answers for the bare name in YOUR files, the library's goes on answering inside `stdlib/`, and they are two different types — so a member declared on one is not served on a value of the other. What both share is the compiler's synthesized surface, which provides managed/get/set/first/count/push/resize/append/appendMemory
```

<!-- test: a-compiler-minted-literal-is-the-library-array -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **A LITERAL THE COMPILER MINTS IS THE LIBRARY'S RECORD, NOT THE PROGRAM'S — and the program never
wrote a type for it to be read from.** `b"Hi!"` and `[4, 5]` name no declaration: the sweep interns their
`Array with Byte` / `Array with int` instances itself. Under a contest the corpus's own declaration has
MOVED (`SignatureIndex.contestStdlibTypeName`), so a mint filed under the bare name lands on the
PROGRAM's container and every library-only member is refused on a value the reader never typed. `isEmpty`
is declared on `stdlib/Array.maxon` and nowhere else here, so it is the whole question. The program
prints `false false` and exits 5.
```maxon
public type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

function main() returns ExitCode
	let bytes = b"Hi!"
	let nums = [4, 5]
	print("{bytes.isEmpty()} {nums.isEmpty()}")
	return (bytes.count() + nums.count()) as ExitCode
end 'main'
```
```stdout
false false
```
```exitcode
5
```

<!-- test: a-minted-managed-element-literal-is-the-library-array-and-balances -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐ **THE SAME MINT WITH A MANAGED ELEMENT, WHERE A WRONG RECORD IDENTITY IS A LEAK OR A DOUBLE FREE
RATHER THAN AN EXPECTATION MISMATCH.** `["a", "bb"]` interns `Array with String`; `contains` is served
only from the library's declaration. The two `String` records are freed by one `__managed_decref` walk,
so a record identity that picked the wrong declaration exits 101 rather than 2.
```maxon
public type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

function main() returns ExitCode
	let words = ["a", "bb"]
	print("{words.contains("bb")}")
	return words.count() as ExitCode
end 'main'
```
```stdout
true
```
```exitcode
2
```

<!-- test: error.a-conformer-of-another-name-under-a-contest-is-still-refused-under-its-own-name -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⛔⛔ **THE TWO-DECLARATIONS SENTENCE IS ABOUT TWO `Array`s, SO A RECEIVER THAT IS NEITHER MAY NOT BE
HANDED IT.** `refuseArrayMemberTheOtherDeclarationCarries` gates on whether the receiver is one of the
two `Array`s, not only on whether a CONTEST exists. The array surface serves every
`BuiltinArrayLiteral` conformer, so this program — a contested `type Array` AND a `Bag`, asking a `Bag`
for a member the OTHER declaration carries — would otherwise meet *"this value's type is the `Array` the
standard library declares"*: `receiverIsTheProgramsOwn` is `false` for the WRONG REASON, the library arm
is taken, and **the whole sentence frame is false, not merely its noun** — which is why naming the
receiver would fix the first word and leave the claim standing.

A conformer of another name falls through to the roster refusal, which states what the SURFACE
serves — and the surface is exactly what such a receiver has.

⚠ The three conditions are all load-bearing and no earlier case has them together: the sibling above
declares no `Array`, so the contest gate returns before the defect; every other two-declaration case has
an `Array` receiver.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function at(index Integer) returns Element throws ArrayError
		return try managed.get(index)
	end 'at'
end 'Array'

type Bag uses Element implements BuiltinArrayLiteral
	typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Bag'

typealias IntBag = Bag with Integer

function main() returns ExitCode
	var b = IntBag.create()
	b.push(7 as Integer)
	return b.at(0) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2015: <fragment>:39:11: Unsupported: `Bag` member 'at' — the compiler provides managed/get/set/first/count/push/resize/append/appendMemory; that list IS the surface, so nothing else is served here
```

<!-- test: error.a-conformer-of-another-name-is-refused-under-its-own-name -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⛔ **THE ROSTER REFUSAL NAMES THE TYPE THE VALUE ACTUALLY HAS.** Since a conformer of any name IS the
record, the array surface serves more than one declaration — so the refusal cannot name a constant. This
program declares no `Array` at all and `Bag` is the only container in it; a sentence about `Array` would
send the reader to a type their program does not have, which is the mistake `surfaceRosterProvider`'s
own rule forbids. The roster itself is unchanged: it is the surface's, and the surface is shared.
```maxon
type Bag uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Bag'

typealias IntBag = Bag with Integer

function main() returns ExitCode
	var b = IntBag.create()
	b.push(1 as Integer)
	return b.nosuchmember() as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2015: <fragment>:21:11: Unsupported: `Bag` member 'nosuchmember' — the compiler provides managed/get/set/first/count/push/resize/append/appendMemory; that list IS the surface, so nothing else is served here
```

<!-- test: error.the-librarys-array-is-refused-under-the-name-its-file-writes -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⛔⛔ **AND THE OTHER SIDE OF THAT NOUN — THE ONE THAT CAN LEAK A NAME NO AUTHOR MAY WRITE.** Under a
contest the corpus's declaration is keyed under this compile's MINT, so a refusal reading the receiver's
instance straight off says **`__Array`** — a spelling `Parser.requireUnreservedName` forbids the reader
from typing, about a type they cannot name. `nosuchmember` is on neither declaration, so this falls past
the two-declarations refusal to the roster one, which is the door that has to say `Array`.
```maxon
type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

function main() returns ExitCode
	let parts = "a,b,c".split(",")
	return parts.nosuchmember() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:18:15: Unsupported: `Array` member 'nosuchmember' — the compiler provides managed/get/set/first/count/push/resize/append/appendMemory; that list IS the surface, so nothing else is served here
```

<!-- test: error.a-conformer-named-for-a-container-the-compiler-serves-is-refused -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⛔⛔ **THE MARKER IS OPEN TO ANY NAME EXCEPT ONE THE COMPILER ALREADY SERVES A CONTAINER UNDER, AND
WITHOUT THAT EXCEPTION A FIXED-SIZE `FixedArray with 3 Num` GROWS.** `Bag` above is admitted because the
compiler owns no `Bag`; `FixedArray` is different in kind, because the compiler synthesizes that container itself and
a `FixedArray with N T` states its SIZE as a second coordinate of its instance identity
(`GenericInstanceRegistry.fixedSizes`) where a `__ManagedMemory with T` states none.

**Without it, the declaration below added to an ordinary program** is filed as a conformer by
`noteArrayLiteralConformer`, `isArrayBaseName("FixedArray")` goes TRUE through the non-corpus widening, and
`Parser.dispatchMethodOnReceiver` — which asks the ARRAY arm before the fixed-array one — serves the growable
surface on a fixed-size receiver. `Vec3.create()` reports **count 0**, four `push`es take it to **4**,
and `resize(9)` to **9**. Not a refusal and not a diagnostic: the size that is part of the type is
simply gone.

⇒ **A name the compiler serves a container under is not open to the marker.** The conformance REQUIRES a
`static init(value mutable __ManagedMemory) returns Self` (E3016 without one), and that body's identity is
precisely what cannot be honoured under such a name — so the declaration is refused where it constructs,
with the container's own reason rather than the `String`/`Character` sentence a `Holder` gets.
```maxon
type FixedArray uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'
end 'FixedArray'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:8:10: Unsupported: `FixedArray` is a generic container the compiler SYNTHESIZES the record for, so a `FixedArray with …` is already this compiler's own instance and not the `__ManagedMemory` record a `BuiltinArrayLiteral` conformer's literal is an identity on. Honouring the marker would put every `FixedArray` on the growable array's surface — `push`, `resize` — under the container's own name, which is a wrong answer rather than a refusal. Rename the declaration, or drop the marker
```

<!-- test: a-conformer-named-for-the-list-is-admitted-because-the-list-left-the-class -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
⭐⭐ **`List` IS NOT IN THE CLASS, AND THIS CASE IS THE GUARD ON THAT.** The compiler synthesizes no
`List`: the name is absent from `isBuiltinGenericBaseNameBesidesTheRecord`, so
`requireNameIsNotABuiltinContainerBase` does not answer about it — a user `type List` is an ordinary
declaration, exactly like the `Bag` further up, and the `BuiltinArrayLiteral` marker gives it the growable
surface it asked for. `l.resize(9)` then `count()` answers **9**, at exit 9.

⚠ **THE SAME 9 WOULD BE A WRONG ANSWER IF `List with …` WERE THIS COMPILER'S OWN INSTANCE** — the marker
would put the growable surface under the container's own name. Nothing of the compiler's is under that
name, so the 9 is the declaration's own answer.
⇒ **Re-add `List` to that roster and this case goes red**, which is the whole of why it is kept.

⛔ **THE CLASS ABOVE HAS ONE USER-WRITABLE MEMBER.** The roster is `FixedArray`, `__ManagedList`, `__ManagedListNode`, `__ManagedMemoryCursor`, and the three
`__` names are refused earlier by `E2051` (*"declarations starting with `__` are reserved"*), so no second
name can demonstrate that the rule is about the CLASS until the compiler synthesizes another container under a
writable name. The refusal itself is pinned by the `FixedArray` case directly above.
```maxon
typealias Num = int(0 to 100)

type List uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'
end 'List'

typealias NumList = List with Num

function main() returns ExitCode
	let l = NumList.create()
	l.resize(9)
	return l.count() as ExitCode
end 'main'
```
```exitcode
9
```

<!-- test: error.a-conformer-named-for-a-container-that-constructs-nothing-still-does-not-take-its-surface -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⭐⭐ **THE HALF THE TWO CASES ABOVE CANNOT SEE: A CONFORMER THAT CONSTRUCTS NOTHING.** Its `init` satisfies
the conformance by DELEGATING, so it never reaches a fused-wrapper literal and the declaration stands. What
must still hold is that the marker did not make `FixedArray` an ARRAY declaration, and the only thing holding
that is `ProgramSignatures.noteArrayLiteralConformer`'s skip.

⚠ **THE ASSERTION IS THE RECORD, NOT A ROSTER.** Every member of a `FixedArray` is `stdlib/FixedArray.maxon`'s,
so there is no synthesized surface for a sentence to recite — and what the refusal names is the fact the
case is about: the RECORD is this compiler's, so a `type FixedArray` declared here is not the container the
instance denotes. A hijacked receiver would be served `push` and answer 4, which is what this case fails
on — or, without the skip, not be refused at all.

⭐ **THE DEPENDENCY RUNS ONE WAY.** The skip does not merely cover the surface while the refusal covers the
declaration; disabling each in turn shows which rests on which:

| sabotage | this case | the two above |
|---|---|---|
| **skip off**, refusal on | `E3005 … Cannot return 'FixedArray' from function declared to return 'FixedArray.ElementMemory'` | **compilation SUCCEEDS** — no refusal at all |
| skip on, **refusal off** | **PASS** | `requireFusedWrapperTag`'s `String`/`Character` sentence |

⇒ **The skip is the load-bearing rule and it is what makes the refusal REACHABLE.** Without it
`isArrayBaseName` answers TRUE for the name, `firstFieldIsItsOwnBuffer` follows, and
`Parser.emitFusedWrapperLiteral` returns down its IDENTITY arm before any of the three sentences is asked —
which is precisely how a fixed array would be served `push`. The refusal is not a second half; it is
the NOUN the declaration gets once the skip has taken it off the array surface.
```maxon
typealias Num = int(0 to 100)

type FixedArray uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return FixedArray.init(managed)
	end 'init'
end 'FixedArray'

typealias Vec3 = FixedArray with 3 Num

function main() returns ExitCode
	var v = Vec3.create()
	v.push(5 as Num)
	return v.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:18:2: Unsupported: a member access on 'v': `FixedArray` is a BUILTIN whose runtime record the compiler SYNTHESIZES rather than compiling a declaration for, so a `FixedArray with …` is this compiler's own instance and its members are the container's — not the ones a `type FixedArray` declared here carries. Rename the declaration to reach its own members
```

<!-- test: error.a-string-marker-conformer-named-for-a-container-is-not-this-doors-subject -->
<!-- skip: language difference: a raw buffer has an element type here, and a field of maxon's bare __ManagedMemory in a program that never says what the buffer holds has none to take (README, Modules: The raw surface is the library tiers') -->
<!-- positions: moved -->
<!-- tier: stdlib -->
⛔ **THE CONTAINER-NAME REFUSAL'S NOUN IS RIGHT ONLY FOR THE ARRAY MARKER.**
`Parser.requireNameIsNotABuiltinContainerBase` RENDERS the marker into its sentence rather than spelling
it, but rendering carries the marker's NAME and not the REASON under it, which is the growable surface.
Ungated, it would answer the declaration below — `interface-conformance.error.literal-marker-conformer-would-be-dropped-through-the-wrong-cascade`
with only the type's name changed — with:

> ``…not the `__ManagedMemory` record a `BuiltinStringLiteral` conformer's literal is an identity on.
> Honouring the marker would put every `FixedArray` on the growable array's surface — `push`, `resize`…``

Three clauses, none of them true of it: the declaration is **not generic**, so the `FixedArray with …` the
sentence quotes does not exist; `ProgramSignatures.noteArrayLiteralConformer` is called for the ARRAY marker
alone, so no array surface is at stake and nothing is skipped; and it would **preempt**
`requireFusedWrapperTag`, whose sentence is the right one here and is what the byte-for-byte identical
declaration named `Wrapped` gets.

⇒ **The door is gated on the array marker, the same opening clause its sibling
`requireArrayMarkerDeclaresTheBuffer` has.** The assertion below is that the name `FixedArray` buys this
declaration NOTHING — it meets the byte-record sentence a `Wrapped` meets, because the byte record is what
its marker is about. A container name is disqualifying for the ARRAY marker specifically, and that is the
whole of the rule.
```maxon
type FixedArray implements BuiltinStringLiteral
	// TODO: language difference: a raw buffer has an element type here, and a field of maxon's bare __ManagedMemory in a program that never says what the buffer holds has none to take (README, Modules: The raw surface is the library tiers')
	var managed as __ManagedMemory
	var flag as bool

	static function init(mutates value __ManagedMemory) returns Self
		return Self{managed: value, flag: false}
	end 'init'
end 'FixedArray'

function main() returns ExitCode
	var mm = try __ManagedMemory.create(64, elementSize: 1) otherwise return 1
	try mm.setLength(40) otherwise return 2
	let w = FixedArray.init(mm)
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:7:10: Unsupported: `FixedArray` implements `BuiltinStringLiteral`, one of `stdlib/Builtins.maxon`'s literal markers, so its record would be the compiler's own fused byte record rather than the fields it declares. The compiler mints that record only for the two names it owns the record FOR — `String` and `Character` — because a conformer of any other name gets a VALUE whose bytes are a byte record's and whose IDENTITY is a struct's: every declared field the fused record has no slot for is discarded at construction, and the struct cascade that later drops or clones it reads past the record's end
```

<!-- test: a-declared-roster-member-keyed-by-another-type-is-served-from-the-declaration -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
The record declares `get` keyed by a `String`, which no element index can be, so the call reaches the
declaration's own body: the empty key has count 0 and reads the one element pushed.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function get(key String) returns Element throws ArrayError
		return try managed.get(key.count()) otherwise throw ArrayError.indexOutOfBounds
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(42 as Num)
	return (try a.get("") otherwise 7) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: error.a-declared-roster-member-keyed-by-another-type-refuses-an-index -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
The same declaration handed an integer is an argument of the wrong type for `key`.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function get(key String) returns Element throws ArrayError
		return try managed.get(key.count()) otherwise throw ArrayError.indexOutOfBounds
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	var a = NumArray.create(0)
	a.push(42 as Num)
	return (try a.get(0) otherwise 7) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:27:16: argument type mismatch for 'key': expected 'String', got 'int'
```

<!-- test: a-library-array-is-indexed-by-the-librarys-get-when-the-program-declares-another -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
The program's `get` is keyed by a `String`, and the library array `String.split` returns still takes an element index: the index is judged against the library's own declaration.
```maxon
public type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function get(key String) returns Element throws ArrayError
		return try managed.get(key.count()) otherwise throw ArrayError.indexOutOfBounds
	end 'get'
end 'Array'

function main() returns ExitCode
	let parts = "ab,c".split(",")
	let first = try parts.get(0) otherwise "none"
	return first.count() as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: error.a-library-arrays-count-keeps-the-librarys-type-when-the-program-declares-another -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
The program's `count` answers `Small`, and the library array `String.split` returns still answers `Count`: a `Small` parameter refuses it.
```maxon
typealias Small = int(0 to 1)

typealias Wide = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function count() returns Small
		return 1
	end 'count'
end 'Array'

function takesSmall(n Small) returns Wide
	return n as Wide
end 'takesSmall'

function main() returns ExitCode
	let parts = "ab,c,d".split(",")
	return takesSmall(parts.count()) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:29:9: argument type mismatch for 'n': expected 'Small', got 'Count' — cast the argument with 'as Small'
```

<!-- test: a-declared-roster-member-keyed-by-an-enum-is-served-from-the-declaration -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
An enum is not an element index either, so a `get` keyed by one is the declaration's own.
```maxon
typealias Num = int(0 to 1000)

enum End
	front
	back
end 'End'

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function get(side End) returns Element throws ArrayError
		if side == End.front 'front'
			return try managed.get(0) otherwise throw ArrayError.indexOutOfBounds
		end 'front'
		return try managed.get(1) otherwise throw ArrayError.indexOutOfBounds
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(40 as Num)
	a.push(2 as Num)
	return ((try a.get(End.front) otherwise 0) + (try a.get(End.back) otherwise 0)) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: error.a-declared-ranged-index-refuses-another-alias -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
A `get` declared over a ranged index alias is served by the compiler, and its index argument must be that alias.
```maxon
typealias Num = int(0 to 1000)

typealias Slot = int(0 to 100)

typealias Other = int(0 to 100)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function get(index Slot) returns Element throws ArrayError
		return try managed.get(index) otherwise throw ArrayError.indexOutOfBounds
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	var a = NumArray.create(0)
	a.push(42 as Num)
	let at = 0 as Other
	return (try a.get(at) otherwise 7) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:30:16: argument type mismatch for 'index': expected 'Slot', got 'Other' — cast the argument with 'as Slot'
```

<!-- test: error.a-declared-ranged-index-refuses-a-string -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- positions: moved -->
<!-- tier: stdlib -->
A `String` is no index at all, whatever alias the declaration names.
```maxon
typealias Num = int(0 to 1000)

typealias Slot = int(0 to 100)

type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function get(index Slot) returns Element throws ArrayError
		return try managed.get(index) otherwise throw ArrayError.indexOutOfBounds
	end 'get'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	var a = NumArray.create(0)
	a.push(42 as Num)
	return (try a.get("") otherwise 7) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:28:16: argument type mismatch for 'index': expected 'Slot', got 'String'
```

<!-- test: error.the-library-arrays-index-refuses-a-string -->
<!-- positions: moved -->
The library `Array`'s `get` refuses a `String` index the same way.
```maxon
typealias Num = int(0 to 1000)

typealias NumArray = Array with Num

function main() returns ExitCode
	var a = NumArray.create(0)
	a.push(42 as Num)
	return (try a.get("") otherwise 7) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:8:16: argument type mismatch for 'index': expected 'ElementIndex', got 'String'
```

<!-- test: a-user-array-keeps-its-own-hash-and-equals -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
A program's own `type Array` that declares `hash` and `equals` is served by them, method and operator alike.
```maxon
typealias Num = int(0 to 1000)

type Array uses Element implements BuiltinArrayLiteral, Equatable, Hashable
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function hash() returns HashValue
		return 7
	end 'hash'

	function equals(other Self) returns bool
		return other.count() >= 0
	end 'equals'
end 'Array'

typealias NumArray = Array with Num

function main() returns ExitCode
	let a = NumArray.create(0)
	a.push(9 as Num)
	let b = NumArray.create(0)
	print("{a.hash()} {a.equals(b)} {a == b}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 true true
```

<!-- test: a-library-string-array-key-beside-a-user-array -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
A library `StringArray` is a working `Map` key in a program that declares its own `type Array`.
```maxon
public type Array uses Element implements BuiltinArrayLiteral
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'
end 'Array'

typealias Integer = int(i64.min to i64.max)

typealias Index = Map with (StringArray, Integer)

function main() returns ExitCode
	let m = Index.create()
	try m.insert(freeze("a,b".split(",")), value: 7) otherwise ignore
	let found = try m.get("a,b".split(",")) otherwise 0
	print("{found}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-library-string-array-key-is-not-hashed-by-a-user-array -->
<!-- skip: language difference: maxon's raw memory surface is mapped onto Array where an operation has a counterpart and is otherwise not provided, because its safety rests on run-time reference counts and shared buffers that minimaxon's ownership model replaced (README, Where it differs from Maxon: Maxon's raw memory surface is mapped onto `Array` where an operation has a counterpart, and is otherwise not provided) -->
<!-- tier: stdlib -->
The library `StringArray` key hashes and compares through the library's own conformance, never through
the `hash` and `equals` a program's own `type Array` declares.
```maxon
public type Array uses Element implements BuiltinArrayLiteral, Hashable, Equatable
	export typealias ElementMemory = __ManagedMemory with Element
	export var managed as ElementMemory

	static function init(mutates managed ElementMemory) returns Self
		return Self{managed: managed}
	end 'init'

	static function create() returns Self
		return Self{}
	end 'create'

	function hash() returns HashValue
		return 7
	end 'hash'

	function equals(other Self) returns bool
		return other.count() >= 0
	end 'equals'
end 'Array'

typealias Integer = int(i64.min to i64.max)

typealias Index = Map with (StringArray, Integer)

function main() returns ExitCode
	let m = Index.create()
	try m.insert(freeze("a,b".split(",")), value: 7) otherwise ignore
	let found = try m.get("c,d".split(",")) otherwise 0
	print("{found}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```
