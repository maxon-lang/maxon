---
feature: streaming-subprocess
status: experimental
keywords: [subprocess, streaming, stdio, pipe, readLine, writeStdinLine, handle-table, async, await, yield, iocp, overlapped, green-threads, concurrency]
category: concurrency
---

# Streaming subprocess — the long-lived child with caller-driven stdio

## Documentation

A `StreamingSubprocess` is a long-lived child whose stdin, stdout and stderr the caller drives by hand, one line at a time.
`StreamingSubprocess.spawn(executable, arguments:)` creates three pipes, one outbound for stdin that the parent writes and two
inbound that the parent reads, and hands back the child. Its handle into the runtime packs a table slot with the slot's
GENERATION (the slot index in the low part, the generation above it), so the handle names a CHILD, not a slot: once released it
answers as a released handle for all time, and the slot's next occupant is unreachable through it
(`a-released-handle-never-reaches-the-slots-next-child`).

⚠ **WHICH LANES RUN THESE, AND HOW EACH PARKS A READER, IS THE *Targets* SECTION BELOW.** The mechanism differs — Windows hands
the two inbound pipes to the scheduler's poller and parks the reader on the READ itself; the POSIX lanes make the read end
non-blocking and park it on the DESCRIPTOR — and that difference is a measured property with cases pinning it, not an aside.

- `takeStdout()` and `takeStderr()` hand out the readers of the child's output. `readLine()` of one reads a line WITHOUT its
  terminator, and answers `ended` once the stream has ended, where a blank line is `line("")`. ⛔ **IT YIELDS ON EVERY LANE AND
  ONLY THE MECHANISM DIFFERS**: on Windows the read is in flight and the green thread parks on its own poll source; on the POSIX
  lanes the read end is non-blocking and the green thread parks on its poll descriptor. Both are resumed by the poller. Other
  green threads make progress either way. The end of the stream is latched.
- `writeStdinLine(line)` writes the line and a line break to the child's stdin, synchronously, and throws when the pipe is
  broken.
- `closeStdin()` closes the parent's write end of stdin, so the child sees the end of its input.
- `wait()` blocks until the child exits and returns how it ended, a `TerminationStatus`.
- `release()` closes every operating-system handle the child owns and marks the table slot free for reuse. The slot's reusable
  line buffers persist across spawn and release cycles, so a spawn, read and release loop is memory-bounded rather than leaking
  a fresh buffer per iteration.

**Releasing a child out from under a parked reader is SAFE.** Each table slot carries a GENERATION that a spawn bumps when it
claims the slot. Every entry that takes the handle checks "in range, live, AND the same generation" before touching the slot,
which is what makes a reader kept past its child's `release()` answer as the reader of a released child rather than reaching
whatever child now owns the slot. The one window that check cannot cover is a park: a reader passes the entry check, parks,
and the slot may be released and reused while it parks. So a reader also captures the generation at park time and re-reads it
on resume: if a `release()` freed the slot and a later spawn reused that index while the reader was parked, the generations
differ, so the stale reader answers for its own child and writes NO slot state back, leaving the new child's stream untouched.
Without it the resumed reader would stamp its end into whatever child now owns the slot, silently making the NEW child read as
ended — memory-safe, but a cross-child wrong answer.

The read line-buffers per child: each stdout and stderr stream carries a growable byte buffer that a read appends into; the
reader scans for the line break, returns everything before the first one, and keeps the tail buffered for the next call.

**Targets — the green-thread substrate gate; see `async-scheduler.md`'s *Targets* section for the one statement of it.** The
streaming reader parks its green thread, which wasm32-wasi does not lower.

### ⭐ The read is where the two lanes genuinely part

Each case runs the shell of its lane, `cmd` on Windows and `sh` elsewhere, through an `#if os(Windows)`, so one program serves
every lane that runs them.

⚠ **A READ PARKS ON THE POSIX LANES TOO, ON A POLL DESCRIPTOR RATHER THAN AN OVERLAPPED READ.** The pipe's read end is
non-blocking and carries a poll source, so `readLine` gives its machine up until the poller reports the descriptor ready.
`a-parked-line-read-needs-no-rescue` measures exactly that: across one `readLine` whose child delays, no processor is retaken,
so the machine was released deliberately rather than rescued out of a blocking call, and
`a-parked-line-read-is-on-the-poller` that the read is counted as a park on the poller.

## Tests

<!-- test: streaming-subprocess.a-parked-line-read-needs-no-rescue -->
<!-- procs: 1 -->
⭐ **THE READ PARKS, AND THE SYSTEM MONITOR NEVER HAS TO TAKE THE PROCESSOR BACK FOR IT.** Each attempt spawns the child first
and reads second, so `before` … `after` holds `readLine` alone and the retake that the spawn itself causes falls outside it. The
child delays before its line (a second on POSIX, about two on Windows, where the overlapped `ReadFile` answers `ERROR_IO_PENDING`
at once and the thread parks on the completion port), so the read is certainly outstanding when the scheduler runs out of other
work. `rescued=false` then says the reader went onto its poll source and gave the machine up deliberately, rather than sitting
inside a kernel call for `__sysmon` to rescue. The line's length is the exit code, so a read that returned nothing cannot pass.

⚠ **THE START OF A READ IS A BRACKETED CALL ON PURPOSE, SO ONE ATTEMPT OWNS ITS DISTURBANCE.** A pipe's read is started inside
the blocking bracket, as a socket's transfers are and as Go brackets `syscall.Read`, so that a program that reads a ready pipe
again and again without parking can be retaken out of it; and `Scheduler.counters().syscalls` counts the brackets of every
thread, so the ones other threads enter while the read is parked say nothing of the read. A bracketed call, however short, is
one `__sysmon` takes the only processor out of when the host holds the process off its core for two of its laps, which a loaded
host makes rare rather than impossible. So an attempt that the monitor disturbed is discarded and made again, up to
`attemptCap` times, as `netpoll-socket`'s `n-concurrent-reads-do-not-serialise` does, and only an attempt with EXACTLY ZERO
retakes prints. A read that sat in the kernel for the child's delay is retaken on every attempt, so that defect fails each one
and exhausting the cap prints the `rescued=true` it would. A host stalled for longer than the delay finds the line already there
and completes the read at once, which retakes nothing either, so the delay can only weaken the case.
```maxon
typealias Tally = int(0 to 9)

let attemptCap = 3 as Tally

// lineAfterADelay reads the line of a child that writes it after a delay, and gives the line's length and whether the monitor
// retook the processor while the read was outstanding.
function lineAfterADelay() returns (ExitCode, bool)
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
		argv.push("ping -n 3 127.0.0.1 >nul & echo hi")
		let shell = Executable.name("cmd")
	#else
		argv.push("-c")
		argv.push("sleep 1; echo hi")
		let shell = Executable.name("sh")
	#endif
	var child = try StreamingSubprocess.spawn(shell, arguments: argv) otherwise panic("the shell starts")
	var out = try child.takeStdout() otherwise panic("a piped child has a stdout")
	let before = Scheduler.counters()
	let read = try out.readLine() otherwise panic("the child's line is read")
	let after = Scheduler.counters()
	let rescued = after.retakes > before.retakes
	let n = match read 'read'
		line(text) gives text.byteLength()
		ended gives 0
	end 'read'
	_ = try child.wait() otherwise panic("the child ends after its line")
	child.release()
	return (try n as ExitCode otherwise panic("a line of a few bytes fits an exit code"), rescued)
end 'lineAfterADelay'

function main() returns ExitCode
	var tries = 0 as Tally
	while tries < attemptCap 'attempts'
		tries = tries + 1
		let outcome = lineAfterADelay()
		if outcome.1 then continue
		print("rescued=false\n")
		return outcome.0
	end 'attempts'
	print("rescued=true\n")
	return 0
end 'main'
```
```stdout
rescued=false
```
```exitcode
2
```

<!-- test: streaming-subprocess.eof-latched -->
After the single line, the next read answers the end of the stream and a read after that answers it again: the end is latched, and
a read on a closed pipe is not issued a second time. The child writes `hello` and a line break; the reads are the line, then
`ended`, then `ended`.
```maxon
function describe(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives "line {text.byteLength()}"
		ended gives "ended"
	end 'read'
end 'describe'

function main() returns ExitCode
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
		argv.push("echo hello")
		let shell = Executable.name("cmd")
	#else
		argv.push("-c")
		argv.push("echo hello")
		let shell = Executable.name("sh")
	#endif
	var child = try StreamingSubprocess.spawn(shell, arguments: argv) otherwise return 3
	var out = try child.takeStdout() otherwise return 4
	let first = describe(try out.readLine() otherwise return 5)
	let second = describe(try out.readLine() otherwise return 5)
	let third = describe(try out.readLine() otherwise return 5)
	_ = try child.wait() otherwise return 6
	child.release()
	print("{first}, {second}, {third}\n")
	return 0
end 'main'
```
```stdout
line 5, ended, ended
```
```exitcode
0
```

<!-- test: streaming-subprocess.drop-reader-then-reread -->
A read in flight is cancelled and the same stream is then read again, and still works. The child writes nothing until the
parent sends it a line, so a coroutine that reads its output parks with no data however slow the host is. The coroutine is
lent the reader; `main` sleeps 200 ms to give it its turn (a sleep that is too short only weakens the case: the child cannot
write before the parent sends its line) and cancels it. The cancelled read does not close the pipe, so once the parent has sent
its line the follow-up read on the same reader gets `hi`. A cancel that closed the pipe would make the follow-up read answer
the end of the stream for ever.
```maxon
function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives "line {text}"
		ended gives "ended"
	end 'read'
end 'shown'

function readOne(mutates reader ChildOutputReader) returns Integer
	let read = try reader.readLine() otherwise return 0
	return match read 'read'
		line(text) gives text.byteLength()
		ended gives 0
	end 'read'
end 'readOne'

function main() returns ExitCode
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
		argv.push("set /p released=& echo hi")
		let shell = Executable.name("cmd")
	#else
		argv.push("-c")
		argv.push("read released; echo hi")
		let shell = Executable.name("sh")
	#endif
	var child = try StreamingSubprocess.spawn(shell, arguments: argv) otherwise return 3
	var out = try child.takeStdout() otherwise return 4
	let reading = async readOne(out)
	sleep(200)
	reading.cancel()
	try child.writeStdinLine("go") otherwise panic("a live child takes a line on its stdin")
	let again = shown(try out.readLine() otherwise panic("the pipe survived the cancelled read"))
	_ = try child.wait() otherwise return 6
	child.release()
	print("reread: {again}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
reread: line hi
```
```exitcode
0
```

<!-- test: streaming-subprocess.release-while-parked-then-reuse-slot -->
A child is released while a coroutine is still parked reading it, and the slot it frees is reused at once by a new spawn: the
new child reads correctly, and the stale reader, when it resumes, answers for its own child and touches nothing of the new
one. The reader parks on a child that writes nothing until it is sent a line and is never sent one, so it stays parked however
slow the host is. `release()` ends the child under it, the new child's line is read, and then the stale reader is awaited.
```maxon
type Carried
	export var reader as ChildOutputReader
	export let heard as String

	static function create(consumes reader ChildOutputReader, heard String) returns Self
		return Self{reader: reader, heard: heard.clone()}
	end 'create'
end 'Carried'

function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives "line {text}"
		ended gives "ended"
	end 'read'
end 'shown'

function readOne(consumes out ChildOutputReader) returns Carried
	var reader = out
	let read = try reader.readLine() otherwise (e) 'failed'
		return Carried.create(reader, heard: "failed")
	end 'failed'
	return Carried.create(reader, heard: shown(read))
end 'readOne'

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

function main() returns ExitCode
	#if os(Windows)
		let shell = Executable.name("cmd")
		let gated = "set /p released=& echo hi"
	#else
		let shell = Executable.name("sh")
		let gated = "read released; echo hi"
	#endif
	var first = try StreamingSubprocess.spawn(shell, arguments: shellArguments(gated)) otherwise panic("the shell starts")
	let firstOut = try first.takeStdout() otherwise panic("a piped child has a stdout")
	let stale = async readOne(firstOut)
	sleep(300)
	first.release()
	var second = try StreamingSubprocess.spawn(shell, arguments: shellArguments("echo second")) otherwise panic("the shell starts")
	var secondOut = try second.takeStdout() otherwise panic("a piped child has a stdout")
	let fresh = shown(try secondOut.readLine() otherwise panic("the new child's line is read"))
	_ = try second.wait() otherwise panic("the new child ends")
	second.release()
	let carried = await stale
	print("stale reader: {carried.heard}, new child: {fresh}\n")
	return 0
end 'main'
```
```stdout
stale reader: failed, new child: line second
```
```exitcode
0
```

<!-- test: streaming-subprocess.spawn-release-loop -->
Twelve spawn, read, wait and release cycles run one after another, which reuse the runtime's table slot and its line buffer each
time: no operating-system handle and no per-iteration buffer is left behind. Each iteration reads `hello`, five bytes, so the
count is 60.
```maxon
function main() returns ExitCode
	var total = 0 as BytePos
	var i = 0 as FullRangeInt
	while i < 12 'loop'
		var argv = StringArray.create(0)
		#if os(Windows)
			argv.push("/c")
			argv.push("echo hello")
			let shell = Executable.name("cmd")
		#else
			argv.push("-c")
			argv.push("echo hello")
			let shell = Executable.name("sh")
		#endif
		var child = try StreamingSubprocess.spawn(shell, arguments: argv) otherwise return 3
		var out = try child.takeStdout() otherwise return 4
		let read = try out.readLine() otherwise return 5
		match read 'read'
			line(text) then total = try total + text.byteLength() otherwise panic("out of range")
			ended then return 6
		end 'read'
		_ = try child.wait() otherwise return 7
		child.release()
		i = i + 1
	end 'loop'
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
60
```

<!-- test: streaming-subprocess.a-released-handle-never-reaches-the-slots-next-child -->
⭐ **A READER NAMES A CHILD, NOT A SLOT.** The reader that `takeStdout()` hands out keeps naming the child it was taken from:
after that child is waited for and released, and the next child has taken the freed slot, the old reader answers as the reader
of a released child, a refusal, and the slot's new occupant is unreachable through it.

Child A is waited to completion — nothing is parked — and released; child B then takes the freed slot. The STALE reader of A is
driven first and is refused; only then does B's reader collect B's `second` and its exit code 7. Were the reader the bare slot
index, the stale read would steal `second` and leave B's reader with nothing.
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

function describe(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives "line {text}"
		ended gives "ended"
	end 'read'
end 'describe'

function attempt(mutates out ChildOutputReader) returns String
	let read = try out.readLine() otherwise return "refused"
	return describe(read)
end 'attempt'

function main() returns ExitCode
	#if os(Windows)
		let shell = Executable.name("cmd")
		let firstScript = "echo first&exit 3"
		let secondScript = "echo second&exit 7"
	#else
		let shell = Executable.name("sh")
		let firstScript = "echo first; exit 3"
		let secondScript = "echo second; exit 7"
	#endif
	var childA = try StreamingSubprocess.spawn(shell, arguments: shellArguments(firstScript)) otherwise return 3
	var outA = try childA.takeStdout() otherwise return 4
	let firstLine = describe(try outA.readLine() otherwise return 5)
	let firstStatus = try childA.wait() otherwise return 6
	childA.release()
	var childB = try StreamingSubprocess.spawn(shell, arguments: shellArguments(secondScript)) otherwise return 7
	var outB = try childB.takeStdout() otherwise return 8
	let staleRead = attempt(outA)
	let freshLine = describe(try outB.readLine() otherwise return 9)
	let freshStatus = try childB.wait() otherwise return 10
	childB.release()
	print("first={codeOfExit(firstStatus)} {firstLine} stale={staleRead} fresh={codeOfExit(freshStatus)} {freshLine}\n")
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
first=3 line first stale=refused fresh=7 line second
```
```exitcode
0
```

<!-- test: streaming-subprocess.a-parked-line-read-is-on-the-poller -->
<!-- procs: 1 -->
⭐ **A PIPE READ THAT WAITS MUST WAIT ON THE SCHEDULER'S POLLER, AND `Scheduler.counters().netpollBlocks` IS WHAT SAYS SO.** A
read parked anywhere else is a wait the scheduler cannot see: it does not count toward the waiters, the deadlock census cannot
reason about it, and a second completion port needs a thread of its own to drain it. The counter is stepped when a green
thread publishes itself on a poll descriptor and by nothing else, so a non-zero delta across the read means the read parked
there.

⚠ **THE WINDOW BRACKETS THE READ AND NOT THE SPAWN.** Spawning is a blocking call and has parks of its own that have nothing to
do with this subject, so the reading opens after the child exists. The child writes nothing until it is sent a line, and the
coroutine that sends it runs only once the read has parked `main`: that is what guarantees the read finds nothing ready and
has to wait however slow the host is — a read satisfied inline completes without ever reaching the poller, correctly, and would
witness nothing.
```maxon
function sendGo(child StreamingSubprocess)
	try child.writeStdinLine("go") otherwise panic("a live child takes a line on its stdin")
end 'sendGo'

function main() returns ExitCode
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("/c")
		argv.push("set /p released=& echo hi")
		let shell = Executable.name("cmd")
	#else
		argv.push("-c")
		argv.push("read released; echo hi")
		let shell = Executable.name("sh")
	#endif
	var child = try StreamingSubprocess.spawn(shell, arguments: argv) otherwise panic("the shell starts")
	var out = try child.takeStdout() otherwise panic("a piped child has a stdout")
	let before = Scheduler.counters().netpollBlocks
	let releaser = async sendGo(child)
	let read = try out.readLine() otherwise panic("the pipe of a live child reads")
	let parks = try Scheduler.counters().netpollBlocks - before otherwise panic("the counters only grow")
	_ = await releaser
	let n = match read 'read'
		line(text) gives text.byteLength()
		ended gives 0
	end 'read'
	_ = try child.wait() otherwise panic("the child ends")
	child.release()
	print("n={n} polled={parks >= 1}\n")
	return 0
end 'main'
```
```stdout
n=2 polled=true
```
```exitcode
0
```

