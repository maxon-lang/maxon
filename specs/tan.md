---
feature: tan
status: stable
keywords: tan, tangent, trigonometry, math, radians
category: math-intrinsic
---
# tan

## Documentation

Calculate the tangent of an angle (in radians).

**Signature:** `Math.tan(x float) float`

**Parameters:**
- `x` - The angle in radians

**Returns:** The tangent of the input angle

**Example:**

```maxon
let x = 0.0
let y = Math.tan(x)       // 0.0

let quarterPi = 0.785398  // π/4
let z = Math.tan(quarterPi)    // 1.0 (approximately)
```
**Notes:**
- The function works with radians, not degrees
- To convert degrees to radians: `radians = degrees * (π / 180)`
- `Math.tan(0.0)` returns exactly `0.0`
- `Math.tan(π/4)` returns approximately `1.0`
- The tangent function has vertical asymptotes at odd multiples of π/2

## Tests

<!-- test: tan.zero -->
```maxon
function main() returns ExitCode
	let result = Math.tan(0.0)
	if result == 0.0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: tan.multiple-values -->
Floats print in the **shortest round-trip** representation (⚖ user ruling; `specs/sin.md` sets out
why). A shortest digit string is only correct for the exact double it came from, so these four are
verified against the doubles `Math.tan` returns here, with bit patterns `0`, `4603095874924660554`,
`4609692760021066661`, `4607182435342692925`.
```maxon
function main() returns ExitCode
	let x1 = Math.tan(0.0)
	let x2 = Math.tan(0.5)
	let x3 = Math.tan(1.0)
	let x4 = Math.tan(0.7854)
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
0.5463024898437905
1.557407724654902
1.0000036732118496
```

<!-- test: tan.quarter-pi -->
```maxon
function main() returns ExitCode
	let quarterPi = 0.785398163
	let result = Math.tan(quarterPi)
	// Should be approximately 1.0
	let diff = abs(result - 1.0)
	if diff < 0.01 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: tan.with-int-promotion -->
```maxon
function main() returns ExitCode
	let x = 0 // int
	let result = Math.tan(x) // x promoted to 0.0
	if result == 0.0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: tan.edges-against-the-correctly-rounded-tangent -->
Each line is how many doubles `Math.tan` lands from the double nearest the exact tangent of the argument (its bits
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
	let exact = [0, -9223372036854775808, 1, -9223372036854775807, 4503599627370495, -9218868437227405313, 4375014959004111357, -4848357077850664451, -4854416240332743673, 4368955796522032135, 4607182418800017407, 4607182418800017409, -4623476249635872715, -4623476248433950103, -4623476252039717791, 4599895787218903093, 4599895788420825705, 4608522677756963826, -4614849359097811982, -4613357852672216489, 4609080455566175351, -4651001199893244796, 4572370836961531012, -4610004518443906851, -4765181312970615149, 4458190723884160659, 4755184107534010335, -4468187929320765473, 4713271718900921605, -4510100317953854203, -4497407360535555162, 4725964676319220646, -4678775854857788468, 4544596181996987340, -4630075148497156897, 4593296888357618911]
	for i in 0 upto names.count() 'each'
		let x = Math.fromBits(try arguments.get(i) otherwise panic("an argument per name"))
		let reference = try exact.get(i) otherwise panic("a reference per name")
		print("{names.get(i)}: {ulpsApart(Math.bitsOf(Math.tan(x)), b: reference)}\n")
	end 'each'
	print("inf {Math.isNaN(Math.tan(Math.positiveInfinity()))} -inf {Math.isNaN(Math.tan(Math.negativeInfinity()))} nan {Math.isNaN(Math.tan(Math.quietNaN()))}\n")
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
pi/4: 1
next after pi/4: 1
2^29: 0
2^29 - ulp: 1
2^29 + ulp: 0
-2^29: 0
-(2^29 - ulp): 1
2^55: 0
-2^55: 0
1e22: 1
1e300: 1
largest finite: 1
-largest finite: 1
near a multiple of pi/2: 2
1e6 pi/2: 19
-1e6 pi/2: 19
(2^20 + 1) pi/2: 6
-(2^20 + 1) pi/2: 6
(2^29 - 1) pi/2: 1
-(2^29 - 1) pi/2: 1
(2^29 + 1) pi/2: 1
-(2^29 + 1) pi/2: 1
2^40 pi/2: 0
-2^40 pi/2: 0
1e15 pi/2: 1
-1e15 pi/2: 1
inf true -inf true nan true
```
