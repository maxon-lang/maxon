---
feature: cos
status: stable
keywords: cos, cosine, trigonometry, math, radians
category: math-intrinsic
---
# cos

## Documentation

Calculate the cosine of an angle (in radians).

**Signature:** `Math.cos(x float) float`

**Parameters:**
- `x` - The angle in radians

**Returns:** The cosine of the input angle

**Example:**

```maxon
let x = 0.0
let y = Math.cos(x)       // 1.0

let pi = 3.14159265
let z = Math.cos(pi)      // -1.0 (approximately)
```
**Notes:**
- The function works with radians, not degrees
- To convert degrees to radians: `radians = degrees * (π / 180)`
- `Math.cos(0.0)` returns exactly `1.0`
- `Math.cos(π)` returns approximately `-1.0`
- The cosine function oscillates between -1 and 1

## Tests

<!-- test: cos.basic -->
Floats print in the **shortest round-trip** representation (⚖ user ruling; `specs/sin.md` sets out
why). A shortest digit string is only correct for the exact double it came from, so these four are
verified against the doubles `Math.cos` returns here
(`4607182418800017408`, `4606079780542709072`, `4603041830072026764`, `-4697588500269793525`). ⚠ Note `cos(1.0)` prints
`0.5403023058681398`, the correctly rounded cosine, and `0.5403023058681397` is a DIFFERENT double one ulp below it
(`4603041830072026763`): a cosine one ulp off prints a different last digit.
```maxon
function main() returns ExitCode
	let x1 = Math.cos(0.0)
	let x2 = Math.cos(0.5)
	let x3 = Math.cos(1.0)
	let x4 = Math.cos(1.5708)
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
1.0
0.8775825618903728
0.5403023058681398
-0.0000036732051033465735
```


<!-- test: cos.zero -->
```maxon
function main() returns ExitCode
	let result = Math.cos(0.0)
	if result == 1.0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: cos.with-int-promotion -->
```maxon
function main() returns ExitCode
	let x = 0 // int
	let result = Math.cos(x) // x promoted to 0.0
	if result == 1.0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: cos.edges-against-the-correctly-rounded-cosine -->
Each line is how many doubles `Math.cos` lands from the double nearest the exact cosine of the argument (its bits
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
	let exact = [4607182418800017408, 4607182418800017408, 4607182418800017408, 4607182418800017408, 4607182418800017408, 4607182418800017408, -4616189618054758400, -4616189618054758400, -4616189618054758400, -4616189618054758400, 4604544271217802189, 4604544271217802188, -4616683448327802992, -4616683448503127686, -4616683447977153694, -4616683448327802992, -4616683448503127686, -4619698648884460684, -4619698648884460684, 4602887919370356980, -4620014199950687039, -4616189728938546315, -4616189728938546315, -4623537661289614943, 4607182418800017408, 4607182418800017408, 4458894874656858012, 4458894874656858012, -4722992990689979035, -4722992990689979035, -4735739524028970210, -4735739524028970210, 4607182418779603736, 4607182418779603736, 4607118470952338851, 4607118470952338851]
	for i in 0 upto names.count() 'each'
		let x = Math.fromBits(try arguments.get(i) otherwise panic("an argument per name"))
		let reference = try exact.get(i) otherwise panic("a reference per name")
		print("{names.get(i)}: {ulpsApart(Math.bitsOf(Math.cos(x)), b: reference)}\n")
	end 'each'
	print("inf {Math.isNaN(Math.cos(Math.positiveInfinity()))} -inf {Math.isNaN(Math.cos(Math.negativeInfinity()))} nan {Math.isNaN(Math.cos(Math.quietNaN()))}\n")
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
next after pi: 0
-next after pi: 0
pi: 0
-pi: 0
pi/4: 0
next after pi/4: 0
2^29: 0
2^29 - ulp: 0
2^29 + ulp: 1
-2^29: 0
-(2^29 - ulp): 0
2^55: 0
-2^55: 0
1e22: 0
1e300: 1
largest finite: 0
-largest finite: 0
near a multiple of pi/2: 1
1e6 pi/2: 0
-1e6 pi/2: 0
(2^20 + 1) pi/2: 4
-(2^20 + 1) pi/2: 4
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
