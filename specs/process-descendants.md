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
finds the live members of the process groups this process holds: every child it starts leads a group of its
own, which the process holds while the group has a member, so what the child starts in its group is found
whatever became of its parent, and so is a process this one started itself. A process that leaves its group
(one started detached, or a Maxon program's own child, which leads a group of its own) is found while this
process is its parent, and not once its parent has ended.

## Tests

<!-- test: process-descendants.a-detached-sleeper-is-listed-ended-and-named -->
<!-- process: own -->
```maxon
let EndsWithinMs = 30000

function endsWithin(handle ProcessHandle) returns bool
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the process failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endsWithin'

function main() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"))
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2))
		config.arguments.push("30")
	#endif
	let armed = try Process.endDescendants() otherwise panic("the descendants did not end")
	let pid = try config.runDetached() otherwise return 3
	let handle = try Process.open(pid) otherwise panic("the detached sleeper {pid} had ended before it was opened")
	let alive = not (try handle.hasEnded() otherwise panic("the end of the detached sleeper could not be asked"))
	let found = try Process.endDescendants() otherwise panic("the descendants did not end")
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
let EndsWithinMs = 30000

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
	let result = try MxSubprocess.run(Executable.path(try FilePath.from("/bin/sh") otherwise return 2), arguments: argv) otherwise return 3
	return result.status.code() as ExitCode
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
		sleep(EndsWithinMs)
		return 0
	end 'asTheChild'
	let me = try Process.executablePath() otherwise return 2
	let armed = try Process.endDescendants() otherwise panic("the descendants did not end")
	let copied = runShell(CopyScript, exePath: me)
	if copied != 0 'copyFailed'
		return 4
	end 'copyFailed'
	var config = Configuration.create(Executable.path(try FilePath.from("./{CopyName}") otherwise return 5))
	config.arguments.push(ChildMode)
	let pid = try config.runDetached() otherwise return 6
	let handle = try Process.open(pid) otherwise panic("the detached copy {pid} had ended before it was opened")
	let found = try Process.endDescendants() otherwise panic("the descendants did not end")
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
	let armed = try Process.endDescendants() otherwise panic("the descendants did not end")
	let result = try MxSubprocess.run(exe, arguments: argv) otherwise return 3
	let found = try Process.endDescendants() otherwise panic("the descendants did not end")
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
A child that removes a flag file and only then lingers has signalled, not ended: it is still running and still
a descendant. `Process.endDescendants()` lists it and answers once it has ended.
```maxon
let FlagName = "process-descendants-signalled-child.flag"

function main() returns ExitCode
	let flag = try FilePath.from(FlagName) otherwise return 2
	try File.writeText(flag, content: "go") otherwise return 3
	#if os(Windows)
		var config = Configuration.create(Executable.name("cmd"))
		config.arguments.push("/c")
		config.arguments.push("del")
		config.arguments.push(FlagName)
		config.arguments.push("&")
		config.arguments.push("ping")
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
		config.arguments.push(">nul")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sh") otherwise return 4))
		config.arguments.push("-c")
		config.arguments.push("rm -f {FlagName}; sleep 30")
	#endif
	let armed = try Process.endDescendants() otherwise panic("the descendants did not end")
	let pid = try config.runDetached() otherwise return 5
	let handle = try Process.open(pid) otherwise panic("the child {pid} had ended before it was opened")
	while File.exists(flag) 'childRemovesFlag'
		sleep(20)
	end 'childRemovesFlag'
	let aliveAtSignal = not (try handle.hasEnded() otherwise panic("the end of the child could not be asked"))
	let found = try Process.endDescendants() otherwise panic("the descendants did not end")
	var listed = false
	for entry in found 'eachEntry'
		if entry.pid == pid 'ours'
			listed = true
		end 'ours'
	end 'eachEntry'
	let ended = try handle.hasEnded() otherwise panic("the end of the child could not be asked")
	handle.close()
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
A detached child nobody waits for stays an entry of the process table once it ends, so it is a zombie under
POSIX. It has ended all the same, and it is not listed.
```maxon
let EndsWithinMs = 30000

function endedWithin(pid Pid) returns bool
	let handle = try Process.open(pid) otherwise (e) 'unopened'
		if e != ProcessError.notFound then panic("the child {pid} could not be opened")
		return true
	end 'unopened'
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the child failed")
	handle.close()
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

function main() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("cmd"))
		config.arguments.push("/c")
		config.arguments.push("exit")
		config.arguments.push("0")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sh") otherwise return 2))
		config.arguments.push("-c")
		config.arguments.push("exit 0")
	#endif
	let armed = try Process.endDescendants() otherwise panic("the descendants did not end")
	let pid = try config.runDetached() otherwise return 3
	let ended = endedWithin(pid)
	let found = try Process.endDescendants() otherwise panic("the descendants did not end")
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
The program runs itself as a child. The child detaches a long sleeper, names its id on stdout and exits, so
the sleeper outlives the only process that was its parent. Under Linux the sleeper is reparented to the
nearest subreaper, which is the process that asked to track its descendants; under Windows it stays in the
job the tracking created. Either way it is found, named and ended. On macOS a detached process leads a session
of its own and its parent has ended, so the call does not find it, and the program ends it by its own kill.
```maxon
let EndsWithinMs = 30000

let SleeperLabel = "sleeper="

function detachSleeper() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"))
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2))
		config.arguments.push("30")
	#endif
	let pid = try config.runDetached() otherwise return 3
	print("{SleeperLabel}{pid}\n")
	return 0
end 'detachSleeper'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'asTheChild'
		return detachSleeper()
	end 'asTheChild'
	let armed = try Process.endDescendants() otherwise panic("the descendants did not end")
	var argv = StringArray.create(0)
	argv.push("child")
	let me = try Process.executablePath() otherwise return 2
	let child = try MxSubprocess.run(Executable.path(me), arguments: argv) otherwise return 3
	let text = child.stdout.trim().replace(SleeperLabel, with: "")
	let parsed = try int.fromString(text) otherwise return 4
	let sleeper = try parsed as Pid otherwise panic("out of range")
	let handle = try Process.open(sleeper) otherwise panic("the sleeper {sleeper} had ended before it was opened")
	let alive = not (try handle.hasEnded() otherwise panic("the end of the sleeper could not be asked"))
	let found = try Process.endDescendants() otherwise panic("the descendants did not end")
	var listed = false
	var named = false
	for entry in found 'eachEntry'
		if entry.pid == sleeper 'ours'
			listed = true
			named = entry.name.toLower().startsWith("ping") or entry.name.equals("sleep")
		end 'ours'
	end 'eachEntry'
	if not listed then endLeft(handle)
	let ended = endsWithin(handle)
	handle.close()
	print("armed={armed.count()} alive={alive} listed={listed} named={named} onlyOne={found.count() == 1} ended={ended}\n")
	return 0
end 'main'

function endsWithin(handle ProcessHandle) returns bool
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the process failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endsWithin'

// endLeft ends a sleeper that the end of the descendants left, as macOS's leaves a process whose parent has ended, and waits for
// it, so that nothing outlives the case.
function endLeft(handle ProcessHandle)
	try handle.kill() otherwise panic("the sleeper that was left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the sleeper that was left was not waited for")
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
let EndsWithinMs = 30000

let SleeperLabel = "sleeper="

let TrackVariable = "MAXON_TRACK_DESCENDANTS"

let UntrackedValue = "X"

let ProbeMode = "probe"

let OrphanerMode = "orphaner"

function startSleeper() returns Pid
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"))
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise panic("/bin/sleep is a valid path")))
		config.arguments.push("30")
	#endif
	return try config.runDetached() otherwise panic("the sleeper did not start")
end 'startSleeper'

function runAsOrphaner() returns ExitCode
	print("{SleeperLabel}{startSleeper()}\n")
	return 0
end 'runAsOrphaner'

function runAsProbe() returns ExitCode
	let me = try Process.executablePath() otherwise return 2
	let direct = startSleeper()
	let directHandle = try Process.open(direct) otherwise panic("the sleeper {direct} had ended before it was opened")
	var argv = StringArray.create(0)
	argv.push(OrphanerMode)
	let orphaner = try MxSubprocess.run(Executable.path(me), arguments: argv) otherwise (e) 'unrun'
		directHandle.close()
		return 3
	end 'unrun'
	let parsed = try int.fromString(orphaner.stdout.trim().replace(SleeperLabel, with: "")) otherwise (e) 'unparsed'
		directHandle.close()
		return 4
	end 'unparsed'
	let orphan = try parsed as Pid otherwise panic("out of range")
	let orphanHandle = try Process.open(orphan) otherwise panic("the orphaned sleeper {orphan} had ended before it was opened")
	let found = try Process.endDescendants() otherwise panic("the descendants did not end")
	var listedDirect = false
	var listedOrphan = false
	for entry in found 'eachEntry'
		if entry.pid == direct 'theDirectOne'
			listedDirect = true
		end 'theDirectOne'
		if entry.pid == orphan 'theOrphan'
			listedOrphan = true
		end 'theOrphan'
	end 'eachEntry'
	if not listedDirect then endLeft(directHandle)
	if not listedOrphan then endLeft(orphanHandle)
	let directEnded = endsWithin(directHandle)
	let orphanEnded = endsWithin(orphanHandle)
	directHandle.close()
	orphanHandle.close()
	print("found={found.count()} direct={listedDirect} orphan={listedOrphan} ended={directEnded and orphanEnded}\n")
	return 0
end 'runAsProbe'

function endsWithin(handle ProcessHandle) returns bool
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the process failed")
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endsWithin'

// endLeft ends a sleeper that the end of the descendants left, as macOS's leaves a process whose parent has ended, and waits for
// it, so that nothing outlives the case.
function endLeft(handle ProcessHandle)
	try handle.kill() otherwise panic("the sleeper that was left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the sleeper that was left was not waited for")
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
	var config = Configuration.create(Executable.path(me))
	config.arguments.push(ProbeMode)
	config.environment = Environment.inheritUpdating(overrides)
	let probe = try config.run() otherwise return 3
	print("exit={probe.status.code()} {probe.stdout.trim()}\n")
	return 0
end 'main'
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
and any program may arm one on every host. The child detaches a long sleeper and returns 0. Its exit gate finds the sleeper, ends it, and writes one framed line to its stderr naming it and
ending with a tab and the token the child was armed with; the exit code stays 0.
```maxon
let EndsWithinMs = 30000

let SleeperLabel = "sleeper="

let TrackVariable = "MAXON_TRACK_DESCENDANTS"

let ArmedValue = "A4242"

let ArmedToken = "4242"

let FramePrefix = "@@maxon-spec@@!"

let TokenSeparator = "\t"

typealias PidArray = Array with Pid

function endedWithin(pid Pid) returns bool
	let handle = try Process.open(pid) otherwise (e) 'unopened'
		if e != ProcessError.notFound then panic("the sleeper {pid} could not be opened")
		return true
	end 'unopened'
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the sleeper failed")
	handle.close()
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

function detachSleeper() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"))
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2))
		config.arguments.push("30")
	#endif
	let pid = try config.runDetached() otherwise return 3
	print("{SleeperLabel}{pid}\n")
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
	var config = Configuration.create(Executable.path(me))
	config.arguments.push("child")
	config.environment = Environment.inheritUpdating(overrides)
	let child = try config.run() otherwise return 3
	let sleeper = try int.fromString(child.stdout.trim().replace(SleeperLabel, with: "")) otherwise return 4
	let framed = framedPids(child.stderr)
	let tokens = framedTokens(child.stderr)
	var listed = false
	var tokened = false
	if tokens.count() == 1 'oneToken'
		let only = tokens.get(0)
		tokened = only == ArmedToken
	end 'oneToken'
	for pid in framed 'eachFrame'
		if pid == (try sleeper as Pid otherwise panic("out of range")) 'ours'
			listed = true
		end 'ours'
	end 'eachFrame'
	let ended = endedWithin(try sleeper as Pid otherwise panic("out of range"))
	print("exit={child.status.code()} framed={framed.count()} listed={listed} tokened={tokened} ended={ended}\n")
	return 0
end 'main'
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
runs itself as a child with `MAXON_TRACK_DESCENDANTS=A<token>`, twice. The child starts a long sleeper, which leads a group
the child holds, lets go of it, and then panics, or exits with code 3. Its gate finds the sleeper, ends it and writes one
framed line naming it, with the token. A program that a signal kills runs no gate, and what it held is left running: #660's
stated limit of macOS, where no exact tree outlives the process that holds it.
```maxon
let EndsWithinMs = 30000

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

// startSleeper is the child: it starts a sleeper, prints its id, lets go of it, and ends by a panic or by Process.exit.
function startSleeper(me Executable, panics bool) returns ExitCode
	var sleeper = try StreamingSubprocess.spawn(me.clone(), arguments: argumentsFor(SleeperMode)) otherwise return 2
	let pid = try sleeper.processId() otherwise return 3
	sleeper.release()
	print("{pid}\n")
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

function endedWithin(pid Pid) returns bool
	let handle = try Process.open(pid) otherwise (e) 'unopened'
		if e != ProcessError.notFound then panic("the sleeper {pid} could not be opened")
		return true
	end 'unopened'
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the sleeper failed")
	handle.close()
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

function armedRun(me Executable, mode String) returns String
	var overrides = EnvMap.create()
	overrides.upsert(TrackVariable, value: ArmedValue)
	var config = Configuration.create(me.clone())
	config.arguments = argumentsFor(mode)
	config.environment = Environment.inheritUpdating(overrides)
	let child = try config.run() otherwise panic("the armed {mode} child's run threw")
	let pid = try Pid.fromString(child.stdout.trim()) otherwise panic("the {mode} child printed no sleeper's id: {child.stdout}")
	return "{mode}: exit={child.status.code()} {framedText(child.stderr, pid: pid)} ended={endedWithin(pid)}"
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
The armed child starts a short detached process and polls it until it has ended, so nothing is left to find at
its exit gate. It also reports the token it sees in its own environment: arming turned the first byte from `A`
into `D`.
```maxon
let EndsWithinMs = 30000

let TrackVariable = "MAXON_TRACK_DESCENDANTS"

let ArmedValue = "A4242"

let FramePrefix = "@@maxon-spec@@!"

function endedWithin(pid Pid) returns bool
	let handle = try Process.open(pid) otherwise (e) 'unopened'
		if e != ProcessError.notFound then panic("the short child {pid} could not be opened")
		return true
	end 'unopened'
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the short child failed")
	handle.close()
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

function waitForShortChild() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"))
		config.arguments.push("-n")
		config.arguments.push("2")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2))
		config.arguments.push("1")
	#endif
	let pid = try config.runDetached() otherwise return 3
	let ended = endedWithin(pid)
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
	var config = Configuration.create(Executable.path(me))
	config.arguments.push("child")
	config.environment = Environment.inheritUpdating(overrides)
	let child = try config.run() otherwise return 3
	let framed = child.stderr.contains(FramePrefix)
	print("exit={child.status.code()} childSaid={child.stdout.trim()} framed={framed}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
exit=0 childSaid=sawD=true ended=true framed=false
```

<!-- test: process-descendants.the-children-of-an-armed-case-do-not-arm -->
<!-- process: own -->
The armed child runs the program a second time, as a grandchild that inherits the token. The grandchild leaves a
sleeper and returns; its first byte reads `D`, so it does not arm and reports nothing. Only the child's exit
gate finds the sleeper, so exactly one framed line reaches the parent. On macOS the sleeper leads a session of its
own and its parent has ended, so the child's exit gate does not find it either, and the parent ends it by its own
kill.
```maxon
let EndsWithinMs = 30000

let SleeperLabel = "sleeper="

let TrackVariable = "MAXON_TRACK_DESCENDANTS"

let ArmedValue = "A4242"

let FramePrefix = "@@maxon-spec@@!"

let ChildMode = "child"

let GrandchildMode = "grandchild"

typealias PidArray = Array with Pid

function detachSleeper() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"))
		config.arguments.push("-n")
		config.arguments.push("30")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2))
		config.arguments.push("30")
	#endif
	let pid = try config.runDetached() otherwise return 3
	let token = try Process.environmentVariable(TrackVariable) otherwise "unset"
	print("sawD={token.startsWith("D")}\n")
	print("{SleeperLabel}{pid}\n")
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

function runAsChild() returns ExitCode
	let me = try Process.executablePath() otherwise return 2
	var config = Configuration.create(Executable.path(me))
	config.arguments.push(GrandchildMode)
	let grandchild = try config.run() otherwise return 3
	print("{grandchild.stdout.trim()}\n")
	print("grandchildFrames={framedPids(grandchild.stderr).count()}\n")
	return 0
end 'runAsChild'

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() > 1 'asAChild'
		let mode = args.get(1)
		return detachSleeper() if mode == GrandchildMode else runAsChild()
	end 'asAChild'
	var overrides = EnvMap.create()
	overrides.upsert(TrackVariable, value: ArmedValue)
	let me = try Process.executablePath() otherwise return 2
	var config = Configuration.create(Executable.path(me))
	config.arguments.push(ChildMode)
	config.environment = Environment.inheritUpdating(overrides)
	let child = try config.run() otherwise return 3
	var sleeper = 0 as Pid
	for line in child.stdout.split("\n") 'eachLine'
		if line.startsWith(SleeperLabel) 'theSleeper'
			let parsed = try int.fromString(line.trim().replace(SleeperLabel, with: "")) otherwise return 4
			sleeper = try parsed as Pid otherwise panic("out of range")
		end 'theSleeper'
	end 'eachLine'
	let framed = framedPids(child.stderr)
	var listed = false
	for pid in framed 'eachFrame'
		if pid == sleeper 'ours'
			listed = true
		end 'ours'
	end 'eachFrame'
	if sleeper == 0 then panic("the child named no sleeper")
	if not listed then endLeft(sleeper)
	let ended = endedWithin(sleeper)
	let grandchildInert = child.stdout.contains("sawD=true") and child.stdout.contains("grandchildFrames=0")
	print("exit={child.status.code()} framed={framed.count()} listed={listed} grandchildInert={grandchildInert} ended={ended}\n")
	return 0
end 'main'

function endedWithin(pid Pid) returns bool
	let handle = try Process.open(pid) otherwise (e) 'unopened'
		if e != ProcessError.notFound then panic("the sleeper {pid} could not be opened")
		return true
	end 'unopened'
	let found = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the wait for the end of the sleeper failed")
	handle.close()
	return match found 'found'
		ended gives true
		stillRunning gives false
	end 'found'
end 'endedWithin'

// endLeft ends a sleeper that the end of the descendants left, as macOS's leaves a process whose parent has ended, and waits for
// it, so that nothing outlives the case.
function endLeft(pid Pid)
	let handle = try Process.open(pid) otherwise return
	try handle.kill() otherwise panic("the sleeper that was left refused its kill")
	_ = try handle.waitExit(WaitDeadline.within(EndsWithinMs)) otherwise panic("the sleeper that was left was not waited for")
	handle.close()
end 'endLeft'
```
```exitcode
0
```
```stdout
exit=0 framed=1 listed=true grandchildInert=true ended=true
```
```Stdout:arm64-macos
exit=0 framed=0 listed=false grandchildInert=true ended=true
```

<!-- test: process-descendants.a-shell-that-is-forking-when-the-audit-finds-it-leaves-nothing-behind -->
<!-- process: own -->
<!-- unsupported-targets: x64-windows -->
A detached shell runs `sleep` as a command of its own, so the shell forks while the audit stops it. The
audit ends the shell and whatever the shell forked, whichever side of the stop the fork fell on: a second
audit right after each first one finds nothing, over a hundred shells started and audited back to back.
```maxon
let Laps = 100

function main() returns ExitCode
	let armed = try Process.endDescendants() otherwise panic("the descendants did not end")
	var foundShells = 0 as Count
	var missed = 0 as Count
	var lap = 0 as Count
	while lap < Laps 'laps'
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sh") otherwise return 2))
		config.arguments.push("-c")
		config.arguments.push("sleep 60; true")
		_ = try config.runDetached() otherwise return 3
		foundShells = try foundShells + (try Process.endDescendants() otherwise panic("the descendants did not end")).count() otherwise panic("out of range")
		missed = try missed + (try Process.endDescendants() otherwise panic("the descendants did not end")).count() otherwise panic("out of range")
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
<!-- positions: moved -->
<!-- skip: runs on wasm32-wasi alone, which is no target of this compiler: the target returns in a later release -->
```maxon
function main() returns ExitCode
	let found = try Process.endDescendants() otherwise panic("the descendants did not end")
	return 0 if found.count() == 0 else 1
end 'main'
```
```maxoncstderr
error E3104: <fragment>:3:26: 'Process.endDescendants' lowers to the runtime entry '__proc_end_descendants_text', which has no wasm32-wasi implementation
```
