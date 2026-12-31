---
feature: mm-trace
status: stable
keywords: mm-trace, allocation, heap, HeapStats, constant data, union, debug stream
category: tooling
---
# mm-trace

## Documentation

These cases count what a construct allocates. Each reads `HeapStats.threadAllocations()` (and `threadFrees()` where
the frees are the point) before and after the construct, and holds the difference to the figure the construct must
cost. A reading counts the boxes the program allocates on the running thread, and the runtime's own records are left
out, so a window that brackets only the construct measures that construct.

The cases pin three kinds of cost:

- a module-level `let` whose value is known before the program runs is laid out in the executable's data, so nothing
  runs before `main` to build it and a read of it allocates nothing;
- a String built by interpolation is one allocation, and appending to it grows one buffer;
- a union of one case that carries a managed record and one that carries nothing is that record's word, with 0 for the
  other case, so constructing one allocates only its payload.

`#if debugstream(true)` is a build predicate: a build given `--debugstream`, as the runner builds a test that carries
`<!-- LogTrace -->`, takes its arm, and any other build leaves it out.

## Tests

<!-- test: appending-to-a-string-allocates-no-record-per-append -->
Appending to a String in place (`s = "{s}ab"`) grows one buffer: an append that fits allocates nothing, and one that does
not moves the bytes to a buffer the growth policy doubles and frees the one it leaves. Sixty-four appends of two bytes
build 128 bytes with at most one allocation per doubling, seven, and every buffer but the last is freed inside the window.
A record per append would cost one allocation per append.
```maxon
typealias PieceCount = int(0 to 64)

function built(pieces PieceCount) returns String
	var s = ""
	for _ in 0 upto pieces 'eachPiece'
		s = "{s}ab"
	end 'eachPiece'
	return s
end 'built'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let s = built(64)
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if s.byteLength() != 128 'length'
		return 1
	end 'length'
	if allocs > 7 'perAppend'
		return 2
	end 'perAppend'
	if (try frees + 1 otherwise panic("out of range")) != allocs 'growth'
		return 3
	end 'growth'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: debugstream-predicate-selects-the-traced-arm -->
⭐ **`#if debugstream` IS A BUILD PREDICATE, AND A TRACED BUILD TAKES ITS ARM.** The flag is decided
before any token is filtered, so it is a token-tier predicate like `os` and `arch`, not a per-program
usage bit. The runner builds a `LogTrace` case with `--debugstream`, so the arm runs: the program prints and answers 1,
where its untraced twin below answers 0. The arm writes no event, so the log is empty.
<!-- LogTrace -->
```maxon
function main() returns ExitCode
	#if debugstream(true)
		let n = 7
		let s = "traced {n}"
		print(s)
		return 1
	#else
		return 0
	#endif
end 'main'
```
```stdout
traced 7
```
```exitcode
1
```

<!-- test: debugstream-predicate-drops-the-arm-untraced -->
The untraced twin of the case above: the arm is filtered out at the token tier, so the program neither
allocates nor prints, and the `#else` arm's exit code says which one ran.
```maxon
function main() returns ExitCode
	#if debugstream(true)
		let n = 7
		let s = "traced {n}"
		print(s)
		return 1
	#else
		return 0
	#endif
end 'main'
```
```exitcode
0
```

<!-- test: an-interpolated-string-is-one-allocation-and-print-adds-none -->
An interpolated `String` longer than the 15 bytes a String holds in its own words costs ONE allocation: every part is
written into place in one buffer, with no scratch of its own. `print` reads the bytes where they are, so it allocates
nothing, and the String's drop frees the one buffer. **If the window counts two allocations, either the interpolation or
`print` made a copy.**
```maxon
typealias Number = int(0 to 1000)

function show(n Number)
	let s = "value {n} is held on the heap"
	print(s)
end 'show'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	show(42)
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if allocs != 1 'allocs'
		return 1
	end 'allocs'
	if frees != 1 'frees'
		return 2
	end 'frees'
	return 0
end 'main'
```
```stdout
value 42 is held on the heap
```
```exitcode
0
```

<!-- test: module-let-byte-string-read-allocates-no-record-per-read -->
A module-scope `let` holding a byte string literal is ONE array for the whole program, the literal's own, so READING it
costs nothing: three reads of the same global stand between two readings of the allocation count, and the count does not
move. A binding that built its array again at each read would cost one record per read, and on a hot path that is the
dominant allocation in the program.
```maxon
let Keyword = b"critsplit"

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let first = try Keyword.count() - 9 otherwise panic("short keyword")
	let a = try Keyword.get(first) otherwise 0
	let b = try Keyword.get(first + 1) otherwise 0
	let c = try Keyword.get(first + 2) otherwise 0
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if allocs != 0 'perRead'
		return 2
	end 'perRead'
	return 0 if a + b + c == 318 else 1
end 'main'
```
```exitcode
0
```

<!-- test: module-let-array-globals-cost-no-allocation-at-all -->
A module-scope `let` holding an array LITERAL, and one holding an empty container, are both constants: their
bytes are decided when the program is compiled and nothing about them can change while it runs. Each is laid out in
the executable's data and every read addresses it there, so nothing runs before `main` to build either and a read of
either allocates nothing.

**A per-process cost is not a hot path, and that is not why this is pinned.** A global the program builds at run time
is a heap record with a reference count, and a reference count is a word two worker threads can step at once. A
constant that lives in the image has no such word. The allocation is the observable; the shared mutable word is the
reason.

Both shapes appear because they reach the image by different routes — a literal's elements are its own bytes,
an empty container's are the absence of any — and a change that images one and forgets the other leaves a
global that still allocates.
```maxon
typealias Num = int(0 to 1000)

typealias NumArray = Array with Num

let Literal = [7, 9, 11]

let Empty = NumArray.create(0)

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let n = Empty.count()
	let a = try Literal.get(n) otherwise 0
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if allocs != 0 'perRead'
		return 2
	end 'perRead'
	return 0 if a == 7 and n == 0 else 1
end 'main'
```
```exitcode
0
```

<!-- test: module-let-string-array-costs-no-allocation -->
A module-scope `let` holding an array of string LITERALS is a constant twice over: the array never changes,
and neither does any element. So reading it costs nothing.

⭐ **THIS IS THE SHAPE THAT NEEDS A POINTER BETWEEN TWO PIECES OF THE IMAGE, WHICH IS WHY IT IS PINNED APART FROM
THE ARRAYS ABOVE.** A byte string's element bytes live in its own blob and a scalar array's live inline, so
each is ONE piece and the only address it needs is its own. An array of strings is a table of strings whose bytes are
the literals' own, so the element buffer has to name other bytes of the image: a word the link writes and the loader
moves. Built at run time rather than laid out, the global would cost its record and its buffer at each read, and a
durable store of a constant string into a run-time array would take a private copy of each.
```maxon
let Headings = ["## Deferred", "## Notes"]

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let first = try Headings.get(0) otherwise ""
	let second = try Headings.get(1) otherwise ""
	let count = Headings.count()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if allocs != 0 'perRead'
		return 99
	end 'perRead'
	return try (first.byteLength() + second.byteLength() + (count as BytePos)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
21
```

<!-- test: a-payload-free-union-case-let-costs-no-allocation -->
⭐ **A UNION CASE THAT CARRIES NOTHING IS A CONSTANT.** `Column.unwritten`
holds a tag and no payload, so every value of it is the same value — there is nothing to construct and
nothing a holder could write. Reading it and matching it allocate nothing.

⚠ **THE PROPERTY BELONGS TO THE CASE, NOT TO THE UNION.** `Column` is not a payload-free type — its
`entries` case carries an array. What is constant is the VALUE `Column.unwritten`, and a `let` bound to it can never
become an `entries`.
```maxon
typealias Count = int(0 to 100)

typealias CountArray = Array with Count

union Column
	unwritten
	entries(items CountArray)
end 'Column'

let NoColumn = Column.unwritten

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let written = match NoColumn 'probe'
		unwritten gives 0
		entries(c) gives c.count()
	end 'probe'
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if allocs != 0 'perRead'
		return 2
	end 'perRead'
	return 0 if written == 0 else 1
end 'main'
```
```exitcode
0
```

<!-- test: a-payload-carrying-union-case-let-is-data-that-holds-its-payload -->
⭐ **A CASE WHOSE PAYLOAD IS KNOWN BEFORE THE PROGRAM RUNS IS DATA, AND THE DATA HOLDS THE PAYLOAD.** `Slot` has two
cases that carry a payload, so it is held in a box. Both bindings below name cases of it: `Slot.empty` carries nothing,
and `Slot.filled(7)` carries a 7 the checker knows, so each is a box laid out in the executable's data, payload and all.
Reading both allocates nothing, and the program answers the 7 the data holds. A layout that left the payload out would
answer something else; one that built the box at run time would count an allocation.
```maxon
typealias Tally = int(0 to 100)

union Slot
	empty
	filled(n Tally)
	pair(low Tally, high Tally)
end 'Slot'

let NoSlot = Slot.empty

let SevenSlot = Slot.filled(7)

function tallyOf(s Slot, repeat bool = true) returns Tally
	let tally = match s 'kind'
		empty gives 0
		filled(n) gives n
		pair(low, high) gives low + high
	end 'kind'
	if repeat and tallyOf(s, repeat: false) != tally then panic("unstable tally")
	return try tally as Tally otherwise panic("out of range")
end 'tallyOf'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let none = tallyOf(NoSlot)
	let seven = tallyOf(SevenSlot)
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if allocs != 0 'perRead'
		return 99
	end 'perRead'
	if none != 0 'anEmptyCaseCarriesNothing'
		return 1
	end 'anEmptyCaseCarriesNothing'
	return seven as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: a-record-of-empty-containers-made-in-a-body-allocates-its-arrays -->
The guard against over-laying-out: a record whose fields default to empty containers is built where a body makes it, and the
body writes them. Each field starts as the shared empty array, so `Facts.create()` allocates nothing and `tally`'s record,
which does not outlive it, lives in the frame. A push gives its field an array of its own, a box and a buffer, which the
record's drop frees, four and four; a second record made after is empty again. Only a module-level `let` is laid out in the
data; a value a body makes is never read from there, since the body may write it.
```maxon
typealias Count = int(0 to 1000)

typealias CountArray = Array with Count

typealias NameArray = Array with String

type Facts
	export var counts = CountArray.create(0)
	export var names = NameArray.create(0)

	static function create() returns Facts
		return Self{}
	end 'create'
end 'Facts'

function tally() returns Count
	let facts = Facts.create()
	return try facts.counts.count() + facts.names.count() otherwise panic("out of range")
end 'tally'

function written() returns Count
	var facts = Facts.create()
	facts.counts.push(1)
	facts.names.push("one")
	return try facts.counts.count() + facts.names.count() otherwise panic("out of range")
end 'written'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let total = tally()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if allocs != 0 'allocs'
		return 1
	end 'allocs'
	if frees != 0 'frees'
		return 2
	end 'frees'
	let pushed = written()
	let grownAllocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let grownFrees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if pushed != 2 or grownAllocs != 4 'grownAllocs'
		return 3
	end 'grownAllocs'
	if grownFrees != 4 'grownFrees'
		return 4
	end 'grownFrees'
	if tally() != 0 'sharedStillEmpty'
		return 5
	end 'sharedStillEmpty'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: module-let-array-of-zero-capacity-costs-no-allocation -->
`Items.create(0)` is the empty array, so a module-scope `let` of it is laid out in the data, and reading it allocates
nothing. The not-zeroed spelling of a zero capacity is the same empty array.
```maxon
typealias Key = int(0 to 1000)

typealias Items = Array with Key

let NoItems = Items.create(0)

let NoMoreItems = Items.create(0, zeroed: false)

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let total = NoItems.count() + NoMoreItems.count()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	if allocs != 0 'perRead'
		return 99
	end 'perRead'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: an-unboxed-union-local-costs-no-box -->
⭐ **A UNION OF ONE MANAGED RECORD IS A WORD, NOT A BOX.** `Holder` has one case that carries a `Body` and one
that carries nothing, so a value of it is the `Body` pointer, with 0 for the other case. Constructing it allocates
the `Body` and nothing else, and dropping it frees the `Body`: one allocation and one free, where a box would cost two of
each.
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

function held(mass Mass) returns Holder
	return Holder.holding(Body.create(mass))
end 'held'

function massOf(mass Mass) returns Mass
	let h = held(mass)
	return match h 'probe'
		holding(b) gives b.mass
		empty gives 0
	end 'probe'
end 'massOf'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let mass = massOf(5)
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if allocs != 1 'allocs'
		return 98
	end 'allocs'
	if frees != 1 'frees'
		return 99
	end 'frees'
	return mass as ExitCode
end 'main'
```
```exitcode
5
```

<!-- test: an-unboxed-union-record-field-costs-no-box -->
The same word stored in a record field. The `Shelf` is moved into an array made with room for it, so it is a box and
not a frame area: the array, the `Shelf` and the `Body` are the only allocations, and all three are freed. A boxed
`Holder` would make it four.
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

type Shelf
	export var held as Holder

	static function create() returns Self
		return Self{held: Holder.holding(Body.create(6))}
	end 'create'
end 'Shelf'

typealias Shelves = Array with Shelf

function massOnShelf() returns Mass
	var shelves = Shelves.create(1, zeroed: false)
	shelves.push(Shelf.create())
	let shelf = shelves.get(0)
	return match shelf.held 'probe'
		holding(b) gives b.mass
		empty gives 0
	end 'probe'
end 'massOnShelf'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let mass = massOnShelf()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if allocs != 3 'allocs'
		return 98
	end 'allocs'
	if frees != 3 'frees'
		return 99
	end 'frees'
	return mass as ExitCode
end 'main'
```
```exitcode
6
```

<!-- test: an-unboxed-union-array-element-costs-no-box -->
The same word as an array element: the array, the buffer its first push moves it to and the `Body` are the only
allocations, and all three are freed.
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

function firstMass() returns Mass
	var all = HolderArray.create(0)
	all.push(Holder.holding(Body.create(7)))
	all.push(Holder.empty)
	let first = all.get(0)
	return match first 'probe'
		holding(b) gives b.mass
		empty gives 0
	end 'probe'
end 'firstMass'

function main() returns ExitCode
	let allocsBefore = HeapStats.threadAllocations()
	let freesBefore = HeapStats.threadFrees()
	let mass = firstMass()
	let allocs = try HeapStats.threadAllocations() - allocsBefore otherwise panic("a counter falls")
	let frees = try HeapStats.threadFrees() - freesBefore otherwise panic("a counter falls")
	if allocs != 3 'allocs'
		return 98
	end 'allocs'
	if frees != 3 'frees'
		return 99
	end 'frees'
	return mass as ExitCode
end 'main'
```
```exitcode
7
```
