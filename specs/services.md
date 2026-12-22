---
feature: services
status: experimental
keywords: [spawn, services, actors, mailbox, concurrency, green-threads]
category: concurrency
---

# Services — `spawn`, and the two types the compiler synthesizes beside one

## Documentation

A **service** is declared with `service`: it has the body of a `type` (fields, static factories, methods), and
`spawn` starts it, a call-site prefix like `async`:

```text
service Calc
	var count as int

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self, by int)   // a MESSAGE: export + instance
		self.count = self.count + by
	end 'bump'

	function record(v int) returns int           // private: NOT on the handle
		return v
	end 'record'
end 'Calc'

let c = spawn Calc.create()    // a `Calc.owner`; `c.handle` is a `Calc.handle`, whose methods are the messages
```

### The export boundary IS the isolation boundary

`spawn` yields a `Calc.owner`, whose `handle` is a `Calc.handle`: its method surface is **exactly `Calc`'s
`export`/`public` INSTANCE surface**. Two properties fall out:

1. **No method ever changes meaning.** Dispatch is decided by the receiver's TYPE: a `Calc.handle` takes messages,
   and the same spelling written inside the service is a direct call.
2. **A private helper is never a message.** It is not on the handle, so `self.record(…)` inside a message
   can only ever be a direct call. A message reaches its own service as a handle through `self.handle`.

`static function` is excluded from the roster structurally: it has no `self`. A static factory of a service is
called by a `spawn` alone, and only its body writes a record literal of the service's type (**E3972**): the state
it returns is the one the service its `spawn` starts runs on. A state is never copied, sent, frozen, boxed or held by
another state.

### `spawn` is for services only

⚖ There is no bare `spawn f()` green thread. Every `spawn` names a **static factory of a declared `service`
returning that service**, and everything else is **E3134**. The unit of concurrency is a service, whose
message surface the compiler can check — a fan-out over an unstructured green thread would be a second
primitive with none of that.

### What the compiler synthesizes

Companion types, under the DOTTED names an author writes, so a type reference to any of them needs no new
grammar:

| name | what it is |
|---|---|
| `Calc.request` | a union — one variant per message in declaration order, the first message at variant 0. A message's payload is its parameters, plus an integer `__reply` slot when it has a reply to deliver. |
| `Calc.handle` | a one-field struct holding the pointer to the service's record, which holds its state, its mailbox and its gate. A real 8-byte box, so moves, E3102, struct fields, arrays and the drop cascade all reach it by construction. |
| `Calc.owner` | what a `spawn` gives: it sends as a handle does, and ends the service with `shutdown()` or `stopNow()`. |

Whether a type is a service is its declaration: the rules of a service are checked once, where it is declared,
so every service diagnostic fires at the message or the factory it names.

### A send MOVES, and that is load-bearing

A `spawn`'s factory arguments, a reply, and every message argument — a `let` or `var` local, a temporary or a
literal — are **moved** across: the far side becomes the value's one owner, and the sending binding is consumed,
so a later read of it is **E3102**, as is handing one binding twice in one send. A scalar is copied. The
handler owns what it was sent: it may keep it or write it through a `var`, and nothing is written back to the sender. This is not ergonomics: a refcount step on a box one
green thread holds is a plain load/add/store, so a send that put one box into two green threads' hands without
saying so would not be slow, it would corrupt the heap. The static rules decide who owns what crosses, and a binding handed to a send is consumed (E3102).

A message parameter, a reply or a factory parameter whose type is a record, a union that carries data, a container
or an interface value names how it crosses (**E3217**, specified in `service-message-capabilities`): a value the
sender built for this one send moves, so a graph with an owner outside it is refused at the argument, and
`frozen with` shares a frozen value that both threads only read.

### A send can fail

A service can be gone, so every send is a throwing call. It fails AT the send with the built-in `SendError`,
whose cases carry nothing: `serviceStopped` once the service has stopped, and `cancelled` where the sender is a cancelled
coroutine that backpressure would slow, a parked one among them; the send of a message that takes a value that cannot be dropped fails with
the message's own `<Svc>.<msg>.sendError`, whose `serviceStopped` and `cancelled` hand the send's arguments back to the sender. A mailbox
has no capacity, so no send fails for want of room. `h.shutdown()` closes the mailbox once it has drained, takes no slot and cannot
fail; no drop of a handle ends a service, only its owner's `shutdown()` or `stopNow()`, and a message that was queued
always runs. An awaited send also fails with `serviceStopped` when the service stops before it answers.

### A service runs only while it has messages

A service owns no green thread while its queue is empty. A message that reaches an idle service starts a runner, which takes
the queued messages in order, at most 64 per turn, and yields its processor between turns so that every other runnable
service runs before it continues; when the queue is empty the runner ends. A handler that waits (`await`, `sleep`, I/O)
keeps the service held while it waits, and messages queue behind it.

### A service's state holds no promise

A field of a service type, after alias resolution and generic instantiation, is not a `Promise`, an array of promises, or a
record or union that holds one: **E3216**, at the declaration of the service. Each message may run on a different
green thread, and a coroutine belongs to the strand that started it, so a promise kept in the state could be awaited or
dropped by a strand that does not own its coroutine. A message or the factory `await`s (or `.cancel()`s) the coroutines it
starts before it returns, and keeps their result in the field.

## Targets

⚠ **NO CASE HERE IS MARKED FOR STARTING A SERVICE, BECAUSE THE COMPILER SAYS SO LOUDER.** A running
service reaches a green thread's context switch; all four native lanes have one, and wasm32-wasi is
refused by `SemanticCheck.requireTargetSupportsServiceEntry`, which the harness reports as a counted SKIP
naming the case. A marker would restate that and take the case out of the run in silence — see
`specs/async-scheduler.md`'s Targets section for the one statement of it.

⛔ **THE REFUSALS THAT DO EXCLUDE wasm32-wasi ARE EXCLUDED FOR THEIR DIAGNOSTIC, NOT FOR THEIR
RULE.** Each is target-neutral and would be reached on every lane, but it is decided after the Maxon tier,
and on wasm the same program is stopped there by E3104 for `__cown_spawn` / `__cown_send`, so the stderr they
pin is not what the compiler emits there. They expire when wasm grows a service substrate, not when the
rule moves — which is why the reason is written here rather than left to the marker.

⚠ **Almost every REFUSAL in this file is unmarked, and that is the same rule read from the other end.** A
verdict the PARSE reaches — a token shape, a declaration, a transferability rule, a move, E3140 — is
target-neutral by construction, so a marker on one would hide a green lane rather than describe a red one.
`spawn-is-not-a-keyword` is unmarked for the neighbouring reason: it RUNS, but it starts no service and
reaches no scheduler at all.

⛔⛔ **THE DISCRIMINATOR IS *WHICH STAGE REACHES THE VERDICT*, NOT *IS THE RULE TARGET-NEUTRAL*.** E3104 is
reported only for a program the Maxon tier otherwise accepts: `checkCalls` files one for every `spawn`, every
send and every reply cell, and they are printed only when no other diagnostic was reported. A verdict from the
parse or from a whole-program `SemanticCheck` pass — **E3221**'s may-wait verdict, **E3100**'s await linearity,
**E3217**'s transferability verdict — therefore prints alone on `--target=wasm32-wasi`, exactly as it does on a native
lane, and its case is unmarked. A ranged-literal **E3005** the parser defers to `InsertRangeChecks` is
decided after lowering, which the E3104s stop, so on wasm it never prints at all. ⇒ **a case whose
refusal is decided after the Maxon tier needs the marker, however target-neutral the rule.**

⚠ **THE TWO E3104 CASES ARE THE EXCEPTION, AND THEY ARE MARKED WITH THE TARGET THEY REFUSE.** A refusal
whose whole subject is *"this target has no substrate for it"* is the one verdict in this file that is not
target-neutral, so it can only be pinned by compiling FOR that target — exactly as
`subprocess-builtins.rejected-on-wasm` is. Without the gate a `spawn` on a lane with no substrate reaches
the backend and PANICS the compiler, where the same substrate reached by `sleep` answers E3104.

## Tests

<!-- test: companions-resolve-as-types -->
A `spawn` makes the type a service, and both synthesized companions are then nameable TYPES — in a
signature written by a function that spawns nothing.

⭐ **IT CAN FAIL.** The program parses to completion and runs, so nothing at the `spawn` stops the parse
before a missing companion is reached.

⛔ **BUT NOT BY AN E3011 AT `serve`'s OWN SIGNATURE.** With the handle mint withheld
(`ServiceCompanions.synthesizeServiceCompanions`'s pass 1 skipped) this case IS red — but as a panic,
`serviceHandleLayout: nothing declares 'type Calc.handle'`, raised at the `spawn` on line 14, which is reached long before `serve`'s signature and which kills the worker and fails
every case in this file with it. The E3011 road is real but belongs to
`companions-come-from-a-spawn-in-another-file`, whose declaring file writes no `spawn` and so has no panic
standing in front of the unresolved name. ⇒ **This
case's gate is "the companions exist and the program runs"; the DIAGNOSTIC for an absent one is the
cross-file case's, and one claim may not be filed under both.**
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self, by Integer)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'

	export function total() returns Integer
		return self.count
	end 'total'

	function record(v Integer) returns Integer
		return v
	end 'record'
end 'Calc'

function serve(_ Calc.handle) returns Integer
	return 1
end 'serve'

function describe(_ Calc.request) returns Integer
	return 2
end 'describe'

function main() returns ExitCode
	let h = spawn Calc.create()
	let result = try serve(h) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	if describe(Calc.request.bump(1)) != 2 then return 3
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
1
```

<!-- test: companions-come-from-a-spawn-in-another-file -->
⭐ Whether a type is a service is a WHOLE-PROGRAM property. The file that declares `Calc` and names
`Calc.handle` writes no `spawn` at all; the file that spawns declares nothing. The companions exist
because the two are compiled together — the `Unknown type` a per-file decision would report is what this
case is against.

⭐ **IT IS THE CASE THAT REPORTS AN UNRESOLVED COMPANION.** With the whole-program spawn probe removed from
the pre-fold token walk, this case reports `error E3011: Unknown type 'Calc.handle'`. `calc.maxon` parses
to completion — its `spawn` is in the other file — so the unresolved companion is actually reached.
```maxon
// --- file: calc.maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	function bump(mutates self, by Integer)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'
end 'Calc'

function serve(_ Calc.handle) returns Integer
	return 1
end 'serve'

typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
function main() returns ExitCode
	let h = spawn Calc.create()
	let result = try serve(h) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'
```
```exitcode
1
```

<!-- test: a-spawn-inside-a-method-body-is-found -->
⭐ The walk that decides which types are services reads EVERY token of every file, and this is the case
that says why it cannot ride the declaration sweep: that sweep consumes a `type` declaration whole and
resumes past its `end`, so a `spawn` in a METHOD BODY would be invisible to an arm written inside it. The
only `spawn` in this program is inside `Runner.start`.

⚠ **IT IS SPLIT ACROSS TWO FILES ON PURPOSE, for `companions-come-from-a-spawn-in-another-file`'s
reason.** `Runner.start`'s `spawn` is the only one in the program, and `calc.maxon` — which parses to
completion and names `Calc.handle` in a signature — is where a walk that skipped method bodies leaves the
companion unresolved.

⚠ `main` REACHES `start`, and `start` calls `serve`, because neither is decoration: a body no path from
`main` reaches is not parsed at all (`skipUnreachedFunctionBody`), and an `export` nothing outside its file
references is E3092. Both would have made this case pass without ever building the spawn it is about.
```maxon
// --- file: calc.maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	function bump(mutates self, by Integer)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'
end 'Calc'

function serve(_ Calc.handle) returns Integer
	return 1
end 'serve'

typealias Integer = int(i64.min to i64.max)
// --- file: runner.maxon
type Runner
	var started as Integer

	static function create() returns Self
		return Self{started: 0}
	end 'create'

	function start() returns Integer
		let h = spawn Calc.create()
		let result = serve(h)
		h.handle.shutdown()
		h.wait()
		return result
	end 'start'
end 'Runner'

function main() returns ExitCode
	return try Runner.create().start() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-spawn-of-a-type-in-another-directory-by-its-qualified-name -->
`Calc` is declared in `sub/`, so `main` names it `sub.Calc`, the spelling a direct call and an `async` accept,
and the spawn starts that type as a service.
```maxon
// --- file: sub/calc.maxon
export service Calc
	var count as Integer

	export static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

export typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
function main() returns ExitCode
	let h = spawn sub.Calc.create()
	let total = try await h.total() otherwise 0
	let result = try total as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'
```
```exitcode
7
```

<!-- test: a-spawn-of-a-nested-directory-type-by-its-qualified-name -->
`Calc` is declared two directories down, in `outer/inner/`, so `main` names it `outer.inner.Calc`, and the
spawn starts that type as a service exactly as it does for a one-segment qualifier.
```maxon
// --- file: outer/inner/calc.maxon
public service Calc
	var count as Integer

	public static function create() returns Self
		return Self{count: 7}
	end 'create'

	public function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

export typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
function main() returns ExitCode
	let h = spawn outer.inner.Calc.create()
	let total = try await h.total() otherwise 0
	h.handle.shutdown()
	h.wait()
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-spawn-reaches-a-service-in-a-directory-named-like-a-type -->
`sub/` declares a type `Calc`, and `sub/Calc/` is a directory of its own holding the service `Inner`.
`Calc` declares no member `Inner`, so `sub.Calc.Inner` is the directory chain and the spawn starts
`Inner`, while `sub.Calc.make()` still names the type (8 + 1).
```maxon
// --- file: sub/calc.maxon
public type Calc
	export let v as Integer

	export static function make() returns Calc
		return Calc{v: 1}
	end 'make'
end 'Calc'

export typealias Integer = int(i64.min to i64.max)
// --- file: sub/Calc/inner.maxon
public service Inner
	var count as sub.Integer

	public static function create() returns Self
		return Self{count: 8}
	end 'create'

	public function total() returns sub.Integer
		return self.count
	end 'total'
end 'Inner'
// --- file: main.maxon
function main() returns ExitCode
	let h = spawn sub.Calc.Inner.create()
	let total = try await h.total() otherwise 0
	h.handle.shutdown()
	h.wait()
	return try (total + sub.Calc.make().v) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
9
```

<!-- test: error.spawn-of-a-bare-function-refused -->
⚖ There is no unstructured green thread in this language. `spawn work()` names no type, so it starts no
service, and the refusal teaches the one form rather than reporting a syntax error.
```maxon
function work() returns Integer
	return 1
end 'work'

function main() returns ExitCode
	let h = spawn work()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3134: specs/services/error.spawn-of-a-bare-function-refused.maxon:7:10: `spawn` starts a `service` through a static factory of the service that returns it, as 'spawn Calc.create()'; 'work()' is not one
```

<!-- test: error.spawn-of-an-undeclared-type-refused -->
Nothing declares `type Calc`, so there is no type to be a service.
```maxon
function main() returns ExitCode
	let h = spawn Calc.create()
	return 0
end 'main'
```
```maxoncstderr
error E3134: <fragment>:3:10: `spawn Calc.create(…)` does not start a service: nothing declares `type Calc`. `spawn` starts a SERVICE from a static factory of a declared type that returns that type, e.g. `spawn Calc.create()`
```

<!-- test: a-spawn-names-the-modules-service-though-a-local-has-the-modules-name -->
A module's name before a type of that module names the module where a local of that name is in scope: with a local `sub` beside it, `spawn sub.Calc.create()` starts the service of the directory `sub`, whose total the program awaits (7).
```maxon
// --- file: sub/calc.maxon
export service Calc
	var count as Integer

	export static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

export typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
function main() returns ExitCode
	let sub = "a value"
	let h = spawn sub.Calc.create()
	let total = try await h.total() otherwise 0
	let result = try total as ExitCode otherwise panic("out of range")
	print(sub)
	h.handle.shutdown()
	h.wait()
	return result
end 'main'
```
```stdout
a value
```
```exitcode
7
```

<!-- test: error.spawn-of-a-chain-naming-no-type-refused -->
Nothing declares `foo`, so the qualified chain `foo.bar` names no type to be a service.
```maxon
function main() returns ExitCode
	let h = spawn foo.bar.baz()
	return 0
end 'main'
```
```maxoncstderr
error E3134: <fragment>:3:10: `spawn foo.bar.baz(…)` does not start a service: nothing declares a binding, directory or type `foo.bar`. `spawn` starts a SERVICE from a static factory of a declared type that returns that type, e.g. `spawn Calc.create()`
```

<!-- test: error.a-spawn-whose-head-is-a-top-level-binding-is-refused-as-a-value -->
A top-level `let sub` is a value, so `spawn sub.Calc.create()` reads `.Calc` off that value and names no
type, though the directory `sub` declares a `Calc`: the refusal is the one a field read of a text gets, and no
service is started for the directory's `Calc`.
```maxon
// --- file: sub/calc.maxon
export service Calc
	var count as Integer

	export static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

export typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
let sub = "a value"

function main() returns ExitCode
	print(sub)
	let h = spawn sub.Calc.create()
	return 0
end 'main'
```
```maxoncstderr
error E3018: <fragment>:21:20: type 'String' has no field named 'Calc'
```

<!-- test: error.spawn-of-an-instance-method-refused -->
`bump` is a message, not a factory. A `spawn` calls its factory DIRECTLY — there is no service yet for a
message to reach — so the target must be a `static`.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self, by Integer)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.bump()
	return 0
end 'main'

public typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3134: <fragment>:15:10: `spawn Calc.bump(…)` does not start a service: `Calc.bump` is an INSTANCE method, and a `spawn` calls its factory directly — there is no service yet for a message to reach. `spawn` starts a SERVICE from a static factory of a declared type that returns that type, e.g. `spawn Calc.create()`
```

<!-- test: error.spawn-of-a-static-that-returns-something-else-refused -->
A static that does not hand back the type has produced no state for the message loop to own.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	static function version() returns Integer
		return 3
	end 'version'

	export function bump(mutates self, by Integer)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.version()
	return 0
end 'main'

public typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3134: specs/services/error.spawn-of-a-static-that-returns-something-else-refused.maxon:19:10: `spawn` starts a `service` through a static factory of the service that returns it, as 'spawn Calc.create()'; 'Calc.version()' is not one
```

<!-- test: error.spawn-self-dot-refused -->
A spawn names its type outright: `spawn Self.create()` is not a spawn the grammar accepts, and is refused as any word out of place is.
```maxon
type Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	static function start() returns Integer
		let h = spawn Self.create()
		return 0
	end 'start'
end 'Calc'

function main() returns ExitCode
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2010: <fragment>:10:17: Expected the end of the line but got 'Self'
```

<!-- test: error.message-param-promise-not-transferable -->
A send MOVES its arguments to another green thread, and a `Promise` is a handle its awaiter owns. The
diagnostic fires at the `spawn`, because that is what made `Calc` a service.
```maxon
typealias IntPromise = Promise with Integer

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function hold(p IntPromise)
		self.count = self.count + 1
	end 'hold'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	return 0
end 'main'

public typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3217: specs/services/error.message-param-promise-not-transferable.maxon:11:18: the parameter 'p' of the message 'hold' takes a 'Promise with Integer', which cannot cross into a service: 'Promise with Integer' is a promise, whose coroutine belongs to the strand that started it; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: error.message-param-function-value-not-transferable -->
A function value is a reference-counted closure record that every copy of it shares, so a message
parameter of a function type is refused.
```maxon
typealias IntOp = function(Integer) returns Integer

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function apply(op IntOp)
		self.count = op(self.count)
	end 'apply'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3217: specs/services/error.message-param-function-value-not-transferable.maxon:11:18: the parameter 'op' of the message 'apply' takes a 'IntOp', which cannot cross into a service: 'IntOp' is a function value, a closure that a message could call only by waiting on what it cannot see; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: error.message-param-array-of-promises-not-transferable -->
A promise belongs to the strand that started its coroutine, so no type that can hold one crosses to a service: an
array of promises is refused as a message parameter, however many it holds.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias PromiseArray = Array with IntPromise

function forever() returns Integer
	sleep(ForeverMs)
	return 1
end 'forever'

service Sink
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes ps PromiseArray)
		self.n = self.n + (1 if ps.isEmpty() else 2)
	end 'take'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create()
	var ps = PromiseArray.create(0)
	ps.push(async forever())
	try h.take(ps) otherwise panic("an open mailbox with room takes the send")
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/services/error.message-param-array-of-promises-not-transferable.maxon:20:18: the parameter 'ps' of the message 'take' takes a 'Array with (Promise with Integer)', which cannot cross into a service: 'Promise with Integer' is a promise, whose coroutine belongs to the strand that started it; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: error.message-param-empty-array-of-promises-not-transferable -->
The type decides, not the value: the same message is refused when the array sent is empty.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias PromiseArray = Array with IntPromise

service Sink
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes ps PromiseArray)
		self.n = self.n + (1 if ps.isEmpty() else 2)
	end 'take'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create()
	let ps = PromiseArray.create(0)
	try h.take(ps) otherwise panic("an open mailbox with room takes the send")
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/services/error.message-param-empty-array-of-promises-not-transferable.maxon:15:18: the parameter 'ps' of the message 'take' takes a 'Array with (Promise with Integer)', which cannot cross into a service: 'Promise with Integer' is a promise, whose coroutine belongs to the strand that started it; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: error.message-param-union-carrying-a-promise-not-transferable -->
A union that has a case carrying a promise is refused as a message parameter even when the value sent is the
case that carries none.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

union Slot
	idle
	held(p IntPromise)
end 'Slot'

service Sink
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes s Slot)
		match s 'slot'
			idle then self.n = self.n + 1
			held then self.n = self.n + 2
		end 'slot'
	end 'take'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create()
	try h.take(Slot.idle) otherwise panic("an open mailbox with room takes the send")
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/services/error.message-param-union-carrying-a-promise-not-transferable.maxon:18:18: the parameter 's' of the message 'take' takes a 'Slot', which cannot cross into a service: 'Promise with Integer' is a promise, whose coroutine belongs to the strand that started it; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: error.message-reply-record-holding-a-promise-not-transferable -->
A reply is handed to the strand that awaits it, so a reply whose type holds a promise is refused as a parameter is.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function forever() returns Integer
	sleep(ForeverMs)
	return 1
end 'forever'

type Holder
	export var held as IntPromise

	static function create() returns Self
		return Self{held: async forever()}
	end 'create'
end 'Holder'

service Sink
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function make() returns Holder
		return Holder.create()
	end 'make'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create()
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/services/error.message-reply-record-holding-a-promise-not-transferable.maxon:26:18: the message 'make' replies with a 'Holder', which cannot cross back to the sender: 'Promise with Integer' is a promise, whose coroutine belongs to the strand that started it; reply with the value it is derived from
```

<!-- test: error.spawn-factory-argument-promise-not-transferable -->
A `spawn`'s factory runs on the service's strand, so a promise handed to it would cross to a strand that does not
own its coroutine.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function forever() returns Integer
	sleep(ForeverMs)
	return 1
end 'forever'

service Sink
	var n as Integer

	static function create(consumes p IntPromise) returns Self
		p.cancel()
		return Self{n: 1}
	end 'create'

	export function total() returns Integer
		return self.n
	end 'total'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create(async forever())
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/services/error.spawn-factory-argument-promise-not-transferable.maxon:25:10: the parameter 'p' of the factory 'create' takes a 'Promise with Integer', which cannot cross into a service: 'Promise with Integer' is a promise, whose coroutine belongs to the strand that started it; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: error.spawn-factory-argument-record-holding-a-promise-not-transferable -->
A record that holds a promise is refused as a factory argument as the promise itself is.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function forever() returns Integer
	sleep(ForeverMs)
	return 1
end 'forever'

type Holder
	export var held as IntPromise

	static function create() returns Self
		return Self{held: async forever()}
	end 'create'
end 'Holder'

service Sink
	var n as Integer

	static function create(consumes h Holder) returns Self
		let done = h.held.isComplete()
		return Self{n: 1 if done else 0}
	end 'create'

	export function total() returns Integer
		return self.n
	end 'total'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create(Holder.create())
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/services/error.spawn-factory-argument-record-holding-a-promise-not-transferable.maxon:33:10: the parameter 'h' of the factory 'create' takes a 'Holder', which cannot cross into a service: 'Promise with Integer' is a promise, whose coroutine belongs to the strand that started it; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: services.a-message-may-carry-a-value-at-an-interface-type -->
A value held at an interface type crosses a message whole: its witness names the conformer's own ownership
walk and release, so the service becomes the one owner of the conformer and dispatches through it.
```maxon
interface Shape requires service
	function area() returns Integer
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function measure(mutates self, consumes s Shape)
		self.count = try self.count + s.area() otherwise panic("out of range")
	end 'measure'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	try h.measure(Square.create(3)) otherwise panic("an open mailbox with room takes the send")
	try h.measure(Square.create(2)) otherwise panic("an open mailbox with room takes the send")
	let total = try await h.total() otherwise panic("the service is running")
	print("{total}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
13
```

<!-- test: error.message-param-type-parameter-not-transferable -->
A generic service is spawnable, and a message PARAMETER typed at the type parameter is still refused: a send
MOVES its argument, and the send site cannot know from an opaque `T` whether what it is moving is managed at
all. The RETURN road is the asymmetry that makes this a rule rather than a gap — `peek() returns T` is legal
in `a-generic-service-is-supported`, because the value is produced where the descriptor is.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function put(mutates self, x T) where T implements Copyable
		self.item = x.clone()
	end 'put'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create(1)
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:15:10: parameter `x` of the message `Box.put` is an opaque type parameter, whose layout is not known at the send, and this `spawn` makes `Box` a service — whose messages hand their arguments to another green thread. Send a `.clone()`, send the scalar it is derived from, or drop the parameter from the message
```

<!-- test: error.a-constrained-generic-service-is-refused -->
A CONSTRAINED generic service is refused, and the refusal is a mechanism rather than caution: an instance method of a constrained generic takes one hidden witness pointer per constraint,
and `Box.__behave` is synthesized with no `self` to source one from. Compare
`a-generic-service-is-supported`, whose only difference is the `where`.
```maxon
interface Peekable requires service
	function tag() returns Whole
end 'Peekable'

service Box uses T where T implements Peekable
	var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	export function peek(mutates self) returns Whole
		return self.item.tag()
	end 'peek'
end 'Box'

type Coin implements Peekable
	var n as Whole

	static function create(n Whole) returns Self
		return Self{n: n}
	end 'create'

	public function tag() returns Whole
		return self.n
	end 'tag'
end 'Coin'

function main() returns ExitCode
	let h = spawn Box.create(Coin.create(3))
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

public typealias Whole = int(i64.min to i64.max)
```
```maxoncstderr
error E2015: specs/services/error.a-constrained-generic-service-is-refused.maxon:31:10: Unsupported: `spawn Box.create(…)` — `service Box` constrains its type parameters, and an instance method of a constrained generic takes one hidden witness pointer per constraint, which the synthesized `Box.__behave` has no `self` to source. Spawn an UNCONSTRAINED generic or a plain type, or move the constrained work behind a message that takes concrete arguments
```

<!-- test: error.a-generic-factory-that-fixes-no-type-argument-is-refused -->
A `spawn` names its type outright and cannot spell a type argument — the discovery walk reads raw tokens — so
the instantiation is read off the FACTORY'S OWN ARGUMENTS. A factory taking none fixes nothing, and there is
no instance to synthesize a loop against.
```maxon
type Box uses T
	var count as Whole

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function peek() returns Whole
		return self.count
	end 'peek'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create()
	return 0
end 'main'

typealias Whole = int(i64.min to i64.max)
```
```maxoncstderr
error E2015: <fragment>:15:10: Unsupported: `spawn Box.create(…)` fixes nothing for the type parameter `T` of `type Box` — a `spawn` names the type outright, so its type arguments are read off the factory's own arguments and `create` declares no parameter typed at `T`. Give the factory a parameter of that type, or spawn a type that fixes it
```

<!-- test: error.a-spawn-inside-a-generic-body-is-refused -->
The same rule one level out: a `spawn` inside a generic type's method fixes the service's type arguments to
the ENCLOSING declaration's type parameters, which name no layout. `Box.__behave` is synthesized per
instantiation and has no dictionary to read one from.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

type Outer uses U
	var seed as U

	static function create(seed U) returns Self where U implements Copyable
		return Self{seed: seed.clone()}
	end 'create'

	function go() returns Whole
		let h = spawn Box.create(self.seed)
		return 0
	end 'go'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(1 as Whole)
	return 0
end 'main'

typealias Whole = int(i64.min to i64.max)
```
```maxoncstderr
error E2015: <fragment>:22:11: Unsupported: `spawn Box.create(…)` fixes `service Box`'s type arguments to the enclosing declaration's own type parameters, which name no layout — and `Box.__behave` is synthesized per instantiation, so it has no dictionary to read one from. Spawn the service from a body that knows the concrete type
```

<!-- test: a-private-method-is-not-a-message -->
Only `export`/`public` INSTANCE methods are messages. `record` is unmarked and `version` is a static,
so neither is subject to the transferability rule — a `Promise` parameter on either is perfectly legal on
a type that is spawned, which is what this case pins. Compare
`error.message-param-promise-not-transferable`, whose only difference is the `export`.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias IntPromise = Promise with Whole

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	static function fromPromise(_ IntPromise) returns Self
		return Self{count: 0}
	end 'fromPromise'

	function record(_ IntPromise) returns Integer
		return 1
	end 'record'

	export function bump(mutates self, by Integer)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'
end 'Calc'

function main() returns ExitCode
	let calc = spawn Calc.create()
	calc.handle.shutdown()
	calc.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: a-factory-may-be-spelled-with-a-keyword -->
⭐ A keyword may be a DECLARED NAME, and `FilePath.from` in `stdlib/FilePath.maxon` proves the shape is live corpus:
`public static function from(path String) returns FilePath`. So `spawn Reader.from(3)` must be recognized
as a spawn — both halves of `<Type>.<factory>` go through the same name reader every other declaration
position uses.

⚠ With an `identifier`-only test the program would earn the SHAPE refusal (*"`spawn` is followed by a
STATIC CALL on a type"*), which is a sentence about a program the author did not write. The whole-program
discovery walk reads the same two names, and the two must widen together or one accepts a spawn the other minted no companions for.
```maxon
service Reader
	var n as Integer

	static function from(path Integer) returns Self
		return Self{n: path}
	end 'from'

	export function read() returns Integer
		return self.n
	end 'read'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.from(3)
	reader.handle.shutdown()
	reader.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: spawn-is-not-a-keyword -->
⭐ `spawn` is a CONTEXTUAL keyword and must stay an ordinary identifier everywhere else: a declared
static named `spawn`, a call to it, a parameter, a local, and a field all keep their meaning. Two live
declarations in this tree depend on it (`specs/associated-types.md` declares
`static function spawn() returns Self`; `stdlib/Subprocess.maxon` declares `Subprocess.spawn`), so a
`TokenKind` would have retokenized both.
```maxon
type Job
	var spawn as Integer

	static function create(n Integer) returns Self
		return Self{spawn: n}
	end 'create'

	function tally() returns Integer
		return self.spawn
	end 'tally'
end 'Job'

type Launcher
	static function spawn(n Integer) returns Job
		return Job.create(n)
	end 'spawn'
end 'Launcher'

function run(spawn Integer) returns Integer
	return try spawn + 1 otherwise panic("out of range")
end 'run'

function main() returns ExitCode
	let j = Launcher.spawn(3)
	let spawn = 4
	return try (j.tally() + run(spawn) + spawn) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
12
```

<!-- test: a-send-error-is-declared-and-nameable -->
A send's error is a declared type with a name an author can write in a `throws` clause, and its cases in a `match`. A
message that takes nothing a destructor ends sends with the built-in `SendError`. A message that takes a value that cannot
be dropped has its own, `Store.take.sendError`, whose `serviceStopped(back)` hands the argument back. The mailbox runtime
produces both, here for sends through a handle kept past the owner's end.
```maxon
typealias Integer = int(i64.min to i64.max)

type Resp
	var code as Integer

	static function create(code Integer) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'ping'

	export function take(consumes r Resp)
		r.fin()
	end 'take'
end 'Store'

function poke(h Store.handle) throws SendError
	try h.ping()
end 'poke'

function hand(h Store.handle, consumes r Resp) throws Store.take.sendError
	try h.take(r)
end 'hand'

function main() returns ExitCode
	let h = spawn Store.create()
	let handle = h.handle
	h.handle.shutdown()
	h.wait()

	try poke(handle) otherwise (e) 'failed'
		match e 'why'
			serviceStopped or
			cancelled then print("ping: stopped\n")
		end 'why'
	end 'failed'

	try hand(handle, r: Resp.create(7)) otherwise (e) 'handedBack'
		match consumes e 'why'
			serviceStopped(back) then back.fin()
			cancelled(back) then back.fin()
		end 'why'
	end 'handedBack'

	return 0
end 'main'
```
```stdout
ping: stopped
fin 7
```
```exitcode
0
```

<!-- test: a-service-whose-state-is-one-small-immutable-field-shuts-down-cleanly -->
A service whose whole state is one small immutable field answers and then shuts down cleanly.
```maxon
typealias Count = int(0 to 1000)

service A
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

function main() returns ExitCode
	let h = spawn A.create()
	let v = try await h.ping() otherwise 0
	print("{v}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: spawn-send-and-the-service-runs -->
⭐ The first case in this file that starts a real green thread. `spawn` hands back a `Counter.handle`; a call
on that handle is a MESSAGE, enqueued and returned from at once; the service's own green thread runs the
handler. Dropping the handle at the end of `main` closes the mailbox, the loop's `recv` answers 0 and the
service exits — which the exit drain runs out before the leak gate reads its counters.

⚠ **`main` PRINTS NOTHING, AND THAT IS THE RULE EVERY RUNNING CASE IN THIS FILE FOLLOWS.** A service runs on
its own green thread and, above one processor, on another OS thread — so `main`'s output and a handler's are
ordered by nothing. Every expectation below is therefore built out of prints made by ONE service at a time,
whose order is its own mailbox's FIFO.
```maxon
service Counter
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function tick(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'tick'

	export function report()
		print("n={self.n}\n")
	end 'report'
end 'Counter'

function main() returns ExitCode
	let h = spawn Counter.create()
	try h.tick() otherwise panic("an open mailbox with room takes the send")
	try h.tick() otherwise panic("an open mailbox with room takes the send")
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
n=2
```

<!-- test: messages-are-serialized-in-fifo-order -->
Handlers run one at a time, in send order — so three digits pushed in order read back as one number.
```maxon
service Log
	var acc as Integer

	static function create() returns Self
		return Self{acc: 0}
	end 'create'

	export function push(mutates self, d Integer)
		self.acc = try self.acc * 10 + d otherwise panic("out of range")
	end 'push'

	export function read()
		print("acc={self.acc}\n")
	end 'read'
end 'Log'

function main() returns ExitCode
	let h = spawn Log.create()
	try h.push(1) otherwise panic("an open mailbox with room takes the send")
	try h.push(2) otherwise panic("an open mailbox with room takes the send")
	try h.push(3) otherwise panic("an open mailbox with room takes the send")
	try h.read() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
acc=123
```

<!-- test: a-long-backlog-of-string-messages-keeps-fifo-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐ **A BACKLOG LONGER THAN ONE TURN'S BATCH, EVERY MESSAGE CARRYING A HEAP `String`.** At one processor with preemption off the
service does not run until `main` parks at the `await`, so all 100 `note` messages are queued at once, more than the 64
a service takes per turn. The handler checks every message against the index FIFO order says it must carry, and the reply
reports the count, any message that arrived out of place, and the first and last three. Exit 0 also says no payload
leaked across the turn boundary (exit 101).
```maxon
typealias Tally = int(0 to 1000)

let backlog = 100 as Tally

let edge = 3

service FifoTape
	var seen as Tally
	var misplaced as Tally
	var trail as String

	static function create() returns Self
		return Self{seen: 0, misplaced: 0, trail: ""}
	end 'create'

	export function note(mutates self, s String)
		if s != "m{self.seen}" 'outOfPlace'
			self.misplaced = try self.misplaced + 1 otherwise panic("out of range")
		end 'outOfPlace'
		if self.seen < edge or self.seen >= backlog - edge 'atAnEdge'
			self.trail = "{self.trail} {s}"
		end 'atAnEdge'
		self.seen = try self.seen + 1 otherwise panic("out of range")
	end 'note'

	export function report() returns String
		return "seen={self.seen} misplaced={self.misplaced}{self.trail}"
	end 'report'
end 'FifoTape'

function main() returns ExitCode
	let h = spawn FifoTape.create()
	for i in 0 upto backlog 'fill'
		try h.note("m{i}") otherwise panic("an open mailbox with room takes the send")
	end 'fill'
	let summary = try await h.report() otherwise 'gone'
		h.handle.shutdown()
		h.wait()
		return 9
	end 'gone'
	print("{summary}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
seen=100 misplaced=0 m0 m1 m2 m97 m98 m99
```

<!-- test: the-first-message-to-a-service-that-has-never-run-and-the-queue-behind-it-keep-fifo-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐ **THE FIRST MESSAGE TO A SERVICE THAT HAS NEVER RUN, AND EVERY MESSAGE BEHIND IT.** At one processor with preemption off
the service has not started when `main` sends `m0` and the 18 messages after it, so all 19 are queued behind the service's
start. The service must answer `m0` first and then the rest in send order. Every message carries a heap `String`, and the
handler checks each against the index FIFO order says it must carry; a first message answered out of turn, answered twice or
dropped shows as `misplaced` or as a short `seen`. Exit 0 also says the first message's `String` was released exactly once
(exit 101).
```maxon
typealias Tally = int(0 to 1000)

let backlog = 19 as Tally

let edge = 2

service InboxTape
	var seen as Tally
	var misplaced as Tally
	var trail as String

	static function create() returns Self
		return Self{seen: 0, misplaced: 0, trail: ""}
	end 'create'

	export function note(mutates self, s String)
		if s != "m{self.seen}" 'outOfPlace'
			self.misplaced = try self.misplaced + 1 otherwise panic("out of range")
		end 'outOfPlace'
		if self.seen < edge or self.seen >= backlog - edge 'atAnEdge'
			self.trail = "{self.trail} {s}"
		end 'atAnEdge'
		self.seen = try self.seen + 1 otherwise panic("out of range")
	end 'note'

	export function report() returns String
		return "seen={self.seen} misplaced={self.misplaced}{self.trail}"
	end 'report'
end 'InboxTape'

function main() returns ExitCode
	let h = spawn InboxTape.create()
	for i in 0 upto backlog 'fill'
		try h.note("m{i}") otherwise panic("an open mailbox with room takes the send")
	end 'fill'
	let summary = try await h.report() otherwise 'gone'
		h.handle.shutdown()
		h.wait()
		return 9
	end 'gone'
	print("{summary}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
seen=19 misplaced=0 m0 m1 m17 m18
```

<!-- test: a-send-to-a-shut-down-service-drops-every-argument -->
⭐ **A BACKLOG SENT AFTER `shutdown()`, EVERY MESSAGE CARRYING A HEAP `String`.** `shutdown()` closes the
mailbox, so each of 100 `keep` sends is refused with `serviceStopped`, which carries nothing back: the `String`
of a refused send is dropped, the handler never runs and no `kept` line prints. After every 25th a reply-bearing
`value` is awaited, and the one `try` of `try await` catches the same refusal. Exit 0 says every refused
`String` was released (a leaked one is exit 99).
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Tally = int(0 to 1000)

let backlog = 100 as Tally

let replyEvery = 25 as Tally

service Backlog
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + 1 otherwise panic("out of range")
		print("kept {s}\n")
	end 'keep'

	export function value() returns Integer
		return self.n
	end 'value'
end 'Backlog'


function main() returns ExitCode
	let h = spawn Backlog.create()
	h.handle.shutdown()
	var refused = 0 as Tally
	var valueRefused = 0 as Tally
	for i in 0 upto backlog 'fill'
		try h.keep("s{i}") otherwise (e) 'keepRefused'
			match e 'keepWhy'
				serviceStopped or
				cancelled then refused = try refused + 1 otherwise panic("out of range")
			end 'keepWhy'
		end 'keepRefused'
		if (i + 1) mod replyEvery == 0 'replyHere'
			let v = try await h.value() otherwise (e) 'valueGone'
				match e 'valueWhy'
					serviceStopped or
					cancelled then valueRefused = try valueRefused + 1 otherwise panic("out of range")
				end 'valueWhy'
				continue
			end 'valueGone'
			print("answered {v}\n")
		end 'replyHere'
	end 'fill'
	print("refused={refused} valueRefused={valueRefused}\n")
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
refused=100 valueRefused=4
```

<!-- test: a-queue-refilled-after-it-drained-keeps-fifo-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐ **A QUEUE THAT DRAINED COMPLETELY AND FILLS AGAIN KEEPS SEND ORDER.** At one processor with preemption off the service runs
only when `main` parks at an `await`. Six `note` messages and the awaited `sync` go through the mailbox first and the service
takes them all, which leaves its queue empty. Eighteen more `note` messages follow, and the order must continue from where
the first batch stopped. Every message carries a heap `String`, and the handler checks each against the index FIFO order says
it must carry; a message lost, repeated or reordered across the drain shows as `misplaced` and a payload dropped or doubled
as a leak or a double free (exit 101).
```maxon
typealias Tally = int(0 to 1000)

let firstBatch = 6 as Tally

let secondBatch = 18 as Tally

service WrapTape
	var seen as Tally
	var misplaced as Tally

	static function create() returns Self
		return Self{seen: 0, misplaced: 0}
	end 'create'

	export function note(mutates self, s String)
		if s != "m{self.seen}" 'outOfPlace'
			self.misplaced = try self.misplaced + 1 otherwise panic("out of range")
		end 'outOfPlace'
		self.seen = try self.seen + 1 otherwise panic("out of range")
	end 'note'

	export function sync() returns Tally
		return self.seen
	end 'sync'

	export function report() returns String
		return "seen={self.seen} misplaced={self.misplaced}"
	end 'report'
end 'WrapTape'

function main() returns ExitCode
	let h = spawn WrapTape.create()
	var next = 0 as Tally
	for _ in 0 upto firstBatch 'first'
		try h.note("m{next}") otherwise panic("an open mailbox with room takes the send")
		next = next + 1
	end 'first'
	let drained = try await h.sync() otherwise 'syncFailed'
		h.handle.shutdown()
		h.wait()
		return 9
	end 'syncFailed'
	for _ in 0 upto secondBatch 'second'
		try h.note("m{next}") otherwise panic("an open mailbox with room takes the send")
		next = next + 1
	end 'second'
	let summary = try await h.report() otherwise 'reportFailed'
		h.handle.shutdown()
		h.wait()
		return 9
	end 'reportFailed'
	print("drained={drained}\n")
	print("{summary}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
drained=6
seen=24 misplaced=0
```

<!-- test: a-long-queue-refilled-after-it-drained-keeps-fifo-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐ **A LONG QUEUE THAT DRAINED COMPLETELY AND FILLS AGAIN KEEPS SEND ORDER.** At one processor with preemption off the service
runs only when `main` parks at an `await`. Forty `note` messages queue first, and the awaited `sync` behind them makes the
service take every one. Forty more follow, longer than one turn's batch of 64 once the first batch is counted again. Each
message carries a heap `String` and the handler checks it against the index FIFO order says it must carry, so an order that
breaks across the drain, or a heap that does (exit 101), shows here.
```maxon
typealias Tally = int(0 to 1000)

let burst = 40 as Tally

service ShrinkTape
	var seen as Tally
	var misplaced as Tally

	static function create() returns Self
		return Self{seen: 0, misplaced: 0}
	end 'create'

	export function note(mutates self, s String)
		if s != "m{self.seen}" 'outOfPlace'
			self.misplaced = try self.misplaced + 1 otherwise panic("out of range")
		end 'outOfPlace'
		self.seen = try self.seen + 1 otherwise panic("out of range")
	end 'note'

	export function sync() returns Tally
		return self.seen
	end 'sync'

	export function report() returns String
		return "seen={self.seen} misplaced={self.misplaced}"
	end 'report'
end 'ShrinkTape'

function main() returns ExitCode
	let h = spawn ShrinkTape.create()
	var next = 0 as Tally
	for _ in 0 upto burst 'grow'
		try h.note("m{next}") otherwise panic("an open mailbox with room takes the send")
		next = next + 1
	end 'grow'
	let drained = try await h.sync() otherwise 'syncFailed'
		h.handle.shutdown()
		h.wait()
		return 9
	end 'syncFailed'
	for _ in 0 upto burst 'again'
		try h.note("m{next}") otherwise panic("an open mailbox with room takes the send")
		next = next + 1
	end 'again'
	let summary = try await h.report() otherwise 'reportFailed'
		h.handle.shutdown()
		h.wait()
		return 9
	end 'reportFailed'
	print("drained={drained}\n")
	print("{summary}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
drained=40
seen=80 misplaced=0
```

<!-- test: two-instances-are-independent -->
Two spawns of one type are two services with two states.

⚠ **THE ORDER OF THE TWO PRINTS IS FORCED BY CAUSALITY AND NOT BY LUCK.** `b` prints its own count and then
sends `report` to `a`, so `a`'s line cannot be written until `b`'s handler has already written its own — two
services printing on two green threads with nothing between them would be ordered by the scheduler. Sending
`a`'s handle to `b`'s handler is what buys that ordering; `borrow.a-sent-handle-may-be-kept-by-the-handler`
pins a sent handle on its own.
```maxon
service Counter
	var id as Integer
	var n as Integer

	static function create(id Integer) returns Self
		return Self{id: id, n: 0}
	end 'create'

	export function tick(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'tick'

	export function report()
		print("{self.id}={self.n}\n")
	end 'report'

	export function reportThen(peer Counter.handle)
		print("{self.id}={self.n}\n")
		try peer.report() otherwise panic("an open mailbox with room takes the send")
	end 'reportThen'
end 'Counter'

function main() returns ExitCode
	let a = spawn Counter.create(1)
	let b = spawn Counter.create(2)
	try a.tick() otherwise panic("an open mailbox with room takes the send")
	try a.tick() otherwise panic("an open mailbox with room takes the send")
	try b.tick() otherwise panic("an open mailbox with room takes the send")
	try b.reportThen(a) otherwise panic("an open mailbox with room takes the send")
	b.handle.shutdown()
	b.wait()
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
2=1
1=2
```

<!-- test: error.a-private-method-is-absent-from-the-handle -->
A private helper is not on the handle, so a call to it through the handle is not a message.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	function record(mutates self, v Integer)
		self.count = v
	end 'record'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	h.record(1)
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3136: specs/services/error.a-private-method-is-absent-from-the-handle.maxon:16:4: 'record' is not a message of 'Calc.handle': a handle reaches the export and public instance methods of 'Calc' that declare no type parameters of their own, each a message; export it, or call it inside a message
```

<!-- test: shutdown-drains-what-is-queued -->
`shutdown()` is a graceful drain, not a kill: it closes the mailbox once everything already queued has run, so
every message sent before it still runs.

⚠ `shutdown` is the handle's own method and is not a message of `Log`. It follows `clone`'s precedent
exactly (`Parser.structCloneIsSynthesized`): a service that declares an `export function shutdown()` of its
own WINS, and the compiler's close is then unspellable for it — which leaves dropping the last handle, the
other road to the same drain.
```maxon
service Log
	var acc as Integer

	static function create() returns Self
		return Self{acc: 0}
	end 'create'

	export function push(mutates self, d Integer)
		self.acc = try self.acc + d otherwise panic("out of range")
	end 'push'

	export function read()
		print("acc={self.acc}\n")
	end 'read'
end 'Log'

function main() returns ExitCode
	let h = spawn Log.create()
	try h.push(1) otherwise panic("an open mailbox with room takes the send")
	try h.push(2) otherwise panic("an open mailbox with room takes the send")
	try h.read() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
acc=3
```

<!-- test: a-handed-back-argument-can-be-resent -->
<!-- procs: 1 -->
The value a refused send hands back is the caller's own again, so it can be sent again. `Resp` has a destructor, so
`take` is a message that takes a value that cannot be dropped, and its send error hands the argument back with
`serviceStopped(back)`. A retry loop puts the returned `Resp` in the `var` it came from and sends it to the next
service until it lands: the first two services have been shut down and refuse it, the third runs. The output shows one
refusal for each stopped service and one `fin`, and exit 0 says nothing was ended twice or left over.
```maxon
typealias Code = int(0 to 999)

typealias Tally = int(0 to 1000)

typealias SinkHandles = Array with Sink.handle

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

service Sink
	var taken as Tally

	static function create() returns Self
		return Self{taken: 0}
	end 'create'

	export function take(mutates self, consumes r Resp)
		self.taken = try self.taken + 1 otherwise panic("out of range")
		r.fin()
	end 'take'
end 'Sink'

function main() returns ExitCode
	let first = spawn Sink.create()
	let second = spawn Sink.create()
	let live = spawn Sink.create()
	first.handle.shutdown()
	second.handle.shutdown()
	var targets = SinkHandles.create(0)
	targets.push(first.handle)
	targets.push(second.handle)
	targets.push(live.handle)
	var pending = Resp.create(1)
	var next = 0 as Tally

	while true 'untilItLands'
		let target = try targets.get(next as ElementIndex) otherwise panic("a running service ends the search")
		next = try next + 1 otherwise panic("out of range")
		try target.take(pending) otherwise (e) 'refused'
			match consumes e 'why'
				serviceStopped(back) then pending = back
				cancelled(back) then pending = back
			end 'why'
			print("refused\n")
			continue
		end 'refused'
		break
	end 'untilItLands'

	live.handle.shutdown()
	live.wait()
	first.wait()
	second.wait()
	return 0
end 'main'
```
```stdout
refused
refused
fin 1
```
```exitcode
0
```

<!-- test: a-let-sent-after-shutdown-is-refused-and-released -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐⭐ **A `let` THE REFUSED SEND MOVED IS RELEASED EXACTLY ONCE.** The second `keep` is sent
after `shutdown()`, so the mailbox is closed and the send is refused with `serviceStopped`, which carries nothing
back: the `String` the `let` moved is dropped. The first `keep`, queued before the shutdown, still runs when the
owner waits. Exit 0 says the refused `String` was released once and the queued one by the service (a leak is exit 99).
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + 1 otherwise panic("out of range")
		print("kept {s}\n")
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let first = "a{1}"
	try h.keep(first) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	let second = "b{2}"
	try h.keep(second) otherwise (e) 'refused'
		match e 'why'
			serviceStopped or
			cancelled then print("refused\n")
		end 'why'
	end 'refused'
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
refused
kept a1
```

### A send after an owner's `shutdown()` names the rewrite that keeps the owner

`shutdown()` consumes the owner, so a send that follows it reads a moved value (E3102). Where the use goes through the owner's
handle (a send, `.handle`, or the owner lent where a handle is expected), the message names the two programs the author
may mean, and `fix --choices` writes `s.handle.shutdown()`. Any other E3102 keeps the message of its move, as every one
does in code that a message, a factory or a `finish` runs, which may not wait for the service's end (E3221).

<!-- test: error.a-send-after-the-owners-shutdown-names-the-rewrite -->
The owner is moved by `shutdown()` and then sent to.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function main() returns ExitCode
	let s = spawn Calc.create()
	s.shutdown()
	try s.add(1) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-send-after-the-owners-shutdown-names-the-rewrite.maxon:19:6: use of moved value 's': its ownership moved to parameter 'self'; send before 's.shutdown()', or write 's.handle.shutdown()' and end with 's.wait()'
```

<!-- test: error.a-send-in-a-loop-after-the-owners-shutdown-names-the-rewrite -->
The send is met again in a later lap, after the shutdown below it.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function main() returns ExitCode
	let s = spawn Calc.create()
	var lap = 0 as Tally
	while lap < 2 'laps'
		try s.add(1) otherwise ignore
		s.shutdown()
		lap = lap + 1
	end 'laps'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-send-in-a-loop-after-the-owners-shutdown-names-the-rewrite.maxon:20:7: use of moved value 's': it was moved in an earlier iteration of this loop; send before 's.shutdown()', or write 's.handle.shutdown()' and end with 's.wait()'
```

<!-- test: error.a-send-after-a-shutdown-on-one-path-names-the-rewrite -->
Only one path shut the owner down, and no path ended it any other way.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function pick() returns bool
	return false
end 'pick'

function main() returns ExitCode
	let s = spawn Calc.create()
	if pick() 'many'
		s.shutdown()
	end 'many'
	try s.add(1) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-send-after-a-shutdown-on-one-path-names-the-rewrite.maxon:25:6: use of moved value 's': its ownership moved to parameter 'self'; send before 's.shutdown()', or write 's.handle.shutdown()' and end with 's.wait()'
```

<!-- test: error.a-send-after-stop-now-names-the-move-alone -->
`stopNow()` drops what is queued, so no rewrite of it keeps the send.
```maxon
typealias Tally = int(0 to 1000)

service Calc implements StopsNow
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function main() returns ExitCode
	let s = spawn Calc.create()
	s.stopNow()
	try s.add(1) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-send-after-stop-now-names-the-move-alone.maxon:19:6: use of moved value 's': its ownership moved to parameter 'self'
```

<!-- test: error.a-send-after-wait-names-the-move-alone -->
`wait()` has returned once the service ended, so no rewrite keeps the send.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function main() returns ExitCode
	let s = spawn Calc.create()
	s.wait()
	try s.add(1) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-send-after-wait-names-the-move-alone.maxon:19:6: use of moved value 's': its ownership moved to parameter 'self'
```

<!-- test: error.a-send-after-a-shutdown-or-a-wait-names-the-move-alone -->
One path's `wait()` moved the owner, which a shutdown through the handle would not keep.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function pick() returns bool
	return false
end 'pick'

function main() returns ExitCode
	let s = spawn Calc.create()
	if pick() 'many'
		s.shutdown()
	end 'many' else 'few'
		s.wait()
	end 'few'
	try s.add(1) otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-send-after-a-shutdown-or-a-wait-names-the-move-alone.maxon:27:6: use of moved value 's': its ownership moved to parameter 'self'
```

<!-- test: error.a-wait-after-shutdown-names-the-move-alone -->
The use is another end of the owner and not one through its handle.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function main() returns ExitCode
	let s = spawn Calc.create()
	s.shutdown()
	s.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-wait-after-shutdown-names-the-move-alone.maxon:19:2: use of moved value 's': its ownership moved to parameter 'self'
```

<!-- test: error.a-shutdown-met-again-in-a-loop-names-the-move-alone -->
The use met again in a later lap is the shutdown itself, which is not one through the handle.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function main() returns ExitCode
	let s = spawn Calc.create()
	var lap = 0 as Tally
	while lap < 2 'laps'
		s.shutdown()
		lap = lap + 1
	end 'laps'
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-shutdown-met-again-in-a-loop-names-the-move-alone.maxon:20:3: use of moved value 's': it was moved in an earlier iteration of this loop
```

<!-- test: error.an-owner-field-used-after-its-shutdown-names-the-move-alone -->
A field's owner is ended by what holds it, so `wait()` on it is not the rewrite's to name.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

type Holder
	export var s as Calc.owner

	static function create() returns Self
		return Self{s: spawn Calc.create()}
	end 'create'

	function close(consumes self)
		self.s.shutdown()
	end 'close'
end 'Holder'

function main() returns ExitCode
	let h = Holder.create()
	h.s.shutdown()
	try h.s.add(1) otherwise ignore
	h.close()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.an-owner-field-used-after-its-shutdown-names-the-move-alone.maxon:31:8: 'h.s' was moved into parameter 'self' at line 30; assign 'h.s' again before using it
error E3102: specs/services/error.an-owner-field-used-after-its-shutdown-names-the-move-alone.maxon:32:2: 'h' lost 'h.s', which was moved into parameter 'self' at line 30, so it cannot be used as a whole; use its other fields, or assign 'h.s' again first
```

<!-- test: error.a-send-after-shutdown-in-a-message-names-the-move-alone -->
A message may not wait for another service's end (E3221), so it is not told to.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

service Boss
	static function create() returns Self
		return Self{}
	end 'create'

	export function run()
		let s = spawn Calc.create()
		s.shutdown()
		try s.add(1) otherwise ignore
	end 'run'
end 'Boss'

function main() returns ExitCode
	let b = spawn Boss.create()
	try b.run() otherwise ignore
	b.handle.shutdown()
	b.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-send-after-shutdown-in-a-message-names-the-move-alone.maxon:24:7: use of moved value 's': its ownership moved to parameter 'self'
```

<!-- test: error.a-send-after-shutdown-in-a-helper-a-message-calls-names-the-move-alone -->
The message `run` calls `helper`, so `helper` may not wait for the service's end either.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function helper()
	let s = spawn Calc.create()
	s.shutdown()
	try s.add(1) otherwise ignore
end 'helper'

service Boss
	static function create() returns Self
		return Self{}
	end 'create'

	export function run()
		helper()
	end 'run'
end 'Boss'

function main() returns ExitCode
	let b = spawn Boss.create()
	try b.run() otherwise ignore
	b.handle.shutdown()
	b.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/error.a-send-after-shutdown-in-a-helper-a-message-calls-names-the-move-alone.maxon:19:6: use of moved value 's': its ownership moved to parameter 'self'
```

### An extension adds no message, factory or finish of a service, and no service or policy interface

A service's messages, its factories and its `finish` are the wire format and the life of the service its declaration
owns, so every rule that holds them walks the declaration's body. An extension of a service, whichever module writes
it, adds none of them: the message, the static factory and the `finish` are declared in the service. A helper that is
no message, a static that returns another type, a typealias and a method with type parameters of its own stay legal.
Nor does an extension of any type add what the compiler reads from its declaration alone: a conformance to an
interface of the library's `services` module, or to one that extends one, and a method that meets a requirement of such
an interface that the declaration implements.

<!-- test: error.an-extension-message-of-a-service-is-refused -->
An exported instance method of an extension is a message of the service it extends in every caller's eyes, and the
service's own rules would never see it: this one awaits its own service while it holds it.
```maxon
typealias Amount = int(0 to 1000000)

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

extension Holder
	export function ask(mutates self) returns Amount
		print("ask: holding Holder\n")
		self.n = try await self.handle.peek() otherwise 0
		return self.n
	end 'ask'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let n = try await h.ask() otherwise 0
	print("main: {n}\n")
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-message-of-a-service-is-refused.maxon:17:18: An extension of 'Holder' adds the message 'ask': a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
```

<!-- test: error.an-extension-message-taking-a-mutable-array-is-refused -->
The rule that a message's parameter crosses to the service never saw this one, so it would have let a `mutates` array
go into the mailbox.
```maxon
export typealias Amount = int(0 to 1000000)

export typealias Amounts = Array with Amount

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

extension Holder
	export function take(mutates xs Amounts)
		xs.push(1)
	end 'take'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	var xs = Amounts.create(0)
	try h.take(xs) otherwise ignore
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-message-taking-a-mutable-array-is-refused.maxon:19:18: An extension of 'Holder' adds the message 'take': a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
```

<!-- test: error.an-extension-factory-of-a-service-is-refused -->
A static function of an extension that returns the service is a factory a `spawn` would call, and the checks of a
service's factories never saw it.
```maxon
typealias Amount = int(0 to 1000000)

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

extension Holder
	static function make() returns Self
		return Self{n: 9}
	end 'make'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.make()
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-factory-of-a-service-is-refused.maxon:17:18: An extension of 'Holder' adds the factory 'make': a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
```

<!-- test: error.an-extension-finish-of-a-service-that-implements-ends-is-refused -->
The service says it implements `Ends`, and only a `finish` its own body declares is the one that runs when it stops.
```maxon
typealias Amount = int(0 to 1000000)

service Holder implements Ends
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

extension Holder
	function finish(consumes self)
		print("finish\n")
	end 'finish'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.an-extension-finish-of-a-service-that-implements-ends-is-refused.maxon:4:9: Partial interface implementation: type 'Holder' is missing 1 method(s):
  - finish(consumes self) returns void: an extension's 'finish' meets no requirement of an interface of the library's `services` module, so declare it in the declaration of 'Holder'
error E3994: specs/services/error.an-extension-finish-of-a-service-that-implements-ends-is-refused.maxon:17:11: An extension of 'Holder' adds a `finish`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
```

<!-- test: error.an-extension-finish-of-a-service-that-does-not-implement-ends-is-refused -->
A service that does not implement `Ends` is not finished by a method of that name either, so the extension's would be
a method no stop ever runs.
```maxon
typealias Amount = int(0 to 1000000)

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

extension Holder
	function finish(consumes self)
		print("finish\n")
	end 'finish'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-finish-of-a-service-that-does-not-implement-ends-is-refused.maxon:17:11: An extension of 'Holder' adds a `finish`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
```

<!-- test: error.an-extension-that-makes-a-service-implement-ends-is-refused -->
`Ends` is the contract of the finish a service's declaration owns, so an extension may not give the service that
conformance, however the body's `finish` is written.
```maxon
typealias Amount = int(0 to 1000000)

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'

	function finish(consumes self)
		print("finish\n")
	end 'finish'
end 'Holder'

extension Holder implements Ends
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-that-makes-a-service-implement-ends-is-refused.maxon:20:11: An extension of 'Holder' adds the conformance to `Ends`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
```

<!-- test: error.an-extension-of-a-service-of-another-module-adds-no-message -->
The module that writes the extension is not the service's, and its message is as much refused there as in the
service's own module.
```maxon
// --- file: sub/holder.maxon
export typealias Amount = int(0 to 1000000)

export service Holder
	var n as Amount

	export static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

// --- file: main.maxon
extension sub.Holder
	export function ask() returns sub.Amount
		return try await self.handle.peek() otherwise 0
	end 'ask'
end 'Holder'

function main() returns ExitCode
	let h = spawn sub.Holder.create()
	let n = try await h.ask() otherwise 0
	print("main: {n}\n")
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-of-a-service-of-another-module-adds-no-message.maxon:19:18: An extension of 'Holder' adds the message 'ask': a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
```

<!-- test: an-extension-of-a-service-may-add-a-helper-a-typealias-and-a-static-of-another-type -->
A method that is not exported is no message, a static that returns another type is no factory, and a typealias is
neither: the service's own code reaches them, and a caller reaches the static.
```maxon
typealias Amount = int(0 to 1000000)

type Gauge
	let level as Amount

	static function make(level Amount) returns Self
		return Self{level: level}
	end 'make'
end 'Gauge'

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function doubled() returns Amount
		return try self.twice() as Amount otherwise 0
	end 'doubled'
end 'Holder'

extension Holder
	typealias Reading = int(0 to 2000000)

	function twice() returns Reading
		return self.n + self.n
	end 'twice'

	static function gauge() returns Gauge
		return Gauge.make(5)
	end 'gauge'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let d = try await h.doubled() otherwise 0
	print("{d} {Holder.gauge().level}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
6 5
```
```exitcode
0
```

<!-- test: an-extension-method-of-a-service-with-type-parameters-of-its-own-is-no-message -->
A method with type parameters of its own is no message even where it is exported, so an extension may add one that
the service's own code calls.
```maxon
typealias Amount = int(0 to 1000000)

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function viaEcho() returns Amount
		return self.echo(self.n)
	end 'viaEcho'
end 'Holder'

extension Holder
	public function echo(consumes x T) uses T returns T
		return x
	end 'echo'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let n = try await h.viaEcho() otherwise 0
	print("{n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: an-extension-of-an-interface-a-service-implements-adds-a-method-to-it -->
An extension of the interface adds to every type that implements it and to no service's declaration: the service
calls the method as its own.
```maxon
typealias Amount = int(0 to 1000000)

interface Sized
	function size() returns Amount
end 'Sized'

extension Sized
	function twiceSize() returns Amount
		return try self.size() + self.size() otherwise 0
	end 'twiceSize'
end 'Sized'

service Holder implements Sized
	var n as Amount

	static function create() returns Self
		return Self{n: 4}
	end 'create'

	function size() returns Amount
		return self.n
	end 'size'

	export function bigger() returns Amount
		return self.twiceSize()
	end 'bigger'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let n = try await h.bigger() otherwise 0
	print("{n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
8
```
```exitcode
0
```

<!-- test: error.an-extension-method-that-meets-a-requirement-is-no-message-of-the-interface-handle -->
A method that is not exported may meet a requirement of an interface the service implements, from an extension, but it
is no message, so the service's handle cannot become the interface's handle: a send through it would reach no message.
```maxon
typealias Amount = int(0 to 1000000)

interface Logger
	function level() returns Amount
end 'Logger'

service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

extension Holder
	function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let l = h.handle as Logger.handle
	let n = try await l.level() otherwise 0
	print("{n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3136: specs/services/error.an-extension-method-that-meets-a-requirement-is-no-message-of-the-interface-handle.maxon:28:19: `interface Logger` requires `level`, and `service Holder` implements it in an extension, not as an `export` or `public` method of the service — so it is not a message of `Holder`, and `Logger.handle` cannot send it to every service behind it. Declare `level` in `service Holder` as an `export` or `public` instance method
```

<!-- test: an-extension-method-that-meets-a-requirement-serves-the-service-s-own-code -->
The same service, never made the interface's handle, compiles: the extension's method meets the requirement and the
service's own message calls it.
```maxon
typealias Amount = int(0 to 1000000)

interface Logger
	function level() returns Amount
end 'Logger'

service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.level()
	end 'peek'
end 'Holder'

extension Holder
	function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let n = try await h.peek() otherwise 0
	print("{n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: error.an-exported-extension-method-that-meets-a-requirement-is-refused -->
Exported, the extension's method would be a message no walk of the service holds, so it is refused, and the interface's
handle made of the service's handle has nothing to send for the requirement.
```maxon
typealias Amount = int(0 to 1000000)

interface Logger
	function level() returns Amount
end 'Logger'

service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

extension Holder
	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let l = h.handle as Logger.handle
	let n = try await l.level() otherwise 0
	print("{n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-exported-extension-method-that-meets-a-requirement-is-refused.maxon:21:18: An extension of 'Holder' adds the message 'level': a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
```

<!-- test: error.an-extension-that-makes-a-service-stop-at-once-is-refused -->
Whether a service stops at once is read from its declaration, which types every await of its replies: an extension may
not give it `StopsNow`, nor make its handle a `StopsNow.handle` that stops it.
```maxon
typealias Amount = int(0 to 1000000)

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function slow() returns Amount
		return self.n
	end 'slow'
end 'Holder'

extension Holder implements StopsNow
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let first = try h.slow() otherwise panic("send")
	let s = h.handle as StopsNow.handle
	s.stopNow()
	let a = await first
	print("{a}\n")
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-that-makes-a-service-stop-at-once-is-refused.maxon:16:11: An extension of 'Holder' adds the conformance to `StopsNow`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
error E3005: specs/services/error.an-extension-that-makes-a-service-stop-at-once-is-refused.maxon:22:19: 'Holder' does not implement 'stdlib.services.StopsNow', so its handle is no handle of 'stdlib.services.StopsNow': declare 'service Holder implements stdlib.services.StopsNow'
```

<!-- test: error.an-extension-conformance-to-an-interface-that-extends-stopsnow-is-refused -->
An interface that extends `StopsNow` carries it: an extension may not give a service that conformance either.
```maxon
typealias Amount = int(0 to 1000000)

interface Stoppable extends StopsNow
end 'Stoppable'

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function slow() returns Amount
		return self.n
	end 'slow'
end 'Holder'

extension Holder implements Stoppable
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let first = try h.slow() otherwise panic("send")
	let s = h.handle as Stoppable.handle
	s.stopNow()
	let a = await first
	print("{a}\n")
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-conformance-to-an-interface-that-extends-stopsnow-is-refused.maxon:19:11: An extension of 'Holder' adds the conformance to `Stoppable`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in `service Holder`
error E3005: specs/services/error.an-extension-conformance-to-an-interface-that-extends-stopsnow-is-refused.maxon:25:19: 'Holder' does not implement 'Stoppable', so its handle is no handle of 'Stoppable': declare 'service Holder implements Stoppable'
```

<!-- test: error.an-extension-shed-of-a-shedding-policy-is-refused -->
A send runs its policy's `shed` whatever the code that sends sees, so the policy's declaration has it: an extension of a
type that implements `SheddingPolicy` may not add it.
```maxon
service Feed
	var sampler as Halve
	var seen as Count

	static function create() returns Self
		return Self{sampler: Halve.create(), seen: 0}
	end 'create'

	@policy self.sampler
	export function sample(mutates self, n Count)
		self.seen = n
	end 'sample'
end 'Feed'

type Halve implements SheddingPolicy with Feed.Message
	var dropped as Count

	static function create() returns Self
		return Self{dropped: 0}
	end 'create'

	static function admit(arrival Arrival, message Feed.Message) returns Admission
		return Admission.refuse
	end 'admit'
end 'Halve'

extension Halve
	function shed(mutates self, pending PendingView with Feed.Message)
		print("shed\n")
		for i in 0 upto pending.count / 2 'half'
			try pending.shed(i) otherwise return
			self.dropped = try self.dropped + 1 otherwise 0
		end 'half'
	end 'shed'
end 'Halve'

function main() returns ExitCode
	let f = spawn Feed.create()
	try f.sample(2) otherwise ignore
	f.handle.shutdown()
	f.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.an-extension-shed-of-a-shedding-policy-is-refused.maxon:16:6: Partial interface implementation: type 'Halve' is missing 1 method(s):
  - shed(mutates self, pending PendingView with Feed.Message) returns void: an extension's 'shed' meets no requirement of an interface of the library's `services` module, so declare it in the declaration of 'Halve'
error E3994: specs/services/error.an-extension-shed-of-a-shedding-policy-is-refused.maxon:29:11: An extension of 'Halve' adds the method 'shed', which meets a requirement of `SheddingPolicy`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in the declaration of 'Halve'
```

<!-- test: error.an-extension-admit-of-an-overload-policy-is-refused -->
The same holds for the `admit` of a type that implements `OverloadPolicy`.
```maxon
service Feed
	var sampler as Gate
	var seen as Count

	static function create() returns Self
		return Self{sampler: Gate.create(), seen: 0}
	end 'create'

	@policy self.sampler
	export function sample(mutates self, n Count)
		self.seen = n
	end 'sample'
end 'Feed'

type Gate implements OverloadPolicy with Feed.Message
	var turned as Count

	static function create() returns Self
		return Self{turned: 0}
	end 'create'
end 'Gate'

extension Gate
	static function admit(arrival Arrival, message Feed.Message) returns Admission
		return Admission.refuse
	end 'admit'
end 'Gate'

function main() returns ExitCode
	let f = spawn Feed.create()
	try f.sample(2) otherwise ignore
	f.handle.shutdown()
	f.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.an-extension-admit-of-an-overload-policy-is-refused.maxon:16:6: Partial interface implementation: type 'Gate' is missing 1 method(s):
  - static admit(arrival Arrival, message Feed.Message) returns Admission: an extension's 'admit' meets no requirement of an interface of the library's `services` module, so declare it in the declaration of 'Gate'
error E3994: specs/services/error.an-extension-admit-of-an-overload-policy-is-refused.maxon:25:18: An extension of 'Gate' adds the method 'admit', which meets a requirement of `OverloadPolicy`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in the declaration of 'Gate'
```

<!-- test: error.an-extension-that-makes-a-policy-shed-is-refused -->
How a policy treats a message is read from its declaration: an extension may not make an `OverloadPolicy` a
`SheddingPolicy`, which its sends would never shed for.
```maxon
service Feed
	var sampler as Halve
	var seen as Count

	static function create() returns Self
		return Self{sampler: Halve.create(), seen: 0}
	end 'create'

	@policy self.sampler
	export function sample(mutates self, n Count)
		self.seen = n
	end 'sample'
end 'Feed'

type Halve implements OverloadPolicy with Feed.Message
	var dropped as Count

	static function create() returns Self
		return Self{dropped: 0}
	end 'create'

	static function admit(arrival Arrival, message Feed.Message) returns Admission
		return Admission.queue
	end 'admit'
end 'Halve'

extension Halve implements SheddingPolicy with Feed.Message
	function shed(mutates self, pending PendingView with Feed.Message)
		print("shed\n")
	end 'shed'
end 'Halve'

function main() returns ExitCode
	let f = spawn Feed.create()
	try f.sample(2) otherwise ignore
	f.handle.shutdown()
	f.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-that-makes-a-policy-shed-is-refused.maxon:28:11: An extension of 'Halve' adds the conformance to `SheddingPolicy with Feed.Message`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in the declaration of 'Halve'
```

<!-- test: error.an-extension-in-another-module-that-makes-a-policy-shed-is-refused -->
Nor may an extension in another module, whose sends of the service would see the policy otherwise than its own module.
```maxon
// --- file: sub/feed.maxon
export service Feed
	var sampler as Halve
	var seen as Count

	export static function create() returns Self
		return Self{sampler: Halve.create(), seen: 0}
	end 'create'

	@policy self.sampler
	export function sample(mutates self, n Count)
		self.seen = n
	end 'sample'
end 'Feed'

export type Halve implements OverloadPolicy with Feed.Message
	export var dropped as Count

	export static function create() returns Self
		return Self{dropped: 0}
	end 'create'

	export static function admit(arrival Arrival, message Feed.Message) returns Admission
		return Admission.queue
	end 'admit'
end 'Halve'

// --- file: main.maxon
extension sub.Halve implements SheddingPolicy with sub.Feed.Message
	function shed(mutates self, pending PendingView with sub.Feed.Message)
		print("shed\n")
	end 'shed'
end 'Halve'

function main() returns ExitCode
	let f = spawn sub.Feed.create()
	try f.sample(2) otherwise ignore
	f.handle.shutdown()
	f.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-in-another-module-that-makes-a-policy-shed-is-refused.maxon:30:11: An extension of 'Halve' adds the conformance to `SheddingPolicy with Feed.Message`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in the declaration of 'Halve'
```

<!-- test: error.an-extension-of-ends-adds-no-finish -->
An extension of an interface adds its methods to every type that implements the interface, so an extension of `Ends`, or
of an interface that is or extends one of the library's `services` module, may not add a method that meets one of its
requirements: the type's declaration declares it, and one that does not lacks it.
```maxon
typealias Count = int(0 to 1000)

extension Ends
	function finish(consumes self)
		print("finish\n")
	end 'finish'
end 'Ends'

service Holder implements Ends
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self)
		self.n = 1
	end 'bump'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	try h.bump() otherwise ignore
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-of-ends-adds-no-finish.maxon:5:11: An extension of 'Ends' adds the method 'finish', which meets a requirement of `Ends`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in the declaration of each type that implements 'Ends'
error E3016: specs/services/error.an-extension-of-ends-adds-no-finish.maxon:10:9: Partial interface implementation: type 'Holder' is missing 1 method(s):
  - finish(consumes self) returns void: an extension's 'finish' meets no requirement of an interface of the library's `services` module, so declare it in the declaration of 'Holder'
```

<!-- test: error.an-extension-of-an-interface-that-extends-ends-adds-no-finish -->
The same holds for an interface that extends `Ends`.
```maxon
typealias Count = int(0 to 1000)

interface Finisher extends Ends, Droppable
	function tag() returns Count
end 'Finisher'

extension Finisher
	function finish(consumes self)
		print("finish\n")
	end 'finish'
end 'Finisher'

service Holder implements Finisher
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self)
		self.n = 1
	end 'bump'

	function tag() returns Count
		return 1
	end 'tag'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	try h.bump() otherwise ignore
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-of-an-interface-that-extends-ends-adds-no-finish.maxon:9:11: An extension of 'Finisher' adds the method 'finish', which meets a requirement of `Ends`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in the declaration of each type that implements 'Finisher'
error E3016: specs/services/error.an-extension-of-an-interface-that-extends-ends-adds-no-finish.maxon:14:9: Partial interface implementation: type 'Holder' is missing 1 method(s):
  - finish(consumes self) returns void (from Ends): an extension's 'finish' meets no requirement of an interface of the library's `services` module, so declare it in the declaration of 'Holder'
```

<!-- test: error.an-extension-of-an-interface-that-extends-a-shedding-policy-adds-no-shed -->
And for an interface that extends `SheddingPolicy`, whose `shed` a send's queue runs.
```maxon
typealias Count = int(0 to 1000)

interface MyShed extends SheddingPolicy with Feed.Message
end 'MyShed'

extension MyShed
	function shed(mutates self, pending PendingView with Feed.Message)
		print("shed\n")
	end 'shed'
end 'MyShed'

service Feed
	var sampler as Halve
	var seen as Count

	static function create() returns Self
		return Self{sampler: Halve.create(), seen: 0}
	end 'create'

	@policy self.sampler
	export function sample(mutates self, n Count)
		self.seen = n
	end 'sample'
end 'Feed'

type Halve implements MyShed
	var dropped as Count

	static function create() returns Self
		return Self{dropped: 0}
	end 'create'

	static function admit(arrival Arrival, message Feed.Message) returns Admission
		return Admission.queue
	end 'admit'
end 'Halve'

function main() returns ExitCode
	let f = spawn Feed.create()
	try f.sample(2) otherwise ignore
	f.handle.shutdown()
	f.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3994: specs/services/error.an-extension-of-an-interface-that-extends-a-shedding-policy-adds-no-shed.maxon:8:11: An extension of 'MyShed' adds the method 'shed', which meets a requirement of `SheddingPolicy`: a service's messages, factories and `finish`, a conformance to an interface of the library's `services` module or to one that extends one, and the methods that meet its requirements are read from the type's own declaration alone; declare it in the declaration of each type that implements 'MyShed'
error E3016: specs/services/error.an-extension-of-an-interface-that-extends-a-shedding-policy-adds-no-shed.maxon:27:6: Partial interface implementation: type 'Halve' is missing 1 method(s):
  - shed(mutates self, pending PendingView with Feed.Message) returns void (from SheddingPolicy): an extension's 'shed' meets no requirement of an interface of the library's `services` module, so declare it in the declaration of 'Halve'
```

<!-- test: error.a-shed-from-an-extension-of-another-interface-meets-no-requirement-of-a-shedding-policy -->
A method that an extension of another interface the type implements adds meets no requirement of a library interface
either: the policy's declaration lacks `shed`.
```maxon
typealias Count = int(0 to 1000)

interface Shedder
	function tag() returns Count
end 'Shedder'

extension Shedder
	function shed(mutates self, pending PendingView with Feed.Message)
		print("shed\n")
	end 'shed'
end 'Shedder'

service Feed
	var sampler as Halve
	var seen as Count

	static function create() returns Self
		return Self{sampler: Halve.create(), seen: 0}
	end 'create'

	@policy self.sampler
	export function sample(mutates self, n Count)
		self.seen = n
	end 'sample'
end 'Feed'

type Halve implements Shedder, SheddingPolicy with Feed.Message
	var dropped as Count

	static function create() returns Self
		return Self{dropped: 0}
	end 'create'

	static function admit(arrival Arrival, message Feed.Message) returns Admission
		return Admission.queue
	end 'admit'

	function tag() returns Count
		return 1
	end 'tag'
end 'Halve'

function main() returns ExitCode
	let f = spawn Feed.create()
	try f.sample(2) otherwise ignore
	f.handle.shutdown()
	f.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.a-shed-from-an-extension-of-another-interface-meets-no-requirement-of-a-shedding-policy.maxon:28:6: Partial interface implementation: type 'Halve' is missing 1 method(s):
  - shed(mutates self, pending PendingView with Feed.Message) returns void: an extension's 'shed' meets no requirement of an interface of the library's `services` module, so declare it in the declaration of 'Halve'
```

<!-- test: error.a-finish-from-an-extension-of-another-interface-meets-no-requirement-of-ends -->
Nor does a `finish` that an extension of another interface the service implements adds meet `Ends`'s.
```maxon
typealias Count = int(0 to 1000)

interface Finisher extends Droppable
	function tag() returns Count
end 'Finisher'

extension Finisher
	function finish(consumes self)
		print("finish\n")
	end 'finish'
end 'Finisher'

service Holder implements Ends, Finisher
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self)
		self.n = 1
	end 'bump'

	function tag() returns Count
		return 1
	end 'tag'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	try h.bump() otherwise ignore
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.a-finish-from-an-extension-of-another-interface-meets-no-requirement-of-ends.maxon:14:9: Partial interface implementation: type 'Holder' is missing 1 method(s):
  - finish(consumes self) returns void: an extension's 'finish' meets no requirement of an interface of the library's `services` module, so declare it in the declaration of 'Holder'
```

<!-- test: an-extension-of-an-interface-that-extends-ends-may-add-a-helper -->
An extension of such an interface may add a method that meets none of its requirements, and a type that declares its own
`finish` meets `Ends` whatever the extensions of its interfaces add.
```maxon
typealias Count = int(0 to 1000)

interface Finisher extends Ends, Droppable
	function tag() returns Count
end 'Finisher'

extension Finisher
	function doubled() returns Count
		return try self.tag() * 2 otherwise 0
	end 'doubled'
end 'Finisher'

service Holder implements Finisher
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self)
		self.n = self.doubled()
	end 'bump'

	function tag() returns Count
		return 3
	end 'tag'

	function finish(consumes self)
		print("finish {self.n}\n")
	end 'finish'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	try h.bump() otherwise ignore
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
finish 6
```
```exitcode
0
```

<!-- test: an-extension-may-give-a-service-another-interface-and-a-policy-a-helper -->
A conformance to an interface of the program's own, and a method that meets no requirement of the library's, stay legal
in an extension of a service or of a policy.
```maxon
typealias Amount = int(0 to 1000000)

interface Sized
	function size() returns Amount
end 'Sized'

service Holder
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function size() returns Amount
		return self.n
	end 'size'
end 'Holder'

extension Holder implements Sized
end 'Holder'

type Gate implements OverloadPolicy with Holder.Message
	var turned as Count

	static function create() returns Self
		return Self{turned: 0}
	end 'create'

	static function admit(arrival Arrival, message Holder.Message) returns Admission
		return Admission.queue
	end 'admit'
end 'Gate'

extension Gate
	function turns() returns Count
		return self.turned
	end 'turns'
end 'Gate'

function main() returns ExitCode
	let h = spawn Holder.create()
	let s = h.handle as Sized.handle
	let n = try await s.size() otherwise 0
	print("{n} {Gate.create().turns()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
3 0
```
```exitcode
0
```

### Code that reaches a refused declaration is not lowered

A declaration an error refused may lack what code that uses it needs: a state that says it implements Ends and declares
no `finish`, a policy that lacks `shed`, a message an extension adds, a type an extension in another module says
implements an interface it does not meet. The error at the declaration is the one
reported; a body that reaches it, by a type it holds or a call it makes, is checked as any other, and a lint past the
failure lowers no such body.

<!-- test: error.a-shutdown-of-a-service-whose-state-lacks-its-finish-reports-its-declaration -->
The shutdown ends the state by its `finish`, which the state lacks.
```maxon
typealias Amount = int(0 to 1000)

service Holder implements Ends
	var n as Amount

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

function ender(consumes h Holder.owner)
	h.shutdown()
end 'ender'

function main() returns ExitCode
	ender(spawn Holder.create())
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.a-shutdown-of-a-service-whose-state-lacks-its-finish-reports-its-declaration.maxon:4:9: Partial interface implementation: type 'Holder' is missing 1 method(s):
  - finish(consumes self) returns void
```

<!-- test: error.an-owner-dropped-whose-state-lacks-its-finish-reports-its-declaration -->
The owner's drop stops the service and ends its state by its `finish`, which the state lacks.
```maxon
typealias Amount = int(0 to 1000)

service Holder implements Ends
	var n as Amount

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function peek() returns Amount
		return self.n
	end 'peek'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let n = try await h.peek() otherwise 0
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.an-owner-dropped-whose-state-lacks-its-finish-reports-its-declaration.maxon:4:9: Partial interface implementation: type 'Holder' is missing 1 method(s):
  - finish(consumes self) returns void
```

<!-- test: error.a-send-under-a-shedding-policy-that-lacks-shed-reports-its-declaration -->
The send runs the policy's `admit`, and its queue the policy's `shed`, which the policy lacks.
```maxon
service Feed
	var sampler as Halve
	var seen as Count

	static function create() returns Self
		return Self{sampler: Halve.create(), seen: 0}
	end 'create'

	@policy self.sampler
	export function sample(mutates self, n Count)
		self.seen = n
	end 'sample'
end 'Feed'

type Halve implements SheddingPolicy with Feed.Message
	var dropped as Count

	static function create() returns Self
		return Self{dropped: 0}
	end 'create'

	static function admit(arrival Arrival, message Feed.Message) returns Admission
		return Admission.refuse
	end 'admit'
end 'Halve'

function main() returns ExitCode
	let f = spawn Feed.create()
	try f.sample(2) otherwise ignore
	f.handle.shutdown()
	f.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.a-send-under-a-shedding-policy-that-lacks-shed-reports-its-declaration.maxon:16:6: Partial interface implementation: type 'Halve' is missing 1 method(s):
  - shed(mutates self, pending PendingView with Feed.Message) returns void
```

<!-- test: error.a-use-of-a-type-an-extension-in-another-module-fails-to-conform-reports-the-extension -->
An extension in the module that uses the type, of a type another module declares, says the type implements an interface
whose requirement it lacks; the generic call that reaches the requirement is not lowered.
```maxon
// --- file: sub/box.maxon
export type Box
	export var n as Count

	export static function create() returns Self
		return Self{n: 3}
	end 'create'
end 'Box'

// --- file: main.maxon
interface Sized
	function size() returns Count
end 'Sized'

extension sub.Box implements Sized
end 'Box'

function shown(x T) uses T returns Count where T implements Sized
	return x.size()
end 'shown'

function main() returns ExitCode
	let b = sub.Box.create()
	print("{shown(b)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.a-use-of-a-type-an-extension-in-another-module-fails-to-conform-reports-the-extension.maxon:16:11: Partial interface implementation: type 'Box' is missing 1 method(s):
  - size() returns Count
```

<!-- test: error.a-sound-body-that-loops-is-lowered-past-a-failure-elsewhere -->
A `for` over a range walks no iteration protocol, so it calls nothing an error could have refused: the sound body that
holds it, beside a function with an error, is read as any other.
```maxon
function total(n Count) returns Count
	var s = 0 as Count
	for i in 0 upto n 'each'
		s = try s + i otherwise 0
	end 'each'
	return s
end 'total'

function broken() returns Count
	return "x"
end 'broken'

function main() returns ExitCode
	print("{total(3)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/services/error.a-sound-body-that-loops-is-lowered-past-a-failure-elsewhere.maxon:11:2: Cannot return 'String' from function declared to return 'Count'
```

<!-- test: error.a-call-that-takes-a-default-spawning-a-refused-service-reports-its-declaration -->
A call that leaves an argument to its default runs the default where it calls: the default here spawns a service whose
state lacks its `finish`, so the caller reaches the refused declaration though none of its own text names it.
```maxon
typealias Amount = int(0 to 1000)

service Holder implements Ends
	var n as Amount

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self)
		self.n = 1
	end 'bump'
end 'Holder'

function f(consumes o Holder.owner = spawn Holder.create()) returns Amount
	o.handle.shutdown()
	o.wait()
	return 1
end 'f'

function main() returns ExitCode
	let x = f()
	print("{x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/services/error.a-call-that-takes-a-default-spawning-a-refused-service-reports-its-declaration.maxon:4:9: Partial interface implementation: type 'Holder' is missing 1 method(s):
  - finish(consumes self) returns void
```

<!-- test: error.a-call-that-takes-a-default-calling-a-refused-function-reports-its-declaration -->
The default calls a function whose signature an error refused.
```maxon
typealias Amount = int(0 to 1000)

function bad(x Nope) returns Amount
	return 1
end 'bad'

function f(n Amount = bad(1)) returns Amount
	return n
end 'f'

function main() returns ExitCode
	let x = f()
	print("{x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3011: specs/services/error.a-call-that-takes-a-default-calling-a-refused-function-reports-its-declaration.maxon:4:16: Unknown type 'Nope'
```

### A bounded mailbox, and a send that fails

A mailbox has no capacity. A send throws at the send only when the service has stopped, or when its sender is a cancelled
coroutine that backpressure would slow: with the built-in `SendError`, or
with the message's own `<Svc>.<msg>.sendError`, which carries the arguments back, where the message takes a value that cannot be dropped.

<!-- test: a-stored-reply-send-needs-its-own-try -->
A reply that is stored rather than awaited takes its own `try` for the send, and the promise it yields
carries only the handler's errors: `Promise with (Integer, StoreError)`, matched exhaustively by `empty`.
```maxon
enum StoreError implements Error
	empty
end 'StoreError'

typealias ValuePromise = Promise with (Integer, StoreError)

typealias ValuePromiseArray = Array with ValuePromise

service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function add(mutates self, by Integer)
		self.n = try self.n + by otherwise panic("out of range")
	end 'add'

	export function value() returns Integer throws StoreError
		if self.n == 0 'none'
			throw StoreError.empty
		end 'none'
		return self.n
	end 'value'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var ps = ValuePromiseArray.create(0)
	ps.push(try h.value() otherwise panic("an open mailbox with room takes the send"))
	try h.add(5) otherwise panic("an open mailbox with room takes the send")
	ps.push(try h.value() otherwise panic("an open mailbox with room takes the send"))
	while ps.count() > 0 'drain'
		let p = ps.remove(0)
		let v = try await p otherwise (e) 'failed'
			match e 'why'
				empty then print("empty\n")
			end 'why'
			continue
		end 'failed'
		print("value={v}\n")
	end 'drain'
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
empty
value=5
```

<!-- test: error.a-bare-send-requires-try -->
A send can fail, so a send with no `try` is the ordinary refusal of a throwing call made without one.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + 1 otherwise panic("out of range")
		print("kept {s}\n")
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	h.keep("a{1}")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3057: <fragment>:17:4: throwing function requires try: 'keep'
```

<!-- test: error.a-reply-bearing-message-sent-as-a-statement-is-refused -->
A message that returns or throws sent as a statement drops its reply, and with it the value or the
handler's error. The send's own error is handled here, so the drop is the only fault: await the reply,
store it, or discard it with `_ =`.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function value() returns Integer
		return self.n
	end 'value'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	try h.value() otherwise ignore
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3190: specs/services/error.a-reply-bearing-message-sent-as-a-statement-is-refused.maxon:16:8: the message 'value' replies, and its reply is neither awaited nor kept: await it with 'try await', keep it with 'let p = try ...', or drop it on purpose with '_ = try ...'
```

<!-- test: a-propagated-send-error-reaches-its-catcher -->
<!-- procs: 1 -->
<!-- preempt: off -->
A bare `try` propagates the send's error through a function declared to throw `SendError`, and the caller that
catches it matches `serviceStopped`.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + 1 otherwise panic("out of range")
		print("kept {s}\n")
	end 'keep'
end 'Store'

function stash(h Store.handle, tag Integer) throws SendError
	try h.keep("s{tag}")
end 'stash'

function main() returns ExitCode
	let h = spawn Store.create()
	try stash(h, tag: 1) otherwise panic("an open mailbox takes the first send")
	h.handle.shutdown()
	try stash(h, tag: 2) otherwise (e) 'refused'
		match e 'why'
			serviceStopped or
			cancelled then print("stopped\n")
		end 'why'
	end 'refused'
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
stopped
kept s1
```

<!-- test: a-frozen-argument-of-a-refused-send-leaves-the-callers-value-intact -->
<!-- procs: 1 -->
<!-- preempt: off -->
A frozen argument is shared with the service rather than moved into the message. `h` is shut down, so every send to it is
refused with `serviceStopped`, which carries nothing back, and `offer` sends the same frozen `Wrap` on to `other`. The
original, which the `main` binding `first` still reads, is intact afterwards. Exit 0 says every reference was
released (a leak is exit 99), and `other` printing the text three times says each send carried it.
```maxon
union Wrap
	held(text String)
	empty
end 'Wrap'

service Store
	var n as Integer
	var tag as Integer

	static function create(tag Integer) returns Self
		return Self{n: 0, tag: tag}
	end 'create'

	export function keep(mutates self, w frozen with Wrap)
		match w 'm'
			held(t) then self.take(t)
			empty then self.n = try self.n + 100 otherwise panic("out of range")
		end 'm'
	end 'keep'

	function take(mutates self, t String)
		self.n = try self.n + 1 otherwise panic("out of range")
		if self.tag == 2 'loud'
			print("other kept {t}\n")
		end 'loud'
	end 'take'

	export function count() returns Integer
		return self.n
	end 'count'
end 'Store'

function describe(w frozen with Wrap)
	match w 'again'
		held(t) then print("still holds {t}\n")
		empty then print("empty\n")
	end 'again'
end 'describe'

function offer(h Store.handle, other Store.handle, w frozen with Wrap)
	try h.keep(w.clone()) otherwise (e) 'refused'
		match e 'why'
			serviceStopped or
			cancelled then try other.keep(w.clone()) otherwise panic("a running service takes the send")
		end 'why'
	end 'refused'
end 'offer'

function main() returns ExitCode
	let h = spawn Store.create(1)
	let other = spawn Store.create(2)
	h.handle.shutdown()
	let first = freeze(Wrap.held("first{1}"))
	for _ in 0 upto 3 'many'
		offer(h, other: other, w: first)
	end 'many'
	let total = try await other.count() otherwise panic("a running service answers")
	print("other took {total}\n")
	describe(first)
	other.handle.shutdown()
	other.wait()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
other kept first1
other kept first1
other kept first1
other took 3
still holds first1
```

<!-- test: a-propagated-send-error-leaves-a-frozen-argument-to-be-resent -->
<!-- procs: 1 -->
<!-- preempt: off -->
`offer` shares its frozen parameter with the service and propagates the refusal with a bare `try`, through a function
declared to throw `SendError`, which carries nothing back. `main` catches it and sends the same frozen `Wrap` to
`other`, and once both services have ended the `first` it passed in is intact. Exit 0 says every reference was released (a leak is exit 99).
```maxon
union Wrap
	held(text String)
	empty
end 'Wrap'

service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, w frozen with Wrap)
		match w 'm'
			held(t) then print("kept {t}\n")
			empty then self.n = try self.n + 100 otherwise panic("out of range")
		end 'm'
	end 'keep'
end 'Store'

function describe(w frozen with Wrap)
	match w 'again'
		held(t) then print("still holds {t}\n")
		empty then print("empty\n")
	end 'again'
end 'describe'

function offer(h Store.handle, w frozen with Wrap) throws SendError
	try h.keep(w.clone())
end 'offer'

function main() returns ExitCode
	let h = spawn Store.create()
	let other = spawn Store.create()
	let first = freeze(Wrap.held("first{1}"))
	try offer(h, w: first) otherwise panic("an open mailbox takes the first send")
	h.handle.shutdown()
	try offer(h, w: first) otherwise (e) 'refused'
		match e 'why'
			serviceStopped or
			cancelled then try other.keep(first.clone()) otherwise panic("a running service takes the send")
		end 'why'
	end 'refused'
	h.wait()
	other.handle.shutdown()
	other.wait()
	describe(first)
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
kept first1
kept first1
still holds first1
```

<!-- test: a-frozen-value-holding-what-cannot-be-cloned-is-intact-after-a-refused-send -->
<!-- procs: 1 -->
<!-- preempt: off -->
`Port` is a `Shape` that owns a listening socket, which cannot be duplicated, so no `Holder` — whose field is
held at `Shape` — can be deep-cloned, though the `Holder` this program builds holds a `Plain` and walks to the
service without trouble. The send of the frozen `Holder` that `offer` shares is refused with `serviceStopped`, which
carries nothing back, and the `Holder` that `main` still names is intact. Exit 0 says every reference was released.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Plain implements Shape
	static function create() returns Self
		return Self{}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Plain'

type Port implements Shape
	var listener as TcpListener

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener}
	end 'create'

	function area() returns Tally
		return 2
	end 'area'
end 'Port'

type Holder
	let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'

	function measure() returns Tally
		return self.shape.area()
	end 'measure'
end 'Holder'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, h frozen with Holder)
		self.seen = try self.seen + h.measure() otherwise panic("out of range")
	end 'look'
end 'Door'

function offer(h Door.handle, held frozen with Holder)
	try h.look(held.clone()) otherwise (e) 'refused'
		match e 'why'
			serviceStopped or
			cancelled then print("stopped\n")
		end 'why'
	end 'refused'
end 'offer'

function main() returns ExitCode
	print("a port is {sizeof(Port) > 0}\n")
	let h = spawn Door.create()
	h.handle.shutdown()
	let holder = freeze(Holder.create(Plain.create()))
	offer(h, held: holder)
	print("the original measures {holder.measure()}\n")
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a port is true
stopped
the original measures 1
```

<!-- test: a-caught-send-error-can-be-thrown-on -->
<!-- procs: 1 -->
<!-- preempt: off -->
The binding that caught a send's error owns it alone, so `throw e` hands it on to the caller, which matches `serviceStopped`.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + 1 otherwise panic("out of range")
		print("kept {s}\n")
	end 'keep'
end 'Store'

function relay(h Store.handle, tag Integer) throws SendError
	try h.keep("s{tag}") otherwise (e) 'refused'
		throw e
	end 'refused'
end 'relay'

function main() returns ExitCode
	let h = spawn Store.create()
	try relay(h, tag: 1) otherwise panic("an open mailbox takes the first send")
	h.handle.shutdown()
	try relay(h, tag: 2) otherwise (e) 'refused'
		match e 'why'
			serviceStopped or
			cancelled then print("stopped\n")
		end 'why'
	end 'refused'
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
stopped
kept s1
```

<!-- test: a-throws-clause-over-a-send-whose-error-is-handled-is-allowed -->
A send's error caught with `otherwise` leaves nothing for the declared clause to carry, and the clause is allowed all the same: a `throws` that nothing in the body throws is no error, so `poke` is called and returns.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'ping'
end 'Store'

function poke(h Store.handle) throws SendError
	try h.ping() otherwise return
end 'poke'

function main() returns ExitCode
	let h = spawn Store.create()
	try poke(h) otherwise panic("poke handles its send error")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: a-send-error-may-be-thrown-from-a-value-the-function-was-handed -->
A send-error a function is handed may be thrown by it: the catcher and the function each hold the error, and the program runs through to its end.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + (s.byteLength() as Integer) otherwise panic("out of range")
	end 'keep'
end 'Store'

function again(e SendError) throws SendError
	throw e
end 'again'

function main() returns ExitCode
	let h = spawn Store.create()
	try h.keep("a") otherwise panic("an open mailbox takes the first send")
	h.handle.shutdown()
	try h.keep("b") otherwise (e) 'refused'
		try again(e) otherwise ignore
	end 'refused'
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: a-sender-slowed-behind-a-backlog-is-queued-behind-it-in-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐ **A SLOWED SENDER IS ADMITTED BEHIND WHAT WAS QUEUED.** `Tape.hold` keeps the service in its handler, waiting for a
connection, while `main` sends 200 messages that each carry a heap `String` naming its place. Past a turn's worth queued
the runtime slows `main`: it parks at its send, and what lets it go is `release`, a coroutine that runs only then and dials
the service, so `released` comes before `sent`. The handler checks each message against the index FIFO order says it
must carry, so a sender admitted ahead of an older message, or a message lost on the way in, shows as `misplaced` or as a
heap error (exit 101). An awaited `report` queued behind the last of them reads all 200.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

service Tape implements Ends
	var listener as TcpListener
	var seen as Count
	var misplaced as Count

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener, seen: 0, misplaced: 0}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
	end 'hold'

	export function note(mutates self, s String)
		if s != "m{self.seen}" 'outOfPlace'
			self.misplaced = try self.misplaced + 1 otherwise panic("out of range")
		end 'outOfPlace'

		self.seen = try self.seen + 1 otherwise panic("out of range")
	end 'note'

	export function report() returns String
		return "seen={self.seen} misplaced={self.misplaced}"
	end 'report'

	function finish(consumes self)
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Tape'

function release(port NetworkPort) returns Count
	print("released\n")
	var peer = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try peer.close() otherwise ignore
	return 0
end 'release'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let tape = spawn Tape.create(listener)
	try tape.hold() otherwise panic("an open service takes the send")
	let releasing = async release(port)

	for i in 0 upto flood 'fill'
		try tape.note("m{i}") otherwise panic("an open service takes the send")
	end 'fill'

	print("sent\n")
	_ = await releasing
	let summary = try await tape.report() otherwise panic("the tape runs")
	print("{summary}\n")
	tape.handle.shutdown()
	tape.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
released
sent
seen=200 misplaced=0
```

<!-- test: shutdown-before-the-service-runs-fails-a-waiting-sender-and-still-runs-the-queued-message -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐ **A WAITING SENDER BEHIND THE QUEUED MESSAGES OF A SERVICE THAT HAS NEVER RUN, AND A `shutdown()` BEFORE IT DOES.** The
waiting green thread cannot shut the service down itself, so a second service, `Closer`, does, and it is spawned after
`Store` so that it runs before it. `main` sends to `Store` while it has never run, so the messages queue, and once a
turn's worth is queued the runtime parks the send of `main`. Its wait is what lets `Closer` run: `Closer` shuts `Store`
down while the queue is full and `main` still waits. The shutdown lets `main` go, so its next send fails
`serviceStopped` before `Store`, which first runs after the shutdown, has started a message, and `Store` still runs every
message that was queued: a `Counter` that each one adds to says every send that succeeded was run.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

service Counter
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function add(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'add'

	export function total() returns Count
		return self.n
	end 'total'
end 'Counter'

service Store
	var counter as Counter.handle

	static function create(consumes counter Counter.handle) returns Self
		return Self{counter: counter}
	end 'create'

	export function keep(mutates self, s String)
		try self.counter.add() otherwise panic("the counter runs")
		if s == "m0" then print("kept m0\n")
	end 'keep'
end 'Store'

service Closer
	static function create() returns Self
		return Self{}
	end 'create'

	export function close(target Store.handle)
		print("closing\n")
		target.shutdown()
	end 'close'
end 'Closer'

function main() returns ExitCode
	let counter = spawn Counter.create()
	let h = spawn Store.create(counter.handle)
	let closer = spawn Closer.create()
	var sent = 0 as Count
	try h.keep("m0") otherwise panic("a service that has never run takes the first send")
	sent = 1
	try closer.close(h.handle) otherwise panic("an open service takes the send")
	var refused = false

	for i in 1 upto flood 'fill'
		try h.keep("m{i}") otherwise (e) 'stopped'
			match e 'why'
				serviceStopped or
				cancelled then print("stopped\n")
			end 'why'
			refused = true
			break
		end 'stopped'
		sent = try sent + 1 otherwise panic("out of range")
	end 'fill'

	if not refused then print("all sent\n")
	h.wait()
	let ran = try await counter.total() otherwise panic("the counter runs")
	print("every message that was sent ran: {ran == sent}\n")
	closer.handle.shutdown()
	closer.wait()
	counter.handle.shutdown()
	counter.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
closing
stopped
kept m0
every message that was sent ran: true
```

<!-- test: a-message-with-a-defaulted-first-parameter-may-name-it -->
```maxon
service Meter
	var n as Integer

	static function create(start Integer = 0) returns Self
		return Self{n: start}
	end 'create'

	export function bump(mutates self, by Integer = 1)
		self.n = try self.n + by otherwise panic("out of range")
	end 'bump'

	export function total() returns Integer
		return self.n
	end 'total'
end 'Meter'

function main() returns ExitCode
	let h = spawn Meter.create(start: 5)
	try h.bump() otherwise panic("an open mailbox with room takes the send")
	try h.bump(by: 2) otherwise panic("an open mailbox with room takes the send")
	try h.bump(by: 3) otherwise panic("an open mailbox with room takes the send")
	let total = try await h.total() otherwise panic("the service is running")
	print("total={total}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
total=11
```

<!-- test: a-message-with-a-defaulted-first-parameter-takes-it-positionally -->
```maxon
service Meter
	var n as Integer

	static function create(start Integer = 0) returns Self
		return Self{n: start}
	end 'create'

	export function bump(mutates self, by Integer = 1)
		self.n = try self.n + by otherwise panic("out of range")
	end 'bump'

	export function total() returns Integer
		return self.n
	end 'total'
end 'Meter'

function main() returns ExitCode
	let h = spawn Meter.create(5)
	try h.bump(2) otherwise panic("an open mailbox with room takes the send")
	try h.bump(3) otherwise panic("an open mailbox with room takes the send")
	let total = try await h.total() otherwise panic("the service is running")
	print("total={total}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
total=10
```

<!-- test: shutdown-wakes-a-sender-waiting-for-room -->
<!-- procs: 1 -->
<!-- preempt: off -->
`shutdown()` lets go a sender that waits behind a service that is behind, and its next send fails `serviceStopped`. The
waiting green thread cannot shut the service down itself, so a second service, `Closer`, does. The yield lets `Store`
take `hold` and wait there for a connection, so no message can start. `main` then sends until the runtime parks it at a
turn's worth of queued messages; its wait is what lets `Closer` run. The connection that lets `hold` return is dialled
only after the refusal, so nothing but the shutdown can have let the sender go, however slow the host is. `m0` still runs
after the shutdown, once `hold` returns.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

service Store implements Ends
	var listener as TcpListener

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
		print("held\n")
	end 'hold'

	export function keep(s String)
		if s == "m0" then print("kept m0\n")
	end 'keep'

	function finish(consumes self)
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Store'

service Closer
	static function create() returns Self
		return Self{}
	end 'create'

	export function close(target Store.handle)
		print("closing\n")
		target.shutdown()
	end 'close'
end 'Closer'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let h = spawn Store.create(listener)
	let closer = spawn Closer.create()
	try h.hold() otherwise panic("an open service takes the send")
	Scheduler.yield()
	try closer.close(h.handle) otherwise panic("an open service takes the send")
	var refused = false

	for i in 0 upto flood 'fill'
		try h.keep("m{i}") otherwise (e) 'stopped'
			match e 'why'
				serviceStopped or
				cancelled then print("stopped\n")
			end 'why'
			refused = true
			break
		end 'stopped'
	end 'fill'

	if not refused then print("all sent\n")
	var release = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try release.close() otherwise ignore
	h.wait()
	closer.handle.shutdown()
	closer.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
closing
stopped
held
kept m0
```

<!-- test: a-coroutine-dropped-while-waiting-for-room-gives-up-its-send -->
<!-- procs: 1 -->
<!-- preempt: off -->
A coroutine parked at a send to a service that is behind has its promise dropped, and the drop ends the wait instead of
leaving it to wait for the service: the send fails with `SendError.cancelled`. `Store` is held in `hold`, waiting for a
connection, so no message starts, and `pour` sends 200 messages until the runtime parks it at a turn's worth queued.
`main` yields once for that, cancels the coroutine, and the end of the block waits for it to end. The connection that lets
`hold` return is dialled only after the coroutine has ended, so nothing but the cancel can have let it go, however slow the
host is: `send cancelled` comes before `dropped`, and `held` after. What the coroutine queued before its refused send,
which depends on the turn, `Store` runs in the order sent.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

service Store implements Ends
	var listener as TcpListener
	var kept as Count

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener, kept: 0}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
		print("held\n")
	end 'hold'

	export function keep(mutates self, s String)
		if s != "m{self.kept}" then panic("a message out of order")
		self.kept = try self.kept + 1 otherwise panic("out of range")
	end 'keep'

	function finish(consumes self)
		print("kept in the order sent\n")
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Store'

function pour(h Store.handle) returns Count
	for i in 0 upto flood 'fill'
		try h.keep("m{i}") otherwise (e) 'refused'
			match e 'why'
				cancelled then print("send cancelled\n")
				serviceStopped then print("send stopped\n")
			end 'why'
			return i
		end 'refused'
	end 'fill'

	print("poured all\n")
	return flood
end 'pour'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let h = spawn Store.create(listener)
	try h.hold() otherwise panic("an open service takes the send")

	if true 'scope'
		let pouring = async pour(h.handle)
		Scheduler.yield()
		print("pouring: {not pouring.isComplete()}\n")
		pouring.cancel()
	end 'scope'

	print("dropped\n")
	var release = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try release.close() otherwise ignore
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
pouring: true
send cancelled
dropped
held
kept in the order sent
```

<!-- test: a-renounced-coroutine-does-not-wait-for-room -->
<!-- procs: 1 -->
<!-- preempt: off -->
A coroutine whose promise was dropped while it slept may not begin a wait for a service that is behind, and a send past
a turn's worth of queued messages is one: that send fails with `SendError.cancelled` instead, and the ones before it,
which nothing slowed, are queued. The coroutine sleeps without end (`ForeverMs`), so only the drop ends the sleep; it
resumes and sends up to 200 messages to `Store`, which is held in `hold`, waiting for a connection, so no message starts.
`send cancelled` comes before `dropped`: the connection that lets `hold` return is dialled only after the coroutine has
ended. A coroutine that waited instead would never end, and `main` would wait for ever and the runner report the case
TIMED OUT; one whose sends were never refused would print `poured all`.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

service Store implements Ends
	var listener as TcpListener
	var kept as Count

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener, kept: 0}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
		print("held\n")
	end 'hold'

	export function keep(mutates self, s String)
		if s != "m{self.kept}" then panic("a message out of order")
		self.kept = try self.kept + 1 otherwise panic("out of range")
	end 'keep'

	function finish(consumes self)
		print("kept in the order sent\n")
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Store'

function napThenPour(h Store.handle) returns Count
	sleep(ForeverMs)
	print("woke\n")

	for i in 0 upto flood 'fill'
		try h.keep("m{i}") otherwise (e) 'refused'
			match e 'why'
				cancelled then print("send cancelled\n")
				serviceStopped then print("send stopped\n")
			end 'why'
			return i
		end 'refused'
	end 'fill'

	print("poured all\n")
	return flood
end 'napThenPour'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let h = spawn Store.create(listener)
	try h.hold() otherwise panic("an open service takes the send")
	Scheduler.yield()

	if true 'scope'
		let napping = async napThenPour(h.handle)
		Scheduler.yield()
		print("napping: {not napping.isComplete()}\n")
		napping.cancel()
	end 'scope'

	print("dropped\n")
	var release = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try release.close() otherwise ignore
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
napping: true
woke
send cancelled
dropped
held
kept in the order sent
```

<!-- test: shutdown-lets-go-a-service-muted-on-it -->
<!-- procs: 1 -->
<!-- preempt: off -->
`shutdown()` lets go a service that the runtime muted for sending to it while it was behind, as it lets go a waiting task.
`Store` is held in `hold`, waiting for a connection, so no message starts. `Relay`'s `pour` sends it 200 messages, past a
turn's worth queued, so `Relay` is muted as `pour` ends and runs no next message. `main` sends `Closer` its `close`, then
`Relay` a `ping`, a send to a muted service that waits until `Relay` is let go, and its wait is what lets `Closer` shut `Store`
down. The connection that lets `hold` return is dialled only after the reply, so nothing but the shutdown can have let
`Relay` go, however slow the host is.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

service Store implements Ends
	var listener as TcpListener

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
		print("held\n")
	end 'hold'

	export function keep(s String)
		if s == "m0" then print("kept m0\n")
	end 'keep'

	function finish(consumes self)
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Store'

service Relay
	static function create() returns Self
		return Self{}
	end 'create'

	export function pour(target Store.handle)
		for i in 0 upto flood 'fill'
			try target.keep("m{i}") otherwise return
		end 'fill'
	end 'pour'

	export function ping() returns bool
		print("relayed\n")
		return true
	end 'ping'
end 'Relay'

service Closer
	static function create() returns Self
		return Self{}
	end 'create'

	export function close(target Store.handle)
		print("closing\n")
		target.shutdown()
	end 'close'
end 'Closer'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let h = spawn Store.create(listener)
	let relay = spawn Relay.create()
	let closer = spawn Closer.create()
	try h.hold() otherwise panic("an open service takes the send")
	Scheduler.yield()
	try relay.pour(h.handle) otherwise panic("an open service takes the send")
	Scheduler.yield()
	try closer.close(h.handle) otherwise panic("an open service takes the send")
	let pinged = try relay.ping() otherwise panic("an open service takes the send")
	let relayed = await pinged
	print("ping answered: {relayed}\n")
	var release = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try release.close() otherwise ignore
	h.wait()
	relay.handle.shutdown()
	relay.wait()
	closer.handle.shutdown()
	closer.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
closing
relayed
ping answered: true
held
kept m0
```

<!-- test: a-cancel-of-the-middle-waiter-keeps-the-others-in-order -->
<!-- procs: 1 -->
<!-- preempt: off -->
A cancel takes one coroutine out of the middle of the senders waiting for room and leaves the others waiting, in their
order. `Store` is held in `hold`, waiting for a connection, so no message starts. Three coroutines each send it 200
messages, and once a turn's worth is queued the runtime parks each in turn, first, middle and last. `main` cancels the
middle one, whose send fails with `SendError.cancelled` and gives its place back, while the first and the last still
wait. The middle one tells `Counter` how many it sent before, a send that nothing slows, which is queued though its
coroutine was cancelled. The connection that lets `hold` return is dialled only after the cancel, and then the first and
the last go on, each in its turn, and `Counter`, which every message adds to, says that every message sent ran, and no
more: the refused one never runs.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

service Counter
	var n as Count
	var refusals as Count
	var refusedAt as Count

	static function create() returns Self
		return Self{n: 0, refusals: 0, refusedAt: 0}
	end 'create'

	export function add(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'add'

	export function refused(mutates self, at Count)
		self.refusals = try self.refusals + 1 otherwise panic("out of range")
		self.refusedAt = at
	end 'refused'

	export function total() returns Count
		return self.n
	end 'total'

	export function refusalCount() returns Count
		return self.refusals
	end 'refusalCount'

	export function sent() returns Count
		return self.refusedAt
	end 'sent'
end 'Counter'

service Store implements Ends
	var listener as TcpListener
	var counter as Counter.handle

	static function create(consumes listener TcpListener, consumes counter Counter.handle) returns Self
		return Self{listener: listener, counter: counter}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
		print("held\n")
	end 'hold'

	export function keep(mutates self, i Count)
		try self.counter.add() otherwise panic("the counter runs")
	end 'keep'

	function finish(consumes self)
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Store'

function pour(h Store.handle, counter Counter.handle) returns Count
	for i in 0 upto flood 'fill'
		try h.keep(i) otherwise (e) 'refused'
			match e 'why'
				cancelled then try counter.refused(i) otherwise panic("the counter runs")
				serviceStopped then panic("the store runs")
			end 'why'
			return i
		end 'refused'
	end 'fill'

	return flood
end 'pour'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let counter = spawn Counter.create()
	let h = spawn Store.create(listener, counter: counter.handle)
	try h.hold() otherwise panic("an open service takes the send")
	Scheduler.yield()
	let first = async pour(h.handle, counter: counter.handle)
	let middle = async pour(h.handle, counter: counter.handle)
	let last = async pour(h.handle, counter: counter.handle)
	Scheduler.yield()
	print("waiting: {not first.isComplete()} {not middle.isComplete()} {not last.isComplete()}\n")
	middle.cancel()
	print("after the cancel, still waiting: {not first.isComplete()} {not last.isComplete()}\n")
	var release = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try release.close() otherwise ignore
	let a = await first
	let c = await last
	print("first poured {a}, last poured {c}\n")
	h.handle.shutdown()
	h.wait()
	let ran = try await counter.total() otherwise panic("the counter runs")
	let refusals = try await counter.refusalCount() otherwise panic("the counter runs")
	let middleSent = try await counter.sent() otherwise panic("the counter runs")
	print("one send failed, with cancelled: {refusals == 1}\n")
	print("every message sent ran, and no more: {ran == 2 * flood + middleSent}\n")
	counter.handle.shutdown()
	counter.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
waiting: true true true
after the cancel, still waiting: true true
held
first poured 200, last poured 200
one send failed, with cancelled: true
every message sent ran, and no more: true
```

<!-- test: a-cancelled-coroutine-s-parked-send-hands-its-value-back -->
<!-- procs: 1 -->
<!-- preempt: off -->
A coroutine parked at a send of a value that cannot be dropped has its promise dropped: the send fails with the message's
own `Store.take.sendError`, whose `cancelled(back)` hands the value back for the coroutine to end, and the place the send
took is given back. `Store` is held in `hold`, waiting for a connection, so no message starts, and `pour` sends until the
runtime parks it at a turn's worth queued. Once `hold` returns, `Store` runs what was queued, and `main`'s next send is
admitted and runs; a place that no message holds would keep `Store` from ending, and `h.wait()` from returning.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

type Resp
	var code as Count

	static function create(code Count) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
	end 'fin'
end 'Resp'

service Store implements Ends
	var listener as TcpListener

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
		print("held\n")
	end 'hold'

	export function take(consumes r Resp)
		r.fin()
	end 'take'

	export function next()
		print("the next send was admitted\n")
	end 'next'

	function finish(consumes self)
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Store'

function handBack(consumes r Resp, why String)
	print("send {why}, its value handed back\n")
	r.fin()
end 'handBack'

function pour(h Store.handle) returns Count
	for i in 0 upto flood 'fill'
		try h.take(Resp.create(i)) otherwise (e) 'refused'
			match consumes e 'why'
				serviceStopped(back) then handBack(back, why: "stopped")
				cancelled(back) then handBack(back, why: "cancelled")
			end 'why'
			return i
		end 'refused'
	end 'fill'

	return flood
end 'pour'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let h = spawn Store.create(listener)
	try h.hold() otherwise panic("an open service takes the send")

	if true 'scope'
		let pouring = async pour(h.handle)
		Scheduler.yield()
		print("pouring: {not pouring.isComplete()}\n")
		pouring.cancel()
	end 'scope'

	print("dropped\n")
	var release = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try release.close() otherwise ignore
	try h.next() otherwise panic("an open service takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
pouring: true
send cancelled, its value handed back
dropped
held
the next send was admitted
```

<!-- test: a-cancelled-coroutine-s-send-that-nothing-slows-is-queued -->
A coroutine whose promise was dropped runs on to the end of its own code, and a send it makes there that nothing slows is
queued and runs: only a send that backpressure would slow fails with `SendError.cancelled`. The coroutine sleeps without
end (`ForeverMs`), so only the drop ends the sleep, and `Store` has nothing queued when it sends.
```maxon
typealias Count = int(0 to 1000)

service Store
	static function create() returns Self
		return Self{}
	end 'create'

	export function keep(s String)
		print("kept {s}\n")
	end 'keep'
end 'Store'

function napThenSend(h Store.handle) returns Count
	sleep(ForeverMs)
	try h.keep("a message sent after the cancel") otherwise (e) 'refused'
		match e 'why'
			cancelled then print("refused: cancelled\n")
			serviceStopped then print("refused: stopped\n")
		end 'why'
	end 'refused'
	return 1
end 'napThenSend'

function main() returns ExitCode
	let h = spawn Store.create()

	if true 'scope'
		let napping = async napThenSend(h.handle)
		Scheduler.yield()
		napping.cancel()
	end 'scope'

	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
kept a message sent after the cancel
```

<!-- test: a-cancelled-coroutine-s-parked-policy-send-fails-with-send-busy-error-cancelled -->
<!-- procs: 1 -->
<!-- preempt: off -->
A send of a message with a reply under a policy whose `admit` answers `queue` is slowed as any send is, so a coroutine
parks at it, and a cancel fails it with `SendBusyError.cancelled`, not `busy`. `Store` is held in `hold`, waiting for a
connection, so no message starts, and `pour` sends until the runtime parks it at a turn's worth queued. The place the
refused send took is given back: `h.wait()` returns only once every place was.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

type AlwaysQueue implements OverloadPolicy with Store.Message
	static function admit(arrival Arrival, message Store.Message) returns Admission
		return Admission.queue
	end 'admit'
end 'AlwaysQueue'

service Store implements Ends
	var listener as TcpListener
	var asks as Count

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener, asks: 0}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
		print("held\n")
	end 'hold'

	@policy AlwaysQueue
	export function ask(mutates self, n Count) returns Count
		self.asks = try self.asks + 1 otherwise panic("out of range")
		return n
	end 'ask'

	function finish(consumes self)
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Store'

function pour(h Store.handle) returns Count
	for i in 0 upto flood 'fill'
		_ = try h.ask(i) otherwise (e) 'refused'
			match e 'why'
				serviceStopped then print("send failed: stopped\n")
				cancelled then print("send failed: cancelled\n")
				busy then print("send failed: busy\n")
			end 'why'
			return i
		end 'refused'
	end 'fill'

	return flood
end 'pour'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let h = spawn Store.create(listener)
	try h.hold() otherwise panic("an open service takes the send")
	Scheduler.yield()
	let pouring = async pour(h.handle)
	Scheduler.yield()
	print("pouring: {not pouring.isComplete()}\n")
	pouring.cancel()
	print("dropped\n")
	var release = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try release.close() otherwise ignore
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
pouring: true
send failed: cancelled
dropped
held
```

<!-- test: a-cancel-of-a-parked-awaited-send-binds-cancelled-of-the-merged-error -->
<!-- procs: 1 -->
<!-- preempt: off -->
A coroutine parked at a send that one `try await` covers binds the send's error merged with the reply's, and a cancel
there binds `cancelled`, after the reply's own cases and `serviceStopped`. `Store` is held in `hold`, waiting for a
connection, so no message starts: `fill` sends until the runtime parks it at a turn's worth queued, and `ask`'s send,
under a policy that answers `queue`, parks behind it. The cancelled send never runs, so `asked` is never printed.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

enum AskError implements Error
	nothing
	tooMany
end 'AskError'

type AlwaysQueue implements OverloadPolicy with Store.Message
	static function admit(arrival Arrival, message Store.Message) returns Admission
		return Admission.queue
	end 'admit'
end 'AlwaysQueue'

service Store implements Ends
	var listener as TcpListener
	var kept as Count

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener, kept: 0}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
		print("held\n")
	end 'hold'

	export function keep(mutates self)
		self.kept = try self.kept + 1 otherwise panic("out of range")
	end 'keep'

	@policy AlwaysQueue
	export function ask(n Count) returns Count throws AskError
		print("asked {n}\n")
		if n == 0 then throw AskError.nothing
		if n > flood then throw AskError.tooMany
		return n
	end 'ask'

	function finish(consumes self)
		print("kept {self.kept}\n")
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Store'

function fill(h Store.handle) returns Count
	for i in 0 upto flood 'sends'
		try h.keep() otherwise return i
	end 'sends'

	return flood
end 'fill'

function ask(h Store.handle) returns Count
	return try await h.ask(7) otherwise (e) 'failed'
		match e 'why'
			nothing then print("ask failed: nothing\n")
			tooMany then print("ask failed: tooMany\n")
			serviceStopped then print("ask failed: stopped\n")
			cancelled then print("ask failed: cancelled\n")
			busy then print("ask failed: busy\n")
		end 'why'
		return 0
	end 'failed'
end 'ask'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let h = spawn Store.create(listener)
	try h.hold() otherwise panic("an open service takes the send")
	Scheduler.yield()
	let filling = async fill(h.handle)
	Scheduler.yield()
	let asking = async ask(h.handle)
	Scheduler.yield()
	print("waiting: {not filling.isComplete()} {not asking.isComplete()}\n")
	asking.cancel()
	print("dropped\n")
	var release = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try release.close() otherwise ignore
	let filled = await filling
	print("filled {filled}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
waiting: true true
ask failed: cancelled
dropped
held
filled 200
kept 200
```

<!-- test: a-cancel-fails-a-parked-send-through-an-interface-handle -->
<!-- procs: 1 -->
<!-- preempt: off -->
A send through an interface handle that is parked for room fails as one through the type's own handle does when its
coroutine is cancelled: a plain send with `SendError.cancelled`, an awaited one with `cancelled` of the merged error,
and one of a value that cannot be dropped with the requirement's `sendError`, whose `cancelled(back)` hands the value
back. `Store` is held in `hold`, waiting for a connection, so no message starts: `fill` sends until the runtime parks it
at a turn's worth queued, and the sends of `ask` and `give` park behind it. No refused send runs.
```maxon
typealias Count = int(0 to 1000000)

let flood = 200 as Count

enum AskError implements Error
	nothing
	tooMany
end 'AskError'

type Resp
	var code as Count

	static function create(code Count) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
	end 'fin'
end 'Resp'

interface Keeper
	function keep()
	function ask(n Count) returns Count throws AskError
	function take(consumes r Resp)
end 'Keeper'

service Store implements Keeper, Ends
	var listener as TcpListener

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener}
	end 'create'

	export function hold(mutates self)
		var peer = try self.listener.accept() otherwise return
		try peer.close() otherwise ignore
		print("held\n")
	end 'hold'

	export function keep()
		if underLoad() then return
	end 'keep'

	export function ask(n Count) returns Count throws AskError
		print("asked {n}\n")
		if n == 0 then throw AskError.nothing
		if n > flood then throw AskError.tooMany
		return n
	end 'ask'

	export function take(consumes r Resp)
		print("took {r.code}\n")
		r.fin()
	end 'take'

	function finish(consumes self)
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Store'

function fill(k Keeper.handle) returns Count
	for i in 0 upto flood 'sends'
		try k.keep() otherwise (e) 'refused'
			match e 'why'
				serviceStopped then print("keep failed: stopped\n")
				cancelled then print("keep failed: cancelled\n")
			end 'why'
			return i
		end 'refused'
	end 'sends'

	return flood
end 'fill'

function ask(k Keeper.handle) returns Count
	return try await k.ask(7) otherwise (e) 'failed'
		match e 'why'
			nothing then print("ask failed: nothing\n")
			tooMany then print("ask failed: tooMany\n")
			serviceStopped then print("ask failed: stopped\n")
			cancelled then print("ask failed: cancelled\n")
		end 'why'
		return 0
	end 'failed'
end 'ask'

function handBack(consumes r Resp, why String)
	print("take failed: {why}, {r.code} handed back\n")
	r.fin()
end 'handBack'

function give(k Keeper.handle) returns Count
	try k.take(Resp.create(9)) otherwise (e) 'refused'
		match consumes e 'why'
			serviceStopped(back) then handBack(back, why: "stopped")
			cancelled(back) then handBack(back, why: "cancelled")
		end 'why'
		return 0
	end 'refused'
	return 1
end 'give'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	let port = listener.port()
	let h = spawn Store.create(listener)
	try h.hold() otherwise panic("an open service takes the send")
	Scheduler.yield()
	let k = h.handle as Keeper.handle
	let filling = async fill(k)
	Scheduler.yield()
	let asking = async ask(k)
	let giving = async give(k)
	Scheduler.yield()
	print("waiting: {not filling.isComplete()} {not asking.isComplete()} {not giving.isComplete()}\n")
	asking.cancel()
	giving.cancel()
	filling.cancel()
	print("dropped\n")
	var release = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("dial")
	try release.close() otherwise ignore
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
waiting: true true true
ask failed: cancelled
take failed: cancelled, 9 handed back
keep failed: cancelled
dropped
held
```

<!-- test: a-match-over-send-error-names-every-case -->
`SendError` has two cases, `serviceStopped` and `cancelled`, and a match over it that names both is exhaustive. A send to
a service that has stopped fails with the first.
```maxon
service Store
	static function create() returns Self
		return Self{}
	end 'create'

	export function ping()
	end 'ping'
end 'Store'

function describe(e SendError) returns String
	return match e 'why'
		serviceStopped gives "the service has stopped"
		cancelled gives "the sender was cancelled"
	end 'why'
end 'describe'

function main() returns ExitCode
	let h = spawn Store.create()
	let handle = h.handle
	h.handle.shutdown()
	h.wait()
	try handle.ping() otherwise (e) 'refused'
		print("{describe(e)}\n")
	end 'refused'
	print("{describe(SendError.cancelled)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the service has stopped
the sender was cancelled
```

<!-- test: a-message-may-send-twice-to-its-own-service -->
A message may send to the service it runs in: `stall` sends two `fill`s to its own mailbox, which has no limit to fill and
no send that waits, and returns once both are queued. The service runs both after `stall`, in order.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function stall(me Store.handle) returns Integer
		try me.fill() otherwise panic("an open mailbox takes the first fill")
		try me.fill() otherwise panic("an open mailbox takes the second fill")
		return 2
	end 'stall'

	export function fill(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
		print("fill {self.n}\n")
	end 'fill'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	_ = try await h.stall(h.handle) otherwise panic("an open mailbox takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
fill 1
fill 2
```

<!-- test: a-message-may-send-to-another-service -->
A message may send to another service: `push` sends one `fill` to a `Store` and returns once it is queued, with no wait for room
that could hold its own service. The `Store` runs the `fill` and the program prints the count.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function fill(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'fill'

	export function count() returns Integer
		return self.n
	end 'count'
end 'Store'

service Pusher
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function push(target Store.handle) returns Integer
		try target.fill() otherwise panic("an open mailbox takes the fill")
		return 1
	end 'push'
end 'Pusher'

function main() returns ExitCode
	let store = spawn Store.create()
	let pusher = spawn Pusher.create()
	_ = try await pusher.push(store.handle) otherwise panic("an open mailbox with room takes the send")
	let count = try await store.count() otherwise panic("a running service answers")
	print("count {count}\n")
	store.handle.shutdown()
	store.wait()
	pusher.handle.shutdown()
	pusher.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
count 1
```

<!-- test: error.a-message-that-awaits-a-promise-a-helper-started-is-judged-by-its-coroutine -->
A promise a message did not start itself is judged by the call graph, which finds the coroutine the promise runs. Here
the helper `begin` starts a coroutine that awaits another service's reply, so awaiting its promise is a wait on another
party, and the message that holds its own service while it waits is refused.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

service Peer
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping() returns Integer
		return 1
	end 'ping'
end 'Peer'

function waitsOnPeer(p Peer.handle) returns Integer
	return try await p.ping() otherwise 0
end 'waitsOnPeer'

function begin(p Peer.handle) returns IntPromise
	return async waitsOnPeer(p.clone())
end 'begin'

service Sink
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function settle(p Peer.handle) returns Integer
		let pending = begin(p)
		return await pending
	end 'settle'
end 'Sink'

function main() returns ExitCode
	let sink = spawn Sink.create()
	let peer = spawn Peer.create()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:33:2: the message 'settle' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'waitsOnPeer', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: error.a-message-that-starts-a-waiting-coroutine-is-refused -->
Starting a coroutine whose body waits is a wait: the message holds its own service while it awaits the coroutine,
and the coroutine waits on another service's reply. The chain names the coroutine's function and the `await`
inside it.
```maxon
typealias Integer = int(i64.min to i64.max)

service Peer
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping() returns Integer
		return 1
	end 'ping'
end 'Peer'

function waitsOnPeer(p Peer.handle) returns Integer
	return try await p.ping() otherwise 0
end 'waitsOnPeer'

service Probe
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function relay(p Peer.handle) returns Integer
		let pending = async waitsOnPeer(p.clone())
		return await pending
	end 'relay'
end 'Probe'

function main() returns ExitCode
	let probe = spawn Probe.create()
	let peer = spawn Peer.create()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/services/error.a-message-that-starts-a-waiting-coroutine-is-refused.maxon:27:2: the message 'relay' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'waitsOnPeer', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-request-and-its-reply-are-two-messages -->
A service that needs another service's answer sends the request with its own handle and receives the answer as a
message. `Asker.start` posts `Oracle.ask` with a clone of its own handle and returns at once; `Oracle.ask` posts
`Asker.answer` back and returns; neither waits. `main` awaits `Asker.result`, which answers (`reply.later()`) once the
answer has landed.
```maxon
typealias IntegerReply = Reply with Integer

typealias IntegerReplyArray = Array with IntegerReply

service Oracle
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ask(back Asker.handle, question Integer)
		try back.answer(try question * 2 otherwise panic("out of range")) otherwise panic("an open mailbox with room takes the send")
	end 'ask'
end 'Oracle'

service Asker
	var got as Integer
	var waiting as IntegerReplyArray

	static function create() returns Self
		return Self{got: 0, waiting: IntegerReplyArray.create(0)}
	end 'create'

	export function start(oracle Oracle.handle, me Asker.handle)
		try oracle.ask(me.clone(), question: 21) otherwise panic("an open mailbox with room takes the send")
	end 'start'

	export function answer(mutates self, value Integer)
		self.got = value
		self.settle()
	end 'answer'

	export function result(mutates self) returns Integer throws ReplyStopped
		let pending = reply.later()
		self.waiting.push(pending)
		self.settle()
		return
	end 'result'

	function settle(mutates self)
		if self.got == 0 then return
		let pending = try self.waiting.pop() otherwise return
		pending.answer(self.got)
	end 'settle'
end 'Asker'

function main() returns ExitCode
	let oracle = spawn Oracle.create()
	let asker = spawn Asker.create()
	try asker.start(oracle, me: asker.handle) otherwise panic("an open mailbox with room takes the send")
	let answer = try await asker.result() otherwise panic("the asker answers once the oracle's answer has reached it")
	print("answer={answer}\n")
	asker.handle.shutdown()
	asker.wait()
	oracle.handle.shutdown()
	oracle.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
answer=42
```
```exitcode
0
```

<!-- test: a-message-may-declare-a-parameter-named-send-timeout -->
A message parameter named `sendTimeout` is an ordinary parameter: no send has a timeout to tell it from, so the call names it as it names any other and the handler reads it.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String, sendTimeout Milliseconds)
		self.n = try self.n + 1 otherwise panic("out of range")
		print("kept {s} {sendTimeout}\n")
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	try h.keep("a{1}", sendTimeout: 7) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
kept a1 7
```

<!-- test: dropping-the-last-handle-shuts-the-service-down -->
<!-- procs: 1 -->
<!-- preempt: off -->
⚠ **THE TWO PINS ARE THIS CASE'S OWN STATED PREMISE, WRITTEN DOWN WHERE THE RUNNER CAN READ THEM.** The
paragraph below says *"nothing runs on a service's green thread until the main thread stops running"*, and
that takes BOTH: one processor, because there is no `MAXON_MAX_PROCS=1` default — the count is the machine's,
and with a second M the two services run concurrently and either order is correct — and a monitor that leaves `main` its processor,
because the monitor asks any strand that has held one for 10 ms of WALL time to yield, a preempted `main`
goes to the global tail and its machine takes `runnext`, so a `main` held off a core between its two spawns
prints `beep 2` before `beep 1`. The ORDER follows from the
premise and not from the feature, so the expectation stands and both CONDITIONS are pinned — the same pair
four `sched-runqueue` order cases carry.

An ordinary program needs no shutdown boilerplate: the handle is an owned box, and its scope-exit drop is
what closes the mailbox. `inner` is dropped at the end of the labelled block and `outer` at `main`'s return,
and BOTH services' queued work runs — which is the property under test.

⚠⚠ **THE ORDER OF THE TWO LINES IS THE EXIT DRAIN'S AND NOT CAUSALITY, AND THIS CASE SAYS SO RATHER THAN
IMPLYING OTHERWISE.** At one processor with preemption off, nothing runs on a service's green thread until
the main thread stops running — an early handle drop closes the mailbox, but `main` never parks and nothing
takes its processor, so its machine takes nothing else off the ring — and both handlers run at the exit
drain, in the order the drain's scheduler loop takes them: the processor's `runnext` slot first, so the
service spawned LAST, then the ring in spawn order.
`two-instances-are-independent` is the case whose order IS forced, by a handle transfer.

⚠⚠ **THE `stdout` BLOCK PINS THAT ORDER EXACTLY, SO THIS CASE IS A TRIPWIRE ON THE DRAIN AND NOT ONLY ON
THE SHUTDOWN.** That is the useful arrangement rather than a defect to weaken away: a drain-order change
is exactly the kind of scheduler edit whose blast radius someone should have to look at. ⇒ **When this line moves, the
answer is to re-baseline it DELIBERATELY, with the reason in the commit** — never to loosen the block, and
never to read the red as a shutdown bug. What would be a shutdown bug is a line MISSING, or a non-zero exit.
```maxon
service Beeper
	var tag as Integer

	static function create(tag Integer) returns Self
		return Self{tag: tag}
	end 'create'

	export function beep()
		print("beep {self.tag}\n")
	end 'beep'
end 'Beeper'

function main() returns ExitCode
	let outer = spawn Beeper.create(2)
	if true 'early'
		let inner = spawn Beeper.create(1)
		try inner.beep() otherwise panic("an open mailbox with room takes the send")
		inner.handle.shutdown()
		inner.wait()
	end 'early'
	try outer.beep() otherwise panic("an open mailbox with room takes the send")
	outer.handle.shutdown()
	outer.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
beep 1
beep 2
```

<!-- test: a-cloned-handle-keeps-the-service-alive -->
A handle is an ordinary box, so `.clone()` reaches it — and on a handle the clone is a second HANDLE to the
SAME service, not a second service. Dropping one leaves the mailbox open; the last one to go closes it.
```maxon
service Counter
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function tick(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'tick'

	export function report()
		print("n={self.n}\n")
	end 'report'
end 'Counter'

function main() returns ExitCode
	let a = spawn Counter.create()
	let b = a.handle
	try a.tick() otherwise panic("an open mailbox with room takes the send")
	try b.tick() otherwise panic("an open mailbox with room takes the send")
	try b.report() otherwise panic("an open mailbox with room takes the send")
	a.handle.shutdown()
	a.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
n=2
```

<!-- test: a-handle-of-a-service-the-program-never-spawns-is-cloned -->
<!-- process: own -->
A handle type names a service whether or not the program spawns it. A program that spawns nothing holds no handle,
so a `.clone()` it writes runs on none, and the program still compiles and runs.
```maxon
typealias Amount = int(0 to 1000000)

interface Logger
	function level() returns Amount
end 'Logger'

service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

typealias HolderHandles = Array with Holder.handle

function main() returns ExitCode
	let held = HolderHandles.create(0)
	var copies = HolderHandles.create(0)
	for handle in held 'eachHandle'
		copies.push(handle.clone())
	end 'eachHandle'
	print("{copies.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: an-array-of-handles-of-a-service-the-program-never-spawns-is-cloned -->
<!-- process: own -->
Cloning an array of handles clones each handle. In a program that spawns nothing the array is empty and the clone
is too.
```maxon
typealias Amount = int(0 to 1000000)

interface Logger
	function level() returns Amount
end 'Logger'

service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

typealias HolderHandles = Array with Holder.handle

function main() returns ExitCode
	let held = HolderHandles.create(0)
	let copies = held.clone()
	print("{copies.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: a-union-that-can-carry-a-handle-is-cloned-in-a-program-that-spawns-nothing -->
<!-- process: own -->
A union with a case that carries a handle has values that carry none. An array of them is cloned element by
element in a program that spawns nothing.
```maxon
typealias Amount = int(0 to 1000000)

interface Logger
	function level() returns Amount
end 'Logger'

service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

union MaybeLog
	nothing
	some(log Holder.handle)
end 'MaybeLog'

typealias Logs = Array with MaybeLog

function main() returns ExitCode
	var held = Logs.create(0)
	held.push(MaybeLog.nothing)
	let copies = held.clone()
	print("{copies.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: an-array-of-arrays-of-handles-is-cloned-in-a-program-that-spawns-nothing -->
<!-- process: own -->
An array of handle arrays holds empty arrays in a program that spawns nothing, and cloning it clones each.
```maxon
typealias Amount = int(0 to 1000000)

interface Logger
	function level() returns Amount
end 'Logger'

service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

typealias HolderHandles = Array with Holder.handle

typealias HandleRows = Array with HolderHandles

function main() returns ExitCode
	var held = HandleRows.create(0)
	held.push(HolderHandles.create(0))
	let copies = held.clone()
	print("{copies.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: an-array-of-structs-holding-a-handle-is-cloned-in-a-program-that-spawns-nothing -->
<!-- process: own -->
A struct with a handle field has no value in a program that spawns nothing, so an array of them is empty and so is
its clone.
```maxon
typealias Amount = int(0 to 1000000)

interface Logger
	function level() returns Amount
end 'Logger'

service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

type LogHolder
	var log as Holder.handle

	static function holding(log Holder.handle) returns Self
		return Self{log: log.clone()}
	end 'holding'
end 'LogHolder'

typealias LogHolders = Array with LogHolder

function main() returns ExitCode
	let held = LogHolders.create(0)
	let copies = held.clone()
	print("{copies.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: a-handle-of-a-service-the-program-never-spawns-is-shut-down -->
<!-- process: own -->
`shutdown` is written against the handle type, so a program that spawns nothing may write it; it runs on no handle.
```maxon
typealias Amount = int(0 to 1000000)

interface Logger
	function level() returns Amount
end 'Logger'

service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

typealias HolderHandles = Array with Holder.handle

function main() returns ExitCode
	let held = HolderHandles.create(0)
	for handle in held 'eachHandle'
		handle.shutdown()
	end 'eachHandle'
	print("{held.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: an-interface-handle-is-cloned-in-a-program-that-spawns-nothing -->
<!-- process: own -->
An interface handle type names whichever service implements the interface, whether or not the program spawns one. A
program that spawns nothing holds no such handle, so a `.clone()` it writes runs on none.
```maxon
typealias Amount = int(0 to 1000000)

public interface Logger
	function level() returns Amount
end 'Logger'

public service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

typealias LoggerHandles = Array with Logger.handle

function main() returns ExitCode
	let held = LoggerHandles.create(0)
	var copies = LoggerHandles.create(0)
	for handle in held 'eachHandle'
		copies.push(handle.clone())
	end 'eachHandle'
	print("{copies.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: an-array-of-interface-handles-is-cloned-in-a-program-that-spawns-nothing -->
<!-- process: own -->
Cloning an array of interface handles clones each handle. In a program that spawns nothing the array is empty and the
clone is too.
```maxon
typealias Amount = int(0 to 1000000)

public interface Logger
	function level() returns Amount
end 'Logger'

public service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

typealias LoggerHandles = Array with Logger.handle

function main() returns ExitCode
	let held = LoggerHandles.create(0)
	let copies = held.clone()
	print("{copies.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: an-interface-handle-is-shut-down-in-a-program-that-spawns-nothing -->
<!-- process: own -->
`shutdown` is written against an interface handle type as against a service's own, so a program that spawns
nothing may write it; it runs on no handle.
```maxon
typealias Amount = int(0 to 1000000)

public interface Logger
	function level() returns Amount
end 'Logger'

public service Holder implements Logger
	var n as Amount

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function level() returns Amount
		return self.n
	end 'level'
end 'Holder'

typealias LoggerHandles = Array with Logger.handle

function main() returns ExitCode
	let held = LoggerHandles.create(0)
	for handle in held 'eachHandle'
		handle.shutdown()
	end 'eachHandle'
	print("{held.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0
```

<!-- test: error.a-handle-shutdown-is-rejected-on-wasm-and-a-clone-is-not -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A `.shutdown()` written on a service handle lowers to an entry of the green-thread substrate, so on a target with none the
call is refused with `E3104` at its own span. A `.clone()` of a handle is no such call: it lowers to a copy of the handle's word and
reaches no entry, as an array's clone of handles does, so neither is refused by itself; the program is refused for the service it
declares, the `spawn` that starts it, and the `shutdown` and `wait` that end it.
```maxon
typealias Tally = int(0 to 1000)

service Counter
	var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self)
		self.n = try self.n + 1 otherwise self.n
	end 'bump'
end 'Counter'

typealias CounterHandles = Array with Counter.handle

function main() returns ExitCode
	let owner = spawn Counter.create()
	var copies = CounterHandles.create(0)
	copies.push(owner.handle.clone())
	let cloned = copies.clone()
	for handle in copies 'each'
		handle.shutdown()
	end 'each'
	print("{copies.count()} {cloned.count()}\n")
	owner.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/services/error.a-handle-shutdown-is-rejected-on-wasm-and-a-clone-is-not.maxon:4:9: a service lowers to the runtime entry 'rt.service.new', which has no wasm32-wasi implementation
error E3104: specs/services/error.a-handle-shutdown-is-rejected-on-wasm-and-a-clone-is-not.maxon:19:14: 'spawn' lowers to the runtime entry 'rt.service.new', which has no wasm32-wasi implementation
error E3104: specs/services/error.a-handle-shutdown-is-rejected-on-wasm-and-a-clone-is-not.maxon:24:10: 'handle.shutdown' lowers to the runtime entry 'rt.service.shutdown', which has no wasm32-wasi implementation
error E3104: specs/services/error.a-handle-shutdown-is-rejected-on-wasm-and-a-clone-is-not.maxon:27:8: 'owner.wait' lowers to the runtime entry 'rt.service.stopped', which has no wasm32-wasi implementation
```

<!-- test: a-handle-moved-into-another-service -->
A handle is a transferable message payload: `Worker` is handed the `Logger`'s handle, sends to it, and then
DROPS it — the un-consumed payload drop the loop owes for every message it runs. `logger` is a `var`, so the
send MOVES it: that drop is the `Logger`'s last handle, and the logger shuts down without `main` ever naming
it again.
```maxon
service Logger
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function say(s String)
		print("log: {s}\n")
	end 'say'
end 'Logger'

service Worker
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function run(sink Logger.handle)
		try sink.say("from the worker") otherwise panic("an open mailbox with room takes the send")
	end 'run'
end 'Worker'

function main() returns ExitCode
	let logger = spawn Logger.create()
	let worker = spawn Worker.create()
	try worker.run(logger) otherwise panic("an open mailbox with room takes the send")
	worker.handle.shutdown()
	worker.wait()
	logger.handle.shutdown()
	logger.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
log: from the worker
```

<!-- test: handles-in-an-array -->
Handles are ordinary boxes and live in containers — which means the array's element drop is the handle drop,
and two services shut down when the array does.
```maxon
service Counter
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function tick(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'tick'
end 'Counter'

typealias CounterHandleArray = Array with Counter.owner

function main() returns ExitCode
	var hs = CounterHandleArray.create(0)
	let counter = spawn Counter.create()
	hs.push(counter)
	let counter2 = spawn Counter.create()
	hs.push(counter2)
	let result = try hs.count() as ExitCode otherwise panic("out of range")
	for counter3 in hs.drain() 'hsDrained'
		counter3.handle.shutdown()
		counter3.wait()
	end 'hsDrained'
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
2
```

<!-- test: a-handle-read-out-of-an-array-survives-a-second-send -->
⭐⭐ **A HANDLE READ *OUT OF* A CONTAINER, WHICH `handles-in-an-array` NEVER DOES — IT ONLY PUSHES AND
DROPS.** Binding an element to a local promotes a BORROW to an owned name, and for a handle that retain
must step the mailbox's `handles`/`refs` pair (`SignatureIndex.managedNameRetainCallee`) at BOTH retain
doors — the void one and the RETURNING one (`Parser.retainBorrowedAggregate`, the door every `arr.get(i)`
binding takes). A retain that steps only the plain box count leaves the local's drop stepping a pair its
retain never stepped: the mailbox is CLOSED AND FREED while the array's handle still names it, and the
SECOND `get` sends into freed memory.

⚠ **ONE SEND IS CLEAN EVEN UNDER THAT DEFECT.** The first message is already queued when the mailbox dies,
so it is still handled and still answered; the loop only stops afterwards. **At `MAXON_MAX_PROCS` 1 and 16
alike, two sends are the deadlock (exit 2) and a `.clone()` of the element read is
exit 89 (`slabFreeOfParkedSpan`)** — a heap corruption, not a diagnostic. This case
therefore sends THREE times through three separate reads, and its answer is the accumulated total.
```maxon
service Counter
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self, by Integer) returns Integer
		self.n = try self.n + by otherwise panic("out of range")
		return self.n
	end 'bump'
end 'Counter'

typealias CounterHandleArray = Array with Counter.owner

typealias BumpReplyArray = Array with Promise with Integer

function main() returns ExitCode
	var hs = CounterHandleArray.create(0)
	let counter = spawn Counter.create()
	hs.push(counter)
	var replies = BumpReplyArray.create(0)
	for step in 1 to 3 'eachSend'
		let h = (hs.get(0 as Count)).handle
		replies.push(try h.bump(step) otherwise panic("an open mailbox with room takes the send"))
	end 'eachSend'
	var total = 0 as Integer
	for r in replies.drain() 'eachReply'
		total = await r
	end 'eachReply'
	let result = try total as ExitCode otherwise panic("out of range")
	for counter2 in hs.drain() 'hsDrained'
		counter2.handle.shutdown()
		counter2.wait()
	end 'hsDrained'
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
6
```

<!-- test: a-handle-payload-beside-a-consumed-string-payload -->
⭐⭐ **TWO SERVICES, TWO PAYLOAD KINDS, AND THE CROSSING BETWEEN TWO NAME TABLES.** `Logger.say` takes a
`String` and CALLS A METHOD on it; `Worker.run` takes a `Logger.handle`. Neither is remarkable alone — the
cases above pin each — and together they are the first program in this file whose signature-index and project
name tables have DIVERGED at the id a payload carries. `<T>.__behave` resolves that id, and it has to resolve it
against the table it came out of.

⛔ **RESOLVED AGAINST THE WRONG TABLE, IT IS A CLEAN REFUSAL OF A CORRECT PROGRAM:** `E3005 argument type
mismatch for 'sink': expected 'Logger.handle', got 'ExitCode'` — with no file and no line, because the check
is running the synthesized behaviour. `ExitCode` is simply what the OTHER table holds at that number. See
`Runtime/ServiceBehaviour.maxon`'s header for the crossing and `ModuleInit.projectScopedNameId` for the carrier's
two-sided contract.

⚠ **WHY IT TAKES TWO SERVICES AND A METHOD CALL.** The two tables agree at every id until enough types are
declared to push them apart, so a smaller program cannot show it: `Logger.say` printing its parameter instead
of calling `byteLength()` on it interns one name fewer and the program compiles. That is the same property the
carrier's own header records the lexer's keyword map having — *"a read that is right only while two
independent insertion orders agree is a wrong answer waiting"*.
```maxon
service Logger
	var bytes as Integer

	static function create() returns Self
		return Self{bytes: 0}
	end 'create'

	export function say(mutates self, s String)
		self.bytes = try self.bytes + (s.byteLength() as Integer) otherwise panic("out of range")
	end 'say'

	export function report()
		print("bytes={self.bytes}\n")
	end 'report'
end 'Logger'

service Worker
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function run(sink Logger.handle)
		try sink.say("from the worker") otherwise panic("an open mailbox with room takes the send")
		try sink.report() otherwise panic("an open mailbox with room takes the send")
	end 'run'
end 'Worker'

function main() returns ExitCode
	let logger = spawn Logger.create()
	let worker = spawn Worker.create()
	try worker.run(logger.handle) otherwise panic("an open mailbox with room takes the send")
	worker.handle.shutdown()
	worker.wait()
	logger.handle.shutdown()
	logger.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
bytes=15
```

<!-- test: a-string-argument-moves-into-the-service -->
A `var` argument is MOVED: the sending frame hands over the reference it holds and the service becomes the
box's one owner. Nothing is increfed at the send and nothing is dropped by the sender, which is what keeps
the plain refcount correct across a green thread. The bare literal is an immortal `.rdata` record, promoted
to a fresh owned copy at the send; a `let` local is moved exactly as a `var` is.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + 1 otherwise panic("out of range")
		print("kept {s} ({self.n})\n")
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let a = "one-{1}"
	try h.keep(a) otherwise panic("an open mailbox with room takes the send")
	let b = "two-{2}"
	try h.keep(b) otherwise panic("an open mailbox with room takes the send")
	try h.keep("a literal") otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
kept one-1 (1)
kept two-2 (2)
kept a literal (3)
```

<!-- test: a-throwing-message-is-sent-fire-and-forget -->
⭐⭐ **A `throws` CLAUSE IS WHAT MAKES A MESSAGE REPLY-BEARING, AND ITS REPLY CAN STILL BE DISCARDED ON
PURPOSE.** Sent as a bare statement it is E3190, because the reply would be dropped without anyone seeing the
error; `_ = try h.keep(…)` drops it deliberately. The handler runs and its error has nowhere to go. What must
NOT happen is a leak: the second `keep` throws before it reads `s`, so the `String` it was handed is still the
loop's to drop.

⛔ **A `tryCall` opens an error-edge diamond, so the payload drop lands in that diamond's MERGE.** An arm
that terminates its own block instead overwrites the diamond's branch and skips it: correct answers print,
and every throwing message's payload is stranded — exit 101.
```maxon
enum StoreError
	full
end 'StoreError'

service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String) throws StoreError
		if self.n > 0 'alreadyHoldsOne'
			throw StoreError.full
		end 'alreadyHoldsOne'
		self.n = self.n + 1
		print("kept {s}\n")
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	_ = try h.keep("a{1}") otherwise panic("an open mailbox with room takes the send")
	_ = try h.keep("b{2}") otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
kept a1
```

<!-- test: unioncases-tags-the-request-variants -->
The synthesized request union is an ordinary union, so its `.unionCases` companion exists — and the first
message an author declares is variant 0, the next variant 1.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self, by Integer)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let calc = spawn Calc.create()
	print("{Calc.request.unionCases.bump.rawValue} {Calc.request.unionCases.total.rawValue}\n")
	calc.handle.shutdown()
	calc.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
0 1
```

<!-- test: an-idle-service-that-is-never-sent-to-still-exits-zero -->
Process exit must not hang on a service parked in `recv`, which is its steady state. Here the mailbox is
closed by the handle's own drop — at the end of the `spawn` STATEMENT, since nothing binds it — well before
`main` returns, so the loop's `recv` answers 0 the first time it is asked and the exit drain has one
already-finished thread to reap.

⚠ The handle is deliberately NOT bound: an unread `let` is `E3012 unused variable`, which is the language's
rule for every binding and not a service question (`reportUnusedBindings` follows both references). A case
that wants a handle BOUND has to read it, which `dropping-the-last-handle-shuts-the-service-down` does.
```maxon
service Idler
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function tick(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'tick'
end 'Idler'

function main() returns ExitCode
	let idler = spawn Idler.create()
	idler.handle.shutdown()
	idler.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: fire-and-forget-cycle-is-legal -->
⭐ The case that pins that a post is not a wait — without it a later tightening would silently ban correct
programs. `A` names `B`'s handle in a message and `B` names `A`'s, which is a ring of services and no wait at
all, because neither send waits.
```maxon
service A
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping(b B.handle)
		try b.pong() otherwise panic("an open mailbox with room takes the send")
	end 'ping'

	export function ack(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'ack'
end 'A'

service B
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function pong(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'pong'
end 'B'

function main() returns ExitCode
	let a = spawn A.create()
	let b = spawn B.create()
	try a.ping(b.handle) otherwise panic("an open mailbox with room takes the send")
	a.handle.shutdown()
	a.wait()
	b.handle.shutdown()
	b.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: a-ring-of-posts-answers-through-continuations -->
⭐⭐ **A POST IS NOT A WAIT, SO A RING OF POSTS IS A REQUEST AND ITS REPLY.** `A.kick` posts `B.work` and answers
at once; `B.work` posts `A.ack` with `B`'s own handle and returns; `A.ack` posts the answer back to `B.acked` and
returns. The services name each other in a ring, and no message waits for anything, so `A` is free to serve `B`'s
`ack` when it arrives. `main` awaits `B.awaitAcked`, which answers (`reply.later()`) once the answer has landed.

⚠ `B.work` sends its own handle (`me`, a clone `A.kick` made of `peer`) so that the reply can come back as a
message. A handle a message was given is borrowed and a send moves, so each forward is a `.clone()`.
```maxon
typealias IntegerReply = Reply with Integer

typealias IntegerReplyArray = Array with IntegerReply

service A
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function kick(peer B.handle, mine A.handle) returns Integer
		try peer.work(mine.clone(), me: peer.clone()) otherwise panic("an open mailbox with room takes the send")
		return 1
	end 'kick'

	export function ack(to B.handle)
		try to.acked(7) otherwise panic("an open mailbox with room takes the send")
	end 'ack'
end 'A'

service B
	var heard as Integer
	var waiting as IntegerReplyArray

	static function create() returns Self
		return Self{heard: 0, waiting: IntegerReplyArray.create(0)}
	end 'create'

	export function work(back A.handle, me B.handle)
		try back.ack(me.clone()) otherwise panic("an open mailbox with room takes the send")
	end 'work'

	export function acked(mutates self, v Integer)
		print("acked {v}\n")
		self.heard = try self.heard + 1 otherwise panic("out of range")
		self.settle()
	end 'acked'

	export function awaitAcked(mutates self) returns Integer throws ReplyStopped
		let pending = reply.later()
		self.waiting.push(pending)
		self.settle()
		return
	end 'awaitAcked'

	function settle(mutates self)
		if self.heard < 1 then return
		let pending = try self.waiting.pop() otherwise return
		pending.answer(self.heard)
	end 'settle'
end 'B'

function main() returns ExitCode
	let a = spawn A.create()
	let b = spawn B.create()
	let v = try await a.kick(b.handle, mine: a.handle) otherwise 0
	_ = try await b.awaitAcked() otherwise panic("b answers once the answer has landed")
	let result = try (v + 5) as ExitCode otherwise panic("out of range")
	b.handle.shutdown()
	b.wait()
	a.handle.shutdown()
	a.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
6
```
```stdout
acked 7
```

<!-- test: an-export-reached-only-by-message-is-not-unused -->
An export method reachable only as a MESSAGE must count as used, or the unused-export check would refuse
every service whose handle is the only caller. It is credited by the send op naming `Calc.bump` — the same
`maxonOpCalleeKind` road an ordinary call is credited by, which is why this needs no arm of its own.
```maxon
// --- file: calc/calc.maxon
export service Calc
	var count as Integer

	export static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self, by Integer)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'
end 'Calc'

export typealias Integer = int(i64.min to i64.max)
// --- file: main.maxon
function main() returns ExitCode
	let h = spawn calc.Calc.create()
	try h.bump(1) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: error.a-sent-value-is-moved-and-reading-it-back-is-refused -->
A `var` argument MOVES: the send consumes it, the source is poisoned and a read is E3102.

⚠ **THE VALUE IS AN INTERPOLATION AND NOT A BARE LITERAL, AND THAT IS THE SUBJECT RATHER THAN A DETAIL.** A
`"hello"` binding is a BORROWED `.rdata` record, and a borrowed byte record is PROMOTED to a fresh owned copy
at the send (`promoteToOwnedString`) — which leaves the source readable, correctly, because the service was
given a copy and never the author's record. Only an OWNED String is moved, so only an owned one can be read
back too soon.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var buf = "hello {1}"
	try h.keep(buf) otherwise panic("an open mailbox with room takes the send")
	print("{buf}")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: specs/services/error.a-sent-value-is-moved-and-reading-it-back-is-refused.maxon:18:10: use of moved value 'buf': its ownership moved to parameter 's'
```

<!-- test: error.a-sent-let-is-moved-and-reading-it-back-is-refused -->
A `let` argument MOVES exactly as a `var` does: the send consumes the binding and a later read is E3102.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + (s.byteLength() as Integer) otherwise panic("out of range")
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let buf = "hello {1}"
	try h.keep(buf) otherwise panic("an open mailbox with room takes the send")
	print("{buf}")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: specs/services/error.a-sent-let-is-moved-and-reading-it-back-is-refused.maxon:18:10: use of moved value 'buf': its ownership moved to parameter 's'
```

<!-- test: a-sent-let-is-moved-and-the-service-frees-it -->
The service becomes the sole owner of a `let` it was sent, and releases it exactly once.
```maxon
service Store
	var sum as Integer

	static function create() returns Self
		return Self{sum: 0}
	end 'create'

	export function keep(mutates self, s String)
		self.sum = try self.sum + (s.byteLength() as Integer) otherwise panic("out of range")
		print("kept {s}\n")
	end 'keep'

	export function total() returns Integer
		return self.sum
	end 'total'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let buf = "hello padded out long enough to heap allocate {1}"
	try h.keep(buf) otherwise panic("an open mailbox with room takes the send")
	let n = try await h.total() otherwise 0
	print("{n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
kept hello padded out long enough to heap allocate 1
47
```

<!-- test: a-string-a-container-also-holds-is-sent-with-its-owners-counted -->
A String a container also holds has a second owner on this green thread, and a send of it is correct: the box
counts its owners, so the service and the sender each hold a counted reference to one String.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String) returns Integer
		self.n = try self.n + 1 otherwise panic("out of range")
		return s.byteLength()
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let buf = "hello {1}"
	var held = Strings.create(0)
	held.push(buf.clone())
	let got = try await h.keep(buf) otherwise panic("an open mailbox with room takes the send")
	print("{got} {held.count()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)

typealias Strings = Array with String
```
```stdout
7 1
```
```exitcode
0
```

<!-- test: a-borrowed-parameter-nothing-writes-is-shared-with-the-service -->
A message argument the sender does not own is SHARED when nothing can write it: `p` arrived as a borrowed
struct parameter, `forward` never writes it, and the handler only reads it. The graph is marked shared, so every
count in it steps atomically, and both threads read the one record. `forward`'s caller still holds `p` and reads
it afterwards. The parameter is kept by the call the way a `let` field keeps one, so a caller hands it a fresh
or read-only value.
```maxon
type Payload
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Payload'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, p frozen with Payload) returns Integer
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function forward(h Store.handle, p frozen with Payload) returns Integer
	return try (try await h.keep(p.clone()) otherwise 0) + p.n otherwise panic("out of range")
end 'forward'

function main() returns ExitCode
	let h = spawn Store.create()
	let p = freeze(Payload.create(7))
	let total = forward(h, p: p)
	print("{total} {p.n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
14 7
```

<!-- test: error.a-borrowed-parameter-the-sender-writes-may-not-be-sent -->
`forward` writes `p`, so the record is not read-only for the thread that sends it: the service would read it while `forward` changes it. A borrowed parameter cannot be moved into a message (E3900), so the send is refused.
```maxon
type Payload
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Payload'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Payload) returns Integer
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function forward(h Store.handle, mutates p Payload) returns Integer
	p.n = 8
	return try await h.keep(p) otherwise 0
end 'forward'

function main() returns ExitCode
	let h = spawn Store.create()
	var p = Payload.create(7)
	let sent = forward(h, p: p)
	h.handle.shutdown()
	h.wait()
	return try sent as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3900: <fragment>:25:26: 'p' is borrowed, not owned, so it cannot be moved into parameter 'p'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-borrowed-parameter-the-handler-writes-may-not-be-sent -->
`forward` borrows `p` and sends it to a handler that writes it, so the service would write a record the caller still reads: a borrowed parameter cannot be moved into a message, and the send is refused.
```maxon
type Payload
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Payload'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function bump(mutates self, consumes p Payload) returns Integer
		var owned = p
		owned.n = try owned.n + 1 otherwise panic("out of range")
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return owned.n
	end 'bump'
end 'Store'

function forward(h Store.handle, p Payload) returns Integer
	return try await h.bump(p) otherwise 0
end 'forward'

function main() returns ExitCode
	let h = spawn Store.create()
	let p = Payload.create(7)
	let bumped = try forward(h, p: p) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return bumped
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3900: <fragment>:26:26: 'p' is borrowed, not owned, so it cannot be moved into parameter 'p'; use 'p.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-var-read-again-is-not-handed-to-a-function-that-sends-it-shared -->
`forward` sends its parameter to the service, which owns it afterwards, so a binding the caller reads again is a
moved value.
```maxon
type Payload
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Payload'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Payload) returns Integer
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function forward(h Store.handle, consumes p Payload) returns Integer
	return try await h.keep(p) otherwise 0
end 'forward'

function main() returns ExitCode
	let h = spawn Store.create()
	let p = Payload.create(7) as Payload
	let total = forward(h, p: p)
	return try (total + p.n) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: specs/services/error.a-var-read-again-is-not-handed-to-a-function-that-sends-it-shared.maxon:31:22: use of moved value 'p': its ownership moved to parameter 'p'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-module-let-record-is-shared-with-the-service -->
A module-level `let` is read-only for the whole program, so a message may carry it directly. The sender does not own
the record, nothing can write it, and the handler only reads it: the graph is marked shared, every count in it steps
atomically, and both threads read the one record.
```maxon
type Payload
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Payload'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, p frozen with Payload) returns Integer
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let shared = freeze(Payload.create(7))
	let total = try (try await h.keep(shared.clone()) otherwise 0) + shared.n otherwise panic("out of range")
	print("{total}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
14
```

<!-- test: a-let-field-record-is-shared-with-the-service -->
A frozen value in a `let` field is read-only for its whole life, and no owner can write it, so a message shares it: the clone of a frozen value is another hold on the same record, the service reads it and the sender still reads its own.
```maxon
type Payload
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Payload'

type Holder
	export let payload as frozen with Payload

	static function create(n Integer) returns Self
		return Self{payload: freeze(Payload.create(n))}
	end 'create'
end 'Holder'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, p frozen with Payload) returns Integer
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let holder = Holder.create(5)
	let total = try (try await h.keep(holder.payload.clone()) otherwise 0) + holder.payload.n otherwise panic("out of range")
	print("{total}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
10
```

<!-- test: error.a-module-let-record-the-handler-writes-may-not-be-sent -->
The handler writes its parameter, so a record both threads reach would be written by the service while the sender and every other reader of the frozen value see it. A frozen value is shared only with a handler that reads, and a write through it is refused (E3197).
```maxon
type Payload
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Payload'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function bump(mutates self, p frozen with Payload) returns Integer
		p.n = try p.n + 1 otherwise panic("out of range")
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'bump'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let shared = freeze(Payload.create(7))
	let bumped = try (try await h.bump(shared) otherwise 0) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return bumped
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:18:3: 'p.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: a-value-a-cell-service-answers-is-shared-with-the-service -->
A setting that every reader needs lives in one service, `Cell`, which answers it as a frozen value: read-only for the
whole program and owned by no reader, so a message may carry it directly. The graph is shared, every count in it
steps atomically, and the handler only reads it.
```maxon
type Config
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

service Cell
	var setting as frozen with Config

	static function create(consumes setting frozen with Config) returns Self
		return Self{setting: setting}
	end 'create'

	export function read() returns frozen with Config
		return self.setting.clone()
	end 'read'
end 'Cell'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, c frozen with Config) returns Integer
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return c.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let cell = spawn Cell.create(freeze(Config.create(7)))
	let h = spawn Store.create()
	let shared = try await cell.read() otherwise panic("a running service answers")
	let total = try (try await h.keep(shared.clone()) otherwise 0) + shared.n otherwise panic("out of range")
	print("{total}\n")
	cell.handle.shutdown()
	cell.wait()
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
14
```

<!-- test: error.a-value-a-cell-service-answers-the-handler-writes-may-not-be-sent -->
The handler writes its parameter, so the record the cell service answers every reader would be written by the store while
the cell's other readers see it. A frozen value is shared only with a handler that reads, and a write through it is
refused (E3197).
```maxon
type Config
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

service Cell
	var setting as frozen with Config

	static function create(consumes setting frozen with Config) returns Self
		return Self{setting: setting}
	end 'create'

	export function read() returns frozen with Config
		return self.setting.clone()
	end 'read'
end 'Cell'

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function bump(mutates self, c frozen with Config) returns Integer
		c.n = try c.n + 1 otherwise panic("out of range")
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return c.n
	end 'bump'
end 'Store'

function main() returns ExitCode
	let cell = spawn Cell.create(freeze(Config.create(7)))
	let h = spawn Store.create()
	let shared = try await cell.read() otherwise panic("a running service answers")
	let bumped = try (try await h.bump(shared.clone()) otherwise 0) as ExitCode otherwise panic("out of range")
	cell.handle.shutdown()
	cell.wait()
	h.handle.shutdown()
	h.wait()
	return bumped
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:30:3: 'c.n' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.a-service-is-rejected-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
⭐ On a target with no service substrate, BOTH ops are refused at their own source span with `E3104`,
naming the runtime entry that has no lowering there — never a panic from inside a backend.

⚠ **THE TWO OPS NEED TWO ARMS, AND ONE WOULD HAVE PASSED A HALF-BUILT GATE.** A `spawn` and a send mint
different entries, and a program can contain either without the other — `an-idle-service-that-is-never-sent-to-still-exits-zero`
is exactly a spawn with no send.
⚠ **NO NATIVE LANE REFUSES A SERVICE, SO THIS wasm CASE HAS NO NATIVE TWIN.** A native twin's program
and expected diagnostic would be byte-identical to this one's but for the target name — one fact written
down twice.

⇒ **THE CONVENTION, STATED ONCE FOR EVERY wasm-ONLY REFUSAL CASE THAT SHARES IT**
(`builtins-cpu-parallel.md`'s counter case is another): a target-refusal case needs a lane that actually
refuses. When the last native lane gains a facility, its native witness has nowhere to go — **do not
re-point it at `wasm32-wasi` beside an existing wasm sibling, and do not re-add one unless a native lane
loses the facility.** While wasm refuses the facility, the wasm case carries the rule by itself.

```maxon
service Plot
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function at(x Integer)
		self.n = self.n + x
	end 'at'
end 'Plot'

function main() returns ExitCode
	let h = spawn Plot.create()
	try h.at(1) otherwise panic("an open mailbox with room takes the send")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3104: specs/services/error.a-service-is-rejected-on-wasm.maxon:2:9: a service lowers to the runtime entry 'rt.service.new', which has no wasm32-wasi implementation
error E3104: specs/services/error.a-service-is-rejected-on-wasm.maxon:15:10: 'spawn' lowers to the runtime entry 'rt.service.new', which has no wasm32-wasi implementation
error E3104: specs/services/error.a-service-is-rejected-on-wasm.maxon:16:8: a message send lowers to the runtime entry 'rt.service.reserve', which has no wasm32-wasi implementation
```

<!-- test: a-scalar-only-record-crosses-whole -->
⭐ The simplest shape that crosses, and the control for the `deepmove.*` cases below: a record whose every
slot is a machine word holds no reference to anything, so the walk has nothing to visit and moving it moves
the whole of it. Built at the send, so this frame gives up the only reference there was.
```maxon
type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

service Plot
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function at(mutates self, consumes p Point)
		self.n = try self.n + 1 otherwise panic("out of range")
		print("at {p.x},{p.y} ({self.n})\n")
	end 'at'
end 'Plot'

function main() returns ExitCode
	let h = spawn Plot.create()
	try h.at(Point.create(1, y: 2)) otherwise panic("an open mailbox with room takes the send")
	try h.at(Point.create(3, y: 4)) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
at 1,2 (1)
at 3,4 (2)
```

<!-- test: deepmove.a-record-with-managed-fields-crosses -->
A record with managed fields crosses at the `spawn`, as the factory's argument, and its three fields are
the three answers the walk gives. The literal `String` is an immortal `.rdata` record: nothing ever steps
its count, so it has none to check and passes. The interpolated `String` is a heap record the walk visits
and finds sole. The `CellArray` is a container the walk descends, element by element. Every reachable
record has one owner, so the whole graph moves and the service reads all of it.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

type Holder
	export var tag as String
	export var label as String
	export var cells as CellArray

	static function create(k Integer) returns Self
		var cells = CellArray.create(0)
		cells.push(Cell.create())
		cells.push(Cell.create())
		return Self{tag: "literal", label: "heap {k}", cells: cells}
	end 'create'
end 'Holder'

service Svc
	var held as Holder

	static function create(consumes held Holder) returns Self
		return Self{held: held}
	end 'create'

	export function report()
		print("{self.held.tag} {self.held.label} {self.held.cells.count()}\n")
	end 'report'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create(Holder.create(7))
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
literal heap 7 2
```

<!-- test: deepmove.a-reply-carries-a-container-back -->
The reply road runs the same walk in the other direction, and a container whose whole graph is fresh
crosses: the handler mints the array in its own frame and every element is a scalar, so the walk finds
nothing to refuse and the awaiter takes the container whole.
```maxon
typealias IntegerArray = Array with Integer

service Source
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function values() returns IntegerArray
		var xs = IntegerArray.create(0) as IntegerArray
		xs.push(1)
		xs.push(2)
		xs.push(3)
		return xs
	end 'values'
end 'Source'

function main() returns ExitCode
	let h = spawn Source.create()
	let xs = try await h.values() otherwise IntegerArray.create(0)
	var sum = 0 as Integer
	for x in xs 'each'
		sum = try sum + x otherwise panic("out of range")
	end 'each'
	h.handle.shutdown()
	h.wait()
	return try sum as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
6
```

<!-- test: deepmove.a-reply-carries-a-record-with-a-string-back -->
A record HOLDING a `String` comes back the way a bare `String` does: the record and the heap string inside
it are both minted by the handler, so the walk finds nothing to refuse and the record moves with its field.
```maxon
type Note
	export var text as String

	static function create(k Integer) returns Self
		return Self{text: "note {k}"}
	end 'create'
end 'Note'

service Author
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function write(k Integer) returns Note
		return Note.create(k)
	end 'write'
end 'Author'

function main() returns ExitCode
	let h = spawn Author.create()
	let note = try await h.write(4) otherwise Note.create(0)
	print("{note.text}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
note 4
```

<!-- test: deepmove.error.a-reply-holding-a-shared-record-is-refused -->
A reply is built from fresh values alone: `snapshot` pushes a record the service's own state still holds into the array it answers, and a borrowed record cannot be moved into the array (E3900), so the reply never shares a record with the state.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

service Store
	var cells as CellArray

	static function create() returns Self
		var cells = CellArray.create(0)
		cells.push(Cell.create())
		cells.push(Cell.create())
		return Self{cells: cells}
	end 'create'

	export function snapshot() returns CellArray
		var out = CellArray.create(0)
		let first = try self.cells.get(0) otherwise Cell.create()
		out.push(first)
		return out
	end 'snapshot'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let got = try await h.snapshot() otherwise CellArray.create(0)
	h.handle.shutdown()
	h.wait()
	return try got.count() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3900: <fragment>:25:12: 'first' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'first.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.a-container-crosses-with-its-elements -->
A container crosses WHOLE. `push` increfs what it is handed, so an element's count says nothing the type can
promise about the frame that filled the array — which is why soleness is proved at the SEND, by a walk over
the value's graph, rather than declared from the type. Each `Cell` here has the array as its only owner, the
walk finds a count of 1 at every record it reaches, and the service receives the elements along with the
array.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes cs CellArray)
		var sum = 0 as Integer
		for c in cs 'each'
			sum = try sum + c.n otherwise panic("out of range")
		end 'each'
		print("svc {cs.count()}\n")
		print("sum {sum}\n")
	end 'take'
end 'Svc'

function main() returns ExitCode
	var cs = CellArray.create(0) as CellArray
	cs.push(Cell.create())
	cs.push(Cell.create())
	let h = spawn Svc.create()
	try h.take(cs) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
svc 2
sum 2
```

<!-- test: deepmove.a-cloned-array-detaches-its-shared-buffer-at-the-send -->
A shared BUFFER is not a shared record. `a.clone()` yields a second array RECORD viewing `a`'s buffer until
one of them writes. The send moves `b`, and its walk detaches the shared buffer
as a write would — copying the elements out of `a`'s buffer into `b`'s own, exactly as `b.push(…)` would
have. Only a shared RECORD is refused; a shared buffer is what copy-on-write is for. The reply sequences the
two sides, so the service's lines land before `main` reads `a` back.
```maxon
typealias IntegerArray = Array with Integer

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes xs IntegerArray) returns Integer
		for x in xs 'each'
			print("svc {x}\n")
		end 'each'
		return xs.count()
	end 'take'
end 'Svc'

function main() returns ExitCode
	var a = IntegerArray.create(0)
	a.push(1)
	a.push(2)
	a.push(3)
	let b = a.clone() as IntegerArray
	let h = spawn Svc.create()
	let n = try await h.take(b) otherwise 0
	for x in a 'each'
		print("main {x}\n")
	end 'each'
	print("crossed {n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
svc 1
svc 2
svc 3
main 1
main 2
main 3
crossed 3
```

<!-- test: deepmove.a-cloned-string-crosses-while-the-sender-keeps-its-source -->
A `String` moved by a send is walked like every other managed argument. A clone is a fresh record of its own,
so the walk finds nothing outside the graph and the temporary crosses while `main` goes on reading and writing
the source it was copied from. The reply sequences the two sides.
```maxon
service Svc
	var last as String

	static function create() returns Self
		return Self{last: ""}
	end 'create'

	export function keep(mutates self, s String) returns Integer
		self.last = s.clone()
		print("svc {self.last}\n")
		return self.last.byteLength() as Integer
	end 'keep'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	var src = "payload {42}"
	let n = try await h.keep(src.clone()) otherwise 0
	src = "{src}!"
	print("main {src} after the service kept {n} bytes\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
svc payload 42
main payload 42! after the service kept 10 bytes
```

<!-- test: deepmove.a-slice-written-at-the-send-crosses-while-the-sender-keeps-its-source -->
A slice is a temporary too: each `slice` form hands back the fresh record `sliceBytes` builds, a view onto
the source's bytes that nothing but the send can name. It moves, the walk detaches the view onto bytes of its
own, and `main` goes on reading and writing the source.
```maxon
service Svc
	var last as String

	static function create() returns Self
		return Self{last: ""}
	end 'create'

	export function keep(mutates self, s String) returns Integer
		self.last = s.clone()
		print("svc {self.last}\n")
		return self.last.byteLength() as Integer
	end 'keep'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	var src = "payload {42}"
	let n = try await h.keep(src.sliceLength(src.startIndex(), length: 7).clone()) otherwise 0
	src = "{src}!"
	let m = try await h.keep(src.slice(src.startIndex(), endIndex: src.endIndex()).clone()) otherwise 0
	src = "{src}?"
	print("main {src} after the service kept {n} and {m} bytes\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
svc payload
svc payload 42!
main payload 42!? after the service kept 7 and 11 bytes
```

<!-- test: deepmove.a-string-whose-bytes-the-sender-still-views-crosses-the-send -->
An owned `String` keeps its bytes inline, so a `toByteArray()` view counts the String's own RECORD. The view is the
record's second owner, so the record's count turns shared at the view and every step of it from then on is
atomic: the service drops the String on its own green thread while this one drops the view, and neither frees the
bytes early nor leaks them. The send is a plain move and nothing walks the String.
```maxon
service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(s String) returns Integer
		return s.byteLength() as Integer
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	var s = ""
	s = "payload {42}"
	let bytes = s.toByteArray()
	let n = try await h.take(s) otherwise 0
	print("service {n} view {bytes.count()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
service 10 view 10
```

<!-- test: deepmove.a-grown-string-whose-bytes-the-sender-still-views-detaches-at-the-send -->
<!-- procs: 16 -->
A String that has been APPENDED to owns a separate buffer, so a `toByteArray()` view counts that buffer and
not the record. A shared buffer is what copy-on-write is for: the move's walk detaches `s` onto a private copy,
and the view is left the old buffer's one owner on this green thread. Without the detach the view's release
here and the String's release on the service step one plain count from two processors — a lost update leaks
the buffer (exit 101) or frees it early. Each reader's mailbox holds every round, so a send never finds it
full however far the readers fall behind.
```maxon
typealias Integer = int(i64.min to i64.max)

let serviceCount = 8

let rounds = 100000

service Reader
	var sum as Integer

	static function create() returns Self
		return Self{sum: 0}
	end 'create'

	export function take(mutates self, s String)
		self.sum = try self.sum + (s.byteLength() as Integer) otherwise panic("out of range")
	end 'take'

	export function report() returns Integer
		return self.sum
	end 'report'
end 'Reader'

typealias ReaderHandles = Array with Reader.owner

function main() returns ExitCode
	var readers = ReaderHandles.create(0)
	for _ in 1 to serviceCount 'spawnEach'
		let reader = spawn Reader.create()
		readers.push(reader)
	end 'spawnEach'
	var kept = 0 as Count
	for i in 1 to rounds 'round'
		let r = (try readers.get(i mod serviceCount as Count) otherwise panic("readers.get")).handle
		var s = ""
		s = "{s}payload {i mod 10}"
		let bytes = s.toByteArray()
		try r.take(s) otherwise panic("an open mailbox with room takes the send")
		kept = try kept + bytes.count() otherwise panic("out of range")
	end 'round'
	var total = 0 as Integer
	for k in 0 upto serviceCount 'collect'
		let r = (try readers.get(k as Count) otherwise panic("readers.get({k})")).handle
		total = try total + (try await r.report() otherwise 0) otherwise panic("out of range")
	end 'collect'
	print("total {total} kept {kept}\n")
	for reader2 in readers.drain() 'readersDrained'
		reader2.handle.shutdown()
		reader2.wait()
	end 'readersDrained'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
total 900000 kept 900000
```

<!-- test: deepmove.a-string-viewed-by-the-sender-crosses-repeatedly -->
<!-- procs: 16 -->
A String whose bytes live inline in its record is viewed by the sender and sent, round after round, to eight
readers. The view is the record's second owner and turns its count shared, so the sender's release of the view and
the reader's release of the String step one atomic count. Without that, a lost update leaks the record (exit 101) or
frees it under the view.
```maxon
typealias Integer = int(i64.min to i64.max)

let serviceCount = 8

let rounds = 100000

service Reader
	var sum as Integer

	static function create() returns Self
		return Self{sum: 0}
	end 'create'

	export function take(mutates self, s String)
		self.sum = try self.sum + (s.byteLength() as Integer) otherwise panic("out of range")
	end 'take'

	export function report() returns Integer
		return self.sum
	end 'report'
end 'Reader'

typealias ReaderHandles = Array with Reader.owner

function main() returns ExitCode
	var readers = ReaderHandles.create(0)
	for _ in 1 to serviceCount 'spawnEach'
		let reader = spawn Reader.create()
		readers.push(reader)
	end 'spawnEach'
	var kept = 0 as Count
	for i in 1 to rounds 'round'
		let r = (try readers.get(i mod serviceCount as Count) otherwise panic("readers.get")).handle
		var s = ""
		s = "payload {i mod 10}"
		let bytes = s.toByteArray()
		try r.take(s) otherwise panic("an open mailbox with room takes the send")
		kept = try kept + bytes.count() otherwise panic("out of range")
	end 'round'
	var total = 0 as Integer
	for k in 0 upto serviceCount 'collect'
		let r = (try readers.get(k as Count) otherwise panic("readers.get({k})")).handle
		total = try total + (try await r.report() otherwise 0) otherwise panic("out of range")
	end 'collect'
	print("total {total} kept {kept}\n")
	for reader2 in readers.drain() 'readersDrained'
		reader2.handle.shutdown()
		reader2.wait()
	end 'readersDrained'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
total 900000 kept 900000
```

<!-- test: deepmove.a-chain-crosses-with-its-elements -->
The SECOND element-bearing record crosses too, and it is a different walk: a chain owns its record, a node
per element and each node's element, so `__list_sole` proves all three where the buffer's walk proves the
record and its slots. Every `String` here is minted at the append, so each node and each element has one
owner and the whole chain moves.
```maxon
typealias Texts = List with String

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes xs Texts)
		for x in xs 'each'
			print("svc {x}\n")
		end 'each'
	end 'take'
end 'Svc'

function main() returns ExitCode
	var xs = Texts.create() as Texts
	xs.append("a {1}")
	xs.append("b {2}")
	let h = spawn Svc.create()
	try h.take(xs) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
svc a 1
svc b 2
```

<!-- test: deepmove.dag.an-outside-owner-of-a-record-reached-twice-is-refused -->
`Pair.around` keeps the record `bag` it is lent in two fields of the `Pair` that is sent, while the sender still owns `bag`: a borrowed parameter cannot be moved into a field, and each store is refused at the factory.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

type Bag
	export var n as Integer
	export var cells as CellArray

	static function create() returns Self
		var cells = CellArray.create(0)
		cells.push(Cell.create())
		cells.push(Cell.create())
		return Self{n: 1, cells: cells}
	end 'create'
end 'Bag'

type Pair
	export var left as Bag
	export var right as Bag

	static function around(bag Bag) returns Self
		return Self{left: bag, right: bag}
	end 'around'
end 'Pair'

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes p Pair)
		print("svc {p.right.n}\n")
	end 'take'
end 'Svc'

function main() returns ExitCode
	var bag = Bag.create()
	let h = spawn Svc.create()
	try h.take(Pair.around(bag)) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return try bag.n as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3900: <fragment>:29:21: 'bag' is borrowed, not owned, so it cannot be moved into field 'left'; use 'bag.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:29:33: 'bag' is borrowed, not owned, so it cannot be moved into field 'right'; use 'bag.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.dag.an-outside-owner-among-many-records-reached-twice-is-refused -->
Every record pushed twice into the array is refused where the second push is written (E3102), and so is the record `kept`, which the sender still owns and `pairedCellsAround` is only lent: a borrowed parameter cannot be moved into the array.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

function pairedCellsAround(kept Cell, pairs Integer) returns CellArray
	var cs = CellArray.create(0)
	for _ in 1 to pairs 'each'
		var c = Cell.create()
		cs.push(c)
		cs.push(c)
	end 'each'
	cs.push(kept)
	cs.push(kept)
	return cs
end 'pairedCellsAround'

service Svc
	var cells as CellArray

	static function create(consumes cells CellArray) returns Self
		return Self{cells: cells}
	end 'create'

	export function report()
		print("svc {self.cells.count()}\n")
	end 'report'
end 'Svc'

function main() returns ExitCode
	var kept = Cell.create()
	let h = spawn Svc.create(pairedCellsAround(kept, pairs: 40))
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return try kept.n as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:17:11: use of moved value 'c': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:19:10: 'kept' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'kept.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:20:10: 'kept' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'kept.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.dag.an-outside-owner-of-a-string-field-is-refused -->
The sender moves `holder.text` into `kept`, so the `Holder` it then sends has lost that field and is refused as a whole: the string is not reached by two owners.
```maxon
type Holder
	export let text as String
	export let bytes as ByteArray

	static function around(text String) returns Self
		return Self{text: text.clone(), bytes: text.toByteArray()}
	end 'around'
end 'Holder'

service Reader
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function read(consumes h Holder) returns Integer
		return try h.text.byteLength() + (h.bytes.count() as BytePos) otherwise panic("out of range")
	end 'read'
end 'Reader'

function main() returns ExitCode
	let r = spawn Reader.create()
	let holder = Holder.around("payload {42}")
	var kept = TextArray.create(0)
	kept.push(holder.text)
	let n = try await r.read(holder) otherwise 0
	print("n={n} kept={kept.count()}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)

typealias TextArray = Array with String
```
```maxoncstderr
error E3102: <fragment>:28:27: 'holder' lost 'holder.text', which was moved into parameter 'value' at line 27, so it cannot be used as a whole; use its other fields, or assign 'holder.text' again first
```

<!-- test: deepmove.error.a-container-holding-a-shared-record-is-refused-at-the-send -->
A record moved into an array is the array's alone: the sender's name for it is dead, so reading `cell` after the `push` is refused (E3102), whatever is then done with the array.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes cs CellArray)
		print("svc {cs.count()}\n")
	end 'take'
end 'Svc'

function main() returns ExitCode
	var cell = Cell.create()
	var cs = CellArray.create(0)
	cs.push(cell)
	let h = spawn Svc.create()
	try h.take(cs) otherwise panic("an open mailbox with room takes the send")
	return try cell.n as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:30:13: use of moved value 'cell': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.error.a-map-holding-a-shared-value-is-refused -->
A record moved into a map is the map's alone: the sender's name for it is dead, so reading `cell` after the `upsert` is refused (E3102). The send of the map that follows takes no part in the refusal, which is the same without it.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias Cells = Map with (String, Cell)

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes m Cells)
		print("svc {m.count()}\n")
	end 'take'
end 'Svc'

function main() returns ExitCode
	var m = Cells.create()
	var cell = Cell.create()
	m.upsert("k {1}", value: cell)
	let h = spawn Svc.create()
	try h.take(m) otherwise panic("an open mailbox with room takes the send")
	return try cell.n as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:30:13: use of moved value 'cell': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.error.a-chain-holding-a-shared-record-is-refused -->
A record moved into a chain is the chain's alone: the sender's name for it is dead, so reading `cell` after the `append` is refused (E3102), and the chain that crosses has no second owner among the sender's names.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias Cells = List with Cell

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes xs Cells)
		print("svc {xs.count()}\n")
	end 'take'
end 'Svc'

function main() returns ExitCode
	var xs = Cells.create()
	var cell = Cell.create()
	xs.append(cell)
	let h = spawn Svc.create()
	try h.take(xs) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return try cell.n as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:32:13: use of moved value 'cell': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.a-map-crosses-with-its-keys-and-values -->
A `Map` is a declared record over two element-bearing containers, so it crosses through the ordinary field
cascade and its keys and values are proved by the containers' own element walks. Nothing here is a special
case for `Map`, which is the point: a record that holds containers is a record.
```maxon
typealias Names = Map with (String, String)

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(mutates self, consumes m Names)
		print("svc {m.count()}\n")
		let v = try m.get("a 1") otherwise "missing"
		print("got {v}\n")
	end 'take'
end 'Svc'

function main() returns ExitCode
	var m = Names.create() as Names
	m.upsert("a {1}", value: "x {2}")
	let h = spawn Svc.create()
	try h.take(m) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
svc 1
got x 2
```

<!-- test: deepmove.a-map-releases-a-removed-entry-so-the-map-crosses -->
`remove` releases the key and the value it takes out, so the map no longer owns them. `main` still holds both
records, but the map's slot is empty, and the map crosses. A tombstone that kept its occupants would share `key`
and `text` between `main` and the service while `main` owns them outside the map, and the service's release of the
map would free them under `main`.
```maxon
typealias Texts = Map with (String, String)

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes m Texts) returns Integer
		return try m.count() as Integer otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	var m = Texts.create() as Texts
	let key = "gone {1}"
	let text = "value {7}"
	var removed = false
	m.upsert(key.clone(), value: text.clone())
	m.upsert("kept {2}", value: "value {8}")
	removed = m.remove(key)
	let h = spawn Svc.create()
	let n = try await h.take(m) otherwise 0
	print("removed {removed}, the service holds {n}, main still reads {key} and {text}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
removed true, the service holds 1, main still reads gone 1 and value 7
```

<!-- test: deepmove.a-set-releases-a-removed-member-so-the-set-crosses -->
`Set.remove` releases the member it takes out, exactly as `Map.remove` does, so the set crosses while `main`
keeps reading the record it removed.
```maxon
type Cell implements Hashable, Equatable
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	function hash() returns HashValue
		return try n as HashValue otherwise panic("out of range")
	end 'hash'

	function equals(other Self) returns bool
		return n == other.n
	end 'equals'
end 'Cell'

typealias Cells = Set with Cell

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes s Cells) returns Integer
		return try s.count() as Integer otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	var s = Cells.create() as Cells
	let cell = Cell.create(1)
	var removed = false
	s.insert(cell.clone())
	removed = s.remove(cell)
	let h = spawn Svc.create()
	let n = try await h.take(s) otherwise 0
	print("removed {removed}, the service holds {n}, main still reads {cell.n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
removed true, the service holds 0, main still reads 1
```

<!-- test: deepmove.a-map-releases-a-removed-record-value-so-the-map-crosses -->
The same release for a record value: `main` keeps `key` and `cell` after `remove`, and the map crosses holding
only the entry it still owns.
```maxon
type Cell
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Cell'

typealias Cells = Map with (String, Cell)

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes m Cells) returns Integer
		let ownedM = m
		let kept = try ownedM.get("kept 2") otherwise panic("the kept entry crossed with the map")
		return try (ownedM.count() as Integer) + kept.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	var m = Cells.create() as Cells
	let key = "gone {1}"
	var cell = Cell.create(7)
	var removed = false
	m.upsert(key.clone(), value: cell.clone())
	m.upsert("kept {2}", value: Cell.create(8))
	removed = m.remove(key)
	let h = spawn Svc.create()
	let n = try await h.take(m) otherwise 0
	cell.n = try cell.n + 1 otherwise panic("out of range")
	print("removed {removed}, the service read {n}, main still reads {key} and {cell.n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
removed true, the service read 9, main still reads gone 1 and 8
```

<!-- test: deepmove.a-set-releases-one-of-two-members-so-the-set-crosses -->
A set that keeps a member after `remove` crosses with that member, and `main` keeps reading the one it removed.
```maxon
typealias Names = Set with String

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes s Names) returns Integer
		if s.contains("kept 2") 'kept'
			return try s.count() as Integer otherwise panic("out of range")
		end 'kept'
		return 0
	end 'take'
end 'Svc'

function main() returns ExitCode
	var s = Names.create() as Names
	let gone = "gone {1}"
	var removed = false
	s.insert(gone.clone())
	s.insert("kept {2}")
	removed = s.remove(gone)
	let h = spawn Svc.create()
	let n = try await h.take(s) otherwise 0
	print("removed {removed}, the service holds {n}, main still reads {gone}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
removed true, the service holds 1, main still reads gone 1
```

<!-- test: deepmove.a-map-whose-value-was-built-inside-the-upsert-crosses -->
A record built as the `value:` argument has no owner but the map, so the map crosses with it.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 7}
	end 'create'
end 'Cell'

typealias Cells = Map with (String, Cell)

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes m Cells) returns Integer
		let ownedM = m
		let kept = try ownedM.get("kept 2") otherwise panic("the kept entry crossed with the map")
		return kept.n
	end 'take'
end 'Svc'

function main() returns ExitCode
	var m = Cells.create() as Cells
	m.upsert("kept {2}", value: Cell.create())
	let h = spawn Svc.create()
	let n = try await h.take(m) otherwise 0
	print("crossed {n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
crossed 7
```

<!-- test: deepmove.a-union-payload-crosses-and-a-shared-one-aborts -->
A boxed union crosses under its TAG: the walk proves the box, reads the discriminant and descends only into
the LIVE case's managed payloads, so a variant that owns nothing costs one refcount test. The payload here is
the service's own to keep.
```maxon
union Shape
	empty
	labelled(text String)
end 'Shape'

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes s Shape)
		match s 'k'
			empty then print("empty\n")
			labelled(t) then print("labelled {t}\n")
		end 'k'
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	try h.take(Shape.labelled("heap {1 + 1}")) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
labelled heap 2
```

<!-- test: deepmove.error.a-union-payload-with-a-second-owner-is-refused -->
A record moved into a union payload is the union's alone: the sender's name for it is dead, so reading `cell` after the union is built is refused (E3102), and the union that crosses has no second owner among the sender's names.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

union Shape
	empty
	held(c Cell)
end 'Shape'

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function take(consumes s Shape)
		match s 'k'
			empty then print("empty\n")
			held(c) then print("held {c.n}\n")
		end 'k'
	end 'take'
end 'Svc'

function main() returns ExitCode
	var cell = Cell.create()
	var s = Shape.held(cell)
	let h = spawn Svc.create()
	try h.take(s) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return try cell.n as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:37:13: use of moved value 'cell': its ownership moved to field 'c'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.a-deep-graph-crosses-and-is-released-on-the-service -->
⭐ **THE GRAPH IS BUILT ON `main` AND RELEASED ON THE SERVICE, AND A GREEN THREAD'S STACK STARTS AT 2 KB.**
The handler reads one scalar and returns, so the only frames that release the chain are the per-type
cascade's own — `__destruct_S63` calling `__destruct_S62`, once per level. A cascade recurses to the depth
of the PROGRAM's types, which is why it carries the green-thread stack guard that grows and relocates the
stack rather than the exemption the compiler's fixed-depth runtime primitives take. `report` is a SECOND
message so that the line it prints cannot grow the stack ahead of the release: with the cascade exempt this
faults on the stack, with no output, on every run at this depth (`0xC0000005` on x64-windows).
```maxon
type S0
	export var n as Level

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'S0'

type S1
	export var n as Level
	export var inner as S0

	static function create() returns Self
		return Self{n: 1, inner: S0.create()}
	end 'create'
end 'S1'

type S2
	export var n as Level
	export var inner as S1

	static function create() returns Self
		return Self{n: 2, inner: S1.create()}
	end 'create'
end 'S2'

type S3
	export var n as Level
	export var inner as S2

	static function create() returns Self
		return Self{n: 3, inner: S2.create()}
	end 'create'
end 'S3'

type S4
	export var n as Level
	export var inner as S3

	static function create() returns Self
		return Self{n: 4, inner: S3.create()}
	end 'create'
end 'S4'

type S5
	export var n as Level
	export var inner as S4

	static function create() returns Self
		return Self{n: 5, inner: S4.create()}
	end 'create'
end 'S5'

type S6
	export var n as Level
	export var inner as S5

	static function create() returns Self
		return Self{n: 6, inner: S5.create()}
	end 'create'
end 'S6'

type S7
	export var n as Level
	export var inner as S6

	static function create() returns Self
		return Self{n: 7, inner: S6.create()}
	end 'create'
end 'S7'

type S8
	export var n as Level
	export var inner as S7

	static function create() returns Self
		return Self{n: 8, inner: S7.create()}
	end 'create'
end 'S8'

type S9
	export var n as Level
	export var inner as S8

	static function create() returns Self
		return Self{n: 9, inner: S8.create()}
	end 'create'
end 'S9'

type S10
	export var n as Level
	export var inner as S9

	static function create() returns Self
		return Self{n: 10, inner: S9.create()}
	end 'create'
end 'S10'

type S11
	export var n as Level
	export var inner as S10

	static function create() returns Self
		return Self{n: 11, inner: S10.create()}
	end 'create'
end 'S11'

type S12
	export var n as Level
	export var inner as S11

	static function create() returns Self
		return Self{n: 12, inner: S11.create()}
	end 'create'
end 'S12'

type S13
	export var n as Level
	export var inner as S12

	static function create() returns Self
		return Self{n: 13, inner: S12.create()}
	end 'create'
end 'S13'

type S14
	export var n as Level
	export var inner as S13

	static function create() returns Self
		return Self{n: 14, inner: S13.create()}
	end 'create'
end 'S14'

type S15
	export var n as Level
	export var inner as S14

	static function create() returns Self
		return Self{n: 15, inner: S14.create()}
	end 'create'
end 'S15'

type S16
	export var n as Level
	export var inner as S15

	static function create() returns Self
		return Self{n: 16, inner: S15.create()}
	end 'create'
end 'S16'

type S17
	export var n as Level
	export var inner as S16

	static function create() returns Self
		return Self{n: 17, inner: S16.create()}
	end 'create'
end 'S17'

type S18
	export var n as Level
	export var inner as S17

	static function create() returns Self
		return Self{n: 18, inner: S17.create()}
	end 'create'
end 'S18'

type S19
	export var n as Level
	export var inner as S18

	static function create() returns Self
		return Self{n: 19, inner: S18.create()}
	end 'create'
end 'S19'

type S20
	export var n as Level
	export var inner as S19

	static function create() returns Self
		return Self{n: 20, inner: S19.create()}
	end 'create'
end 'S20'

type S21
	export var n as Level
	export var inner as S20

	static function create() returns Self
		return Self{n: 21, inner: S20.create()}
	end 'create'
end 'S21'

type S22
	export var n as Level
	export var inner as S21

	static function create() returns Self
		return Self{n: 22, inner: S21.create()}
	end 'create'
end 'S22'

type S23
	export var n as Level
	export var inner as S22

	static function create() returns Self
		return Self{n: 23, inner: S22.create()}
	end 'create'
end 'S23'

type S24
	export var n as Level
	export var inner as S23

	static function create() returns Self
		return Self{n: 24, inner: S23.create()}
	end 'create'
end 'S24'

type S25
	export var n as Level
	export var inner as S24

	static function create() returns Self
		return Self{n: 25, inner: S24.create()}
	end 'create'
end 'S25'

type S26
	export var n as Level
	export var inner as S25

	static function create() returns Self
		return Self{n: 26, inner: S25.create()}
	end 'create'
end 'S26'

type S27
	export var n as Level
	export var inner as S26

	static function create() returns Self
		return Self{n: 27, inner: S26.create()}
	end 'create'
end 'S27'

type S28
	export var n as Level
	export var inner as S27

	static function create() returns Self
		return Self{n: 28, inner: S27.create()}
	end 'create'
end 'S28'

type S29
	export var n as Level
	export var inner as S28

	static function create() returns Self
		return Self{n: 29, inner: S28.create()}
	end 'create'
end 'S29'

type S30
	export var n as Level
	export var inner as S29

	static function create() returns Self
		return Self{n: 30, inner: S29.create()}
	end 'create'
end 'S30'

type S31
	export var n as Level
	export var inner as S30

	static function create() returns Self
		return Self{n: 31, inner: S30.create()}
	end 'create'
end 'S31'

type S32
	export var n as Level
	export var inner as S31

	static function create() returns Self
		return Self{n: 32, inner: S31.create()}
	end 'create'
end 'S32'

type S33
	export var n as Level
	export var inner as S32

	static function create() returns Self
		return Self{n: 33, inner: S32.create()}
	end 'create'
end 'S33'

type S34
	export var n as Level
	export var inner as S33

	static function create() returns Self
		return Self{n: 34, inner: S33.create()}
	end 'create'
end 'S34'

type S35
	export var n as Level
	export var inner as S34

	static function create() returns Self
		return Self{n: 35, inner: S34.create()}
	end 'create'
end 'S35'

type S36
	export var n as Level
	export var inner as S35

	static function create() returns Self
		return Self{n: 36, inner: S35.create()}
	end 'create'
end 'S36'

type S37
	export var n as Level
	export var inner as S36

	static function create() returns Self
		return Self{n: 37, inner: S36.create()}
	end 'create'
end 'S37'

type S38
	export var n as Level
	export var inner as S37

	static function create() returns Self
		return Self{n: 38, inner: S37.create()}
	end 'create'
end 'S38'

type S39
	export var n as Level
	export var inner as S38

	static function create() returns Self
		return Self{n: 39, inner: S38.create()}
	end 'create'
end 'S39'

type S40
	export var n as Level
	export var inner as S39

	static function create() returns Self
		return Self{n: 40, inner: S39.create()}
	end 'create'
end 'S40'

type S41
	export var n as Level
	export var inner as S40

	static function create() returns Self
		return Self{n: 41, inner: S40.create()}
	end 'create'
end 'S41'

type S42
	export var n as Level
	export var inner as S41

	static function create() returns Self
		return Self{n: 42, inner: S41.create()}
	end 'create'
end 'S42'

type S43
	export var n as Level
	export var inner as S42

	static function create() returns Self
		return Self{n: 43, inner: S42.create()}
	end 'create'
end 'S43'

type S44
	export var n as Level
	export var inner as S43

	static function create() returns Self
		return Self{n: 44, inner: S43.create()}
	end 'create'
end 'S44'

type S45
	export var n as Level
	export var inner as S44

	static function create() returns Self
		return Self{n: 45, inner: S44.create()}
	end 'create'
end 'S45'

type S46
	export var n as Level
	export var inner as S45

	static function create() returns Self
		return Self{n: 46, inner: S45.create()}
	end 'create'
end 'S46'

type S47
	export var n as Level
	export var inner as S46

	static function create() returns Self
		return Self{n: 47, inner: S46.create()}
	end 'create'
end 'S47'

type S48
	export var n as Level
	export var inner as S47

	static function create() returns Self
		return Self{n: 48, inner: S47.create()}
	end 'create'
end 'S48'

type S49
	export var n as Level
	export var inner as S48

	static function create() returns Self
		return Self{n: 49, inner: S48.create()}
	end 'create'
end 'S49'

type S50
	export var n as Level
	export var inner as S49

	static function create() returns Self
		return Self{n: 50, inner: S49.create()}
	end 'create'
end 'S50'

type S51
	export var n as Level
	export var inner as S50

	static function create() returns Self
		return Self{n: 51, inner: S50.create()}
	end 'create'
end 'S51'

type S52
	export var n as Level
	export var inner as S51

	static function create() returns Self
		return Self{n: 52, inner: S51.create()}
	end 'create'
end 'S52'

type S53
	export var n as Level
	export var inner as S52

	static function create() returns Self
		return Self{n: 53, inner: S52.create()}
	end 'create'
end 'S53'

type S54
	export var n as Level
	export var inner as S53

	static function create() returns Self
		return Self{n: 54, inner: S53.create()}
	end 'create'
end 'S54'

type S55
	export var n as Level
	export var inner as S54

	static function create() returns Self
		return Self{n: 55, inner: S54.create()}
	end 'create'
end 'S55'

type S56
	export var n as Level
	export var inner as S55

	static function create() returns Self
		return Self{n: 56, inner: S55.create()}
	end 'create'
end 'S56'

type S57
	export var n as Level
	export var inner as S56

	static function create() returns Self
		return Self{n: 57, inner: S56.create()}
	end 'create'
end 'S57'

type S58
	export var n as Level
	export var inner as S57

	static function create() returns Self
		return Self{n: 58, inner: S57.create()}
	end 'create'
end 'S58'

type S59
	export var n as Level
	export var inner as S58

	static function create() returns Self
		return Self{n: 59, inner: S58.create()}
	end 'create'
end 'S59'

type S60
	export var n as Level
	export var inner as S59

	static function create() returns Self
		return Self{n: 60, inner: S59.create()}
	end 'create'
end 'S60'

type S61
	export var n as Level
	export var inner as S60

	static function create() returns Self
		return Self{n: 61, inner: S60.create()}
	end 'create'
end 'S61'

type S62
	export var n as Level
	export var inner as S61

	static function create() returns Self
		return Self{n: 62, inner: S61.create()}
	end 'create'
end 'S62'

type S63
	export var n as Level
	export var inner as S62

	static function create() returns Self
		return Self{n: 63, inner: S62.create()}
	end 'create'
end 'S63'

service Sink
	var seen as Level

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes root S63)
		let ownedRoot = root
		self.seen = try self.seen + ownedRoot.n otherwise panic("out of range")
	end 'take'

	export function report()
		print("released {self.seen}\n")
	end 'report'
end 'Sink'

function main() returns ExitCode
	let h = spawn Sink.create()
	try h.take(S63.create()) otherwise panic("an open mailbox with room takes the send")
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Level = int(0 to 1024)
```
```exitcode
0
```
```stdout
released 63
```

<!-- test: deepmove.error.a-record-moved-into-two-fields-is-refused -->
A record has one owner. `Pair.create` moves its one `Bag` into `left` and then names it again for `right`, so the second move is refused (E3102) and no graph that reaches one record twice is ever built to cross.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

type Bag
	export var n as Integer
	export var cells as CellArray

	static function create() returns Self
		var cells = CellArray.create(0)
		cells.push(Cell.create())
		cells.push(Cell.create())
		return Self{n: 1, cells: cells}
	end 'create'
end 'Bag'

type Pair
	export var left as Bag
	export var right as Bag

	static function create() returns Self
		let bag = Bag.create()
		return Self{left: bag, right: bag}
	end 'create'
end 'Pair'

service Svc
	var held as Pair

	static function create(consumes held Pair) returns Self
		return Self{held: held}
	end 'create'

	export function report()
		print("{self.held.right.cells.count()}\n")
	end 'report'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create(Pair.create())
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:30:33: use of moved value 'bag': its ownership moved to field 'left'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.error.a-record-pushed-into-an-array-twice-is-refused -->
A record pushed into an array is the array's alone, so pushing the same name again is a use of a moved value (E3102) and the array that would cross with one cell in two slots is never built.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

function oneCellTwice() returns CellArray
	var cs = CellArray.create(0)
	let c = Cell.create()
	cs.push(c)
	cs.push(c)
	return cs
end 'oneCellTwice'

service Svc
	var cells as CellArray

	static function create(consumes cells CellArray) returns Self
		return Self{cells: cells}
	end 'create'

	export function report()
		print("{self.cells.count()}\n")
	end 'report'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create(oneCellTwice())
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:16:10: use of moved value 'c': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.error.a-record-in-a-union-payload-and-a-sibling-field-is-refused -->
A record moved into a union payload is the union's alone, so naming it again for the sibling field is a use of a moved value (E3102) and the frame that would cross with the record at two places is never built.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

union Shape
	empty
	held(c Cell)
end 'Shape'

type Frame
	export var shape as Shape
	export var cell as Cell

	static function create() returns Self
		let cell = Cell.create()
		return Self{shape: Shape.held(cell), cell: cell}
	end 'create'
end 'Frame'

service Svc
	var frame as Frame

	static function create(consumes frame Frame) returns Self
		return Self{frame: frame}
	end 'create'

	export function report()
		print("{self.frame.cell.n}\n")
	end 'report'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create(Frame.create())
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:21:46: use of moved value 'cell': its ownership moved to field 'c'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.dag.a-string-and-its-bytes-cross-together -->
A move meets a view's reference to the String record its bytes live in before it detaches the view, so a moved
`Holder` owning `text` and a view of it crosses: both of the record's owners are inside the graph.
```maxon
type Holder
	export let text as String
	export let bytes as ByteArray

	static function around(text String) returns Self
		return Self{text: text.clone(), bytes: text.toByteArray()}
	end 'around'
end 'Holder'

service Reader
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function read(consumes h Holder) returns Integer
		return try h.text.byteLength() + (h.bytes.count() as BytePos) otherwise panic("out of range")
	end 'read'
end 'Reader'

function main() returns ExitCode
	let r = spawn Reader.create()
	let holder = Holder.around("payload {42}") as Holder
	let n = try await r.read(holder) otherwise 0
	print("n={n}\n")
	r.handle.shutdown()
	r.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
n=20
```

<!-- test: deepmove.error.a-record-upserted-under-two-keys-is-refused -->
A record upserted into a map is the map's alone, so upserting the same name under a second key is a use of a moved value (E3102) and the map that would cross with one cell under two keys is never built.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias Cells = Map with (String, Cell)

function oneCellUnderTwoKeys() returns Cells
	var m = Cells.create()
	let c = Cell.create()
	m.upsert("a", value: c)
	m.upsert("b", value: c)
	return m
end 'oneCellUnderTwoKeys'

service Svc
	var cells as Cells

	static function create(consumes cells Cells) returns Self
		return Self{cells: cells}
	end 'create'

	export function report()
		print("{self.cells.count()}\n")
	end 'report'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create(oneCellUnderTwoKeys())
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:16:23: use of moved value 'c': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.error.a-record-appended-to-a-chain-twice-is-refused -->
A record appended to a chain is the chain's alone, so appending the same name again is a use of a moved value (E3102) and the chain that would cross with one cell in two nodes is never built.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias Cells = List with Cell

function oneCellTwice() returns Cells
	var xs = Cells.create()
	let c = Cell.create()
	xs.append(c)
	xs.append(c)
	return xs
end 'oneCellTwice'

service Svc
	var cells as Cells

	static function create(consumes cells Cells) returns Self
		return Self{cells: cells}
	end 'create'

	export function report()
		print("{self.cells.count()}\n")
	end 'report'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create(oneCellTwice())
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:16:12: use of moved value 'c': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: deepmove.error.a-record-pushed-twice-in-a-loop-is-refused -->
Each lap makes a record and pushes it twice; the second push of a lap uses a moved value (E3102), so the array that would hold forty records each in two slots is never built.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

function pairedCells(pairs Integer) returns CellArray
	var cs = CellArray.create(0)
	for _ in 1 to pairs 'each'
		let c = Cell.create()
		cs.push(c)
		cs.push(c)
	end 'each'
	return cs
end 'pairedCells'

service Svc
	var cells as CellArray

	static function create(consumes cells CellArray) returns Self
		return Self{cells: cells}
	end 'create'

	export function report()
		print("{self.cells.count()} slots\n")
	end 'report'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create(pairedCells(40))
	try h.report() otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:17:11: use of moved value 'c': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.error.a-let-string-read-after-its-awaited-send-is-use-after-move -->
A `let` local handed to a message is MOVED: the service becomes its owner, and the sender's binding is gone
even after the reply it awaited.
```maxon
service Meter
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function measure(s String) returns Integer
		return s.count() as Integer
	end 'measure'
end 'Meter'

function main() returns ExitCode
	let h = spawn Meter.create()
	let buf = "hello {1}"
	let n = try await h.measure(buf) otherwise 0
	print("service read {n} characters\n")
	print("sender still reads {buf}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: specs/services/borrow.error.a-let-string-read-after-its-awaited-send-is-use-after-move.maxon:19:29: use of moved value 'buf': its ownership moved to parameter 's'
```

<!-- test: borrow.a-cloned-let-string-is-sent-while-the-sender-keeps-its-source -->
A clone bound to a `let` is moved by the send, and its walk meets a record of its own: the source it was
copied from is not part of the graph, so `main` may go on writing it after the send.
```maxon
service Meter
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function measure(s String) returns Integer
		return s.byteLength() as Integer
	end 'measure'
end 'Meter'

function main() returns ExitCode
	let h = spawn Meter.create()
	var src = "payload {42}"
	let part = src.clone()
	let n = try await h.measure(part) otherwise 0
	src = "{src}!"
	print("service read {n} bytes, sender wrote {src}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
service read 10 bytes, sender wrote payload 42!
```

<!-- test: borrow.a-record-clone-bound-to-a-let-or-a-var-is-sent-while-the-sender-keeps-its-source -->
A `.clone()` of a record holding an array of records and a map, bound to a `let` or a `var` before the send,
is a graph of its own exactly as the same clone written inside the call is, so the send moves it. The second
copy's map is empty.
```maxon
type Leaf
	export let name as String
	export let weight as Integer

	static function create(consumes name String, weight Integer) returns Self
		return Self{name: name, weight: weight}
	end 'create'
end 'Leaf'

typealias Leaves = Array with Leaf

typealias LeafIndex = Map with (String, Leaf)

type Shelf
	export let leaves as Leaves
	export let byName as LeafIndex

	static function create(consumes leaves Leaves, consumes byName LeafIndex) returns Self
		return Self{leaves: leaves, byName: byName}
	end 'create'

	function weight() returns Integer
		var sum = 0 as Integer
		for leaf in self.leaves 'eachLeaf'
			sum = try sum + leaf.weight * (leaf.name.byteLength() as Integer) otherwise panic("out of range")
		end 'eachLeaf'
		for (key, leaf) in self.byName 'eachEntry'
			sum = try sum + leaf.weight * (key.byteLength() as Integer) otherwise panic("out of range")
		end 'eachEntry'
		return sum
	end 'weight'
end 'Shelf'

service Keeper
	let shelf as Shelf

	static function create(consumes shelf Shelf) returns Self
		return Self{shelf: shelf}
	end 'create'

	export function weight() returns Integer
		return self.shelf.weight()
	end 'weight'
end 'Keeper'

function shelf(indexed bool) returns Shelf
	var leaves = Leaves.create(0)
	var byName = LeafIndex.create()
	leaves.push(Leaf.create("a", weight: 1))
	leaves.push(Leaf.create("bb", weight: 2))
	if indexed 'index'
		byName.upsert("ccc", value: Leaf.create("c", weight: 4))
	end 'index'
	return Shelf.create(leaves, byName: byName)
end 'shelf'

function main() returns ExitCode
	let original = shelf(true)
	let copy = original.clone() as Shelf
	let first = spawn Keeper.create(copy)
	let firstSaw = try await first.weight() otherwise 0
	print("let copy: service {firstSaw}, sender {original.weight()}\n")
	let unindexed = shelf(false)
	let moved = unindexed.clone() as Shelf
	let second = spawn Keeper.create(moved)
	let secondSaw = try await second.weight() otherwise 0
	print("var copy: service {secondSaw}, sender {unindexed.weight()}\n")
	first.handle.shutdown()
	first.wait()
	second.handle.shutdown()
	second.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
let copy: service 17, sender 17
var copy: service 5, sender 5
```

<!-- test: borrow.a-let-string-whose-bytes-the-sender-still-views-crosses-the-send -->
A `toByteArray()` view of an owned `String` counts the String's own record, because its bytes are inline. The
send turns that count shared, so the service's release and the view's release step one atomic count
(`deepmove.a-string-whose-bytes-the-sender-still-views-crosses-the-send`).
```maxon
service Meter
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function measure(s String) returns Integer
		return s.byteLength() as Integer
	end 'measure'
end 'Meter'

function main() returns ExitCode
	let h = spawn Meter.create()
	let s = "payload {42}"
	let bytes = s.toByteArray()
	let n = try await h.measure(s) otherwise 0
	print("service {n} view {bytes.count()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
service 10 view 10
```

<!-- test: borrow.two-services-and-the-sender-each-read-a-copy-of-one-graph -->
One `let` graph — a record holding a `String`, an array of records and a union with a managed payload — is
cloned into a send to each of two services, and all three green threads read their own copy while both
replies are outstanding.
```maxon
type Tag
	export var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Tag'

typealias Tags = Array with Tag

union Note
	blank
	written(body String)
end 'Note'

type Doc
	export var title as String
	export var tags as Tags
	export var note as Note

	static function create(k Integer) returns Self
		var tags = Tags.create(0)
		tags.push(Tag.create("red {k}"))
		tags.push(Tag.create("green {k}"))
		tags.push(Tag.create("blue {k}"))
		return Self{title: "doc {k}", tags: tags, note: Note.written("body {k}")}
	end 'create'
end 'Doc'

function noteLength(n Note) returns Integer
	return match n 'length'
		blank gives 0
		written(body) gives body.count() as Integer
	end 'length'
end 'noteLength'

function digest(d Doc) returns Integer
	var total = d.title.count() as Integer
	for t in d.tags 'each'
		total = try total + (t.text.count() as Integer) otherwise panic("out of range")
	end 'each'
	return try total + noteLength(d.note) otherwise panic("out of range")
end 'digest'

service Reader
	var id as Integer

	static function create(id Integer) returns Self
		return Self{id: id}
	end 'create'

	export function read(consumes d Doc) returns Integer
		return try self.id * 1000 + digest(d) otherwise panic("out of range")
	end 'read'
end 'Reader'

function main() returns ExitCode
	let one = spawn Reader.create(1)
	let two = spawn Reader.create(2)
	let doc = Doc.create(7)
	let first = try one.read(doc.clone()) otherwise panic("an open mailbox with room takes the send")
	let second = try two.read(doc.clone()) otherwise panic("an open mailbox with room takes the send")
	let mine = digest(doc)
	let a = await first
	let b = await second
	print("first {a}\n")
	print("second {b}\n")
	print("sender {mine}\n")
	two.handle.shutdown()
	two.wait()
	one.handle.shutdown()
	one.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
first 1029
second 2029
sender 29
```

<!-- test: borrow.one-graph-cloned-into-many-sends-to-one-service -->
A clone of the same `let` graph sent 200 times to one service: every queued message owns its copy, and the
mailbox's FIFO puts `report` behind the last of them. `main` reads its own graph once the tallies are in.
```maxon
type Leaf
	export var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'
end 'Leaf'

typealias Leaves = Array with Leaf

type Tree
	export var name as String
	export var leaves as Leaves

	static function create(size Integer) returns Self
		var leaves = Leaves.create(0)
		for i in 1 to size 'grow'
			leaves.push(Leaf.create("leaf {i}"))
		end 'grow'
		return Self{name: "tree {size}", leaves: leaves}
	end 'create'
end 'Tree'

service Tally
	var sends as Integer
	var letters as Integer

	static function create() returns Self
		return Self{sends: 0, letters: 0}
	end 'create'

	export function take(mutates self, consumes t Tree)
		var read = t.name.count() as Integer
		for leaf in t.leaves 'each'
			read = try read + (leaf.text.count() as Integer) otherwise panic("out of range")
		end 'each'
		self.sends = try self.sends + 1 otherwise panic("out of range")
		self.letters = try self.letters + read otherwise panic("out of range")
	end 'take'

	export function report() returns String
		return "sends={self.sends} letters={self.letters}"
	end 'report'
end 'Tally'

function main() returns ExitCode
	let h = spawn Tally.create()
	let tree = Tree.create(4)
	for _ in 1 to 200 'send'
		try h.take(tree.clone()) otherwise panic("an open mailbox with room takes the send")
	end 'send'
	let report = try await h.report() otherwise "gone"
	print("{report}\n")
	print("sender still reads {tree.name} with {tree.leaves.count()} leaves\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
sends=200 letters=6000
sender still reads tree 4 with 4 leaves
```

<!-- test: borrow.the-sender-releases-first-and-the-service-frees-the-graph -->
<!-- procs: 1 -->
<!-- preempt: off -->
`sendAndReturn` sends its graph and returns while the message is still queued, so the queued message is the
graph's last owner and the service's release is the one that frees it — a release that never comes is
exit 101. The two pins make *still queued* the premise rather than luck: on one processor that `main` is
never preempted from, nothing runs on the service until `main` parks at its await.
```maxon
type Leaf
	export var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'
end 'Leaf'

typealias Leaves = Array with Leaf

type Tree
	export var name as String
	export var leaves as Leaves

	static function create(size Integer) returns Self
		var leaves = Leaves.create(0)
		for i in 1 to size 'grow'
			leaves.push(Leaf.create("leaf {i}"))
		end 'grow'
		return Self{name: "tree {size}", leaves: leaves}
	end 'create'
end 'Tree'

service Keeper
	var seen as String

	static function create() returns Self
		return Self{seen: "nothing"}
	end 'create'

	export function take(mutates self, consumes t Tree)
		let ownedT = t
		let first = try ownedT.leaves.get(0) otherwise panic("a tree has leaves")
		self.seen = "{ownedT.name} starting with {first.text}"
	end 'take'

	export function report() returns String
		return "service read {self.seen}"
	end 'report'
end 'Keeper'

function sendAndReturn(h Keeper.handle)
	let tree = Tree.create(3) as Tree
	print("sender read {tree.name}\n")
	try h.take(tree) otherwise panic("an open mailbox with room takes the send")
end 'sendAndReturn'

function main() returns ExitCode
	let h = spawn Keeper.create()
	sendAndReturn(h)
	let report = try await h.report() otherwise "gone"
	print("{report}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
sender read tree 3
service read tree 3 starting with leaf 1
```

<!-- test: borrow.a-handler-may-write-a-copy-of-a-record-inside-its-sent-parameter-through-a-self-writing-method -->
`copy` is the handler's own record, so `bump` writes it whatever the send moved.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Box'

type Holder
	export var inner as Box

	static function create() returns Self
		return Self{inner: Box.create()}
	end 'create'
end 'Holder'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function poke(consumes target Holder)
		var copy = target.inner.clone()
		copy.bump()
		print("{copy.n}\n")
	end 'poke'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Holder.create() as Holder
	try h.poke(b) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
2
```

<!-- test: borrow.dag.a-graph-reaching-one-record-twice-is-sent -->
A sent graph may reach one record through two fields: the second owner is inside the graph the service
owns, not outside it, so the send's walk admits it.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

type Bag
	export var n as Integer
	export var cells as CellArray

	static function create() returns Self
		var cells = CellArray.create(0)
		cells.push(Cell.create())
		cells.push(Cell.create())
		return Self{n: 3, cells: cells}
	end 'create'
end 'Bag'

type Pair
	export var left as Bag
	export var right as Bag

	static function create() returns Self
		let bag = Bag.create()
		return Self{left: bag.clone(), right: bag}
	end 'create'
end 'Pair'

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function look(consumes target Pair) returns Integer
		print("service reads {target.right.n}\n")
		return target.right.cells.count() as Integer
	end 'look'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let p = Pair.create() as Pair
	let cells = try await h.look(p) otherwise 0
	print("service counted {cells} cells\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
service reads 3
service counted 2 cells
```

<!-- test: borrow.dag.a-graph-reaching-one-record-twice-is-sent-twice -->
A clone of that graph is sent first and the graph itself second; each send's walk admits what it meets.
```maxon
type Cell
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias CellArray = Array with Cell

type Bag
	export var n as Integer
	export var cells as CellArray

	static function create() returns Self
		var cells = CellArray.create(0)
		cells.push(Cell.create())
		cells.push(Cell.create())
		return Self{n: 3, cells: cells}
	end 'create'
end 'Bag'

type Pair
	export var left as Bag
	export var right as Bag

	static function create() returns Self
		let bag = Bag.create()
		return Self{left: bag.clone(), right: bag}
	end 'create'
end 'Pair'

service Svc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function look(consumes target Pair) returns Integer
		print("service reads {target.right.n}\n")
		return target.right.cells.count() as Integer
	end 'look'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let p = Pair.create() as Pair
	let first = try await h.look(p.clone()) otherwise 0
	let second = try await h.look(p) otherwise 0
	print("service counted {try first + second otherwise panic("out of range")} cells\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
service reads 3
service reads 3
service counted 4 cells
```

<!-- test: borrow.dag.bytes-and-their-string-are-sent-together -->
An owned `String` keeps its bytes inline, so a `toByteArray()` view holds a reference to the String's own record.
`Holder` declares the view before `text`, so the walk meets the record through the view before it meets it
through `text`, and counts both references: both owners are inside the sent graph, and the graph crosses.
```maxon
type Holder
	export let bytes as ByteArray
	export let text as String

	static function around(text String) returns Self
		return Self{bytes: text.toByteArray(), text: text.clone()}
	end 'around'
end 'Holder'

service Reader
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function read(consumes h Holder) returns Integer
		return try h.text.byteLength() + (h.bytes.count() as BytePos) otherwise panic("out of range")
	end 'read'
end 'Reader'

function main() returns ExitCode
	let r = spawn Reader.create()
	let holder = Holder.around("payload {42}") as Holder
	let n = try await r.read(holder) otherwise 0
	print("n={n}\n")
	r.handle.shutdown()
	r.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
n=20
```

<!-- test: borrow.a-sent-handle-may-be-kept-by-the-handler -->
A service handle may be kept by the handler it is sent to: `Relay` keeps a clone of `counter` in its state and
sends through it in a later message, while `main` goes on sending through its own binding. `Relay` posts its
send and answers without waiting for the counter's reply, and `relay.forward` is answered before `main`'s own
send goes out, so the counter has `5` in its mailbox ahead of `main`'s `2` and `main`'s reply is `7`.
```maxon
service Counter
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self, by Integer) returns Integer
		self.n = try self.n + by otherwise panic("out of range")
		return self.n
	end 'bump'
end 'Counter'

typealias CounterHandles = Array with Counter.handle

service Relay
	var peers as CounterHandles

	static function create() returns Self
		return Self{peers: CounterHandles.create(0)}
	end 'create'

	export function adopt(mutates self, peer Counter.handle)
		self.peers.push(peer.clone())
	end 'adopt'

	export function forward(by Integer) returns Integer
		var sent = 0 as Integer
		for peer in self.peers 'each'
			_ = try peer.bump(by) otherwise panic("an open mailbox with room takes the send")
			sent = try sent + 1 otherwise panic("out of range")
		end 'each'
		return sent
	end 'forward'
end 'Relay'

function main() returns ExitCode
	let counter = spawn Counter.create()
	let relay = spawn Relay.create()
	try relay.adopt(counter.handle) otherwise panic("an open mailbox with room takes the send")
	let viaRelay = try await relay.forward(5) otherwise 0
	print("relay sent {viaRelay}\n")
	let direct = try await counter.bump(2) otherwise 0
	print("direct {direct}\n")
	relay.handle.shutdown()
	relay.wait()
	counter.handle.shutdown()
	counter.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
relay sent 1
direct 7
```

<!-- test: borrow.a-door-on-a-sibling-arm-does-not-follow-the-send -->
A door on the OTHER arm of the `match` whose arm sent the graph does not follow the send: no path runs both, so
`route` may hand `b` to `stash`, which keeps it, on the arm that did not send it.
```maxon
type Box
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

enum Route
	toService
	toArray
end 'Route'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'

	export function total() returns Integer
		return self.seen
	end 'total'
end 'Svc'

function stash(mutates xs Boxes, consumes item Box)
	xs.push(item)
end 'stash'

function route(h Svc.handle, mutates xs Boxes, n Integer, way Route)
	let b = Box.create(n) as Box
	match way 'send'
		toService then try h.take(b) otherwise panic("an open mailbox with room takes the send")
		toArray then stash(xs, item: b)
	end 'send'
end 'route'

function main() returns ExitCode
	let h = spawn Svc.create()
	var xs = Boxes.create(0)
	route(h, xs: xs, n: 2, way: Route.toService)
	route(h, xs: xs, n: 5, way: Route.toArray)
	let seen = try await h.total() otherwise 0
	let kept = try xs.get(0) otherwise panic("nothing was kept")
	print("the service saw {seen}\n")
	print("kept {xs.count()} holding {kept.n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
the service saw 2
kept 1 holding 5
```

<!-- test: borrow.error.a-door-after-the-branch-that-sent-follows-the-send -->
A door after the `match` follows the send on the arm that sent: a path runs the send and then `stash`, which
reads `b` after it moved.
```maxon
type Box
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

enum Route
	toService
	toArray
end 'Route'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function stash(mutates xs Boxes, consumes item Box)
	xs.push(item)
end 'stash'

function route(h Svc.handle, mutates xs Boxes, n Integer, way Route)
	let b = Box.create(n) as Box
	match way 'send'
		toService then try h.take(b) otherwise panic("an open mailbox with room takes the send")
		toArray then print("kept, not sent\n")
	end 'send'
	stash(xs, item: b)
end 'route'

function main() returns ExitCode
	let h = spawn Svc.create()
	var xs = Boxes.create(0)
	route(h, xs: xs, n: 2, way: Route.toService)
	h.handle.shutdown()
	h.wait()
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:40:18: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.error.a-door-on-a-sibling-arm-inside-a-loop-follows-the-send -->
Inside a loop a door on the sibling arm of the send follows it, though the text places it first: the next trip
takes the other arm while `b`, bound before the loop, has already moved.
```maxon
type Box
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

enum Route
	toService
	toArray
end 'Route'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function stash(mutates xs Boxes, consumes item Box)
	xs.push(item)
end 'stash'

function routeFor(trip Integer) returns Route
	return Route.toService if trip == 0 else Route.toArray
end 'routeFor'

function main() returns ExitCode
	let h = spawn Svc.create()
	var xs = Boxes.create(0)
	let b = Box.create(3) as Box
	var trip = 0 as Integer
	while trip < 2 'twice'
		match routeFor(trip) 'send'
			toArray then stash(xs, item: b)
			toService then try h.take(b) otherwise panic("an open mailbox with room takes the send")
		end 'send'
		trip = trip + 1
	end 'twice'
	h.handle.shutdown()
	h.wait()
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:45:33: use of moved value 'b': it was moved in an earlier iteration of this loop; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.a-let-rebound-each-trip-is-sent-afresh -->
The loop case above with `b` bound INSIDE the loop: the next trip binds a fresh record, so the door the back edge
reaches is not the binding the send moved and `stash` may keep it.
```maxon
type Box
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

enum Route
	toService
	toArray
end 'Route'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'

	export function total() returns Integer
		return self.seen
	end 'total'
end 'Svc'

function stash(mutates xs Boxes, consumes item Box)
	xs.push(item)
end 'stash'

function routeFor(trip Integer) returns Route
	return Route.toService if trip mod 2 == 0 else Route.toArray
end 'routeFor'

function main() returns ExitCode
	let h = spawn Svc.create()
	var xs = Boxes.create(0)
	var trip = 0 as Integer
	while trip < 4 'eachTrip'
		let b = Box.create(trip + 1) as Box
		match routeFor(trip) 'send'
			toArray then stash(xs, item: b)
			toService then try h.take(b) otherwise panic("an open mailbox with room takes the send")
		end 'send'
		trip = trip + 1
	end 'eachTrip'
	let seen = try await h.total() otherwise 0
	var kept = 0 as Integer
	for box in xs 'sum'
		kept = try kept + box.n otherwise panic("out of range")
	end 'sum'
	print("the service saw {seen}\n")
	print("kept {xs.count()} totalling {kept}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
the service saw 4
kept 2 totalling 6
```

<!-- test: borrow.error.a-sent-let-may-not-be-bound-to-a-var -->
From the send on, a sent `let` is gone: binding it to a `var` reads a moved value.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.take(b) otherwise panic("an open mailbox with room takes the send")
	var m = b
	m.n = 2
	return m.n as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:27:10: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.error.a-sent-let-may-not-be-assigned-to-a-var -->
Assigning a sent `let` to an existing `var` reads it after the move, as binding one does.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	var m = Box.create()
	let b = Box.create() as Box
	try h.take(b) otherwise panic("an open mailbox with room takes the send")
	m = b
	m.n = 2
	return m.n as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:28:6: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.error.a-value-read-out-of-a-sent-let-is-use-after-move -->
Reading a field out of a sent binding reads the moved binding: `p.inner` names `p`, which the send took.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

type Pair
	export let inner as Box

	static function create(consumes inner Box) returns Self
		return Self{inner: inner}
	end 'create'
end 'Pair'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes p Pair)
		let ownedP = p
		self.seen = try self.seen + ownedP.inner.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let p = Pair.create(Box.create()) as Pair
	try h.take(p) otherwise panic("an open mailbox with room takes the send")
	var y = p.inner
	y.n = 2
	return y.n as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:35:10: use of moved value 'p': its ownership moved to parameter 'p'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.error.a-sent-let-may-not-be-stored-in-a-field -->
Storing a sent value in a field of a mutable record reads it after the move.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

type Holder
	export var item as Box

	static function create() returns Self
		return Self{item: Box.create()}
	end 'create'
end 'Holder'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	var holder = Holder.create()
	let b = Box.create() as Box
	try h.take(b) otherwise panic("an open mailbox with room takes the send")
	holder.item = b
	return try holder.item.n as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:36:16: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.error.a-sent-let-may-not-be-wrapped-in-a-new-record -->
Constructing a record around a sent value reads it after the move, exactly as a field assignment does. The
record here is a union payload, because a struct literal is legal only inside its own type.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

union Wrap
	empty
	held(b Box)
end 'Wrap'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.take(b) otherwise panic("an open mailbox with room takes the send")
	let w = Wrap.held(b)
	print("{w.name}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:32:20: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.error.a-sent-let-may-not-be-stored-in-a-container -->
Pushing a sent value into a container reads it after the move.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	var xs = Boxes.create(0)
	let b = Box.create() as Box
	try h.take(b) otherwise panic("an open mailbox with room takes the send")
	xs.push(b)
	return try xs.count() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:30:10: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.error.a-sent-let-may-not-be-returned -->
Returning a sent value hands back a binding the send already took.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function sendAndKeep() returns Box
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.take(b) otherwise panic("an open mailbox with room takes the send")
	return b
end 'sendAndKeep'

function main() returns ExitCode
	let b = sendAndKeep()
	return try b.n as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:27:9: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.error.a-sent-let-may-not-be-captured-by-a-closure -->
A closure that captures a sent value reads it after the move.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.take(b) otherwise panic("an open mailbox with room takes the send")
	let peek = function() gives b.n
	return try peek() as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:27:30: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: borrow.a-handler-may-keep-a-sent-parameter -->
The service owns what a send moves to it, so `keep` may push its parameter into the service's state.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

typealias Boxes = Array with Box

service Svc
	var kept as Boxes

	static function create() returns Self
		return Self{kept: Boxes.create(0)}
	end 'create'

	export function keep(mutates self, consumes given Box)
		self.kept.push(given)
	end 'keep'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.keep(b) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: borrow.a-handler-may-keep-what-it-reads-out-of-a-sent-parameter -->
What a handler reads out of a sent parameter is part of the graph it owns, so it may keep `p.inner`.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

type Pair
	export let inner as Box

	static function create(consumes inner Box) returns Self
		return Self{inner: inner}
	end 'create'
end 'Pair'

typealias Boxes = Array with Box

service Svc
	var kept as Boxes

	static function create() returns Self
		return Self{kept: Boxes.create(0)}
	end 'create'

	export function keep(mutates self, consumes p Pair)
		let ownedP = p
		self.kept.push(ownedP.inner)
	end 'keep'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let pair = Pair.create(Box.create()) as Pair
	try h.keep(pair) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: borrow.a-let-sent-to-a-handler-that-writes-it -->
A handler may write a parameter a send moved to it once it holds it in a `var`: the sender's binding is gone, so nothing else sees the record.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function bump(consumes target Box)
		var owned = target
		owned.n = try owned.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.bump(b) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: borrow.a-handler-may-write-its-sent-parameter-through-a-self-writing-method -->
A method that writes its own receiver may write a parameter the send moved to the handler, through the `var` that holds it.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function poke(consumes target Box)
		var owned = target
		owned.bump()
	end 'poke'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.poke(b) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: borrow.a-handler-may-write-a-record-inside-its-sent-parameter-through-a-self-writing-method -->
The moved graph is everything the parameter reaches, so the handler may write `owned.inner` too, through the `var` that holds it.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Box'

type Holder
	export var inner as Box

	static function create() returns Self
		return Self{inner: Box.create()}
	end 'create'
end 'Holder'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function poke(consumes target Holder)
		var owned = target
		owned.inner.bump()
	end 'poke'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Holder.create() as Holder
	try h.poke(b) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: borrow.a-handler-may-write-a-record-inside-its-sent-parameter-one-frame-down-through-a-self-writing-method -->
The same write one frame down: `nudge` writes what the handler was sent, which the handler lends it `mutates` from the `var` that holds it.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Box'

type Holder
	export var inner as Box

	static function create() returns Self
		return Self{inner: Box.create()}
	end 'create'
end 'Holder'

function nudge(mutates t Holder)
	t.inner.bump()
end 'nudge'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function poke(consumes target Holder)
		var owned = target
		nudge(owned)
	end 'poke'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Holder.create() as Holder
	try h.poke(b) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: borrow.error.a-call-may-not-hand-back-a-container-from-inside-its-parameter -->
A call may not return a container that lives inside its parameter: the caller would push into the very container the parameter owns. `pick` returns a field of the record it borrows, which is refused, so a handler cannot push into a container of its sent parameter through a call.
```maxon
typealias Counts = Array with Integer

type Holder
	export var items as Counts

	static function create() returns Self
		return Self{items: Counts.create(0)}
	end 'create'
end 'Holder'

function pick(t Holder) returns Counts
	return t.items
end 'pick'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function poke(consumes target Holder)
		let ownedTarget = target
		var items = pick(ownedTarget)
		items.push(1)
	end 'poke'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Holder.create() as Holder
	try h.poke(b) otherwise panic("an open mailbox with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3900: <fragment>:13:11: 't.items' is borrowed, not owned, so it cannot be moved into the return value; use 't.items.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-promise-may-not-be-sent -->
A `Promise` is a green-thread handle its awaiter owns, and a message MOVES its arguments to another green
thread — so sending one would leave a second thread holding a thread this one is still waiting on.

⛔ **THE DIAGNOSTIC IS E3005, BECAUSE A PROMISE IS TYPED, AND THAT IS THE HONEST FAULT.**
`keep(value Integer)` does not accept a `Promise with Integer`, so the ordinary argument check refuses this
send before the service rule is consulted. The E3217 rule is the structural backstop for the case the type check cannot reach — a
message that DECLARES a promise parameter, which typechecks and must still be refused.
```maxon
typealias Integer = int(i64.min to i64.max)

function work() returns Integer
	return 5
end 'work'

service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, value Integer)
		self.n = value
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let p = async work()
	try h.keep(p) otherwise panic("an open mailbox with room takes the send")
	let r = await p
	return r as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/services/error.a-promise-may-not-be-sent.maxon:23:8: argument type mismatch for 'value': expected 'Integer', got 'Promise with Integer'
```

<!-- test: error.a-send-argument-of-another-alias-names-the-cast -->
```maxon
typealias Wide = int(0 to u64.max)

typealias Narrow = int(0 to 16)

service Store
	var n as Wide

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, value Narrow)
		self.n = value as Wide
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let w = 5 as Wide
	try h.keep(w) otherwise panic("an open mailbox with room takes the send")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/services/error.a-send-argument-of-another-alias-names-the-cast.maxon:21:8: argument type mismatch for 'value': expected 'Narrow', got 'Wide' — 'Narrow' does not hold every value of 'Wide': cast it with 'as Narrow', which fails or converts a value outside 'Narrow', or give it a type that 'Narrow' holds
```

<!-- test: error.a-handle-of-another-service-is-refused -->
Two services' handles are two nominal types, so handing one where the other is expected is the ordinary
struct-identity mismatch and needs no rule of its own.
```maxon
service Calc
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'
end 'Calc'

service Logger
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function say(peer Calc.handle)
		try peer.bump() otherwise panic("an open mailbox with room takes the send")
	end 'say'
end 'Logger'

function main() returns ExitCode
	let c = spawn Calc.create()
	let l = spawn Logger.create()
	try l.say(l) otherwise panic("an open mailbox with room takes the send")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: specs/services/error.a-handle-of-another-service-is-refused.maxon:29:8: argument type mismatch for 'peer': expected 'Calc.handle', got 'Logger.owner'
```

<!-- test: error.a-message-that-returns-nothing-and-throws-nothing-has-no-value -->
⭐ **A MESSAGE THAT RETURNS NOTHING IS SENT AS A STATEMENT, AND THE REFUSAL POINTS AT THE DECLARATION.** A
message that returns nothing and throws nothing carries no `__reply` slot at all, so the send mints no cell
and there is no promise to bind — and the cure is on `bump` rather than at the call. Every OTHER message is
awaitable, which is why the diagnostic names what would give this one a reply. The tried spelling
`try h.bump() otherwise …` is the one a send takes, so it is the spelling that must get this sentence rather
than the generic "does not return a value".
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self)
		self.count = try self.count + 1 otherwise panic("out of range")
	end 'bump'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let n = try h.bump() otherwise panic("an open mailbox with room takes the send")
	return n as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2015: specs/services/error.a-message-that-returns-nothing-and-throws-nothing-has-no-value.maxon:16:16: Unsupported: the value of `Calc.bump` sent as a MESSAGE — it returns nothing and throws nothing, so it carries no reply slot and a send of it delivers no value. Send it as a statement, `try <handle>.bump(…) otherwise …`, or give it a `returns` clause or a `throws` clause and `try await <handle>.bump(…)` resolves through a reply cell
```

<!-- test: send-and-await-a-reply -->
A value-returning message is awaitable RPC.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self, by Integer)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	try h.bump(3) otherwise panic("a running service with room takes the send")
	let n = try await h.total() otherwise 0
	let result = try n as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
3
```

<!-- test: a-message-throws-and-the-handler-error-merges-with-the-send-errors -->
One `try` covers the send and the handler: the error it binds has the send's arm `serviceStopped`
beside the handler's own cases.
```maxon
enum MathError implements Error
	divideByZero
end 'MathError'

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function divide(n Integer, by Integer) returns Integer throws MathError
		if by == 0 'zero'
			throw MathError.divideByZero
		end 'zero'
		return try (n / by) otherwise 0
	end 'divide'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let v = try await h.divide(10, by: 0) otherwise (e) 'oops'
		h.handle.shutdown()
		h.wait()
		match e 'why'
			serviceStopped or
			cancelled then return 70
			divideByZero then return 71
		end 'why'
	end 'oops'
	let result = try v as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
71
```

<!-- test: a-call-after-shutdown-fails-service-stopped -->
A call to a stopped service fails at the send with `serviceStopped`, so the awaiter never has a reply to wait for.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	h.handle.shutdown()
	let v = try await h.total() otherwise (e) 'gone'
		h.handle.shutdown()
		h.wait()
		match e 'why'
			serviceStopped or
			cancelled then return 9
		end 'why'
	end 'gone'
	let result = try v as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
9
```

<!-- test: error.a-reply-may-not-alias-service-state -->
A message may not reply with its service's type: the reply would be a state, which stays with its service, and `self` the one record the service still names. The message is refused at its name.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function itself() returns Store
		return self
	end 'itself'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3217: <fragment>:9:18: the message 'itself' replies with a 'Store', which cannot cross back to the sender: 'Store' is the state of a service, which stays with its service: send the fields it needs in a 'type', or its handle
```

<!-- test: a-reply-swapped-out-of-a-field-is-sole -->
The swap idiom: `let old = self.items` followed by `self.items = Items.create()` moves the record out of the
field. The replacement is fresh and every store to the field is fresh, so `old` is the record's only holder and
the reply crosses without a `.clone()`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Items = Array with Integer

service Store
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	export function put(mutates self, n Integer)
		self.items.push(n)
	end 'put'

	export function take(mutates self) returns Items
		return exchange(self.items, value: Items.create(0))
	end 'take'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	try h.put(4) otherwise panic("a running service with room takes the send")
	let got = try await h.take() otherwise 'hEnded'
		h.handle.shutdown()
		h.wait()
		return 2
	end 'hEnded'
	print("{got.count()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1
```

<!-- test: error.a-message-may-not-load-its-field-into-a-var-to-reply-with-it -->
A message that loads `self.items` into a `var` so it can swap the field and return the old record is refused at the load: the field is borrowed while the message runs, so the reply could alias the state the service still names.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Items = Array with Integer

service Store
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	export function put(mutates self, n Integer)
		self.items.push(n)
	end 'put'

	export function take(mutates self) returns Items
		var old = self.items
		let seen = self.items.count()
		self.items = Items.create(0)
		return old
	end 'take'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	try h.put(4) otherwise panic("a running service with room takes the send")
	let got = try await h.take() otherwise 'refused'
		h.handle.shutdown()
		h.wait()
		return 2
	end 'refused'

	print("{got.count()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:18:18: 'self.items' is borrowed, not owned, so it cannot be moved into variable 'old'; use 'self.items.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-reply-may-be-a-message-parameter -->
`s` is a message PARAMETER, which arrives borrowed out of the message the behaviour still owns. Handing it back
gives the awaiter a counted reference to the same String, which is correct because the String's box counts its
owners.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function echo(s String) returns String
		return s.clone()
	end 'echo'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let r = try await h.echo("hi") otherwise ""
	print("{r}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
hi
```
```exitcode
0
```

<!-- test: a-reply-a-method-of-the-state-builds-fresh-crosses -->
A method called on the service's state that returns a `String` it builds itself hands back a value no one else
holds, so the handler may return it.
```maxon
type Shelf
	export let count as Integer

	static function create(count Integer) returns Self
		return Self{count: count}
	end 'create'

	function describe() returns String
		return "shelf of {self.count}"
	end 'describe'
end 'Shelf'

service Keeper
	let shelf as Shelf

	static function create(shelf Shelf) returns Self
		return Self{shelf: shelf.clone()}
	end 'create'

	export function describe() returns String
		return self.shelf.describe()
	end 'describe'
end 'Keeper'

function main() returns ExitCode
	let k = spawn Keeper.create(Shelf.create(4))
	let text = try await k.describe() otherwise "gone"
	print("{text}\n")
	k.handle.shutdown()
	k.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
shelf of 4
```

<!-- test: error.two-services-that-await-each-other-are-refused -->
Mutual reentrancy is made unrepresentable rather than diagnosed at run time: a message never waits for another
service's reply, so two services cannot wait on each other, and each message that awaits one is refused.
```maxon
service A
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping(b B.handle) returns Integer
		return try await b.pong() otherwise 0
	end 'ping'

	export function ack() returns Integer
		return 1
	end 'ack'
end 'A'

service B
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function pong() returns Integer
		return try await spawnA().ack() otherwise 0
	end 'pong'
end 'B'

function spawnA() returns A.handle
	let a2 = spawn A.create()
	return a2.handle
end 'spawnA'

function main() returns ExitCode
	let a = spawn A.create()
	let b = spawn B.create()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3221: specs/services/error.two-services-that-await-each-other-are-refused.maxon:9:2: the message 'ping' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/services/error.two-services-that-await-each-other-are-refused.maxon:25:2: the message 'pong' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-reply-error-type-with-one-member-is-nameable -->
A message that throws nothing fails only at the send, and that error has a name. The awaited `total()` can fail only because the service has stopped, so its error type is `SendError`, which a `throws` clause can spell: that is what lets a bare `try` propagate it out of an intermediate function. A message that also throws has its handler's error beside the send's, and a bare propagating `try await` of it is refused (see `error.bare-try-propagation-of-a-two-member-reply-is-refused`).
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function fetch(h Calc.handle) returns Integer throws SendError
	return try await h.total()
end 'fetch'

function main() returns ExitCode
	let h = spawn Calc.create()
	let v = try fetch(h) otherwise 1
	h.handle.shutdown()
	h.wait()
	return try v as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: error.bare-try-propagation-of-a-two-member-reply-is-refused -->
A message that THROWS has two error sources: the send, which fails with `SendError`, and the
handler, which throws `MathError`. A bare `try await` of it has no single error type to propagate, so
`fetch`, which declares `throws MathError`, is refused with E3059 rather than re-publishing the handler's half
under a name that hides the send's. Either CATCH both here, which is what `otherwise (e)` is for, or split the
send from the await, which is what `a-split-send-and-await-propagates-the-handlers-error` does.
```maxon
enum MathError implements Error
	divideByZero
end 'MathError'

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function divide(n Integer, by Integer) returns Integer throws MathError
		if by == 0 'zero'
			throw MathError.divideByZero
		end 'zero'
		return try (n / by) otherwise 0
	end 'divide'
end 'Calc'

function fetch(h Calc.handle) returns Integer throws MathError
	return try await h.divide(10, by: 2)
end 'fetch'

function main() returns ExitCode
	let h = spawn Calc.create()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3059: specs/services/error.bare-try-propagation-of-a-two-member-reply-is-refused.maxon:22:9: type mismatch: 'try propagates 'SendError' but enclosing function throws 'MathError' — add 'otherwise' to convert'
```

<!-- test: a-split-send-and-await-propagates-the-handlers-error -->
⭐ **THE SPLIT THE PREVIOUS CASE'S REFUSAL NAMES.** The send is its own `try` and the await is another: the send
is handled where it is made, and the bare `try await` of the stored promise propagates the handler's `MathError`
alone, which `fetch` declares. `main` catches it at the call and selects the handler's case.
```maxon
enum MathError implements Error
	divideByZero
end 'MathError'

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function divide(n Integer, by Integer) returns Integer throws MathError
		if by == 0 'zero'
			throw MathError.divideByZero
		end 'zero'
		return try (n / by) otherwise 0
	end 'divide'
end 'Calc'

function fetch(h Calc.handle) returns Integer throws MathError
	let p = try h.divide(10, by: 0) otherwise panic("a running service with room takes the send")
	return try await p
end 'fetch'

function main() returns ExitCode
	let h = spawn Calc.create()
	let v = try fetch(h) otherwise (e) 'oops'
		h.handle.shutdown()
		h.wait()
		match e 'why'
			divideByZero then return 71
		end 'why'
	end 'oops'
	let result = try v as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
71
```

<!-- test: error.an-ambiguous-bare-arm-over-a-merged-reply-error-is-refused -->
A reply enum that has a `serviceStopped` of its own is not merged with the send's error: `Halt.serviceStopped` and `SendError.serviceStopped` would be one bare name in the `match`. The `try await` therefore fails with two error types, `SendError` and `Halt`, and is refused (E3991) whatever its arms say.
```maxon
enum Halt implements Error
	serviceStopped
	halted
end 'Halt'

service Guard
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function risky() returns Integer throws Halt
		if self.count == 0 'halt'
			throw Halt.halted
		end 'halt'
		return self.count
	end 'risky'
end 'Guard'

function main() returns ExitCode
	let h = spawn Guard.create()
	try await h.risky() otherwise (e) 'oops'
		match e 'why'
			serviceStopped then return 70 as ExitCode
			halted then return 71 as ExitCode
		end 'why'
	end 'oops'
	return 0 as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3991: <fragment>:24:6: 'h.risky()' fails with 'SendError' and 'await h.risky()' fails with 'Halt', but a 'try' handles one error type: pass one on with 'let v = try f()' and then 'try v as T otherwise ...', or handle it on its own with 'try (try f() otherwise ...) as T otherwise ...'
```

<!-- test: shutdown-resolves-pending-replies -->
⭐ **THE LIVENESS OBLIGATION, ON BOTH OF ITS ROADS.** No awaiter hangs. A message queued before `shutdown()` still
runs, so its stored reply resolves with the handler's value; a message sent after it fails at the send with
`serviceStopped`, so there is no reply to wait for. The case passes by TERMINATING at all, and its exit code
says which road each took.
```maxon
service Slow
	var n as Integer

	static function create() returns Self
		return Self{n: 5}
	end 'create'

	export function value() returns Integer
		return self.n
	end 'value'
end 'Slow'

function main() returns ExitCode
	var stops = 0 as Integer
	let h = spawn Slow.create()
	let queued = try h.value() otherwise panic("a running service with room takes the send")
	h.handle.shutdown()
	let answer = await queued
	try await h.value() otherwise (e) 'second'
		match e 'w2'
			serviceStopped or
			cancelled then stops = stops + 1
		end 'w2'
	end 'second'
	let result = try (answer + stops) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
6
```

<!-- test: a-string-moves-in-and-a-fresh-string-comes-back -->
The reply carries a MANAGED value across green threads. It is sound for the reason the send's move is: the
handler's result is freshly minted in the handler's own frame, so the service gives up its only reference and
the awaiter takes it — one owner throughout, which is what a plain refcount requires.
```maxon
service Echo
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function say(s String) returns String
		return "[{s}]"
	end 'say'
end 'Echo'

function main() returns ExitCode
	let h = spawn Echo.create()
	let out = try await h.say("hi") otherwise 'gone'
		h.handle.shutdown()
		h.wait()
		return 9
	end 'gone'
	print("{out}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
[hi]
```

<!-- test: reply-discarded-is-dropped-clean -->
⭐ A reply-bearing message whose reply is discarded on purpose with `_ =` mints a cell nobody binds, so the promise
is dropped at statement end while the cell is still PENDING. The dropper may not free it — the replier is about to write into
it — so it adds the consumer ticket only, and the reply's own completion supplies the runner's half. The managed
result nobody took is released by whichever arrives second.
```maxon
service Echo
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function say(s String) returns String
		return "[{s}]"
	end 'say'
end 'Echo'

function main() returns ExitCode
	let h = spawn Echo.create()
	_ = try h.say("a") otherwise panic("a running service with room takes the send")
	_ = try h.say("b") otherwise panic("a running service with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```

<!-- test: pending-reply-dropped-then-answered -->
The dropped cell of the first send is still pending when the SECOND send's await parks `main` and the
service runs, so the replier writes into a cell its awaiter has already renounced. That is the ordering the
teardown rendezvous exists for, and freeing the cell at the drop is a clobbered green thread rather than a
leak.
```maxon
service Echo
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function say(s String) returns String
		return "[{s}]"
	end 'say'

	export function count() returns Integer
		return 5
	end 'count'
end 'Echo'

function main() returns ExitCode
	let h = spawn Echo.create()
	_ = try h.say("a") otherwise panic("a running service with room takes the send")
	let n = try await h.count() otherwise 0
	let result = try n as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
5
```

<!-- test: completed-reply-dropped-is-reclaimed -->
The other order: `p`'s first cell COMPLETES while `main` is parked on the middle await and the service runs
(its message is ahead in FIFO order), and only THEN is it dropped — by the RE-ARM on the next line. The drop
finds the runner ticket already there and reclaims; an arm that took a completed cell as merely queued would
strand the struct invisibly, because the green-thread count the exit gate reads has already been debited.
```maxon
service Echo
	var n as Integer

	static function create() returns Self
		return Self{n: 4}
	end 'create'

	export function count() returns Integer
		return self.n
	end 'count'
end 'Echo'

function main() returns ExitCode
	let h = spawn Echo.create()
	var p = try h.count() otherwise panic("a running service with room takes the send")
	let n = try await h.count() otherwise 0
	p.cancel()
	p = try h.count() otherwise panic("a running service with room takes the send")
	let m = await p
	let result = try (n + m) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
8
```

<!-- test: a-reply-completed-by-a-service-readies-a-waiting-coroutine -->
⭐⭐ **A REPLY COMPLETED ON ANOTHER GREEN THREAD WAKES THE COROUTINE THAT AWAITS IT.** `doubled` is a coroutine of
`main` that awaits a reply from `Inner`: the await parks the coroutine, `Inner` runs on its own stack, and the
reply that completes the cell readies the awaiter. A message body never waits, so the awaiter is `main`'s
coroutine and the service stays a leaf; the answer comes back through the coroutine's promise.
```maxon
service Inner
	var n as Integer

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function value() returns Integer
		return self.n
	end 'value'
end 'Inner'

function doubled(inner Inner.handle) returns Integer
	let v = try await inner.value() otherwise 0
	return try v * 2 otherwise panic("out of range")
end 'doubled'

function main() returns ExitCode
	let i = spawn Inner.create()
	let pending = async doubled(i)
	let v = await pending
	let result = try v as ExitCode otherwise panic("out of range")
	i.handle.shutdown()
	i.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
6
```

<!-- test: error.double-await-of-a-reply -->
Per-await linearity composes for free, because it keys on the promise's own identity rather than on what
produced it — a reply cell is a `Promise` like any other. Which is also why the refusal is the parser's
E3142 and not the linearity pass's E3100: the second `await` READS a name whose thread the first one
already handed back, and that is a use of a spent promise before it is a second await. See
`async-linearity.md`'s *Documentation* for the one statement of how the three codes divide this family.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let p = try h.total() otherwise panic("a running service with room takes the send")
	let a = await p
	let b = await p
	return try (a + b) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:18:16: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: error.plain-await-of-a-reply -->
Every send throws, whatever the message itself declares — so a plain `await` of a send is E3057 by construction.
Only the promise a send returns is awaited without `try`, when the handler cannot throw.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let n = await h.total()
	return try n as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3057: specs/services/error.plain-await-of-a-reply.maxon:16:18: throwing function requires try: 'total'
```

<!-- test: a-message-may-throw-a-payload-carrying-union -->
A message may throw a payload-carrying union: the reply's error word holds the union's box, so `Store.wipe` is accepted at the `spawn`, and the awaiting caller matches the error and reads its payload (`no` on stdout, exit 0). The send and the await are split, since a bare `try` handles one error type.
```maxon
union Trouble implements Error
	detail(text String)
end 'Trouble'

service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function wipe() returns Integer throws Trouble
		throw Trouble.detail("no")
	end 'wipe'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let p = try h.wipe() otherwise panic("a running service with room takes the send")
	try await p otherwise (e) 'failed'
		match e 'which'
			detail(text) then print(text)
		end 'which'
	end 'failed'
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
no
```
```exitcode
0
```

<!-- test: error.a-message-that-calls-a-helper-that-waits-for-a-service-s-end-is-refused-naming-it -->
`run` waits for nothing itself; the message names `ended`, which waits for the end of the service it started.
```maxon
typealias Tally = int(0 to 1000)

service Calc
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Tally)
		self.total = try self.total + n otherwise panic("out of range")
	end 'add'
end 'Calc'

function ended()
	let s = spawn Calc.create()
	s.handle.shutdown()
	s.wait()
end 'ended'

function relay()
	ended()
end 'relay'

service Boss
	static function create() returns Self
		return Self{}
	end 'create'

	export function run()
		relay()
	end 'run'
end 'Boss'

function main() returns ExitCode
	let b = spawn Boss.create()
	try b.run() otherwise ignore
	b.handle.shutdown()
	b.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/services/error.a-message-that-calls-a-helper-that-waits-for-a-service-s-end-is-refused-naming-it.maxon:31:2: the message 'run' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'ended', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: error.a-message-that-waits-through-a-helper-is-refused -->
A wait is transitive through ordinary functions: `A.ping` calls `relay`, which awaits a `B.handle`, so `A.ping`
may wait even though its own body names no `B` message.

⚠ The refusal is anchored at `A.ping` and its chain names `relay` and the line of the `await` — a message that
waits only through a helper has no await of its own to point at.
```maxon
function relay(b B.handle, peer A.handle) returns Integer
	return try await b.pong(peer.clone()) otherwise 0
end 'relay'

service A
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping(b B.handle, peer A.handle) returns Integer
		return relay(b, peer: peer)
	end 'ping'

	export function ack() returns Integer
		return 1
	end 'ack'
end 'A'

service B
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function pong(peer A.handle) returns Integer
		return try await peer.ack() otherwise 0
	end 'pong'
end 'B'

function main() returns ExitCode
	let a = spawn A.create()
	let b = spawn B.create()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3221: specs/services/error.a-message-that-waits-through-a-helper-is-refused.maxon:13:2: the message 'ping' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'relay', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/services/error.a-message-that-waits-through-a-helper-is-refused.maxon:29:2: the message 'pong' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: error.a-message-that-awaits-a-peer-of-its-own-type-is-refused -->
⚠ **A MESSAGE THAT AWAITS A PEER OF ITS OWN TYPE IS REFUSED LIKE ANY OTHER AWAIT, AND THIS IS THE ONE USERS WILL
HIT.** Two instances of the same service could not actually deadlock, but the refusal is a property of the message
body — it holds its own service while it waits — and not of which instance answers. The message says the
workaround: send the request with this service's handle and handle the reply in another message.
```maxon
service Worker
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ask(peer Worker.handle) returns Integer
		return try await peer.answer() otherwise 0
	end 'ask'

	export function answer() returns Integer
		return 1
	end 'answer'
end 'Worker'

function main() returns ExitCode
	let w = spawn Worker.create()
	_ = try w.ask(w.handle) otherwise panic("a running service with room takes the send")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3221: specs/services/error.a-message-that-awaits-a-peer-of-its-own-type-is-refused.maxon:9:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: error.a-message-with-two-awaits-is-refused-at-the-first -->
⛔⛔ **A MESSAGE WITH TWO AWAITS IS REFUSED, AND THE FIRST WAIT IS THE ONE IT NAMES.** `A.ping` awaits `B` and then
`C`. This case is `error.two-services-that-await-each-other-are-refused` with **one extra, unrelated `await`
appended**: a refusal that kept only whichever wait it saw LAST would name the innocent `C` await, and one that
looked only at the first would stop at the first. **Delete the `C` await and the case still refuses — which is
the point: it must refuse WITH it, at the earliest wait.**
```maxon
service A
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping(b B.handle, c C.handle) returns Integer
		let x = try await b.pong() otherwise 0
		let y = try await c.tick() otherwise 0
		return x + y
	end 'ping'

	export function ack() returns Integer
		return 1
	end 'ack'
end 'A'

service B
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function pong() returns Integer
		return try await spawnA().ack() otherwise 0
	end 'pong'
end 'B'

service C
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function tick() returns Integer
		return 2
	end 'tick'
end 'C'

function spawnA() returns A.handle
	let a2 = spawn A.create()
	return a2.handle
end 'spawnA'

function main() returns ExitCode
	let a = spawn A.create()
	let b = spawn B.create()
	let c = spawn C.create()
	_ = try a.ping(b, c: c) otherwise panic("a running service with room takes the send")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3221: specs/services/error.a-message-with-two-awaits-is-refused-at-the-first.maxon:9:2: the message 'ping' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/services/error.a-message-with-two-awaits-is-refused-at-the-first.maxon:27:2: the message 'pong' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: error.a-message-that-calls-a-waiting-closure-is-refused -->
⛔⛔ **A WAIT BEHIND A CLOSURE VALUE IS A WAIT, AND THE REFUSAL FOLLOWS THE CLOSURE'S BODY.** `A.kick` calls a
local function value, whose body is decided at the call site rather than at a callee's name; the closure awaits
`B.work`'s reply, so `kick` may wait while it holds `A`, and the chain names the closure and the `await` inside
it. `B.work` awaits `A.ack` directly and is refused too. No message of either service can wait, so a ring of
services awaiting each other is unrepresentable even behind an indirect call.
```maxon
typealias Integer = int(i64.min to i64.max)

service A
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function kick(peer B.handle, mine A.handle) returns Integer
		let through = function(p B.handle, m A.handle) gives (try await p.work(m.clone()) otherwise 0)
		return through(peer, mine)
	end 'kick'

	export function ack() returns Integer
		return 7
	end 'ack'
end 'A'

service B
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function work(back A.handle) returns Integer
		return try await back.ack() otherwise 0
	end 'work'
end 'B'

function main() returns ExitCode
	let a = spawn A.create()
	let b = spawn B.create()
	let v = try await a.kick(b.handle, mine: a.handle) otherwise 0
	let result = try v as ExitCode otherwise panic("out of range")
	b.handle.shutdown()
	b.wait()
	a.handle.shutdown()
	a.wait()
	return result
end 'main'
```
```maxoncstderr
error E3221: specs/services/error.a-message-that-calls-a-waiting-closure-is-refused.maxon:11:2: the message 'kick' may wait on another party while holding its own service: it calls what the check cannot see: a function value, an interface that does not require service or a method of a type parameter, which may wait on another party; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/services/error.a-message-that-calls-a-waiting-closure-is-refused.maxon:28:2: the message 'work' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-scheduler-deadlock-decides-the-same-at-four-processors -->
<!-- procs: 4 -->
⛔⛔ **THE HALF OF THE DEADLOCK RULE THAT IS A RUNTIME PROPERTY.** No message of a service waits, so the only
parked green thread a program can end up with is `main` or a coroutine of it, and a wait that nothing can end
is the scheduler's `checkdead` (Go's, at `mput`): the deadlock's fatal error on stderr, a blank line and the wait-for chain, a line for each green thread
that waits (`main awaits the stop of Idle`), and **exit 2**. The answer is a diagnosis rather than a hang: a wedged process tells you nothing and costs a 120 s
harness timeout; a 92 names the condition.

⭐⭐ **THE DETECTOR DECIDES UNDER `__sched_lock`, SO THE ANSWER IS THE SAME AT EVERY PROCESSOR COUNT.** `main`
waits for the end of a service that nothing shuts down while the other idle service keeps every other processor free
to go idle. The last machine to join the idle list runs `checkdead` in the same hold of the lock: no machine running,
no timer, child or read pending, and `main` not finished is the deadlock, exit 2, at once. `procs: 4` is what makes this
case take that decision on the fourth idle machine rather than the only one. (A wait on an array that holds no promise is
no such wait: `awaitAny` panics before it parks, `specs/await-any.md`.)
```maxon
typealias Integer = int(i64.min to i64.max)

service Idle
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function touch(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'touch'
end 'Idle'

function main() returns ExitCode
	let first = spawn Idle.create()
	let second = spawn Idle.create()
	try first.touch() otherwise panic("an open mailbox with room takes the send")
	try second.touch() otherwise panic("an open mailbox with room takes the send")
	second.wait()
	first.handle.shutdown()
	first.wait()
	return 0
end 'main'
```
```exitcode
2
```
```stderr
fatal error: all green threads are asleep - deadlock!

main awaits the stop of Idle
```

<!-- test: deep-chain-of-continuations-runs -->
Three services in a chain, each handing the work to the next. A message never waits for another service's reply,
so each one posts its request to the next with the handle it was given and answers at once; the replies the old
shape awaited arrive as messages to `Sink`, whose `awaitArrived` answers (`reply.later()`) to `main` once all three
have landed. Nothing in the chain can deadlock, because no service ever waits.

⚠ `A.value` forwards `last` and `sink` with a `.clone()`: a message PARAMETER arrives borrowed, and a send MOVES —
so the handle it forwards has to be one this frame owns. The originals are dropped with the messages, which is
what shuts `C` and `Sink` down once the chain has answered.
```maxon
typealias IntegerReply = Reply with Integer

typealias IntegerReplyArray = Array with IntegerReply

let arrivals = 3

service Sink
	var count as Integer
	var sum as Integer
	var waiting as IntegerReplyArray

	static function create() returns Self
		return Self{count: 0, sum: 0, waiting: IntegerReplyArray.create(0)}
	end 'create'

	export function add(mutates self, by Integer)
		self.count = try self.count + 1 otherwise panic("out of range")
		self.sum = try self.sum + by otherwise panic("out of range")
		self.settle()
	end 'add'

	export function awaitArrived(mutates self) returns Integer throws ReplyStopped
		let pending = reply.later()
		self.waiting.push(pending)
		self.settle()
		return
	end 'awaitArrived'

	function settle(mutates self)
		if self.count < arrivals then return
		let pending = try self.waiting.pop() otherwise return
		pending.answer(self.count)
	end 'settle'

	export function total() returns Integer
		return self.sum
	end 'total'
end 'Sink'

service C
	var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value(sink Sink.handle)
		try sink.add(self.n) otherwise panic("an open mailbox with room takes the send")
	end 'value'
end 'C'

service B
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function value(next C.handle, sink Sink.handle)
		try next.value(sink.clone()) otherwise panic("an open mailbox with room takes the send")
		try sink.add(10) otherwise panic("an open mailbox with room takes the send")
	end 'value'
end 'B'

service A
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function value(next B.handle, last C.handle, sink Sink.handle)
		try next.value(last.clone(), sink: sink.clone()) otherwise panic("an open mailbox with room takes the send")
		try sink.add(20) otherwise panic("an open mailbox with room takes the send")
	end 'value'
end 'A'

function main() returns ExitCode
	let sink = spawn Sink.create()
	let c = spawn C.create()
	let b = spawn B.create()
	let a = spawn A.create()
	try a.value(b, last: c, sink: sink.handle) otherwise panic("an open mailbox with room takes the send")
	_ = try await sink.awaitArrived() otherwise panic("the sink answers once all three have landed")
	let v = try await sink.total() otherwise 0
	let result = try v as ExitCode otherwise panic("out of range")
	a.handle.shutdown()
	a.wait()
	b.handle.shutdown()
	b.wait()
	c.handle.shutdown()
	c.wait()
	sink.handle.shutdown()
	sink.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
31
```

<!-- test: awaitany-returns-the-completed-index -->
⭐ **ONE WAITING PRIMITIVE COVERS SERVICE REPLIES, FILE IO AND SUBPROCESS DRAINS, AND THIS IS THE HALF THAT
MAKES IT TRUE.** A reply is an ordinary `Promise`, so it goes into an `Array with Promise with …`, which `Slots` takes
over, and the slots' `awaitAny()` selects over it exactly as it does over `async` spawns — no separate "channel select"
and no second waiting mechanism.

⚠ **THE STORAGE NAMES THE HANDLER'S OWN ERROR TYPE, AND NOTHING MORE.** The send's failure surfaces at the send,
before any promise exists, so a reply carries only what its handler throws. `Slow.value` throws nothing, so its
storage is `Promise with Integer`; a message that DOES throw adds its error as the second argument, as
`a-throwing-reply-stores-in-a-promise-naming-its-errors` below does.

⚠ The reply is awaited afterwards. `awaitAny` retires nothing, so the slots would otherwise die holding a
live reply cell — exit 75; see `specs/await-any.md`.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias ReplyPromise = Promise with Integer

typealias ReplyPromiseArray = Array with ReplyPromise
typealias ReplySlots = Slots with ReplyPromise

service Slow
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function value() returns Integer
		return 5
	end 'value'
end 'Slow'

function main() returns ExitCode
	let h = spawn Slow.create()
	var ps = ReplyPromiseArray.create(0)
	ps.push(try h.value() otherwise panic("a running service with room takes the send"))
	var slots = ReplySlots.from(ps)
	let ready = slots.awaitAny()
	let p = try slots.take(ready) otherwise panic("awaitAny named a slot that is in range")
	let v = await p
	let index = try ready as Integer otherwise panic("an index of one promise")
	h.handle.shutdown()
	h.wait()
	return try (index + v) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
5
```

<!-- test: a-throwing-reply-stores-in-a-promise-naming-its-errors -->
⭐ **A THROWING MESSAGE'S REPLY IS STORED UNDER THE HANDLER'S OWN ERROR.** A message that throws replies with
`Promise with (T, <what the message throws>)`, an ordinary declared type, because the send's failure surfaces at
the send and never in the promise. The storage road therefore binds only the handler's cases, and the
direct `try await` road adds the send's two beside them.
```maxon
enum MathError implements Error
	divideByZero
end 'MathError'

typealias Integer = int(i64.min to i64.max)

typealias DivideReply = Promise with (Integer, MathError)

typealias DivideReplyArray = Array with DivideReply
typealias DivideReplySlots = Slots with DivideReply

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function divide(n Integer, by Integer) returns Integer throws MathError
		if by == 0 'zero'
			throw MathError.divideByZero
		end 'zero'
		return try (n / by) otherwise 0
	end 'divide'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	var ps = DivideReplyArray.create(0)
	ps.push(try h.divide(10, by: 0) otherwise panic("a running service with room takes the send"))
	var slots = DivideReplySlots.from(ps)
	let p = try slots.take(0) otherwise panic("the reply was pushed into slot 0")
	var code = 0 as ExitCode
	try await p otherwise (e) 'oops'
		match e 'why'
			divideByZero then code = 71
		end 'why'
	end 'oops'
	h.handle.shutdown()
	h.wait()
	return code
end 'main'
```
```exitcode
71
```

<!-- test: a-reply-over-a-declared-type-stores-in-a-promise-naming-it -->
⭐ **A REPLY'S RESULT MAY BE A DECLARED TYPE, AND THE STORAGE TYPE THAT NAMES ONE IS THE SAME INSTANCE THE
SEND MINTS.** `Promise with (T, E)` is interned on its base and its ARGUMENTS, and a declared type reaches
the two roads under two different tags — `structRef` off the message's `returns` clause, `named` off the
type argument the author wrote — which mangle to one symbol. Interned as two, a program would be refused as
a duplicate definition of its own promise. Every `Promise with Integer` and `Promise with (Integer, …)` case above
is blind to it: a scalar argument carries no name, so it carries no second tag.
```maxon
typealias Integer = int(i64.min to i64.max)

type Tally
	export var n as Integer

	static function create(n Integer) returns Tally
		return Self{n: n}
	end 'create'
end 'Tally'

service Counter
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bumped(mutates self, by Integer) returns Tally
		self.count = try self.count + by otherwise panic("out of range")
		return Tally.create(self.count)
	end 'bumped'
end 'Counter'

typealias TallyReply = Promise with Tally

typealias TallyReplyArray = Array with TallyReply

function main() returns ExitCode
	let h = spawn Counter.create()
	var ps = TallyReplyArray.create(0)
	ps.push(try h.bumped(4) otherwise panic("a running service with room takes the send"))
	let p = ps.remove(0)
	let tally = await p
	let result = try tally.n as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'
```
```exitcode
4
```

<!-- test: error.a-stored-reply-that-names-the-wrong-errors-is-refused -->
`ReplyPromise` names `OtherError`, which is not the error `Calc.divide` throws; storing the reply under it
would make the awaiter decode the handler's flag as another enum: a silent wrong `match` arm rather than a
diagnostic. So the refusal stays at the STORE, where both the declared name and the message's own are still known.
```maxon
enum MathError implements Error
	divideByZero
end 'MathError'

enum OtherError implements Error
	unrelated
end 'OtherError'

typealias Integer = int(i64.min to i64.max)

typealias ReplyPromise = Promise with (Integer, OtherError)

typealias ReplyPromiseArray = Array with ReplyPromise

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function divide(n Integer, by Integer) returns Integer throws MathError
		if by == 0 'zero'
			throw MathError.divideByZero
		end 'zero'
		return try (n / by) otherwise 0
	end 'divide'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	var ps = ReplyPromiseArray.create(0)
	ps.push(try h.divide(10, by: 2) otherwise panic("a running service with room takes the send"))
	return 0
end 'main'
```
```maxoncstderr
error E3098: specs/services/error.a-stored-reply-that-names-the-wrong-errors-is-refused.maxon:34:5: a promise of 'Integer' throwing 'MathError' cannot be stored in 'ReplyPromise', which holds 'Integer' throwing 'OtherError'
```

<!-- test: a-stopped-service-stores-no-reply-and-its-send-fails-serviceStopped -->
⭐⭐ **A STORED REPLY NEVER CARRIES THE STOP.** A reply awaited out of an array is described by its STORAGE TYPE,
which names only what the handler throws; the failure of the send is read where the send is made. This shuts the
service down first, so the send fails with `serviceStopped` before any reply exists: the `if let` takes its
`else` road, nothing reaches the array, and the stop is counted at the send.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias ReplyPromise = Promise with Integer

typealias ReplyPromiseArray = Array with ReplyPromise

service Slow
	var n as Integer

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function value() returns Integer
		return self.n
	end 'value'
end 'Slow'

function main() returns ExitCode
	var stops = 0 as Integer
	let h = spawn Slow.create()
	h.handle.shutdown()
	var ps = ReplyPromiseArray.create(0)
	if let reply = try h.value() 'sent'
		ps.push(reply)
	end 'sent' else (e) 'gone'
		match e 'w'
			serviceStopped or
			cancelled then stops = stops + 1
		end 'w'
	end 'gone'
	let result = try (stops + ps.count() as Integer) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'
```
```exitcode
1
```

<!-- test: error.a-reply-stored-without-its-error-type-is-refused -->
A reply from a message that throws carries the handler's error, so a `Promise with T` storage would erase it and
leave a `try await` with nothing to bind `e` at. The refusal names the MESSAGE rather than *"this promise's
function"*: the promise belongs to the reply of `Slow.value`, whose `throws` clause is what the storage
must spell.
```maxon
enum SlowError implements Error
	tooSlow
end 'SlowError'

typealias Integer = int(i64.min to i64.max)

typealias BarePromise = Promise with Integer

typealias BarePromiseArray = Array with BarePromise

service Slow
	var n as Integer

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function value() returns Integer throws SlowError
		if self.n > 9 'slow'
			throw SlowError.tooSlow
		end 'slow'
		return self.n
	end 'value'
end 'Slow'

function main() returns ExitCode
	let h = spawn Slow.create()
	var ps = BarePromiseArray.create(0)
	ps.push(try h.value() otherwise panic("a running service with room takes the send"))
	return 0
end 'main'
```
```maxoncstderr
error E3098: specs/services/error.a-reply-stored-without-its-error-type-is-refused.maxon:30:5: a promise of 'Integer' throwing 'SlowError' cannot be stored in 'BarePromise', which holds 'Integer'
```

<!-- test: a-generic-service-is-supported -->
A generic type may be spawned, and ONE companion pair serves every instantiation of it. A `T`-typed message
payload is an opaque 8-byte slot carrying the layout descriptor, which is the same dictionary-passing model
every generic body in the compiler already compiles under — the companions never needed to be monomorphic, only the
LAYOUTS do.

```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create(1)
	let v = (try await h.peek() otherwise 0) as FullRangeInt
	let result = v as ExitCode
	h.handle.shutdown()
	h.wait()
	return result
end 'main'
```
```exitcode
1
```

<!-- test: a-generic-service-is-instantiated-from-a-generic-function-result -->
The factory's argument is the result of a generic function call, whose type is known only once that
function's instance is: the spawn reads the instantiation off it all the same.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

function same(x T) uses T returns T where T implements Copyable
	return x.clone()
end 'same'

function main() returns ExitCode
	let h = spawn Box.create(same(1 as Whole))
	let v = try await h.peek() otherwise 0
	let result = try v as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Whole = int(i64.min to i64.max)
```
```exitcode
1
```

<!-- test: error.a-generic-service-argument-from-an-undefined-call-is-the-only-report -->
An argument whose type nothing knows fixes no instantiation, and it has already been refused at its own
call, so the spawn reports nothing.
```maxon
type Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create(nowhere(1 as Whole))
	return 0
end 'main'

typealias Whole = int(i64.min to i64.max)
```
```maxoncstderr
error E3004: <fragment>:15:27: call to undefined function 'nowhere'
```

<!-- test: two-instantiations-of-one-generic-service-coexist -->
TWO instantiations of one generic service in one program, under one `Box.request` and one `Box.handle`.
Nothing about a companion names a type argument, so this is the case that would break first if the payload
slot were typed rather than opaque — and it is the reason a per-instantiation companion pair is not needed.
`Small` and `Large` are two TYPES over two ranges, so the two spawns are two `GenericInstanceId`s.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

typealias Small = int(0 to 100)

typealias Large = int(0 to 100000)

function main() returns ExitCode
	let a = spawn Box.create(7 as Small)
	let b = spawn Box.create(35 as Large)
	let x = try await a.peek() otherwise 0
	let y = try await b.peek() otherwise 0
	let result = try (x as Integer + y as Integer) as ExitCode otherwise panic("x as Integer + y as Integer is not an exit code")
	b.handle.shutdown()
	b.wait()
	a.handle.shutdown()
	a.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```

<!-- test: a-generic-reply-that-is-the-services-own-string-state-crosses -->
The reply IS the state, at a type the body cannot see: one body serves every instantiation. With `T` a `String`,
the caller and the service's own green thread each hold a counted reference to one string record, which is
correct because the String's box counts its owners.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create("ok")
	let s = try await h.peek() otherwise ""
	let result = try s.byteLength() as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'
```
```exitcode
2
```

<!-- test: a-generic-reply-of-a-fresh-container-over-a-managed-record-crosses -->
The control for the rule above: a container the handler MINTS is not the state, and its graph is walkable
once `T` is an `Item`. The handler's `return` defers on a type an instantiation still fixes, and the `spawn`
walks the substitution and accepts it.
```maxon
typealias Count = int(0 to 255)

type Item
	export var label as String

	static function create(consumes label String) returns Self
		return Self{label: label}
	end 'create'
end 'Item'

service Box uses T
	export typealias Items = List with T
	var seen as Count

	static function create(consumes first T) returns Self where T implements Droppable
		var held = Items.create()
		held.append(first)
		return Self{seen: try held.count() as Count otherwise panic("out of range")}
	end 'create'

	export function all(mutates self) returns Items
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return Items.create()
	end 'all'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create(Item.create("a label long enough to be a heap string"))
	let items = try await h.all() otherwise panic("the box is running")
	h.handle.shutdown()
	h.wait()
	return try items.count() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: error.an-inner-alias-of-the-type-parameter-is-refused-at-its-declaration -->
An alias of the type parameter is refused where it is WRITTEN, which is what lets the reply rule ask about a
bare `T` and nothing else: no message can reach the state through a second spelling of `T`.
```maxon
service Box uses T
	export typealias Item = T
	var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	export function peek() returns Item
		return self.item
	end 'peek'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create("a label long enough to be a heap string")
	let s = try await h.peek() otherwise panic("the box is running")
	return s.byteLength() as ExitCode
end 'main'
```
```maxoncstderr
error E2015: specs/services/error.an-inner-alias-of-the-type-parameter-is-refused-at-its-declaration.maxon:3:26: Unsupported: a typealias over 'identifier' (a typealias names `int(low to high)`, `float(low to high)`, `bits(n)`, `function(...)`, a tuple `(A, B)` or a generic instance `Base with …`): write 'T' itself where 'Box.Item' is used
```

<!-- test: a-generic-service-handle-reaches-a-parameter-through-its-spelling -->
`spawn` hands back a handle at the INSTANTIATION (`Box.handle with Small`), and a `typealias` over that is
what carries it anywhere else — the companion is a generic instance like any other, so it is spelled the way
`Array with Byte` is. ⚠ There is no INLINE spelling here or anywhere: `function f(xs Array with Whole)` is
E2010 for every generic in the language, so the alias is not a service quirk.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

typealias SmallBoxHandle = Box.handle with Small

function readIt(h SmallBoxHandle) returns Whole
	let n = try await h.peek() otherwise 0
	return n as Whole
end 'readIt'

function main() returns ExitCode
	let h = spawn Box.create(4 as Small)
	let result = try readIt(h) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Small = int(0 to 100)

typealias Whole = int(i64.min to i64.max)
```
```exitcode
4
```

<!-- test: a-generic-service-handle-lives-in-a-struct-field -->
A handle in a FIELD, which co-owns it. ⭐ **A generic handle is `genericInstance`-tagged, not
`structRef`-tagged after its companion's name**, and a retain router that reads it as the latter lets a
co-owning store fall through to `__mm_incref` — which steps the box while the release still steps a
`handles` share, a `refs` share AND the box. The mailbox handle count then reaches zero under a live handle,
the service drains, and the next send fails with `serviceStopped`. **Exit 0 is the failure here**, not a crash.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

typealias SmallBoxHandle = Box.handle with Small

type Holder
	var h as SmallBoxHandle

	static function create(h SmallBoxHandle) returns Self
		return Self{h: h.clone()}
	end 'create'

	function ask() returns Whole
		let n = try await self.h.peek() otherwise 0
		return n as Whole
	end 'ask'
end 'Holder'

function main() returns ExitCode
	let box = spawn Box.create(5 as Small)
	let holder = Holder.create(box.handle)
	let result = try holder.ask() as ExitCode otherwise panic("out of range")
	box.handle.shutdown()
	box.wait()
	return result
end 'main'

typealias Small = int(0 to 100)

typealias Whole = int(i64.min to i64.max)
```
```exitcode
5
```

<!-- test: a-generic-service-handle-lives-in-an-array -->
The third road the spelling opens, and the one that proves the element type survives a container: `Array with
SmallBoxHandle` holds a real 8-byte handle box, and `get` hands back something a `T`-replying message can
still be sent through.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

typealias SmallBoxHandle = Box.handle with Small

typealias HandleArray = Array with SmallBoxHandle

function main() returns ExitCode
	var hs = HandleArray.create(0)
	let box = spawn Box.create(6 as Small)
	hs.push(box.handle)
	let h = hs.get(0)
	let s = try await h.peek() otherwise 0
	box.handle.shutdown()
	box.wait()
	return s as ExitCode
end 'main'

typealias Small = int(0 to 100)
```
```exitcode
6
```

<!-- test: error.a-type-parameter-reply-through-a-bare-handle-slot-is-refused -->
A slot typed at the bare `Box.handle` names no instantiation, so a message that replies at `T` through it would have no type to reply with. A generic type is named with its arguments where it is written, so the slot is refused there (E2056); `Box.handle with Small` is the spelling that carries the reply's type.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

typealias StringBoxHandle = Box.handle with String

function readIt(h Box.handle) returns Whole
	let s = try await h.peek() otherwise 0
	return s as Whole
end 'readIt'

function main() returns ExitCode
	let h = spawn Box.create(1)
	return 0
end 'main'

typealias Whole = int(i64.min to i64.max)
```
```maxoncstderr
error E2056: specs/services/error.a-type-parameter-reply-through-a-bare-handle-slot-is-refused.maxon:16:19: 'Box.handle' declares 1 type parameter(s) and is given 0: write 'Box.handle with T'
```

<!-- test: a-generic-handle-is-an-opaque-element-of-another-generic -->
⭐⭐ **THE RED GATE FOR THE FOURTH DECIDER.** A handle reaches a shared generic body as an OPAQUE element
here, so its retain is chosen from the layout descriptor's `retainFunc` rather than from the value's tag — a
fourth road, and one only the handle's `with` spelling opens. With the protocol classifier blind to a
service handle, the element is retained through `__mm_retain`, which steps the box, while the release still
steps a `handles` share, a `refs` share AND the box; the mailbox handle count reaches zero under a live
handle, the service drains, and the SECOND ask fails with `serviceStopped`. **This case answers 6, and 3 under that
sabotage**, with a concrete-typed field unchanged in both directions as the control.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

typealias SmallBoxHandle = Box.handle with Small

type Cell uses E
	var slot as E

	static function create(slot E) returns Self where E implements Copyable
		return Self{slot: slot.clone()}
	end 'create'

	function grab() returns E where E implements Copyable
		return self.slot.clone()
	end 'grab'
end 'Cell'

typealias HandleCell = Cell with SmallBoxHandle

function main() returns ExitCode
	let box = spawn Box.create(3 as Small)
	let c = HandleCell.create(box.handle)
	let first = c.grab()
	let a = try await first.peek() otherwise 0
	let second = c.grab()
	let b = try await second.peek() otherwise 0
	let result = (a + b) as ExitCode
	box.handle.shutdown()
	box.wait()
	return result
end 'main'

typealias Small = int(0 to 100)
```
```exitcode
6
```

<!-- test: a-monomorphic-handle-is-co-owned-in-a-struct-field -->
⚠ **NOT A GENERIC PROGRAM, AND THAT IS THE POINT.** `a-generic-service-handle-lives-in-a-struct-field`
above pins the generic road; the monomorphic road into the same co-owning store is this case's. The field
co-owns the handle box through a plain `__mm_incref`, so a program whose ONLY incref comes from a handle
retain must still install `__mm_incref`. Nothing here allocates but the handle, which is what makes the
case discriminating.
```maxon
service Calc
	var count as Whole

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self) returns Whole
		self.count = try self.count + 1 otherwise panic("out of range")
		return self.count
	end 'bump'
end 'Calc'

type Holder
	var h as Calc.handle

	static function create(h Calc.handle) returns Self
		return Self{h: h.clone()}
	end 'create'

	function ask() returns Whole
		return try await self.h.bump() otherwise 0
	end 'ask'
end 'Holder'

function main() returns ExitCode
	let calc = spawn Calc.create()
	let holder = Holder.create(calc.handle)
	let a = holder.ask()
	let b = holder.ask()
	let result = try (a + b) as ExitCode otherwise panic("out of range")
	calc.handle.shutdown()
	calc.wait()
	return result
end 'main'

typealias Whole = int(i64.min to i64.max)
```
```exitcode
3
```

<!-- test: a-generic-reply-at-a-float-reaches-its-awaiter -->
A reply declared at a type parameter is judged where an instantiation fixes the parameter, so that reply is fixed only
by the `spawn`. `float` is what it fixes here, and a float travels in the reply cell like any other value: the awaiter
reads the 1.5 the service holds.
```maxon
service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create(1.5 as Real)
	let got = try await h.peek() otherwise 0.0 as Real
	print("{got}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Real = float(f64.min to f64.max)
```
```exitcode
0
```
```stdout
1.5
```

<!-- test: error.awaiting-shutdown-is-refused -->
`shutdown` carries no reply, so there is nothing for a `try await` to resolve — the same answer a void
MESSAGE gets one rule over (`error.void-message-sent-for-its-value`). It is the handle's own method rather than
a message of the service, so it is refused where its value is wanted instead of being looked up on the message
roster, where it is not.
```maxon
service Calc
	var count as Whole

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function bump(mutates self) returns Whole
		self.count = try self.count + 1 otherwise panic("out of range")
		return self.count
	end 'bump'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let n = try await h.bump() otherwise 0
	try await h.shutdown() otherwise return 1 as ExitCode
	return n as ExitCode
end 'main'

typealias Whole = int(i64.min to i64.max)
```
```maxoncstderr
error E2015: <fragment>:18:14: Unsupported: the value of `Calc.shutdown()` — `shutdown` is the HANDLE's own method and not a message of `Calc`, so no declaration says what it hands back and an expression has nothing to bind. Write `<handle>.shutdown()` as a statement: it closes the mailbox once everything already queued has run, and dropping the last handle does the same
```

<!-- test: a-spawn-inside-a-generic-body-over-an-inferred-instance -->
⭐ **THE OTHER HALF OF `error.a-spawn-inside-a-generic-body-is-refused`, AND THE HALF THAT MUST WORK.** That
case refuses a `spawn` whose type arguments fix to the enclosing declaration's own type parameters, which
name no layout. Here they fix to a CONCRETE type, so there is nothing to refuse and the service is ordinary.
⚠ **The instantiation is INFERRED** (`Outer.create(1 as Whole)`) rather than spelled by a `typealias`, and
that is the whole discrimination: the same program with `typealias WholeOuter = Outer with Whole` takes a
different road, and so does this one without the `spawn`. It takes both to reach `forwardCallerLayout`'s
*"caller 'main' has no layout descriptor to forward to 'Outer.go'"* panic, which the parser's transitive
reservation makes unreachable.
```maxon
typealias Whole = int(i64.min to i64.max)

service Calc
	var n as Whole

	static function create(n Whole) returns Self
		return Self{n: n}
	end 'create'

	export function peek() returns Whole
		return self.n
	end 'peek'
end 'Calc'

type Outer uses U
	var seed as U

	static function create(seed U) returns Self where U implements Copyable
		return Self{seed: seed.clone()}
	end 'create'

	function go() returns Whole
		let h = spawn Calc.create(3)
		let result = try await h.peek() otherwise 0
		h.handle.shutdown()
		h.wait()
		return result
	end 'go'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create(1 as Whole)
	return try o.go() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: error.a-spawn-inside-a-generic-body-whose-factory-fixes-nothing-is-refused -->
The enclosing factory fixes **nothing at all**, so `Outer` would stand at its bare base and `main` would have no descriptor to forward. The call is refused where it is written (E3162), before the body that spawns `Calc` is lowered, so no descriptor slot is reserved that no call site could fill.
```maxon
typealias Whole = int(i64.min to i64.max)

service Calc
	var n as Whole

	static function create(n Whole) returns Self
		return Self{n: n}
	end 'create'

	export function peek() returns Whole
		return self.n
	end 'peek'
end 'Calc'

type Outer uses U
	export var seed as Whole

	static function create() returns Self
		return Self{seed: 4}
	end 'create'

	function go() returns Whole
		let h = spawn Calc.create(3)
		return try await h.peek() otherwise 0
	end 'go'
end 'Outer'

function main() returns ExitCode
	let o = Outer.create()
	return o.go() as ExitCode
end 'main'
```
```maxoncstderr
error E3162: <fragment>:30:16: the type argument 'U' of '(Outer with U).create' is fixed neither by the arguments nor by where the result goes: pass an argument whose type names it, use the result where its type is declared (a return, an argument, an assignment), or call it through a typealias of the instance
```

<!-- test: error.a-spawn-whose-factory-returns-another-type-is-refused -->
`create` returns an `Other`: it does not start a service, and the spawn is refused at the call.
```maxon
public typealias Whole = int(i64.min to i64.max)

type Other
	export var m as Whole

	static function make(m Whole) returns Self
		return Self{m: m}
	end 'make'
end 'Other'

service Counter
	export var n as Whole

	static function create(seed Whole) returns Other
		return Other.make(seed)
	end 'create'

	static function createStepped(seed Whole, step Whole) returns Self
		return Self{n: try seed + step otherwise panic("out of range")}
	end 'createStepped'

	export function peek() returns Whole
		return self.n
	end 'peek'
end 'Counter'

function main() returns ExitCode
	let h = spawn Counter.create(40)
	let total = try await h.peek() otherwise 0
	return total as ExitCode
end 'main'
```
```maxoncstderr
error E3134: specs/services/error.a-spawn-whose-factory-returns-another-type-is-refused.maxon:29:10: `spawn` starts a `service` through a static factory of the service that returns it, as 'spawn Calc.create()'; 'Counter.create(40)' is not one
```

<!-- test: error.a-field-of-self-pushed-into-another-field-container-is-refused -->
`stash` pushes `self.current` into `self.queue`, so the queue and the field would both own one `Job`: a field of `self` is borrowed while the method runs, and moving it into a container is refused, so the record a later `take` pops can never still be named by `current`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Job
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

typealias Jobs = Array with Job

type Holder
	var queue as Jobs
	var current as Job

	static function create() returns Self
		return Self{queue: Jobs.create(0), current: Job.create(1)}
	end 'create'

	function stash(mutates self)
		self.queue.push(self.current)
	end 'stash'

	function take(mutates self) returns Job
		return try self.queue.pop() otherwise panic("empty")
	end 'take'
end 'Holder'

service Worker
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function run(mutates self, consumes j Job) returns Integer
		let ownedJ = j
		self.total = try self.total + ownedJ.n otherwise panic("out of range")
		return self.total
	end 'run'
end 'Worker'

function main() returns ExitCode
	var h = Holder.create()
	h.stash()
	let j = h.take()
	let worker = spawn Worker.create()
	let total = try await worker.run(j) otherwise panic("running")
	worker.handle.shutdown()
	worker.wait()
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:23:24: 'self.current' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'self.current.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-parameter-pushed-into-a-generic-stack-is-refused -->
The `push` of a generic `Stack` stores its plain parameter `v` in an array field, which is refused where `push` is written, so the `Job` that `current` names can never also sit in a stack that a later `pop` hands to a service.
```maxon
typealias Integer = int(i64.min to i64.max)

type Job
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

type Stack uses T
	typealias Items = Array with T
	var items as Items

	static function create() returns Self
		return Self{items: Items.create(0)}
	end 'create'

	function push(mutates self, v T)
		self.items.push(v)
	end 'push'

	function pop(mutates self) returns T
		return try self.items.pop() otherwise panic("empty")
	end 'pop'
end 'Stack'

typealias JobStack = Stack with Job

service Worker
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function run(mutates self, consumes j Job) returns Integer
		let ownedJ = j
		self.total = try self.total + ownedJ.n otherwise panic("out of range")
		return self.total
	end 'run'
end 'Worker'

function main() returns ExitCode
	var current = Job.create(1)
	var s = JobStack.create()
	s.push(current)
	let j = s.pop()
	let worker = spawn Worker.create()
	let total = try await worker.run(j) otherwise panic("running")
	worker.handle.shutdown()
	worker.wait()
	return try (total + current.n) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:19: 'v' is borrowed, not owned, so it cannot be moved into parameter 'value'; use 'v.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-borrowed-string-parameter-is-copied-into-the-send -->
⭐⭐ **A BORROWED `String` PARAMETER IS COPIED INTO THE SEND.** `buf` arrived as a borrowed parameter and the
caller still holds it. A `String` is a value type, so the send hands the service a COPY and `buf` stays
readable afterwards: the service owns its own record and the caller's is untouched, with no `.clone()`
written. A borrowed struct parameter that nothing writes is shared instead
(`a-borrowed-parameter-nothing-writes-is-shared-with-the-service`).

⚠ A bare LITERAL is promoted the same way (`a-string-argument-moves-into-the-service`'s third send), and a
`String` the frame built itself is MOVED, as before; the copy is only for a `String` this frame does not own.
```maxon
service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, s String) returns Integer
		self.n = try self.n + 1 otherwise panic("out of range")
		return s.byteLength() as Integer
	end 'keep'
end 'Store'

function forward(h Store.handle, buf String) returns Integer
	let kept = try await h.keep(buf.clone()) otherwise 0
	return try kept + (buf.byteLength() as Integer) otherwise panic("out of range")
end 'forward'

function main() returns ExitCode
	let h = spawn Store.create()
	let total = forward(h, buf: "hello")
	print("{total}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
10
```

<!-- test: a-borrowed-parameter-may-be-sent-as-a-clone -->
⚠ **NOTHING IN THIS CASE MAY REST ON WHICH GREEN THREAD REACHES `stdout` FIRST.** Its subject is OWNERSHIP,
so `main` is the only writer and the awaited `report` is what puts the service's `keep` before the line that
reads it back — a CAUSAL order rather than a timed one.

⭐⭐ **A `.clone()` IS A FRESH STRING, BECAUSE THE FRESH-RETURN CLAIM CLOSES OVER A HOP.** `String.clone`'s body is `return sliceBytes(…)` — a call to a function that IS fresh by
`Parser.noteFreshReturnShape`'s record-literal criterion — and `ProgramSignatures.closeFreshReturnForwards`
carries the claim that one frame out, so `h.keep(buf.clone())` and `let c = buf.clone()` + `h.keep(c)` both
send a String nothing else names.

⚠ **WHAT MAKES THE HOP SOUND IS THAT THE FORWARDING FRAME BINDS NOTHING.** `return f(…)` with the call
ending the line has no statement between the callee's hand-off and its own, so the reference it passes on is
the one it received and nobody else names it — the identical argument the record-literal criterion rests on,
one frame out. A body that BINDS what it returns has statements between the construction and the hand-off,
so it is fresh only when every use of the local is one that cannot take a second reference (the
`a-reply-a-sibling-builds-in-a-local` cases at the end of this file).
```maxon
service Store
	var n as Integer
	var last as String

	static function create() returns Self
		return Self{n: 0, last: ""}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + 1 otherwise panic("out of range")
		self.last = s.clone()
	end 'keep'

	export function report() returns String
		return "kept {self.last} ({self.n})"
	end 'report'
end 'Store'

function forward(h Store.handle, buf String)
	try h.keep(buf.clone()) otherwise panic("a running service with room takes the send")
end 'forward'

function main() returns ExitCode
	let h = spawn Store.create()
	let s = "hello"
	forward(h, buf: s)
	let kept = try await h.report() otherwise panic("the service holds the value and must answer for it")
	print("caller still has {s}\n")
	print("{kept}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
caller still has hello
kept hello (1)
```

<!-- test: a-static-factory-forwarding-to-its-sibling-static-sends-a-fresh-record -->
A bare call inside a type body names the type's own member first, so `create`'s `return build()` hands back the
record `build` constructs — a fresh record the send moves into the service.
```maxon
type Payload
	var n as Integer

	static function build() returns Self
		return Self{n: 7}
	end 'build'

	static function create() returns Self
		return build()
	end 'create'

	function count() returns Integer
		return n
	end 'count'
end 'Payload'

service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function keep(mutates self, consumes p Payload)
		self.n = try self.n + p.count() otherwise panic("out of range")
	end 'keep'

	export function total() returns Integer
		return n
	end 'total'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	try h.keep(Payload.create()) otherwise panic("a running service with room takes the send")
	let total = try await h.total() otherwise panic("the service answers")
	let result = try total as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: a-borrowed-parameter-may-be-sent-as-a-fresh-interpolation -->
⚠ **NOTHING IN THIS CASE MAY REST ON WHICH GREEN THREAD REACHES `stdout` FIRST.** Its subject is OWNERSHIP,
so `main` is the only writer and the awaited `report` is what puts the service's `keep` before the line that
reads it back — a CAUSAL order rather than a timed one.

⭐⭐ **THE CURE THE TWO REFUSALS ABOVE NAME, AND THE CASE THAT SAYS IT IS REACHABLE.** A refusal that teaches
a spelling the next diagnostic also refuses leaves an author with nothing to write, which is what a rule
without this case would be. An interpolation ALLOCATES: the record it builds is this frame's, nothing else
can name it, and the send moves it — so `buf` stays readable in the caller and the service owns a record of
its own.

⚠ **THE OTHER CURE IS `.clone()`, AND THE TWO ARE NOT INTERCHANGEABLE**: a clone needs the type to have
one, building at the send needs nothing. `a-borrowed-parameter-may-be-sent-as-a-clone` is that program.

⛔⛔ **`.clone()` WORKS AT A SEND BECAUSE THE FRESH-RETURN CLAIM CLOSES ONE HOP.** `String.clone`'s body
is `return sliceBytes(…)`: a call to a function that IS fresh by `noteFreshReturnShape`'s criterion, ONE HOP
away. `ProgramSignatures.closeFreshReturnForwards` is that hop.
```maxon
service Store
	var n as Integer
	var last as String

	static function create() returns Self
		return Self{n: 0, last: ""}
	end 'create'

	export function keep(mutates self, s String)
		self.n = try self.n + 1 otherwise panic("out of range")
		self.last = s.clone()
	end 'keep'

	export function report() returns String
		return "kept {self.last} ({self.n})"
	end 'report'
end 'Store'

function forward(h Store.handle, buf String)
	try h.keep("{buf}") otherwise panic("a running service with room takes the send")
end 'forward'

function main() returns ExitCode
	let h = spawn Store.create()
	let s = "hello"
	forward(h, buf: s)
	let kept = try await h.report() otherwise panic("the service holds the value and must answer for it")
	print("caller still has {s}\n")
	print("{kept}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
caller still has hello
kept hello (1)
```

<!-- test: error.use-after-await-of-a-reply -->
⭐⭐ **A REPLY IS A PROMISE, SO IT IS MOVE-ONLY TOO.** A reply cell is minted at the interned
`Promise with (T[, E])`, as a spawn's promise is. Minted as a bare `ValueTypeTag.integer` word instead,
`requireBindingLive`'s scalar early-return would swallow the consume poison entirely: this program would
compile and exit **8** — `isComplete()` answering `true` off a reclaimed cell.

⚠ **ITS SPAWN TWIN IS E3102 TOO**: the same five lines over `async makeValue()` are refused, and over
`h.total()` they must be refused alike. Linearity (E3100)
cannot stand in for it — a bare rebind consumes nothing, so there is no second consume for that pass to
find.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let p = try h.total() otherwise panic("a running service with room takes the send")
	let a = await p
	let b = p
	let done = 1 if b.isComplete() else 0
	return try (a + done) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3142: <fragment>:18:10: this promise was already consumed by an earlier 'await': a promise owns a green thread, and a green thread has exactly one owner — the consume reclaims the thread's struct, so a later use of any name that spells it reads memory the scheduler has taken back. An alias names the same thread. Re-arm the binding from a fresh `async` spawn to use the name again
```

<!-- test: error.return-a-reply-as-its-result-type -->
A reply is not its result. `grab` is declared `returns Integer` and returns `h.total()`, which is the reply —
the value that will eventually produce an `Integer`, not an `Integer`. An untyped cell word would let this
compile and print the green thread's raw cell address (a different number on every run), which is the wrong
answer this pins against.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function grab(h Calc.handle) returns Integer
	return h.total()
end 'grab'

function main() returns ExitCode
	let h = spawn Calc.create()
	print("grabbed {grab(h)}")
	return 0
end 'main'

public typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: specs/services/error.return-a-reply-as-its-result-type.maxon:15:2: Cannot return 'Promise with Integer' from function declared to return 'Integer'
```

<!-- test: error.arithmetic-on-a-reply -->
A reply is not a number, so it has no arithmetic. On an untyped cell word, `p + 1` would be pointer
arithmetic on a green-thread cell address.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let p = try h.total() otherwise panic("a running service with room takes the send")
	let bumped = p + 1
	print("bumped {bumped}")
	return (await p) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E2004: specs/services/error.arithmetic-on-a-reply.maxon:17:17: Cannot operate on Promise with Integer and int
```

<!-- test: error.a-reply-in-an-integer-parameter -->
An `Integer` parameter does not take a reply. The cure is to `await` it and pass the RESULT — which is also
the only spelling that keeps the cell's one owner intact. A reply renders as a `Promise` instance over its result.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function takesInt(n Integer) returns Integer
	return n
end 'takesInt'

function main() returns ExitCode
	let h = spawn Calc.create()
	return takesInt(try h.total() otherwise panic("a running service with room takes the send")) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3005: specs/services/error.a-reply-in-an-integer-parameter.maxon:20:9: argument type mismatch for 'n': expected 'Integer', got 'Promise with Integer'
```

<!-- test: error.clone-a-reply -->
⭐ The one that would be a double-reclaim rather than merely a wrong type. A reply cell is the two-party
teardown rendezvous between the awaiter and the service loop, and exactly one owner may arrive at it; a
`p.clone()` would hand back a second copy of the cell word, with nothing to say which of the two owned it.
`Promise` declares no `clone`, and synthesizing one is refused at the receiver.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let p = try h.total() otherwise panic("a running service with room takes the send")
	let copy = p.clone()
	print("copied {copy.isComplete()}")
	return (await p) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3141: specs/services/error.clone-a-reply.maxon:17:15: a promise cannot be borrowed through 'clone': it owns a green thread, and a green thread has exactly one owner — so reading one out of the thing that holds it MOVES it. `Promise with Integer` is or holds a promise, and a promise owns a green thread that exactly one owner may reclaim — so a copy would give two of them one thread. `await` the promise and copy a value holding its RESULT
```

<!-- test: a-reply-inner-compiles-in-the-library-tier -->
<!-- tier: stdlib -->
A reply's `.inner` is library-tier surface: `promise-typing.md:promise-typing.error.inner-is-library-tier`
is this program refused in the user tier. A library-tier source reads it as the reply → `int` conversion. It peeks at the cell word without consuming
the reply, so the `await` that follows still reclaims it and the program still balances to zero.
```maxon
service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let p = try h.total() otherwise panic("a running service with room takes the send")
	let named = p.inner > 0
	print("names a thread {named}")
	let result = try (await p) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```
```stdout
names a thread true
```

<!-- test: a-handler-that-awaits-its-coroutine-before-it-returns-leaves-nothing-in-flight -->
<!-- procs: 4 -->
A handler may start a coroutine and yield to it, as long as it `await`s the coroutine before it returns: the result goes
in the state and nothing in flight outlives the message. The service may be shut down with the coroutine long done, and the
process ends cleanly (exit 0 also says no coroutine record was lost).
```maxon
typealias Integer = int(i64.min to i64.max)

function work(n Integer) returns Integer
	sleep(1)
	return try n * 2 otherwise panic("out of range")
end 'work'

service Worker
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, v Integer) returns Integer
		let p = async work(v)
		Scheduler.yield()
		self.total = try self.total + (await p) otherwise panic("out of range")
		return self.total
	end 'add'
end 'Worker'

function main() returns ExitCode
	let w = spawn Worker.create()
	var last = 0 as Integer
	for round in 1 to 4 'rounds'
		last = try await w.add(round) otherwise 0
	end 'rounds'
	print("total={last}\n")
	w.handle.shutdown()
	w.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
total=20
```

<!-- test: an-idle-service-holds-no-green-thread -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐⭐ **A SERVICE WITH NOTHING QUEUED OWNS NO GREEN THREAD.** A hundred services are spawned one after another, each answers
one reply, and every handle is kept alive. A service whose queue is empty is parked nowhere: the green thread that took its
last message has ended and its record is back on a free list, so the next service's turn reuses it. At one processor with
preemption off the scheduler's arena carves one fixed chunk of records, however many services exist: one service and two
hundred carve the same number. A service that kept a thread parked for its next message would carve one record each on top
of that chunk, so a hundred services would carve more than a hundred.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias ProbeHandles = Array with Probe.owner

let services = 100

let carveBound = 64

service Probe
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	export function value() returns Integer
		return self.n
	end 'value'
end 'Probe'

function main() returns ExitCode
	var handles = ProbeHandles.create(0)
	var total = 0 as Integer
	for i in 0 upto services 'eachService'
		let h = spawn Probe.create(i)
		total = try total + (try await h.value() otherwise 0) otherwise panic("out of range")
		handles.push(h)
	end 'eachService'
	let carved = try Scheduler.counters().threadRecordsCarved as Integer otherwise panic("out of range")
	print("total={total} idleServicesHoldNoThread={carved < carveBound}\n")
	for probe in handles.drain() 'handlesDrained'
		probe.handle.shutdown()
		probe.wait()
	end 'handlesDrained'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
total=4950 idleServicesHoldNoThread=true
```

<!-- test: error.a-promise-held-by-what-a-closure-in-service-state-captures-is-refused -->
A closure in the state would own an array that holds the promise of a coroutine the factory started. The state's type names no `Promise`, so nothing would refuse it there, and the state is dropped by the runner that finishes the service, a green thread that does not hold the coroutine's strand. The capture is refused.
```maxon
typealias Count = int(0 to u64.max)

typealias Sizer = function() returns Count

typealias PromiseArray = Array with (Promise with Count)

function compute() returns Count
	sleep(1)
	return 3
end 'compute'

service Keeper
	var size as Sizer

	static function create() returns Self
		var ps = PromiseArray.create(0)
		ps.push(async compute())
		let w = function() gives ps.count() as Count
		return Self{size: w}
	end 'create'

	export function reading() returns Count
		return 3
	end 'reading'
end 'Keeper'

function main() returns ExitCode
	let h = spawn Keeper.create()
	let n = try await h.reading() otherwise 0
	print("reading={n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3141: specs/services/error.a-promise-held-by-what-a-closure-in-service-state-captures-is-refused.maxon:19:28: the closure would own 'ps', and 'Array with (Promise with Count)' holds 'Promise with Count' as its elements: a promise's coroutine belongs to the green thread that started it, and a closure may be stored or sent anywhere while its type says nothing of what it owns. Await or cancel the promise before the closure, capture only the fields the closure reads, or pass the value to the closure's call as an argument
```

<!-- test: a-service-yields-its-processor-after-a-batch -->
<!-- procs: 1 -->
<!-- preempt: off -->
⭐⭐ **A SERVICE TAKES AT MOST 64 MESSAGES PER TURN AND THEN LETS EVERY OTHER RUNNABLE SERVICE RUN.** At one processor with
preemption off `main` starts two services before it awaits, and each hands itself its next `tick` until it has counted 5000,
so both always have a message queued and a backlog longer than one batch is never empty. Each handler reports its count to
a board, a third service that handles the notes in the order they were sent, and on its 65th message asks the board to
record how far the other service had counted. A service that kept its processor until its backlog ran out would reach its
65th message while the other had counted nothing (the first service records 0); batches of 64 interleave the two, so both
record at least half a batch. Which service runs its first batch first is not pinned: either order leaves the second batch of the
first service to see the other's first batch.
```maxon
typealias Count = int(0 to u64.max)

typealias CountReply = Reply with Count

typealias CountReplyArray = Array with CountReply

let backlog = 5000
let batchPlusOne = 65
let halfABatch = 32

service Board
	var countA as Count
	var countB as Count
	var seenByA as Count
	var seenByB as Count

	static function create() returns Self
		return Self{countA: 0, countB: 0, seenByA: 0, seenByB: 0}
	end 'create'

	export function note(mutates self, isA bool, n Count)
		if isA 'sideA'
			self.countA = n
		end 'sideA'

		if not isA 'sideB'
			self.countB = n
		end 'sideB'
	end 'note'

	export function checkpoint(mutates self, isA bool)
		if isA 'sideA'
			self.seenByA = self.countB
		end 'sideA'

		if not isA 'sideB'
			self.seenByB = self.countA
		end 'sideB'
	end 'checkpoint'

	export function interleaved() returns bool
		return self.seenByA >= halfABatch and self.seenByB >= halfABatch
	end 'interleaved'
end 'Board'

service Ticker
	var n as Count
	var waiting as CountReplyArray
	let isA as bool
	let board as Board.handle

	static function create(isA bool, board Board.handle) returns Self
		return Self{n: 0, waiting: CountReplyArray.create(0), isA: isA, board: board.clone()}
	end 'create'

	export function start()
		try self.handle.tick() otherwise panic("a running service takes the send")
	end 'start'

	export function tick(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
		try self.board.note(self.isA, n: self.n) otherwise panic("the board is running")

		if self.n == batchPlusOne 'recordTheOther'
			try self.board.checkpoint(self.isA) otherwise panic("the board is running")
		end 'recordTheOther'

		if self.n < backlog 'more'
			try self.handle.tick() otherwise panic("a running service takes the send")
		end 'more'

		if self.n == backlog 'finished'
			let pending = try self.waiting.pop() otherwise return
			pending.answer(self.n)
		end 'finished'
	end 'tick'

	export function done(mutates self) returns Count throws ReplyStopped
		let pending = reply.later()
		self.waiting.push(pending)
		return
	end 'done'
end 'Ticker'

function main() returns ExitCode
	let board = spawn Board.create()
	let a = spawn Ticker.create(true, board: board.handle)
	let b = spawn Ticker.create(false, board: board.handle)
	try a.start() otherwise panic("a running service takes the send")
	try b.start() otherwise panic("a running service takes the send")
	let askedA = try a.done() otherwise panic("a running service takes the send")
	let askedB = try b.done() otherwise panic("a running service takes the send")
	let doneA = try await askedA otherwise 0
	let doneB = try await askedB otherwise 0
	let interleaved = try await board.interleaved() otherwise false
	print("done={doneA} {doneB} interleaved={interleaved}\n")
	a.handle.shutdown()
	a.wait()
	b.handle.shutdown()
	b.wait()
	board.handle.shutdown()
	board.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
done=5000 5000 interleaved=true
```

<!-- test: error.a-service-field-holding-a-promise-array-is-refused -->
A service's state is run by whichever green thread takes its next message, and a coroutine belongs to the strand that started it,
so a promise kept in the state could be awaited or dropped by a strand that does not own its coroutine. A field of an array of
promises is refused at the `spawn`; `await` the promise before the message returns and keep its result in the field.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

typealias IntPromiseArray = Array with IntPromise

function work() returns Integer
	sleep(1)
	return 5
end 'work'

service Svc
	var pending as IntPromiseArray

	static function create() returns Self
		return Self{pending: IntPromiseArray.create(0)}
	end 'create'

	export function start() returns Integer
		self.pending.push(async work())
		return 1
	end 'start'

	export function finish() returns Integer
		return self.pending.count() as Integer
	end 'finish'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let a = try await h.start() otherwise 0
	let b = try await h.finish() otherwise 0
	let result = try (a + b) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'
```
```maxoncstderr
error E3216: specs/services/error.a-service-field-holding-a-promise-array-is-refused.maxon:13:9: the state of the service 'Svc' holds a promise, and each message may run on another green thread while a coroutine belongs to the strand that started it: await the coroutine in the message that starts it, and keep its result
```

<!-- test: error.a-service-field-holding-a-promise-is-refused -->
The same rule for a field whose type is a `Promise` itself.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work() returns Integer
	sleep(1)
	return 5
end 'work'

service Svc
	var held as IntPromise

	static function create() returns Self
		return Self{held: async work()}
	end 'create'

	export function ping() returns Integer
		return 1
	end 'ping'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3216: specs/services/error.a-service-field-holding-a-promise-is-refused.maxon:11:9: the state of the service 'Svc' holds a promise, and each message may run on another green thread while a coroutine belongs to the strand that started it: await the coroutine in the message that starts it, and keep its result
```

<!-- test: error.a-service-field-holding-a-record-that-holds-a-promise-is-refused -->
A record that holds a promise is as much a promise in the state as the promise itself.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

function work() returns Integer
	sleep(1)
	return 5
end 'work'

type Holder
	export var held as IntPromise

	static function create() returns Self
		return Self{held: async work()}
	end 'create'
end 'Holder'

service Svc
	var slot as Holder

	static function create() returns Self
		return Self{slot: Holder.create()}
	end 'create'

	export function ping() returns Integer
		return 1
	end 'ping'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3216: specs/services/error.a-service-field-holding-a-record-that-holds-a-promise-is-refused.maxon:19:9: the state of the service 'Svc' holds a promise, and each message may run on another green thread while a coroutine belongs to the strand that started it: await the coroutine in the message that starts it, and keep its result
```

<!-- test: main-is-never-run-on-top-of-a-coroutine-awaiting-a-service -->
<!-- procs: 1 -->
⛔⛔ **NOTHING RUNS ON TOP OF A PARKED GREEN THREAD, SO `main` MAY WAKE WHILE ITS OWN COROUTINES ARE WAITING ON A
SERVICE.** Two coroutines of `main` each await `Slow.get`, which parks them both: `Slow` keeps each reply to answer
later. `main`'s `sleep(1)` polls end while the coroutines are parked waiting out `Slow`, and `main` is readied like
any other green thread and runs on its own stack, switched in from a machine's scheduler context — never on a
coroutine's. The release comes only after `main` has woken and seen both parked, so no clock decides whether `main`
woke while the coroutines were parked. An await that ran whatever it took off a run queue on the awaiter's own stack
would run `main` on top of the coroutine, and `main`'s `await r1` — a reply only that coroutine can finish — would wait
on the frame it stands on: such a runtime is the deadlock (exit 2) on one processor. Here both replies arrive.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerReply = Reply with Integer

typealias IntegerReplyArray = Array with IntegerReply

let pollMs = 1

service Slow
	var parked as IntegerReplyArray

	static function create() returns Self
		return Self{parked: IntegerReplyArray.create(0)}
	end 'create'

	export function get(mutates self) returns Integer throws ReplyStopped
		let pending = reply.later()
		self.parked.push(pending)
		return
	end 'get'

	export function waiting() returns Integer
		return self.parked.count() as Integer
	end 'waiting'

	export function release(mutates self)
		let pending = try self.parked.pop() otherwise return
		pending.answer(7)
	end 'release'
end 'Slow'

function askSlow(s Slow.handle) returns Integer
	return try await s.get() otherwise 0
end 'askSlow'

function main() returns ExitCode
	let s = spawn Slow.create()
	let r1 = async askSlow(s.handle)
	let r2 = async askSlow(s.handle)

	while (try await s.waiting() otherwise 0) < 2 'untilBothAreParked'
		sleep(pollMs)
	end 'untilBothAreParked'

	try s.release() otherwise panic("a running service takes the send")
	try s.release() otherwise panic("a running service takes the send")
	let a = await r1
	let b = await r2
	print("a={a} b={b}\n")
	s.handle.shutdown()
	s.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
a=7 b=7
```

<!-- test: an-unsent-message-that-calls-the-library-still-compiles -->
**A MESSAGE NOBODY SENDS IS STILL REACHABLE, BECAUSE THE SERVICE'S BEHAVIOUR DISPATCHES IT.** `spawn` makes the
synthesized `Reader.__behave` live, and its switch names every message the type exports, so `read` is
code the program keeps whether or not any handle ever calls it. Its call to `String.count` is therefore a live
edge into the standard library. The compiler decides which library bodies to build by one reachability walk
and which functions to keep by another; both must follow the loop's dispatch, or the second keeps a function
whose body the first never built.
```maxon
typealias Integer = int(i64.min to i64.max)

service Reader
	var id as Integer

	static function create() returns Self
		return Self{id: 0}
	end 'create'

	export function read() returns Integer
		let line = "hello"
		return line.count() as Integer
	end 'read'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	reader.handle.shutdown()
	reader.wait()
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: an-unsent-message-of-a-generic-service-that-calls-the-library-still-compiles -->
The same edge through a GENERIC service. The loop dispatches a message by its base name whatever the
instantiation, so the library body its unsent message reaches must be built for every instantiation the
program spawns.
```maxon
typealias Integer = int(i64.min to i64.max)

service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function label() returns Integer
		let text = "boxed"
		return text.count() as Integer
	end 'label'
end 'Box'

function main() returns ExitCode
	let small = spawn Box.create(1)
	let named = spawn Box.create("one")
	named.handle.shutdown()
	named.wait()
	small.handle.shutdown()
	small.wait()
	return 7
end 'main'
```
```exitcode
7
```

<!-- test: a-message-that-spawns-a-service-keeps-that-services-unsent-messages-alive -->
The edge is transitive. `Outer.start` is sent, and its body spawns `Inner`, so `Inner.__behave` is live and every
message it dispatches is reached — including `Inner.read`, which nobody sends and which calls the library.
```maxon
typealias Integer = int(i64.min to i64.max)

service Inner
	var id as Integer

	static function create() returns Self
		return Self{id: 0}
	end 'create'

	export function read() returns Integer
		let line = "hello"
		return line.count() as Integer
	end 'read'
end 'Inner'

service Outer
	var id as Integer

	static function create() returns Self
		return Self{id: 0}
	end 'create'

	export function start() returns Integer
		let inner = spawn Inner.create()
		inner.shutdown()
		return 7
	end 'start'
end 'Outer'

function main() returns ExitCode
	let outer = spawn Outer.create()
	let r = try await outer.start() otherwise 0
	let result = try r as ExitCode otherwise panic("out of range")
	outer.handle.shutdown()
	outer.wait()
	return result
end 'main'
```
```exitcode
7
```

<!-- test: services.a-reply-built-by-a-sibling-method-is-fresh -->
A message that returns what a private sibling method built returns a record nothing but the reply names:
the sibling constructs it and keeps no reference, so it crosses to the caller as its one owner.
```maxon
typealias Tally = int(0 to u64.max)

type Report
	export var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'
end 'Report'

service Worker
	var scale as Tally

	static function create() returns Self
		return Self{scale: 2}
	end 'create'

	export function measure(n Tally) returns Report
		return build(n)
	end 'measure'

	function build(n Tally) returns Report
		return Report.create(try n * self.scale otherwise panic("out of range"))
	end 'build'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure(21) otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```stdout
42
```

<!-- test: services.a-reply-built-by-a-free-function-is-fresh -->
The same through a free function: a callee that returns a record it just constructed hands back a fresh one.
```maxon
typealias Tally = int(0 to u64.max)

type Report
	export var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'
end 'Report'

function buildReport(n Tally) returns Report
	return Report.create(try n * 2 otherwise panic("out of range"))
end 'buildReport'

service Worker
	var calls as Tally

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function measure(mutates self, n Tally) returns Report
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return buildReport(n)
	end 'measure'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure(21) otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```stdout
42
```

<!-- test: error.a-factory-may-not-call-another-factory-of-its-service -->
A service's factory is called by a `spawn` alone, so `create` cannot return what the factory `prepare` built, `try … otherwise panic` or not: the call is refused (E3972) and names its fix, a static function that returns another type.
```maxon
typealias Tally = int(0 to u64.max)

enum SetupError implements Error
	zeroScale
end 'SetupError'

service Worker
	var scale as Tally

	static function prepare(scale Tally) returns Self throws SetupError
		if scale == 0 'zero'
			throw SetupError.zeroScale
		end 'zero'
		return Self{scale: scale}
	end 'prepare'

	static function create(scale Tally) returns Self
		return try prepare(scale) otherwise panic("main checks the scale before it spawns a Worker")
	end 'create'

	export function measure(n Tally) returns Tally
		return try n * self.scale otherwise panic("out of range")
	end 'measure'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create(2)
	let total = try await worker.measure(21) otherwise panic("the worker is running")
	print("{total}\n")
	worker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3972: <fragment>:19:14: 'Worker.prepare' is a factory of the service 'Worker', which only a spawn calls: write 'spawn Worker.prepare(...)' for its owner, or move what the call makes into a static function that returns another type
```

<!-- test: error.a-factory-of-a-service-is-not-a-function-value -->
A factory of a service is not a function value, since a call of it through one would make a state with no service. The refusal (E2078) names what gives the service instead: a closure that spawns it.
```maxon
typealias Tally = int(0 to u64.max)

service Worker
	var scale as Tally

	static function create(scale Tally) returns Self
		return Self{scale: scale}
	end 'create'
end 'Worker'

function main() returns ExitCode
	let make = Worker.create
	return 0
end 'main'
```
```maxoncstderr
error E2078: <fragment>:13:20: 'Worker.create' is a factory of a service, which only a spawn calls, and is not a function value: wrap the spawn in a closure, such as 'function(...) gives spawn Worker.create(...)', which gives the service's owner
```

<!-- test: error.a-state-made-in-a-closure-of-its-factory-names-the-closure -->
A closure in a factory may run once the factory has returned, so it makes no state (E3972): the factory's own body does.
```maxon
typealias Tally = int(0 to u64.max)
typealias Tallies = Array with Tally

service Worker
	var scale as Tally

	static function create(scales Tallies) returns Self
		let sums = scales.clone().map(function(scale Tally) gives Self{scale: scale}.scale)
		return Self{scale: sums.count()}
	end 'create'
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3972: <fragment>:9:66: 'Worker{...}' makes a state of the service 'Worker' in a closure, which may run once the factory 'create' has returned: build it in the body of 'create' itself, or keep this value in a 'type'
```

<!-- test: error.the-state-of-a-service-is-not-frozen -->
A frozen value is shared, and the state of a service is its service's alone (E3171): a `type` with the fields is frozen instead.
```maxon
typealias Tally = int(0 to u64.max)

service Worker
	var scale as Tally

	static function create() returns Self
		return Self{scale: 1}
	end 'create'

	export function shares() returns Tally
		let shared = freeze(self)
		return shared.scale
	end 'shares'
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:12:23: 'Worker' cannot be frozen: 'Worker' is the state of a service, which stays with its service: send the fields it needs in a 'type', or its handle; a frozen value is read by every thread at once, so it may hold only what crosses between threads. Freeze a 'type' that holds those fields
```

<!-- test: error.the-state-of-a-service-is-not-put-in-an-interface-value -->
An interface value may go to another thread, so no state is put in one, not where a call only borrows it either (E3217). A helper of any type that implements the interface takes the state at a type parameter.
```maxon
interface Named requires service
	function label() returns String
end 'Named'

function describe(one Named) returns String
	return "<{one.label()}>"
end 'describe'

service Worker implements Named
	var name as String

	static function create() returns Self
		return Self{name: "worker"}
	end 'create'

	export function label() returns String
		return self.name.clone()
	end 'label'

	export function shown() returns String
		return describe(self)
	end 'shown'
end 'Worker'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:22:10: a value of 'Worker' cannot be put in a 'Named' value, which crosses between threads with what it holds: 'Worker' is the state of a service, which stays with its service: send the fields it needs in a 'type', or its handle; keep it at 'Worker', or lend it to a function that takes any 'Named' at a type parameter, 'uses T where T implements Named'
```

<!-- test: error.reply-forwarded-from-a-sibling-that-returns-state-refused -->
A sibling function of a service may not return the service's own `report`: the field is borrowed while the message runs, so a reply forwarded from `current` would give the caller a second reference to it. The return is refused where it is written.
```maxon
typealias Tally = int(0 to u64.max)

type Report
	export var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'
end 'Report'

service Worker
	var report as Report

	static function create() returns Self
		return Self{report: Report.create(42)}
	end 'create'

	export function measure() returns Report
		return current()
	end 'measure'

	function current() returns Report
		return self.report
	end 'current'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure() otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:24:15: 'self.report' is borrowed, not owned, so it cannot be moved into the return value; use 'self.report.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.reply-forwarded-from-a-sibling-that-keeps-the-record-refused -->
`build` constructs the record and stores it in the service's `history`, which moves it, so the `return` that hands it back as the reply is a use of a moved value.
```maxon
typealias Tally = int(0 to u64.max)

typealias ReportArray = Array with Report

type Report
	export var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'
end 'Report'

service Worker
	var history as ReportArray

	static function create() returns Self
		return Self{history: ReportArray.create(0)}
	end 'create'

	export function measure(mutates self, n Tally) returns Report
		return build(n)
	end 'measure'

	function build(mutates self, n Tally) returns Report
		var report = try Report.create(n * 2) otherwise panic("out of range")
		self.history.push(report)
		return report
	end 'build'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure(21) otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:28:10: use of moved value 'report': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.reply-forwarded-to-a-local-closure-named-like-a-fresh-function-refused -->
The `buildReport` that `build` calls is its own local closure, which hands back the service's `report`, not the free
function of that name that builds one. The service's `report` is borrowed while the message runs, so it cannot be bound
to a local nor handed back by the closure (E3900), and a message that calls a function value may wait on what it cannot
see (E3221).
```maxon
typealias Tally = int(0 to u64.max)

type Report
	export var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'
end 'Report'

function buildReport(n Tally) returns Report
	return Report.create(try n * 2 otherwise panic("out of range"))
end 'buildReport'

service Worker
	var report as Report

	static function create() returns Self
		return Self{report: buildReport(21)}
	end 'create'

	export function measure(n Tally) returns Report
		return build(n)
	end 'measure'

	function build(n Tally) returns Report
		let saved = self.report
		let buildReport = function(_ Tally) gives saved
		return buildReport(n)
	end 'build'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure(21) otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:23:2: the message 'measure' may wait on another party while holding its own service: it calls what the check cannot see, in 'Worker.build', which it calls: a function value, an interface that does not require service or a method of a type parameter, which may wait on another party; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3900: <fragment>:28:20: 'self.report' is borrowed, not owned, so it cannot be moved into variable 'saved'; use 'self.report.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
error E3900: <fragment>:29:45: 'saved' is borrowed, not owned, so it cannot be moved into the return value; use 'saved.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.spawn-factory-argument-borrowed-from-a-parameter-refused -->
`start` borrows `shelf` from `main`, and a `spawn` moves its factory's arguments to the service, so a borrowed parameter is refused where it is passed: `shelf` could not be shared with `main` across two green threads.
```maxon
typealias Tally = int(0 to u64.max)

type Shelf
	export var count as Tally

	static function create(count Tally) returns Self
		return Self{count: count}
	end 'create'
end 'Shelf'

service Keeper
	var shelf as Shelf

	static function create(consumes shelf Shelf) returns Self
		return Self{shelf: shelf}
	end 'create'

	export function count() returns Tally
		return self.shelf.count
	end 'count'
end 'Keeper'

function start(shelf Shelf) returns Tally
	let k = spawn Keeper.create(shelf)
	let n = try await k.count() otherwise panic("the keeper is running")
	k.handle.shutdown()
	k.wait()
	return n
end 'start'

function main() returns ExitCode
	let shelf = Shelf.create(3)
	let n = start(shelf)
	print("{n} {shelf.count}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:25:30: 'shelf' is borrowed, not owned, so it cannot be moved into parameter 'shelf'; use 'shelf.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.spawn-factory-argument-read-off-an-earlier-statements-temporary-refused -->
A `settings` read out of a temporary `Holder` in a `let` of its own, one statement before the `spawn`, is refused where it is bound: the temporary is dropped when the statement ends and the field still belongs to it, so the spawn can never be handed a part of it.
```maxon
typealias Tally = int(0 to u64.max)

type Settings
	export var doubled as bool

	static function create(doubled bool) returns Self
		return Self{doubled: doubled}
	end 'create'
end 'Settings'

type Holder
	export let settings as Settings

	static function create(consumes settings Settings) returns Self
		return Self{settings: settings}
	end 'create'
end 'Holder'

service Surveyor
	var settings as Settings

	static function create(consumes settings Settings) returns Self
		return Self{settings: settings}
	end 'create'

	export function measure(n Tally) returns Tally
		return try n * 2 if self.settings.doubled else n otherwise panic("out of range")
	end 'measure'
end 'Surveyor'

function main() returns ExitCode
	let settings = Holder.create(Settings.create(true)).settings
	let surveyor = spawn Surveyor.create(settings)
	let total = try await surveyor.measure(21) otherwise panic("the surveyor is running")
	print("{total}\n")
	surveyor.handle.shutdown()
	surveyor.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:33:54: a part of a temporary value cannot be moved out of it into variable 'settings', because the temporary is dropped when the statement ends; copy it with '.clone()'
```

<!-- test: a-spawn-factory-string-argument-borrowed-from-a-parameter-is-copied -->
A borrowed `String` a factory keeps in the service's state is copied, exactly as a message argument is
(`a-borrowed-string-parameter-is-copied-into-the-send`): the service owns its own record and `name` stays
readable in `start`. Every other borrowed argument is still refused
(`error.spawn-factory-argument-borrowed-from-a-parameter-refused`).
```maxon
service Greeter
	var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'

	export function greet() returns String
		return "hello {self.name}"
	end 'greet'
end 'Greeter'

function start(name String) returns String
	let g = spawn Greeter.create(name.clone())
	let text = try await g.greet() otherwise panic("the greeter is running")
	g.handle.shutdown()
	g.wait()
	return text
end 'start'

function main() returns ExitCode
	print("{start("ada")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello ada
```

<!-- test: services.a-spawn-factory-argument-read-two-fields-off-a-temporary-starts-once -->
A factory argument read two fields deep out of a temporary built in the factory's own argument list: the
`Outer` is released at the `spawn`, and with it the `Holder` it held, so the `Settings` has the service as its
one owner.
```maxon
typealias Tally = int(0 to u64.max)

type Settings
	export var doubled as bool

	static function create(doubled bool) returns Self
		return Self{doubled: doubled}
	end 'create'
end 'Settings'

type Holder
	export var settings as Settings

	static function create(consumes settings Settings) returns Self
		return Self{settings: settings}
	end 'create'
end 'Holder'

type Outer
	export var holder as Holder

	static function create(consumes holder Holder) returns Self
		return Self{holder: holder}
	end 'create'
end 'Outer'

service Surveyor
	var settings as Settings

	static function create(consumes settings Settings) returns Self
		return Self{settings: settings}
	end 'create'

	export function measure(n Tally) returns Tally
		return try n * 2 if self.settings.doubled else n otherwise panic("out of range")
	end 'measure'
end 'Surveyor'

function main() returns ExitCode
	let surveyor = spawn Surveyor.create(Outer.create(Holder.create(Settings.create(true))).holder.settings.clone())
	let total = try await surveyor.measure(21) otherwise panic("the surveyor is running")
	print("{total}\n")
	surveyor.handle.shutdown()
	surveyor.wait()
	return 0
end 'main'
```
```stdout
42
```
```exitcode
0
```

<!-- test: error.reply-forwarded-through-a-local-named-like-a-type-refused -->
A local named like the type `Report` may not be bound to the service's own `report`: the field is borrowed while the message runs, so `Report.echo(1)` could hand the caller that very record. The binding is refused where it is written.
```maxon
typealias Tally = int(0 to u64.max)

type Report
	export var total as Tally

	static function make(amount Tally) returns Self
		return Self{total: amount}
	end 'make'

	function echo(mutates self, amount Tally) returns Report
		self.total = try self.total + amount otherwise panic("out of range")
		return self.clone()
	end 'echo'
end 'Report'

service Worker
	var report as Report

	static function create() returns Self
		return Self{report: Report.make(41)}
	end 'create'

	export function measure() returns Report
		return build()
	end 'measure'

	function build() returns Report
		var Report = self.report
		return Report.echo(1)
	end 'build'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure() otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:29:21: 'self.report' is borrowed, not owned, so it cannot be moved into variable 'Report'; use 'self.report.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.a-reply-built-by-a-user-type-named-like-a-stdlib-type-is-fresh -->
A program's own `type Clock` moves the stdlib `Clock` out of its way, so `Clock.make` here is the program's
factory and nothing else: the reply `build` forwards is still one it just constructed.
```maxon
typealias Tally = int(0 to u64.max)

type Clock
	export var ticks as Tally

	static function make(ticks Tally) returns Self
		return Self{ticks: ticks}
	end 'make'
end 'Clock'

service Worker
	var scale as Tally

	static function create() returns Self
		return Self{scale: 2}
	end 'create'

	export function measure(n Tally) returns Clock
		return build(n)
	end 'measure'

	function build(n Tally) returns Clock
		return Clock.make(try n * self.scale otherwise panic("out of range"))
	end 'build'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let clock = try await worker.measure(21) otherwise panic("the worker is running")
	print("{clock.ticks}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```stdout
42
```

<!-- test: services.an-or-arm-matches-a-handler-error-merged-with-the-send-errors -->
An awaited message's error is the handler's own error set merged with the send's `serviceStopped`,
and a `match` over it takes the same `or` arms a match over any error enum does.
```maxon
typealias Tally = int(0 to u64.max)

enum MathError implements Error
	divideByZero
end 'MathError'

service Calc
	var calls as Tally

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function divide(mutates self, n Tally, by Tally) returns Tally throws MathError
		self.calls = try self.calls + 1 otherwise panic("out of range")
		if by == 0 'zero'
			throw MathError.divideByZero
		end 'zero'
		return (n / by)
	end 'divide'
end 'Calc'

function main() returns ExitCode
	let calc = spawn Calc.create()
	let value = try await calc.divide(10, by: 0) otherwise (e) 'failed'
		match e 'why'
			divideByZero or
			serviceStopped or
			cancelled then print("no answer\n")
		end 'why'
		calc.handle.shutdown()
		calc.wait()
		return 1
	end 'failed'
	print("{value}\n")
	calc.handle.shutdown()
	calc.wait()
	return 0
end 'main'
```
```stdout
no answer
```
```exitcode
1
```

<!-- test: services.a-reply-built-from-a-local-var-crosses-once -->
A message that fills a local `var` and returns a record built around it hands the caller the only owner of
that record: the local was moved into the record, so nothing on the service's green thread still names it.
```maxon
typealias Flags = Array with bool

typealias Tally = int(0 to 1000)

type Cell
	export var flags as Flags

	static function create(consumes flags Flags) returns Self
		return Self{flags: flags}
	end 'create'
end 'Cell'

service Worker
	var calls as Tally

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function report(mutates self) returns Cell
		self.calls = try self.calls + 1 otherwise panic("out of range")
		var flags = Flags.create(0) as Flags
		flags.push(false)
		flags.push(true)
		return Cell.create(flags)
	end 'report'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let cell = try await worker.report() otherwise panic("the worker is running")
	print("{cell.flags.count()}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: services.a-reply-built-over-a-message-parameter-crosses-once -->
A reply may hold a message parameter: the loop releases the message's reference to the argument before the
reply is handed to the caller, so the caller becomes the only owner of everything the reply reaches.
```maxon
typealias Flags = Array with bool

typealias Tally = int(0 to 1000)

type Cell
	export var flags as Flags

	static function create(consumes flags Flags) returns Self
		return Self{flags: flags}
	end 'create'
end 'Cell'

service Worker
	var calls as Tally

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function wrap(mutates self, consumes flags Flags) returns Cell
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return Cell.create(flags)
	end 'wrap'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	var flags = Flags.create(0) as Flags
	flags.push(true)
	let cell = try await worker.wrap(flags) otherwise panic("the worker is running")
	print("{cell.flags.count()}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: error.a-generic-message-may-not-return-the-state-it-holds -->
A message of a generic service may not return the field of type `T` that holds the state, whatever `T` is bound to: the field is borrowed while the message runs, so the return is refused where it is written, once, in the generic body.
```maxon
typealias Flags = Array with bool

service Box uses T
	var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	export function peek() returns T
		return self.item
	end 'peek'
end 'Box'

function main() returns ExitCode
	var flags = Flags.create(0)
	flags.push(true)
	let h = spawn Box.create(flags)
	let got = try await h.peek() otherwise panic("the box is running")
	print("{got.count()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:12:15: 'self.item' is borrowed, not owned, so it cannot be moved into the return value; use 'self.item.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.a-reply-of-records-holding-an-interface-field-crosses -->
A reply typed `List with Holder`, whose elements are records holding a value at an interface type, crosses and
dispatches: the loop walks each element's `Shape` field through the witness beside it, and the caller reads
the conformer's answer back out of the element it now owns alone.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Square implements Shape
	var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

type Holder
	var shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'

	function area() returns Integer
		return self.shape.area()
	end 'area'
end 'Holder'

typealias Holders = List with Holder

service Maker
	var items as Holders

	static function create(side Integer) returns Self
		var items = Holders.create() as Holders
		items.append(Holder.create(Square.create(side)))
		return Self{items: items}
	end 'create'

	export function drain(mutates self) returns Holders
		return exchange(self.items, value: Holders.create())
	end 'drain'
end 'Maker'

function main() returns ExitCode
	let h = spawn Maker.create(2)
	let items = try await h.drain() otherwise panic("the maker is running")
	let holder = try items.first() otherwise panic("the maker held one item")
	print("{items.count()} {holder.area()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
1 4
```

<!-- test: error.a-generic-factory-argument-that-is-an-os-handle-is-refused -->
The factory's argument fixes `T`, and it crosses to the service's thread. A `MachinePin`'s machine pin is walked by
no per-type walk that could prove it sole, so the `spawn` refuses the argument (E3217). A socket is not such a
handle: its box counts its owners, and a `TcpListener` crosses when its sender holds it alone.
```maxon
typealias Integer = int(i64.min to i64.max)

service Maker uses T
	export typealias Items = Array with T
	var seen as Integer

	static function create(consumes seed T) returns Self
		var first = Items.create(0)
		first.push(seed)
		return Self{seen: first.count() as Integer}
	end 'create'

	export function make(mutates self) returns Integer
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return self.seen
	end 'make'
end 'Maker'

function main() returns ExitCode
	let h = spawn Maker.create(MachinePin.acquire())
	let items = try await h.make() otherwise panic("the maker is running")
	print("{items}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:21:10: the parameter 'seed' of the factory 'create' takes a 'MachinePin', which cannot cross into a service: its graph reaches the OS handle '__ManagedPin', which cannot cross to another green thread; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: services.a-reply-a-sibling-builds-in-a-local-is-fresh -->
A sibling that builds its record in a local, fills it, and returns the local hands back a record nothing
else names: the local is the only reference and the `return` moves it out.
```maxon
typealias Tally = int(0 to u64.max)

type Report
	export var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'
end 'Report'

service Worker
	var scale as Tally

	static function create() returns Self
		return Self{scale: 2}
	end 'create'

	export function measure(n Tally) returns Report
		return summarize(n)
	end 'measure'

	function summarize(n Tally) returns Report
		let report = Report.create(try n * self.scale otherwise panic("out of range")) as Report
		return report
	end 'summarize'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure(21) otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```stdout
42
```

<!-- test: services.a-reply-a-sibling-fills-in-a-var-is-fresh -->
The same with a `var` the sibling fills before returning it — pushing into the record's own array field
and assigning a scalar field keep the record the local's alone.
```maxon
typealias Tally = int(0 to u64.max)

typealias LineArray = Array with String

type Report
	export var total as Tally
	export var lines as LineArray

	static function create() returns Self
		return Self{total: 0, lines: LineArray.create(0)}
	end 'create'
end 'Report'

service Worker
	var scale as Tally

	static function create() returns Self
		return Self{scale: 2}
	end 'create'

	export function measure(n Tally) returns Report
		return summarize(n)
	end 'measure'

	function summarize(n Tally) returns Report
		let scaled = try n * self.scale otherwise panic("out of range")
		var report = Report.create() as Report
		report.lines.push("scaled")
		report.total = scaled
		return report
	end 'summarize'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure(21) otherwise panic("the worker is running")
	print("{report.total} {report.lines.count()}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```stdout
42 1
```

<!-- test: error.reply-a-sibling-returns-a-local-another-local-aliases-refused -->
`let copy = report` moves `report` into `copy`, so returning `report` as the reply is a use of a moved value.
```maxon
typealias Tally = int(0 to u64.max)

type Report
	export var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'
end 'Report'

service Worker
	var last as Tally

	static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function measure(mutates self, n Tally) returns Report
		return summarize(n)
	end 'measure'

	function summarize(mutates self, n Tally) returns Report
		let report = try Report.create(n * 2) otherwise panic("out of range")
		let copy = report
		self.last = copy.total
		return report
	end 'summarize'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure(21) otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:27:10: use of moved value 'report': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.reply-a-sibling-returns-a-local-its-own-method-stored-refused -->
`keepIn` is an instance method that takes `self` and pushes it into the service's `history`, so `report.keepIn(...)` moves the local, and returning it as the reply is a use of a moved value.
```maxon
typealias Tally = int(0 to u64.max)

typealias ReportArray = Array with Report

type Report
	export var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'

	function keepIn(consumes self, mutates history ReportArray)
		history.push(self)
	end 'keepIn'
end 'Report'

service Worker
	var history as ReportArray

	static function create() returns Self
		return Self{history: ReportArray.create(0)}
	end 'create'

	export function measure(mutates self, n Tally) returns Report
		return summarize(n)
	end 'measure'

	function summarize(mutates self, n Tally) returns Report
		var report = try Report.create(n * 2) otherwise panic("out of range")
		report.keepIn(self.history)
		return report
	end 'summarize'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure(21) otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:10: use of moved value 'report': its ownership moved to parameter 'self'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.reply-a-sibling-returns-a-local-it-keys-a-map-with-refused -->
`summarize` writes its local as a key of the map literal it stores in the service's `ranks`, which moves it, so returning it as the reply is a use of a moved value. After a `,` a key is spelled exactly like a named argument's label.
```maxon
typealias Tally = int(0 to 1000000)

typealias ReportRanks = Map with (Report, Tally)

type Report implements Hashable, Equatable
	export var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'

	function hash() returns HashValue
		return total
	end 'hash'

	function equals(other Self) returns bool
		return total == other.total
	end 'equals'
end 'Report'

service Worker
	var ranks as ReportRanks

	static function create() returns Self
		return Self{ranks: ReportRanks.create()}
	end 'create'

	export function measure(mutates self, n Tally) returns Report
		return summarize(n)
	end 'measure'

	function summarize(mutates self, n Tally) returns Report
		var first = Report.create(n)
		var report = try Report.create(n * 2) otherwise panic("out of range")
		self.ranks = [first: 1 as Tally, report: 2 as Tally]
		return report
	end 'summarize'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let report = try await worker.measure(21) otherwise panic("the worker is running")
	print("{report.total}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:10: use of moved value 'report': its ownership moved to an element of a literal
```

<!-- test: services.a-reply-whose-local-shares-a-field-with-the-state-is-refused -->
`self.kept = report.inner` moves a field of the local `report` into the state, so returning `report` as the reply, a whole that lost that field, is refused: the reply cannot share a field with the state.
```maxon
typealias Tally = int(0 to 1000000)

type Inner
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Inner'

type Report
	export var inner as Inner

	static function create(n Tally) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Report'

service Worker
	var kept as Inner

	static function create() returns Self
		return Self{kept: Inner.create(0)}
	end 'create'

	export function measure(mutates self, n Tally) returns Report
		return summarize(n)
	end 'measure'

	function summarize(mutates self, n Tally) returns Report
		var report = Report.create(n)
		self.kept = report.inner
		return report
	end 'summarize'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	let got = try await worker.measure(21) otherwise panic("the worker is running")
	print("{got.inner.n}\n")
	worker.handle.shutdown()
	worker.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:34:10: 'report' lost 'report.inner', which was moved into field 'kept' at line 33, so it cannot be used as a whole; use its other fields, or assign 'report.inner' again first
```

<!-- test: services.a-service-state-may-hold-a-value-at-an-interface-type -->
A service's own state may hold a value at an interface type: the `spawn` walks it through the conformer's
witness, so the record the factory built crosses whole and dispatches on the service's green thread.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Square implements Shape
	var side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

service Surveyor
	var shape as Shape

	static function create(side Tally) returns Self
		return Self{shape: Square.create(side)}
	end 'create'

	export function measure() returns Tally
		return self.shape.area()
	end 'measure'
end 'Surveyor'

function main() returns ExitCode
	let surveyor = spawn Surveyor.create(3)
	let area = try await surveyor.measure() otherwise panic("the surveyor is running")
	print("{area}\n")
	surveyor.handle.shutdown()
	surveyor.wait()
	return 0
end 'main'
```
```stdout
9
```

<!-- test: services.a-reply-may-be-a-value-at-an-interface-type -->
A reply held at an interface type is a record the handler built, handed back through its witness: the
caller owns the conformer and dispatches through it.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Square implements Shape
	var side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

service Factory
	var made as Tally

	static function create() returns Self
		return Self{made: 0}
	end 'create'

	export function make(mutates self, side Tally) returns Shape
		self.made = try self.made + 1 otherwise panic("out of range")
		return Square.create(side)
	end 'make'
end 'Factory'

function main() returns ExitCode
	let factory = spawn Factory.create()
	let shape = try await factory.make(4) otherwise panic("the factory is running")
	print("{shape.area()}\n")
	factory.handle.shutdown()
	factory.wait()
	return 0
end 'main'
```
```stdout
16
```

<!-- test: services.a-sent-interface-argument-crosses-through-its-witness -->
A `let` binding held at an interface type is moved by the send, exactly as a `let` record is: the send walks it
through its witness, and the service dispatches through it.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Square implements Shape
	var side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

function squareOf(side Tally) returns Shape
	return Square.create(side)
end 'squareOf'

service Calc
	var count as Tally

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function measure(mutates self, consumes s Shape)
		self.count = try self.count + s.area() otherwise panic("out of range")
	end 'measure'

	export function total() returns Tally
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let shape = squareOf(3) as Shape
	let mine = shape.area()
	try h.measure(shape) otherwise panic("a running service with room takes the send")
	let total = try await h.total() otherwise panic("the service is running")
	print("{total} {mine}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
9 9
```

<!-- test: services.a-second-owner-inside-a-conformer-is-refused -->
`cells.append(cell)` moves `cell` into the list the `Crate` conforming to `Shape` holds, so reading `cell` after the shape is sent is refused: the sender cannot keep a second owner of what the conformer holds.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Cell
	export var n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Cell'

typealias Cells = List with Cell

type Crate implements Shape
	var cells as Cells

	static function create(consumes cells Cells) returns Self
		return Self{cells: cells}
	end 'create'

	function area() returns Tally
		return self.cells.count()
	end 'area'
end 'Crate'

function crateOf(consumes cells Cells) returns Shape
	return Crate.create(cells)
end 'crateOf'

service Svc
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes s Shape)
		self.seen = s.area()
	end 'take'
end 'Svc'

function main() returns ExitCode
	var cells = Cells.create()
	var cell = Cell.create()
	cells.append(cell)
	let h = spawn Svc.create()
	var shape = crateOf(cells)
	try h.take(shape) otherwise panic("a running service with room takes the send")
	return try cell.n as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:53:13: use of moved value 'cell': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.a-conformer-holding-a-string-crosses -->
A conformer whose record holds a `String` is walked into that record as a field of it is, and crosses whole.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Label implements Shape
	var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'

	function area() returns Tally
		return self.text.byteLength()
	end 'area'
end 'Label'

function labelOf(width Tally) returns Shape
	return Label.create("w{width}")
end 'labelOf'

service Calc
	var count as Tally

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function measure(mutates self, consumes s Shape)
		self.count = try self.count + s.area() otherwise panic("out of range")
	end 'measure'

	export function total() returns Tally
		return self.count
	end 'total'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let shape = labelOf(1234) as Shape
	try h.measure(shape) otherwise panic("a running service with room takes the send")
	let total = try await h.total() otherwise panic("the service is running")
	print("{total}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
5
```

<!-- test: services.an-interface-reply-nobody-awaits-is-released -->
A reply held at an interface type that no one awaits is released with its cell, through the witness the cell
carries beside the value: the conformer's heap `String` is freed, so the program exits clean rather than
leaking (exit 101).
```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Label implements Shape
	var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'

	function area() returns Tally
		return self.text.byteLength()
	end 'area'
end 'Label'

service Factory
	var made as Tally

	static function create() returns Self
		return Self{made: 0}
	end 'create'

	export function make(mutates self, width Tally) returns Shape
		self.made = try self.made + 1 otherwise panic("out of range")
		return Label.create("w{width}")
	end 'make'

	export function count() returns Tally
		return self.made
	end 'count'
end 'Factory'

function main() returns ExitCode
	let factory = spawn Factory.create()
	_ = try factory.make(1234) otherwise panic("a running service with room takes the send")
	let made = try await factory.count() otherwise panic("the factory is running")
	print("{made}\n")
	factory.handle.shutdown()
	factory.wait()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: error.a-message-argument-that-does-not-implement-the-interface -->
A message argument at an interface-typed parameter widens as a call argument does, so a value whose type does
not conform is refused.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

service Calc
	var count as Tally

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function measure(mutates self, consumes s Shape)
		self.count = try self.count + s.area() otherwise panic("out of range")
	end 'measure'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	try h.measure(7 as Tally) otherwise panic("a running service with room takes the send")
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/services/error.a-message-argument-that-does-not-implement-the-interface.maxon:22:8: argument type mismatch for 's': type 'Tally' does not implement interface 'Shape'
```

<!-- test: services.an-interface-argument-to-a-generic-service-keeps-its-witness -->
Both a direct spawn and one in a generic function infer `Shape`. Each reply owns a copy of the sign and
dispatches through the interface after the service has shut down.
```maxon
interface Shape extends Copyable requires service
	function label() returns String
end 'Shape'

type Sign implements Shape
	let text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'

	function label() returns String
		return self.text.clone()
	end 'label'
end 'Sign'

function sign(consumes text String) returns Shape
	return Sign.create(text)
end 'sign'

service Shelf uses T
	var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	export function peek() returns T where T implements Copyable
		return self.item.clone()
	end 'peek'
end 'Shelf'

function through(consumes initial T) uses T returns T where T implements Copyable
	let h = spawn Shelf.create(initial)
	let old = try await h.peek() otherwise panic("the shelf is running")
	h.shutdown()
	return old
end 'through'

function main() returns ExitCode
	let old = through(sign("generic service with interface"))
	print("{old.label()}\n")
	let h = spawn Shelf.create(sign("direct service with interface"))
	let direct = try await h.peek() otherwise panic("the shelf is running")
	h.shutdown()
	print("{direct.label()}\n")
	return 0
end 'main'
```
```stdout
generic service with interface
direct service with interface
```

<!-- test: error.a-generic-service-factory-requires-a-copyable-interface-to-clone -->
The factory clones its argument. The inferred type `Shape` must itself extend `Copyable` even when the
particular square it holds can be copied.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Square implements Shape
	var side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

function squareOf(side Tally) returns Shape
	return Square.create(side)
end 'squareOf'

service Box uses T
	var item as T

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone()}
	end 'create'

	export function size() returns Tally
		return 1
	end 'size'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create(squareOf(2))
	let n = try await h.size() otherwise panic("the box is running")
	print("{n}\n")
	h.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/services/error.a-generic-service-factory-requires-a-copyable-interface-to-clone.maxon:37:20: the type argument 'Shape' for 'T' must be Copyable, but a 'Shape' value holds a value of any type that implements 'Shape', which need not be Copyable: declare 'interface Shape extends Copyable', so that only a Copyable type implements it
```

<!-- test: services.an-interface-argument-sent-to-a-stopped-service-is-dropped -->
A send to a service that has stopped fails with `serviceStopped`, and the interface-typed argument it carried is dropped with its conformer's heap `String`, which the leak gate checks (a leak exits 99). An awaited send to the same service fails the same way and has no reply to release.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Label implements Shape
	var text as String

	static function create(consumes text String) returns Self
		return Self{text: text}
	end 'create'

	function area() returns Tally
		return self.text.byteLength()
	end 'area'
end 'Label'

service Factory
	var made as Tally

	static function create() returns Self
		return Self{made: 0}
	end 'create'

	export function make(mutates self, width Tally) returns Shape
		self.made = try self.made + 1 otherwise panic("out of range")
		return Label.create("w{width}")
	end 'make'

	export function inspect(mutates self, consumes s Shape)
		self.made = try self.made + s.area() otherwise panic("out of range")
	end 'inspect'
end 'Factory'

function labelOf(width Tally) returns Shape
	return Label.create("w{width}")
end 'labelOf'

function main() returns ExitCode
	let factory = spawn Factory.create()
	var stops = 0 as Tally
	var refused = 0 as Tally
	factory.handle.shutdown()
	try factory.inspect(labelOf(5)) otherwise (e) 'refused'
		match e 'why'
			serviceStopped or
			cancelled then refused = refused + 1
		end 'why'
	end 'refused'
	try await factory.make(1234) otherwise (e) 'gone'
		match e 'again'
			serviceStopped or
			cancelled then stops = stops + 1
		end 'again'
	end 'gone'
	factory.handle.shutdown()
	factory.wait()
	return (stops * 10 + refused) as ExitCode
end 'main'
```
```exitcode
11
```

<!-- test: services.interface-arguments-each-take-their-own-payload-slot -->
Each interface-typed parameter of a message takes its witness half in the payload slot after its own, so a
scalar parameter between two of them still reads its own slot, and a moved binding and a moved temporary cross in
one send.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Square implements Shape
	var side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

type Label implements Shape
	var text as String

	static function create(text String) returns Self
		return Self{text: text.clone()}
	end 'create'

	function area() returns Tally
		return self.text.byteLength()
	end 'area'
end 'Label'

function squareOf(side Tally) returns Shape
	return Square.create(side)
end 'squareOf'

function labelOf(width Tally) returns Shape
	return Label.create("w{width}")
end 'labelOf'

service Calc
	var calls as Tally

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function combine(mutates self, consumes a Shape, scale Tally, consumes b Shape) returns Tally
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return try a.area() * scale + b.area() otherwise panic("out of range")
	end 'combine'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	let sent = squareOf(2) as Shape
	let sentArea = sent.area()
	let n = try await h.combine(sent, scale: 10, b: labelOf(123)) otherwise panic("the calc is running")
	print("{n} {sentArea}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
44 4
```

<!-- test: borrow.a-handler-may-write-a-sent-interface-argument -->
A handler may write an interface-typed parameter through its witness, held in a `var`: the send moved the conformer to it.
```maxon
typealias Tally = int(0 to u64.max)

interface Counter requires service
	function bump(mutates self)
	function value() returns Tally
end 'Counter'

type Tick implements Counter
	var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise panic("out of range")
	end 'bump'

	function value() returns Tally
		return self.n
	end 'value'
end 'Tick'

function counterOf() returns Counter
	return Tick.create()
end 'counterOf'

service Svc
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function poke(consumes c Counter)
		var owned = c
		owned.bump()
	end 'poke'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let c = counterOf() as Counter
	try h.poke(c) otherwise panic("a running service with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: borrow.a-handler-may-keep-a-sent-interface-argument -->
A handler may store an interface-typed parameter in its state: the send moved the conformer to it.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Square implements Shape
	var side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

function squareOf(side Tally) returns Shape
	return Square.create(side)
end 'squareOf'

service Keeper
	var last as Shape

	static function create() returns Self
		return Self{last: Square.create(1)}
	end 'create'

	export function keep(mutates self, consumes s Shape)
		self.last = s
	end 'keep'
end 'Keeper'

function main() returns ExitCode
	let h = spawn Keeper.create()
	let s = squareOf(2) as Shape
	try h.keep(s) otherwise panic("a running service with room takes the send")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: services.a-generic-conformer-crosses-inside-an-interface-value -->
A value held at an interface type whose conformer is an instance of a generic type crosses and dispatches.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Wrapper uses T implements Shape
	var item as T
	var side as Tally

	static function create(item T, side Tally) returns Self where T implements Copyable
		return Self{item: item.clone(), side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Wrapper'

typealias Wrapped = Wrapper with Tally

service Surveyor
	var shape as Shape

	static function create(side Tally) returns Self
		return Self{shape: Wrapped.create(7, side: side)}
	end 'create'

	export function measure() returns Tally
		return self.shape.area()
	end 'measure'
end 'Surveyor'

function main() returns ExitCode
	let surveyor = spawn Surveyor.create(3)
	let area = try await surveyor.measure() otherwise panic("the surveyor is running")
	print("{area}\n")
	surveyor.handle.shutdown()
	surveyor.wait()
	return 0
end 'main'
```
```stdout
9
```

<!-- test: services.a-conformer-no-walk-reaches-is-refused-when-sent-at-its-interface-type -->
A value a send moves has no other name that reaches it, so a graph the sender still owns a part of is refused at the argument.

```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Port implements Shape
	var pin as MachinePin

	static function create(consumes pin MachinePin) returns Self
		return Self{pin: pin}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Port'

function portOf(pin MachinePin) returns Shape
	return Port.create(pin)
end 'portOf'

service Calc
	var count as Tally

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function measure(mutates self, consumes s Shape)
		self.count = try self.count + s.area() otherwise panic("out of range")
	end 'measure'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	var shape = portOf(MachinePin.acquire())
	try h.measure(shape) otherwise panic("a running service with room takes the send")
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/services/services.a-conformer-no-walk-reaches-is-refused-when-sent-at-its-interface-type.maxon:21:2: a value of 'Port' cannot be put in a 'Shape' value, which crosses between threads with what it holds: its graph reaches the OS handle '__ManagedPin', which cannot cross to another green thread; keep it at 'Port', or lend it to a function that takes any 'Shape' at a type parameter, 'uses T where T implements Shape'
```

<!-- test: error.a-conformer-no-walk-reaches-sent-at-its-own-type-is-refused -->
Where the conformer is known at the send, the refusal is made at compile time: the argument widens to the
interface at the request payload, and it is walked as the record it is.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape requires service
	function area() returns Tally
end 'Shape'

type Port implements Shape
	var pin as MachinePin

	static function create(consumes pin MachinePin) returns Self
		return Self{pin: pin}
	end 'create'

	function area() returns Tally
		return 1
	end 'area'
end 'Port'

service Calc
	var count as Tally

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function measure(mutates self, consumes s Shape)
		self.count = try self.count + s.area() otherwise panic("out of range")
	end 'measure'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	try h.measure(Port.create(MachinePin.acquire())) otherwise panic("a running service with room takes the send")
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/services/error.a-conformer-no-walk-reaches-sent-at-its-own-type-is-refused.maxon:34:8: a value of 'Port' cannot be put in a 'Shape' value, which crosses between threads with what it holds: its graph reaches the OS handle '__ManagedPin', which cannot cross to another green thread; keep it at 'Port', or lend it to a function that takes any 'Shape' at a type parameter, 'uses T where T implements Shape'
```

<!-- test: error.a-reply-may-not-alias-an-interface-value-the-state-holds -->
A message may not return the interface value the state holds: the field is borrowed while the message runs, so the reply would hand the caller a second reference to the conformer. The return is refused where it is written.
```maxon
typealias Tally = int(0 to u64.max)

interface Shape
	function area() returns Tally
end 'Shape'

type Square implements Shape
	var side as Tally

	static function create(side Tally) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Tally
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

service Surveyor
	var shape as Shape

	static function create(side Tally) returns Self
		return Self{shape: Square.create(side)}
	end 'create'

	export function peek() returns Shape
		return self.shape
	end 'peek'
end 'Surveyor'

function main() returns ExitCode
	let surveyor = spawn Surveyor.create(3)
	let shape = try await surveyor.peek() otherwise panic("the surveyor is running")
	surveyor.handle.shutdown()
	surveyor.wait()
	return try shape.area() as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3900: <fragment>:28:15: 'self.shape' is borrowed, not owned, so it cannot be moved into the return value; 'Shape' cannot be copied (a 'Shape' value holds a value of any type that implements 'Shape', which need not be Copyable), so move the whole value instead of copying it
```

<!-- test: error.a-factory-may-not-hand-its-argument-to-another-factory -->
A service's factory is called by a `spawn` alone, so `create` cannot move its argument into the factory `prepare` that stores it: the call is refused (E3972).
```maxon
typealias Tally = int(0 to u64.max)

type Settings
	export var doubled as bool

	static function create(doubled bool) returns Self
		return Self{doubled: doubled}
	end 'create'
end 'Settings'

service Surveyor
	var settings as Settings

	static function prepare(consumes settings Settings) returns Self
		return Self{settings: settings}
	end 'prepare'

	static function create(consumes settings Settings) returns Self
		let ownedSettings = settings
		return prepare(ownedSettings)
	end 'create'

	export function measure(n Tally) returns Tally
		return try n * 2 if self.settings.doubled else n otherwise panic("out of range")
	end 'measure'
end 'Surveyor'

function main() returns ExitCode
	let surveyor = spawn Surveyor.create(Settings.create(true))
	let total = try await surveyor.measure(21) otherwise panic("the surveyor is running")
	print("{total}\n")
	surveyor.handle.shutdown()
	surveyor.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3972: <fragment>:21:10: 'Surveyor.prepare' is a factory of the service 'Surveyor', which only a spawn calls: write 'spawn Surveyor.prepare(...)' for its owner, or move what the call makes into a static function that returns another type
```

<!-- test: services.a-message-argument-built-by-a-delegating-factory-crosses-once -->
A message argument built by a factory that hands its own argument to another factory, which stores it, has
one owner at the send: the temporary the outer call took is released before the argument's graph is walked.
```maxon
typealias Tally = int(0 to u64.max)

type Settings
	export var doubled as bool

	static function create(doubled bool) returns Self
		return Self{doubled: doubled}
	end 'create'
end 'Settings'

type Holder
	export var settings as Settings

	static function prepare(settings Settings) returns Self
		return Self{settings: settings.clone()}
	end 'prepare'

	static function create(settings Settings) returns Self
		return prepare(settings)
	end 'create'
end 'Holder'

service Keeper
	var kept as Tally

	static function create() returns Self
		return Self{kept: 0}
	end 'create'

	export function keep(mutates self, consumes holder Holder) returns Tally
		self.kept = try self.kept + 1 otherwise panic("out of range")
		return 42 if holder.settings.doubled else 0
	end 'keep'
end 'Keeper'

function main() returns ExitCode
	let keeper = spawn Keeper.create()
	let total = try await keeper.keep(Holder.create(Settings.create(true))) otherwise panic("the keeper is running")
	print("{total}\n")
	keeper.handle.shutdown()
	keeper.wait()
	return 0
end 'main'
```
```stdout
42
```
```exitcode
0
```

<!-- test: services.a-spawn-of-a-throwing-factory-storing-two-arguments-starts-once -->
A throwing factory may store two arguments, one of them a literal and one a temporary record: every temporary the
spawn's factory call took is released before the state is walked, and the service starts once.
```maxon
typealias Tally = int(0 to u64.max)

enum SetupError implements Error
	refused
end 'SetupError'

type Settings
	export var doubled as bool

	static function create(doubled bool) returns Self
		return Self{doubled: doubled}
	end 'create'
end 'Settings'

service Surveyor
	var settings as Settings
	var label as String

	static function create(consumes settings Settings, consumes label String) returns Self throws SetupError
		if label.isEmpty() 'noLabel'
			throw SetupError.refused
		end 'noLabel'

		return Self{settings: settings, label: label}
	end 'create'

	export function measure(n Tally) returns Tally
		if self.settings.doubled and self.label.byteLength() == 3 'doubled'
			return try n * 2 otherwise panic("out of range")
		end 'doubled'

		return n
	end 'measure'
end 'Surveyor'

function main() returns ExitCode
	let surveyor = try spawn Surveyor.create(Settings.create(true), label: "abc") otherwise panic("the factory takes a label")
	let total = try await surveyor.measure(21) otherwise panic("the surveyor is running")
	print("{total}\n")
	surveyor.handle.shutdown()
	surveyor.wait()
	return 0
end 'main'
```
```stdout
42
```
```exitcode
0
```

<!-- test: services.a-spawn-factory-argument-read-off-a-temporary-starts-once -->
A factory argument read out of a temporary's field keeps that temporary alive only for the read: the
`Holder` the argument was read from is released before the state is walked, so the `Settings` it held
has the service as its one owner.
```maxon
typealias Tally = int(0 to u64.max)

type Settings
	export var doubled as bool

	static function create(doubled bool) returns Self
		return Self{doubled: doubled}
	end 'create'
end 'Settings'

type Holder
	export var settings as Settings

	static function create(consumes settings Settings) returns Self
		return Self{settings: settings}
	end 'create'
end 'Holder'

service Surveyor
	var settings as Settings

	static function create(consumes settings Settings) returns Self
		return Self{settings: settings}
	end 'create'

	export function measure(n Tally) returns Tally
		return try n * 2 if self.settings.doubled else n otherwise panic("out of range")
	end 'measure'
end 'Surveyor'

function main() returns ExitCode
	let surveyor = spawn Surveyor.create(Holder.create(Settings.create(true)).settings.clone())
	let total = try await surveyor.measure(21) otherwise panic("the surveyor is running")
	print("{total}\n")
	surveyor.handle.shutdown()
	surveyor.wait()
	return 0
end 'main'
```
```stdout
42
```
```exitcode
0
```

<!-- test: services.a-message-argument-built-from-a-temporarys-field-crosses-once -->
A message argument built from a field read out of a temporary has one owner at the send: the temporary the
field was read from is released before the argument's graph is walked.
```maxon
typealias Tally = int(0 to u64.max)

type Settings
	export var doubled as bool

	static function create(doubled bool) returns Self
		return Self{doubled: doubled}
	end 'create'
end 'Settings'

type Holder
	export var settings as Settings

	static function create(settings Settings) returns Self
		return Self{settings: settings.clone()}
	end 'create'
end 'Holder'

service Keeper
	var kept as Tally

	static function create() returns Self
		return Self{kept: 0}
	end 'create'

	export function keep(mutates self, consumes holder Holder) returns Tally
		self.kept = try self.kept + 1 otherwise panic("out of range")
		return 42 if holder.settings.doubled else 0
	end 'keep'
end 'Keeper'

function main() returns ExitCode
	let keeper = spawn Keeper.create()
	let total = try await keeper.keep(Holder.create(Holder.create(Settings.create(true)).settings.clone())) otherwise panic("the keeper is running")
	print("{total}\n")
	keeper.handle.shutdown()
	keeper.wait()
	return 0
end 'main'
```
```stdout
42
```
```exitcode
0
```

<!-- test: services.a-send-inside-a-larger-expression-releases-only-what-its-arguments-built -->
The release at a send reaches only what its own argument list built. A field read before the send keeps
its temporary, a `try` fork inside the arguments hands its temporaries back before the release, and an
interpolated argument crosses as the one owner of its record.
```maxon
typealias Tally = int(0 to u64.max)

enum SetupError implements Error
	refused
end 'SetupError'

type Settings
	export var doubled as bool

	static function create(doubled bool) returns Self
		return Self{doubled: doubled}
	end 'create'
end 'Settings'

type Namer
	export var name as String

	static function create(name String) returns Self
		return Self{name: name.clone()}
	end 'create'
end 'Namer'

type Holder
	export var settings as Settings

	static function create(settings Settings) returns Self
		return Self{settings: settings.clone()}
	end 'create'
end 'Holder'

service Keeper
	var kept as Tally

	static function create() returns Self
		return Self{kept: 0}
	end 'create'

	export function keep(mutates self, consumes holder Holder, label String) returns Tally
		self.kept = try self.kept + 1 otherwise panic("out of range")
		return 42 if holder.settings.doubled and label.byteLength() == 5 else 0
	end 'keep'
end 'Keeper'

function parseSettings(text String) returns Settings throws SetupError
	if text.byteLength() != 2 'unknown'
		throw SetupError.refused
	end 'unknown'
	return Settings.create(true)
end 'parseSettings'

function main() returns ExitCode
	let keeper = spawn Keeper.create()
	let mark = Namer.create("ab").name.byteLength() as Tally
	let total = try await keeper.keep(Holder.create(try parseSettings(Namer.create("on").name) otherwise panic("the settings parse")), label: "{Namer.create("ab").name}cde") otherwise panic("the keeper is running")
	print("{mark} {total}\n")
	keeper.handle.shutdown()
	keeper.wait()
	return 0
end 'main'
```
```stdout
2 42
```
```exitcode
0
```

<!-- test: services.a-spawn-as-a-call-argument-releases-only-what-its-factory-built -->
A `spawn` written as one argument of a call releases what its factory's arguments built and nothing the
call's other arguments build after it.
```maxon
typealias Tally = int(0 to u64.max)

type Settings
	export var doubled as bool

	static function create(doubled bool) returns Self
		return Self{doubled: doubled}
	end 'create'
end 'Settings'

type Holder
	export var settings as Settings

	static function create(consumes settings Settings) returns Self
		return Self{settings: settings}
	end 'create'
end 'Holder'

service Surveyor
	var settings as Settings

	static function create(consumes settings Settings) returns Self
		return Self{settings: settings}
	end 'create'

	export function measure(n Tally) returns Tally
		return try n * 2 if self.settings.doubled else n otherwise panic("out of range")
	end 'measure'
end 'Surveyor'

function measureWith(surveyor Surveyor.handle, extra Holder) returns Tally
	let total = try await surveyor.measure(21) otherwise panic("the surveyor is running")
	surveyor.shutdown()
	return try total if extra.settings.doubled else total + 1 otherwise panic("out of range")
end 'measureWith'

function main() returns ExitCode
	let surveyor2 = spawn Surveyor.create(Holder.create(Settings.create(true)).settings.clone())
	let total = measureWith(surveyor2.handle, extra: Holder.create(Holder.create(Settings.create(false)).settings.clone()))
	print("{total}\n")
	surveyor2.handle.shutdown()
	surveyor2.wait()
	return 0
end 'main'
```
```stdout
43
```
```exitcode
0
```

<!-- test: services.a-var-string-sent-to-a-service-is-moved -->
A send moves the reference and consumes the sender's `var`.
```maxon
typealias Integer = int(i64.min to i64.max)

service Echo
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function shout(mutates self, text String) returns String
		self.count = try self.count + 1 otherwise panic("out of range")
		return "{text}!"
	end 'shout'
end 'Echo'

function main() returns ExitCode
	let h = spawn Echo.create()
	var word = "hello padded out long enough to heap allocate {1}"
	let loud = try await h.shout(word) otherwise "stopped"
	print("{loud}\n")
	print("{word}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/services.a-var-string-sent-to-a-service-is-moved.maxon:22:10: use of moved value 'word': its ownership moved to parameter 'text'
```

<!-- test: services.a-cell-resident-var-sent-to-a-service-is-moved -->
`word` lives in a cell because `fill` reassigns its parameter; the send takes the cell's contents.
```maxon
typealias Integer = int(i64.min to i64.max)

service Echo
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function shout(mutates self, text String) returns String
		self.count = try self.count + 1 otherwise panic("out of range")
		return "{text}!"
	end 'shout'
end 'Echo'

function fill(mutates dest String, n Integer)
	dest = "filled {n} padded out long enough to heap allocate"
end 'fill'

function main() returns ExitCode
	let h = spawn Echo.create()
	var word = "hello padded out long enough to heap allocate {1}"
	fill(word, n: 2)
	let loud = try await h.shout(word) otherwise "stopped"
	print("{loud}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
filled 2 padded out long enough to heap allocate!
```

<!-- test: services.a-cell-resident-var-read-after-a-send-is-use-after-move -->
The same cell-resident `var`, read after the send.
```maxon
typealias Integer = int(i64.min to i64.max)

service Echo
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function shout(mutates self, text String) returns String
		self.count = try self.count + 1 otherwise panic("out of range")
		return "{text}!"
	end 'shout'
end 'Echo'

function fill(mutates dest String, n Integer)
	dest = "filled {n} padded out long enough to heap allocate"
end 'fill'

function main() returns ExitCode
	let h = spawn Echo.create()
	var word = "hello padded out long enough to heap allocate {1}"
	fill(word, n: 2)
	let loud = try await h.shout(word) otherwise "stopped"
	print("{loud}\n")
	print("{word}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/services.a-cell-resident-var-read-after-a-send-is-use-after-move.maxon:27:10: use of moved value 'word': its ownership moved to parameter 'text'
```

<!-- test: services.a-var-reassigned-after-a-closure-captured-it-is-sent -->
The closure owns the value it captured, so the `var` reassigned afterwards holds a new value of its own, and that
value moves to the service while the closure goes on reading the first.
```maxon
typealias Integer = int(i64.min to i64.max)

service Echo
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function shout(mutates self, text String) returns String
		self.count = try self.count + 1 otherwise panic("out of range")
		return "{text}!"
	end 'shout'
end 'Echo'

function main() returns ExitCode
	let h = spawn Echo.create()
	var word = "hello padded out long enough to heap allocate {0}"
	let peek = function() gives word.byteLength()
	word = "second padded out long enough to heap allocate {1}"
	let loud = try await h.shout(word) otherwise "stopped"
	print("{loud} {peek()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
second padded out long enough to heap allocate 1! 47
```

<!-- test: services.error.a-cell-resident-var-a-closure-only-reads-cannot-be-sent -->
A closure that only READS a cell-resident `var` takes the cell's occupant, so sending the `var` afterwards is a
use after move.
```maxon
typealias Integer = int(i64.min to i64.max)

service Echo
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function shout(mutates self, text String) returns String
		self.count = try self.count + 1 otherwise panic("out of range")
		return "{text}!"
	end 'shout'
end 'Echo'

function opening() returns (String, Integer)
	return ("hello padded out long enough to heap allocate {1}", 1)
end 'opening'

function fill(mutates dest String, n Integer)
	dest = "filled {n} padded out long enough to heap allocate"
end 'fill'

function main() returns ExitCode
	let h = spawn Echo.create()
	var (word, _) = opening()
	fill(word, n: 2)
	let peek = function() gives word.byteLength()
	let loud = try await h.shout(word) otherwise "stopped"
	print("{loud} {peek()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:30:31: use of moved value 'word': its ownership moved to the closure that captures it
```

<!-- test: services.error.one-let-sent-twice-in-one-message-is-use-after-move -->
The first argument moves `b` into the message, so the second reads a moved value.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take2(mutates self, consumes a Box, consumes other Box)
		let ownedA = a
		let ownedOther = other
		self.seen = try self.seen + ownedA.n + ownedOther.n otherwise panic("out of range")
	end 'take2'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.take2(b, other: b) otherwise panic("a running service with room takes the send")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:27:24: use of moved value 'b': its ownership moved to parameter 'a'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.error.a-let-and-its-alias-sent-in-one-message-are-refused -->
`c` names the record `b` holds, so moving `b` into the message leaves `c` a second owner of it.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take2(mutates self, consumes a Box, consumes other Box)
		let ownedA = a
		let ownedOther = other
		self.seen = try self.seen + ownedA.n + ownedOther.n otherwise panic("out of range")
	end 'take2'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	let c = b
	try h.take2(b, other: c) otherwise panic("a running service with room takes the send")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:28:14: use of moved value 'b': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.error.a-sent-let-used-as-a-method-receiver-is-use-after-move -->
A sent `let` is gone from the send on, so calling a method on it reads a moved value.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function doubled() returns Integer
		return try self.n * 2 otherwise panic("out of range")
	end 'doubled'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.take(b) otherwise panic("a running service with room takes the send")
	return try b.doubled() as ExitCode otherwise panic("out of range")
end 'main'

public typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:31:13: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.error.a-sent-let-passed-to-an-async-call-is-use-after-move -->
A sent `let` is gone from the send on, so handing it to a coroutine reads a moved value.
```maxon
type Box
	export var n as Integer

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

service Svc
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function take(mutates self, consumes b Box)
		let ownedB = b
		self.seen = try self.seen + ownedB.n otherwise panic("out of range")
	end 'take'
end 'Svc'

function readIt(b Box) returns Integer
	Scheduler.yield()
	return b.n
end 'readIt'

function main() returns ExitCode
	let h = spawn Svc.create()
	let b = Box.create() as Box
	try h.take(b) otherwise panic("a running service with room takes the send")
	let p = async readIt(b)
	return try (await p) as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:32:23: use of moved value 'b': its ownership moved to parameter 'b'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-var-the-loop-iterates-is-not-sent-inside-the-loop -->
The `for` borrows the `var` `items` for the whole loop body, so the send, which would move `items` to the service while the loop still reads it, is refused where it is written, and the `break` after it does not help.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Words = Array with String

service Summer
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, consumes words Words) returns Integer
		for word in words 'each'
			self.total = try self.total + (word.byteLength() as Integer) otherwise panic("out of range")
		end 'each'
		return self.total
	end 'add'
end 'Summer'

function main() returns ExitCode
	let h = spawn Summer.create()
	var items = Words.create(0)
	items.push("first padded out long enough to heap allocate {1}")
	items.push("second padded out long enough to heap allocate {2}")
	for x in items 'each'
		let r = try await h.add(items) otherwise 0
		print("{r} {x}\n")
		break
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:27:27: 'items' is borrowed by the enclosing loop over 'items', which lends its elements while the body runs; loop over a copy: 'for x in items.clone()', or change it after the loop
```

<!-- test: error.a-var-the-loop-iterates-with-enumerated-is-not-sent-inside-the-loop -->
`items.enumerated()` makes the loop borrow `items` the same way, so the send of `items` inside the loop is refused the same way.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Words = Array with String

service Summer
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, consumes words Words) returns Integer
		for word in words 'each'
			self.total = try self.total + (word.byteLength() as Integer) otherwise panic("out of range")
		end 'each'
		return self.total
	end 'add'
end 'Summer'

function main() returns ExitCode
	let h = spawn Summer.create()
	var items = Words.create(0) as Words
	items.push("first padded out long enough to heap allocate {1}")
	items.push("second padded out long enough to heap allocate {2}")
	for (it, x) in items.enumerated() 'each'
		let r = try await h.add(items) otherwise 0
		print("{r} {x} {it}\n")
		break
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:27:27: 'items' is borrowed by the enclosing loop over 'items', which lends its elements while the body runs; loop over a copy: 'for x in items.clone()', or change it after the loop
```

<!-- test: services.a-var-the-loop-iterated-is-sent-after-the-loop -->
Once the loop has ended it holds nothing, so the `var` is the record's only owner again and the send moves it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Words = Array with String

service Summer
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, consumes words Words) returns Integer
		for word in words 'each'
			self.total = try self.total + (word.byteLength() as Integer) otherwise panic("out of range")
		end 'each'
		return self.total
	end 'add'
end 'Summer'

function main() returns ExitCode
	let h = spawn Summer.create()
	var items = Words.create(0) as Words
	items.push("first padded out long enough to heap allocate {1}")
	items.push("second padded out long enough to heap allocate {2}")
	var seen = 0 as Integer
	for x in items 'each'
		seen = try seen + (x.byteLength() as Integer) otherwise panic("out of range")
	end 'each'
	let r = try await h.add(items) otherwise 0
	print("{seen} {r}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
95 95
```

<!-- test: services.a-value-whose-field-a-closure-holds-is-refused-at-the-send -->
`inner` is moved out of `b` and a closure holds it, so `b` has lost that field and cannot be sent as a whole: the send is refused at the argument, because the part the closure holds would have two owners.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var n as Integer

	static function create() returns Self
		return Self{n: 7}
	end 'create'
end 'Inner'

type Outer
	export let inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create()}
	end 'create'
end 'Outer'

service Holder
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function take(mutates self, consumes b Outer) returns Integer
		let ownedB = b
		self.total = try self.total + ownedB.inner.n otherwise panic("out of range")
		return self.total
	end 'take'
end 'Holder'

function main() returns ExitCode
	let h = spawn Holder.create()
	let b = Outer.create() as Outer
	let inner = b.inner
	let peek = function() gives inner.n
	let r = try await h.take(b) otherwise 0
	return try (r + peek()) as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:39:27: 'b' lost 'b.inner', which was moved into variable 'inner' at line 37, so it cannot be used as a whole; use its other fields, or assign 'b.inner' again first
```

<!-- test: services.error.an-argument-whose-graph-holds-a-function-value-is-refused -->
A message argument whose record holds a function value cannot be walked across, and the refusal names the
function value.
```maxon
typealias Tally = int(0 to 1000)

typealias Op = function(Tally) returns Tally

type Job
	export var op as Op

	static function create(consumes op Op) returns Self
		return Self{op: op}
	end 'create'
end 'Job'

service Calc
	var count as Tally

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function run(mutates self, consumes j Job)
		let ownedJ = j
		self.count = ownedJ.op(self.count)
	end 'run'
end 'Calc'

function main() returns ExitCode
	let h = spawn Calc.create()
	try h.run(Job.create(function(n Tally) gives try n + 1 otherwise panic("out of range"))) otherwise panic("a running service with room takes the send")
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:21:18: the parameter 'j' of the message 'run' takes a 'Job', which cannot cross into a service: 'Op' is a function value, a closure that a message could call only by waiting on what it cannot see; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: services.error.a-function-valued-reply-is-refused -->
A reply is handed to another green thread too, and a function value is refused there by name.
```maxon
typealias Tally = int(0 to 1000)

typealias Op = function(Tally) returns Tally

service Maker
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function make() returns Op
		self.seen = self.seen + 1
		return function(n Tally) gives n + 1
	end 'make'
end 'Maker'

function main() returns ExitCode
	let h = spawn Maker.create()
	let op = try await h.make() otherwise panic("the maker is running")
	return try op(1) as ExitCode otherwise panic("op(1) is not an exit code")
end 'main'
```
```maxoncstderr
error E3217: specs/services/services.error.a-function-valued-reply-is-refused.maxon:13:18: the message 'make' replies with a 'Op', which cannot cross back to the sender: 'Op' is a function value, a closure that a message could call only by waiting on what it cannot see; reply with the value it is derived from
```

<!-- test: services.a-handle-bound-to-a-local-then-pushed-is-freed-once -->
A handle moved from a local into an array is owned by the array alone, so each is released once when the array goes.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias WorkerHandleArray = Array with Worker.owner

service Worker
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Integer) returns Integer
		self.total = try self.total + n otherwise panic("out of range")
		return self.total
	end 'add'
end 'Worker'

function main() returns ExitCode
	var workers = WorkerHandleArray.create(0)
	for _ in 1 to 4 'spawnThem'
		let w = spawn Worker.create()
		workers.push(w)
	end 'spawnThem'
	var sum = 0 as Integer
	for w in workers 'useThem'
		sum = try sum + (try await w.add(1) otherwise 0) otherwise panic("out of range")
	end 'useThem'
	if sum == 4 'allAnswered'
		for worker in workers.drain() 'workersDrained'
			worker.handle.shutdown()
			worker.wait()
		end 'workersDrained'
		return 42
	end 'allAnswered'
	for worker2 in workers.drain() 'workersDrained'
		worker2.handle.shutdown()
		worker2.wait()
	end 'workersDrained'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: services.an-array-of-handles-walks-with-its-iterator -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias WorkerHandleArray = Array with Worker.owner

service Worker
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, n Integer) returns Integer
		self.total = try self.total + n otherwise panic("out of range")
		return self.total
	end 'add'
end 'Worker'

function main() returns ExitCode
	var workers = WorkerHandleArray.create(0)
	for _ in 1 to 4 'spawnThem'
		let worker = spawn Worker.create()
		workers.push(worker)
	end 'spawnThem'
	var sum = 0 as Integer
	if workers.count() == 0 then panic("an array always yields an iterator")
	for (_, w) in workers.enumerated() 'walk'
		sum = try sum + (try await w.add(1) otherwise 0) otherwise panic("out of range")
	end 'walk'
	if sum == 4 'allSeen'
		for worker2 in workers.drain() 'workersDrained'
			worker2.handle.shutdown()
			worker2.wait()
		end 'workersDrained'
		return 42
	end 'allSeen'
	for worker3 in workers.drain() 'workersDrained'
		worker3.handle.shutdown()
		worker3.wait()
	end 'workersDrained'
	return 1
end 'main'
```
```exitcode
42
```

<!-- test: services.a-view-of-an-immutable-record-sent-to-a-service-is-sent -->
`v` is a `let` bound to a record with only `let` fields of a value type, so it is a value and crosses to the service; a second `let` elsewhere in the body changes nothing.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Point
	export let x as Count

	static function create(x Count) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function show(mutates self, consumes p Point) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.x
	end 'show'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var b = Box.create(1)
	b.n = 2
	let w = b
	print("{w.n}\n")
	let p = Point.create(7)
	let v = p
	let r = try await h.show(v) otherwise 0
	print("{r}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
2
7
```
```exitcode
0
```

<!-- test: services.error.a-var-sent-after-it-has-been-viewed-is-refused -->
`let w = b` moves `b` into `w`, as `let w = b` does, so `b` cannot be sent afterwards, even though `w` is not read again.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var b = Box.create(1) as Box
	b.n = 2
	let w = b
	print("{w.n}\n")
	let r = try await h.keep(b) otherwise 0
	print("{r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:31:27: use of moved value 'b': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.error.a-var-sent-after-it-has-been-viewed-and-read-afterwards-is-refused -->
`let w = b` moves `b` into `w`, which is read after the send, so the send of `b` is refused rather than leaving `w` reading a record the service now owns and writes.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var kept as Box

	static function create() returns Self
		return Self{kept: Box.create(0)}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.kept = p
		self.kept.n = 9
		return 0
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var b = Box.create(1) as Box
	b.n = 2
	let w = b
	let r = try await h.keep(b) otherwise 0
	print("{w.n} {r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:31:27: use of moved value 'b': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.a-text-field-read-through-a-view-is-sent-as-a-value -->
A `String` crosses to the service as a value, so a field read through a `let` may be sent after the record has been viewed.

```maxon
typealias Count = int(0 to 1000)

type Person
	export var name as String
	export var age as Count

	static function create(name String) returns Self
		return Self{name: name.clone(), age: 0}
	end 'create'
end 'Person'

service Greeter
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function greet(mutates self, name String) returns String
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return "hello {name}"
	end 'greet'
end 'Greeter'

function main() returns ExitCode
	let h = spawn Greeter.create()
	var b = Person.create("ada")
	b.age = 3
	let v = b
	let r = try await h.greet(v.name) otherwise ""
	print("{r} {v.age}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
hello ada 3
```
```exitcode
0
```

<!-- test: services.error.a-var-sent-after-a-field-of-it-has-been-viewed-is-refused -->
`let w = b.child` moves the field out of `b`, so `b` cannot be used as a whole, and so cannot be sent to the service, afterwards.
```maxon
typealias Count = int(0 to 1000)

type Inner
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Inner'

type Box
	export var child as Inner

	static function create(n Count) returns Self
		return Self{child: Inner.create(n)}
	end 'create'
end 'Box'

service Store
	var kept as Box

	static function create() returns Self
		return Self{kept: Box.create(0)}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.kept = p
		return 0
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var b = Box.create(1) as Box
	b.child.n = 2
	let w = b.child
	let r = try await h.keep(b) otherwise 0
	print("{w.n} {r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:38:27: 'b' lost 'b.child', which was moved into variable 'w' at line 37, so it cannot be used as a whole; use its other fields, or assign 'b.child' again first
```

<!-- test: services.error.a-var-a-ternary-view-may-name-sent-is-refused -->
`let w = b if b.n > c.n else c` moves `b` or `c` into `w`, so `c` cannot be sent to the service afterwards.
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var b = Box.create(1) as Box
	var c = Box.create(2) as Box
	b.n = 3
	c.n = 4
	let w = b if b.n > c.n else c
	let r = try await h.keep(c) otherwise 0
	print("{w.n} {r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:27: use of moved value 'c': its ownership moved to the result of a conditional or match
```

<!-- test: services.error.a-var-an-otherwise-view-may-name-sent-is-refused -->
`w` takes `spare` when the array has no element 0, so `spare` is lent to `w`, which is read after the send, and `spare` cannot be moved to the service.
```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var boxes = Boxes.create(0) as Boxes
	boxes.push(Box.create(1))
	var spare = Box.create(0) as Box
	spare.n = 2
	let w = try boxes.get(0) otherwise spare
	let r = try await h.keep(spare) otherwise 0
	print("{w.n} {r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:34:27: 'spare' is lent to 'w', which is still used at line 35, so 'spare' cannot be changed or moved here; change it after the last use of 'w', or copy what 'w' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.error.a-method-that-returns-its-plain-parameter-is-refused -->
A method of a record may not hand back a plain parameter: `pick` would return `b` itself, so a `var` that views the result could name a record later sent. The return is refused where it is written.
```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Picker
	let tag as Count

	static function create() returns Self
		return Self{tag: 0}
	end 'create'

	function pick(x Box) returns Box
		return x
	end 'pick'
end 'Picker'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let c = Picker.create()
	var b = Box.create(1) as Box
	b.n = 2
	let w = c.pick(b)
	let r = try await h.keep(b) otherwise 0
	print("{w.n} {r}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:20:10: 'x' is borrowed, not owned, so it cannot be moved into the return value; use 'x.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.error.a-var-a-match-view-may-name-sent-is-refused -->
One arm of the `match` gives `b`, which moves it into `w`, so `b` cannot be sent to the service afterwards.
```maxon
typealias Count = int(0 to 1000)

enum Side
	left
	right
end 'Side'

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let side = Side.left
	var b = Box.create(1) as Box
	var c = Box.create(2) as Box
	b.n = 3
	c.n = 4
	let w = match side 'which'
		left gives b
		right gives c
	end 'which'
	let r = try await h.keep(b) otherwise 0
	print("{w.n} {r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:41:27: use of moved value 'b': its ownership moved to the result of a conditional or match
```

<!-- test: services.error.an-array-an-element-view-reaches-sent-is-refused -->
`e` is lent an element of `boxes` and is read after the send, so the send, which would move `boxes`, is refused.
```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keepAll(mutates self, consumes p Boxes) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return try p.count() as Count otherwise panic("out of range")
	end 'keepAll'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var boxes = Boxes.create(0) as Boxes
	boxes.push(Box.create(1))
	let e = try boxes.get(0) otherwise return 1
	let r = try await h.keepAll(boxes) otherwise 0
	print("{e.n} {r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3186: <fragment>:32:30: 'boxes' is lent to 'e', which is still used at line 33, so 'boxes' cannot be changed or moved here; change it after the last use of 'e', or copy what 'e' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.an-array-a-loop-view-dead-before-the-send-is-sent -->
The `for` binder views an element of `boxes` only inside the loop and is not read after it, so the send after the loop is accepted.
```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keepAll(mutates self, consumes p Boxes) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return try p.count() as Count otherwise panic("out of range")
	end 'keepAll'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var boxes = Boxes.create(0) as Boxes
	boxes.push(Box.create(1))
	for e in boxes 'first'
		print("{e.n}\n")
		break
	end 'first'
	let r = try await h.keepAll(boxes) otherwise 0
	print("{r}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
1
1
```
```exitcode
0
```

<!-- test: services.error.a-var-viewed-earlier-in-a-loop-body-sent-later-in-it-is-refused -->
Inside one trip of the loop, `let w = b` moves `b` before the send, so the send is refused on every trip.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	for _ in 1 to 2 'each'
		var b = Box.create(1) as Box
		b.n = 2
		let w = b
		print("{w.n}\n")
		let r = try await h.keep(b) otherwise 0
		print("{r}\n")
	end 'each'
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:28: use of moved value 'b': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.error.a-var-viewed-then-handed-to-spawn-as-state-is-refused -->
The state `spawn` starts the service with is moved into it, so a `var` that `let w = b` has already moved cannot be that state.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Worker
	var held as Box

	static function create(consumes held Box) returns Self
		return Self{held: held}
	end 'create'

	export function bump(mutates self) returns Count
		self.held.n = try self.held.n + 1 otherwise panic("out of range")
		return self.held.n
	end 'bump'
end 'Worker'

function main() returns ExitCode
	var b = Box.create(1) as Box
	b.n = 2
	let w = b
	let h = spawn Worker.create(b)
	let r = try await h.bump() otherwise 0
	print("{w.n} {r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:30: use of moved value 'b': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.a-viewed-var-of-an-immutable-record-is-shared-with-the-service -->
`Box` has only `let` fields, so nothing can write its record: the send shares it with the service instead of moving it, and `w` stays valid. The service's reply reads the record, and `w` reads it after the send.

```maxon
typealias Count = int(i64.min to i64.max)

type Box
	export let n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, p frozen with Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var b = Box.create(1)
	b = Box.create(2)
	let w = b.clone()
	let r = try await h.keep(freeze(b)) otherwise 0
	print("{w.n} {r}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
2 2
```
```exitcode
0
```

<!-- test: services.error.a-ternary-arm-sent-inside-a-view-initializer-moves -->
The send inside `w`'s initializer moves whichever arm the ternary picks, exactly as it would inside a `let` initializer, so writing `a` afterwards is a use of a moved value.

```maxon
typealias Count = int(0 to 1000)

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function boxed(n Count) returns Box
	return Box.create(n)
end 'boxed'

function main() returns ExitCode
	let h = spawn Store.create()
	var a = Box.create(1) as Box
	a.n = 2
	var other = Box.create(3) as Box
	other.n = 4
	let flag = a.n > other.n
	let w = boxed(try await h.keep(a if flag else other) otherwise 0)
	a.n = 9
	print("{w.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:37:2: use of moved value 'a': its ownership moved to the result of a conditional or match
```

<!-- test: services.a-viewed-var-of-an-immutable-generic-instance-is-shared-with-the-service -->
`Cell with Count` has only a `let` field, so nothing can write its record: the send shares it with the service instead of moving it, and `w` stays valid. The service's reply reads the record, and `w` reads it after the send.

```maxon
typealias Count = int(i64.min to i64.max)

type Cell uses T
	export let v as T

	static function create(v T) returns Self where T implements Copyable
		return Self{v: v.clone()}
	end 'create'
end 'Cell'

typealias CountCell = Cell with Count

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, p frozen with CountCell) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.v
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var b = CountCell.create(1)
	b = CountCell.create(3)
	let w = b.clone()
	let r = try await h.keep(freeze(b)) otherwise 0
	print("{w.v} {r}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
3 3
```
```exitcode
0
```

<!-- test: services.a-viewed-var-of-an-immutable-union-is-shared-with-the-service -->
Every payload of `Note` is a `let`, so nothing can write its value: the send shares it with the service instead of moving it, and `w` stays valid. The service's reply reads the payload, and `w` reads it after the send.

```maxon
typealias Count = int(0 to 1000)

union Note
	text(body String)
	blank
end 'Note'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, n frozen with Note) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return match n 'note'
			text(body) gives try body.byteLength() as Count otherwise panic("out of range")
			blank gives 0
		end 'note'
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var n = Note.text("a")
	n = Note.text("bb")
	let w = n.clone()
	let r = try await h.keep(freeze(n)) otherwise 0
	let mine = match w 'note'
		text(body) gives try body.byteLength() as Count otherwise panic("out of range")
		blank gives 0
	end 'note'
	print("{r} {mine}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
2 2
```
```exitcode
0
```

<!-- test: services.error.a-var-pushed-into-an-array-is-not-sent-afterwards -->
Pushing `b` into the array moves it, so sending `b` afterwards is a use of a moved value (E3102) at the send.
```maxon
typealias Count = int(0 to 1000)

typealias Boxes = Array with Box

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var boxes = Boxes.create(0)
	var b = Box.create(1) as Box
	boxes.push(b)
	let r = try await h.keep(b) otherwise 0
	print("{r} {boxes.count()}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:32:27: use of moved value 'b': its ownership moved to parameter 'value'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: services.error.an-immutable-record-no-view-reaches-is-moved-by-the-send -->
`b`'s record is solely owned, so the send moves it even though its type has only `let` fields; the `let` of `other` reaches a different record and changes nothing, so reading `b` afterwards is a use of a moved value.

```maxon
typealias Count = int(i64.min to i64.max)

type Box
	export let n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let other = Box.create(7)
	let z = other
	var b = Box.create(1)
	b = Box.create(2)
	let r = try await h.keep(b) otherwise 0
	let after = b.n
	print("{after} {r} {z.n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/services/services.error.an-immutable-record-no-view-reaches-is-moved-by-the-send.maxon:32:14: use of moved value 'b': its ownership moved to parameter 'p'
```

<!-- test: services.an-otherwise-merge-of-two-fresh-records-is-sent -->
Both edges of the `try … otherwise` merge are records the calls just made, so `x` is solely owned and the send moves it, as it would a ternary of two fresh calls.

```maxon
typealias Count = int(0 to 1000)

enum MakeError implements Error
	refused
end 'MakeError'

type Box
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes p Box) returns Count
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return p.n
	end 'keep'
end 'Store'

function made(fail bool) returns Box throws MakeError
	if fail 'refuse'
		throw MakeError.refused
	end 'refuse'
	return Box.create(1)
end 'made'

function spare() returns Box
	return Box.create(2)
end 'spare'

function main() returns ExitCode
	let h = spawn Store.create()
	let x = try made(true) otherwise spare()
	let r = try await h.keep(x) otherwise 0
	print("{r}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```


<!-- test: error.a-spawn-of-a-hidden-generic-factory-is-not-exported -->
`Box.create` is unexported in `box/`, so `main.maxon`, outside it, cannot spawn through it, as it could not call it.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	let h = spawn box.Box.create(9 as box.Whole)
	return try await h.peek() otherwise 0 as ExitCode
end 'main'

// --- file: box/box.maxon
export typealias Whole = int(i64.min to i64.max)

export type Box uses T
	export var n as Whole

	static function create(x T) returns Self
		return Self{n: 1}
	end 'create'

	export function peek() returns Whole
		return self.n
	end 'peek'
end 'Box'
```
```maxoncstderr
error E3008: specs/services/error.a-spawn-of-a-hidden-generic-factory-is-not-exported.maxon:4:24: '(Box with T).create' is not exported from module box: mark it 'export' to use it from the project root
```

<!-- test: a-message-parameter-spelled-through-its-directory-keeps-its-brand -->
<!-- process: own -->
A message parameter spelled `lib.Names`, an alias of `Array with String` declared in `lib/`, carries the same brand as the value the sender builds from `lib.Names`, so the request's payload accepts it and the reply comes back.
```maxon
// --- file: lib/names.maxon
export typealias Names = Array with String

// --- file: main.maxon
service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function keep(mutates self, consumes names lib.Names) returns Count
		let added = names.count()
		self.seen = try self.seen + added otherwise panic("out of range")
		return self.seen
	end 'keep'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	var tags = lib.Names.create(0) as lib.Names
	tags.push("a")
	let got = try await h.keep(tags) otherwise panic("the store is open")
	h.handle.shutdown()
	h.wait()
	return try got as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
1
```

<!-- test: a-message-parameter-spelled-through-its-directory-as-a-struct-an-enum-and-an-interface -->
<!-- process: own -->
Message parameters spelled `lib.Item`, `lib.Mode` and `lib.Named`, a struct, an enum and an interface declared in `lib/`, resolve through their declaring directory, so each message is sent, handled and answered: 3 + 10 + 5.
```maxon
// --- file: lib/types.maxon
export type Item
	export let weight as Count

	export static function create(weight Count) returns Self
		return Self{weight: weight}
	end 'create'
end 'Item'

export enum Mode
	quiet
	loud
end 'Mode'

export interface Named requires service
	function label() returns Count
end 'Named'

export type Plate implements Named
	let code as Count

	export static function create(code Count) returns Self
		return Self{code: code}
	end 'create'

	export function label() returns Count
		return self.code
	end 'label'
end 'Plate'

// --- file: main.maxon
service Store
	var seen as Count

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function weigh(mutates self, consumes item lib.Item) returns Count
		let weight = item.weight
		self.seen = try self.seen + weight otherwise panic("out of range")
		return self.seen
	end 'weigh'

	export function volume(mode lib.Mode) returns Count
		return 10 if mode == lib.Mode.loud else 1
	end 'volume'

	export function tag(consumes plate lib.Named) returns Count
		return plate.label()
	end 'tag'
end 'Store'

function main() returns ExitCode
	let h = spawn Store.create()
	let weighed = try await h.weigh(lib.Item.create(3)) otherwise panic("the store is open")
	let loudness = try await h.volume(lib.Mode.loud) otherwise panic("the store is open")
	let tagged = try await h.tag(lib.Plate.create(5)) otherwise panic("the store is open")
	let result = try (weighed + loudness + tagged) as ExitCode otherwise panic("out of range")
	h.handle.shutdown()
	h.wait()
	return result
end 'main'
```
```exitcode
18
```

<!-- test: a-library-spawn-outside-a-default-starts-its-service-in-a-program-that-reaches-it -->
<!-- tier: stdlib -->
A library function whose body writes `spawn Probe.create()`, outside any default value, makes `Probe` a service in a
program that reaches that body: `main` calls `startProbe`, which gets its answer from the running service and ends it.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public typealias ProbeCount = int(i64.min to i64.max)

public service Probe
	var calls as ProbeCount

	public static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function ping(mutates self) returns ProbeCount
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return self.calls
	end 'ping'
end 'Probe'

public function startProbe() returns ProbeCount
	let probe = spawn Probe.create()
	let answer = try await probe.ping() otherwise 0
	probe.handle.shutdown()
	probe.wait()
	return answer
end 'startProbe'

// --- file: main.maxon
function main() returns ExitCode
	let total = try startProbe() + 41 otherwise panic("out of range")
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```

<!-- test: error.a-library-spawn-is-rejected-at-its-crossing-on-wasm -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A library body that spawns reaches the green-thread substrate exactly as a `spawn` in the program does, so on a
target with none the call that crosses into it is refused with `E3104` at its own span, naming the entry the
spawn lowers to. The scheduler install is never reached.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public typealias ProbeCount = int(0 to 1000)

public service Probe
	var calls as ProbeCount

	public static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function ping(mutates self) returns ProbeCount
		self.calls = try self.calls + 1 otherwise self.calls
		return self.calls
	end 'ping'
end 'Probe'

public function startProbe() returns ProbeCount
	let probe = spawn Probe.create()
	let calls = try await probe.ping() otherwise 0
	probe.handle.shutdown()
	probe.wait()
	return calls
end 'startProbe'

// --- file: main.maxon
function main() returns ExitCode
	return try (startProbe() + 41) as ExitCode otherwise 1
end 'main'
```
```maxoncstderr
error E3104: specs/services/error.a-library-spawn-is-rejected-at-its-crossing-on-wasm.maxon:28:14: 'startProbe' lowers to the runtime entry 'rt.service.new', which has no wasm32-wasi implementation
```

<!-- test: error.a-library-send-is-rejected-at-its-crossing-on-wasm -->
<!-- tier: stdlib -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A library body that sends a message to a service it was handed reaches the substrate the same way, so the call
into it is refused with `E3104` naming the reply cell the awaited send mints, beside the `spawn` the program itself writes.
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public typealias ProbeCount = int(0 to 1000)

public service Probe
	var calls as ProbeCount

	public static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function ping(mutates self) returns ProbeCount
		self.calls = try self.calls + 1 otherwise self.calls
		return self.calls
	end 'ping'
end 'Probe'

public function askProbe(probe Probe.handle) returns ProbeCount
	return try await probe.ping() otherwise 0
end 'askProbe'

// --- file: main.maxon
function main() returns ExitCode
	let probe = spawn Probe.create()
	let calls = askProbe(probe.handle)
	probe.handle.shutdown()
	probe.wait()
	return try calls as ExitCode otherwise 1
end 'main'
```
```maxoncstderr
error E3104: specs/services/error.a-library-send-is-rejected-at-its-crossing-on-wasm.maxon:24:14: 'spawn' lowers to the runtime entry 'rt.service.new', which has no wasm32-wasi implementation
error E3104: specs/services/error.a-library-send-is-rejected-at-its-crossing-on-wasm.maxon:25:14: 'askProbe' lowers to the runtime entry 'rt.service.reserve', which has no wasm32-wasi implementation
error E3104: specs/services/error.a-library-send-is-rejected-at-its-crossing-on-wasm.maxon:26:15: 'probe.handle.shutdown' lowers to the runtime entry 'rt.service.shutdown', which has no wasm32-wasi implementation
error E3104: specs/services/error.a-library-send-is-rejected-at-its-crossing-on-wasm.maxon:27:8: 'probe.wait' lowers to the runtime entry 'rt.service.stopped', which has no wasm32-wasi implementation
```

### A socket crosses into a service when its one owner sends it

A `TcpClient` owns an OS socket, and the socket's box counts its owners as every other record does, so the send's
walk can prove it sole: a connection the sender holds alone moves into the service, which then reads and writes it
from its own green thread. A connection some other owner still holds is refused by the same walk, before anything is
enqueued.

<!-- test: services.a-service-owns-a-moved-tcp-client-and-echoes-on-it -->
<!-- procs: 1 -->
The accepted connection is moved into `Echo.create`, so the service is its only owner. The service reads what the
peer sent on its own green thread and writes it back, until it has echoed all five bytes: a read answers what has
arrived, which may be a part of what was sent. The peer, still on `main`'s thread, reads the echo the same way. The
service's `finish` closes the connection when `main` ends the service.
```maxon
typealias Tally = int(0 to 1000000)

service Echo implements Ends
	var client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'

	export function serve(mutates self) returns Tally
		var total = 0 as Tally
		while total < 5 'gather'
			let chunk = try self.client.readSome(64) otherwise return 0
			_ = try self.client.send(String.from(chunk)) otherwise return 0
			total = try total + (chunk.count() as Tally) otherwise panic("out of range")
		end 'gather'
		return total
	end 'serve'

	function finish(consumes self)
		try self.client.close() otherwise ignore
	end 'finish'
end 'Echo'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	var out = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise panic("dial")
	var accepted = try listener.accept() otherwise panic("accept")
	try listener.close() otherwise ignore
	let echo = spawn Echo.create(accepted)
	let reply = try echo.serve() otherwise panic("serve")
	_ = try out.send("hello") otherwise panic("send")
	var heard = ""
	while heard.byteLength() < 5 'gatherEcho'
		let piece = try out.readSome(64) otherwise panic("read")
		heard = "{heard}{String.from(piece)}"
	end 'gatherEcho'
	let served = await reply
	print("{heard} {served}\n")
	try out.close() otherwise ignore
	echo.handle.shutdown()
	echo.wait()
	return 0
end 'main'
```
```stdout
hello 5
```
```exitcode
0
```

<!-- test: services.a-moved-tcp-client-works-on-another-processor -->
<!-- procs: 4 -->
The same hand-off with four processors, so the service's green thread can run on another OS thread than the one that
accepted the connection and registered the socket with the network poller. The poller's registration belongs to the
socket, not to a thread, so the service's `readSome` parks on it and is woken wherever it runs. Each side reads until
it has the bytes it waits for, because a read answers what has arrived, which may be a part of what was sent.
```maxon
typealias Tally = int(0 to 1000000)

service Echo implements Ends
	var client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'

	export function serve(mutates self) returns Tally
		var total = 0 as Tally
		while total < 13 'gather'
			let chunk = try self.client.readSome(64) otherwise return 0
			_ = try self.client.send(String.from(chunk)) otherwise return 0
			total = try total + (chunk.count() as Tally) otherwise panic("out of range")
		end 'gather'
		return total
	end 'serve'

	function finish(consumes self)
		try self.client.close() otherwise ignore
	end 'finish'
end 'Echo'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind")
	var out = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise panic("dial")
	var accepted = try listener.accept() otherwise panic("accept")
	try listener.close() otherwise ignore
	let echo = spawn Echo.create(accepted)
	let reply = try echo.serve() otherwise panic("serve")
	for word in ["one", "three", "seven"] 'eachWord'
		_ = try out.send(word) otherwise panic("send")
		var heard = ""
		while heard.byteLength() < word.byteLength() 'gatherEcho'
			let piece = try out.readSome(64) otherwise panic("read")
			heard = "{heard}{String.from(piece)}"
		end 'gatherEcho'
		print("{heard}\n")
	end 'eachWord'
	let served = await reply
	print("{served}\n")
	try out.close() otherwise ignore
	echo.handle.shutdown()
	echo.wait()
	return 0
end 'main'
```
```stdout
one
three
seven
13
```
```exitcode
0
```

<!-- test: deepmove.error.a-tcp-client-an-array-holds-is-refused-at-the-spawn -->
A `TcpClient` is an OS handle with one owner. `kept.push(accepted)` moves the accepted connection into the array, so handing `accepted` to the factory of the service afterwards reads a moved value (E3102): no second owner of the connection can meet the service.
```maxon
typealias Tally = int(0 to 1000000)

typealias Clients = Array with TcpClient

service Echo implements Ends
	var client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'

	export function serve(mutates self) returns Tally
		return 0
	end 'serve'
	function finish(consumes self)
		try self.client.close() otherwise ignore
	end 'finish'
end 'Echo'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var out = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise 'closedExit1'
		try listener.close() otherwise ignore
		return 2
	end 'closedExit1'
	let accepted = try listener.accept() otherwise 'closedExit2'
		try listener.close() otherwise ignore
		try out.close() otherwise ignore
		return 3
	end 'closedExit2'
	var kept = Clients.create(0)
	kept.push(accepted)
	let echo = spawn Echo.create(accepted)
	let reply = try echo.serve() otherwise 'closedExit3'
		for held in kept.drain() 'closeHeld'
			try held.close() otherwise ignore
		end 'closeHeld'
		try listener.close() otherwise ignore
		try out.close() otherwise ignore
		echo.handle.shutdown()
		echo.wait()
		return 4
	end 'closedExit3'
	let served = await reply
	try out.close() otherwise ignore
	print("{served} {kept.count()}\n")
	for held in kept.drain() 'closeHeld'
		try held.close() otherwise ignore
	end 'closeHeld'
	try listener.close() otherwise ignore
	echo.handle.shutdown()
	echo.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:34:31: use of moved value 'accepted': its ownership moved to parameter 'value'
```

<!-- test: deepmove.error.a-socket-adopted-by-two-tcp-clients-is-refused -->
<!-- tier: stdlib -->
`TcpClient.adopt` keeps the socket it is given, and the socket is an OS handle with one owner, so a second client over the same socket reads a moved value. Two clients, and so a socket box with several owners releasing from several green threads, cannot be built.
```maxon
typealias Tally = int(0 to 1000000)

service Echo implements Ends
	var client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'

	export function serve(mutates self) returns Tally
		return 0
	end 'serve'
	function finish(consumes self)
		try self.client.close() otherwise ignore
	end 'finish'
end 'Echo'

function main() returns ExitCode
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let socket = try __ManagedSocket.tcpConnect("127.0.0.1".addressableBytes(), port: listener.port(), milliseconds: 0) otherwise 'closedExit1'
		try listener.close() otherwise ignore
		return 2
	end 'closedExit1'
	let first = TcpClient.adopt(socket)
	let second = TcpClient.adopt(socket)
	let echo = spawn Echo.create(first)
	let reply = try echo.serve() otherwise 'closedExit2'
		try listener.close() otherwise ignore
		try second.close() otherwise ignore
		return 4
	end 'closedExit2'
	let served = await reply
	try second.close() otherwise ignore
	print("{served}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:26:31: use of moved value 'socket': its ownership moved to parameter 'socket'
```

<!-- test: services.error.a-tcp-client-may-not-be-held-at-an-interface-type -->
<!-- procs: 4 -->
A `Port` that holds a `TcpClient` cannot be put in a `Speaker` value, which drops what it holds: the client has a destructor, so it is ended only by calling one, and the conversion to the interface is refused (E3919) where the `Port` is built.
```maxon
typealias Tally = int(0 to 1000000)

interface Speaker requires service
	function speak(mutates self) returns Tally
end 'Speaker'

type Port implements Speaker
	var client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'

	function speak(mutates self) returns Tally
		let socketValue1 = try client.readSome(64) otherwise return 0
		let got = String.from(socketValue1)
		_ = try client.send(got) otherwise return 0
		return try got.byteLength() as Tally otherwise panic("out of range")
	end 'speak'
end 'Port'

service Stage
	var heard as Tally
	var speaker as Speaker

	static function create(consumes client TcpClient) returns Self
		var client = client
		return Self{heard: 0, speaker: Port.create(client)}
	end 'create'

	export function perform(mutates self) returns Tally
		self.heard = try self.heard + self.speaker.speak() otherwise panic("out of range")
		return self.heard
	end 'perform'
end 'Stage'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var out = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise 'connectRefused'
		try listener.close() otherwise ignore
		return 2
	end 'connectRefused'
	let accepted = try listener.accept() otherwise 'acceptRefused'
		try listener.close() otherwise ignore
		try out.close() otherwise ignore
		return 3
	end 'acceptRefused'
	try listener.close() otherwise ignore
	let stage = spawn Stage.create(accepted)
	let reply = try stage.perform() otherwise 'serveRefused'
		try out.close() otherwise ignore
		stage.handle.shutdown()
		stage.wait()
		return 4
	end 'serveRefused'
	_ = try out.send("interface") otherwise 'sendRefused'
		reply.cancel()
		try out.close() otherwise ignore
		stage.handle.shutdown()
		stage.wait()
		return 5
	end 'sendRefused'
	let heard = try out.readSome(64) otherwise 'readRefused'
		reply.cancel()
		try out.close() otherwise ignore
		stage.handle.shutdown()
		stage.wait()
		return 6
	end 'readRefused'
	let performed = await reply
	print("{String.from(heard)} {performed}\n")
	try out.close() otherwise ignore
	stage.handle.shutdown()
	stage.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:29:10: a value of 'Port' cannot be put in a 'Speaker' value, which drops what it holds: 'Port' holds 'TcpClient' in its field 'client'; 'TcpClient' has a destructor; a 'TcpClient' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: services.a-service-replies-with-a-connection-it-accepted -->
<!-- procs: 4 -->
A reply is walked after the handler's locals are released, so a connection the handler accepted and returns has no
other owner and crosses back to the caller, which reads and writes it on its own thread. The listener moved into the
service in the first place.
```maxon
typealias Tally = int(0 to 1000000)

service Acceptor implements Ends
	var listener as TcpListener
	var accepted as Tally

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener, accepted: 0}
	end 'create'

	export function next(mutates self) returns TcpClient throws NetworkError
		self.accepted = try self.accepted + 1 otherwise panic("out of range")
		return try self.listener.accept()
	end 'next'

	function finish(consumes self)
		try self.listener.close() otherwise ignore
	end 'finish'
end 'Acceptor'

function main() returns ExitCode
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let port = listener.port()
	let acceptor = spawn Acceptor.create(listener)
	let pending = try acceptor.next() otherwise 'acceptorEnded'
		acceptor.handle.shutdown()
		acceptor.wait()
		return 2
	end 'acceptorEnded'
	var out = try TcpClient.connect("127.0.0.1", port: port) otherwise 'refused3x23'
		var late = try await pending otherwise 'noConnection'
			acceptor.handle.shutdown()
			acceptor.wait()
			return 3
		end 'noConnection'
		try late.close() otherwise ignore
		acceptor.handle.shutdown()
		acceptor.wait()
		return 3
	end 'refused3x23'
	var served = try await pending otherwise 'outEnded'
		try out.close() otherwise ignore
		acceptor.handle.shutdown()
		acceptor.wait()
		return 4
	end 'outEnded'
	_ = try out.send("accepted") otherwise 'outEnded'
		try out.close() otherwise ignore
		try served.close() otherwise ignore
		acceptor.handle.shutdown()
		acceptor.wait()
		return 5
	end 'outEnded'
	let heard = try served.readSome(64) otherwise 'outEnded'
		try out.close() otherwise ignore
		try served.close() otherwise ignore
		acceptor.handle.shutdown()
		acceptor.wait()
		return 6
	end 'outEnded'
	print("{String.from(heard)}\n")
	try out.close() otherwise ignore
	try served.close() otherwise ignore
	acceptor.handle.shutdown()
	acceptor.wait()
	return 0
end 'main'
```
```stdout
accepted
```
```exitcode
0
```

<!-- test: services.a-service-replies-with-a-connection-it-dialled -->
<!-- procs: 4 -->
`TcpClient.connect` builds the client. A reply of its result is fresh, so the dialled connection has no other
owner and crosses back to the caller.
```maxon
typealias Tally = int(0 to 1000000)

service Dialer
	var port as NetworkPort
	var dialled as Tally

	static function create(port NetworkPort) returns Self
		return Self{port: port, dialled: 0}
	end 'create'

	export function next(mutates self) returns TcpClient throws NetworkError
		self.dialled = try self.dialled + 1 otherwise panic("out of range")
		return try TcpClient.connect("127.0.0.1", port: self.port)
	end 'next'
end 'Dialer'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let dialer = spawn Dialer.create(listener.port())
	let pending = try dialer.next() otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		dialer.handle.shutdown()
		dialer.wait()
		return 2
	end 'listenerEnded'
	var peer = try listener.accept() otherwise 'refused3x22'
		var late = try await pending otherwise 'noConnection'
			try listener.close() otherwise ignore
			dialer.handle.shutdown()
			dialer.wait()
			return 3
		end 'noConnection'
		try late.close() otherwise ignore
		try listener.close() otherwise ignore
		dialer.handle.shutdown()
		dialer.wait()
		return 3
	end 'refused3x22'
	var dialled = try await pending otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try peer.close() otherwise ignore
		dialer.handle.shutdown()
		dialer.wait()
		return 4
	end 'listenerEnded'
	_ = try peer.send("dialled") otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try peer.close() otherwise ignore
		try dialled.close() otherwise ignore
		dialer.handle.shutdown()
		dialer.wait()
		return 5
	end 'listenerEnded'
	let heard = try dialled.readSome(64) otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try peer.close() otherwise ignore
		try dialled.close() otherwise ignore
		dialer.handle.shutdown()
		dialer.wait()
		return 6
	end 'listenerEnded'
	print("{String.from(heard)}\n")
	try listener.close() otherwise ignore
	try peer.close() otherwise ignore
	try dialled.close() otherwise ignore
	dialer.handle.shutdown()
	dialer.wait()
	return 0
end 'main'
```
```stdout
dialled
```
```exitcode
0
```

<!-- test: services.a-reply-forwarded-to-a-sibling-crosses -->
A static that forwards to a sibling static is fresh when the sibling is: `Box.make(n)` hands back
the record `Box.makeExtra(n, extra:)` builds, so the handler may return it.
```maxon
typealias Tally = int(0 to 1000000)

type Box
	export var n as Tally

	static function make(n Tally) returns Self
		return makeExtra(n, extra: 0)
	end 'make'

	static function makeExtra(n Tally, extra Tally) returns Self
		return Self{n: try n + extra otherwise panic("out of range")}
	end 'makeExtra'
end 'Box'

service Maker
	var made as Tally

	static function create() returns Self
		return Self{made: 0}
	end 'create'

	export function next(mutates self) returns Box
		self.made = try self.made + 1 otherwise panic("out of range")
		return Box.make(self.made)
	end 'next'
end 'Maker'

function main() returns ExitCode
	let maker = spawn Maker.create()
	let box = try await maker.next() otherwise 'makerEnded'
		maker.handle.shutdown()
		maker.wait()
		return 1
	end 'makerEnded'
	print("{box.n}\n")
	maker.handle.shutdown()
	maker.wait()
	return 0
end 'main'
```
```stdout
1
```
```exitcode
0
```

<!-- test: services.a-send-of-a-record-forwarded-to-a-sibling-moves-in -->
A static that forwards to a sibling static is fresh when the sibling is, so the record it hands
back is the sole owner's to move into a service in a send.
```maxon
typealias Tally = int(0 to 1000000)

type Box
	export var n as Tally

	static function make(n Tally) returns Self
		return makeExtra(n, extra: 0)
	end 'make'

	static function makeExtra(n Tally, extra Tally) returns Self
		return try Self{n: n + extra} otherwise panic("out of range")
	end 'makeExtra'
end 'Box'

service Shelf
	var held as Box

	static function create() returns Self
		return Self{held: Box.make(0)}
	end 'create'

	export function keep(mutates self, consumes box Box)
		self.held = box
	end 'keep'

	export function total() returns Tally
		return self.held.n
	end 'total'
end 'Shelf'

function main() returns ExitCode
	let shelf = spawn Shelf.create()
	try shelf.keep(Box.make(7)) otherwise 'keepRefused'
		shelf.handle.shutdown()
		shelf.wait()
		return 1
	end 'keepRefused'

	let total = try await shelf.total() otherwise 'totalRefused'
		shelf.handle.shutdown()
		shelf.wait()
		return 2
	end 'totalRefused'

	print("{total}\n")
	shelf.handle.shutdown()
	shelf.wait()
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: error.a-factory-that-starts-a-promise-the-state-keeps-is-refused -->
The factory runs on whichever green thread takes the service's first turn, and a later message may run on another, so a
coroutine the factory leaves in the state would belong to a strand that no later message shares.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Napped = Promise with Integer

function forever() returns Integer
	sleep(ForeverMs)
	return 1
end 'forever'

service Sleeper
	var held as Napped

	static function create() returns Self
		return Self{held: async forever()}
	end 'create'

	export function arm() returns Integer
		Scheduler.yield()
		return 1
	end 'arm'
end 'Sleeper'

function main() returns ExitCode
	let s = spawn Sleeper.create()
	let r = try s.arm() otherwise panic("an open mailbox with room takes the send")
	let v = await r
	print("v={v}\n")
	s.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3216: specs/services/error.a-factory-that-starts-a-promise-the-state-keeps-is-refused.maxon:11:9: the state of the service 'Sleeper' holds a promise, and each message may run on another green thread while a coroutine belongs to the strand that started it: await the coroutine in the message that starts it, and keep its result
```

<!-- test: error.a-factory-that-fills-a-promise-array-the-state-keeps-is-refused -->
Every coroutine a factory pushes into an array the state keeps is a promise in the state.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Napped = Promise with Integer

typealias NapArray = Array with Napped

function forever() returns Integer
	sleep(ForeverMs)
	return 1
end 'forever'

service Sleepers
	var held as NapArray

	static function create(naps Count) returns Self
		var napping = NapArray.create(0)
		for _ in 0 upto naps 'eachNap'
			napping.push(async forever())
		end 'eachNap'
		return Self{held: napping}
	end 'create'

	export function napping() returns Count
		return self.held.count()
	end 'napping'
end 'Sleepers'

function main() returns ExitCode
	let s = spawn Sleepers.create(3)
	let n = try await s.napping() otherwise panic("the service is running")
	print("napping={n}\n")
	s.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3216: specs/services/error.a-factory-that-fills-a-promise-array-the-state-keeps-is-refused.maxon:13:9: the state of the service 'Sleepers' holds a promise, and each message may run on another green thread while a coroutine belongs to the strand that started it: await the coroutine in the message that starts it, and keep its result
```

<!-- test: services.a-factorys-prints-follow-the-spawners-until-the-spawner-waits -->
<!-- procs: 1 -->
The factory is the service's first act, not the spawner's: on one processor the spawner keeps running past `spawn`,
and the factory's output appears only once the spawner waits for the service.
```maxon
typealias Tally = int(0 to 1000000)

service Greeter
	var greeted as Tally

	static function create() returns Self
		print("factory runs\n")
		return Self{greeted: 1}
	end 'create'

	export function total() returns Tally
		return self.greeted
	end 'total'
end 'Greeter'

function main() returns ExitCode
	let g = spawn Greeter.create()
	print("spawn returned\n")
	let n = try await g.total() otherwise 'gEnded'
		g.handle.shutdown()
		g.wait()
		return 1
	end 'gEnded'
	print("total={n}\n")
	g.handle.shutdown()
	g.wait()
	return 0
end 'main'
```
```stdout
spawn returned
factory runs
total=1
```
```exitcode
0
```

<!-- test: services.a-generic-factory-runs-on-the-service-with-its-arguments -->
A generic factory keeps a managed argument at its type parameter and borrows a scalar one; both reach the factory on the
service's thread, and the one it keeps is the service's to release.
```maxon
typealias Whole = int(i64.min to i64.max)

service Box uses T
	var item as T
	var extra as Whole

	static function create(item T, extra Whole) returns Self where T implements Copyable
		return Self{item: item.clone(), extra: extra}
	end 'create'

	export function extraOf() returns Whole
		return self.extra
	end 'extraOf'
end 'Box'

function main() returns ExitCode
	let h = spawn Box.create("a label long enough to be a heap string", extra: 7)
	let n = try await h.extraOf() otherwise 'hEnded'
		h.handle.shutdown()
		h.wait()
		return 1
	end 'hEnded'
	print("{n}\n")
	h.handle.shutdown()
	h.wait()
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: services.a-spawn-starts-the-factory-it-names-on-the-service -->
The `spawn` of `create` and of `createCounted` runs the factory it names on the service's thread.
```maxon
typealias Whole = int(i64.min to i64.max)

service Sink
	var seen as Whole

	static function create(label String) returns Self
		if label.isEmpty() 'unlabelled'
			return Self{seen: 0}
		end 'unlabelled'
		return Self{seen: 1}
	end 'create'

	static function createCounted(count Whole) returns Self
		return Self{seen: count}
	end 'createCounted'

	export function total() returns Whole
		return self.seen
	end 'total'
end 'Sink'

function main() returns ExitCode
	let a = spawn Sink.create("a label long enough to be a heap string")
	let b = spawn Sink.createCounted(5)
	let first = try await a.total() otherwise 'aEnded'
		b.handle.shutdown()
		b.wait()
		a.handle.shutdown()
		a.wait()
		return 1
	end 'aEnded'
	let second = try await b.total() otherwise 'aEnded'
		b.handle.shutdown()
		b.wait()
		a.handle.shutdown()
		a.wait()
		return 2
	end 'aEnded'
	print("{first} {second}\n")
	a.handle.shutdown()
	a.wait()
	b.handle.shutdown()
	b.wait()
	return 0
end 'main'
```
```stdout
1 5
```
```exitcode
0
```

<!-- test: services.a-factory-with-defaults-and-labels-runs-on-the-service -->
Labels reorder the factory's arguments and defaults fill the omitted ones before the call crosses to the service's
thread, so the service starts from exactly the values an ordinary call would have bound.
```maxon
typealias Whole = int(i64.min to i64.max)

service Calc
	var value as Whole

	static function create(first Whole, scale Whole = 10, offset Whole = 1) returns Self
		return Self{value: try first * scale + offset otherwise panic("out of range")}
	end 'create'

	export function total() returns Whole
		return self.value
	end 'total'
end 'Calc'

function main() returns ExitCode
	let a = spawn Calc.create(3, offset: 5, scale: 2)
	let b = spawn Calc.create(4)
	let first = try await a.total() otherwise 'aEnded'
		b.handle.shutdown()
		b.wait()
		a.handle.shutdown()
		a.wait()
		return 1
	end 'aEnded'
	let second = try await b.total() otherwise 'aEnded'
		b.handle.shutdown()
		b.wait()
		a.handle.shutdown()
		a.wait()
		return 2
	end 'aEnded'
	print("{first} {second}\n")
	a.handle.shutdown()
	a.wait()
	b.handle.shutdown()
	b.wait()
	return 0
end 'main'
```
```stdout
11 41
```
```exitcode
0
```

<!-- test: services.a-factory-takes-ten-arguments-of-mixed-kinds-on-the-service -->
Ten arguments — integers, floats and a value held at an interface type — travel to the service's thread in the order and
register class the factory declares them in, and the interface value is released with its own witness.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias Area = float(f64.min to f64.max)

interface Shape requires service
	function area() returns Area
end 'Shape'

type Square implements Shape
	var side as Area

	static function create(side Area) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Area
		return self.side * self.side
	end 'area'
end 'Square'

service Plot
	var count as Whole
	var span as Area

	static function create(a Whole, b Area, consumes shape Shape, c Whole, d Area, e Whole, f Area, g Whole, h Area, i Whole) returns Self
		return Self{count: try a + c + e + g + i otherwise panic("out of range"), span: b + d + f + h + shape.area()}
	end 'create'

	export function show()
		print("{self.count} {self.span:.1}\n")
	end 'show'
end 'Plot'

function main() returns ExitCode
	let p = spawn Plot.create(1, b: 0.5, shape: Square.create(2.0), c: 2, d: 1.5, e: 3, f: 2.5, g: 4, h: 3.5, i: 5)
	try p.show() otherwise panic("an open mailbox with room takes the send")
	p.handle.shutdown()
	p.wait()
	return 0
end 'main'
```
```stdout
15 12.0
```
```exitcode
0
```

<!-- test: services.a-throwing-factory-that-succeeds-starts-the-service -->
A factory that throws is a throwing expression: the spawner parks until the factory has run on the new service's green
thread and then holds the handle. The factory's output therefore comes before anything the spawner prints after the
`spawn`.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

service Gate
	var open as Whole

	static function create(ok bool) returns Self throws StartError
		print("factory runs\n")
		if not ok 'closed'
			throw StartError.refused
		end 'closed'
		return Self{open: 1}
	end 'create'

	export function state() returns Whole
		return self.open
	end 'state'
end 'Gate'

function main() returns ExitCode
	let g = try spawn Gate.create(true) otherwise return 1
	print("spawn returned\n")
	let n = try await g.state() otherwise 'gEnded'
		g.handle.shutdown()
		g.wait()
		return 1
	end 'gEnded'
	print("state={n}\n")
	g.handle.shutdown()
	g.wait()
	return 0
end 'main'
```
```stdout
factory runs
spawn returned
state=1
```
```exitcode
0
```

<!-- test: services.a-throwing-factory-that-fails-throws-at-the-spawn -->
<!-- procs: 1 -->
A factory that throws starts no service: the spawner receives the factory's error, of the factory's own type, where it
wrote the `spawn`, and the mailbox the spawn made is gone with the handle that never came.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
	exhausted
end 'StartError'

service Gate
	var open as Whole

	static function create(code Whole) returns Self throws StartError
		print("factory runs\n")
		if code == 1 'refusing'
			throw StartError.refused
		end 'refusing' else if code == 2 'exhausting'
			throw StartError.exhausted
		end 'exhausting'
		return Self{open: code}
	end 'create'

	export function state() returns Whole
		return self.open
	end 'state'
end 'Gate'

function main() returns ExitCode
	let gate = try spawn Gate.create(2) otherwise (e) 'failed'
		print("handling\n")
		match e 'which'
			refused then print("refused\n")
			exhausted then print("exhausted\n")
		end 'which'
		return 0
	end 'failed'
	print("started\n")
	gate.handle.shutdown()
	gate.wait()
	return 1
end 'main'
```
```stdout
factory runs
handling
exhausted
```
```exitcode
0
```

<!-- test: services.a-throwing-factory-with-a-payload-error-reports-the-payload -->
A factory that throws a case of an error union carrying a payload, a heap string or an integer, hands that payload to the
spawner's handler, which matches the case and reads it.
```maxon
typealias Whole = int(i64.min to i64.max)

union StartError implements Error
	refused(reason String)
	exhausted(limit Whole)
end 'StartError'

service Gate
	var open as Whole

	static function create(code Whole) returns Self throws StartError
		if code == 1 'refusing'
			throw StartError.refused("the gate was refused for a reason long enough to be a heap string")
		end 'refusing' else if code == 2 'exhausting'
			throw StartError.exhausted(code * 21)
		end 'exhausting'
		return Self{open: code}
	end 'create'

	export function state() returns Whole
		return self.open
	end 'state'
end 'Gate'

function attempt(code Whole)
	let gate2 = try spawn Gate.create(code) otherwise (e) 'failed'
		match e 'which'
			refused(reason) then print("refused: {reason}\n")
			exhausted(limit) then print("exhausted at {limit}\n")
		end 'which'
		return
	end 'failed'
	print("started\n")
	gate2.handle.shutdown()
	gate2.wait()
end 'attempt'

function main() returns ExitCode
	attempt(1)
	attempt(2)
	return 0
end 'main'
```
```stdout
refused: the gate was refused for a reason long enough to be a heap string
exhausted at 42
```
```exitcode
0
```

<!-- test: services.a-throwing-factory-error-propagates-through-a-throwing-function -->
A function declared to throw the factory's error propagates it with `try spawn` like any throwing call, and its caller
handles it.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

service Gate
	var open as Whole

	static function create(ok bool) returns Self throws StartError
		if not ok 'closed'
			throw StartError.refused
		end 'closed'
		return Self{open: 1}
	end 'create'

	export function state() returns Whole
		return self.open
	end 'state'
end 'Gate'

function start(ok bool) returns Gate.owner throws StartError
	return try spawn Gate.create(ok)
end 'start'

function main() returns ExitCode
	let g = try start(true) otherwise return 1
	let n = try await g.state() otherwise 'stateRefused'
		g.handle.shutdown()
		g.wait()
		return 1
	end 'stateRefused'
	print("state={n}\n")
	g.handle.shutdown()
	g.wait()
	let h = try start(false) otherwise (e) 'failed'
		match e 'which'
			refused then print("refused\n")
		end 'which'
		return 0
	end 'failed'
	h.handle.shutdown()
	h.wait()
	return 1
end 'main'
```
```stdout
state=1
refused
```
```exitcode
0
```

<!-- test: services.a-throwing-factory-in-a-try-block-routes-to-the-block-handler -->
Inside a block-form `try`, a bare `spawn` of a throwing factory sends its error to the block's handler, as every other
throwing call there does.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

service Gate
	var open as Whole

	static function create(ok bool) returns Self throws StartError
		if not ok 'closed'
			throw StartError.refused
		end 'closed'
		return Self{open: 1}
	end 'create'

	export function state() returns Whole
		return self.open
	end 'state'
end 'Gate'

function main() returns ExitCode
	try 'starting'
		let g = spawn Gate.create(true)
		print("first started\n")
		g.handle.shutdown()
		g.wait()
		let h = spawn Gate.create(false)
		h.handle.shutdown()
		h.wait()
		print("unreachable\n")
	end 'starting' otherwise (e) 'failed'
		match e 'which'
			refused then print("refused\n")
		end 'which'
	end 'failed'
	return 0
end 'main'
```
```stdout
first started
refused
```
```exitcode
0
```

<!-- test: services.a-throwing-generic-factory-starts-a-generic-service -->
A generic service's throwing factory hands back the handle of the instantiation its arguments fix, and a failing one
throws its error at the spawn.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

service Box uses T
	var item as T
	var extra as Whole

	static function create(item T, extra Whole) returns Self throws StartError where T implements Copyable
		if extra < 0 'negative'
			throw StartError.refused
		end 'negative'
		return Self{item: item.clone(), extra: extra}
	end 'create'

	export function extraOf() returns Whole
		return self.extra
	end 'extraOf'
end 'Box'

function main() returns ExitCode
	let h = try spawn Box.create("a label long enough to be a heap string", extra: 7) otherwise return 1
	let n = try await h.extraOf() otherwise 'hEnded'
		h.handle.shutdown()
		h.wait()
		return 1
	end 'hEnded'
	print("{n}\n")
	h.handle.shutdown()
	h.wait()
	let box = try spawn Box.create(5, extra: -1) otherwise (e) 'failed'
		match e 'which'
			refused then print("refused\n")
		end 'which'
		return 0
	end 'failed'
	box.handle.shutdown()
	box.wait()
	return 1
end 'main'
```
```stdout
7
refused
```
```exitcode
0
```

<!-- test: services.a-throwing-generic-factory-releases-a-managed-argument-when-the-spawn-fails -->
A failing `spawn` of a generic service's throwing factory releases the managed `T` argument it consumed: the
factory throws before it builds the service, so nothing else owns the heap string.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

service Box uses T
	var item as T
	var extra as Whole

	static function create(item T, extra Whole) returns Self throws StartError where T implements Copyable
		if extra < 0 'negative'
			throw StartError.refused
		end 'negative'
		return Self{item: item.clone(), extra: extra}
	end 'create'

	export function extraOf() returns Whole
		return self.extra
	end 'extraOf'
end 'Box'

function main() returns ExitCode
	let box = try spawn Box.create("another label long enough to be a heap string", extra: -1) otherwise (e) 'failed'
		match e 'which'
			refused then print("refused\n")
		end 'which'
		return 0
	end 'failed'
	box.handle.shutdown()
	box.wait()
	return 1
end 'main'
```
```stdout
refused
```
```exitcode
0
```

<!-- test: services.a-throwing-factory-takes-ten-arguments-of-mixed-kinds-on-the-service -->
The spawner's wait costs the start record nothing: ten arguments — integers, floats and a value held at an interface
type — reach a throwing factory in the order and register class it declares them in, and one that fails releases the
interface value with its own witness.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias Area = float(f64.min to f64.max)

enum PlotError implements Error
	empty
end 'PlotError'

interface Shape requires service
	function area() returns Area
end 'Shape'

type Square implements Shape
	var side as Area

	static function create(side Area) returns Self
		return Self{side: side}
	end 'create'

	function area() returns Area
		return self.side * self.side
	end 'area'
end 'Square'

service Plot
	var count as Whole
	var span as Area

	static function create(a Whole, b Area, consumes shape Shape, c Whole, d Area, e Whole, f Area, g Whole, h Area, i Whole) returns Self throws PlotError
		if a < 0 'empty'
			throw PlotError.empty
		end 'empty'
		return try Self{count: a + c + e + g + i, span: b + d + f + h + shape.area()} otherwise panic("out of range")
	end 'create'

	export function summary() returns String
		return "{self.count} {self.span:.1}"
	end 'summary'
end 'Plot'

function main() returns ExitCode
	let p = try spawn Plot.create(1, b: 0.5, shape: Square.create(2.0), c: 2, d: 1.5, e: 3, f: 2.5, g: 4, h: 3.5, i: 5) otherwise return 1
	let line = try await p.summary() otherwise 'summaryRefused'
		p.handle.shutdown()
		p.wait()
		return 1
	end 'summaryRefused'
	print("{line}\n")
	p.handle.shutdown()
	p.wait()
	let second = try spawn Plot.create(-1, b: 0.5, shape: Square.create(2.0), c: 2, d: 1.5, e: 3, f: 2.5, g: 4, h: 3.5, i: 5) otherwise (e) 'failed'
		match e 'which'
			empty then print("empty\n")
		end 'which'
		return 0
	end 'failed'
	second.handle.shutdown()
	second.wait()
	return 1
end 'main'
```
```stdout
15 12.0
empty
```
```exitcode
0
```

<!-- test: services.error.a-message-that-spawns-a-throwing-factory-is-refused -->
A message handler that spawns a throwing factory waits on its own green thread for the factory to run, and that
wait is a blocking wait like any awaited reply: the handler would hold its own service while it waits for the
start, so the message is refused. The spawn belongs to `main` or to a coroutine of it, or the factory cannot
throw.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

service Worker
	var id as Whole

	static function create(ok bool) returns Self throws StartError
		if not ok 'closed'
			throw StartError.refused
		end 'closed'
		return Self{id: 7}
	end 'create'

	export function ident() returns Whole
		return self.id
	end 'ident'
end 'Worker'

service Manager
	var launched as Whole

	static function create() returns Self
		return Self{launched: 0}
	end 'create'

	export function launch(ok bool) returns Whole
		let worker = try spawn Worker.create(ok) otherwise return 0
		worker.shutdown()
		self.launched = self.launched + 1
		return self.launched
	end 'launch'
end 'Manager'

function main() returns ExitCode
	let manager = spawn Manager.create()
	let first = try await manager.launch(true) otherwise return 1
	print("{first}\n")
	manager.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/services/services.error.a-message-that-spawns-a-throwing-factory-is-refused.maxon:30:2: the message 'launch' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: services.a-service-spawns-a-service-and-hands-back-its-handle -->
A message handler may spawn a service whose factory cannot throw: the spawn answers with the handle at once and
nothing waits. The handler keeps no promise, hands the handle back in its reply, and the caller does the awaiting
against the new service itself.
```maxon
typealias Whole = int(i64.min to i64.max)

service Worker
	var id as Whole

	static function create(id Whole) returns Self
		return Self{id: id}
	end 'create'

	export function ident() returns Whole
		return self.id
	end 'ident'
end 'Worker'

typealias Workers = Array with Worker.owner
service Manager implements Ends
	var launched as Whole
	var workers as Workers

	static function create() returns Self
		return Self{launched: 0, workers: Workers.create(0)}
	end 'create'

	export function launch(mutates self, id Whole) returns Worker.handle
		self.launched = try self.launched + 1 otherwise panic("out of range")
		let worker = spawn Worker.create(id)
		let reachable = worker.handle
		self.workers.push(worker)
		return reachable
	end 'launch'
	function finish(consumes self)
		var owned = self.workers
		for worker in owned.drain() 'eachWorker'
			worker.shutdown()
		end 'eachWorker'
	end 'finish'
end 'Manager'

function main() returns ExitCode
	let manager = spawn Manager.create()
	let first = try await manager.launch(7) otherwise 'firstRefused'
		manager.handle.shutdown()
		manager.wait()
		return 1
	end 'firstRefused'
	let second = try await manager.launch(9) otherwise 'secondRefused'
		manager.handle.shutdown()
		manager.wait()
		return 1
	end 'secondRefused'
	let a = try await first.ident() otherwise 'firstIdentRefused'
		manager.handle.shutdown()
		manager.wait()
		return 1
	end 'firstIdentRefused'
	let b = try await second.ident() otherwise 'secondIdentRefused'
		manager.handle.shutdown()
		manager.wait()
		return 1
	end 'secondIdentRefused'
	print("{a} {b}\n")
	manager.handle.shutdown()
	manager.wait()
	return 0
end 'main'
```
```stdout
7 9
```
```exitcode
0
```

<!-- test: services.a-failed-factory-releases-its-arguments -->
A factory that throws leaves the arguments the spawn handed it where the start record held them, and the service's
thread releases them: a managed argument the factory only reads and one it keeps both end with the program's last
reference gone, and the leak gate reads zero.
```maxon
typealias Whole = int(i64.min to i64.max)

typealias WholeArray = Array with Whole

enum StartError implements Error
	refused
end 'StartError'

service Ledger
	var label as String
	var total as Whole

	static function create(consumes label String, consumes ids WholeArray) returns Self throws StartError
		if ids.count() == 0 'empty'
			throw StartError.refused
		end 'empty'
		return Self{label: label, total: ids.count() as Whole}
	end 'create'

	export function size() returns Whole
		return try (self.label.byteLength() as Whole) + self.total otherwise panic("out of range")
	end 'size'
end 'Ledger'

function attempt(consumes ids WholeArray) returns bool
	let started = try spawn Ledger.create("a label long enough to be a heap string", ids: ids) otherwise (e) 'failed'
		match e 'which'
			refused then print("refused\n")
		end 'which'

		return false
	end 'failed'

	started.handle.shutdown()
	started.wait()
	return true
end 'attempt'

function main() returns ExitCode
	let ids = WholeArray.create(0) as WholeArray
	_ = attempt(ids)
	var more = WholeArray.create(0) as WholeArray
	more.push(1)
	more.push(2)
	more.push(3)
	let kept = try spawn Ledger.create("a label long enough to be a heap string", ids: more) otherwise return 1
	let n = try await kept.size() otherwise 'sizeRefused'
		kept.handle.shutdown()
		kept.wait()
		return 1
	end 'sizeRefused'

	print("{n}\n")
	kept.handle.shutdown()
	kept.wait()
	return 0
end 'main'
```
```stdout
refused
42
```
```exitcode
0
```

<!-- test: error.a-throwing-factory-spawned-without-try-is-refused -->
A throwing factory is a throwing call: a `spawn` of one that nothing catches is E3057, as an unhandled call to any
throwing function is.
```maxon
typealias Whole = int(i64.min to i64.max)

enum StartError implements Error
	refused
end 'StartError'

service Gate
	var open as Whole

	static function create(ok bool) returns Self throws StartError
		if not ok 'closed'
			throw StartError.refused
		end 'closed'
		return Self{open: 1}
	end 'create'

	export function state() returns Whole
		return self.open
	end 'state'
end 'Gate'

function main() returns ExitCode
	let g = spawn Gate.create(true)
	g.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/services/error.a-throwing-factory-spawned-without-try-is-refused.maxon:24:21: throwing function requires try: 'create'
```

<!-- test: error.try-on-a-spawn-of-a-non-throwing-factory-is-refused -->
A `try` handles a failure, so a factory that cannot throw makes `try spawn` refused (E3944): a handler for a failure that never happens is removed with its `try`, as it is on any call that cannot fail.
```maxon
typealias Whole = int(i64.min to i64.max)

service Gate
	var open as Whole

	static function create() returns Self
		return Self{open: 1}
	end 'create'

	export function state() returns Whole
		return self.open
	end 'state'
end 'Gate'

function main() returns ExitCode
	let g = try spawn Gate.create() otherwise return 1
	g.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3944: <fragment>:17:10: 'spawn Gate.create()' cannot fail here, so this 'try' handles a failure that never happens; remove the 'try' and its handler
```

<!-- test: services.a-generic-body-spawns-a-generic-service-over-a-concrete-type-from-every-instantiation -->
Spawn sites that share one service and differ in what their spawner knows each start it from the layout of the instance
the arguments fix: two instantiations of a generic body and a concrete function all start `Worker with String`, and
every start sees its own arguments.
```maxon
typealias Whole = int(i64.min to i64.max)

service Worker uses T
	typealias Items = Array with T
	var items as Items
	var extra as Whole

	static function create(seed T, extra Whole) returns Self where T implements Copyable
		var items = Items.create(0)
		items.push(seed.clone())
		return Self{items: items, extra: extra}
	end 'create'

	export function total() returns Whole
		return try (self.items.count() as Whole) + self.extra otherwise panic("out of range")
	end 'total'
end 'Worker'

type Pool uses T
	typealias Items = Array with T
	var jobs as Items

	static function create() returns Self
		return Self{jobs: Items.create(0)}
	end 'create'

	function add(mutates self, job T) where T implements Copyable
		self.jobs.push(job.clone())
	end 'add'

	function launch() returns Whole
		let w = spawn Worker.create("a label long enough to be a heap string", extra: self.jobs.count() as Whole)
		let n = try await w.total() otherwise panic("the worker is running")
		w.handle.shutdown()
		w.wait()
		return n
	end 'launch'
end 'Pool'

typealias NumberPool = Pool with Whole

typealias WordPool = Pool with String

function plain() returns Whole
	let w = spawn Worker.create("another label long enough to be a heap string", extra: 100)
	let n = try await w.total() otherwise panic("the worker is running")
	w.handle.shutdown()
	w.wait()
	return n
end 'plain'

function main() returns ExitCode
	var numbers = NumberPool.create()
	numbers.add(1)
	numbers.add(2)
	var words = WordPool.create()
	words.add("a label long enough to be a heap string")
	print("{plain()} {numbers.launch()} {words.launch()}\n")
	return 0
end 'main'
```
```stdout
101 3 2
```
```exitcode
0
```

<!-- test: spawn-of-a-type-two-directories-export-starts-each-directorys-own-service -->
Directories `a/` and `b/` each export a `service Calc`, and each spawns the bare `Calc` of its own directory: the name resolves against the spawning file's directory, so each handle's `bump` runs in its own directory's service.
```maxon
// --- file: a/calc.maxon
export service Calc
	var count as ExitCode

	export static function create() returns Self
		return Self{count: 1}
	end 'create'

	export function bump(mutates self, by ExitCode) returns ExitCode
		self.count = try self.count + by otherwise panic("out of range")
		return self.count
	end 'bump'
end 'Calc'

export function runA() returns ExitCode
	let h = spawn Calc.create()
	let total = try await h.bump(2) otherwise 99
	h.handle.shutdown()
	h.wait()
	return total
end 'runA'

// --- file: b/calc.maxon
export service Calc
	var count as ExitCode

	export static function create() returns Self
		return Self{count: 10}
	end 'create'

	export function bump(mutates self, by ExitCode) returns ExitCode
		self.count = try self.count + by otherwise panic("out of range")
		return self.count
	end 'bump'
end 'Calc'

export function runB() returns ExitCode
	let h = spawn Calc.create()
	let total = try await h.bump(30) otherwise 99
	h.handle.shutdown()
	h.wait()
	return total
end 'runB'

// --- file: app/main.maxon
function main() returns ExitCode
	let direct = spawn a.Calc.create()
	let other = spawn b.Calc.create()
	let first = try await direct.bump(1) otherwise 99
	let second = try await other.bump(2) otherwise 99
	direct.handle.shutdown()
	direct.wait()
	other.handle.shutdown()
	other.wait()
	return try a.runA() + b.runB() + first + second otherwise panic("out of range")
end 'main'
```
```exitcode
57
```
