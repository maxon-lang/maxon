---
feature: debuggee-continue-process
status: experimental
keywords: [debuggee, continueProcess, signalProcess, SIGCONT, process signal]
category: system
---

# Continuing a process

## Documentation

`continueProcess(process)` sends SIGCONT to a process, with the signal number of the host it runs on, and answers
whether the kernel delivered it: `true` when it did, `false` when it refused, as it does for an id that no process
has. It sends through `signalProcess`, so the answer is the one `signalProcess` gives.

`stopProcess(process)` sends SIGSTOP the same way, with the signal number of the host it runs on, and answers the
same: `true` when the kernel delivered it, `false` when it refused. A process it stopped runs again once
`continueProcess` is sent to it.

The process is named by its bare id, which names it only while the program holds it (itself, a child it has not
waited for): once a process has ended and been reaped, its id may be another process's.

Only Linux and macOS have POSIX signals. On Windows and wasm32-wasi a call panics.

## Tests

<!-- test: a-continue-answers-true-for-a-live-process-and-false-for-an-id-no-process-has -->
<!-- unsupported-targets: x64-windows -->
The program continues itself, which is running, and then an id past every host's limit of ids, which no process has.
Windows and wasm32-wasi are excluded because they have no POSIX signals to send, so the call panics there.

```maxon
// The largest id a POSIX pid_t holds, past every host's limit of ids: Linux's 2^22 and macOS's 99999.
let NoProcessId = 2147483647 as DebuggeeProcessId

function main() returns ExitCode
	print("running {continueProcess(Process.id() as DebuggeeProcessId)}\n")
	print("no process {continueProcess(NoProcessId)}\n")
	return 0
end 'main'
```
```stdout
running true
no process false
```
```exitcode
0
```

<!-- test: a-stop-answers-true-for-a-live-child-and-false-for-an-id-no-process-has -->
<!-- unsupported-targets: x64-windows -->
The program spawns a child that waits on its stdin and, while it holds the child, stops it and continues it, then
closes its stdin so it ends, waits for it and releases it. A stop sent to an id past every host's limit of ids, which
no process has, is refused. Stopping the program itself would stop the test. Windows and wasm32-wasi are excluded
because they have no POSIX signals to send, so the call panics there; wasm32-wasi also cannot spawn the child.

```maxon
// The largest id a POSIX pid_t holds, past every host's limit of ids: Linux's 2^22 and macOS's 99999.
let NoProcessId = 2147483647 as DebuggeeProcessId

function main() returns ExitCode
	let cat = try FilePath.from("/bin/cat") otherwise panic("/bin/cat is a spellable path")
	var child = try StreamingSubprocess.spawn(Executable.path(cat), arguments: StringArray.create(0)) otherwise panic("the child could not be spawned")
	let id = try child.processId() otherwise panic("the child has no process id")
	print("stopped {stopProcess(id as DebuggeeProcessId)}\n")
	print("continued {continueProcess(id as DebuggeeProcessId)}\n")
	child.closeStdin()
	let status = try child.wait() otherwise panic("the child could not be waited for")
	print("exited {codeOfExit(status)}\n")
	child.release()
	print("no process {stopProcess(NoProcessId)}\n")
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
stopped true
continued true
exited 0
no process false
```
```exitcode
0
```
