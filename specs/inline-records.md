---
feature: inline-records
status: experimental
keywords: [type, inline, packed, word, bits, ranged, sizeof, memory]
category: memory
---

## Documentation

# Inline packed records

A `type` whose whole shape fits one machine word is not a heap record: its value IS the word. The
qualification is inferred, with no new syntax and no annotation — a type qualifies when **every** field is
`let`, **every** field's declared type is an unsigned zero-based ranged alias (`int(0 to N)`), a `bits(n)`
alias or `bool`, the type takes no type parameters and carries no `where` clause, it has at least one
field, and the fields' storage widths sum to **64 bits or fewer**. A field's storage width is the array
element ladder the language already uses: `int(0 to 1)` and `bool` take 1 bit, `int(0 to 3)` 2,
`int(0 to 15)` 4, `int(0 to u8.max)` 8, `int(0 to u16.max)` 16, `int(0 to u32.max)` 32, anything wider 64,
and `bits(n)` takes its own `n`.

A field's alias is resolved **as the file declaring the `type` sees the name**, exactly as that field's
range check resolves it. A name two files declare differently is therefore two aliases, and whether a
type qualifies is decided by the declaration in scope where the type is written.

The word is laid out **first field in the low bits, each following field immediately above it**. The first
field occupies bits `0 .. w0-1`, the second `w0 .. w0+w1-1`, and so on. A `Self{…}` assembles the word by
shifting each field into its place — each field range-checked at its door exactly as a heap record's is —
and a field read extracts it with a shift and a mask.

Because the value is a word and not a box:

- `sizeof(T)` is **8**, whatever the fields sum to.
- A local, a parameter and a return are the word itself. A field of a heap record is one 8-byte slot, and
  `Array with T` is a dense 8-byte trivial element.
- Nothing is allocated, retained, released, cloned or destroyed: there is no `__clone_` and no
  `__destruct_`, and a module-level `let` of one is image data with nothing to run before `main`.
- `clone()` is the **identity** — the copy is the same word.
- `is` and `is not` are **refused with E3068**, the diagnostic every primitive already gets: there is no
  record for two names to share.
- `==` keeps the ordinary record rule — it calls the type's own `equals`, and a type without one is E3005.
  `Hashable` and `Equatable` conformance is unchanged, so an inline record is a `Map` key like any other.

**Enum fields do not qualify.** A type with an enum field is a heap record, as is every type that fails
any part of the rule above — a `var` field, a signed or non-zero-based range, a type parameter, or fields
summing past 64 bits.

## Tests

<!-- test: inline-records.two-u32-fields-are-one-word -->
<!-- skip: language difference: sizeof and a buffer's elementSize() give minimaxon's layout, which packs no element narrower than a byte, holds a String of up to 15 bytes in its two words, an interface value in one word and each field of a record in a word of its own, where maxon bit-packs and inlines (README, Where it differs from Maxon: sizeof gives minimaxon's layout; elementSize() is what sizeof gives for the element) -->
Two 32-bit fields sum to exactly 64 bits, so `Pair` is one word and `sizeof` is 8; as a two-slot heap
record the program would exit 16.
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
	return sizeof(Pair)
end 'main'
```
```exitcode
8
```

<!-- test: inline-records.no-allocation-for-an-inline-record -->
A hundred inline records are a hundred words, so the live allocation count does not move; a `create`
that boxed would make the program exit 100. The holder is reserved before the first reading so no buffer
growth lands between the two.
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
<!-- skip: language difference: sizeof and a buffer's elementSize() give minimaxon's layout, which packs no element narrower than a byte, holds a String of up to 15 bytes in its two words, an interface value in one word and each field of a record in a word of its own, where maxon bit-packs and inlines (README, Where it differs from Maxon: sizeof gives minimaxon's layout; elementSize() is what sizeof gives for the element) -->
Five fields of five different widths sum to 31 bits and pack into one word, so the exit code is 8; a
five-slot heap record would read the values back correctly and exit with that record's size instead.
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
8
```
```stdout
true 3 15 255 65535
false 0 0 0 0
```

<!-- test: inline-records.bits-alias-field -->
<!-- skip: language difference: sizeof and a buffer's elementSize() give minimaxon's layout, which packs no element narrower than a byte, holds a String of up to 15 bytes in its two words, an interface value in one word and each field of a record in a word of its own, where maxon bit-packs and inlines (README, Where it differs from Maxon: sizeof gives minimaxon's layout; elementSize() is what sizeof gives for the element) -->
Four `bits(n)` fields sum to 56 bits, so `Packed` is one word and the exit code is 8; a four-slot heap
record would exit with its size instead. The two wide fields carry every bit set, so a field read
that sign-extended or masked short would print the wrong number.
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
8
```
```stdout
15 9 4294967295 65535
```

<!-- test: inline-records.array-of-inline-records-is-eight-byte-strided -->
<!-- skip: language difference: sizeof and a buffer's elementSize() give minimaxon's layout, which packs no element narrower than a byte, holds a String of up to 15 bytes in its two words, an interface value in one word and each field of a record in a word of its own, where maxon bit-packs and inlines (README, Where it differs from Maxon: sizeof gives minimaxon's layout; elementSize() is what sizeof gives for the element) -->
<!-- tier: stdlib -->
An inline record is a trivial 8-byte element, so 500 pushes into a reserved array allocate nothing; a
boxed element has the same 8-byte stride (a pointer), but boxing every element would exit 3.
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
	let arr = PairArray.create(0)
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
		sum = sum + p.lo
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
An inline record on the primitive road is a `Map` key that is copied rather than retained, and
building 500 of them allocates nothing — boxing each key would exit 2. The keys are
built into a reserved holder and measured there, apart from the inserts, because the map's own columns
allocate whatever the key is.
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
CONTROL: a `static let` of an inline record is a constant word laid down with the program, so
nothing is live when `main` starts. A `static let` record is image data whether or not it is a word, and
the case holds that property for a value that is not a record at all.
```maxon
typealias Half = int(0 to u32.max)

type Pair
	export let lo as Half
	export let hi as Half
	static let origin = Pair{lo: 1, hi: 2}
end 'Pair'

function main() returns ExitCode
	let live = HeapStats.allocationsLive()
	if Pair.origin.lo != 1 'lo'
		return 90
	end 'lo'
	if Pair.origin.hi != 2 'hi'
		return 91
	end 'hi'
	return try live as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.passed-and-returned-through-functions -->
An inline record crosses a call door as a word in a register, so neither call allocates; a `create` in
the callee that boxed would exit 2.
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
CONTROL: a captured inline record is a word in the environment, so calling the closure allocates nothing.
A boxed record would read the same — it does not escape `main`, so the promoter would put it on the
stack — and the case holds the reading where the promoter has nothing to do.
The bracket is around the CALLS, not around the closure literal, because the environment itself is a box
whatever it holds.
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
Cloning a word is copying it, so `clone()` allocates nothing; minting a second box would exit 2.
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
<!-- skip: minimaxon has no identity operator -->
<!-- positions: moved -->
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
	// TODO: minimaxon has no identity operator
	if a is b 'same'
		return 1
	end 'same'
	return 0
end 'main'
```
```maxoncstderr
error E3068: specs/inline-records/inline-records.is-on-an-inline-record-is-refused.maxon:16:7: 'is' requires reference types (structs), not primitive values
```

<!-- test: inline-records.try-otherwise-over-a-factory-returning-one -->
A throwing factory hands back a word on the success path and the `otherwise` arm supplies another, so
neither arm allocates; boxing both branches would exit 2.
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
CONTROL: a mutable field disqualifies the type — a word has nowhere to be written through — so `Pair` is
a two-slot heap record.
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
16
```

<!-- test: inline-records.a-signed-field-stays-a-heap-record -->
CONTROL: a signed range is not zero-based, so it has no storage width on the packing ladder and the type
stays a heap record.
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
CONTROL: 64 bits plus one is past the word, and the bound is the SUM rather than any single field, so a
whole-word pattern beside a single flag stays a heap record.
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

<!-- test: inline-records.a-generic-type-stays-a-heap-record -->
<!-- skip: language difference: a record of words is held in place, an array's element too, so making one and pushing it allocates nothing (README, Where it differs from Maxon: A record of words is not a heap allocation where a function holds it) -->
CONTROL: a type with a type parameter never qualifies, even at an instance whose arguments would qualify
on their own, so constructing one still takes a box. The control is read as an allocation rather than as a
`sizeof`, because `sizeof` on a generic instance answers the SLOT that holds it — 8 either way — and says
nothing about whether a box was minted. The box is pushed into a reserved array so the value is HELD: a
held element escapes, and an escaping record is never stack-promoted, so the one allocation is the
generic's own and the reading cannot be flattened by the promoter.
```maxon
typealias Half = int(0 to u32.max)

type Box uses T
	export let a as T
	export let b as T

	static function create(a T, b T) returns Self
		return Self{a: a, b: b}
	end 'create'
end 'Box'

typealias HalfBox = Box with Half

typealias HalfBoxArray = Array with HalfBox

function main() returns ExitCode
	let holder = HalfBoxArray.create(0)
	holder.reserve(4)
	let before = HeapStats.allocationsLive()
	holder.push(HalfBox.create(1, b: 2))
	let after = HeapStats.allocationsLive()
	if holder.count() != 1 'held'
		return 1
	end 'held'
	if (after - before) != 1 'alloc'
		return 2
	end 'alloc'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: inline-records.a-nonzero-lower-bound-stays-a-heap-record -->
CONTROL: the ladder is defined on zero-based ranges only — a range starting at 1 carries an offset a shift
and mask cannot express — so the type stays a heap record.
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
16
```

<!-- test: inline-records.field-range-check-at-the-door -->
CONTROL: a field's declared range is checked where the value arrives whether the record is a word or a
box, and a literal past the range is refused before the program runs.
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

<!-- test: inline-records.runtime-field-range-check -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (README, Where it differs from Maxon: Arithmetic that can fail needs a proof or a `try`) -->
CONTROL: a sum of two in-range values of the field's own alias, which the compiler cannot fold, panics at the field's
door in the factory. The second field is checked as readily as the first.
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
```exitcode
1
```
```stderr
panic at inline-records.runtime-field-range-check.test:9: Range check failed: value outside typealias 'Nib'
Stack trace:
  in Duo.create
  in main
  in mrt_start
```

<!-- test: inline-records.runtime-first-field-range-check -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (README, Where it differs from Maxon: Arithmetic that can fail needs a proof or a `try`) -->
CONTROL: the first field's door is the same door.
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
```exitcode
1
```
```stderr
panic at inline-records.runtime-first-field-range-check.test:9: Range check failed: value outside typealias 'Nib'
Stack trace:
  in Duo.create
  in main
  in mrt_start
```

<!-- test: inline-records.as-a-field-of-a-heap-record -->
CONTROL: a qualifying type held by a heap record is one 8-byte slot either way — the word itself, or a
pointer to a box — so the outer record's size is the same.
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
CONTROL: `==` on a record calls the type's own `equals`, and an inline record is no exception.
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
CONTROL: a type with no `equals` cannot be compared, and packing it into a word does not silently give it
word equality.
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
error E3005: specs/inline-records/inline-records.no-equals-is-still-refused.maxon:16:7: type mismatch: 'cannot compare Pair with Pair'
```

<!-- test: inline-records.as-an-existential -->
CONTROL: an inline record widens into an interface the way a primitive with an extension conformance does,
and the method dispatches through the table.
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
CONTROL: one 64-bit field is the whole word, so the literal is the field's own value retagged and the read
is the word unmasked — the two branches a multi-field record never reaches. Every bit is set, so a read
that masked, shifted or sign-extended would print a different number.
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
CONTROL: a union payload at an inline record is a SCALAR payload — the word sits in the case's slot with
nothing to retain or drop — so the case round-trips through a `match` and both fields read back.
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
<!-- skip: language difference: sizeof and a buffer's elementSize() give minimaxon's layout, which packs no element narrower than a byte, holds a String of up to 15 bytes in its two words, an interface value in one word and each field of a record in a word of its own, where maxon bit-packs and inlines (README, Where it differs from Maxon: sizeof gives minimaxon's layout; elementSize() is what sizeof gives for the element) -->
A field's storage width is read through the alias the DECLARING file means, not through a fold over
every file's declaration. `wide/wide.maxon` declares `Wide` as the whole signed span and never names `Packed`;
`packed/packed.maxon`, in another directory, declares its own `Wide` and the type built on it, so `Packed` is two 32-bit fields in one
word. Both declarations are unmarked, so each file sees one `Wide`. A width folded across both files
would take the machine word for `Wide`, put the pair at 128 bits and leave `Packed` a heap record.
```maxon
// --- file: wide/wide.maxon
typealias Wide = int(i64.min to i64.max)

export function widest(v ExitCode) returns ExitCode
	let w = v as Wide
	return (w - 1) as ExitCode
end 'widest'

// --- file: packed/packed.maxon
typealias Wide = int(0 to u32.max)

export type Packed
	let lo as Wide
	let hi as Wide

	export static function create(lo Count, hi Count) returns Self
		return Self{lo: lo as Wide, hi: hi as Wide}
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
	let p = Packed.create(4294967295, hi: 7)
	let fault = packedFault(p)
	if fault != 0 'fault'
		return fault
	end 'fault'
	if widest(100) != 99 'wide'
		return 3
	end 'wide'
	return packedSize()
end 'main'
```
```exitcode
8
```

<!-- test: inline-records.a-factory-handed-another-inline-record-for-a-field -->
<!-- positions: moved -->
A field declared at a ranged alias handed a whole inline record is the argument mismatch, E3005, not a
constant folded from the other record's word.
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
