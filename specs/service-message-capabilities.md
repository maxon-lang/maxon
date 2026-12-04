---
feature: service-message-capabilities
status: experimental
keywords: [spawn, services, isolated, immutable, capability, message, reply, factory, E3217]
category: concurrency
---

# Service messages carry a capability word on their data

## Documentation

A message hands its arguments to another green thread and its reply to the thread that awaits it, so data that
crosses must be owned by one side or read-only on both. A message parameter, a message reply or a factory
parameter whose type is a record, a union carrying data, an array or an interface value names which of the two it
is: `isolated` gives the value away, `immutable` shares it frozen. A type with no data of its own to share needs
no word: numbers, `bool`, `String`, `Character`, enums and unions that hold no payload, service handles and
`SharedValue` cells cross as they are. A type that holds a `unique` value moves on a send and needs none either.

The roster is checked at the `spawn` that makes the type a service, once for the type's messages and once for the
factory that `spawn` names. A message parameter that is a promise, a function value or an opaque type parameter is refused at the same `spawn`, also as E3217.

## Tests

<!-- test: error.an-unmarked-record-parameter-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
`plot` takes a `Point` with no capability word.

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

	export function plot(point Point)
		self.total = self.total + point.x + point.y
	end 'plot'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create()
	plotter.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:26:16: parameter `point` of the message `Plotter.plot` is a `Point` with no capability word, and this `spawn` makes `Plotter` a service — whose messages hand their arguments to another green thread, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `plot(point isolated …)` or `plot(point immutable …)`
```

<!-- test: error.an-unmarked-record-reply-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
`origin` returns a `Point` with no capability word.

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

	export function origin() returns Point
		return Point.create(self.total, y: 0)
	end 'origin'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create()
	plotter.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:26:16: the message `Plotter.origin` returns a `Point` with no capability word, and this `spawn` makes `Plotter` a service — whose reply is handed to the green thread that awaits it, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `returns isolated …` or `returns immutable …`
```

<!-- test: error.an-unmarked-union-reply-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
A union that carries a `ByteArray` is data of the region like a record.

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

	export function find(key Integer) returns Outcome
		self.calls = self.calls + key
		return Outcome.missing
	end 'find'
end 'Finder'

function main() returns ExitCode
	let finder = spawn Finder.create()
	finder.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:23:15: the message `Finder.find` returns a `Outcome` with no capability word, and this `spawn` makes `Finder` a service — whose reply is handed to the green thread that awaits it, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `returns isolated …` or `returns immutable …`
```

<!-- test: error.an-unmarked-union-parameter-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
The same union as a parameter.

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

	export function record(outcome Outcome)
		let weight = match outcome 'weight'
			found(name) gives name.count() as Integer
			missing gives 0 as Integer
		end 'weight'
		self.calls = self.calls + weight
	end 'record'
end 'Finder'

function main() returns ExitCode
	let finder = spawn Finder.create()
	finder.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:27:15: parameter `outcome` of the message `Finder.record` is a `Outcome` with no capability word, and this `spawn` makes `Finder` a service — whose messages hand their arguments to another green thread, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `record(outcome isolated …)` or `record(outcome immutable …)`
```

<!-- test: error.an-unmarked-array-of-records-parameter-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
An array is data of the region whatever its element.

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

	export function plotAll(points PointArray)
		self.total = self.total + (points.count() as Integer)
	end 'plotAll'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create()
	plotter.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:26:16: parameter `points` of the message `Plotter.plotAll` is a `PointArray` with no capability word, and this `spawn` makes `Plotter` a service — whose messages hand their arguments to another green thread, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `plotAll(points isolated …)` or `plotAll(points immutable …)`
```

<!-- test: error.an-unmarked-array-of-numbers-parameter-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
An array of numbers is still an array: the elements are values, the array is not.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias IntegerArray = Array with Integer

service Summer
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function add(numbers IntegerArray)
		self.total = self.total + (numbers.count() as Integer)
	end 'add'
end 'Summer'

function main() returns ExitCode
	let summer = spawn Summer.create()
	summer.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:18:15: parameter `numbers` of the message `Summer.add` is a `IntegerArray` with no capability word, and this `spawn` makes `Summer` a service — whose messages hand their arguments to another green thread, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `add(numbers isolated …)` or `add(numbers immutable …)`
```

<!-- test: error.an-unmarked-interface-value-parameter-is-refused -->
<!-- skip: language difference: maxon refuses an interface value that holds a function value as a message's parameter (E3217), and this compiler lets it cross (D5); the call through the interface value that the message then makes is judged by E3221 unless the interface requires service (README, Services) -->
<!-- positions: moved -->
A value held at an interface type is a record behind a witness.

```maxon
public typealias Integer = int(i64.min to i64.max)

interface Shape
	function area() returns Integer
end 'Shape'

type Square implements Shape
	export var side as Integer

	static function create(side Integer) returns Self
		return Self{side: side}
	end 'create'

	export function area() returns Integer
		return self.side * self.side
	end 'area'
end 'Square'

service Painter
	var painted as Integer

	static function create() returns Self
		return Self{painted: 0}
	end 'create'

	export function paint(shape Shape)
		self.painted = self.painted + shape.area()
	end 'paint'
end 'Painter'

function main() returns ExitCode
	let painter = spawn Painter.create()
	painter.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:33:16: parameter `shape` of the message `Painter.paint` is a `Shape` with no capability word, and this `spawn` makes `Painter` a service — whose messages hand their arguments to another green thread, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `paint(shape isolated …)` or `paint(shape immutable …)`
```

<!-- test: error.an-unmarked-factory-parameter-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
`create` takes a `Point` with no capability word, and the `spawn` names `create`.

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

	static function create(origin Point) returns Self
		return Self{total: origin.x}
	end 'create'

	export function read() returns Integer
		return self.total
	end 'read'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create(Point.create(1))
	plotter.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:25:16: parameter `origin` of the factory `Plotter.create` is a `Point` with no capability word, and this `spawn` moves its arguments into the state of `Plotter`, a service — whose state is run by whichever green thread takes its next message, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `create(origin isolated …)` or `create(origin immutable …)`
```

<!-- test: only-the-factory-the-spawn-names-is-judged -->
<!-- skip: language difference: a static factory of a service is called only by a spawn, which starts the service whose handle the factory names as self.handle, where maxon calls it as a function too (README, Where it differs from Maxon: A service's factory is called by a spawn alone) -->
`fromPoint` takes an unmarked record but nothing spawns through it, so the roster of `Plotter` is as acceptable as its `create` is.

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

	static function create(total Integer) returns Self
		return Self{total: total}
	end 'create'

	static function fromPoint(origin Point) returns Self
		return Self{total: origin.x}
	end 'fromPoint'

	export function read() returns Integer
		return self.total
	end 'read'
end 'Plotter'

function main() returns ExitCode
	let local = Plotter.fromPoint(Point.create(4))
	let plotter = spawn Plotter.create(local.read())
	let answer = try await plotter.read() otherwise panic("main: a fresh plotter answers its first message")
	plotter.shutdown()
	return answer as ExitCode
end 'main'
```
```exitcode
4
```

<!-- test: error.an-unmarked-record-parameter-of-a-default-service-is-refused -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
A `default` service is spawned by the declaration, and the declaration is where the refusal lands.

```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

interface Greeter
	function greet(mutates self, point Point) returns Integer
end 'Greeter'

service Polite implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet(point Point) returns Integer
		self.calls = self.calls + 1
		return point.x
	end 'greet'
end 'Polite'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Greeter = spawn Polite.create()

function main() returns ExitCode
	let answer = try await Greeter.current().greet(Point.create(3)) otherwise 0
	return answer as ExitCode
end 'main'
```
```maxoncstderr
error E3217: <fragment>:29:19: parameter `point` of the message `Polite.greet` is a `Point` with no capability word, and this `spawn` makes `Polite` a service — whose messages hand their arguments to another green thread, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `greet(point isolated …)` or `greet(point immutable …)`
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

<!-- test: error.a-payload-free-union-takes-no-word -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
A union whose cases carry nothing is a number to the checker, so it has no region for `isolated` to qualify.

```maxon
typealias Integer = int(i64.min to i64.max)

union Signal
	stop
	go
end 'Signal'

service Relay
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function tell(signal isolated Signal)
		self.seen = self.seen + 1
	end 'tell'
end 'Relay'

function main() returns ExitCode
	let relay = spawn Relay.create()
	relay.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E2010: <fragment>:16:30: Expected 'a type' but got 'isolated'
```

<!-- test: values-and-handles-need-no-word -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
Numbers, `bool`, `String`, `Character`, an enum, a service handle and a `SharedValue` cell cross on parameter, reply and factory with no capability word.

```maxon
typealias Integer = int(i64.min to i64.max)

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias Counter = SharedValue with Integer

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
		return Self{calls: start + (label.byteLength() as Integer) + bonus}
	end 'create'

	export function name(text String) returns String
		self.calls = self.calls + 1
		return text.clone()
	end 'name'

	export function twice(n Integer) returns Integer
		return n * 2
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

	export function bump(cell Counter)
		cell.publish(cell.current() + 1)
	end 'bump'

	export function read() returns Integer
		return self.calls
	end 'read'
end 'Echo'

service Relay
	var seen as Integer

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function note(other Echo.handle) returns Echo.handle
		self.seen = self.seen + 1
		return other.clone()
	end 'note'
end 'Relay'

function main() returns ExitCode
	let echo = spawn Echo.create(1, label: "ab", mode: Mode.fast)
	let relay = spawn Relay.create()
	let cell = Counter.create(0 as Integer)
	let text = try await echo.name("hello") otherwise panic("main: echo answers name")
	let doubled = try await echo.twice(21) otherwise panic("main: echo answers twice")
	let mode = try await echo.pick(Mode.slow) otherwise panic("main: echo answers pick")
	let flipped = try await echo.flip(true) otherwise panic("main: echo answers flip")
	let letter = try await echo.letter('q') otherwise panic("main: echo answers letter")
	try echo.bump(cell.clone()) otherwise panic("main: echo takes bump")
	let calls = try await echo.read() otherwise panic("main: echo answers read")
	let again = try await relay.note(echo.handle) otherwise panic("main: relay answers note")
	let doubledAgain = try await again.twice(4) otherwise panic("main: the handed-back handle still reaches echo")
	relay.shutdown()
	echo.shutdown()
	print("{text} {doubled} {mode == Mode.slow} {flipped} {letter} {cell.current()} {calls} {doubledAgain}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
hello 42 true false q 1 4 8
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
		pending.cancel()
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

<!-- test: a-record-holding-an-os-handle-needs-no-word -->
<!-- skip: language difference: a linear value is a value with a destructor, which cannot be copied or dropped, so the rules of ownership and the Droppable bound refuse what maxon's linear rules refuse (README, Where it differs from Maxon: A type or a union opts out of copying with `is noncopyable`, and declares a destructor to opt out of dropping) -->
<!-- procs: 4 -->
A record with a field that is an OS handle is `unique` by that field, so it moves on a send and its parameter carries no capability word.
```maxon
type Door
	var listener as TcpListener

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener}
	end 'create'

	export function port() returns NetworkPort
		return self.listener.port()
	end 'port'
end 'Door'

service Gatehouse
	var visits as NetworkPort

	static function create() returns Self
		return Self{visits: 0}
	end 'create'

	export function portOf(door Door) returns NetworkPort
		return door.port()
	end 'portOf'
end 'Gatehouse'

function main() returns ExitCode
	let door = Door.create(try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1)
	let port = door.port()
	let gatehouse = spawn Gatehouse.create()
	let seen = try await gatehouse.portOf(door) otherwise return 2
	gatehouse.shutdown()
	print("{seen == port}\n")
	return 0
end 'main'
```
```stdout
true
```
```exitcode
0
```

<!-- test: error.a-record-holding-no-handle-keeps-its-word-beside-a-handle -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (README, Where it differs from Maxon: No alias subtyping (an alias implementing another), characters, region capabilities) -->
<!-- positions: moved -->
A `TcpListener` parameter is accepted unmarked, and the plain `Point` beside it is still refused.
```maxon
typealias Integer = int(i64.min to i64.max)

type Point
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Point'

service Watcher
	var total as Integer

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	export function watch(listener TcpListener, point Point)
		self.total = self.total + point.x + (listener.port() as Integer)
	end 'watch'
end 'Watcher'

function main() returns ExitCode
	let watcher = spawn Watcher.create()
	watcher.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3217: <fragment>:25:16: parameter `point` of the message `Watcher.watch` is a `Point` with no capability word, and this `spawn` makes `Watcher` a service — whose messages hand their arguments to another green thread, so what crosses must be owned by one side or read-only on both. `isolated` gives the value away: the sender builds it for this one send and no other name reaches it afterwards. `immutable` shares it: the sender freezes it (`freeze x.clone()`), and both threads only read it. Write it `watch(point isolated …)` or `watch(point immutable …)`
```

<!-- test: error.a-promise-parameter-keeps-e3217-after-an-unmarked-record -->
<!-- positions: moved -->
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
error E3217: <fragment>:30:13: parameter `p` of the message `Calc.hold` is a Promise, which is a green-thread handle its awaiter owns, and this `spawn` makes `Calc` a service — whose messages hand their arguments to another green thread. Send a `.clone()`, send the scalar it is derived from, or drop the parameter from the message
```

<!-- test: error.a-reply-the-cell-cannot-carry-keeps-e3140-after-an-unmarked-record -->
<!-- skip: language difference: a message may throw a union whose cases carry payloads, which the reply cell holds, where maxon's cell carries one error word and refuses it (E3140) (README, Where it differs from Maxon: A message may throw a union that carries payloads across its reply) -->
<!-- positions: moved -->
`wipe` throws a payload-carrying union, refused first by the rule that has always refused it, though `plot` declares an unmarked `Point` before it.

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

	export function plot(point Point)
		self.n = self.n + point.x
	end 'plot'

	export function wipe() returns Integer throws Trouble
		throw Trouble.detail("no")
	end 'wipe'
end 'Store'

function main() returns ExitCode
	let store = spawn Store.create()
	store.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3140: <fragment>:33:14: the message `Store.wipe` declares a reply that throws `Trouble`, a PAYLOAD-CARRYING union whose error flag is a heap box pointer — a reply's one error word holds an `ordinal + bias`, and a pointer is not an ordinal, and this `spawn` makes `Store` a service — whose reply-bearing messages resolve through a CELL, a green thread that never runs, carrying one value word and one error word. Return an integer, a `String`, a struct or a service handle, and throw a payload-free `enum`; or drop the `returns` and `throws` clauses, which makes the message fire-and-forget and gives it no reply to carry
```

<!-- test: error.a-state-field-holding-a-promise-keeps-e3216-beside-an-unmarked-record -->
<!-- positions: moved -->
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
error E3216: <fragment>:27:12: `Svc.pending` is a `IntPromiseArray` that can hold a Promise, which is a green-thread handle whose coroutine belongs to the strand that started it. `Svc` is a service, and a service's state is run by whichever green thread takes its next message, so a promise kept in it could be awaited or dropped by a strand that does not own its coroutine. `await` the promise (or `.cancel()` it) before the message or factory returns and keep its result in the field
```

<!-- test: error.a-type-parameter-keeps-e3217-beside-an-unmarked-record -->
<!-- positions: moved -->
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

<!-- test: an-isolated-interface-value-is-merged-into-an-interface-field -->
<!-- skip: 'merge' region expressions are not supported in minimaxon -->
`merge` of an isolated interface-typed parameter carries its witness into the field it fills, in a factory and in a
message.

```maxon
typealias Side = int(0 to 99)

interface Shape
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
		// TODO: 'merge' region expressions are not supported in minimaxon
		return Self{last: merge first}
	end 'create'

	export function keep(consumes shape Shape)
		// TODO: 'merge' region expressions are not supported in minimaxon
		self.last = merge shape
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
	keeper.shutdown()
	return (first * 10 + second) as ExitCode
end 'main'
```
```exitcode
43
```

<!-- test: an-isolated-parameter-is-sent-on-as-an-isolated-argument -->
<!-- skip: modify blocks are not supported in minimaxon -->
A function that receives an `isolated` value hands it to a message's `isolated` parameter, which moves it: the value
is the function's to give away, and no other name reaches it afterwards.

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

	export function add(consumes chunk Chunk)
		let added = chunk.cells.count() as Integer
		self.total = self.total + added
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
	let chunk = Chunk.create() as Chunk
	// TODO: modify blocks are not supported in minimaxon
	modify chunk 'fill'
		chunk.cells.push(1)
		chunk.cells.push(2)
		chunk.cells.push(3)
	end 'fill'
	forward(sink, chunk: chunk)
	let total = try await sink.read() otherwise panic("main: a fresh sink answers")
	sink.shutdown()
	return total as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: error.an-inline-range-message-parameter-is-refused-at-its-declaration -->
<!-- skip: language difference: a syntax error is the grammar's, refused where it stops as Expected X but got Y under minimaxon's own code, where maxon's parser picks another code or reads the form and a later pass refuses it (README, Where it differs from Maxon: A syntax error is the grammar's) -->
<!-- positions: moved -->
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
error E3005: <fragment>:11:30: Cannot use bare 'int' as a type. Define a typealias with range constraints, e.g., typealias MyInt = int(0 to 100)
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

<!-- test: error.a-record-read-from-an-isolated-parameter-keeps-self-read-only-in-its-statement -->
<!-- skip: language difference: ownership is refused by another rule (README, Where it differs from Maxon: A value has one owner) -->
<!-- positions: moved -->
A record read out of an `isolated` parameter is data its region still holds, so the statement that reads through it may not write the service's own field.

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

	export function plot(consumes point Point) returns Integer
		self.total = self.total + point.inner.n
		return self.total
	end 'plot'
end 'Plotter'

function main() returns ExitCode
	let plotter = spawn Plotter.create()
	let shape = Point.create(3) as Point
	let total = try await plotter.plot(shape) otherwise panic("main: a fresh plotter answers plot")
	plotter.shutdown()
	print("{total}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:28:3: cannot write 'total' through 'self', which is read-only while 'the isolated value' is open
```
