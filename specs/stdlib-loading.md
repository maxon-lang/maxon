---
feature: stdlib-loading
status: stable
keywords: [stdlib, loader, Clock, WallClock, dead-function-elimination, runtime-floor]
category: system
---

# Loading the stdlib

## Documentation

The compiler finds `stdlib/` by walking UP from its own executable's directory, not from the current working
directory: it may be run from any directory, and a spec runner compiles in a throwaway temporary one. A missing
`stdlib/` is a loud, hard error, never a silent skip. The library's modules take part in every compile as the
modules of a program do, so a user program calls the `public` declarations of one — `Clock.nowMs()` and
`WallClock.nowUnixSeconds()` — though the program itself contains no `Clock`. A library declaration that is not
`public` does not exist for a program: a program names the library's API, and naming its internals is the error of an
unknown name.

A user's own declaration of a name the library declares is the program's own and never contests the library's: a
user module is its own namespace, so a user `function sleep`, `function print` or `graphemeBreakProperty` is the one
the program's own call sites reach (see *A user's own declaration outranks a stdlib module's free function* below),
and the library's callers keep reaching the library's.

### An unused stdlib module changes NOTHING

Every stdlib module reaches EVERY compile, so a program that never reads a clock must compile to the exact bytes it
would without `Clock`: the same output on every target. Two things guarantee it.

1. Dead-function elimination drops every stdlib function no reachable code calls, before the back end, so an unused
   `Clock` never reaches instruction selection, register allocation or encoding.

2. The decision to carry the heap, the scheduler or the wall clock is made from the code the program reaches. A
   library function that nothing reaches feeds it nothing, so `Clock.nowMs`, which calls the runtime's clock,
   installs no scheduler for a program that reads no clock. User functions are never skipped: an unreached user body
   still speaks for the program.

This is what keeps the whole of `stdlib/` free: a program that reaches none of it pays for none of it.
`no-clock-is-byte-neutral` below states the guard directly. A stdlib module's own literals, a float constant or the
jump table of a dense `match`, must not move the labels of the program's read-only data either, which
`a-stdlib-modules-literals-are-byte-neutral` reads out of the emitted code.

### A diagnostic raised inside stdlib source is attributed to the crossing call

Stdlib source is compiled as part of the program, so a rejection raised in one of its bodies would be positioned at
ITS path, naming a file the user never opened, for a choice made at a call site somewhere else. The target gate,
`E3104`, is therefore reported at the FIRST call crossing from user code INTO the library, and it names the library
function the user wrote. The requirement is transitive through the library's call graph, and a library function
that no path from `main` reaches is refused nowhere. The gate is reachability-BLIND for user code, which is refused
even where `main` never calls it, and reachability-AWARE for library source. The cases that pin it run on
`wasm32-wasi` alone.

## Tests

<!-- test: stdlib-loading.clock-from-stdlib -->
A program that calls `Clock.nowMs()` and `WallClock.nowUnixSeconds()` but declares NEITHER type
compiles and runs — the declarations came from stdlib, not the program. A monotonic reading
and a calendar reading are both positive on any real host.
```maxon
function main() returns ExitCode
	let ms = Clock.nowMs()
	let secs = WallClock.nowUnixSeconds()
	var score = 0 as FullRangeInt
	if ms > 0 'monotonicPositive'
		score = score + 1
	end 'monotonicPositive'
	if secs > 0 'calendarPositive'
		score = score + 1
	end 'calendarPositive'
	return score as ExitCode
end 'main'
```
```exitcode
2
```

<!-- test: stdlib-loading.elapsed-through-a-sibling -->
`Clock.elapsedMs(since:)` is a stdlib function that itself calls another stdlib function
(`Clock.nowMs`), so reaching it must keep BOTH alive through the call graph — the reachability the
runtime-floor skip is computed against. Elapsed time since a reading taken moments earlier is
non-negative.
```maxon
function main() returns ExitCode
	let start = Clock.nowMs()
	var spins = 0 as FullRangeInt
	while spins < 50000 'burn'
		spins = spins + 1
	end 'burn'
	let elapsed = Clock.elapsedMs(start)
	if elapsed >= 0 'nonNegative'
		return 7
	end 'nonNegative'
	return 1
end 'main'
```
```exitcode
7
```

<!-- test: stdlib-loading.nanos-from-stdlib -->
`Clock.nowNanos()` reaches the same monotonic counter as `nowMs` but through the nanosecond entry —
another stdlib function pulled in only because the program names it.
```maxon
function main() returns ExitCode
	let a = Clock.nowNanos()
	let b = Clock.nowNanos()
	if b >= a 'nonDecreasing'
		return 4
	end 'nonDecreasing'
	return 1
end 'main'
```
```exitcode
4
```

<!-- test: stdlib-loading.no-clock-is-byte-neutral -->
A program that mentions no stdlib module must compile to exactly what it did before any of them
existed: the loader hands Clock AND Sleep to this compile too, and every one of their functions is
pruned back out with no runtime floor installed. This case carries NO target restriction, so its
byte-neutrality is checked on wasm as well — loading stdlib must not drag the clock or timer substrate
into any target's program that reads no clock and sleeps nowhere.
```maxon
function main() returns ExitCode
	let answer = 42
	return answer as ExitCode
end 'main'
```
```exitcode
42
```

<!-- test: stdlib-loading.a-stdlib-modules-literals-are-byte-neutral -->
The sibling of `no-clock-is-byte-neutral`, for the half that case cannot see. That program's emitted code
names no `.rdata` label at all, so it shows nothing while every synthetic label in the corpus renumbers.
This one holds a dense-`match` jump table and a String blob, so its emitted code NAMES labels off the one
shared counter — `__jumptable_1` and `__str_blob_0`, the last being the range-check panic message that took
id 0. A stdlib module that registers ANY `.rdata` for code no path from `main` reaches moves both.

⚠ The float constant is still in the program and is still worth having — it is what makes the jump table
share a compile with an island of another kind — but its `__fconst_12.5` label is not a counter
reading: float islands are named by their value and take the labelled door.

⛔⛔ **BUT IT SHOWS THAT ONLY IN ITS EMITTED CODE, SO IT CANNOT FAIL — IT IS A READING, NOT A GATE.** Its
exit code is its only assertion. With
`registerProgramLiteralBlobs`' unreachable-stdlib gate neutralised — an orphan blob at `.rdata` byte 0
of every program in the suite — this case still PASSES. Keep it: its emitted code names the moved labels, which no other case's does. But the
enforcement lives in `ir-specs/stdlib-loading.md`'s `a-stdlib-modules-literals-cannot-reach-the-rdata-image`,
which pins the linked image and goes red.
```maxon
typealias Weight = float(0.0 to 100.0)

enum Marker
	alpha
	beta
	gamma
	delta
	epsilon
	zeta
	eta
	theta
end 'Marker'

function main() returns ExitCode
	let scale = 12.5 as Weight
	let pick = Marker.gamma
	let slot = match pick 'which'
		alpha gives 0
		beta gives 1
		gamma gives 2
		delta gives 3
		epsilon gives 4
		zeta gives 5
		eta gives 6
		theta gives 7
	end 'which'
	return try trunc(scale) + slot otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: stdlib-loading.target-refusal-blames-the-crossing-call -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A stdlib body that bottoms out in a runtime entry with no wasm32-wasi lowering is refused at the USER's
call, and names the stdlib function they wrote — never at `stdlib/Clock.maxon`, a file they never opened
and cannot change.
```maxon
function main() returns ExitCode
	let t = Clock.threadCpuTicks()
	if t > 0 'chk'
		return 4
	end 'chk'
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.target-refusal-blames-the-crossing-call.maxon:3:16: 'Clock.threadCpuTicks' lowers to the runtime entry 'rt.os.threadCpuTicks', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.target-refusal-blames-the-crossing-call-second-entry -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The attribution is a property of the CROSSING and not of one runtime entry: a second stdlib function
reaching a second entry is refused at the same user span, naming what the author wrote and the entry that
has no lowering.

⚠⚠ **THE SUBJECT IS THE ATTRIBUTION, AND NO NATIVE LANE HAS A CROSSING TO SHOW IT ON**, which is a
fact about the table rather than about this case: `TargetFacilities.targetProvidesFacility` answers
`true` for every `HostFacility` on arm64-macOS and on arm64-linux, so
`targetProvidesEveryFacility` short-circuits `checkCalls` there and NO `E3104` can be raised on either.
The one native gap left is x64-linux's `processPriority`, whose only door is a `__Builtins` intrinsic
rather than a stdlib function — so it cannot show a stdlib CROSSING at all.

⇒ Both cases run on wasm32-wasi, and what the pair shows is the half that has a subject: two
different stdlib functions reaching two different entries produce the same attribution. ⚠ **The half it
cannot show is "not of one backend"** — the shape a completed lane leaves behind; a native lane that
grows a new facility is where this case belongs.
```maxon
function main() returns ExitCode
	let c = try TcpClient.connect("127.0.0.1", port: 9) otherwise return 4
	try c.close() otherwise ignore
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.target-refusal-blames-the-crossing-call-second-entry.maxon:3:24: 'TcpClient.connect' lowers to the runtime entry 'rt.os.hostname', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.target-refusal-blames-the-crossing-call-second-entry.maxon:4:8: 'c.close' lowers to the runtime entry 'rt.socket.close', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.target-refusal-is-transitive -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`Directory.isDirectory` reaches no runtime entry itself — it calls `Directory.exists`, which reaches
`rt.os.isDirectory`. The requirement propagates through the stdlib call graph, so the caller is blamed at the
function THEY named, while the entry named is still the one that has no lowering.
```maxon
function main() returns ExitCode
	let d = Directory.isDirectory(FilePath from "x")
	if d 'chk'
		return 4
	end 'chk'
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.target-refusal-is-transitive.maxon:3:20: 'Directory.isDirectory' lowers to the runtime entry 'rt.os.isDirectory', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.target-refusal-blames-the-users-own-helper -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A user's own function is not stdlib, so the crossing is the call INSIDE it — code the user can
actually change — rather than `main`'s call to the helper or anything in `stdlib/`.
```maxon
function reader() returns ThreadCpuTicks
	return Clock.threadCpuTicks()
end 'reader'

function main() returns ExitCode
	let t = reader()
	if t > 0 'chk'
		return 4
	end 'chk'
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.target-refusal-blames-the-users-own-helper.maxon:3:15: 'Clock.threadCpuTicks' lowers to the runtime entry 'rt.os.threadCpuTicks', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.unreached-host-sibling-still-compiles-on-wasm -->
The crossing gate is reachability-AWARE for a STDLIB body: `Process.envEntryName` is pure, but it sits
in the type whose `id` reaches `__proc_pid`, a process entry wasm has no lowering for. Nothing on a path
from `main` calls `id`, so the program compiles for wasm and runs. This is the
byte-neutrality guarantee stated as a run — attributing the refusal to the caller must not turn a host
read the program never reaches into a refusal.

⚠ **THE UNREACHED READER MUST BE STDLIB'S.** A call to a reader written in the program's own source is
refused wherever it sits, reached or not (`stdlib-loading.unreached-user-helper-is-still-refused`).
```maxon
function main() returns ExitCode
	let name = Process.envEntryName("HOME=/root")
	print("{name}\n")
	return 4
end 'main'
```
```exitcode
4
```
```stdout
HOME
```

<!-- test: stdlib-loading.reached-host-sibling-is-refused-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The contrast to the case above: the same function, with its sibling `Process.id` now on the path from
`main`. That sibling's entry has no wasm32-wasi lowering, so the call into it is refused at the span the
author wrote.
```maxon
function main() returns ExitCode
	let pid = Process.id()
	let name = Process.envEntryName("PID={pid}")
	print("{name}\n")
	return 4
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.reached-host-sibling-is-refused-on-wasm.maxon:3:20: 'Process.id' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-body-reaching-a-provided-and-a-refused-entry-is-refused-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`HttpClient.get` reads the monotonic clock, which wasm32-wasi provides, and dials a socket, which it does not.
A body that reaches both is refused at the crossing, and the diagnostic names the entry the target lacks.
```maxon
function main() returns ExitCode
	let response = try HttpClient.get("http://127.0.0.1:9/") otherwise return 4
	print("{response.body().byteLength()}\n")
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-body-reaching-a-provided-and-a-refused-entry-is-refused-on-wasm.maxon:3:32: 'HttpClient.get' lowers to the runtime entry 'rt.os.hostname', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-body-reaching-two-refused-entries-blames-the-first-call-in-its-source -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A library body whose two calls each reach an entry wasm32-wasi lacks is blamed for the entry its earlier call
reaches, in the order its source writes them. The calls cross a function boundary, so neither entry is named in
the body itself, and the entry the earlier call reaches (`rt.os.threadCpuTicks`) sorts after the later one's
(`rt.os.processId`), so the answer is not the least name.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public function ticksArePositive() returns bool
	return Clock.threadCpuTicks() > 0
end 'ticksArePositive'

public function pidIsPositive() returns bool
	return Process.id() > 0
end 'pidIsPositive'

public function bothArePositive() returns bool
	let ticks = ticksArePositive()
	let pid = pidIsPositive()
	return ticks and pid
end 'bothArePositive'

// --- file: main.maxon
function main() returns ExitCode
	if bothArePositive() 'both'
		return 4
	end 'both'
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-body-reaching-two-refused-entries-blames-the-first-call-in-its-source.maxon:19:5: 'bothArePositive' lowers to the runtime entry 'rt.os.threadCpuTicks', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.swapping-the-two-calls-swaps-the-blamed-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The same body with its two call lines swapped: the entry the now-earlier call reaches is the one blamed.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public function ticksArePositive() returns bool
	return Clock.threadCpuTicks() > 0
end 'ticksArePositive'

public function pidIsPositive() returns bool
	return Process.id() > 0
end 'pidIsPositive'

public function bothArePositive() returns bool
	let pid = pidIsPositive()
	let ticks = ticksArePositive()
	return ticks and pid
end 'bothArePositive'

// --- file: main.maxon
function main() returns ExitCode
	if bothArePositive() 'both'
		return 4
	end 'both'
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.swapping-the-two-calls-swaps-the-blamed-entry.maxon:19:5: 'bothArePositive' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-user-crossing-and-a-library-caller-of-one-credit-name-the-same-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A value of an enum is widened to an interface it implements, and the interface's table holds every requirement the enum
answers, so the widening reaches the entry of the first of them that reaches one, in the order the interface declares them:
`Kind.nearest` calls the refused entry's reader directly (`rt.os.threadCpuTicks`), and `Kind.farthest` reaches
`Process.id` three calls down (`rt.os.processId`), which sorts before it by name. The program's widening of `Kind.only` to a
`Source` is refused for the first, and so is a library caller of the same credit (`driveKind`), so the two answers agree
and a choice that fell to the name would split them.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Source
	function nearest() returns bool
	function farthest() returns bool
end 'Source'

public enum Kind implements Source
	only

	public function nearest() returns bool
		return Clock.threadCpuTicks() > 0
	end 'nearest'

	public function farthest() returns bool
		return pidMiddle()
	end 'farthest'
end 'Kind'

function pidFloor() returns bool
	return Process.id() > 0
end 'pidFloor'

function pidMiddle() returns bool
	return pidFloor()
end 'pidMiddle'

function readFrom(item Source) returns bool
	return item.nearest()
end 'readFrom'

public function driveKind() returns bool
	return readFrom(Kind.only)
end 'driveKind'

// --- file: main.maxon
function userSide(item Source) returns bool
	return item.farthest()
end 'userSide'

function main() returns ExitCode
	if userSide(Kind.only) and driveKind() 'both'
		return 4
	end 'both'
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-user-crossing-and-a-library-caller-of-one-credit-name-the-same-entry.maxon:42:19: a value widened to an interface lowers to the runtime entry 'rt.os.threadCpuTicks', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-user-crossing-and-a-library-caller-of-one-credit-name-the-same-entry.maxon:42:29: 'driveKind' lowers to the runtime entry 'rt.os.threadCpuTicks', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-shallow-witness-claim-outranks-a-deep-named-claim-of-equal-rank-at-a-witness-edge -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`Kind.deepest` names a refused entry three calls down (`Process.id`, `rt.os.processId`). `Kind.shallowest`, declared by
the same enum, reaches another refused entry (`Clock.threadCpuTicks`) one call down, but it answers `Shallow`, not `Deep`.
A value widened to `Deep` is judged by the table of `Deep` alone, so `Kind.shallowest` is not met and the entry named is
`rt.os.processId`, though `rt.os.threadCpuTicks` is the nearer one. The library caller (`driveKind`) and the program's own
widening agree.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Deep
	function deepest() returns bool
end 'Deep'

public interface Shallow
	function shallowest() returns bool
end 'Shallow'

public enum Kind implements Deep, Shallow
	only

	public function deepest() returns bool
		return pidMiddle()
	end 'deepest'

	public function shallowest() returns bool
		return Clock.threadCpuTicks() > 0
	end 'shallowest'
end 'Kind'

function pidFloor() returns bool
	return Process.id() > 0
end 'pidFloor'

function pidMiddle() returns bool
	return pidFloor()
end 'pidMiddle'

function readFrom(item Deep) returns bool
	return item.deepest()
end 'readFrom'

public function driveKind() returns bool
	return readFrom(Kind.only)
end 'driveKind'

// --- file: main.maxon
function userSide(item Deep) returns bool
	return item.deepest()
end 'userSide'

function main() returns ExitCode
	if userSide(Kind.only) and driveKind() 'both'
		return 4
	end 'both'
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-shallow-witness-claim-outranks-a-deep-named-claim-of-equal-rank-at-a-witness-edge.maxon:45:19: a value widened to an interface lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-shallow-witness-claim-outranks-a-deep-named-claim-of-equal-rank-at-a-witness-edge.maxon:45:29: 'driveKind' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-bound-call-past-a-call-nested-too-deep-reaches-an-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`innermost` is called at a type that nests too deep for an instance of it to be made, and calls a method through the bound of
its type parameter, which at `Kind` reaches a refused entry. The call of `entry` that gives it `Kind` is refused.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

// --- file: main.maxon
export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

function inner(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return innermost(Wrap.make(Wrap.make(x)))
end 'inner'

function innermost(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return x.probe()
end 'innermost'

function main() returns ExitCode
	if entry(Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-bound-call-past-a-call-nested-too-deep-reaches-an-entry.maxon:43:5: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-bound-call-past-a-call-nested-too-deep-reaches-an-entry-from-another-module -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above in two modules.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

// --- file: lib/lib.maxon
export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

function inner(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return innermost(Wrap.make(Wrap.make(x)))
end 'inner'

function innermost(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return x.probe()
end 'innermost'

// --- file: main.maxon
function main() returns ExitCode
	if lib.entry(Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-bound-call-past-a-call-nested-too-deep-reaches-an-entry-from-another-module.maxon:44:9: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-value-widened-past-a-call-nested-too-deep-reaches-an-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
As above, where `innermost` widens the value to the interface instead, whose table holds the method.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

// --- file: main.maxon
export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

function inner(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return innermost(Wrap.make(Wrap.make(x)))
end 'inner'

function innermost(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return drive(x)
end 'innermost'

function drive(item Probed) returns bool
	return item.probe()
end 'drive'

function main() returns ExitCode
	if entry(Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-value-widened-past-a-call-nested-too-deep-reaches-an-entry.maxon:47:5: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-value-widened-past-a-call-nested-too-deep-reaches-an-entry-from-another-module -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above in two modules.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

// --- file: lib/lib.maxon
export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

function inner(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return innermost(Wrap.make(Wrap.make(x)))
end 'inner'

function innermost(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return drive(x)
end 'innermost'

function drive(item Probed) returns bool
	return item.probe()
end 'drive'

// --- file: main.maxon
function main() returns ExitCode
	if lib.entry(Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-value-widened-past-a-call-nested-too-deep-reaches-an-entry-from-another-module.maxon:48:9: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-generic-functions-calls-past-a-call-nested-too-deep-reach-an-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`brings` gives `entry` a type whose method reaches a refused entry past a call nested too deep, and `runsLibrary` calls a function of the library that reaches one at a type that nests too deep. Each has a type parameter and nothing calls it, and each call is refused.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public type Prober uses T
	export var item as T

	public static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	public function runs() returns bool
		return Process.id() > 0
	end 'runs'
end 'Prober'

// --- file: main.maxon
export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function settle(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return x.probe()
end 'park'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

export function brings(consumes y U) uses U returns bool where U implements Droppable
	return entry(Kind.only)
end 'brings'

export function runsLibrary(consumes y U) uses U returns bool where U implements Droppable
	let p = Prober.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(y))))))))))))))))))
	return p.runs()
end 'runsLibrary'

function main() returns ExitCode
	print("neither is called\n")
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-generic-functions-calls-past-a-call-nested-too-deep-reach-an-entry.maxon:55:9: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-generic-functions-calls-past-a-call-nested-too-deep-reach-an-entry.maxon:60:11: 'p.runs' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-generic-functions-calls-past-a-call-nested-too-deep-reach-an-entry-within -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above with the calls within the depth.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public type Prober uses T
	export var item as T

	public static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	public function runs() returns bool
		return Process.id() > 0
	end 'runs'
end 'Prober'

// --- file: main.maxon
export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function settle(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return x.probe()
end 'park'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return settle(Wrap.make(x))
end 'entry'

export function brings(consumes y U) uses U returns bool where U implements Droppable
	return entry(Kind.only)
end 'brings'

export function runsLibrary(consumes y U) uses U returns bool where U implements Droppable
	let p = Prober.make(Wrap.make(Wrap.make(Wrap.make(y))))
	return p.runs()
end 'runsLibrary'

function main() returns ExitCode
	print("neither is called\n")
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-generic-functions-calls-past-a-call-nested-too-deep-reach-an-entry-within.maxon:55:9: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-generic-functions-calls-past-a-call-nested-too-deep-reach-an-entry-within.maxon:60:11: 'p.runs' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-generic-functions-calls-past-a-call-nested-too-deep-reach-an-entry-from-another-module -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The first program in two modules.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public type Prober uses T
	export var item as T

	public static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	public function runs() returns bool
		return Process.id() > 0
	end 'runs'
end 'Prober'

// --- file: lib/lib.maxon
export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function settle(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return x.probe()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

export function brings(consumes y U) uses U returns bool where U implements Droppable
	return entry(Kind.only)
end 'brings'

export function runsLibrary(consumes y U) uses U returns bool where U implements Droppable
	let p = Prober.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(y))))))))))))))))))
	return p.runs()
end 'runsLibrary'

function main() returns ExitCode
	print("neither is called\n")
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-generic-functions-calls-past-a-call-nested-too-deep-reach-an-entry-from-another-module.maxon:56:9: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-generic-functions-calls-past-a-call-nested-too-deep-reach-an-entry-from-another-module.maxon:61:11: 'p.runs' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-functions-calls-of-two-methods-of-a-type-argument-past-calls-nested-too-deep-reach-an-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`fork` calls two methods of its type parameter past two calls nested too deep, the first past one more, and `Kind` reaches another refused entry in each. That of the first call is named.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public interface Asked
	function asks() returns bool
end 'Asked'

public enum Kind implements Probed, Asked
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'

	public function asks() returns bool
		return Clock.threadCpuTicks() > 0
	end 'asks'
end 'Kind'

// --- file: main.maxon
export typealias Num = int(0 to 9)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function probes(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return probesEnd(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on)
end 'probes'

export function probesEnd(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return on.probe()
end 'probesEnd'

export function asks(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return on.asks()
end 'asks'

export function fork(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return probes(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on) or asks(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Num))))))))))))))))), on: on)
end 'fork'

function main() returns ExitCode
	if fork(1 as Num, on: Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-functions-calls-of-two-methods-of-a-type-argument-past-calls-nested-too-deep-reach-an-entry.maxon:51:5: 'fork' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-functions-calls-of-two-methods-of-a-type-argument-past-calls-nested-too-deep-reach-an-entry-reversed -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above with its declarations in the reverse order.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public interface Asked
	function asks() returns bool
end 'Asked'

public enum Kind implements Probed, Asked
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'

	public function asks() returns bool
		return Clock.threadCpuTicks() > 0
	end 'asks'
end 'Kind'

// --- file: main.maxon
function main() returns ExitCode
	if fork(1 as Num, on: Kind.only) then return 1
	return 0
end 'main'

export function fork(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return probes(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on) or asks(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Num))))))))))))))))), on: on)
end 'fork'

export function asks(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return on.asks()
end 'asks'

export function probesEnd(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return on.probe()
end 'probesEnd'

export function probes(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return probesEnd(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on)
end 'probes'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export typealias Num = int(0 to 9)
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-functions-calls-of-two-methods-of-a-type-argument-past-calls-nested-too-deep-reach-an-entry-reversed.maxon:25:5: 'fork' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-functions-calls-of-two-methods-of-a-type-argument-past-calls-nested-too-deep-reach-an-entry-from-another-module -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The first program in two modules.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public interface Asked
	function asks() returns bool
end 'Asked'

public enum Kind implements Probed, Asked
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'

	public function asks() returns bool
		return Clock.threadCpuTicks() > 0
	end 'asks'
end 'Kind'

// --- file: lib/lib.maxon
export typealias Num = int(0 to 9)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function probes(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return probesEnd(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on)
end 'probes'

export function probesEnd(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return on.probe()
end 'probesEnd'

export function asks(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return on.asks()
end 'asks'

export function fork(consumes x T, on B) uses T, B returns bool where T implements Droppable, B implements Probed, B implements Asked
	return probes(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on) or asks(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Num))))))))))))))))), on: on)
end 'fork'

// --- file: main.maxon
function main() returns ExitCode
	if lib.fork(1 as lib.Num, on: Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-functions-calls-of-two-methods-of-a-type-argument-past-calls-nested-too-deep-reach-an-entry-from-another-module.maxon:52:9: 'fork' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.what-a-type-argument-brings-past-a-wait-reaches-an-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
Each of `entry`, `widens` and `deep` calls a function value, which the check takes to wait on another party, and then the method of
its type parameter: through its bound, by the table of the interface that the value is widened to, and past a call nested too deep
for an instance of it to be made. The three calls that give them `Kind` are refused.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: main.maxon
export typealias Test = function(bool) returns bool

export function same(b bool) returns bool
	return b
end 'same'

export function pick() returns Test
	return same
end 'pick'

export function drive(item Probed) returns bool
	return item.probe()
end 'drive'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let test = pick()
	if not test(true) then return false
	return x.probe()
end 'entry'

export function widens(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let test = pick()
	if not test(true) then return false
	return drive(x)
end 'widens'

export function deep(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let test = pick()
	if not test(true) then return false
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'deep'

export function inner(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return innermost(Wrap.make(Wrap.make(x)))
end 'inner'

export function innermost(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let test = pick()
	if not test(true) then return false
	return x.probe()
end 'innermost'

function main() returns ExitCode
	if entry(Kind.only) or widens(Kind.only) or deep(Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.what-a-type-argument-brings-past-a-wait-reaches-an-entry.maxon:81:5: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.what-a-type-argument-brings-past-a-wait-reaches-an-entry.maxon:81:25: 'widens' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.what-a-type-argument-brings-past-a-wait-reaches-an-entry.maxon:81:46: 'deep' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.what-a-type-argument-brings-past-a-wait-reaches-an-entry-from-another-module -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above in two modules.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: lib/lib.maxon
export typealias Test = function(bool) returns bool

export function same(b bool) returns bool
	return b
end 'same'

export function pick() returns Test
	return same
end 'pick'

export function drive(item Probed) returns bool
	return item.probe()
end 'drive'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let test = pick()
	if not test(true) then return false
	return x.probe()
end 'entry'

export function widens(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let test = pick()
	if not test(true) then return false
	return drive(x)
end 'widens'

export function deep(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let test = pick()
	if not test(true) then return false
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'deep'

export function inner(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return innermost(Wrap.make(Wrap.make(x)))
end 'inner'

export function innermost(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let test = pick()
	if not test(true) then return false
	return x.probe()
end 'innermost'

// --- file: main.maxon
function main() returns ExitCode
	if lib.entry(Kind.only) or lib.widens(Kind.only) or lib.deep(Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.what-a-type-argument-brings-past-a-wait-reaches-an-entry-from-another-module.maxon:82:9: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.what-a-type-argument-brings-past-a-wait-reaches-an-entry-from-another-module.maxon:82:33: 'widens' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.what-a-type-argument-brings-past-a-wait-reaches-an-entry-from-another-module.maxon:82:58: 'deep' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.two-interfaces-that-require-one-name-are-each-followed-to-its-own-method -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`Kind` meets `Probed` by the library's `probe`, which reaches the entry and which the program cannot name, and `Asks` by the
program's own `probe`, which reaches none. A call through each bound, and a box of each interface, runs its own, so of two on one
type parameter neither stands for the other. The calls of `asks` and `boxesAsks` meet the program's method alone, and stand.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

// --- file: lib/lib.maxon
export interface Asks
	function probe() returns bool
end 'Asks'

extension Kind implements Asks
	export function probe() returns bool
		return true
	end 'probe'
end 'Kind'

export function asks(x T) uses T returns bool where T implements Asks
	return x.probe()
end 'asks'

export function probes(x T) uses T returns bool where T implements Probed
	return x.probe()
end 'probes'

export function both(x T) uses T returns bool where T implements Asks, T implements Probed
	return asks(x) and probes(x)
end 'both'

export function driveAsks(item Asks) returns bool
	return item.probe()
end 'driveAsks'

export function driveProbed(item Probed) returns bool
	return item.probe()
end 'driveProbed'

export function boxesAsks(consumes x T) uses T returns bool where T implements Droppable, T implements Asks
	return driveAsks(x)
end 'boxesAsks'

export function boxesBoth(consumes x T, consumes y T) uses T returns bool where T implements Droppable, T implements Asks, T implements Probed
	return driveAsks(x) and driveProbed(y)
end 'boxesBoth'

// --- file: main.maxon
function main() returns ExitCode
	if lib.asks(Kind.only) and lib.boxesAsks(Kind.only) then return 1
	if lib.both(Kind.only) or lib.boxesBoth(Kind.only, y: Kind.only) then return 2
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.two-interfaces-that-require-one-name-are-each-followed-to-its-own-method.maxon:57:9: 'both' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.two-interfaces-that-require-one-name-are-each-followed-to-its-own-method.maxon:57:32: 'boxesBoth' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-value-widened-two-calls-down-reaches-an-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`inner` widens the value of its type parameter to the interface, and `wraps` a value built of it, whose method an extension adds.
The calls of `entry` and `built`, which give them their own, are refused at `Kind`.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: main.maxon
export function drive(item Probed) returns bool
	return item.probe()
end 'drive'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function inner(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return drive(x)
end 'inner'

export function wraps(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return drive(Wrap.make(x))
end 'wraps'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return inner(x)
end 'entry'

export function built(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return wraps(x)
end 'built'

function main() returns ExitCode
	if entry(Kind.only) or built(Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-value-widened-two-calls-down-reaches-an-entry.maxon:59:5: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-value-widened-two-calls-down-reaches-an-entry.maxon:59:25: 'built' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-value-widened-two-modules-down-reaches-an-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above in three modules, of which `main` names `lib` alone.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: mid/mid.maxon
export function drive(item Probed) returns bool
	return item.probe()
end 'drive'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function inner(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return drive(x)
end 'inner'

export function wraps(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return drive(Wrap.make(x))
end 'wraps'

// --- file: lib/lib.maxon
export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return mid.inner(x)
end 'entry'

export function built(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return mid.wraps(x)
end 'built'

// --- file: main.maxon
function main() returns ExitCode
	if lib.entry(Kind.only) or lib.built(Kind.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-value-widened-two-modules-down-reaches-an-entry.maxon:61:9: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-value-widened-two-modules-down-reaches-an-entry.maxon:61:33: 'built' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.each-place-that-widens-a-value-reaches-an-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`entry` widens the value of its type parameter where it gives it to a function, `casts` by a cast, and `paired` by a cast of the tuple
that holds it. Their calls at `Kind` are refused, and so are the call and the cast that widen a `Kind` itself.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: main.maxon
export function drive(item Probed) returns bool
	return item.probe()
end 'drive'

function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return drive(x)
end 'entry'

function casts(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let item = x as Probed
	return item.probe()
end 'casts'

function paired(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let pair = (true, x)
	let wide = pair as (bool, Probed)
	return wide.1.probe()
end 'paired'

function main() returns ExitCode
	if entry(Kind.only) or drive(Kind.only) then return 1
	if casts(Kind.only) or paired(Kind.only) then return 2
	let item = Kind.only as Probed
	if item.probe() then return 3
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry.maxon:44:5: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry.maxon:44:36: a value widened to an interface lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry.maxon:45:5: 'casts' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry.maxon:45:25: 'paired' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry.maxon:46:18: a value widened to an interface lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.each-place-that-widens-a-value-reaches-an-entry-for-another-module -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above, where the function is of another module, whose signature is known only once that module is declared.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: lib/lib.maxon
export function drive(item Probed) returns bool
	return item.probe()
end 'drive'

// --- file: main.maxon
function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return lib.drive(x)
end 'entry'

function casts(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let item = x as Probed
	return item.probe()
end 'casts'

function paired(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	let pair = (true, x)
	let wide = pair as (bool, Probed)
	return wide.1.probe()
end 'paired'

function main() returns ExitCode
	if entry(Kind.only) or lib.drive(Kind.only) then return 1
	if casts(Kind.only) or paired(Kind.only) then return 2
	let item = Kind.only as Probed
	if item.probe() then return 3
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry-for-another-module.maxon:45:5: 'entry' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry-for-another-module.maxon:45:40: a value widened to an interface lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry-for-another-module.maxon:46:5: 'casts' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry-for-another-module.maxon:46:25: 'paired' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.each-place-that-widens-a-value-reaches-an-entry-for-another-module.maxon:47:18: a value widened to an interface lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-call-is-refused-for-what-its-type-argument-brings-alone -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`entry` gives `Kind` to `taps` itself, and that call is refused. The call of `entry` in `main` gives it `Calm`, which reaches no
refused entry, and is not.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: main.maxon
export function taps(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return x.probe()
end 'taps'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	if not x.probe() then return false
	return taps(Kind.only)
end 'entry'

function main() returns ExitCode
	if entry(Calm.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-call-is-refused-for-what-its-type-argument-brings-alone.maxon:30:9: 'taps' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-call-is-refused-for-what-its-type-argument-brings-alone-from-another-module -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above in two modules.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: lib/lib.maxon
export function taps(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	return x.probe()
end 'taps'

export function entry(consumes x T) uses T returns bool where T implements Droppable, T implements Probed
	if not x.probe() then return false
	return taps(Kind.only)
end 'entry'

// --- file: main.maxon
function main() returns ExitCode
	if lib.entry(Calm.only) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: lib/specs/stdlib-loading/stdlib-loading.a-call-is-refused-for-what-its-type-argument-brings-alone-from-another-module.maxon:30:9: 'taps' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-default-is-refused-for-what-a-type-argument-brings -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The default of `any` calls a method through the bound of the type parameter of `Asks`. The call that leaves it out at `Kind` is
refused, and the one at `Calm` is not.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: main.maxon
export type Each uses U where U implements Probed, U implements Droppable
	typealias Us = Array with U
	export var k as bool

	export static function run() returns bool
		let items = Us.create(0)
		for x in items 'each'
			return x.probe()
		end 'each'
		return false
	end 'run'
end 'Each'

export type Asks uses B where B implements Probed, B implements Droppable
	typealias E = Each with B
	export var k as bool

	export static function ask(all bool, any bool = E.run()) returns bool
		return any and all
	end 'ask'
end 'Asks'

typealias OfKind = Asks with Kind

typealias OfCalm = Asks with Calm

function main() returns ExitCode
	if OfCalm.ask(true) then return 2
	if OfKind.ask(true) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-default-is-refused-for-what-a-type-argument-brings.maxon:52:12: 'OfKind.ask' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-default-is-refused-for-what-a-type-argument-brings-from-another-module -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above in three modules.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: mid/mid.maxon
export type Each uses U where U implements Probed, U implements Droppable
	typealias Us = Array with U
	export var k as bool

	export static function run() returns bool
		let items = Us.create(0)
		for x in items 'each'
			return x.probe()
		end 'each'
		return false
	end 'run'
end 'Each'

// --- file: lib/lib.maxon
export type Asks uses B where B implements Probed, B implements Droppable
	typealias E = mid.Each with B
	export var k as bool

	export static function ask(all bool, any bool = E.run()) returns bool
		return any and all
	end 'ask'
end 'Asks'

// --- file: main.maxon
typealias OfKind = lib.Asks with Kind

typealias OfCalm = lib.Asks with Calm

function main() returns ExitCode
	if OfCalm.ask(true) then return 2
	if OfKind.ask(true) then return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-default-is-refused-for-what-a-type-argument-brings-from-another-module.maxon:54:12: 'OfKind.ask' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-function-value-or-a-default-that-reaches-an-entry-is-refused -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The library reaches the entry in the default of a parameter alone, in a function that it hands out as a value and in the values of two
constants. Each call and read of those is refused, and so is `live` where the program names it as a value, whether or not it is called.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public typealias Test = function() returns bool

public function live() returns bool
	return Process.id() > 0
end 'live'

public let liveTest = live

public type Hands
	public var k as bool

	static function reads() returns bool
		return Process.id() > 0
	end 'reads'

	public static function omits(b bool = Hands.reads()) returns bool
		return b
	end 'omits'

	public static function through(b bool = Hands.omits()) returns bool
		return b
	end 'through'

	public static function gives() returns Test
		return live
	end 'gives'

	public static let flag = function() gives Process.id() > 0
end 'Hands'

// --- file: main.maxon
type Keeps
	var test as Test

	static function make() returns Self
		return Self{test: live}
	end 'make'

	function isKept() returns bool
		return true
	end 'isKept'
end 'Keeps'

function main() returns ExitCode
	if Hands.omits() or Hands.through() then return 1
	let given = Hands.gives()
	if given() then return 2
	if Hands.flag() or liveTest() then return 3
	let test = live
	if test() then return 4
	if not Keeps.make().isKept() then return 5
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-function-value-or-a-default-that-reaches-an-entry-is-refused.maxon:38:21: 'live' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-function-value-or-a-default-that-reaches-an-entry-is-refused.maxon:47:11: 'Hands.omits' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-function-value-or-a-default-that-reaches-an-entry-is-refused.maxon:47:28: 'Hands.through' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-function-value-or-a-default-that-reaches-an-entry-is-refused.maxon:48:20: 'Hands.gives' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-function-value-or-a-default-that-reaches-an-entry-is-refused.maxon:50:5: 'Hands.flag' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-function-value-or-a-default-that-reaches-an-entry-is-refused.maxon:50:21: 'liveTest' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-function-value-or-a-default-that-reaches-an-entry-is-refused.maxon:51:13: 'live' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`pull` takes a `Source` that gives a `Probed`, so the table of `Gives` puts each `Kind` that it gives in one, whose method reaches a
refused entry, and that of a `Keeps` what its type argument is. `taps` runs the method of what a frozen value holds. Each is refused
at `Kind` alone.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: main.maxon
export interface Source uses Item
	function give() returns Item
end 'Source'

export type Gives implements Source with Kind
	export var k as bool

	export static function make() returns Self
		return Self{k: true}
	end 'make'

	export function give() returns Kind
		return Kind.only
	end 'give'
end 'Gives'

export type Keeps uses T implements Source with T where T implements Probed, T implements Copyable, T implements Droppable
	export var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function give() returns T
		return self.item.clone()
	end 'give'
end 'Keeps'

export typealias Probes = Source with Probed

export function pull(source Probes) returns bool
	return source.give().probe()
end 'pull'

export type Wrap uses T
	export var inner as T
	export var name as String

	export static function make(consumes inner T) returns Self
		return Self{inner: inner, name: "wrap"}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function taps(x T) uses T returns bool where T implements Droppable, T implements Probed
	return x.probe()
end 'taps'

export function keeps(consumes x T) uses T returns bool where T implements Droppable, T implements Copyable, T implements Probed
	return pull(Keeps.make(x))
end 'keeps'

function main() returns ExitCode
	if pull(Gives.make()) or keeps(Kind.only) then return 1
	if pull(Keeps.make(Calm.only)) and keeps(Calm.only) then return 2
	let frozen = freeze(Wrap.make(Kind.only))
	if taps(frozen) then return 3
	let calm = freeze(Wrap.make(Calm.only))
	if taps(calm) or taps(Wrap.make(Kind.only)) then return 4
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry.maxon:82:16: a value widened to an interface lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry.maxon:82:27: 'keeps' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry.maxon:85:5: 'taps' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry.maxon:87:19: 'taps' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry-from-another-module -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The program above in modules, where an extension of a third adds a method of the requirement's name to `Wrap`, which is not the one
that its conformance gives.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probed
	function probe() returns bool
end 'Probed'

public enum Kind implements Probed
	only

	public function probe() returns bool
		return Process.id() > 0
	end 'probe'
end 'Kind'

public enum Calm implements Probed
	only

	public function probe() returns bool
		return true
	end 'probe'
end 'Calm'

// --- file: lib/lib.maxon
export interface Source uses Item
	function give() returns Item
end 'Source'

export type Gives implements Source with Kind
	export var k as bool

	export static function make() returns Self
		return Self{k: true}
	end 'make'

	export function give() returns Kind
		return Kind.only
	end 'give'
end 'Gives'

export type Keeps uses T implements Source with T where T implements Probed, T implements Copyable, T implements Droppable
	export var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function give() returns T
		return self.item.clone()
	end 'give'
end 'Keeps'

export typealias Probes = Source with Probed

export function pull(source Probes) returns bool
	return source.give().probe()
end 'pull'

export type Wrap uses T
	export var inner as T
	export var name as String

	export static function make(consumes inner T) returns Self
		return Self{inner: inner, name: "wrap"}
	end 'make'
end 'Wrap'

extension Wrap implements Probed where T implements Probed
	export function probe() returns bool
		return self.inner.probe()
	end 'probe'
end 'Wrap'

export function taps(x T) uses T returns bool where T implements Droppable, T implements Probed
	return x.probe()
end 'taps'

export function keeps(consumes x T) uses T returns bool where T implements Droppable, T implements Copyable, T implements Probed
	return pull(Keeps.make(x))
end 'keeps'

// --- file: other/other.maxon
extension lib.Wrap
	export function probe() returns bool
		return false
	end 'probe'
end 'Wrap'

export function isOther() returns bool
	return true
end 'isOther'

// --- file: main.maxon
function main() returns ExitCode
	if not other.isOther() then return 5
	if lib.pull(lib.Gives.make()) or lib.keeps(Kind.only) then return 1
	if lib.pull(lib.Keeps.make(Calm.only)) and lib.keeps(Calm.only) then return 2
	let frozen = freeze(lib.Wrap.make(Kind.only))
	if lib.taps(frozen) then return 3
	let calm = freeze(lib.Wrap.make(Calm.only))
	if lib.taps(calm) or lib.taps(lib.Wrap.make(Kind.only)) then return 4
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry-from-another-module.maxon:95:24: a value widened to an interface lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry-from-another-module.maxon:95:39: 'keeps' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry-from-another-module.maxon:98:9: 'taps' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.the-method-that-a-conformance-gives-reaches-an-entry-from-another-module.maxon:100:27: 'taps' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-call-that-is-also-blamed-for-a-witness-credit-names-the-nearer-claim -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The call to `fetch` reaches an entry by its callee (`cheapSide`, which reaches `rt.os.processId` through the witness of
`Cheap`) and the value it returns is `Dear`, whose `probe` reaches another (`rt.os.threadCpuTicks`). The walk takes the
first entry in the order of the callee's source, so `fetch` is refused for `rt.os.processId`, which its body reaches before
it returns the value; the library caller `driveDear`, which calls `fetch`, and the program's call agree, and the call is
reported once.
```maxon
// --- stdlib-overlay: system/process/Process.maxon
public interface Probe
	function probe() returns bool
end 'Probe'

public enum Cheap implements Probe
	only

	public function probe() returns bool
		return __Builtins.currentProcessId() > 0
	end 'probe'
end 'Cheap'

public enum Dear implements Probe
	only

	public function probe() returns bool
		return Clock.threadCpuTicks() > 0
	end 'probe'
end 'Dear'

function use(item Probe) returns bool
	return item.probe()
end 'use'

function cheapSide() returns bool
	return use(Cheap.only)
end 'cheapSide'

public function fetch() returns Dear
	if cheapSide() 'cheap'
		return Dear.only
	end 'cheap'
	return Dear.only
end 'fetch'

public function driveDear() returns bool
	return fetch() == Dear.only
end 'driveDear'

// --- file: main.maxon
function main() returns ExitCode
	if fetch() == Dear.only and driveDear() 'both'
		return 4
	end 'both'
	return 5
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-call-that-is-also-blamed-for-a-witness-credit-names-the-nearer-claim.maxon:44:5: 'fetch' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-call-that-is-also-blamed-for-a-witness-credit-names-the-nearer-claim.maxon:44:30: 'driveDear' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.unreached-user-helper-is-still-refused -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The other side of the reachability asymmetry: `reader` is the program's own function, so the call to
`Clock.threadCpuTicks` inside it is the crossing, and the gate visits every function of the program's own
source whether or not a path from `main` reaches it. `main` never calls `reader`, yet the program is
refused.
```maxon
public function reader() returns ThreadCpuTicks
	return Clock.threadCpuTicks()
end 'reader'

function main() returns ExitCode
	return 4
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.unreached-user-helper-is-still-refused.maxon:3:15: 'Clock.threadCpuTicks' lowers to the runtime entry 'rt.os.threadCpuTicks', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.user-code-is-refused-on-wasm-even-where-unreached -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The other half, in an ordinary program: `launcher` is never called, yet the `spawn` and the message send it
writes lower straight to runtime entries wasm32-wasi does not have, and both are refused. The crossing gate
exempts an unreached STDLIB body; it does not exempt the program's own code, which `SemanticCheck` visits
whole, as it does to report a type error in a function nothing calls.
```maxon
service Plot has stopPolicy Drain
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function at(x Integer)
		self.n = self.n + x
	end 'at'
end 'Plot'

public function launcher()
	let h = spawn Plot.create()
	try h.at(1) otherwise return
end 'launcher'

function main() returns ExitCode
	return 4
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.user-code-is-refused-on-wasm-even-where-unreached.maxon:2:9: a service lowers to the runtime entry 'rt.service.new', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.user-code-is-refused-on-wasm-even-where-unreached.maxon:15:10: 'spawn' lowers to the runtime entry 'rt.service.new', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.user-code-is-refused-on-wasm-even-where-unreached.maxon:16:8: a message send lowers to the runtime entry 'rt.service.reserve', which has no wasm32-wasi implementation
```

<!-- test: stdlib-loading.a-name-used-as-a-value-is-refused-on-wasm-even-where-unreached -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A name used as a value counts as a call does: nothing reaches `hold` or reads `asks`, yet each names a function of the library
that lowers to a runtime entry wasm32-wasi does not have, and both are refused at the name.
```maxon
typealias Asks = function() returns bool

export let asks = underLoad

export function hold() returns Asks
	return underLoad
end 'hold'

function main() returns ExitCode
	print("a")
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/stdlib-loading/stdlib-loading.a-name-used-as-a-value-is-refused-on-wasm-even-where-unreached.maxon:4:19: 'underLoad' lowers to the runtime entry 'rt.service.underLoad', which has no wasm32-wasi implementation
error E3104: specs/stdlib-loading/stdlib-loading.a-name-used-as-a-value-is-refused-on-wasm-even-where-unreached.maxon:7:9: 'underLoad' lowers to the runtime entry 'rt.service.underLoad', which has no wasm32-wasi implementation
```

### A user's own declaration outranks a stdlib module's free function

A stdlib module's free functions are stdlib's; a user program's are the user's. Where the two spell
the same name the USER's declaration is what its own call sites reach, which is what namespaces make
true here.

⚠ **THE TWO CASES BELOW RUN THAT CLAIM**: `sleep` is a stdlib module's free function, a user `function
sleep` compiles clean — not an `E3006` duplicate — and the user's body is what runs.

<!-- test: stdlib-loading.a-user-free-function-outranks-the-stdlib-modules -->
```maxon
typealias Ms = int(0 to 1000000)

function sleep(milliseconds Ms)
	print("mine {milliseconds}\n")
end 'sleep'

function main() returns ExitCode
	sleep(41)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
mine 41
```

⚠⚠ **THE CASE ABOVE IS A POSITIVE CONTROL AND ONE ON ITS OWN IS WORTH NOTHING.** Its user `sleep`
returns nothing and so does `stdlib/Sleep.maxon`'s, so it cannot tell "the call reached the user's
declaration" from "the call read whichever declaration folded last". The case below is the NEGATIVE
control: a user `sleep` that RETURNS a value against the stdlib module's VOID one. Selection picking
the user's while the RETURN TYPE comes from a bare key the stdlib's fold overwrote refuses a legal
program with `E2004: Function 'sleep' does not return a value` — contradicting a signature two lines
above it. The rule is the PAIR; see `namespaces.md`'s `root-declaration-owns-the-bare-key` cases for
the same property with no stdlib in it at all.

<!-- test: stdlib-loading.a-value-returning-user-free-function-outranks-a-void-stdlib-one -->
```maxon
typealias Ms = int(0 to 1000)

function sleep(milliseconds Ms) returns Ms
	return try milliseconds + 7 otherwise panic("out of range")
end 'sleep'

function main() returns ExitCode
	let r = sleep(1)
	print("r={r}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
r=8
```

The two UAX #29 classifiers are declared by `stdlib/helpers/string/grapheme.maxon` rather than
recognized as BARE-NAME BUILTINS in `parseCallNamed`, which is what makes the declaration the call
site reaches the one the program contains: a bare builtin is matched before any registry is consulted,
so a user's own `graphemeBreakProperty` would compile and be silently unreachable.

<!-- test: stdlib-loading.a-user-grapheme-classifier-is-the-one-that-runs -->
```maxon
typealias Cp = int(0 to 1114111)

function graphemeBreakProperty(cp Cp) returns Cp
	return try cp + 99 otherwise panic("out of range")
end 'graphemeBreakProperty'

function isExtendedPictographic(cp Cp) returns bool
	return cp == 65
end 'isExtendedPictographic'

function main() returns ExitCode
	let p = graphemeBreakProperty(65)
	let e = isExtendedPictographic(65)
	print("p={p} e={e}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
p=164 e=true
```

### What the five byte-walking modules deliver

`helpers/string/utf8.maxon`, `helpers/string/hash.maxon` and `helpers/string/grapheme.maxon` are one
job in three files — every one of them walks a String's bytes through `String.byteAt`, the
throwing primitive, and `grapheme.maxon` calls the other two. `Unicode.maxon` and
`Build.maxon` need nothing new at all.

A module's real content is its CALL SITES and not its own parse: `maxon build <module>` answering
`E3001: No 'main' function found` says the module is loadable, never that a program can use it.

<!-- test: stdlib-loading.utf8-helpers-from-stdlib -->
```maxon
function main() returns ExitCode
	let s = "héllo"
	print("{utf8ByteLengthAt(s, pos: 0)}\n")
	print("{utf8ByteLengthAt(s, pos: 1)}\n")
	print("{utf8DecodeAt(s, pos: 0)}\n")
	print("{utf8DecodeAt(s, pos: 1)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
2
104
233
```

<!-- test: stdlib-loading.unicode-is-whitespace-from-stdlib -->
```maxon
function main() returns ExitCode
	if Unicode.isWhitespace(32) 'space'
		print("space\n")
	end 'space'
	if Unicode.isWhitespace(12288) 'ideographic'
		print("ideographic\n")
	end 'ideographic'
	if Unicode.isWhitespace(65) 'letter'
		print("letter\n")
	end 'letter'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
space
ideographic
```

<!-- test: stdlib-loading.build-config-from-stdlib -->
`Build.build(source, output:)` emits the JSON a `.maxproj` target hands the compiler. It is the one new entry that
is neither a byte walk nor a classifier — a `type` with fields, a `static`, and an `Array with
String` — so what it pins is that a stdlib module of ordinary shape reaches user code intact.

⚠ It comes out on stdout HERE because `MAXON_BUILD_DESCRIPTION` is unset: a program running outside
`maxon build` has no description file to write to, and printing is what lets one be inspected.
```maxon
function main() returns ExitCode
	Build.build("src", output: ".maxon/demo")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
{
  "output": ".maxon/demo",
  "sources": ["src"],
  "debug_info": true,
  "version": "",
  "defines": []
}
```

<!-- test: stdlib-loading.build-config-escapes-strings -->
⛔ **EVERY STRING THE CONFIG PRINTS IS JSON-ESCAPED.** A `"` in an output path would otherwise close the
JSON string early, and a Windows path's `\` would start an escape the compiler's JSON reader rejects or
misreads — so the output comes out as `.maxon/a\"b` and the source as `src\\app`, and the document stays
the same shape `build-config-from-stdlib` pins.
```maxon
function main() returns ExitCode
	Build.build("src\\app", output: ".maxon/a\"b")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
{
  "output": ".maxon/a\"b",
  "sources": ["src\\app"],
  "debug_info": true,
  "version": "",
  "defines": []
}
```

<!-- test: stdlib-loading.build-config-asks-for-a-rebuild-with-its-output -->
```maxon
function main() returns ExitCode
	Build.build(".", rebuildWithOutput: true)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
{
  "output": "",
  "sources": ["."],
  "debug_info": true,
  "version": "",
  "defines": [],
  "rebuild_with_output": true
}
```

<!-- test: stdlib-loading.build-config-lists-foreign-libraries -->
The compiler reads each key of an entry and of its hints under the spelling written here, and reads a key it does
not know as nothing stated (`maxon-bin/projectfile`). An entry with no `target:` states none, a hint with no
`endsWith:` states none, and an empty `success` says nothing of the status.
```maxon
function main() returns ExitCode
	let open = ForeignHint.create("sqlite3_open", outputs: ["ppDb"], success: [0], endsWith: "sqlite3_close")
	let status = ForeignHint.create("sqlite3_status", outputs: ["pCurrent", "3"])
	let exec = ForeignHint.create("sqlite3_exec", outputs: ["5"], success: [0, 101, -9223372036854775808])
	let sqlite = ForeignLibrary.create("Sqlite", header: "vendor/sqlite3.h", library: "vendor/sqlite3.dll", output: "src/db.maxon", only: ["sqlite3_open"], includes: ["vendor/include"], macros: ["N=2"], target: "x64-windows", hints: [open, status, exec])
	let zlib = ForeignLibrary.create("Zlib", header: "vendor/zlib.h", library: "vendor/zlib.dll", output: "src/zlib.maxon")
	Build.build("src", foreignLibraries: [sqlite, zlib])
	return 0
end 'main'
```
```exitcode
0
```
```stdout
{
  "output": "",
  "sources": ["src"],
  "debug_info": true,
  "version": "",
  "defines": [],
  "foreign_libraries": [{"name": "Sqlite", "header": "vendor/sqlite3.h", "library": "vendor/sqlite3.dll", "output": "src/db.maxon", "only": ["sqlite3_open"], "includes": ["vendor/include"], "macros": ["N=2"], "target": "x64-windows", "hints": [{"name": "sqlite3_open", "outputs": ["ppDb"], "success": [0], "ends_with": "sqlite3_close"}, {"name": "sqlite3_status", "outputs": ["pCurrent", "3"], "success": []}, {"name": "sqlite3_exec", "outputs": ["5"], "success": [0, 101, -9223372036854775808]}]}, {"name": "Zlib", "header": "vendor/zlib.h", "library": "vendor/zlib.dll", "output": "src/zlib.maxon", "only": [], "includes": [], "macros": [], "hints": []}]
}
```

<!-- test: stdlib-loading.ascii-classifiers-from-stdlib -->
`stdlib/Ascii.maxon`'s six classifiers. Its bodies are `match` arms over **`Character` RANGE
patterns** (`'0' to '9'`, `'a' to 'z' or 'A' to 'Z'`), so what this pins is not only that the module
reaches user code, but that `Character` range patterns hold when the `match` is compiled from a STDLIB
source rather than from a spec.

⚠ The last three conditions are the ones worth having, and they are NEGATIVE: `isDigit('x')` and
`isUpper('k')` pin that the range arms have a lower bound as well as an upper one, and
`isAlpha('é')` pins the module's own `c.byteLength() != 1` guard — a two-byte scrutinee must fall out
before the `'a' to 'z'` comparison ever runs. A case with positives alone would pass against a
classifier that answered `true` for everything.
```maxon
function main() returns ExitCode
	if Ascii.isDigit('7') 'digit'
		print("digit\n")
	end 'digit'
	if Ascii.isAlpha('q') 'alpha'
		print("alpha\n")
	end 'alpha'
	if Ascii.isAlphanumeric('Z') 'alnum'
		print("alnum\n")
	end 'alnum'
	if Ascii.isWhitespace('\t') 'tab'
		print("tab\n")
	end 'tab'
	if Ascii.isUpper('K') 'upper'
		print("upper\n")
	end 'upper'
	if Ascii.isLower('k') 'lower'
		print("lower\n")
	end 'lower'
	if Ascii.isDigit('x') 'notDigit'
		print("UNREACHED-notDigit\n")
	end 'notDigit'
	if Ascii.isUpper('k') 'notUpper'
		print("UNREACHED-notUpper\n")
	end 'notUpper'
	if Ascii.isAlpha('é') 'notAscii'
		print("UNREACHED-notAscii\n")
	end 'notAscii'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
digit
alpha
alnum
tab
upper
lower
```

### The corpus segmenter and the synthesized one, side by side

⭐ **TWO IMPLEMENTATIONS OF ONE TABLE EXIST, AND THIS IS THE ONLY PLACE THEY ANSWER THE SAME
QUESTION.** `byteIndexToGraphemeIndex(s, byteIdx: s.byteLength() as BytePos)` is `stdlib/text/unicode/grapheme.maxon`'s own UAX #29 walk, written
in Maxon over `String.byteAt`; `s.count()` is the segmenter the compiler SYNTHESIZES
(`GraphemeRuntime`), which reads no stdlib at all. Nothing else in the tree makes them disagree
observably — `grapheme-clusters.md`'s 21 cases exercise one side or the other, never both on one
input.

⚠ A failure here is a REAL disagreement between the corpus and the compiler's table, never an
expectation to adjust.

<!-- test: stdlib-loading.hash-string-from-stdlib -->
<!-- tier: stdlib/core -->
`hashString` is the body of `String.hash` — the byte walk `Map with (String, V)` calls on every insert —
so the stdlib function called by name answers what the method answers on the same text.
```maxon
function main() returns ExitCode
	print("{hashString("a") == "a".hash()}\n")
	print("{hashString("") == "".hash()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
true
```

<!-- test: stdlib-loading.the-corpus-segmenter-agrees-with-the-synthesized-one -->
<!-- tier: stdlib/text/unicode -->
```maxon
function report(s String)
	print("{byteIndexToGraphemeIndex(s, byteIdx: s.byteLength() as BytePos)} {s.count()}\n")
end 'report'

function main() returns ExitCode
	report("abc")
	report("")
	report("héllo")
	report("\r\n")
	report("👨‍💻")
	report("Hi🎉中")
	report("🇺🇸")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3
0 0
5 5
1 1
1 1
4 4
1 1
```

⚠⚠ **`hasSingleByteGraphemes()` IS ANSWERED A CONSTANT `false`, AND TWO CORPUS FUNCTIONS READ IT —
THE CASE ABOVE DRIVES ONE OF THEM.** The compiler's String record carries `isAscii@40`, the
WEAKER fact, so serving it would count `"\r\n"` as two clusters; `false` declines the shortcut and hands
every input to the walk, which is the definition. That is only sound if it is sound at EVERY reading
site: `byteIndexToGraphemeIndex` and `graphemeOffsetToBytePos` each carry their own shortcut, with their
own boundary arithmetic (`byteIdx >= len`, `count > 0`, `startBytePos < len`) that the walk has to
reproduce.

The case below is both, on both sides of the divide: an ASCII string and a CR+LF one. A
failure here means the walk and the shortcut have come apart, which is what the constant `false`
exists to make impossible.

<!-- test: stdlib-loading.declining-the-single-byte-shortcut-agrees-with-taking-it -->
<!-- tier: stdlib/text/unicode -->
```maxon
function main() returns ExitCode
	let a = "abcdef"
	print("{byteIndexToGraphemeIndex(a, byteIdx: 3)} {graphemeOffsetToBytePos(a, startBytePos: 2, count: 2)} {findGraphemeStart(a, beforePos: 4)}\n")
	let c = "a\r\nb"
	print("{byteIndexToGraphemeIndex(c, byteIdx: 3)} {graphemeOffsetToBytePos(c, startBytePos: 0, count: 2)}\n")
	print("{byteIndexToGraphemeIndex(a, byteIdx: 99)} {graphemeOffsetToBytePos(a, startBytePos: 1, count: 99)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 4 3
2 3
6 6
```

### `print` and `printError` — a bare-name retirement

`stdlib/Print.maxon` and `stdlib/PrintError.maxon` reach user code because `print` is not a
compiler-recognized BARE NAME: one matched in `parseCallNamed` before any registry is consulted would
make the module unusable by this file's own rule, since a call to the name could never reach a
declaration of it. That harm is not a refusal: with the bare name live, `print("hi\n")` compiles clean
and never reaches `Print.maxon`, so loading the pair would deliver nothing.

The first case below is the differing-declarations control this file demands: a user's own `print` that
does something the stdlib module's cannot be mistaken for — writing to the OTHER stream. A bare builtin
would hide this declaration from the call site and send the text to stdout.

<!-- test: stdlib-loading.a-user-print-outranks-the-stdlib-module -->
```maxon
function print(value String)
	printError("mine: {value}")
end 'print'

function main() returns ExitCode
	print("x\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
```
```stderr
mine: x
```

The ARITY refusal comes from the ordinary check, which reads `stdlib/Print.maxon`'s signature and says
so in the voice every other call gets.

<!-- test: stdlib-loading.error.print-arity-comes-from-the-stdlib-declaration -->
```maxon
function main() returns ExitCode
	print()
	return 0
end 'main'
```
```maxoncstderr
error E3036: specs/stdlib-loading/stdlib-loading.error.print-arity-comes-from-the-stdlib-declaration.maxon:3:2: 'print' expects 1 argument(s) but 0 were provided
```

The VOID-RESULT refusal (`void-call-result.md` covers `noop`/`push`/`insert`/`append`/`reserve` and
never `print`).

<!-- test: stdlib-loading.error.print-void-result-comes-from-the-stdlib-declaration -->
```maxon
function main() returns ExitCode
	let x = print("a")
	return x
end 'main'
```
```maxoncstderr
error E2004: specs/stdlib-loading/stdlib-loading.error.print-void-result-comes-from-the-stdlib-declaration.maxon:3:10: Function 'print' does not return a value
```

And the two streams are INDEPENDENT, asserted separately in one program — a spec that only checked
that the text appeared somewhere would pass just as happily if `printError` were an alias for
`print`. (`print-error-function.md` is that feature's own file; this case is here because the two
modules are ONE facility and this is its end-to-end proof.)

<!-- test: stdlib-loading.both-print-modules-from-stdlib -->
```maxon
function main() returns ExitCode
	print("out {1 + 1}\n")
	printError("err {2 + 2}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
out 2
```
```stderr
err 4
```

## `stdlib/Range.maxon` — and the two things that make it real

`RangeIterator implements BidirectionalIterator with RangeBound`, where
`BidirectionalIterator uses Element extends Iterator with Element`, has its inherited `current()` checked under the `RangeBound`
binding, so the module agrees with its own `returns RangeBound` and probes `E3001` and nothing else.

⚠ **A GREEN `E3001` IS EVIDENCE ONLY FOR THE DECLARATIONS THE COMPILER ACTUALLY ANALYZED**, so the
module is checked the two ways this file's siblings demand rather than on the probe alone:

- **The injection control FIRES.** `let bogus = NoSuchType.definitelyUndefined(1)` placed in
  `RangeIterator.current()`'s body answers `E3001` **+ `E3004`** — the control the six `helpers/sort/*`
  files fail, so this module's readiness is not the vacuous kind.
- **The module is BYTE-NEUTRAL**: `function main() returns ExitCode / return 7` compiles to the same
  code bytes with the module loaded as without it.

⭐ **AND THE MODULE IS REACHED THROUGH THE PROTOCOL, NOT MERELY LOADED.** `Range implements Iterable with
(RangeBound, RangeIterator)`, so the case below drives `createIterator()` -> `current()` -> `advance()`
across the witness edge — the inherited requirement's binding doing work in a real program rather than
in a reduction.

<!-- test: stdlib-loading.range-iterates-through-its-iterable-conformance -->
```maxon
function main() returns ExitCode
	let r = Range.create(3, finish: 7)
	var total = 0 as RangeBound
	for v in r 'loop'
		total = try total + v otherwise panic("out of range")
	end 'loop'
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
25
```

⭐ **WHAT LOADING `Range.maxon` BUYS BEYOND THE NAME: `to` IN EXPRESSION POSITION.** `Range.maxon`'s own
header describes it as producing *"first-class iterable values produced by `start to end` … used in
expression position"*, and the module is what makes that spelling mean something — the parser constructs the
declaration this file loads. In a `for … in` header the keyword stays the direct while-loop desugaring it
always was, which is why this case binds the range instead. Pinned here because it is the surface the
module's own documentation advertises, and a load that did not deliver it would be a load of a name alone.

<!-- test: stdlib-loading.range-is-constructible-from-to-in-expression-position -->
```maxon
function main() returns ExitCode
	let r = 3 to 7
	var sum = 0 as RangeBound
	for x in r 'walk'
		sum = try sum + x otherwise panic("out of range")
	end 'walk'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
25
```

## `stdlib/Json.maxon` — and the control that proves it is not inert

At 1,080 lines it is the largest pure-corpus module `stdlib/` carries and a whole SUBSYSTEM rather than
a handful of leaf functions: a recursive-descent parser (`JsonParser`), an arena of nodes (`JsonDoc` over
`JsonNodeArray`), and 22 free emitter functions. It probes `E3001` and nothing else.

⚠ **A GREEN `E3001` IS EVIDENCE ONLY FOR THE DECLARATIONS THE COMPILER ACTUALLY ANALYZED**, and for a
module whose name the compiler might SYNTHESIZE it is not evidence at all — a synthesized twin out-votes
the declaration and leaves the module inert. Both are checked rather than assumed:

- **The injection control FIRES.** `let bogus = NoSuchType.definitelyUndefined(1)` placed in
  `findKeyInNode`'s body answers `E3001` **+ `E3004`**, the control the six `helpers/sort/*` files fail.
- **There is no synthesized twin to out-vote the declaration.** `Json` is on neither
  `TypeResolution.isCompilerOwnedTypeName` nor `builtinTypeNameTag`, it is not one of the seven
  `*BuiltinBaseName` roots (`Set`, `Map`, `List`, `FixedArray` and the three `__Managed*`), and the whole
  compiler mentions the name only in prose. So the stdlib declaration is the only one there is.

⛔ **`Json.maxon` IS BYTE-NEUTRAL ONLY BECAUSE OF `registerProgramLiteralBlobs`' UNREACHABLE-STDLIB
GATE.** A STRING field default mints a nullary helper, and `LowerMaxonToStd.registerProgramLiteralBlobs`
walks it — a pre-elimination door onto `GlobalDataTable.nextStringId` of its own. The two `.rdata`
cases, `a-stdlib-modules-literals-are-byte-neutral` above and
`ir-specs/stdlib-loading.md`'s `a-stdlib-modules-literals-cannot-reach-the-rdata-image`, are written
against that gate.

⚠ **A DISPLACED LABEL SHOWS IN THE EMITTED CODE, NOT AS A FAILING CASE.** `a-stdlib-modules-literals-are-byte-neutral`
shifts by a label and still PASSES — it pins no emitted code. The case that turns this
invariant red is `ir-specs/stdlib-loading.md`'s `a-stdlib-modules-literals-cannot-reach-the-rdata-image`.

⭐ **AND THE TWO CASES BELOW ARE THE DIFFERING-DECLARATIONS CONTROL IN SPEC FORM.** Neither can pass
against an inert entry and neither can pass by merely NAMING the type: each drives the module's own
logic end to end and checks a value only that logic can produce.

<!-- test: stdlib-loading.json-parse-and-read-from-stdlib -->
`Json.parse` over a document holding a number, a string, a bool and an array, then five accessors
reading back out. What it exercises is the parse machinery: `JsonParser`'s whitespace skipping, its object and
array recursion, its string and number scanners, `findKeyInNode`'s linear key walk, and `JsonDoc`'s
arena indirection — `second` is read through `doc.get(id).numberValue`, so the node id the array
returned has to name the right arena slot. The last read is NEGATIVE and is the one worth having:
`getInt` for a key the document does not carry must reach the `otherwise` arm, so a `findKeyInNode`
that answered with any id at all would fail here rather than pass quietly.
```maxon
function main() returns ExitCode
	let doc = try Json.parse("\{\"count\": 7, \"name\": \"maxon\", \"ok\": true, \"tags\": [10, 20, 30]\}") otherwise 'parseErr'
		panic("Json.parse rejected a valid document")
	end 'parseErr'
	let count = try doc.getInt(doc.root, key: "count") otherwise 'countErr'
		panic("count missing")
	end 'countErr'
	let name = try doc.getString(doc.root, key: "name") otherwise 'nameErr'
		panic("name missing")
	end 'nameErr'
	let ok = try doc.getBool(doc.root, key: "ok") otherwise 'okErr'
		panic("ok missing")
	end 'okErr'
	let tags = try doc.getChild(doc.root, key: "tags") otherwise 'tagsErr'
		panic("tags missing")
	end 'tagsErr'
	let n = try doc.arrayLength(tags) otherwise 'lenErr'
		panic("tags is not an array")
	end 'lenErr'
	let secondId = try doc.arrayAt(tags, index: 1) otherwise 'atErr'
		panic("tags[1] missing")
	end 'atErr'
	let second = try trunc(doc.get(secondId).numberValue) otherwise panic("out of range")
	print("{name} count={count} tags={n} second={second} ok={ok}\n")
	let absent = try doc.getInt(doc.root, key: "missing") otherwise 'absent'
		print("absent key refused\n")
		return try (count + (n as JsonInt) + second as JsonInt) as ExitCode otherwise panic("out of range")
	end 'absent'
	print("UNREACHED {absent}\n")
	return 0
end 'main'
```
```exitcode
30
```
```stdout
maxon count=7 tags=3 second=20 ok=true
absent key refused
```

<!-- test: stdlib-loading.json-has-child-answers-for-an-object-member-only -->
`hasChild` asks whether an object holds a key without reading its value: true for a member that is there, false for a
missing key, and false for a node that is not an object at all, where `getChild` would throw.
```maxon
function main() returns ExitCode
	let doc = try Json.parse("\{\"name\": \"maxon\", \"tags\": [1]\}") otherwise 'parseErr'
		panic("Json.parse rejected a valid document")
	end 'parseErr'
	let tags = try doc.getChild(doc.root, key: "tags") otherwise 'tagsErr'
		panic("tags missing")
	end 'tagsErr'
	let named = doc.hasChild(doc.root, key: "name")
	let missing = doc.hasChild(doc.root, key: "missing")
	let inArray = doc.hasChild(tags, key: "name")
	print("{named} {missing} {inArray}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true false false
```

<!-- test: stdlib-loading.json-stringify-round-trips-through-stdlib -->
The other half of the module, which the parse case cannot reach: the 22 free emitter functions, driven
by building an arena BY HAND through `JsonNode`'s exported constructors and serializing it. The emitted
text is checked literally, so it pins `writeJsonString`'s escaping of an embedded quote, `writeNumber`'s
integral shortcut (`2.5` keeps its fraction, `1.0` prints as `1`), `writeBool` and `nullBytes` — and
then the same text is fed back through `Json.parse`, so a serializer that emitted something almost-JSON
would fail on the round trip rather than only on the string compare.
```maxon
function main() returns ExitCode
	var doc = JsonDoc.create()
	var keys = StringArray.create(0)
	var children = JsonNodeIdArray.create(0)
	keys.push("name")
	children.push(doc.add(JsonNode.stringNode("a\"b")))
	keys.push("size")
	children.push(doc.add(JsonNode.numberNode(2.5)))
	keys.push("done")
	children.push(doc.add(JsonNode.boolNode(false)))
	var items = JsonNodeIdArray.create(0)
	items.push(doc.add(JsonNode.numberNode(1.0)))
	items.push(doc.add(JsonNode.nullNode()))
	keys.push("items")
	children.push(doc.add(JsonNode.arrayNode(items)))
	let rootId = doc.add(JsonNode.objectNode(keys, children: children))
	doc.root = rootId
	let text = try Json.stringify(doc) otherwise panic("JSON holds the document")
	print("{text}\n")
	let round = try Json.parse(text) otherwise 'reparse'
		panic("stringify emitted something parse rejects")
	end 'reparse'
	let size = try round.getInt(round.root, key: "size") otherwise 'sizeErr'
		panic("size missing after round trip")
	end 'sizeErr'
	let name = try round.getString(round.root, key: "name") otherwise 'nameErr'
		panic("name missing after round trip")
	end 'nameErr'
	print("{name} {size}\n")
	return try (size + 40) as ExitCode otherwise panic("size out of range")
end 'main'
```
```exitcode
42
```
```stdout
{"name":"a\"b","size":2.5,"done":false,"items":[1,null]}
a"b 2
```

<!-- test: stdlib-loading.json-negative-zero-round-trips -->
`-0` is a legal JSON number (`[ minus ] int`) and a distinct double from `0`, so it must survive a
round trip in BOTH directions. The parse half is `numberFromBytes`'s `result = -result`, which
must not compile as `0.0 - result` (that answers `+0.0`); the serialize half is `writeNumber`'s
integral shortcut, which cannot see the sign through `==` and has to ask `Math.hasNegativeSignBit`.
`0` and `-0.5` ride along as the controls on either side of the shortcut.
```maxon
function main() returns ExitCode
	let negativeZero = try Json.parse("-0") otherwise 'parseNegativeZero'
		panic("Json.parse rejected -0")
	end 'parseNegativeZero'
	if not Math.hasNegativeSignBit(negativeZero.get(negativeZero.root).numberValue as FullRangeFloat) 'signLost'
		return 1
	end 'signLost'
	print("{try Json.stringify(negativeZero) otherwise "refused"}\n")
	let positiveZero = try Json.parse("0") otherwise 'parsePositiveZero'
		panic("Json.parse rejected 0")
	end 'parsePositiveZero'
	print("{try Json.stringify(positiveZero) otherwise "refused"}\n")
	let negativeHalf = try Json.parse("-0.5") otherwise 'parseNegativeHalf'
		panic("Json.parse rejected -0.5")
	end 'parseNegativeHalf'
	print("{try Json.stringify(negativeHalf) otherwise "refused"}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-0
0
-0.5
```

### A program staged in the library tier is told where its names are seen from

A program staged in the library tier (`<!-- tier: -->`) is compiled as a file of the library, so it sees what the library's
modules see of one another and, staged in a module of the library, that module's unmarked declarations. It does not see another
module's unmarked ones, and the refusal says which program: the one staged where the case says, not the project root.

<!-- test: stdlib-loading.a-program-staged-in-a-sibling-module-is-refused-an-unmarked-name-and-told-where-it-stands -->
<!-- tier: stdlib/collections/range -->
```maxon
// --- stdlib-overlay: collections/array/smallSort.maxon
function stagedProbeLeaf() returns ExitCode
	return 7
end 'stagedProbeLeaf'
// --- file: main.maxon
function main() returns ExitCode
	return stagedProbeLeaf()
end 'main'
```
```maxoncstderr
error E3008: specs/stdlib-loading/stdlib-loading.a-program-staged-in-a-sibling-module-is-refused-an-unmarked-name-and-told-where-it-stands.maxon:8:9: 'stagedProbeLeaf' is not exported from module stdlib.collections.array: mark it 'export' to use it from the program staged in module stdlib.collections.range
```

<!-- test: stdlib-loading.a-program-staged-at-the-library-root-is-refused-an-unmarked-name-and-told-where-it-stands -->
<!-- tier: stdlib -->
```maxon
// --- stdlib-overlay: collections/array/smallSort.maxon
function stagedProbeLeaf() returns ExitCode
	return 7
end 'stagedProbeLeaf'
// --- file: main.maxon
function main() returns ExitCode
	return stagedProbeLeaf()
end 'main'
```
```maxoncstderr
error E3008: specs/stdlib-loading/stdlib-loading.a-program-staged-at-the-library-root-is-refused-an-unmarked-name-and-told-where-it-stands.maxon:8:9: 'stagedProbeLeaf' is not exported from module stdlib.collections.array: mark it 'export' to use it from the program staged at the library's root
```
