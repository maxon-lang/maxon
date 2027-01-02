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

A call infers `T` from its arguments and the type expected of its result. For example, a parameter declared
`xs Array with T` lets the compiler infer `T` from the element type of `xs`.

- Arguments of one alias give that alias. Two different aliases give their nearest common ancestor under
  `implements`; two aliases with no common ancestor are refused (**E3180**), as are any other arguments that no one type
  holds.
- An argument with no alias — a literal, an arithmetic result over literals — adopts the alias of the
  other arguments, so `larger(xs.count(), b: 3)` is an `ElementIndex` and `larger(2 + 2, b: 4)` a plain
  `int`. A float literal is a `float`.
- A type parameter takes the brand that its arguments bring it, and the result carries it. Two brands of one type
  given to one parameter are refused at the later written argument (**E3005**).
- Each type parameter must occur in a parameter type or the result type (**E3179**).
- An inferred type that does not conform to a `where` interface is **E3017**.
- A type parameter may bind a generic instance such as `Array with Count`. A type that holds a borrow,
  view or iterator is refused (**E3927**).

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

<!-- test: a-function-value-in-a-generic-call-takes-the-alias-of-where-the-result-goes -->
A declared function and a closure carry no brand, so an argument that is one chooses no other type than the alias that the
place of the call's result names, wherever that place is and however the argument is written.
```maxon
typealias Amount = int(0 to 1000)

typealias Wide = int(0 to 5000)

typealias Step = function(Amount) returns Amount

typealias WideStep = function(Amount) returns Wide

typealias Named = (Step, Amount)

typealias Taken = (Choice with Step, Amount)

function double(a Amount) returns Amount
	return try a * 2 otherwise 1000
end 'double'

function triple(a Amount) returns Amount
	return try a * 3 otherwise 1000
end 'triple'

function fromWide(a Wide) returns Amount
	return try a as Amount otherwise 7
end 'fromWide'

type Box uses T
	export var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'
end 'Box'

type Holder
	export var step as Choice with Step

	static function make() returns Self
		return Self{step: Choice.pick(double)}
	end 'make'
end 'Holder'

function same(consumes a T) uses T returns T
	return a
end 'same'

function firstOf(consumes xs Array with T) uses T returns Choice with T where T implements Droppable
	var held = xs
	return Choice.pick(try held.pop() otherwise panic("no value"))
end 'firstOf'

function boxed(consumes a T) uses T returns Choice with T
	return Choice.pick(a)
end 'boxed'

function run(o Choice with Step, on Amount) returns Amount
	return match o 'given'
		pick(step) gives step(on)
		pass gives 0
	end 'given'
end 'run'

function returned() returns Choice with Step
	return Choice.pick(double)
end 'returned'

function chosen(on bool) returns Choice with Step
	return Choice.pick(double if on else (triple if not on else fromWide))
end 'chosen'

function matched(n Amount) returns Choice with Step
	return Choice.pick(match n 'which'
		1 gives double
		default gives function(a Amount) gives try a + n otherwise 0
	end 'which')
end 'matched'

function branches(on bool) returns Choice with Step
	return Choice.pick(double) if on else Choice.pick((triple))
end 'branches'

function local() returns Choice with Step
	let step = triple
	return Choice.pick(step)
end 'local'

function wider() returns Choice with Step
	return Choice.pick(fromWide)
end 'wider'

function narrower() returns Choice with WideStep
	return Choice.pick(double)
end 'narrower'

function constant() returns Choice with Step
	return Choice.pick(function(_ Amount) gives 5)
end 'constant'

function choosing(on bool) returns Choice with Step
	return Choice.pick((function(_ Amount) gives 6) if on else double)
end 'choosing'

function whole() returns Step
	return same(function(_ Amount) gives 8)
end 'whole'

function nested() returns Choice with (Choice with Step)
	return Choice.pick(Choice.pick(same(double)))
end 'nested'

function tupled() returns Choice with Named
	return Choice.pick((double, 4))
end 'tupled'

function taken() returns Choice with Taken
	return Choice.pick((Choice.pick(triple), 4))
end 'taken'

function filled() returns Array with Step
	return Array.filled(2, value: double)
end 'filled'

function made() returns Box with Step
	return Box.make(triple)
end 'made'

function listed() returns Choice with Step
	return firstOf([triple, double])
end 'listed'

function awaited() returns Choice with Step
	return await async boxed(double)
end 'awaited'

function byName() returns Choice with Step
	return Choice.fromName("pick", value: triple)
end 'byName'

function main() returns ExitCode
	print("{run(returned(), on: 10)} {run(Choice.pick(triple), on: 10)} {run(Holder.make().step, on: 10)}\n")
	print("{run(chosen(true), on: 10)} {run(chosen(false), on: 10)} {run(matched(1), on: 10)} {run(matched(2), on: 10)}\n")
	print("{run(branches(true), on: 10)} {run(branches(false), on: 10)} {run(local(), on: 10)} {run(wider(), on: 10)}\n")
	print("{run(constant(), on: 10)} {run(choosing(true), on: 10)} {run(choosing(false), on: 10)} {whole()(10)}\n")
	let cast = Choice.pick(double) as Choice with Step
	var stored = Choice.pass as Choice with Step
	stored = Choice.pick(triple)
	let several = [Choice.pick(double), Choice.pick(whole()), Choice.pick(function(a) gives a)] as Array with (Choice with Step)
	print("{run(cast, on: 10)} {run(stored, on: 10)}")
	for each in several 'several'
		print(" {run(each, on: 10)}")
	end 'several'
	print("\n")
	match nested() 'nested'
		pick(inner) then print("{run(inner, on: 10)}")
		pass then print("none")
	end 'nested'
	match tupled() 'tupled'
		pick(pair) then print(" {pair.0(pair.1)}")
		pass then print(" none")
	end 'tupled'
	match taken() 'taken'
		pick(pair) then print(" {run(pair.0, on: pair.1)}")
		pass then print(" none")
	end 'taken'
	match narrower() 'narrower'
		pick(step) then print(" {step(10)}\n")
		pass then print(" none\n")
	end 'narrower'
	for step in filled() 'filled'
		print("{step(10)} ")
	end 'filled'
	let box = made()
	print("{box.item(10)} {run(listed(), on: 10)} {run(awaited(), on: 10)} {run(byName(), on: 10)}\n")
	return 0
end 'main'

union Choice uses T
	pick(value T)
	pass
end 'Choice'
```
```stdout
20 30 20
20 30 20 12
20 30 30 10
5 6 20 8
20 30 20 8 10
20 8 12 20
20 20 30 20 20 30
```

<!-- test: a-call-whose-result-is-its-argument-keeps-the-type-that-its-arguments-give -->
A result that is the type parameter itself goes to its place whatever the arguments give, so the place holds none of them to
its own alias.
```maxon
typealias Amount = int(0 to 1000)

typealias Step = function(Amount) returns Amount

typealias Other = function(Amount) returns Amount

typealias Real = float(f64.min to f64.max)

typealias Small = float(0.0 to 10.0)

function double(a Amount) returns Amount
	return try a * 2 otherwise 1000
end 'double'

function other() returns Other
	return double
end 'other'

function small() returns Small
	return 2.5
end 'small'

function real() returns Real
	return 20.5
end 'real'

function last(consumes a T, consumes b T) uses T returns T where T implements Droppable
	_ = same(a)
	return b
end 'last'

function same(consumes a T) uses T returns bool where T implements Droppable
	return true
end 'same'

function step() returns Step
	return last(double, b: other())
end 'step'

function closure() returns Step
	return last(function(a Amount) gives a, b: other())
end 'closure'

function number() returns Real
	return last(small(), b: real() * 2.0)
end 'number'

function main() returns ExitCode
	print("{step()(10)} {closure()(20)} {number()}\n")
	return 0
end 'main'
```
```stdout
20 40 41.0
```

<!-- test: a-float-that-no-alias-names-in-a-generic-call-takes-the-alias-of-where-the-result-goes -->
A float that a conditional or a match chooses, or that is computed, has no alias, so it takes the one that the place of the
call's result names, as a literal and an integer do, where that holds it.
```maxon
typealias Amount = int(0 to 1000)

typealias Real = float(f64.min to f64.max)

typealias Single = float(f32.min to f32.max)

typealias Small = float(0.0 to 10.0)

typealias Named = (Real, Amount)

function real() returns Real
	return 2.5
end 'real'

type Holder
	export var number as Choice with Real

	static function make(on bool) returns Self
		return Self{number: Choice.pick(3.5 if on else 0.5)}
	end 'make'
end 'Holder'

function pick(consumes a T, b T) uses T returns Choice with T where T implements Equatable and Droppable
	if a == b then return Choice.pass
	return Choice.pick(a)
end 'pick'

function of(o Choice with Real) returns Real
	return match o 'given'
		pick(number) gives number
		pass gives -1.0
	end 'given'
end 'of'

function filled(on bool) returns Array with Real
	return Array.filled(2, value: (3.5 if on else 0.5))
end 'filled'

function singles(on bool) returns Array with Single
	return Array.filled(2, value: 3.5 if on else 0.5)
end 'singles'

function matched(n Amount) returns Choice with Small
	return Choice.pick(match n 'which'
		1 gives 3.5
		2 gives (1.5 if n > 1 else 4)
		default gives 0.5
	end 'which')
end 'matched'

function local(on bool) returns Choice with Small
	let number = 3.5 if on else 0.5
	return Choice.pick(number)
end 'local'

function nested(on bool) returns Choice with (Choice with Real)
	return Choice.pick(Choice.pick(3.5 if on else 0.5))
end 'nested'

function tupled(on bool) returns Choice with Named
	return Choice.pick((3.5 if on else 0.5, 2))
end 'tupled'

function both(on bool) returns Choice with Small
	return pick(3.5 if on else 0.5, b: 7.5 if on else 0.5)
end 'both'

function computed() returns Choice with Real
	return Choice.pick(real() * 2.0)
end 'computed'

function whole() returns Choice with FullRangeFloat
	return Choice.pick(real() * 2.0)
end 'whole'

function converted(a Amount) returns Choice with Real
	return Choice.pick(a if a > 3 else 1.5)
end 'converted'

function smallText(o Choice with Small) returns String
	return match o 'given'
		pick(number) gives "{number}"
		pass gives "none"
	end 'given'
end 'smallText'

function main() returns ExitCode
	let on = real() > 1.0
	for each in filled(on) 'filled'
		print("{each} ")
	end 'filled'
	for each in singles(not on) 'singles'
		print("{each} ")
	end 'singles'
	print("{of(Holder.make(on).number)} {of(Choice.pick(3.5 if not on else 0.5))}\n")
	print("{smallText(matched(1))} {smallText(matched(2))} {smallText(matched(3))} {smallText(local(on))}\n")
	print("{smallText(both(on))} {smallText(both(not on))} {of(computed())} {of(converted(9))} {of(converted(2))}\n")
	let cast = Choice.pick(3.5 if on else 0.5) as Choice with Real
	var stored = Choice.pass as Choice with Real
	stored = Choice.pick(1.5 if on else 0.5)
	let several = [Choice.pick(3.5 if on else 0.5), Choice.pick(real()), Choice.pass] as Array with (Choice with Real)
	print("{of(cast)} {of(stored)}")
	for each in several 'several'
		print(" {of(each)}")
	end 'several'
	print("\n")
	match nested(on) 'nested'
		pick(inner) then print("{of(inner)}")
		pass then print("none")
	end 'nested'
	match tupled(on) 'tupled'
		pick(pair) then print(" {pair.0} {pair.1}")
		pass then print(" none")
	end 'tupled'
	match whole() 'whole'
		pick(number) then print(" {number}\n")
		pass then print(" none\n")
	end 'whole'
	return 0
end 'main'

union Choice uses T
	pick(value T)
	pass
end 'Choice'
```
```stdout
3.5 3.5 0.5 0.5 3.5 0.5
3.5 1.5 0.5 3.5
3.5 none 5.0 9.0 1.5
3.5 1.5 3.5 2.5 -1.0
3.5 3.5 2 5.0
```

<!-- test: error.a-function-value-that-the-place-of-the-result-does-not-take-keeps-its-own-type -->
A function value of another shape or of another alias chooses the type argument itself, and the call's result is no value of
its place, and so is one that an instance already holds. A closure is held to what the place says of it.
```maxon
typealias Amount = int(0 to 1000)

typealias Wide = int(0 to 5000)

typealias Step = function(Amount) returns Amount

typealias Other = function(Amount) returns Amount

typealias FromWide = function(Wide) returns Amount

typealias Make = function() returns Amount

function double(a Amount) returns Amount
	return a
end 'double'

function other() returns Other
	return double
end 'other'

function firstOf(consumes xs Array with T) uses T returns Choice with T where T implements Droppable
	var held = xs
	return Choice.pick(try held.pop() otherwise panic("no value"))
end 'firstOf'

function arity() returns Choice with Make
	return Choice.pick(double)
end 'arity'

function parameter() returns Choice with FromWide
	return Choice.pick(double)
end 'parameter'

function alias() returns Choice with Step
	return Choice.pick(other())
end 'alias'

function joined(on bool) returns Choice with Step
	return Choice.pick(double if on else other())
end 'joined'

function held() returns Choice with Step
	let one = Choice.pick(double)
	return one
end 'held'

function listed() returns Choice with Step
	let steps = [double]
	return firstOf(steps)
end 'listed'

function closureArity() returns Choice with Step
	return Choice.pick(function() gives 5)
end 'closureArity'

function closureRange() returns Choice with Step
	return Choice.pick(function(_ Amount) gives 5000)
end 'closureRange'

function closureText() returns Choice with Step
	return Choice.pick(function(_ Amount) gives "five")
end 'closureText'

function main() returns ExitCode
	return 0
end 'main'

union Choice uses T
	pick(value T)
	pass
end 'Choice'
```
```maxoncstderr
error E3005: <fragment>:28:2: Cannot return 'Choice with fn(Amount) returns Amount' from function declared to return 'Choice with Make'
error E3005: <fragment>:32:2: Cannot return 'Choice with fn(Amount) returns Amount' from function declared to return 'Choice with FromWide'
error E3005: <fragment>:36:2: Cannot return 'Choice with Other' from function declared to return 'Choice with Step'
error E3005: <fragment>:40:2: Cannot return 'Choice with Other' from function declared to return 'Choice with Step'
error E3005: <fragment>:45:2: Cannot return 'Choice with fn(Amount) returns Amount' from function declared to return 'Choice with Step'
error E3005: <fragment>:50:2: Cannot return 'Choice with fn(Amount) returns Amount' from function declared to return 'Choice with Step'
error E3005: <fragment>:54:16: the closure takes 0 parameter(s), and 'Step' takes 1; give it one for each
error E3005: <fragment>:58:46: Value 5000 is outside the range of 'Amount' (int(0 to 1000))
error E3005: <fragment>:62:46: Cannot return 'String' from closure whose result is 'Amount'
```

<!-- test: error.a-float-that-the-place-of-the-result-does-not-hold-is-refused -->
A float outside the alias of the place, one of another alias and one that an instance already holds are refused.
```maxon
typealias Amount = int(0 to 1000)

typealias Real = float(f64.min to f64.max)

typealias Small = float(0.0 to 10.0)

typealias Tiny = float(0.0 to 1.0)

function real() returns Real
	return 2.5
end 'real'

function small() returns Small
	return 2.5
end 'small'

function outside(on bool) returns Choice with Tiny
	return Choice.pick(3.5 if on else 0.5)
end 'outside'

function computed() returns Choice with Small
	return Choice.pick(real() * 2.0)
end 'computed'

function alias() returns Choice with Real
	return Choice.pick(small())
end 'alias'

function integer(on bool) returns Choice with Amount
	return Choice.pick(3.5 if on else 0.5)
end 'integer'

function held(on bool) returns Choice with Real
	let one = Choice.pick(3.5 if on else 0.5)
	return one
end 'held'

function main() returns ExitCode
	return 0
end 'main'

union Choice uses T
	pick(value T)
	pass
end 'Choice'
```
```maxoncstderr
error E3005: <fragment>:19:39: type mismatch: 'expected Tiny, got float(0.5 to 3.5)' — 'Tiny' does not hold every value of 'float(0.5 to 3.5)': cast it with 'as Tiny', which fails or converts a value outside 'Tiny', or give it a type that 'Tiny' holds
error E3005: <fragment>:23:2: Cannot return 'Choice with FullRangeFloat' from function declared to return 'Choice with Small'
error E3005: <fragment>:27:2: Cannot return 'Choice with Small' from function declared to return 'Choice with Real'
error E3009: <fragment>:31:39: cannot implicitly convert 'float' to 'Amount': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
error E3005: <fragment>:36:2: Cannot return 'Choice with FullRangeFloat' from function declared to return 'Choice with Real'
```

<!-- test: a-closure-beside-an-argument-that-fixes-the-type-argument-leaves-it-that-type -->
What another argument fixes comes before the place of the result, so a call whose result is the type parameter itself has the
type of the variable that it changes, of the array or of the box, wherever that stands beside a closure, and its place, of an
alias whose function gives more, converts what it returns.
```maxon
typealias Amount = int(0 to 1000)

typealias Wide = int(0 to 5000)

typealias Step = function(Amount) returns Amount

typealias WideStep = function(Amount) returns Wide

typealias Counter = function() returns Amount mutates captures

function double(a Amount) returns Amount
	return try a * 2 otherwise 1000
end 'double'

function triple(a Amount) returns Amount
	return try a * 3 otherwise 1000
end 'triple'

function one() returns Amount
	return 1
end 'one'

type Row
	export var step as Step

	static function make() returns Self
		return Self{step: double}
	end 'make'
end 'Row'

type Slot uses T where T implements Droppable
	export var held as T

	static function make(consumes held T) returns Self
		return Self{held: held}
	end 'make'

	static function swap(mutates s Slot with T, consumes v T) returns T
		return exchange(s.held, value: v)
	end 'swap'
end 'Slot'

function put(mutates place T, consumes value T) uses T returns T where T implements Droppable
	return exchange(place, value: value)
end 'put'

function store(consumes value T, mutates into T) uses T returns T where T implements Droppable
	return exchange(into, value: value)
end 'store'

function lastOf(consumes xs Array with T, consumes fallback T) uses T returns T where T implements Droppable
	var held = xs
	return try held.pop() otherwise fallback
end 'lastOf'

function same(consumes a T) uses T returns T
	return a
end 'same'

function variable() returns WideStep
	var held = double
	let old = exchange(held, value: function(a Amount) gives a) as WideStep
	print("{held(4)} ")
	return old
end 'variable'

function field(mutates row Row) returns WideStep
	return exchange(row.step, value: function(a Amount) gives a)
end 'field'

function chosen(on bool) returns WideStep
	var held = double
	return put(held, value: (function(a Amount) gives a) if on else (function(a Amount) gives triple(a)))
end 'chosen'

function closureFirst() returns WideStep
	var held = triple
	return store(function(a Amount) gives a, into: held)
end 'closureFirst'

function nested() returns WideStep
	var held = double
	var other = triple
	return put(held, value: put(other, value: same(function(a Amount) gives a)))
end 'nested'

function array() returns WideStep
	let steps = [double, triple]
	return lastOf(steps, fallback: function(a Amount) gives a)
end 'array'

function box() returns WideStep
	var slot = Slot.make(double)
	return Slot.swap(slot, v: function(a Amount) gives a)
end 'box'

function counter() returns Counter
	var held = one
	return exchange(held, value: function() returns Amount gives 2)
end 'counter'

function count(mutates c Counter) returns Amount
	return c()
end 'count'

function main() returns ExitCode
	var row = Row.make()
	print("{variable()(3)}\n")
	print("{field(row)(3)} {row.step(3)}\n")
	print("{chosen(true)(3)} {closureFirst()(3)} {nested()(3)}\n")
	print("{array()(3)} {box()(3)}\n")
	var c = counter()
	print("{count(c)}\n")
	return 0
end 'main'
```
```stdout
4 6
6 3
6 9 6
9 6
1
```

<!-- test: a-literal-that-holds-an-array-fixes-the-type-argument-before-the-place-of-the-result -->
An array or a box that a variable holds is of the type it has, also inside a literal, so a call whose result is the type
parameter itself has that type, whatever stands beside it: a closure, a declared function or a float without an alias.
```maxon
typealias Amount = int(0 to 1000)

typealias Wide = int(0 to 5000)

typealias Real = float(f64.min to f64.max)

typealias WideStep = function(Amount) returns Wide

function double(a Amount) returns Amount
	return try a * 2 otherwise 1000
end 'double'

function triple(a Amount) returns Amount
	return try a * 3 otherwise 1000
end 'triple'

function real() returns Real
	return 2.5
end 'real'

function lastOf(consumes xs Array with (Array with T)) uses T returns T where T implements Droppable
	var outer = xs
	var inner = try outer.pop() otherwise panic("no array")
	return try inner.pop() otherwise panic("no value")
end 'lastOf'

function lastBeside(consumes d T, consumes xs (Array with T, Amount)) uses T returns T where T implements Droppable
	var (inner, _) = xs
	return try inner.pop() otherwise d
end 'lastBeside'

function held(consumes o (Choice with T, T)) uses T returns T where T implements Droppable
	let (first, second) = o
	return match consumes first 'first'
		pick(value) gives value
		pass gives second
	end 'first'
end 'held'

function steps() returns WideStep
	let listed = [double, triple]
	return lastOf([listed])
end 'steps'

function closureBeside() returns WideStep
	let listed = [double, triple]
	return lastBeside(function(a Amount) gives a, xs: (listed, 1))
end 'closureBeside'

function box() returns WideStep
	let one = Choice.pick(double)
	return held((one, function(a Amount) gives a))
end 'box'

function numbers() returns Real
	let listed = [real() * 2.0, 1.5]
	return lastOf([listed])
end 'numbers'

function numberBeside(on bool) returns Real
	let listed = [real() * 2.0, 4.5]
	return lastBeside(3.5 if on else 0.5, xs: (listed, 1))
end 'numberBeside'

function main() returns ExitCode
	let on = real() > 1.0
	print("{steps()(3)} {closureBeside()(4)} {box()(3)}\n")
	print("{numbers()} {numberBeside(on)}\n")
	return 0
end 'main'

union Choice uses T
	pick(value T)
	pass
end 'Choice'
```
```stdout
9 12 6
1.5 4.5
```

<!-- test: what-a-variable-that-a-call-changes-is-fixes-the-type-argument-before-the-place-of-the-result -->
What a closure gives, a float without an alias and a declared function go into the variable that the call changes, or into the
array that it is given, and the place converts what the call returns: a number to the alias above its own, a function to one
that gives more.
```maxon
typealias Amount = int(0 to 1000)

typealias Few = int(0 to 10) implements Amount

typealias Wide = int(0 to 5000)

typealias Real = float(f64.min to f64.max)

typealias WideStep = function(Amount) returns Wide

function double(a Amount) returns Amount
	return try a * 2 otherwise 1000
end 'double'

function triple(a Amount) returns Amount
	return try a * 3 otherwise 1000
end 'triple'

function few() returns Few
	return 4
end 'few'

function real() returns Real
	return 2.5
end 'real'

type Maker uses T where T implements Droppable
	typealias Make = function() returns T

	export var make as Make

	static function into(make Make, mutates place T) returns T
		return exchange(place, value: make())
	end 'into'
end 'Maker'

function put(mutates xs Array with T, consumes value T) uses T returns T where T implements Droppable
	let last = try xs.pop() otherwise panic("no value")
	xs.push(value)
	return last
end 'put'

function given() returns Amount
	var place = few()
	return Maker.into(function() gives few(), place: place)
end 'given'

function computed(on bool) returns Real
	var place = real() * 2.0
	let old = exchange(place, value: 3.5 if on else 0.5) as Real
	return old + place
end 'computed'

function pushed(on bool) returns Real
	var places = [real() * 2.0, 1.5]
	return put(places, value: 3.5 if on else 0.5)
end 'pushed'

function declared() returns WideStep
	var place = double
	let old = exchange(place, value: triple) as WideStep
	print("{place(3)} ")
	return old
end 'declared'

function main() returns ExitCode
	let on = real() > 1.0
	print("{given()} {computed(on)} {pushed(on)}\n")
	print("{declared()(3)}\n")
	return 0
end 'main'
```
```stdout
4 8.5 1.5
9 6
```

<!-- test: closures-alone-take-the-alias-of-where-the-result-goes -->
A closure fixes nothing before the place of the result does, and neither do two of them, a closure in a literal or one that
names no type for its parameter, so each is read for the function type that the place says.
```maxon
typealias Amount = int(0 to 1000)

typealias Step = function(Amount) returns Amount

function same(consumes a T) uses T returns T
	return a
end 'same'

function first(consumes a T, consumes b T) uses T returns T where T implements Droppable
	return a
end 'first'

function lastOf(consumes xs Array with T, consumes fallback T) uses T returns T where T implements Droppable
	var held = xs
	return try held.pop() otherwise fallback
end 'lastOf'

function one() returns Step
	return same(function(_ Amount) gives 8)
end 'one'

function two(on bool) returns Step
	return first((function(_ Amount) gives 8) if on else (function(_ Amount) gives 9), b: function(a) gives a)
end 'two'

function literal() returns Step
	return lastOf([function(a Amount) gives a], fallback: function(_ Amount) gives 8)
end 'literal'

function main() returns ExitCode
	print("{one()(3)} {two(true)(3)} {two(false)(3)} {literal()(3)}\n")
	return 0
end 'main'
```
```stdout
8 8 9 3
```
