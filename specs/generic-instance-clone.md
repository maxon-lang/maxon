---
feature: generic-instance-clone
status: stable
keywords: [generics, clone, deep-clone, monomorphization, managed]
category: memory
---
# Deep Clone of a Non-`Array` Generic Instance

## Documentation

A monomorphized generic instance (`Box with String`) is a base-struct box whose SUBSTITUTED fields own
managed heap, so it needs a per-instance deep cloner `__clone_<mangled>` exactly as it needs the
per-instance destructor cascade `__destruct_<mangled>`. It is the clone twin of that cascade: allocate a
fresh box, blit it, then replace each blit-copied shallow pointer with an independent copy through the
substituted field's own clone strategy.

Without it an `Array with (Box with String)` cannot be copied at all — `slice`/`clone`/`append` need a
single `(box) -> newBox` cloner for the element to bake into the layout descriptor's `copyFunc@32`, and a
non-`Array` instance would have none. The refusal is raised inside `stdlib/Array.maxon`'s shared body and blamed
at the instantiation the user wrote.

## Tests

<!-- test: clone-array-of-generic-instances -->
### An array of generic instances clones deeply, and the clone outlives the source
The helper's `src` (and every `Box with String` in it) is freed when the helper returns, so only a deep,
independent clone can still be read. A cloner that blitted the element pointer would leave the clone
pointing at a freed box.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var v as T
	export var tag as Integer

	static function create(x T, tag Integer) returns Self where T implements Copyable
		return Self{v: x.clone(), tag: tag}
	end 'create'
end 'Box'

typealias StrBox = Box with String

typealias BoxArray = Array with StrBox

function makeClone() returns BoxArray
	var src = BoxArray.create(0)
	src.push(StrBox.create("first boxed string, long enough to live on the heap", tag: 10))
	src.push(StrBox.create("second boxed string, long enough to live on the heap", tag: 20))
	return src.clone()
end 'makeClone'

function main() returns ExitCode
	let copy = makeClone()
	if copy.count() != 2 'badCount'
		return 91
	end 'badCount'
	let b = copy.get(1)
	if not b.v.equals("second boxed string, long enough to live on the heap") 'badString'
		return 93
	end 'badString'
	return try b.tag as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
20
```

<!-- test: clone-is-independent-of-a-mutated-source -->
### Replacing the source's element does not change the clone
Both arrays are alive at once and the source's slot 0 is REPLACED after the clone was taken, which
releases the box the source held there. The clone still reads its own box, with its own `String`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var v as T
	export var tag as Integer

	static function create(x T, tag Integer) returns Self where T implements Copyable
		return Self{v: x.clone(), tag: tag}
	end 'create'
end 'Box'

typealias StrBox = Box with String

typealias BoxArray = Array with StrBox

function main() returns ExitCode
	var src = BoxArray.create(0)
	src.push(StrBox.create("original boxed string, long enough to live on the heap", tag: 7))
	let copy = src.clone()
	src.set(0, value: StrBox.create("replaced", tag: 99))
	let theirs = src.get(0)
	if theirs.tag != 99 'sourceNotReplaced'
		return 93
	end 'sourceNotReplaced'
	if not theirs.v.equals("replaced") 'sourceStringNotReplaced'
		return 94
	end 'sourceStringNotReplaced'
	let mine = try copy.get(0) otherwise return 95
	if not mine.v.equals("original boxed string, long enough to live on the heap") 'cloneFollowedTheSource'
		return 96
	end 'cloneFollowedTheSource'
	return try mine.tag as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: clone-of-an-instance-over-the-enclosing-type-parameter -->
### The element instance is written over the ENCLOSING generic's own type parameter
`Bag`'s inner `typealias EBox = Box with Element` names no concrete instance in the shared body; it is
re-interned per enclosing instantiation, so `Bag with Integer` is what mints `Box with Integer`. The clone
inside `Bag`'s shared body therefore has to reach the SAME per-instance cloner the top-level case does.

The clone and the source are both live at the read, so a cloner that blitted the element POINTER — rather
than allocating a fresh box per element — would hand two owners one box, and the second `__mm_decref` would
free what the first already freed. That box IDENTITY is what this case pins, and it pins it whatever the
payload is.

This case instantiates `Bag` at a scalar. Its managed spelling — `Bag with String` — is
`generic-opaque-value-store`'s `a-container-of-records-over-the-enclosing-parameter-is-created`: the
container is created, and it releases each element through the enclosing instance's layout descriptor, which
carries the element's per-instantiation destructor.

⚠ The element's payload is read only through the box's own `tag`, not through `e.v`. A shared body's
method returning an inner alias over a NESTED instance (`Array with (Box with Element)`) hands the caller
`Bag.EBoxArray` unsubstituted, so `e.v` resolves to the bare type parameter and a member call on it
panics `enclosingTypeParamName` — a substitution gap of its own, unrelated to the cloner and reproducible
with `return self.items` and no clone at all.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var v as T
	export var tag as Integer

	static function create(x T, tag Integer) returns Self where T implements Copyable
		return Self{v: x.clone(), tag: tag}
	end 'create'
end 'Box'

type Bag uses Element
	export typealias EBox = Box with Element
	export typealias EBoxArray = Array with EBox
	var items as EBoxArray

	static function create() returns Self
		return Self{items: EBoxArray.create(0)}
	end 'create'

	function add(mutates self, x Element, tag Integer) where Element implements Copyable
		self.items.push(EBox.create(x, tag: tag))
	end 'add'

	function copy() returns EBoxArray where Element implements Copyable
		return self.items.clone()
	end 'copy'
end 'Bag'

typealias IntBag = Bag with Integer

function main() returns ExitCode
	var b = IntBag.create()
	b.add(91, tag: 4)
	let c = b.copy()
	if c.count() != 1 'badCount'
		return 91
	end 'badCount'
	let e = c.get(0)
	return try e.tag as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: a-struct-owning-a-set-instance-clones -->
### The SOURCE-LEVEL `p.clone()` gate admits a struct owning a declared generic's instance
`requireStructCloneSupported` admits `clone` on a struct owning a `Set`/`Map` field, because a declared
generic's instance has a per-instance cloner to route the field through. `Set` is a DECLARED
generic (`stdlib/Set.maxon`), so `__clone_Set_String` is a field cascade over its substituted columns —
`elements` through `__managed_clone_managed` + `__str_clone`, `states` and `hashes` through
`__managed_clone` — and a hash table copied column-for-column is a valid independent set.

The source `Bucket` and its Set die inside the helper, so the clone is read alone: a column shared rather
than copied would leave every member pointing at a freed record.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StringSet = Set with String

type Bucket
	export var members as StringSet
	export var tag as Integer

	static function create(tag Integer) returns Self
		return Self{members: StringSet.create(), tag: tag}
	end 'create'
end 'Bucket'

function detached() returns Bucket
	var b = Bucket.create(5)
	b.members.insert("a string long enough to force a heap allocation")
	b.members.insert("a second string long enough to force a heap allocation")
	return b.clone()
// b, its Set, its three columns and both Strings are freed when this function returns
end 'detached'

function main() returns ExitCode
	let c = detached()
	if c.members.count() != 2 'badCount'
		return 91
	end 'badCount'
	if not c.members.contains("a second string long enough to force a heap allocation") 'lostAMember'
		return 92
	end 'lostAMember'
	return try c.tag as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

### A container of OPAQUE-ELEMENT containers is refused, not cloned word-for-word

`containerElementIsManaged` is `typeIsManaged` of the element, and `typeIsManaged` of a bare type parameter
is **false** — not because the element owns nothing, but because a shared body cannot say what it owns. The
two clone doors read that `false` as *"a trivial element, so the record's own words ARE the copy"*, while the
instance the program actually builds stamps `element_drop@24` from the enclosing descriptor and that word can
be live.

⚠ **The door is a container of CONTAINERS.**
The OUTER array's element is `Array with Element` — a `genericInstance`, so the outer array is not itself
opaque and takes the CONCRETE copy path rather than the descriptor-reading one. The per-element cloner that
path resolves for the inner array is `__managed_clone`, a word-for-word buffer copy that retains no element,
so the copy and the source would then cascade `__str_decref` over the same records. **Without the refusal
the row count prints and the program dies `0xC0000005` at teardown.**

<!-- test: error.a-container-of-opaque-element-containers-is-refused -->
<!-- skip: language difference: maxon refuses the program for one of its implementation limits (E2015), which this compiler's layout does not share: its argument slots, type arguments, byte strings, struct backings, try blocks and generic dispatch have no such bound (README, Where it differs from Maxon) -->
<!-- positions: moved -->
```maxon
typealias Idx = int(0 to u64.max)

type Bag uses Element
	export typealias Inner = Array with Element
	export typealias Outer = Array with Inner
	var rows as Outer

	function addRow(r Inner)
		rows.push(r)
	end 'addRow'

	function copyRows() returns Outer
		return rows.clone()
	end 'copyRows'

	function count() returns Idx
		return rows.count()
	end 'count'

	static function create() returns Self
		return Self{rows: Outer{}}
	end 'create'
end 'Bag'

typealias StrBag = Bag with String

typealias Strs = Array with String

function main() returns ExitCode
	var b = StrBag.create()
	var r = Strs.create(0)
	var sb = ""
	sb = "{sb}a heap row element long enough to allocate"
	r.push(sb)
	b.addRow(r)
	let c = b.copyRows()
	print("{c.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:6:19: Unsupported: `slice` COPIES each element of an `Array with <type parameter>` field, but this generic type is instantiated with a type whose managed element cannot be deep-cloned — a compiler-owned aggregate (`__ManagedFile`), a base-struct-less generic instance with no runtime copy of its own, an ELEMENT held at an interface type (an element slot is one machine word and a fat pointer is two), or a generic instance that owns one of those. String / struct / boxed-union / container (`Array with int`, `List with String`, `Array with (Array with String)`) / trivial instantiations, a record holding an interface-typed FIELD, and a declared generic's instance whose own substituted fields are all deep-cloneable (`Box with String`), ARE supported.
note: stdlib/Array.maxon:83:32: raised inside the library, on behalf of the construct above
```

### …and a TRIVIAL instantiation of the identical shape still clones

The false-reject control. The refusal is gated on some instantiation making the opaque element own a record;
where every `with` in the program makes it a scalar, the inner buffers copy correctly word-for-word with no
cloner at all, and refusing them would be a wrong answer about a program that owes nothing. This program is
the one above with `String` replaced by a ranged `int` and nothing else changed.

<!-- test: a-trivial-instantiation-of-the-same-nested-shape-still-clones -->
```maxon
typealias Idx = int(0 to u64.max)

typealias Small = int(0 to 100)

type Bag uses Element
	export typealias Inner = Array with Element
	export typealias Outer = Array with Inner
	var rows as Outer

	function addRow(mutates self, r Inner) where Element implements Copyable
		rows.push(r.clone())
	end 'addRow'

	function copyRows() returns Outer where Element implements Copyable
		return rows.clone()
	end 'copyRows'

	function count() returns Idx
		return rows.count()
	end 'count'

	static function create() returns Self
		return Self{rows: Outer{}}
	end 'create'
end 'Bag'

typealias SmallBag = Bag with Small

typealias Smalls = Array with Small

function main() returns ExitCode
	var b = SmallBag.create()
	var r = Smalls.create(0)
	r.push(41)
	b.addRow(r)
	let c = b.copyRows()
	print("{c.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: error.member-call-on-an-unsubstituted-element-payload-is-diagnosed -->
<!-- positions: moved -->
### A member call on a value still held at a type parameter is REFUSED, and the refusal names the parameter
⭐ **THE REFUSAL THAT SURVIVES SUBSTITUTION BEING CORRECT.** The call is INSIDE the shared body, where no
instantiation is in scope: `Bag` is compiled once against the declaration view, and `main`'s
`Bag with Integer` fixes nothing inside `holdsNinetyOne`. So the program is refused even though every `with`
in it binds `Element` to `Integer` — which is what makes this about the DISPATCH and not about the crossing.

⚠ The phrase builder reads the parameter's name from the TOKEN, not from the CALLER's parameters — at file
scope there is no caller: a parameter's name is a property of the TOKEN, not of whatever encloses the use.
```maxon
typealias Integer = int(i64.min to i64.max)

type Bag uses Element
	typealias EArr = Array with Element
	var items as EArr

	static function create() returns Self
		return Self{items: EArr.create(0)}
	end 'create'

	function add(mutates self, x Element) where Element implements Copyable
		self.items.push(x.clone())
	end 'add'

	function holdsNinetyOne() returns bool
		let e = try self.items.get(0) otherwise return false
		return e.equals(91)
	end 'holdsNinetyOne'
end 'Bag'

typealias IntBag = Bag with Integer

function main() returns ExitCode
	var b = IntBag.create()
	b.add(91)
	return 4 as ExitCode if b.holdsNinetyOne() else 70 as ExitCode
end 'main'
```
```maxoncstderr
error E2015: <fragment>:19:12: Unsupported: no requirement named 'equals' is provided by the constraints on type parameter 'Element' — a method call on a value whose type is an interface, or on a constrained type parameter, dispatches through a witness table, so the method has to be one that interface declares
```

<!-- test: element-payload-through-a-shared-body-return-over-the-enclosing-parameter -->
The same program as the case above, RUNNING. `IntBag` binds `Element` to `Integer`, so `copy()`'s
`Array with (Box with Element)` is an `Array with (Box with Integer)` at this receiver, `e.v` is an
`Integer`, and `.equals(91)` is the ordinary builtin conformance the control below pins. Returns 4.

⭐⭐ **AN ARGUMENT SPELLED AS A NAME IS SUBSTITUTED LIKE ONE WRITTEN INLINE.**
`typealias EBoxArray = Array with EBox` and `Array with (Box with Element)` written inline denote the same
thing, and both compile and run. The inline spelling records a real nested instance, so substitution
recurses into it and reaches `Element`; the named one records an unresolved leaf, so substitution asks the
edge that answers *"which instance does this argument denote"* and recurses into that.

⚠ **What converges is the SUBSTITUTED RESULT, not the interning.** The two spellings are still two
interned instances; this case pins that they behave alike, not that they are one entry. Making them one
means rewriting recorded alias instances after the fold, which has to run after the alias CONTEST settles or
a contested argument gets a last-wins answer baked in — that is a separate piece of work and this case does
not claim it.

⚠ **`struct` is a shared word.** `typeTagName` prints it for a `genericInstance` as well as a
`structRef`, so a probe reporting a result "tagged `struct` and named `Box`" does not say which one the call
returned. The FIELD road below is what attributes this to the substitution rather than to the return.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var v as T
	export var tag as Integer

	static function create(x T, tag Integer) returns Self where T implements Copyable
		return Self{v: x.clone(), tag: tag}
	end 'create'
end 'Box'

type Bag uses Element
	export typealias EBox = Box with Element
	export typealias EBoxArray = Array with EBox
	var items as EBoxArray

	static function create() returns Self
		return Self{items: EBoxArray.create(0)}
	end 'create'

	function add(mutates self, x Element, tag Integer) where Element implements Copyable
		self.items.push(EBox.create(x, tag: tag))
	end 'add'

	function copy() returns EBoxArray where Element implements Copyable
		return self.items.clone()
	end 'copy'
end 'Bag'

typealias IntBag = Bag with Integer

function main() returns ExitCode
	var b = IntBag.create()
	b.add(91, tag: 4)
	let c = b.copy()
	let e = try c.get(0) otherwise return 90
	return 4 as ExitCode if e.v.equals(91) else 70 as ExitCode
end 'main'
```
```exitcode
4
```

<!-- test: element-payload-through-a-shared-body-field-read -->
⭐ **THE SAME SUBSTITUTION REACHED WITHOUT A RETURN AT ALL**, which is what attributes it to the shared
substitution rather than to the method-return crossing. Reading `b.items` directly — the field whose
declared type is the same nested alias — takes no return road, so a repair that lived in the return road
would leave this one refused.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var v as T
	export var tag as Integer

	static function create(x T, tag Integer) returns Self where T implements Copyable
		return Self{v: x.clone(), tag: tag}
	end 'create'
end 'Box'

type Bag uses Element
	export typealias EBox = Box with Element
	export typealias EBoxArray = Array with EBox
	export var items as EBoxArray

	static function create() returns Self
		return Self{items: EBoxArray.create(0)}
	end 'create'

	function add(mutates self, x Element, tag Integer) where Element implements Copyable
		self.items.push(EBox.create(x, tag: tag))
	end 'add'

	function copy() returns EBoxArray where Element implements Copyable
		return self.items.clone()
	end 'copy'
end 'Bag'

typealias IntBag = Bag with Integer

function main() returns ExitCode
	var b = IntBag.create()
	b.add(91, tag: 4)
	let c = b.items
	let e = try c.get(0) otherwise return 90
	return 4 as ExitCode if e.v.equals(91) else 70 as ExitCode
end 'main'
```
```exitcode
4
```

<!-- test: error.a-cyclic-alias-reaching-the-clone-gate-is-refused-not-overflowed -->
<!-- skip: language difference: a generic body that copies a value of its type parameter needs the bound `where T implements Copyable` (README, Where it differs from Maxon: A generic body copies or drops a value of its type parameter only under a bound), which the test does not write, so the body is refused too -->
<!-- positions: moved -->
⭐⭐ **THE DEEP-CLONE GATE WALKS THE TYPE GRAPH, SO IT OWES THAT WALK A CYCLE BREAK.** `Cyc` is
`Array with Cyc`, an infinite type, and E2012 refuses it — but only if the compile survives long enough to
say so. A gate arm that descended without marking the name would re-enter at the same name, because a
container's ELEMENT is the same alias again, until the stack was gone: **STATUS_STACK_OVERFLOW, exit
0xC00000FD, and ZERO BYTES OF OUTPUT.** A crash with no diagnostic reads to a build script like a missing
binary.

⚠ **`Cyc` is DECLARED AND NEVER USED**, and the reach is not the declaration — declaring the alias,
constructing the instance, and even reading the field are all clean. It takes the `.clone()` inside a shared
body to enter the gate, which is why this case sits with the clone family and not with the alias ones.
The struct arm and the generic-alias arm both mark the name; this pins that both reach the break.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Cyc = Array with Cyc

type Holder uses T
	export typealias TArr = Array with T
	var items as TArr

	static function create() returns Self
		return Self{items: TArr.create(0)}
	end 'create'

	function all() returns TArr
		return self.items.clone()
	end 'all'
end 'Holder'

typealias IntHolder = Holder with Integer

function main() returns ExitCode
	var h = IntHolder.create()
	let c = h.all()
	return c.count() as ExitCode
end 'main'
```
```maxoncstderr
error E2012: <fragment>:3:28: Circular typealias dependency: Cyc
```

<!-- test: element-payload-through-a-concretely-instantiated-box -->
The FALSE-REJECT CONTROL for the pair above, and the reason they are a set: the identical `.v.equals(…)`
spelling on a box whose argument is concrete never crosses a shared body's return, so it compiles
and runs. It is what makes the refusal attributable to the SUBSTITUTION rather than to the
spelling — a `.equals()` on a value of a ranged int alias is an ordinary builtin conformance dispatch, and
this case is what says so. Returns 4.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var v as T
	export var tag as Integer

	static function create(x T, tag Integer) returns Self where T implements Copyable
		return Self{v: x.clone(), tag: tag}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.create(91, tag: 4)
	return 4 as ExitCode if b.v.equals(91) else 70 as ExitCode
end 'main'
```
```exitcode
4
```
