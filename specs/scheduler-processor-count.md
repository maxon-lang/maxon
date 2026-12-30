---
feature: scheduler-processor-count
status: stable
keywords: [runtime, processorCount, scheduler, parallelism, MAXON_MAX_PROCS, services, green-threads]
category: concurrency
---

# `Scheduler.processorCount()` — how many processors services run on

## Documentation

`Scheduler.processorCount()` answers the number of processors the green-thread scheduler runs services on:
the processors available to the process (its affinity mask, and on Linux no more than the CPU quota of its
control group), or the count `MAXON_MAX_PROCS` sets. Like Go's `GOMAXPROCS`, a set count is taken exactly
whether it is below the machine's count or above it. A value that is not a decimal fitting a positive 32-bit
signed integer — `0`, a non-number, or a number above 2147483647 — is ignored, and the default applies, as
Go's `schedinit` ignores a `GOMAXPROCS` it cannot parse as a positive `int32`. It is the number a program
sizes a pool of services by.

### The answer never depends on what the program has already started

The scheduler resolves its processor count once, before `main` runs. Asking is itself a use of the
scheduler, so a program that asks has it installed and resolved whether or not it ever spawns anything —
the answer is never 0, and a count read before the first `spawn` is the count every later service runs on.

### Targets

It is a scheduler query, and `wasm32-wasi` has no green-thread scheduler, so the call is refused there with
`E3104`.

## Tests

<!-- test: scheduler-processor-count.the-machine-count-by-default -->
With no `MAXON_MAX_PROCS` in the environment the scheduler builds one processor for each that the process may
use, and a program that spawns nothing is told that. A CPU quota, which a program cannot read, may make them fewer
than the machine's, so the case holds the bound; `tests/runtime` holds the exact count
(`the-default-count-of-processors-is-what-the-process-may-use`). The program takes the variable out of its own
environment and re-executes itself, so the run that asks has none whatever the runner's environment holds.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child() returns ExitCode
	if Scheduler.processorCount() <= Scheduler.machineCpuCount() 'withinMachine'
		return 3
	end 'withinMachine'
	return 1
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	try Process.removeEnvironmentVariable("MAXON_MAX_PROCS") otherwise return 2
	return try codeOfExit(childRun(Environment.inherit).status) as ExitCode otherwise panic("not an exit code")
end 'main'

// childRun is a run of this program again, as the child, in the environment.
function childRun(environment Environment) returns MxCollectedOutput
	let me = try Process.executablePath() otherwise panic("this program's own path is unknown")
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = environment.clone()
	return try MxSubprocess.runConfiguration(config) otherwise panic("the program could not run itself")
end 'childRun'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```exitcode
3
```

<!-- test: scheduler-processor-count.pinned-to-one -->
<!-- procs: 1 -->
`MAXON_MAX_PROCS=1` resolves the scheduler to one processor, and the answer is that resolution rather than
the machine's count.
```maxon
function main() returns ExitCode
	print("procs={Scheduler.processorCount()}\n")
	return 0
end 'main'
```
```stdout
procs=1
```

<!-- test: scheduler-processor-count.a-request-above-the-machine-is-honoured -->
<!-- procs: 64 -->
A requested count above the machine's is taken exactly, as Go takes a `GOMAXPROCS` above `NumCPU`. 64 is
above the processor count of every host a lane runs on, so the answer can only be 64 if the request was
honoured rather than lowered to the machine's count.
```maxon
function main() returns ExitCode
	print("procs={Scheduler.processorCount()}\n")
	return 0
end 'main'
```
```stdout
procs=64
```

<!-- test: scheduler-processor-count.a-request-beyond-32-bits-is-ignored -->
`18446744073709551621` is `2^64 + 5`: a decimal walk that wraps in 64 bits reads it as 5, and a count is only
a count when it fits a positive 32-bit signed integer, so the value is ignored and the default applies. The
`procs:` marker takes only a count the harness can read as one, so the program re-executes itself with that
text as `MAXON_MAX_PROCS` in the child's environment. The default is what a run of it without the variable
prints, so the answer is the same on every host, one with a CPU quota included, and whether or not the runner's
environment holds a count. Not on `wasm32-wasi`, where the subprocess band is refused at compile time
(`subprocess-unsupported.md`).
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child() returns ExitCode
	print("procs={Scheduler.processorCount()}\n")
	return 0
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	try Process.removeEnvironmentVariable("MAXON_MAX_PROCS") otherwise return 2
	let unset = childRun(Environment.inherit)
	let given = childRun(Environment.inheritUpdating(["MAXON_MAX_PROCS": "18446744073709551621"]))
	print("ignored={given.stdout == unset.stdout}\n")
	print("child exit={codeOfExit(given.status)}\n")
	return 0
end 'main'

// childRun is a run of this program again, as the child, in the environment.
function childRun(environment Environment) returns MxCollectedOutput
	let me = try Process.executablePath() otherwise panic("this program's own path is unknown")
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = environment.clone()
	return try MxSubprocess.runConfiguration(config) otherwise panic("the program could not run itself")
end 'childRun'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
ignored=true
child exit=0
```
```exitcode
0
```

<!-- test: scheduler-processor-count.a-count-with-trailing-text-is-ignored -->
`12abc` starts with a count and is not one: the whole value must be a decimal, so a trailing suffix makes it
ignored rather than read as 12, and the default applies. The same re-execution as its sibling above, with
this text as `MAXON_MAX_PROCS`.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child() returns ExitCode
	print("procs={Scheduler.processorCount()}\n")
	return 0
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	try Process.removeEnvironmentVariable("MAXON_MAX_PROCS") otherwise return 2
	let unset = childRun(Environment.inherit)
	let given = childRun(Environment.inheritUpdating(["MAXON_MAX_PROCS": "12abc"]))
	print("ignored={given.stdout == unset.stdout}\n")
	print("child exit={codeOfExit(given.status)}\n")
	return 0
end 'main'

// childRun is a run of this program again, as the child, in the environment.
function childRun(environment Environment) returns MxCollectedOutput
	let me = try Process.executablePath() otherwise panic("this program's own path is unknown")
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = environment.clone()
	return try MxSubprocess.runConfiguration(config) otherwise panic("the program could not run itself")
end 'childRun'

// The code that a process which exited ended with.
function codeOfExit(status TerminationStatus) returns ExitInt
	match status 'status'
		exited(code) then return code
		signalled then panic("a signal ended the process")
	end 'status'
end 'codeOfExit'
```
```stdout
ignored=true
child exit=0
```
```exitcode
0
```

<!-- test: scheduler-processor-count.a-count-with-a-leading-plus-is-taken -->
`+4` is a decimal, as Go's `strconv.ParseInt` reads one: a leading `+` is part of the number, so the count
is 4. The same re-execution as the siblings above, with this text as `MAXON_MAX_PROCS`.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child() returns ExitCode
	print("procs={Scheduler.processorCount()}\n")
	return 0
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 2
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = Environment.inheritUpdating(["MAXON_MAX_PROCS": "+4"])
	let run = try MxSubprocess.runConfiguration(config) otherwise return 4
	print("child {run.stdout}")
	print("child exit={codeOfExit(run.status)}\n")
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
child procs=4
child exit=0
```
```exitcode
0
```

<!-- test: scheduler-processor-count.a-count-longer-than-thirty-two-bytes-is-read-whole -->
Forty `0`s and a `4` are 41 bytes of one decimal whose value is 4. The length of the text is not what makes a
count; its value is, so a value longer than any first read's buffer is read whole and the count is 4. The
same re-execution as the siblings above, with this text as `MAXON_MAX_PROCS`.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function child() returns ExitCode
	print("procs={Scheduler.processorCount()}\n")
	return 0
end 'child'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'iAmTheChild'
		return child()
	end 'iAmTheChild'
	let me = try Process.executablePath() otherwise return 2
	var argv = StringArray.create(0)
	argv.push("child")
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	config.environment = Environment.inheritUpdating(["MAXON_MAX_PROCS": "00000000000000000000000000000000000000004"])
	let run = try MxSubprocess.runConfiguration(config) otherwise return 4
	print("child {run.stdout}")
	print("child exit={codeOfExit(run.status)}\n")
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
child procs=4
child exit=0
```
```exitcode
0
```

<!-- test: scheduler-processor-count.asked-before-the-first-spawn -->
A pool is sized BEFORE its services exist, so the count read ahead of the first `spawn` must be the one the
services then run on.
```maxon
typealias Tally = int(0 to 1000000)

service Worker has stopPolicy Drain
	var done as Tally

	static function create() returns Self
		return Self{done: 0}
	end 'create'

	export function work(mutates self, units Tally) returns Tally
		self.done = try self.done + units otherwise panic("out of range")
		return self.done
	end 'work'
end 'Worker'

function main() returns ExitCode
	let before = Scheduler.processorCount()
	let h = spawn Worker.create()
	let units = try await h.work(4) otherwise 0
	let after = Scheduler.processorCount()
	if before == after and before >= 1 'stable'
		let result = try units as ExitCode otherwise panic("units is not an exit code")
		h.stop()
		return result
	end 'stable'
	h.stop()
	return 1
end 'main'
```
```exitcode
4
```

<!-- test: scheduler-processor-count.a-later-change-of-the-variable-is-not-taken -->
A program that sets `MAXON_MAX_PROCS` for itself changes what its children inherit, and not the processors its own
scheduler has.
```maxon
function main() returns ExitCode
	let before = Scheduler.processorCount()
	let another = try before + 1 otherwise panic("a count of processors past a word")
	try Process.setEnvironmentVariable("MAXON_MAX_PROCS", value: "{another}") otherwise return 2
	print("kept={Scheduler.processorCount() == before}\n")
	return 0
end 'main'
```
```stdout
kept=true
```

<!-- test: scheduler-processor-count.rejected-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A WASI component has no green-thread scheduler, so the call is refused at the span the user wrote, naming
the stdlib function rather than a line inside `stdlib/`.
```maxon
function main() returns ExitCode
	let n = Scheduler.processorCount()
	return n as ExitCode
end 'main'
```
```maxoncstderr
error E3104: specs/scheduler-processor-count/scheduler-processor-count.rejected-on-wasm.maxon:3:20: 'Scheduler.processorCount' lowers to the runtime entry 'rt.os.processorCount', which has no wasm32-wasi implementation
```
