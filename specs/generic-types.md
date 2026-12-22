---
feature: generic-types
status: experimental
keywords: [type, uses, with, generic, typealias, Self]
category: type-system
---

# Generic Types

## Documentation

A `type` (or `interface`) may declare TYPE PARAMETERS with a `uses` clause, and be
INSTANTIATED with concrete type arguments through a `with` clause on a `typealias`.

### Declaring a generic type

`uses` names one or more type parameters (comma-separated, no parentheses). A parameter
is a type usable anywhere a type is: a field's type, a parameter's type, a return
type. The body is checked once, against the bounds of its `where` clauses, so what a body may do
with a value of a parameter is what its bounds give: a copy takes `where T implements Copyable`
and `.clone()`.

```text
type Box uses T
	export var value as T

	export static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	export function get() returns T where T implements Copyable
		return self.value.clone()
	end 'get'
end 'Box'
```

A multi-parameter type names each parameter, in order:

```text
type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'
```

### Instantiating a generic type

A `typealias` binds a name to a `Base with Args` instantiation. A single argument needs no
parentheses; two or more are a parenthesized, comma-separated list. The alias name is then a
static-call base for the base type's methods, and a generic type is named with its type
arguments wherever it is written (`E2056` otherwise):

```text
typealias IntBox = Box with Integer
typealias IntPair = Pair with (Integer, Integer)

let b = IntBox.create(42)
let v = b.get()
```

### Type arguments: trivial and managed

A **trivial** type argument, a scalar (`int`/`bool`/`float`/`ExitCode`, a ranged alias) or a
record whose fields are all trivial, owns no heap: `PointBox.create(p)` copies `p` and leaves
`p` usable. A **managed** type argument, a `String`, a record with a managed field, a boxed
union, or a nested instance that owns managed heap, is owned by the box, which drops it exactly
once. So a returned or escaping managed instance carries valid content, and there is no leak or
double free. A non-generic base, or the wrong number of arguments, is rejected.

## Tests

## Tests

<!-- test: a-generic-instance-of-a-file-private-alias-in-another-files-type -->
A generic type declared in one directory, instantiated in another file with a type argument only that
file can name: the argument resolves from the instantiating file, so the program compiles and runs.
```maxon
// --- file: lib/box.maxon
export type Box uses T
	export var value as T

	export static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	export function get() returns T where T implements Copyable
		return self.value.clone()
	end 'get'
end 'Box'
// --- file: main.maxon
typealias Small = int(0 to 100)

typealias SmallBox = lib.Box with Small

function main() returns ExitCode
	let b = SmallBox.create(7 as Small)
	return b.get() as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: generic-create-get -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function get() returns T where T implements Copyable
		return self.value.clone()
	end 'get'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.create(42)
	let v = b.get()
	if v == 42 'chk'
		return 0
	end 'chk'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: generic-field-read -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.create(7)
	if b.value == 7 'chk'
		return 0
	end 'chk'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: generic-field-write -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	var b = IntBox.create(7)
	b.value = 99
	if b.value == 99 'chk'
		return 0
	end 'chk'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: generic-multi-param -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair uses A, B
	export var first as A
	export var second as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: a.clone(), second: b.clone()}
	end 'create'

	function firstVal() returns A where A implements Copyable
		return self.first.clone()
	end 'firstVal'

	function secondVal() returns B where B implements Copyable
		return self.second.clone()
	end 'secondVal'
end 'Pair'

typealias IntPair = Pair with (Integer, Integer)

function main() returns ExitCode
	let p = IntPair.create(3, b: 4)
	if p.firstVal() == 3 'c1'
		if p.secondVal() == 4 'c2'
			return 0
		end 'c2'
	end 'c1'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: generic-trivial-struct-arg -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'

	function getX() returns Integer
		return self.x
	end 'getX'
end 'Point'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let p = Point.create(7)
	let pb = PointBox.create(p)
	print("{pb.value.x}")
	return try p.getX() - 7 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
7

```

<!-- test: error.non-generic-with -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Plain
	export var x as Integer
end 'Plain'

typealias Bad = Plain with Integer

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2055: specs/generic-types/error.non-generic-with.maxon:8:17: Type 'Plain' has no associated types
```

<!-- test: error.wrong-arity -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

typealias Bad = Pair with Integer

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/generic-types/error.wrong-arity.maxon:9:17: 'Pair' declares 2 type parameter(s) and is given 1: write 'Pair with (A, B)'
```

<!-- test: a-type-with-more-than-sixty-four-type-arguments-keeps-each-argument -->
An instance may be written with more than 64 type arguments: `Widest` has 65, a `String` at the first position, an `Integer` at the middle one and an `Array with String` at the last, and each keeps its own type. The value is built, cloned and read through all three fields, so the last argument is the one it was written as.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Names = Array with String

type Widest uses P0, P1, P2, P3, P4, P5, P6, P7, P8, P9, P10, P11, P12, P13, P14, P15, P16, P17, P18, P19, P20, P21, P22, P23, P24, P25, P26, P27, P28, P29, P30, P31, P32, P33, P34, P35, P36, P37, P38, P39, P40, P41, P42, P43, P44, P45, P46, P47, P48, P49, P50, P51, P52, P53, P54, P55, P56, P57, P58, P59, P60, P61, P62, P63, P64
	export let first as P0
	export let middle as P32
	export let last as P64

	static function create(consumes first P0, consumes middle P32, consumes last P64) returns Self
		return Self{first: first, middle: middle, last: last}
	end 'create'
end 'Widest'

typealias Wide = Widest with (String, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Integer, Names)

function main() returns ExitCode
	var names = Names.create(0)
	names.push("tail")
	names.push("more")
	let w = Wide.create("head", middle: 32, last: names)
	let c = w.clone()
	print("{w.first} {w.middle} {w.last.count()} {try w.last.get(1) otherwise "x"}\n")
	print("{c.first} {c.middle} {c.last.count()}\n")
	return 0
end 'main'
```
```stdout
head 32 2 more
head 32 2
```
```exitcode
0
```

<!-- test: managed-string-arg -->
```maxon
type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	let s = "{42}"
	let b = StrBox.create(s)
	print("{b.value}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: managed-struct-field-arg -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Holder
	export var label as String
	export var n as Integer

	static function create(l String, n Integer) returns Self
		return Self{label: l.clone(), n: n}
	end 'create'
end 'Holder'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias HolderBox = Box with Holder

function main() returns ExitCode
	let h = Holder.create("{9}", n: 3)
	let b = HolderBox.create(h)
	print("{b.value.label}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9

```

<!-- test: generic-nested-trivial -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function get() returns T where T implements Copyable
		return self.value.clone()
	end 'get'
end 'Box'

typealias IntBox = Box with Integer

typealias BoxBox = Box with (Box with Integer)

function main() returns ExitCode
	let inner = IntBox.create(5)
	let outer = BoxBox.create(inner)
	print("{outer.value.value}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5

```

<!-- test: managed-string-arg-loop -->
```maxon
type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	var i = 0 as Count
	var total = 0 as BytePos
	while i < 100 'loop'
		let b = StrBox.create("{i}")
		total = try total + b.value.byteLength() otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return 0 if total == 190 else 1
end 'main'
```
```exitcode
0
```

<!-- test: managed-string-arg-moved-not-double-freed -->
```maxon
type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	let s = "{42}"
	let a = StrBox.create(s)
	let b = a
	print("{b.value}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42

```

<!-- test: managed-instance-escape-owns-content -->
```maxon
type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function make() returns StrBox
	let s = "{7}"
	return StrBox.create(s)
end 'make'

function main() returns ExitCode
	let b = make()
	let sv = b.value
	return try sv.byteLength() - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: nested-managed-cascade -->
```maxon
type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias StrBox = Box with String

typealias BoxBox = Box with (Box with String)

function main() returns ExitCode
	var i = 0 as Count
	var total = 0 as BytePos
	while i < 50 'loop'
		let inner = StrBox.create("{i}")
		let outer = BoxBox.create(inner)
		total = try total + outer.value.value.byteLength() otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return 0 if total == 90 else 1
end 'main'
```
```exitcode
0
```

<!-- test: generic-string-member-via-generic -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Tagged uses T
	export var value as T
	export var tag as String

	static function create(v T, tag String) returns Self where T implements Copyable
		return Self{value: v.clone(), tag: tag.clone()}
	end 'create'
end 'Tagged'

typealias IntTagged = Tagged with Integer

function main() returns ExitCode
	let t = IntTagged.create(5, tag: "{3}")
	print("{t.value}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5

```

<!-- test: generic-double-store-managed -->
Two fields of one record built from one managed `T` argument each hold a reference of their own, as two fields built
from one `String` parameter do.
```maxon
type DPair uses T
	export var a as T
	export var b as T

	static function create(v T) returns Self where T implements Copyable
		return Self{a: v.clone(), b: v.clone()}
	end 'create'
end 'DPair'

typealias StrDPair = DPair with String

function main() returns ExitCode
	let p = StrDPair.create("{7}")
	print("{p.a}{p.b}\n")
	return 0
end 'main'
```
```stdout
77
```
```exitcode
0
```

<!-- test: scalar-double-store -->
```maxon
typealias Integer = int(i64.min to i64.max)

type IntPair
	export var a as Integer
	export var b as Integer

	static function create(n Integer) returns Self
		return Self{a: n, b: n}
	end 'create'
end 'IntPair'

function main() returns ExitCode
	let p = IntPair.create(7)
	return try p.a - 7 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: opaque-field-reassign-trivial-instantiation-inert -->
Reassigning a bare `T` field inside a generic method body is inert when every instantiation is trivial (`Box with SmallInt`): the value owns no heap, so the write is a plain store with no drop, on every target.
```maxon
type Box uses Element
	export var saved as Element

	static function create(first Element) returns Self where Element implements Copyable
		return Self{saved: first.clone()}
	end 'create'

	function replace(mutates self, next Element) where Element implements Copyable
		self.saved = next.clone()
	end 'replace'
end 'Box'

typealias SmallInt = int(0 to 100)

typealias IntBox = Box with SmallInt

function main() returns ExitCode
	var b = IntBox.create(7)
	b.replace(9)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: reassign-managed-opaque-field-in-generic-method -->
Reassigning a bare `T` field inside a generic method body (`self.saved = next`) works when an instantiation makes it managed (`Box with String`): the field's old value is dropped, and the new value moves in. The old `"alpha"` is freed exactly once, and the program leaks nothing.
```maxon
type Box uses Element
	export var saved as Element

	static function create(first Element) returns Self where Element implements Copyable
		return Self{saved: first.clone()}
	end 'create'

	function replace(mutates self, next Element) where Element implements Copyable
		self.saved = next.clone()
	end 'replace'
end 'Box'

typealias StringBox = Box with String

function main() returns ExitCode
	var b = StringBox.create("alpha")
	b.replace("beta")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: reassign-managed-opaque-field-concrete-instance -->
The same reassignment on a concrete instance (`b.saved = "beta"` where `b` is `Box with String`) works too: the field is the instance's `String`, so the old one is dropped and the new one moves in. The program leaks nothing.
```maxon
type Box uses Element
	export var saved as Element

	static function create(first Element) returns Self where Element implements Copyable
		return Self{saved: first.clone()}
	end 'create'
end 'Box'

typealias StringBox = Box with String

function main() returns ExitCode
	var b = StringBox.create("alpha")
	b.saved = "beta"
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: reassign-opaque-managed-field-in-loop -->
Reassigning a managed `T` field repeatedly (a loop of `b.replace(...)`) drops each previous value before storing the next: every iteration frees the old `String` exactly once and stores a fresh one, and the final value drops when the container's scope ends. The program leaks nothing.
```maxon
type Box uses Element
	export var saved as Element

	static function create(first Element) returns Self where Element implements Copyable
		return Self{saved: first.clone()}
	end 'create'

	function replace(mutates self, next Element) where Element implements Copyable
		self.saved = next.clone()
	end 'replace'
end 'Box'

typealias StringBox = Box with String

function main() returns ExitCode
	var b = StringBox.create("start")
	var i = 0 as Count
	while i < 3 'loop'
		b.replace("iter")
		i = i + 1
	end 'loop'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: reassign-opaque-field-struct-element -->
The `T` need not be a `String`: a `Box with Holder` whose `Holder` owns a `String` field drops the old record, freeing the `Holder`'s `String`, then moves the new record in. Both the reassignment inside the generic method (`self.saved = next`) and the container's own drop at its scope's end free each `Holder` exactly once. The program leaks nothing.
```maxon
type Holder
	export var text as String

	static function create(t String) returns Self
		return Self{text: t.clone()}
	end 'create'
end 'Holder'

type Box uses Element
	export var saved as Element

	static function create(first Element) returns Self where Element implements Copyable
		return Self{saved: first.clone()}
	end 'create'

	function replace(mutates self, next Element) where Element implements Copyable
		self.saved = next.clone()
	end 'replace'
end 'Box'

typealias HolderBox = Box with Holder

function main() returns ExitCode
	var b = HolderBox.create(Holder.create("alpha"))
	b.replace(Holder.create("beta"))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: reassign-managed-opaque-field-reached-through-a-declaration-view -->
No `with` in the program names `Box with String`: `Box` is instantiated only as `Outer`'s `Box with T`, and `Outer with String` is what makes that a `Box with String`. The generic `replace` still drops the old `String`, because an instance written over another type's parameter stands for every instantiation of that parameter. The program leaks nothing.
```maxon
type Box uses Element
	export var saved as Element

	static function create(first Element) returns Self where Element implements Copyable
		return Self{saved: first.clone()}
	end 'create'

	function replace(mutates self, next Element) where Element implements Copyable
		self.saved = next.clone()
	end 'replace'
end 'Box'

type Outer uses T
	typealias Inner = Box with T
	export var inner as Inner

	static function create(first T) returns Self where T implements Copyable
		return Self{inner: Inner.create(first)}
	end 'create'
end 'Outer'

typealias OuterStr = Outer with String

function main() returns ExitCode
	var o = OuterStr.create("alpha")
	o.inner.replace("beta")
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: reassign-managed-opaque-fields-around-an-odd-ring-of-flipped-declaration-views -->
Three generics name each other in a ring at `(B, A)`, and the ring closes after an odd number of flips, so `main`'s one `with (String, Tally)` makes every parameter of every member a `String`. Each generic `replace` drops the old `String` of both fields. The program leaks nothing.
```maxon
typealias Tally = int(0 to 1000)

function label(tag String, n Tally) returns String
	return "{tag}-{n}"
end 'label'

type OddRingA uses A, B
	typealias Next = OddRingB with (B, A)
	var first as A
	var second as B

	static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'

	function replace(mutates self, a A, b B) where A implements Copyable, B implements Copyable
		self.first = a.clone()
		self.second = b.clone()
	end 'replace'

	function turn() returns Next where B implements Copyable, A implements Copyable
		return Next.create(self.second, second: self.first)
	end 'turn'
end 'OddRingA'

type OddRingB uses A, B
	typealias Next = OddRingC with (B, A)
	var first as A
	var second as B

	static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'

	function replace(mutates self, a A, b B) where A implements Copyable, B implements Copyable
		self.first = a.clone()
		self.second = b.clone()
	end 'replace'

	function turn() returns Next where B implements Copyable, A implements Copyable
		return Next.create(self.second, second: self.first)
	end 'turn'
end 'OddRingB'

type OddRingC uses A, B
	typealias Next = OddRingA with (B, A)
	var first as A
	var second as B

	static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'

	function replace(mutates self, a A, b B) where A implements Copyable, B implements Copyable
		self.first = a.clone()
		self.second = b.clone()
	end 'replace'

	function turn() returns Next where B implements Copyable, A implements Copyable
		return Next.create(self.second, second: self.first)
	end 'turn'
end 'OddRingC'

typealias OddStart = OddRingA with (String, Tally)

function main() returns ExitCode
	var a = OddStart.create(label("a", n: 1), second: 1)
	a.replace(label("a", n: 2), b: 2)
	var b = a.turn()
	b.replace(3, b: label("b", n: 3))
	var c = b.turn()
	c.replace(label("c", n: 4), b: 4)
	var d = c.turn()
	d.replace(5, b: label("d", n: 5))
	var e = d.turn()
	e.replace(label("e", n: 6), b: 6)
	var f = e.turn()
	f.replace(7, b: label("f", n: 7))
	print("{a.first} {a.second} {b.first} {b.second} {c.first} {c.second}\n")
	print("{d.first} {d.second} {e.first} {e.second} {f.first} {f.second}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a-2 2 3 b-3 c-4 4
5 d-5 e-6 6 7 f-7
```

<!-- test: reassign-scalar-opaque-fields-around-an-odd-ring-of-flipped-declaration-views -->
The same odd ring entered only at `(Tally, Tally)`: no parameter of any member receives a managed type, so each `replace` stores the new integers and drops nothing.
```maxon
typealias Tally = int(0 to 1000)

type ScalarRingA uses A, B
	typealias Next = ScalarRingB with (B, A)
	var first as A
	var second as B

	static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'

	function replace(mutates self, a A, b B) where A implements Copyable, B implements Copyable
		self.first = a.clone()
		self.second = b.clone()
	end 'replace'

	function turn() returns Next where B implements Copyable, A implements Copyable
		return Next.create(self.second, second: self.first)
	end 'turn'
end 'ScalarRingA'

type ScalarRingB uses A, B
	typealias Next = ScalarRingC with (B, A)
	var first as A
	var second as B

	static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'

	function replace(mutates self, a A, b B) where A implements Copyable, B implements Copyable
		self.first = a.clone()
		self.second = b.clone()
	end 'replace'

	function turn() returns Next where B implements Copyable, A implements Copyable
		return Next.create(self.second, second: self.first)
	end 'turn'
end 'ScalarRingB'

type ScalarRingC uses A, B
	typealias Next = ScalarRingA with (B, A)
	var first as A
	var second as B

	static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'

	function replace(mutates self, a A, b B) where A implements Copyable, B implements Copyable
		self.first = a.clone()
		self.second = b.clone()
	end 'replace'

	function turn() returns Next where B implements Copyable, A implements Copyable
		return Next.create(self.second, second: self.first)
	end 'turn'
end 'ScalarRingC'

typealias ScalarStart = ScalarRingA with (Tally, Tally)

function main() returns ExitCode
	var a = ScalarStart.create(1, second: 2)
	a.replace(10, b: 20)
	var b = a.turn()
	b.replace(30, b: 40)
	var c = b.turn()
	c.replace(50, b: 60)
	var d = c.turn()
	d.replace(70, b: 80)
	print("{a.first} {a.second} {b.first} {b.second} {c.first} {c.second} {d.first} {d.second}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10 20 30 40 50 60 70 80
```

<!-- test: reassign-opaque-fields-around-an-even-ring-of-flipped-declaration-views -->
Two generics name each other at `(B, A)`, so the ring closes after an even number of flips and its parameters split into two cycles: `EvenRingA`'s `A` with `EvenRingB`'s `B`, which `main`'s `with (String, Tally)` makes a `String`, and `EvenRingA`'s `B` with `EvenRingB`'s `A`, which only ever hold a `Tally`. Each `replace` drops the old `String` field and stores the integer one without a drop. The program leaks nothing.
```maxon
typealias Tally = int(0 to 1000)

function evenLabel(tag String, n Tally) returns String
	return "{tag}-{n}"
end 'evenLabel'

type EvenRingA uses A, B
	typealias Next = EvenRingB with (B, A)
	var first as A
	var second as B

	static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'

	function replace(mutates self, a A, b B) where A implements Copyable, B implements Copyable
		self.first = a.clone()
		self.second = b.clone()
	end 'replace'

	function turn() returns Next where B implements Copyable, A implements Copyable
		return Next.create(self.second, second: self.first)
	end 'turn'
end 'EvenRingA'

type EvenRingB uses A, B
	typealias Next = EvenRingA with (B, A)
	var first as A
	var second as B

	static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'

	function replace(mutates self, a A, b B) where A implements Copyable, B implements Copyable
		self.first = a.clone()
		self.second = b.clone()
	end 'replace'

	function turn() returns Next where B implements Copyable, A implements Copyable
		return Next.create(self.second, second: self.first)
	end 'turn'
end 'EvenRingB'

typealias EvenStart = EvenRingA with (String, Tally)

function main() returns ExitCode
	var a = EvenStart.create(evenLabel("a", n: 1), second: 1)
	a.replace(evenLabel("a", n: 2), b: 2)
	var b = a.turn()
	b.replace(3, b: evenLabel("b", n: 3))
	var c = b.turn()
	c.replace(evenLabel("c", n: 4), b: 4)
	print("{a.first} {a.second} {b.first} {b.second} {c.first} {c.second}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a-2 2 3 b-3 c-4 4
```

<!-- test: reassign-opaque-field-whose-parameter-closes-on-a-cut-outer-first-alias-last -->
`Outer`'s `P` has two rows, `Outer with Q` written inside `Inner` and `Outer with String` named by the program, and `Inner`'s `Q` has one, `Inner with P` written inside `Outer`. So `Q` reaches `String` only back through `P`, and `Inner`'s `replace` still drops the old `String` it holds. The program leaks nothing.
```maxon
typealias Tally = int(0 to 1000)

function cutLabel(tag String, n Tally) returns String
	return "{tag}-{n}"
end 'cutLabel'

type CutOuterA uses P
	typealias Down = CutInnerA with P
	var last as P
	var below as Down

	static function create(item P, spare P) returns Self where P implements Copyable
		return Self{last: spare.clone(), below: Down.create(item)}
	end 'create'

	function push(mutates self, next P, spare P) where P implements Copyable
		self.last = spare.clone()
		self.below.replace(next)
	end 'push'
end 'CutOuterA'

type CutInnerA uses Q
	typealias Up = CutOuterA with Q
	var held as Q

	static function create(item Q) returns Self where Q implements Copyable
		return Self{held: item.clone()}
	end 'create'

	function replace(mutates self, next Q) where Q implements Copyable
		self.held = next.clone()
	end 'replace'

	function lift(spare Q) returns Up where Q implements Copyable
		return Up.create(self.held, spare: spare)
	end 'lift'
end 'CutInnerA'

typealias CutStrA = CutOuterA with String

function main() returns ExitCode
	var o = CutStrA.create(cutLabel("a", n: 1), spare: cutLabel("s", n: 1))
	o.push(cutLabel("a", n: 2), spare: cutLabel("s", n: 2))
	var up = o.below.lift(cutLabel("s", n: 3))
	up.push(cutLabel("a", n: 3), spare: cutLabel("s", n: 4))
	up.below.replace(cutLabel("a", n: 4))
	print("{o.last} {o.below.held} {up.last} {up.below.held}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s-2 a-2 s-4 a-4
```

<!-- test: reassign-opaque-field-whose-parameter-closes-on-a-cut-inner-first-alias-last -->
The same program with `Inner` declared before `Outer`.
```maxon
typealias Tally = int(0 to 1000)

function cutLabel(tag String, n Tally) returns String
	return "{tag}-{n}"
end 'cutLabel'

type CutInnerB uses Q
	typealias Up = CutOuterB with Q
	var held as Q

	static function create(item Q) returns Self where Q implements Copyable
		return Self{held: item.clone()}
	end 'create'

	function replace(mutates self, next Q) where Q implements Copyable
		self.held = next.clone()
	end 'replace'

	function lift(spare Q) returns Up where Q implements Copyable
		return Up.create(self.held, spare: spare)
	end 'lift'
end 'CutInnerB'

type CutOuterB uses P
	typealias Down = CutInnerB with P
	var last as P
	var below as Down

	static function create(item P, spare P) returns Self where P implements Copyable
		return Self{last: spare.clone(), below: Down.create(item)}
	end 'create'

	function push(mutates self, next P, spare P) where P implements Copyable
		self.last = spare.clone()
		self.below.replace(next)
	end 'push'
end 'CutOuterB'

typealias CutStrB = CutOuterB with String

function main() returns ExitCode
	var o = CutStrB.create(cutLabel("a", n: 1), spare: cutLabel("s", n: 1))
	o.push(cutLabel("a", n: 2), spare: cutLabel("s", n: 2))
	var up = o.below.lift(cutLabel("s", n: 3))
	up.push(cutLabel("a", n: 3), spare: cutLabel("s", n: 4))
	up.below.replace(cutLabel("a", n: 4))
	print("{o.last} {o.below.held} {up.last} {up.below.held}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s-2 a-2 s-4 a-4
```

<!-- test: reassign-opaque-field-whose-parameter-closes-on-a-cut-alias-first-outer-first -->
The same program with `Outer with String` named before either generic, so `P`'s concrete row comes before its
row through `Inner`.
```maxon
typealias Tally = int(0 to 1000)

typealias CutStrC = CutOuterC with String

function cutLabel(tag String, n Tally) returns String
	return "{tag}-{n}"
end 'cutLabel'

type CutOuterC uses P
	typealias Down = CutInnerC with P
	var last as P
	var below as Down

	static function create(item P, spare P) returns Self where P implements Copyable
		return Self{last: spare.clone(), below: Down.create(item)}
	end 'create'

	function push(mutates self, next P, spare P) where P implements Copyable
		self.last = spare.clone()
		self.below.replace(next)
	end 'push'
end 'CutOuterC'

type CutInnerC uses Q
	typealias Up = CutOuterC with Q
	var held as Q

	static function create(item Q) returns Self where Q implements Copyable
		return Self{held: item.clone()}
	end 'create'

	function replace(mutates self, next Q) where Q implements Copyable
		self.held = next.clone()
	end 'replace'

	function lift(spare Q) returns Up where Q implements Copyable
		return Up.create(self.held, spare: spare)
	end 'lift'
end 'CutInnerC'

function main() returns ExitCode
	var o = CutStrC.create(cutLabel("a", n: 1), spare: cutLabel("s", n: 1))
	o.push(cutLabel("a", n: 2), spare: cutLabel("s", n: 2))
	var up = o.below.lift(cutLabel("s", n: 3))
	up.push(cutLabel("a", n: 3), spare: cutLabel("s", n: 4))
	up.below.replace(cutLabel("a", n: 4))
	print("{o.last} {o.below.held} {up.last} {up.below.held}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s-2 a-2 s-4 a-4
```

<!-- test: reassign-opaque-field-whose-parameter-closes-on-a-cut-alias-first-inner-first -->
The same program with `Outer with String` named first and `Inner` declared before `Outer`.
```maxon
typealias Tally = int(0 to 1000)

typealias CutStrD = CutOuterD with String

function cutLabel(tag String, n Tally) returns String
	return "{tag}-{n}"
end 'cutLabel'

type CutInnerD uses Q
	typealias Up = CutOuterD with Q
	var held as Q

	static function create(item Q) returns Self where Q implements Copyable
		return Self{held: item.clone()}
	end 'create'

	function replace(mutates self, next Q) where Q implements Copyable
		self.held = next.clone()
	end 'replace'

	function lift(spare Q) returns Up where Q implements Copyable
		return Up.create(self.held, spare: spare)
	end 'lift'
end 'CutInnerD'

type CutOuterD uses P
	typealias Down = CutInnerD with P
	var last as P
	var below as Down

	static function create(item P, spare P) returns Self where P implements Copyable
		return Self{last: spare.clone(), below: Down.create(item)}
	end 'create'

	function push(mutates self, next P, spare P) where P implements Copyable
		self.last = spare.clone()
		self.below.replace(next)
	end 'push'
end 'CutOuterD'

function main() returns ExitCode
	var o = CutStrD.create(cutLabel("a", n: 1), spare: cutLabel("s", n: 1))
	o.push(cutLabel("a", n: 2), spare: cutLabel("s", n: 2))
	var up = o.below.lift(cutLabel("s", n: 3))
	up.push(cutLabel("a", n: 3), spare: cutLabel("s", n: 4))
	up.below.replace(cutLabel("a", n: 4))
	print("{o.last} {o.below.held} {up.last} {up.below.held}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s-2 a-2 s-4 a-4
```

<!-- test: reassign-opaque-field-whose-parameter-closes-on-a-cut-instantiated-by-another-file-generics-first -->
The cut shape with `Outer with String` and `main` in a second file: the generics' file names no instance at `String`, so the drops in its bodies come from the whole program's instantiations.
```maxon
// --- file: a_generics.maxon
type CutOuterE uses P
	typealias Down = CutInnerE with P
	var last as P
	var below as Down

	static function create(item P, spare P) returns Self where P implements Copyable
		return Self{last: spare.clone(), below: Down.create(item)}
	end 'create'

	function push(mutates self, next P, spare P) where P implements Copyable
		self.last = spare.clone()
		self.below.replace(next)
	end 'push'
end 'CutOuterE'

type CutInnerE uses Q
	typealias Up = CutOuterE with Q
	var held as Q

	static function create(item Q) returns Self where Q implements Copyable
		return Self{held: item.clone()}
	end 'create'

	function replace(mutates self, next Q) where Q implements Copyable
		self.held = next.clone()
	end 'replace'

	function lift(spare Q) returns Up where Q implements Copyable
		return Up.create(self.held, spare: spare)
	end 'lift'
end 'CutInnerE'
// --- file: b_use.maxon
typealias Tally = int(0 to 1000)

typealias CutStrE = CutOuterE with String

function cutLabel(tag String, n Tally) returns String
	return "{tag}-{n}"
end 'cutLabel'

function main() returns ExitCode
	var o = CutStrE.create(cutLabel("a", n: 1), spare: cutLabel("s", n: 1))
	o.push(cutLabel("a", n: 2), spare: cutLabel("s", n: 2))
	var up = o.below.lift(cutLabel("s", n: 3))
	up.push(cutLabel("a", n: 3), spare: cutLabel("s", n: 4))
	up.below.replace(cutLabel("a", n: 4))
	print("{o.last} {o.below.held} {up.last} {up.below.held}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s-2 a-2 s-4 a-4
```

<!-- test: reassign-opaque-field-whose-parameter-closes-on-a-cut-instantiated-by-another-file-use-first -->
The same program with the file naming `Outer with String` first: the drops in the generics' bodies are the same whichever file is read first.
```maxon
// --- file: a_use.maxon
typealias Tally = int(0 to 1000)

typealias CutStrF = CutOuterF with String

function cutLabel(tag String, n Tally) returns String
	return "{tag}-{n}"
end 'cutLabel'

function main() returns ExitCode
	var o = CutStrF.create(cutLabel("a", n: 1), spare: cutLabel("s", n: 1))
	o.push(cutLabel("a", n: 2), spare: cutLabel("s", n: 2))
	var up = o.below.lift(cutLabel("s", n: 3))
	up.push(cutLabel("a", n: 3), spare: cutLabel("s", n: 4))
	up.below.replace(cutLabel("a", n: 4))
	print("{o.last} {o.below.held} {up.last} {up.below.held}\n")
	return 0
end 'main'
// --- file: b_generics.maxon
type CutOuterF uses P
	typealias Down = CutInnerF with P
	var last as P
	var below as Down

	static function create(item P, spare P) returns Self where P implements Copyable
		return Self{last: spare.clone(), below: Down.create(item)}
	end 'create'

	function push(mutates self, next P, spare P) where P implements Copyable
		self.last = spare.clone()
		self.below.replace(next)
	end 'push'
end 'CutOuterF'

type CutInnerF uses Q
	typealias Up = CutOuterF with Q
	var held as Q

	static function create(item Q) returns Self where Q implements Copyable
		return Self{held: item.clone()}
	end 'create'

	function replace(mutates self, next Q) where Q implements Copyable
		self.held = next.clone()
	end 'replace'

	function lift(spare Q) returns Up where Q implements Copyable
		return Up.create(self.held, spare: spare)
	end 'lift'
end 'CutInnerF'
```
```exitcode
0
```
```stdout
s-2 a-2 s-4 a-4
```

<!-- test: reassign-opaque-field-whose-parameter-closes-on-a-cut-reached-only-from-a-shared-body -->
`CutOuterW` holds no `CutInnerW`: it names `CutInnerW with P` only inside its `push`, and `CutInnerW` names `CutOuterW with Q` back. So `Q` receives a `String` only through `P`, whose own arguments include `Q` again. `CutOuterW with String` still makes `Q` a `String`, so `replace` drops the `String` it displaces. The program leaks nothing.
```maxon
typealias Tally = int(0 to 1000)

function cutLabel(tag String, n Tally) returns String
	return "{tag}-{n}"
end 'cutLabel'

type CutOuterW uses P
	typealias Down = CutInnerW with P
	var last as P

	static function create(spare P) returns Self where P implements Copyable
		return Self{last: spare.clone()}
	end 'create'

	function push(mutates self, next P, spare P, extra P) returns P where P implements Copyable
		self.last = spare.clone()
		var d = Down.create(next)
		d.replace(extra)
		return d.take()
	end 'push'
end 'CutOuterW'

type CutInnerW uses Q
	typealias Up = CutOuterW with Q
	var held as Q

	static function create(item Q) returns Self where Q implements Copyable
		return Self{held: item.clone()}
	end 'create'

	function replace(mutates self, next Q) where Q implements Copyable
		self.held = next.clone()
	end 'replace'

	function take() returns Q where Q implements Copyable
		return self.held.clone()
	end 'take'

	function lift() returns Up where Q implements Copyable
		return Up.create(self.held)
	end 'lift'
end 'CutInnerW'

typealias CutStrW = CutOuterW with String

function main() returns ExitCode
	var o = CutStrW.create(cutLabel("s", n: 1))
	let got = o.push(cutLabel("a", n: 2), spare: cutLabel("s", n: 2), extra: cutLabel("x", n: 2))
	print("{o.last} {got}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
s-2 x-2
```

<!-- test: error.instance-arg-wrong-instance -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Other
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Other'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

typealias OtherBox = Box with Other

function takes(_ LeafBox) returns ExitCode
	return 0
end 'takes'

function main() returns ExitCode
	return takes(OtherBox.create(Other.make("x")))
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.instance-arg-wrong-instance.maxon:35:9: argument type mismatch for '_': expected 'LeafBox', got 'OtherBox'
```

### A type is named by the `typealias` the author wrote

A diagnostic names a type by the `typealias` the author wrote, and every case in this file that has such a line reads it
back: `expected 'LeafBox'` above, `Cannot return 'OtherBox' …` below. The cases that print `Box with Leaf` are the ones whose
type has no declaration to quote: `typealias LeafBoxBox = Box with (Box with Leaf)` declares `LeafBoxBox`, and the
`Box with Leaf` inside its argument list has no name of its own, so the message spells that instance the way source writes it.

Add `typealias LeafBox = Box with Leaf` to one of these programs and the `expected` side becomes `LeafBox`. A source-form
instance here beside a declaration that names the same type would be a bug; one with no such declaration is the rule working.

<!-- test: error.type-parameter-arg-wrong-instance -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Other
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Other'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias OtherBox = Box with Other

typealias LeafBoxBox = Box with (Box with Leaf)

function main() returns ExitCode
	let bad = LeafBoxBox.create(OtherBox.create(Other.make("x")))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.type-parameter-arg-wrong-instance.maxon:31:23: argument type mismatch for 'v': expected 'Box with Leaf', got 'OtherBox'
```

<!-- test: error.type-parameter-arg-wrong-instance-bound -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Other
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Other'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias OtherBox = Box with Other

typealias LeafBoxBox = Box with (Box with Leaf)

function main() returns ExitCode
	let wrong = OtherBox.create(Other.make("x"))
	let bad = LeafBoxBox.create(wrong)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.type-parameter-arg-wrong-instance-bound.maxon:32:23: argument type mismatch for 'v': expected 'Box with Leaf', got 'OtherBox'
```

<!-- test: error.method-arg-wrong-instance -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Other
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Other'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

typealias OtherBox = Box with Other

type Holder
	export var b as LeafBox

	static function create(b LeafBox) returns Self
		return Self{b: b.clone()}
	end 'create'

	function replace(_ LeafBox) returns ExitCode
		return 0
	end 'replace'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(LeafBox.create(Leaf.make("a")))
	return h.replace(OtherBox.create(Other.make("x")))
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.method-arg-wrong-instance.maxon:44:11: argument type mismatch for '_': expected 'LeafBox', got 'OtherBox'
```

<!-- test: error.return-wrong-instance -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Other
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Other'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

typealias OtherBox = Box with Other

function wrong() returns LeafBox
	return OtherBox.create(Other.make("x"))
end 'wrong'

function main() returns ExitCode
	let v = wrong()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.return-wrong-instance.maxon:31:2: Cannot return 'OtherBox' from function declared to return 'LeafBox'
```

<!-- test: error.reassign-wrong-instance -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Other
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Other'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

typealias OtherBox = Box with Other

function main() returns ExitCode
	var b = LeafBox.create(Leaf.make("a"))
	b = OtherBox.create(Other.make("x"))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.reassign-wrong-instance.maxon:32:2: cannot assign a value of type 'OtherBox' to variable 'b', which holds 'LeafBox'
```

<!-- test: error.struct-field-wrong-instance -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Other
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Other'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

typealias OtherBox = Box with Other

type Holder
	export var b as LeafBox

	static function create(v OtherBox) returns Self
		return Self{b: v}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(OtherBox.create(Other.make("x")))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.struct-field-wrong-instance.maxon:34:15: cannot assign a value of type 'OtherBox' to field 'b' of 'Holder', which holds 'LeafBox'
```

<!-- test: error.plain-struct-into-instance-arg -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

function takes(_ LeafBox) returns ExitCode
	return 0
end 'takes'

function main() returns ExitCode
	return takes(Leaf.make("x"))
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.plain-struct-into-instance-arg.maxon:25:9: argument type mismatch for '_': expected 'LeafBox', got 'Leaf'
```

<!-- test: error.nested-pair-arg-wrong-instance -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

type Pair uses A, B
	export var first as A
	export var second as B

	static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'
end 'Pair'

typealias LeafBox = Box with Leaf

typealias WrongPair = Pair with (Box with Leaf, Leaf)

typealias Deep = Box with (Pair with (Box with Leaf, Box with (Box with Leaf)))

function main() returns ExitCode
	let d = Deep.create(WrongPair.create(LeafBox.create(Leaf.make("q")), second: Leaf.make("r")))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.nested-pair-arg-wrong-instance.maxon:34:15: argument type mismatch for 'v': expected 'Pair with (Box with Leaf, Box with (Box with Leaf))', got 'WrongPair'
```

<!-- test: error.two-aliases-one-instance-are-two-brands -->
Two aliases over one instance are two BRANDS, and a `LeafBoxAgain` does not reach a `LeafBox` parameter
unasked (`nominal-generic-alias.md`); `create` returns `Self`, so its result carries the receiver's brand.
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

typealias LeafBoxAgain = Box with Leaf

function takes(b LeafBox) returns ExitCode
	print("{b.value.s}")
	return 0
end 'takes'

function main() returns ExitCode
	return takes(LeafBoxAgain.create(Leaf.make("a")))
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.two-aliases-one-instance-are-two-brands.maxon:28:9: argument type mismatch for 'b': expected 'LeafBox', got 'LeafBoxAgain'
```

<!-- test: two-aliases-one-instance-agree-through-as -->
The legal twin: the two names denote ONE instance, so `as LeafBox` is a re-brand and nothing else.
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

typealias LeafBoxAgain = Box with Leaf

function takes(b LeafBox) returns ExitCode
	print("{b.value.s}")
	return 0
end 'takes'

function main() returns ExitCode
	return takes(LeafBoxAgain.create(Leaf.make("a")) as LeafBox)
end 'main'
```
```exitcode
0
```
```stdout
a
```

<!-- test: nested-instance-arg-matching-instance-agrees -->
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

typealias LeafBoxBox = Box with (Box with Leaf)

function main() returns ExitCode
	let inner = LeafBox.create(Leaf.make("a"))
	let outer = LeafBoxBox.create(inner)
	print("{outer.value.value.s}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a

```

<!-- test: alias-named-type-argument-agrees -->
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N0 = Box with S0

typealias N1 = Box with N0

function main() returns ExitCode
	let v0 = N0.create(S0.make("x"))
	let v1 = N1.create(v0)
	print("{v1.value.value.s}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
x

```

<!-- test: alias-named-type-argument-forward-declared-agrees -->
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N1 = Box with N0

typealias N0 = Box with S0

function main() returns ExitCode
	let v0 = N0.create(S0.make("x"))
	let v1 = N1.create(v0)
	print("{v1.value.value.s}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
x

```

<!-- test: alias-named-type-argument-cross-file-types-first -->
```maxon
// --- file: a_types.maxon
type S0
	var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N0 = Box with S0
// --- file: b_use.maxon
typealias N1 = Box with N0

function main() returns ExitCode
	let v0 = N0.create(S0.make("x"))
	let v1 = N1.create(v0)
	print("{v1.value.value.s}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
x

```

<!-- test: alias-named-type-argument-cross-file-use-first -->
```maxon
// --- file: a_use.maxon
typealias N1 = Box with N0

function main() returns ExitCode
	let v0 = N0.create(S0.make("x"))
	let v1 = N1.create(v0)
	print("{v1.value.value.s}")
	return 0
end 'main'
// --- file: b_types.maxon
type S0
	var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N0 = Box with S0
```
```exitcode
0
```
```stdout
x

```

<!-- test: both-spellings-agree-at-the-comparison -->
`Box with N0` and `Box with (Box with S0)` are the SAME type spelled two ways. They intern as two
instances with two compiled names, so every site that decides type IDENTITY must canonicalize — and
must agree with every other site. This exercises all four: the type-ARGUMENT read, a call ARGUMENT,
a `var` REASSIGNMENT, and a `return`.
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N0 = Box with S0

typealias ViaAlias = Box with N0

typealias ViaInline = Box with (Box with S0)

function takes(_ ViaAlias) returns ExitCode
	return 0
end 'takes'

function makeIt() returns ViaAlias
	let v0 = N0.create(S0.make("r"))
	let r = ViaInline.create(v0)
	return r
end 'makeIt'

function main() returns ExitCode
	let a = ViaAlias.create(N0.create(S0.make("a")))
	print("{a.value.value.s}")
	let b = ViaInline.create(N0.create(S0.make("b")))
	print("{b.value.value.s}")
	var swap = ViaAlias.create(N0.create(S0.make("c")))
	swap = ViaInline.create(N0.create(S0.make("d"))) as ViaAlias
	print("{swap.value.value.s}")
	let q = makeIt()
	print("{q.value.value.s}")
	return takes(ViaInline.create(N0.create(S0.make("e"))) as ViaAlias)
end 'main'
```
```exitcode
0
```
```stdout
abdr

```

<!-- test: both-spellings-agree-at-a-nested-type-argument -->
The same agreement one level DEEPER, where the instance's own type argument is a nested instance
spelled through an alias. This is a separate identity read from the one above — the type-ARGUMENT
extractor rather than the value extractor — and the two diverge at depth 2 if only one canonicalizes.
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N0 = Box with S0

typealias N1 = Box with N0

typealias DeepAlias = Box with (Box with N0)

typealias DeepInline = Box with (Box with (Box with S0))

function takes(_ DeepAlias) returns ExitCode
	return 0
end 'takes'

function main() returns ExitCode
	let d = DeepAlias.create(N1.create(N0.create(S0.make("x"))))
	print("{d.value.value.value.s}")
	let e = DeepInline.create(N1.create(N0.create(S0.make("y"))))
	print("{e.value.value.value.s}")
	return takes(DeepInline.create(N1.create(N0.create(S0.make("z")))) as DeepAlias)
end 'main'
```
```exitcode
0
```
```stdout
xy

```

<!-- test: alias-named-type-argument-owning-heap-is-not-co-owned-trivial -->
A `Box with N0` whose `N0` owns a `String` is an owning argument: constructing the box moves the `N0` in, and the box drops it. This program reassigns `Box.value` in a generic body and exits 0 whatever the order of the declarations.
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function swap(mutates self, v T) where T implements Copyable
		self.value = v.clone()
	end 'swap'
end 'Box'

typealias N0 = Box with S0

typealias N1 = Box with N0

function main() returns ExitCode
	let v0 = N0.create(S0.make("x"))
	var v1 = N1.create(v0)
	v1.swap(N0.create(S0.make("y")))
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: alias-named-type-argument-reassigned-in-a-loop-is-leak-free -->
The same reassignment 200 times over, so the balance is a COUNT and not a coincidence: each round moves
a fresh `N0` into the box and drops the one it replaces. A retain without a matching decref
— or a decref for a reference the move never took — is a leak or a double free rather than an exit 0.
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function swap(mutates self, v T) where T implements Copyable
		self.value = v.clone()
	end 'swap'
end 'Box'

typealias N0 = Box with S0

typealias N1 = Box with N0

function main() returns ExitCode
	var v1 = N1.create(N0.create(S0.make("start")))
	for _ in 0 upto 200 'rounds'
		v1.swap(N0.create(S0.make("round")))
	end 'rounds'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: alias-named-type-argument-is-consumed-and-co-owned -->
⭐ **The narrowing that comes with it, and the half that proves the CONSUME is real.** An owning argument
is CONSUMED into the box, which under the durable-sink rule means the box takes its OWN
reference rather than stealing the caller's — so `v0` stays readable and releases its reference at scope
exit. What this pins is that the alias spelling and the inline spelling agree about the argument being
OWNING at all.
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N0 = Box with S0

typealias N1 = Box with N0

function main() returns ExitCode
	let v0 = N0.create(S0.make("x"))
	let v1 = N1.create(v0)
	print("{v1.value.value.s}")
	let again = v0.value
	print("{again.s}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
xx

```

<!-- test: inline-nested-type-argument-is-consumed-and-co-owned -->
The inline spelling of the case above, accepted identically. It is the CONTROL that makes the pair a
statement about agreement rather than about one spelling: its argument arrives tagged
`genericInstance`, which `typeArgIsOwned` classifies through the instance directly.
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N0 = Box with S0

typealias N1 = Box with (Box with S0)

function main() returns ExitCode
	let v0 = N0.create(S0.make("x"))
	let v1 = N1.create(v0)
	print("{v1.value.value.s}")
	let again = v0.value
	print("{again.s}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
xx

```

<!-- test: a-bare-generic-factory-binds-t-from-its-argument -->
`Box.create(...)` on the base binds `T` from the factory's own argument: the instance is `Box with S0`, and the record it built is dropped. The exit code is the whole assertion twice over: `3` says `T` really bound to `S0`, since the body reads `b.value.s`, a `String` field reachable only through the binding, and not `101` says the record is dropped.
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N0 = Box with S0

function takes(b N0) returns ExitCode
	return try b.value.s.byteLength() as ExitCode otherwise panic("out of range")
end 'takes'

function main() returns ExitCode
	return takes(Box.create(S0.make("xyz")))
end 'main'
```
```exitcode
3
```

<!-- test: a-bare-generic-factory-binds-t-through-a-binding -->
The same construct reached through a BINDING rather than inline: binding `T` from the argument does not
depend on the argument being a temporary.
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias N0 = Box with S0

function takes(b N0) returns ExitCode
	return try b.value.s.byteLength() as ExitCode otherwise panic("out of range")
end 'takes'

function main() returns ExitCode
	let a = Box.create(S0.make("wxyz"))
	return takes(a)
end 'main'
```
```exitcode
4
```

<!-- test: a-bare-generic-factory-binds-t-from-a-generic-function-result -->
The argument is the result of a generic function call, whose type is known only once that function's
instance is: the factory binds `T` from it all the same.
```maxon
typealias Tally = int(0 to u64.max)

type Wrap uses T
	export let held as T

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone()}
	end 'create'
end 'Wrap'

function same(x T) uses T returns T where T implements Copyable
	return x.clone()
end 'same'

function main() returns ExitCode
	let w = Wrap.create(same(3 as Tally))
	print("{w.held}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3

```

<!-- test: a-bare-generic-factory-binds-t-from-a-generic-static-result -->
The same with the argument produced by a generic static function of another generic type.
```maxon
typealias Tally = int(0 to u64.max)

type Wrap uses T
	export let held as T

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone()}
	end 'create'
end 'Wrap'

type Mid uses T
	export let item as T

	static function boxUp(x U) uses U returns Tally
		return 2
	end 'boxUp'
end 'Mid'

typealias TallyMid = Mid with Tally

function main() returns ExitCode
	let w = Wrap.create(TallyMid.boxUp(3 as Tally))
	print("{w.held}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2

```

<!-- test: a-bare-generic-factory-binds-t-from-a-bound-generic-function-result -->
The same with the generic function's result held in a binding first.
```maxon
typealias Tally = int(0 to u64.max)

type Wrap uses T
	export let held as T

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone()}
	end 'create'
end 'Wrap'

function same(x T) uses T returns T where T implements Copyable
	return x.clone()
end 'same'

function main() returns ExitCode
	let m = same(3 as Tally)
	let w = Wrap.create(m)
	print("{w.held}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3

```

<!-- test: error.a-bare-generic-factory-argument-from-an-undefined-call-is-the-only-report -->
An argument whose type nothing knows fixes no `T`, and it has already been refused at its own call, so the
factory call reports nothing.
```maxon
typealias Tally = int(0 to u64.max)

type Wrap uses T
	export let held as T

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone()}
	end 'create'
end 'Wrap'

function main() returns ExitCode
	let w = Wrap.create(nowhere(3 as Tally))
	print("{w.held}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: specs/generic-types/error.a-bare-generic-factory-argument-from-an-undefined-call-is-the-only-report.maxon:13:22: call to undefined function 'nowhere'
```

<!-- test: a-throwing-generic-factory-releases-a-consumed-managed-argument -->
A throwing generic factory that fails before it builds `Self` releases the `T`-typed argument it consumed. The argument is a heap string, so the call leaks it (exit 101) unless the generic body drops the parameter on its throw path.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

type Box uses T
	var item as T
	var extra as Whole

	static function create(item T, extra Whole) returns Self throws StartError where T implements Copyable
		if extra < 0 'negative'
			throw StartError.refused
		end 'negative'
		return Self{item: item.clone(), extra: extra}
	end 'create'
end 'Box'

function main() returns ExitCode
	try Box.create("another label long enough to be a heap string", extra: -1) otherwise (e) 'failed'
		match e 'which'
			refused then print("refused\n")
		end 'which'
		return 0
	end 'failed'
	return 1
end 'main'
```
```stdout
refused
```
```exitcode
0
```

<!-- test: a-throwing-generic-factory-with-a-scalar-argument-is-unchanged -->
The scalar control of the case above: a `T` bound to an integer has nothing to release on the throw edge, and the
failing call still reaches its handler.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

type Box uses T
	var item as T
	var extra as Whole

	static function create(item T, extra Whole) returns Self throws StartError where T implements Copyable
		if extra < 0 'negative'
			throw StartError.refused
		end 'negative'
		return Self{item: item.clone(), extra: extra}
	end 'create'
end 'Box'

function main() returns ExitCode
	try Box.create(5, extra: -1) otherwise (e) 'failed'
		match e 'which'
			refused then print("refused\n")
		end 'which'
		return 0
	end 'failed'
	return 1
end 'main'
```
```stdout
refused
```
```exitcode
0
```

<!-- test: a-throwing-generic-factory-releases-an-argument-it-already-handed-to-a-local -->
A generic factory that moves its `T` argument into a local holder on one branch and then throws releases it
exactly once: the holder owns it from the move on, and it dies with the frame. The other branch still builds `Self`
from the argument.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

type Holder uses T
	var item as T

	static function wrap(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'wrap'

	function held() returns Whole
		return 1
	end 'held'
end 'Holder'

type Box uses T
	var item as T
	var extra as Whole

	static function create(item T, extra Whole) returns Self throws StartError where T implements Copyable
		if extra < 0 'negative'
			let holder = Holder.wrap(item)
			if holder.held() > 0 'held'
				throw StartError.refused
			end 'held'
			throw StartError.refused
		end 'negative'
		return Self{item: item.clone(), extra: extra}
	end 'create'
end 'Box'

function main() returns ExitCode
	try Box.create("another label long enough to be a heap string", extra: -5) otherwise (e) 'failed'
		match e 'which'
			refused then print("refused\n")
		end 'which'
		return 0
	end 'failed'
	return 1
end 'main'
```
```stdout
refused
```
```exitcode
0
```

<!-- test: per-instance-alias-decays-at-a-type-parameter-argument -->
⭐ **A PER-INSTANCE alias argument DECAYS at a bare `T` parameter, exactly as it does everywhere else.**
`WA.Idx` is a nominal identity only against another per-instance alias; met by a target that is
not one — here `T` bound to the ranged alias `Integer`, whose type-argument identity is deliberately
empty — it carries no claim and decays to its underlying scalar.

The type-parameter check must therefore ask the SAME door the parser's coercion sites ask
(`aggregatesConflict`, which owns that decay) and not the bare rule beneath it. Asked the bare way it would
read the decaying argument as "an aggregate meeting a scalar" and REJECT this program, while
`takesPlain(t)` — the same value into the same `Integer` — is accepted one site over. Both forms are
pinned here so the two cannot answer differently.
```maxon
typealias Integer = int(i64.min to i64.max)

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(value T, tag Idx) returns Self where T implements Copyable
		return Self{value: value.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias WA = Wrapper with Integer

typealias IntBox = Box with Integer

function takesPlain(_ Integer) returns ExitCode
	return 0
end 'takesPlain'

function main() returns ExitCode
	let a = WA.create(1, tag: 5)
	let t = a.getTag()
	let b = IntBox.create(try t as Integer otherwise panic("out of range"))
	print("{b.value}")
	return takesPlain(try a.getTag() as Integer otherwise panic("out of range"))
end 'main'
```
```exitcode
0
```
```stdout
5

```

<!-- test: error.self-cycle-alias -->
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias A = Box with A

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2012: specs/generic-types/error.self-cycle-alias.maxon:18:24: Circular typealias dependency: A
```

<!-- test: error.mutual-cycle-alias -->
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias A = Box with B

typealias B = Box with A

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2012: specs/generic-types/error.mutual-cycle-alias.maxon:20:24: Circular typealias dependency: A -> B -> A
```

<!-- test: error.self-cycle-alias-used -->
```maxon
type S0
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'S0'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias A = Box with A

function main() returns ExitCode
	let x = A.create(S0.make("q"))
	return 0
end 'main'
```
```maxoncstderr
error E2012: specs/generic-types/error.self-cycle-alias-used.maxon:18:24: Circular typealias dependency: A
```

<!-- test: error.field-access-on-builtin-array-base -->
A missing field on an `Array` instance is an unknown field: `E3018 type 'Array' has no field named 'value'`. The diagnostic points at the field token rather than at the receiver, and it is the same sentence any user `type` gets for the same mistake. The field named here is deliberately not `managed`: that spelling is library-tier (E3185 outside `stdlib/` and `runtime/`), and where it is legal it is served in both the chained (`arr.managed.setLength(2)`) and the value (`f(arr.managed)`) forms.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntArray = Array with Int

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	return arr.value
end 'main'
```
```maxoncstderr
error E3018: specs/generic-types/error.field-access-on-builtin-array-base.maxon:9:13: type 'Array with Int' has no field named 'value'
```

<!-- test: error.field-access-on-undeclared-generic-base -->
The other way a generic base has no `StructLayout`: nothing declares it. A parameter
typed by such an alias reaches the same field-access door, and must say what is
actually wrong — the unknown name — rather than crash. (The unknown name is reported, as it is without
a `with` after it, and the field access that follows from it is not reported.)
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntThing = Nonexistent with Int

function readIt(t IntThing) returns Int
	return t.foo
end 'readIt'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/generic-types/error.field-access-on-undeclared-generic-base.maxon:4:22: Unknown type 'Nonexistent'
```

<!-- test: error.field-reads-of-an-undeclared-generic-base-report-only-the-with -->
Two reads of a value whose type is the refused alias, in two functions, and a `sizeof` of it: each is a consequence of
the one unknown name recorded at the base, so the name is reported once and nothing else is.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntThing = Nonexistent with Int

function readFirst(t IntThing) returns Int
	return t.foo
end 'readFirst'

function readSecond(t IntThing) returns Int
	return t.bar
end 'readSecond'

function main() returns ExitCode
	return sizeof(IntThing) as ExitCode
end 'main'
```
```maxoncstderr
error E3011: specs/generic-types/error.field-reads-of-an-undeclared-generic-base-report-only-the-with.maxon:4:22: Unknown type 'Nonexistent'
```

<!-- test: error.field-read-of-a-qualified-undeclared-generic-base-reports-only-the-with -->
A base written through a directory is judged under that spelling, and the field read that follows is a consequence of
the one undeclared name recorded at the base.
```maxon
// --- file: alpha/helper.maxon
export function helper() returns ExitCode
	return 0
end 'helper'

// --- file: main.maxon
typealias Int = int(i64.min to i64.max)

typealias Thing = alpha.Nonexistent with Int

function readIt(t Thing) returns Int
	return t.foo
end 'readIt'

function main() returns ExitCode
	return alpha.helper()
end 'main'
```
```maxoncstderr
error E2073: specs/generic-types/error.field-read-of-a-qualified-undeclared-generic-base-reports-only-the-with.maxon:10:19: module alpha declares no 'Nonexistent'
```

<!-- test: a-directory-qualified-generic-base-names-that-directorys-type -->
A generic base may be written through the directory that declares it, and means that directory's type. The
alias, an array of it and a value built through it all agree with the type `lib/` declares.
```maxon
// --- file: lib/pair.maxon
export type Pair uses A, B
	export var first as A
	export var second as B

	export static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'
end 'Pair'

// --- file: main.maxon
typealias Good = lib.Pair with (ExitCode, ExitCode)

typealias Goods = Array with Good

function total(g Good) returns ExitCode
	return try g.first + g.second otherwise panic("out of range")
end 'total'

function main() returns ExitCode
	var goods = Goods.create(0)
	goods.push(Good.create(40, second: 2))
	let g = goods.get(0)
	return total(g)
end 'main'
```
```exitcode
42
```

<!-- test: a-directory-qualified-generic-base-nests-inside-another-instance -->
A qualified base is also read where it is an argument of another instance.
```maxon
// --- file: lib/pair.maxon
export type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

// --- file: main.maxon
typealias Goods = Array with (lib.Pair with (ExitCode, ExitCode))

function main() returns ExitCode
	let goods = Goods.create(0)
	return try goods.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: two-directories-each-declaring-a-generic-type-are-told-apart-by-a-qualified-base -->
`a/` and `b/` both declare `Pair`, with two and one type parameters. Each qualified base means its own
directory's type, so each alias takes the arity of the type it names.
```maxon
// --- file: a/pair.maxon
export type Pair uses A, B
	export var first as A
	export var second as B

	export static function create(first A, second B) returns Self where A implements Copyable, B implements Copyable
		return Self{first: first.clone(), second: second.clone()}
	end 'create'
end 'Pair'

// --- file: b/pair.maxon
export type Pair uses A
	export var only as A

	export static function create(only A) returns Self where A implements Copyable
		return Self{only: only.clone()}
	end 'create'
end 'Pair'

// --- file: main.maxon
typealias FromA = a.Pair with (ExitCode, ExitCode)

typealias FromB = b.Pair with ExitCode

function main() returns ExitCode
	let both = FromA.create(40, second: 2)
	let single = FromB.create(5)
	return try both.first + both.second + single.only otherwise panic("out of range")
end 'main'
```
```exitcode
47
```

<!-- test: error.a-directory-qualified-generic-base-that-is-not-generic -->
A qualified base that names a type with no type parameters is judged as that type, exactly as the bare spelling is.
```maxon
// --- file: lib/plain.maxon
export type Plain
	export var first as ExitCode
end 'Plain'

export function helper() returns ExitCode
	return 0
end 'helper'

// --- file: main.maxon
typealias Bad = lib.Plain with ExitCode

function total(g Bad) returns ExitCode
	return g.first
end 'total'

function main() returns ExitCode
	return lib.helper()
end 'main'
```
```maxoncstderr
error E2055: specs/generic-types/error.a-directory-qualified-generic-base-that-is-not-generic.maxon:12:17: Type 'lib.Plain' has no associated types
```

<!-- test: error.a-directory-qualified-generic-base-the-directory-does-not-export -->
A qualified base is a reference to the type, so a type the directory keeps to itself is refused at the base.
```maxon
// --- file: lib/pair.maxon
type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

export function helper() returns ExitCode
	return 0
end 'helper'

// --- file: main.maxon
typealias Good = lib.Pair with (ExitCode, ExitCode)

typealias Goods = Array with Good

function main() returns ExitCode
	let goods = Goods.create(0)
	return goods.count() as ExitCode + lib.helper()
end 'main'
```
```maxoncstderr
error E3008: specs/generic-types/error.a-directory-qualified-generic-base-the-directory-does-not-export.maxon:13:18: 'Pair' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: error.undeclared-generic-base-reaches-no-layout-query -->
An instance may be named over a base that is declared nowhere, and the refusal of the unknown base (`E3011`) is the verdict: no other diagnostic and no crash follows it. The undeclared base is spelled `Nonexistent`, not the name of a real generic: a base that is undeclared only until someone builds it dates the test to the day it was written, and `Nonexistent` is undeclared by construction, as in the field-access case above.
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntMap = Nonexistent with (Int, Int)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/generic-types/error.undeclared-generic-base-reaches-no-layout-query.maxon:4:20: Unknown type 'Nonexistent'
```

<!-- test: a-field-write-on-a-type-declared-under-a-library-types-name-is-its-own -->
A type the program declares under the name of a library type, `Array`, is the program's own: its field is written and read as any record's field, and the library's `Array` is not involved.
```maxon
typealias Int = int(i64.min to i64.max)

type Array uses T
	export var value as T

	static function create(value T) returns Self where T implements Copyable
		return Self{value: value.clone()}
	end 'create'
end 'Array'

typealias IntArray = Array with Int

function main() returns ExitCode
	var a = IntArray.create(1)
	a.value = 42
	return a.value as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: a-field-read-on-a-type-declared-under-a-library-types-name-is-its-own -->
A type the program declares under the name of a library type, `FixedArray`, is the program's own: its field is read as any record's field, and the library's `FixedArray` is not involved.
```maxon
typealias Int = int(i64.min to i64.max)

type FixedArray uses T
	export var value as T

	static function create(value T) returns Self where T implements Copyable
		return Self{value: value.clone()}
	end 'create'
end 'FixedArray'

typealias IntVec = FixedArray with Int

function main() returns ExitCode
	let v = IntVec.create(7)
	return try v.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: error.sizeof-of-undeclared-generic-base -->
`sizeof` of an instance over an undeclared base is refused at the unknown base, as the case above is, and the real diagnostic is printed rather than a stack trace. `sizeof(Array with Int)` is `48`; only an unknown base is refused. (`Nonexistent` for the reason the case above records.)
```maxon
typealias Int = int(i64.min to i64.max)

typealias IntMap = Nonexistent with (Int, Int)

function main() returns ExitCode
	return sizeof(IntMap) as ExitCode
end 'main'
```
```maxoncstderr
error E3011: specs/generic-types/error.sizeof-of-undeclared-generic-base.maxon:4:20: Unknown type 'Nonexistent'
```

<!-- test: error.bare-int-type-arg -->
A bare `int` is not a type argument (E2061). Everywhere else in the language a numeric domain has to be declared, which is the ranged-typealias rule, and a `with` clause is no exception. The fix the message names is the declaration the rule wants.
```maxon
type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias IntBox = Box with int

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2061: specs/generic-types/error.bare-int-type-arg.maxon:10:29: Cannot use bare type 'int' as a type argument; use FullRangeInt for the whole range, or a ranged typealias instead (e.g. typealias MyType = int(...))
```

<!-- test: error.float-type-arg -->
A bare `float` is not a type argument (E2062): a float domain has to be declared, as for an `int`, and the message names the ranged `typealias` to use instead. A ranged float alias is accepted.
```maxon
type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias FloatBox = Box with float

function main() returns ExitCode
	let b = FloatBox.create(1.5)
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/generic-types/error.float-type-arg.maxon:10:31: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: a-float-alias-type-argument-travels-through-a-type-parameter -->
A float is no obstacle to a type argument: `Box with Real` holds the `Real` it is given, the value goes through the type parameter's slot unchanged, and `1.5` is read back from the field.
```maxon
typealias Real = float(f64.min to f64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias FloatBox = Box with Real

function main() returns ExitCode
	let b = FloatBox.create(1.5)
	print("{b.value}\n")
	return 0
end 'main'
```
```stdout
1.5
```
```exitcode
0
```

<!-- test: error.a-bare-float-type-argument-of-a-library-generic-is-refused -->
A float alias is a type argument of a library generic, as `Set with Real` shows by compiling; the bare `float` is not, and `List with float` is refused where it is written, naming the ranged `typealias` to use instead.
```maxon
typealias Real = float(f64.min to f64.max)

typealias RealSet = Set with Real

typealias FloatList = List with float

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2062: specs/generic-types/error.a-bare-float-type-argument-of-a-library-generic-is-refused.maxon:6:33: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: a-float-element-is-admitted-on-a-buffer-base -->
### Both buffer bases take a ranged float alias
A ranged float alias is a type argument of `Array` and of `FixedArray` both, and this is the case that turns red if either
stops taking it.
```maxon
typealias Real = float(f64.min to f64.max)

typealias Reals = Array with Real

typealias Vec2 = FixedArray with 2 Real

function main() returns ExitCode
	var a = Reals.create(0)
	a.push(1.5)
	var v = Vec2.create()
	v.set(0, value: 3.5)
	return try trunc((a.get(0)) + v.get(0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: error.bare-float-type-arg-on-a-buffer-base -->
### A bare `float` on a buffer base is E2061
A bare `float` as a type argument is refused with the advice to declare a ranged `typealias`, and the program that follows the
advice compiles, as the case above shows. The code depends on the base: E2062 off a buffer base, E2061 on one.
```maxon
typealias FloatArray = Array with float

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2061: specs/generic-types/error.bare-float-type-arg-on-a-buffer-base.maxon:2:35: Cannot use bare type 'float' as a type argument; use FullRangeFloat for the whole range, or a ranged typealias instead (e.g. typealias MyType = float(...))
```

<!-- test: error.bare-type-arg-builtin-generic -->
The rule is about the argument, so it does not care what the base is: a library generic (`Array`) reaches the identical check as a declared one. `Array with Int` over a declared `typealias Int = int(...)` is the spelling every array spec in this suite uses.
```maxon
typealias IntArray = Array with int

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2061: specs/generic-types/error.bare-type-arg-builtin-generic.maxon:2:33: Cannot use bare type 'int' as a type argument; use FullRangeInt for the whole range, or a ranged typealias instead (e.g. typealias MyType = int(...))
```

<!-- test: error.bare-type-arg-nested -->
A nested argument is checked by the same rule, at any depth. The diagnostic points at the offending `int` rather than at the alias name, so a reader of a deeply nested instantiation is told which argument is wrong and not merely that one of them is.
```maxon
type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias BadNest = Box with (Box with int)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2061: specs/generic-types/error.bare-type-arg-nested.maxon:10:40: Cannot use bare type 'int' as a type argument; use FullRangeInt for the whole range, or a ranged typealias instead (e.g. typealias MyType = int(...))
```

<!-- test: bool-type-arg-admitted -->
⭐ **`bool` IS DELIBERATELY NOT A BARE PRIMITIVE**, and this is the case that keeps the rule narrow.
There is no range to declare for it — it is already a constrained type, its domain is its two
values — so demanding a `typealias` over it would demand a declaration the grammar cannot even
spell, so the bare-primitive rule names only the numerics. It must stay admitted through BOTH kinds of base: a declared generic `type`, and the
builtin `Array`.
```maxon
type Sizer uses T
	export var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function get() returns T where T implements Copyable
		return self.v.clone()
	end 'get'
end 'Sizer'

typealias BoolSizer = Sizer with bool

typealias BoolArray = Array with bool

function main() returns ExitCode
	let s = BoolSizer.create(true)
	var a = BoolArray.create(0)
	a.push(s.get())
	return try a.count() - 1 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: string-and-user-type-args-admitted -->
The other admitted shapes, and the reason the rule tests the TAG rather than the token: a `String`,
a user `type` and a NESTED instance each reach `checkGenericArgType` with a concrete tag that is not
`integer` or `float`, so the bare-primitive arm passes them straight to the name cascade every other
spelling takes. These are the 900-odd `with String` / `with <UserType>` arguments the rest of the
suite is built on; the rule may not touch one of them.
```maxon
type Leaf
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'Leaf'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias StringBox = Box with String

typealias LeafBox = Box with Leaf

typealias LeafBoxBox = Box with (Box with Leaf)

function main() returns ExitCode
	let sb = StringBox.create("hello")
	print("{sb.value}")
	let lb = LeafBox.create(Leaf.make("a"))
	print("{lb.value.s}")
	let nested = LeafBoxBox.create(LeafBox.create(Leaf.make("b")))
	print("{nested.value.value.s}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
helloab

```

<!-- test: ranged-alias-type-arg-admitted -->
The workaround the E2061 message NAMES, demonstrated: a ranged `typealias` over `int` is an
ordinary `named` type argument, and it works — so the diagnostic tells the reader something true
and one edit away. It reaches the check as `named`, falls past the bare-primitive arm, and is
resolved by the same `denotedNamedType` cascade every other name goes through.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function get() returns T where T implements Copyable
		return self.value.clone()
	end 'get'
end 'Box'

typealias IntBox = Box with Integer

typealias IntArray = Array with Integer

function main() returns ExitCode
	let b = IntBox.create(42)
	var a = IntArray.create(0)
	a.push(b.get())
	return try (a.get(0)) - 42 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: error.float-actual-at-opaque-formal -->
A `float` actual meeting a `T`-typed formal is refused by the type the instance gives `T`, not by the formal's own spelling. `IntBox`'s `T` is `Integer`, so this is the identical E3009 the non-generic `takeInt(1.5)` gives: one rule, both paths.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.create(1.5)
	return b.value
end 'main'
```
```maxoncstderr
error E3009: specs/generic-types/error.float-actual-at-opaque-formal.maxon:15:17: argument 'v': cannot implicitly convert 'float' to 'Integer': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```

<!-- test: error.float-actual-at-opaque-formal-string -->
The same rule where the type the instance gives `T` is not numeric at all: `StrBox`'s `T` is `String`, so a float actual is a plain type mismatch (E3005), matching the non-generic `takeStr(1.5)`.
```maxon
type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	let b = StrBox.create(1.5)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.float-actual-at-opaque-formal-string.maxon:13:17: argument type mismatch for 'v': expected 'String', got 'float'
```

<!-- test: int-actual-at-opaque-formal-still-works -->
The regression guard the two refusals need: an `int` actual at a `T`-typed formal whose instance
substitutes an integer type is ordinary, legal, and must stay that way. A substitution rule that
refuses this would break every generic call in the corpus.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let b = IntBox.create(7)
	return try b.value as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: error.per-instance-alias-actual-at-opaque-formal -->
The OTHER value door out of the same check, and the one the two float tests above do not reach: a
per-instance alias actual (`IntWrapper.Idx` — a nominal wrapper over a plain `int`) meeting a
`T`-typed formal whose instance substitutes a STRUCT. The scalar half of the argument rule does not
judge it — it runs only where the type argument carries no nominal identity, and `Leaf` carries one —
so the nominal half must. Were `aggregatesConflict` to decay any per-instance `got` against any target
that is not itself per-instance, `Leaf` included, an `int` would be stored into the box's `T` field and
freed by `__destruct_Box_Leaf` as a `Leaf`: a wild free, exit `0xC0000005`, from a program that
compiled clean — the same failure mode the type-parameter argument check exists for.

The rule is in the decay itself, not in a new arm here: a per-instance alias decays only where
the target carries NO nominal identity of its own, because there is nothing for it to decay into
otherwise. A safety argument that leaned on "a tag check runs before every one of these
sites" would be a second fact held at six call sites — and false at this one, where the tag check
compares `substitutedInstanceArg`'s AS-INTERNED `named` leaf against a `named` value and agrees.
`per-instance-alias-decays-at-a-type-parameter-argument` above pins the decay that must survive.
```maxon
typealias Integer = int(i64.min to i64.max)

type Leaf
	export var name as String
end 'Leaf'

type Wrapper uses T
	export typealias Idx = int(0 to u64.max)
	export var value as T
	export var tag as Idx

	static function create(v T, tag Idx) returns Self where T implements Copyable
		return Self{value: v.clone(), tag: tag}
	end 'create'

	function getTag() returns Idx
		return self.tag
	end 'getTag'
end 'Wrapper'

type Box uses T
	export var item as T

	static function create(v T) returns Self where T implements Copyable
		return Self{item: v.clone()}
	end 'create'
end 'Box'

typealias IntWrapper = Wrapper with Integer

typealias LeafBox = Box with Leaf

function main() returns ExitCode
	let w = IntWrapper.create(1, tag: 5)
	let b = LeafBox.create(w.getTag())
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.per-instance-alias-actual-at-opaque-formal.maxon:36:18: argument type mismatch for 'v': expected 'Leaf', got 'IntWrapper.Idx'
```

<!-- test: opaque-field-read-of-a-struct-argument-is-that-struct -->
⭐ **A `T`-TYPED FIELD READ FROM OUTSIDE THE GENERIC BODY IS THE INSTANCE'S ARGUMENT, AND FOR A
STRUCT ARGUMENT IT IS THAT STRUCT.** A concrete field read retypes `T` to the instance's argument,
and a struct argument is stored in the registry as a bare `named`, which reads as an INTEGER
everywhere — so the retype must resolve the argument rather than hand it over as stored. Handed over
as stored, `pb.value` on a `Box with Point` would bind a value the front end types `int` and the
machine types a pointer. `generic-trivial-struct-arg` above builds the same box and never reads its
field, so it cannot see this.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let pb = PointBox.create(Point.create(7))
	let q = pb.value
	print("{q.x}\n")
	return try q.x - 7 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: error.opaque-field-read-of-a-struct-argument-is-not-an-integer -->
⚠ **THE SAME READ, AND THE WORST OF ITS FACES: ARITHMETIC AGAINST A POINTER.** Typed
`int`, `q + 0` would compile and PRINT THE RAW HEAP ADDRESS — a silent wrong answer where a
refusing face at least stops. The correct verdict is the one a plain struct gets from
this compiler, at the same code with the same words: a struct is not
an operand of `+`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let pb = PointBox.create(Point.create(7))
	let q = pb.value
	print("{q + 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/generic-types/error.opaque-field-read-of-a-struct-argument-is-not-an-integer.maxon:25:12: Cannot operate on Point and int
```

<!-- test: opaque-field-read-of-a-generic-alias-argument-is-that-instance -->
The third face, and the one that proves the cause is the ARGUMENT's storage and not struct-hood: a
GENERIC-ALIAS argument (`Holder with IntBox`) is stored as a bare `named` too, so an unresolved read
would report `E3011 Unknown type 'IntBox'` — a name the program declares one line above. Resolved through
the same door, it is the instance, and `q.value` reaches `Box`'s field.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

type Holder uses U
	export var item as U

	static function hold(v U) returns Self where U implements Copyable
		return Self{item: v.clone()}
	end 'hold'
end 'Holder'

typealias IntBox = Box with Integer

typealias BoxHolder = Holder with IntBox

function main() returns ExitCode
	let h = BoxHolder.hold(IntBox.create(7))
	let q = h.item
	print("{q.value}\n")
	return try q.value - 7 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: opaque-field-read-of-a-managed-struct-argument-borrows -->
⚠ **THE OWNERSHIP DIRECTION OF THE SAME RETYPE.** The argument here OWNS heap (a `String` field), so
naming the read's type correctly is exactly where a drop could be invented that the box already
owes: `q` is a BORROW of the box's content, the box drops it once at ITS scope exit, and a leak or a
double free would both show here — the runner treats either as a failure.
```maxon
typealias Integer = int(i64.min to i64.max)

type Label
	export var text as String
	export var n as Integer

	static function create(t String, n Integer) returns Self
		return Self{text: t.clone(), n: n}
	end 'create'
end 'Label'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LabelBox = Box with Label

function main() returns ExitCode
	let b = LabelBox.create(Label.create("{9}", n: 3))
	let q = b.value
	print("{q.text} {q.n}\n")
	return try q.n - 3 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
9 3
```

<!-- test: opaque-field-write-on-a-concrete-instance-drops-a-generic-alias-argument -->
The write twin of the read above: assigning a field of a concrete instance whose argument is a generic alias drops the old box and moves the new one in. The program prints the new value, not freed memory.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

type Holder uses U
	export var item as U

	static function hold(v U) returns Self where U implements Copyable
		return Self{item: v.clone()}
	end 'hold'
end 'Holder'

typealias IntBox = Box with Integer

typealias BoxHolder = Holder with IntBox

function main() returns ExitCode
	var h = BoxHolder.hold(IntBox.create(7))
	h.item = IntBox.create(8)
	let q = h.item
	print("{q.value}\n")
	return try q.value - 8 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
8
```

<!-- test: opaque-field-write-on-a-concrete-instance-drops-a-managed-struct-argument -->
The OTHER arm of that same door: a STRUCT argument, which a cascade with only a struct arm would answer
correctly — so this case alone cannot tell one derivation from two. Both arms come out of one call, so
this case and the one above cannot part. The old `Label` owns a `String`, so a write that failed to drop it would leak
and a write that dropped it twice would fault — the runner treats either as a failure.
```maxon
typealias Integer = int(i64.min to i64.max)

type Label
	export var text as String
	export var n as Integer

	static function create(t String, n Integer) returns Self
		return Self{text: t.clone(), n: n}
	end 'create'
end 'Label'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LabelBox = Box with Label

function main() returns ExitCode
	var b = LabelBox.create(Label.create("{9}", n: 3))
	b.value = Label.create("{8}", n: 4)
	let q = b.value
	print("{q.text} {q.n}\n")
	return try q.n - 4 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
8 4
```

<!-- test: error.opaque-field-write-on-a-concrete-instance-refuses-another-struct -->
The refusal the two cases above need. `b.value = <a Label>` is legal on a `Box with Label` because the instance binds `T`; `b.value = <an Other>` is the same write with that identity violated, and it is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

type Label
	export var text as String
	export var n as Integer

	static function create(t String, n Integer) returns Self
		return Self{text: t.clone(), n: n}
	end 'create'
end 'Label'

type Other
	export var k as Integer

	static function create(k Integer) returns Self
		return Self{k: k}
	end 'create'
end 'Other'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LabelBox = Box with Label

function main() returns ExitCode
	var b = LabelBox.create(Label.create("hi", n: 3))
	b.value = Other.create(99)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.opaque-field-write-on-a-concrete-instance-refuses-another-struct.maxon:33:4: cannot assign a value of type 'Other' to field 'value' of 'Box', which holds 'Label'
```

<!-- test: error.opaque-field-write-in-the-shared-body-refuses-a-concrete-value -->
The other half: a generic body cannot name a concrete type for `T`. `Box uses T`'s body serves every instantiation, so `self.value = Label.create(77)` would claim that every `Box with X` holds a `Label`, which is true of at most one instantiation. It is refused in the body.
```maxon
typealias Integer = int(i64.min to i64.max)

type Label
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Label'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function clobber()
		self.value = Label.create(77)
	end 'clobber'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	var b = IntBox.create(5)
	b.clobber()
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.opaque-field-write-in-the-shared-body-refuses-a-concrete-value.maxon:20:8: cannot assign a value of type 'Label' to field 'value' of 'Box', which holds 'T': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
```

<!-- test: generic-alias-union-payload-round-trips -->
A union payload is a slot too, and a name that denotes a generic instance denotes it there as it does in a struct field. A payload declared `b PB`, where `PB` is a generic alias, is the instance: reading it back works, rather than `E3011 Unknown type 'PB'` on a legal program. A name cannot denote one thing to a struct field and another to a payload.
```maxon
typealias Num = int(0 to 1000)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias NumBox = Box with Num

union Payload
	boxed(b NumBox)
	empty
end 'Payload'

function main() returns ExitCode
	let p = Payload.boxed(NumBox.create(7))
	match p 'k'
		empty then print("none\n")
		boxed(b) then print("v={b.value}\n")
	end 'k'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v=7
```

<!-- test: array-alias-union-payload-round-trips -->
The same under the alias form the corpus actually writes: an `Array` typealias is a generic alias, so `list(xs Nums)` names it, and every container-typed payload works. The payload is the instance, so `xs.count()` dispatches.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Nums = Array with Integer

union Payload
	list(xs Nums)
	empty
end 'Payload'

function main() returns ExitCode
	var a = Nums.create(0)
	a.push(4)
	a.push(5)
	let p = Payload.list(a)
	match p 'k'
		empty then print("none\n")
		list(xs) then print("n={xs.count()} first={try xs.get(0) otherwise 0}\n")
	end 'k'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=2 first=4
```

<!-- test: managed-instance-union-payload-moves-out-and-drops-once -->
The ownership direction: a payload that is a managed instance is moved into the union by the construct and moved out by the match binding, which drops it once. The instance owns a `String`, so a missed drop leaks (exit 101) and a double drop faults; the runner treats either as a failure.
```maxon
type Label
	export var text as String

	static function create(t String) returns Self
		return Self{text: t.clone()}
	end 'create'
end 'Label'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LabelBox = Box with Label

union Payload
	boxed(b LabelBox)
	empty
end 'Payload'

function show(b LabelBox)
	let q = b.value.clone()
	print("t={q.text}\n")
end 'show'

function main() returns ExitCode
	let p = Payload.boxed(LabelBox.create(Label.create("{9}")))
	match p 'k'
		empty then print("none\n")
		boxed(b) then show(b)
	end 'k'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
t=9
```

<!-- test: generic-alias-union-payload-drops-through-the-cascade -->
The drop half, with nothing bound: an unmatched managed payload is freed when the union is dropped, exactly once. The box owns it and the union's drop frees it.
```maxon
type Label
	export var text as String

	static function create(t String) returns Self
		return Self{text: t.clone()}
	end 'create'
end 'Label'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LabelBox = Box with Label

union Payload
	boxed(b LabelBox)
	empty
end 'Payload'

function main() returns ExitCode
	let p = Payload.boxed(LabelBox.create(Label.create("{9}")))
	match p 'k'
		empty then print("none\n")
		boxed then print("boxed\n")
	end 'k'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
boxed
```

<!-- test: function-alias-union-payload-calls-through -->
A function typealias is a payload as a generic one is. Bound out of the payload it is a function value: it interpolates as one and it calls.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias UnaryOp = function(Integer) returns Integer

function twice(v Integer) returns Integer
	return try v * 2 otherwise panic("out of range")
end 'twice'

union Payload
	op(f UnaryOp)
	empty
end 'Payload'

function main() returns ExitCode
	let p = Payload.op(twice)
	match p 'k'
		empty then print("none\n")
		op(f) then print("f={f(3)}\n")
	end 'k'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
f=6
```

<!-- test: a-field-chain-through-a-generic-instance-field -->
A field chain through a generic-instance-typed field: `o.b.value` on a plain `type Outer` with `export var b as IntBox` reads through each hop. No type parameter appears in this program's chain: the receiver `o` is an ordinary record.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

type Outer
	export var b as IntBox

	static function create(v IntBox) returns Self
		return Self{b: v.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(IntBox.create(7))
	print("{o.b.value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-field-chain-through-a-type-parameter-field -->
The second spelling: `pb.value.x` hops through a field the generic body typed `T`, and the walk continues through the type the receiver's instance gives it, a `Point` here. `opaque-field-read-of-a-struct-argument-is-that-struct` above is this program with the read split into two statements.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let pb = PointBox.create(Point.create(7))
	print("{pb.value.x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-three-hop-chain-through-an-instance-survives-both-substitutions -->
Both hops in one chain: `o.b` is a generic-instance field, `.value` is that instance's `T`-typed field, and
`.n` is a plain field of the struct `T` turned out to be. The substitution has to survive more than one hop
or the third one reads an integer.
```maxon
typealias Integer = int(i64.min to i64.max)

type Leaf
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Leaf'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias LeafBox = Box with Leaf

type Outer
	export var b as LeafBox

	static function create(v LeafBox) returns Self
		return Self{b: v.clone()}
	end 'create'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(LeafBox.create(Leaf.create(9)))
	print("{o.b.value.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9
```

<!-- test: error.a-field-chain-through-a-builtin-instance-field-is-still-refused -->
A field chain through a library instance's field is still refused. There is a `type Array` declaration in the library, but its fields are not the fields of an `Array with Integer` value: `a.value` is refused as `E3018 type 'Array with Integer' has no field named 'value'`, as the same mistake on any other type is, and it neither reads nor overwrites the array's buffer.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder
	export var a as IntArray

	static function create(a IntArray) returns Self
		return Self{a: a.clone()}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create([1, 2, 3])
	print("{h.a.value}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3018: specs/generic-types/error.a-field-chain-through-a-builtin-instance-field-is-still-refused.maxon:16:14: type 'Array with Integer' has no field named 'value'
```

<!-- test: generic-managed-return-round-trips -->
A `T`-returning method on a managed concrete instance hands back the concrete type, and the round trip proves it. `bx.echo(Alpha.create())` is accepted, and feeding the result back is accepted too: the result is an `Alpha`, so `back.a` is a field of it. The program leaks nothing.
```maxon
typealias Integer = int(i64.min to i64.max)

type Alpha
	export var a as Integer

	static function create() returns Self
		return Self{a: 1}
	end 'create'
end 'Alpha'

type Box uses T
	export var tag as Integer

	static function create() returns Self
		return Self{tag: 0}
	end 'create'

	function echo(v T) returns T where T implements Copyable
		return v.clone()
	end 'echo'
end 'Box'

typealias AlphaBox = Box with Alpha

function main() returns ExitCode
	let bx = AlphaBox.create()
	let got = bx.echo(Alpha.create())
	let back = bx.echo(got)
	print("a={back.a}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=1
```

<!-- test: generic-managed-return-drops-once -->
A managed `T` return bound to a `let` and left to fall out of scope is dropped once: a hundred boxes are allocated, each dropped exactly once. A missed drop is a leak (the runner reports exit 101); a doubled one faults.
```maxon
typealias Integer = int(i64.min to i64.max)

type Alpha
	export var a as Integer

	static function create(a Integer) returns Self
		return Self{a: a}
	end 'create'
end 'Alpha'

type Box uses T
	export var tag as Integer

	static function create() returns Self
		return Self{tag: 0}
	end 'create'

	function echo(v T) returns T where T implements Copyable
		return v.clone()
	end 'echo'
end 'Box'

typealias AlphaBox = Box with Alpha

function main() returns ExitCode
	let bx = AlphaBox.create()
	var i = 0 as Integer
	var total = 0 as Integer
	while i < 100 'loop'
		let back = bx.echo(Alpha.create(i))
		total = try total + back.a otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try (total - 4950) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: generic-managed-string-return-drops-once -->
The `String` half of the case above: a `Box with String` hands back a `String` that is dropped once. A hundred strings are each returned out of the generic body and dropped once; the byte lengths of `0` to `99` sum to 190.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var tag as Integer

	static function create() returns Self
		return Self{tag: 0}
	end 'create'

	function echo(v T) returns T where T implements Copyable
		return v.clone()
	end 'echo'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	let bx = StrBox.create()
	var i = 0 as Count
	var total = 0 as BytePos
	while i < 100 'loop'
		let s = bx.echo("{i}")
		total = try total + s.byteLength() otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try (total - 190) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: generic-managed-return-passed-on -->
The `T` result is moved into `Wrap`'s field: the box is dropped once, by its new owner, not at the statement and not twice. The answer is the non-generic `Wrap.create(Alpha.create(5))`'s, which reads back 5.
```maxon
typealias Integer = int(i64.min to i64.max)

type Alpha
	export var a as Integer

	static function create(a Integer) returns Self
		return Self{a: a}
	end 'create'
end 'Alpha'

type Wrap
	export var held as Alpha

	static function create(v Alpha) returns Self
		return Self{held: v.clone()}
	end 'create'
end 'Wrap'

type Box uses T
	export var tag as Integer

	static function create() returns Self
		return Self{tag: 0}
	end 'create'

	function echo(v T) returns T where T implements Copyable
		return v.clone()
	end 'echo'
end 'Box'

typealias AlphaBox = Box with Alpha

function main() returns ExitCode
	let bx = AlphaBox.create()
	let w = Wrap.create(bx.echo(Alpha.create(5)))
	print("{w.held.a}\n")
	return try w.held.a - 5 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: generic-managed-return-relayed-inside-the-generic-body -->
A returned `T` is not owned twice. `relay()` returns what `self.get()` returned, a `T` produced by a call made inside the generic body; if both returns took a reference the box would take two and be dropped once, a leak that no crash shows and only the leak check sees. Pinned because a second reference here would pass every other case in this file.
```maxon
typealias Integer = int(i64.min to i64.max)

type Alpha
	export var a as Integer

	static function create(a Integer) returns Self
		return Self{a: a}
	end 'create'
end 'Alpha'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function get() returns T where T implements Copyable
		return self.value.clone()
	end 'get'

	function relay() returns T where T implements Copyable
		return self.get()
	end 'relay'
end 'Box'

typealias AlphaBox = Box with Alpha

function main() returns ExitCode
	let bx = AlphaBox.create(Alpha.create(3))
	let r = bx.relay()
	print("r={r.a}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
r=3
```

<!-- test: generic-managed-return-is-retyped-at-the-call -->
`b.get()` is the `Alpha` that `overAlpha` declares. The value 7 is the non-generic `overAlpha(Alpha.create(3))`'s answer, which this program agrees with.
```maxon
typealias Integer = int(i64.min to i64.max)

type Alpha
	export var a as Integer

	static function create(a Integer) returns Self
		return Self{a: a}
	end 'create'
end 'Alpha'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function get() returns T where T implements Copyable
		return self.value.clone()
	end 'get'
end 'Box'

typealias AlphaBox = Box with Alpha

function overAlpha(x Alpha) returns Integer
	return try x.a + 4 otherwise panic("out of range")
end 'overAlpha'

function main() returns ExitCode
	let b = AlphaBox.create(Alpha.create(3))
	print("{overAlpha(b.get())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: generic-managed-union-return-is-retyped-at-the-call -->
`Box with Shape` for a boxed union: the type `get` gives back is the union itself, so `overShape(b.get())` takes it. The non-generic `overShape(Shape.circle(3))` answers 7, and so does this program.
```maxon
typealias Integer = int(i64.min to i64.max)

union Shape
	circle(r Integer)
	square(s Integer)
end 'Shape'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function get() returns T where T implements Copyable
		return self.value.clone()
	end 'get'
end 'Box'

typealias ShapeBox = Box with Shape

function overShape(x Shape) returns Integer
	match x 'k'
		circle(r) then return try r + 4 otherwise panic("out of range")
		square(s) then return try s + 5 otherwise panic("out of range")
	end 'k'
end 'overShape'

function main() returns ExitCode
	let b = ShapeBox.create(Shape.circle(3))
	print("{overShape(b.get())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: generic-managed-return-of-an-rdata-literal-copies -->
`"hi"` is a literal in read-only data, so a returned `T` that is that literal is a copy: the hand-off cannot take a reference to read-only memory. The `byteLength()` of 2 measures the copy, and agrees with the non-generic `let s = "hi"`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var tag as Integer

	static function create() returns Self
		return Self{tag: 0}
	end 'create'

	function echo(v T) returns T where T implements Copyable
		return v.clone()
	end 'echo'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	let bx = StrBox.create()
	let s = bx.echo("hi")
	print("{s}\n")
	return try s.byteLength() - 2 otherwise panic("out of range")
end 'main'
```
```exitcode
0
```
```stdout
hi
```

<!-- test: generic-managed-return-routed-through-a-try-block -->
A substituted result met by a block-form `try`: on the error path the result is never written, so nothing is released there. Both paths run here: `run(0)` returns through the body, `run(1)` throws out of the same call.
```maxon
typealias Integer = int(0 to 125)

enum Boom implements Error
	bad
end 'Boom'

type Alpha
	export var a as Integer

	static function create(a Integer) returns Self
		return Self{a: a}
	end 'create'
end 'Alpha'

type Box uses T
	export var tag as Integer

	static function create(t Integer) returns Self
		return Self{tag: t}
	end 'create'

	function echo(v T) returns T throws Boom where T implements Copyable
		if self.tag > 0 'blows'
			throw Boom.bad
		end 'blows'
		return v.clone()
	end 'echo'
end 'Box'

typealias AlphaBox = Box with Alpha

function run(t Integer) returns Integer
	let bx = AlphaBox.create(t)
	try 'work'
		let back = bx.echo(Alpha.create(9))
		print("ok={back.a}\n")
	end 'work' otherwise (e) 'bad'
		match e 'kind'
			bad then print("caught\n")
		end 'kind'
	end 'bad'
	return 0
end 'run'

function main() returns ExitCode
	let a = run(0)
	let b = run(1)
	return a + b
end 'main'
```
```exitcode
0
```
```stdout
ok=9
caught
```

<!-- test: expression-form-try-over-a-substituted-return -->
The expression form of the case the block form above handles. What it pins is the answer, `v=9`, off the ok path of an expression-form `try` over a substituted managed return, and that the error path releases nothing it never held.
```maxon
typealias Integer = int(0 to 125)

enum Boom implements Error
	bad
end 'Boom'

type Alpha
	export var a as Integer

	static function create(v Integer) returns Self
		return Self{a: v}
	end 'create'
end 'Alpha'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function fetch(strict bool) returns T throws Boom where T implements Copyable
		if strict 'strict'
			throw Boom.bad
		end 'strict'
		return self.value.clone()
	end 'fetch'
end 'Box'

typealias AlphaBox = Box with Alpha

function main() returns ExitCode
	let bx = AlphaBox.create(Alpha.create(9))
	let got = try bx.fetch(false) otherwise Alpha.create(0)
	print("v={got.a}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v=9
```

<!-- test: expression-form-try-over-a-substituted-string-return -->
The other managed spelling, a `String` substitution. What the case pins is the answer: `v=hi` off the ok path of an expression-form `try` over a substituted managed return.
```maxon
enum Boom implements Error
	bad
end 'Boom'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function fetch(strict bool) returns T throws Boom where T implements Copyable
		if strict 'strict'
			throw Boom.bad
		end 'strict'
		return self.value.clone()
	end 'fetch'
end 'Box'

typealias StrBox = Box with String

function main() returns ExitCode
	let bx = StrBox.create("hi")
	let got = try bx.fetch(false) otherwise "no"
	print("v={got}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v=hi
```

<!-- test: expression-form-try-over-a-trivial-substituted-return -->
The negative control, a trivial instantiation: it owns no heap, so `Box with Integer` and `Box with Alpha` are symmetric at the call. What this case holds is the answer for the trivial instantiation: it compiles, runs and returns 9.
```maxon
typealias Integer = int(0 to 125)

enum Boom implements Error
	bad
end 'Boom'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function fetch(strict bool) returns T throws Boom where T implements Copyable
		if strict 'strict'
			throw Boom.bad
		end 'strict'
		return self.value.clone()
	end 'fetch'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let bx = IntBox.create(9)
	let got = try bx.fetch(false) otherwise 0
	print("v={got}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v=9
```

<!-- test: condition-form-try-over-a-substituted-return -->
The sibling door: `if let x = try ...` takes the target's value as the expression form does, and its ok path is the `if`'s then block.
```maxon
typealias Integer = int(0 to 125)

enum Boom implements Error
	bad
end 'Boom'

type Alpha
	export var a as Integer

	static function create(v Integer) returns Self
		return Self{a: v}
	end 'create'
end 'Alpha'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function fetch(strict bool) returns T throws Boom where T implements Copyable
		if strict 'strict'
			throw Boom.bad
		end 'strict'
		return self.value.clone()
	end 'fetch'
end 'Box'

typealias AlphaBox = Box with Alpha

function main() returns ExitCode
	let bx = AlphaBox.create(Alpha.create(9))
	if let got = try bx.fetch(false) 'ok'
		print("v={got.a}\n")
	end 'ok' else 'bad'
		print("boom\n")
	end 'bad'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
v=9
```

<!-- test: try-over-a-call-whose-argument-is-a-substituted-return -->
The second negative control: a substituted result as an argument of the `try` target. `bx.get()` returns `Alpha`, handed to `consume` on the unconditional path, and the value is released once on whichever path runs.
```maxon
typealias Integer = int(0 to 125)

enum Boom implements Error
	bad
end 'Boom'

type Alpha
	export var a as Integer

	static function create(v Integer) returns Self
		return Self{a: v}
	end 'create'
end 'Alpha'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function get() returns T where T implements Copyable
		return self.value.clone()
	end 'get'
end 'Box'

typealias AlphaBox = Box with Alpha

function consume(a Alpha) returns Integer throws Boom
	if a.a > 100 'big'
		throw Boom.bad
	end 'big'
	return a.a
end 'consume'

function main() returns ExitCode
	let bx = AlphaBox.create(Alpha.create(9))
	let n = try consume(bx.get()) otherwise 0
	print("n={n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=9
```

<!-- test: try-over-a-substituted-return-whose-receiver-is-a-fork-temporary -->
The result stays alive after the box that produced it is gone. `try make(f).fetch()` builds its receiver as a temporary that dies at the end of the statement, and the result it hands out is still the `Alpha` the box held: the answer is 11. Every other case in this family binds its receiver, so the box outlives the statement and the order is unobservable.
```maxon
typealias Integer = int(0 to 125)

enum Boom implements Error
	bad
end 'Boom'

type Alpha
	export var a as Integer

	static function create(v Integer) returns Self
		return Self{a: v}
	end 'create'
end 'Alpha'

type Box uses T
	export var value as T
	export var fail as bool

	static function create(v T, f bool) returns Self where T implements Copyable
		return Self{value: v.clone(), fail: f}
	end 'create'

	function fetch() returns T throws Boom where T implements Copyable
		if self.fail 'boom'
			throw Boom.bad
		end 'boom'
		return self.value.clone()
	end 'fetch'
end 'Box'

typealias AlphaBox = Box with Alpha

function make(f bool) returns AlphaBox
	return AlphaBox.create(Alpha.create(11), f: f)
end 'make'

function forkTemp(f bool) returns Integer
	let got = try make(f).fetch() otherwise Alpha.create(1)
	return got.a
end 'forkTemp'

function main() returns ExitCode
	print("ok={forkTemp(false)} err={forkTemp(true)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ok=11 err=1
```

<!-- test: condition-form-try-over-a-substituted-return-whose-receiver-is-a-fork-temporary -->
The sibling door's temporary: a catching `if` releases its condition's temporaries on each path, at the head of its then block and of its else block. A single release before the branch would free the box before the then path reads the result, and `got.a` would read freed memory. The pair of cases, this one and its `otherwise` twin above, keeps the two `try` forms from drifting apart.
```maxon
typealias Integer = int(0 to 125)

enum Boom implements Error
	bad
end 'Boom'

type Alpha
	export var a as Integer

	static function create(v Integer) returns Self
		return Self{a: v}
	end 'create'
end 'Alpha'

type Box uses T
	export var value as T
	export var fail as bool

	static function create(v T, f bool) returns Self where T implements Copyable
		return Self{value: v.clone(), fail: f}
	end 'create'

	function fetch() returns T throws Boom where T implements Copyable
		if self.fail 'boom'
			throw Boom.bad
		end 'boom'
		return self.value.clone()
	end 'fetch'
end 'Box'

typealias AlphaBox = Box with Alpha

function make(f bool) returns AlphaBox
	return AlphaBox.create(Alpha.create(11), f: f)
end 'make'

function forkTemp(f bool) returns Integer
	if let got = try make(f).fetch() 'ok'
		return got.a
	end 'ok' else 'bad'
		return 1
	end 'bad'
end 'forkTemp'

function main() returns ExitCode
	print("ok={forkTemp(false)} err={forkTemp(true)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ok=11 err=1
```

<!-- test: error.a-type-parameter-belongs-to-the-type-that-declares-it -->
`Array with U` in one generic type and `Array with V` in another are two types, and a diagnostic says which. Keyed by position in the `uses` list, `HoldA`'s first parameter and `HoldB`'s first parameter would be one type; they are not: an `Array` of `Num` and an `Array` of `String` are different types, and handing one to a parameter of the other is refused. The pair of cases pins one byte-identical sentence in both declaration orders, so the name in the message does not depend on which type is declared first. `Strs` is declared here on purpose, in both cases identically: without it the program names `Array with String` nowhere and the message would fall back to a name no line of the program wrote.
```maxon
typealias Num = int(0 to 1000)

typealias Nums = Array with Num

typealias Strs = Array with String

type HoldA uses U
	typealias Items = Array with U
	export var items as Items

	static function of(first U) returns HoldA where U implements Copyable
		var xs = Items.create(0)
		xs.push(first.clone())
		return HoldA{items: xs}
	end 'of'

	function total(other Nums) returns Num
		return try other.count() as Num otherwise panic("out of range")
	end 'total'
end 'HoldA'

type HoldB uses V
	typealias Items = Array with V
	export var items as Items

	static function of(first V) returns HoldB where V implements Copyable
		var xs = Items.create(0)
		xs.push(first.clone())
		return HoldB{items: xs}
	end 'of'
end 'HoldB'

typealias HoldANum = HoldA with Num

typealias HoldBStr = HoldB with String

function main() returns ExitCode
	let a = HoldANum.of(42)
	let b = HoldBStr.of("hello")
	var s = Strs.create(0)
	s.push("names the type the refusal quotes")
	return a.total(b.items)
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.a-type-parameter-belongs-to-the-type-that-declares-it.maxon:43:11: argument type mismatch for 'other': expected 'Nums', got 'HoldB.Items'
```

<!-- test: error.a-type-parameter-belongs-to-the-type-that-declares-it-swapped -->
The control of the case above: the same program with the two type declarations exchanged, and the same pinned sentence, to the byte. `HoldA` is 14 lines and `HoldB` is 10 either way, so `a.total(b.items)` sits at the same line in both, which leaves declaration order as the only difference between the two cases.
```maxon
typealias Num = int(0 to 1000)

typealias Nums = Array with Num

typealias Strs = Array with String

type HoldB uses V
	typealias Items = Array with V
	export var items as Items

	static function of(first V) returns HoldB where V implements Copyable
		var xs = Items.create(0)
		xs.push(first.clone())
		return HoldB{items: xs}
	end 'of'
end 'HoldB'

type HoldA uses U
	typealias Items = Array with U
	export var items as Items

	static function of(first U) returns HoldA where U implements Copyable
		var xs = Items.create(0)
		xs.push(first.clone())
		return HoldA{items: xs}
	end 'of'

	function total(other Nums) returns Num
		return try other.count() as Num otherwise panic("out of range")
	end 'total'
end 'HoldA'

typealias HoldANum = HoldA with Num

typealias HoldBStr = HoldB with String

function main() returns ExitCode
	let a = HoldANum.of(42)
	let b = HoldBStr.of("hello")
	var s = Strs.create(0)
	s.push("names the type the refusal quotes")
	return a.total(b.items)
end 'main'
```
```maxoncstderr
error E3005: specs/generic-types/error.a-type-parameter-belongs-to-the-type-that-declares-it-swapped.maxon:43:11: argument type mismatch for 'other': expected 'Nums', got 'HoldB.Items'
```

<!-- test: an-inner-alias-field-crosses-into-a-parameter-of-its-own-instance -->
The legal counterpart of the pair above. The two cases above pin that `HoldA`'s `Items` and `HoldB`'s `Items` are different types and a diagnostic must say which. This one pins the other half of that sentence: `HoldA`'s `Items` and `HoldA`'s `Items` are the same type, so a value read out of one `HoldA with Num` may be handed to a parameter of another one. Refusing it would read `E3005: argument type mismatch for 'other': expected 'HoldANum.Items', got 'HoldA.Items'`, a program handing a value to a parameter of its own type refused, with a sentence naming one type twice. It builds, runs and prints `ok`.

A field whose declared type is a generic instance (`Array with T`, reached through the inner `typealias Items`) takes the receiver's argument, so `b.items` is the `Array with Num`. The non-generic control is the case below: the identical store on a plain `type`.
```maxon
typealias Num = int(i64.min to i64.max)

type HoldA uses T
	export typealias Items = Array with T
	export var items as Items

	static function create(seed T) returns Self where T implements Copyable
		var arr = Items.create(0)
		arr.push(seed.clone())
		return Self{items: arr}
	end 'create'

	function adopt(mutates self, other Items) where T implements Copyable
		self.items = other.clone()
	end 'adopt'

	function isSingle() returns bool
		return self.items.count() == 1
	end 'isSingle'
end 'HoldA'

typealias HoldANum = HoldA with Num

function main() returns ExitCode
	let b = HoldANum.create(7)
	var a = HoldANum.create(1)
	a.adopt(b.items)
	if a.isSingle() 'ok'
		print("ok\n")
	end 'ok'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ok
```

<!-- test: the-same-field-store-on-a-non-generic-type -->
The one-variable control of the case above: the identical program with the type parameter removed and the array alias hoisted to file scope, so nothing is substituted. It ties a refusal of the case above to the type parameter and not to the store, to the array's ownership, or to `adopt`'s signature.
```maxon
typealias Num = int(i64.min to i64.max)

typealias NumArray = Array with Num

type HoldConcrete
	export var items as NumArray

	static function create(seed Num) returns Self
		var arr = NumArray.create(0)
		arr.resize(1)
		try arr.set(0, value: seed) otherwise panic("seeded slot 0 must exist after resize(1)")
		return Self{items: arr}
	end 'create'

	function adopt(mutates self, other NumArray)
		self.items = other.clone()
	end 'adopt'

	function isSingle() returns bool
		return self.items.count() == 1
	end 'isSingle'
end 'HoldConcrete'

function main() returns ExitCode
	let b = HoldConcrete.create(7)
	var a = HoldConcrete.create(1)
	a.adopt(b.items)
	if a.isSingle() 'ok'
		print("ok\n")
	end 'ok'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ok
```

### An opaque type parameter may not stand where a concrete aggregate is declared

A generic body is checked once, against its bounds, and a `T` there is a value of no particular type. A place declared as a
concrete aggregate, a `String`, a record, a generic instance, a function value or a `Character`, is a promise that the value
is that type, and the body cannot keep it. So a `T` passed there is refused, whatever the instantiations bind: it is refused
at `Outer with String`, where `T` really is `String`, exactly as it is refused at `Outer with Integer`, and
`error.opaque-type-parameter-at-a-concrete-aggregate-argument-is-refused-at-a-matching-instantiation` below pins that. Storing
a `T` in a managed field of a concrete type is refused the same way. Deciding it from the instantiations instead would make a
body's validity change when an unrelated file adds a second instantiation.

<!-- test: error.opaque-type-parameter-at-a-concrete-aggregate-argument -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner uses P
	let p as P
	let s as String

	function tag() returns Integer
		return s.count()
	end 'tag'

	static function create(p P, s String) returns Self where P implements Copyable
		return Self{p: p.clone(), s: s.clone()}
	end 'create'
end 'Inner'

type Outer uses T
	typealias I = Inner with T
	var n as Integer

	function build(t T) returns Integer
		let i = I.create(t, s: t)
		return n + i.tag()
	end 'build'

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Outer'

typealias O = Outer with Integer

function main() returns ExitCode
	var o = O.create()
	print("{o.build(42)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:22:13: argument type mismatch for 's': expected 'String', got 'type parameter': a generic body is compiled ONCE, against the declaration view, so a type parameter is an opaque machine word here and nothing has fixed what it points at — this is refused even where every 'with' in the program binds it to that very type. Declare the place at the type parameter too, or make the call from a concrete instantiation, where the type argument is known
```

<!-- test: error.opaque-type-parameter-at-a-concrete-aggregate-argument-of-a-plain-function -->
The same rule with no generic in the callee at all, a plain `takeText(s String)` called from inside a generic body: a `T` is refused where a `String` is declared, whatever the instantiations are.
```maxon
typealias Integer = int(i64.min to i64.max)

function takeText(s String) returns Integer
	return s.count()
end 'takeText'

type Outer uses T
	var n as Integer

	function build(t T) returns Integer
		return takeText(t) + n
	end 'build'

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Outer'

typealias O = Outer with Integer

function main() returns ExitCode
	var o = O.create()
	print("{o.build(42)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:10: argument type mismatch for 's': expected 'String', got 'type parameter': a generic body is compiled ONCE, against the declaration view, so a type parameter is an opaque machine word here and nothing has fixed what it points at — this is refused even where every 'with' in the program binds it to that very type. Declare the place at the type parameter too, or make the call from a concrete instantiation, where the type argument is known
```

<!-- test: error.opaque-type-parameter-at-a-concrete-aggregate-argument-is-refused-at-a-matching-instantiation -->
The control, and it is a refusal. The first case's program with its one instantiation changed to `Outer with String`, so `T` is bound to exactly the type the formal declares. It is refused, because the body is checked once, against its bounds, and the answer does not depend on which instantiations the rest of the program contains.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner uses P
	let p as P
	let s as String

	function tag() returns Integer
		return s.count()
	end 'tag'

	static function create(p P, s String) returns Self where P implements Copyable
		return Self{p: p.clone(), s: s.clone()}
	end 'create'
end 'Inner'

type Outer uses T
	typealias I = Inner with T
	var n as Integer

	function build(t T) returns Integer
		let i = I.create(t, s: t)
		return n + i.tag()
	end 'build'

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Outer'

typealias O = Outer with String

function main() returns ExitCode
	var o = O.create()
	print("{o.build("ab")}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:22:13: argument type mismatch for 's': expected 'String', got 'type parameter': a generic body is compiled ONCE, against the declaration view, so a type parameter is an opaque machine word here and nothing has fixed what it points at — this is refused even where every 'with' in the program binds it to that very type. Declare the place at the type parameter too, or make the call from a concrete instantiation, where the type argument is known
```

<!-- test: error.opaque-type-parameter-returned-at-a-concrete-aggregate-return -->
Returning a `T` from a function declared to return a `String` is refused as a type mismatch, whatever the instantiations are. Declare the result at the type parameter too (`returns T`), and the program compiles.
```maxon
typealias Integer = int(i64.min to i64.max)

type Outer uses T
	var n as Integer

	static function pick(t T) returns String
		return t
	end 'pick'

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Outer'

typealias O = Outer with Integer

function main() returns ExitCode
	print("{O.pick(42)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:8:3: Cannot return 'type parameter' from function declared to return 'String'
```

<!-- test: error.opaque-type-parameter-at-a-boxed-union-argument-explains-itself -->
A boxed union formal is refused as the case above is, and quotes the same explanation: one fault gets one explanation whenever the argument is the type parameter.
```maxon
typealias Integer = int(i64.min to i64.max)

union Message
	silent
	text(body String)
end 'Message'

function takeMsg(m Message) returns Integer
	return match m 'm'
		silent gives 1
		text(b) gives b.count()
	end 'm'
end 'takeMsg'

type Outer uses T
	var n as Integer

	function build(t T) returns Integer
		return takeMsg(t) + n
	end 'build'

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Outer'

typealias O = Outer with Integer

function main() returns ExitCode
	var o = O.create()
	print("{o.build(42)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:20:10: argument type mismatch for 'm': expected 'Message', got 'type parameter': a generic body is compiled ONCE, against the declaration view, so a type parameter is an opaque machine word here and nothing has fixed what it points at — this is refused even where every 'with' in the program binds it to that very type. Declare the place at the type parameter too, or make the call from a concrete instantiation, where the type argument is known
```

<!-- test: error.concrete-value-passed-to-a-type-parameter-parameter -->
The mirror of `error.opaque-field-write-in-the-shared-body-refuses-a-concrete-value`, one door along: a concrete `Label` handed to a parameter the generic body declares as `T`. Both are the same rule: a `T` place is opaque inside the body. The refusal is of a value whose type is concrete meeting the parameter's own `T`; an instance that binds `T` to a concrete type accepts it.
```maxon
typealias Num = int(i64.min to i64.max)

type Label
	export let n as Num

	static function create(n Num) returns Self
		return Self{n: n}
	end 'create'
end 'Label'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'

	function put(v T) returns T where T implements Copyable
		return v.clone()
	end 'put'

	function clobber() returns T
		return put(Label.create(77))
	end 'clobber'
end 'Box'

typealias NumBox = Box with Num

function main() returns ExitCode
	var b = NumBox.create(1)
	return try b.clobber() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: <fragment>:24:10: argument type mismatch for 'v': expected 'T', got 'Label': one body serves every instantiation, so a concrete type named here is claimed of every 'with' in the program — true of at most one of them. Pass a value of the parameter's own type, or make the call from a concrete instantiation, where the type argument is known
```

<!-- test: error.a-nested-datatype-is-refused-rather-than-instantiated-forever -->
```maxon
typealias Val = int(i64.min to i64.max)

type Pair uses A, B
	export var a as A
	export var b as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'
end 'Pair'

type Nest uses T
	export typealias Doubled = Pair with (T, T)
	export typealias Deeper = Nest with Doubled
	export var v as T
	var deeper as Deeper

	static function create(v T, deeper Deeper) returns Self
		return Self{v: v, deeper: deeper}
	end 'create'
end 'Nest'

typealias ValNest = Nest with Val

function peek(n ValNest) returns Val
	return n.v
end 'peek'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3184: specs/generic-types/error.a-nested-datatype-is-refused-rather-than-instantiated-forever.maxon:17:16: field 'deeper' of generic type 'Nest' is declared 'Nest.Deeper', which holds 'Nest' again over a type built from its own type parameters: instantiating it would nest without end. Declare the field over the type's own parameters, or remove the recursion
```

<!-- test: error.a-wrong-arity-instance-inside-a-field-reports-the-arity-error -->
```maxon
type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

type Box uses V
	export var v as V
end 'Box'

type Cell uses U
	typealias PairU = Pair with U
	export var p as PairU
end 'Cell'

type Holder uses T
	typealias BoxT = Box with T
	typealias CellBox = Cell with BoxT
	export var c as CellBox
end 'Holder'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/generic-types/error.a-wrong-arity-instance-inside-a-field-reports-the-arity-error.maxon:12:20: 'Pair' declares 2 type parameter(s) and is given 1: write 'Pair with (A, B)'
```

<!-- test: error.a-wrong-arity-alias-in-a-type-reports-the-arity-error-instead-of-panicking -->
`Bad` gives `Pair` one type argument for its two parameters. The alias is refused where it is written, and a function
that returns it is a consequence of that refusal: the compiler reports E2056 and does not build an instance of `Pair`
with one argument.
```maxon
type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

type Holder
	typealias Bad = Pair with ExitCode

	static function create() returns Bad
		panic("never built")
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/generic-types/error.a-wrong-arity-alias-in-a-type-reports-the-arity-error-instead-of-panicking.maxon:8:18: 'Pair' declares 2 type parameter(s) and is given 1: write 'Pair with (A, B)'
```

<!-- test: error.a-wrong-arity-alias-field-read-reports-only-the-arity-error -->
A field read of a value whose type is the refused alias is a consequence of the same E2056: the compiler reports it
alone and does not add that the base type is not declared.
```maxon
type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

type Holder
	typealias Bad = Pair with ExitCode

	static function create() returns Bad
		panic("never built")
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	return h.first
end 'main'
```
```maxoncstderr
error E2056: specs/generic-types/error.a-wrong-arity-alias-field-read-reports-only-the-arity-error.maxon:8:18: 'Pair' declares 2 type parameter(s) and is given 1: write 'Pair with (A, B)'
```

<!-- test: error.a-wrong-arity-alias-field-read-in-a-generic-body-still-reports-the-arity-error -->
A refusal inside a generic function body fails the whole file, so the arity error recorded at the `typealias` is the
only report the file has: the field read that follows from it is not reported, and the arity error is.
```maxon
type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

typealias Bad = Pair with ExitCode

function make() returns Bad
	panic("never built")
end 'make'

function peek(x T) uses T returns ExitCode
	return make().first
end 'peek'

function main() returns ExitCode
	return peek(1 as ExitCode)
end 'main'
```
```maxoncstderr
error E2056: specs/generic-types/error.a-wrong-arity-alias-field-read-in-a-generic-body-still-reports-the-arity-error.maxon:7:17: 'Pair' declares 2 type parameter(s) and is given 1: write 'Pair with (A, B)'
```

<!-- test: error.a-wrong-arity-extension-alias-every-conformer-overrides-still-reports-the-arity-error -->
An interface extension's alias is refused for its arity where it is written, even when every conformer declares its
own member of that name and so the extension's alias is never what a conformer reads.
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

interface Container uses Item
	function only() returns Item
end 'Container'

extension Container
	export typealias Pairs = Pair with Item
end 'Container'

type Bag implements Container with Integer
	export typealias Pairs = Array with Integer
	export var value as Integer

	static function create(v Integer) returns Self
		return Self{value: v}
	end 'create'

	function only() returns Integer
		return self.value
	end 'only'
end 'Bag'

function main() returns ExitCode
	let b = Bag.create(3)
	return try (b.only() - 3) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2056: specs/generic-types/error.a-wrong-arity-extension-alias-every-conformer-overrides-still-reports-the-arity-error.maxon:14:27: 'Pair' declares 2 type parameter(s) and is given 1: write 'Pair with (A, B)'
```

<!-- test: error.a-wrong-arity-alias-in-a-conditional-extension-no-conformer-meets-reports-the-arity-error -->
The same refusal when the alias sits in a conditional extension whose `where` clause no conformer meets: the alias is
judged where it is written, whether or not any conformer ever reads it.
```maxon
typealias Integer = int(i64.min to i64.max)

type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

interface Container uses Item
	function only() returns Item
end 'Container'

extension Container where Item implements Comparable
	export typealias Pairs = Pair with Item
end 'Container'

type Thing
	export var n as Integer

	static function create(v Integer) returns Self
		return Self{n: v}
	end 'create'
end 'Thing'

type Bag implements Container with Thing
	export var value as Thing

	static function create(v Thing) returns Self
		return Self{value: v.clone()}
	end 'create'

	function only() returns Thing
		return self.value.clone()
	end 'only'
end 'Bag'

function main() returns ExitCode
	let b = Bag.create(Thing.create(3))
	return try (b.only().n - 3) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2056: specs/generic-types/error.a-wrong-arity-alias-in-a-conditional-extension-no-conformer-meets-reports-the-arity-error.maxon:14:27: 'Pair' declares 2 type parameter(s) and is given 1: write 'Pair with (A, B)'
```

<!-- test: error.a-wrong-arity-alias-in-an-extension-of-an-interface-nothing-implements-reports-the-arity-error -->
The same refusal when nothing implements the extended interface at all.
```maxon
type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

interface Container uses Item
	function only() returns Item
end 'Container'

extension Container
	export typealias Pairs = Pair with Item
end 'Container'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/generic-types/error.a-wrong-arity-alias-in-an-extension-of-an-interface-nothing-implements-reports-the-arity-error.maxon:12:27: 'Pair' declares 2 type parameter(s) and is given 1: write 'Pair with (A, B)'
```

<!-- test: error.a-wrong-arity-top-level-alias-used-by-a-function-reports-the-arity-error-instead-of-panicking -->
The same refusal for a top-level alias: the arity error is reported when a function returns the alias and `main` binds
its result, exactly as when nothing names the alias.
```maxon
type Pair uses A, B
	export var first as A
	export var second as B
end 'Pair'

typealias Bad = Pair with ExitCode

function create() returns Bad
	panic("never built")
end 'create'

function main() returns ExitCode
	let h = create()
	return 0
end 'main'
```
```maxoncstderr
error E2056: specs/generic-types/error.a-wrong-arity-top-level-alias-used-by-a-function-reports-the-arity-error-instead-of-panicking.maxon:7:17: 'Pair' declares 2 type parameter(s) and is given 1: write 'Pair with (A, B)'
```

<!-- test: a-nested-datatype-through-a-function-typed-field-compiles -->
```maxon
public typealias Val = int(i64.min to i64.max)

public type Pair uses A, B
	export var a as A
	export var b as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'
end 'Pair'

public type Nest uses T
	export typealias Doubled = Pair with (T, T)
	export typealias Deeper = Nest with Doubled
	export typealias Grow = function(Deeper) returns Val
	export var v as T
	var f as Grow

	static function create(v T, consumes f Grow) returns Self where T implements Copyable
		return Self{v: v.clone(), f: f}
	end 'create'
end 'Nest'

public typealias ValNest = Nest with Val

public function peek(n ValNest) returns Val
	return n.v
end 'peek'

function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-closure-is-accepted-by-a-function-type-over-a-nested-datatype -->
```maxon
typealias Val = int(i64.min to i64.max)

type Pair uses A, B
	export var a as A
	export var b as B

	static function create(a A, b B) returns Self where A implements Copyable, B implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'
end 'Pair'

type Nest uses T
	export typealias Doubled = Pair with (T, T)
	export typealias Deeper = Nest with Doubled
	export typealias Grow = function(Deeper) returns Val
	export var v as T
	var f as Grow

	static function create(v T, consumes f Grow) returns Self where T implements Copyable
		return Self{v: v.clone(), f: f}
	end 'create'
end 'Nest'

typealias ValNest = Nest with Val

function main() returns ExitCode
	let n = ValNest.create(7, f: function(_) gives 0)
	return try n.v as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: an-array-literal-takes-its-element-type-from-a-static-call-through-a-generic-alias -->
```maxon
typealias Octet = int(0 to 255)

type Bag uses T
	export typealias Items = Array with T

	static function first(items Items) returns T where T implements Copyable
		return try items.get(0).clone() otherwise panic("empty")
	end 'first'
end 'Bag'

typealias OctetBag = Bag with Octet

function main() returns ExitCode
	let head = OctetBag.first([7, 8, 9])
	return head as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: error.a-closure-over-a-nested-alias-of-an-unfixed-type-parameter-is-not-typed -->
```maxon
typealias Val = int(i64.min to i64.max)

type Pair uses A, B
	export var a as A
	export var b as B
end 'Pair'

type Nest uses T
	export typealias Doubled = Pair with (T, T)
	export typealias Deeper = Nest with Doubled
	export typealias Grow = function(Deeper) returns Val
	export var v as T
	var f as Grow

	static function create(v T, consumes f Grow) returns Self where T implements Copyable
		return Self{v: v.clone(), f: f}
	end 'create'
end 'Nest'

function main() returns ExitCode
	let n = Nest.create(7, f: function(_) gives 0)
	return n.v as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/generic-types/error.a-closure-over-a-nested-alias-of-an-unfixed-type-parameter-is-not-typed.maxon:22:37: the closure parameter '_' has no type, which only a closure written where a function type is expected may leave out; write it: 'function(_ Count) gives ...'
```

<!-- test: error.mutually-recursive-generics-growing-through-another-base -->
```maxon
typealias Val = int(i64.min to i64.max)

type Pair uses L, R
	export var l as L
	export var r as R
end 'Pair'

type A uses T
	export typealias Doubled = Pair with (T, T)
	export typealias Next = B with Doubled
	export var v as T
	export var next as Next
end 'A'

type B uses U
	export typealias Back = A with U
	export var back as Back
end 'B'

typealias ValA = A with Val

function peek(n ValA) returns Val
	return n.v
end 'peek'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3184: specs/generic-types/error.mutually-recursive-generics-growing-through-another-base.maxon:13:21: field 'next' of generic type 'A' is declared 'A.Next', which holds 'A' again over a type built from its own type parameters: instantiating it would nest without end. Declare the field over the type's own parameters, or remove the recursion
```

<!-- test: error.mutually-recursive-generics-growing-through-another-base-across-files -->
```maxon
// --- file: grows.maxon
export typealias Val = int(i64.min to i64.max)

export type Pair uses L, R
	export var l as L
	export var r as R
end 'Pair'

export type A uses T
	export typealias Doubled = Pair with (T, T)
	export typealias Next = B with Doubled
	export var v as T
	export var next as Next
end 'A'

// --- file: main.maxon
export type B uses U
	export typealias Back = A with U
	export var back as Back
end 'B'

typealias ValA = A with Val

function peek(n ValA) returns Val
	return n.v
end 'peek'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3184: specs/generic-types/error.mutually-recursive-generics-growing-through-another-base-across-files.maxon:14:21: field 'next' of generic type 'A' is declared 'A.Next', which holds 'A' again over a type built from its own type parameters: instantiating it would nest without end. Declare the field over the type's own parameters, or remove the recursion
```

<!-- test: error.generic-value-passed-at-two-consuming-arguments -->
A value of a type parameter handed to two parameters that each keep it would be released twice, so the second argument is refused: it names a value the first already gave away.
```maxon
type DPair uses T
	export var a as T
	export var b as T

	static function create(consumes a T, consumes b T) returns Self
		return Self{a: a, b: b}
	end 'create'

	static function echo(consumes v T) returns T
		return v
	end 'echo'

	static function twice(consumes v T) returns Self
		let w = DPair.echo(v)
		return DPair.create(w, b: w)
	end 'twice'
end 'DPair'

typealias StrDPair = DPair with String

function main() returns ExitCode
	let p = StrDPair.twice("{7}")
	print("{p.a}")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:29: use of moved value 'w': its ownership moved to parameter 'a'
```

<!-- test: a-generic-factory-builds-two-records-from-one-managed-argument -->
Each record a generic factory builds from its `T` argument holds a reference of its own: dropping one record leaves
the string the other holds readable, and the leak gate is clean.
```maxon
type Box uses T
	var v as T
	typealias Peers = Array with Self

	static function twice(v T) returns Peers where T implements Copyable
		var out = Peers.create(0)
		out.push(Self{v: v.clone()})
		out.push(Self{v: v.clone()})
		return out
	end 'twice'

	function held() returns T where T implements Copyable
		return self.v.clone()
	end 'held'
end 'Box'

typealias TextBox = Box with String

function heapString(a String, b String) returns String
	var sb = ""
	sb = "{sb}{a}"
	sb = "{sb}{b}"
	return sb
end 'heapString'

function main() returns ExitCode
	var boxes = TextBox.twice(heapString("first payload ", b: "long enough to allocate"))
	let first = try boxes.pop() otherwise panic("one")
	_ = try boxes.pop() otherwise panic("two")
	let noise = heapString("overwrite payload ", b: "long enough to allocate xxxxxxxx")
	print("{first.held()}\n")
	print("{noise}\n")
	return 0
end 'main'
```
```stdout
first payload long enough to allocate
overwrite payload long enough to allocate xxxxxxxx
```
```exitcode
0
```

<!-- test: a-generic-factory-reads-its-argument-after-storing-it -->
A generic factory keeps its `T` argument readable after a record has stored it, as a concrete managed parameter
is, and returns the record without a leak.
```maxon
type Solo uses T where T implements Equatable
	var a as T

	static function create(item T) returns Self where T implements Copyable
		let built = Self{a: item.clone()}
		if built.sameAs(item) 'same'
			return built
		end 'same'
		panic("the stored value must equal the argument")
	end 'create'

	function sameAs(other T) returns bool
		return self.a.equals(other)
	end 'sameAs'

	function held() returns T where T implements Copyable
		return self.a.clone()
	end 'held'
end 'Solo'

function main() returns ExitCode
	let s = Solo.create("another label long enough to be a heap string")
	print(s.held())
	print("\n")
	return 0
end 'main'
```
```stdout
another label long enough to be a heap string
```
```exitcode
0
```

<!-- test: a-concrete-string-factory-builds-two-records-from-one-argument -->
The concrete twin of the two cases above: a `String` parameter stored into two fields, and read after it was
stored, behaves as the generic body does.
```maxon
type Pair
	export var a as String
	var b as String

	static function create(item String) returns Self
		return Self{a: item.clone(), b: item.clone()}
	end 'create'
end 'Pair'

type Solo
	export var a as String

	static function create(item String) returns Self
		let built = Self{a: item.clone()}
		print(item)
		return built
	end 'create'
end 'Solo'

function main() returns ExitCode
	let p = Pair.create("a label long enough to be a heap string")
	let s = Solo.create("another label long enough to be a heap string\n")
	print(p.a)
	print("\n")
	print(s.a)
	return 0
end 'main'
```
```stdout
another label long enough to be a heap string
a label long enough to be a heap string
another label long enough to be a heap string
```
```exitcode
0
```

<!-- test: a-throwing-generic-factory-releases-what-it-stored-before-it-throws -->
A generic factory that stores its `T` argument in a record and then throws releases the record's reference and its
own: nothing is left owned.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

type Box uses T
	var item as T
	var extra as Whole

	static function create(item T, extra Whole) returns Self throws StartError where T implements Copyable
		let built = Self{item: item.clone(), extra: extra}
		if built.extra < 0 'negative'
			throw StartError.refused
		end 'negative'
		return built
	end 'create'
end 'Box'

function main() returns ExitCode
	try Box.create("another label long enough to be a heap string", extra: -1) otherwise (e) 'failed'
		match e 'which'
			refused then print("refused\n")
		end 'which'
		return 0
	end 'failed'
	return 1
end 'main'
```
```stdout
refused
```
```exitcode
0
```

<!-- test: a-generic-factory-drops-an-argument-on-every-path-that-did-not-store-it -->
A generic factory that stores `item` on one branch and `spare` on the other drops whichever it did not store on
every path, whether it returns or throws. The same body over a `String` and over a promise leaks neither the
string nor the promise's green thread, on the path that stored the argument and on the path that did not.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

enum KeepError implements Error
	refused
end 'KeepError'

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

function longText(tag String) returns String
	var sb = ""
	sb = "{sb}{tag}"
	sb = "{sb} payload long enough to allocate"
	return sb
end 'longText'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T, consumes spare T, keep bool, refuse bool) returns Self throws KeepError
		if keep 'kept'
			let built = Self{slot: item, origin: 1}
			if refuse 'refusedKept'
				throw KeepError.refused
			end 'refusedKept'
			return built
		end 'kept'
		let fallback = Self{slot: spare, origin: 2}
		if refuse 'refusedFallback'
			throw KeepError.refused
		end 'refusedFallback'
		return fallback
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Holder'

typealias TextHolder = Holder with String

typealias PromiseHolder = Holder with IntPromise

function attemptText(keep bool, refuse bool) returns String
	let built = try TextHolder.create(longText("item"), spare: longText("spare"), keep: keep, refuse: refuse) otherwise return "refused"
	return "{built.slot} {built.source()}"
end 'attemptText'

function attemptPromise(keep bool, refuse bool) returns Whole
	let built = try PromiseHolder.create(async work(1), spare: async work(2), keep: keep, refuse: refuse) otherwise return 0
	return built.source()
end 'attemptPromise'

function main() returns ExitCode
	print("{attemptText(true, refuse: false)}\n")
	print("{attemptText(false, refuse: false)}\n")
	print("{attemptText(true, refuse: true)}\n")
	print("{attemptText(false, refuse: true)}\n")
	print("{attemptPromise(true, refuse: false)}\n")
	print("{attemptPromise(false, refuse: false)}\n")
	print("{attemptPromise(true, refuse: true)}\n")
	print("{attemptPromise(false, refuse: true)}\n")
	return 0
end 'main'
```
```stdout
item payload long enough to allocate 1
spare payload long enough to allocate 2
refused
refused
1
2
0
0
```
```exitcode
0
```

<!-- test: a-generic-factory-pushes-a-copy-of-a-type-parameter-argument-it-also-reassigns -->
A generic factory that copies its `T` parameter into a local it reassigns and pushes the local into an array it builds owns neither the
caller's cell nor a second reference to the pushed value: the caller's variable and the array each keep what
they hold, and the leak gate is clean.
```maxon
function longText(tag String) returns String
	var sb = ""
	sb = "{sb}{tag}"
	sb = "{sb} payload long enough to allocate"
	return sb
end 'longText'

type Hold uses U
	typealias Items = Array with U
	export var items as Items

	static function of(first U, replacement U, swap bool) returns Hold where U implements Copyable
		var xs = Items.create(0)
		var chosen = first.clone()
		if swap 'swapped'
			chosen = replacement.clone()
		end 'swapped'
		xs.push(chosen)
		return Hold{items: xs}
	end 'of'
end 'Hold'

typealias TextHold = Hold with String

function main() returns ExitCode
	let original = longText("original")
	let swapped = TextHold.of(original, replacement: longText("replacement"), swap: true)
	let other = longText("kept")
	let kept = TextHold.of(other, replacement: longText("unused"), swap: false)
	for s in swapped.items 'each'
		print("{s}\n")
	end 'each'
	for s in kept.items 'eachKept'
		print("{s}\n")
	end 'eachKept'
	return 0
end 'main'
```
```stdout
replacement payload long enough to allocate
kept payload long enough to allocate
```
```exitcode
0
```

<!-- test: a-concrete-factory-pushes-a-string-argument-it-also-reassigns -->
The concrete twin of the case above: a `mutable` `String` parameter that is reassigned and then pushed into an array the
factory builds, with the caller's variable and the array each keeping what they hold.
```maxon
function longText(tag String) returns String
	var sb = ""
	sb = "{sb}{tag}"
	sb = "{sb} payload long enough to allocate"
	return sb
end 'longText'

type Hold
	typealias Items = Array with String
	export var items as Items

	static function of(mutates first String, replacement String, swap bool) returns Hold
		var xs = Items.create(0)
		if swap 'swapped'
			first = replacement.clone()
		end 'swapped'
		xs.push(first.clone())
		return Hold{items: xs}
	end 'of'
end 'Hold'

function main() returns ExitCode
	var original = longText("original")
	let swapped = Hold.of(original, replacement: longText("replacement"), swap: true)
	var other = longText("kept")
	let kept = Hold.of(other, replacement: longText("unused"), swap: false)
	for s in swapped.items 'each'
		print("{s}\n")
	end 'each'
	for s in kept.items 'eachKept'
		print("{s}\n")
	end 'eachKept'
	return 0
end 'main'
```
```stdout
replacement payload long enough to allocate
kept payload long enough to allocate
```
```exitcode
0
```

<!-- test: a-generic-factory-drops-an-argument-stored-on-only-some-paths-into-a-join -->
A generic factory that stores `item` into a local record on one branch and goes on to the code both branches
share drops it on the path that skipped the store, whether the factory then returns or throws. The same body over
a `String` and over a promise leaks neither the string nor the promise's green thread.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

enum KeepError implements Error
	refused
end 'KeepError'

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

function longText(tag String) returns String
	var sb = ""
	sb = "{sb}{tag}"
	sb = "{sb} payload long enough to allocate"
	return sb
end 'longText'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole
	typealias Pieces = Array with Self

	static function create(consumes item T, consumes spare T, keep bool, refuse bool) returns Self throws KeepError
		var pieces = Pieces.create(0)
		var made = 2 as Whole
		if keep 'kept'
			pieces.push(Self{slot: item, origin: 1})
			made = 3
		end 'kept'
		if refuse 'refused'
			throw KeepError.refused
		end 'refused'
		return Self{slot: spare, origin: made}
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Holder'

typealias TextHolder = Holder with String

typealias PromiseHolder = Holder with IntPromise

function attemptText(keep bool, refuse bool) returns String
	let built = try TextHolder.create(longText("item"), spare: longText("spare"), keep: keep, refuse: refuse) otherwise return "refused"
	return "{built.slot} {built.source()}"
end 'attemptText'

function attemptPromise(keep bool, refuse bool) returns Whole
	let built = try PromiseHolder.create(async work(1), spare: async work(2), keep: keep, refuse: refuse) otherwise return 0
	return built.source()
end 'attemptPromise'

function main() returns ExitCode
	print("{attemptText(true, refuse: false)}\n")
	print("{attemptText(false, refuse: false)}\n")
	print("{attemptText(true, refuse: true)}\n")
	print("{attemptText(false, refuse: true)}\n")
	print("{attemptPromise(true, refuse: false)}\n")
	print("{attemptPromise(false, refuse: false)}\n")
	print("{attemptPromise(true, refuse: true)}\n")
	print("{attemptPromise(false, refuse: true)}\n")
	return 0
end 'main'
```
```stdout
spare payload long enough to allocate 3
spare payload long enough to allocate 2
refused
refused
3
2
0
0
```
```exitcode
0
```

<!-- test: a-generic-factory-drops-an-argument-stored-in-a-loop-only-when-it-breaks -->
A generic factory that stores `item` in a loop only on the iteration that breaks drops it when the loop runs out
instead, with the record it stored beforehand released either way. The same body over a `String` and over a
promise leaks neither.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

function longText(tag String) returns String
	var sb = ""
	sb = "{sb}{tag}"
	sb = "{sb} payload long enough to allocate"
	return sb
end 'longText'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T, consumes spare T, stopAt Whole) returns Self
		var found = Self{slot: spare, origin: 0}
		var round = 1 as Whole
		while round < 4 'scan'
			if round == stopAt 'hit'
				found = Self{slot: item, origin: round}
				break
			end 'hit'
			round = round + 1
		end 'scan'
		return found
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Holder'

typealias TextHolder = Holder with String

typealias PromiseHolder = Holder with IntPromise

function attemptText(stopAt Whole) returns String
	let built = TextHolder.create(longText("item"), spare: longText("spare"), stopAt: stopAt)
	return "{built.slot} {built.source()}"
end 'attemptText'

function attemptPromise(stopAt Whole) returns Whole
	let built = PromiseHolder.create(async work(1), spare: async work(2), stopAt: stopAt)
	return built.source()
end 'attemptPromise'

function main() returns ExitCode
	print("{attemptText(2)}\n")
	print("{attemptText(9)}\n")
	print("{attemptPromise(2)}\n")
	print("{attemptPromise(9)}\n")
	return 0
end 'main'
```
```stdout
item payload long enough to allocate 2
spare payload long enough to allocate 0
2
0
```
```exitcode
0
```

<!-- test: a-generic-factory-instantiated-only-at-a-promise-drops-it-when-it-throws-first -->
A generic factory instantiated at a promise alone, with no managed instantiation beside it, drops the promise it
was handed on the path that throws before storing it, and keeps it in the record on the path that stores it.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

enum KeepError implements Error
	refused
end 'KeepError'

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T, refuse bool) returns Self throws KeepError
		if refuse 'refused'
			throw KeepError.refused
		end 'refused'
		return Self{slot: item, origin: 1}
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Holder'

typealias PromiseHolder = Holder with IntPromise

function attempt(refuse bool) returns Whole
	let built = try PromiseHolder.create(async work(1), refuse: refuse) otherwise return 0
	return built.source()
end 'attempt'

function main() returns ExitCode
	print("{attempt(false)}\n")
	print("{attempt(true)}\n")
	return 0
end 'main'
```
```stdout
1
0
```
```exitcode
0
```

<!-- test: a-generic-factory-stores-a-copy-of-a-type-parameter-argument-it-also-reassigns -->
A generic factory that copies its `T` parameter into a local it reassigns and then stores the local in the record it builds leaves the caller's
variable and the record each holding their own reference, and the leak gate is clean.
```maxon
function longText(tag String) returns String
	var sb = ""
	sb = "{sb}{tag}"
	sb = "{sb} payload long enough to allocate"
	return sb
end 'longText'

type Wrap uses U
	export var item as U

	static function of(first U, replacement U, swap bool) returns Wrap where U implements Copyable
		var chosen = first.clone()
		if swap 'swapped'
			chosen = replacement.clone()
		end 'swapped'
		return Wrap{item: chosen}
	end 'of'
end 'Wrap'

typealias TextWrap = Wrap with String

function main() returns ExitCode
	let original = longText("original")
	let swapped = TextWrap.of(original, replacement: longText("replacement"), swap: true)
	let other = longText("kept")
	let kept = TextWrap.of(other, replacement: longText("unused"), swap: false)
	print("{swapped.item}\n")
	print("{kept.item}\n")
	print("{original}\n")
	print("{other}\n")
	return 0
end 'main'
```
```stdout
replacement payload long enough to allocate
kept payload long enough to allocate
original payload long enough to allocate
kept payload long enough to allocate
```
```exitcode
0
```

<!-- test: a-string-only-generic-factory-stores-its-argument-in-every-loop-iteration -->
A generic factory whose type parameter no instantiation fills with a promise stores its `T` argument on every
iteration of a loop, as the same body over a `String` does: each store holds its own reference, the record the
loop leaves holds the last, and the leak gate is clean.
```maxon
typealias Whole = int(i64.min to i64.max)

function longText(tag String) returns String
	var sb = ""
	sb = "{sb}{tag}"
	sb = "{sb} payload long enough to allocate"
	return sb
end 'longText'

type Holder uses T
	public var slot as T
	var origin as Whole

	static function create(item T, spare T, n Whole) returns Self where T implements Copyable
		var found = Self{slot: spare.clone(), origin: 0}
		var round = 0 as Whole
		while round < n 'scan'
			found = Self{slot: item.clone(), origin: round + 1}
			round = round + 1
		end 'scan'
		return found
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Holder'

typealias TextHolder = Holder with String

function attemptText(n Whole) returns String
	let built = TextHolder.create(longText("item"), spare: longText("spare"), n: n)
	return "{built.slot} {built.source()}"
end 'attemptText'

function main() returns ExitCode
	print("{attemptText(0)}\n")
	print("{attemptText(2)}\n")
	return 0
end 'main'
```
```stdout
spare payload long enough to allocate 0
item payload long enough to allocate 2
```
```exitcode
0
```

<!-- test: a-string-only-generic-factory-reads-its-argument-through-a-closure -->
The same body over a `String` alone captures its `T` argument in a closure and hands it back, on the path that
stores the result and on the path that does not, without a leak.
```maxon
typealias Whole = int(i64.min to i64.max)

function longText(tag String) returns String
	var sb = ""
	sb = "{sb}{tag}"
	sb = "{sb} payload long enough to allocate"
	return sb
end 'longText'

type Holder uses T
	public var slot as T
	var origin as Whole

	static function create(item T, spare T, keep bool) returns Self where T implements Copyable
		let f = function() gives item.clone()
		if keep 'kept'
			return Self{slot: f(), origin: 1}
		end 'kept'
		return Self{slot: spare.clone(), origin: 2}
	end 'create'
end 'Holder'

typealias TextHolder = Holder with String

function main() returns ExitCode
	let a = TextHolder.create(longText("item"), spare: longText("spare"), keep: true)
	let b = TextHolder.create(longText("item"), spare: longText("spare"), keep: false)
	print("{a.slot}\n{b.slot}\n")
	return 0
end 'main'
```
```stdout
item payload long enough to allocate
spare payload long enough to allocate
```
```exitcode
0
```

<!-- test: error.a-generic-factory-over-a-promise-stores-its-argument-in-a-loop -->
A generic body means what it means at a concrete type: a `T` argument stored on every iteration of a loop is refused as moved in an earlier iteration, whichever type `T` is.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T, consumes spare T, n Whole) returns Self
		var found = Self{slot: spare, origin: 0}
		var round = 0 as Whole
		while round < n 'scan'
			found = Self{slot: item, origin: try round + 1 otherwise panic("out of range")}
			round = try round + 1 otherwise panic("out of range")
		end 'scan'
		return found
	end 'create'
end 'Holder'

typealias PromiseHolder = Holder with IntPromise

function main() returns ExitCode
	let built = PromiseHolder.create(async work(1), spare: async work(2), n: 1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:23: use of moved value 'item': it was moved in an earlier iteration of this loop
```

<!-- test: error.a-concrete-factory-stores-a-promise-argument-in-a-loop -->
The concrete twin of the case above, refused with the same sentence.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

type Holder
	public var slot as IntPromise
	var origin as Whole

	static function create(consumes item IntPromise, consumes spare IntPromise, n Whole) returns Self
		var found = Self{slot: spare, origin: 0}
		var round = 0 as Whole
		while round < n 'scan'
			found = Self{slot: item, origin: round + 1}
			round = round + 1
		end 'scan'
		return found
	end 'create'
end 'Holder'

function main() returns ExitCode
	let built = Holder.create(async work(1), spare: async work(2), n: 1)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:23: use of moved value 'item': it was moved in an earlier iteration of this loop
```

<!-- test: error.a-generic-factory-over-a-promise-stores-its-argument-twice -->
A `T` argument stored in two records is refused when some instantiation of `T` is a promise, as a promise
parameter stored twice is: a green thread has one owner.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T) returns Self
		let first = Self{slot: item, origin: 1}
		return Self{slot: item, origin: try first.origin + 1 otherwise panic("out of range")}
	end 'create'
end 'Holder'

typealias PromiseHolder = Holder with IntPromise

function main() returns ExitCode
	let built = PromiseHolder.create(async work(1))
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:21: use of moved value 'item': its ownership moved to field 'slot'
```

<!-- test: error.a-concrete-factory-stores-a-promise-argument-twice -->
The concrete twin of the case above, refused with the same sentence.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

type Holder
	public var slot as IntPromise
	var origin as Whole

	static function create(consumes item IntPromise) returns Self
		let first = Self{slot: item, origin: 1}
		return Self{slot: item, origin: try first.origin + 1 otherwise panic("out of range")}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let built = Holder.create(async work(1))
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/generic-types/error.a-concrete-factory-stores-a-promise-argument-twice.maxon:17:21: use of moved value 'item': its ownership moved to field 'slot'
```

<!-- test: error.a-generic-factory-over-a-promise-hands-its-argument-back-through-a-closure -->
A `T` argument captured by a closure that gives it away is refused when some instantiation of `T` is a promise,
as a captured promise is: the closure owns its capture and its body may run any number of times.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T, consumes spare T, keep bool) returns Self
		let f = function() gives item
		if keep 'kept'
			return Self{slot: f(), origin: 1}
		end 'kept'
		return Self{slot: spare, origin: 2}
	end 'create'
end 'Holder'

typealias PromiseHolder = Holder with IntPromise

function main() returns ExitCode
	let built = PromiseHolder.create(async work(1), spare: async work(2), keep: false)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:16:28: 'item' is borrowed, not owned, so it cannot be moved into the return value; 'T' cannot be copied (the type parameter 'T' is not known to be Copyable); add the bound 'where T implements Copyable', then use 'item.clone()' to give it its own copy, or move the whole value instead of copying it
```

<!-- test: error.a-factory-reached-through-an-alias-at-the-enclosing-parameter-stores-a-promise-twice -->
A promise reaches a generic body only through an alias: `Holder with U` inside `Outer uses U`, with `Holder` never written at a promise and no field of `Outer` holding one. Its factory storing the `T` argument twice is refused with the sentence the same factory gets when `Holder` is written at the promise.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T) returns Self
		let first = Self{slot: item, origin: 1}
		return Self{slot: item, origin: try first.origin + 1 otherwise panic("out of range")}
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Holder'

type Outer uses U where U implements Droppable
	typealias Inner = Holder with U
	public var count as Whole

	static function build(consumes item U) returns Self
		let made = Inner.create(item)
		return Self{count: made.source()}
	end 'build'
end 'Outer'

typealias PromiseOuter = Outer with IntPromise

function main() returns ExitCode
	let built = PromiseOuter.build(async work(1))
	print("{built.count}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:21: use of moved value 'item': its ownership moved to field 'slot'
```

<!-- test: error.a-factory-reached-through-an-alias-at-the-enclosing-parameter-stores-a-promise-in-a-loop -->
The same through the alias, with the argument stored on every iteration of a loop: it was moved in an earlier iteration, as the factory written at the promise is refused.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T, consumes spare T, n Whole) returns Self
		var found = Self{slot: spare, origin: 0}
		var round = 0 as Whole
		while round < n 'scan'
			found = Self{slot: item, origin: try round + 1 otherwise panic("out of range")}
			round = try round + 1 otherwise panic("out of range")
		end 'scan'
		return found
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Holder'

type Outer uses U where U implements Droppable
	typealias Inner = Holder with U
	public var count as Whole

	static function build(consumes item U, consumes spare U) returns Self
		let made = Inner.create(item, spare: spare, n: 1)
		return Self{count: made.source()}
	end 'build'
end 'Outer'

typealias PromiseOuter = Outer with IntPromise

function main() returns ExitCode
	let built = PromiseOuter.build(async work(1), spare: async work(2))
	print("{built.count}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:23: use of moved value 'item': it was moved in an earlier iteration of this loop
```

<!-- test: a-factory-reached-through-a-declaration-view-of-a-string-stores-its-argument-twice-and-in-a-loop -->
The same two factories reached through the same view at a `String` store their argument twice and on every
iteration, as the bodies over a `String` do, and the leak gate is clean.
```maxon
typealias Whole = int(i64.min to i64.max)

function longText(tag String) returns String
	var sb = ""
	sb = "{sb}{tag}"
	sb = "{sb} payload long enough to allocate"
	return sb
end 'longText'

type Twice uses T
	public var slot as T
	var origin as Whole

	static function create(item T) returns Self where T implements Copyable
		let first = Self{slot: item.clone(), origin: 1}
		return Self{slot: item.clone(), origin: try first.origin + 1 otherwise panic("out of range")}
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Twice'

type Looped uses T
	public var slot as T
	var origin as Whole

	static function create(item T, spare T, n Whole) returns Self where T implements Copyable
		var found = Self{slot: spare.clone(), origin: 0}
		var round = 0 as Whole
		while round < n 'scan'
			found = Self{slot: item.clone(), origin: round + 1}
			round = round + 1
		end 'scan'
		return found
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Looped'

type Outer uses U
	typealias InnerTwice = Twice with U
	typealias InnerLooped = Looped with U
	public var count as Whole

	static function build(item U, spare U) returns Self where U implements Copyable
		let twice = InnerTwice.create(item)
		let looped = InnerLooped.create(item, spare: spare, n: 2)
		return Self{count: try twice.source() + looped.source() otherwise panic("out of range")}
	end 'build'
end 'Outer'

typealias TextOuter = Outer with String

function main() returns ExitCode
	let built = TextOuter.build(longText("item"), spare: longText("spare"))
	print("{built.count}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: error.a-factory-reached-through-a-ring-of-flipped-aliases-stores-a-promise-twice -->
A promise reaches a generic body only around a ring: `RingLeft` and `RingRight` name each other at `(V, U)`, and `Holder with U` inside `RingLeft` is a promise only because `main` names `RingRight` with the promise second. Its factory storing the `T` argument twice is refused with the sentence the same factory gets when `Holder` is written at the promise.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T) returns Self
		let first = Self{slot: item, origin: 1}
		return Self{slot: item, origin: try first.origin + 1 otherwise panic("out of range")}
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Holder'

type RingLeft uses U, V where U implements Droppable, V implements Droppable
	typealias Inner = Holder with U
	typealias Across = RingRight with (V, U)
	public var count as Whole

	static function build(consumes item U, consumes other V, deep bool) returns Self
		if deep 'turn'
			let turned = Across.build(other, other: item, deep: false)
			return Self{count: turned.count}
		end 'turn'
		let made = Inner.create(item)
		return Self{count: made.source()}
	end 'build'
end 'RingLeft'

type RingRight uses U, V where U implements Droppable, V implements Droppable
	typealias Across = RingLeft with (V, U)
	public var count as Whole

	static function build(consumes item U, consumes other V, deep bool) returns Self
		let turned = Across.build(other, other: item, deep: deep)
		return Self{count: turned.count}
	end 'build'
end 'RingRight'

typealias PromiseRight = RingRight with (Whole, IntPromise)

function main() returns ExitCode
	let built = PromiseRight.build(1, other: async work(1), deep: false)
	print("{built.count}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:21: use of moved value 'item': its ownership moved to field 'slot'
```

<!-- test: error.a-factory-reached-through-a-ring-of-flipped-aliases-in-another-file-stores-a-promise-twice -->
The same ring with the promise named only in a second file: the generics' file names no promise, and the refusal still lands on the factory's second store.
```maxon
// --- file: a_generics.maxon
typealias Whole = int(i64.min to i64.max)

type Holder uses T where T implements Droppable
	public var slot as T
	var origin as Whole

	static function create(consumes item T) returns Self
		let first = Self{slot: item, origin: 1}
		return Self{slot: item, origin: try first.origin + 1 otherwise panic("out of range")}
	end 'create'

	function source() returns Whole
		return self.origin
	end 'source'
end 'Holder'

type RingLeft uses U, V where U implements Droppable, V implements Droppable
	typealias Inner = Holder with U
	typealias Across = RingRight with (V, U)
	public var count as Whole

	static function build(consumes item U, consumes other V, deep bool) returns Self
		if deep 'turn'
			let turned = Across.build(other, other: item, deep: false)
			return Self{count: turned.count}
		end 'turn'
		let made = Inner.create(item)
		return Self{count: made.source()}
	end 'build'
end 'RingLeft'

type RingRight uses U, V where U implements Droppable, V implements Droppable
	typealias Across = RingLeft with (V, U)
	public var count as Whole

	static function build(consumes item U, consumes other V, deep bool) returns Self
		let turned = Across.build(other, other: item, deep: deep)
		return Self{count: turned.count}
	end 'build'
end 'RingRight'
// --- file: b_use.maxon
typealias IntPromise = Promise with Whole

function work(n Whole) returns Whole
	Scheduler.yield()
	return n
end 'work'

typealias PromiseRight = RingRight with (Whole, IntPromise)

function main() returns ExitCode
	let built = PromiseRight.build(1, other: async work(1), deep: false)
	print("{built.count}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:11:21: use of moved value 'item': its ownership moved to field 'slot'
```

<!-- test: error.a-field-reaching-its-owner-through-a-held-container-nests-without-end -->
`Nest.kids` holds an array of `Nest` over a type built from `U`, which no value of `U` is stored in; the instances are laid out all the same, so the nesting never ends.

```maxon
typealias Tally = int(0 to u64.max)

type Cell uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Cell'

type Nest uses T, U
	typealias Kid = Nest with (T, Cell with U)
	typealias Kids = Array with Kid
	export let item as T
	export let kids as Kids

	static function create(item T) returns Self
		return Self{item: item, kids: Kids.create(0)}
	end 'create'
end 'Nest'

typealias TallyNest = Nest with (Tally, Tally)

function main() returns ExitCode
	let n = TallyNest.create(1)
	print("{n.item} {n.kids.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3184: <fragment>:16:21: field 'kids' of generic type 'Nest' is declared 'Nest.Kids', which holds 'Nest' again over a type built from its own type parameters: instantiating it would nest without end. Declare the field over the type's own parameters, or remove the recursion
```

<!-- test: error.an-unknown-base-with-an-argument-is-an-unknown-type-wherever-it-is-written -->
A name that no declaration gives is an unknown type whatever follows it: the base of `Base with Args` is judged as a bare type name
is, first, and `E2055` is for a base that resolves and declares no type parameters. The same holds at a typealias, a field, a
variable's annotation and a cast.
```maxon
typealias Chain = Foo with String

type Holder
	var field as Foo with String
end 'Holder'

function main() returns ExitCode
	var local as Bar with String
	let cast = 1 as Baz with String
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:2:19: Unknown type 'Foo'
error E3011: <fragment>:5:15: Unknown type 'Foo'
error E3011: <fragment>:9:15: Unknown type 'Bar'
error E3011: <fragment>:10:15: Unknown type 'Baz'
```

<!-- test: error.an-unknown-base-with-an-argument-in-a-body-is-an-unknown-type -->
The bodies are checked once the declarations are sound, so the same refusal at a variable's annotation and a cast stands alone.
```maxon
function main() returns ExitCode
	var local as Bar with String
	let cast = 1 as Baz with String
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:3:15: Unknown type 'Bar'
error E3011: <fragment>:4:15: Unknown type 'Baz'
```
