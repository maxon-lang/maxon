---
feature: service-handle-cycles
status: experimental
keywords: [service, handle, cycle, E4014, refcount, leak]
category: memory-safety
---

# A service's state never reaches a handle to its own type

## Documentation

A service handle is counted by whoever holds it, and the service is freed when its last handle is dropped. A service whose
state holds a handle to itself, directly, through the handles of other services, or through an interface handle whose
conformers include it, therefore holds the count that would free it: the service is never freed and the leak gate reports
it. The check is **E4014**, the same one that refuses a type reaching itself through fields, and its type graph has an edge
from every service handle to the service it addresses and from every interface handle to each service that conforms to the
interface. The message names the cycle. The cure is to pass the handle with each message (`start(me Asker.handle)`), or to
use distinct types.

A function value holds what its closure captured, and a function type does not say what that is. A service state that
holds a function value, in a field, a union payload or a container element, therefore reaches the handle of every service
that some closure in the program captures, directly or through a type that holds one, and a cycle through it is the same
E4014. The rule is conservative: it does not trace which closure is stored where, so a service with a function-typed field
cannot share a program with a closure that captures a handle reaching that service, even when the two never meet. Pass the
handle as an argument to the call that needs it.

A generic instance that implements an interface, built at a type parameter of another generic (a `Wrap with T` that hands
out a `Gen with T` as a `Sink`), is an instance no source text spells, and a caller's `T` may be any handle. A service state
that holds the interface, in a field, a union payload or a container element, therefore reaches the handle of every service
whenever such an instance exists, and a cycle through it is the same E4014. The rule does not trace which instantiation a
state holds, so a service with an interface-typed field cannot share a program with a generic that builds a conformer of that
interface at a type parameter, even when the two never meet.

A handle that a message carries is not state: it lives only until the message returns. A chain of distinct services, each
holding the next one's handle, is not a cycle.

## Tests

<!-- test: a-service-holding-a-handle-to-its-own-type-is-refused -->
<!-- skip: language difference: a service's handle does not own it, a word that keeps nothing alive, so a state that holds a handle to its own service, or to one that holds a handle back, makes no cycle, and only the scope that holds its owner ends a service (docs/DIFFERENCES.md: Services) -->
`Echo` keeps a handle to itself in a field.
```maxon
service Echo
	var count as Tally
	var me as Echo.handle

	static function create(me Echo.handle) returns Self
		return Self{count: 0, me: me}
	end 'create'

	export function bump(by Tally)
		self.count = self.count + by
	end 'bump'
end 'Echo'

function launch(peer Echo.handle) returns Echo.handle
	let echo = spawn Echo.create(peer)
	return echo.handle
end 'launch'

function main() returns ExitCode
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E4014: <fragment>:2:6: type 'Echo' reaches a service handle that reaches it again (via Echo → me: Echo.handle → Echo); a service's handle is counted by its holder, so the cycle is never freed. Pass the handle with each message, or use distinct types
```

<!-- test: a-service-holding-its-own-handle-in-an-array-is-refused -->
<!-- skip: language difference: a service's handle does not own it, a word that keeps nothing alive, so a state that holds a handle to its own service, or to one that holds a handle back, makes no cycle, and only the scope that holds its owner ends a service (docs/DIFFERENCES.md: Services) -->
A handle kept in a container is still held.
```maxon
typealias Tally = int(0 to u64.max)

typealias EchoHandleArray = Array with Echo.handle

service Echo
	var count as Tally
	var receivers as EchoHandleArray

	static function create() returns Self
		return Self{count: 0, receivers: EchoHandleArray.create(0)}
	end 'create'

	export function attach(receiver Echo.handle)
		self.receivers.push(receiver)
	end 'attach'
end 'Echo'

function main() returns ExitCode
	let echo = spawn Echo.create()
	echo.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:5:6: type 'Echo' reaches a service handle that reaches it again (via Echo → receivers: EchoHandleArray → Echo.handle → Echo); a service's handle is counted by its holder, so the cycle is never freed. Pass the handle with each message, or use distinct types
```

<!-- test: two-services-holding-each-others-handles-are-refused -->
<!-- skip: language difference: a service's handle does not own it, a word that keeps nothing alive, so a state that holds a handle to its own service, or to one that holds a handle back, makes no cycle, and only the scope that holds its owner ends a service (docs/DIFFERENCES.md: Services) -->
`Ping` holds `Pong`'s handle and `Pong` holds `Ping`'s.
```maxon
typealias PongHandleArray = Array with Pong.handle

typealias PingHandleArray = Array with Ping.handle

service Ping
	var peers as PongHandleArray

	static function create() returns Self
		return Self{peers: PongHandleArray.create(0)}
	end 'create'

	export function meet(peer Pong.handle)
		self.peers.push(peer)
	end 'meet'
end 'Ping'

service Pong
	var peers as PingHandleArray

	static function create() returns Self
		return Self{peers: PingHandleArray.create(0)}
	end 'create'

	export function meet(peer Ping.handle)
		self.peers.push(peer)
	end 'meet'
end 'Pong'

function main() returns ExitCode
	let ping = spawn Ping.create()
	let pong = spawn Pong.create()
	ping.shutdown()
	pong.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:5:6: type 'Ping' reaches a service handle that reaches it again (via Ping → peers: PongHandleArray → Pong.handle → Pong → peers: PingHandleArray → Ping.handle → Ping); a service's handle is counted by its holder, so the cycle is never freed. Pass the handle with each message, or use distinct types
```

<!-- test: a-service-holding-an-interface-handle-it-conforms-to-is-refused -->
<!-- skip: language difference: a service's handle does not own it, a word that keeps nothing alive, so a state that holds a handle to its own service, or to one that holds a handle back, makes no cycle, and only the scope that holds its owner ends a service (docs/DIFFERENCES.md: Services) -->
`Hub` conforms to `Listener` and keeps `Listener` handles, which may address `Hub` itself.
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

	export function note(by Tally)
		self.count = self.count + by
	end 'note'

	export function subscribe(listener Listener.handle)
		self.listeners.push(listener)
	end 'subscribe'
end 'Hub'

function main() returns ExitCode
	let hub = spawn Hub.create()
	hub.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:9:6: type 'Hub' reaches a service handle that reaches it again (via Hub → listeners: ListenerHandleArray → Listener.handle → Hub); a service's handle is counted by its holder, so the cycle is never freed. Pass the handle with each message, or use distinct types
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

<!-- test: a-service-keeping-a-closure-that-captures-its-own-handle-is-refused -->
<!-- skip: language difference: a service's handle does not own it, a word that keeps nothing alive, so a state that holds a handle to its own service, or to one that holds a handle back, makes no cycle, and only the scope that holds its owner ends a service (docs/DIFFERENCES.md: Services) -->
A function value holds what its closure captured, and the type of a function says nothing of that. A service state that holds a function value therefore reaches the handle of every service some closure in the program captures: here `attach` stores a closure that captures `Echo`'s own handle.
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

	export function bump(by Tally)
		self.count = self.count + by
	end 'bump'

	export function attach(me Echo.handle)
		self.notify = function(by Tally) gives forward(me, by: by)
	end 'attach'
end 'Echo'

function main() returns ExitCode
	let echo = spawn Echo.create()
	echo.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:14:6: type 'Echo' reaches a service handle that reaches it again (via Echo → notify: function value → Echo.handle → Echo); a service's handle is counted by its holder, so the cycle is never freed. Pass the handle with each message, or use distinct types
```

<!-- test: two-services-keeping-closures-that-capture-each-others-handles-are-refused -->
<!-- skip: language difference: a service's handle does not own it, a word that keeps nothing alive, so a state that holds a handle to its own service, or to one that holds a handle back, makes no cycle, and only the scope that holds its owner ends a service (docs/DIFFERENCES.md: Services) -->
`Ping` keeps a closure over `Pong`'s handle and `Pong` keeps one over `Ping`'s. Each service's function-typed field reaches both captured handles, so the cycle is found whichever service is read first.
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

	static function create() returns Self
		return Self{hook: quiet}
	end 'create'

	export function poke(by Tally)
		_ = self.hook(by)
	end 'poke'

	export function meet(peer Pong.handle)
		self.hook = function(by Tally) gives nudgePong(peer, by: by)
	end 'meet'
end 'Ping'

service Pong
	var hook as Notifier

	static function create() returns Self
		return Self{hook: quiet}
	end 'create'

	export function poke(by Tally)
		_ = self.hook(by)
	end 'poke'

	export function meet(peer Ping.handle)
		self.hook = function(by Tally) gives nudgePing(peer, by: by)
	end 'meet'
end 'Pong'

function main() returns ExitCode
	let ping = spawn Ping.create()
	let pong = spawn Pong.create()
	ping.shutdown()
	pong.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:19:6: type 'Ping' reaches a service handle that reaches it again (via Ping → hook: function value → Ping.handle → Ping); a service's handle is counted by its holder, so the cycle is never freed. Pass the handle with each message, or use distinct types
```

<!-- test: a-service-holding-an-interface-implemented-by-a-generic-over-its-own-handle-is-refused -->
<!-- skip: language difference: a service has one owner, which the scope that holds it ends, and the conversion writes the end only where a local holds the owner: here a holder keeps it, a field of an owned value, an element or a service's state, or what its handle was handed on to (docs/DIFFERENCES.md: Services) -->
`Echo` holds a `Sink`, and `Box with Echo.handle` implements `Sink`: the interface field may hold a `Box` whose type argument is `Echo`'s handle, so the walk substitutes the argument of the generic conformer.
```maxon
typealias Tally = int(0 to u64.max)

interface Sink
	function take(mutates self, by Tally)
end 'Sink'

type Box uses T implements Sink
	var held as T
	var seen as Tally

	static function create(held T) returns Self
		return Self{held: held, seen: 0}
	end 'create'

	function take(mutates self, by Tally)
		self.seen = self.seen + by
	end 'take'
end 'Box'

typealias EchoBox = Box with Echo.handle

service Echo
	var sink as Sink

	static function create(me Echo.handle) returns Self
		return Self{sink: EchoBox.create(me)}
	end 'create'

	export function ping()
		self.sink.take(1)
	end 'ping'
end 'Echo'

function launch(peer Echo.handle) returns Echo.handle
	let echo = spawn Echo.create(peer)
	return echo.handle
end 'launch'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:23:6: type 'Echo' reaches a service handle that reaches it again (via Echo → sink: Sink → EchoBox → Echo.handle → Echo); a service's handle is counted by its holder, so the cycle is never freed. Pass the handle with each message, or use distinct types
```

<!-- test: a-function-typed-field-is-accepted-when-no-closure-captures-a-handle-that-reaches-its-service -->
<!-- skip: language difference: a message that calls through a function value, whose target the check cannot see, may wait on another party while it holds its service (E3221), where maxon counts the call as no wait (docs/DIFFERENCES.md: Services) -->
<!-- procs: 1 -->
<!-- preempt: off -->
`Echo` keeps a function value, and a closure elsewhere captures a handle to `Logger`, a service whose state holds no function value: the function field reaches `Logger` and `Logger` reaches nothing back.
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

	export function add(by Tally)
		self.total = self.total + by
	end 'add'
end 'Logger'

service Echo
	var notify as Notifier

	static function create() returns Self
		return Self{notify: quiet}
	end 'create'

	export function ping(by Tally) returns Tally
		return self.notify(by)
	end 'ping'
end 'Echo'

function main() returns ExitCode
	let logger = spawn Logger.create()
	let relay = function(by Tally) gives forward(logger, by: by)
	let echo = spawn Echo.create()
	let got = try await echo.ping(3) otherwise 0
	let relayed = relay(2)
	echo.shutdown()
	print("{got} {relayed}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 2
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

<!-- test: a-service-keeping-a-conformer-built-at-a-type-parameter-is-refused -->
<!-- skip: language difference: a service's handle does not own it, a word that keeps nothing alive, so a state that holds a handle to its own service, or to one that holds a handle back, makes no cycle, and only the scope that holds its owner ends a service (docs/DIFFERENCES.md: Services) -->
`Wrap with T` hands out a `Gen with T` as a `Sink`, so used as `Wrap with Echo.handle` it builds a `Gen with Echo.handle` that no source text spells. `Echo` keeps a `Sink` in its state and `put` stores one of those, so the state reaches its own handle through an instance the program never writes: a conformer built at a type parameter stands for a holder of any service handle.
```maxon
typealias Tally = int(0 to u64.max)

interface Sink
	function take(mutates self, by Tally)
end 'Sink'

type Gen uses T implements Sink
	var held as T
	var seen as Tally

	static function create(held T) returns Self
		return Self{held: held, seen: 0}
	end 'create'

	function take(mutates self, by Tally)
		self.seen = self.seen + by
	end 'take'
end 'Gen'

type Wrap uses T
	var seed as T

	static function create(seed T) returns Self
		return Self{seed: seed}
	end 'create'

	function asSink() returns Sink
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

	export function put(me Echo.handle)
		let wrapped = EchoWrap.create(me)
		self.sink = wrapped.asSink()
	end 'put'
end 'Echo'

function main() returns ExitCode
	let echo = spawn Echo.create()
	try echo.put(echo.handle) otherwise return 1
	echo.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E4014: <fragment>:36:6: type 'Echo' reaches a service handle that reaches it again (via Echo → sink: Sink → Gen with T → type argument → Echo.handle → Echo); a service's handle is counted by its holder, so the cycle is never freed. Pass the handle with each message, or use distinct types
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
