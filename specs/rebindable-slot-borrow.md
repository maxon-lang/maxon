---
feature: rebindable-slot-borrow
status: stable
keywords: [ownership, borrow, field, global, rebind, clone, use-after-free, slot]
category: memory-management
---

# A Name Bound To A Copy Of A Value Read Out Of A REBINDABLE SLOT Keeps What It Read

## Documentation

A value read out of storage the program can overwrite, a `var` field or a top-level `var`, is borrowed from the slot,
so a name that outlives a store into the slot holds a copy of it:

```text
let old = items.clone()   // old is its own array, equal to what the field holds
items = fresh             // the store drops the field's array and puts fresh in its place
sum(old)                  // old still reads the array it was copied from
```

The storage outlives the name, but the value in it need not: a store into the slot drops the old occupant. The copy is
a value of its own, so the store drops only the slot's array and the copy is dropped when its name goes out of scope.
Binding the field itself (`let old = items`) is E3900: the field is borrowed, not owned.

A `let` field cannot be stored to (E2013), so its occupant is never replaced; a copy of it is its own value all the
same, and the program answers what it read.

## Tests

<!-- test: managed-field-read-survives-the-field-being-replaced -->
`let old = items.clone()` makes `old` its own array equal to the one the field holds; `items = fresh` drops the
field's array; the walk below reads `old`. The sum proves the elements are still there, and the run ends without a
leak.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder
	var items as IntArray

	static function create() returns Self
		return Self{items: IntArray.create(0)}
	end 'create'

	function fill(mutates self, n Integer)
		for i in 0 upto n 'each'
			items.push(i)
		end 'each'
	end 'fill'

	function swapAndRead(mutates self) returns Integer
		let old = items.clone()
		var fresh = IntArray.create(0)
		fresh.push(99)
		items = fresh
		var sum = 0 as Integer
		for i in 0 upto old.count() 'walk'
			sum = try sum + (old.get(i)) otherwise panic("out of range")
		end 'walk'
		return sum
	end 'swapAndRead'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	h.fill(5)
	return try h.swapAndRead() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: the-var-spelling-reads-the-same -->
The same read after two pushes and a store of an empty array: the copy keeps the two elements the field held.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Holder
	var items as IntArray

	static function create() returns Self
		return Self{items: IntArray.create(0)}
	end 'create'

	function swapAndRead(mutates self) returns Integer
		items.push(3)
		items.push(4)
		let old = items.clone()
		items = IntArray.create(0)
		var sum = 0 as Integer
		for i in 0 upto old.count() 'walk'
			sum = try sum + (old.get(i)) otherwise panic("out of range")
		end 'walk'
		return sum
	end 'swapAndRead'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create()
	return try h.swapAndRead() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: string-field-read-survives-the-field-being-replaced -->
⭐ **A `String` FIELD.** `old` is a copy of the field's text, so a store of a new text cannot change what `old` reads,
whatever the allocator puts next. The case builds its strings at run time, allocates a filler after the store, and
prints the text `old` read.

```maxon
type Holder
	var name as String

	static function create(n String) returns Self
		return Self{name: n.clone()}
	end 'create'

	function swapAndRead(mutates self, fresh String) returns String
		let old = name.clone()
		name = fresh.clone()
		let filler = "filler {9} padded out long enough for the heap"
		return "[{old}] [{name}] [{filler}]"
	end 'swapAndRead'
end 'Holder'

function main() returns ExitCode
	var h = Holder.create("hello world {40 + 2} padded out long enough for the heap")
	print(h.swapAndRead("replacement {7} padded out long enough for the heap"))
	return 0
end 'main'
```
```stdout
[hello world 42 padded out long enough for the heap] [replacement 7 padded out long enough for the heap] [filler 9 padded out long enough for the heap]
```

<!-- test: an-immutable-field-read-is-counted-too -->
A `let` field cannot be stored to, so its occupant is never replaced; the copy made of it is its own value like any
other, and the program answers what it read.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Frozen
	let items as IntArray

	static function create() returns Self
		var a = IntArray.create(0)
		a.push(4)
		a.push(5)
		return Self{items: a}
	end 'create'

	function total() returns Integer
		let held = items.clone()
		var sum = 0 as Integer
		for i in 0 upto held.count() 'walk'
			sum = try sum + (held.get(i)) otherwise panic("out of range")
		end 'walk'
		return sum
	end 'total'
end 'Frozen'

function main() returns ExitCode
	let f = Frozen.create()
	return try f.total() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: a-destructured-name-keeps-the-surface-of-its-type -->
A name bound out of a tuple keeps the surface of its type: `let (m, _) = pair()` binds `m` to the first element,
a read off the hidden tuple temp, and `m.count()` reads the array.
```maxon
typealias Int = int(i64.min to i64.max)

function pair() returns (ByteArray, Int)
	return ("hello!".toByteArray(), 7)
end 'pair'

function main() returns ExitCode
	let (m, _) = pair()
	return try m.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```
