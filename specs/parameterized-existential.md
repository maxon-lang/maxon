---
feature: parameterized-existential
status: experimental
keywords: [interface, existential, witness, associated, uses, with, generic]
category: types
---

# An INSTANCE of an interface is an interface value

## Documentation

`Seq with Integer`, a `with` clause over an interface rather than over a `type`, names the interface value of `Seq` held with its associated type `Element` bound to `Integer`. It is a value of the interface exactly as the bare `Seq` is: it holds any conformer, and every method the interface requires dispatches on the conformer it holds.

What a use site writes is a claim that the compiler checks. `Seq with Integer` widened from a conformer that binds `Element` to `Integer` is accepted; widening a conformer that binds `Element` to something else to `Seq with Text` is E3127, which names the binding the conformer declares.

An associated type may be held at an interface: `Bag with (Integer, SomeCursor)`, where `SomeCursor` is itself an interface, has a requirement hand back a value of that interface, which the loop walks through its own conformer (see `specs/associated-type-held-at-an-interface.md`).

A call through a bare interface value of a requirement whose signature names an associated type is E3120, which names the fix: `Seq with Integer`. A `mutates` parameter of an interface type takes an interface value, so a conformer is held as one (`var u = Upto.create(4) as IntegerSeq`) before it is passed.

## Tests

## Tests

<!-- test: parameterized.cursor-protocol -->
**The cursor protocol through a parameterized interface value.** `Seq uses Element`, `Upto implements Seq with Integer`, and the parameter is written at the instance: `total` walks an `IntegerSeq`, whose protocol calls dispatch on the conformer it holds. A `mutates` parameter of an interface type takes only an interface value, so `u` is held as an `IntegerSeq`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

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

typealias IntegerSeq = Seq with Integer

function total(mutates source IntegerSeq) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	var u = Upto.create(4) as IntegerSeq
	print("{total(u)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
```

<!-- test: parameterized.two-conformers -->
**A call through a parameterized interface value dispatches on the conformer it holds.** Two conformers reach one parameter, and which one is decided at run time, so the two answers differ.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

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

type Down implements Seq with Integer
	var pos as Integer

	static function create(start Integer) returns Self
		return Self{pos: start}
	end 'create'

	function current() returns Integer
		return self.pos
	end 'current'

	function advance(mutates self) throws IterationError
		if self.pos <= 1 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos - 1
	end 'advance'
end 'Down'

typealias IntegerSeq = Seq with Integer

function total(mutates source IntegerSeq) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function makeUp() returns IntegerSeq
	return Upto.create(4)
end 'makeUp'

function makeDown() returns IntegerSeq
	return Down.create(3)
end 'makeDown'

function pick(up bool) returns Integer
	var s = makeUp()
	if not up 'other'
		s = makeDown()
	end 'other'
	return total(s)
end 'pick'

function main() returns ExitCode
	print("{pick(true)}\n")
	print("{pick(false)}\n")
	var upTwo = Upto.create(2) as IntegerSeq
	var downTwo = Down.create(2) as IntegerSeq
	print("{try total(upTwo) + total(downTwo) otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
6
6
```

<!-- test: parameterized.managed-values -->
**The value the loop hands the body is an owned heap record.** The interface is parameterized and the traversal element is a `String` the conformer makes per call, so each trip releases it exactly once. A leak or a double release is a non-zero exit here, not a wrong number.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Lines uses Tag
	function tag() returns Tag
	function current() returns String
	function advance(mutates self) throws IterationError
end 'Lines'

type Numbered implements Lines with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{pos: 1, limit: limit}
	end 'create'

	function tag() returns Integer
		return self.limit
	end 'tag'

	function current() returns String
		return "a managed line long enough to live on the heap, number {self.pos}"
	end 'current'

	function advance(mutates self) throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'Numbered'

typealias IntegerLines = Lines with Integer

function widthOf(mutates source IntegerLines) returns Integer
	var total = 0 as Integer
	for text in source 'walk'
		total = try total + (text.byteLength() as Integer) otherwise panic("out of range")
	end 'walk'
	return try total + source.tag() otherwise panic("out of range")
end 'widthOf'

function main() returns ExitCode
	var i = 0 as Integer
	var seen = 0 as Integer
	while i < 200 'many'
		var source = Numbered.create(4) as IntegerLines
		seen = widthOf(source)
		i = i + 1
	end 'many'
	print("{seen}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
228
```

<!-- test: parameterized.early-exits -->
**The per-trip release on the exits the fall-through case cannot reach.** A `return` out of the body and a `break` each leave a per-trip value live; over 200 rounds a missed release is exit 101 and a double release is a fault.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Lines uses Tag
	function tag() returns Tag
	function current() returns String
	function advance(mutates self) throws IterationError
end 'Lines'

type Numbered implements Lines with Integer
	var pos as Integer
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{pos: 1, limit: limit}
	end 'create'

	function tag() returns Integer
		return self.limit
	end 'tag'

	function current() returns String
		return "a managed line long enough to live on the heap, number {self.pos}"
	end 'current'

	function advance(mutates self) throws IterationError
		if self.pos >= self.limit 'atTheLast'
			throw IterationError.exhausted
		end 'atTheLast'
		self.pos = self.pos + 1
	end 'advance'
end 'Numbered'

typealias IntegerLines = Lines with Integer

function returnsOutOfTheBody(mutates source IntegerLines) returns Integer
	for text in source 'walk'
		if text.byteLength() > 0 'theFirst'
			return text.byteLength() as Integer
		end 'theFirst'
	end 'walk'
	return 0
end 'returnsOutOfTheBody'

function breaksOutOfTheBody(mutates source IntegerLines) returns Integer
	var total = 0 as Integer
	for text in source 'walk'
		total = try total + (text.byteLength() as Integer) otherwise panic("out of range")
		if total > 100 'enough'
			break
		end 'enough'
	end 'walk'
	return total
end 'breaksOutOfTheBody'

function main() returns ExitCode
	var i = 0 as Integer
	var returned = 0 as Integer
	var broke = 0 as Integer
	while i < 200 'many'
		var first = Numbered.create(30) as IntegerLines
		var second = Numbered.create(30) as IntegerLines
		returned = returnsOutOfTheBody(first)
		broke = breaksOutOfTheBody(second)
		i = i + 1
	end 'many'
	print("{returned} {broke}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
56 112
```

<!-- test: parameterized.every-producer-of-one -->
Every way a program can hand a parameterized interface value on: a call result, a local binding, and a struct field declared at the instance. Each hands on the conformer the value holds.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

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

typealias IntegerSeq = Seq with Integer

type Holder
	export var seq as IntegerSeq

	static function create(consumes seq IntegerSeq) returns Self
		return Self{seq: seq}
	end 'create'
end 'Holder'

function makeSeq(limit Integer) returns IntegerSeq
	return Upto.create(limit)
end 'makeSeq'

function fromCall(limit Integer) returns Integer
	var sum = 0 as Integer
	for item in makeSeq(limit) 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'fromCall'

function fromLocal(limit Integer) returns Integer
	var s = makeSeq(limit)
	var sum = 0 as Integer
	for item in s 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'fromLocal'

function fromField(mutates h Holder) returns Integer
	var sum = 0 as Integer
	for item in h.seq 'walk'
		sum = try sum + item otherwise panic("out of range")
	end 'walk'
	return sum
end 'fromField'

function main() returns ExitCode
	print("{fromCall(4)}\n")
	print("{fromLocal(4)}\n")
	var h = Holder.create(makeSeq(4))
	print("{fromField(h)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
10
10
```

<!-- test: error.a-conformer-is-not-widened-to-a-binding-it-does-not-have -->
A written binding is a claim, and a false one is refused where it is used. `Upto` binds `Element` to `Integer`; widening it to `Seq with Text` is refused (E3127), because a dispatch through that value would reach an implementation written for the other binding.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Text = int(0 to 255)

interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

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

typealias TextSeq = Seq with Text

function total(mutates source TextSeq) returns Integer
	var sum = 0 as Integer
	for item in source 'walk'
		sum = try sum + (item as Integer) otherwise panic("out of range")
	end 'walk'
	return sum
end 'total'

function main() returns ExitCode
	var u = Upto.create(4) as TextSeq
	return try total(u) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3127: <fragment>:42:25: cannot widen 'Upto' to the existential type 'Seq' with its associated type 'Element' bound to 'Text' — 'Upto' binds 'Element' to 'Integer'. A dispatch through this value is emitted against the binding the site claims and would reach an impl written for the other one. Write the binding the conformer declares, or widen a conformer that binds 'Element' to 'Text'
```

<!-- test: parameterized.associated-type-held-at-an-interface -->
**An associated type held at an interface.** `Iter` is bound to an interface, so `createIterator()` hands back a value of the interface `Cursor`, which the loop walks through its own conformer (see `specs/associated-type-held-at-an-interface.md`).
```maxon
typealias Integer = int(i64.min to i64.max)

interface Cursor uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Cursor'

interface Bag uses Element, Iter
	function createIterator() returns Iter throws IterationError
end 'Bag'

type UptoCursor implements Cursor with Integer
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
end 'UptoCursor'

type Upto implements Bag with (Integer, UptoCursor)
	let limit as Integer

	static function create(limit Integer) returns Self
		return Self{limit: limit}
	end 'create'

	function createIterator() returns UptoCursor throws IterationError
		return try UptoCursor.create(self.limit)
	end 'createIterator'
end 'Upto'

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
	let u = Upto.create(4)
	print("{total(u)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
```

<!-- test: error.associated-type-bound-to-an-existential-alias -->
A conformance whose binding is spelled as an alias of an interface instance is the bare interface's binding all the same: a call through a bare `Taker` is E3120, which names the fix, `Taker with <binding>`.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Seq uses Element
	function current() returns Element
	function advance(mutates self) throws IterationError
end 'Seq'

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

typealias IntegerSeq = Seq with Integer

interface Taker uses Element
	function take(e Element) returns Integer
end 'Taker'

type Runner implements Taker with IntegerSeq
	let base as Integer

	static function create(base Integer) returns Self
		return Self{base: base}
	end 'create'

	function take(e IntegerSeq) returns Integer
		return try self.base + e.current() otherwise panic("out of range")
	end 'take'
end 'Runner'

function useIt(t Taker) returns Integer
	return t.take(Upto.create(11))
end 'useIt'

function main() returns ExitCode
	print("{useIt(Runner.create(20))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3120: specs/parameterized-existential/error.associated-type-bound-to-an-existential-alias.maxon:48:11: 'Taker.take' names the associated type 'Element', and a value of the bare 'Taker' holds a value of any type that implements it, whatever that type binds 'Element' to, so nothing here says what the call takes or gives: declare the value at 'Taker with <binding>', which says it
```

<!-- test: a-call-result-carries-the-instance-its-declared-return-names -->
```maxon
interface Source uses Element
	function first() returns Element
end 'Source'

type Cell implements Source with String
	var text as String

	static function of(text String) returns Self
		return Self{text: text.clone()}
	end 'of'

	function first() returns String
		return text.clone()
	end 'first'
end 'Cell'

typealias TextSource = Source with String

function makeSource() returns TextSource
	return Cell.of("from a call")
end 'makeSource'

function main() returns ExitCode
	let s = makeSource()
	print("{s.first()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
from a call
```

<!-- test: a-generic-alias-binding-agrees-with-the-conformers-instance -->
```maxon
typealias Measure = int(0 to 1000)

typealias Items = Array with Measure

interface Source uses Element
	function first() returns Element
end 'Source'

type Cell implements Source with Items
	var n as Items

	static function of(n Items) returns Self
		return Self{n: n.clone()}
	end 'of'

	function first() returns Items
		return n.clone()
	end 'first'
end 'Cell'

typealias ItemsSource = Source with Items

function makeSource() returns ItemsSource
	return Cell.of([500, 7])
end 'makeSource'

function firstOf(s ItemsSource) returns ExitCode
	let v = s.first()
	let first = try v.get(0) otherwise 0
	return try (first - 400) as ExitCode otherwise panic("out of range")
end 'firstOf'

function main() returns ExitCode
	return firstOf(makeSource())
end 'main'
```
```exitcode
100
```
