---
feature: debuggee-sampler
status: experimental
keywords: [Sampler, SampledProcess, SampleTimer]
category: system
---

# The profiler surface of the standard library

## Documentation

`SampledProcess` and `SampleTimer` (every native lane) sample a process. A `SampledProcess` owns a scratch region that
`close()` releases; a call that needs the region after `close()` panics, as a wait of a closed timer does.

A program that names these types compiles whether or not it reaches every method.

A case that samples a child runs the program itself as the child. The child prints a line when it reaches its
wait, and the parent reads that line before it opens the child, so the child is running its program by
construction and no pause has to outlast how long a host takes to start one.

## Tests

<!-- test: a-sampled-process-that-does-not-exist-throws-no-such-process -->
<!-- unsupported-targets: wasm32-wasi -->
No process has the largest id, 4294967295, so opening it throws.

```maxon
function main() returns ExitCode
	try SampledProcess.open(4294967295) otherwise (e) 'refused'
		print("{e.name}\n")
		return 0
	end 'refused'
	return 1
end 'main'
```
```stdout
noSuchProcess
```
```exitcode
0
```

<!-- test: a-sampled-process-lists-its-threads-and-modules -->
<!-- unsupported-targets: x64-linux, arm64-linux, wasm32-wasi -->
The program samples itself: it has threads and modules, a thread it releases is no longer known to the sample, and
`close` releases the rest. Linux refuses a process the right to trace its own threads, so that lane samples a child
instead, in the cases below.

```maxon
// The program's own loader listed its modules before its entry point, so one read answers.
let NoWaitMs = 0

function main() returns ExitCode
	var sampled = try SampledProcess.open(Process.id()) otherwise return 1
	let threads = sampled.threads()
	let modules = try sampled.modules(Clock.nowMs(), deadlineMs: NoWaitMs) otherwise return 2
	print("threads {threads.count() > 0} modules {modules.count() > 0}\n")
	let first = try threads.get(0) otherwise return 3
	sampled.release(first)
	if let cycles = try sampled.cycles(first) 'known'
		print("known {cycles.leastCycles()}\n")
	end 'known' else (e) 'unknown'
		print("{e.name}\n")
	end 'unknown'
	sampled.close()
	return 0
end 'main'
```
```stdout
threads true modules true
unknownThread
```
```exitcode
0
```

<!-- test: a-sample-timer-ticks-and-closes -->
<!-- unsupported-targets: wasm32-wasi -->
wasm32-wasi has no sampler: the library declares no `SampleTimer` there.

A timer waits for its next deadline, and a second `close` finds it closed already.

```maxon
function main() returns ExitCode
	var timer = SampleTimer.create(1000000)
	timer.wait()
	timer.wait()
	timer.close()
	timer.close()
	print("closed\n")
	return 0
end 'main'
```
```stdout
closed
```
```exitcode
0
```

<!-- test: a-closed-sample-timer-panics-when-it-waits -->
<!-- unsupported-targets: wasm32-wasi -->
wasm32-wasi has no sampler: the library declares no `SampleTimer` there.

A wait on a closed timer is a bug in the caller, so it panics.

```maxon
function main() returns ExitCode
	var timer = SampleTimer.create(1000000)
	timer.close()
	timer.wait()
	//
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at Sampler.maxon:1760: SampleTimer.wait: the timer was closed
Stack trace:
  in stdlib.system.sampler::SampleTimer.wait
  in export::main
```

<!-- test: a-sampled-child-yields-its-threads-and-a-stack -->
<!-- unsupported-targets: wasm32-wasi -->
<!-- process: own -->
The program runs itself as a child that waits, opens the child, and lists its threads; a hold of the first thread
answers its program counter, the stack at its stack pointer reads while it is held, and `close` resumes it and releases
the sample.
```maxon
function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		print("ready\n")
		sleep(60000)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawn(Executable.path(me), arguments: childArguments) otherwise return 2
	var readiness = try child.takeStdout() otherwise return 7
	_ = try readiness.readLine() otherwise return 7
	let pid = try child.processId() otherwise return 3
	var sampled = try SampledProcess.open(pid) otherwise return 4
	let threads = sampled.threads()
	print("threads {threads.count() > 0}\n")
	let first = try threads.get(0) otherwise return 5
	let outcome = try sampled.hold(first) otherwise return 6
	match outcome 'result'
		threadGone then print("gone\n")
		uninterruptible then print("uninterruptible\n")
		unreadable then print("unreadable\n")
		held(stopped) then print("held {stopped.registers.programCounter != 0} {stackReads(sampled, held: stopped)}\n")
	end 'result'
	sampled.close()
	try child.wait(WaitDeadline.within(1)) otherwise ignore
	child.release()
	return 0
end 'main'

function stackReads(mutates sampled SampledProcess, held HeldThread) returns bool
	let bytes = try sampled.read(held, address: held.registers.stackPointer(), count: 64) otherwise return false
	return bytes.isSome()
end 'stackReads'
```
```stdout
threads true
held true true
```
```exitcode
0
```

<!-- test: a-just-spawned-childs-module-list-holds-the-system-library -->
<!-- unsupported-targets: x64-linux, arm64-linux, wasm32-wasi -->
<!-- process: own -->
The program runs itself as a child that sleeps, opens the child the moment it is spawned, without waiting for it to
say it is ready, and lists its modules at once. The list holds every image the loader maps before the program's entry
point, so the host's system library is in it: `libsystem_kernel.dylib` on macOS and `kernel32.dll` on Windows, which
Toolhelp names in capitals. A Linux program is one static image with no loader, and `modules` there answers an empty
list, so the case does not run on Linux.
```maxon
function systemLibrary() returns String
	#if os(Macos)
		return "libsystem_kernel.dylib"
	#endif
	#if os(Windows)
		return "kernel32.dll"
	#endif
end 'systemLibrary'

// The wait for the child's loader ends at its list or at the child's end, whatever the host's load.
let ChildLifeMs = 60000

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		sleep(ChildLifeMs)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawn(Executable.path(me), arguments: childArguments) otherwise return 2
	let pid = try child.processId() otherwise return 3
	var sampled = try SampledProcess.open(pid) otherwise return 4
	let modules = try sampled.modules(Clock.nowMs(), deadlineMs: ChildLifeMs) otherwise return 5
	var listed = false
	for module in modules 'eachModule'
		if module.name.toLower() == systemLibrary() 'isTheSystemLibrary'
			listed = true
		end 'isTheSystemLibrary'
	end 'eachModule'
	print("system library listed {listed}\n")
	sampled.close()
	let ended = match child.endTree() 'treeEnd'
		ended gives true
		left gives false
	end 'treeEnd'
	child.release()
	if not ended 'treeSurvived'
		return 6
	end 'treeSurvived'
	return 0
end 'main'
```
```stdout
system library listed true
```
```exitcode
0
```

<!-- test: a-stack-window-outlives-a-sampled-process-dropped-without-close -->
<!-- process: own -->
A `SampledProcess` dropped without `close` releases its scratch pages, and `read` reads through them, so the bytes it
answers are a copy the caller holds and not the pages: reading them after the drop answers them and touches no freed
memory.

```maxon
function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		print("ready\n")
		sleep(60000)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawn(Executable.path(me), arguments: childArguments) otherwise return 2
	var readiness = try child.takeStdout() otherwise return 7
	_ = try readiness.readLine() otherwise return 7
	let pid = try child.processId() otherwise return 3
	let bytes = readAndDrop(pid)
	try child.wait(WaitDeadline.within(1)) otherwise ignore
	child.release()
	if not bytes.isSome() then return 5
	let read = bytes.unwrap()
	let first = try read.get(0) otherwise return 4
	let again = try read.get(0) otherwise return 4
	print("read after the drop {read.count() == 16 and first == again}\n")
	return 0
end 'main'

function readAndDrop(pid Pid) returns Option with ByteArray
	var sampled = try SampledProcess.open(pid) otherwise panic("the child is running and traceable")
	let threads = sampled.threads()
	let first = try threads.get(0) otherwise panic("a running child has a thread")
	let outcome = try sampled.hold(first) otherwise panic("a thread of the child is holdable")
	let held = match outcome 'result'
		held(stopped) gives stopped.clone()
		threadGone or
		uninterruptible or
		unreadable panic("a waiting thread of the child is held with its registers")
	end 'result'
	let bytes = try sampled.read(held, address: held.registers.stackPointer(), count: 16) otherwise panic("a held thread's memory is readable")
	try sampled.resume(held) otherwise panic("a held thread resumes once")
	return bytes
end 'readAndDrop'
```
```stdout
read after the drop true
```
```exitcode
0
```

<!-- test: a-sampled-process-dropped-while-it-holds-threads-resumes-them -->
<!-- process: own -->
A `SampledProcess` dropped without `resume` or `close` while it holds threads resumes every one of them: the drop lets
go of what the sampler holds as `close` does. The program runs itself as a child that waits for a line on its standard
input, holds every thread of the child, and drops the sample; the child then reads the line it is sent and ends within
the wait's bound, which it could not do with a thread still stopped.

```maxon
let resumeBoundMs = 5000

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		print("ready\n")
		var input = Console.stdin()
		_ = try input.readLine() otherwise return 9
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawn(Executable.path(me), arguments: childArguments) otherwise return 2
	var readiness = try child.takeStdout() otherwise return 7
	_ = try readiness.readLine() otherwise return 7
	let pid = try child.processId() otherwise return 3
	print("held every thread {holdEveryThreadAndDrop(pid)}\n")
	try child.writeStdinLine("go") otherwise return 4
	print("the child ran on {endedOnItsOwn(child)}\n")
	child.release()
	return 0
end 'main'

function holdEveryThreadAndDrop(pid Pid) returns bool
	var sampled = try SampledProcess.open(pid) otherwise return false
	let threads = sampled.threads()
	for thread in threads 'eachThread'
		let outcome = try sampled.hold(thread) otherwise return false
		match outcome 'result'
			held then continue 'eachThread'
			threadGone or
			uninterruptible or
			unreadable then return false
		end 'result'
	end 'eachThread'
	return threads.count() > 0
end 'holdEveryThreadAndDrop'

function endedOnItsOwn(child StreamingSubprocess) returns bool
	let status = try child.wait(WaitDeadline.within(resumeBoundMs as WaitDeadlineMs)) otherwise return false
	return status.isSuccess()
end 'endedOnItsOwn'
```
```stdout
held every thread true
the child ran on true
```
```exitcode
0
```

<!-- test: a-thread-that-exits-while-it-is-held-is-gone-and-never-unreadable -->
<!-- unsupported-targets: wasm32-wasi -->
<!-- process: own -->
A thread that exits while `hold` stops it is `threadGone`, never `unreadable`: a hold of it found no registers because
the thread was leaving, which is the thread's end and not a failure to read it. The program runs itself as a child that
fills a large heap and waits for a line, then holds every thread of the child, one after another and again, from the
moment it sends the line until each is gone. The child's exit spends milliseconds tearing the heap down, so holds land
while it exits: on Linux the seize of an exiting thread succeeds and no stop follows (the kernel stops a thread for its
tracer only on its way back to user code), and a thread an exit kills leaves a stop it was held in. An exiting thread may
also stand in an uninterruptible wait before the system shows its exit, which a hold answers `uninterruptible`.

```maxon
let HeapBytes = 268435456

let GoneDeadlineMs = 20000

typealias HoldCount = int(0 to i64.max)

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		let heap = ByteArray.filled(HeapBytes, value: 1)
		print("ready {heap.count()}\n")
		var input = Console.stdin()
		_ = try input.readLine() otherwise return 9
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawn(Executable.path(me), arguments: childArguments) otherwise return 2
	var readiness = try child.takeStdout() otherwise return 7
	_ = try readiness.readLine() otherwise return 7
	let pid = try child.processId() otherwise return 3
	var sampled = try SampledProcess.open(pid) otherwise return 4
	let threads = sampled.threads()
	try child.writeStdinLine("go") otherwise return 5
	let unreadable = heldUntilGone(sampled, threads: threads)
	sampled.close()
	try child.wait(WaitDeadline.within(GoneDeadlineMs as WaitDeadlineMs)) otherwise ignore
	child.release()
	print("threads {threads.count() > 0}, unreadable holds {unreadable}\n")
	return 0
end 'main'

// heldUntilGone holds and resumes each thread in turn until every one is gone, and counts the holds that answered unreadable.
function heldUntilGone(mutates sampled SampledProcess, threads SampledThreadArray) returns HoldCount
	let started = Clock.nowMs()
	var unreadableHolds = 0 as HoldCount
	var left = threads.clone()
	while left.count() > 0 'passes'
		if Clock.remainingMs(started, deadlineMs: GoneDeadlineMs) == 0 then panic("a thread of the ended child was never answered gone")
		var kept = SampledThreadArray.create(0)
		for thread in left 'eachThread'
			let outcome = try sampled.hold(thread) otherwise panic("a listed thread of the child is holdable")
			match outcome 'result'
				held(stopped) then try sampled.resume(stopped) otherwise panic("a held thread resumes once")
				threadGone then continue 'eachThread'
				uninterruptible then break
				unreadable then unreadableHolds = try unreadableHolds + 1 otherwise panic("a count of holds past a word")
			end 'result'
			kept.push(thread.clone())
		end 'eachThread'
		left = kept
	end 'passes'
	return unreadableHolds
end 'heldUntilGone'
```
```stdout
threads true, unreadable holds 0
```
```exitcode
0
```

<!-- test: a-child-held-inside-its-loader-has-no-module-list-until-it-is-released -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux, wasm32-wasi -->
<!-- process: own -->
The program runs itself as a traced child and holds it at its second library-load event. The first is `ntdll.dll`,
mapped before the loader runs; the second is the first library the loader maps, before the loader has finished
initialising the process. While the child is held there, `modules` has no list to answer, and with a deadline that has
passed throws `moduleListUnavailable` after its one read. Once the program stops debugging the child, the loader finishes and the list holds
`kernel32.dll`. `DebugPort` drives the Win32 debug API, which only Windows provides.
```maxon
let LoadEventsToHold = 2

let EventBudgetMs = 10000

let NoWaitMs = 0

// The wait for the released child's loader ends at its list or at the child's end, whatever the host's load.
let ChildLifeMs = 60000

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		sleep(ChildLifeMs)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	let directory = try me.parent() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawnTraceable(Executable.path(me), arguments: childArguments, workingDirectory: WorkingDirectory.at(directory), environment: Environment.inherit, traced: true) otherwise return 2
	let pid = try child.processId() otherwise return 3
	let pin = MachinePin.acquire()
	var port = DebugPort.create()
	var loads = 0 as Count
	while loads < LoadEventsToHold 'untilTheLoaderMaps'
		let isLoad = match port.waitEvent(EventBudgetMs) 'event'
			libraryLoaded gives true
			timedOut panic("the traced child raised no debug event within the budget")
			processCreated or
			threadCreated or
			threadExited or
			processExited or
			exception or
			other gives false
		end 'event'
		if isLoad 'aLibraryMapped'
			loads = loads + 1
		end 'aLibraryMapped'
		if loads < LoadEventsToHold 'notYetHeld'
			_ = port.continueEvent(DebugDisposition.handled)
		end 'notYetHeld'
	end 'untilTheLoaderMaps'
	var sampled = try SampledProcess.open(pid) otherwise 'pinEnded'
		pin.release()
		return 5
	end 'pinEnded'
	if let held = try sampled.modules(Clock.nowMs(), deadlineMs: NoWaitMs) 'heldListed'
		print("held listed {held.count()} modules\n")
	end 'heldListed' else (e) 'heldRefused'
		match e 'why'
			moduleListUnavailable then print("held module list unavailable\n")
			default panic("the held child's module list was refused for another reason: {e}")
		end 'why'
	end 'heldRefused'
	print("detached {port.detach(pid as DebuggeeProcessId)}\n")
	let modules = try sampled.modules(Clock.nowMs(), deadlineMs: ChildLifeMs) otherwise 'pinEnded'
		pin.release()
		return 6
	end 'pinEnded'
	var listed = false
	for module in modules 'eachModule'
		if module.name.toLower() == "kernel32.dll" 'isTheSystemLibrary'
			listed = true
		end 'isTheSystemLibrary'
	end 'eachModule'
	print("system library listed {listed}\n")
	sampled.close()
	port.close()
	pin.release()
	let ended = match child.endTree() 'treeEnd'
		ended gives true
		left gives false
	end 'treeEnd'
	child.release()
	if not ended 'treeSurvived'
		return 7
	end 'treeSurvived'
	return 0
end 'main'
```
```stdout
held module list unavailable
detached true
system library listed true
```
```exitcode
0
```

<!-- test: a-process-cannot-sample-its-own-threads-on-linux -->
<!-- unsupported-targets: x64-windows, arm64-macos, wasm32-wasi -->
Linux refuses a process the right to trace a thread of its own group, whatever lets it trace another, so opening the
program's own id throws `ownProcess`, never the host's refusal to attach.

```maxon
function main() returns ExitCode
	try SampledProcess.open(Process.id()) otherwise (e) 'refused'
		print("{e.name}\n")
		return 0
	end 'refused'
	return 1
end 'main'
```
```stdout
ownProcess
```
```exitcode
0
```

<!-- test: a-process-cannot-hold-its-own-threads -->
<!-- unsupported-targets: x64-linux, arm64-linux, wasm32-wasi -->
A process may open itself to list its threads and read their CPU, but a hold of one of its own threads throws
`ownProcess`: the held thread could hold a lock the caller's next step takes. Linux refuses the open itself.

```maxon
function main() returns ExitCode
	var sampled = try SampledProcess.open(Process.id()) otherwise return 1
	let threads = sampled.threads()
	let first = try threads.get(0) otherwise return 2
	let outcome = try sampled.hold(first) otherwise (e) 'refused'
		print("{e.name}\n")
		sampled.close()
		return 0
	end 'refused'
	sampled.close()
	return match outcome 'which'
		threadGone or
		uninterruptible or
		unreadable gives 3
		held gives 4
	end 'which'
end 'main'
```
```stdout
ownProcess
```
```exitcode
0
```

<!-- test: a-sample-timer-dropped-without-close-leaks-nothing -->
<!-- unsupported-targets: wasm32-wasi -->
wasm32-wasi has no sampler: the library declares no `SampleTimer` there.

A `SampleTimer` that is never closed is dropped like any record, and the leak gate finds nothing.

```maxon
function main() returns ExitCode
	_ = SampleTimer.create(1000000)
	print("created\n")
	return 0
end 'main'
```
```stdout
created
```
```exitcode
0
```

<!-- test: a-sampled-process-dropped-without-close-leaks-nothing -->
<!-- tier: stdlib -->
<!-- process: own -->
A `SampledProcess` that is never closed is dropped like any record: its process handle, every thread handle it
opened and both scratch reservations are released with it, and the leak gate finds nothing. On Linux the drop
also detaches every thread the sampler still holds seized and unbinds the sampling thread from its machine.

```maxon
function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		print("ready\n")
		sleep(60000)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawn(Executable.path(me), arguments: childArguments) otherwise return 2
	var readiness = try child.takeStdout() otherwise return 7
	_ = try readiness.readLine() otherwise return 7
	let pid = try child.processId() otherwise return 3
	let status = openAndDrop(pid)
	print("caller pin depth {Scheduler.pinDepth()}\n")
	try child.wait(WaitDeadline.within(1)) otherwise ignore
	child.release()
	return status
end 'main'

function openAndDrop(pid Pid) returns ExitCode
	var sampled = try SampledProcess.open(pid) otherwise return 4
	let threads = sampled.threads()
	print("opened {threads.count() > 0}\n")
	return 0
end 'openAndDrop'
```
```stdout
opened true
caller pin depth 0
```
```exitcode
0
```

<!-- test: a-sampled-process-with-a-released-thread-dropped-leaks-nothing -->
<!-- process: own -->
A thread released early closes its handle once; the drop that follows releases only the handles still open.

```maxon
function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		print("ready\n")
		sleep(60000)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawn(Executable.path(me), arguments: childArguments) otherwise return 2
	var readiness = try child.takeStdout() otherwise return 7
	_ = try readiness.readLine() otherwise return 7
	let pid = try child.processId() otherwise return 3
	let status = releaseAndDrop(pid)
	try child.wait(WaitDeadline.within(1)) otherwise ignore
	child.release()
	return status
end 'main'

function releaseAndDrop(pid Pid) returns ExitCode
	var sampled = try SampledProcess.open(pid) otherwise return 4
	let threads = sampled.threads()
	let first = try threads.get(0) otherwise return 5
	sampled.release(first)
	sampled.release(first)
	print("released {threads.count() > 0}\n")
	return 0
end 'releaseAndDrop'
```
```stdout
released true
```
```exitcode
0
```

<!-- test: a-closed-sampled-process-dropped-leaks-nothing -->
<!-- process: own -->
`close` is an early release, so the drop after it has only the boxes left to free.

```maxon
function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		print("ready\n")
		sleep(60000)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawn(Executable.path(me), arguments: childArguments) otherwise return 2
	var readiness = try child.takeStdout() otherwise return 7
	_ = try readiness.readLine() otherwise return 7
	let pid = try child.processId() otherwise return 3
	let status = closeAndDrop(pid)
	try child.wait(WaitDeadline.within(1)) otherwise ignore
	child.release()
	return status
end 'main'

function closeAndDrop(pid Pid) returns ExitCode
	var sampled = try SampledProcess.open(pid) otherwise return 4
	_ = sampled.threads()
	sampled.close()
	sampled.close()
	print("closed\n")
	return 0
end 'closeAndDrop'
```
```stdout
closed
```
```exitcode
0
```
