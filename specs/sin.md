---
feature: sin
status: stable
keywords: sin, sine, trigonometry, math, radians
category: math-intrinsic
---
# sin

## Documentation

Calculate the sine of an angle (in radians).

**Signature:** `Math.sin(x float) float`

**Parameters:**
- `x` - The angle in radians

**Returns:** The sine of the input angle

**Example:**

```maxon
let x = 0.0
let y = Math.sin(x)       // 0.0

// Note: π ≈ 3.14159265
let halfPi = 1.5708  // π/2
let z = Math.sin(halfPi)  // 1.0 (approximately)
```
**Notes:**
- The function works with radians, not degrees
- To convert degrees to radians: `radians = degrees * (π / 180)`
- `Math.sin(0.0)` returns exactly `0.0`
- `Math.sin(π/2)` returns approximately `1.0`
- The sine function oscillates between -1 and 1

## Tests

<!-- test: sin.basic -->
⚖ **USER RULING: The compiler prints the SHORTEST ROUND-TRIP representation** — the fewest digits that
uniquely identify the double, as Python 3, JavaScript, Rust, Go, Swift, Java and .NET Core all do. A fixed
six-decimal format is the alternative it rules out, and the third line here shows why: a formatter that
rounds the fraction to six decimals without carrying into the integer part prints `Math.sin(1.5708)`
(`0.9999999999932537`) as `0.999999`, and `1.9999999` as `1.999999` rather than `2.0`. Shortest round-trip
makes that whole class of defect unreachable: a value that is not exactly 1.0 can never print as `1.0`, and
a value that is cannot print as `0.999999`. The digits below are not "what the compiler happens to emit" —
each is verified to parse back to the identical bit pattern, and dropping any last digit breaks that
round-trip.
```maxon
function main() returns ExitCode
	let x1 = Math.sin(0.0)
	let x2 = Math.sin(0.5)
	let x3 = Math.sin(1.0)
	let x4 = Math.sin(1.5708)
	print("{x1}\n")
	print("{x2}\n")
	print("{x3}\n")
	print("{x4}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0.0
0.479425538604203
0.8414709848078965
0.9999999999932537
```

<!-- test: sin.zero -->
```maxon
function main() returns ExitCode
	let result = Math.sin(0.0)
	if result == 0.0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: sin.with-int-promotion -->
```maxon
function main() returns ExitCode
	let x = 0 // int
	let result = Math.sin(x) // x promoted to 0.0
	if result == 0.0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: sin.edges-against-the-correctly-rounded-sine -->
Each line is how many doubles `Math.sin` lands from the double nearest the exact sine of the argument (its bits
are the `exact` column), computed by a Go program with 1400-bit `math/big` floats: pi by Machin's formula, the
reduction modulo pi/2 exact for every double, and the Taylor series of the remainder. The arguments are the edges of the
reduction: zeros and subnormals; pi/4 and the double after it, where it starts; ±pi and the doubles past them;
2^29 on each side, where Cody-Waite hands over to Payne-Hanek; 2^55, where a turn is under half an ulp; the largest
double; and doubles close to multiples of pi/2. A larger count where the result is near zero is the three-part
pi/4's own error, as in Go. Every one of them returns in constant time, and the infinities and NaN give NaN.
```maxon
typealias Ulps = int(0 to i64.max)

// A bit pattern's place on one ordered line of doubles, on which -0.0 and 0.0 are neighbours.
function orderedPlace(bits FloatBits) returns FloatBits
	if bits >= 0 then return bits
	return i64.min - bits - 1
end 'orderedPlace'

// How many doubles apart two results are, two NaNs being none.
function ulpsApart(a FloatBits, b FloatBits) returns Ulps
	if Math.isNaN(Math.fromBits(a)) and Math.isNaN(Math.fromBits(b)) then return 0
	let pa = orderedPlace(a)
	let pb = orderedPlace(b)
	if pa >= pb then return try (pa - pb) as Ulps otherwise panic("a distance is past a word")
	return try (pb - pa) as Ulps otherwise panic("a distance is past a word")
end 'ulpsApart'

function main() returns ExitCode
	let names = ["0", "-0", "smallest subnormal", "-smallest subnormal", "largest subnormal", "-largest subnormal", "next after pi", "-next after pi", "pi", "-pi", "pi/4", "next after pi/4", "2^29", "2^29 - ulp", "2^29 + ulp", "-2^29", "-(2^29 - ulp)", "2^55", "-2^55", "1e22", "1e300", "largest finite", "-largest finite", "near a multiple of pi/2", "1e6 pi/2", "-1e6 pi/2", "(2^20 + 1) pi/2", "-(2^20 + 1) pi/2", "(2^29 - 1) pi/2", "-(2^29 - 1) pi/2", "(2^29 + 1) pi/2", "-(2^29 + 1) pi/2", "2^40 pi/2", "-2^40 pi/2", "1e15 pi/2", "-1e15 pi/2"]
	let arguments = [0, -9223372036854775808, 1, -9223372036854775807, 4503599627370495, -9218868437227405313, 4614256656552045849, -4609115380302729959, 4614256656552045848, -4609115380302729960, 4605249457297304856, 4605249457297304857, 4737786807993761792, 4737786807993761791, 4737786807993761793, -4485585228861014016, -4485585228861014017, 4854880398305394688, -4368491638549381120, 4936209963552724370, 9094988921128908188, 9218868437227405311, -4503599627370497, 6905661033023347266, 4699497330572317841, -4523874706282457967, 4699825056218604124, -4523546980636171684, 4740357446105242941, -4483014590749532867, 4740357446131596531, -4483014590723179277, 4789897042019495192, -4433474994835280616, 4834141985848351298, -4389230051006424510]
	let exact = [0, -9223372036854775808, 1, -9223372036854775807, 4503599627370495, -9218868437227405313, -4848357077850664451, 4375014959004111357, 4368955796522032135, -4854416240332743673, 4604544271217802188, 4604544271217802189, 4599554539939832542, 4599554540954705200, 4599554537910087164, -4623817496914943266, -4623817495900070608, -4618062408967911839, 4605309627886863969, -4617520874450586729, -4617829991960222843, 4572370766535020183, -4651001270319755625, 4606638950940037447, -4765181312970615149, 4458190723884160659, 4607182418800017408, -4616189618054758400, -4616189618054758426, 4607182418800017382, 4607182418800017407, -4616189618054758401, -4678775854869047260, 4544596181985728548, -4630136435886677502, 4593235600968098306]
	for i in 0 upto names.count() 'each'
		let x = Math.fromBits(try arguments.get(i) otherwise panic("an argument per name"))
		let reference = try exact.get(i) otherwise panic("a reference per name")
		print("{names.get(i)}: {ulpsApart(Math.bitsOf(Math.sin(x)), b: reference)}\n")
	end 'each'
	print("inf {Math.isNaN(Math.sin(Math.positiveInfinity()))} -inf {Math.isNaN(Math.sin(Math.negativeInfinity()))} nan {Math.isNaN(Math.sin(Math.quietNaN()))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0: 0
-0: 0
smallest subnormal: 0
-smallest subnormal: 0
largest subnormal: 0
-largest subnormal: 0
next after pi: 3
-next after pi: 3
pi: 7
-pi: 7
pi/4: 0
next after pi/4: 0
2^29: 1
2^29 - ulp: 1
2^29 + ulp: 0
-2^29: 1
-(2^29 - ulp): 1
2^55: 0
-2^55: 0
1e22: 0
1e300: 1
largest finite: 1
-largest finite: 1
near a multiple of pi/2: 0
1e6 pi/2: 19
-1e6 pi/2: 19
(2^20 + 1) pi/2: 0
-(2^20 + 1) pi/2: 0
(2^29 - 1) pi/2: 0
-(2^29 - 1) pi/2: 0
(2^29 + 1) pi/2: 0
-(2^29 + 1) pi/2: 0
2^40 pi/2: 1
-2^40 pi/2: 1
1e15 pi/2: 0
-1e15 pi/2: 0
inf true -inf true nan true
```
