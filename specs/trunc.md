---
feature: trunc
status: stable
keywords: trunc, truncate, rounding, math, conversion
category: math-intrinsic
---
# trunc

## Documentation

Truncate a floating-point number to an integer (toward zero).

**Signature:** `trunc(x float) int`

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
- Equivalent to casting to int in many languages

## Tests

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
