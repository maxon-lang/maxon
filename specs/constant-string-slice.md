---
feature: constant-string-slice
status: experimental
keywords: [string, slice, literal, rdata, constant, immortal, allocation]
category: optimization
---

# A slice of a literal string allocates nothing

## Documentation

A String LITERAL is a wholly immortal record in the executable's image: every use of `"Ada"` in a whole program
shares ONE record that is never allocated and never freed.

A slice of a `String` (`slice`, `sliceLength`, `sliceBytes`) is a view of the bytes it names, which the
view lends from its parent, so slicing a literal makes no allocation, however the bounds are known: end to end, a
proper window, an empty one, a bound found at run time, or in a loop of 500 trips. A view is read; a program that
changes or keeps a slice takes a copy first (`.clone()`), and a write to the copy leaves the literal and every other
use of its bytes untouched.

### How these cases measure it

The counter is `HeapStats.threadAllocations()`, read before and after the slice; the difference needs a `try`. Each
case brackets ONLY the slice, because `print` and interpolation allocate on their own account, and the indices a
slice is given are bound before the first reading, since a slice lends from the values it is given.

## Tests

<!-- test: full-slice-of-a-literal-allocates-nothing -->
Slicing a literal end to end costs nothing: a slice of a `String` is a view of its bytes, and the bytes are already in
the image. The two indices are bound before the first reading, since a slice lends from the values it is given.
```maxon
function main() returns ExitCode
	let s = "hello world"
	let first = s.startIndex()
	let last = s.endIndex()
	let before = HeapStats.threadAllocations()
	let sub = s.slice(first, endIndex: last)
	let after = HeapStats.threadAllocations()
	let made = try after - before otherwise panic("out of range")
	print("{made} {sub}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 hello world
```

<!-- test: length-slice-of-a-literal-allocates-nothing -->
The shape that makes a view worth having — a PROPER substring, a window of the bytes. `"hello world"` is
single-byte-grapheme, so `length: 5` is five bytes.
```maxon
function main() returns ExitCode
	let s = "hello world"
	let first = s.startIndex()
	let before = HeapStats.threadAllocations()
	let sub = s.sliceLength(first, length: 5)
	let after = HeapStats.threadAllocations()
	let made = try after - before otherwise panic("out of range")
	print("{made} {sub}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 hello
```

<!-- test: empty-slice-of-a-literal-allocates-nothing -->
An empty window costs nothing either. It is worth its own case because it is the one range whose start and end
coincide, and the view it makes is empty.
```maxon
function main() returns ExitCode
	let s = "hello"
	let first = s.startIndex()
	let before = HeapStats.threadAllocations()
	let sub = s.sliceLength(first, length: 0)
	let after = HeapStats.threadAllocations()
	let made = try after - before otherwise panic("out of range")
	print("{made} [{sub}] {sub.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 [] 0
```

<!-- test: a-slice-in-a-loop-allocates-nothing -->
⭐ **THE SHAPE NO SINGLE-EVALUATION CASE CAN SHOW.** A cost a slice paid would be paid PER EVALUATION, so a loop is
where it is actually spent: 500 trips that each made a record would count 500. The count stays 0 across all of them.
```maxon
function main() returns ExitCode
	let s = "hello world"
	let before = HeapStats.threadAllocations()
	var total = 0 as BytePos
	var trips = 0 as Count
	while trips < 500 'loop'
		let first = s.startIndex()
		let sub = s.sliceLength(first, length: 5)
		total = try total + sub.byteLength() otherwise panic("out of range")
		trips = trips + 1
	end 'loop'
	let after = HeapStats.threadAllocations()
	let made = try after - before otherwise panic("out of range")
	print("{made} {total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 2500
```

<!-- test: a-folded-slice-is-still-copy-on-write -->
⛔ **A WRITE THROUGH A SLICE OF A LITERAL.** The slice is a view of the literal's bytes, which sit in the image, and
a write published back into them is a store into a read-only page: `0xC0000005` on x64 and arm64, and —
worse — a SUCCEEDING store on `wasm32-wasi`, whose linear memory has no read-only segment. The write
must copy first (`.clone()`), exactly as it does for a value written as a literal in source. The receiver must be
left untouched.
```maxon
function main() returns ExitCode
	let s = "hello world"
	var sub = s.sliceLength(s.startIndex(), length: 5).clone()
	sub = "{sub}!"
	print("{sub} {s}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello! hello world
```

<!-- test: a-folded-slice-does-not-corrupt-a-deduped-literal -->
⛔ **ONE SET OF BYTES, TWO NAMES.** The image holds the bytes of a literal once, so the slice of `"hello world"` and
the independently written literal `"hello"` may name the SAME bytes. Writing through the copy of one must not
be visible through the other.
```maxon
function main() returns ExitCode
	let s = "hello world"
	let other = "hello"
	var sub = s.sliceLength(s.startIndex(), length: 5).clone()
	sub = "{sub}!"
	print("{sub} {other}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello! hello
```

<!-- test: a-slice-by-a-run-time-bound-allocates-nothing -->
**THE BOUND NO COMPILE-TIME FOLD COULD GUESS, HELD FROM THE OTHER SIDE.** A literal receiver whose bound is only
known at run time (a `findFirst` result) is a view as well: the count is 0 and the bytes are the right ones. The
search is made before the first reading, so the case measures the slice and not the search.
```maxon
function main() returns ExitCode
	let s = "hello world"
	let first = s.startIndex()
	let idx = try s.findFirst(" ") otherwise s.endIndex()
	let before = HeapStats.threadAllocations()
	let sub = s.slice(first, endIndex: idx)
	let after = HeapStats.threadAllocations()
	let made = try after - before otherwise panic("out of range")
	print("{made} {sub}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 hello
```
