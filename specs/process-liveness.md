---
feature: process-liveness
status: stable
keywords: [process, ProcessHandle, Process.open, hasEnded, waitExit, pid, liveness]
category: system
---

# `ProcessHandle` — whether a process has ended

## Documentation

| Function | Meaning |
|---|---|
| `Process.open(pid Pid) returns ProcessHandle throws ProcessError` | opens the process that has the id `pid` now; throws `notFound` where no process has it |
| `ProcessHandle.hasEnded() returns bool throws ProcessError` | `false` while the process runs, `true` once it has ended, whether or not its parent has reaped it; it never waits |
| `ProcessHandle.waitExit(deadline WaitDeadline) returns ProcessWait throws ProcessError` | parks until the process has ended (`ended`) or the deadline has passed (`stillRunning`) |
| `ProcessHandle.close()` | lets go of the handle; the process is untouched |

A bare id cannot say whether a process has ended, because an id is used again once its process is gone: the question
is asked of the handle, which is the process it opened. A child the program starts is opened by its spawn
(`Configuration.runDetached()` gives its handle, `StreamingSubprocess.openProcess()` opens it), and a process the program
learns of as text by its `ProcessIdentity`. A `Pid` is `int(1 to 4294967295)`, since an id of Windows is an unsigned
32-bit number; Linux and macOS give none past 2147483647. Zero, a negative number and one past 4294967295 are no `Pid`, so a constant of one is refused where the program writes it (`E3005`), and a wider number that
comes from outside has to be narrowed, which fails there. A `Pid` that no process has, the largest included, opens as
`notFound`, never a range panic.
The runtime's floor of the open is the library-tier intrinsic `__Builtins.processOpen`, whose arity is pinned by a case
that compiles as a library-tier source (`<!-- tier: stdlib -->`).

Once a process has ended, it has let go of every handle, file descriptor and lock it held and of its working
directory, except those another process shares. It does not promise its executable file: that may still be held, on
Windows by its image section or by an antivirus scan.

## Tests

<!-- test: process-liveness.this-process-opens-and-has-not-ended -->
```maxon
function main() returns ExitCode
	let handle = try Process.open(Process.id()) otherwise return 2
	let ended = try handle.hasEnded() otherwise panic("the end of this process could not be asked")
	handle.close()
	if not ended 'running'
		return 3
	end 'running'
	return 1
end 'main'
```
```exitcode
3
```

<!-- test: process-liveness.no-process-has-id-zero -->
0 is no `Pid`: the call is refused where the program writes it.
```maxon
function main() returns ExitCode
	let handle = try Process.open(0) otherwise return 3
	handle.close()
	return 1
end 'main'
```
```maxoncstderr
error E3005: specs/process-liveness/process-liveness.no-process-has-id-zero.maxon:3:27: Value 0 is outside the range of 'Pid' (int(1 to 4294967295))
```

<!-- test: process-liveness.an-id-past-every-host-range-opens-no-process -->
A wider number from outside, here one past the 32-bit range whose low half is this process's id, narrows to no `Pid`, so no
open is asked of it. 2147483647 is past every id that Linux and macOS hand out, and their kill would read 4294967293 and the
largest `Pid` as groups; no id of Windows is odd. So none of the three opens a process.
```maxon
function isPid(word Count) returns bool
	_ = try word as Pid otherwise return false
	return true
end 'isPid'

function main() returns ExitCode
	let wide = 4294967296 + (Process.id() as Count)
	if isPid(wide) then return 1
	for pid in [2147483647 as Pid, 4294967293 as Pid, 4294967295 as Pid] 'each'
		let handle = try Process.open(pid) otherwise (e) 'none'
			if e != ProcessError.notFound then return 2
			continue 'each'
		end 'none'
		handle.close()
		return 4
	end 'each'
	return 3
end 'main'
```
```exitcode
3
```

<!-- test: process-liveness.a-negative-id-is-no-pid -->
A negative constant id has no `Pid` to be: the call is refused where the program writes it.
```maxon
function main() returns ExitCode
	let handle = try Process.open(0 - 1) otherwise return 3
	handle.close()
	return 1
end 'main'
```
```maxoncstderr
error E3005: specs/process-liveness/process-liveness.a-negative-id-is-no-pid.maxon:3:27: Value -1 is outside the range of 'Pid' (int(1 to 4294967295))
```

<!-- test: process-liveness.a-windows-id-off-the-granule-opens-no-process -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
```maxon
function main() returns ExitCode
	let pid = Process.id()
	for offset in 1 to 3 'offGranule'
		let handle = try Process.open(try pid + offset otherwise panic("out of range")) otherwise (e) 'none'
			if e != ProcessError.notFound then return 8
			continue 'offGranule'
		end 'none'
		handle.close()
		return offset
	end 'offGranule'
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: process-liveness.an-exited-child-still-held-has-ended -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
The handle is the child's own, opened from its spawn while the program holds the child, and names the process that reports
its own id; after the program has waited for the child, the handle answers that it has ended.
```maxon
function main() returns ExitCode
	var argv = StringArray.create(0)
	argv.push("-NoProfile")
	argv.push("-Command")
	argv.push("$PID")
	var child = try StreamingSubprocess.spawn(Executable.name("powershell"), arguments: argv) otherwise return 2
	let handle = try child.openProcess() otherwise panic("the child, which nothing has reaped, could not be opened")
	var output = try child.takeStdout() otherwise 'untaken'
		handle.close()
		return 4
	end 'untaken'
	let read = try output.readLine() otherwise 'unread'
		handle.close()
		return 4
	end 'unread'
	let printed = match read 'read'
		line(text) gives text.clone()
		ended gives ""
	end 'read'
	let pid = try Pid.fromString(printed.trim()) otherwise 'unparsed'
		handle.close()
		return 5
	end 'unparsed'
	if pid != handle.identity().pid 'another'
		handle.close()
		return 7
	end 'another'
	let status = try child.wait() otherwise 'unwaited'
		handle.close()
		return 6
	end 'unwaited'
	var answer = 3 as ExitCode
	if not status.isSuccess() 'failed'
		answer = 8
	end 'failed' else if not (try handle.hasEnded() otherwise panic("the end of the child could not be asked")) 'stillThere'
		answer = 9
	end 'stillThere'
	handle.close()
	child.release()
	return answer
end 'main'
```
```exitcode
3
```

<!-- test: process-liveness.a-reaped-childs-handle-has-ended -->
The handle is opened from the spawn while it holds the child unreaped; once the program has let the child go, its id may be
another process's, and the handle still asks about the child.
```maxon
let ChildEndsWithinMs = 30000 as WaitDeadlineMs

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
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 2
	let handle = try child.openProcess() otherwise panic("the child, which nothing has reaped, could not be opened")
	let status = try child.wait() otherwise 'unwaited'
		handle.close()
		return 6
	end 'unwaited'
	child.release()
	let waited = try handle.waitExit(WaitDeadline.within(ChildEndsWithinMs)) otherwise panic("the wait for the end of the child failed")
	let ended = try handle.hasEnded() otherwise panic("the end of the child could not be asked")
	handle.close()
	if not status.isSuccess() 'failed'
		return 8
	end 'failed'
	let waitEnded = match waited 'waited'
		ended(_) gives true
		stillRunning gives false
	end 'waited'
	if waitEnded and ended 'ended'
		return 3
	end 'ended'
	return 5
end 'main'
```
```exitcode
3
```

<!-- test: process-liveness.a-running-child-has-not-ended-until-it-does -->
The child reads its standard input until the program closes it, so it runs when the handle is opened, and it ends only after.
```maxon
let ChildEndsWithinMs = 30000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("findstr")
		var argv = StringArray.create(0)
		argv.push("x")
	#else
		let exe = Executable.path(try FilePath.from("/bin/cat") otherwise return 2)
		let argv = StringArray.create(0)
	#endif
	var child = try StreamingSubprocess.spawn(exe, arguments: argv) otherwise return 2
	let handle = try child.openProcess() otherwise panic("the child, which nothing has reaped, could not be opened")
	let runningAtStart = not (try handle.hasEnded() otherwise panic("the end of the child could not be asked"))
	child.closeStdin()
	let waited = try handle.waitExit(WaitDeadline.within(ChildEndsWithinMs)) otherwise panic("the wait for the end of the child failed")
	let endedAfter = try handle.hasEnded() otherwise panic("the end of the child could not be asked")
	handle.close()
	try child.wait() otherwise ignore
	child.release()
	let waitEnded = match waited 'waited'
		ended(_) gives true
		stillRunning gives false
	end 'waited'
	if not waitEnded or not endedAfter 'neverEnded'
		return 5
	end 'neverEnded'
	if runningAtStart 'running'
		return 3
	end 'running'
	return 4
end 'main'
```
```exitcode
3
```

<!-- test: process-liveness.a-detached-child-reads-ended-once-it-ends -->
A detached child is one this program does not wait for, and its detach gives its handle, opened while the child was the
program's own. It runs far longer than the program may, so the handle finds it running; the program ends it, and its handle
reads it ended, whether or not the child has been reaped yet.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

let ChildEndsWithinMs = 30000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		var config = Configuration.create(Executable.name("ping"), deadline: childRunDeadlineMs)
		config.arguments.push("-n")
		config.arguments.push("120")
		config.arguments.push("127.0.0.1")
	#else
		var config = Configuration.create(Executable.path(try FilePath.from("/bin/sleep") otherwise return 2), deadline: childRunDeadlineMs)
		config.arguments.push("120")
	#endif
	let handle = try config.runDetached() otherwise return 2
	let runningAtStart = not (try handle.hasEnded() otherwise panic("the end of the child could not be asked"))
	try handle.kill() otherwise panic("the child could not be ended")
	let waited = try handle.waitExit(WaitDeadline.within(ChildEndsWithinMs)) otherwise panic("the wait for the end of the child failed")
	let endedAfter = try handle.hasEnded() otherwise panic("the end of the child could not be asked")
	handle.close()
	let waitEnded = match waited 'waited'
		ended(_) gives true
		stillRunning gives false
	end 'waited'
	if not waitEnded or not endedAfter 'neverEnded'
		return 5
	end 'neverEnded'
	if runningAtStart 'running'
		return 3
	end 'running'
	return 4
end 'main'
```
```exitcode
3
```

<!-- test: process-liveness.a-program-alias-named-like-the-runtimes-parameter-changes-nothing -->
The id is converted to the runtime entry's parameter type as the runtime file declares it, range included. A
program that declares a narrower alias of the same name does not narrow the check on its pid.
```maxon
typealias ProbeWord = int(0 to 10)

function main() returns ExitCode
	let small = 7 as ProbeWord
	let handle = try Process.open(Process.id()) otherwise return 1
	let ended = try handle.hasEnded() otherwise panic("the end of this process could not be asked")
	handle.close()
	if not ended 'running'
		return (small - 4) as ExitCode
	end 'running'
	return 1
end 'main'
```
```exitcode
3
```

<!-- test: process-liveness.a-program-type-named-like-the-runtimes-parameter-changes-nothing -->
The same for a program TYPE of that name: the call site writes no cast, so it earns no cast diagnostic.
```maxon
typealias Tally = int(0 to 100)

type ProbeWord
	export let count as Tally

	static function create() returns ProbeWord
		return ProbeWord{count: 3}
	end 'create'
end 'ProbeWord'

function main() returns ExitCode
	let probe = ProbeWord.create()
	let handle = try Process.open(Process.id()) otherwise return 1
	let ended = try handle.hasEnded() otherwise panic("the end of this process could not be asked")
	handle.close()
	if not ended 'running'
		return probe.count as ExitCode
	end 'running'
	return 1
end 'main'
```
```exitcode
3
```

<!-- test: process-liveness.an-unsigned-id-past-every-host-range-opens-no-process -->
An unsigned id past the largest `Pid` is no id: a constant one is refused where the program writes it, the first past the
range and the largest word alike.
```maxon
function main() returns ExitCode
	print("{4294967296 as Pid} {u64.max as Pid}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/process-liveness/process-liveness.an-unsigned-id-past-every-host-range-opens-no-process.maxon:3:21: Value 4294967296 is outside the range of 'Pid' (int(1 to 4294967295))
error E3005: specs/process-liveness/process-liveness.an-unsigned-id-past-every-host-range-opens-no-process.maxon:3:38: Value 18446744073709551615 is outside the range of 'Pid' (int(1 to 4294967295))
```

<!-- test: process-liveness.a-pid-runs-from-1-to-4294967295 -->
```maxon
function main() returns ExitCode
	print("{1 as Pid} {4294967295 as Pid}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 4294967295
```

<!-- test: process-liveness.arity-checked -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	if __Builtins.processOpen() == 0 'opened'
		return 1
	end 'opened'
	return 0
end 'main'
```
```maxoncstderr
error E3036: specs/process-liveness/process-liveness.arity-checked.maxon:3:16: '__Builtins.processOpen' expects 3 argument(s) but 0 were provided
```
