---
feature: runtime-source-tier
status: stable
keywords: [runtime, raw-intrinsics, compiler-internals, source-tier, reserved-identifier]
category: diagnostics
---

# The Runtime Source Tier

## Documentation

A `runtime/` directory sits at the checkout root beside `stdlib/`, and its `.maxon` files are the **runtime source tier**:
the runtime that every program is linked with, written in Maxon and read by the compiler from the tree. A runtime file is
parsed, type-checked and lowered like any other file, and it has two privileges that no other file has:

- **It may declare a `__`-prefixed name.** The reservation that refuses user code a name of the compiler's reserved space
  (`E2051`) does not apply in the tier. One entry of the tier wears no prefix and cannot take one, because its name is a
  frame a backtrace prints: `maxon_force_segfault` (`specs/safety.md`). It is reserved by name in the free-function name
  space under the same `E2051`.
- **It may call a `__Raw.*` intrinsic.** `__Raw` is the closed table of raw machine operations (`maxon-bin/ast/builtins_raw.tsv`):
  loads and stores of bytes and words at an address, unchecked arithmetic, atomics, vector operations, frame buffers, copies,
  the addresses of the program's globals, system calls and calls of imported functions. A file outside the tier that calls
  one is `E3152`; a name that is no row of the table is `E3004` in the tier as anywhere.

The tier is a module of its own, and the names of a module are always qualified: a program that calls a runtime declaration
by its bare name finds no such function (`E3004`), and a declaration the runtime marks `export` or `public` does not contest
a program's own name. Nothing else is restricted: a runtime file may hold a `String` or any managed value, loop over raw
words, catch an error that owns nothing and end the process with `__Raw.exitProcess`, with a constant code or a computed one.

## Tests

<!-- test: runtime-file-may-declare-a-reserved-name -->
The declaration privilege. A file under `runtime/` may declare a `__`-prefixed name, which the reservation (E2051) refuses
every other file outside the library tiers (`reserved-double-underscore.md`); this is the positive control on it: the
declaration compiles.

`main` deliberately does not call `__probe_answer`. What is under test is the declaration, and a call would bring the call
privilege (the case below) into the same case.
```maxon
// --- runtime-file: Probe.maxon
function __probe_answer() returns ExitCode
	return 7
end '__probe_answer'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-call-a-raw-intrinsic -->
A runtime file may call a `__Raw` intrinsic, which no other file may. Declaring a reserved name and calling a raw
intrinsic are separate privileges, and this one is pinned on its own: `__Raw.threadContext` takes no argument, so
nothing about the case turns on argument lowering.
```maxon
// --- runtime-file: Probe.maxon
function probeContext() returns Count
	return __Raw.threadContext()
end 'probeContext'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-read-a-compiler-owned-global -->
A runtime file may read a global the compiler owns, through the address a `__Raw` row gives: `stdoutAddress` is the address
of the word that holds the standard output's handle, and `loadWord` reads it.
```maxon
// --- runtime-file: Probe.maxon
function probeStdout() returns Count
	return __Raw.loadWord(__Raw.stdoutAddress(), offset: 0)
end 'probeStdout'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-address-a-single-byte -->
A runtime file may store and load one byte through an address: the byte `storeByte` writes into a frame buffer is the
byte `loadByte` reads back.
```maxon
// --- runtime-file: Probe.maxon
let ProbeFrameBytes = 8 as Count

let ProbeByte = 255 as Byte

function probeBytes() returns Count
	let addr = __Raw.frameBuffer(ProbeFrameBytes)
	__Raw.storeByte(addr, offset: 0, value: ProbeByte)
	return __Raw.loadByte(addr, offset: 0) as Count
end 'probeBytes'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-update-a-word-atomically -->
A runtime file may update a word atomically, with an add that gives the prior value and a compare-exchange that gives the
value it found.
```maxon
// --- runtime-file: Probe.maxon
let ProbeFrameBytes = 8 as Count

let ProbeDelta = 1 as Count

let ProbeExpected = 1 as Count

let ProbeReplacement = 7 as Count

function probeAtomics() returns Count
	let addr = __Raw.frameBuffer(ProbeFrameBytes)
	let prior = __Raw.atomicAdd(addr, offset: 0, value: ProbeDelta)
	let found = __Raw.compareExchange(addr, offset: 0, expected: ProbeExpected, desired: ProbeReplacement)
	return __Raw.wrappingAdd(prior, right: found)
end 'probeAtomics'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-copy-a-range-of-bytes -->
A runtime file may copy a range of bytes from one address to another, `copyBytes` over two frame buffers.
```maxon
// --- runtime-file: Probe.maxon
let ProbeCopyBytes = 16 as Count

function probeCopy()
	let source = __Raw.frameBuffer(ProbeCopyBytes)
	let target = __Raw.frameBuffer(ProbeCopyBytes)
	__Raw.copyBytes(source, target: target, count: ProbeCopyBytes)
end 'probeCopy'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-raw-op-wasm-lacks-in-the-runtime-is-no-refusal-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
⛔⛔ **A `__Raw` ROW'S SYSTEMS ARE JUDGED WHERE THE RUNTIME CALLS IT, AND THE RUNTIME OF `wasm32-wasi` IS NOT REFUSED.** A
`rawIntrinsic` op names no callee and no runtime entry, so there is no crossing to refuse it at: a call of a row that a system
does not lower (`on=` in `builtins_raw.tsv`: `syscall0` is Linux's alone) is E3104 in the runtime's source on a native target, which keeps such
a call in the `#if os(..)` arm of the systems that lower it. The runtime compiled for `wasm32-wasi` is the one source that
is not refused, since its facilities are the entries of `runtime_entries.tsv` that the target lacks and the code of such an entry
a program cannot reach is never run: the op is lowered as a trap. A function of the runtime that names one
and that nothing calls is therefore no reason for the build of a program to stop, and the program runs.

⚠ A WASI component has ONE thread and no system call, so the permanent kind of refusal belongs to the entries the program's own
code reaches (E3104 at the call it wrote), never to the raw op, which no program names.
```maxon
// --- runtime-file: Probe.maxon
function probeSyscall(number Count) returns Count
	return __Raw.syscall0(number)
end 'probeSyscall'
// --- file: main.maxon
function main() returns ExitCode
	return 4
end 'main'
```
```exitcode
4
```

<!-- test: runtime-file-may-walk-raw-words-in-a-loop -->
A runtime file may loop over raw words: a counted loop that adds with `wrappingAdd`, and a `while` that shifts a word down
until it is empty.
```maxon
// --- runtime-file: Probe.maxon
function probeWords() returns Count
	var total = 0 as Count
	for i in 0 upto 4 'eachIndex'
		total = __Raw.wrappingAdd(total, right: i as Count)
	end 'eachIndex'
	var bits = total
	var runs = 0 as Count
	while bits > 0 'eachRun'
		runs = __Raw.wrappingAdd(runs, right: bits and 1)
		bits = bits shr 1
	end 'eachRun'
	return runs
end 'probeWords'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-catch-an-unmanaged-error -->
A runtime file may catch an error of a type that owns nothing: the division by a word the compiler cannot prove to be
nonzero is handled by a `try` block that matches the error.
```maxon
// --- runtime-file: Probe.maxon
function probeCaught() returns Count
	let context = __Raw.threadContext()
	var answer = 0 as Count
	try (100 / context) otherwise (e) 'handle'
		match e 'kind'
			divisionByZero then answer = 1 as Count
			overflow then answer = 2 as Count
			negativeShift then answer = 3 as Count
		end 'kind'
	end 'handle'
	return answer
end 'probeCaught'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-abort-the-process -->
A runtime file may end the process through `__Raw.exitProcess`, with a constant code or one it computes.
```maxon
// --- runtime-file: Probe.maxon
let ProbeAbortCode = 93 as Count

function __probe_abort() returns Count
	__Raw.exitProcess(ProbeAbortCode)
end '__probe_abort'

function __probe_computed_abort(code Count) returns Count
	__Raw.exitProcess(code)
end '__probe_computed_abort'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: raw-intrinsic-refused-outside-the-runtime-tier -->
The negative control on the call privilege. The positive cases above prove that the privilege is not empty; this one proves it
is not universal. A file outside the tier that calls a row of `__Raw` is refused, so no program has a direct call to the raw
machine floor.

The case carries no `// --- runtime-file:` section on purpose: it is an ordinary program, so its refusal is its own and
does not depend on the harness. The wording does not say the name is undefined, since `__Raw.threadContext` is a row: it
says the intrinsic exists and the file is not allowed to reach it.
```maxon
function main() returns ExitCode
	_ = __Raw.threadContext()
	return 0
end 'main'
```
```maxoncstderr
error E3152: <fragment>:3:12: call to '__Raw.threadContext' from outside the runtime source tier: '__Raw' names a raw runtime intrinsic, callable only from a source file under runtime/
```

<!-- test: unlisted-raw-intrinsic-refused-inside-the-runtime-tier -->
A name that is no row of `__Raw` is refused inside the tier as anywhere: the runtime file's call of `__Raw.nope` is an
undefined function.
```maxon
// --- runtime-file: Probe.maxon
function probeNope() returns Count
	return __Raw.nope()
end 'probeNope'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:4:15: call to undefined function '__Raw.nope': the '__' prefix names a compiler intrinsic, and no intrinsic of that name exists
```

<!-- test: runtime-file-may-name-a-managed-value -->
A runtime file may hold a managed value, a `String` in a local: the runtime is a module like any other, and it counts
no references that its own code would have to release.
```maxon
// --- runtime-file: Probe.maxon
function probeManaged() returns ExitCode
	let s = "hello"
	return try s.count() as ExitCode otherwise panic("out of range")
end 'probeManaged'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-build-an-interpolated-string -->
A runtime file may build a `String` by interpolation: the value is made at run time and no name holds it.
```maxon
// --- runtime-file: Probe.maxon
function probeInterpolated() returns Count
	return "a{1}b".count() as Count
end 'probeInterpolated'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-use-an-unnamed-managed-temporary -->
A runtime file may use a `String` that nothing names, as the receiver of a call.
```maxon
// --- runtime-file: Probe.maxon
function probeLength() returns Count
	return "abc".count() as Count
end 'probeLength'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-declare-a-managed-field -->
A runtime file may declare a type with a `String` field.
```maxon
// --- runtime-file: Probe.maxon
type ProbeBox
	var label as String
end 'ProbeBox'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-walk-a-string -->
A runtime file may walk a `String`: the iterable and the `Character` element it binds are managed values, accepted
there like any other.
```maxon
// --- runtime-file: Probe.maxon
function probeWalk() returns Count
	var seen = 0 as Count
	for c in "abc" 'eachByte'
		seen = try seen + c.byteLength() otherwise 0
	end 'eachByte'
	return seen
end 'probeWalk'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-capture-a-mutable-local-in-a-closure -->
A runtime file may bind a closure that captures a mutable local.
```maxon
// --- runtime-file: Probe.maxon
function probeClosure() returns Count
	var total = 0 as Count
	let bump = function(x Count) gives try total + x otherwise 0
	total = bump(1 as Count)
	return total
end 'probeClosure'
// --- file: main.maxon
function main() returns ExitCode
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: runtime-file-may-declare-public-a-name-that-a-program-declares -->
A runtime file may mark a declaration `public`, as it may `export` one: a program that declares a function of the same
name keeps its own.
```maxon
// --- runtime-file: Probe.maxon
public function probePublic() returns ExitCode
	return 7
end 'probePublic'
// --- file: main.maxon
function probePublic() returns ExitCode
	return 3
end 'probePublic'

function main() returns ExitCode
	return probePublic()
end 'main'
```
```exitcode
3
```

<!-- test: runtime-file-may-export-a-name-that-a-program-declares -->
A runtime file may mark a declaration `export`: the runtime is a module whose names a program does not see bare, so a
program that declares a function of the same name keeps its own.
```maxon
// --- runtime-file: Probe.maxon
export function probeExported() returns ExitCode
	return 7
end 'probeExported'
// --- file: main.maxon
function probeExported() returns ExitCode
	return 3
end 'probeExported'

function main() returns ExitCode
	return probeExported()
end 'main'
```
```exitcode
3
```

<!-- test: a-runtime-declaration-is-not-a-bare-name-of-a-program -->
A runtime file's declaration, with no reserved prefix and no marking, is a name of the runtime module: a program that
calls it bare finds no such function.
```maxon
// --- runtime-file: Probe.maxon
function probeHelper() returns ExitCode
	return 7
end 'probeHelper'
// --- file: main.maxon
function main() returns ExitCode
	return probeHelper()
end 'main'
```
```maxoncstderr
error E3004: <fragment>:8:9: call to undefined function 'probeHelper'
```

