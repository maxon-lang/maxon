---
feature: returned-and-local-holders
keywords: [holder, record, literal, return, parameter, closure, iterator, frozen, read-only]
category: semantics
---

# A Record Built From a Parameter's Data and Returned

## Documentation

A function that returns a record literal (`return Self{field: parameter}`) keeps the parameter's data in the record it
returns, so the parameter is `consumes` and the caller gives its value up; a borrowed parameter stored whole is
refused (E3900), and `parameter.clone()` stores a copy that the caller keeps. A record that holds frozen data holds
it in a field of type `frozen with T`, and a write through the record's field is refused (E3197), whether the record was
built in the function that writes it or two builders away. A closure's parameters and its captures are borrowed in its
body, so a closure that moves either into a record it builds is refused there (E3900), whatever function type the
closure is given.

A closure that writes what it captured has the function type `mutates captures`. It is accepted where a
`mutates captures` function type is expected and called on a place that may change, and a plain function type
refuses it (E3210). A `mutates captures` function value is called through a place that may change: a `let` binding
of it, a field read out of a `let` record, an element read out of an array and a field of frozen data all refuse the
call (E2013, E3197).

A record whose iterator holds a copy of the collection it walks does not write its receiver, so the collection is
`Iterable`.

## Tests

<!-- test: returned-holder-built-from-a-frozen-argument-is-read -->
`Holder.make` returns a record holding a copy of its parameter, so the frozen `Box` handed to `readSize` is accepted and only read through the record.
```maxon
type Box
	var count = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	function size() returns Count
		return self.count
	end 'size'
end 'Box'

type Holder
	var box as Box

	static function make(box Box) returns Self
		return Self{box: box.clone()}
	end 'make'

	function size() returns Count
		return box.size()
	end 'size'
end 'Holder'

function readSize(box Box) returns Count
	let h = Holder.make(box)
	return h.size()
end 'readSize'

function main() returns ExitCode
	let b = freeze(Box.create())
	print("{readSize(b)}\n")
	return 0
end 'main'
```
```stdout
0
```

<!-- test: returned-holder-built-from-a-consumed-argument-writes-through -->
`Holder.make` takes its argument `consumes` and keeps it, so the holder owns the box and a write through the holder is the box's own write.
```maxon
type Box
	export var count = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

type Holder
	export var box as Box

	static function make(consumes box Box) returns Self
		return Self{box: box}
	end 'make'
end 'Holder'

function main() returns ExitCode
	let b = Box.create()
	var h = Holder.make(b)
	h.box.count = 5
	print("{h.box.count}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: error.write-through-a-returned-holder-built-from-a-frozen-argument-is-refused -->
The record `make` returns holds the frozen `Box`, so writing the box through it is refused.
```maxon
type Box
	export var count = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

type Holder
	export var box as frozen with Box

	static function make(consumes box frozen with Box) returns Self
		return Self{box: box}
	end 'make'
end 'Holder'

function main() returns ExitCode
	let b = freeze(Box.create())
	var h = Holder.make(b)
	h.box.count = 5
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:21:2: 'h.box.count' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.a-returned-holder-whose-parameter-is-also-written-needs-a-mutable-argument -->
`reset` writes the box it also holds in the record it returns, and the box it was given is frozen, so the write is refused.
```maxon
type Box
	export var count = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

type Holder
	export var box as frozen with Box

	static function reset(consumes box frozen with Box) returns Self
		box.count = 0
		return Self{box: box}
	end 'reset'
end 'Holder'

function main() returns ExitCode
	let b = freeze(Box.create())
	let h = Holder.reset(b)
	return try h.box.count as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3197: <fragment>:14:3: 'box.count' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: user-iterable-whose-iterator-is-built-from-the-collection-iterates -->
`ItemCursor.create` returns a record holding a copy of the array, so `ItemSeq.createIterator` does not write its receiver and the collection conforms to `Iterable`.
```maxon
type Item
	export var n = 0 as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Item'

typealias ItemArray = Array with Item

type ItemCursor implements Iterator with Item
	var items as ItemArray
	var pos = 0 as ElementIndex

	static function create(items ItemArray) returns Self throws IterationError
		if items.count() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{items: items.clone(), pos: 0}
	end 'create'

	function current() returns borrowed Item
		return try self.items.get(self.pos) otherwise panic("oob")
	end 'current'

	function advance(mutates self) throws IterationError
		if (try self.pos + 1 otherwise panic("out of range")) >= self.items.count() 'atEnd'
			throw IterationError.exhausted
		end 'atEnd'
		self.pos = try self.pos + 1 otherwise panic("out of range")
	end 'advance'
end 'ItemCursor'

type ItemSeq implements Iterable with (Item, ItemCursor)
	var items as ItemArray

	static function create(items ItemArray) returns Self
		return Self{items: items.clone()}
	end 'create'

	function createIterator() returns ItemCursor throws IterationError
		return try ItemCursor.create(self.items)
	end 'createIterator'
end 'ItemSeq'

function main() returns ExitCode
	var a = ItemArray.create(0)
	a.push(Item.create(10))
	a.push(Item.create(20))
	let s = ItemSeq.create(a)
	var sum = 0 as Count
	for v in s 'each'
		sum = try sum + v.n otherwise panic("out of range")
	end 'each'
	print("{sum}\n")
	return 0
end 'main'
```
```stdout
30
```

<!-- test: user-iterable-whose-iterator-holds-a-box-iterates -->
`Lst.createIterator` returns a `LstIter` that holds a copy of the `Box` the list reads. It does not write its receiver, so the list conforms to `Iterable` and a `for` walks it.
```maxon
typealias StrArray = Array with String

type Box
	var data as StrArray

	static function create() returns Self
		return Self{data: StrArray.create(0)}
	end 'create'

	function add(mutates self, consumes text String)
		self.data.push(text)
	end 'add'

	function size() returns Count
		return self.data.count()
	end 'size'

	function at(index ElementIndex) returns borrowed String
		return try self.data.get(index) otherwise panic("bad")
	end 'at'
end 'Box'

type Lst implements Iterable with (String, LstIter)
	var box as Box

	static function create() returns Self
		return Self{box: Box.create()}
	end 'create'

	function add(mutates self, consumes text String)
		self.box.add(text)
	end 'add'

	function createIterator() returns LstIter throws IterationError
		return try LstIter.create(box.clone())
	end 'createIterator'
end 'Lst'

type LstIter implements Iterator with String
	var owner as Box
	var pos = 0 as ElementIndex

	static function create(consumes box Box) returns Self throws IterationError
		if box.size() == 0 'empty'
			throw IterationError.exhausted
		end 'empty'
		return Self{owner: box, pos: 0}
	end 'create'

	function current() returns borrowed String
		return owner.at(pos)
	end 'current'

	function advance(mutates self) throws IterationError
		let next = try pos + 1 otherwise panic("out of range")
		if next >= owner.size() 'last'
			throw IterationError.exhausted
		end 'last'
		pos = next
	end 'advance'
end 'LstIter'

function total(l Lst) returns Count
	var n = 0 as Count
	for s in l 'each'
		n = try n + s.byteLength() otherwise panic("out of range")
	end 'each'
	return n
end 'total'

function main() returns ExitCode
	var l = Lst.create()
	l.add("ab")
	l.add("cde")
	print("{total(l)}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: returned-holder-built-from-a-callee-result-holds-the-frozen-argument -->
`Outer.make` returns a record holding what `Inner.make` built from a copy of its parameter, so the frozen `Box` is accepted and `readSize` only reads through the result.
```maxon
type Box
	export var count = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	function size() returns Count
		return self.count
	end 'size'
end 'Box'

type Inner
	var box as Box

	static function make(box Box) returns Self
		return Self{box: box.clone()}
	end 'make'

	function size() returns Count
		return box.size()
	end 'size'
end 'Inner'

type Outer
	var inner as Inner

	static function make(box Box) returns Self
		return Self{inner: Inner.make(box)}
	end 'make'

	function size() returns Count
		return inner.size()
	end 'size'
end 'Outer'

function readSize(box Box) returns Count
	let outer = Outer.make(box)
	return outer.size()
end 'readSize'

function main() returns ExitCode
	let b = freeze(Box.create())
	print("{readSize(b)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: error.write-through-a-returned-holder-built-from-a-callee-result-is-refused -->
The `Outer` holds the frozen `Box` through the `Inner` it was built from, so a method that writes the box through it is refused at the write.
```maxon
type Box
	export var count = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

type Inner
	var box as frozen with Box

	static function make(consumes box frozen with Box) returns Self
		return Self{box: box}
	end 'make'

	function bump(mutates self)
		self.box.count = 5
	end 'bump'
end 'Inner'

type Outer
	var inner as Inner

	static function make(consumes box frozen with Box) returns Self
		return Self{inner: Inner.make(box)}
	end 'make'

	function bump(mutates self)
		self.inner.bump()
	end 'bump'
end 'Outer'

function main() returns ExitCode
	let frozen = freeze(Box.create())
	var outer = Outer.make(frozen)
	outer.bump()
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:18:3: 'self.box.count' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.a-local-holder-built-from-a-callee-result-writes-the-frozen-parameter-it-holds -->
A holder built from a callee result and written through in the same function writes the frozen parameter it holds, so the write is refused.
```maxon
type Box
	export var count = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'
end 'Box'

type Inner
	var box as frozen with Box

	static function make(consumes box frozen with Box) returns Self
		return Self{box: box}
	end 'make'

	function bump(mutates self)
		self.box.count = 5
	end 'bump'
end 'Inner'

type Outer
	var inner as Inner

	static function make(consumes box frozen with Box) returns Self
		return Self{inner: Inner.make(box)}
	end 'make'

	function bump(mutates self)
		self.inner.bump()
	end 'bump'
end 'Outer'

function localUse(consumes box frozen with Box)
	var outer = Outer.make(box)
	outer.bump()
end 'localUse'

function main() returns ExitCode
	let frozen = freeze(Box.create())
	localUse(frozen)
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:18:3: 'self.box.count' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-clone-of-a-parameter-held-by-a-returned-record-is-not-the-parameter -->
`signature.clone()` is a copy of the parameter, so the record `record` builds holds its own data: writing it pins nothing and the frozen argument is accepted.

```maxon
typealias NameArray = Array with String

type Sig
	var names as NameArray

	static function create() returns Self
		return Self{names: NameArray.create(0)}
	end 'create'

	function add(mutates self)
		self.names.push("x")
	end 'add'

	function size() returns Count
		return self.names.count()
	end 'size'
end 'Sig'

type Entry
	let tag as Count
	export var signature as Sig

	static function create(tag Count, signature Sig) returns Self
		return Self{tag: tag, signature: signature.clone()}
	end 'create'
end 'Entry'

function record(tag Count, signature Sig) returns Count
	var made = Entry.create(tag, signature: signature.clone())
	made.signature.add()
	return made.signature.size()
end 'record'

function main() returns ExitCode
	let frozen = freeze(Sig.create())
	print("{record(1, signature: frozen)} {frozen.size()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 0
```

<!-- test: error.a-frozen-parameter-held-by-a-record-and-written-through-it-is-refused -->
The record holds the frozen parameter itself, so a method that writes through the record writes the frozen value and is refused.
```maxon
typealias NameArray = Array with String

type Sig
	var names as NameArray

	static function create() returns Self
		return Self{names: NameArray.create(0)}
	end 'create'

	function add(mutates self)
		self.names.push("x")
	end 'add'

	function size() returns Count
		return self.names.count()
	end 'size'
end 'Sig'

type Entry
	let tag as Count
	export var signature as frozen with Sig

	static function create(tag Count, consumes signature frozen with Sig) returns Self
		return Self{tag: tag, signature: signature}
	end 'create'
end 'Entry'

function record(tag Count, consumes signature frozen with Sig) returns Count
	var made = Entry.create(tag, signature: signature)
	made.signature.add()
	return made.signature.size()
end 'record'

function main() returns ExitCode
	let frozen = freeze(Sig.create())
	print("{record(1, signature: frozen)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:31:17: 'add' takes its receiver as mutates, and the contents of a frozen value are immutable and owned by it; call it on a copy: 'thaw(x).add(...)' gives an owned value
```


<!-- test: a-closure-building-a-record-from-its-capture-runs-on-mutable-data-outside-a-window -->
A closure that builds a record from a copy of data it captured is accepted under a `mutates captures` function type. Held in a local and in a `var` holder's field, it is called and answers each row's value.
```maxon
typealias Probe = function() returns Count mutates captures

type Row
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

type Reader
	var row as Row

	static function over(row Row) returns Self
		return Self{row: row.clone()}
	end 'over'

	function size() returns Count
		return row.n
	end 'size'
end 'Reader'

type Holder
	export var probe as Probe

	static function over(consumes probe Probe) returns Self
		return Self{probe: probe}
	end 'over'
end 'Holder'

function main() returns ExitCode
	let first = Row.create(3)
	let second = Row.create(4)
	let g = function() gives Reader.over(first).size()
	var holder = Holder.over(function() gives Reader.over(second).size())
	print("{g()} {holder.probe()}\n")
	return 0
end 'main'
```
```stdout
3 4
```

<!-- test: error.a-closure-moving-its-parameter-into-a-record-is-refused-in-its-body -->
A closure's parameters are borrowed in its body, so a closure that moves its parameter into the record it returns is refused (`E3900`).
```maxon
typealias Maker = function(Row) returns Reader

type Row
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

type Reader
	var row as Row

	static function over(consumes row Row) returns Self
		return Self{row: row}
	end 'over'

	function size() returns Count
		return row.n
	end 'size'
end 'Reader'

function run(make Maker)
	let row = Row.create(1)
	let reader = make(row)
	print("{reader.size()}\n")
end 'run'

function main() returns ExitCode
	run(function(row) gives Reader.over(row))
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:31:38: 'row' is borrowed, not owned, so it cannot be moved into parameter 'row'; use 'row.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-closure-moving-its-capture-into-a-record-is-refused-in-its-body -->
A closure's captures are borrowed in its body, so a closure that moves a captured `Row` into the record it builds is refused (`E3900`), where it moves it and not at the function that calls the closure.
```maxon
typealias Probe = function() returns Count

type Row
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

type Reader
	var row as Row

	static function over(consumes row Row) returns Self
		return Self{row: row}
	end 'over'

	function size() returns Count
		return row.n
	end 'size'
end 'Reader'

function runIt(g Probe) returns Count
	return g()
end 'runIt'

function main() returns ExitCode
	let row = Row.create(1)
	let g = function() gives Reader.over(row).size()
	print("{runIt(g)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:30:39: 'row' is borrowed, not owned, so it cannot be moved into parameter 'row'; use 'row.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-mutates-captures-function-returned-from-a-function-is-refused-when-called-through-a-let -->
`makeProbe` returns a closure under a `mutates captures` type. The caller binds it with `let`, which may not change the state the closure holds, so calling it is refused.
```maxon
typealias Probe = function() returns Count mutates captures

type Row
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

type Reader
	var row as Row

	static function over(row Row) returns Self
		return Self{row: row.clone()}
	end 'over'

	function size() returns Count
		return row.n
	end 'size'
end 'Reader'

function makeProbe(consumes row Row) returns Probe
	return function() gives Reader.over(row).size()
end 'makeProbe'

function main() returns ExitCode
	let row = Row.create(1)
	let g = makeProbe(row)
	let n = g()
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:31:10: calling 'g' changes the state its closure holds, since 'Probe' mutates captures, so it needs a place that may be changed: 'g' cannot be changed because 'g' is a let; declare it with 'var'
```

<!-- test: error.a-mutates-captures-function-held-in-a-field-is-refused-when-called-through-a-let -->
The closure is held in a field of a record bound by `let` under a `mutates captures` type. Calling the function value read out of the field is refused: the `let` holder may not change the state the closure holds.
```maxon
typealias Probe = function() returns Count mutates captures

type Row
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

type Reader
	var row as Row

	static function over(row Row) returns Self
		return Self{row: row.clone()}
	end 'over'

	function size() returns Count
		return row.n
	end 'size'
end 'Reader'

type Holder
	export var probe as Probe

	static function over(consumes probe Probe) returns Self
		return Self{probe: probe}
	end 'over'
end 'Holder'

function main() returns ExitCode
	let row = Row.create(1)
	let holder = Holder.over(function() gives Reader.over(row).size())
	let n = holder.probe()
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:35:17: calling 'holder.probe' changes the state its closure holds, since 'Probe' mutates captures, so it needs a place that may be changed: 'holder.probe' cannot be changed because 'holder' is a let; declare it with 'var'
```

<!-- test: error.a-mutates-captures-function-read-out-of-an-array-is-refused-when-called -->
The closure is an element of an array whose element type is a `mutates captures` function type. The `let` bound to the element read borrows from the array, so calling it is refused.
```maxon
typealias Probe = function() returns Count mutates captures

typealias ProbeArray = Array with Probe

type Row
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

type Reader
	var row as Row

	static function over(row Row) returns Self
		return Self{row: row.clone()}
	end 'over'

	function size() returns Count
		return row.n
	end 'size'
end 'Reader'

function main() returns ExitCode
	let row = Row.create(1)
	var probes = ProbeArray.create(0)
	probes.push(function() gives Reader.over(row).size())
	let g = try probes.get(0) otherwise panic("no probe")
	let n = g()
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:31:10: calling 'g' changes the state its closure holds, since 'Probe' mutates captures, so it needs a place that may be changed: 'g' borrows part of what the call it is bound to lends from and cannot be changed; 'Probe' cannot be copied ('Probe' mutates captures, so its closure holds state that only one owner may change), so change the subject itself instead of a binding of it
```

<!-- test: error.a-mutates-captures-function-held-in-a-frozen-holder-is-refused-when-called -->
A `mutates captures` function value read out of frozen data cannot be called, whatever the closure does.
```maxon
typealias Probe = function() returns Count mutates captures

type Holder
	export var probe as Probe

	static function over(consumes probe Probe) returns Self
		return Self{probe: probe}
	end 'over'
end 'Holder'

function run(holder frozen with Holder) returns Count
	return holder.probe()
end 'run'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:13:16: calling 'holder.probe' changes the state its closure holds, since 'Probe' mutates captures, so it needs a place that may be changed: 'holder.probe' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-closure-writing-its-capture-runs-under-a-mutates-captures-type-on-mutable-data -->
A closure that writes data it captured is written where a `mutates captures` function type is expected. `drive` takes mutable data, so `runIt` calls the closure twice and the caller sees both writes.
```maxon
typealias Bump = function() returns Count mutates captures

type Counter
	export var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Counter'

function bump(mutates counter Counter) returns Count
	counter.n = try counter.n + 1 otherwise panic("out of range")
	return counter.n
end 'bump'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

function drive(mutates counter Counter) returns Count
	let first = runIt(function() gives bump(counter))
	let second = runIt(function() gives bump(counter))
	return try first + second otherwise panic("out of range")
end 'drive'

function main() returns ExitCode
	var counter = Counter.create()
	print("{drive(counter)} {counter.n}\n")
	return 0
end 'main'
```
```stdout
3 2
```
```exitcode
0
```

<!-- test: error.a-closure-writing-its-capture-returned-under-a-mutates-captures-type-is-refused-when-called-through-a-let -->
`makeBump` returns the capture-writing closure under a `mutates captures` type. The caller binds it with `let`, which may not change the state the closure holds, so calling it is refused.
```maxon
typealias Bump = function() returns Count mutates captures

type Counter
	export var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Counter'

function bump(mutates counter Counter) returns Count
	counter.n = try counter.n + 1 otherwise panic("out of range")
	return counter.n
end 'bump'

function makeBump(consumes counter Counter) returns Bump
	let own = counter
	return function() gives bump(own)
end 'makeBump'

function main() returns ExitCode
	let counter = Counter.create()
	let g = makeBump(counter)
	let n = g()
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:25:10: calling 'g' changes the state its closure holds, since 'Bump' mutates captures, so it needs a place that may be changed: 'g' cannot be changed because 'g' is a let; declare it with 'var'
```
