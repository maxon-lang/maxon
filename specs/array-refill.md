---
feature: array-refill
status: experimental
keywords: [array, refill, growFilled, managed-memory, narrow-element]
category: memory
---
# Array refill and growFilled

## Documentation

`Array` has two whole-range writers, and they divide by WHAT THEY WRITE rather than by what they
allocate. `growFilled(newLength, value:)` touches only the entries an extension ADDED and leaves
the standing prefix alone; `refill(newLength, value:)` sets the length and rewrites EVERY entry of
`[0, newLength)`, so it also SHRINKS. Both exist because a column that is extended needs its new
entries to carry a MEANING, not merely a defined bit pattern.

Every entry either writes goes through the array's own element store, so the rules the store keeps
are the rules these two keep, and every one of them is observable from outside:

- **A slice is a copy, so a write never reaches it.** A slice cut from an array keeps the bytes it was cut from while the
  array is refilled.
- **A narrow element is written whole and alone.** An entry of an `Array with bool` or of an `Array with int(0 to 3)` is stored
  as that element, so a fill never erases a neighbour and never stores the wrong width.
- **A MANAGED element's slot holds exactly one reference.** A `String` or struct element is a
  reference the array owns one of, so every entry these two overwrite must release what it held and
  take one for what it stores — a leak (exit 101) or a double free otherwise.
- **Slots outside `[0, length)` still read ZERO.** A refill that SHRINKS erases what it vacates, so
  a later grow exposes zeroed slots rather than the previous occupants.

`.managed` and the `__ManagedMemory` type are library-tier surface: only a source file under `stdlib/` or
`runtime/` may name them (E3185). The cases that store through a buffer directly, or read a buffer's `elementSize()`,
therefore compile in the library tier (`<!-- tier: stdlib -->`); the `refill`/`growFilled` cases are
ordinary programs.

## Tests

<!-- test: refill-packed-bool -->
### refill writes every field of a bit-packed bool array
8 bools share a byte, so a fill that wrote bytes rather than fields would set neighbours it was
never given — and the count below would not be the length.
```maxon
typealias BoolArray = Array with bool

function main() returns ExitCode
	var arr = BoolArray.create(0)
	arr.push(false)
	arr.push(true)
	arr.push(false)
	arr.refill(11, value: true)
	var lit = 0 as Count
	for b in arr 'count'
		if b 'set'
			lit = try lit + 1 otherwise panic("out of range")
		end 'set'
	end 'count'
	return try lit as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: refill-packed-bool-to-false -->
### refill to false clears every field and nothing else
The other direction of the same rule: an element WIDER than the field would clear a neighbour, and
a fill that skipped the read-modify-write would leave one standing.
```maxon
typealias BoolArray = Array with bool

function main() returns ExitCode
	var arr = BoolArray.create(0)
	arr.refill(9, value: true)
	arr.refill(9, value: false)
	var lit = 0 as Count
	for b in arr 'count'
		if b 'set'
			lit = try lit + 1 otherwise panic("out of range")
		end 'set'
	end 'count'
	return try lit + arr.count() otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: refill-writes-every-entry-of-a-narrow-ranged-int-array -->
<!-- tier: stdlib -->
### refill writes every entry of a narrow ranged-int array
`int(0 to 3)` needs two bits, but an element takes a whole byte here, so `refill` writes whole entries and shares a byte with none.
Seven entries of 3 sum to 21, and the buffer reports an element size of 1: 22.
```maxon
typealias Quarter = int(0 to 3)

typealias QuarterArray = Array with Quarter

function main() returns ExitCode
	var arr = QuarterArray.create(0)
	arr.push(1 as Quarter)
	arr.refill(7, value: 3 as Quarter)
	var total = 0 as FullRangeInt

	for q in arr 'sum'
		total = try total + q as FullRangeInt otherwise panic("out of range")
	end 'sum'

	return try (try total + arr.managed.elementSize() otherwise panic("out of range")) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
22
```

<!-- test: refill-through-a-live-view-keeps-the-old-bytes -->
### refill leaves a slice cut before it as it was
A slice is a copy of the array's bytes, and `toArray()` makes it an array of its own, so refilling the
array writes nothing the copy reads: the copy keeps what it was cut from.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	arr.push(2)
	arr.push(3)
	arr.push(4)
	let view = arr.slice(0, endIndex: 2).toArray()
	arr.refill(4, value: 9)
	let v0 = try view.get(0) otherwise 0
	let v1 = try view.get(1) otherwise 0
	let a0 = try arr.get(0) otherwise 0
	return try v0 + v1 + a0 otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: refill-writes-the-whole-element-not-its-low-byte -->
### refill writes every byte of a machine-word element
An `int` element is eight bytes and one memory access wide. A write (or a read back) that moved only
the LOW byte would round-trip every value under 256 unchanged and truncate everything above — so the
value here has bytes set above the first, which is the only kind that can tell the two apart.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.refill(3, value: 16909060)
	var total = 0 as Integer
	for v in arr 'sum'
		total = try total + v otherwise panic("out of range")
	end 'sum'
	if total == 50727180 'everyByteSurvived'
		return 7
	end 'everyByteSurvived'
	return 1
end 'main'
```
```exitcode
7
```

<!-- test: refill-to-zero-length -->
### refill to length 0 empties the array
The degenerate range, which the fill must accept rather than treat as an out-of-bounds ask: the
window `[0, 0)` is empty, not invalid.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(5)
	arr.push(6)
	arr.refill(0, value: 9)
	return try arr.count() + 7 otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: grow-filled-preserves-the-prefix -->
### growFilled writes only the entries it added
Its whole difference from `refill` is the range it touches, so the standing prefix must come
through untouched.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(1)
	arr.push(2)
	arr.growFilled(5, value: 9)
	var total = 0 as Integer
	for v in arr 'sum'
		total = try total + v otherwise panic("out of range")
	end 'sum'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
30
```

<!-- test: grow-filled-does-nothing-when-it-adds-nothing -->
### growFilled to a length it already has writes nothing
`newLength <= count()` adds no entry, so there is nothing to fill and the existing entries keep
their values.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(4)
	arr.push(5)
	arr.growFilled(2, value: 9)
	var total = 0 as Integer
	for v in arr 'sum'
		total = try total + v otherwise panic("out of range")
	end 'sum'
	return try total + arr.count() as Integer otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: shrink-then-grow-reads-zero-past-the-old-length -->
### a refill that shrinks erases what it vacates
The `[length, capacity)`-reads-ZERO invariant, observed from the outside: the slots a shrinking
refill gave up must not hand their old contents back to a later grow.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.refill(4, value: 7)
	arr.refill(2, value: 7)
	arr.resize(4)
	let a2 = try arr.get(2) otherwise -1
	let a3 = try arr.get(3) otherwise -1
	return try a2 + a3 + 5 otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: shrink-then-grow-reads-zero-past-a-byte-elements-old-length -->
### the erase covers a byte element's ODD tail
The same invariant one stride down, where the vacated run is NOT a whole number of machine words. The
eraser fills whole WORDS and finishes the `byteCount mod 8` that is left one byte at a time, so a
THREE-byte window is entirely that remainder — the word half cannot cover for it, and a tail that stopped
short would hand the old bytes straight back to the grow. The case above is the other half of the pair:
two 8-byte elements is sixteen bytes, two whole words and no tail at all.
```maxon
function main() returns ExitCode
	var b = ByteArray.create(0)
	var i = 0 as Count
	while i < 5 'fill'
		b.push(9)
		i = i + 1
	end 'fill'
	b.resize(2)
	b.resize(5)
	var total = 0 as Count
	var k = 2 as Count
	while k < 5 'sum'
		total = try total + (try b.get(k) otherwise 99) as Count otherwise panic("out of range")
		k = k + 1
	end 'sum'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: refill-a-string-element-array -->
### refill on a String-element array holds exactly one reference per slot
A `String` element is a reference the array owns one of. Every slot the refill overwrites must
release what it held and take a reference to what it stores, or the program leaks (exit 101) or
double-frees.
```maxon
typealias StringArray = Array with String

function main() returns ExitCode
	var arr = StringArray.create(0)
	arr.push("alpha")
	arr.push("beta")
	arr.refill(4, value: "zeta")
	var hits = 0 as Count
	for s in arr 'sum'
		if s == "zeta" 'match'
			hits = try hits + 1 otherwise panic("out of range")
		end 'match'
	end 'sum'
	return try hits + arr.count() otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: refill-a-struct-element-array -->
### refill on a struct-element array holds exactly one reference per slot
The same obligation for a boxed struct element, which is where a fill that wrote the pointer word
itself would double-free.
```maxon
typealias Integer = int(i64.min to i64.max)

type Slot
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var arr = SlotArray.create(0)
	arr.push(Slot.create(1))
	arr.refill(3, value: Slot.create(4))
	var total = 0 as Integer
	for s in arr 'sum'
		total = try total + s.value otherwise panic("out of range")
	end 'sum'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: grow-filled-a-string-element-array -->
### growFilled on a String-element array keeps the prefix and owns the tail
`growFilled`'s own half of the managed-element obligation: the prefix keeps the references it
already holds and only the added slots take new ones.
```maxon
typealias StringArray = Array with String

function main() returns ExitCode
	var arr = StringArray.create(0)
	arr.push("ab")
	arr.growFilled(4, value: "cde")
	var hits = 0 as Count
	for s in arr 'sum'
		if s == "cde" 'match'
			hits = try hits + 1 otherwise panic("out of range")
		end 'match'
	end 'sum'
	let first = try arr.get(0) otherwise "??"
	if first == "ab" 'prefixKept'
		hits = try hits + 10 otherwise panic("out of range")
	end 'prefixKept'
	return try hits as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
13
```

<!-- test: grow-filled-a-struct-element-array -->
### growFilled on a struct-element array keeps the prefix and owns the tail
The struct twin, which is also the case `array-slots` reaches through `resize`'s refusal: a
managed element cannot be zero-initialized, so this is the grow that supplies one.
```maxon
typealias Integer = int(i64.min to i64.max)

type Slot
	export var value as Integer

	static function create(value Integer) returns Self
		return Self{value: value}
	end 'create'
end 'Slot'

typealias SlotArray = Array with Slot

function main() returns ExitCode
	var arr = SlotArray.create(0)
	arr.push(Slot.create(6))
	arr.growFilled(3, value: Slot.create(7))
	var total = 0 as Integer
	for s in arr 'sum'
		total = try total + s.value otherwise panic("out of range")
	end 'sum'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
20
```

<!-- test: grow-filled-writes-one-byte-per-entry-of-a-byte-array -->
### growFilled writes one byte per entry of a byte array and keeps the prefix
A byte element is stored a byte at a time, a width a word-element array never uses. The array's three prefix entries are
distinct, so a fill that stored a whole word at the first added entry, or started below it, would change one of them or
store the wrong value in the tail.
```maxon
function main() returns ExitCode
	var b = ByteArray.create(0)
	b.push(1)
	b.push(2)
	b.push(3)
	b.growFilled(6, value: 9)
	var seen = ""
	for v in b 'each'
		seen = "{seen}{v} "
	end 'each'
	print("{seen}{b.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 3 9 9 9 6
```
