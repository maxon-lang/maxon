---
feature: static-stride-specialization
status: experimental
keywords: [array, element-size, stride, generics, narrow-element]
category: codegen
---
# Elements of every width, through concrete types and shared generic bodies

## Documentation

An array reads and writes its elements at the width of its element type: a machine word for `Array with Integer`, one
byte for a `ByteArray`, and a narrower ranged integer such as `int(0 to 3)` as a value of its own range. The cases here
drive the three widths through a concrete array type and through a generic body (`Bag uses Element`) that is reached at two
different widths, so a body that read one width's elements at another's gives a wrong answer rather than a slower one: an
8-byte access into a byte-sized buffer reads seven bytes of its neighbours, and a one-byte access into a word-sized one
keeps one byte of every element.

A record made inside a shared generic body has the width of the instantiation's element, and read back through the
concrete receiver it wears the substituted type, whose width is the same. `elementSize()` of the buffer states that width,
so the agreement is asserted rather than assumed (`a-substituted-container-field-is-byte-strided-as-it-is-typed`).

## Tests

<!-- test: a-known-word-stride-reads-with-no-dispatch -->
`for v in a` over an `Array with` an 8-byte element sums the six elements and counts them, so every element is read at its own width and none is skipped or read twice.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function total(a WordArray) returns Word
	var t = 0 as Word
	for v in a 'loop'
		t = try t + v otherwise panic("out of range")
	end 'loop'
	return t
end 'total'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 6 'seed'
		a.push(i * i)
	end 'seed'
	if total(a) != 55 'sum'
		return 1
	end 'sum'
	if a.count() != 6 'count'
		return 2
	end 'count'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-known-word-stride-write-keeps-every-other-guard -->
Every slot of an array of an 8-byte element is written with a value of its own and read back, so a wrong width or a wrong address is a wrong exit code.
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
	for i in 0 upto 5 'seed'
		a.push(0)
	end 'seed'
	fill(a, n: 5)
	var seen = 0 as Word
	for i in 0 upto 5 'check'
		seen = try seen + (try a.get(i) otherwise panic("get: index out of range")) otherwise panic("out of range")
	end 'check'
	if seen != 35 'sum'
		return 1
	end 'sum'
	if (try a.get(4) otherwise panic("get: index out of range")) != 13 'last'
		return 2
	end 'last'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-byte-stamp-reads-with-the-byte-arm-alone -->
A `ByteArray` is filled, summed by a `for` loop, written at one slot and read back, and its count is checked: each element is one byte wherever the array was made.

⚠ The values here are all genuinely byte-sized, so this case cannot go red on its own: the program that makes the width rule load-bearing is `a-substituted-container-field-is-byte-strided-as-it-is-typed` below.
```maxon
typealias Total = int(0 to u64.max)

function sumBytes(b ByteArray) returns Total
	var t = 0 as Total
	for v in b 'loop'
		t = try t + v as Total otherwise panic("out of range")
	end 'loop'
	return t
end 'sumBytes'

function main() returns ExitCode
	var b = ByteArray.create(0)
	for i in 0 upto 10 'seed'
		b.push(i as Byte)
	end 'seed'
	if sumBytes(b) != 45 'sum'
		return 1
	end 'sum'
	try b.set(3, value: 200) otherwise panic("set: index out of range")
	if (try b.get(3) otherwise panic("get: index out of range")) != 200 'written'
		return 2
	end 'written'
	if b.count() != 10 'count'
		return 3
	end 'count'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-two-bit-element-is-read-and-written-across-five-slots -->
An element of `int(0 to 3)` is read and written like any other: five elements are pushed, one is overwritten, and every one reads back as written, the fourth and the fifth among them. The sum of the five and the fourth element are asserted, so a store that clobbered a neighbour or a read that took the wrong bits answers wrong.
```maxon
typealias Q = int(0 to 3)

typealias QArray = Array with Q

function main() returns ExitCode
	var a = QArray.create(0)
	a.push(0)
	a.push(1)
	a.push(2)
	a.push(3)
	a.push(2)
	a.set(4, value: 1)
	var seen = 0 as Count
	for i in 0 upto 5 'read'
		seen = try seen + (a.get(i) as Count) otherwise panic("out of range")
	end 'read'
	if seen != 7 'sum'
		return 2
	end 'sum'
	if a.get(3) != 3 'fourth'
		return 3
	end 'fourth'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-shared-generic-body-keeps-the-runtime-fork -->
THE SHARED-BODY CONTROL. `Bag uses Element` is reached here at two different element widths, an 8-byte `Word` and a 1-byte `Byte`, and its `at` and `put` read and write both. Every value below is wrong by a factor of eight in one direction or the other if the width of one serves the other: an 8-byte access into a byte-sized buffer reads seven bytes of its neighbours, and a one-byte access into a word-sized one keeps one byte of every element. `main`'s own direct accesses on the same two element types are checked beside them.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Byte = int(0 to 255)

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

typealias ByteBag = Bag with Byte

typealias WordArray = Array with Word

function main() returns ExitCode
	var w = WordBag.create()
	w.add(1000000)
	w.add(2000000)
	w.put(1, value: 3000000)
	if (try w.at(0) otherwise return 1) != 1000000 'wordFirst'
		return 2
	end 'wordFirst'
	if (try w.at(1) otherwise return 1) != 3000000 'wordSecond'
		return 3
	end 'wordSecond'
	var b = ByteBag.create()
	b.add(200)
	b.add(7)
	b.put(1, value: 255)
	if (try b.at(0) otherwise return 1) != 200 'byteFirst'
		return 4
	end 'byteFirst'
	if (try b.at(1) otherwise return 1) != 255 'byteSecond'
		return 5
	end 'byteSecond'
	// The same element width reached directly.
	var direct = WordArray.create(0)
	direct.push(9)
	if (direct.get(0)) != 9 'directWord'
		return 6
	end 'directWord'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-substituted-container-field-is-byte-strided-as-it-is-typed -->
<!-- tier: stdlib -->
⛔⛔ **THE CONTROL THAT PINS THE RULE.** `Bag with Byte`'s `items` is declared `Array with Element` inside a shared generic body, and its record is made there with the instantiation's element width, one byte. Read from outside that body it wears the substituted type `Array with Byte`, whose width is one byte as well. The two agree, and that is what lets a read through the concrete type take one byte of an element and nothing else.

`elementSize()` asserts the record's own width, so the agreement is stated rather than assumed; `items.get(1)` then reads element 1. A shared body that made the record at the machine word again would answer `elementSize()` 8 first, exit code 1, and `get(1)` would read one byte out of the middle of an eight-byte slot.
```maxon
typealias Byte = int(0 to 255)

type Bag uses Element
	typealias Items = Array with Element
	export var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function add(mutates self, value Element) where Element implements Copyable
		items.push(value.clone())
	end 'add'
end 'Bag'

typealias ByteBag = Bag with Byte

function main() returns ExitCode
	var b = ByteBag.create()
	b.add(200)
	b.add(7)
	if b.items.managed.elementSize() != 1 'theRecordIsByteStrided'
		return 1
	end 'theRecordIsByteStrided'
	if (try b.items.get(0) otherwise return 2) != 200 'first'
		return 2
	end 'first'
	if (try b.items.get(1) otherwise return 3) != 7 'second'
		return 3
	end 'second'
	return 0
end 'main'
```
```exitcode
0
```
