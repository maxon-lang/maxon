---
feature: async-try-await
status: stable
keywords: [async, await, try, otherwise, throws, green-threads, promise, E3057, E3059]
category: concurrency
---

# Async / Await — error-carrying `try await`

## Documentation

An `async` function that `throws` hands its error back through the SAME dual-register error ABI an
ordinary throwing call uses (the primary value in R8, the error flag in R10). The green-thread trampoline
captures both when the spawned thunk returns, so awaiting such a promise must be done with

```text
let r = try await p otherwise <handler>
```

`try await` lowers to `__gt_try_await`, the throwing twin of `__gt_await` and the same body: it parks exactly
as `__gt_await` does, then returns the awaited thunk's `(result, errorFlag)` pair through the dual-register
exit. The `try … otherwise …` desugar then reads the flag exactly as it does for a throwing CALL — so
every `otherwise` shape (a fallback value, `ignore`, a bare propagate, a `panic`, and the `(e)` binding
that recovers the thrown error) works on a `try await` unchanged.

A plain `await p` of a promise from a **throwing** function is refused (**E3057**): a plain `await` lowers
to `__gt_await`, which yields only the result and DROPS the error flag — a throw would be delivered as a
wrong answer. The error type the promise carries also lets the propagate form check that a bare
`try await p` re-throws a type the enclosing function actually declares (**E3059** on a mismatch), and lets
`try await` on a NON-throwing promise be refused (**E3055**) exactly as `try` on a non-throwing call is.

The cases here are **scalar-only**: the awaited result and the async arguments are integer/bool
values, and the thrown error is a scalar enum or a union whose payload is scalar.

**Targets — the green-thread substrate gate; see `async-scheduler.md`'s *Targets* section for the one
statement of it.** Every case here awaits, so it reaches the scheduler. The `try`/`otherwise` VALUE FLOW
being pinned is target-neutral and is covered without a marker by `try-otherwise-value-flow`.

## Tests

<!-- test: async-try-await.otherwise-default -->
Two throwing async calls: one succeeds (its result flows through) and one throws (its `otherwise` fallback
value stands in). The two `try await` sites use the ordinary `try` fallback-value desugar.
```maxon
enum WorkError implements Error
	failed
end 'WorkError'

function mayFail(succeed bool) returns Integer throws WorkError
	Scheduler.yield()
	if succeed 'ok'
		return 42
	end 'ok'
	throw WorkError.failed
end 'mayFail'

function main() returns ExitCode
	let p1 = async mayFail(true)
	let r1 = try await p1 otherwise 0
	let p2 = async mayFail(false)
	let r2 = try await p2 otherwise 80
	return try (r1 + r2) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
122
```

<!-- test: async-try-await.propagate -->
A bare `try await p` inside a throwing function propagates the awaited thunk's error to the caller — here
the thunk succeeds, so the propagate is not taken and the result flows through.
```maxon
enum WorkError implements Error
	failed
end 'WorkError'

function mayFail(succeed bool) returns Integer throws WorkError
	Scheduler.yield()
	if succeed 'ok'
		return 10
	end 'ok'
	throw WorkError.failed
end 'mayFail'

function inner() returns Integer throws WorkError
	let p = async mayFail(true)
	let result = try await p
	return result
end 'inner'

function main() returns ExitCode
	let r = try inner() otherwise 0
	return try r as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
10
```

<!-- test: async-try-await.otherwise-panic -->
`otherwise panic(…)` on a succeeding `try await` — the panic is unreachable and the result flows through.
```maxon
enum WorkError implements Error
	failed
end 'WorkError'

function succeeds(n Integer) returns Integer throws WorkError
	Scheduler.yield()
	if n > 1000 'big'
		throw WorkError.failed
	end 'big'
	return n
end 'succeeds'

function main() returns ExitCode
	let p = async succeeds(7)
	let r = try await p otherwise panic("should not fail")
	return try r as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: async-try-await.void -->
A void-returning throwing async function has no result — only an error flag. `try await p otherwise ignore`
awaits it for its side effect; the thunk succeeds and sets the global.
```maxon
enum WorkError implements Error
	failed
end 'WorkError'

function maySetFlag(succeed bool, mutates flag ExitCode) throws WorkError
	Scheduler.yield()
	if succeed 'ok'
		flag = 1
		return
	end 'ok'
	throw WorkError.failed
end 'maySetFlag'

function main() returns ExitCode
	var flag = 0 as ExitCode
	let p = async maySetFlag(true, flag: flag)
	try await p otherwise ignore
	return flag
end 'main'
```
```exitcode
1
```

<!-- test: async-try-await.otherwise-bind -->
`otherwise (e)` binds the error the awaited thunk THREW, typed at the thunk's declared `throws` enum — the
promise carries its callee's error type — so `match e` dispatches on the thrown case.
```maxon
enum TaskError implements Error
	timedOut
	crashed
end 'TaskError'

function mayFail(mode Integer) returns Integer throws TaskError
	Scheduler.yield()
	if mode == 0 'ok'
		return 1
	end 'ok'
	if mode == 1 'slow'
		throw TaskError.timedOut
	end 'slow'
	throw TaskError.crashed
end 'mayFail'

function main() returns ExitCode
	let p = async mayFail(2)
	let r = try await p otherwise (e) 'failed'
		return match e 'why'
			timedOut gives 7
			crashed gives 9
		end 'why'
	end 'failed'
	return try r as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
9
```

<!-- test: async-try-await.otherwise-bind-assoc-value -->
The thrown error is an associated-value union, so the error flag IS a heap pointer to the payload. The
`(e)` binding takes ownership and scope-end releases it exactly once — a leak (the payload never decref'd)
or a double-free would surface under the runtime's allocation accounting (exit 101). The payload is a
scalar `int`, which the B2b error channel carries.
```maxon
union WorkError implements Error
	refused(code Integer)
end 'WorkError'

function work(shouldFail bool) returns Integer throws WorkError
	if shouldFail 'fail'
		throw WorkError.refused(5)
	end 'fail'
	return 3
end 'work'

function main() returns ExitCode
	let p = async work(true)
	let r = try await p otherwise (e) 'failed'
		match e 'which'
			refused(code) then return try code as ExitCode otherwise panic("out of range")
		end 'which'
		return 0
	end 'failed'
	return try r as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
5
```

<!-- test: async-try-await.otherwise-bind-cross-block -->
The `async` and its `try await` sit in different basic blocks — an intervening `if` separates them — so the
promise (and its error type) must reach the await across the block boundary. In the compiler the promise is the
same SSA value throughout, so its error type is carried with no rebuild.
```maxon
enum WorkError implements Error
	failed
end 'WorkError'

function work(shouldFail bool) returns Integer throws WorkError
	Scheduler.yield()
	if shouldFail 'fail'
		throw WorkError.failed
	end 'fail'
	return 3
end 'work'

function main() returns ExitCode
	let p = async work(true)
	var guard = 1 as Integer
	if guard == 1 'sep'
		guard = 2
	end 'sep'
	let r = try await p otherwise (e) 'failed'
		return match e 'which'
			failed gives 0
		end 'which'
	end 'failed'
	return try r as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: async-try-await.otherwise-bind-void -->
A void-returning throwing async awaited with `try await … otherwise (e)`: there is no result, only the error
flag, and the `(e)` binding is still typed at the thunk's `throws` enum.
```maxon
enum TaskError implements Error
	timedOut
	crashed
end 'TaskError'

function maySetFlag(succeed bool, mutates flag ExitCode) throws TaskError
	Scheduler.yield()
	if succeed 'ok'
		flag = 1
		return
	end 'ok'
	throw TaskError.crashed
end 'maySetFlag'

function main() returns ExitCode
	var flag = 0 as ExitCode
	let p = async maySetFlag(false, flag: flag)
	try await p otherwise (e) 'failed'
		flag = match e 'which'
			timedOut gives 7
			crashed gives 9
		end 'which'
	end 'failed'
	return flag
end 'main'
```
```exitcode
9
```

<!-- test: async-try-await.error.propagate-type-mismatch -->
A bare `try await p` re-throws the awaited thunk's error through the enclosing function's error-return ABI.
If the two error types differ the caller would decode one enum's ordinals as another's tags — a silent
miscompile — so the mismatch is refused (E3059), exactly as it is for a `try` CALL.
```maxon
enum AError implements Error
	alpha
end 'AError'

enum BError implements Error
	beta
	gamma
end 'BError'

function throwsA() returns Integer throws AError
	throw AError.alpha
end 'throwsA'

function caller() returns Integer throws BError
	let p = async throwsA()
	let r = try await p
	return r
end 'caller'

function main() returns ExitCode
	let v = try caller() otherwise 0
	return try v as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3059: specs/async-try-await/async-try-await.error.propagate-type-mismatch.maxon:17:10: type mismatch: 'try propagates 'AError' but enclosing function throws 'BError' — add 'otherwise' to convert'
```

<!-- test: async-try-await.error.double-try-await -->
`try await` is LINEAR exactly as plain `await` is — awaiting one throwing promise twice would release its
green thread twice. The linearity pass counts `tryAwait` sites, not only plain `await`, so the second
`try await` of the same promise is refused. This locks in the soundness that the exhaustive
op-match structurally protects.
```maxon
enum WorkError implements Error
	failed
end 'WorkError'

function compute() returns Integer throws WorkError
	Scheduler.yield()
	throw WorkError.failed
end 'compute'

function main() returns ExitCode
	let p = async compute()
	let a = try await p otherwise 0
	let b = try await p otherwise 0
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:14:20: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: async-try-await.parenthesized-target -->
A parenthesized `await` is a `try` target like the bare one: the group's value is the await, so the
`try` claims it and its `otherwise` catches the error.
```maxon
enum WorkError implements Error
	failed
end 'WorkError'

function compute() returns Integer throws WorkError
	Scheduler.yield()
	throw WorkError.failed
end 'compute'

function main() returns ExitCode
	let p = async compute()
	let a = try (await p) otherwise 7
	return try a as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```
