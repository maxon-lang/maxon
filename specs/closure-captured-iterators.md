---
feature: closure-captured-iterators
keywords: [closure, capture, iterator, borrow, mutates captures, element, collection, holder]
category: semantics
---

# A Closure Cannot Capture an Iterator

## Documentation

An iterator borrows the collection it was created from, so a closure that captures one would hold a borrow of that
collection and could outlive it: the capture is refused (E3927), whether the closure only reads through the iterator
or writes through it, is returned, is nested in another closure, or reaches the iterator through a tuple. An iterator
kept in a record or in a type of the program's own is a borrowed value stored in a field, which is refused where it
is stored (E3900).

The element an iterator reads is a place borrowed from the collection, to be read: it cannot be passed to a `mutates`
parameter (E2013), cannot be returned as a value (E3900), and, being a plain value, cannot be passed where a
`frozen with` value is expected (E3005).

## Tests

<!-- test: error.a-closure-over-an-array-iterator-is-refused-at-the-capture-and-at-the-write -->
`bumpFirst` captures an iterator over its parameter in a closure that writes the element it reads. The iterator borrows the array, so the closure cannot take it over, and the element it lends is read-only, so it cannot go to a function that writes it.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

function bumpFirst(boxes BoxArray) returns Count
	let it = try boxes.createIterator() otherwise panic("empty")
	return runIt(function() gives bumpBox(it.current()))
end 'bumpFirst'

function main() returns ExitCode
	var fill = BoxArray.create(0)
	fill.push(Box.create(1))
	let frozen = freeze(fill)
	print("{bumpFirst(frozen)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/closure-captured-iterators/error.a-closure-over-an-array-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:40: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E2013: specs/closure-captured-iterators/error.a-closure-over-an-array-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:43: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'box'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

<!-- test: error.a-returned-closure-over-an-array-iterator-is-refused-at-the-capture-and-at-the-write -->
`makeBump` returns the closure, which would outlive the array its iterator borrows, so the capture is refused; the element the iterator lends is read-only, so passing it to a function that writes it is refused too.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

function makeBump(boxes BoxArray) returns Bump
	let it = try boxes.createIterator() otherwise panic("empty")
	return function() gives bumpBox(it.current())
end 'makeBump'

function main() returns ExitCode
	var fill = BoxArray.create(0)
	fill.push(Box.create(1))
	let frozen = freeze(fill)
	var g = makeBump(frozen)
	print("{runIt(g)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/closure-captured-iterators/error.a-returned-closure-over-an-array-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:34: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E2013: specs/closure-captured-iterators/error.a-returned-closure-over-an-array-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:37: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'box'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

<!-- test: error.a-closure-over-a-list-iterator-is-refused-at-the-capture-and-at-the-write -->
The same closure over a `List` iterator.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxList = List with Box

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

function bumpFirst(boxes BoxList) returns Count
	let it = try boxes.createIterator() otherwise panic("empty")
	return runIt(function() gives bumpBox(it.current()))
end 'bumpFirst'

function main() returns ExitCode
	var fill = BoxList.create()
	fill.append(Box.create(1))
	let frozen = freeze(fill)
	print("{bumpFirst(frozen)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/closure-captured-iterators/error.a-closure-over-a-list-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:40: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E2013: specs/closure-captured-iterators/error.a-closure-over-a-list-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:43: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'box'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

<!-- test: error.a-closure-over-a-map-iterator-is-refused-at-the-capture-and-at-the-write -->
The same closure over a `Map` iterator, writing a value of the map.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxMap = Map with (String, Box)

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

function bumpFirst(boxes BoxMap) returns Count
	let it = try boxes.createIterator() otherwise panic("empty")
	return runIt(function() gives bumpBox(it.current().1))
end 'bumpFirst'

function main() returns ExitCode
	var fill = BoxMap.create()
	fill.upsert("a", value: Box.create(1))
	let frozen = freeze(fill)
	print("{bumpFirst(frozen)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/closure-captured-iterators/error.a-closure-over-a-map-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:40: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E2013: specs/closure-captured-iterators/error.a-closure-over-a-map-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:53: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'box'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

<!-- test: error.a-closure-over-an-iterator-of-a-records-collection-is-refused-at-the-capture-and-at-the-write -->
The iterator runs over the `items` field of the parameter record.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

type Coll
	export var items as BoxArray

	static function create() returns Self
		return Self{items: BoxArray.create(0)}
	end 'create'

	function add(mutates self, box Box)
		items.push(box.clone())
	end 'add'
end 'Coll'

function bumpFirst(coll Coll) returns Count
	let it = try coll.items.createIterator() otherwise panic("empty")
	return runIt(function() gives bumpBox(it.current()))
end 'bumpFirst'

function main() returns ExitCode
	var coll = Coll.create()
	coll.add(Box.create(1))
	let frozen = freeze(coll.clone())
	print("{bumpFirst(frozen)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/closure-captured-iterators/error.a-closure-over-an-iterator-of-a-records-collection-is-refused-at-the-capture-and-at-the-write.maxon:37:40: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E2013: specs/closure-captured-iterators/error.a-closure-over-an-iterator-of-a-records-collection-is-refused-at-the-capture-and-at-the-write.maxon:37:43: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'box'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

<!-- test: error.a-returned-closure-over-an-iterator-through-a-holder-is-refused-at-the-capture-and-at-the-write -->
`makeBump` reaches the collection through a `Cur` that holds its parameter and returns a closure over the iterator.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

type Coll
	export var items as BoxArray

	static function create() returns Self
		return Self{items: BoxArray.create(0)}
	end 'create'

	function add(mutates self, box Box)
		items.push(box.clone())
	end 'add'
end 'Coll'

type Cur
	export var coll as Coll
	var pos as Count

	static function create(coll Coll, pos Count) returns Self
		return Self{coll: coll.clone(), pos: pos}
	end 'create'
end 'Cur'

function makeBump(coll Coll) returns Bump
	let h = Cur.create(coll, pos: 0)
	let it = try h.coll.items.createIterator() otherwise panic("empty")
	return function() gives bumpBox(it.current())
end 'makeBump'

function main() returns ExitCode
	var coll = Coll.create()
	coll.add(Box.create(1))
	let frozen = freeze(coll.clone())
	var g = makeBump(frozen)
	print("{runIt(g)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/closure-captured-iterators/error.a-returned-closure-over-an-iterator-through-a-holder-is-refused-at-the-capture-and-at-the-write.maxon:47:34: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E2013: specs/closure-captured-iterators/error.a-returned-closure-over-an-iterator-through-a-holder-is-refused-at-the-capture-and-at-the-write.maxon:47:37: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'box'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

<!-- test: error.a-closure-inside-a-closure-over-an-iterator-is-refused-at-the-capture-and-at-the-write -->
The inner closure uses the iterator the outer closure captured.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

function makeBump(boxes BoxArray) returns Bump
	let it = try boxes.createIterator() otherwise panic("empty")
	return function() gives runIt(function() gives bumpBox(it.current()))
end 'makeBump'

function main() returns ExitCode
	var fill = BoxArray.create(0)
	fill.push(Box.create(1))
	let frozen = freeze(fill)
	var g = makeBump(frozen)
	print("{runIt(g)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/closure-captured-iterators/error.a-closure-inside-a-closure-over-an-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:57: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E2013: specs/closure-captured-iterators/error.a-closure-inside-a-closure-over-an-iterator-is-refused-at-the-capture-and-at-the-write.maxon:25:60: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'box'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

<!-- test: error.a-user-iterator-holding-a-borrowed-array-is-refused-where-it-keeps-the-array -->
An iterator type of the program's own that keeps the array its constructor borrows is refused where it keeps it and where it hands back an element of it.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

type Cursor
	var boxes as BoxArray
	var pos as Count

	static function over(boxes BoxArray) returns Self
		return Self{boxes: boxes, pos: 0}
	end 'over'

	function current() returns Box
		return try boxes.get(pos) otherwise panic("empty")
	end 'current'
end 'Cursor'

function bumpFirst(boxes BoxArray) returns Count
	let it = Cursor.over(boxes)
	return runIt(function() gives bumpBox(it.current()))
end 'bumpFirst'

function main() returns ExitCode
	var fill = BoxArray.create(0)
	fill.push(Box.create(1))
	let frozen = freeze(fill)
	print("{bumpFirst(frozen)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:28:22: 'boxes' is borrowed, not owned, so it cannot be moved into field 'boxes'; use 'boxes.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:32:20: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E2013: <fragment>:38:43: the 'mutates' parameter 'box' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: error.a-plain-closure-hands-an-element-of-a-captured-iterator-to-a-frozen-parameter -->
The closure passes the element its iterator reads, a plain `Box`, to a parameter of type `frozen with Box`, which is refused.
```maxon
typealias Peek = function() returns Count

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function look(box frozen with Box) returns Count
	return box.count
end 'look'

function runIt(g Peek) returns Count
	return g()
end 'runIt'

function peekFirst(boxes BoxArray) returns Count
	let it = try boxes.createIterator() otherwise panic("empty")
	return runIt(function() gives look(it.current()))
end 'peekFirst'

function main() returns ExitCode
	var boxes = BoxArray.create(0)
	boxes.push(Box.create(1))
	print("{peekFirst(boxes)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:24:32: argument type mismatch for 'box': expected 'frozen with Box', got 'Box'
```

<!-- test: error.a-closure-that-only-reads-through-an-iterator-is-refused-at-the-capture -->
A closure that only reads through its iterator captures the iterator all the same, and the iterator borrows the array, so the capture is refused.
```maxon
typealias Peek = function() returns Count

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function runIt(g Peek) returns Count
	return g()
end 'runIt'

function peekFirst(boxes BoxArray) returns Count
	let it = try boxes.createIterator() otherwise panic("empty")
	return runIt(function() gives it.current().count)
end 'peekFirst'

function main() returns ExitCode
	var fill = BoxArray.create(0)
	fill.push(Box.create(1))
	let frozen = freeze(fill)
	print("{peekFirst(frozen)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: <fragment>:20:32: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
```

<!-- test: error.a-closure-over-an-iterator-held-in-a-tuple-is-refused-at-the-capture-and-at-the-write -->
The iterator is held in a tuple (`(it, 1)`) and the closure uses `pair.0`.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

function bumpFirst(boxes BoxArray) returns Count
	let it = try boxes.createIterator() otherwise panic("empty")
	let pair = (it, 1)
	return runIt(function() gives bumpBox(pair.0.current()))
end 'bumpFirst'

function main() returns ExitCode
	var fill = BoxArray.create(0)
	fill.push(Box.create(1))
	let frozen = freeze(fill)
	print("{bumpFirst(frozen)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/closure-captured-iterators/error.a-closure-over-an-iterator-held-in-a-tuple-is-refused-at-the-capture-and-at-the-write.maxon:26:40: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E2013: specs/closure-captured-iterators/error.a-closure-over-an-iterator-held-in-a-tuple-is-refused-at-the-capture-and-at-the-write.maxon:26:47: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'box'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

<!-- test: error.a-returned-closure-handing-back-an-element-of-an-iterator-is-refused -->
`makeFetch` returns a closure that hands back the element its iterator reads: the closure may not capture the iterator, and the element is a place borrowed from the array, so it cannot be returned as a value.
```maxon
typealias Fetch = function() returns Box mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

function makeFetch(boxes BoxArray) returns Fetch
	let it = try boxes.createIterator() otherwise panic("empty")
	return function() gives it.current()
end 'makeFetch'

function main() returns ExitCode
	var boxes = BoxArray.create(0)
	let first = Box.create(1)
	boxes.push(first.clone())
	var g = makeFetch(boxes)
	var got = g()
	got.count = try got.count + 5 otherwise panic("out of range")
	print("{first.count}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: <fragment>:16:26: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E3900: <fragment>:16:29: 'current' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-closure-over-an-iterator-held-in-a-record-is-refused-at-the-record-and-at-the-capture -->
The iterator is held in a `Lens` record the closure captures: the record may not keep the borrowed iterator, and the closure may not take it over.
```maxon
typealias Bump = function() returns Count mutates captures

type Box
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Box'

typealias BoxArray = Array with Box

typealias BoxIter = ArrayIterator with Box

function bumpBox(mutates box Box) returns Count
	box.count = try box.count + 1 otherwise panic("out of range")
	return box.count
end 'bumpBox'

function runIt(mutates g Bump) returns Count
	return g()
end 'runIt'

type Lens
	export var it as BoxIter

	static function over(it BoxIter) returns Self
		return Self{it: it}
	end 'over'
end 'Lens'

function bumpFirst(boxes BoxArray) returns Count
	let lens = Lens.over(try boxes.createIterator() otherwise panic("empty"))
	return runIt(function() gives bumpBox(lens.it.current()))
end 'bumpFirst'

function main() returns ExitCode
	var fill = BoxArray.create(0)
	fill.push(Box.create(1))
	let frozen = freeze(fill)
	print("{bumpFirst(frozen)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: specs/closure-captured-iterators/error.a-closure-over-an-iterator-held-in-a-record-is-refused-at-the-record-and-at-the-capture.maxon:29:19: 'it' is borrowed, not owned, so it cannot be moved into field 'it'; use 'it.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3927: specs/closure-captured-iterators/error.a-closure-over-an-iterator-held-in-a-record-is-refused-at-the-record-and-at-the-capture.maxon:35:40: this value holds a borrow, so the closure that captures it cannot take it over: it could outlive what it borrows; pass it to the call that uses it instead
error E2013: specs/closure-captured-iterators/error.a-closure-over-an-iterator-held-in-a-record-is-refused-at-the-record-and-at-the-capture.maxon:35:48: 'current' returns a borrowed place to be read, so what it gives cannot be passed to the 'mutates' parameter 'box'; change the place it borrows from instead (a 'let' field changes only once it is declared 'var'), or change a copy: 'var x = current(...).clone()'
```

