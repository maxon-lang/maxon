---
feature: async-sleep
status: stable
keywords: [async, sleep, timers, green-threads, scheduler, coroutine]
category: concurrency
---

# Async / Await — sleep

## Documentation

`sleep(ms)` suspends the **current green thread** for `ms` milliseconds and yields to the scheduler, so other green
threads run while it waits. It is a **mid-body yield**: a sleeping thread parks on a timer, hands control back, and
RESUMES where it left off once its deadline has passed.

```text
function main() returns ExitCode
	sleep(10)
	return 0
end 'main'
```

`sleep` works from `main` and from an `async` coroutine alike: `main` is a green thread like any other. When a
machine has nothing to run, it parks until the earliest timer deadline with a real OS wait (never a busy-spin), and
readies each parked thread once its deadline arrives. Threads therefore resume in deadline order: a shorter sleep
resumes before a longer one regardless of start order.

The argument is a `Milliseconds`, an integer count of milliseconds; a `float`, a `String` or a `bool` is refused.
`sleep` returns nothing, so its result may not be used in value position. A cancel ends a sleep the coroutine is in
at once.

### `sleep` is an ORDINARY FUNCTION

`sleep` is declared in `stdlib/system/sleep`, over the `__Builtins.sleep` intrinsic:

```text
typealias Milliseconds = int(0 to u64.max)

public function sleep(milliseconds Milliseconds)
	__Builtins.sleep(milliseconds)
end 'sleep'
```

A declaration is what a call-site-only name is not: the name is resolved like every other, so it has a VALUE
(`let nap = sleep` takes the function), and the argument is checked against `milliseconds Milliseconds` by the
ordinary argument rule.

### Deadline order is the TIMER STORE's answer, not the netpoller's

The earliest-deadline wait is an argument about the CALLER: it says the scheduler usually handles exactly one due
deadline at a time. It says nothing about what happens when several are due at once.

**Several at once is reachable.** A green thread that never yields holds its machine for as long as it runs, so
every deadline that elapses meanwhile is still pending when the scheduler next looks, and so is a machine under
load, a coarse OS timer, or a park that overslept. In that pass the timer store decides who wakes first.

⇒ **Every pass wakes in `(deadline, arm order)` order.** An earlier deadline resumes first, and among threads whose
deadlines are equal, the one that armed its timer first resumes first. `coalesced-pass-fires-in-deadline-order`
below is the case that holds it: waking in arming order answers `1432` there, where the rule says `4321`.

## Tests

<!-- test: async-sleep.basic -->
`main` sleeps, then returns a value: its green thread parks on the timer, the machine waits out the deadline,
and `main` resumes with its state intact.
```maxon
function main() returns ExitCode
	sleep(50)
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: async-sleep.resume-state -->
A spawned green thread's frame survives the mid-body yield: a value live across the `sleep` (the parameter
`base`) is intact after the context switch back into the thread, so `base + 2` is correct.
```maxon

function worker(base Integer) returns Integer
	sleep(30)
	return try base + 2 otherwise panic("out of range")
end 'worker'

function main() returns ExitCode
	let p = async worker(40)
	let r = await p
	return try r as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: async-sleep.interleave -->
Two async threads sleep for different durations; the shorter-sleep one resumes and observes FIRST. Each
records its completion order into a service (`order = order * 10 + tag`, one message each, handled in the order they were sent), so `21` proves the fast thread
(tag 2) completed before the slow thread (tag 1) — deadline order, not spawn order.
```maxon
typealias Integer = int(i64.min to i64.max)

service Order
	var value as Integer

	static function create() returns Self
		return Self{value: 0}
	end 'create'

	export function record(mutates self, digit Integer)
		self.value = try self.value * 10 + digit otherwise panic("out of range")
	end 'record'

	export function current() returns Integer
		return self.value
	end 'current'
end 'Order'

function slow(order Order.handle) returns Integer
	sleep(100)
	try order.record(1) otherwise panic("an open mailbox with room takes the send")
	return 1
end 'slow'

function fast(order Order.handle) returns Integer
	sleep(10)
	try order.record(2) otherwise panic("an open mailbox with room takes the send")
	return 2
end 'fast'

function main() returns ExitCode
	let order = spawn Order.create()
	let p1 = async slow(order.handle.clone())
	let p2 = async fast(order.handle.clone())
	_ = await p1
	_ = await p2
	let seen = try await order.current() otherwise panic("the service answers")
	order.handle.shutdown()
	order.wait()
	return try seen as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
21
```

<!-- test: async-sleep.coalesced-pass-fires-in-deadline-order -->
<!-- procs: 1 -->
**FOUR DEADLINES DUE IN ONE PASS, ARMED IN EXACTLY THE WRONG ORDER.** The four sleepers are spawned
longest-first, so their arming order (400, 300, 200, 100) is the reverse of their deadline order, and a
fifth thread spawned after them BUSY-WAITS for 600 ms on the clock without ever yielding. Pinned to one
processor there is one M, so nothing polls the timer store while that thread runs: by the time it returns,
all four deadlines have elapsed and a single `__gt_timer_check` is handed the whole set. Each sleeper sends
its tag to a service as it resumes, which folds it in as the messages arrive, so the printed number IS the firing order.

⇒ `4321` — deadline order. This is the case `interleave` above cannot reach: there the netpoll wakes on
each deadline separately, so the walk is handed one entry at a time and its own ordering is never asked.
Here it is the only thing being asked, and a flat unsorted store fired in arming order answers
**`1432`** — firing the 400 ms sleeper first because it was armed first, then the rest in the order its
swap-removes happen to leave them.

The busy wait is bounded by `Clock`, not by an iteration count, so it holds the M for 600 ms of real time
on a fast machine and a slow one alike; 600 ms clears the longest deadline by 200.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Millis = int(0 to u64.max)

service Order
	var value as Integer

	static function create() returns Self
		return Self{value: 0}
	end 'create'

	export function record(mutates self, tag Integer)
		self.value = try self.value * 10 + tag otherwise panic("out of range")
	end 'record'

	export function current() returns Integer
		return self.value
	end 'current'
end 'Order'

function sleeper(ms Millis, tag Integer, order Order.handle) returns Integer
	sleep(ms as Milliseconds)
	try order.record(tag) otherwise panic("an open mailbox with room takes the send")
	return tag
end 'sleeper'

function hog(ns DurationNanos) returns Integer
	let started = Clock.nowNanos()
	var spins = 0 as Integer
	while Clock.elapsedNanos(started) < ns 'spin'
		spins = try spins + 1 otherwise panic("out of range")
	end 'spin'
	return spins
end 'hog'

function main() returns ExitCode
	let order = spawn Order.create()
	let p1 = async sleeper(400, tag: 1, order: order.handle.clone())
	let p2 = async sleeper(300, tag: 2, order: order.handle.clone())
	let p3 = async sleeper(200, tag: 3, order: order.handle.clone())
	let p4 = async sleeper(100, tag: 4, order: order.handle.clone())
	let busy = async hog(600000000)
	_ = await p1
	_ = await p2
	_ = await p3
	_ = await p4
	_ = await busy
	let seen = try await order.current() otherwise panic("the service answers")
	print("order={seen}")
	order.handle.shutdown()
	order.wait()
	return 0
end 'main'
```
```stdout
order=4321
```
```exitcode
0
```

<!-- test: async-sleep.zero -->
`sleep(0)` parks on a deadline of "now" and resumes promptly (the netpoll fires it on the first poll).
```maxon
function main() returns ExitCode
	sleep(0)
	return 5
end 'main'
```
```exitcode
5
```

<!-- test: async-sleep.spawn-loop -->
Robustness: fifty spawned threads each sleep then complete, awaited in turn. Each parks (yielded, NOT
completed — its stack must NOT be recycled while parked) then resumes and completes (stack recycled onto the
free-list). The sum proves all fifty ran to completion with no crash, no use-after-free, and no leak.
```maxon
function sleeper() returns Integer
	sleep(2)
	return 1
end 'sleeper'

function main() returns ExitCode
	var i = 0 as Integer
	var sum = 0 as Integer
	while i < 50 'l'
		let p = async sleeper()
		let r = await p
		sum = try sum + r otherwise panic("out of range")
		i = i + 1
	end 'l'
	return try sum as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
50
```

<!-- test: async-sleep.taken-as-a-value -->
`sleep` is a DECLARATION, so it has an address: bound to a `let` and called indirectly, it parks the green
thread exactly as the direct call does. A call-site-only builtin name would have no value at all.
```maxon
function main() returns ExitCode
	let nap = sleep
	let start = Clock.nowMs()
	nap(60)
	let elapsed = Clock.elapsedMs(start)
	if elapsed >= 40 'slept'
		return 7
	end 'slept'
	return 1
end 'main'
```
```exitcode
7
```

<!-- test: async-sleep.float-arg-rejected -->
`sleep` requires an integer millisecond count; a float is refused at compile time — by the ORDINARY
argument rule against `milliseconds Milliseconds`, which is why the rejection names the parameter and offers
the conversion, and is the same sentence every other narrowing site speaks.
```maxon
function main() returns ExitCode
	sleep(1.5)
	return 0
end 'main'
```
```maxoncstderr
error E3009: <fragment>:3:2: argument 'milliseconds': cannot implicitly convert 'float' to 'Milliseconds': the conversion is lossy and must be explicit — use trunc(x) to truncate toward zero (or round/floor/ceil)
```

<!-- test: async-sleep.runs-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
On wasm32-wasi `sleep` is a blocking wait on a WASI `monotonic-clock` pollable, so the monotonic clock
has moved at least the requested 20 ms when it returns.
```maxon
function main() returns ExitCode
	let start = Clock.nowNanos()
	sleep(20)
	if (try Clock.nowNanos() - start otherwise panic("out of range")) >= 20000000 'sleptTheWholeTime'
		return 4
	end 'sleptTheWholeTime'
	return 1
end 'main'
```
```exitcode
4
```

<!-- test: async-sleep.taken-as-a-value-runs-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
Taking `sleep`'s ADDRESS reaches its body exactly as a call does, through the `functionRef` rather than a
call op, and on wasm32-wasi the function it takes runs: the program sleeps through the value and exits.
```maxon
function main() returns ExitCode
	let f = sleep
	f(5)
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: async-sleep.unnamed-sleep-compiles-on-wasm -->
A program that never names `sleep` compiles for wasm with `stdlib/Sleep.maxon` loaded: a stdlib body no
path from `main` reaches is not in the program, the same exemption that keeps an unused stdlib module
byte-neutral (`stdlib-loading.unreached-host-sibling-still-compiles-on-wasm`).
```maxon
function main() returns ExitCode
	print("awake\n")
	return 4
end 'main'
```
```exitcode
4
```
```stdout
awake
```

<!-- test: async-sleep.unreached-call-compiles-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A `sleep(1)` in a function nothing calls compiles for wasm32-wasi: the target gate visits the program's
own calls whether or not `main` reaches them, and `__gt_sleep` has a wasm lowering, so it has nothing to
refuse.
```maxon
public function napper()
	sleep(1)
end 'napper'

function main() returns ExitCode
	return 4
end 'main'
```
```exitcode
4
```
