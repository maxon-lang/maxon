---
feature: nominal-typealias
status: stable
keywords: [typealias, ranged-typealias, nominal-types, type-safety, cast, as, ExitCode, operators]
category: type-system
---

# A `typealias` Is a Nominally Distinct Type

## Documentation

Every `typealias` names its own type. Two ranged aliases over the SAME range are two types, and a value of
one never flows into a slot of the other — a parameter, a rebind, an `otherwise`, a `match` arm, a struct
field, a union payload, a generic type argument, an array element (`push`, `set`, `insert`, `from [..]`) — unless the
author writes the cast:

```text
typealias Age = int(0 to 150)
typealias Year = int(0 to 3000)

let a = 30 as Age
takesYear(a)             // E3005: expected 'Year', got 'Age'
takesYear(a as Year)     // the one door between two aliases
```

`as` crosses in BOTH directions. A widening cast (the source range provably fits the target) emits no
guard; a narrowing cast is written under `try` and keeps its runtime range check, failing into the
`otherwise` (E3057 where the range analysis does not prove the value fits and no `try` covers the cast). A cast
to the type the value already has is accepted.

**A `return` carries the cast.** `return x` from a function declared `returns T` is `return x as T`: the
one door with an implicit conversion, and it performs exactly what the written cast would. A widening
return emits no guard, a narrowing return the range analysis cannot prove fits is E3057, and `main` may return an alias-typed
value without spelling `ExitCode`. Nothing else converts a NAMED value implicitly — at an argument, a
rebind, a field store, an `otherwise` value and a match-arm merge an aliased value still demands the
cast. A literal names no alias and demands none (see Decay). Only a NOMINAL difference
converts: a different struct, a boxed union where a scalar is declared, or a lossy float where an int is
declared is refused at the `return` exactly as before.

**Decay.** A value with NO alias fits any alias slot of its structural type: a literal, a counted-loop
counter, a bare `var` initialised from a literal, the raw value of a payload-free `enum` case. A named
value fits an unnamed slot. Two DIFFERENT names conflict unless one `implements` the other.

**Subtypes.** `typealias BlockId = int(0 to u64.max) implements ElementIndex` makes `BlockId` a subtype
of `ElementIndex`: a `BlockId` goes wherever an `ElementIndex` (or any alias `ElementIndex` implements)
is declared, with no cast. The relation is one way — an `ElementIndex` needs a cast to become a
`BlockId`, and a cast to an ancestor retypes the value as the ancestor — and two subtypes of one parent are still two types. The
subtype's range must fit its parent's over the same primitive, whether or not either holds negative values
(E3178), a chain that comes back to itself is E3091, and a parent that is not a ranged typealias is E2003.

**Arithmetic.** `+`, `-`, `*`, `/`, `mod` and unary `-` have no alias of their own: they take the type of the
place their result goes into (a parameter, a field, a return value, an assignment, an `otherwise` value, a
`match` arm given there), and their operands need not be of it. `takesYear(a + a2)` over two `Age` values is
computed as a `Year`, and `takesBlock(block + varId)` over two subtypes of one parent as a `BlockId`. The two operands
of one operator are still two names to be compared: aliases that are unrelated are `E3005`, as in any other pair. The result is
range-checked at the operation: a sum that may pass the range of its place is E3057, handled by a `try` or an
`if` that rules it out. Where no place expects a type (the initialiser of a `let`, an operand of another
operator) the result is an anonymous range, the exact interval of the operation, which goes into any alias that
holds all of it. A `var`, a file-scope constant and a closure with no `returns` bound to arithmetic keep the
nearest alias that the alias of every operand that has one is or implements, where that alias holds the computed
range; operands that share none give none. A shift is of the type of its LEFT operand only, so `n shl w` is `n`'s
type whatever `w` is.

**`ExitCode` is an alias like any other.** `x as ExitCode` is legal for any alias-typed `x` and, where the
alias provably fits, emits no guard; `main`'s `return` converts the same way without it.

**Cross-file.** A typealias is its DECLARATION: the same name over the same range in two files is two
types, and a value crosses from one to the other only through `as` (`specs/typealias-file-scope.md`).

## Tests

### The doors — one refusal each

<!-- test: error.wide-into-narrow-parameter -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function takesNarrow(n Narrow) returns Narrow
	return n
end 'takesNarrow'

function main() returns ExitCode
	let w = 5 as Wide
	let r = takesNarrow(w)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.wide-into-narrow-parameter.maxon:12:10: argument type mismatch for 'n': expected 'Narrow', got 'Wide' — 'Narrow' does not hold every value of 'Wide': cast it with 'as Narrow', which fails or converts a value outside 'Narrow', or give it a type that 'Narrow' holds
```

<!-- test: error.an-alias-that-a-cast-made-is-a-distinct-type-for-a-parameter-of-a-wider-range -->
A value of an alias, made by a cast, is refused where another type is needed even if that type holds every value of the alias:
the refusal says the two are distinct types and names the cast to the type the place needs.
```maxon
typealias Score = int(-5 to 5)

function take(x FullRangeInt) returns bool
	return x == 1
end 'take'

function main() returns ExitCode
	print("{take(3 as Score)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.an-alias-that-a-cast-made-is-a-distinct-type-for-a-parameter-of-a-wider-range.maxon:9:10: argument type mismatch for 'x': expected 'FullRangeInt', got 'Score' — 'FullRangeInt' holds every value of 'Score', but the two are distinct types: cast it with 'as FullRangeInt'
```

<!-- test: error.a-signed-value-into-a-ranged-parameter-names-the-cast -->
A value the compiler cannot prove inside the alias's range is refused with the cast that crosses it.
```maxon
typealias Score = int(0 to 100)

function show(v Score) returns Score
	return v
end 'show'

function main() returns ExitCode
	var n = 5 as FullRangeInt
	n = n - 10
	return show(n) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:9: argument type mismatch for 'v': expected 'Score', got 'FullRangeInt' — 'Score' does not hold every value of 'FullRangeInt': cast it with 'as Score', which fails or converts a value outside 'Score', or give it a type that 'Score' holds
```

<!-- test: error.narrow-into-wide-parameter -->
The rejection is symmetric: a range that FITS is not a type that matches.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function takesWide(w Wide) returns Wide
	return w
end 'takesWide'

function main() returns ExitCode
	let n = 5 as Narrow
	let r = takesWide(n)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.narrow-into-wide-parameter.maxon:12:10: argument type mismatch for 'w': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.an-aliased-index-into-array-get -->
`Array.get` declares its index `ElementIndex`, so a value of another alias is refused there like at any
other parameter.
```maxon
typealias Offset = int(0 to u64.max)

typealias Row = int(0 to 1000)

typealias RowArray = Array with Row

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(4)
	let o = 0 as Offset
	let r = try rows.get(o) otherwise 0
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.an-aliased-index-into-array-get.maxon:12:19: argument type mismatch for 'index': expected 'ElementIndex', got 'Offset' — cast the argument with 'as ElementIndex'
```

<!-- test: error.an-aliased-index-into-array-set -->
```maxon
typealias Offset = int(0 to u64.max)

typealias Row = int(0 to 1000)

typealias RowArray = Array with Row

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(4)
	let o = 0 as Offset
	try rows.set(o, value: 7) otherwise panic("the row exists")
	print("{rows.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.an-aliased-index-into-array-set.maxon:12:11: argument type mismatch for 'index': expected 'ElementIndex', got 'Offset' — cast the argument with 'as ElementIndex'
```

<!-- test: error.an-aliased-length-into-array-resize -->
```maxon
typealias Offset = int(0 to u64.max)

typealias Row = int(0 to 1000)

typealias RowArray = Array with Row

function main() returns ExitCode
	var rows = RowArray.create(0)
	let o = 3 as Offset
	rows.resize(o)
	print("{rows.count()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.an-aliased-length-into-array-resize.maxon:11:7: argument type mismatch for 'newLength': expected 'ElementIndex', got 'Offset' — cast the argument with 'as ElementIndex'
```

<!-- test: error.array-count-into-another-alias -->
`count()` answers a `Count`, which is not the parameter's alias.
```maxon
typealias Narrow = int(0 to 1000)

typealias NarrowArray = Array with Narrow

function takesNarrow(n Narrow) returns Narrow
	return n
end 'takesNarrow'

function main() returns ExitCode
	var arr = NarrowArray.create(0)
	arr.push(4)
	let a = takesNarrow(arr.count())
	print("{a}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-count-into-another-alias.maxon:13:10: argument type mismatch for 'n': expected 'Narrow', got 'Count' — 'Narrow' does not hold every value of 'Count': cast it with 'as Narrow', which fails or converts a value outside 'Narrow', or give it a type that 'Narrow' holds
```

<!-- test: array-count-cast-to-count-is-accepted -->
A cast to the type the value already has is accepted: `arr.count()` is a `Count`, and so is `n`.
```maxon
typealias Narrow = int(0 to 1000)

typealias NarrowArray = Array with Narrow

function main() returns ExitCode
	var arr = NarrowArray.create(0)
	arr.push(4)
	let n = arr.count() as Count
	print("{n}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: array-count-cast-to-element-index-is-an-ancestor-cast -->
`Count` implements `ElementIndex`, so a cast to its ancestor is never unneeded: it RETYPES the value.
`n` below holds `ElementIndex`, so a rebind from an `ElementIndex` result is accepted, where a `var`
holding `Count` would refuse it with E3005.
```maxon
typealias Narrow = int(0 to 1000)

typealias NarrowArray = Array with Narrow

function firstIndex() returns ElementIndex
	return 0
end 'firstIndex'

function main() returns ExitCode
	var arr = NarrowArray.create(0)
	arr.push(4)
	var n = arr.count() as ElementIndex
	print("{n}")
	n = firstIndex()
	print("{n}\n")
	return 0
end 'main'
```
```stdout
10
```

<!-- test: every-collection-count-is-a-count -->
Every collection's `count()` is a `Count`, so each goes to a `Count` parameter with no cast.
```maxon
typealias Narrow = int(0 to 1000)

typealias NarrowArray = Array with Narrow

function takesCount(n Count) returns Count
	return n
end 'takesCount'

function main() returns ExitCode
	var arr = NarrowArray.create(0)
	arr.push(4)
	let list = List from [10, 20]
	let map = [1: 10, 2: 20, 3: 30]
	let set = Set from [5, 6, 7, 8]
	let vec = FixedArray from [1, 2, 3, 4, 5]
	let text = "a😀b"
	print("{takesCount(arr.count())} {takesCount(list.count())} {takesCount(map.count())} {takesCount(set.count())} {takesCount(vec.count())} {takesCount(text.codepoints().count())} {takesCount(text.utf16().count())}\n")
	return 0
end 'main'
```
```stdout
1 2 3 4 5 3 4
```
```exitcode
0
```

<!-- test: a-json-array-length-is-a-count -->
`Json.arrayLength` answers a `Count`, so it goes to a `Count` parameter with no cast.
```maxon
function takesCount(n Count) returns Count
	return n
end 'takesCount'

function main() returns ExitCode
	let doc = try Json.parse("[1, 2, 3]") otherwise return 1
	let length = try doc.arrayLength(doc.root) otherwise return 2
	print("{takesCount(length)}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: error.an-element-index-is-not-a-count -->
A position is an `ElementIndex`, and an `ElementIndex` is not a `Count`.
```maxon
typealias Narrow = int(0 to 1000)

typealias NarrowArray = Array with Narrow

function takesCount(n Count) returns Count
	return n
end 'takesCount'

function main() returns ExitCode
	var arr = NarrowArray.create(0)
	arr.push(4)
	for (position, _) in arr.enumerated() 'eachElement'
		print("{takesCount(position)}\n")
	end 'eachElement'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:14:11: argument type mismatch for 'n': expected 'Count', got 'ElementIndex' — cast the argument with 'as Count'
```

<!-- test: a-codepoint-count-compares-with-an-array-count -->
Two `Count` subtypes compare through their common ancestor with no cast.
```maxon
typealias Narrow = int(0 to 1000)

typealias NarrowArray = Array with Narrow

function main() returns ExitCode
	var arr = NarrowArray.create(0)
	arr.push(4)
	arr.push(9)
	let text = "a😀"
	if text.codepoints().count() == arr.count() 'oneCodepointPerElement'
		print("same\n")
		return 0
	end 'oneCodepointPerElement'
	print("different\n")
	return 1
end 'main'
```
```stdout
same
```
```exitcode
0
```

<!-- test: a-processor-count-compares-with-an-array-count -->
A processor count and an array count are both `Count`s, so they compare with no cast.
```maxon
typealias Narrow = int(0 to 1000)

typealias NarrowArray = Array with Narrow

function main() returns ExitCode
	let arr = NarrowArray.create(0)
	let procs = Scheduler.processorCount()
	if arr.count() < procs and procs > arr.count() 'moreProcessorsThanElements'
		return 7
	end 'moreProcessorsThanElements'
	return 2
end 'main'
```
```exitcode
7
```

<!-- test: an-alias-of-element-index-indexes-an-array -->
An alias that `implements` another is its subtype: a `BlockId` goes wherever an `ElementIndex` is
expected, with no cast.
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

typealias Row = int(0 to 1000)

typealias RowArray = Array with Row

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(4)
	rows.push(9)
	let last = 1 as BlockId
	let r = rows.get(last)
	print("{r}")
	return 0
end 'main'
```
```stdout
9
```

<!-- test: a-subtype-widens-at-a-parameter-transitively -->
`typealias LoopHead = int(0 to u64.max) implements BlockId` is a subtype of `BlockId` and of `ElementIndex` both.
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

typealias LoopHead = int(0 to u64.max) implements BlockId

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function takesIndex(i ElementIndex) returns ElementIndex
	return i
end 'takesIndex'

function main() returns ExitCode
	let h = 3 as LoopHead
	let b = takesBlock(h)
	let i = takesIndex(h)
	print("{b} {i}")
	return 0
end 'main'
```
```stdout
3 3
```

<!-- test: error.a-sibling-subtype-is-refused -->
Two subtypes of one alias do not meet: a `VarId` is not a `BlockId`.
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

typealias VarId = int(0 to u64.max) implements ElementIndex

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function main() returns ExitCode
	let v = 3 as VarId
	let b = takesBlock(v)
	print("{b}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-sibling-subtype-is-refused.maxon:12:10: argument type mismatch for 'b': expected 'BlockId', got 'VarId' — cast the argument with 'as BlockId'
```

<!-- test: error.a-supertype-does-not-narrow-to-its-subtype -->
Widening is one way: a plain `ElementIndex` needs a cast to become a `BlockId`.
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function main() returns ExitCode
	let i = 3 as ElementIndex
	let b = takesBlock(i)
	print("{b}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:10: argument type mismatch for 'b': expected 'BlockId', got 'ElementIndex' — cast the argument with 'as BlockId'
```

<!-- test: a-subtype-with-its-ancestor-is-the-subtype -->
Arithmetic over an alias and its ancestor, in either order, or with an unaliased operand, takes the type of the
place it goes into: `block + offset`, `offset + block` and `block + 1` all reach a `BlockId` parameter.
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function report(block BlockId, offset ElementIndex)
	let a = takesBlock(try block + offset otherwise panic("out of range"))
	let b = takesBlock(try offset + block otherwise panic("out of range"))
	let c = takesBlock(try block + 1 otherwise panic("out of range"))
	print("{a} {b} {c}")
end 'report'

function main() returns ExitCode
	report(3, offset: 4)
	return 0
end 'main'
```
```stdout
7 7 4
```

<!-- test: an-expression-satisfies-any-operands-alias -->
An arithmetic expression goes into any alias place its range allows: `block + varId` passes
to a `BlockId` parameter, to a `VarId` parameter, and to an `ElementIndex` one.
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

typealias VarId = int(0 to u64.max) implements ElementIndex

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function takesVar(v VarId) returns VarId
	return v
end 'takesVar'

function takesIndex(i ElementIndex) returns ElementIndex
	return i
end 'takesIndex'

function main() returns ExitCode
	let block = 3 as BlockId
	let varId = 4 as VarId
	let a = takesBlock(block + varId)
	let b = takesVar(block + varId)
	let c = takesIndex(block + varId)
	let x = block + varId
	let d = takesIndex(x)
	print("{a} {b} {c} {d}")
	return 0
end 'main'
```
```stdout
7 7 7 7
```

<!-- test: a-mixed-expression-is-guarded-as-its-destination -->
`takesBlock(block + varId)` takes the type of its place, `BlockId`, so the sum must stay inside
`BlockId`'s range: two operands that reach 10 each may pass it, which is `E3057`.
```maxon
typealias Small = int(0 to 10)

typealias BlockId = int(0 to 10) implements Small

typealias VarId = int(0 to 10) implements Small

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function main() returns ExitCode
	let block = 8 as BlockId
	let varId = 5 as VarId
	let b = takesBlock(block + varId)
	print("{b}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:15:27: the result of '+' may be above the maximum of BlockId, 10; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-mixed-expression-is-guarded-as-a-struct-literal-field -->
```maxon
typealias Small = int(0 to 10)

typealias BlockId = int(0 to 10) implements Small

typealias VarId = int(0 to 10) implements Small

type Holder
	export var block as BlockId

	static function create(block BlockId, varId VarId) returns Self
		return Self{block: block + varId}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(8, varId: 5)
	print("{h.block}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:12:28: the result of '+' may be above the maximum of BlockId, 10; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
<!-- test: a-mixed-expression-is-guarded-as-an-assigned-field -->
```maxon
typealias Small = int(0 to 10)

typealias BlockId = int(0 to 10) implements Small

typealias VarId = int(0 to 10) implements Small

type Holder
	export var block as BlockId

	static function create() returns Self
		return Self{block: 1}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let block = 8 as BlockId
	let varId = 5 as VarId
	let h = Holder.create()
	h.block = block + varId
	print("{h.block}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:20:18: the result of '+' may be above the maximum of BlockId, 10; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
<!-- test: a-mixed-expression-in-range-is-stored-in-a-field -->
```maxon
typealias Small = int(0 to 10)

typealias BlockId = int(0 to 10) implements Small

typealias VarId = int(0 to 10) implements Small

type Holder
	export var block as BlockId
	export var other as VarId

	static function create(block BlockId, varId VarId) returns Self
		return Self{block: try block + varId otherwise panic("out of range"), other: try block + varId otherwise panic("out of range")}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(3, varId: 4)
	print("{h.block} {h.other}")
	return 0
end 'main'
```
```stdout
7 7
```
<!-- test: a-mixed-expression-is-guarded-as-its-otherwise-merge -->
```maxon
typealias Small = int(0 to 10)

typealias BlockId = int(0 to 10) implements Small

typealias VarId = int(0 to 10) implements Small

enum Miss
	none
end 'Miss'

function find(ok bool) returns BlockId throws Miss
	if not ok 'missing'
		throw Miss.none
	end 'missing'
	return 1
end 'find'

function pick(block BlockId, varId VarId) returns BlockId
	return try find(false) otherwise block + varId
end 'pick'

function main() returns ExitCode
	let r = pick(8, varId: 5)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:20:41: the result of '+' may be above the maximum of BlockId, 10; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
<!-- test: a-mixed-expression-is-guarded-as-its-match-arm-merge -->
```maxon
typealias Small = int(0 to 10)

typealias BlockId = int(0 to 10) implements Small

typealias VarId = int(0 to 10) implements Small

enum Pick
	first
	second
end 'Pick'

function choose(p Pick, block BlockId, varId VarId) returns BlockId
	return match p 'p'
		first gives block
		second gives block + varId
	end 'p'
end 'choose'

function main() returns ExitCode
	let r = choose(Pick.second, block: 8, varId: 5)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:16:22: the result of '+' may be above the maximum of BlockId, 10; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
<!-- test: error.a-mixed-expression-no-operand-of-which-fits-the-field -->
```maxon
typealias Small = int(0 to 10)

typealias BlockId = int(0 to 10) implements Small

typealias VarId = int(0 to 10) implements Small

type Holder
	export var block as BlockId

	static function create(v VarId, w VarId) returns Self
		return Self{block: v + w}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(3, w: 4)
	print("{h.block}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:12:24: the result of '+' may be above the maximum of BlockId, 10; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
<!-- test: an-implements-alias-widens-to-its-parent -->
`typealias FooId = int(0 to 1000) implements ElementIndex` keeps its own range and is a subtype of
`ElementIndex`: it passes to an `ElementIndex` parameter and indexes an Array with no cast.
```maxon
typealias FooId = int(0 to 1000) implements ElementIndex

typealias Row = int(0 to 1000)

typealias RowArray = Array with Row

function takesIndex(i ElementIndex) returns ElementIndex
	return i
end 'takesIndex'

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(4)
	rows.push(9)
	let foo = 1 as FooId
	let i = takesIndex(foo)
	let r = rows.get(foo)
	print("{i} {r}")
	return 0
end 'main'
```
```stdout
1 9
```

<!-- test: an-implements-alias-is-transitive -->
```maxon
typealias FooId = int(0 to 1000) implements ElementIndex

typealias BarId = int(0 to 10) implements FooId

function takesIndex(i ElementIndex) returns ElementIndex
	return i
end 'takesIndex'

function takesFoo(f FooId) returns FooId
	return f
end 'takesFoo'

function main() returns ExitCode
	let bar = 7 as BarId
	print("{takesIndex(bar)} {takesFoo(bar)}")
	return 0
end 'main'
```
```stdout
7 7
```

<!-- test: error.an-implements-range-must-fit-its-parent -->
```maxon
typealias FooId = int(0 to 1000)

typealias WideId = int(0 to 5000) implements FooId

function main() returns ExitCode
	let w = 3 as WideId
	print("{w}")
	return 0
end 'main'
```
```maxoncstderr
error E3178: specs/nominal-typealias/error.an-implements-range-must-fit-its-parent.maxon:4:46: typealias 'WideId' does not fit the alias it implements: its range is not inside the range of 'FooId'
```

<!-- test: error.an-implements-alias-must-share-its-parents-primitive -->
```maxon
typealias FooId = int(0 to 1000)

typealias Ratio = float(0.0 to 1.0) implements FooId

function main() returns ExitCode
	let r = 0.5 as Ratio
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3178: specs/nominal-typealias/error.an-implements-alias-must-share-its-parents-primitive.maxon:4:48: typealias 'Ratio' does not fit the alias it implements: it is a `float` range and 'FooId' is an `int` range
```

<!-- test: a-value-narrowed-into-an-implements-alias-is-guarded -->
```maxon
typealias FooId = int(0 to 1000) implements ElementIndex

function takesFoo(f FooId) returns FooId
	return f
end 'takesFoo'

function main() returns ExitCode
	let i = 4000 as ElementIndex
	let f = takesFoo(i as FooId)
	print("{f}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:10:21: the value may not fit FooId (0 to 1000); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-ternary-over-two-siblings-joins-to-their-parent -->
The arms of a ternary over two subtypes of one alias join to that alias.
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 200) implements Base

function leftOf() returns Left
	return 3
end 'leftOf'

function rightOf() returns Right
	return 7
end 'rightOf'

function pick(flag bool) returns Base
	let a = leftOf() if flag else rightOf()
	return a
end 'pick'

function main() returns ExitCode
	print("{pick(false)}")
	return 0
end 'main'
```
```stdout
7
```

<!-- test: a-match-over-two-siblings-joins-to-their-parent -->
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 200) implements Base

enum Side
	left
	right
end 'Side'

function leftOf() returns Left
	return 3
end 'leftOf'

function rightOf() returns Right
	return 7
end 'rightOf'

function pick(s Side) returns Base
	let a = match s 's'
		left gives leftOf()
		right gives rightOf()
	end 's'
	return a
end 'pick'

function main() returns ExitCode
	print("{pick(Side.right)}")
	return 0
end 'main'
```
```stdout
7
```

<!-- test: error.a-joined-ternary-is-its-parent-not-its-arm -->
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 200) implements Base

function leftOf() returns Left
	return 3
end 'leftOf'

function rightOf() returns Right
	return 7
end 'rightOf'

function takesLeft(l Left) returns Left
	return l
end 'takesLeft'

function main() returns ExitCode
	let a = leftOf() if true else rightOf()
	print("{takesLeft(a)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-joined-ternary-is-its-parent-not-its-arm.maxon:22:10: argument type mismatch for 'l': expected 'Left', got 'Base' — 'Left' does not hold every value of 'Base': cast it with 'as Left', which fails or converts a value outside 'Left', or give it a type that 'Left' holds
```

<!-- test: error.a-ternary-over-unrelated-aliases -->
```maxon
typealias Left = int(0 to 100)

typealias Right = int(0 to 200)

function leftOf() returns Left
	return 3
end 'leftOf'

function rightOf() returns Right
	return 7
end 'rightOf'

function main() returns ExitCode
	let a = leftOf() if true else rightOf()
	print("{a}")
	return 0
end 'main'
```
```maxoncstderr
error E2028: specs/nominal-typealias/error.a-ternary-over-unrelated-aliases.maxon:15:19: ternary expression type mismatch: true branch is 'Left' but false branch is 'Right'
```

<!-- test: a-private-alias-of-one-name-implements-a-parent-per-file -->
Two files each declare an unmarked `Id` implementing a different parent; each file's `Id` widens to its own
parent.
```maxon
// --- file: a/a.maxon
typealias Small = int(0 to 100)

typealias Id = int(0 to 10) implements Small

function takeSmall(s Small) returns ExitCode
	return 3 if s > 50 else 4
end 'takeSmall'

export function checkA() returns ExitCode
	let i = 7 as Id
	return takeSmall(i)
end 'checkA'

// --- file: b/b.maxon
typealias Big = int(0 to 1000)

typealias Id = int(0 to 10) implements Big

function takeBig(b Big) returns ExitCode
	return 5 if b > 5 else 6
end 'takeBig'

export function checkB() returns ExitCode
	let i = 7 as Id
	return takeBig(i)
end 'checkB'

// --- file: main.maxon
function main() returns ExitCode
	return try a.checkA() + b.checkB() otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: an-implements-parent-may-be-qualified -->
```maxon
// --- file: api/base.maxon
export typealias Base = int(0 to 100)

// --- file: main.maxon
typealias Kid = int(0 to 10) implements api.Base

function takeBase(b api.Base) returns api.Base
	return b
end 'takeBase'

function main() returns ExitCode
	let k = 4 as Kid
	print("{takeBase(k)}")
	return 0
end 'main'
```
```stdout
4
```

<!-- test: a-qualified-implements-parent-beside-a-same-named-type-is-the-parameters-alias -->
The parent `stdlib.ElementIndex` shares its name with an author's enum, and the subtype edge is filed under the
identity the parameter type `stdlib.ElementIndex` carries, so a `Kid` is accepted there.
```maxon
// --- file: a/e.maxon
export enum ElementIndex
	below = -5
	above = 7
end 'ElementIndex'

// --- file: main.maxon
typealias Kid = int(0 to 10) implements stdlib.ElementIndex

function take(b stdlib.ElementIndex) returns stdlib.ElementIndex
	return b
end 'take'

function main() returns ExitCode
	let k = 4 as Kid
	print("{take(k)} {a.ElementIndex.above.rawValue}")
	return 0
end 'main'
```
```stdout
4 7
```

<!-- test: a-sum-of-two-subtypes-takes-the-type-of-the-parameter-it-goes-into -->
`v + w` of two `VarId` values is not a `VarId`: it takes the type of the place it goes into, so it reaches a
`BlockId` parameter with no cast, its result checked there.
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

typealias VarId = int(0 to u64.max) implements ElementIndex

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function main() returns ExitCode
	let v = 3 as VarId
	let w = 4 as VarId
	let b = takesBlock(v + w)
	print("{b}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-let-bound-sum-holds-its-whole-range-and-goes-into-an-alias-that-holds-it -->
With no place that expects a type, `block + varId` is an anonymous range, the exact interval of the sum, so
`x` is no alias of its own. `BlockId` holds all of that range, so `x` reaches the `BlockId` parameter.
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

typealias VarId = int(0 to u64.max) implements ElementIndex

function takesBlock(b BlockId) returns BlockId
	return b
end 'takesBlock'

function main() returns ExitCode
	let block = 3 as BlockId
	let varId = 4 as VarId
	let x = block + varId
	let y = takesBlock(x)
	print("{y}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: error.an-alias-of-an-alias-is-refused -->
A subtype is declared with its range and `implements`; `typealias X = Y` naming another alias is not a
typealias form.
```maxon
typealias BlockId = ElementIndex

function main() returns ExitCode
	let b = 3 as BlockId
	print("{b}")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/nominal-typealias/error.an-alias-of-an-alias-is-refused.maxon:2:21: Unsupported: a typealias over 'identifier' (a typealias names `int(low to high)`, `float(low to high)`, `bits(n)`, `function(...)`, a tuple `(A, B)` or a generic instance `Base with …`): write 'ElementIndex' itself where 'BlockId' is used
```

<!-- test: error.an-alias-over-the-same-range-is-still-distinct -->
Only an alias that `implements` another is compatible with it. One spelled over the same range is its own
type.
```maxon
typealias Position = int(0 to u64.max)

typealias Row = int(0 to 1000)

typealias RowArray = Array with Row

function main() returns ExitCode
	var rows = RowArray.create(0)
	rows.push(4)
	let p = 0 as Position
	let r = try rows.get(p) otherwise 0
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.an-alias-over-the-same-range-is-still-distinct.maxon:12:19: argument type mismatch for 'index': expected 'ElementIndex', got 'Position' — cast the argument with 'as ElementIndex'
```

<!-- test: a-narrow-value-converts-at-a-wide-return -->
A `return` is the one door that converts by itself: `return n` from a `returns Wide` function is
`return n as Wide`.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function widen(n Narrow) returns Wide
	return n
end 'widen'

function main() returns ExitCode
	let w = widen(5)
	print("{w}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: error.a-different-struct-returned-where-a-struct-is-declared -->
The line that does not move: only a nominal difference converts. Two structs share one tag and are two
records, and the wrong one handed back would be dropped under the declared type's destructor.
```maxon
typealias Coord = int(0 to 1000)

type Point
	export var x as Coord

	static function create(x Coord) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

type Span
	export var len as Coord

	static function create(len Coord) returns Self
		return Self{len: len}
	end 'create'
end 'Span'

function makeSpan() returns Span
	let p = Point.create(4)
	return p
end 'makeSpan'

function main() returns ExitCode
	let s = makeSpan()
	print("{s.len}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:22:2: Cannot return 'Point' from function declared to return 'Span'
```

<!-- test: error.a-boxed-union-returned-where-a-scalar-is-declared -->
A boxed union and a ranged alias share the `named` tag; the union is a record, not a name over a scalar,
so it is refused at the `return`.
```maxon
typealias Wide = int(0 to u64.max)

union Slot
	held(v Wide)
	empty
end 'Slot'

function unwrap() returns Wide
	let s = Slot.held(5)
	return s
end 'unwrap'

function main() returns ExitCode
	print("{unwrap()}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:2: Cannot return 'Slot' from function declared to return 'Wide'
```

<!-- test: error.rebind-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function main() returns ExitCode
	let n = 5 as Narrow
	var w = 9 as Wide
	w = n
	print("{w}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.rebind-across-aliases.maxon:9:2: cannot assign a value of type 'Narrow' to variable 'w', which holds 'Wide' — cast the value with 'as Wide'
```

<!-- test: error.otherwise-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

enum Fault implements Error
	failed
end 'Fault'

function mayFail() returns Wide throws Fault
	throw Fault.failed
end 'mayFail'

function main() returns ExitCode
	let n = 5 as Narrow
	let v = try mayFail() otherwise n
	print("{v}")
	return 0
end 'main'
```
```maxoncstderr
error E3059: specs/nominal-typealias/error.otherwise-across-aliases.maxon:16:10: type mismatch: 'otherwise type 'Narrow' does not match expected type 'Wide''
```

<!-- test: error.match-arms-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function pick(k Narrow, n Narrow, w Wide) returns Wide
	let r = match k 'm'
		0 gives n
		default gives w
	end 'm'
	return r
end 'pick'

function main() returns ExitCode
	let r = pick(0, n: 5, w: 9)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.match-arms-across-aliases.maxon:7:10: match arms give incompatible types: 'Wide' vs 'Narrow'
```

<!-- test: error.struct-literal-field-store-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

type Holder
	export var w as Wide

	static function create(n Narrow) returns Self
		return Self{w: n}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create(5)
	print("{h.w}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.struct-literal-field-store-across-aliases.maxon:10:15: cannot assign a value of type 'Narrow' to field 'w' of 'Holder', which holds 'Wide' — cast the value with 'as Wide'
```

<!-- test: error.struct-field-assignment-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

type Holder
	export var w as Wide

	static function create() returns Self
		return Self{w: 9}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let n = 5 as Narrow
	var h = Holder.create()
	h.w = n
	print("{h.w}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.struct-field-assignment-across-aliases.maxon:17:4: cannot assign a value of type 'Narrow' to field 'w' of 'Holder', which holds 'Wide' — cast the value with 'as Wide'
```

<!-- test: error.union-payload-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

union Slot
	held(v Wide)
	empty
end 'Slot'

function main() returns ExitCode
	let n = 5 as Narrow
	let s = Slot.held(n)
	match s 'go'
		held(v) then return v as ExitCode
		empty then return 1
	end 'go'
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.union-payload-across-aliases.maxon:13:21: type mismatch: 'expected Wide, got Narrow' — cast the value with 'as Wide'
```

<!-- test: error.array-push-across-aliases -->
An array element is a slot like any other: `push` into an `Array with Wide` takes a `Wide`, and a `Narrow`
is not one.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideArray = Array with Wide

function main() returns ExitCode
	var items = WideArray.create(0)
	let n = 5 as Narrow
	items.push(n)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-push-across-aliases.maxon:11:8: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.array-set-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideArray = Array with Wide

function main() returns ExitCode
	var items = WideArray.create(1)
	let n = 5 as Narrow
	try items.set(0, value: n) otherwise panic("the element exists")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-set-across-aliases.maxon:11:12: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.array-insert-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideArray = Array with Wide

function main() returns ExitCode
	var items = WideArray.create(0)
	let n = 5 as Narrow
	items.insert(0, value: n)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-insert-across-aliases.maxon:11:8: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.array-literal-element-across-aliases -->
`WideArray from [n]` stores `n` into a `Wide` slot, so it is refused as `push` is.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideArray = Array with Wide

function main() returns ExitCode
	let n = 5 as Narrow
	let items = WideArray from [n]
	return items.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-literal-element-across-aliases.maxon:10:30: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.array-later-literal-element-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideArray = Array with Wide

function main() returns ExitCode
	let n = 5 as Narrow
	let items = WideArray from [1, n]
	return items.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-later-literal-element-across-aliases.maxon:10:33: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.array-grow-filled-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideArray = Array with Wide

function main() returns ExitCode
	var items = WideArray.create(0)
	let n = 5 as Narrow
	items.growFilled(2, value: n)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-grow-filled-across-aliases.maxon:11:8: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.array-refill-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideArray = Array with Wide

function main() returns ExitCode
	var items = WideArray.create(0)
	let n = 5 as Narrow
	items.refill(2, value: n)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-refill-across-aliases.maxon:11:8: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.fixed-array-set-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideVec = FixedArray with 2 Wide

function main() returns ExitCode
	var v = WideVec.create()
	let n = 5 as Narrow
	v.set(0, value: n)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.fixed-array-set-across-aliases.maxon:11:4: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.map-key-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideMap = Map with (Wide, Wide)

function main() returns ExitCode
	var m = WideMap.create()
	let n = 5 as Narrow
	try m.insert(n, value: 1) otherwise panic("the key is new")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.map-key-across-aliases.maxon:11:8: argument type mismatch for 'key': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.map-value-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideMap = Map with (Wide, Wide)

function main() returns ExitCode
	var m = WideMap.create()
	let n = 5 as Narrow
	try m.insert(1, value: n) otherwise panic("the key is new")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.map-value-across-aliases.maxon:11:8: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.set-element-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideSet = Set with Wide

function main() returns ExitCode
	var s = WideSet.create()
	let n = 5 as Narrow
	s.insert(n)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.set-element-across-aliases.maxon:11:4: argument type mismatch for 'element': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.list-append-across-aliases -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideList = List with Wide

function main() returns ExitCode
	var l = WideList.create()
	let n = 5 as Narrow
	l.append(n)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.list-append-across-aliases.maxon:11:4: argument type mismatch for 'value': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.array-push-across-float-aliases -->
```maxon
typealias Real = float(f64.min to f64.max)

typealias Ratio = float(0.0 to 1.0)

typealias Reals = Array with Real

function main() returns ExitCode
	var items = Reals.create(0)
	let r = 0.5 as Ratio
	items.push(r)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-push-across-float-aliases.maxon:11:8: argument type mismatch for 'value': expected 'Real', got 'Ratio'
```

<!-- test: error.array-literal-element-across-float-aliases -->
```maxon
typealias Real = float(f64.min to f64.max)

typealias Ratio = float(0.0 to 1.0)

typealias Reals = Array with Real

function main() returns ExitCode
	let r = 0.5 as Ratio
	let items = Reals from [r]
	return items.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.array-literal-element-across-float-aliases.maxon:10:26: argument type mismatch for 'value': expected 'Real', got 'Ratio'
```

<!-- test: an-array-element-takes-its-own-alias-an-int-and-a-cast -->
A slot named `Wide` is entered by a `Wide` value, a plain `int` and an `as Wide` cast, at `push`, `insert`
and a `from [..]` literal alike.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias WideArray = Array with Wide

function narrowed() returns Narrow
	return 5
end 'narrowed'

function main() returns ExitCode
	var items = WideArray.create(0)
	let same = 3 as Wide
	let plain = 4
	let n = narrowed()
	items.push(1)
	items.push(same)
	items.push(plain)
	items.push(plain as Wide)
	items.push(n as Wide)
	items.insert(0, value: n as Wide)
	let literal = WideArray from [2, same, plain, n as Wide]
	print("{items.count()} {literal.count()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 4
```

<!-- test: error.type-argument-fed-a-different-alias -->
A generic instance's type argument is a slot like any other: `Box with Integer` takes an `Integer`, and a
`Narrow` is not one.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Narrow = int(0 to 16)

type Box uses T
	export var item as T

	static function create(v T) returns Self where T implements Copyable
		return Self{item: v.clone()}
	end 'create'
end 'Box'

typealias IntBox = Box with Integer

function main() returns ExitCode
	let n = 5 as Narrow
	let b = IntBox.create(n)
	print("{b.item}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.type-argument-fed-a-different-alias.maxon:18:17: argument type mismatch for 'v': expected 'Integer', got 'Narrow' — cast the argument with 'as Integer'
```

<!-- test: error.a-user-struct-named-parsedint-is-still-a-record -->
`stdlib/Builtins.maxon` declares its full-range alias as `FullRangeInt`, so the user `type ParsedInt` is the
only declaration of its name. The struct's identity is the bare name, so it does not decay: an `int` at a
`Box with ParsedInt`'s `T` is refused rather than stored in the box and freed as a record.
```maxon
type ParsedInt
	export var s as String

	static function make(t String) returns Self
		return Self{s: t.clone()}
	end 'make'
end 'ParsedInt'

type Box uses T
	export var value as T

	static function create(v T) returns Self where T implements Copyable
		return Self{value: v.clone()}
	end 'create'
end 'Box'

typealias PBox = Box with ParsedInt

function main() returns ExitCode
	let bad = PBox.create(5)
	print("{bad.value.s}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:21:17: argument type mismatch for 'v': expected 'ParsedInt', got 'int'
```

<!-- test: error.two-names-over-one-range-are-two-types -->
The name is the type. Same base, same bounds, different name: refused.
```maxon
typealias Small = int(0 to 100)

typealias AlsoSmall = int(0 to 100)

function takesSmall(s Small) returns Small
	return s
end 'takesSmall'

function main() returns ExitCode
	let a = 42 as AlsoSmall
	let r = takesSmall(a)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.two-names-over-one-range-are-two-types.maxon:12:10: argument type mismatch for 's': expected 'Small', got 'AlsoSmall' — cast the argument with 'as Small'
```

<!-- test: main-returns-an-alias-typed-value -->
`ExitCode` is an alias like any other, and `main`'s `return` converts to it like any other `return`.
```maxon
typealias Score = int(0 to 100)

function main() returns ExitCode
	let s = 7 as Score
	return s
end 'main'
```
```exitcode
7
```

<!-- test: error.interface-method-implemented-over-a-different-alias -->
A conformance compares the alias each side declares, so an interface method over `Integer` is not implemented by a
method over `Int`, even though the two ranges are identical.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Int = int(i64.min to i64.max)

interface Sink
	function process(v Integer) returns Integer
end 'Sink'

type Adder implements Sink
	let base as Integer

	function process(v Int) returns Integer
		print("{v}")
		return base
	end 'process'

	static function create() returns Self
		return Self{base: 40}
	end 'create'
end 'Adder'

function main() returns ExitCode
	let a = Adder.create()
	print("{a.process(2)}")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/nominal-typealias/error.interface-method-implemented-over-a-different-alias.maxon:10:6: Partial interface implementation: type 'Adder' has 1 method(s) with wrong signature:
  - process(v Int) returns Integer (expected process(v Integer) returns Integer)
```

### Operators — two names never meet without a cast

<!-- test: error.mixed-alias-addition -->
```maxon
typealias Age = int(0 to 150)

typealias Year = int(0 to 3000)

function main() returns ExitCode
	let a = 30 as Age
	let y = 1990 as Year
	let s = a + y
	print("{s}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.mixed-alias-addition.maxon:9:12: operator '+' requires both operands to be the same type: 'Age' and 'Year' are different typealiases — cast one side with 'as'
```

<!-- test: error.mixed-alias-comparison -->
```maxon
typealias Age = int(0 to 150)

typealias Year = int(0 to 3000)

function main() returns ExitCode
	let a = 30 as Age
	let y = 1990 as Year
	let lt = a < y
	print("{lt}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.mixed-alias-comparison.maxon:9:13: operator '<' requires both operands to be the same type: 'Age' and 'Year' are different typealiases — cast one side with 'as'
```

<!-- test: error.mixed-alias-min -->
`min` and `max` are binary operators spelled as builtins, and they obey the same rule under their own name.
```maxon
typealias Age = int(0 to 150)

typealias Year = int(0 to 3000)

function main() returns ExitCode
	let a = 30 as Age
	let y = 1990 as Year
	let m = min(a, y)
	print("{m}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.mixed-alias-min.maxon:9:10: operator 'min' requires both operands to be the same type: 'Age' and 'Year' are different typealiases — cast one side with 'as'
```

<!-- test: error.file-scope-mixed-alias-addition -->
A file-scope initializer folds its operators under the rule a body applies, so two constants of different aliases meet only through a cast.
```maxon
typealias Small = int(0 to 100)

typealias Tally = int(0 to 100)

let a = 5 as Small

let b = 5 as Tally

let t = a + b

function main() returns ExitCode
	return t as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.file-scope-mixed-alias-addition.maxon:10:11: operator '+' requires both operands to be the same type: 'Small' and 'Tally' are different typealiases — cast one side with 'as'
```

<!-- test: error.file-scope-mixed-alias-comparison -->
```maxon
typealias Small = int(0 to 100)

typealias Tally = int(0 to 100)

let a = 5 as Small

let b = 5 as Tally

let lt = a < b

function main() returns ExitCode
	return 3 if lt else 4
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.file-scope-mixed-alias-comparison.maxon:10:12: operator '<' requires both operands to be the same type: 'Small' and 'Tally' are different typealiases — cast one side with 'as'
```

<!-- test: error.a-file-scope-sum-carries-its-alias -->
A file-scope `a + a` over `Small` is a `Small`, as a `var` bound to arithmetic is, so the constant it binds is refused at a `Tally` parameter.
```maxon
typealias Small = int(0 to 100)

typealias Tally = int(0 to 100)

let a = 5 as Small

let s = a + a

function f(t Tally) returns ExitCode
	return t as ExitCode
end 'f'

function main() returns ExitCode
	let r = f(s)
	return r
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-file-scope-sum-carries-its-alias.maxon:15:10: argument type mismatch for 't': expected 'Tally', got 'Small' — cast the argument with 'as Tally'
```

<!-- test: arithmetic-over-an-alias-takes-the-type-of-the-parameter-it-goes-into -->
`a + a2` over `Age` has no alias of its own: it takes the type of the `Year` parameter it goes into, where `a`
alone would be refused, and the sum is checked there.
```maxon
typealias Age = int(0 to 150)

typealias Year = int(0 to 3000)

function takesYear(y Year) returns Year
	return y
end 'takesYear'

function main() returns ExitCode
	let a = 30 as Age
	let a2 = 12 as Age
	let r = takesYear(a + a2)
	print("{r}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: an-adopted-literal-operand-takes-the-type-of-the-parameter-it-goes-into -->
`a + 1` is no alias either: the sum takes the type of the `Year` parameter it goes into.
```maxon
typealias Age = int(0 to 150)

typealias Year = int(0 to 3000)

function takesYear(y Year) returns Year
	return y
end 'takesYear'

function main() returns ExitCode
	let a = 30 as Age
	let r = takesYear(a + 1)
	print("{r}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
31
```

<!-- test: error.a-shift-adopts-only-its-left-operand -->
A shift's right operand is a bit count, not a value of the result's type: `n shl w` is a `Narrow`
whatever `w` is, and no agreement between the two is asked. So it is refused at a `Wide` parameter.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function takesWide(w Wide) returns Wide
	return w
end 'takesWide'

function main() returns ExitCode
	let n = 3 as Narrow
	let w = 2 as Wide
	let r = takesWide(n shl w)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-shift-adopts-only-its-left-operand.maxon:13:10: argument type mismatch for 'w': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

<!-- test: error.negation-takes-the-type-of-the-place-it-goes-into -->
`-d` over a signed alias has no alias of its own: it takes the type of the `Wide` parameter it goes into, and a
negative result is outside `Wide`.
```maxon
typealias Delta = int(-100 to 100)

typealias Wide = int(0 to u64.max)

function takesWide(w Wide) returns Wide
	return w
end 'takesWide'

function main() returns ExitCode
	let d = 5 as Delta
	let r = takesWide(-d)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:12:20: the result of '-' may be below the minimum of Wide, 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.a-loop-variable-carries-the-element-alias -->
`for x in col` over an `Array with Narrow` binds a `Narrow`.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

typealias NarrowCol = Array with Narrow

function takesWide(w Wide) returns Wide
	return w
end 'takesWide'

function main() returns ExitCode
	var col = NarrowCol.create(0)
	col.push(4)
	var acc = 0 as Wide
	for x in col 'each'
		acc = acc + takesWide(x)
	end 'each'
	print("{acc}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-loop-variable-carries-the-element-alias.maxon:17:15: argument type mismatch for 'w': expected 'Wide', got 'Narrow' — cast the argument with 'as Wide'
```

### Arithmetic keeps the alias that its operands share

<!-- test: a-var-over-two-siblings-is-their-parent -->
A `var` bound to arithmetic over two subtypes of one alias is that alias, whose range holds a sum that neither
subtype does, and takes any value of it.
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 100) implements Base

function total(a Left, b Right) returns Base
	var v = a + b
	print("{v} ")
	v = 500
	return v
end 'total'

function main() returns ExitCode
	print("{total(60, b: 70)}")
	return 0
end 'main'
```
```stdout
130 500
```

<!-- test: error.a-var-over-two-siblings-is-not-its-first-operands-alias -->
The first operand's alias holds the whole range here, and the `var` is the parent all the same.
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 100) implements Base

function takesLeft(l Left) returns Left
	return l
end 'takesLeft'

function main() returns ExitCode
	let a = 60 as Left
	let b = 70 as Right
	var v = (a mod 10) + (b mod 10)
	print("{takesLeft(v)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-var-over-two-siblings-is-not-its-first-operands-alias.maxon:16:10: argument type mismatch for 'l': expected 'Left', got 'Base' — 'Left' does not hold every value of 'Base': cast it with 'as Left', which fails or converts a value outside 'Left', or give it a type that 'Left' holds
```

<!-- test: a-var-of-a-mod-over-two-siblings-is-their-parent -->
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 100) implements Base

function wrapped(a Left, b Right) returns Base
	var v = b mod (a + 1)
	print("{v} ")
	v = 900
	return v
end 'wrapped'

function main() returns ExitCode
	print("{wrapped(6, b: 40)}")
	return 0
end 'main'
```
```stdout
5 900
```

<!-- test: a-var-takes-the-nearest-ancestor-its-operands-share -->
`leaf + other` share `Mid`, and `side` shares only `Root` with them: as an operand of its own, or through the
`let` that holds the sum.
```maxon
typealias Root = int(0 to 1000)

typealias Mid = int(0 to 500) implements Root

typealias Leaf = int(0 to 100) implements Mid

typealias Other = int(0 to 100) implements Mid

typealias Side = int(0 to 100) implements Root

function takesMid(n Mid) returns Mid
	return n
end 'takesMid'

function takesRoot(n Root) returns Root
	return n
end 'takesRoot'

function report(leaf Leaf, other Other, side Side)
	var near = leaf + other
	print("{takesMid(near)} ")
	near = 400
	var far = leaf + other + side
	print("{takesMid(near)} {takesRoot(far)} ")
	far = 900
	let sum = leaf + other
	var held = sum + side
	print("{takesRoot(far)} {takesRoot(held)} ")
	held = 800
	print("{takesRoot(held)}")
end 'report'

function main() returns ExitCode
	report(60, other: 70, side: 80)
	return 0
end 'main'
```
```stdout
130 400 210 900 210 800
```

<!-- test: error.a-var-is-the-nearest-ancestor-its-operands-share -->
```maxon
typealias Root = int(0 to 1000)

typealias Mid = int(0 to 500) implements Root

typealias Leaf = int(0 to 100) implements Mid

typealias Other = int(0 to 100) implements Mid

function takesLeaf(n Leaf) returns Leaf
	return n
end 'takesLeaf'

function main() returns ExitCode
	let leaf = 6 as Leaf
	let other = 7 as Other
	var v = leaf + other
	print("{takesLeaf(v)}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-var-is-the-nearest-ancestor-its-operands-share.maxon:18:10: argument type mismatch for 'n': expected 'Leaf', got 'Mid' — 'Leaf' does not hold every value of 'Mid': cast it with 'as Leaf', which fails or converts a value outside 'Leaf', or give it a type that 'Leaf' holds
```

<!-- test: error.a-var-over-operands-that-share-no-alias-starts-from-a-bare-range -->
Each operator here meets an operand of no alias, so none is refused for the two names, and the `var` has
neither.
```maxon
typealias Small = int(0 to 1000)

typealias Tally = int(0 to 5)

function count(a Small, m Tally)
	var v = (a mod 10) + 1 + m
	print("{v}")
end 'count'

function main() returns ExitCode
	count(30, m: 2)
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/nominal-typealias/error.a-var-over-operands-that-share-no-alias-starts-from-a-bare-range.maxon:7:10: A var cannot start from a number of 'int(1 to 15)', a range that no alias names: write 'var name = expr as Type'.
```

<!-- test: error.a-var-over-a-let-whose-operands-share-no-alias-starts-from-a-bare-range -->
A `let` that holds arithmetic gives a `var` the aliases of its operands.
```maxon
typealias Small = int(0 to 1000)

typealias Tally = int(0 to 5)

function count(a Small, m Tally)
	let sum = (a mod 10) + m
	var w = sum + 1
	print("{w}")
end 'count'

function main() returns ExitCode
	count(30, m: 2)
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/nominal-typealias/error.a-var-over-a-let-whose-operands-share-no-alias-starts-from-a-bare-range.maxon:8:10: A var cannot start from a number of 'int(1 to 15)', a range that no alias names: write 'var name = expr as Type'.
```

<!-- test: a-closure-over-two-siblings-gives-their-parent -->
A closure that names no result gives the alias its operands share, and is checked against that: a sum, and a
`try` whose fallback only the parent holds.
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 100) implements Base

function takesBase(n Base) returns Base
	return n
end 'takesBase'

function main() returns ExitCode
	let add = function(a Left, b Right) gives a + b
	let scaled = function(a Left, b Right) gives try a * b otherwise 999
	print("{takesBase(add(60, b: 70))} {takesBase(scaled(60, b: 70))}")
	return 0
end 'main'
```
```stdout
130 999
```

<!-- test: error.a-try-in-a-closure-that-the-parent-cannot-fail -->
`Left` does not hold every sum of the two, and `Base` does: the closure's `try` handles a failure that never
happens.
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 100) implements Base

function main() returns ExitCode
	let add = function(a Left, b Right) gives try a + b otherwise 0
	print("{add(60, b: 70)}")
	return 0
end 'main'
```
```maxoncstderr
error E3944: specs/nominal-typealias/error.a-try-in-a-closure-that-the-parent-cannot-fail.maxon:9:44: 'a + b' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.a-closure-over-two-siblings-does-not-give-its-first-operands-alias -->
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 100) implements Base

function takesLeft(l Left) returns Left
	return l
end 'takesLeft'

function main() returns ExitCode
	let add = function(a Left, b Right) gives (a mod 10) + (b mod 10)
	print("{takesLeft(add(60, b: 70))}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-closure-over-two-siblings-does-not-give-its-first-operands-alias.maxon:14:10: argument type mismatch for 'l': expected 'Left', got 'Base' — 'Left' does not hold every value of 'Base': cast it with 'as Left', which fails or converts a value outside 'Left', or give it a type that 'Left' holds
```

<!-- test: a-closure-over-a-conditional-of-sums-gives-their-parent -->
The two branches of a conditional are operands of the closure's result alike.
```maxon
typealias Base = int(0 to 1000)

typealias Left = int(0 to 100) implements Base

typealias Right = int(0 to 100) implements Base

function takesBase(n Base) returns Base
	return n
end 'takesBase'

function main() returns ExitCode
	let apart = function(a Left, b Right, up bool) gives (a + 1) if up else (b + 1)
	let above = function(a Left, b Right, up bool) gives (a + b) if up else (a + a)
	print("{takesBase(apart(60, b: 70, up: false))} {takesBase(above(60, b: 70, up: true))}")
	return 0
end 'main'
```
```stdout
71 130
```

<!-- test: error.a-closure-over-operands-that-share-no-alias-gives-none -->
The closure's result is a bare number, which no alias takes without a cast.
```maxon
typealias Small = int(0 to 1000)

typealias Tally = int(0 to 5)

function takesSmall(n Small) returns Small
	return n
end 'takesSmall'

function main() returns ExitCode
	let count = function(a Small, m Tally) gives (a mod 10) + 1 + m
	print("{takesSmall(count(30, m: 2))}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-closure-over-operands-that-share-no-alias-gives-none.maxon:12:10: Value -9223372036854775808 is outside the range of 'Small' (int(0 to 1000)) — 'Small' does not hold every value of 'int(-9223372036854775808 to 9223372036854775807)': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: a-shift-count-takes-no-alias-from-the-shifted-value -->
A shift is of its left operand's alias, so a count of an unrelated alias takes nothing from a `var`.
```maxon
typealias Small = int(0 to 1000)

typealias Tally = int(0 to 3)

function shifted(a Small, m Tally) returns Small
	var v = (a mod 3) shl m
	print("{v} ")
	v = 900
	return v
end 'shifted'

function main() returns ExitCode
	print("{shifted(5, m: 2)}")
	return 0
end 'main'
```
```stdout
8 900
```

### What still flows — the legal side of every door above

<!-- test: same-alias-arithmetic-keeps-the-alias -->
```maxon
typealias Age = int(0 to 150)

function takesAge(a Age) returns Age
	return a
end 'takesAge'

function main() returns ExitCode
	let a = 30 as Age
	let a2 = 12 as Age
	let sum = takesAge(a + a2)
	let diff = takesAge(a - a2)
	let older = a2 < a
	print("{sum} {diff} {older}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42 18 true
```

<!-- test: an-unnamed-operand-adopts-the-named-one -->
A literal, a counted-loop counter and a plain `let` constant are all unnamed, and each sums with an `Age` on either
side of the operator, the sum going into an `Age` place.
```maxon
typealias Age = int(0 to 150)

function takesAge(a Age) returns Age
	return a
end 'takesAge'

function main() returns ExitCode
	let a = 30 as Age
	let bare = 11
	var acc = 0 as Age
	for i in 0 upto 3 'count'
		acc = try acc + takesAge(a + i) otherwise panic("out of range")
	end 'count'
	let viaLiteral = takesAge(a + 1)
	let literalFirst = takesAge(2 + a)
	let viaBare = takesAge(a + bare)
	print("{acc} {viaLiteral} {literalFirst} {viaBare}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
93 31 32 41
```

<!-- test: file-scope-constants-of-one-alias-meet-without-a-cast -->
At file scope a constant of an alias folds with another of the same alias, and with a literal on either side.
```maxon
typealias Small = int(0 to 100)

let a = 5 as Small

let c = 7 as Small

let sum = a + a

let up = a + 1

let literalFirst = 2 + a

let ordered = a < c

function main() returns ExitCode
	print("{sum} {up} {literalFirst} {ordered}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10 6 7 true
```

<!-- test: file-scope-constants-of-sibling-aliases-meet-through-their-ancestor -->
Two file-scope constants whose aliases share an ancestor under `implements` fold with no cast, as the same pair does in a body.
```maxon
typealias BlockId = int(0 to u64.max) implements ElementIndex

typealias VarId = int(0 to u64.max) implements ElementIndex

let block = 3 as BlockId

let varId = 4 as VarId

let sum = block + varId

let before = block < varId

function main() returns ExitCode
	print("{sum} {before}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 true
```

<!-- test: a-literal-decays-at-every-door -->
Argument, `return`, struct-literal field, rebind, `otherwise` and both `match` arms: a literal has no
alias and fits each.
```maxon
typealias Wide = int(0 to u64.max)

enum Fault implements Error
	failed
end 'Fault'

type Holder
	export var w as Wide

	static function create() returns Self
		return Self{w: 1}
	end 'create'
end 'Holder'

function takesWide(w Wide) returns Wide
	return w
end 'takesWide'

function mayFail() returns Wide throws Fault
	throw Fault.failed
end 'mayFail'

function pick(k Wide) returns Wide
	return match k 'm'
		0 gives 8
		default gives 16
	end 'm'
end 'pick'

function main() returns ExitCode
	let h = Holder.create()
	var w = takesWide(2)
	w = 32
	let fallback = try mayFail() otherwise 64
	let total = try h.w + w + fallback + pick(0) + pick(1) otherwise panic("out of range")
	print("{total}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
121
```

<!-- test: error.a-named-value-is-refused-by-the-vars-own-alias -->
Every `var` names its alias, so no binding is an unnamed slot a named value can decay into: an `Age`
stored into a `Year` var is refused at the store, as it is at a `Year` parameter.
```maxon
typealias Age = int(0 to 150)

typealias Year = int(0 to 3000)

function takesYear(y Year) returns Year
	return y
end 'takesYear'

function main() returns ExitCode
	let a = 30 as Age
	var acc = 0 as Year
	acc = a
	let y = takesYear(acc)
	print("{acc} {y}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.a-named-value-is-refused-by-the-vars-own-alias.maxon:13:2: cannot assign a value of type 'Age' to variable 'acc', which holds 'Year' — cast the value with 'as Year'
```

<!-- test: a-payload-free-enum-decays-into-an-alias-slot -->
```maxon
typealias Narrow = int(0 to 16)

enum Level
	low = 3
	high = 9
end 'Level'

function takesNarrow(n Narrow) returns Narrow
	return n
end 'takesNarrow'

function main() returns ExitCode
	let n = takesNarrow(Level.high)
	print("{n}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9
```

<!-- test: a-shift-adopts-its-left-operand -->
The legal twin of `error.a-shift-adopts-only-its-left-operand`: the same `n shl w` is accepted where a
`Narrow` is expected.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function takesNarrow(n Narrow) returns Narrow
	return n
end 'takesNarrow'

function main() returns ExitCode
	let n = 3 as Narrow
	let w = 2 as Wide
	let r = takesNarrow(n shl w)
	print("{r}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
12
```

<!-- test: negating-a-converted-unsigned-value-keeps-the-signed-alias -->
`-d` over the signed `Delta` is a `Delta`; `-c` over the unsigned `Count` is refused, so the value is converted
first and the negation of `c as Delta` is a `Delta` too.
```maxon
typealias Delta = int(-100 to 100)

typealias Count = int(0 to u64.max)

function takesDelta(d Delta) returns Delta
	return d
end 'takesDelta'

function seven() returns Count
	return 7
end 'seven'

function main() returns ExitCode
	let d = 5 as Delta
	let c = seven()
	print("{takesDelta(-d)} {takesDelta(try -(c as Delta) otherwise panic("out of range"))}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-5 -7
```

<!-- test: error.same-name-and-range-across-three-files-is-three-types -->
Declarations of `MyInt = int(0 to 1000)` in different files are different types however many there are.
`alpha/` and `beta/` each export one and name their own through their directory, because each sees the
other's export too; `main.maxon` declares none, since a third of its own would leave its bare `MyInt`
ambiguous. `alpha.doubleIt`'s result does not pass to `beta.tripleIt`: the crossing is refused.
```maxon
// --- file: alpha/a.maxon
export typealias MyInt = int(0 to 1000)

export function doubleIt(x alpha.MyInt) returns alpha.MyInt
	return try x + x otherwise panic("out of range")
end 'doubleIt'

// --- file: beta/b.maxon
export typealias MyInt = int(0 to 1000)

export function tripleIt(x beta.MyInt) returns beta.MyInt
	return try x + x + x otherwise panic("out of range")
end 'tripleIt'

// --- file: main.maxon
function main() returns ExitCode
	print("{beta.tripleIt(alpha.doubleIt(4))}")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/nominal-typealias/error.same-name-and-range-across-three-files-is-three-types.maxon:18:15: argument type mismatch for 'x': expected 'beta.MyInt', got 'alpha.MyInt'
```

### `as` — the one door, both ways, and what it costs

<!-- test: as-crosses-both-ways -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function takesWide(w Wide) returns Wide
	return w
end 'takesWide'

function takesNarrow(n Narrow) returns Narrow
	return n
end 'takesNarrow'

function seed() returns Narrow
	return 5
end 'seed'

function main() returns ExitCode
	let n = seed()
	let w = n as Wide
	let back = w as Narrow
	print("{takesWide(w)} {takesNarrow(back)}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 5
```

<!-- test: a-widening-cast-emits-no-guard -->
`Narrow` provably fits `Wide`, so `n as Wide` is a retag and nothing else. `widen` is inlined, so the
emitted code holds ONE body and exactly ONE range cascade — the narrowing at `main`'s `as ExitCode`,
on a lane where `ExitCode` is narrower than `Wide`. The widening cast contributes none, which is what a
second cascade would betray.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function widen(n Narrow) returns Wide
	return n as Wide
end 'widen'

function main() returns ExitCode
	return try widen(9) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: a-narrowing-cast-keeps-its-guard -->
A narrowing cast is written under `try`, and its range check fails into the `otherwise`: 360 is outside
`Narrow`.
```maxon
typealias Wide = int(0 to 1000)

typealias Narrow = int(0 to 16)

function widen(n Narrow) returns Wide
	return n as Wide
end 'widen'

function main() returns ExitCode
	let w = widen(9) * 40
	let n = try w as Narrow otherwise panic("does not fit")
	print("{n}")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-narrowing-cast-keeps-its-guard.test:12: does not fit
Stack trace:
  in export::main
```

<!-- test: an-arithmetic-result-is-unproven-and-still-guarded -->
`a + a2` takes the type of the `Score` parameter it goes into, and nothing proves the sum inside it: it may
reach 210, so the range check is refused at the operation.
```maxon
typealias Score = int(0 to 100)

function takesScore(s Score) returns Score
	return s
end 'takesScore'

function main() returns ExitCode
	let a = 60 as Score
	let a2 = a + 10
	let r = takesScore(a + a2)
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:11:23: the result of '+' may be above the maximum of Score, 100; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: an-array-literal-of-sums-holds-each-sum-whole -->
`[s + 1, s + 2]` is an array of the range its elements compute, not an `Array with Small`: the elements 256 and 257 are
held whole, where a byte would store them as 0 and 1.
```maxon
typealias Small = int(0 to 255)

function main() returns ExitCode
	let s = 255 as Small
	let xs = [s + 1, s + 2]
	let first = try xs.get(0) otherwise 99
	let second = try xs.get(1) otherwise 99
	print("{first} {second}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
256 257
```

<!-- test: a-widening-return-emits-no-guard -->
`Narrow` provably fits `Wide`, so the implicit conversion at `widen`'s `return` is a retag and nothing
else — the emitted code shows no range cascade in `widen`, exactly as `a-widening-cast-emits-no-guard` shows for
the written cast.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function widen(n Narrow) returns Wide
	return n
end 'widen'

function main() returns ExitCode
	return try widen(9) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: a-narrowing-return-keeps-its-guard -->
`return w` from a `returns Narrow` function converts `w` as `w as Narrow` does where the range analysis proves it
fits, and nothing proves a `Wide` inside `Narrow`, so the `return` is refused as `E3057`.
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function shrink(w Wide) returns Narrow
	return w
end 'shrink'

function main() returns ExitCode
	let n = shrink(360)
	print("{n}")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:7:9: the value may not fit Narrow (0 to 16); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: an-int-alias-converts-at-a-float-alias-return -->
The tag check licenses an int-to-float widening and `as` performs it, so a `return` performs it too.
```maxon
typealias Tally = int(0 to 100)

typealias Ratio = float(0.0 to 1000.0)

function toRatio(t Tally) returns Ratio
	return t
end 'toRatio'

function main() returns ExitCode
	print("{toRatio(7) / 2.0}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3.5
```

<!-- test: as-exitcode-is-legal-and-guard-free-where-it-fits -->
A `Byte` fits `ExitCode` on every target, so the cast `main` owes emits no guard.
```maxon
typealias Byte = int(0 to u8.max)

function seed() returns Byte
	return 7
end 'seed'

function main() returns ExitCode
	let b = seed()
	return b as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: error.an-implements-parent-another-file-keeps-private-is-refused -->
An unmarked parent is nameable from its own directory and its subdirectories alone, so an `implements` clause in
another directory naming it is refused at the parent's name, exactly as a cast to it is.
```maxon
// --- file: base/base.maxon
typealias Base = int(0 to 100)

export function widest() returns ExitCode
	let b = 9 as Base
	return b
end 'widest'

// --- file: main.maxon
typealias Kid = int(0 to 10) implements Base

function main() returns ExitCode
	let k = 4 as Kid
	print("{k}")
	return base.widest()
end 'main'
```
```maxoncstderr
error E3008: specs/nominal-typealias/error.an-implements-parent-another-file-keeps-private-is-refused.maxon:11:41: 'Base' is not exported from module base: mark it 'export' to use it from the project root
```

<!-- test: error.a-bare-implements-parent-two-modules-declare-names-both -->
Two modules declare `Base`, and another module's names are written with their module: a bare `implements Base`
from a third file is refused, naming both spellings.
```maxon
// --- file: api/base.maxon
export typealias Base = int(0 to 100)

// --- file: legacy/base.maxon
export typealias Base = int(0 to 200)

// --- file: main.maxon
typealias Kid = int(0 to 10) implements Base

function main() returns ExitCode
	let k = 4 as Kid
	return k
end 'main'
```
```maxoncstderr
error E3011: <fragment>:9:41: Unknown type 'Base': a declaration of another module is named with its module, as 'api.Base' or 'legacy.Base'
```

<!-- test: error.a-qualified-implements-parent-the-reader-cannot-see-is-refused -->
A qualified parent is held to the declaration's tier like every other qualified type name: an unmarked alias is
not nameable from outside its module.
```maxon
// --- file: feature/types.maxon
typealias Base = int(0 to 100)

// --- file: other/main.maxon
typealias Kid = int(0 to 10) implements feature.Base

function main() returns ExitCode
	let k = 4 as Kid
	return k
end 'main'
```
```maxoncstderr
error E3008: other/<fragment>:6:41: 'Base' is not exported from module feature: mark it 'export' to use it from module other
```
