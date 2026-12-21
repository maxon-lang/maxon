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
guard; a narrowing cast keeps its runtime range check. E3010 fires when the cast names the value's OWN
alias, and when a numeric literal is cast to exactly the type its destination already declares (an
argument's parameter, a `return`'s result, a struct-literal or stored field).

**A `return` carries the cast.** `return x` from a function declared `returns T` is `return x as T`: the
one door with an implicit conversion, and it performs exactly what the written cast would. A widening
return emits no guard, a narrowing return keeps its runtime guard, and `main` may return an alias-typed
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
subtype's range must fit its parent's over the same primitive and signedness (E3178), a chain that comes
back to itself is E3091, and a parent that is not a ranged typealias is E2003.

**Arithmetic.** `a + a2` over one alias yields that alias. `a + 1` yields it too — an UNNAMED operand
adopts the named one, and so does an ancestor: `block + offset` over a `BlockId` and an `ElementIndex` is a
`BlockId`. `block + varId` over two subtypes of one parent is a MIXED expression: it lands in a destination
any operand's alias satisfies (a parameter, a field, a merge), computed into a range-checked temporary of
the destination's type, and elsewhere it is the nearest alias both implement — which is what a diagnostic
names. Two aliases with no common ancestor are an error; the same rule governs comparisons,
`min`/`max` and unary minus. The `match` and ternary arms of two subtypes join to their nearest common
ancestor the same way. A shift adopts its LEFT operand only, so `n shl w` is `n`'s type whatever
`w` is. Negation, complement, `or` and `xor` adopt an alias's identity only where the alias is closed under
the operator: a symmetric signed alias, or a full-width unsigned one that wraps modulo 2^64. Over any other
alias the result is an unnamed signed value, because it is outside the alias's own range — `-x` for an
`int(0 to 100)` `x` renders as a signed number.

An arithmetic result carries its alias as a NAME, not as a PROOF: `a + a2` over `Score` is `Score`-typed
but may lie outside `Score`'s range, so every range guard on it still fires.

**`ExitCode` is an alias like any other.** `x as ExitCode` is legal for any alias-typed `x` and, where the
alias provably fits, emits no guard and is not E3010; `main`'s `return` converts the same way without it.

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

<!-- test: error.array-count-cast-to-count-is-unneeded -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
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
```maxoncstderr
error E3010: <fragment>:8:22: unneeded cast: 'Count' already fits in 'Count'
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
Arithmetic over an alias and its ancestor, in either order, or with an unaliased operand, yields the
MORE-DERIVED alias: `block + offset`, `offset + block` and `block + 1` are all `BlockId`s.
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
An arithmetic expression satisfies a target alias when ANY of its operands does: `block + varId` passes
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
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
`takesBlock(block + varId)` computes the sum into a temporary `BlockId`, so the sum must pass
`BlockId`'s range check at the door.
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
```exitcode
2
```
```stderr
panic at a-mixed-expression-is-guarded-as-its-destination.test:13: Range check failed: value outside typealias 'BlockId'
Stack trace:
  in main
  in mrt_start
```

<!-- test: a-mixed-expression-is-guarded-as-a-struct-literal-field -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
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
```exitcode
2
```
```stderr
panic at a-mixed-expression-is-guarded-as-a-struct-literal-field.test:10: Range check failed: value outside typealias 'BlockId'
Stack trace:
  in Holder.create
  in main
  in mrt_start
```
<!-- test: a-mixed-expression-is-guarded-as-an-assigned-field -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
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
```exitcode
2
```
```stderr
panic at a-mixed-expression-is-guarded-as-an-assigned-field.test:18: Range check failed: value outside typealias 'BlockId'
Stack trace:
  in main
  in mrt_start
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
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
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
```exitcode
2
```
```stderr
panic at a-mixed-expression-is-guarded-as-its-otherwise-merge.test:19: Range check failed: value outside typealias 'BlockId'
Stack trace:
  in pick
  in main
  in mrt_start
```
<!-- test: a-mixed-expression-is-guarded-as-its-match-arm-merge -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
```maxon
typealias Small = int(0 to 10)

typealias BlockId = int(0 to 10) implements Small

typealias VarId = int(0 to 10) implements Small

enum Pick
	first
	second
end 'Pick'

function choose(p Pick, block BlockId, varId VarId) returns BlockId
	let r = match p 'p'
		first gives block
		second gives block + varId
	end 'p'
	return r
end 'choose'

function main() returns ExitCode
	let r = choose(Pick.second, block: 8, varId: 5)
	print("{r}")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-mixed-expression-is-guarded-as-its-match-arm-merge.test:16: Range check failed: value outside typealias 'BlockId'
Stack trace:
  in choose
  in main
  in mrt_start
```
<!-- test: a-mixed-expression-into-a-nominal-parameter-is-guarded-at-the-call -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
```maxon
typealias Small = int(0 to 10)

typealias BlockId = int(0 to 10) implements Small

typealias VarId = int(0 to 10) implements Small

function show(b BlockId) returns String
	return "block {b}"
end 'show'

function main() returns ExitCode
	let block = 8 as BlockId
	let varId = 5 as VarId
	print(show(block + varId))
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-mixed-expression-into-a-nominal-parameter-is-guarded-at-the-call.test:13: Range check failed: value outside typealias 'BlockId'
Stack trace:
  in main
  in mrt_start
```

<!-- test: error.a-mixed-expression-no-operand-of-which-fits-the-field -->
<!-- skip: language difference: an operation takes its type from where its result goes, so arithmetic over values of an alias gives no alias of its own (docs/SUBSET.md, Integers) -->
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
error E3005: <fragment>:10:15: cannot assign a value of type 'VarId' to field 'block' of 'Holder', which holds 'BlockId' — cast the value with 'as BlockId'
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
	let r = try 0.5 as Ratio otherwise panic("out of range")
	print("{r}")
	return 0
end 'main'
```
```maxoncstderr
error E3178: specs/nominal-typealias/error.an-implements-alias-must-share-its-parents-primitive.maxon:4:48: typealias 'Ratio' does not fit the alias it implements: it is a `float` range and 'FooId' is an unsigned `int` range
```

<!-- test: a-value-narrowed-into-an-implements-alias-is-guarded -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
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
```exitcode
2
```
```stderr
panic at a-value-narrowed-into-an-implements-alias-is-guarded.test:10: Range check failed: value outside typealias 'FooId'
Stack trace:
  in main
  in mrt_start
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

<!-- test: error.an-expression-no-operand-of-which-satisfies-the-target -->
<!-- skip: language difference: an operation takes its type from where its result goes, so arithmetic over values of an alias gives no alias of its own (docs/SUBSET.md, Integers) -->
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
```maxoncstderr
error E3005: <fragment>:12:10: argument type mismatch for 'b': expected 'BlockId', got 'VarId' — cast the argument with 'as BlockId'
```

<!-- test: error.a-bound-mixed-expression-is-the-common-ancestor -->
<!-- skip: language difference: an operation takes its type from where its result goes, so arithmetic over values of an alias gives no alias of its own (docs/SUBSET.md, Integers) -->
With no target where it lands, `block + varId` takes the nearest common ancestor of its operands, so
`x` is an `ElementIndex` and no longer satisfies `BlockId`.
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
```maxoncstderr
error E3005: <fragment>:13:10: argument type mismatch for 'b': expected 'BlockId', got 'ElementIndex' — cast the argument with 'as BlockId'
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
A file-scope `a + a` over `Small` IS a `Small`, as it is in a body (`error.arithmetic-result-carries-the-alias`), so the constant it binds is refused at a `Tally` parameter.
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

<!-- test: error.arithmetic-result-carries-the-alias -->
<!-- skip: language difference: an operation takes its type from where its result goes, so arithmetic over values of an alias gives no alias of its own (docs/SUBSET.md, Integers) -->
`a + a2` over `Age` IS an `Age`, so it is refused at a `Year` parameter exactly as `a` alone would be.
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
```maxoncstderr
error E3005: <fragment>:12:10: argument type mismatch for 'y': expected 'Year', got 'Age' — cast the argument with 'as Year'
```

<!-- test: error.an-adopted-literal-operand-carries-the-alias -->
<!-- skip: language difference: an operation takes its type from where its result goes, so arithmetic over values of an alias gives no alias of its own (docs/SUBSET.md, Integers) -->
An unnamed operand ADOPTS the named one, so `a + 1` is an `Age` too — not a bare int that would decay
into any slot.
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
```maxoncstderr
error E3005: <fragment>:11:10: argument type mismatch for 'y': expected 'Year', got 'Age' — cast the argument with 'as Year'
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

<!-- test: error.negation-carries-a-signed-alias -->
<!-- skip: language difference: an operation takes its type from where its result goes, so arithmetic over values of an alias gives no alias of its own (docs/SUBSET.md, Integers) -->
`-d` over a SIGNED alias is that alias.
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
error E3005: <fragment>:11:10: argument type mismatch for 'w': expected 'Wide', got 'Delta' — cast the argument with 'as Wide'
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
A literal, a counted-loop counter and a plain `let` constant are all unnamed, and each adopts `Age` beside an `Age`
— on either side of the operator.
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
error E3005: specs/nominal-typealias/error.same-name-and-range-across-three-files-is-three-types.maxon:18:15: argument type mismatch for 'x': expected 'MyInt (declared in the module beta)', got 'MyInt (declared in the module alpha)'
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
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

function widen(n Narrow) returns Wide
	return n as Wide
end 'widen'

function main() returns ExitCode
	let w = widen(9) * 40
	let n = w as Narrow
	print("{n}")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-narrowing-cast-keeps-its-guard.test:11: Range check failed: value outside typealias 'Narrow'
Stack trace:
  in main
  in mrt_start
```

<!-- test: an-arithmetic-result-is-unproven-and-still-guarded -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
`a + a2` is `Score`-typed, but the name is not a proof: 130 is outside `Score`, and the guard at the
callee's entry still fires.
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
```exitcode
2
```
```stderr
panic at an-arithmetic-result-is-unproven-and-still-guarded.test:4: Range check failed: value outside typealias 'Score'
Stack trace:
  in takesScore
  in main
  in mrt_start
```

<!-- test: an-adopted-result-in-a-packed-array-literal-is-still-guarded -->
<!-- skip: language difference: an arithmetic result keeps the range it computes and an alias applies where the program names it, where maxon gives the result an alias, or folds it in a signed word, and range-checks it to a panic (docs/DIFFERENCES.md: A range that names no alias is a type) -->
`[s + 1, s + 2]` is an `Array with Small`, because its first element wears `Small` — and `Small` packs at
one byte. The element wears the name without a proof, so it is converted into the slot through the same
door a written cast uses, and the guard fires on 256 rather than storing it as 0.
```maxon
typealias Small = int(0 to 255)

function main() returns ExitCode
	let s = 255 as Small
	let xs = [s + 1, s + 2]
	let first = try xs.get(0) otherwise 99
	print("{first}")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at an-adopted-result-in-a-packed-array-literal-is-still-guarded.test:6: Range check failed: value outside typealias 'Small'
Stack trace:
  in main
  in mrt_start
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
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
`return w` from a `returns Narrow` function is `return w as Narrow`, and a narrowing cast keeps its guard:
360 is outside `Narrow`, and the `return` panics.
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
```exitcode
2
```
```stderr
panic at a-narrowing-return-keeps-its-guard.test:6: Range check failed: value outside typealias 'Narrow'
Stack trace:
  in shrink
  in main
  in mrt_start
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
A `Byte` fits `ExitCode` on every target, so the cast `main` owes is not E3010 and emits no guard.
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

<!-- test: error.an-implements-parent-two-directories-export-is-ambiguous -->
<!-- skip: language difference: another module's names are always qualified by its path, so a bare name never finds two (docs/DIFFERENCES.md: Modules are Go's, not Maxon's) -->
Two directories export `Base`, so a bare `implements Base` from a third file could mean either and must be
qualified.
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
error E3063: <fragment>:9:41: Ambiguous type name 'Base': more than one visible declaration matches it. Qualify it as one of: api.Base, legacy.Base
```

<!-- test: error.a-qualified-implements-parent-the-reader-cannot-see-is-refused -->
<!-- skip: language difference: style rules are not checked, since the generated code does not depend on them (docs/DIFFERENCES.md: It checks only the rules that the generated code depends on) -->
A qualified parent is held to the declaration's tier like every other qualified type name: an unmarked alias is
not nameable from outside its directory.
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
error E3062: feature/<fragment>:3:11: unused typealias: 'Base'
error E3008: other/<fragment>:6:41: typealias 'feature.Base' is not exported
```
