---
feature: stable-partition-managed-pivot
status: selfhosted
keywords: [sort, partition, borrow, managed, element, stability, driftsort]
category: memory
---
# A partition's pivot lives in a storage the partition does not write

## Documentation

`stablePartition`, in `stdlib/collections/array/driftQuicksort.maxon`, rearranges a range of an array around the element at
`pivotIndex`. The compaction cursor of its pass walks up to and past `pivotIndex`, and every store into the range displaces
the element that was there. A pivot that stayed in the range, read in place, would be compared against after its own slot
had been overwritten, so the partition would misclassify every later element: a wrong answer, not a crash.

`stablePartition` therefore parks a clone of the pivot in `pivotHold`, a one-slot storage of its own, before the pass
begins. No store in the pass names that storage, so no store can reach the pivot, and the soundness argument is one sentence
instead of a per-index case analysis.

Both buffering branches are driven with records that are heap records (built by interpolation, so none is a literal): the
pass buffers the smaller of the two classes, `bufferGe` when the `>= pivot` class is the smaller and `bufferLess` when the
`< pivot` class is, and each compacts the other class in place over the pivot's original slot. The cases call the library's
own `stablePartition` as library-tier source staged in `stdlib/collections/array`, where its unmarked declaration is visible.

## Tests

<!-- test: a-partition-parks-its-pivot-out-of-its-own-write-range -->
<!-- tier: stdlib/collections/array -->
### Both buffering branches, with a pivot no store can displace
The library's `stablePartition` runs over arrays of `String`s that are heap records. `bufferGe` buffers the `>= pivot` class and compacts `< pivot` in place; `bufferLess` buffers `< pivot`, compacts `>= pivot`, then shifts it right. Both drive the compaction cursor over the pivot's original slot, and both must still answer correctly: the pivot is parked in a one-slot storage of its own that no store in the pass names, so no store can displace it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StrArray = Array with String

typealias LenArray = Array with ElementIndex

// Built by interpolation, so every record is a heap record rather than a literal.
function pad(n ElementIndex) returns String
	var s = ""
	for k in 0 upto n 'grow'
		s = "{s}{k mod 10}"
	end 'grow'
	return s
end 'pad'

function lensOf(a ElementIndex, b ElementIndex, c ElementIndex, d ElementIndex, e ElementIndex, f ElementIndex) returns LenArray
	var out = LenArray.create(0)
	out.push(a)
	out.push(b)
	out.push(c)
	out.push(d)
	out.push(e)
	out.push(f)
	return out
end 'lensOf'

function run(label String, lens LenArray, pivotIndex ElementIndex) returns String
	var a = StrArray.create(0)
	var scratch = StrArray.create(0)
	for i in 0 upto lens.count() 'build'
		a.push(pad(lens.get(i)))
		scratch.push(pad(1))
	end 'build'
	var hold = StrArray.create(0)
	let p = a.stablePartition(0, hi: lens.count(), pivotIndex: pivotIndex, scratch: scratch, scratchCap: 0, pivotHold: hold, cmp: function(x String, y String) gives x.byteLength().compare(y.byteLength()))
	var out = "{label} p={p} lens="
	for j in 0 upto lens.count() 'show'
		out = "{out} {(try a.get(j) otherwise panic("the partitioned range is in the array")).byteLength()}"
	end 'show'
	return out
end 'run'

function main() returns ExitCode
	print("{run("ge", lens: lensOf(1, b: 2, c: 10, d: 3, e: 20, f: 30), pivotIndex: 2)}\n")
	print("{run("less", lens: lensOf(20, b: 1, c: 10, d: 30, e: 40, f: 50), pivotIndex: 2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ge p=3 lens= 1 2 3 10 20 30
less p=1 lens= 1 20 10 30 40 50
```

<!-- test: a-parked-pivot-keeps-the-partition-stable -->
<!-- tier: stdlib/collections/array -->
### ... and the two classes keep their input order
Soundness is not enough on its own: `sort()` is the STABLE entry, and the partition is where its stability comes from. Six records with two distinct keys, each key carried three times, and a tag in the first byte that the comparator cannot see. Both classes must come out in input-tag order: `1 3 5` (the `< pivot` class) then `0 2 4` (the `>= pivot` class).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias StrArray = Array with String

// A heap record of byte length `key` whose FIRST byte is the input tag. The
// comparator reads only the length, so the tag is invisible to the ordering and
// any reshuffle of equal keys shows up in the tag sequence.
function tagged(key ElementIndex, tag ElementIndex) returns String
	var s = "{tag mod 10}"
	while s.byteLength() < (key as BytePos) 'grow'
		s = "{s}."
	end 'grow'
	return s
end 'tagged'

function main() returns ExitCode
	var a = StrArray.create(0)
	var scratch = StrArray.create(0)
	a.push(tagged(10, tag: 0))
	a.push(tagged(5, tag: 1))
	a.push(tagged(10, tag: 2))
	a.push(tagged(5, tag: 3))
	a.push(tagged(10, tag: 4))
	a.push(tagged(5, tag: 5))
	for f in 0 upto 6 'fillScratch'
		scratch.push(tagged(3, tag: f))
	end 'fillScratch'
	var hold = StrArray.create(0)
	let p = a.stablePartition(0, hi: 6, pivotIndex: 0, scratch: scratch, scratchCap: 0, pivotHold: hold, cmp: function(x String, y String) gives x.byteLength().compare(y.byteLength()))
	var tags = ""
	var lens = ""
	for j in 0 upto 6 'show'
		let v = try a.get(j) otherwise panic("the partitioned range is in the array")
		tags = "{tags}{v.sliceLength(v.startIndex(), length: 1)}"
		lens = "{lens} {v.byteLength()}"
	end 'show'
	print("p={p} tags={tags} lens={lens}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
p=3 tags=135024 lens= 5 5 5 10 10 10
```
