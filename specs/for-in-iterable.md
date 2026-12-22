---
feature: for-in-iterable
status: experimental
keywords: [for, iteration, Iterable, createIterator, cursor, IterationError, empty, extension]
category: control-flow
---

## Documentation

# `for … in` over an `Iterable`

`stdlib/Interfaces.maxon` states the traversal protocol in two halves. **`Iterator`** is
`current()` + a throwing `advance()`, and the compiler has walked that directly since conditional extensions.
**`Iterable`** is `createIterator()`, *"used by for-in loops"* — a factory the loop calls ONCE, in the
preheader, to obtain the cursor it then walks. This file is the second half.

The source is replaced by its cursor and the loop is the cursor loop, unchanged
(`Parser.materializeIterableIterationSource`, the `Map`-becomes-its-entries rewrite one interface over).
Two rules decide what happens:

- **A source that already IS a cursor is left alone.** An iterator may itself declare `createIterator`
  (the identity passthrough), and `for x in iter` over a
  half-consumed iterator must resume from where it stands rather than restarting. So the cursor
  protocol is tested first and wins.
- **A THROWING `createIterator()` reports EMPTINESS by throwing**, which is exactly what the protocol
  says (*"the constructor throws `IterationError.exhausted` on empty"*). That path ran no trips and owns
  no cursor, so it leaves the loop by an entry edge of its own that rejoins PAST the loop's exit drops.

⚠ **Seeding the loop's error flag with the factory's is not enough, and the difference is a SIGSEGV.**
The first cut did exactly that: the header's `flag == 0` test then correctly ran zero trips, and the
exit block went on to call `__destruct_<Cursor>` on the throw path's leftover return register. Control
flow and OWNERSHIP are two answers, and the compiler's ownership is static — one owner, dropped at one point,
with no conditional-drop form — so the path that owns nothing may not reach the point that drops.

`createIterator()` may also be INFALLIBLE, in which case the loop cannot learn the collection is empty
and the protocol's positioning invariant is the conformer's to keep.

A factory throwing anything but `IterationError` is refused: the loop absorbs what it throws without
binding it, which is sound for a payload-free enum and would leak for one carrying a managed payload —
the same rule `advance()`'s clause is pinned by.

## Tests

<!-- test: for-in-iterable.walks-the-cursor-the-factory-returns -->
The factory is called once and the loop walks what it returns. `IntSeq` declares no `current`/`advance`
of its own — only `createIterator` — so nothing but the `Iterable` half is available here.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type IntCursor
	var items as IntArray
	var pos as Integer

	static function create(items IntArray) returns Self throws IterationError
		if items.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items.clone(), pos: 0}
	end 'create'

	function current() returns Integer
		return try self.items.get(try self.pos as ElementIndex otherwise panic("out of range")) otherwise panic("oob")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try self.pos + 1 otherwise panic("out of range")) >= (self.items.count() as Integer) 'atEnd'
			throw IterationError.exhausted
		end 'atEnd'
		self.pos = try self.pos + 1 otherwise panic("out of range")
	end 'advance'
end 'IntCursor'

type IntSeq
	var items as IntArray

	static function create(items IntArray) returns Self
		return Self{items: items.clone()}
	end 'create'

	function createIterator() returns IntCursor throws IterationError
		return try IntCursor.create(self.items)
	end 'createIterator'
end 'IntSeq'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(10)
	a.push(20)
	a.push(30)
	let s = IntSeq.create(a)
	var sum = 0 as Integer
	for v in s 'each'
		sum = try sum + v otherwise panic("out of range")
	end 'each'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
60
```

<!-- test: for-in-iterable.an-empty-collection-runs-zero-trips-and-drops-nothing -->
⭐ **THE CASE THE SEEDED-FLAG LOWERING SEGFAULTED ON.** The factory throws `exhausted`, the loop runs
zero trips, and the cursor it did NOT return must not be destructed. Exit 0 with no leak is the whole
assertion; the carried `sum` reading its pre-loop value at the join is the other half.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type IntCursor
	var items as IntArray
	var pos as Integer

	static function create(items IntArray) returns Self throws IterationError
		if items.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items.clone(), pos: 0}
	end 'create'

	function current() returns Integer
		return try self.items.get(try self.pos as ElementIndex otherwise panic("out of range")) otherwise panic("oob")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try self.pos + 1 otherwise panic("out of range")) >= (self.items.count() as Integer) 'atEnd'
			throw IterationError.exhausted
		end 'atEnd'
		self.pos = try self.pos + 1 otherwise panic("out of range")
	end 'advance'
end 'IntCursor'

type IntSeq
	var items as IntArray

	static function create(items IntArray) returns Self
		return Self{items: items.clone()}
	end 'create'

	function createIterator() returns IntCursor throws IterationError
		return try IntCursor.create(self.items)
	end 'createIterator'
end 'IntSeq'

function total(s IntSeq) returns Integer
	var sum = 7 as Integer
	for v in s 'each'
		sum = try sum + v otherwise panic("out of range")
	end 'each'
	return sum
end 'total'

function main() returns ExitCode
	let empty = IntSeq.create(IntArray.create(0))
	print("empty={total(empty)}\n")
	var a = IntArray.create(0)
	a.push(1)
	a.push(2)
	print("filled={total(IntSeq.create(a))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
empty=7
filled=10
```

<!-- test: for-in-iterable.break-and-return-leave-an-iterable-loop -->
Every exit a cursor loop already had works over an `Iterable` source, on the empty collection too — the
join the empty entry edge forces must merge the carried bindings, not bypass them.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type IntCursor
	var items as IntArray
	var pos as Integer

	static function create(items IntArray) returns Self throws IterationError
		if items.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items.clone(), pos: 0}
	end 'create'

	function current() returns Integer
		return try self.items.get(try self.pos as ElementIndex otherwise panic("out of range")) otherwise panic("oob")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try self.pos + 1 otherwise panic("out of range")) >= (self.items.count() as Integer) 'atEnd'
			throw IterationError.exhausted
		end 'atEnd'
		self.pos = try self.pos + 1 otherwise panic("out of range")
	end 'advance'
end 'IntCursor'

type IntSeq
	var items as IntArray

	static function create(items IntArray) returns Self
		return Self{items: items.clone()}
	end 'create'

	function createIterator() returns IntCursor throws IterationError
		return try IntCursor.create(self.items)
	end 'createIterator'
end 'IntSeq'

function firstOver(s IntSeq, floor Integer) returns Integer
	var found = 0 as Integer
	for v in s 'each'
		if v > floor 'hit'
			found = v
			break
		end 'hit'
	end 'each'
	return found
end 'firstOver'

function earlyReturn(s IntSeq) returns Integer
	for v in s 'each'
		return v
	end 'each'
	return 0
end 'earlyReturn'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(10)
	a.push(20)
	a.push(30)
	let filled = IntSeq.create(a)
	let empty = IntSeq.create(IntArray.create(0))
	print("break={firstOver(filled, floor: 15)} breakEmpty={firstOver(empty, floor: 15)}\n")
	print("return={earlyReturn(filled)} returnEmpty={earlyReturn(empty)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
break=20 breakEmpty=0
return=10 returnEmpty=0
```

<!-- test: for-in-iterable.an-infallible-factory-needs-no-entry-edge -->
A `createIterator()` that cannot throw seeds the header at the first element exactly as a bare cursor
source does, and the loop grows no second entry edge.
```maxon
typealias Integer = int(i64.min to i64.max)

type Countdown
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function current() returns Integer
		return self.n
	end 'current'

	function advance(mutates self) throws IterationError
		if self.n <= 1 'done'
			throw IterationError.exhausted
		end 'done'
		self.n = self.n - 1
	end 'advance'
end 'Countdown'

type Countable
	var start as Integer

	static function create(start Integer) returns Self
		return Self{start: start}
	end 'create'

	function createIterator() returns Countdown
		return Countdown.create(self.start)
	end 'createIterator'
end 'Countable'

function main() returns ExitCode
	let c = Countable.create(4)
	var sum = 0 as Integer
	for v in c 'each'
		sum = try sum + v otherwise panic("out of range")
	end 'each'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: for-in-iterable.a-cursor-that-is-also-a-factory-is-walked-as-a-cursor -->
⭐ The precedence rule. `Resumable` supplies BOTH halves; iterating it must resume from where it stands
rather than calling its own factory and restarting. `main` advances twice before the loop, so a restart
would sum 100 and resuming sums 70.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Resumable
	var items as IntArray
	var pos as Integer

	static function create(items IntArray) returns Self
		return Self{items: items.clone(), pos: 0}
	end 'create'

	function current() returns Integer
		return try self.items.get(try self.pos as ElementIndex otherwise panic("out of range")) otherwise panic("oob")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try self.pos + 1 otherwise panic("out of range")) >= (self.items.count() as Integer) 'atEnd'
			throw IterationError.exhausted
		end 'atEnd'
		self.pos = try self.pos + 1 otherwise panic("out of range")
	end 'advance'

	function createIterator() returns Resumable
		return Resumable.create(self.items)
	end 'createIterator'
end 'Resumable'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(10)
	a.push(20)
	a.push(30)
	a.push(40)
	var it = Resumable.create(a)
	try it.advance() otherwise panic("advance")
	try it.advance() otherwise panic("advance")
	var sum = 0 as Integer
	for v in it 'each'
		sum = try sum + v otherwise panic("out of range")
	end 'each'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
70
```

<!-- test: error.a-factory-throwing-another-error-is-refused -->
The loop absorbs what the traversal protocol throws without binding it, so the error type is pinned to
the payload-free `IterationError` — `advance()`'s rule, applied to the factory.
```maxon
typealias Integer = int(i64.min to i64.max)

enum BuildError implements Error
	broken
end 'BuildError'

type Countdown
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function current() returns Integer
		return self.n
	end 'current'

	function advance(mutates self) throws IterationError
		if self.n <= 1 'done'
			throw IterationError.exhausted
		end 'done'
		self.n = self.n - 1
	end 'advance'
end 'Countdown'

type Countable
	var start as Integer

	static function create(start Integer) returns Self
		return Self{start: start}
	end 'create'

	function createIterator() returns Countdown throws BuildError
		if self.start <= 0 'bad'
			throw BuildError.broken
		end 'bad'
		return Countdown.create(self.start)
	end 'createIterator'
end 'Countable'

function main() returns ExitCode
	let c = Countable.create(4)
	var sum = 0 as Integer
	for v in c 'each'
		sum = sum + v
	end 'each'
	return sum
end 'main'
```
```maxoncstderr
error E2015: <fragment>:45:2: Unsupported: `for … in` over a `Countable`, whose `createIterator()` throws `BuildError` — the loop absorbs what the traversal protocol throws without binding it, which is sound only for the payload-free `IterationError`; a factory throwing anything else must be called with an explicit `try` and its result iterated
```

<!-- test: error.a-cursor-whose-advance-takes-its-receiver-is-refused -->
The loop calls `advance()` on its one cursor at the end of every trip, so an `advance()` that takes its receiver
(`consumes self`) would leave the next trip's `current()` no cursor to read: it moves the cursor on in place instead.
```maxon
typealias Integer = int(i64.min to i64.max)

type Steps
	var at as Integer
	var label as String

	static function create() returns Self
		return Self{at: 0, label: "step".clone()}
	end 'create'

	function current() returns Integer
		return self.at
	end 'current'

	function advance(consumes self) throws IterationError
		if self.at >= 3 then throw IterationError.exhausted
		print(self.label)
	end 'advance'
end 'Steps'

function main() returns ExitCode
	let s = Steps.create()
	for i in s 'each'
		print("{i}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3996: <fragment>:24:2: this for calls 'advance()' on its one cursor at every pass, and 'advance' takes the cursor ('consumes self' or 'destructs self'), which leaves the protocol's next call no cursor; declare 'advance(mutates self)', so that it moves the cursor on in place
```

<!-- test: error.a-cursor-whose-current-takes-its-receiver-is-refused -->
`current()` reads the cursor that the same trip's `advance()` then moves on, so a `current()` that takes its receiver
(`consumes self`) would leave `advance()` no cursor: it reads the cursor instead.
```maxon
typealias Integer = int(i64.min to i64.max)

type Steps
	var at as Integer
	var label as String

	static function create() returns Self
		return Self{at: 0, label: "step".clone()}
	end 'create'

	function current(consumes self) returns Integer
		print(self.label)
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 3 then throw IterationError.exhausted
		self.at = self.at + 1
	end 'advance'
end 'Steps'

function main() returns ExitCode
	var s = Steps.create()
	for i in s 'each'
		print("{i}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3996: <fragment>:25:2: this for calls 'current()' on its one cursor at every pass, and 'current' takes the cursor ('consumes self' or 'destructs self'), which leaves the protocol's next call no cursor; declare 'current()' with no receiver convention, so that it reads the cursor
```

<!-- test: error.a-factory-that-takes-its-collection-moves-it -->
A `createIterator()` that takes its receiver (`consumes self`) is called once, before the first trip, and owns the
collection from then on, so a read of the collection after the loop is a use of a moved value.
```maxon
typealias Integer = int(i64.min to i64.max)

type Cursor
	var at as Integer
	var label as String

	static function create(consumes label String) returns Self
		return Self{at: 0, label: label}
	end 'create'

	function current() returns Integer
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 2 then throw IterationError.exhausted
		self.at = self.at + 1
	end 'advance'
end 'Cursor'

type Bag
	var label as String

	static function create() returns Self
		return Self{label: "bag".clone()}
	end 'create'

	function createIterator(consumes self) returns Cursor
		return Cursor.create(self.label)
	end 'createIterator'
end 'Bag'

function main() returns ExitCode
	let b = Bag.create()
	for i in b 'each'
		print("{i}\n")
	end 'each'
	print(b.label)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:8: use of moved value 'b': its ownership moved to parameter 'self'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-factory-that-mutates-its-collection-needs-a-writable-parameter -->
A `createIterator()` that mutates its receiver (`mutates self`) is called by the loop as `b.createIterator()` written out
would be, so the collection must be a place the function may write: a `let` parameter is refused, as the written call is.
```maxon
typealias Integer = int(i64.min to i64.max)

type Cursor
	var at as Integer

	static function make() returns Self
		return Self{at: 0}
	end 'make'

	function current() returns Integer
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 1 then throw IterationError.exhausted
		self.at = self.at + 1
	end 'advance'
end 'Cursor'

type Bag
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	function createIterator(mutates self) returns Cursor
		if self.count < 1000 then self.count = self.count + 100
		return Cursor.make()
	end 'createIterator'
end 'Bag'

function walk(b Bag)
	for i in b 'each'
		print("item {i}\n")
	end 'each'
end 'walk'

function main() returns ExitCode
	var b = Bag.create()
	walk(b)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/for-in-iterable/error.a-factory-that-mutates-its-collection-needs-a-writable-parameter.maxon:35:11: 'b' cannot be changed because 'b' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: error.a-factory-that-mutates-its-collection-needs-a-var -->
The same holds for a `let` local: the loop would change it, so it is declared with `var`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Cursor
	var at as Integer

	static function make() returns Self
		return Self{at: 0}
	end 'make'

	function current() returns Integer
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 1 then throw IterationError.exhausted
		self.at = self.at + 1
	end 'advance'
end 'Cursor'

type Bag
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	function createIterator(mutates self) returns Cursor
		if self.count < 1000 then self.count = self.count + 100
		return Cursor.make()
	end 'createIterator'
end 'Bag'

function main() returns ExitCode
	let b = Bag.create()
	for i in b 'each'
		print("item {i}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/for-in-iterable/error.a-factory-that-mutates-its-collection-needs-a-var.maxon:36:11: 'b' cannot be changed because 'b' is a let; declare it with 'var'
```

<!-- test: for-in-iterable.a-factory-that-mutates-its-collection-runs-over-a-var -->
A `var` and a `mutates` parameter are places the loop may write, so the factory changes the collection once, before the
first trip, as the written call does.
```maxon
typealias Integer = int(i64.min to i64.max)

type Cursor
	var at as Integer

	static function make() returns Self
		return Self{at: 0}
	end 'make'

	function current() returns Integer
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 1 then throw IterationError.exhausted
		self.at = self.at + 1
	end 'advance'
end 'Cursor'

type Bag
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	function createIterator(mutates self) returns Cursor
		if self.count < 1000 then self.count = self.count + 100
		return Cursor.make()
	end 'createIterator'
end 'Bag'

function walk(mutates b Bag)
	for i in b 'each'
		print("item {i}\n")
	end 'each'
end 'walk'

function main() returns ExitCode
	var b = Bag.create()
	print("before {b.count}\n")
	walk(b)
	print("after walk {b.count}\n")
	for i in b 'direct'
		print("direct {i}\n")
	end 'direct'
	print("after direct {b.count}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
before 0
item 0
item 1
after walk 100
direct 0
direct 1
after direct 200
```

<!-- test: error.a-factory-that-lends-a-frozen-cursor-is-told-to-give-one -->
A factory lends the cursor of a frozen field, which nothing may move on. A factory that takes `mutates self` may not lend it either, so the error names the one declaration that compiles.
```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function make() returns Self
		return Self{at: 0}
	end 'make'

	function current() returns Num
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 4 then throw IterationError.exhausted
		self.at = self.at + 1
	end 'advance'
end 'Word'

type Fixed
	export var word as frozen with Word

	static function make() returns Self
		return Self{word: freeze(Word.make())}
	end 'make'

	function createIterator() returns borrowed Word
		return self.word
	end 'createIterator'
end 'Fixed'

function main() returns ExitCode
	var held = Fixed.make()
	for x in held 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:35:11: 'createIterator' returns a borrowed place to be read, so what it gives cannot be moved on as the cursor of a for, whose 'advance' mutates self; declare 'createIterator' 'returns Word', which gives each loop a cursor of its own
```

<!-- test: error.a-requirement-that-lends-a-cursor-to-be-read-is-told-to-lend-it-to-be-changed -->
A requirement lends the cursor only to be read, whatever the type that meets it lends. It may be declared to lend the cursor to be changed, so the error names that declaration too.
```maxon
typealias Num = int(0 to 1000)

type Word
	export var at as Num

	static function make() returns Self
		return Self{at: 0}
	end 'make'

	function current() returns Num
		return self.at
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 4 then throw IterationError.exhausted
		self.at = self.at + 1
	end 'advance'
end 'Word'

interface Walked
	function createIterator() returns borrowed Word
end 'Walked'

type Held implements Walked
	export var word as Word

	static function make() returns Self
		return Self{word: Word.make()}
	end 'make'

	function createIterator() returns borrowed Word
		return self.word
	end 'createIterator'
end 'Held'

function walk(mutates held T) uses T where T implements Walked
	for x in held 'each'
		print("{x}\n")
	end 'each'
end 'walk'

function main() returns ExitCode
	var held = Held.make()
	walk(held)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:38:11: 'createIterator' returns a borrowed place to be read, so what it gives cannot be moved on as the cursor of a for, whose 'advance' mutates self; declare 'createIterator(mutates self)', which lends the cursor of a 'var' or a 'mutates' parameter to be changed, or declare 'createIterator' 'returns Word', which gives each loop a cursor of its own
```
