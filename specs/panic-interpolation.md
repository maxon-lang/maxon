---
feature: panic-interpolation
status: experimental
keywords: [panic, string interpolation, runtime error, formatted message]
category: runtime
---

# Panic with String Interpolation

## Documentation

The `panic` statement supports string interpolation, allowing dynamic values to be included in panic messages. This makes it easier to provide context about what went wrong.

### Syntax

```text
panic("message with {expression}")
panic("value was {x}, expected {y}")
panic("index {i} out of bounds for length {len}")
```

The argument can be a plain string literal or an interpolated string. The program prints a panic message to stderr including the source file and line number, followed by a stack trace, then exits with code 2.

### Example

```text
function processValue(x int) returns int
    if x < 0 'negative'
        panic("processValue: got {x}, expected non-negative")
    end 'negative'
    return x * 2
end 'processValue'
```

Output when called with `-5`:
```text
panic at example.maxon:3: processValue: got -5, expected non-negative
stack trace, build 2b21ce54c55d9241
main thread: 0x36f2 0x36c5 0x368d 0x35e5 0x3621 0x88cb 0x88e2 0x328 0x352 0x2ab
main thread:
  in export::processValue at example.maxon:3:3
  in export::main at example.maxon:9:2
```

## Tests

<!-- test: panic-interpolation.basic-int -->
```maxon
function main() returns ExitCode
	let x = 42
	if x > 0 'check'
		panic("value is {x}")
	end 'check'
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at panic-interpolation.basic-int.test:5: value is 42
Stack trace:
  in export::main
```

<!-- test: panic-interpolation.multiple-values -->
```maxon
function main() returns ExitCode
	let a = 10
	let b = 20
	if a < b 'check'
		panic("{a} != {b}")
	end 'check'
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at panic-interpolation.multiple-values.test:6: 10 != 20
Stack trace:
  in export::main
```

<!-- test: panic-interpolation.expression -->
```maxon
function main() returns ExitCode
	let a = 3
	let b = 4
	if a < b 'check'
		panic("result: {a + b}")
	end 'check'
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at panic-interpolation.expression.test:6: result: 7
Stack trace:
  in export::main
```

<!-- test: panic-interpolation.format-spec -->
```maxon
function main() returns ExitCode
	let x = 42
	if x > 0 'check'
		panic("hex: {x:x}")
	end 'check'
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at panic-interpolation.format-spec.test:5: hex: 2a
Stack trace:
  in export::main
```

<!-- test: panic-interpolation.in-function -->
```maxon
typealias Integer = int(i64.min to i64.max)

function check(n Integer)
	if n < 0 'neg'
		panic("check failed: {n} is negative")
	end 'neg'
end 'check'

function main() returns ExitCode
	check(-5)
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at panic-interpolation.in-function.test:6: check failed: -5 is negative
Stack trace:
  in export::check
  in export::main
```

<!-- test: panic-interpolation.plain-string-unchanged -->
```maxon
function main() returns ExitCode
	if true 'check'
		panic("simple message")
	end 'check'
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at panic-interpolation.plain-string-unchanged.test:4: simple message
Stack trace:
  in export::main
```
