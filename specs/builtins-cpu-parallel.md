---
feature: builtins-cpu-parallel
status: stable
keywords: [builtins, __Builtins, cpuCount, schedMaxActiveWorkers, intrinsics, scheduler, green-threads]
category: system
---

# `__Builtins.cpuCount()` and `__Builtins.schedMaxActiveWorkers()`

## Documentation

`__Builtins` is the compiler's builtin TYPE, whose static methods are INTRINSICS rather than functions any file
declares. This spec pins two QUERIES:

| Intrinsic | Meaning |
|---|---|
| `__Builtins.cpuCount()` | how many logical CPUs the OS reports for this MACHINE, as an `int`, never below 1 |
| `__Builtins.schedMaxActiveWorkers()` | the high-water mark of concurrently-active green-thread worker Ms this PROCESS has had, as an `int`, never below 1 |

Both take no arguments. Their one caller in the repository is `tools/scripts/multicore-stress/alloc-torture.maxon`,
the multi-core validation harness, which prints both so its driver can sweep the core-count clamp (`cpucount=`) and
see that more than one core actually ran the work (`workers=`).

They read as a pair and they are NOT the same kind of question:

- `cpuCount` asks the MACHINE how parallel a run COULD be. It is an OS call.
- `schedMaxActiveWorkers` asks this compiler's own SCHEDULER how parallel a run WAS. It is a property of the
  emitted runtime and reaches no OS.

### `schedMaxActiveWorkers` for an `async` program is 1 UNTIL ITS GREEN THREAD REACHES THE SCHEDULER

⚖ **An `async` call creates a COROUTINE of the calling green thread**, which is never put on a run queue, so a
coroutine never gives a worker M anything to take. A second machine comes from the system monitor, or from the
program's own green thread asking to be put behind everyone:

- **Preemption.** The monitor preempts a green thread that has held its processor for 10 ms and puts it on the
  global queue behind every other runnable green thread (`sched-preempt.md`). It may resume on another OS thread.
- **A retake.** A kernel call long enough for the monitor to retake its processor hands that processor to a new M
  when no processor is idle and no M is looking for work (Go's `handoffp`, `sched-syscall-handoff.md`).
- **An overdue timer.** The monitor starts a machine on an idle processor for a timer no running machine will fire
  in time.
- **A `Scheduler.yield()` with no sibling coroutine to run** puts the green thread on the global queue the way a
  preemption does (`scheduler-yield.md`).

Each of these counts in `Scheduler.counters()`. ⇒ **An `async`-only program that never yields alone and never
parks on a timer or a child reads 1 exactly when the monitor's counters read 0**, and that conditional, not a bare
`workers == 1` a descheduled run can break, is what the case below asserts.

⛔ **IT IS NOT 1 IN EVERY PROGRAM.** A program that spawns services publishes real green threads to a processor's
ring, wakes worker Ms and reads this intrinsic above 1. The cases below are programs that start no service and
their subject is that half.

⚠ **THE SYSTEM MONITOR IS NOT A WORKER M.** It reads per-machine state and hands a stuck processor on; it never
RUNS a green thread and it never adopts a processor.

### What the compiler answers for `alloc-torture.maxon`

`tools/scripts/multicore-stress/alloc-torture.maxon` is the one program in the repository that calls both
intrinsics. It prints `aggregate=205500`, `workers=1` and the host's `cpucount=`, and exits 42. The `aggregate=`
row is the harness's own determinism signal.

⛔ **`workers=1` IS NOT A CONSEQUENCE OF THE PROCESSOR COUNT.** The compiler defaults to the machine's count, so
this program builds one processor per logical CPU. **The `workers=` row is 1 anyway**, because this program's work
is `async` and an `async` frame is a coroutine of its caller, and because its run is too short for the monitor to
preempt its green thread.

### `cpuCount` returns the count of ACTIVE logical processors, ALL groups

On Windows the compiler reads `GetActiveProcessorCount(ALL_PROCESSOR_GROUPS)` rather than
`GetSystemInfo().dwNumberOfProcessors`. The two agree on every machine with a single processor group (at most 64
logical processors); `dwNumberOfProcessors` reports the CALLING THREAD's group, so on a 128-processor host it
answers 64 while the count of the machine is 128. The clamp to at least 1 turns a failed read (0 on Windows, -1
from `sysconf`) into 1.

### The count is MACHINE-specific, so the cases assert PROPERTIES

There is no literal to compare against, so the cases assert what cannot vary:

- it is at least 1, which is the clamp's own contract;
- it is at most 4096, the ceiling Windows can report at all (64 processor groups of 64), so a captured wrong
  register, a sign-extension or a stale high half shows up as an out-of-range number;
- it is STABLE across calls in one process;
- and it AGREES WITH THE ENVIRONMENT a child process was started with.

⚠ **THE LAST ONE IS THE ONLY DISCRIMINATOR AGAINST A CONSTANT, AND IT IS WHY IT SPAWNS A CHILD.** Bounds and
stability are all satisfied by a lowering that returns a fixed `1` and never calls the OS at all. Windows populates
`NUMBER_OF_PROCESSORS` in a new process's environment block from the same fact the API reports, which is a second
reading through a mechanism that shares no code with the intrinsic. It is asserted as a DISCRIMINATION (*the child
says "1" ⟺ we say 1*) so that it stays true on a multi-group host, where the environment reports one group's count
and the intrinsic reports the machine's.

⚠ On a genuinely single-processor host with `NUMBER_OF_PROCESSORS` unset the child prints the literal
`%NUMBER_OF_PROCESSORS%` and this case fails. Windows sets that variable for every process.

Every `__Builtins` member is library-tier: only a source file under `stdlib/` or `runtime/` may call one, and a
call from anywhere else is `E3185`. The cases below call the intrinsics themselves, so they compile in the library
tier (`<!-- tier: stdlib -->`). A program asks `Scheduler.machineCpuCount()` and `Scheduler.counters()`, waits for
the green threads it left running with `Scheduler.quiesce()`, and keeps its green thread on one machine with
`Scheduler.pinToMachine()`, `Scheduler.currentMachine()` and `Scheduler.unpinFromMachine()`; the last cases call
those.

## Tests

<!-- test: builtins-cpu-parallel.cpu-count-is-at-least-one -->
<!-- tier: stdlib -->
The clamp's own contract, and the property a missing lowering fails first: the call answers a number
at least 1 rather than whatever the result register happened to hold.
```maxon
function main() returns ExitCode
	let cpus = __Builtins.cpuCount()
	if cpus >= 1 'atLeastOne'
		return 3
	end 'atLeastOne'
	return 1
end 'main'
```
```exitcode
3
```

<!-- test: builtins-cpu-parallel.cpu-count-is-in-range -->
<!-- tier: stdlib -->
Windows can report at most 64 processor groups of 64 logical processors each, so `[1, 4096]` is the
whole space of answers the API has. A capture of the wrong register, a sign-extension of a `DWORD`
or a high half left over from an earlier call lands outside it; a real count cannot. ⚠ The BOUND is
Windows-derived and the CASE is not: `sysconf(_SC_NPROCESSORS_ONLN)` answers a small positive `long`
on Darwin and its failure answer is `-1`, which the clamp turns into 1 — so every honest answer on
that lane sits inside the same window, and the register-capture defects this case exists to catch
(a clobbered x0, an unpatched GOT slot, a high half left over) land outside it there too. The local
`windowsCeiling` names where the number came from, not which lane may run the case.
```maxon
function main() returns ExitCode
	let cpus = __Builtins.cpuCount()
	let windowsCeiling = 4096
	var score = 0 as Count
	if cpus >= 1 'atLeastOne'
		score = score + 1
	end 'atLeastOne'
	if cpus <= windowsCeiling 'belowTheCeiling'
		score = score + 2
	end 'belowTheCeiling'
	return score as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: builtins-cpu-parallel.cpu-count-is-stable-across-calls -->
<!-- tier: stdlib -->
Three independent calls in one process agree. A machine does not grow cores mid-run, so this is what
a lowering that read a fresh counter, or that captured a register the call had clobbered, would
fail.
```maxon
function main() returns ExitCode
	let first = __Builtins.cpuCount()
	let second = __Builtins.cpuCount()
	let third = __Builtins.cpuCount()
	var score = 0 as Count
	if first == second 'firstPair'
		score = score + 1
	end 'firstPair'
	if second == third 'secondPair'
		score = score + 3
	end 'secondPair'
	return score as ExitCode
end 'main'
```
```exitcode
4
```

<!-- test: builtins-cpu-parallel.cpu-count-agrees-with-a-child-environment -->
<!-- tier: stdlib -->
**THE ONE DISCRIMINATOR AGAINST A CONSTANT.** Ask a child process for the processor count and read what
the host answers it — a second reading of the same fact through a mechanism that shares no code with the
intrinsic: `cmd /c echo %NUMBER_OF_PROCESSORS%` on Windows, `nproc` on Linux (which reads the same affinity mask
the runtime does) and `getconf _NPROCESSORS_ONLN` on macOS (the `sysconf` the runtime calls). On Windows `echo` appends
`\r\n`, so a child that reports a single-digit `1` prints exactly three bytes (two elsewhere, where the line ends
in `\n`); anything else is a count above 9, a multi-digit count, or (on a multi-group host) one group's share of a
bigger machine. Either way the two readings must AGREE about whether this machine has one processor, which a
fixed `1` cannot do on any host that has more. The child is waited on by the run, so the case is leak-clean.
```maxon
let childTimeoutMs = 30000 as WaitDeadlineMs

function childProgram() returns String
	#if os(Windows)
		return "cmd"
	#else
		#if os(Macos)
			return "getconf"
		#else
			return "nproc"
		#endif
	#endif
end 'childProgram'

function childArguments() returns StringArray
	var arguments = StringArray.create(0)
	#if os(Windows)
		arguments.push("/c")
		arguments.push("echo")
		arguments.push("%NUMBER_OF_PROCESSORS%")
	#endif
	#if os(Macos)
		arguments.push("_NPROCESSORS_ONLN")
	#endif
	return arguments
end 'childArguments'

function oneLineBytes() returns Count
	#if os(Windows)
		return 3
	#else
		return 2
	#endif
end 'oneLineBytes'

function main() returns ExitCode
	let result = try MxSubprocess.run(Executable.name(childProgram()), arguments: childArguments(), deadline: childTimeoutMs) otherwise panic("the child did not run")
	let one = "1"
	let childSaysOne = result.stdout.byteLength() == oneLineBytes() and result.stdout.startsWith(one)
	let cpus = __Builtins.cpuCount()
	var score = 0 as Count
	if childSaysOne == (cpus == 1) 'readingsAgreeAboutOne'
		score = score + 5
	end 'readingsAgreeAboutOne'
	if cpus >= 1 'clamped'
		score = score + 2
	end 'clamped'
	return score as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: builtins-cpu-parallel.cpu-count-arity-checked -->
<!-- tier: stdlib -->
`cpuCount` takes no arguments. An intrinsic has no signature for the ordinary arity check to read,
so it is refused by the same `builtinArity` check `currentProcessId`/`commandLineCount` use. This
case is front-end only and target-neutral, so it carries no marker.
```maxon
function main() returns ExitCode
	return __Builtins.cpuCount(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-cpu-parallel/builtins-cpu-parallel.cpu-count-arity-checked.maxon:3:20: '__Builtins.cpuCount' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-cpu-parallel.cpu-count-rejected-on-wasm -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
WASI has no processor-count primitive at all, so this lane is a refusal of the permanent kind rather
than of the not-yet kind. The call is refused at its source span with `E3104`, naming the runtime
entry that has no lowering there — never a panic from inside the wasm backend, and never a
fabricated count.
```maxon
function main() returns ExitCode
	let cpus = __Builtins.cpuCount()
	return cpus as ExitCode
end 'main'
```
```maxoncstderr
error E3104: specs/builtins-cpu-parallel/builtins-cpu-parallel.cpu-count-rejected-on-wasm.maxon:3:24: '__Builtins.cpuCount' lowers to the runtime entry 'rt.os.machineCpuCount', which has no wasm32-wasi implementation
```

<!-- test: builtins-cpu-parallel.cpu-count-rejected-on-wasm-when-unreached -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The gate is REACHABILITY-BLIND for the program's own source — a library-tier case's files included, because a project rooted under `stdlib/` keeps its own files as the program's rather than recording them as library source (`StdlibLoader.setAsideTheUsersOwnLibraryFiles`): `probe` is never called, yet its intrinsic is still
refused. `SemanticCheck` visits every function and dead-function elimination runs two tiers later,
so this is the same rule that reports a type error in an unreached function — the half
`builtins-clock.thread-cpu-ticks-rejected-on-wasm-when-unreached` keeps for the CPU-clock intrinsic.
```maxon
public function probe() returns ExitCode
	return __Builtins.cpuCount() as ExitCode
end 'probe'

function main() returns ExitCode
	return 4
end 'main'
```
```maxoncstderr
error E3104: specs/builtins-cpu-parallel/builtins-cpu-parallel.cpu-count-rejected-on-wasm-when-unreached.maxon:3:20: '__Builtins.cpuCount' lowers to the runtime entry 'rt.os.machineCpuCount', which has no wasm32-wasi implementation
```

<!-- test: builtins-cpu-parallel.a-machine-pin-is-refused-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
WASI has no green threads, so there is no machine to bind one to. `MachinePin.acquire()` is refused at its source span
with `E3104`, never by a panic from inside the wasm backend.
```maxon
function main() returns ExitCode
	var pin = MachinePin.acquire()
	pin.release()
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/builtins-cpu-parallel/builtins-cpu-parallel.a-machine-pin-is-refused-on-wasm.maxon:3:23: 'MachinePin.acquire' lowers to the runtime entry 'rt.pinToken', which has no wasm32-wasi implementation
error E3104: specs/builtins-cpu-parallel/builtins-cpu-parallel.a-machine-pin-is-refused-on-wasm.maxon:4:6: 'pin.release' lowers to the runtime entry 'rt.unpinToken', which has no wasm32-wasi implementation
```

<!-- test: builtins-cpu-parallel.the-raw-pin-pair-is-refused-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
`Scheduler.pinToMachine()`, `Scheduler.unpinFromMachine()` and `Scheduler.currentMachine()` are refused on WASI at their
own spans for the same reason.
```maxon
function main() returns ExitCode
	if not Scheduler.pinToMachine() 'refused'
		return 1
	end 'refused'
	Scheduler.unpinFromMachine()
	return Scheduler.currentMachine() as ExitCode
end 'main'
```
```maxoncstderr
error E3104: specs/builtins-cpu-parallel/builtins-cpu-parallel.the-raw-pin-pair-is-refused-on-wasm.maxon:3:19: 'Scheduler.pinToMachine' lowers to the runtime entry 'rt.pin', which has no wasm32-wasi implementation
error E3104: specs/builtins-cpu-parallel/builtins-cpu-parallel.the-raw-pin-pair-is-refused-on-wasm.maxon:6:12: 'Scheduler.unpinFromMachine' lowers to the runtime entry 'rt.unpin', which has no wasm32-wasi implementation
error E3104: specs/builtins-cpu-parallel/builtins-cpu-parallel.the-raw-pin-pair-is-refused-on-wasm.maxon:7:19: 'Scheduler.currentMachine' lowers to the runtime entry 'rt.currentMachine', which has no wasm32-wasi implementation
```

<!-- test: builtins-cpu-parallel.sched-max-active-workers-is-one -->
<!-- tier: stdlib -->
A program that never spawns anything runs on one M — its own — whatever processor count the scheduler
resolved, so the high-water mark of concurrently-active worker Ms is 1. The
`>= 1` half is the contract's floor; the `== 1` half is this runtime's reading of it. ⚠ **THE CLAIM IS ABOUT
THIS PROGRAM AND NOT ABOUT THE DEFAULT**, which is the machine's processor count: a worker M is started by a
ready that wakes a machine for an idle processor (`wakeProc`), and this program produces none — see the next case,
whose coroutines do, and which reads 2.

⭐ **THE COUNTER IS THE NUMBER OF MACHINES THE SCHEDULER HAS STARTED**, and a program that asks for it runs the
scheduler, whose first machine is `main`'s own. This program starts no other, so it reads 1.
```maxon
function main() returns ExitCode
	let workers = __Builtins.schedMaxActiveWorkers()
	var score = 0 as Count
	if workers >= 1 'contractFloor'
		score = score + 1
	end 'contractFloor'
	if workers == 1 'singleM'
		score = score + 2
	end 'singleM'
	return score as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: builtins-cpu-parallel.sched-max-active-workers-is-two-under-async-at-two-processors -->
<!-- tier: stdlib -->
<!-- procs: 2 -->
**A COROUTINE'S START WAKES A WORKER M FOR AN IDLE PROCESSOR, AS GO'S `wakep` DOES, AND THE COUNTER SAYS SO.** A
program that starts two coroutines, runs them and awaits them reads two concurrently-active worker Ms at two
processors: the ready of the first coroutine finds the second processor idle and starts a machine for it, and the
counter is the high-water mark of machines started, so the start counts whether or not that machine ever finds work.
The same program reads 1 at one processor, where no processor is idle to wake a machine for. The processor count is
pinned because it is the cause: the default is the machine's own count, and what the case is about is the wake, not
the number of cores.
```maxon
function work(n ExitCode) returns ExitCode
	return try n + 1 otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	let first = async work(1)
	let second = async work(2)
	let a = await first
	let b = await second
	let workers = __Builtins.schedMaxActiveWorkers()
	var score = try (a + b) as ExitCode otherwise panic("out of range")
	if workers == 2 'twoMsWhereAProcessorIsIdle'
		score = try (score + 2) as ExitCode otherwise panic("out of range")
	end 'twoMsWhereAProcessorIsIdle'
	return score
end 'main'
```
```exitcode
7
```

<!-- test: builtins-cpu-parallel.sched-max-active-workers-arity-checked -->
<!-- tier: stdlib -->
`schedMaxActiveWorkers` takes no arguments, and earns the same `builtinArity` refusal its sibling
does. Front-end only and target-neutral, so it carries no marker.
```maxon
function main() returns ExitCode
	return __Builtins.schedMaxActiveWorkers(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/builtins-cpu-parallel/builtins-cpu-parallel.sched-max-active-workers-arity-checked.maxon:3:20: '__Builtins.schedMaxActiveWorkers' expects 0 argument(s) but 1 were provided
```

<!-- test: builtins-cpu-parallel.sched-max-active-workers-rejected-on-wasm -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The scheduler query reads a word of the scheduler's record, and a wasm32-wasi program installs no scheduler (it has no green
threads), so there is no record to read: the call is refused at its own span with `E3104`, naming `rt.schedCounter`, as
`cpu-count-rejected-on-wasm` refuses the processor count. The refusal does not depend on the program having started a
scheduler, which it cannot.
```maxon
function main() returns ExitCode
	let workers = __Builtins.schedMaxActiveWorkers()
	if workers == 1 'singleM'
		return 3
	end 'singleM'
	return 1
end 'main'
```
```maxoncstderr
error E3104: specs/builtins-cpu-parallel/builtins-cpu-parallel.sched-max-active-workers-rejected-on-wasm.maxon:3:27: '__Builtins.schedMaxActiveWorkers' lowers to the runtime entry 'rt.schedCounter', which has no wasm32-wasi implementation
```

<!-- test: builtins-cpu-parallel.error.the-per-processor-counters-are-refused-off-their-substrate -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
⛔⛔ **THE PER-PROCESSOR COUNTERS ARE REFUSED WITH `E3104`, NOT LEFT TO THE BACKEND.** Off its substrate a
counter reaches `SchedRuntime.tlsSlotArrayBase`, which has no per-OS-thread slot on `wasm32-wasi`. **A panic
is the worst answer a compiler can give**: no span, no code, and it names a runtime emitter rather than the
call the user wrote.

⇒ The per-P counter sums sit in `TargetFacilities.calleeHostFacility` under
`HostFacility.greenThreads`, as `rt.async.awaitAny` and a service's two ops do, so the refusal
lands on the call's own span. ⚠ **They are named individually and NOT by prefix** — one of them is a
`__slab_` entry, and `schedMaxActiveWorkers` sets no `usesGt` and **must keep working here**, which the
sibling case `sched-max-active-workers-runs-on-wasm` in this file is what proves. `schedProcessorCount` is on
the roster: its answer is the scheduler's resolution, so asking installs the scheduler.

⚠ **ONE PROGRAM NAMES EVERY MEMBER ON PURPOSE.** The band is a roster in the compiler
(`SchedRuntime.isSchedSubstrateQueryCallee`), so the thing worth pinning is that every scheduler-state query
is on it; a per-builtin case would pass while a sibling was quietly dropped from the list. A query added to
the roster is added here too.

⛔ **THE PROGRAM BELOW RETURNS THE COUNTERS RATHER THAN PRINTING THEM.** Each counter records its
scheduler use through `recordGtUsage`, which turns `usesHeap` on with `usesGt`; `usesGt` alone would link the
scheduler against a `__slab_alloc` that dead-function elimination had pruned — `resolveCallFixups: call to
unknown function`, on **every** lane. `print` turns `usesHeap` on by itself, so only a program that discards
the value exposes that.
⚠ **NO NATIVE LANE REFUSES THESE COUNTERS**, so this case runs on wasm alone. It proves the
`TargetFacilities.calleeHostFacility` arm fires, not that the x64 backend lowers the counters —
`StdToX64Conversion.lowerTlsSetValue` has a real arm, and the x64-linux lane's passing cases are what prove
it. `services.md`'s `error.a-service-is-rejected-on-wasm` states the convention this follows.

```maxon
function main() returns ExitCode
	let c0 = __Builtins.schedStealCount()
	let c1 = __Builtins.schedRetakeCount()
	let c2 = __Builtins.slabRemoteFreeCount()
	let c3 = __Builtins.schedGtRecycleCount()
	let c4 = __Builtins.schedPreemptCount()
	let c5 = __Builtins.schedSliceCount()
	let c6 = __Builtins.schedGlobalPushCount()
	let c7 = __Builtins.schedTimerStartCount()
	let c8 = __Builtins.schedIdleProcessorCount()
	let c9 = __Builtins.schedGtRecordsCarved()
	let c10 = __Builtins.schedParkWakeCount()
	let c11 = __Builtins.schedNetpollBlockCount()
	let c12 = __Builtins.schedTimerScanStepCount()
	let c13 = __Builtins.schedSyscallCount()
	let c14 = __Builtins.schedProcessorCount()
	return (c0 + c1 + c2 + c3 + c4 + c5 + c6 + c7 + c8 + c9 + c10 + c11 + c12 + c13 + c14) as ExitCode
end 'main'
```
```maxoncstderr
error E3104: <fragment>:3:22: this construct lowers to the runtime entry '__sched_steal_count', which has no wasm32-wasi implementation
error E3104: <fragment>:4:22: this construct lowers to the runtime entry '__sched_retake_count', which has no wasm32-wasi implementation
error E3104: <fragment>:5:22: this construct lowers to the runtime entry '__slab_remote_free_count', which has no wasm32-wasi implementation
error E3104: <fragment>:6:22: this construct lowers to the runtime entry '__sched_gt_recycle_count', which has no wasm32-wasi implementation
error E3104: <fragment>:7:22: this construct lowers to the runtime entry '__sched_preempt_count', which has no wasm32-wasi implementation
error E3104: <fragment>:8:22: this construct lowers to the runtime entry '__sched_slice_count', which has no wasm32-wasi implementation
error E3104: <fragment>:9:22: this construct lowers to the runtime entry '__sched_global_push_count', which has no wasm32-wasi implementation
error E3104: <fragment>:10:22: this construct lowers to the runtime entry '__sched_timer_start_count', which has no wasm32-wasi implementation
error E3104: <fragment>:11:22: this construct lowers to the runtime entry '__sched_idle_processor_count', which has no wasm32-wasi implementation
error E3104: <fragment>:12:22: this construct lowers to the runtime entry '__sched_gt_records_carved', which has no wasm32-wasi implementation
error E3104: <fragment>:13:23: this construct lowers to the runtime entry '__sched_park_wake_count', which has no wasm32-wasi implementation
error E3104: <fragment>:14:23: this construct lowers to the runtime entry '__sched_netpoll_block_count', which has no wasm32-wasi implementation
error E3104: <fragment>:15:23: this construct lowers to the runtime entry '__sched_timer_scan_step_count', which has no wasm32-wasi implementation
error E3104: <fragment>:16:23: this construct lowers to the runtime entry '__sched_syscall_count', which has no wasm32-wasi implementation
error E3104: <fragment>:17:23: this construct lowers to the runtime entry '__sched_processor_count', which has no wasm32-wasi implementation
```

<!-- test: builtins-cpu-parallel.quiesce-waits-for-the-green-threads-a-program-left-running -->
`Scheduler.quiesce()` parks `main` until every other green thread has finished and answers how many have
not. The service prints from its own green thread after `main` asked for its shutdown, so its line precedes the
one that follows the wait, and the wait answers 0. wasm32-wasi has no green threads.
```maxon
typealias Greetings = int(0 to 1000)

service Greeter
	var greeted as Greetings

	static function create() returns Self
		return Self{greeted: 0}
	end 'create'

	export function greet(mutates self, times Greetings)
		self.greeted = try self.greeted + times otherwise panic("out of range")
		sleep(20)
		print("greeted {self.greeted}\n")
	end 'greet'
end 'Greeter'

function main() returns ExitCode
	let greeter = spawn Greeter.create()
	try greeter.greet(2) otherwise panic("an open mailbox with room takes the send")
	greeter.handle.shutdown()
	greeter.wait()
	let outstanding = Scheduler.quiesce()
	print("quiesced {outstanding}\n")
	return 0
end 'main'
```
```stdout
greeted 2
quiesced 0
```
```exitcode
0
```

<!-- test: builtins-cpu-parallel.a-pinned-green-thread-stays-on-its-machine-across-a-park -->
`Scheduler.pinToMachine()` binds the calling green thread to the machine running it, and answers whether it
did; `Scheduler.currentMachine()` names that machine, and 0 is no machine. A `sleep` parks the thread, and a
pinned thread resumes on the machine it parked on. `Scheduler.unpinFromMachine()` releases it. wasm32-wasi
has no green threads.
```maxon
function main() returns ExitCode
	sleep(1)
	if not Scheduler.pinToMachine() 'refused'
		print("refused\n")
		return 1
	end 'refused'
	let pinned = Scheduler.currentMachine()
	sleep(10)
	let resumed = Scheduler.currentMachine()
	Scheduler.unpinFromMachine()
	print("on a machine {pinned != 0}, stayed {resumed == pinned}\n")
	return 0
end 'main'
```
```stdout
on a machine true, stayed true
```
```exitcode
0
```

<!-- test: builtins-cpu-parallel.an-unpin-by-a-thread-that-holds-no-pin-aborts -->
`Scheduler.unpinFromMachine()` releases a pin the calling green thread holds. A thread that holds none has
nothing to release, and an unpin there is a fatal error rather than a silent no-op, because it would release a
pin that another owner of the same thread took.
```maxon
function main() returns ExitCode
	Scheduler.unpinFromMachine()
	return 0
end 'main'
```
```stderr
fatal error: a machine pin was released by a green thread that holds none
```
```exitcode
2
```

<!-- test: builtins-cpu-parallel.a-pinned-service-resumes-on-its-machine-while-main-runs-on-another -->
<!-- procs: 1 -->
A service pins itself to the machine that runs it and parks on timers until `main` writes the release word of a
`SharedSegment` that the service mapped in its factory. That machine is the main one, so it waits for its pinned
thread while another machine runs `main` to its first wait, and the timer the service sleeps on is not fired by the
pinned thread's machine: the machine that fires it must hand the thread to its own machine rather than resume it. The
service prints from the machine it parked on, `main` ends the service and waits for it, and the program exits 0 with
nothing leaked. The release word is what orders the service's last line after `main`'s, so no timer is compared to
how long `main` takes to get there.
```maxon
// native-only: sharedMemory
typealias Count = int(0 to 1000)

let releaseName = "cpu-parallel-pin-release"

let releasePollMs = 1

service Holder
	let release as SharedSegment
	var held as Count

	static function create() returns Self
		return Self{release: try SharedSegment.create(releaseName, bytes: 64) otherwise panic("the release word cannot be mapped"), held: 0}
	end 'create'

	export function hold(mutates self)
		if not Scheduler.pinToMachine() 'refused'
			print("refused\n")
			return
		end 'refused'
		let parkedOn = Scheduler.currentMachine()
		print("the pinned service parks\n")
		while (try self.release.readWord(0) otherwise panic("the release word is mapped")) == 0 'untilReleased'
			sleep(releasePollMs)
		end 'untilReleased'
		self.held = try self.held + 1 otherwise panic("out of range")
		print("the pinned service resumed on its own machine {Scheduler.currentMachine() == parkedOn}\n")
		Scheduler.unpinFromMachine()
	end 'hold'
end 'Holder'

function main() returns ExitCode
	let release = try SharedSegment.create(releaseName, bytes: 64) otherwise panic("the release word cannot be mapped")
	let holder = spawn Holder.create()
	try holder.hold() otherwise panic("an open mailbox with room takes the send")
	Scheduler.yield()
	print("main returns\n")
	try release.writeWord(0, value: 1) otherwise panic("the release word is mapped")
	holder.handle.shutdown()
	holder.wait()
	return 0
end 'main'
```
```stdout
the pinned service parks
main returns
the pinned service resumed on its own machine true
```
```exitcode
0
```