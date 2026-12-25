---
feature: regions-inferred
status: experimental
keywords: [frozen, consumes, mutates, lend, move, conditional, match, loop, E3005, E2028, E3197, E2013, E3900, E3102]
category: semantics
---

# What a parameter and a result may hold: plain, frozen, lent and consumed values

## Documentation

A parameter is lent, `mutates` or `consumes`, and its declared type says whether it is plain or `frozen with T`. A frozen
value is another type than the plain one: it is not passed to a `mutates` parameter, assigned to a plain variable or field,
joined with a plain value in a conditional or a `match`, or returned where a plain result is declared (E3005, E2028), and a
plain value does not go where `frozen with T` is declared. A frozen value does not go to a `consumes` parameter either: that
parameter would keep or change what is shared (E3197).

A value lent to a function stays with its owner: it is not moved into a field, a variable, a payload or the result (E3900),
and a binding of a lend, such as an element `get` lends or the result of a `borrowed` return, is not changed (E2013).
`clone()` gives the copy that may leave. A `consumes` parameter and a local are owned: they are returned whole, joined in a
conditional, assigned to a variable or stored by a factory or a method. A local passed to a `consumes` parameter, through a
function value or an interface requirement as through a direct call, is not named again (E3102); a variable assigned a
fresh value after the move is usable on the next lap of a loop.

## Tests

<!-- test: read-only-param-takes-mutable-and-frozen -->
`describe` only reads its table and takes a mutable one and a frozen one; `stamp` writes its table and takes the mutable one.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Table
	var rows as TallyArray

	static function create() returns Self
		return Self{rows: TallyArray.create(0)}
	end 'create'

	function count() returns Count
		return self.rows.count()
	end 'count'

	function add(mutates self, n Tally)
		self.rows.push(n)
	end 'add'
end 'Table'

function describe(table Table) returns String
	return "{table.count()} rows"
end 'describe'

function stamp(mutates table Table)
	table.add(9)
end 'stamp'

function main() returns ExitCode
	var live = Table.create()
	live.add(1)
	let frozen = freeze(Table.create())
	print("{describe(live)} {describe(frozen)}\n")
	stamp(live)
	print("{live.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 rows 0 rows
2
```

<!-- test: a-method-that-mutates-self-is-refused-on-a-frozen-receiver -->
`add` takes its receiver `mutates`, and the contents of a frozen value are immutable, so `frozen.add(1)` is refused (E3197).
```maxon
typealias Tally = int(0 to u64.max)
typealias TallyArray = Array with Tally

type Table
	var rows as TallyArray

	static function create() returns Self
		return Self{rows: TallyArray.create(0)}
	end 'create'

	function count() returns Count
		return self.rows.count()
	end 'count'

	function add(mutates self, n Tally)
		self.rows.push(n)
	end 'add'
end 'Table'

function main() returns ExitCode
	var frozen = freeze(Table.create())
	frozen.add(1)
	print("{frozen.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:23:9: 'add' takes its receiver as mutates, and the contents of a frozen value are immutable and owned by it; call it on a copy: 'thaw(x).add(...)' gives an owned value
```

<!-- test: a-frozen-value-is-not-passed-to-a-mutates-parameter -->
`stamp` writes `table` through `add`, so it takes the table `mutates`, and the frozen `Table`'s contents are immutable and shared (E3197).
```maxon
typealias Tally = int(0 to u64.max)
typealias TallyArray = Array with Tally

type Table
	var rows as TallyArray

	static function create() returns Self
		return Self{rows: TallyArray.create(0)}
	end 'create'

	function count() returns Count
		return self.rows.count()
	end 'count'

	function add(mutates self, n Tally)
		self.rows.push(n)
	end 'add'
end 'Table'

function stamp(mutates table Table)
	table.add(9)
end 'stamp'

function main() returns ExitCode
	var frozen = freeze(Table.create())
	stamp(frozen)
	print("{frozen.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-inferred/a-frozen-value-is-not-passed-to-a-mutates-parameter.maxon:27:8: the mutates parameter 'table' of 'stamp' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-plain-value-is-refused-by-a-frozen-message-parameter -->
`check` takes `frozen with Table`, so `relay` cannot send it a plain `Table` that it holds (E3005).
```maxon
typealias Tally = int(0 to u64.max)
typealias TallyArray = Array with Tally

type Table
	var rows as TallyArray

	static function create() returns Self
		return Self{rows: TallyArray.create(0)}
	end 'create'

	function count() returns Count
		return self.rows.count()
	end 'count'

	function add(mutates self, n Tally)
		self.rows.push(n)
	end 'add'
end 'Table'

service Auditor has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function check(consumes table frozen with Table)
		print("audited {table.count()} rows\n")
	end 'check'
end 'Auditor'

function relay(consumes t Table, auditor Auditor.handle)
	try auditor.check(t) otherwise ignore
end 'relay'

function main() returns ExitCode
	let a = spawn Auditor.create()
	var live = Table.create()
	live.add(1)
	relay(live, auditor: a)
	a.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:32:14: argument type mismatch for 'table': expected 'frozen with Table', got 'Table'
```

<!-- test: a-mutates-parameter-handed-to-a-frozen-parameter-is-refused -->
`both` changes `t` and hands it to `audit`, whose parameter is `frozen with Table`: a plain `Table` is not a frozen one (E3005).
```maxon
typealias Tally = int(0 to u64.max)
typealias TallyArray = Array with Tally

type Table
	var rows as TallyArray

	static function create() returns Self
		return Self{rows: TallyArray.create(0)}
	end 'create'

	function count() returns Count
		return self.rows.count()
	end 'count'

	function add(mutates self, n Tally)
		self.rows.push(n)
	end 'add'
end 'Table'

function audit(table frozen with Table)
	print("audited {table.count()} rows\n")
end 'audit'

function both(mutates t Table)
	t.add(1)
	audit(t)
end 'both'

function main() returns ExitCode
	let frozen = freeze(Table.create())
	audit(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:27:2: argument type mismatch for 'table': expected 'frozen with Table', got 'Table'
```

<!-- test: a-conditional-of-a-plain-and-a-frozen-parameter-is-a-type-mismatch -->
`pick` returns `a` or `b`, one plain and one frozen, so the two arms of the conditional have different types (E2028).
```maxon
type Row
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Row'

function pick(consumes a Row, consumes b frozen with Row, first bool) returns Row
	return a if first else b
end 'pick'

function main() returns ExitCode
	var mine = Row.create("m")
	mine.text = "n"
	let frozen = freeze(Row.create("f"))
	let chosen = pick(mine, b: frozen, first: true)
	print("{chosen.text}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2028: <fragment>:11:11: ternary expression type mismatch: true branch is 'Row' but false branch is 'frozen with Row'
```

<!-- test: a-plain-value-is-refused-by-a-frozen-result -->
The declared result is `frozen with Row`, and the first return gives a plain `Row` (E3005).
```maxon
type Row
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Row'

function settle(consumes text String, fresh bool) returns frozen with Row
	if fresh 'fresh'
		return Row.create(text)
	end 'fresh'
	return freeze(Row.create("none"))
end 'settle'

function main() returns ExitCode
	let settled = settle("a", fresh: false)
	print("{settled.text}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:3: Cannot return 'Row' from function declared to return 'frozen with Row'
```

<!-- test: a-frozen-parameter-lent-by-a-call-is-not-written-through-the-result -->
`same` returns its parameter as a borrowed result, so `c` borrows part of what the call lends and cannot be changed (E2013).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function same(b frozen with Box) returns borrowed Box
	return b
end 'same'

function poke(b frozen with Box)
	var c = same(b)
	c.n = 5
end 'poke'

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	poke(pinned)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:18:2: 'c' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = c.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-element-of-a-frozen-array-parameter-is-not-written-through-its-binding -->
`rows.get(0)` lends an element of the frozen array, so the `var first` that binds it cannot be changed (E2013).
```maxon
type Row
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Row'

typealias RowArray = Array with Row

function rewrite(rows frozen with RowArray)
	var first = try rows.get(0) otherwise panic("rewrite: called with a row")
	first.text = "x"
end 'rewrite'

function main() returns ExitCode
	var frozen = freeze(RowArray.create(0))
	rewrite(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:14:2: 'first' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = first.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-element-of-an-array-parameter-is-not-written-through-its-binding -->
`rewrite` binds an element `get` lends from its array parameter and writes it, which a binding of a lend does not allow (E2013).
```maxon
type Row
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Row'

typealias RowArray = Array with Row

function rewrite(rows RowArray)
	var first = try rows.get(0) otherwise panic("rewrite: called with a row")
	first.text = "x"
end 'rewrite'

function main() returns ExitCode
	var frozen = freeze(RowArray.create(0))
	rewrite(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:14:2: 'first' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = first.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-mutates-parameter-lent-by-a-call-is-not-written-through-the-result -->
`same` lends its parameter, so `c` in `edit` cannot be changed, and the frozen `pinned`, whose contents are immutable and shared, cannot go to the `mutates` parameter of `edit` (E2013, E3197).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function same(b Box) returns borrowed Box
	return b
end 'same'

function edit(mutates b Box)
	var c = same(b)
	c.n = 5
end 'edit'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	edit(pinned)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/regions-inferred/a-mutates-parameter-lent-by-a-call-is-not-written-through-the-result.maxon:18:2: 'c' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = c.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3197: specs/regions-inferred/a-mutates-parameter-lent-by-a-call-is-not-written-through-the-result.maxon:23:7: the mutates parameter 'b' of 'edit' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-frozen-local-lent-by-a-call-is-not-written-through-the-result -->
`same(pinned)` lends the frozen local through its borrowed result, so the `var c` that binds it cannot be changed (E2013).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function same(b Box) returns borrowed Box
	return b
end 'same'

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	var c = same(pinned)
	c.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:19:2: 'c' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = c.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: an-element-of-a-frozen-local-array-is-not-written-through-its-binding -->
`frozen.get(0)` lends an element of the frozen local, so the `var first` that binds it cannot be changed (E2013).
```maxon
type Row
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Row'

typealias RowArray = Array with Row

function main() returns ExitCode
	var frozen = freeze(RowArray.create(0))
	var first = try frozen.get(0) otherwise panic("main: the array is empty")
	first.text = "x"
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:15:2: 'first' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = first.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-binding-that-joins-a-frozen-element-with-a-fresh-value-is-not-written-through -->
`try frozen.get(0) otherwise Box.create(0)` binds a lent element, so `e` cannot be changed (E2013).
```maxon
typealias Tally = int(0 to u64.max)

typealias BoxArray = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var frozen = freeze(BoxArray.create(0))
	var e = try frozen.get(0) otherwise Box.create(0)
	e.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:17:2: 'e' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = e.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-conditional-of-frozen-and-plain-data-is-a-type-mismatch -->
`pinned if flag else Box.create(0)` has a frozen arm and a plain arm, which are two types (E2028).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function edit(pinned frozen with Box, flag bool)
	var e = pinned if flag else Box.create(0)
	e.n = 5
end 'edit'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	edit(pinned, flag: true)
	return 0
end 'main'
```
```maxoncstderr
error E2028: <fragment>:13:17: ternary expression type mismatch: true branch is 'frozen with Box' but false branch is 'Box'
```

<!-- test: a-match-giving-frozen-and-plain-data-is-a-type-mismatch -->
The arms of the `match` give a plain `Box` and a frozen one, which are two types (E3005).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function edit(pinned frozen with Box, k Tally)
	var e = match k 'pick'
		0 gives pinned
		default gives Box.create(0)
	end 'pick'
	e.n = 5
end 'edit'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	edit(pinned, k: 0)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:13:10: match arms give incompatible types: 'Box' vs 'frozen with Box'
```

<!-- test: ternary-joining-two-frozen-values-stays-immutable -->
Both arms of the ternary are frozen, so the merge is frozen and the write through it is refused as a write through immutable data.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function edit(first frozen with Box, second frozen with Box, flag bool)
	var e = first.clone() if flag else second.clone()
	e.n = 5
end 'edit'

function main() returns ExitCode
	var one = freeze(Box.create(1))
	var two = freeze(Box.create(2))
	edit(one, second: two, flag: true)
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-inferred/ternary-joining-two-frozen-values-stays-immutable.maxon:14:2: 'e.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-variable-assigned-frozen-data-in-one-branch-is-a-type-mismatch -->
`e` holds a plain `Box`, and one branch assigns it the frozen `pinned`, which is another type (E3005).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function edit(pinned frozen with Box, flag bool)
	var e = Box.create(0)
	if flag 'branch'
		e = pinned
	end 'branch'
	e.n = 5
end 'edit'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	edit(pinned, flag: true)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:15:3: cannot assign a value of type 'frozen with Box' to variable 'e', which holds 'Box'
```

<!-- test: a-variable-reassigned-frozen-data-is-a-type-mismatch -->
`e` holds a plain `Box`, and the reassignment gives it the frozen `pinned`, which is another type (E3005).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function edit(pinned frozen with Box)
	var e = Box.create(0)
	e = pinned
	e.n = 5
end 'edit'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	edit(pinned)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:14:2: cannot assign a value of type 'frozen with Box' to variable 'e', which holds 'Box'
```

<!-- test: a-conditional-of-a-consumed-parameter-and-a-local-joins-them-whole -->
`pick` takes `a` whole and joins it with the local `b` in a conditional: the result is whichever box the flag chooses, and `pick` prints the 1 of `a`.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(consumes a Box, flag bool) returns Tally
	let b = Box.create(2)
	let c = a if flag else b
	return c.n
end 'pick'

function main() returns ExitCode
	let x = Box.create(1) as Box
	print("{pick(x, flag: true)}\n")
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: ternary-joining-two-isolated-values-is-isolated -->
Both arms are isolated, so the ternary is isolated and its count is read through a one-statement open.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(consumes a Box, consumes b Box, flag bool) returns Tally
	let c = a if flag else b
	return c.n
end 'pick'

function main() returns ExitCode
	let x = Box.create(1) as Box
	let y = Box.create(2) as Box
	print("{pick(x, b: y, flag: false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: ternary-over-two-isolated-locals-yields-one-isolated-result -->
`a` and `b` are isolated locals, so the ternary is isolated and `c.n` is read through a one-statement open; the arm not taken is released with the function.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(flag bool) returns Tally
	let a = Box.create(1) as Box
	let b = Box.create(2) as Box
	let c = a if flag else b
	return c.n
end 'pick'

function main() returns ExitCode
	print("{pick(true)} {pick(false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: ternary-over-isolated-locals-in-a-loop-moves-the-selected-one-and-leaks-nothing -->
Inside a loop the ternary moves its isolated local into the result on every trip, taking the arm it selects, and the program ends with no allocation held.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(flag bool) returns Tally
	let a = Box.create(1) as Box
	let c = a if flag else Box.create(2)
	return c.n
end 'pick'

function loopy() returns Tally
	var total = 0 as Tally
	for round in 0 upto 3 'each'
		let a = Box.create(round) as Box
		let b = Box.create(10) as Box
		let c = a if round == 1 else b
		total = try total + c.n otherwise panic("out of range")
	end 'each'
	return total
end 'loopy'

function main() returns ExitCode
	print("{pick(true)} {pick(false)} {loopy()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 21
```

<!-- test: ternary-over-two-isolated-locals-consumes-the-true-arm -->
`let c = a if flag else b` moves both isolated locals into the result, exactly as `let c = a` moves `a`, so the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(flag bool) returns Tally
	let a = Box.create(1) as Box
	let b = Box.create(2) as Box
	let c = a if flag else b
	let again = a.n
	return try c.n + again otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/ternary-over-two-isolated-locals-consumes-the-true-arm.maxon:16:14: use of moved value 'a': its ownership moved to the result of a conditional or match
```

<!-- test: ternary-over-two-isolated-locals-consumes-the-false-arm -->
The arm that is not selected is moved as well, so the read of `b` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(flag bool) returns Tally
	let a = Box.create(1) as Box
	let b = Box.create(2) as Box
	let c = a if flag else b
	let again = b.n
	return try c.n + again otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	print("{pick(false)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/ternary-over-two-isolated-locals-consumes-the-false-arm.maxon:16:14: use of moved value 'b': its ownership moved to the result of a conditional or match
```

<!-- test: match-over-two-isolated-locals-consumes-both -->
A `match` expression whose arms give isolated locals moves each of them into the result, so the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(flag bool) returns Tally
	let a = Box.create(1) as Box
	let b = Box.create(2) as Box
	let c = match flag 'which'
		true gives a
		default gives b
	end 'which'
	let again = a.n
	return try c.n + again otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/match-over-two-isolated-locals-consumes-both.maxon:19:14: use of moved value 'a': its ownership moved to the result of a conditional or match
```

<!-- test: a-for-loop-assigning-frozen-data-to-a-plain-variable-is-a-type-mismatch -->
`e = pinned` in the body of a `for` loop gives the plain `e` a frozen box, which is another type (E3005).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function edit(pinned frozen with Box, rounds Tally)
	var e = Box.create(0)
	for round in 0 upto rounds 'each'
		e.n = round
		e = pinned
	end 'each'
end 'edit'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	edit(pinned, rounds: 2)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:16:3: cannot assign a value of type 'frozen with Box' to variable 'e', which holds 'Box'
```

<!-- test: a-nested-loop-assigning-frozen-data-to-a-plain-variable-is-a-type-mismatch -->
`e = pinned` after the inner loop of a nested loop gives the plain `e` a frozen box, which is another type (E3005).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function edit(pinned frozen with Box, rounds Tally)
	var e = Box.create(0)
	var i = 0 as Tally
	while i < rounds 'outer'
		var j = 0 as Tally
		while j < rounds 'inner'
			e.n = 1
			j = j + 1
		end 'inner'
		e = pinned
		i = i + 1
	end 'outer'
end 'edit'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	edit(pinned, rounds: 2)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:21:3: cannot assign a value of type 'frozen with Box' to variable 'e', which holds 'Box'
```

<!-- test: loop-write-through-a-variable-reassigned-fresh-data-stays-writable -->
`e` is assigned a fresh box on every back edge, so the header joins mutable with mutable and the write through it is accepted.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	var e = Box.create(0)
	var i = 0 as Tally
	while i < 3 'again'
		e.n = try e.n + i otherwise panic("out of range")
		e = Box.create(e.n)
		i = i + 1
	end 'again'
	print("{e.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: loop-read-of-a-variable-the-back-edge-assigns-frozen-data-runs -->
The body only reads `e` before `e = pinned` hands the next trip frozen data, which a read-only join allows.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function total(pinned frozen with Box, rounds Tally) returns Tally
	var e = Box.create(5)
	var sum = 0 as Tally
	var i = 0 as Tally
	while i < rounds 'again'
		sum = try sum + e.n otherwise panic("out of range")
		e = thaw(pinned)
		i = i + 1
	end 'again'
	return sum
end 'total'

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	print("{total(pinned, rounds: 3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: isolated-local-passed-to-an-isolated-parameter-is-moved -->
`consume` declares `box` isolated, so the call takes the region from `a` and the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function consume(consumes box Box) returns Tally
	return box.n
end 'consume'

function passed() returns Tally
	let a = Box.create(1) as Box
	let taken = consume(a)
	let again = a.n
	return try taken + again otherwise panic("out of range")
end 'passed'

function main() returns ExitCode
	print("{passed()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/isolated-local-passed-to-an-isolated-parameter-is-moved.maxon:19:14: use of moved value 'a': its ownership moved to parameter 'box'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: isolated-parameter-owns-its-region-and-drops-it-once -->
The callee owns an `isolated` parameter and releases it exactly once: an isolated local, a fresh call result, a forwarded parameter and a returned parameter each reach one owner, so the program ends with no allocation held.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function consume(consumes box Box) returns Tally
	return box.n
end 'consume'

function forward(consumes box Box) returns Tally
	return consume(box)
end 'forward'

function identity(consumes box Box) returns Box
	return box
end 'identity'

function main() returns ExitCode
	let first = Box.create(1) as Box
	let second = Box.create(10) as Box
	let third = Box.create(100) as Box
	let handed = identity(third)
	let total = try consume(first) + forward(second) + consume(Box.create(1000)) + forward(handed) otherwise panic("out of range")
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1111
```

<!-- test: isolated-parameter-never-read-is-still-dropped-once -->
A parameter named `_` is never read, yet the callee still owns the region it was handed and releases it, so nothing leaks.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function discard(consumes _ Box) returns Tally
	return 7
end 'discard'

function main() returns ExitCode
	let a = Box.create(1) as Box
	print("{discard(a)} {discard(Box.create(2))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 7
```

<!-- test: a-mutates-parameter-leaves-the-callers-variable-usable -->
`bump` changes its `mutates` parameter, so the caller keeps `a` and reads it after both calls.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function bump(mutates box Box)
	box.n = try box.n + 10 otherwise panic("out of range")
end 'bump'

function main() returns ExitCode
	var a = Box.create(1)
	bump(a)
	bump(a)
	print("{a.n}\n")
	return 0
end 'main'
```
```stdout
21
```
```exitcode
0
```

<!-- test: a-local-given-to-two-consumes-parameters-of-one-call-is-moved-once -->
The first position takes `a` whole, so naming `a` again in the same call uses a moved value (E3102).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function both(consumes first Box, consumes second Box) returns Tally
	return try first.n + second.n otherwise 0
end 'both'

function main() returns ExitCode
	let a = Box.create(1)
	print("{both(a, second: a)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:18:26: use of moved value 'a': its ownership moved to parameter 'first'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: isolated-local-stored-by-a-factory-parameter-is-moved -->
`Holder.create` keeps its isolated parameter in a field, so the call takes the region from `a`.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var item as Box

	static function create(consumes item Box) returns Self
		return Self{item: item}
	end 'create'

	function size() returns Tally
		return self.item.n
	end 'size'
end 'Holder'

function main() returns ExitCode
	let a = Box.create(1) as Box
	let holder = Holder.create(a)
	let again = a.n
	print("{holder.size()} {again}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/isolated-local-stored-by-a-factory-parameter-is-moved.maxon:27:14: use of moved value 'a': its ownership moved to parameter 'item'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: isolated-local-stored-by-a-factory-parameter-runs -->
The holder owns the region it was handed and releases it with the holder, once.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var item as Box

	static function create(consumes item Box) returns Self
		return Self{item: item}
	end 'create'

	function size() returns Tally
		return self.item.n
	end 'size'
end 'Holder'

function main() returns ExitCode
	let a = Box.create(3) as Box
	let holder = Holder.create(a)
	let other = Holder.create(Box.create(4))
	print("{holder.size()} {other.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 4
```

<!-- test: a-local-handed-to-a-function-value-that-consumes-it-is-not-read-afterwards -->
`Take` declares a `consumes` parameter, so calling it with `a` moves `a` whichever function it names, and the read after it uses a moved value (E3102).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias Take = function(consumes Box) returns Tally

function consume(consumes box Box) returns Tally
	return box.n
end 'consume'

function feed(take Take) returns Tally
	var a = Box.create(4)
	let taken = take(a)
	let again = a.n
	return try taken + again otherwise 0
end 'feed'

function main() returns ExitCode
	print("{feed(consume)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:21:14: use of moved value 'a': its ownership moved to parameter '1'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-function-value-with-a-consumes-parameter-takes-a-local-and-a-fresh-result -->
Whichever declared function the function value names takes the `Box` it is called with, from a local and from a fresh call result alike, and releases it once.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias Take = function(consumes Box) returns Tally

function consume(consumes box Box) returns Tally
	return box.n
end 'consume'

function bumped(consumes box Box) returns Tally
	return try box.n + 1 otherwise panic("out of range")
end 'bumped'

function feed(take Take, n Tally) returns Tally
	let a = Box.create(n)
	let first = take(a)
	let second = take(Box.create(try n + 1 otherwise panic("out of range")))
	return try first + second otherwise panic("out of range")
end 'feed'

function main() returns ExitCode
	print("{feed(consume, n: 4)} {feed(bumped, n: 10)}\n")
	return 0
end 'main'
```
```stdout
9 23
```
```exitcode
0
```

<!-- test: let-of-an-isolated-parameter-moves-it -->
An `isolated` parameter is owned by the function, so `let b = a` hands its region to `b` and the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function moveOnly(consumes a Box) returns Tally
	let b = a
	let reread = a.n
	return try b.n + reread otherwise panic("out of range")
end 'moveOnly'

function main() returns ExitCode
	let x = Box.create(1) as Box
	print("{moveOnly(x)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/let-of-an-isolated-parameter-moves-it.maxon:14:15: use of moved value 'a': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: freeze-of-an-isolated-parameter-moves-it -->
`freeze a` consumes the parameter exactly as it consumes a local, so the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function useParam(consumes a Box) returns Tally
	let frozen = freeze(a)
	let reread = a.n
	return try frozen.n + reread otherwise panic("out of range")
end 'useParam'

function main() returns ExitCode
	let x = Box.create(1) as Box
	print("{useParam(x)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/freeze-of-an-isolated-parameter-moves-it.maxon:14:15: use of moved value 'a': its ownership moved to parameter 'x'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: ternary-over-two-isolated-parameters-consumes-the-false-arm -->
Both parameters are owned isolated regions, so the ternary moves each of them into its result and the read of `b` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(consumes a Box, consumes b Box, flag bool) returns Tally
	let c = a if flag else b
	let again = b.n
	return try c.n + again otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	let x = Box.create(1) as Box
	let y = Box.create(2) as Box
	print("{pick(x, b: y, flag: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/ternary-over-two-isolated-parameters-consumes-the-false-arm.maxon:14:14: use of moved value 'b': its ownership moved to the result of a conditional or match
```

<!-- test: match-over-two-isolated-parameters-consumes-both -->
A `match` expression whose arms give isolated parameters moves each of them into the result, so the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(consumes a Box, consumes b Box, flag bool) returns Tally
	let c = match flag 'which'
		true gives a
		default gives b
	end 'which'
	let again = a.n
	return try c.n + again otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	let x = Box.create(1) as Box
	let y = Box.create(2) as Box
	print("{pick(x, b: y, flag: true)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/match-over-two-isolated-parameters-consumes-both.maxon:17:14: use of moved value 'a': its ownership moved to the result of a conditional or match
```

<!-- test: isolated-parameter-moved-in-one-branch-is-live-in-its-sibling -->
The branch that hands the parameter to `b` moves it and the other branch still reads it, so neither branch is refused and each releases the region once.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function route(consumes a Box, flag bool) returns Tally
	let seen = a.n
	if flag 'moving'
		let b = a
		return try b.n + seen otherwise panic("out of range")
	end 'moving'
	return try a.n + seen otherwise panic("out of range")
end 'route'

function settle(consumes a Box, flag bool) returns Tally
	var total = 0 as Tally
	if flag 'moving'
		let b = a
		total = b.n
	end 'moving' else 'keeping'
		total = try a.n + 100 otherwise panic("out of range")
	end 'keeping'
	return total
end 'settle'

function main() returns ExitCode
	print("{route(Box.create(1), flag: true)} {route(Box.create(2), flag: false)}\n")
	print("{settle(Box.create(3), flag: true)} {settle(Box.create(4), flag: false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 4
3 104
```

<!-- test: try-otherwise-an-isolated-local-moves-it -->
The `otherwise` fallback names `spare`, an isolated local, so the result takes the region from `spare` and the read of `spare` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

enum BuildError implements Error
	refused
end 'BuildError'

function build(n Tally) returns Box throws BuildError
	if n == 0 'refuse'
		throw BuildError.refused
	end 'refuse'
	return Box.create(n)
end 'build'

function pick(n Tally) returns Tally
	let spare = Box.create(7) as Box
	let chosen = try build(n) otherwise spare
	let again = spare.n
	return try chosen.n + again otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	print("{pick(0)} {pick(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/try-otherwise-an-isolated-local-moves-it.maxon:26:14: use of moved value 'spare': its ownership moved to the result of a 'try'
```

<!-- test: try-otherwise-an-isolated-local-runs-and-leaks-nothing -->
The fallback region is moved into the result when the call fails and released with the function when it succeeds, so both paths end with no allocation held.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

enum BuildError implements Error
	refused
end 'BuildError'

function build(n Tally) returns Box throws BuildError
	if n == 0 'refuse'
		throw BuildError.refused
	end 'refuse'
	return Box.create(n)
end 'build'

function pick(n Tally) returns Tally
	let spare = Box.create(7) as Box
	let chosen = try build(n) otherwise spare
	return chosen.n
end 'pick'

function main() returns ExitCode
	print("{pick(0)} {pick(2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 2
```

<!-- test: a-variable-moved-in-a-loop-and-reassigned-is-usable-on-the-next-lap -->
Each lap hands `e` to a `consumes` parameter and then assigns it a fresh box, so the next lap reads a value that is there; the program prints the fresh boxes and the sum.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function size(consumes box Box) returns Tally
	return box.n
end 'size'

function drain(rounds Tally) returns Tally
	var e = Box.create(0)
	var sum = 0 as Tally
	var i = 0 as Tally
	while i < rounds 'again'
		sum = try sum + size(e) otherwise panic("out of range")
		let fresh = Box.create(i)
		print("{fresh.n}\n")
		e = fresh
		i = i + 1
	end 'again'
	return sum
end 'drain'

function main() returns ExitCode
	print("{drain(3)}\n")
	return 0
end 'main'
```
```stdout
0
1
2
1
```
```exitcode
0
```

<!-- test: a-variable-frozen-in-a-loop-and-reassigned-is-usable-on-the-next-lap -->
Each lap freezes `e`, which moves it, and then assigns it a fresh box, so the next lap freezes a value that is there; the program prints the fresh boxes and the sum.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function read(box frozen with Box) returns Tally
	return box.n
end 'read'

function drain(rounds Tally) returns Tally
	var e = Box.create(0)
	var sum = 0 as Tally
	var i = 0 as Tally
	while i < rounds 'again'
		sum = try sum + read(freeze(e)) otherwise panic("out of range")
		let fresh = Box.create(i)
		print("{fresh.n}\n")
		e = fresh
		i = i + 1
	end 'again'
	return sum
end 'drain'

function main() returns ExitCode
	print("{drain(3)}\n")
	return 0
end 'main'
```
```stdout
0
1
2
1
```
```exitcode
0
```

<!-- test: a-variable-assigned-a-local-in-one-branch-holds-it-after-the-branch -->
`var e = a` takes `a`, and one branch assigns it `spare`, so after the branch `e` holds `spare` when the flag is set and `pick` returns its 5.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(flag bool) returns Tally
	let a = Box.create(1) as Box
	let spare = Box.create(5)
	print("{spare.n}\n")
	var e = a
	if flag 'swap'
		e = spare
	end 'swap'
	return e.n
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	return 0
end 'main'
```
```stdout
5
5
```
```exitcode
0
```

<!-- test: loop-reassigning-an-isolated-variable-a-fresh-call-stays-isolated -->
`e = Box.create(i + 1)` hands the next trip a clean call result, which an isolated variable takes, so the loop is accepted and releases every region it makes once.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function total(rounds Tally) returns Tally
	var e = Box.create(0) as Box
	var sum = 0 as Tally
	var i = 0 as Tally
	while i < rounds 'again'
		sum = try sum + e.n otherwise panic("out of range")
		e = Box.create(i + 1)
		i = i + 1
	end 'again'
	return try sum + e.n otherwise panic("out of range")
end 'total'

function main() returns ExitCode
	print("{total(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: closure-capture-of-an-isolated-local-moves-it -->
The closure owns the region it captures, so the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let a = Box.create(1) as Box
	let f = function() gives a.n
	let k = a.n
	print("{f()} {k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/closure-capture-of-an-isolated-local-moves-it.maxon:15:10: use of moved value 'a': its ownership moved to the closure that captures it; copy what the closure reads of 'a' into a 'let' before it and capture that, or make the closure in a function that is lent 'a' by a parameter, which the closure borrows
```

<!-- test: returned-isolated-local-runs-and-leaks-nothing -->
`return a` hands the region to the caller, which owns and releases it, and nothing in the callee releases it again.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function make() returns Box
	let a = Box.create(1) as Box
	return a
end 'make'

function main() returns ExitCode
	let r = make()
	print("{r.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-consumed-parameter-is-returned-whole-and-the-result-is-written -->
`pass` takes `box` whole and returns it, so the caller's `plain` is the box `a` named and is written by the caller.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pass(consumes box Box) returns Box
	return box
end 'pass'

function main() returns ExitCode
	let a = Box.create(1) as Box
	var plain = pass(a)
	plain.n = 4
	print("{plain.n}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: a-local-is-returned-whole-and-the-result-is-written -->
`make` returns its local `a`, so the caller's `plain` is that box and is written by the caller.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function make() returns Box
	let a = Box.create(1) as Box
	return a
end 'make'

function main() returns ExitCode
	var plain = make()
	plain.n = 4
	print("{plain.n}\n")
	return 0
end 'main'
```
```stdout
4
```
```exitcode
0
```

<!-- test: a-local-passed-through-an-interface-requirement-is-moved -->
`Sink.take` declares a `consumes` parameter, so a call through the requirement moves `a` whichever conformer is behind it, and the read after it uses a moved value (E3102).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

interface Sink
	function take(mutates self, consumes box Box)
end 'Sink'

type Counter implements Sink
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function take(mutates self, consumes box Box)
		self.total = box.n
	end 'take'

	function size() returns Tally
		return self.total
	end 'size'
end 'Counter'

type Feeder
	var sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'

	function feed(mutates self) returns Tally
		var a = Box.create(3)
		self.sink.take(a)
		return a.n
	end 'feed'
end 'Feeder'

function main() returns ExitCode
	var feeder = Feeder.create(Counter.create())
	print("{feeder.feed()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:42:10: use of moved value 'a': its ownership moved to parameter 'box'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-conformer-takes-what-it-is-called-with-through-a-requirement-and-releases-it-once -->
A conformer takes the `Box` it is called with, from a local and from a fresh call result alike, whether the call names the interface-typed parameter or a stored interface value, and releases it once.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

interface Sink
	function take(mutates self, consumes box Box)
	function size() returns Tally
end 'Sink'

type Counter implements Sink
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function take(mutates self, consumes box Box)
		self.total = try self.total + box.n otherwise panic("out of range")
	end 'take'

	function size() returns Tally
		return self.total
	end 'size'
end 'Counter'

type Feeder
	var sink as Sink

	static function create(consumes sink Sink) returns Self
		return Self{sink: sink}
	end 'create'

	function feed(mutates self) returns Tally
		let a = Box.create(3)
		self.sink.take(a)
		self.sink.take(Box.create(4))
		return self.sink.size()
	end 'feed'
end 'Feeder'

function feedDirect(mutates sink Sink) returns Tally
	let a = Box.create(30)
	sink.take(a)
	sink.take(Box.create(40))
	return sink.size()
end 'feedDirect'

function main() returns ExitCode
	var counter = Counter.create() as Sink
	let direct = feedDirect(counter)
	var feeder = Feeder.create(Counter.create())
	let stored = feeder.feed()
	print("{direct} {stored}\n")
	return 0
end 'main'
```
```stdout
70 7
```
```exitcode
0
```

<!-- test: isolated-local-passed-to-an-async-call-is-moved -->
`work` declares its parameter isolated, so spawning it with `a` takes the region from `a` and the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function work(consumes box Box) returns Tally
	sleep(1)
	return box.n
end 'work'

function main() returns ExitCode
	let a = Box.create(7) as Box
	let pending = async work(a)
	let again = a.n
	let got = await pending
	print("{got} {again}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/isolated-local-passed-to-an-async-call-is-moved.maxon:20:14: use of moved value 'a': its ownership moved to parameter 'box'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: isolated-argument-of-an-async-call-is-dropped-once -->
The spawned coroutine owns the isolated region it was handed, from a local and from a fresh call result alike, and releases it once when it finishes.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function work(consumes box Box) returns Tally
	sleep(1)
	return box.n
end 'work'

function main() returns ExitCode
	let a = Box.create(7) as Box
	let first = async work(a)
	let second = async work(Box.create(8))
	let one = await first
	let two = await second
	print("{one} {two}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 8
```

<!-- test: isolated-parameter-of-a-throwing-callee-is-dropped-once -->
The callee owns the isolated region it was handed whether it returns or throws, so both calls end with no allocation held.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

enum LimitError implements Error
	exceeded
end 'LimitError'

function check(consumes box Box, limit Tally) returns Tally throws LimitError
	if box.n > limit 'tooBig'
		throw LimitError.exceeded
	end 'tooBig'
	return box.n
end 'check'

function main() returns ExitCode
	let small = Box.create(5) as Box
	let large = Box.create(50) as Box
	let one = try check(small, limit: 10) otherwise 0
	let two = try check(large, limit: 10) otherwise 99
	print("{one} {two}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 99
```

<!-- test: isolated-local-made-in-each-loop-trip-is-moved-and-dropped-once -->
Each trip makes its own isolated region and hands it to `consume`, which releases it, so the loop ends with no allocation held.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function consume(consumes box Box) returns Tally
	return box.n
end 'consume'

function main() returns ExitCode
	var total = 0 as Tally
	for i in 1 to 3 'eachTrip'
		let made = Box.create(i) as Box
		total = try total + consume(made) otherwise panic("out of range")
	end 'eachTrip'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: closure-capture-of-an-isolated-parameter-moves-it -->
The closure owns the region it captures from the parameter, so the read of `a` afterwards is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function capture(consumes a Box) returns Tally
	let f = function() gives a.n
	let k = a.n
	return try f() + k otherwise panic("out of range")
end 'capture'

function main() returns ExitCode
	let x = Box.create(1) as Box
	print("{capture(x)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/closure-capture-of-an-isolated-parameter-moves-it.maxon:14:10: use of moved value 'a': its ownership moved to the closure that captures it; copy what the closure reads of 'a' into a 'let' before it and capture that, or make the closure in a function that is lent 'a' by a parameter, which the closure borrows
```

<!-- test: a-mutates-requirement-parameter-leaves-the-callers-variable-usable -->
`Sink.grow` declares a `mutates` parameter, so a call through the requirement changes the caller's box in place and the caller reads it afterwards.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

interface Sink
	function grow(mutates self, mutates box Box)
	function size() returns Tally
end 'Sink'

type Counter implements Sink
	var calls as Tally

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	function grow(mutates self, mutates box Box)
		self.calls = try self.calls + 1 otherwise panic("out of range")
		box.n = try box.n + 10 otherwise panic("out of range")
	end 'grow'

	function size() returns Tally
		return self.calls
	end 'size'
end 'Counter'

function feed(mutates sink Sink) returns Tally
	var a = Box.create(1)
	sink.grow(a)
	sink.grow(a)
	return a.n
end 'feed'

function main() returns ExitCode
	var counter = Counter.create() as Sink
	let grown = feed(counter)
	print("{grown} {counter.size()}\n")
	return 0
end 'main'
```
```stdout
21 2
```
```exitcode
0
```

<!-- test: isolated-argument-of-a-message-is-moved-and-dropped-once -->
A message handler takes its `isolated` parameter, so the sender gives up the region it sends and the service releases it once.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Sink has stopPolicy Drain
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function take(mutates self, consumes box Box)
		let added = box.n
		self.total = try self.total + added otherwise panic("out of range")
	end 'take'

	export function size() returns Tally
		return self.total
	end 'size'
end 'Sink'

function main() returns ExitCode
	let sink = spawn Sink.create()
	let a = Box.create(3) as Box
	try sink.take(a) otherwise panic("an open mailbox with room takes the send")
	let total = try await sink.size() otherwise 0
	sink.stop()
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: isolated-local-sent-in-a-message-is-moved -->
The handler's `isolated` parameter takes the region out of `a`, so reading `a` after the send is a use of a moved value.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Sink has stopPolicy Drain
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function take(mutates self, consumes box Box)
		let added = box.n
		self.total = try self.total + added otherwise panic("out of range")
	end 'take'
end 'Sink'

function main() returns ExitCode
	let sink = spawn Sink.create()
	let a = Box.create(3) as Box
	try sink.take(a) otherwise panic("an open mailbox with room takes the send")
	let k = a.n
	sink.stop()
	print("{k}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/regions-inferred/isolated-local-sent-in-a-message-is-moved.maxon:29:10: use of moved value 'a': its ownership moved to parameter 'box'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-mutates-function-type-parameter-leaves-the-callers-variable-usable -->
`Grow` declares a `mutates` parameter, so a call through the function value changes the caller's box in place and the caller reads it afterwards.
```maxon
typealias Tally = int(0 to u64.max)
typealias Grow = function(mutates Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function bump(mutates box Box)
	box.n = try box.n + 10 otherwise panic("out of range")
end 'bump'

function feed(grow Grow) returns Tally
	var a = Box.create(1)
	grow(a)
	grow(a)
	return a.n
end 'feed'

function main() returns ExitCode
	print("{feed(bump)}\n")
	return 0
end 'main'
```
```stdout
21
```
```exitcode
0
```

<!-- test: frozen-local-handed-to-a-factory-parameter-that-stores-it-runs -->
`Holder.build` declares `item` `immutable` and keeps it in a frozen field. The factory takes its own reference to what it keeps, and that reference is the frozen data `pinned` names, so a frozen local is accepted.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var held as frozen with Box

	static function build(item frozen with Box) returns Self
		return Self{held: item.clone()}
	end 'build'
end 'Holder'

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	let h = Holder.build(pinned)
	print("{h.held.n} {pinned.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: a-frozen-parameter-is-refused-by-a-plain-field -->
`Holder.create` takes a frozen `Box` and stores it in the plain `held` field, which is another type (E3005).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var held as Box

	static function create(consumes held frozen with Box) returns Self
		return Self{held: held}
	end 'create'
end 'Holder'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	var h = Holder.create(pinned)
	h.held.n = 7
	print("{h.held.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:16:15: cannot assign a value of type 'frozen with Box' to field 'held' of 'Holder', which holds 'Box'
```

<!-- test: a-frozen-argument-is-refused-by-a-consumes-parameter-of-a-factory -->
`Holder.build` takes `item` `consumes` to keep it in a field, so the frozen `pinned` cannot be handed to it (E3197).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var held as Box

	static function build(consumes item Box) returns Self
		return Self{held: item}
	end 'build'
end 'Holder'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	var h = Holder.build(pinned)
	h.held.n = 7
	print("{pinned.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:22:23: the consumes parameter 'item' of 'Holder.build' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-frozen-argument-is-refused-by-a-consumes-parameter-of-a-method -->
`adopt` takes `item` `consumes` to assign it to a field of its receiver, so the frozen `pinned` cannot be handed to it (E3197).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var held as Box

	static function empty() returns Self
		return Self{held: Box.create(0)}
	end 'empty'

	function adopt(mutates self, consumes item Box)
		self.held = item
	end 'adopt'
end 'Holder'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	var h = Holder.empty()
	h.adopt(pinned)
	h.held.n = 7
	print("{pinned.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:27:10: the consumes parameter 'item' of 'Holder.adopt' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-frozen-argument-is-refused-by-a-consumes-parameter-a-relay-hands-on -->
`relay` takes `thing` `consumes` and hands it to `Holder.build`, so the frozen `pinned` is refused at the call of `relay` (E3197).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var held as Box

	static function build(consumes item Box) returns Self
		return Self{held: item}
	end 'build'
end 'Holder'

function relay(consumes thing Box) returns Holder
	return Holder.build(thing)
end 'relay'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	var h = relay(pinned)
	h.held.n = 7
	print("{pinned.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:26:16: the consumes parameter 'thing' of 'relay' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-frozen-argument-is-refused-by-a-consumes-parameter-that-is-pushed -->
`stash` takes `item` `consumes` to push it into an array, so the frozen `pinned` cannot be handed to it (E3197).
```maxon
typealias Tally = int(0 to u64.max)
typealias BoxArray = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function stash(mutates items BoxArray, consumes item Box)
	items.push(item)
end 'stash'

function main() returns ExitCode
	var items = BoxArray.create(0)
	var pinned = freeze(Box.create(1))
	stash(items, item: pinned)
	print("{items.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:20:21: the consumes parameter 'item' of 'stash' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-plain-parameter-is-refused-by-a-frozen-field -->
`Shelf.build` stores `item` in a field of type `frozen with Box`, and a plain `Box` is another type (E3005).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Shelf
	export var held as frozen with Box

	static function build(consumes item Box) returns Self
		return Self{held: item}
	end 'build'
end 'Shelf'

function main() returns ExitCode
	var loose = Box.create(1)
	var s = Shelf.build(loose)
	print("{s.held.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:16:15: cannot assign a value of type 'Box' to field 'held' of 'Shelf', which holds 'frozen with Box'
```

<!-- test: frozen-argument-to-a-parameter-stored-in-an-immutable-field-runs -->
Both stores of `item` into an `immutable` field, the literal and the assignment, make it immutable only, and a frozen record meets that.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Shelf
	export var held as frozen with Box

	static function build(item Box) returns Self
		return Self{held: freeze(item.clone())}
	end 'build'

	function put(mutates self, item Box)
		self.held = freeze(item.clone())
	end 'put'
end 'Shelf'

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	var s = Shelf.build(pinned)
	s.put(pinned)
	print("{s.held.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: consumed-arguments-are-stored-by-a-factory-a-relay-and-a-method -->
`relay` hands `loose` to `Holder.build`, `adopt` takes `other` into the `held` field, and the write through `h.held` reaches the box `other` named; `frozen` is untouched.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var held as Box

	static function build(consumes item Box) returns Self
		return Self{held: item}
	end 'build'

	function adopt(mutates self, consumes item Box)
		self.held = item
	end 'adopt'
end 'Holder'

function relay(consumes thing Box) returns Holder
	return Holder.build(thing)
end 'relay'

function main() returns ExitCode
	let loose = Box.create(1)
	let other = Box.create(2)
	let frozen = freeze(Box.create(3))
	var h = relay(loose)
	h.adopt(other)
	h.held.n = 7
	print("{h.held.n} {frozen.n}\n")
	return 0
end 'main'
```
```stdout
7 3
```
```exitcode
0
```

<!-- test: a-frozen-argument-is-refused-by-the-mutates-parameter-of-an-async-call -->
`bump` takes `item` `mutates`, so the `async` call cannot be given the frozen `pinned`, whose contents are immutable and shared (E3197).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function bump(mutates item Box) returns Tally
	sleep(1)
	item.n = try item.n + 1 otherwise 0
	return item.n
end 'bump'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	let p = async bump(pinned)
	let got = await p
	print("{got} {pinned.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-inferred/a-frozen-argument-is-refused-by-the-mutates-parameter-of-an-async-call.maxon:20:21: the mutates parameter 'item' of 'bump' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-plain-value-in-a-record-literal-is-refused-by-a-frozen-field -->
The record literal stores the plain `local` in `held`, which holds `frozen with Box` (E3005).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Wrong
	export var held as frozen with Box

	static function build() returns Self
		var local = Box.create(1)
		local.n = 2
		return Self{held: local}
	end 'build'
end 'Wrong'

function main() returns ExitCode
	let w = Wrong.build()
	print("{w.held.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:18:15: cannot assign a value of type 'Box' to field 'held' of 'Wrong', which holds 'frozen with Box'
```

<!-- test: a-lent-parameter-is-not-stored-in-a-field-by-a-record-literal -->
`item` is only lent to `build`, so the record literal cannot take it into `held` (E3900).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Vault
	export var held as Box

	static function build(item Box) returns Self
		return Self{held: item}
	end 'build'
end 'Vault'

function main() returns ExitCode
	var shared = Box.create(1)
	var v = Vault.build(shared)
	v.held.n = 5
	print("{shared.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:16:21: 'item' is borrowed, not owned, so it cannot be moved into field 'held'; use 'item.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-frozen-argument-is-refused-by-a-union-payload-constructor -->
`Slot.filled` takes its payload `consumes`, so the frozen `pinned` cannot be built into it (E3197).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	filled(box Box)
	empty
end 'Slot'

function main() returns ExitCode
	var pinned = freeze(Box.create(1))
	var s = Slot.filled(pinned)
	match s 'm'
		filled(b) then print("{b.n}\n")
		empty then print("empty\n")
	end 'm'
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:19:22: the consumes parameter 'box' of 'Slot.filled' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-lent-parameter-is-not-stored-in-a-union-payload -->
`item` is only lent to `wrap`, so `Slot.filled(item)` cannot take it into the payload (E3900).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

union Slot
	filled(box Box)
	empty
end 'Slot'

function wrap(item Box) returns Slot
	return Slot.filled(item)
end 'wrap'

function main() returns ExitCode
	var shared = Box.create(1)
	var s = wrap(shared)
	match s 'm'
		filled(b) then print("{b.n}\n")
		empty then print("empty\n")
	end 'm'
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:18:21: 'item' is borrowed, not owned, so it cannot be moved into field 'box'; use 'item.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-lent-parameter-assigned-to-a-variable-in-a-branch-is-refused -->
`c = p` in one branch moves the lent `p` into the variable `c`, which the call does not own (E3900).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	export var item as Box

	static function create() returns Self
		return Self{item: Box.create(0)}
	end 'create'
end 'Holder'

function bump(p Box, flag bool)
	var h = Holder.create()
	var c = Box.create(1)
	if flag 'useParameter'
		c = p
	end 'useParameter'
	h.item = c
end 'bump'

function main() returns ExitCode
	let shared = Box.create(1)
	bump(shared, flag: true)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:24:7: 'p' is borrowed, not owned, so it cannot be moved into variable 'c'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-lent-parameter-assigned-to-a-variable-in-a-loop-is-refused -->
`e = p` in the body of a loop moves the lent `p` into the variable `e`, which the call does not own (E3900).
```maxon
typealias Tally = int(0 to u64.max)
typealias Boxes = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function edit(p Box, rounds Tally)
	var items = Boxes.create(0)
	var e = Box.create(0)
	var i = 0 as Tally
	while i < rounds 'again'
		items.push(e)
		e = p
		i = i + 1
	end 'again'
end 'edit'

function main() returns ExitCode
	let shared = Box.create(1)
	edit(shared, rounds: 2)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:19:7: 'p' is borrowed, not owned, so it cannot be moved into variable 'e'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-parameter-returned-on-one-path-and-fresh-data-on-another-accepts-a-frozen-argument-for-reading -->
`pick` hands back its parameter on one path and a fresh box on the other, so `p` stays any-capability: a frozen argument is accepted for reading.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(p Box, flag bool) returns Box
	if flag 'useParameter'
		return p.clone()
	end 'useParameter'
	return Box.create(0)
end 'pick'

function main() returns ExitCode
	let frozen = freeze(Box.create(7))
	let r = pick(frozen, flag: true)
	print("{r.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-lent-parameter-returned-in-a-branch-is-refused -->
`return p` in one branch moves the lent `p` into the result, which `pick` does not own (E3900).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(p Box, flag bool) returns Box
	if flag 'useParameter'
		return p
	end 'useParameter'
	return Box.create(0)
end 'pick'

function main() returns ExitCode
	let shared = Box.create(7)
	var r = pick(shared, flag: true)
	r.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:14:10: 'p' is borrowed, not owned, so it cannot be moved into the return value; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-parameter-joined-with-local-data-and-only-read-accepts-a-frozen-argument -->
`c` is `p` on one path and a fresh box on the other, and `total` only reads it, so `p` stays any-capability and a frozen argument is accepted.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function total(p Box, flag bool) returns Tally
	var c = Box.create(1)
	if flag 'useParameter'
		c = p.clone()
	end 'useParameter'
	return c.n
end 'total'

function main() returns ExitCode
	let frozen = freeze(Box.create(7))
	print("{total(frozen, flag: true)} {total(frozen, flag: false)}\n")
	return 0
end 'main'
```
```stdout
7 1
```
```exitcode
0
```

<!-- test: a-conditional-of-a-parameter-and-fresh-data-only-read-accepts-a-frozen-argument -->
The same join spelled as a conditional expression.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function total(p Box, flag bool) returns Tally
	let c = p.clone() if flag else Box.create(1)
	return c.n
end 'total'

function main() returns ExitCode
	let frozen = freeze(Box.create(7))
	print("{total(frozen, flag: true)} {total(frozen, flag: false)}\n")
	return 0
end 'main'
```
```stdout
7 1
```
```exitcode
0
```

<!-- test: a-try-otherwise-of-local-data-and-a-parameter-returned-accepts-a-frozen-argument-for-reading -->
`pick` hands back an element of a local array or, when it is empty, its parameter, so a frozen argument is accepted and the result is read-only.

```maxon
typealias Tally = int(0 to u64.max)

typealias Boxes = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(p Box) returns Box
	let spare = Boxes.create(0)
	return (try spare.first() otherwise p).clone()
end 'pick'

function main() returns ExitCode
	let frozen = freeze(Box.create(7))
	let r = pick(frozen)
	print("{r.n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-consumed-parameter-returned-in-a-conditional-is-written-through-by-the-caller -->
`pick` takes `p` whole, so the conditional returns it or a fresh box, and the caller writes the result it was handed; `mine` is no longer the caller's to read.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(consumes p Box, flag bool) returns Box
	return p if flag else Box.create(0)
end 'pick'

function main() returns ExitCode
	let mine = Box.create(1)
	var r = pick(mine, flag: true)
	r.n = 5
	print("{r.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-conditional-of-a-lent-parameter-and-fresh-data-is-not-handed-to-a-writer -->
`p if flag else Box.create(1)` moves the lent `p` into a conditional result (E3900), and a conditional is not a place for the `mutates` parameter of `grow` (E2013).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function grow(mutates b Box)
	b.n = try b.n + 1 otherwise 0
end 'grow'

function bump(p Box, flag bool)
	grow(p if flag else Box.create(1))
end 'bump'

function main() returns ExitCode
	var shared = Box.create(1)
	bump(shared, flag: true)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:17:7: 'p' is borrowed, not owned, so it cannot be moved into the result of a conditional or match; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:17:9: the 'mutates' parameter 'b' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: a-join-of-two-consumed-parameters-is-returned-whole-and-written-through -->
`pick` takes both boxes whole and returns the one the flag chooses, and the caller writes what it was handed.
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(consumes a Box, consumes b Box, flag bool) returns Box
	var c = a
	if flag 'useSecond'
		c = b
	end 'useSecond'
	return c
end 'pick'

function main() returns ExitCode
	let first = Box.create(1)
	let second = Box.create(2)
	var r = pick(first, b: second, flag: true)
	r.n = 5
	print("{r.n}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-join-of-two-parameters-only-read-accepts-frozen-arguments -->
`total` only reads the join, so both parameters stay any-capability and frozen arguments are accepted.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function total(a Box, b Box, flag bool) returns Tally
	var c = a.clone()
	if flag 'useSecond'
		c = b.clone()
	end 'useSecond'
	return c.n
end 'total'

function main() returns ExitCode
	let first = freeze(Box.create(1))
	let second = freeze(Box.create(2))
	print("{total(first, b: second, flag: true)} {total(first, b: second, flag: false)}\n")
	return 0
end 'main'
```
```stdout
2 1
```
```exitcode
0
```

<!-- test: a-frozen-value-is-refused-by-an-element-of-a-plain-tuple -->
The tuple type `(Box, Box)` holds plain records, so assigning a tuple whose first item is the frozen `pinned` is another type (E3005).
```maxon
typealias Tally = int(0 to u64.max)
typealias BoxPair = (Box, Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	var pair = (Box.create(0), Box.create(1)) as BoxPair
	pair = (pinned, Box.create(1))
	pair.0.n = 5
	print("{pinned.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:16:10: cannot assign a value of type 'frozen with Box' to element 0 of tuple (Box, Box), which holds 'Box'
```

<!-- test: a-frozen-value-is-refused-by-a-value-of-a-plain-map -->
The map holds plain `Box` values, so a map literal whose value is the frozen `pinned` is another type (E3005).
```maxon
typealias Tally = int(0 to u64.max)
typealias BoxMap = Map with String, Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	var m = ["k": Box.create(0)] as BoxMap
	m = ["k": pinned]
	print("{pinned.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:16:12: argument type mismatch for 'value': expected 'Box', got 'frozen with Box'
```

<!-- test: a-frozen-argument-is-refused-by-the-consumes-parameter-of-a-generic-push -->
`Stack.push` takes `item` `consumes` to keep it in its array, so the frozen `pinned` cannot be handed to `BoxStack.push` (E3197).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, consumes item T)
		self.items.push(item)
	end 'push'

	function size() returns Tally
		return self.items.count()
	end 'size'
end 'Stack'

typealias BoxStack = Stack with Box

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	var stack = BoxStack.create()
	stack.push(pinned)
	print("{stack.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:34:13: the consumes parameter 'item' of '(Stack with T).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-join-of-two-lent-parameters-moved-into-a-variable-is-refused -->
`var c = a` and `c = b` each move a lent parameter into the variable `c`, which `pick` does not own, so neither is returned through it (E3900).
```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function pick(a Box, b Box, flag bool) returns Box
	var c = a
	if flag 'useSecond'
		c = b
	end 'useSecond'
	return c
end 'pick'

function main() returns ExitCode
	let first = Box.create(1)
	let second = Box.create(2)
	var r = pick(first, b: second, flag: true)
	r.n = 5
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:13:10: 'a' is borrowed, not owned, so it cannot be moved into variable 'c'; use 'a.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:15:7: 'b' is borrowed, not owned, so it cannot be moved into variable 'c'; use 'b.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-frozen-array-is-refused-by-the-consumes-parameter-a-holder-keeps -->
`Holder.over` takes `items` `consumes` to keep the array in a field, so the frozen array `frozen` cannot be handed to it, and `bump` never runs on it (E3197).
```maxon
typealias Tally = int(0 to u64.max)
typealias Boxes = Array with Box

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	var items as Boxes

	static function over(consumes items Boxes) returns Self
		return Self{items: items}
	end 'over'

	function bump(mutates self)
		try self.items.set(0, value: Box.create(5)) otherwise panic("the holder has a box")
	end 'bump'
end 'Holder'

function oneBox() returns Boxes
	var raw = Boxes.create(0)
	raw.push(Box.create(1))
	return raw
end 'oneBox'

function main() returns ExitCode
	let frozen = freeze(oneBox())
	var holder = Holder.over(frozen)
	holder.bump()
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:33:27: the consumes parameter 'items' of 'Holder.over' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```
