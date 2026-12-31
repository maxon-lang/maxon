---
feature: inline-records
status: experimental
keywords: [type, packed, word, bits, ranged, sizeof, memory]
category: memory
---

## Documentation

# Records of words

A `type` whose every field is a word that has nothing to drop (a ranged integer, a `bits(n)` alias, a `bool`) and which declares no destructor is held in place wherever a function holds it. A literal, a `.clone()`, a local, a parameter, a result, an element of an array, a field of a record and a captured variable allocate nothing: an array keeps the words of its elements in its own buffer, and a call passes them as it passes numbers. A program that counts its allocations with `HeapStats.allocationsLive()` reads the same count before and after building, passing, cloning and pushing such records.

Each field takes the bytes of its type at the next multiple of them, in the order of the declaration, and the record is padded to its widest: `sizeof` of a record of two `int(0 to u32.max)` fields is 8 and of a `bits(64)` field alone is 8. An array of such a record has the same size per element.

A field's range is checked where the value arrives, as for every record: a literal past the range is refused (`E3005`), as is a value of another type, and a computed value that may not fit is refused (`E3057`). A field's alias is resolved as the file declaring the `type` sees the name.

`==` on a record calls the type's own `equals`, and a type without one is refused (`E3005`). `Hashable` and `Equatable` conformance is the ordinary rule, so such a record is a `Map` key like any other, and a record that implements an interface widens into it. A union case may hold one.

There is no identity operator: `is` after an operand is a syntax error (`E2010`), so two names are compared by value.

## Tests

## Tests

<!-- test: inline-records.no-allocation-for-an-inline-record -->
A hundred records of two word fields are built into a reserved array, so the live allocation count does not move; a `create` that allocated would make the program exit 100. The array is reserved before the first reading so no buffer growth lands between the two.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

typealias PairArray = Array with Pair

function main() returns ExitCode
	var holder = PairArray.create(0)
	holder.reserve(100)
	let before = HeapStats.allocationsLive()
	for i in 0 upto 100 'build'
		holder.push(Pair.create(i, hi: i * 2))
	end 'build'
	let after = HeapStats.allocationsLive()
	var sum = 0 as Half
	for p in holder 'read'
		sum = try sum + p.lo otherwise panic("out of range")
	end 'read'
	if sum != 4950 'values'
		return 1
	end 'values'
	return try (after - before) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.mixed-widths-round-trip -->
Five fields of five different ranges read back as written, and the record is four single bytes and two at offset 4, so the exit code is 6. The wide fields carry every bit set, so a read that masked short would print the wrong number.
```maxon
typealias Quad = int(0 to 3)

typealias Nib = int(0 to 15)

typealias Octet = int(0 to u8.max)

typealias Wide = int(0 to u16.max)

type Mixed
	export let flag as bool
	export let q as Quad
	export let nib as Nib
	export let b as Octet
	export let w as Wide

	static function create(flag bool, q Quad, nib Nib, b Octet, w Wide) returns Self
		return Self{flag: flag, q: q, nib: nib, b: b, w: w}
	end 'create'
end 'Mixed'

function main() returns ExitCode
	let top = Mixed.create(true, q: 3, nib: 15, b: 255, w: 65535)
	let bottom = Mixed.create(false, q: 0, nib: 0, b: 0, w: 0)
	print("{top.flag} {top.q} {top.nib} {top.b} {top.w}\n")
	print("{bottom.flag} {bottom.q} {bottom.nib} {bottom.b} {bottom.w}\n")
	return sizeof(Mixed)
end 'main'
```
```exitcode
6
```
```stdout
true 3 15 255 65535
false 0 0 0 0
```

<!-- test: inline-records.bits-alias-field -->
Four `bits(n)` fields read back as written. They lie at 0, 1, 4 and 8, and the record is padded to the 4 of its widest, so the exit code is 12. The two wide fields carry every bit set, so a read that sign-extended or masked short would print the wrong number.
```maxon
typealias Nib4 = bits(4)

typealias Word32 = bits(32)

typealias Half16 = bits(16)

type Packed
	export let a as Nib4
	export let b as Nib4
	export let w as Word32
	export let h as Half16

	static function create(a Nib4, b Nib4, w Word32, h Half16) returns Self
		return Self{a: a, b: b, w: w, h: h}
	end 'create'
end 'Packed'

function main() returns ExitCode
	let p = Packed.create(15, b: 9, w: 0xFFFFFFFF, h: 0xFFFF)
	print("{p.a} {p.b} {p.w} {p.h}\n")
	return sizeof(Packed)
end 'main'
```
```exitcode
12
```
```stdout
15 9 4294967295 65535
```

<!-- test: inline-records.array-of-word-records-pushes-allocate-nothing -->
<!-- tier: stdlib -->
A record of two `Half` fields is held in an array's buffer in place, four bytes to a field, so 500 pushes into a reserved array allocate nothing and the stride is 8 bytes; boxing every element would exit 3.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

typealias PairArray = Array with Pair

function main() returns ExitCode
	var arr = PairArray.create(0)
	arr.reserve(500)
	let before = HeapStats.allocationsLive()
	for i in 0 upto 500 'push'
		arr.push(Pair.create(i, hi: i))
	end 'push'
	let after = HeapStats.allocationsLive()
	if arr.managed.elementSize() != 8 'stride'
		return 2
	end 'stride'
	if after != before 'alloc'
		return 3
	end 'alloc'
	var sum = 0 as Half
	for p in arr 'read'
		sum = try sum + p.lo otherwise panic("out of range")
	end 'read'
	if sum != 124750 'values'
		return 4
	end 'values'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.map-key-survives-rehash -->
A record of word fields is a `Map` key that is copied rather than retained, and building 500 of them allocates nothing; allocating each key would exit 2. The keys are built into a reserved array and measured there, apart from the inserts, because the map's own columns allocate whatever the key is.
```maxon
typealias Coord = int(0 to u16.max)

type Point implements Hashable, Equatable
	export let x as Coord
	export let y as Coord

	static function create(x Coord, y Coord) returns Self
		return Self{x: x, y: y}
	end 'create'

	function hash() returns HashValue
		return x * 31 + y
	end 'hash'

	function equals(other Self) returns bool
		return x == other.x and y == other.y
	end 'equals'
end 'Point'

typealias PointArray = Array with Point

typealias PointMap = Map with (Point, Coord)

function main() returns ExitCode
	var keys = PointArray.create(0)
	keys.reserve(500)
	let before = HeapStats.allocationsLive()
	for i in 0 upto 500 'build'
		keys.push(Point.create(i, y: i + 1))
	end 'build'
	let after = HeapStats.allocationsLive()
	var m = PointMap.create()
	for k in keys 'insert'
		m.upsert(k.clone(), value: k.x)
	end 'insert'
	var found = 0 as Count
	for k in keys 'lookup'
		if m.contains(k) 'hit'
			found = try found + 1 otherwise panic("out of range")
		end 'hit'
	end 'lookup'
	if found != 500 'missing'
		return 1
	end 'missing'
	if after != before 'alloc'
		return 2
	end 'alloc'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.a-static-let-is-image-data -->
Control: a `static let` of such a record is image data, so nothing is live when `main` starts.
The recursive call keeps the pair crossing a call boundary so the reads exercise both fields in the image.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half
	static let origin = Pair{lo: 1, hi: 2}
end 'Pair'

function checkPair(pair Pair, repeat bool) returns ExitCode
	if pair.lo != 1 then return 90
	if pair.hi != 2 then return 91
	if repeat and checkPair(pair, repeat: false) != 0 then panic("unstable pair")
	return 0
end 'checkPair'

function main() returns ExitCode
	let live = HeapStats.allocationsLive()
	let result = checkPair(Pair.origin, repeat: true)
	if result != 0 then return result
	return try live as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.passed-and-returned-through-functions -->
Such a record crosses a call as numbers do, so neither call allocates; a `create` in the callee that allocated would exit 2.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

function bumped(p Pair) returns Pair
	return Pair.create(try p.lo + 1 otherwise panic("out of range"), hi: try p.hi + 1 otherwise panic("out of range"))
end 'bumped'

function main() returns ExitCode
	let a = Pair.create(1, hi: 10)
	let before = HeapStats.allocationsLive()
	let b = bumped(a)
	let c = bumped(b)
	let after = HeapStats.allocationsLive()
	if c.lo != 3 'lo'
		return 1
	end 'lo'
	if c.hi != 12 'hi'
		return 1
	end 'hi'
	if after != before 'alloc'
		return 2
	end 'alloc'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.captured-by-a-closure -->
Control: a captured record of words is held in the closure's environment, so calling the closure allocates nothing. The bracket is around the calls, not around the closure literal, because the environment itself is allocated whatever it holds.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let p = Pair.create(3, hi: 4)
	let sum = function() gives try p.lo + p.hi otherwise panic("out of range")
	let before = HeapStats.allocationsLive()
	let first = sum()
	let second = sum()
	let after = HeapStats.allocationsLive()
	if first != 7 'firstValue'
		return 1
	end 'firstValue'
	if second != 7 'secondValue'
		return 1
	end 'secondValue'
	if after != before 'alloc'
		return 2
	end 'alloc'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.clone-is-the-identity -->
Cloning a record of words copies the words, so `clone()` allocates nothing; making a second allocation would exit 2.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let p = Pair.create(5, hi: 6)
	let before = HeapStats.allocationsLive()
	let q = p.clone()
	let after = HeapStats.allocationsLive()
	if q.lo != 5 'lo'
		return 1
	end 'lo'
	if q.hi != 6 'hi'
		return 1
	end 'hi'
	if after != before 'alloc'
		return 2
	end 'alloc'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.is-on-an-inline-record-is-refused -->
Two inline records are two words and there is no record for the two names to share, so `is` is
refused with the diagnostic every primitive already gets.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let a = Pair.create(1, hi: 2)
	let b = Pair.create(1, hi: 2)
	if a is b 'same'
		return 1
	end 'same'
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:16:7: Expected a label but got 'is'
```

<!-- test: inline-records.try-otherwise-over-a-factory-returning-one -->
A throwing factory hands back its record on the success path and the `otherwise` arm supplies another, so neither arm allocates; allocating in both branches would exit 2.
```maxon
typealias Half = int(0 to u32.max)

enum MakeError implements Error
	tooBig
end 'MakeError'

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'

	static function make(n Half) returns Self throws MakeError
		if n > 2 'refuse'
			throw MakeError.tooBig
		end 'refuse'
		return Self{lo: n, hi: n + 1}
	end 'make'
end 'Pair'

function main() returns ExitCode
	let before = HeapStats.allocationsLive()
	let good = try Pair.make(1) otherwise Pair.create(0, hi: 0)
	let bad = try Pair.make(3) otherwise Pair.create(0, hi: 0)
	let after = HeapStats.allocationsLive()
	if good.lo != 1 'goodLo'
		return 1
	end 'goodLo'
	if good.hi != 2 'goodHi'
		return 1
	end 'goodHi'
	if bad.lo != 0 'badLo'
		return 1
	end 'badLo'
	if bad.hi != 0 'badHi'
		return 1
	end 'badHi'
	if after != before 'alloc'
		return 2
	end 'alloc'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.a-var-field-stays-a-heap-record -->
Control: a record of two `Half` fields is two 4-byte numbers, so `sizeof` is 8 whether the fields are `var` or `let`.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export var lo as Half
	export var hi as Half
end 'Pair'

function main() returns ExitCode
	return sizeof(Pair)
end 'main'
```
```exitcode
8
```

<!-- test: inline-records.a-signed-field-stays-a-heap-record -->
Control: a record of two signed fields over the whole of 64 bits is two words, 16.
```maxon
typealias Signed = int(i64.min to i64.max)

type Span
	export let low as Signed
	export let high as Signed

	static function create(low Signed, high Signed) returns Self
		return Self{low: low, high: high}
	end 'create'
end 'Span'

function main() returns ExitCode
	return sizeof(Span)
end 'main'
```
```exitcode
16
```

<!-- test: inline-records.sixty-five-bits-stays-a-heap-record -->
Control: a whole-word field beside a single flag is 9 bytes, padded to the word's alignment, so `sizeof` is 16.
```maxon
typealias Word = bits(64)

type Flagged
	export let w as Word
	export let flag as bool

	static function create(w Word, flag bool) returns Self
		return Self{w: w, flag: flag}
	end 'create'
end 'Flagged'

function main() returns ExitCode
	return sizeof(Flagged)
end 'main'
```
```exitcode
16
```

<!-- test: inline-records.a-generic-record-of-words-allocates-nothing-when-held -->
A record of two `Half` fields held by a generic type: a record of words is held in place, so constructing an instance and pushing it into a reserved array allocates nothing, as it does for a type that is not generic. The instance is pushed so the value is held and the reading cannot be flattened by a promotion.
```maxon
typealias Half = int(0 to u32.max)

type Box uses T
	export let a as T
	export let b as T

	static function create(a T, b T) returns Self where T implements Copyable
		return Self{a: a.clone(), b: b.clone()}
	end 'create'
end 'Box'

typealias HalfBox = Box with Half

typealias HalfBoxArray = Array with HalfBox

function main() returns ExitCode
	var holder = HalfBoxArray.create(0)
	holder.reserve(4)
	let before = HeapStats.allocationsLive()
	holder.push(HalfBox.create(1, b: 2))
	let after = HeapStats.allocationsLive()
	if holder.count() != 1 'held'
		return 1
	end 'held'
	if (try after - before otherwise panic("out of range")) != 0 'alloc'
		return 2
	end 'alloc'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.a-nonzero-lower-bound-stays-a-heap-record -->
Control: a range that starts at 1 takes the bytes of its bounds like any other, one here, so two such fields are 2.
```maxon
typealias Tri = int(1 to 3)

type Duo
	export let a as Tri
	export let b as Tri

	static function create(a Tri, b Tri) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Duo'

function main() returns ExitCode
	return sizeof(Duo)
end 'main'
```
```exitcode
2
```

<!-- test: inline-records.field-range-check-at-the-door -->
Control: a field's declared range is checked where the value arrives, and a literal past the range is refused before the program runs.
```maxon
typealias Quad = int(0 to 3)

type Packed
	export let q as Quad
	export let r as Quad

	static function create() returns Self
		return Self{q: 4, r: 0}
	end 'create'
end 'Packed'

function main() returns ExitCode
	let p = Packed.create()
	return p.q + p.r
end 'main'
```
```maxoncstderr
error E3005: specs/inline-records/inline-records.field-range-check-at-the-door.maxon:9:15: Value 4 is outside the range of 'Quad' (int(0 to 3))
```

<!-- test: inline-records.error.a-sum-that-may-not-fit-the-second-field-is-refused -->
A sum of two in-range values of the field's own alias, written for the second field of a record, may not fit it: the sum is refused where it is written (E3057), and no check at the field's door runs at run time.
```maxon
typealias Nib = int(0 to 15)

type Duo
	export let a as Nib
	export let b as Nib

	static function create(a Nib, b Nib) returns Self
		return Self{a: a, b: b + b}
	end 'create'
end 'Duo'

function main() returns ExitCode
	let d = Duo.create(1, b: 8)
	return d.a + d.b
end 'main'
```
```maxoncstderr
error E3057: <fragment>:9:26: the result of '+' may be above the maximum of Nib, 15; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: inline-records.error.a-sum-that-may-not-fit-the-first-field-is-refused -->
The same sum written for the first field is refused in the same way (E3057).
```maxon
typealias Nib = int(0 to 15)

type Duo
	export let a as Nib
	export let b as Nib

	static function create(a Nib, b Nib) returns Self
		return Self{a: a + a, b: b}
	end 'create'
end 'Duo'

function main() returns ExitCode
	let d = Duo.create(8, b: 1)
	return d.a + d.b
end 'main'
```
```maxoncstderr
error E3057: <fragment>:9:20: the result of '+' may be above the maximum of Nib, 15; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: inline-records.as-a-field-of-a-heap-record -->
Control: a record held by another counts by its own fields, 8 bytes aligned to 4, and the word after it lies at 8, so the outer record's size is 16.
```maxon
typealias Half = int(0 to u32.max)

typealias Integer = int(i64.min to i64.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

type Outer
	export var p as Pair
	export var n as Integer

	static function create(p Pair, n Integer) returns Self
		return Self{p: p.clone(), n: n}
	end 'create'
end 'Outer'

function main() returns ExitCode
	return sizeof(Outer)
end 'main'
```
```exitcode
16
```

<!-- test: inline-records.equals-still-dispatches -->
Control: `==` on a record calls the type's own `equals`, and a record of words is no exception.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'

	function equals(other Self) returns bool
		return lo == other.lo and hi == other.hi
	end 'equals'
end 'Pair'

function main() returns ExitCode
	let p = Pair.create(7, hi: 8)
	let q = Pair.create(7, hi: 8)
	if p == q 'same'
		return 0
	end 'same'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.no-equals-is-still-refused -->
Control: a type with no `equals` cannot be compared, and holding its words in place does not give it word equality.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let p = Pair.create(1, hi: 2)
	let q = Pair.create(1, hi: 2)
	if p == q 'eq'
		return 1
	end 'eq'
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/inline-records/inline-records.no-equals-is-still-refused.maxon:16:7: cannot compare two values of 'Pair' with '==': 'Pair' declares no 'equals', so the comparison would be answered by the two values' addresses; declare 'equals', or compare the contents explicitly
```

<!-- test: inline-records.as-an-existential -->
Control: a record of words widens into an interface, and the method dispatches through the interface.
```maxon
typealias Half = int(0 to u32.max)

interface Describable
	function describe() returns String
end 'Describable'

type Pair implements Describable
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'

	function describe() returns String
		return "{lo}/{hi}"
	end 'describe'
end 'Pair'

function show(item Describable) returns String
	return item.describe()
end 'show'

function main() returns ExitCode
	print("{show(Pair.create(2, hi: 5))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2/5
```

<!-- test: inline-records.a-sole-whole-word-field -->
Control: one 64-bit field is the whole record, so the literal is the field's own value and the read is the word unmasked. Every bit is set, so a read that masked, shifted or sign-extended would print a different number, and the size is 8.
```maxon
typealias Word = bits(64)

type Handle
	export let w as Word

	static function create(w Word) returns Self
		return Self{w: w}
	end 'create'
end 'Handle'

function main() returns ExitCode
	let h = Handle.create(0xFFFFFFFFFFFFFFFF)
	print("{h.w}\n")
	return sizeof(Handle)
end 'main'
```
```exitcode
8
```
```stdout
18446744073709551615
```

<!-- test: inline-records.as-a-union-payload -->
Control: a union payload that is a record of words has nothing to retain or drop, so the case round-trips through a `match` and both fields read back.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

union Slot
	empty
	filled(p Pair)
end 'Slot'

function main() returns ExitCode
	let s = Slot.filled(Pair.create(7, hi: 3))
	match s 'slot'
		empty then return 1
		filled(p) then return try (p.lo + p.hi) as ExitCode otherwise panic("out of range")
	end 'slot'
end 'main'
```
```exitcode
10
```

<!-- test: inline-records.a-contested-alias-is-read-in-the-declaring-file -->
A field's range is read through the alias the declaring file means. `wide/wide.maxon` declares `Wide` as the whole signed span and never names `Packed`; `packed/packed.maxon`, in another directory, declares its own `Wide` and the type built on it, so `Packed` is two fields of `int(0 to u32.max)`. Both declarations are unmarked, so each file sees one `Wide`, and `main` names each through its module. `Packed` is two 4-byte numbers, so its size is 8.
```maxon
// --- file: wide/wide.maxon
typealias Wide = int(i64.min to i64.max)

export function widest(v ExitCode) returns ExitCode
	let w = v as Wide
	let below = w - 1
	return try below as ExitCode otherwise panic("out of range")
end 'widest'

// --- file: packed/packed.maxon
typealias Wide = int(0 to u32.max)

export type Packed
	let lo as Wide
	let hi as Wide

	export static function create(lo Count, hi Count) returns Self
		return Self{lo: try lo as Wide otherwise panic("out of range"), hi: try hi as Wide otherwise panic("out of range")}
	end 'create'
end 'Packed'

export function packedSize() returns ExitCode
	return sizeof(Packed)
end 'packedSize'

export function packedFault(p Packed) returns ExitCode
	if p.lo != 4294967295 'lo'
		return 1
	end 'lo'
	if p.hi != 7 'hi'
		return 2
	end 'hi'
	return 0
end 'packedFault'

// --- file: main.maxon
function main() returns ExitCode
	let p = packed.Packed.create(4294967295, hi: 7)
	let fault = packed.packedFault(p)
	if fault != 0 'fault'
		return fault
	end 'fault'
	if wide.widest(100) != 99 'wide'
		return 3
	end 'wide'
	return packed.packedSize()
end 'main'
```
```exitcode
8
```

<!-- test: inline-records.a-factory-handed-another-inline-record-for-a-field -->
A field declared at a ranged alias handed a whole record is the argument mismatch, E3005, not a value taken from the other record.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half

	static function create(lo Half, hi Half) returns Self
		return Self{lo: lo, hi: hi}
	end 'create'
end 'Pair'

function main() returns ExitCode
	let inner = Pair.create(1, hi: 2)
	let outer = Pair.create(inner, hi: 3)
	return 0 if outer.hi == 3 else 1
end 'main'
```
```maxoncstderr
error E3005: specs/inline-records/inline-records.a-factory-handed-another-inline-record-for-a-field.maxon:15:19: argument type mismatch for 'lo': expected 'Half', got 'Pair'
```
