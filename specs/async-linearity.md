---
feature: async-linearity
status: stable
keywords: [async, await, green-threads, promise, linearity, E3100, ownership]
category: concurrency
---

# Async / Await — linear await (E3100)

## Documentation

`await` is **linear**: the green thread a promise names is awaited **at most once** on any single flow
path. The awaited thunk owns its result and hands it over at the await, so a second await of the same
thread would take a second reference to a payload the thunk only ever owned once — the two releases
underflow the refcount and free it twice. A second await that is **reachable** from a first is therefore
a compile error, **E3100** — the double free is made *unrepresentable* rather than survived at runtime.

Linearity is a property of the **green thread**, not of the identifier text or the promise's SSA value.
In the compiler the promise's SSA `ValueId` already *is* the stable thread identity: an alias (`let q = p`) binds
`q` to `p`'s value verbatim, and a cross-block read resolves to that same value — so awaiting through
either name awaits the one thread. Re-arming a binding (`p = async g()`) mints a **new** thread, so
awaiting it again is the first await of *that* thread, not a second await of the old one.

### Which code speaks — E3142, E3102 and E3100 divide this family, and the division is deliberate

**WRITTEN ONCE, HERE**, because the rule belongs to the rule's own spec and not beside each case that
reaches it.

- **E3142 — "this promise was already consumed"** is the ordinary answer, and the one the parser gives. The
  two consumes that hand the thread back to the RUNTIME (`await` / `try await`, and `.cancel()`) record the
  consume against the green thread's own identity, so **any later use of any name that spells that thread**
  is refused at the name — a second `await`, a `cancel` after an `await`, and equally a NON-consuming read
  like `q.isComplete()`, which no linearity check could ever see. Because it is keyed on the thread and not on a
  binding, an **alias** (`let q = p`) is covered by the same record as the binding that spawned it.
- **E3102 — "use of moved value"** stays for a promise that was handed to another OWNER rather than
  reclaimed: passed as a call argument, stored into a container or a union payload. The thread is alive and
  someone else has it, which is exactly what that sentence says.
- **E3100 — "this promise has already been awaited"** stays as the flow-sensitive backstop for the consume
  the parser cannot see: a **single lexical `await` inside a loop**, over a promise spawned outside it,
  which consumes one thread on every iteration. There is no second read for a use guard to reject; only
  reachability across the back edge finds it.

All three refuse the program, and the caret is on the offending line in each — what differs is which
sentence describes what the author actually wrote.

The check is **flow-sensitive reachability**, not lexical position, and it has to be in both directions:

- two awaits of one promise in **mutually exclusive** branches are each the only await on their own
  path, and are allowed — neither can reach the other;
- a **single** `await` sitting in a loop, over a promise spawned **outside** the loop, awaits the same
  thread on every iteration — the await is reachable from itself across the back-edge, and is refused.

These cases are **scalar twins** of `specs/async-await.md`'s linearity tests, which gate on `File.exists`;
the linearity rule is structural and fires identically for a scalar promise.

**Targets — the green-thread substrate gate; see `async-scheduler.md`'s *Targets* section for the one
statement of it.** These cases spawn and await, so they reach the scheduler's entries, which every native
lane provides and wasm32-wasi refuses with `E3104`.

⚠⚠ **THE RULE IS TARGET-NEUTRAL, AND SO IS EVERY CASE.** A legal `async` spawn needs a callee that YIELDS
(`E3073` otherwise), the only yield primitive is `Scheduler.yield()`, and that lowers to `__gt_resched`. So on
wasm32-wasi the thunk reaches a gated construct no matter how it is written, but `E3104` is reported only when
the program has no other diagnostic, so the `E3100` a case exists to pin prints alone and no case carries a
marker.

## Tests

<!-- test: async-linearity.error.double-await -->
<!-- positions: moved -->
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
<!-- positions: moved -->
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
error E3100: <fragment>:12:11: this promise has already been awaited: 'await' is linear — a promise is awaited exactly once, because the awaited thunk hands its result over and a second await would release it twice
```

<!-- test: async-linearity.error.double-await-through-alias -->
<!-- skip: language difference: a value has one owner, so binding a promise to another name moves it and a later use of the first name is a use of a moved value, where maxon's second name is an alias of the same green thread (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
Linearity is a property of the GREEN THREAD, not of the identifier text. `let q = p` gives one green
thread a second name; awaiting through both names awaits it twice. In the compiler `q` and `p` are the SAME SSA
value, so the second await is refused with no thread-id sidetable — the value IS the thread's identity.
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
	return (a + b) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:11:16: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.error.double-await-through-alias-in-branch -->
<!-- skip: language difference: a value has one owner, so binding a promise to another name moves it and a later use of the first name is a use of a moved value, where maxon's second name is an alias of the same green thread (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The same alias, made in a DIFFERENT block from the `async` that spawned the thread. A cross-block read
of the promise resolves to the same SSA value it was spawned as (there is no re-tag), so `p` and `q`
inside the branch name one thread — and awaiting both is the second await it is.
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
		return (a + b) as ExitCode
	end 'branch'
	return 0 as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:16:17: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.error.double-await-alias-outlives-rebind -->
<!-- skip: language difference: a value has one owner, so binding a promise to another name moves it and a later use of the first name is a use of a moved value, where maxon's second name is an alias of the same green thread (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
Re-arming `p` does NOT end the first thread's life while `q` still names it. The reachability walk stops
a path only when the promise's DEFINITION is re-passed (a re-arm); reassigning `p` mints a NEW value, so
`q` still names the first thread when it is awaited — and that await is the second one, refused.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 21
end 'makeValue'

function main() returns ExitCode
	var p = async makeValue()
	let q = p
	let a = await p
	p = async makeValue()
	let b = await q
	let c = await p
	return (a + b + c) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:12:16: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.error.double-await-after-ternary-arm -->
<!-- positions: moved -->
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

<!-- test: async-linearity.await-aliased-in-ternary-arms -->
<!-- skip: language difference: a value has one owner, so binding, storing or passing it moves it, where maxon shares it by a reference count (README, Where it differs from Maxon: A value has one owner) -->
The same, through an ALIAS: `p` and `q` are one green thread under two names, and the two arms await it
through different names. Linearity keys on the THREAD, so it sees one thread awaited in each of two
exclusive arms — one await per path, and legal. This is the intersection of the two facts that must both
hold: the alias must UNIFY (or `await p; await q` in sequence would double-free), and the arms must stay
EXCLUSIVE (or unifying them would reject this).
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
	let v = (await p) if no() else (await q)
	return (v + 1) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
22
```

<!-- test: async-linearity.error.use-after-await-through-alias -->
<!-- skip: language difference: a value has one owner, so binding a promise to another name moves it and a later use of the first name is a use of a moved value, where maxon's second name is an alias of the same green thread (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
⭐ **A CONSUME POISONS EVERY NAME THAT SPELLS THE THREAD, NOT ONLY THE ONE THAT OWNS IT.** `let q = p`
enrols no second owner — `q` simply reads `p`'s value — so a consume that poisoned only the owned-set
entry would leave `q` fully live over a green thread the runtime has already reclaimed, and
`isComplete()` would answer off a GT struct already back on the scheduler's free list — no diagnostic, no
crash. That is the shape a peek gives an ownership defect: a plausible number.

⚠ The peek is what makes this observable at all. `q` could not be awaited a second time — E3100 catches
that — but `q.isComplete()` is a NON-consuming read, and no linearity check exists that can see one.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	let q = p
	let a = await p
	let done = 1 if q.isComplete() else 0
	return (a + done) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:11:18: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.error.use-after-cancel-through-alias -->
<!-- skip: language difference: a value has one owner, so binding a promise to another name moves it and a later use of the first name is a use of a moved value, where maxon's second name is an alias of the same green thread (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
The same hole down the `cancel` road, and it is the same hole because `cancel` reaches the same consume
door (`consumePromiseThread`) that `await` does, and the struct it would read is the one
`__gt_promise_drop` reclaims. `cancel` is not a
weaker consume than `await`; it renounces the result instead of taking it, and the thread is equally
gone.
```maxon
function makeValue() returns Integer
	Scheduler.yield()
	return 42
end 'makeValue'

function main() returns ExitCode
	let p = async makeValue()
	let q = p
	p.cancel()
	let done = 1 if q.isComplete() else 0
	return (7 + done) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:11:18: this promise was already consumed by an earlier 'cancel': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-linearity.error.cancel-twice -->
<!-- positions: moved -->
`cancel` is linear for the reason `await` is: it routes to `__gt_promise_drop`, which reclaims the GT
struct and returns it to the free list, so a second one hands the allocator a slot it has already taken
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
<!-- positions: moved -->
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
<!-- positions: moved -->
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
