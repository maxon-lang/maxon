---
feature: interface-extensions
status: stable
keywords: [extension, interface, method]
category: type-system
---

# Interface Extensions

## Documentation

Extensions allow you to add methods to interfaces that are automatically available on all types conforming to that interface. Unlike regular interface methods that must be implemented by each conforming type, extension methods have a single implementation that works for all conformers.

### Extension Declaration

Extensions are declared with the `extension` keyword followed by an interface name:

```maxon
typealias Score = int(i64.min to i64.max)

extension Iterable
	function count() returns Score
		var n = 0
		for _ in self 'loop'
			n = n + 1
		end 'loop'
		return n
	end 'count'
end 'Iterable'
```

### How Extensions Work

When you define an extension method:
1. The method becomes available on all types that conform to the interface
2. The `self` keyword refers to the concrete type instance
3. Extension methods can call any method required by the interface
4. Associated types from the interface are resolved to the concrete type's bindings

### Using Associated Types

Extensions can use the interface's associated types. These are automatically substituted with the concrete type's associated type bindings:

```maxon
typealias Score = int(i64.min to i64.max)

interface Container uses Element
	function get(index Score) returns Element
end 'Container'

extension Container
	function first() returns Element
		return self.get(0)
	end 'first'
end 'Container'
```

When called on a type like `IntArray implements Container with int`, the return type `Element` becomes `int`.

### Extension Method Synthesis

When a type conforms to an interface that has extensions, the compiler synthesizes concrete methods for that type. For example, if `type IntArray implements Array with Int` conforms to `Iterable`, calling `myArray.count()` invokes a method specialized for `IntArray`.

### Transitive Extensions

Extensions from interfaces are also applied transitively. If interface `B` extends interface `A`, extensions on `A` are available on types conforming to `B`.

### Example: Map on Iterable

```maxon
extension Iterable
	typealias ElementArray = Array with Element

typealias FnTypeAlias1 = function(Element) returns Element
	function map(transform FnTypeAlias1) returns ElementArray
		var result = ElementArray.create(0)
		for item in self 'loop'
			result.push(transform(item))
		end 'loop'
		return result
	end 'map'
end 'Iterable'
```

This `map` extension works on any `Iterable` type (Array, Set, Map, etc.) and returns a new array with transformed elements.

## Tests

<!-- test: basic-extension-on-array -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Countable
	function value() returns Integer
end 'Countable'

extension Countable
	function count() returns Integer
		return 42
	end 'count'
end 'Countable'

type IntList implements Countable
	let data as Integer

	function value() returns Integer
		return data
	end 'value'

	static function create(data Integer) returns Self
		return Self{data: data}
	end 'create'
end 'IntList'

function main() returns ExitCode
	let list = IntList.create(5)
	return try list.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: extension-with-self -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Summable
	function value() returns Integer
end 'Summable'

extension Summable
	function doubled() returns Integer
		return try self.value() * 2 otherwise panic("out of range")
	end 'doubled'
end 'Summable'

type Number implements Summable
	let n as Integer

	function value() returns Integer
		return n
	end 'value'

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Number'

function main() returns ExitCode
	let num = Number.create(21)
	return try num.doubled() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: extension-multiple-types -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Valued
	function val() returns Integer
end 'Valued'

extension Valued
	function valPlusTen() returns Integer
		return try self.val() + 10 otherwise panic("out of range")
	end 'valPlusTen'
end 'Valued'

type TypeA implements Valued
	let a as Integer

	function val() returns Integer
		return a
	end 'val'

	static function create(a Integer) returns Self
		return Self{a: a}
	end 'create'
end 'TypeA'

type TypeB implements Valued
	var b as Integer

	function val() returns Integer
		return try b * 2 otherwise panic("out of range")
	end 'val'

	static function create(b Integer) returns Self
		return Self{b: b}
	end 'create'
end 'TypeB'

function main() returns ExitCode
	let ta = TypeA.create(5)
	let tb = TypeB.create(10)
	return try ta.valPlusTen() + tb.valPlusTen() otherwise panic("out of range")
end 'main'
```
```exitcode
45
```


<!-- test: extension-with-params -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Scalable
	function base() returns Integer
end 'Scalable'

extension Scalable
	function scale(factor Integer) returns Integer
		return try self.base() * factor otherwise panic("out of range")
	end 'scale'
end 'Scalable'

type Amount implements Scalable
	let amount as Integer

	function base() returns Integer
		return amount
	end 'base'

	static function create(amount Integer) returns Self
		return Self{amount: amount}
	end 'create'
end 'Amount'

function main() returns ExitCode
	let a = Amount.create(7)
	return try a.scale(6) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: extension-returns-struct -->
```maxon

typealias Integer = int(i64.min to i64.max)

interface Pointlike
	function getX() returns Integer
	function getY() returns Integer
end 'Pointlike'

type SimplePoint
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'SimplePoint'

extension Pointlike
	function asSimple() returns SimplePoint
		return SimplePoint.create(self.getX(), y: self.getY())
	end 'asSimple'
end 'Pointlike'

type Coord implements Pointlike
	let cx as Integer
	let cy as Integer

	function getX() returns Integer
		return cx
	end 'getX'

	function getY() returns Integer
		return cy
	end 'getY'

	static function create(cx Integer, cy Integer) returns Self
		return Self{cx: cx, cy: cy}
	end 'create'
end 'Coord'

function main() returns ExitCode
	let c = Coord.create(10, cy: 32)
	let p = c.asSimple()
	return try p.x + p.y otherwise panic("out of range")
end 'main'
```
```exitcode
42
```


<!-- test: stdlib-map-on-array -->
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let nums = [1, 2, 3, 4, 5]
	let doubled = nums.map(function(x Integer) gives try x * 2 otherwise panic("out of range"))
	var sum = 0 as Integer
	for n in doubled 'loop'
		sum = try sum + n otherwise panic("out of range")
	end 'loop'
	// 2 + 4 + 6 + 8 + 10 = 30
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```


<!-- test: stdlib-map-on-set -->
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let s = Set from [10, 20, 30]
	let mapped = s.map(function(x Integer) gives try x + 1 otherwise panic("out of range"))
	var sum = 0 as Integer
	for n in mapped 'loop'
		sum = try sum + n otherwise panic("out of range")
	end 'loop'
	// 11 + 21 + 31 = 63 (order may vary but sum is same)
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
63
```

<!-- test: stdlib-map-on-map -->
```maxon
function main() returns ExitCode
	let m = ["a": 1, "b": 2, "c": 3]
	var sum = 0 as FullRangeInt
	for pair in m 'loop'
		sum = try sum + pair.1 * 10 otherwise panic("out of range")
	end 'loop'
	// 10 + 20 + 30 = 60
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
60
```

<!-- test: stdlib-map-on-map-with-function -->
```maxon
function main() returns ExitCode
	let m = ["a": 1, "b": 2, "c": 3]
	let mapped = m.map(function(p) gives p.clone())
	var sum = 0 as FullRangeInt
	for pair in mapped 'loop'
		sum = try sum + pair.1 otherwise panic("out of range")
	end 'loop'
	// 1 + 2 + 3 = 6
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```


<!-- test: extension-with-internal-closure -->
A closure declared inside an interface-extension body. An extension method is
monomorphized by RE-PARSING its body once per conforming type, so `Tagger.bump`
becomes `Three.bump`, parsed with `Three` as the enclosing type, and the inline
`function(x Integer) gives x + one` literal lifts to a closure named after that
per-conformer function. The closure body's `x + one` is a plain `Integer` binop
so the closure itself needs no type-parameter dispatch; only the outer `tag()`
call exercises the conformer. Compiling and running confirms the lifted closure
is the conformer's own.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagger
	function tag() returns Integer
end 'Tagger'

extension Tagger
	function bump() returns Integer
		let one = 1 as Integer
		let inc = function(x Integer) gives try x + one otherwise panic("out of range")
		return inc(tag())
	end 'bump'
end 'Tagger'

type Three implements Tagger
	static function make() returns Self
		return Self{}
	end 'make'

	function tag() returns Integer
		return 3
	end 'tag'
end 'Three'

function main() returns ExitCode
	let t = Three.make()
	print("{t.bump()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
```


<!-- test: extension-with-substitution-dependent-closure -->
A closure declared inside an interface-extension body whose body IS
substitution-dependent — it calls `tag()`, which resolves through the
concrete `implements Tagger` receiver type. With multiple conformers,
MonomorphizeExtensions must produce DISTINCT closure bodies per
substitution: `_$closure_0$Three`'s body must call `Three.tag` while
`_$closure_0$Seven`'s body must call `Seven.tag`. Without per-
substitution closure cloning both monomorphized `callTag`
methods would share a single
closure body that resolves `tag()` to the first-cloned receiver,
silently miscompiling: `Seven.callTag` would compute `3*2` instead of
`7*2`. The expected result of `a.callTag() + b.callTag()` is
`3*2 + 7*2 = 20`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagger
	function tag() returns Integer
end 'Tagger'

extension Tagger
	function callTag() returns Integer
		let inner = function() gives try tag() * 2 otherwise panic("out of range")
		return inner()
	end 'callTag'
end 'Tagger'

type Three implements Tagger
	static function make() returns Self
		return Self{}
	end 'make'

	function tag() returns Integer
		return 3
	end 'tag'
end 'Three'

type Seven implements Tagger
	static function make() returns Self
		return Self{}
	end 'make'

	function tag() returns Integer
		return 7
	end 'tag'
end 'Seven'

function main() returns ExitCode
	let a = Three.make()
	let b = Seven.make()
	let sum = try a.callTag() + b.callTag() otherwise panic("out of range")
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
20
```

### An extension NO type implements leaks nothing into file scope

<!-- test: error.an-unconformed-extension-does-not-leak-its-associated-type-names -->
⛔⛔ **AN `extension <Interface>` WHOSE INTERFACE NO TYPE IMPLEMENTS MUST NOT MAKE THAT INTERFACE'S
ASSOCIATED-TYPE NAMES SPELLABLE AT FILE SCOPE.** `Parser.readExtensionHeader` installs the
extended declaration's parameter names in `enclosingTypeParams` so `readWhereClause` can resolve a
constrained name against the right list. The conformer loop that follows re-enters a real declaration
scope per conformer (`enterTypeScope`) — but an interface **nothing implements has no conformers**, so
that loop never runs, and names installed for the whole header would stay live for the rest of the
file's parse.

⛔ **`function f(x Element)` below must not compile**: `Element` would resolve to a type parameter of a
declaration `f` is not inside. It names no declared type, so the only correct answer is E3011 — which is
what the compiler gives, because the window is opened around the `where` clause read alone and closed at
its end.

⚠ **THE SECOND CASE BELOW IS THE SAME LEAK ONE DOOR DEEPER, WHERE IT WOULD BE A COMPILER PANIC.** A
`typeParameter`'s payload is a digest of `(declaring type, parameter name)` and
`ProgramSignatures.opaqueTypeParamPosition` recovers the position from the owner ledger that
`recordStruct` / `recordInterfaceDeclaration` fill. A token minted under an `enclosingType` that
declared nothing has no owner, so a leak would reach that door as
*"type-parameter token … has no owner"* rather than as a diagnostic. The pair is kept because the two
cases exercise two different passes: this one type RESOLUTION, the next `SemanticCheck`.
```maxon
typealias Num = int(0 to 1000)

interface Seq uses Element
	function firstOne() returns Element
end 'Seq'

extension Seq
	function twice() returns Element
		return self.firstOne()
	end 'twice'
end 'Seq'

function f(x Element) returns Num
	return 1
end 'f'

function main() returns ExitCode
	return f(3)
end 'main'
```
```maxoncstderr
error E3011: <fragment>:14:14: Unknown type 'Element'
```

<!-- test: error.an-unconformed-extension-leak-is-not-a-compiler-panic -->
<!-- skip: language difference: a generic body that copies a value of its type parameter needs the bound `where T implements Copyable` (docs/DIFFERENCES.md: A generic body copies or drops a value of its type parameter only under a bound), which the test does not write, so the body is refused too -->
The deeper half of the case above: `f` returns a GENERIC INSTANCE, which is what routes its call through
`SemanticCheck.checkTypeParameterArgs` — the pass that asks `opaqueTypeParamPosition` for an opaque
formal's position in the declaring type's `uses` list, and a leaked name would PANIC the compiler there.
The right answer is one refusal, and it is the same sentence the case above pins, because the fault is
the same undeclared name.
```maxon
typealias Num = int(0 to 1000)

type Box uses T
	export var v as T

	static function of(x T) returns Box
		return Box{v: x}
	end 'of'

	function get() returns T
		return self.v
	end 'get'
end 'Box'

typealias BoxN = Box with Num

interface Seq uses Element
	function firstOne() returns Element
end 'Seq'

extension Seq
	function twice() returns Element
		return self.firstOne()
	end 'twice'
end 'Seq'

function f(x Element) returns BoxN
	return BoxN.of(7)
end 'f'

function main() returns ExitCode
	return f(3).get()
end 'main'
```
```maxoncstderr
error E3011: <fragment>:28:14: Unknown type 'Element'
```

### The ORDER of an `implements` clause does not decide which extensions arrive

<!-- test: conformance-clause-order-does-not-change-extensions -->
<!-- skip: language difference: a generic body is checked once against its bounds, never per instance, so what its bounds do not give is refused in the body (docs/DIFFERENCES.md: Generics are checked once against their bounds, never per instantiation) -->
⭐⭐ **`implements Tagged with Integer, Held with Integer` AND `implements Held with Integer, Tagged
with Integer` ARE THE SAME CLAUSE, so they must publish the same extension methods.** The
declaration sweep is what decides which types an `extension <Interface>` lands on, and the sweep alone
cannot tell `A with X, B with X` (two interfaces) from `Pair with X, Y` (one interface, two arguments)
without an arity only the complete index holds. A sweep that ends its interface list at the first
`with` would give the interface named after a `with` no extensions, and clause ORDER would change
semantics.

⛔ **Read that way, `MarkerFirst` below would report**
*"error E3004: call to undefined function 'MarkerFirst.heldPlusOne'"*, while `HeldFirst` — the identical
clause, reordered — compiles and runs. The whole-program re-read (`Queries.foldConformanceClauses`) is
what makes the two spellings one program; this case's emitted code holds both
`MarkerFirst.heldPlusOne` and `HeldFirst.heldPlusOne`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged uses Tag
	function tag() returns Tag
end 'Tagged'

interface Held uses Item
	function held() returns Item
end 'Held'

extension Held
	function heldPlusOne() returns Item
		return self.held() + 1
	end 'heldPlusOne'
end 'Held'

type MarkerFirst implements Tagged with Integer, Held with Integer
	export var n as Integer

	static function of(n Integer) returns Self
		return MarkerFirst{n: n}
	end 'of'

	function tag() returns Integer
		return self.n
	end 'tag'

	function held() returns Integer
		return self.n
	end 'held'
end 'MarkerFirst'

type HeldFirst implements Held with Integer, Tagged with Integer
	export var n as Integer

	static function of(n Integer) returns Self
		return HeldFirst{n: n}
	end 'of'

	function tag() returns Integer
		return self.n
	end 'tag'

	function held() returns Integer
		return self.n
	end 'held'
end 'HeldFirst'

function main() returns ExitCode
	let a = MarkerFirst.of(20)
	let b = HeldFirst.of(21)
	return a.heldPlusOne() + b.heldPlusOne()
end 'main'
```
```exitcode
43
```

<!-- test: conformance-clause-order-reaches-an-enum-too -->
<!-- skip: language difference: a throws names an enum or a union, and a throws of an interface is E3113, so a requirement that throws Error cannot be written (docs/DIFFERENCES.md: A throws names an enum or a union, so the library's Parsable has fromString throw ParseError) -->
⭐ **THE SAME CLAUSE, ON THE OTHER DECLARATION KIND.** An `enum` records no `with` bindings — it has no
conditional extension to evaluate — but a LOST NAME is the same loss, and on an error enum the name that
gets lost is the one `throws Error` is narrowed against (`EnumLayout.conformsTo`). `Slow` writes
`implements Tagged with Code, Error`, so without the whole-program re-read the sweep would record
`Tagged` alone, the abstract-requirement narrowing could not see an `Error` conformance, and
`Point.digest` throwing `Slow` would be refused — while `implements Error, Tagged with Code`, the same
clause reordered, compiles. Both edges ride one exit code, as `interface-conformance.md`'s
`throws-narrower-than-abstract-requirement` does: the success edge carries 20 through the witness, the
error edge takes the handler's 55.
```maxon
typealias Code = int(0 to u32.max)

interface Tagged uses Tag
	function tag() returns Tag
end 'Tagged'

enum Slow implements Tagged with Code, Error
	tooSmall

	function tag() returns Code
		return 1
	end 'tag'
end 'Slow'

interface Digest
	function digest() returns Code throws Error
end 'Digest'

type Point implements Digest
	export var x as Code

	static function create(x Code) returns Self
		return Self{x: x}
	end 'create'

	function digest() returns Code throws Slow
		if self.x < 10 'small'
			throw Slow.tooSmall
		end 'small'
		return self.x
	end 'digest'
end 'Point'

type Box uses T where T implements Digest
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function itemDigest() returns Code
		return try self.item.digest() otherwise 55
	end 'itemDigest'
end 'Box'

typealias PointBox = Box with Point

function main() returns ExitCode
	let good = PointBox.create(Point.create(20))
	let bad = PointBox.create(Point.create(3))
	return (good.itemDigest() + bad.itemDigest()) as ExitCode
end 'main'
```
```exitcode
75
```

<!-- test: error.mismatched-extension-end-label -->
A label written after `end` must repeat the name the extension opened with.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Countable
	function value() returns Integer
end 'Countable'

extension Countable
	function doubled() returns Integer
		return value() * 2
	end 'doubled'
end 'Countables'

type Cell implements Countable
	let data as Integer

	function value() returns Integer
		return data
	end 'value'

	static function create(data Integer) returns Self
		return Self{data: data}
	end 'create'
end 'Cell'

function main() returns ExitCode
	let c = Cell.create(21)
	return c.doubled()
end 'main'
```
```maxoncstderr
error E2008: <fragment>:12:1: Mismatched end label: expected 'Countable', got 'Countables'
```

### An extension on a BASE interface discharges a DERIVED interface's requirement

<!-- test: a-base-extension-discharges-a-derived-interfaces-requirement -->
⭐ **THE CONFORMANCE CONSEQUENCE OF "Transitive Extensions", PINNED AS BEHAVIOUR RATHER THAN AS PROSE.**
`Both extends Forward` REQUIRES `back()`, and `Walker implements Both` declares only `step()` — which
reads like a missing method. It is not: `extension Forward` supplies one `back()` that works for every
`Forward` conformer, and a `Both` conformer is a `Forward` conformer, so the requirement is already
discharged when conformance is checked. The program compiles clean.

⚠ **THE CONTROL IS THE SAME PROGRAM WITHOUT THE `extension Forward` BLOCK**: it earns
`error E3016: Partial interface implementation: type 'Walker' is missing 1 method(s): - back() returns
Integer`. So the extension is what is doing the work, and this case is not measuring an absent check.

The extension's body is asked for on purpose. A case that merely COMPILES cannot tell a discharged
requirement from an unchecked one, so `back()` returns the NEGATION of `step()` — a value no declared
method of `Walker` produces — and the case prints both.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Forward
	function step() returns Integer
end 'Forward'

interface Both extends Forward
	function back() returns Integer
end 'Both'

extension Forward
	function back() returns Integer
		return try 0 - self.step() otherwise panic("out of range")
	end 'back'
end 'Forward'

type Walker implements Both
	export var stride as Integer

	static function of(stride Integer) returns Self
		return Walker{stride: stride}
	end 'of'

	function step() returns Integer
		return self.stride
	end 'step'
end 'Walker'

function main() returns ExitCode
	let w = Walker.of(7)
	print("{w.step()} {w.back()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 -7
```

### `Iterable` extension methods run on a two-parameter `Map` and on a `Set`

The extension bodies walk an iterator instance over the collection's own parameters, and `map` and `filter` forward the descriptor they are handed to that iterator.

<!-- test: iterable-extension-methods-run-on-a-map-and-a-set -->
```maxon
function main() returns ExitCode
	let m = ["a": 1, "b": 2]
	let s = Set from [1, 2]
	var total = 0 as Count
	for (_, p) in m.enumerated() 'eachPair'
		total = try total + p.1 otherwise panic("out of range")
	end 'eachPair'
	for (_, x) in s.enumerated() 'eachElement'
		total = try total + x otherwise panic("out of range")
	end 'eachElement'
	let pairs = m.map(function(p) gives p.clone())
	let kept = m.filter(function(p) gives p.1 == 2)
	let doubled = s.map(function(x) gives try x + x otherwise panic("out of range"))
	let big = s.filter(function(x) gives x == 2)
	return try (total + pairs.count() + kept.count() + doubled.count() + big.count()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

### A user `Iterable` over two parameters answers an extension predicate

<!-- test: a-two-parameter-iterable-answers-an-extension-predicate -->
```maxon
public typealias Int = int(i64.min to i64.max)

public type BagIter uses E, F implements Iterator with Int
	typealias EArray = Array with E
	typealias FArray = Array with F
	var items as EArray
	var more as FArray
	var i as Int

	public static function create() returns Self
		return Self{items: EArray.create(0), more: FArray.create(0), i: 3}
	end 'create'

	public function current() returns Int
		return i
	end 'current'

	public function advance(mutates self) throws IterationError
		i = try i - 1 otherwise panic("out of range")
		if i <= 0 'exhausted'
			throw IterationError.exhausted
		end 'exhausted'
	end 'advance'
end 'BagIter'

public type Bag uses A, B implements Iterable with (Int, BIter)
	public typealias BIter = BagIter with (A, B)
	var n as Int

	public static function create() returns Self
		return Self{n: 0}
	end 'create'

	public function createIterator() returns BIter throws IterationError
		return BIter.create()
	end 'createIterator'
end 'Bag'

typealias StrBag = Bag with (Int, String)

function main() returns ExitCode
	let b = StrBag.create()
	return 3 if b.containsWhere(function(x Int) gives x == 2) else 4
end 'main'
```
```exitcode
3
```

### A conformer's unmarked cursor does not refuse an `Iterable` extension call

<!-- test: a-file-private-cursor-conformer-and-an-iterable-extension-call -->
```maxon
typealias Int = int(i64.min to i64.max)

type BagIter uses E implements Iterator with Int
	typealias EArray = Array with E
	var items as EArray
	var i as Int

	static function create() returns Self
		return Self{items: EArray.create(0), i: 3}
	end 'create'

	function current() returns Int
		return i
	end 'current'

	function advance(mutates self) throws IterationError
		i = try i - 1 otherwise panic("out of range")
		if i <= 0 'exhausted'
			throw IterationError.exhausted
		end 'exhausted'
	end 'advance'
end 'BagIter'

type Bag uses Element implements Iterable with (Int, BIter)
	typealias BIter = BagIter with Element
	var n as Int

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function createIterator() returns BIter throws IterationError
		return BIter.create()
	end 'createIterator'

	function walk() returns Int
		var total = 0 as Int
		for x in self 'loop'
			total = try total + x otherwise panic("out of range")
		end 'loop'
		return total
	end 'walk'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let doubled = [1, 2, 3].map(function(x) gives try x + x otherwise panic("out of range"))
	let b = IntBag.create()
	return try (doubled.count() as Int + b.walk()) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: error.another-file-naming-a-file-private-cursor-is-still-refused -->
```maxon
// --- file: lib/lib.maxon
export typealias Integer = int(i64.min to i64.max)

type BagIter implements Iterator with Integer
	var i as Integer

	static function create() returns Self
		return Self{i: 3}
	end 'create'

	function current() returns Integer
		return i
	end 'current'

	function advance(mutates self) throws IterationError
		i = try i - 1 otherwise panic("out of range")
		if i <= 0 'exhausted'
			throw IterationError.exhausted
		end 'exhausted'
	end 'advance'
end 'BagIter'

type Bag implements Iterable with (Integer, BagIter)
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function createIterator() returns BagIter throws IterationError
		return BagIter.create()
	end 'createIterator'

	function walk() returns Integer
		var total = 0 as Integer
		for x in self 'loop'
			total = try total + x otherwise panic("out of range")
		end 'loop'
		return total
	end 'walk'
end 'Bag'

export function bagTotal() returns Integer
	return Bag.create().walk()
end 'bagTotal'

// --- file: main.maxon
function main() returns ExitCode
	let doubled = [1, 2, 3].map(function(x) gives x + x)
	let c = BagIter.create()
	return (doubled.count() as lib.Integer + lib.bagTotal() + c.current()) as ExitCode
end 'main'
```
```maxoncstderr
error E3008: specs/interface-extensions/error.another-file-naming-a-file-private-cursor-is-still-refused.maxon:51:10: 'BagIter' is not exported from module lib: mark it 'export' to use it from the project root
```

<!-- test: interface-extensions.a-conformers-own-declaration-still-shadows-an-extensions -->
The boundary of the rule above. `Bag` declares its own `has`, so `extension Holder`'s `has` is never
published onto it — it is not a member of any set and it does not contest one. The conformer's answer
is the only one, which is what "an extension supplies a DEFAULT implementation" means.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Holder
	function only() returns Integer
end 'Holder'

extension Holder
	function has() returns Integer
		return 1
	end 'has'
end 'Holder'

type Bag implements Holder
	static function make() returns Self
		return Self{}
	end 'make'

	function only() returns Integer
		return 3
	end 'only'

	function has() returns Integer
		return 40
	end 'has'
end 'Bag'

function main() returns ExitCode
	let b = Bag.make()
	return try b.has() + b.only() otherwise panic("out of range")
end 'main'
```
```exitcode
43
```

<!-- test: interface-extensions.a-member-the-compiler-supplies-to-a-conformer-is-the-compilers-at-every-door -->
<!-- skip: language difference: maxon's Cloneable is met by the clone() every Copyable type has, and no type declares a clone() of its own (E3006), so a conformer's or an extension's clone is refused (docs/DIFFERENCES.md: maxon's Cloneable) -->
The same boundary for a member the compiler supplies. The compiler gives every `type` a `clone`, so `extension
Iterable`'s `clone` is a default `Bag` never takes: the direct call and the call inside a generic body that
holds `Bag` as an `Iterable` both reach the compiler's copy, and the extension's body is never run.
```maxon
type Bag implements Iterable with (RangeBound, RangeIterator)
	let finish as RangeBound

	static function create(finish RangeBound) returns Self
		return Self{finish: finish}
	end 'create'

	function createIterator() returns RangeIterator throws IterationError
		return try RangeIterator.create(1, last: self.finish)
	end 'createIterator'
end 'Bag'

extension Iterable
	function clone() returns Self
		print("extension clone\n")
		return self
	end 'clone'
end 'Iterable'

function copyThroughIterable(value T) uses T returns T where T implements Iterable
	return value.clone()
end 'copyThroughIterable'

function sum(bag Bag) returns RangeBound
	var total = 0 as RangeBound
	for n in bag 'loop'
		total = total + n
	end 'loop'
	return total
end 'sum'

function main() returns ExitCode
	let bag = Bag.create(3)
	let direct = bag.clone()
	let generic = copyThroughIterable(bag)
	print("{sum(direct)} {sum(generic)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 6
```

<!-- test: interface-extensions.a-conformer-the-compiler-supplies-no-member-to-takes-the-default-at-every-door -->
<!-- skip: language difference: maxon's Cloneable is met by the clone() every Copyable type has, and no type declares a clone() of its own (E3006), so a conformer's or an extension's clone is refused (docs/DIFFERENCES.md: maxon's Cloneable) -->
The control: `Plain` has no `hash` of its own and the compiler supplies none, so it takes the extension's, through the
direct call and through a generic body that holds it as the interface. Its `clone` is the compiler's, so the extension's
`clone` is not run.
```maxon
typealias Score = int(i64.min to i64.max)

interface Keyed
	function key() returns Score
end 'Keyed'

extension Keyed
	function hash() returns HashValue
		return 99
	end 'hash'

	function clone() returns Self
		print("extension clone\n")
		return self
	end 'clone'
end 'Keyed'

type Plain implements Keyed
	static function create() returns Self
		return Self{}
	end 'create'

	function key() returns Score
		return 5
	end 'key'
end 'Plain'

function digestKeyed(value T) uses T returns HashValue where T implements Keyed
	return value.hash()
end 'digestKeyed'

function main() returns ExitCode
	let plain = Plain.create()
	let copy = plain.clone()
	print("{plain.hash()} {digestKeyed(plain)} {copy.key()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
99 99 5
```

<!-- test: interface-extensions.a-payload-free-enum-keeps-the-hash-and-equals-the-compiler-grants -->
The compiler grants a payload-free enum `hash` and `equals` as members of its own, which outrank the defaults of an
extension of an interface it implements, so an enum used as a `Map` key hashes and compares through the granted members
whatever such an extension declares under those names, at a call on the enum and through a bound alike.
```maxon
typealias Score = int(i64.min to i64.max)

interface Keyed
	function key() returns Score
end 'Keyed'

extension Keyed
	function hash() returns HashValue
		print("extension hash\n")
		return 99
	end 'hash'

	function equals(other Self) returns bool
		print("extension equals\n")
		return true
	end 'equals'
end 'Keyed'

enum Color implements Keyed
	red
	green

	function key() returns Score
		return 1
	end 'key'
end 'Color'

typealias Seen = Map with (Color, Score)

function digest(value T) uses T returns HashValue where T implements Hashable
	return value.hash()
end 'digest'

function main() returns ExitCode
	var seen = Seen.create()
	seen.upsert(Color.red, value: 1)
	seen.upsert(Color.green, value: 2)
	let sameHash = digest(Color.red) == digest(Color.green)
	let sameColor = Color.red.equals(Color.green)
	print("{seen.count()} {sameHash} {sameColor}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 false false
```

<!-- test: interface-extensions.an-enum-and-a-union-take-an-extensions-members-on-a-call-on-them-and-through-a-bound -->
An `enum` and a `union` take an interface extension's members as a `type` does: a default meets a requirement the
conformer does not declare, a member the conformer declares keeps its own, and an alias over an associated type is
instantiated at the conformer's binding. A call on the conformer and a call through a bound reach the same member.
```maxon
typealias Total = int(0 to 1000)

interface Scaled uses Unit
	function unit() returns Unit
	function label() returns String
end 'Scaled'

extension Scaled
	typealias Units = Array with Unit

	function label() returns String
		return "default"
	end 'label'

	function units() returns Units
		var all = Units{}
		all.push(self.unit())
		all.push(self.unit())
		return all
	end 'units'
end 'Scaled'

enum Coin implements Scaled with Total
	penny
	dime

	function unit() returns Total
		return match self 'which'
			penny gives 1
			dime gives 10
		end 'which'
	end 'unit'
end 'Coin'

union Weight implements Scaled with Total
	grams(amount Total)
	nothing

	function unit() returns Total
		return match self 'which'
			grams(amount) gives amount
			nothing gives 0
		end 'which'
	end 'unit'

	function label() returns String
		return "weight"
	end 'label'
end 'Weight'

function throughBound(value T) uses T returns String where T implements Scaled with Total
	return "{value.label()} {value.units().count()}"
end 'throughBound'

function main() returns ExitCode
	let coin = Coin.dime
	let weight = Weight.grams(7)
	print("{coin.label()} {coin.units().count()} | {throughBound(coin)}\n")
	print("{weight.label()} {weight.units().count()} | {throughBound(weight)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
default 2 | default 2
weight 2 | weight 2
```

<!-- test: interface-extensions.an-enums-granted-members-outrank-an-extensions-at-every-door -->
The `hash`, `equals` and `fromName` the compiler gives an enum outrank an interface extension's members of those
names: a call on the enum, a call through a bound and `==` all reach the compiler's, and an instance method of the
extension named `fromName` is a method of the enum's values beside the compiler's lookup on the type.
```maxon
interface Named
	function label() returns String
end 'Named'

extension Named
	function hash() returns HashValue
		print("extension hash\n")
		return 99
	end 'hash'

	function equals(other Self) returns bool
		print("extension equals\n")
		return true
	end 'equals'

	function fromName() returns String
		return "extension fromName"
	end 'fromName'
end 'Named'

enum Color implements Named
	red
	green

	function label() returns String
		return "color"
	end 'label'
end 'Color'

function digest(value T) uses T returns HashValue where T implements Hashable
	return value.hash()
end 'digest'

function same(a T, b T) uses T returns bool where T implements Equatable
	return a.equals(b)
end 'same'

function main() returns ExitCode
	let red = Color.red
	let green = Color.green
	let found = try Color.fromName("green") otherwise panic("no green")
	print("{red.hash() == green.hash()} {digest(red) == digest(green)} {red.equals(green)} {same(red, b: green)} {red == green} {found == green} {red.fromName()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false false false false false true extension fromName
```

<!-- test: interface-extensions.a-conformers-own-clone-beats-the-compilers-and-the-extensions -->
<!-- skip: language difference: maxon's Cloneable is met by the clone() every Copyable type has, and no type declares a clone() of its own (E3006), so a conformer's or an extension's clone is refused (docs/DIFFERENCES.md: maxon's Cloneable) -->
A `clone` the type declares itself is neither the compiler's nor the extension's: it wins at every door, whether it is
written in the type's body or in an `extension Bag implements Cloneable` of the same layer.
```maxon
type Bag implements Iterable with (RangeBound, RangeIterator)
	let finish as RangeBound

	static function create(finish RangeBound) returns Self
		return Self{finish: finish}
	end 'create'

	function createIterator() returns RangeIterator throws IterationError
		return try RangeIterator.create(1, last: self.finish)
	end 'createIterator'
end 'Bag'

type Sack implements Iterable with (RangeBound, RangeIterator)
	let finish as RangeBound

	static function create(finish RangeBound) returns Self
		return Self{finish: finish}
	end 'create'

	function createIterator() returns RangeIterator throws IterationError
		return try RangeIterator.create(1, last: self.finish)
	end 'createIterator'

	function clone() returns Sack
		print("sack clone\n")
		return Self{finish: self.finish}
	end 'clone'
end 'Sack'

extension Bag implements Cloneable
	function clone() returns Bag
		print("bag clone\n")
		return Self{finish: self.finish}
	end 'clone'
end 'Bag'

extension Iterable
	function clone() returns Self
		print("extension clone\n")
		return self
	end 'clone'
end 'Iterable'

function copyThroughIterable(value T) uses T returns T where T implements Iterable
	return value.clone()
end 'copyThroughIterable'

function main() returns ExitCode
	let bag = Bag.create(3)
	let sack = Sack.create(3)
	let bagCopy = copyThroughIterable(bag)
	let sackCopy = copyThroughIterable(sack)
	let bagDirect = bag.clone()
	let sackDirect = sack.clone()
	print("{bagCopy.finish} {sackCopy.finish} {bagDirect.finish} {sackDirect.finish}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bag clone
sack clone
bag clone
sack clone
3 3 3 3
```

### A typealias of an interface extension of another module, named through a conformer

<!-- test: interface-extensions.a-typealias-an-interface-extension-of-a-named-module-declares-is-named-through-a-conformer-in-a-body -->
`scale`'s extension of `Scaled` nests `Units` in every conformer, at the conformer's binding of `Unit`: `Meter`,
which implements `Scaled` in the root, names it as `Meter.Units` in a body, an array of `scale.Total`.
```maxon
// --- file: scale/scale.maxon
export typealias Total = int(0 to 1000)

export interface Scaled uses Unit
	function unit() returns Unit
end 'Scaled'

export extension Scaled
	export typealias Units = Array with Unit
end 'Scaled'

// --- file: main.maxon
type Meter implements scale.Scaled with scale.Total
	static function make() returns Self
		return Self{}
	end 'make'

	function unit() returns scale.Total
		return 7
	end 'unit'
end 'Meter'

function main() returns ExitCode
	var all = Meter.Units.create(0)
	all.push(Meter.make().unit())
	all.push(5)
	if all.count() != 2 then return 1
	let first = all.get(0)
	return try first as ExitCode otherwise panic("first is not an exit code")
end 'main'
```
```exitcode
7
```
