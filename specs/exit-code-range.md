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
what `stdlib/Process.maxon` says and what `docs/LANGUAGE_REFERENCE.md` states at the entry
point. It is a builtin rather than a `typealias` the program writes, and that is the only thing that
distinguishes it from `typealias Percent = int(0 to 100)`. **It is not a distinction the range rule may
see.**

⭐⭐ **THE RANGE IS NOT THE WIDTH, AND NEITHER IS DERIVED FROM THE OTHER.** The two are separate facts and
only one of them is platform-shaped:

- the **WIDTH is `u32` on every target** (`valueTagToStdType`), and deliberately stays there;
- the **RANGE is the platform's**, and on three of four targets it is far narrower than the width.

⛔ **THE RANGE BEING NARROWER THAN THE SLOT IS WHAT MAKES THE ENTRY GUARD WORK, so the width may not
follow the range down.** The runtime half of the call-argument door is a guard at the CALLEE'S ENTRY,
which reads the value out of the parameter slot *after* the ABI has narrowed it. A guard can
only see a truncation while the slot is WIDER than the range: give `ExitCode` a `u8` slot on a POSIX
lane and `takes(opaque(0) - 5)` arrives as `251`, which is inside `int(0 to 255)`, and the guard passes
a value the program never wrote. `Project.maxon`'s `ExitCode` seed and
`Targets/Wasm/StdToWasm.maxon`'s `coerceOnStack` both carry that argument at the two places someone
would reach for the narrower slot.

So every obligation `range-check-panic.md` states for a ranged typealias is `ExitCode`'s too, at every
position a value meets one — a `return`, an explicit `as`, a call argument, a struct field, an array
element:

- **A value known at compile time** that does not fit is a **compile error (E3005)**, naming the value,
  the type and its bounds. `return -1` from a `returns ExitCode` function never builds.
- **A value the compiler cannot fold** that it cannot prove inside the target's range is **E3057** until a
  `try ... as ExitCode otherwise ...` converts it, which checks it where it lands. That `try` is no needless
  `try` (E3944) on a target where the conversion cannot fail, as long as it can fail on another, so one
  program builds for every target; and a value OF `ExitCode` is taken to lie anywhere in `0` to `u32.max`
  on every target, so narrowing one takes a `try` or a guard on Linux and macOS too.

### ⚠ Why this needs saying at all

A builtin with no recorded range — its range a *sentence in a comment*, its width a `StdType` chosen at
the Maxon→Std boundary, nothing connecting the two and nothing checking either — lets a `returns ExitCode`
function returning `-1` compile clean and **give a different answer on each target** — `-1` on x64,
`4294967295` on wasm — because the two disagree about how wide a register holding a `u32` is, and neither
is asked to hold a value the type admits.

**The disagreement is the symptom; the missing check is the defect.** Widening the wasm
representation until the two agreed would make the declared type a lie about representation and
leave every out-of-range value silently accepted on both. The range is the type's promise, so the range
is what is enforced.

⚠ **AND THE RANGE IS NOT THE SPAN OF THE WIDTH.** Answering *"what range?"* with *"whatever the `u32` slot
spans"* gives `int(0 to u32.max)` on every target — the representation's number, read off the slot the
lowering picks, not the language's. It disagrees with `stdlib/Process.maxon` and with
`docs/LANGUAGE_REFERENCE.md` — both of which key the exit-status domain by the OS,
because the OS is what defines it.

**A range derived from the width would make two doors unable to refuse anything.** At `u32` width
`int(0 to u32.max)` **is** the full span of the slot, so *every bit pattern is in range*: there is no
predicate that separates a wrapped `-5` from an honest `4294967291`, and no check standing anywhere on that
value can fire. What closes the call-argument door (see below) is not a Std-IR argument position; it is a
range that says something.

## ⭐⭐ WHAT THE NARROWING COSTS THE OTHER LANES, AND WHY NOTHING BUYS IT BACK

`ExitCode` carries a second job that has nothing to do with exit codes. **`valueTagToStdType` maps
exactly ONE tag — `exitCode` — to `StdType.u32`; every other tag it can return is `i1`, `f64` or `i64`.**
So `ExitCode` is the only INTEGER type in the language whose *values* are narrower than a machine word —
`bool`'s `i1` is the other narrow one and can hold nothing above 1 — and it is the vehicle for six
cases that pin the behaviour of a narrow value slot on `wasm32-wasi`, where such a value lives in an
`i32` local and has to be widened back:

| case | property |
|---|---|
| `first-class-functions/first-class-function.exitcode-return-through-alias-high` | the widen at a DIRECT call result and at a FUNCTION-TYPEALIAS call result |
| `where-clauses/where-clauses.witness-exitcode-return-high` | the widen at a WITNESS dispatch result |
| `first-class-functions/first-class-function.exitcode-through-alias-computes-at-machine-width` | `*`, `not`, `shl` and `>` on an alias-tagged narrow value, immediate and register forms |
| `comparison-operators/compare-against-a-literal-keeps-the-operand-width` | a folded immediate compare taking its width from the left operand |
| `division/divide-a-value-whose-declared-type-is-narrower-than-a-machine-word` | `div`/`mod`, which carry no operand type |
| `closure-capture/closure-capture.capture-exitcode-wide-value` | the closure ENV slot's width |

All six carry a value the POSIX range does not admit (`4000000000`, or `100000` for the env slot),
so all six exclude every lane but x64-windows — the honest marker, because those programs are
*illegal* on POSIX rather than untested there.

⛔⛔ **AND THE READING THEY CARRY IS NOT MERELY UNTESTED ON WASM — IT IS UNREACHABLE, WHICH IS A
STRONGER THING AND A MORE FRAGILE ONE. IT IS WRITTEN DOWN HERE BECAUSE A CHANGE TO EITHER PREMISE
BREAKS IT.** The argument is two lines and both are premises, not observations:

1. **`exitCode` is the sole producer of a narrow VALUE type.** `StdType.u32` has two construction sites:
   `valueTagToStdType`'s `exitCode` arm, and `stdTypeOfAbiClass`, which re-derives it from the narrow BIT
   that arm put there. A user `typealias U32 = int(0 to u32.max)` is a `named` tag and lowers to
   `StdType.i64`.
2. **On Linux, macOS and WASI `ExitCode` admits `[0, 255]`**, and a signed widen first disagrees with an
   unsigned one at `2^31`. The band is empty.

⇒ **no legal program on those lanes can put a value in the disagreeing band.** The defect class is closed
by construction there rather than by a case, and it stays closed only while BOTH premises hold: if some
other value gets a sub-64 Std type, or the POSIX range widens past `2^31`, these six
readings need a new vehicle and the wasm lane has no guard until they get one.

⚠ **AN ARRAY ELEMENT LOOKS LIKE THAT VEHICLE AND IS NOT.** A
`u32`-ranged element genuinely gets a **4-byte STORAGE slot** (`rangedAliasStorageBytes` = 4, visible as
the `i64.const 4` handed to `__managed_create`), and a `4000000000` pushed through one reads back identically
on the host and on wasm. That is a true statement of a *different* property. **The STORAGE width is not
the VALUE width:** `__managed_get` is `(param i64 i64) (result i64 i64)`, the loaded element never occupies an
`i32` local, and the emitted `main` for such a program contains **zero** `extend_i32` instructions of
either signedness — `coerceOnStack` is never asked. A case built on that route would pass with the
sign-extension defect fully present, which makes it a positive control and not a guard. It is not added,
and this paragraph is here so the next reader does not re-derive the attractive wrong answer.

✅ **`Targets/Wasm/StdToWasm.maxon`'s `coerceOnStack` header AGREES WITH THE PARAGRAPH ABOVE**, and carries
the same two premises this section does. The reading both refute is the attractive one: that the widen
stays reachable on wasm through a `u32`-RANGED ARRAY ELEMENT. Its evidence — the 4-byte slot, and the value
agreeing across targets — is real; its conclusion does not follow from it, for the reason above, and the
disassembly is the arbiter. ⚠ **The refutation is written down rather than left implicit, because the
wrong reading is reached independently by anyone who measures the 4-byte slot** — so a reader arriving at
either file finds it rather than re-deriving the appeal.

## Tests

<!-- test: error.negative-literal-return -->
The reproducer. `-1` is a literal, `ExitCode` starts at 0 on every platform, and the two facts are both
in hand at the `return`. The **lower** bound is the one part of the range no target argues about, so this
case would read identically on every lane were the diagnostic not obliged to print the whole range — which
is why it, and the three below it, carry a `` ```Maxoncstderr:x64-windows `` block beside the portable one.
The portable block is the POSIX text; the qualified block wins on Windows.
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
On wasm32-wasi the wide exit value this case computes is outside ExitCode (int(0 to 255)): refused at compile time (E3005) or a range-check panic at run time.

⭐ **THE CLAIM IS "BOTH ENDS ARE ORDINARY VALUES", AND THE TOP END IS A DIFFERENT NUMBER PER
PLATFORM — so this is a TWIN PAIR, not one case with a marker.** A single case would have to pick one
platform's top bound and would then be asserting the claim on one lane only; two cases assert it on all
four. The bound is a `unsupported-targets:` restriction rather than a `` ```Stdout: `` fence because `4294967295` is
not merely *printed* differently on POSIX — it is **not a legal `ExitCode` there at all**, so the program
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
The POSIX half of the pair above: the same claim against `int(0 to 255)`. `255` is the top of the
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
The POSIX half of the pair above. On Linux and macOS the range is `int(0 to 255)`, the low byte the system keeps of a status, so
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
The same program on Linux and macOS, where `ExitCode` is `int(0 to 255)`: the value may not fit, and nothing handles the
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
The conversion cannot fail on Windows, but it can on Linux and macOS, so the `try` that makes the program build there is no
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
The POSIX half of the pair above: `300` is no exit code there, so the conversion fails and the handler panics.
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
Linux and macOS.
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

<!-- test: computed-negative-return-panics -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
⭐ **THE RUNTIME HALF, AND THE CASE THIS SPEC IS ABOUT.** The value is computed, so no literal
check can see it; the `return` is where it meets `ExitCode` and where the guard stands. Unguarded, it
would print `-1` on x64 and `4294967295` on wasm, with no diagnostic on either — a wrong answer that is
not even the SAME wrong answer.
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
```exitcode
2
```
```stderr
panic at computed-negative-return-panics.test:9: Range check failed: value outside typealias 'ExitCode'
Stack trace:
  in negOne
  in main
  in mrt_start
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

### ⭐⭐ THE DOOR WHERE THE ABI NARROWS BEFORE THE GUARD RUNS — CLOSED BY THE RANGE, NOT BY MOVING THE GUARD

Every door here guards the value while it is still a full machine word: a `return`'s guard runs before
the `ret` narrows to the u32 return slot, a cast's before the value is used, a struct field's before the
store (a field declared `ExitCode` takes `alias.underlying`, an 8-byte slot, and an env slot is widened
outright by `wordSlotStorageType`). **The call ARGUMENT is the one door whose guard reads the value AFTER
a narrowing** — the runtime half stands at the **callee's entry**, one guard per narrowed parameter,
standing in front of every caller including the indirect ones — and that rests on a premise a narrowing
ABI falsifies: *the value the callee sees is the value the caller passed.*
`takes(opaque(0) - 5)` arrives inside `takes` as `4294967291` on wasm, byte-for-byte the *legitimate*
`takes(opaque(4294967291))`. x64 refuses `-5` only because its registers never narrowed it.

⛔⛔ **THE GUARD DOES NOT HAVE TO MOVE TO THE CALLER.** Moving it would need an argument position in the
Std IR for every argument (the side table records only CONSTANT ones, `recordConstantArgRangeChecks`) plus
an answer to the indirect-call question the entry position solves. **None of that is needed.**

*"At `u32` width `int(0 to u32.max)` **is** the FULL range, so every bit pattern is in range and there is
no predicate that separates the two"* is true — and it is a statement about **the range**, not about where
the guard stands. The identity holds only for a RANGE derived from the WIDTH. With `ExitCode`'s true
platform range the two values are not the same value: `4294967291` is outside `int(0 to 255)`, and the
entry guard separates them at the entry. **The range closes this door, with the guard where it stands.**

⚠ **AND HERE IS WHAT WOULD BREAK IT, because the cure is a RELATION between two numbers rather than a
number.** A guard at the callee's entry can only see a truncation while the **slot is WIDER than the
range**. `ExitCode`'s slot is deliberately `u32` on every target: put a `u8` slot under it on a
POSIX lane — the width that "obviously" matches an `int(0 to 255)` — and `-5` arrives as `251`, which is
*inside* the range, and the guard passes it. The wrong answer would come back wearing a check.
`Targets/Wasm/StdToWasm.maxon`'s `coerceOnStack` carries the same warning at the place someone would
reach for that `u8`.

⚠ The compile-time half of this door is closed on every target — `takes(-3)` above never builds.

<!-- test: computed-argument-is-guarded-at-the-callee-entry -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
The half that holds whatever the range: where the ABI passes the argument at full width,
the entry guard refuses it, and the panic names the parameter's own declaration line rather than the
caller's — one guard serves every call site, so the caller's line is not a fact it holds.
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function takes(code ExitCode) returns ExitCode
	return code
end 'takes'

function main() returns ExitCode
	let base = opaque(0) as ExitCode
	return takes(base - 5)
end 'main'
```
```exitcode
2
```
```stderr
panic at computed-argument-is-guarded-at-the-callee-entry.test:8: Range check failed: value outside typealias 'ExitCode'
Stack trace:
  in takes
  in main
  in mrt_start
```

<!-- test: computed-argument-is-guarded-on-a-narrowing-abi -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
⭐⭐ **THE wasm TWIN OF THE CASE ABOVE, AND IT NEEDS NO MECHANISM OF ITS OWN.** The identical program;
only the lane differs, and on this lane the ABI narrows the argument to `i32` before the callee's guard
ever sees it. An unguarded answer here is exit **251** — `-5` truncated to `u32` and then masked to a byte
by WASI — with no diagnostic.

It is kept as a SEPARATE case from its x64 sibling rather than merged into one portable case because the
two pin different facts: the sibling says the guard catches a value the ABI *did not* touch, this one
says it still catches a value the ABI *did* narrow. A single portable case would assert the weaker of the
two on every lane and the stronger one nowhere.

⚠ **WHAT MAKES IT PASS IS THE RANGE, NOT THE GUARD'S POSITION** — see the section above. The truncated
`-5` arrives as `4294967291`, which is not a value `ExitCode` admits on this lane, so the guard standing
at the entry has something to refuse.
```maxon
typealias Integer = int(i64.min to i64.max)

function opaque(n Integer) returns Integer
	return n
end 'opaque'

function takes(code ExitCode) returns ExitCode
	return code
end 'takes'

function main() returns ExitCode
	let base = opaque(0) as ExitCode
	return takes(base - 5)
end 'main'
```
```exitcode
2
```
```stderr
panic at computed-argument-is-guarded-on-a-narrowing-abi.test:8: Range check failed: value outside typealias 'ExitCode'
Stack trace:
  in takes
  in main
  in mrt_start
```

### Joins, and the return sites a guard must reach

⭐⭐ **THESE ARE REGRESSION CASES FOR A WRONG ANSWER, NOT NEW SURFACE.** The guard's elision is correct
wherever the value's own range is already inside the declared one. **It is NOT correct at a JOIN whose
incoming value is wider than the declared type** — the premise the guard stands on is lost at the phi —
and a `return` in a `throws` function owes its guard exactly as any other `return` does.

⚠⚠ **TWO READINGS MAKE THE DEFECT LOOK SMALLER THAN IT IS, AND BOTH ARE WRONG:**

  * *"a `return` inside a `throws` function's **`match` arm**"* — the `match` is not the trigger. The
    terminator is: a throwing function leaves through `errorReturn` rather than `ret`, so the pass
    resolving a return site must recognise both. **Every ranged `return` in every `throws` function**
    needs the guard, `match` or no `match`, which
    `throws-plain-return-is-guarded` below pins in its general form.
  * *"**`try/otherwise` does NOT lose it**"* — true only with a LITERAL fallback, which is the one shape
    that is separately checked at compile time (`requireOtherwiseInRangedReturn` refuses an out-of-range
    literal and checks nothing else). With a variable the merge loses the premise exactly as the other
    joins do — `try-otherwise-nonliteral-fallback-is-guarded` below. `otherwise <literal>` elides, and
    that is a fact about the LITERAL rather than about `try`.

<!-- test: join-in-a-gives-arm-is-guarded -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
```maxon
typealias Num = int(0 to 1000)

union Kw
	alpha(n Num)
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end(a Num, b Num)
end 'Kw'

function tagOf(k Kw) returns Num
	return match k 'm'
		alpha(n) gives n
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end(a, b) gives a + b
	end 'm'
end 'tagOf'

function main() returns ExitCode
	let t = tagOf(Kw.end(900, b: 900))
	print("t={t}")
	return 7
end 'main'
```
```exitcode
2
```
```stderr
panic at join-in-a-gives-arm-is-guarded.test:10: Range check failed: value outside typealias 'Num'
Stack trace:
  in tagOf
  in main
  in mrt_start
```

<!-- test: throws-match-arm-return-is-guarded -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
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
```exitcode
2
```
```stderr
panic at throws-match-arm-return-is-guarded.test:15: Range check failed: value outside typealias 'ExitCode'
Stack trace:
  in getValue
  in main
  in mrt_start
```

<!-- test: in-range-join-is-guarded-and-passes -->
<!-- skip: 'end' is a keyword in minimaxon and cannot be used as a name; rename it -->
⛔ **THIS CASE DOES NOT ELIDE.**
Its own emitted code (`--emit-ir`) carries the `__rc_panic` block, and the emitted `matchcont` runs the full
`0 ≤ x ≤ 1000` cascade — because `a + b` denotes no alias, so the arm proves nothing and the merge keeps
its withheld claim. That is CORRECT and is exactly why the sibling above panics on `900 + 900`. **A runtime
case cannot see an elision at all** — an emitted guard and an elided one are the same PASS on an in-range
value — so what it pins is the other half, and the honest half: the withheld claim does not turn a
program the range admits into a panic. The elision itself shows only in emitted code (`--emit-ir`), and
nothing in the suite pins it.
```maxon
typealias Num = int(0 to 1000)

union Kw
	alpha(n Num)
	// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
	end(a Num, b Num)
end 'Kw'

function tagOf(k Kw) returns Num
	return match k 'm'
		alpha(n) gives n
		// TODO: 'end' is a keyword in minimaxon and cannot be used as a name; rename it
		end(a, b) gives a + b
	end 'm'
end 'tagOf'

function main() returns ExitCode
	return tagOf(Kw.end(20, b: 22))
end 'main'
```
```exitcode
42
```

<!-- test: throws-plain-return-is-guarded -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
⭐ **THE GENERAL FORM OF THE CASE ABOVE, AND THE ONE THAT NAMES THE REAL TRIGGER.** No `match`, no
join — one `return v`, past a guard the program never trips, in a function whose only distinguishing
feature is a `throws` clause.
It is worth more than its `match` sibling because the sibling could be read as a statement about match
arms, and this cannot be read as anything but a statement about the terminator: `errorReturn` is what a
throwing function returns through, and a site resolver that knows only `ret` finds nothing to guard.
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
```exitcode
2
```
```stderr
panic at throws-plain-return-is-guarded.test:9: Range check failed: value outside typealias 'ExitCode'
Stack trace:
  in getValue
  in main
  in mrt_start
```

<!-- test: try-otherwise-nonliteral-fallback-is-guarded -->
<!-- skip: language difference: arithmetic that can fail needs a proof or a try, so maxon's run-time trap is a compile error here (docs/DIFFERENCES.md: Arithmetic that can fail needs a proof or a `try`) -->
⭐ **THE `try` MERGE IS A MERGE LIKE THE OTHERS.** The continuation phi is named off the callee's return
type, so it claims `Num`; the ok edge earns that claim (the callee guards its own `return`), but a VARIABLE
fallback earns nothing — only a LITERAL fallback is checked, and only at compile time. Without the claim
withheld, `5000` would reach a `returns Num` caller's `return` wearing `Num`, and the guard would be elided
on it.

⚠ Its other half shows in the emitted code (`--emit-ir`) of the whole `otherwise 0` corpus, and nothing
in the suite pins it: the claim is withheld
per EDGE, not per construct, so a literal fallback still proves and still elides. Both halves are needed
— guarding every `trycont` would pass this case and be wrong. ⛔ `in-range-join-is-guarded-and-passes`
is NOT the elision half; a runtime case cannot distinguish an emitted
guard from an elided one on a value the range admits (see its own header). Only the emitted code can.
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
	let w = wide(1000) as Num
	return try mk(b) otherwise w * 5
end 'pick'

function main() returns ExitCode
	let v = pick(true)
	print("v={v}")
	return 7
end 'main'
```
```exitcode
2
```
```stderr
panic at try-otherwise-nonliteral-fallback-is-guarded.test:22: Range check failed: value outside typealias 'Num'
Stack trace:
  in pick
  in main
  in mrt_start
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
code some target has. Each pair below is one program: the Windows half ends with `300`, the Linux and macOS half refuses it
or fails its `try`. Each door is a return, an argument, a payload, a function value's position, a loop, a constant or an
operation.

<!-- test: a-sum-on-an-exit-code-past-posix-is-the-exit-code-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
A sum over an `ExitCode` is held to the range of the target it runs on where its result becomes one: `200 + 100` is an exit code on Windows and fails its `try` on Linux and macOS.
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
The Linux and macOS half of the case above.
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
The same door for a product returned under its `try`: `150 * 2` is an exit code on Windows, and fails on Linux and macOS.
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
The Linux and macOS half of the case above.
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
Operands the analysis knows are judged where the result becomes an `ExitCode`: `255 + 45` fits Windows' range and, with no `try`, is refused on Linux and macOS.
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
The Linux and macOS half of the case above.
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
A parameter's default is a constant held to the target's range: `300` is an exit code on Windows, outside the range on Linux and macOS.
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
The Linux and macOS half of the case above.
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
An enum's raw value returned as an `ExitCode` is a constant: `300` on Windows, refused on Linux and macOS.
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
The Linux and macOS half of the case above.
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
A constant that does not fit is refused whatever handles it: on Windows `300` fits, and the `try` is not needless since Linux and macOS cannot convert it; there the constant is refused.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
A closure's result goes into its function type's `ExitCode` as a `return` does: bare on Windows, refused without a `try` on Linux and macOS.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
A function over an `ExitCode` parameter stands for a `function(Wide)` only where every `Wide` is an `ExitCode`, Windows: on Linux and macOS a call through the value would hand it `300`.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
A tuple of `ExitCode`s holds values that passed the cast: on Linux and macOS the cast fails before the tuple is built.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
A match over an `ExitCode` past `255` exists only on Windows; on Linux and macOS the cast that makes it fails.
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
The Linux and macOS half of the case above.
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
A `return` of a `match` converts each arm's value: bare on Windows, refused without a `try` on Linux and macOS.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
A guard proves what it says: `n <= 300` is enough on Windows and not on Linux and macOS.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
A counted loop from an `ExitCode` to `300` counts in `ExitCode`: its bound is refused on Linux and macOS.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
The Linux and macOS half of the case above.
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
The same for an `Option with ExitCode`.
```maxon
typealias Wide = int(0 to u32.max)

function main() returns ExitCode
	var o = Option.some(0 as ExitCode)
	for i in 0 to 300 'l'
		o = Option.some(i)
	end 'l'
	return o.unwrap()
end 'main'
```
```exitcode
300
```

<!-- test: error.a-loop-counter-past-posix-is-no-option-on-posix -->
<!-- unsupported-targets: x64-windows -->
The Linux and macOS half of the case above.
```maxon
typealias Wide = int(0 to u32.max)

function main() returns ExitCode
	var o = Option.some(0 as ExitCode)
	for i in 0 to 300 'l'
		o = Option.some(i)
	end 'l'
	return o.unwrap()
end 'main'
```
```maxoncstderr
error E3005: specs/exit-code-range/error.a-loop-counter-past-posix-is-no-option-on-posix.maxon:7:20: Value 300 is outside the range of 'ExitCode' (int(0 to 255)) — 'ExitCode' does not hold every value of 'int(0 to 300)': cast it with 'as ExitCode', which fails or converts a value outside 'ExitCode', or give it a type that 'ExitCode' holds
```

<!-- test: an-authors-exit-code-to-1000-is-an-entry-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
An author's `ExitCode` is an entry's return type where the builtin holds its range: `int(0 to 1000)` on Windows, not on Linux and macOS.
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
The Linux and macOS half of the case above.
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
A value of `ExitCode` may be any exit code some target has, so even `c / 2` may not fit `int(0 to 255)`: Linux and macOS refuse it without a `try`, which the case below writes.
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
The Linux and macOS half of the case above.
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
A comparison past `255` is no refusal on Linux and macOS: the analysis takes an `ExitCode` to be any exit code of some target.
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
