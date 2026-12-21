---
feature: static-trivial-element
status: experimental
keywords: [array, element, destroy, ownership, generics, leak-check]
category: codegen
---
# An element that owns nothing, and one that owns a value

## Documentation

An array element is either plain data, as an `Integer` is, or owns a value, as a `String` does. A read of a plain element
returns it, and a zero is a value. A write over an element that owns a value destroys the occupant it overwrites, so a
program that replaces the Strings of an array leaves none of them live: under `--count-allocations` such a program exits
0, not with the leak check's 99.

A generic body reached at two element types, `Bag uses Element`, does both through the same code, and the same record
reached through a concrete receiver (`w.items` typed `Array with Word`, `n.items` typed `Array with String`) must answer
for its own element: the word field reads and writes plainly, and the String field still destroys what a direct `set`
overwrites.

An array has no empty slot below its count, so a read of a managed element answers a value or `indexOutOfBounds` and never
`emptySlot`, which only a slot table answers.

## Tests

<!-- test: an-integer-element-read-asks-no-destructor-question -->
A checked `get` over `Array with Integer` reads each of six elements, whose sum is 55, and the zero element reads as the value 0.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Idx = int(0 to u64.max) implements ElementIndex

typealias WordArray = Array with Word

function pick(a WordArray, i Idx) returns Word
	return try a.get(i) otherwise panic("pick: index out of range")
end 'pick'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 6 'seed'
		a.push(i * i)
	end 'seed'
	var t = 0 as Word
	for i in 0 upto 6 'sum'
		t = try t + pick(a, i: i) otherwise panic("out of range")
	end 'sum'
	if t != 55 'total'
		return 1
	end 'total'
	if pick(a, i: 0) != 0 'zeroIsAValue'
		return 2
	end 'zeroIsAValue'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-integer-element-write-asks-no-destructor-question -->
Every slot of an array of `Integer` is written through `set` and read back, so a store that went to the wrong place is a wrong exit code.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function fill(mutates a WordArray, n Word)
	for i in 0 upto n 'each'
		try a.set(i as ElementIndex, value: try i * 3 + 1 otherwise panic("out of range")) otherwise panic("set: index out of range")
	end 'each'
end 'fill'

function main() returns ExitCode
	var a = WordArray.create(0)
	a.resize(5)
	fill(a, n: 5)
	var seen = 0 as Word
	for v in a 'check'
		seen = try seen + v otherwise panic("out of range")
	end 'check'
	if seen != 35 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-managed-element-write-still-destroys-the-occupant -->
The control for the write. A `set` over a managed element destroys the occupant it overwrites, and that is the runtime's job: the four Strings the loop replaces are released, so the leak check finds nothing live and the program exits 0.
```maxon
typealias Idx = int(0 to u64.max) implements ElementIndex

typealias Names = Array with String

function relabel(mutates a Names, i Idx)
	try a.set(i, value: "renamed-{i}") otherwise panic("set: index out of range")
end 'relabel'

function main() returns ExitCode
	var a = Names.create(0)
	for i in 0 upto 4 'seed'
		a.push("original-{i}")
	end 'seed'
	for i in 0 upto 4 'rewrite'
		relabel(a, i: i)
	end 'rewrite'
	var bytes = 0 as Idx
	for s in a 'measure'
		bytes = try bytes + s.byteLength() otherwise panic("out of range")
	end 'measure'
	if bytes != 36 'total'
		return 1
	end 'total'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-substituted-container-field-keeps-its-element-answer -->
A generic body is reached at two element types, and the same record reached through a CONCRETE receiver, `w.items` typed `Array with Word` and `n.items` typed `Array with String`, answers for its own element: the word field is read and written plainly, and the Strings the direct `set` overwrites are still destroyed (exit 0, not a leak).
```maxon
typealias Word = int(i64.min to i64.max)

typealias Idx = int(0 to u64.max) implements ElementIndex

type Bag uses Element
	typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, value Element) where Element implements Copyable
		items.push(value.clone())
	end 'add'

	function put(mutates self, i Idx, value Element) where Element implements Copyable
		try items.set(i, value: value.clone()) otherwise panic("Bag.put: index out of range")
	end 'put'

	function at(i Idx) returns Element throws ArrayError where Element implements Copyable
		return try items.get(i).clone()
	end 'at'
end 'Bag'

typealias WordBag = Bag with Word

typealias NameBag = Bag with String

function main() returns ExitCode
	var w = WordBag.create()
	w.add(10)
	w.add(20)
	w.put(1, value: 30)
	try w.items.set(0, value: 40) otherwise return 1
	if (try (try w.at(0) otherwise return 1) + (try w.items.get(1) otherwise return 1) otherwise panic("out of range")) != 70 'words'
		return 2
	end 'words'
	var n = NameBag.create()
	n.add("alpha")
	n.add("beta")
	n.put(0, value: "gamma")
	try n.items.set(1, value: "delta") otherwise return 1
	let first = try n.at(0) otherwise return 1
	let second = try n.items.get(1) otherwise return 1
	if first.byteLength() + second.byteLength() != 10 'names'
		return 3
	end 'names'
	return 0
end 'main'
```
```exitcode
0
```
