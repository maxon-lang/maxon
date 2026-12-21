---
feature: ranges
status: experimental
keywords: [range, to, upto, iteration]
category: control-flow
---

## Documentation

# Ranges

Ranges create sequences of values that can be iterated over. They use the `to` (inclusive) and `upto` (exclusive upper bound) keywords.

**Inclusive range** — includes both endpoints:

```text
for i in 1 to 5 'loop'   // iterates: 1, 2, 3, 4, 5
    print("{i}")
end 'loop'
```

**Exclusive range** — excludes the upper bound:

```text
for i in 1 upto 5 'loop'   // iterates: 1, 2, 3, 4
    print("{i}")
end 'loop'
```

Range expressions are supported for `int` and `Character` values.

### Range Types

The standard library defines two range types:

- `Range uses Bound` — inclusive range (`start to end`), implements `Iterable with Bound`
- `OpenRange uses Bound` — exclusive upper bound (`start upto end`), implements `Iterable with Bound`

## Tests

<!-- test: ranges.basic-inclusive -->
```maxon
function main() returns ExitCode
	var sum = 0 as ExitCode
	for i in 1 to 5 'loop'
		sum = sum + i
	end 'loop'
	return sum
end 'main'
```
```exitcode
15
```

<!-- test: ranges.basic-exclusive -->
```maxon
function main() returns ExitCode
	var sum = 0 as ExitCode
	for i in 1 upto 5 'loop'
		sum = sum + i
	end 'loop'
	return sum
end 'main'
```
```exitcode
10
```

<!-- test: ranges.zero-start -->
```maxon
function main() returns ExitCode
	var sum = 0 as ExitCode
	for i in 0 to 3 'loop'
		sum = sum + i
	end 'loop'
	return sum
end 'main'
```
```exitcode
6
```

<!-- test: ranges.single-element-inclusive -->
```maxon
function main() returns ExitCode
	var count = 0 as ExitCode
	for _ in 5 to 5 'loop'
		count = count + 1
	end 'loop'
	return count
end 'main'
```
```exitcode
1
```

<!-- test: ranges.single-element-exclusive -->
```maxon
function main() returns ExitCode
	var count = 0 as ExitCode
	for _ in 5 upto 6 'loop'
		count = count + 1
	end 'loop'
	return count
end 'main'
```
```exitcode
1
```

<!-- test: ranges.empty-inclusive -->
```maxon
function main() returns ExitCode
	var count = 0 as ExitCode
	for _ in 5 to 3 'loop'
		count = count + 1
	end 'loop'
	return count
end 'main'
```
```exitcode
0
```

<!-- test: ranges.empty-exclusive -->
```maxon
function main() returns ExitCode
	var count = 0 as ExitCode
	for _ in 5 upto 5 'loop'
		count = count + 1
	end 'loop'
	return count
end 'main'
```
```exitcode
0
```

<!-- test: ranges.variable-bounds -->
```maxon
function main() returns ExitCode
	let start = 2
	let finish = 4
	var sum = 0 as ExitCode
	for i in start to finish 'loop'
		sum = sum + i
	end 'loop'
	return sum
end 'main'
```
```exitcode
9
```

<!-- test: ranges.expression-bounds -->
```maxon

typealias Integer = int(i64.min to i64.max)

function getStart() returns Integer
	return 1
end 'getStart'

function getEnd() returns Integer
	return 4
end 'getEnd'

function main() returns ExitCode
	var sum = 0 as Integer
	for i in getStart() to getEnd() 'loop'
		sum = try sum + i otherwise panic("out of range")
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: ranges.negative-bounds -->
```maxon
function main() returns ExitCode
	var sum = 0 as FullRangeInt
	for i in -2 to 2 'loop'
		sum = sum + i
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: ranges.break-in-range -->
```maxon
function main() returns ExitCode
	var last = 0 as ExitCode
	for i in 1 to 100 'loop'
		last = i
		if i == 5 'done'
			break
		end 'done'
	end 'loop'
	return last
end 'main'
```
```exitcode
5
```

<!-- test: ranges.continue-in-range -->
```maxon
function main() returns ExitCode
	var sum = 0 as ExitCode
	for i in 1 to 10 'loop'
		if i mod 2 == 0 'skip'
			continue
		end 'skip'
		sum = sum + i
	end 'loop'
	return sum
end 'main'
```
```exitcode
25
```

<!-- test: ranges.nested-ranges -->
```maxon
function main() returns ExitCode
	var sum = 0 as ExitCode
	for i in 1 to 3 'outer'
		for j in 1 to 3 'inner'
			sum = sum + i * j
		end 'inner'
	end 'outer'
	return sum
end 'main'
```
```exitcode
36
```

<!-- test: ranges.large-range -->
```maxon
function main() returns ExitCode
	var sum = 0 as Count
	for _ in 1 to 1000 'loop'
		sum = sum + 1
	end 'loop'
	print("{sum}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1000
```

<!-- test: ranges.character-range -->
```maxon
function main() returns ExitCode
	var count = 0 as ExitCode
	for _ in 'a' to 'z' 'loop'
		count = try count + 1 otherwise panic("out of range")
	end 'loop'
	return count
end 'main'
```
```exitcode
26
```

<!-- test: ranges.character-range-print -->
```maxon
function main() returns ExitCode
	for c in 'a' to 'e' 'loop'
		print("{c}\n")
	end 'loop'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a
b
c
d
e
```

<!-- test: ranges.create-iterator -->
A range used outside a for-in header is a first-class value with `createIterator()`.
```maxon
function main() returns ExitCode
	var it = try (1 upto 4).createIterator() otherwise return 99
	var sum = 0 as RangeBound
	for v in it 'loop'
		sum = try sum + v otherwise panic("out of range")
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: ranges.inclusive-create-iterator -->
`to` produces an inclusive Range — `createIterator()` visits the endpoint.
```maxon
function main() returns ExitCode
	var it = try (1 to 4).createIterator() otherwise return 99
	var sum = 0 as RangeBound
	for v in it 'loop'
		sum = try sum + v otherwise panic("out of range")
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: ranges.with-iterator -->
`(start upto end).withIterator()` exposes the underlying iterator inside the loop.
```maxon
function main() returns ExitCode
	for (iter, v) in (10 upto 13).enumerated() 'loop'
		print("{iter}:{v}\n")
	end 'loop'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0:10
1:11
2:12
```

<!-- test: ranges.empty-create-iterator-throws -->
An empty exclusive range fails to construct an iterator.
```maxon
function main() returns ExitCode
	let it = try (5 upto 5).createIterator() otherwise return 7
	return try it.current() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: ranges.empty-inclusive-create-iterator-throws -->
An empty inclusive range (end < start) also throws.
```maxon
function main() returns ExitCode
	let it = try (5 to 3).createIterator() otherwise return 7
	return try it.current() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: ranges.let-binding -->
A range can be bound to a variable and iterated via the standard for-in path.
```maxon
function main() returns ExitCode
	let r = 1 upto 5
	var sum = 0 as RangeBound
	for x in r 'loop'
		sum = try sum + x otherwise panic("out of range")
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: ranges.float-bounds-refused -->
A counted range's loop variable is a counter stepped by 1, so its bounds must be INTEGERS.
A `float` range is refused at the bound, not at the backend: unchecked, it reaches
the x64 emitter and panics (*"rax is in the gpr register file where the xmm file is required"*),
an internal error rather than a diagnostic.
```maxon
function main() returns ExitCode
	var trips = 0 as Count
	for x in 1.0 to 3.0 'l'
		trips = trips + 1
	end 'l'
	return trips as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/ranges/ranges.float-bounds-refused.maxon:4:11: Unsupported: a counted `for … in <lo> to|upto <hi>` range needs INTEGER bounds — got a 'float'. The loop variable is a counter stepped by 1, which no other domain has a meaning for; iterate a `float`/`String` by indexing an `Array` over it
```

<!-- test: ranges.bool-bounds-refused -->
The same for a `bool` range. Nothing else in the lowering rejects it: the other bad domains land on a
comparison type error, which is `emitCompare` refusing two operands and says nothing about the step.
```maxon
function main() returns ExitCode
	var trips = 0 as Count
	for b in false to true 'l'
		trips = trips + 1
	end 'l'
	return trips as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/ranges/ranges.bool-bounds-refused.maxon:4:11: Unsupported: a counted `for … in <lo> to|upto <hi>` range needs INTEGER bounds — got a 'bool'. The loop variable is a counter stepped by 1, which no other domain has a meaning for; iterate a `float`/`String` by indexing an `Array` over it
```

<!-- test: ranges.mixed-bounds-blames-the-float-half -->
Each bound is asked separately and anchored on its own half, so a mixed range names the side that
is wrong — here the END bound, at the `to`.
```maxon
function main() returns ExitCode
	var trips = 0 as Count
	for x in 1 to 3.5 'l'
		trips = trips + 1
	end 'l'
	return trips as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/ranges/ranges.mixed-bounds-blames-the-float-half.maxon:4:13: Unsupported: a counted `for … in <lo> to|upto <hi>` range needs INTEGER bounds — got a 'float'. The loop variable is a counter stepped by 1, which no other domain has a meaning for; iterate a `float`/`String` by indexing an `Array` over it
```

<!-- test: ranges.ranged-alias-parameter-bound-stays-legal -->
The check is `tagIsIntegral`, not `== integer`, and this is the program that pins the difference: a
ranged-alias bound arriving as a PARAMETER carries the `named` tag until TypeResolution collapses
it. The narrow spelling would refuse this legal program (the false refusal
`requireSetKeyMatchesType` records). A char literal is an integer codepoint here, so it passes too.
```maxon
typealias Row = int(0 to 63)

function sumTo(lastRow Row) returns Row
	var total = 0 as Row
	for r in 0 to lastRow 'l'
		total = try total + r otherwise panic("out of range")
	end 'l'
	return total
end 'sumTo'

function main() returns ExitCode
	var chars = 0 as Row
	for _ in 'a' to 'e' 'k'
		chars = try chars + 1 otherwise panic("out of range")
	end 'k'
	return (sumTo(5) + chars) as ExitCode
end 'main'
```
```exitcode
20
```

<!-- test: ranges.character-range-encodes-every-utf8-width -->
### A character range mints its element through all four UTF-8 encoder widths

⚠ **THE ENCODER HAS FOUR ARMS AND EVERY OTHER CHARACTER-RANGE CASE EXERCISES ONE.** A character range
mints its per-trip element with `__char_from_cp` (`GraphemeRuntime.buildCharFromCodepoint`), which ENCODES a
codepoint into a fresh owned record — the dual of `__char_at`, which copies bytes that are already UTF-8.
Every other character-range case in this file and in `character-ownership.md` uses `'a'`…`'z'`, so only the
ASCII arm runs there; the 2-, 3- and 4-byte arms — each with its own lead-byte floor, its own shift ladder and
its own continuation bytes — run only here. This case is what says they are correct, because a lead-byte constant paired with the wrong shift is a wrong ANSWER that no equality walk
would name.

It also pins the OWNERSHIP of the wide arms: each trip allocates a record `__str_decref` must reclaim, so a
missed drop on any arm is the runner's exit 101 rather than a wrong string.

```maxon

function main() returns ExitCode
	var two = ""
	for c in 'à' to 'å' 'twoByte'
		two = "{two}{c}"
	end 'twoByte'
	var three = ""
	for c in '一' to '五' 'threeByte'
		three = "{three}{c}"
	end 'threeByte'
	var four = ""
	for c in '😀' to '😃' 'fourByte'
		four = "{four}{c}"
	end 'fourByte'
	print("two={two}\nthree={three}\nfour={four}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
two=àáâãäå
three=一丁丂七丄丅丆万丈三上下丌不与丏丐丑丒专且丕世丗丘丙业丛东丝丞丟丠両丢丣两严並丧丨丩个丫丬中丮丯丰丱串丳临丵丶丷丸丹为主丼丽举丿乀乁乂乃乄久乆乇么义乊之乌乍乎乏乐乑乒乓乔乕乖乗乘乙乚乛乜九乞也习乡乢乣乤乥书乧乨乩乪乫乬乭乮乯买乱乲乳乴乵乶乷乸乹乺乻乼乽乾乿亀亁亂亃亄亅了亇予争亊事二亍于亏亐云互亓五
four=😀😁😂😃
```

<!-- test: error.mismatched-for-end-label -->
A label written after `end` must repeat the `for` loop's opening label.
```maxon
function main() returns ExitCode
	var sum = 0 as ExitCode
	for i in 1 to 3 'each'
		sum = sum + i
	end 'every'
	return sum
end 'main'
```
```maxoncstderr
error E2008: <fragment>:6:2: Mismatched end label: expected 'each', got 'every'
```

<!-- test: a-literal-start-adopts-the-limits-alias -->
A literal start bound adopts the other bound's alias, so the counter is a `Count` where the limit is one.
```maxon
typealias Score = int(0 to u64.max)

function show(v Score)
	print("{v}\n")
end 'show'

function walk(n Count)
	for i in 0 upto n 'each'
		show(i)
	end 'each'
end 'walk'

function main() returns ExitCode
	walk(3)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:3: argument type mismatch for 'v': expected 'Score', got 'Count' — cast the argument with 'as Score'
```

<!-- test: error.a-loop-counter-is-immutable -->
A loop counter is immutable inside the loop body.
```maxon
function main() returns ExitCode
	var total = 0 as Count
	for i in 0 upto 5 'each'
		i = 3
		total = total + i
	end 'each'
	return total as ExitCode
end 'main'
```
```maxoncstderr
error E2013: <fragment>:5:3: 'i' is a let and cannot be reassigned
```

<!-- test: error.a-both-literal-counter-outside-a-slots-range -->
A counter between two literal bounds is range-checked at each use against its largest value.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	for i in 0 upto 200 'each'
		let t = take(i)
		print("{t}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:10:11: Value 199 is outside the range of 'Small' (int(0 to 100)) — 'Small' does not hold every value of 'int(0 to 199)': cast it with 'as Small', which fails or converts a value outside 'Small', or give it a type that 'Small' holds
```

<!-- test: error.a-let-derived-from-a-literal-counter-outside-a-slots-range -->
A `let` computed from a both-literal counter carries the computed range and is range-checked at each use
against it, so `i - 1` meets `Count` at its smallest value.
```maxon
function take(v Count) returns Count
	return v
end 'take'

function main() returns ExitCode
	for i in 0 upto 2 'each'
		let n = i - 1
		let t = take(n)
		print("{t}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:11: Value -1 is outside the range of 'Count' (int(0 to 18446744073709551615)) — 'Count' does not hold every value of 'int(-1 to 0)': cast it with 'as Count', which fails or converts a value outside 'Count', or give it a type that 'Count' holds
```

<!-- test: a-guarded-use-of-a-literal-counter-is-not-refused -->
A use of a literal counter is checked against the range the counter can have AT that use, so a branch that excludes the out-of-range values admits it.
```maxon
typealias Small = int(0 to 100)

function take(v Small) returns Small
	return v
end 'take'

function main() returns ExitCode
	var total = 0 as Count
	for i in 0 upto 200 'each'
		if i < 100 'inRange'
			total = total + (take(i as Small) as Count)
		end 'inRange'
	end 'each'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4950
```

<!-- test: error.bounds-that-no-integer-type-holds -->
The counter of a range takes the values of both bounds, so one that may be negative beside one that may be above `i64.max` is
refused, whichever comes first.
```maxon
function up(c bool) returns ExitCode
	let v = 2 if c else 18446744073709551615
	for i in -1 to v 'rising'
		print("{i}\n")
	end 'rising'
	return 0
end 'up'

function down(c bool) returns ExitCode
	let v = 2 if c else 18446744073709551615
	for i in v upto -1 'falling'
		print("{i}\n")
	end 'falling'
	return 0
end 'down'

function main() returns ExitCode
	return up(true) if down(true) == 0 else 1
end 'main'
```
```maxoncstderr
error E3005: specs/ranges/error.bounds-that-no-integer-type-holds.maxon:4:17: no 64-bit word holds both -1 and int(2 to 18446744073709551615): one may be negative and the other is past i64.max; cast one with 'as <Alias>' to a range that is not negative, or that stays within i64.max
error E3005: specs/ranges/error.bounds-that-no-integer-type-holds.maxon:12:18: no 64-bit word holds both int(2 to 18446744073709551615) and -1: one may be negative and the other is past i64.max; cast one with 'as <Alias>' to a range that is not negative, or that stays within i64.max
```

<!-- test: a-bound-above-i64-max-counts-as-its-number -->
A range counts by the numbers of its bounds: one whose end is 2^63 runs, though the last value before it is `i64.max`, and one
that starts above its end does not, in a `parallel` loop as in a `for`.
```maxon
typealias Small = int(0 to 10)

typealias Smalls = Array with Small

typealias Tally = int(0 to 1000)

type Totals
	var runs as Tally

	static function zero() returns Self
		return Self{runs: 0}
	end 'zero'

	function more(mutates self)
		runs = try runs + 1 otherwise 0
	end 'more'
end 'Totals'

function upto(c bool) returns Tally
	let v = 2 if c else 9223372036854775808
	var t = Totals.zero()
	for _ in 0 upto v 'each'
		t.more()
		if t.runs > 5 then break 'each'
	end 'each'
	return t.runs
end 'upto'

function from(c bool) returns Tally
	let v = 2 if c else 18446744073709551615
	let xs = Smalls.filled(4, value: 7)
	var t = Totals.zero()
	for i in v to 3 'each'
		if 3 < xs.count() then print("{i} {xs.get(i)}\n")
		t.more()
	end 'each'
	return t.runs
end 'from'

function together(c bool) returns Tally
	let v = 2 if c else 18446744073709551615
	parallel i in v to 3 'each'
		if i > 3 then panic("past the end")
	end 'each'
	return 1
end 'together'

function main() returns ExitCode
	print("{upto(true)} {upto(false)} {from(false)} {together(false)}\n")
	print("{from(true)} {together(true)}\n")
	return 0
end 'main'
```
```stdout
2 6 0 1
2 7
3 7
2 1
```

### Programs of the adversarial reviews

<!-- test: r15-for -->
A program of the review of constant fits, `review-num2/r15_for.maxon`: it compiles, and runs as the interpreter runs it.
```maxon
let Big = u64.max - 3

let Top = u64.max

let Mid = 9223372036854775806

function main() returns ExitCode
	for i in Big to u64.max 'a'
		print("a {i}\n")
	end 'a'
	for i in Big upto Top 'b'
		print("b {i}\n")
	end 'b'
	for i in Top to Top 'c'
		print("c {i}\n")
	end 'c'
	for i in Top to Big 'd'
		print("d {i}\n")
	end 'd'
	for i in Mid to 9223372036854775807 + 1 'e'
		print("e {i}\n")
	end 'e'
	for i in Mid to Mid + 2 'f'
		let j = i + 0
		print("f {j} {i.toString()}\n")
	end 'f'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a 18446744073709551612
a 18446744073709551613
a 18446744073709551614
a 18446744073709551615
b 18446744073709551612
b 18446744073709551613
b 18446744073709551614
c 18446744073709551615
e 9223372036854775806
e 9223372036854775807
e 9223372036854775808
f 9223372036854775806 9223372036854775806
f 9223372036854775807 9223372036854775807
f 9223372036854775808 9223372036854775808
```
