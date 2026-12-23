---
feature: panic
status: experimental
keywords: [panic, abort, crash, runtime error]
category: runtime
---

# Panic

## Documentation

The `panic` statement immediately terminates the program with an error message. It is used to signal unrecoverable errors — situations that represent bugs in the program rather than expected error conditions.

### Syntax

```text
panic("error message")
```

The argument can be a string literal or an interpolated string (see `panic-interpolation` spec). The program prints a panic message to stderr including the source file and line number, then exits with code 2. A native program follows the message with a trace of its calls, each thread's as offsets in the code, and names them where its `.mxdbg` sidecar is beside it.

### Example

```text
typealias Quantity = int(i64.min to i64.max)

function processValue(x Quantity) returns Quantity
	if x < 0 'negative'
		panic("processValue: negative input not allowed")
	end 'negative'
	return x
end 'processValue'

function main() returns ExitCode
	return try processValue(-1) as ExitCode otherwise panic("out of range")
end 'main'
```

Output, with the program saved as `example.maxon`, and exit code 2:
```text
panic at example.maxon:5: processValue: negative input not allowed
```

### When to Use

Use `panic` for invariant violations and unreachable code paths — situations that indicate a bug in the program. For expected error conditions (invalid user input, missing files, etc.), use error handling with `throw`/`try`/`otherwise` instead.

## Tests

## Tests

<!-- test: panic.basic -->
```maxon
function main() returns ExitCode
	if true 'check'
		panic("something went wrong")
	end 'check'
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at panic.basic.test:4: something went wrong
Stack trace:
  in export::main
```

<!-- test: panic.message-decodes-escapes -->
A plain literal message decodes its escapes exactly as an interpolated one does, so `panic("a\nb")` prints a newline, not a backslash and an `n`. Both spellings of `panic`, the statement and the match arm, decode them the same way.
```maxon
function main() returns ExitCode
	panic("first\nsecond")
end 'main'
```
```exitcode
2
```
```stderr
panic at panic.message-decodes-escapes.test:3: first
second
Stack trace:
  in export::main
```

<!-- test: panic.in-function -->
```maxon
function fail()
	panic("failure in helper")
end 'fail'

function main() returns ExitCode
	fail()
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at panic.in-function.test:3: failure in helper
Stack trace:
  in export::fail
  in export::main
```

<!-- test: panic.after-condition -->
```maxon
typealias Integer = int(i64.min to i64.max)

function check(n Integer) returns Integer
	if n < 0 'negative'
		panic("negative value")
	end 'negative'
	return n
end 'check'

function main() returns ExitCode
	return try check(-1) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stderr
panic at panic.after-condition.test:6: negative value
Stack trace:
  in export::check
  in export::main
```

<!-- test: panic.two-distinct-messages -->
```maxon
typealias Integer = int(i64.min to i64.max)

function runA(n Integer) returns Integer
	if n < 0 'a'
		panic("message A")
	end 'a'
	return n
end 'runA'

function runB(n Integer) returns Integer
	if n < 0 'b'
		panic("message B")
	end 'b'
	return n
end 'runB'

function main() returns ExitCode
	let a = runA(1) // does not panic
	let b = runB(-1) // should print "message B"
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stderr
panic at panic.two-distinct-messages.test:13: message B
Stack trace:
  in export::runB
  in export::main
```

<!-- test: panic.a-panic-keeps-its-own-message-beside-library-panics -->
A panic names the message written where it is raised. The string operations bring in a long run of library code that panics on invariants it never breaks (the grapheme, hash, Unicode-category, UTF-8 and UTF-16 helpers), and the panic that fires is the program's own `otherwise panic("out of range")` at the `as ElementIndex` of a negative index, so its line says `out of range`, not a library panic's message. The `-2` is laundered through a function because an `ElementIndex` starts at 0: a literal `-2` is refused at compile time.
```maxon
typealias Signed = int(i64.min to i64.max)

function launder(n Signed) returns Signed
	return n
end 'launder'

function main() returns ExitCode
	let s = "  héllo wörld  "
	var n = s.trim(CharacterSet.letters).count() as Signed
	n = try n + (s.bytes().count() as Signed) otherwise panic("out of range")
	for cp in "héllo".codepoints() 'c'
		n = try n + (cp as Signed) otherwise panic("out of range")
	end 'c'
	for u in "h€llo".utf16() 'u'
		n = try n + (u as Signed) otherwise panic("out of range")
	end 'u'
	let m = ["a": 1, "b": 2]
	n = try n + (m.count() as Signed) otherwise panic("out of range")
	print("{n}\n")
	var a = FullRangeIntArray from [10, 20, 30]
	a.insert(try launder(-2) as ElementIndex otherwise panic("out of range"), value: 99)
	return 0
end 'main'
```
```exitcode
2
```
```stdout
9493
```
```stderr
panic at panic.a-panic-keeps-its-own-message-beside-library-panics.test:22: out of range
Stack trace:
  in export::main
```

<!-- test: panic.a-panic-keeps-its-own-message-beside-library-panics-twin -->
The same program again, deliberately: two builds of it must name the same message, so a message that depended on which build ran first would show as a different line.
```maxon
typealias Signed = int(i64.min to i64.max)

function launder(n Signed) returns Signed
	return n
end 'launder'

function main() returns ExitCode
	let s = "  héllo wörld  "
	var n = s.trim(CharacterSet.letters).count() as Signed
	n = try n + (s.bytes().count() as Signed) otherwise panic("out of range")
	for cp in "héllo".codepoints() 'c'
		n = try n + (cp as Signed) otherwise panic("out of range")
	end 'c'
	for u in "h€llo".utf16() 'u'
		n = try n + (u as Signed) otherwise panic("out of range")
	end 'u'
	let m = ["a": 1, "b": 2]
	n = try n + (m.count() as Signed) otherwise panic("out of range")
	print("{n}\n")
	var a = FullRangeIntArray from [10, 20, 30]
	a.insert(try launder(-2) as ElementIndex otherwise panic("out of range"), value: 99)
	return 0
end 'main'
```
```exitcode
2
```
```stdout
9493
```
```stderr
panic at panic.a-panic-keeps-its-own-message-beside-library-panics-twin.test:22: out of range
Stack trace:
  in export::main
```

<!-- test: panic.a-panicking-callees-result-feeds-a-later-branch -->
The callee's body ends in `panic`, and the value it never returns is still read by a later branch; the program compiles and panics in the callee.
```maxon
function crash() returns ExitCode
	print("two\n")
	panic("planted")
end 'crash'

function main() returns ExitCode
	let code = crash()
	let left = "abc".byteLength()
	if left != 0 'leaked'
		print("leaked\n")
	end 'leaked' else 'drained'
		print("drained {code}\n")
	end 'drained'
	return 0
end 'main'
```
```exitcode
2
```
```stdout
two
```
```stderr
panic at panic.a-panicking-callees-result-feeds-a-later-branch.test:4: planted
Stack trace:
  in export::crash
  in export::main
```

<!-- test: panic.a-chain-of-panicking-callees-feeds-a-later-branch -->
The panicking callee is reached through a second callee that returns its result, and that result is still read by a later branch.
```maxon
function crashInner() returns ExitCode
	print("inner\n")
	panic("planted in the inner callee")
end 'crashInner'

function crashOuter() returns ExitCode
	return crashInner()
end 'crashOuter'

function main() returns ExitCode
	let code = crashOuter()
	let left = "abc".byteLength()
	if left != 0 'leaked'
		print("leaked\n")
	end 'leaked' else 'drained'
		print("drained {code}\n")
	end 'drained'
	return 0
end 'main'
```
```exitcode
2
```
```stdout
inner
```
```stderr
panic at panic.a-chain-of-panicking-callees-feeds-a-later-branch.test:4: planted in the inner callee
Stack trace:
  in export::crashInner
  in export::crashOuter
  in export::main
```
