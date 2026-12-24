---
feature: runtime-park-waits
status: experimental
keywords: [Scheduler.quiesce, wait, yield, message, spawn factory, E3221, message signature]
category: concurrency
---

# A runtime park that waits on another party is a wait

## Documentation

`Scheduler.quiesce()` parks the caller until every other green thread is idle, so it waits on other parties, and a function that calls it waits: a message or spawn factory that reaches it is refused (E3221). While it parks, the behaviours queued on its own service, and every thread awaiting a reply from it, cannot run, so the quiet it is answered with is one its own hold creates, and the count it returns counts them as live. `main` and a plain coroutine hold nothing and may call it.

## Tests

<!-- test: runtime-park-waits.error.a-message-that-quiesces-is-refused -->
`settle` runs in `Settler`'s own message, so the behaviours queued on `Settler` cannot run while it parks, and the quiet it is answered with is one its own hold creates.

```maxon
typealias Tally = int(0 to u64.max)

service Settler has stopPolicy Drain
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
error E3221: specs/runtime-park-waits/runtime-park-waits.error.a-message-that-quiesces-is-refused.maxon:11:2: the message 'settle' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-spawn-factory-that-quiesces-is-refused -->
<!-- tier: stdlib -->
A spawn factory holds its own service while it runs, so it may not park either. The case calls the intrinsic itself, so the line the diagnostic cites is the case's own.

```maxon
typealias Tally = int(0 to u64.max)

service Booted has stopPolicy Drain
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
error E3221: specs/runtime-park-waits/runtime-park-waits.error.a-spawn-factory-that-quiesces-is-refused.maxon:7:2: the factory 'create' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-message-reaches-the-park-through-a-callee -->
<!-- tier: stdlib -->
`relay` waits through `drain`, a function that calls the park.

```maxon
typealias Tally = int(0 to u64.max)

function drain() returns Tally
	return __Builtins.gtQuiesce() as Tally
end 'drain'

service Relay has stopPolicy Drain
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
error E3221: specs/runtime-park-waits/runtime-park-waits.error.a-message-reaches-the-park-through-a-callee.maxon:15:2: the message 'relay' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'drain', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.a-main-may-quiesce -->
`main` holds no service, so it may park on the scheduler. The quiesce answers how many other green threads are still owned.
```maxon
function main() returns ExitCode
	let outstanding = Scheduler.quiesce()
	print("outstanding={outstanding}\n")
	return 0
end 'main'
```
```stdout
outstanding=0
```
```exitcode
0
```

<!-- test: runtime-park-waits.a-coroutine-of-main-may-quiesce -->
A coroutine of `main` holds no service either, so it may park on the scheduler. The quiesce answers how many other green threads are still owned, and `main`, parked in its `await` of the coroutine, is the one.
```maxon
typealias Tally = int(0 to u64.max)

function stress() returns Tally
	return Scheduler.quiesce() as Tally
end 'stress'

function main() returns ExitCode
	let job = async stress()
	let outstanding = await job
	print("outstanding={outstanding}\n")
	return 0
end 'main'
```
```stdout
outstanding=1
```
```exitcode
0
```

<!-- test: runtime-park-waits.error.a-message-returning-an-inline-ranged-int-is-refused-at-its-return-type -->
An `int(…)` spelled inline in a message's return type is not what the grammar takes in a return type, so the declaration is refused as any stray word there would be, and the compiler goes no further: a range is written as a `typealias` and the message returns that.

```maxon
typealias Money = int(i64.min to i64.max)

service Account has stopPolicy Drain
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
error E2010: <fragment>:11:43: Expected the end of the line but got '('
```

<!-- test: runtime-park-waits.error.a-message-taking-an-inline-ranged-int-is-refused-at-its-parameter -->
```maxon
typealias Money = int(i64.min to i64.max)

service Account has stopPolicy Drain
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
error E2010: <fragment>:11:32: Expected ')' but got '('
```

<!-- test: runtime-park-waits.error.a-message-returning-a-tuple-with-an-inline-ranged-element-is-refused -->
```maxon
typealias Money = int(i64.min to i64.max)

service Account has stopPolicy Drain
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
error E2010: <fragment>:11:46: Expected ')' but got '('
```

<!-- test: runtime-park-waits.error.a-message-returning-an-inline-function-type-is-refused -->
```maxon
typealias Money = int(i64.min to i64.max)

service Account has stopPolicy Drain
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

service Account has stopPolicy Drain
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
		account.stop()
		return 1
	end 'accountEnded'
	print("{narrowed} {balance} {second}\n")
	account.stop()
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

service Store has stopPolicy Drain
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

service Asker has stopPolicy Drain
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
	asker.stop()
	store.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:38:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'Probe.toString', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-coroutine-of-a-message-that-awaits-a-reply-through-interpolation-is-refused -->
`ask` starts and awaits `measure`, whose interpolation of a `Probe` awaits a reply of `Store`: the coroutine's wait is its message's, while `Asker` is held.

```maxon
// A message of Asker starts a coroutine that interpolates a Probe, whose toString awaits a reply of Store, and awaits the
// coroutine: the coroutine's park is the message's family's, while Asker is held.
export typealias Amount = int(0 to 1000000)

service Store has stopPolicy Drain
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

service Asker has stopPolicy Drain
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
	asker.stop()
	store.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:43:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'Probe.toString', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: runtime-park-waits.error.a-finish-that-awaits-a-reply-through-interpolation-is-refused -->
`finish` holds `Asker` while it runs, and its interpolation of a `Probe` awaits a reply of `Store`.

```maxon
// Asker's finish interpolates a Probe, whose toString awaits a reply of Store: a finish holds its service while it runs, so
// this is a wait on another party while Asker is held.
export typealias Amount = int(0 to 1000000)

service Store has stopPolicy Drain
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

service Asker implements Ends has stopPolicy Drain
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
	asker.stop()
	store.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:42:2: the finish 'finish' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'Probe.toString', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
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

service Store has stopPolicy Drain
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

service Asker has stopPolicy Drain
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
	asker.stop()
	store.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: <fragment>:38:2: the factory 'create' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'Probe.toString', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```
