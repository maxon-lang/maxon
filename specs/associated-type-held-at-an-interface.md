---
feature: associated-type-held-at-an-interface
status: experimental
keywords: [interface, existential, associated, uses, with, held, widening, extends]
category: types
---

# An associated type held at an interface

## Documentation

`Bag with (Integer, Cursor with Integer)` reads a bag whose associated type `Iter` is held at the interface `Cursor`:
a requirement that returns `Iter` hands back a `Cursor` value, the box of the concrete cursor with its table, and a
loop over the bag calls the cursor's own methods whatever conformer the bag is. A conformer binds the position to a
concrete cursor (`UpBag implements Bag with (Integer, UpCursor)`), and each conformer binds its own: two bags that bind
`Iter` to different cursors are walked through their own cursor's methods.

A value goes into the holding where the conformer is widened to it ("Interface values" in SUBSET.md). The type the
conformer binds must be the interface the holding names or implement it by a conformance, a generic instance and a
conformance that reaches the interface only through `extends` included; one that does not is `E3126`, whether or not
the bag is ever walked. A conformer may bind the position to the holding interface itself. Only a requirement's whole
result can be held at an interface: a held associated type that a requirement takes as a parameter is `E2015` where
the conformer is put in the holding.

A holding that names a type parameter of its own type (`Bag with (Element, Cursor with Element)` inside `type
Collector uses Element`) claims nothing at the declaration and says what it says at each instance. A value that
holds a held cursor is frozen as any value is, and bindings that differ only in a type argument, a held element or a
constrained parameter keep their own instance.

## Tests

<!-- test: held.nested-dispatch -->
`Bag`'s `Iter` is held at `Cursor`, so `createIterator()` hands back a `Cursor` value and the loop in `total` walks it
through the cursor's own methods: a bag that yields 1 to 4 sums to `10`, and a bag with nothing to yield to `0`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Element, Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type UpCursor implements Cursor with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self throws IterationError
		if limit < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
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
end 'UpCursor'

type UpBag implements Bag with (Integer, UpCursor)
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{limit: limit}
	end 'create'

	function createIterator() returns UpCursor throws IterationError
		return try UpCursor.create(self.limit)
	end 'createIterator'
end 'UpBag'

typealias IntegerCursor = Cursor with Integer

typealias IntegerBag = Bag with (Integer, IntegerCursor)

function total(source IntegerBag) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	print("{total(UpBag.create(4))}\n")
	print("{total(UpBag.create(0))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
0
```

<!-- test: held.two-conformers-bind-differently -->
`UpBag` binds `Iter` to `UpCursor` and `DownBag` binds it to `DownCursor`: two concrete cursors under one held position.
`pick` chooses the bag at run time and the loop walks whichever it holds through that cursor's own methods, so the two
bags answer `10` and `600`, and a loop over each answers their sum, `610`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Element, Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type UpCursor implements Cursor with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self throws IterationError
		if limit < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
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
end 'UpCursor'

type DownCursor implements Cursor with Integer
	var pos as Integer

	static function create(start Integer) returns Self throws IterationError
		if start < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{pos: start}
	end 'create'

	function current() returns Integer
		return try self.pos * 100 otherwise panic("out of range")
	end 'current'

	function advance(mutates self) throws IterationError
		if self.pos <= 1 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos - 1
	end 'advance'
end 'DownCursor'

type UpBag implements Bag with (Integer, UpCursor)
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{limit: limit}
	end 'create'

	function createIterator() returns UpCursor throws IterationError
		return try UpCursor.create(self.limit)
	end 'createIterator'
end 'UpBag'

type DownBag implements Bag with (Integer, DownCursor)
	let start as Integer

	static function create(start Integer) returns Self
		return Self{start: start}
	end 'create'

	function createIterator() returns DownCursor throws IterationError
		return try DownCursor.create(self.start)
	end 'createIterator'
end 'DownBag'

typealias IntegerCursor = Cursor with Integer

typealias IntegerBag = Bag with (Integer, IntegerCursor)

function total(source IntegerBag) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function makeUp() returns IntegerBag
	return UpBag.create(4)
end 'makeUp'

function makeDown() returns IntegerBag
	return DownBag.create(3)
end 'makeDown'

function pick(up bool) returns Integer
	var b = makeUp()
	if not up 'other'
		b = makeDown()
	end 'other'
	return total(b)
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	print("{pick(false)}\n")
	print("{try total(UpBag.create(4)) + total(DownBag.create(3)) otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
600
610
```

<!-- test: held.managed-values-through-the-nested-dispatch -->
The cursor a bag hands back owns heap memory, and each trip of the loop makes a `String` longer than 15 bytes. Over 200
rounds the program exits 0, which is as much the subject as the widths `224` and `232` that the two documents answer.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Lines
	function current() returns String
	function advance(mutates self) throws IterationError
end 'Lines'

interface Doc uses Walk
	function createIterator() returns Walk throws IterationError
end 'Doc'

type NumberedLines implements Lines
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self throws IterationError
		if limit < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{pos: 1, limit: limit}
	end 'create'

	function current() returns String
		return "a managed line long enough to live on the heap, number {self.pos}"
	end 'current'

	function advance(mutates self) throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'NumberedLines'

type ShoutedLines implements Lines
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self throws IterationError
		if limit < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{pos: 1, limit: limit}
	end 'create'

	function current() returns String
		return "A MANAGED LINE LONG ENOUGH TO LIVE ON THE HEAP, NUMBER {self.pos}!!"
	end 'current'

	function advance(mutates self) throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'ShoutedLines'

type PlainDoc implements Doc with NumberedLines
	let lineCount as Integer

	static function create(lineCount Integer) returns Self
		return Self{lineCount: lineCount}
	end 'create'

	function createIterator() returns NumberedLines throws IterationError
		return try NumberedLines.create(self.lineCount)
	end 'createIterator'
end 'PlainDoc'

type LoudDoc implements Doc with ShoutedLines
	let lineCount as Integer

	static function create(lineCount Integer) returns Self
		return Self{lineCount: lineCount}
	end 'create'

	function createIterator() returns ShoutedLines throws IterationError
		return try ShoutedLines.create(self.lineCount)
	end 'createIterator'
end 'LoudDoc'

typealias LineDoc = Doc with Lines

function widthOf(source LineDoc) returns Integer
	var total = 0 as Integer
	for text in source 'walk'
		total = try total + (text.byteLength() as Integer) otherwise panic("out of range")
	end 'walk'
	return total
end 'widthOf'

function main() returns ExitCode
	var i = 0 as Integer
	var plain = 0 as Integer
	var loud = 0 as Integer
	while i < 200 'many'
		plain = widthOf(PlainDoc.create(4))
		loud = widthOf(LoudDoc.create(4))
		i = i + 1
	end 'many'
	print("{plain} {loud}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
224 232
```

<!-- test: error.held-position-reaches-a-parameter -->
A held associated type that a requirement takes as a parameter is refused where a conformer is put in the holding
(`E2015`): only a requirement's whole result can be held at an interface. A result position is accepted, as the cases
above show.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor
	function current() returns Integer
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Sink uses Item
	function take(it Item) returns Integer
end 'Sink'

type OneCursor implements Cursor
	var pos as Integer

	static function create() returns Self
		return Self{pos: 7}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'

	function advance(mutates self) throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'OneCursor'

type Adder implements Sink with OneCursor
	let base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function take(it OneCursor) returns Integer
		return try self.base + it.current() otherwise panic("out of range")
	end 'take'
end 'Adder'

typealias CursorSink = Sink with Cursor

function useIt(s CursorSink) returns Integer
	return s.take(OneCursor.create())
end 'useIt'

function main() returns ExitCode
	print("{useIt(Adder.create(20))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/associated-type-held-at-an-interface/error.held-position-reaches-a-parameter.maxon:48:10: Unsupported: 'Adder' binds 'Sink's associated type 'Item' to 'OneCursor', and the 'Sink with Cursor' it is put in here holds 'Item' at the interface type 'Cursor', which the requirement 'take' names otherwise than as its whole result — a value of the interface passed in may hold any type that implements it, and a value inside another one or lent cannot be put in a box of its own where the table gives it. Hold 'Item' at an interface only where every requirement that names it returns it, or bind it to 'OneCursor'
```

<!-- test: error.a-conformer-binds-something-that-does-not-conform -->
The holding is a claim about every conformer. `OddBag` binds `Iter` to `Tally`, which does not implement `Cursor`, and
is put in a `Bag with Cursor`: `E3126`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor
	function current() returns Integer
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Tally
	var pos as Integer

	static function create() returns Self
		return Self{pos: 3}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'
end 'Tally'

type OddBag implements Bag with Tally
	let seed as Integer

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'

	function createIterator() returns Tally throws IterationError
		return Tally.create()
	end 'createIterator'
end 'OddBag'

typealias CursorBag = Bag with Cursor

function total(source CursorBag) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	print("{total(OddBag.create(1))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3126: specs/associated-type-held-at-an-interface/error.a-conformer-binds-something-that-does-not-conform.maxon:48:10: 'OddBag' binds 'Bag's associated type 'Iter' to 'Tally', and the 'Bag with Cursor' it is put in here holds 'Iter' at the interface type 'Cursor' — a value widened to it has each value of a held associated type put in a value of that interface, so the binding must implement it, and 'Tally' does not implement 'Cursor'. Declare the conformance, or hold 'Iter' at an interface that 'Tally' implements
```

<!-- test: error.a-non-conforming-binding-that-is-never-dispatched -->
The refusal needs no call. `OddBag` is put in a `Bag with Cursor` and nothing is called on it, and its binding of `Iter`
to `Tally`, which does not implement `Cursor`, is `E3126` all the same.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor
	function current() returns Integer
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Tally
	var pos as Integer

	static function create() returns Self
		return Self{pos: 3}
	end 'create'
end 'Tally'

type OddBag implements Bag with Tally
	let seed as Integer

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'

	function createIterator() returns Tally throws IterationError
		return Tally.create()
	end 'createIterator'
end 'OddBag'

typealias CursorBag = Bag with Cursor

function neverDispatches(consumes source CursorBag) returns Integer
	let held = source
	return 7
end 'neverDispatches'

function main() returns ExitCode
	print("{neverDispatches(OddBag.create(1))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3126: specs/associated-type-held-at-an-interface/error.a-non-conforming-binding-that-is-never-dispatched.maxon:41:10: 'OddBag' binds 'Bag's associated type 'Iter' to 'Tally', and the 'Bag with Cursor' it is put in here holds 'Iter' at the interface type 'Cursor' — a value widened to it has each value of a held associated type put in a value of that interface, so the binding must implement it, and 'Tally' does not implement 'Cursor'. Declare the conformance, or hold 'Iter' at an interface that 'Tally' implements
```

<!-- test: held.a-conformer-binding-the-holding-interface-itself-hands-back-a-cursor-of-its-own -->
`WeirdBag` binds `Iter` to the interface `Cursor` itself, so `makeIt()` hands back a `Cursor` value, not a conformer of one,
and the bag is read at `Bag with Cursor`. Each call gives a cursor of its own: `firstOf` advances one twice and reads
`12` for a bag seeded with `10` and `502` for one seeded with `500`, and two cursors from one bag, kept in an array, both
read `40`.
```maxon
typealias Integer = int(0 to 1000000)
typealias Cursors = Array with Cursor

interface Cursor
	function current() returns Integer
	function advance(mutates self)
end 'Cursor'

interface Bag uses Iter
	function makeIt() returns Iter
end 'Bag'

type CountCursor implements Cursor
	var pos as Integer

	static function create(start Integer) returns Self
		return Self{pos: start}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'

	function advance(mutates self)
		self.pos = try self.pos + 1 otherwise panic("range")
	end 'advance'
end 'CountCursor'

type WeirdBag implements Bag with Cursor
	var next as Integer

	static function create(seed Integer) returns Self
		return Self{next: seed}
	end 'create'

	function makeIt() returns Cursor
		return CountCursor.create(self.next)
	end 'makeIt'
end 'WeirdBag'

typealias CursorBag = Bag with Cursor

function firstOf(source CursorBag) returns Integer
	var c = source.makeIt()
	c.advance()
	c.advance()
	return c.current()
end 'firstOf'

function main() returns ExitCode
	print("{firstOf(WeirdBag.create(10))} {firstOf(WeirdBag.create(500))}\n")
	var all = Cursors.create(0)
	let bag = WeirdBag.create(40)
	all.push(bag.makeIt())
	all.push(bag.makeIt())
	for c in all 'each'
		print("{c.current()}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
12 502
40
40
```
```exitcode
0
```

<!-- test: held.the-element-is-the-enclosing-types-own-parameter -->
A generic type walks a value held at a parameterized interface over its own parameter, `Bag with (Element, Cursor with
Element)` inside `type Collector uses Element`, and stores each element in its `Array with Element`. The element of the
loop is the parameter `Element` itself, so the store is accepted.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Element, Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Collector uses Element
	typealias ElementArray = Array with Element
	export typealias ElementCursor = Cursor with Element
	export typealias ElementBag = Bag with (Element, ElementCursor)
	export var items as ElementArray

	static function create() returns Self
		return Self{items: ElementArray.create(0)}
	end 'create'

	static function from(source ElementBag) returns Self
		var result = ElementArray.create(0)
		for item in source 'collect'
			result.push(item)
		end 'collect'
		return Self{items: result}
	end 'from'
end 'Collector'

typealias IntCollector = Collector with Integer

function main() returns ExitCode
	var c = IntCollector.create()
	c.items.push(7)
	print("{c.items.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: a-use-site-binding-a-type-parameter-is-a-claim-about-each-instantiation -->
A `typealias ElementCursor = Cursor with Element` inside `type Counter uses Element` says something different at every
`Counter with X`, so nothing is claimed at the declaration. Nothing instantiates `Counter` and nothing calls
`Counter.of`, so the program is accepted and runs.
```maxon
public typealias Integer = int(i64.min to i64.max)

public interface Cursor uses Element
	function current() returns Element
	function tag() returns Integer
	function advance(mutates self) throws IterationError
end 'Cursor'

public type UpCursor implements Cursor with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self throws IterationError
		if limit < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{pos: 1, limit: limit}
	end 'create'

	function tag() returns Integer
		return self.limit
	end 'tag'

	function current() returns Integer
		return self.pos
	end 'current'

	function advance(mutates self) throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'UpCursor'

public type Counter uses Element
	export typealias ElementCursor = Cursor with Element
	export var seen as Integer

	static function of(source ElementCursor) returns Self
		return Self{seen: source.tag()}
	end 'of'
end 'Counter'

function main() returns ExitCode
	print("ok\n")
	return 0
end 'main'
```
```stdout
ok
```
```exitcode
0
```

<!-- test: held.a-conformer-binds-a-generic-instance -->
A conformer may bind a held position to a generic instance. `UpCursor uses Slot implements Cursor` is the conformance of
the declaration, and it answers for the instance `UpCursor with Integer` that `UpBag` binds `Iter` to: the bag is put in
a `Bag with Cursor`, walked, and its cursor dropped.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor
	function current() returns Integer
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type UpCursor uses Slot implements Cursor
	var pos as Integer
	let limit as Integer
	let spare as Slot

	static function create(limit Integer, spare Slot) returns Self throws IterationError where Slot implements Copyable
		if limit < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{pos: 1, limit: limit, spare: spare.clone()}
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
end 'UpCursor'

typealias IntUpCursor = UpCursor with Integer

type UpBag implements Bag with IntUpCursor
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{limit: limit}
	end 'create'

	function createIterator() returns IntUpCursor throws IterationError
		return try IntUpCursor.create(self.limit, spare: 0)
	end 'createIterator'
end 'UpBag'

typealias CursorBag = Bag with Cursor

function total(source CursorBag) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	print("{total(UpBag.create(4))}\n")
	print("{total(UpBag.create(0))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
0
```

<!-- test: held.a-generic-instance-conforming-through-extends -->
A generic type's instance conforms to an interface that extends another, and the bag holding it is read at the extended
interface. `UpCursor with Integer` implements `BiCursor with Element`, which extends `Cursor with Element`; `UpBag`
binds its `Iter` to that instance, and `total` walks it as a `Cursor with Integer`. The binding is a generic instance
and it reaches the holding only through `extends`: `held.a-conformer-binds-a-generic-instance` has the first fact
alone and `held.a-conformer-reaching-the-holding-through-extends` the second.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Cursor'

interface BiCursor uses Element extends Cursor with Element
	function retreat() throws IterationError
end 'BiCursor'

interface Bag uses Element, Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type UpCursor uses Element implements BiCursor with Element where Element implements Copyable
	var items as Array with Element
	var pos as Count

	static function create(consumes items Array with Element) returns Self throws IterationError
		if items.count() < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items, pos: 0}
	end 'create'

	function current() returns Element
		return (try self.items.get(self.pos) otherwise panic("the position is inside the items")).clone()
	end 'current'

	function advance(mutates self) throws IterationError
		let next = try self.pos + 1 otherwise panic("out of range")
		if next >= self.items.count() 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = next
	end 'advance'

	function retreat() throws IterationError
		throw IterationError.exhausted
	end 'retreat'
end 'UpCursor'

typealias Integers = Array with Integer

typealias IntUpCursor = UpCursor with Integer

type UpBag implements Bag with (Integer, IntUpCursor)
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{limit: limit}
	end 'create'

	function createIterator() returns IntUpCursor throws IterationError
		var items = Integers.create(0)
		var next = 1 as Integer
		while next <= self.limit 'fill'
			items.push(next)
			next = try next + 1 otherwise panic("out of range")
		end 'fill'
		return try IntUpCursor.create(items)
	end 'createIterator'
end 'UpBag'

typealias IntegerCursor = Cursor with Integer

typealias IntegerBag = Bag with (Integer, IntegerCursor)

function total(source IntegerBag) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	print("{total(UpBag.create(4))}\n")
	return 0
end 'main'
```
```stdout
10
```
```exitcode
0
```

<!-- test: held.a-conformer-reaching-the-holding-through-extends -->
The concrete conformer of the case above: `Tally` implements `BiCursor`, which extends `Cursor`, so its conformance
reaches the holding only through `extends`. `UpBag` binds `Iter` to it and the bag is walked at `Bag with Cursor`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor
	function current() returns Integer
	function advance(mutates self) throws IterationError
end 'Cursor'

interface BiCursor extends Cursor
	function retreat() throws IterationError
end 'BiCursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Tally implements BiCursor
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self throws IterationError
		if limit < 1 'empty'
			throw IterationError.exhausted
		end 'empty'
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

	function retreat() throws IterationError
		throw IterationError.exhausted
	end 'retreat'
end 'Tally'

type UpBag implements Bag with Tally
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{limit: limit}
	end 'create'

	function createIterator() returns Tally throws IterationError
		return try Tally.create(self.limit)
	end 'createIterator'
end 'UpBag'

typealias CursorBag = Bag with Cursor

function total(source CursorBag) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	print("{total(UpBag.create(4))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
```

<!-- test: error.a-generic-instance-whose-base-does-not-conform -->
The other direction: `Tally` declares no conformance at all, so `Tally with Integer` is no `Cursor` and the widening is
refused exactly as a plain type is (`E3126`). The message names the instance as `Tally with Integer`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor
	function current() returns Integer
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Tally uses Element
	var pos as Integer

	static function create() returns Self
		return Self{pos: 3}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'
end 'Tally'

typealias IntTally = Tally with Integer

type OddBag implements Bag with IntTally
	let seed as Integer

	static function create(seed Integer) returns Self
		return Self{seed: seed}
	end 'create'

	function createIterator() returns IntTally throws IterationError
		return IntTally.create()
	end 'createIterator'
end 'OddBag'

typealias CursorBag = Bag with Cursor

function total(source CursorBag) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	print("{total(OddBag.create(1))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3126: specs/associated-type-held-at-an-interface/error.a-generic-instance-whose-base-does-not-conform.maxon:50:10: 'OddBag' binds 'Bag's associated type 'Iter' to 'Tally with Integer', and the 'Bag with Cursor' it is put in here holds 'Iter' at the interface type 'Cursor' — a value widened to it has each value of a held associated type put in a value of that interface, so the binding must implement it, and 'Tally with Integer' does not implement 'Cursor'. Declare the conformance, or hold 'Iter' at an interface that 'Tally with Integer' implements
```

<!-- test: held.a-generic-conformer-binding-an-instance-over-its-own-parameter-is-frozen -->
`UpBag with Tally` binds `Iter` to `UpCursor with Slot`, an instance over its own parameter. The cursor of the bag is put
in a `Holder`, which is frozen in a program that spawns a service, and read through `Cursor`: `7`.

```maxon
typealias Tally = int(0 to u64.max)

interface Cursor
	function current() returns Tally
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type UpCursor uses Slot implements Cursor
	var pos as Tally
	let spare as Slot

	static function create(pos Tally, spare Slot) returns Self where Slot implements Copyable
		return Self{pos: pos, spare: spare.clone()}
	end 'create'

	function current() returns Tally
		return self.pos
	end 'current'
end 'UpCursor'

type UpBag uses Slot implements Bag with SlotCursor where Slot implements Copyable
	typealias SlotCursor = UpCursor with Slot
	let spare as Slot

	static function create(spare Slot) returns Self where Slot implements Copyable
		return Self{spare: spare.clone()}
	end 'create'

	function createIterator() returns SlotCursor throws IterationError
		return SlotCursor.create(7, spare: self.spare)
	end 'createIterator'
end 'UpBag'

typealias TallyBag = UpBag with Tally

typealias CursorBag = Bag with Cursor

type Holder
	export let cursor as Cursor

	static function create(consumes cursor Cursor) returns Self
		return Self{cursor: cursor}
	end 'create'
end 'Holder'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function pick(source CursorBag) returns Cursor
	return try source.createIterator() otherwise panic("none")
end 'pick'

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let held = freeze(Holder.create(pick(TallyBag.create(1))))
	print("{held.cursor.current()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: held.a-binding-whose-conformer-holds-a-function-value-is-frozen-and-read -->
`StepBag` binds `Bag`'s associated type to `StepCursor`, whose only field is a function value, and a `Holder` of the
`Cursor` that `pick` gives is frozen. The function value changes nothing it captures, so the frozen value is read like
any other: `held.cursor.current()` calls it and answers `2`, and `other`, a cursor of `PlainCursor`, answers `3`.
```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Cursor
	function current() returns Tally
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type PlainCursor implements Cursor
	var pos as Tally

	static function create(pos Tally) returns Self
		return Self{pos: pos}
	end 'create'

	function current() returns Tally
		return self.pos
	end 'current'
end 'PlainCursor'

type StepCursor implements Cursor
	let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'

	function current() returns Tally
		return self.step(1)
	end 'current'
end 'StepCursor'

type PlainBag implements Bag with PlainCursor
	static function create() returns Self
		return Self{}
	end 'create'

	function createIterator() returns PlainCursor throws IterationError
		return PlainCursor.create(3)
	end 'createIterator'
end 'PlainBag'

type StepBag implements Bag with StepCursor
	static function create() returns Self
		return Self{}
	end 'create'

	function createIterator() returns StepCursor throws IterationError
		return StepCursor.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))
	end 'createIterator'
end 'StepBag'

typealias CursorBag = Bag with Cursor

type Holder
	export let cursor as Cursor

	static function create(consumes cursor Cursor) returns Self
		return Self{cursor: cursor}
	end 'create'
end 'Holder'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function pick(source CursorBag) returns Cursor
	return try source.createIterator() otherwise panic("none")
end 'pick'

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let held = freeze(Holder.create(pick(StepBag.create())))
	let other = pick(PlainBag.create())
	print("{held.cursor.current()} {other.current()}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```

<!-- test: held-bindings-naming-ever-deeper-instances-are-accepted -->
`Nest` holds a value of its parameter and binds the associated type of `A` and of `B`, each held at the other, to an
instance that nests `Nest`'s own parameter one level deeper, so the conformers a bag can hand back are an unbounded
chain of ever-deeper instances. The program is accepted: a `Holder` of an `A` is frozen, and `viaA` and `viaB` take the
value as `A with B` and as `B with A`.
```maxon
typealias Tally = int(0 to u64.max)

interface A uses X
	function makeX() returns X
end 'A'

interface B uses Y
	function makeY() returns Y
end 'B'

type Nest uses T implements A with Deeper, B with Deeper where T implements Copyable
	typealias Deeper = Nest with (Nest with T)
	let n as Tally
	let held as T

	static function create(n Tally, consumes held T) returns Self
		return Self{n: n, held: held}
	end 'create'

	function makeX() returns Deeper
		return Deeper.create(try self.n + 1 otherwise panic("out of range"), held: Self{n: self.n, held: self.held.clone()})
	end 'makeX'

	function makeY() returns Deeper
		return Deeper.create(try self.n + 2 otherwise panic("out of range"), held: Self{n: self.n, held: self.held.clone()})
	end 'makeY'
end 'Nest'

typealias HeldA = A with B

typealias HeldB = B with A

typealias TextNest = Nest with String

type Holder
	export let a as A

	static function create(consumes a A) returns Self
		return Self{a: a}
	end 'create'
end 'Holder'

function viaA(source HeldA) returns Tally
	return 0
end 'viaA'

function viaB(source HeldB) returns Tally
	return 0
end 'viaB'

function main() returns ExitCode
	_ = freeze(Holder.create(TextNest.create(1, held: "held")))
	print("{viaA(TextNest.create(1, held: "held"))} {viaB(TextNest.create(2, held: "held"))}\n")
	return 0
end 'main'
```
```stdout
0 0
```
```exitcode
0
```

<!-- test: held-bindings-naming-ever-deeper-instances-over-an-unread-parameter-run -->
`Nest` binds the associated type of `A` and of `B` to an instance that nests its own parameter one level deeper, and
nothing reads that parameter. The program is accepted: a `Holder` of an `A` is frozen and read as `A with B` and as
`B with A`.

```maxon
typealias Tally = int(0 to u64.max)

interface A uses X
	function makeX() returns X
end 'A'

interface B uses Y
	function makeY() returns Y
end 'B'

type Nest uses T implements A with Deeper, B with Deeper
	typealias Deeper = Nest with (Nest with T)
	let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function makeX() returns Deeper
		return Deeper.create(try self.n + 1 otherwise panic("out of range"))
	end 'makeX'

	function makeY() returns Deeper
		return Deeper.create(try self.n + 2 otherwise panic("out of range"))
	end 'makeY'
end 'Nest'

typealias HeldA = A with B

typealias HeldB = B with A

typealias TextNest = Nest with String

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let a as A

	static function create(consumes a A) returns Self
		return Self{a: a}
	end 'create'
end 'Holder'

function viaA(source HeldA) returns Tally
	return 0
end 'viaA'

function viaB(source HeldB) returns Tally
	return 0
end 'viaB'

function viaHolder(holder Holder) returns ExitCode
	return 0
end 'viaHolder'

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	let frozen = freeze(Holder.create(TextNest.create(1)))
	print("{viaA(TextNest.create(1))} {viaB(TextNest.create(2))}\n")
	return viaHolder(frozen)
end 'main'
```
```exitcode
0
```
```stdout
0 0
```

<!-- test: held-binding-chains-follow-only-the-conformers-converted-to-an-interface -->
`Bar` binds `J`'s associated type to `Foo` over its own parameter, and `Foo` binds `I`'s to `Bar` over a `Box` of its
own. Only `Foo` is put in an `I`, and `I` holds its associated type at an interface with none of its own, so the chain
ends at `Bar` and the program is accepted.

```maxon
typealias Tally = int(0 to u64.max)

interface Plain0
	function id0() returns Tally
end 'Plain0'

interface I uses A
	function makeA() returns A
end 'I'

interface J uses B
	function makeB() returns B
end 'J'

type Box uses T
	let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

type Foo uses T implements Plain0, I with Next where T implements Copyable
	typealias Boxed = Box with T
	typealias Next = Bar with Boxed
	let held as T
	let n as Tally

	static function create(held T, n Tally) returns Self where T implements Copyable
		return Self{held: held.clone(), n: n}
	end 'create'

	function id0() returns Tally
		return self.n
	end 'id0'

	function makeA() returns Next
		return Next.create(Boxed.create(self.held), n: try self.n + 1 otherwise panic("out of range"))
	end 'makeA'
end 'Foo'

type Bar uses U implements Plain0, J with Back where U implements Copyable
	typealias Back = Foo with U
	let held as U
	let n as Tally

	static function create(held U, n Tally) returns Self where U implements Copyable
		return Self{held: held.clone(), n: n}
	end 'create'

	function id0() returns Tally
		return self.n
	end 'id0'

	function makeB() returns Back
		panic("makeB is never called")
	end 'makeB'
end 'Bar'

type Other implements Plain0, J with Other
	let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function id0() returns Tally
		return self.n
	end 'id0'

	function makeB() returns Other
		return Other.create(try self.n + 1 otherwise panic("out of range"))
	end 'makeB'
end 'Other'

typealias HeldI = I with Plain0

typealias HeldJ = J with Plain0

typealias TextFoo = Foo with String

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let i as I

	static function create(consumes i I) returns Self
		return Self{i: i}
	end 'create'
end 'Holder'

function viaI(source HeldI) returns Tally
	return 0
end 'viaI'

function viaJ(source HeldJ) returns Tally
	return 0
end 'viaJ'

function viaHolder(holder Holder) returns ExitCode
	return 0
end 'viaHolder'

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	let frozen = freeze(Holder.create(TextFoo.create("held", n: 1)))
	print("{viaI(TextFoo.create("held", n: 1))} {viaJ(Other.create(2))}\n")
	return viaHolder(frozen)
end 'main'
```
```exitcode
0
```
```stdout
0 0
```

<!-- test: held-binding-cycle-over-an-unread-parameter-runs -->
`P`, `Q` and `R` bind each other's associated types in a cycle that nests `Cell` around the parameter once, and no `T` is
stored anywhere, so the cycle builds no deeper conformer and the program is accepted.

```maxon
typealias Tally = int(0 to u64.max)

interface A uses X
	function makeX() returns X
end 'A'

type Cell uses T
	export let item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Cell'

type P uses T implements A with Next
	typealias Next = Q with T
	let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function makeX() returns Next
		return Next.create(try self.n + 1 otherwise panic("out of range"))
	end 'makeX'
end 'P'

type Q uses T implements A with Next
	typealias Next = R with (Cell with T)
	let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function makeX() returns Next
		return Next.create(try self.n + 1 otherwise panic("out of range"))
	end 'makeX'
end 'Q'

type R uses T implements A with Next
	typealias Next = P with T
	let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function makeX() returns Next
		return Next.create(try self.n + 1 otherwise panic("out of range"))
	end 'makeX'
end 'R'

typealias HeldA = A with A

typealias TextP = P with String

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

type Holder
	export let a as A

	static function create(consumes a A) returns Self
		return Self{a: a}
	end 'create'
end 'Holder'

function viaA(source HeldA) returns Tally
	return 0
end 'viaA'

function viaHolder(holder Holder) returns ExitCode
	return 0
end 'viaHolder'

function main() returns ExitCode
	let door = spawn Door.create()
	door.handle.shutdown()
	door.wait()
	let frozen = freeze(Holder.create(TextP.create(1)))
	print("{viaA(TextP.create(1))}\n")
	return viaHolder(frozen)
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: held.bindings-differing-in-a-parameter-only-a-nested-instance-reads-keep-their-own-tables -->
`Outer` binds `Bag`'s associated type to `Inner with (Wrap with (X, Y))`. `Wrap` stores only its `X`, but `Wrap.width`
reads `sizeof(Y)`, and `Inner.current` reaches it through its `where W implements Probe` bound. `Wrap with (Tally, bool)`
and `Wrap with (Tally, Tally)` are different instances, so their cursors answer `1` and `8`.

```maxon
typealias Tally = int(0 to u64.max)

interface Probe
	function width() returns Tally
end 'Probe'

interface Cursor
	function current() returns Tally
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Wrap uses X, Y implements Probe
	let x as X

	static function create(x X) returns Self where X implements Copyable
		return Self{x: x.clone()}
	end 'create'

	function width() returns Tally
		return sizeof(Y)
	end 'width'
end 'Wrap'

type Inner uses W implements Cursor where W implements Probe
	let w as W

	static function create(w W) returns Self where W implements Copyable
		return Self{w: w.clone()}
	end 'create'

	function current() returns Tally
		return self.w.width()
	end 'current'
end 'Inner'

type Outer uses X, Y implements Bag with In where X implements Copyable
	typealias Pairing = Wrap with (X, Y)
	typealias In = Inner with Pairing
	let x as X

	static function create(x X) returns Self where X implements Copyable
		return Self{x: x.clone()}
	end 'create'

	function createIterator() returns In throws IterationError
		return In.create(Pairing.create(self.x))
	end 'createIterator'
end 'Outer'

typealias Wide = int(0 to u64.max)

typealias SmallOuter = Outer with (Tally, bool)

typealias WideOuter = Outer with (Tally, Wide)

typealias CursorBag = Bag with Cursor

type Holder
	export let cursor as Cursor

	static function create(consumes cursor Cursor) returns Self
		return Self{cursor: cursor}
	end 'create'
end 'Holder'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function pick(source CursorBag) returns Cursor
	return try source.createIterator() otherwise panic("none")
end 'pick'

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let small = freeze(Holder.create(pick(SmallOuter.create(1))))
	let wide = freeze(Holder.create(pick(WideOuter.create(1))))
	print("{small.cursor.current()} {wide.cursor.current()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 8
```

<!-- test: held.bindings-differing-in-a-held-position-no-share-walk-reaches-keep-their-own-tables -->
`Item` holds its `P` only as the element of an `Array`. `Item with (Tally, String)` and `Item with (Tally, Tally)` hold
arrays of different elements, and each cursor, put in a frozen `Holder`, reads its own array: `1 1`.

```maxon
typealias Tally = int(0 to u64.max)

interface Cursor
	function current() returns Tally
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Item uses T, P implements Cursor
	export let t as T
	typealias PItems = Array with P
	export let items as PItems

	static function create(t T, items PItems) returns Self where T implements Copyable, P implements Copyable
		return Self{t: t.clone(), items: items.clone()}
	end 'create'

	function current() returns Tally
		return self.items.count()
	end 'current'
end 'Item'

type Outer uses X, Y implements Bag with In where Y implements Copyable
	typealias In = Item with (Tally, Y)
	typealias Items = Array with Y
	let y as Y

	static function create(y Y) returns Self where Y implements Copyable
		return Self{y: y.clone()}
	end 'create'

	function createIterator() returns In throws IterationError
		var items = Items.create(1, zeroed: false)
		items.push(self.y.clone())
		return In.create(1, items: items)
	end 'createIterator'
end 'Outer'

typealias TextOuter = Outer with (Tally, String)

typealias TallyOuter = Outer with (Tally, Tally)

typealias CursorBag = Bag with Cursor

type Holder
	export let cursor as Cursor

	static function create(consumes cursor Cursor) returns Self
		return Self{cursor: cursor}
	end 'create'
end 'Holder'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function pick(source CursorBag) returns Cursor
	return try source.createIterator() otherwise panic("none")
end 'pick'

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let tally = freeze(Holder.create(pick(TallyOuter.create(1))))
	let text = freeze(Holder.create(pick(TextOuter.create("a heap string long enough to allocate"))))
	print("{tally.cursor.current()} {text.cursor.current()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```

<!-- test: held.bindings-differing-in-a-constrained-position-keep-their-own-tables -->
`Item` constrains `P` with `where P implements Weigh` and reads `sizeof(P)` in `current`; the two bindings' cursors answer
`8` and `16`.

```maxon
typealias Tally = int(0 to u64.max)

interface Weigh
	function weigh() returns Tally
end 'Weigh'

type Light implements Weigh
	let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function weigh() returns Tally
		return self.n
	end 'weigh'
end 'Light'

type Heavy implements Weigh
	let n as Tally
	let m as Tally

	static function create(n Tally) returns Self
		return Self{n: n, m: n}
	end 'create'

	function weigh() returns Tally
		return try self.n + self.m otherwise panic("out of range")
	end 'weigh'
end 'Heavy'

interface Cursor
	function current() returns Tally
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Item uses T, P implements Cursor where P implements Weigh
	let t as T

	static function create(t T) returns Self where T implements Copyable
		return Self{t: t.clone()}
	end 'create'

	function current() returns Tally
		return sizeof(P) as Tally
	end 'current'
end 'Item'

type Outer uses X, Y implements Bag with In where Y implements Weigh
	typealias In = Item with (Tally, Y)
	let x as X

	static function create(x X) returns Self where X implements Copyable
		return Self{x: x.clone()}
	end 'create'

	function createIterator() returns In throws IterationError
		return In.create(1)
	end 'createIterator'
end 'Outer'

typealias LightOuter = Outer with (Tally, Light)

typealias HeavyOuter = Outer with (Tally, Heavy)

typealias CursorBag = Bag with Cursor

type Holder
	export let cursor as Cursor

	static function create(consumes cursor Cursor) returns Self
		return Self{cursor: cursor}
	end 'create'
end 'Holder'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function pick(source CursorBag) returns Cursor
	return try source.createIterator() otherwise panic("none")
end 'pick'

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let light = freeze(Holder.create(pick(LightOuter.create(1))))
	let heavy = freeze(Holder.create(pick(HeavyOuter.create(1))))
	print("{light.cursor.current()} {heavy.cursor.current()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 16
```

<!-- test: held.bindings-differing-in-a-constrained-position-nothing-reads-run -->
`Item` constrains `P` and nothing reads it, so the two bindings answer alike: `1` and `1`.

```maxon
typealias Tally = int(0 to u64.max)

interface Weigh
	function weigh() returns Tally
end 'Weigh'

type Light implements Weigh
	let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function weigh() returns Tally
		return self.n
	end 'weigh'
end 'Light'

type Heavy implements Weigh
	let n as Tally
	let m as Tally

	static function create(n Tally) returns Self
		return Self{n: n, m: n}
	end 'create'

	function weigh() returns Tally
		return try self.n + self.m otherwise panic("out of range")
	end 'weigh'
end 'Heavy'

interface Cursor
	function current() returns Tally
end 'Cursor'

interface Bag uses Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type Item uses T, P implements Cursor where P implements Weigh
	let n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function current() returns Tally
		return self.n
	end 'current'
end 'Item'

type Outer uses X, Y implements Bag with In where Y implements Weigh
	typealias In = Item with (Tally, Y)
	let x as X

	static function create(x X) returns Self where X implements Copyable
		return Self{x: x.clone()}
	end 'create'

	function createIterator() returns In throws IterationError
		return In.create(1)
	end 'createIterator'
end 'Outer'

typealias LightOuter = Outer with (Tally, Light)

typealias HeavyOuter = Outer with (Tally, Heavy)

typealias CursorBag = Bag with Cursor

type Holder
	export let cursor as Cursor

	static function create(consumes cursor Cursor) returns Self
		return Self{cursor: cursor}
	end 'create'
end 'Holder'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = try self.seen + n otherwise panic("out of range")
	end 'look'
end 'Door'

function pick(source CursorBag) returns Cursor
	return try source.createIterator() otherwise panic("none")
end 'pick'

function main() returns ExitCode
	let h = spawn Door.create()
	h.handle.shutdown()
	h.wait()
	let light = freeze(Holder.create(pick(LightOuter.create(1))))
	let heavy = freeze(Holder.create(pick(HeavyOuter.create(1))))
	print("{light.cursor.current()} {heavy.cursor.current()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1
```
