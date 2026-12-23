---
title: Process Management
description: Listing processes, opening them as handles, reading, waiting for, signalling and ending them, and what differs between hosts.
sidebar:
  order: 4.5
---

`Process.list()` lists the processes of the host, and `Process.open(pid)` opens one as a `ProcessHandle`, which reads it, waits for its end,
signals it and ends it, whoever started it. All of this is an addition beyond maxon, which cannot see a process that is not its own child.
The interpreter runs the process's own handle and the signals the program sends itself, and its machine holds no other process: a program that lists the host's processes, opens another process, reads its details, waits for it, arms a watch on it or ends the tree of another process is `// native-only: hostProcesses`.

## Listing

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.list()` | `ProcessEntryArray` | `ProcessError.failed` | Every process the host lists, as it was at the moment of the call. One buffer holds the whole listing and every entry reads its figures from it, so a listing of hundreds of processes copies no name. |
| `Process.entry(pid)` | `ProcessEntry` | `ProcessError.notFound`, `.failed` | The process of a listing taken now that has the id `pid`. |

`ProcessEntryArray` is `Array with ProcessEntry`:

| Type | Definition |
|------|------------|
| `ProcessEntryArray` | `Array with ProcessEntry` — what `Process.list()` gives |

## ProcessEntry

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `pid`, `parent` | `Pid` | — | The process's id and its parent's. |
| `name()` | `borrowed String` | — | The name the host gives the executable. It views the listing's buffer and is valid while the entry lives; `.clone()` keeps it longer. |
| `startTime()` | `Reading with Timestamp` | — | When the process started, in UTC. |
| `cpu()` | `Reading with CpuTime` | — | The processor time the process has used. |
| `resident()` | `Reading with ByteCount` | — | The memory the process holds resident, in bytes. |
| `open()` | `ProcessHandle` | `ProcessError` | Opens the process of the entry, held to the start the listing gave: an id that another process has taken since is `notFound`. An entry whose host gave no start is opened by its id alone. |
| `identity()` | `Reading with ProcessIdentity` | — | The process's id with the start the listing gave, as a `ProcessIdentity`; `unsupported` where the host gave no start. |

An entry is a value that is never refreshed and stays good after the call that gave it. The identity of a process is its id with its start
time, since an id is used again once its process has ended.

## ProcessError

```maxon fragment
enum ProcessError implements Error
	notFound
	notPermitted
	unsupported
	failed
end 'ProcessError'
```

`unsupported` is a wait or a watch of a process that still runs on a
host that has no way to be told of its end (a Linux whose kernel has no `pidfd_open`, a Windows whose system has no wait completion packets),
or the signal a host has no number for.

## Reading with T

A figure that a host may not give is a `Reading with T`, never a 0 and never an `Option`, because the cause stays:

| `Reading` case | Meaning |
|----------------|---------|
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

## CpuTime

| Member | Returns | Description |
|--------|---------|-------------|
| `CpuTime.create(user DurationNanos, system DurationNanos)` | `CpuTime` | The processor time of a process in two parts. |
| `user`, `system` | `DurationNanos` | The time in the process's own code, and the time in the system on its behalf. |
| `total()` | `DurationNanos` | The two parts added, saturating at the largest duration. |

## ProcessUse

`ProcessUse` is what `MxCollectedOutput.usage` and `StreamingSubprocess.usage()` give for a child: each figure is a `Reading`, absent
rather than 0 where the host does not give it.

| Member | Returns | Description |
|--------|---------|-------------|
| `ProcessUse.create(consumes cpu Reading with CpuTime, consumes peakResident Reading with ByteCount, consumes peakCommit Reading with ByteCount)` | `ProcessUse` | A use of the three figures. |
| `cpu` | `Reading with CpuTime` | The processor time the process used. |
| `peakResident`, `peakCommit` | `Reading with ByteCount` | The most memory the process held resident at once, and the most it had committed at once. |

| Type | Definition |
|------|------------|
| `ByteCount` | `int(0 to u64.max)` — a count of bytes of memory |

## The machine's processor time

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.machineCpu()` | `Reading with MachineCpu` | — | The processor time of the whole machine since it started, summed over all its processors: on Windows from `GetSystemTimes` (busy is the kernel's and the user's time without the idle time), on Linux from the first line of `/proc/stat` in its clock ticks (idle is idle and iowait, busy the rest of user, nice, system, irq, softirq and steal), on macOS from each processor's ticks of `host_processor_info`, summed. `unsupported` where the host does not say. Both figures only grow, so the machine's use between two readings is the difference of their `busy`. The interpreter models it on the clock that `Clock.nowNanos` reads: one processor, idle while the clock skips to a timer because no thread can run and busy for the rest of the clock. |

The reading's type is described under [MachineCpu](/docs/stdlib/runtime/#machinecpu).

## ProcessHandle

`ProcessHandle` is linear, as an open file is: it has no copy and no drop, and `close()` ends it and consumes it. A handle read after its close is
`E3102`, and one left open is `E3919`. A function that reads a handle takes it as a borrowed parameter and leaves the closing to the function that
opened it, since a `try` that leaves the scope while the handle is live is itself `E3919`. A coroutine opens the process again on a handle of its own.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Process.open(pid)` | `ProcessHandle` | `ProcessError.notFound`, `.notPermitted`, `.failed` | Opens the process that has the id now. An id names a process only while the program knows it is that process's own: its own id, a child it holds (`runDetached()` and `StreamingSubprocess.openProcess()` give the child's handle), a process blocked on something the program holds. A process known only as an id in text is opened by its `ProcessIdentity`; this open's `notFound` never means that a process has ended, since the id may have passed to another. |
| `identity()` | `ProcessIdentity` | — | The process's id and the start that the open kept, never read again, so it names this process whatever has become of its id. Its text is what a program prints for another to open the process by. |
| `details()` | `ProcessDetails` | `ProcessError` | A fresh read each call, never refreshed afterwards: `startTime`, `cpu`, `resident`, `peakResident`, `virtualSize`, `peakCommit`, `owner` (`uid(id)` on Linux and macOS, `sid(text)` on Windows) and `path`, each a `Reading`. |
| `hasEnded()` | `bool` | `ProcessError` | True once the process has ended, whether or not its parent has waited for it, and for an id that another process has taken since the open. Once ended, the process has let go of every handle, file descriptor and lock it held and of its working directory, but those another process shares; its executable file may still be held (on Windows by its image section, or by an antivirus scan). |
| `waitExit(deadline)` | `ProcessWait` | `ProcessError` | Parks the calling green thread until the process has ended (`ended(code)`) or the deadline has passed (`stillRunning`). The deadline is a `WaitDeadline` (`none` or `within(ms)`) and ends nothing. |
| `notifyExit(message)` | `ExitWatch` | `ProcessError` | Arms a `services.PostedMessage` that the runtime posts to its service once, when the process has ended (at once where it had). |
| `kill()` | — | `ProcessError` | `signal(Signal.kill)`: `TerminateProcess` with the exit code 1 on Windows, SIGKILL on Linux and macOS. |
| `signal(signal)` | — | `ProcessError` | Sends the signal to that process alone, never to another that took its id. A request: the process may handle or ignore it, and `waitExit` confirms an end. |
| `killTree()` | `TreeEnd` | `ProcessError` | Ends the process and the tree below it: `ended`, `survived(osError)` where part of it still ran five seconds after, or, on Linux, where a process of it never showed its stop, which may have started one that its kill then sent out of the tree. |
| `close()` | — | — | Lets go of the host's hold on the process. The process itself is untouched. |

`details()` says `ended` for a figure of a process that has ended, `denied` for one the host keeps from this user, and `unsupported` for one the
host never gives; it never says 0. `signal` and `kill` throw `notFound` for a process that has ended (whether or not it has been waited for) or whose exit is under way, and
`notPermitted` for a process of another user or a protected one.

`waitExit` blocks no thread, so a program that waits only for a process meets no deadlock. Any number of green threads may wait for one process,
and each wait holds one entry of the host's event queue while it waits. A process that has ended answers `ended` at once, on a handle opened
after its end too, while nothing has reaped it (on Linux and macOS while its parent has not waited for it, on Windows while a process
still holds a handle of it): a reaped process is `notFound` at the open. The wait that takes the status of a child of this program
lets go of it on every host: on Linux and macOS it reaps it, and on Windows it closes every handle of it that the run held, so the child
opens only while another process still holds one, as the ended child and never another process. `within(0)` waits 1 ms.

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

## ProcessIdentity

A process named exactly: its id and the host's own key of its start, which no other process of that id has had or will have. It is read only
from something that holds the process, so the id is certainly that process's own when it is read: `ProcessHandle.identity()`,
`ProcessEntry.identity()`, and what a child prints of a handle it holds. Its text, `<pid>@<start>` in decimal, crosses a process boundary: a child
prints the identity of a process it holds, and a parent that reads it opens that process, or learns that it has ended, long after the id may
have passed to another. A bare id is for display and the host's tools. An addition beyond maxon.

The start is the host's raw key and opaque, never a `Timestamp`: Linux's clock ticks since the boot, Windows' creation time (a FILETIME), macOS's
microseconds since 1970. Two identities are equal when the id and the start are.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `pid` | `Pid` | — | The process's id, for display and the host's tools: it names this process only with the start. |
| `ProcessIdentity.fromString(text)` | `ProcessIdentity` | `ParseError` | The identity of the text `toString` writes: `invalidFormat` for any other text, `outOfRange` for a number that an id or a start cannot hold. |
| `toString()` | `String` | — | `<pid>@<start>`, both decimal. A `ProcessIdentity` interpolates to it. |
| `equals(other)` | `bool` | — | Whether the two identities name the same process: the same id and the same start. |
| `open()` | `ProcessHandle` | `ProcessError` | Opens the process only if the process that has the id now started at this identity's start. `notFound` means that this process has ended (and been reaped; an ended process that is not reaped yet opens, and its handle answers that it has ended). |
| `hasEnded()` | `bool` | `ProcessError` | Whether the process has ended: true where it opens and its handle says so, and where it no longer opens. |
| `waitExit(deadline)` | `ProcessWait` | `ProcessError` | Waits as `ProcessHandle.waitExit` does, through a handle it opens and closes; `ended` with an `unsupported` code where the process no longer opens. |

```maxon fragment
// A child prints the identity of a process it holds; its parent asks about that process without holding it.
let held = try Process.open(Process.id()) otherwise return 1
print("{held.identity()}\n")
held.close()

// the parent, having read the line:
let named = try ProcessIdentity.fromString(line) otherwise return 2
let ended = try named.hasEnded() otherwise return 3
```

## ProcessDetails

What the host said of a process at the moment `details()` asked: a value, never refreshed. Each figure is a `Reading`.

| Field | Type | Description |
|-------|------|-------------|
| `startTime` | `Reading with Timestamp` | When the process started. |
| `cpu` | `Reading with CpuTime` | The processor time it has used. |
| `resident` | `Reading with ByteCount` | The memory it holds resident. |
| `peakResident` | `Reading with ByteCount` | The most memory it has held resident. |
| `virtualSize` | `Reading with ByteCount` | The size of its address space. |
| `peakCommit` | `Reading with ByteCount` | The most memory it has had committed. |
| `owner` | `Reading with ProcessOwner` | The user that owns it. |
| `path` | `Reading with FilePath` | The path of its executable. |

## ProcessOwner

```maxon fragment
union ProcessOwner
	uid(id UserId)
	sid(text String)
end 'ProcessOwner'
```

`uid` is how Linux and macOS name the owner, and `sid` the text of the security identifier of the user of the process's token on Windows
(`S-1-5-21-...`).

| Type | Definition |
|------|------------|
| `UserId` | `int(0 to u32.max)` — a user number, as a POSIX host names the owner of a process |

## ProcessWait

```maxon fragment
union ProcessWait
	ended(code Reading with ProcessExitCode)
	stillRunning
end 'ProcessWait'
```

`ended` carries the exit code where the host gives one; `stillRunning` is a deadline that passed first.

| Type | Definition |
|------|------------|
| `ProcessExitCode` | `int(0 to u32.max)` — a Windows process's whole `DWORD`; an abnormal end is an NTSTATUS such as `0xC0000005` |

## TreeEnd

```maxon fragment
union TreeEnd
	ended
	survived(osError OsErrorCode)
	unconfirmed(reason String)
end 'TreeEnd'
```

`ended` means the process and everything it left running are gone. `survived` means the process is gone but part of its tree could not be
ended, with the operating-system code of the refusal. `unconfirmed`, which only `StreamingSubprocess.endTree` gives, means the kill was
refused and no wait saw the child end within five seconds, or the handle was released, with the reason.

| Member | Returns | Description |
|--------|---------|-------------|
| `displayReason()` | `String` | One line that describes the case. |

## ExitWatch

| Member | Returns | Description |
|--------|---------|-------------|
| `cancel(destructs self)` | `bool` | Ends the watch and says whether its message was dropped: `true` where the message was never handled, `false` where it had started. A cancel before the process ends never posts. |

## Signal

```maxon fragment
enum Signal
	interrupt
	hangup
	terminate
	quit
	kill
	stop
	resume
	user1
	user2
	windowChange
end 'Signal'
```

| Member | Returns | Description |
|--------|---------|-------------|
| `number()` | `Reading with SignalNumber` | The host's number of the signal, `unsupported` where the host has none. |
| `Signal.fromNumber(raw SignalNumber)` | `Reading with Signal` | The inverse of `number()`, `unsupported` for a number that names none of the cases. |

| Type | Definition |
|------|------------|
| `SignalNumber` | `int(0 to u32.max)` — a host's number of a signal |

## Differences between hosts

- **Exit code.** `waitExit` gives the process's exit code as a `Reading with ProcessExitCode` on Windows only, for any process. On Linux and macOS
  it is `unsupported` for every process, a child of this program included: a child's status belongs to the wait that reaps it, and a spawned
  child's code is its `StreamingSubprocess.waitExit`'s.
- **`killTree`.** On Linux and macOS, success means that every process FOUND was ended, not that no descendant remains. On Linux the
  tree is the root and what descends from it by parent. A process whose parent has exited descends from it no longer: where the
  root is the child of a run of a Maxon program, the run's reaper keeps such a process, which is of the tree if it is of the
  root's session; under any other root it is init's, and is ended only if it is in a process group that the root leads. A
  descendant that leads a session of its own (`setsid`, a detached start) is exempt, but the tree of a run that a Maxon program
  of the tree made is ended with the rest. On macOS the tree is the root and the live members of the process group the root leads, while the
  root holds that group, or, for the child of a run of this program, which leads no group, of its run's group, while the run's
  anchor holds it, a zombie too, as a run's tree is the groups the run holds ([MxSubprocessError](/docs/stdlib/io/#mxsubprocesserror)): a descendant in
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
