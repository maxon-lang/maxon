---
feature: async-promise-drop
status: stable
keywords: [async, await, promise, coroutine, drop, cancel, ownership, leak, E3213]
category: concurrency
---

# Async / Await — un-awaited Promise drop and cancel

## Documentation

An `async` call's `Promise` is an **owned value**: it owns the coroutine it names. `await p` **consumes** it and
`p.cancel()` consumes it without waiting for the result. A promise in a local is never dropped there: on every
path out of its scope it is awaited, cancelled, returned or passed to a `consumes` parameter, else `E3213`.

A promise that a container or a record holds is dropped with its holder, and the drop **cancels** it, as
`p.cancel()` does. The cancel of a coroutine that has not STARTED never starts it: its body never runs and what
its call was given to own is dropped. A coroutine that has started is waited for, so no drop returns while its
coroutine still runs. A coroutine parked on a wait the runtime can end (a `sleep`, a wait on the event queue) has
that wait ended early: it resumes, unwinds its own frame and ends. One parked in a run of a child process has its
wait ended too, and the child is left running, reaped once it exits. A call that blocks its thread outside the event
queue is not interrupted, and the cancel waits for it to return. A drop cancels every promise of an array or a
record before it waits for any, so none of them that has not started starts.

A promise leaves an array only by a door that removes it (`pop`, `remove(at)`, `swapRemove(at)`, `drain()`): a
read of an element lends it, so awaiting or cancelling it from there is refused. Assigning a new `async` call to a
promise binding that was awaited re-arms it: the binding names a new coroutine.

A case observes a coroutine without consuming its promise through `p.isComplete()`. The cases that park on a child
spawned by `__Builtins.runProcess` compile in the library tier (`<!-- tier: stdlib -->`): that intrinsic is callable
only from a source file under `stdlib/` or `runtime/` (`E3185`).

A promise handed to a call moves into a parameter the callee takes (one it awaits, cancels, stores or returns, or
hands on to a callee that takes it) and stays with the caller at a parameter that only reads it. An `async` call
moves a promise only into a parameter the callee takes: the coroutine can outlive the frame that started it, so a
promise, or a value whose type holds one, at a parameter that only reads it is `E3141`. One promise at two
arguments of one call where a parameter takes it is `E3102`, reported at the second argument and naming the
binding written there.

## Tests

<!-- test: async-promise-drop.never-ran-drop-no-leak -->
A spawned green thread that is never awaited is DROPPED at scope exit: it is renounced where it sits in its
strand's queue, so it is reclaimed — seed stack and struct — rather than run, and the green-thread live count balances to
zero — so the program exits with `main`'s own code (0), not the GT-leak abort (75).
```maxon

function trivial() returns Integer
	Scheduler.yield()
	return 0
end 'trivial'

function main() returns ExitCode
	let p = async trivial()
	p.cancel()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: async-promise-drop.completed-sibling-drop-no-leak -->
A sibling promise that COMPLETES while another is awaited, and is then dropped — its struct is reclaimed
WITHOUT freeing the stack twice (the stack travels with the record, which is reclaimed once). While `main` is parked on `await b` its
strand runs `a` and `b` FIFO, so `a` has completed by the time `main` resumes; the peek answers `1` for it, and
`a` is dropped at scope exit. `20 + 1 = 21`: the awaited sibling's result is intact, and the live count balances
to zero.

⚠ **`a` MUST BE BOUND.** `_ = async ten()` discards the promise at its own statement, before `main` parks — so
`ten` never runs and the drop reclaims a never-run thread, which is `never-ran-drop-no-leak` again. The peek
pins that `a` really had completed when it was dropped: a thread that has not run reads `0`.
```maxon

function ten() returns Integer
	Scheduler.yield()
	return 10
end 'ten'

function twenty() returns Integer
	Scheduler.yield()
	return 20
end 'twenty'

function main() returns ExitCode
	let a = async ten()
	let b = async twenty()
	let r = await b
	let done = 1 if a.isComplete() else 0
	a.cancel()
	return try (r + done) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
21
```

<!-- test: async-promise-drop.never-ran-drop-not-run -->
A dropped thread's body NEVER RUNS. `incFlag` would send the service the value 1 if it ran, but `p` is cancelled before its coroutine has started, so after `main` has slept (its strand free to run anything that was left) the service still answers 0. The cancel ends the never-run thread; it does not run it.
```maxon
typealias Integer = int(i64.min to i64.max)

service Flag has stopPolicy Drain
	var value as Integer

	static function create() returns Self
		return Self{value: 0}
	end 'create'

	export function set(mutates self, to Integer)
		self.value = to
	end 'set'

	export function current() returns Integer
		return self.value
	end 'current'
end 'Flag'

function incFlag(flag Flag.handle) returns Integer
	Scheduler.yield()
	try flag.set(1) otherwise panic("an open mailbox with room takes the send")
	return 1
end 'incFlag'

function main() returns ExitCode
	let flag = spawn Flag.create()
	let p = async incFlag(flag.handle.clone())
	p.cancel()
	sleep(50)
	let seen = try await flag.current() otherwise panic("the service answers")
	flag.stop()
	return try seen as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: async-promise-drop.spawn-drop-loop-bounded -->
The leak shape: a loop that spawns a promise every iteration and never awaits it. Each iteration's
promise is dropped at the loop body's scope exit — renounced in its strand's queue (so it is reclaimed rather
than run when the queue reaches it) and its struct recycled onto the free-list, which the next spawn reuses.
Memory stays bounded across 1000 iterations and the live count balances to zero (exit 0). Neither the struct
nor the seed stack is a box, so both are invisible to the heap leak gate's tracked live column, and
The green-thread live count is the gate that catches them.
```maxon

function trivial() returns Integer
	Scheduler.yield()
	return 0
end 'trivial'

function main() returns ExitCode
	var i = 0 as Integer
	while i < 1000 'loop'
		let p = async trivial()
		p.cancel()
		i = i + 1
	end 'loop'
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: async-promise-drop.parked-timer-drop-cancel -->
A promise PARKED on a timer is dropped at scope exit. `sleeper` sleeps without end (`ForeverMs`), so only the drop
can end it and no host stall can run the deadline out before the peek; `fast` completes
immediately. `await q` parks `main`, and its strand runs its other members FIFO: `sleeper` runs first and parks
on its timer; `fast` then runs to completion, so `await q` returns 42 while `sleeper` is still parked — the peek
adds `0`, where a completed thread would add `1`. Scope exit drops `s` — the `waiting` arm removes it from the
timer store and readies it, so its `sleep` ends early, it runs its body out and its runner reclaims it — with NO
hang (a drop that left the deadline in the store would wait for ever, and the runner would report the case TIMED
OUT) and NO use-after-free (no timer fire touches the reclaimed thread). The live count balances to zero.

⚠ **`s` MUST BE BOUND.** `_ = async sleeper()` discards the promise at its own statement, before `main` parks:
`sleeper` never runs, never arms its timer, and the drop takes the QUEUED arm — a program that exercises
nothing the `waiting` arm does, and still exits 42.
```maxon

function sleeper() returns Integer
	sleep(ForeverMs)
	return 99
end 'sleeper'

function fast() returns Integer
	Scheduler.yield()
	return 42
end 'fast'

function main() returns ExitCode
	let s = async sleeper()
	let q = async fast()
	let r = await q
	let done = 1 if s.isComplete() else 0
	s.cancel()
	return try (r + done) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: async-promise-drop.parked-timer-drop-through-a-rearm -->
The same deregistration reached through the OTHER door that drops a promise: a RE-ARM rather than scope exit.
`await q` parks `main`, so the strand runs `sleeper` up to its `sleep(ForeverMs)` and parks it on the timer; only
THEN does `p = async fast()` renounce it. The `waiting` arm removes it from the store and readies it, so it
resumes on the stack it is suspended on, runs to completion and is reclaimed by its runner — with no hang (a
sleep without end is ended only by the drop, so a drop that left the deadline in the store would be reported as
TIMED OUT) and no use-after-free.
```maxon

function sleeper() returns Integer
	sleep(ForeverMs)
	return 99
end 'sleeper'

function fast() returns Integer
	Scheduler.yield()
	return 42
end 'fast'

function main() returns ExitCode
	var p = async sleeper()
	let q = async fast()
	let r = await q
	p.cancel()
	p = async fast()
	let s = await p
	return try (r + s - 42) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: async-promise-drop.branch-await-one-drop-other -->
The path-sensitive case: a promise `await`ed on ONE branch and DROPPED on the other, reconciled at the merge.
`pick` spawns `p`, then on `x > 0` awaits it (the runtime reclaims the struct at the await) and on the else
path lets it drop at scope exit (the `ready` arm cancels the never-run thread). Compiling ONE body with both
fates — the awaited binding is `movedFrom`, the else path is live — must drop `p` on exactly the else path and
NOT double-drop the awaited one. `pick(1)` returns 7 (awaited); `pick(0)` returns 0 (dropped, never ran); their
sum is 7, and the live count balances to zero across both calls (no GT-leak abort 75).
```maxon

function compute() returns Integer
	Scheduler.yield()
	return 7
end 'compute'

function pick(x Integer) returns Integer
	let p = async compute()
	if x > 0 'branch'
		return (await p)
	end 'branch'
	p.cancel()
	return 0
end 'pick'

function main() returns ExitCode
	let a = pick(1)
	let b = pick(0)
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: async-promise-drop.parked-subprocess-drop-cancel -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
The CHILD twin of the parked-timer case, and the same program one op at a time. `slowProc` spawns a child
that exits only once a flag file exists and parks on the poll source that child became; `fast` completes
immediately, so `await q` returns 42 while `slowProc` is still parked on its child — the `isComplete()` peek adds
`0`, which is that thread saying so, and the child cannot have exited however slow the host is, because `main`
creates the flag only after `parkAndDrop` has returned and dropped `s`. Scope exit of `parkAndDrop` drops `s` —
the `waiting` arm takes it off that source and RENOUNCES it, so the thread resumes, gives the source back,
closes the child's handle (abandon the WAIT, do not kill the child) and unwinds its own frame. The abandoned
child runs to completion independently, deleting the flag as it leaves; the program exits promptly with 42 and
the live count balances to zero. `main` ends by calling `Process.endDescendants()`: the flag's removal is the
child's last signal and not its end, and a case that abandoned its child holds no handle of the child to wait on.

⚠ **`s` MUST BE BOUND.** `_ = async slowProc()` discards the promise at its own statement, before `main`
ever parks: `__gt_spawn` → `__gt_ready` → `__gt_promise_drop` run back to back, so `slowProc` never runs,
never spawns a child, and the drop takes the QUEUED arm — the shape `parked-timer-drop-cancel`'s own warning
names. **That spelling answers 42 by testing nothing.**

⚠ **IT SPAWNS THROUGH `cmd /c`, SO IT CARRIES AN `unsupported-targets` MARKER**: on the three POSIX lanes
`/bin/sh -c "cmd /c ping …"` fails to exec and returns at once — nothing to park on.
`posix-parked-subprocess-drop-cancel` is this case's sibling on those lanes.
```maxon

let flagName = "async-promise-drop-subprocess-drop.flag"

function flagPath() returns FilePath
	return try FilePath.from(flagName) otherwise panic("flagName is a valid path")
end 'flagPath'

function clearFlag()
	if File.exists(flagPath()) 'present'
		try File.delete(flagPath()) otherwise panic("the flag file cannot be deleted")
	end 'present'
end 'clearFlag'

function slowProc() returns Integer
	return try __Builtins.runProcess("cmd /c for /l %i in (1,1,100000) do @if exist {flagName} (del {flagName} & exit 0) else (ping -n 2 127.0.0.1 >nul)") otherwise 99
end 'slowProc'

function fast() returns Integer
	Scheduler.yield()
	return 42
end 'fast'

function parkAndDrop() returns Integer
	let s = async slowProc()
	let q = async fast()
	let r = await q
	let done = 1 if s.isComplete() else 0
	s.cancel()
	return try (r + done) otherwise panic("a peek adds at most one")
end 'parkAndDrop'

function main() returns ExitCode
	clearFlag()
	let code = parkAndDrop()
	try File.writeText(flagPath(), content: "go") otherwise panic("the flag file cannot be written")
	while File.exists(flagPath()) 'childRemovesFlag'
		sleep(20)
	end 'childRemovesFlag'
	_ = try Process.endDescendants() otherwise (unended) 'unended1'
		panic("the descendants did not end: {unended.text()}")
	end 'unended1'
	return try code as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: async-promise-drop.posix-parked-subprocess-drop-cancel -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows -->
`parked-subprocess-drop-cancel` on the POSIX lanes, where the child is a `/bin/sh -c` loop that exits only once a
flag file exists, and so really does outlive the `await` however slow the host is: `main` creates the flag only
after `parkAndDrop` has returned and dropped `s`. The road is the same one: a child park is a poll source here
too, so the `waiting` arm renounces rather than freeing the stack under a suspended thread. `main` ends by calling
`Process.endDescendants()`: the flag's removal is the child's last signal and not its end, and a case that abandoned
its child holds no handle of the child to wait on.
```maxon

let flagName = "async-promise-drop-posix-subprocess-drop.flag"

function flagPath() returns FilePath
	return try FilePath.from(flagName) otherwise panic("flagName is a valid path")
end 'flagPath'

function clearFlag()
	if File.exists(flagPath()) 'present'
		try File.delete(flagPath()) otherwise panic("the flag file cannot be deleted")
	end 'present'
end 'clearFlag'

function slowProc() returns Integer
	return try __Builtins.runProcess("while [ ! -f {flagName} ]; do sleep 0.05; done; rm -f {flagName}") otherwise 99
end 'slowProc'

function fast() returns Integer
	Scheduler.yield()
	return 42
end 'fast'

function parkAndDrop() returns Integer
	let s = async slowProc()
	let q = async fast()
	let r = await q
	let done = 1 if s.isComplete() else 0
	s.cancel()
	return try (r + done) otherwise panic("a peek adds at most one")
end 'parkAndDrop'

function main() returns ExitCode
	clearFlag()
	let code = parkAndDrop()
	try File.writeText(flagPath(), content: "go") otherwise panic("the flag file cannot be written")
	while File.exists(flagPath()) 'childRemovesFlag'
		sleep(20)
	end 'childRemovesFlag'
	_ = try Process.endDescendants() otherwise (unended) 'unended2'
		panic("the descendants did not end: {unended.text()}")
	end 'unended2'
	return try code as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: async-promise-drop.parked-subprocess-drop-reclaims-the-frames-heap -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
⭐ **THE DROPPED COROUTINE UNWINDS ITS OWN FRAME, SO THE HEAP ITS LOCALS OWN GOES BACK.** `slowProc` holds
one interpolated `String` across a park on its child, and `parkAndDrop` drops the promise while it is still
parked. The child exits only once a flag file exists, which `main` creates after the drop, so it is still running
at the drop however slow the host is. Renouncing resumes the thread on the source it was waiting on and lets it unwind, which releases that
`String`; freeing the parked stack outright strands it, and the leak gate reports that as **exit 101** —
not a wrong answer, which is why the symptom is an exit code no arithmetic in the program can produce.

⚠ **`parked-subprocess-drop-cancel` DOES NOT COVER THIS, AND THE ONE INTERPOLATED `String` IS THE WHOLE
DIFFERENCE.** Its coroutine holds nothing, so a drop that frees the parked stack and a drop that unwinds it
answer 42 alike — there is nothing on that stack to strand.

`main` ends by calling `Process.endDescendants()`: the flag's removal is the child's last signal and not its end,
and a case that abandoned its child holds no handle of the child to wait on.
`posix-parked-subprocess-drop-reclaims-the-frames-heap` is this case on the POSIX lane.
```maxon

let flagName = "async-promise-drop-subprocess-heap.flag"

function flagPath() returns FilePath
	return try FilePath.from(flagName) otherwise panic("flagName is a valid path")
end 'flagPath'

function clearFlag()
	if File.exists(flagPath()) 'present'
		try File.delete(flagPath()) otherwise panic("the flag file cannot be deleted")
	end 'present'
end 'clearFlag'

function slowProc(tag Integer) returns Integer
	let held = "held-{tag}"
	let code = try __Builtins.runProcess("cmd /c for /l %i in (1,1,100000) do @if exist {flagName} (del {flagName} & exit 0) else (ping -n 2 127.0.0.1 >nul)") otherwise 99
	return try ((code as Integer) + (held.byteLength() as Integer)) otherwise panic("a code and a length are small")
end 'slowProc'

function fast() returns Integer
	Scheduler.yield()
	return 42
end 'fast'

function parkAndDrop() returns Integer
	let p = async slowProc(1)
	let q = async fast()
	let r = await q
	let done = 1 if p.isComplete() else 0
	p.cancel()
	return try (r + done) otherwise panic("a peek adds at most one")
end 'parkAndDrop'

function main() returns ExitCode
	clearFlag()
	let code = parkAndDrop()
	try File.writeText(flagPath(), content: "go") otherwise panic("the flag file cannot be written")
	while File.exists(flagPath()) 'childRemovesFlag'
		sleep(20)
	end 'childRemovesFlag'
	_ = try Process.endDescendants() otherwise (unended) 'unended3'
		panic("the descendants did not end: {unended.text()}")
	end 'unended3'
	return try code as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: async-promise-drop.posix-parked-subprocess-drop-reclaims-the-frames-heap -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows -->
The same shape on the POSIX lane, where the child is a `/bin/sh -c` loop that exits only once a flag file
exists, which `main` creates after the drop, so it really does outlive the `await`. ⚠ Its sibling above spawns through `cmd /c`, which on this lane fails to exec and returns before
anything can park — so this is the case that actually holds a coroutine parked on a child here.

A child park is a poll source on this lane too, so the `waiting` arm renounces the thread and it unwinds its
own frame, releasing the interpolated `String`. A drop that freed the stack the suspended thread sits on would
strand that `String`, and the leak gate would report **exit 101**. `main` ends by calling
`Process.endDescendants()`: the flag's removal is the child's last signal and not its end, and a case that abandoned
its child holds no handle of the child to wait on.
```maxon

let flagName = "async-promise-drop-posix-subprocess-heap.flag"

function flagPath() returns FilePath
	return try FilePath.from(flagName) otherwise panic("flagName is a valid path")
end 'flagPath'

function clearFlag()
	if File.exists(flagPath()) 'present'
		try File.delete(flagPath()) otherwise panic("the flag file cannot be deleted")
	end 'present'
end 'clearFlag'

function slowProc(tag Integer) returns Integer
	let held = "held-{tag}"
	let code = try __Builtins.runProcess("while [ ! -f {flagName} ]; do sleep 0.05; done; rm -f {flagName}") otherwise 99
	return try ((code as Integer) + (held.byteLength() as Integer)) otherwise panic("a code and a length are small")
end 'slowProc'

function fast() returns Integer
	Scheduler.yield()
	return 42
end 'fast'

function parkAndDrop() returns Integer
	let p = async slowProc(1)
	let q = async fast()
	let r = await q
	let done = 1 if p.isComplete() else 0
	p.cancel()
	return try (r + done) otherwise panic("a peek adds at most one")
end 'parkAndDrop'

function main() returns ExitCode
	clearFlag()
	let code = parkAndDrop()
	try File.writeText(flagPath(), content: "go") otherwise panic("the flag file cannot be written")
	while File.exists(flagPath()) 'childRemovesFlag'
		sleep(20)
	end 'childRemovesFlag'
	_ = try Process.endDescendants() otherwise (unended) 'unended4'
		panic("the descendants did not end: {unended.text()}")
	end 'unended4'
	return try code as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: async-promise-drop.posix-a-dropped-child-is-reaped-when-it-exits -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows -->
A dropped promise abandons the child's wait, and the child must still be reaped when it exits. Three coroutines each
park on a child that exits only once a flag file exists, and are dropped while it runs; the program then takes the ids of
its children from `ps`, creates the flag and asks `ps` until no process of those ids is its child. The wait has no bound: a
child that is never reaped stays a zombie, and the runner reports the case TIMED OUT. No sleep has to outlast the
exits.

⚠ **THE CHILDREN ARE KNOWN BY THEIR IDS, NOT BY THEIR STATE OR THEIR COMMAND LINE.** A count of zombies alone reads `0` just
after the flag is created, when no child has left, and says nothing about the reaping. macOS's `ps -A` reads the command
lines some 40 milliseconds after it has listed the processes, and gives one that has ended meanwhile the state it had, no
zombie's, and its name in place of its command line. The ids are taken once, since each `ps` is a run of the program's too,
with children of its own that outlive it for a moment.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs


let flagName = "async-promise-drop-posix-reaped.flag"

function flagPath() returns FilePath
	return try FilePath.from(flagName) otherwise panic("flagName is a valid path")
end 'flagPath'

function clearFlag()
	if File.exists(flagPath()) 'present'
		try File.delete(flagPath()) otherwise panic("the flag file cannot be deleted")
	end 'present'
end 'clearFlag'

function slowProc() returns Integer
	return try __Builtins.runProcess("while [ ! -f {flagName} ]; do sleep 0.05; done") otherwise 99
end 'slowProc'

function fast() returns Integer
	Scheduler.yield()
	return 42
end 'fast'

function shellSaid(script String) returns String
	let shell = Executable.path(try FilePath.from("/bin/sh") otherwise panic("/bin/sh is a valid path"))
	let result = try MxSubprocess.run(shell, arguments: ["-c", script.clone()], deadline: childRunDeadlineMs) otherwise panic("ps could not run")
	return result.stdout.trim().clone()
end 'shellSaid'

// childIds is the ids of the children that the program has, as `ps -p` takes them.
function childIds() returns String
	let ids = shellSaid("ps -A -o ppid=,pid= | awk -v me={Process.id()} '$1 == me \{ ids = ids comma $2; comma = \",\" \} END \{ print ids \}'")
	if ids.isEmpty() then panic("ps names no child of the program, which its own run is")
	return ids
end 'childIds'

// awaitReaped waits until no process of the ids is a child of the program, a zombie included.
function awaitReaped(ids String)
	while shellSaid("ps -o ppid= -p {ids} | awk -v me={Process.id()} '$1 == me \{ n++ \} END \{ print n + 0 \}'") != "0" 'untilReaped'
		sleep(20)
	end 'untilReaped'
end 'awaitReaped'

function main() returns ExitCode
	var early = 0 as Integer
	clearFlag()
	for _ in 0 upto 3 'drops'
		let s = async slowProc()
		let q = async fast()
		_ = await q
		if s.isComplete() 'finishedEarly'
			early = try (early + 1) otherwise panic("three children at most")
		end 'finishedEarly'
		s.cancel()
	end 'drops'
	let children = childIds()
	try File.writeText(flagPath(), content: "go") otherwise panic("the flag file cannot be written")
	awaitReaped(children)
	clearFlag()
	print("early={early}\n")
	print("reaped\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
early=0
reaped
```
```exitcode
0
```

<!-- test: async-promise-drop.posix-children-cancelled-around-their-exit-are-all-reaped -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows -->
Sixty children each live about ten milliseconds, and each is cancelled after a different delay, so the cancellations land
before, during and after the exits. Whichever side of the exit a cancel falls on, the child is reaped, so after the last
cancel the program takes the ids of the children it still has, a zombie among them, and asks `ps` until no process of those
ids is its child, as the case above does. The wait has no bound: a child that is never reaped stays a zombie, and the runner
reports the case TIMED OUT. No sleep has to outlast the exits, and the per-lap delay is the experiment's variable and not a
margin, since the claim holds on whichever side of an exit a cancel lands.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs


function shortProc() returns Integer
	return try __Builtins.runProcess("sleep 0.01") otherwise 99
end 'shortProc'

function shellSaid(script String) returns String
	let shell = Executable.path(try FilePath.from("/bin/sh") otherwise panic("/bin/sh is a valid path"))
	let result = try MxSubprocess.run(shell, arguments: ["-c", script.clone()], deadline: childRunDeadlineMs) otherwise panic("ps could not run")
	return result.stdout.trim().clone()
end 'shellSaid'

// childIds is the ids of the children that the program has, as `ps -p` takes them.
function childIds() returns String
	let ids = shellSaid("ps -A -o ppid=,pid= | awk -v me={Process.id()} '$1 == me \{ ids = ids comma $2; comma = \",\" \} END \{ print ids \}'")
	if ids.isEmpty() then panic("ps names no child of the program, which its own run is")
	return ids
end 'childIds'

// awaitReaped waits until no process of the ids is a child of the program, a zombie included.
function awaitReaped(ids String)
	while shellSaid("ps -o ppid= -p {ids} | awk -v me={Process.id()} '$1 == me \{ n++ \} END \{ print n + 0 \}'") != "0" 'untilReaped'
		sleep(20)
	end 'untilReaped'
end 'awaitReaped'

function main() returns ExitCode
	for lap in 0 upto 60 'cancels'
		let p = async shortProc()
		sleep(lap mod 13)
		p.cancel()
	end 'cancels'
	awaitReaped(childIds())
	print("reaped\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
reaped
```
```exitcode
0
```

<!-- test: async-promise-drop.windows-parked-pipe-read-drop-reclaims-the-frames-heap -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
⭐ **A PIPE READ IS THE PARK KIND WHOSE WAIT THE RUNTIME CANNOT END ITSELF.** Its siblings above park on a
CHILD, which is a poll source the drop takes the thread off. A streaming read parks on an overlapped read the
kernel is still serving, so the drop cancels that operation with `CancelIoEx` and leaves the park standing:
the cancelled operation's completion readies the thread, it answers a failed read, unwinds its own frame and
its runner reclaims it. `reader` holds one interpolated `String` across the read; a drop that freed the parked
stack instead would strand it, and the leak gate would report **exit 101**, an exit code no arithmetic in the
program can produce.

⚠ **THE PROMISE MUST BE BOUND AND THE SLEEP IS WHAT PUTS THE DROP AFTER THE PARK.** `_ = async reader(output)`
discards at its own statement, before the coroutine has run, and takes the never-ran arm instead. The
`isComplete()` peek adds `0`, which is that thread saying it was still parked when `dropWhileParked`
returned and dropped it. The child writes nothing until `main` sends it a line, which it does only after the
drop, so the read cannot have completed however slow the host is.
```maxon
typealias Integer = int(i64.min to i64.max)

function reader(mutates output ChildOutputReader, tag Integer) returns Integer
	let held = "held-{tag}"
	let line = try output.readLine() otherwise LineOrEnd.ended
	let size = match line 'read'
		line(text) gives text.byteLength() as Integer
		ended gives 0 as Integer
	end 'read'
	return try size + (held.byteLength() as Integer) otherwise panic("out of range")
end 'reader'

function dropWhileParked(mutates output ChildOutputReader) returns Integer
	let p = async reader(output, tag: 1)
	sleep(200)
	let done = 1 if p.isComplete() else 0
	p.cancel()
	return done
end 'dropWhileParked'

function main() returns ExitCode
	let cmd = try FilePath.from("C:/Windows/System32/cmd.exe") otherwise panic("cmd.exe is a valid path")
	var argv = StringArray.create(0)
	argv.push("/c")
	argv.push("set /p released=& echo hi")
	var child = try StreamingSubprocess.spawn(Executable.path(cmd), arguments: argv) otherwise panic("the child could not be spawned")
	var output = try child.takeStdout() otherwise panic("the child has a stdout pipe")
	let parked = dropWhileParked(output)
	try child.writeStdinLine("go") otherwise panic("the child takes its line")
	_ = try child.wait() otherwise panic("the child could not be waited for")
	child.release()
	return try (42 + parked) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: async-promise-drop.rearm-var-across-loop -->
Re-arming a promise `var` INSIDE A LOOP is not phi-blind: the loop-header phi
carries the promise mark, so each iteration DROPS the previous thread (cancelling it) and the last one drops at
scope exit — the live count balances to zero (exit 0). An unmarked phi would give the re-arm no live thread to
drop and route the scope-exit drop to `__mm_decref` on a GT pointer, corrupting the heap count (exit 101).
```maxon
function trivial() returns Integer
	Scheduler.yield()
	return 0
end 'trivial'

function main() returns ExitCode
	var p = async trivial()
	var i = 0 as Integer
	while i < 8 'loop'
		p.cancel()
		p = async trivial()
		i = i + 1
	end 'loop'
	p.cancel()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: async-promise-drop.rearm-var-across-branch -->
Re-arming a promise `var` in ONE ARM OF A BRANCH is likewise not phi-blind: the if-continuation phi
merges the re-armed thread and the untouched one, both marked promises, so the scope-exit drop cancels whichever
the taken path holds — balanced on every path (exit 0).
```maxon
function trivial() returns Integer
	Scheduler.yield()
	return 0
end 'trivial'

function positive() returns bool
	return true
end 'positive'

function main() returns ExitCode
	var p = async trivial()
	if positive() 'b'
		p.cancel()
		p = async trivial()
	end 'b'
	p.cancel()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: async-promise-drop.await-rearmed-var -->
AWAITING a promise `var` re-armed across a branch works and yields the re-armed thread's result: the
merge phi is recognised as a promise, and its awaited result type is recovered by tracing the phi's incoming
`async` calls. `positive()` is true, so `p` holds the re-armed thread; `await p` returns 7 and both threads are
accounted for (the original dropped at the re-arm, the re-armed one awaited).
```maxon
function seven() returns Integer
	Scheduler.yield()
	return 7
end 'seven'

function positive() returns bool
	return true
end 'positive'

function main() returns ExitCode
	var p = async seven()
	if positive() 'b'
		p.cancel()
		p = async seven()
	end 'b'
	let r = await p
	return try r as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: async-promise-drop.await-rearmed-loop-var -->
AWAITING a promise `var` re-armed INSIDE A LOOP, from AFTER the loop — the loop-EXIT phi, a block-arg-carried
promise. `p` is re-armed each
iteration (dropping the previous thread); after the loop `await p` targets the loop-exit phi, whose promise mark
and awaited result type are recovered by tracing the phi's incoming `async` calls. It returns the LAST spawn's
result (5), every intermediate thread dropped and the live count balanced.
```maxon
function five() returns Integer
	Scheduler.yield()
	return 5
end 'five'

function main() returns ExitCode
	var p = async five()
	var i = 0 as Integer
	while i < 3 'loop'
		p.cancel()
		p = async five()
		i = i + 1
	end 'loop'
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
5
```

<!-- test: async-promise-drop.error.await-then-reassign-nonpromise -->
⛔ **A `var` DOES NOT CHANGE TYPE, AND A PROMISE BINDING IS NO EXCEPTION.** The spawn is typed, so `p`
holds a `Promise with Integer` for its whole life and assigning an `int` to it is the same refusal assigning
an `int` to any other declared type earns.

⚠ **AN AWAITED PROMISE'S BINDING OWNS NOTHING**, so nothing is dropped at scope exit and no use-after-move is
reported. That is what `rearm-var-across-loop`, `rearm-var-across-branch` and `await-rearmed-var` test, with a
re-armed PROMISE rather than a scalar, which is the only re-arm the type admits.
```maxon
function nine() returns Integer
	Scheduler.yield()
	return 9
end 'nine'

function main() returns ExitCode
	var p = async nine()
	let r = await p
	print("{r}")
	p = 5
	return p as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: specs/async-promise-drop/async-promise-drop.error.await-then-reassign-nonpromise.maxon:11:2: cannot assign a value of type 'int' to variable 'p', which holds 'Promise with Integer'
```

<!-- test: async-promise-drop.branch-store-into-a-container-on-both-arms -->
⭐ **STORING THE SPAWN IS A CONSUMING MOVE ON *EVERY* ARM THAT DOES IT, INCLUDING THE SECOND ONE THE PARSER
READS.** A dispatcher arms a slot through two doors — `put` the first time the slot is empty, `replace` every time
after — so ONE `async` spawn reaches a merge having been given to the container on both paths, and the merge
must therefore reconcile NOTHING. If either door fails to record the move, the merge sees the
binding live on that edge and drops it there, and the container is left holding a **cancelled**
thread: it never completes, so a non-blocking poller waits on it forever. `arm` is called twice, taking a
different door each time; each stored thread must run to completion while the bounded yield loop
(`completesUnderTheDrive`) gives it turns, and the slot's thread is awaitable for its value: the second thread
replaces the first, which had completed and is dropped with its result, so the exit code is 31. The bound is what
makes a cancelled thread a VERDICT (exit 2) instead of a hang.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseSlots = Slots with IntPromise

let MaxSpins = 200

function value(n Integer) returns Integer
	Scheduler.yield()
	return n
end 'value'

function arm(mutates slots IntPromiseSlots, slot ElementIndex, n Integer)
	let p = async value(n)
	if slots.isEmpty(slot) 'firstUse'
		try slots.put(slot, value: p) otherwise panic("the slot exists and is empty")
	end 'firstUse' else 'reuse'
		try slots.replace(slot, value: p) otherwise panic("the slot exists")
	end 'reuse'
end 'arm'

function completesUnderTheDrive(slots IntPromiseSlots) returns bool
	var spins = 0 as Integer
	while spins < MaxSpins 'drive'
		Scheduler.yield()
		let p = try slots.get(0) otherwise panic("slot 0 was armed before the drive")
		if p.isComplete() 'complete'
			return true
		end 'complete'
		spins = spins + 1
	end 'drive'
	return false
end 'completesUnderTheDrive'

function main() returns ExitCode
	var slots = IntPromiseSlots.create(1)
	arm(slots, slot: 0, n: 11)
	if not completesUnderTheDrive(slots) 'putThreadCancelled'
		return 1
	end 'putThreadCancelled'
	arm(slots, slot: 0, n: 31)
	if not completesUnderTheDrive(slots) 'replaceThreadCancelled'
		return 2
	end 'replaceThreadCancelled'
	let second = try slots.take(0) otherwise panic("slot 0 was just replaced")
	let sum = await second
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: async-promise-drop.branch-store-into-a-container-reads-the-doors-in-either-order -->
The mirror of the case above, and a second case rather than a second assertion because what it pins is
ORDER-DEPENDENT: every store door consumes the thread it stores, whichever door the parser reads first. So the
arms are written the other way round here, `replace` first and `put` second, which makes `put` the door that is
read second and taken FIRST at run time. Same two threads, and the second replaces the first, so the exit code is 31.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseSlots = Slots with IntPromise

let MaxSpins = 200

function value(n Integer) returns Integer
	Scheduler.yield()
	return n
end 'value'

function arm(mutates slots IntPromiseSlots, slot ElementIndex, n Integer)
	let p = async value(n)
	if not slots.isEmpty(slot) 'reuse'
		try slots.replace(slot, value: p) otherwise panic("the slot exists")
	end 'reuse' else 'firstUse'
		try slots.put(slot, value: p) otherwise panic("the slot exists and is empty")
	end 'firstUse'
end 'arm'

function completesUnderTheDrive(slots IntPromiseSlots) returns bool
	var spins = 0 as Integer
	while spins < MaxSpins 'drive'
		Scheduler.yield()
		let p = try slots.get(0) otherwise panic("slot 0 was armed before the drive")
		if p.isComplete() 'complete'
			return true
		end 'complete'
		spins = spins + 1
	end 'drive'
	return false
end 'completesUnderTheDrive'

function main() returns ExitCode
	var slots = IntPromiseSlots.create(1)
	arm(slots, slot: 0, n: 11)
	if not completesUnderTheDrive(slots) 'putThreadCancelled'
		return 1
	end 'putThreadCancelled'
	arm(slots, slot: 0, n: 31)
	if not completesUnderTheDrive(slots) 'replaceThreadCancelled'
		return 2
	end 'replaceThreadCancelled'
	let second = try slots.take(0) otherwise panic("slot 0 was just replaced")
	let sum = await second
	return try sum as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: async-promise-drop.a-container-drops-its-un-awaited-elements -->
⭐ The container is an OWNER. An array of promises that reaches scope exit holding un-awaited elements
drops each one — the same `__gt_promise_drop` a bare binding gets, reached through the element
destructor the array record stamps at `element_destroy@40`. A record stamped `0` there would let the array
die taking its elements' threads with it, unreclaimed: the green-thread live count would stay at 1 and the program
would exit **75**.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var s = IntPromiseArray.create(0)
	s.push(async plain())
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: async-promise-drop.an-element-moved-out-by-pop-belongs-to-the-caller -->
<!-- procs: 1 -->
`pop` MOVES the element out: the array no longer holds it and the caller's binding does, so the binding
drops it at scope exit like any other owned promise. `isComplete()` peeks at the thread without consuming it, which
is what lets this case observe the promise at all without awaiting it. One processor keeps the answer fixed: `main`
has not parked, so the popped thread has not run yet.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var s = IntPromiseArray.create(0)
	s.push(async plain())
	let p = s.pop()
	print("popped a thread complete={p.isComplete()}, array now {s.count()}")
	p.cancel()
	return 0
end 'main'
```
```stdout
popped a thread complete=false, array now 0
```
```exitcode
0
```

<!-- test: async-promise-drop.a-struct-field-drops-the-promise-it-holds -->
A struct FIELD is an owner too, and the struct's synthesized destructor drops it. A spawn is typed
`Promise with …`, so `Holder.of(async plain())` stores it into the field; stamping the field destructor is
what makes that position safe.

⚠ **IT AWAITS THE FIELD RATHER THAN PEEKING IT, AND THE DIFFERENCE IS THE WHOLE CASE.** A peek
`h.p.isComplete()` answers for the wrong reason. The spawn is a statement-scoped pending temporary, so storing it
into a field without MOVING it would leave the drain to cancel the thread at the end of that statement; the
field would then hold a dead handle, and a peek reads a thread that is already gone. `await h.p`
is what tells the two apart: against a cancelled thread it is the deadlock (**exit 2**), and only a field that
really owns a live promise answers 7.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

type Holder
	public var p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	let h = Holder.of(async plain())
	return try (await h.p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.a-let-field-takes-a-fresh-spawn-and-a-last-use-promise -->
A `let` field takes a promise it is the only holder of: a spawn written at the call, and a `var` promise at its last use. Both are moved in, and the holders' destructors drop them without a leak.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

type Holder
	public let p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	let pr = async plain()
	let h = Holder.of(pr)
	let again = Holder.of(async plain())
	_ = h.p.isComplete()
	_ = again.p.isComplete()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: async-promise-drop.awaiting-a-promise-held-in-a-let-field-consumes-it -->
`await` consumes the promise: it moves it out of the `let` field of a record the caller owns, and the record is dropped without it. The coroutine's 7 is the exit code.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

type Holder
	public let p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	let h = Holder.of(async plain())
	return try (await h.p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.cancelling-a-promise-held-in-a-let-field-consumes-it -->
`cancel` consumes the promise the same way: it is moved out of the `let` field of a record the caller owns, and the record is dropped without it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

type Holder
	public let p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	let h = Holder.of(async plain())
	h.p.cancel()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: async-promise-drop.error.a-promise-element-read-through-a-borrow-door -->
⭐ **A CORPUS MEMBER MAY HAND A PROMISE ELEMENT OVER ONLY IF IT STOPPED HOLDING IT.** `last()` reads the
element and leaves it in the array. For a refcounted element that is sound — the read RETAINS, so both
holders own a reference — and for a green thread it is impossible: there is no second reference to take,
so the array and the caller would each reclaim the same thread.

⛔ **A CONTAINER OF PROMISES REFUSES THE READ.** Admitted, `try s.last() … ; await l` would have the
array's element destructor and the caller's `await` each reclaim the same thread — a double free.

⚠ **THE RULE IS DECIDED AT THE CALL SITE AND IT HAS TO BE.** `stdlib/Array.maxon` is compiled ONCE over an
opaque `Element`, so inside `last()` the element is a type parameter and nothing about green threads is
true of it yet; the caller is the only place the element type is concrete.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var s = IntPromiseArray.create(0)
	s.push(async plain())
	let l = try s.last() otherwise panic("has one")
	return try (await l) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-promise-element-read-through-a-borrow-door.maxon:17:20: 'l' is or holds a promise it only borrows from what holds it, so it cannot be moved into an 'await': a promise has one owner, which awaits it; take the promise out of what holds it ('pop()' or 'remove(at:)' of an array, or a 'drain()' walk) instead of reading it through a borrow
```

<!-- test: async-promise-drop.error.a-static-of-a-generic-type-does-not-return-a-field-of-its-borrowed-parameter -->
A static of a generic type that returns a field of the instance it is handed returns what the instance still holds, and the type parameter may be a promise that has one owner. Generic code is checked once against its bounds, so the refusal is at the `return`, whatever the call site instantiates the type with.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Box uses T
	var v as T

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'

	static function first(b Self) returns T
		return b.v
	end 'first'
end 'Box'

typealias PromiseBox = Box with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	let b = PromiseBox.create(async plain())
	let p = PromiseBox.first(b)
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:14:12: 'b.v' is borrowed, not owned, so it cannot be moved into the return value; use 'b.v.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: async-promise-drop.error.a-static-of-a-generic-type-does-not-return-a-field-of-an-element-of-its-borrowed-array -->
A field of an element read from an array the static is lent is no more the caller's than the element is: returning it is refused at the `return`, whatever the type parameter is instantiated with.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Box uses T
	var v as T
	typealias Peers = Array with Self

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'

	static function peers(consumes v T) returns Peers
		var out = Peers.create(0)
		out.push(Self{v: v})
		return out
	end 'peers'

	static function firstOf(bs Peers) returns T
		let first = try bs.get(0) otherwise panic("has one")
		return first.v
	end 'firstOf'
end 'Box'

typealias PromiseBox = Box with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	let boxes = PromiseBox.peers(async plain())
	let p = PromiseBox.firstOf(boxes)
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:22:16: 'first.v' is borrowed, not owned, so it cannot be moved into the return value; use 'first.v.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: async-promise-drop.error.a-static-of-a-generic-type-does-not-return-a-value-of-a-map-it-is-lent -->
A value read from a map the static is lent is the map's: returning it is refused at the `return`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Box uses T where T implements Droppable
	var v as T
	typealias Named = Map with (String, T)

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'

	static function named(consumes v T) returns Named
		var out = Named.create()
		out.upsert("a", value: v)
		return out
	end 'named'

	static function fromMap(m Named) returns T
		return try m.get("a") otherwise panic("has one")
	end 'fromMap'
end 'Box'

typealias PromiseBox = Box with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	let m = PromiseBox.named(async plain())
	let p = PromiseBox.fromMap(m)
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:16: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: async-promise-drop.error.a-static-of-a-generic-type-does-not-return-a-field-of-a-tuple-it-is-lent -->
A field of an instance held in a tuple the static is lent is no more the caller's than the tuple is: returning it is refused at the `return`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Box uses T
	var v as T

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'

	static function paired(consumes v T) returns (Self, Integer)
		return (Self{v: v}, 1 as Integer)
	end 'paired'

	static function fromPair(pair (Self, Integer)) returns T
		return pair.0.v
	end 'fromPair'
end 'Box'

typealias PromiseBox = Box with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	let pair = PromiseBox.paired(async plain())
	let p = PromiseBox.fromPair(pair)
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:18:17: 'pair.0.v' is borrowed, not owned, so it cannot be moved into the return value; use 'pair.0.v.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: async-promise-drop.error.a-static-of-a-generic-type-does-not-return-a-field-of-a-record-field-it-is-lent -->
A field of an instance held in a field of a record the static is lent is no more the caller's than the record is: returning it is refused at the `return`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Box uses T
	var v as T
	typealias Pocketed = Pocket with T

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'

	static function through(pocket Pocketed) returns T
		return pocket.inner.v
	end 'through'
end 'Box'

type Pocket uses P
	typealias Boxed = Box with P
	export var inner as Boxed

	static function create(consumes p P) returns Self
		return Self{inner: Boxed.create(p)}
	end 'create'
end 'Pocket'

typealias PromiseBox = Box with IntPromise

typealias PromisePocket = Pocket with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	let pocket = PromisePocket.create(async plain())
	let p = PromiseBox.through(pocket)
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:15:23: 'pocket.inner.v' is borrowed, not owned, so it cannot be moved into the return value; use 'pocket.inner.v.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: async-promise-drop.a-static-whose-arguments-reach-no-promise-hands-a-fresh-one-out -->
An instance of the generic type that holds no promise is not a holder, even though it is an instance of the base: the static builds its promise from a function, so nothing is borrowed and the call runs.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Box uses T
	var v as T
	typealias Maker = function() returns T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	function ready() returns bool
		return true
	end 'ready'

	static function build(template IntBox, make Maker) returns T
		if not template.ready() 'notReady'
			panic("not ready")
		end 'notReady'
		return make()
	end 'build'
end 'Box'

typealias IntBox = Box with Integer

typealias PromiseBox = Box with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function spawnIt() returns IntPromise
	return async plain()
end 'spawnIt'

function main() returns ExitCode
	let template = IntBox.create(1 as Integer)
	let p = PromiseBox.build(template, make: spawnIt)
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.a-user-generics-pop-that-moves-the-element-out-is-accepted -->
A user generic's `pop` is decided from its body: this one returns what `Array.pop` took out of its array, a value nothing else holds, so the caller owns the promise and awaits it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, consumes v T)
		self.items.push(v)
	end 'push'

	function pop(mutates self) returns T
		return try self.items.pop() otherwise panic("empty")
	end 'pop'
end 'Stack'

typealias PromiseStack = Stack with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var s = PromiseStack.create()
	s.push(async plain())
	let p = s.pop()
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.error.a-user-generics-pop-that-returns-the-last-element-of-its-array-is-refused -->
A `pop` of a user generic that returns `self.items.last()` hands back an element its array still holds, so its name earns it nothing: the `return` is refused whatever the type parameter is instantiated with.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, consumes v T)
		self.items.push(v)
	end 'push'

	function pop() returns T
		return try self.items.last() otherwise panic("empty")
	end 'pop'
end 'Stack'

typealias PromiseStack = Stack with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var s = PromiseStack.create()
	s.push(async plain())
	let p = s.pop()
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:19:25: 'last' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into the return value; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: async-promise-drop.a-user-generics-pop-forwarded-through-a-nested-user-type-that-moves-out-is-accepted -->
The field's declared type is read: `Outer.pop` returns `self.inner.pop()`, `inner` is an `Inner`, and `Inner.pop` is itself a move-out of its array, so the promise is handed on and the caller awaits it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Inner uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, consumes v T)
		self.items.push(v)
	end 'push'

	function pop(mutates self) returns T
		return try self.items.pop() otherwise panic("empty")
	end 'pop'
end 'Inner'

type Outer uses T
	typealias Wrapped = Inner with T
	var inner as Wrapped

	static function create() returns Self
		return Self{inner: Wrapped.create()}
	end 'create'

	function push(mutates self, consumes v T)
		self.inner.push(v)
	end 'push'

	function pop(mutates self) returns T
		return self.inner.pop()
	end 'pop'
end 'Outer'

typealias PromiseOuter = Outer with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var o = PromiseOuter.create()
	o.push(async plain())
	let p = o.pop()
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.a-method-that-returns-a-parameter-it-consumes-hands-it-on -->
A method returning a type-parameter value that is its own consumed parameter hands on what the caller moved in, not what the receiver holds, so the call is not a borrow.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Box uses T
	var v as T

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'

	function echo(consumes w T) returns T
		return w
	end 'echo'
end 'Box'

typealias PromiseBox = Box with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	let bx = PromiseBox.create(async plain())
	let p = bx.echo(async plain())
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.a-static-that-returns-a-parameter-it-consumes-beside-an-unconsumed-holder-hands-it-on -->
The same for a static: the holder `a` is only read, and the value returned is the consumed `w`, so nothing is borrowed.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Box uses T
	var v as T

	static function create(consumes v T) returns Self
		return Self{v: v}
	end 'create'

	static function other(a Self, consumes w T) returns T
		if not a.ready() 'notReady'
			panic("not ready")
		end 'notReady'
		return w
	end 'other'

	function ready() returns bool
		return true
	end 'ready'
end 'Box'

typealias PromiseBox = Box with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	let a = PromiseBox.create(async plain())
	let p = PromiseBox.other(a, w: async plain())
	return try ((await p) + (3 if a.ready() else 0)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: async-promise-drop.error.a-static-returning-a-parameter-written-as-an-alias-hands-back-a-borrowed-promise -->
The parameter `x` is written through the `Pair` alias and the result as the tuple itself, so the two spellings differ while naming one type: `x` is what `relay` hands back, and the caller's `held` only lent it, so the result is a borrow.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias Pair = (IntPromise, Integer)

type Box uses T
	var v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'

	static function relay(x Pair) returns (IntPromise, Integer)
		return x
	end 'relay'
end 'Box'

typealias PromiseBox = Box with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	let held = (async plain(), 1 as Integer)
	let (p, n) = PromiseBox.relay(held)
	return try ((await p) + n) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-static-returning-a-parameter-written-as-an-alias-hands-back-a-borrowed-promise.maxon:16:10: 'x' is or holds a promise this function only borrows, so it cannot be moved into the return value: a promise has one owner, which awaits it; take the parameter 'consumes' to own the promise
```

<!-- test: async-promise-drop.a-user-pop-moving-out-through-a-local-hands-the-thread-over -->
`Stack.pop` binds the element it moves out of its field to a local and returns that local, which is the same move-out as returning the call itself, so the popped promise is the caller's to await.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, consumes v T)
		self.items.push(v)
	end 'push'

	function pop(mutates self) returns T
		let v = try self.items.pop() otherwise panic("empty")
		return v
	end 'pop'
end 'Stack'

typealias PromiseStack = Stack with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var s = PromiseStack.create()
	s.push(async plain())
	let p = s.pop()
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.a-user-method-forwarding-a-field-remove-hands-the-thread-over -->
The library `remove` takes one positional argument, and a user method that forwards `self.items.remove(0)` moves the element out exactly as the library door does.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, consumes v T)
		self.items.push(v)
	end 'push'

	function take(mutates self) returns T
		return try self.items.remove(0) otherwise panic("empty")
	end 'take'
end 'Stack'

typealias PromiseStack = Stack with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var s = PromiseStack.create()
	s.push(async plain())
	let p = s.take()
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.error.a-user-extension-cannot-redeclare-a-library-move-out-door -->
A library move-out door cannot be redeclared from an `extension`: the name belongs to the container's own member, so the extension's declaration is a duplicate.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

extension Array
	function remove(element Element) returns bool
		return false
	end 'remove'
end 'Array'

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var promises = [async plain()]
	let p = try promises.remove(0) otherwise panic("empty")
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3006: specs/async-promise-drop/async-promise-drop.error.a-user-extension-cannot-redeclare-a-library-move-out-door.maxon:7:11: Duplicate method 'remove': `Array.remove` is already a built-in method; give the method a name of its own
```

<!-- test: async-promise-drop.error.a-promise-read-through-a-cursor-is-not-awaited -->
A cursor over an array stands at an index, and the promise its `current()` reads is the array's, lent: an `await` of it is refused, since an await takes the promise out of what holds it. A promise leaves an array by `pop`, `remove`, `swapRemove` or `drain`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var s = IntPromiseArray.create(0)
	s.push(async plain())
	let c = try s.cursor() otherwise panic("has one")
	let p = c.current()
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-promise-read-through-a-cursor-is-not-awaited.maxon:18:20: 'p' is or holds a promise it only borrows from what holds it, so it cannot be moved into an 'await': a promise has one owner, which awaits it; take the promise out of what holds it, by a function of it that hands the promise over, instead of reading it through a borrow
```

<!-- test: async-promise-drop.a-move-out-hands-the-thread-over -->
The other side of the rule above: `pop` MOVES the element out, so the container has stopped naming it and
the caller owns it outright — the read is legal and the awaited value arrives intact. This is what keeps
the refusal a statement about BORROWING rather than a ban on getting a promise out of a container.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 7
end 'plain'

function main() returns ExitCode
	var s = IntPromiseArray.create(0)
	s.push(async plain())
	let p = s.pop()
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.error.cancel-a-promise-no-frame-owns -->
⭐⭐ **`cancel` IS A CONSUME, SO IT ASKS THE SAME OWNERSHIP QUESTION `await` ASKS.**
`requireConsumedPromiseIsOwned` guards both doors, so this program and its `await` twin — the SAME program
with one word changed — are refused with the same E3141, each naming its own door. A reclaim the compiler
cannot account for is not less wrong for being spelled `cancel`.

⚠ **THE SHAPE IS A MERGE, and that is why no frame owns the promise.** A phi is minted with the slot
columns seeded NOT-SET — there is no single slot to empty, because the two edges name different ones —
so the move out of the container can never be finished. `requireConsumedPromiseIsOwned`'s own header
describes this program; the only thing new here is that the cancel road reaches it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain() returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return 21
end 'plain'

function pick() returns bool
	return true
end 'pick'

function main() returns ExitCode
	var s = IntPromiseArray.create(0)
	s.push(async plain())
	s.push(async plain())
	var p = try s.get(0) otherwise panic("has two")
	if pick() 'branch'
		p = try s.get(1) otherwise panic("has two")
	end 'branch'
	p.cancel()
	return 5 as ExitCode
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.cancel-a-promise-no-frame-owns.maxon:25:2: 'p' is or holds a promise it only borrows from what holds it, so it cannot be moved into a 'cancel': a promise has one owner, which awaits it; take the promise out of what holds it ('pop()' or 'remove(at:)' of an array, or a 'drain()' walk) instead of reading it through a borrow
```

<!-- test: async-promise-drop.a-callee-awaits-the-promise-it-is-handed -->
⭐⭐ **A CALLEE THAT AWAITS ITS PROMISE PARAMETER OWNS IT, so the caller MOVES the promise in.** A green
thread has exactly one owner; `await` hands that thread back to the runtime, so the frame that spells the
`await` must be the frame that owns it. The transfer is the ordinary consumed-argument road — the caller
vacates its binding at the call and the callee is enrolled the promise's owner at its parameter.

⛔⛔ **THE OWNERSHIP IS DECIDED BEFORE THE CALLEE'S BODY IS PARSED, WHICH IS WHY THE DECLARATION SWEEP HAS
TO SEE THE DOOR.** `bindParameters` asks the swept consume set whether the callee takes its promise
parameter, and the sweep counts an `await` of the parameter as a take. A sweep that saw only stores into
durable storage would enroll nobody, and the `await` would meet `requireConsumedPromiseIsOwned`'s E3141 at a
program that is perfectly legal. `promise-peek.md`'s
`a-peek-through-a-function-leaves-the-promise-alone` pins the other side — a callee that only READS
`p.isComplete()` consumes nothing and leaves the promise with the caller.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(consumes p IntPromise) returns Integer
	return await p
end 'finish'

function main() returns ExitCode
	let p = async work(6)
	return try finish(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.a-callee-cancels-the-promise-it-is-handed -->
`cancel` is the other door onto the same reclaim, so it transfers ownership exactly as `await` does — the
callee cancels a thread it owns, the green-thread live count balances to zero and no leak abort fires. The two doors
are one list (`PromiseConsume`), which is what stops the sweep learning one and not the other.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work() returns Integer
	Scheduler.yield()
	return 1
end 'work'

function abandon(consumes p IntPromise)
	p.cancel()
end 'abandon'

function main() returns ExitCode
	let p = async work()
	abandon(p)
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: async-promise-drop.error.a-promise-handed-to-an-awaiting-callee-is-consumed -->
The negative of the two above: handing the promise over is a MOVE, so the caller has stopped naming the
thread and a later `await` of its binding is refused at that second use — at the CALLER's line, which is
where the mistake is. The refusal the caller earns is the ordinary use-after-move: the thread is alive and
the callee has it, which is exactly what E3102 says.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(consumes p IntPromise) returns Integer
	return await p
end 'finish'

function main() returns ExitCode
	let p = async work(6)
	let handed = finish(p)
	return try (handed + (await p)) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: specs/async-promise-drop/async-promise-drop.error.a-promise-handed-to-an-awaiting-callee-is-consumed.maxon:18:30: use of moved value 'p': its ownership moved to parameter 'p'
```

<!-- test: async-promise-drop.an-instance-method-awaits-the-promise-it-is-handed -->
⭐⭐ **AN INSTANCE METHOD OWNS THE PROMISE IT AWAITS, EXACTLY AS THE FREE FUNCTION TWO CASES UP DOES.**
A receiver decides nothing about who holds a green thread: `await` hands the thread back to the runtime,
so the frame that spells it is the owner and the caller moves the promise in at the call.

⛔ **WHICH IS A CLAIM ABOUT THE DECLARATION SWEEP, because ownership is settled before the body is
parsed.** `bindParameters` asks the swept consume set, so a sweep reading only receiver-less declarations
leaves nobody enrolled and the method's own `await` meets E3141 — a refusal earned by the receiver rather
than by the program. The sweep therefore reads every shape's parameters
(`Parser.sweptParamNamesFor`). `ServiceLoop.dropUnconsumedPayloads` reads the same widened set and still
gets `false` for every message, by a checked reason rather than by that skip: a promise never crosses a
send (E3135 refuses a `Promise` payload at the `spawn`, reading the handler's declared slot type), and
neither of the other two consume doors can fire in a service either.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

type Runner
	static function create() returns Runner
		return Runner{}
	end 'create'

	function finish(consumes p IntPromise) returns Integer
		return await p
	end 'finish'
end 'Runner'

function main() returns ExitCode
	let r = Runner.create()
	let p = async work(6)
	return try r.finish(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.a-local-that-rebinds-a-promise-parameters-name -->
⛔⛔ **A `let p = …` INSIDE THE BODY TAKES THE NAME, SO THE `await` PAST IT CONSUMES THE LOCAL AND NOT THE
PARAMETER.** The declaration sweep matches a consume door's operand against the parameter list BY NAME, so
a rebinding is where the parameter's claim on its own name ends. Attributing the `await` below to the
parameter has the caller move its promise in against a callee that never reclaims it — the green thread
outlives the program and the run aborts **101** with no diagnostic anywhere. The parameter stays the
CALLER's, and `main`'s own scope exit is what drops it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(consumes p IntPromise) returns Integer
	p.cancel()
	let p = async work(5)
	return await p
end 'finish'

function main() returns ExitCode
	let outer = async work(1)
	return try finish(outer) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: async-promise-drop.a-closure-parameters-shadow-ends-at-its-line -->
⭐ **A CLOSURE'S PARAMETERS BIND FOR THE ONE EXPRESSION AFTER `gives`, so the shadow is gone at the next
newline.** `p` on the last line below is the promise parameter again, and its `await` is what enrols this
frame the promise's owner. A shadow that outlived its line would leave nothing enrolled and
`requireConsumedPromiseIsOwned` refuses the body at that very `await` (E3141) — which is the loud half of
what a line column that never cleared would cost; the quiet half is a promise nobody reclaims.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(consumes p IntPromise) returns Integer
	let bump = function(p Integer) gives try p + 1 otherwise panic("out of range")
	let extra = bump(4)
	return try (await p) + extra otherwise panic("out of range")
end 'finish'

function main() returns ExitCode
	let outer = async work(1)
	return try finish(outer) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.error.a-promise-an-enumerated-loop-lends-is-not-awaited -->
A promise that a `for (i, p) in s.enumerated()` binds is the array's, lent for the loop, so an `await` of it is refused: an await takes the promise out of what holds it. A promise leaves an array by `pop`, `remove`, `swapRemove` or `drain`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var s = IntPromiseArray.create(0)
	s.push(async plain(7))
	var total = 0 as Integer
	for (_, p) in s.enumerated() 'each'
		total = try total + (await p) otherwise panic("out of range")
	end 'each'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-promise-an-enumerated-loop-lends-is-not-awaited.maxon:18:30: 'p' is or holds a promise the loop only lends, so it cannot be moved into an 'await': a promise has one owner, which awaits it; walk the array with 'drain()', which hands over each promise, or take them out one at a time with 'pop()'
```

<!-- test: async-promise-drop.error.a-map-iterator-over-promise-values -->
A `Map`'s iterator hands each entry back as a `(key, value)` pair while the map keeps the value, and a map has
no index a slot could name — so a promise value read through it is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseMap = Map with (String, IntPromise)

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var m = IntPromiseMap.create()
	m.upsert("a", value: async plain(9))
	var total = 0 as Integer
	for (_, v) in m 'each'
		total = try total + (await v) otherwise panic("out of range")
	end 'each'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-map-iterator-over-promise-values.maxon:18:30: 'v' is or holds a promise it only borrows from what holds it, so it cannot be moved into an 'await': a promise has one owner, which awaits it; a Map keeps its values and hands none out ('remove(key)' drops the entry with its promise), so keep the promises to await in an array and take them out of it with 'pop()', 'remove(at:)' or a 'drain()' walk
```

<!-- test: async-promise-drop.error.a-for-variable-over-promises-is-refused-with-a-way-to-take-them-out -->
The variable of a plain `for` over an array of promises only borrows each one, so awaiting it moves a promise the array
still owns. There is no parameter to take `consumes`, so the refusal says what a loop can do: walk the array with `drain()`,
which hands over each promise, or take them out one at a time with `pop()`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var s = IntPromiseArray.create(0)
	s.push(async plain(7))
	var total = 0 as Integer
	for p in s 'each'
		total = try total + (await p) otherwise panic("out of range")
	end 'each'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3141: <fragment>:18:30: 'p' is or holds a promise the loop only lends, so it cannot be moved into an 'await': a promise has one owner, which awaits it; walk the array with 'drain()', which hands over each promise, or take them out one at a time with 'pop()'
```

<!-- test: async-promise-drop.error.a-field-awaited-twice-is-refused -->
The first await moves the promise out of the field, so the second `h.p` reads a field that was moved out and is refused (`E3102`) at the second await; it is not a read of an empty slot.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

type Holder
	public var p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	let h = Holder.of(async plain(7))
	let a = await h.p
	let b = await h.p
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: specs/async-promise-drop/async-promise-drop.error.a-field-awaited-twice-is-refused.maxon:22:18: 'h.p' was moved into an 'await' at line 21; assign 'h.p' again before using it
```

<!-- test: async-promise-drop.error.a-field-cancelled-then-awaited-is-refused -->
`cancel` is the other consuming door, and it moves the promise out of the field the same way, so the await behind it reads a field that was moved out and is refused (`E3102`).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

type Holder
	public var p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	let h = Holder.of(async plain(7))
	h.p.cancel()
	return try (await h.p) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: specs/async-promise-drop/async-promise-drop.error.a-field-cancelled-then-awaited-is-refused.maxon:22:22: 'h.p' was moved into a 'cancel' at line 21; assign 'h.p' again before using it
```

<!-- test: async-promise-drop.a-field-rearmed-between-awaits-answers-both -->
**CONTROL.** A field written again between two consumes holds a NEW thread, and the occupant check accepts
what it finds rather than refusing the second await on the strength of the first. The field is `var` here
because that is what a rearm needs; the two cases above keep `let`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

type Holder
	public var p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	var h = Holder.of(async plain(4))
	let a = await h.p
	h.p = async plain(7)
	let b = await h.p
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
11
```

<!-- test: async-promise-drop.a-promise-popped-from-one-container-and-stored-into-another-moves -->
Taking a promise out of one container and storing it into another is a MOVE between two containers: the take empties the source, so exactly one container owns the thread and exactly one holder may reclaim it. The await through the destination answers.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	var b = IntPromiseArray.create(0)
	b.push(a.pop())
	let p = b.pop()
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.error.a-popped-promise-stored-twice -->
A promise popped out of `a` and stored in `b` is `b`'s: the name that popped it has stopped denoting a thread this frame can give away a second time. The refusal is the ordinary use of a moved value (E3102), at the second store and naming the binding.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	let p = a.pop()
	var b = IntPromiseArray.create(0)
	b.push(p)
	var c = IntPromiseArray.create(0)
	c.push(p)
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3102: <fragment>:20:9: use of moved value 'p': its ownership moved to parameter 'value'
```

<!-- test: async-promise-drop.error.a-retired-slot-read-stored -->
Two reads of one slot hold one thread, and the first store empties the slot both of them name — so `q` names
a thread no frame owns any longer. Nothing moved `q` itself, which is why the refusal names the door it was
carried through rather than a move: the sentence an author needs here is that the slot was already consumed
by another read of it. Without the retire's half of the rule this program would compile and leave `b` and `c`
naming one green thread.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	let p = try a.get(0) otherwise panic("has one")
	let q = try a.get(0) otherwise panic("has one")
	var b = IntPromiseArray.create(0)
	b.push(p)
	var c = IntPromiseArray.create(0)
	c.push(q)
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-retired-slot-read-stored.maxon:19:9: 'p' is or holds a promise it only borrows from what holds it, so it cannot be moved into parameter 'value': a promise has one owner, which awaits it; take the promise out of what holds it ('pop()' or 'remove(at:)' of an array, or a 'drain()' walk) instead of reading it through a borrow
```

<!-- test: async-promise-drop.a-popped-promise-stored-in-exclusive-arms-is-owned-once -->
**CONTROL.** Two stores of one popped promise in MUTUALLY EXCLUSIVE arms are each the only store on their own path, so exactly one container ends up owning the thread whichever way the branch goes. The move state must therefore be rewound at the arm boundary rather than carried into the sibling path: a poison that outlives its own edge refuses this program.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function pick() returns bool
	return File.exists(FilePath from "definitely-not-here.txt")
end 'pick'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	let p = a.pop()
	var b = IntPromiseArray.create(0)
	var c = IntPromiseArray.create(0)
	if pick() 'x'
		b.push(p)
	end 'x' else 'y'
		c.push(p)
	end 'y'
	if b.count() == 1 'heldByB'
		let q = b.pop()
		return try (await q) as ExitCode otherwise panic("out of range")
	end 'heldByB'
	let r = try c.pop() otherwise panic("holds it")
	return try (await r) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.error.a-slot-read-stored-in-one-arm-is-spent-past-the-join -->
The other side of the control above: a thread given away on ONE reaching edge is spent past the join, so the
store after the `if` is a use of a name that no longer denotes a thread on every path. That is
`reconcileMovesAtMerge`'s own rule, and the refusal is the ordinary use-after-move.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function pick() returns bool
	return File.exists(FilePath from "definitely-not-here.txt")
end 'pick'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	let p = a.pop()
	var b = IntPromiseArray.create(0)
	var c = IntPromiseArray.create(0)
	if pick() 'x'
		b.push(p)
	end 'x'
	c.push(p)
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3102: <fragment>:26:9: use of moved value 'p': its ownership moved to parameter 'value'
```

<!-- test: async-promise-drop.error.a-popped-promise-stored-inside-a-loop-it-was-popped-outside -->
A store inside a loop runs on every trip, so a promise popped OUTSIDE the loop is moved into `b` on the first trip and the second trip stores a value the first moved: E3102. The cure is to pop the element inside the loop body.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	let p = a.pop()
	var b = IntPromiseArray.create(0)
	var i = 0 as Integer
	while i < 2 'loop'
		b.push(p)
		i = i + 1
	end 'loop'
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3102: <fragment>:20:10: use of moved value 'p': it was moved in an earlier iteration of this loop
```

<!-- test: async-promise-drop.error.a-popped-promise-awaited-inside-a-loop-it-was-popped-outside -->
**CONTROL for the refusal above.** The await twin of the same mistake is caught by a DIFFERENT road and must go on being caught by it: linearity is decided on the IR, where the await is reachable from itself across the back edge without re-passing an `async` that would re-arm the thread. Its sentence names the rule the author broke, so the store door's loop check must not reach this program and displace it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	let p = a.pop()
	var acc = 0 as Integer
	var i = 0 as Integer
	while i < 2 'loop'
		let s = await p
		acc = try acc + s otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3100: <fragment>:20:17: this promise has already been awaited: 'await' is linear — a promise is awaited exactly once, because the awaited thunk hands its result over and a second await would release it twice
```

<!-- test: async-promise-drop.error.a-retired-slot-read-awaited -->
The await spelling of the case above, and the one that fixes its sentence: the first await empties the slot
both reads name, so the second names a thread no frame owns. It is not a move — nothing moved `q` — and the
refusal must say what actually happened, which is that the slot was consumed by another read of it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	let p = try a.get(0) otherwise panic("has one")
	let q = try a.get(0) otherwise panic("has one")
	let first = await p
	let second = await q
	return try (first + second) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-retired-slot-read-awaited.maxon:18:20: 'p' is or holds a promise it only borrows from what holds it, so it cannot be moved into an 'await': a promise has one owner, which awaits it; take the promise out of what holds it ('pop()' or 'remove(at:)' of an array, or a 'drain()' walk) instead of reading it through a borrow
```

<!-- test: async-promise-drop.error.a-slot-read-given-away-in-a-while-condition -->
A `while` CONDITION runs on every trip exactly as its body does, so giving a slot read away inside one
moves it on every trip — passing a promise to a callee that awaits it is a move, and the second trip would
hand over a thread the first already gave up. That second trip is E3102.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function takes(consumes p IntPromise) returns bool
	let v = await p
	return v > 0
end 'takes'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	let p = a.pop()
	while takes(p) 'loop'
		_ = File.exists(FilePath from "noyield.txt")
	end 'loop'
	return 0 as ExitCode
end 'main'
```
```maxoncstderr
error E3102: <fragment>:22:14: use of moved value 'p': it was moved in an earlier iteration of this loop
```

<!-- test: async-promise-drop.error.a-popped-promise-awaited-inside-a-nested-loop-it-was-popped-outside -->
A promise popped in the OUTER loop's body and awaited in the INNER loop is spent by the inner loop's first trip, so the inner loop's back edge is the refusal, exactly as for a promise popped outside every loop.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	a.push(async plain(8))
	var acc = 0 as Integer
	var i = 0 as Integer
	while i < 2 'outer'
		let p = try a.pop() otherwise panic("in range")
		var j = 0 as Integer
		while j < 2 'inner'
			acc = try acc + (await p) otherwise panic("out of range")
			j = j + 1
		end 'inner'
		i = try i + 1 otherwise panic("out of range")
	end 'outer'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3100: <fragment>:23:27: this promise has already been awaited: 'await' is linear — a promise is awaited exactly once, because the awaited thunk hands its result over and a second await would release it twice
```

<!-- test: async-promise-drop.error.a-popped-promise-stored-inside-a-nested-loop-it-was-popped-outside -->
The store twin of the case above: the inner loop stores the outer body's popped promise on every trip, so its second trip stores a value the first moved.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	a.push(async plain(8))
	var b = IntPromiseArray.create(0)
	var i = 0 as Integer
	while i < 2 'outer'
		let p = try a.pop() otherwise panic("in range")
		var j = 0 as Integer
		while j < 2 'inner'
			b.push(p)
			j = j + 1
		end 'inner'
		i = i + 1
	end 'outer'
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:23:11: use of moved value 'p': it was moved in an earlier iteration of this loop
```

<!-- test: async-promise-drop.error.a-get-read-inside-a-loop-is-not-awaited -->
A `get(0)` INSIDE the loop is a fresh read on every trip, and each read lends the promise the array still holds, so the await of it is refused (E3141) at the await.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	var acc = 0 as Integer
	var i = 0 as Integer
	while i < 2 'loop'
		let p = try a.get(0) otherwise panic("has one")
		acc = try acc + (await p) otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-get-read-inside-a-loop-is-not-awaited.maxon:20:26: 'p' is or holds a promise it only borrows from what holds it, so it cannot be moved into an 'await': a promise has one owner, which awaits it; take the promise out of what holds it ('pop()' or 'remove(at:)' of an array, or a 'drain()' walk) instead of reading it through a borrow
```

<!-- test: async-promise-drop.error.a-get-read-inside-a-loop-is-not-stored -->
The store twin of the case above: each trip's `get(0)` lends the promise the array still holds, so moving it into `b` is refused (E3901) at the store, which names the doors that take a promise out.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(7))
	var b = IntPromiseArray.create(0)
	var i = 0 as Integer
	while i < 2 'loop'
		b.push(try a.get(0) otherwise panic("has one"))
		i = i + 1
	end 'loop'
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3901: <fragment>:19:16: 'get' returns a place it borrows from its arguments, not a value of its own, so it cannot be moved into parameter 'value'; 'Promise with Integer' cannot be copied ('Promise with Integer' owns a coroutine, which exactly one owner awaits), so take it out with remove, swapRemove, pop or drain, or keep it in a Slots and take it
```

<!-- test: async-promise-drop.error.a-field-awaited-every-iteration-is-refused -->
A field read inside the loop is a fresh read of the same field on every trip: the first trip's await moves the promise out of it, so the second trip's await reads a field that was moved out (E3102, moved in an earlier iteration).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

type Holder
	public var p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	let h = Holder.of(async plain(7))
	var acc = 0 as Integer
	var i = 0 as Integer
	while i < 2 'loop'
		acc = try acc + (await h.p) otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: specs/async-promise-drop/async-promise-drop.error.a-field-awaited-every-iteration-is-refused.maxon:24:28: 'h.p' was moved into an 'await' at line 24; assign 'h.p' again before using it
```

<!-- test: async-promise-drop.error.a-field-stored-every-iteration-is-refused -->
The store twin of the case above: the second trip stores a field that the first trip moved out (E3102, moved in an earlier iteration).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

type Holder
	public var p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	let h = Holder.of(async plain(7))
	var b = IntPromiseArray.create(0)
	var i = 0 as Integer
	while i < 2 'loop'
		b.push(h.p)
		i = i + 1
	end 'loop'
	return try b.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: specs/async-promise-drop/async-promise-drop.error.a-field-stored-every-iteration-is-refused.maxon:26:12: 'h.p' was moved into parameter 'value' at line 26; assign 'h.p' again before using it
```

<!-- test: async-promise-drop.a-slot-rearmed-between-takes-in-a-loop-answers-every-trip -->
**CONTROL for the four refusals above.** A slot written again between two takes holds a NEW thread, so a loop that awaits what it pops from an array and a field, and re-arms each before the next trip, answers every trip: (1 + 10) + (1 + 10) + (2 + 10) = 34.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

type Holder
	public var p as IntPromise

	static function of(consumes p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async plain(1))
	var h = Holder.of(async plain(10))
	var acc = 0 as Integer
	var i = 0 as Integer
	while i < 3 'loop'
		let p = try a.pop() otherwise panic("has one")
		acc = try acc + (await p) otherwise panic("out of range")
		let next = 1 + i
		a.push(async plain(next))
		acc = try acc + (await h.p) otherwise panic("out of range")
		h.p = async plain(10)
		i = i + 1
	end 'loop'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
34
```

<!-- test: async-promise-drop.a-distinct-promise-taken-on-every-nested-iteration-answers-every-trip -->
**CONTROL.** A nested loop whose inner body takes a DIFFERENT promise on every trip, awaits one taken from the front and hands another, taken from the back, on, moves every thread exactly once: 7 + 8 + 9 + 10 awaited, four more handed to `b`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function plain(n Integer) returns Integer
	_ = File.exists(FilePath from "noyield.txt")
	return n
end 'plain'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	var seed = 0 as Integer
	while seed < 8 'fill'
		let value = 7 + seed
		a.push(async plain(value))
		seed = seed + 1
	end 'fill'
	var b = IntPromiseArray.create(0)
	var acc = 0 as Integer
	var i = 0 as Integer
	while i < 2 'outer'
		var j = 0 as Integer
		while j < 2 'inner'
			let p = try a.remove(0) otherwise panic("in range")
			acc = try acc + (await p) otherwise panic("out of range")
			let q = try a.pop() otherwise panic("in range")
			b.push(q)
			j = j + 1
		end 'inner'
		i = try i + 1 otherwise panic("out of range")
	end 'outer'
	return try (acc + (b.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
38
```

<!-- test: async-promise-drop.a-returned-spawn-is-the-callers-to-await -->
⭐⭐ **A `return` HANDS THE GREEN THREAD TO THE CALLER, SO THE CALLEE'S EXIT MUST NOT DROP IT.** The spawn is
the callee's pending temporary until the `return` moves it out, exactly as a returned heap value leaves the
frame's drop sets; the caller adopts the call's result as the thread's one owner. Without the move the callee
would cancel the thread it was handing back, and the caller's `await` would wait on a thread that never runs:
**exit 2**, the deadlock's fatal error and the stack of each green thread.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function start() returns IntPromise
	return async work(1)
end 'start'

function main() returns ExitCode
	let p = start()
	print("{await p}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: async-promise-drop.a-returned-binding-is-the-callers-to-await -->
The same hand-over from a BOUND spawn: the binding owes a scope-exit drop, and the `return` moves the thread
out of the frame's owned bindings rather than dropping it behind the value it returns.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function start() returns IntPromise
	let p = async work(1)
	return p
end 'start'

function main() returns ExitCode
	let p = start()
	print("{await p}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: async-promise-drop.a-returned-spawn-dropped-by-the-caller -->
A returned promise the caller never awaits is the CALLER's to drop: its binding's scope exit renounces the
thread, and the green-thread live count balances to zero. Were the callee to drop it too, the thread would be
reclaimed twice and the run would abort **75**.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function start() returns IntPromise
	return async work(1)
end 'start'

function run(awaitIt bool) returns Integer
	let p = start()
	if awaitIt 'wait'
		return await p
	end 'wait'
	p.cancel()
	return 2
end 'run'

function main() returns ExitCode
	print("{run(false)}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: async-promise-drop.a-returned-spawn-cancelled-by-the-caller -->
`cancel` on a returned promise reclaims the thread the caller owns, once.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function start() returns IntPromise
	return async work(1)
end 'start'

function run(awaitIt bool) returns Integer
	let p = start()
	if awaitIt 'wait'
		return await p
	end 'wait'
	p.cancel()
	return 2
end 'run'

function main() returns ExitCode
	print("{run(false)}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: async-promise-drop.a-promise-parameter-returned-passes-through -->
⭐⭐ **A CALLEE THAT RETURNS ITS PROMISE PARAMETER OWNS IT, so the caller MOVES the promise in and adopts it
back as the call's result.** A `return` is a consume door exactly as `await` and `cancel` are: the frame that
hands the thread on must be the frame that owns it. Left borrowed, the caller kept its own spawn pending AND
adopted the result — two owners of one thread — and the drain at the end of the call's statement cancelled
the thread the caller then awaited: the deadlock, **exit 2**.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function pass(consumes q IntPromise) returns IntPromise
	return q
end 'pass'

function main() returns ExitCode
	let p = pass(async work(1))
	print("{await p}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: async-promise-drop.a-promise-parameter-returned-in-parentheses-passes-through -->
Parentheses do not change what a `return` hands back: `return (q)` is the same door as `return q`, read with
the parentheses stripped exactly as a struct-field store's value is.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function pass(consumes q IntPromise) returns IntPromise
	return (q)
end 'pass'

function main() returns ExitCode
	let p = pass(async work(1))
	print("{await p}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: async-promise-drop.a-peeked-promise-argument-stays-with-the-caller -->
<!-- procs: 1 -->
⭐⭐ **A CALLER MOVES A PROMISE ARGUMENT IN EXACTLY WHERE THE CALLEE OWNS IT.** `finish` awaits `q`, so it owns
`q`; it only peeks `p`, so `p` stays the caller's, and the caller's later `await p` is legal. The caller and the
callee answer "does the callee take this one?" off one predicate over the swept facts. A caller that moved
every promise argument of a callee that consumes ANY parameter would refuse this program at `await p` with
E3102 and leak its sibling below. On one processor the peek reads `p` before `main` has parked, so it answers
`false` and `r` is 11.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(p IntPromise, consumes q IntPromise) returns Integer
	let ran = 1 if p.isComplete() else 0
	return try (await q) + ran otherwise panic("out of range")
end 'finish'

function main() returns ExitCode
	let p = async work(1)
	let q = async work(10)
	let r = finish(p, q: q)
	print("{r} {await p}\n")
	return 0
end 'main'
```
```stdout
11 2
```
```exitcode
0
```

<!-- test: async-promise-drop.a-peeked-promise-argument-is-dropped-by-the-caller -->
<!-- procs: 1 -->
The same peeked argument left to the caller's scope exit: the caller still owns it, so the caller drops it.
Were it moved into a callee that did not own it, nobody would drop it and the run would abort **75**.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(p IntPromise, consumes q IntPromise) returns Integer
	let ran = 1 if p.isComplete() else 0
	return try (await q) + ran otherwise panic("out of range")
end 'finish'

function main() returns ExitCode
	let p = async work(1)
	let q = async work(10)
	print("{finish(p, q: q)}\n")
	p.cancel()
	return 0
end 'main'
```
```stdout
11
```
```exitcode
0
```

<!-- test: async-promise-drop.error.a-ternary-of-promise-parameters-is-returned -->
⭐⭐ **A `return` IS A CONSUME DOOR, SO IT ASKS THE OWNERSHIP QUESTION EVERY OTHER DOOR ASKS.** A ternary over
two promises is a merge, and a merge has no owner — `await` and `cancel` refuse the same value with this same
E3141. Handed back, the caller would adopt a thread its own spawn still owned: the statement's drain would
cancel it and the caller's `await` would never return, the deadlock, **exit 2**.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function pick(a IntPromise, b IntPromise, c bool) returns IntPromise
	return a if c else b
end 'pick'

function main() returns ExitCode
	let p = pick(async work(1), b: async work(10), c: true)
	print("{await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-ternary-of-promise-parameters-is-returned.maxon:12:2: a promise cannot be borrowed through 'return': it owns a green thread, and a green thread has exactly one owner — so reading one out of the thing that holds it MOVES it. No frame owns this one: either the slot it was read from has already been consumed by another read of it, or it reached here through a branch or loop join — and a merge has no single slot to empty, because the paths can name different ones. Consume each read once, and do it before the paths join
```

<!-- test: async-promise-drop.error.a-ternary-of-owned-promises-is-returned -->
The same merge over two spawns this frame owns: each binding keeps its own drop, so the merged value has no
owner to hand back. Returned, the frame's exit would drop both spawns — the returned one included — and the
caller would await a cancelled thread, the deadlock, **exit 2**.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function pick(c bool) returns IntPromise
	let a = async work(1)
	let b = async work(10)
	return a if c else b
end 'pick'

function main() returns ExitCode
	let p = pick(true)
	print("{await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-ternary-of-owned-promises-is-returned.maxon:14:2: a promise cannot be borrowed through 'return': it owns a green thread, and a green thread has exactly one owner — so reading one out of the thing that holds it MOVES it. No frame owns this one: either the slot it was read from has already been consumed by another read of it, or it reached here through a branch or loop join — and a merge has no single slot to empty, because the paths can name different ones. Consume each read once, and do it before the paths join
```

<!-- test: async-promise-drop.error.an-alias-of-a-promise-parameter-is-returned -->
A `let` alias of a promise parameter names the parameter's thread without owning it, and the declaration sweep
reads a hand-back only off the parameter's own name — the rule `await` follows too. So returning the alias
is refused: handed back, the caller would adopt a second owner of the thread its own spawn still owns, and
its `await` would never return, the deadlock, **exit 2**.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function pass(q IntPromise) returns IntPromise
	let r = q
	return r
end 'pass'

function main() returns ExitCode
	let p = pass(async work(1))
	print("{await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.an-alias-of-a-promise-parameter-is-returned.maxon:12:10: 'q' is or holds a promise this function only borrows, so it cannot be moved into variable 'r': a promise has one owner, which awaits it; take the parameter 'consumes' to own the promise
```

<!-- test: async-promise-drop.an-awaited-parenthesized-parameter-is-owned -->
Parentheses do not change what an `await` consumes: `await (p)` is the same door as `await p`, and the
declaration sweep reads its operand with the parentheses stripped, by the one rule the `return` door and a
struct-field store use. Read without stripping, the parameter would not be enrolled as the callee's, and
this legal program would be refused with E3141 at its own `await`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(consumes p IntPromise) returns Integer
	return await (p)
end 'finish'

function main() returns ExitCode
	let p = async work(6)
	return try finish(p) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: async-promise-drop.an-async-callee-awaits-the-promise-it-is-handed -->
A promise handed to an `async` call is handed exactly as an ordinary call hands it: the coroutine's `finish`
awaits `q`, so it owns the thread and the caller has stopped naming it. The caller's scope exit must not drop
the thread the coroutine reclaimed, and the coroutine must not leave it for nobody to reclaim.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(consumes q IntPromise) returns Integer
	return try (await q) + 1 otherwise panic("out of range")
end 'finish'

function main() returns ExitCode
	let p = async work(1)
	let r = async finish(p)
	print("{await r}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: async-promise-drop.an-async-callee-dropped-before-it-runs-releases-the-promise-it-was-handed -->
<!-- procs: 1 -->
The coroutine owns the thread it was handed, so a coroutine that is dropped before it ever runs must release
that thread itself: nobody else names it. On one processor `main` never yields, so neither thread starts.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(consumes q IntPromise) returns Integer
	return try (await q) + 1 otherwise panic("out of range")
end 'finish'

function main() returns ExitCode
	let p = async work(1)
	let f = async finish(p)
	f.cancel()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: async-promise-drop.a-promise-handed-to-peeking-parameters-of-an-async-call -->
A parameter that only reads a promise is lent it: `r` is tied to this frame and `p` and `q` are not awaited before it is,
so the coroutine never reads a thread that its owner has reclaimed.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function watch(p IntPromise, q IntPromise, n Integer) returns Integer
	if p.isComplete() or q.isComplete() 'finished'
		Scheduler.yield()
	end 'finished'
	return n
end 'watch'

function main() returns ExitCode
	let p = async work(1)
	let q = async work(2)
	let r = async watch(p, q: q, n: 5)
	print("{await r} {await p} {await q}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 2 3
```

<!-- test: async-promise-drop.error.one-promise-handed-to-two-awaiting-parameters-of-an-async-call -->
Both parameters would reclaim the one thread, so exactly one of them may be handed it. The second argument
names a promise the first already gave away, which is the ordinary use-after-move.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function both(consumes p IntPromise, consumes q IntPromise) returns Integer
	return try (await q) + (await p) otherwise panic("out of range")
end 'both'

function main() returns ExitCode
	let p = async work(1)
	let r = async both(p, q: p)
	print("{await r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:27: use of moved value 'p': its ownership moved to parameter 'p'
```

<!-- test: async-promise-drop.error.one-promise-handed-to-two-awaiting-parameters-of-a-call -->
The ordinary call refuses the same program for the same reason: the callee would await the one thread twice.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function both(consumes p IntPromise, consumes q IntPromise) returns Integer
	return try (await q) + (await p) otherwise panic("out of range")
end 'both'

function main() returns ExitCode
	let p = async work(1)
	let r = both(p, q: p)
	print("{r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:17:21: use of moved value 'p': its ownership moved to parameter 'p'
```

<!-- test: async-promise-drop.error.one-promise-handed-to-an-awaiting-and-a-peeking-parameter-of-an-async-call -->
The awaiting parameter reclaims the thread the peeking parameter still names, so a read through the second
name can land on a reclaimed thread. The one promise may be handed to one parameter that takes it, and to no other.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function finish(p IntPromise, consumes q IntPromise) returns Integer
	let ran = 1 if p.isComplete() else 0
	return try (await q) + ran otherwise panic("out of range")
end 'finish'

function main() returns ExitCode
	let p = async work(1)
	let r = async finish(p, q: p)
	print("{await r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/async-promise-drop/async-promise-drop.error.one-promise-handed-to-an-awaiting-and-a-peeking-parameter-of-an-async-call.maxon:18:29: 'p' is passed at two arguments of this call, and a value that cannot be copied has one name; pass it once
```

<!-- test: async-promise-drop.error.one-promise-popped-from-an-array-handed-to-two-awaiting-parameters-of-an-async-call -->
A promise popped out of a container is bound to a name like any other, and handing that name to two parameters that take it is refused at the second argument, naming the binding.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function both(consumes p IntPromise, consumes q IntPromise) returns Integer
	return try (await q) + (await p) otherwise panic("out of range")
end 'both'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async work(1))
	let p = a.pop()
	let r = async both(p, q: p)
	print("{await r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:21:27: use of moved value 'p': its ownership moved to parameter 'p'
```

<!-- test: async-promise-drop.error.a-coroutine-that-reads-a-promise-can-outlive-the-frame-that-owns-it -->
`launch` ends while `watch` is still running, and `main` then awaits `p`, which reclaims the thread — and a
later spawn reuses its record. `watch` would read `p` through a name for a thread that is no longer `p`'s, and
answer for another coroutine's thread. So the coroutine is lent the promise, and `launch` may not end before it awaits `r`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function slow(n Integer) returns Integer
	for _ in 0 upto 20 'spin'
		Scheduler.yield()
	end 'spin'
	return n
end 'slow'

function watch(p IntPromise) returns Integer
	for _ in 0 upto 5 'spin'
		Scheduler.yield()
	end 'spin'
	let done = 1 if p.isComplete() else 0
	print("watch saw {done}\n")
	return done
end 'watch'

function launch(p IntPromise) returns bool
	let r = async watch(p)
	Scheduler.yield()
	return r.isComplete()
end 'launch'

function main() returns ExitCode
	let p = async work(1)
	_ = launch(p)
	let v = await p
	let q = async slow(7)
	print("{v} {await q}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/async-promise-drop/async-promise-drop.error.a-coroutine-that-reads-a-promise-can-outlive-the-frame-that-owns-it.maxon:30:2: this exit leaves 'r' neither awaited nor cancelled, and the coroutine of the `async` call at 28:10 still holds the data it was given: `await r` or call `r.cancel()` before this exit
```

<!-- test: async-promise-drop.error.a-record-holding-a-promise-handed-to-a-peeking-coroutine -->
A record that holds a promise is a promise's holder: the coroutine reads the field after the caller has
awaited it out of the record, and the slot is empty.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Holder
	public var p as IntPromise

	static function of(p IntPromise) returns Holder
		return Holder{p: p}
	end 'of'
end 'Holder'

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function slow(n Integer) returns Integer
	for _ in 0 upto 20 'spin'
		Scheduler.yield()
	end 'spin'
	return n
end 'slow'

function watch(h Holder) returns Integer
	for _ in 0 upto 5 'spin'
		Scheduler.yield()
	end 'spin'
	let done = 1 if h.p.isComplete() else 0
	print("watch saw {done}\n")
	return done
end 'watch'

function launch(h Holder) returns bool
	let r = async watch(h)
	Scheduler.yield()
	return r.isComplete()
end 'launch'

function main() returns ExitCode
	var h = Holder.of(async work(1))
	_ = launch(h)
	let v = await h.p
	let q = async slow(7)
	print("{v} {await q}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-record-holding-a-promise-handed-to-a-peeking-coroutine.maxon:10:20: 'p' is or holds a promise this function only borrows, so it cannot be moved into field 'p': a promise has one owner, which awaits it; take the parameter 'consumes' to own the promise
```

<!-- test: async-promise-drop.error.an-array-of-promises-handed-to-a-peeking-coroutine -->
The same hazard through an array: the coroutine holds the array of promises it was given, so the frame that started it may not leave with the coroutine neither awaited nor cancelled, whatever the caller later takes out of the array.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function slow(n Integer) returns Integer
	for _ in 0 upto 20 'spin'
		Scheduler.yield()
	end 'spin'
	return n
end 'slow'

function watch(a IntPromiseArray) returns Integer
	for _ in 0 upto 5 'spin'
		Scheduler.yield()
	end 'spin'
	let p = try a.get(0) otherwise panic("none")
	let done = 1 if p.isComplete() else 0
	print("watch saw {done}\n")
	return done
end 'watch'

function launch(a IntPromiseArray) returns bool
	let r = async watch(a)
	Scheduler.yield()
	return r.isComplete()
end 'launch'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async work(1))
	_ = launch(a)
	let p = a.pop()
	let v = await p
	let q = async slow(7)
	print("{v} {await q}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: <fragment>:33:2: this exit leaves 'r' neither awaited nor cancelled, and the coroutine of the `async` call at 31:10 still holds the data it was given: `await r` or call `r.cancel()` before this exit
```

<!-- test: async-promise-drop.error.an-undeclared-async-callee-is-undefined-not-a-borrowed-promise -->
A callee nothing declares has no parameters to take a promise, so the call is refused for what it is.
```maxon
typealias Integer = int(i64.min to i64.max)

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	let p = async work(1)
	let r = async nosuch(p)
	print("{await r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3004: <fragment>:11:16: call to undefined function 'nosuch'
```

<!-- test: async-promise-drop.error.the-moved-name-written-at-the-first-argument-is-the-name-reported -->
The refusal names the binding the author wrote at the argument it points at: `let z = x` moved the promise to `z`, so `x` at the first argument is a use of a moved value.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function both(consumes p IntPromise, consumes q IntPromise) returns Integer
	return try (await q) + (await p) otherwise panic("out of range")
end 'both'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async work(1))
	let x = a.pop()
	let z = x
	let r = async both(x, q: z)
	print("{await r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:22:21: use of moved value 'x': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: async-promise-drop.error.the-moved-name-written-at-the-second-argument-is-the-name-reported -->
The same promise under the other order: the second argument spells the name that was moved away (`let z = x`), and that is the name reported.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function both(consumes p IntPromise, consumes q IntPromise) returns Integer
	return try (await q) + (await p) otherwise panic("out of range")
end 'both'

function main() returns ExitCode
	var a = IntPromiseArray.create(0)
	a.push(async work(1))
	let x = a.pop()
	let z = x
	let r = async both(z, q: x)
	print("{await r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:22:27: use of moved value 'x': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: async-promise-drop.an-async-call-moves-a-promise-into-the-coroutine-that-awaits-it -->
`relay` awaits the promise, so the coroutine owns it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function relay(consumes p IntPromise, n Integer) returns Integer
	return try (await p) + n otherwise panic("out of range")
end 'relay'

function main() returns ExitCode
	let p = async work(1)
	let r = async relay(p, n: 1)
	let v = await r
	print("{v}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: async-promise-drop.error.a-record-holding-a-promise-and-an-os-handle-handed-to-a-peeking-coroutine -->
Whether a graph reaches a promise does not depend on what else it holds: the record also holds a union whose
payload is a socket, which no copy can duplicate, and the coroutine still reads a promise the caller awaits
out of the record.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

union Link
	none
	open(client TcpClient)
end 'Link'

type Holder
	public var p as IntPromise
	public var link as Link

	static function of(p IntPromise) returns Holder
		return Holder{p: p, link: Link.none}
	end 'of'
end 'Holder'

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function slow(n Integer) returns Integer
	for _ in 0 upto 20 'spin'
		Scheduler.yield()
	end 'spin'
	return n
end 'slow'

function watch(h Holder) returns Integer
	for _ in 0 upto 5 'spin'
		Scheduler.yield()
	end 'spin'
	let done = 1 if h.p.isComplete() else 0
	print("watch saw {done}\n")
	return done
end 'watch'

function launch(h Holder) returns bool
	let r = async watch(h)
	Scheduler.yield()
	return r.isComplete()
end 'launch'

function main() returns ExitCode
	var h = Holder.of(async work(1))
	_ = launch(h)
	let v = await h.p
	let q = async slow(7)
	print("{v} {await q}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-record-holding-a-promise-and-an-os-handle-handed-to-a-peeking-coroutine.maxon:16:20: 'p' is or holds a promise this function only borrows, so it cannot be moved into field 'p': a promise has one owner, which awaits it; take the parameter 'consumes' to own the promise
```

<!-- test: async-promise-drop.a-tuple-literal-holding-a-spawn-pushed-into-an-array -->
A tuple is stored in a container as the one record it was built as: the array takes ownership of the promise the
tuple holds, so the tuple is not copied and its original dropped (which would reclaim the green thread the array
still names). The promise pops out with its tuple and is awaited.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias Pair = (Integer, IntPromise)

typealias PairArray = Array with Pair

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	var held = PairArray.create(0)
	held.push((1, async work(1)))
	let (tag, p) = held.pop()
	let v = await p
	print("{tag} {v}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: async-promise-drop.a-tuple-variable-holding-a-spawn-pushed-into-an-array -->
A tuple held by a binding moves into the array with its promise: the array owns the one record, and awaiting the
promise out of it is the only consumption.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias Pair = (Integer, IntPromise)

typealias PairArray = Array with Pair

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function entryFor(n Integer) returns Pair
	return (n, async work(n))
end 'entryFor'

function main() returns ExitCode
	var held = PairArray.create(0)
	let entry = entryFor(2)
	held.push(entry)
	let (tag, p) = held.pop()
	let v = await p
	print("{tag} {v}\n")
	return 0
end 'main'
```
```stdout
2 3
```
```exitcode
0
```

<!-- test: async-promise-drop.a-tuple-holding-a-spawn-set-at-an-index -->
A `set` stores the new tuple with its promise and drops the one it replaces, whose green thread is reclaimed
exactly once.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias Pair = (Integer, IntPromise)

typealias PairArray = Array with Pair

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	var held = PairArray.create(0)
	held.push((1, async work(1)))
	held.set(0, value: (5, async work(5)))
	let (tag, p) = held.pop()
	let v = await p
	print("{tag} {v}\n")
	return 0
end 'main'
```
```stdout
5 6
```
```exitcode
0
```

<!-- test: async-promise-drop.a-map-value-that-is-a-tuple-holding-a-spawn -->
A `Map` value that is a tuple holding a promise is stored as the one record too; the map releases it, and its
thread, when the key is replaced, removed, or the map goes out of scope un-awaited. A map hands a value back
only by a borrow, which a promise refuses (E3141), so the case observes the count.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias Pair = (Integer, IntPromise)

typealias PairMap = Map with (String, Pair)

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	var m = PairMap.create()
	m.upsert("a", value: (3, async work(3)))
	m.upsert("b", value: (4, async work(4)))
	m.upsert("a", value: (5, async work(5)))
	let removed = m.remove("b")
	print("{m.count()} {removed}\n")
	return 0
end 'main'
```
```stdout
1 true
```
```exitcode
0
```

<!-- test: async-promise-drop.a-tuple-holding-two-spawns-pushed-into-an-array -->
Both promises of a tuple stay with the one record in the array, and each is awaited once.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias Twin = (IntPromise, IntPromise)

typealias TwinArray = Array with Twin

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function main() returns ExitCode
	var held = TwinArray.create(0)
	held.push((async work(1), async work(10)))
	let (a, b) = held.pop()
	let x = await a
	let y = await b
	print("{x} {y}\n")
	return 0
end 'main'
```
```stdout
2 11
```
```exitcode
0
```

<!-- test: async-promise-drop.a-promise-handed-over-on-one-branch-is-released-on-the-other -->
One branch hands the promise to the function that takes it and the other leaves it; each path releases it exactly once.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function peekBack(consumes p IntPromise, v Integer) returns IntPromise
	print("{v}\n")
	return p
end 'peekBack'

function peekText(_ IntPromise, v String) returns Integer
	return v.count() as Integer
end 'peekText'

function decide(x Integer) returns bool
	return x > 3
end 'decide'

function run(x Integer)
	let p = async work(x)
	if decide(x) 'taken'
		let r = peekBack(p, v: x)
		print("taken {await r}\n")
	end 'taken' else 'kept'
		p.cancel()
	end 'kept'
end 'run'

function borrow(x Integer)
	let p = async work(x)
	if decide(x) 'read'
		let n = peekText(p, v: "abc")
		print("read {n}\n")
	end 'read'
	print("awaited {await p}\n")
end 'borrow'

function main() returns ExitCode
	run(5)
	run(1)
	borrow(5)
	borrow(1)
	return 0
end 'main'
```
```stdout
5
taken 6
read 3
awaited 6
awaited 2
```

<!-- test: async-promise-drop.a-promise-reassigned-on-one-branch-and-read-by-the-other-is-awaited-after-the-join -->
A promise reassigned on one branch and handed to the function that only reads it on the other is owned by the caller after the join and awaited once.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function peekText(_ IntPromise, v String) returns Integer
	return v.count() as Integer
end 'peekText'

function decide(x Integer) returns bool
	return x > 3
end 'decide'

function joinReassignedAndHandedOver(x Integer) returns Integer
	var p = async work(x)
	if decide(x) 'rearm'
		p.cancel()
		p = async work(try x * 10 otherwise panic("out of range"))
	end 'rearm' else 'read'
		print("read {peekText(p, v: "ab")}\n")
	end 'read'
	return await p
end 'joinReassignedAndHandedOver'

function main() returns ExitCode
	print("{joinReassignedAndHandedOver(5)} {joinReassignedAndHandedOver(1)}\n")
	return 0
end 'main'
```
```stdout
read 2
51 2
```

<!-- test: async-promise-drop.error.a-promise-given-away-in-every-iteration-of-a-loop-is-used-after-its-move -->
Handing a promise declared outside a loop to a callee that takes it, on every iteration, reads it again after the first iteration moved it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function keep(consumes p IntPromise, v Integer) returns IntPromise
	print("{v}\n")
	return p
end 'keep'

function main() returns ExitCode
	let p = async work(1)
	var i = 0 as Integer
	while i < 2 'loop'
		let q = keep(p, v: i)
		print("{await q}\n")
		i = i + 1
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:20:16: use of moved value 'p': it was moved in an earlier iteration of this loop
```

<!-- test: async-promise-drop.error.a-promise-given-away-inside-a-loop-that-may-not-run-is-refused -->
A promise declared outside a loop and handed to a callee that takes it inside the loop is still held on the path where the loop does not run, so the way out that path takes drops it and is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function keep(consumes p IntPromise, v Integer) returns IntPromise
	print("{v}\n")
	return p
end 'keep'

function main() returns ExitCode
	let p = async work(1)
	let i = 0 as Integer
	while i < 2 'loop'
		let q = keep(p, v: i)
		print("{await q}\n")
		break
	end 'loop'
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/async-promise-drop/async-promise-drop.error.a-promise-given-away-inside-a-loop-that-may-not-run-is-refused.maxon:24:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p`, call `p.cancel()`, store it or return it
```

<!-- test: async-promise-drop.error.an-alias-of-a-promise-given-away-cannot-be-awaited -->
After a promise is handed to a callee that takes it, an alias bound before the call no longer owns it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return try n + 1 otherwise panic("out of range")
end 'work'

function keep(consumes p IntPromise, v Integer) returns IntPromise
	print("{v}\n")
	return p
end 'keep'

function main() returns ExitCode
	let p = async work(1)
	let q = p
	let r = keep(p, v: 5)
	print("{await q}\n")
	print("{await r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/async-promise-drop/async-promise-drop.error.an-alias-of-a-promise-given-away-cannot-be-awaited.maxon:19:15: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: async-promise-drop.a-promise-that-a-record-holds-is-taken-through-a-match-a-cast-or-a-try -->
A match, a cast and a `try` each give the one promise that they take out of a record this function owns, which is returned, passed to a parameter that consumes it or bound, and awaited.
```maxon
typealias Integer = int(i64.min to i64.max)
typealias P = Promise with Integer

enum Missing implements Error
	gone
end 'Missing'

function work(n Integer) returns Integer
	Scheduler.yield()
	return n
end 'work'

type H
	export var first as P
	export var second as P

	static function make() returns Self
		return Self{first: async work(1), second: async work(2)}
	end 'make'
end 'H'

function pick(consumes p P) returns P throws Missing
	return p
end 'pick'

function byMatch(c bool) returns P
	var h = H.make()
	return match c 'm'
		true gives h.first
		false gives h.second
	end 'm'
end 'byMatch'

function byCast(c bool) returns P
	var h = H.make()
	return (h.first if c else h.second) as P
end 'byCast'

function byTry() returns P
	var h = H.make()
	return try pick(h.first) otherwise h.second
end 'byTry'

function take(consumes p P, mutates other H) returns Integer
	other = H.make()
	return await p
end 'take'

function beside(c bool) returns Integer
	var h = H.make()
	var k = H.make()
	return take(h.first if c else h.second, other: k)
end 'beside'

function kept(c bool) returns Integer
	var h = H.make()
	let held = match c 'm'
		true gives h.first
		false gives h.second
	end 'm'
	return await held
end 'kept'

function main() returns ExitCode
	print("{await byMatch(true)} {await byCast(false)} {await byTry()} {beside(true)} {kept(false)}")
	return 0
end 'main'
```
```stdout
1 2 1 1 2
```

<!-- test: async-promise-drop.error.a-ternary-of-the-promises-a-record-holds-is-returned -->
A conditional of the same two promises is refused where it is returned.
```maxon
typealias Integer = int(i64.min to i64.max)
typealias P = Promise with Integer

function work(n Integer) returns Integer
	Scheduler.yield()
	return n
end 'work'

type H
	export var first as P
	export var second as P

	static function make() returns Self
		return Self{first: async work(1), second: async work(2)}
	end 'make'
end 'H'

function byConditional(c bool) returns P
	var h = H.make()
	return h.first if c else h.second
end 'byConditional'

function main() returns ExitCode
	print("{await byConditional(true)}")
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/async-promise-drop/async-promise-drop.error.a-ternary-of-the-promises-a-record-holds-is-returned.maxon:21:2: a promise cannot be borrowed through 'return': it owns a green thread, and a green thread has exactly one owner — so reading one out of the thing that holds it MOVES it. No frame owns this one: either the slot it was read from has already been consumed by another read of it, or it reached here through a branch or loop join — and a merge has no single slot to empty, because the paths can name different ones. Consume each read once, and do it before the paths join
```
