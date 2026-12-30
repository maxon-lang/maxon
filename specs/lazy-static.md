---
feature: lazy-static
status: experimental
keywords: [static, let, initializer, before-main, struct-literal]
category: language
---

# Static Initializers — the VALUE half

## Documentation

A `static let` is initialized by a constant, an array literal, a collection conversion, or a struct literal of
the type whose body declares it. An initializer calls nothing but a literal factory (a static `create`-style function whose body is one
`return Self{...}`), `create` of an Array or a FixedArray, or a case of a union: any other call is E3220, so write a literal, or build the value where it is used. The cases here pin the VALUE every such initializer leaves in its slot;
`specs/lazy-static-observable.md` pins what a value cannot show, and the one exception to a slot being kept: a
standard-library static that nothing reads is not emitted at all, initializer included.

### Syntax

```text
type MyType
	static let cached = MyType{n: 1}
	static let DEFAULTS = [1, 2, 3]
end 'MyType'
```

### Semantics

- An initializer calls nothing but a literal factory (E3220), so it is a function of the program text alone, in dependency order
  whether or not anything reads the field, a standard-library static aside (`specs/lazy-static-observable.md`)
- Every read answers with the value the initializer left
- Assigning to a `static let` is E2013 (`specs/static-variables.md`)
- A `static let` is read-only data, so a function that hands it back returns it as a value of its own
- A constant initializer is folded at compile time

### Use Cases

Sharing one computed value:

```text
type CharacterSet
	static let cachedWhitespaces = CharacterSet{chars: CharSet from ['\t'], categoryMask: 8388608}

	public static function whitespaces() returns CharacterSet
		return CharacterSet.cachedWhitespaces
	end 'whitespaces'
end 'CharacterSet'
```

## Tests

<!-- test: a-static-initialized-by-a-literal-factory-call-is-built -->
### A static initialized by a literal factory call

```maxon
typealias Count = int(0 to u64.max)

type Config
	static let value = Config.makeValue()
	export var n as Count

	static function makeValue() returns Config
		return Config{n: 42}
	end 'makeValue'

	static function getValue() returns Count
		return Config.value.n
	end 'getValue'
end 'Config'

function main() returns ExitCode
	print("{Config.getValue()}")
	return 0
end 'main'
```
```stdout
42
```
```exitcode
0
```

<!-- test: lazy-static.multiple-fields -->
### Several struct-literal statics in one type

```maxon
typealias Count = int(0 to u64.max)

type Cache
	static let a = Cache{n: 10}
	static let b = Cache{n: 20}
	export var n as Count

	static function sum() returns Count
		return Cache.a.n + Cache.b.n
	end 'sum'
end 'Cache'

function main() returns ExitCode
	return try Cache.sum() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: lazy-static.array-literal -->
### A static initialized by an array literal

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Lookup
	static let values = IntArray from [10, 20, 30]

	static function get(index Integer) returns Integer
		return try Lookup.values.get(try index as ElementIndex otherwise return -1) otherwise -1
	end 'get'
end 'Lookup'

function main() returns ExitCode
	print("{Lookup.get(0)} {Lookup.get(1)} {Lookup.get(2)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10 20 30
```

<!-- test: lazy-static.charset-cache -->
### CharacterSet caching pattern

```maxon
type WSCache
	static let ws = CharacterSet.whitespacesAndNewlines

	static function isWhitespace(c Character) returns bool
		return WSCache.ws.contains(c)
	end 'isWhitespace'
end 'WSCache'

function main() returns ExitCode
	if WSCache.isWhitespace(' ') 'c1'
		print("space ")
	end 'c1'
	if WSCache.isWhitespace('a') 'c2'
		print("FAIL")
	end 'c2'
	if WSCache.isWhitespace('\t') 'c3'
		print("tab")
	end 'c3'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
space tab
```

<!-- test: lazy-static.collection-initializer -->
### A static initialized by a collection conversion

```maxon
typealias CharSet = Set with Character

type Vowels
	static let vowelSet = CharSet from ['a', 'e', 'i', 'o', 'u']

	static function contains(c Character) returns bool
		return Vowels.vowelSet.contains(c)
	end 'contains'
end 'Vowels'

function main() returns ExitCode
	print("{Vowels.contains('a')} {Vowels.contains('b')} {Vowels.contains('u')}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false true
```

<!-- test: error.a-static-initialized-by-a-free-function-is-refused -->
### A static initialized by a free function is refused

A bare call inside a type body names the free function, and a free function is a call like any other.

```maxon
typealias Count = int(0 to u64.max)

type Pair
	export var x as Count
	export var y as Count

	static function create(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Pair'

type Registry
	static let cachedPair = buildPair()

	static function getX() returns Count
		return Registry.cachedPair.x
	end 'getX'
end 'Registry'

function buildPair() returns Pair
	return Pair.create(11, y: 22)
end 'buildPair'

function main() returns ExitCode
	print("{Registry.getX()}")
	return 0
end 'main'
```
```maxoncstderr
error E3220: <fragment>:14:26: the initializer of 'Registry.cachedPair' calls 'buildPair': a raw value calls nothing but a static `create`-style function whose body is one `return Self{...}` of its parameters and constants, and a module-level or static `let` initializer calls nothing but such a function, `create` of an Array or a FixedArray and a case of a union, so write a literal, or build the value where it is used
```

<!-- test: lazy-static.two-loads-in-one-function -->
### Two loads of one static in the same function

Every other case in this file reads its static through a one-load accessor. Here one function loads the same
static twice, and both loads answer with the same value.

```maxon
type Vocab
	static let indent = "  "

	static function describe(a String, b String) returns String
		var s = "{Vocab.indent}{a}\n"
		s = "{s}{Vocab.indent}{b}\n"
		return s
	end 'describe'
end 'Vocab'

function main() returns ExitCode
	let text = Vocab.describe("x", b: "y")
	print("{text}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
  x
  y
```

<!-- test: lazy-static.repeated-loads-across-a-branch -->
### Several statics loaded repeatedly, including inside a branch

Three loads of two different statics in one function, one of them on a conditional path: a load that runs on
only some paths answers with the same value as the loads that run on every path.

```maxon
type Vocab
	static let first = "A"
	static let second = "B"

	static function mix(flag bool) returns String
		var s = "{Vocab.first}1"
		if flag 'withSecond'
			s = "{s}{Vocab.second}2"
		end 'withSecond'
		s = "{s}{Vocab.first}3"
		return s
	end 'mix'
end 'Vocab'

function main() returns ExitCode
	let on = Vocab.mix(true)
	let off = Vocab.mix(false)
	print("{on} {off}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
A1B2A3 A1A3
```

## A struct literal as a static field's initializer

A struct construction names a TYPE rather than a function, and its labelled arguments are its FIELDS. It is
a literal, not a call: a field's value is a constant, a String or array literal, an empty container or
another construction, a call among the fields is E3220, and a field the literal omits takes the DEFAULT its
declaration supplies.

The construction is legal **inside the type's own body and nowhere else**, which is the ordinary E3076
restriction rather than a rule of its own — a `static` member's initializer is written inside the `type`
body that declares it, so `Pair{…}` is admitted there for the same reason `Self{…}` is admitted in a
method, and the same literal at file scope is refused.

<!-- test: lazy-static.struct-literal-initializer -->
### A static field initialized with a struct literal

```maxon
typealias Count = int(0 to u64.max)

type Pair
	export var a as Count
	export var b as Count
	static let origin = Pair{a: 1, b: 2}

	static function get() returns frozen with Pair
		return freeze(Pair.origin)
	end 'get'
end 'Pair'

function main() returns ExitCode
	let p = Pair.get()
	print("{p.a} {p.b}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: lazy-static.struct-literal-managed-field -->
### A struct literal whose field is a String

The box becomes the field's sole owner, so the literal's immortal record is CLONED in and released with
the box after `main` — this case is leak-gated (a missed drop, or a doubled one, is exit 101).

```maxon
type Holder
	export var name as String
	static let greeting = Holder{name: "hi"}

	static function get() returns frozen with Holder
		return freeze(Holder.greeting)
	end 'get'
end 'Holder'

function main() returns ExitCode
	let h = Holder.get()
	print("{h.name}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hi
```

<!-- test: lazy-static.struct-literal-field-from-constant -->
### A struct literal whose field is a top-level constant

```maxon
typealias Count = int(0 to u64.max)

let SEED = 5

type Pair
	export var a as Count
	export var b as Count
	static let origin = Pair{a: SEED, b: 2}

	static function get() returns frozen with Pair
		return freeze(Pair.origin)
	end 'get'
end 'Pair'

function main() returns ExitCode
	let p = Pair.get()
	print("{p.a} {p.b}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 2
```

<!-- test: lazy-static.struct-literal-array-field -->
### A struct literal whose field is an array literal

```maxon
typealias Count = int(0 to u64.max)

typealias CountArray = Array with Count

type Holder
	export var xs as CountArray
	static let seeded = Holder{xs: [1, 2, 3]}

	static function get() returns frozen with Holder
		return freeze(Holder.seeded)
	end 'get'
end 'Holder'

function main() returns ExitCode
	let h = Holder.get()
	print("{try h.xs.get(1) otherwise 0}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: struct-literal-field-is-a-literal-factory-call -->
### A struct literal whose field is a static factory call is built with the literal

A field is an ARGUMENT, and a literal factory called among the arguments is built with the rest of the literal.

```maxon
typealias Count = int(0 to u64.max)

type Inner
	export var n as Count

	static function create(n Count) returns Inner
		return Inner{n: n}
	end 'create'
end 'Inner'

type Outer
	export var inner as Inner

	static let base = Outer{inner: Inner.create(7)}

	static function get() returns Count
		return Outer.base.inner.n
	end 'get'
end 'Outer'

function main() returns ExitCode
	print("{Outer.get()}")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: lazy-static.struct-literal-field-default -->
### A struct literal that omits a field with a declared default

```maxon
typealias Count = int(0 to u64.max)

type Pair
	export var a as Count
	export var b = 7 as Count
	static let origin = Pair{a: 1}

	static function get() returns frozen with Pair
		return freeze(Pair.origin)
	end 'get'
end 'Pair'

function main() returns ExitCode
	let p = Pair.get()
	print("{p.a} {p.b}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 7
```

<!-- test: lazy-static.struct-literal-in-two-types -->
### Two types, each with its own struct-literal static

```maxon
typealias Count = int(0 to u64.max)

type A
	export var n as Count
	static let one = A{n: 1}

	static function get() returns frozen with A
		return freeze(A.one)
	end 'get'
end 'A'

type B
	export var n as Count
	static let two = B{n: 2}

	static function get() returns frozen with B
		return freeze(B.two)
	end 'get'
end 'B'

function main() returns ExitCode
	print("{A.get().n} {B.get().n}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: lazy-static.struct-literal-never-read -->
### A struct-literal static nothing ever reads

Nothing ever loads `Pair.origin`, and the program still runs to a clean exit.

```maxon
public typealias Count = int(0 to u64.max)

public type Pair
	export var a as Count
	export var b as Count
	static let origin = Pair{a: 1, b: 2}
end 'Pair'

function main() returns ExitCode
	print("no read")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
no read
```

### Error: a struct literal names a type other than the one whose body it is written in

E3076 is the ordinary constructor restriction, reached from a static field's initializer exactly as it is
from a method body — the type name is what decides, not the position.

<!-- test: error.struct-literal-initializer-nested-other-type -->
```maxon
typealias Count = int(0 to u64.max)

type Inner
	export var n as Count
end 'Inner'

type Outer
	export var inner as Inner
	static let base = Outer{inner: Inner{n: 7}}

	static function get() returns Outer
		return Outer.base
	end 'get'
end 'Outer'

function main() returns ExitCode
	let o = Outer.get()
	print("{o.inner.n}")
	return 0
end 'main'
```
```maxoncstderr
error E3076: specs/lazy-static/error.struct-literal-initializer-nested-other-type.maxon:10:39: type 'Inner' can only be constructed from within its own methods; use a static factory method instead
```

### Error: a struct literal at FILE scope is refused, including for the type's own name

A file-scope binding is written inside no type body, so there is no body the restriction could admit it
in — which is what makes the static-member spelling the only one this feature adds.

<!-- test: error.struct-literal-initializer-at-file-scope -->
```maxon
typealias Count = int(0 to u64.max)

type Pair
	export var a as Count
	export var b as Count
end 'Pair'

let origin = Pair{a: 1, b: 2}

function main() returns ExitCode
	print("{origin.a}")
	return 0
end 'main'
```
```maxoncstderr
error E3076: specs/lazy-static/error.struct-literal-initializer-at-file-scope.maxon:9:19: type 'Pair' can only be constructed from within its own methods; use a static factory method instead
```

### Error: a struct literal's fields are LABELLED, in a static field's initializer too

A struct literal names slots outright, so every field carries its `name:` — including the first, which is
the opposite of a call's rule. The refusal is the grammar's own, in the same words a literal written in a
method body gets.

<!-- test: error.struct-literal-initializer-positional-fields -->
```maxon
typealias Count = int(0 to u64.max)

type Pair
	export var a as Count
	export var b as Count
	static let origin = Pair{1, 2}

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
error E2010: specs/lazy-static/error.struct-literal-initializer-positional-fields.maxon:7:27: Expected '}' but got '1'
```

### Error: a static field's initializer must consume everything up to the end of its line

An initializer is its whole token range, so a token left over after the expression is refused where it stands
rather than ignored, in the words a body's binding gets (`specs/top-level-let.md`).

<!-- test: error.static-field-init-trailing-tokens -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var v as Integer

	static function create() returns Self
		return Self{v: 3}
	end 'create'
end 'Box'

type Holder
	static let b = Box.create() zzz

	static function get() returns Integer
		return Holder.b.v
	end 'get'
end 'Holder'

function main() returns ExitCode
	return Holder.get()
end 'main'
```
```maxoncstderr
error E2010: <fragment>:13:30: Expected the end of the line but got 'zzz'
```

### A constant of a union held in no box, and what reads it

<!-- test: a-let-bound-to-an-option-constant-of-a-string-owns-what-it-reads -->
A constant of a Slot holding a String, its empty case: the checker takes it for a box, the data holds a word.
```maxon
typealias MaybeText = Slot with String

type K
	static let nothing = MaybeText.none
	static let something = MaybeText.some("abc")
end 'K'

function main() returns ExitCode
	let a = K.nothing
	let b = K.something
	match a 'a'
		some(s) then print("a {s}\n")
		none then print("a none\n")
	end 'a'
	match b 'b'
		some(s) then print("b {s}\n")
		none then print("b none\n")
	end 'b'
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
a none
b abc
```

<!-- test: a-let-bound-to-an-empty-option-constant-of-an-array-owns-what-it-reads -->
A constant of a Slot holding an array, its empty case (the null form): the checker takes it for a box, lowering builds it.
```maxon
typealias Nums = Array with Num

typealias Num = int(i64.min to i64.max)

typealias MaybeNums = Slot with Nums

type K
	static let nothing = MaybeNums.none
end 'K'

function main() returns ExitCode
	let a = K.nothing
	match a 'a'
		some(s) then print("a {s.count()}\n")
		none then print("a none\n")
	end 'a'
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
a none
```

<!-- test: a-borrow-from-an-array-constant-of-records-with-an-empty-option-field-keeps-its-owner-alive -->
A record constant with a field of a Slot holding an array left empty: the checker takes the record for a box, lowering builds it (the null form's empty case is no datum), so a borrow of its field must keep the built record alive.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias Strs = Array with String

typealias MaybeNums = Slot with Nums

type Rec
	export var n as Num
	export var tag as String
	export var more as MaybeNums
	static let one = Rec{n: 5, tag: "tag", more: MaybeNums.none}
	static let all = [Rec{n: 6, tag: "tug", more: MaybeNums.none}]
end 'Rec'

function churn()
	var scratch = Nums from [999, 888, 777, 666]
	scratch.push(555)
	var t = Strs.create(0)
	t.push("x{1}")
	t.push("y{2}")
end 'churn'

function main() returns ExitCode
	let a = try Rec.all.get(0) otherwise panic("a")
	churn()
	print("{a.n} {a.tag}\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
6 tug
```

<!-- test: a-let-bound-to-a-record-constant-with-an-empty-option-field-owns-what-it-reads -->
A let bound whole to a record constant whose field is a Slot holding an array left empty.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias MaybeNums = Slot with Nums

type Rec
	export var n as Num
	export var tag as String
	export var more as MaybeNums
	static let one = Rec{n: 5, tag: "tag", more: MaybeNums.none}
end 'Rec'

function main() returns ExitCode
	let r = Rec.one
	print("{r.n} {r.tag}\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
5 tag
```

<!-- test: borrows-in-every-position-from-an-array-constant-with-an-empty-option-field-keep-its-owner-alive -->
Borrows in every position from an array constant of records whose Slot field is left empty: the checker takes it for a datum, lowering builds it where it is read.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias Strs = Array with String

typealias MaybeNums = Slot with Nums

type Rec
	export var n as Num
	export var tag as String
	export var more as MaybeNums
	static function make(n Num) returns Rec
		return Rec{n: n, tag: "n{n}", more: MaybeNums.none}
	end 'make'
	static let all = [Rec{n: 10, tag: "ten", more: MaybeNums.none}, Rec{n: 20, tag: "twenty", more: MaybeNums.none}]
end 'Rec'

function firstOf(items Array with Rec) returns borrowed Rec
	return try items.get(0) otherwise panic("empty")
end 'firstOf'

function churn()
	var scratch = Nums from [999, 888, 777, 666]
	scratch.push(555)
	var t = Strs.create(0)
	t.push("x{1}")
	t.push("y{2}")
end 'churn'

function main() returns ExitCode
	var p = try Rec.all.get(0) otherwise panic("0")
	churn()
	let a = p.n
	p = try Rec.all.get(1) otherwise panic("1")
	churn()
	let b = p.n
	let q = firstOf(Rec.all)
	churn()
	let fallback = Rec.make(99)
	let r = try Rec.all.get(7) otherwise fallback
	let s = try Rec.all.get(1) otherwise fallback
	churn()
	var total = 0 as Num
	for x in Rec.all 'each'
		churn()
		total = try total + x.n otherwise panic("sum")
	end 'each'
	print("{a} {b} {q.n} {r.n} {s.n} {total} {(try Rec.all.get(1) otherwise fallback).tag}\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
10 20 10 99 20 30 twenty
```

<!-- test: error.a-function-returns-no-borrow-of-an-element-of-an-array-constant -->
A function returns a borrow of an element of an array constant that the checker takes for a datum and lowering builds.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias Strs = Array with String

typealias MaybeNums = Slot with Nums

type Rec
	export var n as Num
	export var tag as String
	export var more as MaybeNums
	static let all = [Rec{n: 10, tag: "ten", more: MaybeNums.none}]
end 'Rec'

function firstRec() returns borrowed Rec
	return try Rec.all.get(0) otherwise panic("empty")
end 'firstRec'

function churn()
	var scratch = Nums from [999, 888, 777, 666]
	scratch.push(555)
	var t = Strs.create(0)
	t.push("x{1}")
	t.push("y{2}")
end 'churn'

function main() returns ExitCode
	let q = firstRec()
	churn()
	print("{q.n} {q.tag}\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```maxoncstderr
error E3926: specs/lazy-static/error.a-function-returns-no-borrow-of-an-element-of-an-array-constant.maxon:18:13: 'firstRec' returns a borrowed place, and this is a value made here, which nothing owns once it returns; return a parameter, or a field or an element of one, or declare 'returns T' to give a value
```

### What a constant of each holding form is read as

<!-- test: a-constant-of-an-array-of-empty-options-of-an-array-binds-each-element -->
An array constant whose elements are a Slot holding an array, one of them its empty case: the null form's empty case is the word 0 in the data, and each element is bound by the loop.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias MaybeNums = Slot with Nums

type K
	static let arr2 = [MaybeNums.none, MaybeNums.some([5])]
end 'K'

function main() returns ExitCode
	for x in K.arr2 'a2'
		match x 'x'
			some(s) then print("{s.count()} ")
			none then print("- ")
		end 'x'
	end 'a2'
	print("\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
- 1 
```

<!-- test: a-constant-of-an-array-of-empty-options-of-a-record-held-in-place-binds-each-element -->
An array constant of a Slot holding a record held in place, one of them its empty case, which the data holds as the word 0.
```maxon
typealias Num = int(i64.min to i64.max)

type P
	export var x as Num
	export var y as Num
	static let origin = P{x: 1, y: 2}
end 'P'

typealias MaybeP = Slot with P

type K
	static let mps = [MaybeP.none, MaybeP.some(P.origin)]
end 'K'

function main() returns ExitCode
	for mp in K.mps 'mp'
		match mp 'm'
			some(p) then print("{p.x}{p.y}\n")
			none then print("none\n")
		end 'm'
	end 'mp'
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
none
12
```

<!-- test: a-record-constant-with-an-empty-option-field-copies-and-lends-it -->
A record constant laid out in the data whose field is a Slot holding an array left empty: a copy of the field, an argument and a match read the word 0 the data holds.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias MaybeNums = Slot with Nums

type Rec
	export var n as Num
	export var more as MaybeNums
	static let one = Rec{n: 5, more: MaybeNums.none}
end 'Rec'

function has(m MaybeNums) returns bool
	return m.isSome()
end 'has'

function main() returns ExitCode
	let r = Rec.one
	let m = r.more.clone()
	var v = Rec.one.more.clone()
	print("{v.isSome()} {m.isSome()} {has(r.more)} {has(Rec.one.more)}\n")
	match r.more 'x'
		some(xs) then print("{xs.count()}\n")
		none then print("none\n")
	end 'x'
	return 0
end 'main'

union Slot uses T
	some(value T)
	none

	function isSome() returns bool
		return match self 'slot'
			some(_) gives true
			none gives false
		end 'slot'
	end 'isSome'
end 'Slot'
```
```exitcode
0
```
```stdout
false false false false
none
```

<!-- test: constants-of-unions-in-every-holding-form-read-in-lets-and-loops -->
Constants of unions held in no box (a niche, the String niche, a payload's word, the null form) and in a box, alone and in arrays, bound to lets and read by loops.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Small = int(0 to 100)

typealias Nums = Array with Num

typealias Strs = Array with String

typealias MaybeText = Slot with String

typealias MaybeNums = Slot with Nums

typealias MaybeSmall = Slot with Small

typealias MaybeNum = Slot with Num

typealias MaybeBool = Slot with bool

typealias MaybeMaybeText = Slot with MaybeText

enum Color
	red
	green
	blue
end 'Color'

typealias MaybeColor = Slot with Color

type Inner
	export var k as Num
	export var label = "inner"
	static function make(k Num) returns Inner
		return Inner{k: k}
	end 'make'
	static let two = Inner{k: 2, label: "two"}
end 'Inner'

typealias MaybeInner = Slot with Inner

typealias Inners = Array with Inner

union Shape
	circle(r Num)
	square(s Num)
	dot
end 'Shape'

union Flag
	on
	off
end 'Flag'

type K
	static let t1 = MaybeText.none
	static let t2 = MaybeText.some("abc")
	static let n1 = MaybeNums.none
	static let n2 = MaybeNums.some([1, 2, 3])
	static let s1 = MaybeSmall.none
	static let s2 = MaybeSmall.some(7)
	static let w1 = MaybeNum.none
	static let w2 = MaybeNum.some(9)
	static let b1 = MaybeBool.none
	static let b2 = MaybeBool.some(true)
	static let mm1 = MaybeMaybeText.none
	static let mm2 = MaybeMaybeText.some(MaybeText.none)
	static let mm3 = MaybeMaybeText.some(MaybeText.some("deep"))
	static let c1 = MaybeColor.none
	static let c2 = MaybeColor.some(Color.blue)
	static let i1 = MaybeInner.none
	static let i2 = MaybeInner.some(Inner.two)
	static let i3 = MaybeInner.some(Inner.make(6))
	static let sh1 = Shape.dot
	static let sh2 = Shape.circle(3)
	static let f1 = Flag.on
	static let arr1 = [MaybeText.none, MaybeText.some("x")]
	static let arr2 = [MaybeNums.some([5])]
	static let arr3 = [Shape.dot, Shape.square(2)]
	static let arr4 = [MaybeInner.some(Inner.make(8))]
	static let arr5 = [Inner.make(1), Inner.two]
	static let ref1 = K.t2
	static let ref2 = [K.i3, K.i2]
end 'K'

function showText(m MaybeText) returns String
	return match m 'm'
		some(s) gives s.clone()
		none gives "-"
	end 'm'
end 'showText'

function showNums(m MaybeNums) returns String
	return match m 'm'
		some(s) gives "{s.count()}"
		none gives "-"
	end 'm'
end 'showNums'

function showInner(m MaybeInner) returns String
	return match m 'm'
		some(s) gives "{s.k}{s.label}"
		none gives "-"
	end 'm'
end 'showInner'

function showShape(s Shape) returns String
	return match s 's'
		circle(r) gives "c{r}"
		square(r) gives "s{r}"
		dot gives "d"
	end 's'
end 'showShape'

function main() returns ExitCode
	let a = K.t1
	let b = K.t2
	let c = K.n1
	let d = K.n2
	print("{showText(a)} {showText(b)} {showNums(c)} {showNums(d)}\n")
	let e = K.s1
	let f = K.s2
	let g = K.w1
	let h = K.w2
	let i = K.b1
	let j = K.b2
	print("{e.isSome()} {f.isSome()} {g.isSome()} {h.isSome()} {i.isSome()} {j.isSome()}\n")
	let k = K.mm1
	let l = K.mm2
	let m = K.mm3
	match m 'm'
		some(inner) then print("mm3 {showText(inner)}\n")
		none then print("mm3 none\n")
	end 'm'
	print("{k.isSome()} {l.isSome()}\n")
	let n = K.c1
	let o = K.c2
	print("{n.isSome()} {o.isSome()}\n")
	let p = K.i1
	let q = K.i2
	let r = K.i3
	print("{showInner(p)} {showInner(q)} {showInner(r)}\n")
	let s = K.sh1
	let t = K.sh2
	print("{showShape(s)} {showShape(t)}\n")
	let u = K.f1
	match u 'u'
		on then print("on\n")
		off then print("off\n")
	end 'u'
	for x in K.arr1 'a1'
		print("{showText(x)} ")
	end 'a1'
	for x in K.arr2 'a2'
		print("{showNums(x)} ")
	end 'a2'
	for x in K.arr3 'a3'
		print("{showShape(x)} ")
	end 'a3'
	for x in K.arr4 'a4'
		print("{showInner(x)} ")
	end 'a4'
	for x in K.arr5 'a5'
		print("{x.k}{x.label} ")
	end 'a5'
	print("\n{showText(K.ref1)}\n")
	for x in K.ref2 'r2'
		print("{showInner(x)} ")
	end 'r2'
	print("\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none

	function isSome() returns bool
		return match self 'slot'
			some(_) gives true
			none gives false
		end 'slot'
	end 'isSome'
end 'Slot'
```
```exitcode
0
```
```stdout
- abc - 3
false true false true false true
mm3 deep
false true
false true
- 2two 6inner
d c3
on
- x 1 d s2 8inner 1inner 2two 
abc
6inner 2two 
```

<!-- test: a-factory-constant-built-where-it-is-read-in-every-position -->
A literal factory whose body interpolates is assumed by the checker and built where it is read by lowering: each position that reads it owns or keeps what it reads.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias Strs = Array with String

type Rec
	export var n as Num
	export var tag as String
	static function make(n Num) returns Rec
		return Rec{n: n, tag: "n{n}"}
	end 'make'
	static let one = Rec.make(5)
	static let all = [Rec.make(1), Rec.make(2)]
end 'Rec'

type Holder
	export var r as Rec
	export var rs as Array with Rec
	static function make(r Rec, rs Array with Rec) returns Holder
		return Holder{r: r.clone(), rs: rs.clone()}
	end 'make'
end 'Holder'

function churn()
	var scratch = Nums from [999, 888, 777, 666]
	scratch.push(555)
	var t = Strs.create(0)
	t.push("x{1}")
	t.push("y{2}")
end 'churn'

function byLet(r Rec) returns Num
	churn()
	return r.n
end 'byLet'

function byConsumes(consumes r Rec) returns Num
	churn()
	return r.n
end 'byConsumes'

function byMutates(mutates r Rec) returns Num
	churn()
	r.n = try r.n + 100 otherwise 0
	return r.n
end 'byMutates'

function giveOne() returns Rec
	return Rec.one
end 'giveOne'

function giveFirst() returns Rec
	return (try Rec.all.get(0) otherwise panic("empty")).clone()
end 'giveFirst'

function main() returns ExitCode
	let a = Rec.one
	churn()
	var b = Rec.one
	churn()
	b.n = 50
	var c = try Rec.all.get(1) otherwise panic("1")
	churn()
	let d = try Rec.all.get(0) otherwise panic("0")
	churn()
	var h = Holder.make(Rec.one, rs: Rec.all)
	churn()
	h.r = Rec.one
	h.rs = Rec.all
	churn()
	let e = byLet(Rec.one)
	let f = byConsumes(Rec.one)
	var g = Rec.one
	let gg = byMutates(g)
	let i = giveOne()
	let j = giveFirst()
	churn()
	var total = 0 as Num
	for x in Rec.all 'each'
		churn()
		total = try total + x.n otherwise 0
	end 'each'
	let fallback = Rec.make(9)
	let k = try Rec.all.get(5) otherwise fallback
	let m = try Rec.all.get(1) otherwise fallback
	churn()
	let same = Rec.one.n == a.n
	print("{a.n}{a.tag} {b.n}{b.tag} {c.n}{c.tag} {d.n}{d.tag} {h.r.tag} {h.rs.count()} {e} {f} {gg} {i.tag} {j.tag} {total} {k.tag} {m.tag} {same} {Rec.one.tag} {(try Rec.all.get(1) otherwise fallback).tag}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5n5 50n5 2n2 1n1 n5 2 5 5 105 n5 n1 3 n9 n2 true n5 n2
```

<!-- test: a-factory-constant-laid-out-in-the-data-in-every-position -->
A literal factory whose body is plain is assumed by the checker and laid out in the data by lowering: each position that reads it copies what it must own.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias Strs = Array with String

type Rec
	export var n as Num
	export var tag as String
	static function make(n Num) returns Rec
		return Rec{n: n, tag: "plain"}
	end 'make'
	static let one = Rec.make(5)
	static let all = [Rec.make(1), Rec.make(2)]
end 'Rec'

type Holder
	export var r as Rec
	export var rs as Array with Rec
	static function make(r Rec, rs Array with Rec) returns Holder
		return Holder{r: r.clone(), rs: rs.clone()}
	end 'make'
end 'Holder'

function churn()
	var scratch = Nums from [999, 888, 777, 666]
	scratch.push(555)
	var t = Strs.create(0)
	t.push("x{1}")
	t.push("y{2}")
end 'churn'

function byLet(r Rec) returns Num
	churn()
	return r.n
end 'byLet'

function byConsumes(consumes r Rec) returns Num
	churn()
	return r.n
end 'byConsumes'

function byMutates(mutates r Rec) returns Num
	churn()
	r.n = try r.n + 100 otherwise 0
	return r.n
end 'byMutates'

function giveOne() returns Rec
	return Rec.one
end 'giveOne'

function giveFirst() returns Rec
	return (try Rec.all.get(0) otherwise panic("empty")).clone()
end 'giveFirst'

function main() returns ExitCode
	let a = Rec.one
	churn()
	var b = Rec.one
	churn()
	b.n = 50
	var c = try Rec.all.get(1) otherwise panic("1")
	churn()
	let d = try Rec.all.get(0) otherwise panic("0")
	churn()
	var h = Holder.make(Rec.one, rs: Rec.all)
	churn()
	h.r = Rec.one
	h.rs = Rec.all
	churn()
	let e = byLet(Rec.one)
	let f = byConsumes(Rec.one)
	var g = Rec.one
	let gg = byMutates(g)
	let i = giveOne()
	let j = giveFirst()
	churn()
	var total = 0 as Num
	for x in Rec.all 'each'
		churn()
		total = try total + x.n otherwise 0
	end 'each'
	let fallback = Rec.make(9)
	let k = try Rec.all.get(5) otherwise fallback
	let m = try Rec.all.get(1) otherwise fallback
	churn()
	let same = Rec.one.n == a.n
	print("{a.n}{a.tag} {b.n}{b.tag} {c.n}{c.tag} {d.n}{d.tag} {h.r.tag} {h.rs.count()} {e} {f} {gg} {i.tag} {j.tag} {total} {k.tag} {m.tag} {same} {Rec.one.tag} {(try Rec.all.get(1) otherwise fallback).tag}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5plain 50plain 2plain 1plain plain 2 5 5 105 plain plain 3 plain plain true plain plain
```

<!-- test: record-defaults-and-factories-of-another-module-in-constants -->
Constants of a record of another module that leave fields to defaults calling a factory, through factories built or laid out, read in lets, loops and lent tries.
```maxon
// --- file: lib/lib.maxon
export typealias Num = int(i64.min to i64.max)

export typealias Nums = Array with Num

export typealias MaybeNums = Slot with Nums

export typealias MaybeText = Slot with String

export type Inner
	export var k as Num
	export var label as String

	export static function create(k Num) returns Self
		return Self{k: k, label: "inner{k}"}
	end 'create'

	export static function built(k Num) returns Self
		return Self{k: k, label: "inner{k}"}
	end 'built'
end 'Inner'

export type Rec
	export var n as Num
	export var tag = "lib"
	export var more = MaybeNums.none
	export var text = MaybeText.none
	export var inner = Inner.create(3)
	export var nums = Nums.create(0)

	export static function create(n Num) returns Self
		return Self{n: n}
	end 'create'

	export static function withBuilt(n Num) returns Self
		return Self{n: n, tag: "t{n}"}
	end 'withBuilt'

	export static let one = Rec{n: 1}
	export static let ones = [Rec{n: 2}, Rec.create(3)]
	export static let built = Rec.withBuilt(4)
end 'Rec'

export let libText = MaybeText.some("libtext")

export let libRecs = [Rec.create(10), Rec.withBuilt(11)]

export union Slot uses T
	some(value T)
	none
end 'Slot'

// --- file: main.maxon
typealias Strs = Array with String

type K
	static let viaFactory = lib.Rec.create(5)
	static let viaBuilt = lib.Rec.withBuilt(6)
	static let list = [lib.Rec.create(7), lib.Rec.one, lib.Rec.withBuilt(8)]
	static let again = lib.Rec.one
	static let texts = [lib.libText, lib.MaybeText.none]
end 'K'

function churn()
	var scratch = lib.Nums from [999, 888, 777, 666]
	scratch.push(555)
	var t = Strs.create(0)
	t.push("x{1}")
	t.push("y{2}")
end 'churn'

function show(r lib.Rec) returns String
	let m = match r.more 'm'
		some(xs) gives xs.count()
		none gives 0 as Count
	end 'm'
	let t = match r.text 't'
		some(s) gives s.clone()
		none gives "-"
	end 't'
	return "{r.n}:{r.tag}:{m}:{t}:{r.inner.k}{r.inner.label}:{r.nums.count()}"
end 'show'

function main() returns ExitCode
	let a = K.viaFactory
	let b = K.viaBuilt
	let c = lib.Rec.one
	let d = lib.Rec.built
	let e = K.again
	churn()
	print("{show(a)} {show(b)} {show(c)} {show(d)} {show(e)}\n")
	for r in K.list 'l'
		churn()
		print("{show(r)} ")
	end 'l'
	for r in lib.Rec.ones 'o'
		churn()
		print("{show(r)} ")
	end 'o'
	for r in lib.libRecs 'lr'
		churn()
		print("{show(r)} ")
	end 'lr'
	print("\n")
	var f = try K.list.get(2) otherwise panic("2")
	churn()
	print("{show(f)} ")
	f = try lib.Rec.ones.get(1) otherwise panic("o")
	let g = try lib.libRecs.get(1) otherwise panic("1")
	churn()
	print("{show(f)} {show(g)}\n")
	for t in K.texts 't'
		match t 'm'
			some(s) then print("{s} ")
			none then print("- ")
		end 'm'
	end 't'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5:lib:0:-:3inner3:0 6:t6:0:-:3inner3:0 1:lib:0:-:3inner3:0 4:t4:0:-:3inner3:0 1:lib:0:-:3inner3:0
7:lib:0:-:3inner3:0 1:lib:0:-:3inner3:0 8:t8:0:-:3inner3:0 2:lib:0:-:3inner3:0 3:lib:0:-:3inner3:0 10:lib:0:-:3inner3:0 11:t11:0:-:3inner3:0 
8:t8:0:-:3inner3:0 3:lib:0:-:3inner3:0 11:t11:0:-:3inner3:0
libtext - 
```

<!-- test: raw-values-of-records-with-empty-option-fields -->
Raw values of an enum and a union that are records with Slot fields left empty, of which one case's raw value is built, read whole and by field.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias Strs = Array with String

typealias MaybeNums = Slot with Nums

typealias MaybeText = Slot with String

type Meta
	export var latency as Num
	export var label as String
	export var more as MaybeNums
	export var text as MaybeText

	static function create(latency Num, consumes label String) returns Self
		return Self{latency: latency, label: label, more: MaybeNums.none, text: MaybeText.none}
	end 'create'
end 'Meta'

enum Timing
	fast = Meta.create(1, label: "fast")
	slow = Meta.create(5, label: "slow")
end 'Timing'

enum Mixed
	one = Meta.create(1, label: "one")
	two = Meta.create(2, label: "t{2}")
end 'Mixed'

union Job
	run(n Num) = Meta.create(7, label: "run")
	stop = Meta.create(8, label: "stop")
end 'Job'


function churn()
	var scratch = Nums from [999, 888, 777, 666]
	scratch.push(555)
	var t = Strs.create(0)
	t.push("x{1}")
	t.push("y{2}")
end 'churn'

function show(m Meta) returns String
	let more = match m.more 'm'
		some(xs) gives xs.count()
		none gives 0 as Count
	end 'm'
	let text = match m.text 't'
		some(s) gives s.clone()
		none gives "-"
	end 't'
	return "{m.latency}:{m.label}:{more}:{text}"
end 'show'

function pick(t Timing) returns Meta
	return t.rawValue
end 'pick'

function main() returns ExitCode
	let a = Timing.fast.rawValue
	let b = Timing.slow.rawValue
	let c = Mixed.one.rawValue
	let d = Mixed.two.rawValue
	let e = Job.stop.rawValue
	let j = Job.run(3)
	let f = j.rawValue
	churn()
	print("{show(a)} {show(b)} {show(c)} {show(d)} {show(e)} {show(f)}\n")
	let g = pick(Timing.slow)
	var h = Timing.fast.rawValue
	h.latency = 40
	churn()
	print("{show(g)} {show(h)} {Timing.slow.latency} {Mixed.two.latency} {Timing.slow.rawValue.label}\n")
	let ts = [Timing.fast, Timing.slow]
	for t in ts 'each'
		let m = t.rawValue
		churn()
		print("{show(m)} ")
	end 'each'
	print("\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
1:fast:0:- 5:slow:0:- 1:one:0:- 2:t2:0:- 8:stop:0:- 7:run:0:-
5:slow:0:- 40:fast:0:- 5 2 slow
1:fast:0:- 5:slow:0:- 
```

<!-- test: constants-matched-consumed-and-lent-by-calls -->
Constants of a Slot holding an array, of a record and of an array of records matched, consumed and lent by calls, compared, and copied into a var.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias Strs = Array with String

typealias MaybeNums = Slot with Nums

typealias MaybeText = Slot with String

type Inner
	export var k as Num
	export var label as String

	static function make(k Num) returns Self
		return Self{k: k, label: "made"}
	end 'make'

	static let base = Inner{k: 1, label: "base"}
end 'Inner'

typealias MaybeInner = Slot with Inner

typealias Inners = Array with Inner

type K
	static let nums = [1, 2, 3] as Nums
	static let n2 = MaybeNums.some(K.nums)
	static let t2 = MaybeText.some("abc")
	static let i3 = MaybeInner.some(Inner.make(6))
	static let i4 = MaybeInner.some(Inner.base)
	static let i0 = MaybeInner.none
	static let inners = [Inner.make(2), Inner.base] as Inners
	static let label = "label"
end 'K'

function churn()
	var scratch = Nums from [999, 888, 777, 666]
	scratch.push(555)
	var t = Strs.create(0)
	t.push("x{1}")
	t.push("y{2}")
end 'churn'

function churned() returns String
	churn()
	return ""
end 'churned'

function takeNums(consumes m MaybeNums) returns Count
	churn()
	return match m 'm'
		some(xs) gives xs.count()
		none gives 0 as Count
	end 'm'
end 'takeNums'

function takeInner(consumes m MaybeInner) returns String
	churn()
	return match m 'm'
		some(i) gives "{i.k}{i.label}"
		none gives "-"
	end 'm'
end 'takeInner'

function lendInner(m MaybeInner) returns String
	churn()
	return match m 'm'
		some(i) gives "{i.k}{i.label}"
		none gives "-"
	end 'm'
end 'lendInner'

function takeAll(consumes xs Inners) returns Count
	churn()
	return xs.count()
end 'takeAll'

function main() returns ExitCode
	match K.n2 'a'
		some(xs) then print("{churned()}{xs.count()} ")
		none then print("- ")
	end 'a'
	match K.i3 'b'
		some(i) then print("{churned()}{i.k}{i.label} ")
		none then print("- ")
	end 'b'
	match K.i4 'c'
		some(i) then print("{churned()}{i.k}{i.label} ")
		none then print("- ")
	end 'c'
	print("{takeNums(K.n2)} {takeInner(K.i3)} {takeInner(K.i4)} {takeInner(K.i0)} {lendInner(K.i3)} {lendInner(K.i0)} {takeAll(K.inners)}\n")
	let same = K.label == "label"
	let t = K.t2
	let u = t.isSome()
	print("{same} {u} {K.label} {K.nums.count()}\n")
	var held = K.inners
	held.push(Inner.make(9))
	churn()
	for i in K.inners 'i'
		print("{i.k}{i.label} ")
	end 'i'
	print("{held.count()}\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none

	function isSome() returns bool
		return match self 'slot'
			some(_) gives true
			none gives false
		end 'slot'
	end 'isSome'
end 'Slot'
```
```exitcode
0
```
```stdout
3 6made 1base 3 6made 1base - 6made - 2
true true label 3
2made 1base 3
```

<!-- test: arrays-of-options-held-by-a-niche-in-constants -->
Arrays of Options held by a niche (a range below and above, a negative range, a bool, an enum) and a packed array of an enum, in constants.
```maxon
typealias Small = int(0 to 100)

typealias Signed = int(-5 to 5)

typealias High = int(200 to 255)

typealias MaybeSmall = Slot with Small

typealias MaybeSigned = Slot with Signed

typealias MaybeHigh = Slot with High

typealias MaybeBool = Slot with bool

enum Color
	red
	green
	blue
end 'Color'

typealias MaybeColor = Slot with Color

type K
	static let smalls = [MaybeSmall.none, MaybeSmall.some(100), MaybeSmall.some(0)]
	static let signeds = [MaybeSigned.none, MaybeSigned.some(-5), MaybeSigned.some(5)]
	static let highs = [MaybeHigh.none, MaybeHigh.some(200), MaybeHigh.some(255)]
	static let bools = [MaybeBool.none, MaybeBool.some(true), MaybeBool.some(false)]
	static let colors = [MaybeColor.none, MaybeColor.some(Color.blue), MaybeColor.some(Color.red)]
	static let packed = [Color.blue, Color.red]
	static let ranges = [-5, 5, 0] as Array with Signed
end 'K'

function main() returns ExitCode
	for m in K.smalls 's'
		match m 'm'
			some(v) then print("{v} ")
			none then print("- ")
		end 'm'
	end 's'
	for m in K.signeds 'g'
		match m 'm'
			some(v) then print("{v} ")
			none then print("- ")
		end 'm'
	end 'g'
	for m in K.highs 'h'
		match m 'm'
			some(v) then print("{v} ")
			none then print("- ")
		end 'm'
	end 'h'
	for m in K.bools 'b'
		match m 'm'
			some(v) then print("{v} ")
			none then print("- ")
		end 'm'
	end 'b'
	for m in K.colors 'c'
		match m 'm'
			some(v) then print("{v.name} ")
			none then print("- ")
		end 'm'
	end 'c'
	for c in K.packed 'p'
		print("{c.name} ")
	end 'p'
	for r in K.ranges 'r'
		print("{r} ")
	end 'r'
	print("\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
- 100 0 - -5 5 - 200 255 - true false - blue red blue red -5 5 0 
```

<!-- test: constants-of-records-held-in-place-and-tuples -->
Constants of a record held in place, of tuples and of a record holding one beside Slot fields, bound, copied and read in loops.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias MaybeNums = Slot with Nums

type P
	export var x as Num
	export var y as Num
	static let origin = P{x: 1, y: 2}
	static let all = [P{x: 3, y: 4}, P.origin]
end 'P'

typealias MaybeP = Slot with P

type Q
	export var p as P
	export var name as String
	export var more as MaybeNums
	export var mp as MaybeP
	static let one = Q{p: P.origin, name: "q", more: MaybeNums.none, mp: MaybeP.none}
	static let two = Q{p: P.origin, name: "q2", more: MaybeNums.some([1]), mp: MaybeP.some(P.origin)}
	static let qs = [Q.one, Q.two]
end 'Q'

type K
	static let pair = (1, 2)
	static let mixed = (3, "three")
	static let deep = ((1, 2), "x")
end 'K'

function showQ(q Q) returns String
	let m = match q.more 'm'
		some(xs) gives xs.count()
		none gives 0 as Count
	end 'm'
	let mp = match q.mp 'mp'
		some(pp) gives pp.x
		none gives -1 as Num
	end 'mp'
	return "{q.p.x}{q.p.y}{q.name}{m}{mp}"
end 'showQ'

function main() returns ExitCode
	let o = P.origin
	var v = P.origin
	v.x = 10
	let (a, b) = K.pair
	let (c, d) = K.mixed
	let (ef, g) = K.deep
	let (e, f) = ef
	print("{o.x}{o.y} {v.x} {a}{b} {c}{d} {e}{f}{g}\n")
	for p in P.all 'p'
		print("{p.x}{p.y} ")
	end 'p'
	print("\n{showQ(Q.one)} {showQ(Q.two)}\n")
	for q in Q.qs 'q'
		print("{showQ(q)} ")
	end 'q'
	print("\n")
	return 0
end 'main'

union Slot uses T
	some(value T)
	none
end 'Slot'
```
```exitcode
0
```
```stdout
12 10 12 3three 12x
34 12 
12q0-1 12q211
12q0-1 12q211 
```

<!-- test: a-constant-built-from-a-literal-of-bare-numbers-refit-to-bytes -->
A constant that a literal factory and an array literal build from a module let of bare numbers, refit to a byte array and a narrow range.
```maxon
typealias Small = int(0 to 255)

typealias Smalls = Array with Small

typealias Rows = Array with ByteArray

let primes = [2, 3, 5, 250]

type H
	export var b as ByteArray
	export var s as Smalls

	static function create(consumes b ByteArray, consumes s Smalls) returns Self
		return Self{b: b, s: s}
	end 'create'
end 'H'

type K
	static let one = H.create(primes, s: primes)
	static let rows = [primes, primes] as Rows
end 'K'

function main() returns ExitCode
	let h = K.one
	var total = 0 as Count
	for x in h.b 'b'
		total = try total + x as Count otherwise 0
	end 'b'
	for x in h.s 's'
		total = try total + x as Count otherwise 0
	end 's'
	for r in K.rows 'r'
		for x in r 'x'
			total = try total + x as Count otherwise 0
		end 'x'
	end 'r'
	print("{h.b.count()} {h.s.count()} {total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 4 1040
```

<!-- test: constants-passed-to-async-calls -->
Constants built where they are read and laid out in the data, passed to async calls that run while the caller churns the heap.
```maxon
typealias Num = int(i64.min to i64.max)

typealias Nums = Array with Num

typealias Strs = Array with String

type Rec
	export var n as Num
	export var tag as String
	static function make(n Num) returns Rec
		return Rec{n: n, tag: "n{n}"}
	end 'make'
	static function plain(n Num) returns Rec
		return Rec{n: n, tag: "plain"}
	end 'plain'
	static let built = Rec.make(5)
	static let boxed = Rec.plain(6)
	static let builts = [Rec.make(1), Rec.make(2)]
	static let boxeds = [Rec.plain(3), Rec.plain(4)]
end 'Rec'

function churn()
	var scratch = Nums from [999, 888, 777, 666]
	scratch.push(555)
	var t = Strs.create(0)
	t.push("x{1}")
	t.push("y{2}")
end 'churn'

function work(r Rec) returns String
	churn()
	return "{r.n}{r.tag}"
end 'work'

function workAll(rs Array with Rec) returns String
	churn()
	var out = ""
	for r in rs 'r'
		out = "{out}{r.n}{r.tag},"
	end 'r'
	return out
end 'workAll'

function main() returns ExitCode
	let p1 = async work(Rec.built)
	let p2 = async work(Rec.boxed)
	let p3 = async workAll(Rec.builts)
	let p4 = async workAll(Rec.boxeds)
	let p5 = async work(Rec.boxed)
	churn()
	let r1 = await p1
	let r2 = await p2
	let r3 = await p3
	let r4 = await p4
	let r5 = await p5
	print("{r1} {r2} {r3} {r4} {r5}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5n5 6plain 1n1,2n2, 3plain,4plain, 6plain
```
