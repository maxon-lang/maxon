---
feature: regions-everywhere
status: experimental
keywords: [function type, interface, conformer, owned result, frozen, may wait, thrown payload, self-referential alias, let field]
category: semantics
---

# Ownership and conversion rules hold in every program

## Documentation

The rules for ownership, borrows and conversion hold in every program, whatever words it spells. A function value
or a conformer converts to a function type or an interface requirement only if its parameters carry the same
conventions (`mutates`, `consumes` or plain), and a function type promises nothing about waiting, so a function that
awaits converts. A result a requirement hands back is an owned value: a conformer that returns a field of its
receiver clones it or is refused (`E3900`), so a frozen value that answers through an interface is never written
through its result. A `consumes` parameter moves its argument into a `let` field, and a `mutates` parameter cannot be moved
into a `consumes` parameter (`E3900`).

## Tests

<!-- test: a-function-value-keeping-its-parameter-in-a-container-converts-to-a-function-type-that-declares-it -->
`Stasher` declares the second parameter `mutates` and `stash` declares the same convention, so `stash` converts to it and keeps a clone of `thing`.

```maxon
typealias Tally = int(0 to u64.max)

type Thing
	var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Thing'

typealias ThingArray = Array with Thing

type Shelf
	export var things as ThingArray

	static function create() returns Self
		return Self{things: ThingArray.create(0)}
	end 'create'

	function count() returns Count
		return self.things.count()
	end 'count'
end 'Shelf'

typealias Stasher = function(mutates Shelf, mutates Thing)

function stash(mutates shelf Shelf, mutates thing Thing)
	shelf.things.push(thing.clone())
end 'stash'

function apply(stasher Stasher, mutates shelf Shelf, mutates thing Thing)
	stasher(shelf, thing)
end 'apply'

function main() returns ExitCode
	var shelf = Shelf.create()
	var thing = Thing.create(1)
	apply(stash, shelf: shelf, thing: thing)
	return try shelf.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-cursor-opened-through-an-interface-over-frozen-data-is-a-copy-that-can-be-written -->
`Bag.open` hands back a `Cursor` over a clone of the bag's `items`, so the cursor `first` answers through the `Cursors` interface is the caller's own value: `grow` writes it and the frozen bag keeps its items.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Cursor
	var items as TallyArray

	static function create(consumes items TallyArray) returns Self
		return Self{items: items}
	end 'create'

	function grow(mutates self)
		self.items.push(1)
	end 'grow'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Cursor'

interface Cursors
	function open() returns Cursor
end 'Cursors'

type Bag implements Cursors
	var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function open() returns Cursor
		return Cursor.create(self.items.clone())
	end 'open'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Bag'

function first(source Cursors) returns Cursor
	return source.open()
end 'first'

function main() returns ExitCode
	let bag = freeze(Bag.create())
	var c = first(bag)
	c.grow()
	print("{c.size()} {bag.size()}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

<!-- test: error.a-cursor-sharing-the-items-of-the-bag-it-was-opened-from-is-refused -->
`Bag.open` hands the bag's own `items` to `Cursor.create`, which keeps them. The method only borrows the bag, so the items cannot be moved into the cursor: the cursor would share them with the bag.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Cursor
	var items as TallyArray

	static function create(consumes items TallyArray) returns Self
		return Self{items: items}
	end 'create'

	function grow(mutates self)
		self.items.push(1)
	end 'grow'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Cursor'

interface Cursors
	function open() returns Cursor
end 'Cursors'

type Bag implements Cursors
	var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function open() returns Cursor
		return Cursor.create(self.items)
	end 'open'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Bag'

function first(source Cursors) returns Cursor
	return source.open()
end 'first'

function main() returns ExitCode
	let bag = freeze(Bag.create())
	var c = first(bag)
	c.grow()
	print("{c.size()} {bag.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:34:29: 'self.items' is borrowed, not owned, so it cannot be moved into parameter 'items'; use 'self.items.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-result-through-an-interface-over-frozen-data-can-be-read -->
The cursor that a frozen bag hands back through the interface is only read, so the frozen bag's items are never written.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Cursor
	var items as TallyArray

	static function create(items TallyArray) returns Self
		return Self{items: items.clone()}
	end 'create'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Cursor'

interface Cursors
	function open() returns Cursor
end 'Cursors'

type Bag implements Cursors
	var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function open() returns Cursor
		return Cursor.create(self.items)
	end 'open'
end 'Bag'

function first(source Cursors) returns Cursor
	return source.open()
end 'first'

function main() returns ExitCode
	let bag = freeze(Bag.create())
	return try first(bag).size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: a-function-writing-the-result-of-a-method-through-an-interface-over-frozen-data-writes-a-copy -->
`poke` opens a cursor through the `Cursors` interface and writes it with a method. The cursor owns a clone of the bag's items, so the frozen bag handed to `poke` is passed without a refusal and keeps its items.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Cursor
	var items as TallyArray

	static function create(consumes items TallyArray) returns Self
		return Self{items: items}
	end 'create'

	function grow(mutates self)
		self.items.push(1)
	end 'grow'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Cursor'

interface Cursors
	function open() returns Cursor
end 'Cursors'

type Bag implements Cursors
	var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function open() returns Cursor
		return Cursor.create(self.items.clone())
	end 'open'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Bag'

function poke(source Cursors) returns Count
	var c = source.open()
	c.grow()
	return c.size()
end 'poke'

function main() returns ExitCode
	let bag = freeze(Bag.create())
	let grown = poke(bag)
	print("{grown} {bag.size()}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

<!-- test: a-function-writing-the-result-of-a-method-through-an-interface-over-frozen-data-writes-a-copy-when-it-hands-it-to-another-function -->
`grower` writes the cursor it is handed, and `poke` hands it the cursor `source.open()` returned. That cursor owns a clone of the bag's items, so the frozen bag handed to `poke` keeps its items.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Cursor
	var items as TallyArray

	static function create(consumes items TallyArray) returns Self
		return Self{items: items}
	end 'create'

	function grow(mutates self)
		self.items.push(1)
	end 'grow'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Cursor'

interface Cursors
	function open() returns Cursor
end 'Cursors'

type Bag implements Cursors
	var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function open() returns Cursor
		return Cursor.create(self.items.clone())
	end 'open'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Bag'

function grower(mutates cursor Cursor)
	cursor.grow()
end 'grower'

function poke(source Cursors) returns Count
	var c = source.open()
	grower(c)
	return c.size()
end 'poke'

function main() returns ExitCode
	let bag = freeze(Bag.create())
	let grown = poke(bag)
	print("{grown} {bag.size()}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

<!-- test: a-result-through-an-interface-written-in-its-function-leaves-a-bag-nobody-froze-unchanged -->
The same `poke` handed a bag nobody froze: the cursor it writes is a copy, so the bag keeps its items here too.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Cursor
	var items as TallyArray

	static function create(consumes items TallyArray) returns Self
		return Self{items: items}
	end 'create'

	function grow(mutates self)
		self.items.push(1)
	end 'grow'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Cursor'

interface Cursors
	function open() returns Cursor
end 'Cursors'

type Bag implements Cursors
	var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function open() returns Cursor
		return Cursor.create(self.items.clone())
	end 'open'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Bag'

function poke(source Cursors) returns Count
	var c = source.open()
	c.grow()
	return c.size()
end 'poke'

function main() returns ExitCode
	let bag = Bag.create()
	let grown = poke(bag)
	print("{grown} {bag.size()}\n")
	return 0
end 'main'
```
```stdout
1 0
```
```exitcode
0
```

<!-- test: a-conformer-returning-its-receiver-field-hands-back-readable-data-through-an-interface -->
The part a frozen shelf hands back is a clone, and the caller only reads it.

```maxon
typealias Tally = int(0 to u64.max)

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 7}
	end 'create'
end 'Part'

interface Parts
	function part() returns Part
end 'Parts'

type Shelf implements Parts
	var inner as Part

	static function create() returns Self
		return Self{inner: Part.create()}
	end 'create'

	function part() returns Part
		return self.inner.clone()
	end 'part'
end 'Shelf'

function through(holder Parts) returns Part
	return holder.part()
end 'through'

function main() returns ExitCode
	let shelf = freeze(Shelf.create())
	let p = through(shelf)
	return try p.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-result-through-a-writable-interface-value-is-writable -->
A requirement that does not declare `mutates self` hands back an owned cursor, so the caller's `var` is written through
`grow` and the bag keeps its items.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Cursor
	var items as TallyArray

	static function create(items TallyArray) returns Self
		return Self{items: items.clone()}
	end 'create'

	function grow(mutates self)
		self.items.push(1)
	end 'grow'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Cursor'

interface Cursors
	function open() returns Cursor
end 'Cursors'

type Bag implements Cursors
	var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function open() returns Cursor
		return Cursor.create(self.items)
	end 'open'
end 'Bag'

function first(source Cursors) returns Cursor
	return source.open()
end 'first'

function main() returns ExitCode
	let bag = Bag.create()
	var c = first(bag)
	c.grow()
	return try c.size() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-conformer-of-a-mutates-self-requirement-is-reached-through-a-mutates-parameter-of-a-type-parameter -->
The requirement declares `mutates self`, so `first` takes a `mutates` parameter of a type parameter bound by `Cursors`, and the `var` bag it is handed is written by `open`: the cursor holds a clone of the bag's items and the bag holds its own.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Cursor
	var items as TallyArray

	static function create(consumes items TallyArray) returns Self
		return Self{items: items}
	end 'create'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Cursor'

interface Cursors
	function open(mutates self) returns Cursor
end 'Cursors'

type Bag implements Cursors
	var items as TallyArray

	static function create() returns Self
		return Self{items: TallyArray.create(0)}
	end 'create'

	function open(mutates self) returns Cursor
		self.items.push(1)
		return Cursor.create(self.items.clone())
	end 'open'

	function size() returns Count
		return self.items.count()
	end 'size'
end 'Bag'

function first(mutates source T) uses T returns Cursor where T implements Cursors
	return source.open()
end 'first'

function main() returns ExitCode
	var bag = Bag.create()
	let c = first(bag)
	print("{c.size()} {bag.size()}\n")
	return 0
end 'main'
```
```stdout
1 1
```
```exitcode
0
```

<!-- test: a-function-value-returning-a-clone-of-its-parameter-converts-to-a-plain-function-type -->
A function that returns a clone of its parameter converts to a plain function type: the result shares nothing with the argument.

```maxon
type Key
	var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'

	function length() returns Count
		return self.text.count()
	end 'length'
end 'Key'

typealias KeyOf = function(Key) returns Key

function same(key Key) returns Key
	return key.clone()
end 'same'

function apply(keyOf KeyOf, key Key) returns Key
	return keyOf(key)
end 'apply'

function main() returns ExitCode
	let key = Key.create("abc")
	return try apply(same, key: key).length() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-function-value-throwing-a-clone-of-its-parameter-converts-to-a-plain-function-type -->
A function that throws a clone of its parameter converts to a plain function type: the payload holds a copy.

```maxon
type Key
	export var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Key'

union Missing implements Error
	absent(key Key)
end 'Missing'

typealias Lookup = function(Key) returns Count

function find(key Key) returns Count throws Missing
	if key.text.count() == 0 'empty'
		throw Missing.absent(key.clone())
	end 'empty'
	return key.text.count()
end 'find'

function lookup(key Key) returns Count
	return try find(key) otherwise 0
end 'lookup'

function apply(look Lookup, key Key) returns Count
	return look(key)
end 'apply'

function main() returns ExitCode
	let key = Key.create("abc")
	return try apply(lookup, key: key) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-function-value-that-awaits-a-service-reply-converts-to-a-function-type -->
`viaService` calls `ask`, which awaits a reply from the service, and a function type promises nothing about waiting, so `viaService` converts to `Step` and the call through it returns the service's answer.

```maxon
typealias Tally = int(0 to u64.max)

service Doubler
	var calls as Tally

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function twice(mutates self, n Tally) returns Tally
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return try n * 2 otherwise panic("out of range")
	end 'twice'
end 'Doubler'

function ask(doubler Doubler.handle, n Tally) returns Tally
	return try await doubler.twice(n) otherwise 0
end 'ask'

function viaService(doubler Doubler.handle) returns Tally
	return ask(doubler, n: 3)
end 'viaService'

typealias Step = function(Doubler.handle) returns Tally

function apply(step Step, doubler Doubler.handle) returns Tally
	return step(doubler)
end 'apply'

function main() returns ExitCode
	let doubler = spawn Doubler.create()
	print("{apply(viaService, doubler: doubler)}\n")
	doubler.handle.shutdown()
	doubler.wait()
	return 0
end 'main'
```
```stdout
6
```
```exitcode
0
```

<!-- test: error.self-referential-tuple-alias-in-a-file-that-spells-async -->
The termination case for a tuple alias that names itself, in a file the region checker has always tracked: the
walk over the alias's items ends and the program is refused with the same sentence as without `async`.

```maxon
typealias Int = int(i64.min to i64.max)

typealias P = (P, Int)

function make() returns P
	return ((1, 2), 3)
end 'make'

function work() returns Int
	sleep(1)
	return 7
end 'work'

function later() returns Int
	let pending = async work()
	return await pending
end 'later'

function main() returns ExitCode
	let t = make()
	return (t.1 + later()) as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/regions-everywhere/error.self-referential-tuple-alias-in-a-file-that-spells-async.maxon:4:16: the tuple typealias 'P' holds itself (P), so no tuple is of its type
```

<!-- test: a-write-through-a-let-bound-to-ordinary-data-is-legal -->
A write through a `mutates` parameter lands in the array the caller's `var` names.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function grow(mutates d IntArray)
	d.push(9)
end 'grow'

function main() returns ExitCode
	var a = IntArray.create(0)
	grow(a)
	return try a.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-var-written-through-and-passed-to-a-reading-function-is-accepted -->
A `var` is written through, then handed to a function whose parameter is only read.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function total(d IntArray) returns Count
	return d.count()
end 'total'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(1)
	a.push(2)
	return try total(a) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```

<!-- test: a-consumes-parameter-fills-a-let-field -->
A `let` field takes the array of a `consumes` parameter: the array moves in, so the caller's `cells` no longer names it and `row.cells` holds both elements.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Row
	export let cells as IntArray
	export let width as Integer

	static function create(width Integer, consumes cells IntArray) returns Row
		return Row{width: width, cells: cells}
	end 'create'
end 'Row'

function main() returns ExitCode
	var cells = IntArray.create(0) as IntArray
	cells.push(7)
	cells.push(9)
	let row = Row.create(2, cells: cells)
	print("{row.cells.count()} {row.width}\n")
	return 0
end 'main'
```
```stdout
2 2
```
```exitcode
0
```
