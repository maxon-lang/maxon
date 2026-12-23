---
feature: Panic Stack Trace
status: implemented
category: runtime
---

## Notes

A panic, such as the one `try ... otherwise panic("...")` raises where a ranged typealias check fails, writes `panic at <file>:<line>: <message>` to standard error and ends the program with exit code 2. A native program follows the line with a trace: `stack trace, build <id>`, then a line for each thread with its calls as offsets in the code, innermost first, at most the innermost 50 and the outermost 50. Where the program's `.mxdbg` sidecar is beside it, the program then names those calls, a line `  in <name> at <file>:<line>:<column>` for each. The spec runner requires the trace, holds it to the program's build and code, and leaves its offsets out of what it compares; a `Stack trace:` block states the names of the first thread's calls, and a case without one pins the panic line and the exit code.

## Tests

## Tests

### Simple panic with stack trace

<!-- test: simple-panic -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Byte = int(0 to u8.max)

function dangerous(value Integer) returns Byte
	return try value as Byte otherwise panic("out of range")
end

function main() returns ExitCode
	return dangerous(300)
end
```
```exitcode
2
```
```stderr
panic at simple-panic.test:7: out of range
Stack trace:
  in export::dangerous
  in export::main
```

### Nested call chain

<!-- test: nested-calls -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias SmallInt = int(0 to 100)

function validate(n Integer) returns SmallInt
	return try n as SmallInt otherwise panic("out of range")
end

function process(n Integer) returns SmallInt
	return validate(n)
end

function caller(n Integer) returns SmallInt
	return process(n)
end

function main() returns ExitCode
	return caller(999)
end
```
```exitcode
2
```
```stderr
panic at nested-calls.test:7: out of range
Stack trace:
  in export::validate
  in export::process
  in export::caller
  in export::main
```

### Panic in main directly

<!-- test: panic-in-main -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Bounded = int(10 to 20)

function getVal() returns Integer
	return 5
end

function main() returns ExitCode
	let b = try getVal() as Bounded otherwise panic("out of range")
	return b
end
```
```exitcode
2
```
```stderr
panic at panic-in-main.test:11: out of range
Stack trace:
  in export::main
```

### A caller that passes an argument on the stack

A call with nine integer arguments puts one of them on the stack, and on arm64 the caller's frame record sits
above that one-word outgoing region — so its frame pointer is word-aligned but not 16-byte aligned. The walk
still follows it to `main`.

<!-- test: caller-with-a-stack-argument -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias SmallInt = int(0 to 100)

function total(a Integer, b Integer, c Integer, d Integer, e Integer, f Integer, g Integer, h Integer, i Integer) returns SmallInt
	return try (a + b + c + d + e + f + g + h + i) as SmallInt otherwise panic("out of range")
end 'total'

function spread(n Integer) returns SmallInt
	return total(n, b: n, c: n, d: n, e: n, f: n, g: n, h: n, i: n)
end 'spread'

function main() returns ExitCode
	return spread(20)
end 'main'
```
```exitcode
2
```
```stderr
panic at caller-with-a-stack-argument.test:7: out of range
Stack trace:
  in export::total
  in export::spread
  in export::main
```

<!-- test: a-panic-thirty-calls-deep-reports-its-panic-line -->
A panic raised 30 calls deep writes its panic line, names every one of its calls and ends the program with exit code 2.
```maxon
typealias Integer = int(i64.min to i64.max)

function descend(n Integer) returns Integer
	if n == 0 'bottom'
		panic("at the bottom")
	end 'bottom'
	return try 1 + descend(try n - 1 otherwise panic("out of range")) otherwise panic("out of range")
end 'descend'

function main() returns ExitCode
	return try descend(30) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stderr
panic at a-panic-thirty-calls-deep-reports-its-panic-line.test:6: at the bottom
Stack trace:
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::main
```

<!-- test: a-panic-past-the-trace-cap-reports-its-panic-line -->
A panic raised 150 calls deep, past the frames a trace lists, writes its panic line and ends the program with exit code 2.
```maxon
typealias Integer = int(i64.min to i64.max)

function descend(n Integer) returns Integer
	if n == 0 'bottom'
		panic("at the bottom")
	end 'bottom'
	return try 1 + descend(try n - 1 otherwise panic("out of range")) otherwise panic("out of range")
end 'descend'

function main() returns ExitCode
	return try descend(150) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stderr
panic at <fragment>:6: at the bottom
```
