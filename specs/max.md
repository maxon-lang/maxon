---
feature: max
status: stable
keywords: max, maximum, math
category: math-intrinsic
---
# max

## Documentation

Returns the larger of two numbers.

**Signatures:** `max(a float, b float) float` and `max(a int, b int) int`

**Parameters:**
- `a` - First value to compare
- `b` - Second value to compare

**Returns:** The larger of the two input values

**Example:**

```maxon
let x = max(3.0, 5.0) // 5.0

let y = max(10.0, 2.5) // 10.0

let z = max(-1.0, 1.0) // 1.0
```

**Notes:**
- With two integers, `max` compares them in an integer word that holds both. The result
  uses the operands' compatible integer alias or, for two anonymous types, the exact
  range of the larger value. Aliases without a common ancestor are rejected (`E3005`).
- If both values are equal, returns that value
- Works with negative numbers

## Tests

<!-- test: max.basic -->
```maxon
function main() returns ExitCode
	let x = max(3.0, 5.0)
	return try trunc(x) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: max.first-larger -->
```maxon
function main() returns ExitCode
	let x = max(10.0, 2.0)
	return try trunc(x) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: max.negative -->
```maxon
function main() returns ExitCode
	let x = max(-5.0, 3.0)
	return try trunc(x) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: max.both-negative -->
```maxon
function main() returns ExitCode
	let x = max(-2.0, -8.0)
	print("{try trunc(x) otherwise panic("out of range")}\n")
	return 0
end 'main'
```
```stdout
-2
```

<!-- test: max.equal-values -->
```maxon
function main() returns ExitCode
	let x = max(7.0, 7.0)
	return try trunc(x) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: max.fractional -->
```maxon
function main() returns ExitCode
	let x = max(3.5, 5.2)
	// max of 3.5 and 5.2 is 5.2, trunc gives 5
	return try trunc(x) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: max.zero -->
```maxon
function main() returns ExitCode
	let x = max(0.0, -5.0)
	if x == 0.0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: max.rt-basic -->
<!-- Args: 3.0 5.0 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let a = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	let b = try float.fromString(try args.get(2) otherwise "") otherwise 0.0
	return try trunc(max(a, b)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: max.rt-first-larger -->
<!-- Args: 10.0 2.0 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let a = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	let b = try float.fromString(try args.get(2) otherwise "") otherwise 0.0
	return try trunc(max(a, b)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: max.rt-negative -->
<!-- Args: -5.0 3.0 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let a = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	let b = try float.fromString(try args.get(2) otherwise "") otherwise 0.0
	return try trunc(max(a, b)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: max.rt-both-negative -->
<!-- Args: -2.0 -8.0 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let a = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	let b = try float.fromString(try args.get(2) otherwise "") otherwise 0.0
	return try trunc(max(a, b)) + 10 otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: max.rt-equal -->
<!-- Args: 7.0 7.0 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let a = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	let b = try float.fromString(try args.get(2) otherwise "") otherwise 0.0
	return try trunc(max(a, b)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: max.rt-fractional -->
<!-- Args: 3.5 5.2 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let a = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	let b = try float.fromString(try args.get(2) otherwise "") otherwise 0.0
	return try trunc(max(a, b)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: max.rt-zero -->
<!-- Args: 0.0 -5.0 -->
```maxon
function main() returns ExitCode
	let args = CommandLine.args()
	let a = try float.fromString(try args.get(1) otherwise "") otherwise 0.0
	let b = try float.fromString(try args.get(2) otherwise "") otherwise 0.0
	let result = max(a, b)
	if result == 0.0 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```
