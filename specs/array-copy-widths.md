---
feature: array-copy-widths
status: experimental
keywords: [array, append, insert, remove, bytearray, copy, overlap]
category: memory
---

# Array copies at every length and alignment

## Documentation

An array move copies whole blocks, then whole machine words, then single bytes, in the direction the
overlap needs: `append` and `remove` copy low address first, `insert` copies high address first within one
buffer. Every length from empty through several blocks, and every start alignment of the destination within
a word, must leave exactly the source bytes in place.

## Tests

<!-- test: append-copies-every-length-at-every-alignment -->
### `append` of a source of any length lands every byte after a lead of any size
The lead moves the destination's first copied byte across the four alignments the block, word and byte
runs meet, and the length sweeps past three whole blocks so each run is empty, short and long in turn.
```maxon
function expectedAt(index Count) returns Byte
	return ((try index * 7 + 3 otherwise panic("out of range")) and 0xFF) as Byte
end 'expectedAt'

function patterned(count Count) returns ByteArray
	var bytes = ByteArray.create(0)
	for i in 0 upto count 'eachByte'
		bytes.push(expectedAt(i))
	end 'eachByte'
	return bytes
end 'patterned'

function byteAt(bytes ByteArray, index Count) returns Byte
	return try bytes.get(index as ElementIndex) otherwise panic("the index was checked against the count")
end 'byteAt'

function main() returns ExitCode
	var wrong = 0 as Count
	for length in 0 upto 131 'eachLength'
		let source = patterned(length)
		for lead in 0 upto 4 'eachLead'
			var destination = ByteArray.create(0)
			for _ in 0 upto lead 'eachLeadByte'
				destination.push(200)
			end 'eachLeadByte'
			destination.append(source.clone())
			if destination.count() != lead + length 'wrongCount'
				wrong = wrong + 1
			end 'wrongCount' else 'rightCount'
				for i in 0 upto length 'eachCopied'
					if byteAt(destination, index: lead + i) != expectedAt(i) 'wrongByte'
						wrong = wrong + 1
					end 'wrongByte'
				end 'eachCopied'
			end 'rightCount'
		end 'eachLead'
	end 'eachLength'
	print("wrong {wrong}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wrong 0
```

<!-- test: insert-and-remove-shift-every-length -->
### `insert` at the front shifts up and `remove` at the front shifts down, at every length
Both move the array's own bytes within one buffer, in opposite directions, so each direction's block,
word and byte runs are exercised by the same sweep.
```maxon
function expectedAt(index Count) returns Byte
	return ((try index * 7 + 3 otherwise panic("out of range")) and 0xFF) as Byte
end 'expectedAt'

function patterned(count Count) returns ByteArray
	var bytes = ByteArray.create(0)
	for i in 0 upto count 'eachByte'
		bytes.push(expectedAt(i))
	end 'eachByte'
	return bytes
end 'patterned'

function byteAt(bytes ByteArray, index Count) returns Byte
	return try bytes.get(index as ElementIndex) otherwise panic("the index was checked against the count")
end 'byteAt'

function main() returns ExitCode
	var wrong = 0 as Count
	for length in 0 upto 131 'eachLength'
		var shifted = patterned(length)
		shifted.insert(0, value: 255)
		if shifted.count() != length + 1 'wrongInsertCount'
			wrong = wrong + 1
		end 'wrongInsertCount' else 'rightInsertCount'
			if byteAt(shifted, index: 0) != 255 'wrongInserted'
				wrong = wrong + 1
			end 'wrongInserted'
			for i in 0 upto length 'eachShiftedUp'
				if byteAt(shifted, index: i + 1) != expectedAt(i) 'wrongUp'
					wrong = wrong + 1
				end 'wrongUp'
			end 'eachShiftedUp'
		end 'rightInsertCount'
		var shrunk = patterned(length + 1)
		let removed = try shrunk.remove(0) otherwise panic("a non-empty array has a front element")
		if removed != expectedAt(0) 'wrongRemoved'
			wrong = wrong + 1
		end 'wrongRemoved'
		if shrunk.count() != length 'wrongRemoveCount'
			wrong = wrong + 1
		end 'wrongRemoveCount' else 'rightRemoveCount'
			for i in 0 upto length 'eachShiftedDown'
				if byteAt(shrunk, index: i) != expectedAt(i + 1) 'wrongDown'
					wrong = wrong + 1
				end 'wrongDown'
			end 'eachShiftedDown'
		end 'rightRemoveCount'
	end 'eachLength'
	print("wrong {wrong}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wrong 0
```

<!-- test: insert-and-remove-shift-every-position-of-two-byte-elements -->
### `insert(k)` and `remove(k)` at every position shift an array of 2-byte elements, so the copy starts mid-block
`Byte` is redeclared as a 2-byte range, so one element step is 2 bytes and `k` elements put the
copy's first byte at 2 times `k`, across every alignment of the block, word and byte runs. The array
grows past ten blocks.
```maxon
typealias Byte = int(0 to 1000)

typealias Bytes = Array with Byte

let Scale = 7

let Modulus = 997

let Marker = 1000

function expectedAt(index Count) returns Byte
	return try ((index * Scale + 3) mod Modulus) as Byte otherwise panic("out of range")
end 'expectedAt'

function patterned(count Count) returns Bytes
	var elements = Bytes.create(0)
	for i in 0 upto count 'eachElement'
		elements.push(expectedAt(i))
	end 'eachElement'
	return elements
end 'patterned'

function elementAt(elements Bytes, index Count) returns Byte
	return try elements.get(index as ElementIndex) otherwise panic("the index was checked against the count")
end 'elementAt'

function main() returns ExitCode
	var wrong = 0 as Count
	for length in 0 upto 41 'eachLength'
		for at in 0 to length 'eachInsertPosition'
			var grown = patterned(length)
			grown.insert(at, value: Marker)
			if grown.count() != length + 1 'wrongInsertCount'
				wrong = wrong + 1
			end 'wrongInsertCount' else 'rightInsertCount'
				if elementAt(grown, index: at) != Marker 'wrongMarker'
					wrong = wrong + 1
				end 'wrongMarker'
				for i in 0 upto at 'eachBelow'
					if elementAt(grown, index: i) != expectedAt(i) 'wrongBelow'
						wrong = wrong + 1
					end 'wrongBelow'
				end 'eachBelow'
				for i in at upto length 'eachShiftedUp'
					if elementAt(grown, index: i + 1) != expectedAt(i) 'wrongUp'
						wrong = wrong + 1
					end 'wrongUp'
				end 'eachShiftedUp'
			end 'rightInsertCount'
		end 'eachInsertPosition'
		for at in 0 upto length 'eachRemovePosition'
			var shrunk = patterned(length)
			let removed = try shrunk.remove(at) otherwise panic("the position is below the count")
			if removed != expectedAt(at) 'wrongRemoved'
				wrong = wrong + 1
			end 'wrongRemoved'
			if shrunk.count() + 1 != length 'wrongRemoveCount'
				wrong = wrong + 1
			end 'wrongRemoveCount' else 'rightRemoveCount'
				for i in 0 upto at 'eachKept'
					if elementAt(shrunk, index: i) != expectedAt(i) 'wrongKept'
						wrong = wrong + 1
					end 'wrongKept'
				end 'eachKept'
				for i in at upto shrunk.count() 'eachShiftedDown'
					if elementAt(shrunk, index: i) != expectedAt(i + 1) 'wrongDown'
						wrong = wrong + 1
					end 'wrongDown'
				end 'eachShiftedDown'
			end 'rightRemoveCount'
		end 'eachRemovePosition'
	end 'eachLength'
	print("wrong {wrong}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wrong 0
```

<!-- test: insert-and-remove-shift-every-position-of-four-byte-elements -->
### `insert(k)` and `remove(k)` at every position shift an array of 4-byte elements, so the copy starts mid-block
`Byte` is redeclared as a 4-byte range, so one element step is 4 bytes and `k` elements put the
copy's first byte at 4 times `k`, across every alignment of the block, word and byte runs. The array
grows past ten blocks.
```maxon
typealias Byte = int(0 to u32.max)

typealias Bytes = Array with Byte

let Scale = 16777259

let Modulus = 4294967291

let Marker = 4294967295

function expectedAt(index Count) returns Byte
	return try ((index * Scale + 3) mod Modulus) as Byte otherwise panic("out of range")
end 'expectedAt'

function patterned(count Count) returns Bytes
	var elements = Bytes.create(0)
	for i in 0 upto count 'eachElement'
		elements.push(expectedAt(i))
	end 'eachElement'
	return elements
end 'patterned'

function elementAt(elements Bytes, index Count) returns Byte
	return try elements.get(index as ElementIndex) otherwise panic("the index was checked against the count")
end 'elementAt'

function main() returns ExitCode
	var wrong = 0 as Count
	for length in 0 upto 41 'eachLength'
		for at in 0 to length 'eachInsertPosition'
			var grown = patterned(length)
			grown.insert(at, value: Marker)
			if grown.count() != length + 1 'wrongInsertCount'
				wrong = wrong + 1
			end 'wrongInsertCount' else 'rightInsertCount'
				if elementAt(grown, index: at) != Marker 'wrongMarker'
					wrong = wrong + 1
				end 'wrongMarker'
				for i in 0 upto at 'eachBelow'
					if elementAt(grown, index: i) != expectedAt(i) 'wrongBelow'
						wrong = wrong + 1
					end 'wrongBelow'
				end 'eachBelow'
				for i in at upto length 'eachShiftedUp'
					if elementAt(grown, index: i + 1) != expectedAt(i) 'wrongUp'
						wrong = wrong + 1
					end 'wrongUp'
				end 'eachShiftedUp'
			end 'rightInsertCount'
		end 'eachInsertPosition'
		for at in 0 upto length 'eachRemovePosition'
			var shrunk = patterned(length)
			let removed = try shrunk.remove(at) otherwise panic("the position is below the count")
			if removed != expectedAt(at) 'wrongRemoved'
				wrong = wrong + 1
			end 'wrongRemoved'
			if shrunk.count() + 1 != length 'wrongRemoveCount'
				wrong = wrong + 1
			end 'wrongRemoveCount' else 'rightRemoveCount'
				for i in 0 upto at 'eachKept'
					if elementAt(shrunk, index: i) != expectedAt(i) 'wrongKept'
						wrong = wrong + 1
					end 'wrongKept'
				end 'eachKept'
				for i in at upto shrunk.count() 'eachShiftedDown'
					if elementAt(shrunk, index: i) != expectedAt(i + 1) 'wrongDown'
						wrong = wrong + 1
					end 'wrongDown'
				end 'eachShiftedDown'
			end 'rightRemoveCount'
		end 'eachRemovePosition'
	end 'eachLength'
	print("wrong {wrong}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wrong 0
```

<!-- test: insert-and-remove-shift-every-position-of-eight-byte-elements -->
### `insert(k)` and `remove(k)` at every position shift an array of 8-byte elements, so the copy starts mid-block
`Byte` is redeclared as a 8-byte range, so one element step is 8 bytes and `k` elements put the
copy's first byte at 8 times `k`, across every alignment of the block, word and byte runs. The array
grows past ten blocks.
```maxon
typealias Byte = int(0 to u64.max)

typealias Bytes = Array with Byte

let Scale = 1099511627791

let Modulus = 9223372036854775783

let Marker = 9223372036854775807

function expectedAt(index Count) returns Byte
	return try ((index * Scale + 3) mod Modulus) as Byte otherwise panic("out of range")
end 'expectedAt'

function patterned(count Count) returns Bytes
	var elements = Bytes.create(0)
	for i in 0 upto count 'eachElement'
		elements.push(expectedAt(i))
	end 'eachElement'
	return elements
end 'patterned'

function elementAt(elements Bytes, index Count) returns Byte
	return try elements.get(index as ElementIndex) otherwise panic("the index was checked against the count")
end 'elementAt'

function main() returns ExitCode
	var wrong = 0 as Count
	for length in 0 upto 41 'eachLength'
		for at in 0 to length 'eachInsertPosition'
			var grown = patterned(length)
			grown.insert(at, value: Marker)
			if grown.count() != length + 1 'wrongInsertCount'
				wrong = wrong + 1
			end 'wrongInsertCount' else 'rightInsertCount'
				if elementAt(grown, index: at) != Marker 'wrongMarker'
					wrong = wrong + 1
				end 'wrongMarker'
				for i in 0 upto at 'eachBelow'
					if elementAt(grown, index: i) != expectedAt(i) 'wrongBelow'
						wrong = wrong + 1
					end 'wrongBelow'
				end 'eachBelow'
				for i in at upto length 'eachShiftedUp'
					if elementAt(grown, index: i + 1) != expectedAt(i) 'wrongUp'
						wrong = wrong + 1
					end 'wrongUp'
				end 'eachShiftedUp'
			end 'rightInsertCount'
		end 'eachInsertPosition'
		for at in 0 upto length 'eachRemovePosition'
			var shrunk = patterned(length)
			let removed = try shrunk.remove(at) otherwise panic("the position is below the count")
			if removed != expectedAt(at) 'wrongRemoved'
				wrong = wrong + 1
			end 'wrongRemoved'
			if shrunk.count() + 1 != length 'wrongRemoveCount'
				wrong = wrong + 1
			end 'wrongRemoveCount' else 'rightRemoveCount'
				for i in 0 upto at 'eachKept'
					if elementAt(shrunk, index: i) != expectedAt(i) 'wrongKept'
						wrong = wrong + 1
					end 'wrongKept'
				end 'eachKept'
				for i in at upto shrunk.count() 'eachShiftedDown'
					if elementAt(shrunk, index: i) != expectedAt(i + 1) 'wrongDown'
						wrong = wrong + 1
					end 'wrongDown'
				end 'eachShiftedDown'
			end 'rightRemoveCount'
		end 'eachRemovePosition'
	end 'eachLength'
	print("wrong {wrong}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wrong 0
```

<!-- test: every-copy-of-narrow-elements-and-of-records-of-no-whole-words -->
### Every copy of elements of 2, 4, 1, 3 and 12 bytes leaves each element in its place, at every length
An `append`, a `slice`, a `clone`, an `insert` and a `remove` of arrays of numbers of 2 and 4 bytes, of `bool`s and of records of 3
and 12 bytes. The lengths are odd and even, so a copy ends in the middle of a word, and go past what the longer copies step by.
```maxon
typealias Low = int(-32768 to 32767)

typealias Long = int(0 to u32.max)

typealias Tiny = int(0 to 255)

typealias Place = int(0 to 4000)

typealias Places = Array with Place

typealias Lows = Array with Low

typealias Longs = Array with Long

typealias Flags = Array with bool

typealias Threes = Array with Three

typealias Twelves = Array with Twelve

type Three implements Equatable
	let a as Tiny
	let b as Tiny
	let c as Tiny

	static function of(a Tiny, b Tiny, c Tiny) returns Three
		return Three{a: a, b: b, c: c}
	end 'of'

	export function equals(other Self) returns bool
		return a == other.a and b == other.b and c == other.c
	end 'equals'
end 'Three'

type Twelve implements Equatable
	let a as Long
	let b as Tiny
	let c as Long

	static function of(a Long, b Tiny, c Long) returns Twelve
		return Twelve{a: a, b: b, c: c}
	end 'of'

	export function equals(other Self) returns bool
		return a == other.a and b == other.b and c == other.c
	end 'equals'
end 'Twelve'

function tiny(i Place) returns Tiny
	return (i * 7 + 3) mod 251
end 'tiny'

function long(i Place) returns Long
	return (i * 16777259 + 3) mod 4294967291
end 'long'

// expectRun holds the count elements of held from start on to those of all from first on.
function expectRun(held Array with T, start Place, count Place, all Array with T, first Place) uses T where T implements Equatable, T implements Copyable
	for i in 0 upto count 'elements'
		let there = try held.get(start + i) otherwise panic("shorter than it was made")
		let made = try all.get(first + i) otherwise panic("past the pattern")
		if there != made then panic("element {i} of {count} from {start} on is not the one that was copied")
	end 'elements'
end 'expectRun'

function expectWhole(held Array with T, count Place, all Array with T) uses T where T implements Equatable, T implements Copyable
	if held.count() != count as Count then panic("{held.count()} elements and not {count}")
	expectRun(held, start: 0, count: count, all: all, first: 0)
end 'expectWhole'

// pushed is an array of the count elements of all from first on, pushed one at a time.
function pushed(all Array with T, first Place, count Place) uses T returns Array with T where T implements Copyable
	var out = all.slice(0, endIndex: 0).toArray()
	for i in 0 upto count 'elements'
		let element = try all.get(first + i) otherwise panic("past the pattern")
		out.push(element.clone())
	end 'elements'
	return out
end 'pushed'

// expectCopies holds each copy of length elements to the elements it was made of: appended after a lead of none to three, sliced out
// again, and moved up and down by one within one buffer.
function expectCopies(all Array with T, length Place) uses T where T implements Equatable, T implements Copyable
	let source = pushed(all, first: 0, count: length)
	expectWhole(source, count: length, all: all)
	for lead in 0 to 3 'leads'
		var after = pushed(all, first: 900, count: lead)
		after.append(source.clone())
		if after.count() != (lead + length) as Count then panic("{after.count()} elements after a lead of {lead}")
		expectRun(after, start: 0, count: lead, all: all, first: 900)
		expectRun(after, start: lead, count: length, all: all, first: 0)
		let part = try after.slice(lead, endIndex: lead + length).toArray() otherwise panic("the ends are inside")
		expectWhole(part, count: length, all: all)
	end 'leads'
	let extra = try all.get(777) otherwise panic("past the pattern")
	var moved = source.clone()
	for at in [0 as Place, length / 2, length] 'places'
		let next = try (at + 1) as Place otherwise panic("past the pattern")
		let after = try (length - at) as Place otherwise panic("a place past the length")
		moved.insert(at as ElementIndex, value: extra.clone())
		if moved.count() != (length + 1) as Count then panic("{moved.count()} elements after an insert")
		expectRun(moved, start: 0, count: at, all: all, first: 0)
		expectRun(moved, start: at, count: 1, all: all, first: 777)
		expectRun(moved, start: next, count: after, all: all, first: at)
		if (try moved.remove(at as ElementIndex) otherwise panic("the element was put there")) != extra then panic("another element came out")
		expectWhole(moved, count: length, all: all)
	end 'places'
end 'expectCopies'

// expectEach is expectCopies of every length up to 35, by which each run of words, halves and bytes is empty, short and long in turn, and of
// lengths on both sides of what the longer copies step by.
function expectEach(all Array with T) uses T where T implements Equatable, T implements Copyable
	for length in 0 to 35 'short'
		expectCopies(all, length: length)
	end 'short'
	for length in [42, 43, 63, 64, 65, 127, 129, 170, 171, 255, 256, 257, 341, 513] as Places 'long'
		expectCopies(all, length: length)
	end 'long'
end 'expectEach'

function main() returns ExitCode
	var lows = Lows.create(0)
	var longs = Longs.create(0)
	var flags = Flags.create(0)
	var threes = Threes.create(0)
	var twelves = Twelves.create(0)
	for i in 0 upto 1000 'patterns'
		lows.push((i * 7919 + 3) mod 65521 - 32768)
		longs.push(long(i))
		flags.push((i * 7 + 3) mod 5 < 2)
		threes.push(Three.of(tiny(i), b: tiny(i + 85), c: tiny(i + 170)))
		twelves.push(Twelve.of(long(i), b: tiny(i), c: long(i + 9)))
	end 'patterns'
	expectEach(lows)
	print("two bytes\n")
	expectEach(longs)
	print("four bytes\n")
	expectEach(flags)
	print("a bool\n")
	expectEach(threes)
	print("a record of three bytes\n")
	expectEach(twelves)
	print("a record of twelve bytes\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
two bytes
four bytes
a bool
a record of three bytes
a record of twelve bytes
```
