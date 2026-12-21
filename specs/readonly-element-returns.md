---
feature: element-returns
status: experimental
keywords: [frozen, element, return, method, borrow, clone, thaw, generic]
category: type-system
---

# A function that returns an element returns a copy of it

## Documentation

An element read out of an `Array`, a `List` or a `Map` is borrowed from the container that holds it, so a function
that returns it hands back a value it does not own: returning `try self.items.get(i)` is E3900, and the element is
returned as a copy, `.clone()`. A function that returns a frozen value declares the result `frozen with T`, built with
`freeze(...)`; the caller cannot write through it (E3197) and makes a writable copy with `thaw(...)`, since `clone()`
of a frozen value is another owner of the same contents.

## Tests

<!-- test: error.a-method-returning-an-element-it-borrows-is-refused -->
`at` returns `try self.items.get(i)`, an element the shelf holds. A plain `Counter` result would hand the caller a
writable name for the record the shelf holds, so the element is returned as a copy (`clone()`).
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Shelf
	typealias Items = Array with Counter
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, consumes item Counter)
		self.items.push(item)
	end 'add'

	function at(i ElementIndex) returns Counter throws ArrayError
		return try self.items.get(i)
	end 'at'
end 'Shelf'

function main() returns ExitCode
	var shelf = Shelf.create()
	shelf.add(Counter.create(4))
	let first = try shelf.at(0) otherwise return 1
	return try first.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:25:25: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```


<!-- test: a-generic-method-returning-its-item-type-over-an-immutable-instance-runs -->
The same through a generic shelf: `Shelf with Counter` stores a clone of each item it is given and returns a clone of
the element it holds, so the shelf's record and the caller's stay apart.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Shelf uses Item
	typealias Items = Array with Item
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, item Item) where Item implements Copyable
		self.items.push(item.clone())
	end 'add'

	function at(i ElementIndex) returns Item throws ArrayError where Item implements Copyable
		return try self.items.get(i).clone()
	end 'at'
end 'Shelf'

typealias CounterShelf = Shelf with Counter

function main() returns ExitCode
	let shared = freeze(Counter.create(4))
	var shelf = CounterShelf.create()
	shelf.add(shared)
	let first = try shelf.at(0) otherwise return 1
	return try first.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```


<!-- test: error.a-method-returning-an-immutable-element-or-a-fresh-record-hands-back-a-read-only-value -->
`add` hands a frozen item to the `consumes` parameter of `push`, which would keep the shared contents of a frozen
value in an array the shelf holds: E3197, whose fix is a `thaw(...)` copy.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Shelf
	typealias Items = Array with Counter
	let items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(item frozen with Counter)
		self.items.push(item)
	end 'add'

	function at(i ElementIndex) returns Counter
		return (try self.items.get(i) otherwise Counter.create(0)).clone()
	end 'at'
end 'Shelf'

function main() returns ExitCode
	let shared = freeze(Counter.create(4))
	let shelf = Shelf.create()
	shelf.add(shared)
	var first = shelf.at(0)
	first.n = 99
	return try shared.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3197: specs/readonly-element-returns/error.a-method-returning-an-immutable-element-or-a-fresh-record-hands-back-a-read-only-value.maxon:21:19: the consumes parameter 'value' of '(Array with Element).push' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```


<!-- test: error.a-method-returning-a-map-value-it-borrows-is-refused -->
The value side of a `Map with String, Counter` is borrowed when a method returns it, so it is returned as a copy.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Index
	typealias Entries = Map with String, Counter
	var entries as Entries

	static function create() returns Self
		return Self{entries: Entries.create()}
	end 'create'

	function add(mutates self, consumes name String, consumes counter Counter)
		self.entries.upsert(name, value: counter)
	end 'add'

	function find(name String) returns Counter throws MapError
		return try self.entries.get(name)
	end 'find'
end 'Index'

function main() returns ExitCode
	var index = Index.create()
	index.add("one", counter: Counter.create(4))
	let found = try index.find("one") otherwise return 1
	return try found.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:25:27: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```


<!-- test: a-method-returning-an-immutable-element-is-read-through-a-let -->
The accepted form: the result is declared `frozen with Counter` and built from a copy of the element, and the caller
binds it with `let` and reads it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Shelf
	typealias Items = Array with Counter
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, item frozen with Counter)
		self.items.push(thaw(item))
	end 'add'

	function at(i ElementIndex) returns frozen with Counter throws ArrayError
		return freeze(try self.items.get(i).clone())
	end 'at'
end 'Shelf'

function main() returns ExitCode
	let shared = freeze(Counter.create(4))
	var shelf = Shelf.create()
	shelf.add(shared)
	let first = try shelf.at(0) otherwise return 1
	return try first.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```


<!-- test: error.a-frozen-result-is-not-written-by-its-caller -->
The result is declared `frozen with Counter`, so a write through the caller's binding is E3197.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Shelf
	typealias Items = Array with Counter
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, item frozen with Counter)
		self.items.push(thaw(item))
	end 'add'

	function at(i ElementIndex) returns frozen with Counter throws ArrayError
		return freeze(try self.items.get(i).clone())
	end 'at'
end 'Shelf'

function main() returns ExitCode
	let shared = freeze(Counter.create(4))
	var shelf = Shelf.create()
	shelf.add(shared)
	var first = try shelf.at(0) otherwise return 1
	first.n = 99
	return try shared.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3197: <fragment>:34:2: 'first.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```


<!-- test: a-method-returning-a-frozen-element-is-copied-with-thaw -->
The accepted twin: a `thaw` of the returned element is a new record, so the caller's `var` writes the copy and
the shelf's record keeps its value.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

type Shelf
	typealias Items = Array with Counter
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, item frozen with Counter)
		self.items.push(thaw(item))
	end 'add'

	function at(i ElementIndex) returns frozen with Counter throws ArrayError
		return freeze(try self.items.get(i).clone())
	end 'at'
end 'Shelf'

function main() returns ExitCode
	let shared = freeze(Counter.create(4))
	var shelf = Shelf.create()
	shelf.add(shared)
	var mine = thaw(try shelf.at(0) otherwise return 1)
	mine.n = 99
	let again = try shelf.at(0) otherwise return 2
	return try again.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

