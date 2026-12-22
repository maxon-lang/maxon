---
feature: interface-extensions
status: stable
keywords: [extension, interface, method]
category: type-system
---

# Interface Extensions

## Documentation

An `extension` adds methods to an interface that every type implementing it has. Unlike a requirement, which each conforming type implements, an extension method has one implementation, written once in the extension and available on every conformer.

### Extension Declaration

An extension is declared with the `extension` keyword followed by an interface name:

```maxon
typealias Score = int(0 to 1000)

interface Countable
	function value() returns Score
end 'Countable'

extension Countable
	function count() returns Score
		return 42
	end 'count'
end 'Countable'
```

### How Extensions Work

1. The method is available on every type that implements the interface.
2. `self` is the conforming value, whatever its type.
3. An extension method may call any method the interface requires.
4. The interface's associated types are the conformer's own bindings.

### A Conformer's Own Declaration

An extension supplies a default. A type that declares a method of the same name uses its own, and the extension's is not a member of that type.

A name the compiler supplies to every type, `clone` among them, cannot be declared by an extension or by a type (E3006).

### Using Associated Types

An extension may use the interface's associated types, which are the concrete type's bindings:

```maxon
typealias Score = int(0 to 1000)

interface Container uses Element
	function get(index Score) returns Element
end 'Container'

extension Container
	function first() returns Element
		return self.get(0)
	end 'first'
end 'Container'
```

Called on a type that implements `Container with Score`, `first` returns a `Score`.

### Transitive Extensions

Extensions of an interface are available on the types that implement an interface that extends it. If interface `B` extends interface `A`, the extensions of `A` are available on types implementing `B`.

### The Library's Iterable Extensions

The library's `Iterable` has extension methods such as `map` and `filter`, which work on any `Iterable` type: `Array`, `Set`, `Map` and a type of your own.


## Tests

## Tests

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
A closure declared inside an interface-extension body. `Tagger.bump` is available on `Three`, and the inline `function(x Integer) gives x + one` literal inside it is the conformer's own: only the outer `tag()` call depends on the conformer, and the closure body is a plain `Integer` sum.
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
A closure declared inside an interface-extension body whose body depends on the conformer: it calls `tag()`, which resolves through the receiver's own type. With two conformers each extension method runs its own conformer's `tag`, so `Seven.callTag` computes `7*2`, not `3*2`. The expected result of `a.callTag() + b.callTag()` is `3*2 + 7*2 = 20`.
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
An `extension <Interface>` whose interface no type implements does not make the interface's associated-type names spellable at file scope. `function f(x Element)` below is refused: `Element` names no declared type outside the interface, so the answer is E3011, the same as for any other unknown type.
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
The same refusal where `f` returns a generic instance: the one name `Element` is unknown at the parameter, and the program gives that single refusal rather than a second error about the instance. `Box.of` takes its value `consumes`, and `get` copies a `T` so it carries the bound `where T implements Copyable`.
```maxon
typealias Num = int(0 to 1000)

type Box uses T
	export var v as T

	static function of(consumes x T) returns Box
		return Box{v: x}
	end 'of'

	function get() returns T where T implements Copyable
		return self.v.clone()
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
`implements Tagged with Integer, Held with Integer` and `implements Held with Integer, Tagged with Integer` are the same clause, so they publish the same extension methods: `MarkerFirst` and `HeldFirst` both have `heldAgain`, which the `extension Held` gives each of them, and the exit code is 20 + 21. Which interface is named after a `with` does not change which extensions arrive.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Tagged uses Tag
	function tag() returns Tag
end 'Tagged'

interface Held uses Item
	function held() returns Item
end 'Held'

extension Held
	function heldAgain() returns Item
		return self.held()
	end 'heldAgain'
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
	return try a.heldAgain() + b.heldAgain() otherwise panic("out of range")
end 'main'
```
```exitcode
41
```

<!-- test: conformance-clause-order-reaches-an-enum-too -->
The same clause on the other declaration kind. `Slow` writes `implements Tagged with Code, Error` and `Quick` writes `implements Error, Tagged with Code`: in both the `Error` is a conformance, so each meets the bound `E implements Error` of `seen`, and `Point.digest` throws `Slow`, which `Digest` requires, so a call through `Box` takes the success edge to 20 or the handler to 55.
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

enum Quick implements Error, Tagged with Code
	tooBig

	function tag() returns Code
		return 2
	end 'tag'
end 'Quick'

function seen(e E) uses E returns Code where E implements Error
	return 0
end 'seen'

interface Digest
	function digest() returns Code throws Slow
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

	static function create(consumes item T) returns Self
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
	let marks = seen(Slow.tooSmall)
	let more = seen(Quick.tooBig)
	return try (good.itemDigest() + bad.itemDigest() + marks + more) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
75
```

<!-- test: error.an-enum-clause-without-error-is-not-an-error-bound -->
An enum whose clause is `implements Tagged with Code` has no `Error` conformance, so it does not meet the bound `E implements Error`.
```maxon
typealias Code = int(0 to u32.max)

interface Tagged uses Tag
	function tag() returns Tag
end 'Tagged'

enum Slow implements Tagged with Code
	tooSmall

	function tag() returns Code
		return 1
	end 'tag'
end 'Slow'

function seen(e E) uses E returns Code where E implements Error
	return 0
end 'seen'

function main() returns ExitCode
	return try seen(Slow.tooSmall) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3017: <fragment>:21:13: 'Slow' must be Error for 'E': declare 'enum Slow implements Error'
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
error E3057: <fragment>:28:18: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
```Maxoncstderr:x64-windows
error E2008: specs/interface-extensions/error.mismatched-extension-end-label.maxon:12:1: Mismatched end label: expected 'Countable', got 'Countables'
error E3057: specs/interface-extensions/error.mismatched-extension-end-label.maxon:28:18: the value may not fit ExitCode (0 to 4294967295); handle the failure with 'try', or check the operands first with an 'if' that rules it out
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
The library's `Iterable` extension methods `map` and `filter` run on a two-parameter `Map` and on a `Set`.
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

<!-- test: interface-extensions.error.an-extension-member-named-clone-is-refused -->
The compiler gives every `type` a `clone`, so an `extension Iterable` that declares a `clone` is refused (E3006): the name is built in for every type, so no default of that name is left for a conformer to take.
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

function copyThroughIterable(value T) uses T returns T where T implements Iterable with (RangeBound, RangeIterator) and Copyable
	return value.clone()
end 'copyThroughIterable'

function sum(bag Bag) returns RangeBound
	var total = 0 as RangeBound
	for n in bag 'loop'
		total = try total + n otherwise panic("out of range")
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
```maxoncstderr
error E3006: <fragment>:15:11: 'clone' is built in for every type; name the method something else
```

<!-- test: interface-extensions.a-conformer-the-compiler-supplies-no-member-to-takes-the-default-at-every-door -->
The control: `Plain` has no `hash` of its own and the compiler supplies none, so it takes the extension's, through the direct call and through a generic body that holds it as the interface. Its `clone` is the compiler's, and the copy answers `key`.
```maxon
typealias Score = int(i64.min to i64.max)

interface Keyed
	function key() returns Score
end 'Keyed'

extension Keyed
	function hash() returns HashValue
		return 99
	end 'hash'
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

<!-- test: interface-extensions.error.a-clone-declared-by-a-type-or-an-extension-is-refused -->
A `clone` declared in a type's body, in an `extension` of the type that implements `Cloneable`, and in an `extension` of an interface is each refused (E3006), because every type already has the compiler's `clone`.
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

function copyThroughIterable(value T) uses T returns T where T implements Iterable with (RangeBound, RangeIterator) and Copyable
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
```maxoncstderr
error E3006: <fragment>:25:11: 'clone' is built in for every type; name the method something else
error E3006: <fragment>:32:11: 'clone' is built in for every type; name the method something else
error E3006: <fragment>:39:11: 'clone' is built in for every type; name the method something else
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

### A bare call of an inherited requirement

<!-- test: interface-extensions.a-bare-call-of-a-requirement-inherited-from-iterable-runs -->
`createIterator` is a requirement that `Walkable` inherits from the library's `Iterable`: in an extension of `Walkable`
the bare call is the call on `self`, and needs no `export` of the requirement.
```maxon
typealias Int = int(i64.min to i64.max)

typealias Ints = Array with Int

typealias Walk = ArrayIterator with Int

interface Walkable uses E, I extends Iterable with (E, I) where I implements Iterator with E, I implements Droppable
end 'Walkable'

extension Walkable
	function length() returns Int
		var it = try createIterator() otherwise return 0
		var n = 1 as Int
		while true 'walk'
			try it.advance() otherwise break
			n = try n + 1 otherwise panic("too many")
		end 'walk'
		return n
	end 'length'
end 'Walkable'

type Row implements Walkable with (Int, Walk)
	var items as Ints

	static function make() returns Self
		return Self{items: [3, 4, 5]}
	end 'make'

	function createIterator() returns Walk throws IterationError
		return try items.createIterator()
	end 'createIterator'
end 'Row'

function main() returns ExitCode
	return try Row.make().length() as ExitCode otherwise panic("small")
end 'main'
```
```exitcode
3
```

<!-- test: interface-extensions.a-bare-call-of-a-requirement-inherited-from-another-module-is-the-call-on-self -->
`measure`'s extension of `shape.Solid` calls bare, directly and in a closure, the requirements that `Solid` inherits
from `shape.Sized`, none of which is marked `export`.
```maxon
// --- file: shape/shape.maxon
export typealias Total = int(0 to 1000)

export interface Sized
	function side() returns Total
	function scaled(factor Total) returns Total
end 'Sized'

export interface Solid extends Sized
	function depth() returns Total
end 'Solid'

// --- file: measure/measure.maxon
export typealias Reading = int(0 to 1000)

export extension shape.Solid
	export function measured() returns Reading
		let grow = function(n shape.Total) returns shape.Total gives scaled(n)
		return try side() + scaled(2) + depth() + grow(3) otherwise panic("too large")
	end 'measured'
end 'Solid'

// --- file: main.maxon
type Cube implements shape.Solid
	static function make() returns Self
		return Self{}
	end 'make'

	function side() returns shape.Total
		return 1
	end 'side'

	function scaled(factor shape.Total) returns shape.Total
		return try factor * 10 otherwise panic("too large")
	end 'scaled'

	function depth() returns shape.Total
		return 4
	end 'depth'
end 'Cube'

function main() returns ExitCode
	let measured = Cube.make().measured() as measure.Reading
	return try measured as ExitCode otherwise panic("not an exit code")
end 'main'
```
```exitcode
55
```
