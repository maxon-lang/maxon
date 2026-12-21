---
feature: spawn-read-line
status: experimental
keywords: [StreamingSubprocess, readLine, async, await, green-threads, scheduler, iocp, overlapped, pipe, subprocess, stdio, yield, concurrency]
category: concurrency
---

# A child's output line — the parked read

## Documentation

`readLine()` of the reader that `takeStdout()` hands out reads one line of a `StreamingSubprocess` child's standard output
from a pipe. The read **parks** the calling green thread until a line, or the end of the stream, is in: the machine is free
to run other green threads in the meantime, and the scheduler's own **poller** readies the reader when the pipe has
something. The line comes back without its terminator: `echo hello` writes `hello` and a line break, and the line is `hello`
on every lane.

```text
var child = try StreamingSubprocess.spawn(Executable.name("cmd"), arguments: argv)
var out = try child.takeStdout()
let read = try out.readLine()
```

A read does not wait for the child to exit: it returns when the line arrives, and the program that is done with a child that
runs on ends its tree (`endTree()`) and releases it. A reader moved into a coroutine reads there, so the poller readies a
member that is not its strand's owner, and a coroutine cancelled while its read is parked has the read answer a failure,
which unwinds its frame.

Mechanically, on x64-windows an overlapped named pipe joins the scheduler's one poller, which there is a completion port;
the read gets a poll source of its own, because a completion key is fixed per handle and two reads may be in flight on one
pipe, and the green thread parks on it as a socket reader parks on a descriptor. On x64-linux, arm64-macos and arm64-linux
the pipe's read end is non-blocking, a read that cannot be served answers `EAGAIN`, and the green thread parks on the
descriptor's poll record and re-issues the read when it is readable.

**Targets — the green-thread substrate gate; see `async-scheduler.md`'s *Targets* section for the one statement of it.**
Reading a line from a child parks the calling green thread, which wasm32-wasi does not lower.

Each case runs the shell of its lane, `cmd` on Windows and `sh` elsewhere, so one program serves every lane: a case spawns it
through an `#if os(Windows)` and the line it reads is the same five bytes. `a-parked-line-read-yields-to-a-sleeper` and
`drop-in-flight` hold the child's input open, so that the read is certainly outstanding while another green thread runs.

## Tests

<!-- test: spawn-read-line.top-level -->
`main` reads one line of a child's stdout. The read parks `main` until the poller readies it, then `main` resumes with the
line, which the reader hands over without its terminator: `echo hello` writes `hello` and a line break, and the line is
five bytes on every lane.
```maxon
function shellArguments(script String) returns StringArray
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
	#else
		argv.push("-c")
	#endif
	argv.push(script.clone())
	return argv
end 'shellArguments'

function shell() returns Executable
	#if os(Windows)
		return Executable.name("cmd")
	#else
		return Executable.name("sh")
	#endif
end 'shell'

function main() returns ExitCode
	var child = try StreamingSubprocess.spawn(shell(), arguments: shellArguments("echo hello")) otherwise return 3
	var out = try child.takeStdout() otherwise return 4
	let read = try out.readLine() otherwise return 5
	let n = match read 'read'
		line(text) gives text.byteLength()
		ended gives 0
	end 'read'
	_ = try child.wait() otherwise return 6
	child.release()
	return try n as ExitCode otherwise panic("a line of a few bytes fits an exit code")
end 'main'
```
```exitcode
5
```

<!-- test: spawn-read-line.a-child-that-keeps-running-after-its-line-does-not-hold-the-read -->
The child writes its line and then runs for a minute. The read returns as soon as the line is in, so the call takes a
fraction of the minute, and the program ends the child's tree itself before it returns, so the harness finds nothing of
the case left running. Thirty seconds is the bound: half the child's life, so a read that waits for the child to exit
overshoots it.
```maxon
function main() returns ExitCode
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
		argv.push("echo hello& ping -n 60 127.0.0.1 >nul")
		let shell = Executable.name("cmd")
	#else
		argv.push("-c")
		argv.push("echo hello; sleep 60")
		let shell = Executable.name("sh")
	#endif
	let started = Clock.nowMs()
	var child = try StreamingSubprocess.spawn(shell, arguments: argv) otherwise return 3
	var out = try child.takeStdout() otherwise return 4
	let read = try out.readLine() otherwise return 5
	let n = match read 'read'
		line(text) gives text.byteLength()
		ended gives 0
	end 'read'
	let elapsed = Clock.elapsedMs(started)
	_ = child.endTree()
	child.release()
	if elapsed >= 30000 'waitedForTheChild'
		return 1
	end 'waitedForTheChild'
	return try n as ExitCode otherwise panic("a line of a few bytes fits an exit code")
end 'main'
```
```exitcode
5
```

<!-- test: spawn-read-line.spawned-reader -->
The read runs inside an `async` coroutine rather than in `main`, so the poller readies a member that is not its strand's
owner and the line travels back through the promise. `main` awaits it and returns the line's length, five bytes on every lane.
```maxon
typealias Integer = int(i64.min to i64.max)

function shellArguments(script String) returns StringArray
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
	#else
		argv.push("-c")
	#endif
	argv.push(script.clone())
	return argv
end 'shellArguments'

function shell() returns Executable
	#if os(Windows)
		return Executable.name("cmd")
	#else
		return Executable.name("sh")
	#endif
end 'shell'

function reader() returns Integer
	var child = try StreamingSubprocess.spawn(shell(), arguments: shellArguments("echo hello")) otherwise panic("the shell starts")
	var out = try child.takeStdout() otherwise panic("a piped child has a stdout")
	let read = try out.readLine() otherwise panic("the pipe of a live child reads")
	let n = match read 'read'
		line(text) gives text.byteLength()
		ended gives 0
	end 'read'
	_ = try child.wait() otherwise panic("the child ends")
	child.release()
	return n
end 'reader'

function main() returns ExitCode
	let r = async reader()
	let n = await r
	return try n as ExitCode otherwise panic("a line of a few bytes fits an exit code")
end 'main'
```
```exitcode
5
```

<!-- test: spawn-read-line.a-parked-line-read-yields-to-a-sleeper -->
<!-- procs: 1 -->
⭐ **A READ THAT HAS NOTHING TO READ YET GIVES THE MACHINE UP.** The child echoes what its standard input receives, and
its input is empty. A coroutine reads one line of the child's output and parks, with nothing written; `main` sleeps 50 ms
at ONE processor, writes the line the child is waiting for, and awaits the coroutine. A read that held the only machine
inside the kernel would never let `main`'s timer fire, the child would never see its line, and the runner would report the
case TIMED OUT. No elapsed time is compared with a threshold, so a slow host cannot reorder the two. The exit code is the
line's length.
```maxon
typealias Integer = int(i64.min to i64.max)

function echoer() returns Executable
	#if os(Windows)
		return Executable.name("cmd")
	#else
		return Executable.name("cat")
	#endif
end 'echoer'

function echoerArguments() returns StringArray
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#endif
	return argv
end 'echoerArguments'

function firstLine(consumes out ChildOutputReader) returns Integer
	var reader = out
	let read = try reader.readLine() otherwise panic("the pipe of a live child reads")
	return match read 'read'
		line(text) gives text.byteLength()
		ended gives 0
	end 'read'
end 'firstLine'

function main() returns ExitCode
	var child = try StreamingSubprocess.spawn(echoer(), arguments: echoerArguments()) otherwise return 3
	let out = try child.takeStdout() otherwise return 4
	let parked = async firstLine(out)
	sleep(50)
	try child.writeStdinLine("hello") otherwise panic("a live child takes a line on its stdin")
	child.closeStdin()
	let n = await parked
	_ = try child.wait() otherwise return 6
	child.release()
	return try n as ExitCode otherwise panic("a line of a few bytes fits an exit code")
end 'main'
```
```exitcode
5
```

<!-- test: spawn-read-line.drop-in-flight -->
An `async` reader is cancelled while its read is in flight: the read is parked on a child that has written nothing, and the
cancellation unwinds the coroutine's frame, which holds the reader, without leaving a read for the operating system to
complete into freed memory. Five in-flight cancels, each followed by the end of the child, then one clean read: a
recurrence of the defect crashes the program instead of returning 5.
```maxon
typealias Integer = int(i64.min to i64.max)

function echoer() returns Executable
	#if os(Windows)
		return Executable.name("cmd")
	#else
		return Executable.name("cat")
	#endif
end 'echoer'

function echoerArguments() returns StringArray
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
		argv.push("findstr")
		argv.push("x*")
	#endif
	return argv
end 'echoerArguments'

function firstLine(consumes out ChildOutputReader) returns Integer
	var reader = out
	let read = try reader.readLine() otherwise return 0
	return match read 'read'
		line(text) gives text.byteLength()
		ended gives 0
	end 'read'
end 'firstLine'

function cancelInFlight() returns Integer
	var child = try StreamingSubprocess.spawn(echoer(), arguments: echoerArguments()) otherwise panic("the child starts")
	let out = try child.takeStdout() otherwise panic("a piped child has a stdout")
	let p = async firstLine(out)
	sleep(1)
	p.cancel()
	child.closeStdin()
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	return 0
end 'cancelInFlight'

function main() returns ExitCode
	var i = 0 as Integer
	while i < 5 'loop'
		_ = cancelInFlight()
		i = i + 1
	end 'loop'
	var child = try StreamingSubprocess.spawn(echoer(), arguments: echoerArguments()) otherwise return 3
	var out = try child.takeStdout() otherwise return 4
	try child.writeStdinLine("hello") otherwise return 5
	child.closeStdin()
	let n = firstLine(out)
	_ = try child.wait() otherwise return 6
	child.release()
	return try n as ExitCode otherwise panic("a line of a few bytes fits an exit code")
end 'main'
```
```exitcode
5
```
