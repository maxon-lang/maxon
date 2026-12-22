---
feature: service-handle-cycles
status: experimental
keywords: [service, handle, cycle, owner, shutdown, closure, interface]
category: memory-safety
---

# A service's state may hold a handle to its own type

## Documentation

A service has one owner, and its handles own nothing: the scope that holds the owner ends the service (`shutdown()` and
`wait()`), and a handle sent to an ended service fails with `serviceStopped`. A service whose state holds a handle to itself,
directly, in a union payload or a container element, through the handles of other services, or through an interface handle
whose conformers include it, therefore keeps nothing alive that its owner has not ended: it runs, sends through the held
handle, and is ended like any other. `E4014` is only a type no value of which can exist, since making one needs another
first, which a handle never does.

A function value holds what its closure captured, so a service state that holds one may hold a handle to a service that
reaches the state's own service, and a generic instance built at a type parameter of another generic (a `Wrap with T` that
hands out a `Gen with T` as a `Sink`) may hold the handle of any service. Both end with the owner of the service that holds
them. A message does not call through a function value, nor through an interface that does not declare `requires service`
(`E3221`): what it could call may wait on another party.

A handle that a message carries is not state: it lives only until the message returns, and a chain of services each holding
the next one's handle is an ordinary program.

## Tests

<!-- test: a-service-holding-a-handle-to-its-own-type-is-ended-by-its-owner -->
`Echo` keeps a handle to itself in a union payload and sends through it: `relay` bumps its own count by way of the
held handle. A handle keeps nothing alive, so `main` ends the service and nothing is left.

```maxon
typealias Tally = int(0 to u64.max)

union Link
	none
	to(peer Echo.handle)
end 'Link'

service Echo
	var count as Tally
	var link as Link

	static function create() returns Self
		return Self{count: 0, link: Link.none}
	end 'create'

	export function adopt(mutates self, consumes peer Echo.handle)
		self.link = Link.to(peer)
	end 'adopt'

	export function bump(mutates self, by Tally)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'

	export function relay(by Tally) returns Tally
		match self.link 'which'
			to(peer) then try peer.bump(by) otherwise ignore
			none then return 0
		end 'which'
		return by
	end 'relay'

	export function total() returns Tally
		return self.count
	end 'total'
end 'Echo'

function main() returns ExitCode
	let echo = spawn Echo.create()
	try echo.adopt(echo.handle) otherwise ignore
	let relayed = try await echo.relay(3) otherwise 0
	let total = try await echo.total() otherwise 0
	print("{relayed} {total}\n")
	echo.handle.shutdown()
	echo.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3
```

<!-- test: a-service-holding-its-own-handle-in-an-array-is-ended-by-its-owner -->
A handle kept in a container is held the same way: `Echo` keeps two handles to itself in an array and a relay bumps its
count once through each.

```maxon
typealias Tally = int(0 to u64.max)

typealias EchoHandleArray = Array with Echo.handle

service Echo
	var count as Tally
	var receivers as EchoHandleArray

	static function create() returns Self
		return Self{count: 0, receivers: EchoHandleArray.create(0)}
	end 'create'

	export function attach(mutates self, consumes receiver Echo.handle)
		self.receivers.push(receiver)
	end 'attach'

	export function bump(mutates self, by Tally)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'

	export function relay(by Tally) returns Tally
		for receiver in self.receivers 'each'
			try receiver.bump(by) otherwise ignore
		end 'each'
		return by
	end 'relay'

	export function total() returns Tally
		return self.count
	end 'total'
end 'Echo'

function main() returns ExitCode
	let echo = spawn Echo.create()
	try echo.attach(echo.handle) otherwise ignore
	try echo.attach(echo.handle) otherwise ignore
	let relayed = try await echo.relay(2) otherwise 0
	let total = try await echo.total() otherwise 0
	print("{relayed} {total}\n")
	echo.handle.shutdown()
	echo.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 4
```

<!-- test: two-services-holding-each-others-handles-are-ended-by-their-owners -->
`Ping` holds `Pong`'s handle and `Pong` holds `Ping`'s. Each kick reaches the other service through the held handle,
and `main` ends both.

```maxon
typealias Tally = int(0 to u64.max)

typealias PongHandleArray = Array with Pong.handle

typealias PingHandleArray = Array with Ping.handle

service Ping
	var peers as PongHandleArray
	var seen as Tally

	static function create() returns Self
		return Self{peers: PongHandleArray.create(0), seen: 0}
	end 'create'

	export function meet(mutates self, consumes peer Pong.handle)
		self.peers.push(peer)
	end 'meet'

	export function hit(mutates self, by Tally)
		self.seen = try self.seen + by otherwise panic("out of range")
	end 'hit'

	export function kick(by Tally) returns Tally
		for peer in self.peers 'each'
			try peer.hit(by) otherwise ignore
		end 'each'
		return by
	end 'kick'

	export function total() returns Tally
		return self.seen
	end 'total'
end 'Ping'

service Pong
	var peers as PingHandleArray
	var seen as Tally

	static function create() returns Self
		return Self{peers: PingHandleArray.create(0), seen: 0}
	end 'create'

	export function meet(mutates self, consumes peer Ping.handle)
		self.peers.push(peer)
	end 'meet'

	export function hit(mutates self, by Tally)
		self.seen = try self.seen + by otherwise panic("out of range")
	end 'hit'

	export function kick(by Tally) returns Tally
		for peer in self.peers 'each'
			try peer.hit(by) otherwise ignore
		end 'each'
		return by
	end 'kick'

	export function total() returns Tally
		return self.seen
	end 'total'
end 'Pong'

function main() returns ExitCode
	let ping = spawn Ping.create()
	let pong = spawn Pong.create()
	try ping.meet(pong.handle) otherwise ignore
	try pong.meet(ping.handle) otherwise ignore
	let first = try await ping.kick(1) otherwise 0
	let second = try await pong.kick(2) otherwise 0
	let pongSeen = try await pong.total() otherwise 0
	let pingSeen = try await ping.total() otherwise 0
	print("{first} {second} {pingSeen} {pongSeen}\n")
	ping.handle.shutdown()
	ping.wait()
	pong.handle.shutdown()
	pong.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 2 1
```

<!-- test: a-service-holding-an-interface-handle-it-conforms-to-is-ended-by-its-owner -->
`Hub` conforms to `Listener` and keeps `Listener` handles, one of which addresses `Hub` itself: an announcement reaches
the hub through its own handle.

```maxon
typealias Tally = int(0 to u64.max)

typealias ListenerHandleArray = Array with Listener.handle

interface Listener
	function note(mutates self, by Tally)
end 'Listener'

service Hub implements Listener
	var count as Tally
	var listeners as ListenerHandleArray

	static function create() returns Self
		return Self{count: 0, listeners: ListenerHandleArray.create(0)}
	end 'create'

	export function note(mutates self, by Tally)
		self.count = try self.count + by otherwise panic("out of range")
	end 'note'

	export function subscribe(mutates self, consumes listener Listener.handle)
		self.listeners.push(listener)
	end 'subscribe'

	export function announce(by Tally) returns Tally
		for listener in self.listeners 'each'
			try listener.note(by) otherwise ignore
		end 'each'
		return by
	end 'announce'

	export function total() returns Tally
		return self.count
	end 'total'
end 'Hub'

function main() returns ExitCode
	let hub = spawn Hub.create()
	try hub.subscribe(hub.handle) otherwise ignore
	let announced = try await hub.announce(4) otherwise 0
	let total = try await hub.total() otherwise 0
	print("{announced} {total}\n")
	hub.handle.shutdown()
	hub.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4 4
```

<!-- test: a-generic-that-expands-with-every-instantiation-is-refused-in-a-services-state-without-walking-it -->
`Rec` holds a `Rec` over `Rec with T`, so every instantiation names a larger one. A service whose state holds `Rec with Tally`
makes the compiler read that state's graph for a promise; a walk over an instantiated type reads a field whose declaration
grows without bound (`fieldTypeGrowsItsOwner`, the test E3184 itself applies) as its declared type instead of expanding it, so
the refusal of the declaration (E3184) arrives at once whatever order the files are read in.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyRec = Rec with Tally

type Rec uses T
	typealias Wrapped = Rec with (Rec with T)
	var x as Wrapped
	var y as T

	static function create(y T) returns Self
		return Self{x: Wrapped.create(Rec.create(y), y: Rec.create(y)), y: y}
	end 'create'
end 'Rec'

service Sv
	var r as TallyRec

	static function create() returns Self
		return Self{r: TallyRec.create(0)}
	end 'create'

	export function touch(mutates self)
		self.r = TallyRec.create(1)
	end 'touch'
end 'Sv'

function main() returns ExitCode
	let sv = spawn Sv.create()
	sv.handle.shutdown()
	sv.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3184: <fragment>:8:11: field 'x' of generic type 'Rec' is declared 'Rec.Wrapped', which holds 'Rec' again over a type built from its own type parameters: instantiating it would nest without end. Declare the field over the type's own parameters, or remove the recursion
```

<!-- test: a-service-keeping-a-closure-that-captures-its-own-handle-is-ended-by-its-owner -->
A function value holds what its closure captured: `attach` stores a closure that captures `Echo`'s own handle. The
service ends with `main`'s `shutdown` and the closure is freed with its state.

```maxon
typealias Tally = int(0 to u64.max)

typealias Notifier = function(Tally) returns Tally

function quiet(by Tally) returns Tally
	return by
end 'quiet'

function forward(target Echo.handle, by Tally) returns Tally
	try target.bump(by) otherwise ignore
	return by
end 'forward'

service Echo
	var count as Tally
	var notify as Notifier

	static function create() returns Self
		return Self{count: 0, notify: quiet}
	end 'create'

	export function bump(mutates self, by Tally)
		self.count = try self.count + by otherwise panic("out of range")
	end 'bump'

	export function attach(mutates self, consumes me Echo.handle)
		self.notify = function(by Tally) gives forward(me, by: by)
	end 'attach'

	export function total() returns Tally
		return self.count
	end 'total'
end 'Echo'

function main() returns ExitCode
	let echo = spawn Echo.create()
	try echo.attach(echo.handle) otherwise ignore
	try echo.bump(2) otherwise ignore
	let total = try await echo.total() otherwise 0
	print("{total}\n")
	echo.handle.shutdown()
	echo.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2
```

<!-- test: two-services-keeping-closures-that-capture-each-others-handles-are-ended-by-their-owners -->
`Ping` keeps a closure over `Pong`'s handle and `Pong` keeps one over `Ping`'s. Both services end when `main` ends
them.

```maxon
typealias Tally = int(0 to u64.max)

typealias Notifier = function(Tally) returns Tally

function quiet(by Tally) returns Tally
	return by
end 'quiet'

function nudgePong(target Pong.handle, by Tally) returns Tally
	try target.poke(by) otherwise ignore
	return by
end 'nudgePong'

function nudgePing(target Ping.handle, by Tally) returns Tally
	try target.poke(by) otherwise ignore
	return by
end 'nudgePing'

service Ping
	var hook as Notifier
	var poked as Tally

	static function create() returns Self
		return Self{hook: quiet, poked: 0}
	end 'create'

	export function poke(mutates self, by Tally)
		self.poked = try self.poked + by otherwise panic("out of range")
	end 'poke'

	export function meet(mutates self, consumes peer Pong.handle)
		self.hook = function(by Tally) gives nudgePong(peer, by: by)
	end 'meet'

	export function total() returns Tally
		return self.poked
	end 'total'
end 'Ping'

service Pong
	var hook as Notifier
	var poked as Tally

	static function create() returns Self
		return Self{hook: quiet, poked: 0}
	end 'create'

	export function poke(mutates self, by Tally)
		self.poked = try self.poked + by otherwise panic("out of range")
	end 'poke'

	export function meet(mutates self, consumes peer Ping.handle)
		self.hook = function(by Tally) gives nudgePing(peer, by: by)
	end 'meet'

	export function total() returns Tally
		return self.poked
	end 'total'
end 'Pong'

function main() returns ExitCode
	let ping = spawn Ping.create()
	let pong = spawn Pong.create()
	try ping.meet(pong.handle) otherwise ignore
	try pong.meet(ping.handle) otherwise ignore
	try ping.poke(1) otherwise ignore
	try pong.poke(2) otherwise ignore
	let pingTotal = try await ping.total() otherwise 0
	let pongTotal = try await pong.total() otherwise 0
	print("{pingTotal} {pongTotal}\n")
	ping.handle.shutdown()
	ping.wait()
	pong.handle.shutdown()
	pong.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: a-service-holding-an-interface-implemented-by-a-generic-over-its-own-handle-is-ended-by-its-owner -->
`Echo` holds a `Sink`, and `Box with Echo.handle` implements `Sink`: `adopt` replaces the interface value by a `Box`
over `Echo`'s own handle, and the new box counts from zero.

```maxon
typealias Tally = int(0 to u64.max)

interface Sink requires service
	function take(mutates self, by Tally) returns Tally
end 'Sink'

type Box uses T implements Sink
	var held as T
	var seen as Tally

	static function create(consumes held T) returns Self
		return Self{held: held, seen: 0}
	end 'create'

	function take(mutates self, by Tally) returns Tally
		self.seen = try self.seen + by otherwise panic("out of range")
		return self.seen
	end 'take'
end 'Box'

typealias EchoBox = Box with Echo.handle

typealias TallyBox = Box with Tally

service Echo
	var sink as Sink

	static function create() returns Self
		return Self{sink: TallyBox.create(0)}
	end 'create'

	export function adopt(mutates self, consumes me Echo.handle)
		self.sink = EchoBox.create(me)
	end 'adopt'

	export function ping(mutates self) returns Tally
		return self.sink.take(1)
	end 'ping'
end 'Echo'

function main() returns ExitCode
	let echo = spawn Echo.create()
	let first = try await echo.ping() otherwise 0
	let second = try await echo.ping() otherwise 0
	try echo.adopt(echo.handle) otherwise ignore
	let third = try await echo.ping() otherwise 0
	print("{first} {second} {third}\n")
	echo.handle.shutdown()
	echo.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 1
```

<!-- test: a-function-typed-field-is-accepted-when-no-closure-captures-a-handle-that-reaches-its-service -->
<!-- procs: 1 -->
<!-- preempt: off -->
`Echo` keeps a function value, and a closure elsewhere captures a handle to `Logger`, a service whose state holds no
function value: the function field and the captured handle reach different services.

```maxon
typealias Tally = int(0 to u64.max)

typealias Notifier = function(Tally) returns Tally

function quiet(by Tally) returns Tally
	return by
end 'quiet'

function forward(target Logger.handle, by Tally) returns Tally
	try target.add(by) otherwise ignore
	return by
end 'forward'

service Logger
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, by Tally)
		self.total = try self.total + by otherwise panic("out of range")
	end 'add'

	export function seen() returns Tally
		return self.total
	end 'seen'
end 'Logger'

service Echo
	var notify as Notifier

	static function create() returns Self
		return Self{notify: quiet}
	end 'create'

	export function ping(by Tally) returns Tally
		return by
	end 'ping'
end 'Echo'

function main() returns ExitCode
	let logger = spawn Logger.create()
	let target = logger.handle
	let relay = function(by Tally) gives forward(target, by: by)
	let echo = spawn Echo.create()
	let got = try await echo.ping(3) otherwise 0
	let relayed = relay(2)
	let logged = try await logger.seen() otherwise 0
	echo.handle.shutdown()
	echo.wait()
	logger.handle.shutdown()
	logger.wait()
	print("{got} {relayed} {logged}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 2 2
```

<!-- test: a-chain-of-distinct-services-holding-each-others-handles-is-accepted -->
<!-- procs: 1 -->
<!-- preempt: off -->
`Front` holds `Middle`'s handle and `Middle` holds `Back`'s: the handle graph has no cycle, so every service is freed and the run exits cleanly.
```maxon
typealias Tally = int(0 to u64.max)

service Back
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, by Tally)
		self.total = try self.total + by otherwise panic("out of range")
	end 'add'
end 'Back'

service Middle
	let back as Back.handle

	static function create(back Back.handle) returns Self
		return Self{back: back.clone()}
	end 'create'

	export function relay(by Tally)
		try self.back.add(by) otherwise ignore
	end 'relay'
end 'Middle'

service Front
	let middle as Middle.handle

	static function create(middle Middle.handle) returns Self
		return Self{middle: middle.clone()}
	end 'create'

	export function poke(by Tally)
		try self.middle.relay(by) otherwise ignore
	end 'poke'
end 'Front'

function main() returns ExitCode
	let back = spawn Back.create()
	let middle = spawn Middle.create(back.handle)
	let front = spawn Front.create(middle.handle)
	try front.poke(3) otherwise 'backEnded'
		front.handle.shutdown()
		front.wait()
		middle.handle.shutdown()
		middle.wait()
		back.handle.shutdown()
		back.wait()
		return 1
	end 'backEnded'
	front.handle.shutdown()
	front.wait()
	middle.handle.shutdown()
	middle.wait()
	back.handle.shutdown()
	back.wait()
	print("chain built\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
chain built
```

<!-- test: passing-the-handle-with-each-message-is-accepted -->
<!-- procs: 1 -->
<!-- preempt: off -->
`Asker` and `Oracle` need each other's handle for one exchange, so each message carries the handle it needs and neither service's state keeps one. `main` asks `Asker` for the result, which answers (`reply.later()`) once `Oracle`'s answer has reached it.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyReply = Reply with Tally

typealias TallyReplyArray = Array with TallyReply

service Oracle
	var asked as Tally

	static function create() returns Self
		return Self{asked: 0}
	end 'create'

	export function ask(mutates self, back Asker.handle, question Tally)
		self.asked = try self.asked + 1 otherwise panic("out of range")
		try back.answer(try question * 2 otherwise panic("out of range")) otherwise ignore
	end 'ask'
end 'Oracle'

service Asker
	var got as Tally
	var waiting as TallyReplyArray

	static function create() returns Self
		return Self{got: 0, waiting: TallyReplyArray.create(0)}
	end 'create'

	export function start(oracle Oracle.handle, me Asker.handle)
		try oracle.ask(me.clone(), question: 21) otherwise ignore
	end 'start'

	export function answer(mutates self, value Tally)
		self.got = value
		self.settle()
	end 'answer'

	export function result(mutates self) returns Tally throws ReplyStopped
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
	try asker.start(oracle, me: asker.handle) otherwise 'oracleEnded'
		asker.handle.shutdown()
		asker.wait()
		oracle.handle.shutdown()
		oracle.wait()
		return 1
	end 'oracleEnded'
	let got = try await asker.result() otherwise panic("the asker answers once the oracle's answer has reached it")
	print("answer {got}\n")
	asker.handle.shutdown()
	asker.wait()
	oracle.handle.shutdown()
	oracle.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
answer 42
```

<!-- test: a-service-keeping-a-conformer-built-at-a-type-parameter-is-ended-by-its-owner -->
`Wrap with T` hands out a `Gen with T` as a `Sink`, so used as `Wrap with Echo.handle` it builds a `Gen with Echo.handle`
that no source text spells. `Echo` keeps a `Sink` in its state and `put` replaces it by one of those, so the state holds
a conformer over its own handle and the service still ends with its owner.

```maxon
typealias Tally = int(0 to u64.max)

interface Sink requires service
	function take(mutates self, by Tally) returns Tally
end 'Sink'

type Gen uses T implements Sink
	var held as T
	var seen as Tally

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone(), seen: 0}
	end 'create'

	function take(mutates self, by Tally) returns Tally
		self.seen = try self.seen + by otherwise panic("out of range")
		return self.seen
	end 'take'
end 'Gen'

type Wrap uses T
	var seed as T

	static function create(consumes seed T) returns Self
		return Self{seed: seed}
	end 'create'

	function asSink() returns Sink where T implements Copyable
		return Gen.create(self.seed)
	end 'asSink'
end 'Wrap'

typealias TallyGen = Gen with Tally

typealias EchoWrap = Wrap with Echo.handle

service Echo
	var sink as Sink

	static function create() returns Self
		return Self{sink: TallyGen.create(0)}
	end 'create'

	export function put(mutates self, consumes me Echo.handle)
		let wrapped = EchoWrap.create(me)
		self.sink = wrapped.asSink()
	end 'put'

	export function ping(mutates self) returns Tally
		return self.sink.take(1)
	end 'ping'
end 'Echo'

function main() returns ExitCode
	let echo = spawn Echo.create()
	let first = try await echo.ping() otherwise 0
	let second = try await echo.ping() otherwise 0
	try echo.put(echo.handle) otherwise ignore
	let third = try await echo.ping() otherwise 0
	print("{first} {second} {third}\n")
	echo.handle.shutdown()
	echo.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2 1
```

<!-- test: a-conformer-built-at-a-type-parameter-is-accepted-when-no-service-holds-its-interface -->
<!-- procs: 1 -->
<!-- preempt: off -->
The same `Wrap with T` and `Gen with T`, built at `Tally`, with a service that keeps a `Gen with Tally` by its own type: no service state holds a `Sink`, so no handle reaches a state through the conformer and the run is clean.
```maxon
typealias Tally = int(0 to u64.max)

interface Sink requires service
	function take(mutates self, by Tally)
end 'Sink'

type Gen uses T implements Sink
	var held as T
	var seen as Tally

	static function create(held T) returns Self where T implements Copyable
		return Self{held: held.clone(), seen: 0}
	end 'create'

	function take(mutates self, by Tally)
		self.seen = try self.seen + by otherwise panic("out of range")
	end 'take'
end 'Gen'

type Wrap uses T
	var seed as T

	static function create(seed T) returns Self where T implements Copyable
		return Self{seed: seed.clone()}
	end 'create'

	function asSink() returns Sink where T implements Copyable
		return Gen.create(self.seed)
	end 'asSink'
end 'Wrap'

typealias TallyGen = Gen with Tally

typealias TallyWrap = Wrap with Tally

service Echo
	var gen as TallyGen

	static function create() returns Self
		return Self{gen: TallyGen.create(0)}
	end 'create'

	export function put(mutates self, by Tally)
		let wrapped = TallyWrap.create(by)
		var sink = wrapped.asSink()
		sink.take(1)
		self.gen.take(2)
	end 'put'
end 'Echo'

function main() returns ExitCode
	let echo = spawn Echo.create()
	try echo.put(1) otherwise 'echoEnded'
		echo.handle.shutdown()
		echo.wait()
		return 1
	end 'echoEnded'
	echo.handle.shutdown()
	echo.wait()
	print("done\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
done
```
