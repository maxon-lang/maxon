---
feature: floor
status: stable
keywords: floor, rounding, math, conversion
category: math-intrinsic
---
# floor

## Documentation

Round a floating-point number down to the nearest integer (toward negative infinity).

**Signature:** `floor(x float) float`

**Parameters:**
- `x` - The floating-point number to round down

**Returns:** The largest integer value less than or equal to x (as a float)

**Example:**

```maxon
let x = 3.9

let y = floor(x) // 3.0

let neg = -3.2

let z = floor(neg) // -4.0 (rounds down toward negative infinity)

// To get an int result:
let i = try trunc(floor(x)) otherwise panic("out of range") // 3
```
**Notes:**
- Always rounds toward negative infinity
- Different from truncation for negative numbers
- `floor(3.9)` returns `3.0`
- `floor(-3.2)` returns `-4.0` (not `-3.0`)
- Use `trunc(floor(x))` with `try` to handle a result outside `FullRangeInt`

## Tests

<!-- test: floor.positive -->
```maxon
function main() returns ExitCode
	let x = 3.9
	let y = try trunc(floor(x)) otherwise panic("out of range")
	return try y as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: floor.negative -->
```maxon
function main() returns ExitCode
	let neg = -3.2
	let y = try trunc(floor(neg)) otherwise panic("out of range")
	return try y + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: floor.with-ceil -->
```maxon
function main() returns ExitCode
	let x = 3.7
	let a = try trunc(floor(x)) otherwise panic("out of range")
	let b = try trunc(ceil(x)) otherwise panic("out of range")
	return try a + b otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: floor.rt-positive -->
<!-- Args: 3.9 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let x = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	return try trunc(floor(x)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: floor.rt-negative -->
<!-- Args: -3.2 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let x = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	return try trunc(floor(x)) + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: floor.rt-with-ceil -->
<!-- Args: 3.7 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let x = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	let a = try trunc(floor(x)) otherwise return 1
	let b = try trunc(ceil(x)) otherwise return 1
	return try a + b otherwise panic("out of range")
end 'main'
```
```exitcode
7
```
