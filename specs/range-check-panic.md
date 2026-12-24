---
feature: range-check-panic
status: experimental
keywords: [range, typealias, panic, runtime, bounds check]
category: runtime
---

# Range Check Panic

## Documentation

A ranged typealias binds every value that meets it. Wherever a value reaches a place declared with
one — a **call argument**, a `return`, a **struct-literal field**, a **field store**, a field's
**declared default**, an **array element**, a **rebind** of a ranged `var`, global or static, an
explicit `as` — the declared bounds are enforced, and what enforces them depends on what the compiler
can prove about the value:

- **The value is known at compile time** — it traces back to a literal, or to a constants-enum case's
  raw value — and it is outside the range: **E3005**, naming the value, the type and its bounds. This
  applies at **every** position above. A program that provably violates a range never gets built.
- **The value is of another alias, or a range, that the destination does not hold**: **E3005** at the
  place where it lands ("'Wide' does not hold every value of 'Loose'"), such as a field store.
- **The value is computed and the compiler cannot prove it inside**: **E3057** where it lands
  ("the value may not fit Percent", or "the result of '*' may be above the maximum of Percent" for an
  operation). The author rules the failure out with an `if` the compiler can read, or handles it with
  `try`; a failing `try v as Percent otherwise ...` takes its `otherwise` at run time.
- **The compiler can prove the value inside**: nothing is written, and a `try` there is **E3944**.

### Example

```text
typealias Percent = int(0 to 100)

function clamp(x Percent) returns Percent
    return x
end 'clamp'
```

`clamp(101)` is refused at compile time — the 101 is right there. `clamp(one * 101)` over a `Percent`
named `one` is refused where the call stands, at the multiplication:

```text
error E3057: the result of '*' may be above the maximum of Percent, 100; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

### A call argument is checked at the call

An argument is refused where the call is written, whatever the callee does with it and whether or not its
body reads the parameter, so no value outside a parameter's range reaches the callee. A call through a
function value has no callee name at the call site, and a computed argument to it is refused on the same
terms. The same value reaching a `return`, a struct-literal field or an array element is refused at that
place instead.

⚠ **An array element's alias is the instance's declared element type**, so a value that carries no alias of
its own (`-loose()` over a `Loose` whose range is not inside `Wide`) is refused at the `push` that stores
it, and a value of another named alias is E3005 there.

⚠ **A slot nothing wrote crosses no door at all**, so it is refused where it would be made: `Array.resize`,
`__ManagedMemory.setLength` and `FixedArray.create` expose zero-initialized slots, and over an element whose range
excludes zero each of them is **E3106** at compile time. `safety.md`'s
`error.resize-cannot-expose-a-zero-to-a-non-zero-alias`, `array-slots.md`'s
`error.set-length-cannot-publish-slots-of-an-element-that-excludes-zero` and `arrays.md`'s
`error.a-fixed-array-cannot-hold-an-alias-that-excludes-zero` pin the three.

### ⭐ A `return` of a parameter needs nothing, and every other `return` is checked

In `function f(x T) returns T … return x` the returned value is the parameter, in the range the parameter
promises, so the `return` is accepted as it stands. Everything else a `return` hands back is checked
against the function's alias: a value of a wider alias, a reassigned copy of the parameter, a computed value
or a call's result is refused at the `return` when the compiler cannot prove it inside (**E3057**), and a
`return` inside a branch is covered by the parameter's promise as much as one at the end.

### ⭐⭐ A value the destination PROVABLY ADMITS needs no `try`

A `Byte = int(0 to u8.max)` cast to `ExitCode` cannot be outside `ExitCode`'s range on **any** target —
`int(0 to u32.max)` on Windows *strictly* contains `0 to 255`, and `int(0 to 255)` on Linux, macOS and
WASI *is* `0 to 255`, which is contained in itself. The cast is REQUIRED — a `Byte` is not an `ExitCode`,
and `as` is the one door between two aliases (`nominal-typealias.md`) — and it cannot fail, so it takes
no `try`: the containment is a **proof** that the source range lies inside the destination.

**The rule is the containment relation and nothing else** — a value whose declared range is inside the
destination's needs nothing — and every door asks it: a `return`, an explicit `as`, a struct-literal field,
a field store, a field's declared default, an array element, a rebind.

- **A source that names no alias proves nothing**: an unnamed number, a folded literal, a `trunc` result.
- **Equal ranges are contained.** `returns ExitCode` returning an `ExitCode` call result needs nothing.
- **Anything else is refused** (**E3057**) until a `try` or an `if` rules the failure out.

### ⛔⛔ A check belongs to the path its site is on — and a ternary's TRUE ARM is its own path

A cast in a branch that is not taken does not run: `(try i as Small otherwise 42) if flag else 7` is `7`
for an out-of-range `i` with `flag` FALSE, and the cast of the selected arm fails into its `otherwise` with
`flag` TRUE. A value COMPUTED in the arm (`(i + 1) as Small`) is computed only when the arm is selected,
so the arm that is not selected never computes it. Both halves are pinned below.

### An operation on a full unsigned alias is checked where it is computed

Every 64-bit pattern is a value of `int(0 to u64.max)`, so a wrapped difference is a perfectly good pattern
(`2 - 3` reads as `u64.max`) and no later door can tell it from a real count: `+` is checked for a carry out
of bit 63, `-` for a borrow, and `*` for a nonzero high word of the 128-bit product. The check is on the
operation, whatever the compiler knows about its operands, and a failure goes into the `try` around it.
An order the compiler can read (`a >= b` for `a - b`, `i < n` for `i + 1`) rules the failure out inside the
arm it holds in, and nowhere else: it ends with the branch that established it, a rewrite of an operand
voids it, and a disjunction or a conditional exit establishes none.

## Tests

<!-- test: range-check-panic.error.a-computed-argument-above-the-maximum-is-refused -->
A computed argument is checked where the call stands: `one * 101` may be above `Percent`'s maximum, so the call is
refused (`E3057`) and no value outside the range reaches `clamp`. The cast that builds `one` is itself a value that may
not fit, so it carries its `try`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Percent = int(0 to 100)

function clamp(x Percent) returns Percent
	return x
end 'clamp'

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	let one = try opaque(1) as Percent otherwise panic("out of range")
	return clamp(one * 101) as ExitCode
end 'main'
```
```maxoncstderr
error E3057: <fragment>:16:19: the result of '*' may be above the maximum of Percent, 100; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: range-check-panic.in-range -->
The half that must keep working: an in-range argument is accepted and returns normally, and the `return` of the
parameter itself needs nothing. See the Documentation above.
```maxon
typealias SmallInt = int(0 to 10)

function check(x SmallInt) returns SmallInt
	return x
end 'check'

function main() returns ExitCode
	return check(5)
end 'main'
```
```exitcode
5
```

<!-- test: range-check-panic.error.literal-argument -->
The compile-time half at a call argument. `clamp(101)` never reaches a runtime check because it never builds.
```maxon
typealias Percent = int(0 to 100)

function clamp(x Percent) returns Percent
	return x
end 'clamp'

function main() returns ExitCode
	return clamp(101)
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/range-check-panic.error.literal-argument.maxon:9:9: Value 101 is outside the range of 'Percent' (int(0 to 100))
```

<!-- test: range-check-panic.error.literal-argument-through-interface -->
And through an interface-typed receiver, where the interface's declared parameter is the range the literal must fit.
```maxon
typealias ByteCount = int(1 to 8)

typealias Address = int(0 to 4096)

interface Backend
	function readMemory(address Address, bytes ByteCount) returns ByteCount
end 'Backend'

type Ram implements Backend
	let base as Address

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function readMemory(address Address, bytes ByteCount) returns ByteCount
		if address == self.base 'start'
			return bytes
		end 'start'
		return 1
	end 'readMemory'
end 'Ram'

type Debugger
	let backend as Backend

	static function create() returns Self
		return Self{backend: Ram.create()}
	end 'create'

	function readWide(address Address) returns ByteCount
		return self.backend.readMemory(address, bytes: 9)
	end 'readWide'
end 'Debugger'

function main() returns ExitCode
	let debugger = Debugger.create()
	return debugger.readWide(0)
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/range-check-panic.error.literal-argument-through-interface.maxon:33:23: Value 9 is outside the range of 'ByteCount' (int(1 to 8))
```

<!-- test: range-check-panic.witness-literal-argument-to-an-associated-type-is-not-checked-against-a-same-named-alias -->
A literal argument at a parameter written as an associated type is checked against the conformer's binding, not against an unrelated alias that happens to share the associated type's name.
```maxon
// --- file: a.maxon
typealias Integer = int(i64.min to i64.max)

interface Accumulator uses Item
	function add(item Item) returns Integer
end 'Accumulator'

type IntSum implements Accumulator with Integer
	let sum as Integer

	function add(item Integer) returns Integer
		return try sum + item otherwise panic("out of range")
	end 'add'

	static function create(sum Integer) returns Self
		return Self{sum: sum}
	end 'create'
end 'IntSum'

typealias IntAccumulator = Accumulator with Integer

function addNine(acc IntAccumulator) returns Integer
	return acc.add(9)
end 'addNine'

function main() returns ExitCode
	if b.isEmpty() 'empty'
		print("{addNine(IntSum.create(0))}\n")
		return 0
	end 'empty'
	return 1
end 'main'

// --- file: b/b.maxon
typealias Item = int(0 to 3)

export function isEmpty() returns bool
	let count = 0 as Item
	return count == 0
end 'isEmpty'
```
```exitcode
0
```
```stdout
9
```

<!-- test: range-check-panic.witness-literal-argument-checks-the-interface-files-alias -->
A literal argument through an interface-typed receiver is checked against the alias the interface's own file declares, not against an unmarked alias of the same name in another directory.
```maxon
// --- file: a.maxon
typealias Item = int(0 to 100)

interface Store
	function put(item Item) returns Item
end 'Store'

type Shelf implements Store
	let base as Item

	static function create() returns Self
		return Self{base: 0}
	end 'create'

	function put(item Item) returns Item
		if item > self.base 'above'
			return item
		end 'above'
		return self.base
	end 'put'
end 'Shelf'

type Holder
	let store as Store

	static function create() returns Self
		return Self{store: Shelf.create()}
	end 'create'

	function stock() returns Item
		return self.store.put(50)
	end 'stock'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create()
	if holder.stock() == 50 and z.tiny() 'stocked'
		return 0
	end 'stocked'
	return 1
end 'main'

// --- file: z/z.maxon
typealias Item = int(0 to 3)

export function tiny() returns bool
	let one = 1 as Item
	return one == 1
end 'tiny'
```
```exitcode
0
```

<!-- test: range-check-panic.error.an-exported-field-of-a-file-private-alias-is-refused -->
Two unmarked `Item` aliases coexist in two directories. A literal stored to `Box.item` from another file would have to be checked against the alias the field was declared with, and the field is refused where it is declared: an exported field cannot be typed by an unmarked alias.
```maxon
// --- file: a/a.maxon
typealias Item = int(0 to 255)

export type Box
	export var item as Item

	export static function create() returns Self
		return Self{item: 0}
	end 'create'
end 'Box'

// --- file: main.maxon
typealias Item = int(0 to 200)

function main() returns ExitCode
	let floor = 0 as Item
	var b = a.Box.create()
	b.item = 250
	if floor == 0 'stored'
		return b.item
	end 'stored'
	return 1
end 'main'
```
```maxoncstderr
error E3167: a/specs/range-check-panic/range-check-panic.error.an-exported-field-of-a-file-private-alias-is-refused.maxon:6:21: exported field 'a.Box.item' names unexported typealias 'Item' in its type
```

<!-- test: range-check-panic.witness-literal-argument-to-a-base-interfaces-associated-type -->
A literal argument at a base interface's associated-type parameter, dispatched through the derived interface, is checked against the conformer's binding, not against an alias that shares the associated type's name.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Item = int(0 to 3)

interface Source uses Item
	function take(item Item) returns Item
end 'Source'

interface Sink uses Item extends Source with Item
	function extra() returns Integer
end 'Sink'

type Keeper implements Sink with Integer
	let base as Integer

	function take(item Integer) returns Integer
		return try self.base + item otherwise panic("out of range")
	end 'take'

	function extra() returns Integer
		return 1
	end 'extra'

	static function create() returns Self
		return Self{base: 0}
	end 'create'
end 'Keeper'

typealias IntSink = Sink with Integer

function useIt(t IntSink) returns Integer
	let taken = t.take(50)
	return taken
end 'useIt'

function small() returns bool
	let one = 1 as Item
	return one == 1
end 'small'

function main() returns ExitCode
	if useIt(Keeper.create()) == 50 and small() 'taken'
		return 0
	end 'taken'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: range-check-panic.error.an-interface-result-returned-as-another-files-alias-is-refused -->
An interface call's result is typed by the interface file's alias, so returning it where another file's alias is declared converts between two aliases, and the conversion that may not fit is refused (`E3057`).
```maxon
// --- file: a.maxon
typealias Fill = int(0 to 100)

interface Gauge
	function read() returns Fill
end 'Gauge'

type Tank implements Gauge
	let fill as Fill

	static function create() returns Self
		return Self{fill: 90}
	end 'create'

	function read() returns Fill
		return self.fill
	end 'read'
end 'Tank'

function makeTank() returns Gauge
	return Tank.create()
end 'makeTank'

// --- file: z.maxon
typealias Level = int(0 to 3)

function relay(g Gauge) returns Level
	return g.read()
end 'relay'

function main() returns ExitCode
	return relay(makeTank())
end 'main'
```
```maxoncstderr
error E3057: <fragment>:29:15: the value may not fit Level (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: range-check-panic.error.a-cast-to-an-alias-beside-a-same-named-type-names-it-as-its-file-spells-it -->
A file's own alias that shares its name with another directory's unmarked type is named in the diagnostic exactly
as the file writes it.
```maxon
// --- file: a/t.maxon
type Score
	export let v as ExitCode

	static function make() returns Score
		return Score{v: 0}
	end 'make'
end 'Score'

export function scoreBase() returns ExitCode
	return Score.make().v
end 'scoreBase'

// --- file: app/main.maxon
typealias Signed = int(i64.min to i64.max)

typealias Score = int(0 to 10)

function launder(n Signed) returns Signed
	return n
end 'launder'

function narrow(v Signed) returns Score
	return v as Score
end 'narrow'

function main() returns ExitCode
	print("{narrow(launder(11))} {a.scoreBase()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: app/<fragment>:25:11: the value may not fit Score (0 to 10); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: range-check-panic.a-cast-to-the-library-alias-beside-an-authors-type-resolves-to-the-library -->
The library's `ElementIndex` beside an author's enum of that name is the one `stdlib.ElementIndex` names: `-1` is no library index, so the cast fails into its `otherwise`.
```maxon
// --- file: a/e.maxon
export enum ElementIndex
	below = -5
	above = 7
end 'ElementIndex'

// --- file: app/main.maxon
typealias Signed = int(i64.min to i64.max)

function launder(n Signed) returns Signed
	return n
end 'launder'

function main() returns ExitCode
	let arr = [10, 20, 30]
	let index = try launder(a.ElementIndex.above.rawValue - 8) as stdlib.ElementIndex otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	let val = try arr.get(index) otherwise panic("a library index")
	print("{val}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

<!-- test: range-check-panic.error.a-hash-result-returned-as-a-same-named-alias-is-refused -->
`hash()` returns the standard library's `HashValue`; returning it where the file declares its own `HashValue` converts between two aliases, and the conversion that may not fit is refused (`E3057`).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias HashValue = int(0 to 3)

function h(x Integer) returns HashValue
	return x.hash()
end 'h'

function main() returns ExitCode
	return h(12345)
end 'main'
```
```maxoncstderr
error E3057: <fragment>:7:15: the value may not fit HashValue (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: range-check-panic.error.literal-cast-to-inner-alias -->
A literal cast to an alias declared inside an extension body is checked against that alias's range.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

extension Array
	typealias Level = int(0 to 64)

	function topLevel() returns Level
		let top = 100 as Level
		return top
	end 'topLevel'
end 'Array'

function main() returns ExitCode
	let values = IntegerArray.create(0)
	return values.topLevel()
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:17: Value 100 is outside the range of 'Array.Level' (int(0 to 64))
```

<!-- test: range-check-panic.a-nested-full-unsigned-alias-parameter-admits-its-top-value -->
A full-unsigned alias declared inside an extension body admits `u64.max` at a direct call, as a file-scope one does.
```maxon
typealias Integer = int(i64.min to i64.max)

type Meter
	let reading as Integer

	static function create() returns Self
		return Self{reading: 0}
	end 'create'

	function raw() returns Integer
		return self.reading
	end 'raw'
end 'Meter'

extension Meter
	typealias Wide = int(0 to u64.max)

	function take(w Wide) returns bool
		return w == u64.max
	end 'take'
end 'Meter'

function main() returns ExitCode
	let meter = Meter.create()
	if meter.take(u64.max) and meter.raw() == 0 'top'
		return 0
	end 'top'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: range-check-panic.a-nested-full-unsigned-alias-parameter-through-an-interface-takes-a-large-unsigned-word -->
A large unsigned word reaches a full-unsigned nested-alias parameter through an interface: the call site checks the argument, and the conformer takes no sign test at its entry.
```maxon
typealias Integer = int(i64.min to i64.max)

type Meter
	let reading as Integer

	static function create() returns Self
		return Self{reading: 0}
	end 'create'

	function raw() returns Integer
		return self.reading
	end 'raw'
end 'Meter'

extension Meter
	typealias Wide = int(0 to u64.max)
end 'Meter'

interface Taker
	function take(w Meter.Wide) returns bool
end 'Taker'

extension Meter implements Taker
	function take(w Meter.Wide) returns bool
		return w == u64.max
	end 'take'
end 'Meter'

function drive(t Taker) returns bool
	return t.take(u64.max)
end 'drive'

function main() returns ExitCode
	let meter = Meter.create()
	if drive(meter) and meter.raw() == 0 'top'
		return 0
	end 'top'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: range-check-panic.error.a-nested-alias-index-of-a-generic-type-is-checked -->
A generic type declares its `get` index as an alias nested in its body, and an out-of-range literal index is refused against that
alias.
```maxon
typealias Num = int(0 to 1000)

type Shelf uses Element where Element implements Copyable
	typealias Idx = int(0 to 9)
	typealias Items = Array with Element
	var held as Items

	static function create() returns Self
		return Self{held: Items.create(0)}
	end 'create'

	function put(mutates self, value Element)
		self.held.push(value.clone())
	end 'put'

	function get(index Idx) returns Element throws ArrayError
		return (try held.get(index as ElementIndex)).clone()
	end 'get'
end 'Shelf'

typealias NumShelf = Shelf with Num

function main() returns ExitCode
	var a = NumShelf.create()
	a.put(7)
	let v = try a.get(-1) otherwise 0
	print("{v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:27:16: Value -1 is outside the range of 'Shelf.Idx' (int(0 to 9))
```

<!-- test: range-check-panic.an-inner-alias-cast-fails-for-a-value-outside-it -->
A runtime value cast to an alias declared inside an extension body is checked against that alias's range: `100` is not a `Level`, so the cast fails into its `otherwise`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Meter
	let scale as Integer

	static function create() returns Self
		return Self{scale: 100}
	end 'create'

	function scaleOf() returns Integer
		return self.scale
	end 'scaleOf'
end 'Meter'

extension Meter
	typealias Level = int(0 to 64)

	function level() returns Level throws ArithmeticError
		return try self.scaleOf() as Level
	end 'level'
end 'Meter'

function main() returns ExitCode
	let meter = Meter.create()
	let level = try meter.level() otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	print("{level}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused
```

<!-- test: range-check-panic.error.literal-float-field-out-of-range -->
A float literal at a struct-literal field is checked against the field's float range.
```maxon
typealias Real = float(0.0 to 100.0)

type Gauge
	let level as Real

	static function create() returns Self
		return Self{level: 150.0}
	end 'create'

	function value() returns Real
		return self.level
	end 'value'
end 'Gauge'

function main() returns ExitCode
	let gauge = Gauge.create()
	return try trunc(gauge.value()) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/range-check-panic.error.literal-float-field-out-of-range.maxon:8:15: Value 150 is outside the range of 'Real' (float(0 to 100))
```

<!-- test: range-check-panic.error.literal-struct-field -->
And at a struct-literal field, which is the same rule at a different place.
```maxon
typealias Percent = int(0 to 100)

type Reading
	export var pct as Percent

	static function create() returns Self
		return Self{pct: 101}
	end 'create'
end 'Reading'

function main() returns ExitCode
	let r = Reading.create()
	return r.pct
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/range-check-panic.error.literal-struct-field.maxon:8:15: Value 101 is outside the range of 'Percent' (int(0 to 100))
```

<!-- test: range-check-panic.full-range-argument-gains-no-guard -->
⭐ **THE CONTROL THAT KEEPS THE COST HONEST.** `Integer` spans the whole of `i64`, so it forbids
nothing — and a parameter that promises nothing asks nothing of its argument: any `Integer` is accepted at
the call, and only the `+` inside carries a `try`.
```maxon
typealias Integer = int(i64.min to i64.max)

function passthrough(n Integer) returns Integer
	return try n + 1 otherwise panic("out of range")
end 'passthrough'

function main() returns ExitCode
	return try passthrough(6) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: range-check-panic.float-argument -->
⭐ A narrowed FLOAT parameter is checked on exactly the same terms as an integer one. The loop counter here is
the literal 2, so `i * 1.0` is a float whose interval is `[2.0, 2.0]`, and the argument is refused where it is
written, at the call.
```maxon
typealias Ratio = float(0.0 to 1.0)

function scale(r Ratio) returns Real
	return r * 100.0
end 'scale'

function main() returns ExitCode
	for i in 2 upto 3 'each'
		let big = i * 1.0
		return trunc(scale(big))
	end 'each'
	return 0
end 'main'

typealias Real = float(f64.min to f64.max)
```
```maxoncstderr
error E3005: specs/range-check-panic/range-check-panic.float-argument.maxon:11:16: argument type mismatch for 'r': expected 'Ratio', got 'FullRangeFloat' — 'Ratio' does not hold every value of 'FullRangeFloat': cast it with 'as Ratio', which fails or converts a value outside 'Ratio', or give it a type that 'Ratio' holds
```

<!-- test: range-check-panic.error.a-float-argument-that-may-not-fit-the-parameter-is-refused -->
⭐ A narrowed FLOAT parameter is refused on the same terms as an integer one: `half * 4.0` is an operation over a float, so it is the full range of floats, and `Ratio` does not hold every value of it.
```maxon
typealias Ratio = float(0.0 to 1.0)

function scale(r Ratio) returns Real
	return r * 100.0
end 'scale'

function main() returns ExitCode
	let half = 0.5 as Ratio
	let big = half * 4.0
	return trunc(scale(big))
end 'main'

typealias Real = float(f64.min to f64.max)
```
```maxoncstderr
error E3005: <fragment>:11:15: argument type mismatch for 'r': expected 'Ratio', got 'FullRangeFloat' — 'Ratio' does not hold every value of 'FullRangeFloat': cast it with 'as Ratio', which fails or converts a value outside 'Ratio', or give it a type that 'Ratio' holds
```

<!-- test: range-check-panic.error.literal-argument-into-a-divisor -->
⭐ **A KNOWN VALUE IS REFUSED BY NAME.** `divide`'s `by` excludes `0`, and a literal argument is refused with
E3005 at the line that wrote the `0`, naming the value, the type and its bounds. A computed argument is
refused with E3057 at the same place.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

function divide(a Integer, by NonZero) returns Integer
	return try ((a as NonZero) / by) as Integer otherwise panic("out of range")
end 'divide'

function main() returns ExitCode
	return divide(10, by: 0)
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/range-check-panic.error.literal-argument-into-a-divisor.maxon:11:9: Value 0 is outside the range of 'NonZero' (int(1 to 9223372036854775807))
```

<!-- test: range-check-panic.error.a-computed-argument-through-a-function-value-that-may-not-fit-is-refused -->
⭐⭐ A call through a function VALUE has no callee name at the call site, and it is refused on the same terms as any other call: `apply` passes `b - b` — a `NonZero` by name, and a difference that may be below `NonZero`'s minimum — through `f`, so the call is refused where it stands (`E3057`).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

typealias DivFn = function(Integer, NonZero) returns Integer

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function divide(a Integer, b NonZero) returns Integer
	return ((try a as NonZero otherwise panic("out of range")) / b) as Integer
end 'divide'

function apply(f DivFn, a Integer, b NonZero) returns Integer
	return f(a, b - b)
end 'apply'

function main() returns ExitCode
	let fn = divide
	let one = try opaque(1) as NonZero otherwise panic("out of range")
	print("{apply(fn, a: 10, b: one)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:17:16: the result of '-' may be below the minimum of NonZero, 1; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```


<!-- test: range-check-panic.error.a-reassigned-return-value-that-may-not-fit-is-refused -->
⚠ **THE RETURNED VALUE IS NOT THE PARAMETER ANY MORE.** `y` starts as `x` and is then REASSIGNED to the call's result cast to `SmallInt`, and that cast may not fit, so it is refused where it is written (`E3057`).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias SmallInt = int(0 to 10)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function check(x SmallInt) returns SmallInt
	var y = x
	y = opaque(99) as SmallInt
	return y
end 'check'

function main() returns ExitCode
	return check(5)
end 'main'
```
```maxoncstderr
error E3057: <fragment>:12:17: the value may not fit SmallInt (0 to 10); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```


<!-- test: range-check-panic.error.a-return-of-a-wider-alias-that-may-not-fit-is-refused -->
⚠ **SAME VALUE, DIFFERENT ALIAS.** `x` is a `Wide` and the return declares a `Narrow`: the value may not fit, and the return is refused (`E3057`).
```maxon
typealias Wide = int(0 to 100)

typealias Narrow = int(0 to 10)

function narrow(x Wide) returns Narrow
	return x
end 'narrow'

function main() returns ExitCode
	return narrow(50)
end 'main'
```
```maxoncstderr
error E3057: <fragment>:7:9: the value may not fit Narrow (0 to 10); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```


<!-- test: range-check-panic.error.a-returned-product-that-may-not-fit-is-refused -->
⚠ **THE VALUE NEVER WAS THE PARAMETER.** `x * 3` is a product: the parameter it was computed FROM is in range, and the result may not be, so the return is refused (`E3057`).
```maxon
typealias SmallInt = int(0 to 10)

function grow(x SmallInt) returns SmallInt
	return x * 3
end 'grow'

function main() returns ExitCode
	return grow(5)
end 'main'
```
```maxoncstderr
error E3057: <fragment>:5:11: the result of '*' may be above the maximum of SmallInt, 10; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```


<!-- test: range-check-panic.return-of-a-second-ranged-parameter-is-covered-by-its-entry-guard -->
⭐ **THE PARAMETER'S PROMISE, and the case that says it keys on the VALUE.** `pick` returns its SECOND ranged
parameter, so a rule that asked "does this function have a ranged parameter" and a rule that
asked "is this value parameter 0" would both answer differently from the right one: the value returned is
`b`, a `SmallInt` by its own promise, and the `return` needs nothing.
```maxon
typealias SmallInt = int(0 to 10)

function pick(_ SmallInt, b SmallInt) returns SmallInt
	return b
end 'pick'

function main() returns ExitCode
	return pick(1, b: 7)
end 'main'
```
```exitcode
7
```


<!-- test: range-check-panic.a-contained-return-emits-no-guard -->
⭐ **THE CONTAINED RETURN.** `pick` returns a `Byte`, `main` returns an `ExitCode`, and `int(0 to 255)` is
inside `ExitCode`'s range on every target — strictly, under Windows' `int(0 to u32.max)`; as an equal
range, under the `int(0 to 255)` Linux, macOS and WASI carry — so the `as ExitCode` that `main`'s
`return` owes needs no `try` on any of them. `pick` does carry one: the `Integer` it computes from is NOT
inside `Byte`.
```maxon
typealias Byte = int(0 to u8.max)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function pick() returns Byte
	return try opaque(7) as Byte otherwise panic("out of range")
end 'pick'

function main() returns ExitCode
	return pick()
end 'main'
```
```exitcode
7
```


<!-- test: range-check-panic.an-identical-range-return-emits-no-guard -->
The boundary of the rule: the two ranges are the SAME range, which is contained in itself, so a `main`
that returns an `ExitCode`-returning call needs nothing.
The rule is containment, so it does not care *which* range `ExitCode` carries on the target — only that
the two ends of the `return` name the same one.
```maxon
function code() returns ExitCode
	return 7
end 'code'

function main() returns ExitCode
	return code()
end 'main'
```
```exitcode
7
```


<!-- test: range-check-panic.error.a-returned-call-result-that-may-not-fit-its-alias-is-refused -->
⚠ A call's result of a bare integer type may not fit the alias the function returns: `300` is outside `Byte`, and the return is refused (`E3057`), so the `ExitCode` of `main` never gets a value at all.
```maxon
typealias Byte = int(0 to u8.max)

typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function pick() returns Byte
	return opaque(300)
end 'pick'

function main() returns ExitCode
	return pick()
end 'main'
```
```maxoncstderr
error E3057: <fragment>:11:15: the value may not fit Byte (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```


<!-- test: range-check-panic.a-contained-field-store-and-element-store-emit-no-guard -->
⭐ **THE OTHER DOORS ASK THE SAME QUESTION** — a field store and an
array-element store take no `as`. `Small` is inside `Wide` at
both, and the two `return`s that hand a `Wide` back through a `returns Wide` are contained as well: no
`try` is written anywhere.
```maxon
typealias Small = int(0 to 100)

typealias Wide = int(0 to 1000)

typealias Wides = Array with Wide

type Box
	export var v as Wide

	static function create() returns Box
		return Self{v: 1}
	end 'create'
end 'Box'

function small() returns Small
	return 5
end 'small'

function fieldStore() returns Wide
	var b = Box.create()
	b.v = small() as Wide
	return b.v
end 'fieldStore'

function elementStore() returns Wide
	var a = Wides.create(0)
	a.push(small() as Wide)
	return a.get(0)
end 'elementStore'

function main() returns ExitCode
	print("f={fieldStore()} e={elementStore()}\n")
	return 0
end 'main'
```
```stdout
f=5 e=5
```


<!-- test: error.a-store-of-a-wider-alias-into-a-field-is-refused -->
⚠ The negative control for the field door: `Loose` is not inside `Wide`, so the store is refused where it is written (`E3005`), and `1001` never reaches the field.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Loose = int(0 to 2000)

typealias Wide = int(0 to 1000)

type Box
	export var v as Wide

	static function create() returns Box
		return Self{v: 1}
	end 'create'
end 'Box'

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function loose() returns Loose
	return try opaque(1001) as Loose otherwise panic("out of range")
end 'loose'

function main() returns ExitCode
	var b = Box.create()
	b.v = loose()
	print("v={b.v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:26:4: cannot assign a value of type 'Loose' to field 'v' of 'Box', which holds 'Wide' — 'Wide' does not hold every value of 'Loose': cast it with 'as Wide', which fails or converts a value outside 'Wide', or give it a type that 'Wide' holds
```


<!-- test: error.a-negated-value-pushed-into-a-narrower-array-is-refused -->
⚠ The negative control for the array-element door. The pushed value carries no alias (`-loose()`, whose range `0 to 2000` is not inside `Wide`), because a value of another named alias is E3005 at the `push` and a value cast `as Wide` is checked at the cast. The negation may be above `Wide`'s maximum, so the push is refused where it is written (`E3057`).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Loose = int(-2000 to 0)

typealias Wide = int(0 to 1000)

typealias Wides = Array with Wide

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function loose() returns Loose
	return try opaque(-1001) as Loose otherwise panic("out of range")
end 'loose'

function main() returns ExitCode
	var a = Wides.create(0)
	a.push(-loose())
	let v = try a.get(0) otherwise panic("no slot")
	print("v={v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:20:9: the result of '-' may be above the maximum of Wide, 1000; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```


### A COUNTED LOOP'S COUNTER CARRIES A RANGE, AND A CHECK IT COVERS NEEDS NO `try`

`for r in 0 upto 64` steps its counter through `0 … 63` and nothing else. That is a fact about every
value the body ever sees, so a range check the counter reaches — an `as` cast, a `return`, a field or
element store, or an argument to a call — **cannot fail**, and it is written with no `try`.

⚠ **IT IS AN INTERVAL, NOT A TYPE.** The counter's written type is still the bare `int` its bounds were
written at: nothing NAMES `0 … 63`, and a counter that happens to exclude zero does **not**
make `n / r` an infallible divide. Only the questions about whether a range check can fail read it.

**Both bounds must be constants the compiler can fold** — a literal, or an immutable top-level `let`.
`for r in 0 upto xs.count()` proves nothing and every check under it stands.

**The interval is the one the BODY runs on**, which is `[a, b-1]` for `upto` and `[a, b]` for `to`. A
loop that runs no trip states no interval, and an inclusive loop whose top is `i64.max` states none
either: its step wraps to `i64.min` rather than ever failing the test.


<!-- test: range-check-panic.a-counted-loop-counter-proves-a-cast -->
The counter of `0 upto 64` is in `0 … 63`, which is exactly `RegNum` — so the cast needs no `try`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function main() returns ExitCode
	var total = 0 as Integer
	for r in 0 upto 64 'scan'
		let g = r as RegNum
		total = total + (g as Integer)
	end 'scan'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=2016
```


<!-- test: range-check-panic.a-counted-loop-one-past-the-alias-is-refused -->
⚠ **THE DISCRIMINATING CASE FOR THE EXCLUSIVE ARITHMETIC.** One more trip and the counter reaches 64,
which `RegNum` does not admit — so the cast is refused at compile time. A rule that took the interval as
`[0, b-2]`, or that compared it the other way round, would compile it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function main() returns ExitCode
	var total = 0 as Integer
	for r in 0 upto 65 'scan'
		let g = r as RegNum
		total = total + (g as Integer)
	end 'scan'
	print("total={total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/range-check-panic.a-counted-loop-one-past-the-alias-is-refused.maxon:9:11: Value 64 is outside the range of 'RegNum' (int(0 to 63))
```


<!-- test: range-check-panic.an-inclusive-counted-loop-at-its-top-bound-is-proven -->
`to` includes its bound, so `0 to 63` is the same interval `0 upto 64` is — the same 2016, and the
same elision.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function main() returns ExitCode
	var total = 0 as Integer
	for r in 0 to 63 'scan'
		let g = r as RegNum
		total = total + (g as Integer)
	end 'scan'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=2016
```


<!-- test: range-check-panic.an-inclusive-counted-loop-one-past-its-top-bound-is-refused -->
⚠ **THE DISCRIMINATING CASE FOR THE INCLUSIVE ARITHMETIC**, and it is the one that would go silently
wrong if `to` were read as `upto`: under `[0, 63]` the cast would be admitted rather than refused at 64.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function main() returns ExitCode
	var total = 0 as Integer
	for r in 0 to 64 'scan'
		let g = r as RegNum
		total = total + (g as Integer)
	end 'scan'
	print("total={total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/range-check-panic.an-inclusive-counted-loop-one-past-its-top-bound-is-refused.maxon:9:11: Value 64 is outside the range of 'RegNum' (int(0 to 63))
```


<!-- test: range-check-panic.a-runtime-loop-bound-proves-nothing -->
A bound the compiler cannot fold states no interval, however obvious the value is at run time, so the counter's cast keeps its check and fails at 64.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	var total = 0 as Integer
	for r in 0 upto opaque(100) 'scan'
		let g = try r as RegNum otherwise 'refused'
			print("refused at {r} after {total}\n")
			return 0
		end 'refused'
		total = try total + (g as Integer) otherwise panic("out of range")
	end 'scan'
	print("total={total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused at 64 after 2016
```


### A RUNTIME limit still states the counter's FLOOR — and the floor is where the checks go

⭐⭐ **A LIMIT THAT DOES NOT FOLD STILL BOUNDS THE COUNTER FROM BELOW.** `for i in 0 upto xs.count()`
cannot fold its top, but its START is a literal, so every trip runs on `i >= 0` — which is the whole of
what a non-negative element index needs. The interval is one-sided: `[start, i64.max]`.

⚠ **THE CEILING IS WHAT MUST BE PROVED, NOT THE FLOOR — and a limit above `i64.max` is where it fails.**
The loop test runs at a signedness valid for both operands, so `i < xs` over an `int(0 to u64.max)` limit
compares PATTERNS: the counter climbs through `i64.max` into the negative ones with the test still holding,
and a floor of 0 would vouch for a signed-negative value. So such a limit states no interval and the cast
of the counter keeps its `try`, where a limit inside `0 … i64.max`, a signed limit and an inclusive loop
whose runtime top is non-negative state one, and the cast takes none.

<!-- test: range-check-panic.a-runtime-limit-still-proves-the-floor -->
The floor alone, from a limit whose declared range is non-negative. `i as NonNeg` cannot fail and takes no `try`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonNeg = int(0 to i64.max)

function opaque(n NonNeg) returns NonNeg
	return n
end 'opaque'

function main() returns ExitCode
	var total = 0 as Integer
	for i in 0 upto opaque(3) 'each'
		let g = i as NonNeg
		total = try total + (g as Integer) otherwise panic("out of range")
	end 'each'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=3
```

<!-- test: range-check-panic.a-counted-limit-proves-the-floor -->
⭐ The corpus's own shape: a `count()` is UNNAMED, so nothing DECLARES a
range for it — the ceiling comes from the interval of the call itself. The cast takes no `try` either.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonNeg = int(0 to i64.max)

typealias Ints = Array with Integer

function main() returns ExitCode
	var xs = Ints.create(0)
	xs.push(10)
	xs.push(20)
	xs.push(30)
	var total = 0 as Integer
	for i in 0 upto xs.count() 'each'
		let g = i as NonNeg
		total = try total + (g as Integer) otherwise panic("out of range")
	end 'each'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=3
```

<!-- test: range-check-panic.a-runtime-limit-proves-no-ceiling -->
⚠ The discriminating negative for the FLOOR: only the low bound is stated, so a target the counter can climb past keeps its check and it fails. `Small` admits `0` and `1`; the third trip is `2`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonNeg = int(0 to i64.max)

typealias Small = int(0 to 1)

function opaque(n NonNeg) returns NonNeg
	return n
end 'opaque'

function main() returns ExitCode
	var total = 0 as Integer
	for i in 0 upto opaque(3) 'each'
		let g = try i as Small otherwise 'refused'
			print("refused at {i} after {total}\n")
			return 0
		end 'refused'
		total = try total + (g as Integer) otherwise panic("out of range")
	end 'each'
	print("total={total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused at 2 after 1
```

<!-- test: range-check-panic.a-runtime-start-proves-no-floor -->
⚠ The discriminating negative for the START. A start that does not fold states no floor, so the cast keeps its check, and it fails on the first trip, at `-2`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonNeg = int(0 to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	var total = 0 as Integer
	for i in opaque(-2) upto opaque(3) 'each'
		let g = try i as NonNeg otherwise 'refused'
			print("refused at {i} after {total}\n")
			return 0
		end 'refused'
		total = try total + (g as Integer) otherwise panic("out of range")
	end 'each'
	print("total={total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused at -2 after 0
```

<!-- test: range-check-panic.an-unsigned-runtime-limit-proves-no-floor -->
⚠⚠ **THE SOUNDNESS CASE. `Word` reaches ABOVE `i64.max`, so the test runs UNSIGNED** — the counter would
climb through `i64.max` into the negative patterns with `i < limit` still holding, and a floor of 0 would
vouch for a signed-negative value. No interval is stated and the cast keeps its `try`.

⚠ **NO ANSWER CAN SHOW THIS** — the wrap is 2^63 trips away, so no run reaches it: the `try` the program
writes is where the rule is read.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonNeg = int(0 to i64.max)

typealias Word = int(0 to u64.max)

function opaque(n Word) returns Word
	return n
end 'opaque'

function main() returns ExitCode
	var total = 0 as Integer
	for i in 0 upto opaque(3) 'each'
		let g = try i as NonNeg otherwise panic("out of range")
		total = try total + (g as Integer) otherwise panic("out of range")
	end 'each'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=3
```

<!-- test: range-check-panic.a-signed-runtime-limit-proves-no-floor -->
⚠ An `Integer` limit is not the unsound shape above: admitting negatives pins the test to the SIGNED
reading, under which the counter stops at `limit - 1`, so every trip is inside `0 … i64.max` and the cast
takes no `try`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonNeg = int(0 to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	var total = 0 as Integer
	for i in 0 upto opaque(3) 'each'
		let g = i as NonNeg
		total = try total + (g as Integer) otherwise panic("out of range")
	end 'each'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=3
```

<!-- test: range-check-panic.an-inclusive-runtime-limit-proves-no-floor -->
⚠ An inclusive loop steps PAST its limit, and the limit here is a runtime value whose declared range is
non-negative: the counter takes the values `0` to `3`, the cast to `NonNeg` takes no `try`, and they add up
to `6`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonNeg = int(0 to i64.max)

function opaque(n NonNeg) returns NonNeg
	return n
end 'opaque'

function main() returns ExitCode
	var total = 0 as Integer
	for i in 0 to opaque(3) 'each'
		let g = i as NonNeg
		total = try total + (g as Integer) otherwise panic("out of range")
	end 'each'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=6
```

<!-- test: range-check-panic.error.a-capacity-is-not-a-count -->
A `count()` is never negative, so its cast to `NonNeg` (0 to i64.max) is proved and needs no `try`. A `capacity()` answers `ReportedCapacity`, the whole `i64` range, because a view or a literal's storage reports a negative value for a buffer it does not own. A value that is not a count does not inherit a count's floor: the cast of the capacity may not fit `NonNeg` and is refused (`E3057`) where it is written, with the count's cast beside it accepted.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonNeg = int(0 to i64.max)

typealias Ints = Array with Integer

function main() returns ExitCode
	let xs = Ints.create(0)
	xs.push(10)
	xs.push(20)
	xs.push(30)
	let n = xs.count() as NonNeg
	print("n={n}\n")
	let c = xs.capacity() as NonNeg
	print("c={c}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:15:24: the value may not fit NonNeg (0 to 9223372036854775807); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```


<!-- test: range-check-panic.an-empty-counted-loop-proves-nothing -->
A loop that runs no trip has no interval to state, and nothing in its body runs.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function main() returns ExitCode
	var total = 0 as Integer
	for r in 5 upto 5 'none'
		let g = r as RegNum
		total = total + (g as Integer)
	end 'none'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=0
```


<!-- test: range-check-panic.an-inclusive-counted-loop-to-i64-max-keeps-its-guard -->
⚠ An inclusive loop ending at `i64.max` never fails its own test — the step WRAPS to `i64.min`, which
`NonNeg` does not admit — so no interval is stated and the `try` stays. No run can show that (the
wrap is 2^63 trips away).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonNeg = int(0 to i64.max)

function main() returns ExitCode
	var total = 0 as Integer
	for r in 0 to i64.max 'forever'
		let g = r as NonNeg
		total = try total + (g as Integer) otherwise panic("out of range")
		break
	end 'forever'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=0
```


<!-- test: range-check-panic.a-counted-loop-counter-proves-a-callees-parameter -->
A narrowed PARAMETER takes a counter that is inside its range with no `try`: `r` is in `0 … 63`, which
`RegNum` holds.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function weigh(table Integer, regNum RegNum) returns Integer
	return try table + (regNum as Integer) otherwise panic("out of range")
end 'weigh'

function main() returns ExitCode
	var total = 0 as Integer
	for r in 0 upto 64 'scan'
		total = try total + weigh(1, regNum: r) otherwise panic("out of range")
	end 'scan'
	print("total={total}\n")
	return 0
end 'main'
```
```stdout
total=2080
```


<!-- test: range-check-panic.a-counted-loop-past-a-callees-parameter-is-refused -->
⚠ The negative control: the counter is not inside `RegNum`, so the argument is refused at compile time.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function weigh(table Integer, regNum RegNum) returns Integer
	return try table + (regNum as Integer) otherwise panic("out of range")
end 'weigh'

function main() returns ExitCode
	var total = 0 as Integer
	for r in 0 upto 100 'scan'
		total = total + weigh(1, regNum: r)
	end 'scan'
	print("total={total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/range-check-panic.a-counted-loop-past-a-callees-parameter-is-refused.maxon:13:19: Value 99 is outside the range of 'RegNum' (int(0 to 63)) — 'RegNum' does not hold every value of 'int(0 to 99)': cast it with 'as RegNum', which fails or converts a value outside 'RegNum', or give it a type that 'RegNum' holds
```


<!-- test: range-check-panic.a-ranged-parameter-proves-a-callees-parameter -->
The second proof a call site can hold: the argument is one of THIS function's own narrowed
parameters, which holds its range for every call `twice` makes, so both calls of `weigh` take it with no `try`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function weigh(table Integer, regNum RegNum) returns Integer
	return try table + (regNum as Integer) otherwise panic("out of range")
end 'weigh'

function twice(table Integer, reg RegNum) returns Integer
	return try weigh(table, regNum: reg) + weigh(table, regNum: reg) otherwise panic("out of range")
end 'twice'

function main() returns ExitCode
	print("t={twice(1, reg: 7)}\n")
	return 0
end 'main'
```
```stdout
t=16
```


<!-- test: range-check-panic.a-wider-parameter-does-not-prove-a-narrower-one -->
⚠ The negative control for that second proof: `Wide` admits values `RegNum` does not, so the caller's own `Wide` proves nothing about the callee's `RegNum`, and the cast that narrows it keeps its check: `20` narrows and `200` fails into the `try`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

typealias Wide = int(0 to 1000)

function weigh(table Integer, regNum RegNum) returns Integer
	return try table + (regNum as Integer) otherwise panic("out of range")
end 'weigh'

function twice(table Integer, reg Wide) returns Integer
	let narrow = try reg as RegNum otherwise return -1
	return try weigh(table, regNum: narrow) + weigh(table, regNum: narrow) otherwise panic("out of range")
end 'twice'

function main() returns ExitCode
	print("t={twice(1, reg: 20)}\n")
	print("t={twice(1, reg: 200)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
t=42
t=-1
```


<!-- test: range-check-panic.an-inclusive-counted-loop-past-the-unsigned-top-still-fails-its-cast -->
⚠⚠ **THE DISCRIMINATING CASE FOR THE TOP BOUND.** A `to` loop runs the
body AT its bound, steps past it and tests again — so at the top of the domain the test READS, the step wraps
to that domain's bottom and the loop never leaves. There are two tops, because the compare picks a
signedness valid for both operands: this counter is declared over `int(0 to u64.max)`, so the test compiles
UNSIGNED, walks past `-1` into `0, 1, …`, and the interval `[-5, -1]` stops being true on the sixth trip.
Refusing only the SIGNED top would print `n=7 last=1`; the cast belongs here and fails on the sixth trip.
⚠ `(0 - 5) as Big` is spelled as a SUBTRACTION on purpose: the counter arrives as the pattern of `-5`
through arithmetic. The counter is a pattern, so `i as Integer` reads it as the signed word it holds, and `signed as Neg` is the cast that fails once the walk passes `-1`: a cast of a `bits(64)` straight to a smaller range is checked as the unsigned number.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Big = bits(64)

typealias Neg = int(-5 to -1)

function main() returns ExitCode
	var n = 0 as Integer
	var last = 0 as Integer
	for i in ((0 - 5) as Big) to u64.max 'wrap'
		let signed = i as Integer
		let g = try signed as Neg otherwise 'past'
			print("n={n} last={last}\n")
			return 0
		end 'past'
		last = g as Integer
		n = try n + 1 otherwise panic("out of range")
		if n > 6 'enough'
			break
		end 'enough'
	end 'wrap'
	print("n={n} last={last}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
n=5 last=-1
```


<!-- test: range-check-panic.a-counted-divisor-is-a-bare-divide -->
A counted loop between literal bounds gives its counter a known interval, and `1 upto 10` excludes 0, so
`i` is a proven divisor: `100 / i` cannot throw and is written bare, exactly as a divide by a ranged type
excluding 0 is.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	var t = 0 as Integer
	for i in 1 upto 10 'l'
		t = t + 100 / i
	end 'l'
	print("t={t}\n")
	return 0
end 'main'
```
```stdout
t=281
```

⭐⭐ **A GUARDED CAST PROVES A DIVISOR A REASSIGNED `var` CANNOT, AND THE LINE BETWEEN THEM IS *NAMED AND GUARDED*.**
<!-- test: range-check-panic.a-counter-cast-to-a-nonzero-alias-is-a-bare-divide -->
`0 upto 4` admits 0, but the cast to `NonZero` guards the value into `1 to 1000`, and the narrower fact
proves the divisor, so the divide is bare.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to 1000)

function main() returns ExitCode
	var total = 0 as Integer
	for i in 0 upto 4 'l'
		if i > 0 'positive'
			let q = 100 / (i as NonZero)
			total = total + (q as Integer)
		end 'positive'
	end 'l'
	return try total as ExitCode otherwise panic("total is not an exit code")
end 'main'
```
```exitcode
183
```


<!-- test: range-check-panic.a-guarded-float-cast-proves-a-divisor-a-merge-cannot -->
⭐⭐ **THE POSITIVE COUNTERPART OF THE WITHHOLD ABOVE, AND THE LINE BETWEEN THEM IS *NAMED AND GUARDED*.**
`d` is a reassigned `var`, so it denotes nothing a merge or an interval could vouch for — but `as Positive`
is a DECLARED alias, and the cast checks the value, as the next case shows. Past that check the value
satisfies `Positive` whatever it was before, so `8.0 / s` is `safety.md`'s escape hatch and needs no `try`.
⚠ The proof rides the cast's own result, not `d`, which the check did not cover on every path.
```maxon
typealias Positive = float(2.2250738585072014e-308 to f64.max)

function main() returns ExitCode
	var d = 0.0 as FullRangeFloat
	d = d + 4.0
	let s = try d as Positive otherwise panic("out of range")
	print("q={8.0 / s}\n")
	return 0
end 'main'
```
```stdout
q=2.0
```


<!-- test: range-check-panic.a-float-cast-to-zero-fails-before-the-divide -->
⛔ **WHAT MAKES THE PROOF ABOVE LEGITIMATE.** The same shape with `d` landing on `0.0`: the check the cast makes is what stands between the bare divide and a division by zero, so it must still fail — and it must fail at the CAST, before the divide the proof exempted. A cast that let the `0.0` through would print `q=inf`.
```maxon
typealias Positive = float(2.2250738585072014e-308 to f64.max)

function main() returns ExitCode
	var d = 1.0 as FullRangeFloat
	d = d - 1.0
	let s = try d as Positive otherwise 'zero'
		print("zero\n")
		return 0
	end 'zero'
	print("q={8.0 / s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
zero
```


<!-- test: range-check-panic.a-merge-fed-by-a-counted-loop-denotes-the-vars-alias -->
`x` is an `if`-continuation merge, and one of its edges stores a counted counter whose interval lies
inside `Small`. Every store into the ranged `var` is a range door, so the merge denotes `Small` and reads
into `Integer` with the one cast.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Small = int(0 to 10)

function main() returns ExitCode
	var t = 0 as Integer
	for r in 0 upto 5 'l'
		var x = 1 as Small
		if r > 2 'high'
			x = r
		end 'high' else 'low'
			x = 1
		end 'low'
		t = t + (x as Integer)
	end 'l'
	print("t={t}\n")
	return 0
end 'main'
```
```stdout
t=10
```


<!-- test: range-check-panic.a-guard-in-an-unselected-ternary-arm-does-not-fire -->
⛔⛔ **A CHECK BELONGS TO ITS ARM.** The cast of a conditional expression's true arm runs only when the
condition holds, so with `flag` FALSE the out-of-range `i` is never narrowed and the answer is `7`.
```maxon
typealias Wide = int(0 to u64.max)

typealias Small = int(0 to 100)

function widen(n Wide) returns Wide
	return try n * 100 otherwise panic("out of range")
end 'widen'

function pick(i Wide, flag bool) returns Small
	return (try i as Small otherwise panic("out of range")) if flag else 7
end 'pick'

function main() returns ExitCode
	return pick(widen(5), flag: false)
end 'main'
```
```exitcode
7
```

<!-- test: range-check-panic.a-cast-in-the-selected-ternary-arm-still-fails -->
The positive control for the case above: the identical program with the condition TRUE fails the cast of the selected arm.
```maxon
typealias Wide = int(0 to u64.max)

typealias Small = int(0 to 100)

function widen(n Wide) returns Wide throws ArithmeticError
	return try n * 100
end 'widen'

function pick(i Wide, flag bool) returns Small
	return (try i as Small otherwise 42) if flag else 7
end 'pick'

function main() returns ExitCode
	let wide = try widen(5) otherwise panic("out of range")
	print("{pick(wide, flag: true)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: range-check-panic.a-value-computed-inside-a-ternary-arm-is-guarded-there -->
⛔ The same shape with the cast value COMPUTED in the arm rather than merely read there. It is an ordinary
shape, because every computed array index is cast to `ElementIndex`: `a.get(i - n)` inside a conditional
expression's true arm has it. The second call also carries an OUT-OF-RANGE value down the arm that is NOT
selected, and the answer is `7`.
```maxon
typealias Wide = int(0 to u64.max)

typealias Small = int(0 to 100)

function widen(n Wide) returns Wide
	return try n * 100 otherwise panic("out of range")
end 'widen'

function pick(i Wide, flag bool) returns Small
	return (try (i + 1) as Small otherwise panic("out of range")) if flag else 7
end 'pick'

function main() returns ExitCode
	print("{pick(widen(0), flag: true)}\n")
	print("{pick(widen(5), flag: false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
7
```

<!-- test: range-check-panic.a-computed-value-in-the-selected-ternary-arm-still-fails -->
The fourth corner: the same program with the arm SELECTED and the computation out of range fails, at the arm's own cast.
```maxon
typealias Wide = int(0 to u64.max)

typealias Small = int(0 to 100)

function widen(n Wide) returns Wide throws ArithmeticError
	return try n * 100
end 'widen'

function pick(i Wide, flag bool) returns Small
	return (try (i + 1) as Small otherwise 42) if flag else 7
end 'pick'

function main() returns ExitCode
	let wide = try widen(5) otherwise panic("out of range")
	print("{pick(wide, flag: true)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```


<!-- test: range-check-panic.error.a-return-through-an-exit-cascade-that-may-not-fit-is-refused -->
A return that leaves through code that drops a local (`label`) is refused on the same terms as any other: the call's result may not fit `Percent`, and the refusal stands where the `return` is written (`E3057`).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Percent = int(0 to 100)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function scale(n Integer) returns Percent
	let label = "n={n}"
	if n > 10 'big'
		return opaque(try n * 20 otherwise panic("out of range"))
	end 'big'
	print("{label}\n")
	return try n as Percent otherwise panic("out of range")
end 'scale'

function main() returns ExitCode
	print("{scale(opaque(3))}\n")
	print("{scale(opaque(42))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:13:16: the value may not fit Percent (0 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```


<!-- test: range-check-panic.error.a-return-after-a-promoted-drop-that-may-not-fit-is-refused -->
A return whose only drop (`p`) is promoted away is refused on the same terms: the call's result may not fit `Percent`, and the refusal stands where the `return` is written (`E3057`).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Percent = int(0 to 100)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Point
		return Self{x: x, y: y}
	end 'create'
end 'Point'

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function scale(n Integer) returns Percent
	let p = Point.create(n, y: 1)
	if n > 10 'big'
		return opaque(try n * 20 otherwise panic("out of range"))
	end 'big'
	return try p.x + p.y otherwise panic("out of range")
end 'scale'

function main() returns ExitCode
	print("{scale(opaque(3))}\n")
	print("{scale(opaque(42))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:22:16: the value may not fit Percent (0 to 100); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-large-count-reaches-a-function-value-through-a-generic-cell -->
A `Count` above `i64.max` stored in a generic cell is checked where it enters the cell, so the cell's call through a function value passes it on.
```maxon
type Cell uses T
	export var v as T
	export var pick as Pick
	typealias Pick = function(T) returns T

	static function make(v T, consumes pick Pick) returns Self where T implements Copyable
		return Self{v: v.clone(), pick: pick}
	end 'make'

	export function run() returns T
		return self.pick(self.v)
	end 'run'
end 'Cell'

typealias CountCell = Cell with Count

function echo(c Count) returns Count
	return c
end 'echo'

function top(one Count) returns Count
	return try one shl 63 otherwise panic("out of range")
end 'top'

function main() returns ExitCode
	let cell = CountCell.make(top(1), pick: echo)
	print("{cell.run()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: a-negative-value-into-a-generic-cell-is-refused-where-it-enters -->
`n` is derived from a counted loop's counter, so the `-1` it reaches is known at compile time and the
cell's `Count` parameter refuses it with E3005.
```maxon
type Cell uses T
	export var v as T
	export var pick as Pick
	typealias Pick = function(T) returns T

	static function make(v T, consumes pick Pick) returns Self where T implements Copyable
		return Self{v: v.clone(), pick: pick}
	end 'make'

	export function run() returns T
		return self.pick(self.v)
	end 'run'
end 'Cell'

typealias CountCell = Cell with Count

function echo(c Count) returns Count
	return c
end 'echo'

function main() returns ExitCode
	for i in 0 upto 2 'each'
		let n = i - 1
		let cell = CountCell.make(n, pick: echo)
		print("{cell.run()}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/a-negative-value-into-a-generic-cell-is-refused-where-it-enters.maxon:25:24: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615)) — 'Count' does not hold every value of 'int(-1 to 0)': cast it with 'as Count', which fails or converts a value outside 'Count', or give it a type that 'Count' holds
```

<!-- test: a-large-count-reaches-a-service-handler -->
```maxon
function top(one Count) returns Count
	return try one shl 63 otherwise panic("out of range")
end 'top'

service Sink has stopPolicy Drain
	var seen = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	export function put(mutates self, c Count)
		self.seen = c
	end 'put'

	export function get() returns Count
		return self.seen
	end 'get'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create()
	try h.put(top(1)) otherwise panic("an open mailbox with room takes the send")
	let got = try await h.get() otherwise 0
	print("{got}\n")
	h.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: a-negative-value-sent-to-a-service-handler-is-refused-at-the-send -->
On wasm32-wasi this case's expected diagnostic is displaced by E3104 ('spawn' lowers to the runtime entry '__cown_spawn', which has no wasm32-wasi implementation), so the lane is excluded.

`i - 1` is arithmetic over a counted loop's counter, so the `-1` it reaches is known at compile time: it is taken under its own `try`, and the handler's `Count` parameter refuses the value at the send with E3005.
```maxon
service Sink has stopPolicy Drain
	var seen = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	export function put(mutates self, c Count)
		self.seen = c
	end 'put'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create()
	for i in 0 upto 2 'each'
		let c = try i - 1 otherwise panic("a counter above zero")
		try h.put(c) otherwise panic("an open mailbox with room takes the send")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:18:9: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615)) — 'Count' does not hold every value of 'int(-1 to 0)': cast it with 'as Count', which fails or converts a value outside 'Count', or give it a type that 'Count' holds
```

<!-- test: a-large-count-through-a-generic-instances-function-field -->
Calling a concrete instance's function-typed field substitutes its parameter type, so a large `Count` passes through it.
```maxon
type Cell uses T
	export var pick as Pick
	typealias Pick = function(T) returns T

	static function make(consumes pick Pick) returns Self
		return Self{pick: pick}
	end 'make'
end 'Cell'

typealias CountCell = Cell with Count

function echo(c Count) returns Count
	return c
end 'echo'

function top(one Count) returns Count
	return try one shl 63 otherwise panic("out of range")
end 'top'

function main() returns ExitCode
	let cell = CountCell.make(echo)
	print("{cell.pick(top(1))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
```

<!-- test: a-negative-value-through-a-closure-is-refused-at-the-call -->
A negative value handed to a closure's `Count` parameter is refused where the closure is called. `n` is
derived from a counted loop's counter, so its interval is known and the refusal is a compile error.
```maxon
function main() returns ExitCode
	let f = function(tag String, c Count) gives c if tag == "x" else c
	for i in 0 upto 2 'each'
		let n = i - 1
		print("{f("x", n)}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/a-negative-value-through-a-closure-is-refused-at-the-call.maxon:6:12: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615)) — 'Count' does not hold every value of 'int(-1 to 0)': cast it with 'as Count', which fails or converts a value outside 'Count', or give it a type that 'Count' holds
```

<!-- test: a-negative-difference-into-a-generic-cell-fails-at-the-subtraction -->
`args - 2` is a `Count` difference the compiler cannot evaluate, so the borrow is caught where the difference is computed, before the value reaches the cell.
```maxon
type Cell uses T
	export var v as T
	export var pick as Pick
	typealias Pick = function(T) returns T

	static function make(consumes v T, consumes pick Pick) returns Self
		return Self{v: v, pick: pick}
	end 'make'

	export function run() returns T
		return self.pick(self.v)
	end 'run'
end 'Cell'

typealias CountCell = Cell with Count

function echo(c Count) returns Count
	return c
end 'echo'

function main() returns ExitCode
	let n = try CommandLine.args().count() - 2 otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	let cell = CountCell.make(n, pick: echo)
	print("{cell.run()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: a-negative-difference-bound-for-a-service-handler-fails-at-the-subtraction -->
The difference is unknown to the compiler, so the borrow is caught where it is computed, before the value is sent to the handler's `Count` parameter. The difference is taken before the `spawn`, so the early return holds no service owner.
```maxon
service Sink has stopPolicy Drain
	var seen = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	export function put(mutates self, c Count)
		self.seen = c
	end 'put'
end 'Sink'

function main() returns ExitCode
	let d = try CommandLine.args().count() - 2 otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	let h = spawn Sink.create()
	try h.put(d) otherwise panic("an open mailbox with room takes the send")
	h.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: error.a-difference-sent-through-a-closure-that-may-borrow-is-refused -->
A difference the compiler cannot evaluate, passed to a closure's `Count` parameter, may borrow, so it is refused where it is written (`E3057`), before it reaches the closure's call.
```maxon
function main() returns ExitCode
	let f = function(tag String, c Count) gives c if tag == "x" else c
	print("{f("x", CommandLine.args().count() - 2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:4:44: the result of '-' may be below the minimum of Count, 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.a-sum-of-two-aliased-values-passed-to-their-alias-is-refused -->
⚠ The argument is a sum of two `RegNum`s, which wears `RegNum` without proving it: the sum may be above `RegNum`'s maximum, so the call is refused where the sum is written (`E3057`) and the callee never sees it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias RegNum = int(0 to 63)

function weigh(table Integer, regNum RegNum) returns Integer
	return try table + (regNum as Integer) otherwise panic("out of range")
end 'weigh'

function main() returns ExitCode
	var total = 0 as Integer
	for r in 0 upto 64 'scan'
		let cell = r as RegNum
		let w = weigh(1, regNum: cell + cell)
		total = try total + w otherwise panic("out of range")
	end 'scan'
	print("total={total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:14:33: the result of '+' may be above the maximum of RegNum, 63; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.a-user-pop-over-a-literal-array-proves-nothing-about-its-result -->
A user declaration named like a library move-out door is decided by its own body, not by its name: `Picker.pop` returns its `fallback`, so nothing known about the elements of the literal array it was handed bounds that result. Where the result goes fixes `T` first, so the literal `100` is fitted to the `Small` that `show` takes and refused (`E3005`).
```maxon
typealias Small = int(0 to 10)

type Picker uses T
	export typealias Items = Array with T

	static function pop(a Items, consumes fallback T) returns T
		return fallback
	end 'pop'
end 'Picker'

function show(s Small) returns Small
	return s
end 'show'

function main() returns ExitCode
	let a = [1, 2, 3]
	let hundred = 100
	let s = show(Picker.pop(a, fallback: hundred))
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:19:22: Value 100 is outside the range of 'Small' (int(0 to 10))
```

<!-- test: error.a-user-get-over-a-literal-array-proves-nothing-about-its-result -->
The same rule for a user declaration named like a library read: `Picker.get` returns its `fallback`, not an element of the literal array it was handed, so the result carries no bound from that array. Where the result goes fixes `T` first, so the literal `100` is fitted to the `Small` that `show` takes and refused (`E3005`).
```maxon
typealias Small = int(0 to 10)

type Picker uses T
	export typealias Items = Array with T

	static function get(a Items, consumes fallback T) returns T
		return fallback
	end 'get'
end 'Picker'

function show(s Small) returns Small
	return s
end 'show'

function main() returns ExitCode
	let a = [1, 2, 3]
	let hundred = 100
	let s = show(Picker.get(a, fallback: hundred))
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:19:22: Value 100 is outside the range of 'Small' (int(0 to 10))
```

<!-- test: range-check-panic.a-count-subtraction-that-borrows-fails-in-a-let -->
⛔⛔ **ARITHMETIC ON A FULL-WIDTH UNSIGNED ALIAS IS CHECKED WHERE IT IS COMPUTED, NOT WHERE ITS RESULT LANDS.** Every 64-bit pattern is a value of `int(0 to u64.max)`, so a wrapped difference is a perfectly good pattern (`2 - 3` reads as `u64.max`) and no later door can tell it from a real count. A `let` has no door at all, so the check is on the subtraction itself, and it fails into the `try` around it.
```maxon
function main() returns ExitCode
	let a = [1, 2]
	let b = [1, 2, 3]
	let d = try a.count() - b.count() otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("d {d}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-count-subtraction-that-borrows-fails-in-a-for-bound -->
The same subtraction as a counted loop's bound: an unchecked wrapped difference reads as `u64.max` and sends the loop over `0 to u64.max`. A loop bound is no door either, so the check is on the subtraction, and the `try` around it gives the bound `0`: the loop runs its one trip and stops.
```maxon
function main() returns ExitCode
	let a = [1, 2]
	let b = [1, 2, 3]
	for i in 0 to (try a.count() - b.count() otherwise 0) 'scan'
		print("i {i}\n")
		if i > 2 'enough'
			break
		end 'enough'
	end 'scan'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
i 0
```

<!-- test: range-check-panic.an-addition-past-the-unsigned-top-fails -->
`+` is checked for a carry out of bit 63: `u64.max + 1` is `0` as a pattern and `2^64` as a number, and the alias holds numbers, so the sum fails into the `try`.
```maxon
typealias Slot = int(0 to u64.max)

function grow(base Slot, by Slot) returns Slot throws ArithmeticError
	return try base + by
end 'grow'

function main() returns ExitCode
	let value = try grow(u64.max, by: 1) otherwise 'carried'
		print("carried\n")
		return 0
	end 'carried'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
carried
```

<!-- test: range-check-panic.a-multiplication-past-the-unsigned-top-fails -->
`*` is checked for a nonzero high word of the 128-bit product: `2^32 * 2^32` is `0` as a pattern and `2^64` as a number.
```maxon
typealias Slot = int(0 to u64.max)

function scale(base Slot, by Slot) returns Slot throws ArithmeticError
	return try base * by
end 'scale'

function main() returns ExitCode
	let value = try scale(4294967296, by: 4294967296) otherwise 'overflowed'
		print("overflowed\n")
		return 0
	end 'overflowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed
```

<!-- test: range-check-panic.a-subtraction-that-borrows-fails-in-a-full-unsigned-function -->
The same borrow through a parameter and a `return`: the subtraction fails into the `try` where it is computed.
```maxon
typealias Slot = int(0 to u64.max)

function shrink(base Slot, by Slot) returns Slot throws ArithmeticError
	return try base - by
end 'shrink'

function main() returns ExitCode
	let value = try shrink(3, by: 4) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.full-unsigned-arithmetic-that-stays-in-range-does-not-panic -->
The control for the failures above: each operator at the very edge of the range. `u64.max - 1 + 1` and `3 * (u64.max / 3)` both land on `u64.max`, `7 - 7` on `0`, and `(2^32 - 1) * 2^32` is the largest product of that shape that still fits.
```maxon
typealias Slot = int(0 to u64.max)

function grow(base Slot, by Slot) returns Slot
	return try base + by otherwise panic("out of range")
end 'grow'

function shrink(base Slot, by Slot) returns Slot
	return try base - by otherwise panic("out of range")
end 'shrink'

function scale(base Slot, by Slot) returns Slot
	return try base * by otherwise panic("out of range")
end 'scale'

function main() returns ExitCode
	print("{grow(u64.max - 1, by: 1)}\n")
	print("{shrink(7, by: 7)}\n")
	print("{scale(6148914691236517205, by: 3)}\n")
	print("{scale(4294967295, by: 4294967296)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551615
0
18446744073709551615
18446744069414584320
```

<!-- test: range-check-panic.a-merged-operand-plus-a-value-wraps-and-fails -->
⛔⛔ **THE OPERATION'S CHECK DOES NOT DEPEND ON WHAT THE COMPILER KNOWS ABOUT ITS OPERANDS.** A value that merges two `Slot`s through a conditional is a `Slot` by name only, so it is not recorded as unsigned; the sum is still tested for a carry out of bit 63, and a sum that wraps to a small number fails.
```maxon
typealias Slot = int(0 to u64.max)

function lowerPlus(a Slot, b Slot, c Slot) returns Slot throws ArithmeticError
	let lower = a if a < b else b
	return try lower + c
end 'lowerPlus'

function main() returns ExitCode
	let value = try lowerPlus(u64.max, b: u64.max, c: 2) otherwise 'carried'
		print("carried\n")
		return 0
	end 'carried'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
carried
```

<!-- test: range-check-panic.a-merged-operand-sum-above-the-signed-top-does-not-panic -->
The other half of the case above: a sum that is at least `2^63` is a bit-63-set pattern and a legitimate `Slot`, so the operation's check must not read it as a negative.
```maxon
typealias Slot = int(0 to u64.max)

function lowerPlus(a Slot, b Slot, c Slot) returns Slot
	let lower = a if a < b else b
	return try lower + c otherwise panic("out of range")
end 'lowerPlus'

function main() returns ExitCode
	print("{lowerPlus(9223372036854775808, b: u64.max, c: 5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775813
```

<!-- test: range-check-panic.a-merged-operand-times-a-constant-wraps-and-fails -->
A merged operand times a constant factor: `2^62 * 4` is `0` as a pattern and `2^64` as a number.
```maxon
typealias Slot = int(0 to u64.max)

function quadruple(x Slot, y Slot) returns Slot throws ArithmeticError
	let larger = x if x > y else y
	return try larger * 4
end 'quadruple'

function main() returns ExitCode
	let value = try quadruple(4611686018427387904, y: 1) otherwise 'overflowed'
		print("overflowed\n")
		return 0
	end 'overflowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed
```

<!-- test: range-check-panic.a-counted-difference-plus-the-top-wraps-and-fails -->
`(i as Slot) - 1` over a counted loop's counter has a proven interval, so the subtraction carries no `try`; the sum with `u64.max` has no proof, and it fails on the trip where it carries.
```maxon
typealias Slot = int(0 to u64.max)

function main() returns ExitCode
	let top = u64.max as Slot
	for i in 1 upto 3 'each'
		let below = (i as Slot) - 1
		let sum = try below + top otherwise 'carried'
			print("carried at {i}\n")
			return 0
		end 'carried'
		print("{sum}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551615
carried at 2
```

<!-- test: range-check-panic.full-unsigned-edge-pairs-agree-on-the-folded-and-the-runtime-path -->
The same operand pairs through both paths: folded constants in `main`, and runtime parameters in the functions. The pairs sit on the edges of each operator: the largest sums, differences and products that fit, in the three places a signed reading goes wrong (`2^63 - 1`, `2^63`, `u64.max`), and a factor of `0`, `1`, `2^32` and `u64.max`. Every line is printed twice and the two copies agree.
```maxon
typealias Slot = int(0 to u64.max)

function plus(a Slot, b Slot) returns Slot
	return try a + b otherwise panic("out of range")
end 'plus'

function minus(a Slot, b Slot) returns Slot
	return try a - b otherwise panic("out of range")
end 'minus'

function times(a Slot, b Slot) returns Slot
	return try a * b otherwise panic("out of range")
end 'times'

function main() returns ExitCode
	let zero = 0 as Slot
	let one = 1 as Slot
	let half = 9223372036854775808 as Slot
	let halfLess = half - one
	let top = u64.max as Slot
	let word = 4294967296 as Slot
	let wordLess = word - one
	let wordMore = word + one
	print("{halfLess + half} {plus(9223372036854775807, b: 9223372036854775808)}\n")
	print("{top + zero} {plus(top, b: zero)}\n")
	print("{half - halfLess} {minus(half, b: halfLess)}\n")
	print("{top - top} {minus(top, b: top)}\n")
	print("{zero - zero} {minus(zero, b: zero)}\n")
	print("{wordLess * wordMore} {times(wordLess, b: wordMore)}\n")
	print("{word * wordLess} {times(word, b: wordLess)}\n")
	print("{top * one} {times(top, b: one)}\n")
	print("{top * zero} {times(top, b: zero)}\n")
	print("{zero * top} {times(zero, b: top)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551615 18446744073709551615
18446744073709551615 18446744073709551615
1 1
0 0
0 0
18446744073709551615 18446744073709551615
18446744069414584320 18446744069414584320
18446744073709551615 18446744073709551615
0 0
0 0
```

<!-- test: range-check-panic.a-carry-out-of-bit-63-fails-on-the-runtime-path -->
`2^63 + 2^63` is `0` as a pattern and `2^64` as a number: the two operands are each below `u64.max`, so only the carry can tell.
```maxon
typealias Slot = int(0 to u64.max)

function plus(a Slot, b Slot) returns Slot throws ArithmeticError
	return try a + b
end 'plus'

function main() returns ExitCode
	let value = try plus(9223372036854775808, b: 9223372036854775808) otherwise 'carried'
		print("carried\n")
		return 0
	end 'carried'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
carried
```

<!-- test: range-check-panic.a-carry-out-of-bit-63-on-folded-operands-is-refused -->
The pair above with both operands known to the compiler. A result the compiler can compute that leaves the alias is E3005, as a literal outside it is: the program is refused at the operator, and nothing reaches run time.
```maxon
typealias Slot = int(0 to u64.max)

function main() returns ExitCode
	let half = 9223372036854775808 as Slot
	let sum = half + half
	print("{sum}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:6:17: The result of 9223372036854775808 + 9223372036854775808 is outside the range of 'Slot' (int(0 to 18446744073709551615))
```

<!-- test: range-check-panic.a-borrow-across-the-signed-midpoint-fails-on-the-runtime-path -->
`2^63 - 1` is below `2^63` read unsigned, though it is the larger number read signed: the borrow is a comparison of the operands as unsigned.
```maxon
typealias Slot = int(0 to u64.max)

function minus(a Slot, b Slot) returns Slot throws ArithmeticError
	return try a - b
end 'minus'

function main() returns ExitCode
	let value = try minus(9223372036854775807, b: 9223372036854775808) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-borrow-across-the-signed-midpoint-on-folded-operands-is-refused -->
The pair above with both operands known to the compiler: E3005 at the operator, naming the operands.
```maxon
typealias Slot = int(0 to u64.max)

function main() returns ExitCode
	let half = 9223372036854775808 as Slot
	let below = half - 1
	let difference = below - half
	print("{difference}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:7:25: The result of 9223372036854775807 - 9223372036854775808 is outside the range of 'Slot' (int(0 to 18446744073709551615))
```

<!-- test: range-check-panic.zero-minus-the-top-fails -->
`0 - u64.max` borrows although the right operand is a negative pattern.
```maxon
typealias Slot = int(0 to u64.max)

function minus(a Slot, b Slot) returns Slot throws ArithmeticError
	return try a - b
end 'minus'

function main() returns ExitCode
	let value = try minus(0, b: u64.max) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-constant-factor-at-its-limit-does-not-panic -->
A multiplication by a constant is a comparison of the other operand with `floor(u64.max / factor)`. At the limit it fits: the factor may be on either side, `2^32`, or the negative pattern `u64.max`.
```maxon
typealias Slot = int(0 to u64.max)

function timesThree(x Slot) returns Slot
	return try x * 3 otherwise panic("out of range")
end 'timesThree'

function threeTimes(x Slot) returns Slot
	return try 3 * x otherwise panic("out of range")
end 'threeTimes'

function timesTop(x Slot) returns Slot
	return try x * u64.max otherwise panic("out of range")
end 'timesTop'

function timesWord(x Slot) returns Slot
	return try x * 4294967296 otherwise panic("out of range")
end 'timesWord'

function main() returns ExitCode
	print("{timesThree(6148914691236517205)}\n")
	print("{threeTimes(6148914691236517205)}\n")
	print("{timesTop(1)}\n")
	print("{timesTop(0)}\n")
	print("{timesWord(4294967295)}\n")
	print("{timesWord(0)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551615
18446744073709551615
18446744073709551615
0
18446744069414584320
0
```

<!-- test: range-check-panic.a-constant-right-factor-past-its-limit-fails -->
One past the limit of a constant factor on the right.
```maxon
typealias Slot = int(0 to u64.max)

function timesThree(x Slot) returns Slot throws ArithmeticError
	return try x * 3
end 'timesThree'

function main() returns ExitCode
	let value = try timesThree(6148914691236517206) otherwise 'overflowed'
		print("overflowed\n")
		return 0
	end 'overflowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed
```

<!-- test: range-check-panic.a-constant-left-factor-past-its-limit-fails -->
One past the limit of a constant factor on the left.
```maxon
typealias Slot = int(0 to u64.max)

function threeTimes(x Slot) returns Slot throws ArithmeticError
	return try 3 * x
end 'threeTimes'

function main() returns ExitCode
	let value = try threeTimes(6148914691236517206) otherwise 'overflowed'
		print("overflowed\n")
		return 0
	end 'overflowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed
```

<!-- test: range-check-panic.a-negative-pattern-factor-admits-only-zero-and-one -->
The constant `u64.max` is the negative pattern `-1`: its limit is `1`, and the unsigned comparison is what keeps `2` from reading as below it.
```maxon
typealias Slot = int(0 to u64.max)

function timesTop(x Slot) returns Slot throws ArithmeticError
	return try x * u64.max
end 'timesTop'

function main() returns ExitCode
	let value = try timesTop(2) otherwise 'overflowed'
		print("overflowed\n")
		return 0
	end 'overflowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed
```

<!-- test: range-check-panic.a-two-to-the-32-factor-past-its-limit-fails -->
`2^32 * 2^32` against a constant `2^32` factor.
```maxon
typealias Slot = int(0 to u64.max)

function timesWord(x Slot) returns Slot throws ArithmeticError
	return try x * 4294967296
end 'timesWord'

function main() returns ExitCode
	let value = try timesWord(4294967296) otherwise 'overflowed'
		print("overflowed\n")
		return 0
	end 'overflowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed
```

<!-- test: range-check-panic.a-product-of-two-runtime-words-over-the-top-fails -->
A product of two values neither of which the compiler knows has no constant factor to compare against, so it tests the high word of the 128-bit product: `2^32 * 2^32` has a high word of `1`.
```maxon
typealias Slot = int(0 to u64.max)

function times(a Slot, b Slot) returns Slot throws ArithmeticError
	return try a * b
end 'times'

function main() returns ExitCode
	let value = try times(4294967296, b: 4294967296) otherwise 'overflowed'
		print("overflowed\n")
		return 0
	end 'overflowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed
```

<!-- test: range-check-panic.a-product-with-the-top-bit-set-fails -->
`2^63 * 2`, where the product's low word is `0`.
```maxon
typealias Slot = int(0 to u64.max)

function times(a Slot, b Slot) returns Slot throws ArithmeticError
	return try a * b
end 'times'

function main() returns ExitCode
	let value = try times(9223372036854775808, b: 2) otherwise 'overflowed'
		print("overflowed\n")
		return 0
	end 'overflowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed
```

<!-- test: range-check-panic.the-product-of-the-top-with-itself-fails -->
`u64.max * u64.max`, the largest high word there is.
```maxon
typealias Slot = int(0 to u64.max)

function times(a Slot, b Slot) returns Slot throws ArithmeticError
	return try a * b
end 'times'

function main() returns ExitCode
	let value = try times(u64.max, b: u64.max) otherwise 'overflowed'
		print("overflowed\n")
		return 0
	end 'overflowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed
```

<!-- test: range-check-panic.a-product-over-the-top-of-folded-operands-is-refused -->
The factors known to the compiler: the product is E3005 at the operator.
```maxon
typealias Slot = int(0 to u64.max)

function main() returns ExitCode
	let word = 4294967296 as Slot
	let product = word * word
	print("{product}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:6:21: The result of 4294967296 * 4294967296 is outside the range of 'Slot' (int(0 to 18446744073709551615))
```

<!-- test: range-check-panic.a-var-doubled-past-the-top-fails -->
A `var` operand: the loop doubles `acc` until `2^63 * 2`, which is the 64th trip, and that product fails into the `try` with `acc` still at `2^63`.
```maxon
typealias Slot = int(0 to u64.max)

function main() returns ExitCode
	var acc = 1 as Slot
	for _ in 0 upto 70 'double'
		acc = try acc * 2 otherwise 'overflowed'
			print("overflowed with {acc}\n")
			return 0
		end 'overflowed'
	end 'double'
	print("{acc}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflowed with 9223372036854775808
```

<!-- test: range-check-panic.a-counted-loops-bounded-sum-is-not-a-panic-site -->
The control for the proof: a counter's interval covers `(i as Slot) + 1`, so the sum is computed with no check, and the loop runs to its end.
```maxon
typealias Slot = int(0 to u64.max)

function main() returns ExitCode
	var total = 0 as Slot
	for i in 0 upto 10 'each'
		total = total + ((i as Slot) + 1)
	end 'each'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
55
```

<!-- test: range-check-panic.negating-a-full-width-unsigned-value-is-refused -->
⛔ **`-n` OVER A FULL-WIDTH UNSIGNED ALIAS IS A COMPILE ERROR.** `Count` holds `0 to u64.max`, so the negation of any value above 0 is outside it, and a wrapping negation is a different operation. The message names the two spellings that mean something: a `bits(64)` typealias for the deliberate wrap, a signed alias for the number.
```maxon
function main() returns ExitCode
	let n = [1, 2].count()
	let m = -n
	print("{m}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3218: <fragment>:4:10: unary '-' cannot negate a value of 'Count': it holds 0 to u64.max, so the negation of any value above 0 is outside it. Write a deliberately wrapping negation over a `bits(64)` typealias, or convert the value to a signed typealias first with `as`
```

<!-- test: range-check-panic.negating-a-pattern-or-a-signed-value-is-unchanged -->
A `bits(64)` pattern wraps under `-`, and a signed alias is negated as a number.
```maxon
typealias Word = bits(64)

typealias Delta = int(-100 to 100)

function main() returns ExitCode
	let w = 5 as Word
	let d = 7 as Delta
	print("{-w} {-d}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551611 -7
```

<!-- test: range-check-panic.a-counted-difference-plus-half-the-range-does-not-panic -->
A sum that lands at or above `2^63` is a legitimate `Slot` whatever the left operand's proof is: the operation's check is a carry test, never a test of the result's sign.
```maxon
typealias Slot = int(0 to u64.max)

function main() returns ExitCode
	let half = 9223372036854775808 as Slot
	for i in 1 upto 3 'each'
		let below = (i as Slot) - 1
		print("{below + half}\n")
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808
9223372036854775809
```

<!-- test: range-check-panic.a-difference-under-its-order-does-not-panic -->
`a - b` is in range on every path where a dominating condition has established `b <= a`, so the operation needs no `try`. The shapes: the true arm of `a >= b`, the false arm of `a < b`, a guard clause that returned on `a < b`, `not (a < b)`, the right operand of `and`, the false arm of an inline conditional, a constant floor from `n > 0`, `n >= 2` and `n == 0`, and `a - a`. Each runs at the edge of its order, where the difference is `0`.
```maxon
typealias Slot = int(0 to u64.max)

function ifGreaterEqual(a Slot, b Slot) returns Slot
	if a >= b 'ordered'
		return a - b
	end 'ordered'
	return 0
end 'ifGreaterEqual'

function elseOfLess(a Slot, b Slot) returns Slot
	if a < b 'short'
		return 0
	end 'short' else 'long'
		return a - b
	end 'long'
end 'elseOfLess'

function guardClause(a Slot, b Slot) returns Slot
	if a < b 'short'
		return 0
	end 'short'
	return a - b
end 'guardClause'

function negated(a Slot, b Slot) returns Slot
	if not (a < b) 'long'
		return a - b
	end 'long'
	return 0
end 'negated'

function conjoined(a Slot, b Slot) returns bool
	return a >= b and a - b == 0
end 'conjoined'

function clamped(a Slot, b Slot) returns Slot
	return 0 if a < b else a - b
end 'clamped'

function afterZero(n Slot) returns Slot
	if n > 0 'positive'
		return n - 1
	end 'positive'
	return 0
end 'afterZero'

function afterTwo(n Slot) returns Slot
	if n >= 2 'atLeastTwo'
		return n - 2
	end 'atLeastTwo'
	return 0
end 'afterTwo'

function afterNonZero(n Slot) returns Slot
	if n == 0 'empty'
		return 0
	end 'empty'
	return n - 1
end 'afterNonZero'

function selfDifference(a Slot) returns Slot
	return a - a
end 'selfDifference'

function main() returns ExitCode
	print("{ifGreaterEqual(9, b: 9)} {ifGreaterEqual(9, b: 4)} {ifGreaterEqual(4, b: 9)}\n")
	print("{elseOfLess(9, b: 9)} {elseOfLess(9, b: 4)} {elseOfLess(4, b: 9)}\n")
	print("{guardClause(9, b: 9)} {guardClause(9, b: 4)} {guardClause(4, b: 9)}\n")
	print("{negated(9, b: 9)} {negated(9, b: 4)} {negated(4, b: 9)}\n")
	print("{conjoined(9, b: 9)} {conjoined(4, b: 9)}\n")
	print("{clamped(9, b: 9)} {clamped(9, b: 4)} {clamped(4, b: 9)}\n")
	print("{afterZero(1)} {afterZero(0)} {afterTwo(2)} {afterTwo(1)} {afterNonZero(1)} {afterNonZero(0)}\n")
	print("{selfDifference(u64.max)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 5 0
0 5 0
0 5 0
0 5 0
true false
0 5 0
0 0 0 0 0 0
0
```

<!-- test: range-check-panic.a-sum-under-its-bound-does-not-panic -->
`i + 1` is in range where `i < n` holds, because `n` is at most `u64.max`; a constant bound leaves room for a constant addend that fits under it. The shapes: the true arm of `i < n`, a guard clause that returned on `i >= n`, the body of `while i < n`, and `i < 100` with `i + 5`.
```maxon
typealias Slot = int(0 to u64.max)

function next(i Slot, n Slot) returns Slot
	if i < n 'below'
		return i + 1
	end 'below'
	return i
end 'next'

function afterGuard(i Slot, n Slot) returns Slot
	if i >= n 'done'
		return i
	end 'done'
	return i + 1
end 'afterGuard'

function walk(n Slot) returns Slot
	var i = 0 as Slot
	while i < n 'each'
		i = i + 1
	end 'each'
	return i
end 'walk'

function underConstant(i Slot) returns Slot
	if i < 100 'small'
		return i + 5
	end 'small'
	return i
end 'underConstant'

function main() returns ExitCode
	print("{next(u64.max - 1, n: u64.max)} {next(3, n: 3)} {afterGuard(u64.max - 1, n: u64.max)} {afterGuard(5, n: 5)}\n")
	print("{walk(0)} {walk(12)} {underConstant(99)} {underConstant(100)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551615 3 18446744073709551615 5
0 12 104 100
```

<!-- test: range-check-panic.a-difference-under-the-opposite-order-still-fails -->
The order `a >= b` bounds `a - b`, not `b - a`: the reversed subtraction in the same arm keeps its check and fails into the `try`.
```maxon
typealias Slot = int(0 to u64.max)

function reversed(a Slot, b Slot) returns Slot throws ArithmeticError
	if a >= b 'ordered'
		return try b - a
	end 'ordered'
	return 0
end 'reversed'

function main() returns ExitCode
	let value = try reversed(5, b: 3) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-reassigned-operand-after-its-order-still-fails -->
`x` is rewritten after `x >= b` held, so the order says nothing about the value the subtraction reads and the borrow fails.
```maxon
typealias Slot = int(0 to u64.max)

function halved(a Slot, b Slot) returns Slot throws ArithmeticError
	var x = a
	if x >= b 'ordered'
		x = x shr 1
		return try x - b
	end 'ordered'
	return 0
end 'halved'

function main() returns ExitCode
	let value = try halved(4, b: 3) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-sum-under-a-non-strict-bound-still-fails -->
`i <= n` leaves `i` free to equal `u64.max`, so `i + 1` keeps its carry check.
```maxon
typealias Slot = int(0 to u64.max)

function next(i Slot, n Slot) returns Slot throws ArithmeticError
	if i <= n 'atMost'
		return try i + 1
	end 'atMost'
	return i
end 'next'

function main() returns ExitCode
	let value = try next(u64.max, n: u64.max) otherwise 'carried'
		print("carried\n")
		return 0
	end 'carried'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
carried
```

<!-- test: range-check-panic.an-order-ends-with-the-branch-that-established-it -->
The order `a >= b` holds inside its own arm and nowhere else: inside it the subtraction needs no `try`, and after the `if` the subtraction is checked again, so a borrow there fails.
```maxon
typealias Slot = int(0 to u64.max)

function after(a Slot, b Slot) returns Slot throws ArithmeticError
	var seen = 0 as Slot
	if a >= b 'ordered'
		seen = a - b
	end 'ordered'
	return try seen + (a - b)
end 'after'

function main() returns ExitCode
	let first = try after(5, b: 3) otherwise panic("a difference that does not borrow")
	print("{first}\n")
	let second = try after(3, b: 5) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{second}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
borrowed
```

<!-- test: range-check-panic.a-difference-above-the-signed-top-crosses-a-door-intact -->
A difference that no borrow can reach is a legitimate pattern above `2^63` when its operands are, and it keeps passing every door it reaches: a return into another full-width alias, a store into a variable, and a narrower alias's range check on a value that fits.
```maxon
typealias Instant = int(0 to u64.max)

typealias Span = int(0 to u64.max)

typealias Small = int(0 to 100)

function elapsed(now Instant, since Instant) returns Span
	if now < since 'skew'
		return 0
	end 'skew'
	return now - since
end 'elapsed'

function narrowed(now Instant, since Instant) returns Small
	if now < since 'skew'
		return 0
	end 'skew'
	return try (now - since) as Small otherwise panic("out of range")
end 'narrowed'

function main() returns ExitCode
	print("{elapsed(u64.max, since: 1)} {elapsed(u64.max, since: 0)} {elapsed(3, since: 5)}\n")
	print("{narrowed(u64.max, since: u64.max - 7)} {narrowed(2, since: 5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
18446744073709551614 18446744073709551615 0
7 0
```

<!-- test: range-check-panic.a-difference-under-its-order-too-wide-for-a-narrow-alias-still-fails -->
The order removes the borrow check, not the range check of the alias the difference lands in: a difference above the narrow alias's top still fails at its cast.
```maxon
typealias Instant = int(0 to u64.max)

typealias Small = int(0 to 100)

function narrowed(now Instant, since Instant) returns Small throws ArithmeticError
	if now < since 'skew'
		return 0
	end 'skew'
	return try (now - since) as Small
end 'narrowed'

function main() returns ExitCode
	let value = try narrowed(u64.max, since: 1) otherwise 'wide'
		print("too wide\n")
		return 0
	end 'wide'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
too wide
```

<!-- test: range-check-panic.a-loop-condition-does-not-outlive-a-rewritten-bound -->
`i < m` holds when the loop body starts, but the body rewrites `m` before it subtracts, so the order says nothing about the new `m` and the borrow fails.
```maxon
typealias Slot = int(0 to u64.max)

function walk(n Slot) returns Slot throws ArithmeticError
	var i = 0 as Slot
	var m = n
	while i < m 'each'
		m = m shr 1
		i = try (m - 1) + i
	end 'each'
	return i
end 'walk'

function main() returns ExitCode
	let value = try walk(1) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-callee-that-rewrites-a-by-reference-operand-voids-its-order -->
`x >= b` held, then a callee rewrote `x` through a `mutable` parameter. The subtraction reads the variable again, and the order about the old value does not cover it.
```maxon
typealias Slot = int(0 to u64.max)

function clear(mutates x Slot)
	x = 0
end 'clear'

function wiped(a Slot, b Slot) returns Slot throws ArithmeticError
	var x = a
	if x >= b 'ordered'
		clear(x)
		return try x - b
	end 'ordered'
	return 0
end 'wiped'

function main() returns ExitCode
	let value = try wiped(5, b: 3) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-field-rewritten-after-its-order-keeps-the-check -->
A field is compared, a mutating call rewrites it, and the field is read again: each read is a new load, so the order established for the first read does not cover the second.
```maxon
typealias Slot = int(0 to u64.max)

type Pair
	export var a as Slot
	export var b as Slot

	static function create(a Slot, b Slot) returns Pair
		return Pair{a: a, b: b}
	end 'create'

	export function wipe(mutates self)
		self.a = 0
	end 'wipe'
end 'Pair'

function main() returns ExitCode
	var p = Pair.create(5, b: 3)
	if p.a >= p.b 'ordered'
		p.wipe()
		let d = try p.a - p.b otherwise 'borrowed'
			print("borrowed\n")
			return 0
		end 'borrowed'
		print("{d}\n")
	end 'ordered'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-disjunction-establishes-no-order-for-its-arm -->
`a >= b or c` is true when `c` is, whatever `a` and `b` are, so its true arm may not assume `b <= a` and the subtraction keeps its check.
```maxon
typealias Slot = int(0 to u64.max)

function either(a Slot, b Slot, c bool) returns Slot throws ArithmeticError
	if a >= b or c 'innerEither'
		return try a - b
	end 'innerEither'
	return 0
end 'either'

function main() returns ExitCode
	let value = try either(3, b: 5, c: true) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.an-else-if-chain-whose-later-arm-falls-through-establishes-no-order -->
Only the first arm returns, and it returns on `c`, which says nothing about `a` and `b`. The second arm falls through on `a < b`, so after the chain the subtraction can still borrow.
```maxon
typealias Slot = int(0 to u64.max)

function chained(a Slot, b Slot, c bool) returns Slot throws ArithmeticError
	if c 'first'
		return 0
	end 'first' else if a < b 'second'
		print("short\n")
	end 'second'
	return try a - b
end 'chained'

function main() returns ExitCode
	let value = try chained(3, b: 5, c: false) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
short
borrowed
```

<!-- test: range-check-panic.a-then-arm-that-leaves-only-conditionally-establishes-no-order -->
The `a < b` arm returns only when `c` holds, so control can reach the code after the `if` with `a < b` still true.
```maxon
typealias Slot = int(0 to u64.max)

function sometimes(a Slot, b Slot, c bool) returns Slot throws ArithmeticError
	if a < b 'short'
		if c 'leave'
			return 0
		end 'leave'
	end 'short'
	return try a - b
end 'sometimes'

function main() returns ExitCode
	let value = try sometimes(3, b: 5, c: false) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-sum-of-two-under-a-strict-bound-still-fails -->
`i < n` leaves room for `1`, not for `2`: at `i = u64.max - 1` the sum `i + 2` carries and fails.
```maxon
typealias Slot = int(0 to u64.max)

function next(i Slot, n Slot) returns Slot throws ArithmeticError
	if i < n 'below'
		return try i + 2
	end 'below'
	return i
end 'next'

function main() returns ExitCode
	let value = try next(u64.max - 1, n: u64.max) otherwise 'carried'
		print("carried\n")
		return 0
	end 'carried'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
carried
```

<!-- test: range-check-panic.a-nonzero-leaves-room-for-one-not-two -->
`n == 0` having returned leaves `n >= 1`, so `n - 1` is proven and `n - 2` is not: at `n = 1` it borrows and fails.
```maxon
typealias Slot = int(0 to u64.max)

function afterNonZero(n Slot) returns Slot throws ArithmeticError
	if n == 0 'empty'
		return 0
	end 'empty'
	return try n - 2
end 'afterNonZero'

function main() returns ExitCode
	let value = try afterNonZero(1) otherwise 'borrowed'
		print("borrowed\n")
		return 0
	end 'borrowed'
	print("{value}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
borrowed
```

<!-- test: range-check-panic.a-floor-of-two-from-greater-than-one-is-proven -->
`n > 1` is `n >= 2`, so `n - 2` cannot borrow, at the floor and at the top.
```maxon
typealias Slot = int(0 to u64.max)

function afterOne(n Slot) returns Slot
	if n > 1 'atLeastTwo'
		return n - 2
	end 'atLeastTwo'
	return 0
end 'afterOne'

function main() returns ExitCode
	print("{afterOne(2)} {afterOne(1)} {afterOne(u64.max)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 0 18446744073709551613
```

<!-- test: range-check-panic.a-constant-bound-at-the-signed-top-leaves-room-for-one -->
A bound written above `i64.max` is still read as an unsigned number: `i < 9223372036854775808` puts `i` at most `2^63 - 1`, so `i + 1` cannot carry.
```maxon
typealias Slot = int(0 to u64.max)

function next(i Slot) returns Slot
	if i < 9223372036854775808 'below'
		return i + 1
	end 'below'
	return i
end 'next'

function main() returns ExitCode
	print("{next(9223372036854775807)} {next(9223372036854775808)} {next(u64.max)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9223372036854775808 9223372036854775808 18446744073709551615
```

<!-- test: error.an-integer-constant-cast-to-a-float-alias-outside-its-range -->
```maxon
typealias Real = float(-1000.0 to 1000.0)

function main() returns ExitCode
	let s = 3000 as Real
	print("{s}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/range-check-panic/error.an-integer-constant-cast-to-a-float-alias-outside-its-range.maxon:5:15: Value 3000 is outside the range of 'Real' (float(-1000 to 1000))
```

<!-- test: an-integer-cast-to-a-float-alias-outside-its-range-fails-at-run-time -->
```maxon
typealias Real = float(-1000.0 to 1000.0)

typealias Wide = int(0 to 100000)

function launder(n Wide) returns Wide
	return n
end 'launder'

function main() returns ExitCode
	let fits = try launder(3) as Real otherwise panic("out of range")
	print("{fits}\n")
	let s = try launder(3000) as Real otherwise 'outside'
		print("outside\n")
		return 0
	end 'outside'
	print("{s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3.0
outside
```
