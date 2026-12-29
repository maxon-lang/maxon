---
feature: trunc
status: stable
keywords: trunc, truncate, rounding, math, conversion
category: math-intrinsic
---
# trunc

## Documentation

Truncate a floating-point number to an integer (toward zero).

For a float, the result is a `FullRangeInt`. A constant or declared float range inside [−2⁶³, 2⁶³) proves
that the result fits. Otherwise use `try trunc(x) otherwise …`. A comparison does not narrow a float.
NaN, infinities and values outside the interval throw `ArithmeticError.overflow`. A constant that overflows
is a compile error. An integer argument keeps its type and value.

**Parameters:**
- `x` - The floating-point number to truncate

**Returns:** The integer part of x (fractional part removed)

**Example:**

```maxon
let x = 3.7

let y = trunc(x) // 3

let neg = -3.7

let z = trunc(neg) // -3 (toward zero, removes fractional part)
```
**Notes:**
- Truncates toward zero (removes decimal part)
- Different from floor/ceil for negative numbers
- `trunc(3.9)` returns `3`
- `trunc(-3.9)` returns `-3` (not `-4`)
- In `try trunc(x) as Count otherwise 0`, one handler covers both operations.

## Tests

<!-- test: error.trunc.indirect -->
```maxon
typealias Convert = function(FullRangeFloat) returns FullRangeInt

function invoke(f Convert) returns FullRangeInt
	return f(1.0 / 0.0)
end 'invoke'

function main() returns ExitCode
	print("{invoke(trunc)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:9:17: Undefined variable 'trunc': 'trunc' is generic or built in, so it is not a value of one function type; pass a closure that calls it: 'function(x T) gives trunc(x)'
```

<!-- test: trunc.awaited -->
```maxon
typealias Jobs = Array with Promise with (FullRangeInt, ArithmeticError)

typealias Fits = float(-10.0 to 10.0)

function sample(x FullRangeFloat, y Fits)
	var jobs = Jobs.create(0)
	jobs.push(async trunc(x))
	let ready = jobs.awaitAny()
	for job in jobs.drain() 'all'
		let part = try await job otherwise -5
		let quick = await async trunc(y)
		print("{ready} {part} {quick}\n")
	end 'all'
end 'sample'

function main() returns ExitCode
	sample(1.0 / 0.0, y: -1.5)
	sample(4.5, y: 2.5)
	return 0
end 'main'
```
```stdout
0 -5 -1
0 4 2
```

<!-- test: error.trunc.discard -->
```maxon
function discard(x FullRangeFloat)
	_ = try trunc(x) otherwise return
end 'discard'

function main() returns ExitCode
	discard(0.0 / 0.0)
	return 0
end 'main'
```
```maxoncstderr
error E3064: <fragment>:3:2: result of pure function 'trunc' must be used
```

<!-- test: trunc.negated-bound -->
```maxon
typealias Signed = float(-9223372036854775808.0 to 0.0)

function discard(x FullRangeFloat) returns String
	let n = try trunc(x) otherwise return "overflow"
	if n != -9223372036854775808 then panic("wrong minimum")
	return "fits"
end 'discard'

function negative(n Signed) returns String
	let a = trunc(n)
	let b = try trunc(-n) as Count otherwise return "{a} overflow"
	return "{a} {b}"
end 'negative'

function main() returns ExitCode
	print("{discard(0.0 / 0.0)} {discard(-9223372036854775808.0)} {discard(9223372036854775808.0)}\n")
	print("{negative(-9223372036854775808.0)} {negative(-7.1)}\n")
	return 0
end 'main'
```
```stdout
overflow fits overflow
-9223372036854775808 overflow -7 7
```

<!-- test: trunc.routes -->
```maxon
interface Measured
	function reading() returns FullRangeFloat
end 'Measured'

extension Measured
	function whole() returns FullRangeInt
		return try trunc(self.reading()) otherwise -1
	end 'whole'
end 'Measured'

type Cursor
	let sample as FullRangeFloat

	static function open(x FullRangeFloat) returns Self
		return Self{sample: x}
	end 'open'

	function current() returns FullRangeInt
		return try trunc(sample) otherwise -2
	end 'current'

	function advance(mutates self) throws IterationError
		let n = try trunc(sample) otherwise throw IterationError.exhausted
		if n != -9223372036854775808 then panic("wrong minimum at advance")
		throw IterationError.exhausted
	end 'advance'
end 'Cursor'

type Meter implements Measured, Equatable
	let sample as FullRangeFloat

	static function create(x FullRangeFloat) returns Self
		return Self{sample: x}
	end 'create'

	function reading() returns FullRangeFloat
		return sample
	end 'reading'

	function equals(other Self) returns bool
		let a = try trunc(sample) otherwise return false
		return try a == trunc(other.reading()) otherwise false
	end 'equals'

	function createIterator() returns Cursor
		let code = try trunc(sample) otherwise -3
		print("{code}\n")
		return Cursor.open(sample)
	end 'createIterator'
end 'Meter'

function measured(x T) uses T returns FullRangeInt where T implements Measured
	return try trunc(x.reading()) otherwise -4
end 'measured'

function send(x Measured) returns FullRangeInt
	return try trunc(x.reading()) otherwise -5
end 'send'

function run(x FullRangeFloat)
	let m = Meter.create(x)
	let extract = function() gives try trunc(x) otherwise -6
	print("{m.whole()} {measured(m)} {send(m)} {extract()} {m == m}\n")
	for each in m 'read'
		print("{each}\n")
	end 'read'
end 'run'

function main() returns ExitCode
	run(Math.fromBits(0x7FF8000000000000))
	run(-9223372036854775808.0)
	return 0
end 'main'
```
```stdout
-1 -4 -5 -6 false
-3
-2
-9223372036854775808 -9223372036854775808 -9223372036854775808 -9223372036854775808 true
-9223372036854775808
-9223372036854775808
```

<!-- test: error.trunc.comparison-does-not-prove -->
```maxon
function convert(x FullRangeFloat) returns FullRangeInt
	if x >= 0.0 and x < 1.0 then return trunc(x)
	return 0
end 'convert'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:3:38: the result of 'trunc' may not fit FullRangeInt. Handle overflow with 'try trunc(x) otherwise …' or give the argument a narrower float alias such as 'typealias Ratio = float(0.0 to 1.0)'
```

<!-- test: error.trunc.constant-overflow -->
```maxon
function main() returns ExitCode
	print("{trunc(9223372036854775808.0)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:3:10: the constant expression 'trunc(9.223372036854776E+18)' overflows FullRangeInt
```

<!-- test: error.trunc.bounded-needs-no-handler -->
```maxon
typealias Ratio = float(0.0 to 1.0)

function convert(x Ratio) returns FullRangeInt
	return try trunc(x) otherwise 0
end 'convert'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3944: <fragment>:5:9: 'trunc(x)' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: trunc.integer-rounding -->
```maxon
function convert(n FullRangeInt) returns String
	let x = n as FullRangeFloat
	let result = try trunc(x) otherwise return "overflow"
	return "{result}"
end 'convert'

function main() returns ExitCode
	print("{convert(-9223372036854775808)} {convert(9223372036854775295)} {convert(9223372036854775296)} {convert(9223372036854775807)}\n")
	return 0
end 'main'
```
```stdout
-9223372036854775808 9223372036854774784 overflow overflow
```

<!-- test: trunc.runtime-bounds -->
```maxon
typealias F = float(-f64.max to f64.max)

typealias Fits = float(-9223372036854775808.0 to 9223372036854774784.0)

function show(x F) returns String
	let n = try trunc(x) otherwise return "overflow"
	return "{n}"
end 'show'

function bounded(x Fits) returns String
	return "{trunc(x)}"
end 'bounded'

function checked(x F) returns String
	let y = try x as Fits otherwise return "outside"
	return bounded(y)
end 'checked'

function main() returns ExitCode
	print("{show(-9223372036854777856.0)}\n")
	print("{show(-9223372036854775808.0)}\n")
	print("{show(9223372036854774784.0)}\n")
	print("{show(9223372036854775808.0)}\n")
	print("{show(1.0 / 0.0)}\n")
	print("{show(-1.0 / 0.0)}\n")
	print("{show(0.0 / 0.0)}\n")
	print("{checked(-9223372036854775808.0)}\n")
	print("{checked(9223372036854774784.0)}\n")
	print("{checked(0.0 / 0.0)}\n")
	print("{checked(1.0 / 0.0)}\n")
	print("{checked(-1.0 / 0.0)}\n")
	return 0
end 'main'
```
```stdout
overflow
-9223372036854775808
9223372036854774784
overflow
overflow
overflow
overflow
-9223372036854775808
9223372036854774784
outside
outside
outside
```

<!-- test: trunc.product-two-to-64 -->
```maxon
typealias F = float(-f64.max to f64.max)

typealias U = int(0 to u64.max)

function scaled(bytes U, rate U) returns String
	let b = bytes as F
	let scale = 1.0 / (1.0 - Math.exp(-b / (rate as F)))
	let n = try trunc(b * scale) as U otherwise return "refused"
	return "{n}"
end 'scaled'

function main() returns ExitCode
	print("{scaled(18446744073709551614, rate: 2)}\n")
	return 0
end 'main'
```
```stdout
refused
```

<!-- test: trunc.basic -->
```maxon
function main() returns ExitCode
	let neg = -3.7
	let y = trunc(neg)
	return try y + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: trunc.positive -->
```maxon
function main() returns ExitCode
	let x = 7.9
	let y = trunc(x)
	return try y as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: trunc.zero -->
```maxon
function main() returns ExitCode
	let x = 0.5
	let y = trunc(x)
	return try y as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: trunc.rt-negative -->
<!-- Args: -3.7 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let x = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	return try trunc(x) + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: trunc.rt-positive -->
<!-- Args: 7.9 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let x = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	return try trunc(x) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: trunc.rt-zero -->
<!-- Args: 0.5 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let x = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	return try trunc(x) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: error.trunc-is-a-full-range-int -->
`trunc` produces a `FullRangeInt`, which a parameter of another alias refuses.
```maxon
typealias Score = int(0 to u64.max)

function show(v Score)
	print("{v}\n")
end 'show'

function main() returns ExitCode
	show(trunc(2.5))
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:9:2: argument type mismatch for 'v': expected 'Score', got 'FullRangeInt' — 'Score' does not hold every value of 'FullRangeInt': cast it with 'as Score', which fails or converts a value outside 'Score', or give it a type that 'Score' holds
```
