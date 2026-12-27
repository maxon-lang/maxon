---
feature: generic-functions
status: experimental
keywords: [function, static, uses, where, generic, inference, Equatable, Comparable]
category: type-system
---

# Generic Functions

## Documentation

A free function or a `static` method may declare type parameters with `uses`, and constrain them with
`where`, in the same words a generic type uses. `uses` follows the parameter list and `where` closes the
declaration line, after `returns` and `throws`:

```text
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'

	return b.clone()
end 'larger'
```

A call never names `T`: it is inferred from the arguments whose parameters are declared `T`.

- Arguments of one alias give that alias. Two different aliases give their nearest common ancestor under
  `implements`; two aliases with no common ancestor are refused (**E3180**), as are any other arguments that no one type
  holds.
- An argument with no alias — a literal, an arithmetic result over literals — adopts the alias of the
  other arguments, so `larger(xs.count(), b: 3)` is an `ElementIndex` and `larger(2 + 2, b: 4)` a plain
  `int`. A float literal is a `float`.
- Every type parameter must be the declared type of at least one parameter (**E3179**).
- An inferred type that does not conform to a `where` interface is **E3017**.
- A type parameter binds a number (a ranged typealias included), `String`, `bool`, `Character`, a `type`
  declaration or an enum; an argument of any other kind, a generic instance whichever typealias names it
  among them, is **E3181**.

The body of a generic function is checked once, against its bounds: it may call the requirements of the interfaces
its `where` clause names and the methods of an `extension` of them, and use what they give (`a > b` for a `Comparable`,
`"{a}"` for a `Stringable`), and nothing else of `T`. A method that is no requirement, a field, or a `match` on a value of
`T` is refused in the body, whatever the visibility of the caller's type; a value of `T` is returned with `.clone()`, so
the bound includes `Copyable`. Every integer and float type, every alias of one, `String`, `bool` and `Character` are
`Equatable`; the numeric types, `String` and `Character` are also `Comparable`. A record that implements `Comparable` is
ordered by `<`, `>`, `<=` and `>=` through its `compare`.

Because the body is checked against the bounds and not against the caller's type, a generic of one module calls the
requirements of a type the caller keeps unexported: the caller that passed the type granted the conformance. A generic
function follows the visibility rules of any function, so one called from another module is `export`ed and named with its
module, and a bare name that two modules export is refused.

A generic function and a non-generic one of the same name in one directory are two declarations of one name
(**E3006**), and so are two generic ones.

## Tests

<!-- test: infers-from-plain-ints -->
```maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function main() returns ExitCode
	print("{larger(3, b: 7)} {larger(10, b: 2)}\n")
	return 0
end 'main'
```
```stdout
7 10
```

<!-- test: infers-element-index-from-count-and-a-literal -->
```maxon
typealias Row = int(0 to 100)

typealias RowArray = Array with Row

function same(a T, b T) uses T returns T where T implements Equatable and Copyable
	if a == b 'equal'
		return a.clone()
	end 'equal'
	return b.clone()
end 'same'

function takesIndex(i ElementIndex) returns ElementIndex
	return i
end 'takesIndex'

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(1)
	rows.push(2)
	rows.push(3)
	let n = same(rows.count(), b: 3)
	print("{takesIndex(n)}\n")
	return 0
end 'main'
```
```stdout
3
```

<!-- test: error.an-inferred-count-is-nominal -->
```maxon
typealias Row = int(0 to 100)

typealias RowArray = Array with Row

function same(a T, b T) uses T returns T where T implements Equatable and Copyable
	return a.clone()
end 'same'

function takesRow(r Row) returns Row
	return r
end 'takesRow'

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(1)
	print("{takesRow(same(rows.count(), b: 3))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-functions/error.an-inferred-count-is-nominal.maxon:17:10: argument type mismatch for 'r': expected 'Row', got 'Count' — 'Row' does not hold every value of 'Count': cast it with 'as Row', which fails or converts a value outside 'Row', or give it a type that 'Row' holds
```

<!-- test: two-aliases-infer-their-nearest-common-ancestor -->
```maxon
typealias Distance = int(0 to 1000)

typealias Meters = int(0 to 100) implements Distance

typealias Feet = int(0 to 300) implements Distance

function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function takesDistance(d Distance) returns Distance
	return d
end 'takesDistance'

function main() returns ExitCode
	let m = 40 as Meters
	let f = 120 as Feet
	print("{takesDistance(larger(m, b: f))}\n")
	return 0
end 'main'
```
```stdout
120
```

<!-- test: error.the-common-ancestor-is-neither-argument -->
```maxon
typealias Distance = int(0 to 1000)

typealias Meters = int(0 to 100) implements Distance

typealias Feet = int(0 to 300) implements Distance

function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function takesMeters(m Meters) returns Meters
	return m
end 'takesMeters'

function main() returns ExitCode
	let m = 40 as Meters
	let f = 12 as Feet
	print("{takesMeters(larger(m, b: f))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/generic-functions/error.the-common-ancestor-is-neither-argument.maxon:22:10: argument type mismatch for 'm': expected 'Meters', got 'Distance' — 'Meters' does not hold every value of 'Distance': cast it with 'as Meters', which fails or converts a value outside 'Meters', or give it a type that 'Meters' holds
```

<!-- test: error.sibling-aliases-with-no-common-ancestor -->
```maxon
typealias Apples = int(0 to 100)

typealias Oranges = int(0 to 100)

function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function main() returns ExitCode
	let a = 3 as Apples
	let o = 4 as Oranges
	print("{larger(a, b: o)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3180: specs/generic-functions/error.sibling-aliases-with-no-common-ancestor.maxon:16:23: the arguments of 'larger' give type parameter 'T' no one type: 'Apples' and 'Oranges' share no alias they both implement, and argument 1 gives 'Apples'
```

<!-- test: error.two-files-same-range-limits-give-no-one-type -->
Three files in three directories each declare an unmarked `Limit`: `a/a.maxon` and `b/b.maxon` over one
range, `c/c.maxon` over another. The first two are still two declarations, so a value of each gives `T`
two types. The exported fields that carry those values name an unmarked alias, which E3167 refuses too.
```maxon
// --- file: a/a.maxon
typealias Limit = int(0 to 9)

export type Ha
	export var v as Limit

	export static function make() returns Ha
		return Ha{v: 3}
	end 'make'
end 'Ha'

// --- file: b/b.maxon
typealias Limit = int(0 to 9)

export type Hb
	export var v as Limit

	export static function make() returns Hb
		return Hb{v: 4}
	end 'make'
end 'Hb'

// --- file: c/c.maxon
typealias Limit = int(0 to 5)

export function smallOk() returns bool
	let low = 1 as Limit
	return low == 1
end 'smallOk'

// --- file: main.maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function main() returns ExitCode
	if c.smallOk() 'ok'
		print("{larger(a.Ha.make().v, b: b.Hb.make().v)}\n")
	end 'ok'
	return 0
end 'main'
```
```maxoncstderr
error E3167: a/specs/generic-functions/error.two-files-same-range-limits-give-no-one-type.maxon:6:18: exported field 'a.Ha.v' names unexported typealias 'Limit' in its type
error E3167: b/specs/generic-functions/error.two-files-same-range-limits-give-no-one-type.maxon:17:18: exported field 'b.Hb.v' names unexported typealias 'Limit' in its type
error E3180: specs/generic-functions/error.two-files-same-range-limits-give-no-one-type.maxon:42:36: the arguments of 'larger' give type parameter 'T' no one type: 'a.Limit' and 'b.Limit' share no alias they both implement, and argument 1 gives 'a.Limit'
```

<!-- test: error.a-record-that-is-not-equatable -->
```maxon
type Crate
	export var size as CrateSize

	static function create(size CrateSize) returns Self
		return Self{size: size}
	end 'create'
end 'Crate'

typealias CrateSize = int(0 to 100)

function same(a T, b T) uses T returns bool where T implements Equatable
	return a == b
end 'same'

function main() returns ExitCode
	let c = Crate.create(1)
	let d = Crate.create(1)
	print("{same(c, b: d)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/generic-functions/error.a-record-that-is-not-equatable.maxon:19:10: 'Crate' must be Equatable for 'T': declare 'type Crate implements stdlib.core.Equatable' and add the method(s) equals
```

<!-- test: error.an-uninferable-type-parameter -->
```maxon
typealias Count = int(0 to 100)

function make(n Count) uses T returns Count
	return n
end 'make'

function main() returns ExitCode
	print("{make(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3179: specs/generic-functions/error.an-uninferable-type-parameter.maxon:4:29: type parameter 'T' of 'make' cannot be inferred: no parameter is declared 'T'. Declare a parameter whose type is 'T', so that a call can infer it from its argument
```

<!-- test: error.an-argument-from-an-undefined-call-is-the-only-report-of-a-generic-call -->
The type parameter cannot be inferred from an argument whose type nothing knows, and that argument has
already been refused at its call, so inference reports nothing.
```maxon
typealias Integer = int(i64.min to i64.max)

function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	return a.clone() if a > b else b.clone()
end 'larger'

function main() returns ExitCode
	return larger(1 as Integer, b: frobnicate(2)) as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:9:33: call to undefined function 'frobnicate'
```

<!-- test: a-generic-static-method -->
```maxon
type MathUtil
	static function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
		if a > b 'first'
			return a.clone()
		end 'first'
		return b.clone()
	end 'larger'
end 'MathUtil'

function main() returns ExitCode
	print("{MathUtil.larger(4, b: 9)} {MathUtil.larger(2.5, b: 1.5)}\n")
	return 0
end 'main'
```
```stdout
9 2.5
```

<!-- test: a-generic-instance-method -->
An instance method of a type with no `uses` list may declare type parameters of its own.
```maxon
typealias Score = int(0 to 100)

type Tally
	var total as Score

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function describe(v T) uses T returns String where T implements Stringable
		return "{self.total}:{v}"
	end 'describe'
end 'Tally'

function main() returns ExitCode
	let t = Tally.create()
	print("{t.describe("a")} {t.describe(7)}\n")
	return 0
end 'main'
```
```stdout
0:a 0:7
```

<!-- test: error.a-method-of-a-generic-type-declares-its-own-type-parameter -->
```maxon
type Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function pair(other U) uses U returns String
		return "{other}"
	end 'pair'
end 'Box'

function main() returns ExitCode
	let b = Box.create(1)
	print("{b.pair(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: <fragment>:9:11: Unsupported: a method of the generic type 'Box' declaring type parameters of its own — declare it as a `static function` or on a type with no `uses` list
```

<!-- test: a-comparable-record-is-ordered-by-less-than -->
```maxon
typealias VersionNumber = int(0 to 1000)

type Version implements Comparable
	export var number as VersionNumber

	static function create(number VersionNumber) returns Self
		return Self{number: number}
	end 'create'

	function compare(other Self) returns Ordering
		if self.number < other.number 'older'
			return Ordering.lessThan
		end 'older'
		if self.number > other.number 'newer'
			return Ordering.greaterThan
		end 'newer'
		return Ordering.equalTo
	end 'compare'
end 'Version'

function smaller(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a < b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'smaller'

function main() returns ExitCode
	let v = smaller(Version.create(12), b: Version.create(7))
	print("{v.number}\n")
	return 0
end 'main'
```
```stdout
7
```

<!-- test: built-in-types-are-equatable-and-comparable -->
```maxon
typealias Score = int(0 to 100)

typealias Ratio = float(0.0 to 1.0)

function smaller(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a < b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'smaller'

function same(a T, b T) uses T returns bool where T implements Equatable
	return a == b
end 'same'

function main() returns ExitCode
	let s = smaller(80 as Score, b: 35 as Score)
	let r = smaller(0.75 as Ratio, b: 0.25 as Ratio)
	let w = smaller("pear", b: "apple")
	print("{s} {r} {w}\n")
	print("{same(s, b: 35)} {same(r, b: 0.5)} {same(w, b: "apple")} {same(true, b: true)}\n")
	return 0
end 'main'
```
```stdout
35 0.25 apple
true false true true
```

<!-- test: two-instantiations-in-one-program -->
```maxon
function twice(a T) uses T returns String where T implements Stringable
	return "{a}{a}"
end 'twice'

function main() returns ExitCode
	print("{twice(21)} {twice(1.25)}\n")
	return 0
end 'main'
```
```stdout
2121 1.251.25
```

<!-- test: an-exported-generic-function-is-called-from-another-file -->
```maxon
// --- file: lib/lib.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

// --- file: main.maxon
typealias Score = int(0 to 100)

function main() returns ExitCode
	print("{lib.larger(3 as Score, b: 8 as Score)} {lib.larger("fig", b: "date")}\n")
	return 0
end 'main'
```
```stdout
8 fig
```

<!-- test: interpolation-in-a-generic-body -->
```maxon
typealias Score = int(0 to 100)

function describe(v T) uses T returns String where T implements Stringable
	return "<{v}>"
end 'describe'

function main() returns ExitCode
	print("{describe(7 as Score)} {describe("hi")} {describe(1.5)} {describe(false)}\n")
	return 0
end 'main'
```
```stdout
<7> <hi> <1.5> <false>
```

<!-- test: a-generic-call-feeds-another -->
```maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function main() returns ExitCode
	print("{larger(larger(3, b: 9), b: 5)}\n")
	return 0
end 'main'
```
```stdout
9
```

<!-- test: a-record-argument-is-its-callers-own-type -->
```maxon
// --- file: lib/lib.maxon
typealias Point = int(0 to 10)

export function smaller(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a < b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'smaller'

export function libraryPoint() returns String
	let p = 7 as Point
	return "lib{p}"
end 'libraryPoint'

// --- file: main.maxon
typealias Rank = int(0 to 100)

type Point implements Comparable
	export var rank as Rank

	static function create(rank Rank) returns Self
		return Self{rank: rank}
	end 'create'

	function compare(other Self) returns Ordering
		if self.rank < other.rank 'lower'
			return Ordering.lessThan
		end 'lower'
		if self.rank > other.rank 'higher'
			return Ordering.greaterThan
		end 'higher'
		return Ordering.equalTo
	end 'compare'
end 'Point'

function main() returns ExitCode
	let p = lib.smaller(Point.create(9), b: Point.create(3))
	print("{p.rank} {lib.libraryPoint()}\n")
	return 0
end 'main'
```
```stdout
3 lib7
```

<!-- test: an-exported-requirement-reached-only-through-an-instance-is-used -->
```maxon
// --- file: lib/lib.maxon
export function smaller(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a < b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'smaller'

// --- file: point/point.maxon
export typealias Rank = int(0 to 100)

export type Point implements Comparable
	export var rank as Rank

	export static function create(rank Rank) returns Self
		return Self{rank: rank}
	end 'create'

	export function compare(other Self) returns Ordering
		if self.rank < other.rank 'lower'
			return Ordering.lessThan
		end 'lower'
		if self.rank > other.rank 'higher'
			return Ordering.greaterThan
		end 'higher'
		return Ordering.equalTo
	end 'compare'
end 'Point'

// --- file: main.maxon
function main() returns ExitCode
	let p = lib.smaller(point.Point.create(9), b: point.Point.create(3))
	print("{p.rank}\n")
	return 0
end 'main'
```
```stdout
3
```

<!-- test: error.a-generic-body-cannot-call-a-method-that-is-no-requirement -->
A generic body is checked once, against its bounds: `weigh` calls `heavy`, a method of the caller's `Point` that the constraining interface does not declare, and the call is refused in the body, whatever the visibility of `Point`.
```maxon
// --- file: lib/lib.maxon
export function weigh(a T, b T) uses T returns bool where T implements Comparable
	if a < b 'first'
		return a.heavy()
	end 'first'
	return b.heavy()
end 'weigh'

// --- file: main.maxon
typealias Rank = int(0 to 100)

type Point implements Comparable
	export var rank as Rank

	static function create(rank Rank) returns Self
		return Self{rank: rank}
	end 'create'

	function heavy() returns bool
		return self.rank > 5
	end 'heavy'

	function compare(other Self) returns Ordering
		if self.rank < other.rank 'lower'
			return Ordering.lessThan
		end 'lower'
		return Ordering.equalTo
	end 'compare'
end 'Point'

function main() returns ExitCode
	print("{lib.weigh(Point.create(9), b: Point.create(3))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: lib/<fragment>:5:12: Unsupported: no requirement named 'heavy' is provided by the constraints on type parameter 'T' — a method call on a value whose type is an interface, or on a constrained type parameter, dispatches through a witness table, so the method has to be one that interface declares
```

<!-- test: a-generic-in-another-module-calls-a-requirement-of-a-type-it-cannot-name -->
A requirement the `where` clause names is the constraining interface's surface, so the generic calls it by name even where the type that satisfies it, the caller's unexported `Point`, is hidden from the generic's module.
```maxon
// --- file: lib/lib.maxon
export function smaller(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a.compare(b) == Ordering.lessThan 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'smaller'

// --- file: main.maxon
typealias Rank = int(0 to 100)

type Point implements Comparable
	export var rank as Rank

	static function create(rank Rank) returns Self
		return Self{rank: rank}
	end 'create'

	function compare(other Self) returns Ordering
		if self.rank < other.rank 'lower'
			return Ordering.lessThan
		end 'lower'
		if self.rank > other.rank 'higher'
			return Ordering.greaterThan
		end 'higher'
		return Ordering.equalTo
	end 'compare'
end 'Point'

function main() returns ExitCode
	let p = lib.smaller(Point.create(9), b: Point.create(3))
	print("{p.rank}\n")
	return 0
end 'main'
```
```stdout
3
```

<!-- test: a-closure-in-a-generic-of-another-module-calls-a-requirement-of-a-type-it-cannot-name -->
A closure written in a generic function reaches the same surface the generic does, so it calls the requirement too.
```maxon
// --- file: lib/lib.maxon
export function smallerVia(a T, b T) uses T returns T where T implements Comparable and Copyable
	let firstIsSmaller = function() gives a.compare(b) == Ordering.lessThan
	if firstIsSmaller() 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'smallerVia'

// --- file: main.maxon
typealias Rank = int(0 to 100)

type Point implements Comparable
	export var rank as Rank

	static function make(rank Rank) returns Self
		return Self{rank: rank}
	end 'make'

	function compare(other Self) returns Ordering
		if self.rank < other.rank 'lower'
			return Ordering.lessThan
		end 'lower'
		if self.rank > other.rank 'higher'
			return Ordering.greaterThan
		end 'higher'
		return Ordering.equalTo
	end 'compare'
end 'Point'

function main() returns ExitCode
	let p = lib.smallerVia(Point.make(9), b: Point.make(3))
	print("{p.rank}\n")
	return 0
end 'main'
```
```stdout
3
```

<!-- test: a-generic-in-another-module-calls-an-extension-method-of-its-constraint-on-a-type-it-cannot-name -->
An `extension` of the constraining interface is that interface's surface too, so the generic calls its methods on a type it cannot name.
```maxon
// --- file: lib/lib.maxon
export typealias Score = int(i64.min to i64.max)

export interface Ranked
	function rank() returns Score
end 'Ranked'

extension Ranked
	function doubledRank() returns Score
		return try self.rank() * 2 otherwise panic("out of range")
	end 'doubledRank'
end 'Ranked'

export function doubled(a T) uses T returns Score where T implements Ranked
	return a.doubledRank()
end 'doubled'

// --- file: main.maxon
type Point implements lib.Ranked
	var value as lib.Score

	static function make(value lib.Score) returns Self
		return Self{value: value}
	end 'make'

	function rank() returns lib.Score
		return self.value
	end 'rank'
end 'Point'

function main() returns ExitCode
	print("{lib.doubled(Point.make(21))}\n")
	return 0
end 'main'
```
```stdout
42
```

<!-- test: an-extension-method-calls-an-unmarked-requirement-of-a-conformer-in-another-module -->
An `extension` body calls a requirement through the interface's surface, so the conformer's implementation may be unmarked in a module the extension cannot see. The extension's method is exported, so the caller reaches it.
```maxon
// --- file: lib/lib.maxon
export typealias Score = int(i64.min to i64.max)

export interface Ranked
	function rank() returns Score
end 'Ranked'

extension Ranked
	export function doubledRank() returns Score
		return try self.rank() * 2 otherwise panic("out of range")
	end 'doubledRank'
end 'Ranked'

// --- file: main.maxon
type Point implements lib.Ranked
	var value as lib.Score

	static function make(value lib.Score) returns Self
		return Self{value: value}
	end 'make'

	function rank() returns lib.Score
		return self.value
	end 'rank'
end 'Point'

function main() returns ExitCode
	print("{Point.make(21).doubledRank()}\n")
	return 0
end 'main'
```
```stdout
42
```

<!-- test: error.a-generic-body-cannot-read-a-field-named-like-a-method-of-its-constraint -->
What a constraint grants is its methods. A field of the same name is a member of the caller's type, and a generic body, checked once against its bounds, has no field of `T` to read.
```maxon
// --- file: lib/lib.maxon
export typealias Score = int(i64.min to i64.max)

export interface Ranked
	function rank() returns Score
end 'Ranked'

extension Ranked
	function tally() returns Score
		return self.rank()
	end 'tally'
end 'Ranked'

export function tallyOf(a T) uses T returns Score where T implements Ranked
	return a.tally
end 'tallyOf'

// --- file: main.maxon
type Point implements lib.Ranked
	export var tally as lib.Score

	static function make(tally lib.Score) returns Self
		return Self{tally: tally}
	end 'make'

	function rank() returns lib.Score
		return self.tally
	end 'rank'
end 'Point'

function main() returns ExitCode
	print("{lib.tallyOf(Point.make(7))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3018: lib/<fragment>:16:11: type 'T' has no field named 'tally'
```

<!-- test: an-enum-argument-is-its-callers-own-type -->
```maxon
// --- file: lib/lib.maxon
typealias Shade = int(0 to 10)

export function same(a T, b T) uses T returns bool where T implements Equatable
	return a == b
end 'same'

export function libraryShade() returns String
	let s = 7 as Shade
	return "lib{s}"
end 'libraryShade'

// --- file: main.maxon
enum Shade
	light
	dark
end 'Shade'

function main() returns ExitCode
	print("{lib.same(Shade.light, b: Shade.dark)} {lib.same(Shade.dark, b: Shade.dark)} {lib.libraryShade()}\n")
	return 0
end 'main'
```
```stdout
false true lib7
```

<!-- test: error.two-files-of-one-directory-each-declare-a-private-generic-of-one-name -->
Free functions are scoped by directory, so two files of one directory declare `pick` twice whether each is unmarked or not.
```maxon
// --- file: a.maxon
function pick(a T) uses T returns T
	return a
end 'pick'

export function fromA() returns String
	return "a{pick(1)}"
end 'fromA'

// --- file: main.maxon
function pick(a T) uses T returns T
	return a + a
end 'pick'

function main() returns ExitCode
	print("{fromA()} b{pick(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3006: <fragment>:12:10: duplicate definition of 'pick' — already declared as `function pick`
```

<!-- test: error.a-private-generic-is-not-callable-from-another-file -->
```maxon
// --- file: a/a.maxon
function pick(a T) uses T returns T where T implements Copyable
	return a.clone()
end 'pick'

export function fromA() returns String
	return "a{pick(1)}"
end 'fromA'

// --- file: main.maxon
function main() returns ExitCode
	print("{a.fromA()} {pick(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3008: specs/generic-functions/error.a-private-generic-is-not-callable-from-another-file.maxon:13:22: 'pick' is not exported from module a: mark it 'export' to use it from the project root
```

<!-- test: a-private-generic-is-bound-past-another-directorys-exported-generic-of-one-name -->
`a/` calls its own unmarked `larger`; the root sees only `b/`'s exported one, which returns the smaller argument so the binding shows.
```maxon
// --- file: a/a.maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

export function runA()
	print("a {larger(3, b: 7)}\n")
end 'runA'

// --- file: b/b.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return b.clone()
	end 'first'
	return a.clone()
end 'larger'

// --- file: main.maxon
function main() returns ExitCode
	a.runA()
	print("main {b.larger(10, b: 2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a 7
main 2
```

<!-- test: two-same-named-files-in-two-directories-each-bind-their-own-private-generic -->
An unmarked declaration coexists with anything, so two `util.maxon` files each call their own `larger`; `b/`'s returns the smaller argument so the binding shows.
```maxon
// --- file: a/util.maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

export function runA()
	print("a {larger(3, b: 7)} {larger(10, b: 2)}\n")
end 'runA'

// --- file: b/util.maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return b.clone()
	end 'first'
	return a.clone()
end 'larger'

export function runB()
	print("b {larger(larger(3, b: 9), b: 5)}\n")
end 'runB'

// --- file: main.maxon
function main() returns ExitCode
	a.runA()
	b.runB()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a 7 10
b 3
```

<!-- test: a-trailing-comma-after-uses-is-accepted -->
```maxon
function pick(a T) uses T, returns T where T implements Copyable
	return a.clone()
end 'pick'

function main() returns ExitCode
	print("{pick(4)}\n")
	return 0
end 'main'
```
```stdout
4
```

<!-- test: error.expect-close-takes-floats -->
```maxon
function main() returns ExitCode
	try Expect.close("a", expected: "b", within: 0.1) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:3:13: argument type mismatch for 'actual': expected 'AssertedReal', got 'String'
```

<!-- test: error.an-undeclared-argument-is-reported-once -->
```maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function main() returns ExitCode
	print("{larger(nope(), b: 5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: specs/generic-functions/error.an-undeclared-argument-is-reported-once.maxon:10:17: call to undefined function 'nope'
```

<!-- test: two-same-named-files-in-two-directories-each-bind-their-own-directorys-generic -->
The same pair with the generic declared in a sibling file of its caller: one file name in two directories, one unmarked
generic of one name, one line and column.
```maxon
// --- file: a/util.maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

// --- file: a/run.maxon
export function runA()
	print("a {larger(3, b: 7)}\n")
end 'runA'

// --- file: b/util.maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

// --- file: b/run.maxon
export function runB()
	print("b {larger(larger(3, b: 9), b: 5)}\n")
end 'runB'

// --- file: main.maxon
function main() returns ExitCode
	a.runA()
	b.runB()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a 7
b 9
```


<!-- test: two-directories-each-export-a-generic-of-one-name-and-each-qualifier-reaches-its-own -->
Free functions are scoped by directory, so two directories may each export a generic `larger`. `alpha/`'s returns the greater argument and `beta/`'s the lesser, so a qualifier that reached the other directory's function shows in the output.
```maxon
// --- file: alpha/a.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

// --- file: beta/b.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return b.clone()
	end 'first'
	return a.clone()
end 'larger'

// --- file: main.maxon
function main() returns ExitCode
	print("{alpha.larger(3, b: 7)} {beta.larger(3, b: 7)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 3
```


<!-- test: error.a-bare-call-to-a-generic-two-modules-export-is-refused -->
Two modules export a generic `larger` and the root calls it bare: another module's names are named with the module, so the bare name is refused, and the refusal names the two qualified spellings.
```maxon
// --- file: alpha/a.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

// --- file: beta/b.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return b.clone()
	end 'first'
	return a.clone()
end 'larger'

// --- file: main.maxon
function main() returns ExitCode
	print("{larger(3, b: 7)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:20:10: call to undefined function 'larger': a declaration of another module is named with its module, as 'alpha.larger' or 'beta.larger'
```


<!-- test: a-bare-generic-call-in-each-declaring-directory-reaches-that-directorys-own -->
Two directories each declare a `public` generic `larger` and each calls it bare, so each call means its own directory's function.
```maxon
// --- file: alpha/a.maxon
public function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

export function runA()
	print("a {larger(3, b: 7)}\n")
end 'runA'

// --- file: beta/b.maxon
public function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return b.clone()
	end 'first'
	return a.clone()
end 'larger'

export function runB()
	print("b {larger(3, b: 7)}\n")
end 'runB'

// --- file: main.maxon
function main() returns ExitCode
	alpha.runA()
	beta.runB()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a 7
b 3
```


<!-- test: an-exported-generic-and-another-directorys-exported-non-generic-of-one-name-both-stand -->
`alpha/` exports a generic `pick` and `beta/` a non-generic one, and each qualifier reaches its own.
```maxon
// --- file: alpha/a.maxon
export function pick(a T) uses T returns T where T implements Copyable
	return a.clone()
end 'pick'

// --- file: beta/b.maxon
export typealias Reps = int(0 to 100)

export function pick(n Reps) returns Reps
	return try n + n otherwise panic("out of range")
end 'pick'

// --- file: main.maxon
function main() returns ExitCode
	print("{alpha.pick("x")} {beta.pick(4)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
x 8
```


<!-- test: an-exported-non-generic-and-another-directorys-exported-generic-of-one-name-both-stand -->
The pair of the case above in the other declaration order: the non-generic `pick` is in `alpha/` and the generic one in `beta/`.
```maxon
// --- file: alpha/a.maxon
export typealias Reps = int(0 to 100)

export function pick(n Reps) returns Reps
	return try n + n otherwise panic("out of range")
end 'pick'

// --- file: beta/b.maxon
export function pick(a T) uses T returns T where T implements Copyable
	return a.clone()
end 'pick'

// --- file: main.maxon
function main() returns ExitCode
	print("{alpha.pick(4)} {beta.pick("x")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 x
```


<!-- test: a-root-generic-owns-the-bare-name-beside-a-subdirectorys-exported-generic-of-one-name -->
A root generic `larger` keeps the bare name, so the bare call reaches it, and the subdirectory's is reached through its qualifier.
```maxon
// --- file: sub/s.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return b.clone()
	end 'first'
	return a.clone()
end 'larger'

// --- file: main.maxon
function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

function main() returns ExitCode
	print("{larger(3, b: 7)} {sub.larger(3, b: 7)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 3
```


<!-- test: an-exported-generic-no-other-directory-declares-is-called-through-its-directory -->
```maxon
// --- file: lib/l.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	if a > b 'first'
		return a.clone()
	end 'first'
	return b.clone()
end 'larger'

// --- file: main.maxon
function main() returns ExitCode
	print("{lib.larger(3, b: 7)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```


<!-- test: error.two-files-of-one-directory-declare-a-generic-beside-another-directorys-generic-of-one-name -->
Another directory declaring the name does not make room for a second declaration in `alpha/`.
```maxon
// --- file: alpha/a.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable
	if a > b 'first'
		return a
	end 'first'
	return b
end 'larger'

// --- file: alpha/b.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable
	if a > b 'first'
		return b
	end 'first'
	return a
end 'larger'

// --- file: beta/c.maxon
export function larger(a T, b T) uses T returns T where T implements Comparable and Copyable
	return a.clone()
end 'larger'

// --- file: main.maxon
function main() returns ExitCode
	print("{alpha.larger(3, b: 7)} {beta.larger(3, b: 7)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3006: alpha/specs/generic-functions/error.two-files-of-one-directory-declare-a-generic-beside-another-directorys-generic-of-one-name.maxon:11:17: duplicate definition of 'larger' — already declared as `function larger`
```


<!-- test: a-bare-call-in-a-type-body-reaches-a-generic-static-its-extension-declares -->
A generic static an `extension` declares is a sibling of the type's own methods, so a bare call to it in the
type body means it, as the qualified call does. Returns 18.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var n as Integer

	static function use() returns Integer
		return pick(3 as Integer, b: 9 as Integer)
	end 'use'

	static function useQualified() returns Integer
		return Box.pick(3 as Integer, b: 9 as Integer)
	end 'useQualified'
end 'Box'

extension Box
	static function pick(a T, b T) uses T returns T where T implements Comparable and Copyable
		return a.clone() if a > b else b.clone()
	end 'pick'
end 'Box'

function main() returns ExitCode
	return try (Box.use() + Box.useQualified()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
18
```

<!-- test: error.a-generic-instance-method-called-bare-in-a-static-function-needs-a-receiver -->
`describe` is a generic instance method, so the bare call in a static function is refused as an instance method without a receiver.

```maxon
typealias Score = int(0 to 100)

type Tally
	var total as Score

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function describe(v T) uses T returns String where T implements Stringable
		return "{self.total}:{v}"
	end 'describe'

	static function run() returns String
		return describe(7)
	end 'run'
end 'Tally'

function main() returns ExitCode
	print("{Tally.run()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3193: <fragment>:16:10: 'describe' is an instance method of 'Tally' and needs a receiver: call it on a value, such as 'value.describe(...)', or make it `static`
```

<!-- test: a-generic-in-another-module-compares-and-quotes-the-callers-private-enum -->
`Expect.equal` is declared in `stdlib/` and renders both values with `:q`, which asks the type to be `Stringable`. The caller's `Shade` declares it, so the unexported enum is rendered with no visibility question.
```maxon
enum Shade implements Stringable
	light
	dark

	function toString() returns String
		return match self 'which'
			light gives "light"
			dark gives "dark"
		end 'which'
	end 'toString'
end 'Shade'

function main() returns ExitCode
	try Expect.equal(Shade.dark, expected: Shade.dark) otherwise return 1
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: a-generic-in-another-module-interpolates-the-callers-private-enum -->
A generic of another module interpolates the caller's unexported enum through the `Stringable` bound.
```maxon
// --- file: lib/l.maxon
export function describe(a T) uses T returns String where T implements Stringable
	return "{a}"
end 'describe'

// --- file: main.maxon
enum Shade implements Stringable
	light
	dark

	function toString() returns String
		return match self 'which'
			light gives "light"
			dark gives "dark"
		end 'which'
	end 'toString'
end 'Shade'

function main() returns ExitCode
	print("{lib.describe(Shade.dark)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
dark
```

<!-- test: a-generic-in-another-module-quotes-the-callers-private-stringable-type -->
A generic of another module quotes the caller's unexported `Stringable` type with `:q`.
```maxon
// --- file: lib/l.maxon
export function describe(a T) uses T returns String where T implements Stringable
	return "{a:q}"
end 'describe'

// --- file: main.maxon
typealias Code = int(0 to 100)

type Tag implements Stringable
	let code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function toString() returns String
		return "tag{code}"
	end 'toString'
end 'Tag'

function main() returns ExitCode
	print("{lib.describe(Tag.create(7))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
tag7
```

<!-- test: error.a-generic-in-another-module-matching-the-callers-private-enum-cases-is-refused -->
The case names in `code`'s `match` are written by the generic's author, in the generic's module, where `Shade` cannot be named: a generic body is checked once, against its bounds, so a `match` on a value of `T` is refused.
```maxon
// --- file: lib/l.maxon
export function code(a T) uses T returns ExitCode
	return match a 'which'
		light gives 1
		dark gives 2
	end 'which'
end 'code'

// --- file: main.maxon
enum Shade
	light
	dark
end 'Shade'

function main() returns ExitCode
	return lib.code(Shade.dark)
end 'main'
```
```maxoncstderr
error E3005: lib/<fragment>:4:15: cannot match on a value of T
```

<!-- test: error.a-template-refusing-in-every-instance-names-the-same-instance-in-any-declaration-order -->
Every instance of `readIt` refuses its body, and the refusal reported is that of the instance first by name, `Kind1`, whatever
order the calls that request the instances are declared in.
```maxon
typealias Integer = int(i64.min to i64.max)

type Kind1
	export var f1 as Integer

	static function create() returns Self
		return Self{f1: 1}
	end 'create'
end 'Kind1'

type Kind2
	export var f2 as Integer

	static function create() returns Self
		return Self{f2: 2}
	end 'create'
end 'Kind2'

type Kind3
	export var f3 as Integer

	static function create() returns Self
		return Self{f3: 3}
	end 'create'
end 'Kind3'

type Kind4
	export var f4 as Integer

	static function create() returns Self
		return Self{f4: 4}
	end 'create'
end 'Kind4'

type Kind5
	export var f5 as Integer

	static function create() returns Self
		return Self{f5: 5}
	end 'create'
end 'Kind5'

type Kind6
	export var f6 as Integer

	static function create() returns Self
		return Self{f6: 6}
	end 'create'
end 'Kind6'

type Kind7
	export var f7 as Integer

	static function create() returns Self
		return Self{f7: 7}
	end 'create'
end 'Kind7'

type Kind8
	export var f8 as Integer

	static function create() returns Self
		return Self{f8: 8}
	end 'create'
end 'Kind8'

function readIt(value T) uses T returns Integer
	return value.missing
end 'readIt'

function use1() returns Integer
	return readIt(Kind1.create())
end 'use1'

function use2() returns Integer
	return readIt(Kind2.create())
end 'use2'

function use3() returns Integer
	return readIt(Kind3.create())
end 'use3'

function use4() returns Integer
	return readIt(Kind4.create())
end 'use4'

function use5() returns Integer
	return readIt(Kind5.create())
end 'use5'

function use6() returns Integer
	return readIt(Kind6.create())
end 'use6'

function use7() returns Integer
	return readIt(Kind7.create())
end 'use7'

function use8() returns Integer
	return readIt(Kind8.create())
end 'use8'

function main() returns ExitCode
	var total = 0 as Integer
	total = total + use1()
	total = try total + use2() otherwise panic("out of range")
	total = try total + use3() otherwise panic("out of range")
	total = try total + use4() otherwise panic("out of range")
	total = try total + use5() otherwise panic("out of range")
	total = try total + use6() otherwise panic("out of range")
	total = try total + use7() otherwise panic("out of range")
	total = try total + use8() otherwise panic("out of range")
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3018: specs/generic-functions/error.a-template-refusing-in-every-instance-names-the-same-instance-in-any-declaration-order.maxon:69:15: type 'T' has no field named 'missing'
```

<!-- test: error.a-generic-call-skips-an-argument-whose-parameter-type-was-refused -->
A parameter whose type names nothing is refused where it is declared, and a call of the generic function binds its other
arguments and leaves that one unchecked, as a call of a function that is not generic does.
```maxon
typealias Number = int(0 to 10)

function pick(x T, mutates size Missing) uses T returns T
	return x
end 'pick'

function main() returns ExitCode
	var size = "text".clone()
	let n = pick(3 as Number, size: size)
	print("{n} {size}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3011: <fragment>:4:33: Unknown type 'Missing'
```
