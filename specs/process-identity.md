---
feature: process-identity
status: stable
keywords: [process, ProcessIdentity, ProcessHandle.identity, ProcessEntry.identity, runDetached, hasEnded, waitExit, pid]
category: system
---

# `ProcessIdentity` — a process named exactly

## Documentation

| Function | Meaning |
|---|---|
| `ProcessHandle.identity() returns ProcessIdentity` | the process's id with the start its open kept |
| `ProcessEntry.identity() returns Reading with ProcessIdentity` | the process's id with the start its listing gave; `unsupported` where the host gave no start |
| `ProcessIdentity.fromString(text String) returns ProcessIdentity throws ParseError` | the identity that `<pid>@<start>` is, both decimal; `invalidFormat` for any other text, `outOfRange` for a number an id or a start cannot hold |
| `ProcessIdentity.open() returns ProcessHandle throws ProcessError` | opens the process only if the one that has the id now started at this start; `notFound` means it has ended |
| `ProcessIdentity.hasEnded() returns bool throws ProcessError` | `true` where the process has ended, its open's `notFound` included |
| `ProcessIdentity.waitExit(deadline WaitDeadline) returns ProcessWait throws ProcessError` | parks until the process has ended or the deadline has passed; `ended` with an `unsupported` status where it no longer opens |

An id is used again once its process is gone, so a bare id names a process only while the program holds it. An
identity is read only from something that holds the process (a handle, a listing) and names it for good: its text
crosses to another process, which opens the process by it, or learns that it has ended, however late. A child this
program starts is asked through the handle its spawn gives (`Configuration.runDetached()`,
`StreamingSubprocess.openProcess()`); a process the program learns of as text is asked through the identity printed
by a process that held it.

## Tests

<!-- test: process-identity.an-identity-round-trips-through-its-text -->
The identity of this process, read from its handle, is written as text and read back as the same identity, which the
listing gives too. A text that is not `<pid>@<start>`, both decimal with no sign and no leading zero, is refused.
```maxon
function main() returns ExitCode
	let handle = try Process.open(Process.id()) otherwise panic("this process could not be opened")
	let identity = handle.identity()
	handle.close()
	let text = "{identity}"
	let read = try ProcessIdentity.fromString(text) otherwise panic("the text {text} of an identity was refused")
	let entry = try Process.entry(Process.id()) otherwise panic("this process is not listed")
	let listed = match entry.identity() 'listed'
		value(found) gives found == identity
		unsupported gives false
		denied gives false
		ended gives false
	end 'listed'
	print("roundTrip={read == identity and read.toString() == text} pid={identity.pid == Process.id() and text.startsWith("{Process.id()}@")} listed={listed}\n")
	for bad in ["", "12", "@5", "12@", "x@5", "12@x", "012@5", "12@05", "+12@5", "12@+5", "12 @5", "12@5@6", "12@5 "] 'refused'
		let parsed = try ProcessIdentity.fromString(bad) otherwise (e) 'parse'
			print("\"{bad}\" {"invalidFormat" if e == ParseError.invalidFormat else "outOfRange"}\n")
			continue 'refused'
		end 'parse'
		print("\"{bad}\" read as {parsed}\n")
	end 'refused'
	for huge in ["18446744073709551616@5", "12@18446744073709551616"] 'tooLarge'
		let parsed = try ProcessIdentity.fromString(huge) otherwise (e) 'parse'
			print("{"outOfRange" if e == ParseError.outOfRange else "invalidFormat"}\n")
			continue 'tooLarge'
		end 'parse'
		print("\"{huge}\" read as {parsed}\n")
	end 'tooLarge'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
roundTrip=true pid=true listed=true
"" invalidFormat
"12" invalidFormat
"@5" invalidFormat
"12@" invalidFormat
"x@5" invalidFormat
"12@x" invalidFormat
"012@5" invalidFormat
"12@05" invalidFormat
"+12@5" invalidFormat
"12@+5" invalidFormat
"12 @5" invalidFormat
"12@5@6" invalidFormat
"12@5 " invalidFormat
outOfRange
outOfRange
```

<!-- test: process-identity.an-identity-with-another-start-opens-no-process -->
An identity whose id is this process's and whose start is not is a process that once had the id, or will: the
process that has the id now did not start then, so the identity opens as `notFound`, and it has ended. This is the
shape of an id taken by another process after the one an identity names was reaped.
```maxon
function main() returns ExitCode
	let handle = try Process.open(Process.id()) otherwise panic("this process could not be opened")
	let identity = handle.identity()
	handle.close()
	let text = "{identity}"
	let fields = text.split("@")
	let start = try Count.fromString(try fields.get(1) otherwise panic("no start in {text}")) otherwise panic("the start of {text} is no count")
	let later = try start + 1 otherwise panic("a start past a count")
	let other = try ProcessIdentity.fromString("{identity.pid}@{later}") otherwise panic("the other start's text was refused")
	let opened = try other.open() otherwise (e) 'unopened'
		let ended = try other.hasEnded() otherwise panic("the end of the other start could not be asked")
		let waited = try other.waitExit(WaitDeadline.within(1)) otherwise panic("the wait for the other start failed")
		let waitEnded = match waited 'waited'
			ended(_) gives true
			stillRunning gives false
		end 'waited'
		let own = not (try identity.hasEnded() otherwise panic("the end of this process could not be asked"))
		print("notFound={e == ProcessError.notFound} ended={ended} waitEnded={waitEnded} ownRunning={own}\n")
		return 0
	end 'unopened'
	opened.close()
	print("the identity {other} opened this process\n")
	return 1
end 'main'
```
```exitcode
0
```
```stdout
notFound=true ended=true waitEnded=true ownRunning=true
```

<!-- test: process-identity.a-childs-printed-identity-of-its-sleeper-answers-running-then-ended -->
<!-- process: own -->
The program runs itself as a child that detaches a sleeper, prints the identity of the handle its detach gave, lets go
of the handle and exits, leaving the sleeper running. The program reads the identity: the sleeper runs; the program
opens it by the identity, kills it through that handle, and the identity answers that it has ended.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

let AnnouncerMode = "announcer"

function announceSleeper() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"), deadline: childRunDeadlineMs)
		config.arguments.push("-n")
		config.arguments.push("120")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2), deadline: childRunDeadlineMs)
		config.arguments.push("120")
	#endif
	let sleeper = try config.runDetached() otherwise return 3
	print("{sleeper.identity()}\n")
	sleeper.close()
	return 0
end 'announceSleeper'

function main() returns ExitCode
	if CommandLine.args().count() > 1 then return announceSleeper()
	let me = try Process.executablePath() otherwise return 2
	var argv = StringArray.create(0)
	argv.push(AnnouncerMode)
	let child = try MxSubprocess.run(Executable.path(me), arguments: argv, deadline: childRunDeadlineMs) otherwise return 3
	let identity = try ProcessIdentity.fromString(child.stdout.trim()) otherwise panic("the child printed no identity: {child.stdout}")
	let running = not (try identity.hasEnded() otherwise panic("the end of the sleeper could not be asked"))
	let sleeper = try identity.open() otherwise (e) 'unopened'
		print("exit={codeOfExit(child.status)} running={running} opened={e}\n")
		return 0
	end 'unopened'
	try sleeper.kill() otherwise panic("the sleeper refused its kill")
	sleeper.close()
	let waited = try identity.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the sleeper failed")
	let waitEnded = match waited 'waited'
		ended(_) gives true
		stillRunning gives false
	end 'waited'
	let ended = try identity.hasEnded() otherwise panic("the end of the sleeper could not be asked")
	print("exit={codeOfExit(child.status)} running={running} ended={waitEnded and ended}\n")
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
exit=0 running=true ended=true
```

<!-- test: process-identity.a-detached-childs-handle-answers-ended-after-its-reap -->
A detached child ends at once and is reaped (on Windows, let go of by every handle but the program's), which the
listing confirms: the child's id is listed no more, or is another process's. The handle its detach gave still answers
that it has ended, and so does its identity.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

let ReapPollMs = 10

let ReapPolls = 500

// reapedFrom is whether the listing no longer names the process of an identity: the id is not listed, or another process has it.
function reapedFrom(identity ProcessIdentity) returns bool
	let entry = try Process.entry(identity.pid) otherwise (e) 'unlisted'
		if e != ProcessError.notFound then panic("the processes could not be listed")
		return true
	end 'unlisted'
	return match entry.identity() 'listed'
		value(found) gives found != identity
		unsupported gives true
		denied gives panic("the listing denied the start of {identity.pid}")
		ended gives panic("the listing gave no start of {identity.pid}")
	end 'listed'
end 'reapedFrom'

function main() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("cmd"), deadline: childRunDeadlineMs)
		config.arguments.push("/c")
		config.arguments.push("exit")
		config.arguments.push("0")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sh") otherwise return 2), deadline: childRunDeadlineMs)
		config.arguments.push("-c")
		config.arguments.push("exit 0")
	#endif
	let child = try config.runDetached() otherwise return 3
	let identity = child.identity()
	let waited = try child.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the child failed")
	var reaped = reapedFrom(identity)
	var polls = 0 as Count
	while not reaped and polls < ReapPolls 'untilReaped'
		sleep(ReapPollMs)
		reaped = reapedFrom(identity)
		polls = polls + 1
	end 'untilReaped'
	let ended = try child.hasEnded() otherwise panic("the end of the child could not be asked")
	child.close()
	let identityEnded = try identity.hasEnded() otherwise panic("the end of the child's identity could not be asked")
	let waitEnded = match waited 'waited'
		ended(_) gives true
		stillRunning gives false
	end 'waited'
	print("waitEnded={waitEnded} reaped={reaped} ended={ended} identityEnded={identityEnded}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
waitEnded=true reaped=true ended=true identityEnded=true
```
