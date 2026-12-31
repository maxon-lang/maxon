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
readies each parked thread once its deadline arrives. Threads therefore resume in deadline order, then arm order,
within one pass whose sleepers fit in the room of their processor's run queue (below): a shorter sleep resumes before
a longer one regardless of start order.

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

⇒ **Threads resume in `(deadline, arm order)` order: deadline order, then arm order, within one pass whose sleepers
fit in the room of their processor's run queue.** Room means 256 slots less what the queue already holds. Beyond that
the order is the run queue's, as in Go. An earlier deadline resumes first, and among threads whose deadlines are
equal, the one that armed its timer first resumes first. Ties fire in arm order, and a reset or a rearm of a
`Timer` and a cancel that ends a sleep count as arms: each takes a new place in that order, though its timer is on a
heap already. The messages of timers (`Timer.notifyAfter`, `Ticker`) that one pass finds due are queued on their
services in the same order.
`coalesced-pass-fires-in-deadline-order` below holds it for coroutines,
`a-coalesced-pass-runs-sleeping-services-in-deadline-order` for green threads,
`a-coalesced-pass-tells-a-service-its-timers-in-deadline-order` for timers' messages, and
`a-coalesced-pass-of-two-hundred-sleepers-resumes-in-deadline-order` for two hundred sleepers at once.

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

service Order has stopPolicy Drain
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
	order.stop()
	return try seen as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
21
```

<!-- test: async-sleep.coalesced-pass-fires-in-deadline-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
**FOUR DEADLINES DUE IN ONE PASS, ARMED IN EXACTLY THE WRONG ORDER.** The four sleepers are spawned
longest-first, so their arming order is the reverse of their deadline order, and a
fifth thread spawned after them BUSY-WAITS for 1400 ms on the clock without ever yielding. With one
processor and preemption off, that thread keeps the processor until it returns and nothing runs the timers
meanwhile: by then all four deadlines have elapsed, and one lap of the scheduler finds the whole set. Each
sleeper sends its tag to a service as it resumes, which folds it in as the messages arrive, so the printed
number IS the order they resumed in.

⇒ `4321` — deadline order. This is the case `interleave` above cannot reach: there the netpoll wakes on
each deadline separately, so the walk is handed one entry at a time and its own ordering is never asked.
Here it is the only thing being asked. A lap that readied each sleeper into the processor's next-to-run
slot would answer **`1432`**: the longest sleeper, readied last, ahead of the rest.

The four deadlines are 1200, 1000, 800 and 600 ms after ONE reading of the clock taken before the first arm, and each sleeper
sleeps for what is left of its own: a stall of the host between two arms does not move a deadline, and only one of more than
800 ms before the last arm could put two out of order.

The busy wait is bounded by `Clock`, not by an iteration count, so it holds the M for 1400 ms of real time
on a fast machine and a slow one alike; that clears the longest deadline by 200.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Millis = int(0 to u64.max)

service Order has stopPolicy Drain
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

function sleeper(ms Millis, start InstantMs, tag Integer, order Order.handle) returns Integer
	sleep(Clock.remainingMs(start, deadlineMs: ms as DurationMs) as Milliseconds)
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
	let start = Clock.nowMs()
	let p1 = async sleeper(1200, start: start, tag: 1, order: order.handle.clone())
	let p2 = async sleeper(1000, start: start, tag: 2, order: order.handle.clone())
	let p3 = async sleeper(800, start: start, tag: 3, order: order.handle.clone())
	let p4 = async sleeper(600, start: start, tag: 4, order: order.handle.clone())
	let busy = async hog(1400000000)
	_ = await p1
	_ = await p2
	_ = await p3
	_ = await p4
	_ = await busy
	let seen = try await order.current() otherwise panic("the service answers")
	print("order={seen}")
	order.stop()
	return 0
end 'main'
```
```stdout
order=4321
```
```exitcode
0
```

<!-- test: async-sleep.a-coalesced-pass-runs-sleeping-services-in-deadline-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
**THE SAME FOR GREEN THREADS OF THEIR OWN.** Three services sleep until 1000, 800 and 600 ms after one reading of the
clock that `main` takes before the first of them arms, the longest first, so a stall of the host between two arms moves no
deadline. Each has armed its sleep and parked by the time `main` comes back from its yield, and `main` then spins past all
three deadlines on the only processor, so one lap of the scheduler finds the three due. Each service tells a collector its
tag as it resumes, so the printed number is the order they ran in: `321`, the earliest deadline first. A lap that readied
each into the processor's next-to-run slot would let each later one go ahead of those before it.
```maxon
typealias Integer = int(i64.min to i64.max)

service Order has stopPolicy Drain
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

service Sleeper has stopPolicy Drain
	let tag as Integer

	static function create(tag Integer) returns Self
		return Self{tag: tag}
	end 'create'

	export function nap(ms DurationMs, start InstantMs, order Order.handle) returns Integer
		sleep(Clock.remainingMs(start, deadlineMs: ms) as Milliseconds)
		try order.record(self.tag) otherwise panic("an open mailbox with room takes the send")
		return self.tag
	end 'nap'
end 'Sleeper'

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
	let one = spawn Sleeper.create(1)
	let two = spawn Sleeper.create(2)
	let three = spawn Sleeper.create(3)
	let start = Clock.nowMs()
	let a = try one.nap(1000, start: start, order: order.handle.clone()) otherwise panic("a send to a service that runs")
	let b = try two.nap(800, start: start, order: order.handle.clone()) otherwise panic("a send to a service that runs")
	let c = try three.nap(600, start: start, order: order.handle.clone()) otherwise panic("a send to a service that runs")
	Scheduler.yield()
	_ = hog(1200000000)
	_ = await a
	_ = await b
	_ = await c
	let seen = try await order.current() otherwise panic("the service answers")
	print("order={seen}")
	one.stop()
	two.stop()
	three.stop()
	order.stop()
	return 0
end 'main'
```
```stdout
order=321
```
```exitcode
0
```

<!-- test: async-sleep.a-coalesced-pass-tells-a-service-its-timers-in-deadline-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
**AND FOR THE MESSAGES OF TIMERS.** A service arms `Timer.notifyAfter` for 1000, 800 and 600 ms after one reading of the
clock that it takes before the first arm, the longest first, each with a message that says a tenth of its wait, so a stall
of the host between two arms moves no deadline. `main` spins past all three deadlines on the only processor. The lap that
readies `main` from its `sleep(1)` has taken the three timers, which are due before it, so their messages are queued before
anything `main` sends after. The service handles them in the order they were queued: the earliest deadline's first.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias ArmedTimers = Array with Timer

service Alarms implements Ends has stopPolicy Drain
	var timers as ArmedTimers

	static function create() returns Self
		return Self{timers: ArmedTimers.create(0)}
	end 'create'

	export function arm(mutates self) returns bool
		let start = Clock.nowMs()
		self.timers.push(Timer.notifyAfter(Clock.remainingMs(start, deadlineMs: 1000), message: self.handle.post(Alarms.Message.rang(100))))
		self.timers.push(Timer.notifyAfter(Clock.remainingMs(start, deadlineMs: 800), message: self.handle.post(Alarms.Message.rang(80))))
		self.timers.push(Timer.notifyAfter(Clock.remainingMs(start, deadlineMs: 600), message: self.handle.post(Alarms.Message.rang(60))))
		return true
	end 'arm'

	export function rang(tag Integer)
		print("{tag}\n")
	end 'rang'

	export function told() returns bool
		return true
	end 'told'

	function finish(consumes self)
		var held = self.timers
		while not held.isEmpty() 'cancel'
			let t = held.pop()
			t.cancel()
		end 'cancel'
		held.dropEmpty()
	end 'finish'
end 'Alarms'

function hog(ns DurationNanos) returns Integer
	let started = Clock.nowNanos()
	var spins = 0 as Integer
	while Clock.elapsedNanos(started) < ns 'spin'
		spins = try spins + 1 otherwise panic("out of range")
	end 'spin'
	return spins
end 'hog'

function main() returns ExitCode
	let alarms = spawn Alarms.create()
	let armed = try alarms.arm() otherwise panic("a send to a service that runs")
	_ = await armed
	_ = hog(1200000000)
	sleep(1)
	let last = try alarms.told() otherwise panic("a send to a service that runs")
	_ = await last
	alarms.stop()
	return 0
end 'main'
```
```stdout
60
80
100
```
```exitcode
0
```

<!-- test: async-sleep.a-coalesced-pass-of-two-hundred-sleepers-resumes-in-deadline-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
**AS MANY SLEEPERS AS A RUN QUEUE HAS ROOM FOR.** Two hundred coroutines sleep 201 to 400 ms, one for each
millisecond, spawned shortest first, so a stall of the host between two arms only widens the gap between their
deadlines. A fifth of a second after the last deadline one lap of the scheduler finds the two hundred due, and each
tells a service its wait as it resumes. The service counts those told after a longer wait than their own: none.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Millis = int(0 to u64.max)

service Arrivals has stopPolicy Drain
	var resumed as Integer
	var longest as Millis
	var late as Integer

	static function create() returns Self
		return Self{resumed: 0, longest: 0, late: 0}
	end 'create'

	export function record(mutates self, ms Millis)
		self.resumed = try self.resumed + 1 otherwise panic("out of range")
		if ms < self.longest 'late'
			self.late = try self.late + 1 otherwise panic("out of range")
		end 'late' else 'inOrder'
			self.longest = ms
		end 'inOrder'
	end 'record'

	export function report() returns bool
		print("resumed={self.resumed} out-of-order={self.late}\n")
		return true
	end 'report'
end 'Arrivals'

function sleeper(ms Millis, arrivals Arrivals.handle) returns Millis
	sleep(ms as Milliseconds)
	try arrivals.record(ms) otherwise panic("an open mailbox takes the send")
	return ms
end 'sleeper'

function hog(ns DurationNanos) returns Integer
	let started = Clock.nowNanos()
	var spins = 0 as Integer
	while Clock.elapsedNanos(started) < ns 'spin'
		spins = try spins + 1 otherwise panic("out of range")
	end 'spin'
	return spins
end 'hog'

function sleepersFrom(ms Millis, arrivals Arrivals.handle) returns Millis
	let own = async sleeper(ms, arrivals: arrivals.clone())
	if ms < 400 'more'
		_ = sleepersFrom(ms + 1, arrivals: arrivals)
	end 'more' else 'last'
		let busy = async hog(600000000)
		_ = await busy
	end 'last'
	return await own
end 'sleepersFrom'

function main() returns ExitCode
	let arrivals = spawn Arrivals.create()
	_ = sleepersFrom(201, arrivals: arrivals.handle.clone())
	let told = try arrivals.report() otherwise panic("a send to a service that runs")
	_ = await told
	arrivals.stop()
	return 0
end 'main'
```
```stdout
resumed=200 out-of-order=0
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
The library's `sleep` wrapper contributes no code to a program that never calls it.
See `stdlib-loading.unreached-host-sibling-still-compiles-on-wasm`.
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
