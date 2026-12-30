---
feature: stream-reader
status: experimental
keywords: [stream, StreamReader, ByteSource, readLine, readUntil, readBytes, readToEnd, LineOrEnd, StreamError, subprocess, tcp, tls, file, stdin]
category: stdlib
---

# `StreamReader` — one buffered reader over every byte source

## Documentation

`stdlib/Stream.maxon` declares `ByteSource`, whose one requirement `readSome(most)` answers up to `most` bytes
and an empty array only at the end of the stream, and `StreamReader uses Source where Source is ByteSource`,
which holds one source in its public field `source` and the bytes read from it but not yet handed out.

| Method | Answers |
|---|---|
| `StreamReader.over(source)` | a reader with nothing buffered |
| `readLine()` | `LineOrEnd.line(text)` without its LF or a CR before it, however long the line, a last line with no LF as `line` and then `ended` at the end of the stream |
| `readLineWithin(cap LineCap)` | `LineRead`: `line(text)` and `ended` as `readLine` answers them, and `pastTheCap` when no LF arrives within `cap` bytes |
| `readUntil(delimiter String, cap LineCap)` | `LineRead`, the text up to the delimiter, nothing stripped |
| `readBytes(count BytePos)` | exactly `count` bytes, fewer only at the end of the stream |
| `readToEnd()` | every byte left |

`pastTheCap` consumes nothing: the bytes stay buffered and the next read sees them. A source's own failures
reach the caller as `StreamError`: `timedOut`, `closed`, `failed(reason)` or `secure(error)` for a TLS failure.

The sources are a child process's output stream (`ChildOutput`, from `StreamingSubprocess.takeStdout()` and
`takeStderr()`), a file (`FileSource`, from `File.openRead`), `TcpClient`, `TlsStream` and standard input
(`StdinSource`, from `Console.stdin()`). The readers of three have a public alias: `ChildOutputReader`,
`FileStreamReader` and `StdinReader`; a program names a reader of the other two as `StreamReader with TcpClient` and
`StreamReader with TlsStream`.

A read through a reader parks until bytes or the end arrive. An owner that must stay responsive hands each
reader to a service of its own, one per stream, and `awaitAny`s over `async` calls awaiting the services'
reads beside a timer coroutine; a deadline ends the child's process tree, which ends its streams, rather than
cancelling a parked read. A reader taken from a child that is then released throws `StreamError.closed`.

This file owns the reader and the sources' reads through it. `console-stdin.md` owns standard input,
`subprocess.md` a reader moved into a coroutine, and `subprocess-builtins.md` the intrinsic a child's output
stream reads through.

## Tests

<!-- test: a-child-stdout-is-read-line-by-line-then-ended -->
A taken stdout reader answers each line without its terminator: a blank line is empty text, a CRLF terminator loses its CR too, and the read after the last line answers `ended` rather than throwing.
```maxon
function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
end 'shown'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("one\n\nthree\r\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStdout() otherwise return 4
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

<!-- test: a-child-stderr-is-read-by-exact-count -->
A taken stderr reader answers exactly the count asked while the child has that many bytes, the remainder when it has fewer, and an empty array after the last byte.
```maxon
function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		printError("abcdefghij")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStderr() otherwise return 4
	let first = try reader.readBytes(4) otherwise return 5
	let second = try reader.readBytes(4) otherwise return 6
	let third = try reader.readBytes(2) otherwise return 7
	let atEnd = try reader.readBytes(4) otherwise return 8
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{String.from(first)}|{String.from(second)}|{String.from(third)}|{atEnd.count()}\n")
	return 0
end 'main'
```
```stdout
abcd|efgh|ij|0
```
```exitcode
0
```

<!-- test: a-line-longer-than-the-cap-is-refused-and-consumes-nothing -->
A line read whose cap passes before an LF answers `pastTheCap` and leaves every byte buffered: the exact-count read after it gets the twenty bytes of the long line and its LF, and the line after it reads whole.
```maxon
function shown(read LineRead) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
		pastTheCap gives "pastTheCap"
	end 'read'
end 'shown'

function shownLine(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
end 'shownLine'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("xxxxxxxxxxxxxxxxxxxx\nshort\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStdout() otherwise return 4
	let refused = shown(try reader.readLineWithin(8) otherwise return 5)
	let taken = try reader.readBytes(21) otherwise return 6
	let short = shownLine(try reader.readLine() otherwise return 7)
	let ended = shownLine(try reader.readLine() otherwise return 8)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{refused}|{taken.count()}|{short}|{ended}\n")
	return 0
end 'main'
```
```stdout
pastTheCap|21|short|ended
```
```exitcode
0
```

<!-- test: a-line-read-without-a-cap-returns-a-line-longer-than-any-cap-whole -->
`readLine()` takes no cap: a line of 1,100,000 bytes, longer than a mebibyte, comes back whole, the line after it reads whole too, and the read after the last line answers `ended`.
```maxon
function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives "{text.byteLength()}"
		ended gives "ended"
	end 'read'
end 'shown'

function main() returns ExitCode
	let path = FilePath from "stream-reader-a-line-read-without-a-cap.txt"
	let chunk = "0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789"
	var content = ""
	for _ in 0 upto 11000 'eachChunk'
		content = "{content}{chunk}"
	end 'eachChunk'
	content = "{content}\nshort\n"
	try File.writeText(path, content: content) otherwise return 1
	var reader = try File.openRead(path) otherwise return 2
	let longRead = try reader.readLine() otherwise 'unread'
		try reader.source.close() otherwise ignore
		return 3
	end 'unread'
	let shortRead = try reader.readLine() otherwise 'unread'
		try reader.source.close() otherwise ignore
		return 4
	end 'unread'
	let endedRead = try reader.readLine() otherwise 'unread'
		try reader.source.close() otherwise ignore
		return 5
	end 'unread'
	try reader.source.close() otherwise return 7
	try File.delete(path) otherwise return 6
	print("{shown(longRead)}|{shown(shortRead)}|{shown(endedRead)}\n")
	return 0
end 'main'
```
```stdout
1100000|5|ended
```
```exitcode
0
```

<!-- test: a-line-read-within-a-cap-answers-pastTheCap-past-it-and-the-line-within-it -->
`readLineWithin(cap)` answers `pastTheCap` for a line of twelve bytes under a cap of eight and consumes nothing, answers that same line under a cap of twelve, reads the short line after it under the cap of eight, and answers `ended` after the last line.
```maxon
function shown(read LineRead) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
		pastTheCap gives "pastTheCap"
	end 'read'
end 'shown'

function main() returns ExitCode
	let path = FilePath from "stream-reader-a-line-read-within-a-cap.txt"
	try File.writeText(path, content: "twelve chars\nshort\n") otherwise return 1
	var reader = try File.openRead(path) otherwise return 2
	let refusedRead = try reader.readLineWithin(8) otherwise 'unread'
		try reader.source.close() otherwise ignore
		return 3
	end 'unread'
	let exactRead = try reader.readLineWithin(12) otherwise 'unread'
		try reader.source.close() otherwise ignore
		return 4
	end 'unread'
	let shortRead = try reader.readLineWithin(8) otherwise 'unread'
		try reader.source.close() otherwise ignore
		return 5
	end 'unread'
	let endedRead = try reader.readLineWithin(8) otherwise 'unread'
		try reader.source.close() otherwise ignore
		return 6
	end 'unread'
	try reader.source.close() otherwise return 8
	try File.delete(path) otherwise return 7
	print("{shown(refusedRead)}|{shown(exactRead)}|{shown(shortRead)}|{shown(endedRead)}\n")
	return 0
end 'main'
```
```stdout
pastTheCap|twelve chars|short|ended
```
```exitcode
0
```

<!-- test: a-final-line-with-no-newline-is-a-line-and-then-the-stream-has-ended -->
A stream whose last line has no LF answers that text as a `line` and every read after it `ended`, from `readLine()` and from `readLineWithin(cap)` alike, as Go's `bufio.Reader.ReadString` answers the partial text beside its end-of-file.
```maxon
function shownWithin(read LineRead) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
		pastTheCap gives "pastTheCap"
	end 'read'
end 'shownWithin'

function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
end 'shown'

function main() returns ExitCode
	let path = FilePath from "stream-reader-a-final-line-with-no-newline.txt"
	try File.writeText(path, content: "one\ntail") otherwise return 1
	var unbounded = try File.openRead(path) otherwise return 2
	let firstRead = try unbounded.readLine() otherwise 'unread'
		try unbounded.source.close() otherwise ignore
		return 3
	end 'unread'
	let secondRead = try unbounded.readLine() otherwise 'unread'
		try unbounded.source.close() otherwise ignore
		return 4
	end 'unread'
	let thirdRead = try unbounded.readLine() otherwise 'unread'
		try unbounded.source.close() otherwise ignore
		return 5
	end 'unread'
	let fourthRead = try unbounded.readLine() otherwise 'unread'
		try unbounded.source.close() otherwise ignore
		return 6
	end 'unread'
	try unbounded.source.close() otherwise return 13
	var bounded = try File.openRead(path) otherwise return 7
	let boundedFirstRead = try bounded.readLineWithin(16) otherwise 'unread'
		try bounded.source.close() otherwise ignore
		return 8
	end 'unread'
	let boundedSecondRead = try bounded.readLineWithin(16) otherwise 'unread'
		try bounded.source.close() otherwise ignore
		return 9
	end 'unread'
	let boundedThirdRead = try bounded.readLineWithin(16) otherwise 'unread'
		try bounded.source.close() otherwise ignore
		return 10
	end 'unread'
	let boundedFourthRead = try bounded.readLineWithin(16) otherwise 'unread'
		try bounded.source.close() otherwise ignore
		return 11
	end 'unread'
	try bounded.source.close() otherwise return 14
	try File.delete(path) otherwise return 12
	print("{shown(firstRead)}|{shown(secondRead)}|{shown(thirdRead)}|{shown(fourthRead)}\n")
	print("{shownWithin(boundedFirstRead)}|{shownWithin(boundedSecondRead)}|{shownWithin(boundedThirdRead)}|{shownWithin(boundedFourthRead)}\n")
	return 0
end 'main'
```
```stdout
one|tail|ended|ended
one|tail|ended|ended
```
```exitcode
0
```

<!-- test: a-child-stdout-is-read-by-line-and-by-count-from-one-buffer -->
Line reads and exact-count reads of one child stream share the reader's one buffer. The line read pulls more
than its line off the pipe, and the four-byte read after it answers the four bytes right after the line's LF
rather than waiting on a pipe that has nothing left to deliver; the next line read answers the rest of the
line.
```maxon
function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
end 'shown'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("first\nabcdefghij\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStdout() otherwise return 4
	let first = shown(try reader.readLine() otherwise return 5)
	let counted = try reader.readBytes(4) otherwise return 6
	let rest = shown(try reader.readLine() otherwise return 7)
	let ended = shown(try reader.readLine() otherwise return 8)
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{first}|{String.from(counted)}|{rest}|{ended}\n")
	return 0
end 'main'
```
```stdout
first|abcd|efghij|ended
```
```exitcode
0
```

<!-- test: a-child-output-read-after-release-answers-closed -->
A reader taken from a child that is then released has no stream left to read: its next read throws
`StreamError.closed`, although the child wrote a line nothing read, and so does the read after that, so a
caller cannot mistake the released stream for one that ended.
```maxon
function afterRelease(mutates reader ChildOutputReader) returns String
	let read = try reader.readLine() otherwise (e) 'refused'
		return e.name
	end 'refused'
	return match read 'read'
		line(text) gives "line {text}"
		ended gives "ended"
	end 'read'
end 'afterRelease'

function bytesAfterRelease(mutates reader ChildOutputReader) returns String
	let bytes = try reader.readBytes(4) otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "answered {bytes.count()} bytes"
end 'bytesAfterRelease'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("unread\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var reader = try child.takeStdout() otherwise return 4
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	let line = afterRelease(reader)
	let bytes = bytesAfterRelease(reader)
	print("line={line} bytes={bytes}\n")
	return 0
end 'main'
```
```stdout
line=closed bytes=closed
```
```exitcode
0
```

<!-- test: releasing-a-child-whose-grandchild-holds-stdout-does-not-strand-the-reader -->
<!-- process: own -->
A child that exits while a grandchild it started still holds its output pipes leaves the pump's reads parked: the
streams do not end when the child does. The program pumps the child's output until the child has exited, with
both streams still open and a read parked on each, then releases the child and stops the pump. That must return
at once and the program must end, rather than wait for the grandchild to let go of the pipes. The case ends the
grandchild itself before it returns, because a descendant a case leaves running fails it.
```maxon
#if os(Windows)
	function holderExecutable() returns Executable
		return Executable.name("cmd")
	end 'holderExecutable'

	function holderArguments() returns StringArray
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("start")
		argv.push("/b")
		argv.push("ping")
		argv.push("-n")
		argv.push("30")
		argv.push("127.0.0.1")
		argv.push("&")
		argv.push("exit")
		argv.push("0")
		return argv
	end 'holderArguments'
#else
	function holderExecutable() returns Executable
		return Executable.path(try FilePath.from("/bin/sh") otherwise panic("/bin/sh is a valid path"))
	end 'holderExecutable'

	function holderArguments() returns StringArray
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("sleep 30 & exit 0")
		return argv
	end 'holderArguments'
#endif

function hasExited(child StreamingSubprocess) returns bool
	return match child.pollExit() 'poll'
		running gives false
		reapedElsewhere or
		ended gives true
	end 'poll'
end 'hasExited'

function main() returns ExitCode
	var child = try StreamingSubprocess.spawn(holderExecutable(), arguments: holderArguments()) otherwise return 2
	child.closeStdin()
	var pump = try ChildPump.of(child) otherwise return 3
	var streamsClosed = 0 as Count
	while not hasExited(child) 'untilExit'
		let event = pump.next(50)
		match event 'event'
			said or
			silent then continue
			closed then streamsClosed = try streamsClosed + 1 otherwise panic("out of range")
			held then panic("a stream was held with no end of the run")
			broke(_, reason) then panic("a stream of the child broke: {reason}")
			exhausted then panic("the grandchild did not hold the child's output open")
		end 'event'
	end 'untilExit'
	child.release()
	pump.stop()
	_ = try Process.endDescendants() otherwise (unended) 'unended1'
		panic("the descendants did not end: {unended.text()}")
	end 'unended1'
	print("child exited, streams closed before the release: {streamsClosed}\n")
	return 0
end 'main'
```
```stdout
child exited, streams closed before the release: 0
```
```exitcode
0
```

<!-- test: a-stdin-feed-whose-childs-stdin-the-owner-closed-settles-without-writing -->
<!-- tier: stdlib/system/subprocess -->
A `StdinFeed` waits for an anchor line on the child's stdout and then queues its own line for the child's stdin. The
owner may close that stdin first, which it is free to do at any time. The feed then has nothing it can deliver: the
anchor settles it as spent, nothing is written, and the program goes on.
```maxon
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
	var pump = try ChildPump.of(child) otherwise return 4
	var feed = StdinFeed.afterLine("anchor", line: "late")
	child.closeStdin()
	feed.offer(PumpEvent.said(StdioStream.stdout, text: "anchor"), child: child, pump: pump)
	_ = try child.wait() otherwise return 5
	pump.stop()
	child.release()
	print("feed settled\n")
	return 0
end 'main'
```
```stdout
feed settled
```
```exitcode
0
```

<!-- test: a-feed-larger-than-the-pipe-reaches-a-child-that-reads-late -->
A feed larger than the pipe's buffer cannot be written at once, and the child here reads nothing for a second after its
anchor. The owner parks until the pipe is writable and then pushes on, so the whole feed arrives and the child counts
every byte of it. The child is this program, so the count is the same on every OS.
```maxon
function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("ready\n")
		sleep(1000)
		var streamReader = Console.stdin()
		let received = try streamReader.readToEnd() otherwise return 9
		print("{received.count()}\n")
		return 0
	end 'childMode'
	var argv = StringArray.create(0)
	argv.push("count")
	var builder = ""
	var filled = 0 as Count
	while filled < 200000 'fill'
		builder = "{builder}x"
		filled = filled + 1
	end 'fill'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	let outcome = try runChildFedAfterLine(exe, argv: argv, workingDirectory: WorkingDirectory.inherit, environment: Environment.inherit, deadlineMs: 20000, anchor: "ready", feed: builder) otherwise return 3
	match outcome 'outcome'
		ran(report) then print(report.stdout)
		outputHeld(streams, _) then print("output held: {streams.heldReason()}\n")
	end 'outcome'
	return 0
end 'main'
```
```stdout
ready
200001
```
```exitcode
0
```

<!-- test: a-tail-reads-the-output-that-is-left-when-the-stdin-watch-finishes-first -->
<!-- tier: stdlib/system/subprocess -->
A feed the child never reads leaves the owner watching for the pipe to become writable. The watch finishes
long before the child, which exits without reading, writes its last line. The `drainAndRelease` that follows must keep
reading until both streams end, so the line arrives and no stream is held: a finished watch is not a quiet stream. The
streams end at their pipes' end, which the child's exit makes since no other process holds them, and the drain releases the
child, so the case waits through a handle of the child until the child has ended.
```maxon
let ChildEndsWithinMs = 30000

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		sleep(500)
		print("late\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var builder = ""
	var filled = 0 as Count
	while filled < 200000 'fill'
		builder = "{builder}x"
		filled = filled + 1
	end 'fill'
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	let pid = try child.processId() otherwise return 5
	let handle = try Process.open(pid) otherwise panic("the child {pid} had ended before it was opened")
	var pump = try ChildPump.of(child) otherwise (e) 'unpumped'
		handle.close()
		return 4
	end 'unpumped'
	var feed = StdinFeed.afterLine("anchor", line: builder)
	feed.offer(PumpEvent.said(StdioStream.stdout, text: "anchor"), child: child, pump: pump)
	var capture = StreamCapture.create()
	pump.drainAndRelease(child, into: capture)
	_ = try handle.waitExit(WaitDeadline.within(ChildEndsWithinMs)) otherwise panic("the wait for the end of the child {pid} failed")
	handle.close()
	print("held {holdsStreams(capture.heldStreams)} {capture.stdout}")
	return 0
end 'main'

function holdsStreams(held RunHeldStreams) returns bool
	return match held 'streams'
		held gives true
		unheld gives false
	end 'streams'
end 'holdsStreams'
```
```stdout
held false late
```
```exitcode
0
```

<!-- test: a-reader-in-a-service-answers-while-the-owner-waits-on-a-timer -->
Each of a child's output streams is read by a service of its own, so a read that parks holds only its
service. The owner keeps the reply to each service's next line beside a 200 ms timer in one array
and takes whichever arrives first. The child writes nothing on stderr and one stdout line after a second, then
sleeps, so the timer arrives first and the stdout line next, whatever the host is doing. The owner then asks
the stdout service for another line and ends the child's process tree, and both services answer `ended`.

⚠ **AN OWNER THAT A READ BLOCKED NEVER SEES ITS TIMER**, and a deadline that ended the child by cancelling a
read instead would leave the services' reads parked: the runner reports either as TIMED OUT. The two
remaining reads are awaited in array order, stderr's first, so the line does not depend on which end arrives
first.
```maxon
typealias ArrivalPromise = Promise with String

typealias Arrivals = Array with ArrivalPromise

function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
end 'shown'

service LineService has stopPolicy Drain
	var reader as ChildOutputReader
	let name as String

	static function create(consumes reader ChildOutputReader, name String) returns Self
		return Self{reader: reader, name: name.clone()}
	end 'create'

	export function next(mutates self) returns String
		let read = try self.reader.readLine() otherwise (e) 'unread'
			return "{self.name}:threw {e.name}"
		end 'unread'
		return "{self.name}:{shown(read)}"
	end 'next'
end 'LineService'

function timerAfter(delay Milliseconds) returns String
	sleep(delay)
	return "timer"
end 'timerAfter'

function firstOf(mutates arrivals Arrivals) returns String
	let ready = arrivals.awaitAny()
	let arrived = try arrivals.remove(ready) otherwise panic("awaitAny answered a slot of this array")
	return await arrived
end 'firstOf'

function nextInOrder(mutates arrivals Arrivals) returns String
	let arrived = try arrivals.remove(0) otherwise panic("a read is left in the array")
	return await arrived
end 'nextInOrder'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		sleep(1000)
		print("late\n")
		sleep(60000)
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	let outReader = try child.takeStdout() otherwise return 4
	let errReader = try child.takeStderr() otherwise return 5
	let out = spawn LineService.create(outReader, name: "out")
	let err = spawn LineService.create(errReader, name: "err")
	var arrivals = Arrivals.create(0)
	arrivals.push(try out.next() otherwise panic("an open mailbox with room takes the send"))
	arrivals.push(try err.next() otherwise panic("an open mailbox with room takes the send"))
	arrivals.push(async timerAfter(200))
	let first = firstOf(arrivals)
	let second = firstOf(arrivals)
	arrivals.push(try out.next() otherwise panic("an open mailbox with room takes the send"))
	let ending = child.endTree()
	let third = nextInOrder(arrivals)
	let fourth = nextInOrder(arrivals)
	child.release()
	print("{first} {second} {ending.displayReason()} {third} {fourth}\n")
	out.stop()
	err.stop()
	return 0
end 'main'
```
```stdout
timer out:late the process tree ended err:ended out:ended
```
```exitcode
0
```

<!-- test: a-blank-line-passes-through-the-child-pump -->
The compiler forwards a child's output through `ChildPump`, one reader service per stream. A blank line the
child prints arrives as a `said` event with empty text, in order between its neighbours, and each stream
ends with `closed` before the pump answers `exhausted`.
```maxon
function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("one\n\nthree\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var pump = try ChildPump.of(child) otherwise return 4
	var heard = ""
	var pumping = true
	while pumping 'pumping'
		let event = pump.next(1000)
		match event 'event'
			said(_, text) then heard = "{heard}[{text}]"
			closed or
			silent then continue
			broke(_, reason) then panic("a stream of the child broke: {reason}")
			held then panic("a process other than the child held its output")
			exhausted then pumping = false
		end 'event'
	end 'pumping'
	pump.stop()
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{heard}\n")
	return 0
end 'main'
```
```stdout
[one][][three]
```
```exitcode
0
```

<!-- test: a-line-past-the-child-pumps-cap-arrives-in-pieces -->
A line longer than the pump's `lineCap` arrives as `said` pieces of at most the cap, each cut at the last UTF-8
character boundary at or below it, and the stream is read on: the lines after it arrive, and the child is never
left blocked on a pipe nobody reads. Here the cap is 8 bytes and the eighth byte of the long line starts a
two-byte `é`, so the first piece stops before it.
```maxon
function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("abcdefgé12\nend\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var pump = try ChildPump.of(child, lineCap: 8) otherwise return 4
	var heard = ""
	var pumping = true
	while pumping 'pumping'
		let event = pump.next(1000)
		match event 'event'
			said(_, text) then heard = "{heard}[{text}]"
			closed or
			silent then continue
			broke(_, reason) then panic("a stream of the child broke: {reason}")
			held then panic("a process other than the child held its output")
			exhausted then pumping = false
		end 'event'
	end 'pumping'
	pump.stop()
	_ = try child.wait() otherwise panic("the child ends once its input is closed")
	child.release()
	print("{heard}\n")
	return 0
end 'main'
```
```stdout
[abcdefg][é12][end]
```
```exitcode
0
```

<!-- test: a-look-of-the-ready-pump-takes-what-the-child-had-written-and-waits-for-none -->
<!-- tier: stdlib/system/subprocess -->
A `__ReadyPump` hands out nothing before its first `look()`, however much its child has written. A look takes every byte
written by then, on the caller's own thread: the owner here waits for the child's end without a yield, so no reader could
have run beside it, and the one look after it still gives every line. Lines and pieces past the cap are a `ChildPump`'s. The
last text has no line feed, so it waits for the look that finds the end of the stream, and a look after that finds nothing.
```maxon
type HeardLines implements ChildLineSink
	var said as String

	static function none() returns Self
		return Self{said: ""}
	end 'none'

	function heard(mutates self, stream StdioStream, text String)
		self.said = "{self.said}[{stream.name}:{text}]"
	end 'heard'

	function broken(mutates self, stream StdioStream, reason String)
		panic("a read of the child's {stream.name} broke: {reason}")
	end 'broken'

	function held(mutates self, stream StdioStream)
		panic("a process other than the child held its {stream.name}")
	end 'held'
end 'HeardLines'

function handedOut(mutates pump __ReadyPump) returns String
	var lines = HeardLines.none()
	while pump.handOut(lines) 'lines'
		continue 'lines'
	end 'lines'
	return "{lines.said}."
end 'handedOut'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'childMode'
		print("one\n\nabcdefgé12\nlast")
		printError("error\n")
		return 0
	end 'childMode'
	let exe = Executable.path(try Process.executablePath() otherwise return 2)
	var argv = StringArray.create(0)
	argv.push("emit")
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 3
	child.closeStdin()
	var pump = try __ReadyPump.of(child, lineCap: 8) otherwise return 4
	while not (try child.hasEnded() otherwise return 5) 'running'
		continue 'running'
	end 'running'
	let unlooked = handedOut(pump)
	pump.look()
	let first = handedOut(pump)
	pump.look()
	let second = handedOut(pump)
	pump.look()
	let third = handedOut(pump)
	_ = try child.wait() otherwise panic("the child has ended")
	child.release()
	print("{unlooked}\n{first}\n{second}\n{third}\n")
	return 0
end 'main'
```
```stdout
.
[stdout:one][stdout:][stdout:abcdefg][stdout:é12][stderr:error].
[stdout:last].
.
```
```exitcode
0
```

<!-- test: a-tcp-connection-is-read-by-line-and-by-declared-length -->
<!-- procs: 1 -->
A reader over a `TcpClient` reads a header by line, the body it declares by count and the rest by line again, with no byte lost between them, and answers `ended` once the peer closes. The client sends its request through `reader.source`, so the source still sends while the reader buffers its reads, and the peer reads that request through a reader of its own.
```maxon
function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
end 'shown'

function serve(mutates listener TcpListener) returns String
	let conn = try listener.accept() otherwise return "accept-failed"
	var reader = StreamReader.over(conn)
	let request = try reader.readLine() otherwise (e) 'unheard'
		try reader.source.close() otherwise ignore
		return "read threw {e.name}"
	end 'unheard'
	_ = try reader.source.send("Length: 5\r\nhelloworld\n") otherwise 'readerEnded'
		try reader.source.close() otherwise ignore
		return "send-failed"
	end 'readerEnded'
	try reader.source.close() otherwise panic("out of range")
	return shown(request)
end 'serve'

function heard(mutates reader StreamReader with TcpClient) returns String throws StreamError
	let header = shown(try reader.readLine())
	let body = String.from(try reader.readBytes(5))
	let rest = shown(try reader.readLine())
	let last = shown(try reader.readLine())
	return "{header}|{body}|{rest}|{last}"
end 'heard'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let boundPort = listener.port()
	let peer = async serve(listener)
	let client = try TcpClient.connect("127.0.0.1", port: boundPort) otherwise 'refused'
		peer.cancel()
		return 2
	end 'refused'
	var reader = StreamReader.over(client)
	_ = try reader.source.send("GET /one\n") otherwise 'unsent'
		peer.cancel()
		try reader.source.close() otherwise ignore
		return 3
	end 'unsent'
	let answer = try heard(reader) otherwise (e) 'unread'
		peer.cancel()
		print("read threw {e.name}\n")
		try reader.source.close() otherwise ignore
		return 4
	end 'unread'
	let served = await peer
	print("client {answer}\n")
	print("server {served}\n")
	try reader.source.close() otherwise ignore
	return 0
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let listenerResult = exchangeOver(listener)
	try listener.close() otherwise ignore
	return listenerResult
end 'main'
```
```stdout
client Length: 5|hello|world|ended
server GET /one
```
```exitcode
0
```

<!-- test: a-tls-stream-is-read-by-line-until-close-notify -->
A reader over a `TlsStream` answers `ended` once the peer's close_notify arrives, after every line sent before it.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function failure(error StreamError) returns String
	return match error 'error'
		secure(reason) gives "secure({describe(reason)})"
		failed(reason) gives "failed({reason})"
		timedOut or
		closed or
		outputHeld or
		compressed gives error.name
	end 'error'
end 'failure'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function trustedClient(rootHex String) returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(rootHex)]) otherwise panic("the case's root was refused")
	try options.setServerName("example.com") otherwise panic("the case's server name was refused")
	options.setVerificationTime(1767225600)
	return options
end 'trustedClient'

function trustedServer(identity TlsIdentity) returns TlsServerOptions
	var options = TlsServerOptions.create(identity)
	options.setVerificationTime(1767225600)
	return options
end 'trustedServer'

let rootHex = "3082012f3081d6a003020102020101300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a300f310d300b06035504030c04526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000469fd1970f970c21034e836c954aefc78dffef4a3d72650f1ec5e70559cc0663d0722d3408f27d8be5a08ceb432c37b7049cc8758c88c3d85e4db83aa471b62b7a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022053bac2d2f62299dd459d79bce22d671aeeb6ee3ed03a2f344be8a8392fd47b3e022100d8f59bc3b1ba00dc51028c7f1b8e99d86d4bb4126e22717c32988498c07f64d7"

let leafP256Hex = "3082015930820100a00302010202010a300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a300f310d300b06035504030c046c6561663059301306072a8648ce3d020106082a8648ce3d030107034200040b019cfdb984d032a96907cca9a63888323695b6404a7ddaacc63b5559364f2ca48f2b5d0e1151b6c0b5d17286d9a522cee437c42f410742ebb8493775fc47e9a34d304b300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b0601050507030130160603551d11040f300d820b6578616d706c652e636f6d300a06082a8648ce3d040302034700304402203bc12c6f77062e5eed59186b72a95e9652f4398685b8845ad8112a5085bb7ab602207c9761426fa260535fb0fa49efe2624a1f34e8e04eb43d8f3c72dd072e736197"

let keyP256Hex = "3041020100301306072a8648ce3d020106082a8648ce3d0301070427302502010104200f9999d9198528f9f986f8315fe0c7aaf7b2aef840198d77b859dc4f4a8c4a2b"

function sendsTwoLines(mutates listener TlsListener) returns String
	var stream = try listener.accept() otherwise (error) 'refused'
		return "accept: {describe(error)}"
	end 'refused'
	_ = try stream.send("first line\nsecond line\n") otherwise (error) 'unsent'
		stream.close()
		return "send: {describe(error)}"
	end 'unsent'
	stream.close()
	return "closed"
end 'sendsTwoLines'

function readsLines(options TlsClientOptions, port NetworkPort) returns String
	let stream = try TlsClient.connect("127.0.0.1", port: port, options: options) otherwise (error) 'refused'
		return "connect: {describe(error)}"
	end 'refused'
	var reader = StreamReader.over(stream)
	var heard = ""
	while true 'reading'
		let read = try reader.readLine() otherwise (error) 'failed'
			reader.source.close()
			return "heard [{heard}] then {failure(error)}"
		end 'failed'
		var armLeaves1 = false
		var armResult1 = ""
		match read 'read'
			line(text) then heard = "{heard}{text};"
			ended then (armLeaves1, armResult1) = (true, "heard [{heard}] then ended")
		end 'read'
		if armLeaves1 'leaving'
			reader.source.close()
			return armResult1
		end 'leaving'
	end 'reading'
	panic("readsLines: the loop returns when the stream ends")
end 'readsLines'

function main() returns ExitCode
	var listener = try TlsListener.bind("127.0.0.1", port: 0, options: trustedServer(identityOf(leafP256Hex, keyHex: keyP256Hex))) otherwise return 1
	let client = trustedClient(rootHex)
	let boundPort = listener.port()
	let first = async sendsTwoLines(listener)
	let closing = readsLines(client, port: boundPort)
	print("{await first}: client {closing}\n")
	listener.close()
	return 0
end 'main'
```
```stdout
closed: client heard [first line;second line;] then ended
```
```exitcode
0
```

<!-- test: a-file-is-read-line-by-line-across-chunks -->
A reader over a file reads every line of one larger than a single read, so lines that straddle two reads come back whole and the count and the last line are exact.
```maxon
function linesOf(path FilePath) returns String
	var reader = try File.openRead(path) otherwise (e) 'unopened'
		return "open threw {e.name}"
	end 'unopened'
	var lines = 0 as Count
	var last = ""
	while true 'reading'
		let read = try reader.readLine() otherwise (e) 'failed'
			try reader.source.close() otherwise ignore
			return "read threw {e.name} after {lines}"
		end 'failed'
		match read 'read'
			line(text) then last = text.clone()
			ended then break 'reading'
		end 'read'
		lines = try lines + 1 otherwise panic("out of range")
	end 'reading'
	try reader.source.close() otherwise return "close threw"
	return "lines={lines} last={last}"
end 'linesOf'

function main() returns ExitCode
	let path = FilePath from "stream-reader-a-file-is-read-line-by-line.txt"
	var content = ""
	for i in 0 upto 1000 'eachLine'
		content = "{content}line {i}\n"
	end 'eachLine'
	try File.writeText(path, content: content) otherwise return 1
	let outcome = linesOf(path)
	try File.delete(path) otherwise return 2
	print("{outcome}\n")
	return 0
end 'main'
```
```stdout
lines=1000 last=line 999
```
```exitcode
0
```

<!-- test: a-reader-named-only-as-an-element-type-reads-through-its-source -->
The user's program names `StreamReader with ZBytes` only as an array's element type: the readers come from a library factory and the source's `readSome` is reached only through `readLine` on each element. Each reader answers its one line, then `ended`.
```maxon
// --- stdlib-overlay: system/stream/Stream.maxon
public type ZBytes implements ByteSource
	var left as Count

	static function create() returns ZBytes
		return Self{left: 1}
	end 'create'

	public function readSome(mutates self, most ReadCapacity) returns ByteArray throws StreamError
		var out = ByteArray.create(0) as ByteArray
		if self.left == 0 'drained'
			return out
		end 'drained'
		self.left = 0
		out.push(104)
		out.push(105)
		out.push(10)
		return out
	end 'readSome'
end 'ZBytes'

public typealias ZBytesReader = StreamReader with ZBytes

public function zReader() returns ZBytesReader
	return StreamReader.over(ZBytes.create())
end 'zReader'
// --- file: main.maxon
typealias ZReaders = Array with (StreamReader with ZBytes)

function shown(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives "ended"
	end 'read'
end 'shown'

function main() returns ExitCode
	var readers = ZReaders.create(0)
	readers.push(zReader())
	readers.push(zReader())
	for mutates reader in readers 'each'
		let first = shown(try reader.readLine() otherwise return 2)
		let second = shown(try reader.readLine() otherwise return 3)
		print("{first}|{second}\n")
	end 'each'
	return 0
end 'main'
```
```stdout
hi|ended
hi|ended
```
```exitcode
0
```

<!-- test: a-stream-capture-keeps-the-first-failure-it-was-told-of -->
<!-- tier: stdlib/system/subprocess -->
A `StreamCapture` starts `intact`, and the first stream failure it is told of is the health it keeps: a second failure, on the same stream or the other, changes neither the stream nor the reason, and the lines heard before and after still land in their own stream's text.
```maxon
function shown(health OutputHealth) returns String
	return match health 'health'
		intact gives "intact"
		failed(stream, reason) gives "{stream.name}:{reason}"
	end 'health'
end 'shown'

function main() returns ExitCode
	var capture = StreamCapture.create()
	let before = shown(capture.health)
	capture.heard(StdioStream.stdout, text: "kept")
	capture.broken(StdioStream.stderr, reason: "first")
	capture.broken(StdioStream.stdout, reason: "second")
	capture.broken(StdioStream.stderr, reason: "third")
	capture.heard(StdioStream.stderr, text: "after")
	print("{before}|{shown(capture.health)}|{capture.stdout.byteLength()}|{capture.stderr.byteLength()}\n")
	return 0
end 'main'
```
```stdout
intact|stderr:first|5|6
```
```exitcode
0
```
