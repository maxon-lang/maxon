---
feature: value-range-analysis
status: experimental
keywords: [optimizer, codegen, range-check, bounds-check, interval, branch, loop, induction, control-flow]
category: codegen
---
# A check the values could never fail

## Documentation

A check on a value that could never fail it is not paid. Lowering emits a check only for what the check stage did not
prove: `guard v NonNegative 0 else bN` and `guard v SignedAtMost K` for a cast into a range, `bounds index, length else bN`
for an element access, and an arithmetic operation with an `else bN` for a sum, a difference or a product that may leave
its type (the check stage refuses one it cannot prove, `E3057`, unless the program says what happens with `try`). The
optimizer then drops a check that a dominating check or branch has already decided: one `guard v NonNegative` serves every
later use of `v` below it.

### The shape it exists for

An element access on an `ElementIndex = int(0 to u64.max)` needs its index non-negative. On a counted loop's index
that test is dead — the counter counts in a type that is non-negative and only ever grows below the loop bound — and so is
every later check of a value one check has already proven non-negative. Every checked read and write in every loop
would otherwise pay it: a compare, a branch, and the register pressure that spills a loaded element.

### The loop counter, worked

`for i in 0 upto n` counts in `Count`, so `a.get(i)` makes no non-negative check at all: the access is `bounds i, length`
and nothing else. A `Word` index that a `while` loop keeps, such as `low` in `while low < high`, is cast to `ElementIndex`
at each use; where the loop's own test and the value's start prove the cast, no `guard v NonNegative` is left.

### What keeps its check

- **A counter that can walk below zero.** The cast of a loop-carried value that the loop's own test lets reach `-1`
  keeps its check, and fails into its `otherwise` when it gets there.
- **An increment that may pass `i64.max`.** A sum whose corner is outside the range is refused where it is written,
  however it was refined below a branch.
- **A value refined on one edge and used on the other.** What a branch says holds only below the edge that says it.
- **A two-sided alias whose upper bound a runtime limit can exceed.** The counter proves the lower check and nothing
  proves the upper.

⚠ A green case here proves nothing on its own — a check that is deleted was one the program never
failed. The evidence is the emitted code (`--emit-ir`) of the shape cases (no `guard` where a
check was proven), and the CONTROLS, each a program that must still refuse because its value is NOT proven:
a counter walked below zero, an increment that may pass `i64.max`, a value refined on one edge and
used on the other, a two-sided alias whose upper bound a runtime limit can exceed.

## Tests

<!-- test: a-counted-loop-index-reads-with-no-range-check -->
The shape the check was opened for. `total`'s loop reads `a.get(i)` for a counter from 0: the emitted code
(`--emit-ir`) holds no `guard` in `total`, and
the bound check is the only test the access makes.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function total(a WordArray, n Count) returns Word
	var t = 0 as Word
	for i in 0 upto n 'sum'
		t = try t + (try a.get(i) otherwise panic("total: i < n = a.count()")) otherwise panic("out of range")
	end 'sum'
	return t
end 'total'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 6 'seed'
		a.push(i * i)
	end 'seed'
	if total(a, n: a.count()) != 55 'sum'
		return 1
	end 'sum'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-value-checked-once-is-known-non-negative-after -->
`i` is a plain `Word`, so its first access must check it. The second and third accesses sit below
the first check, where `i ≥ 0` is known: `bump`'s emitted code (`--emit-ir`) holds exactly one
`guard %i NonNegative`.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function bump(mutates a WordArray, i Word) returns Word
	let at = try i as ElementIndex otherwise panic("bump: i is in range")
	let before = try a.get(at) otherwise panic("bump: i is in range")
	try a.set(at, value: try before + 1 otherwise panic("out of range")) otherwise panic("bump: i is in range")
	return try a.get(at) otherwise panic("bump: i is in range")
end 'bump'

function main() returns ExitCode
	var a = WordArray.create(0)
	a.push(5)
	if bump(a, i: 0) != 6 'first'
		return 1
	end 'first'
	if bump(a, i: 0) != 7 'second'
		return 2
	end 'second'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-reverse-loop-proves-both-bounds -->
The relational shape: `low` starts at 1 and grows, `high` starts at a value only known at run time
and shrinks, and the loop runs while `low < high`. Below that test `high ≥ low + 1 ≥ 2`, so all
four accesses need no range check: `reverseMiddle`'s emitted code (`--emit-ir`) holds no `guard` and two `bounds`.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function reverseMiddle(mutates a WordArray, first Word)
	var low = 1 as Word
	var high = try first - 1 otherwise panic("out of range")
	while low < high 'swap'
		let atLow = try a.get(low as ElementIndex) otherwise panic("reverseMiddle: low < high < first <= a.count()")
		let atHigh = try a.get(high as ElementIndex) otherwise panic("reverseMiddle: high < first <= a.count()")
		try a.set(low as ElementIndex, value: atHigh) otherwise panic("reverseMiddle: low is in range")
		try a.set(high as ElementIndex, value: atLow) otherwise panic("reverseMiddle: high is in range")
		low = low + 1
		high = high - 1
	end 'swap'
end 'reverseMiddle'

function main() returns ExitCode
	var a = WordArray.create(0)
	for i in 0 upto 8 'seed'
		a.push(i)
	end 'seed'
	let first = try a.get(7) otherwise panic("main: a holds 8 elements")
	reverseMiddle(a, first: first)
	if (try a.get(1) otherwise -1) != 6 'one'
		return 1
	end 'one'
	if (try a.get(6) otherwise -1) != 1 'six'
		return 2
	end 'six'
	if (try a.get(3) otherwise -1) != 4 'three'
		return 3
	end 'three'
	if (try a.get(0) otherwise -1) != 0 'zeroUntouched'
		return 4
	end 'zeroUntouched'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-counter-compared-to-zero-in-its-loop-counts-every-iteration -->
The general form, without an array: a user's own `i >= 0` inside a counted loop is true on every iteration, so
`countNonNegative(5)` counts 5 and an empty loop counts 0. The compare itself stays: `countNonNegative`'s emitted code
(`--emit-ir`) keeps its `cmp.ge i, 0`, which the loop adds to the count, so this case pins the count and not the compare's removal.
```maxon
typealias Word = int(i64.min to i64.max)

function countNonNegative(n Word) returns Word
	var c = 0 as Word
	for i in 0 upto n 'each'
		if i >= 0 'yes'
			c = c + 1
		end 'yes'
	end 'each'
	return c
end 'countNonNegative'

function main() returns ExitCode
	if countNonNegative(5) != 5 'five'
		return 1
	end 'five'
	if countNonNegative(0) != 0 'none'
		return 2
	end 'none'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-counter-walked-below-zero-still-fails-its-cast -->
Control. `i` is a loop-carried value that the loop's own test bounds to `[-1, 2]`, so its check is
undecided and stays; the fourth iteration reaches the cast with `-1` and the cast fails into its `otherwise`.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function main() returns ExitCode
	var a = WordArray.create(0)
	a.push(1)
	a.push(2)
	a.push(3)
	var i = 2 as Word
	var t = 0 as Word
	while i > -2 'walk'
		let index = try i as ElementIndex otherwise 'refused'
			print("refused at {i} after {t}\n")
			return 2
		end 'refused'
		t = try t + (try a.get(index) otherwise 0) otherwise panic("out of range")
		i = i - 1
	end 'walk'
	return 0
end 'main'
```
```exitcode
2
```
```stdout
refused at -1 after 6
```

<!-- test: a-refinement-stays-on-its-own-edge -->
Control for refinement scope. `v` is non-negative only below the true edge of `v >= 0`; the cast
sits below the FALSE edge, where `v ≤ -1` is what is known, and it fails. A refinement that
leaked past its edge would delete the check and the program would go on to read the element.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function main() returns ExitCode
	var a = WordArray.create(0)
	a.push(-1)
	a.push(7)
	let v = a.get(0)
	if v >= 0 'nonNegative'
		return 2
	end 'nonNegative'
	let index = try v as ElementIndex otherwise 'refused'
		print("refused\n")
		return 0
	end 'refused'
	// The cast was supposed to fail.
	return 3 if index == 0 else 4
end 'main'
```
```exitcode
0
```
```stdout
refused
```

<!-- test: a-two-sided-alias-keeps-its-upper-check-under-a-runtime-bound -->
Control for the upper bound. `Small = int(0 to 100)` is two-sided; the counter proves the cast's lower
check and nothing proves the upper one under a bound only known at run time. With `n = 150` the cast
at `i = 101` fails, so the loop stops there.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Small = int(0 to 100)

typealias WordArray = Array with Word

function weigh(x Small) returns Word
	return x * 2
end 'weigh'

function main() returns ExitCode
	var a = WordArray.create(0)
	a.push(150)
	let n = a.get(0)
	var t = 0 as Word
	for i in 0 upto n 'each'
		let small = try i as Small otherwise 'refused'
			print("refused at {i} after {t}\n")
			return 0
		end 'refused'
		t = try t + weigh(small) otherwise panic("out of range")
	end 'each'
	return 3 if t == 0 else 4
end 'main'
```
```exitcode
0
```
```stdout
refused at 101 after 10100
```

<!-- test: the-value-of-a-try-that-panics-is-what-the-try-gives -->
No path leaves a handler that panics, so the value after it lies in the range of the operation that was tried.
```maxon
typealias Shift = int(0 to 100)

function below(bits Shift) returns Count
	let size = try 1 as Count shl bits otherwise panic("too far")
	return size - 1
end 'below'

function share(bits Shift) returns Count
	let size = try 1 as Count shl bits otherwise panic("too far")
	return 100 / size
end 'share'

function main() returns ExitCode
	print("{below(4)} {below(0)} {share(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
15 0 12
```

<!-- test: error.a-try-around-what-the-value-of-a-try-that-panics-rules-out -->
```maxon
typealias Shift = int(0 to 100)

function below(bits Shift) returns Count
	let size = try 1 as Count shl bits otherwise panic("too far")
	return try size - 1 otherwise 0
end 'below'

function main() returns ExitCode
	print("{below(4)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: specs/value-range-analysis/error.a-try-around-what-the-value-of-a-try-that-panics-rules-out.maxon:6:9: 'size - 1' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.a-precondition-names-a-constant-that-is-no-integer -->
A constant in a `requires` line, a side of it or what moves one, is an integer or of an enum whose cases are integers, whichever
module and type declares it, in a function, a method and a requirement.
```maxon
// --- file: lib/lib.maxon
export let word = "abc"

// --- file: main.maxon
typealias Word = int(i64.min to i64.max)

let text = "abc"

let flag = true

let ratio = 98.5

let pair = (1, 2)

enum Name
	one = "one"
	two = "two"
end 'Name'

enum Weight
	light = 1.5
	heavy = 2.5
end 'Weight'

let named = Name.one

let weight = Weight.light

type Config
	static let path = "abc"

	static function of(i Word) returns Word
		requires i <= Config.path

		return i
	end 'of'
end 'Config'

interface Indexed
	function at(i Word) returns Word
		requires i <= text
end 'Indexed'

type Ones implements Indexed
	var scale as Word

	static function create() returns Self
		return Self{scale: 1}
	end 'create'

	function at(i Word) returns Word
		return i * 0 + scale
	end 'at'
end 'Ones'

function string(i Word) returns Word
	requires i >= 0 and i <= text

	return i
end 'string'

function bool(i Word) returns Word
	requires i >= flag

	return i
end 'bool'

function float(i Word) returns Word
	requires i <= ratio

	return i
end 'float'

function tuple(i Word) returns Word
	requires i <= pair

	return i
end 'tuple'

function stringEnum(i Word) returns Word
	requires i <= named

	return i
end 'stringEnum'

function floatEnum(i Word) returns Word
	requires i <= weight

	return i
end 'floatEnum'

function moved(i Word) returns Word
	requires i + text <= 5

	return i
end 'moved'

function imported(i Word) returns Word
	requires i <= lib.word

	return i
end 'imported'

function main() returns ExitCode
	print("{string(0)} {bool(0)} {float(0)} {tuple(0)} {stringEnum(0)} {floatEnum(0)} {moved(0)} {imported(0)}\n")
	print("{Config.of(0)} {Ones.create().at(0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:34:14: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= Config.path' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:42:14: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= text' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:58:24: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= text' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:64:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= flag' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:70:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= ratio' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:76:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= pair' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:82:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= named' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:88:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= weight' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:94:20: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i + text <= 5' says something else; state it in that form, or test it with 'if' in the body
error E3975: specs/value-range-analysis/error.a-precondition-names-a-constant-that-is-no-integer.maxon:100:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= lib.word' says something else; state it in that form, or test it with 'if' in the body
```

### Programs of the adversarial reviews

<!-- test: error.panic-all-then-code -->
A program of the review of constant fits, `review-char2/c/panic-all-then-code.maxon`, is refused: Unsupported: a match EXPRESSION whose every arm diverges.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(n Word, xs Words) returns Word
	let x = match n 'n'
		0 panic("zero")
		default panic("one")
	end 'n'
	return xs.get(99)
end 'f'

function main() returns ExitCode
	print("{f(50, xs: [1 as Word])}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/value-range-analysis/error.panic-all-then-code.maxon:44:10: Unsupported: a match EXPRESSION whose every arm diverges — each arm ends in `panic(…)` or `throws`, so no arm reaches the merge and there is no value to give the binding or expression around it. Write it as a match STATEMENT (`then panic(…)` arms need no value), or give at least one arm a `gives`
```

<!-- test: panic-arms-all -->
A program of the review of constant fits, `review-char2/c/panic-arms-all.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function f(n Word) returns Index
	match n 'n'
		0 panic("zero")
		default panic("one")
	end 'n'
end 'f'

function main() returns ExitCode
	print("{f(50)}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at <fragment>:19: one
```

<!-- test: error.panic-arms-dead -->
A program of the review of constant fits, `review-char2/c/panic-arms-dead.maxon`, is refused: the result of '+' may not fit Index (0 to 3).
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(n Word) returns Index
	let x = match n 'n'
		0 gives 1
		1 panic("one")
		default gives n
	end 'n'
	return x + 2
end 'f'

function main() returns ExitCode
	print("{f(50)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/value-range-analysis/error.panic-arms-dead.maxon:49:11: the result of '+' may not fit Index (0 to 3); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.panic-span-nested -->
A program of the review of constant fits, `review-char2/c/panic-span-nested.maxon`, is refused: 'x - 2' cannot fail here, so this 'try' handles a failure that never happens.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(a Word) returns Word
	let x = try (try a + 1 otherwise panic("a")) + 1 otherwise panic("b")
	let y = try x + 1 otherwise 5
	let z = try x - 2 otherwise 6
	return y xor z
end 'f'

function main() returns ExitCode
	print("{f(i64.max - 2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: specs/value-range-analysis/error.panic-span-nested.maxon:46:10: 'x - 2' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.panic-span -->
A program of the review of constant fits, `review-char2/c/panic-span.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(a Word, b Word) returns Index
	let x = try a - b otherwise panic("far")
	if x < 0 then return 0
	let y = try x as Index otherwise panic("big")
	return 3 - y
end 'f'

function g(a Word) returns Word
	let q = try 100 / a otherwise panic("zero")
	return 5 / q
end 'g'

function main() returns ExitCode
	print("{f(3, b: 1)} {g(101)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/value-range-analysis/error.panic-span.maxon:52:11: the divisor of '/' may be 0; handle the failure with 'try', or guard it with 'if q != 0'
```

<!-- test: panic-try-needed -->
A program of the review of constant fits, `review-char2/c/panic-try-needed.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

typealias Shift = int(0 to 100)

function f(b Shift, c Shift) returns Count
	let size = try 1 as Count shl b otherwise panic("far")
	let more = try size + 1 otherwise panic("far")
	let less = try more - c otherwise 7
	return less
end 'f'

function main() returns ExitCode
	print("{f(3, c: 3)} {f(3, c: 50)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 7
```

<!-- test: error.pop-empty -->
A program of the review of constant fits, `review-char2/c/pop-empty.maxon`, is refused: 'xs.pop()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.pop() otherwise …'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var xs = Words.create(0)
	print("{xs.pop()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/value-range-analysis/error.pop-empty.maxon:45:16: 'xs.pop()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.pop() otherwise …'
```

<!-- test: error.pop-loop -->
A program of the review of constant fits, `review-char2/c/pop-loop.maxon`, is refused: 'xs.pop()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.pop() otherwise …'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var xs = [1 as Word, 2, 3, 4]
	if xs.count() > 0 'in'
		for i in 0 to 9 'l'
			print("{i} {xs.pop()}\n")
		end 'l'
	end 'in'
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/value-range-analysis/error.pop-loop.maxon:47:22: 'xs.pop()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.pop() otherwise …'
```

<!-- test: error.pop-right -->
A program of the review of constant fits, `review-char2/c/pop-right.maxon`, is refused: Type 'FixedArray' has no method named 'first'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(mutates xs Words) returns Word
	if xs.isEmpty() then return 0
	let b = xs.first() xor xs.last()
	let a = xs.pop()
	if xs.count() > 2 'two'
		_ = xs.pop()
		_ = xs.pop()
		return xs.last()
	end 'two'
	return a xor b
end 'f'

function main() returns ExitCode
	var xs = [1 as Word, 2, 3, 4]
	print("{f(xs)} {four().first()} {four().last()}\n")
	while not xs.isEmpty() 'l'
		print("{xs.pop()}\n")
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E4006: specs/value-range-analysis/error.pop-right.maxon:57:25: Type 'FixedArray' has no method named 'first'
```

<!-- test: pop-try-needed -->
A program of the review of constant fits, `review-char2/c/pop-try-needed.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function main() returns ExitCode
	var xs = [1 as Word]
	let a = try xs.pop() otherwise panic("a")
	let b = try xs.pop() otherwise 9
	let c = try xs.last() otherwise 8
	print("{a} {b} {c}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 9 8
```

<!-- test: error.pop-twice -->
A program of the review of constant fits, `review-char2/c/pop-twice.maxon`, is refused: the result of '+' may be above the maximum of Word, 9223372036854775807.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(mutates xs Words) returns Word
	if xs.count() < 1 then return 0
	let a = xs.pop()
	return a + xs.last()
end 'f'

function main() returns ExitCode
	var xs = [1 as Word]
	print("{f(xs)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/value-range-analysis/error.pop-twice.maxon:46:11: the result of '+' may be above the maximum of Word, 9223372036854775807; handle the failure with 'try', or check the operands first with an 'if' that rules it out
error E3057: specs/value-range-analysis/error.pop-twice.maxon:46:20: 'xs.last()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.last() otherwise …'
```

<!-- test: error.pop-view -->
A program of the review of constant fits, `review-char2/c/pop-view.maxon`, is refused: '(Array with Element).slice' has no parameter named 'to'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(xs Words) returns Word
	let v = xs.slice(1, to: 1)
	return v.first()
end 'f'

function main() returns ExitCode
	print("{f([1 as Word, 2])}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3037: specs/value-range-analysis/error.pop-view.maxon:44:22: '(Array with Element).slice' has no parameter named 'to'
```

<!-- test: error.inv-enum -->
A program of the review of constant fits, `review-char2/d/inv-enum.maxon`, is refused: the loop invariant 'v <= 3' is not known at the end of the body: keep it true on every path through the body, or leave it out of 'requires'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var v = wideOf(0)
	var n = 0 as Count
	if v > 3 then return 1
	while n < 2 requires v <= 3 'l'
		print("{four().get((v * 1) as ElementIndex)}\n")
		v = Wide.big
		n = n + 1
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3945: specs/value-range-analysis/error.inv-enum.maxon:47:25: the loop invariant 'v <= 3' is not known at the end of the body: keep it true on every path through the body, or leave it out of 'requires'
```

<!-- test: error.inv-false -->
A program of the review of constant fits, `review-char2/d/inv-false.maxon`, is refused: the loop invariant 'i <= 'b'' is not known at the end of the body: keep it true on every path through the body, or leave it out of 'requires'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var i = 97 as Word
	while i < 200 requires i <= 'b' 'l'
		i = i + 1
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3945: specs/value-range-analysis/error.inv-false.maxon:45:27: the loop invariant 'i <= 'b'' is not known at the end of the body: keep it true on every path through the body, or leave it out of 'requires'
```

<!-- test: inv-forms -->
A program of the review of constant fits, `review-char2/d/inv-forms.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function four() returns Four
	return Four.create(value: 7)
end 'four'

function main() returns ExitCode
	var i = 97 as Word
	while i < 'a' + 4 requires 'a' <= i and i <= 'e' 'l'
		print("{four().get((i - 'a') as ElementIndex)}")
		i = i + 1
	end 'l'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7777
```

<!-- test: error.inv-left-char -->
A program of the review of constant fits, `review-char2/d/inv-left-char.maxon`, is refused: a loop invariant compares integer places, counts and constants, each side one of them moved by a constant or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''b' - 1 <= i and 'a' < 'b'' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function main() returns ExitCode
	var i = 97 as Word
	while i < 100 requires 'b' - 1 <= i and 'a' < 'b' 'l'
		i = i + 1
	end 'l'
	return 0
end 'main'
```
```maxoncstderr
error E3945: specs/value-range-analysis/error.inv-left-char.maxon:45:38: a loop invariant compares integer places, counts and constants, each side one of them moved by a constant or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''b' - 1 <= i and 'a' < 'b'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-char-const-plus -->
A program of the review of constant fits, `review-char2/d/req-char-const-plus.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= C + 1' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

let C = 'a'

function f(i Word) returns Word
	requires i >= C + 1
	requires i < 'z' + C

	return i
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-char-const-plus.maxon:46:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= C + 1' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-char-const -->
A program of the review of constant fits, `review-char2/d/req-char-const.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= C' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

let C = 'a'

function f(i Word) returns Word
	requires i >= C

	return i
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-char-const.maxon:46:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= C' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-char-param -->
A program of the review of constant fits, `review-char2/d/req-char-param.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'c == 'a'' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(c Character) returns Word
	requires c == 'a'

	return 1
end 'f'

function main() returns ExitCode
	print("{f('a')}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-char-param.maxon:44:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'c == 'a'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: req-compound -->
A program of the review of constant fits, `review-char2/d/req-compound.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function f(i Word, j Word) returns Index
	requires 'a' <= i and i < 'a' + 4 and 'a' + i >= j - 'b' and i - 'a' >= 0
	requires i == j

	return i - 'a'
end 'f'

function main() returns ExitCode
	print("{f(100, j: 100)} {f('b' + 0, j: 98)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 1
```

<!-- test: error.req-count -->
A program of the review of constant fits, `review-char2/d/req-count.maxon`, is refused: this call of 'f' does not prove 'xs.count() >= 'b'' of its precondition 'requires xs.count() >= 'b'', where 'xs' is '[1 as Word]': the range analysis does not know it here.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(xs Words) returns Word
	requires xs.count() >= 'b'

	return xs.get('a' + 0)
end 'f'

function main() returns ExitCode
	print("{f([1 as Word])}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3976: specs/value-range-analysis/error.req-count.maxon:50:11: this call of 'f' does not prove 'xs.count() >= 'b'' of its precondition 'requires xs.count() >= 'b'', where 'xs' is '[1 as Word]': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: req-enum-arg-right -->
A program of the review of constant fits, `review-char2/d/req-enum-arg-right.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Small
	two = 2
	three = 3
end 'Small'

function f(i Word) returns Index
	requires i >= 0 and i < 4

	return i
end 'f'

function g(w Wide, s Small) returns Index
	if w < 4 then return f(w)
	return f(s)
end 'g'

function main() returns ExitCode
	print("{g(Wide.zero, s: Small.three)} {g(Wide.big, s: Small.three)} {f(Small.two)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0 3 2
```

<!-- test: error.req-enum-arg -->
A program of the review of constant fits, `review-char2/d/req-enum-arg.maxon`, is refused: this call of 'f' does not prove 'i < 4' of its precondition 'requires i >= 0 and i < 4', where 'i' is 'Wide.big': the range analysis does not know it here.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(i Word) returns Index
	requires i >= 0 and i < 4

	return i
end 'f'

function main() returns ExitCode
	print("{f(Small.two)} {f(Wide.big)} {f(wideOf(1))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3976: specs/value-range-analysis/error.req-enum-arg.maxon:50:26: this call of 'f' does not prove 'i < 4' of its precondition 'requires i >= 0 and i < 4', where 'i' is 'Wide.big': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/value-range-analysis/error.req-enum-arg.maxon:50:40: this call of 'f' does not prove 'i >= 0' of its precondition 'requires i >= 0 and i < 4', where 'i' is 'wideOf(1)': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.req-enum-param -->
A program of the review of constant fits, `review-char2/d/req-enum-param.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'v < 4' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(v Wide) returns Index
	requires v < 4

	return v * 1
end 'f'

function main() returns ExitCode
	print("{f(Wide.big)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-enum-param.maxon:44:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'v < 4' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-literals-diff -->
A program of the review of constant fits, `review-char2/d/req-literals-diff.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= 'b' - 'a'' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(i Word) returns Index
	requires i >= 'b' - 'a' and i <= 3

	return i
end 'f'

function main() returns ExitCode
	print("{f(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-literals-diff.maxon:44:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= 'b' - 'a'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-minus-left -->
A program of the review of constant fits, `review-char2/d/req-minus-left.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' - i >= 0' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(i Word) returns Word
	requires 'a' - i >= 0

	return i
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-minus-left.maxon:44:19: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' - i >= 0' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-negated -->
A program of the review of constant fits, `review-char2/d/req-negated.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= -'a'' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(i Word) returns Word
	requires i >= -'a'

	return i
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-negated.maxon:44:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= -'a'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-not-equal -->
A program of the review of constant fits, `review-char2/d/req-not-equal.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i != 'a'' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(i Word) returns Word
	requires i != 'a'

	return i
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-not-equal.maxon:44:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i != 'a'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-string-const -->
A program of the review of constant fits, `review-char2/d/req-string-const.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= C' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

let C = "abc"

function f(i Word) returns Index
	requires i >= 0 and i <= C

	return i
end 'f'

function main() returns ExitCode
	print("{f(0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-string-const.maxon:46:24: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i <= C' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-two-literals -->
A program of the review of constant fits, `review-char2/d/req-two-literals.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' < 'b'' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(i Word) returns Word
	requires 'a' < 'b'
	requires i >= 0

	return i
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-two-literals.maxon:44:15: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' < 'b'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-bool-const -->
A program of the review of constant fits, `review-char2/f/req-bool-const.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= FLAG' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

let FLAG = true

let RATIO = 98.5

function f(i Word) returns Index
	requires i >= FLAG
	requires i <= RATIO

	return i
end 'f'

function main() returns ExitCode
	print("{f(0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-bool-const.maxon:48:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'i >= FLAG' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.req-enum-const-static -->
A program of the review of constant fits, `review-char2/f/req-enum-const-static.maxon`, is refused: exported function 'Cfg.f' names unexported typealias 'Word' in the type of parameter 'i'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

type Cfg
	export static let top = Small.three

	export static function f(i Word) returns Index
		requires i >= 0 and i <= Cfg.top

		return i
	end 'f'
end 'Cfg'

function main() returns ExitCode
	print("{Cfg.f(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3167: specs/value-range-analysis/error.req-enum-const-static.maxon:46:25: exported function 'Cfg.f' names unexported typealias 'Word' in the type of parameter 'i'
```

<!-- test: error.req-moved-enum-const -->
A program of the review of constant fits, `review-char2/f/req-moved-enum-const.maxon`, is refused: throwing function requires try: 'get'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

let K = Wide.big

function f(n Count, t Four) returns Count
	requires n + K < 4

	return t.get(n as ElementIndex)
end 'f'

function main() returns ExitCode
	print("{f(3, t: four())}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/value-range-analysis/error.req-moved-enum-const.maxon:48:14: throwing function requires try: 'get' — its index is not proven inside the fixed array's 4 elements; wrap it as `try … otherwise …`, or give the index a ranged type within `int(0 to 3)`
error E3976: specs/value-range-analysis/error.req-moved-enum-const.maxon:52:11: this call of 'f' does not prove 'n + K < 4' of its precondition 'requires n + K < 4', where 'n' is '3': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.req-negative-char -->
A program of the review of constant fits, `review-char2/f/req-negative-char.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' - 'b' <= i' says something else.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(i Word) returns Word
	requires i >= 'a' - 98
	requires 'a' - 'b' <= i

	return i
end 'f'

function main() returns ExitCode
	print("{f(-1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.req-negative-char.maxon:45:21: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' - 'b' <= i' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: panic-in-handler-block -->
A program of the review of constant fits, `review-char2/g/panic-in-handler-block.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function f(n Word) returns Index
	var k = 0 as Index
	let x = try n as Index otherwise 'h'
		k = 3
		if n > 50 then panic("big")
		return k
	end 'h'
	return 3 - x
end 'f'

function main() returns ExitCode
	print("{f(1)} {f(9)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 3
```

<!-- test: error.pop-guard-then-pop -->
A program of the review of constant fits, `review-char2/g/pop-guard-then-pop.maxon`, is refused: 'xs.first()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.first() otherwise …'.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

function f(mutates xs Words) returns Word
	if xs.count() == 1 'one'
		_ = xs.pop()
		return xs.first()
	end 'one'
	return 0
end 'f'

function main() returns ExitCode
	var xs = [1 as Word]
	print("{f(xs)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/value-range-analysis/error.pop-guard-then-pop.maxon:46:18: 'xs.first()' needs xs.count() > 0, which is not known here: guard it with 'if xs.count() > 0', or check it with 'try xs.first() otherwise …'
```

<!-- test: pop-right -->
A program of the review of constant fits, `review-char2/g/pop-right.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

function f(mutates xs Words) returns Word
	if xs.isEmpty() then return 0
	let b = xs.first() xor xs.last()
	let a = xs.pop()
	if xs.count() > 2 'two'
		_ = xs.pop()
		_ = xs.pop()
		return xs.last()
	end 'two'
	return a xor b
end 'f'

function main() returns ExitCode
	var xs = [1 as Word, 2, 3, 4]
	print("{f(xs)}\n")
	while not xs.isEmpty() 'l'
		print("{xs.pop()}\n")
	end 'l'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
1
```

<!-- test: error.throw-arm-span -->
A program of the review of constant fits, `review-char2/g/throw-arm-span.maxon`, is refused: the divisor of '/' may be 0.
```maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Full = int(0 to u64.max)

typealias Byt = int(0 to 255)

typealias Four = FixedArray with 4 Count

typealias Words = Array with Word

typealias MakeIndex = function() returns Index

enum Wide
	zero = 0
	big = 98
end 'Wide'

enum Low
	minus = -1
	zero = 0
end 'Low'

enum Small
	two = 2
	three = 3
end 'Small'

function four() returns Four
	return Four.create(value: 7)
end 'four'

function idx(v Index) returns Index
	return v
end 'idx'

function wideOf(n Word) returns Wide
	return Wide.big if n > 0 else Wide.zero
end 'wideOf'

enum Bad implements Error
	bad
end 'Bad'

function f(n Word) returns Word throws Bad
	let x = try n + 1 otherwise throw Bad.bad
	return x - 1
end 'f'

function g(n Word) returns Word
	let x = try n + 1 otherwise return 5
	return 100 / (try x * 1 otherwise panic("x"))
end 'g'

function main() returns ExitCode
	print("{try f(1) otherwise 0} {g(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/value-range-analysis/error.throw-arm-span.maxon:54:13: the divisor of '/' may be 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.r2 -->
A program of the review of constant fits, `review-num/r2.maxon`, is refused: this call of 'aboveTop' does not prove 'n > Top' of its precondition 'requires n > Top', where 'n' is '18446744073709551000': the range analysis does not know it here.
```maxon
typealias Full = int(0 to u64.max)

typealias Word = int(i64.min to i64.max)

typealias Index = int(0 to 3)

enum Wide
	low = 1
	big = 98
end 'Wide'

let K = Wide.big

let Top = 18446744073709551000

function belowK(n Word) returns Word
	requires n < K
	return n
end 'belowK'

function aboveTop(n Full) returns Full
	requires n > Top
	return n
end 'aboveTop'

function main() returns ExitCode
	print("{aboveTop(18446744073709551000)} {aboveTop(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3976: specs/value-range-analysis/error.r2.maxon:28:18: this call of 'aboveTop' does not prove 'n > Top' of its precondition 'requires n > Top', where 'n' is '18446744073709551000': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
error E3976: specs/value-range-analysis/error.r2.maxon:28:51: this call of 'aboveTop' does not prove 'n > Top' of its precondition 'requires n > Top', where 'n' is '5': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.r3 -->
A program of the review of constant fits, `review-num/r3.maxon`, is refused: Value 98 is outside the range of 'Index' (int(0 to 3)).
```maxon
typealias Word = int(i64.min to i64.max)

typealias Index = int(0 to 3)

let Bad = 98 as Index

let C = 'a'

let F = 1.5

function a1(n Word) returns Word
	requires n < Bad
	return n
end 'a1'

function a2(n Word) returns Word
	requires n < 'a' + 1
	return n
end 'a2'

function a3(n Word) returns Word
	requires n + 'a' < 200
	return n
end 'a3'

function main() returns ExitCode
	print("{a1(1)} {a2(97)} {a3(102)} {a2(98)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/value-range-analysis/error.r3.maxon:6:14: Value 98 is outside the range of 'Index' (int(0 to 3))
error E3976: specs/value-range-analysis/error.r3.maxon:28:39: this call of 'a2' does not prove 'n < 'a' + 1' of its precondition 'requires n < 'a' + 1', where 'n' is '98': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: h1 -->
A program of the review of constant fits, `review-num/rel/h1.maxon`: it compiles, and runs as the interpreter runs it.
A constant's hash is the hash of the same value read at run time.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Words = Array with Word

typealias Hashes = Array with HashValue

function main() returns ExitCode
	let a = 5 as Word
	let b = -5 as Word
	let c = 1099511627776 as Word
	let d = i64.min as Word
	let e = -1099511627777 as Word
	let constants = Hashes from [a.hash(), b.hash(), c.hash(), d.hash(), e.hash()]
	var held = Words from [a, b, c, d, e]
	for at in 0 upto 5 'eachHeld'
		let constant = try constants.get(at) otherwise return 1
		let value = try held.get(at) otherwise return 2
		print("{constant == value.hash()} ")
	end 'eachHeld'
	print("\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true true true true true 
```

<!-- test: error.p1 -->
A program of the review of constant fits, `review-num/rel/p1.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'n >= 'b' - 'a'' says something else.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

function f(n Word) returns Word
	requires n >= 'b' - 'a'
	return n
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.p1.maxon:7:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'n >= 'b' - 'a'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.p1b -->
A program of the review of constant fits, `review-num/rel/p1b.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'n >= 'b' - 'a'' says something else.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

function f(n Word) returns Word
	requires n >= 'b' - 'a'

	return n
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.p1b.maxon:7:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'n >= 'b' - 'a'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.p2 -->
A program of the review of constant fits, `review-num/rel/p2.maxon`, is refused: operator '-' is not defined for type 'Character'.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

function main() returns ExitCode
	let d = 'b' - 'a'
	print("{d}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/value-range-analysis/error.p2.maxon:7:14: operator '-' is not defined for type 'Character'
```

<!-- test: error.p3 -->
A program of the review of constant fits, `review-num/rel/p3.maxon`, is refused: Cannot negate Character.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

function main() returns ExitCode
	let d = -'a'
	print("{d}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/value-range-analysis/error.p3.maxon:7:10: Cannot negate Character
```

<!-- test: error.p4 -->
A program of the review of constant fits, `review-num/rel/p4.maxon`, is refused: Cannot cast from Character to int.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

function main() returns ExitCode
	let d = 'a' as Codepoint
	print("{d}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/value-range-analysis/error.p4.maxon:7:14: Cannot cast from Character to int
```

<!-- test: error.p5 -->
A program of the review of constant fits, `review-num/rel/p5.maxon`, is refused: Cannot operate on Character and float.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

function main() returns ExitCode
	let d = 'a' * 1.5
	print("{d}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: specs/value-range-analysis/error.p5.maxon:7:14: Cannot operate on Character and float
```

<!-- test: error.p6 -->
A program of the review of constant fits, `review-num/rel/p6.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' < 'b'' says something else.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

let C = 'a'

function f(n Word) returns Word
	requires n < 'b'
	return n
end 'f'

function g(n Word) returns Word
	requires 'a' < 'b'
	return n
end 'g'

function main() returns ExitCode
	print("{f(5)} {g(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.p6.maxon:14:15: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' < 'b'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: error.p6b -->
A program of the review of constant fits, `review-num/rel/p6b.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' < 'b'' says something else.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

let C = 'a'

function f(n Word) returns Word
	requires n < 'b'

	return n
end 'f'

function g(n Word) returns Word
	requires 'a' < 'b'

	return n
end 'g'

function main() returns ExitCode
	print("{f(5)} {g(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.p6b.maxon:15:15: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': ''a' < 'b'' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: p7 -->
A program of the review of constant fits, `review-num/rel/p7.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

function f(n Word) returns Word
	requires n < 'a' and 'a' <= n + 'b'
	return n
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: p7b -->
A program of the review of constant fits, `review-num/rel/p7b.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

function f(n Word) returns Word
	requires n < 'a' and 'a' <= n + 'b'

	return n
end 'f'

function main() returns ExitCode
	print("{f(5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5
```

<!-- test: error.p8 -->
A program of the review of constant fits, `review-num/rel/p8.maxon`, is refused: operator '-' is not defined for type 'Character'.
```maxon
typealias Word = int(i64.min to i64.max)

typealias Codepoint2 = int(0 to 1114111)

function main() returns ExitCode
	let n = 3 as Word
	if n < 'b' - 'a' then print("lt\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/value-range-analysis/error.p8.maxon:8:13: operator '-' is not defined for type 'Character'
```

<!-- test: error.q1 -->
A program of the review of constant fits, `review-num/rel/q1.maxon`, is refused: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'n <= C' says something else.
```maxon
typealias Word = int(i64.min to i64.max)

let C = 'a'

function f(n Word) returns Word
	requires n <= C

	return n
end 'f'

function main() returns ExitCode
	print("{f(0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3975: specs/value-range-analysis/error.q1.maxon:7:13: a 'requires' line compares the function's integer parameters, their integer fields, the count() of a parameter that is an array, and integer constants, each side one of them moved by a number or not, with '<', '<=', '>', '>=' or '==', and joins the comparisons with 'and': 'n <= C' says something else; state it in that form, or test it with 'if' in the body
```

<!-- test: q2 -->
A program of the review of constant fits, `review-num/rel/q2.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Word = int(i64.min to i64.max)

enum Wide
	low = 1
	big = 98
end 'Wide'

let K = Wide.big

function f(n Word) returns Word
	requires n < K

	return n
end 'f'

function main() returns ExitCode
	print("{f(-1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-1
```

<!-- test: q3 -->
A program of the review of constant fits, `review-num/rel/q3.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
typealias Word = int(i64.min to i64.max)

enum Wide
	low = 1
	big = 98
end 'Wide'

let K = Wide.big

function f(n Word) returns Word
	let i = K + 0
	print("{i}\n")
	return n
end 'f'

function main() returns ExitCode
	print("{f(-1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
98
-1
```

<!-- test: w1 -->
A program of the review of constant fits, `review-num/w1`: it compiles, and runs as the interpreter runs it.
```maxon
// --- file: main.maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Counts = Array with Count

function below(n Word) returns Word
	requires n < codes.K
	return n
end 'below'

function main() returns ExitCode
	var xs = Counts.create(0)
	xs.push(1)
	xs.push(2)
	xs.push(3)
	print("{below(1)} {codes.K + 1}\n")
	var fr = codes.made()
	for p in fr 'e'
		print("{p}\n")
	end 'e'
	print("{try fr.get(0) otherwise 0}\n")
	return 0
end 'main'

// --- file: codes/codes.maxon
export enum Wide
	low = 1
	big = 3
end 'Wide'

export let K = Wide.big

export typealias Counts = Array with Count

export function made() returns frozen with Counts
	var xs = Counts.create(0)
	xs.push(1)
	return freeze(xs)
end 'made'
```
```exitcode
0
```
```stdout
1 4
1
1
```

<!-- test: error.w1fresh -->
A program of the review of constant fits, `review-num/w1fresh`, is refused: this call of 'below' does not prove 'n < codes.K' of its precondition 'requires n < codes.K', where 'n' is '1': the range analysis does not know it here.
```maxon
// --- file: main.maxon
typealias Index = int(0 to 3)

typealias Word = int(i64.min to i64.max)

typealias Counts = Array with Count

function pick(i Index) returns Index
	return i
end 'pick'

function below(n Word) returns Word
	requires n < codes.K
	return n
end 'below'

function main() returns ExitCode
	var xs = Counts.create(0)
	xs.push(1)
	xs.push(2)
	xs.push(3)
	print("{below(1)} {codes.K + 2}\n")
	var fr = codes.made()
	for mutates p in fr 'e'
		p = 7
	end 'e'
	print("{try fr.get(0) otherwise 0}\n")
	return 0
end 'main'

// --- file: codes/codes.maxon
export enum Wide
	low = 1
	big = 0
end 'Wide'

export let K = Wide.big

export typealias Counts = Array with Count

export function made() returns frozen with Counts
	var xs = Counts.create(0)
	xs.push(1)
	return freeze(xs)
end 'made'
```
```maxoncstderr
error E3976: specs/value-range-analysis/error.w1fresh.maxon:23:15: this call of 'below' does not prove 'n < codes.K' of its precondition 'requires n < codes.K', where 'n' is '1': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: error.x2 -->
A program of the review of constant fits, `review-num/x2`, is refused: this call of 'wide' does not prove 'n > codes.Top' of its precondition 'requires n > codes.Top', where 'n' is '5': the range analysis does not know it here.
```maxon
// --- file: main.maxon
typealias Index = int(0 to 3)

typealias Full = int(0 to u64.max)

function pick(i Index) returns Index
	return i
end 'pick'

function wide(n Full) returns Full
	requires n > codes.Top
	return n
end 'wide'

function main() returns ExitCode
	let i = try codes.W.rawValue as Index otherwise 0
	print("{i}\n")
	print("{wide(5)}\n")
	return 0
end 'main'

// --- file: codes/codes.maxon
export let W = Wide.big

export enum Wide
	low = 1
	big = 98
end 'Wide'

export let Top = 18446744073709551000
```
```maxoncstderr
error E3976: specs/value-range-analysis/error.x2.maxon:19:14: this call of 'wide' does not prove 'n > codes.Top' of its precondition 'requires n > codes.Top', where 'n' is '5': the range analysis does not know it here; establish it before the call, with an 'if' that tests it or a 'requires' of the calling function
```

<!-- test: x3 -->
A program of the review of constant fits, `review-num/x3`: it compiles, and runs as the interpreter runs it.
```maxon
// --- file: main.maxon
typealias Word = int(i64.min to i64.max)

let B = codes.W

let C = codes.Wide.big

let A = Local.big

let D = A

enum Local
	low = 1
	big = 98
end 'Local'

function viaB(n Word) returns Word
	requires n < B
	return n
end 'viaB'

function viaC(n Word) returns Word
	requires n < C
	return n
end 'viaC'

function viaD(n Word) returns Word
	requires n < D
	return n
end 'viaD'

function viaW(n Word) returns Word
	requires n < codes.W
	return n
end 'viaW'

function main() returns ExitCode
	print("{viaD(50)}\n")
	print("{viaC(50)}\n")
	print("{viaW(50)}\n")
	print("{viaB(50)}\n")
	return 0
end 'main'

// --- file: codes/codes.maxon
export enum Wide
	low = 1
	big = 98
end 'Wide'

export let W = Wide.big
```
```exitcode
0
```
```stdout
50
50
50
50
```

### A constant cast to a type that holds it is the number it is

<!-- test: a-precondition-is-proven-of-a-constant-cast-to-a-type-that-holds-it -->
A constant cast to a type that holds it keeps its number, so a precondition is proven of it at the call, as of the bare
constant.
```maxon
typealias Full = int(0 to u64.max)

typealias Index = int(0 to 3)

function near(x Full, y Index) returns Full
	requires x >= 1
	requires y <= 2

	return x
end 'near'

function main() returns ExitCode
	print("{near(2 as Full, y: 1 as Index)} {near(18446744073709551615 as Full, y: 2)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 18446744073709551615
```

<!-- test: error.an-increment-that-may-wrap-is-refused -->
A sum of a `Word` and a literal that may pass the word is refused naming `Word`, the type the program wrote, and not the range of the sum, which no program writes.
```maxon
typealias Word = int(i64.min to i64.max)

typealias WordArray = Array with Word

function main() returns ExitCode
	var a = WordArray.create(0)
	a.push(9223372036854775807)
	let big = try a.get(0) otherwise 0
	if big <= 0 'small'
		return 2
	end 'small'
	let wrapped = big + 1
	let v = try a.get(wrapped as ElementIndex) otherwise 5
	return 3 if v == 5 else 4
end 'main'
```
```maxoncstderr
error E3057: specs/value-range-analysis/error.an-increment-that-may-wrap-is-refused.maxon:13:20: the result of '+' may be above the maximum of Word, 9223372036854775807; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
