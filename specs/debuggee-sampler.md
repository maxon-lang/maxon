---
feature: debuggee-sampler
status: experimental
keywords: [debuggee, DebugPort, ProcessTrace, RegisterBlock, Sampler, SampledProcess, SampleTimer, bounds]
category: system
---

# The debugger and profiler surface of the standard library

## Documentation

`DebugPort` (Windows) and `ProcessTrace` (Linux) drive a debuggee, and `SampledProcess` and `SampleTimer`
(every native lane) sample a process. Each but the timer owns a scratch region that `close()` releases; a call that needs
the region after `close()` panics, as a wait of a closed timer does. Every figure a debuggee hands back is a `RegisterBlock`, a record of words read at a
word-aligned byte offset:

- `word(offset)` throws `DebuggeeError.outOfBounds` for an offset that is not a multiple of 8 and for one at or past
  the end of the block;
- `with(offset, word:)` answers a new block and leaves the receiver as it was, under the same two conditions;
- on a Windows CONTEXT, `programCounter()`, `stackPointer()`, `flags()`, `gpr(index)` and `xmmLane(index)` read the
  named register, and `withProgramCounter` and `withFlags` replace it; a block of any other size throws
  `outOfBounds`;
- a transfer through `ProcessTrace`'s `readMemory` or `writeCode` moves at most 512 bytes, and a longer one
  throws `unreadable` or `unwritable` before the target is touched; a `DebugPort` moves one of any length;
- an index typed `Win64GprIndex` is range-checked where the value is made, so a cast of one past the last is refused
  there: `try ... otherwise panic` panics.

A program that names these types compiles whether or not it reaches every method.

A case that samples a child runs the program itself as the child. The child prints a line when it reaches its
wait, and the parent reads that line before it opens the child, so the child is running its program by
construction and no pause has to outlast how long a host takes to start one.

## Tests

<!-- test: a-register-block-reads-the-registers-of-a-context -->
<!-- tier: stdlib -->
A block of `0x4D0` bytes is a Win64 CONTEXT, and each accessor reads its register at a fixed offset. The block is
built from a scratch region the case fills, since only a debuggee hands one out otherwise.

```maxon
function context() returns RegisterBlock
	var pages = ScratchPages.reserve(0x1000)
	pages.setWord(0xF8, value: 0x1000)
	pages.setWord(0x98, value: 0x2000)
	pages.setWord(0x40, value: 0x2B + (0x246 shl 32))
	pages.setWord(0x80, value: 77)
	pages.setWord(0x1C0, value: 55)
	let block = RegisterBlock.readFrom(pages, at: 0, length: 0x4D0)
	pages.release()
	return block
end 'context'

function main() returns ExitCode
	let block = context()
	let pc = try block.programCounter() otherwise return 1
	let sp = try block.stackPointer() otherwise return 2
	let flags = try block.flags() otherwise return 3
	let gpr = try block.gpr(1) otherwise return 4
	let lane = try block.xmmLane(2) otherwise return 5
	print("{pc} {sp} {flags} {gpr} {lane}\n")
	return 0
end 'main'
```
```stdout
4096 8192 582 77 55
```
```exitcode
0
```

<!-- test: a-register-block-with-answers-a-new-block-and-keeps-the-receiver -->
<!-- tier: stdlib -->
`with` and its two named forms return a new block. The receiver still reads the old words, and `withFlags` keeps the
segment bits of the word it rewrites.

```maxon
function context() returns RegisterBlock
	var pages = ScratchPages.reserve(0x1000)
	pages.setWord(0xF8, value: 0x1000)
	pages.setWord(0x98, value: 0x2000)
	pages.setWord(0x40, value: 0x2B + (0x246 shl 32))
	let block = RegisterBlock.readFrom(pages, at: 0, length: 0x4D0)
	pages.release()
	return block
end 'context'

function main() returns ExitCode
	let block = context()
	let moved = try block.withProgramCounter(0x5000) otherwise return 1
	let flagged = try block.withFlags(0x202) otherwise return 2
	let replaced = try block.with(0x98, word: 9) otherwise return 3
	let movedPc = try moved.programCounter() otherwise return 4
	let keptPc = try block.programCounter() otherwise return 5
	let newFlags = try flagged.flags() otherwise return 6
	let segments = (try flagged.word(0x40) otherwise return 7) and 0xFFFFFFFF
	let newSp = try replaced.stackPointer() otherwise return 8
	let keptSp = try block.stackPointer() otherwise return 9
	print("{movedPc} {keptPc}\n")
	print("{newFlags} {segments}\n")
	print("{newSp} {keptSp}\n")
	return 0
end 'main'
```
```stdout
20480 4096
514 43
9 8192
```
```exitcode
0
```

<!-- test: a-register-block-offset-outside-the-block-throws-out-of-bounds -->
<!-- tier: stdlib -->
`word` and `with` throw `outOfBounds` for an offset that is not a multiple of 8 and for one at or past the end. A block
that is not a CONTEXT throws it from the named accessors too.

```maxon
function block(length ScratchBytes) returns RegisterBlock
	var pages = ScratchPages.reserve(0x1000)
	pages.setWord(0, value: 5)
	let made = RegisterBlock.readFrom(pages, at: 0, length: length)
	pages.release()
	return made
end 'block'

function wordOutcome(held RegisterBlock, offset RegisterOffset) returns String
	if let word = try held.word(offset) 'read'
		return "{word}"
	end 'read' else (e) 'refused'
		return e.name
	end 'refused'
end 'wordOutcome'

function withOutcome(held RegisterBlock, offset RegisterOffset) returns String
	if let changed = try held.with(offset, word: 1) 'written'
		return "{try changed.word(offset) otherwise 0}"
	end 'written' else (e) 'refused'
		return e.name
	end 'refused'
end 'withOutcome'

function programCounterOutcome(held RegisterBlock) returns String
	if let word = try held.programCounter() 'read'
		return "{word}"
	end 'read' else (e) 'refused'
		return e.name
	end 'refused'
end 'programCounterOutcome'

function main() returns ExitCode
	let context = block(0x4D0)
	print("{wordOutcome(context, offset: 0)} {wordOutcome(context, offset: 3)} {wordOutcome(context, offset: 0x4C8)} {wordOutcome(context, offset: 0x4D0)}\n")
	print("{withOutcome(context, offset: 8)} {withOutcome(context, offset: 12)} {withOutcome(context, offset: 0x4D0)}\n")
	let short = block(64)
	print("{wordOutcome(short, offset: 56)} {wordOutcome(short, offset: 64)} {programCounterOutcome(short)}\n")
	return 0
end 'main'
```
```stdout
5 outOfBounds 0 outOfBounds
1 outOfBounds outOfBounds
0 outOfBounds outOfBounds
```
```exitcode
0
```

<!-- test: a-gpr-index-past-the-last-register-panics-at-the-cast -->
<!-- tier: stdlib -->
`Win64GprIndex` is `int(0 to 15)`, so an index one past the last register never reaches `gpr`: the cast that makes it
is refused there, and the `otherwise panic` handler runs.

```maxon
function main() returns ExitCode
	var pages = ScratchPages.reserve(0x1000)
	let block = RegisterBlock.readFrom(pages, at: 0, length: 0x4D0)
	pages.release()
	let past = try b"0123456789abcdef".count() as Win64GprIndex otherwise panic("out of range")
	return try (try block.gpr(past) otherwise 7) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
2
```
```stderr
panic at a-gpr-index-past-the-last-register-panics-at-the-cast.test:6: out of range
Stack trace:
  in export::main
```

<!-- test: a-process-trace-moves-at-most-the-transfer-window -->
A transfer larger than the 512-byte window throws `unreadable` or `unwritable` before the target is touched, and one
of no bytes answers at once. `close` releases the region and a second `close` changes nothing.

```maxon
function readOutcome(trace ProcessTrace, count DebuggeeByteCount) returns String
	if let bytes = try trace.readMemory(1, address: 4096, count: count) 'read'
		return "read {bytes.count()}"
	end 'read' else (e) 'refused'
		return e.name
	end 'refused'
end 'readOutcome'

function writeOutcome(trace ProcessTrace, content ByteArray) returns String
	try trace.writeCode(1, address: 4096, content: content) otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "wrote"
end 'writeOutcome'

function main() returns ExitCode
	var trace = ProcessTrace.create()
	print("ready {trace.isReady()}\n")
	print("{readOutcome(trace, count: 0)} {readOutcome(trace, count: 513)} {readOutcome(trace, count: 1000000)}\n")
	var big = ByteArray.create(0)
	for _ in 0 upto 513 'fill'
		big.push(0)
	end 'fill'
	print("{writeOutcome(trace, content: ByteArray.create(0))} {writeOutcome(trace, content: big)}\n")
	trace.close()
	trace.close()
	print("ready {trace.isReady()}\n")
	return 0
end 'main'
```
```stdout
ready true
read 0 unreadable unreadable
wrote unwritable
ready false
```
```exitcode
0
```

<!-- test: a-closed-process-trace-panics-when-it-needs-its-region -->
`wait` writes the status word of the scratch region first, so a closed trace panics there instead of reading pages it
no longer holds. The status word sits after the register block and the vector block (`TraceStatusSlot`), which are
216 and 512 bytes on x64 and 272 and 528 on arm64, so the offset the panic names is 744 on every lane but arm64 and
816 on both arm64 lanes.

```maxon
function main() returns ExitCode
	var trace = ProcessTrace.create()
	trace.close()
	let report = trace.wait(0, target: TraceWaitTarget.process(1))
	//
	return 0 if not report.arrived() else 1
end 'main'
```
```exitcode
2
```
```stderr
panic at Debuggee.maxon:94: ScratchPages: offset 744 was asked of pages that are not held — a caller used them before reserving them or after releasing them
Stack trace:
  in stdlib.system.debuggee::ScratchPages.requireWordInside
  in stdlib.system.debuggee::ScratchPages.heldBase
  in stdlib.system.debuggee::ScratchPages.setWord
  in stdlib.system.debuggee::ProcessTrace.awaited
  in stdlib.system.debuggee::ProcessTrace.wait
  in export::main
```
```Stderr:arm64-linux
panic at Debuggee.maxon:94: ScratchPages: offset 816 was asked of pages that are not held — a caller used them before reserving them or after releasing them
Stack trace:
  in stdlib.system.debuggee::ScratchPages.requireWordInside
  in stdlib.system.debuggee::ScratchPages.heldBase
  in stdlib.system.debuggee::ScratchPages.setWord
  in stdlib.system.debuggee::ProcessTrace.awaited
  in stdlib.system.debuggee::ProcessTrace.wait
  in export::main
```
```Stderr:arm64-macos
panic at Debuggee.maxon:94: ScratchPages: offset 816 was asked of pages that are not held — a caller used them before reserving them or after releasing them
Stack trace:
  in stdlib.system.debuggee::ScratchPages.requireWordInside
  in stdlib.system.debuggee::ScratchPages.heldBase
  in stdlib.system.debuggee::ScratchPages.setWord
  in stdlib.system.debuggee::ProcessTrace.awaited
  in stdlib.system.debuggee::ProcessTrace.wait
  in export::main
```

<!-- test: a-debug-port-owns-a-region-until-it-is-closed -->
A `DebugPort` reports whether it holds its scratch region, names no event thread before an event, and releases the
region on `close`.

```maxon
function main() returns ExitCode
	var port = DebugPort.create()
	print("ready {port.isReady()} thread {port.eventThread()}\n")
	port.close()
	port.close()
	print("ready {port.isReady()}\n")
	return 0
end 'main'
```
```stdout
ready true thread 0
ready false
```
```exitcode
0
```

<!-- test: a-debug-port-with-no-debuggee-times-out -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
On wasm32-wasi the debug-port call panics (windowsDebugCall asks a host with no Win32 debug port), so the run exits 2 where the case pins 0.

On Windows a port with nothing attached has no event to wait for.
`DebugPort` drives the Win32 debug API, which only Windows provides, so the other lanes do not run the program.

```maxon
function main() returns ExitCode
	var port = DebugPort.create()
	let event = port.waitEvent(0)
	match event 'which'
		timedOut then print("timed out\n")
		default panic("an event arrived at a port with no debuggee")
	end 'which'
	port.close()
	return 0
end 'main'
```
```stdout
timed out
```
```exitcode
0
```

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
		survived or
		refused or
		unconfirmed gives false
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
		survived or
		refused or
		unconfirmed gives false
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

<!-- test: a-dropped-seized-set-detaches-the-threads-it-holds -->
<!-- tier: stdlib/system/sampler -->
<!-- unsupported-targets: x64-windows, arm64-macos -->
<!-- process: own -->
The program runs itself as a child that waits, seizes the child's thread under a pin, records it in a
`__ManagedHeldThreads` table that takes the pin over, and drops the table without releasing it. The drop detaches the
thread and then unpins: the child has a tracer while the table holds it and none after, and the caller is left unpinned.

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
	let status = seizeAndDrop(pid)
	print("traced after the drop {isTraced(pid)}\n")
	print("pin depth after the drop {Scheduler.pinDepth()}\n")
	try child.wait(WaitDeadline.within(1)) otherwise ignore
	child.release()
	return status
end 'main'

function seizeAndDrop(pid Pid) returns ExitCode
	let pin = MachinePin.acquire()
	let trace = ProcessTrace.create()
	let seized = __ManagedHeldThreads.open(pid as RegisterWord, pin: try pin.surrender() as RegisterWord otherwise panic("a pin token is a register word"))
	let thread = pid as DebuggeeThreadId
	if not trace.seize(thread) 'refused'
		return 5
	end 'refused'
	if not seized.add(thread as RegisterWord) 'full'
		return 6
	end 'full'
	print("traced while held {isTraced(pid)}\n")
	return 0
end 'seizeAndDrop'

function isTraced(pid Pid) returns bool
	let path = try FilePath.from("/proc/{pid}/status") otherwise panic("a process id spells a path")
	let text = try File.readText(path) otherwise panic("the child's status file is readable while the child lives")
	for line in text.split("\n") 'eachLine'
		if line.startsWith("TracerPid:") 'thisOne'
			let fields = line.split("\t")
			let value = try fields.get(1) otherwise panic("a tracer line carries a value")
			return value.trim() != "0"
		end 'thisOne'
	end 'eachLine'
	panic("a status file names its tracer")
end 'isTraced'
```
```stdout
traced while held true
traced after the drop false
pin depth after the drop 0
```
```exitcode
0
```

<!-- test: a-dropped-seized-set-kills-the-process-whose-thread-it-cannot-detach -->
<!-- tier: stdlib/system/sampler -->
<!-- unsupported-targets: x64-windows, arm64-macos -->
<!-- process: own -->
`ptrace` lets go of a thread only for the OS thread that seized it, so a thread that a green thread on another machine
seized cannot be detached when the table that holds it is dropped, and a thread must not be left held: the drop kills the
process it belongs to, which the kill signal ends, and says on stderr which thread of which process it could
not detach, once. The program runs the sampler as a child of its own so the line can be pinned exactly.

```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 2 'asTheTarget'
		print("ready\n")
		sleep(60000)
		return 0
	end 'asTheTarget'
	if arguments.count() > 1 then return asTheSampler()
	let me = try Process.executablePath() otherwise return 1
	let sampler = try MxSubprocess.run(Executable.path(me), arguments: ["sampler"], deadline: childRunDeadlineMs) otherwise return 4
	let said = sampler.stdout.split("\n")
	let pid = try said.get(0) otherwise return 5
	print("stderr is the one line {sampler.stderr == "sampler: thread {pid} of process {pid} could not be detached, which only the OS thread that seized it can do, so the process was killed rather than left stopped\n"}\n")
	print("{try said.get(1) otherwise return 6}\n")
	return 0
end 'main'

function asTheSampler() returns ExitCode
	let me = try Process.executablePath() otherwise return 1
	var target = try StreamingSubprocess.spawn(Executable.path(me), arguments: ["target", "target"]) otherwise return 2
	var readiness = try target.takeStdout() otherwise return 7
	_ = try readiness.readLine() otherwise return 7
	let pid = try target.processId() otherwise return 3
	print("{pid}\n")
	holdAndDrop(pid)
	let status = try target.wait() otherwise return 8
	print("{status.description()}\n")
	target.release()
	return 0
end 'asTheSampler'

// The pin is taken first, so the green thread that seizes runs on another machine.
function holdAndDrop(pid Pid)
	let pin = MachinePin.acquire()
	let seizing = async seizedElsewhere(pid)
	if not (await seizing) then panic("the target was not seized")
	let seized = __ManagedHeldThreads.open(pid as RegisterWord, pin: try pin.surrender() as RegisterWord otherwise panic("a pin token is a register word"))
	_ = seized.add(pid as RegisterWord)
end 'holdAndDrop'

function seizedElsewhere(pid Pid) returns bool
	var trace = ProcessTrace.create()
	let seized = trace.seize(pid as DebuggeeThreadId)
	trace.close()
	return seized
end 'seizedElsewhere'
```
```stdout
stderr is the one line true
ended by signal 9 (SIGKILL)
```
```exitcode
0
```

<!-- test: a-dropped-seized-set-forgets-a-thread-that-nothing-traces -->
<!-- tier: stdlib/system/sampler -->
<!-- unsupported-targets: x64-windows, arm64-macos -->
<!-- process: own -->
A thread that nothing traces is not held, whatever the table was given: the drop forgets it, says nothing, and its process
runs on to its own end.

```maxon
function main() returns ExitCode
	if CommandLine.args().count() > 1 'asTheChild'
		print("ready\n")
		var input = Console.stdin()
		_ = try input.readToEnd() otherwise return 9
		return 3
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	var child = try StreamingSubprocess.spawn(Executable.path(me), arguments: ["child"]) otherwise return 2
	var readiness = try child.takeStdout() otherwise return 7
	_ = try readiness.readLine() otherwise return 7
	holdAndDrop(try child.processId() otherwise return 4)
	child.closeStdin()
	let status = try child.wait() otherwise return 8
	print("ended {status.exitCode().unwrap()}\n")
	child.release()
	return 0
end 'main'

function holdAndDrop(pid Pid)
	let pin = MachinePin.acquire()
	let seized = __ManagedHeldThreads.open(pid as RegisterWord, pin: try pin.surrender() as RegisterWord otherwise panic("a pin token is a register word"))
	_ = seized.add(pid as RegisterWord)
end 'holdAndDrop'
```
```stdout
ended 3
```
```exitcode
0
```

<!-- test: error.a-machine-pin-left-to-the-end-of-its-scope-is-refused -->
<!-- tier: stdlib -->
A `MachinePin` has a destructor, `release`, and no drop: a pin that is never released is refused where its scope ends, rather than dropped.
```maxon
function main() returns ExitCode
	pinAndDrop()
	print("depth after the drop {Scheduler.pinDepth()}\n")
	return 0
end 'main'

function pinAndDrop()
	let pin = MachinePin.acquire()
	print("held {pin.held()} depth {Scheduler.pinDepth()}\n")
end 'pinAndDrop'
```
```maxoncstderr
error E3919: <fragment>:9:2: 'pin' still holds its value when its scope ends, which drops it, but 'MachinePin' cannot be dropped ('MachinePin' has a destructor); a 'MachinePin' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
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

<!-- test: a-dropped-page-reservation-releases-its-pages -->
<!-- tier: stdlib -->
The box a `__ManagedPages` reservation lives in frees its pages when the last reference drops, with no `release`
call: the base address read back after the drop is unmapped, so touching it faults.
wasm32-wasi has no unmapped addresses, so a read of freed linear memory does not fault there and the run exits 0.

```maxon
function reserveAndDrop() returns RegisterWord
	let pages = __ManagedPages.reserve(0x1000)
	return pages.base() as RegisterWord
end 'reserveAndDrop'

function main() returns ExitCode
	let base = reserveAndDrop()
	print("{__Builtins.profileReadWord(base, 0)}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic: nil pointer or invalid memory access
Stack trace:
  in export::main
```

<!-- test: a-released-page-reservation-reads-as-empty-and-releases-once -->
<!-- tier: stdlib -->
`release` frees the pages early and is idempotent: the base reads back `0` afterwards, a second `release` does
nothing, and the drop that follows frees only the box.

```maxon
function main() returns ExitCode
	var pages = __ManagedPages.reserve(0x1000)
	print("{pages.base() != 0} {pages.bytes()}\n")
	pages.release()
	pages.release()
	print("{pages.base()}\n")
	return 0
end 'main'
```
```stdout
true 4096
0
```
```exitcode
0
```

<!-- test: a-function-reading-a-page-reservations-base-accepts-a-let-holder -->
<!-- tier: stdlib -->
Reading the base of a reservation writes nothing, so a function that does it may be handed a `let` holder.
wasm32-wasi has no page reservations.

```maxon
type Holder
	export var pages as __ManagedPages

	static function make() returns Self
		return Self{pages: __ManagedPages.reserve(0x1000)}
	end 'make'
end 'Holder'

function baseOf(h Holder) returns RegisterWord
	return h.pages.base() as RegisterWord
end 'baseOf'

function main() returns ExitCode
	let h = Holder.make()
	print("{baseOf(h) != 0}\n")
	return 0
end 'main'
```
```stdout
true
```
```exitcode
0
```

<!-- test: a-function-lending-a-page-reservations-address-accepts-a-let-holder -->
<!-- tier: stdlib -->
Lending the address of a reservation hands foreign code a way to write the pages, so the function that lends it writes
its holder; a `let` only forbids reassignment, so a `let` holder is accepted at the call exactly as it is for a function that writes a word.
wasm32-wasi has no page reservations.

```maxon
type Holder
	export var pages as __ManagedPages

	static function make() returns Self
		return Self{pages: __ManagedPages.reserve(0x1000)}
	end 'make'
end 'Holder'

function addressOf(h Holder) returns RegisterWord
	return h.pages.lend() as RegisterWord
end 'addressOf'

function main() returns ExitCode
	let h = Holder.make()
	print("{addressOf(h) != 0}\n")
	return 0
end 'main'
```
```stdout
true
```
```exitcode
0
```

<!-- test: a-debug-port-dropped-without-close-leaks-nothing -->
A `DebugPort` that is never closed is dropped like any record: its reservation is released with it and the leak
gate finds nothing.

```maxon
function main() returns ExitCode
	let port = DebugPort.create()
	print("ready {port.isReady()}\n")
	return 0
end 'main'
```
```stdout
ready true
```
```exitcode
0
```

<!-- test: a-debug-port-dropped-while-it-holds-a-thread-resumes-it -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
<!-- process: own -->
A `DebugPort` dropped without `resume` or `close` while it holds a thread resumes it: the drop lets go of what the port
holds, as `close` does. The program runs itself as a traced child, suspends the child's first thread at its creation,
stops debugging the child and drops the port; the child then runs to its exit within the wait's bound, which it could
not do with its only thread still suspended. `DebugPort` drives the Win32 debug API, which only Windows provides.

```maxon
let EventBudgetMs = 10000

let resumeBoundMs = 5000

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 then return 0
	let me = try Process.executablePath() otherwise return 1
	let directory = try me.parent() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawnTraceable(Executable.path(me), arguments: childArguments, workingDirectory: WorkingDirectory.at(directory), environment: Environment.inherit, traced: true) otherwise return 2
	let pid = try child.processId() otherwise return 3
	let pin = MachinePin.acquire()
	print("held the first thread {holdTheFirstThreadAndDrop(pid as DebuggeeProcessId)}\n")
	let ran = endedOnItsOwn(child)
	print("the child ran on {ran}\n")
	if not ran then _ = child.endTree()
	pin.release()
	child.release()
	return 0
end 'main'

function holdTheFirstThreadAndDrop(pid DebuggeeProcessId) returns bool
	var port = DebugPort.create()
	let held = match port.waitEvent(EventBudgetMs) 'event'
		processCreated(_, _, _, threadHandle, _, _) gives port.suspend(threadHandle)
		timedOut or
		threadCreated or
		threadExited or
		processExited or
		libraryLoaded or
		exception or
		other gives false
	end 'event'
	return port.detach(pid) and held
end 'holdTheFirstThreadAndDrop'

function endedOnItsOwn(child StreamingSubprocess) returns bool
	let status = try child.wait(WaitDeadline.within(resumeBoundMs as WaitDeadlineMs)) otherwise return false
	return status.isSuccess()
end 'endedOnItsOwn'
```
```stdout
held the first thread true
the child ran on true
```
```exitcode
0
```

<!-- test: a-debug-port-event-names-the-threads-environment-block -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
<!-- process: own -->
`processCreated` and `threadCreated` carry the thread's environment block, the TEB, whose `NtTib.Self` word holds its own
address. The program runs itself as a traced child, reads that word of the first thread's block, has the system start a
thread in the child with `breakIn` and reads the word of the block the next `threadCreated` names, then ends the child.
`DebugPort` drives the Win32 debug API, which only Windows provides.

```maxon
let EventBudgetMs = 10000

let ChildEndBoundMs = 5000

let TerminatedCode = 7

// NT_TIB.Self, at its offset in an x64 TEB.
let TebSelfOffset = 0x30

let WordBytes = 8

let ByteValues = 256

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		sleep(60000)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	let directory = try me.parent() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawnTraceable(Executable.path(me), arguments: childArguments, workingDirectory: WorkingDirectory.at(directory), environment: Environment.inherit, traced: true) otherwise return 2
	let pin = MachinePin.acquire()
	var port = DebugPort.create()
	let report = match port.waitEvent(EventBudgetMs) 'event'
		processCreated(_, _, process, _, _, threadBase) gives traced(port, process: process, block: threadBase)
		timedOut or
		threadCreated or
		threadExited or
		processExited or
		libraryLoaded or
		exception or
		other gives "the child's first event was not its creation"
	end 'event'
	print("{report}\n")
	port.close()
	pin.release()
	let status = try child.wait(WaitDeadline.within(ChildEndBoundMs as WaitDeadlineMs)) otherwise 'unended'
		child.release()
		return 5
	end 'unended'
	print("the child ended with {status.exitCode().unwrap()}\n")
	child.release()
	return 0
end 'main'

function traced(mutates port DebugPort, process DebugHandle, block DebuggeeAddress) returns String
	let first = isItsOwn(port, process: process, block: block)
	let asked = port.breakIn(process)
	let next = nextThreadBlock(port)
	let other = isItsOwn(port, process: process, block: next)
	return "first thread {first}; break-in {asked}; next thread {other}; ended with {terminated(port, process: process)}"
end 'traced'

// isItsOwn is whether the block's NtTib.Self word holds the block's address.
function isItsOwn(port DebugPort, process DebugHandle, block DebuggeeAddress) returns bool
	let at = try block + TebSelfOffset otherwise return false
	let bytes = try port.readMemory(process, address: at, count: WordBytes) otherwise return false
	var word = 0 as DebuggeeAddress
	var lane = WordBytes as ElementIndex
	while lane > 0 'lanes'
		lane = lane - 1
		let byte = try bytes.get(lane) otherwise return false
		word = try word * ByteValues + (byte as DebuggeeAddress) otherwise return false
	end 'lanes'
	return block != 0 and word == block
end 'isItsOwn'

function nextThreadBlock(mutates port DebugPort) returns DebuggeeAddress
	while true 'events'
		_ = port.continueEvent(DebugDisposition.handled)
		let found = blockOf(port.waitEvent(EventBudgetMs))
		if found.isSome() then return found.unwrap()
	end 'events'
	panic("the wait for a thread ended")
end 'nextThreadBlock'

function blockOf(event DebugPortEvent) returns Option with DebuggeeAddress
	return match event 'event'
		threadCreated(_, _, _, threadBase) gives Option.some(threadBase)
		timedOut panic("the child raised no debug event within the budget")
		processCreated or
		threadExited or
		processExited or
		libraryLoaded or
		exception or
		other gives Option.none
	end 'event'
end 'blockOf'

// terminated ends the child and answers the events up to its end, whose exit code it gives.
function terminated(mutates port DebugPort, process DebugHandle) returns DebuggeeExitCode
	if not port.terminate(process, exitCode: TerminatedCode) then panic("the child was not terminated")
	while true 'events'
		_ = port.continueEvent(DebugDisposition.handled)
		let exit = exitOf(port.waitEvent(EventBudgetMs))
		if exit.isSome() 'exited'
			_ = port.continueEvent(DebugDisposition.handled)
			return exit.unwrap()
		end 'exited'
	end 'events'
	panic("the wait for the end ended")
end 'terminated'

function exitOf(event DebugPortEvent) returns Option with DebuggeeExitCode
	return match event 'event'
		processExited(_, exitCode) gives Option.some(exitCode)
		timedOut panic("the child raised no debug event within the budget")
		processCreated or
		threadCreated or
		threadExited or
		libraryLoaded or
		exception or
		other gives Option.none
	end 'event'
end 'exitOf'
```
```stdout
first thread true; break-in true; next thread true; ended with 7
the child ended with 7
```
```exitcode
0
```

<!-- test: a-debug-port-terminates-its-debuggee -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
<!-- process: own -->
`terminate` ends the debuggee with the exit code it is given, which the port's `processExited` reports once the events
before it are answered. The program runs itself as a traced child, which would sleep for a minute, and terminates it at its
creation. `DebugPort` drives the Win32 debug API, which only Windows provides.

```maxon
let EventBudgetMs = 10000

let ChildEndBoundMs = 5000

let TerminatedCode = 7

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		sleep(60000)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 1
	let directory = try me.parent() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawnTraceable(Executable.path(me), arguments: childArguments, workingDirectory: WorkingDirectory.at(directory), environment: Environment.inherit, traced: true) otherwise return 2
	let pin = MachinePin.acquire()
	var port = DebugPort.create()
	let asked = match port.waitEvent(EventBudgetMs) 'event'
		processCreated(_, _, process, _, _, _) gives port.terminate(process, exitCode: TerminatedCode)
		timedOut or
		threadCreated or
		threadExited or
		processExited or
		libraryLoaded or
		exception or
		other gives false
	end 'event'
	print("terminated {asked}\n")
	print("exited with {exitAfter(port)}\n")
	port.close()
	pin.release()
	let status = try child.wait(WaitDeadline.within(ChildEndBoundMs as WaitDeadlineMs)) otherwise 'unended'
		child.release()
		return 5
	end 'unended'
	print("the child ended with {status.exitCode().unwrap()}\n")
	child.release()
	return 0
end 'main'

// exitAfter answers the events up to the debuggee's end, whose exit code it gives.
function exitAfter(mutates port DebugPort) returns DebuggeeExitCode
	while true 'events'
		_ = port.continueEvent(DebugDisposition.handled)
		let exit = exitOf(port.waitEvent(EventBudgetMs))
		if exit.isSome() 'exited'
			_ = port.continueEvent(DebugDisposition.handled)
			return exit.unwrap()
		end 'exited'
	end 'events'
	panic("the wait for the end ended")
end 'exitAfter'

function exitOf(event DebugPortEvent) returns Option with DebuggeeExitCode
	return match event 'event'
		processExited(_, exitCode) gives Option.some(exitCode)
		timedOut panic("the child raised no debug event within the budget")
		processCreated or
		threadCreated or
		threadExited or
		libraryLoaded or
		exception or
		other gives Option.none
	end 'event'
end 'exitOf'
```
```stdout
terminated true
exited with 7
the child ended with 7
```
```exitcode
0
```

<!-- test: a-debug-port-moves-more-than-its-window -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
<!-- process: own -->
`readMemory` and `writeCode` move any number of bytes, a window of the port's scratch region at a time. The program runs
itself as a traced child and, at its creation, reads the first page of its image whole and a window at a time, writes more
than a window into that page and reads it back, then stops debugging the child and ends it. `DebugPort` drives the Win32
debug API, which only Windows provides.

```maxon
let EventBudgetMs = 10000

let PageBytes = 4096

let WindowBytes = 512

let WrittenAt = 0x800

let WrittenBytes = 600

let PatternPeriod = 251

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		sleep(60000)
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
	let report = match port.waitEvent(EventBudgetMs) 'event'
		processCreated(_, _, process, _, imageBase, _) gives transfers(port, process: process, imageBase: imageBase)
		timedOut or
		threadCreated or
		threadExited or
		processExited or
		libraryLoaded or
		exception or
		other gives "the child's first event was not its creation"
	end 'event'
	print("{report}\n")
	print("detached {port.detach(pid as DebuggeeProcessId)}\n")
	port.close()
	pin.release()
	let ended = match child.endTree() 'treeEnd'
		ended gives true
		survived or
		refused or
		unconfirmed gives false
	end 'treeEnd'
	child.release()
	if not ended then return 4
	return 0
end 'main'

function transfers(port DebugPort, process DebugHandle, imageBase DebuggeeAddress) returns String
	let whole = try port.readMemory(process, address: imageBase, count: PageBytes) otherwise return "the page is unreadable"
	var windows = ByteArray.create(0)
	var at = imageBase
	while windows.count() < PageBytes 'windows'
		windows.append(try port.readMemory(process, address: at, count: WindowBytes) otherwise return "a window is unreadable")
		at = try at + WindowBytes otherwise return "a window past the address space"
	end 'windows'
	var pattern = ByteArray.create(0)
	for index in 0 upto WrittenBytes 'fill'
		pattern.push((index mod PatternPeriod) as Byte)
	end 'fill'
	let target = try imageBase + WrittenAt otherwise return "the write is past the address space"
	try port.writeCode(process, address: target, content: pattern) otherwise return "the write was refused"
	let back = try port.readMemory(process, address: target, count: WrittenBytes) otherwise return "the written bytes are unreadable"
	return "read {whole.count()}, starts MZ {startsMz(whole)}, as its windows {same(whole, other: windows)}; wrote {pattern.count()}, read back {same(back, other: pattern)}"
end 'transfers'

function startsMz(bytes ByteArray) returns bool
	let m = try bytes.get(0) otherwise return false
	let z = try bytes.get(1) otherwise return false
	return m == 0x4D and z == 0x5A
end 'startsMz'

function same(bytes ByteArray, other ByteArray) returns bool
	if bytes.count() != other.count() then return false
	for (index, byte) in bytes.enumerated() 'bytes'
		let theirs = try other.get(index) otherwise return false
		if byte != theirs then return false
	end 'bytes'
	return true
end 'same'
```
```stdout
read 4096, starts MZ true, as its windows true; wrote 600, read back true
detached true
```
```exitcode
0
```

<!-- test: a-debug-port-detach-closes-the-handles-its-events-gave -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
<!-- process: own -->
The system closes the handles a `DebugPortEvent` gives: a thread's when the port answers its `threadExited`, the process's
and its threads' when the port answers `processExited` or stops debugging it. The program runs itself as a traced child,
reads the child's memory through the handle of its creation, stops debugging it, and the same read is refused while the
child still runs. `DebugPort` drives the Win32 debug API, which only Windows provides.

```maxon
let EventBudgetMs = 10000

let ProbeBytes = 2

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 'asTheChild'
		sleep(60000)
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
	let report = match port.waitEvent(EventBudgetMs) 'event'
		processCreated(_, _, process, _, imageBase, _) gives acrossTheDetach(port, process: process, imageBase: imageBase, pid: pid as DebuggeeProcessId)
		timedOut or
		threadCreated or
		threadExited or
		processExited or
		libraryLoaded or
		exception or
		other gives "the child's first event was not its creation"
	end 'event'
	print("{report}\n")
	port.close()
	pin.release()
	let ended = match child.endTree() 'treeEnd'
		ended gives true
		survived or
		refused or
		unconfirmed gives false
	end 'treeEnd'
	child.release()
	if not ended then return 4
	return 0
end 'main'

function acrossTheDetach(port DebugPort, process DebugHandle, imageBase DebuggeeAddress, pid DebuggeeProcessId) returns String
	let before = readable(port, process: process, imageBase: imageBase)
	let detached = port.detach(pid)
	return "readable {before}; detached {detached}; readable {readable(port, process: process, imageBase: imageBase)}"
end 'acrossTheDetach'

function readable(port DebugPort, process DebugHandle, imageBase DebuggeeAddress) returns bool
	_ = try port.readMemory(process, address: imageBase, count: ProbeBytes) otherwise return false
	return true
end 'readable'
```
```stdout
readable true; detached true; readable false
```
```exitcode
0
```

<!-- test: a-debug-port-holds-a-thread-by-the-thread-not-its-handle -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
<!-- process: own -->
A `DebugPort` holds a thread by the thread, not by the value of the handle that named it: once the system closes that
handle, its value names no thread until the system gives it to another handle, perhaps a new thread's, which `suspend`
must then suspend. The program runs itself as a traced child, suspends the child's first thread at its creation, stops
debugging the child, which closes the handles its events gave, and asks the port to suspend through the closed handle,
which the system refuses; the port's close then lets the thread it holds go, and the child runs to its exit within the
wait's bound. `DebugPort` drives the Win32 debug API, which only Windows provides.

```maxon
let EventBudgetMs = 10000

let ResumeBoundMs = 5000

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 then return 0
	let me = try Process.executablePath() otherwise return 1
	let directory = try me.parent() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawnTraceable(Executable.path(me), arguments: childArguments, workingDirectory: WorkingDirectory.at(directory), environment: Environment.inherit, traced: true) otherwise return 2
	let pid = try child.processId() otherwise return 3
	let pin = MachinePin.acquire()
	var port = DebugPort.create()
	let report = match port.waitEvent(EventBudgetMs) 'event'
		processCreated(_, _, _, threadHandle, _, _) gives acrossTheDetach(port, thread: threadHandle, pid: pid as DebuggeeProcessId)
		timedOut or
		threadCreated or
		threadExited or
		processExited or
		libraryLoaded or
		exception or
		other gives "the child's first event was not its creation"
	end 'event'
	print("{report}\n")
	port.close()
	let ran = endedOnItsOwn(child)
	print("the child ran on {ran}\n")
	if not ran then _ = child.endTree()
	pin.release()
	child.release()
	return 0
end 'main'

function acrossTheDetach(port DebugPort, thread DebugHandle, pid DebuggeeProcessId) returns String
	let held = port.suspend(thread)
	let detached = port.detach(pid)
	return "held {held}; detached {detached}; held through the closed handle {port.suspend(thread)}"
end 'acrossTheDetach'

function endedOnItsOwn(child StreamingSubprocess) returns bool
	let status = try child.wait(WaitDeadline.within(ResumeBoundMs as WaitDeadlineMs)) otherwise return false
	return status.isSuccess()
end 'endedOnItsOwn'
```
```stdout
held true; detached true; held through the closed handle false
the child ran on true
```
```exitcode
0
```

<!-- test: a-debug-port-resumes-every-thread-it-holds -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
<!-- process: own -->
`resumeAll` lets every thread the port holds go, through the port's own reference to each, so a thread whose handle the
system has closed is let go too, and the port stays ready. The program runs itself as a traced child, suspends the child's
first thread at its creation, stops debugging the child, which closes that thread's handle, and resumes every thread the
port holds; the child then runs to its exit within the wait's bound while the port is still open. `DebugPort` drives the
Win32 debug API, which only Windows provides.

```maxon
let EventBudgetMs = 10000

let ResumeBoundMs = 5000

function main() returns ExitCode
	let arguments = CommandLine.args()
	if arguments.count() > 1 then return 0
	let me = try Process.executablePath() otherwise return 1
	let directory = try me.parent() otherwise return 1
	var childArguments = StringArray.create(0)
	childArguments.push("child")
	var child = try StreamingSubprocess.spawnTraceable(Executable.path(me), arguments: childArguments, workingDirectory: WorkingDirectory.at(directory), environment: Environment.inherit, traced: true) otherwise return 2
	let pid = try child.processId() otherwise return 3
	let pin = MachinePin.acquire()
	var port = DebugPort.create()
	let held = match port.waitEvent(EventBudgetMs) 'event'
		processCreated(_, _, _, threadHandle, _, _) gives port.suspend(threadHandle)
		timedOut or
		threadCreated or
		threadExited or
		processExited or
		libraryLoaded or
		exception or
		other gives false
	end 'event'
	print("held {held}; detached {port.detach(pid as DebuggeeProcessId)}\n")
	port.resumeAll()
	let ran = endedOnItsOwn(child)
	print("the child ran on {ran}; ready {port.isReady()}\n")
	if not ran then _ = child.endTree()
	port.close()
	pin.release()
	child.release()
	return 0
end 'main'

function endedOnItsOwn(child StreamingSubprocess) returns bool
	let status = try child.wait(WaitDeadline.within(ResumeBoundMs as WaitDeadlineMs)) otherwise return false
	return status.isSuccess()
end 'endedOnItsOwn'
```
```stdout
held true; detached true
the child ran on true; ready true
```
```exitcode
0
```

<!-- test: a-process-trace-dropped-without-close-leaks-nothing -->
A `ProcessTrace` that is never closed is dropped like any record: its reservation is released with it and the leak
gate finds nothing.

```maxon
function main() returns ExitCode
	let trace = ProcessTrace.create()
	print("ready {trace.isReady()}\n")
	return 0
end 'main'
```
```stdout
ready true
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

<!-- test: an-adopted-handle-reads-as-empty-once-released -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
`adopting` puts an existing handle under the box's ownership: it reads back as given, `release` closes it early and
is idempotent, and the drop that follows frees only the box.
`__ManagedHandle.adopting` closes a Win32 handle, which only x64-windows provides, so the other lanes do not run the program.

```maxon
function main() returns ExitCode
	var held = __ManagedHandle.adopting(__Builtins.profileOpenTarget(Process.id()))
	print("{held.handle() != 0}\n")
	held.release()
	held.release()
	print("{held.handle()}\n")
	return 0
end 'main'
```
```stdout
true
0
```
```exitcode
0
```

<!-- test: a-dropped-adopted-handle-closes-the-handle-it-held -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
The box an adopted process handle lives in closes the handle when the last reference drops, with no `release` call:
the process answers a thread walk while the box is alive and answers none through the handle word after the drop.
`__ManagedHandle.adopting` closes a Win32 handle, which only x64-windows provides, so the other lanes do not run the program.

```maxon
function walksThreads(word RegisterWord) returns bool
	let thread = __Builtins.profileNextThread(word, 0)
	__Builtins.profileClose(thread)
	return thread != 0
end 'walksThreads'

function openAndDrop() returns RegisterWord
	let held = __ManagedHandle.adopting(__Builtins.profileOpenTarget(Process.id()))
	let word = held.handle() as RegisterWord
	print("alive {walksThreads(word)}\n")
	return word
end 'openAndDrop'

function main() returns ExitCode
	let word = openAndDrop()
	print("dropped {walksThreads(word)}\n")
	return 0
end 'main'
```
```stdout
alive true
dropped false
```
```exitcode
0
```

<!-- test: error.a-debug-port-cannot-be-frozen -->
A `DebugPort` owns an OS reservation that exactly one holder releases, so it cannot be frozen: every thread
would read a frozen value at once, and a close on one would unmap the pages under another.

```maxon
function main() returns ExitCode
	let shared = freeze(DebugPort.create())
	print("{shared.isReady()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:3:32: 'DebugPort' cannot be frozen: its graph reaches the OS handle '__ManagedPages', which cannot cross to another green thread; a frozen value is read by every thread at once, so it may hold only what crosses between threads. Hold that part in a service, or freeze a value without it
```

<!-- test: error.a-process-trace-cannot-be-frozen -->
A `ProcessTrace` cannot be frozen, for the same reason.

```maxon
function main() returns ExitCode
	_ = freeze(ProcessTrace.create())
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:3:26: 'ProcessTrace' cannot be frozen: its graph reaches the OS handle '__ManagedPages', which cannot cross to another green thread; a frozen value is read by every thread at once, so it may hold only what crosses between threads. Hold that part in a service, or freeze a value without it
```
