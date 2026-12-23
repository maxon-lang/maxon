---
feature: service-message-capabilities
status: experimental
keywords: [spawn, services, consumes, message, reply, factory, move, E3102, E3217]
category: concurrency
---

# What crosses a service message

## Documentation

A message hands its arguments to another green thread and its reply to the thread that awaits it, and a factory hands its
arguments to the service the `spawn` starts. Nothing is shared between the two sides: an argument moves into the message
(the service keeps it only through a `consumes` parameter), so the sender
that uses the value after the send is refused (`E3102`), and a reply or a field the service keeps comes out of its state
only as a value of its own (`E3900` for a field of `self` returned as it stands; `.clone()` copies it).

A type that cannot be dropped, such as a `TcpListener` or a record holding one, moves into the message with `consumes` and
the service ends it; a send that fails hands it back in its send error, which the sender takes with `otherwise (e)` and
ends with `match consumes e`. Numbers, `bool`, `String`, `Character`, enums and service handles cross as they are. A message
may throw a union whose cases carry a payload: the reply holds the error.

A message parameter that is a promise, a function value or an opaque type parameter is refused at the `spawn` that makes the
type a service (`E3217`), and a state that holds a promise is `E3216`.

A message that calls through an interface needs the interface to declare `requires service`, because what it could call
may wait on another party (`E3221`).

## Tests

<!-- test: error.a-record-written-after-it-is-sent-as-a-message-parameter-is-refused -->
`plot` takes a `Point`, so the argument moves into the message: the sender that writes the record after
the send is refused, where it would share the record with the service.

```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

service Plotter
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function plot(mutates self, point Point)
		self.total = try self.total + point.x + point.y otherwise panic("out of range")
	end 'plot'

	export function sum() returns Integer
		return self.total
	end 'sum'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create()
	var point = Point.create(1, y: 2)
	try plotter.plot(point) otherwise ignore
	point.x = 40
	let total = try await plotter.sum() otherwise 0
	print("{total} {point.x}\n")
	plotter.handle.shutdown()
	plotter.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:33:2: use of moved value 'point': its ownership moved to parameter 'point'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-service-field-is-refused-as-the-reply-of-a-message -->
`origin` replies with the service's own `Point`: a reply moves out of the message, and a field of `self` is lent to it.

```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

service Plotter
	var pt as Point

	static function create() returns Self
		return Self{pt: Point.create(1, y: 2)}
	end 'create'

	export function origin() returns Point
		return self.pt
	end 'origin'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create()
	let got = try await plotter.origin() otherwise panic("origin")
	print("{got.x}\n")
	plotter.handle.shutdown()
	plotter.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:15: 'self.pt' is borrowed, not owned, so it cannot be moved into the return value; use 'self.pt.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-union-used-after-it-is-sent-as-a-message-parameter-is-refused -->
A union that carries a `ByteArray` moves into a message the same way: the sender that reads it after the send is refused.

```maxon
typealias Integer = int(i64.min to i64.max)

union Outcome
	found(name ByteArray)
	missing
end 'Outcome'

service Finder
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function record(mutates self, outcome Outcome)
		let weight = match outcome 'weight'
			found(name) gives name.count() as Integer
			missing gives 0 as Integer
		end 'weight'
		self.calls = try self.calls + weight otherwise panic("out of range")
	end 'record'
end 'Finder'

function main() returns ExitCode
	let finder = spawn Finder.create()
	let outcome = Outcome.found(b"abc")
	try finder.record(outcome) otherwise ignore
	let again = match outcome 'again'
		found(name) gives name.count() as Integer
		missing gives 0 as Integer
	end 'again'
	print("{again}\n")
	finder.handle.shutdown()
	finder.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:29:20: use of moved value 'outcome': its ownership moved to parameter 'outcome'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-array-pushed-to-after-it-is-sent-as-a-message-parameter-is-refused -->
An array moves into a message whatever its elements are: the sender that pushes to it after the send is refused.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias PointArray = Array with Point

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

service Plotter
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function plotAll(mutates self, points PointArray)
		self.total = try self.total + (points.count() as Integer) otherwise panic("out of range")
	end 'plotAll'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create()
	var points = PointArray.create(0)
	points.push(Point.create(1))
	try plotter.plotAll(points) otherwise ignore
	points.push(Point.create(2))
	print("{points.count()}\n")
	plotter.handle.shutdown()
	plotter.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:31:2: use of moved value 'points': its ownership moved to parameter 'points'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.an-interface-value-used-after-it-is-sent-as-a-message-parameter-is-refused -->
A value held at an interface type moves into a message with what it holds: the sender that calls it after the send is
refused. The interface declares `requires service`, which a message that calls through it needs.

```maxon
public typealias Integer = int(i64.min to i64.max)

interface Shape requires service
	function area() returns Integer
end 'Shape'

type Square implements Shape
	export var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	export function area() returns Integer
		return try self.side * self.side otherwise panic("out of range")
	end 'area'
end 'Square'

service Painter
	var painted as Integer

	static function create() returns Self
		return Self{painted: 0}
	end 'create'

	export function paint(mutates self, shape Shape)
		self.painted = try self.painted + shape.area() otherwise panic("out of range")
	end 'paint'
end 'Painter'

function main() returns ExitCode
	let painter = spawn Painter.create()
	let shape = Square.create(3) as Shape
	try painter.paint(shape) otherwise ignore
	print("{shape.area()}\n")
	painter.handle.shutdown()
	painter.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:36:10: use of moved value 'shape': its ownership moved to parameter 'shape'
```

<!-- test: error.a-record-written-after-it-is-spawned-into-a-factory-is-refused -->
`create` takes the `Point` the service keeps, and the `spawn` names `create`: the record moves into the factory, and
the caller that writes it after the `spawn` is refused.

```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

service Plotter
	var total as Integer

	static function create(consumes origin Point) returns Self
		return Self{total: origin.x}
	end 'create'

	export function read() returns Integer
		return self.total
	end 'read'
end 'Plotter'

function main() returns ExitCode
	var origin = Point.create(1)
	let plotter = spawn Plotter.create(origin)
	origin.x = 50
	let read = try await plotter.read() otherwise panic("read")
	print("{read}\n")
	plotter.handle.shutdown()
	plotter.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:27:2: use of moved value 'origin': its ownership moved to parameter 'origin'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: marked-parameters-replies-and-factories-run -->
`isolated` gives the argument away and `immutable` shares it; the same two words on a reply and on the factory's parameter.

```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

service Plotter
	var total as Integer

	static function create(origin frozen with Point) returns Self
		return Self{total: origin.x}
	end 'create'

	export function plot(mutates self, consumes point Point) returns Integer
		let added = try point.x + point.y otherwise panic("out of range")
		self.total = try self.total + added otherwise panic("out of range")
		return self.total
	end 'plot'

	export function shifted(delta frozen with Point) returns Integer
		return try self.total + delta.x + delta.y otherwise panic("out of range")
	end 'shifted'

	export function next() returns Point
		return Point.create(self.total, y: 1)
	end 'next'

	export function pinned() returns frozen with Point
		return freeze(Point.create(self.total, y: 2))
	end 'pinned'
end 'Plotter'

function main() returns ExitCode
	let origin = freeze(Point.create(10, y: 0))
	let plotter = spawn Plotter.create(origin)
	let shape = Point.create(3, y: 4) as Point
	let delta = freeze(Point.create(100, y: 200))
	let total = try await plotter.plot(shape) otherwise panic("main: a fresh plotter answers plot")
	let moved = try await plotter.shifted(delta) otherwise panic("main: a fresh plotter answers shifted")
	let made = try await plotter.next() otherwise panic("main: a fresh plotter answers next")
	let kept = try await plotter.pinned() otherwise panic("main: a fresh plotter answers pinned")
	plotter.handle.shutdown()
	plotter.wait()
	print("{total} {moved} {made.x} {made.y} {kept.x} {kept.y}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
17 317 17 1 17 2
```

<!-- test: marked-union-parameters-replies-and-factories-run -->
A union that carries a `ByteArray` takes the same two words on a message parameter, a reply and the factory's parameter.

```maxon
typealias Integer = int(i64.min to i64.max)

union Outcome
	found(name ByteArray)
	missing
end 'Outcome'

service Finder
	var weight as Integer

	static function create(consumes first Outcome) returns Self
		return Self{weight: Self.weighed(first)}
	end 'create'

	static function weighed(outcome Outcome) returns Integer
		return match outcome 'weight'
			found(name) gives name.count() as Integer
			missing gives 0 as Integer
		end 'weight'
	end 'weighed'

	export function record(mutates self, consumes outcome Outcome) returns Integer
		self.weight = try self.weight + Self.weighed(outcome) otherwise panic("out of range")
		return self.weight
	end 'record'

	export function compare(outcome frozen with Outcome) returns Integer
		return try self.weight + Self.weighed(outcome) otherwise panic("out of range")
	end 'compare'

	export function latest() returns Outcome
		return Outcome.found("latest".toByteArray())
	end 'latest'

	export function pinned() returns frozen with Outcome
		return freeze(Outcome.found("pinned".toByteArray()))
	end 'pinned'
end 'Finder'

function main() returns ExitCode
	let first = Outcome.found("ab".toByteArray()) as Outcome
	let finder = spawn Finder.create(first)
	let second = Outcome.found("cde".toByteArray()) as Outcome
	let shared = freeze(Outcome.found("fghij".toByteArray()))
	let total = try await finder.record(second) otherwise panic("main: a fresh finder answers record")
	let compared = try await finder.compare(shared) otherwise panic("main: a fresh finder answers compare")
	let newest = try await finder.latest() otherwise panic("main: a fresh finder answers latest")
	let kept = try await finder.pinned() otherwise panic("main: a fresh finder answers pinned")
	finder.handle.shutdown()
	finder.wait()
	let newestWeight = match newest 'newest'
		found(name) gives name.count()
		missing gives 0
	end 'newest'
	let keptWeight = match kept 'kept'
		found(name) gives name.count()
		missing gives 0
	end 'kept'
	print("{total} {compared} {newestWeight} {keptWeight}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 10 6 6
```

<!-- test: values-and-handles-need-no-word -->
Numbers, `bool`, `String`, `Character`, an enum and a service handle cross on parameter, reply and factory as they are.

```maxon
typealias Integer = int(i64.min to i64.max)

enum Mode
	fast
	slow
end 'Mode'

service Echo
	var calls as Integer

	static function create(start Integer, label String, mode Mode) returns Self
		let bonus = match mode 'bonus'
			fast gives 0 as Integer
			slow gives 100 as Integer
		end 'bonus'
		return Self{calls: try start + (label.byteLength() as Integer) + bonus otherwise panic("out of range")}
	end 'create'

	export function name(mutates self, text String) returns String
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return text.clone()
	end 'name'

	export function twice(n Integer) returns Integer
		return try n * 2 otherwise panic("out of range")
	end 'twice'

	export function pick(mode Mode) returns Mode
		return mode
	end 'pick'

	export function flip(on bool) returns bool
		return not on
	end 'flip'

	export function letter(c Character) returns Character
		return c.clone()
	end 'letter'

	export function read() returns Integer
		return self.calls
	end 'read'
end 'Echo'

service Relay
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function note(mutates self, other Echo.handle) returns Echo.handle
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return other.clone()
	end 'note'
end 'Relay'

function main() returns ExitCode
	let echo = spawn Echo.create(1, label: "ab", mode: Mode.fast)
	let relay = spawn Relay.create()
	let text = try await echo.name("hello") otherwise panic("main: echo answers name")
	let doubled = try await echo.twice(21) otherwise panic("main: echo answers twice")
	let mode = try await echo.pick(Mode.slow) otherwise panic("main: echo answers pick")
	let flipped = try await echo.flip(true) otherwise panic("main: echo answers flip")
	let letter = try await echo.letter('q') otherwise panic("main: echo answers letter")
	let calls = try await echo.read() otherwise panic("main: echo answers read")
	let again = try await relay.note(echo.handle) otherwise panic("main: relay answers note")
	let doubledAgain = try await again.twice(4) otherwise panic("main: the handed-back handle still reaches echo")
	relay.handle.shutdown()
	relay.wait()
	echo.handle.shutdown()
	echo.wait()
	print("{text} {doubled} {mode == Mode.slow} {flipped} {letter} {calls} {doubledAgain}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello 42 true false q 4 8
```

<!-- test: a-unique-record-needs-no-word -->
A `unique` record moves on a send, so its parameter carries no capability word.

```maxon
typealias Integer = int(i64.min to i64.max)

type Token is noncopyable
	export var label as String

	static function create(label String) returns Self
		return Self{label: label.clone()}
	end 'create'
end 'Token'

service Vault
	var held as Integer

	static function create() returns Self
		return Self{held: 0}
	end 'create'

	export function deposit(mutates self, token Token)
		self.held = try self.held + (token.label.byteLength() as Integer) otherwise panic("out of range")
	end 'deposit'

	export function read() returns Integer
		return self.held
	end 'read'
end 'Vault'

function main() returns ExitCode
	let vault = spawn Vault.create()
	let token = Token.create("secret")
	try vault.deposit(token) otherwise panic("main: a fresh vault takes its first message")
	let held = try await vault.read() otherwise panic("main: a fresh vault answers read")
	vault.handle.shutdown()
	vault.wait()
	print("{held}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
```

<!-- test: an-os-handle-needs-no-word-on-a-factory-or-a-reply -->
<!-- procs: 4 -->
A `TcpListener` and a `TcpClient` each own an OS socket, so each is `unique`: the listener crosses into the factory and the accepted connection crosses back as a reply, with no capability word on either.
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
	_ = try out.send("handle") otherwise 'outEnded'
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
handle
```
```exitcode
0
```

<!-- test: a-record-holding-an-os-handle-moves-into-a-message-and-is-ended-there -->
<!-- procs: 4 -->
A record with a field that is an OS handle cannot be copied or dropped, so it moves into the message (`consumes`) and the
service ends it; a send that fails hands the record back in its error.

```maxon
type Door
	var listener as TcpListener

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener}
	end 'create'

	export function port() returns NetworkPort
		return self.listener.port()
	end 'port'

	export function close(consumes self)
		try self.listener.close() otherwise ignore
	end 'close'
end 'Door'

service Gatehouse
	var visits as NetworkPort

	static function create() returns Self
		return Self{visits: 0}
	end 'create'

	export function portOf(consumes door Door) returns NetworkPort
		let port = door.port()
		door.close()
		return port
	end 'portOf'
end 'Gatehouse'

function main() returns ExitCode
	let door = Door.create(try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1)
	let port = door.port()
	let gatehouse = spawn Gatehouse.create()
	let pending = try gatehouse.portOf(door) otherwise (e) 'stopped'
		match consumes e 'why'
			serviceStopped(back) then back.close()
			cancelled(back) then back.close()
		end 'why'
		gatehouse.handle.shutdown()
		gatehouse.wait()
		return 2
	end 'stopped'
	let seen = await pending
	gatehouse.handle.shutdown()
	gatehouse.wait()
	print("{seen == port}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true
```

<!-- test: error.a-promise-parameter-keeps-e3217-after-an-unmarked-record -->
The `Promise` parameter is refused first, by the rule that has always refused it, though the unmarked `Point` is declared before it.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromise = Promise with Integer

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

service Calc
	var count as Integer

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function plot(mutates self, point Point)
		self.count = try self.count + point.x otherwise panic("out of range")
	end 'plot'

	export function hold(p IntPromise)
		self.count = self.count + 1
	end 'hold'
end 'Calc'

function main() returns ExitCode
	let calc = spawn Calc.create()
	calc.handle.shutdown()
	calc.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/service-message-capabilities/error.a-promise-parameter-keeps-e3217-after-an-unmarked-record.maxon:25:18: the parameter 'p' of the message 'hold' takes a 'Promise with Integer', which cannot cross into a service: 'Promise with Integer' is a promise, whose coroutine belongs to the strand that started it; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: a-message-may-throw-a-union-with-a-payload-beside-a-record-parameter -->
`wipe` throws a union whose cases carry a payload: the reply holds the error and the caller reads the payload, though
`plot` takes a `Point` beside it.

```maxon
typealias Integer = int(i64.min to i64.max)

union Trouble implements Error
	detail(text String)
end 'Trouble'

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

service Store
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function plot(mutates self, point Point)
		self.n = try self.n + point.x otherwise panic("out of range")
	end 'plot'

	export function wipe() returns Integer throws Trouble
		throw Trouble.detail("no")
	end 'wipe'
end 'Store'

function main() returns ExitCode
	let store = spawn Store.create()
	let pending = try store.wipe() otherwise 'ended'
		store.handle.shutdown()
		store.wait()
		return 1
	end 'ended'
	try await pending otherwise (e) 'refused'
		match e 'why'
			detail(text) then print("{text}\n")
		end 'why'
	end 'refused'
	store.handle.shutdown()
	store.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
no
```

<!-- test: error.a-state-field-holding-a-promise-keeps-e3216-beside-an-unmarked-record -->
The state's promise is refused before the message's unmarked `Point` is looked at.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntPromiseArray = Array with IntPromise

typealias IntPromise = Promise with Integer

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

service Svc
	var pending as IntPromiseArray

	static function create() returns Self
		return Self{pending: IntPromiseArray.create(0)}
	end 'create'

	export function plot(point Point) returns Integer
		return point.x
	end 'plot'
end 'Svc'

function main() returns ExitCode
	let svc = spawn Svc.create()
	svc.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3216: specs/service-message-capabilities/error.a-state-field-holding-a-promise-keeps-e3216-beside-an-unmarked-record.maxon:16:9: the state of the service 'Svc' holds a promise, and each message may run on another green thread while a coroutine belongs to the strand that started it: await the coroutine in the message that starts it, and keep its result
```

<!-- test: error.a-type-parameter-keeps-e3217-beside-an-unmarked-record -->
`put` takes a bare `T` and `plot` an unmarked `Point`; the opaque parameter is refused first.

```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

service Box uses T
	var item as T
	var count as Integer

	static function create(item T) returns Self where T implements Copyable
		return Self{item: item.clone(), count: 0}
	end 'create'

	export function plot(mutates self, point Point)
		self.count = try self.count + point.x otherwise panic("out of range")
	end 'plot'

	export function put(mutates self, x T) where T implements Copyable
		self.item = x.clone()
	end 'put'
end 'Box'

function main() returns ExitCode
	let box = spawn Box.create(1)
	box.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:30:12: parameter `x` of the message `Box.put` is an opaque type parameter, whose layout is not known at the send, and this `spawn` makes `Box` a service — whose messages hand their arguments to another green thread. Send a `.clone()`, send the scalar it is derived from, or drop the parameter from the message
```

<!-- test: an-interface-value-moved-into-an-interface-field-keeps-its-witness -->
A `Shape` that moves into a factory and into a message carries its witness into the field it fills: the keeper counts
the sides of whichever shape it holds.

```maxon
typealias Side = int(0 to 99)

interface Shape requires service
	function sides() returns Side
end 'Shape'

type Square implements Shape
	export var edge as Side

	static function create(edge Side) returns Self
		return Self{edge: edge}
	end 'create'

	function sides() returns Side
		return 4
	end 'sides'
end 'Square'

type Triangle implements Shape
	export var edge as Side

	static function create(edge Side) returns Self
		return Self{edge: edge}
	end 'create'

	function sides() returns Side
		return 3
	end 'sides'
end 'Triangle'

service Keeper
	var last as Shape

	static function create(consumes first Shape) returns Self
		return Self{last: first}
	end 'create'

	export function keep(mutates self, consumes shape Shape)
		self.last = shape
	end 'keep'

	export function sides() returns Side
		return self.last.sides()
	end 'sides'
end 'Keeper'

function main() returns ExitCode
	let keeper = spawn Keeper.create(Square.create(1))
	let first = try await keeper.sides() otherwise panic("main: a fresh keeper answers")
	try keeper.keep(Triangle.create(2)) otherwise panic("main: a running keeper takes a shape")
	let second = try await keeper.sides() otherwise panic("main: a fresh keeper answers")
	keeper.handle.shutdown()
	keeper.wait()
	return try (first * 10 + second) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
43
```

<!-- test: a-consumed-parameter-is-sent-on-as-a-consumed-argument -->
A function that receives a `consumes` value hands it to a message's `consumes` parameter, which moves it: the value is
the function's to give away, and no other name reaches it afterwards.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntArray = Array with Integer

type Chunk
	export var cells as IntArray

	static function create() returns Self
		return Self{cells: IntArray.create(0)}
	end 'create'
end 'Chunk'

service Sink
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(mutates self, consumes chunk Chunk)
		let added = chunk.cells.count() as Integer
		self.total = try self.total + added otherwise panic("out of range")
	end 'add'

	export function read() returns Integer
		return self.total
	end 'read'
end 'Sink'

function forward(sink Sink.handle, consumes chunk Chunk)
	try sink.add(chunk) otherwise panic("forward: a running sink takes a chunk")
end 'forward'

function main() returns ExitCode
	let sink = spawn Sink.create()
	var chunk = Chunk.create()
	chunk.cells.push(1)
	chunk.cells.push(2)
	chunk.cells.push(3)
	forward(sink.handle, chunk: chunk)
	let total = try await sink.read() otherwise panic("main: a fresh sink answers")
	sink.handle.shutdown()
	sink.wait()
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: error.an-inline-range-message-parameter-is-refused-at-its-declaration -->
A message parameter spells its number type with a typealias. The refused declaration is reported once, at the parameter, and a send of that message adds nothing.

```maxon
typealias Integer = int(i64.min to i64.max)

service Store
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function drain(count int(0 to 100))
		self.seen = self.seen + count
	end 'drain'
end 'Store'

function main() returns ExitCode
	let store = spawn Store.create()
	try store.drain(3) otherwise panic("main: a fresh store takes drain")
	store.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:11:33: Expected ')' but got '('
```

<!-- test: an-isolated-parameters-number-is-read-in-the-statement-that-writes-self -->
A number read out of an `isolated` parameter leaves the open freely, so one statement reads it and writes the service's own field.

```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer
	export var y as Integer

	static function create(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'create'
end 'Point'

service Plotter
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function plot(mutates self, consumes point Point) returns Integer
		self.total = try self.total + point.x + point.y otherwise panic("out of range")
		return self.total
	end 'plot'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create()
	let shape = Point.create(3, y: 4) as Point
	let total = try await plotter.plot(shape) otherwise panic("main: a fresh plotter answers plot")
	plotter.handle.shutdown()
	plotter.wait()
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-record-read-from-a-consumed-parameter-is-read-in-the-statement-that-writes-self -->
A record that arrives in a `consumes` parameter is the service's own, so one statement reads through it and writes the
service's own field.

```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Inner'

type Point
	export var inner as Inner

	static function create(n Integer) returns Self
		return Self{inner: Inner.create(n)}
	end 'create'
end 'Point'

service Plotter
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function plot(mutates self, consumes point Point) returns Integer
		self.total = try self.total + point.inner.n otherwise panic("out of range")
		return self.total
	end 'plot'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create()
	let shape = Point.create(3)
	let total = try await plotter.plot(shape) otherwise panic("main: a fresh plotter answers plot")
	plotter.handle.shutdown()
	plotter.wait()
	print("{total}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: a-record-parameter-sent-through-an-interface-handle-moves-into-the-message -->
A record parameter takes no word: the send through a `Greeter.handle` moves the `Point` into the message, and the service reads it.
```maxon
typealias Count = int(0 to 1000)

type Point
	export var x as Count

	static function create(x Count) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

interface Greeter
	function greet(mutates self, point Point) returns Count
end 'Greeter'

service Polite implements Greeter
	var calls as Count

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet(mutates self, point Point) returns Count
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return point.x
	end 'greet'
end 'Polite'

function main() returns ExitCode
	let polite = spawn Polite.create()
	let greeter = (polite.handle) as Greeter.handle
	let answer = try await greeter.greet(Point.create(3)) otherwise 0
	polite.handle.shutdown()
	polite.wait()
	return try answer as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: error.distinguishes-the-messages-of-two-services-with-the-same-name -->
```maxon
// --- file: remote/desk.maxon
export service Desk
	var n as Count

	export static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function update(mutates self, value Count)
		self.n = value
	end 'update'
end 'Desk'

// --- file: main.maxon
service Desk
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function update(mutates self, value Count)
		self.n = value
	end 'update'
end 'Desk'

function main() returns ExitCode
	let desk = spawn Desk.create()
	desk.handle.post(remote.Desk.Message.update(1)).cancel()
	desk.handle.shutdown()
	desk.wait()
	return 0
end 'main'
```
```maxoncstderr
error E3954: <fragment>:30:39: the message posted to 'Desk' is a 'remote.Desk.Message', and a service is posted only a value of its own message union, 'Desk.Message': name a kind of 'Desk', or post to the service the message is of
```
