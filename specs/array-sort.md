---
feature: array-sort
status: experimental
keywords: [array, sort, comparable, ordering, driftsort, pdqsort]
category: collections
---

# Array Sort

## Documentation

`Array<T>` exposes four sort entry points:

- `sort()` — stable sort using the element's `Comparable.compare` ordering. Requires `Element implements Comparable`.
- `sortBy(cmp)` — stable sort using a caller-supplied comparator `function(Element, Element) returns Ordering`.
- `sortUnstable()` — unstable sort via the element's `Comparable.compare` ordering. Requires `Element implements Comparable`.
- `sortUnstableBy(cmp)` — unstable sort using a caller-supplied comparator.

The stable entries run driftsort, an adaptive stable powersort-merge sort from the same family as Rust's standard-library `slice::sort`, and the unstable entries run pdqsort; small slices go through sorting networks and insertion sort.

The sort algorithms carry no instrumentation. No entry point takes a sink, no helper emits a dispatch key, and nothing the sort cone reaches writes to `Log` — so the whole cone touches no module storage, which is what lets a service handler sort one of its own fields. Two cases count the comparisons the stable sort asks for, by a comparator that tells a service of each call; the others assert on the sorted result itself.

## Tests

<!-- test: sort-empty -->
Sorting an empty array is a no-op.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.sort()
	print("count={a.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
count=0
```

<!-- test: sort-single -->
Sorting a single-element array is a no-op.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(42)
	a.sort()
	let x = try a.get(0) otherwise return 99
	print("{x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42
```

<!-- test: sort-already-ascending -->
Already-sorted input remains sorted.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(1)
	a.push(2)
	a.push(3)
	a.push(4)
	a.push(5)
	a.sort()
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 3 4 5 
```

<!-- test: sort-descending-input -->
Strictly-descending input becomes strictly ascending.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(5)
	a.push(4)
	a.push(3)
	a.push(2)
	a.push(1)
	a.sort()
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 3 4 5 
```

<!-- test: sort-all-equal -->
All-equal elements are accepted (no shifts performed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(7)
	a.push(7)
	a.push(7)
	a.push(7)
	a.sort()
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 7 7 7 
```

<!-- test: sort-random-permutation -->
A scrambled permutation sorts to ascending order.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(3)
	a.push(1)
	a.push(4)
	a.push(1)
	a.push(5)
	a.push(9)
	a.push(2)
	a.push(6)
	a.push(5)
	a.push(3)
	a.push(5)
	a.sort()
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1 2 3 3 4 5 5 5 6 9 
```

<!-- test: sort-string-elements -->
Reference-typed elements (Strings) sort correctly via the supplied comparator.
This exercises the refcount-on-swap path through `__ManagedMemory.set/get`.
```maxon
typealias StringArray = Array with String

function byLength(a String, b String) returns Ordering
	return a.count().compare(b.count())
end 'byLength'

function main() returns ExitCode
	var a = StringArray.create(0)
	a.push("banana")
	a.push("fig")
	a.push("apple")
	a.push("kiwi")
	a.push("a")
	a.sortBy(byLength)
	for s in a 'p'
		print("{s}\n")
	end 'p'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a
fig
kiwi
apple
banana
```

<!-- test: sort-custom-comparator-descending -->
Custom comparator can invert the natural order.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function descending(x Integer, y Integer) returns Ordering
	return y.compare(x)
end 'descending'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(2)
	a.push(7)
	a.push(1)
	a.push(8)
	a.push(2)
	a.push(8)
	a.sortBy(descending)
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
8 8 7 2 2 1 
```

<!-- test: sortUnstable-comparator -->
`sortUnstableBy(cmp)` returns a sorted result; ordering of equal elements is not promised.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(4)
	a.push(2)
	a.push(5)
	a.push(2)
	a.push(1)
	a.push(3)
	a.sortUnstableBy(ascending)
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 2 3 4 5 
```

<!-- test: sortUnstable-default -->
`sortUnstable()` uses `Comparable.compare`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(9)
	a.push(2)
	a.push(7)
	a.push(4)
	a.sortUnstable()
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 4 7 9 
```

<!-- test: sort-stability -->
The stable `sort()` preserves relative order of equal-key elements.
We sort `(key, original_index)` pairs by key and verify each equal-key
group's original_index sequence is non-decreasing.
```maxon
typealias Integer = int(i64.min to i64.max)

type KeyTag implements Comparable
	export var key as Integer
	export var tag as Integer

	static function init(key Integer, tag Integer) returns Self
		return Self{key: key, tag: tag}
	end 'init'

	function compare(other Self) returns Ordering
		return key.compare(other.key)
	end 'compare'
end 'KeyTag'

typealias KeyTagArray = Array with KeyTag

function main() returns ExitCode
	var a = KeyTagArray.create(0)
	a.push(KeyTag.init(2, tag: 0))
	a.push(KeyTag.init(1, tag: 1))
	a.push(KeyTag.init(2, tag: 2))
	a.push(KeyTag.init(1, tag: 3))
	a.push(KeyTag.init(2, tag: 4))
	a.sort()
	for kt in a 'p'
		print("({kt.key},{kt.tag}) ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
(1,1) (1,3) (2,0) (2,2) (2,4) 
```

## Stage 3: pdqsort (unstable path)

Stage 3 routes the comparator form `sortUnstableBy(cmp)` through pdqsort
for inputs larger than the small-sort threshold (n > 32). The no-arg
`sortUnstable()` (Comparable) shares the `comparableInsertionSort` helper
with `sort()` until self-hosted gains interface-method dispatch on
type-parameter receivers (Phase 11.4).

<!-- test: pdq-correctness-50elem -->
pdqsort produces a sorted result on a 50-element scrambled input.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function main() returns ExitCode
	var a = IntArray.create(0)
	for v in [50, 40, 30, 20, 10, 45, 35, 25, 15, 5, 48, 38, 28, 18, 8, 46, 36, 26, 16, 6, 44, 34, 24, 14, 4, 42, 32, 22, 12, 2, 49, 39, 29, 19, 9, 47, 37, 27, 17, 7, 43, 33, 23, 13, 3, 41, 31, 21, 11, 1] 'fill'
		a.push(v)
	end 'fill'
	a.sortUnstableBy(ascending)
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 
```

<!-- test: pdq-correctness-100elem-loop -->
A 100-element fill via `for i in 0 upto 100 { a.push(formula(i)) }` followed by
`sortUnstable` exercises the register allocator's remat-cycle handling: every
iteration of the spill/color loop the pre-sort fill leaves a constant `2`
(from the loop's increment after a multiplication) un-rematerializable at
its use site inside pdqsort's inlined partition body. Without the
`all-remat-stuck` detection in `runSpillColorLoop`, this pattern spins
the spill loop to its iteration cap, silently leaving a fresh `movRegImm`-defined
vreg uncolored — `applyColoring` then panics downstream in `colorLookupGpr`.
The test compiles only when the cycle detector demotes the rematerializable
to a real spill on the next-to-last iteration.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function main() returns ExitCode
	var a = IntArray.create(0)
	for i in 0 upto 100 'fill'
		a.push((i * 31) + 7)
	end 'fill'
	a.sortUnstableBy(ascending)
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 38 69 100 131 162 193 224 255 286 317 348 379 410 441 472 503 534 565 596 627 658 689 720 751 782 813 844 875 906 937 968 999 1030 1061 1092 1123 1154 1185 1216 1247 1278 1309 1340 1371 1402 1433 1464 1495 1526 1557 1588 1619 1650 1681 1712 1743 1774 1805 1836 1867 1898 1929 1960 1991 2022 2053 2084 2115 2146 2177 2208 2239 2270 2301 2332 2363 2394 2425 2456 2487 2518 2549 2580 2611 2642 2673 2704 2735 2766 2797 2828 2859 2890 2921 2952 2983 3014 3045 3076 
```

<!-- test: pdq-already-sorted -->
Already-sorted input still produces a sorted result.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function main() returns ExitCode
	var a = IntArray.create(0)
	for i in 0 upto 35 'fill'
		a.push(i + 1)
	end 'fill'
	a.sortUnstableBy(ascending)
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 
```

<!-- test: small-sort-network-n4-all-perms -->
Exhaustive: every permutation of [0..4) sorts to ascending order. There are
24 permutations; we test each via a 4-digit index → permutation mapping.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function isSorted(a IntArray) returns bool
	let n = a.count()
	if n <= 1 'trivial'
		return true
	end 'trivial'
	var i = 1 as Count
	while i < n 'scan'
		let prev = a.get(i - 1)
		let curr = a.get(i)
		if prev > curr 'oop'
			return false
		end 'oop'
		i = i + 1
	end 'scan'
	return true
end 'isSorted'

// Build the k-th permutation of [0,1,2,3] using factoriadic decomposition.
function nthPerm4(k Integer) returns IntArray
	var pool = IntArray.create(0)
	pool.push(0)
	pool.push(1)
	pool.push(2)
	pool.push(3)
	var result = IntArray.create(0)
	var remaining = k
	let divs = [6, 2, 1, 1]
	for i in 0 upto 4 'pick'
		let d = try divs.get(i) otherwise panic("divs OOB")
		// Every `divs` entry is >= 1, so `d` is a proven divisor and these divides cannot throw.
		let idx = trunc(remaining / d)
		remaining = remaining mod d
		let v = try pool.get(try idx as ElementIndex otherwise panic("out of range")) otherwise panic("pool OOB")
		result.push(v)
		try pool.remove(try idx as ElementIndex otherwise panic("out of range")) otherwise panic("pool.remove OOB")
	end 'pick'
	return result
end 'nthPerm4'

function main() returns ExitCode
	var k = 0 as Integer
	var failed = 0 as Count
	while k < 24 'eachPerm'
		var perm = nthPerm4(k)
		perm.sortBy(ascending)
		if not isSorted(perm) 'bad'
			failed = try failed + 1 otherwise panic("out of range")
		end 'bad'
		k = k + 1
	end 'eachPerm'
	print("{failed}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

## Stage 4: the stable path above the small-sort cutoff

`sortBy(cmp)` for n > 32 routes through driftsort (Stage 5 and later). The library holds one stable sort
and no second implementation to compare it against: the cross-checks below verify the result against
the definition of a sort instead.

<!-- test: driftsort-correctness-50elem -->
Driftsort produces a sorted result on a 50-element scrambled input.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(50)
	a.push(40)
	a.push(30)
	a.push(20)
	a.push(10)
	a.push(45)
	a.push(35)
	a.push(25)
	a.push(15)
	a.push(5)
	a.push(48)
	a.push(38)
	a.push(28)
	a.push(18)
	a.push(8)
	a.push(46)
	a.push(36)
	a.push(26)
	a.push(16)
	a.push(6)
	a.push(44)
	a.push(34)
	a.push(24)
	a.push(14)
	a.push(4)
	a.push(42)
	a.push(32)
	a.push(22)
	a.push(12)
	a.push(2)
	a.push(49)
	a.push(39)
	a.push(29)
	a.push(19)
	a.push(9)
	a.push(47)
	a.push(37)
	a.push(27)
	a.push(17)
	a.push(7)
	a.push(43)
	a.push(33)
	a.push(23)
	a.push(13)
	a.push(3)
	a.push(41)
	a.push(31)
	a.push(21)
	a.push(11)
	a.push(1)
	a.sortBy(ascending)
	for x in a 'p'
		print("{x} ")
	end 'p'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 
```

<!-- test: driftsort-stability -->
Driftsort is stable: equal-key elements keep their relative order. We sort
`(key, original_index)` pairs by key and check that within each equal-key
group, the original_index sequence is non-decreasing.
```maxon
typealias Integer = int(i64.min to i64.max)

type KeyTag implements Comparable
	export var key as Integer
	export var tag as Integer

	static function init(key Integer, tag Integer) returns Self
		return Self{key: key, tag: tag}
	end 'init'

	function compare(other Self) returns Ordering
		return key.compare(other.key)
	end 'compare'
end 'KeyTag'

typealias KeyTagArray = Array with KeyTag

function byKey(a KeyTag, b KeyTag) returns Ordering
	return a.key.compare(b.key)
end 'byKey'

function main() returns ExitCode
	var a = KeyTagArray.create(0)
	a.push(KeyTag.init(2, tag: 0))
	a.push(KeyTag.init(1, tag: 1))
	a.push(KeyTag.init(2, tag: 2))
	a.push(KeyTag.init(1, tag: 3))
	a.push(KeyTag.init(2, tag: 4))
	a.push(KeyTag.init(1, tag: 5))
	a.push(KeyTag.init(3, tag: 6))
	a.push(KeyTag.init(2, tag: 7))
	a.push(KeyTag.init(3, tag: 8))
	a.push(KeyTag.init(1, tag: 9))
	a.push(KeyTag.init(2, tag: 10))
	a.push(KeyTag.init(1, tag: 11))
	a.push(KeyTag.init(3, tag: 12))
	a.push(KeyTag.init(2, tag: 13))
	a.push(KeyTag.init(1, tag: 14))
	a.push(KeyTag.init(3, tag: 15))
	a.push(KeyTag.init(2, tag: 16))
	a.push(KeyTag.init(1, tag: 17))
	a.push(KeyTag.init(2, tag: 18))
	a.push(KeyTag.init(1, tag: 19))
	a.push(KeyTag.init(3, tag: 20))
	a.push(KeyTag.init(2, tag: 21))
	a.push(KeyTag.init(1, tag: 22))
	a.push(KeyTag.init(3, tag: 23))
	a.push(KeyTag.init(2, tag: 24))
	a.push(KeyTag.init(1, tag: 25))
	a.push(KeyTag.init(2, tag: 26))
	a.push(KeyTag.init(1, tag: 27))
	a.push(KeyTag.init(3, tag: 28))
	a.push(KeyTag.init(2, tag: 29))
	a.push(KeyTag.init(1, tag: 30))
	a.push(KeyTag.init(3, tag: 31))
	a.push(KeyTag.init(2, tag: 32))
	a.push(KeyTag.init(1, tag: 33))
	a.push(KeyTag.init(2, tag: 34))
	a.sortBy(byKey)
	// Walk the sorted output: within each equal-key run the tag sequence
	// must be non-decreasing for stability. Print the first violator if any.
	var ok = true
	var i = 1 as Count
	while i < a.count() 'check'
		let prev = a.get(i - 1)
		let curr = a.get(i)
		if prev.key == curr.key 'sameKey'
			if prev.tag > curr.tag 'outOfOrder'
				ok = false
				print("instability at i={i}: ({prev.key},{prev.tag}) before ({curr.key},{curr.tag})\n")
			end 'outOfOrder'
		end 'sameKey'
		i = i + 1
	end 'check'
	if ok 'stable'
		print("stable\n")
	end 'stable'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
stable
```

## Stage 5: Driftsort run creation + powersort merge policy

Stage 5 makes `Array.sort()` and `Array.sortBy(cmp)` route through driftsort
instead of bottom-up merge sort. Driftsort is the "drift" hybrid of bottom-up
merging and top-down partitioning (the same family as Rust's stdlib
`slice::sort`): a stable quicksort manufactures large runs, which a powersort
merge stack then combines. It:

- Detects natural ascending and strictly-descending runs at the head of the
  unsorted region (`naturalRunLen`), reversing descending runs in place so the
  rest of the algorithm always sees ascending input.
- Uses a `minGoodRunLen` threshold of `min(ceil(n/2), 64)` for n ≤ 4096 and
  `floor(sqrt(n))` beyond — much larger than a classic timsort minrun, which
  keeps the merge stack shallow and shifts work onto the cache-friendly
  quicksort run-builder.
- When a natural run is shorter than `minGoodRunLen`, **creates** a run of that
  length instead of insertion-padding it. On short inputs (n ≤ 64) it sorts the
  block eagerly with the stable quicksort; on larger inputs it records an
  *unsorted logical run* and quicksorts it lazily, right before the run is
  physically merged.
- Pushes each run onto a stack, using the powersort merge policy (Munro & Wild,
  2018; driftsort's exact `merge_tree_depth` / `ceil(2^62/n)` scale form) to
  decide when to merge adjacent stack entries. Powersort approximates the
  optimal merge tree while making each merge decision once per run boundary.

<!-- test: driftsort-sorted-and-multiset-preserved -->
Driftsort's output on a scrambled 40-element input is verified
against the definition of a sort rather than against a second implementation.
Every adjacent pair must be ordered, and the multiset must survive — the
element count, the sum and the sum of squares taken before the sort must all
come back unchanged, so an output that is ordered because the sort dropped,
duplicated or invented an element fails here.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(11)
	a.push(7)
	a.push(3)
	a.push(13)
	a.push(5)
	a.push(2)
	a.push(17)
	a.push(1)
	a.push(19)
	a.push(8)
	a.push(4)
	a.push(15)
	a.push(6)
	a.push(20)
	a.push(10)
	a.push(14)
	a.push(9)
	a.push(18)
	a.push(12)
	a.push(16)
	a.push(31)
	a.push(27)
	a.push(23)
	a.push(33)
	a.push(25)
	a.push(22)
	a.push(37)
	a.push(21)
	a.push(39)
	a.push(28)
	a.push(24)
	a.push(35)
	a.push(26)
	a.push(40)
	a.push(30)
	a.push(34)
	a.push(29)
	a.push(38)
	a.push(32)
	a.push(36)
	let n = a.count()
	var sum = 0 as Integer
	var squares = 0 as Integer
	for x in a 'tally'
		sum = try sum + x otherwise panic("out of range")
		squares = try squares + x * x otherwise panic("out of range")
	end 'tally'
	a.sortBy(ascending)
	var ordered = a.count() == n
	var sumAfter = 0 as Integer
	var squaresAfter = 0 as Integer
	for i in 0 upto a.count() 'walk'
		let v = a.get(i)
		sumAfter = try sumAfter + v otherwise panic("out of range")
		squaresAfter = try squaresAfter + v * v otherwise panic("out of range")
		if i > 0 'pair'
			let p = a.get(i - 1)
			if p > v 'oop'
				ordered = false
			end 'oop'
		end 'pair'
	end 'walk'
	if ordered and sumAfter == sum and squaresAfter == squares 'ok'
		print("sorted\n")
	end 'ok' else 'bad'
		print("BROKEN\n")
	end 'bad'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sorted
```

## Cross-checks: the sorted result checked against the definition of a sort

Each case but the last checks its own output rather than a second sort's: a
second implementation is one more sort to maintain, and a bug the two shared
would read as agreement. The last compares with a plain insertion sort, too
simple to share a bug with driftsort. Every adjacent pair must be ordered by the comparator and
the multiset must survive — the element count, the sum and the sum of squares
taken before the sort all unchanged after it, so an output that is ordered
because an element was dropped, duplicated or invented still fails.

<!-- test: driftsort-stage7-cross-check-large -->
Large cross-check on a 100-element input that mixes a long descending run
with a long ascending one — the shape that exercises the buffered and
rotation merges depending on run sizes. The sorted result must be ordered
pairwise and must hold the same multiset it started with: same count, same
sum, same sum of squares.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function main() returns ExitCode
	var a = IntArray.create(0)
	// 50 descending then 50 ascending — two large runs after findRun.
	a.push(100)
	a.push(99)
	a.push(98)
	a.push(97)
	a.push(96)
	a.push(95)
	a.push(94)
	a.push(93)
	a.push(92)
	a.push(91)
	a.push(90)
	a.push(89)
	a.push(88)
	a.push(87)
	a.push(86)
	a.push(85)
	a.push(84)
	a.push(83)
	a.push(82)
	a.push(81)
	a.push(80)
	a.push(79)
	a.push(78)
	a.push(77)
	a.push(76)
	a.push(75)
	a.push(74)
	a.push(73)
	a.push(72)
	a.push(71)
	a.push(70)
	a.push(69)
	a.push(68)
	a.push(67)
	a.push(66)
	a.push(65)
	a.push(64)
	a.push(63)
	a.push(62)
	a.push(61)
	a.push(60)
	a.push(59)
	a.push(58)
	a.push(57)
	a.push(56)
	a.push(55)
	a.push(54)
	a.push(53)
	a.push(52)
	a.push(51)
	a.push(1)
	a.push(2)
	a.push(3)
	a.push(4)
	a.push(5)
	a.push(6)
	a.push(7)
	a.push(8)
	a.push(9)
	a.push(10)
	a.push(11)
	a.push(12)
	a.push(13)
	a.push(14)
	a.push(15)
	a.push(16)
	a.push(17)
	a.push(18)
	a.push(19)
	a.push(20)
	a.push(21)
	a.push(22)
	a.push(23)
	a.push(24)
	a.push(25)
	a.push(26)
	a.push(27)
	a.push(28)
	a.push(29)
	a.push(30)
	a.push(31)
	a.push(32)
	a.push(33)
	a.push(34)
	a.push(35)
	a.push(36)
	a.push(37)
	a.push(38)
	a.push(39)
	a.push(40)
	a.push(41)
	a.push(42)
	a.push(43)
	a.push(44)
	a.push(45)
	a.push(46)
	a.push(47)
	a.push(48)
	a.push(49)
	a.push(50)
	let n = a.count()
	var sum = 0 as Integer
	var squares = 0 as Integer
	for x in a 'tally'
		sum = try sum + x otherwise panic("out of range")
		squares = try squares + x * x otherwise panic("out of range")
	end 'tally'
	a.sortBy(ascending)
	var ordered = a.count() == n
	var sumAfter = 0 as Integer
	var squaresAfter = 0 as Integer
	for i in 0 upto a.count() 'walk'
		let v = a.get(i)
		sumAfter = try sumAfter + v otherwise panic("out of range")
		squaresAfter = try squaresAfter + v * v otherwise panic("out of range")
		if i > 0 'pair'
			let p = a.get(i - 1)
			if p > v 'oop'
				ordered = false
			end 'oop'
		end 'pair'
	end 'walk'
	if ordered and sumAfter == sum and squaresAfter == squares 'ok'
		print("sorted\n")
	end 'ok' else 'bad'
		print("BROKEN\n")
	end 'bad'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sorted
```

<!-- test: driftsort-stage6-cross-check -->
Cross-check (Stage 5 + Stage 6 combined): driftsort uses bounded scratch and
may fall back to the rotation merge. Whichever merge path the 40-element
input takes, the result must come out ordered pairwise with its multiset
intact — same count, same sum, same sum of squares.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function main() returns ExitCode
	var a = IntArray.create(0)
	a.push(40)
	a.push(20)
	a.push(60)
	a.push(10)
	a.push(50)
	a.push(30)
	a.push(70)
	a.push(15)
	a.push(45)
	a.push(25)
	a.push(65)
	a.push(35)
	a.push(55)
	a.push(5)
	a.push(75)
	a.push(12)
	a.push(42)
	a.push(22)
	a.push(62)
	a.push(32)
	a.push(52)
	a.push(2)
	a.push(72)
	a.push(8)
	a.push(48)
	a.push(28)
	a.push(68)
	a.push(38)
	a.push(58)
	a.push(18)
	a.push(78)
	a.push(4)
	a.push(44)
	a.push(24)
	a.push(64)
	a.push(34)
	a.push(54)
	a.push(14)
	a.push(74)
	a.push(6)
	let n = a.count()
	var sum = 0 as Integer
	var squares = 0 as Integer
	for x in a 'tally'
		sum = try sum + x otherwise panic("out of range")
		squares = try squares + x * x otherwise panic("out of range")
	end 'tally'
	a.sortBy(ascending)
	var ordered = a.count() == n
	var sumAfter = 0 as Integer
	var squaresAfter = 0 as Integer
	for i in 0 upto a.count() 'walk'
		let v = a.get(i)
		sumAfter = try sumAfter + v otherwise panic("out of range")
		squaresAfter = try squaresAfter + v * v otherwise panic("out of range")
		if i > 0 'pair'
			let p = a.get(i - 1)
			if p > v 'oop'
				ordered = false
			end 'oop'
		end 'pair'
	end 'walk'
	if ordered and sumAfter == sum and squaresAfter == squares 'ok'
		print("sorted\n")
	end 'ok' else 'bad'
		print("BROKEN\n")
	end 'bad'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sorted
```

<!-- test: driftsort-large-sqrt-cross-check -->
Large cross-check crossing the n > 4096 boundary, where `minGoodRunLen`
switches to `floor(sqrt(n))` and run creation uses the stable quicksort
(including its partition path on runs > 32). A pseudo-random 5000-element
input — with duplicate keys, since the values are masked to 16 bits — must
come out ordered pairwise and carrying the same multiset: same count, same
sum, same sum of squares.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function ascending(x Integer, y Integer) returns Ordering
	return x.compare(y)
end 'ascending'

function main() returns ExitCode
	var a = IntArray.create(0)
	var r = 2463534242 as Integer
	for i in 0 upto 5000 'fill'
		r = (try r * 1103515245 + 12345 otherwise panic("out of range")) and 0x7FFFFFFF
		a.push(r and 0xFFFF)
	end 'fill'
	let n = a.count()
	var sum = 0 as Integer
	var squares = 0 as Integer
	for x in a 'tally'
		sum = try sum + x otherwise panic("out of range")
		squares = try squares + x * x otherwise panic("out of range")
	end 'tally'
	a.sortBy(ascending)
	var ordered = a.count() == n
	var sumAfter = 0 as Integer
	var squaresAfter = 0 as Integer
	for i in 0 upto a.count() 'walk'
		let v = a.get(i)
		sumAfter = try sumAfter + v otherwise panic("out of range")
		squaresAfter = try squaresAfter + v * v otherwise panic("out of range")
		if i > 0 'pair'
			let p = a.get(i - 1)
			if p > v 'oop'
				ordered = false
			end 'oop'
		end 'pair'
	end 'walk'
	if ordered and sumAfter == sum and squaresAfter == squares 'ok'
		print("sorted\n")
	end 'ok' else 'bad'
		print("BROKEN\n")
	end 'bad'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sorted
```

<!-- test: driftsort-compare-count-grows-as-n-log-n -->
The stable sort does `O(n log n)` comparisons. 65,536 pseudo-random keys are sorted through a comparator
that tells a counting service of each call, and the count must be at least one per element and stay within 32 per element — twice `log2(65536)`. A merge
policy that folds every new run into the run beside it, or a node power that reads as zero, costs
`O(n^1.5)` here: more than 150 per element.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

service Tally
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function bump(mutates self)
		self.calls = try self.calls + 1 otherwise panic("a count of calls fits")
	end 'bump'

	export function total() returns Integer
		return self.calls
	end 'total'
end 'Tally'

function counted(x Integer, y Integer, tally Tally.handle) returns Ordering
	try tally.bump() otherwise panic("the tally is running")
	return x.compare(y)
end 'counted'

function main() returns ExitCode
	let tally = spawn Tally.create()
	let counter = tally.handle
	var a = IntArray.create(0)
	var r = 2463534242 as Integer

	for i in 0 upto 65536 'fill'
		r = (try r * 1103515245 + 12345 otherwise panic("a 31-bit generator")) and 0x7FFFFFFF
		a.push(r and 0xFFFFF)
	end 'fill'

	a.sortBy(function(x Integer, y Integer) gives counted(x, y: y, tally: counter))
	var ordered = true

	for i in 1 upto a.count() 'walk'
		let p = a.get(i - 1)
		let v = a.get(i)

		if p > v 'outOfOrder'
			ordered = false
		end 'outOfOrder'
	end 'walk'

	let calls = try await tally.total() otherwise panic("the tally is running")

	let bound = try 32 * (a.count() as Integer) otherwise panic("a bound that fits")

	if ordered and calls >= (a.count() as Integer) and calls <= bound 'withinTheBound'
		print("sorted within n log n\n")
	end 'withinTheBound' else 'overTheBound'
		print("ordered={ordered} compares={calls}\n")
	end 'overTheBound'

	tally.handle.shutdown()
	tally.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sorted within n log n
```

<!-- test: driftsort-survives-a-quicksort-adversary -->
The stable sort stays within a bound of comparisons against an adversary that decides the keys while the sort asks for them. A
service holds the keys, which start undecided, and answers every comparison from them; when the sort compares two
undecided items it fixes one of them to the next solid value, and every eighth item is fixed before it is asked about so that
no long run forms. The sort never sees the keys, so the order it settles on is checked against the service's afterwards, and
the comparisons it asked for must number at least one per item and stay within 64 per item.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

let Items = 8192

let ComparesPerItemBound = 64

let RunBreakerStride = 8

service Adversary
	var values as IntArray
	var solid as Integer
	var candidate as Integer
	var calls as Integer

	static function create(items Integer) returns Self
		var values = IntArray.create(0)
		var solid = 0 as Integer

		for i in 0 upto items 'fill'
			if i mod RunBreakerStride == RunBreakerStride - 1 'breaksARun'
				values.push(solid)
				solid = try solid + 1 otherwise panic("a few solid values")
			end 'breaksARun' else 'undecided'
				values.push(items)
			end 'undecided'
		end 'fill'

		return Self{values: values, solid: solid, candidate: 0, calls: 0}
	end 'create'

	function valueOf(item Integer) returns Integer
		return try self.values.get(try item as ElementIndex otherwise panic("an item is an index")) otherwise panic("every item the sort holds is one this adversary numbered")
	end 'valueOf'

	export function compare(mutates self, x Integer, y Integer) returns Ordering
		self.calls = try self.calls + 1 otherwise panic("a count of calls fits")

		if self.valueOf(x) == Items and self.valueOf(y) == Items 'bothUndecided'
			let victim = x if x == self.candidate else y
			try self.values.set(try victim as ElementIndex otherwise panic("an item is an index"), value: self.solid) otherwise panic("every item the sort holds is one this adversary numbered")
			self.solid = try self.solid + 1 otherwise panic("a few solid values")
		end 'bothUndecided'

		if self.valueOf(x) == Items 'xUndecided'
			self.candidate = x
		end 'xUndecided' else if self.valueOf(y) == Items 'yUndecided'
			self.candidate = y
		end 'yUndecided'

		return self.valueOf(x).compare(self.valueOf(y))
	end 'compare'

	export function outOfOrder(consumes order IntArray) returns Integer
		var count = 0 as Integer

		for i in 1 upto order.count() 'walk'
			if self.valueOf(order.get(i - 1)) > self.valueOf(order.get(i)) 'misordered'
				count = try count + 1 otherwise panic("a few pairs")
			end 'misordered'
		end 'walk'

		return count
	end 'outOfOrder'

	export function compares() returns Integer
		return self.calls
	end 'compares'
end 'Adversary'

function ask(x Integer, y Integer, adversary Adversary.handle) returns Ordering
	let answer = try adversary.compare(x, y: y) otherwise panic("the adversary is running")
	return await answer
end 'ask'

function main() returns ExitCode
	let adversary = spawn Adversary.create(Items)
	let handle = adversary.handle
	let asker = adversary.handle
	var items = IntArray.create(0)

	for i in 0 upto Items 'fill'
		items.push(i)
	end 'fill'

	items.sortBy(function(x Integer, y Integer) gives ask(x, y: y, adversary: asker))
	let unordered = try await handle.outOfOrder(items) otherwise panic("the adversary answers")
	let calls = try await handle.compares() otherwise panic("the adversary answers")
	let bound = ComparesPerItemBound * Items

	if unordered == 0 and calls >= Items and calls <= bound 'withinTheBound'
		print("sorted within the bound\n")
	end 'withinTheBound' else 'overTheBound'
		print("unordered={unordered} compares={calls} perItem={calls / Items}\n")
	end 'overTheBound'

	adversary.handle.shutdown()
	adversary.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sorted within the bound
```

<!-- test: pdqsort-survives-a-quicksort-adversary -->
The unstable sort against the same adversary. It makes the partitions uneven until pdqsort gives them up for its heapsort, so
the order that the heapsort leaves is checked here. It may ask for 96 comparisons per item: up to two for each of the 26 uneven
levels it allows, and the heapsort's own `2 * log2(8192)`, with some to spare.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

let Items = 8192

let ComparesPerItemBound = 96

let RunBreakerStride = 8

service Adversary
	var values as IntArray
	var solid as Integer
	var candidate as Integer
	var calls as Integer

	static function create(items Integer) returns Self
		var values = IntArray.create(0)
		var solid = 0 as Integer

		for i in 0 upto items 'fill'
			if i mod RunBreakerStride == RunBreakerStride - 1 'breaksARun'
				values.push(solid)
				solid = try solid + 1 otherwise panic("a few solid values")
			end 'breaksARun' else 'undecided'
				values.push(items)
			end 'undecided'
		end 'fill'

		return Self{values: values, solid: solid, candidate: 0, calls: 0}
	end 'create'

	function valueOf(item Integer) returns Integer
		return try self.values.get(try item as ElementIndex otherwise panic("an item is an index")) otherwise panic("every item the sort holds is one this adversary numbered")
	end 'valueOf'

	export function compare(mutates self, x Integer, y Integer) returns Ordering
		self.calls = try self.calls + 1 otherwise panic("a count of calls fits")

		if self.valueOf(x) == Items and self.valueOf(y) == Items 'bothUndecided'
			let victim = x if x == self.candidate else y
			try self.values.set(try victim as ElementIndex otherwise panic("an item is an index"), value: self.solid) otherwise panic("every item the sort holds is one this adversary numbered")
			self.solid = try self.solid + 1 otherwise panic("a few solid values")
		end 'bothUndecided'

		if self.valueOf(x) == Items 'xUndecided'
			self.candidate = x
		end 'xUndecided' else if self.valueOf(y) == Items 'yUndecided'
			self.candidate = y
		end 'yUndecided'

		return self.valueOf(x).compare(self.valueOf(y))
	end 'compare'

	export function outOfOrder(consumes order IntArray) returns Integer
		var count = 0 as Integer

		for i in 1 upto order.count() 'walk'
			if self.valueOf(order.get(i - 1)) > self.valueOf(order.get(i)) 'misordered'
				count = try count + 1 otherwise panic("a few pairs")
			end 'misordered'
		end 'walk'

		return count
	end 'outOfOrder'

	export function compares() returns Integer
		return self.calls
	end 'compares'
end 'Adversary'

function ask(x Integer, y Integer, adversary Adversary.handle) returns Ordering
	let answer = try adversary.compare(x, y: y) otherwise panic("the adversary is running")
	return await answer
end 'ask'

function main() returns ExitCode
	let adversary = spawn Adversary.create(Items)
	let handle = adversary.handle
	let asker = adversary.handle
	var items = IntArray.create(0)

	for i in 0 upto Items 'fill'
		items.push(i)
	end 'fill'

	items.sortUnstableBy(function(x Integer, y Integer) gives ask(x, y: y, adversary: asker))
	let unordered = try await handle.outOfOrder(items) otherwise panic("the adversary answers")
	let calls = try await handle.compares() otherwise panic("the adversary answers")
	let bound = ComparesPerItemBound * Items

	if unordered == 0 and calls >= Items and calls <= bound 'withinTheBound'
		print("sorted within the bound\n")
	end 'withinTheBound' else 'overTheBound'
		print("unordered={unordered} compares={calls} perItem={calls / Items}\n")
	end 'overTheBound'

	adversary.handle.shutdown()
	adversary.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sorted within the bound
```

<!-- test: sort-by-agrees-with-a-plain-insertion-sort-on-thousands-of-arrays -->
`sortBy` against a plain stable insertion sort, the one reference simple enough to trust, written out
in the case. Every length from 0 to 300, then 700 and 4097 (past the `n > 4096` switch to
`floor(sqrt(n))` runs), in four shapes (random keys, rising and falling saws, nearly sorted) and four
key spreads from 2 to 2^20: 4848 arrays of keys that carry their arrival in their low bits, compared
by key alone, so an array agrees only where the sort is stable as well as ordered. Arrays up to 120
elements are sorted again as records, whose elements the sort clones and drops.
```maxon
typealias SortKey = int(0 to u32.max)

typealias Tally = int(0 to u64.max)

typealias Spread = int(1 to 1048576)

typealias TallyArray = Array with Tally

typealias SpreadArray = Array with Spread

typealias LengthArray = Array with Count

// An arrival is below this, so a packed element is its key times it plus its arrival.
let ArrivalScale = 1048576

let Shapes = 4

let LongestRecordLength = 120

type Ticket
	export var key as SortKey
	export var arrival as Tally

	static function create(key SortKey, arrival Tally) returns Self
		return Self{key: key, arrival: arrival}
	end 'create'
end 'Ticket'

typealias TicketArray = Array with Ticket

function byKey(a Ticket, b Ticket) returns Ordering
	return a.key.compare(b.key)
end 'byKey'

function byPackedKey(a Tally, b Tally) returns Ordering
	return (a / ArrivalScale).compare(b / ArrivalScale)
end 'byPackedKey'

function nextSeed(seed Tally) returns Tally
	return try (seed * 1103515245 + 12345) mod 2147483648 otherwise panic("out of range")
end 'nextSeed'

// The key at `at` of an array of n elements in a shape: 0 random, 1 a rising saw, 2 a falling saw, 3 nearly sorted.
function keyOf(shape Count, at Count, n Count, spread Spread, random Tally) returns SortKey
	var key = random
	if shape == 1 'rising'
		key = at as Tally
	end 'rising' else if shape == 2 'falling'
		key = try (n - at) as Tally otherwise panic("out of range")
	end 'falling' else if shape == 3 'nearly'
		key = try (at as Tally) + random mod 4 otherwise panic("out of range")
	end 'nearly'
	return (key mod (spread as Tally)) as SortKey
end 'keyOf'

function referencePacked(mutates xs TallyArray)
	for i in 1 upto xs.count() 'insert'
		let pending = xs.get(i)
		var j = i
		while j > 0 requires j < xs.count() 'shift'
			let before = xs.get(j - 1)
			if before / ArrivalScale <= pending / ArrivalScale then break
			xs.set(j, value: before)
			j = j - 1
		end 'shift'
		xs.set(j, value: pending)
	end 'insert'
end 'referencePacked'

function referenceTickets(mutates xs TicketArray)
	for i in 1 upto xs.count() 'insert'
		let pending = xs.get(i).clone()
		var j = i
		while j > 0 requires j < xs.count() 'shift'
			if xs.get(j - 1).key <= pending.key then break
			let moved = xs.get(j - 1).clone()
			xs.set(j, value: moved)
			j = j - 1
		end 'shift'
		xs.set(j, value: pending)
	end 'insert'
end 'referenceTickets'

function ticketsAgree(sorted TicketArray, reference TicketArray) returns bool
	if sorted.count() != reference.count() then return false
	for i in 0 upto sorted.count() 'each'
		let a = sorted.get(i)
		let b = reference.get(i)
		if a.key != b.key or a.arrival != b.arrival then return false
	end 'each'
	return true
end 'ticketsAgree'

function main() returns ExitCode
	var spreads = SpreadArray.create(0)
	for spread in [2, 7, 64, 1048576] 'spreads'
		spreads.push(spread)
	end 'spreads'
	var lengths = LengthArray.create(0)
	for n in 0 to 300 'short'
		lengths.push(n)
	end 'short'
	lengths.push(700)
	lengths.push(4097)
	var seed = 11 as Tally
	var compared = 0 as Tally
	var disagreed = 0 as Tally
	for n in lengths 'eachLength'
		for shape in 0 upto Shapes 'eachShape'
			for spread in spreads 'eachSpread'
				var packed = TallyArray.create(0)
				var tickets = TicketArray.create(0)
				for arrival in 0 upto n 'fill'
					seed = nextSeed(seed)
					let key = keyOf(shape, at: arrival, n: n, spread: spread, random: seed / 65536)
					packed.push(try (key as Tally) * ArrivalScale + (arrival as Tally) otherwise panic("out of range"))
					if n <= LongestRecordLength then tickets.push(Ticket.create(key, arrival: arrival as Tally))
				end 'fill'
				var packedReference = packed.clone()
				referencePacked(packedReference)
				packed.sortBy(byPackedKey)
				var ticketReference = tickets.clone()
				referenceTickets(ticketReference)
				tickets.sortBy(byKey)
				compared = try compared + 1 otherwise panic("out of range")
				if not packed.equals(packedReference) or not ticketsAgree(tickets, reference: ticketReference) 'disagrees'
					disagreed = try disagreed + 1 otherwise panic("out of range")
				end 'disagrees'
			end 'eachSpread'
		end 'eachShape'
	end 'eachLength'
	print("compared {compared} arrays, {disagreed} disagreed\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
compared 4848 arrays, 0 disagreed
```

<!-- test: a-sort-whose-merge-buffer-holds-nothing-merges-by-rotation-and-stays-stable -->
<!-- tier: stdlib/collections/array -->
`sortBy`'s buffer holds the smaller side of every merge, so its merges never reach the rotation merge,
the fallback for a merge that does not fit. `driftsortBuffered` is the sort with the buffer's size
given: with a buffer of no elements every merge but one with an empty side rotates. The same
comparison with a plain stable insertion sort as above, over every length from 0 to 72 and over 129, 200 and 257, in
the four shapes and three key spreads, the narrow ones holding many equal keys, which each of the
rotation's two binary searches must keep in arrival order.
```maxon
typealias SortKey = int(0 to u32.max)

typealias Tally = int(0 to u64.max)

typealias Spread = int(1 to 1048576)

typealias TallyArray = Array with Tally

typealias SpreadArray = Array with Spread

typealias LengthArray = Array with Count

// An arrival is below this, so a packed element is its key times it plus its arrival.
let ArrivalScale = 1048576

let Shapes = 4

// Every length up to this is run: past the small-sort threshold and the eager run limit, a merge has long sides.
let LongestEveryLength = 72

// The rotation merge's buffer: none, so no merge with two sides fits it.
let NoBuffer = 0

function byPackedKey(a Tally, b Tally) returns Ordering
	return (a / ArrivalScale).compare(b / ArrivalScale)
end 'byPackedKey'

function nextSeed(seed Tally) returns Tally
	return try (seed * 1103515245 + 12345) mod 2147483648 otherwise panic("out of range")
end 'nextSeed'

// The key at `at` of an array of n elements in a shape: 0 random, 1 a rising saw, 2 a falling saw, 3 nearly sorted.
function keyOf(shape Count, at Count, n Count, spread Spread, random Tally) returns SortKey
	var key = random
	if shape == 1 'rising'
		key = at as Tally
	end 'rising' else if shape == 2 'falling'
		key = try (n - at) as Tally otherwise panic("out of range")
	end 'falling' else if shape == 3 'nearly'
		key = try (at as Tally) + random mod 4 otherwise panic("out of range")
	end 'nearly'
	return (key mod (spread as Tally)) as SortKey
end 'keyOf'

function referencePacked(mutates xs TallyArray)
	for i in 1 upto xs.count() 'insert'
		let pending = xs.get(i)
		var j = i
		while j > 0 requires j < xs.count() 'shift'
			let before = xs.get(j - 1)
			if before / ArrivalScale <= pending / ArrivalScale then break
			xs.set(j, value: before)
			j = j - 1
		end 'shift'
		xs.set(j, value: pending)
	end 'insert'
end 'referencePacked'

function main() returns ExitCode
	var spreads = SpreadArray.create(0)
	for spread in [2, 7, 1048576] 'spreads'
		spreads.push(spread)
	end 'spreads'
	var lengths = LengthArray.create(0)
	for n in 0 to LongestEveryLength 'short'
		lengths.push(n)
	end 'short'
	for n in [129, 200, 257] 'long'
		lengths.push(n)
	end 'long'
	var seed = 23 as Tally
	var compared = 0 as Tally
	var disagreed = 0 as Tally
	for n in lengths 'eachLength'
		for shape in 0 upto Shapes 'eachShape'
			for spread in spreads 'eachSpread'
				var packed = TallyArray.create(0)
				for arrival in 0 upto n 'fill'
					seed = nextSeed(seed)
					let key = keyOf(shape, at: arrival, n: n, spread: spread, random: seed / 65536)
					packed.push(try (key as Tally) * ArrivalScale + (arrival as Tally) otherwise panic("out of range"))
				end 'fill'
				var reference = packed.clone()
				referencePacked(reference)
				packed.driftsortBuffered(0, hi: packed.count(), scratchCap: NoBuffer, cmp: byPackedKey)
				compared = try compared + 1 otherwise panic("out of range")
				if not packed.equals(reference) then disagreed = try disagreed + 1 otherwise panic("out of range")
			end 'eachSpread'
		end 'eachShape'
	end 'eachLength'
	print("compared {compared} arrays, {disagreed} disagreed\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
compared 912 arrays, 0 disagreed
```


## Duplicate-heavy inputs

<!-- test: error.a-let-adversary-a-comparator-closure-writes-is-refused -->
The adversary is a `let` handed to `sortAgainst`, whose comparator closure writes the adversary it captured: `SortComparator` does not declare `mutates captures`, so the closure is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

let Items = 65536

let ComparesPerItemBound = 64

let RunBreakerStride = 8

type Adversary
	export var values as IntArray
	export var solid as Integer
	export var candidate as Integer
	export var gas as Integer
	export var calls as Integer

	static function create(items Integer) returns Adversary
		var values = IntArray.create(0)
		var solid = 0 as Integer
		for i in 0 upto items 'fill'
			if i mod RunBreakerStride == RunBreakerStride - 1 'breaksARun'
				values.push(solid)
				solid = solid + 1
			end 'breaksARun' else 'undecided'
				values.push(items)
			end 'undecided'
		end 'fill'
		return Self{values: values, solid: solid, candidate: 0, gas: items, calls: 0}
	end 'create'

	function valueOf(item Integer) returns Integer
		return try self.values.get(try item as ElementIndex otherwise panic("out of range")) otherwise panic("Adversary.valueOf: every item the sort holds is one this adversary numbered")
	end 'valueOf'

	function freeze(mutates self, item Integer)
		try self.values.set(try item as ElementIndex otherwise panic("out of range"), value: self.solid) otherwise panic("Adversary.freeze: every item the sort holds is one this adversary numbered")
		self.solid = try self.solid + 1 otherwise panic("out of range")
	end 'freeze'

	function compare(mutates self, x Integer, y Integer) returns Ordering
		self.calls = try self.calls + 1 otherwise panic("out of range")
		if self.valueOf(x) == self.gas and self.valueOf(y) == self.gas 'bothUndecided'
			if x == self.candidate 'freezeTheCandidate'
				self.freeze(x)
			end 'freezeTheCandidate' else 'freezeTheOther'
				self.freeze(y)
			end 'freezeTheOther'
		end 'bothUndecided'
		if self.valueOf(x) == self.gas 'xUndecided'
			self.candidate = x
		end 'xUndecided' else if self.valueOf(y) == self.gas 'yUndecided'
			self.candidate = y
		end 'yUndecided'
		return self.valueOf(x).compare(self.valueOf(y))
	end 'compare'
end 'Adversary'

function adversarial(x Integer, y Integer, mutates adversary Adversary) returns Ordering
	return adversary.compare(x, y: y)
end 'adversarial'

function sortAgainst(mutates items IntArray, adversary Adversary)
	items.sortBy(function(x Integer, y Integer) gives adversarial(x, y: y, adversary: adversary))
end 'sortAgainst'

function main() returns ExitCode
	var items = IntArray.create(0)
	for i in 0 upto Items 'fill'
		items.push(i)
	end 'fill'
	let adversary = Adversary.create(Items)
	sortAgainst(items, adversary: adversary)
	var ordered = true
	for i in 1 upto items.count() 'walk'
		let before = try items.get(i - 1) otherwise return 99
		let after = try items.get(i) otherwise return 99
		if adversary.valueOf(before) > adversary.valueOf(after) 'outOfOrder'
			ordered = false
		end 'outOfOrder'
	end 'walk'
	if ordered and adversary.calls <= ComparesPerItemBound * Items 'withinTheBound'
		print("sorted within the bound\n")
	end 'withinTheBound' else 'overTheBound'
		print("ordered={ordered} compares={adversary.calls} perItem={adversary.calls / Items}\n")
	end 'overTheBound'
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/array-sort/error.a-let-adversary-a-comparator-closure-writes-is-refused.maxon:65:84: function value for 'fn(Integer, Integer) returns Ordering' writes data it captured, but 'fn(Integer, Integer) returns Ordering' does not declare `mutates captures`
```

<!-- test: sort-duplicate-heavy-arrays-come-out-sorted -->
`sort()` on arrays of 100 to 400 elements drawn from 2 to 40 distinct values. The
stable quicksort that builds driftsort's runs keeps hitting a partition whose pivot
is the smallest value of its range, so nothing lands in the `< pivot` class; every
array must still come out ordered and hold the multiset it started with. The
values come from a fixed linear congruential generator, so every run sorts the
same 1806 arrays.
```maxon
typealias SortKey = int(0 to u32.max)

typealias Tally = int(0 to u64.max)

typealias Spread = int(1 to 1000)

typealias SortKeyArray = Array with SortKey

typealias SpreadArray = Array with Spread

let ShortestLength = 100

let LongestLength = 400

function nextSeed(seed Tally) returns Tally
	return try (seed * 1103515245 + 12345) mod 2147483648 otherwise panic("out of range")
end 'nextSeed'

function main() returns ExitCode
	var spreads = SpreadArray.create(0)
	for spread in [2, 3, 4, 8, 16, 40] 'spreads'
		spreads.push(spread)
	end 'spreads'
	var seed = 1 as Tally
	var bad = 0 as Tally
	for spread in spreads 'eachSpread'
		for n in ShortestLength to LongestLength 'eachLength'
			var values = SortKeyArray.create(0)
			var sum = 0 as Tally
			var squares = 0 as Tally
			for _ in 0 upto n 'fill'
				seed = nextSeed(seed)
				let v = ((seed shr 16) mod (spread as Tally))
				values.push(v as SortKey)
				sum = sum + v
				squares = squares + v * v
			end 'fill'
			values.sort()
			var previous = 0 as SortKey
			var ordered = values.count() == n
			for v in values 'walk'
				if v < previous 'outOfOrder'
					ordered = false
				end 'outOfOrder'
				previous = v
				sum = try sum - (v as Tally) otherwise panic("out of range")
				squares = try squares - (v as Tally) * (v as Tally) otherwise panic("out of range")
			end 'walk'
			if not ordered or sum != 0 or squares != 0 'broken'
				bad = try bad + 1 otherwise panic("out of range")
			end 'broken'
		end 'eachLength'
	end 'eachSpread'
	print("unsorted arrays: {bad}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
unsorted arrays: 0
```

<!-- test: every-sort-orders-few-distinct-keys-in-every-shape -->
Each of the four sorts on arrays of 0 to 400 elements over 1 to 8 distinct keys, in four shapes: random, ascending,
descending, and ascending with one element out of its place. The result is ordered and holds the elements it was given, each
once, and the stable sorts leave equal keys in arrival order.
```maxon
typealias SortKey = int(0 to 100)

typealias Tally = int(0 to u64.max)

typealias Length = int(0 to 1000)

typealias KeyCount = int(1 to 8)

typealias Flags = Array with bool

let DenseLengths = 70

let LongestLength = 400

let LengthStep = 47

enum Shape
	random
	ascending
	descending
	oneMisplaced
end 'Shape'

enum Sorter
	stable
	stableBy
	unstable
	unstableBy
end 'Sorter'

type Ticket implements Comparable
	export var key as SortKey
	export var arrival as Length

	static function create(key SortKey, arrival Length) returns Self
		return Self{key: key, arrival: arrival}
	end 'create'

	export function compare(other Self) returns Ordering
		return key.compare(other.key)
	end 'compare'
end 'Ticket'

typealias Tickets = Array with Ticket

function byKey(a Ticket, b Ticket) returns Ordering
	return a.key.compare(b.key)
end 'byKey'

function nextSeed(seed Tally) returns Tally
	return try (seed * 1103515245 + 12345) mod 2147483648 otherwise panic("a 31-bit generator")
end 'nextSeed'

function keyAt(shape Shape, i Length, n Length, keys KeyCount, draw Tally, misplaced Tally) returns SortKey
	let rising = (i as Tally) * (keys as Tally) / ((n as Tally) + 1)
	let key = match shape 'shape'
		random gives draw mod (keys as Tally)
		ascending gives rising
		descending gives try (keys as Tally) - 1 - rising otherwise panic("a rising key is below the count of keys")
		oneMisplaced gives draw mod (keys as Tally) if (i as Tally) == misplaced else rising
	end 'shape'
	return try key as SortKey otherwise panic("a key is below the count of keys")
end 'keyAt'

function sortWith(sorter Sorter, mutates entries Tickets)
	match sorter 'sorter'
		stable then entries.sort()
		stableBy then entries.sortBy(byKey)
		unstable then entries.sortUnstable()
		unstableBy then entries.sortUnstableBy(byKey)
	end 'sorter'
end 'sortWith'

function isStable(sorter Sorter) returns bool
	return sorter == Sorter.stable or sorter == Sorter.stableBy
end 'isStable'

function holds(entries Tickets, n Length, stable bool) returns bool
	if entries.count() != (n as Count) then return false
	var seen = Flags.create(0)
	for _ in 0 upto n 'clear'
		seen.push(false)
	end 'clear'
	var previousKey = 0 as SortKey
	var previousArrival = 0 as Length
	for (iter, entry) in entries.enumerated() 'walk'
		if entry.key < previousKey then return false
		if stable and iter > 0 and entry.key == previousKey and entry.arrival < previousArrival then return false
		if (try seen.get(entry.arrival as ElementIndex) otherwise true) then return false
		try seen.set(entry.arrival as ElementIndex, value: true) otherwise return false
		previousKey = entry.key
		previousArrival = entry.arrival
	end 'walk'
	return true
end 'holds'

function main() returns ExitCode
	var seed = 11 as Tally
	var checked = 0 as Tally
	var wrong = 0 as Tally
	var n = 0 as Length
	while n <= LongestLength 'eachLength'
		for keys in 1 to 8 'eachKeys'
			for shape in Shape.allCases 'eachShape'
				var given = Tickets.create(0)
				seed = nextSeed(seed)
				let misplaced = (seed shr 16) mod ((n as Tally) + 1)
				for i in 0 upto n 'fill'
					seed = nextSeed(seed)
					given.push(Ticket.create(keyAt(shape, i: i, n: n, keys: keys, draw: seed shr 16, misplaced: misplaced), arrival: i))
				end 'fill'
				for sorter in Sorter.allCases 'eachSorter'
					var entries = given.clone()
					sortWith(sorter, entries: entries)
					checked = try checked + 1 otherwise panic("a few thousand sorts")
					if not holds(entries, n: n, stable: isStable(sorter)) then wrong = try wrong + 1 otherwise panic("a few thousand sorts")
				end 'eachSorter'
			end 'eachShape'
		end 'eachKeys'
		n = n + (1 if n < DenseLengths else LengthStep)
	end 'eachLength'
	print("sorts checked: {checked}\n")
	print("wrong results: {wrong}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
sorts checked: 9984
wrong results: 0
```

<!-- test: sort-duplicate-heavy-arrays-keep-equal-keys-in-arrival-order -->
The same duplicate-heavy shapes as records sorted by key with `sortBy(cmp)`. Each
record carries its arrival position, so a stable sort leaves every run of equal
keys in ascending arrival order; the arrivals must also all survive the sort.
```maxon
typealias SortKey = int(0 to u32.max)

typealias Tally = int(0 to u64.max)

typealias Spread = int(1 to 1000)

typealias SpreadArray = Array with Spread

let ShortestLength = 100

let LongestLength = 400

type Ticket
	export var key as SortKey
	export var arrival as Tally

	static function create(key SortKey, arrival Tally) returns Self
		return Self{key: key, arrival: arrival}
	end 'create'
end 'Ticket'

typealias TicketArray = Array with Ticket

function byKey(a Ticket, b Ticket) returns Ordering
	return a.key.compare(b.key)
end 'byKey'

function nextSeed(seed Tally) returns Tally
	return try (seed * 1103515245 + 12345) mod 2147483648 otherwise panic("out of range")
end 'nextSeed'

function main() returns ExitCode
	var spreads = SpreadArray.create(0)
	for spread in [2, 3, 4, 8, 16, 40] 'spreads'
		spreads.push(spread)
	end 'spreads'
	var seed = 7 as Tally
	var unsorted = 0 as Tally
	var unstable = 0 as Tally
	for spread in spreads 'eachSpread'
		for n in ShortestLength to LongestLength 'eachLength'
			var entries = TicketArray.create(0)
			for arrival in 0 upto n 'fill'
				seed = nextSeed(seed)
				let key = ((seed shr 16) mod (spread as Tally))
				entries.push(Ticket.create(key as SortKey, arrival: arrival))
			end 'fill'
			entries.sortBy(byKey)
			var ordered = entries.count() == n
			var stable = true
			var arrivals = 0 as Tally
			var previousKey = 0 as SortKey
			var previousArrival = 0 as Tally
			for (iter, entry) in entries.enumerated() 'walk'
				if iter > 0 'hasPrevious'
					if entry.key < previousKey 'outOfOrder'
						ordered = false
					end 'outOfOrder' else if entry.key == previousKey and entry.arrival < previousArrival 'reordered'
						stable = false
					end 'reordered'
				end 'hasPrevious'
				previousKey = entry.key
				previousArrival = entry.arrival
				arrivals = try arrivals + entry.arrival otherwise panic("out of range")
			end 'walk'
			if arrivals != n * (n - 1) / 2 'lost'
				ordered = false
			end 'lost'
			if not ordered 'countUnsorted'
				unsorted = try unsorted + 1 otherwise panic("out of range")
			end 'countUnsorted' else if not stable 'countUnstable'
				unstable = try unstable + 1 otherwise panic("out of range")
			end 'countUnstable'
		end 'eachLength'
	end 'eachSpread'
	print("unsorted arrays: {unsorted}\n")
	print("unstable arrays: {unstable}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
unsorted arrays: 0
unstable arrays: 0
```

<!-- test: sort-small-arrays-keep-equal-keys-in-arrival-order -->
Stability on the short slices the stable sort handles without partitioning:
records of 2 to 64 elements over three keys, forty arrays of each length, every
one checked for order and for equal keys left in arrival order.
```maxon
typealias SortKey = int(0 to u32.max)

typealias Tally = int(0 to u64.max)

let LongestLength = 64

let ArraysPerLength = 40

let KeySpread = 3

type Ticket
	export var key as SortKey
	export var arrival as Tally

	static function create(key SortKey, arrival Tally) returns Self
		return Self{key: key, arrival: arrival}
	end 'create'
end 'Ticket'

typealias TicketArray = Array with Ticket

function byKey(a Ticket, b Ticket) returns Ordering
	return a.key.compare(b.key)
end 'byKey'

function nextSeed(seed Tally) returns Tally
	return try (seed * 1103515245 + 12345) mod 2147483648 otherwise panic("out of range")
end 'nextSeed'

function main() returns ExitCode
	var seed = 3 as Tally
	var unstable = 0 as Tally
	for n in 2 to LongestLength 'eachLength'
		for _ in 0 upto ArraysPerLength 'eachArray'
			var entries = TicketArray.create(0)
			for arrival in 0 upto n 'fill'
				seed = nextSeed(seed)
				entries.push(Ticket.create(((seed shr 16) mod KeySpread) as SortKey, arrival: arrival))
			end 'fill'
			entries.sortBy(byKey)
			var stable = entries.count() == n
			var previousKey = 0 as SortKey
			var previousArrival = 0 as Tally
			for (iter, entry) in entries.enumerated() 'walk'
				if iter > 0 'hasPrevious'
					if entry.key < previousKey 'outOfOrder'
						stable = false
					end 'outOfOrder' else if entry.key == previousKey and entry.arrival < previousArrival 'reordered'
						stable = false
					end 'reordered'
				end 'hasPrevious'
				previousKey = entry.key
				previousArrival = entry.arrival
			end 'walk'
			if not stable 'countUnstable'
				unstable = unstable + 1
			end 'countUnstable'
		end 'eachArray'
	end 'eachLength'
	print("unstable arrays: {unstable}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
unstable arrays: 0
```
