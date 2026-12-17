---
feature: runtime-park-waits
status: experimental
keywords: [Scheduler.quiesce, CownTorture, wait, yield, message, spawn factory, modify, acquire, E3221, E3205, message signature]
category: concurrency
---

# A runtime park that waits on another party is a wait

## Documentation

`Scheduler.quiesce()` parks the caller until every other green thread is idle, and `CownTorture.violations` spawns green threads that acquire cowns and joins them. Both wait on other parties, so a function that calls either waits, and a message or spawn factory that reaches one is refused (E3221): while it parks, the behaviours queued on its own service, and every thread awaiting a reply from it, cannot run, so the quiet it is answered with is one its own hold creates, and the count it returns counts them as live. Inside a `modify` block, a one-call open or an `acquire` block they are refused (E3205), directly or through a callee. `main` and a plain coroutine hold nothing and may call them.

## Tests

<!-- test: runtime-park-waits.error.a-message-that-quiesces-is-refused -->
`settle` runs in `Settler`'s own message, so the behaviours queued on `Settler` cannot run while it parks, and the quiet it is answered with is one its own hold creates.

```maxon
typealias Tally = int(0 to u64.max)

service Settler
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function settle() returns Tally
		return Scheduler.quiesce() as Tally
	end 'settle'
end 'Settler'

function main() returns ExitCode
	let settler = spawn Settler.create()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/runtime-park-waits/runtime-park-waits.error.a-message-that-quiesces-is-refused.maxon:11:2: the message 'settle' may wait on another party (it awaits a reply from a service, waits for one to end, starts one whose factory throws, or calls what may, or what the check cannot see) while holding its own service; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-message-that-runs-the-cown-torture-is-refused -->
<!-- skip: language difference: minimaxon has no cown or when: a service is the unit of shared state, one message holds one service, and nothing acquires several services at once (docs/DIFFERENCES.md: There is no `acquire`, and no cown: a service is the unit of shared state) -->
`stress` joins the green threads the torture spawns while holding `Stresser`'s own service.

```maxon
typealias Tally = int(0 to u64.max)

service Stresser
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function stress() returns Tally
		return CownTorture.violations(4, workers: 2, rounds: 2) as Tally
	end 'stress'
end 'Stresser'

function main() returns ExitCode
	let stresser = spawn Stresser.create()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:11:18: the message 'stress' may wait (it calls 'violations', which joins the acquirers it spawns, at line 87) while holding its own service; call it from `main`, which holds no service
```

<!-- test: runtime-park-waits.error.a-spawn-factory-that-quiesces-is-refused -->
<!-- tier: stdlib -->
A spawn factory holds its own service while it runs, so it may not park either. The case calls the intrinsic itself, so the line the diagnostic cites is the case's own.

```maxon
typealias Tally = int(0 to u64.max)

service Booted
	var seen as Tally

	static function create() returns Self
		let parked = __Builtins.gtQuiesce()
		return Self{seen: parked as Tally}
	end 'create'
end 'Booted'

function main() returns ExitCode
	let booted = spawn Booted.create()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/runtime-park-waits/runtime-park-waits.error.a-spawn-factory-that-quiesces-is-refused.maxon:7:2: the factory 'create' may wait on another party (it awaits a reply from a service, waits for one to end, starts one whose factory throws, or calls what may, or what the check cannot see) while holding its own service; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-message-reaches-the-park-through-a-callee -->
<!-- tier: stdlib -->
`relay` waits through `drain`, a function that calls the park.

```maxon
typealias Tally = int(0 to u64.max)

function drain() returns Tally
	return __Builtins.gtQuiesce() as Tally
end 'drain'

service Relay
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function relay() returns Tally
		return drain()
	end 'relay'
end 'Relay'

function main() returns ExitCode
	let relay = spawn Relay.create()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/runtime-park-waits/runtime-park-waits.error.a-message-reaches-the-park-through-a-callee.maxon:15:2: the message 'relay' may wait on another party (it awaits a reply from a service, waits for one to end, starts one whose factory throws, or calls what may, or what the check cannot see) while holding its own service; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-quiesce-inside-a-modify-block-is-refused -->
<!-- skip: modify blocks are not supported in minimaxon -->
<!-- tier: stdlib -->
Another coroutine could run while the park waits, so `batch` may not stay open across it.

```maxon
typealias Tally = int(0 to u64.max)

type Batch
	export var done as Tally

	static function create() returns Batch
		return Self{done: 0}
	end 'create'
end 'Batch'

function main() returns ExitCode
	let batch = Batch.create() as Batch
	// TODO: modify blocks are not supported in minimaxon
	modify batch 'edit'
		batch.done = __Builtins.gtQuiesce() as Tally
	end 'edit'
	return 0
end 'main'
```
```maxoncstderr
error E3205: <fragment>:16:27: cannot wait inside 'edit'; another coroutine could run while 'batch' is open. Await before or after the block
```

<!-- test: runtime-park-waits.a-main-may-quiesce-and-run-the-cown-torture -->
<!-- skip: language difference: minimaxon has no cown or when: a service is the unit of shared state, one message holds one service, and nothing acquires several services at once (docs/DIFFERENCES.md: There is no `acquire`, and no cown: a service is the unit of shared state) -->
`main` holds no service, so it may park on the scheduler and join the torture's green threads. The torture answers 0 when mutual exclusion held, and the quiesce answers how many other green threads are still owned.

```maxon
function main() returns ExitCode
	let violations = CownTorture.violations(4, workers: 2, rounds: 2)
	let outstanding = Scheduler.quiesce()
	print("violations={violations} outstanding={outstanding}\n")
	return 0
end 'main'
```
```stdout
violations=0 outstanding=0
```
```exitcode
0
```

<!-- test: runtime-park-waits.a-a-coroutine-of-main-may-run-the-cown-torture -->
<!-- skip: language difference: minimaxon has no cown or when: a service is the unit of shared state, one message holds one service, and nothing acquires several services at once (docs/DIFFERENCES.md: There is no `acquire`, and no cown: a service is the unit of shared state) -->
A coroutine of `main` holds no service either, so it may run the torture.

```maxon
typealias Tally = int(0 to u64.max)

function stress() returns Tally
	return CownTorture.violations(4, workers: 2, rounds: 2) as Tally
end 'stress'

function main() returns ExitCode
	let job = async stress()
	let violations = await job
	print("violations={violations}\n")
	return 0
end 'main'
```
```stdout
violations=0
```
```exitcode
0
```

<!-- test: runtime-park-waits.error.a-message-returning-an-inline-ranged-int-is-refused-at-its-return-type -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
An `int(…)` spelled inline in a message's return type is the same E3005 a plain function gets, not a compiler fault: the message is refused where it is declared, so no request union is built for it.

```maxon
typealias Money = int(i64.min to i64.max)

service Account
	var balance as Money

	static function create(opening Money) returns Self
		return Self{balance: opening}
	end 'create'

	export function historySize() returns int(0 to u64.max)
		return 7
	end 'historySize'
end 'Account'

function main() returns ExitCode
	let account = spawn Account.create(1)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:40: Cannot use bare 'int' as a type. Define a typealias with range constraints, e.g., typealias MyInt = int(0 to 100)
```

<!-- test: runtime-park-waits.error.a-message-taking-an-inline-ranged-int-is-refused-at-its-parameter -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
typealias Money = int(i64.min to i64.max)

service Account
	var balance as Money

	static function create(opening Money) returns Self
		return Self{balance: opening}
	end 'create'

	export function deposit(by int(0 to 100))
		self.balance = self.balance + (by as Money)
	end 'deposit'
end 'Account'

function main() returns ExitCode
	let account = spawn Account.create(1)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:29: Cannot use bare 'int' as a type. Define a typealias with range constraints, e.g., typealias MyInt = int(0 to 100)
```

<!-- test: runtime-park-waits.error.a-message-returning-a-tuple-with-an-inline-ranged-element-is-refused -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (docs/DIFFERENCES.md: A syntax error is the grammar's) -->
```maxon
typealias Money = int(i64.min to i64.max)

service Account
	var balance as Money

	static function create(opening Money) returns Self
		return Self{balance: opening}
	end 'create'

	export function bounds() returns (Money, int(0 to 9))
		return (self.balance, 2)
	end 'bounds'
end 'Account'

function main() returns ExitCode
	let account = spawn Account.create(1)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:11:43: Cannot use bare 'int' as a type. Define a typealias with range constraints, e.g., typealias MyInt = int(0 to 100)
```

<!-- test: runtime-park-waits.error.a-message-returning-an-inline-function-type-is-refused -->
```maxon
typealias Money = int(i64.min to i64.max)

service Account
	var balance as Money

	static function create(opening Money) returns Self
		return Self{balance: opening}
	end 'create'

	export function step() returns function(Money) returns Money
		return function(n Money) gives n
	end 'step'
end 'Account'

function main() returns ExitCode
	let account = spawn Account.create(1)
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/runtime-park-waits/runtime-park-waits.error.a-message-returning-an-inline-function-type-is-refused.maxon:11:33: Expected 'Self', 'export', 'int', '(' or a name but got 'function'
```

<!-- test: runtime-park-waits.a-messages-with-aliased-signatures-register-and-answer -->
The same shapes written through a `typealias` register as messages and answer: a ranged return, a tuple return, and a ranged and a tuple parameter.

```maxon
typealias Money = int(i64.min to i64.max)

typealias Narrow = int(0 to 9)

typealias Pair = (Money, Narrow)

service Account
	var balance as Money

	static function create(opening Money) returns Self
		return Self{balance: opening}
	end 'create'

	export function narrowed(by Narrow) returns Narrow
		return by
	end 'narrowed'

	export function bounds() returns Pair
		return (self.balance, 2)
	end 'bounds'

	export function absorb(mutates self, pair Pair)
		let (amount, _) = pair
		self.balance = try self.balance + amount otherwise panic("out of range")
	end 'absorb'
end 'Account'

function main() returns ExitCode
	let account = spawn Account.create(5)
	let narrowed = try await account.narrowed(3) otherwise 0
	try account.absorb((10, 4)) otherwise ignore
	let (balance, second) = try await account.bounds() otherwise 'accountEnded'
		account.handle.shutdown()
		account.wait()
		return 1
	end 'accountEnded'
	print("{narrowed} {balance} {second}\n")
	account.handle.shutdown()
	account.wait()
	return 0
end 'main'
```
```stdout
3 15 2
```
```exitcode
0
```

<!-- test: runtime-park-waits.error.a-message-that-awaits-a-reply-through-interpolation-is-refused -->
`ask` interpolates a `Probe`, whose `toString` awaits a reply of `Store` while `Asker` is held.

```maxon
// A message of Asker interpolates a Probe, whose toString awaits a reply of Store: a wait on another party while Asker is
// held, reached through interpolation.
export typealias Amount = int(0 to 1000000)

service Store
	var n as Amount

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function get() returns Amount
		return self.n
	end 'get'
end 'Store'

type Probe
	var store as Store.handle

	static function make(consumes store Store.handle) returns Self
		return Self{store: store}
	end 'make'

	function toString() returns String
		let v = try await self.store.get() otherwise 0
		return "probe {v}"
	end 'toString'
end 'Probe'

service Asker
	var store as Store.handle

	static function create(consumes store Store.handle) returns Self
		return Self{store: store}
	end 'create'

	export function ask() returns Amount
		let p = Probe.make(self.store.clone())
		let text = "{p}"
		return try text.count() as Amount otherwise 0
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let store = spawn Store.create()
	let asker = spawn Asker.create(store.handle)
	print("{try await asker.ask() otherwise 0}\n")
	asker.handle.shutdown()
	asker.wait()
	store.handle.shutdown()
	store.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:38:2: the message 'ask' may wait on another party (it awaits a reply from a service, waits for one to end, starts one whose factory throws, or calls what may, or what the check cannot see) while holding its own service; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-coroutine-of-a-message-that-awaits-a-reply-through-interpolation-is-refused -->
`ask` starts and awaits `measure`, whose interpolation of a `Probe` awaits a reply of `Store`: the coroutine's wait is its message's, while `Asker` is held.

```maxon
// A message of Asker starts a coroutine that interpolates a Probe, whose toString awaits a reply of Store, and awaits the
// coroutine: the coroutine's park is the message's family's, while Asker is held.
export typealias Amount = int(0 to 1000000)

service Store
	var n as Amount

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function get() returns Amount
		return self.n
	end 'get'
end 'Store'

type Probe
	var store as Store.handle

	static function make(consumes store Store.handle) returns Self
		return Self{store: store}
	end 'make'

	function toString() returns String
		let v = try await self.store.get() otherwise 0
		return "probe {v}"
	end 'toString'
end 'Probe'

function measure(consumes p Probe) returns Amount
	let text = "{p}"
	return try text.count() as Amount otherwise 0
end 'measure'

service Asker
	var store as Store.handle

	static function create(consumes store Store.handle) returns Self
		return Self{store: store}
	end 'create'

	export function ask() returns Amount
		let pending = async measure(Probe.make(self.store.clone()))
		return await pending
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let store = spawn Store.create()
	let asker = spawn Asker.create(store.handle)
	print("{try await asker.ask() otherwise 0}\n")
	asker.handle.shutdown()
	asker.wait()
	store.handle.shutdown()
	store.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:43:2: the message 'ask' may wait on another party (it awaits a reply from a service, waits for one to end, starts one whose factory throws, or calls what may, or what the check cannot see) while holding its own service; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-finish-that-awaits-a-reply-through-interpolation-is-refused -->
`finish` holds `Asker` while it runs, and its interpolation of a `Probe` awaits a reply of `Store`.

```maxon
// Asker's finish interpolates a Probe, whose toString awaits a reply of Store: a finish holds its service while it runs, so
// this is a wait on another party while Asker is held.
export typealias Amount = int(0 to 1000000)

service Store
	var n as Amount

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function get() returns Amount
		return self.n
	end 'get'
end 'Store'

type Probe
	var store as Store.handle

	static function make(consumes store Store.handle) returns Self
		return Self{store: store}
	end 'make'

	function toString() returns String
		let v = try await self.store.get() otherwise 0
		return "probe {v}"
	end 'toString'
end 'Probe'

service Asker implements Ends
	var store as Store.handle

	static function create(consumes store Store.handle) returns Self
		return Self{store: store}
	end 'create'

	export function ping() returns Amount
		return 1
	end 'ping'

	function finish(consumes self)
		let p = Probe.make(self.store.clone())
		print("{p}\n")
	end 'finish'
end 'Asker'

function main() returns ExitCode
	let store = spawn Store.create()
	let asker = spawn Asker.create(store.handle)
	print("{try await asker.ping() otherwise 0}\n")
	asker.handle.shutdown()
	asker.wait()
	store.handle.shutdown()
	store.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:42:2: the finish 'finish' may wait on another party (it awaits a reply from a service, waits for one to end, starts one whose factory throws, or calls what may, or what the check cannot see) while holding its own service; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-factory-that-throws-and-awaits-a-reply-through-interpolation-is-refused -->
A factory that throws runs where the spawn is, in `main` here, and holds `Asker`'s service while it runs: its interpolation of a `Probe` awaits a reply of `Store`.

```maxon
// A factory that throws runs where the spawn is: Asker's factory interpolates a Probe, whose toString awaits a reply of
// Store. The factory holds Asker's service while it runs, wherever it runs.
export typealias Amount = int(0 to 1000000)

enum Refused implements Error
	never
end 'Refused'

service Store
	var n as Amount

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function get() returns Amount
		return self.n
	end 'get'
end 'Store'

type Probe
	var store as Store.handle

	static function make(consumes store Store.handle) returns Self
		return Self{store: store}
	end 'make'

	function toString() returns String
		let v = try await self.store.get() otherwise 0
		return "probe {v}"
	end 'toString'
end 'Probe'

service Asker
	var seen as Amount

	static function create(store Store.handle) returns Self throws Refused
		let p = Probe.make(store.clone())
		let text = "{p}"
		if text.count() == 0 then throw Refused.never
		return Self{seen: try text.count() as Amount otherwise 0}
	end 'create'

	export function shown() returns Amount
		return self.seen
	end 'shown'
end 'Asker'

function main() returns ExitCode
	let store = spawn Store.create()
	let asker = try spawn Asker.create(store.handle) otherwise panic("refused")
	print("{try await asker.shown() otherwise 0}\n")
	asker.handle.shutdown()
	asker.wait()
	store.handle.shutdown()
	store.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:38:2: the factory 'create' may wait on another party (it awaits a reply from a service, waits for one to end, starts one whose factory throws, or calls what may, or what the check cannot see) while holding its own service; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```
