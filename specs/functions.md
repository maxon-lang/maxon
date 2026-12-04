---
feature: functions
status: selfhosted
keywords: [functions, parameters, calls, arguments, labels, recursion, calling-convention, callee-saved, register-allocator]
category: functions
---

# Functions, parameters, and calls

## Documentation

Functions may declare parameters (`name type`, comma-separated) and be called with
arguments. The compiler passes arguments in registers under a custom ABI: the first six
arguments occupy `rcx`, `rdx`, `rax`, `r9`, `rsi`, `rdi` (all caller-saved), and the
return value comes back in `R8`. A seventh integer argument travels in a stack slot
(`stack-arguments.md`).

### Argument labels

The FIRST argument is positional, and may carry a label only when the callee's first
parameter has a default; every argument after it must be named with its
parameter's label (`name: value`). Labelled arguments are reordered to the callee's
declaration order, so `add(2, b: 3)` binds `2` to `a` and `3` to `b`:

```
function add(a int, b int) returns int
	return a + b
end 'add'
```

A first argument that carries a label while its parameter has no default is `E2052`; a later argument that omits one is
`E2053`. Calling an undefined function is `E3004`, a wrong argument count is `E3036`,
and a label that names no parameter is `E3037`.

### Calls across the register allocator

A call is a hard clobber point: the callee may overwrite every caller-saved register.
So a value that is LIVE ACROSS a call cannot stay in a caller-saved register — the
allocator colors it into one of the five callee-saved registers (`rbx`, `r12`–`r15`)
instead, and the prologue/epilogue pass push/pops exactly the callee-saved registers a
function actually used. A function that makes a call also reserves a 16-byte-aligned
frame (32 bytes of Win64 shadow space plus alignment padding) so `rsp` is aligned at
the call.

Argument setup is emitted as a move of each argument into its ABI register followed by
the `call`. Because each such move clobbers its target register, a value still needed by
a later argument move can never be colored to an earlier argument register — so the
arguments reach their registers with no read-before-clobber.

The symmetric hazard appears at function ENTRY. Each parameter is captured out of its
incoming ABI register (`mov paramReg, argReg[i]`); emitted in slot order these form a
parallel copy whose SOURCES are the incoming registers. So a parameter's capture
DESTINATION must never be colored onto a *different* parameter's incoming register, or
that capture would clobber the sibling's incoming value before its own capture reads it.
The allocator forbids each parameter from every other parameter's incoming register (its
own is still preferred, so the common case is a self-move that elides). The multi-parameter
tests below are what hold that: a clobbered incoming register hands the callee a wrong
argument, the function returns the wrong answer, and the exit-code assertion fails — this
class shipped as a silent miscompile once, and it is a running test that catches it.

## Tests

<!-- test: add-labelled -->
`add(2, b: 3)` binds `2` positionally to `a` and `3` (labelled) to `b`, returning 5.
```maxon
function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return try add(2, b: 3) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
5
```

<!-- test: subtract-order -->
The positional argument fills the first parameter and the labelled one the second, so
`sub(20, b: 8)` is `20 - 8` = 12 — argument ORDER is preserved through the labelling.
```maxon
function sub(a Integer, b Integer) returns Integer
	return try a - b otherwise panic("out of range")
end 'sub'

function main() returns ExitCode
	return try sub(20, b: 8) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
12
```

<!-- test: zero-arg-call -->
A call to a parameterless function.
```maxon
function answer() returns Integer
	return 42
end 'answer'

function main() returns ExitCode
	return try answer() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: six-args -->
Six arguments — the full register-argument set (`rcx`, `rdx`, `rax`, `r9`, `rsi`,
`rdi`). Their sum is 1+2+3+4+5+6 = 21.
```maxon
function sum6(a Integer, b Integer, c Integer, d Integer, e Integer, f Integer) returns Integer
	return try a + b + c + d + e + f otherwise panic("out of range")
end 'sum6'

function main() returns ExitCode
	return try sum6(1, b: 2, c: 3, d: 4, e: 5, f: 6) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
21
```

<!-- test: nested-calls -->
`inc(inc(inc(zero())))` — each call's result is the next call's argument. `zero()` = 7,
then +1 three times = 10.
```maxon
function zero() returns Integer
	return 7
end 'zero'

function inc(x Integer) returns Integer
	return try x + 1 otherwise panic("out of range")
end 'inc'

function main() returns ExitCode
	return try inc(inc(inc(zero()))) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
10
```

<!-- test: call-result-in-expression -->
Call results feed a larger expression, `add(2, b: 3) + add(10, b: 20) * 2` = 5 + 60 =
65. The first call's result is live ACROSS the second call, so it lands in a callee-saved
register.
```maxon
function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return try add(2, b: 3) + add(10, b: 20) * 2 otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
65
```

<!-- test: recursion-factorial -->
Recursive `factorial(5)` = 120. The parameter `n` is live across the recursive call
(`n * factorial(n - 1)`), so it is preserved in a callee-saved register across the call.
```maxon
function factorial(n Integer) returns Integer
	if n <= 1 'base'
		return 1
	end 'base'
	return try n * factorial(n - 1) otherwise panic("out of range")
end 'factorial'

function main() returns ExitCode
	return try factorial(5) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
120
```

<!-- test: recursion-fib -->
`fib(10)` = 55 — two recursive calls, where the first call's result is live across the
second (`fib(n - 1) + fib(n - 2)`).
```maxon
function fib(n Integer) returns Integer
	if n <= 1 'base'
		return n
	end 'base'
	return try fib(n - 1) + fib(n - 2) otherwise panic("out of range")
end 'fib'

function main() returns ExitCode
	return try fib(10) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
55
```

<!-- test: value-live-across-call -->
`n` (a parameter, non-constant) is passed to `add` AND used again afterward, so it is
live across the call. It cannot stay in a caller-saved register — the allocator colors
it into a callee-saved register the function push/pops. `compute(5)` = add(5, 100) + 5 =
110.
```maxon
function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function compute(n Integer) returns Integer
	let y = add(n, b: 100)
	return try n + y otherwise panic("out of range")
end 'compute'

function main() returns ExitCode
	return try compute(5) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
110
```

<!-- test: param-passed-as-later-arg -->
An early parameter (`a`) is passed as a NON-FIRST argument (`y: a`) to an internal call
while a LATER parameter (`c`) is live ACROSS that call. The entry parameter captures form
a parallel copy out of the incoming ABI registers, so `a`'s capture destination must never
be colored onto `c`'s incoming register (`rax`) — otherwise `a`'s capture would clobber
`c` before `c`'s own capture reads it (a read-after-clobber miscompile). The emitted code (`--emit-ir`) shows
`a` captured into a non-argument register (`rsi`), leaving `rax` intact for `c`'s capture.
`combine(10, b: 20, c: 30)` computes `diff(20, y: 10)` = 10, then `+ c` = 10 + 30 = 40.
```maxon
function diff(x Integer, y Integer) returns Integer
	return try x - y otherwise panic("out of range")
end 'diff'

function combine(a Integer, b Integer, c Integer) returns Integer
	let r = diff(b, y: a)
	return try r + c otherwise panic("out of range")
end 'combine'

function main() returns ExitCode
	return try combine(10, b: 20, c: 30) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
40
```

<!-- test: call-in-loop -->
A call inside a loop, where the loop-carried accumulator `sum` and counter `i` are both
live across the call — each is colored to a callee-saved register and push/popped once,
with nothing added inside the loop but the argument move and the call. Sum of `dbl(i)`
for `i = 1..4` is 2+4+6+8 = 20.
```maxon
function dbl(x Integer) returns Integer
	return try x + x otherwise panic("out of range")
end 'dbl'

function main() returns ExitCode
	var sum = 0 as Integer
	var i = 1 as Integer
	while i <= 4 'loop'
		sum = try sum + dbl(i) otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
20
```

<!-- test: bare-call-statement -->
A call statement's result has to go somewhere. `noop` returns a VALUE and is impure (it writes `runs`), so
the statement takes the `_ =` discard — bare it would be E3065, and were `noop` pure the discard itself would
be E3064 (`discarded-results.md`). The BARE form belongs to a callee that returns nothing, which
`discarded-results.md`'s `void-function-ok` pins. The program returns 0.
```maxon
function noop(x Integer, mutates runs Integer) returns Integer
	runs = try runs + 1 otherwise panic("out of range")
	return x
end 'noop'

function main() returns ExitCode
	var runs = 0 as Integer
	_ = noop(5, runs: runs)
	return try runs - 1 otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: first-arg-named -->
<!-- positions: moved -->
A first argument whose parameter has no default is positional — a label on it is E2052.
```maxon
function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return add(a: 2, b: 3)
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2052: <fragment>:7:13: the first argument cannot be named because its parameter has no default
```

<!-- test: second-arg-unnamed -->
<!-- positions: moved -->
The second and later arguments must be labelled — a bare value there is E2053.
```maxon
function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return add(2, 3)
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2053: <fragment>:7:16: the second and later arguments must be named ('name: value')
```

<!-- test: arity-mismatch -->
<!-- positions: moved -->
The argument count must match the callee's parameter count — E3036.
```maxon
function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return add(2)
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3036: <fragment>:7:9: 'add' expects 2 argument(s) but 1 were provided
```

<!-- test: unknown-function -->
A call to a function that does not exist is E3004.
```maxon
function main() returns ExitCode
	return frobnicate(2)
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:9: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-in-arithmetic -->
The undefined call is named wherever its result goes. Bound to a `let` and added to, the
diagnostic is still E3004 at the CALL — not a complaint about the addition.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	return c + 1
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-interpolated -->
Interpolating the result names the CALL, not the hole. The parser types an undefined
callee's result `unresolved` and defers, so a consumer that refuses the tag would report a
symptom one line below the mistake and abort the file before E3004 could be reached.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	print("c={c}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-iterated -->
Iterating the result names the CALL. A loop header cannot be abandoned once the parser has begun
emitting it, so the deferred source becomes a zero-trip stand-in range rather than a refusal of the
`for`.
```maxon
function main() returns ExitCode
	for x in frobnicate(2) 'each'
		print("{x}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:11: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-as-a-range-bound -->
A counted range's end bound defers the same way: E3004 at the call, not a complaint about the bound.
```maxon
function main() returns ExitCode
	for i in 0 to frobnicate(2) 'each'
		print("{i}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:16: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-as-a-range-start -->
The range's start is the loop's source expression, and it defers where the end bound does.
```maxon
function main() returns ExitCode
	for i in frobnicate(2) to 10 'each'
		print("{i}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:11: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-destructured -->
A destructuring pattern binds each name to a deferred element of its own. The element count of an
undefined callee's result is unknowable, so the pattern's arity is not refused ahead of E3004.
```maxon
function main() returns ExitCode
	for (k, v) in frobnicate(2) 'each'
		print("{k}{v}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:16: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-element-used-in-the-body -->
The element the body binds is deferred too, so a method call on it is not an error about the loop
counter's type.
```maxon
function main() returns ExitCode
	for s in frobnicate(2) 'each'
		print("{s.byteLength()}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:11: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-field-access -->
A field read off the result names the CALL, not the field.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	print("{c.width}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call -->
A method called on the result names the CALL, not the member.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.describe()
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-under-try -->
A `try` over a method called on the result names the CALL. The member call is a call even though its
receiver's type is unknown, so it is not refused as "not a call" ahead of E3004.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	try c.describe() otherwise return 1
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-under-try-with-a-fallback-value -->
The same `try` as a value with a fallback names the CALL.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	let d = try c.describe() otherwise 0
	print("{d}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-under-if-try -->
An `if let … = try` over a method called on the result names the CALL.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	if let d = try c.describe() 'ok'
		print("{d}\n")
	end 'ok'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-under-bare-if-try -->
A bare `if try` over a method called on the result names the CALL. Whether the call produces a value
is unknown, so the form is not refused for discarding one.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	if try c.describe() 'ok'
		print("ok\n")
	end 'ok'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-under-bare-if-try -->
A bare `if try` over the undefined call itself names the CALL, not a discarded result it cannot know
it has.
```maxon
function main() returns ExitCode
	if try frobnicate(2) 'ok'
		print("ok\n")
	end 'ok'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:9: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-under-if-try-discarding-the-value -->
<!-- skip: language difference: minimaxon does not yet read if let _ = try f(), until after the cutover (README, Where it differs from Maxon: After the cutover: `if let _ = try f()`) -->
An `if let _ = try` over a method called on the result names the CALL.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	if let _ = try c.describe() 'ok'
		print("ok\n")
	end 'ok'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-awaited-under-bare-if-try -->
A bare `if try await` over a promise of the undefined call names the CALL.
```maxon
function main() returns ExitCode
	let p = async frobnicate(2)
	if try await p 'ok'
		print("ok\n")
	end 'ok'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:16: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-awaited-under-if-try -->
An `if let … = try await` over a promise of the undefined call names the CALL.
```maxon
function main() returns ExitCode
	let p = async frobnicate(2)
	if let x = try await p 'ok'
		print("{x}\n")
	end 'ok'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:16: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-awaited-under-try-with-a-fallback-value -->
A `try await` with a fallback over a promise of the undefined call names the CALL.
```maxon
function main() returns ExitCode
	let p = async frobnicate(2)
	let x = try await p otherwise 0
	print("{x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:16: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-spawn-stored -->
<!-- positions: moved -->
Storing a promise of the undefined call names the CALL, not a mismatch with the storage's type.
```maxon
function main() returns ExitCode
	let p = async frobnicate(2)
	var ps = PendingArray.create(0)
	ps.push(p)
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)

typealias Pending = Promise with Integer

typealias PendingArray = Array with Pending
```
```maxoncstderr
error E3004: <fragment>:3:16: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-spawn-stored-as-throwing -->
<!-- positions: moved -->
Storage typed as a throwing promise is not refused for a callee whose throws clause is unknown.
```maxon
function main() returns ExitCode
	let p = async frobnicate(2)
	var ps = PendingArray.create(0)
	ps.push(p)
	return 0
end 'main'

enum Failure implements Error
	broken
end 'Failure'

typealias Integer = int(i64.min to i64.max)

typealias Pending = Promise with (Integer, Failure)

typealias PendingArray = Array with Pending
```
```maxoncstderr
error E3004: <fragment>:3:16: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-under-parenthesized-try -->
Parentheses around the method call do not make it a non-call.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	let d = try (c.describe()) otherwise 0
	print("{d}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-on-a-parenthesized-receiver-under-try -->
Parentheses around the receiver alone do not make the method call a non-call.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	let d = try (c).describe() otherwise 0
	print("{d}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-on-a-parenthesized-receiver-discarded -->
A discarded method call on a parenthesized receiver names the CALL.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = (c).describe()
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-field-discarded-in-arithmetic -->
<!-- skip: language difference: E3067 refuses only a discard here, of any value that no call, send, await or panic made, a bare name too, where maxon's also refuses a self-assignment and admits a bare name, a let _ and a value it constructs (README, Where it differs from Maxon: A discard takes a value something made) -->
A discard whose right side calls nothing is refused whatever its operand is — a grouping parenthesis
is not a call.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.width + (1)
	return 0
end 'main'
```
```maxoncstderr
error E3067: <fragment>:4:2: expected a function call
```

<!-- test: unknown-function-result-element-method-call-under-try -->
A `try` over a method called on a loop element of the result names the CALL.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	for x in c.items() 'each'
		let d = try x.describe() otherwise 0
		print("{d}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-under-try-in-a-closure -->
<!-- positions: moved -->
A closure capturing the result and trying a method on it names the CALL.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	let peek = function(_ Tally) gives try c.describe() otherwise 0
	_ = peek(1)
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-in-a-captured-var -->
<!-- positions: moved -->
A reassigned `var` a closure captures lives in a cell, and a cell holding the result names both CALLS
rather than refusing a storage type nobody can know.
```maxon
function main() returns ExitCode
	var c = frobnicate(2)
	c = frobnicate(3)
	let peek = function(_ Tally) gives c.width
	_ = peek(1)
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:6: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-captured-and-returned -->
<!-- positions: moved -->
A closure returning the captured result itself names the CALL.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	let peek = function(_ Tally) gives c
	_ = peek(1)
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-in-a-captured-var-returned -->
<!-- positions: moved -->
A closure returning a captured, reassigned `var` holding the result names both CALLS.
```maxon
function main() returns ExitCode
	var c = frobnicate(2)
	c = frobnicate(3)
	let peek = function(_ Tally) gives c
	_ = peek(1)
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:6: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-on-a-captured-var-under-try -->
<!-- positions: moved -->
A `try` over a method called on a reassigned, captured result names both CALLS. The captured read
emits an op of its own, and that op is not the call the `try` is applied to.
```maxon
function main() returns ExitCode
	var c = frobnicate(2)
	c = frobnicate(3)
	let peek = function(_ Tally) gives try c.describe() otherwise 0
	_ = peek(1)
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:6: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-under-propagating-try -->
A propagating `try` in a throwing function names the CALL.
```maxon
enum Failure implements Error
	broken
end 'Failure'

function run() throws Failure
	let c = frobnicate(2)
	try c.describe()
end 'run'

function main() returns ExitCode
	try run() otherwise return 1
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:7:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-under-try-binding-the-error -->
An `otherwise (e)` handler over a method called on the result names the CALL.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	try c.describe() otherwise (e) 'failed'
		print("{e}\n")
	end 'failed'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-argument-calls-an-undefined-function -->
The arguments of a method called on the result are still compiled, so an undefined call among them is
named as well.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.describe(missing(1))
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:17: call to undefined function 'missing'
```

<!-- test: unknown-function-result-method-call-argument-names-an-undefined-variable -->
An undefined name among those arguments is reported where it is written.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.describe(nowhere)
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:4:17: Undefined variable 'nowhere'
```

<!-- test: unknown-function-result-method-call-under-try-argument-calls-an-undefined-function -->
Under a `try`, the arguments are compiled too.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	let d = try c.describe(missing(1)) otherwise 0
	print("{d}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:25: call to undefined function 'missing'
```

<!-- test: unknown-function-result-chained-method-call-argument-calls-an-undefined-function -->
The arguments of every link of the chain are compiled, not only the first link's.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.first().then(missing(1))
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:21: call to undefined function 'missing'
```

<!-- test: unknown-function-result-method-call-named-argument-calls-an-undefined-function -->
A named argument is compiled like a positional one.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.describe(1, with: missing(2))
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:26: call to undefined function 'missing'
```

<!-- test: unknown-function-result-nested-method-call-argument-calls-an-undefined-function -->
A method call on the result nested in another's arguments has its own arguments compiled.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.describe(c.other(missing(1)))
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:25: call to undefined function 'missing'
```

<!-- test: unknown-function-result-method-call-arguments-each-call-an-undefined-function -->
Every argument is compiled, and a second unlabelled argument is not refused: the member is unknown, so
its labelling rule is too.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.describe(missing(1), missing(2))
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:17: call to undefined function 'missing'
error E3004: <fragment>:4:29: call to undefined function 'missing'
```

<!-- test: unknown-function-result-method-call-labelled-first-argument -->
A labelled first argument is not refused either.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.describe(with: 1)
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-argument-var-may-be-written -->
A `var` passed to the unknown member may be written by it, so it is not reported as never mutated.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	var n = 1 as Count
	_ = c.bump(n)
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-typed-closure-argument -->
<!-- positions: moved -->
A typed closure passed to the unknown member compiles.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.each(function(x Tally) gives x)
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-call-untyped-closure-argument -->
An untyped closure parameter passed to the unknown member is not refused: its type would come from the
member, which is unknown, so it defers with the member rather than hiding E3004.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.each(function(x) gives x)
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-untyped-closure-argument-member-read -->
A member read off the deferred closure parameter defers with it.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.each(function(x) gives x.width)
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-untyped-closure-argument-calls-an-undefined-function -->
The closure's body is still compiled, so an undefined call in it is named.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.each(function(x) gives missing(x))
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
error E3004: <fragment>:4:31: call to undefined function 'missing'
```

<!-- test: unknown-function-result-untyped-closure-argument-with-two-parameters -->
Every untyped parameter of that closure defers.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.each(function(x, y) gives y)
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-untyped-closure-argument-names-an-undefined-variable -->
An undefined name in that closure's body is reported where it is written.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.each(function(x) gives nowhere)
	return 0
end 'main'
```
```maxoncstderr
error E2004: <fragment>:4:31: Undefined variable 'nowhere'
```

<!-- test: unknown-function-result-untyped-closure-as-a-labelled-argument -->
An untyped closure passed as a later, labelled argument defers too.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.pair(1, with: function(x) gives x)
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-untyped-closure-nested-in-a-declared-call-is-refused -->
The deferral reaches only a closure written directly as the unknown member's argument. One passed to a
declared function whose parameter is not function-typed still has to type its parameter.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	_ = c.each(apply(function(x) gives x))
	return 0
end 'main'

function apply(n Tally) returns Tally
	return n
end 'apply'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E2015: <fragment>:4:28: Unsupported: parameter 'x' with no type — the compiler infers an omitted parameter type only for a closure literal passed where the parameter is declared with a function type; every other parameter declares its type
```

<!-- test: unknown-function-result-captured-by-a-closure -->
<!-- positions: moved -->
A closure capturing the result names the CALL, not the capture.
```maxon
function main() returns ExitCode
	let c = frobnicate(2)
	let peek = function(_ Tally) gives c.width
	_ = peek(1)
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3004: <fragment>:3:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-is-a-closures-whole-body -->
<!-- positions: moved -->
A closure's return type is INFERRED from its body, so an undefined call as the whole body is
the one place a deferred call result reaches a SIGNATURE rather than a value column. It is
still E3004 at the call, and the compiler does not abort.
```maxon
function main() returns ExitCode
	let peek = function(_ Tally) gives frobnicate(2)
	_ = peek(1)
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3004: <fragment>:3:37: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-matched-by-case-names -->
```maxon
function main() returns ExitCode
	match frobnicate(2) 'm'
		red then return 1
		green then return 2
	end 'm'
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:8: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-matched-by-payload-cases -->
```maxon
function main() returns ExitCode
	let code = match frobnicate(2) 'm'
		failed(_, at) gives at
		passed gives 0
	end 'm'
	return code
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:19: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-destructured-by-let -->
```maxon
function main() returns ExitCode
	let (a, b) = frobnicate(2)
	return (a + b) as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:15: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-as-an-array-literal-first-element -->
```maxon
function main() returns ExitCode
	let xs = [frobnicate(2), 3]
	return xs.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:12: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-compared-by-identity -->
<!-- skip: minimaxon has no identity operator -->
<!-- positions: moved -->
```maxon
type Box
	export var n = 0 as Count

	static function create() returns Box
		return Box{}
	end 'create'
end 'Box'

function main() returns ExitCode
	let b = Box.create()
	// TODO: minimaxon has no identity operator
	return 0 if frobnicate(2) is b else 1
end 'main'
```
```maxoncstderr
error E3004: <fragment>:12:14: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-returned-at-an-interface -->
```maxon
typealias Side = int(0 to 100)

interface Shape
	function area() returns Side
end 'Shape'

function pick() returns Shape
	return frobnicate(2)
end 'pick'

function main() returns ExitCode
	return pick().area() as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:9:9: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-passed-at-an-interface-parameter -->
```maxon
typealias Side = int(0 to 100)

interface Shape
	function area() returns Side
end 'Shape'

function measure(shape Shape) returns Side
	return shape.area()
end 'measure'

function main() returns ExitCode
	return measure(frobnicate(2)) as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:13:17: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-stored-into-an-interface-field -->
```maxon
typealias Side = int(0 to 100)

interface Shape
	function area() returns Side
end 'Shape'

type Square implements Shape
	var side as Side

	static function create(side Side) returns Square
		return Square{side: side}
	end 'create'

	function area() returns Side
		return self.side
	end 'area'
end 'Square'

type Frame
	var shape as Shape

	static function create() returns Frame
		return Frame{shape: Square.create(2)}
	end 'create'

	function reshape()
		self.shape = frobnicate(2)
	end 'reshape'

	function area() returns Side
		return self.shape.area()
	end 'area'
end 'Frame'

function main() returns ExitCode
	var frame = Frame.create()
	frame.reshape()
	return frame.area() as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:28:16: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-returned-at-a-struct -->
```maxon
type Box
	export var n = 0 as Count

	static function create() returns Box
		return Box{}
	end 'create'
end 'Box'

function pick() returns Box
	return frobnicate(2)
end 'pick'

function main() returns ExitCode
	return try pick().n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3004: <fragment>:11:9: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-assigned-to-a-struct-variable -->
```maxon
type Box
	export var n = 0 as Count

	static function create() returns Box
		return Box{}
	end 'create'
end 'Box'

function main() returns ExitCode
	var b = Box.create()
	b = frobnicate(2)
	return b.n as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:12:6: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-assigned-to-a-scalar-variable -->
```maxon
typealias Tally = int(0 to 1000)

function main() returns ExitCode
	var n = 0 as Tally
	n = frobnicate(2)
	return n as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:6:6: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-returned-at-a-scalar -->
```maxon
typealias Tally = int(0 to 1000)

function pick() returns Tally
	return frobnicate(2)
end 'pick'

function main() returns ExitCode
	return pick() as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:5:9: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-passed-at-a-struct-parameter -->
```maxon
type Box
	export var n = 0 as Count

	static function create() returns Box
		return Box{}
	end 'create'
end 'Box'

function open(box Box) returns Count
	return box.n
end 'open'

function main() returns ExitCode
	return open(frobnicate(2)) as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:15:14: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-passed-at-a-scalar-parameter -->
```maxon
typealias Tally = int(0 to 1000)

function twice(n Tally) returns Tally
	return n
end 'twice'

function main() returns ExitCode
	return twice(frobnicate(2)) as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:9:15: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-as-a-condition -->
```maxon
function main() returns ExitCode
	if frobnicate(2) 'check'
		return 1
	end 'check'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:5: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-compared-with-a-literal -->
```maxon
function main() returns ExitCode
	return 1 if frobnicate(2) == 3 else 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:14: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-negated-with-not -->
```maxon
function main() returns ExitCode
	return 1 if not frobnicate(2) else 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:18: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-thrown -->
```maxon
enum Failure implements Error
	bad
end 'Failure'

function run() returns ExitCode throws Failure
	throw frobnicate(2)
end 'run'

function main() returns ExitCode
	return try run() otherwise 1
end 'main'
```
```maxoncstderr
error E3004: <fragment>:7:8: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-awaited-directly -->
```maxon
function main() returns ExitCode
	let v = await frobnicate(2)
	return v as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:3:16: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-as-an-otherwise-fallback -->
```maxon
type Box
	export var n = 0 as Count

	static function create() returns Box
		return Box{}
	end 'create'
end 'Box'

enum Failure implements Error
	bad
end 'Failure'

function maybe() returns Box throws Failure
	throw Failure.bad
end 'maybe'

function main() returns ExitCode
	let b = try maybe() otherwise frobnicate(2)
	return b.n as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:19:32: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-as-the-only-throwing-call-of-a-throws-function -->
```maxon
enum Failure implements Error
	bad
end 'Failure'

function maybe() returns ExitCode throws Failure
	return frobnicate(2)
end 'maybe'

function main() returns ExitCode
	return try maybe() otherwise 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:7:9: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-as-a-match-arm-give -->
```maxon
type Box
	export var n = 0 as Count

	static function create() returns Box
		return Box{}
	end 'create'
end 'Box'

function main() returns ExitCode
	let pick = 1
	let b = match pick 'm'
		1 gives Box.create()
		default gives frobnicate(2)
	end 'm'
	return b.n as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:14:17: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-called-alone-in-a-try-block -->
<!-- skip: a handler's match on the combined error of several errors, by qualified case names, is not supported in minimaxon -->
<!-- positions: moved -->
```maxon
enum Failure implements Error
	bad
end 'Failure'

function main() returns ExitCode
	try 'work'
		let v = frobnicate(2)
		print("{v}")
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			// TODO: a handler's match on the combined error of several errors, by qualified case names, is not supported in minimaxon
			Failure.bad then return 3
		end 'kind'
	end 'handler'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:8:11: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-thrown-in-a-try-block -->
<!-- skip: a handler's match on the combined error of several errors, by qualified case names, is not supported in minimaxon -->
<!-- positions: moved -->
```maxon
enum Failure implements Error
	bad
end 'Failure'

function main() returns ExitCode
	try 'work'
		throw frobnicate(2)
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			// TODO: a handler's match on the combined error of several errors, by qualified case names, is not supported in minimaxon
			Failure.bad then return 3
		end 'kind'
	end 'handler'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:8:9: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-method-called-alone-in-a-try-block -->
<!-- skip: a handler's match on the combined error of several errors, by qualified case names, is not supported in minimaxon -->
<!-- positions: moved -->
```maxon
enum Failure implements Error
	bad
end 'Failure'

function main() returns ExitCode
	let c = frobnicate(2)
	try 'work'
		c.run()
	end 'work' otherwise (e) 'handler'
		match e 'kind'
			// TODO: a handler's match on the combined error of several errors, by qualified case names, is not supported in minimaxon
			Failure.bad then return 3
		end 'kind'
	end 'handler'
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:7:10: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-after-a-managed-array-literal-element -->
```maxon
type Box
	export var n = 0 as Count

	static function create() returns Box
		return Box{}
	end 'create'
end 'Box'

function main() returns ExitCode
	let xs = [Box.create(), frobnicate(2)]
	return xs.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:11:26: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-as-a-later-map-literal-value -->
```maxon
type Box
	export var n = 0 as Count

	static function create() returns Box
		return Box{}
	end 'create'
end 'Box'

function main() returns ExitCode
	let m = ["a": Box.create(), "b": frobnicate(2)]
	return m.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3004: <fragment>:11:35: call to undefined function 'frobnicate'
```

<!-- test: unknown-function-result-as-a-first-arm-give-beside-mismatched-known-arms -->
```maxon
type Box
	export var n = 0 as Count

	static function create() returns Box
		return Box{}
	end 'create'
end 'Box'

function main() returns ExitCode
	let pick = 1
	let b = match pick 'm'
		1 gives frobnicate(2)
		2 gives Box.create()
		default gives "text"
	end 'm'
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:12:10: match arms give incompatible types: 'String' vs 'Box'
```

<!-- test: unknown-function-result-as-a-ternary-arm-beside-a-function-value -->
<!-- positions: moved -->
```maxon
function double(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'double'

function main() returns ExitCode
	let c = true
	let f = double if c else frobnicate(2)
	print("{f(1)}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3004: <fragment>:8:27: call to undefined function 'frobnicate'
```

<!-- test: unknown-label -->
<!-- positions: moved -->
A `name:` label that matches no parameter is E3037.
```maxon
function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	return add(2, zzz: 3)
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3037: <fragment>:7:16: 'add' has no parameter named 'zzz'
```

<!-- test: multi-line-parameter-list-free-function -->
A parameter list may span lines: a line break inside the parentheses is layout, as it is inside a call's argument list.
```maxon
typealias Integer = int(i64.min to i64.max)

function add(a Integer, b Integer) returns Integer
	return try a + b otherwise panic("out of range")
end 'add'

function main() returns ExitCode
	let r = add(2, b: 3)
	return try r as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: multi-line-parameter-list-method-and-static -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function plus(a Integer, b Integer) returns Integer
		return try self.n + a + b otherwise panic("out of range")
	end 'plus'
end 'Box'

function main() returns ExitCode
	let box = Box.create(10)
	let r = box.plus(3, b: 4)
	return try r as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
17
```

<!-- test: multi-line-parameter-list-with-defaults -->
```maxon
typealias Integer = int(i64.min to i64.max)

function span(low Integer = 1, high Integer = 10) returns Integer
	return try high - low otherwise panic("out of range")
end 'span'

function main() returns ExitCode
	let r = span(high: 4)
	return try r as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: multi-line-parameter-list-interface-requirement -->
```maxon
typealias Integer = int(i64.min to i64.max)

interface Scaler
	function scale(factor Integer, offset Integer) returns Integer
end 'Scaler'

type Doubler implements Scaler
	var base as Integer

	static function create() returns Self
		return Self{base: 2}
	end 'create'

	function scale(factor Integer, offset Integer) returns Integer
		return try self.base * factor + offset otherwise panic("out of range")
	end 'scale'
end 'Doubler'

function run(s Scaler) returns Integer
	return s.scale(5, offset: 1)
end 'run'

function main() returns ExitCode
	let d = Doubler.create()
	return try run(d) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```
