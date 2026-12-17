---
feature: cross-file-field-classification
status: stable
keywords: [cross-file, typealias, struct, field, managed, temporary, interner, ownership]
category: ownership
---

# Cross-File Field Classification

## Documentation

"Is this struct field MANAGED?" is one question with one answer, and the file a program spells the
field's type in may not change it. A field typed by a `typealias` declared in a **sibling file** is
the same scalar it would be in one file; a `String`, struct, `Array` or payload-bearing `union`
field is the same managed heap the drop cascade frees.

Two mechanisms read that answer and they must agree:

- the struct's `__destruct_<T>` **drop cascade**, which frees every managed field, and
- `temporary-borrow-lifetime.md`'s promotion of the **box a managed field is read out of**, whose
  whole soundness argument is that "the box frees it at drop" and "the read borrows it" are one
  answer. A box classified SCALAR is not held, so its field's borrow dangles; a box classified
  MANAGED when it is not would be held for nothing.

### Why the file boundary could change the answer at all

A struct layout's field types carry **interned NAME ids**, and the id is meaningless without the
interner it was minted against — a type crossing into the signature index must carry the interner
named alongside it (`classifyUnionPayload` takes one; `foreignNameOf` panics without one). A field
type handed back to the parser has been **re-interned into the parser's own file-local table**, so
its id is a *different number* from the one the whole-program index files that name under.

In a **single-file** program the two tables are folded in the same order, so every id coincides and
a query that resolves a file-local id against the program-wide table happens to be right. Across
files they diverge, and such a resolution answers about **whatever unrelated type name happens to
hold that number** — a classification that follows the interning order rather than the type.

Both directions are wrong answers:

- a **scalar** cross-file alias field (or a payload-free `enum` field) classified MANAGED;
- a **boxed-union** field classified SCALAR, which **admits** the read onto a box nothing keeps
  alive, and the program hangs.

⚠ **THE OBSERVABLE IS A RUNNING PROGRAM.** ⚖ A managed field read out of a temporary is served by
the LIFETIME EXTENSION (`temporary-borrow-lifetime.md`, a user ruling), so the managed arm COMPILES
and RUNS — and it runs correctly only if the classifier says "managed", because that answer is what
decides whether the box is held. Each case below therefore reads its field back and returns it: a
misclassification is `0x3F3F…` or a hang.

The cases pin both directions, and pin the controls that prove the rule holds at the classification
rather than at the door that asks it.

## Tests

<!-- test: crossfile-alias-scalar-field-off-a-temporary -->
⭐ **THE HEADLINE.** `n` is `int(0 to 1000)`, declared in the sibling file that declares `Gate`. A
scalar field is COPIED, not borrowed, so reading it off a temporary is legal — and the same program
in one file (below) runs.
```maxon
// --- file: gate.maxon
typealias Num = int(0 to 1000)

type Gate
	var n as Num

	static function make(v Num) returns Gate
		return Gate{n: v}
	end 'make'

	static function twice(v Num) returns Gate
		return Gate.make(try v + v otherwise panic("out of range"))
	end 'twice'
end 'Gate'

// --- file: main.maxon
function main() returns ExitCode
	return try Gate.twice(21).n as ExitCode otherwise panic("Gate.twice(21).n is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: same-file-alias-scalar-field-off-a-temporary -->
⚠ **CONTROL (b).** The identical program in ONE file. It is what localises a defect to the file
boundary rather than to the alias or to the temporary.
```maxon
typealias Num = int(0 to 1000)

type Gate
	export var n as Num

	static function make(v Num) returns Gate
		return Gate{n: v}
	end 'make'

	static function twice(v Num) returns Gate
		return Gate.make(try v + v otherwise panic("out of range"))
	end 'twice'
end 'Gate'

function main() returns ExitCode
	return try Gate.twice(21).n as ExitCode otherwise panic("Gate.twice(21).n is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-builtin-typed-field-off-a-temporary -->
⚠ **CONTROL (c).** The same cross-file shape with the field typed by the BUILTIN name `ExitCode`
instead of an alias. A builtin carries its own type tag and never needs a name resolved, so it was
never affected — which is what proves the alias RESOLUTION is the part that broke.
```maxon
// --- file: gate.maxon
type Gate
	var n as ExitCode

	static function make(v ExitCode) returns Gate
		return Gate{n: v}
	end 'make'
end 'Gate'

// --- file: main.maxon
function main() returns ExitCode
	return Gate.make(42).n
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-alias-scalar-field-off-a-bound-name -->
⚠ **CONTROL (d).** The same cross-file alias field read off a BOUND NAME. A name's box outlives the
statement, so the guard never asks the classifier at all — which is what proves the temporary is the
half that makes the misclassification visible, not the half that is wrong.
```maxon
// --- file: gate.maxon
typealias Num = int(0 to 1000)

type Gate
	var n as Num

	static function make(v Num) returns Gate
		return Gate{n: v}
	end 'make'

	static function twice(v Num) returns Gate
		return Gate.make(try v + v otherwise panic("out of range"))
	end 'twice'
end 'Gate'

// --- file: main.maxon
function main() returns ExitCode
	let g = Gate.twice(21)
	return try g.n as ExitCode otherwise panic("g.n is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-alias-scalar-field-off-a-temporary-with-shifted-interner-ids -->
⭐ **THE ANSWER MAY NOT DEPEND ON INTERNING ORDER.** The same program as the headline, with three
unrelated aliases declared ahead of the read so the reading file's own name table hands `Num` a
different id. Under the defect this one COMPILED while the headline did not — the classification
followed the id, not the type. Both must run.
```maxon
// --- file: gate.maxon
typealias Num = int(0 to 1000)

type Gate
	var n as Num

	static function make(v Num) returns Gate
		return Gate{n: v}
	end 'make'

	static function twice(v Num) returns Gate
		return Gate.make(try v + v otherwise panic("out of range"))
	end 'twice'
end 'Gate'

// --- file: main.maxon
public typealias P1 = int(0 to 5)

public typealias P2 = int(0 to 5)

public typealias P3 = int(0 to 5)

public function pad(a P1, _ P2, _ P3) returns P1
	return a
end 'pad'

function main() returns ExitCode
	return try Gate.twice(21).n as ExitCode otherwise panic("Gate.twice(21).n is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-payload-free-enum-field-off-a-temporary -->
A payload-free `enum` field is a SCALAR — its value IS its i64 tag, it owns no heap, and the drop
cascade skips it. Declared in a sibling file it classifies exactly as the same program in one file
(below) does.
```maxon
// --- file: color.maxon
public enum Color
	red
	green
end 'Color'

type Gate
	var c as Color

	static function make() returns Gate
		return Gate{c: Color.green}
	end 'make'
end 'Gate'

// --- file: main.maxon
function main() returns ExitCode
	let c = Gate.make().c
	match c 'which'
		red then return 1
		green then return 42
	end 'which'
end 'main'
```
```exitcode
42
```

<!-- test: same-file-payload-free-enum-field-off-a-temporary -->
⚠ The enum control, in ONE file.
```maxon
enum Color
	red
	green
end 'Color'

type Gate
	export var c as Color

	static function make() returns Gate
		return Gate{c: Color.green}
	end 'make'
end 'Gate'

function main() returns ExitCode
	let c = Gate.make().c
	match c 'which'
		red then return 1
		green then return 42
	end 'which'
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-alias-scalar-field-three-files-deep -->
The alias, the struct and the read in THREE different files. The name still crosses by NAME, so the
answer is the same one the headline gives.
```maxon
// --- file: num.maxon
typealias Num = int(0 to 1000)

function double(v Num) returns Num
	return try v + v otherwise panic("out of range")
end 'double'

// --- file: gate.maxon
type Gate
	var n as Num

	static function twice(v Num) returns Gate
		return Gate{n: double(v)}
	end 'twice'
end 'Gate'

// --- file: main.maxon
function main() returns ExitCode
	return try Gate.twice(21).n as ExitCode otherwise panic("Gate.twice(21).n is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: error.crossfile-same-alias-name-declared-in-two-files -->
Two unmarked `typealias`es of one name coexist in two directories, so two files may each declare
`Num`. `Gate.n` is typed by the STRUCT's own file's `Num`, and an exported field cannot be typed by an
unmarked alias, so the field is refused where it is declared.
```maxon
// --- file: gate/gate.maxon
typealias Num = int(0 to 1000)

export type Gate
	export var n as Num

	export static function twice(v ExitCode) returns Gate
		return Gate{n: (v + v) as Num}
	end 'twice'
end 'Gate'

// --- file: main.maxon
typealias Num = int(0 to 100)

function half(v Num) returns Num
	return v / 2
end 'half'

function main() returns ExitCode
	return try gate.Gate.twice(21).n as ExitCode otherwise panic("gate.Gate.twice(21).n is not an exit code")
end 'main'
```
```maxoncstderr
error E3167: gate/<fragment>:6:18: exported field 'gate.Gate.n' names unexported typealias 'Num' in its type
```

<!-- test: crossfile-float-alias-field-off-a-temporary -->
A ranged FLOAT alias field. It is the second `named` kind whose VALUE is a scalar, and the raw
layout column the classifier reads still holds the bare name — so it travels the same cascade the
int alias does and must reach the same `false`.
```maxon
// --- file: scale.maxon
typealias Weight = float(0.0 to 1000.0)

type Scale
	var w as Weight

	static function make() returns Scale
		return Scale{w: 42.0}
	end 'make'
end 'Scale'

// --- file: main.maxon
function main() returns ExitCode
	return try trunc(Scale.make().w) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-function-alias-field-off-a-temporary -->
A FUNCTION-typed field is a code pointer — an i64 stored inline that owns no heap, so the cascade
skips it and the read copies it. Declared in a sibling file it is the same scalar.
```maxon
// --- file: holder.maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function inc(v Integer) returns Integer
	return try v + 1 otherwise panic("out of range")
end 'inc'

type Holder
	var op as UnaryOp

	static function make() returns Holder
		return Holder{op: inc}
	end 'make'
end 'Holder'

// --- file: main.maxon
function main() returns ExitCode
	let f = Holder.make().op
	return try f(41) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-string-field-read-out-of-a-temporary -->
⭐ **THE CLASSIFIER MUST STILL SAY MANAGED.** A `String` field declared in a sibling file, read off a
call result: the box is held to the scope's exit because the field is managed, so the read is of live
text. Classified SCALAR the box would die at the statement's end and `byteLength()` would read freed
memory — which is what a fix that reached the DOOR rather than the classifier would produce.
```maxon
// --- file: box.maxon
type Box
	var name as String

	static function make(n String) returns Box
		return Box{name: n.clone()}
	end 'make'
end 'Box'

// --- file: main.maxon
function main() returns ExitCode
	let s = Box.make("hello").name.clone()
	return try s.byteLength() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: crossfile-struct-field-read-out-of-a-temporary -->
⭐ **THE CLASSIFIER MUST STILL SAY MANAGED**, for the shape that returns the freed-memory fill byte
`0x3F3F3F3F` as the program's answer when the box is not held.
```maxon
// --- file: inner.maxon
typealias Wide = int(i64.min to i64.max)

type Inner
	var v as Wide

	static function make(v Wide) returns Inner
		return Inner{v: v}
	end 'make'

	function get() returns Wide
		return self.v
	end 'get'
end 'Inner'

// --- file: outer.maxon
type Outer
	var inner as Inner

	static function make(i Inner) returns Outer
		return Outer{inner: i.clone()}
	end 'make'
end 'Outer'

// --- file: main.maxon
function main() returns ExitCode
	let i = Outer.make(Inner.make(3)).inner.clone()
	return try i.get() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: crossfile-boxed-union-field-read-out-of-a-temporary -->
⭐⭐ **THE CASE A MISCLASSIFICATION ADMITS ONTO A DEAD BOX, and the reason this is a use-after-free
case and not a false-rejection one.** A payload-bearing `union` field is a managed heap box; classified
SCALAR across files, this program compiles with the box unheld and hangs on it. The four padding
aliases are what land the reading file's `Shape` id on a scalar name in the program-wide table: a
file-local id resolved program-wide classifies correctly at 0–3 padding aliases and flips from 4
upwards. A classification that changes at the fourth unrelated `typealias` is the defect stated as a test.
```maxon
// --- file: shape.maxon
typealias Integer = int(i64.min to i64.max)

type Body
	var mass as Integer

	static function create(mass Integer) returns Body
		return Body{mass: mass}
	end 'create'
end 'Body'

union Shape
	empty
	solid(body Body)
end 'Shape'

type Holder
	var shape as Shape

	static function make() returns Holder
		return Holder{shape: Shape.solid(Body.create(5))}
	end 'make'
end 'Holder'

// --- file: main.maxon
public typealias P1 = int(0 to 5)

public typealias P2 = int(0 to 5)

public typealias P3 = int(0 to 5)

public typealias P4 = int(0 to 5)

public function pad(a P1, _ P2, _ P3, _ P4) returns P1
	return a
end 'pad'

function main() returns ExitCode
	let s = Holder.make().shape.clone()
	match s 'check'
		empty then return 0
		solid(b) then return try b.mass as ExitCode otherwise panic("out of range")
	end 'check'
end 'main'
```
```exitcode
5
```

<!-- test: crossfile-array-field-read-out-of-a-temporary -->
⭐ **THE CLASSIFIER MUST STILL SAY MANAGED** for an `Array` field — a generic-instance alias declared
in a sibling file, whose record and buffer the box owns.
```maxon
// --- file: bag.maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Bag
	var items as IntArray

	static function make() returns Bag
		var xs = IntArray.create(0)
		xs.push(1)
		return Bag{items: xs}
	end 'make'
end 'Bag'

// --- file: main.maxon
function main() returns ExitCode
	let xs = Bag.make().items.clone()
	return try (try xs.get(0) otherwise 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: crossfile-array-element-alias-in-a-third-file -->
⭐ **THE CLASSIFIER MUST STILL SAY MANAGED** when the `Array` instance alias and its ELEMENT alias
are declared in different files again — three files between the element's range and the read.
```maxon
// --- file: elem.maxon
typealias Integer = int(i64.min to i64.max)

function seed() returns Integer
	return 7
end 'seed'

// --- file: bag.maxon
typealias IntArray = Array with Integer

type Bag
	var items as IntArray

	static function make() returns Bag
		var xs = IntArray.create(0)
		xs.push(seed())
		return Bag{items: xs}
	end 'make'
end 'Bag'

// --- file: main.maxon
function main() returns ExitCode
	let xs = Bag.make().items.clone()
	return try (try xs.get(0) otherwise 0) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: crossfile-ranged-alias-union-payload-drop-cascade -->
⭐⭐ **A SECOND PAIRING, ONE DOOR FURTHER IN — and a mispairing here PANICS THE COMPILER on a program
with no error in it.** `Bag` owns a boxed-union field whose payload is typed by a ranged alias.
"Does this union own managed heap?" is asked at two doors: the DROP ROUTING (`managedNameDropCallee`)
and `installUnionDestructors`. A **signatures** layout resolved against **`project.typeNames`** reads
the alias payload MANAGED and demands a `__destruct_Payloaded`, while the correctly-paired **project**
layout reads it SCALAR and synthesizes nothing; two doors answering from those two pairings link
against each other — `bl to unknown function '__destruct_Payloaded'`. In ONE file the two
tables fold in the same order and every id coincides, so it is cross-file only, and it needs no
padding: the divergence is structural, not order-sensitive. Both doors ask
`unionBoxDropCallee(name)`, which answers over the index's own layout and interner.
```maxon
// --- file: bag.maxon
typealias Num = int(0 to 1000)

union Payloaded
	some(v Num)
	none
end 'Payloaded'

type Bag
	var n as Num
	var u as Payloaded

	static function make() returns Bag
		return Bag{n: 42, u: Payloaded.some(3)}
	end 'make'
end 'Bag'

// --- file: main.maxon
function main() returns ExitCode
	return try Bag.make().n as ExitCode otherwise panic("Bag.make().n is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-ranged-alias-union-payload-off-a-bound-name -->
⚠ **CONTROL for the case above, and the proof it is reachable WITHOUT the temporary door at all.**
The same two files read through a BOUND receiver, which the managed-field guard never inspects. A
mispairing panics it identically, so the pairing is the drop routing's and not the guard's — a cure
at the guard alone leaves this case red.
```maxon
// --- file: bag.maxon
typealias Num = int(0 to 1000)

union Payloaded
	some(v Num)
	none
end 'Payloaded'

type Bag
	var n as Num
	var u as Payloaded

	static function make() returns Bag
		return Bag{n: 42, u: Payloaded.some(3)}
	end 'make'
end 'Bag'

// --- file: main.maxon
function main() returns ExitCode
	let b = Bag.make()
	return try b.n as ExitCode otherwise panic("b.n is not an exit code")
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-genuinely-managed-union-payload-drop-cascade -->
⚠ **CONTROL (e).** The same shape with a payload that is GENUINELY managed — a `String`. This one
always worked, because a `string` payload carries its own tag and never needs a name resolved
against any interner. It is what localises the defect above to the NAME RESOLUTION rather than to
unions, to cross-file layouts, or to the drop cascade itself.
```maxon
// --- file: bag.maxon
public union Payloaded
	some(v String)
	none
end 'Payloaded'

type Bag
	var n as Integer
	var u as Payloaded

	static function make() returns Bag
		return Bag{n: 42, u: Payloaded.some("x")}
	end 'make'
end 'Bag'

typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
function main() returns ExitCode
	let b = Bag.make()
	return try b.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: crossfile-generic-instance-scalar-field-off-a-temporary -->
⭐ **THE GUARD'S OTHER ARM.** The refusal reads `genericInstanceFieldIsManaged` when the receiver is
a generic INSTANCE and `structFieldIsManaged` when it is a plain struct; only the struct arm is
exercised above. A `Holder with Integer`'s `item` is a trivial scalar, so it is COPIED and the read
off a temporary is legal — cross-file, where the alias naming the instance lives in the reading file
and the generic type in the other.
```maxon
// --- file: holder.maxon
type Holder uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Holder'

// --- file: main.maxon
typealias Integer = int(0 to u32.max)

typealias IntHolder = Holder with Integer

function main() returns ExitCode
	return try IntHolder.create(7).item as ExitCode otherwise panic("IntHolder.create(7).item is not an exit code")
end 'main'
```
```exitcode
7
```

<!-- test: crossfile-generic-instance-managed-field-off-a-temporary -->
⭐ **THE CLASSIFIER'S OTHER ARM.** `Holder with String`'s `item` is a managed heap pointer the box
frees at drop, so the box is held exactly as the struct arm's is. The instance arm does not depend
on the interning order: its answer is the same at 0–7 padding aliases in the reading file.
```maxon
// --- file: holder.maxon
type Holder uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Holder'

// --- file: main.maxon
typealias StrHolder = Holder with String

function main() returns ExitCode
	let s = StrHolder.create("hello").item.clone()
	print(s)
	return 0
end 'main'
```
```stdout
hello
```
