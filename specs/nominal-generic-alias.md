---
feature: nominal-generic-alias
status: stable
keywords: [typealias, generics, nominal-types, brand, type-safety, cast, as, array]
category: type-system
---

# A Generic-Instance `typealias` Is a Brand

## Documentation

`typealias Xs = Array with Integer` and `typealias Ys = Array with Integer` name ONE generic instance —
one layout, one method set, one element type — under two BRANDS. A brand is a name that rides beside
the instance identity and is compared only after the identities agree: an `Xs` never flows into a `Ys`
slot — a parameter, a rebind, an `otherwise`, a `match` arm, a field, a payload, a global — unless the
author writes `xs as Ys`. A `return` is the one door that carries the cast itself: `return xs` from a
`returns Ys` function is `return xs as Ys`, a re-brand at no cost. A DIFFERENT instance is still refused
at the `return`.

```text
typealias Xs = Array with Integer
typealias Ys = Array with Integer

sumYs(xs)          // E3005: expected 'Ys', got 'Xs'
sumYs(xs as Ys)    // a re-brand: no operation survives to codegen
sumYs([1, 2, 3])   // a literal carries no brand and fits any
```

A cast between two brands of one instance is a pure re-brand — the emitted code of `as-rebrands-both-ways`
shows the retag folded away. A cast to a DIFFERENT instance is a re-brand too when the two instances'
elements differ only by declaration and share one layout (underlying type, range, domain). Any other cast to
a different instance is E3131, for the storage reason `type-casting.md` states.

**What carries a brand:** a call result (the callee's declared return alias), a `Self` result (the
receiver's brand), a field read (the field's declared alias), a parameter, a loop variable bound from a
branded element type, a global, a literal written with an `Alias from` head. **What carries none:** a `[...]`
literal with no head, and a merge whose arms are all unbranded.

**Brands are shallow.** `Array with Xs` spelled through the alias `Xs` and `Array with (Array with
Integer)` spelled inline are one instance; a nested brand is enforced at the ELEMENT door, through the
leaf, so a row read out of the first is an `Xs` and a row read out of the second is unbranded.

## Tests

### The doors — one refusal each, and the literal that fits them all

<!-- test: error.xs-into-ys-parameter -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

function sumYs(ys Ys) returns Integer
	var t = 0 as Integer
	for y in ys 'each'
		t = try t + y otherwise panic("out of range")
	end 'each'
	return t
end 'sumYs'

function main() returns ExitCode
	var xs = Xs.create(0)
	xs.push(1)
	let r = sumYs(xs)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.xs-into-ys-parameter.maxon:19:10: argument type mismatch for 'ys': expected 'Ys', got 'Xs'
```

<!-- test: an-xs-converts-at-a-ys-return -->
`return xs` from a `returns Ys` function is `return xs as Ys`: the same record under the declared brand.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

function makeYs() returns Ys
	var xs = Xs.create(0)
	xs.push(1)
	return xs
end 'makeYs'

function main() returns ExitCode
	let ys = makeYs()
	print("{ys.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: error.a-different-instance-returned-is-still-refused -->
The line that does not move: `WideCol` and `NarrowCol` are two INSTANCES (eight-byte and one-byte
elements), not two brands of one, so the `return` refuses exactly as an argument would.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 63)

typealias WideCol = Array with Wide

typealias NarrowCol = Array with Narrow

function makeNarrow() returns NarrowCol
	var w = WideCol.create(0)
	w.push(5)
	return w
end 'makeNarrow'

function main() returns ExitCode
	print("{makeNarrow().count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-different-instance-returned-is-still-refused.maxon:13:2: Cannot return 'WideCol' from function declared to return 'NarrowCol'
```

<!-- test: error.rebind-across-brands -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

function main() returns ExitCode
	var xs = Xs.create(0)
	xs.push(1)
	var ys = Ys.create(0)
	ys.push(2)
	ys = xs
	print("{ys.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.rebind-across-brands.maxon:13:2: cannot assign a value of type 'Xs' to variable 'ys', which holds 'Ys'; line 11 gave 'ys' that brand: re-brand this value with 'as', or declare 'ys' of the typealias that it is to hold
```

<!-- test: error.an-unbranded-var-adopts-the-brand-of-its-first-branded-store -->
A `var` initialized from a literal carries no brand until the first branded value is stored into it; from that store it is a variable of that brand for its whole life, and a store of another brand is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

function main() returns ExitCode
	var xs = Xs.create(0)
	xs.push(1)
	var ys = Ys.create(0)
	ys.push(2)
	var a = [3 as Integer]
	a = xs
	a = ys
	print("{a.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.an-unbranded-var-adopts-the-brand-of-its-first-branded-store.maxon:15:2: cannot assign a value of type 'Ys' to variable 'a', which holds 'Xs'; line 14 gave 'a' that brand: re-brand this value with 'as', or declare 'a' of the typealias that it is to hold
```

<!-- test: an-unbranded-var-that-adopted-a-brand-reaches-that-brands-parameter -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

function sumXs(xs Xs) returns Integer
	var t = 0 as Integer
	for x in xs 'each'
		t = try t + x otherwise panic("out of range")
	end 'each'
	return t
end 'sumXs'

function main() returns ExitCode
	var xs = Xs.create(0)
	xs.push(4)
	var a = [3 as Integer]
	a = xs
	print("{sumXs(a)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```

<!-- test: error.an-adopted-brand-is-the-brand-every-later-read-has -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

function sumYs(ys Ys) returns Integer
	var t = 0 as Integer
	for y in ys 'each'
		t = try t + y otherwise panic("out of range")
	end 'each'
	return t
end 'sumYs'

function main() returns ExitCode
	var xs = Xs.create(0)
	xs.push(4)
	var a = [3 as Integer]
	a = xs
	print("{sumYs(a)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:21:10: argument type mismatch for 'ys': expected 'Ys', got 'Xs'
```

<!-- test: error.branches-storing-different-brands-are-refused-at-the-second -->
The first branded store in source order fixes the brand, whichever branch it sits in.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

function main() returns ExitCode
	let k = 3 as Integer
	var xs = Xs.create(0)
	xs.push(1)
	var ys = Ys.create(0)
	ys.push(2)
	var a = [3 as Integer]
	if k > 2 'first'
		a = xs
	end 'first' else 'second'
		a = ys
	end 'second'
	print("{a.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.branches-storing-different-brands-are-refused-at-the-second.maxon:18:3: cannot assign a value of type 'Ys' to variable 'a', which holds 'Xs'; line 16 gave 'a' that brand: re-brand this value with 'as', or declare 'a' of the typealias that it is to hold
```

<!-- test: error.comparing-two-brands-of-one-instance-is-refused -->
An equality passes its right operand to a `Self`-typed parameter, and that parameter takes the receiver's brand.
```maxon
typealias Xs = Array with String

typealias Ys = Array with String

function main() returns ExitCode
	let xs = Xs.create(0)
	let ys = Ys.create(0)
	if xs == ys 'same'
		print("same\n")
	end 'same'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:8: argument type mismatch for 'other': expected 'Xs', got 'Ys'
```

<!-- test: error.equals-with-another-brand-is-refused -->
```maxon
typealias Xs = Array with String

typealias Ys = Array with String

function main() returns ExitCode
	let xs = Xs.create(0)
	let ys = Ys.create(0)
	print("{xs.equals(ys)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.equals-with-another-brand-is-refused.maxon:9:13: argument type mismatch for 'other': expected 'Xs', got 'Ys'
```

<!-- test: error.a-self-parameter-of-a-declared-generic-takes-the-receivers-brand -->
```maxon
typealias Count = int(0 to 100)

type Box uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemOf(other Self) returns T where T implements Copyable
		return other.item.clone()
	end 'itemOf'
end 'Box'

typealias CountsA = Box with Count

typealias CountsB = Box with Count

function main() returns ExitCode
	let a = CountsA.create(1)
	let b = CountsB.create(1)
	print("{a.itemOf(b)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-self-parameter-of-a-declared-generic-takes-the-receivers-brand.maxon:23:12: argument type mismatch for 'other': expected 'CountsA', got 'CountsB'
```

<!-- test: an-unbranded-argument-fits-a-self-parameter -->
```maxon
typealias Xs = Array with String

function main() returns ExitCode
	let xs = Xs.create(0)
	print("{xs.equals(["b"])}\n")
	print("{xs == xs}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false
true
```

<!-- test: error.a-field-of-an-inner-alias-holds-that-alias-as-its-brand -->
A field whose type is a generic instance is always spelled through an alias, so it holds that alias as its brand from its declaration and has no first store to adopt from.
```maxon
typealias Xs = Array with String

type Holder
	typealias Items = Array with String
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.items = Xs.create(0)
	print("{h.items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:15:4: cannot assign a value of type 'Xs' to field 'items' of 'Holder', which holds 'Holder.Items'
```

<!-- test: error.otherwise-across-brands -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

enum Fault implements Error
	failed
end 'Fault'

function mayFail() returns Ys throws Fault
	throw Fault.failed
end 'mayFail'

function main() returns ExitCode
	var xs = Xs.create(0)
	xs.push(1)
	let ys = try mayFail() otherwise xs
	print("{ys.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3059: specs/nominal-generic-alias/error.otherwise-across-brands.maxon:19:11: type mismatch: 'otherwise type 'Xs' does not match expected type 'Ys''
```

<!-- test: error.match-arms-across-brands -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

function pick(k Integer, xs Xs, ys Ys) returns Ys
	let r = match k 'm'
		0 gives ys
		default gives xs
	end 'm'
	return r
end 'pick'

function main() returns ExitCode
	let r = pick(0, xs: [1], ys: [2])
	print("{r.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.match-arms-across-brands.maxon:9:10: match arms give incompatible types: 'Xs' vs 'Ys'
```

<!-- test: error.struct-literal-field-store-across-brands -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

type Holder
	export var xs as Xs

	static function create(ys Ys) returns Self
		return Self{xs: ys}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create([1])
	print("{h.xs.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.struct-literal-field-store-across-brands.maxon:12:15: cannot assign a value of type 'Ys' to field 'xs' of 'Holder', which holds 'Xs'
```

<!-- test: error.a-trailing-doc-comment-keeps-a-fields-brand -->
A trailing doc comment on a field's line does not change the field's declared type.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

type Holder
	export var xs as Xs /// note

	static function create(ys Ys) returns Self
		return Self{xs: ys}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create([1])
	print("{h.xs.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-trailing-doc-comment-keeps-a-fields-brand.maxon:12:15: cannot assign a value of type 'Ys' to field 'xs' of 'Holder', which holds 'Xs'
```

<!-- test: error.union-payload-across-brands -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

union Slot
	held(v Ys)
	empty
end 'Slot'

function main() returns ExitCode
	var xs = Xs.create(0)
	xs.push(1)
	let s = Slot.held(xs)
	match s 'go'
		held(v) then return v.count() as ExitCode
		empty then return 1
	end 'go'
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.union-payload-across-brands.maxon:16:15: argument type mismatch for 'v': expected 'Ys', got 'Xs'
```

<!-- test: error.a-bare-generic-alias-parameter-refuses-another-alias-of-its-instance -->
`alpha/` names `Array with String` as `Rows`; `main.maxon` names the same instance `Mine`. Two aliases are two
types wherever they are declared, so a `Mine` does not reach a parameter declared `Rows`.
```maxon
// --- file: alpha/a.maxon
export typealias Rows = Array with String

// --- file: main.maxon
typealias Mine = Array with String

function total(rows alpha.Rows) returns ExitCode
	return try rows.count() as ExitCode otherwise panic("out of range")
end 'total'

function main() returns ExitCode
	var m = Mine.create(0)
	m.push("a")
	return total(m)
end 'main'
```
```maxoncstderr
error E3005: <fragment>:15:9: argument type mismatch for 'rows': expected 'Rows', got 'Mine'
```

<!-- test: error.a-qualified-generic-alias-parameter-refuses-another-alias-of-its-instance -->
The same parameter spelled through its directory, `alpha.Rows`. A qualified spelling names the same alias as the
bare one, so it is refused the same way.
```maxon
// --- file: alpha/a.maxon
export typealias Rows = Array with String

// --- file: main.maxon
typealias Mine = Array with String

function total(rows alpha.Rows) returns ExitCode
	return try rows.count() as ExitCode otherwise panic("out of range")
end 'total'

function main() returns ExitCode
	var m = Mine.create(0)
	m.push("a")
	return total(m)
end 'main'
```
```maxoncstderr
error E3005: <fragment>:15:9: argument type mismatch for 'rows': expected 'Rows', got 'Mine'
```

<!-- test: error.a-two-segment-qualified-generic-alias-parameter-refuses-another-alias -->
The same parameter spelled through two directories, `lib.inner.Xs`. It names the same alias as the bare
spelling, so a `Ys` is refused the same way.
```maxon
// --- file: lib/inner/rows.maxon
public typealias Xs = Array with String

// --- file: main.maxon
typealias Ys = Array with String

function total(xs lib.inner.Xs) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("count is not an exit code")
end 'total'

function main() returns ExitCode
	var ys = Ys.create(0)
	ys.push("a")
	return total(ys)
end 'main'
```
```maxoncstderr
error E3005: <fragment>:15:9: argument type mismatch for 'xs': expected 'Xs', got 'Ys'
```

<!-- test: error.a-qualified-generic-alias-parameter-is-a-rows-inside-its-body -->
The other direction: inside `relay`, the parameter declared `alpha.Rows` is a `Rows`, so it does not reach a
parameter declared `Mine`.
```maxon
// --- file: alpha/a.maxon
export typealias Rows = Array with String

export function makeRows() returns Rows
	var rows = Rows.create(0)
	rows.push("a")
	return rows
end 'makeRows'

// --- file: main.maxon
typealias Mine = Array with String

function first(m Mine) returns ExitCode
	return try m.count() as ExitCode otherwise panic("out of range")
end 'first'

function relay(rows alpha.Rows) returns ExitCode
	return first(rows)
end 'relay'

function main() returns ExitCode
	return relay(alpha.makeRows())
end 'main'
```
```maxoncstderr
error E3005: <fragment>:19:9: argument type mismatch for 'm': expected 'Mine', got 'Rows'
```

<!-- test: a-generic-instance-spelled-bare-and-qualified-is-one-instance -->
`alpha/` writes its element `Integer` bare and `main.maxon` writes the same declaration as `alpha.Integer`. Both
spellings name one declaration, so `Rows` and `Mine` are two aliases of one instance and the `as` is a re-brand.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export typealias Rows = Array with Integer

export function makeRows() returns Rows
	var rows = Rows.create(0)
	rows.push(7)
	return rows
end 'makeRows'

// --- file: main.maxon
typealias Mine = Array with alpha.Integer

function main() returns ExitCode
	let m = alpha.makeRows() as Mine
	print("{m.count()}")
	return try (try m.get(0) otherwise 0) as ExitCode otherwise panic("try m.get(0) otherwise 0 is not an exit code")
end 'main'
```
```exitcode
7
```
```stdout
1
```

<!-- test: a-qualified-element-keeps-its-declaration-beside-a-contested-name -->
`alpha/` and `beta/` each export an `Integer`, `alpha/`'s over `int(0 to 1000)` and `beta/`'s over
`int(0 to 5)`: two declarations of one name. `main.maxon` sees both, so it names the one it means through its
directory, and `Wide`'s element is `alpha/`'s declaration, at a pushed element and at a literal adopted by a
field. `7` and `8` fit `alpha.Integer` and would not fit `beta.Integer`.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

// --- file: beta/b.maxon
export typealias Integer = int(0 to 5)

// --- file: main.maxon
typealias Wide = Array with alpha.Integer

type Holder
	var xs as Wide
	var seeds as Wide

	static function create() returns Self
		var xs = Wide.create(0)
		xs.push(7)
		return Self{xs: xs, seeds: [8]}
	end 'create'

	function first() returns alpha.Integer
		return try (try xs.get(0) otherwise 0) + (try seeds.get(0) otherwise 0) otherwise panic("out of range")
	end 'first'

	function count() returns ExitCode
		return try xs.count() as ExitCode otherwise panic("out of range")
	end 'count'
end 'Holder'

function seed() returns beta.Integer
	return 3
end 'seed'

function main() returns ExitCode
	let holder = Holder.create()
	let narrow = seed()
	print("{holder.count()}")
	return try ((holder.first() as Count) + (narrow as Count)) as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
18
```
```stdout
1
```

<!-- test: a-generic-instance-over-a-qualified-cross-form-alias-is-one-instance -->
`api/` declares `Score` as a function alias and `legacy/` declares `Score` as a ranged alias: two
declarations of one name, of two forms, so `api/` and `app/` both write the element `api.Score`. `Scores` and
`Mine` are two aliases of one instance and the `as` is a re-brand.
```maxon
// --- file: api/score.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Score = function(Integer) returns Integer

export typealias Scores = Array with api.Score

function addOne(n Integer) returns Integer
	return try n + 1 otherwise panic("out of range")
end 'addOne'

export function makeScores() returns Scores
	var scores = Scores.create(0)
	scores.push(addOne)
	return scores
end 'makeScores'

// --- file: legacy/score.maxon
export typealias Score = int(0 to 100)

// --- file: app/main.maxon
typealias Mine = Array with api.Score

function main() returns ExitCode
	let m = api.makeScores() as Mine
	let h = try m.get(0) otherwise panic("makeScores pushed one score")
	let rank = 7 as legacy.Score
	print("{m.count()} {rank}")
	return try h(6) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```
```stdout
1 7
```

### Where a brand comes from

<!-- test: error.a-loop-over-rows-carries-the-element-brand -->
`Rows = Array with Row` is spelled through the alias `Row`, so `for row in rows` binds a `Row` — and a
`Row` is not a `Col`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Row = Array with Integer

typealias Rows = Array with Row

typealias Col = Array with Integer

function sumCol(c Col) returns Integer
	var t = 0 as Integer
	for v in c 'each'
		t = try t + v otherwise panic("out of range")
	end 'each'
	return t
end 'sumCol'

function main() returns ExitCode
	var rows = Rows.create(0)
	rows.push([1, 2])
	var total = 0 as Integer
	for row in rows 'each'
		total = total + sumCol(row)
	end 'each'
	print("{total}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-loop-over-rows-carries-the-element-brand.maxon:23:19: argument type mismatch for 'c': expected 'Col', got 'Row'
```

<!-- test: an-inline-spelled-element-carries-no-brand -->
The shallow half: `Array with (Array with Integer)` names its element INLINE, so a row read out of it is
unbranded and fits both `Xs` and `Ys`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

typealias Inline = Array with (Array with Integer)

function first(xs Xs) returns Integer
	return try xs.get(0) otherwise 0
end 'first'

function total(ys Ys) returns Integer
	var t = 0 as Integer
	for y in ys 'each'
		t = try t + y otherwise panic("out of range")
	end 'each'
	return t
end 'total'

function main() returns ExitCode
	var rows = Inline.create(0)
	rows.push([1, 2])
	rows.push([3])
	var acc = 0 as Integer
	for row in rows 'each'
		acc = try acc + first(row) + total(row) otherwise panic("out of range")
	end 'each'
	print("{acc}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
```

<!-- test: error.a-self-result-keeps-the-receivers-brand -->
`bump()` is declared `returns Self`; called on an `A`, its result is an `A`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Box uses T
	export var item as T

	static function create(v T) returns Self where T implements Copyable
		return Self{item: v.clone()}
	end 'create'

	function bump() returns Self where T implements Copyable
		return Self{item: self.item.clone()}
	end 'bump'
end 'Box'

typealias A = Box with Integer

typealias B = Box with Integer

function takesB(b B) returns Integer
	return b.item
end 'takesB'

function main() returns ExitCode
	let a = A.create(4)
	let r = takesB(a.bump())
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-self-result-keeps-the-receivers-brand.maxon:26:10: argument type mismatch for 'b': expected 'B', got 'A'
```

<!-- test: error.a-field-read-carries-the-fields-brand -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

type Holder
	export var xs as Xs

	static function create() returns Self
		return Self{xs: [5, 6]}
	end 'create'
end 'Holder'

function sumYs(ys Ys) returns Integer
	var t = 0 as Integer
	for y in ys 'each'
		t = try t + y otherwise panic("out of range")
	end 'each'
	return t
end 'sumYs'

function main() returns ExitCode
	let h = Holder.create()
	let r = sumYs(h.xs)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-field-read-carries-the-fields-brand.maxon:26:10: argument type mismatch for 'ys': expected 'Ys', got 'Xs'
```

<!-- test: an-unbranded-merge-adopts-nothing -->
A conditional over two literals merges two unbranded arms; the result is unbranded and fits either slot.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

function sumXs(xs Xs) returns Integer
	var t = 0 as Integer
	for x in xs 'each'
		t = try t + x otherwise panic("out of range")
	end 'each'
	return t
end 'sumXs'

function sumYs(ys Ys) returns Integer
	var t = 0 as Integer
	for y in ys 'each'
		t = try t + y otherwise panic("out of range")
	end 'each'
	return t
end 'sumYs'

function main() returns ExitCode
	let k = 3 as Integer
	let picked = [7] if k > 2 else [8, 9]
	print("{sumXs(picked)} {sumYs(picked)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 7
```

<!-- test: error.interface-impl-brand-must-match -->
A conformance compares the brand each side declares — `take(xs Ys)` does not implement `take(xs Xs)` — and the
diagnostic prints the spellings, not the instance mint.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

interface Bag
	function take(xs Xs) returns Integer
end 'Bag'

type Sack implements Bag
	let n as Integer

	function take(xs Ys) returns Integer
		print("{xs.count()}")
		return n
	end 'take'

	static function create() returns Self
		return Self{n: 41}
	end 'create'
end 'Sack'

function main() returns ExitCode
	let s = Sack.create()
	var f = Ys.create(0)
	f.push(1)
	print("{s.take(f)}")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/nominal-generic-alias/error.interface-impl-brand-must-match.maxon:12:6: Partial interface implementation: type 'Sack' has 1 method(s) with wrong signature:
  - take(xs Ys) returns Integer (expected take(xs Xs) returns Integer)
```

### `as` — a re-brand costs nothing, and a different element layout is still not a cast target

<!-- test: as-rebrands-both-ways -->
The cast changes the brand and nothing else — the emitted code shows no operation surviving for either `as`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

function sumXs(xs Xs) returns Integer
	var t = 0 as Integer
	for x in xs 'each'
		t = try t + x otherwise panic("out of range")
	end 'each'
	return t
end 'sumXs'

function sumYs(ys Ys) returns Integer
	var t = 0 as Integer
	for y in ys 'each'
		t = try t + y otherwise panic("out of range")
	end 'each'
	return t
end 'sumYs'

function main() returns ExitCode
	var xs = Xs.create(0)
	xs.push(20)
	xs.push(22)
	let ys = xs as Ys
	let back = ys.clone() as Xs
	print("{sumYs(ys)} {sumXs(back)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42 42
```

<!-- test: a-cast-between-nested-instances-over-one-declaration-is-a-rebrand -->
`alpha/` writes its nested element `Integer` bare and `main.maxon` writes the same declaration as
`alpha.Integer`, one level down. Both spellings name one declaration at every level, so `Grid` and `Mine` are
two aliases of one instance and the `as` is a re-brand.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(0 to 1000)

export typealias Grid = Array with (Array with Integer)

export function makeGrid() returns Grid
	var grid = Grid.create(0)
	grid.push([7])
	return grid
end 'makeGrid'

// --- file: main.maxon
typealias Mine = Array with (Array with alpha.Integer)

function main() returns ExitCode
	let m = alpha.makeGrid() as Mine
	let row = try m.get(0) otherwise panic("makeGrid pushed one row")
	print("{m.count()}")
	return try (try row.get(0) otherwise 0) as ExitCode otherwise panic("try row.get(0) otherwise 0 is not an exit code")
end 'main'
```
```exitcode
7
```
```stdout
1
```

<!-- test: error.as-to-a-different-instance-is-still-refused -->
The boundary of the re-brand: `WideCol` and `NarrowCol` are two INSTANCES (eight-byte and one-byte
elements), not two brands of one, and `type-casting.md`'s refusal stands unchanged.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 63)

typealias WideCol = Array with Wide

typealias NarrowCol = Array with Narrow

function widthOf(c NarrowCol) returns ExitCode
	return try c.count() as ExitCode otherwise panic("out of range")
end 'widthOf'

function main() returns ExitCode
	var w = WideCol.create(0)
	w.push(5)
	let n = w as NarrowCol
	return widthOf(n)
end 'main'
```
```maxoncstderr
error E3131: specs/nominal-generic-alias/error.as-to-a-different-instance-is-still-refused.maxon:17:12: Cannot cast to 'Array with Narrow': a container's elements have a storage layout of their own, so 'Array with Wide' cannot be retagged as one — build the container with the element type you need, or convert it element by element
```

<!-- test: error.a-cast-between-fixed-arrays-of-two-sizes-is-not-a-rebrand -->
Two files of one directory each declare an unmarked `Limit` over one range. `Wide` is a `FixedArray with 8`
of `pkg/lib.maxon`'s and `Quad` a `FixedArray with 4` of `app/main.maxon`'s: the elements share a layout but the containers do not, and the cast is
refused. The exported field that carries the value names an unmarked alias, which E3167 refuses too.
```maxon
// --- file: pkg/lib.maxon
typealias Limit = int(0 to 9)

typealias Wide = FixedArray with 8 Limit

export type Holder
	export var slots as Wide

	export static function make() returns Holder
		return Holder{slots: Wide.create()}
	end 'make'
end 'Holder'

// --- file: app/main.maxon
typealias Limit = int(0 to 9)

typealias Quad = FixedArray with 4 Limit

function main() returns ExitCode
	let q = pkg.Holder.make().slots as Quad
	return q.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3131: app/specs/nominal-generic-alias/error.a-cast-between-fixed-arrays-of-two-sizes-is-not-a-rebrand.maxon:21:34: Cannot cast to 'FixedArray with 4 app.Limit': a container's elements have a storage layout of their own, so 'FixedArray with 8 pkg.Limit' cannot be retagged as one — build the container with the element type you need, or convert it element by element
error E3167: pkg/specs/nominal-generic-alias/error.a-cast-between-fixed-arrays-of-two-sizes-is-not-a-rebrand.maxon:8:22: exported field 'pkg.Holder.slots' names unexported typealias 'Wide' in its type
```

<!-- test: a-cast-between-a-library-and-an-authors-same-layout-element-is-a-rebrand -->
This file declares a `Count` of its own over the library's range. `Array with Count` and
`Array with stdlib.Count` are two instances whose elements differ only by declaration: one underlying
type, one range, one domain, so one storage layout. The explicit `as` re-brands the container, and the
result is a `Counts` that reaches a `Counts` parameter and reads back the elements pushed as `stdlib.Count`.
```maxon
typealias Count = int(0 to u64.max)

typealias Counts = Array with Count

typealias LibCounts = Array with stdlib.Count

function firstOf(xs Counts) returns Count
	return try xs.get(0) otherwise panic("the caller pushed two counts")
end 'firstOf'

function main() returns ExitCode
	var theirs = LibCounts.create(0)
	theirs.push(3)
	theirs.push(4)
	let mine = theirs as Counts
	print("{mine.count()} {firstOf(mine)}")
	return try mine.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stdout
2 3
```

<!-- test: error.a-cast-between-elements-of-two-ranges-is-refused -->
Two files of one directory each declare an unmarked `Limit`, over two ranges of one byte width. `Lows`
is an `Array` of `pkg/lib.maxon`'s `Limit` and `Highs` an `Array` of `app/main.maxon`'s: the elements share
a name but not a range, so their layouts differ and the cast is refused. The exported field that carries the
value names an unmarked alias, which E3167 refuses too.
```maxon
// --- file: pkg/lib.maxon
typealias Limit = int(0 to 9)

typealias Lows = Array with Limit

export type Holder
	export var slots as Lows

	export static function make() returns Holder
		return Holder{slots: Lows.create(0)}
	end 'make'
end 'Holder'

// --- file: app/main.maxon
typealias Limit = int(0 to 99)

typealias Highs = Array with Limit

function main() returns ExitCode
	let h = pkg.Holder.make().slots as Highs
	return h.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3131: app/specs/nominal-generic-alias/error.a-cast-between-elements-of-two-ranges-is-refused.maxon:21:34: Cannot cast to 'Array with app.Limit': a container's elements have a storage layout of their own, so 'Array with pkg.Limit' cannot be retagged as one — build the container with the element type you need, or convert it element by element
error E3167: pkg/specs/nominal-generic-alias/error.a-cast-between-elements-of-two-ranges-is-refused.maxon:8:22: exported field 'pkg.Holder.slots' names unexported typealias 'Lows' in its type
```

<!-- test: error.a-managed-buffer-of-one-brand-does-not-reach-another-brands-parameter -->
<!-- tier: stdlib -->
`ys.managed` is a `__ManagedMemory`, a type of its own, and a parameter declared with an array alias
(`Xs` here, another brand of `Ys`'s instance) takes an array and not that view.
```maxon
typealias Xs = Array with Byte

typealias Ys = Array with Byte

function first(x Xs) returns ExitCode
	return (try x.get(0) otherwise 0) as ExitCode
end 'first'

function main() returns ExitCode
	var ys = Ys.create(0)
	ys.push(7)
	return first(ys.managed)
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-managed-buffer-of-one-brand-does-not-reach-another-brands-parameter.maxon:13:9: argument type mismatch for 'x': expected 'Xs', got '__ManagedMemory (the view of Ys)'
```

<!-- test: error.a-managed-view-does-not-reach-its-own-arrays-alias-parameter -->
<!-- tier: stdlib -->
The view of an array built from `Bytes` is no more an array of `Bytes` than another brand's is: the parameter
declared `Bytes` takes the array, and the view is the type mismatch.
```maxon
typealias Bytes = Array with Byte

function first(b Bytes) returns ExitCode
	return (try b.get(0) otherwise 0) as ExitCode
end 'first'

function main() returns ExitCode
	var a = Bytes.create(0)
	a.push(7)
	return first(a.managed)
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:9: argument type mismatch for 'b': expected 'Bytes', got '__ManagedMemory (the view of Bytes)'
```

<!-- test: a-managed-view-reaches-a-view-parameter-of-its-own-arrays-element -->
<!-- tier: stdlib -->
A parameter declared `__ManagedMemory with Byte` takes the view of an array of `Byte`, whichever alias the array
was built from.
```maxon
typealias Bytes = Array with Byte

function first(b __ManagedMemory with Byte) returns ExitCode
	return (try b.get(0) otherwise 0) as ExitCode
end 'first'

function main() returns ExitCode
	var a = Bytes.create(0)
	a.push(7)
	return first(a.managed)
end 'main'
```
```exitcode
7
```

<!-- test: error.a-view-binding-does-not-take-another-aliass-view -->
<!-- tier: stdlib -->
A view keeps its array's brand wherever it is held, not only at a parameter. `m` is bound from
`bytes.managed`, so it holds a view under `Bytes`; `other.managed` is under `Other`, and the rebind crosses
from one brand to the other.
```maxon
typealias Bytes = Array with Byte

typealias Other = Array with Byte

function main() returns ExitCode
	var bytes = Bytes.create(0)
	bytes.push(7)
	var other = Other.create(0)
	other.push(9)
	var m = bytes.managed
	m = other.managed
	return (try m.get(0) otherwise 0) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-view-binding-does-not-take-another-aliass-view.maxon:12:2: cannot assign a value of type '__ManagedMemory (the view of Other)' to variable 'm', which holds '__ManagedMemory (the view of Bytes)'; line 11 gave 'm' that brand: re-brand this value with 'as', or declare 'm' of the typealias that it is to hold
```

<!-- test: error.a-view-join-does-not-merge-two-aliases-views -->
<!-- tier: stdlib -->
The same crossing at a join: the two arms of the `match` give views under two brands.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Bytes = Array with Byte

typealias Other = Array with Byte

function pick(k Integer, bytes Bytes, other Other) returns ExitCode
	let m = match k 'm'
		0 gives bytes.managed
		default gives other.managed
	end 'm'
	return (try m.get(0) otherwise 0) as ExitCode
end 'pick'

function main() returns ExitCode
	return pick(0, bytes: [7], other: [9])
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-view-join-does-not-merge-two-aliases-views.maxon:9:10: match arms give incompatible types: '__ManagedMemory (the view of Other)' vs '__ManagedMemory (the view of Bytes)'
```

<!-- test: a-view-of-an-unbranded-row-reaches-a-view-parameter -->
<!-- tier: stdlib -->
A row read out of `Rows` is unbranded, because `Rows` spells its element inline, and its view reaches a
parameter declared `__ManagedMemory with Byte` as a branded array's view does.
```maxon
typealias Rows = Array with (Array with Byte)

function first(b __ManagedMemory with Byte) returns ExitCode
	return (try b.get(0) otherwise 0) as ExitCode
end 'first'

function main() returns ExitCode
	var rows = Rows.create(0)
	rows.push([7, 9])
	let row = rows.get(0)
	print("{first(row.managed)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-literal-decays-into-a-narrow-ranged-brand -->
⭐ **THE DECAY CONTROL ABOVE USES A FULL-RANGE ELEMENT, AND THAT IS THE ONE CASE THE RULE CANNOT FAIL IN.**
`a-literal-decays-into-any-brand` declares `Integer = int(i64.min to i64.max)`, so its literal's own inferred
element type and the brand's element type are the same type and no adoption is needed to make them agree.
A brand over a NARROWER element is where "a literal carries no brand and fits any" has to do work.

⚠ **AND THE LANGUAGE ALREADY ANSWERS THIS EVERYWHERE ELSE.** A bare `3` adopts `Count` at a scalar
parameter, and `xs.push(1)` adopts it at an element store — both compile. An array literal is the only
position where the elements are typed by their own spelling instead of by the slot receiving them, which
makes a `[1, 2, 3]` an `Array with <full-range int>` that no `Count` brand will take. The four doors below
are the same adoption asked four ways, and a rule that answers two of them differently is not a rule about
ranges.

⚠ **WHERE THE ADOPTION STOPS, AND IT IS WORTH KNOWING BEFORE YOU MEET IT.** The slot must be one the compiler
can name before the argument is parsed, which excludes a MODULE-SCOPE
initializer, whose literal is built by the constant folder from its own first element and is never offered a
slot at all.

⭐⭐ **"FITS ANY" IS GATED WITH *TWO* BRANDS, BECAUSE ONE BRAND CANNOT TELL IT FROM "FITS THE ONE".** `Xs` and
`Ys` are distinct brands over the identical narrow element, and the SAME literal reaches both — which is the
half of the rule a single-brand program leaves unmeasured. The refusal that bounds it is next door and
unchanged: a BUILT `Xs` at a `Ys` parameter is still `E3005`
(`error.xs-into-ys-parameter`), because a value that carries a brand keeps it.
```maxon
typealias Count = int(0 to 1000)

typealias Xs = Array with Count

typealias Ys = Array with Count

function totalXs(xs Xs) returns Count
	var t = 0 as Count
	for x in xs 'each'
		t = try t + x otherwise panic("out of range")
	end 'each'
	return t
end 'totalXs'

function totalYs(ys Ys) returns Count
	var t = 0 as Count
	for y in ys 'each'
		t = try t + y otherwise panic("out of range")
	end 'each'
	return t
end 'totalYs'

function one(n Count) returns Count
	return n
end 'one'

function main() returns ExitCode
	let viaLiteral = totalXs([1, 2, 3])
	let viaOtherBrand = totalYs([1, 2, 3])
	let viaScalar = one(3)
	var built = Xs.create(0)
	built.push(1)
	built.push(2)
	let viaPush = totalXs(built)
	return try (viaLiteral + viaOtherBrand + viaScalar + viaPush) as ExitCode otherwise panic("the value is not an exit code")
end 'main'
```
```exitcode
18
```

<!-- test: an-eight-byte-ranged-element-is-adopted-too -->
### The element does not have to be NARROWER — it has to be a different TYPE
⛔⛔ **`int(0 to i64.max)` AND `int(0 to u64.max)` OCCUPY A MACHINE WORD, EXACTLY AS A BARE `int` DOES, AND
THAT IS THE CLASS A STRIDE COMPARISON CANNOT SEE.** They are stdlib's own shape — `Array.ElementIndex`,
`File.FileSize`, `Clock.DurationMs`, `Array.Count` — and `int(0 to u64.max)` is written 318
times in this suite, so nothing here was measuring it. A literal at such a slot is adopted for the same
reason a narrow one is: the element is a different TYPE, whatever number of bytes it happens to take.

⚠ Both doors are gated, because they were both wrong: the ARGUMENT below, and the `from` head, which had
never accepted this class either.
```maxon
typealias NonNeg = int(0 to i64.max)

typealias NonNegArray = Array with NonNeg

typealias Unsigned = int(0 to u64.max)

typealias UnsignedArray = Array with Unsigned

function total(xs NonNegArray) returns NonNeg
	var t = 0 as NonNeg
	for x in xs 'each'
		t = try t + x otherwise panic("out of range")
	end 'each'
	return t
end 'total'

function size(ys UnsignedArray) returns Unsigned
	return ys.count() as Unsigned
end 'size'

function main() returns ExitCode
	let viaArgument = try total([1, 2, 3]) as ExitCode otherwise panic("out of range")
	let viaHead = try size(UnsignedArray from [1, 2, 3]) as ExitCode otherwise panic("out of range")
	return try viaArgument + viaHead otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: error.an-adopted-element-is-still-range-checked -->
### Adoption CHECKS the elements; it does not assume them
⚠ **THE SAME-STRIDE CLASS IS WHERE THIS COULD HAVE BEEN LOST SILENTLY.** An element is sent through the
conversion door — the one that carries the range guard — and a slot whose element merely occupies the same
number of bytes must not skip it. `-1` is a machine word exactly as `1` is, and `int(0 to u64.max)` holds
neither sign bit nor any negative value.
```maxon
typealias Unsigned = int(0 to u64.max)

typealias UnsignedArray = Array with Unsigned

function total(xs UnsignedArray) returns Unsigned
	var t = 0 as Unsigned
	for x in xs 'each'
		t = try t + x otherwise panic("out of range")
	end 'each'
	return t
end 'total'

function main() returns ExitCode
	return total([-1]) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.an-adopted-element-is-still-range-checked.maxon:15:16: Value -1 is outside the range of 'Unsigned' (int(0 to 18446744073709551615))
```

<!-- test: a-conditional-hands-the-slot-to-both-arms -->
### A `… if … else …` is ONE value in the slot, so both arms are built at the slot's element type
⛔ **THE ARM THAT PARSES FIRST MUST NOT TAKE THE ANSWER AWAY FROM THE OTHER.** The true arm is parsed before
the `if` reveals the form, so a slot's answer keyed on the conditional's own first token is spent by the
time the false arm is read — and the two arms then merge as *"true branch is 'Xs' but false branch is
'Array_int'"*, a refusal stating that two textually identical literals are different types.
```maxon
typealias Count = int(0 to 1000)

typealias Xs = Array with Count

function total(xs Xs) returns Count
	var t = 0 as Count
	for x in xs 'each'
		t = try t + x otherwise panic("out of range")
	end 'each'
	return t
end 'total'

function main() returns ExitCode
	let taken = total([1, 2] if true else [30, 40])
	let skipped = total([1, 2] if false else [30, 40])
	return try (taken + skipped) as ExitCode otherwise panic("taken + skipped is not an exit code")
end 'main'
```
```exitcode
73
```

<!-- test: a-type-parameter-slot-of-a-concrete-instance-adopts-a-literal -->
### A method of a concrete instance names the slot its type parameter stands for
`Map.upsert`'s `value` is declared `Value`, which `ItemIndex` fixes to `Items`, so a literal written there is
built as an `Items`; and an `otherwise` literal is built as the `Items` the lookup it falls back from hands
back.
```maxon
typealias Key = int(0 to 1000)

typealias Items = Array with Key

typealias ItemIndex = Map with (Key, Items)

function main() returns ExitCode
	var index = ItemIndex.create()
	index.upsert(500, value: [1, 2])
	let found = try index.get(500) otherwise [0]
	print("{index.count()} {found.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: a-clone-of-a-declared-generics-instance-is-a-record-of-its-own -->
### A clone of an instance copies what its type argument fixes
`b.clone()` on a `Box with String` copies the `String` the instance holds, so writing the copy's field leaves
the source's unchanged.
```maxon
type Box uses T
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

typealias Label = Box with String

function main() returns ExitCode
	let original = Label.create("first")
	var copy = original.clone()
	copy.item = "second"
	print("{original.item} {copy.item}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first second
```

<!-- test: a-parameter-spelled-with-the-receivers-bare-base-fits-any-brand-of-its-instance -->
Only a parameter spelled `Self` takes the receiver's brand. One spelled with the generic base is an ordinary parameter, and an ordinary parameter of a bare instance fits every brand of it.
```maxon
typealias Count = int(0 to 100)

type Box uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	function itemOf(other Box) returns T where T implements Copyable
		return other.item.clone()
	end 'itemOf'
end 'Box'

typealias CountsA = Box with Count

typealias CountsB = Box with Count

function main() returns ExitCode
	let a = CountsA.create(1)
	let b = CountsB.create(2)
	print("{a.itemOf(b)}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: error.two-vars-each-first-storing-the-other-resolve-from-the-first-store-and-the-later-direct-store-is-refused -->
`b = a` and `a = b` each store a value whose brand is settled later. Resolution starts at the first store, `b = a`, which needs `a`'s brand. `a`'s first store, `a = b`, needs `b`'s brand, which is the one being resolved, so it carries nothing and `a` adopts the `Xs` of its direct store. `b = a` then carries `Xs`, `b` is an `Xs`, and the direct `Ys` store into it is the one refused.
```maxon
typealias Xs = Array with String

typealias Ys = Array with String

function main() returns ExitCode
	var a = ["a"]
	var b = ["b"]
	b = a
	a = b
	a = Xs.create(0)
	b = Ys.create(0)
	print("{a.count()}{b.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.two-vars-each-first-storing-the-other-resolve-from-the-first-store-and-the-later-direct-store-is-refused.maxon:12:2: cannot assign a value of type 'Ys' to variable 'b', which holds 'Xs'; line 9 gave 'b' that brand: re-brand this value with 'as', or declare 'b' of the typealias that it is to hold
```

<!-- test: error.an-indirect-call-argument-of-another-brand-is-refused -->
The function value is `takeYs`, whose parameter is a `Ys`.
```maxon
typealias Xs = Array with String

typealias Ys = Array with String

function main() returns ExitCode
	let a = Xs.create(0)
	let f = takeYs
	f(a)
	return 0
end 'main'

function takeYs(ys Ys)
	print("{ys.count()}\n")
end 'takeYs'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.an-indirect-call-argument-of-another-brand-is-refused.maxon:9:2: argument type mismatch for 1: expected 'Ys', got 'Xs'
```

<!-- test: a-tuple-alias-over-a-brand-declared-after-its-uses-is-the-tuple-a-literal-builds -->
The tuple type is named where the alias is declared, and a literal of the same elements is that type, whichever of the declarations the file reads first.
```maxon
function make(x Xs) returns Pair
	return (x.clone(), 1)
end 'make'

function total(p Pair) returns Count
	return try p.0.count() as Count otherwise panic("out of range")
end 'total'

function main() returns ExitCode
	var x = Xs.create(0)
	x.push("a")
	x.push("b")
	let p = make(x)
	print("{total(p)}\n")
	var y = Xs.create(0)
	y.push("c")
	let q = (y, 2 as Count)
	print("{total(q)}\n")
	return 0
end 'main'

typealias Pair = (Xs, Count)

typealias Count = int(0 to 100)

typealias Xs = Array with String
```
```stdout
2
1
```
```exitcode
0
```

<!-- test: error.a-service-message-argument-of-another-brand-is-refused -->
The message parameter is a `Ys`; the argument is an `Xs`.
```maxon
typealias Xs = Array with String

typealias Ys = Array with String

typealias Count = int(0 to 100)

service Sink has stopPolicy Drain
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes ys Ys)
		self.seen = try self.seen + 1 otherwise panic("out of range")
		print("{ys.count()}\n")
	end 'take'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create()
	try h.take(Xs.create(0)) otherwise panic("send take")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-service-message-argument-of-another-brand-is-refused.maxon:23:8: argument type mismatch for 'ys': expected 'Ys', got 'Xs'
```

<!-- test: error.a-call-result-of-a-qualified-return-wears-the-brand-it-names -->
`alpha/` and `beta/` each export a `Numbers` over one instance, so each file that writes one qualifies it. `makeA` returns `alpha.Numbers` and `takeB` takes `beta.Numbers`: the result wears `alpha/`'s brand and does not reach `beta/`'s parameter.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Numbers = Array with Integer

export function makeA() returns alpha.Numbers
	var xs = alpha.Numbers.create(0)
	xs.push(3)
	return xs
end 'makeA'

// --- file: beta/b.maxon
export typealias Numbers = Array with alpha.Integer

export function takeB(xs beta.Numbers) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'takeB'

// --- file: main.maxon
function main() returns ExitCode
	return beta.takeB(alpha.makeA())
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-call-result-of-a-qualified-return-wears-the-brand-it-names.maxon:22:14: argument type mismatch for 'xs': expected 'beta.Numbers', got 'alpha.Numbers'
```

<!-- test: error.a-call-result-wears-the-brand-of-the-file-that-declared-the-callee -->
`a/` exports a `Numbers` and `makeA` returns it, written bare. `p/` declares a `Numbers` of its own over the same instance, visible to `p/` alone, and takes it as `p.Numbers`. `makeA` is declared in `a/a.maxon`, so its result is `a/`'s `Numbers` and not the `Numbers` the calling file declares.
```maxon
// --- file: a/a.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Numbers = Array with Integer

export function makeA() returns Numbers
	var xs = Numbers.create(0)
	xs.push(3)
	return xs
end 'makeA'

// --- file: p/c.maxon
typealias Numbers = Array with a.Integer

function takeC(xs p.Numbers) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'takeC'

function main() returns ExitCode
	return takeC(a.makeA())
end 'main'
```
```maxoncstderr
error E3005: p/specs/nominal-generic-alias/error.a-call-result-wears-the-brand-of-the-file-that-declared-the-callee.maxon:21:9: argument type mismatch for 'xs': expected 'p.Numbers', got 'a.Numbers'
```

<!-- test: a-call-result-of-a-qualified-existential-return-is-iterated -->
`makeSeq` returns a parameterized existential spelled through its directory, `alpha.IntegerSeq`. The caller in `main.maxon` iterates the result, so the witness half of the returned value is resolved in `alpha/`, where the alias is declared, from the written qualified name.
```maxon
// --- file: alpha/a.maxon
export typealias Integer = int(i64.min to i64.max)

export interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

export typealias IntegerSeq = Seq with Integer

type Upto implements Seq with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{pos: 1, limit: limit}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'

	function advance(mutates self) throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'Upto'

export function makeSeq(limit Integer) returns alpha.IntegerSeq
	return Upto.create(limit)
end 'makeSeq'

// --- file: main.maxon
function main() returns ExitCode
	var sum = 0 as alpha.Integer
	for item in alpha.makeSeq(4) 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: error.a-field-read-wears-the-brand-of-the-file-that-declared-the-field -->
`a/` exports a `Numbers` and a type whose exported field `xs` holds one, written bare. `p/` declares a `Numbers` of its own over the same instance, visible to `p/` alone, and takes it as `p.Numbers`. The field is declared in `a/a.maxon`, so reading it from `p/` yields `a/`'s `Numbers` and not the `Numbers` the reading file declares.
```maxon
// --- file: a/a.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Numbers = Array with Integer

export type Box
	export var xs as Numbers

	export static function create() returns Self
		var xs = Numbers.create(0)
		xs.push(3)
		return Self{xs: xs}
	end 'create'
end 'Box'

// --- file: p/c.maxon
typealias Numbers = Array with a.Integer

function takeC(xs p.Numbers) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'takeC'

function main() returns ExitCode
	let b = a.Box.create()
	return takeC(b.xs)
end 'main'
```
```maxoncstderr
error E3005: p/specs/nominal-generic-alias/error.a-field-read-wears-the-brand-of-the-file-that-declared-the-field.maxon:26:9: argument type mismatch for 'xs': expected 'p.Numbers', got 'a.Numbers'
```

<!-- test: error.a-union-payload-read-wears-the-brand-of-the-file-that-declared-the-union -->
`a/` exports a `Numbers` and a union whose payload holds one. `p/` declares a `Numbers` of its own over the same instance and takes it as `p.Numbers`. The payload is declared in `a/a.maxon`, so the binding a `match` in `p/` makes wears `a/`'s `Numbers`.
```maxon
// --- file: a/a.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Numbers = Array with Integer

export union Slot
	held(xs Numbers)
	empty
end 'Slot'

export function makeSlot() returns Slot
	var xs = Numbers.create(0)
	xs.push(3)
	return Slot.held(xs)
end 'makeSlot'

// --- file: p/c.maxon
typealias Numbers = Array with a.Integer

function takeC(xs p.Numbers) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'takeC'

function main() returns ExitCode
	let s = a.makeSlot()
	match s 'go'
		held(xs) then return takeC(xs)
		empty then return 1
	end 'go'
end 'main'
```
```maxoncstderr
error E3005: p/<fragment>:28:24: argument type mismatch for 'xs': expected 'p.Numbers', got 'a.Numbers'
```

<!-- test: error.a-field-store-judges-the-value-against-the-brand-of-the-file-that-declared-the-field -->
`a/`'s `Box` holds its field `xs` as `a/`'s `Numbers`. `p/` declares a `Numbers` of its own over the same instance and stores one into the field, so the store meets a `p.Numbers` against `a.Numbers`.
```maxon
// --- file: a/a.maxon
export typealias Integer = int(i64.min to i64.max)

export typealias Numbers = Array with Integer

export type Box
	export var xs as Numbers

	export static function create() returns Self
		var xs = Numbers.create(0)
		xs.push(3)
		return Self{xs: xs}
	end 'create'
end 'Box'

// --- file: p/c.maxon
typealias Numbers = Array with a.Integer

function main() returns ExitCode
	var b = a.Box.create()
	var mine = p.Numbers.create(0)
	mine.push(4)
	b.xs = mine
	return b.xs.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: p/specs/nominal-generic-alias/error.a-field-store-judges-the-value-against-the-brand-of-the-file-that-declared-the-field.maxon:24:4: cannot assign a value of type 'p.Numbers' to field 'xs' of 'Box', which holds 'a.Numbers'
```

<!-- test: error.a-field-declared-with-a-qualified-alias-wears-the-brand-it-names -->
`alpha/` and `beta/` each export a `Numbers` over one instance, so each file that writes one qualifies it. `Box` declares its field `xs` as `alpha.Numbers`; reading it yields `alpha/`'s brand, which does not reach `beta/`'s parameter.
```maxon
// --- file: base/s.maxon
export typealias Integer = int(i64.min to i64.max)

// --- file: alpha/a.maxon
export typealias Numbers = Array with base.Integer

// --- file: beta/b.maxon
export typealias Numbers = Array with base.Integer

export function takeB(xs beta.Numbers) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'takeB'

// --- file: holder/h.maxon
export type Box
	export var xs as alpha.Numbers

	export static function create() returns Self
		var xs = alpha.Numbers.create(0)
		xs.push(3)
		return Self{xs: xs}
	end 'create'
end 'Box'

// --- file: main.maxon
function main() returns ExitCode
	let b = holder.Box.create()
	return beta.takeB(b.xs)
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-field-declared-with-a-qualified-alias-wears-the-brand-it-names.maxon:29:14: argument type mismatch for 'xs': expected 'beta.Numbers', got 'alpha.Numbers'
```

<!-- test: error.a-field-declared-with-a-qualified-alias-is-read-in-the-declaring-file -->
`holder/` and the reading directory `q/` each see a different `alpha`: the root `alpha/` and `q/alpha/` both export a `Numbers` over one instance. `Box`'s field is declared `alpha.Numbers` in `holder/`, where `alpha` is the root directory, so the read in `q/` wears the root brand and does not reach `q/alpha`'s parameter.
```maxon
// --- file: base/s.maxon
export typealias Integer = int(i64.min to i64.max)

// --- file: alpha/a.maxon
export typealias Numbers = Array with base.Integer

// --- file: holder/h.maxon
export type Box
	export var xs as alpha.Numbers

	export static function create() returns Self
		var xs = alpha.Numbers.create(0)
		xs.push(3)
		return Self{xs: xs}
	end 'create'
end 'Box'

// --- file: q/alpha/b.maxon
export typealias Numbers = Array with base.Integer

export function takeQ(xs q.alpha.Numbers) returns ExitCode
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'takeQ'

// --- file: q/main.maxon
function main() returns ExitCode
	let b = holder.Box.create()
	return q.alpha.takeQ(b.xs)
end 'main'
```
```maxoncstderr
error E3005: q/specs/nominal-generic-alias/error.a-field-declared-with-a-qualified-alias-is-read-in-the-declaring-file.maxon:29:17: argument type mismatch for 'xs': expected 'q.alpha.Numbers', got 'alpha.Numbers'
```

<!-- test: error.a-union-payload-read-carries-the-payloads-brand -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Xs = Array with Integer

typealias Ys = Array with Integer

union Slot
	held(v Xs)
	empty
end 'Slot'

function sumYs(ys Ys) returns Integer
	return ys.count() as Integer
end 'sumYs'

function main() returns ExitCode
	var xs = Xs.create(0)
	xs.push(1)
	let s = Slot.held(xs)
	match s 'go'
		held(v) then return sumYs(v) as ExitCode
		empty then return 1
	end 'go'
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-generic-alias/error.a-union-payload-read-carries-the-payloads-brand.maxon:22:23: argument type mismatch for 'ys': expected 'Ys', got 'Xs'
```
