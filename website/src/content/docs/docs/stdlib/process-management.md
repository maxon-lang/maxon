---
title: Process Management
description: Listing processes, opening them as handles, reading, waiting for, signalling and ending them, and what differs between hosts.
sidebar:
  order: 4.5
---

`Process.list()` lists the processes of the host, and `Process.open(pid)` opens one as a `ProcessHandle`, which reads it, waits for its end,
signals it and ends it, whoever started it. All of this is an addition beyond maxon, which cannot see a process that is not its own child.
Every program that lists, opens, waits or signals is `// native-only`: the interpreter has no such rows.

## Listing

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.list()` | `ProcessEntryArray` | `ProcessError.failed` | Every process the host lists, as it was at the moment of the call. One buffer holds the whole listing and every entry reads its figures from it, so a listing of hundreds of processes copies no name. |
| `Process.entry(pid)` | `ProcessEntry` | `ProcessError.notFound`, `.failed` | The process of a listing taken now that has the id `pid`. |
| `entry.pid`, `entry.parent` | `Pid` | — | The process's id and its parent's. |
| `entry.name()` | `borrowed String` | — | The name the host gives the executable. It views the listing's buffer and is valid while the entry lives; `.clone()` keeps it longer. |
| `entry.startTime()` | `Reading with Timestamp` | — | When the process started, in UTC. |
| `entry.cpu()` | `Reading with CpuTime` | — | The processor time the process has used. |
| `entry.resident()` | `Reading with ByteCount` | — | The memory the process holds resident, in bytes. |
| `entry.open()` | `ProcessHandle` | `ProcessError` | Opens the process of the entry, held to the start the listing gave: an id that another process has taken since is `notFound`. An entry whose host gave no start is opened by its id alone. |

An entry is a value that is never refreshed and stays good after the call that gave it. The identity of a process is its id with its start
time, since an id is used again once its process has ended.

`ProcessError` is `notFound`, `notPermitted`, `unsupported` and `failed`. `unsupported` is a wait or a watch of a process that still runs on a
host that has no way to be told of its end (a Linux whose kernel has no `pidfd_open`, a Windows whose system has no wait completion packets),
or the signal a host has no number for.

## Reading with T

A figure that a host may not give is a `Reading with T`, never a 0 and never an `Option`, because the cause stays:

| Case | Meaning |
|------|---------|
| `value(figure)` | The host gave the figure. |
| `unsupported` | The host has no such figure, or this kind of process gives none. |
| `denied` | The host has it and keeps it from this user. |
| `ended` | It had one while the process ran and has none now. |

```maxon
function show(entry ProcessEntry)
	let name = entry.name()
	let resident = match entry.resident() 'resident'
		value(bytes) gives "{bytes}"
		unsupported gives "unsupported"
		denied gives "denied"
		ended gives "ended"
	end 'resident'
	print("{entry.pid} {name} {resident}\n")
end 'show'

function main() returns ExitCode
	let processes = try Process.list() otherwise return 1
	for entry in processes 'each'
		show(entry)
	end 'each'
	return 0
end 'main'
```

`CpuTime` has `user` and `system` in `DurationNanos` and `total()`, which saturates at the largest duration. `ProcessUse`, which
`MxCollectedOutput.usage` and `StreamingSubprocess.usage()` give for a child, holds `cpu`, `peakResident` and `peakCommit`, each a `Reading`.

## The machine's processor time

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.machineCpu()` | `Reading with MachineCpu` | — | The processor time of the whole machine since it started, summed over all its processors: on Windows from `GetSystemTimes` (busy is the kernel's and the user's time without the idle time), on Linux from the first line of `/proc/stat` in its clock ticks (idle is idle and iowait, busy the rest of user, nice, system, irq, softirq and steal), on macOS from each processor's ticks of `host_processor_info`, summed. `unsupported` where the host does not say. Both figures only grow, so the machine's use between two readings is the difference of their `busy`. The interpreter models it on the clock that `Clock.nowNanos` reads: one processor, idle while the clock skips to a timer because no thread can run and busy for the rest of the clock. |
| `MachineCpu.busy`, `MachineCpu.idle` | `DurationNanos` | — | The time the processors ran anything, and the time they were idle. |

## ProcessHandle

`ProcessHandle` is linear, as an open file is: it has no copy and no drop, and `close()` ends it and consumes it. A handle read after its close is
`E3102`, and one left open is `E3919`. A function that reads a handle takes it as a borrowed parameter and leaves the closing to the function that
opened it, since a `try` that leaves the scope while the handle is live is itself `E3919`. A coroutine opens the process again on a handle of its own.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.open(pid)` | `ProcessHandle` | `ProcessError.notFound`, `.notPermitted`, `.failed` | Opens the process that has the id. |
| `details()` | `ProcessDetails` | `ProcessError` | A fresh read each call, never refreshed afterwards: `startTime`, `cpu`, `resident`, `peakResident`, `virtualSize`, `peakCommit`, `owner` (`uid(id)` on Linux and macOS, `sid(text)` on Windows) and `path`, each a `Reading`. |
| `hasEnded()` | `bool` | `ProcessError` | True once the process has ended, whether or not its parent has waited for it, and for an id that another process has taken since the open. |
| `waitExit(deadline)` | `ProcessWait` | `ProcessError` | Parks the calling green thread until the process has ended (`ended(code)`) or the deadline has passed (`stillRunning`). The deadline is a `WaitDeadline` (`none` or `within(ms)`) and ends nothing. |
| `notifyExit(message)` | `ExitWatch` | `ProcessError` | Arms a `services.PostedMessage` that the runtime posts to its service once, when the process has ended (at once where it had). |
| `kill()` | — | `ProcessError` | `signal(Signal.kill)`: `TerminateProcess` with the exit code 1 on Windows, SIGKILL on Linux and macOS. |
| `signal(signal)` | — | `ProcessError` | Sends the signal to that process alone, never to another that took its id. A request: the process may handle or ignore it, and `waitExit` confirms an end. |
| `killTree()` | `TreeEnd` | `ProcessError` | Ends the process and the tree below it: `ended`, `survived(osError)` where part of it still ran five seconds after. |
| `close()` | — | — | Lets go of the host's hold on the process. The process itself is untouched. |

`details()` says `ended` for a figure of a process that has ended, `denied` for one the host keeps from this user, and `unsupported` for one the
host never gives; it never says 0. `signal` and `kill` throw `notFound` for a process that has ended (whether or not it has been waited for), and
`notPermitted` for a process of another user or a protected one.

`waitExit` blocks no thread, so a program that waits only for a process meets no deadlock. Any number of green threads may wait for one process,
and each wait holds one entry of the host's event queue while it waits. A process that has ended answers `ended` at once, on a handle opened
after its end too (on Linux and macOS only while it is unreaped: a reaped process is `notFound` at the open). `within(0)` waits 1 ms.

```maxon
function waitFor(handle ProcessHandle) returns ExitCode
	let found = try handle.waitExit(WaitDeadline.within(5000)) otherwise return 2
	return match found 'found'
		ended(code) gives 0
		stillRunning gives 3
	end 'found'
end 'waitFor'

function main() returns ExitCode
	let handle = try Process.open(Process.id()) otherwise return 1
	let code = waitFor(handle)
	handle.close()
	return code
end 'main'
```

`notifyExit` is the form for a service, which has no coroutine to wait with. The `ExitWatch` it gives is linear: `cancel()` ends it and answers
`true` where the message was dropped (the process had ended or not) and `false` where the message had started. A service's state that holds one
implements `Ends` and its `finish` cancels it. Closing the handle drops the watches armed on it, and the process runs on. A watch costs one
parked green thread of the runtime for as long as the process runs. As with a `Timer`, an armed watch does not keep the program alive once `main`
returns.

```maxon
service ExitReporter
	var reports as Count

	static function create() returns Self
		return Self{reports: 0}
	end 'create'

	export function ended(mutates self)
		print("the process has ended\n")
		self.stop()
	end 'ended'
end 'ExitReporter'

function arm(handle ProcessHandle, reporter ExitReporter.handle) returns ExitCode
	let watch = try handle.notifyExit(reporter.post(ExitReporter.Message.ended)) otherwise return 2
	_ = watch.cancel()
	return 0
end 'arm'

function main() returns ExitCode
	let handle = try Process.open(Process.id()) otherwise return 1
	let reporter = spawn ExitReporter.create()
	let code = arm(handle, reporter: reporter.handle)
	reporter.handle.shutdown()
	reporter.wait()
	handle.close()
	return code
end 'main'
```

`Signal` is one enum: `interrupt`, `hangup`, `terminate`, `quit`, `kill`, `stop`, `resume`, `user1`, `user2` and `windowChange`. `number()` is the
host's number of it, a `Reading with SignalNumber` (`unsupported` where the host has none), and `Signal.fromNumber(raw)` is the inverse.

```maxon
function endTree(handle ProcessHandle) returns bool
	let result = try handle.killTree() otherwise return false
	return match result 'result'
		ended gives true
		survived(code) gives false
		unconfirmed(reason) gives false
	end 'result'
end 'endTree'

function interrupt(handle ProcessHandle) returns bool
	try handle.signal(Signal.interrupt) otherwise return false
	return true
end 'interrupt'
```

## Differences between hosts

- **Exit code.** `waitExit` gives the process's exit code as a `Reading with ProcessExitCode` on Windows only, for any process. On Linux and macOS
  it is `unsupported` for every process, a child of this program included: a child's status belongs to the wait that reaps it, and a spawned
  child's code is its `StreamingSubprocess.waitExit`'s.
- **`killTree`.** On Linux and macOS, success means that every process FOUND was ended, not that no descendant remains. On Linux the
  tree is the root and what descends from it by parent: a grandchild whose parent has exited was re-parented to init and is no part
  of the tree unless it is in a process group the root leads, and a descendant that leads a session of its own (`setsid`, a
  detached start) is exempt. On macOS the tree is the root and the live members of the process group the root leads, while the
  root holds that group, as a run's tree is the groups the run holds ([MxSubprocessError](/docs/stdlib/io/#mxsubprocesserror)): a descendant in
  another group (one that leads a group or a session of its own, the child of a Maxon program's run among them) is left. A tree
  whose root has ended can no longer be found (`notFound`). On Windows the orphans of an ended root are still found, and a detached descendant, which leads a job of its own, is
  exempt as on Linux and macOS. The tree of a run's child, which a deadline and `StreamingSubprocess.endTree()` end, is not this
  one: on Windows and Linux it is every process the child started and theirs, whatever became of their parents, and on macOS the
  groups the run holds ([MxSubprocessError](/docs/stdlib/io/#mxsubprocesserror)).
- **Signals.** Windows signals only `kill`, with the exit code 1; every other `Signal` is `unsupported` there.
- **Listing.** On Linux the resident memory of a listing's entry is the kernel's approximate figure and can read low, even 0, for a small process,
  while `details()` of an opened process gives the exact one: open the process when the true figure matters. `peakCommit` is Windows's peak
  pagefile usage and Linux's `VmPeak`. macOS keeps no peak for a live process, and Windows has no `virtualSize`.
- **Open.** On Linux and macOS any process whose identity the host gives opens, another user's and a setuid one included, and a refusal comes at the
  signal (`notPermitted`). On Windows a process of another user, or a protected one, is `notPermitted` at the open.
