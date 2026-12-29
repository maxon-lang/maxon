---
feature: ceil
status: stable
keywords: ceil, ceiling, rounding, math, conversion
category: math-intrinsic
---
# ceil

## Documentation

Round a floating-point number up to the nearest integer (toward positive infinity).

**Signature:** `ceil(x float) float`

**Parameters:**
- `x` - The floating-point number to round up

**Returns:** The smallest integer value greater than or equal to x (as a float)

**Example:**

```maxon
let x = 3.1

let y = ceil(x) // 4.0

let neg = -3.9

let z = ceil(neg) // -3.0 (rounds up toward positive infinity)

// To get an int result:
let i = try trunc(ceil(x)) otherwise panic("out of range") // 4
```
**Notes:**
- Always rounds toward positive infinity
- Different from truncation for negative numbers
- `ceil(3.1)` returns `4.0`
- `ceil(-3.9)` returns `-3.0` (not `-4.0`)
- Use `trunc(ceil(x))` with `try` to handle a result outside `FullRangeInt`

## Tests

<!-- test: ceil.positive -->
```maxon
function main() returns ExitCode
	let x = 3.1
	let y = try trunc(ceil(x)) otherwise panic("out of range")
	return try y as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: ceil.negative -->
```maxon
function main() returns ExitCode
	let neg = -3.9
	let y = try trunc(ceil(neg)) otherwise panic("out of range")
	return try y + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: ceil.exact -->
```maxon
function main() returns ExitCode
	let x = 5.0
	let y = try trunc(ceil(x)) otherwise panic("out of range")
	return try y as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: ceil.rt-positive -->
<!-- Args: 3.1 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let x = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	return try trunc(ceil(x)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
4
```

<!-- test: ceil.rt-negative -->
<!-- Args: -3.9 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let x = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	return try trunc(ceil(x)) + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: ceil.rt-exact -->
<!-- Args: 5.0 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let x = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	return try trunc(ceil(x)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```
