---
title: Interrupts
description: InterruptWatch, InterruptAlarm and signals into a service, with the second-Ctrl-C idiom and the host differences.
sidebar:
  order: 4.6
---

`InterruptWatch` takes signals from the system so that a program reads them instead of meeting their default action: Go's `os/signal`. Ctrl-C no
longer ends a program that watches `interrupt`. `InterruptAlarm` is the service that waits for one beside the program's work. Both are additions
beyond maxon, which handles no SIGINT, SIGTERM or SIGHUP. The interpreter runs the watches of the signals the program sends itself; no signal comes to it from outside, so a program that waits for one waits in the deadlock the interpreter reports.

## InterruptWatch

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `InterruptWatch.watch(signals)` | `InterruptWatch` | `InterruptError` | Watches each signal of the set from then until `cancel()`. A set of no signals panics, where Go's `Notify` would watch every signal. |
| `InterruptWatch.notify(signals, message:)` | `InterruptWatch` | `InterruptError` | Watches as `watch` does and arms the watch with a `services.PostedMessage`, which the runtime posts once when a signal comes. A refused `notify` drops its message. |
| `next(deadline)` | `Reading with Signal` | — | Parks until a signal is pending and takes the lowest, or gives `ended` where the deadline passed first and where the coroutine was cancelled. |
| `take()` | `Signals` | — | Takes every pending signal, the lowest number first, without waiting. |
| `rearm(message:)` | — | — | Arms the watch again, posting at once where a signal is pending. A message it was armed with and that has not started is dropped. |
| `cancel()` | — | — | Ends the watch: nothing is given to it or posted by it. The last cancel of a signal gives it the action its first watch found. |

| Type | Definition |
|------|------------|
| `Signals` | `Array with Signal` — the signals of a watch in the order of the set given to it, or the lowest number first in what a watch gives |

## InterruptError

```maxon fragment
union InterruptError implements Error
	unsupported(signal Signal)
	notSubscribable(signal Signal)
end 'InterruptError'
```

`notSubscribable(signal)` is for `kill` or `stop`, which no program may take, and `unsupported(signal)` for a signal the host never
gives a program. It names the first refused in the set's order, and a refused set watches nothing.

## Pending signals

A signal that comes again before it is taken is still one pending signal, and every watch of a signal gets its own copy. The watch is linear, as a
`Timer` is: only `cancel()` ends it, forgetting it is `E3919`, and a service's state that holds one implements `Ends` and its `finish` cancels it.
Every watch of a program shares one green thread of the runtime, so a watch costs no thread of its own.

**A watch hides a deadlock.** The runtime's hub is an event waiter, so a program whose only wait is a signal is no deadlock, and one that
waits for something that never comes while it holds a watch waits until a signal instead. `Scheduler.quiesce()` does not return while a watch
lives.

**The second-Ctrl-C idiom.** On the first `interrupt` the program cancels its watch and begins its graceful stop; a second Ctrl-C then ends it at
once through the default action. On Linux and macOS a program that started with SIGINT ignored, as a non-interactive shell starts a background
job, gets the ignore back at the cancel, as in Go, and a second Ctrl-C is dropped.

```maxon
function main() returns ExitCode
	var watch = try InterruptWatch.watch([Signal.interrupt, Signal.terminate]) otherwise panic("interrupt and terminate are watched on every host")
	let first = watch.next()
	watch.cancel()
	return match first 'first'
		value(signal) gives 130
		unsupported gives 1
		denied gives 1
		ended gives 1
	end 'first'
end 'main'
```

```maxon
service Shutdown
	var signals as Count

	static function create() returns Self
		return Self{signals: 0}
	end 'create'

	export function signalled(mutates self)
		self.signals = try self.signals + 1 otherwise self.signals
		print("signalled\n")
	end 'signalled'
end 'Shutdown'

function main() returns ExitCode
	let shutdown = spawn Shutdown.create()
	var watch = try InterruptWatch.notify([Signal.interrupt], message: shutdown.handle.post(Shutdown.Message.signalled)) otherwise panic("interrupt is watched on every host")
	watch.rearm(shutdown.handle.post(Shutdown.Message.signalled))
	watch.cancel()
	shutdown.handle.shutdown()
	shutdown.wait()
	return 0
end 'main'
```

## InterruptAlarm

To wait for a signal beside other work, use the notify form through a service. `async w.next()` cannot be kept in an `awaitAny` array: a spawn has no
receiver (`E2015`), a coroutine that borrows the watch gives a tied promise that cannot be stored (`E3212`), and a linear watch is not moved into
a coroutine (`E2015`). `InterruptAlarm` is a public service of the library that owns a watch armed with its own message and re-arms it as each signal
comes. It costs a service, one posted message per signal and one held reply per request, and no green thread while it waits.

| Member | Returns | Description |
|--------|---------|-------------|
| `InterruptAlarm.start(signals)` | `InterruptAlarm.owner` | Watches the signals and starts the alarm in one call. Throws `InterruptError` as `watch` does, with nothing watched and nothing started. |
| `InterruptAlarm.create(consumes watch InterruptWatch)` | `Self` | The alarm's state over a watch the program made, which `spawn InterruptAlarm.create(watch)` starts as an `InterruptAlarm.owner`. A signal that came between the watch and the alarm is posted at once, never lost. |
| `whenSignalled()` | `Promise with (Signal, ReplyStopped)` | Answered at once with the lowest pending signal, taken, or else with the next signal to come, which answers every request then waiting. |
| `take()` | `Signals` | Takes the pending signals without waiting. |

The alarm's end, `handle.shutdown()` then `wait()`, cancels the watch, so the signal's default is back, and fails a request still waiting with
`serviceStopped`. An `awaitAny` array holds promises of one type (`E3098`), so work of another type is joined through a coroutine that awaits the
reply and gives the work's type.

This program does its work but stops early at Ctrl-C. `interrupted` turns the alarm's answer into the exit code, so that `main` waits for both in
one `awaitAny`.

```maxon
typealias Outcomes = Array with Promise with ExitCode

// The exit code of a program that Ctrl-C stopped, as a shell gives it: 128 and the number of SIGINT.
let InterruptedCode = 130 as ExitCode

// work is the program's own work, which ends of itself: here, a pause of three tenths of a second.
function work() returns ExitCode
	sleep(300)
	return 0
end 'work'

// interrupted is InterruptedCode once a signal of the alarm comes, or 0 where the alarm ends first.
function interrupted(consumes alarm InterruptAlarm.handle) returns ExitCode
	let signalled = try alarm.whenSignalled() otherwise return 0
	_ = try await signalled otherwise return 0
	return InterruptedCode
end 'interrupted'

function main() returns ExitCode
	let alarm = try InterruptAlarm.start([Signal.interrupt]) otherwise panic("interrupt is watched on every host")
	var outcomes = Outcomes.create(0)
	outcomes.push(async work())
	outcomes.push(async interrupted(alarm.handle))
	let first = outcomes.awaitAny() as Count
	let code = await (try outcomes.remove(first) otherwise panic("awaitAny gives an index of the array"))
	// The end of the alarm cancels its watch, so that a second Ctrl-C ends the program, and fails the request it holds.
	alarm.handle.shutdown()
	alarm.wait()
	let other = try outcomes.remove(0) otherwise panic("one promise is left")
	if first != 0 'signalFirst'
		// The work lost: it is cancelled where it waits. A graceful stop would await it instead.
		other.cancel()
		return code
	end 'signalFirst'
	// interrupted lost: its request failed at the alarm's end, so it gives 0 at once.
	_ = await other
	return code
end 'main'
```

## Differences between hosts

- **Windows watches two signals.** `interrupt` is Ctrl-C and Ctrl-Break, and `terminate` is what Go's `Notify` calls SIGTERM: the close of the
  console always, and a logoff or a shutdown only where the system delivers one to the program, which it does to a service and not to an
  interactive console program (nor to one whose process loaded user32 or gdi32). Every other signal is `unsupported` there.
- **The close of a console.** After it, a Windows program has until the system ends it: the hung-application time-out (`SPI_GETHUNGAPPTIMEOUT`,
  5000 ms by default). The library neither enforces nor measures it. A program that watched nothing ends with `STATUS_CONTROL_C_EXIT`, and one that
  watched `terminate` and had short work left gets it and exits 0.
- **A child in a process group of its own** gets no Ctrl-C on Windows, only Ctrl-Break, as in Go.
- **Signals whose default ignores them** (`resume`, `windowChange`) keep the runtime's handler after the last cancel on Linux and macOS, which drops
  what comes; the program cannot see the difference.
- **What a child starts with.** On Linux and macOS a child of a run starts with the default action of every signal but those that ask a process
  of a terminal to end or to stop (SIGINT, SIGTERM, SIGHUP, SIGTSTP, SIGTTIN and SIGTTOU): one of these that the program was started with
  ignored, and that nothing watches, stays ignored in the child, as after a `nohup` or a shell's `trap '' TERM`. A watched one reaches the
  child as its default.
- **`quit` replaces the dump.** On Linux and macOS SIGQUIT asks a program that runs the scheduler for the dump of the runtime's state and ends it
  with exit code 2 ([CLI reference](/docs/cli/)); a watch of `quit` takes the signal instead, and the last cancel gives the dump back.
