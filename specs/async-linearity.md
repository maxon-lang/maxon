---
feature: async-linearity
status: stable
keywords: [async, await, coroutine, promise, linearity, E3100, E3142, E3102, ownership]
category: concurrency
---

# Async / Await — linear await (E3100)

## Documentation

`await` is **linear**: a promise is awaited **at most once** on any single flow path. The coroutine hands its
result over at the await, so a second await of the same promise would take a result the promise no longer holds.
A second await that is **reachable** from a first is therefore a compile error: the double consume is made
*unrepresentable* rather than survived at runtime.

A promise has one owner. `let q = p` moves the promise into `q`, so a use of `p` afterwards is a use of a moved
value; the coroutine is awaited once, through `q`. Assigning a new `async` call to a binding starts a new
coroutine, so awaiting that binding again is the first await of the new one.

### Which code speaks: E3142, E3102 and E3100 divide this family

- **E3142: "this promise was already consumed"** is the ordinary answer. The two consumes that hand a promise back
  (`await` / `try await`, and `.cancel()`) mark the promise consumed, so any later use of its name is refused at
  the name: a second `await`, a `cancel` after an `await`, and equally a NON-consuming read like `q.isComplete()`.
- **E3102: "use of moved value"** is for a promise that was handed to another OWNER rather than consumed: bound to
  another name, passed as a call argument, stored into a container or a union payload.
- **E3100: "this promise has already been awaited"** is the flow-sensitive backstop for the consume no later use
  shows: a **single lexical `await` inside a loop**, over a promise started outside it, which consumes the promise
  on every iteration. There is no second read for a use guard to reject; only reachability across the back edge
  finds it.

All three refuse the program, and the caret is on the offending line in each. What differs is which sentence
describes what the author wrote.

The check is **flow-sensitive reachability**, not lexical position, and it has to be in both directions:

- two awaits of one promise in **mutually exclusive** branches are each the only await on their own path, and are
  allowed;
- a **single** `await` in a loop, over a promise started **outside** the loop, awaits the same promise on every
  iteration, and is refused.

These cases are the scalar twins of the linearity tests in `specs/async-await.md`: the rule is structural and
fires identically for a scalar promise.

## Tests

<!-- test: async-linearity.error.double-await -->
`await` is linear: awaiting one promise twice in straight-line code is refused at the second await.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	let a = await p
	let b = await p
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:10:16: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.error.double-await-in-loop -->
The check is flow-sensitive, and this is why it must be. There is exactly ONE `await` here lexically, so
a "have I seen this promise awaited before?" check finds nothing — but it sits in a loop over a promise
spawned OUTSIDE the loop, so it awaits the same green thread every iteration. Reachability catches it:
the await is reachable from itself across the back-edge, without re-passing the `async` that would re-arm it.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	var i = 0 as Integer
	var acc = 0 as Integer
	while i < 3 'loop'
		let s = await p
		acc = try acc + s otherwise panic("out of range")
		i = i + 1
	end 'loop'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3100: specs/async-linearity/async-linearity.error.double-await-in-loop.maxon:12:17: this promise has already been awaited: 'await' is linear — a promise is awaited exactly once, because the awaited thunk hands its result over and a second await would release it twice
```

<!-- test: async-linearity.error.a-promise-moved-to-another-name-is-not-awaited-through-the-first -->
A promise has one owner. `let q = p` moves the promise into `q`, so awaiting `p` afterwards is a use of a moved value; the coroutine is awaited once, through `q`.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	let q = p
	let a = await p
	let b = await q
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:10:16: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: async-linearity.error.a-promise-moved-to-another-name-in-a-branch-is-not-awaited-through-the-first -->
The same move, made in a different block from the `async` that started the coroutine: `let q = p` inside the branch moves the promise, and awaiting `p` there is a use of a moved value. The path that skips the branch awaits `p` itself.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function cond() returns bool
	return true
end 'cond'

function main() returns ExitCode
	let p = async makeValue()
	if cond() 'branch'
		let q = p
		let a = await p
		let b = await q
		return try (a + b) as ExitCode otherwise panic("out of range")
	end 'branch'
	let c = await p
	return try c as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:15:17: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: async-linearity.a-promise-moved-to-another-name-leaves-the-first-name-free-to-start-a-new-coroutine -->
Moving a promise into `q` leaves `p` free to be assigned a new `async` call. Each coroutine is awaited once: the first through `q`, the second through `p`.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 21
end 'makeValue'

function main() returns ExitCode
	var p = async makeValue()
	let q = p
	p = async makeValue()
	let a = await q
	let b = await p
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: async-linearity.error.double-await-after-ternary-arm -->
An `await` in one ternary arm does NOT make the promise spent on the path where that arm was not taken —
but the await AFTER the ternary is reachable from the arm that WAS taken, so on that path the thread is
awaited twice. Exclusivity buys the arms nothing here: reachability decides, and the arm reaches the tail.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 21
end 'makeValue'

function no() returns bool
	return false
end 'no'

function main() returns ExitCode
	let p = async makeValue()
	let v = (await p) if no() else 0
	let w = await p
	return try (v + w) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:14:16: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.await-in-exclusive-branches -->
Two awaits of one promise in MUTUALLY EXCLUSIVE branches are each the only await on their own path, and
are allowed. A lexical "already awaited" check would reject this valid program; reachability does not,
because neither await can reach the other.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 21
end 'makeValue'

function no() returns bool
	return false
end 'no'

function main() returns ExitCode
	let p = async makeValue()
	if no() 'branch'
		let a = await p
		return try a as ExitCode otherwise panic("out of range")
	end 'branch'
	let b = await p
	return try (b + 1) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
22
```

<!-- test: async-linearity.await-in-an-arm-that-returns -->
⭐⭐ **THE SAME EXCLUSIVITY, THROUGH A `match` — AND IT DEPENDS ON THE ARM ORDER FOR NOTHING.** An arm that
awaits and then RETURNS contributes no edge to the merge, so the thread it spent is spent on ITS path and
on no other; the `await` after the `match` is the only one on the path that reaches it.

⚠ **THE `if` TWIN ABOVE CANNOT SEE THIS, WHICH IS WHY BOTH ARE HERE.** A `match` restores its entry state
at the START of each arm and never after the last one, so the last arm's own consumes are still live when
the merge runs — and the merge ASSIGNS from the reaching edges, the way the `movedFrom` bits beside them
are, rather than UNIONING onto that state. A union would refuse this program **E3142** with the awaiting
arm written LAST and compile it with the two arms swapped. A settle rule that reads the arm order is not a
settle rule.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 21
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	var x = 1 as Integer
	match x 'pick'
		1 then x = 2
		default then return try (await p) as ExitCode otherwise panic("out of range")
	end 'pick'
	let a = await p
	return try (a + x) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
23
```

<!-- test: async-linearity.rearm-after-await -->
Reassigning a promise binding RE-ARMS it: `p` now names a new green thread, so awaiting it again is the
first await of that thread, not a second await of the old one. The linear check refuses a second await
of one thread, not a second `await p` in the text.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 21
end 'makeValue'

function main() returns ExitCode
	var p = async makeValue()
	let a = await p
	p = async makeValue()
	let b = await p
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: async-linearity.await-aliased-loop-element -->
A loop that re-arms the promise each iteration, WITH an alias inside the loop. Every iteration spawns a
fresh thread and awaits it exactly once through `q`, so the single `await q` is one await per promise,
not N awaits of one. This is the case an over-eager check breaks: the alias unifies `p` and `q`, and the
re-arm — re-passing the promise's definition on the back-edge — is what keeps the single await legal.
```maxon
function makeValue(i Integer) returns Integer
	Scheduler.yield()
	return i
end 'makeValue'

function main() returns ExitCode
	var i = 0 as Integer
	var acc = 0 as Integer
	while i < 3 'await'
		let p = async makeValue(i)
		let q = p
		let s = await q
		acc = try acc + s otherwise panic("out of range")
		i = i + 1
	end 'await'
	return try acc as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
3
```

<!-- test: async-linearity.await-in-ternary-arms -->
The two arms of a ternary are MUTUALLY EXCLUSIVE — only the selected arm is evaluated — so an `await` in
each is the only await on its own path, exactly as in an `if`/`else`. The reachability check reads the
arms as the separate branches they lower to, not as one straight-line block.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 21
end 'makeValue'

function no() returns bool
	return false
end 'no'

function main() returns ExitCode
	let p = async makeValue()
	let v = (await p) if no() else (await p)
	return try (v + 1) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
22
```

<!-- test: async-linearity.a-promise-moved-to-another-name-is-awaited-through-the-new-name-in-both-ternary-arms -->
The alias half of the previous case: after `let q = p` the owner is `q`, and the two exclusive arms of a conditional expression each await it, which is one await per path. Only the arm taken runs, so the coroutine is awaited once whichever arm that is.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 21
end 'makeValue'

function no() returns bool
	return false
end 'no'

function main() returns ExitCode
	let p = async makeValue()
	let q = p
	let v = (await q) if no() else (await q)
	print("{try v + 1 otherwise panic("out of range")}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
22
```
```exitcode
0
```

<!-- test: async-linearity.error.a-promise-moved-to-another-name-is-not-awaited-through-the-first-in-a-conditional-arm -->
The same move, then an await of `p` in an arm of a conditional expression: that is a use of a moved value in the arm, whichever arm is taken. `q` is awaited after it.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 21
end 'makeValue'

function no() returns bool
	return false
end 'no'

function main() returns ExitCode
	let p = async makeValue()
	let q = p
	let v = (await p) if no() else 0
	let w = await q
	return try (v + w) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:14:17: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: async-linearity.error.a-moved-promise-is-not-read-through-its-first-name -->
A promise has one owner, so `let q = p` leaves `p` without one. Awaiting `q` and then reading `p.isComplete()`, a read that consumes nothing, is a use of a moved value: no name of a coroutine that has been awaited is read.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	let q = p
	let a = await q
	let done = 1 if p.isComplete() else 0
	return try (a + done) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:11:18: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: async-linearity.error.a-moved-promise-is-not-read-after-its-new-name-cancels -->
The same hole down the `cancel` road: `let q = p` leaves `p` without an owner, `q.cancel()` renounces the coroutine, and reading `p.isComplete()` afterwards is a use of a moved value whichever way the coroutine ended. `cancel` is not a weaker consume than `await`: the coroutine is gone either way.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	let q = p
	q.cancel()
	let done = 1 if p.isComplete() else 0
	return try (7 + done) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:11:18: use of moved value 'p': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: async-linearity.error.a-promise-is-not-read-after-its-cancel -->
A cancelled promise is consumed: `cancel` renounces the coroutine and gives its thread back, so reading `p.isComplete()` afterwards, a read that consumes nothing, still reads a thread that is no longer there.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	p.cancel()
	let done = 1 if p.isComplete() else 0
	return try (7 + done) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:10:18: this promise was already consumed by an earlier 'cancel': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.error.cancel-twice -->
`cancel` is linear for the reason `await` is: it renounces the coroutine and its record goes back to the
free list (`asyncCancel`, `putFreeGreen`), so a second one hands the allocator a slot it has already taken
back.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	p.cancel()
	p.cancel()
	return 0 as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:10:2: this promise was already consumed by an earlier 'cancel': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.error.await-then-cancel -->
The two consumes are ONE consume between them, not one each — cancelling what you have already awaited
is a second reclaim of one thread. This is the case that makes the rule a property of the PROMISE
rather than of either keyword.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	let a = await p
	p.cancel()
	return try a as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:10:2: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.error.cancel-then-await -->
And the other order. A cancelled promise has no result to hand over — awaiting it would park on a thread
whose struct is on the free list.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	p.cancel()
	let a = await p
	return try a as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:10:16: this promise was already consumed by an earlier 'cancel': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```
