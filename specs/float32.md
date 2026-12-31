---
feature: float32
status: stable
keywords: float32, binary32, single precision, typealias, range
category: types
---
# float32

## Documentation

`typealias Sample = float32(0.0 to 1.0)` is a float of IEEE-754's binary32, four bytes wide. Its range holds the float32 values between the two numbers written: each end that is no float32 moves inward to the nearest one that is. `float32(f32.min to f32.max)` is the whole of it, which `FullRangeFloat32` names, NaN and the infinities among its values.

## Tests

<!-- test: float32.takes-four-bytes -->
A float32 takes four bytes at an alignment of four in a record, a tuple and an array, beside narrower neighbours. One or nothing is a box, as a float or nothing is.
```maxon
typealias Sample = float32(0.0 to 1.0)

typealias Narrow = int(0 to 255)

typealias Pair = (Sample, Sample)

typealias Beside = (Narrow, Sample, Narrow)

typealias Three = FixedArray with 3 Sample

type Mixed
	var before as Narrow
	var level as Sample
	var after as Narrow
end 'Mixed'

type Sizer uses T
	var held as T

	static function size() returns Count
		return sizeof(T)
	end 'size'
end 'Sizer'

typealias SampleSizer = Sizer with Sample

union Maybe
	some(level Sample)
	none
end 'Maybe'

function main() returns ExitCode
	print("{sizeof(Sample)} {sizeof(FullRangeFloat32)} {sizeof(float32)} {SampleSizer.size()}\n")
	print("{sizeof(Mixed)} {sizeof(Pair)} {sizeof(Beside)} {sizeof(Maybe)}\n")
	print("{sizeof(float)}\n")
	return 0
end 'main'
```
```stdout
4 4 4 4
12 8 12 8
8
```

<!-- test: float32.is-no-reserved-word -->
The word is a type only where a range or a type stands, as `float` is: a variable, a field, a parameter, a function and a case of an enum take it as their name.
```maxon
typealias Small = int(0 to 100)

typealias Sample = float32(0.0 to 1.0)

enum Width
	float32
	float64
end 'Width'

type Holder
	export var float32 as Small
	export var level as Sample

	static function make(float32 Small) returns Self
		return Self{float32: float32, level: 0.5}
	end 'make'

	function halved() returns Small
		return float32 / 2
	end 'halved'
end 'Holder'

function float32(n Small) returns Small
	return n / 2
end 'float32'

function local() returns Small
	var float32 = 40 as Small
	float32 = 42
	return float32
end 'local'

function main() returns ExitCode
	let float64 = float32(8)
	let holder = Holder.make(30)
	print("{float64} {Width.float32} {holder.float32} {holder.halved()} {holder.level} {local()} {float32(holder.float32)}\n")
	return 0
end 'main'
```
```stdout
4 float32 30 15 0.5 42 15
```

<!-- test: float32.a-type-of-the-program-takes-the-name -->
A declaration of the program's called `float32` is what the name means where it is written: as a type, a type argument, the owner of a static and the operand of `sizeof`. A range is written `float32(low to high)` beside it.
```maxon
typealias Count = int(0 to 100)

typealias Level = float32(0.0 to 1.0)

type float32
	export var width as Count

	static let narrowest = 1 as Count

	static function make() returns Self
		return Self{width: 3}
	end 'make'
end 'float32'

typealias Widths = Array with float32

function widest(x float32) returns Count
	return x.width
end 'widest'

function main() returns ExitCode
	var widths = Widths.create(0)
	widths.push(float32.make())
	print("{widest(widths.get(0))} {float32.narrowest} {sizeof(float32)} {sizeof(Level)}\n")
	return 0
end 'main'
```
```stdout
3 1 1 4
```

<!-- test: float32.an-interface-of-the-program-takes-the-name -->
An interface called `float32` is implemented and bounds a type parameter, as any interface does.
```maxon
typealias Count = int(0 to 100)

interface float32
	function size() returns Count
end 'float32'

type Dot implements float32
	static function make() returns Self
		return Self{}
	end 'make'

	export function size() returns Count
		return 4
	end 'size'
end 'Dot'

type Box uses T where T implements float32
	var held as T

	static function make(consumes held T) returns Self
		return Self{held: held}
	end 'make'

	export function size() returns Count
		return held.size()
	end 'size'
end 'Box'

typealias DotBox = Box with Dot

function main() returns ExitCode
	print("{DotBox.make(Dot.make()).size()}\n")
	return 0
end 'main'
```
```stdout
4
```

<!-- test: float32.an-alias-of-the-program-takes-the-name -->
A typealias called `float32` is a type of the program's, of whatever it names.
```maxon
typealias float32 = int(0 to 100)

function main() returns ExitCode
	let v = 7 as float32
	let read = try float32.fromString("42") otherwise 0
	print("{v} {read} {sizeof(float32)}\n")
	return 0
end 'main'
```
```stdout
7 42 1
```

<!-- test: error.an-end-moves-inward-to-the-nearest-float32 -->
Each end is the first float32 at or above the number that a lower end writes, and the last at or below that of an upper one. The number is the one written, not the double nearest it.
```maxon
typealias Whole = float32(f32.min to f32.max)

typealias Tenth = float32(0.0 to 0.1)

function toTenth(x Whole) returns Tenth
	return x as Tenth
end 'toTenth'

typealias BothTenths = float32(-0.1 to 0.1)

function toBothTenths(x Whole) returns BothTenths
	return x as BothTenths
end 'toBothTenths'

typealias Integers = float32(0 to 1)

function toIntegers(x Whole) returns Integers
	return x as Integers
end 'toIntegers'

typealias OddIntegers = float32(16777217 to 16777219)

function toOddIntegers(x Whole) returns OddIntegers
	return x as OddIntegers
end 'toOddIntegers'

typealias PastMax = float32(0.0 to 1.0e39)

function toPastMax(x Whole) returns PastMax
	return x as PastMax
end 'toPastMax'

typealias PastLeast = float32(1.0e-400 to 1.0)

function toPastLeast(x Whole) returns PastLeast
	return x as PastLeast
end 'toPastLeast'

typealias BelowHalfway = float32(0.0 to 1.00000005960464477539062500001)

function toBelowHalfway(x Whole) returns BelowHalfway
	return x as BelowHalfway
end 'toBelowHalfway'

typealias AboveHalfway = float32(1.00000005960464477539062500001 to 2.0)

function toAboveHalfway(x Whole) returns AboveHalfway
	return x as AboveHalfway
end 'toAboveHalfway'

typealias Words = float32(0.0 to 18446744073709551615)

function toWords(x Whole) returns Words
	return x as Words
end 'toWords'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/float32/error.an-end-moves-inward-to-the-nearest-float32.maxon:7:11: the value may not fit Tenth (0 to 0.099999994); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.an-end-moves-inward-to-the-nearest-float32.maxon:13:11: the value may not fit BothTenths (-0.099999994 to 0.099999994); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.an-end-moves-inward-to-the-nearest-float32.maxon:19:11: the value may not fit Integers (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.an-end-moves-inward-to-the-nearest-float32.maxon:25:11: the value may not fit OddIntegers (16777218 to 16777218); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.an-end-moves-inward-to-the-nearest-float32.maxon:31:11: the value may not fit PastMax (0 to 3.4028235E+38); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.an-end-moves-inward-to-the-nearest-float32.maxon:37:11: the value may not fit PastLeast (1E-45 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.an-end-moves-inward-to-the-nearest-float32.maxon:43:11: the value may not fit BelowHalfway (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.an-end-moves-inward-to-the-nearest-float32.maxon:49:11: the value may not fit AboveHalfway (1.0000001 to 2); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.an-end-moves-inward-to-the-nearest-float32.maxon:55:11: the value may not fit Words (0 to 1.8446743E+19); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.a-range-that-holds-no-float32 -->
A range between whose ends no float32 lies has no value, and is refused.
```maxon
typealias Tenth = float32(0.1 to 0.1)

typealias MinusTenth = float32(-0.1 to -0.1)

typealias Integer = float32(16777217 to 16777217)

typealias PastMax = float32(1.0e39 to 1.0e40)

typealias PastMin = float32(-1.0e40 to -1.0e39)

typealias BelowLeast = float32(1.0e-400 to 1.0e-399)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.a-range-that-holds-no-float32.maxon:2:19: the range float32(0.1 to 0.1) holds no float32: its lower end rounds up to 0.100000001 and its upper end down to 0.099999994
error E3005: specs/float32/error.a-range-that-holds-no-float32.maxon:4:24: the range float32(-0.1 to -0.1) holds no float32: its lower end rounds up to -0.099999994 and its upper end down to -0.100000001
error E3005: specs/float32/error.a-range-that-holds-no-float32.maxon:6:21: the range float32(16777217 to 16777217) holds no float32: its lower end rounds up to 16777218 and its upper end down to 16777216
error E3005: specs/float32/error.a-range-that-holds-no-float32.maxon:8:21: the range float32(1.0e39 to 1.0e40) holds no float32: its lower end rounds up to infinity and its upper end down to 3.40282347E+38
error E3005: specs/float32/error.a-range-that-holds-no-float32.maxon:10:21: the range float32(-1.0e40 to -1.0e39) holds no float32: its lower end rounds up to -3.40282347E+38 and its upper end down to -infinity
error E3005: specs/float32/error.a-range-that-holds-no-float32.maxon:12:24: the range float32(1.0e-400 to 1.0e-399) holds no float32: its lower end rounds up to 1.40129846E-45 and its upper end down to 0
```

<!-- test: float32.a-range-of-one-value -->
```maxon
typealias Half = float32(0.5 to 0.5)

typealias Nothing = float32(0.0 to 1.0e-400)

function main() returns ExitCode
	print("{sizeof(Half)} {sizeof(Nothing)}\n")
	return 0
end 'main'
```
```stdout
4 4
```

<!-- test: error.the-bounds-are-those-of-a-float-range -->
A bound is written as one of a `float` range is, and refused as one.
```maxon
typealias Upto = float32(0.0 upto 1.0)

typealias Swapped = float32(1.0 to 0.5)

typealias Sized = float32(0.0 to u8.max)

typealias Limit = float32(f32.top to 1.0)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.the-bounds-are-those-of-a-float-range.maxon:2:18: a float32 range includes its upper bound: write 'to' in place of 'upto'
error E3005: specs/float32/error.the-bounds-are-those-of-a-float-range.maxon:4:21: the range float32(1 to 0.5) is empty: its lower bound is above its upper bound
error E3018: specs/float32/error.the-bounds-are-those-of-a-float-range.maxon:6:34: 'u8.max' is not a bound of a float range; write f64.min, f64.max, f32.min or f32.max
error E3018: specs/float32/error.the-bounds-are-those-of-a-float-range.maxon:8:27: 'f32.top' is not a bound of a float range; write f64.min, f64.max, f32.min or f32.max
```

<!-- test: error.a-width-is-written-by-its-word -->
There is no `f32(..)`, no width among the bounds of `float` and no `float16`.
```maxon
typealias Half = float16(0.0 to 1.0)

typealias Short = f32(0.0 to 1.0)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/float32/error.a-width-is-written-by-its-word.maxon:2:18: 'float16' is no number type to take a range of; write int(low to high), float(low to high) or float32(low to high)
error E3011: specs/float32/error.a-width-is-written-by-its-word.maxon:4:19: 'f32' is no number type to take a range of; write int(low to high), float(low to high) or float32(low to high)
```

<!-- test: error.the-bare-word-names-no-range -->
The word alone is refused where `float` alone is.
```maxon
typealias Real = float(f64.min to f64.max)

typealias Reals = Array with float32

type Holder uses T
	var held as T
end 'Holder'

typealias Held = Holder with float32

function taken(x float32)
	print("taken")
end 'taken'

function cast(x Real)
	let y = x as float32
end 'cast'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2061: specs/float32/error.the-bare-word-names-no-range.maxon:4:30: Cannot use bare type 'float32' as a type argument; use FullRangeFloat32 for the whole range, or a ranged typealias instead (e.g. typealias MyType = float32(...))
error E2062: specs/float32/error.the-bare-word-names-no-range.maxon:10:30: Cannot use bare type 'float32' as a type argument; use FullRangeFloat32 for the whole range, or a ranged typealias instead (e.g. typealias MyType = float32(...))
error E3005: specs/float32/error.the-bare-word-names-no-range.maxon:12:18: Cannot use bare 'float32' as a type. Define a typealias with range constraints, e.g., typealias MyFloat = float32(0.0 to 1.0)
error E3005: specs/float32/error.the-bare-word-names-no-range.maxon:17:15: Cannot cast to bare 'float32'. Define a typealias with range constraints, e.g., 'value as MyFloat' where 'typealias MyFloat = float32(0.0 to 1.0)'
```

<!-- test: error.implements-stays-in-its-precision -->
A float32 range implements one that holds it, and a range of one precision none of the other.
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Half = float32(0.0 to 0.5) implements Unit

typealias Twice = float32(0.0 to 2.0) implements Unit

typealias Real = float(0.0 to 1.0)

typealias Down = float32(0.0 to 0.5) implements Real

typealias Up = float(0.0 to 0.5) implements Unit

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3178: specs/float32/error.implements-stays-in-its-precision.maxon:6:50: typealias 'Twice' does not fit the alias it implements: its range is not inside the range of 'Unit'
error E3178: specs/float32/error.implements-stays-in-its-precision.maxon:10:49: typealias 'Down' does not fit the alias it implements: it is a `float32` range and 'Real' is a `float` range: a float32 range implements a float32 range, or `CFloat` to cross to C as it
error E3178: specs/float32/error.implements-stays-in-its-precision.maxon:12:45: typealias 'Up' does not fit the alias it implements: it is a `float` range and 'Unit' is a `float32` range
```

<!-- test: error.a-value-of-one-precision-goes-to-no-place-of-the-other -->
```maxon
typealias Real = float(f64.min to f64.max)

function wide(x FullRangeFloat32) returns Real
	return x
end 'wide'

function narrow(x Real) returns FullRangeFloat32
	return x
end 'narrow'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.a-value-of-one-precision-goes-to-no-place-of-the-other.maxon:5:2: Cannot return 'FullRangeFloat32' from function declared to return 'Real' — 'Real' holds every value of 'FullRangeFloat32', but the two are distinct types: cast it with 'as Real'
error E3005: specs/float32/error.a-value-of-one-precision-goes-to-no-place-of-the-other.maxon:9:2: Cannot return 'Real' from function declared to return 'FullRangeFloat32' — 'FullRangeFloat32' does not hold every value of 'Real': cast it with 'as FullRangeFloat32', which fails or converts a value outside 'FullRangeFloat32', or give it a type that 'FullRangeFloat32' holds
```

<!-- test: float32.has-extensions-of-its-own -->
```maxon
typealias Small = int(0 to 100)

extension float32
	static function bytes() returns Small
		return 4
	end 'bytes'

	function width() returns Small
		return 32
	end 'width'
end 'float32'

extension float
	function width() returns Small
		return 64
	end 'width'
end 'float'

typealias Sample = float32(0.0 to 1.0)

typealias Three = FixedArray with 3 Sample

function main() returns ExitCode
	let zeros = Three.create()
	let first = zeros.get(0)
	let real = 0.5 as FullRangeFloat
	print("{float32.bytes()} {Sample.bytes()} {first.width()} {real.width()}\n")
	return 0
end 'main'
```
```stdout
4 4 32 64
```

<!-- test: error.a-constant-becomes-the-nearest-float32-once -->
A literal is rounded once, to the nearest float32, from the number that it writes: not by way of the double nearest it, which for the first literal below lies halfway between two float32. An integer is too, and what is computed of constants alone is a double that is then rounded. The refusal says what the number became.
```maxon
typealias Below = float32(-3.0 to -2.0)

typealias Above = float32(2.0 to 3.0)

function main() returns ExitCode
	let pastHalfway = 1.00000005960464477539062500001 as Below
	let halfway = 1.000000059604644775390625 as Below
	let halfwayUp = 1.000000178813934326171875 as Below
	let short = 1.00000005960464477539062499999 as Below
	let negative = -1.00000005960464477539062500001 as Above
	let integer = 16777217 as Below
	let great = 9007199791611905 as Below
	let least = 7.1e-46 as Below
	let nothing = 7.0e-46 as Below
	let greatest = 3.40282356779733661637539395458142568447e38 as Below
	let sum = (0.1 + 0.2) as Below
	let odd = (16777216.0 + 1.0) as Below
	let past = (1.0e30 * 1.0e30) as Below
	let infinite = (-1.0 / 0.0) as Below
	let none = (0.0 / 0.0) as Below
	let exact = 1.5 as Below
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:7:52: Value 1.0000000596046448 is 1.00000012 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 1.0000002
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:8:43: Value 1.0000000596046448 is 1 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 1.0
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:9:45: Value 1.0000001788139343 is 1.00000024 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 1.0000003
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:10:46: Value 1.0000000596046448 is 1 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 1.0
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:11:50: Value -1.0000000596046448 is -1.00000012 as a float32, below the range of 'Above' (float32(2 to 3)), whose first value is 2; to admit it, start the range at -1.0000002
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:12:25: Value 16777217 is 16777216 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 16777216.0
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:13:31: Value 9007199791611905 is 9007200330000000 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 9007201000000000.0
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:14:22: Value 7.1E-46 is 1.40129846E-45 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 2.0e-45
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:15:24: Value 7E-46 is 0 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 0.0
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:16:61: Value 3.4028235677973366E+38 is 3.40282347E+38 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at f32.max
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:17:24: Value 0.30000000000000004 is 0.300000012 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 0.30000002
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:18:31: Value 16777217 is 16777216 as a float32, above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 16777216.0
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:19:31: Value 1.0000000000000001E+60 is infinity as a float32, outside the range of 'Below' (float32(-3 to -2)), which holds finite values alone
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:20:30: Value -infinity is outside the range of 'Below' (float32(-3 to -2)), which holds finite values alone
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:21:25: Value NaN is outside the range of 'Below' (float32(-3 to -2)), which holds finite values alone
error E3005: specs/float32/error.a-constant-becomes-the-nearest-float32-once.maxon:22:18: Value 1.5 is above the range of 'Below' (float32(-3 to -2)), whose last value is -2; to admit it, end the range at 1.5
```

<!-- test: error.a-literal-at-the-end-that-the-declaration-writes -->
The range keeps the last float32 at or below 0.1, and the literal 0.1 is the float32 nearest it, which is above that. Every place that takes a constant refuses it so.
```maxon
typealias Tenth = float32(0.0 to 0.1)

typealias Fifth = float32(0.2 to 1.0)

typealias Tenths = Array with Tenth

typealias Pair = (Tenth, Tenth)

let Named = 0.1

type Level
	var held as Tenth

	static function make() returns Self
		return Self{held: 0.1}
	end 'make'

	function set(mutates self)
		held = 0.1
	end 'set'
end 'Level'

union Maybe
	some(level Tenth)
	none
end 'Maybe'

function taken(level Tenth)
	print("taken")
end 'taken'

function left(level Tenth = 0.1)
	print("left")
end 'left'

function returned() returns Tenth
	return 0.1
end 'returned'

function either(yes bool) returns Tenth
	return 0.05 if yes else 0.1
end 'either'

function matched(level Tenth) returns ExitCode
	return match level 'level'
		0.1 gives 1
		0.05 to 0.1 gives 2
		default gives 0
	end 'level'
end 'matched'

function cast()
	let written = 0.1 as Tenth
	let named = Named as Tenth
	let low = 0.19999999 as Fifth
end 'cast'

function places(yes bool)
	taken(0.1)
	left()
	let tenths = Tenths from [0.05, 0.1]
	let pair = (0.05, 0.1) as Pair
	let some = Maybe.some(0.1)
	var last = 0.05 as Tenth
	last = 0.1
	taken(0.05 if yes else 0.05)
end 'places'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:16:15: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:20:3: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:33:29: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:38:2: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3057: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:42:14: the value may not fit Tenth (0 to 0.099999994); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:47:3: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:48:11: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:54:20: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:55:20: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:56:23: Value 0.19999999 is 0.199999988 as a float32, below the range of 'Fifth' (float32(0.2 to 1)), whose first value is 0.200000003; to admit it, start the range at 0.19999998
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:60:2: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:62:34: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:63:25: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:64:27: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
error E3005: specs/float32/error.a-literal-at-the-end-that-the-declaration-writes.maxon:66:2: Value 0.1 is 0.100000001 as a float32, above the range of 'Tenth' (float32(0 to 0.099999994)), whose last value is 0.099999994; to admit it, end the range at 0.100000002
```

<!-- test: error.a-literal-past-every-float32 -->
A literal that rounds past f32.max is no float32, whatever range takes it, as one past f64.max is no float. What constants compute past it is an infinity, which the whole range holds.
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Whole = float32(f32.min to f32.max)

let Past = 1.0e39

function places(unit Unit, whole Whole, yes bool) returns Whole
	let infinite = (1.0e30 * 1.0e30) as Whole
	let most = 3.40282356779733661637539395458142568447e38 as Whole
	let first = 3.40282356779733661637539395458142568448e38 as Whole
	let named = Past as Whole
	let product = unit * 1.0e39
	let isLess = -1.0e39 < unit
	let larger = max(whole, 1.0e39)
	let either = whole * (0.5 if yes else 1.0e39)
	return 1.0e39
end 'places'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.a-literal-past-every-float32.maxon:11:58: 3.4028235677973366E+38 is past f32.max; a float32 literal is finite
error E3005: specs/float32/error.a-literal-past-every-float32.maxon:12:19: 1E+39 is past f32.max; a float32 literal is finite
error E3005: specs/float32/error.a-literal-past-every-float32.maxon:13:23: 1E+39 is past f32.max; a float32 literal is finite
error E3005: specs/float32/error.a-literal-past-every-float32.maxon:14:15: -1E+39 is past f32.min; a float32 literal is finite
error E3005: specs/float32/error.a-literal-past-every-float32.maxon:15:26: 1E+39 is past f32.max; a float32 literal is finite
error E3005: specs/float32/error.a-literal-past-every-float32.maxon:16:40: 1E+39 is past f32.max; a float32 literal is finite
error E3005: specs/float32/error.a-literal-past-every-float32.maxon:17:2: 1E+39 is past f32.max; a float32 literal is finite
```

<!-- test: error.no-operation-mixes-the-precisions -->
A float32 and a float are never computed with together, whether an alias names them or not: a cast converts one.
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Real = float(0.0 to 1.0)

enum Step
	low = 0.25
	high = 0.75
end 'Step'

function mixed(unit Unit, real Real, step Step, count Count, yes bool)
	let sum = unit + real
	let difference = real - unit
	let product = unit * (real * 2.0)
	let quotient = unit * 2.0 / real
	let isLess = unit < real
	let isEqual = real == unit * unit
	let least = min(unit, real)
	let most = max(sqrt(real), unit)
	let stepped = unit * step
	let converted = unit * (count * 0.5)
	let isRight = (unit as Real) + real > 0.5 and unit + real as Unit < 0.5
	let held = 0.25 if yes else 0.75
	let chosen = unit * held
end 'mixed'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:12:17: '+' mixes a float32 and a float: 'Unit' and 'Real'; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:13:24: '-' mixes a float32 and a float: 'Real' and 'Unit'; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:14:21: '*' mixes a float32 and a float: 'Unit' and 'FullRangeFloat'; a float changes its precision by a cast alone: cast the float32 with 'as FullRangeFloat', which keeps its value, or both with 'as FullRangeFloat32', which rounds the float
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:15:28: '/' mixes a float32 and a float: 'FullRangeFloat32' and 'Real'; a float changes its precision by a cast alone: cast both with 'as FullRangeFloat', which keeps each value, or the float with 'as FullRangeFloat32', which rounds it
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:16:20: '<' mixes a float32 and a float: 'Unit' and 'Real'; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:17:21: '==' mixes a float32 and a float: 'Real' and 'FullRangeFloat32'; a float changes its precision by a cast alone: cast both with 'as FullRangeFloat', which keeps each value, or the float with 'as FullRangeFloat32', which rounds it
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:18:14: 'min' mixes a float32 and a float: 'Unit' and 'Real'; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:19:13: 'max' mixes a float32 and a float: 'FullRangeFloat' and 'Unit'; a float changes its precision by a cast alone: cast the float32 with 'as FullRangeFloat', which keeps its value, or both with 'as FullRangeFloat32', which rounds the float
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:20:21: '*' mixes a float32 and a float: 'Unit' and 'FullRangeFloat'; a float changes its precision by a cast alone: cast the float32 with 'as FullRangeFloat', which keeps its value, or both with 'as FullRangeFloat32', which rounds the float
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:21:23: '*' mixes a float32 and a float: 'Unit' and 'FullRangeFloat'; a float changes its precision by a cast alone: cast the float32 with 'as FullRangeFloat', which keeps its value, or both with 'as FullRangeFloat32', which rounds the float
error E3005: specs/float32/error.no-operation-mixes-the-precisions.maxon:24:20: '*' mixes a float32 and a float: 'Unit' and 'float(0.25 to 0.75)'; a float changes its precision by a cast alone: cast the float32 with 'as FullRangeFloat', which keeps its value, or the float with 'as Unit', which rounds it
```

<!-- test: error.the-cast-that-makes-two-precisions-one -->
The refusal names the cast that makes the two one type: to the alias of the other where it holds every value cast, else of both to the whole of one precision. A cast there already is written anew, since a cast takes no other, and a tuple that is no literal has no place for one. Where the place states a type, the cast is to that type.
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Wide = float(-10.0 to 10.0)

typealias Pair = (Unit, Wide)

function mixed(unit Unit, wide Wide, whole FullRangeFloat, pair Pair, other (Wide, Wide))
	let widened = unit + wide
	let unnamed = unit + wide * 2.0
	let named = unit + whole
	let recast = (wide * 0.01 as Unit) + wide
	let least = min(wide, unit * 2.0)
	let both = [pair, other]
	let written = [(unit, 1), (wide, 2)]
end 'mixed'

function returned(unit Unit, wide Wide, yes bool) returns Wide
	return unit if yes else wide
end 'returned'

function narrowed(unit Unit, wide Wide, yes bool) returns Unit
	return unit if yes else wide
end 'narrowed'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.the-cast-that-makes-two-precisions-one.maxon:9:21: '+' mixes a float32 and a float: 'Unit' and 'Wide'; a float changes its precision by a cast alone: cast the float32 with 'as Wide', which keeps its value, or both with 'as FullRangeFloat32', which rounds the float
error E3005: specs/float32/error.the-cast-that-makes-two-precisions-one.maxon:10:21: '+' mixes a float32 and a float: 'Unit' and 'FullRangeFloat'; a float changes its precision by a cast alone: cast the float32 with 'as FullRangeFloat', which keeps its value, or both with 'as FullRangeFloat32', which rounds the float
error E3005: specs/float32/error.the-cast-that-makes-two-precisions-one.maxon:11:19: '+' mixes a float32 and a float: 'Unit' and 'FullRangeFloat'; a float changes its precision by a cast alone: cast the float32 with 'as FullRangeFloat', which keeps its value, or both with 'as FullRangeFloat32', which rounds the float
error E3005: specs/float32/error.the-cast-that-makes-two-precisions-one.maxon:12:21: '*' mixes a float32 and a float: 'Wide' and 'Unit'; a float changes its precision by a cast alone: cast the float32 with 'as Wide' in place of the cast there, or both with 'as FullRangeFloat32' in place of the cast there, which rounds the float
error E3005: specs/float32/error.the-cast-that-makes-two-precisions-one.maxon:13:14: 'min' mixes a float32 and a float: 'Wide' and 'FullRangeFloat32'; a float changes its precision by a cast alone: cast both with 'as FullRangeFloat', which keeps each value, or the float with 'as FullRangeFloat32', which rounds it
error E3005: specs/float32/error.the-cast-that-makes-two-precisions-one.maxon:14:20: the elements of this literal are '(Unit, Wide)' and '(Wide, Wide)', and no one type holds both: give them one type, or cast one; a float changes its precision by a cast alone
error E3005: specs/float32/error.the-cast-that-makes-two-precisions-one.maxon:15:28: the elements of this literal are '(Unit, int(-9223372036854775808 to 9223372036854775807))' and '(Wide, int(-9223372036854775808 to 9223372036854775807))', and no one type holds both: give them one type, or cast one; a float changes its precision by a cast alone: cast the float32 with 'as Wide', which keeps its value, or both with 'as FullRangeFloat32', which rounds the float
error E2028: specs/float32/error.the-cast-that-makes-two-precisions-one.maxon:19:14: ternary expression type mismatch: true branch is 'Unit' but false branch is 'Wide'; a float changes its precision by a cast alone: cast the float32 with 'as Wide'
error E2028: specs/float32/error.the-cast-that-makes-two-precisions-one.maxon:23:14: ternary expression type mismatch: true branch is 'Unit' but false branch is 'Wide'; a float changes its precision by a cast alone: cast the float with 'as Unit', which fails for a value outside 'Unit'
```

<!-- test: error.what-an-operation-of-float32-gives -->
An operation of a float32 with another, with a constant or with an integer gives a FullRangeFloat32, and so do sqrt, abs, floor, ceil, round, min and max. Constants alone give a float.
```maxon
typealias Unit = float32(0.0 to 1.0)

let Half = 0.5

function taken(unit Unit)
	print("taken")
end 'taken'

function results(unit Unit, count Count, yes bool)
	taken(unit * unit)
	taken(unit + 0.5)
	taken(Half - unit)
	taken(unit / 2)
	taken(count * unit)
	taken(unit * (0.25 if yes else Half))
	taken(unit * (count if yes else 0.5))
	taken(sqrt(unit))
	taken(abs(unit))
	taken(floor(unit))
	taken(ceil(unit))
	taken(round(unit))
	taken(min(unit, 0.5))
	taken(max(1, unit))
	taken(sqrt(0.5))
	taken(count * 0.5)
	let trunk = trunc(unit)
	taken(trunk)
	taken(-unit)
	let product = unit * 0.5
	taken(product)
end 'results'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:11:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:12:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:13:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:14:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:15:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:16:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:17:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:18:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:19:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:20:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:21:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:22:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:23:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:24:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:25:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat' — 'Unit' does not hold every value of 'FullRangeFloat': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:26:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat' — 'Unit' does not hold every value of 'FullRangeFloat': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:28:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeInt' — 'Unit' does not hold every value of 'FullRangeInt': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:29:2: argument type mismatch for 'unit': expected 'Unit', got 'float32(-1 to -0)' — 'Unit' does not hold every value of 'float32(-1 to -0)': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.what-an-operation-of-float32-gives.maxon:31:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat32' — 'Unit' does not hold every value of 'FullRangeFloat32': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
```

<!-- test: error.a-float-goes-to-no-place-of-a-float32 -->
No place takes a value of the other precision, and each says the cast that converts it.
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Real = float(0.0 to 1.0)

typealias Units = Array with Unit

interface Scale
	function scaled(by Unit) returns Unit
end 'Scale'

type Level
	var held as Unit

	static function make(real Real) returns Self
		return Self{held: real}
	end 'make'

	function set(mutates self, real Real)
		held = real
	end 'set'
end 'Level'

union Maybe
	some(level Unit)
	none
end 'Maybe'

function taken(unit Unit)
	print("taken")
end 'taken'

function wide(real Real)
	print("wide")
end 'wide'

function changed(mutates unit Unit)
	print("changed")
end 'changed'

function narrowed(real Real) returns Unit
	return real
end 'narrowed'

function computed(real Real) returns Unit
	return real * 0.5
end 'computed'

function widened(unit Unit) returns Real
	return unit
end 'widened'

function places(unit Unit, real Real, scale Scale, yes bool)
	taken(real)
	wide(unit)
	taken(real * 2.0)
	wide(unit * 2.0)
	let scaled = scale.scaled(real)
	let units = Units from [unit, real]
	let some = Maybe.some(real)
	var last = 0.5 as Unit
	last = real
	var most = 0.5 as Real
	changed(most)
	let held = 0.25 if yes else 0.75
	taken(held)
end 'places'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:16:15: cannot assign a value of type 'Real' to field 'held' of 'Level', which holds 'Unit' — 'Unit' does not hold every value of 'Real': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:20:3: cannot assign a value of type 'Real' to variable 'held', which holds 'Unit' — 'Unit' does not hold every value of 'Real': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:42:2: Cannot return 'Real' from function declared to return 'Unit' — 'Unit' does not hold every value of 'Real': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:46:2: Cannot return 'FullRangeFloat' from function declared to return 'Unit' — 'Unit' does not hold every value of 'FullRangeFloat': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:50:2: Cannot return 'Unit' from function declared to return 'Real' — 'Real' holds every value of 'Unit', but the two are distinct types: cast it with 'as Real'
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:54:2: argument type mismatch for 'unit': expected 'Unit', got 'Real' — 'Unit' does not hold every value of 'Real': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:55:2: argument type mismatch for 'real': expected 'Real', got 'Unit' — 'Real' holds every value of 'Unit', but the two are distinct types: cast it with 'as Real'
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:56:2: argument type mismatch for 'unit': expected 'Unit', got 'FullRangeFloat' — 'Unit' does not hold every value of 'FullRangeFloat': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:57:2: argument type mismatch for 'real': expected 'Real', got 'FullRangeFloat32' — 'Real' does not hold every value of 'FullRangeFloat32': cast it with 'as Real', which fails or converts a value outside 'Real', or give it a type that 'Real' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:58:21: argument type mismatch for 'by': expected 'Unit', got 'Real' — 'Unit' does not hold every value of 'Real': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:59:32: argument type mismatch for 'value': expected 'Unit', got 'Real' — 'Unit' does not hold every value of 'Real': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:60:28: type mismatch: 'expected Unit, got Real' — 'Unit' does not hold every value of 'Real': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:62:2: cannot assign a value of type 'Real' to variable 'last', which holds 'Unit' — 'Unit' does not hold every value of 'Real': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:64:2: argument type mismatch for 'unit': expected 'Unit', got 'Real': the parameter writes the place it is given, which a cast does not make; declare the variable or field it names as Unit, or pass a Unit variable and copy it back
error E3005: specs/float32/error.a-float-goes-to-no-place-of-a-float32.maxon:66:2: argument type mismatch for 'unit': expected 'Unit', got 'float(0.25 to 0.75)' — 'Unit' does not hold every value of 'float(0.25 to 0.75)': cast it with 'as Unit', which fails or converts a value outside 'Unit', or give it a type that 'Unit' holds
```

<!-- test: error.values-of-two-precisions-meet-at-no-type -->
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Real = float(0.0 to 1.0)

interface Source
	function read() returns Unit throws ArithmeticError
end 'Source'

function same(a T, b T) uses T returns bool
	return true
end 'same'

function branches(unit Unit, real Real, yes bool)
	let either = unit if yes else real
end 'branches'

function computed(unit Unit, real Real, yes bool)
	let either = unit * 0.5 if yes else real * 0.5
end 'computed'

function arms(unit Unit, real Real, count Count)
	let one = match count 'count'
		0 gives 0.5
		1 gives unit
		default gives real
	end 'count'
end 'arms'

function fallback(source Source, real Real)
	let one = try source.read() otherwise real
end 'fallback'

function elements(unit Unit, real Real)
	let both = [unit, 0.5, real]
end 'elements'

function values(unit Unit, real Real)
	let both = ["a": unit, "b": real]
end 'values'

function nested(unit Unit, real Real)
	let both = [(unit, 1), (real, 2)]
end 'nested'

function arguments(unit Unit, real Real)
	_ = same(unit, b: real)
end 'arguments'

function returned(unit Unit, real Real, yes bool) returns Unit
	return unit if yes else real
end 'returned'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2028: specs/float32/error.values-of-two-precisions-meet-at-no-type.maxon:15:20: ternary expression type mismatch: true branch is 'Unit' but false branch is 'Real'; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E2028: specs/float32/error.values-of-two-precisions-meet-at-no-type.maxon:19:26: ternary expression type mismatch: true branch is 'FullRangeFloat32' but false branch is 'FullRangeFloat'; a float changes its precision by a cast alone: cast the float32 with 'as FullRangeFloat', which keeps its value, or the float with 'as FullRangeFloat32', which rounds it
error E3005: specs/float32/error.values-of-two-precisions-meet-at-no-type.maxon:23:12: match arms give incompatible types: 'Real' vs 'Unit'; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E3059: specs/float32/error.values-of-two-precisions-meet-at-no-type.maxon:31:12: type mismatch: 'otherwise type 'Real' does not match expected type 'Unit''; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E3005: specs/float32/error.values-of-two-precisions-meet-at-no-type.maxon:35:25: the elements of this literal are 'Real' and 'Unit', and no one type holds both: give them one type, or cast one; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E3005: specs/float32/error.values-of-two-precisions-meet-at-no-type.maxon:39:30: the values of this literal are 'Real' and 'Unit', and no one type holds both: give them one type, or cast one; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E3005: specs/float32/error.values-of-two-precisions-meet-at-no-type.maxon:43:25: the elements of this literal are '(Real, int(-9223372036854775808 to 9223372036854775807))' and '(Unit, int(-9223372036854775808 to 9223372036854775807))', and no one type holds both: give them one type, or cast one; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E3180: specs/float32/error.values-of-two-precisions-meet-at-no-type.maxon:47:20: the arguments of 'same' give type parameter 'T' no one type: 'Real' and 'Unit' share no alias they both implement, and argument 1 gives 'Unit'; a float changes its precision by a cast alone: cast the float32 with 'as Real', which keeps its value, or the float with 'as Unit', which rounds it
error E2028: specs/float32/error.values-of-two-precisions-meet-at-no-type.maxon:51:14: ternary expression type mismatch: true branch is 'Unit' but false branch is 'Real'; a float changes its precision by a cast alone: cast the float with 'as Unit'
```

<!-- test: error.what-converts-a-float32-may-miss -->
A conversion into a range that may not hold what the value becomes needs a 'try', and one that is proven takes none: into the whole of float32 whatever the value is, from a range whose ends round to values inside the target, from a float32 to a float range that holds it.
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Tenth = float32(0.0 to 0.1)

typealias Whole = float32(f32.min to f32.max)

typealias Real = float(0.0 to 1.0)

typealias RealTenth = float(0.0 to 0.1)

typealias RealBelow = float(0.0 to 0.09)

typealias Every = float(f64.min to f64.max)

typealias Finite = float(f32.min to f32.max)

typealias Bit = int(0 to 1)

typealias Pair = (Unit, Whole)

function converted(unit Unit, tenth Tenth, whole Whole, real Real, atMost RealTenth, below RealBelow, every Every, count Count, bit Bit, yes bool) returns Unit
	let same = unit as Unit
	let wide = tenth as Unit
	let narrow = real as Unit
	let small = below as Tenth
	let rounded = every as Whole
	let double = unit as Real
	let widest = unit as Every
	let integer = bit as Unit
	let great = count as Whole
	let chosen = (0.25 if yes else 1) as Unit
	let held = 0.25 if yes else 0.75
	let kept = held as Unit
	let pair = (real, every) as Pair
	let partial = unit as Tenth
	let unbounded = whole as Unit
	let atEnd = atMost as Tenth
	let narrowed = every as Unit
	let widened = whole as Finite
	let counted = count as Unit
	let either = (0.25 if yes else 1.5) as Unit
	let product = (unit * 0.5) as Unit
	let both = (every, every) as Pair
	let integral = trunc(whole)
	return unit * 0.5
end 'converted'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:36:21: the value may not fit Tenth (0 to 0.099999994); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:37:24: the value may not fit Unit (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:38:21: the value may not fit Tenth (0 to 0.099999994); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:39:23: the value may not fit Unit (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:40:22: the value may not fit Finite (-3.4028234663852886E+38 to 3.4028234663852886E+38); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:41:22: the value may not fit Unit (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:42:38: the value may not fit Unit (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:43:29: the value may not fit Unit (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:44:13: the value may not fit (Unit, Whole): an element may lie outside the range of its element there; check the operands first with an 'if' that rules it out, or handle the failure with 'try'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:45:17: the result of 'trunc' may not fit FullRangeInt. Handle overflow with 'try trunc(x) otherwise …' or give the argument a narrower float32 alias such as 'typealias Ratio = float32(0.0 to 1.0)'
error E3057: specs/float32/error.what-converts-a-float32-may-miss.maxon:46:14: the value may not fit Unit (0 to 1); check the operands first with an 'if' that rules it out, or handle the failure with 'try'
```

<!-- test: error.a-try-over-a-conversion-that-cannot-fail -->
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Whole = float32(f32.min to f32.max)

typealias Real = float(0.0 to 1.0)

typealias Every = float(f64.min to f64.max)

let Half = 0.5

function covered(unit Unit, real Real, every Every, yes bool)
	let literal = try 0.5 as Unit otherwise panic("out of range")
	let named = try Half as Unit otherwise 0.0
	let narrow = try real as Unit otherwise 0.0
	let wide = try unit as Real otherwise 0.0
	let rounded = try every as Whole otherwise 0.0
	let chosen = try (0.25 if yes else 1) as Unit otherwise 0.0
	let quotient = try (unit / 0) otherwise 0.0
	let integral = try trunc(unit) otherwise 0
end 'covered'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3944: specs/float32/error.a-try-over-a-conversion-that-cannot-fail.maxon:13:16: '0.5 as Unit' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: specs/float32/error.a-try-over-a-conversion-that-cannot-fail.maxon:14:14: 'Half as Unit' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: specs/float32/error.a-try-over-a-conversion-that-cannot-fail.maxon:15:15: 'real as Unit' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: specs/float32/error.a-try-over-a-conversion-that-cannot-fail.maxon:16:13: 'unit as Real' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: specs/float32/error.a-try-over-a-conversion-that-cannot-fail.maxon:17:16: 'every as Whole' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: specs/float32/error.a-try-over-a-conversion-that-cannot-fail.maxon:18:15: '(0.25 if yes else 1) as Unit' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: specs/float32/error.a-try-over-a-conversion-that-cannot-fail.maxon:19:17: 'unit / 0' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
error E3944: specs/float32/error.a-try-over-a-conversion-that-cannot-fail.maxon:20:17: 'trunc(unit)' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.a-float32-converts-to-an-integer-by-no-cast -->
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Small = int(0 to 10)

function taken(small Small)
	print("taken")
end 'taken'

function lossy(unit Unit, count Count)
	let cast = unit as Small
	taken(unit * 2.0)
	let remainder = unit mod 2
	let bits = unit and 1
end 'lossy'

function past()
	let integral = trunc(1.0e30 as FullRangeFloat32)
	let constant = trunc(1.0e30)
end 'past'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/float32/error.a-float32-converts-to-an-integer-by-no-cast.maxon:11:18: Cannot cast from Unit to int
error E3009: specs/float32/error.a-float32-converts-to-an-integer-by-no-cast.maxon:12:2: argument 'small': cannot implicitly convert 'float32' to 'Small': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
error E3005: specs/float32/error.a-float32-converts-to-an-integer-by-no-cast.maxon:13:23: 'mod' needs integers, found Unit and int; a float has + - * / and no 'mod'
error E3005: specs/float32/error.a-float32-converts-to-an-integer-by-no-cast.maxon:14:18: 'and' needs integers, found Unit and int; a float has + - * / and no 'and'
error E3005: specs/float32/error.a-float32-converts-to-an-integer-by-no-cast.maxon:19:17: the constant expression 'trunc(1E+30)' overflows FullRangeInt
```

<!-- test: error.the-raw-values-of-an-enum-of-float32 -->
A constant that is a float32 makes its enum one of float32, whose cases are told apart by the float32 that each becomes. A literal alone is a float.
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Real = float(0.0 to 1.0)

let Low = 0.1 as Unit

enum Twice
	first = Low
	second = 0.10000000149 as Unit
end 'Twice'

enum Both
	first = 0.1 as Unit
	second = 0.2
end 'Both'

enum Level
	low = Low
	high = 0.9 as Unit
end 'Level'

enum Step
	low = 0.1
	high = 0.9
end 'Step'

function wide(real Real)
	print("wide")
end 'wide'

function read(unit Unit, real Real)
	let held = Level.low * unit
	let raw = Level.high.rawValue + 0.5
	let found = try Level.fromRawValue(0.9) otherwise Level.low
	let again = try Level.fromRawValue(unit) otherwise Level.low
	let mixed = Level.low * real
	let stepped = Step.low * unit
	wide(Level.low)
end 'read'

function lookup(real Real)
	let absent = try Level.fromRawValue(0.8) otherwise Level.low
end 'lookup'

function other(real Real)
	let of = try Level.fromRawValue(real) otherwise Level.low
end 'other'

function single()
	let of = try Step.fromRawValue(0.1 as Unit) otherwise Step.low
end 'single'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3031: specs/float32/error.the-raw-values-of-an-enum-of-float32.maxon:10:2: duplicate raw value: '0.1'
error E3032: specs/float32/error.the-raw-values-of-an-enum-of-float32.maxon:15:2: raw value type mismatch: 'expected float32, got float'
error E3005: specs/float32/error.the-raw-values-of-an-enum-of-float32.maxon:37:24: '*' mixes a float32 and a float: 'FullRangeFloat32' and 'Real'; a float changes its precision by a cast alone: cast both with 'as FullRangeFloat', which keeps each value, or the float with 'as FullRangeFloat32', which rounds it
error E3005: specs/float32/error.the-raw-values-of-an-enum-of-float32.maxon:38:25: '*' mixes a float32 and a float: 'FullRangeFloat' and 'Unit'; a float changes its precision by a cast alone: cast the float32 with 'as FullRangeFloat', which keeps its value, or both with 'as FullRangeFloat32', which rounds the float
error E3005: specs/float32/error.the-raw-values-of-an-enum-of-float32.maxon:39:2: argument type mismatch for 'real': expected 'Real', got 'FullRangeFloat32' — 'Real' does not hold every value of 'FullRangeFloat32': cast it with 'as Real', which fails or converts a value outside 'Real', or give it a type that 'Real' holds
error E3034: specs/float32/error.the-raw-values-of-an-enum-of-float32.maxon:43:25: no enum case with raw value '0.8': 'Level'
error E3005: specs/float32/error.the-raw-values-of-an-enum-of-float32.maxon:47:34: type mismatch: 'expected float32, got Real'
error E3005: specs/float32/error.the-raw-values-of-an-enum-of-float32.maxon:51:33: type mismatch: 'expected float, got Unit'
```

<!-- test: error.what-a-range-of-float32-implements -->
A float32 range implements one of float32 that holds it, or CFloat and it alone, which says that it crosses to C as that and lets no value of it into a place of the other.
```maxon
typealias Level = float32(0.0 to 1.0) implements CFloat

typealias Half = float32(0.0 to 0.5) implements Level

typealias Whole = float32(f32.min to f32.max) implements CFloat

typealias Own = float(0.0 to 1.0) implements CFloat

typealias Through = float32(0.0 to 1.0) implements Own

typealias Double = float32(0.0 to 1.0) implements CDouble

function crossed(c CFloat)
	print("crossed")
end 'crossed'

function flows(level Level, half Half, whole Whole)
	let sum = level + half
	crossed(level as CFloat)
	crossed(level)
	let other = level + whole
end 'flows'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3178: specs/float32/error.what-a-range-of-float32-implements.maxon:10:52: typealias 'Through' does not fit the alias it implements: it is a `float32` range and 'Own' is a `float` range: a float32 range implements a float32 range, or `CFloat` to cross to C as it
error E3178: specs/float32/error.what-a-range-of-float32-implements.maxon:12:51: typealias 'Double' does not fit the alias it implements: it is a `float32` range and 'CDouble' is a `float` range: a float32 range implements a float32 range, or `CFloat` to cross to C as it
error E3005: specs/float32/error.what-a-range-of-float32-implements.maxon:21:2: argument type mismatch for 'c': expected 'CFloat', got 'Level' — 'CFloat' holds every value of 'Level', but the two are distinct types: cast it with 'as CFloat'
error E3005: specs/float32/error.what-a-range-of-float32-implements.maxon:22:20: operator '+' requires both operands to be the same type: 'Level' and 'Whole' are different typealiases — cast one side with 'as'
```

<!-- test: float32.a-sum-rounds-in-its-own-precision -->
Each operation on float32 values rounds to float32. A `float` is 64-bit whatever its bounds are, those of `f32` too.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Wide = float(f64.min to f64.max)

typealias Bounded = float(f32.min to f32.max)

typealias Singles = Array with Single

typealias Wides = Array with Wide

typealias Boundeds = Array with Bounded

function singles(big Single, one Single)
	var total = big
	total = total + one
	total = total + one
	print("{big + one} {total} {big + one + one} {big + (one + one)} {(big + one) as Wide}\n")
end 'singles'

function wides(big Wide, one Wide)
	print("{big + one} {big + one + one} {big + (one + one)}\n")
end 'wides'

function boundeds(big Bounded, one Bounded)
	print("{big + one} {big + one + one} {big + (one + one)}\n")
end 'boundeds'

function main() returns ExitCode
	let s = Singles from [16777216.0, 1.0]
	singles(try s.get(0) otherwise 0.0, one: try s.get(1) otherwise 0.0)
	let w = Wides from [16777216.0, 1.0]
	wides(try w.get(0) otherwise 0.0, one: try w.get(1) otherwise 0.0)
	let n = Boundeds from [16777216.0, 1.0]
	boundeds(try n.get(0) otherwise 0.0, one: try n.get(1) otherwise 0.0)
	let big = 16777216.0 as Single
	let plain = 16777216.0
	print("{big + 1.0} {plain + 1.0} {(16777216.0 as Bounded) + 1.0}\n")
	return 0
end 'main'
```
```stdout
16777216.0 16777216.0 16777216.0 16777218.0 16777216.0
16777217.0 16777218.0 16777218.0
16777217.0 16777218.0 16777218.0
16777216.0 16777217.0 16777217.0
```

<!-- test: float32.a-literal-is-rounded-once-from-its-decimal -->
Where a float32 is needed, a literal becomes the float32 nearest the number that it writes, ties to even, in one rounding. Where nothing says float32 it is a float, and a cast rounds that double.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Wide = float(f64.min to f64.max)

typealias Singles = Array with Single

let Named = 1.00000005960464477539062500001

type Holder
	export var field as Single

	static function make() returns Self
		return Self{field: 1.00000005960464477539062500001}
	end 'make'
end 'Holder'

function shown(x Single) returns String
	return "{x} {Math.float32BitsOf(x as FullRangeFloat32):x}"
end 'shown'

function defaulted(x Single = 1.00000005960464477539062500001) returns Single
	return x
end 'defaulted'

function returned() returns Single
	return 1.00000005960464477539062500001
end 'returned'

function main() returns ExitCode
	print("{shown(1.00000005960464477539062500001)}|{shown(1.000000059604644775390625)}|{shown(1.000000178813934326171875)}\n")
	print("{shown(1.00000005960464477539062499999)}|{shown(-1.00000005960464477539062500001)}|{shown(Named)}\n")
	print("{shown(16777217.0)}|{shown(16777219.0)}|{shown(1234567.1874999999999999999999999)}|{shown(0.33333332836627960205078125000000000001)}\n")
	let cast = 1.00000005960464477539062500001 as Single
	let listed = Singles from [1.00000005960464477539062500001]
	let pair = (1.00000005960464477539062500001, 1.000000059604644775390625) as (Single, Single)
	var assigned = 0.0 as Single
	assigned = 1.00000005960464477539062500001
	print("{cast} {Holder.make().field} {defaulted()} {returned()} {try listed.get(0) otherwise 0.0} {pair.0} {pair.1} {assigned}\n")
	print("{cast == 1.00000005960464477539062500001} {cast == 1.000000059604644775390625} {cast + 1.000000059604644775390625} {max(cast, 1.00000005960464477539062500001)}\n")
	let wide = 1.00000005960464477539062500001 as Wide
	let summed = 1.00000005960464477539062500001 + 0.0
	let tenth = 0.1
	let single = 0.1 as Single
	let unwritten = 0.1 as Wide
	print("{wide} {wide as Single} {summed as Single} {1.00000005960464477539062500001 as Single} {tenth} {unwritten == (single as Wide)}\n")
	return 0
end 'main'
```
```stdout
1.0000001 3f800001|1.0 3f800000|1.0000002 3f800002
1.0 3f800000|-1.0000001 bf800001|1.0000001 3f800001
16777216.0 4b800000|16777220.0 4b800002|1234567.1 4996b439|0.33333334 3eaaaaab
1.0000001 1.0000001 1.0000001 1.0000001 1.0000001 1.0000001 1.0 1.0000001
true false 2.0 1.0000001
1.0000000596046448 1.0 1.0 1.0000001 0.1 false
```

<!-- test: float32.a-cast-widens-exactly-and-narrows-once -->
`as` to a float keeps every bit of a float32. `as` to a float32 rounds to the nearest, ties to even: a value halfway past `f32.max` or beyond becomes an infinity in the whole range, and one halfway below the least float32 a zero.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Wide = float(f64.min to f64.max)

typealias Singles = Array with Single

typealias Wides = Array with Wide

function widened(x Single) returns Wide
	return x as Wide
end 'widened'

function narrowed(x Wide) returns Single
	return x as Single
end 'narrowed'

function main() returns ExitCode
	for x in Singles from [0.1, -0.1, 0.3333333, 3.4028235e38, 1.0e-45, -0.0, 16777216.0] 'widening'
		print("{widened(x)} {narrowed(widened(x)) == x}\n")
	end 'widening'
	for y in Wides from [0.3333333333333333, 1.0000000596046448, 1.000000059604645, 1.0000001788139343, 16777217.0, 16777219.0, -16777217.0, 3.4028235677973362e+38, 3.4028235677973366e+38, -3.4028235677973366e+38, 7.006492321624085e-46, 7.006492321624087e-46, -7.006492321624085e-46, 1.0e39, -1.0e300] 'narrowing'
		let s = narrowed(y)
		print("{y} -> {s} -> {s as Wide}\n")
	end 'narrowing'
	let tenth = 0.1 as Single
	let third = (1.0 / 3.0) as Single
	print("{tenth as Wide} {third} {third as Wide}\n")
	return 0
end 'main'
```
```stdout
0.10000000149011612 true
-0.10000000149011612 true
0.3333333134651184 true
340282346638528860000000000000000000000.0 true
0.000000000000000000000000000000000000000000001401298464324817 true
-0.0 true
16777216.0 true
0.3333333333333333 -> 0.33333334 -> 0.3333333432674408
1.0000000596046448 -> 1.0 -> 1.0
1.000000059604645 -> 1.0000001 -> 1.0000001192092896
1.0000001788139343 -> 1.0000002 -> 1.000000238418579
16777217.0 -> 16777216.0 -> 16777216.0
16777219.0 -> 16777220.0 -> 16777220.0
-16777217.0 -> -16777216.0 -> -16777216.0
340282356779733620000000000000000000000.0 -> 340282350000000000000000000000000000000.0 -> 340282346638528860000000000000000000000.0
340282356779733660000000000000000000000.0 -> inf -> inf
-340282356779733660000000000000000000000.0 -> -inf -> -inf
0.0000000000000000000000000000000000000000000007006492321624085 -> 0.0 -> 0.0
0.0000000000000000000000000000000000000000000007006492321624087 -> 0.000000000000000000000000000000000000000000001 -> 0.000000000000000000000000000000000000000000001401298464324817
-0.0000000000000000000000000000000000000000000007006492321624085 -> -0.0 -> -0.0
1000000000000000000000000000000000000000.0 -> inf -> inf
-1000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000.0 -> -inf -> -inf
0.10000000149011612 0.33333334 0.3333333432674408
```

<!-- test: float32.an-integer-is-rounded-once -->
An integer that meets a float32 becomes the nearest float32 in one rounding: by way of a float some go elsewhere.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Wide = float(f64.min to f64.max)

typealias Signed = int(i64.min to i64.max)

typealias Unsigned = int(0 to u64.max)

typealias Signeds = Array with Signed

typealias Unsigneds = Array with Unsigned

typealias Singles = Array with Single

function returned(n Signed) returns Single
	return n
end 'returned'

function beside(one Single, n Signed)
	let big = 16777216.0 as Single
	print("{one + n} {n - big} {n == big} {n <= big} {max(one, 16777217)}\n")
end 'beside'

function main() returns ExitCode
	for n in Signeds from [16777216, 16777217, 16777219, -16777217, 9007199791611905, -4611686293305294849, i64.min, 9223372036854775807] 'signed'
		let once = n as Single
		let wide = n as Wide
		let twice = wide as Single
		print("{n}: {once} {returned(n)} {twice} {once == twice}\n")
	end 'signed'
	for u in Unsigneds from [9223372586610589696, 9223372586610589697, 9223373686122217472, 18446743523953737727, 18446743523953737728, 18446744073709551615] 'unsigned'
		let once = u as Single
		let wide = u as Wide
		let twice = wide as Single
		print("{u}: {once} {twice} {once == twice}\n")
	end 'unsigned'
	let singles = Singles from [1.0]
	let numbers = Signeds from [16777217]
	beside(try singles.get(0) otherwise 0.0, n: try numbers.get(0) otherwise 0)
	print("{9223372586610589697 as Single} {(1.0 as Single) + 16777217}\n")
	return 0
end 'main'
```
```stdout
16777216: 16777216.0 16777216.0 16777216.0 true
16777217: 16777216.0 16777216.0 16777216.0 true
16777219: 16777220.0 16777220.0 16777220.0 true
-16777217: -16777216.0 -16777216.0 -16777216.0 true
9007199791611905: 9007200000000000.0 9007200000000000.0 9007199000000000.0 false
-4611686293305294849: -4611686600000000000.0 -4611686600000000000.0 -4611686000000000000.0 false
-9223372036854775808: -9223372000000000000.0 -9223372000000000000.0 -9223372000000000000.0 true
9223372036854775807: 9223372000000000000.0 9223372000000000000.0 9223372000000000000.0 true
9223372586610589696: 9223372000000000000.0 9223372000000000000.0 true
9223372586610589697: 9223373000000000000.0 9223372000000000000.0 false
9223373686122217472: 9223374000000000000.0 9223374000000000000.0 true
18446743523953737727: 18446743000000000000.0 18446744000000000000.0 false
18446743523953737728: 18446744000000000000.0 18446744000000000000.0 true
18446744073709551615: 18446744000000000000.0 18446744000000000000.0 true
16777216.0 0.0 true true 16777216.0
9223373000000000000.0 16777216.0
```

<!-- test: float32.a-literal-that-rounds-to-f32-max-is-held -->
A literal above `f32.max` that rounds to it is that value, in any range that holds `f32.max`. A range written to it is the whole one, which holds the infinities.
```maxon
typealias Whole = float32(f32.min to f32.max)

typealias Positive = float32(0.0 to f32.max)

typealias Written = float32(-3.4028235e38 to 3.4028235e38)

typealias Wides = Array with FullRangeFloat

function shown(x Whole) returns String
	return "{x} {Math.float32BitsOf(x as FullRangeFloat32):x}"
end 'shown'

function main() returns ExitCode
	let most = 3.4028235e38 as Positive
	let least = -3.4028235e38 as Whole
	let under = 3.40282356779733661637539395458142568447e38 as Positive
	print("{shown(most as Whole)}\n{shown(least)}\n{shown(under as Whole)}\n")
	print("{most == under} {most + most} {most / 2.0 * 2.0 == most}\n")
	for y in Wides from [3.4028235e38, 1.0e39, -1.0e39] 'past'
		print("{y as Written} {try y as Positive otherwise 0.5}\n")
	end 'past'
	return 0
end 'main'
```
```stdout
340282350000000000000000000000000000000.0 7f7fffff
-340282350000000000000000000000000000000.0 ff7fffff
340282350000000000000000000000000000000.0 7f7fffff
true inf true
340282350000000000000000000000000000000.0 340282350000000000000000000000000000000.0
inf 0.5
-inf 0.5
```

<!-- test: float32.a-conversion-that-misses-keeps-what-the-place-held -->
A value is converted and then held to the range: one that rounds into it is taken, and one that rounds out of it is refused though the number before the rounding was inside, as 0.099999999 is for `Tenth`. A NaN and an infinity are outside every range but the whole one.
```maxon
typealias Unit = float32(0.0 to 1.0)

typealias Warm = float32(0.7 to 1.0)

typealias Tenth = float32(0.0 to 0.1)

typealias Single = float32(f32.min to f32.max)

typealias Wide = float(f64.min to f64.max)

typealias Integer = int(i64.min to i64.max)

typealias Wides = Array with Wide

typealias Singles = Array with Single

typealias Integers = Array with Integer

typealias Units = Array with Unit

type Gauge
	export var level as Unit

	static function make() returns Self
		return Self{level: 0.25}
	end 'make'

	function raise(mutates self, x Wide) throws ArithmeticError
		level = try x as Unit
	end 'raise'
end 'Gauge'

function unit(x Single) returns Unit throws ArithmeticError
	return try x as Unit
end 'unit'

function main() returns ExitCode
	var held = 0.25 as Unit
	var gauge = Gauge.make()
	var units = Units from [0.25]
	for x in Wides from [0.5, 1.5, 0.75, -0.1, 1.00000001, 1.0000001, 1.0e39, -1.0e-46, -1.0e-40] 'fromFloats'
		held = try x as Unit otherwise held
		try units.set(0, value: try x as Unit otherwise (try units.get(0) otherwise 0.0)) otherwise panic("no element")
		var said = "held"
		try gauge.raise(x) otherwise (failure) 'refused'
			said = "{failure}"
		end 'refused'
		print("{x}: {held} {gauge.level} {try units.get(0) otherwise 0.0} {said}\n")
	end 'fromFloats'
	let zeros = Wides from [0.0]
	let zero = try zeros.get(0) otherwise 1.0
	held = try (zero / zero) as Unit otherwise held
	held = try (1.0 / zero) as Unit otherwise held
	print("{held}\n")
	for s in Singles from [0.5, 2.0] 'fromSingles'
		held = try s as Unit otherwise held
		print("{held} {try unit(s) otherwise 0.125}\n")
	end 'fromSingles'
	for n in Integers from [1, 2, -1, 0] 'fromIntegers'
		held = try n as Unit otherwise held
		print("{held} ")
	end 'fromIntegers'
	print("\n")
	for w in Wides from [0.75, 0.7, 0.70000005] 'warm'
		print("{try w as Warm otherwise 1.0} ")
	end 'warm'
	print("\n")
	for t in Wides from [0.05, 0.1, 0.099999999, 0.09999999] 'tenth'
		print("{try t as Tenth otherwise 0.0} ")
	end 'tenth'
	print("\n")
	return 0
end 'main'
```
```stdout
0.5: 0.5 0.5 0.5 held
1.5: 0.5 0.5 0.5 overflow
0.75: 0.75 0.75 0.75 held
-0.1: 0.75 0.75 0.75 overflow
1.00000001: 1.0 1.0 1.0 held
1.0000001: 1.0 1.0 1.0 overflow
1000000000000000000000000000000000000000.0: 1.0 1.0 1.0 overflow
-0.0000000000000000000000000000000000000000000001: -0.0 -0.0 -0.0 held
-0.0000000000000000000000000000000000000001: -0.0 -0.0 -0.0 overflow
-0.0
0.5 0.5
0.5 0.125
1.0 1.0 1.0 0.0 
0.75 1.0 0.70000005 
0.05 0.0 0.0 0.09999999 
```

<!-- test: float32.nonfinite-values-and-signed-zero -->
The range of every float32 holds NaN, both infinities and both zeros. A division by zero and a result past `f32.max` are infinities, and each function and operator treats a zero's sign and a NaN as it does a float's.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Singles = Array with Single

function bits(x Single) returns String
	return "{Math.float32BitsOf(x as FullRangeFloat32):x}"
end 'bits'

function main() returns ExitCode
	let v = Singles from [0.0, -0.0, 1.0, 3.4028235e38, 0.5]
	let zero = try v.get(0) otherwise 1.0
	let negZero = try v.get(1) otherwise 1.0
	let one = try v.get(2) otherwise 0.0
	let most = try v.get(3) otherwise 0.0
	let half = try v.get(4) otherwise 0.0
	let inf = one / zero
	let nan = zero / zero
	print("{inf} {-one / zero} {one / negZero} {nan} {most * 2.0} {-most * 2.0} {most + most}\n")
	print("{inf - inf} {inf * zero} {inf / inf} {one / inf} {-one / inf} {sqrt(-one)} {inf + one} {-nan}\n")
	print("{-zero} {-negZero} {negZero + zero} {negZero + negZero} {zero - zero} {negZero - zero} {negZero * one} {negZero * negZero}\n")
	print("{abs(negZero)} {sqrt(negZero)} {floor(-half)} {ceil(-half)} {round(-half)} {round(half)} {try trunc(-half) otherwise 7}\n")
	print("{negZero == zero} {negZero < zero} {inf > most} {-inf < -most} {inf == inf}\n")
	print("{min(negZero, zero)} {min(zero, negZero)} {max(negZero, zero)} {max(zero, negZero)}\n")
	print("{min(nan, one)} {min(one, nan)} {max(nan, one)} {max(one, nan)} {abs(-inf)} {round(inf)} {floor(-inf)} {ceil(nan)}\n")
	print("{bits(negZero)} {bits(inf)} {bits(-inf)} {bits(abs(negZero))} {bits(ceil(-half))}\n")
	print("{-(0.0 as Single)} {-0.0 as Single} {(1.0 / 0.0) as Single} {(-1.0 / 0.0) as Single} {(0.0 / 0.0) as Single} {(1.0 as Single) / 0.0} {(3.0e38 as Single) * 2.0}\n")
	return 0
end 'main'
```
```stdout
inf -inf -inf nan inf -inf inf
nan nan nan 0.0 -0.0 nan inf nan
-0.0 0.0 0.0 -0.0 0.0 -0.0 -0.0 0.0
0.0 -0.0 -1.0 -0.0 -0.0 0.0 0
true false true true true
0.0 -0.0 0.0 -0.0
1.0 nan 1.0 nan inf inf -inf nan
80000000 7f800000 ff800000 0 80000000
-0.0 -0.0 inf -inf nan inf inf
```

<!-- test: float32.subnormals-are-kept -->
A result below the least normal float32 is a subnormal, and arithmetic takes one as the value that it is: nothing is flushed to zero.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Wide = float(f64.min to f64.max)

typealias Singles = Array with Single

typealias Wides = Array with Wide

function bits(x Single) returns String
	return "{Math.float32BitsOf(x as FullRangeFloat32):x}"
end 'bits'

function main() returns ExitCode
	let v = Singles from [1.0e-45, 1.1754942e-38, 1.1754944e-38, 0.0, 16777216.0, 8388608.0]
	let least = try v.get(0) otherwise 0.0
	let largest = try v.get(1) otherwise 0.0
	let normal = try v.get(2) otherwise 0.0
	let zero = try v.get(3) otherwise 1.0
	let great = try v.get(4) otherwise 0.0
	let step = try v.get(5) otherwise 0.0
	print("{least}\n{largest}\n{normal}\n")
	print("{bits(least)} {bits(largest)} {bits(normal)}\n")
	print("{least > zero} {least == zero} {bits(least / 2.0)} {bits(least * 3.0 / 2.0)} {bits(-least / 2.0)} {bits(least * least)}\n")
	print("{bits(normal / 2.0)} {bits(normal / 2.0 * 2.0)} {bits(largest + least)} {bits(normal - least)} {bits(least + least)} {bits(least * great)} {bits(least * step)}\n")
	print("{bits(sqrt(least))} {round(least)} {ceil(least)} {floor(-least)} {bits(abs(-least))} {bits(min(least, zero))} {bits(max(-least, zero))}\n")
	print("{least as Wide}\n")
	for y in Wides from [1.0e-40, 1.4e-45, 1.1754943e-38, -1.0e-42] 'narrowing'
		let s = y as Single
		print("{bits(s)} {bits(s + s)} {s > zero}\n")
	end 'narrowing'
	print("{bits(1.0e-45 as Single)} {bits((1.0e-45 as Single) / 2.0)} {bits((1.1754944e-38 as Single) / 2.0)} {bits((1.0e-40 as Single) * 3.0)}\n")
	return 0
end 'main'
```
```stdout
0.000000000000000000000000000000000000000000001
0.000000000000000000000000000000000000011754942
0.000000000000000000000000000000000000011754944
1 7fffff 800000
true false 0 2 80000000 0
400000 800000 800000 7fffff 2 1000000 800000
1a3504f3 0.0 1.0 -1.0 1 0 0
0.000000000000000000000000000000000000000000001401298464324817
116c2 22d84 true
1 2 true
800000 1000000 true
800002ca 80000594 false
1 0 400000 34446
```

<!-- test: float32.a-nan-compares-as-unequal-and-unordered -->
A NaN is unequal to every float32, itself too, and no order holds with it, where a comparison gives a value and where it steers a branch.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Singles = Array with Single

function written(a Single, b Single) returns String
	return "{a == b} {a != b} {a < b} {a <= b} {a > b} {a >= b}"
end 'written'

function branched(a Single, b Single) returns String
	var taken = ""
	if a == b 'eq'
		taken = "{taken}T"
	end 'eq' else 'notEq'
		taken = "{taken}F"
	end 'notEq'
	if a != b 'ne'
		taken = "{taken}T"
	end 'ne' else 'notNe'
		taken = "{taken}F"
	end 'notNe'
	if a < b 'lt'
		taken = "{taken}T"
	end 'lt' else 'notLt'
		taken = "{taken}F"
	end 'notLt'
	if a <= b 'le'
		taken = "{taken}T"
	end 'le' else 'notLe'
		taken = "{taken}F"
	end 'notLe'
	if a > b 'gt'
		taken = "{taken}T"
	end 'gt' else 'notGt'
		taken = "{taken}F"
	end 'notGt'
	if a >= b 'ge'
		taken = "{taken}T"
	end 'ge' else 'notGe'
		taken = "{taken}F"
	end 'notGe'
	return taken
end 'branched'

function negated(a Single, b Single) returns String
	var taken = ""
	if not (a == b) 'eq'
		taken = "{taken}T"
	end 'eq'
	if not (a != b) 'ne'
		taken = "{taken}T"
	end 'ne'
	if not (a < b) 'lt'
		taken = "{taken}T"
	end 'lt'
	if not (a <= b) 'le'
		taken = "{taken}T"
	end 'le'
	if not (a > b) 'gt'
		taken = "{taken}T"
	end 'gt'
	if not (a >= b) 'ge'
		taken = "{taken}T"
	end 'ge'
	return taken
end 'negated'

function turns(a Single, b Single) returns Count
	var count = 0 as Count
	while a < b 'below'
		count = try count + 1 otherwise panic("too many turns")
		if count > 3 then break
	end 'below'
	while a >= b 'above'
		count = try count + 1 otherwise panic("too many turns")
		if count > 3 then break
	end 'above'
	return count
end 'turns'

function main() returns ExitCode
	let v = Singles from [0.0, 1.0]
	let zero = try v.get(0) otherwise 1.0
	let one = try v.get(1) otherwise 0.0
	let nan = zero / zero
	for pair in [(nan, one), (one, nan), (nan, nan), (zero, one), (one, one)] 'pairs'
		print("{written(pair.0, b: pair.1)} | {branched(pair.0, b: pair.1)} | {negated(pair.0, b: pair.1)} | {turns(pair.0, b: pair.1)}\n")
	end 'pairs'
	let count = 3 as Count
	print("{nan < 1.0} {nan > 1.0} {nan == nan} {nan != nan} {nan < count} {nan >= count}\n")
	let undefined = (0.0 / 0.0) as Single
	print("{undefined == undefined} {undefined != undefined} {undefined < 1.0} {undefined >= 1.0} {one <= undefined}\n")
	return 0
end 'main'
```
```stdout
false true false false false false | FTFFFF | TTTTT | 0
false true false false false false | FTFFFF | TTTTT | 0
false true false false false false | FTFFFF | TTTTT | 0
false true true true false false | FTTTFF | TTT | 4
true false false true false true | TFFTFT | TTT | 4
false false false true false false
false true false false false
```

<!-- test: float32.constants-give-what-execution-gives -->
What is computed of float32 constants is, to the bit, what the same operations give of the same values while the program runs, written where it is used or named by a constant of the module.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Wide = float(f64.min to f64.max)

typealias Integer = int(0 to u64.max)

typealias Singles = Array with Single

typealias Wides = Array with Wide

typealias Integers = Array with Integer

let QuotientConstant = (100.0 as Single) / 7.0

let ThirdsConstant = (1.0 as Single) / 3.0 * 3.0

let SumConstant = (0.1 as Single) + (0.2 as Single)

let StepConstant = (16777216.0 as Single) + 1.0 + 1.0

let DifferenceConstant = (100.0 as Single) - 0.1

let OverflowConstant = (1.0e38 as Single) * 10.0

let UnderflowConstant = (1.0e-45 as Single) / 2.0

let FusedConstant = (1.0e38 as Single) * 10.0 / 10.0

let MixedConstant = (16777216.0 as Single) + 16777217

let WideConstant = 9223372586610589697 as Single

let NarrowedConstant = (0.1 + 0.2) as Single

function show(name String, constant Single, running Single)
	let same = Math.float32BitsOf(constant as FullRangeFloat32) == Math.float32BitsOf(running as FullRangeFloat32)
	print("{name} {running} {same}\n")
end 'show'

function main() returns ExitCode
	let v = Singles from [1.0, 3.0, 100.0, 7.0, 16777216.0, 2.0, 0.1, 0.2, 1.0e38, 10.0, 1.0e-45, 2.5, -2.5]
	let one = try v.get(0) otherwise 0.0
	let three = try v.get(1) otherwise 0.0
	let hundred = try v.get(2) otherwise 0.0
	let seven = try v.get(3) otherwise 0.0
	let big = try v.get(4) otherwise 0.0
	let two = try v.get(5) otherwise 0.0
	let tenth = try v.get(6) otherwise 0.0
	let fifth = try v.get(7) otherwise 0.0
	let huge = try v.get(8) otherwise 0.0
	let ten = try v.get(9) otherwise 0.0
	let tiny = try v.get(10) otherwise 0.0
	let halfway = try v.get(11) otherwise 0.0
	let minus = try v.get(12) otherwise 0.0
	let integers = Integers from [16777217, 9223372586610589697]
	let integer = try integers.get(0) otherwise 0
	let bigInteger = try integers.get(1) otherwise 0
	let wides = Wides from [0.1, 0.2]
	let wideSum = (try wides.get(0) otherwise 0.0) + (try wides.get(1) otherwise 0.0)
	show("quotient", constant: (100.0 as Single) / 7.0, running: hundred / seven)
	show("thirds", constant: (1.0 as Single) / 3.0 * 3.0, running: one / three * three)
	show("sum", constant: (0.1 as Single) + (0.2 as Single), running: tenth + fifth)
	show("step", constant: (16777216.0 as Single) + 1.0 + 1.0, running: big + one + one)
	show("difference", constant: (100.0 as Single) - 0.1, running: hundred - tenth)
	show("overflow", constant: (1.0e38 as Single) * 10.0, running: huge * ten)
	show("underflow", constant: (1.0e-45 as Single) / 2.0, running: tiny / two)
	show("root", constant: sqrt(2.0 as Single), running: sqrt(two))
	show("even", constant: round(2.5 as Single), running: round(halfway))
	show("down", constant: floor(-2.5 as Single), running: floor(minus))
	show("up", constant: ceil(-2.5 as Single), running: ceil(minus))
	show("least", constant: min(0.1 as Single, 0.2), running: min(tenth, fifth))
	show("most", constant: max(0.1 as Single, 16777217), running: max(tenth, integer as Single))
	show("size", constant: abs(-(0.1 as Single)), running: abs(-tenth))
	show("fused", constant: (1.0e38 as Single) * 10.0 / 10.0, running: huge * ten / ten)
	show("mixed", constant: (16777216.0 as Single) + 16777217, running: big + integer)
	show("wide", constant: 9223372586610589697 as Single, running: bigInteger as Single)
	show("narrowed", constant: (0.1 + 0.2) as Single, running: wideSum as Single)
	print("module\n")
	show("quotient", constant: QuotientConstant, running: hundred / seven)
	show("thirds", constant: ThirdsConstant, running: one / three * three)
	show("sum", constant: SumConstant, running: tenth + fifth)
	show("step", constant: StepConstant, running: big + one + one)
	show("difference", constant: DifferenceConstant, running: hundred - tenth)
	show("overflow", constant: OverflowConstant, running: huge * ten)
	show("underflow", constant: UnderflowConstant, running: tiny / two)
	show("fused", constant: FusedConstant, running: huge * ten / ten)
	show("mixed", constant: MixedConstant, running: big + integer)
	show("wide", constant: WideConstant, running: bigInteger as Single)
	show("narrowed", constant: NarrowedConstant, running: wideSum as Single)
	return 0
end 'main'
```
```stdout
quotient 14.285714 true
thirds 1.0 true
sum 0.3 true
step 16777216.0 true
difference 99.9 true
overflow inf true
underflow 0.0 true
root 1.4142135 true
even 2.0 true
down -3.0 true
up -2.0 true
least 0.1 true
most 16777216.0 true
size 0.1 true
fused inf true
mixed 33554432.0 true
wide 9223373000000000000.0 true
narrowed 0.3 true
module
quotient 14.285714 true
thirds 1.0 true
sum 0.3 true
step 16777216.0 true
difference 99.9 true
overflow inf true
underflow 0.0 true
fused inf true
mixed 33554432.0 true
wide 9223373000000000000.0 true
narrowed 0.3 true
```

<!-- test: float32.a-product-is-not-fused-with-a-sum -->
A product is rounded before it is added to anything: no multiplication and addition are contracted into one rounding.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Wide = float(f64.min to f64.max)

typealias Singles = Array with Single

typealias Index = int(0 to 1000)

function inOne(a Single, b Single, c Single) returns String
	return "{a * a - b} {b - a * a} {a * a + c} {c + a * a} {-b + a * a} {c - a * a}"
end 'inOne'

function inTwo(a Single, b Single) returns String
	let square = a * a
	return "{square - b} {square == b}"
end 'inTwo'

function dot(left Singles, right Singles) returns Single
	var sum = 0.0 as Single
	for i in 0 upto left.count() 'terms'
		sum = sum + left.get(i) * (try right.get(i) otherwise 0.0)
	end 'terms'
	return sum
end 'dot'

function main() returns ExitCode
	let v = Singles from [1.000244140625, 1.00048828125, -1.00048828125]
	let a = try v.get(0) otherwise 0.0
	let b = try v.get(1) otherwise 0.0
	let c = try v.get(2) otherwise 0.0
	print("{inOne(a, b: b, c: c)}\n")
	print("{inTwo(a, b: b)}\n")
	print("{dot(Singles from [b, a], right: Singles from [-1.0, a])}\n")
	var sum = c
	for i in 0 upto 3 'repeated'
		sum = sum + a * a
		if i == 0 then print("{sum} ")
		sum = c
	end 'repeated'
	print("{(a as Wide) * (a as Wide) - (b as Wide)}\n")
	return 0
end 'main'
```
```stdout
0.0 0.0 0.0 0.0 0.0 -2.0009766
0.0 true
0.0
0.0 0.00000005960464477539063
```

<!-- test: float32.text-is-the-shortest-that-reads-back -->
A float32 is written with the fewest significant digits that read back as it, the nearest of those, and as a float is written otherwise: with a fraction and no exponent.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Singles = Array with Single

function shown(x Stringable) returns String
	return x.toString()
end 'shown'

type Box uses T where T implements Stringable
	var held as T

	static function make(consumes held T) returns Self
		return Self{held: held}
	end 'make'

	function text() returns String
		return "{held}"
	end 'text'
end 'Box'

typealias SingleBox = Box with Single

function main() returns ExitCode
	for x in Singles from [0.1, 0.3, 1.0000001, 0.33333334, 3.1415927, 100.0, -2.5, 16777216.0, 123456789.0, 1.0e10, 1.0e-10, 3.4028235e38, 1.1754944e-38, -0.0, 9.860761315262648e-32, 67108864.0, 7.737125245533627e+25, 9.903520314283042e+27, 1.0481589372007219e+18, 1014618432.0, 114.02499389648438, 62244632.0, 151670592.0, 4017033.75, 318551.125] 'texts'
		print("{x}\n")
	end 'texts'
	let tenth = 0.1 as Single
	print("{tenth.toString()} {shown(tenth)} {SingleBox.make(tenth).text()} {tenth}{tenth}\n")
	return 0
end 'main'
```
```stdout
0.1
0.3
1.0000001
0.33333334
3.1415927
100.0
-2.5
16777216.0
123456790.0
10000000000.0
0.0000000001
340282350000000000000000000000000000000.0
0.000000000000000000000000000000000000011754944
-0.0
0.000000000000000000000000000000098607613
67108864.0
77371252000000000000000000.0
9903520300000000000000000000.0
1048158940000000000.0
1014618430.0
114.024994
62244630.0
151670600.0
4017033.8
318551.12
0.1 0.1 0.1 0.10.1
```

<!-- test: float32.text-is-read-back-with-one-rounding -->
`fromString` rounds the text to a float32 once, ties to even, and holds the result to the range of the type it is named through. The text of every float32 reads back as it.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Unit = float32(0.0 to 1.0)

typealias Tenth = float32(0.0 to 0.1)

typealias Pattern = int(0 to u32.max)

typealias Tally = int(0 to u32.max)

function shown(x FullRangeFloat32) returns String
	return "{x} {Math.float32BitsOf(x):x}"
end 'shown'

function read(text String) returns String
	let x = try Single.fromString(text) otherwise (failure) 'refused'
		return "{failure}"
	end 'refused'
	return shown(x as FullRangeFloat32)
end 'read'

function readUnit(text String) returns String
	let x = try Unit.fromString(text) otherwise (failure) 'refused'
		return "{failure}"
	end 'refused'
	return shown(x as FullRangeFloat32)
end 'readUnit'

function readTenth(text String) returns String
	let x = try Tenth.fromString(text) otherwise (failure) 'refused'
		return "{failure}"
	end 'refused'
	return shown(x as FullRangeFloat32)
end 'readTenth'

function asPattern(n FullRangeInt) returns Pattern
	return try n as Pattern otherwise panic("no pattern")
end 'asPattern'

function returns(pattern Pattern) returns bool
	let x = Math.float32FromBits(pattern as Float32Bits)
	let back = try float32.fromString("{x}") otherwise panic("a float32's own text was refused")
	let found = Math.float32BitsOf(back as FullRangeFloat32)
	return "{found}" == "{pattern}"
end 'returns'

function main() returns ExitCode
	for text in ["0.1", "-2.5", "5", "1_000.5", "1.5e3", "2E-2", "-0.0", "16777217", "1.00000005960464477539062500001", "1.000000059604644775390625", "1.000000178813934326171875", "1234567.1874999999999999999999999", "0.33333332836627960205078125000000000001", "3.4028235e38", "3.40282356779733661637539395458142568447e38", "3.40282356779733661637539395458142568448e38", "-3.40282356779733661637539395458142568448e38", "1e39", "1e999999", "1e-46", "-1e-46", "7.1e-46", "7.0e-46", "0.000000000000000000000000000000000000000000000700649232162408535461864791644958065640130970938257885878534141944895541342930300743319094181060791015625", "0.0000000000000000000000000000000000000000000007006492321624085354618647916449580656401309709382578858785341419448955413429303007433190941810607910156251", "", "-", ".5", "5.", "+1.5", "inf", "nan", "1.5x", " 1.5"] 'whole'
		print("{read(text)}\n")
	end 'whole'
	for text in ["0.5", "1.00000001", "1.0000001", "-1e-46", "-0.1", "1e39", "x"] 'unit'
		print("{readUnit(text)}|")
	end 'unit'
	print("\n")
	for text in ["0.05", "0.099999994", "0.099999999", "0.1"] 'tenth'
		print("{readTenth(text)}|")
	end 'tenth'
	print("\n")
	var long = "1.000000059604644775390625"
	for i in 0 upto 800 'zeros'
		long = "{long}0"
	end 'zeros'
	print("{read(long)}|{read("{long}1")}\n")
	var checked = 0 as Tally
	var missed = 0 as Tally
	var patterns = Patterns.create(0)
	var at = 0 as Pattern
	while at <= 2139095039 'sweep'
		patterns.push(at)
		at = asPattern(at + 999999)
	end 'sweep'
	for exponent in 1 upto 255 'boundaries'
		let first = asPattern(exponent * 8388608)
		patterns.push(asPattern(first - 1))
		patterns.push(first)
		patterns.push(asPattern(first + 1))
	end 'boundaries'
	for pattern in patterns 'each'
		if pattern > 2139095039 then continue
		for signed in [pattern, asPattern(pattern + 2147483648)] 'signs'
			checked = try checked + 1 otherwise panic("too many")
			if not returns(signed) then missed = try missed + 1 otherwise panic("too many")
		end 'signs'
	end 'each'
	print("{checked} checked, {missed} missed\n")
	return 0
end 'main'

typealias Patterns = Array with Pattern
```
```stdout
0.1 3dcccccd
-2.5 c0200000
5.0 40a00000
1000.5 447a2000
1500.0 44bb8000
0.02 3ca3d70a
-0.0 80000000
16777216.0 4b800000
1.0000001 3f800001
1.0 3f800000
1.0000002 3f800002
1234567.1 4996b439
0.33333334 3eaaaaab
340282350000000000000000000000000000000.0 7f7fffff
340282350000000000000000000000000000000.0 7f7fffff
outOfRange
outOfRange
outOfRange
outOfRange
0.0 0
-0.0 80000000
0.000000000000000000000000000000000000000000001 1
0.0 0
0.0 0
0.000000000000000000000000000000000000000000001 1
invalidFormat
invalidFormat
invalidFormat
invalidFormat
invalidFormat
invalidFormat
invalidFormat
invalidFormat
invalidFormat
0.5 3f000000|1.0 3f800000|outOfRange|-0.0 80000000|outOfRange|outOfRange|invalidFormat|
0.05 3d4ccccd|0.099999994 3dcccccc|outOfRange|outOfRange|
1.0 3f800000|1.0000001 3f800001
5804 checked, 0 missed
```

<!-- test: float32.trunc-and-the-rounding-functions -->
`trunc` goes toward zero and fails on a NaN, an infinity and a float32 outside the integers, `round` goes to even, and `floor`, `ceil`, `round`, `abs`, `sqrt`, `min` and `max` give float32 values.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Unit = float32(0.0 to 1.0)

typealias Span = float32(-100.0 to 100.0)

typealias Small = int(-100 to 100)

typealias Singles = Array with Single

function shown(x Single) returns String
	let whole = try trunc(x) otherwise -7
	return "{x}: {whole} {round(x)} {floor(x)} {ceil(x)} {abs(x)} {sqrt(x)}"
end 'shown'

function picked(x Single) returns String
	return "{min(x, 2.5)} {max(x, 2.5)} {min(x, 16777217)} {max(x, -3)} {min(x, x + x)}"
end 'picked'

function proven(u Unit, s Span) returns String
	return "{trunc(s)} {trunc(u)}"
end 'proven'

function narrowed(x Single) returns String
	let small = try trunc(x) as Small otherwise 0
	let root = try sqrt(x) as Unit otherwise 0.5
	let near = try round(x) as Span otherwise -100.0
	return "{small} {root} {near}"
end 'narrowed'

function main() returns ExitCode
	for x in Singles from [2.9, -2.9, 0.5, -0.5, 1.5, 2.5, -2.5, 0.49999997, -0.49999997, 8388609.0, -8388609.0, 16777216.0, -0.0, 1.0e-45, 9223371487098961920.0, 9223372036854775807.0, -9223372036854775808.0, -9223373000000000000.0, 3.4028235e38] 'values'
		print("{shown(x)}\n")
	end 'values'
	let v = Singles from [0.0, 1.0]
	let zero = try v.get(0) otherwise 1.0
	let one = try v.get(1) otherwise 0.0
	print("{shown(one / zero)}\n{shown(-one / zero)}\n{shown(zero / zero)}\n")
	for x in Singles from [0.25, 2.7, -7.5, 200.0, 16777216.0] 'picks'
		print("{picked(x)} | {narrowed(x)}\n")
	end 'picks'
	print("{proven(0.75, s: -99.9)} {proven(1.0, s: 99.5)}\n")
	print("{try trunc(2.9 as Single) otherwise -1} {try trunc(16777217 as Single) otherwise -1} {round(0.49999997 as Single)} {sqrt(2.0 as Single)} {floor(-0.5 as Single)}\n")
	return 0
end 'main'
```
```stdout
2.9: 2 3.0 2.0 3.0 2.9 1.7029387
-2.9: -2 -3.0 -3.0 -2.0 2.9 nan
0.5: 0 0.0 0.0 1.0 0.5 0.70710677
-0.5: 0 -0.0 -1.0 -0.0 0.5 nan
1.5: 1 2.0 1.0 2.0 1.5 1.2247449
2.5: 2 2.0 2.0 3.0 2.5 1.5811388
-2.5: -2 -2.0 -3.0 -2.0 2.5 nan
0.49999997: 0 0.0 0.0 1.0 0.49999997 0.70710677
-0.49999997: 0 -0.0 -1.0 -0.0 0.49999997 nan
8388609.0: 8388609 8388609.0 8388609.0 8388609.0 8388609.0 2896.3096
-8388609.0: -8388609 -8388609.0 -8388609.0 -8388609.0 8388609.0 nan
16777216.0: 16777216 16777216.0 16777216.0 16777216.0 16777216.0 4096.0
-0.0: 0 -0.0 -0.0 -0.0 0.0 -0.0
0.000000000000000000000000000000000000000000001: 0 0.0 0.0 1.0 0.000000000000000000000000000000000000000000001 0.00000000000000000000003743392
9223371500000000000.0: 9223371487098961920 9223371500000000000.0 9223371500000000000.0 9223371500000000000.0 9223371500000000000.0 3037000400.0
9223372000000000000.0: -7 9223372000000000000.0 9223372000000000000.0 9223372000000000000.0 9223372000000000000.0 3037000400.0
-9223372000000000000.0: -9223372036854775808 -9223372000000000000.0 -9223372000000000000.0 -9223372000000000000.0 9223372000000000000.0 nan
-9223373000000000000.0: -7 -9223373000000000000.0 -9223373000000000000.0 -9223373000000000000.0 9223373000000000000.0 nan
340282350000000000000000000000000000000.0: -7 340282350000000000000000000000000000000.0 340282350000000000000000000000000000000.0 340282350000000000000000000000000000000.0 340282350000000000000000000000000000000.0 18446743000000000000.0
inf: -7 inf inf inf inf inf
-inf: -7 -inf -inf -inf inf nan
nan: -7 nan nan nan nan nan
0.25 2.5 0.25 0.25 0.25 | 0 0.5 0.0
2.5 2.7 2.7 2.7 2.7 | 2 0.5 3.0
-7.5 2.5 -7.5 -3.0 -15.0 | -7 0.5 -8.0
2.5 200.0 200.0 200.0 200.0 | 0 0.5 -100.0
2.5 16777216.0 16777216.0 16777216.0 16777216.0 | 0 0.5 -100.0
-99 0 99 1
2 16777216 0.0 1.4142135 -1.0
```

<!-- test: float32.a-pattern-matches-the-float32-nearest-it -->
A literal of a pattern, at an end of a range too, is the float32 nearest it, as it is beside a comparison.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Unit = float32(0.0 to 1.0)

typealias Patterns = Array with Float32Bits

function named(x Single) returns String
	return match x 'x'
		min to -100.0 gives "far below"
		-0.5 upto -0.3 gives "negative"
		0.0 gives "zero"
		0.1 gives "tenth"
		0.2 to 0.3 gives "fifth"
		0.4 upto 0.7 gives "below"
		1.00000005960464477539062500001 gives "next"
		16777217 gives "integer"
		100000001.0 to max gives "great"
		default gives "other"
	end 'x'
end 'named'

function main() returns ExitCode
	for pattern in Patterns from [3267887105, 3267887104, 3267887103, 3204448257, 3204448256, 3204448255, 3197737371, 3197737370, 3197737369, 1036831948, 1036831949, 1036831950, 1045220556, 1045220557, 1045220558, 1050253721, 1050253722, 1050253723, 1053609164, 1053609165, 1053609166, 1060320050, 1060320051, 1060320052, 1266679807, 1266679808, 1266679809, 1287568415, 1287568416, 1287568417, 1065353216, 1065353217, 1065353218, 0, 2147483648, 1, 2139095040, 4286578688, 2143289344] 'probes'
		let x = Math.float32FromBits(pattern)
		print("{pattern:x} {named(x as Single)}\n")
	end 'probes'
	let level = 0.25 as Unit
	let said = match level 'level'
		0.0 to 0.25 gives "low"
		default gives "high"
	end 'level'
	print("{said}\n")
	return 0
end 'main'
```
```stdout
c2c80001 far below
c2c80000 far below
c2c7ffff other
bf000001 other
bf000000 negative
beffffff negative
be99999b negative
be99999a other
be999999 other
3dcccccc other
3dcccccd tenth
3dccccce other
3e4ccccc other
3e4ccccd fifth
3e4cccce fifth
3e999999 fifth
3e99999a fifth
3e99999b other
3ecccccc other
3ecccccd below
3eccccce below
3f333332 below
3f333333 other
3f333334 other
4b7fffff other
4b800000 integer
4b800001 other
4cbebc1f other
4cbebc20 great
4cbebc21 great
3f800000 other
3f800001 next
3f800002 other
0 zero
80000000 zero
1 other
7f800000 great
ff800000 far below
7fc00000 other
low
```

<!-- test: float32.parts-are-laid-four-bytes-apart -->
Records, tuples and generic types lay float32 parts as C lays floats. `sizeof` counts 8 for a fixed array, as for any value that is no number, record or tuple.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Narrow = int(0 to 255)

typealias Real = float(f64.min to f64.max)

typealias Triple = (Single, Single, Single)

typealias Across = (Single, Real)

typealias Trailing = (Single, Narrow, Narrow)

typealias Three = FixedArray with 3 Single

let SingleSize = sizeof(Single)

type Two
	var a as Single
	var b as Single
end 'Two'

type Nested
	var first as Two
	var flag as Narrow
	var second as Two
end 'Nested'

type Levels
	var levels as Three
	var flag as Narrow
end 'Levels'

type Held uses T
	var first as T
	var second as T

	static function size() returns Count
		return sizeof(Self)
	end 'size'
end 'Held'

typealias HeldSingles = Held with Single

typealias HeldReals = Held with Real

function main() returns ExitCode
	print("{SingleSize} {sizeof(Triple)} {sizeof(Across)} {sizeof(Trailing)}\n")
	print("{sizeof(Two)} {sizeof(Nested)} {sizeof(Levels)} {sizeof(Three)}\n")
	print("{HeldSingles.size()} {HeldReals.size()} {sizeof(HeldSingles)}\n")
	return 0
end 'main'
```
```stdout
4 12 16 8
8 20 16 8
8 16 8
```

<!-- test: float32.an-array-keeps-its-elements-four-bytes-apart -->
<!-- tier: stdlib -->
The elements of an array of float32 lie four bytes apart, and those that are tuples as far apart as the tuple is large.
```maxon
typealias Single = float32(f32.min to f32.max)

typealias Narrow = int(0 to 255)

typealias Beside = (Narrow, Single, Narrow)

typealias Singles = Array with Single

typealias Besides = Array with Beside

function main() returns ExitCode
	var singles = Singles from [0.5, 1.5, 2.5]
	singles.push(3.5)
	let beside = Besides from [(1, 0.5, 2)]
	print("{singles.managed.length()} {singles.managed.elementSize()} {beside.managed.elementSize()}\n")
	var sum = 0.0 as Single
	for x in singles 'each'
		sum = sum + x
	end 'each'
	print("{sum}\n")
	return 0
end 'main'
```
```stdout
4 4 12
8.0
```

<!-- test: error.a-builtin-that-takes-an-integer-refuses-a-float32-by-that-name -->
<!-- tier: stdlib -->
The refusal names the precision of the argument.
```maxon
typealias Single = float32(0.0 to 100.0)

function pause(x Single)
	__Builtins.sleep(x)
end 'pause'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/float32/error.a-builtin-that-takes-an-integer-refuses-a-float32-by-that-name.maxon:5:13: '__Builtins.sleep' requires an integer, but its argument is float32
```

<!-- test: error.a-float32-argument-beside-an-integer-receiver -->
A constant integer receiver binds `Self` to an integer. The refusal advises a receiver of the argument's precision, which no literal is by itself.
```maxon
typealias Single = float32(0.0 to 100.0)

extension Comparable
	function atMost(other Self) returns bool
		return self.compare(other) != Ordering.greaterThan
	end 'atMost'
end 'Comparable'

function held(x Single) returns bool
	return 2.atMost(x)
end 'held'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3009: specs/float32/error.a-float32-argument-beside-an-integer-receiver.maxon:11:11: The constant receiver '2' of 'atMost' is an integer, which binds 'Self' to the signed word int(-9223372036854775808 to 9223372036854775807), and the argument 'x' of 'other' is a float32; give the receiver a float32 type, as a cast to a float32 typealias does
```

<!-- test: error.a-float32-range-implements-no-other-name -->
What a float32 range may implement is a float32 range or `CFloat`, and a name that is no ranged typealias is refused with that.
```maxon
typealias Pair = (Count, Count)

type Holder
	export var held as Count
end 'Holder'

typealias Bare = float32(0.0 to 1.0) implements float32

typealias Wider = float32(0.0 to 1.0) implements float

typealias Tupled = float32(0.0 to 1.0) implements Pair

typealias Written = float32(0.0 to 1.0) implements (Count, Count)

typealias Recorded = float32(0.0 to 1.0) implements Holder

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2003: specs/float32/error.a-float32-range-implements-no-other-name.maxon:8:49: 'float32' is not a ranged typealias: a float32 range implements one declared over `float32(low to high)`, or `CFloat` to cross to C as it
error E2003: specs/float32/error.a-float32-range-implements-no-other-name.maxon:10:50: 'float' is not a ranged typealias: a float32 range implements one declared over `float32(low to high)`, or `CFloat` to cross to C as it
error E2003: specs/float32/error.a-float32-range-implements-no-other-name.maxon:12:51: 'Pair' is not a ranged typealias: a float32 range implements one declared over `float32(low to high)`, or `CFloat` to cross to C as it
error E2003: specs/float32/error.a-float32-range-implements-no-other-name.maxon:14:52: '(Count, Count)' is not a ranged typealias: a float32 range implements one declared over `float32(low to high)`, or `CFloat` to cross to C as it
error E2003: specs/float32/error.a-float32-range-implements-no-other-name.maxon:16:53: 'Holder' is not a ranged typealias: a float32 range implements one declared over `float32(low to high)`, or `CFloat` to cross to C as it
```
