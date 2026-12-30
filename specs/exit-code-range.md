---
feature: exit-code-range
status: experimental
keywords: [exitcode, range, typealias, panic, runtime, bounds check]
category: runtime
---

# ExitCode Is A Ranged Type

## Documentation

`ExitCode` is a **narrow declared type**, and its range is **the compile TARGET's**: `int(0 to u32.max)`
on Windows, `int(0 to 255)` on Linux, macOS and WASI — the platform's own exit-status domain, which is
what `docs/LANGUAGE_REFERENCE.md` states at the entry
point. It is a builtin rather than a `typealias` the program writes, and that is the only thing that
distinguishes it from `typealias Percent = int(0 to 100)`. **It is not a distinction the range rule may
see.**

⭐⭐ **THE RANGE IS THE PLATFORM'S, NOT THE SPAN OF A MACHINE WIDTH.** Answering *"what range?"* with *"whatever a 32-bit
unsigned value spans"* gives `int(0 to u32.max)` on every target — the representation's number, not the language's. It would
disagree with `docs/LANGUAGE_REFERENCE.md`, which keys the exit-status domain by the OS, because the OS is what defines it.

So every obligation `range-check-panic.md` states for a ranged typealias is `ExitCode`'s too, at every
position a value meets one — a `return`, an explicit `as`, a call argument, a struct field, an array
element:

- **A value known at compile time** that does not fit is a **compile error (E3005)**, naming the value,
  the type and its bounds. `return -1` from a `returns ExitCode` function never builds.
- **A value the compiler cannot fold** that it cannot prove inside the target's range is **E3057** until a
  `try ... as ExitCode otherwise ...` converts it, which checks it where it lands. That `try` is no needless
  `try` (E3944) on a target where the conversion cannot fail, as long as it can fail on another, so one
  program builds for every target; and a value OF `ExitCode` is taken to lie anywhere in `0` to `u32.max`
  on every target, so narrowing one takes a `try` or a guard on Linux, macOS and WASI too.

**A range derived from the width would make two doors unable to refuse anything.** At `u32` width
`int(0 to u32.max)` **is** the full span, so *every bit pattern is in range*: there is no
predicate that separates a wrapped `-5` from an honest `4294967291`, and no check standing anywhere on that
value can fire. What closes the call-argument door (see below) is a range that says something.

## ⭐⭐ WHAT THE NARROWING COSTS THE OTHER LANES

`ExitCode` carries a second job that has nothing to do with exit codes: it is the one INTEGER type in the language
whose values may be wider than their declared range on some target, so it is the vehicle for six cases that pin
the behaviour of a value above `255`, the top of the range everywhere but Windows:

| case | property |
|---|---|
| `first-class-functions/first-class-function.exitcode-return-through-alias-high` | the value at a DIRECT call result and at a FUNCTION-TYPEALIAS call result |
| `where-clauses/where-clauses.witness-exitcode-return-high` | the value at a WITNESS dispatch result |
| `first-class-functions/first-class-function.exitcode-through-alias-computes-at-machine-width` | `*`, `not`, `shl` and `>` on an alias-tagged narrow value, immediate and register forms |
| `comparison-operators/compare-against-a-literal-keeps-the-operand-width` | a compare against a literal reading an `ExitCode` as unsigned |
| `division/divide-a-value-whose-declared-type-is-narrower-than-a-machine-word` | `/` and `mod` of a narrow operand at the machine word |
| `closure-capture/closure-capture.capture-exitcode-wide-value` | the closure's captured slot |

All six carry a value `int(0 to 255)` does not admit (`4000000000`, or `100000` for the captured slot),
so all six exclude every lane but x64-windows — the honest marker, because those programs are
*illegal* on Linux, macOS and WASI rather than untested there: no legal program on those lanes can put a value above `255` in an `ExitCode`.
`where-clauses.error.witness-exitcode-return-high-on-posix` pins that refusal for the witness program.

⚠ **AN ARRAY ELEMENT IS NOT A SUBSTITUTE VEHICLE.** A `u32`-ranged array element holds a `4000000000` and reads it back
identically on every lane, but that is a property of the element's storage; it does not exercise a narrow VALUE of the kind
the six cases pin, so a case built on it would pass with the defect they catch fully present.

## Tests

<!-- test: error.negative-literal-return -->
The reproducer. `-1` is a literal, `ExitCode` starts at 0 on every platform, and the two facts are both
in hand at the `return`. The **lower** bound is the one part of the range no target argues about, so this
case would read identically on every lane were the diagnostic not obliged to print the whole range — which
is why it, and the three below it, carry a `` ```Maxoncstderr:x64-windows `` block beside the portable one.
The portable block is the text of Linux, macOS and WASI; the qualified block wins on Windows.
```maxon
function negOne() returns ExitCode
	return -1
end 'negOne'

function main() returns ExitCode
	let v = negOne()
	print("v={v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.negative-literal-return.maxon:3:2: Value -1 is outside the range of 'ExitCode' (int(0 to 255))
```
```Maxoncstderr:x64-windows
error E3005: specs/exit-code-range/error.negative-literal-return.maxon:3:2: Value -1 is outside the range of 'ExitCode' (int(0 to 4294967295))
```

<!-- test: error.negative-literal-cast -->
The same rule at an explicit `as`. A cast to `ExitCode` names a ranged type and is checked against it,
exactly as a cast to a user alias is.
```maxon
function main() returns ExitCode
	let v = -1 as ExitCode
	print("v={v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.negative-literal-cast.maxon:3:13: Value -1 is outside the range of 'ExitCode' (int(0 to 255))
```
```Maxoncstderr:x64-windows
error E3005: specs/exit-code-range/error.negative-literal-cast.maxon:3:13: Value -1 is outside the range of 'ExitCode' (int(0 to 4294967295))
```

<!-- test: error.literal-past-the-upper-bound -->
And at the top of the range — the bound that is **platform-shaped**, unlike the `0` the two cases above
meet. `4294967296`
is chosen because it is past the upper bound on *every* target and is therefore one case rather than
two: it is `u32.max + 1` on Windows, and on Linux, macOS and WASI it is far past the meaningful
boundary, which there is `256`. Only the range the diagnostic PRINTS differs, which is what the
qualified block carries.
```maxon
function tooBig() returns ExitCode
	return 4294967296
end 'tooBig'

function main() returns ExitCode
	let v = tooBig()
	print("v={v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.literal-past-the-upper-bound.maxon:3:2: Value 4294967296 is outside the range of 'ExitCode' (int(0 to 255))
```
```Maxoncstderr:x64-windows
error E3005: specs/exit-code-range/error.literal-past-the-upper-bound.maxon:3:2: Value 4294967296 is outside the range of 'ExitCode' (int(0 to 4294967295))
```

<!-- test: error.literal-argument -->
A call ARGUMENT owes the compile-time half at its own site, exactly as it does for a user alias — the
runtime half of that door lives at the callee's entry.
```maxon
function takes(code ExitCode) returns ExitCode
	return code
end 'takes'

function main() returns ExitCode
	return takes(-3)
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.literal-argument.maxon:7:9: Value -3 is outside the range of 'ExitCode' (int(0 to 255))
```
```Maxoncstderr:x64-windows
error E3005: specs/exit-code-range/error.literal-argument.maxon:7:9: Value -3 is outside the range of 'ExitCode' (int(0 to 4294967295))
```

<!-- test: in-range-literal-is-unchanged -->
The negative control for every case above: an in-range literal is not a violation, and `7` still comes
out of the process.

⚠ **AND ITS EMITTED CODE (`--emit-ir`) SHOWS THE PRICE, WHICH IS ZERO — for the reason this spec opens with.** `code`'s `return 7` is folded and needs no runtime check at all; `main`'s `return
code()` returns a CALL RESULT, which no constant fold can see, so it is decided by the ordinary rule
every ranged alias gets — and that rule (`range-check-panic.md`, *"a value the destination PROVABLY
admits"*) answers **contained**, because the source is an `ExitCode` and the destination is an `ExitCode`,
so the value that passed the cascade one frame down is not checked again. `ExitCode` being a builtin is not a distinction the range
rule may see — in EITHER direction.
```maxon
function code() returns ExitCode
	return 7
end 'code'

function main() returns ExitCode
	return code()
end 'main'
```
```exitcode
7
```

<!-- test: both-bounds-are-reachable-values -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
On Linux, macOS and WASI the wide exit value this case computes is outside ExitCode (int(0 to 255)): refused at compile time (E3005).

⭐ **THE CLAIM IS "BOTH ENDS ARE ORDINARY VALUES", AND THE TOP END IS A DIFFERENT NUMBER PER
PLATFORM — so this is a TWIN PAIR, not one case with a marker.** A single case would have to pick one
platform's top bound and would then be asserting the claim on one lane only; two cases assert it on all
five. The bound is a `unsupported-targets:` restriction rather than a `` ```Stdout: `` fence because `4294967295` is
not merely *printed* differently on Linux, macOS and WASI — it is **not a legal `ExitCode` there at all**, so the program
does not compile and there is no stdout to name. That is exactly what an `unsupported-targets:` entry is for.

This is the Windows half: `int(0 to u32.max)`, whose top bound sits in the band where a signed and an
unsigned reading of the same 32 bits disagree, and both readings must print the unsigned one.
```maxon
function main() returns ExitCode
	let low = 0 as ExitCode
	let high = 4294967295 as ExitCode
	print("low={low} high={high}\n")
	return 0
end 'main'
```
```stdout
low=0 high=4294967295
```

<!-- test: both-bounds-are-reachable-values-on-posix -->
<!-- unsupported-targets: x64-windows -->
The other half of the pair above, on Linux, macOS and WASI: the same claim against `int(0 to 255)`. `255` is the top of the
platform's exit-status domain and an ordinary value — the range is narrower than the `u32` slot it rides
in, and a bound being far from its slot's edge is not a reason for it to be unreachable.
```maxon
function main() returns ExitCode
	let low = 0 as ExitCode
	let high = 255 as ExitCode
	print("low={low} high={high}\n")
	return 0
end 'main'
```
```stdout
low=0 high=255
```

<!-- test: computed-wide-exit-code-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A value that only the run knows is held to the range of the target it runs on, where it becomes an `ExitCode`: on Windows that
range is `int(0 to u32.max)`, so `300` is an exit code and the process ends with it.
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	return try opaque(300) as ExitCode otherwise panic("not an exit code")
end 'main'
```
```exitcode
300
```

<!-- test: computed-wide-exit-code-panics-on-posix -->
<!-- unsupported-targets: x64-windows -->
The other half of the pair above. On Linux, macOS and WASI the range is `int(0 to 255)`, so
`300` is no exit code: the cast fails where the value lands, the program's own `otherwise` panics (exit code `2`), and no
truncated status of `44` is ever handed to the system.
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function main() returns ExitCode
	return try opaque(300) as ExitCode otherwise panic("not an exit code")
end 'main'
```
```exitcode
2
```
```stderr
panic at computed-wide-exit-code-panics-on-posix.test:9: not an exit code
```

<!-- test: a-wide-computed-code-returned-bare-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
Each target holds a value going into `ExitCode` to its own range. On Windows every value of `Wide` is an exit code, so a bare
`return` of one needs nothing, and the process ends with `300`.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	return opaque(300)
end 'main'
```
```exitcode
300
```

<!-- test: error.a-wide-computed-code-returned-bare-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The same program on Linux, macOS and WASI, where `ExitCode` is `int(0 to 255)`: the value may not fit, and nothing handles the
failure.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	return opaque(300)
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.a-wide-computed-code-returned-bare-is-unchecked-on-posix.maxon:9:15: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-try-that-only-posix-can-fail-builds-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
The conversion cannot fail on Windows, but it can on Linux, macOS and WASI, so the `try` that makes the program build there is no
needless `try` here (no E3944): one source builds for every target. Windows has no check to make, and ends with `300`.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	return try opaque(300) as ExitCode otherwise panic("not an exit code")
end 'main'
```
```exitcode
300
```

<!-- test: a-try-that-only-posix-can-fail-panics-on-posix -->
<!-- unsupported-targets: x64-windows -->
The other half of the pair above, on Linux, macOS and WASI: `300` is no exit code there, so the conversion fails and the handler panics.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	return try opaque(300) as ExitCode otherwise panic("not an exit code")
end 'main'
```
```exitcode
2
```
```stderr
panic at a-try-that-only-posix-can-fail-panics-on-posix.test:9: not an exit code
```

<!-- test: error.a-try-into-exit-code-no-target-can-fail-is-needless -->
Every value of `Percent` is an exit code on every target, so the `try` handles a failure that never happens, on Windows as on
Linux, macOS and WASI.
```maxon
typealias Percent = int(0 to 100)

function opaque(n Percent) returns Percent
	return n
end 'opaque'

function main() returns ExitCode
	return try opaque(30) as ExitCode otherwise panic("not an exit code")
end 'main'
```
```maxoncstderr
error E3944: specs/exit-code-range/error.a-try-into-exit-code-no-target-can-fail-is-needless.maxon:9:9: 'opaque(30) as ExitCode' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.narrowing-an-exit-code-is-unchecked-on-every-target -->
A value of `ExitCode` may be any exit code some target has, up to `u32.max`, so narrowing one to `int(0 to 255)` may fail on
every target, the ones whose `ExitCode` is that range included.
```maxon
typealias Low = int(0 to 255)

function low(c ExitCode) returns Low
	return c
end 'low'

function main() returns ExitCode
	print("{low(7)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.narrowing-an-exit-code-is-unchecked-on-every-target.maxon:5:9: the value may not fit Low (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: narrowing-an-exit-code-with-try-builds-on-every-target -->
The narrowing above with its `try`: it can fail on every target, so the `try` is needless on none of them.
```maxon
typealias Low = int(0 to 255)

function low(c ExitCode) returns Low
	return try c as Low otherwise panic("not a byte")
end 'low'

function main() returns ExitCode
	print("{low(7)}\n")
	return 0
end 'main'
```
```stdout
7
```

<!-- test: error.a-computed-negative-return-is-refused -->
⭐ **THE COMPUTED HALF.** The value is computed, so no literal check can see it, and it is `ExitCode`'s range that it
has to be proven inside at the `return`: `opaque(0) - 1` may be negative, so the `return` is refused (`E3057`), with
no run on any target to give `-1` on one and `4294967295` on another. The author writes
`try opaque(0) - 1 otherwise panic("out of range")`, which checks it where it lands.
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function negOne() returns ExitCode
	return opaque(0) - 1
end 'negOne'

function main() returns ExitCode
	let v = negOne()
	print("v={v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: <fragment>:9:19: the result of '-' may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
```Maxoncstderr:x64-windows
error E3057: <fragment>:9:19: the result of '-' may not fit ExitCode (0 to 4294967295); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: computed-in-range-return-is-unchanged -->
The negative control for the runtime half: an in-range computed value passes the guard and returns
normally, on every target. Nothing inside the range moves.
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function code() returns ExitCode
	return try opaque(3) + 4 otherwise panic("out of range")
end 'code'

function main() returns ExitCode
	return code()
end 'main'
```
```exitcode
7
```

### ⭐⭐ A COMPUTED ARGUMENT IS REFUSED AT THE CALL, BEFORE ANY SLOT HOLDS IT

Every door here refuses the value where it is written: a `return`, a cast, a struct field and a call argument. A call argument whose
value the compiler cannot prove inside the parameter's range is E3057 at the call, so `takes(opaque(0) - 5)` never builds, whatever width
the value would have been held in, and there is no check at the callee for a narrowing to defeat.

*"At `u32` width `int(0 to u32.max)` **is** the FULL range, so every bit pattern is in range and there is
no predicate that separates the two"* is true — and it is a statement about **the range**. With `ExitCode`'s true
platform range the two values are not the same value: `4294967291` is outside `int(0 to 255)`, and the
refusal separates them at the call.

⚠ The compile-time half of this door is closed on every target — `takes(-3)` above never builds.

<!-- test: error.a-computed-argument-that-may-not-fit-is-refused-at-the-call -->
A computed argument is checked where the call stands: `base - 5` may be below `ExitCode`'s minimum, so the call is
refused (`E3057`) and no value outside the range reaches the callee. The cast that builds `base` is itself a value that
may not fit, so it carries its `try`.
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function takes(code ExitCode) returns ExitCode
	return code
end 'takes'

function main() returns ExitCode
	let base = try opaque(0) as ExitCode otherwise panic("out of range")
	return takes(base - 5)
end 'main'
```
```maxoncstderr
error E3057: <fragment>:14:20: the result of '-' may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
```Maxoncstderr:x64-windows
error E3057: <fragment>:14:20: the result of '-' may be below the minimum of ExitCode, 0; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

### Joins, and the return sites a proof must reach

⭐⭐ **A VALUE WIDER THAN THE DECLARED TYPE IS REFUSED WHERE IT IS MADE, AND AT EVERY RETURN.** The proof that a value
lies inside the declared type is owed wherever the value meets it: a `return`, an arm a `match` gives, the fallback of a
`try`. A join does not widen it, because every value that meets the join has been proven first. A `return` in a
`throws` function owes its proof exactly as any other `return` does.

⚠⚠ **TWO READINGS MAKE THE RULE LOOK SMALLER THAN IT IS, AND BOTH ARE WRONG:**

  * *"a `return` inside a `throws` function's **`match` arm**"* — the `match` is not the trigger. Every ranged `return`
    in every `throws` function owes the proof, `match` or no `match`, which
    `error.a-wide-return-in-a-throwing-function-is-refused` below pins in its general form.
  * *"**`try/otherwise` proves its result**"* — true only with a LITERAL fallback, which is the one shape that is
    checked where it is written (an out-of-range literal is refused). A variable fallback is proven as any other
    value is — `error.a-nonliteral-fallback-past-the-range-is-refused` below.

<!-- test: error.a-sum-in-a-gives-arm-that-may-not-fit-is-refused -->
A `gives` arm that is a sum of two `Num`s is a value of `0 to 2000`, which the `Num` the match returns does not
hold, so the arm is refused (`E3057`) where the sum is written, and no merge is left to carry a value wider than
its type.
```maxon
typealias Num = int(0 to 1000)

union Kw
	alpha(n Num)
	end(a Num, b Num)
end 'Kw'

function tagOf(k Kw) returns Num
	return match k 'm'
		alpha(n) gives n
		end(a, b) gives a + b
	end 'm'
end 'tagOf'

function main() returns ExitCode
	let t = tagOf(Kw.end(900, b: 900))
	print("t={t}")
	return 7
end 'main'
```
```maxoncstderr
error E3057: <fragment>:12:21: the result of '+' may be above the maximum of Num, 1000; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.a-wide-return-in-a-throwing-match-arm-is-refused -->
A `return` in a `match` arm of a function that `throws` owes the same proof as any other `return`: `v` is an
`Integer`, which may be negative, so the return into `ExitCode` is refused (`E3057`).
```maxon
typealias Integer = int(i64.min to i64.max)

union Result
	success(value Integer)
	pending
end 'Result'

enum MatchError
	unmatched
end 'MatchError'

function getValue(r Result) returns ExitCode throws MatchError
	match r 'check'
		success(v) then return v
		default throws MatchError.unmatched
	end 'check'
end 'getValue'

function main() returns ExitCode
	let r = Result.success(-5)
	let result = try getValue(r) otherwise 0
	print("result={result}")
	return 7
end 'main'
```
```maxoncstderr
error E3057: <fragment>:15:26: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
```Maxoncstderr:x64-windows
error E3057: <fragment>:15:26: the value may not fit ExitCode (0 to 4294967295); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-checked-sum-in-a-gives-arm-joins-in-range -->
A sum that the `try` has checked is a `Num` the arm gives, and a program the range admits runs to its value:
`20 + 22` is 42. The check stands on the sum, where it can fail; the merge of the arms holds only `Num`s.
```maxon
typealias Num = int(0 to 1000)

union Kw
	alpha(n Num)
	end(a Num, b Num)
end 'Kw'

function tagOf(k Kw) returns Num
	return match k 'm'
		alpha(n) gives n
		end(a, b) gives try a + b otherwise panic("out of range")
	end 'm'
end 'tagOf'

function main() returns ExitCode
	return try tagOf(Kw.end(20, b: 22)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.a-wide-return-in-a-throwing-function-is-refused -->
⭐ **THE GENERAL FORM OF THE CASE ABOVE.** No `match`, no join — one `return v`, past a check the program never trips,
in a function whose only distinguishing feature is a `throws` clause. The return is refused (`E3057`) exactly as it is
in a function that does not throw: `v` may be negative.
```maxon
typealias Integer = int(i64.min to i64.max)

function getValue(v Integer) returns ExitCode throws MatchError
	if v > 1000 'big'
		throw MatchError.unmatched
	end 'big'
	return v
end 'getValue'

enum MatchError
	unmatched
end 'MatchError'

function main() returns ExitCode
	let result = try getValue(-5) otherwise 0
	print("result={result}")
	return 7
end 'main'
```
```maxoncstderr
error E3057: <fragment>:8:9: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
```Maxoncstderr:x64-windows
error E3057: <fragment>:8:9: the value may not fit ExitCode (0 to 4294967295); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.a-nonliteral-fallback-past-the-range-is-refused -->
**ONLY A LITERAL FALLBACK IS CHECKED WHERE IT IS WRITTEN.** `otherwise 0` is a literal, which the compiler holds to
the range. A variable fallback must be proven inside it as any other value is: `w * 5` is a product that may be
past `Num`, so it is refused (`E3057`) at the fallback.
```maxon
typealias Num = int(0 to 1000)

typealias Integer = int(i64.min to i64.max)

enum E
	oops
end 'E'

function mk(b bool) returns Num throws E
	if b 'bad'
		throw E.oops
	end 'bad'
	return 5
end 'mk'

function wide(n Integer) returns Integer
	return n
end 'wide'

function pick(b bool) returns Num
	let w = try wide(1000) as Num otherwise panic("out of range")
	return try mk(b) otherwise w * 5
end 'pick'

function main() returns ExitCode
	let v = pick(true)
	print("v={v}")
	return 7
end 'main'
```
```maxoncstderr
error E3057: <fragment>:23:31: the result of '*' may be above the maximum of Num, 1000; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: error.main-returning-an-authors-exit-code-wider-than-the-builtin-is-refused -->
An author's `ExitCode` is an entry's return type only when it is an integer alias whose range lies within the
builtin's. `int(-1 to 70000)` admits `-1`, which no target's exit status holds, so `main` is refused.
```maxon
typealias ExitCode = int(-1 to 70000)

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3002: specs/exit-code-range/error.main-returning-an-authors-exit-code-wider-than-the-builtin-is-refused.maxon:4:10: Function 'main' must return ExitCode
```

### Every door a value meets `ExitCode` by, on each target

A value goes into `ExitCode` against the range of the target compiled for, and a value of `ExitCode` is taken to be any exit
code some target has. Each pair below is one program: the Windows half ends with `300`, the Linux, macOS and WASI half refuses it
or fails its `try`. Each door is a return, an argument, a payload, a function value's position, a loop, a constant or an
operation.

<!-- test: a-sum-on-an-exit-code-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A sum over an `ExitCode` is held to the range of the target it runs on where its result becomes one: `200 + 100` is an exit code on Windows and fails its `try` on Linux, macOS and WASI.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function code() returns ExitCode
	return try opaque(200) as ExitCode otherwise panic("first")
end 'code'

function main() returns ExitCode
	let c = code()
	return try c + 100 otherwise panic("sum")
end 'main'
```
```exitcode
300
```

<!-- test: a-sum-on-an-exit-code-past-posix-panics-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function code() returns ExitCode
	return try opaque(200) as ExitCode otherwise panic("first")
end 'code'

function main() returns ExitCode
	let c = code()
	return try c + 100 otherwise panic("sum")
end 'main'
```
```exitcode
2
```
```stderr
panic at a-sum-on-an-exit-code-past-posix-panics-on-posix.test:14: sum
```

<!-- test: a-product-on-an-exit-code-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
The same door for a product returned under its `try`: `150 * 2` is an exit code on Windows, and fails on Linux, macOS and WASI.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	let k = try opaque(150) as ExitCode otherwise panic("cast")
	return try k * 2 otherwise panic("product")
end 'main'
```
```exitcode
300
```

<!-- test: a-product-on-an-exit-code-past-posix-panics-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	let k = try opaque(150) as ExitCode otherwise panic("cast")
	return try k * 2 otherwise panic("product")
end 'main'
```
```exitcode
2
```
```stderr
panic at a-product-on-an-exit-code-past-posix-panics-on-posix.test:10: product
```

<!-- test: a-sum-of-a-known-exit-code-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
Operands the analysis knows are judged where the result becomes an `ExitCode`: `255 + 45` fits Windows' range and, with no `try`, is refused on Linux, macOS and WASI.
```maxon
function main() returns ExitCode
	let k = 255 as ExitCode
	return k + 45
end 'main'
```
```exitcode
300
```

<!-- test: error.a-sum-of-a-known-exit-code-past-posix-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
function main() returns ExitCode
	let k = 255 as ExitCode
	return k + 45
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.a-sum-of-a-known-exit-code-past-posix-is-unchecked-on-posix.maxon:4:11: the result of '+' may be above the maximum of ExitCode, 255; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-default-argument-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A parameter's default is a constant held to the target's range: `300` is an exit code on Windows, outside the range on Linux, macOS and WASI.
```maxon
function f(c ExitCode = 300) returns ExitCode
	return c
end 'f'

function main() returns ExitCode
	return f()
end 'main'
```
```exitcode
300
```

<!-- test: error.a-default-argument-past-posix-is-refused-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
function f(c ExitCode = 300) returns ExitCode
	return c
end 'f'

function main() returns ExitCode
	return f()
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-default-argument-past-posix-is-refused-on-posix.maxon:2:25: Value 300 is outside the range of 'ExitCode' (int(0 to 255))
```

<!-- test: a-raw-value-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
An enum's raw value returned as an `ExitCode` is a constant: `300` on Windows, refused on Linux, macOS and WASI.
```maxon
enum E
	a = 300
end 'E'

function main() returns ExitCode
	return E.a.rawValue
end 'main'
```
```exitcode
300
```

<!-- test: error.a-raw-value-past-posix-is-refused-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
enum E
	a = 300
end 'E'

function main() returns ExitCode
	return E.a.rawValue
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-raw-value-past-posix-is-refused-on-posix.maxon:7:2: Value 300 is outside the range of 'ExitCode' (int(0 to 255))
```

<!-- test: a-try-around-a-constant-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A constant that does not fit is refused whatever handles it: on Windows `300` fits, and the `try` is not needless since Linux, macOS and WASI cannot convert it; there the constant is refused.
```maxon
function main() returns ExitCode
	return try 300 as ExitCode otherwise 1
end 'main'
```
```exitcode
300
```

<!-- test: error.a-try-around-a-constant-past-posix-is-refused-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
function main() returns ExitCode
	return try 300 as ExitCode otherwise 1
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-try-around-a-constant-past-posix-is-refused-on-posix.maxon:3:17: Value 300 is outside the range of 'ExitCode' (int(0 to 255))
```

<!-- test: a-global-constant-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
The same rule for a top-level constant.
```maxon
let k = try 300 as ExitCode otherwise panic("cast")

function main() returns ExitCode
	return k
end 'main'
```
```exitcode
300
```

<!-- test: error.a-global-constant-past-posix-is-refused-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
let k = try 300 as ExitCode otherwise panic("cast")

function main() returns ExitCode
	return k
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-global-constant-past-posix-is-refused-on-posix.maxon:2:17: Value 300 is outside the range of 'ExitCode' (int(0 to 255))
```

<!-- test: a-global-computed-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A top-level value the run computes is converted where it is initialised, against the target's range.
```maxon
typealias Wide = int(0 to u32.max)

let w = 300 as Wide
let k = try w as ExitCode otherwise panic("cast")

function main() returns ExitCode
	return k
end 'main'
```
```exitcode
300
```

<!-- test: a-global-computed-past-posix-panics-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

let w = 300 as Wide
let k = try w as ExitCode otherwise panic("cast")

function main() returns ExitCode
	return k
end 'main'
```
```exitcode
2
```
```stderr
panic at a-global-computed-past-posix-panics-on-posix.test:5: cast
```

<!-- test: a-closure-giving-a-wide-value-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A closure's result goes into its function type's `ExitCode` as a `return` does: bare on Windows, refused without a `try` on Linux, macOS and WASI.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

typealias Make = function() returns ExitCode

function call(f Make) returns ExitCode
	return f()
end 'call'

function main() returns ExitCode
	return call(function() gives opaque(300))
end 'main'
```
```exitcode
300
```

<!-- test: error.a-closure-giving-a-wide-value-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

typealias Make = function() returns ExitCode

function call(f Make) returns ExitCode
	return f()
end 'call'

function main() returns ExitCode
	return call(function() gives opaque(300))
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.a-closure-giving-a-wide-value-is-unchecked-on-posix.maxon:15:37: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-function-of-a-wide-result-is-an-exit-code-maker-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A function returning `Wide` stands for a `function() returns ExitCode` only where `ExitCode` holds every `Wide`, Windows.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

typealias Make = function() returns ExitCode

function wide() returns Wide
	return opaque(300)
end 'wide'

function call(f Make) returns ExitCode
	return f()
end 'call'

function main() returns ExitCode
	return call(wide)
end 'main'
```
```exitcode
300
```

<!-- test: error.a-function-of-a-wide-result-is-no-exit-code-maker-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

typealias Make = function() returns ExitCode

function wide() returns Wide
	return opaque(300)
end 'wide'

function call(f Make) returns ExitCode
	return f()
end 'call'

function main() returns ExitCode
	return call(wide)
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-function-of-a-wide-result-is-no-exit-code-maker-on-posix.maxon:19:9: argument type mismatch for 'f': expected 'fn() returns ExitCode', got 'fn() returns Wide'
```

<!-- test: a-function-of-an-exit-code-takes-a-wide-argument-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A function over an `ExitCode` parameter stands for a `function(Wide)` only where every `Wide` is an `ExitCode`, Windows: on Linux, macOS and WASI a call through the value would hand it `300`.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

typealias Take = function(Wide) returns ExitCode

function code(c ExitCode) returns ExitCode
	return c
end 'code'

function call(f Take) returns ExitCode
	return f(opaque(300))
end 'call'

function main() returns ExitCode
	return call(code)
end 'main'
```
```exitcode
300
```

<!-- test: error.a-function-of-an-exit-code-takes-no-wide-argument-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

typealias Take = function(Wide) returns ExitCode

function code(c ExitCode) returns ExitCode
	return c
end 'code'

function call(f Take) returns ExitCode
	return f(opaque(300))
end 'call'

function main() returns ExitCode
	return call(code)
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-function-of-an-exit-code-takes-no-wide-argument-on-posix.maxon:19:9: argument type mismatch for 'f': expected 'fn(Wide) returns ExitCode', got 'fn(ExitCode) returns ExitCode'
```

<!-- test: a-generic-result-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A generic function instantiated with `Wide` returns a `Wide`, converted where it becomes an `ExitCode`.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function pick(consumes a T) uses T returns T
	return a
end 'pick'

function main() returns ExitCode
	return pick(opaque(300))
end 'main'
```
```exitcode
300
```

<!-- test: error.a-generic-result-past-posix-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function pick(consumes a T) uses T returns T
	return a
end 'pick'

function main() returns ExitCode
	return pick(opaque(300))
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.a-generic-result-past-posix-is-unchecked-on-posix.maxon:13:13: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: an-async-result-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
An `async` function's `return` is the same door as any function's.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function compute() returns ExitCode
	_ = File.exists(FilePath from "noyield.txt")
	return opaque(300)
end 'compute'

function main() returns ExitCode
	let promise = async compute()
	return await promise
end 'main'
```
```exitcode
300
```

<!-- test: error.an-async-result-past-posix-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function compute() returns ExitCode
	_ = File.exists(FilePath from "noyield.txt")
	return opaque(300)
end 'compute'

function main() returns ExitCode
	let promise = async compute()
	return await promise
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.an-async-result-past-posix-is-unchecked-on-posix.maxon:10:15: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: an-awaited-wide-value-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
So is the `return` of an awaited `Wide`.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function compute() returns Wide
	_ = File.exists(FilePath from "noyield.txt")
	return opaque(300)
end 'compute'

function main() returns ExitCode
	let promise = async compute()
	return await promise
end 'main'
```
```exitcode
300
```

<!-- test: error.an-awaited-wide-value-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function compute() returns Wide
	_ = File.exists(FilePath from "noyield.txt")
	return opaque(300)
end 'compute'

function main() returns ExitCode
	let promise = async compute()
	return await promise
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.an-awaited-wide-value-is-unchecked-on-posix.maxon:15:9: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-tuple-of-exit-codes-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A tuple of `ExitCode`s holds values that passed the cast: on Linux, macOS and WASI the cast fails before the tuple is built.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	let c = try opaque(300) as ExitCode otherwise panic("code")
	let pair = (c, c)
	return pair.0
end 'main'
```
```exitcode
300
```

<!-- test: a-tuple-of-exit-codes-panics-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	let c = try opaque(300) as ExitCode otherwise panic("code")
	let pair = (c, c)
	return pair.0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-tuple-of-exit-codes-panics-on-posix.test:9: code
```

<!-- test: a-bit-pattern-cast-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A `bits(32)` value cast to `ExitCode` is checked against the target's range like any integer.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

typealias B32 = bits(32)

function main() returns ExitCode
	let b = opaque(300) as B32
	return try b as ExitCode otherwise panic("cast")
end 'main'
```
```exitcode
300
```

<!-- test: a-bit-pattern-cast-past-posix-panics-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

typealias B32 = bits(32)

function main() returns ExitCode
	let b = opaque(300) as B32
	return try b as ExitCode otherwise panic("cast")
end 'main'
```
```exitcode
2
```
```stderr
panic at a-bit-pattern-cast-past-posix-panics-on-posix.test:12: cast
```

<!-- test: a-match-on-a-wide-exit-code-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A match over an `ExitCode` past `255` exists only on Windows; on Linux, macOS and WASI the cast that makes it fails.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	let c = try opaque(300) as ExitCode otherwise panic("cast")
	let s = match c 'm'
		0 to 255 gives "low"
		default gives "high"
	end 'm'
	print("{s}\n")
	return c
end 'main'
```
```exitcode
300
```
```stdout
high
```

<!-- test: a-match-on-a-wide-exit-code-panics-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	let c = try opaque(300) as ExitCode otherwise panic("cast")
	let s = match c 'm'
		0 to 255 gives "low"
		default gives "high"
	end 'm'
	print("{s}\n")
	return c
end 'main'
```
```exitcode
2
```
```stderr
panic at a-match-on-a-wide-exit-code-panics-on-posix.test:9: cast
```

<!-- test: a-match-arm-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A `return` of a `match` converts each arm's value: bare on Windows, refused without a `try` on Linux, macOS and WASI.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function pick(n Wide) returns ExitCode
	return match n 'm'
		0 gives 0
		default gives n
	end 'm'
end 'pick'

function main() returns ExitCode
	return pick(opaque(300))
end 'main'
```
```exitcode
300
```

<!-- test: error.a-match-arm-past-posix-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function pick(n Wide) returns ExitCode
	return match n 'm'
		0 gives 0
		default gives n
	end 'm'
end 'pick'

function main() returns ExitCode
	return pick(opaque(300))
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.a-match-arm-past-posix-is-unchecked-on-posix.maxon:9:9: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-conditional-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
So does a `return` of a conditional expression.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function pick(n Wide) returns ExitCode
	return n if n > 0 else 1
end 'pick'

function main() returns ExitCode
	return pick(opaque(300))
end 'main'
```
```exitcode
300
```

<!-- test: error.a-conditional-past-posix-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function pick(n Wide) returns ExitCode
	return n if n > 0 else 1
end 'pick'

function main() returns ExitCode
	return pick(opaque(300))
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.a-conditional-past-posix-is-unchecked-on-posix.maxon:9:11: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-guard-at-300-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A guard proves what it says: `n <= 300` is enough on Windows and not on Linux, macOS and WASI.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function clampTo(n Wide) returns ExitCode
	if n <= 300 then return n
	return 255
end 'clampTo'

function main() returns ExitCode
	return clampTo(opaque(300))
end 'main'
```
```exitcode
300
```

<!-- test: error.a-guard-at-300-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function clampTo(n Wide) returns ExitCode
	if n <= 300 then return n
	return 255
end 'clampTo'

function main() returns ExitCode
	return clampTo(opaque(300))
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.a-guard-at-300-is-unchecked-on-posix.maxon:9:26: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: an-accumulator-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
An accumulator of a loop is bounded by its trip count, judged against the target's range.
```maxon
function main() returns ExitCode
	var total = 0 as ExitCode
	for i in 1 to 300 'l'
		total = total + 1
	end 'l'
	return total
end 'main'
```
```exitcode
300
```

<!-- test: error.an-accumulator-past-posix-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
function main() returns ExitCode
	var total = 0 as ExitCode
	for i in 1 to 300 'l'
		total = total + 1
	end 'l'
	return total
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.an-accumulator-past-posix-is-unchecked-on-posix.maxon:5:17: the result of '+' may be above the maximum of ExitCode, 255; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: a-range-loop-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A counted loop from an `ExitCode` to `300` counts in `ExitCode`: its bound is refused on Linux, macOS and WASI.
```maxon
function main() returns ExitCode
	var last = 0 as ExitCode
	for c in last to 300 'l'
		last = c
	end 'l'
	return last
end 'main'
```
```exitcode
300
```

<!-- test: error.a-range-loop-past-posix-is-refused-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
function main() returns ExitCode
	var last = 0 as ExitCode
	for c in last to 300 'l'
		last = c
	end 'l'
	return last
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-range-loop-past-posix-is-refused-on-posix.maxon:4:2: an operand of int does not fit ExitCode; cast it with 'as ExitCode'
```

<!-- test: a-loop-counter-past-posix-is-an-argument-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A counter of `0 to 300` is an anonymous range, which goes into an `ExitCode` parameter only where every value fits.
```maxon
typealias Wide = int(0 to u32.max)

function takes(c ExitCode) returns ExitCode
	return c
end 'takes'

function main() returns ExitCode
	var last = 0 as ExitCode
	for i in 0 to 300 'l'
		last = takes(i)
	end 'l'
	return last
end 'main'
```
```exitcode
300
```

<!-- test: error.a-loop-counter-past-posix-is-no-argument-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function takes(c ExitCode) returns ExitCode
	return c
end 'takes'

function main() returns ExitCode
	var last = 0 as ExitCode
	for i in 0 to 300 'l'
		last = takes(i)
	end 'l'
	return last
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-loop-counter-past-posix-is-no-argument-on-posix.maxon:11:10: Value 300 is outside the range of 'ExitCode' (int(0 to 255)) — 'ExitCode' does not hold every value of 'int(0 to 300)': cast it with 'as ExitCode', which fails or converts a value outside 'ExitCode', or give it a type that 'ExitCode' holds
```

<!-- test: a-loop-counter-past-posix-is-a-payload-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
The same for a union's payload.
```maxon
typealias Wide = int(0 to u32.max)

union Outcome
	done(code ExitCode)
	failed
end 'Outcome'

function main() returns ExitCode
	var last = Outcome.failed
	for i in 0 to 300 'l'
		last = Outcome.done(i)
	end 'l'
	return match last 'm'
		done(c) gives c
		failed gives 1
	end 'm'
end 'main'
```
```exitcode
300
```

<!-- test: error.a-loop-counter-past-posix-is-no-payload-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

union Outcome
	done(code ExitCode)
	failed
end 'Outcome'

function main() returns ExitCode
	var last = Outcome.failed
	for i in 0 to 300 'l'
		last = Outcome.done(i)
	end 'l'
	return match last 'm'
		done(c) gives c
		failed gives 1
	end 'm'
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-loop-counter-past-posix-is-no-payload-on-posix.maxon:12:24: Value 300 is outside the range of 'ExitCode' (int(0 to 255)) — 'ExitCode' does not hold every value of 'int(0 to 300)': cast it with 'as ExitCode', which fails or converts a value outside 'ExitCode', or give it a type that 'ExitCode' holds
```

<!-- test: a-loop-counter-past-posix-is-assigned-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
The same for an assignment.
```maxon
typealias Wide = int(0 to u32.max)

function main() returns ExitCode
	var last = 0 as ExitCode
	for i in 0 to 300 'l'
		last = i
	end 'l'
	return last
end 'main'
```
```exitcode
300
```

<!-- test: error.a-loop-counter-past-posix-is-not-assigned-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function main() returns ExitCode
	var last = 0 as ExitCode
	for i in 0 to 300 'l'
		last = i
	end 'l'
	return last
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-loop-counter-past-posix-is-not-assigned-on-posix.maxon:7:3: Value 300 is outside the range of 'ExitCode' (int(0 to 255)) — 'ExitCode' does not hold every value of 'int(0 to 300)': cast it with 'as ExitCode', which fails or converts a value outside 'ExitCode', or give it a type that 'ExitCode' holds
```

<!-- test: a-loop-counter-past-posix-is-an-option-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
The same for a `Status with ExitCode`.
```maxon
typealias Wide = int(0 to u32.max)

function main() returns ExitCode
	var o = Status.some(0 as ExitCode)
	for i in 0 to 300 'l'
		o = Status.some(i)
	end 'l'
	return o.unwrap()
end 'main'

union Status uses T
	some(value T)
	none

	function unwrap(consumes self) returns T
		match consumes self 'status'
			some(v) then return v
			none then panic("missing exit status")
		end 'status'
	end 'unwrap'
end 'Status'
```
```exitcode
300
```

<!-- test: error.a-loop-counter-past-posix-is-no-option-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function main() returns ExitCode
	var o = Status.some(0 as ExitCode)
	for i in 0 to 300 'l'
		o = Status.some(i)
	end 'l'
	return o.unwrap()
end 'main'

union Status uses T
	some(value T)
	none

	function unwrap(consumes self) returns T
		match consumes self 'status'
			some(v) then return v
			none then panic("missing exit status")
		end 'status'
	end 'unwrap'
end 'Status'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-loop-counter-past-posix-is-no-option-on-posix.maxon:7:20: Value 300 is outside the range of 'ExitCode' (int(0 to 255)) — 'ExitCode' does not hold every value of 'int(0 to 300)': cast it with 'as ExitCode', which fails or converts a value outside 'ExitCode', or give it a type that 'ExitCode' holds
```

<!-- test: an-authors-exit-code-to-1000-is-an-entry-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
An author's `ExitCode` is an entry's return type where the builtin holds its range: `int(0 to 1000)` on Windows, not on Linux, macOS and WASI.
```maxon
typealias ExitCode = int(0 to 1000)

typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	return try opaque(300) as ExitCode otherwise panic("cast")
end 'main'
```
```exitcode
300
```

<!-- test: error.an-authors-exit-code-to-1000-is-no-entry-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
typealias ExitCode = int(0 to 1000)

typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	return try opaque(300) as ExitCode otherwise panic("cast")
end 'main'
```
```maxoncstderr
error E3002: specs/exit-code-range/error.an-authors-exit-code-to-1000-is-no-entry-on-posix.maxon:10:10: Function 'main' must return ExitCode
```

<!-- test: halving-an-exit-code-is-an-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A value of `ExitCode` may be any exit code some target has, so even `c / 2` may not fit `int(0 to 255)`: Linux, macOS and WASI refuse it without a `try`, which the case below writes.
```maxon
function half(c ExitCode) returns ExitCode
	return c / 2
end 'half'

function main() returns ExitCode
	return half(9)
end 'main'
```
```exitcode
4
```

<!-- test: error.halving-an-exit-code-is-unchecked-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux, macOS and WASI half of the case above.
```maxon
function half(c ExitCode) returns ExitCode
	return c / 2
end 'half'

function main() returns ExitCode
	return half(9)
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.halving-an-exit-code-is-unchecked-on-posix.maxon:3:11: the result of '/' may be above the maximum of ExitCode, 255; handle the failure with 'try', or check the operands first with an 'if' that rules it out
```

<!-- test: halving-an-exit-code-with-try-builds-on-every-target -->
The halving above with its `try`, which no target finds needless.
```maxon
function half(c ExitCode) returns ExitCode
	return try c / 2 otherwise panic("half")
end 'half'

function main() returns ExitCode
	return half(9)
end 'main'
```
```exitcode
4
```

<!-- test: a-guard-at-255-makes-an-exit-code-on-every-target -->
A guard at `255` proves the conversion on every target.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function clampTo(n Wide) returns ExitCode
	if n <= 255 then return n
	return 255
end 'clampTo'

function main() returns ExitCode
	return clampTo(opaque(300))
end 'main'
```
```exitcode
255
```

<!-- test: comparing-an-exit-code-with-255-is-allowed-on-every-target -->
A comparison past `255` is no refusal on Linux, macOS and WASI: the analysis takes an `ExitCode` to be any exit code of some target.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	let c = try opaque(7) as ExitCode otherwise panic("cast")
	if c > 255 'big'
		return 1
	end 'big'
	return c
end 'main'
```
```exitcode
7
```

<!-- test: error.a-try-around-a-constant-every-target-holds-is-needless -->
`200` is an exit code on every target, so its `try` is needless on each.
```maxon
function main() returns ExitCode
	return try 200 as ExitCode otherwise 1
end 'main'
```
```maxoncstderr
error E3944: specs/exit-code-range/error.a-try-around-a-constant-every-target-holds-is-needless.maxon:3:9: '200 as ExitCode' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.a-try-around-a-product-of-exit-codes-is-needless -->
A product of an `ExitCode` is computed in a word, which `150 * 2` cannot overflow, and is converted where it is used.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	let k = try opaque(150) as ExitCode otherwise panic("cast")
	let m = try k * 2 otherwise panic("product")
	print("{m}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3944: specs/exit-code-range/error.a-try-around-a-product-of-exit-codes-is-needless.maxon:10:10: 'k * 2' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: error.a-wide-value-to-exit-is-refused-on-every-target -->
A `Wide` argument is no `ExitCode` without a cast, on every target, Windows' range holding it or not.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	Process.exit(opaque(300))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-wide-value-to-exit-is-refused-on-every-target.maxon:9:10: argument type mismatch for 'code': expected 'ExitCode', got 'Wide' — 'ExitCode' does not hold every value of 'Wide': cast it with 'as ExitCode', which fails or converts a value outside 'ExitCode', or give it a type that 'ExitCode' holds
error E3071: specs/exit-code-range/error.a-wide-value-to-exit-is-refused-on-every-target.maxon:10:2: unreachable code after 'Process.exit'
```
```Maxoncstderr:x64-windows
error E3005: specs/exit-code-range/error.a-wide-value-to-exit-is-refused-on-every-target.maxon:9:10: argument type mismatch for 'code': expected 'ExitCode', got 'Wide' — cast the argument with 'as ExitCode'
error E3071: specs/exit-code-range/error.a-wide-value-to-exit-is-refused-on-every-target.maxon:10:2: unreachable code after 'Process.exit'
```

<!-- test: error.a-wide-payload-is-refused-on-every-target -->
The same for a union's payload.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

union Outcome
	done(code ExitCode)
	failed
end 'Outcome'

function outcome() returns Outcome
	return Outcome.done(opaque(300))
end 'outcome'

function main() returns ExitCode
	return match outcome() 'm'
		done(c) gives c
		failed gives 1
	end 'm'
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-wide-payload-is-refused-on-every-target.maxon:14:33: type mismatch: 'expected ExitCode, got Wide' — 'ExitCode' does not hold every value of 'Wide': cast it with 'as ExitCode', which fails or converts a value outside 'ExitCode', or give it a type that 'ExitCode' holds
```
```Maxoncstderr:x64-windows
error E3005: specs/exit-code-range/error.a-wide-payload-is-refused-on-every-target.maxon:14:33: type mismatch: 'expected ExitCode, got Wide' — cast the value with 'as ExitCode'
```

<!-- test: error.a-let-of-a-sum-is-unchecked-on-every-target -->
The `try` covers the sum, whose type is no `ExitCode`: its `return` is converted against each target's range.
```maxon
typealias Wide = int(0 to u32.max)

function opaque(n Wide) returns Wide
	return n
end 'opaque'

function main() returns ExitCode
	let k = try opaque(150) as ExitCode otherwise panic("cast")
	let m = try k + 200 otherwise 7
	print("{m}\n")
	return m
end 'main'
```
```maxoncstderr
error E3057: specs/exit-code-range/error.a-let-of-a-sum-is-unchecked-on-every-target.maxon:12:9: the value may not fit ExitCode (0 to 255); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
```Maxoncstderr:x64-windows
error E3057: specs/exit-code-range/error.a-let-of-a-sum-is-unchecked-on-every-target.maxon:12:9: the value may not fit ExitCode (0 to 4294967295); handle the failure with 'try', or check the operands first with an 'if' that rules it out
```
