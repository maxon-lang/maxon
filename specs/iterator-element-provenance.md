---
feature: iterator-element-provenance
status: experimental
keywords: [let, read-only, iterator, cursor, withIterator, createIterator, current, element, for]
category: type-system
---

# An iterator or cursor lends its elements read-only

## Documentation

A `let` is a name that is never reassigned. The records of a collection stay writable through a `for mutates` over it:

- a `for mutates` over `withIterator()`, or over any cursor made from a `let`, a `let` parameter or a `let` field, writes
  the collection's records, exactly as `for mutates element in collection` does;
- the variable of a plain `for` lends each element read-only: `c.n = ...` through it is refused (`E2013`);
- `current()` and `peek()` of a cursor made by `createIterator()` or `cursor()`, and `get`, lend the element: a `let`
  bound to it borrows part of what the call lends and cannot be changed (`E2013`), and it cannot be passed to a `mutates`
  parameter (`E2013`);
- the cursor itself moves: `advance()`, `retreat()` and `seek()` change it, so a cursor is a `var`;
- a `var` array has to be declared `var` for its elements to be pushed or changed at all.

A `let` that took a `var` over (`let frozen = items`) is a `let` like any other: it is never reassigned, and what it holds can be read.

## Tests

<!-- test: a-for-with-iterator-over-a-let-array-writes-its-elements -->
`frozen` is the `let` that took `items` over. The element `c` is a record `frozen` holds, and the write reaches it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Plain = Array with Counter

function main() returns ExitCode
	var items = Plain.create(0)
	items.push(Counter.create(4))
	var frozen = items
	for mutates (_, c) in frozen.enumerated() 'each'
		c.n = 99
	end 'each'
	let first = try frozen.get(0) otherwise return 1
	return try first.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: a-for-with-iterator-over-a-let-built-by-a-call-writes-its-elements -->
The same with a `let` bound to a call result instead of one moved out of a `var`.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Plain = Array with Counter

function build() returns Plain
	var items = Plain.create(0)
	items.push(Counter.create(4))
	return items
end 'build'

function main() returns ExitCode
	var frozen = build()
	for mutates (_, c) in frozen.enumerated() 'each'
		c.n = 99
	end 'each'
	let first = try frozen.get(0) otherwise return 1
	return try first.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: a-for-with-iterator-over-a-let-parameters-field-writes-through-the-call -->
`bumpAll` writes the elements of the array its parameter holds. Handing it a `let` is accepted: the `let` is never reassigned.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Plain = Array with Counter

type Bag
	export var items as Plain

	static function create(items Plain) returns Self
		return Self{items: items.clone()}
	end 'create'
end 'Bag'

function bumpAll(mutates bag Bag)
	for mutates (_, c) in bag.items.enumerated() 'each'
		c.n = 99
	end 'each'
end 'bumpAll'

function main() returns ExitCode
	var items = Plain.create(0)
	items.push(Counter.create(4))
	var bag = Bag.create(items)
	bumpAll(bag)
	let first = try bag.items.get(0) otherwise return 1
	return try first.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
99
```

<!-- test: a-write-through-the-current-element-of-a-cursor-is-refused -->
The cursor's `current()` lends `frozen`'s element, so the `let` bound to it borrows part of what the call lends and `c.n = 99` is refused.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Plain = Array with Counter

function main() returns ExitCode
	var items = Plain.create(0)
	items.push(Counter.create(4))
	let frozen = items
	let it = try frozen.createIterator() otherwise return 2
	let c = it.current()
	c.n = 99
	let first = try frozen.get(0) otherwise return 1
	return try first.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:20:2: 'c' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = c.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: the-current-element-of-a-cursor-passed-to-a-mutates-parameter-is-refused -->
The element `current()` lends is passed straight to `bump`, whose parameter is `mutates`, and a lent place cannot be handed to one.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Plain = Array with Counter

function bump(mutates c Counter)
	c.n = 99
end 'bump'

function main() returns ExitCode
	var items = Plain.create(0)
	items.push(Counter.create(4))
	let frozen = items
	let it = try frozen.createIterator() otherwise return 2
	bump(it.current())
	let first = try frozen.get(0) otherwise return 1
	return try first.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: specs/iterator-element-provenance/the-current-element-of-a-cursor-passed-to-a-mutates-parameter-is-refused.maxon:23:10: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'c'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

<!-- test: a-write-through-an-element-get-lends-is-refused -->
`get` on the `let` that took `items` over lends an element of `frozen`, and writing through the `let` bound to it is refused. No cursor is involved.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Plain = Array with Counter

function main() returns ExitCode
	var items = Plain.create(0)
	items.push(Counter.create(4))
	let frozen = items
	let c = try frozen.get(0) otherwise return 2
	c.n = 99
	let first = try frozen.get(0) otherwise return 1
	return try first.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:19:2: 'c' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = c.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-plain-for-variable-and-a-cursors-element-over-a-var-array-are-read-only -->
Over a `var` array the same two routes are refused: the variable of a plain `for` and the cursor's element both lend the array's records read-only.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Plain = Array with Counter

function main() returns ExitCode
	var items = Plain.create(0)
	items.push(Counter.create(4))
	items.push(Counter.create(5))
	for (_, c) in items.enumerated() 'each'
		c.n = try c.n + 10 otherwise panic("out of range")
	end 'each'
	var it = try items.createIterator() otherwise return 2
	let c = it.current()
	c.n = try c.n + 100 otherwise panic("out of range")
	try it.advance() otherwise return 3
	let d = it.current()
	d.n = try d.n + 1000 otherwise panic("out of range")
	let first = try items.get(0) otherwise return 1
	let second = try items.get(1) otherwise return 1
	return try (first.n + second.n - 1000 - 100) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E2013: <fragment>:19:3: 'c.n' is a part of 'c', the variable of a plain for, which lends each element read-only; write 'for mutates' to change the elements
error E2013: <fragment>:23:2: 'c' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = c.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:26:2: 'd' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = d.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-let-array-is-read-and-a-var-cursor-over-it-moves -->
A `var` cursor over a `let` array advances, and every element it yields is read: bound to a `let`, summed, passed to
a function that only reads. Nothing writes an element, so the program is accepted.

```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Counter'

typealias Plain = Array with Counter

function read(c Counter) returns Integer
	return c.n
end 'read'

function main() returns ExitCode
	var items = Plain.create(0)
	items.push(Counter.create(4))
	items.push(Counter.create(5))
	let frozen = items
	var total = 0 as Integer
	for (_, c) in frozen.enumerated() 'each'
		total = try total + read(c) otherwise panic("out of range")
	end 'each'
	var it = try frozen.createIterator() otherwise return 2
	let head = it.current()
	total = try total + head.n otherwise panic("out of range")
	try it.advance() otherwise return 3
	total = try total + read(it.current()) otherwise panic("out of range")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
18
```
