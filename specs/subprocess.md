---
feature: subprocess
status: stable
keywords: [subprocess, process, spawn, stdin, stdout, stderr, timeout, exit-code, streaming, async, stdlib]
category: stdlib
---

# Subprocess — the stdlib API

## Documentation

### Overview

`Subprocess` is the synchronous child-process API. The hot path is
`Subprocess.run(.name("git"), arguments: ["status"])`, which captures
stdout/stderr into an `MxCollectedOutput`. For more control, build a
`Configuration` and call `.run()`.

### What this file owns, and what it does not

`subprocess-builtins.md` and `streaming-subprocess.md` drive the RAW
INTRINSIC floor — `__Builtins.subprocessSpawn`, `subprocessWaitCollect`,
`subpReadLine` — and assert what the runtime does with a handle. This file
drives the layer ABOVE it, `stdlib/Subprocess.maxon`'s public surface:
`Subprocess.run` and its defaulted `workingDirectory:` / `deadline:` parameters,
`Executable.name` / `Executable.path`, `Configuration` with `InputSource`,
`MxCollectedOutput` and `match TerminationStatus`, the `SubprocessError` arms,
and `StreamingSubprocess`. A spawn that works at the intrinsic and fails here
is a stdlib-layer defect, which is a distinction the intrinsic cases cannot
draw.

### Reading a streaming child line by line

`StreamingSubprocess.takeStdout()` / `takeStderr()` hand out each stream once, as a `ChildOutputReader`
(`stream-reader.md`): `readLine()` answers `LineOrEnd.line(text)` without the terminator, so a blank line is
`line("")`, and `LineOrEnd.ended` at the end of the stream. A second take of the same stream throws
`SubprocessError.ioFailed`, and a reader read after `release()` throws `StreamError.closed`.
`SubprocessError` answers `timedOut()` for `timeout`.

### Portability

Every case branches on `#if os(Windows)` only to name the shell, so one
program covers both host families. The `unsupported-targets:` restriction on each case
excludes `wasm32-wasi` alone, where the whole API is refused at compile time
with E3074 because WASI has no process-spawn primitive
(`subprocess-unsupported.md` pins that refusal).

### Byte-exact output from a child

A case whose child must write bytes no shell can produce (a NUL) builds them in a `ByteArray` and writes
`String.from(bytes)` with `print` / `printError`: a `String` carries an explicit length, so every byte is
written.

Two cases reach intrinsics with no public replacement — the Windows executable search's answer
(`subprocessResolveOnPath`) and a file descriptor held open (`__ManagedFile.openRead`) — so they compile as
library-tier sources (`<!-- tier: stdlib -->`).

## Tests

These tests verify the synchronous Subprocess path — spawn, working
directory, stdin bytes, output capture, timeout, exit code, stderr-only
collection, and capture of a child that outruns the OS pipe buffer on both
streams at once — plus the streaming handle, the async spawn, and the
byte-transparency of both capture paths.

<!-- test: subprocess-run-collect -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("echo")
		argv.push("hello")
	#else
		let exe = Executable.path(try FilePath.from("/bin/echo") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("hello")
	#endif
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 2
	if not result.succeeded() 'check-success'
		return 3
	end 'check-success'
	if not result.stdout.contains("hello") 'check-stdout'
		return 4
	end 'check-stdout'
	if not result.succeeded() 'check-exit'
		return 5
	end 'check-exit'
	let exitedCleanly = match result.status 'status'
		exited(c) gives c == 0
		signalled gives false
	end 'status'
	if not exitedCleanly 'check-status'
		return 6
	end 'check-status'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-run-path -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("echo")
		argv.push("via-path")
	#else
		let exe = Executable.path(try FilePath.from("/bin/echo") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("via-path")
	#endif
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 3
	if not result.succeeded() 'check-success'
		return 4
	end 'check-success'
	if not result.stdout.contains("via-path") 'check-stdout'
		return 5
	end 'check-stdout'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-cwd -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let cwd = try Directory.currentPath() otherwise panic("no working directory")
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("cd")
	#else
		let exe = Executable.path(try FilePath.from("/bin/pwd") otherwise return 2)
		let argv = StringArray.create(0)
	#endif
	let result = try MxSubprocess.run(exe, arguments: argv, workingDirectory: WorkingDirectory.at(cwd.clone()), deadline: childRunDeadlineMs) otherwise return 2
	if not result.succeeded() 'check-success'
		return 3
	end 'check-success'
	// `cmd /c cd` (Windows) / `pwd` (POSIX) prints the working directory it
	// inherited from us. Compare case-insensitively: Windows paths are
	// case-insensitive, and the child may report the on-disk casing while our
	// process inherited a differently-cased cwd string from its launcher (the
	// mismatch is real — e.g. a shell started in `...\dev\maxon` on a disk
	// whose directory is `...\Dev\maxon`).
	if not result.stdout.toLower().contains(cwd.path.toLower()) 'check-cwd'
		return 4
	end 'check-cwd'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-stdin-bytes -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	// `findstr .` (Windows) / `grep .` (POSIX) echoes any line containing at
	// least one character — i.e. every non-empty line of stdin. We feed it two
	// lines and expect both back on stdout.
	#if os(Windows)
		var c = Configuration.create(Executable.name("findstr"), deadline: childRunDeadlineMs)
	#else
		var c = Configuration.create(Executable.path(try FilePath.from("/usr/bin/grep") otherwise return 2), deadline: childRunDeadlineMs)
	#endif
	var argv = StringArray.create(0)
	argv.push(".")
	c.arguments = argv
	c.standardInput = InputSource.bytes("abc\ndef\n")
	let result = try c.run() otherwise return 2
	if not result.succeeded() 'check-success'
		return 3
	end 'check-success'
	if not result.stdout.contains("abc") 'check-abc'
		return 4
	end 'check-abc'
	if not result.stdout.contains("def") 'check-def'
		return 5
	end 'check-def'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-streaming-roundtrip -->
`StreamingSubprocess` keeps the child's pipes open and drives stdio
by hand, line by line. We spawn a line-echo child (`findstr "x*"` on
Windows / `/bin/cat` on POSIX — both copy every stdin line straight
to stdout; `x*` is a regex matching any line, including empty ones,
where a bare `^` would be eaten by cmd.exe as its escape character and
fail with "Bad command line"), write three lines, then read each one
back. The read
(`readLine` on the reader `takeStdout()` hands out) PARKS on the OS until a line is available — on
arm64-macOS via a kqueue `EVFILT_READ` registration, on Windows via
an overlapped-I/O path — rather than busy-polling, so
this test runs fast. We `closeStdin()` after the last write so the
child sees EOF and exits, drain the three echoed lines, then
`release()` the handle (the API's `close()`-equivalent) to free the
OS process slot.
```maxon
function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		let argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	var reader = try child.takeStdout() otherwise return 3
	try child.writeStdinLine("alpha") otherwise return 4
	try child.writeStdinLine("beta") otherwise return 4
	try child.writeStdinLine("gamma") otherwise return 4
	// Signal EOF so the child drains its input and exits.
	child.closeStdin()
	let lineA = textOf(try reader.readLine() otherwise return 5)
	let lineB = textOf(try reader.readLine() otherwise return 5)
	let lineC = textOf(try reader.readLine() otherwise return 5)
	if lineA != "alpha" 'check-a'
		child.release()
		return 6
	end 'check-a'
	if lineB != "beta" 'check-b'
		child.release()
		return 7
	end 'check-b'
	if lineC != "gamma" 'check-c'
		child.release()
		return 8
	end 'check-c'
	print("{lineA}\n")
	print("{lineB}\n")
	print("{lineC}\n")
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
alpha
beta
gamma
```

<!-- test: subprocess-streaming-a-blank-line-is-not-the-end-of-the-stream -->
A child's own BLANK line and the end of its stream are different answers, and `readLine` gives
them differently: the blank line is `LineOrEnd.line("")`, and the end of the stream is `LineOrEnd.ended`.
The line-echo child of the case above is handed `alpha`, an empty line and `gamma`; the three come back as
three lines, and the read past them is the end.
```maxon
function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives "[{text}]"
		ended gives "ended"
	end 'read'
end 'shown'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		let argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	var reader = try child.takeStdout() otherwise return 3
	try child.writeStdinLine("alpha") otherwise return 4
	try child.writeStdinLine("") otherwise return 4
	try child.writeStdinLine("gamma") otherwise return 4
	child.closeStdin()
	let lineA = shown(try reader.readLine() otherwise return 5)
	let blank = shown(try reader.readLine() otherwise return 6)
	let lineC = shown(try reader.readLine() otherwise return 7)
	let past = shown(try reader.readLine() otherwise return 8)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{lineA}\n{blank}\n{lineC}\nthen: {past}\n")
	return 0
end 'main'
```
```stdout
[alpha]
[]
[gamma]
then: ended
```
```exitcode
0
```

<!-- test: subprocess-streaming-a-direct-write-is-refused-while-a-payload-is-queued -->
<!-- tier: stdlib -->
A payload queued for a child's stdin is pushed in chunks through a write end that is not allowed to block, so a
direct `writeStdin` while it is pending would interleave with it and could meet a full pipe it cannot wait on. The
write is refused, whatever the child reads: `SubprocessError.ioFailed` names the queued payload. Closing stdin
drops the queue and lets the child end.
```maxon
function directWriteRefusal(child StreamingSubprocess) returns String
	try child.writeStdin("direct\n") otherwise (e) 'refused'
		return e.displayReason()
	end 'refused'
	return "accepted"
end 'directWriteRefusal'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		let argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	try child.queueStdin("queued\n") otherwise return 4
	print("{directWriteRefusal(child)}\n")
	child.closeStdin()
	_ = try child.wait() otherwise return 5
	child.release()
	return 0
end 'main'
```
```stdout
I/O failed: a payload is already queued for the child's stdin
```
```exitcode
0
```

<!-- test: subprocess-streaming-a-second-queued-payload-is-refused-while-the-first-is-pending -->
<!-- tier: stdlib -->
A queued payload is copied into a buffer the handle owns, with a cursor and a count, so a second `queueStdin`
while the first is pending would replace what has not been pushed. It is refused the same way a direct write
is, and the first payload stays queued: closing stdin ends the child.
```maxon
function secondQueueRefusal(child StreamingSubprocess) returns String
	try child.queueStdin("second\n") otherwise (e) 'refused'
		return e.displayReason()
	end 'refused'
	return "accepted"
end 'secondQueueRefusal'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		let argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	try child.queueStdin("first\n") otherwise return 4
	print("{secondQueueRefusal(child)}\n")
	child.closeStdin()
	_ = try child.wait() otherwise return 5
	child.release()
	return 0
end 'main'
```
```stdout
I/O failed: a payload is already queued for the child's stdin
```
```exitcode
0
```

<!-- test: subprocess-streaming-an-empty-queued-payload-still-refuses-a-direct-write -->
<!-- tier: stdlib -->
An empty payload is still a queued payload: it is pushed, spends no bytes and closes stdin, so until then a direct
`writeStdin` would interleave with the push. The write is refused the way it is for a payload with bytes.
```maxon
function directWriteRefusal(child StreamingSubprocess) returns String
	try child.writeStdin("direct\n") otherwise (e) 'refused'
		return e.displayReason()
	end 'refused'
	return "accepted"
end 'directWriteRefusal'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		let argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	try child.queueStdin("") otherwise return 4
	print("{directWriteRefusal(child)}\n")
	child.closeStdin()
	_ = try child.wait() otherwise return 5
	child.release()
	return 0
end 'main'
```
```stdout
I/O failed: a payload is already queued for the child's stdin
```
```exitcode
0
```

<!-- test: subprocess-streaming-spawn-from-green-thread -->
The case above spawns from `main`, i.e. from the OS thread's own stack. This
one spawns the identical child from inside an `async` body, i.e. from a GREEN
THREAD — and that is a genuinely different code path, not a restatement.
Every heavyweight Win32 call the runtime makes is routed onto the P's 64 KB
system stack, and the switch is emitted as a *conditional*: a green thread
takes the switching arm, the main thread takes a straight-through arm. Any
register the switching arm disturbs and the straight-through arm does not is
therefore a defect that is INVISIBLE from `main` and fatal from a green
thread — which is exactly the shape of the defect this case pins: a switch
that clobbers RAX while the overlapped-pipe setup holds its `CreateNamedPipeW`
open-mode there. This case is the one that drives a streaming spawn off the
main thread.
```maxon
typealias StepCode = int(0 to 9)

function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function echoFromGreenThread() returns StepCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		let argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	var reader = try child.takeStdout() otherwise return 3
	try child.writeStdinLine("alpha") otherwise return 4
	// Signal EOF so the child drains its input and exits.
	child.closeStdin()
	let lineA = textOf(try reader.readLine() otherwise return 5)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	if lineA != "alpha" 'check-a'
		return 6
	end 'check-a'
	print("{lineA}\n")
	return 0
end 'echoFromGreenThread'

function main() returns ExitCode
	let g = async echoFromGreenThread()
	let step = await g
	print("step={step}\n")
	if step != 0 'failed'
		return 1
	end 'failed'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
alpha
step=0
```

<!-- test: subprocess-timeout-kill -->
```maxon
function main() returns ExitCode
	// `ping 127.0.0.1 -n 30` (Windows) / `sleep 30` (POSIX) waits ~30 seconds;
	// we kill it after 200ms.
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("ping")
		argv.push("127.0.0.1")
		argv.push("-n")
		argv.push("30")
	#else
		let exe = Executable.path(try FilePath.from("/bin/sleep") otherwise return 1)
		var argv = StringArray.create(0)
		argv.push("30")
	#endif
	let cwd = try Directory.currentPath() otherwise panic("no working directory")
	var sawTimeout = false
	try MxSubprocess.run(exe, arguments: argv, workingDirectory: WorkingDirectory.at(cwd), deadline: 200) otherwise (e) 'handler'
		match e 'kind'
			timeout then sawTimeout = true
			executableNotFound then sawTimeout = false
			foundRelativeToWorkingDirectory then sawTimeout = false
			spawnFailed then sawTimeout = false
			busy then sawTimeout = false
			ioFailed then sawTimeout = false
			outputTooLong or
			inputTooLarge then sawTimeout = false
			statusLost or
			outputHeld then sawTimeout = false
			treeNotEnded then sawTimeout = false
			detachRefused then sawTimeout = false
		end 'kind'
	end 'handler'
	if sawTimeout 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-timeout-carries-the-partial-output -->
<!-- manual: runs 2.2 s: a deadline of seconds on a child that writes and then sleeps, which is waiting -->
⭐⭐ **A DEADLINE DOES NOT DESTROY WHAT THE CHILD ALREADY SAID.** The runtime hands back the bytes it
collected before the kill exactly as it does on a clean exit, so `SubprocessError.timeout` carries them:
`timeout(elapsedMs, stdout, stderr)`. Without that payload the collected buffers would be decoded and then
dropped on the floor when the throw fired, and every caller would render a timeout as a bare
"timed out after Nms" — which is the same text whether the child was wedged before it started or died
one line short of finishing, and tells a reader nothing about which.

The child here prints `alpha`, flushes, and then sleeps far past the deadline; only the `timeout` arm
can hand `alpha` back, so a green here is a statement about the payload and about the arm at once.
```maxon
function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("echo")
		argv.push("alpha")
		argv.push("&")
		argv.push("ping")
		argv.push("127.0.0.1")
		argv.push("-n")
		argv.push("30")
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 1)
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("echo alpha; sleep 30")
	#endif
	let cwd = try Directory.currentPath() otherwise panic("no working directory")
	var partial = ""
	try MxSubprocess.run(exe, arguments: argv, workingDirectory: WorkingDirectory.at(cwd), deadline: 2000) otherwise (e) 'handler'
		partial = match e 'kind'
			timeout(_, out, _) gives out.clone()
			executableNotFound or
			foundRelativeToWorkingDirectory or
			spawnFailed or
			busy or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused gives ""
		end 'kind'
	end 'handler'
	if partial.contains("alpha") 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-a-deadline-ends-the-grandchild-the-child-started -->
<!-- manual: runs 6.1 s alone on x64 Windows: a deadline of seconds on a child whose grandchild outlives it, which is waiting -->
⭐⭐ **A DEADLINE ENDS THE CHILD'S WHOLE PROCESS TREE, A GRANDCHILD THAT LEADS ITS OWN PROCESS GROUP
INCLUDED.** On Linux and macOS every Maxon program leads a process group
of its own, so a child that is itself a Maxon program starts its grandchild outside the group the child leads. A kill that reaches only the child's group leaves that grandchild running,
reparented, after the parent was told the tree had ended. On Linux the run's reaper holds the grandchild, and the deadline ends
it. On macOS the grandchild leads the group of the child's own run, whose anchor ends it when the child is killed, and the
deadline waits for that anchor.

The case runs itself three ways. The child starts a grandchild that sleeps far past every deadline, prints the
grandchild's identity, read from a handle it opens while it holds the grandchild, and waits for it. The parent passes both
deadlines, `wait(WaitDeadline.within(...))` on a streaming child and `deadline:` on a collected run, and after each it gives
the grandchild of that identity a second to be gone.
```maxon
let sleeperMs = 30000

let deadlineMs = 2000

let graceMs = 1000

function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function argumentsFor(mode String) returns StringArray
	var argv = StringArray.create(0)
	argv.push(mode.clone())
	return argv
end 'argumentsFor'

function startGrandchild(me Executable) returns ExitCode
	var grandchild = try StreamingSubprocess.spawn(me, arguments: argumentsFor("grandchild")) otherwise return 3
	let held = try grandchild.openProcess() otherwise return 4
	print("{held.identity()}\n")
	held.close()
	_ = try grandchild.wait() otherwise return 5
	grandchild.release()
	return 0
end 'startGrandchild'

function grandchildFrom(line String) returns ProcessIdentity
	return try ProcessIdentity.fromString(line.trim()) otherwise panic("the child prints the grandchild's identity before the deadline: {line}")
end 'grandchildFrom'

function streamingVerdict(me Executable) returns String throws MxSubprocessError
	var child = try StreamingSubprocess.spawn(me, arguments: argumentsFor("child"))
	var reader = try child.takeStdout()
	let grandchild = grandchildFrom(textOf(try reader.readLine() otherwise panic("the child's stdout is readable")))
	var timedOut = false
	try child.wait(WaitDeadline.within(deadlineMs)) otherwise (e) 'expired'
		timedOut = e.timedOut()
	end 'expired'
	child.release()
	return "wait: timed out {timedOut}, grandchild ended {endedOrLeft(grandchild)}"
end 'streamingVerdict'

// endedOrLeft says whether the grandchild ended within the grace; one that did not is ended by its own kill, so that nothing
// outlives the case.
function endedOrLeft(grandchild ProcessIdentity) returns bool
	let found = try grandchild.waitExit(WaitDeadline.within(graceMs)) otherwise panic("the wait for the end of the grandchild failed")
	let endedInTime = match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
	if not endedInTime then endLeft(grandchild)
	return endedInTime
end 'endedOrLeft'

// endLeft kills a grandchild that was found running; one that has ended since no longer opens, and is left.
function endLeft(grandchild ProcessIdentity)
	let handle = try grandchild.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("the grandchild that the deadline left could not be opened")
	end 'unopened'
	try handle.kill() otherwise panic("the grandchild that the deadline left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(graceMs)) otherwise panic("the grandchild that the deadline left was not waited for")
	handle.close()
end 'endLeft'

function collectedVerdict(me Executable) returns String
	var partial = ""
	var timedOut = false
	try MxSubprocess.run(me, arguments: argumentsFor("child"), deadline: deadlineMs) otherwise (e) 'expired'
		timedOut = e.timedOut()
		partial = match e 'kind'
			timeout(_, out, _) gives out.clone()
			executableNotFound or
			foundRelativeToWorkingDirectory or
			spawnFailed or
			busy or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused gives ""
		end 'kind'
	end 'expired'
	return "deadline: timed out {timedOut}, grandchild ended {endedOrLeft(grandchildFrom(partial))}"
end 'collectedVerdict'

function main() returns ExitCode
	let me = Executable.path(try Process.executablePath() otherwise return 2)
	let args = CommandLine.args()
	let mode = try args.get(1) otherwise ""
	if mode == "grandchild" 'sleeper'
		sleep(sleeperMs)
		return 0
	end 'sleeper'
	if mode == "child" 'child'
		return startGrandchild(me)
	end 'child'
	print("{try streamingVerdict(me) otherwise return 6}\n")
	print("{collectedVerdict(me)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
wait: timed out true, grandchild ended true
deadline: timed out true, grandchild ended true
```

<!-- test: subprocess-endtree-ends-the-grandchild-the-child-started -->
**`endTree()` ENDS THE CHILD'S WHOLE PROCESS TREE AT ONCE, THE KILL A DEADLINE SENDS WITHOUT WAITING FOR ONE.**
The case runs itself three ways. The child starts a grandchild that sleeps far past the case, prints the
grandchild's process id and waits for it. The parent reads the id, calls `endTree()` on the still-running child, and
gives the grandchild two seconds to be gone. The call answers only once the child itself is gone, so the parent's own
`pollExit()` right after it reports the child as exited. On macOS the grandchild, which the child's own run starts, leads
that run's group, whose anchor ends it when the child is killed, and the end waits for that anchor.
```maxon
let sleeperMs = 30000

let graceMs = 2000

function grandchildIdFrom(line String) returns Pid throws ParseError
	return try Pid.fromString(line.trim())
end 'grandchildIdFrom'

function endsWithinGrace(handle ProcessHandle) returns bool
	let found = try handle.waitExit(WaitDeadline.within(graceMs)) otherwise panic("the wait for the end of the grandchild failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endsWithinGrace'

function argumentsFor(mode String) returns StringArray
	var argv = StringArray.create(0)
	argv.push(mode.clone())
	return argv
end 'argumentsFor'

function startGrandchild(me Executable) returns ExitCode
	var grandchild = try StreamingSubprocess.spawn(me, arguments: argumentsFor("grandchild")) otherwise return 3
	let pid = try grandchild.processId() otherwise return 4
	print("{pid}\n")
	_ = try grandchild.wait() otherwise return 5
	grandchild.release()
	return 0
end 'startGrandchild'

function exited(poll ExitPoll) returns bool
	return match poll 'seen'
		running gives false
		reapedElsewhere or
		ended gives true
	end 'seen'
end 'exited'

function treeEndedCleanly(found TreeEnd) returns bool
	return match found 'seen'
		ended gives true
		left gives false
	end 'seen'
end 'treeEndedCleanly'

function main() returns ExitCode
	let me = Executable.path(try Process.executablePath() otherwise return 2)
	let args = CommandLine.args()
	let mode = try args.get(1) otherwise ""
	if mode == "grandchild" 'sleeper'
		sleep(sleeperMs)
		return 0
	end 'sleeper'
	if mode == "child" 'child'
		return startGrandchild(me)
	end 'child'
	var child = try StreamingSubprocess.spawn(me, arguments: argumentsFor("child")) otherwise return 6
	var reader = try child.takeStdout() otherwise return 7
	let read = try reader.readLine() otherwise return 7
	let announced = match read 'read'
		line(text) gives text.clone()
		ended gives ""
	end 'read'
	let pid = try grandchildIdFrom(announced) otherwise panic("the child prints the grandchild's id")
	let grandchild = try Process.open(pid) otherwise panic("the grandchild {pid} had ended before it was opened")
	let treeEnded = treeEndedCleanly(child.endTree())
	let grandchildEnded = endsWithinGrace(grandchild)
	print("tree ended {treeEnded}, child exited {exited(child.pollExit())}, grandchild ended {grandchildEnded}\n")
	if not grandchildEnded then endLeftover(grandchild)
	grandchild.close()
	child.release()
	return 0
end 'main'

function endLeftover(handle ProcessHandle)
	try handle.kill() otherwise panic("the grandchild that the end left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(graceMs)) otherwise panic("the grandchild that the end left was not waited for")
end 'endLeftover'
```
```exitcode
0
```
```stdout
tree ended true, child exited true, grandchild ended true
```

<!-- test: subprocess-a-deadline-ends-the-sleep-the-shell-was-forking -->
<!-- process: own -->
<!-- unsupported-targets: x64-windows -->
A deadline can fall while the child's shell is forking its `sleep`. The case runs a hundred shells, each
under a deadline of a different number of milliseconds so that the kill lands at every stage of the shell's
start, and after each deadline asks for the live descendants of the program: the shell and the `sleep` it
forked are ended and awaited, so there are none.
```maxon
let Laps = 100

let DeadlineSpanMs = 25

function main() returns ExitCode
	let armed = try Process.endDescendants() otherwise (unended) 'unended1'
		panic("the descendants did not end: {unended.text()}")
	end 'unended1'
	let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
	var timedOut = 0 as Count
	var leaked = 0 as Count
	var lap = 0 as Count
	while lap < Laps 'laps'
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("echo hello; sleep 60")
		try MxSubprocess.run(exe, arguments: argv, deadline: (1 + lap mod DeadlineSpanMs) as WaitDeadlineMs) otherwise (e) 'expired'
			if e.timedOut() 'counted'
				timedOut = try timedOut + 1 otherwise panic("out of range")
			end 'counted'
		end 'expired'
		let ended2 = try Process.endDescendants() otherwise (unended) 'unended2'
			panic("the descendants did not end: {unended.text()}")
		end 'unended2'
		leaked = try leaked + ended2.count() otherwise panic("out of range")
		lap = lap + 1
	end 'laps'
	print("armed={armed.count()} laps={lap} timedOut={timedOut} leaked={leaked}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
armed=0 laps=100 timedOut=100 leaked=0
```

<!-- test: subprocess-a-tree-end-stops-a-shell-waiting-on-its-sleep-before-it-ends-the-sleep -->
<!-- manual: runs 3.3 s on a quiet machine of twelve processors, 8.0 s under WSL and 12 to 18 s on CI's loaded ones, past the ten seconds a test's executable has: it ends the process trees of two hundred shells while busy shells keep every core taken, which is waiting -->
<!-- process: own -->
<!-- unsupported-targets: x64-windows -->
A shell that has forked its `sleep` and waits on it runs its next command the moment that `sleep` dies,
unless the tree end has stopped the shell first. The case ends the tree of two hundred such shells at every
stage of their start, while busy shells keep every core taken. A shell whose next command records that it
ran must not have run, and every end answers `ended`: a shell found already exiting is awaited and reported
ended, never `left`.
```maxon
let Laps = 200

let BusyShells = 12

let StartSpanMs = 7

typealias ChildArray = Array with StreamingSubprocess

function spawnShell(script String) returns StreamingSubprocess throws MxSubprocessError
	let exe = Executable.path(try FilePath.from("/bin/sh") otherwise panic("/bin/sh is a path"))
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push(script.clone())
	return try StreamingSubprocess.spawn(exe, arguments: argv)
end 'spawnShell'

function main() returns ExitCode
	let armed = try Process.endDescendants() otherwise (unended) 'unended3'
		panic("the descendants did not end: {unended.text()}")
	end 'unended3'
	var busy = ChildArray.create(0)
	var ended = 0 as Count
	var ranOn = 0 as Count
	var lap = 0 as Count
	for _ in 0 upto BusyShells 'load'
		busy.push(try spawnShell("while :; do :; done") otherwise return 3)
	end 'load'
	while lap < Laps 'laps'
		let markerName = "shell-ran-after-its-sleep-{lap}"
		let marker = try FilePath.from(markerName) otherwise return 5
		var child = try spawnShell("echo hello; sleep 60; : > {markerName}") otherwise return 4
		let delayMs = (lap mod StartSpanMs) as Milliseconds
		lap = lap + 1
		if delayMs > 0 'staggered'
			sleep(delayMs)
		end 'staggered'
		let found = child.endTree()
		match found 'seen'
			ended then ended = try ended + 1 otherwise panic("out of range")
			left then print("lap {lap}: {found.displayReason()}\n")
		end 'seen'
		child.release()
		if File.exists(marker) 'ran'
			ranOn = try ranOn + 1 otherwise panic("out of range")
			try File.delete(marker) otherwise return 6
		end 'ran'
	end 'laps'
	for mutates shell in busy 'unload'
		_ = shell.endTree()
		shell.release()
	end 'unload'
	let ended4 = try Process.endDescendants() otherwise (unended) 'unended4'
		panic("the descendants did not end: {unended.text()}")
	end 'unended4'
	let leaked = ended4.count()
	print("armed={armed.count()} laps={lap} ended={ended} ranOn={ranOn} leaked={leaked}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
armed=0 laps=200 ended=200 ranOn=0 leaked=0
```

<!-- test: subprocess-the-tree-end-awaits-a-process-the-shell-left-in-its-group -->
<!-- process: own -->
<!-- unsupported-targets: x64-windows -->
A shell that backgrounds a `sleep` and exits leaves it in the group the shell led, with no live parent. The
tree end finds it through the group and awaits its end as it does a child's, so asking for the program's
live descendants right after each tree end finds none.
```maxon
let Laps = 50

let ShellExitsWithinMs = 10000

function exitedInTime(shell ProcessHandle) returns bool
	let found = try shell.waitExit(WaitDeadline.within(ShellExitsWithinMs)) otherwise panic("the wait for the shell's end failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'exitedInTime'

function treeEndedCleanly(found TreeEnd) returns bool
	return match found 'seen'
		ended gives true
		left gives false
	end 'seen'
end 'treeEndedCleanly'

function main() returns ExitCode
	let armed = try Process.endDescendants() otherwise (unended) 'unended5'
		panic("the descendants did not end: {unended.text()}")
	end 'unended5'
	let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
	var endedCleanly = 0 as Count
	var leaked = 0 as Count
	var lap = 0 as Count
	while lap < Laps 'laps'
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("sleep 60 </dev/null >/dev/null 2>&1 & exit 0")
		var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
		let shell = try child.openProcess() otherwise return 4
		let exited = exitedInTime(shell)
		shell.close()
		if not exited then return 5
		if treeEndedCleanly(child.endTree()) 'cleanly'
			endedCleanly = try endedCleanly + 1 otherwise panic("out of range")
		end 'cleanly'
		child.release()
		let ended6 = try Process.endDescendants() otherwise (unended) 'unended6'
			panic("the descendants did not end: {unended.text()}")
		end 'unended6'
		leaked = try leaked + ended6.count() otherwise panic("out of range")
		lap = lap + 1
	end 'laps'
	print("armed={armed.count()} laps={lap} endedCleanly={endedCleanly} leaked={leaked}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
armed=0 laps=50 endedCleanly=50 leaked=0
```

<!-- test: subprocess-the-tree-end-of-a-reaped-child-awaits-what-its-group-left -->
<!-- process: own -->
<!-- unsupported-targets: x64-windows -->
`the-tree-end-awaits-a-process-the-shell-left-in-its-group`'s subject with the shell already reaped. Its
pid is no longer a process, but the group it led still holds the backgrounded `sleep`, so the tree end
finds that `sleep` through the group and awaits its end, and asking for the program's live descendants
right after each tree end finds none.
```maxon
let Laps = 50

function treeEndedCleanly(found TreeEnd) returns bool
	return match found 'seen'
		ended gives true
		left gives false
	end 'seen'
end 'treeEndedCleanly'

function main() returns ExitCode
	let armed = try Process.endDescendants() otherwise (unended) 'unended7'
		panic("the descendants did not end: {unended.text()}")
	end 'unended7'
	let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
	var endedCleanly = 0 as Count
	var leaked = 0 as Count
	var lap = 0 as Count
	while lap < Laps 'laps'
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("sleep 60 </dev/null >/dev/null 2>&1 & exit 0")
		var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
		_ = try child.wait() otherwise return 4
		if treeEndedCleanly(child.endTree()) 'cleanly'
			endedCleanly = try endedCleanly + 1 otherwise panic("out of range")
		end 'cleanly'
		child.release()
		let ended8 = try Process.endDescendants() otherwise (unended) 'unended8'
			panic("the descendants did not end: {unended.text()}")
		end 'unended8'
		leaked = try leaked + ended8.count() otherwise panic("out of range")
		lap = lap + 1
	end 'laps'
	print("armed={armed.count()} laps={lap} endedCleanly={endedCleanly} leaked={leaked}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
armed=0 laps=50 endedCleanly=50 leaked=0
```

<!-- test: subprocess-the-tree-end-of-a-reaped-child-ends-the-group-members-own-group-children -->
<!-- process: own -->
<!-- unsupported-targets: x64-windows -->
`the-tree-end-of-a-reaped-child-awaits-what-its-group-left`'s subject with a member of the reaped shell's group
that has started a child of its own in an attached run. That child is in no group the shell led (on Linux it leads a
group of its own, and on macOS it is in the group of its run's anchor), and its run's tree ends with the member: on
Linux it descends from the member, and the tree end ends it with the member; on macOS the run's anchor ends it once
the member has ended, and the tree end waits for that anchor. The sleeper has ended once the end returns, and asking for
the program's live descendants right after finds none.
```maxon
let SleeperLifeMs = 60000

function treeEndedCleanly(found TreeEnd) returns bool
	return match found 'seen'
		ended gives true
		left gives false
	end 'seen'
end 'treeEndedCleanly'

function argumentsFor(mode String) returns StringArray
	var argv = StringArray.create(0)
	argv.push(mode.clone())
	return argv
end 'argumentsFor'

function main() returns ExitCode
	let exePath = try Process.executablePath() otherwise return 2
	let me = Executable.path(exePath.clone())
	let mode = (try CommandLine.args().get(1) otherwise "").clone()
	if mode == "sleeper" 'sleeper'
		sleep(SleeperLifeMs)
		return 0
	end 'sleeper'
	if mode == "member" 'member'
		var sleeper = try StreamingSubprocess.spawn(me, arguments: argumentsFor("sleeper")) otherwise return 3
		let held = try sleeper.openProcess() otherwise return 4
		print("ready {held.identity()}\n")
		held.close()
		sleep(SleeperLifeMs)
		sleeper.release()
		return 0
	end 'member'
	let armed = try Process.endDescendants() otherwise (unended) 'unended9'
		panic("the descendants did not end: {unended.text()}")
	end 'unended9'
	let sh = Executable.path(try FilePath.from("/bin/sh") otherwise return 4)
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push("\"$0\" member & exit 0")
	argv.push("{exePath.path}")
	var shell = try StreamingSubprocess.spawn(sh, arguments: argv) otherwise return 5
	var reader = try shell.takeStdout() otherwise return 6
	let read = try reader.readLine() otherwise return 6
	let ready = match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
	_ = try shell.wait() otherwise return 7
	let endedCleanly = treeEndedCleanly(shell.endTree())
	let sleeper = try ProcessIdentity.fromString(ready.trim().replace("ready ", with: "")) otherwise panic("the member prints its child's identity: {ready}")
	let sleeperEnded = endedOrLeft(sleeper)
	shell.release()
	let ended10 = try Process.endDescendants() otherwise (unended) 'unended10'
		panic("the descendants did not end: {unended.text()}")
	end 'unended10'
	let leaked = ended10.count()
	print("armed={armed.count()} endedCleanly={endedCleanly} leaked={leaked} sleeperEnded={sleeperEnded}\n")
	return 0
end 'main'

// endedOrLeft says whether the sleeper has ended, which the tree end waited for before it returned; one that has not is ended by
// its own kill, so that nothing outlives the case.
function endedOrLeft(sleeper ProcessIdentity) returns bool
	let ended = try sleeper.hasEnded() otherwise panic("the sleeper's end could not be asked")
	if not ended then endLeft(sleeper)
	return ended
end 'endedOrLeft'

// endLeft kills a sleeper that was found running; one that has ended since no longer opens, and is left.
function endLeft(sleeper ProcessIdentity)
	let handle = try sleeper.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("the sleeper that was left could not be opened")
	end 'unopened'
	try handle.kill() otherwise panic("the sleeper that was left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(SleeperLifeMs)) otherwise panic("the sleeper that was left was not waited for")
	handle.close()
end 'endLeft'
```
```exitcode
0
```
```stdout
armed=0 endedCleanly=true leaked=0 sleeperEnded=true
```

<!-- test: subprocess-a-deadline-ends-the-process-the-child-started-detached -->
**A DEADLINE ENDS THE PROCESS THE CHILD STARTED DETACHED.** Detaching is stated at the spawn, with `runDetached()`. A
process that a run's child starts detached belongs to the run's tree: on Windows it leaves the job that holds the child
but stays in the run's outer job, which nothing leaves, and whose members are the tree; on Linux the run's reaper holds
it, and the deadline ends it. On macOS the tree is the process groups the run holds, and a detached process leads a
session of its own, so the deadline leaves it there. (A program's own `runDetached()` belongs to none of its runs.)

The case runs itself three ways. The child starts a detached grandchild, prints the identity of the handle its start
gives and sleeps far past the deadline. The parent ends the child with a `deadline:` and asks the grandchild of that
identity: it is gone. A grandchild that survived is ended through its identity, and its end waited for, so no process
outlives the case.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let childSleepMs = 30000

let detachedLifeMs = 30000

let deadlineMs = 1000

let endBoundMs = 5000

// survivedTheDeadline says whether the detached grandchild still runs after the deadline; one that does is ended by its own kill,
// so that nothing outlives the case.
function survivedTheDeadline(grandchild ProcessIdentity) returns bool
	let ended = try grandchild.hasEnded() otherwise panic("the end of the detached grandchild could not be asked")
	if not ended then endLeft(grandchild)
	return not ended
end 'survivedTheDeadline'

// endLeft kills a grandchild that was found running; one that has ended since no longer opens, and is left.
function endLeft(grandchild ProcessIdentity)
	let handle = try grandchild.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("the detached grandchild that the deadline left could not be opened")
	end 'unopened'
	try handle.kill() otherwise panic("the detached grandchild that the deadline left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(endBoundMs)) otherwise panic("the detached grandchild that the deadline left was not waited for")
	handle.close()
end 'endLeft'

function argumentsFor(mode String) returns StringArray
	var argv = StringArray.create(0)
	argv.push(mode.clone())
	return argv
end 'argumentsFor'

function startDetached(me Executable) returns ExitCode
	var config = Configuration.create(me, deadline: childRunDeadlineMs)
	config.arguments = argumentsFor("detached")
	let detached = try config.runDetached() otherwise return 3
	print("{detached.identity()}\n")
	detached.close()
	sleep(childSleepMs)
	return 0
end 'startDetached'

function main() returns ExitCode
	let me = Executable.path(try Process.executablePath() otherwise return 2)
	let args = CommandLine.args()
	let mode = try args.get(1) otherwise ""
	if mode == "detached" 'sleeper'
		sleep(detachedLifeMs)
		return 0
	end 'sleeper'
	if mode == "child" 'child'
		return startDetached(me)
	end 'child'
	var partial = ""
	var timedOut = false
	try MxSubprocess.run(me, arguments: argumentsFor("child"), deadline: deadlineMs) otherwise (e) 'expired'
		timedOut = e.timedOut()
		partial = match e 'kind'
			timeout(_, out, _) gives out.clone()
			executableNotFound or
			foundRelativeToWorkingDirectory or
			spawnFailed or
			busy or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused gives ""
		end 'kind'
	end 'expired'
	let grandchild = try ProcessIdentity.fromString(partial.trim()) otherwise panic("the child prints the detached grandchild's identity before the deadline: {partial}")
	let survived = survivedTheDeadline(grandchild)
	print("timed out {timedOut}, detached grandchild ended with the child's tree {not survived}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
timed out true, detached grandchild ended with the child's tree true
```
```Stdout:arm64-macos
timed out true, detached grandchild ended with the child's tree false
```

<!-- test: subprocess-a-run-that-ends-its-tree-at-the-childs-exit-ends-and-names-what-the-child-left -->
**A RUN THAT ENDS ITS TREE AT ITS CHILD'S EXIT ENDS EVERY PROCESS THE CHILD LEFT RUNNING, AND NAMES IT.** A
`Configuration` whose `endsTreeAtExit` is set ends the child's whole process tree the moment it sees the child exit,
however the child ended, and the result's `exitTreeEnd` is `ended` with each process it ended. A run that does not ask for
it leaves what the child started running, and its `exitTreeEnd` is `notAsked`. The tree is the one a deadline ends: on
Windows the run's job, which a detached process stays in, and on Linux the run's reaper's descendants. On macOS it is the
process groups the run holds, and a detached process leads a session of its own, so the end at the exit leaves it there
(#660's stated limit, which a deadline shares).

The case runs itself four ways. The child detaches a sleeper, prints the identity of the handle its start gives and
ends: by returning, or by a panic. The parent runs it flagged twice, once each way, and unflagged once, and then asks the
sleeper of that identity whether it has ended. A sleeper that is still running is ended through its identity, and its
end waited for, so no process outlives the case.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let sleeperLifeMs = 30000

let endBoundMs = 5000

let sleeperMode = "sleeper"

let childMode = "child"

let panickingMode = "panicking"

function argumentsFor(mode String) returns StringArray
	var argv = StringArray.create(0)
	argv.push(mode.clone())
	return argv
end 'argumentsFor'

// startSleeper is the child: it detaches a sleeper, prints its identity and ends, by a panic where it panics.
function startSleeper(me Executable, panics bool) returns ExitCode
	var config = Configuration.create(me.clone(), deadline: childRunDeadlineMs)
	config.arguments = argumentsFor(sleeperMode)
	let sleeper = try config.runDetached() otherwise return 3
	print("{sleeper.identity()}\n")
	sleeper.close()
	if panics then panic("the child panics once its sleeper runs")
	return 0
end 'startSleeper'

function holds(left DescendantProcessArray, pid Pid) returns bool
	for entry in left 'entries'
		if entry.pid == pid then return true
	end 'entries'
	return false
end 'holds'

function endText(found ExitTreeEnd, pid Pid) returns String
	return match found 'found'
		notAsked gives "not asked"
		ended(left) gives "ended {left.count()}, the sleeper among them {holds(left, pid: pid)}"
		notEnded(left, _) gives "not ended, {left.count()} named"
	end 'found'
end 'endText'

// endedOrLeft says whether the sleeper has ended; one that has not is ended by its own kill, so that no process outlives the case.
function endedOrLeft(sleeper ProcessIdentity) returns bool
	let ended = try sleeper.hasEnded() otherwise panic("the sleeper's end could not be asked")
	if not ended then endLeft(sleeper)
	return ended
end 'endedOrLeft'

// endLeft kills a sleeper that was found running; one that has ended since no longer opens, and is left.
function endLeft(sleeper ProcessIdentity)
	let handle = try sleeper.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("the sleeper that was left could not be opened")
	end 'unopened'
	try handle.kill() otherwise panic("the sleeper that was left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(endBoundMs)) otherwise panic("the sleeper that was left was not waited for")
	handle.close()
end 'endLeft'

function verdict(me Executable, label String, mode String, endsTreeAtExit bool) returns String
	var config = Configuration.create(me.clone(), deadline: childRunDeadlineMs)
	config.arguments = argumentsFor(mode)
	config.endsTreeAtExit = endsTreeAtExit
	let ran = try config.run() otherwise panic("the run of the {label} threw")
	let sleeper = try ProcessIdentity.fromString(ran.stdout.trim()) otherwise panic("the {label} printed no sleeper's identity: {ran.stdout}")
	return "{label}: success {ran.succeeded()}, {endText(ran.exitTreeEnd, pid: sleeper.pid)}, the sleeper has ended {endedOrLeft(sleeper)}"
end 'verdict'

function main() returns ExitCode
	let me = Executable.path(try Process.executablePath() otherwise return 2)
	let mode = (try CommandLine.args().get(1) otherwise "").clone()
	if mode == sleeperMode 'sleeper'
		sleep(sleeperLifeMs)
		return 0
	end 'sleeper'
	if mode == childMode then return startSleeper(me, panics: false)
	if mode == panickingMode then return startSleeper(me, panics: true)
	print("{verdict(me, label: "flagged child", mode: childMode, endsTreeAtExit: true)}\n")
	print("{verdict(me, label: "flagged panicking child", mode: panickingMode, endsTreeAtExit: true)}\n")
	print("{verdict(me, label: "unflagged child", mode: childMode, endsTreeAtExit: false)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
flagged child: success true, ended 1, the sleeper among them true, the sleeper has ended true
flagged panicking child: success false, ended 1, the sleeper among them true, the sleeper has ended true
unflagged child: success true, not asked, the sleeper has ended false
```
```Stdout:arm64-macos
flagged child: success true, ended 0, the sleeper among them false, the sleeper has ended false
flagged panicking child: success false, ended 0, the sleeper among them false, the sleeper has ended false
unflagged child: success true, not asked, the sleeper has ended false
```

<!-- test: subprocess-a-run-that-ends-its-tree-at-the-childs-exit-returns-before-a-holder-of-its-pipe-ends -->
**A PROCESS THAT HOLDS THE RUN'S PIPE PAST THE CHILD'S EXIT ENDS THERE, AND THE RUN RETURNS AT ONCE, NAMING IT.**
Without the end at the exit, a run collects until its output streams end, so a process the child left holding them
holds the run until its deadline, which then throws `timeout`. With `endsTreeAtExit` that process is ended as the run sees
the child exit, the streams end, and the run returns the child's own status, the holder named in `exitTreeEnd`. The child
is a shell that leaves a sleep holding its standard output (on Windows, `cmd` running a script that starts this program
run again as the holder with `start /b`, which shares its standard output and error, and then this program run again as
the child, which waits until the holder has said it runs, each over a connection to the test, which tells the child to go
once it has heard the holder); the run's deadline is far past the end. The shell prints the
holder's identity, which this program, run again by the shell to name the sleep it started, reads from the handle it
opens while the shell holds the sleep (on Windows the holder prints its own).
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let holderLifeMs = 30000

let deadlineMs = 20000

let endBoundMs = 5000

let holderMode = "holder"

let childMode = "child"

let identifyMode = "identify"

#if os(Windows)
	let toldWithinMs = 8000 as SocketDeadlineMs

	let toldReadMost = 64

	let holderSays = "holder"

	let childSays = "child"

	let goSays = "go"

	// waitsForGo reads the one line that the test answers a process with.
	function waitsForGo(mutates client TcpClient) returns bool
		try client.setReadDeadline(toldWithinMs) otherwise return false
		let heard = try client.readSome(toldReadMost) otherwise return false
		return String.from(heard) == goSays
	end 'waitsForGo'

	// tell is what a process says to the test, on the loopback port the test gave it: its text and, for one that is to wait, the
	// go that the test answers it.
	function tell(port String, text String, waits bool) returns bool
		let at = try NetworkPort.fromString(port) otherwise return false
		var client = try TcpClient.connect("127.0.0.1", port: at, deadlineMs: toldWithinMs) otherwise return false
		_ = try client.send(text) otherwise 'unsent'
			try client.close() otherwise ignore
			return false
		end 'unsent'
		let told = not waits or waitsForGo(client)
		try client.close() otherwise ignore
		return told
	end 'tell'

	// holdPipe is the shell's background job on Windows, which shares its standard output and error: it prints its identity, says to
	// the test that it runs, and holds the run's pipe.
	function holdPipe(port String) returns ExitCode
		let own = try Process.open(Process.id()) otherwise return 4
		print("{own.identity()}\n")
		own.close()
		if not tell(port, text: holderSays, waits: false) then return 6
		sleep(holderLifeMs)
		return 0
	end 'holdPipe'

	// waitForHolder is the shell's foreground program on Windows: it ends once the test has told it to go, which it does when the holder
	// has said that it runs.
	function waitForHolder(port String) returns ExitCode
		if not tell(port, text: childSays, waits: true) then return 7
		return 0
	end 'waitForHolder'

	function saidOver(mutates client TcpClient) returns String
		try client.setReadDeadline(toldWithinMs) otherwise panic("the connection takes a deadline")
		let heard = try client.readSome(toldReadMost) otherwise panic("a process did not say what it is")
		return String.from(heard)
	end 'saidOver'

	function tellToGo(mutates client TcpClient)
		_ = try client.send(goSays) otherwise panic("the child cannot be told to go")
	end 'tellToGo'

	// introduce hears the holder and the child, in the order they come, and tells the child to go once both have said that they run.
	function introduce(mutates listener TcpListener)
		var first = try listener.accept() otherwise panic("neither the holder nor the child connected")
		let firstSaid = saidOver(first)
		var second = try listener.accept() otherwise panic("only one of the holder and the child connected")
		let secondSaid = saidOver(second)
		if firstSaid == secondSaid then panic("the holder and the child both said {firstSaid}")
		if firstSaid == childSays 'childFirst'
			tellToGo(first)
		end 'childFirst' else 'holderFirst'
			tellToGo(second)
		end 'holderFirst'
		try first.close() otherwise ignore
		try second.close() otherwise ignore
	end 'introduce'
#else
	let noRendezvous = ""
#endif

// identify prints the identity of the process of the id it is given: the sleep of the shell that runs it, which that shell holds
// running for far longer than this takes.
function identify(id String) returns ExitCode
	let pid = try Pid.fromString(id) otherwise return 5
	let member = try Process.open(pid) otherwise return 6
	print("{member.identity()}\n")
	member.close()
	return 0
end 'identify'

function heldRun(path String, scriptBase String, port String) returns Configuration
	#if os(Windows)
		let script = "{scriptBase}.cmd"
		try File.writeText(try FilePath.from(script) otherwise panic("{script} is no path"), content: "@echo off\r\nstart \"\" /b \"{path}\" {holderMode} {port}\r\n\"{path}\" {childMode} {port}\r\n") otherwise panic("the script {script} cannot be written")
		var config = Configuration.create(Executable.name("cmd.exe"), deadline: childRunDeadlineMs)
		config.arguments.push("/d")
		config.arguments.push("/c")
		config.arguments.push(script.clone())
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sh") otherwise panic("/bin/sh is no path")), deadline: childRunDeadlineMs)
		config.arguments.push("-c")
		config.arguments.push("sleep 30 & \"$0\" {identifyMode} $!")
		config.arguments.push(path.clone())
	#endif
	config.deadline = deadlineMs
	config.endsTreeAtExit = true
	return config
end 'heldRun'

function holds(left DescendantProcessArray, pid Pid) returns bool
	for entry in left 'entries'
		if entry.pid == pid then return true
	end 'entries'
	return false
end 'holds'

function endText(found ExitTreeEnd, pid Pid) returns String
	return match found 'found'
		notAsked gives "not asked"
		ended(left) gives "ended {left.count()}, the holder among them {holds(left, pid: pid)}"
		notEnded(left, _) gives "not ended, {left.count()} named"
	end 'found'
end 'endText'

// endedOrLeft says whether the holder has ended; one that has not is ended by its own kill, so that no process outlives the case.
function endedOrLeft(holder ProcessIdentity) returns bool
	let ended = try holder.hasEnded() otherwise panic("the holder's end could not be asked")
	if not ended then endLeft(holder)
	return ended
end 'endedOrLeft'

// endLeft kills a holder that was found running; one that has ended since no longer opens, and is left.
function endLeft(holder ProcessIdentity)
	let handle = try holder.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("the holder that was left could not be opened")
	end 'unopened'
	try handle.kill() otherwise panic("the holder that was left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(endBoundMs)) otherwise panic("the holder that was left was not waited for")
	handle.close()
end 'endLeft'

function main() returns ExitCode
	let path = try Process.executablePath() otherwise return 2
	let mode = (try CommandLine.args().get(1) otherwise "").clone()
	let argument = (try CommandLine.args().get(2) otherwise "").clone()
	#if os(Windows)
		if mode == holderMode then return holdPipe(argument)
		if mode == childMode then return waitForHolder(argument)
	#endif
	if mode == identifyMode then return identify(argument)
	let area = try Directory.temporary() otherwise panic("the system names no directory of temporary files")
	let scriptBase = area.join("maxon-spec-holder-{Process.id()}").path.clone()
	#if os(Windows)
		var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("the test cannot listen on the loopback")
		try listener.setAcceptDeadline(toldWithinMs) otherwise panic("the listener takes a deadline")
		let port = "{listener.port()}"
		let introducing = async introduce(listener)
	#else
		let port = noRendezvous
	#endif
	let ran = try heldRun(path.path, scriptBase: scriptBase, port: port).run() otherwise panic("the run held by the holder threw")
	#if os(Windows)
		await introducing
		try listener.close() otherwise ignore
		try File.delete(try FilePath.from("{scriptBase}.cmd") otherwise panic("{scriptBase}.cmd is no path")) otherwise panic("the script cannot be deleted")
	#endif
	let holder = try ProcessIdentity.fromString(ran.stdout.trim()) otherwise panic("the child printed no holder's identity: {ran.stdout}")
	print("success {ran.succeeded()}, {endText(ran.exitTreeEnd, pid: holder.pid)}, the holder has ended {endedOrLeft(holder)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
success true, ended 1, the holder among them true, the holder has ended true
```

<!-- test: subprocess-a-run-that-a-deadline-or-a-run-end-ended-is-a-timeout-whether-or-not-it-ends-its-tree-at-the-exit -->
**A DEADLINE OR A `RunEnd` THAT ENDED THE TREE FIRST LEAVES THE END AT THE EXIT NOTHING TO DO.** The run of a child
that outlives its deadline, or whose `RunEnd` has ended, is a `timeout` whether or not it asks to end its tree at the
child's exit: the end that the deadline or the `RunEnd` made is the run's end. The child sleeps far past both.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let lingerMs = 30000

let deadlineMs = 1000

let lingeringMode = "lingering"

function lingeringRun(me Executable) returns Configuration
	var config = Configuration.create(me.clone(), deadline: childRunDeadlineMs)
	config.arguments.push(lingeringMode)
	config.endsTreeAtExit = true
	return config
end 'lingeringRun'

function timedOut(config Configuration) returns bool
	var timedOut = false
	try config.run() otherwise (e) 'ended'
		timedOut = e.timedOut()
	end 'ended'
	return timedOut
end 'timedOut'

function main() returns ExitCode
	let me = Executable.path(try Process.executablePath() otherwise return 2)
	let mode = (try CommandLine.args().get(1) otherwise "").clone()
	if mode == lingeringMode 'lingering'
		sleep(lingerMs)
		return 0
	end 'lingering'
	var deadlined = lingeringRun(me)
	deadlined.deadline = deadlineMs
	print("deadline: timed out {timedOut(deadlined)}\n")
	let runEnd = spawn RunEnd.create()
	_ = try await runEnd.handle.end() otherwise false
	var ended = lingeringRun(me)
	ended.runEnd = RunEndBinding.bound(runEnd.handle)
	print("run end: timed out {timedOut(ended)}\n")
	runEnd.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
deadline: timed out true
run end: timed out true
```

<!-- test: subprocess-a-streaming-child-that-ends-its-tree-at-its-exit-names-what-it-left -->
**A STREAMING CHILD SPAWNED WITH `endsTreeAtExit` ENDS ITS TREE WHEN ITS EXIT IS SEEN.** `exitTreeEnd()` answers what
that end did once a `wait` or a poll has seen the exit: `ended` with the processes it ended. It answers `notAsked` for a
child spawned without the flag, and for one whose tree a `wait`'s deadline or `endTree()` ended first. On macOS the
detached sleeper leads a session of its own, outside the groups the run holds, and the end leaves it (#660's stated
limit). The child prints the identity of the handle its detach gives, and a sleeper of that identity that is still
running is ended through it, so no process outlives the case.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let sleeperLifeMs = 30000

let endBoundMs = 5000

let deadlineMs = 500

let sleeperMode = "sleeper"

let childMode = "child"

let lingeringMode = "lingering"

let quickMode = "quick"

function argumentsFor(mode String) returns StringArray
	var argv = StringArray.create(0)
	argv.push(mode.clone())
	return argv
end 'argumentsFor'

function spawned(me Executable, mode String, endsTreeAtExit bool) returns StreamingSubprocess throws MxSubprocessError
	return try StreamingSubprocess.spawnTraceable(me.clone(), arguments: argumentsFor(mode), workingDirectory: WorkingDirectory.inherit, environment: Environment.inherit, traced: false, endsTreeAtExit: endsTreeAtExit)
end 'spawned'

function startSleeper(me Executable) returns ExitCode
	var config = Configuration.create(me.clone(), deadline: childRunDeadlineMs)
	config.arguments = argumentsFor(sleeperMode)
	let sleeper = try config.runDetached() otherwise return 3
	print("{sleeper.identity()}\n")
	sleeper.close()
	return 0
end 'startSleeper'

union Sleeper
	detached(pid Pid)
	notStarted
end 'Sleeper'

function holds(left DescendantProcessArray, sleeper Sleeper) returns bool
	var wanted as Pid
	match sleeper 'child'
		detached(pid) then wanted = pid
		notStarted then return false
	end 'child'
	for entry in left 'entries'
		if wanted == entry.pid then return true
	end 'entries'
	return false
end 'holds'

function endText(found ExitTreeEnd, sleeper Sleeper) returns String
	return match found 'found'
		notAsked gives "not asked"
		ended(left) gives "ended {left.count()}, the sleeper among them {holds(left, sleeper: sleeper)}"
		notEnded(left, _) gives "not ended, {left.count()} named"
	end 'found'
end 'endText'

// endedOrLeft says whether the sleeper has ended; one that has not is ended by its own kill, so that no process outlives the case.
function endedOrLeft(sleeper ProcessIdentity) returns bool
	let ended = try sleeper.hasEnded() otherwise panic("the sleeper's end could not be asked")
	if not ended then endLeft(sleeper)
	return ended
end 'endedOrLeft'

// endLeft kills a sleeper that was found running; one that has ended since no longer opens, and is left.
function endLeft(sleeper ProcessIdentity)
	let handle = try sleeper.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("the sleeper that was left could not be opened")
	end 'unopened'
	try handle.kill() otherwise panic("the sleeper that was left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(endBoundMs)) otherwise panic("the sleeper that was left was not waited for")
	handle.close()
end 'endLeft'

function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function exited(poll ExitPoll) returns bool
	return match poll 'seen'
		running gives false
		reapedElsewhere or
		ended gives true
	end 'seen'
end 'exited'

function atExit(me Executable) returns String throws MxSubprocessError
	var child = try spawned(me, mode: childMode, endsTreeAtExit: true)
	var reader = try child.takeStdout()
	let line = textOf(try reader.readLine() otherwise panic("the child's stdout is readable"))
	let sleeper = try ProcessIdentity.fromString(line.trim()) otherwise panic("the child printed no sleeper's identity: {line}")
	let status = try child.wait()
	let found = try child.exitTreeEnd()
	child.release()
	return "exit: code {codeOfExit(status)}, {endText(found, sleeper: Sleeper.detached(sleeper.pid))}, the sleeper has ended {endedOrLeft(sleeper)}"
end 'atExit'

function afterDeadline(me Executable) returns String throws MxSubprocessError
	var child = try spawned(me, mode: lingeringMode, endsTreeAtExit: true)
	var timedOut = false
	try child.wait(WaitDeadline.within(deadlineMs)) otherwise (e) 'expired'
		timedOut = e.timedOut()
	end 'expired'
	let found = try child.exitTreeEnd()
	child.release()
	return "deadline: timed out {timedOut}, {endText(found, sleeper: Sleeper.notStarted)}"
end 'afterDeadline'

function afterEndTree(me Executable) returns String throws MxSubprocessError
	var child = try spawned(me, mode: lingeringMode, endsTreeAtExit: true)
	_ = child.endTree()
	let gone = exited(child.pollExit())
	let found = try child.exitTreeEnd()
	child.release()
	return "end: exited {gone}, {endText(found, sleeper: Sleeper.notStarted)}"
end 'afterEndTree'

function unflagged(me Executable) returns String throws MxSubprocessError
	var child = try spawned(me, mode: quickMode, endsTreeAtExit: false)
	let status = try child.wait()
	let found = try child.exitTreeEnd()
	child.release()
	return "unflagged: code {codeOfExit(status)}, {endText(found, sleeper: Sleeper.notStarted)}"
end 'unflagged'

function main() returns ExitCode
	let me = Executable.path(try Process.executablePath() otherwise return 2)
	let mode = (try CommandLine.args().get(1) otherwise "").clone()
	if mode == sleeperMode 'sleeper'
		sleep(sleeperLifeMs)
		return 0
	end 'sleeper'
	if mode == lingeringMode 'lingering'
		sleep(sleeperLifeMs)
		return 0
	end 'lingering'
	if mode == quickMode then return 0
	if mode == childMode then return startSleeper(me)
	print("{try atExit(me) otherwise return 3}\n")
	print("{try afterDeadline(me) otherwise return 4}\n")
	print("{try afterEndTree(me) otherwise return 5}\n")
	print("{try unflagged(me) otherwise return 6}\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
0
```
```stdout
exit: code 0, ended 1, the sleeper among them true, the sleeper has ended true
deadline: timed out true, not asked
end: exited true, not asked
unflagged: code 0, not asked
```
```Stdout:arm64-macos
exit: code 0, ended 0, the sleeper among them false, the sleeper has ended false
deadline: timed out true, not asked
end: exited true, not asked
unflagged: code 0, not asked
```

<!-- test: subprocess-wsl-s-launcher-ends-the-tree-its-program-left-and-on-a-hangup-the-whole-tree -->
<!-- unsupported-targets: x64-windows, arm64-macos -->
**WSL'S LAUNCHER ENDS WHAT ITS PROGRAM LEFT RUNNING WHEN `Wsl.maxonRun` IS GIVEN `WslLauncherEnds.atExit`, AND ITS WHOLE TREE WHEN WSL
HANGS UP ON IT.** A Windows program runs a Maxon program built for Linux through `wsl.exe` and a launcher
(`Wsl.maxonRun`), a Linux program that calls `Wsl.serveLaunch()`. The Windows run's tree is `wsl.exe`'s, and the Linux processes are outside
it, so the launcher, the subreaper of the program's tree, ends them: given `WslLauncherEnds.atExit`, once the program has ended, with a
frame of each at the end of the program's standard error, which `Wsl.leftRunning` takes out; and on the hangup that WSL
sends it once `wsl.exe` has ended, which a deadline of the Windows run does, the whole tree, the program first among them.

The case runs on Linux the shell's line that `Wsl.maxonRun` gives `wsl.exe`, with its own path in place of the
Windows one, as the launcher's and as the program's. The program starts a grandchild, which leads a group of its own, in an attached run that it releases, and a
detached sleeper, prints their identities, read from the handles it holds of them, and writes a line on its standard error;
then it ends, or sleeps until the hangup the case sends its launcher. At the program's exit the grandchild is no process it
left running: the run's tree ends with the program, ended by the run's reaper, which the launcher's end waits for, so the
launcher names the sleeper alone, and both have ended once the launcher has.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let sleeperLifeMs = 30000

let endBoundMs = 5000

let placeholderPath = "C:\\maxon-placeholder"

let placeholderWord = "'/mnt/c/maxon-placeholder'"

let saidLine = "the program wrote this\n"

let sleeperMode = "sleeper"

let programMode = "program"

let lingeringMode = "lingering"

function argumentsFor(mode String) returns StringArray
	var argv = StringArray.create(0)
	argv.push(mode.clone())
	return argv
end 'argumentsFor'

// startLeftovers is the program: it starts a grandchild and detaches a sleeper, prints their identities, writes a line on its
// standard error, and ends, or lingers until it is ended.
function startLeftovers(me Executable, lingers bool) returns ExitCode
	var grandchild = try StreamingSubprocess.spawnTraceable(me.clone(), arguments: argumentsFor(sleeperMode), workingDirectory: WorkingDirectory.inherit, environment: Environment.inherit, traced: false, standardInput: StreamingInput.none, standardOutput: StreamingOutput.inherit, standardError: StreamingErrorOutput.inherit) otherwise return 3
	let heldGrandchild = try grandchild.openProcess() otherwise return 4
	let grandchildIdentity = heldGrandchild.identity()
	heldGrandchild.close()
	grandchild.release()
	var detached = Configuration.create(me.clone(), deadline: childRunDeadlineMs)
	detached.arguments = argumentsFor(sleeperMode)
	let sleeper = try detached.runDetached() otherwise return 5
	print("{grandchildIdentity} {sleeper.identity()}\n")
	sleeper.close()
	printError(saidLine)
	if lingers then sleep(sleeperLifeMs)
	return 0
end 'startLeftovers'

function launched(mode String, endsTree bool) returns WslRun
	return try Wsl.maxonRun(placeholderPath, launcher: placeholderPath, arguments: argumentsFor(mode), ends: WslLauncherEnds.atExit if endsTree else WslLauncherEnds.atHangup) otherwise panic("the placeholder has a drive")
end 'launched'

// launchArguments is what /bin/sh is given to run the line that wsl.exe runs for this program (Wsl.maxonRun), with the
// program's own path in place of the placeholder's.
function launchArguments(run WslRun, path String) returns StringArray
	let line = try run.arguments.get(3) otherwise panic("wsl.exe's arguments end with the shell's line")
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push(line.replace(placeholderWord, with: "'{path}'"))
	return argv
end 'launchArguments'

function identityAt(identities StringArray, index Count) returns ProcessIdentity
	let text = try identities.get(index) otherwise panic("the program printed two identities")
	return try ProcessIdentity.fromString(text.trim()) otherwise panic("the program printed no identity: {text}")
end 'identityAt'

function holds(left DescendantProcessArray, pid Pid) returns bool
	for entry in left 'entries'
		if entry.pid == pid then return true
	end 'entries'
	return false
end 'holds'

// endedOrLeft says whether a process has ended; one that has not is ended by its own kill, so that no process outlives the case.
function endedOrLeft(left ProcessIdentity) returns bool
	let ended = try left.hasEnded() otherwise panic("the end of process {left} could not be asked")
	if not ended then endLeft(left)
	return ended
end 'endedOrLeft'

// endLeft kills a process that was found running; one that has ended since no longer opens, and is left.
function endLeft(left ProcessIdentity)
	let handle = try left.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("process {left} could not be opened")
	end 'unopened'
	try handle.kill() otherwise panic("process {left} refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(endBoundMs)) otherwise panic("process {left} was not waited for")
	handle.close()
end 'endLeft'

function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function ending(shell Executable, path String) returns String
	var config = Configuration.create(shell.clone(), deadline: childRunDeadlineMs)
	let run = launched(programMode, endsTree: true)
	config.arguments = launchArguments(run, path: path)
	let ran = try config.run() otherwise panic("the launcher's run threw")
	let identities = ran.stdout.trim().split(" ")
	let grandchild = identityAt(identities, index: 0)
	let sleeper = identityAt(identities, index: 1)
	let found = Wsl.leftRunning(ran.stderr, token: run.token)
	return "ending: success {ran.succeeded()}, left {found.left.count()}, the grandchild among them {holds(found.left, pid: grandchild.pid)}, the sleeper among them {holds(found.left, pid: sleeper.pid)}, the rest of the stderr is the program's {found.stderr == saidLine}, ended {endedOrLeft(grandchild)} {endedOrLeft(sleeper)}"
end 'ending'

function hangup(shell Executable, path String) returns String throws MxSubprocessError
	var launcher = try StreamingSubprocess.spawn(shell.clone(), arguments: launchArguments(launched(lingeringMode, endsTree: false), path: path))
	var reader = try launcher.takeStdout()
	let identities = textOf(try reader.readLine() otherwise panic("the program's stdout is readable")).split(" ")
	let grandchild = identityAt(identities, index: 0)
	let sleeper = identityAt(identities, index: 1)
	try launcher.signal(Signal.hangup) otherwise panic("the launcher takes a hangup")
	try launcher.wait() otherwise ignore
	launcher.release()
	return "hangup: ended {endedOrLeft(grandchild)} {endedOrLeft(sleeper)}"
end 'hangup'

function main() returns ExitCode
	Wsl.serveLaunch()
	let path = try Process.executablePath() otherwise return 2
	let me = Executable.path(path.clone())
	let mode = (try CommandLine.args().get(1) otherwise "").clone()
	if mode == sleeperMode 'sleeper'
		sleep(sleeperLifeMs)
		return 0
	end 'sleeper'
	if mode == programMode then return startLeftovers(me, lingers: false)
	if mode == lingeringMode then return startLeftovers(me, lingers: true)
	let shell = Executable.path(try FilePath.from("/bin/sh") otherwise return 6)
	print("{ending(shell, path: path.path)}\n")
	print("{try hangup(shell, path: path.path) otherwise return 7}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ending: success true, left 1, the grandchild among them false, the sleeper among them true, the rest of the stderr is the program's true, ended true true
hangup: ended true true
```

<!-- test: subprocess-a-detached-launch-of-a-directory-is-access-denied-not-a-job-refusal -->
A detached launch whose executable is a directory is refused by the operating system as access denied, and
`runDetached()` throws `spawnFailed` with that refusal as its reason. Only a job that does not allow breakaway
throws `detachRefused`; a launch the operating system itself refuses never does.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let config = Configuration.create(Executable.path(try Directory.currentPath() otherwise panic("no working directory")), deadline: childRunDeadlineMs)
	if let started = try config.runDetached() 'started'
		started.close()
		print("started\n")
	end 'started' else (e) 'refused'
		print("threw {e.name}\n")
	end 'refused'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
threw spawnFailed
```

<!-- test: subprocess-error-tree-not-ended-names-its-cause -->
A deadline whose kill reaped the child but could not end the rest of its process tree throws
`treeNotEnded(cause, stdout, stderr, left)` with the cause `deadline(elapsedMs)`: the output the child had
produced, as `timeout` carries it, and what was left of the tree (`TreeLeft`). The deadline fired, so `deadlineFired()` is true; it is not a timeout the kill completed, so
`timedOut()` is false.
```maxon
function main() returns ExitCode
	let e = MxSubprocessError.treeNotEnded(TreeEndCause.deadline(300), stdout: "", stderr: "", left: TreeLeft.refused(13))
	print("{e.displayReason()}\n")
	print("timedOut {e.timedOut()}\n")
	print("deadlineFired {e.deadlineFired()}\n")
	print("name {e.name}\n")
	let payload = match e 'kind'
		treeNotEnded(cause, stdout, stderr, left) gives "cause {cause.name}, stdout [{stdout}], stderr [{stderr}], left {left.name}"
		executableNotFound or
		foundRelativeToWorkingDirectory or
		spawnFailed or
		busy or
		ioFailed or
		timeout or
		outputTooLong or
		inputTooLarge or
		statusLost or
		outputHeld or
		detachRefused gives "other {e.name}"
	end 'kind'
	print("{payload}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
timed out after 300ms, but the system refused the signal that would end the process tree: os error 13
timedOut false
deadlineFired true
name treeNotEnded
cause deadline, stdout [], stderr [], left refused
```

<!-- test: subprocess-error-tree-not-ended-by-a-start-fired-no-deadline -->
An attached start whose child ran, and whose end of the child's tree did not finish, throws `treeNotEnded`
with the cause `start`. No deadline fired, so `deadlineFired()` is false, and the text names the start.
```maxon
function main() returns ExitCode
	let e = MxSubprocessError.treeNotEnded(TreeEndCause.start, stdout: "", stderr: "", left: TreeLeft.survived)
	print("{e.displayReason()}\n")
	print("timedOut {e.timedOut()}\n")
	print("deadlineFired {e.deadlineFired()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the start failed after the child ran, but part of the process tree ran on after its end
timedOut false
deadlineFired false
```

<!-- test: subprocess-error-detach-refused-names-its-cause -->
On Windows, `runDetached()` starts the child outside the job this program runs in. A job that does not
allow breakaway refuses that, and `runDetached()` throws `detachRefused(osError)` carrying the operating
system's error code.
```maxon
function main() returns ExitCode
	let e = MxSubprocessError.detachRefused(5)
	print("{e.displayReason()}\n")
	print("timedOut {e.timedOut()}\n")
	print("name {e.name}\n")
	let payload = match e 'kind'
		detachRefused(osError) gives "osError {osError}"
		executableNotFound or
		foundRelativeToWorkingDirectory or
		spawnFailed or
		busy or
		ioFailed or
		timeout or
		outputTooLong or
		inputTooLarge or
		statusLost or
		outputHeld or
		treeNotEnded gives "other {e.name}"
	end 'kind'
	print("{payload}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
runDetached: the process could not leave the job this program runs in, because that job does not allow breakaway (os error 5); run the program outside that job or allow breakaway on it
timedOut false
name detachRefused
osError 5
```

<!-- test: subprocess-run-bare-name-found-on-path -->
⭐⭐ **A BARE NAME IS FOUND THROUGH `PATH` ON EVERY LANE.** Every other case here spawns a POSIX tool by
absolute path (`/bin/echo`), so this is the case that sees a Windows-only resolver: on Linux one would
read the whole `:`-separated `PATH` as one directory, miss, and hand a bare name to `execve`, which never
searches `PATH` — `Executable.name("git")` would fail to spawn on x64-linux and arm64-linux while
succeeding on Windows and macOS, and the release pipeline, which reads its version out of `git`, would
build compilers that call themselves `dev`.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("exit")
		argv.push("7")
	#else
		let exe = Executable.name("sh")
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("exit 7")
	#endif
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 2
	return try codeOfExit(result.status) as ExitCode otherwise panic("an exit past an exit code")
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
7
```

<!-- test: subprocess-bare-name-is-never-found-in-the-working-directory -->
<!-- unsupported-targets: x64-windows -->
⛔ **A BARE NAME MUST NOT RESOLVE AGAINST THE WORKING DIRECTORY ON POSIX.** Trying the name
"exactly as given" first lets a file in the working directory shadow the real tool: an executable
`./maxon-cwd-shadow-probe` that exits 99 would be RUN when spawned by its bare name, and this case would
answer 1. POSIX does not search the working directory for a name with no `/`,
so the name is not found.

Windows is excluded because that platform looks in the current directory, and refuses what it finds only there
(`subprocess-a-bare-name-is-searched-as-go-searches-it-on-windows`).
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let probe = try FilePath.from("maxon-cwd-shadow-probe") otherwise return 2
	try File.writeText(probe, content: "#!/bin/sh\nexit 99\n", mode: FilePermission.executable) otherwise return 3
	var refused = false
	try MxSubprocess.run(Executable.name("maxon-cwd-shadow-probe"), arguments: StringArray.create(0), deadline: childRunDeadlineMs) otherwise (e) 'handler'
		match e 'kind'
			executableNotFound then refused = true
			foundRelativeToWorkingDirectory then refused = true
			spawnFailed or
			busy or
			timeout or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused then refused = false
		end 'kind'
	end 'handler'
	try File.delete(probe) otherwise return 4
	if refused 'refused'
		return 0
	end 'refused'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-a-program-found-only-through-the-working-directory-is-refused -->
<!-- unsupported-targets: x64-windows -->
⛔ **A PROGRAM FOUND ONLY THROUGH THE WORKING DIRECTORY IS NOT RUN.** An empty entry of `PATH` is `.`, as in
Go, and a file found through an empty or a relative entry is refused with `foundRelativeToWorkingDirectory`,
which names the file: what it names depends on where the program runs, and a child given another directory has
another file under the same entry. The same file found later through an absolute entry is the one run; another
file there does not lift the refusal. Every door answers alike, and a path, which is no search, runs.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function place(directory FilePath, name String, code ExitCode) returns FilePath
	try Directory.createAll(directory) otherwise panic("cannot make {directory.path}")
	let file = directory.join(name)
	try File.writeText(file, content: "#!/bin/sh\nexit {code}\n", mode: FilePermission.executable) otherwise panic("cannot write {file.path}")
	return file
end 'place'

// below is a path under the working directory, which starts it.
function below(path String) returns String
	let start = (try Directory.currentPath() otherwise panic("no working directory")).path.clone()
	if not path.startsWith(start) then return path.clone()
	return path.sliceBytes(start.byteLength(), endPos: path.byteLength()).clone()
end 'below'

function refusalOf(e MxSubprocessError) returns String
	return match e 'kind'
		foundRelativeToWorkingDirectory(name, path) gives "refused {name}, found as {below(path)}"
		executableNotFound or
		spawnFailed or
		busy or
		ioFailed or
		timeout or
		treeNotEnded or
		detachRefused or
		outputTooLong or
		inputTooLarge or
		statusLost or
		outputHeld gives e.displayReason()
	end 'kind'
end 'refusalOf'

function ranAs(executable Executable, workingDirectory WorkingDirectory) returns String
	var configuration = Configuration.create(executable, deadline: childRunDeadlineMs)
	configuration.workingDirectory = workingDirectory.clone()
	var said = ""
	if let result = try configuration.run() 'ran'
		said = "exit {codeOfExit(result.status)}"
	end 'ran' else (e) 'failed'
		said = refusalOf(e)
	end 'failed'
	return said
end 'ranAs'

function detached(name String) returns String
	var configuration = Configuration.create(Executable.name(name.clone()), deadline: childRunDeadlineMs)
	configuration.standardOutput = OutputDestination.discard
	var said = "started"
	if let handle = try MxSubprocess.runDetachedConfiguration(configuration) 'started'
		handle.close()
	end 'started' else (e) 'failed'
		said = refusalOf(e)
	end 'failed'
	return said
end 'detached'

function streamed(name String) returns String
	var said = "started"
	if let child = try StreamingSubprocess.spawnWithCwd(Executable.name(name.clone()), arguments: StringArray.create(0), workingDirectory: WorkingDirectory.inherit) 'started'
		var owned = child
		owned.release()
	end 'started' else (e) 'failed'
		said = refusalOf(e)
	end 'failed'
	return said
end 'streamed'

function builtIn(name String) returns String
	let result = try Subprocess.run(Executable.name(name.clone()), arguments: StringArray.create(0), deadline: childRunDeadlineMs) otherwise (e) 'failed'
		return match e 'kind'
			foundRelativeToWorkingDirectory gives "foundRelativeToWorkingDirectory"
			executableNotFound or
			spawnFailed or
			busy or
			ioFailed or
			timeout or
			treeNotEnded or
			detachRefused or
			inputTooLarge or
			statusLost or
			outputHeld gives "another error"
		end 'kind'
	end 'failed'
	return "exit {codeOfExit(result.status)}"
end 'builtIn'

function searched(path String)
	try Process.setEnvironmentVariable("PATH", value: path) otherwise panic("PATH cannot be set")
end 'searched'

function main() returns ExitCode
	let start = try Directory.currentPath() otherwise panic("no working directory")
	let area = start.join("maxon-spec-lookup")
	let childDirectory = area.join("child")
	_ = place(area.join("bin"), name: "mx-lookup-tool", code: 11 as ExitCode)
	_ = place(childDirectory.join("maxon-spec-lookup").join("bin"), name: "mx-lookup-tool", code: 12 as ExitCode)
	let other = area.join("other")
	_ = place(other, name: "mx-lookup-here", code: 14 as ExitCode)
	let here = place(start, name: "mx-lookup-here", code: 13 as ExitCode)
	let there = WorkingDirectory.at(childDirectory.clone())
	searched("maxon-spec-lookup/bin:/bin")
	print("relative entry, for a child of another directory: {ranAs(Executable.name("mx-lookup-tool"), workingDirectory: there)}\n")
	searched(".:/bin")
	print("dot entry: {ranAs(Executable.name("mx-lookup-here"), workingDirectory: WorkingDirectory.inherit)}\n")
	print("detached: {detached("mx-lookup-here")}\n")
	print("streaming: {streamed("mx-lookup-here")}\n")
	print("built-in: {builtIn("mx-lookup-here")}\n")
	let message = ranAs(Executable.name("mx-lookup-absent"), workingDirectory: WorkingDirectory.inherit)
	print("no file: {message}\n")
	searched(":/bin")
	print("empty entry: {ranAs(Executable.name("mx-lookup-here"), workingDirectory: WorkingDirectory.inherit)}\n")
	searched(".:{start.path}:/bin")
	print("the same file later through an absolute entry: {ranAs(Executable.name("mx-lookup-here"), workingDirectory: there)}\n")
	searched(".:{other.path}:/bin")
	print("another file later through an absolute entry: {ranAs(Executable.name("mx-lookup-here"), workingDirectory: WorkingDirectory.inherit)}\n")
	searched("/bin")
	let asPath = Executable.path(try FilePath.from("mx-lookup-here") otherwise panic("a name is a path"))
	print("a path of one name: {ranAs(asPath, workingDirectory: WorkingDirectory.inherit)}\n")
	var configuration = Configuration.create(Executable.name("mx-lookup-here"), deadline: childRunDeadlineMs)
	searched(".")
	try configuration.run() otherwise (e) 'told'
		let fix = e.displayReason().contains("to run that file, name it by its path (./mx-lookup-here for one in the working directory), or put an absolute directory that holds it on PATH")
		print("the message names the fix: {fix}\n")
	end 'told'
	try File.delete(here) otherwise panic("the file in the working directory can be removed")
	_ = Directory.removeTree(area)
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
0
```
```stdout
relative entry, for a child of another directory: refused mx-lookup-tool, found as /maxon-spec-lookup/bin/mx-lookup-tool
dot entry: refused mx-lookup-here, found as /mx-lookup-here
detached: refused mx-lookup-here, found as /mx-lookup-here
streaming: refused mx-lookup-here, found as /mx-lookup-here
built-in: foundRelativeToWorkingDirectory
no file: executable not found: mx-lookup-absent
empty entry: refused mx-lookup-here, found as /mx-lookup-here
the same file later through an absolute entry: exit 13
another file later through an absolute entry: refused mx-lookup-here, found as /mx-lookup-here
a path of one name: exit 13
the message names the fix: true
```

<!-- test: subprocess-environment-names-fold-case-on-windows -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
⭐ **ON WINDOWS AN OVERRIDE REPLACES THE INHERITED VARIABLE UNDER ANY SPELLING.** Windows reads an
environment variable name without regard to case, so `MAXON_SPEC_ENV_FOLD` and `Maxon_Spec_Env_Fold` are
one variable. `Environment.inheritUpdating` compares an override's name with each inherited name the same
way: the override's entry takes the inherited one's place, and the child's environment carries that
variable once, under the override's spelling. Two names in one `inheritUpdating` or `custom` map that are
one variable to Windows leave no single value to give it, and the spawn is refused as `spawnFailed`.

The program runs itself three deep. The outer run gives the middle one the variable as
`Maxon_Spec_Env_Fold`; the middle run overrides it as `MAXON_SPEC_ENV_FOLD`, and the innermost run prints
every entry of its own environment whose name is that variable's.

Only Windows runs it: POSIX names are case-sensitive, and there two spellings are two variables.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function outcomeOf(role String, environment Environment) returns String
	let me = try Process.executablePath() otherwise panic("the running program has a path")
	var argv = StringArray.create(0)
	argv.push(role.clone())
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = environment.clone()
	var outcome = ""
	if let result = try config.run() 'ran'
		outcome = result.stdout
	end 'ran' else (e) 'refused'
		outcome = "{e.displayReason()}\n"
	end 'refused'
	return outcome
end 'outcomeOf'

function printFoldedEntries() returns ExitCode
	let entries = try Process.currentEnvironmentEntries() otherwise return 2
	for entry in entries 'each'
		if Process.envEntryName(entry).toLower() == "maxon_spec_env_fold" 'folded'
			print("{entry}\n")
		end 'folded'
	end 'each'
	return 0
end 'printFoldedEntries'

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() == 1 'outer'
		print(outcomeOf("middle", environment: Environment.inheritUpdating(["Maxon_Spec_Env_Fold": "inherited"])))
		return 0
	end 'outer'
	let role = try args.get(1) otherwise return 3
	if role == "inner" 'inner'
		return printFoldedEntries()
	end 'inner'
	print(outcomeOf("inner", environment: Environment.inheritUpdating(["MAXON_SPEC_ENV_FOLD": "overridden"])))
	print(outcomeOf("inner", environment: Environment.inheritUpdating(["MAXON_SPEC_ENV_FOLD": "a", "maxon_spec_env_fold": "b"])))
	print(outcomeOf("inner", environment: Environment.custom(["MAXON_SPEC_ENV_FOLD": "a", "maxon_spec_env_fold": "b"])))
	return 0
end 'main'
```
```stdout
MAXON_SPEC_ENV_FOLD=overridden
spawn failed: two names in the environment are the variable 'maxon_spec_env_fold', and Windows reads a variable name without regard to case
spawn failed: two names in the environment are the variable 'maxon_spec_env_fold', and Windows reads a variable name without regard to case
```
```exitcode
0
```

<!-- test: subprocess-the-variables-of-a-map-reach-the-child-in-name-order -->
<!-- unsupported-targets: wasm32-wasi -->
The variables an `EnvMap` gives a child are written in name order, since the map's own order differs between runs: all of
them under `Environment.custom`, and under `inheritUpdating` those this process does not have, after the inherited ones.
The program re-runs itself with five names, and the child prints those of its entries in the order it holds them.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let Prefix = "MAXON_SPEC_NAMED_"

function outcomeOf(environment Environment) returns String
	let me = try Process.executablePath() otherwise panic("the running program has a path")
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = environment.clone()
	let result = try config.run() otherwise panic("the child could not be spawned")
	return result.stdout.clone()
end 'outcomeOf'

function printNamed() returns ExitCode
	let entries = try Process.currentEnvironmentEntries() otherwise return 2
	var named = StringArray.create(0)
	for entry in entries 'each'
		if entry.startsWith(Prefix) then named.push(entry.replace(Prefix, with: ""))
	end 'each'
	print(named.joined(separator: " "))
	return 0
end 'printNamed'

function main() returns ExitCode
	if CommandLine.args().count() > 1 then return printNamed()
	var vars = EnvMap.create()
	for (i, name) in ["ZETA", "ALPHA", "MID", "BETA", "OMEGA"].enumerated() 'eachName'
		vars.upsert("{Prefix}{name}", value: "{i}")
	end 'eachName'
	print("custom: {outcomeOf(Environment.custom(vars.clone()))}\n")
	print("updating: {outcomeOf(Environment.inheritUpdating(vars.clone()))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
custom: ALPHA=1 BETA=3 MID=2 OMEGA=4 ZETA=0
updating: ALPHA=1 BETA=3 MID=2 OMEGA=4 ZETA=0
```

<!-- test: subprocess-pathext-shim-a-name-with-no-extension-is-tried-only-with-pathext -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
⭐ **ON WINDOWS A NAME WITH NO EXTENSION IS TRIED ONLY WITH EACH `PATHEXT` EXTENSION.** Windows never runs
an extensionless file by name: `CreateProcessW` appends `.exe` to a name that has no extension, and `cmd`'s
search tries only the `PATHEXT` extensions. Tools such as `npm`, `npx` and `yarn` install an extensionless
POSIX shell script beside their `.cmd`, and that script is no Windows executable — a spawn of it fails with
`ERROR_BAD_EXE_FORMAT` (193). So the bare name here reaches the `.cmd` beside the script, which exits 7. A
name that carries an extension is tried as given, so naming the `.cmd` reaches it too, and then with each
extension of `PATHEXT` as Go's `findExecutable` tries it, so naming a `.bat` that is not there reaches the
file that has `.cmd` after that name, which exits 9.

The pair sits in a directory of its own at the head of a child's `PATH`, and the child resolves both names.
A `PATH` directory is searched on every Windows host, where the working directory is not: a host that
defines `NoDefaultCurrentDirectoryInExePath` leaves it out of the search. The child inherits every other
variable, and its `PATH` is the parent's with that directory in front.

Only Windows runs it: `PATHEXT` is that platform's convention, and POSIX tries a name only as given.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function outcomeOf(name String) returns String
	var outcome = ""
	if let result = try MxSubprocess.run(Executable.name(name.clone()), arguments: StringArray.create(0), deadline: childRunDeadlineMs) 'ran'
		outcome = "exit {codeOfExit(result.status)}"
	end 'ran' else (e) 'failed'
		outcome = e.displayReason()
	end 'failed'
	return outcome
end 'outcomeOf'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("bare name: {outcomeOf("maxon-spec-pathext-shim")}, name with its extension: {outcomeOf("maxon-spec-pathext-shim.cmd")}\n")
		print("name with another extension: {outcomeOf("maxon-spec-pathext-shim.bat")}\n")
		return 0
	end 'childMode'
	let shimDir = (try Directory.currentPath() otherwise panic("no working directory")).join("maxon-spec-pathext-shim-dir")
	try Directory.createAll(shimDir) otherwise panic("cannot make the shim directory")
	let shim = shimDir.join("maxon-spec-pathext-shim")
	let batch = shimDir.join("maxon-spec-pathext-shim.cmd")
	let extended = shimDir.join("maxon-spec-pathext-shim.bat.cmd")
	try File.writeText(shim, content: "#!/bin/sh\nexit 99\n") otherwise return 2
	try File.writeText(batch, content: "@exit /b 7\r\n") otherwise return 2
	try File.writeText(extended, content: "@exit /b 9\r\n") otherwise return 2
	let inheritedPath = try Process.environmentVariable("PATH") otherwise return 3
	var overrides = EnvMap.create()
	overrides.upsert("PATH", value: "{shimDir.path};{inheritedPath}")
	var config = Configuration.create(Executable.path(try Process.executablePath() otherwise return 4), deadline: childRunDeadlineMs)
	var argv = StringArray.create(0)
	argv.push("resolve")
	config.arguments = argv
	config.environment = Environment.inheritUpdating(overrides)
	let result = try config.run() otherwise return 5
	try File.delete(shim) otherwise return 6
	try File.delete(batch) otherwise return 6
	try File.delete(extended) otherwise return 6
	try Directory.delete(shimDir) otherwise return 6
	print(result.stdout)
	return try codeOfExit(result.status) as ExitCode otherwise panic("an exit past an exit code")
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
bare name: exit 7, name with its extension: exit 7
name with another extension: exit 9
```
```exitcode
0
```

<!-- test: subprocess-a-bare-name-is-searched-as-go-searches-it-on-windows -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
⭐⭐ **ON WINDOWS A BARE NAME IS SEARCHED AS Go's `LookPath` SEARCHES IT, AND THE ANSWER IS AN ABSOLUTE PATH TO
THE FILE THAT RUNS.** A name with no path is looked for in the current directory, unless
`NoDefaultCurrentDirectoryInExePath` is set, and then in each directory of `PATH`, with the extensions of
`PATHEXT`. A file found only in the current directory is refused; the same file found later through an absolute
entry of `PATH` runs. The directory the application loaded from, the system directories and the Windows
directory are searched only where `PATH` names them. A name that carries a path — `sub\tool`, `.\tool`,
`\tool`, `C:\bin\tool`, `C:tool` — is searched for nowhere: it is tried only where it points, and a relative
one points into the child's working directory, exactly as a relative `Executable.path` does.

The program runs itself with a working directory and two `PATH` directories: one of its own and, after it, the
working directory. Probes that exit with distinct codes sit in the application directory, the working directory
and the `PATH` directory. A probe under `sub\` sits in the application directory, the working directory and the
`PATH` directory, and in a second working directory the grandchild is given; named as `sub\…` it runs from the
working directory each time. A probe in the working directory and the second one, named drive-relative (`C:…`,
with the working directory's drive), runs from the second. A probe that sits only in the `PATH` directory is
named from the root of the drive, where no such file is, so it is not found. The last line asks for the first
probe again with `NoDefaultCurrentDirectoryInExePath` set.

Only Windows runs it: POSIX searches `PATH` alone, and `subprocess-a-program-found-only-through-the-working-directory-is-refused`
pins the rule of the working directory there.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

typealias FilePathArray = Array with FilePath

function writeProbe(dir FilePath, name String, code ExitCode, mutates placed FilePathArray)
	let probe = dir.join("{name}.cmd")
	try File.writeText(probe, content: "@exit /b {code}\r\n") otherwise panic("the probe's directory is writable")
	placed.push(probe)
end 'writeProbe'

function resolvesTo(name String, expected FilePath) returns bool
	let directory = ""
	let answer = String.init(__Builtins.subprocessResolveOnPath(name.cstr(), directory.cstr()))
	return answer.sliceBytes(1, endPos: answer.byteLength()).toLower() == expected.path.toLower()
end 'resolvesTo'

function makeDirectory(dir FilePath, mutates made FilePathArray)
	try Directory.createAll(dir) otherwise panic("cannot make the directory")
	made.push(dir.clone())
end 'makeDirectory'

function refusalOf(e MxSubprocessError) returns String
	return match e 'kind'
		foundRelativeToWorkingDirectory(_, path) gives "refused, in the working directory: {path.toLower().startsWith((try Directory.currentPath() otherwise panic("no working directory")).path.toLower())}"
		executableNotFound or
		spawnFailed or
		busy or
		ioFailed or
		timeout or
		treeNotEnded or
		detachRefused or
		outputTooLong or
		inputTooLarge or
		statusLost or
		outputHeld gives e.displayReason()
	end 'kind'
end 'refusalOf'

function exitOf(name String, workingDirectory WorkingDirectory) returns String
	var config = Configuration.create(Executable.name(name.clone()), deadline: childRunDeadlineMs)
	config.workingDirectory = workingDirectory.clone()
	var outcome = ""
	if let result = try config.run() 'ran'
		outcome = "exit {codeOfExit(result.status)}"
	end 'ran' else (e) 'failed'
		outcome = refusalOf(e)
	end 'failed'
	return outcome
end 'exitOf'

function report(pathDir FilePath) returns ExitCode
	let workingDir = try Directory.currentPath() otherwise panic("no working directory")
	let inherited = WorkingDirectory.inherit
	print("first: {exitOf("maxon-spec-order-first", workingDirectory: inherited)}\n")
	print("second: {exitOf("maxon-spec-order-second", workingDirectory: inherited)}\n")
	print("third: {exitOf("maxon-spec-order-third", workingDirectory: inherited)}, PATH directory: {resolvesTo("maxon-spec-order-third", expected: pathDir.join("maxon-spec-order-third.cmd"))}\n")
	print("same: {exitOf("maxon-spec-order-same", workingDirectory: inherited)}, working directory: {resolvesTo("maxon-spec-order-same", expected: workingDir.join("maxon-spec-order-same.cmd"))}\n")
	print("hostname: {exitOf("hostname", workingDirectory: inherited)}, PATH directory: {resolvesTo("hostname", expected: pathDir.join("hostname.cmd"))}\n")
	print("relative: {exitOf("sub\\maxon-spec-order-relative", workingDirectory: inherited)}, working directory: {resolvesTo("sub\\maxon-spec-order-relative", expected: workingDir.join("sub").join("maxon-spec-order-relative.cmd"))}\n")
	print("relative in a given working directory: {exitOf("sub\\maxon-spec-order-relative", workingDirectory: WorkingDirectory.at(workingDir.join("elsewhere")))}\n")
	let parts = workingDir.path.split(":")
	let drive = (try parts.get(0) otherwise return 2).clone()
	print("drive-relative in a given working directory: {exitOf("{drive}:maxon-spec-order-drive", workingDirectory: WorkingDirectory.at(workingDir.join("elsewhere")))}\n")
	print("rooted: {exitOf("\\maxon-spec-order-rooted", workingDirectory: inherited)}\n")
	try Process.setEnvironmentVariable("NoDefaultCurrentDirectoryInExePath", value: "1") otherwise return 3
	print("first without the working directory: {exitOf("maxon-spec-order-first", workingDirectory: inherited)}, PATH directory: {resolvesTo("maxon-spec-order-first", expected: pathDir.join("maxon-spec-order-first.cmd"))}\n")
	return 0
end 'report'

function childEnvironment(pathDir FilePath, workingDir FilePath) returns Environment
	let entries = try Process.currentEnvironmentEntries() otherwise panic("this process's environment is readable")
	let pathKey = Process.envNameKey("PATH")
	let noCwdSearchKey = Process.envNameKey("NoDefaultCurrentDirectoryInExePath")
	var vars = EnvMap.create()
	for entry in entries 'each'
		let name = Process.envEntryName(entry)
		let key = Process.envNameKey(name)
		if key == pathKey 'path'
			vars.upsert(name, value: "{pathDir.path};{workingDir.path};{Process.envEntryValue(entry)}")
		end 'path' else if key != noCwdSearchKey 'kept'
			vars.upsert(name, value: Process.envEntryValue(entry))
		end 'kept'
	end 'each'
	return Environment.custom(vars)
end 'childEnvironment'

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() > 1 'child'
		let pathDir = try FilePath.from(args.get(1)) otherwise return 2
		return report(pathDir)
	end 'child'
	let me = try Process.executablePath() otherwise return 4
	let appDir = try me.parent() otherwise return 4
	let workingDir = (try Directory.currentPath() otherwise panic("no working directory")).join("maxon-spec-order-cwd")
	let pathDir = (try Directory.currentPath() otherwise panic("no working directory")).join("maxon-spec-order-path")
	let elsewhere = workingDir.join("elsewhere")
	var made = FilePathArray.create(0)
	makeDirectory(workingDir, made: made)
	makeDirectory(pathDir, made: made)
	makeDirectory(elsewhere, made: made)
	makeDirectory(appDir.join("sub"), made: made)
	makeDirectory(workingDir.join("sub"), made: made)
	makeDirectory(pathDir.join("sub"), made: made)
	makeDirectory(elsewhere.join("sub"), made: made)
	var placed = FilePathArray.create(0)
	writeProbe(appDir.join("sub"), name: "maxon-spec-order-relative", code: 68, placed: placed)
	writeProbe(workingDir.join("sub"), name: "maxon-spec-order-relative", code: 66, placed: placed)
	writeProbe(pathDir.join("sub"), name: "maxon-spec-order-relative", code: 67, placed: placed)
	writeProbe(elsewhere.join("sub"), name: "maxon-spec-order-relative", code: 77, placed: placed)
	writeProbe(appDir, name: "maxon-spec-order-second", code: 21, placed: placed)
	writeProbe(workingDir, name: "maxon-spec-order-first", code: 12, placed: placed)
	writeProbe(pathDir, name: "maxon-spec-order-first", code: 13, placed: placed)
	writeProbe(workingDir, name: "maxon-spec-order-same", code: 44, placed: placed)
	writeProbe(pathDir, name: "hostname", code: 45, placed: placed)
	writeProbe(pathDir, name: "maxon-spec-order-rooted", code: 55, placed: placed)
	writeProbe(workingDir, name: "maxon-spec-order-drive", code: 88, placed: placed)
	writeProbe(elsewhere, name: "maxon-spec-order-drive", code: 99, placed: placed)
	writeProbe(pathDir, name: "maxon-spec-order-third", code: 33, placed: placed)
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	var argv = StringArray.create(0)
	argv.push(pathDir.path.clone())
	config.arguments = argv
	config.workingDirectory = WorkingDirectory.at(workingDir.clone())
	config.environment = childEnvironment(pathDir, workingDir: workingDir)
	let result = try config.run() otherwise return 5
	for probe in placed 'each'
		try File.delete(probe) otherwise return 6
	end 'each'
	while made.count() > 0 'unmake'
		let dir = made.pop()
		try Directory.delete(dir) otherwise return 6
	end 'unmake'
	print(result.stdout)
	return try codeOfExit(result.status) as ExitCode otherwise panic("an exit past an exit code")
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
first: refused, in the working directory: true
second: executable not found: maxon-spec-order-second
third: exit 33, PATH directory: true
same: exit 44, working directory: true
hostname: exit 45, PATH directory: true
relative: exit 66, working directory: true
relative in a given working directory: exit 77
drive-relative in a given working directory: exit 99
rooted: executable not found: \maxon-spec-order-rooted
first without the working directory: exit 13, PATH directory: true
```
```exitcode
0
```

<!-- test: subprocess-not-found -->
⭐ **A MISSING BINARY IS `executableNotFound` ON EVERY OS.** The runtime's lookup is the only search, so a bare
name that it misses is known not to exist before any spawn.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let exe = Executable.name("definitely-not-a-real-binary-xyzzy")
	let argv = StringArray.create(0)
	var sawNotFound = false
	try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise (e) 'handler'
		match e 'kind'
			executableNotFound then sawNotFound = true
			foundRelativeToWorkingDirectory then sawNotFound = true
			spawnFailed or
			busy or
			timeout or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused then sawNotFound = false
		end 'kind'
	end 'handler'
	if sawNotFound 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-a-path-to-a-missing-file-is-not-found -->
⭐ **`Executable.path` NAMING A FILE THAT DOES NOT EXIST IS `executableNotFound` TOO.** No search is
involved — the path is taken as given — so the only evidence is the spawn's own failure, and the answer
must not depend on which road reached it. The path is absolute, under the working directory, so no
`PATH` entry can supply a file of that name.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let missing = (try Directory.currentPath() otherwise panic("no working directory")).join("maxon-spec-no-such-executable-xyzzy")
	if File.exists(missing) 'present'
		return 2
	end 'present'
	var sawNotFound = false
	try MxSubprocess.run(Executable.path(missing), arguments: StringArray.create(0), deadline: childRunDeadlineMs) otherwise (e) 'handler'
		match e 'kind'
			executableNotFound then sawNotFound = true
			foundRelativeToWorkingDirectory then sawNotFound = true
			spawnFailed or
			busy or
			timeout or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused then sawNotFound = false
		end 'kind'
	end 'handler'
	if sawNotFound 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-a-spawn-of-an-executable-open-for-writing-follows-the-operating-systems-answer -->
A spawn reports what the operating system answers for an executable that is still open for writing. Windows
and Linux refuse to start it, and the spawn throws `busy`; macOS starts it, and the spawn runs the child. The
program prints `as the operating system answers` when the spawn did what its OS does, and the outcome it
saw otherwise.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function verdictOf(config Configuration) returns String
	var verdict = "ran"
	try config.run() otherwise (e) 'handler'
		match e 'kind'
			busy then verdict = "busy"
			spawnFailed(reason) then verdict = "spawnFailed: {reason}"
			executableNotFound or
			foundRelativeToWorkingDirectory or
			timeout or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused then verdict = "other"
		end 'kind'
	end 'handler'
	return verdict
end 'verdictOf'

function main() returns ExitCode
	let args = CommandLine.args()
	let mode = try args.get(1) otherwise ""
	if mode == "child" 'child'
		return 0
	end 'child'
	let own = try Process.executablePath() otherwise panic("the running program has a path")
	let image = try File.readBinary(own) otherwise panic("the running program's image is readable")
	#if os(Windows)
		let copy = (try Directory.currentPath() otherwise panic("no working directory")).join("maxon-spec-busy-image.exe")
	#else
		let copy = (try Directory.currentPath() otherwise panic("no working directory")).join("maxon-spec-busy-image")
	#endif
	var writer = try FileWriter.open(copy, mode: FilePermission.executable) otherwise panic("the scratch image can be opened for writing")
	try writer.write(image) otherwise panic("the scratch image can be written")
	var config = Configuration.create(Executable.path(copy.clone()), deadline: childRunDeadlineMs)
	config.arguments.push("child")
	config.standardOutput = OutputDestination.discard
	let verdict = verdictOf(config)
	try writer.close() otherwise panic("out of range")
	try File.delete(copy) otherwise panic("the scratch image can be removed")
	#if os(Macos)
		let expectedVerdict = "ran"
	#else
		let expectedVerdict = "busy"
	#endif
	if verdict == expectedVerdict 'agrees'
		print("as the operating system answers\n")
	end 'agrees' else 'differs'
		print("{verdict}\n")
	end 'differs'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
as the operating system answers
```

<!-- test: subprocess-a-missing-redirect-file-is-spawn-failed -->
⭐ **A STANDARD STREAM THAT CANNOT BE OPENED IS `spawnFailed`, NOT `executableNotFound`, ON EVERY OS.** The
spawn opens a `file` redirect before it launches anything, and a missing file fails with the same
file-not-found code a missing executable does, so only the runtime can say which step failed. The
executable here is one the spawn really finds — the control line proves it runs.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function verdictOf(config Configuration) returns String
	var verdict = "ran"
	try config.run() otherwise (e) 'handler'
		match e 'kind'
			executableNotFound then verdict = "executableNotFound"
			foundRelativeToWorkingDirectory then verdict = "foundRelativeToWorkingDirectory"
			spawnFailed then verdict = "spawnFailed"
			timeout or
			busy or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused then verdict = "other"
		end 'kind'
	end 'handler'
	return verdict
end 'verdictOf'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("hostname")
	#else
		let exe = Executable.name("sh")
	#endif
	var control = Configuration.create(exe, deadline: childRunDeadlineMs)
	control.standardOutput = OutputDestination.discard
	var missingStdin = Configuration.create(exe, deadline: childRunDeadlineMs)
	missingStdin.standardInput = InputSource.file((try Directory.currentPath() otherwise panic("no working directory")).join("maxon-spec-no-such-stdin-xyzzy.txt"))
	var missingStdoutDir = Configuration.create(exe, deadline: childRunDeadlineMs)
	missingStdoutDir.standardOutput = OutputDestination.file((try Directory.currentPath() otherwise panic("no working directory")).join("maxon-spec-no-such-dir-xyzzy").join("out.txt"))
	print("control={verdictOf(control)} stdin={verdictOf(missingStdin)} stdout={verdictOf(missingStdoutDir)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
control=ran stdin=spawnFailed stdout=spawnFailed
```

<!-- test: subprocess-a-relative-executable-resolves-against-the-working-directory -->
⭐ **A RELATIVE `Executable.path` IS RELATIVE TO THE CHILD'S `workingDirectory` ON EVERY OS.** Hosts
disagree on whether a launch path is read before or after the child enters its directory
(`CreateProcessW` reads it first, against the PARENT's directory), so the runtime's lookup joins it onto the
working directory made absolute, which reads the same either way. A file that is only in the parent's directory is `executableNotFound` everywhere, and a RELATIVE
working directory is anchored once, to the parent's directory, rather than applied twice by a child that
has already entered it. An `Executable.name` that carries a directory part names a place rather than
something to search for, so it is resolved exactly as the same relative `Executable.path` is, and the second
line answers what the first does.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function verdictOf(executable Executable, workingDirectory FilePath) returns String
	var config = Configuration.create(executable, deadline: childRunDeadlineMs)
	config.workingDirectory = WorkingDirectory.at(workingDirectory.clone())
	var verdict = "ran"
	try config.run() otherwise (e) 'handler'
		match e 'kind'
			executableNotFound then verdict = "executableNotFound"
			foundRelativeToWorkingDirectory then verdict = "foundRelativeToWorkingDirectory"
			spawnFailed then verdict = "spawnFailed"
			timeout or
			busy or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused then verdict = "other"
		end 'kind'
	end 'handler'
	return verdict
end 'verdictOf'

function placeTool(dir FilePath, name String)
	#if os(Windows)
		let systemTool = try FilePath.from("C:\\Windows\\System32\\hostname.exe") otherwise panic("a literal path is well formed")
		let image = try File.readBinary(systemTool) otherwise panic("hostname.exe is readable")
		try File.writeBinary(dir.join(name), content: image) otherwise panic("the tool's directory is writable")
	#else
		try File.writeText(dir.join(name), content: "#!/bin/sh\nexit 0\n", mode: FilePermission.executable) otherwise panic("the tool's directory is writable")
	#endif
end 'placeTool'

function dotRelative(name String) returns String
	#if os(Windows)
		return ".\\{name}"
	#else
		return "./{name}"
	#endif
end 'dotRelative'

function pathTo(name String) returns Executable
	return Executable.path(try FilePath.from(dotRelative(name)) otherwise panic("a dot-relative file name is a well-formed path"))
end 'pathTo'

function main() returns ExitCode
	let parentDir = try Directory.currentPath() otherwise panic("no working directory")
	let childDirName = "maxon-spec-relative-child-cwd"
	let childDir = parentDir.join(childDirName)
	let relativeChildDir = try FilePath.from(childDirName) otherwise panic("a bare directory name is a well-formed path")
	try Directory.createAll(childDir) otherwise panic("cannot make the child directory")
	#if os(Windows)
		let parentOnly = "maxon-spec-parent-cwd-only-tool.exe"
		let childOnly = "maxon-spec-child-cwd-only-tool.exe"
	#else
		let parentOnly = "maxon-spec-parent-cwd-only-tool"
		let childOnly = "maxon-spec-child-cwd-only-tool"
	#endif
	placeTool(parentDir, name: parentOnly)
	placeTool(childDir, name: childOnly)
	print("parent-cwd-only={verdictOf(pathTo(parentOnly), workingDirectory: childDir)} child-cwd-only={verdictOf(pathTo(childOnly), workingDirectory: childDir)} relative-directory={verdictOf(pathTo(childOnly), workingDirectory: relativeChildDir)}\n")
	print("name parent-cwd-only={verdictOf(Executable.name(dotRelative(parentOnly)), workingDirectory: childDir)} name child-cwd-only={verdictOf(Executable.name(dotRelative(childOnly)), workingDirectory: childDir)} name relative-directory={verdictOf(Executable.name(dotRelative(childOnly)), workingDirectory: relativeChildDir)}\n")
	try File.delete(parentDir.join(parentOnly)) otherwise panic("the parent-side tool can be removed")
	try File.delete(childDir.join(childOnly)) otherwise panic("the child-side tool can be removed")
	try Directory.delete(childDir) otherwise panic("the child directory can be removed")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
parent-cwd-only=executableNotFound child-cwd-only=ran relative-directory=ran
name parent-cwd-only=executableNotFound name child-cwd-only=ran name relative-directory=ran
```

<!-- test: subprocess-a-missing-working-directory-is-spawn-failed -->
⭐ **A `workingDirectory` THAT DOES NOT EXIST IS `spawnFailed` ON EVERY OS, AND THE CHILD NEVER RUNS.** It
fails with a not-found code on POSIX, so it too is a step only the runtime can tell apart from the launch.
The executable is one every lane finds, so `executableNotFound` would be a wrong answer about it.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("exit 0")
	#else
		let exe = Executable.name("sh")
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("exit 0")
	#endif
	var verdict = "ran"
	try MxSubprocess.run(exe, arguments: argv, workingDirectory: WorkingDirectory.at((try Directory.currentPath() otherwise panic("no working directory")).join("maxon-spec-no-such-working-directory-xyzzy")), deadline: childRunDeadlineMs) otherwise (e) 'handler'
		match e 'kind'
			executableNotFound then verdict = "executableNotFound"
			foundRelativeToWorkingDirectory then verdict = "foundRelativeToWorkingDirectory"
			spawnFailed then verdict = "spawnFailed"
			timeout or
			busy or
			ioFailed or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld or
			treeNotEnded or
			detachRefused then verdict = "other"
		end 'kind'
	end 'handler'
	print("{verdict}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
spawnFailed
```

<!-- test: subprocess-an-empty-working-directory-is-spawn-failed-and-names-the-inherit-case -->
An empty path names no directory, so `WorkingDirectory.at` of one is refused as `spawnFailed` before the spawn, and the
message names `WorkingDirectory.inherit`, the way to start the child in the parent's working directory.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
	#else
		let exe = Executable.name("sh")
	#endif
	try MxSubprocess.run(exe, arguments: StringArray.create(0), workingDirectory: WorkingDirectory.at(FilePath.empty()), deadline: childRunDeadlineMs) otherwise (e) 'handler'
		match e 'kind'
			spawnFailed(reason) then print("spawnFailed names inherit {reason.contains("WorkingDirectory.inherit")}\n")
			default panic("an empty working directory is refused as spawnFailed")
		end 'kind'
	end 'handler'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
spawnFailed names inherit true
```

<!-- test: subprocess-exit-code -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("exit 42")
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("exit 42")
	#endif
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 2
	if not result.status.exitedWith(42) 'check-exit'
		return 3
	end 'check-exit'
	if result.succeeded() 'check-success'
		return 4
	end 'check-success'
	let exitedAsAsked = match result.status 'status'
		exited(c) gives c == 42
		signalled gives false
	end 'status'
	if not exitedAsAsked 'check-status'
		return 5
	end 'check-status'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-a-child-a-signal-killed-is-signalled -->
<!-- unsupported-targets: x64-windows -->
A child that a signal ends is reported as `signalled` with the signal's number, never as `exited` with
`128 + signal`: the shell below kills itself with SIGKILL, so the status is `signalled 9`. A runtime that
reported only exit codes answers `exited 137` here.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push("kill -9 $$")
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 3
	let described = match result.status 'status'
		exited(c) gives "exited {c}"
		signalled(c) gives "signalled {c}"
	end 'status'
	print("{described}\n")
	return 0
end 'main'
```
```stdout
signalled 9
```
```exitcode
0
```

<!-- test: subprocess-streaming-poll-exit-reports-how-the-child-ended -->
`pollExit()` answers how a streaming child ended once it has: on Windows the child exits 42 and is
`exited 42`; on a POSIX host the shell kills itself with SIGKILL and is `signalled 9`.
```maxon
function describeStatus(status TerminationStatus) returns String
	return match status 'status'
		exited(c) gives "exited {c}"
		signalled(c) gives "signalled {c}"
	end 'status'
end 'describeStatus'

function describePoll(poll ExitPoll) returns String
	return match poll 'poll'
		running gives "running"
		reapedElsewhere gives "reapedElsewhere"
		ended(status) gives describeStatus(status)
	end 'poll'
end 'describePoll'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("exit 42")
		let expected = "exited 42"
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("kill -9 $$")
		let expected = "signalled 9"
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	_ = try child.wait() otherwise return 4
	let seen = describePoll(child.pollExit())
	child.release()
	if seen != expected 'unexpected'
		print("{seen}\n")
		return 5
	end 'unexpected'
	print("ended as expected\n")
	return 0
end 'main'
```
```stdout
ended as expected
```
```exitcode
0
```

<!-- test: subprocess-stderr-collect -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	// `echo err 1>&2` writes "err" to stderr only (shell redirection works the
	// same in cmd and sh).
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("echo err 1>&2")
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("echo err 1>&2")
	#endif
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 2
	if not result.succeeded() 'check-success'
		return 3
	end 'check-success'
	if not result.stderr.contains("err") 'check-stderr'
		return 4
	end 'check-stderr'
	// Trim the stdout because some shells emit a trailing CRLF even for empty
	// commands. Empty/whitespace-only stdout is the success criterion.
	if not result.stdout.trim().isEmpty() 'check-stdout-empty'
		return 5
	end 'check-stdout-empty'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-collect-exceeds-pipe-buffer -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	// A child writing FAR more than one OS pipe buffer (65,536 bytes on macOS,
	// ~4 KiB on Windows), on BOTH streams at once: over 110 KB per stream, 1,100
	// lines of 100 characters from sh and 220 of 500 from cmd, whose echo costs
	// over a millisecond a line whatever its length (1,100 lines a stream took
	// cmd 3-10 s, near the run deadline). The child blocks in write() the moment the buffer
	// fills, so the parent has to be reading both streams WHILE it waits for the
	// child to exit: a runtime that waits first and drains afterwards deadlocks
	// here, and one that drains stdout to EOF before touching stderr deadlocks on
	// whichever stream it left alone. The volume comes from long lines rather than
	// many iterations because a shell loop of tens of thousands of iterations on a
	// loaded machine can starve past the run deadline.
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("(for /L %i in (1,1,220) do @echo 01234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789) & echo stdout-tail & (for /L %j in (1,1,220) do @echo 01234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789 1>&2) & echo stderr-tail 1>&2")
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("i=1; while [ $i -le 1100 ]; do echo 0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789; echo 0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789 1>&2; i=$((i+1)); done; echo stdout-tail; echo stderr-tail 1>&2")
	#endif
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 2
	if not result.succeeded() 'check-success'
		return 3
	end 'check-success'
	// Well past the largest pipe buffer either host uses, so neither count can be
	// satisfied by a single buffer's worth of output.
	if result.stdout.byteLength() < 100000 'check-stdout-size'
		return 4
	end 'check-stdout-size'
	if result.stderr.byteLength() < 100000 'check-stderr-size'
		return 5
	end 'check-stderr-size'
	// The LAST line, which only arrives if the capture ran to the child's exit
	// rather than stopping at the first buffer.
	if not result.stdout.contains("stdout-tail") 'check-stdout-tail'
		return 6
	end 'check-stdout-tail'
	if not result.stderr.contains("stderr-tail") 'check-stderr-tail'
		return 7
	end 'check-stderr-tail'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-process-execute -->
```maxon
function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("echo")
		argv.push("ok")
	#else
		let exe = Executable.path(try FilePath.from("/bin/echo") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("ok")
	#endif
	let result = try MxSubprocess.run(exe, arguments: argv, workingDirectory: WorkingDirectory.at(try Directory.currentPath() otherwise panic("no working directory")), deadline: 5000) otherwise return 3
	if result.succeeded() 'check'
		return 0
	end 'check'
	return 1
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-async-await -->
Async round-trip: spawn `cmd /c echo hello` as a green thread via
`async Subprocess.run(...)` and consume the result through `try await`.
The fact that this compiles proves the function passes the async-yield
check (E3073 would fire if the body contained no yield point — but
`subprocessWaitCollect` is registered in `IoStubs`). Successful runtime
behaviour proves the trampoline's managed-arg incref + the TIB
save/restore in `EmitCallImportOnSystemStack` keep state consistent
across the green-thread entry to Win32.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("echo")
		argv.push("hello")
	#else
		let exe = Executable.path(try FilePath.from("/bin/echo") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("hello")
	#endif
	let p = async MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs)
	let result = try await p otherwise return 2
	if not result.succeeded() 'check-success'
		return 3
	end 'check-success'
	if not result.stdout.contains("hello") 'check-stdout'
		return 4
	end 'check-stdout'
	if not result.succeeded() 'check-exit'
		return 5
	end 'check-exit'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-async-multi -->
Spawn four `async Subprocess.run(...)` calls back-to-back, store the
promises in an array, then drain them in order. Each child is a
trivial `cmd /c echo` so the test stays well under the harness's
per-test timeout, but the pattern exercises the parts of the async
runtime that are easy to regress: managed-arg incref through the
async-spawn site (each promise holds a String + StringArray that
the caller's scope would otherwise decref); the trampoline's
mask-driven decref after the spawned function returns; the await
loop's interaction with multiple in-flight promises sitting on the
P's local queue; and the TIB save/restore around each child's
Win32 calls.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

typealias SubP = Promise with (MxCollectedOutput, MxSubprocessError)

typealias SubPArray = Array with SubP

typealias ChildCount = int(0 to 4)

function checked(consumes p SubP, index ChildCount) returns ExitCode
	let r = try await p otherwise return 2
	if not r.succeeded() 'check-success'
		return 3
	end 'check-success'
	if not r.stdout.contains("child-{index}") 'check-stdout'
		return 4
	end 'check-stdout'
	if not r.succeeded() 'check-exit'
		return 5
	end 'check-exit'
	return 0
end 'checked'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
	#else
		let exe = Executable.path(try FilePath.from("/bin/echo") otherwise return 7)
	#endif
	let count = 4 as ChildCount
	var promises = SubPArray.create(0)
	var i = 0 as ChildCount
	while i < count 'spawn'
		var argv = StringArray.create(0)
		#if os(Windows)
			argv.push("/c")
			argv.push("echo")
		#endif
		argv.push("child-{i}")
		promises.push(async MxSubprocess.run(exe.clone(), arguments: argv.clone(), deadline: childRunDeadlineMs))
		i = i + 1
	end 'spawn'
	var j = 0 as ChildCount
	var failure = 0 as ExitCode
	for p in promises.drain() 'drain'
		let code = checked(p, index: j)
		if code != 0 and failure == 0 'firstFailure'
			failure = code
		end 'firstFailure'
		j = try j + 1 otherwise panic("four children are drained")
	end 'drain'
	if failure != 0 'failed'
		return failure
	end 'failed'
	if j != count 'check-count'
		return 6
	end 'check-count'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-async-parallel -->
Spawn four `async Subprocess.run(...)` calls that each sleep ~1 second
(`ping 127.0.0.1 -n 2` does one ping immediately, waits ~1s, then a
second ping for ~1050ms total). With the local-queue length crossing
the work-stealing threshold (≥2), idle worker Ps lift the extra GTs
off P[0]'s queue and run their subprocess waits on their own OS
threads.

⭐ **THE ASSERTION IS ABOUT WHEN THE FOUR FINISH RELATIVE TO EACH OTHER,
INSIDE ONE BATCH, SO A CHANGE IN MACHINE LOAD CANNOT MOVE IT.** The
program records the time, since the batch started, at which each await
returns. Overlapped children all finish about one child-duration after
the start, so the four times sit close together. Children run one after
another finish one child-duration apart, so the last finishes about
three child-durations after the first.

The yardstick is the FIRST completion time, measured in the same window:
no child can finish before its own duration has passed, so the first
completion is at least one child-duration, on any host and at any load.
The case fails when the spread between the first and last completion
reaches TWICE that first completion. Sequential dispatch spreads them
about three durations, which that bound refuses; a loaded parallel run
spreads them only by its spawn and wake-up skew, which stays far below
two full child-durations.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

typealias SubP = Promise with (MxCollectedOutput, MxSubprocessError)

typealias SubPArray = Array with SubP

typealias ChildTally = int(0 to 4)

let ChildCount = 4

let SpreadAllowanceInFirstCompletions = 2

function sleepArgs() returns StringArray
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
		argv.push("ping")
		argv.push("127.0.0.1")
		argv.push("-n")
		argv.push("2")
	#else
		argv.push("1")
	#endif
	return argv
end 'sleepArgs'

function succeeded(consumes p SubP) returns ExitCode
	let r = try await p otherwise return 2
	if not r.succeeded() 'check-success'
		return 3
	end 'check-success'
	return 0
end 'succeeded'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
	#else
		let exe = Executable.path(try FilePath.from("/bin/sleep") otherwise return 7)
	#endif
	var promises = SubPArray.create(0)
	let start = Clock.nowMs()
	var spawned = 0 as ChildTally
	while spawned < ChildCount 'spawn'
		promises.push(async MxSubprocess.run(exe.clone(), arguments: sleepArgs(), deadline: childRunDeadlineMs))
		spawned = spawned + 1
	end 'spawn'
	var awaited = 0 as ChildTally
	var firstCompletion = 0 as DurationMs
	var lastCompletion = 0 as DurationMs
	var failure = 0 as ExitCode
	for p in promises.drain() 'drain'
		let code = succeeded(p)
		if code != 0 and failure == 0 'firstFailure'
			failure = code
		end 'firstFailure'
		let completedAt = Clock.elapsedMs(start)
		if awaited == 0 'isFirst'
			firstCompletion = completedAt
		end 'isFirst'
		lastCompletion = completedAt
		awaited = try awaited + 1 otherwise panic("four children are drained")
	end 'drain'
	if failure != 0 'failed'
		return failure
	end 'failed'
	let spread = try lastCompletion - firstCompletion otherwise panic("the last completion is not before the first")
	let allowance = try firstCompletion * SpreadAllowanceInFirstCompletions otherwise panic("out of range")
	if spread >= allowance 'check-overlap'
		return 4
	end 'check-overlap'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: subprocess-collected-output-keeps-an-embedded-nul -->
**A CHILD'S OUTPUT IS BYTES, AND A ZERO BYTE IS ONE OF THEM.** Every reader in this API answers a
`String` built over a `__ManagedMemory`, and that record carries an explicit length — so the byte
`0x00` is ordinary content in the middle of a capture, not a terminator. A compiler that recovered
the length with `strlen` instead would end the answer at the first one and report a SHORT capture
with no error, no diagnostic and exit 0: the caller cannot tell a truncated read from a short child.

The child is THIS TEST'S OWN EXECUTABLE, re-run with one argument. Nothing portable in `cmd.exe` or
`/bin/sh` writes a NUL to a pipe, and a case that cannot produce the byte cannot assert anything
about it — so the program plays both parts, and the same two `Executable`/`CommandLine` doors that
make that possible are also on trial: `Process.executablePath()` must answer a path the spawn can
run, and `CommandLine.args()` must deliver the argument that selects the child branch.

Both captured streams are asserted, with DIFFERENT content and different lengths, so a stdout answer
standing in for stderr is a visible failure rather than a coincidence. The bytes either side of the
NUL are printed individually: a length alone would pass for a reader that answered five bytes of
the wrong thing.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function describe(label String, text String) returns String
	let bytes = text.toByteArray()
	var line = "{label} len={bytes.count()} ["
	for i in 0 upto bytes.count() 'byteLoop'
		let value = bytes.get(i)
		if i > 0 'separator'
			line = "{line} "
		end 'separator'
		line = "{line}{value}"
	end 'byteLoop'
	return "{line}]"
end 'describe'

function runChild()
	// "ab\0cd" on stdout, "w\0x" on stderr — a NUL in the middle of each, and two different lengths.
	var out = ByteArray.create(0)
	out.push(97)
	out.push(98)
	out.push(0)
	out.push(99)
	out.push(100)
	print(String.from(out))
	var err = ByteArray.create(0)
	err.push(119)
	err.push(0)
	err.push(120)
	printError(String.from(err))
end 'runChild'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		runChild()
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 3
	print("{describe("stdout", text: result.stdout)}\n")
	print("{describe("stderr", text: result.stderr)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
stdout len=5 [97 98 0 99 100]
stderr len=3 [119 0 120]
```

<!-- test: subprocess-streaming-readers-keep-an-embedded-nul -->
`subprocess-collected-output-keeps-an-embedded-nul`'s subject on the STREAMING path, where the three
reads are separate code and could each lose the byte on their own. All three are exercised against
one child, because they are three different questions about the same stream:

- `readBytes(5)` on the stdout reader asks for a COUNT, and the count is the whole of its answer: the
  child writes the line below straight after the payload, so a read that measured its answer any other
  way would run into `ef\0g` rather than stop at five.
- `readLine()` on the same reader stops at a newline, so its answer's length is decided by the
  terminator rather than by the request, and it must still carry the zero byte in the middle.
- `readLine()` on the stderr reader is the second stream: its content differs from stdout's so an
  answer copied from the wrong pipe reads as a wrong answer, not as a pass.

The child writes stdout twice — a bare five-byte payload for the count reader, then a terminated
line — and the readers are called in that order, which also asserts the two share one buffer: a
byte reader with a buffer of its own would leave the line reader waiting on bytes already pulled off
the pipe.
```maxon
function describe(label String, text String) returns String
	let bytes = text.toByteArray()
	var line = "{label} len={bytes.count()} ["
	for i in 0 upto bytes.count() 'byteLoop'
		let value = bytes.get(i)
		if i > 0 'separator'
			line = "{line} "
		end 'separator'
		line = "{line}{value}"
	end 'byteLoop'
	return "{line}]"
end 'describe'

function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function runChild()
	// Payload for the count reader: "ab\0cd", no terminator.
	var payload = ByteArray.create(0)
	payload.push(97)
	payload.push(98)
	payload.push(0)
	payload.push(99)
	payload.push(100)
	print(String.from(payload))
	// Then a line for the line reader: "ef\0g\n".
	var line = ByteArray.create(0)
	line.push(101)
	line.push(102)
	line.push(0)
	line.push(103)
	line.push(10)
	print(String.from(line))
	// And one on the other stream: "w\0xy\n".
	var errLine = ByteArray.create(0)
	errLine.push(119)
	errLine.push(0)
	errLine.push(120)
	errLine.push(121)
	errLine.push(10)
	printError(String.from(errLine))
end 'runChild'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		runChild()
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var out = try child.takeStdout() otherwise return 4
	var err = try child.takeStderr() otherwise return 4
	let counted = String.from(try out.readBytes(5) otherwise return 4)
	let lined = textOf(try out.readLine() otherwise return 5)
	let errored = textOf(try err.readLine() otherwise return 6)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{describe("bytes", text: counted)}\n")
	print("{describe("line", text: lined)}\n")
	print("{describe("errline", text: errored)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bytes len=5 [97 98 0 99 100]
line len=4 [101 102 0 103]
errline len=4 [119 0 120 121]
```

<!-- test: subprocess-an-argument-holding-a-nul-is-refused-before-the-spawn -->
An argument holding a NUL cannot reach a child intact on any OS, so the spawn is refused as `spawnFailed`
before anything starts, and the child never runs. The child is this case's own executable, which prints
every argument it was given, so a spawn that went ahead shows exactly how the argument list arrived.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function runChild()
	let args = CommandLine.args()
	var line = "child ran"
	for (iter, arg) in args.enumerated() 'each'
		if iter > 0 'afterProgram'
			line = "{line} [{arg}]"
		end 'afterProgram'
	end 'each'
	print("{line}\n")
end 'runChild'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		runChild()
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("child")
	argv.push("a\0b")
	argv.push("after")
	if let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) 'ran'
		print("ran: {result.stdout}")
	end 'ran' else (e) 'refused'
		print("refused {e.name}\n")
	end 'refused'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused spawnFailed
```

<!-- test: subprocess-an-environment-entry-holding-a-nul-is-refused-before-the-spawn -->
An environment variable whose name or value holds a NUL cannot reach a child intact on any OS, so the spawn
is refused as `spawnFailed` before anything starts, for every arm that hands the child variables of its own.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function attempt(label String, config Configuration)
	if let result = try config.run() 'ran'
		print("{label}: ran: {result.stdout}")
	end 'ran' else (e) 'refused'
		print("{label}: refused {e.name}\n")
	end 'refused'
end 'attempt'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("child ran\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("child")
	var value = Configuration.create(exe, deadline: childRunDeadlineMs)
	value.arguments = argv.clone()
	var valueVars = EnvMap.create()
	valueVars.upsert("MAXON_SPEC_NUL_VALUE", value: "a\0b")
	value.environment = Environment.inheritUpdating(valueVars)
	attempt("value", config: value)
	var name = Configuration.create(exe, deadline: childRunDeadlineMs)
	name.arguments = argv.clone()
	var nameVars = EnvMap.create()
	nameVars.upsert("MAXON_SPEC\0NUL_NAME", value: "v")
	name.environment = Environment.inheritUpdating(nameVars)
	attempt("name", config: name)
	var custom = Configuration.create(exe, deadline: childRunDeadlineMs)
	custom.arguments = argv
	var customVars = EnvMap.create()
	customVars.upsert("MAXON_SPEC_NUL_CUSTOM", value: "a\0b")
	custom.environment = Environment.custom(customVars)
	attempt("custom", config: custom)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
value: refused spawnFailed
name: refused spawnFailed
custom: refused spawnFailed
```

<!-- test: subprocess-an-environment-name-that-no-child-can-read-is-refused-before-the-spawn -->
<!-- unsupported-targets: wasm32-wasi -->
A name ends at the first `=` of its entry, so a variable whose name is empty or holds one would reach the child as another
variable, or as none. The spawn is refused as `spawnFailed` before anything starts, as `Process.setEnvironmentVariable`
refuses the name.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function attempt(label String, environment Environment) returns bool
	let me = try Process.executablePath() otherwise return false
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = ["child"]
	config.environment = environment.clone()
	if let result = try config.run() 'ran'
		print("{label}: ran: {result.stdout}\n")
	end 'ran' else (e) 'refused'
		print("{label}: {e.displayReason()}\n")
	end 'refused'
	return true
end 'attempt'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		let value = try Process.environmentVariable("MAXON_SPEC_A") otherwise "nothing"
		print("the child has MAXON_SPEC_A as {value}")
		return 0
	end 'childMode'
	if not attempt("custom", environment: Environment.custom(["MAXON_SPEC_A=x": "v"])) then return 2
	if not attempt("updating", environment: Environment.inheritUpdating(["MAXON_SPEC_A=x": "v"])) then return 2
	if not attempt("empty", environment: Environment.inheritUpdating(["": "v"])) then return 2
	return 0
end 'main'
```
```exitcode
0
```
```stdout
custom: spawn failed: the environment variable name 'MAXON_SPEC_A=x' holds a '=', which ends a name
updating: spawn failed: the environment variable name 'MAXON_SPEC_A=x' holds a '=', which ends a name
empty: spawn failed: an environment variable name is empty
```

<!-- test: subprocess-the-variable-a-refusal-names-is-the-first-in-name-order -->
<!-- unsupported-targets: wasm32-wasi -->
Of several variables of a map that a spawn refuses, the refusal names the first in name order, whatever order the map
walks them in, so one environment is refused in the same words on every run.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	var vars = EnvMap.create()
	for name in ["MAXON_SPEC_NUL_E", "MAXON_SPEC_NUL_B", "MAXON_SPEC_NUL_G", "MAXON_SPEC_NUL_A", "MAXON_SPEC_NUL_F", "MAXON_SPEC_NUL_C", "MAXON_SPEC_NUL_H", "MAXON_SPEC_NUL_D"] 'eachName'
		vars.upsert(name.clone(), value: "a\0b")
	end 'eachName'
	var config = Configuration.create(Executable.path(try Process.executablePath() otherwise return 2), deadline: childRunDeadlineMs)
	config.environment = Environment.custom(vars)
	_ = try config.run() otherwise (e) 'refused'
		print("{e.displayReason()}\n")
		return 0
	end 'refused'
	print("ran\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
spawn failed: the value of environment variable 'MAXON_SPEC_NUL_A' holds a NUL byte, which no operating system passes to a child intact
```

<!-- test: subprocess-a-working-directory-holding-a-nul-is-refused-before-the-spawn -->
A working directory holding a NUL names no directory, never the one named by the bytes before the NUL — so
the spawn is refused as `spawnFailed` and the child never runs, even when that prefix is a directory that
exists.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("child ran in {(try Directory.currentPath() otherwise panic("no working directory")).filename()}\n")
		return 0
	end 'childMode'
	let prefix = (try Directory.currentPath() otherwise panic("no working directory")).join("subprocess-nul-working-directory")
	try Directory.createAll(prefix) otherwise 'setup'
		return 2
	end 'setup'
	let exe = Executable.path(try Process.executablePath() otherwise return 3)
	var argv = StringArray.create(0)
	argv.push("child")
	if let result = try MxSubprocess.run(exe, arguments: argv, workingDirectory: WorkingDirectory.at((try Directory.currentPath() otherwise panic("no working directory")).join("subprocess-nul-working-directory\0x")), deadline: childRunDeadlineMs) 'ran'
		print("ran: {result.stdout}")
	end 'ran' else (e) 'refused'
		print("refused {e.name}\n")
	end 'refused'
	try Directory.delete(prefix) otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused spawnFailed
```

<!-- test: subprocess-a-program-path-holding-a-nul-is-refused-before-the-spawn -->
A program path holding a NUL names no program, never the one named by the bytes before the NUL — so the
spawn is refused as `spawnFailed` and nothing runs, even when that prefix is this case's own executable.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("child ran\n")
		return 0
	end 'childMode'
	let me = try Process.executablePath() otherwise return 2
	let folder = try me.parent() otherwise return 3
	let exe = Executable.path(folder.join("{me.filename()}\0x"))
	var argv = StringArray.create(0)
	argv.push("child")
	if let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) 'ran'
		print("ran: {result.stdout}")
	end 'ran' else (e) 'refused'
		print("refused {e.name}\n")
	end 'refused'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused spawnFailed
```

<!-- test: subprocess-a-redirect-file-path-holding-a-nul-is-refused-before-the-spawn -->
A redirect file whose path holds a NUL names no file, never the one named by the bytes before the NUL — so
a spawn that reads stdin from one, or writes stdout or stderr to one, is refused as `spawnFailed` and the
child never runs. The prefix is a file that exists, and it is neither read from nor written to.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function attempt(label String, config Configuration)
	if let result = try config.run() 'ran'
		print("{label}: ran: {result.stdout}")
	end 'ran' else (e) 'refused'
		print("{label}: refused {e.name}\n")
	end 'refused'
end 'attempt'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("child ran\n")
		printError("child ran\n")
		return 0
	end 'childMode'
	let prefix = (try Directory.currentPath() otherwise panic("no working directory")).join("subprocess-nul-redirect")
	let holding = (try Directory.currentPath() otherwise panic("no working directory")).join("subprocess-nul-redirect\0x")
	try File.writeText(prefix, content: "x") otherwise return 2
	let exe = Executable.path(try Process.executablePath() otherwise return 3)
	var argv = StringArray.create(0)
	argv.push("child")
	var input = Configuration.create(exe, deadline: childRunDeadlineMs)
	input.arguments = argv.clone()
	input.standardInput = InputSource.file(holding.clone())
	attempt("stdin", config: input)
	var output = Configuration.create(exe, deadline: childRunDeadlineMs)
	output.arguments = argv.clone()
	output.standardOutput = OutputDestination.file(holding.clone())
	attempt("stdout", config: output)
	var errors = Configuration.create(exe, deadline: childRunDeadlineMs)
	errors.arguments = argv
	errors.standardError = OutputDestination.file(holding)
	attempt("stderr", config: errors)
	let kept = try File.readText(prefix) otherwise "(gone)"
	print("prefix holds {kept}\n")
	try File.delete(prefix) otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```
```stdout
stdin: refused spawnFailed
stdout: refused spawnFailed
stderr: refused spawnFailed
prefix holds x
```

<!-- test: subprocess-stdin-bytes-holding-a-nul-reach-the-child-whole -->
A stdin payload is bytes, and a zero byte is one of them: every door that feeds a child's stdin delivers a
payload holding a NUL whole, never cut at the NUL. The child is this case's own executable, which reads its
stdin to the end and prints the count and the value of every byte it received.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function readAllStdin() returns String
	var stdin = Console.stdin()
	let read = try stdin.readToEnd() otherwise (e) 'unread'
		return "read threw {e.name}"
	end 'unread'
	let received = read
	var line = "{received.count()} bytes ["
	for (iter, value) in received.enumerated() 'each'
		if iter > 0 'separator'
			line = "{line} "
		end 'separator'
		line = "{line}{value}"
	end 'each'
	return "{line}]"
end 'readAllStdin'

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() > 1 'childMode'
		print("{readAllStdin()}\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("child")
	var fed = Configuration.create(exe, deadline: childRunDeadlineMs)
	fed.arguments = argv.clone()
	fed.standardInput = InputSource.bytes("a\0b")
	let fedResult = try fed.run() otherwise return 3
	print("bytes: {fedResult.stdout}")
	var streamed = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 4
	var reader = try streamed.takeStdout() otherwise return 4
	try streamed.writeStdinLine("a\0b") otherwise return 5
	streamed.closeStdin()
	let read = try reader.readLine() otherwise return 6
	let streamedLine = match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
	_ = try streamed.wait() otherwise return 7
	streamed.release()
	print("streamed: {streamedLine}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bytes: 3 bytes [97 0 98]
streamed: 4 bytes [97 0 98 10]
```

<!-- test: subprocess-a-spawn-whose-pipes-cannot-be-made-fails-instead-of-panicking -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows -->
A spawn whose stdin or stdout pipe cannot be made fails as `spawnFailed`, and nothing panics. The case runs
itself under `/bin/sh` with `ulimit -n` lowered, and that child opens its own executable until the open
fails, so every descriptor the process may hold is in use; then it spawns once feeding stdin and once
collecting stdout, every other stream inherited so that pipe is the only descriptor the spawn needs. The
case is POSIX-only because Windows has no per-process handle limit a program can lower and reach in a test.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function attempt(label String, config Configuration)
	if let result = try config.run() 'ran'
		print("{label}: ran: {result.stdout}")
	end 'ran' else (e) 'refused'
		print("{label}: refused {e.displayReason()}\n")
	end 'refused'
end 'attempt'

function spawnWithoutDescriptors(exe Executable)
	var argv = StringArray.create(0)
	argv.push("grandchild")
	var fed = Configuration.create(exe, deadline: childRunDeadlineMs)
	fed.arguments = argv.clone()
	fed.standardInput = InputSource.bytes("x")
	fed.standardOutput = OutputDestination.inherit
	fed.standardError = OutputDestination.inherit
	attempt("stdin pipe", config: fed)
	var collected = Configuration.create(exe, deadline: childRunDeadlineMs)
	collected.arguments = argv
	collected.standardInput = InputSource.inherit
	collected.standardError = OutputDestination.inherit
	attempt("stdout pipe", config: collected)
end 'spawnWithoutDescriptors'

function exhaustThenSpawn(me FilePath)
	let held = try __ManagedFile.openRead(me.path.toByteArray().managed) otherwise 'exhausted'
		print("exhausted\n")
		spawnWithoutDescriptors(Executable.path(me.clone()))
		return
	end 'exhausted'
	exhaustThenSpawn(me)
	try held.close() otherwise panic("out of range")
end 'exhaustThenSpawn'

function main() returns ExitCode
	let me = try Process.executablePath() otherwise return 2
	let args = CommandLine.args()
	if args.count() > 1 'childMode'
		if (args.get(1)) == "grandchild" 'ranAnyway'
			print("grandchild ran\n")
			return 0
		end 'ranAnyway'
		exhaustThenSpawn(me)
		return 0
	end 'childMode'
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push("ulimit -n 64; exec \"$0\" child")
	argv.push(me.path)
	let result = try MxSubprocess.run(Executable.path(try FilePath.from("/bin/sh") otherwise return 3), arguments: argv, deadline: childRunDeadlineMs) otherwise return 4
	print(result.stdout)
	print("child exit {codeOfExit(result.status)}\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
0
```
```stdout
exhausted
stdin pipe: refused spawn failed: os error 4
stdout pipe: refused spawn failed: os error 4
child exit 0
```

<!-- test: subprocess-a-stdin-pipe-that-cannot-be-created-reports-the-creations-own-error -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
<!-- process: own -->
A spawn whose stdin pipe cannot be created fails with the error the creation itself reported, not one from a
later call made on the handle that was never created. A Windows pipe is named `mx` followed by sixteen digits
spelling the spawning process's id and a per-process sequence number, so a PowerShell child this program starts
occupies every one of the first sixty-four such names with a single-instance server before it says `ready`,
spelling the digits 10 to 15 as `a` to `f`. The next
spawn's stdin pipe takes one of those names, and Windows refuses a second instance of a single-instance pipe with
`ERROR_PIPE_BUSY`, 231.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	var holderArgv = StringArray.create(0)
	holderArgv.push("-NoProfile")
	holderArgv.push("-Command")
	holderArgv.push("$parent = (Get-CimInstance Win32_Process -Filter ('ProcessId=' + $PID)).ParentProcessId; $held = @(); foreach ($letters in 87) \{ foreach ($seq in 0..63) \{ $v = ([int64]$parent -shl 32) -bor $seq; $name = 'mx' + (-join (15..0 | ForEach-Object \{ $n = ($v -shr (4 * $_)) -band 15; [char]($n + $(if ($n -lt 10) \{ 48 \} else \{ $letters \})) \})); try \{ $held += New-Object System.IO.Pipes.NamedPipeServerStream($name, 'InOut', 1) \} catch \{ \} \} \}; [Console]::Out.WriteLine('ready'); [Console]::Out.Flush(); [void][Console]::In.ReadLine()")
	var holder = try StreamingSubprocess.spawn(Executable.name("powershell"), arguments: holderArgv) otherwise return 2
	var reader = try holder.takeStdout() otherwise return 3
	let read = try reader.readLine() otherwise return 3
	let announced = match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
	print("holder ready: {announced.startsWith("ready")}\n")
	var argv = StringArray.create(0)
	argv.push("/c")
	argv.push("exit")
	var fed = Configuration.create(Executable.name("cmd"), deadline: childRunDeadlineMs)
	fed.arguments = argv
	fed.standardInput = InputSource.bytes("x")
	if let result = try fed.run() 'ran'
		print("fed: ran with exit {codeOfExit(result.status)}\n")
	end 'ran' else (e) 'refused'
		print("fed: refused {e.displayReason()}\n")
	end 'refused'
	holder.closeStdin()
	_ = try holder.wait() otherwise return 4
	holder.release()
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
0
```
```stdout
holder ready: true
fed: refused spawn failed: os error 231
```

<!-- test: subprocess-a-program-started-with-its-stdin-closed-reads-and-hands-on-the-null-device -->
<!-- unsupported-targets: x64-windows -->
A program started with its standard input closed reads its standard input as the null device, and a child that
inherits it does too. Such a program's first new descriptor is 0, so unless the runtime reopens a closed standard
descriptor on the null device at start-up, whatever it opens first — the poller, or the first pipe of a spawn —
becomes its standard input. The case runs itself under `/bin/sh` with `<&-`, and that child spawns a grandchild
feeding its stdin, then runs `/bin/cat` with stdin inherited: on the null device `cat` reads end of file at once
and exits 0 having written nothing to either stream.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function spawnWithStdinClosed(exe Executable)
	var fedArgv = StringArray.create(0)
	fedArgv.push("fed")
	var fed = Configuration.create(exe, deadline: childRunDeadlineMs)
	fed.arguments = fedArgv
	fed.standardInput = InputSource.bytes("xyz")
	if let result = try fed.run() 'ran'
		print("fed: ran: {result.stdout}")
	end 'ran' else (e) 'refused'
		print("fed: refused {e.displayReason()}\n")
	end 'refused'
	var inherited = Configuration.create(Executable.path(try FilePath.from("/bin/cat") otherwise panic("/bin/cat is a valid path")), deadline: childRunDeadlineMs)
	inherited.standardInput = InputSource.inherit
	if let result = try inherited.run() 'catRan'
		print("inherited: cat exit {codeOfExit(result.status)} stdout {result.stdout.byteLength()} bytes stderr {result.stderr.byteLength()} bytes\n")
	end 'catRan' else (e) 'catRefused'
		print("inherited: refused {e.displayReason()}\n")
	end 'catRefused'
end 'spawnWithStdinClosed'

function main() returns ExitCode
	let me = try Process.executablePath() otherwise return 2
	let args = CommandLine.args()
	if args.count() > 1 'childMode'
		let mode = args.get(1)
		if mode == "fed" 'readFed'
			var stdin = Console.stdin()
			let received = try stdin.readToEnd() otherwise (e) 'unread'
				print("read threw {e.name}\n")
				return 1
			end 'unread'
			print("{received.count()} bytes\n")
			return 0
		end 'readFed'
		spawnWithStdinClosed(Executable.path(me))
		return 0
	end 'childMode'
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push("exec \"$0\" child <&-")
	argv.push(me.path)
	let result = try MxSubprocess.run(Executable.path(try FilePath.from("/bin/sh") otherwise return 3), arguments: argv, deadline: childRunDeadlineMs) otherwise return 4
	print(result.stdout)
	print("child exit {codeOfExit(result.status)}\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
0
```
```stdout
fed: ran: 3 bytes
inherited: cat exit 0 stdout 0 bytes stderr 0 bytes
child exit 0
```

<!-- test: subprocess-a-child-that-writes-before-it-reads-gets-its-whole-stdin -->
A collected run feeds a child's stdin and drains its stdout together, so a child that writes more than a pipe
holds before it reads anything still receives its whole input. The child is this case's own executable: it
writes one mebibyte to stdout, then reads its stdin to the end and reports the count on stderr. The payload is
four times a pipe's capacity, so a push that waited for the child to read would wait on a child that is itself
waiting for its stdout to be drained. The run carries a ten-second deadline, which a healthy run never nears.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

typealias Tally = int(0 to i64.max)

let stdoutBlocks = 16

let stdinBlocks = 4

let deadlineMs = 10000

function block() returns String
	var text = ""
	for _ in 0 upto 65536 'byte'
		text = "{text}a"
	end 'byte'
	return text
end 'block'

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() > 1 'childMode'
		let chunk = block()
		for _ in 0 upto stdoutBlocks 'write'
			print(chunk)
		end 'write'
		var received = 0 as Tally
		var stdin = Console.stdin()
		while true 'drain'
			let read = try stdin.readBytes(4096) otherwise (e) 'unread'
				printError("child read threw {e.name}\n")
				return 1
			end 'unread'
			if read.count() == 0 'ended'
				break
			end 'ended'
			received = try received + (read.count() as Tally) otherwise panic("out of range")
		end 'drain'
		printError("child read {received} bytes\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	let chunk = block()
	var payload = ""
	for _ in 0 upto stdinBlocks 'fill'
		payload = "{payload}{chunk}"
	end 'fill'
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(exe, deadline: childRunDeadlineMs)
	config.arguments = argv
	config.standardInput = InputSource.bytes(payload)
	config.deadline = deadlineMs
	if let result = try config.run() 'ran'
		print("exit {codeOfExit(result.status)}\nstdout {result.stdout.byteLength()} bytes\n{result.stderr}")
	end 'ran' else (e) 'refused'
		print("refused {e.displayReason()}\n")
	end 'refused'
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
0
```
```stdout
exit 0
stdout 1048576 bytes
child read 262144 bytes
```

<!-- test: subprocess-a-child-inherits-no-other-spawns-pipe-ends -->
<!-- manual: runs 2.2 s alone on x64 Windows: it waits for a child that sleeps for seconds, which is waiting -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
A child inherits only the three standard handles its own spawn gives it, never the pipe ends another spawn is
setting up at the same moment. A service starts thirty detached `ping` children back to back, each living about
two seconds, while `main` collects `cmd /c echo hi` thirty times. A collected child's stdout ends when the last
copy of its write end is closed, so if a `ping` child inherited one of those write ends, that collect would last
until the `ping` exits. Every collect must finish well inside the `ping` children's lifetime.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

typealias Tally = int(0 to 30)

let rounds = 30 as Tally

let slowMs = 1500

let endsWithinMs = 30000

typealias PingArray = Array with ProcessIdentity

// A ping is named by the identity of the handle its start gives, which opens only that ping, so a process that takes the id of a
// ping that has ended is not mistaken for it.
service Spawner has stopPolicy Drain
	var started as Tally
	var pings as PingArray

	static function create() returns Self
		return Self{started: 0, pings: PingArray.create(0)}
	end 'create'

	export function burst(mutates self)
		var argv = StringArray.create(0)
		argv.push("-n")
		argv.push("3")
		argv.push("127.0.0.1")
		var config = Configuration.create(Executable.name("ping"), deadline: childRunDeadlineMs)
		config.arguments = argv
		for _ in 0 upto rounds 'spawn'
			let ping = try config.runDetached() otherwise panic("ping starts")
			self.pings.push(ping.identity())
			ping.close()
			self.started = try self.started + 1 otherwise panic("out of range")
		end 'spawn'
	end 'burst'

	export function count() returns Tally
		return self.started
	end 'count'

	export function stillRunningAfterWaiting() returns Tally
		var running = 0 as Tally
		for ping in self.pings 'eachPing'
			let found = try ping.waitExit(WaitDeadline.within(endsWithinMs)) otherwise panic("the wait for the end of ping {ping} failed")
			let endedInTime = match found 'found'
				ended gives true
				stillRunning gives false
			end 'found'
			if not endedInTime 'stillThere'
				running = try running + 1 otherwise panic("out of range")
			end 'stillThere'
		end 'eachPing'
		return running
	end 'stillRunningAfterWaiting'
end 'Spawner'

function main() returns ExitCode
	let spawner = spawn Spawner.create()
	try spawner.burst() otherwise panic("an open mailbox with room takes the send")
	var argv = StringArray.create(0)
	argv.push("/c")
	argv.push("echo hi")
	var echo = Configuration.create(Executable.name("cmd"), deadline: childRunDeadlineMs)
	echo.arguments = argv
	var slow = 0 as Tally
	var answered = 0 as Tally
	for _ in 0 upto rounds 'collect'
		let result = try echo.run() otherwise 'spawnerEnded'
			spawner.stop()
			return 2
		end 'spawnerEnded'
		if result.stdout.trim() == "hi" 'said'
			answered = answered + 1
		end 'said'
		if result.durationMs >= slowMs 'late'
			slow = slow + 1
		end 'late'
	end 'collect'
	let started = try await spawner.count() otherwise 'spawnerEnded'
		spawner.stop()
		return 3
	end 'spawnerEnded'
	let running = try await spawner.stillRunningAfterWaiting() otherwise 'spawnerEnded'
		spawner.stop()
		return 4
	end 'spawnerEnded'
	print("pings={started} collects={rounds} answered={answered} slow={slow} running={running}\n")
	spawner.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
pings=30 collects=30 answered=30 slow=0 running=0
```
<!-- test: subprocess-take-stdout-moves-the-stdout-side-out-of-the-child -->
`takeStdout` hands the child's stdout side to a `ChildOutputReader` that reads while the child keeps its stdin and its lifetime. The side is handed out once: a second `takeStdout` throws `SubprocessError.ioFailed`, and the reader taken first goes on reading.
```maxon
function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function secondTakeIsRefused(mutates child StreamingSubprocess) returns bool
	_ = try child.takeStdout() otherwise (e) 'refused'
		return match e 'why'
			ioFailed gives true
			executableNotFound or
			foundRelativeToWorkingDirectory or
			spawnFailed or
			busy or
			timeout or
			treeNotEnded or
			detachRefused or
			outputTooLong or
			inputTooLarge or
			statusLost or
			outputHeld gives false
		end 'why'
	end 'refused'
	return false
end 'secondTakeIsRefused'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		let argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	var reader = try child.takeStdout() otherwise return 4
	try child.writeStdinLine("alpha") otherwise return 5
	try child.writeStdinLine("beta") otherwise return 5
	child.closeStdin()
	let first = textOf(try reader.readLine() otherwise return 6)
	if not secondTakeIsRefused(child) 'takenTwice'
		child.release()
		return 7
	end 'takenTwice'
	let second = textOf(try reader.readLine() otherwise return 10)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{first} {second}\n")
	return 0
end 'main'
```
```stdout
alpha beta
```
```exitcode
0
```

<!-- test: subprocess-a-reader-moved-into-a-coroutine-drains-to-the-end-before-the-child-is-released -->
A coroutine drains a taken reader, moved into it through a `consumes` parameter, to the end of the stream; the child is waited for and released once the drain has been awaited, on the error path and the plain path alike. The lines are written and the child's stdin closed before the coroutine starts, so every read the coroutine makes has its answer on the way.
```maxon
typealias Lines = int(0 to 1000)

function drainOf(consumes reader ChildOutputReader) returns Lines throws StreamError
	var source = reader
	var count = 0 as Lines
	while true 'lineLoop'
		match try source.readLine() 'read'
			line then count = try count + 1 otherwise panic("a thousand lines at most")
			ended then return count
		end 'read'
	end 'lineLoop'
	panic("drainOf: the loop above is only left by `return` or `throw`")
end 'drainOf'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		var argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	var reader = try child.takeStdout() otherwise return 4
	try child.writeStdinLine("one") otherwise panic("a live child takes a line on its stdin")
	try child.writeStdinLine("two") otherwise panic("a live child takes a line on its stdin")
	child.closeStdin()
	let drain = async drainOf(reader)
	let lines = try await drain otherwise (e) 'drainFailed'
		child.release()
		print("{e.name}\n")
		return 9
	end 'drainFailed'
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{lines}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: subprocess-a-taken-reader-handed-to-a-coroutine-leaves-its-promise-storable -->
A taken reader moved into a coroutine through a `consumes` parameter leaves the caller nothing the coroutine holds, so the promise of the coroutine that drains it may be stored and awaited later.
```maxon
typealias Lines = int(0 to 1000)

typealias LinePromise = Promise with (Lines, StreamError)

typealias LinePromises = Array with LinePromise

function drainOf(consumes reader ChildOutputReader) returns Lines throws StreamError
	var source = reader
	var count = 0 as Lines
	while true 'lineLoop'
		match try source.readLine() 'read'
			line then count = try count + 1 otherwise panic("a thousand lines at most")
			ended then return count
		end 'read'
	end 'lineLoop'
	panic("drainOf: the loop above is only left by `return` or `throw`")
end 'drainOf'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.path(try FilePath.from("C:/Windows/System32/cmd.exe") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		var argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	var reader = try child.takeStdout() otherwise return 4
	try child.writeStdinLine("one") otherwise panic("a live child takes a line on its stdin")
	try child.writeStdinLine("two") otherwise panic("a live child takes a line on its stdin")
	child.closeStdin()
	var drains = LinePromises.create(0)
	drains.push(async drainOf(reader))
	let drain = drains.pop()
	let lines = try await drain otherwise (e) 'drainFailed'
		child.release()
		print("{e.name}\n")
		return 9
	end 'drainFailed'
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{lines}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: subprocess-stdout-reader-read-bytes-yields-the-written-bytes-in-chunks -->
`ChildOutputReader.readBytes(count)` answers exactly `count` bytes while the child has that many to give, so reads smaller than the total return the child's bytes in order, and the last short read returns what remained.
```maxon
function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("abcdefghij")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStdout() otherwise return 4
	let first = String.from(try reader.readBytes(4) otherwise return 5)
	let second = String.from(try reader.readBytes(4) otherwise return 6)
	let third = String.from(try reader.readBytes(2) otherwise return 7)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{first}|{second}|{third}\n")
	return 0
end 'main'
```
```stdout
abcd|efgh|ij
```
```exitcode
0
```

<!-- test: subprocess-stdout-reader-read-bytes-at-end-of-stream-answers-what-remained -->
At end of stream `readBytes` does not throw: a read that finds fewer bytes than asked returns the remainder, a read after the last byte returns an empty array, and a count of 0 returns an empty array.
```maxon
function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("abcdef")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStdout() otherwise return 4
	let whole = String.from(try reader.readBytes(4) otherwise return 5)
	let remainder = String.from(try reader.readBytes(4) otherwise return 6)
	let atEnd = try reader.readBytes(4) otherwise return 7
	let none = try reader.readBytes(0) otherwise return 9
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("whole={whole} remainder={remainder} atEnd={atEnd.count()} none={none.count()}\n")
	return 0
end 'main'
```
```stdout
whole=abcd remainder=ef atEnd=0 none=0
```
```exitcode
0
```

<!-- test: subprocess-stdout-reader-read-bytes-and-read-line-share-one-stream -->
`readLine` and `readBytes` read one stream in order: a header read by line, the body read by count, and the line that follows the body read by line again, with no byte lost or repeated between them.
```maxon
function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("Length: 4\nWXYZ")
		print("\nlast\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStdout() otherwise return 4
	let header = textOf(try reader.readLine() otherwise return 5)
	let body = String.from(try reader.readBytes(4) otherwise return 6)
	let rest = textOf(try reader.readLine() otherwise return 7)
	let last = textOf(try reader.readLine() otherwise return 9)
	let tail = try reader.readBytes(3) otherwise return 10
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{header}|{body}|{rest.byteLength()}|{last}|{tail.count()}\n")
	return 0
end 'main'
```
```stdout
Length: 4|WXYZ|0|last|0
```
```exitcode
0
```

<!-- test: subprocess-stdout-reader-read-bytes-after-the-child-is-released-is-refused -->
A reader kept past `release` names a child that no longer exists, so once its buffered bytes are spent `readBytes` throws `StreamError.closed` rather than reading a closed handle. The first read takes every byte the child wrote without meeting the end of the stream, so the read after the release has nothing buffered and must ask the stream.
```maxon
function readAfterRelease(mutates reader ChildOutputReader) returns String
	let bytes = try reader.readBytes(4) otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "answered {bytes.count()} bytes"
end 'readAfterRelease'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("abcdefghij")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStdout() otherwise return 4
	let first = String.from(try reader.readBytes(10) otherwise return 5)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{first} {readAfterRelease(reader)}\n")
	return 0
end 'main'
```
```stdout
abcdefghij closed
```
```exitcode
0
```

<!-- test: subprocess-take-stderr-moves-the-stderr-side-out-of-the-child -->
`takeStderr` hands the child's stderr side to a `ChildOutputReader` that reads while the child keeps its stdin and its lifetime. The side is handed out once: a second `takeStderr` throws `SubprocessError.ioFailed`, and the reader taken first goes on reading the next line.
```maxon
function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function takeRefusal(mutates child StreamingSubprocess) returns String
	_ = try child.takeStderr() otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "took a second reader"
end 'takeRefusal'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		printError("alpha\nbeta\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStderr() otherwise return 4
	let first = textOf(try reader.readLine() otherwise return 5)
	let again = takeRefusal(child)
	let second = textOf(try reader.readLine() otherwise return 10)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{first}\n{again}\n{second}\n")
	return 0
end 'main'
```
```stdout
alpha
ioFailed
beta
```
```exitcode
0
```

<!-- test: subprocess-stderr-reader-read-line-yields-each-line-then-ends-the-stream -->
A stderr reader's `readLine` answers each line the child wrote to stderr without its terminator: a blank line is an empty line, a CRLF terminator loses its CR too, and a read after the last line answers `LineOrEnd.ended` rather than an empty line.
```maxon
function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
end 'shown'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		printError("one\n\nthree\r\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStderr() otherwise return 4
	let one = shown(try reader.readLine() otherwise return 5)
	let blank = shown(try reader.readLine() otherwise return 6)
	let three = shown(try reader.readLine() otherwise return 7)
	let ended = shown(try reader.readLine() otherwise return 8)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{one}|{blank.byteLength()}|{three}|{three.byteLength()}|{ended}\n")
	return 0
end 'main'
```
```stdout
one|0|three|5|ended
```
```exitcode
0
```

<!-- test: subprocess-stderr-reader-read-line-after-the-child-is-released-is-refused -->
A stderr reader kept past `release` names a child that no longer exists, so once its buffered line is spent `readLine` throws `StreamError.closed` rather than reading a closed handle. The child writes one line, so the read after the release has nothing buffered and must ask the stream.
```maxon
function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function readAfterRelease(mutates reader ChildOutputReader) returns String
	let read = try reader.readLine() otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "answered {textOf(read)}"
end 'readAfterRelease'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		printError("alpha\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStderr() otherwise return 4
	let first = textOf(try reader.readLine() otherwise return 5)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{first} {readAfterRelease(reader)}\n")
	return 0
end 'main'
```
```stdout
alpha closed
```
```exitcode
0
```

<!-- test: subprocess-the-stdout-and-stderr-readers-are-out-independently -->
Both readers can be out at once, each reading its own stream: a second take of either stream throws `SubprocessError.ioFailed` while both readers go on reading, and neither stream's lines reach the other's reader.
```maxon
function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "<ended>"
	end 'read'
end 'textOf'

function stdoutTakeRefusal(mutates child StreamingSubprocess) returns String
	_ = try child.takeStdout() otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "took a second stdout reader"
end 'stdoutTakeRefusal'

function stderrTakeRefusal(mutates child StreamingSubprocess) returns String
	_ = try child.takeStderr() otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "took a second stderr reader"
end 'stderrTakeRefusal'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("out-1\nout-2\n")
		printError("err-1\nerr-2\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var outReader = try child.takeStdout() otherwise return 4
	var errReader = try child.takeStderr() otherwise return 5
	let out1 = textOf(try outReader.readLine() otherwise return 6)
	let err1 = textOf(try errReader.readLine() otherwise return 7)
	let bothOut = "{stdoutTakeRefusal(child)} / {stderrTakeRefusal(child)}"
	let err2 = textOf(try errReader.readLine() otherwise return 9)
	let out2 = textOf(try outReader.readLine() otherwise return 11)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{out1} {err1}\n{bothOut}\n{err2}\n{out2}\n")
	return 0
end 'main'
```
```stdout
out-1 err-1
ioFailed / ioFailed
err-2
out-2
```
```exitcode
0
```

<!-- test: subprocess-a-stderr-reader-moved-into-a-coroutine-drains-to-the-end-before-the-child-is-released -->
A coroutine drains a taken stderr reader, moved into it through a `consumes` parameter, to the end of the stream; the child is waited for and released once the drain has been awaited, on the error path and the plain path alike.
```maxon
typealias Lines = int(0 to 1000)

function drainOf(consumes reader ChildOutputReader) returns Lines throws StreamError
	var source = reader
	var count = 0 as Lines
	while true 'lineLoop'
		match try source.readLine() 'read'
			line then count = try count + 1 otherwise panic("a thousand lines at most")
			ended then return count
		end 'read'
	end 'lineLoop'
	panic("drainOf: the loop above is only left by `return` or `throw`")
end 'drainOf'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		printError("one\ntwo\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	let reader = try child.takeStderr() otherwise return 4
	let drain = async drainOf(reader)
	let lines = try await drain otherwise (e) 'drainFailed'
		child.release()
		print("{e.name}\n")
		return 9
	end 'drainFailed'
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{lines}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: subprocess-a-taken-stderr-reader-handed-to-a-coroutine-leaves-its-promise-storable -->
A taken stderr reader moved into a coroutine through a `consumes` parameter leaves the caller nothing the coroutine holds, so the promise of the coroutine that drains it may be stored and awaited later.
```maxon
typealias Lines = int(0 to 1000)

typealias LinePromise = Promise with (Lines, StreamError)

typealias LinePromises = Array with LinePromise

function drainOf(consumes reader ChildOutputReader) returns Lines throws StreamError
	var source = reader
	var count = 0 as Lines
	while true 'lineLoop'
		match try source.readLine() 'read'
			line then count = try count + 1 otherwise panic("a thousand lines at most")
			ended then return count
		end 'read'
	end 'lineLoop'
	panic("drainOf: the loop above is only left by `return` or `throw`")
end 'drainOf'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		printError("one\ntwo\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	let reader = try child.takeStderr() otherwise return 4
	var drains = LinePromises.create(0)
	drains.push(async drainOf(reader))
	let drain = drains.pop()
	let lines = try await drain otherwise (e) 'drainFailed'
		child.release()
		print("{e.name}\n")
		return 9
	end 'drainFailed'
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{lines}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-reader-moved-into-a-coroutine-comes-back-with-its-line-and-its-promise-is-storable -->
A taken reader moves into its read coroutine through a `consumes` parameter and comes back in a field of the coroutine's result with the line it read, so the promise is untied and storable, and the reader handed back reads the next line where the coroutine left off.
```maxon
typealias CarriedPromise = Promise with (Carried, StreamError)

typealias CarriedPromises = Array with CarriedPromise

type Carried
	export var reader as ChildOutputReader
	export let text as String

	static function create(consumes reader ChildOutputReader, text String) returns Carried
		return Self{reader: reader, text: text.clone()}
	end 'create'
end 'Carried'

function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
end 'shown'

function readOne(consumes reader ChildOutputReader) returns Carried throws StreamError
	var source = reader
	let heard = shown(try source.readLine())
	return Carried.create(source, text: heard)
end 'readOne'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("alpha\nbeta\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	let reader = try child.takeStdout() otherwise return 4
	var reads = CarriedPromises.create(0)
	reads.push(async readOne(reader))
	let pending = reads.pop()
	var carried = try await pending otherwise (e) 'unread'
		child.release()
		print("read threw {e.name}\n")
		return 5
	end 'unread'
	let second = shown(try carried.reader.readLine() otherwise return 6)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{carried.text} {second}\n")
	return 0
end 'main'
```
```stdout
alpha beta
```
```exitcode
0
```

<!-- test: subprocess-a-redirect-file-path-past-the-legacy-windows-limit-is-opened -->
A redirect file is opened by the parent before the child starts, and its path is held to the same rule as every other
path: a layout past the legacy Windows limit opens. The child is this case's own executable; the parent redirects its
standard output into a file at the end of a path past 260 units and reads it back through the same path.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("child ran\n")
		return 0
	end 'childMode'
	let rootName = "subprocess-long-redirect"
	let root = (try Directory.currentPath() otherwise panic("no working directory")).join(rootName)
	var deep = root.clone()
	for i in 0 upto 12 'segments'
		deep = deep.join("a-fairly-long-directory-segment-number-{i}")
	end 'segments'
	print("past the limit {deep.path.byteLength() > 260}\n")
	try Directory.createAll(deep) otherwise return 6
	let target = deep.join("out.txt")
	let exe = Executable.path(try Process.executablePath() otherwise return 3)
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(exe, deadline: childRunDeadlineMs)
	config.arguments = argv
	config.standardOutput = OutputDestination.file(target.clone())
	if let result = try config.run() 'ran'
		print("exit {codeOfExit(result.status)}\n")
	end 'ran' else (e) 'refused'
		print("refused {e.name}\n")
		return 4
	end 'refused'
	let text = try File.readText(target) otherwise return 5
	print("redirected {text}")
	print("unremoved {Directory.removeTree(root).count()}\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
0
```
```stdout
past the limit true
exit 0
redirected child ran
unremoved 0
```

<!-- test: subprocess-an-exit-poll-says-whether-the-child-is-known-gone -->
`ExitPoll.childIsKnownGone()` is `true` only for a child whose exit this process observed: a child still
running is not known to be gone, and neither would be one whose exit status went to another process.
```maxon
function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		let argv = StringArray from ["/c", "set /p line="]
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		let argv = StringArray from ["-c", "read line"]
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	print("while it reads: gone {child.pollExit().childIsKnownGone()}\n")
	child.closeStdin()
	_ = try child.wait() otherwise return 4
	print("after it exits: gone {child.pollExit().childIsKnownGone()}\n")
	child.release()
	return 0
end 'main'
```
```stdout
while it reads: gone false
after it exits: gone true
```
```exitcode
0
```

<!-- test: subprocess-a-write-after-the-stdin-pipe-is-closed-is-refused -->
A child's stdin is closed by `closeStdin()`, and a later write is refused as `ioFailed` rather than reaching
whatever descriptor the closed end used to be.
```maxon
function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		let argv = StringArray from ["/c", "exit 0"]
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		let argv = StringArray from ["-c", "exit 0"]
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	try child.writeStdinLine("late") otherwise (e) 'refused'
		print("refused {e.name}\n")
	end 'refused'
	_ = try child.wait() otherwise return 4
	child.release()
	return 0
end 'main'
```
```stdout
refused ioFailed
```
```exitcode
0
```

<!-- test: subprocess-a-megabyte-fed-to-a-child-that-exits-unread-ends-in-the-childs-own-exit -->
A collected run feeds a payload larger than a pipe holds to a child that exits at once without reading a byte. On
a POSIX host a write to a pipe whose read end is closed raises SIGPIPE, whose default action ends the writer, so
the parent must not die of it: the feed ends, the child's own exit status is the answer, and the program goes on.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let payloadBlocks = 16

let deadlineMs = 20000

function block() returns String
	var text = ""
	for _ in 0 upto 65536 'byte'
		text = "{text}a"
	end 'byte'
	return text
end 'block'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		let argv = StringArray from ["/c", "exit 7"]
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		let argv = StringArray from ["-c", "exit 7"]
	#endif
	let chunk = block()
	var payload = ""
	for _ in 0 upto payloadBlocks 'fill'
		payload = "{payload}{chunk}"
	end 'fill'
	var config = Configuration.create(exe, deadline: childRunDeadlineMs)
	config.arguments = argv
	config.standardInput = InputSource.bytes(payload)
	config.deadline = deadlineMs
	if let result = try config.run() 'ran'
		print("child exit {codeOfExit(result.status)}\n")
	end 'ran' else (e) 'refused'
		print("refused {e.displayReason()}\n")
	end 'refused'
	print("parent continues\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
child exit 7
parent continues
```
```exitcode
0
```

<!-- test: subprocess-a-megabyte-fed-to-a-child-that-closes-its-stdin-after-a-pause-ends-in-the-childs-own-exit -->
<!-- unsupported-targets: x64-windows -->
The first part of the payload fills the pipe and the push waits for room; the child then closes its standard input
without having read it. The wait ends with the pipe broken, the push stops, and the run reports the child's exit
status instead of ending the parent with SIGPIPE.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let payloadBlocks = 16

let deadlineMs = 20000

function block() returns String
	var text = ""
	for _ in 0 upto 65536 'byte'
		text = "{text}a"
	end 'byte'
	return text
end 'block'

function main() returns ExitCode
	let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
	let argv = StringArray from ["-c", "exec 0<&-; sleep 0.3; exit 3"]
	let chunk = block()
	var payload = ""
	for _ in 0 upto payloadBlocks 'fill'
		payload = "{payload}{chunk}"
	end 'fill'
	var config = Configuration.create(exe, deadline: childRunDeadlineMs)
	config.arguments = argv
	config.standardInput = InputSource.bytes(payload)
	config.deadline = deadlineMs
	if let result = try config.run() 'ran'
		print("child exit {codeOfExit(result.status)}\n")
	end 'ran' else (e) 'refused'
		print("refused {e.displayReason()}\n")
	end 'refused'
	print("parent continues\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
child exit 3
parent continues
```
```exitcode
0
```

<!-- test: subprocess-a-short-payload-fed-to-a-child-that-exits-unread-ends-in-the-childs-own-exit -->
A payload that fits in the pipe may be accepted or refused depending on whether the child has already gone, and
the run answers the same either way: the child's exit status.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		let argv = StringArray from ["/c", "exit 5"]
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		let argv = StringArray from ["-c", "exit 5"]
	#endif
	var config = Configuration.create(exe, deadline: childRunDeadlineMs)
	config.arguments = argv
	config.standardInput = InputSource.bytes("hello\n")
	if let result = try config.run() 'ran'
		print("child exit {codeOfExit(result.status)}\n")
	end 'ran' else (e) 'refused'
		print("refused {e.displayReason()}\n")
	end 'refused'
	print("parent continues\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
child exit 5
parent continues
```
```exitcode
0
```

<!-- test: subprocess-a-run-keeps-the-output-of-a-child-that-exits-without-reading-its-fed-payload -->
<!-- unsupported-targets: x64-windows -->
The output a child wrote before it exited without reading its input is collected whole when the feed of a payload
larger than a pipe is cut short.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let payloadBlocks = 16

let deadlineMs = 20000

function block() returns String
	var text = ""
	for _ in 0 upto 65536 'byte'
		text = "{text}a"
	end 'byte'
	return text
end 'block'

function main() returns ExitCode
	let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
	let argv = StringArray from ["-c", "echo bye; exit 4"]
	let chunk = block()
	var payload = ""
	for _ in 0 upto payloadBlocks 'fill'
		payload = "{payload}{chunk}"
	end 'fill'
	var config = Configuration.create(exe, deadline: childRunDeadlineMs)
	config.arguments = argv
	config.standardInput = InputSource.bytes(payload)
	config.deadline = deadlineMs
	if let result = try config.run() 'ran'
		print("child exit {codeOfExit(result.status)} stdout {result.stdout}")
	end 'ran' else (e) 'refused'
		print("refused {e.displayReason()}\n")
	end 'refused'
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
child exit 4 stdout bye
```
```exitcode
0
```

<!-- test: subprocess-streaming-a-write-to-a-child-that-has-exited-is-refused-as-ioFailed -->
A write to the stdin of a child that has exited, whose pipe has no reader left, is refused as `ioFailed`. The
parent is not ended by SIGPIPE, and the child's exit status is still there to be read.
```maxon
function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		let argv = StringArray from ["/c", "exit 7"]
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		let argv = StringArray from ["-c", "exit 7"]
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	let status = try child.wait() otherwise return 4
	try child.writeStdin("late\n") otherwise (e) 'refused'
		print("refused {e.name}\n")
	end 'refused'
	print("child exit {codeOfExit(status)}\n")
	child.release()
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
refused ioFailed
child exit 7
```
```exitcode
0
```

<!-- test: subprocess-streaming-a-megabyte-written-to-a-child-that-has-exited-is-refused-as-ioFailed -->
The same refusal for a write of more than a pipe holds: the first chunk meets the broken pipe, the write stops there,
and the parent is not ended.
```maxon
let payloadBlocks = 16

function block() returns String
	var text = ""
	for _ in 0 upto 65536 'byte'
		text = "{text}a"
	end 'byte'
	return text
end 'block'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		let argv = StringArray from ["/c", "exit 7"]
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		let argv = StringArray from ["-c", "exit 7"]
	#endif
	let chunk = block()
	var payload = ""
	for _ in 0 upto payloadBlocks 'fill'
		payload = "{payload}{chunk}"
	end 'fill'
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	let status = try child.wait() otherwise return 4
	try child.writeStdin(payload) otherwise (e) 'refused'
		print("refused {e.name}\n")
	end 'refused'
	print("child exit {codeOfExit(status)}\n")
	child.release()
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
refused ioFailed
child exit 7
```
```exitcode
0
```

<!-- test: subprocess-streaming-every-write-to-a-child-that-has-exited-is-refused -->
A broken pipe is not used up by the write that finds it: a second line written to the same child is refused the same
way, and neither write ends the parent.
```maxon
function refusalOf(child StreamingSubprocess, line String) returns String
	try child.writeStdinLine(line) otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "accepted"
end 'refusalOf'

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		let argv = StringArray from ["/c", "exit 7"]
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		let argv = StringArray from ["-c", "exit 7"]
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	let status = try child.wait() otherwise return 4
	let first = refusalOf(child, line: "one")
	let second = refusalOf(child, line: "two")
	print("first {first} second {second} child exit {codeOfExit(status)}\n")
	child.release()
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
first ioFailed second ioFailed child exit 7
```
```exitcode
0
```

<!-- test: subprocess-streaming-a-write-to-a-child-that-closed-its-stdin-and-went-on-running-is-refused -->
<!-- unsupported-targets: x64-windows -->
A child may close its standard input and keep running. Once it has said so, the pipe has no reader and a write is
refused as `ioFailed`; the child is still alive and ends on its own.
```maxon
function main() returns ExitCode
	let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
	let argv = StringArray from ["-c", "exec 0<&-; echo closed; sleep 0.3; exit 6"]
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	var out = try child.takeStdout() otherwise return 4
	let read = try out.readLine() otherwise return 5
	let announced = match read 'announced'
		line(text) gives text.clone()
		ended gives "ended"
	end 'announced'
	try child.writeStdin("late\n") otherwise (e) 'refused'
		print("{announced} refused {e.name}\n")
	end 'refused'
	let status = try child.wait() otherwise return 6
	print("child exit {codeOfExit(status)}\n")
	child.release()
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
closed refused ioFailed
child exit 6
```
```exitcode
0
```

<!-- test: subprocess-streaming-a-stdin-feed-to-a-child-that-has-exited-settles -->
<!-- tier: stdlib/system/subprocess -->
A `StdinFeed` queues its line once its anchor has been seen and pushes it into the child's stdin pipe. The child has
exited, so the pipe has no reader: the push meets the broken pipe, the feed is spent, and the program goes on.
```maxon
function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		let argv = StringArray from ["/c", "exit 7"]
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		let argv = StringArray from ["-c", "exit 7"]
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	var pump = try ChildPump.of(child) otherwise return 4
	var feed = StdinFeed.afterLine("anchor", line: "late")
	let status = try child.wait() otherwise return 5
	feed.offer(PumpEvent.said(StdioStream.stdout, text: "anchor"), child: child, pump: pump)
	pump.stop()
	child.release()
	print("feed settled, child exit {codeOfExit(status)}\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
feed settled, child exit 7
```
```exitcode
0
```

<!-- test: subprocess-streaming-a-megabyte-stdin-feed-to-a-child-that-has-exited-settles -->
<!-- tier: stdlib/system/subprocess -->
The same feed with a line larger than a pipe holds: the first push meets the broken pipe and the feed is spent.
```maxon
function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		let argv = StringArray from ["/c", "exit 7"]
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		let argv = StringArray from ["-c", "exit 7"]
	#endif
	var builder = ""
	var filled = 0 as Count
	while filled < 1048576 'fill'
		builder = "{builder}x"
		filled = filled + 1
	end 'fill'
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	var pump = try ChildPump.of(child) otherwise return 4
	var feed = StdinFeed.afterLine("anchor", line: builder)
	let status = try child.wait() otherwise return 5
	feed.offer(PumpEvent.said(StdioStream.stdout, text: "anchor"), child: child, pump: pump)
	pump.stop()
	child.release()
	print("feed settled, child exit {codeOfExit(status)}\n")
	return 0
end 'main'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
feed settled, child exit 7
```
```exitcode
0
```

<!-- test: subprocess-a-fed-child-run-that-exits-before-reading-ends-with-the-output-it-wrote -->
`runChildFedAfterLine` queues its feed when the anchor line arrives. The child here prints the anchor and exits at
once without reading, so the feed meets a pipe with no reader (or fills the pipe and finds it broken) and the run
ends with the output the child wrote.
```maxon
function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("ready\n")
		return 7
	end 'childMode'
	var argv = StringArray.create(0)
	argv.push("exits")
	var builder = ""
	var filled = 0 as Count
	while filled < 1048576 'fill'
		builder = "{builder}x"
		filled = filled + 1
	end 'fill'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	let outcome = try runChildFedAfterLine(exe, argv: argv, workingDirectory: WorkingDirectory.inherit, environment: Environment.inherit, deadlineMs: 20000, anchor: "ready", feed: builder) otherwise return 3
	match outcome 'outcome'
		ran(report) then print(report.stdout)
		outputHeld(streams, _) then print("output held: {streams.heldReason()}\n")
	end 'outcome'
	print("parent continues\n")
	return 0
end 'main'
```
```stdout
ready
parent continues
```
```exitcode
0
```

<!-- test: subprocess-a-program-whose-stdout-is-a-closed-pipe-still-ends-of-sigpipe -->
<!-- unsupported-targets: x64-windows -->
A write to standard output or standard error whose pipe has no reader still ends the program the way SIGPIPE
does, whatever the runtime does with SIGPIPE on any other descriptor. The child here is this case's own executable
writing standard output until `head` has read its first line and gone; the shell reports how the child ended:
128 + 13, SIGPIPE.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() > 1 'childMode'
		for _ in 0 upto 100000 'write'
			print("x\n")
		end 'write'
		printError("survived\n")
		return 0
	end 'childMode'
	let me = try Process.executablePath() otherwise return 2
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push("( \"$0\" child; echo \"child=$?\" >&2 ) | head -n 1 >/dev/null")
	argv.push(me.path)
	let result = try MxSubprocess.run(Executable.path(try FilePath.from("/bin/sh") otherwise return 3), arguments: argv, deadline: childRunDeadlineMs) otherwise return 4
	print(result.stderr)
	return 0
end 'main'
```
```stdout
child=141
```
```exitcode
0
```

<!-- test: subprocess-a-program-whose-stderr-is-a-closed-pipe-still-ends-of-sigpipe -->
<!-- unsupported-targets: x64-windows -->
The same for standard error: the child's standard error is a pipe whose reader has gone, and its next write ends it
with SIGPIPE.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() > 1 'childMode'
		for _ in 0 upto 100000 'write'
			printError("x\n")
		end 'write'
		print("survived\n")
		return 0
	end 'childMode'
	let me = try Process.executablePath() otherwise return 2
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push("\{ ( \"$0\" child 2>&1 >/dev/null; echo \"child=$?\" >&3 ) | head -n 1 >/dev/null; \} 3>&2")
	argv.push(me.path)
	let result = try MxSubprocess.run(Executable.path(try FilePath.from("/bin/sh") otherwise return 3), arguments: argv, deadline: childRunDeadlineMs) otherwise return 4
	print(result.stderr)
	return 0
end 'main'
```
```stdout
child=141
```
```exitcode
0
```

<!-- test: subprocess-a-child-the-program-starts-keeps-the-default-sigpipe-action -->
<!-- unsupported-targets: x64-windows -->
A program whose own SIGPIPE is handled leaves the children it starts with the default action: a signal that is
ignored when a process starts stays ignored for everything that process starts, so a runtime that ignored SIGPIPE
would hand every child a SIGPIPE it cannot die of. The child here is a shell that sends itself SIGPIPE; a shell
that was handed the default is ended by it and its parent shell reports 128 + 13, while one that was handed an
ignored SIGPIPE survives and says so.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push("sh -c 'kill -PIPE $$; echo survived'; echo status=$?")
	let result = try MxSubprocess.run(Executable.path(try FilePath.from("/bin/sh") otherwise return 2), arguments: argv, deadline: childRunDeadlineMs) otherwise return 3
	print(result.stdout)
	return 0
end 'main'
```
```stdout
status=141
```
```exitcode
0
```

<!-- test: subprocess-a-streaming-child-reads-no-input-and-writes-its-errors-onto-its-output -->
A streaming child spawned with `standardInput: StreamingInput.none` reads end of input at once, and one with
`standardError: StreamingErrorOutput.ontoOutput` writes its stderr into its stdout's pipe, so its lines arrive on
stdout in the order written. Its stderr has no pipe: `takeStderr` throws `ioFailed` naming where it goes, a write
to its input throws `ioFailed`, and `ChildPump` reads stdout alone.
```maxon
function stderrTake(mutates child StreamingSubprocess) returns String
	_ = try child.takeStderr() otherwise (e) 'refused'
		return e.displayReason()
	end 'refused'
	return "taken"
end 'stderrTake'

function stdinWrite(child StreamingSubprocess) returns String
	try child.writeStdin("unread\n") otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "written"
end 'stdinWrite'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		var stdin = Console.stdin()
		let read = try stdin.readBytes(4096) otherwise return 5
		print("input {read.count()}\n")
		printError("error one\n")
		print("output two\n")
		printError("error three\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("child")
	var child = try StreamingSubprocess.spawnTraceable(exe, arguments: argv, workingDirectory: WorkingDirectory.inherit, environment: Environment.inherit, traced: false, standardInput: StreamingInput.none, standardError: StreamingErrorOutput.ontoOutput) otherwise return 3
	print("takeStderr: {stderrTake(child)}\n")
	print("writeStdin: {stdinWrite(child)}\n")
	var pump = try ChildPump.of(child) otherwise return 4
	var heard = ""
	var pumping = true
	while pumping 'pumping'
		let event = pump.next(1000)
		match event 'event'
			said(stream, text) then heard = "{heard}[{streamName(stream)} {text}]"
			closed or
			silent then continue
			broke(_, reason) then panic("a stream of the child broke: {reason}")
			held then panic("a process other than the child held its output")
			exhausted then pumping = false
		end 'event'
	end 'pumping'
	pump.stop()
	_ = try child.wait() otherwise panic("the child ends once its input is at its end")
	child.release()
	print("{heard}\n")
	return 0
end 'main'

function streamName(stream StdioStream) returns String
	return match stream 'stream'
		stdout gives "out"
		stderr gives "err"
	end 'stream'
end 'streamName'
```
```stdout
takeStderr: I/O failed: the child's stderr goes onto its stdout
writeStdin: ioFailed
[out input 0][out error one][out output two][out error three]
```
```exitcode
0
```
