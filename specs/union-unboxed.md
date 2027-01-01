---
feature: union-unboxed
status: experimental
keywords: [union, payload, unboxed, tagged pointer, ownership, drop]
category: ownership
---

# Unboxed Unions

## Documentation

A union with a payload is stored without a heap box of its own where one of these holds:

- it has two cases, one carrying a value and one carrying nothing, and the value is held with the empty case
  beside it or in a pattern of its bits that no value has. A record, an array or another box address has 0; a
  `String` or a `Character` has a pattern of its two words. An enum, a `bool` and an integer of at most 4 bytes
  take the value's bytes where those have a pattern to spare, and the case's index and the value where they have
  none, as every `float32` does. An integer of 8 bytes is held so where its lower bound is from -2147483647 to
  2147483647 and its upper bound at most `i64.max`. Any other integer of 8 bytes, a `bits(64)` and a `float` are
  held as two words, the number and then the case's index;
- otherwise, it has at most seven cases, each carrying no payload or exactly one value that is the address of
  a box (a record, an array, a map, a function value, an interface value, a frozen value, a service handle or a
  promise): one machine word holding the payload's address and, in its low three bits, the case's key, its
  declaration position counted from one. A case with no payload is the key alone.

Making such a union allocates nothing but the payload; dropping one releases the payload it holds. A union with
no payload at all is a bare tag. Any other union keeps the heap box: one with eight or more cases, one with a
case of two payloads, one with a payload that is a number, a `bool`, an enum, a `String`, a `Character`, another
union or a reply where the union is none of the two-case forms above, and the compiler's own request and reply unions. The forms behave alike: the same ownership,
the same `match`, the same diagnostics.

A match binding of a payload is a `let`; a union takes a new payload by being assigned a new case. Writing
through the payload record in place (`c.n = c.n + 1`) is legal whatever the scrutinee is.

## Tests

<!-- test: construct-and-match-a-string-payload -->
A single-`String` union is constructed, passed to a function and matched.
```maxon
union Named
	anonymous
	named(name String)
end 'Named'

function describe(n Named) returns String
	return match n 'show'
		named(name) gives name.clone()
		anonymous gives "none"
	end 'show'
end 'describe'

function main() returns ExitCode
	let a = Named.named("hello world this is a long enough string to be heap")
	let b = Named.anonymous
	print("{describe(a)}\n")
	print("{describe(b)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello world this is a long enough string to be heap
none
```

<!-- test: a-copy-of-the-union-shares-the-payload-and-both-drop -->
Two names for one union each own a reference, and the payload is released once both are gone.
```maxon
typealias Mass = int(0 to 100)

type Body
	export var mass as Mass

	static function create(mass Mass) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Holder
	empty
	holding(body Body)
end 'Holder'

function mass(h Holder) returns Mass
	return match h 'kind'
		holding(b) gives b.mass
		empty gives 0
	end 'kind'
end 'mass'

function main() returns ExitCode
	let a = Holder.holding(Body.create(7))
	let b = a.clone()
	return (mass(a) + mass(b)) as ExitCode
end 'main'
```
```exitcode
14
```

<!-- test: a-var-union-assigned-to-another-case-drops-the-old-payload -->
```maxon
typealias Mass = int(0 to 100)

type Body
	export var mass as Mass

	static function create(mass Mass) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Holder
	empty
	holding(body Body)
end 'Holder'

function main() returns ExitCode
	var h = Holder.holding(Body.create(3))
	h = Holder.holding(Body.create(5))
	h = Holder.empty
	h = Holder.holding(Body.create(9))
	return match h 'kind'
		holding(b) gives b.mass as ExitCode
		empty gives 0
	end 'kind'
end 'main'
```
```exitcode
9
```

<!-- test: a-union-in-an-array-and-in-a-map -->
```maxon
typealias Mass = int(0 to 100)

type Body
	export var mass as Mass

	static function create(mass Mass) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Holder
	empty
	holding(body Body)
end 'Holder'

typealias HolderArray = Array with Holder

typealias HolderMap = Map with (String, Holder)

function mass(h Holder) returns Mass
	return match h 'kind'
		holding(b) gives b.mass
		empty gives 0
	end 'kind'
end 'mass'

function main() returns ExitCode
	var all = HolderArray.create(0)
	all.push(Holder.holding(Body.create(4)))
	all.push(Holder.empty)
	all.push(Holder.holding(Body.create(6)))
	var byName = HolderMap.create()
	byName.upsert("a", value: Holder.holding(Body.create(10)))
	var total = 0 as Mass
	for h in all 'eachHolder'
		total = try total + mass(h) otherwise panic("out of range")
	end 'eachHolder'
	let found = try byName.get("a") otherwise return 99
	return (total + mass(found)) as ExitCode
end 'main'
```
```exitcode
20
```

<!-- test: a-generic-record-holds-a-union -->
```maxon
union Named
	anonymous
	named(name String)
end 'Named'

type Box uses T
	export var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'
end 'Box'

typealias NamedBox = Box with Named

function main() returns ExitCode
	let boxed = NamedBox.create(Named.named("generic"))
	return match boxed.item 'kind'
		named(name) gives try name.byteLength() as ExitCode otherwise panic("out of range")
		anonymous gives 0
	end 'kind'
end 'main'
```
```exitcode
7
```

<!-- test: an-eighth-payload-case-keeps-the-box-and-the-behaviour -->
A union with a `String` payload is held in a box, and so is one of eight cases with a payload; this one is both, and behaves as the word form does.
```maxon
union Wide
	p0(value String)
	p1(value String)
	p2(value String)
	p3(value String)
	p4(value String)
	p5(value String)
	p6(value String)
	p7(value String)
end 'Wide'

function main() returns ExitCode
	let w = Wide.p7("boxed")
	return match w 'kind'
		p7(value) gives try value.byteLength() as ExitCode otherwise panic("out of range")
		p0 or
		p1 or
		p2 or
		p3 or
		p4 or
		p5 or
		p6 gives 0
	end 'kind'
end 'main'
```
```exitcode
5
```

<!-- test: a-seven-case-union-is-a-word -->
```maxon
union Narrow
	c0
	c1
	c2
	c3
	c4
	c5
	text(value String)
end 'Narrow'

function main() returns ExitCode
	let w = Narrow.text("word")
	return match w 'kind'
		text(value) gives try value.byteLength() as ExitCode otherwise panic("out of range")
		c0 or
		c1 or
		c2 or
		c3 or
		c4 or
		c5 gives 0
	end 'kind'
end 'main'
```
```exitcode
4
```

<!-- test: ordinal-and-name-read-the-tag -->
```maxon
union Named
	anonymous
	named(name String)
end 'Named'

function main() returns ExitCode
	let a = Named.named("x")
	let b = Named.anonymous
	print("{a.name} {a.ordinal} {b.name} {b.ordinal}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
named 1 anonymous 0
```

<!-- test: clone-copies-the-payload -->
```maxon
union Named
	anonymous
	named(name String)
end 'Named'

function main() returns ExitCode
	let a = Named.named("clone me")
	let b = a.clone()
	return match b 'kind'
		named(name) gives try name.byteLength() as ExitCode otherwise panic("out of range")
		anonymous gives 0
	end 'kind'
end 'main'
```
```exitcode
8
```

<!-- test: from-name-builds-a-payload-free-case -->
```maxon
union Named
	anonymous
	named(name String)
end 'Named'

function main() returns ExitCode
	let made = try Named.fromName("anonymous") otherwise return 9
	return match made 'kind'
		anonymous gives 0
		named gives 1
	end 'kind'
end 'main'
```
```exitcode
0
```

<!-- test: a-thrown-error-union-keeps-its-payload -->
A union that implements `Error` and is held as its payload's `String` words is thrown in a box of its own, and the handler that names it reads its payload.
```maxon
union Failure implements Error
	none
	because(reason String)
end 'Failure'

function risky() throws Failure
	throw Failure.because("broken")
end 'risky'

function main() returns ExitCode
	try risky() otherwise (e) 'caught'
		return match e 'kind'
			because(reason) gives try reason.byteLength() as ExitCode otherwise panic("out of range")
			none gives 0
		end 'kind'
	end 'caught'
	return 1
end 'main'
```
```exitcode
6
```

<!-- test: a-payload-free-word-moved-out-of-a-field-is-fresh -->
A field filled only with payload-free words (here through a ternary of two cases) keeps its slot exclusive, so a
reader that swaps the word out hands the caller a value it may store into a `let` field.
```maxon
typealias Bit = int(0 to 1)

union Log
	discarded
	recorded(text String)
end 'Log'

function peek(l Log) returns Bit
	return match l 'kind'
		recorded gives 1
		discarded gives 0
	end 'kind'
end 'peek'

type Scanner
	var comments as Log

	static function create(flag bool) returns Self
		return Self{comments: Log.discarded if flag else Log.discarded}
	end 'create'

	function note() returns Bit
		return peek(self.comments)
	end 'note'

	function takeComments(mutates self) returns Log
		let taken = self.comments.clone()
		self.comments = Log.discarded
		return taken
	end 'takeComments'
end 'Scanner'

type Lexed
	export let comments as Log

	static function create(comments Log) returns Self
		return Self{comments: comments.clone()}
	end 'create'
end 'Lexed'

function main() returns ExitCode
	var scanner = Scanner.create(true)
	let n = scanner.note()
	print("{n}")
	let log = scanner.takeComments()
	let lexed = Lexed.create(log)
	return match lexed.comments 'kind'
		recorded gives 1
		discarded gives 0
	end 'kind'
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: a-service-replies-with-a-payload-free-word-and-a-constructed-one -->
A service method that returns a payload-free case on one path and a constructed case on another replies with a value it solely owns on both.
```maxon
typealias Tally = int(0 to 1000)

type Counts
	export var lines = 0 as Tally

	static function of(content ByteArray) returns Self
		var counts = Self{}
		counts.lines = try content.count() as Tally otherwise panic("out of range")
		return counts
	end 'of'
end 'Counts'

union FileCount
	counted(counts Counts)
	unreadable
end 'FileCount'

service Counter has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function count(empty bool) returns FileCount
		if empty 'nothingToCount'
			return FileCount.unreadable
		end 'nothingToCount'
		return FileCount.counted(Counts.of(ByteArray.create(3)))
	end 'count'
end 'Counter'

function main() returns ExitCode
	let h = spawn Counter.create()
	let gone = try await h.count(true) otherwise FileCount.unreadable
	let there = try await h.count(false) otherwise FileCount.unreadable
	let first = match gone 'kind'
		counted(c) gives c.lines
		unreadable gives 7
	end 'kind'
	let second = match there 'kind'
		counted(c) gives c.lines
		unreadable gives 7
	end 'kind'
	print("{first} {second}\n")
	h.stop()
	return 0
end 'main'
```
```stdout
7 3
```
```exitcode
0
```

<!-- test: an-all-let-union-with-a-struct-payload-is-shared-with-a-service -->
Every payload of `Shape` is a `let` and `Point` is value-like (every field is a `let` of a value type), so `Shape` counts as a value: it needs no `freeze` (a `freeze` of it is E3200), and the send hands the word to the service by move, as it hands over a `String`, so `s` is read before the send and not after. The struct payload's header is met by one share walk, and the service reads the payload.
```maxon
typealias Coord = int(0 to 1000)

type Point
	export let x as Coord
	export let y as Coord
	export let label as String

	static function create(x Coord, y Coord, label String) returns Self
		return Self{x: x, y: y, label: label.clone()}
	end 'create'
end 'Point'

union Shape
	dot(at Point)
	nothing
end 'Shape'

service Store has stopPolicy Drain
	var seen = 0 as Coord

	static function create() returns Self
		return Self{}
	end 'create'

	export function keep(mutates self, s frozen with Shape) returns Coord
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return match s 'shape'
			dot(at) gives try at.x + at.y + at.label.byteLength() as Coord otherwise panic("out of range")
			nothing gives 0
		end 'shape'
	end 'keep'
end 'Store'

function weigh(s Shape) returns Coord
	return match s 'shape'
		dot(at) gives try at.x + at.y + at.label.byteLength() as Coord otherwise panic("out of range")
		nothing gives 0
	end 'shape'
end 'weigh'

function main() returns ExitCode
	let h = spawn Store.create()
	let s = Shape.dot(Point.create(10, y: 20, label: "cde{2}"))
	let mine = weigh(s)
	let r = try await h.keep(freeze(s)) otherwise 0
	print("{r} {mine}\n")
	h.stop()
	return 0
end 'main'
```
```stdout
34 34
```
```exitcode
0
```

<!-- test: an-all-let-union-with-a-mutable-struct-payload-is-shared-with-a-service -->
`Shape`'s payloads are `let`, but the struct they hold has a `var` field, so the payload walk meets its record as owned state while the word is shared with the service and viewed by `w`.
```maxon
typealias Coord = int(0 to 1000)

type Cell
	export var n as Coord
	export let label as String

	static function create(n Coord, label String) returns Self
		return Self{n: n, label: label.clone()}
	end 'create'
end 'Cell'

union Shape
	cell(c Cell)
	nothing
end 'Shape'

service Store has stopPolicy Drain
	var seen = 0 as Coord

	static function create() returns Self
		return Self{}
	end 'create'

	export function keep(mutates self, s frozen with Shape) returns Coord
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return match s 'shape'
			cell(c) gives try c.n + c.label.byteLength() as Coord otherwise panic("out of range")
			nothing gives 0
		end 'shape'
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let s = freeze(Shape.cell(Cell.create(7, label: "cde{2}")))
	let w = s.clone()
	let r = try await h.keep(s) otherwise 0
	let mine = match w 'shape'
		cell(c) gives try c.n + c.label.byteLength() as Coord otherwise panic("out of range")
		nothing gives 0
	end 'shape'
	print("{r} {mine}\n")
	h.stop()
	return 0
end 'main'
```
```stdout
11 11
```
```exitcode
0
```

<!-- test: an-all-let-union-is-shared-while-several-words-hold-a-mutable-struct-payload -->
Three words hold one `Shape` payload while a fourth reference travels with the send. The share walk meets the payload record once, as a view of an immutable union, and the owners outside the graph are tolerated.
```maxon
typealias Coord = int(0 to 1000)

type Cell
	export var n as Coord
	export let label as String

	static function create(n Coord, label String) returns Self
		return Self{n: n, label: label.clone()}
	end 'create'
end 'Cell'

union Shape
	cell(c Cell)
	nothing
end 'Shape'

service Store has stopPolicy Drain
	var seen = 0 as Coord

	static function create() returns Self
		return Self{}
	end 'create'

	export function keep(mutates self, s frozen with Shape) returns Coord
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return match s 'shape'
			cell(c) gives try c.n + c.label.byteLength() as Coord otherwise panic("out of range")
			nothing gives 0
		end 'shape'
	end 'keep'
end 'Store'

function weigh(s Shape) returns Coord
	return match s 'shape'
		cell(c) gives try c.n + c.label.byteLength() as Coord otherwise panic("out of range")
		nothing gives 0
	end 'shape'
end 'weigh'

function main() returns ExitCode
	let h = spawn Store.create()
	let s = freeze(Shape.cell(Cell.create(5, label: "ab{1}")))
	let a = s.clone()
	let b = s.clone()
	let r = try await h.keep(s.clone()) otherwise 0
	print("{r} {weigh(a)} {weigh(b)} {weigh(s)}\n")
	h.stop()
	return 0
end 'main'
```
```stdout
8 8 8 8
```
```exitcode
0
```

<!-- test: an-all-let-union-is-shared-while-several-words-hold-a-string-payload -->
```maxon
typealias Count = int(0 to 1000)

union Note
	text(body String)
	blank
end 'Note'

service Store has stopPolicy Drain
	var seen = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	export function keep(mutates self, n frozen with Note) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return match n 'note'
			text(body) gives try body.byteLength() as Count otherwise panic("out of range")
			blank gives 0
		end 'note'
	end 'keep'
end 'Store'

function weigh(n Note) returns Count
	return match n 'note'
		text(body) gives try body.byteLength() as Count otherwise panic("out of range")
		blank gives 0
	end 'note'
end 'weigh'

function main() returns ExitCode
	let h = spawn Store.create()
	let n = Note.text("abc{1}")
	let a = n.clone()
	let b = n.clone()
	let wa = weigh(a)
	let wb = weigh(b)
	let wn = weigh(n)
	let r = try await h.keep(freeze(n)) otherwise 0
	print("{r} {wa} {wb} {wn}\n")
	h.stop()
	return 0
end 'main'
```
```stdout
4 4 4 4
```
```exitcode
0
```

<!-- test: an-all-let-union-with-an-array-payload-is-shared-with-a-service -->
The payloads are a `ByteArray` and an `Array` of `String`, each sent to a service.
```maxon
typealias Count = int(0 to 10000)

typealias WordArray = Array with String

union Blob
	bytes(data ByteArray)
	words(list WordArray)
	nothing
end 'Blob'

service Store has stopPolicy Drain
	var seen = 0 as Count

	static function create() returns Self
		return Self{}
	end 'create'

	export function keep(mutates self, b frozen with Blob) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return match b 'blob'
			bytes(data) gives try data.count() as Count otherwise panic("out of range")
			words(list) gives try list.count() as Count otherwise panic("out of range")
			nothing gives 0
		end 'blob'
	end 'keep'
end 'Store'

function weigh(b Blob) returns Count
	return match b 'blob'
		bytes(data) gives try data.count() as Count otherwise panic("out of range")
		words(list) gives try list.count() as Count otherwise panic("out of range")
		nothing gives 0
	end 'blob'
end 'weigh'

function nineBytes() returns ByteArray
	var data = ByteArray.create(0)
	data.resize(9)
	return data
end 'nineBytes'

function twoWords() returns WordArray
	var list = WordArray.create(0)
	list.push("one{1}")
	list.push("two{2}")
	return list
end 'twoWords'

function main() returns ExitCode
	let h = spawn Store.create()
	var blob = freeze(Blob.nothing)
	blob = freeze(Blob.bytes(nineBytes()))
	var other = freeze(Blob.nothing)
	other = freeze(Blob.words(twoWords()))
	let before = weigh(blob)
	let r = try await h.keep(blob) otherwise 0
	let q = try await h.keep(other) otherwise 0
	print("{before} {r} {q}\n")
	h.stop()
	return 0
end 'main'
```
```stdout
9 9 2
```
```exitcode
0
```

<!-- test: a-match-on-a-temporary-word-gives-its-payload -->
```maxon
union Named
	anonymous
	named(name String)
end 'Named'

function make(long bool) returns Named
	return Named.named("hello") if long else Named.anonymous
end 'make'

function main() returns ExitCode
	let a = match make(true) 'read'
		named(name) gives name.byteLength()
		anonymous gives 0
	end 'read'
	let b = match make(false) 'read'
		named(name) gives name.byteLength()
		anonymous gives 0
	end 'read'
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: every-stored-tag-binds-its-own-payload-through-both-dispatch-shapes -->
`Wide` fills all seven stored tags, so its seven-interval `match` dispatches through a search or a table, and the payload cases at stored tags three to six bind a struct, a `ByteArray`, a `String` and a struct. `Trio` has three intervals and dispatches through a compare chain. The values are built out of declaration order, so a binding that read the wrong tag's payload would hand the arm a misaligned pointer.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export let x as Integer
	export let y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

union Wide
	empty
	text(value String)
	point(at Point)
	bytes(data ByteArray)
	label(value String)
	spot(at Point)
	blob(data ByteArray)
end 'Wide'

union Trio
	first(value String)
	second(at Point)
	third(data ByteArray)
end 'Trio'

function bytesOf(count Integer) returns ByteArray
	var data = ByteArray.create(0)
	data.resize(try count as ElementIndex otherwise panic("out of range"))
	return data
end 'bytesOf'

function weighWide(w Wide) returns Integer
	return match w 'wide'
		empty gives 0
		text(value) gives value.byteLength() as Integer
		point(at) gives try at.x + at.y otherwise panic("out of range")
		bytes(data) gives data.count() as Integer
		label(value) gives value.byteLength() as Integer + 100
		spot(at) gives try at.x * at.y otherwise panic("out of range")
		blob(data) gives data.count() as Integer + 200
	end 'wide'
end 'weighWide'

function weighTrio(t Trio) returns Integer
	return match t 'trio'
		first(value) gives value.byteLength() as Integer
		second(at) gives try at.x * 10 + at.y otherwise panic("out of range")
		third(data) gives data.count() as Integer
	end 'trio'
end 'weighTrio'

function main() returns ExitCode
	let spot = Wide.spot(Point.create(7, y: 8))
	let blob = Wide.blob(bytesOf(11))
	let text = Wide.text("ab{1}")
	let empty = Wide.empty
	let label = Wide.label("hello{2}")
	let point = Wide.point(Point.create(4, y: 5))
	let bytes = Wide.bytes(bytesOf(6))
	print("{weighWide(spot)} {weighWide(blob)} {weighWide(text)} {weighWide(empty)} {weighWide(label)} {weighWide(point)} {weighWide(bytes)}\n")
	let third = Trio.third(bytesOf(4))
	let first = Trio.first("xy{3}")
	let second = Trio.second(Point.create(2, y: 3))
	print("{weighTrio(third)} {weighTrio(first)} {weighTrio(second)}\n")
	return 0
end 'main'
```
```stdout
56 211 3 0 106 9 6
4 3 23
```
```exitcode
0
```

<!-- test: a-default-throws-over-a-word-union-still-tests-its-last-listed-case -->
A `default throws` leaves the miss reachable, so the match keeps the test of its last listed case: `third`, which no arm names, reaches the default and throws instead of running `second`'s arm on its payload.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export let x as Integer
	export let y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

union Trio
	first(value String)
	second(at Point)
	third(data ByteArray)
end 'Trio'

enum Unmatched
	unhandled
end 'Unmatched'

function weigh(t Trio) returns Integer throws Unmatched
	return match t 'trio'
		first(value) gives value.byteLength() as Integer
		second(at) gives try at.x * 10 + at.y otherwise panic("out of range")
		default throws Unmatched.unhandled
	end 'trio'
end 'weigh'

function main() returns ExitCode
	let a = try weigh(Trio.first("xy{3}")) otherwise -1
	let b = try weigh(Trio.second(Point.create(2, y: 3))) otherwise -1
	let c = try weigh(Trio.third(ByteArray.create(0))) otherwise -1
	print("{a} {b} {c}\n")
	return 0
end 'main'
```
```stdout
3 23 -1
```
```exitcode
0
```

<!-- test: an-exhaustive-plain-enum-match-names-every-case-once -->
The twin of the word-union chain over a plain `enum`: the last case's arm is reached without a test of its own, and each of the three values still reaches its own arm.
```maxon
enum Level
	low
	mid
	high
end 'Level'

function rank(level Level) returns ExitCode
	return match level 'level'
		low gives 1
		mid gives 2
		high gives 3
	end 'level'
end 'rank'

function main() returns ExitCode
	print("{rank(Level.high)} {rank(Level.low)} {rank(Level.mid)}\n")
	return 0
end 'main'
```
```stdout
3 1 2
```
```exitcode
0
```

<!-- test: payload-free-cases-past-the-seventh-key-are-built-and-matched-without-an-allocation -->
`Wide` has seven cases that carry a payload and four that carry none, declared among them. Building the four payload-free cases through a call and matching them allocates nothing: a case that carries nothing has nothing to build, so the four calls stand between two readings of the allocation count and the count does not move. A case built anew at each call would count one allocation per call.
```maxon
typealias Weight = int(0 to 1000)

type Point
	export let x as Weight
	export let label as String

	static function create(x Weight, label String) returns Self
		return Self{x: x, label: label.clone()}
	end 'create'
end 'Point'

union Wide
	idle
	text(value String)
	point(at Point)
	bytes(data ByteArray)
	done
	label(value String)
	spot(at Point)
	blob(data ByteArray)
	failed
	other(at Point)
	skipped
end 'Wide'

function pick(n Weight) returns Wide
	return match n 'innerPick'
		0 gives Wide.idle
		1 gives Wide.done
		2 gives Wide.failed
		default gives Wide.skipped
	end 'innerPick'
end 'pick'

function weigh(w Wide) returns Weight
	return match w 'wide'
		idle gives 1
		done gives 20
		failed gives 30
		skipped gives 40
		text(value) gives try value.byteLength() as Weight + 100 otherwise panic("out of range")
		point(at) gives at.x
		bytes(data) gives try data.count() as Weight + 200 otherwise panic("out of range")
		label(value) gives try value.byteLength() as Weight + 300 otherwise panic("out of range")
		spot(at) gives try at.x * 2 otherwise panic("out of range")
		blob(data) gives try data.count() as Weight + 400 otherwise panic("out of range")
		other(at) gives try at.x + 500 otherwise panic("out of range")
	end 'wide'
end 'weigh'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let total = weigh(pick(2)) + weigh(pick(0)) + weigh(pick(3)) + weigh(pick(1))
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if allocs != 0 'built'
		return 99
	end 'built'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
91
```

<!-- test: every-case-of-a-wide-union-binds-its-own-payload -->
The values are built out of declaration order, so a binding that read the wrong key's payload, or a payload-free case that read as a payload one, would hand the arm a misaligned pointer or the wrong weight. Each of the eleven cases is matched, and `failuresOfEveryCase` counts the ones that answered wrongly. Every payload it builds is freed when it returns: the frees counted across the call equal the allocations.
```maxon
typealias Weight = int(0 to 1000)

type Point
	export let x as Weight
	export let label as String

	static function create(x Weight, label String) returns Self
		return Self{x: x, label: label.clone()}
	end 'create'
end 'Point'

union Wide
	idle
	text(value String)
	point(at Point)
	bytes(data ByteArray)
	done
	label(value String)
	spot(at Point)
	blob(data ByteArray)
	failed
	other(at Point)
	skipped
end 'Wide'

function weigh(w Wide) returns Weight
	return match w 'wide'
		idle gives 1
		done gives 20
		failed gives 30
		skipped gives 40
		text(value) gives try value.byteLength() as Weight + 100 otherwise panic("out of range")
		point(at) gives at.x
		bytes(data) gives try data.count() as Weight + 200 otherwise panic("out of range")
		label(value) gives try value.byteLength() as Weight + 300 otherwise panic("out of range")
		spot(at) gives try at.x * 2 otherwise panic("out of range")
		blob(data) gives try data.count() as Weight + 400 otherwise panic("out of range")
		other(at) gives try at.x + 500 otherwise panic("out of range")
	end 'wide'
end 'weigh'

function expect(actual Weight, wanted Weight, failures ExitCode) returns ExitCode
	return failures if actual == wanted else (try failures + 1 otherwise panic("out of range"))
end 'expect'

function failuresOfEveryCase() returns ExitCode
	let spot = Wide.spot(Point.create(7, label: "p"))
	let blob = Wide.blob(ByteArray.create(11))
	let failed = Wide.failed
	let text = Wide.text("ab")
	let idle = Wide.idle
	let label = Wide.label("hello")
	let skipped = Wide.skipped
	let point = Wide.point(Point.create(4, label: "p"))
	let bytes = Wide.bytes(ByteArray.create(6))
	let done = Wide.done
	let other = Wide.other(Point.create(2, label: "p"))
	var failures = 0 as ExitCode
	failures = expect(weigh(spot), wanted: 14, failures: failures)
	failures = expect(weigh(blob), wanted: 411, failures: failures)
	failures = expect(weigh(failed), wanted: 30, failures: failures)
	failures = expect(weigh(text), wanted: 102, failures: failures)
	failures = expect(weigh(idle), wanted: 1, failures: failures)
	failures = expect(weigh(label), wanted: 305, failures: failures)
	failures = expect(weigh(skipped), wanted: 40, failures: failures)
	failures = expect(weigh(point), wanted: 4, failures: failures)
	failures = expect(weigh(bytes), wanted: 206, failures: failures)
	failures = expect(weigh(done), wanted: 20, failures: failures)
	failures = expect(weigh(other), wanted: 502, failures: failures)
	return failures
end 'failuresOfEveryCase'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let failures = failuresOfEveryCase()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if allocs == 0 or frees != allocs 'released'
		return 99
	end 'released'
	return failures
end 'main'
```
```exitcode
0
```

<!-- test: ordinal-and-name-read-every-case-of-a-union-with-payload-free-keys -->
`Mixed` declares its eight payload-free cases around its two payload cases, some of them past the seventh case. `.ordinal` and `.name` answer the declaration position and the declared name for every case, whatever cases are declared around it.
```maxon
typealias Weight = int(0 to 1000)

type Point
	export let x as Weight
	export let label as String

	static function create(x Weight, label String) returns Self
		return Self{x: x, label: label.clone()}
	end 'create'
end 'Point'

union Mixed
	first
	second
	held(value String)
	third
	fourth
	fifth
	sixth
	kept(at Point)
	seventh
	eighth
end 'Mixed'

function show(m Mixed)
	print("{m.ordinal} {m.name}\n")
end 'show'

function main() returns ExitCode
	show(Mixed.eighth)
	show(Mixed.kept(Point.create(1, label: "p")))
	show(Mixed.first)
	show(Mixed.sixth)
	show(Mixed.third)
	show(Mixed.held("x"))
	show(Mixed.seventh)
	show(Mixed.second)
	show(Mixed.fifth)
	show(Mixed.fourth)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 eighth
7 kept
0 first
6 sixth
3 third
2 held
8 seventh
1 second
5 fifth
4 fourth
```

<!-- test: a-wide-union-var-is-reassigned -->
A `var` moves between payload cases, payload-free cases, and back, each assignment releasing what the old value held. It ends on `done`, which holds nothing, so while `w` is still in scope every allocation its values made has been freed: the frees counted since before its first value equal the allocations.
```maxon
typealias Weight = int(0 to 1000)

type Point
	export let x as Weight
	export let label as String

	static function create(x Weight, label String) returns Self
		return Self{x: x, label: label.clone()}
	end 'create'
end 'Point'

union Wide
	idle
	text(value String)
	point(at Point)
	bytes(data ByteArray)
	done
	label(value String)
	spot(at Point)
	blob(data ByteArray)
	failed
	other(at Point)
	skipped
end 'Wide'

function weigh(w Wide) returns Weight
	return match w 'wide'
		idle or
		done or
		failed or
		skipped gives 1
		text(value) gives try value.byteLength() as Weight otherwise panic("out of range")
		label(value) gives try value.byteLength() as Weight otherwise panic("out of range")
		point(at) gives at.x
		spot(at) gives at.x
		other(at) gives at.x
		bytes(data) gives try data.count() as Weight otherwise panic("out of range")
		blob(data) gives try data.count() as Weight otherwise panic("out of range")
	end 'wide'
end 'weigh'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	var w = Wide.text("one")
	w = Wide.point(Point.create(2, label: "p"))
	w = Wide.idle
	w = Wide.bytes(ByteArray.create(5))
	w = Wide.skipped
	w = Wide.failed
	w = Wide.bytes(ByteArray.create(5))
	w = Wide.bytes(ByteArray.create(9))
	let grown = weigh(w)
	w = Wide.done
	let last = weigh(w)
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if allocs == 0 or frees != allocs 'released'
		return 99
	end 'released'
	return try (grown + last) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: or-arms-and-default-over-the-payload-free-cases-of-a-wide-union -->
An `or` arm that names payload-free cases, before and past the seventh, matches each of them, and a `default throws` keeps the test of the last case it lists: `skipped` and `text` reach the default, `done` and `failed` their arms.
```maxon
typealias Weight = int(-1 to 100000)

union Wide
	idle
	text(value String)
	done
	label(value String)
	failed
	other(value String)
	skipped
	eight
	nine
	ten
	eleven
end 'Wide'

enum Unmatched
	unhandled
end 'Unmatched'

function bucket(w Wide) returns Weight
	return match w 'innerBucket'
		idle or
		done or
		failed gives 1
		skipped or
		eight or
		nine gives 2
		ten or
		eleven gives 3
		text or
		label or
		other gives 4
	end 'innerBucket'
end 'bucket'

function partial(w Wide) returns Weight throws Unmatched
	return match w 'innerPartial'
		done gives 20
		failed gives 30
		default throws Unmatched.unhandled
	end 'innerPartial'
end 'partial'

function main() returns ExitCode
	let a = bucket(Wide.eleven) * 1000 + bucket(Wide.idle) * 100 + bucket(Wide.label("x")) * 10 + bucket(Wide.nine)
	print("{a}\n")
	let b = try partial(Wide.done) otherwise -1
	let c = try partial(Wide.failed) otherwise -1
	let d = try partial(Wide.skipped) otherwise -1
	let e = try partial(Wide.text("t")) otherwise -1
	print("{b} {c} {d} {e}\n")
	return 0
end 'main'
```
```stdout
3142
20 30 -1 -1
```
```exitcode
0
```

<!-- test: from-name-builds-the-payload-free-cases-of-a-wide-union -->
`fromName` builds a payload-free case, before or past the seventh, and refuses the name of a payload case and a name no case has. Neither the cases it builds nor its refusals allocate: the nine lookups stand between two readings of the allocation count and the count does not move.
```maxon
union Wide
	idle
	text(value String)
	done
	label(value String)
	failed
	other(value String)
	skipped
	eight
	nine
	ten
end 'Wide'

function code(w Wide) returns ExitCode
	return match w 'innerCode'
		idle gives 1
		done gives 2
		failed gives 3
		skipped gives 4
		eight gives 5
		nine gives 6
		ten gives 7
		text or
		label or
		other gives 99
	end 'innerCode'
end 'code'

function lookup(name String) returns ExitCode
	let made = try Wide.fromName(name) otherwise return 0
	return code(made)
end 'lookup'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let sum = lookup("idle") + lookup("done") + lookup("failed") + lookup("skipped") + lookup("eight") + lookup("nine") + lookup("ten") + lookup("text") + lookup("nothing")
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if allocs != 0 'built'
		return 99
	end 'built'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
28
```

<!-- test: a-wide-union-in-an-array-is-cloned-and-dropped -->
Payload cases and payload-free cases, before and past the seventh, sit in one array, which is walked, then a payload case and a payload-free case are cloned. The clone of a payload case owns a copy of its payload, so the clone allocates; the clone of a payload-free case is the same value and allocates nothing.
```maxon
typealias Weight = int(0 to 1000)

type Point
	export let x as Weight
	export let label as String

	static function create(x Weight, label String) returns Self
		return Self{x: x, label: label.clone()}
	end 'create'
end 'Point'

union Wide
	idle
	text(value String)
	point(at Point)
	done
	label(value String)
	failed
	other(at Point)
	skipped
	eight
	nine
end 'Wide'

typealias WideArray = Array with Wide

function weigh(w Wide) returns Weight
	return match w 'wide'
		idle or
		done or
		failed or
		skipped or
		eight or
		nine gives 1
		text(value) gives try value.byteLength() as Weight otherwise panic("out of range")
		label(value) gives try value.byteLength() as Weight otherwise panic("out of range")
		point(at) gives at.x
		other(at) gives at.x
	end 'wide'
end 'weigh'

function main() returns ExitCode
	var all = WideArray.create(0)
	all.push(Wide.nine)
	all.push(Wide.point(Point.create(7, label: "p")))
	all.push(Wide.idle)
	all.push(Wide.label("four"))
	all.push(Wide.skipped)
	all.push(Wide.other(Point.create(30, label: "p")))
	var total = 0 as Weight
	for w in all 'eachWide'
		total = try total + weigh(w) otherwise panic("out of range")
	end 'eachWide'
	let payload = Wide.point(Point.create(11, label: "p"))
	let allocsBeforeCopy = HeapStats.threadAllocations()
	let copy = payload.clone()
	let copyAllocs = try HeapStats.threadAllocations() - allocsBeforeCopy otherwise panic("a counter falls")
	let bare = Wide.eight
	let allocsBeforeAgain = HeapStats.threadAllocations()
	let again = bare.clone()
	let againAllocs = try HeapStats.threadAllocations() - allocsBeforeAgain otherwise panic("a counter falls")
	if copyAllocs == 0 'copiesItsPayload'
		return 98
	end 'copiesItsPayload'
	if againAllocs != 0 'carriesNothing'
		return 99
	end 'carriesNothing'
	return try (total + weigh(copy) + weigh(again)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
56
```

<!-- test: a-wide-union-with-payload-free-cases-is-shared-with-a-service -->
Payload-free cases, before and past the seventh, and payload cases travel to a service: a payload-free case owns nothing and is shared as it is, and a payload case is shared and then read by both sides.
```maxon
typealias Weight = int(0 to 1000)

type Point
	export let x as Weight
	export let label as String

	static function create(x Weight, label String) returns Self
		return Self{x: x, label: label.clone()}
	end 'create'
end 'Point'

union Wide
	idle
	spot(at Point)
	done
	text(value String)
	failed
	skipped
	eight
	nine
	ten
end 'Wide'

service Store has stopPolicy Drain
	var seen = 0 as Weight

	static function create() returns Self
		return Self{}
	end 'create'

	export function keep(mutates self, w frozen with Wide) returns Weight
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return match w 'wide'
			spot(at) gives try at.x + at.label.byteLength() as Weight otherwise panic("out of range")
			text(value) gives try value.byteLength() as Weight otherwise panic("out of range")
			idle or
			done or
			failed or
			skipped or
			eight or
			nine or
			ten gives 1
		end 'wide'
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let spotted = Wide.spot(Point.create(5, label: "ab{1}"))
	let texted = Wide.text("xyz{2}")
	var last = Wide.idle
	last = Wide.ten
	var first = Wide.eight
	first = Wide.idle
	var broken = Wide.nine
	broken = Wide.failed
	let a = try await h.keep(freeze(last)) otherwise 0
	let b = try await h.keep(freeze(spotted)) otherwise 0
	let c = try await h.keep(freeze(first)) otherwise 0
	let d = try await h.keep(freeze(texted)) otherwise 0
	let e = try await h.keep(freeze(broken)) otherwise 0
	print("{a} {b} {c} {d} {e}\n")
	h.stop()
	return 0
end 'main'
```
```stdout
1 8 1 4 1
```
```exitcode
0
```

<!-- test: tagged-words-in-an-array-a-list-and-a-map-are-copied-moved-and-dropped -->
A union whose cases carry a record, an array or nothing is pushed past an array's growth, set, removed, inserted, popped, cleared and exchanged, fills a fixed array, and is held by a list and a map that are copied and removed from. Every payload is freed once.
```maxon
typealias Mass = int(0 to 1000)

type Body
	export var mass as Mass
	export var name as String

	static function create(mass Mass, name String) returns Self
		return Self{mass: mass, name: name.clone()}
	end 'create'
end 'Body'

typealias Masses = Array with Mass

union Piece
	gap
	solid(body Body)
	row(masses Masses)
	wall
end 'Piece'

typealias Pieces = Array with Piece

typealias PieceRow = FixedArray with Piece

typealias PieceList = List with Piece

typealias PieceMap = Map with (Mass, Piece)

function text(p Piece) returns String
	return match p 'piece'
		gap gives "gap"
		solid(b) gives "{b.name}{b.mass}"
		row(m) gives "row{m.count()}"
		wall gives "wall"
	end 'piece'
end 'text'

function made(i Mass) returns Piece
	return match i mod 4 'kind'
		0 gives Piece.gap
		1 gives Piece.solid(Body.create(i, name: "body {i} "))
		2 gives Piece.row([i, i])
		default gives Piece.wall
	end 'kind'
end 'made'

function all(pieces Pieces) returns String
	var out = ""
	for p in pieces 'each'
		out = "{out}{text(p)};"
	end 'each'
	return out
end 'all'

function main() returns ExitCode
	var pieces = Pieces.create(0)
	for i in 0 upto 40 'grow'
		pieces.push(made(i as Mass))
	end 'grow'
	var copy = pieces.clone()
	try pieces.set(1, value: Piece.wall) otherwise panic("set")
	try pieces.set(0, value: made(5)) otherwise panic("set")
	let gone = try pieces.remove(2) otherwise panic("remove")
	pieces.insert(0, value: made(6))
	let last = pieces.pop()
	print("{text(gone)} {text(last)} {pieces.count()}\n")
	while pieces.count() > 6 'shrink'
		_ = pieces.pop()
	end 'shrink'
	print("{all(pieces)}\n")
	copy.append(pieces)
	let old = try exchange(copy.get(1), value: Piece.gap) otherwise panic("get")
	print("{text(old)} {text(try copy.get(1) otherwise panic("get"))} {copy.count()}\n")
	copy.clear()
	copy.push(made(1))
	print("{all(copy)}\n")
	let filled = PieceRow.create(3, value: made(9))
	for p in filled 'filled'
		print("{text(p)};")
	end 'filled'
	print("\n")
	var list = PieceList from [made(1), made(2), made(3)]
	list.append(made(4))
	list.append(made(13))
	let second = list.clone()
	print("{list.count()} {text(try second.get(1) otherwise panic("get"))} {text(try second.get(4) otherwise panic("get"))}\n")
	var map = PieceMap.create()
	for i in 0 upto 30 'insert'
		try map.insert(i as Mass, value: made(i as Mass)) otherwise panic("full")
	end 'insert'
	map.upsert(1, value: made(2))
	map.upsert(2, value: made(21))
	for i in 5 upto 25 'removes'
		_ = map.remove(i as Mass)
	end 'removes'
	let mapped = map.clone()
	print("{map.count()} {text(try mapped.get(1) otherwise panic("get"))} {text(try mapped.get(2) otherwise panic("get"))} {text(try mapped.get(29) otherwise panic("get"))}\n")
	return 0
end 'main'
```
```stdout
row2 wall 39
row2;body 5 5;wall;wall;gap;body 5 5;
body 1 1 gap 46
body 1 1;
body 9 9;body 9 9;body 9 9;
5 row2 body 13 13
10 row2 body 21 21 body 29 29
```
```exitcode
0
```

<!-- test: tagged-words-in-a-field-a-closure-a-frozen-record-and-an-interface-value -->
A union whose payloads are a record, an array, a closure, an interface value and a map is a field that is replaced, passed `mutates` and exchanged, is captured by a closure, is boxed as an interface value and is frozen in a record. Its empty case takes each place too.
```maxon
typealias Mass = int(0 to 1000)

typealias Weigh = function() returns Mass

typealias Tell = function() returns String

interface Named extends Copyable
	function label() returns String
end 'Named'

type Body implements Named
	export var mass as Mass
	export var name as String

	static function create(mass Mass, name String) returns Self
		return Self{mass: mass, name: name.clone()}
	end 'create'

	function label() returns String
		return "{self.name}{self.mass}"
	end 'label'
end 'Body'

typealias Masses = Array with Mass

typealias MassMap = Map with (Mass, String)

union Load implements Named
	empty
	body(b Body)
	masses(m Masses)
	weigh(f Weigh)
	named(n Named)
	table(t MassMap)

	function label() returns String
		return match self 'load'
			empty gives "empty"
			body(b) gives b.label()
			masses(m) gives "masses {m.count()}"
			weigh(f) gives "weighs {f()}"
			named(n) gives "named {n.label()}"
			table(t) gives "table {t.count()}"
		end 'load'
	end 'label'
end 'Load'

type Truck
	export var name as String
	export var load as Load
	export var spare as Load

	static function create(name String, consumes load Load) returns Self
		return Self{name: name.clone(), load: load, spare: Load.empty}
	end 'create'
end 'Truck'

function make(i Mass) returns Load
	return match i 'kind'
		0 gives Load.empty
		1 gives Load.body(Body.create(i, name: "body"))
		2 gives Load.masses([i, i])
		3 gives Load.weigh(function() gives i)
		4 gives Load.named(Body.create(i, name: "inner"))
		default gives Load.table([i: "t"])
	end 'kind'
end 'make'

function described(n Named) returns String
	return n.label()
end 'described'

function captured(consumes load Load) returns Tell
	return function() gives load.label()
end 'captured'

function replaced(mutates load Load, i Mass)
	load = make(i)
end 'replaced'

function main() returns ExitCode
	for i in 0 upto 6 'fields'
		var truck = Truck.create("t", load: make(i as Mass))
		truck.spare = truck.load.clone()
		truck.load = make((5 - i) as Mass)
		replaced(truck.load, i: i as Mass)
		let taken = exchange(truck.spare, value: make((5 - i) as Mass))
		let copy = truck.clone()
		print("{taken.label()},{copy.load.label()},{copy.spare.label()};")
	end 'fields'
	print("\n")
	for i in 0 upto 6 'boxes'
		let boxed = make(i as Mass) as Named
		let tell = captured(make(i as Mass))
		print("{described(make(i as Mass))},{boxed.label()},{tell()};")
	end 'boxes'
	print("\n")
	for i in 0 upto 6 'frozen'
		let ice = freeze(Truck.create("f", load: make(i as Mass)))
		let again = ice.clone()
		print("{again.load.label()};")
	end 'frozen'
	print("\n")
	return 0
end 'main'
```
```stdout
empty,empty,table 1;body1,body1,named inner4;masses 2,masses 2,weighs 3;weighs 3,weighs 3,masses 2;named inner4,named inner4,body1;table 1,table 1,empty;
empty,empty,empty;body1,body1,body1;masses 2,masses 2,masses 2;weighs 3,weighs 3,weighs 3;named inner4,named inner4,named inner4;table 1,table 1,table 1;
empty;body1;masses 2;weighs 3;named inner4;table 1;
```
```exitcode
0
```

<!-- test: a-tagged-error-is-caught-rethrown-kept-dropped-and-awaited -->
An error union whose cases carry nothing or one box is thrown as its word, so each case is caught, passed on, copied into an array and dropped unread, from a call and from an `async` call, and its payload is freed once.
```maxon
typealias Code = int(0 to 1000)

type Detail
	export var code as Code
	export var text as String

	static function create(code Code, text String) returns Self
		return Self{code: code, text: text.clone()}
	end 'create'
end 'Detail'

typealias Codes = Array with Code

union Fault implements Error
	closed
	broken(detail Detail)
	several(codes Codes)
	lost
end 'Fault'

typealias Faults = Array with Fault

function risky(n Code) returns Code throws Fault
	if n == 0 then throw Fault.closed
	if n == 1 then throw Fault.broken(Detail.create(n, text: "detail {n}"))
	if n == 2 then throw Fault.several([n, n, n])
	if n == 3 then throw Fault.lost
	return n
end 'risky'

function relay(n Code) returns Code throws Fault
	let held = Detail.create(n, text: "held {n}")
	let got = try risky(n)
	return try got + held.code otherwise 0
end 'relay'

function rethrown(n Code) returns Code throws Fault
	return try relay(n) otherwise (e) 'again'
		throw e
	end 'again'
end 'rethrown'

function counted(mutates calls Code, n Code) throws Fault
	calls = try calls + 1 otherwise 0
	if n < 4 then throw try faultOf(n) otherwise Fault.lost
end 'counted'

function faultOf(n Code) returns Fault throws Fault
	let got = try risky(n) otherwise (e) 'fault'
		return e
	end 'fault'
	throw Fault.several([got])
end 'faultOf'

function text(f Fault) returns String
	return match f 'fault'
		closed gives "closed"
		broken(d) gives "{d.text}/{d.code}"
		several(c) gives "several {c.count()}"
		lost gives "lost"
	end 'fault'
end 'text'

function main() returns ExitCode
	for i in 0 upto 6 'caught'
		let got = try rethrown(i as Code) otherwise (e) 'handler'
			print("{text(e)};")
			continue 'caught'
		end 'handler'
		print("{got};")
	end 'caught'
	print("\n")
	var calls = 0 as Code
	for i in 0 upto 5 'unread'
		let got = try relay(i as Code) otherwise 7
		try counted(calls, n: i as Code) otherwise ignore
		print("{got};")
	end 'unread'
	print("\n")
	var kept = Faults.create(0)
	for i in 0 upto 5 'kept'
		try counted(calls, n: i as Code) otherwise (e) 'keep'
			kept.push(e.clone())
			continue 'kept'
		end 'keep'
	end 'kept'
	print("{calls} ")
	for k in kept 'each'
		print("{text(k)};")
	end 'each'
	print("\n")
	for i in 0 upto 5 'awaited'
		let promise = async rethrown(i as Code)
		let got = try await promise otherwise (e) 'handler'
			print("{text(e)};")
			continue 'awaited'
		end 'handler'
		print("{got};")
	end 'awaited'
	print("\n")
	for i in 0 upto 5 'ignored'
		let got = try await async relay(i as Code) otherwise 9
		print("{got};")
	end 'ignored'
	print("\n")
	return 0
end 'main'
```
```stdout
closed;detail 1/1;several 3;lost;8;10;
7;7;7;7;8;
10 closed;detail 1/1;several 3;lost;
closed;detail 1/1;several 3;lost;8;
9;9;9;9;8;
```
```exitcode
0
```

<!-- test: a-union-of-one-seven-and-eight-cases-and-of-a-generic-instance -->
A union of one case that carries a payload and one of seven are held as a word, and one of eight, more than a word has keys, in a box; an instance whose payload is a number is held in a box, and one whose payload is a record is a word. Each behaves alike, `ordinal` counts from 0, and an empty case allocates nothing.
```maxon
typealias Mass = int(0 to 1000)

typealias Masses = Array with Mass

type Body
	export var mass as Mass

	static function create(mass Mass) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

union Only
	one(m Masses)
end 'Only'

union Seven
	a(m Masses)
	b(m Masses)
	c
	d(b Body)
	e(m Masses)
	f(m Masses)
	g(m Masses)
end 'Seven'

union Eight
	a(m Masses)
	b(m Masses)
	c
	d(b Body)
	e(m Masses)
	f(m Masses)
	g(m Masses)
	h(m Masses)
end 'Eight'

union Tree uses T
	leaf(value T)
	branch(left Branch with T)
	bare
	many(items Array with T)
end 'Tree'

type Branch uses T
	export var items as Array with T

	static function create(consumes items Array with T) returns Self
		return Self{items: items}
	end 'create'
end 'Branch'

typealias MassBranch = Branch with Mass

typealias BodyTree = Tree with Body

typealias MassTree = Tree with Mass

type Pair
	export var first as Seven
	export var second as Seven

	static function create(consumes first Seven, consumes second Seven) returns Self
		return Self{first: first, second: second}
	end 'create'
end 'Pair'

let KEPT = Seven.d(Body.create(9))

let PAIR = Pair.create(Seven.b([1, 2]), second: Seven.c)

let ROW = [Seven.c, Seven.d(Body.create(7))]

function weight(s Seven) returns Count
	return match s 'seven'
		d(b) gives b.mass as Count
		b(m) gives m.count()
		a or
		c or
		e or
		f or
		g gives 0
	end 'seven'
end 'weight'

function sevenText(s Seven) returns String
	return match s 'seven'
		a(m) gives "a{m.count()}"
		b(m) gives "b{m.count()}"
		c gives "c"
		d(b) gives "d{b.mass}"
		e(m) gives "e{m.count()}"
		f(m) gives "f{m.count()}"
		g(m) gives "g{m.count()}"
	end 'seven'
end 'sevenText'

function eightText(s Eight) returns String
	return match s 'eight'
		a(m) gives "a{m.count()}"
		b(m) gives "b{m.count()}"
		c gives "c"
		d(b) gives "d{b.mass}"
		e(m) gives "e{m.count()}"
		f(m) gives "f{m.count()}"
		g(m) gives "g{m.count()}"
		h(m) gives "h{m.count()}"
	end 'eight'
end 'eightText'

function seven(i Mass) returns Seven
	return match i 'i'
		0 gives Seven.a([1])
		1 gives Seven.b([1])
		2 gives Seven.c
		3 gives Seven.d(Body.create(4))
		4 gives Seven.e([1, 2])
		5 gives Seven.f([1, 2, 3])
		default gives Seven.g([1])
	end 'i'
end 'seven'

function eight(i Mass) returns Eight
	return match i 'i'
		0 gives Eight.a([1])
		1 gives Eight.b([1])
		2 gives Eight.c
		3 gives Eight.d(Body.create(4))
		4 gives Eight.e([1, 2])
		5 gives Eight.f([1, 2, 3])
		6 gives Eight.g([1])
		default gives Eight.h([1, 2])
	end 'i'
end 'eight'

function bodies(t BodyTree) returns String
	return match t 'tree'
		leaf(v) gives "leaf {v.mass}"
		branch(b) gives "branch {b.items.count()}"
		bare gives "bare"
		many(m) gives "many {m.count()}"
	end 'tree'
end 'bodies'

function massesOf(t MassTree) returns String
	return match t 'tree'
		leaf(v) gives "leaf {v}"
		branch(b) gives "branch {b.items.count()}"
		bare gives "bare"
		many(m) gives "many {m.count()}"
	end 'tree'
end 'massesOf'

function main() returns ExitCode
	let before = HeapStats.threadAllocations()
	let bare = Seven.c
	let read = weight(KEPT) == 9 and weight(PAIR.first) == 2 and weight(PAIR.second) == 0 and weight(try ROW.get(1) otherwise KEPT) == 7
	let none = try HeapStats.threadAllocations() - before otherwise 9
	let only = Only.one([5, 6])
	let copied = only.clone()
	match consumes only 'only'
		one(m) then print("{m.count()}")
	end 'only'
	match copied 'copied'
		one(m) then print(" {m.count()} {copied.ordinal} {copied.name} {none} {read} {bare.ordinal}\n")
	end 'copied'
	for i in 0 upto 7 'sevens'
		let s = seven(i as Mass)
		let c = s.clone()
		print("{sevenText(s)}{sevenText(c)} {s.ordinal} {c.name};")
	end 'sevens'
	print("\n")
	for i in 0 upto 8 'eights'
		let s = eight(i as Mass)
		let c = s.clone()
		print("{eightText(s)}{eightText(c)} {s.ordinal} {c.name};")
	end 'eights'
	print("\n")
	let trees = [BodyTree.leaf(Body.create(3)), BodyTree.branch(Branch.create([Body.create(1)])), BodyTree.bare, BodyTree.many([Body.create(1), Body.create(2)])]
	for t in trees 'trees'
		let kept = t.clone()
		print("{bodies(kept)};")
	end 'trees'
	let small = [MassTree.leaf(3), MassTree.branch(MassBranch.create([1])), MassTree.bare, MassTree.many(Masses from [1, 2])]
	for t in small 'small'
		let kept = t.clone()
		print("{massesOf(kept)};")
	end 'small'
	print("\n")
	return 0
end 'main'
```
```stdout
2 2 0 one 0 true 2
a1a1 0 a;b1b1 1 b;cc 2 c;d4d4 3 d;e2e2 4 e;f3f3 5 f;g1g1 6 g;
a1a1 0 a;b1b1 1 b;cc 2 c;d4d4 3 d;e2e2 4 e;f3f3 5 f;g1g1 6 g;h2h2 7 h;
leaf 3;branch 1;bare;many 2;leaf 3;branch 1;bare;many 2;
```
```exitcode
0
```

<!-- test: a-tagged-constant-is-read-alone-and-inside-a-record-an-array-and-a-tuple -->
A constant that is a case with a payload or without one is read, copied and matched alone, as a field, an element and a raw value, and a change of the copy leaves the constant as it was.
```maxon
typealias Mass = int(0 to 1000)

typealias Masses = Array with Mass

type Body
	export var mass as Mass
	export var name as String

	static function create(mass Mass, consumes name String) returns Self
		return Self{mass: mass, name: name}
	end 'create'
end 'Body'

type Spot
	export var x as Mass
	export var y as Mass

	static function create(x Mass, y Mass) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Spot'

union Load
	empty
	body(b Body)
	masses(m Masses)
	spot(s Spot)
	lost
end 'Load'

typealias LoadRow = FixedArray with Load

type Truck
	export var name as String
	export var load as Load
	export var spare as Load
	static let parked = Truck{name: "parked", load: Load.masses([1, 2, 3]), spare: Load.lost}

	static function create(consumes name String, consumes load Load) returns Self
		return Self{name: name, load: load, spare: Load.empty}
	end 'create'
end 'Truck'

let BODY = Load.body(Body.create(4, name: "constant"))

let MADE = Load.body(Body.create(5, name: "made"))

let EMPTY = Load.lost

let LIGHT = Load.body(Body.create(1, name: "light"))

let ROW = Load.masses([7, 8])

let FILLED = LoadRow.create(2, value: Load.spot(Spot.create(1, y: 2)))

let LOADS = [Load.spot(Spot.create(3, y: 4)), Load.empty, Load.body(Body.create(1, name: "one")), Load.masses([1, 2]), Load.lost]

let TRUCK = Truck.create("t", load: Load.body(Body.create(9, name: "nine")))

let NESTED = [[Load.lost], [Load.masses([3]), Load.empty]]

let PAIR = (Load.empty, Load.body(Body.create(2, name: "two")))

union Plan
	light(n Mass) = LIGHT
	heavy = ROW
end 'Plan'

union Rest
	light(n Mass) = LIGHT
	none = EMPTY
end 'Rest'

function text(load Load) returns String
	return match load 'load'
		empty gives "empty"
		body(b) gives "{b.name} {b.mass}"
		masses(m) gives "masses {m.count()}"
		spot(s) gives "spot {s.x} {s.y}"
		lost gives "lost"
	end 'load'
end 'text'

function planned(p Plan) returns String
	return text(p.rawValue)
end 'planned'

function rested(p Rest) returns String
	return text(p.rawValue)
end 'rested'

function changed(consumes load Load) returns Load
	return match consumes load 'load'
		body(b) gives Load.body(Body.create(try b.mass + 1 otherwise 0, name: "{b.name}!"))
		masses(m) gives Load.masses([1])
		spot(s) gives Load.spot(Spot.create(s.y, y: s.x))
		empty gives Load.lost
		lost gives Load.empty
	end 'load'
end 'changed'

function main() returns ExitCode
	let known = "{BODY.ordinal}{EMPTY.ordinal}{ROW.name}"
	print("{known}\n")
	print("{text(BODY)} {text(MADE)} {text(EMPTY)} {text(ROW)} {text(TRUCK.load)} {text(TRUCK.spare)} {text(Truck.parked.load)}\n")
	for l in LOADS 'loads'
		let kept = l.clone()
		print("{text(l)} {text(kept)} {text(changed(kept))};")
	end 'loads'
	print("\n")
	for l in FILLED 'filled'
		print("{text(l)};")
	end 'filled'
	for row in NESTED 'rows'
		for l in row 'loads'
			print("{text(l)};")
		end 'loads'
	end 'rows'
	print("\n")
	let (first, second) = PAIR
	print("{text(first)} {text(second)}\n")
	var own = BODY.clone()
	own = changed(own)
	var truck = TRUCK.clone()
	truck.spare = own.clone()
	truck.load = MADE.clone()
	print("{text(own)} {text(truck.load)} {text(truck.spare)} {text(BODY)}\n")
	print("{planned(Plan.light(2))} {planned(Plan.heavy)} {rested(Rest.light(1))} {rested(Rest.none)}\n")
	return 0
end 'main'
```
```stdout
14masses
constant 4 made 5 lost masses 2 nine 9 empty masses 3
spot 3 4 spot 3 4 spot 4 3;empty empty lost;one 1 one 1 one! 2;masses 2 masses 2 masses 1;lost lost empty;
spot 1 2;spot 1 2;lost;masses 1;empty;
empty two 2
constant! 5 made 5 constant! 5 constant 4
light 1 masses 2 light 1 lost
```
```exitcode
0
```

<!-- test: a-tagged-word-holds-a-handle-a-frozen-value-and-a-promise -->
The payloads are an interface handle of a service, a frozen record and a promise, used and dropped unread, and the union is a tagged word. A send whose one linear argument does not arrive gives it back in the send's error.
```maxon
typealias Mass = int(0 to 1000)

type Token
	var id as Mass

	static function make(id Mass) returns Token
		return Token{id: id}
	end 'make'

	function end(destructs self, by String)
		print("{by}: ended token {self.id}\n")
	end 'end'
end 'Token'

type Body
	export let mass as Mass

	static function create(mass Mass) returns Self
		return Self{mass: mass}
	end 'create'
end 'Body'

interface Counting
	function count() returns Mass
end 'Counting'

service Sink implements Counting has stopPolicy Drain
	var handled as Mass

	static function create() returns Self
		return Self{handled: 0}
	end 'create'

	export function take(mutates self, consumes token Token)
		token.end("sink")
		self.handled = try self.handled + 1 otherwise 0
	end 'take'

	export function count() returns Mass
		return self.handled
	end 'count'
end 'Sink'

union Held
	nothing
	sink(handle Counting.handle)
	ice(body frozen with Body)
	work(promise Promise with Mass)
end 'Held'

function mass(i Mass) returns Mass
	return try i * 2 otherwise 0
end 'mass'

function offered(sink Sink.handle, id Mass)
	try sink.take(Token.make(id)) otherwise (e) 'refused'
		match consumes e 'why'
			serviceStopped(token) then token.end("the sender")
			cancelled(token) then token.end("the sender")
		end 'why'
	end 'refused'
end 'offered'

function told(consumes held Held) returns String
	return match consumes held 'held'
		nothing gives "nothing"
		sink(h) gives "sink {try await h.count() otherwise 9}"
		ice(b) gives "ice {b.mass}"
		work(p) gives "work {await p}"
	end 'held'
end 'told'

function main() returns ExitCode
	let sink = spawn Sink.create()
	let stopped = sink.stopped()
	offered(sink, id: 1)
	print("{told(Held.nothing)} {told(Held.sink(sink.handle.clone()))} {told(Held.ice(freeze(Body.create(4))))} {told(Held.work(async mass(5)))}\n")
	let unread = [Held.nothing, Held.sink(sink.handle.clone()), Held.ice(freeze(Body.create(4)))]
	print("{unread.count()}\n")
	sink.handle.requestStop()
	await stopped
	offered(sink, id: 2)
	sink.stop()
	return 0
end 'main'
```
```stdout
sink: ended token 1
nothing sink 1 ice 4 work 10
3
the sender: ended token 2
```
```exitcode
0
```

<!-- test: a-tagged-word-in-a-tuple-an-option-a-recursive-union-and-a-cancelled-call -->
A union that holds an array of itself is an element of a tuple, the payload of a `Tree`, the result of an `async` call that fails, is cancelled or is dropped, and a variable that a loop assigns and leaves early.
```maxon
typealias Mass = int(0 to 1000)

type Body
	export var mass as Mass
	export var name as String

	static function create(mass Mass, name String) returns Self
		return Self{mass: mass, name: name.clone()}
	end 'create'
end 'Body'

typealias Nodes = Array with Node

union Node
	leaf
	named(b Body)
	kids(n Nodes)
end 'Node'

union Tree
	root(node Node)
	empty
end 'Tree'

typealias NodeRow = FixedArray with Node

union Trouble implements Error
	quiet
	loud(b Body)
	many(n Nodes)
end 'Trouble'

typealias NodePair = (Node, Node)

function depth(n Node) returns Mass
	return match n 'node'
		leaf gives 1
		named(b) gives b.mass
		kids(k) gives sum(k)
	end 'node'
end 'depth'

function sum(nodes Nodes) returns Mass
	var total = 0 as Mass
	for n in nodes 'each'
		total = try total + depth(n) otherwise 0
	end 'each'
	return total
end 'sum'

function make(i Mass) returns Node
	return match i mod 3 'kind'
		0 gives Node.leaf
		1 gives Node.named(Body.create(i, name: "n{i}"))
		default gives Node.kids([Node.leaf, Node.named(Body.create(i, name: "k")), Node.kids([Node.leaf, Node.leaf])])
	end 'kind'
end 'make'

function pair(i Mass) returns NodePair
	return (make(i), make(try i + 1 otherwise 0))
end 'pair'

function tree(i Mass) returns Tree
	if i == 0 then return Tree.empty
	return Tree.root(make(i))
end 'tree'

function slow(i Mass) returns Node throws Trouble
	if i == 3 then throw Trouble.quiet
	if i == 4 then throw Trouble.loud(Body.create(i, name: "loud"))
	if i == 5 then throw Trouble.many([make(4)])
	return make(i)
end 'slow'

function grown(mutates n Node)
	let next = match n 'node'
		named(b) gives Node.named(Body.create(try b.mass + 100 otherwise 0, name: b.name))
		kids(k) gives Node.kids([Node.kids(k.clone()), Node.leaf])
		leaf gives Node.leaf
	end 'node'
	n = next
end 'grown'

function chosen(i Mass, consumes a Node, consumes b Node) returns Node
	return a if i mod 2 == 0 else b
end 'chosen'

function main() returns ExitCode
	for i in 0 upto 4 'pairs'
		let (a, b) = pair(i as Mass)
		let whole = pair(i as Mass)
		let again = whole.clone()
		print("{depth(a)}{depth(b)}{depth(again.0)}{depth(whole.1)};")
	end 'pairs'
	print("\n")
	for i in 0 upto 4 'trees'
		let m = tree(i as Mass)
		let c = m.clone()
		match consumes m 'm'
			root(n) then print("{depth(n)}")
			empty then print("none")
		end 'm'
		match c 'c'
			root(n) then print("/{depth(n)};")
			empty then print("/none;")
		end 'c'
	end 'trees'
	print("\n")
	for i in 0 upto 7 'slow'
		let p = async slow(i as Mass)
		let unread = async slow(i as Mass)
		let got = try await p otherwise (e) 'trouble'
			match consumes e 'e'
				quiet then print("quiet;")
				loud(b) then print("{b.name};")
				many(n) then print("many {sum(n)};")
			end 'e'
			_ = try await unread otherwise Node.leaf
			continue 'slow'
		end 'trouble'
		print("{depth(got)};")
		unread.cancel()
	end 'slow'
	print("\n")
	for i in 0 upto 4 'grown'
		var n = make(i as Mass)
		grown(n)
		print("{depth(n)};")
		let c = chosen(i as Mass, a: n, b: make(1))
		print("{depth(c)};")
	end 'grown'
	print("\n")
	var row = NodeRow.create(4, value: Node.leaf)
	for i in 0 upto 4 'row'
		row.set(i, value: make(i as Mass))
	end 'row'
	var total = 0 as Mass
	for (i, n) in row.enumerated() 'row2'
		if i == 3 then continue 'row2'
		total = try total + depth(n) otherwise 0
	end 'row2'
	print("{total}\n")
	var kept = Nodes.create(0)
	for i in 0 upto 8 'loop'
		var n = make(i as Mass)
		if i mod 2 == 0 then n = make((i + 1) as Mass)
		if i == 5 then continue 'loop'
		if i == 7 then break 'loop'
		kept.push(n)
	end 'loop'
	_ = try kept.swapRemove(0) otherwise panic("swap")
	let part = try kept.slice(1, endIndex: 3) otherwise panic("slice")
	print("{depth(try part.get(0) otherwise panic("get"))} ")
	print("{sum(kept)} {kept.count()}\n")
	return 0
end 'main'
```
```stdout
1111;1515;5151;1414;
none/none;1/1;5/5;1/1;
1;1;5;quiet;loud;many 4;1;
1;1;101;1;6;6;1;1;
7
1 18 5
```
```exitcode
0
```

<!-- test: tagged-words-in-a-parallel-loop-a-slot-map-and-a-set -->
A parallel loop fills an array with words and fails with a tagged error, whose payload its caller reads or drops, and a slot map and a set hold, give back and compare words.
```maxon
typealias Mass = int(0 to 100000)

typealias Masses = Array with Mass

typealias Loads = Array with Load

typealias LoadSlots = SlotMap with Load

typealias LoadSet = Set with Load

type Body
	export var mass as Mass
	export var name as String

	static function create(mass Mass, name String) returns Self
		return Self{mass: mass, name: name.clone()}
	end 'create'
end 'Body'

union Load implements Hashable, Equatable
	empty
	body(b Body)
	masses(m Masses)

	function hash() returns HashValue
		return weight(self).hash()
	end 'hash'

	function equals(other Self) returns bool
		return weight(self) == weight(other)
	end 'equals'
end 'Load'

union Stop implements Error
	quiet
	loud(b Body)
	many(m Masses)
end 'Stop'

function weight(load Load) returns Mass
	return match load 'load'
		empty gives 0
		body(b) gives b.mass
		masses(m) gives try m.count() as Mass otherwise 0
	end 'load'
end 'weight'

function make(i Mass) returns Load
	return match i mod 3 'kind'
		0 gives Load.empty
		1 gives Load.body(Body.create(i, name: "n{i}"))
		default gives Load.masses([i, i])
	end 'kind'
end 'make'

function filled(count Count) returns Mass
	var out = Loads.filled(count, value: Load.empty)
	parallel (i, load) in out.enumerated() 'each'
		load = make(try i as Mass otherwise 0)
	end 'each'
	var total = 0 as Mass
	for load in out 'sum'
		total = try total + weight(load) otherwise 0
	end 'sum'
	return total
end 'filled'

function failing(mutates marks Masses, at Mass) throws Stop
	parallel (i, m) in marks.enumerated() 'marks'
		m = 1
		if i == at as Count 'fails'
			if at == 1 then throw Stop.quiet
			if at == 2 then throw Stop.loud(Body.create(at, name: "loud"))
			throw Stop.many([at, at, at])
		end 'fails'
		if i > 500 then throw Stop.loud(Body.create(try i as Mass otherwise 0, name: "late"))
	end 'marks'
end 'failing'

function main() returns ExitCode
	print("{filled(100)}\n")
	for at in 1 upto 4 'fails'
		var marks = Masses.filled(1000, value: 0)
		try failing(marks, at: at as Mass) otherwise (e) 'failed'
			match e 'stop'
				quiet then print("quiet;")
				loud(b) then print("{b.name}{b.mass};")
				many(m) then print("many {m.count()};")
			end 'stop'
		end 'failed'
		try failing(marks, at: at as Mass) otherwise ignore
	end 'fails'
	print("\n")
	var slots = LoadSlots.create()
	let first = slots.insert(make(1))
	let second = slots.insert(make(2))
	_ = slots.insert(make(3))
	let gone = try slots.remove(first) otherwise panic("remove")
	let again = slots.insert(make(4))
	print("{weight(gone)} {weight(try slots.get(second) otherwise panic("get"))} {weight(try slots.get(again) otherwise panic("get"))}\n")
	var set = LoadSet.create()
	for i in 0 upto 20 'set'
		_ = set.insert(make(i as Mass))
	end 'set'
	print("{set.count()} {set.contains(make(4))} {set.contains(Load.empty)} {make(4).equals(make(4))} {make(4).equals(make(5))}\n")
	return 0
end 'main'
```
```stdout
1683
quiet;loud2;many 3;
1 2 4
9 true true true false
```
```exitcode
0
```

<!-- test: the-shedding-policy-of-a-service-is-a-tagged-word -->
The policy is a field of the service that a message replaces, and each shed runs on the word the field holds then.
```maxon
export typealias Amount = int(0 to 1000000)

type Limit
	export var most as Amount
	export var name as String

	static function create(most Amount) returns Self
		return Self{most: most, name: "limit {most}"}
	end 'create'
end 'Limit'

typealias Amounts = Array with Amount

union Keep implements SheddingPolicy with Sampler.Message
	all
	upTo(limit Limit)
	among(kept Amounts)

	static function admit(arrival Arrival, message Sampler.Message) returns Admission
		return Admission.queue
	end 'admit'

	function shed(mutates self, pending PendingView with Sampler.Message)
		let most = match self 'keep'
			all gives pending.count
			upTo(limit) gives limit.most as Count
			among(kept) gives kept.count()
		end 'keep'
		for i in most upto pending.count 'each'
			try pending.shed(i) otherwise return
		end 'each'
	end 'shed'
end 'Keep'

service Sampler has stopPolicy Drain
	var keep as Keep
	var handled as Amount

	static function create(consumes keep Keep) returns Self
		return Self{keep: keep, handled: 0}
	end 'create'

	export function sample(mutates self, n Amount) has backlogPolicy self.keep
		self.handled = try self.handled + 1 otherwise 0
	end 'sample'

	export function change(mutates self, consumes next Keep)
		self.keep = next
	end 'change'

	export function report() returns Amount
		return self.handled
	end 'report'
end 'Sampler'

function main() returns ExitCode
	for keep in [Keep.all, Keep.upTo(Limit.create(3)), Keep.among([1, 2])] 'policies'
		let s = spawn Sampler.create(keep.clone())
		for i in 1 to 1000 'send'
			try s.sample(i) otherwise ignore
			if i == 500 then try s.change(keep.clone()) otherwise ignore
		end 'send'
		let n = try await s.report() otherwise 0
		print("{n > 0} {n <= 1000}\n")
		s.stop()
	end 'policies'
	return 0
end 'main'
```
```stdout
true true
true true
true true
```
```exitcode
0
```

<!-- test: a-tagged-union-is-the-iterator-of-a-loop -->
The loop owns the iterator, a union held as a word, and drops its payload when it ends, by `advance`, by `break` and where the iteration never starts.
```maxon
typealias Count = int(0 to 1000)

type Holder
	export var n as Count
	export var name as String

	static function make(n Count) returns Holder
		return Holder{n: n, name: "h{n}"}
	end 'make'
end 'Holder'

union Walk implements Iterator with Count
	left(h Holder)
	right(h Holder)
	done

	function current() returns Count
		return match self 'c'
			left(h) gives h.n
			right(h) gives try h.n + 100 otherwise 0
			done gives 0
		end 'c'
	end 'current'

	function advance(mutates self) throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'Walk'

type Road implements Iterable with (Count, Walk)
	var n as Count

	static function make(n Count) returns Road
		return Road{n: n}
	end 'make'

	function createIterator() returns Walk throws IterationError
		if n == 0 then throw IterationError.exhausted
		if n > 5 then return Walk.right(Holder.make(n))
		return Walk.left(Holder.make(n)) if n < 5 else Walk.done
	end 'createIterator'
end 'Road'

function main() returns ExitCode
	for n in [0, 3, 5, 7] 'roads'
		for x in Road.make(n as Count) 'road'
			print("{x};")
			if x == 105 then break 'road'
		end 'road'
		print("\n")
	end 'roads'
	return 0
end 'main'
```
```stdout

3;
0;
107;
```
```exitcode
0
```

<!-- test: an-optional-number-of-four-bytes-is-stored-without-an-allocation -->
A union of a number of four bytes or fewer and an empty case is no box: a thousand of each, stored one by one in an array that is already there, allocate nothing, and each reads back.
```maxon
// native-only: heapCounts
typealias Signed32 = int(i32.min to i32.max)

typealias ToZero = int(i32.min to 0)

typealias PastSigned32 = int(2147483648 to u32.max)

typealias Far = int(3000000000 to u32.max)

typealias Level = float32(0.0 to 1.0)

typealias Tally = int(0 to u64.max)

union Maybe uses T
	some(value T)
	none
end 'Maybe'

typealias MaybeSigned32 = Maybe with Signed32

typealias MaybeToZero = Maybe with ToZero

typealias MaybePast = Maybe with PastSigned32

typealias MaybeFar = Maybe with Far

typealias MaybeAny = Maybe with FullRangeFloat32

typealias MaybeLevel = Maybe with Level

typealias Signed32s = Array with MaybeSigned32

typealias ToZeros = Array with MaybeToZero

typealias Pasts = Array with MaybePast

typealias Fars = Array with MaybeFar

typealias Anys = Array with MaybeAny

typealias Levels = Array with MaybeLevel

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function signed32s()
	var list = Signed32s.filled(1000, value: MaybeSigned32.none)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'fill'
		try list.set(i, value: MaybeSigned32.some(-1)) otherwise panic("set")
	end 'fill'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == -1 else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'signed32s'

function toZeros()
	var list = ToZeros.filled(1000, value: MaybeToZero.none)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'fill'
		try list.set(i, value: MaybeToZero.some(-1)) otherwise panic("set")
	end 'fill'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == -1 else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'toZeros'

function pasts()
	var list = Pasts.filled(1000, value: MaybePast.none)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'fill'
		try list.set(i, value: MaybePast.some(2147483648)) otherwise panic("set")
	end 'fill'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == 2147483648 else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'pasts'

function fars()
	var list = Fars.filled(1000, value: MaybeFar.none)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'fill'
		try list.set(i, value: MaybeFar.some(u32.max)) otherwise panic("set")
	end 'fill'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == u32.max else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'fars'

function anys()
	var list = Anys.filled(1000, value: MaybeAny.none)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'fill'
		try list.set(i, value: MaybeAny.some(-2.5)) otherwise panic("set")
	end 'fill'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == -2.5 else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'anys'

function levels()
	var list = Levels.filled(1000, value: MaybeLevel.none)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'fill'
		try list.set(i, value: MaybeLevel.some(0.25)) otherwise panic("set")
	end 'fill'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == 0.25 else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'levels'

function main() returns ExitCode
	signed32s()
	toZeros()
	pasts()
	fars()
	anys()
	levels()
	return 0
end 'main'
```
```stdout
0 1000
0 1000
0 1000
0 1000
0 1000
0 1000
```
```exitcode
0
```

<!-- test: an-optional-number-is-held-wherever-a-value-is -->
A union of a number of four bytes and an empty case is the same value as a constant of the module, alone, in an array and in a tuple, and as a field, an element, a map's value, an argument, a result, a capture; a change of its payload where it lies, and of the whole by a method, reaches the holder.
```maxon
typealias Signed32 = int(i32.min to i32.max)

typealias ToZero = int(i32.min to 0)

typealias Far = int(3000000000 to u32.max)

typealias Level = float32(0.0 to 1.0)

typealias Key = int(0 to 100)

union Signed
	none
	some(value Signed32)

	function zeroed(mutates self)
		match self 'own'
			some(mutates value) then value = 0
			none then return
		end 'own'
	end 'zeroed'
end 'Signed'

union Zero
	some(value ToZero)
	none
end 'Zero'

union High
	some(value Far)
	none
end 'High'

union Share
	some(value Level)
	none
end 'Share'

typealias Signeds = Array with Signed

typealias Zeros = Array with Zero

typealias Shares = Array with Share

typealias SharesByKey = Map with (Key, Share)

typealias Read = function() returns String

type Held
	export var signed as Signed
	export var zero as Zero
	export var high as High
	export var share as Share
	export var on as bool

	static function create() returns Self
		return Self{signed: Signed.some(-1), zero: Zero.none, high: High.some(u32.max), share: Share.some(0.5), on: true}
	end 'create'
end 'Held'

let lowest = Signed.some(i32.min)

let zeros = [Zero.some(-1), Zero.none, Zero.some(0), Zero.some(i32.min)] as Zeros

let ends = (High.some(3000000000), High.none, Share.some(1.0), Share.none, lowest)

function signedText(x Signed) returns String
	return match x 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'signedText'

function zeroText(x Zero) returns String
	return match x 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'zeroText'

function highText(x High) returns String
	return match x 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'highText'

function shareText(x Share) returns String
	return match x 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'shareText'

function negated(x Signed) returns Signed
	return match x 'kind'
		some(value) gives Signed.some(try 0 - value as Signed32 otherwise 0)
		none gives Signed.none
	end 'kind'
end 'negated'

function captured(x Zero) returns Read
	let kept = x.clone()
	return function() gives zeroText(kept)
end 'captured'

function constants()
	print("{signedText(lowest)}")
	for each in zeros 'zeros'
		print(" {zeroText(each)}")
	end 'zeros'
	print(" {highText(ends.0)} {highText(ends.1)} {shareText(ends.2)} {shareText(ends.3)} {signedText(ends.4)}\n")
end 'constants'

function fields()
	var held = Held.create()
	print("{signedText(held.signed)} {zeroText(held.zero)} {highText(held.high)} {shareText(held.share)} {held.on}\n")
	match held.signed 'arm'
		some(mutates value) then value = i32.max
		none then print("empty\n")
	end 'arm'
	held.zero = Zero.some(-1)
	match held.share 'arm'
		some(mutates value) then value = 0.25
		none then print("empty\n")
	end 'arm'
	match held.high 'arm'
		some(mutates value) then value = 3000000001
		none then print("empty\n")
	end 'arm'
	print("{signedText(held.signed)} {zeroText(held.zero)} {highText(held.high)} {shareText(held.share)} {held.on}\n")
	print("{signedText(negated(held.signed))} {signedText(negated(Signed.none))} {captured(held.zero)()}\n")
	held.signed.zeroed()
	print("{signedText(held.signed)} {held.signed.name} {held.signed.ordinal} {held.zero.name} {held.zero.ordinal}\n")
end 'fields'

function collections()
	var signeds = Signeds.create(0)
	signeds.push(Signed.some(-1))
	signeds.push(Signed.none)
	signeds.push(Signed.fromName("some", -2147483648))
	for each in signeds 'signeds'
		print("{signedText(each)};")
	end 'signeds'
	var shares = SharesByKey.create()
	try shares.insert(1, value: Share.some(0.75)) otherwise panic("insert")
	try shares.insert(2, value: Share.none) otherwise panic("insert")
	for key in 1 upto 3 'keys'
		print("{shareText(try shares.get(key as Key) otherwise panic("get"))};")
	end 'keys'
	print("\n")
end 'collections'

function main() returns ExitCode
	constants()
	fields()
	collections()
	return 0
end 'main'
```
```stdout
-2147483648 -1 none 0 -2147483648 3000000000 none 1.0 none -2147483648
-1 none 4294967295 0.5 true
2147483647 -1 3000000001 0.25 true
-2147483647 none -1
0 some 1 some 0
-1;none;-2147483648;0.75;none;
```
```exitcode
0
```

<!-- test: an-optional-number-crosses-to-another-green-thread -->
A union of a number of four bytes and an empty case goes to a service in a message and comes back in its reply, and is the result and the error of an `async` call, with each value and the empty case.
```maxon
export typealias Signed32 = int(i32.min to i32.max)

typealias ToZero = int(i32.min to 0)

typealias Pick = int(0 to 3)

export union Signed
	none
	some(value Signed32)
end 'Signed'

union Low implements Error
	some(value ToZero)
	none
end 'Low'

service Keeper has stopPolicy Drain
	var held as Signed

	static function create() returns Self
		return Self{held: Signed.none}
	end 'create'

	export function swap(mutates self, value Signed) returns Signed
		let before = self.held.clone()
		self.held = value.clone()
		return before
	end 'swap'
end 'Keeper'

function signedText(x Signed) returns String
	return match x 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'signedText'

function lowText(x Low) returns String
	return match x 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'lowText'

function negated(x Signed) returns Signed
	return match x 'kind'
		some(value) gives Signed.some(try 0 - value as Signed32 otherwise 0)
		none gives Signed.none
	end 'kind'
end 'negated'

function low(pick Pick) throws Low
	if pick == 0 then throw Low.some(-1)
	if pick == 1 then throw Low.some(0)
	if pick == 2 then throw Low.some(i32.min)
	throw Low.none
end 'low'

function served()
	let keeper = spawn Keeper.create()
	let first = try await keeper.swap(Signed.some(-1)) otherwise panic("swap")
	let second = try await keeper.swap(Signed.some(i32.max)) otherwise panic("swap")
	let third = try await keeper.swap(Signed.none) otherwise panic("swap")
	print("{signedText(first)} {signedText(second)} {signedText(third)}\n")
	_ = keeper.stop()
end 'served'

function spawned()
	let flipped = async negated(Signed.some(i32.max))
	let absent = async negated(Signed.none)
	print("{signedText(await flipped)} {signedText(await absent)}\n")
	for i in 0 upto 4 'picks'
		try await async low(i as Pick) otherwise (e) 'awaited'
			print("{lowText(e)};")
		end 'awaited'
	end 'picks'
	print("\n")
end 'spawned'

function main() returns ExitCode
	served()
	spawned()
	return 0
end 'main'
```
```stdout
none -1 2147483647
-2147483647 none
-1;0;-2147483648;none;
```
```exitcode
0
```

<!-- test: an-optional-number-of-a-word-is-stored-without-an-allocation -->
A union of an integer of 8 bytes, a `float` or a `bits(64)` and an empty case is the number and the case's index in two words, no box: a thousand of each, declared as such or as a generic union over them, pushed and set into an array that already has room, allocate nothing, and each reads back. A thrown empty case allocates nothing either.
```maxon
// native-only: heapCounts
typealias Whole = int(0 to u64.max)

typealias Signed = int(i64.min to i64.max)

typealias Pattern = bits(64)

typealias Tally = int(0 to u64.max)

union Word
	some(value Whole)
	none
end 'Word'

union Long implements Error
	none
	some(value Signed)
end 'Long'

union Real
	some(value FullRangeFloat)
	none
end 'Real'

union Raw
	none
	some(value Pattern)
end 'Raw'

union Maybe uses T
	some(value T)
	none
end 'Maybe'

typealias MaybeWhole = Maybe with Whole

typealias MaybeSigned = Maybe with Signed

typealias MaybeFloat = Maybe with FullRangeFloat

typealias MaybePattern = Maybe with Pattern

typealias Words = Array with Word

typealias Longs = Array with Long

typealias Reals = Array with Real

typealias Raws = Array with Raw

typealias MaybeWholes = Array with MaybeWhole

typealias MaybeSigneds = Array with MaybeSigned

typealias MaybeFloats = Array with MaybeFloat

typealias MaybePatterns = Array with MaybePattern

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

// Each fills an array that already has room, by a push of each value and then a set of each, and counts the values read back.
function words()
	var list = Words.create(1000, zeroed: false)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'push'
		list.push(Word.some(18446744073709551615))
	end 'push'
	for i in 0 upto 1000 'set'
		try list.set(i, value: Word.some(18446744073709551615)) otherwise panic("set")
	end 'set'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == 18446744073709551615 else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'words'

function longs()
	var list = Longs.create(1000, zeroed: false)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'push'
		list.push(Long.some(i64.min))
	end 'push'
	for i in 0 upto 1000 'set'
		try list.set(i, value: Long.some(i64.min)) otherwise panic("set")
	end 'set'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == i64.min else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'longs'

function reals()
	var list = Reals.create(1000, zeroed: false)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'push'
		list.push(Real.some(-0.0))
	end 'push'
	for i in 0 upto 1000 'set'
		try list.set(i, value: Real.some(-0.0)) otherwise panic("set")
	end 'set'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if Math.bitsOf(value) == i64.min else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'reals'

function raws()
	var list = Raws.create(1000, zeroed: false)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'push'
		list.push(Raw.some(18446744073709551615))
	end 'push'
	for i in 0 upto 1000 'set'
		try list.set(i, value: Raw.some(18446744073709551615)) otherwise panic("set")
	end 'set'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == 18446744073709551615 else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'raws'

function genericWholes()
	var list = MaybeWholes.create(1000, zeroed: false)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'push'
		list.push(MaybeWhole.some(18446744073709551615))
	end 'push'
	for i in 0 upto 1000 'set'
		try list.set(i, value: MaybeWhole.some(18446744073709551615)) otherwise panic("set")
	end 'set'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == 18446744073709551615 else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'genericWholes'

function genericSigneds()
	var list = MaybeSigneds.create(1000, zeroed: false)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'push'
		list.push(MaybeSigned.some(i64.min))
	end 'push'
	for i in 0 upto 1000 'set'
		try list.set(i, value: MaybeSigned.some(i64.min)) otherwise panic("set")
	end 'set'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == i64.min else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'genericSigneds'

function genericFloats()
	var list = MaybeFloats.create(1000, zeroed: false)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'push'
		list.push(MaybeFloat.some(-0.0))
	end 'push'
	for i in 0 upto 1000 'set'
		try list.set(i, value: MaybeFloat.some(-0.0)) otherwise panic("set")
	end 'set'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if Math.bitsOf(value) == i64.min else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'genericFloats'

function genericPatterns()
	var list = MaybePatterns.create(1000, zeroed: false)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'push'
		list.push(MaybePattern.some(18446744073709551615))
	end 'push'
	for i in 0 upto 1000 'set'
		try list.set(i, value: MaybePattern.some(18446744073709551615)) otherwise panic("set")
	end 'set'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			some(value) then held = try held + (1 if value == 18446744073709551615 else 0) otherwise panic("tally")
			none then panic("an element is empty")
		end 'kind'
	end 'read'
	print("{made} {held}\n")
end 'genericPatterns'

function bare() throws Long
	throw Long.none
end 'bare'

function emptyThrows()
	let before = HeapStats.threadAllocations()
	var caught = 0 as Tally

	for i in 0 upto 1000 'throws'
		try bare() otherwise (e) 'caught'
			match e 'kind'
				some(value) then panic("a value of an empty case: {value}")
				none then caught = try caught + 1 otherwise panic("tally")
			end 'kind'
		end 'caught'
	end 'throws'

	print("{since(before)} {caught}\n")
end 'emptyThrows'

function main() returns ExitCode
	words()
	longs()
	reals()
	raws()
	genericWholes()
	genericSigneds()
	genericFloats()
	genericPatterns()
	emptyThrows()
	return 0
end 'main'
```
```stdout
0 1000
0 1000
0 1000
0 1000
0 1000
0 1000
0 1000
0 1000
0 1000
```
```exitcode
0
```

<!-- test: an-optional-number-of-a-word-is-held-wherever-a-value-is -->
Every value of such a number, any bit pattern of a `float` among them, and the empty case read back from every holder, whichever case is declared first: a local, an argument, a result, an element, a field, a part of a tuple, a payload of another union, a capture, an interface value, a map's value, a constant of the module, a generic union and one nested in another; a change of the payload where it lies, and of the whole, reaches the holder.
```maxon
typealias Whole = int(0 to u64.max)

typealias Signed = int(i64.min to i64.max)

typealias Pattern = bits(64)

union Word implements Shows
	some(value Whole)
	none

	function show() returns String
		return match self 'kind'
			some(value) gives "{value}"
			none gives "none"
		end 'kind'
	end 'show'

	function double(mutates self)
		match self 'kind'
			some(mutates value) then value = halved(value)
			none then break
		end 'kind'
	end 'double'
end 'Word'

union Long
	none
	some(value Signed)
end 'Long'

union Real
	some(value FullRangeFloat)
	none
end 'Real'

union Raw
	none
	some(value Pattern)
end 'Raw'

union Maybe uses T
	some(value T)
	none
end 'Maybe'

union Nest
	held(word Word)
	empty
end 'Nest'

union Two
	held(word Word, real Real)
	empty
end 'Two'

interface Shows
	function show() returns String
end 'Shows'

typealias MaybeWhole = Maybe with Whole

typealias MaybeSigned = Maybe with Signed

typealias MaybeFloat = Maybe with FullRangeFloat

typealias MaybePattern = Maybe with Pattern

typealias MaybeMaybe = Maybe with MaybeWhole

typealias Words = Array with Word

typealias Longs = Array with Long

typealias Reals = Array with Real

typealias Raws = Array with Raw

typealias Maybes = Array with MaybeWhole

typealias Ids = int(0 to 1000)

typealias WordMap = Map with (Ids, Word)

typealias RealMap = Map with (Ids, Real)

typealias Read = function() returns String

type Slot
	export var word as Word
	export var real as Real
	export var set as bool

	static function make(word Word, real Real, set bool) returns Self
		return Self{word: word.clone(), real: real.clone(), set: set}
	end 'make'
end 'Slot'

type Holder uses T
	export var held as Maybe with T

	static function make(consumes held Maybe with T) returns Self
		return Self{held: held}
	end 'make'
end 'Holder'

typealias WholeHolder = Holder with Whole

typealias FloatHolder = Holder with FullRangeFloat

// 0x3F3F3F3F3F3F3F3F, the sanitizer's poison, and the largest number.
let poisonWord = 4557430888798830399 as Whole

let poisonBits = 4557430888798830399 as FloatBits

let largestWord = 18446744073709551615 as Whole

let constantWord = Word.some(largestWord)

let constantNone = Word.none

let constantWords = [Word.some(0), Word.none, Word.some(1), Word.some(poisonWord), Word.some(largestWord)] as Words

let constantLongs = [Long.some(i64.min), Long.none, Long.some(-1), Long.some(i64.max)] as Longs

let constantReals = [Real.some(-0.0), Real.none, Real.some(1.5)] as Reals

let constantPair = (Word.some(7), Long.none)

let constantSlot = Slot.make(Word.some(9), real: Real.none, set: false)

let infinityBits = 9218868437227405312 as FloatBits

// A NaN whose payload is not the quiet one's.
let payloadNanBits = 9221120237041090851 as FloatBits

function halved(value Whole) returns Whole
	return value shr 1
end 'halved'

function realText(r Real) returns String
	return match r 'kind'
		some(value) gives "{Math.bitsOf(value)}"
		none gives "none"
	end 'kind'
end 'realText'

function longText(r Long) returns String
	return match r 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'longText'

function rawText(r Raw) returns String
	return match r 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'rawText'

function maybeText(m MaybeWhole) returns String
	return match m 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'maybeText'

function maybeSignedText(m MaybeSigned) returns String
	return match m 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'maybeSignedText'

function maybeFloatText(m MaybeFloat) returns String
	return match m 'kind'
		some(value) gives "{Math.bitsOf(value)}"
		none gives "none"
	end 'kind'
end 'maybeFloatText'

function maybePatternText(m MaybePattern) returns String
	return match m 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'maybePatternText'

function nestText(m MaybeMaybe) returns String
	return match m 'kind'
		some(inner) gives "some({maybeText(inner)})"
		none gives "none"
	end 'kind'
end 'nestText'

function words() returns Words
	var made = Words.create(0)
	made.push(Word.some(0))
	made.push(Word.some(1))
	made.push(Word.some(poisonWord))
	made.push(Word.some(largestWord))
	made.push(Word.none)
	return made
end 'words'

function longs() returns Longs
	var made = Longs.create(0)
	made.push(Long.some(i64.min))
	made.push(Long.some(0))
	made.push(Long.some(i64.max))
	made.push(Long.none)
	return made
end 'longs'

function reals() returns Reals
	var made = Reals.create(0)
	made.push(Real.some(0.0))
	made.push(Real.some(-0.0))
	made.push(Real.some(Math.fromBits(infinityBits)))
	made.push(Real.some(Math.fromBits(payloadNanBits)))
	made.push(Real.some(Math.fromBits(poisonBits)))
	made.push(Real.none)
	return made
end 'reals'

function raws() returns Raws
	var made = Raws.create(0)
	made.push(Raw.some(0))
	made.push(Raw.some(largestWord as Pattern))
	made.push(Raw.none)
	return made
end 'raws'

function ten(a Word, b Real, c Word, d Real, e Word, f Real, g Word, h Real, i Word, j Real) returns String
	return "{a.show()} {realText(b)} {c.show()} {realText(d)} {e.show()} {realText(f)} {g.show()} {realText(h)} {i.show()} {realText(j)}"
end 'ten'

function given(w Word) returns Word
	return w.clone()
end 'given'

function givenReal(r Real) returns Real
	return r.clone()
end 'givenReal'

function replaced(mutates w Word, with Word)
	w = with.clone()
end 'replaced'

function set(mutates value Whole)
	value = 41
end 'set'

function negated(mutates value FullRangeFloat)
	value = -value
end 'negated'

function reader(w Word, r Real) returns Read
	let word = w.clone()
	let real = r.clone()
	return function() gives "{word.show()} {realText(real)}"
end 'reader'

function shown(s Shows) returns String
	return s.show()
end 'shown'

function localsAndResults()
	let ws = words()
	let rs = reals()

	for w in ws 'each'
		let local = given(w)
		print("{local.show()} {local.name} {local.ordinal};")
	end 'each'

	print("\n")

	for r in rs 'reals'
		let local = givenReal(r)
		print("{realText(local)} {local.name} {local.ordinal};")
	end 'reals'

	print("\n")

	for l in longs() 'longs'
		print("{longText(l)} {l.name} {l.ordinal};")
	end 'longs'

	print("\n")

	for r in raws() 'raws'
		print("{rawText(r)} {r.name} {r.ordinal};")
	end 'raws'

	print("\n")
	let a = try ws.get(0) otherwise panic("a word")
	let b = try ws.get(3) otherwise panic("a word")
	let c = try ws.get(4) otherwise panic("a word")
	let d = try rs.get(1) otherwise panic("a real")
	let e = try rs.get(3) otherwise panic("a real")
	print("{ten(a, b: d, c: b, d: e, e: c, f: d, g: b, h: e, i: a, j: d)}\n")
	let named = try Word.fromName("none") otherwise panic("a case")
	print("{named.show()}\n")
end 'localsAndResults'

function elements()
	var ws = words()
	var rs = reals()
	try ws.set(0, value: Word.none) otherwise panic("a first word")
	try ws.set(4, value: Word.some(5)) otherwise panic("a fifth word")
	ws.swap(1, j: 3)
	rs.swap(1, j: 5)
	var copied = ws.clone()
	try copied.set(2, value: Word.some(6)) otherwise panic("a third word")
	let copiedReals = rs.clone()
	let last = try copied.pop() otherwise panic("a last word")
	let first = try copied.remove(0) otherwise panic("a first word")
	copied.insert(0, value: Word.some(8))

	for w in ws 'each'
		print("{w.show()};")
	end 'each'

	print("\n")

	for w in copied 'copies'
		print("{w.show()};")
	end 'copies'

	print("{last.show()};{first.show()}\n")

	for r in copiedReals 'reals'
		print("{realText(r)};")
	end 'reals'

	print("\n")

	for mutates w in ws 'changed'
		w = Word.some(3)
	end 'changed'

	print("{ws.count()};{(try ws.get(0) otherwise Word.none).show()}\n")
end 'elements'

function fields()
	var slot = Slot.make(Word.some(largestWord), real: Real.some(Math.fromBits(payloadNanBits)), set: true)
	print("{slot.word.show()} {realText(slot.real)} {slot.set}\n")
	slot.word = Word.none
	slot.real = Real.some(-0.0)
	let copy = slot.clone()
	slot.word = Word.some(2)
	print("{slot.word.show()} {copy.word.show()} {realText(copy.real)}\n")

	let pair = (Word.some(poisonWord), Real.some(2.5))
	let (w, r) = pair.clone()
	print("{w.show()} {realText(r)} {pair.0.show()}\n")

	let wrapped = Nest.held(Word.some(11))
	let both = Two.held(Word.some(12), real: Real.some(1.0))
	print(match wrapped 'nest'
		held(word) gives word.show()
		empty gives "empty"
	end 'nest')
	print(match both 'two'
		held(word, real) gives " {word.show()} {realText(real)}\n"
		empty gives " empty\n"
	end 'two')

	var holder = WholeHolder.make(MaybeWhole.some(largestWord))
	let floating = FloatHolder.make(MaybeFloat.some(-0.0))
	print("{maybeText(holder.held)} {maybeFloatText(floating.held)}")
	holder.held = MaybeWhole.none
	print(" {maybeText(holder.held)}\n")
end 'fields'

function capturesAndValues()
	let read = reader(Word.some(largestWord), r: Real.some(Math.fromBits(payloadNanBits)))
	let empty = reader(Word.none, r: Real.none)
	print("{read()};{empty()}\n")
	print("{shown(Word.some(13))} {shown(Word.none)}\n")

	var byId = WordMap.create()
	var realById = RealMap.create()

	for (i, w) in words().enumerated() 'words'
		byId.upsert(try i as Ids otherwise panic("an id"), value: w.clone())
	end 'words'

	for (i, r) in reals().enumerated() 'reals'
		realById.upsert(try i as Ids otherwise panic("an id"), value: r.clone())
	end 'reals'

	for i in 0 upto 5 'read'
		print("{(try byId.get(i as Ids) otherwise Word.none).show()};")
	end 'read'

	print("\n")

	for i in 0 upto 6 'readReals'
		print("{realText(try realById.get(i as Ids) otherwise Real.none)};")
	end 'readReals'

	print("\n")
end 'capturesAndValues'

function changedInPlace()
	var w = Word.some(largestWord)
	w.double()
	print("{w.show()};")

	match w 'payload'
		some(mutates value) then set(value)
		none then break
	end 'payload'

	print("{w.show()};")
	replaced(w, with: Word.none)
	print("{w.show()};")
	w.double()
	replaced(w, with: Word.some(14))
	print("{w.show()};")

	var r = Real.some(0.0)

	match r 'real'
		some(mutates value) then negated(value)
		none then break
	end 'real'

	print("{realText(r)};")

	var ws = words()

	if ws.count() > 0 'first'
		match ws.first() 'element'
			some(mutates value) then value = 15
			none then break
		end 'element'
	end 'first'

	print("{(try ws.first() otherwise Word.none).show()}\n")
end 'changedInPlace'

function constants()
	print("{constantWord.show()} {constantNone.show()};")

	for w in constantWords 'words'
		print("{w.show()};")
	end 'words'

	for l in constantLongs 'longs'
		print("{longText(l)};")
	end 'longs'

	for r in constantReals 'reals'
		print("{realText(r)};")
	end 'reals'

	print("{constantPair.0.show()} {longText(constantPair.1)};")
	print("{constantSlot.word.show()} {realText(constantSlot.real)} {constantSlot.set}\n")
end 'constants'

function generics()
	print("{maybeText(MaybeWhole.some(0))} {maybeText(MaybeWhole.some(largestWord))} {maybeText(MaybeWhole.none)};")
	print("{maybeSignedText(MaybeSigned.some(i64.min))} {maybeSignedText(MaybeSigned.none)};")
	print("{maybeFloatText(MaybeFloat.some(Math.fromBits(payloadNanBits)))} {maybeFloatText(MaybeFloat.none)};")
	print("{maybePatternText(MaybePattern.some(largestWord as Pattern))} {maybePatternText(MaybePattern.none)}\n")

	var kept = Maybes.create(0)
	kept.push(MaybeWhole.some(16))
	kept.push(MaybeWhole.none)

	for m in kept 'kept'
		print("{maybeText(m)};")
	end 'kept'

	print("{nestText(MaybeMaybe.some(MaybeWhole.some(17)))};{nestText(MaybeMaybe.some(MaybeWhole.none))};{nestText(MaybeMaybe.none)}\n")
end 'generics'

function main() returns ExitCode
	localsAndResults()
	elements()
	fields()
	capturesAndValues()
	changedInPlace()
	constants()
	generics()
	return 0
end 'main'
```
```stdout
0 some 0;1 some 0;4557430888798830399 some 0;18446744073709551615 some 0;none none 1;
0 some 0;-9223372036854775808 some 0;9218868437227405312 some 0;9221120237041090851 some 0;4557430888798830399 some 0;none none 1;
-9223372036854775808 some 1;0 some 1;9223372036854775807 some 1;none none 0;
0 some 1;18446744073709551615 some 1;none none 0;
0 -9223372036854775808 18446744073709551615 9221120237041090851 none -9223372036854775808 18446744073709551615 9221120237041090851 0 -9223372036854775808
none
none;18446744073709551615;4557430888798830399;1;5;
8;18446744073709551615;6;1;5;none
0;none;9218868437227405312;9221120237041090851;4557430888798830399;-9223372036854775808;
5;3
18446744073709551615 9221120237041090851 true
2 none -9223372036854775808
4557430888798830399 4612811918334230528 4557430888798830399
11 12 4607182418800017408
18446744073709551615 -9223372036854775808 none
18446744073709551615 9221120237041090851;none none
13 none
0;1;4557430888798830399;18446744073709551615;none;
0;-9223372036854775808;9218868437227405312;9221120237041090851;4557430888798830399;none;
9223372036854775807;41;none;14;-9223372036854775808;15
18446744073709551615 none;0;none;1;4557430888798830399;18446744073709551615;-9223372036854775808;none;-1;9223372036854775807;-9223372036854775808;none;4609434218613702656;7 none;9 none false
0 18446744073709551615 none;-9223372036854775808 none;9221120237041090851 none;18446744073709551615 none
16;none;some(17);some(none);none
```
```exitcode
0
```

<!-- test: an-optional-number-of-a-word-crosses-to-another-green-thread -->
Such a union goes to a coroutine and to a service and comes back, as an argument, a result, a message and its reply, is shared frozen and is changed by the iterations of a parallel loop, with every value and the empty case.
```maxon
typealias Whole = int(0 to u64.max)

union Word
	some(value Whole)
	none
end 'Word'

union Real
	none
	some(value FullRangeFloat)
end 'Real'

typealias Words = Array with Word

typealias Reals = Array with Real

function wordText(w Word) returns String
	return match w 'kind'
		some(value) gives "{value}"
		none gives "none"
	end 'kind'
end 'wordText'

function realText(r Real) returns String
	return match r 'kind'
		some(value) gives "{Math.bitsOf(value)}"
		none gives "none"
	end 'kind'
end 'realText'

function words() returns Words
	var made = Words.create(0)
	made.push(Word.some(0))
	made.push(Word.some(4557430888798830399))
	made.push(Word.some(18446744073709551615))
	made.push(Word.none)
	return made
end 'words'

function reals() returns Reals
	var made = Reals.create(0)
	made.push(Real.some(-0.0))
	made.push(Real.some(Math.fromBits(9218868437227405312)))
	made.push(Real.some(Math.fromBits(9221120237041090851)))
	made.push(Real.none)
	return made
end 'reals'

function echo(consumes w Word, consumes r Real) returns (Word, Real)
	print("")
	return (w, r)
end 'echo'

service Keeper has stopPolicy Drain
	var keptWord as Word
	var keptReal as Real

	static function create() returns Self
		return Self{keptWord: Word.none, keptReal: Real.none}
	end 'create'

	export function put(mutates self, consumes w Word, consumes r Real)
		keptWord = w
		keptReal = r
	end 'put'

	export function word() returns Word
		return keptWord.clone()
	end 'word'

	export function real() returns Real
		return keptReal.clone()
	end 'real'

	export function swapped(mutates self, consumes w Word) returns Word
		let held = keptWord.clone()
		keptWord = w
		return held
	end 'swapped'
end 'Keeper'

function coroutines()
	let ws = words()
	let rs = reals()

	for (i, w) in ws.enumerated() 'each'
		let r = try rs.get(i) otherwise panic("a real")
		let started = async echo(w.clone(), r: r.clone())
		let (back, backReal) = await started
		print("{wordText(back)} {realText(backReal)};")
	end 'each'

	print("\n")
end 'coroutines'

function messages()
	let keeper = spawn Keeper.create()
	let ws = words()
	let rs = reals()

	for (i, w) in ws.enumerated() 'each'
		let r = try rs.get(i) otherwise panic("a real")
		try keeper.put(w.clone(), r: r.clone()) otherwise panic("a send failed")
		let back = try await keeper.word() otherwise panic("no word")
		let backReal = try await keeper.real() otherwise panic("no real")
		let before = try await keeper.swapped(Word.some(5)) otherwise panic("no held word")
		let after = try await keeper.word() otherwise panic("no word")
		print("{wordText(back)} {realText(backReal)} {wordText(before)} {wordText(after)};")
	end 'each'

	print("\n")
	keeper.stop()
end 'messages'

function frozenValues()
	let held = freeze(words())
	let pair = freeze((Word.some(18446744073709551615), Real.some(-0.0)))

	for i in 0 upto 4 'each'
		print("{wordText(try held.get(i) otherwise Word.none)};")
	end 'each'

	print("{wordText(pair.0)} {realText(pair.1)}\n")
end 'frozenValues'

function halved(w Word) returns Word
	return match w 'kind'
		some(value) gives Word.some(value shr 1)
		none gives Word.none
	end 'kind'
end 'halved'

function parallelHalves()
	var ws = words()

	parallel w in ws 'each'
		w = halved(w)
	end 'each'

	for w in ws 'halves'
		print("{wordText(w)};")
	end 'halves'

	print("\n")
end 'parallelHalves'

function main() returns ExitCode
	coroutines()
	messages()
	frozenValues()
	parallelHalves()
	return 0
end 'main'
```
```stdout
0 -9223372036854775808;4557430888798830399 9218868437227405312;18446744073709551615 9221120237041090851;none none;
0 -9223372036854775808 0 5;4557430888798830399 9218868437227405312 4557430888798830399 5;18446744073709551615 9221120237041090851 18446744073709551615 5;none none none 5;
0;4557430888798830399;18446744073709551615;none;18446744073709551615 -9223372036854775808
0;2278715444399415199;9223372036854775807;none;
```
```exitcode
0
```

<!-- test: an-optional-number-of-a-word-lent-from-a-field-is-changed-there -->
A method with a `let` receiver that returns a `borrowed` union held as two words lends its place, as it lends any other field: where the caller may change the holder, what it gives is changed in the field.
```maxon
typealias Number = int(0 to u64.max)

union Slot
	filled(n Number)
	vacant

	function bump(mutates self)
		match self 'kind'
			filled(mutates n) then n = 7
			vacant then break
		end 'kind'
	end 'bump'

	function text() returns String
		return match self 'kind'
			filled(n) gives "{n}"
			vacant gives "vacant"
		end 'kind'
	end 'text'
end 'Slot'

type Holder
	export var slot as Slot

	static function make() returns Self
		return Self{slot: Slot.filled(1)}
	end 'make'

	function view() returns borrowed Slot
		return slot
	end 'view'
end 'Holder'

function main() returns ExitCode
	var h = Holder.make()
	h.view().bump()
	print("{h.slot.text()}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: an-optional-number-of-a-word-lent-from-a-field-is-matched-to-be-changed -->
A `match` of what such a method gives lends the payload to a `mutates` binding.
```maxon
typealias Number = int(0 to u64.max)

union Slot
	filled(n Number)
	vacant

	function text() returns String
		return match self 'kind'
			filled(n) gives "{n}"
			vacant gives "vacant"
		end 'kind'
	end 'text'
end 'Slot'

type Holder
	export var slot as Slot

	static function make() returns Self
		return Self{slot: Slot.filled(1)}
	end 'make'

	function view() returns borrowed Slot
		return slot
	end 'view'
end 'Holder'

function main() returns ExitCode
	var h = Holder.make()
	match h.view() 'kind'
		filled(mutates n) then n = 7
		vacant then break
	end 'kind'
	print("{h.slot.text()}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: an-optional-number-of-a-word-lent-through-a-lent-record-is-changed-there -->
So it is where the record that lends it is itself lent by another.
```maxon
typealias Number = int(0 to u64.max)

union Slot
	filled(n Number)
	vacant

	function text() returns String
		return match self 'kind'
			filled(n) gives "{n}"
			vacant gives "vacant"
		end 'kind'
	end 'text'
end 'Slot'

type Holder
	export var slot as Slot

	static function make() returns Self
		return Self{slot: Slot.filled(1)}
	end 'make'

	function view() returns borrowed Slot
		return slot
	end 'view'
end 'Holder'

type Outer
	export var inner as Holder

	static function make() returns Self
		return Self{inner: Holder.make()}
	end 'make'

	function holder() returns borrowed Holder
		return inner
	end 'holder'
end 'Outer'

function clear(mutates slot Slot)
	slot = Slot.vacant
end 'clear'

function main() returns ExitCode
	var outer = Outer.make()
	clear(outer.holder().view())
	print("{outer.inner.slot.text()}\n")
	return 0
end 'main'
```
```stdout
vacant
```
```exitcode
0
```

<!-- test: error.an-optional-number-of-a-word-lent-from-a-let-is-to-be-read -->
What a `let` holder lends is only read.
```maxon
typealias Number = int(0 to u64.max)

union Slot
	filled(n Number)
	vacant

	function bump(mutates self)
		match self 'kind'
			filled(mutates n) then n = 7
			vacant then break
		end 'kind'
	end 'bump'
end 'Slot'

type Holder
	export var slot as Slot

	static function make() returns Self
		return Self{slot: Slot.filled(1)}
	end 'make'

	function view() returns borrowed Slot
		return slot
	end 'view'
end 'Holder'

function main() returns ExitCode
	let h = Holder.make()
	h.view().bump()
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/union-unboxed/error.an-optional-number-of-a-word-lent-from-a-let-is-to-be-read.maxon:30:4: 'view' lends with the access its caller has to 'h', which may only be read here, so what it gives cannot be passed to the 'mutates' parameter 'self'; call it on a 'var' or a 'mutates' parameter to change what it lends
```

<!-- test: an-optional-number-of-a-word-is-changed-in-its-field-or-lent-by-a-mutating-method -->
The field is changed where it is, or a `mutates self` method lends it to be changed.
```maxon
typealias Number = int(0 to u64.max)

union Slot
	filled(n Number)
	vacant

	function bump(mutates self)
		match self 'kind'
			filled(mutates n) then n = 7
			vacant then break
		end 'kind'
	end 'bump'

	function text() returns String
		return match self 'kind'
			filled(n) gives "{n}"
			vacant gives "vacant"
		end 'kind'
	end 'text'
end 'Slot'

type Holder
	export var slot as Slot

	static function make() returns Self
		return Self{slot: Slot.filled(1)}
	end 'make'

	function view(mutates self) returns borrowed Slot
		return slot
	end 'view'
end 'Holder'

function main() returns ExitCode
	var field = Holder.make()
	field.slot.bump()
	var lent = Holder.make()
	lent.view().bump()
	print("{field.slot.text()} {lent.slot.text()}\n")
	return 0
end 'main'
```
```stdout
7 7
```
```exitcode
0
```
