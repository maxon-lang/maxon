---
feature: generic-nested-declared-instance
status: stable
keywords: [generics, type-parameter, inner-alias, static-constructor, sizeof]
category: type-system
---

# A generic type holding a DECLARED generic over its own type parameter

## Documentation

`type Bag uses Element` may declare `typealias EChain = Inner with Element` and hold one: `var chain as EChain`. The
instance `Inner with Element` has `Bag`'s own parameter as its argument, so what it reaches of that argument is the
argument `Bag` is instantiated with: in a `Bag with String`, `sizeof(T)` inside `Inner` is the size of a `String`, and
the strings a `Bag` takes are copied and dropped as strings.

That holds for each way the instance is reached: a call on the field (`chain.count()`), a static constructor's result
(`EChain.create()`), a local bound from either, a parameter declared at the alias, a closure's parameter, the cursor of a
`for` loop built through the alias, and a chain of two nested instances. An instance over the second of two parameters is
that parameter's, not the first's.

## Tests

## Tests

### A static constructor builds the enclosing type's own nested instance

`Bag.create` is a `Self`-returning static that builds the enclosing type's own nested instance with `EChain.create()`, whose `Array with T` is made for `Element`.

<!-- test: a-static-constructor-builds-the-nested-instance -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	typealias TArray = Array with T
	var items as TArray

	static function create() returns Self
		return Self{items: TArray.create(0)}
	end 'create'

	function count() returns Int
		return items.count()
	end 'count'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	var chain as EChain

	static function create() returns Self
		return Self{chain: EChain.create()}
	end 'create'

	function size() returns Int
		return chain.count()
	end 'size'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.create()
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

### A call on the field reads the argument's size

`sizeof(T)` inside `Inner`, called on the field of a `Bag`, is the size of `Element`, which is `Int` here, so the answer is a machine word.

<!-- test: a-call-on-the-field-reads-the-forwarded-block -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(T)
	end 'slotSize'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	var chain as EChain

	static function create(x Element) returns Self where Element implements Copyable
		return Self{chain: EChain.create(x)}
	end 'create'

	function probe() returns Int
		return chain.slotSize()
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.create(7)
	return try b.probe() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

### A nested instance built into a local, held in no field

The holder declares no field at the instance at all: the instance is built into a local, and the local's calls are the instance's.

<!-- test: a-nested-instance-built-into-a-local -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	typealias TArray = Array with T
	var items as TArray

	static function create() returns Self
		return Self{items: TArray.create(0)}
	end 'create'

	function count() returns Int
		return items.count()
	end 'count'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	var n as Int

	static function make() returns Self where Element implements Droppable
		let i = EChain.create()
		return Self{n: try i.count() + 5 otherwise panic("out of range")}
	end 'make'

	function size() returns Int
		return n
	end 'size'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.make()
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

### The whole chain over a managed element

The `Bag with String` holds two strings through its nested `Inner`, and they are copied in and dropped as strings: one copy per store against one drop per destruction, with none missing and none extra.

<!-- test: the-whole-chain-over-a-managed-element -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	typealias TArray = Array with T
	var items as TArray

	static function create() returns Self
		return Self{items: TArray.create(0)}
	end 'create'

	function add(mutates self, v T) where T implements Copyable
		items.push(v.clone())
	end 'add'

	function count() returns Int
		return items.count()
	end 'count'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	var chain as EChain

	static function create() returns Self
		return Self{chain: EChain.create()}
	end 'create'

	function add(mutates self, v Element) where Element implements Copyable
		chain.add(v)
	end 'add'

	function size() returns Int
		return chain.count()
	end 'size'
end 'Bag'

typealias StrBag = Bag with String

function main() returns ExitCode
	var b = StrBag.create()
	b.add("a string long enough to be heap allocated")
	b.add("another string long enough to be heap allocated")
	return try b.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

### A parameter declared at the inner alias is an instance too

A parameter declared at the inner alias is an instance too: `c.slotSize()` in `probeVia` reads the size of the `Element` of the `Bag` it is called on.

<!-- test: a-parameter-declared-at-the-inner-alias -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(T)
	end 'slotSize'
end 'Inner'

type Bag uses Element
	export typealias EChain = Inner with Element
	var chain as EChain

	static function create(x Element) returns Self where Element implements Copyable
		return Self{chain: EChain.create(x)}
	end 'create'

	function probeVia(c EChain) returns Int
		return c.slotSize()
	end 'probeVia'

	function probe() returns Int
		return self.probeVia(chain)
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.create(7)
	return try b.probe() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

### A `for … in self` whose cursor is built through the inner alias

The loop's `createIterator()`, `current()` and `advance()` are written by the language and appear in no token. `Bag.createIterator` builds its cursor through the inner alias, and the loop walks it. The element is a concrete `Int`.

<!-- test: a-cursor-built-through-the-inner-alias-is-walked -->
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
	export typealias BIter = BagIter with Element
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
	let b = IntBag.create()
	return try b.walk() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

### An instance over the SECOND of two parameters reads that parameter's size

`Wrapper with (Small, String)` gives `Slot with U` the `String` of `U`, so `sizeof(V)` inside `Slot` is `String`'s: the same for the instance built through the wrapper and for a `Slot with String` built directly.

<!-- test: an-instance-over-the-second-parameter-of-two-reads-that-parameters-size -->
```maxon
typealias Small = int(0 to 255)

type Slot uses V where V implements Copyable
	export var v as V

	static function create(first V) returns Self
		return Self{v: first.clone()}
	end 'create'

	function slotSize() returns Count
		return sizeof(V)
	end 'slotSize'
end 'Slot'

type Wrapper uses T, U where T implements Copyable, U implements Copyable
	export typealias Inner = Slot with U
	var tag as T
	var inner as Inner

	static function create(t T, u U) returns Self
		return Self{tag: t.clone(), inner: Inner.create(u)}
	end 'create'

	function ownSize() returns Count
		return self.inner.slotSize()
	end 'ownSize'
end 'Wrapper'

typealias StrSlot = Slot with String

typealias SmallStrWrapper = Wrapper with (Small, String)

function main() returns ExitCode
	let w = SmallStrWrapper.create(3, u: "alpha {40 + 2} value long enough for a heap record")
	let concrete = StrSlot.create("x")
	print("{w.ownSize()} {concrete.slotSize()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 8
```

### A call two nested instances deep

<!-- test: a-call-on-a-field-of-a-field-both-nested-instances -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(T)
	end 'slotSize'
end 'Inner'

type Middle uses U
	typealias EChain = Inner with U
	export var chain as EChain

	static function create(x U) returns Self where U implements Copyable
		return Self{chain: EChain.create(x)}
	end 'create'
end 'Middle'

type Bag uses Element
	typealias EMiddle = Middle with Element
	var middle as EMiddle

	static function create(x Element) returns Self where Element implements Copyable
		return Self{middle: EMiddle.create(x)}
	end 'create'

	function probe() returns Int
		return self.middle.chain.slotSize()
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.create(7)
	return try b.probe() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

### A call on the nested field of a `Self`-typed parameter

`other.chain.slotSize()` reaches the same `Inner` the receiver's own `chain` does, so `probe` answers the same size for it as for `chain.slotSize()`.

<!-- test: a-call-on-the-nested-field-of-a-self-typed-parameter -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(T)
	end 'slotSize'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	export var chain as EChain

	static function create(x Element) returns Self where Element implements Copyable
		return Self{chain: EChain.create(x)}
	end 'create'

	function probe(other Self) returns Int
		return other.chain.slotSize()
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let a = IntBag.create(7)
	let b = IntBag.create(9)
	return try a.probe(b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

### A closure parameter named like a nested field denotes the parameter's instance only inside the closure

`inner` is a field over a `Pair`, whose `slotSize()` reads the size of its argument; the closure's own `inner` is an `Inner with Element`, whose `slotSize()` reads that of its own. The call after the closure is the field's.

<!-- test: a-closure-parameter-named-like-a-nested-field-calls-through-its-own-instance-and-the-field-keeps-its-own-after -->
```maxon
typealias Int = int(i64.min to i64.max)

type Pair uses A
	var w as A

	static function create(x A) returns Self where A implements Copyable
		return Self{w: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(A)
	end 'slotSize'
end 'Pair'

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function slotSize() returns Int
		return 1
	end 'slotSize'
end 'Inner'

type Bag uses Element
	typealias EPair = Pair with Element
	typealias EChain = Inner with Element
	var inner as EPair

	static function create(x Element) returns Self where Element implements Copyable
		return Self{inner: EPair.create(x)}
	end 'create'

	function probe(chain EChain) returns Int
		let g = function(inner EChain) gives inner.slotSize()
		return try g(chain) + inner.slotSize() otherwise panic("out of range")
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

typealias IntChain = Inner with Int

function main() returns ExitCode
	let b = IntBag.create(7)
	return try b.probe(IntChain.create(9)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

### A closure parameter named like a type-parameter field is not the field

<!-- test: a-closure-parameter-named-like-a-type-parameter-field-calls-a-corpus-member-of-its-own-array -->
```maxon
type Bag uses Element
	export typealias Items = Array with Element
	var current as Element

	static function create(first Element) returns Self where Element implements Copyable
		return Self{current: first.clone()}
	end 'create'

	function probe(xs Items) returns bool
		let g = function(current Items) gives current.isEmpty()
		return g(xs)
	end 'probe'

	function value() returns Element where Element implements Copyable
		return self.current.clone()
	end 'value'
end 'Bag'

typealias StrBag = Bag with String

typealias StrItems = Array with String

function main() returns ExitCode
	let b = StrBag.create("alpha {40 + 2} value long enough for a heap record")
	var xs = StrItems.create(0)
	xs.push("beta {40 + 2} value long enough for a heap record")
	print("{b.probe(xs)} {b.value()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false alpha 42 value long enough for a heap record
```

### A closure parameter that is not an instance ends with its closure

`chain` is a field over an `Inner`; the closure's `chain` is an `Int`. The call after the closure is still the field's.

<!-- test: a-closure-parameter-of-another-type-leaves-the-field-in-scope-after-it -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(T)
	end 'slotSize'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	var chain as EChain

	static function create(x Element) returns Self where Element implements Copyable
		return Self{chain: EChain.create(x)}
	end 'create'

	function probe() returns Int
		let a = chain.slotSize()
		let g = function(chain Int) gives try chain + 1 otherwise panic("out of range")
		return try a + g(1) + chain.slotSize() otherwise panic("out of range")
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.create(7)
	return try b.probe() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
18
```

### A closure parameter's extent runs through a multi-line body

The closure's body is a `match` whose arms stand on the lines after the `gives`; the parameter `e` stays an `Inner` instance through the final `end`, so the arm's `e.slotSize()` is the instance's.

<!-- test: a-closure-parameters-extent-runs-through-a-multi-line-match-body -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(T)
	end 'slotSize'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	function probe(chain EChain) returns Int
		let g = function(e EChain, pick Int) gives match pick 'arm'
			1 gives e.slotSize()
			default gives 0
		end 'arm'
		return g(chain, 1)
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

typealias IntChain = Inner with Int

function main() returns ExitCode
	let b = IntBag.create()
	return try b.probe(IntChain.create(9)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

### A forwarded size read through a cursor of a two-parameter instance

`Pairs with (bool, String)` reaches `Slot with W` through its iterator, which `map` walks. The read of `sizeof(V)` is `String`'s.

<!-- test: a-forwarded-size-read-through-a-cursor-of-a-two-parameter-instance -->
```maxon
public type Slot uses V where V implements Copyable
	var v as V

	public static function create(x V) returns Self
		return Self{v: x.clone()}
	end 'create'

	public static function measure() returns Count
		return sizeof(V)
	end 'measure'
end 'Slot'

public type PairIter uses K, W implements Iterator with Count where W implements Copyable
	public typealias Held = Slot with W
	var done as bool

	public static function create() returns Self
		return Self{done: false}
	end 'create'

	public function current() returns Count
		return Held.measure()
	end 'current'

	public function advance(mutates self) throws IterationError
		if done 'finished'
			throw IterationError.exhausted
		end 'finished'
		done = true
	end 'advance'
end 'PairIter'

public type Pairs uses Key, Value implements Iterable with (Count, PIter) where Key implements Copyable, Value implements Copyable
	public typealias PIter = PairIter with (Key, Value)
	var tag as Key
	var value as Value

	public static function create(tag Key, value Value) returns Self
		return Self{tag: tag.clone(), value: value.clone()}
	end 'create'

	public function createIterator() returns PIter throws IterationError
		return PIter.create()
	end 'createIterator'
end 'Pairs'

typealias StrPairs = Pairs with (bool, String)

function main() returns ExitCode
	let p = StrPairs.create(true, value: "alpha {40 + 2} value long enough for a heap record")
	let xs = p.map(function(n Count) gives n)
	print("{xs.count()} {try xs.get(0) otherwise 99}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 8
```

### A local bound to a longer chain is the instance the whole chain answers

`chain.peer().plain()` ends in `Plain`, not in the `Pair` that `peer` answers, so `c.slotSize()` is `Plain`'s.

<!-- test: a-local-bound-to-a-longer-chain-is-the-instance-the-whole-chain-answers -->
```maxon
typealias Int = int(i64.min to i64.max)

type Plain
	var n as Int

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	function slotSize() returns Int
		return n
	end 'slotSize'
end 'Plain'

type Pair uses A
	var w as A

	static function create(x A) returns Self where A implements Copyable
		return Self{w: x.clone()}
	end 'create'

	function plain() returns Plain
		return Plain.create()
	end 'plain'

	function slotSize() returns Int
		return sizeof(A)
	end 'slotSize'
end 'Pair'

type Inner uses T
	typealias P = Pair with T
	var p as P

	static function create(x T) returns Self where T implements Copyable
		return Self{p: P.create(x)}
	end 'create'

	function peer() returns P where T implements Copyable
		return p.clone()
	end 'peer'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	var chain as EChain

	static function create(x Element) returns Self where Element implements Copyable
		return Self{chain: EChain.create(x)}
	end 'create'

	function probe() returns Int where Element implements Copyable
		let c = chain.peer().plain()
		return c.slotSize()
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.create(7)
	return try b.probe() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

### A local bound to a method's result is the instance that method returns

`chain.peer()` answers a `Pair`, not the `Inner` that `chain` is, so `c.slotSize()` is `Pair`'s.

<!-- test: a-local-bound-to-a-methods-result-is-the-instance-the-method-returns -->
```maxon
typealias Int = int(i64.min to i64.max)

type Pair uses A
	var w as A

	static function create(x A) returns Self where A implements Copyable
		return Self{w: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(A)
	end 'slotSize'
end 'Pair'

type Inner uses T
	typealias P = Pair with T
	var p as P

	static function create(x T) returns Self where T implements Copyable
		return Self{p: P.create(x)}
	end 'create'

	function peer() returns P where T implements Copyable
		return p.clone()
	end 'peer'

	function slotSize() returns Int
		return 1
	end 'slotSize'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	var chain as EChain

	static function create(x Element) returns Self where Element implements Copyable
		return Self{chain: EChain.create(x)}
	end 'create'

	function probe() returns Int where Element implements Copyable
		let c = chain.peer()
		return c.slotSize()
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.create(7)
	return try b.probe() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

### The same through a chain of two nested fields

<!-- test: a-local-bound-to-a-methods-result-through-two-nested-fields -->
```maxon
typealias Int = int(i64.min to i64.max)

type Pair uses A
	var w as A

	static function create(x A) returns Self where A implements Copyable
		return Self{w: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(A)
	end 'slotSize'
end 'Pair'

type Inner uses T
	typealias P = Pair with T
	var p as P

	static function create(x T) returns Self where T implements Copyable
		return Self{p: P.create(x)}
	end 'create'

	function peer() returns P where T implements Copyable
		return p.clone()
	end 'peer'

	function slotSize() returns Int
		return 1
	end 'slotSize'
end 'Inner'

type Middle uses U
	typealias EChain = Inner with U
	export var b as EChain

	static function create(x U) returns Self where U implements Copyable
		return Self{b: EChain.create(x)}
	end 'create'
end 'Middle'

type Bag uses Element
	typealias EMiddle = Middle with Element
	var a as EMiddle

	static function create(x Element) returns Self where Element implements Copyable
		return Self{a: EMiddle.create(x)}
	end 'create'

	function probe() returns Int where Element implements Copyable
		let c = self.a.b.peer()
		return c.slotSize()
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let b = IntBag.create(7)
	return try b.probe() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

### A local bound to a call on a method's result

`dup` and `dupTimes` both answer `Self`, so the result is the receiver's own instance, and `c.size()` reads `bool`'s size.

<!-- test: a-local-bound-to-a-methods-result-is-the-receiver-instance -->
```maxon
type Slot uses V
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function dup() returns Self
		return Self{n: n}
	end 'dup'

	function dupTimes(times Count) returns Self
		return Self{n: times}
	end 'dupTimes'

	function size() returns Count
		return sizeof(V)
	end 'size'
end 'Slot'

type Bag uses Element
	typealias Inner = Slot with Element
	var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create()}
	end 'create'

	function probe() returns Count
		let c = self.inner.dup()
		return c.size()
	end 'probe'
end 'Bag'

typealias BoolBag = Bag with bool

function main() returns ExitCode
	let b = BoolBag.create()
	print("{b.probe()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

### A nested instance bound to a local from a `Self`-typed parameter's field

<!-- test: a-local-bound-to-the-nested-field-of-a-self-typed-parameter -->
```maxon
typealias Int = int(i64.min to i64.max)

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(T)
	end 'slotSize'
end 'Inner'

type Bag uses Element
	typealias EChain = Inner with Element
	export var chain as EChain

	static function create(x Element) returns Self where Element implements Copyable
		return Self{chain: EChain.create(x)}
	end 'create'

	function probe(other Self) returns Int where Element implements Copyable
		let peer = other.chain.clone()
		return peer.slotSize()
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

function main() returns ExitCode
	let a = IntBag.create(7)
	let b = IntBag.create(9)
	return try a.probe(b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

### Two sibling closures, each parameter its own instance

<!-- test: two-sibling-closures-name-a-parameter-alike-over-different-instances -->
```maxon
typealias Int = int(i64.min to i64.max)

type Pair uses A
	var w as A

	static function create(x A) returns Self where A implements Copyable
		return Self{w: x.clone()}
	end 'create'

	function slotSize() returns Int
		return sizeof(A)
	end 'slotSize'
end 'Pair'

type Inner uses T
	var v as T

	static function create(x T) returns Self where T implements Copyable
		return Self{v: x.clone()}
	end 'create'

	function slotSize() returns Int
		return 1
	end 'slotSize'
end 'Inner'

type Bag uses Element
	typealias EPair = Pair with Element
	typealias EChain = Inner with Element
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	function probe(chain EChain, pair EPair) returns Int
		let g = function(c EChain) gives c.slotSize()
		let h = function(c EPair) gives c.slotSize()
		return try g(chain) + h(pair) otherwise panic("out of range")
	end 'probe'
end 'Bag'

typealias IntBag = Bag with Int

typealias IntChain = Inner with Int

typealias IntPair = Pair with Int

function main() returns ExitCode
	let b = IntBag.create()
	return try b.probe(IntChain.create(9), pair: IntPair.create(7)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```
