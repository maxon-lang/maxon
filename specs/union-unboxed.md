---
feature: union-unboxed
status: experimental
keywords: [union, payload, unboxed, tagged pointer, ownership, drop]
category: ownership
---

# Unboxed Unions

## Documentation

A union with a payload is stored without a heap box of its own where one of these holds:

- It has two cases, one carrying a value and one carrying nothing, and a pattern of the value's bits stands for
  the empty case. A record, an array or another box address has 0. A `String` or a `Character` has a pattern of
  its two words.
- Its cases each carry at most one number (an integer, `bits`, a `bool`, an enum or a float), and at least one
  carries one. If just one case carries a number and its bytes have a spare pattern for each empty case, the union
  takes that number's bytes. An 8-byte integer can use every pattern outside its range, counting down from one below
  its least value with wraparound, or up from one above its greatest value if the least is `i64.min`. With too few
  patterns or several payload cases, the union keeps the case index beside the payload. The index comes first if
  each number fits in 4 bytes.
  With a wider number the union takes two words, first the payload and then the index.
- It has at most seven cases, each carrying no payload or exactly one value that is the address of
  a box (a record, an array, a map, a function value, an interface value, a frozen value, a service handle or a
  promise). One machine word holds the payload's address and, in its low three bits, the case's key, its
  declaration position counted from one. A case with no payload is the key alone.

Making such a union allocates nothing but the payload; dropping one releases the payload it holds. A union with
no payload at all is a bare tag. Any other union keeps the heap box: one with a case of two payloads, one with
eight or more cases with a nonnumeric payload, one with a payload that is a number, a `bool`, an enum, a
`String`, a `Character`, another union or a reply where the union is none of the forms above, and the compiler's
own request and reply unions. The forms behave alike: the same ownership, the same `match`, the same diagnostics.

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

// lint: accept W3001, the allocation check needs a separate case index for the full signed range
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

// lint: accept W3001, Signed spans both signed endpoints and the array must also hold none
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

// lint: accept W3001, pushing the largest word tests allocation with a separate case index
typealias Words = Array with Word

// lint: accept W3001, the signed minimum tests the same allocation bound with none first
typealias Longs = Array with Long

typealias Reals = Array with Real

typealias Raws = Array with Raw

// lint: accept W3001, generic pushes must exercise the same two-word layout as Word
typealias MaybeWholes = Array with MaybeWhole

// lint: accept W3001, generic pushes must exercise the same two-word layout as Long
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

// lint: accept W3001, constant and dynamic arrays hold both unsigned endpoints and none
typealias Words = Array with Word

// lint: accept W3001, constant and dynamic arrays hold both signed endpoints and none
typealias Longs = Array with Long

typealias Reals = Array with Real

typealias Raws = Array with Raw

// lint: accept W3001, the generic array must exercise the same two-word layout as Word
typealias Maybes = Array with MaybeWhole

typealias Ids = int(0 to 1000)

// lint: accept W3001, map entries must distinguish both unsigned endpoints from none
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

// lint: accept W3001, parallel iterations receive both unsigned endpoints and none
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

<!-- test: a-union-of-numbers-of-many-cases-is-stored-without-an-allocation -->
A union whose cases each carry at most one number, one of them wider than four bytes, is no box, whatever its count of cases: a thousand stored in an array that is already there allocate nothing, each case reads back its own payload at its own type, beside a float, a signed and an unsigned number, a bool, an enum and a `float32`, and its ordinal and name are its case's.
```maxon
// native-only: heapCounts
typealias Level = int(0 to 1000)

typealias Total = int(0 to u64.max)

typealias Delta = int(i64.min to i64.max)

typealias Whole = int(0 to i64.max)

typealias Step = int(-5 to 5)

typealias Real = float(-1000.0 to 1000.0)

typealias Port = int(0 to 65535)

typealias Share = float32(-8.0 to 8.0)

typealias Tally = int(0 to u64.max)

enum Color
	red
	green
	blue
end 'Color'

union Reading
	value(n Level)
	sum(n Total)
	missing
end 'Reading'

union Mixed
	real(x Real)
	whole(n Whole)
	flag(on bool)
	tint(c Color)
	share(r Share)
	step(d Step)
	port(p Port)
	delta(d Delta)
	nothing
	neither
end 'Mixed'

union Wanted
	some(v Total)
	missing
	unknown
end 'Wanted'

union Both
	high(x Real)
	low(n Whole)
end 'Both'

union Alone
	only(v Total)
end 'Alone'

typealias Readings = Array with Reading

typealias Mixeds = Array with Mixed

// lint: accept W3001, the largest word and both empty cases must keep separate case indices
typealias Wanteds = Array with Wanted

typealias Boths = Array with Both

typealias Alones = Array with Alone

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function reading(r Reading) returns String
	return match r 'kind'
		value(n) gives "value {n}"
		sum(n) gives "sum {n}"
		missing gives "missing"
	end 'kind'
end 'reading'

function mixed(m Mixed) returns String
	return match m 'kind'
		real(x) gives "real {x}"
		whole(n) gives "whole {n}"
		flag(on) gives "flag {on}"
		tint(c) gives "tint {c.name}"
		share(r) gives "share {r}"
		step(d) gives "step {d}"
		port(p) gives "port {p}"
		delta(d) gives "delta {d}"
		nothing gives "nothing"
		neither gives "neither"
	end 'kind'
end 'mixed'

function readings()
	var list = Readings.filled(1000, value: Reading.missing)
	let before = HeapStats.threadAllocations()
	for i in 0 upto 1000 'fill'
		let v = match i mod 3 'which'
			0 gives Reading.value(1000)
			1 gives Reading.sum(u64.max)
			default gives Reading.missing
		end 'which'
		try list.set(i, value: v) otherwise panic("set")
	end 'fill'
	let made = since(before)
	var held = 0 as Tally
	for each in list 'read'
		match each 'kind'
			value(n) then held = try held + (1 if n == 1000 else 0) otherwise panic("tally")
			sum(n) then held = try held + (1 if n == u64.max else 0) otherwise panic("tally")
			missing then held = try held + 1 otherwise panic("tally")
		end 'kind'
	end 'read'
	let first = try list.get(0) otherwise panic("get")
	let second = try list.get(1) otherwise panic("get")
	let third = try list.get(2) otherwise panic("get")
	print("{made} {held}: {reading(first)}, {reading(second)}, {reading(third)}\n")
	print("{first.ordinal} {second.ordinal} {third.ordinal} {first.name} {second.name} {third.name}\n")
end 'readings'

function mixeds()
	var list = Mixeds.filled(10, value: Mixed.neither)
	let before = HeapStats.threadAllocations()
	try list.set(0, value: Mixed.real(-2.5)) otherwise panic("set")
	try list.set(1, value: Mixed.whole(i64.max)) otherwise panic("set")
	try list.set(2, value: Mixed.flag(true)) otherwise panic("set")
	try list.set(3, value: Mixed.tint(Color.blue)) otherwise panic("set")
	try list.set(4, value: Mixed.share(-0.5)) otherwise panic("set")
	try list.set(5, value: Mixed.step(-3)) otherwise panic("set")
	try list.set(6, value: Mixed.port(65535)) otherwise panic("set")
	try list.set(7, value: Mixed.delta(i64.min)) otherwise panic("set")
	try list.set(8, value: Mixed.nothing) otherwise panic("set")
	let made = since(before)
	print("{made}\n")
	for each in list 'read'
		print("{each.ordinal} {mixed(each)}\n")
	end 'read'
end 'mixeds'

function others()
	let before = HeapStats.threadAllocations()
	var wanted = Wanted.some(u64.max)
	var both = Both.high(1.5)
	let alone = Alone.only(12345678901234)
	let made = since(before)
	var ws = Wanteds.create(0)
	ws.push(wanted)
	ws.push(Wanted.missing)
	ws.push(Wanted.unknown)
	var bs = Boths.create(0)
	bs.push(both)
	bs.push(Both.low(7))
	var ones = Alones.create(0)
	ones.push(alone)
	wanted = Wanted.unknown
	both = Both.low(9)
	for w in ws 'wanted'
		match w 'kind'
			some(v) then print("some {v}\n")
			missing then print("missing\n")
			unknown then print("unknown\n")
		end 'kind'
	end 'wanted'
	for b in bs 'both'
		match b 'kind'
			high(x) then print("high {x}\n")
			low(n) then print("low {n}\n")
		end 'kind'
	end 'both'
	for a in ones 'alone'
		match a 'kind'
			only(v) then print("only {v}\n")
		end 'kind'
	end 'alone'
	print("{made} {wanted.name} {both.name}\n")
end 'others'

function main() returns ExitCode
	readings()
	mixeds()
	others()
	return 0
end 'main'
```
```stdout
0 1000: value 1000, sum 18446744073709551615, missing
0 1 2 value sum missing
0
0 real -2.5
1 whole 9223372036854775807
2 flag true
3 tint blue
4 share -0.5
5 step -3
6 port 65535
7 delta -9223372036854775808
8 nothing
9 neither
some 18446744073709551615
missing
unknown
high 1.5
low 7
only 12345678901234
0 unknown low
```
```exitcode
0
```

<!-- test: a-union-of-numbers-of-many-cases-is-held-wherever-a-value-is -->
Such a union is the same value as a constant of the module and in a constant array, as a variable, a parameter, a result, an element, a field, a map's value, a tuple's element, a capture and a generic argument, and a method that changes its `self` changes it where it lies.
```maxon
// native-only: heapCounts
typealias Level = int(0 to 1000)

typealias Total = int(0 to u64.max)

typealias Step = int(-5 to 5)

typealias Real = float(-1000.0 to 1000.0)

typealias Share = float32(-8.0 to 8.0)

typealias Key = int(0 to 100)

union Reading
	value(n Level)
	sum(n Total)
	step(d Step)
	real(x Real)
	on(b bool)
	missing
	unknown

	function doubled(mutates self)
		match self 'own'
			value(mutates n) then n = try n * 2 as Level otherwise panic("big")
			sum(mutates n) then n = try n - 1 otherwise 0
			step(mutates d) then d = -2
			real(mutates x) then x = 0.5
			on(mutates b) then b = not b
			missing then return
			unknown then return
		end 'own'
	end 'doubled'
end 'Reading'

union Maybe uses T
	some(v T)
	never
	none
end 'Maybe'

typealias MaybeTotal = Maybe with Total

typealias Readings = Array with Reading

typealias ByKey = Map with (Key, Reading)

typealias Read = function() returns String

let highest = Reading.sum(u64.max)

let lowest = Reading.step(-5)

let half = Reading.real(0.5)

let gone = Reading.unknown

let table = [Reading.value(7), Reading.on(true), Reading.missing, Reading.step(-1)]

type Holder
	export var reading as Reading
	export var maybe as MaybeTotal

	static function make(consumes reading Reading) returns Self
		return Self{reading: reading, maybe: MaybeTotal.none}
	end 'make'
end 'Holder'

function shown(r Reading) returns String
	return match r 'kind'
		value(n) gives "value {n}"
		sum(n) gives "sum {n}"
		step(d) gives "step {d}"
		real(x) gives "real {x}"
		on(b) gives "on {b}"
		missing gives "missing"
		unknown gives "unknown"
	end 'kind'
end 'shown'

function made(which Key) returns Reading
	return match which 'which'
		0 gives Reading.value(3)
		1 gives Reading.sum(u64.max)
		2 gives Reading.step(-3)
		3 gives Reading.real(-1.5)
		4 gives Reading.on(false)
		5 gives Reading.missing
		default gives Reading.unknown
	end 'which'
end 'made'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function constants()
	print("{shown(highest)}, {shown(lowest)}, {shown(half)}, {shown(gone)}\n")
	for each in table 'table'
		print("{shown(each)}; ")
	end 'table'
	print("\n")
end 'constants'

function holders()
	var list = Readings.filled(7, value: Reading.missing)
	var map = ByKey.create()
	map.upsert(1, value: Reading.missing)
	var holder = Holder.make(Reading.missing)
	let before = HeapStats.threadAllocations()
	var local = Reading.value(9)
	for i in 0 upto 7 'fill'
		try list.set(i, value: made(i as Key)) otherwise panic("set")
	end 'fill'
	map.upsert(1, value: Reading.sum(5))
	holder.reading = Reading.step(4)
	holder.maybe = MaybeTotal.some(u64.max)
	let pair = (Reading.real(2.5), Reading.on(true))
	let copied = local.clone()
	local.doubled()
	holder.reading.doubled()
	let count = since(before)
	print("{count} {shown(local)} {shown(copied)} {shown(holder.reading)}\n")
	for each in list 'read'
		var changed = each.clone()
		changed.doubled()
		print("{shown(each)}>{shown(changed)}; ")
	end 'read'
	print("\n")
	let found = try map.get(1) otherwise Reading.unknown
	match holder.maybe 'maybe'
		some(v) then print("{shown(found)} {shown(pair.0)} {shown(pair.1)} some {v}\n")
		never then print("never\n")
		none then print("none\n")
	end 'maybe'
	let read = function() gives "{shown(local)}, {shown(copied)}"
	print("{read()}\n")
end 'holders'

function main() returns ExitCode
	constants()
	holders()
	return 0
end 'main'
```
```stdout
sum 18446744073709551615, step -5, real 0.5, unknown
value 7; on true; missing; step -1; 
0 value 18 value 9 step -2
value 3>value 6; sum 18446744073709551615>sum 18446744073709551614; step -3>step -2; real -1.5>real 0.5; on false>on true; missing>missing; unknown>unknown; 
sum 5 real 2.5 on true some 18446744073709551615
value 18, value 9
```
```exitcode
0
```

<!-- test: a-union-of-numbers-crosses-to-another-green-thread -->
Such a union is a message and its reply, and is changed by a coroutine that yields before it writes the payload it is lent.
```maxon
typealias Level = int(0 to 1000)

typealias Total = int(0 to u64.max)

typealias Step = int(-5 to 5)

typealias Real = float(-1000.0 to 1000.0)

typealias Share = float32(-8.0 to 8.0)

typealias Key = int(0 to 100)

union Reading
	value(n Level)
	sum(n Total)
	step(d Step)
	real(x Real)
	on(b bool)
	missing
	unknown

	function doubled(mutates self)
		match self 'own'
			value(mutates n) then n = try n * 2 as Level otherwise panic("big")
			sum(mutates n) then n = try n - 1 otherwise 0
			step(mutates d) then d = -2
			real(mutates x) then x = 0.5
			on(mutates b) then b = not b
			missing then return
			unknown then return
		end 'own'
	end 'doubled'
end 'Reading'

service Keeper has stopPolicy Drain
	var held as Reading

	static function create() returns Self
		return Self{held: Reading.missing}
	end 'create'

	export function swap(mutates self, consumes r Reading) returns Reading
		let was = self.held.clone()
		self.held = r
		return was
	end 'swap'
end 'Keeper'

function shown(r Reading) returns String
	return match r 'kind'
		value(n) gives "value {n}"
		sum(n) gives "sum {n}"
		step(d) gives "step {d}"
		real(x) gives "real {x}"
		on(b) gives "on {b}"
		missing gives "missing"
		unknown gives "unknown"
	end 'kind'
end 'shown'

function later(mutates d Step)
	Scheduler.yield()
	d = 4
end 'later'

function lentToACoroutine()
	var reading = Reading.step(-2)
	match reading 'awaited'
		step(mutates d) then await async later(d)
		value(_) then return
		sum(_) then return
		real(_) then return
		on(_) then return
		missing then return
		unknown then return
	end 'awaited'
	print("{shown(reading)}\n")
end 'lentToACoroutine'

function messages()
	let keeper = spawn Keeper.create()
	let first = try await keeper.swap(Reading.sum(u64.max)) otherwise panic("stopped")
	let second = try await keeper.swap(Reading.on(true)) otherwise panic("stopped")
	let third = try await keeper.swap(Reading.step(-4)) otherwise panic("stopped")
	let fourth = try await keeper.swap(Reading.real(1.25)) otherwise panic("stopped")
	let fifth = try await keeper.swap(Reading.missing) otherwise panic("stopped")
	print("{shown(first)}, {shown(second)}, {shown(third)}, {shown(fourth)}, {shown(fifth)}\n")
	keeper.stop()
end 'messages'

function main() returns ExitCode
	messages()
	lentToACoroutine()
	return 0
end 'main'
```
```stdout
missing, sum 18446744073709551615, on true, step -4, real 1.25
step 4
```
```exitcode
0
```

<!-- test: a-union-of-numbers-is-held-by-generic-code-an-interface-a-frozen-box-and-a-loop -->
Such a union is held by generic code at each instance, by an interface value, by a frozen box and by the iterations of a parallel loop. A union with a payload that owns something is still a box, which a number in it allocates.
```maxon
// native-only: heapCounts
typealias Total = int(0 to u64.max)

typealias Tally = int(0 to u64.max)

typealias Real = float(-1000.0 to 1000.0)

interface Named
	function label() returns String
end 'Named'

union Maybe uses T implements Named
	some(v T)
	never
	none

	function label() returns String
		return match self 'kind'
			some(_) gives "some"
			never gives "never"
			none gives "none"
		end 'kind'
	end 'label'
end 'Maybe'

union Number implements Named
	whole(n Total)
	part(x Real)
	nothing

	function label() returns String
		return match self 'kind'
			whole(n) gives "whole {n}"
			part(x) gives "part {x}"
			nothing gives "nothing"
		end 'kind'
	end 'label'
end 'Number'

union Owned
	name(s String)
	count(n Total)
	empty
end 'Owned'

typealias MaybeTotal = Maybe with Total

typealias MaybeReal = Maybe with Real

typealias Numbers = Array with Number

typealias Owneds = Array with Owned

typealias Step = function() returns String

typealias Labels = Array with Named

type Shelf uses T
	typealias Slot = Maybe with T
	typealias Slots = Array with Slot

	var slot as Maybe with T
	var slots as Slots

	static function make(x T) returns Self where T implements Copyable
		var slots = Slots.create(0)
		slots.push(Slot.some(x.clone()))
		slots.push(Slot.never)
		return Self{slot: Slot.some(x.clone()), slots: slots}
	end 'make'

	function show() returns String
		var out = self.slot.label()
		for each in self.slots 'each'
			out = "{out} {each.label()}"
		end 'each'
		return out
	end 'show'
end 'Shelf'

// lint: accept W3001, the generic slots hold the largest word alongside an empty case
typealias TotalShelf = Shelf with Total

type Box
	export var held as Number

	static function make(consumes held Number) returns Self
		return Self{held: held}
	end 'make'
end 'Box'

function wrap(x T) uses T returns Maybe with T where T implements Copyable
	return Maybe.some(x.clone())
end 'wrap'

function passed(n Number) returns Number
	return n.clone()
end 'passed'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function generics()
	let shelf = TotalShelf.make(u64.max)
	print("{shelf.show()}\n")
	match wrap(12345678901234) 'wrapped'
		some(v) then print("wrapped {v}\n")
		never then return
		none then return
	end 'wrapped'
	match wrap(-2.5) 'real'
		some(v) then print("wrapped {v}\n")
		never then return
		none then return
	end 'real'
end 'generics'

function interfaces()
	var labels = Labels.create(0)
	labels.push(Number.whole(5))
	labels.push(MaybeReal.some(1.5))
	labels.push(Number.nothing)
	labels.push(MaybeTotal.never)
	for each in labels 'each'
		print("{each.label()}; ")
	end 'each'
	print("\n")
end 'interfaces'

// A union with a payload that owns something is a box: a number in one allocates it.
function owned()
	var list = Owneds.filled(2, value: Owned.empty)
	let before = HeapStats.threadAllocations()
	try list.set(0, value: Owned.count(7)) otherwise panic("set")
	let counted = since(before)
	try list.set(1, value: Owned.name("a name the executable holds")) otherwise panic("set")
	let named = since(before)
	for each in list 'each'
		match each 'kind'
			name(s) then print("name {s}; ")
			count(n) then print("count {n}; ")
			empty then print("empty; ")
		end 'kind'
	end 'each'
	print("\n{counted} {named}\n")
end 'owned'

function frozen()
	let box = freeze(Box.make(Number.part(0.125)))
	print("{box.held.label()}\n")
end 'frozen'

function parallelTotals() returns Tally
	var list = Numbers.create(0)
	for i in 0 upto 100 'fill'
		list.push(Number.whole(i as Total))
	end 'fill'
	var seen = Numbers.filled(100, value: Number.nothing)
	parallel (i, out) in seen.enumerated() 'copy'
		let each = try list.get(i as Count) otherwise panic("get")
		out = passed(each)
	end 'copy'
	var total = 0 as Tally
	for each in seen 'sum'
		match each 'kind'
			whole(n) then total = try total + (n as Tally) otherwise panic("big")
			part(_) then panic("part")
			nothing then panic("nothing")
		end 'kind'
	end 'sum'
	return total
end 'parallelTotals'

function captured()
	var n = Number.whole(1)
	let read = function() gives n.label()
	print("{read()} ")
	n = Number.part(2.0)
	let again = function() gives n.label()
	print("{again()}\n")
end 'captured'

function tuples() returns (Number, Maybe with Total)
	return (Number.part(-0.5), MaybeTotal.some(3))
end 'tuples'

function main() returns ExitCode
	generics()
	interfaces()
	owned()
	frozen()
	print("{parallelTotals()}\n")
	captured()
	let (a, b) = tuples()
	print("{a.label()} {b.label()} {passed(a).name}\n")
	return 0
end 'main'
```
```stdout
some some never
wrapped 12345678901234
wrapped -2.5
whole 5; some; nothing; never; 
count 7; name a name the executable holds; 
1 2
part 0.125
4950
whole 1 part 2.0
part -0.5 some part
```
```exitcode
0
```

<!-- test: a-payload-of-every-width-lent-from-a-union-of-numbers-is-changed-there -->
A payload lent to be changed is written at the start of the union in the bytes of its own type, and reads back at that type: a signed number of one byte, a `bool`, an enum, a `float32` and a word alike, whether the call that is lent it returns or throws.
```maxon
// native-only: heapCounts
typealias Total = int(0 to u64.max)

typealias Wide = int(i64.min to i64.max)

typealias Step = int(-5 to 5)

typealias Byte8 = int(0 to 255)

typealias Short = int(i16.min to i16.max)

typealias Int32 = int(i32.min to i32.max)

typealias Word32 = int(0 to u32.max)

typealias Real = float(-1000.0 to 1000.0)

typealias Share = float32(-8.0 to 8.0)

enum Color
	red
	green
	blue
end 'Color'

enum Oops implements Error
	bad
end 'Oops'

union Slot
	total(n Total)
	wide(w Wide)
	step(d Step)
	byte(b Byte8)
	short(s Short)
	int32(i Int32)
	word32(u Word32)
	real(x Real)
	share(r Share)
	flag(on bool)
	tint(c Color)
	vacant
end 'Slot'

typealias Slots = Array with Slot

function setTotal(mutates n Total)
	n = u64.max
end 'setTotal'

function setWide(mutates w Wide)
	w = i64.min
end 'setWide'

function setStep(mutates d Step)
	d = 5
end 'setStep'

function lowerStep(mutates d Step)
	d = -5
end 'lowerStep'

function setByte(mutates b Byte8)
	b = 200
end 'setByte'

function setShort(mutates s Short)
	s = -300
end 'setShort'

function setInt32(mutates i Int32)
	i = i32.min
end 'setInt32'

function setWord32(mutates u Word32)
	u = u32.max
end 'setWord32'

function setReal(mutates x Real)
	x = -0.25
end 'setReal'

function setShare(mutates r Share)
	r = -1.5
end 'setShare'

function setFlag(mutates on bool)
	on = not on
end 'setFlag'

function setColor(mutates c Color)
	c = Color.blue
end 'setColor'

function stepThenThrow(mutates d Step) throws Oops
	d = 3
	throw Oops.bad
end 'stepThenThrow'

function shown(s Slot) returns String
	return match s 'kind'
		total(n) gives "total {n}"
		wide(w) gives "wide {w}"
		step(d) gives "step {d}"
		byte(b) gives "byte {b}"
		short(s2) gives "short {s2}"
		int32(i) gives "int32 {i}"
		word32(u) gives "word32 {u}"
		real(x) gives "real {x}"
		share(r) gives "share {r}"
		flag(on) gives "flag {on}"
		tint(c) gives "tint {c.name}"
		vacant gives "vacant"
	end 'kind'
end 'shown'

function change(mutates slot Slot)
	match slot 'slot'
		total(mutates n) then setTotal(n)
		wide(mutates w) then setWide(w)
		step(mutates d) then setStep(d)
		byte(mutates b) then setByte(b)
		short(mutates s) then setShort(s)
		int32(mutates i) then setInt32(i)
		word32(mutates u) then setWord32(u)
		real(mutates x) then setReal(x)
		share(mutates r) then setShare(r)
		flag(mutates on) then setFlag(on)
		tint(mutates c) then setColor(c)
		vacant then return
	end 'slot'
end 'change'

function twice(mutates slot Slot)
	match slot 'slot'
		step(mutates d) then lowerThenSet(d)
		total(_) then return
		wide(_) then return
		byte(_) then return
		short(_) then return
		int32(_) then return
		word32(_) then return
		real(_) then return
		share(_) then return
		flag(_) then return
		tint(_) then return
		vacant then return
	end 'slot'
end 'twice'

function lowerThenSet(mutates d Step)
	lowerStep(d)
	print("inside {d} ")
	setStep(d)
	print("then {d}\n")
end 'lowerThenSet'

function failing(mutates slot Slot) throws Oops
	match slot 'slot'
		step(mutates d) then try stepThenThrow(d)
		total(_) then return
		wide(_) then return
		byte(_) then return
		short(_) then return
		int32(_) then return
		word32(_) then return
		real(_) then return
		share(_) then return
		flag(_) then return
		tint(_) then return
		vacant then return
	end 'slot'
end 'failing'

// trade exchanges a payload of each of three widths where the union holds it.
function trade(mutates slot Slot)
	match slot 'slot'
		total(mutates n) then print("was {exchange(n, value: u64.max)} ")
		step(mutates d) then print("was {exchange(d, value: -5)} ")
		share(mutates r) then print("was {exchange(r, value: 1.5)} ")
		wide(_) then return
		byte(_) then return
		short(_) then return
		int32(_) then return
		word32(_) then return
		real(_) then return
		flag(_) then return
		tint(_) then return
		vacant then return
	end 'slot'
end 'trade'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function main() returns ExitCode
	var slots = Slots.create(0)
	slots.push(Slot.total(1))
	slots.push(Slot.wide(1))
	slots.push(Slot.step(-1))
	slots.push(Slot.byte(1))
	slots.push(Slot.short(-1))
	slots.push(Slot.int32(-1))
	slots.push(Slot.word32(1))
	slots.push(Slot.real(1.0))
	slots.push(Slot.share(1.0))
	slots.push(Slot.flag(false))
	slots.push(Slot.tint(Color.red))
	slots.push(Slot.vacant)
	let before = HeapStats.threadAllocations()
	for mutates s in slots 'each'
		change(s)
	end 'each'
	print("{since(before)}\n")
	for each in slots 'read'
		print("{shown(each)}\n")
		var copy = each.clone()
		change(copy)
		print("{shown(copy)}\n")
	end 'read'

	var local = Slot.step(-1)
	change(local)
	print("{shown(local)} {local.ordinal}\n")
	var negative = Slot.step(-2)
	twice(negative)
	print("{shown(negative)}\n")
	var thrown = Slot.step(-2)
	try failing(thrown) otherwise (e) 'failed'
		print("{e.name} ")
	end 'failed'
	print("{shown(thrown)}\n")
	var byHand = Slot.short(-1)
	match byHand 'byHand'
		short(mutates s) then setShort(s)
		total(_) then return 1
		wide(_) then return 1
		byte(_) then return 1
		step(_) then return 1
		int32(_) then return 1
		word32(_) then return 1
		real(_) then return 1
		share(_) then return 1
		flag(_) then return 1
		tint(_) then return 1
		vacant then return 1
	end 'byHand'
	print("{shown(byHand)}\n")
	var traded = Slots.create(0)
	traded.push(Slot.total(7))
	traded.push(Slot.step(-3))
	traded.push(Slot.share(-2.5))
	for mutates s in traded 'trade'
		trade(s)
		print("{shown(s)}\n")
	end 'trade'
	return 0
end 'main'
```
```stdout
0
total 18446744073709551615
total 18446744073709551615
wide -9223372036854775808
wide -9223372036854775808
step 5
step 5
byte 200
byte 200
short -300
short -300
int32 -2147483648
int32 -2147483648
word32 4294967295
word32 4294967295
real -0.25
real -0.25
share -1.5
share -1.5
flag true
flag false
tint blue
tint blue
vacant
vacant
step 5 2
inside -5 then 5
step 5
bad step 3
short -300
was 7 total 18446744073709551615
was -3 step -5
was -2.5 share 1.5
```
```exitcode
0
```

<!-- test: a-thrown-union-of-numbers-allocates-for-a-number-alone -->
A thrown union of this kind is a box while it is thrown: a case without a payload is a box the executable holds, so throwing it, catching it and throwing it again allocate nothing, and a case with a number allocates the box each time it is thrown.
```maxon
// native-only: heapCounts
typealias Total = int(0 to u64.max)

typealias Step = int(-5 to 5)

typealias Real = float(-1000.0 to 1000.0)

typealias Which = int(0 to 100)

typealias Tally = int(0 to u64.max)

union Failure implements Error
	first
	big(n Total)
	second
	small(d Step)
	close(x Real)
	third
end 'Failure'

union Never implements Error
	left(n Total)
	right(x Real)
end 'Never'

function fail(which Which) throws Failure
	match which 'which'
		0 then throw Failure.first
		1 then throw Failure.big(u64.max)
		2 then throw Failure.second
		3 then throw Failure.small(-4)
		4 then throw Failure.close(-2.5)
		5 then throw Failure.third
		6 then throw Failure.big(0)
		default then return
	end 'which'
end 'fail'

function rethrow(which Which) throws Failure
	try fail(which) otherwise (e) 'caught'
		throw e
	end 'caught'
end 'rethrow'

function passes(which Which) throws Failure
	try rethrow(which)
end 'passes'

function throwHeld(e Failure) throws Failure
	throw e.clone()
end 'throwHeld'

function plain(which Which) throws Never
	if which == 0 'zero'
		throw Never.left(7)
	end 'zero'
	throw Never.right(0.5)
end 'plain'

function shown(e Failure) returns String
	return match e 'why'
		first gives "first"
		big(n) gives "big {n}"
		second gives "second"
		small(d) gives "small {d}"
		close(x) gives "close {x}"
		third gives "third"
	end 'why'
end 'shown'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function main() returns ExitCode
	for which in 0 upto 8 'cases'
		var said = "none"
		let before = HeapStats.threadAllocations()
		let freed = HeapStats.threadFrees()
		try passes(which as Which) otherwise (e) 'caught'
			said = shown(e)
		end 'caught'
		let made = since(before)
		let dropped = try HeapStats.threadFrees() - freed otherwise panic("a counter only rises")
		print("{which} {said} {made} {dropped}\n")
	end 'cases'

	let before = HeapStats.threadAllocations()
	var tally = 0 as Tally
	for i in 0 upto 1000 'many'
		let which = match i mod 3 'pick'
			0 gives 0 as Which
			1 gives 2 as Which
			default gives 5 as Which
		end 'pick'
		try passes(which) otherwise (e) 'empty'
			match e 'why'
				first or
				second or
				third then tally = try tally + 1 otherwise panic("tally")
				big(_) then panic("a value")
				small(_) then panic("a value")
				close(_) then panic("a value")
			end 'why'
		end 'empty'
		try passes(which) otherwise ignore
	end 'many'
	print("{since(before)} {tally}\n")

	try throwHeld(Failure.second) otherwise (e) 'held'
		print("{shown(e)}\n")
	end 'held'
	try throwHeld(Failure.big(3)) otherwise (e) 'heldBig'
		print("{shown(e)}\n")
	end 'heldBig'
	for which in 0 upto 2 'plain'
		try plain(which as Which) otherwise (e) 'never'
			match e 'why'
				left(n) then print("left {n}\n")
				right(x) then print("right {x}\n")
			end 'why'
		end 'never'
	end 'plain'
	var kept = Failure.first
	try fail(1) otherwise (e) 'keep'
		kept = e
	end 'keep'
	print("{shown(kept)} {kept.name} {kept.ordinal}\n")
	return 0
end 'main'
```
```stdout
0 first 0 0
1 big 18446744073709551615 3 2
2 second 0 0
3 small -4 2 2
4 close -2.5 3 3
5 third 0 0
6 big 0 2 2
7 none 0 0
0 1000
second
big 3
left 7
right 0.5
big 18446744073709551615 big 1
```
```exitcode
0
```

<!-- test: a-union-of-numbers-fails-a-parallel-loop-and-an-awaited-call -->
Such a union is the error a parallel loop fails with, the lowest iteration's, and the error an awaited call gives.
```maxon
// native-only: heapCounts
typealias Total = int(0 to u64.max)

typealias Tally = int(0 to u64.max)

union Bad implements Error
	low
	at(n Total)
	high
end 'Bad'

typealias Totals = Array with Total

function check(i Total) returns Total throws Bad
	if i == 30 'thirty'
		throw Bad.low
	end 'thirty'
	if i == 60 'sixty'
		throw Bad.at(i)
	end 'sixty'
	if i == 90 'ninety'
		throw Bad.high
	end 'ninety'
	return i
end 'check'

function shown(e Bad) returns String
	return match e 'why'
		low gives "low"
		at(n) gives "at {n}"
		high gives "high"
	end 'why'
end 'shown'

function loop(from Total) throws Bad
	var out = Totals.filled(20, value: 0)
	parallel (i, each) in out.enumerated() 'each'
		each = try check(try from + (i as Total) otherwise 0)
	end 'each'
	print("all {out.count()} ")
end 'loop'

function started(i Total) returns Total throws Bad
	Scheduler.yield()
	return try check(i)
end 'started'

function awaited(i Total) returns String
	let p = async started(i)
	let v = try await p otherwise (e) 'failed'
		return shown(e)
	end 'failed'
	return "{v}"
end 'awaited'

function main() returns ExitCode
	for from in [20 as Total, 50, 80, 0] 'loops'
		try loop(from) otherwise (e) 'caught'
			print("{shown(e)} ")
		end 'caught'
	end 'loops'
	print("\n{awaited(1)} {awaited(30)} {awaited(60)} {awaited(90)}\n")
	return 0
end 'main'
```
```stdout
low at 60 high all 20 
1 low at 60 high
```
```exitcode
0
```

<!-- test: a-union-of-more-than-256-cases-with-one-number-is-held-in-place -->
A union of three hundred cases, one of which carries a number of a word, is the number and the case's index: storing its values allocates nothing, and each case past the 256th is told apart, read and thrown.
```maxon
// native-only: heapCounts
typealias Total = int(0 to u64.max)

typealias Tally = int(0 to u64.max)

union Code implements Error
	c0
	c1
	c2
	c3
	c4
	c5
	c6
	c7
	c8
	c9
	c10
	c11
	c12
	c13
	c14
	c15
	c16
	c17
	c18
	c19
	c20
	c21
	c22
	c23
	c24
	c25
	c26
	c27
	c28
	c29
	c30
	c31
	c32
	c33
	c34
	c35
	c36
	c37
	c38
	c39
	c40
	c41
	c42
	c43
	c44
	c45
	c46
	c47
	c48
	c49
	c50
	c51
	c52
	c53
	c54
	c55
	c56
	c57
	c58
	c59
	c60
	c61
	c62
	c63
	c64
	c65
	c66
	c67
	c68
	c69
	c70
	c71
	c72
	c73
	c74
	c75
	c76
	c77
	c78
	c79
	c80
	c81
	c82
	c83
	c84
	c85
	c86
	c87
	c88
	c89
	c90
	c91
	c92
	c93
	c94
	c95
	c96
	c97
	c98
	c99
	c100
	c101
	c102
	c103
	c104
	c105
	c106
	c107
	c108
	c109
	c110
	c111
	c112
	c113
	c114
	c115
	c116
	c117
	c118
	c119
	c120
	c121
	c122
	c123
	c124
	c125
	c126
	c127
	c128
	c129
	c130
	c131
	c132
	c133
	c134
	c135
	c136
	c137
	c138
	c139
	c140
	c141
	c142
	c143
	c144
	c145
	c146
	c147
	c148
	c149
	c150
	c151
	c152
	c153
	c154
	c155
	c156
	c157
	c158
	c159
	c160
	c161
	c162
	c163
	c164
	c165
	c166
	c167
	c168
	c169
	c170
	c171
	c172
	c173
	c174
	c175
	c176
	c177
	c178
	c179
	c180
	c181
	c182
	c183
	c184
	c185
	c186
	c187
	c188
	c189
	c190
	c191
	c192
	c193
	c194
	c195
	c196
	c197
	c198
	c199
	c200
	c201
	c202
	c203
	c204
	c205
	c206
	c207
	c208
	c209
	c210
	c211
	c212
	c213
	c214
	c215
	c216
	c217
	c218
	c219
	c220
	c221
	c222
	c223
	c224
	c225
	c226
	c227
	c228
	c229
	c230
	c231
	c232
	c233
	c234
	c235
	c236
	c237
	c238
	c239
	c240
	c241
	c242
	c243
	c244
	c245
	c246
	c247
	c248
	c249
	c250
	c251
	c252
	c253
	c254
	c255
	c256
	c257
	c258
	c259
	c260
	c261
	c262
	c263
	c264
	c265
	c266
	c267
	c268
	c269
	big(n Total)
	c271
	c272
	c273
	c274
	c275
	c276
	c277
	c278
	c279
	c280
	c281
	c282
	c283
	c284
	c285
	c286
	c287
	c288
	c289
	c290
	c291
	c292
	c293
	c294
	c295
	c296
	c297
	c298
	c299
end 'Code'

// lint: accept W3001, the full word forces a separate index for cases beyond one byte
typealias Codes = Array with Code

function number(c Code) returns Tally
	return match c 'kind'
		big(n) gives n
		c0 gives 0
		c1 gives 1
		c2 gives 2
		c3 gives 3
		c4 gives 4
		c5 gives 5
		c6 gives 6
		c7 gives 7
		c8 gives 8
		c9 gives 9
		c10 gives 10
		c11 gives 11
		c12 gives 12
		c13 gives 13
		c14 gives 14
		c15 gives 15
		c16 gives 16
		c17 gives 17
		c18 gives 18
		c19 gives 19
		c20 gives 20
		c21 gives 21
		c22 gives 22
		c23 gives 23
		c24 gives 24
		c25 gives 25
		c26 gives 26
		c27 gives 27
		c28 gives 28
		c29 gives 29
		c30 gives 30
		c31 gives 31
		c32 gives 32
		c33 gives 33
		c34 gives 34
		c35 gives 35
		c36 gives 36
		c37 gives 37
		c38 gives 38
		c39 gives 39
		c40 gives 40
		c41 gives 41
		c42 gives 42
		c43 gives 43
		c44 gives 44
		c45 gives 45
		c46 gives 46
		c47 gives 47
		c48 gives 48
		c49 gives 49
		c50 gives 50
		c51 gives 51
		c52 gives 52
		c53 gives 53
		c54 gives 54
		c55 gives 55
		c56 gives 56
		c57 gives 57
		c58 gives 58
		c59 gives 59
		c60 gives 60
		c61 gives 61
		c62 gives 62
		c63 gives 63
		c64 gives 64
		c65 gives 65
		c66 gives 66
		c67 gives 67
		c68 gives 68
		c69 gives 69
		c70 gives 70
		c71 gives 71
		c72 gives 72
		c73 gives 73
		c74 gives 74
		c75 gives 75
		c76 gives 76
		c77 gives 77
		c78 gives 78
		c79 gives 79
		c80 gives 80
		c81 gives 81
		c82 gives 82
		c83 gives 83
		c84 gives 84
		c85 gives 85
		c86 gives 86
		c87 gives 87
		c88 gives 88
		c89 gives 89
		c90 gives 90
		c91 gives 91
		c92 gives 92
		c93 gives 93
		c94 gives 94
		c95 gives 95
		c96 gives 96
		c97 gives 97
		c98 gives 98
		c99 gives 99
		c100 gives 100
		c101 gives 101
		c102 gives 102
		c103 gives 103
		c104 gives 104
		c105 gives 105
		c106 gives 106
		c107 gives 107
		c108 gives 108
		c109 gives 109
		c110 gives 110
		c111 gives 111
		c112 gives 112
		c113 gives 113
		c114 gives 114
		c115 gives 115
		c116 gives 116
		c117 gives 117
		c118 gives 118
		c119 gives 119
		c120 gives 120
		c121 gives 121
		c122 gives 122
		c123 gives 123
		c124 gives 124
		c125 gives 125
		c126 gives 126
		c127 gives 127
		c128 gives 128
		c129 gives 129
		c130 gives 130
		c131 gives 131
		c132 gives 132
		c133 gives 133
		c134 gives 134
		c135 gives 135
		c136 gives 136
		c137 gives 137
		c138 gives 138
		c139 gives 139
		c140 gives 140
		c141 gives 141
		c142 gives 142
		c143 gives 143
		c144 gives 144
		c145 gives 145
		c146 gives 146
		c147 gives 147
		c148 gives 148
		c149 gives 149
		c150 gives 150
		c151 gives 151
		c152 gives 152
		c153 gives 153
		c154 gives 154
		c155 gives 155
		c156 gives 156
		c157 gives 157
		c158 gives 158
		c159 gives 159
		c160 gives 160
		c161 gives 161
		c162 gives 162
		c163 gives 163
		c164 gives 164
		c165 gives 165
		c166 gives 166
		c167 gives 167
		c168 gives 168
		c169 gives 169
		c170 gives 170
		c171 gives 171
		c172 gives 172
		c173 gives 173
		c174 gives 174
		c175 gives 175
		c176 gives 176
		c177 gives 177
		c178 gives 178
		c179 gives 179
		c180 gives 180
		c181 gives 181
		c182 gives 182
		c183 gives 183
		c184 gives 184
		c185 gives 185
		c186 gives 186
		c187 gives 187
		c188 gives 188
		c189 gives 189
		c190 gives 190
		c191 gives 191
		c192 gives 192
		c193 gives 193
		c194 gives 194
		c195 gives 195
		c196 gives 196
		c197 gives 197
		c198 gives 198
		c199 gives 199
		c200 gives 200
		c201 gives 201
		c202 gives 202
		c203 gives 203
		c204 gives 204
		c205 gives 205
		c206 gives 206
		c207 gives 207
		c208 gives 208
		c209 gives 209
		c210 gives 210
		c211 gives 211
		c212 gives 212
		c213 gives 213
		c214 gives 214
		c215 gives 215
		c216 gives 216
		c217 gives 217
		c218 gives 218
		c219 gives 219
		c220 gives 220
		c221 gives 221
		c222 gives 222
		c223 gives 223
		c224 gives 224
		c225 gives 225
		c226 gives 226
		c227 gives 227
		c228 gives 228
		c229 gives 229
		c230 gives 230
		c231 gives 231
		c232 gives 232
		c233 gives 233
		c234 gives 234
		c235 gives 235
		c236 gives 236
		c237 gives 237
		c238 gives 238
		c239 gives 239
		c240 gives 240
		c241 gives 241
		c242 gives 242
		c243 gives 243
		c244 gives 244
		c245 gives 245
		c246 gives 246
		c247 gives 247
		c248 gives 248
		c249 gives 249
		c250 gives 250
		c251 gives 251
		c252 gives 252
		c253 gives 253
		c254 gives 254
		c255 gives 255
		c256 gives 256
		c257 gives 257
		c258 gives 258
		c259 gives 259
		c260 gives 260
		c261 gives 261
		c262 gives 262
		c263 gives 263
		c264 gives 264
		c265 gives 265
		c266 gives 266
		c267 gives 267
		c268 gives 268
		c269 gives 269
		c271 gives 271
		c272 gives 272
		c273 gives 273
		c274 gives 274
		c275 gives 275
		c276 gives 276
		c277 gives 277
		c278 gives 278
		c279 gives 279
		c280 gives 280
		c281 gives 281
		c282 gives 282
		c283 gives 283
		c284 gives 284
		c285 gives 285
		c286 gives 286
		c287 gives 287
		c288 gives 288
		c289 gives 289
		c290 gives 290
		c291 gives 291
		c292 gives 292
		c293 gives 293
		c294 gives 294
		c295 gives 295
		c296 gives 296
		c297 gives 297
		c298 gives 298
		c299 gives 299
	end 'kind'
end 'number'

function fail(which Tally) throws Code
	match which 'which'
		0 then throw Code.c0
		1 then throw Code.c299
		2 then throw Code.c256
		3 then throw Code.big(u64.max)
		default then return
	end 'which'
end 'fail'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function main() returns ExitCode
	var list = Codes.filled(4, value: Code.c1)
	let before = HeapStats.threadAllocations()
	try list.set(0, value: Code.c299) otherwise panic("set")
	try list.set(1, value: Code.big(18446744073709551000)) otherwise panic("set")
	try list.set(2, value: Code.c271) otherwise panic("set")
	print("{since(before)}\n")
	for each in list 'read'
		print("{each.ordinal} {each.name} {number(each)}\n")
	end 'read'
	for which in 0 upto 4 'thrown'
		let thrownBefore = HeapStats.threadAllocations()
		var at = 0 as Tally
		var named = 0 as Tally
		try fail(which) otherwise (e) 'caught'
			at = e.ordinal as Tally
			named = number(e)
		end 'caught'
		print("{at} {named} {since(thrownBefore)}\n")
	end 'thrown'
	return 0
end 'main'
```
```stdout
0
299 c299 299
270 big 18446744073709551000
271 c271 271
1 c1 1
0 0 0
299 299 0
256 256 0
270 18446744073709551615 1
```
```exitcode
0
```

<!-- test: a-union-of-one-number-and-empty-cases-is-stored-without-an-allocation -->
A union of any count of cases, one of which carries one number whose bytes have a spare pattern for each of the others, is that number alone: storing its values allocates nothing. The case that carries stands first, in the middle or last, over a `bool`, an enum, a signed and an unsigned integer and one of 8 bytes, whose spare words run on below 0; the values at the ends of a range lie beside the patterns; a union of one case is its number whatever the number; and more empty cases than a tagged word has keys change nothing.
```maxon
// native-only: heapCounts
typealias Level = int(0 to 1000)

typealias Step = int(-5 to 5)

typealias Digit = int(1 to 255)

typealias Snug = int(0 to 253)

typealias Whole = int(0 to i64.max)

typealias AboveFive = int(5 to i64.max)

typealias Share = float32(-8.0 to 8.0)

typealias Real = float(-1000.0 to 1000.0)

typealias Tally = int(0 to u64.max)

enum Color
	red
	green
	blue
end 'Color'

union Leading
	value(n Level)
	missing
	unknown
end 'Leading'

union Middle
	low
	step(d Step)
	high
	top
end 'Middle'

union Trailing
	no
	maybe
	flag(on bool)
end 'Trailing'

union Tinted
	plain
	tint(c Color)
	clear
end 'Tinted'

union Counted
	before
	count(n Whole)
	after
	later
end 'Counted'

// The words below a number of 8 bytes whose least value is above 0 run through 0 into the words below it.
union Over
	e0
	e1
	e2
	e3
	e4
	e5
	e6
	big(n AboveFive)
	e7
	e8
end 'Over'

union Full
	zero
	byte(n Snug)
	one
end 'Full'

union Digits
	digit(d Digit)
	none
end 'Digits'

union OneLevel
	only(n Level)
end 'OneLevel'

union OneShare
	share(r Share)
end 'OneShare'

union OneReal
	real(x Real)
end 'OneReal'

union OneTotal
	total(n Tally)
end 'OneTotal'

typealias Leadings = Array with Leading

typealias Middles = Array with Middle

typealias Trailings = Array with Trailing

typealias Tinteds = Array with Tinted

typealias Counteds = Array with Counted

typealias Overs = Array with Over

typealias Fulls = Array with Full

typealias Digitses = Array with Digits

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function leading(r Leading) returns String
	return match r 'kind'
		value(n) gives "value {n}"
		missing gives "missing"
		unknown gives "unknown"
	end 'kind'
end 'leading'

function middle(r Middle) returns String
	return match r 'kind'
		low gives "low"
		step(d) gives "step {d}"
		high gives "high"
		top gives "top"
	end 'kind'
end 'middle'

function trailing(r Trailing) returns String
	return match r 'kind'
		no gives "no"
		maybe gives "maybe"
		flag(on) gives "flag {on}"
	end 'kind'
end 'trailing'

function tinted(r Tinted) returns String
	return match r 'kind'
		plain gives "plain"
		tint(c) gives "tint {c.name}"
		clear gives "clear"
	end 'kind'
end 'tinted'

function counted(r Counted) returns String
	return match r 'kind'
		before gives "before"
		count(n) gives "count {n}"
		after gives "after"
		later gives "later"
	end 'kind'
end 'counted'

function over(r Over) returns String
	return match r 'kind'
		e0 or
		e1 or
		e2 or
		e3 or
		e4 or
		e5 or
		e6 or
		e7 or
		e8 gives r.name
		big(n) gives "big {n}"
	end 'kind'
end 'over'

function full(r Full) returns String
	return match r 'kind'
		zero gives "zero"
		byte(n) gives "byte {n}"
		one gives "one"
	end 'kind'
end 'full'

function digits(r Digits) returns String
	return match r 'kind'
		digit(d) gives "digit {d}"
		none gives "none"
	end 'kind'
end 'digits'

// Each of these asks only whether the value carries the number.
function levelOr(r Leading) returns Level
	return match r 'kind'
		value(n) gives n
		missing or
		unknown gives 0
	end 'kind'
end 'levelOr'

function isEmpty(r Middle) returns bool
	return match r 'kind'
		low or
		high or
		top gives true
		step(_) gives false
	end 'kind'
end 'isEmpty'

function firsts()
	var a = Leadings.filled(6, value: Leading.missing)
	var b = Middles.filled(6, value: Middle.low)
	var c = Trailings.filled(4, value: Trailing.no)
	var d = Tinteds.filled(3, value: Tinted.plain)
	let before = HeapStats.threadAllocations()
	try a.set(0, value: Leading.value(0)) otherwise panic("set")
	try a.set(1, value: Leading.value(1000)) otherwise panic("set")
	try a.set(3, value: Leading.unknown) otherwise panic("set")
	try b.set(1, value: Middle.step(-5)) otherwise panic("set")
	try b.set(2, value: Middle.step(5)) otherwise panic("set")
	try b.set(3, value: Middle.high) otherwise panic("set")
	try b.set(4, value: Middle.top) otherwise panic("set")
	try c.set(1, value: Trailing.maybe) otherwise panic("set")
	try c.set(2, value: Trailing.flag(false)) otherwise panic("set")
	try c.set(3, value: Trailing.flag(true)) otherwise panic("set")
	try d.set(1, value: Tinted.tint(Color.blue)) otherwise panic("set")
	try d.set(2, value: Tinted.clear) otherwise panic("set")
	let made = since(before)
	print("{made}\n")
	for each in a 'leadings'
		print("{each.ordinal} {leading(each)} {levelOr(each)}; ")
	end 'leadings'
	print("\n")
	for each in b 'middles'
		print("{each.ordinal} {middle(each)} {isEmpty(each)}; ")
	end 'middles'
	print("\n")
	for each in c 'trailings'
		print("{each.ordinal} {trailing(each)}; ")
	end 'trailings'
	print("\n")
	for each in d 'tinteds'
		print("{each.ordinal} {tinted(each)} {each}; ")
	end 'tinteds'
	print("\n")
end 'firsts'

function wides()
	var a = Counteds.filled(5, value: Counted.before)
	var b = Overs.filled(12, value: Over.e0)
	let before = HeapStats.threadAllocations()
	try a.set(0, value: Counted.count(0)) otherwise panic("set")
	try a.set(1, value: Counted.count(i64.max)) otherwise panic("set")
	try a.set(3, value: Counted.after) otherwise panic("set")
	try a.set(4, value: Counted.later) otherwise panic("set")
	try b.set(1, value: Over.e1) otherwise panic("set")
	try b.set(2, value: Over.e2) otherwise panic("set")
	try b.set(3, value: Over.e3) otherwise panic("set")
	try b.set(4, value: Over.e4) otherwise panic("set")
	try b.set(5, value: Over.e5) otherwise panic("set")
	try b.set(6, value: Over.e6) otherwise panic("set")
	try b.set(7, value: Over.big(5)) otherwise panic("set")
	try b.set(8, value: Over.e7) otherwise panic("set")
	try b.set(9, value: Over.e8) otherwise panic("set")
	try b.set(10, value: Over.big(i64.max)) otherwise panic("set")
	let made = since(before)
	print("{made}\n")
	for each in a 'counteds'
		print("{each.ordinal} {counted(each)}; ")
	end 'counteds'
	print("\n")
	for each in b 'overs'
		print("{each.ordinal} {over(each)}; ")
	end 'overs'
	print("\n")
end 'wides'

function edges()
	var a = Fulls.filled(5, value: Full.zero)
	var b = Digitses.filled(3, value: Digits.none)
	let before = HeapStats.threadAllocations()
	try a.set(1, value: Full.byte(0)) otherwise panic("set")
	try a.set(2, value: Full.byte(253)) otherwise panic("set")
	try a.set(3, value: Full.one) otherwise panic("set")
	try b.set(0, value: Digits.digit(1)) otherwise panic("set")
	try b.set(1, value: Digits.digit(255)) otherwise panic("set")
	let made = since(before)
	print("{made}\n")
	for each in a 'fulls'
		print("{each.ordinal} {full(each)}; ")
	end 'fulls'
	print("\n")
	for each in b 'digitses'
		print("{each.ordinal} {digits(each)}; ")
	end 'digitses'
	print("\n")
end 'edges'

function alone()
	let before = HeapStats.threadAllocations()
	let level = OneLevel.only(1000)
	let share = OneShare.share(-0.5)
	let real = OneReal.real(-2.5)
	let total = OneTotal.total(u64.max)
	let named = try Leading.fromName("unknown") otherwise panic("a case of that name")
	let made = since(before)
	match level 'level'
		only(n) then print("{made} {level.ordinal} {level.name} {n}")
	end 'level'
	match share 'share'
		share(r) then print(" {r}")
	end 'share'
	match real 'real'
		real(x) then print(" {x}")
	end 'real'
	match total 'total'
		total(n) then print(" {n}")
	end 'total'
	print(" {leading(named)}\n")
end 'alone'

function main() returns ExitCode
	firsts()
	wides()
	edges()
	alone()
	return 0
end 'main'
```
```stdout
0
0 value 0 0; 0 value 1000 1000; 1 missing 0; 2 unknown 0; 1 missing 0; 1 missing 0; 
0 low true; 1 step -5 false; 1 step 5 false; 2 high true; 3 top true; 0 low true; 
0 no; 1 maybe; 2 flag false; 2 flag true; 
0 plain plain; 1 tint blue tint; 2 clear clear; 
0
1 count 0; 1 count 9223372036854775807; 0 before; 2 after; 3 later; 
0 e0; 1 e1; 2 e2; 3 e3; 4 e4; 5 e5; 6 e6; 7 big 5; 8 e7; 9 e8; 7 big 9223372036854775807; 0 e0; 
0
0 zero; 1 byte 0; 1 byte 253; 2 one; 0 zero; 
0 digit 1; 0 digit 255; 1 none; 
0 0 only 1000 -0.5 -2.5 18446744073709551615 unknown
```
```exitcode
0
```

<!-- test: a-union-of-one-number-and-empty-cases-is-held-wherever-a-value-is -->
Such a union is the same value as a constant of the module and in a constant array, as a variable, a parameter, a result, an element, a field, a map's value, a tuple's element, a capture and a generic argument, and a method that changes its `self` changes it where it lies.
```maxon
// native-only: heapCounts
typealias Level = int(0 to 1000)

typealias Step = int(-5 to 5)

typealias Whole = int(0 to i64.max)

typealias Key = int(0 to 100)

enum Color
	red
	green
	blue
end 'Color'

union Reading
	missing
	value(n Level)
	unknown

	function doubled(mutates self)
		match self 'own'
			value(mutates n) then n = try n * 2 as Level otherwise panic("big")
			missing then return
			unknown then return
		end 'own'
	end 'doubled'
end 'Reading'

union Turn
	left
	right
	by(d Step)

	function flipped(mutates self)
		match self 'own'
			by(mutates d) then d = 0 - d as Step
			left then return
			right then return
		end 'own'
	end 'flipped'
end 'Turn'

union Lit
	on(b bool)
	off
	broken

	function flipped(mutates self)
		match self 'own'
			on(mutates b) then b = not b
			off then return
			broken then return
		end 'own'
	end 'flipped'
end 'Lit'

union Paint
	none
	solid(c Color)
	mixed
end 'Paint'

union Seen
	never
	times(n Whole)
	often
	always
end 'Seen'

union Maybe uses T
	some(v T)
	never
	none
end 'Maybe'

type Slot uses T
	export var held as Maybe with T

	static function make(consumes held Maybe with T) returns Self
		return Self{held: held}
	end 'make'
end 'Slot'

typealias MaybeLevel = Maybe with Level

typealias LevelSlot = Slot with Level

typealias Readings = Array with Reading

typealias Turns = Array with Turn

typealias ByKey = Map with (Key, Reading)

typealias Read = function() returns String

type Holder
	export var reading as Reading
	export var turn as Turn
	export var lit as Lit
	export var paint as Paint
	export var seen as Seen

	static function make() returns Self
		return Self{reading: Reading.missing, turn: Turn.left, lit: Lit.off, paint: Paint.none, seen: Seen.never}
	end 'make'
end 'Holder'

let highest = Reading.value(1000)

let lowest = Turn.by(-5)

let gone = Seen.always

let table = [Reading.value(7), Reading.missing, Reading.unknown, Reading.value(0)]

let pairs = [(Lit.on(false), Paint.mixed), (Lit.broken, Paint.solid(Color.blue))]

function reading(r Reading) returns String
	return match r 'kind'
		missing gives "missing"
		value(n) gives "value {n}"
		unknown gives "unknown"
	end 'kind'
end 'reading'

function turn(r Turn) returns String
	return match r 'kind'
		left gives "left"
		right gives "right"
		by(d) gives "by {d}"
	end 'kind'
end 'turn'

function lit(r Lit) returns String
	return match r 'kind'
		on(b) gives "on {b}"
		off gives "off"
		broken gives "broken"
	end 'kind'
end 'lit'

function paint(r Paint) returns String
	return match r 'kind'
		none gives "none"
		solid(c) gives "solid {c.name}"
		mixed gives "mixed"
	end 'kind'
end 'paint'

function seen(r Seen) returns String
	return match r 'kind'
		never gives "never"
		times(n) gives "times {n}"
		often gives "often"
		always gives "always"
	end 'kind'
end 'seen'

function maybe(r MaybeLevel) returns String
	return match r 'kind'
		some(v) gives "some {v}"
		never gives "never"
		none gives "none"
	end 'kind'
end 'maybe'

function made(which Key) returns Reading
	return match which 'which'
		0 gives Reading.value(3)
		1 gives Reading.unknown
		default gives Reading.missing
	end 'which'
end 'made'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function constants()
	print("{reading(highest)}, {turn(lowest)}, {seen(gone)}\n")
	for each in table 'table'
		print("{reading(each)}; ")
	end 'table'
	for each in pairs 'pairs'
		print("{lit(each.0)} {paint(each.1)}; ")
	end 'pairs'
	print("\n")
end 'constants'

function holders()
	var list = Readings.filled(3, value: Reading.missing)
	var turns = Turns.filled(2, value: Turn.left)
	var map = ByKey.create()
	map.upsert(1, value: Reading.missing)
	var holder = Holder.make()
	var slot = LevelSlot.make(MaybeLevel.none)
	let before = HeapStats.threadAllocations()
	var local = Reading.value(9)
	for i in 0 upto 3 'fill'
		try list.set(i, value: made(i as Key)) otherwise panic("set")
	end 'fill'
	try turns.set(1, value: Turn.by(-4)) otherwise panic("set")
	map.upsert(1, value: Reading.value(5))
	holder.reading = Reading.value(4)
	holder.turn = Turn.by(5)
	holder.lit = Lit.on(true)
	holder.paint = Paint.solid(Color.green)
	holder.seen = Seen.times(i64.max)
	slot.held = MaybeLevel.some(1000)
	let pair = (Turn.by(-1), Seen.often)
	let copied = local.clone()
	local.doubled()
	holder.reading.doubled()
	holder.turn.flipped()
	holder.lit.flipped()
	let count = since(before)
	print("{count} {reading(local)} {reading(copied)}\n")
	print("{reading(holder.reading)} {turn(holder.turn)} {lit(holder.lit)} {paint(holder.paint)} {seen(holder.seen)}\n")
	for each in list 'read'
		var changed = each.clone()
		changed.doubled()
		print("{reading(each)}>{reading(changed)}; ")
	end 'read'
	for each in turns 'turned'
		var changed = each.clone()
		changed.flipped()
		print("{turn(each)}>{turn(changed)}; ")
	end 'turned'
	print("\n")
	let found = try map.get(1) otherwise Reading.unknown
	print("{reading(found)} {turn(pair.0)} {seen(pair.1)} {maybe(slot.held)}\n")
	let read = function() gives "{reading(local)}, {reading(copied)}"
	print("{read()}\n")
end 'holders'

function main() returns ExitCode
	constants()
	holders()
	return 0
end 'main'
```
```stdout
value 1000, by -5, always
value 7; missing; unknown; value 0; on false mixed; broken solid blue; 
0 value 18 value 9
value 8 by -5 on false solid green times 9223372036854775807
value 3>value 6; unknown>unknown; missing>missing; left>left; by -4>by 4; 
value 5 by -1 often some 1000
value 18, value 9
```
```exitcode
0
```

<!-- test: a-union-of-one-number-and-empty-cases-crosses-to-another-green-thread -->
Such a union is a message and its reply, and a coroutine that yields before it writes the payload it is lent changes it.
```maxon
// native-only: heapCounts
typealias Level = int(0 to 1000)

typealias Step = int(-5 to 5)

typealias Whole = int(0 to i64.max)

union Reading
	missing
	value(n Level)
	unknown
end 'Reading'

union Turn
	left
	right
	by(d Step)
end 'Turn'

union Seen
	times(n Whole)
	never
	often
end 'Seen'

union Lit
	off
	on(b bool)
	broken
end 'Lit'

service Keeper has stopPolicy Drain
	var held as Reading
	var turned as Turn
	var seen as Seen
	var lit as Lit

	static function create() returns Self
		return Self{held: Reading.missing, turned: Turn.left, seen: Seen.never, lit: Lit.off}
	end 'create'

	export function reading(mutates self, consumes r Reading) returns Reading
		let was = self.held.clone()
		self.held = r
		return was
	end 'reading'

	export function turn(mutates self, consumes r Turn) returns Turn
		let was = self.turned.clone()
		self.turned = r
		return was
	end 'turn'

	export function see(mutates self, consumes r Seen) returns Seen
		let was = self.seen.clone()
		self.seen = r
		return was
	end 'see'

	export function light(mutates self, consumes r Lit) returns Lit
		let was = self.lit.clone()
		self.lit = r
		return was
	end 'light'
end 'Keeper'

function reading(r Reading) returns String
	return match r 'kind'
		missing gives "missing"
		value(n) gives "value {n}"
		unknown gives "unknown"
	end 'kind'
end 'reading'

function turn(r Turn) returns String
	return match r 'kind'
		left gives "left"
		right gives "right"
		by(d) gives "by {d}"
	end 'kind'
end 'turn'

function seen(r Seen) returns String
	return match r 'kind'
		times(n) gives "times {n}"
		never gives "never"
		often gives "often"
	end 'kind'
end 'seen'

function lit(r Lit) returns String
	return match r 'kind'
		off gives "off"
		on(b) gives "on {b}"
		broken gives "broken"
	end 'kind'
end 'lit'

function later(mutates d Step)
	Scheduler.yield()
	d = -5
end 'later'

function laterLevel(mutates n Level)
	Scheduler.yield()
	n = 1000
end 'laterLevel'

function lentToACoroutine()
	var turned = Turn.by(2)
	var read = Reading.value(2)
	match turned 'awaited'
		by(mutates d) then await async later(d)
		left then return
		right then return
	end 'awaited'
	match read 'level'
		value(mutates n) then await async laterLevel(n)
		missing then return
		unknown then return
	end 'level'
	print("{turn(turned)} {reading(read)}\n")
end 'lentToACoroutine'

function messages()
	let keeper = spawn Keeper.create()
	let a = try await keeper.reading(Reading.value(1000)) otherwise panic("stopped")
	let b = try await keeper.reading(Reading.unknown) otherwise panic("stopped")
	let c = try await keeper.reading(Reading.missing) otherwise panic("stopped")
	print("{reading(a)}, {reading(b)}, {reading(c)}\n")
	let d = try await keeper.turn(Turn.by(-5)) otherwise panic("stopped")
	let e = try await keeper.turn(Turn.right) otherwise panic("stopped")
	let f = try await keeper.turn(Turn.left) otherwise panic("stopped")
	print("{turn(d)}, {turn(e)}, {turn(f)}\n")
	let g = try await keeper.see(Seen.times(i64.max)) otherwise panic("stopped")
	let h = try await keeper.see(Seen.often) otherwise panic("stopped")
	let i = try await keeper.see(Seen.never) otherwise panic("stopped")
	print("{seen(g)}, {seen(h)}, {seen(i)}\n")
	let j = try await keeper.light(Lit.on(true)) otherwise panic("stopped")
	let k = try await keeper.light(Lit.broken) otherwise panic("stopped")
	let m = try await keeper.light(Lit.off) otherwise panic("stopped")
	print("{lit(j)}, {lit(k)}, {lit(m)}\n")
	keeper.stop()
end 'messages'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

// Making a value to send allocates nothing.
function sent()
	let before = HeapStats.threadAllocations()
	let r = Reading.value(7)
	let t = Turn.by(1)
	let s = Seen.times(7)
	let l = Lit.on(false)
	let made = since(before)
	print("{made} {reading(r)} {turn(t)} {seen(s)} {lit(l)}\n")
end 'sent'

function main() returns ExitCode
	messages()
	lentToACoroutine()
	sent()
	return 0
end 'main'
```
```stdout
missing, value 1000, unknown
left, by -5, right
never, times 9223372036854775807, often
off, on true, broken
by -5 value 1000
0 value 7 by 1 times 7 on false
```
```exitcode
0
```

<!-- test: a-payload-lent-from-a-union-of-one-number-and-empty-cases-is-changed-there -->
A payload lent from such a union is changed where it lies, and no byte of the union beside it in the record moves.
```maxon
// native-only: heapCounts
typealias Level = int(0 to 1000)

typealias Step = int(-5 to 5)

typealias Byte8 = int(0 to 253)

typealias Whole = int(0 to i64.max)

enum Color
	red
	green
	blue
end 'Color'

union Lit
	off
	on(b bool)
	broken
end 'Lit'

union Turn
	left
	by(d Step)
	right
end 'Turn'

union Low
	zero
	one
	byte(n Byte8)
end 'Low'

union Paint
	solid(c Color)
	none
	mixed
end 'Paint'

union Reading
	value(n Level)
	missing
	unknown
end 'Reading'

union Seen
	never
	often
	times(n Whole)
end 'Seen'

union Alone
	only(n Byte8)
end 'Alone'

// Each union lies beside the next in the record, so a write of one that moved a byte too many would change its neighbour.
type Panel
	export var a as Lit
	export var b as Turn
	export var c as Low
	export var d as Paint
	export var e as Alone
	export var f as Reading
	export var g as Seen

	static function make() returns Self
		return Self{a: Lit.off, b: Turn.left, c: Low.zero, d: Paint.none, e: Alone.only(1), f: Reading.missing, g: Seen.never}
	end 'make'
end 'Panel'

typealias Panels = Array with Panel

function toggled(mutates b bool)
	b = not b
end 'toggled'

function negated(mutates d Step)
	d = 0 - d as Step
end 'negated'

function grown(mutates n Byte8)
	n = 253
end 'grown'

function painted(mutates c Color)
	c = Color.blue
end 'painted'

function filled(mutates n Level)
	n = 1000
end 'filled'

function counted(mutates n Whole)
	n = i64.max
end 'counted'

function changed(mutates panel Panel)
	match panel.a 'a'
		on(mutates b) then toggled(b)
		off then return
		broken then return
	end 'a'
	match panel.b 'b'
		by(mutates d) then negated(d)
		left then return
		right then return
	end 'b'
	match panel.c 'c'
		byte(mutates n) then grown(n)
		zero then return
		one then return
	end 'c'
	match panel.d 'd'
		solid(mutates c) then painted(c)
		none then return
		mixed then return
	end 'd'
	match panel.e 'e'
		only(mutates n) then grown(n)
	end 'e'
	match panel.f 'f'
		value(mutates n) then filled(n)
		missing then return
		unknown then return
	end 'f'
	match panel.g 'g'
		times(mutates n) then counted(n)
		never then return
		often then return
	end 'g'
end 'changed'

function shown(panel Panel)
	let a = match panel.a 'a'
		on(b) gives "on {b}"
		off gives "off"
		broken gives "broken"
	end 'a'
	let b = match panel.b 'b'
		by(d) gives "by {d}"
		left gives "left"
		right gives "right"
	end 'b'
	let c = match panel.c 'c'
		byte(n) gives "byte {n}"
		zero gives "zero"
		one gives "one"
	end 'c'
	let d = match panel.d 'd'
		solid(color) gives "solid {color.name}"
		none gives "none"
		mixed gives "mixed"
	end 'd'
	let e = match panel.e 'e'
		only(n) gives "only {n}"
	end 'e'
	let f = match panel.f 'f'
		value(n) gives "value {n}"
		missing gives "missing"
		unknown gives "unknown"
	end 'f'
	let g = match panel.g 'g'
		times(n) gives "times {n}"
		never gives "never"
		often gives "often"
	end 'g'
	print("{a}, {b}, {c}, {d}, {e}, {f}, {g}\n")
end 'shown'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function main() returns ExitCode
	var panel = Panel.make()
	var panels = Panels.create(0)
	panels.push(Panel.make())
	let before = HeapStats.threadAllocations()
	panel.a = Lit.on(false)
	panel.b = Turn.by(3)
	panel.c = Low.byte(7)
	panel.d = Paint.solid(Color.red)
	panel.f = Reading.value(2)
	panel.g = Seen.times(2)
	changed(panel)
	print("{since(before)}\n")
	shown(panel)
	shown(panels.get(0))
	return 0
end 'main'
```
```stdout
0
on true, by -3, byte 253, solid blue, only 253, value 1000, times 9223372036854775807
off, left, zero, none, only 1, missing, never
```
```exitcode
0
```

<!-- test: a-thrown-union-of-one-number-and-empty-cases-allocates-nothing -->
Where the union leaves a word unused, a throw counts from that word so that 0 means success. Throwing, catching and throwing again allocate nothing. If the number and the empty cases together use every word, a throw uses a box. An empty case shares a box in the executable.
```maxon
// native-only: heapCounts
typealias Level = int(0 to 1000)

typealias Step = int(-5 to 5)

typealias Ten = int(10 to 20)

typealias Whole = int(0 to i64.max)

typealias Total = int(0 to u64.max)

typealias Real = float(-1000.0 to 1000.0)

typealias Which = int(0 to 100)

typealias Tally = int(0 to u64.max)

union Failure implements Error
	first
	code(n Level)
	second
	third
end 'Failure'

union Signed implements Error
	under
	over
	by(d Step)
end 'Signed'

union Wide implements Error
	at(n Whole)
	early
	late
end 'Wide'

union Flagged implements Error
	never
	flag(on bool)
	often
end 'Flagged'

union Sole implements Error
	ten(n Ten)
end 'Sole'

// A number that fills its 8 bytes leaves no word for "no error", so its throw makes a box.
union Filled implements Error
	total(n Total)
end 'Filled'

union Measured implements Error
	real(x Real)
end 'Measured'

function fail(which Which) throws Failure
	match which 'which'
		0 then throw Failure.first
		1 then throw Failure.code(0)
		2 then throw Failure.code(1000)
		3 then throw Failure.second
		4 then throw Failure.third
		default then return
	end 'which'
end 'fail'

function signed(which Which) throws Signed
	match which 'which'
		0 then throw Signed.under
		1 then throw Signed.over
		2 then throw Signed.by(-5)
		3 then throw Signed.by(5)
		4 then throw Signed.by(0)
		default then return
	end 'which'
end 'signed'

function wide(which Which) throws Wide
	match which 'which'
		0 then throw Wide.at(0)
		1 then throw Wide.at(i64.max)
		2 then throw Wide.early
		3 then throw Wide.late
		default then return
	end 'which'
end 'wide'

function flagged(which Which) throws Flagged
	match which 'which'
		0 then throw Flagged.never
		1 then throw Flagged.flag(false)
		2 then throw Flagged.flag(true)
		3 then throw Flagged.often
		default then return
	end 'which'
end 'flagged'

function sole(which Which) throws Sole
	if which == 0 then throw Sole.ten(10)
	if which == 1 then throw Sole.ten(20)
end 'sole'

function rethrow(which Which) throws Failure
	try fail(which) otherwise (e) 'caught'
		throw e
	end 'caught'
end 'rethrow'

function passes(which Which) throws Failure
	try rethrow(which)
end 'passes'

function shown(e Failure) returns String
	return match e 'why'
		first gives "first"
		code(n) gives "code {n}"
		second gives "second"
		third gives "third"
	end 'why'
end 'shown'

function signedText(e Signed) returns String
	return match e 'why'
		under gives "under"
		over gives "over"
		by(d) gives "by {d}"
	end 'why'
end 'signedText'

function wideText(e Wide) returns String
	return match e 'why'
		at(n) gives "at {n}"
		early gives "early"
		late gives "late"
	end 'why'
end 'wideText'

function flaggedText(e Flagged) returns String
	return match e 'why'
		never gives "never"
		flag(on) gives "flag {on}"
		often gives "often"
	end 'why'
end 'flaggedText'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function words()
	let before = HeapStats.threadAllocations()
	var said = 0 as Tally
	for which in 0 upto 6 'cases'
		try passes(which as Which) otherwise (e) 'caught'
			print("{shown(e)} {e.ordinal}; ")
		end 'caught'
		try signed(which as Which) otherwise (e) 'caughtSigned'
			print("{signedText(e)}; ")
		end 'caughtSigned'
		try wide(which as Which) otherwise (e) 'caughtWide'
			print("{wideText(e)}; ")
		end 'caughtWide'
		try flagged(which as Which) otherwise (e) 'caughtFlag'
			print("{flaggedText(e)}; ")
		end 'caughtFlag'
		try sole(which as Which) otherwise (e) 'caughtSole'
			match e 'why'
				ten(n) then print("ten {n}; ")
			end 'why'
		end 'caughtSole'
		print("\n")
	end 'cases'
	_ = since(before)
	let quiet = HeapStats.threadAllocations()
	for which in 0 upto 1000 'many'
		try passes((which mod 6) as Which) otherwise (e) 'counted'
			match e 'why'
				code(n) then said = try said + (n as Tally) otherwise panic("tally")
				first or
				second or
				third then said = try said + 1 otherwise panic("tally")
			end 'why'
		end 'counted'
		try signed((which mod 6) as Which) otherwise ignore
		try wide((which mod 6) as Which) otherwise ignore
		try flagged((which mod 6) as Which) otherwise ignore
		try sole((which mod 6) as Which) otherwise ignore
	end 'many'
	print("{since(quiet)} {said}\n")
end 'words'

function boxes()
	for which in 0 upto 2 'cases'
		let before = HeapStats.threadAllocations()
		let freed = HeapStats.threadFrees()
		var total = 0 as Total
		var real = 0.0 as Real
		try filled(which as Which) otherwise (e) 'caught'
			match e 'why'
				total(n) then total = n
			end 'why'
		end 'caught'
		try measured(which as Which) otherwise (e) 'caughtReal'
			match e 'why'
				real(x) then real = x
			end 'why'
		end 'caughtReal'
		let made = since(before)
		let dropped = try HeapStats.threadFrees() - freed otherwise panic("a counter only rises")
		print("{total} {real} {made} {dropped}\n")
	end 'cases'
end 'boxes'

function filled(which Which) throws Filled
	if which == 0 then throw Filled.total(u64.max)
end 'filled'

function measured(which Which) throws Measured
	if which == 0 then throw Measured.real(-2.5)
end 'measured'

function main() returns ExitCode
	words()
	boxes()
	var kept = Failure.first
	try fail(2) otherwise (e) 'keep'
		kept = e
	end 'keep'
	print("{shown(kept)} {kept.name} {kept.ordinal}\n")
	return 0
end 'main'
```
```stdout
first 0; under; at 0; never; ten 10; 
code 0 1; over; at 9223372036854775807; flag false; ten 20; 
code 1000 1; by -5; early; flag true; 
second 2; by 5; late; often; 
third 3; by 0; 

0 167500
18446744073709551615 -2.5 2 2
0 0.0 0 0
code 1000 code 1
```
```exitcode
0
```

<!-- test: a-union-of-one-number-and-empty-cases-fails-a-parallel-loop-and-an-awaited-call -->
Such a union is the error a parallel loop fails with, the lowest iteration's, and the error an awaited call gives.
```maxon
typealias Step = int(-5 to 5)

union Signed implements Error
	under
	over
	by(d Step)
end 'Signed'

typealias Steps = Array with Step

function check(i Step) returns Step throws Signed
	if i == -3 then throw Signed.under
	if i == 0 then throw Signed.by(i)
	if i == 3 then throw Signed.over
	return i
end 'check'

function loop(from Step) throws Signed
	var out = Steps.filled(3, value: 0)
	parallel (i, each) in out.enumerated() 'each'
		each = try check(try from + (i as Step) otherwise 0)
	end 'each'
	print("all {out.count()} ")
end 'loop'

function started(i Step) returns Step throws Signed
	Scheduler.yield()
	return try check(i)
end 'started'

function awaited(i Step) returns String
	let p = async started(i)
	let v = try await p otherwise (e) 'failed'
		return signedText(e)
	end 'failed'
	return "{v}"
end 'awaited'

function signedText(e Signed) returns String
	return match e 'why'
		under gives "under"
		over gives "over"
		by(d) gives "by {d}"
	end 'why'
end 'signedText'

function main() returns ExitCode
	for from in [-4 as Step, -1, 2, 1] 'loops'
		try loop(from) otherwise (e) 'caught'
			print("{signedText(e)} ")
		end 'caught'
	end 'loops'
	print("\n{awaited(1)} {awaited(-3)} {awaited(0)} {awaited(3)}\n")
	return 0
end 'main'
```
```stdout
under by 0 over over 
1 under by 0 over
```
```exitcode
0
```

<!-- test: each-of-several-empty-cases-of-a-union-held-as-its-number-is-kept-wherever-it-is-written -->
A union of one number and several empty cases keeps which case it is in every holder: a constant, a constant array, an array, a record's field, a map, a tuple, a capture and a generic union, over numbers whose spare words lie past their greatest value and below their least.
```maxon
typealias Level = int(0 to 250)

typealias Step = int(-5 to 5)

typealias Key = int(0 to 100)

union Reading
	low
	value(n Level)
	high
	stale
	gone
	unread
end 'Reading'

union Turn
	left
	right
	back
	by(d Step)
end 'Turn'

union Lit
	off
	on(b bool)
	broken
	gone
end 'Lit'

union Maybe uses T
	some(v T)
	never
	none
	later
end 'Maybe'

typealias MaybeLevel = Maybe with Level

typealias Readings = Array with Reading

typealias Turns = Array with Turn

typealias ByKey = Map with (Key, Reading)

typealias Read = function() returns String

type Holder
	export var reading as Reading
	export var turn as Turn
	export var lit as Lit
	export var maybe as MaybeLevel

	static function make() returns Self
		return Self{reading: Reading.unread, turn: Turn.back, lit: Lit.gone, maybe: MaybeLevel.later}
	end 'make'
end 'Holder'

let table = [Reading.value(250), Reading.low, Reading.high, Reading.stale, Reading.gone, Reading.unread, Reading.value(0)]

let pairs = [(Turn.by(-5), Lit.broken), (Turn.back, Lit.on(true))]

let held = Turn.right

function reading(r Reading) returns String
	return match r 'kind'
		value(n) gives "{n}"
		low gives "low"
		high gives "high"
		stale gives "stale"
		gone gives "gone"
		unread gives "unread"
	end 'kind'
end 'reading'

function turn(r Turn) returns String
	return match r 'kind'
		left gives "left"
		right gives "right"
		back gives "back"
		by(d) gives "{d}"
	end 'kind'
end 'turn'

function lit(r Lit) returns String
	return match r 'kind'
		off gives "off"
		on(b) gives "{b}"
		broken gives "broken"
		gone gives "gone"
	end 'kind'
end 'lit'

function maybe(r MaybeLevel) returns String
	return match r 'kind'
		some(v) gives "{v}"
		never gives "never"
		none gives "none"
		later gives "later"
	end 'kind'
end 'maybe'

function main() returns ExitCode
	for each in table 'table'
		print("{reading(each)} {each.ordinal}; ")
	end 'table'
	print("{turn(held)}\n")
	for each in pairs 'pairs'
		print("{turn(each.0)} {lit(each.1)}; ")
	end 'pairs'
	print("\n")
	var list = Readings.filled(6, value: Reading.gone)
	for (i, each) in table.enumerated() 'fill'
		if i < 6 'fits'
			try list.set(5 - i, value: each.clone()) otherwise panic("set")
		end 'fits'
	end 'fill'
	var turns = Turns.create(0)
	turns.push(Turn.left)
	turns.push(Turn.by(5))
	turns.push(Turn.right)
	turns.push(Turn.back)
	var map = ByKey.create()
	map.upsert(1, value: Reading.stale)
	map.upsert(2, value: Reading.value(9))
	map.upsert(1, value: Reading.unread)
	var holder = Holder.make()
	print("{reading(holder.reading)} {turn(holder.turn)} {lit(holder.lit)} {maybe(holder.maybe)}; ")
	holder.reading = Reading.high
	holder.turn = Turn.by(-1)
	holder.lit = Lit.off
	holder.maybe = MaybeLevel.some(250)
	print("{reading(holder.reading)} {turn(holder.turn)} {lit(holder.lit)} {maybe(holder.maybe)}\n")
	for each in list 'list'
		print("{reading(each)} ")
	end 'list'
	print("; ")
	for each in turns 'turns'
		print("{turn(each)} ")
	end 'turns'
	let first = try map.get(1) otherwise Reading.low
	let second = try map.get(2) otherwise Reading.low
	let third = try map.get(3) otherwise Reading.low
	print("; {reading(first)} {reading(second)} {reading(third)}\n")
	let kept = (Reading.stale, Turn.left, MaybeLevel.none)
	let read = function() gives "{reading(kept.0)} {turn(kept.1)} {maybe(kept.2)} {maybe(MaybeLevel.never)}"
	print("{read()}\n")
	return 0
end 'main'
```
```stdout
250 1; low 0; high 2; stale 3; gone 4; unread 5; 0 1; right
-5 broken; back true; 
unread back gone later; high -1 off 250
unread gone stale high low 250 ; left 5 right back ; unread 9 low
stale left none never
```
```exitcode
0
```

<!-- test: a-case-of-several-empty-ones-is-changed-thrown-and-matched-where-a-union-held-as-its-number-lies -->
A case of such a union is changed where it lies, through a lend of the union and of its payload, is told from the others by an arm that names every empty case, and crosses a `throw`.
```maxon
typealias Level = int(0 to 250)

union Reading implements Error
	low
	high
	value(n Level)
	stale
	gone
end 'Reading'

typealias Readings = Array with Reading

type Holder
	export var reading as Reading

	static function make() returns Self
		return Self{reading: Reading.gone}
	end 'make'
end 'Holder'

function next(r Reading) returns Reading
	return match r 'kind'
		low gives Reading.high
		high gives Reading.stale
		stale gives Reading.gone
		gone gives Reading.value(248)
		value(n) gives Reading.value(n)
	end 'kind'
end 'next'

function step(mutates r Reading)
	match r 'kind'
		value(mutates n) then n = try n + 1 as Level otherwise 0
		low or
		high or
		stale or
		gone then r = next(r)
	end 'kind'
end 'step'

function shown(r Reading) returns String
	return match r 'kind'
		value(n) gives "{n}"
		low gives "low"
		high gives "high"
		stale gives "stale"
		gone gives "gone"
	end 'kind'
end 'shown'

function empty(r Reading) returns bool
	return match r 'kind'
		low or
		high or
		stale or
		gone gives true
		value(_) gives false
	end 'kind'
end 'empty'

function clear(mutates r Reading)
	r = Reading.stale
end 'clear'

function raise(r Reading) throws Reading
	throw r.clone()
end 'raise'

function relay(r Reading) throws Reading
	try raise(r) otherwise (e) 'caught'
		var changed = e.clone()
		step(changed)
		throw changed
	end 'caught'
end 'relay'

function thrown(r Reading) returns String
	try relay(r) otherwise (e) 'caught'
		return shown(e)
	end 'caught'
	return "nothing"
end 'thrown'

function main() returns ExitCode
	var list = Readings.create(0)
	list.push(Reading.low)
	list.push(Reading.high)
	list.push(Reading.value(249))
	list.push(Reading.stale)
	list.push(Reading.gone)
	var holder = Holder.make()
	for round in 0 upto 3 'rounds'
		for mutates each in list 'each'
			step(each)
		end 'each'
		step(holder.reading)
		for each in list 'read'
			print("{shown(each)} {empty(each)}; ")
		end 'read'
		print("{shown(holder.reading)} {round}\n")
	end 'rounds'
	var local = Reading.value(5)
	clear(local)
	print("{shown(local)} {local.ordinal} {local.name}; ")
	clear(holder.reading)
	print("{shown(holder.reading)}; ")
	match holder.reading 'match'
		value(mutates n) then n = 0
		low or
		high or
		stale or
		gone then holder.reading = Reading.low
	end 'match'
	print("{shown(holder.reading)}\n")
	for each in list 'throw'
		print("{thrown(each)} ")
	end 'throw'
	print("{thrown(Reading.low)} {thrown(Reading.gone)}\n")
	return 0
end 'main'
```
```stdout
high true; stale true; 250 false; gone true; 248 false; 248 0
stale true; gone true; 0 false; 248 false; 249 false; 249 1
gone true; 248 false; 1 false; 249 false; 250 false; 250 2
stale 3 stale; stale; low
248 249 2 250 0 high 248
```
```exitcode
0
```

<!-- test: a-union-with-one-empty-case-more-than-its-number-has-patterns-for-keeps-its-cases-index -->
A union with one empty case more than its number's bytes have spare patterns for keeps its case's index beside the number, as does a union of two cases that carry one: storing a value allocates nothing. With one empty case fewer it is the number.
```maxon
// native-only: heapCounts
typealias Digit = int(1 to 255)

typealias AboveFive = int(5 to 255)

typealias Nearly = int(0 to 254)

typealias Fits = int(0 to 253)

typealias Step = int(-127 to 127)

typealias Level = int(0 to 1000)

typealias Word32 = int(0 to u32.max)

typealias Share = float32(-8.0 to 8.0)

// Each union here has one empty case more than its number's bytes have spare patterns for, so its case's index lies beside it.
union Digits
	digit(n Digit)
	none
	blank
end 'Digits'

union Fives
	five(n AboveFive)
	f0
	f1
	f2
	f3
	f4
	f5
end 'Fives'

union Nearlies
	near(n Nearly)
	low
	high
end 'Nearlies'

union Signed
	under
	step(d Step)
	over
end 'Signed'

union Wides
	word(n Word32)
	none
	blank
end 'Wides'

union Shares
	share(r Share)
	none
	blank
end 'Shares'

union Twice
	left(n Level)
	right(n Level)
	neither
end 'Twice'

// And each here has just as many as fit.
union Fiveful
	five(n AboveFive)
	f0
	f1
	f2
	f3
	f4
end 'Fiveful'

union Fitting
	fit(n Fits)
	low
	high
end 'Fitting'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function main() returns ExitCode
	let before = HeapStats.threadAllocations()
	let digit = Digits.digit(1)
	let none = Digits.blank
	let digits = since(before)
	let five = Fives.five(5)
	let fives = try since(before) - digits otherwise 0
	let near = Nearlies.near(254)
	let nearlies = try since(before) - digits - fives otherwise 0
	let step = Signed.step(-127)
	let signed = try since(before) - digits - fives - nearlies otherwise 0
	let word = Wides.word(u32.max)
	let share = Shares.share(-0.5)
	let twice = Twice.right(1000)
	let rest = try since(before) - digits - fives - nearlies - signed otherwise 0
	print("{digits} {fives} {nearlies} {signed} {rest}\n")
	let fivefuls = [Fiveful.five(5), Fiveful.f0, Fiveful.f4, Fiveful.five(255)]
	let fittings = [Fitting.fit(253), Fitting.low, Fitting.high, Fitting.fit(0)]
	var held = Fiveful.f1
	var fitted = Fitting.high
	let boxesBefore = HeapStats.threadAllocations()
	held = Fiveful.five(254)
	fitted = Fitting.fit(1)
	print("{since(boxesBefore)}\n")
	for each in fivefuls 'fives'
		match each 'kind'
			five(n) then print("five {n}; ")
			f0 or
			f1 or
			f2 or
			f3 or
			f4 then print("{each}; ")
		end 'kind'
	end 'fives'
	for each in fittings 'fits'
		match each 'kind'
			fit(n) then print("fit {n}; ")
			low or
			high then print("{each}; ")
		end 'kind'
	end 'fits'
	match held 'held'
		five(n) then print("five {n}")
		f0 or
		f1 or
		f2 or
		f3 or
		f4 then print("{held}")
	end 'held'
	match fitted 'fitted'
		fit(n) then print(" fit {n}\n")
		low or
		high then print(" {fitted}\n")
	end 'fitted'
	print("{digit} {none} {five} {near} {step} {word} {share} {twice}\n")
	return 0
end 'main'
```
```stdout
0 0 0 0 0
0
five 5; f0; f4; five 255; fit 253; low; high; fit 0; five 254 fit 1
digit blank five near step word share right
```
```exitcode
0
```

<!-- test: a-union-of-numbers-of-four-bytes-at-most-is-stored-without-an-allocation -->
A union whose cases each carry at most one number of four bytes or fewer keeps the index of its case beside the number: a value of any case is made and stored without an allocation, whatever the types of its numbers and wherever its cases that carry one are declared. A union with a payload that owns something is a box.
```maxon
// native-only: heapCounts
typealias Byte8 = int(0 to 255)

typealias Tiny = int(-128 to 127)

typealias Wide16 = int(0 to 65535)

typealias Word32 = int(0 to u32.max)

typealias Back = int(i32.min to i32.max)

typealias Share = float32(-8.0 to 8.0)

typealias Digit = int(1 to 255)

enum Color
	red
	green
	blue
end 'Color'

union Channel
	left(v Byte8)
	right(v Byte8)
	mute
end 'Channel'

union Port
	off
	port(n Wide16)
	delta(d Tiny)
end 'Port'

union Number
	whole(n Word32)
	share(x Share)
	none
end 'Number'

union Flag
	on(b bool)
	tint(c Color)
	plain
end 'Flag'

union Offset
	back(n Back)
	ahead(n Word32)
end 'Offset'

// One number and one empty case more than its bytes have spare patterns for.
union Digits
	none
	digit(n Digit)
	blank
end 'Digits'

function channel(u Channel) returns String
	return match u 'kind'
		left(v) gives "left {v}"
		right(v) gives "right {v}"
		mute gives "mute"
	end 'kind'
end 'channel'

function port(u Port) returns String
	return match u 'kind'
		off gives "off"
		port(n) gives "port {n}"
		delta(d) gives "delta {d}"
	end 'kind'
end 'port'

function number(u Number) returns String
	return match u 'kind'
		whole(n) gives "whole {n}"
		share(x) gives "share {x}"
		none gives "none"
	end 'kind'
end 'number'

function flag(u Flag) returns String
	return match u 'kind'
		on(b) gives "on {b}"
		tint(c) gives "tint {c.name}"
		plain gives "plain"
	end 'kind'
end 'flag'

function offset(u Offset) returns String
	return match u 'kind'
		back(n) gives "back {n}"
		ahead(n) gives "ahead {n}"
	end 'kind'
end 'offset'

function digits(u Digits) returns String
	return match u 'kind'
		none gives "none"
		digit(n) gives "digit {n}"
		blank gives "blank"
	end 'kind'
end 'digits'

typealias Channels = Array with Channel

typealias Ports = Array with Port

typealias Numbers = Array with Number

// A union whose number owns heap is a box.
union Named
	name(s String)
	first(n Byte8)
	none
end 'Named'

function main() returns ExitCode
	var channels = Channels.filled(3, value: Channel.mute)
	var ports = Ports.filled(3, value: Port.off)
	var numbers = Numbers.filled(3, value: Number.none)
	let before = HeapStats.threadAllocations()
	try channels.set(0, value: Channel.left(255)) otherwise panic("set")
	try channels.set(1, value: Channel.right(0)) otherwise panic("set")
	try ports.set(0, value: Port.port(65535)) otherwise panic("set")
	try ports.set(1, value: Port.delta(-128)) otherwise panic("set")
	try numbers.set(0, value: Number.whole(u32.max)) otherwise panic("set")
	try numbers.set(1, value: Number.share(-0.5)) otherwise panic("set")
	let on = Flag.on(true)
	let tint = Flag.tint(Color.blue)
	let plain = Flag.plain
	let back = Offset.back(i32.min)
	let ahead = Offset.ahead(u32.max)
	let none = Digits.none
	let digit = Digits.digit(1)
	let blank = Digits.blank
	let numbered = since(before)
	let named = Named.name("boxed")
	let boxes = try since(before) - numbered otherwise panic("a counter only rises")
	print("{numbered} {boxes > 0}\n")
	for each in channels 'channels'
		print("{channel(each)}; ")
	end 'channels'
	for each in ports 'ports'
		print("{port(each)}; ")
	end 'ports'
	for each in numbers 'numbers'
		print("{number(each)}; ")
	end 'numbers'
	print("\n{flag(on)}; {flag(tint)}; {flag(plain)}; {offset(back)}; {offset(ahead)}; {digits(none)}; {digits(digit)}; {digits(blank)}\n")
	print("{channels.count()} {on.name} {on.ordinal} {tint.name} {tint.ordinal} {blank.ordinal} {named.name}\n")
	return 0
end 'main'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'
```
```stdout
0 true
left 255; right 0; mute; port 65535; delta -128; off; whole 4294967295; share -0.5; none; 
on true; tint blue; plain; back -2147483648; ahead 4294967295; none; digit 1; blank
3 on 0 tint 1 2 name
```
```exitcode
0
```

<!-- test: a-union-of-numbers-of-four-bytes-at-most-is-held-wherever-a-value-is -->
Such a union is the same value as a constant of the module and in a constant array, as a variable, a parameter, a result, an element, a field, a map's value, a tuple's element, a capture, a generic argument, a message and its reply.
```maxon
// native-only: heapCounts
typealias Byte8 = int(0 to 255)

typealias Tiny = int(-128 to 127)

typealias Wide16 = int(0 to 65535)

typealias Word32 = int(0 to u32.max)

typealias Back = int(i32.min to i32.max)

typealias Share = float32(-8.0 to 8.0)

typealias Digit = int(1 to 255)

enum Color
	red
	green
	blue
end 'Color'

union Channel
	left(v Byte8)
	right(v Byte8)
	mute
end 'Channel'

union Port
	off
	port(n Wide16)
	delta(d Tiny)
end 'Port'

union Number
	whole(n Word32)
	share(x Share)
	none
end 'Number'

union Flag
	on(b bool)
	tint(c Color)
	plain
end 'Flag'

union Offset
	back(n Back)
	ahead(n Word32)
end 'Offset'

function channel(u Channel) returns String
	return match u 'kind'
		left(v) gives "left {v}"
		right(v) gives "right {v}"
		mute gives "mute"
	end 'kind'
end 'channel'

function port(u Port) returns String
	return match u 'kind'
		off gives "off"
		port(n) gives "port {n}"
		delta(d) gives "delta {d}"
	end 'kind'
end 'port'

function number(u Number) returns String
	return match u 'kind'
		whole(n) gives "whole {n}"
		share(x) gives "share {x}"
		none gives "none"
	end 'kind'
end 'number'

function flag(u Flag) returns String
	return match u 'kind'
		on(b) gives "on {b}"
		tint(c) gives "tint {c.name}"
		plain gives "plain"
	end 'kind'
end 'flag'

function offset(u Offset) returns String
	return match u 'kind'
		back(n) gives "back {n}"
		ahead(n) gives "ahead {n}"
	end 'kind'
end 'offset'

typealias Key = int(0 to 100)

union Maybe uses T
	some(v T)
	word(w bool)
	never
end 'Maybe'

type Slot uses T
	export var kept as Maybe with T

	static function make(consumes kept Maybe with T) returns Self
		return Self{kept: kept}
	end 'make'
end 'Slot'

typealias MaybeByte = Maybe with Byte8

typealias ByteSlot = Slot with Byte8

typealias Channels = Array with Channel

typealias Ports = Array with Port

typealias ByKey = Map with (Key, Number)

typealias Read = function() returns String

type Holder
	export var channel as Channel
	export var port as Port
	export var number as Number
	export var flag as Flag
	export var offset as Offset

	static function make() returns Self
		return Self{channel: Channel.mute, port: Port.off, number: Number.none, flag: Flag.plain, offset: Offset.back(0)}
	end 'make'
end 'Holder'

let loud = Channel.right(255)

let lowest = Port.delta(-128)

let table = [Number.whole(7), Number.share(2.5), Number.none, Number.whole(0)]

let pairs = [(Flag.on(false), Offset.ahead(0)), (Flag.tint(Color.green), Offset.back(-1))]

function maybe(u MaybeByte) returns String
	return match u 'kind'
		some(v) gives "some {v}"
		word(w) gives "word {w}"
		never gives "never"
	end 'kind'
end 'maybe'

function made(which Key) returns Channel
	return match which 'which'
		0 gives Channel.left(3)
		1 gives Channel.right(4)
		default gives Channel.mute
	end 'which'
end 'made'

function constants()
	print("{channel(loud)}, {port(lowest)}\n")
	for each in table 'table'
		print("{number(each)}; ")
	end 'table'
	for each in pairs 'pairs'
		print("{flag(each.0)} {offset(each.1)}; ")
	end 'pairs'
	print("\n")
end 'constants'

function holders()
	var list = Channels.filled(3, value: Channel.mute)
	var ports = Ports.filled(2, value: Port.off)
	var map = ByKey.create()
	map.upsert(1, value: Number.none)
	var holder = Holder.make()
	var slot = ByteSlot.make(MaybeByte.never)
	let before = HeapStats.threadAllocations()
	var local = Port.port(9)
	for i in 0 upto 3 'fill'
		try list.set(i, value: made(i as Key)) otherwise panic("set")
	end 'fill'
	try ports.set(1, value: Port.delta(-4)) otherwise panic("set")
	map.upsert(1, value: Number.share(1.5))
	holder.channel = Channel.left(200)
	holder.port = Port.delta(127)
	holder.number = Number.whole(u32.max)
	holder.flag = Flag.on(true)
	holder.offset = Offset.ahead(u32.max)
	slot.kept = MaybeByte.some(255)
	let pair = (Flag.tint(Color.blue), Offset.back(i32.min))
	let copied = local.clone()
	local = Port.delta(5)
	let count = since(before)
	print("{count} {port(local)} {port(copied)}\n")
	print("{channel(holder.channel)} {port(holder.port)} {number(holder.number)} {flag(holder.flag)} {offset(holder.offset)}\n")
	for each in list 'read'
		print("{channel(each)}; ")
	end 'read'
	for each in ports 'ported'
		print("{port(each)}; ")
	end 'ported'
	print("\n")
	let found = try map.get(1) otherwise Number.none
	print("{number(found)} {flag(pair.0)} {offset(pair.1)} {maybe(slot.kept)}\n")
	let read = function() gives "{port(local)}, {port(copied)}"
	print("{read()}\n")
end 'holders'

service Keeper has stopPolicy Drain
	var held as Number
	var turned as Flag

	static function create() returns Self
		return Self{held: Number.none, turned: Flag.plain}
	end 'create'

	export function number(mutates self, consumes r Number) returns Number
		let was = self.held.clone()
		self.held = r
		return was
	end 'number'

	export function flag(mutates self, consumes r Flag) returns Flag
		let was = self.turned.clone()
		self.turned = r
		return was
	end 'flag'
end 'Keeper'

function messages()
	let keeper = spawn Keeper.create()
	let a = try await keeper.number(Number.whole(u32.max)) otherwise panic("stopped")
	let b = try await keeper.number(Number.share(-8.0)) otherwise panic("stopped")
	let c = try await keeper.number(Number.none) otherwise panic("stopped")
	print("{number(a)}, {number(b)}, {number(c)}\n")
	let d = try await keeper.flag(Flag.on(true)) otherwise panic("stopped")
	let e = try await keeper.flag(Flag.tint(Color.green)) otherwise panic("stopped")
	let f = try await keeper.flag(Flag.plain) otherwise panic("stopped")
	print("{flag(d)}, {flag(e)}, {flag(f)}\n")
	keeper.stop()
end 'messages'

function main() returns ExitCode
	constants()
	holders()
	messages()
	return 0
end 'main'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'
```
```stdout
right 255, delta -128
whole 7; share 2.5; none; whole 0; on false ahead 0; tint green back -1; 
0 delta 5 port 9
left 200 delta 127 whole 4294967295 on true ahead 4294967295
left 3; right 4; mute; off; delta -4; 
share 1.5 tint blue back -2147483648 some 255
delta 5, port 9
none, whole 4294967295, share -8.0
plain, on true, tint green
```
```exitcode
0
```

<!-- test: a-payload-of-every-width-lent-from-a-union-of-a-case-index-and-a-number-is-changed-there -->
A payload lent from such a union is changed in place, in a field, an element and a variable, by a function, by a method that changes its `self` and by a coroutine that yields first, and no byte of the union beside it in the record moves.
```maxon
// native-only: heapCounts
typealias Byte8 = int(0 to 255)

typealias Tiny = int(-128 to 127)

typealias Wide16 = int(0 to 65535)

typealias Word32 = int(0 to u32.max)

typealias Back = int(i32.min to i32.max)

typealias Share = float32(-8.0 to 8.0)

typealias Digit = int(1 to 255)

enum Color
	red
	green
	blue
end 'Color'

union Channel
	left(v Byte8)
	right(v Byte8)
	mute
end 'Channel'

union Port
	off
	port(n Wide16)
	delta(d Tiny)
end 'Port'

union Number
	whole(n Word32)
	share(x Share)
	none
end 'Number'

union Flag
	on(b bool)
	tint(c Color)
	plain
end 'Flag'

union Offset
	back(n Back)
	ahead(n Word32)
end 'Offset'

function channel(u Channel) returns String
	return match u 'kind'
		left(v) gives "left {v}"
		right(v) gives "right {v}"
		mute gives "mute"
	end 'kind'
end 'channel'

function port(u Port) returns String
	return match u 'kind'
		off gives "off"
		port(n) gives "port {n}"
		delta(d) gives "delta {d}"
	end 'kind'
end 'port'

function number(u Number) returns String
	return match u 'kind'
		whole(n) gives "whole {n}"
		share(x) gives "share {x}"
		none gives "none"
	end 'kind'
end 'number'

function flag(u Flag) returns String
	return match u 'kind'
		on(b) gives "on {b}"
		tint(c) gives "tint {c.name}"
		plain gives "plain"
	end 'kind'
end 'flag'

function offset(u Offset) returns String
	return match u 'kind'
		back(n) gives "back {n}"
		ahead(n) gives "ahead {n}"
	end 'kind'
end 'offset'

union Mixed
	small(n Byte8)
	empty
	big(n Word32)
	signed(n Tiny)

	function bumped(mutates self)
		match self 'own'
			small(mutates n) then n = try n + 1 as Byte8 otherwise 0
			big(mutates n) then n = try n - 1 as Word32 otherwise 0
			signed(mutates n) then n = try n - 1 as Tiny otherwise 127
			empty then return
		end 'own'
	end 'bumped'
end 'Mixed'

// Each union lies beside the next in the record, so a write of one that moved a byte too many would change its neighbour.
type Panel
	export var a as Channel
	export var b as Port
	export var c as Number
	export var d as Flag
	export var e as Offset
	export var f as Mixed

	static function make() returns Self
		return Self{a: Channel.right(1), b: Port.delta(1), c: Number.share(1.0), d: Flag.tint(Color.red), e: Offset.back(1), f: Mixed.signed(1)}
	end 'make'

	static function other() returns Self
		return Self{a: Channel.left(1), b: Port.port(1), c: Number.whole(1), d: Flag.on(false), e: Offset.ahead(1), f: Mixed.small(255)}
	end 'other'

	static function empty() returns Self
		return Self{a: Channel.mute, b: Port.off, c: Number.none, d: Flag.plain, e: Offset.back(0), f: Mixed.empty}
	end 'empty'
end 'Panel'

typealias Panels = Array with Panel

typealias Mixeds = Array with Mixed

function filledByte(mutates n Byte8)
	n = 255
end 'filledByte'

function negated(mutates d Tiny)
	d = -128
end 'negated'

function widened(mutates n Wide16)
	n = 65535
end 'widened'

function toggled(mutates b bool)
	b = not b
end 'toggled'

function painted(mutates c Color)
	c = Color.blue
end 'painted'

function halved(mutates x Share)
	x = -8.0
end 'halved'

function filled(mutates n Word32)
	n = u32.max
end 'filled'

function sunk(mutates n Back)
	n = i32.min
end 'sunk'

function later(mutates d Tiny)
	Scheduler.yield()
	d = -2
end 'later'

function changed(mutates panel Panel)
	match panel.a 'a'
		left(mutates v) then filledByte(v)
		right(mutates v) then filledByte(v)
		mute then return
	end 'a'
	match panel.b 'b'
		port(mutates n) then widened(n)
		delta(mutates d) then negated(d)
		off then return
	end 'b'
	match panel.c 'c'
		whole(mutates n) then filled(n)
		share(mutates x) then halved(x)
		none then return
	end 'c'
	match panel.d 'd'
		on(mutates b) then toggled(b)
		tint(mutates c) then painted(c)
		plain then return
	end 'd'
	match panel.e 'e'
		back(mutates n) then sunk(n)
		ahead(mutates n) then filled(n)
	end 'e'
	panel.f.bumped()
end 'changed'

function mixed(u Mixed) returns String
	return match u 'kind'
		small(n) gives "small {n}"
		empty gives "empty"
		big(n) gives "big {n}"
		signed(n) gives "signed {n}"
	end 'kind'
end 'mixed'

function shown(panel Panel)
	print("{channel(panel.a)}, {port(panel.b)}, {number(panel.c)}, {flag(panel.d)}, {offset(panel.e)}, {mixed(panel.f)}\n")
end 'shown'

function lentToACoroutine()
	var turned = Mixed.signed(2)
	match turned 'awaited'
		signed(mutates d) then await async later(d)
		small then return
		big then return
		empty then return
	end 'awaited'
	print("{mixed(turned)}\n")
end 'lentToACoroutine'

function main() returns ExitCode
	var first = Panel.make()
	var panels = Panels.create(0)
	panels.push(Panel.make())
	panels.push(Panel.make())
	var other = Panel.other()
	var empty = Panel.empty()
	var wrapped = Mixeds.create(0)
	wrapped.push(Mixed.big(u32.max))
	wrapped.push(Mixed.signed(-128))
	wrapped.push(Mixed.small(3))
	let before = HeapStats.threadAllocations()
	changed(first)
	changed(other)
	changed(empty)
	for mutates each in panels 'elements'
		changed(each)
		break 'elements'
	end 'elements'
	for mutates each in wrapped 'each'
		each.bumped()
	end 'each'
	let count = since(before)
	print("{count}\n")
	shown(first)
	shown(other)
	shown(empty)
	for each in panels 'panels'
		shown(each)
	end 'panels'
	for each in wrapped 'wrapped'
		print("{mixed(each)}; ")
	end 'wrapped'
	print("\n")
	lentToACoroutine()
	return 0
end 'main'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'
```
```stdout
0
right 255, delta -128, share -8.0, tint blue, back -2147483648, signed 0
left 255, port 65535, whole 4294967295, on true, ahead 4294967295, small 0
mute, off, none, plain, back 0, empty
right 255, delta -128, share -8.0, tint blue, back -2147483648, signed 0
right 1, delta 1, share 1.0, tint red, back 1, signed 1
big 4294967294; signed 127; small 4; 
signed -2
```
```exitcode
0
```

<!-- test: a-thrown-union-of-a-case-index-and-a-number-allocates-nothing -->
A thrown union of this kind is its word and one, so throwing it, catching it and throwing it again allocate nothing, whichever case and payload it has.
```maxon
// native-only: heapCounts
typealias Byte8 = int(0 to 255)

typealias Tiny = int(-128 to 127)

typealias Word32 = int(0 to u32.max)

typealias Share = float32(-8.0 to 8.0)

// Every case may be thrown: the first with a payload of 0, and the last of every bit set.
union Failed implements Error
	zero(n Byte8)
	high(n Tiny)
	all(n Word32)
	none
	share(x Share)
end 'Failed'

function fail(which Byte8) throws Failed
	if which == 0 then throw Failed.zero(0)
	if which == 1 then throw Failed.high(-128)
	if which == 2 then throw Failed.all(u32.max)
	if which == 3 then throw Failed.none
	if which == 4 then throw Failed.share(-1.0)
end 'fail'

function again(which Byte8) throws Failed
	try fail(which) otherwise (e) 'caught'
		throw e
	end 'caught'
end 'again'

function passed(which Byte8) throws Failed
	try again(which)
end 'passed'

function failed(u Failed) returns String
	return match u 'kind'
		zero(n) gives "zero {n}"
		high(n) gives "high {n}"
		all(n) gives "all {n}"
		none gives "none"
		share(x) gives "share {x}"
	end 'kind'
end 'failed'

function fetched(which Byte8) returns Byte8 throws Failed
	try fail(which)
	return 1
end 'fetched'

function handled(which Byte8) returns Failed
	try passed(which) otherwise (e) 'caught'
		return e
	end 'caught'
	return Failed.none
end 'handled'

function awaited(which Byte8) returns String
	let pending = async fetched(which)
	let n = try await pending otherwise (e) 'caught'
		return "failed {failed(e)}"
	end 'caught'
	return "made {n}"
end 'awaited'

typealias Faileds = Array with Failed

function main() returns ExitCode
	var seen = Faileds.filled(5, value: Failed.none)
	let before = HeapStats.threadAllocations()
	for which in 0 upto 5 'throws'
		try seen.set(which, value: handled(which as Byte8)) otherwise panic("set")
	end 'throws'
	let count = since(before)
	print("{count}\n")
	for each in seen 'seen'
		print("{failed(each)}; ")
	end 'seen'
	print("\n")
	for which in 0 upto 5 'others'
		print("{awaited(which as Byte8)}; ")
	end 'others'
	print("\n")
	return 0
end 'main'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'
```
```stdout
0
zero 0; high -128; all 4294967295; none; share -1.0; 
failed zero 0; failed high -128; failed all 4294967295; failed none; failed share -1.0; 
```
```exitcode
0
```

<!-- test: a-union-of-more-than-256-cases-of-byte-numbers-is-held-in-place -->
A union of more than 256 cases has an index of two bytes, and each case past the 256th is told apart, read, changed and thrown.
```maxon
// native-only: heapCounts
typealias Byte8 = int(0 to 255)

typealias Tiny = int(-128 to 127)

// Over 256 cases, so the index takes two bytes and a union of byte payloads is four bytes.
union Code implements Error
	first(n Byte8)
	c1
	c2
	c3
	c4
	c5
	c6
	c7
	c8
	c9
	c10
	c11
	c12
	c13
	c14
	c15
	c16
	c17
	c18
	c19
	c20
	c21
	c22
	c23
	c24
	c25
	c26
	c27
	c28
	c29
	c30
	c31
	c32
	c33
	c34
	c35
	c36
	c37
	c38
	c39
	c40
	c41
	c42
	c43
	c44
	c45
	c46
	c47
	c48
	c49
	c50
	c51
	c52
	c53
	c54
	c55
	c56
	c57
	c58
	c59
	c60
	c61
	c62
	c63
	c64
	c65
	c66
	c67
	c68
	c69
	c70
	c71
	c72
	c73
	c74
	c75
	c76
	c77
	c78
	c79
	c80
	c81
	c82
	c83
	c84
	c85
	c86
	c87
	c88
	c89
	c90
	c91
	c92
	c93
	c94
	c95
	c96
	c97
	c98
	c99
	c100
	c101
	c102
	c103
	c104
	c105
	c106
	c107
	c108
	c109
	c110
	c111
	c112
	c113
	c114
	c115
	c116
	c117
	c118
	c119
	c120
	c121
	c122
	c123
	c124
	c125
	c126
	c127
	c128
	c129
	c130
	c131
	c132
	c133
	c134
	c135
	c136
	c137
	c138
	c139
	c140
	c141
	c142
	c143
	c144
	c145
	c146
	c147
	c148
	c149
	c150
	c151
	c152
	c153
	c154
	c155
	c156
	c157
	c158
	c159
	c160
	c161
	c162
	c163
	c164
	c165
	c166
	c167
	c168
	c169
	c170
	c171
	c172
	c173
	c174
	c175
	c176
	c177
	c178
	c179
	c180
	c181
	c182
	c183
	c184
	c185
	c186
	c187
	c188
	c189
	c190
	c191
	c192
	c193
	c194
	c195
	c196
	c197
	c198
	c199
	c200
	c201
	c202
	c203
	c204
	c205
	c206
	c207
	c208
	c209
	c210
	c211
	c212
	c213
	c214
	c215
	c216
	c217
	c218
	c219
	c220
	c221
	c222
	c223
	c224
	c225
	c226
	c227
	c228
	c229
	c230
	c231
	c232
	c233
	c234
	c235
	c236
	c237
	c238
	c239
	c240
	c241
	c242
	c243
	c244
	c245
	c246
	c247
	c248
	c249
	c250
	c251
	c252
	c253
	c254
	c255
	c256
	c257
	c258
	c259
	c260
	c261
	c262
	c263
	c264
	c265
	c266
	c267
	c268
	c269
	c270
	c271
	c272
	c273
	c274
	c275
	c276
	c277
	c278
	c279
	c280
	c281
	c282
	c283
	c284
	c285
	c286
	c287
	c288
	c289
	c290
	c291
	c292
	c293
	c294
	c295
	c296
	c297
	c298
	last(n Tiny)
end 'Code'

typealias Codes = Array with Code

function name(u Code) returns String
	return match u 'kind'
		first(n) gives "first {n}"
		last(n) gives "last {n}"
		c1 gives "c1"
		c2 gives "c2"
		c3 gives "c3"
		c4 gives "c4"
		c5 gives "c5"
		c6 gives "c6"
		c7 gives "c7"
		c8 gives "c8"
		c9 gives "c9"
		c10 gives "c10"
		c11 gives "c11"
		c12 gives "c12"
		c13 gives "c13"
		c14 gives "c14"
		c15 gives "c15"
		c16 gives "c16"
		c17 gives "c17"
		c18 gives "c18"
		c19 gives "c19"
		c20 gives "c20"
		c21 gives "c21"
		c22 gives "c22"
		c23 gives "c23"
		c24 gives "c24"
		c25 gives "c25"
		c26 gives "c26"
		c27 gives "c27"
		c28 gives "c28"
		c29 gives "c29"
		c30 gives "c30"
		c31 gives "c31"
		c32 gives "c32"
		c33 gives "c33"
		c34 gives "c34"
		c35 gives "c35"
		c36 gives "c36"
		c37 gives "c37"
		c38 gives "c38"
		c39 gives "c39"
		c40 gives "c40"
		c41 gives "c41"
		c42 gives "c42"
		c43 gives "c43"
		c44 gives "c44"
		c45 gives "c45"
		c46 gives "c46"
		c47 gives "c47"
		c48 gives "c48"
		c49 gives "c49"
		c50 gives "c50"
		c51 gives "c51"
		c52 gives "c52"
		c53 gives "c53"
		c54 gives "c54"
		c55 gives "c55"
		c56 gives "c56"
		c57 gives "c57"
		c58 gives "c58"
		c59 gives "c59"
		c60 gives "c60"
		c61 gives "c61"
		c62 gives "c62"
		c63 gives "c63"
		c64 gives "c64"
		c65 gives "c65"
		c66 gives "c66"
		c67 gives "c67"
		c68 gives "c68"
		c69 gives "c69"
		c70 gives "c70"
		c71 gives "c71"
		c72 gives "c72"
		c73 gives "c73"
		c74 gives "c74"
		c75 gives "c75"
		c76 gives "c76"
		c77 gives "c77"
		c78 gives "c78"
		c79 gives "c79"
		c80 gives "c80"
		c81 gives "c81"
		c82 gives "c82"
		c83 gives "c83"
		c84 gives "c84"
		c85 gives "c85"
		c86 gives "c86"
		c87 gives "c87"
		c88 gives "c88"
		c89 gives "c89"
		c90 gives "c90"
		c91 gives "c91"
		c92 gives "c92"
		c93 gives "c93"
		c94 gives "c94"
		c95 gives "c95"
		c96 gives "c96"
		c97 gives "c97"
		c98 gives "c98"
		c99 gives "c99"
		c100 gives "c100"
		c101 gives "c101"
		c102 gives "c102"
		c103 gives "c103"
		c104 gives "c104"
		c105 gives "c105"
		c106 gives "c106"
		c107 gives "c107"
		c108 gives "c108"
		c109 gives "c109"
		c110 gives "c110"
		c111 gives "c111"
		c112 gives "c112"
		c113 gives "c113"
		c114 gives "c114"
		c115 gives "c115"
		c116 gives "c116"
		c117 gives "c117"
		c118 gives "c118"
		c119 gives "c119"
		c120 gives "c120"
		c121 gives "c121"
		c122 gives "c122"
		c123 gives "c123"
		c124 gives "c124"
		c125 gives "c125"
		c126 gives "c126"
		c127 gives "c127"
		c128 gives "c128"
		c129 gives "c129"
		c130 gives "c130"
		c131 gives "c131"
		c132 gives "c132"
		c133 gives "c133"
		c134 gives "c134"
		c135 gives "c135"
		c136 gives "c136"
		c137 gives "c137"
		c138 gives "c138"
		c139 gives "c139"
		c140 gives "c140"
		c141 gives "c141"
		c142 gives "c142"
		c143 gives "c143"
		c144 gives "c144"
		c145 gives "c145"
		c146 gives "c146"
		c147 gives "c147"
		c148 gives "c148"
		c149 gives "c149"
		c150 gives "c150"
		c151 gives "c151"
		c152 gives "c152"
		c153 gives "c153"
		c154 gives "c154"
		c155 gives "c155"
		c156 gives "c156"
		c157 gives "c157"
		c158 gives "c158"
		c159 gives "c159"
		c160 gives "c160"
		c161 gives "c161"
		c162 gives "c162"
		c163 gives "c163"
		c164 gives "c164"
		c165 gives "c165"
		c166 gives "c166"
		c167 gives "c167"
		c168 gives "c168"
		c169 gives "c169"
		c170 gives "c170"
		c171 gives "c171"
		c172 gives "c172"
		c173 gives "c173"
		c174 gives "c174"
		c175 gives "c175"
		c176 gives "c176"
		c177 gives "c177"
		c178 gives "c178"
		c179 gives "c179"
		c180 gives "c180"
		c181 gives "c181"
		c182 gives "c182"
		c183 gives "c183"
		c184 gives "c184"
		c185 gives "c185"
		c186 gives "c186"
		c187 gives "c187"
		c188 gives "c188"
		c189 gives "c189"
		c190 gives "c190"
		c191 gives "c191"
		c192 gives "c192"
		c193 gives "c193"
		c194 gives "c194"
		c195 gives "c195"
		c196 gives "c196"
		c197 gives "c197"
		c198 gives "c198"
		c199 gives "c199"
		c200 gives "c200"
		c201 gives "c201"
		c202 gives "c202"
		c203 gives "c203"
		c204 gives "c204"
		c205 gives "c205"
		c206 gives "c206"
		c207 gives "c207"
		c208 gives "c208"
		c209 gives "c209"
		c210 gives "c210"
		c211 gives "c211"
		c212 gives "c212"
		c213 gives "c213"
		c214 gives "c214"
		c215 gives "c215"
		c216 gives "c216"
		c217 gives "c217"
		c218 gives "c218"
		c219 gives "c219"
		c220 gives "c220"
		c221 gives "c221"
		c222 gives "c222"
		c223 gives "c223"
		c224 gives "c224"
		c225 gives "c225"
		c226 gives "c226"
		c227 gives "c227"
		c228 gives "c228"
		c229 gives "c229"
		c230 gives "c230"
		c231 gives "c231"
		c232 gives "c232"
		c233 gives "c233"
		c234 gives "c234"
		c235 gives "c235"
		c236 gives "c236"
		c237 gives "c237"
		c238 gives "c238"
		c239 gives "c239"
		c240 gives "c240"
		c241 gives "c241"
		c242 gives "c242"
		c243 gives "c243"
		c244 gives "c244"
		c245 gives "c245"
		c246 gives "c246"
		c247 gives "c247"
		c248 gives "c248"
		c249 gives "c249"
		c250 gives "c250"
		c251 gives "c251"
		c252 gives "c252"
		c253 gives "c253"
		c254 gives "c254"
		c255 gives "c255"
		c256 gives "c256"
		c257 gives "c257"
		c258 gives "c258"
		c259 gives "c259"
		c260 gives "c260"
		c261 gives "c261"
		c262 gives "c262"
		c263 gives "c263"
		c264 gives "c264"
		c265 gives "c265"
		c266 gives "c266"
		c267 gives "c267"
		c268 gives "c268"
		c269 gives "c269"
		c270 gives "c270"
		c271 gives "c271"
		c272 gives "c272"
		c273 gives "c273"
		c274 gives "c274"
		c275 gives "c275"
		c276 gives "c276"
		c277 gives "c277"
		c278 gives "c278"
		c279 gives "c279"
		c280 gives "c280"
		c281 gives "c281"
		c282 gives "c282"
		c283 gives "c283"
		c284 gives "c284"
		c285 gives "c285"
		c286 gives "c286"
		c287 gives "c287"
		c288 gives "c288"
		c289 gives "c289"
		c290 gives "c290"
		c291 gives "c291"
		c292 gives "c292"
		c293 gives "c293"
		c294 gives "c294"
		c295 gives "c295"
		c296 gives "c296"
		c297 gives "c297"
		c298 gives "c298"
	end 'kind'
end 'name'

function fail(consumes code Code) throws Code
	throw code
end 'fail'

function thrown(consumes code Code) returns Code
	try fail(code) otherwise (e) 'caught'
		return e
	end 'caught'
	return Code.c1
end 'thrown'

function since(before HeapCount) returns HeapCount
	return try HeapStats.threadAllocations() - before otherwise panic("a counter only rises")
end 'since'

function negate(mutates code Code)
	match code 'change'
		last(mutates n) then n = -1
		first then return
		c1 then return
		c2 then return
		c3 then return
		c4 then return
		c5 then return
		c6 then return
		c7 then return
		c8 then return
		c9 then return
		c10 then return
		c11 then return
		c12 then return
		c13 then return
		c14 then return
		c15 then return
		c16 then return
		c17 then return
		c18 then return
		c19 then return
		c20 then return
		c21 then return
		c22 then return
		c23 then return
		c24 then return
		c25 then return
		c26 then return
		c27 then return
		c28 then return
		c29 then return
		c30 then return
		c31 then return
		c32 then return
		c33 then return
		c34 then return
		c35 then return
		c36 then return
		c37 then return
		c38 then return
		c39 then return
		c40 then return
		c41 then return
		c42 then return
		c43 then return
		c44 then return
		c45 then return
		c46 then return
		c47 then return
		c48 then return
		c49 then return
		c50 then return
		c51 then return
		c52 then return
		c53 then return
		c54 then return
		c55 then return
		c56 then return
		c57 then return
		c58 then return
		c59 then return
		c60 then return
		c61 then return
		c62 then return
		c63 then return
		c64 then return
		c65 then return
		c66 then return
		c67 then return
		c68 then return
		c69 then return
		c70 then return
		c71 then return
		c72 then return
		c73 then return
		c74 then return
		c75 then return
		c76 then return
		c77 then return
		c78 then return
		c79 then return
		c80 then return
		c81 then return
		c82 then return
		c83 then return
		c84 then return
		c85 then return
		c86 then return
		c87 then return
		c88 then return
		c89 then return
		c90 then return
		c91 then return
		c92 then return
		c93 then return
		c94 then return
		c95 then return
		c96 then return
		c97 then return
		c98 then return
		c99 then return
		c100 then return
		c101 then return
		c102 then return
		c103 then return
		c104 then return
		c105 then return
		c106 then return
		c107 then return
		c108 then return
		c109 then return
		c110 then return
		c111 then return
		c112 then return
		c113 then return
		c114 then return
		c115 then return
		c116 then return
		c117 then return
		c118 then return
		c119 then return
		c120 then return
		c121 then return
		c122 then return
		c123 then return
		c124 then return
		c125 then return
		c126 then return
		c127 then return
		c128 then return
		c129 then return
		c130 then return
		c131 then return
		c132 then return
		c133 then return
		c134 then return
		c135 then return
		c136 then return
		c137 then return
		c138 then return
		c139 then return
		c140 then return
		c141 then return
		c142 then return
		c143 then return
		c144 then return
		c145 then return
		c146 then return
		c147 then return
		c148 then return
		c149 then return
		c150 then return
		c151 then return
		c152 then return
		c153 then return
		c154 then return
		c155 then return
		c156 then return
		c157 then return
		c158 then return
		c159 then return
		c160 then return
		c161 then return
		c162 then return
		c163 then return
		c164 then return
		c165 then return
		c166 then return
		c167 then return
		c168 then return
		c169 then return
		c170 then return
		c171 then return
		c172 then return
		c173 then return
		c174 then return
		c175 then return
		c176 then return
		c177 then return
		c178 then return
		c179 then return
		c180 then return
		c181 then return
		c182 then return
		c183 then return
		c184 then return
		c185 then return
		c186 then return
		c187 then return
		c188 then return
		c189 then return
		c190 then return
		c191 then return
		c192 then return
		c193 then return
		c194 then return
		c195 then return
		c196 then return
		c197 then return
		c198 then return
		c199 then return
		c200 then return
		c201 then return
		c202 then return
		c203 then return
		c204 then return
		c205 then return
		c206 then return
		c207 then return
		c208 then return
		c209 then return
		c210 then return
		c211 then return
		c212 then return
		c213 then return
		c214 then return
		c215 then return
		c216 then return
		c217 then return
		c218 then return
		c219 then return
		c220 then return
		c221 then return
		c222 then return
		c223 then return
		c224 then return
		c225 then return
		c226 then return
		c227 then return
		c228 then return
		c229 then return
		c230 then return
		c231 then return
		c232 then return
		c233 then return
		c234 then return
		c235 then return
		c236 then return
		c237 then return
		c238 then return
		c239 then return
		c240 then return
		c241 then return
		c242 then return
		c243 then return
		c244 then return
		c245 then return
		c246 then return
		c247 then return
		c248 then return
		c249 then return
		c250 then return
		c251 then return
		c252 then return
		c253 then return
		c254 then return
		c255 then return
		c256 then return
		c257 then return
		c258 then return
		c259 then return
		c260 then return
		c261 then return
		c262 then return
		c263 then return
		c264 then return
		c265 then return
		c266 then return
		c267 then return
		c268 then return
		c269 then return
		c270 then return
		c271 then return
		c272 then return
		c273 then return
		c274 then return
		c275 then return
		c276 then return
		c277 then return
		c278 then return
		c279 then return
		c280 then return
		c281 then return
		c282 then return
		c283 then return
		c284 then return
		c285 then return
		c286 then return
		c287 then return
		c288 then return
		c289 then return
		c290 then return
		c291 then return
		c292 then return
		c293 then return
		c294 then return
		c295 then return
		c296 then return
		c297 then return
		c298 then return
	end 'change'
end 'negate'

function main() returns ExitCode
	var codes = Codes.filled(6, value: Code.c1)
	let before = HeapStats.threadAllocations()
	try codes.set(0, value: Code.first(255)) otherwise panic("set")
	try codes.set(1, value: Code.c256) otherwise panic("set")
	try codes.set(2, value: Code.c257) otherwise panic("set")
	try codes.set(3, value: Code.last(-128)) otherwise panic("set")
	try codes.set(4, value: Code.c298) otherwise panic("set")
	try codes.set(5, value: Code.first(0)) otherwise panic("set")
	var changed = Code.last(1)
	negate(changed)
	let a = thrown(Code.last(127))
	let b = thrown(Code.c258)
	let count = since(before)
	print("{count}\n")
	for each in codes 'codes'
		print("{name(each)} {each.ordinal}; ")
	end 'codes'
	print("\n{name(changed)}, {name(a)}, {name(b)}\n")
	return 0
end 'main'
```
```stdout
0
first 255 0; c256 256; c257 257; last -128 299; c298 298; first 0 0; 
last -1, last 127, c258
```
```exitcode
0
```

<!-- test: a-union-over-a-type-parameter-takes-the-form-its-argument-gives-it -->
A union over a generic type's parameter is a case index and its number, a number and its case's word, or a box, as the argument makes it, and each is kept, changed, thrown as another union and matched alike in a generic record's field, array, map and tuple.
```maxon
typealias Byte = int(0 to 255)

typealias Sb = int(-128 to 127)

typealias Dw = int(0 to u32.max)

typealias Qw = int(0 to u64.max)

typealias Level = int(0 to 1000)

typealias Bytes = Array with Byte

typealias Maker = function(Byte) returns Byte

union G uses T implements Error
	a(v T)
	b(v T)
	e
end 'G'

union I implements Error
	x(v Byte)
	y(v Sb)
	z
end 'I'

union Opt
	some(u I)
	none
end 'Opt'

union Deep
	one(u I)
	two(o Opt)
	num(n Dw)
	nil
end 'Deep'

union Tree
	leaf(i I)
	node(l Forest, k I)
	nix
end 'Tree'

typealias Forest = Array with Tree

typealias GB = G with Byte

typealias GS = G with Sb

typealias GQ = G with Qw

typealias GStr = G with String

typealias GArr = G with Bytes

typealias GI = G with I

typealias GF = G with Maker

typealias GL = G with Level

type Hold uses T
	typealias Gs = Array with G with T
	typealias Key = int(0 to 9)
	typealias Gm = Map with (Key, G with T)

	export var k as Byte
	export var g as G with T
	export var l as Byte
	export var gs as Gs
	export var m as Gm
	export var p as (Byte, G with T, Byte)

	static function make(v T, w T) returns Self where T implements Copyable
		var gs = Gs.create(0)
		gs.push(G.a(v.clone()))
		gs.push(G.b(w.clone()))
		gs.push(G.e)
		var m = Gm.create()
		m.upsert(1, value: G.b(w.clone()))
		m.upsert(2, value: G.e)
		return Self{k: 170, g: G.b(v.clone()), l: 85, gs: gs, m: m, p: (1, G.a(w.clone()), 2)}
	end 'make'

	function turn(mutates self, v T) where T implements Copyable
		for mutates x in self.gs 'x'
			match x 'k'
				a(mutates y) then y = v.clone()
				b(_) then x = G.a(v.clone())
				e then x = G.b(v.clone())
			end 'k'
		end 'x'
		match self.g 'g'
			a(_) then self.g = G.e
			b(mutates y) then y = v.clone()
			e then self.g = G.a(v.clone())
		end 'g'
		match self.p.1 'p'
			a(mutates y) then y = v.clone()
			b(_) then self.p.1 = G.e
			e then return
		end 'p'
	end 'turn'

	function code() returns String
		var s = "{self.k}{self.g.name}{self.l} {self.p.0}{self.p.1.name}{self.p.2}"
		for x in self.gs 'x'
			s = "{s} {x.name}"
		end 'x'
		let one = try self.m.get(1) otherwise return "lost"
		let two = try self.m.get(2) otherwise return "lost"
		let three = self.m.contains(3)
		return "{s} {one.ordinal}{two.ordinal}{three}"
	end 'code'

	function raised(i Byte) throws G with T where T implements Copyable
		let x = try self.gs.get(i as ElementIndex) otherwise return
		throw x.clone()
	end 'raised'
end 'Hold'

typealias HB = Hold with Byte

typealias HS = Hold with Sb

typealias HQ = Hold with Qw

typealias HStr = Hold with String

typealias HArr = Hold with Bytes

typealias HI = Hold with I

typealias HL = Hold with Level

function iText(i I) returns String
	return match i 'k'
		x(v) gives "x{v}"
		y(v) gives "y{v}"
		z gives "z"
	end 'k'
end 'iText'

function treeText(t Tree) returns String
	return match t 'k'
		leaf(i) gives iText(i)
		node(l, k) gives forestText(l, k: k)
		nix gives "nix"
	end 'k'
end 'treeText'

function forestText(l Forest, k I) returns String
	var s = "{iText(k)}["
	for x in l 'x'
		s = "{s}{treeText(x)} "
	end 'x'
	return "{s}]"
end 'forestText'

function deepText(d Deep) returns String
	return match d 'k'
		one(u) gives "one {iText(u)}"
		two(o) gives optText(o)
		num(n) gives "num {n}"
		nil gives "nil"
	end 'k'
end 'deepText'

function optText(o Opt) returns String
	return match o 'k'
		some(u) gives "some {iText(u)}"
		none gives "none"
	end 'k'
end 'optText'

function bumpI(mutates i I)
	match i 'k'
		x(mutates v) then v = 255
		y(mutates v) then v = -128
		z then i = I.y(-1)
	end 'k'
end 'bumpI'

function bumpO(mutates o Opt)
	match o 'o'
		some(mutates u) then bumpI(u)
		none then o = Opt.some(I.z)
	end 'o'
end 'bumpO'

// toI and toStr throw each of a union's cases on as another union's, whose form is another.
function toI(i Byte) throws I
	var h = HB.make(0, w: 255)
	try h.raised(i) otherwise (e) 'e'
		throw match e 'k'
			a(v) gives I.x(v)
			b(v) gives I.y(try v as Sb otherwise -7)
			e gives I.z
		end 'k'
	end 'e'
end 'toI'

function toStr(i Byte) throws GStr
	try toI(i) otherwise (e) 'e'
		throw match e 'k'
			x(v) gives GStr.a("x{v}")
			y(v) gives GStr.b("y{v}")
			z gives GStr.e
		end 'k'
	end 'e'
end 'toStr'

function main() returns ExitCode
	var b = HB.make(0, w: 255)
	var s = HS.make(-128, w: 127)
	var q = HQ.make(0, w: u64.max)
	var t = HStr.make("", w: "a string long enough to take its own memory")
	var r = HArr.make(Bytes from [1, 2], w: Bytes.create(0))
	var i = HI.make(I.x(7), w: I.y(-7))
	var l = HL.make(0, w: 1000)
	for n in 0 upto 3 'n'
		print("{b.code()}|{s.code()}|{q.code()}|{t.code()}|{r.code()}|{i.code()}|{l.code()}\n")
		b.turn(n as Byte)
		s.turn(-1)
		q.turn(u64.max)
		t.turn("t{n}")
		r.turn(Bytes from [9])
		i.turn(I.z)
		l.turn(999)
	end 'n'
	for x in b.gs 'x'
		match x 'k'
			a(v) then print("a{v} ")
			b(v) then print("b{v} ")
			e then print("e ")
		end 'k'
	end 'x'
	for x in s.gs 'xs'
		match x 'k'
			a(v) then print("a{v} ")
			b(v) then print("b{v} ")
			e then print("e ")
		end 'k'
	end 'xs'
	for x in i.gs 'xi'
		match x 'k'
			a(v) then print("a{iText(v)} ")
			b(v) then print("b{iText(v)} ")
			e then print("e ")
		end 'k'
	end 'xi'
	print("\n")
	for n in 0 upto 4 'c'
		try toStr(n as Byte) otherwise (e) 'e'
			match e 'k'
				a(v) then print("a{v} ")
				b(v) then print("b{v} ")
				e then print("e ")
			end 'k'
		end 'e'
	end 'c'
	print("\n")
	var ds = [Deep.one(I.x(200)), Deep.two(Opt.some(I.y(-3))), Deep.two(Opt.none), Deep.num(u32.max), Deep.nil, Deep.one(I.z)]
	for mutates d in ds 'd'
		print("{deepText(d)} ")
		match d 'k'
			one(mutates u) then bumpI(u)
			two(mutates o) then bumpO(o)
			num(mutates n) then n = 0
			nil then d = Deep.one(I.z)
		end 'k'
		print("{deepText(d)}, ")
	end 'd'
	var f = Forest.create(0)
	f.push(Tree.leaf(I.y(-128)))
	f.push(Tree.nix)
	var g = Forest.create(0)
	g.push(Tree.node(f, k: I.x(255)))
	g.push(Tree.leaf(I.z))
	print("\n{treeText(Tree.node(g, k: I.y(5)))}\n")
	print("{sizeof(GB)} {sizeof(GS)} {sizeof(GQ)} {sizeof(GStr)} {sizeof(GArr)} {sizeof(GI)} {sizeof(GF)} {sizeof(GL)} {sizeof(Opt)} {sizeof(Deep)} {sizeof(HB)} {sizeof(HQ)}\n")
	return 0
end 'main'
```
```stdout
170b85 1a2 a b e 12false|170b85 1a2 a b e 12false|170b85 1a2 a b e 12false|170b85 1a2 a b e 12false|170b85 1a2 a b e 12false|170b85 1a2 a b e 12false|170b85 1a2 a b e 12false
170b85 1a2 a a b 12false|170b85 1a2 a a b 12false|170b85 1a2 a a b 12false|170b85 1a2 a a b 12false|170b85 1a2 a a b 12false|170b85 1a2 a a b 12false|170b85 1a2 a a b 12false
170b85 1a2 a a a 12false|170b85 1a2 a a a 12false|170b85 1a2 a a a 12false|170b85 1a2 a a a 12false|170b85 1a2 a a a 12false|170b85 1a2 a a a 12false|170b85 1a2 a a a 12false
a2 a2 a2 a-1 a-1 a-1 az az az 
ax0 by-7 e 
one x200 one x255, some y-3 some y-128, none some z, num 4294967295 num 0, nil one z, one z one y-1, 
y5[x255[y-128 nix ] z ]
2 2 16 8 8 8 8 4 8 8 72 120
```
```exitcode
0
```

<!-- test: a-payload-lent-to-a-call-from-a-union-of-a-case-index-and-a-number-reaches-the-union -->
A payload of every width lent to a call from a local, a record's field and an element of an array is changed in the union that holds it, and the case stays.
```maxon
enum Color
	red
	green
	blue
end 'Color'

typealias Which = int(0 to 100)

typealias Byte = int(0 to 255)

typealias Sb = int(-128 to 127)

typealias W = int(0 to 65535)

typealias Ws = int(-32768 to 32767)

typealias D = int(0 to u32.max)

typealias Ds = int(i32.min to i32.max)

typealias F = float32(-8.0 to 8.0)

typealias B1 = bits(1)

typealias B32 = bits(32)

union Ua implements Error
	p0(v Byte)
	p1(v Sb)
	p2(v bool)
	p3(v Color)
	p4(v B1)
	e5
end 'Ua'

typealias AUa = Array with Ua

function chUa(mutates u Ua)
	match u 'k'
		p0(mutates v) then bumpByte(v)
		p1(mutates v) then bumpSb(v)
		p2(mutates v) then bumpbool(v)
		p3(mutates v) then bumpColor(v)
		p4(mutates v) then bumpB1(v)
		e5 then print("none ")
	end 'k'
end 'chUa'

union Uc implements Error
	p0(v Byte)
	p1(v Sb)
	p2(v W)
	p3(v Ws)
	p4(v D)
	p5(v Ds)
	p6(v F)
	p7(v B1)
	p8(v B32)
	p9(v bool)
	p10(v Color)
	e11
end 'Uc'

typealias AUc = Array with Uc

function chUc(mutates u Uc)
	match u 'k'
		p0(mutates v) then bumpByte(v)
		p1(mutates v) then bumpSb(v)
		p2(mutates v) then bumpW(v)
		p3(mutates v) then bumpWs(v)
		p4(mutates v) then bumpD(v)
		p5(mutates v) then bumpDs(v)
		p6(mutates v) then bumpF(v)
		p7(mutates v) then bumpB1(v)
		p8(mutates v) then bumpB32(v)
		p9(mutates v) then bumpbool(v)
		p10(mutates v) then bumpColor(v)
		e11 then print("none ")
	end 'k'
end 'chUc'

function bumpByte(mutates v Byte)
	print("")
	v = 255
	print("b{v} ")
end 'bumpByte'

function bumpSb(mutates v Sb)
	print("")
	v = -1
	print("b{v} ")
end 'bumpSb'

function bumpW(mutates v W)
	print("")
	v = 256
	print("b{v} ")
end 'bumpW'

function bumpWs(mutates v Ws)
	print("")
	v = 32767
	print("b{v} ")
end 'bumpWs'

function bumpD(mutates v D)
	print("")
	v = 2147483648
	print("b{v} ")
end 'bumpD'

function bumpDs(mutates v Ds)
	print("")
	v = -1
	print("b{v} ")
end 'bumpDs'

function bumpF(mutates v F)
	print("")
	v = 8.0
	print("b{v} ")
end 'bumpF'

function bumpB1(mutates v B1)
	print("")
	v = 0
	print("b{v} ")
end 'bumpB1'

function bumpB32(mutates v B32)
	print("")
	v = 1
	print("b{v} ")
end 'bumpB32'

function bumpbool(mutates v bool)
	print("")
	v = false
	print("b{v} ")
end 'bumpbool'

function bumpColor(mutates v Color)
	print("")
	v = Color.blue
	print("b{v.name} ")
end 'bumpColor'

type Rec
	export var k as bool
	export var ua as Ua
	export var uc as Uc
	export var l as bool

	static function make(consumes ua Ua, consumes uc Uc) returns Self
		return Self{k: true, ua: ua, uc: uc, l: true}
	end 'make'
end 'Rec'

function mkUa(i Which) returns Ua
	return match i 'i'
		0 gives Ua.p0(0)
		1 gives Ua.p1(-128)
		2 gives Ua.p2(true)
		3 gives Ua.p3(Color.green)
		4 gives Ua.p4(1)
		5 gives Ua.e5
		default gives Ua.e5
	end 'i'
end 'mkUa'

function mkUc(i Which) returns Uc
	return match i 'i'
		0 gives Uc.p0(0)
		1 gives Uc.p1(-128)
		2 gives Uc.p2(65535)
		3 gives Uc.p3(-32768)
		4 gives Uc.p4(4294967295)
		5 gives Uc.p5(-2147483648)
		6 gives Uc.p6(-0.5)
		7 gives Uc.p7(1)
		8 gives Uc.p8(4294967295)
		9 gives Uc.p9(true)
		10 gives Uc.p10(Color.green)
		11 gives Uc.e11
		default gives Uc.e11
	end 'i'
end 'mkUc'

function textUc(u Uc) returns String
	return match u 'k'
		p0(v) gives "p0 {v}"
		p1(v) gives "p1 {v}"
		p2(v) gives "p2 {v}"
		p3(v) gives "p3 {v}"
		p4(v) gives "p4 {v}"
		p5(v) gives "p5 {v}"
		p6(v) gives "p6 {v}"
		p7(v) gives "p7 {v}"
		p8(v) gives "p8 {v}"
		p9(v) gives "p9 {v}"
		p10(v) gives "p10 {v.name}"
		e11 gives "e11"
	end 'k'
end 'textUc'

function main() returns ExitCode
	for i in 0 upto 12 'l'
		var xUa = mkUa(i)
		var lUa = AUa.create(0)
		lUa.push(mkUa(i))
		lUa.push(mkUa(i + 1))
		var xUc = mkUc(i)
		var lUc = AUc.create(0)
		lUc.push(mkUc(i))
		lUc.push(mkUc(i + 1))
		var r = Rec.make(mkUa(i), uc: mkUc(i))
		chUa(xUa)
		chUa(r.ua)
		for mutates q in lUa 'qUa'
			chUa(q)
		end 'qUa'
		chUc(xUc)
		chUc(r.uc)
		for mutates q in lUc 'qUc'
			chUc(q)
		end 'qUc'
		print("| {r.k} {xUa.name} {r.ua.name} {textUc(xUc)} {textUc(r.uc)} {r.l}")
		for q in lUc 'after'
			print(" {textUc(q)}")
		end 'after'
		print("\n")
	end 'l'
	print("{sizeof(Ua)} {sizeof(Uc)} {sizeof(Rec)}\n")
	return 0
end 'main'
```
```stdout
b255 b255 b255 b-1 b255 b255 b255 b-1 | true p0 p0 p0 255 p0 255 true p0 255 p1 -1
b-1 b-1 b-1 bfalse b-1 b-1 b-1 b256 | true p1 p1 p1 -1 p1 -1 true p1 -1 p2 256
bfalse bfalse bfalse bblue b256 b256 b256 b32767 | true p2 p2 p2 256 p2 256 true p2 256 p3 32767
bblue bblue bblue b0 b32767 b32767 b32767 b2147483648 | true p3 p3 p3 32767 p3 32767 true p3 32767 p4 2147483648
b0 b0 b0 none b2147483648 b2147483648 b2147483648 b-1 | true p4 p4 p4 2147483648 p4 2147483648 true p4 2147483648 p5 -1
none none none none b-1 b-1 b-1 b8.0 | true e5 e5 p5 -1 p5 -1 true p5 -1 p6 8.0
none none none none b8.0 b8.0 b8.0 b0 | true e5 e5 p6 8.0 p6 8.0 true p6 8.0 p7 0
none none none none b0 b0 b0 b1 | true e5 e5 p7 0 p7 0 true p7 0 p8 1
none none none none b1 b1 b1 bfalse | true e5 e5 p8 1 p8 1 true p8 1 p9 false
none none none none bfalse bfalse bfalse bblue | true e5 e5 p9 false p9 false true p9 false p10 blue
none none none none bblue bblue bblue none | true e5 e5 p10 blue p10 blue true p10 blue e11
none none none none none none none none | true e5 e5 e11 e11 true e11 e11
2 8 16
```
```exitcode
0
```
