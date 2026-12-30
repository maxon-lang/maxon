---
feature: process-descendants
status: stable
keywords: [process, Process.endDescendants, descendants, detached, orphan, leak]
category: system
---

# `Process.endDescendants()` — end every process this one started and left running

## Documentation

| Function | Meaning |
|---|---|
| `Process.endDescendants() returns DescendantProcessArray` | Ends every live process descended from this one, children, detached children and the grandchildren whose parents have already ended included, and answers what it found as a `DescendantProcess` (`pid`, `name`) each |

A descendant's `name` is the process's executable name as the host records it, with each byte that is not
printable ASCII (a control byte, a newline among them, or a byte of a multi-byte character) reported as `?`, so
one name is always one line of the report.

A process that has ended is not listed, whether or not its parent has waited for it: only a process still
running when the call finds it is a descendant to end. A program that calls
`Process.endDescendants()` tracks its descendants from startup, so its first call also finds the
processes it started before that call.

Windows keeps every descendant in a job object and Linux makes the process the subreaper of its orphans, so
neither can lose one. macOS has neither: a process that ended leaves its children to `launchd`. There the call
finds the live members of the process groups this process holds: the group of every run it starts, which the
run's anchor leads and the child joins, held while the group has a member, so what the child starts in its group is found
whatever became of its parent, and so is a process this one started itself. A process that leaves its group
(one started detached, or a Maxon program's own child, which leads a group of its own) is found while this
process is its parent, and not once its parent has ended.

## Tests

<!-- test: process-descendants.a-detached-sleeper-is-listed-ended-and-named -->
<!-- process: own -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

function endsWithin(handle ProcessHandle) returns bool
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the process failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endsWithin'

function main() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"), deadline: childRunDeadlineMs)
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2), deadline: childRunDeadlineMs)
		config.arguments.push("30")
	#endif
	let armed = try Process.endDescendants() otherwise (unended) 'unended1'
		panic("the descendants did not end: {unended.text()}")
	end 'unended1'
	let handle = try config.runDetached() otherwise return 3
	let pid = handle.identity().pid
	let alive = not (try handle.hasEnded() otherwise panic("the end of the detached sleeper could not be asked"))
	let found = try Process.endDescendants() otherwise (unended) 'unended2'
		panic("the descendants did not end: {unended.text()}")
	end 'unended2'
	var listed = false
	var named = false
	for entry in found 'eachEntry'
		if entry.pid == pid 'ours'
			listed = true
			named = entry.name.toLower().startsWith("ping") or entry.name.equals("sleep")
		end 'ours'
	end 'eachEntry'
	let ended = endsWithin(handle)
	handle.close()
	print("armed={armed.count()} alive={alive} listed={listed} named={named} onlyOne={found.count() == 1} ended={ended}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
armed=0 alive=true listed=true named=true onlyOne=true ended=true
```

<!-- test: process-descendants.a-name-holding-a-newline-is-one-listed-descendant -->
<!-- process: own -->
<!-- unsupported-targets: x64-windows -->
A POSIX executable name may hold a newline, and the host reports that name as the process's name. The program
copies itself to a file named so, runs the copy detached and lists its descendants: the report has one entry,
and the newline is a `?` in its name.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

let CopyName = "nl\nself"

let ListedName = "nl?self"

let CopyScript = "cp \"$0\" \"$(printf 'nl\\nself')\""

let RemoveScript = "rm -f \"$(printf 'nl\\nself')\""

let ChildMode = "child"

function runShell(script String, exePath FilePath) returns ExitCode
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push(script.clone())
	argv.push("{exePath.path}")
	let result = try MxSubprocess.run(Executable.path(try FilePath.from("/bin/sh") otherwise return 2), arguments: argv, deadline: childRunDeadlineMs) otherwise return 3
	return try codeOfExit(result.status) as ExitCode otherwise panic("an exit past an exit code")
end 'runShell'

function endsWithin(handle ProcessHandle) returns bool
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the process failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endsWithin'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'asTheChild'
		sleep(EndsWithinMs as Milliseconds)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 2
	let armed = try Process.endDescendants() otherwise (unended) 'unended3'
		panic("the descendants did not end: {unended.text()}")
	end 'unended3'
	let copied = runShell(CopyScript, exePath: me)
	if copied != 0 'copyFailed'
		return 4
	end 'copyFailed'
	var config = Configuration.create(Executable.path(try FilePath.from("./{CopyName}") otherwise return 5), deadline: childRunDeadlineMs)
	config.arguments.push(ChildMode)
	let handle = try config.runDetached() otherwise return 6
	let pid = handle.identity().pid
	let found = try Process.endDescendants() otherwise (unended) 'unended4'
		panic("the descendants did not end: {unended.text()}")
	end 'unended4'
	let removed = runShell(RemoveScript, exePath: me)
	var named = false
	for entry in found 'eachEntry'
		if entry.pid == pid 'ours'
			named = entry.name.equals(ListedName)
		end 'ours'
	end 'eachEntry'
	let ended = endsWithin(handle)
	handle.close()
	print("armed={armed.count()} removed={removed} named={named} onlyOne={found.count() == 1} ended={ended}\n")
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
armed=0 removed=0 named=true onlyOne=true ended=true
```

<!-- test: process-descendants.a-waited-child-is-not-listed -->
<!-- process: own -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("exit")
		argv.push("0")
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 2)
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("exit 0")
	#endif
	let armed = try Process.endDescendants() otherwise (unended) 'unended5'
		panic("the descendants did not end: {unended.text()}")
	end 'unended5'
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 3
	let found = try Process.endDescendants() otherwise (unended) 'unended6'
		panic("the descendants did not end: {unended.text()}")
	end 'unended6'
	print("armed={armed.count()} ran={result.pid != 0} found={found.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
armed=0 ran=true found=0
```

<!-- test: process-descendants.a-child-that-has-signalled-is-a-descendant-until-it-ends -->
<!-- process: own -->
A child that says on a connection that it runs and only then lingers has signalled, not ended: it is still running
and still a descendant. `Process.endDescendants()` lists it and answers once it has ended. The test listens on the
loopback, port 0, and the child runs this program again to say `up` on it, which the test waits for on its own end
of the connection. The wait ends inside the runner's deadline, so a child that never says it runs fails the case at
that step and names it.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let SayMode = "say"

let SaidWithinMs = 8000 as SocketDeadlineMs

let SaidText = "up"

let SaidReadMost = 64

// say is the program the child runs to tell the test that it runs: one line on the connection, and it ends.
function say(port String) returns ExitCode
	let at = try NetworkPort.fromString(port) otherwise return 2
	var client = try TcpClient.connect("127.0.0.1", port: at, deadlineMs: SaidWithinMs) otherwise return 3
	_ = try client.send(SaidText) otherwise 'unsent'
		try client.close() otherwise ignore
		return 4
	end 'unsent'
	try client.close() otherwise return 5
	return 0
end 'say'

// saidUp accepts the child's connection and says whether the line on it is the one the child says.
function saidUp(mutates listener TcpListener) returns bool
	var said = try listener.accept() otherwise return false
	try said.setReadDeadline(SaidWithinMs) otherwise 'unread'
		try said.close() otherwise ignore
		return false
	end 'unread'
	let heard = try said.readSome(SaidReadMost) otherwise 'unheard'
		try said.close() otherwise ignore
		return false
	end 'unheard'
	try said.close() otherwise ignore
	return String.from(heard) == SaidText
end 'saidUp'

function main() returns ExitCode
	let mode = (try CommandLine.args().get(1) otherwise "").clone()
	if mode == SayMode then return say((try CommandLine.args().get(2) otherwise "").clone())
	let path = try Process.executablePath() otherwise return 2
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 3
	try listener.setAcceptDeadline(SaidWithinMs) otherwise panic("the listener takes a deadline")
	let port = listener.port()
	#if os(Windows)
		let area = try Directory.temporary() otherwise panic("the system names no directory of temporary files")
		let script = area.join("process-descendants-signalling-child-{Process.id()}.cmd")
		try File.writeText(script, content: "@echo off\r\n\"{path.path}\" {SayMode} {port}\r\nping -n 30 127.0.0.1 >nul\r\n") otherwise panic("the script cannot be written")
		var config = Configuration.create(Executable.name("cmd.exe"), deadline: childRunDeadlineMs)
		config.arguments.push("/d")
		config.arguments.push("/c")
		config.arguments.push(script.path.clone())
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sh") otherwise panic("/bin/sh is no path")), deadline: childRunDeadlineMs)
		config.arguments.push("-c")
		config.arguments.push("\"$0\" {SayMode} {port}; sleep 30")
		config.arguments.push(path.path.clone())
	#endif
	let armed = try Process.endDescendants() otherwise (unended) 'unended7'
		panic("the descendants did not end: {unended.text()}")
	end 'unended7'
	let handle = try config.runDetached() otherwise panic("the child did not start")
	let pid = handle.identity().pid
	if not saidUp(listener) then panic("the child did not say that it runs")
	try listener.close() otherwise ignore
	let aliveAtSignal = not (try handle.hasEnded() otherwise panic("the end of the child could not be asked"))
	let found = try Process.endDescendants() otherwise (unended) 'unended8'
		panic("the descendants did not end: {unended.text()}")
	end 'unended8'
	var listed = false
	for entry in found 'eachEntry'
		if entry.pid == pid 'ours'
			listed = true
		end 'ours'
	end 'eachEntry'
	let ended = try handle.hasEnded() otherwise panic("the end of the child could not be asked")
	handle.close()
	#if os(Windows)
		try File.delete(script) otherwise panic("the script cannot be deleted")
	#endif
	print("armed={armed.count()} aliveAtSignal={aliveAtSignal} listed={listed} ended={ended}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
armed=0 aliveAtSignal=true listed=true ended=true
```

<!-- test: process-descendants.an-ended-detached-child-is-not-listed -->
<!-- process: own -->
A detached child that has ended is not listed, whether or not it has been reaped yet: the program asks the handle its
detach gave until the child has ended, and then lists its descendants.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

function endedWithin(handle ProcessHandle) returns bool
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the child failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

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
	let armed = try Process.endDescendants() otherwise (unended) 'unended9'
		panic("the descendants did not end: {unended.text()}")
	end 'unended9'
	let child = try config.runDetached() otherwise return 3
	let ended = endedWithin(child)
	child.close()
	let found = try Process.endDescendants() otherwise (unended) 'unended10'
		panic("the descendants did not end: {unended.text()}")
	end 'unended10'
	print("armed={armed.count()} ended={ended} found={found.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
armed=0 ended=true found=0
```

<!-- test: process-descendants.an-orphaned-detached-grandchild-is-found -->
<!-- process: own -->
The program runs itself as a child. The child detaches a long sleeper, prints the identity of the handle its detach
gave and exits, so the sleeper outlives the only process that was its parent; the program asks about it and ends it
through that identity. Under Linux the sleeper is reparented to the
nearest subreaper, which is the process that asked to track its descendants; under Windows it stays in the
job the tracking created. Either way it is found, named and ended. On macOS a detached process leads a session
of its own and its parent has ended, so the call does not find it, and the program ends it by its own kill.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

let SleeperLabel = "sleeper="

function detachSleeper() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"), deadline: childRunDeadlineMs)
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2), deadline: childRunDeadlineMs)
		config.arguments.push("30")
	#endif
	let sleeper = try config.runDetached() otherwise return 3
	print("{SleeperLabel}{sleeper.identity()}\n")
	sleeper.close()
	return 0
end 'detachSleeper'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'asTheChild'
		return detachSleeper()
	end 'asTheChild'
	let armed = try Process.endDescendants() otherwise (unended) 'unended11'
		panic("the descendants did not end: {unended.text()}")
	end 'unended11'
	var argv = StringArray.create(0)
	argv.push("child")
	let me = try Process.executablePath() otherwise return 2
	let child = try MxSubprocess.run(Executable.path(me), arguments: argv, deadline: childRunDeadlineMs) otherwise return 3
	let sleeper = try ProcessIdentity.fromString(child.stdout.trim().replace(SleeperLabel, with: "")) otherwise return 4
	let alive = not (try sleeper.hasEnded() otherwise panic("the end of the sleeper could not be asked"))
	let found = try Process.endDescendants() otherwise (unended) 'unended12'
		panic("the descendants did not end: {unended.text()}")
	end 'unended12'
	var listed = false
	var named = false
	for entry in found 'eachEntry'
		if entry.pid == sleeper.pid 'ours'
			listed = true
			named = entry.name.toLower().startsWith("ping") or entry.name.equals("sleep")
		end 'ours'
	end 'eachEntry'
	if not listed then endLeft(sleeper)
	let ended = endsWithin(sleeper)
	print("armed={armed.count()} alive={alive} listed={listed} named={named} onlyOne={found.count() == 1} ended={ended}\n")
	return 0
end 'main'

function endsWithin(identity ProcessIdentity) returns bool
	let found = try identity.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the process failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endsWithin'

// endLeft ends a sleeper that the end of the descendants left, as macOS's leaves a process whose parent has ended, so that nothing
// outlives the case. A sleeper that another end has ended or is ending (the end of an attached run's tree reaches a member's detach
// on Windows and Linux) still opens while any process holds a handle of it, a scanner's or another program's, and its kill then
// finds it gone.
function endLeft(identity ProcessIdentity)
	let handle = try identity.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("the sleeper that was left could not be opened: {e}")
	end 'unopened'
	try handle.kill() otherwise (e) 'unkilled'
		if e != ProcessError.notFound then panic("the sleeper that was left refused its kill: {e}")
	end 'unkilled'
	handle.close()
end 'endLeft'
```
```exitcode
0
```
```stdout
armed=0 alive=true listed=true named=true onlyOne=true ended=true
```
```Stdout:arm64-macos
armed=0 alive=true listed=false named=false onlyOne=false ended=true
```

<!-- test: process-descendants.a-first-call-lists-everything-the-program-started-before-it -->
<!-- process: own -->
The program runs itself as a probe whose environment carries no armed token, the shape of a program run outside
the harness, or by it on Linux and Windows, where it ends the program's tree at its exit and arms nothing. The probe starts a detached sleeper, then runs itself as an orphaner that detaches a second sleeper
and exits. Only then does the probe call `Process.endDescendants()` for the first time: it lists the first
sleeper, which was started before the call, and the second, whose parent had ended before the call. On macOS the
second leads a session of its own and its parent has ended, so the call does not find it, and the probe ends it by
its own kill.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

let SleeperLabel = "sleeper="

let TrackVariable = "MAXON_TRACK_DESCENDANTS"

let UntrackedValue = "X"

let ProbeMode = "probe"

let OrphanerMode = "orphaner"

function startSleeper() returns ProcessHandle
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"), deadline: childRunDeadlineMs)
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise panic("/bin/sleep is a valid path")), deadline: childRunDeadlineMs)
		config.arguments.push("30")
	#endif
	return try config.runDetached() otherwise panic("the sleeper did not start")
end 'startSleeper'

function runAsOrphaner() returns ExitCode
	let sleeper = startSleeper()
	print("{SleeperLabel}{sleeper.identity()}\n")
	sleeper.close()
	return 0
end 'runAsOrphaner'

function runAsProbe() returns ExitCode
	let me = try Process.executablePath() otherwise return 2
	let direct = startSleeper()
	let directPid = direct.identity().pid
	var argv = StringArray.create(0)
	argv.push(OrphanerMode)
	let orphaner = try MxSubprocess.run(Executable.path(me), arguments: argv, deadline: childRunDeadlineMs) otherwise (e) 'unrun'
		direct.close()
		return 3
	end 'unrun'
	let orphan = try ProcessIdentity.fromString(orphaner.stdout.trim().replace(SleeperLabel, with: "")) otherwise (e) 'unparsed'
		direct.close()
		return 4
	end 'unparsed'
	let found = try Process.endDescendants() otherwise (unended) 'unended13'
		panic("the descendants did not end: {unended.text()}")
	end 'unended13'
	var listedDirect = false
	var listedOrphan = false
	for entry in found 'eachEntry'
		if entry.pid == directPid 'theDirectOne'
			listedDirect = true
		end 'theDirectOne'
		if entry.pid == orphan.pid 'theOrphan'
			listedOrphan = true
		end 'theOrphan'
	end 'eachEntry'
	if not listedDirect then try direct.kill() otherwise panic("the direct sleeper that was left refused its kill")
	if not listedOrphan then endLeft(orphan)
	let directEnded = waitEnded(try direct.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the direct sleeper failed"))
	direct.close()
	let orphanEnded = waitEnded(try orphan.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the orphan failed"))
	print("found={found.count()} direct={listedDirect} orphan={listedOrphan} ended={directEnded and orphanEnded}\n")
	return 0
end 'runAsProbe'

function waitEnded(found ProcessWait) returns bool
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'waitEnded'

// endLeft ends a sleeper that the end of the descendants left, as macOS's leaves a process whose parent has ended, so that nothing
// outlives the case. A sleeper that another end has ended or is ending (the end of an attached run's tree reaches a member's detach
// on Windows and Linux) still opens while any process holds a handle of it, a scanner's or another program's, and its kill then
// finds it gone.
function endLeft(identity ProcessIdentity)
	let handle = try identity.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("the sleeper that was left could not be opened: {e}")
	end 'unopened'
	try handle.kill() otherwise (e) 'unkilled'
		if e != ProcessError.notFound then panic("the sleeper that was left refused its kill: {e}")
	end 'unkilled'
	handle.close()
end 'endLeft'

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() > 1 'asAChild'
		let mode = args.get(1)
		return runAsOrphaner() if mode == OrphanerMode else runAsProbe()
	end 'asAChild'
	var overrides = EnvMap.create()
	overrides.upsert(TrackVariable, value: UntrackedValue)
	let me = try Process.executablePath() otherwise return 2
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments.push(ProbeMode)
	config.environment = Environment.inheritUpdating(overrides)
	let probe = try config.run() otherwise return 3
	print("exit={codeOfExit(probe.status)} {probe.stdout.trim()}\n")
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
exit=0 found=2 direct=true orphan=true ended=true
```
```Stdout:arm64-macos
exit=0 found=1 direct=true orphan=false ended=true
```

<!-- test: process-descendants.an-armed-case-that-leaves-a-sleeper-reports-it-in-a-framed-line -->
<!-- process: own -->
The program runs itself as a child with `MAXON_TRACK_DESCENDANTS=A<token>`, as the harness arms a case on macOS
and any program may arm one on every host. The child detaches a long sleeper, prints the identity of the handle its
detach gave, by which the program asks whether the sleeper has ended, and returns 0. Its exit gate finds the sleeper, ends it, and writes one framed line to its stderr naming it and
ending with a tab and the token the child was armed with; the exit code stays 0.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

let SleeperLabel = "sleeper="

let TrackVariable = "MAXON_TRACK_DESCENDANTS"

let ArmedValue = "A4242"

let ArmedToken = "4242"

let FramePrefix = "@@maxon-spec@@!"

let TokenSeparator = "\t"

typealias PidArray = Array with Pid

function endedWithin(identity ProcessIdentity) returns bool
	let found = try identity.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the sleeper failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

function detachSleeper() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"), deadline: childRunDeadlineMs)
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2), deadline: childRunDeadlineMs)
		config.arguments.push("30")
	#endif
	let sleeper = try config.runDetached() otherwise return 3
	print("{SleeperLabel}{sleeper.identity()}\n")
	sleeper.close()
	return 0
end 'detachSleeper'

function framedPids(text String) returns PidArray
	var found = PidArray.create(0)
	for line in text.split("\n") 'eachLine'
		if line.startsWith(FramePrefix) 'framed'
			let fields = line.replace(FramePrefix, with: "").split(" ")
			let digits = try fields.get(0) otherwise continue
			let pid = try int.fromString(digits) otherwise continue
			found.push(try pid as Pid otherwise panic("out of range"))
		end 'framed'
	end 'eachLine'
	return found
end 'framedPids'

function framedTokens(text String) returns StringArray
	var found = StringArray.create(0)
	for line in text.split("\n") 'eachLine'
		if line.startsWith(FramePrefix) 'framed'
			let fields = line.split(TokenSeparator)
			if fields.count() == 2 'carriesAToken'
				let token = fields.get(1)
				found.push(token.trim().clone())
			end 'carriesAToken'
		end 'framed'
	end 'eachLine'
	return found
end 'framedTokens'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'asTheChild'
		return detachSleeper()
	end 'asTheChild'
	var overrides = EnvMap.create()
	overrides.upsert(TrackVariable, value: ArmedValue)
	let me = try Process.executablePath() otherwise return 2
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments.push("child")
	config.environment = Environment.inheritUpdating(overrides)
	let child = try config.run() otherwise return 3
	let sleeper = try ProcessIdentity.fromString(child.stdout.trim().replace(SleeperLabel, with: "")) otherwise return 4
	let framed = framedPids(child.stderr)
	let tokens = framedTokens(child.stderr)
	var listed = false
	var tokened = false
	if tokens.count() == 1 'oneToken'
		let only = tokens.get(0)
		tokened = only == ArmedToken
	end 'oneToken'
	for pid in framed 'eachFrame'
		if pid == sleeper.pid 'ours'
			listed = true
		end 'ours'
	end 'eachFrame'
	let ended = endedWithin(sleeper)
	print("exit={codeOfExit(child.status)} framed={framed.count()} listed={listed} tokened={tokened} ended={ended}\n")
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
exit=0 framed=1 listed=true tokened=true ended=true
```

<!-- test: process-descendants.an-armed-case-that-panics-or-exits-on-macos-reports-its-sleeper-in-a-framed-line -->
<!-- process: own -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux -->
On macOS a process's tree is the process groups it holds, which nothing can find once it has exited, so an armed program
runs its exit gate however it ends: when it panics and when it calls `Process.exit`, as when `main` returns. The program
runs itself as a child with `MAXON_TRACK_DESCENDANTS=A<token>`, twice. The child detaches a long sleeper, which leads a session
of its own and is found while the child is its parent, and then panics, or exits with code 3. Its gate finds the sleeper,
ends it and writes one framed line naming it, with the token. The sleeper is detached because the gate names what a program
leaves running: the tree of an attached run, released or not, ends with the program, and the gate names none of it. A program
that a signal kills runs no gate, and what it held is left running: #660's
stated limit of macOS, where no exact tree outlives the process that holds it.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

let SleeperLifeMs = 30000

let ExitedCode = 3

let TrackVariable = "MAXON_TRACK_DESCENDANTS"

let ArmedValue = "A4242"

let ArmedToken = "4242"

let FramePrefix = "@@maxon-spec@@!"

let TokenSeparator = "\t"

let SleeperMode = "sleeper"

let PanickingMode = "panicking"

let ExitingMode = "exiting"

function argumentsFor(mode String) returns StringArray
	var argv = StringArray.create(0)
	argv.push(mode.clone())
	return argv
end 'argumentsFor'

// startSleeper is the child: it detaches a sleeper, prints its identity, and ends by a panic or by Process.exit. A detach is what a
// program leaves running: the tree of an attached run ends with the program, and the gate names none of it.
function startSleeper(me Executable, panics bool) returns ExitCode
	var config = Configuration.create(me.clone(), deadline: childRunDeadlineMs)
	config.arguments = argumentsFor(SleeperMode)
	let sleeper = try config.runDetached() otherwise return 2
	print("{sleeper.identity()}\n")
	sleeper.close()
	if panics then panic("the armed child panics with its sleeper running")
	Process.exit(ExitedCode)
end 'startSleeper'

// framedText is how many framed lines a standard error holds that end with the token, and whether one names the process of an id.
function framedText(text String, pid Pid) returns String
	var count = 0 as Count
	var named = false
	for line in text.split("\n") 'eachLine'
		if line.startsWith(FramePrefix) and line.endsWith("{TokenSeparator}{ArmedToken}") 'framed'
			count = try count + 1 otherwise panic("more frames than a count holds")
			let fields = line.replace(FramePrefix, with: "").split(" ")
			let digits = try fields.get(0) otherwise continue
			if digits == "{pid}" then named = true
		end 'framed'
	end 'eachLine'
	return "framed={count} named={named}"
end 'framedText'

function endedWithin(identity ProcessIdentity) returns bool
	let found = try identity.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the sleeper failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

function armedRun(me Executable, mode String) returns String
	var overrides = EnvMap.create()
	overrides.upsert(TrackVariable, value: ArmedValue)
	var config = Configuration.create(me.clone(), deadline: childRunDeadlineMs)
	config.arguments = argumentsFor(mode)
	config.environment = Environment.inheritUpdating(overrides)
	let child = try config.run() otherwise panic("the armed {mode} child's run threw")
	let sleeper = try ProcessIdentity.fromString(child.stdout.trim()) otherwise panic("the {mode} child printed no sleeper's identity: {child.stdout}")
	return "{mode}: exit={codeOfExit(child.status)} {framedText(child.stderr, pid: sleeper.pid)} ended={endedWithin(sleeper)}"
end 'armedRun'

function main() returns ExitCode
	let me = Executable.path(try Process.executablePath() otherwise return 2)
	let mode = (try CommandLine.args().get(1) otherwise "").clone()
	if mode == SleeperMode 'sleeper'
		sleep(SleeperLifeMs)
		return 0
	end 'sleeper'
	if mode == PanickingMode then return startSleeper(me, panics: true)
	if mode == ExitingMode then return startSleeper(me, panics: false)
	print("{armedRun(me, mode: PanickingMode)}\n")
	print("{armedRun(me, mode: ExitingMode)}\n")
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
panicking: exit=2 framed=1 named=true ended=true
exiting: exit=3 framed=1 named=true ended=true
```

<!-- test: process-descendants.an-armed-case-that-waits-for-its-child-reports-nothing -->
<!-- process: own -->
The armed child starts a short detached process and waits on the handle its detach gave until it has ended, so nothing is left to find at
its exit gate. It also reports the token it sees in its own environment: arming turned the first byte from `A`
into `D`.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

let TrackVariable = "MAXON_TRACK_DESCENDANTS"

let ArmedValue = "A4242"

let FramePrefix = "@@maxon-spec@@!"

function endedWithin(handle ProcessHandle) returns bool
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the short child failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

function waitForShortChild() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"), deadline: childRunDeadlineMs)
		config.arguments.push("-n")
		config.arguments.push("2")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2), deadline: childRunDeadlineMs)
		config.arguments.push("1")
	#endif
	let child = try config.runDetached() otherwise return 3
	let ended = endedWithin(child)
	child.close()
	let token = try Process.environmentVariable(TrackVariable) otherwise "unset"
	print("sawD={token.startsWith("D")} ended={ended}\n")
	return 0
end 'waitForShortChild'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'asTheChild'
		return waitForShortChild()
	end 'asTheChild'
	var overrides = EnvMap.create()
	overrides.upsert(TrackVariable, value: ArmedValue)
	let me = try Process.executablePath() otherwise return 2
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments.push("child")
	config.environment = Environment.inheritUpdating(overrides)
	let child = try config.run() otherwise return 3
	let framed = child.stderr.contains(FramePrefix)
	print("exit={codeOfExit(child.status)} childSaid={child.stdout.trim()} framed={framed}\n")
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
exit=0 childSaid=sawD=true ended=true framed=false
```

<!-- test: process-descendants.the-children-of-an-armed-case-do-not-arm -->
<!-- process: own -->
The armed child runs the program a second time, as a grandchild that inherits the token, and then detaches a sleeper
of its own. The grandchild detaches a sleeper and returns; its first byte reads `D`, so it does not arm and reports
nothing. The child's exit gate names the child's own detach, a process the child leaves running, in exactly one framed
line. It names none of the grandchild's sleeper: a member's detach stays in the tree of the child's own attached run on
Windows and Linux, which ends with the child, and on macOS that sleeper leads a session of its own and its parent has
ended, so the gate does not find it, and the parent ends it by its own kill.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let EndsWithinMs = 30000 as WaitDeadlineMs

let SleeperLabel = "sleeper="

let OwnLabel = "own="

let TrackVariable = "MAXON_TRACK_DESCENDANTS"

let ArmedValue = "A4242"

let FramePrefix = "@@maxon-spec@@!"

let ChildMode = "child"

let GrandchildMode = "grandchild"

typealias PidArray = Array with Pid

// sleeperDetached detaches a long sleeper and gives its identity.
function sleeperDetached() returns ProcessIdentity
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"), deadline: childRunDeadlineMs)
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise panic("the sleeper's path is no path")), deadline: childRunDeadlineMs)
		config.arguments.push("30")
	#endif
	let sleeper = try config.runDetached() otherwise panic("the sleeper did not start")
	let identity = sleeper.identity()
	sleeper.close()
	return identity
end 'sleeperDetached'

function runAsGrandchild() returns ExitCode
	let sleeper = sleeperDetached()
	let token = try Process.environmentVariable(TrackVariable) otherwise "unset"
	print("sawD={token.startsWith("D")}\n")
	print("{SleeperLabel}{sleeper}\n")
	return 0
end 'runAsGrandchild'

function framedPids(text String) returns PidArray
	var found = PidArray.create(0)
	for line in text.split("\n") 'eachLine'
		if line.startsWith(FramePrefix) 'framed'
			let fields = line.replace(FramePrefix, with: "").split(" ")
			let digits = try fields.get(0) otherwise continue
			let pid = try int.fromString(digits) otherwise continue
			found.push(try pid as Pid otherwise panic("out of range"))
		end 'framed'
	end 'eachLine'
	return found
end 'framedPids'

// runAsChild runs the grandchild in an attached run, then detaches a sleeper of its own, which its exit gate names.
function runAsChild() returns ExitCode
	let me = try Process.executablePath() otherwise return 2
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments.push(GrandchildMode)
	let grandchild = try config.run() otherwise return 3
	print("{grandchild.stdout.trim()}\n")
	print("grandchildFrames={framedPids(grandchild.stderr).count()}\n")
	let own = sleeperDetached()
	print("{OwnLabel}{own}\n")
	return 0
end 'runAsChild'

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() > 1 'asAChild'
		let mode = args.get(1)
		return runAsGrandchild() if mode == GrandchildMode else runAsChild()
	end 'asAChild'
	var overrides = EnvMap.create()
	overrides.upsert(TrackVariable, value: ArmedValue)
	let me = try Process.executablePath() otherwise return 2
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments.push(ChildMode)
	config.environment = Environment.inheritUpdating(overrides)
	let child = try config.run() otherwise return 3
	let sleeper = identityAfter(child.stdout, label: SleeperLabel)
	let own = identityAfter(child.stdout, label: OwnLabel)
	let framed = framedPids(child.stderr)
	let ownListed = framed.contains(own.pid)
	let sleeperListed = framed.contains(sleeper.pid)
	if not ownListed then endLeft(own)
	if not sleeperListed then endLeft(sleeper)
	let ended = endedWithin(own) and endedWithin(sleeper)
	let grandchildInert = child.stdout.contains("sawD=true") and child.stdout.contains("grandchildFrames=0")
	print("exit={codeOfExit(child.status)} framed={framed.count()} ownListed={ownListed} grandchildSleeperListed={sleeperListed} grandchildInert={grandchildInert} ended={ended}\n")
	return 0
end 'main'

// identityAfter is the identity that the child's line of a label names.
function identityAfter(text String, label String) returns ProcessIdentity
	var printed = ""
	for line in text.split("\n") 'eachLine'
		if line.startsWith(label) then printed = line.trim().replace(label, with: "")
	end 'eachLine'
	return try ProcessIdentity.fromString(printed) otherwise panic("the child named no {label} {text}")
end 'identityAfter'

function endedWithin(identity ProcessIdentity) returns bool
	let found = try identity.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the sleeper failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

// endLeft ends a sleeper that the end of the descendants left, as macOS's leaves a process whose parent has ended, so that nothing
// outlives the case. A sleeper that another end has ended or is ending (the end of an attached run's tree reaches a member's detach
// on Windows and Linux) still opens while any process holds a handle of it, a scanner's or another program's, and its kill then
// finds it gone.
function endLeft(identity ProcessIdentity)
	let handle = try identity.open() otherwise (e) 'unopened'
		if e == ProcessError.notFound then return
		panic("the sleeper that was left could not be opened: {e}")
	end 'unopened'
	try handle.kill() otherwise (e) 'unkilled'
		if e != ProcessError.notFound then panic("the sleeper that was left refused its kill: {e}")
	end 'unkilled'
	handle.close()
end 'endLeft'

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
exit=0 framed=1 ownListed=true grandchildSleeperListed=false grandchildInert=true ended=true
```

<!-- test: process-descendants.a-shell-that-is-forking-when-the-audit-finds-it-leaves-nothing-behind -->
<!-- process: own -->
<!-- unsupported-targets: x64-windows -->
A detached shell runs `sleep` as a command of its own, so the shell forks while the audit stops it. The
audit ends the shell and whatever the shell forked, whichever side of the stop the fork fell on: a second
audit right after each first one finds nothing, over a hundred shells started and audited back to back.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let Laps = 100

function main() returns ExitCode
	let armed = try Process.endDescendants() otherwise (unended) 'unended14'
		panic("the descendants did not end: {unended.text()}")
	end 'unended14'
	var foundShells = 0 as Count
	var missed = 0 as Count
	var lap = 0 as Count
	while lap < Laps 'laps'
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sh") otherwise return 2), deadline: childRunDeadlineMs)
		config.arguments.push("-c")
		config.arguments.push("sleep 60; true")
		let shell = try config.runDetached() otherwise return 3
		let ended15 = try Process.endDescendants() otherwise (unended) 'unended15'
			panic("the descendants did not end: {unended.text()}")
		end 'unended15'
		foundShells = try foundShells + ended15.count() otherwise panic("out of range")
		let ended16 = try Process.endDescendants() otherwise (unended) 'unended16'
			panic("the descendants did not end: {unended.text()}")
		end 'unended16'
		missed = try missed + ended16.count() otherwise panic("out of range")
		shell.close()
		lap = lap + 1
	end 'laps'
	print("armed={armed.count()} laps={lap} foundEveryShell={foundShells >= Laps} missed={missed}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
armed=0 laps=100 foundEveryShell=true missed=0
```

<!-- test: process-descendants.rejected-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
```maxon
function main() returns ExitCode
	let found = try Process.endDescendants() otherwise (unended) 'unended17'
		panic("the descendants did not end: {unended.text()}")
	end 'unended17'
	return 0 if found.count() == 0 else 1
end 'main'
```
```maxoncstderr
error E3104: specs/process-descendants/process-descendants.rejected-on-wasm.maxon:3:26: 'Process.endDescendants' lowers to the runtime entry 'rt.os.endDescendants', which has no wasm32-wasi implementation
error E3104: specs/process-descendants/process-descendants.rejected-on-wasm.maxon:4:48: 'unended.text' lowers to the runtime entry 'rt.os.processList', which has no wasm32-wasi implementation
```
