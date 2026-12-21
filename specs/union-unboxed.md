---
feature: union-unboxed
status: experimental
keywords: [union, payload, unboxed, tagged pointer, ownership, drop]
category: ownership
---

# Unboxed Single-Pointer Unions

## Documentation

A `union` whose every case carries no payload or exactly one managed record is stored without a heap box:
one machine word holding the payload pointer and, in its low three bits, the case tag. Creating one
allocates nothing but the payload; dropping one releases the payload it holds.

A union is stored this way when all of these hold:

- it has at most seven cases that carry a payload and at most 32767 cases in all. A union of at most seven
  cases tags each by declaration position from one (tag zero is the empty word). A larger one gives its
  payload cases the tags one to seven in declaration order and its payload-free cases the keys after them,
  in declaration order; a payload-free case whose key is past seven is stored as that key shifted left by 48,
  a word no heap address can equal, so only the payload cases count against the seven tags;
- it declares no `implements` clause;
- every case has no payload, or one whose type is a `String`, a `Character`, a struct, or an array, map or
  other generic-instance record;
- it is declared in source (the compiler's own request and reply unions are boxed).

Any other union keeps the heap box. The two forms behave alike: the same ownership, the same `match`, the same
diagnostics.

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
Eight cases that carry a payload exceed the seven tags a word can hold, so this union is boxed; it behaves as the word form does.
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

<!-- test: an-error-union-keeps-its-box -->
A union that implements `Error` is thrown by its box pointer, so it stays boxed and still carries its payload.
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

service Counter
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
	h.handle.shutdown()
	h.wait()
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

service Store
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
	h.handle.shutdown()
	h.wait()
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

service Store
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
	h.handle.shutdown()
	h.wait()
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
Three words hold one `Shape` payload while a fourth reference travels with the send. The share walk meets the payload record once, as a view of an immutable union, and the owners outside the graph are tolerated exactly as they were when the payload sat behind a box.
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

service Store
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
	h.handle.shutdown()
	h.wait()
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

service Store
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
	h.handle.shutdown()
	h.wait()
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

service Store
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
	h.handle.shutdown()
	h.wait()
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

service Store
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
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
1 8 1 4 1
```
```exitcode
0
```
