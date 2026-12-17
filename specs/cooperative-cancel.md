---
feature: cooperative-cancel
status: experimental
keywords: [cancel, promise, drop, sleep, coroutine, linear, finalizer, async]
category: concurrency
---

# Cooperative cancellation

## Documentation

Cancelling a coroutine, with `.cancel()` or by dropping its promise, never tears it down mid-frame. It marks the
coroutine cancelled, and the coroutine runs to completion through its own code. A `sleep` the coroutine is parked in
ends early, and every `sleep` it makes afterwards yields once, so its siblings run, and returns at once. A linear value the coroutine holds is consumed by its
own code, on the path the early return of the wait leads it down, so a finalizer runs and nothing leaks.

`.cancel()` on a promise that is not tied returns at once and the coroutine finishes on its own, its result discarded.
On a tied promise it waits for the coroutine to finish.

A cancel reaches the coroutines the cancelled coroutine waits on. When it is parked in an `await` or an `awaitAny`, or
enters one later, every coroutine it waits on there is cancelled too, and so on down the chain: their waits end early,
they run to the end of their own code, and the `await` returns, or the `awaitAny` gives the index of one that finished,
as it would have without the cancel.

## Tests

<!-- test: a-cancelled-coroutine-parked-in-sleep-consumes-its-linear-value -->
<!-- skip: language difference: p.cancel() waits for a coroutine that has started, where maxon's returns at once and lets the coroutine run on behind it, so what the coroutine prints after its cancel comes before what the caller prints after it (docs/DIFFERENCES.md: An async call lends its coroutine what it passes, instead of sharing it) -->
<!-- procs: 1 -->
The coroutine builds a `Resp`, parks in `sleep(20000)`, and is cancelled. The sleep ends early, the second sleep returns at once, and the coroutine's own code consumes the value: the finalizer prints and the exit code is 0.
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function peek() returns Code
		return self.code
	end 'peek'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function worker() returns Code
	let r = Resp.create(1)
	print("parking\n")
	sleep(20000)
	print("woke\n")
	sleep(20000)
	print("woke again\n")
	let n = r.peek()
	r.fin()
	return n
end 'worker'

function main() returns ExitCode
	let p = async worker()
	sleep(200)
	p.cancel()
	print("cancelled\n")
	sleep(500)
	print("done\n")
	return 0
end 'main'
```
```stdout
parking
cancelled
woke
woke again
fin 1
done
```
```exitcode
0
```

<!-- test: every-sleep-of-a-cancelled-coroutine-returns-at-once -->
<!-- procs: 1 -->
A loop of long sleeps in a cancelled coroutine runs through every iteration without waiting.
```maxon
typealias Tick = int(0 to 99)

function ticker() returns Tick
	var ticks = 0 as Tick
	for _ in 0 upto 3 'each'
		sleep(20000)
		ticks = ticks + 1
	end 'each'
	print("ticks {ticks}\n")
	return ticks
end 'ticker'

function main() returns ExitCode
	let p = async ticker()
	sleep(200)
	p.cancel()
	sleep(500)
	print("done\n")
	return 0
end 'main'
```
```stdout
ticks 3
done
```
```exitcode
0
```

<!-- test: a-sleep-of-a-cancelled-coroutine-lets-a-sibling-run-before-it-returns -->
<!-- skip: language difference: p.cancel() waits for a coroutine that has started, where maxon's returns at once and lets the coroutine run on behind it, so what the coroutine prints after its cancel comes before what the caller prints after it (docs/DIFFERENCES.md: An async call lends its coroutine what it passes, instead of sharing it) -->
<!-- procs: 1 -->
<!-- preempt: off -->
One processor and no preemption leave the cancelled coroutine's own sleeps as the only point where a sibling can run. The first sleep ends early when the coroutine is cancelled, and the second returns at once but yields once first, so the sibling spawned behind the cancelled coroutine prints before the coroutine finishes its loop.
```maxon
typealias Tick = int(0 to 99)

function ticker() returns Tick
	var ticks = 0 as Tick
	for _ in 0 upto 3 'each'
		sleep(20000)
		ticks = ticks + 1
	end 'each'
	print("ticks {ticks}\n")
	return ticks
end 'ticker'

function sibling() returns Tick
	print("sibling\n")
	return 1
end 'sibling'

function main() returns ExitCode
	let p = async ticker()
	sleep(200)
	p.cancel()
	let q = async sibling()
	_ = await q
	sleep(300)
	print("done\n")
	return 0
end 'main'
```
```stdout
sibling
ticks 3
done
```
```exitcode
0
```

<!-- test: a-cancel-reaches-the-coroutine-its-coroutine-awaits -->
The cancelled `parent` is parked in `await` of `child`, which sleeps for eight seconds. The cancel reaches `child`: its sleep ends, it finishes, and the `await` returns its value, long before the watchdog's sleep would end.
```maxon
typealias Tag = int(0 to 99)

function child() returns Tag
	sleep(8000)
	print("child woke\n")
	return 1
end 'child'

function parent() returns Tag
	let c = async child()
	let v = await c
	print("parent awaited {v}\n")
	return v
end 'parent'

function watchdog() returns Tag
	sleep(2000)
	print("watchdog\n")
	return 0
end 'watchdog'

function main() returns ExitCode
	let w = async watchdog()
	let p = async parent()
	sleep(200)
	p.cancel()
	print("cancelled\n")
	w.cancel()
	return 0
end 'main'
```
```stdout
child woke
parent awaited 1
cancelled
watchdog
```
```exitcode
0
```

<!-- test: a-cancel-reaches-the-coroutines-its-coroutine-awaits-any-of -->
The cancelled `parent` is parked in `awaitAny` over two sleeping children. The cancel reaches both: the `awaitAny` gives the index of one that finished, and the awaits that follow return at once.
```maxon
typealias Tag = int(0 to 99)

typealias Kids = Array with Promise with Tag

function child(tag Tag) returns Tag
	sleep(8000)
	return tag
end 'child'

function parent() returns Tag
	var kids = Kids.create(0)
	kids.push(async child(1))
	kids.push(async child(2))
	_ = kids.awaitAny()
	var sum = 0 as Tag
	for k in kids.drain() 'each'
		sum = try sum + await k otherwise sum
	end 'each'
	print("parent sum {sum}\n")
	return sum
end 'parent'

function watchdog() returns Tag
	sleep(2000)
	print("watchdog\n")
	return 0
end 'watchdog'

function main() returns ExitCode
	let w = async watchdog()
	let p = async parent()
	sleep(200)
	p.cancel()
	print("cancelled\n")
	w.cancel()
	return 0
end 'main'
```
```stdout
parent sum 3
cancelled
watchdog
```
```exitcode
0
```

<!-- test: a-cancel-reaches-every-coroutine-down-a-chain-of-awaits -->
`top` awaits `middle`, which awaits `bottom`, which sleeps. The cancel of `top` reaches `middle`, and through it `bottom`, whose sleep ends; each then finishes in turn.
```maxon
typealias Tag = int(0 to 99)

function bottom() returns Tag
	sleep(8000)
	print("bottom woke\n")
	return 1
end 'bottom'

function middle() returns Tag
	let b = async bottom()
	let v = await b
	print("middle awaited {v}\n")
	return v
end 'middle'

function top() returns Tag
	let m = async middle()
	let v = await m
	print("top awaited {v}\n")
	return v
end 'top'

function watchdog() returns Tag
	sleep(2000)
	print("watchdog\n")
	return 0
end 'watchdog'

function main() returns ExitCode
	let w = async watchdog()
	let t = async top()
	sleep(200)
	t.cancel()
	print("cancelled\n")
	w.cancel()
	return 0
end 'main'
```
```stdout
bottom woke
middle awaited 1
top awaited 1
cancelled
watchdog
```
```exitcode
0
```

<!-- test: a-coroutine-cancelled-before-its-await-cancels-what-it-awaits -->
`parent` is cancelled while it sleeps, before it awaits `child`. Its sleep ends, and its `await` of `child`, entered after the cancel, cancels `child` before it waits, so the child's sleep ends too.
```maxon
typealias Tag = int(0 to 99)

function child() returns Tag
	sleep(8000)
	print("child woke\n")
	return 1
end 'child'

function parent() returns Tag
	let c = async child()
	sleep(8000)
	print("parent awaits\n")
	let v = await c
	print("parent awaited {v}\n")
	return v
end 'parent'

function watchdog() returns Tag
	sleep(2000)
	print("watchdog\n")
	return 0
end 'watchdog'

function main() returns ExitCode
	let w = async watchdog()
	let p = async parent()
	sleep(200)
	p.cancel()
	print("cancelled\n")
	w.cancel()
	return 0
end 'main'
```
```stdout
parent awaits
child woke
parent awaited 1
cancelled
watchdog
```
```exitcode
0
```
