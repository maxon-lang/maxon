---
feature: scheduler-yield
status: stable
keywords: [runtime, yield, green-threads, scheduler, concurrency, async, cooperative]
category: concurrency
---

# `Scheduler.yield()` — the cooperative yield

## Documentation

`Scheduler.yield()` hands the CPU to the next runnable green thread and returns when the caller's turn comes
round again. It is the explicit form of the thing `async`/`await` and `sleep` do implicitly: a point at which
the calling green thread stops occupying the scheduler so that other work can progress.

```text
function main() returns ExitCode
	Scheduler.yield()
	return 0
end 'main'
```

It takes no arguments, returns nothing, and never throws. `Scheduler` is a namespace rather than a value — it
has no fields and is never constructed, so every member is `static`.

### What it promises

The next runnable green thread takes over, and the caller resumes exactly where it left off once its turn
comes round again — **behind** everything that was already runnable, never ahead of it. A yield that returned
the caller to the front of the queue would be no yield at all: it would hand the processor straight back to
the thread that just gave it up. **If nothing else is runnable it returns promptly and the caller simply
continues** — a yield never blocks waiting for work to appear.

`main` is an ordinary green thread, so a yield taken there takes the same road as one taken anywhere else —
which is why `Scheduler.yield()` needs no separate spelling for it.

That makes `Scheduler.yield()` the right primitive for a wait loop that has something to re-check:

```text
while not ready 'spin'
	Scheduler.yield()
end 'spin'
```

Such a loop is a busy wait that **makes progress**: each yield lets other green threads run and lets the
runtime notice work that has become due, so whatever the loop is waiting for can actually happen. It is not a
substitute for `await` or `sleep`, which are the *blocking* waits and which cost no CPU while they wait.

That holds on one processor when the awaited answer is a service's, and the service is a machine back from a
kernel call whose processor the monitor took: it waits to be handed a processor, and a yield — or a preemption,
for a wait that never yields — hands it the one the waiting strand holds.

### It is not `sleep(0)`

`sleep(ms)` parks the calling green thread on a timer and resumes it once the deadline passes, so even
`sleep(0)` occupies a timer entry for the round trip. `Scheduler.yield()` occupies none: it only re-queues the
caller instead. A program may therefore yield as often as it likes without competing for the
timer store, which matters precisely when many green threads are yielding at once.

### It is safe outside any async context

Calling it from a program that has never spawned anything is well defined: the scheduler is up before `main`
runs, `main` is its only green thread, and a yield with nothing else runnable comes straight back. It goes
behind nothing on the global queue and pays the wake any global put does (Go's `goschedImpl`), so above one
processor that wake may start an idle machine and `main` may resume on another OS thread. This is what lets
library code yield without first asking whether its caller happens to be concurrent.

### It is a wait point of a coroutine

A function that calls `Scheduler.yield()` **yields**: the members of its strand that wait run first, else the
runnable green threads. `async` accepts such a function, and accepts one that never waits as well (its coroutine
simply runs when the caller next waits).

## Tests

<!-- test: scheduler-yield.sibling-runs -->
The discriminating case: a yield really does hand the processor to a SIBLING that would not otherwise run
first. `spinner` is created FIRST, so it is the member of `main`'s strand that runs first once `main` parks on
its await; it yields a thousand times and then asks a `Flag` service whether `setter` ever set it. `setter` sends its set as its
first act, so the only question the exit code answers is whether `spinner`'s yields let it in. `3` (`1` seen +
`2` acknowledged) means they did; `2` means a thousand yields went by and the sibling never got a turn.

**Creation order is what makes it a test rather than a coincidence.** A strand runs its members in the order
they were readied, so a spinner created AFTER the setter would find the flag already set whether or not its
yields did anything, and the case would pass with the yield removed. Checked the only way this claim can be:
with the thousand yields taken out, this case reads `2`.
```maxon
typealias Integer = int(i64.min to i64.max)
service Flag
	var value as Integer
	static function create() returns Self
		return Self{value: 0}
	end 'create'
	export function set(mutates self, next Integer)
		self.value = next
	end 'set'
	export function current() returns Integer
		return self.value
	end 'current'
end 'Flag'
function setter(flag Flag.handle) returns Integer
	try flag.set(1) otherwise panic("an open mailbox with room takes the send")
	Scheduler.yield()
	return 2
end 'setter'
function spinner(flag Flag.handle) returns Integer
	for _ in 0 upto 1000 'spin'
		Scheduler.yield()
	end 'spin'
	let asked = try flag.current() otherwise panic("an open mailbox with room takes the send")
	return await asked
end 'spinner'
function main() returns ExitCode
	let flag = spawn Flag.create()
	let p1 = async spinner(flag.handle)
	let p2 = async setter(flag.handle)
	let seen = await p1
	let ack = await p2
	flag.handle.shutdown()
	flag.wait()
	return try (seen + ack) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: scheduler-yield.nothing-runnable -->
Yielding with nobody to yield to PROCEEDS rather than blocking. The coroutine is the only runnable member of
`main`'s strand — `main` is parked on its await — so each of its yields finds nothing else to run and comes
straight back; the thread runs to completion and its value is awaited normally.
```maxon
typealias Integer = int(i64.min to i64.max)

function lonely() returns Integer
	var i = 0 as Integer
	while i < 100 'l'
		Scheduler.yield()
		i = i + 1
	end 'l'
	return 7
end 'lonely'

function main() returns ExitCode
	let p = async lonely()
	return try await p as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: scheduler-yield.spin-wait-from-main -->
**A spin-wait on the MAIN thread makes progress.** `main` is a green thread like any other, so a yield taken
there puts it behind its strand's runnable members exactly as a yield from a coroutine does, and `worker`
gets its turn. This is the case that makes `while not ready { Scheduler.yield() }` usable
from `main`, and the exit code distinguishes the two outcomes exactly: `8` means the worker ran during the
spin, `7` means a thousand yields went by without it running once. The worker reports itself through a `Flag`
service that `main` asks once the spin is over; with the yields taken out this case reads `7`.
```maxon
typealias Integer = int(i64.min to i64.max)
service Flag
	var value as Integer
	static function create() returns Self
		return Self{value: 0}
	end 'create'
	export function set(mutates self, next Integer)
		self.value = next
	end 'set'
	export function current() returns Integer
		return self.value
	end 'current'
end 'Flag'
function worker(progressed Flag.handle) returns Integer
	try progressed.set(1) otherwise panic("an open mailbox with room takes the send")
	Scheduler.yield()
	return 7
end 'worker'
function main() returns ExitCode
	let progressed = spawn Flag.create()
	let p = async worker(progressed.handle)
	for _ in 0 upto 1000 'spin'
		Scheduler.yield()
	end 'spin'
	let asked = try progressed.current() otherwise panic("an open mailbox with room takes the send")
	let seen = await asked
	let done = await p
	progressed.handle.shutdown()
	progressed.wait()
	return try (seen + done) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
8
```

<!-- test: scheduler-yield.outside-async-context -->
A yield from a program that never spawned anything is INERT — not a crash, and not a hang. This is the case
library code depends on: it may yield without knowing whether its caller is concurrent.
```maxon
function main() returns ExitCode
	Scheduler.yield()
	Scheduler.yield()
	Scheduler.yield()
	return 3
end 'main'
```
```exitcode
3
```

<!-- test: scheduler-yield.satisfies-async -->
`Scheduler.yield()` is a yield point, so `async` over a function whose only concession to the scheduler is a
yield is ACCEPTED, and the value still comes back through `await` unchanged.
```maxon
typealias Integer = int(i64.min to i64.max)

function computeThenYield(n Integer) returns Integer
	let squared = try n * n otherwise panic("out of range")
	Scheduler.yield()
	return squared
end 'computeThenYield'

function main() returns ExitCode
	let p = async computeThenYield(6)
	return try await p as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
36
```

<!-- test: scheduler-yield.managed-across-yield -->
A managed value held ACROSS a yield survives it and is released exactly once. The green thread suspends and
resumes in the middle of the String's lifetime, so a yield that lost or double-counted the frame's ownership
would show up here as a wrong answer or as a leak (exit 101).
```maxon
typealias Integer = int(i64.min to i64.max)

function held() returns Integer
	let label = "green"
	var i = 0 as Integer
	while i < 50 'l'
		Scheduler.yield()
		i = i + 1
	end 'l'
	return label.count()
end 'held'

function main() returns ExitCode
	let p = async held()
	let n = await p
	let echo = "green"
	Scheduler.yield()
	return try (n + (echo.count() as Integer)) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
10
```

<!-- test: scheduler-yield.spin-wait-hands-its-processor-to-a-machine-regaining-one -->
<!-- procs: 1 -->
<!-- stdin: after "S: reader is in the kernel" -->
**A SPIN-WAIT THAT YIELDS GIVES ITS PROCESSOR TO A MACHINE WAITING TO REGAIN ONE.** At one processor `reader`
enters a blocking `stdin` read, the monitor takes its processor and a second machine runs `main`. `main` prints
`S: reader is in the kernel` only once `reader` has published that it is about to read, and the harness feeds the
line only after that print, so the read cannot return before `main` is running on the taken processor. When it
does return, `reader`'s machine holds a green thread and no processor: it waits to be handed one, and the only
processor belongs to `main`, which spins on `Scheduler.yield()` until `reader` has answered. `reader` publishes
through a `Stage` service that `main` asks, and `main` reads `reader`'s own promise with the non-blocking peek, so it never parks.

⇒ **A yield that came straight back to the same processor would starve `reader` for ever**, because `main` never
parks and the answer it waits for is `reader`'s to give: the case would read a timeout, never a wrong number.
`Scheduler.yield()` therefore hands the processor over, and `main`'s next turn comes round after `reader` has
answered.
```maxon
typealias Integer = int(i64.min to i64.max)
let reading = 1 as Integer
function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives ""
	end 'read'
end 'textOf'
service Stage
	var value as Integer
	static function create() returns Self
		return Self{value: 0}
	end 'create'
	export function set(mutates self, next Integer)
		self.value = next
	end 'set'
	export function current() returns Integer
		return self.value
	end 'current'
end 'Stage'
service Reader
	var id as Integer
	static function create() returns Self
		return Self{id: 0}
	end 'create'
	export function read(stage Stage.handle) returns Integer
		try stage.set(reading) otherwise panic("an open mailbox with room takes the send")
		var input = Console.stdin()
		let line = textOf(try input.readLine() otherwise LineOrEnd.ended)
		return line.count()
	end 'read'
end 'Reader'
function stageNow(stage Stage.handle) returns Integer
	let asked = try stage.current() otherwise panic("an open mailbox with room takes the send")
	while not asked.isComplete() 'wait'
		Scheduler.yield()
	end 'wait'
	return await asked
end 'stageNow'
function main() returns ExitCode
	let stage = spawn Stage.create()
	let reader = spawn Reader.create()
	let answer = try reader.read(stage.handle) otherwise panic("an open mailbox with room takes the send")
	while stageNow(stage.handle) < reading 'untilReading'
		Scheduler.yield()
	end 'untilReading'
	print("S: reader is in the kernel\n")
	while not answer.isComplete() 'untilAnswered'
		Scheduler.yield()
	end 'untilAnswered'
	let n = await answer
	stage.handle.shutdown()
	stage.wait()
	reader.handle.shutdown()
	reader.wait()
	print("answered {n}\n")
	return 0
end 'main'
```
```stdout
S: reader is in the kernel
answered 5
```
```exitcode
0
```

<!-- test: scheduler-yield.spin-wait-with-a-sibling-hands-its-processor-over -->
<!-- procs: 1 -->
<!-- stdin: after "S: reader is in the kernel" -->
The previous case with a sibling in the spinner's strand: `main` and the coroutine it starts both spin on
`Scheduler.yield()`, so each yield finds a runnable sibling and would keep the processor within the strand
for as long as the pair keeps yielding. A machine waiting to regain a processor takes it at the next yield all
the same, and `reader` answers. The coroutine and `main` ask a `Stage` service that `reader` sets, yielding while an answer is outstanding.
```maxon
typealias Integer = int(i64.min to i64.max)
let reading = 1 as Integer
let answered = 2 as Integer
function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives ""
	end 'read'
end 'textOf'
service Stage
	var value as Integer
	static function create() returns Self
		return Self{value: 0}
	end 'create'
	export function set(mutates self, next Integer)
		self.value = next
	end 'set'
	export function current() returns Integer
		return self.value
	end 'current'
end 'Stage'
service Reader
	var id as Integer
	static function create() returns Self
		return Self{id: 0}
	end 'create'
	export function read(stage Stage.handle) returns Integer
		try stage.set(reading) otherwise panic("an open mailbox with room takes the send")
		var input = Console.stdin()
		let line = textOf(try input.readLine() otherwise LineOrEnd.ended)
		try stage.set(answered) otherwise panic("an open mailbox with room takes the send")
		return line.count()
	end 'read'
end 'Reader'
function stageNow(stage Stage.handle) returns Integer
	let asked = try stage.current() otherwise panic("an open mailbox with room takes the send")
	while not asked.isComplete() 'wait'
		Scheduler.yield()
	end 'wait'
	return await asked
end 'stageNow'
function spinner(stage Stage.handle) returns Integer
	while stageNow(stage) < answered 'spin'
		Scheduler.yield()
	end 'spin'
	return stageNow(stage)
end 'spinner'
function main() returns ExitCode
	let stage = spawn Stage.create()
	let reader = spawn Reader.create()
	let answer = try reader.read(stage.handle) otherwise panic("an open mailbox with room takes the send")
	let sibling = async spinner(stage.handle)
	while stageNow(stage.handle) < reading 'untilReading'
		Scheduler.yield()
	end 'untilReading'
	print("S: reader is in the kernel\n")
	while not answer.isComplete() 'untilAnswered'
		Scheduler.yield()
	end 'untilAnswered'
	let seen = await sibling
	let n = await answer
	stage.handle.shutdown()
	stage.wait()
	reader.handle.shutdown()
	reader.wait()
	print("answered {n} seen {seen}\n")
	return 0
end 'main'
```
```stdout
S: reader is in the kernel
answered 5 seen 2
```
```exitcode
0
```

<!-- test: scheduler-yield.a-preempted-spin-hands-its-processor-to-a-machine-regaining-one -->
<!-- procs: 1 -->
<!-- stdin: after "S: reader is in the kernel" -->
The same shape with no yield in the wait at all: `main` busy-waits on the peek of a `Stage` service's answer and then of `reader`'s promise, and the monitor's preemption is what
takes its processor, so it is a preemption that has to hand the processor to the machine regaining one.
```maxon
typealias Integer = int(i64.min to i64.max)
typealias AnswerPromise = Promise with Integer
let reading = 1 as Integer
function textOf(read LineOrEnd) returns String
	return match read 'read'
		line(text) gives text.clone()
		ended gives ""
	end 'read'
end 'textOf'
service Stage
	var value as Integer
	static function create() returns Self
		return Self{value: 0}
	end 'create'
	export function set(mutates self, next Integer)
		self.value = next
	end 'set'
	export function current() returns Integer
		return self.value
	end 'current'
end 'Stage'
service Reader
	var id as Integer
	static function create() returns Self
		return Self{id: 0}
	end 'create'
	export function read(stage Stage.handle) returns Integer
		try stage.set(reading) otherwise panic("an open mailbox with room takes the send")
		var input = Console.stdin()
		let line = textOf(try input.readLine() otherwise LineOrEnd.ended)
		return line.count()
	end 'read'
end 'Reader'
function busyUntilReading(stage Stage.handle) returns Integer
	var seen = 0 as Integer
	var polls = 0 as Integer
	while seen < reading 'ask'
		let asked = try stage.current() otherwise panic("an open mailbox with room takes the send")
		while not asked.isComplete() 'busy'
			polls = try polls + 1 otherwise panic("out of range")
		end 'busy'
		seen = await asked
	end 'ask'
	return polls
end 'busyUntilReading'
function busyUntilAnswered(answer AnswerPromise) returns Integer
	var polls = 0 as Integer
	while not answer.isComplete() 'busy'
		polls = try polls + 1 otherwise panic("out of range")
	end 'busy'
	return polls
end 'busyUntilAnswered'
function main() returns ExitCode
	let stage = spawn Stage.create()
	let reader = spawn Reader.create()
	let answer = try reader.read(stage.handle) otherwise panic("an open mailbox with room takes the send")
	_ = busyUntilReading(stage.handle)
	print("S: reader is in the kernel\n")
	_ = busyUntilAnswered(answer)
	let n = await answer
	stage.handle.shutdown()
	stage.wait()
	reader.handle.shutdown()
	reader.wait()
	print("answered {n}\n")
	return 0
end 'main'
```
```stdout
S: reader is in the kernel
answered 5
```
```exitcode
0
```
