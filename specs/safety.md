---
feature: safety
status: stable
keywords: panic, fault, safety, crash, runtime
category: runtime
---
# Runtime Safety: CPU Fault Diagnostics

## Documentation

When a Maxon program triggers a CPU fault — a nil pointer dereference — the runtime catches it
through the platform's fault-handler mechanism, prints a clean diagnostic to stderr, and exits with
status 2. Every native lane installs one: a vectored exception handler on **x64-Windows**, and a
`SIGSEGV`/`SIGBUS`/`SIGFPE` handler running on an alternate signal stack on **x64-Linux**,
**arm64-macOS** and **arm64-Linux**.

**A STACK OVERFLOW IS A PANIC.** A recursion that outgrows its thread's stack prints
`panic: stack overflow at rip=0x<address> diag_base=0x<address>` and exits 2 on every native lane. On
`wasm32-wasi` the engine owns the stack, so running out of it is wasmtime's own trap, like every other wasm
fault. The handler needs stack of its own once the thread's is spent: Windows reserves it with
`SetThreadStackGuarantee`, and a POSIX lane runs the handler on the thread's alternate signal stack. A
POSIX handler tells an overflow from a bad address by where the fault lands — within 64 KiB of the
stack pointer is the stack's own guard. A green thread's stack does not overflow this way and has no guard
page: its prologue guard grows it first, up to 1 GiB, and a recursion that needs more stops there with the
same panic and exit code. A frame no prologue guard checks — a runtime body — runs inside the guard
margin the prologue guards keep clear, and the build proves every chain of such frames fits that margin and
refuses a recursion among them (E5004, `specs/stack-guard-pages.md`). The OS-backed stacks — the main
thread's, every OS thread's, the signal stack and the per-M system stack — keep real guard regions, and a
fault there reports the same panic.

A fault on a green thread is covered the same way: every OS thread registers its own alternate signal
stack on the POSIX lanes, and on Windows every green thread's stack keeps the OS's reservation clear below
its guard word, where the kernel builds a faulting thread's exception record.

The fault-handler infrastructure does not yet support `recover()` — once a fault
fires, the process always exits.

Integer divide-by-zero is NOT one of these faults. `/` and integer `mod` are throwing
operations at the language level: a divide whose divisor cannot be proven non-zero
throws `DivisionByZero`, so the caller must handle it with `try ... otherwise` (or
propagate it). A divisor proven non-zero — a non-zero literal, or a ranged type whose
range excludes 0 — compiles to a bare divide with no check, and a `try` around it is refused (E3944).
A divisor the compiler holds as the constant 0 (`a / 0`) is rejected at compile time (E3103). Because the failure is
in the type system rather than in a CPU trap, the behavior is identical on every
target: x64 does not rely on the `idiv` `#DE`, AArch64 does not hand back the 0
`SDIV`/`UDIV` produce for a zero divisor, and `wasm32-wasi` does not trap-exit **3** past a fault
handler that never sees a wasm trap. The fault handler still classifies a stray `SIGFPE` it
happens to receive (e.g. a floating-point trap) to a divide-by-zero panic, but a
correctly compiled integer divide never reaches it. The nil-pointer
(`SIGSEGV`/`SIGBUS`) path traps identically on both architectures, so the
`force-segfault` test runs on every native lane.

Float `/` is IEEE's. `x / 0.0` is `±inf` and `0.0 / 0.0` is `NaN`, whether the divisor is a literal or a
value the compiler cannot see: a float division throws nothing, refuses no divisor, and a `try` around
one is refused because it cannot fail (E3944). The sign of a zero divisor, `0.0` or `-0.0`, gives the sign of the
infinity. Float `mod` does not exist (`mod` is integer-only).

**`i64.min / -1` DOES NOT FIT, ON EVERY TARGET.** `DivisionByZero` is about the
DIVISOR being zero and says nothing about a quotient that does not fit: `i64.min / -1` is
`i64.max + 1`, so `/` has no value to return. It is not a panic of its own: it fails with
`overflow`, which a `try` catches. A `try (a / b) otherwise …` takes its fallback at `i64.min / -1`
as it does at a zero divisor, and `otherwise panic("integer overflow")` makes the stop the program's own,
with exit 2.

**`i64.min mod -1` IS `0`, ON EVERY TARGET.** The remainder has an answer where the quotient does
not: `a mod -1` is `0` for EVERY `a`, because truncated division gives
`a - (-1)·trunc(a / -1) = a - a`. So `mod` tests only its divisor, and `/` needs both operands. A
divisor the compiler proves is neither `0` nor `-1` — a literal, or a ranged type excluding both —
compiles to a bare divide with no guard, so the cost is paid only where the proof runs out.

⚠ A `try (a mod b) otherwise …` is still REQUIRED when the divisor could be `0` (that error is
real), but at `-1` the fallback never runs — there is nothing to catch, and a case written as though
it fires asserts the opposite of the rule.

**A RANGED VALUE REACHES A DIVIDE ONLY THROUGH A CHECK.** A type that excludes `0` makes `100 / d` a bare divide, so
no value outside the range may reach `d`. Arithmetic that can leave the range, and a cast into it, are written
with `try`; where the program has no recovery it is `try ... otherwise panic("out of range")`, and the zero
stops the program there, before any parameter, store or field holds it.

## Tests

The runner holds a fault's or a panic's stderr to its panic line: it leaves out the `Stack trace:` lines of a
block, the `at rip=… diag_base=…` suffix of a fault and the trace that follows the line, whose offsets move with
every change of the code. It does hold the trace to its form: a native program that dies must write one, of its own
build, with offsets inside its code. A frame line in a block is read as documentation and pins nothing.

<!-- test: divide-by-zero -->
### Integer divide-by-zero throws DivisionByZero, caught with try/otherwise
```maxon
typealias Integer = int(i64.min to i64.max)

// An opaque source so the divisor is possibly-zero (the compiler cannot fold it,
// so `100 / zero` is a throwing operation rather than a compile-time `a / 0` error).
function opaque(x Integer) returns Integer
	return x
end 'opaque'

function main() returns ExitCode
	let zero = opaque(0)
	var result = 0 as Integer
	try 'work'
		result = 100 / zero
	end 'work' otherwise (e) 'handle'
		match e 'kind'
			divisionByZero then result = 42
			overflow or
			negativeShift then panic("out of range")
		end 'kind'
	end 'handle'
	return try result as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: mod-by-zero -->
### Integer modulo-by-zero throws DivisionByZero, caught with try/otherwise
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(x Integer) returns Integer
	return x
end 'opaque'

function main() returns ExitCode
	let zero = opaque(0)
	let result = try (5 mod zero) otherwise 7
	return result as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: float-divide-by-zero-is-infinity -->
A float division by a possibly-zero divisor is IEEE's: it gives an infinity and no error. `opaque` hides the zero from the compiler, so `100.0 / zero` is a division at run time and its quotient is `inf`.
```maxon
typealias Float = float(f64.min to f64.max)

function opaque(x Float) returns Float
	return x
end 'opaque'

function main() returns ExitCode
	let zero = opaque(0.0)
	let q = 100.0 / zero
	print("{q}\n")
	return 0
end 'main'
```
```stdout
inf
```
```exitcode
0
```

### An integer divide in the expression form

A `try (…) otherwise (e) 'label' … end` binds the `DivisionByZero` of an integer divide, and a `match e` discriminates it.

<!-- test: divide-by-zero-expression-form -->
### An integer divide's DivisionByZero is bound and discriminated by match
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(x Integer) returns Integer
	return x
end 'opaque'

function main() returns ExitCode
	let zero = opaque(0)
	var result = 0 as Integer
	// A STATEMENT-position `try`, which is what the block form's `result = 100 / zero` body amounts to.
	// The quotient is discarded, and the throw survives that: what raises the error is the divisor test
	// feeding the fork, not the divide whose value nobody reads.
	try (100 / zero) otherwise (e) 'handle'
		match e 'kind'
			divisionByZero then result = 42
			overflow or
			negativeShift then panic("out of range")
		end 'kind'
	end 'handle'
	return result as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: error.a-try-over-a-float-divide-is-refused-as-one-that-cannot-fail -->
### A `try` over a float divide is refused: it cannot fail
```maxon
typealias Float = float(f64.min to f64.max)

function opaque(x Float) returns Float
	return x
end 'opaque'

function main() returns ExitCode
	let zero = opaque(0.0)
	var result = 0 as FullRangeInt
	try (100.0 / zero) otherwise (e) 'handle'
		match e 'kind'
			divisionByZero then result = 42
			overflow or
			negativeShift then panic("out of range")
		end 'kind'
	end 'handle'
	return result as ExitCode
end 'main'
```
```maxoncstderr
error E3944: <fragment>:11:2: '100.0 / zero' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

### A run-time `-0.0` divisor gives `-inf`

<!-- test: float-divide-by-runtime-negative-zero-is-negative-infinity -->
A float division by a run-time negative zero is IEEE's: the quotient takes the sign of the zero and is `-inf`.
```maxon
typealias Float = float(f64.min to f64.max)

function opaque(x Float) returns Float
	return x
end 'opaque'

function main() returns ExitCode
	let negZero = opaque(-0.0)
	let q = 1.0 / negZero
	print("{q}\n")
	return 0
end 'main'
```
```stdout
-inf
```
```exitcode
0
```

### A possibly-zero divisor without `try` is refused (E3057)

The divide is a throwing operation, so a bare one drops an error flag the caller never reads.
The message names DIVISION rather than borrowing the array accessor's wording.

<!-- test: error.divide-without-try -->
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(x Integer) returns Integer
	return x
end 'opaque'

function main() returns ExitCode
	let d = opaque(7)
	let q = 100 / d
	return try q as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3057: specs/safety/error.divide-without-try.maxon:10:14: the divisor of '/' may be 0; handle the failure with 'try', or guard it with 'if d != 0'
```

<!-- test: error.mod-without-try -->
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(x Integer) returns Integer
	return x
end 'opaque'

function main() returns ExitCode
	let d = opaque(7)
	let r = 100 mod d
	return r as ExitCode
end 'main'
```
```maxoncstderr
error E3057: specs/safety/error.mod-without-try.maxon:10:14: the divisor of 'mod' may be 0; handle the failure with 'try', or guard it with 'if d != 0'
```

### A `try` over a parenthesized name

`try (v)` names no operation: a name is a lookup, and a throwing call bound earlier to another name is that call's own to handle. The first case below refuses a `try` over a local that cannot fail. The second refuses the earlier throwing call where it was bound without a `try`, so a later `try (a)` has no call to claim and its fallback is never taken for the array's failure.

<!-- test: error.try-over-a-parenthesized-non-call -->
`try (v) otherwise 99` covers a plain local, which cannot fail, so the `try` handles a failure that never happens and is refused (E3944). The refusal is at the `try`, not at the non-throwing `opaque` whose call bound the local.
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(x Integer) returns Integer
	return x
end 'opaque'

function main() returns ExitCode
	let v = opaque(5)
	let w = try (v) otherwise 99
	print("{w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: <fragment>:10:10: 'v' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.a-throwing-call-bound-without-a-try-is-refused-before-a-try-over-its-name -->
A throwing call whose result is bound without a `try` is refused at the call (E3057), so a later `try (a)` has no earlier call to claim: the failure of `arr.get(2)` is never left for another `try` to cover.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

function main() returns ExitCode
	var arr = IntArray.create(0)
	arr.push(7)
	let a = arr.get(2)
	let w = try (a) otherwise 99
	print("{w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:9:17: 'arr.get(2)' needs 2 < arr.count(), which is not known here: guard it with 'if 2 < arr.count()', or check it with 'try arr.get(2) otherwise …'
```

### An integer divisor the compiler HOLDS as 0 is never recoverable — it is E3103

A throw the program could catch would be a lie about a divide that can only ever fail, so a
provably-zero integer divisor is rejected outright rather than routed to `DivisionByZero`. A float
divisor of zero is not refused: `x / 0.0` is `inf` and `x / -0.0` is `-inf`, as IEEE says.

<!-- test: error.divide-by-constant-zero -->
```maxon
function main() returns ExitCode
	let a = 12
	let q = a / 0
	return q as ExitCode
end 'main'
```
```maxoncstderr
error E3103: <fragment>:4:12: division by zero: the divisor of '/' is always 0
```

<!-- test: error.mod-by-constant-zero -->
```maxon
function main() returns ExitCode
	let a = 12
	let r = a mod 0
	return r as ExitCode
end 'main'
```
```maxoncstderr
error E3103: <fragment>:4:12: division by zero: the divisor of 'mod' is always 0
```

<!-- test: error.divide-by-a-folded-mod-of-minus-one -->
⭐ **THE FOLD MUST SURVIVE THE OVERFLOW GUARD.** `a mod -1` is `0` for every `a`, so the parser
holds this `z` as the constant `0` and the divide by it is refused at COMPILE time — exactly as
`error.divide-by-let-bound-zero` below is. It is pinned because the overflow guard is how it could break: `-1` is
the only constant divisor that leaves the bare route for a guarded expansion, and an expansion that
forgot to record its fold would silently turn this compile-time refusal into a runtime `DivisionByZero`
a `try` could swallow. The fold needs no constant DIVIDEND, because the answer does not depend on
one.
```maxon
function main() returns ExitCode
	let z = 10 mod -1
	let q = 100 / z
	return q as ExitCode
end 'main'
```
```maxoncstderr
error E3103: <fragment>:4:14: division by zero: the divisor of '/' is always 0
```

<!-- test: error.divide-by-let-bound-zero -->
```maxon
function main() returns ExitCode
	let a = 12
	let zero = 0
	let q = a / zero
	return q as ExitCode
end 'main'
```
```maxoncstderr
error E3103: <fragment>:5:12: division by zero: the divisor of '/' is always 0
```

<!-- test: float-divide-by-constant-zero-is-infinity -->
A float division by a literal zero is accepted and is IEEE's: `12.0 / 0.0` is `inf`.
```maxon
function main() returns ExitCode
	let a = 12.0
	let q = a / 0.0
	print("{q}\n")
	return 0
end 'main'
```
```stdout
inf
```
```exitcode
0
```

<!-- test: float-divide-by-negative-constant-zero-is-negative-infinity -->
A float division by a literal negative zero is accepted and is IEEE's: `12.0 / -0.0` is `-inf`.
```maxon
function main() returns ExitCode
	let a = 12.0
	let q = a / -0.0
	print("{q}\n")
	return 0
end 'main'
```
```stdout
-inf
```
```exitcode
0
```

### `i64.min mod -1` is `0`, through every door a `mod` has

Three doors reach a `mod`, they are decided by what the compiler can prove about the DIVISOR, and on
x64 a bare `idiv` makes **all three die** — so all three are pinned. `-1` is not a special divisor to the
language; it is only special to `idiv`, and the point of these cases is that nothing about the
answer depends on which door the program came through.

They run on **every** target, which is the other half of the claim: `wasm32-wasi` passes the first
of them natively (`i64.rem_s` is defined to answer 0) and arm64's `sdiv`+`msub` computes it too, so
a green x64 lane beside them is what makes the answer the LANGUAGE's rather than one backend's.

<!-- test: mod-at-int-min-by-minus-one-is-zero -->
#### Door 1 — a divisor the compiler cannot prove non-zero (the throwing `mod`)
⚠ The `otherwise` is DEAD WEIGHT here and `77` must never be seen. It is spelled only because a
possibly-zero divisor makes `mod` fallible (E3057 without it); the divide-by-`-1` it is wrapped
around does not throw, because its answer exists.
```maxon
typealias Integer = int(i64.min to i64.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let n = ident(i64.min)
	let d = ident(-1)
	let r = try (n mod d) otherwise 77
	print("r={r}\n")
	return 0
end 'main'
```
```stdout
r=0
```
```exitcode
0
```

<!-- test: mod-by-a-minus-one-literal-is-zero -->
#### Door 2 — a literal `-1` divisor, so no `try` at all
The compiler proves the divisor non-zero, so this `mod` is TOTAL and a `try` around it would be
refused. It nonetheless has to answer `0` rather than fault — the door the fallible-division rule
never touches.
```maxon
typealias Integer = int(i64.min to i64.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let n = ident(i64.min)
	let r = n mod -1
	print("r={r}\n")
	return 0
end 'main'
```
```stdout
r=0
```
```exitcode
0
```

<!-- test: mod-by-a-ranged-divisor-that-admits-minus-one-is-zero -->
#### Door 3 — a ranged divisor that excludes `0` but ADMITS `-1`
`int(-1 to -1)` is the shape that shows "excludes zero" was never the same proof as "cannot
overflow": it earns the bare divide by the fallible-division rule and is `-1` every time. The
DIVISOR reaches `remainder` through a checked cast into `NegativeOne`, written `try ... otherwise panic("out of range")`:
the cast holds the caller to the range the proof read, and `-1` passes it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NegativeOne = int(-1 to -1) implements Integer

function ident(v Integer) returns Integer
	return v
end 'ident'

function remainder(n Integer, d NegativeOne) returns Integer
	return n mod d
end 'remainder'

function main() returns ExitCode
	let n = ident(i64.min)
	let d = ident(-1)
	let r = remainder(n, d: try d as NegativeOne otherwise panic("out of range"))
	print("r={r}\n")
	return 0
end 'main'
```
```stdout
r=0
```
```exitcode
0
```

<!-- test: mod-by-minus-one-is-zero-for-every-dividend -->
#### The guard reads the DIVISOR and never the dividend
`i64.min` is the only dividend that made `idiv` fault, so a guard could pass Door 1 while still
being keyed on the dividend. These three are `0` for the same reason `i64.min` is — `a mod -1`
does not depend on `a` — and a positive, a negative and a zero dividend together say so.
```maxon
typealias Integer = int(i64.min to i64.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let d = ident(-1)
	let a = try (ident(100) mod d) otherwise 77
	let b = try (ident(-7) mod d) otherwise 77
	let c = try (ident(0) mod d) otherwise 77
	print("a={a} b={b} c={c}\n")
	return 0
end 'main'
```
```stdout
a=0 b=0 c=0
```
```exitcode
0
```

<!-- test: mod-guard-passes-a-wide-dividend-through-untouched -->
#### ⭐⭐ The mask is `-1` AT ITS FULL WIDTH — the half every case above is blind to (X5)
Every case above answers `0`, and `0` is what a BROKEN mask produces too: the guard's `mask =
(d == -1) - 1` is `and`ed into the dividend, so a mask that is short, truncated or zero-extended still
lands on `0` for the very divisor these cases pin. The mask's `-1` arm — the one that must leave the
dividend ALONE — is only observable when the divisor is ordinary and the dividend has bits the mask
could drop. `4198346131161219195` is a 62-bit number, so it has 30 significant bits above the low 32
and a mask of
`0x00000000FFFFFFFF` answers `123` (the low limb alone) where the language answers `161219195`.

A mask `add` folded to an immediate that drops the operand WIDTH, reading an i1 compare result, lets
the backend re-derive that width as 32 bits: `r=123` on `wasm32-wasi`, and invisible on x64, whose
registers are 64-bit whatever the Std type says. This is the case that makes the mask's width the
LANGUAGE's rather than one backend's, which is also why the dividend is a `mod` a real program performs
— the shortest-round-trip float printer divides exactly this way (`__bigDivModSmall`).
```maxon
typealias Integer = int(i64.min to i64.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let n = ident(4198346131161219195)
	let d = ident(1000000000)
	let q = try (n / d) otherwise 77
	let r = try (n mod d) otherwise 77
	print("q={q} r={r}\n")
	return 0
end 'main'
```
```stdout
q=4198346131 r=161219195
```
```exitcode
0
```

<!-- test: error.try-over-a-total-mod-names-the-operator -->
A `try` over `n mod -1` is refused: the divisor `-1` is not zero, so the `mod` cannot fail and the `try` handles a failure that never happens (E3944). The message names the expression the author wrote.
```maxon
typealias Integer = int(i64.min to i64.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let n = ident(i64.min)
	let r = try (n mod -1) otherwise 5
	print("{r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: <fragment>:10:10: 'n mod -1' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.try-over-a-total-quotient-names-the-operator -->
A divisor that is a sum of ranged values carries the interval their ranges give, so `n + 1` over `int(0 to 100)` is `1 … 101` and excludes 0. The `try` over the quotient is refused (E3944) and the message names the quotient the author wrote.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Count = int(0 to 100)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let x = try ident(70) as Count otherwise panic("out of range")
	let n = try ident(7) as Count otherwise panic("out of range")
	let q = try (x / (n + 1)) otherwise 5
	print("{q}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: <fragment>:13:10: 'x / (n + 1)' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: mod-by-a-ranged-divisor-below-minus-one-is-a-bare-idiv -->
#### A range that excludes BOTH `0` and `-1` still buys the unguarded divide
The proof is what keeps the guard off the common path, so its precision is worth a case: `int(i64.min
to -2)` is wholly negative — it admits neither hazard — and `specs/division.md`'s
`ranged-divisor-excluding-minus-one-is-still-a-bare-idiv` is the case whose emitted code holds no
`cmp`. Here the point is only that a NEGATIVE divisor is not treated as suspicious merely for
being negative: `-13 mod -5` is `-3`, the remainder taking the DIVIDEND's sign.
```maxon
typealias BelowMinusOne = int(i64.min to -2)

function remainder(n BelowMinusOne, d BelowMinusOne) returns Integer
	return (n mod d) as Integer
end 'remainder'

function main() returns ExitCode
	print("r={remainder(-13, d: -5)}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
r=-3
```
```exitcode
0
```

### ⭐⭐ The premise the divide's proof rests on, ENFORCED

`/` and `mod` are throwing operations, and a divisor **proven** non-zero compiles to a bare `idiv`
with no check and no `try` spellable. One of the two things that can constitute the proof is *a ranged
type whose range excludes 0*, so a `NonZero` parameter, store or field is itself the proof and no zero
may reach it. The compiler keeps that true by what it asks of the program: arithmetic that can leave a
range, and a cast into one, are written with `try`, and where the program has no recovery that is
`try ... otherwise panic("out of range")`. A zero computed there stops the program at the computation,
before any parameter, store or field holds it, so the `idiv` after is bare and its proof is true.

The cases below pin each door a value goes through into a slot whose type excludes zero.

⚠⚠ **THE `mod` HALF IS THE SAME PREMISE, NOT A SECOND ONE.** `i64.min mod -1` comes back as `0`
wherever the compiler's proof runs — and the proof reads a divisor's DECLARED RANGE. So a
`d BelowMinusOne` parameter (`int(i64.min to -2)`, a range that rules out both of `idiv`'s hazards)
is reached by a runtime `-1` only through a cast that refuses it, as a `NonZero` is by a zero.

⚠⚠ **NO PROGRAM REACHES THE DIVIDE FAULT.** Every door that carries a value into a slot whose type
excludes zero checks the range where the value lands, and the cases below pin each door. A quotient
that does not fit is a failure of the divide, not a fault:
`int-min-over-minus-one-does-not-fit-and-stops-a-try-without-a-handler` and
`a-checked-divide-takes-its-fallback-at-int-min-over-minus-one` pin it.

<!-- test: a-computed-zero-is-stopped-before-it-reaches-a-call -->
A zero computed into a `NonZero` argument of a call stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the parameter and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function divide(n NonZero, d NonZero) returns Integer
	return (n / d) as Integer
end 'divide'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	print("{divide(10, d: try one - one otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-reaches-a-call.test:16: out of range
```

<!-- test: a-cast-that-admits-minus-one-is-stopped-before-the-remainder -->
An `Integer` reaches a `BelowMinusOne` parameter only through a checked cast, written `try ... otherwise panic("out of range")`. The runtime `-1` fails that cast, so it never reaches `remainder` (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias BelowMinusOne = int(i64.min to -2)

function ident(v Integer) returns Integer
	return v
end 'ident'

function remainder(n BelowMinusOne, d BelowMinusOne) returns Integer
	return (n mod d) as Integer
end 'remainder'

function main() returns ExitCode
	let bad = ident(-1)
	print("{remainder(i64.min, d: try bad as BelowMinusOne otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-cast-that-admits-minus-one-is-stopped-before-the-remainder.test:16: out of range
```

<!-- test: a-computed-value-above-minus-two-is-stopped-before-it-reaches-the-remainder -->
A difference of `BelowMinusOne`s does not stay in `BelowMinusOne`: `a - a - a` is `3` here. Written `try ... otherwise panic("out of range")` it fails and stops the program before the value reaches `remainder` (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias BelowMinusOne = int(i64.min to -2)

function ident(v Integer) returns Integer
	return v
end 'ident'

function remainder(n BelowMinusOne, d BelowMinusOne) returns Integer
	return (n mod d) as Integer
end 'remainder'

function main() returns ExitCode
	let a = try ident(-3) as BelowMinusOne otherwise panic("out of range")
	print("{remainder(i64.min, d: try a - a - a otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-value-above-minus-two-is-stopped-before-it-reaches-the-remainder.test:16: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-is-pushed-to-a-nonzero-array -->
A zero computed into a `NonZero` array element stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the array and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Offset = int(-50 to 100)

typealias NonZero = int(1 to i64.max)

typealias NonZeroArray = Array with NonZero

function ident(v Offset) returns Offset
	return v
end 'ident'

function main() returns ExitCode
	var xs = NonZeroArray.create(0)
	xs.push(try -ident(0) otherwise panic("out of range"))
	let d = xs.get(0)
	print("before\n")
	return 100 / d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-pushed-to-a-nonzero-array.test:14: out of range
```

<!-- test: error.resize-cannot-expose-a-zero-to-a-non-zero-alias -->
#### `resize` refuses an element range that excludes its zero

Growing an array *exposes* zero-initialized slots, and a zero is an element only while the element type
admits it. An `Array with NonZero` would acquire a `0` element with no value crossing any door, and
`100 / d` is a bare `idiv` because the compiler believes `NonZero` — so `resize` is refused, as it is for a
MANAGED element it cannot invent, with **E3106**; `growFilled` supplies a value the type admits.

```maxon
typealias NonZero = int(1 to i64.max)

typealias NonZeroArray = Array with NonZero

function main() returns ExitCode
	var xs = NonZeroArray.create(0)
	xs.resize(1)
	let d = try xs.get(0) otherwise 1
	print("before\n")
	return 100 / d
end 'main'
```
```maxoncstderr
error E3106: specs/safety/error.resize-cannot-expose-a-zero-to-a-non-zero-alias.maxon:8:5: 'resize' is refused for an array of 'NonZero': it may grow, and the grown slots are zero and zero is not a value of 'NonZero'. Shrink with 'truncate(n)'; grow with 'push(value)' or 'growFilled(n, value:)'
```

⭐⭐ **NO DOOR LEAKS, AND THE TWO CASES BELOW PIN THE WHOLLY-NEGATIVE RANGES.** The claim above rests
on every door into a ranged binding checking its range, including for a **wholly NEGATIVE** divisor
range: `int(-100 to -1)` and `int(i64.min to -2)` each rule out one or both of `idiv`'s hazards, and a
cast into either is checked (`specs/ranged-typealias.md`'s `negative-upper-bound-cast-is-checked` owns
the rule). Both hazards are reachable that way, so both are pinned here — the SAME hazard as the
array-element store above, through a door that is shut. `resize` hands back no slot that no value
crossed into: it is refused for a range that excludes 0.

⚠ **A LOOP IS NOT A SECOND SUCH PRODUCER.** Every rebind of a loop-carried ranged `var` checks the value
it stores, so the variable holds only values its type admits;
`a-loop-carried-divisor-is-stopped-at-the-rebind` below pins it.

<!-- test: a-zero-cast-into-a-negative-range-is-stopped-before-the-divide -->
`int(-100 to -1)` excludes `0`, so `100 / d` is a bare division with no `try` to write. The runtime `0` fails the checked cast into it, written `try ... otherwise panic("out of range")`, so it stops the program before the divide (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NegativeOnly = int(-100 to -1)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let z = ident(0)
	let d = try z as NegativeOnly otherwise panic("out of range")
	let q = 100 / d
	print("q={q}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-zero-cast-into-a-negative-range-is-stopped-before-the-divide.test:12: out of range
```

<!-- test: a-minus-one-cast-into-a-range-below-minus-one-is-stopped-before-the-remainder -->
`BelowMinusOne` excludes both divisors that make a bare `idiv` fail, so `n mod d` is bare. A runtime `-1` fails the checked cast into it, written `try ... otherwise panic("out of range")`, so `i64.min mod -1` is never computed (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias BelowMinusOne = int(i64.min to -2)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let bad = ident(-1)
	let d = try bad as BelowMinusOne otherwise panic("out of range")
	let r = i64.min mod d
	print("r={r}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-minus-one-cast-into-a-range-below-minus-one-is-stopped-before-the-remainder.test:12: out of range
```

<!-- test: int-min-over-minus-one-does-not-fit-and-stops-a-try-without-a-handler -->
`i64.min / -1` is `i64.max + 1`, which no `Integer` holds. The divisor `NegativeOne` excludes 0, so the divide throws only the overflow, and `try ... otherwise panic("integer overflow")` turns it into the program's own panic inside `divide` (exit 2).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NegativeOne = int(-1 to -1) implements Integer

function ident(v Integer) returns Integer
	return v
end 'ident'

// The divisor's range excludes 0, so no `DivisionByZero` is possible — that error is about the
// DIVISOR, and says nothing about a quotient that does not fit. `i64.min / -1` is `i64.max + 1`.
function divide(n Integer, d NegativeOne) returns Integer
	return try n / d otherwise panic("integer overflow")
end 'divide'

function main() returns ExitCode
	let n = ident(i64.min)
	// Opaque, so the divide is not folded or rewritten as a negation.
	let d = ident(-1)
	print("{divide(n, d: try d as NegativeOne otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at int-min-over-minus-one-does-not-fit-and-stops-a-try-without-a-handler.test:13: integer overflow
```

<!-- test: a-checked-divide-takes-its-fallback-at-int-min-over-minus-one -->
`i64.min / -1` has no representable quotient, and the divide the compiler cannot prove safe is checked: the overflow is thrown into the `try`, so the fallback `77` answers and the program goes on.
```maxon
typealias Integer = int(i64.min to i64.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let n = ident(i64.min)
	let d = ident(-1)
	print("before\n")
	let q = try (n / d) otherwise 77
	print("q={q}\n")
	return 0
end 'main'
```
```stdout
before
q=77
```
```exitcode
0
```

<!-- test: a-loop-carried-divisor-is-stopped-at-the-rebind -->
A `var` of type `NonZero` rebound in a loop must keep its range: `d - 1` is `0` here, and written `try ... otherwise panic("out of range")` it stops the program at the rebind (exit 2, nothing printed), so the `100 / d` after the loop never runs.
```maxon
typealias NonZero = int(1 to i64.max)

function seed(n NonZero) returns NonZero
	return n
end 'seed'

function main() returns ExitCode
	var d = seed(1)
	var i = 0 as FullRangeInt
	while i < 1 'lp'
		d = try d - 1 otherwise panic("out of range")
		i = i + 1
	end 'lp'
	return 100 / d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-loop-carried-divisor-is-stopped-at-the-rebind.test:12: out of range
```

<!-- test: unbounded-recursion-panics-with-stack-overflow -->
A recursion with no base case outgrows its thread's stack. The program stops with the
fault's panic line and exits 2. `wasm32-wasi` is
excluded because the engine owns that stack: running out of it is wasmtime's own trap.
```maxon
typealias Depth = int(0 to i64.max)

function descend(depth Depth) returns Depth
	return try descend(try depth + 1 otherwise panic("out of range")) + 1 otherwise panic("out of range")
end 'descend'

function main() returns ExitCode
	let reached = descend(0)
	print("{reached}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic: stack overflow
```

<!-- test: unbounded-recursion-on-a-green-thread-panics-with-stack-overflow -->
<!-- runs: alone -->
The `sleep` runs the scheduler, which puts `main` on a green thread, whose stack grows on demand instead of
faulting. Growth stops at 1 GiB, and the recursion that asks for more stops with the same line and
exit code as one that runs an OS thread's stack out — reported from the frame whose entry asked. The case
grows a stack to that limit and the last growth holds both copies, so it runs with no other case beside it.
`wasm32-wasi` is excluded: its `sleep` is a blocking host wait with no scheduler behind it, so `main` stays
on the engine's own call stack and running out of that is wasmtime's own trap.
```maxon
typealias Depth = int(0 to i64.max)

function descend(depth Depth) returns Depth
	return try descend(try depth + 1 otherwise panic("out of range")) + 1 otherwise panic("out of range")
end 'descend'

function main() returns ExitCode
	sleep(1)
	let reached = descend(0)
	print("{reached}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic: stack overflow
```

<!-- test: force-segfault -->
<!-- tier: stdlib -->
<!-- unsupported-targets: arm64-macos -->

⭐⭐ **THE ONLY CASE THAT CAN REACH THE FAULT HANDLER ON PURPOSE.** Every other route into
`mrt_fault_thunk` is a compiler BUG, so without `__Builtins.forceSegfault()` the whole thunk would be code
no suite could exercise: green everywhere, and unmeasured. The intrinsic lowers to
`maxon_force_segfault`, whose body is Maxon source the compiler reads out of `runtime/FaultProbe.maxon`
(`specs/runtime-source-tier.md`): a `__Raw.storeWord` through address 0, which the handler's
EXCEPTION_ACCESS_VIOLATION arm turns into this line and exit 2.

`__Builtins` is callable only from a source file under `stdlib/` or `runtime/` (E3185), and the intrinsic has
no public replacement, so this case and the three below that call it compile as library-tier source.
`wasm32-wasi` installs no fault handler, and a store through address 0 succeeds in linear memory, so the intrinsic is refused there with E3104 and these cases are counted skips.

### Deliberate access violation produces a clean panic
```maxon
function main() returns ExitCode
	__Builtins.forceSegfault()
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic: nil pointer or invalid memory access
Stack trace:
  in maxon_force_segfault
  in main
  in mrt_start
```

<!-- test: force-segfault-macos -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux -->

### Deliberate access violation produces a clean panic (arm64-macOS)
⚠⚠ **A Mach-O RUNS ONLY ON macOS**, so on any other host the runner reports this NOT RUN and refuses to
count it — which is why its target list excludes every other lane rather than marking it as a restriction
about the FEATURE.

⭐ **ON arm64-macOS IT ANSWERS WITH THE x64 CASE ABOVE'S LINE AND EXIT CODE.** The handler
reads Darwin's `ucontext` and reports the same panic, so the two cases are one claim about the fault path
rather than one claim and one placeholder.

⚠ The raw line carries `at rip=… diag_base=…`, whose addresses move with every link; the runner normalizes
that suffix away, which is why the assertion below is the same text the x64 case asserts.
```maxon
function main() returns ExitCode
	__Builtins.forceSegfault()
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic: nil pointer or invalid memory access
Stack trace:
  in maxon_force_segfault
  in main
  in mrt_start
```

<!-- test: force-segfault-on-a-green-thread -->
<!-- tier: stdlib -->
The fault happens on a coroutine's stack while the handler runs elsewhere — on the machine's system stack on
Windows, and on the machine's signal stack on a POSIX lane — and the program still stops with the fault's panic line
and exit 2.

⚠ **THE COROUTINE GROWS ITS STACK BEFORE IT FAULTS.** The kernel's dispatch of a hardware exception puts the
processor's saved state on the faulting stack below the fault — over 12 KB on a host with AMX — and the seed
stack of an x64-windows green thread is 8 KiB. A dispatch that does not fit above the stack's bottom is a fatal
error of its own, so the case recurses first: the stack is grown, and not shrunk before the thread next parks, by
the time the fault is raised from a shallow frame, and the dispatch fits on every host.
```maxon
typealias Integer = int(i64.min to i64.max)

function descend(depth Integer) returns Integer
	Scheduler.yield()
	if depth == 0 'bottom'
		return 0
	end 'bottom'
	return try descend(try depth - 1 otherwise panic("out of range")) + 1 otherwise panic("out of range")
end 'descend'

function faultOnAGreenThread() returns ExitCode
	if descend(1000) != 1000 'grownWrongly'
		return 2
	end 'grownWrongly'
	__Builtins.forceSegfault()
	return 0
end 'faultOnAGreenThread'

function main() returns ExitCode
	let p = async faultOnAGreenThread()
	let r = await p
	return r
end 'main'
```
```exitcode
2
```
```stderr
panic: nil pointer or invalid memory access
```

<!-- test: force-segfault-name-is-free-outside-the-function-space -->
⭐⭐ **THE RESERVATION'S OTHER SIDE, AND IT IS THE HALF THAT KEEPS IT HONEST.** `maxon_force_segfault` is
reserved in exactly ONE name space — a FREE FUNCTION's, the one the compiler's own entry point occupies
(`runtime/FaultProbe.maxon`). A field, a parameter, a METHOD, a local and an enum case all take the word
here and the program runs.

⚠ **THE HAZARD IS THE FREE-FUNCTION DIRECTORY CONTEST AND NOTHING ELSE**, so nothing else is refused. A
method is already keyed `Holder.maxon_force_segfault`, an enum case is reachable only as `Marker.<case>`, and
a local, a parameter and a field mint no symbol at all — none of them can reach `isContestedFreeFunction`, so
refusing them would buy nothing and cost a legal program. It is the line `reserved-self.md` draws for `self`
one rule over, where a type-qualified case may take the word the receiver rule refuses everywhere else.

⚠ `main` returns 7 + 35, so a compiler that dropped either half of the program answers differently rather
than exiting 0 by accident.
```maxon
typealias Small = int(0 to 100)

type Holder
	var maxon_force_segfault as Small

	static function make(maxon_force_segfault Small) returns Holder
		return Self{maxon_force_segfault: maxon_force_segfault}
	end 'make'

	function held() returns Small
		return self.maxon_force_segfault
	end 'held'
end 'Holder'

type Echo
	var seed as Small

	static function make(seed Small) returns Echo
		return Self{seed: seed}
	end 'make'

	function maxon_force_segfault() returns Small
		return self.seed
	end 'maxon_force_segfault'
end 'Echo'

enum Marker
	other
	maxon_force_segfault
end 'Marker'

function main() returns ExitCode
	let maxon_force_segfault = 7 as Small
	let h = Holder.make(maxon_force_segfault)
	let e = Echo.make(h.held())
	var bump = 0 as Small
	match Marker.maxon_force_segfault 'which'
		other then bump = 0
		maxon_force_segfault then bump = 35
	end 'which'
	return (e.maxon_force_segfault() + bump) as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: a-program-function-named-like-the-fault-probe-does-not-capture-the-intrinsic -->
<!-- tier: stdlib -->
A free function of the fault probe's name is an ordinary declaration of the program's own. It is declared in a subdirectory and exported, and `main` calls it after the intrinsic. The intrinsic reaches the runtime's probe and not the program's function, so the fault is the access violation the handler reports (exit 2, nothing printed).
```maxon
// --- file: sub/probe.maxon
export function maxon_force_segfault()
	print("not the compiler's")
end 'maxon_force_segfault'
// --- file: main.maxon
function main() returns ExitCode
	__Builtins.forceSegfault()
	sub.maxon_force_segfault()
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic: nil pointer or invalid memory access
```

<!-- test: a-computed-zero-is-stopped-before-it-is-stored-as-a-map-value -->
A zero computed into a `NonZero` map value stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the map and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

typealias NonZeroMap = Map with (Count, NonZero)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var m = NonZeroMap.create()
	m.upsert(1, value: try one - one otherwise panic("out of range"))
	let d = try m.get(1) otherwise 1
	print("before\n")
	return 100 / d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-stored-as-a-map-value.test:15: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-is-assigned-to-a-nonzero-var -->
A zero computed into a `NonZero` `var` stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the variable and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var d = try ident(5) as NonZero otherwise panic("out of range")
	d = try one - one otherwise panic("out of range")
	print("before\n")
	return 100 / d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-assigned-to-a-nonzero-var.test:13: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-is-stored-in-a-nonzero-field -->
A zero computed into a `NonZero` field stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the field and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

type Holder
	export var d = 1 as NonZero

	static function create(d NonZero) returns Self
		return Self{d: d}
	end 'create'
end 'Holder'

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var h = Holder.create(3)
	h.d = try one - one otherwise panic("out of range")
	print("before\n")
	return 100 / h.d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-stored-in-a-nonzero-field.test:21: out of range
```

<!-- test: a-computed-zero-is-stopped-before-array-set-stores-it -->
A zero computed into a `NonZero` array element set with `set` stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the array and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

typealias NonZeroArray = Array with NonZero

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var xs = NonZeroArray.create(0)
	xs.push(one)
	xs.set(0, value: try one - one otherwise panic("out of range"))
	let d = xs.get(0)
	print("before\n")
	return 100 / d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-array-set-stores-it.test:16: out of range
```

<!-- test: a-computed-zero-is-stopped-before-array-insert-stores-it -->
A zero computed into a `NonZero` array element inserted with `insert` stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the array and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

typealias NonZeroArray = Array with NonZero

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var xs = NonZeroArray.create(0)
	xs.push(one)
	xs.insert(0, value: try one - one otherwise panic("out of range"))
	let d = xs.get(0)
	print("before\n")
	return 100 / d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-array-insert-stores-it.test:16: out of range
```

<!-- test: a-computed-zero-is-stopped-before-array-grow-filled-stores-it -->
A zero computed into a `NonZero` fill value of `growFilled` stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the array and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

typealias NonZeroArray = Array with NonZero

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var xs = NonZeroArray.create(0)
	xs.growFilled(2, value: try one - one otherwise panic("out of range"))
	let d = try xs.get(1) otherwise 1
	print("before\n")
	return 100 / d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-array-grow-filled-stores-it.test:15: out of range
```

<!-- test: a-computed-zero-is-stopped-before-array-refill-stores-it -->
A zero computed into a `NonZero` fill value of `refill` stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the array and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

typealias NonZeroArray = Array with NonZero

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var xs = NonZeroArray.create(0)
	xs.push(one)
	xs.refill(2, value: try one - one otherwise panic("out of range"))
	let d = try xs.get(1) otherwise 1
	print("before\n")
	return 100 / d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-array-refill-stores-it.test:16: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-is-a-union-payload -->
A zero computed into a `NonZero` union payload stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the payload and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

union Divisor
	by(amount NonZero)
end 'Divisor'

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	let wrapped = Divisor.by(try one - one otherwise panic("out of range"))
	print("before\n")
	match wrapped 'which'
		by(amount) then return 100 / amount
	end 'which'
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-a-union-payload.test:16: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-is-a-struct-field -->
A zero computed into a `NonZero` argument of a factory that fills a field stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the record and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

type Holder
	export var d = 1 as NonZero

	static function create(d NonZero) returns Self
		return Self{d: d}
	end 'create'
end 'Holder'

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	let h = Holder.create(try one - one otherwise panic("out of range"))
	print("before\n")
	return 100 / h.d
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-a-struct-field.test:20: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-is-a-generic-payload -->
A zero computed into a `NonZero` generic payload stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the payload and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

type Box uses T
	export let value as T

	static function create(consumes value T) returns Self
		return Self{value: value}
	end 'create'
end 'Box'

typealias NonZeroBox = Box with NonZero

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	let b = NonZeroBox.create(try one - one otherwise panic("out of range"))
	print("before\n")
	return 100 / b.value
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-a-generic-payload.test:22: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-is-stored-as-a-map-key -->
A zero computed into a `NonZero` map key stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the map and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

typealias NonZeroKeys = Map with (NonZero, Count)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var m = NonZeroKeys.create()
	m.upsert(try one - one otherwise panic("out of range"), value: 5)
	print("before\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-stored-as-a-map-key.test:15: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-is-inserted-in-a-set -->
A zero computed into a `NonZero` set element stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the set and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

typealias NonZeroSet = Set with NonZero

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var s = NonZeroSet.create()
	s.insert(try one - one otherwise panic("out of range"))
	print("before\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-inserted-in-a-set.test:15: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-is-appended-to-a-list -->
A zero computed into a `NonZero` list element stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the list and the divide after it never runs (exit 2, nothing printed).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

typealias NonZeroList = List with NonZero

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	var xs = NonZeroList.create()
	xs.append(try one - one otherwise panic("out of range"))
	print("before\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-is-appended-to-a-list.test:15: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-reaches-a-closure-call -->
A zero computed into a `NonZero` argument of a closure call stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the closure and the divide after it never runs (exit 2, after the line printed before it).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	let divide = function(d NonZero) gives (100 / d) as Integer
	print("before\n")
	let q = divide(try one - one otherwise panic("out of range"))
	print("{q}\n")
	return 0
end 'main'
```
```stdout
before
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-reaches-a-closure-call.test:14: out of range
```

<!-- test: a-computed-zero-is-stopped-before-it-reaches-a-service-handler -->
A zero computed into a `NonZero` argument of a message stops the program at the computation: `one - one` is written `try ... otherwise panic("out of range")`, so the zero never reaches the handler and the divide after it never runs (exit 2, after the line printed before it).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias NonZero = int(1 to i64.max)

service Divider
	var last = 0 as Integer

	static function create() returns Self
		return Self{}
	end 'create'

	export function divideBy(mutates self, d NonZero) returns Integer
		self.last = (100 / d) as Integer
		return self.last
	end 'divideBy'
end 'Divider'

function ident(v Integer) returns Integer
	return v
end 'ident'

function main() returns ExitCode
	let one = try ident(1) as NonZero otherwise panic("out of range")
	let h = spawn Divider.create()
	print("before\n")
	let q = try await h.divideBy(try one - one otherwise panic("out of range")) otherwise 0
	print("{q}\n")
	h.shutdown()
	return 0
end 'main'
```
```stdout
before
```
```exitcode
2
```
```stderr
panic at a-computed-zero-is-stopped-before-it-reaches-a-service-handler.test:27: out of range
```
