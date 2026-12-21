---
feature: sched-processor
status: stable
keywords: [scheduler, green-threads, processor, worker, multi-M, GMP, async, MAXON_MAX_PROCS]
category: system
---

# The scheduler's PROCESSOR (P) and its worker M

## Documentation

The green-thread runtime follows Go's model: the OS thread that is running a green thread right now is an **M**
(a machine), and the per-processor state that thread HOLDS while it does is a **P**.

| | |
|---|---|
| **M** | the OS thread that is running a green thread right now |
| **P** | the per-processor state that OS thread HOLDS while it does: a local run queue with its runnext slot, and its place on the idle list |

⭐⭐ **THE RULE THAT SEPARATES THEM IS ONE QUESTION ASKED OF EVERY FIELD:** ***if this thread's P were taken away
while it is blocked in a kernel call, would this field still be true of it?*** The running green thread, the
system stack its kernel calls run on, its park event and its place on the idle-M list are the M's; the run queue,
the steal count and the processor's own status are the P's.

⛔⛔ **A worker M that finds nothing to run RELEASES its processor onto the idle-P list and parks on its OWN event
holding no processor**, and a waker takes a processor and a machine off the two lists and binds them. So an idle
machine does not occupy a processor, and a processor can sit idle with no machine.

⚠ **A MACHINE BUSY INSIDE A BLOCKING KERNEL CALL IS THE OTHER HALF**, and `sched-syscall-handoff.md` owns it: the
monitor retakes its processor and hands it to another machine, or parks it on the same idle-P list.

### Everything `async` creates runs on one machine at a time — and `spawn` is what makes a second worth starting

⚖ **AN `async f(…)` CALL DOES NOT CREATE A GREEN THREAD.** It creates a COROUTINE of the green thread that called
it, which joins that green thread's strand and runs only on the machine holding the strand: `sched-runqueue.md` is
where that is stated in full. **A coroutine is never a token on a run queue**, so an `async`-only program publishes
one token, `main`'s, and a program whose only green thread is `main` needs a second M only when the system monitor
steps in: a preemption, a retake from a kernel call, or an overdue timer (`builtins-cpu-parallel.md` pins that
exactly).

⛔ **THAT IS A STATEMENT ABOUT `async`, NOT ABOUT THE PROCESS.** **`spawn` creates real green threads**, which is
exactly what a ring, a steal and a worker loop schedule, and **the default is the machine's processor count**
(`sched-default-procs.md`). An ordinary build therefore has one P per processor, and whether a second M starts is
decided by the WORK and an idle processor: a service program runs on several, and an `async`-only program
publishes no coroutine to one.

⭐ `tools/scripts/multicore-stress/pin-matrix.sh` drives the `multicore-stress` programs across
`MAXON_MAX_PROCS ∈ {1, 2, 7, 12}` and at the default.

⛔ **A SPEC CASE SETS THE KNOB WITH A MARKER.** `<!-- procs: N -->` sets it (`sched-default-procs.md` owns the
marker), and a case that carries NO marker runs at the machine's count. A case without a `procs:` marker makes a
claim about its SUBJECT: it measures a coroutine, and an `async` coroutine is published to its owner green thread's
own queue and is never stolen, so its answer cannot depend on how many processors exist.

### The running green thread and the system stack belong to the M

Two facts are not process-wide words. **Both belong to the M rather than to the P**, because they are properties of
the thread that is EXECUTING:

- **The running green thread.** Two Ms run two different green threads at the same instant, so a single word would
  answer whichever wrote last. The thread executing inside a kernel call belongs to the M blocked there, not to the
  processor a handoff can take away.
- **The scratch stack a green thread's kernel calls run on.** One global region is safe only while one M runs at a
  time: two Ms inside kernel calls would write the same region, as silent interleaved corruption rather than a
  fault. It is one region per OS thread that runs Maxon code. ⛔ **A per-P region would make the invariant *"an M
  can only reach its own P"*, and that is exactly the sentence P migration falsifies.**

### A started coroutine is PUBLISHED LAST, and that ordering is load-bearing

An async call writes its arguments into the coroutine and only then queues it. A coroutine queued before its
arguments exist could be run by a machine while the caller is still storing them, and the callee would read the
allocator's zeros: a wrong sum, not a crash. Publishing last removes that window rather than narrowing it.

## Tests

<!-- test: sched-processor.spawn-carries-every-argument -->
**SIX ARGUMENTS, EVERY ONE READ BACK, AND THE SUBJECT OF THE PUBLISH-LAST ORDERING.** Every argument of the call is
written into the coroutine by the call and read back by the callee. A slot missed, mis-strided or read before it
was written shows up as a wrong sum rather than as a crash, which is exactly how a publish before the arguments
are filled presents.
```maxon
function widest(a Integer, b Integer, c Integer, d Integer, e Integer, f Integer) returns Integer
	return try a + b * 2 + c * 4 + d * 8 + e * 16 + f * 32 otherwise panic("out of range")
end 'widest'

function main() returns ExitCode
	let p = async widest(1, b: 1, c: 1, d: 1, e: 1, f: 1)
	return try await p as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
63
```

<!-- test: sched-processor.many-green-threads-through-one-processor -->
Thirty-two coroutines spawned before any is awaited, so all thirty-two are on `main`'s strand queue at
once and one machine runs every one of them: the scheduler's `currentGt` is written and restored around
each switch, and an M that lost track of which thread it was running would return one thread's result
for another. The sum is index-derived, so any mis-pairing lands on a different number.
```maxon
function step(n Counted) returns Counted
	return try n * 3 otherwise panic("out of range")
end 'step'

typealias Counted = int(i64.min to i64.max)

typealias CountedPromise = Promise with Counted

typealias CountedPromiseArray = Array with CountedPromise

function main() returns ExitCode
	var promises = CountedPromiseArray.create(0)
	for i in 0 upto 32 'spawn'
		promises.push(async step(i))
	end 'spawn'
	var total = 0 as Counted
	for p in promises.drain() 'await'
		total = try total + await p otherwise panic("out of range")
	end 'await'
	if total == 1488 'expected'
		return 7
	end 'expected'
	return 1
end 'main'
```
```exitcode
7
```

<!-- test: sched-processor.a-green-thread-kernel-call-round-trips-its-processor-stack -->
**THE PER-M SYSCALL STACK, END TO END.** A green thread's `sleep` is a Win32 call, which the syscall
shim runs on a scratch stack instead of the thread's own 2 KB one — and that scratch stack is reached
through a struct field rather than a global, `M->systemStackSP`. ⚠ The case's NAME says *processor* while
the stack is the M's; what it exercises is the shim's whole chain. The shim must find this thread's M, switch RSP to its stack, repoint the TIB,
call, restore the TIB from the green thread and switch back; a wrong offset anywhere in that chain
corrupts the return path rather than producing a wrong number, so the assertion is that the thread
returns AT ALL with its own value intact.
```maxon
function napper(n Integer) returns Integer
	sleep(2)
	return try n + 5 otherwise panic("out of range")
end 'napper'

function main() returns ExitCode
	let first = async napper(1)
	let second = async napper(2)
	let a = await first
	let b = await second
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
13
```

<!-- test: sched-processor.a-scalar-program-still-runs-with-no-processor-at-all -->
The negative control, and it is target-neutral on purpose: a program with no green thread installs no
scheduler, so it has no M and no P — and the prologue stack
guard every function in a green-thread image carries is not emitted for it either.

⚠ **IT IS A CONTROL, NOT A DISCOVERY**: it asserts that the M/P machinery stays behind a program's use of green
threads, a property every other scalar spec in the suite also happens to assert.
```maxon
function twice(n Integer) returns Integer
	return try n * 2 otherwise panic("out of range")
end 'twice'

function main() returns ExitCode
	return try twice(21) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: sched-processor.idle-processor-count-before-any-work -->
<!-- procs: 4 -->
<!-- preempt: off -->
**THE IDLE-PROCESSOR COUNT, GO'S `sched.npidle`.** Nothing spawned: the main thread holds one processor and
every other one sits on the idle list. `Scheduler.counters().idleProcessors` reads the count the scheduler
keeps beside that list. Go reads the same number on every wake decision — whether to start a spinning machine
when a processor is handed off, and how many spinners are worth having — which is why it is a maintained word
rather than a walk of the list.

⭐ **THE MARKER IS WHAT MAKES THE START DETERMINISTIC.** The count is a live gauge, and the monitor preempts
a thread that has held its processor for 10 ms of wall time. A loaded host can spend that long between the
scheduler's bring-up and `main`'s first line, and the preempted `main` goes to the global queue and wakes a
spinning machine that holds a processor until it parks. With `preempt: off` the monitor takes no processor
from `main` and requests no yield of it, so the read finds every other processor on the idle list.

⚠ **IT ASSERTS AN AGREEMENT AND NOT A NUMBER.** The scheduler takes `procs: 4` exactly on every host, and
the case checks the idle count against `Scheduler.processorCount() - 1`, the count the scheduler itself resolved,
so the two readings of one scheduler must agree.
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let idle = try Scheduler.counters().idleProcessors as Integer otherwise panic("out of range")
	print("everyButMain={idle == (try (Scheduler.processorCount() as Integer) - 1 otherwise panic("out of range"))}\n")
	return 0
end 'main'
```
```stdout
everyButMain=true
```
```exitcode
0
```

<!-- test: sched-processor.a-builtin-scalar-result-binds-to-a-var -->
<!-- tier: stdlib -->
<!-- procs: 4 -->
A builtin's result is a call's value, not a bare number, so a `var` binds it with no cast. The case is about the
binding, so it asserts only what holds whenever it runs: `main` holds a processor, so the idle count is at most
the processor count less one. Which processors are idle at a given moment is the scheduler's to decide, and
`idle-processor-count-before-any-work` pins the count at the start.
```maxon
function main() returns ExitCode
	var lowest = __Builtins.schedIdleProcessorCount()
	let again = __Builtins.schedIdleProcessorCount()
	if again < lowest 'lower'
		lowest = again
	end 'lower'
	print("withinIdleBound={lowest <= __Builtins.schedProcessorCount() - 1}\n")
	return 0
end 'main'
```
```stdout
withinIdleBound=true
```
```exitcode
0
```

<!-- test: sched-processor.idle-processor-count-returns-after-a-burst -->
<!-- procs: 4 -->
**THE COUNT FOLLOWS THE PROCESSORS BACK TO THE IDLE LIST.** Four services each do a share of work on
whatever machines the scheduler starts for them, and every reply is awaited. Once the last worker has found
nothing to run it releases its processor, so the count settles back at every processor but the main thread's
— an agreement with `Scheduler.processorCount()`, for the case above's reason. The settling is waited for without a
bound rather than sampled once, so a processor that never comes back is a TIMEOUT and no budget has to outlast the
host: a worker that has just finished a handler is still searching for a
moment before it parks, and a single read taken in that moment would report a machine that is about to be idle
as busy.

⭐ **THE WAIT IS A POLL, NOT A SLEEP.** The machine that runs a thread a timer woke first hands its search on,
as Go's `resetspinning` does, and that starts one spinning machine, which holds a processor until it has
searched and parked. A loop of `sleep` then a read therefore reads inside that window every turn, however long the
workers have been idle (`sleep-wake-leaves-no-processor-held` pins that the processor does come back). The
main thread polls without parking, so nothing it does starts a machine.
```maxon
// native-only: scheduler
typealias Integer = int(i64.min to i64.max)

typealias ShareHandleArray = Array with Share.owner

typealias ReplyPromise = Promise with Integer

typealias ReplyPromiseArray = Array with ReplyPromise

let shares = 4

service Share
	var id as Integer

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'

	export function work(rounds Integer) returns Integer
		var acc = 0 as Integer
		var i = 0 as Integer
		while i < rounds 'spin'
			acc = try (acc + i * self.id) mod 1000003 otherwise panic("out of range")
			i = i + 1
		end 'spin'
		return acc
	end 'work'
end 'Share'

function main() returns ExitCode
	var hs = ShareHandleArray.create(0)
	var i = 0 as Integer
	while i < shares 'spawnEach'
		let share = spawn Share.create(i + 1)
		hs.push(share)
		i = i + 1
	end 'spawnEach'
	var replies = ReplyPromiseArray.create(0)
	var k = 0 as Integer
	while k < shares 'sendEach'
		let h = (try hs.get(k as Count) otherwise panic("hs.get OOB at {k} — bounded by the pushes above")).handle
		replies.push(try h.work(200000) otherwise panic("an open mailbox with room takes the send"))
		k = k + 1
	end 'sendEach'
	var total = 0 as Integer
	for p in replies.drain() 'collect'
		total = try total + (await p) otherwise panic("out of range")
	end 'collect'
	let everyButMain = try (Scheduler.processorCount() as Integer) - 1 otherwise panic("out of range")
	var settled = false
	while not settled 'settle'
		settled = (try Scheduler.counters().idleProcessors as Integer otherwise panic("out of range")) == everyButMain
	end 'settle'
	print("total={total} settled={settled}\n")
	for share in hs.drain() 'stopEach'
		share.handle.shutdown()
		share.wait()
	end 'stopEach'
	return 0
end 'main'
```
```stdout
total=2400012 settled=true
```
```exitcode
0
```

<!-- test: sched-processor.sleep-wake-leaves-no-processor-held -->
<!-- procs: 4 -->
**A TIMER WAKE HOLDS NO PROCESSOR FOR LONG.** The main thread parks on a timer, is readied by the poller, and
runs again. The machine its wake starts searches and parks within a moment, so polling the count without
parking again reads every processor but the main thread's idle. Of the two sleeps, the first wake creates that
machine and the second wakes it off the idle list. A processor either one took and never gave back would leave
the count short for as long as the poll runs, which has no bound, so the runner reports that case TIMED OUT.
```maxon
typealias Integer = int(i64.min to i64.max)

let parkMs = 10

function settledAfterSleep(everyButMain Integer) returns bool
	sleep(parkMs)
	var settled = false
	while not settled 'settle'
		settled = (try Scheduler.counters().idleProcessors as Integer otherwise panic("out of range")) == everyButMain
	end 'settle'
	return settled
end 'settledAfterSleep'

function main() returns ExitCode
	let everyButMain = try (Scheduler.processorCount() as Integer) - 1 otherwise panic("out of range")
	let first = settledAfterSleep(everyButMain)
	let second = settledAfterSleep(everyButMain)
	print("first={first} second={second}\n")
	return 0
end 'main'
```
```stdout
first=true second=true
```
```exitcode
0
```

<!-- test: sched-processor.error.idle-processor-count-arity-checked -->
<!-- tier: stdlib -->
The query takes no argument, like every member of its family.
```maxon
function main() returns ExitCode
	return __Builtins.schedIdleProcessorCount(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/sched-processor/sched-processor.error.idle-processor-count-arity-checked.maxon:3:20: '__Builtins.schedIdleProcessorCount' expects 0 argument(s) but 1 were provided
```

<!-- test: sched-processor.error.idle-processor-count-is-refused-on-wasm -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The count is a fact about processors, and a WASI component has none to count, so the query is refused where
the green-thread substrate is: at the call's own span, with E3104.
```maxon
function main() returns ExitCode
	return __Builtins.schedIdleProcessorCount() as ExitCode
end 'main'
```
```maxoncstderr
error E3104: specs/sched-processor/sched-processor.error.idle-processor-count-is-refused-on-wasm.maxon:3:20: '__Builtins.schedIdleProcessorCount' lowers to the runtime entry 'rt.schedCounter', which has no wasm32-wasi implementation
```

<!-- test: sched-processor.error.gt-records-carved-arity-checked -->
<!-- tier: stdlib -->
The record-carve count takes no argument, like every member of its family.
```maxon
function main() returns ExitCode
	return __Builtins.schedGtRecordsCarved(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/sched-processor/sched-processor.error.gt-records-carved-arity-checked.maxon:3:20: '__Builtins.schedGtRecordsCarved' expects 0 argument(s) but 1 were provided
```

<!-- test: sched-processor.error.gt-records-carved-is-refused-on-wasm -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
The count is a fact about the scheduler's record arena, and a WASI component has no green threads to carve
records for, so the query is refused where the green-thread substrate is: at the call's own span, with E3104.
```maxon
function main() returns ExitCode
	return __Builtins.schedGtRecordsCarved() as ExitCode
end 'main'
```
```maxoncstderr
error E3104: specs/sched-processor/sched-processor.error.gt-records-carved-is-refused-on-wasm.maxon:3:20: '__Builtins.schedGtRecordsCarved' lowers to the runtime entry 'rt.schedCounter', which has no wasm32-wasi implementation
```
