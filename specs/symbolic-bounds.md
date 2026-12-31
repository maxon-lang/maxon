---
feature: symbolic-bounds
status: experimental
keywords: [optimizer, codegen, bounds-check, range, symbolic, interval, loop, induction, array]
category: codegen
---
# An index the length already bounds

## Documentation

The walk of the optimizer that merges what is computed twice (`opt/cse.maxon`) knows, where a block is entered by only one side
of a branch, the branch's condition, and it proves an index below a length, as unsigned words, from what it knows: a
branch's comparison on the side that says so, and a block parameter that every edge into the block gives a value so proven
below one length defined above the block, as a counted loop's index is at its header (below the length at the guard and at
each iteration's test). A bounds check of a proven index against its length goes with its failure block. A branch on
`index <= length - n` (`n` a constant, no wrap), where the path also holds `length >= n`, proves the index below the length by
`n`, so `index + c` is below it for each `c` under `n`.

An inclusive counter starts at or below its limit and exits on equality. The step by one therefore
starts strictly below the limit, even when the limit is the largest unsigned word. If the limit is the
result of a successful subtraction of a positive constant from the length, the counter stays below
the length on every iteration, including the last.

For an unsigned counter `i` that starts at `start` and advances by one without wrapping,
`start <= i` holds on every iteration. When `i` is below the array length, `i - start` is also
below it. The proof requires the same initial value on every entry and checks the step on
every edge back to the loop header.

### The shape it exists for

The array length is one value that the loop reads once, and every access's bound is a compare against it. `for i in 0 upto a.count()`
bounds `i` by the length directly: the loop's own test is the only compare the element accesses need. A reverse loop such as
`while low < high` with `high = first − 1`, where `first` is itself an index into the array, relates both indices to the length
through the checks the program already makes of them.

### What keeps its check

- **An index that is not known non-negative.** `a.count() − 1` on an empty array is `−1`; the check
  must still fire, which the numeric interval decides: the cast to `ElementIndex` fails into the `otherwise`
  (`an-index-below-zero-keeps-its-check`).
- **A bound that is not the length, and a length that changes.** A compare against a parameter `n` says nothing about the
  length. A loop that pushes to the array it indexes reads the length afresh on every access, and a bound computed before it
  says nothing about the value each check compares against: its accesses keep their checks.
- **An offset that reaches the length.** `i + 1` inside `for i in 0 upto a.count()` is at most the length, which proves
  `j <= length` and NOT `j < length`: the check stays and fires at the last iteration.

⚠ A green case here proves nothing on its own — a check that is deleted was one the program never
failed. The evidence is the emitted code (`--emit-ir`) of the shape cases (no bound compare in the loop
body), and the CONTROLS, each a program whose index CAN exceed the length and whose fallback the
program reads back.

## Tests

<!-- test: a-loop-to-the-length-needs-no-bound-check -->
The commonest shape. `total`'s loop runs to `a.count()`, the length the bound checks compare against;
in the emitted code (`--emit-ir`) the loop body is the element load and the add, with no compare against the length.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function total(a WordArray) returns Word
	var t = 0 as Word
	for i in 0 upto a.count() 'sum'
		t = try t + (a.get(i)) otherwise panic("out of range")
	end 'sum'
	return t
end 'total'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 6 'seed'
		a.push(i * i)
	end 'seed'
	if total(a) != 55 'sum'
		return 1
	end 'sum'
	let empty = WordArray.create(0)
	if total(empty) != 0 'none'
		return 2
	end 'none'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-reverse-loop-bounded-through-its-first-element -->
The composed shape, as the fannkuch flip loop has it. `first` is read from the array, so nothing
numeric bounds it — until the outer loop's own test uses it as an index: past that access, `first` is below the length,
`high = first − 1` is below it too, and the inner `low < high` keeps `low` below `high`. In the emitted code
(`--emit-ir`) the outer loop checks `first` once, at the test, and the inner loop checks each of its two indices once per
iteration, the two loads and the two stores sharing those checks: two compares for the four accesses. The answer is exact,
and it is what this case pins.
once, at the test.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function flips(mutates p WordArray) returns Word
	var count = 1 as Word
	var first = try p.get(0) otherwise panic("flips: p is not empty")
	while (try p.get(try first as ElementIndex otherwise panic("out of range")) otherwise panic("flips: first is an element, so an index into p")) > 0 'flip'
		let at = try first as ElementIndex otherwise panic("out of range")
		let next = try p.get(at) otherwise panic("flips: first < p.count()")
		try p.set(at, value: first) otherwise panic("flips: first < p.count()")
		if first > 2 'reverseMiddle'
			var low = 1 as Word
			var high = first - 1
			while low < high 'swap'
				let atLow = try p.get(low as ElementIndex) otherwise panic("flips: low < high < first < p.count()")
				let atHigh = try p.get(high as ElementIndex) otherwise panic("flips: high < first < p.count()")
				try p.set(low as ElementIndex, value: atHigh) otherwise panic("flips: low is in range")
				try p.set(high as ElementIndex, value: atLow) otherwise panic("flips: high is in range")
				low = low + 1
				high = high - 1
			end 'swap'
		end 'reverseMiddle'
		first = next
		count = try count + 1 otherwise panic("out of range")
	end 'flip'
	return count
end 'flips'

function main() returns ExitCode
	var p = WordArray.create(0)
	p.push(4)
	p.push(1)
	p.push(2)
	p.push(3)
	p.push(5)
	p.push(0)
	if flips(p) != 2 'count'
		return 1
	end 'count'
	if (try p.get(1) otherwise -1) != 3 'one'
		return 2
	end 'one'
	if (try p.get(3) otherwise -1) != 1 'three'
		return 3
	end 'three'
	if (try p.get(4) otherwise -1) != 4 'four'
		return 4
	end 'four'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: one-index-checked-once-per-iteration -->
Inside the loop, the first access checks `i` against the length and every later
access on `i` is decided by that check: `double`'s emitted code (`--emit-ir`) holds one bound compare per iteration,
not three.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function double(mutates a WordArray, n Count) returns Word
	var t = 0 as Word
	for i in 0 upto n 'each'
		let v = try a.get(i) otherwise panic("double: i < n <= a.count()")
		try a.set(i, value: try v * 2 otherwise panic("out of range")) otherwise panic("double: i < n <= a.count()")
		t = try t + (try a.get(i) otherwise panic("double: i < n <= a.count()")) otherwise panic("out of range")
	end 'each'
	return t
end 'double'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 5 'seed'
		a.push(i + 1)
	end 'seed'
	if double(a, n: 5) != 30 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-bound-that-is-not-the-length-keeps-the-check -->
Control. `n` is a parameter, not the length, so `i < n` says nothing about `i < length`: the checks
stay, the four indices past the end take the fallback, and the sum says so.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function walk(a WordArray, n Count) returns Word
	var t = 0 as Word
	for i in 0 upto n 'each'
		t = try t + (try a.get(i) otherwise 99) otherwise panic("out of range")
	end 'each'
	return t
end 'walk'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 5 'seed'
		a.push(i)
	end 'seed'
	if walk(a, n: 9) != 406 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-inclusive-loop-to-the-length-fires-at-the-length -->
An inclusive loop through `a.count()` visits the length itself. The bounds check stays and
fires once, at `i == count`, before the loop exits.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function overrun(a WordArray) returns Word
	var t = 0 as Word
	for i in 0 to a.count() 'each'
		t = try t + (try a.get(i) otherwise 1000) otherwise panic("out of range")
	end 'each'
	return t
end 'overrun'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 4 'seed'
		a.push(i)
	end 'seed'
	if overrun(a) != 1006 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-index-below-zero-keeps-its-check -->
Control for non-negativity. `last` is `a.count()` read as a signed word, less one: it is `length − 1` exactly, and on an
empty array it is `−1`; the numeric interval does not prove it
non-negative, so the `ElementIndex` check stays — and a negative index fails into the `otherwise` of the `try` around the cast, where the fallback answers.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function lastOr(a WordArray, fallback Word) returns Word
	let last = (a.count() as Word) - 1
	let index = try last as ElementIndex otherwise return fallback
	return try a.get(index) otherwise fallback
end 'lastOr'

function main() returns ExitCode
	let empty = WordArray.create(0)
	if lastOr(empty, fallback: 7) != 7 'emptyFallsBack'
		return 1
	end 'emptyFallsBack'
	var a = WordArray.create(0)
	a.push(3)
	a.push(8)
	if lastOr(a, fallback: 7) != 8 'lastElement'
		return 2
	end 'lastElement'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-growing-array-keeps-its-checks -->
Control for two loads of one length. The loop pushes, so every access reads
the length afresh; the bound computed before the loop is a different value from the one each check
compares against, and the checks stay. Every read is in bounds and the answer is exact.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function growAndSum(mutates a WordArray) returns Word
	var t = 0 as Word
	for i in 0 upto a.count() 'each'
		a.push(i as Word)
		t = try t + (a.get(i)) otherwise panic("out of range")
	end 'each'
	return t
end 'growAndSum'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 4 'seed'
		a.push(i + 10)
	end 'seed'
	if growAndSum(a) != 46 'sum'
		return 1
	end 'sum'
	if a.count() != 8 'count'
		return 2
	end 'count'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: an-index-one-past-the-length-fires -->
Control for the offset's strictness. `j = i + 1` inside `for i in 0 upto a.count()` is at most
the length and non-negative, which proves `j <= length` and NOT `j < length`: the check stays, and
the last iteration's read of slot `count` takes the fallback. Were the check deleted, the read would return the zeroed slot
past the end: 90 where 1090 is
right.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function nextSum(a WordArray) returns Word
	var t = 0 as Word
	for i in 0 upto a.count() 'each'
		let j = i + 1
		t = try t + (try a.get(j) otherwise 1000) otherwise panic("out of range")
	end 'each'
	return t
end 'nextSum'

function main() returns ExitCode
	var a = WordArray.create(0)
	a.push(10)
	a.push(20)
	a.push(30)
	a.push(40)
	if nextSum(a) != 1090 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```exitcode
0
```
