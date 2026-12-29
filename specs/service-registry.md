---
feature: service-registry
status: experimental
keywords: [service, interface, handle, requirement, conversion, await, freeze, frozen, thaw, sendable, E3016, E3136, E3197, E3215, E3221, E3901]
category: concurrency
---

# Interface handles and frozen reads

## Documentation

A service type that `implements I` is reached through `I.handle`, and a `T.handle` converts to `I.handle` at every door: an
argument, a return, a field initializer, an array element, a message argument, and a call through a function value, a closure
literal or a witness. A send through an `I.handle` builds one request and awaits one reply for whichever service the handle
holds, so a service is held to the interface's requirements where its handle becomes the interface's handle: every requirement
is a message of the service (`export` or `public`, `E3136`), with the signature the interface declares (`E3016`). A message that
awaits another party while it holds its own service is refused (`E3221`), as is one that calls through an interface that does
not declare `requires service`. A handler may send to a service it was given, and ending a worker before the collector it
sends to runs both queues out in order. A service that does not declare `implements I` has no `I.handle` (`E3005`).

A value that several services read is frozen: `freeze(x)` makes a `frozen with T` that any number of threads hold at once, and
`share(f)` is another owner of it. Its type may hold `var` fields, `Array`s, `Map`s, handles and fields of narrow integer
aliases, and every read sees the contents as they were frozen, whichever name it is read through. Every write is refused:
assigning a field of it or of anything reached through it, also through a `var` bound to it, a field declared `frozen with`, or
what a function hands back; calling a method that writes its receiver; passing a part of it to a `mutates` parameter (`E3197`).
A part of it is not moved out into a name or a field (`E3901`), since the function that later writes the name cannot see where
its value came from; `thaw(f)`, or a `.clone()` of the part, makes a value of one's own to change. A name moved into a second
name cannot be frozen (`E3102`), a record that holds an OS handle is not frozen (`E3017`), a message parameter whose graph reaches
a function value is refused (`E3217`), and a record that holds a promise is not put in an interface value (`E3919`).

A type that declares `where T implements sendable` is built only over a type its owner bounds. An alias `Pool with T` that a
generic type writes, in its body, in an extension of it or below the code that uses it, is judged once, where the alias is
declared (`E3215`), whichever file uses it; an alias an interface, or an extension of it, writes over its type parameter is judged for each
conformer that a module sees with it, and at each call, written out or made by a `for` or an interpolation, of an added
method that names the alias.

## Tests

<!-- test: an-interface-handle-sends-and-awaits -->
A handle at interface type sends a requirement that has no reply and awaits a returning one, exactly as the
service's own handle would.
```maxon
interface Tally
	function add(mutates self, by Integer)
	function total(mutates self) returns Integer
end 'Tally'

service Counter implements Tally has stopPolicy Drain
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function add(mutates self, by Integer)
		self.n = try self.n + by otherwise panic("out of range")
	end 'add'

	export function total(mutates self) returns Integer
		return self.n
	end 'total'
end 'Counter'

function main() returns ExitCode
	let counter = spawn Counter.create()
	let h = (counter.handle) as Tally.handle
	try h.add(4) otherwise panic("send add 4")
	try h.add(5) otherwise panic("send add 5")
	let total = try await h.total() otherwise 0
	let result = try total as ExitCode otherwise panic("out of range")
	counter.stop()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
9
```

<!-- test: a-handle-converts-to-its-interface-at-every-door -->
A `Fixed.handle` becomes a `Source.handle` at an argument, a return, a field initializer, an array element and
a message argument; each path ends in an awaited reply, and the replies are distinct powers of two. The message
argument comes back in the message's reply, because a message body never waits for another service's reply.

```maxon
typealias Integer = int(0 to 1000)

interface Source
	function value() returns Integer
end 'Source'

service Fixed implements Source has stopPolicy Drain
	let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	export function value() returns Integer
		return self.n
	end 'value'
end 'Fixed'

type Holder
	export let source as Source.handle

	static function create(consumes concrete Fixed.handle) returns Self
		return Self{source: concrete}
	end 'create'
end 'Holder'

service Relay has stopPolicy Drain
	var asked as Integer

	static function create() returns Self
		return Self{asked: 0}
	end 'create'

	export function ask(mutates self, source Source.handle) returns Source.handle
		self.asked = try self.asked + 1 otherwise panic("out of range")
		return source.clone()
	end 'ask'
end 'Relay'

typealias SourceArray = Array with Source.handle

function viaArgument(source Source.handle) returns Integer
	return try await source.value() otherwise 0
end 'viaArgument'

function viaReturn(consumes fixed Fixed.handle) returns Source.handle
	return fixed
end 'viaReturn'

function main() returns ExitCode
	let fixed2 = spawn Fixed.create(1)
	let fromArgument = viaArgument(fixed2.handle)
	let fixed1 = spawn Fixed.create(2)
	let returned = viaReturn(fixed1.handle)
	let fromReturn = try await returned.value() otherwise 0
	let fixed3 = spawn Fixed.create(4)
	let holder = Holder.create(fixed3.handle)
	let fromField = try await holder.source.value() otherwise 0
	var sources = SourceArray.create(0)
	let fixed4 = spawn Fixed.create(8)
	sources.push(fixed4.handle)
	let element = sources.get(0)
	let fromElement = try await element.value() otherwise 0
	let relay = spawn Relay.create()
	let fixed5 = spawn Fixed.create(16)
	let kept = try await relay.ask(fixed5.handle) otherwise panic("the relay answers")
	let fromMessage = try await kept.value() otherwise 0
	fixed1.stop()
	fixed2.stop()
	fixed3.stop()
	fixed4.stop()
	fixed5.stop()
	relay.stop()
	let total = fromArgument + fromReturn + fromField + fromElement + fromMessage
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
31
```

<!-- test: a-returning-message-may-be-sent-unawaited -->
A requirement that returns a value may be sent and its reply discarded: the message still runs, in FIFO order
before the awaited read that follows it.
```maxon
interface Bumper
	function bump(mutates self, by Integer) returns Integer
	function read() returns Integer
end 'Bumper'

service Counter implements Bumper has stopPolicy Drain
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function bump(mutates self, by Integer) returns Integer
		self.n = try self.n + by otherwise panic("out of range")
		return self.n
	end 'bump'

	export function read() returns Integer
		return self.n
	end 'read'
end 'Counter'

function drive(b Bumper.handle) returns Integer
	_ = try b.bump(5) otherwise panic("send bump 5")
	_ = try b.bump(2) otherwise panic("send bump 2")
	return try await b.read() otherwise 0
end 'drive'

function main() returns ExitCode
	let counter = spawn Counter.create()
	let result = try drive(counter.handle) as ExitCode otherwise panic("out of range")
	counter.stop()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: a-handle-converts-at-a-callees-argument -->
`probe(spawn Counter.create())` converts the `Counter.handle` to the `Tally.handle` that `probe` declares,
and `probeNumber` takes a plain number.
```maxon
interface Tally
	function total(mutates self) returns Integer
end 'Tally'

service Counter implements Tally has stopPolicy Drain
	var n as Integer

	static function create() returns Self
		return Self{n: 6}
	end 'create'

	export function total(mutates self) returns Integer
		self.n = try self.n + 1 otherwise panic("out of range")
		return self.n
	end 'total'
end 'Counter'

function probe(t Tally.handle) returns Integer
	return try await t.total() otherwise 0
end 'probe'

function probeNumber(n Integer) returns Integer
	return try n * 100 otherwise panic("out of range")
end 'probeNumber'

function main() returns ExitCode
	let counter = spawn Counter.create()
	let fromHandle = probe(counter.handle)
	let fromInteger = probeNumber(1)
	let result = try (fromHandle + fromInteger) as ExitCode otherwise panic("out of range")
	counter.stop()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
107
```

<!-- test: a-second-implementer-with-a-different-message-order -->
Each implementer has its own send table: `Ledger` declares the requirements in the opposite order and lays
out different fields, and a `Tally.handle` holding it still reaches the right messages.
```maxon
interface Tally
	function add(mutates self, by Integer)
	function total(mutates self) returns Integer
end 'Tally'

service Counter implements Tally has stopPolicy Drain
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function add(mutates self, by Integer)
		self.n = try self.n + by otherwise panic("out of range")
	end 'add'

	export function total(mutates self) returns Integer
		return self.n
	end 'total'
end 'Counter'

service Ledger implements Tally has stopPolicy Drain
	let label as String
	var adds as Integer
	var sum as Integer

	static function create() returns Self
		return Self{label: "a ledger label long enough to be a heap string", adds: 0, sum: 10}
	end 'create'

	export function total(mutates self) returns Integer
		return try self.sum + self.adds * 100 + (self.label.byteLength() as Integer) * 0 otherwise panic("out of range")
	end 'total'

	export function add(mutates self, by Integer)
		self.adds = try self.adds + 1 otherwise panic("out of range")
		self.sum = try self.sum + by otherwise panic("out of range")
	end 'add'
end 'Ledger'

function drive(t Tally.handle, by Integer) returns Integer
	try t.add(by) otherwise panic("send add")
	return try await t.total() otherwise 0
end 'drive'

function main() returns ExitCode
	let counter = spawn Counter.create()
	let fromCounter = drive(counter.handle, by: 3)
	let ledger = spawn Ledger.create()
	let fromLedger = drive(ledger.handle, by: 4)
	let result = try (fromCounter + fromLedger) as ExitCode otherwise panic("out of range")
	ledger.stop()
	counter.stop()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
117
```

<!-- test: error.an-await-cycle-through-a-second-implementer -->
`Innocent`, the first implementer of `Echo`, awaits nothing. `Relay`, the second, awaits `Bouncer`, and
`Bouncer` awaits through an `Echo.handle`, which may hold a `Relay`, so the two could wait on each other. A
message never waits, so `Relay.echo` and `Bouncer.back` are each refused, and the await through the interface
handle is refused whichever implementer the handle holds, not only the first.
```maxon
interface Echo
	function echo(mutates self) returns Integer
end 'Echo'

service Innocent implements Echo has stopPolicy Drain
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function echo(mutates self) returns Integer
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return 1
	end 'echo'
end 'Innocent'

service Relay implements Echo has stopPolicy Drain
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function echo(mutates self) returns Integer
		self.calls = try self.calls + 1 otherwise panic("out of range")
		let innocent = spawn Innocent.create()
		return try await spawnBouncer().back(innocent.handle) otherwise 0
	end 'echo'
end 'Relay'

service Bouncer has stopPolicy Drain
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function back(e Echo.handle) returns Integer
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return try await e.echo() otherwise 0
	end 'back'
end 'Bouncer'

function spawnBouncer() returns Bouncer.handle
	let bouncer = spawn Bouncer.create()
	return bouncer.handle
end 'spawnBouncer'

function main() returns ExitCode
	let relay = spawn Relay.create()
	let answer = try await relay.echo() otherwise 0
	return try answer as ExitCode otherwise panic("out of range")
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3221: <fragment>:26:2: the message 'echo' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: <fragment>:40:2: the message 'back' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-message-with-a-float-parameter -->
A message with no reply takes a `float` argument. A reply cell carries one integer word (E3140), so the
awaited answer is the average in hundredths.
```maxon
service Averager has stopPolicy Drain
	var total as FullRangeFloat
	var count as Integer

	static function create() returns Self
		return Self{total: 0.0, count: 0}
	end 'create'

	export function take(mutates self, celsius FullRangeFloat)
		self.total = self.total + celsius
		self.count = try self.count + 1 otherwise panic("out of range")
	end 'take'

	export function averageHundredths() returns Integer
		let average = (self.total / (self.count as FullRangeFloat))
		return try trunc(average * 100.0) otherwise panic("out of range")
	end 'averageHundredths'
end 'Averager'

function main() returns ExitCode
	let h = spawn Averager.create()
	try h.take(20.25) otherwise panic("send take 20.25")
	try h.take(21.5) otherwise panic("send take 21.5")
	try h.take(22.75) otherwise panic("send take 22.75")
	let hundredths = try await h.averageHundredths() otherwise 0
	print("{hundredths}\n")
	h.stop()
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
2150
```

<!-- test: error.an-implementer-that-throws-another-error-than-its-interface-declares-is-refused -->
`Worker.work` throws `LeftError`. `Left` throws it, and `Right` throws its own enum, `RightError`: a send through
`Worker.handle` builds one request and awaits one reply for whichever implementer the handle holds, so an implementer
that declares another reply is refused at its declaration.

```maxon
typealias Integer = int(0 to 1000)

enum LeftError implements Error
	refused
end 'LeftError'

enum RightError implements Error
	busy
end 'RightError'

interface Worker
	function work(mutates self) returns Integer throws LeftError
end 'Worker'

service Left implements Worker has stopPolicy Drain
	var runs as Integer

	static function create() returns Self
		return Self{runs: 0}
	end 'create'

	export function work(mutates self) returns Integer throws LeftError
		self.runs = try self.runs + 1 otherwise panic("out of range")
		if self.runs > 5 'tooMany'
			throw LeftError.refused
		end 'tooMany'
		return 1
	end 'work'
end 'Left'

service Right implements Worker has stopPolicy Drain
	var runs as Integer

	static function create() returns Self
		return Self{runs: 0}
	end 'create'

	export function work(mutates self) returns Integer throws RightError
		self.runs = try self.runs + 1 otherwise panic("out of range")
		if self.runs > 5 'tooMany'
			throw RightError.busy
		end 'tooMany'
		return 2
	end 'work'
end 'Right'

function ask(w Worker.handle) returns Integer
	return try await w.work() otherwise 0
end 'ask'

function main() returns ExitCode
	let left = spawn Left.create()
	let right = spawn Right.create()
	let total = ask(left.handle) + ask(right.handle)
	left.stop()
	right.stop()
	return try total as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3016: specs/service-registry/error.an-implementer-that-throws-another-error-than-its-interface-declares-is-refused.maxon:32:9: Partial interface implementation: type 'Right' has 1 method(s) with wrong signature:
  - work(mutates self) returns Integer throws RightError (expected work(mutates self) returns Integer throws LeftError)
```

<!-- test: a-handle-converts-at-a-function-value-call -->
A call through a function value is a door too: the `Fixed.handle` argument converts to the `Source.handle`
the function type declares.
```maxon
interface Source
	function value() returns Integer
	function bump(mutates self, by Integer)
end 'Source'

service Fixed implements Source has stopPolicy Drain
	var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	export function value() returns Integer
		return self.n
	end 'value'

	export function bump(mutates self, by Integer)
		self.n = try self.n + by otherwise panic("out of range")
	end 'bump'
end 'Fixed'

typealias SourceBumper = function(Source.handle)

function bumpSource(source Source.handle)
	try source.bump(5) otherwise panic("send bump")
end 'bumpSource'

function through(f SourceBumper, source Source.handle)
	f(source)
end 'through'

function main() returns ExitCode
	let f = bumpSource
	let first = spawn Fixed.create(1)
	f(first)
	let second = spawn Fixed.create(5)
	through(bumpSource, source: second)
	let direct = try await first.value() otherwise 0
	let passed = try await second.value() otherwise 0
	let result = try (direct * 10 + passed) as ExitCode otherwise panic("out of range")
	second.stop()
	first.stop()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
70
```

<!-- test: a-handle-converts-at-a-closure-literal-call -->
A closure literal whose parameter is written `Source.handle` inline takes a `Fixed.handle` argument
converted at the call.
```maxon
interface Source
	function value() returns Integer
end 'Source'

service Fixed implements Source has stopPolicy Drain
	let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	export function value() returns Integer
		return self.n
	end 'value'
end 'Fixed'

function main() returns ExitCode
	let f = function(s Source.handle) gives (try await s.value() otherwise 0)
	let fixed = spawn Fixed.create(3)
	let result = try f(fixed.handle) as ExitCode otherwise panic("out of range")
	fixed.stop()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
3
```

<!-- test: a-handle-converts-at-a-witness-call -->
A requirement taking a `Tally.handle`, called through a value held at its interface type, converts the
`Counter.handle` argument like any other call.
```maxon
interface Tally
	function total(mutates self) returns Integer
end 'Tally'

service Counter implements Tally has stopPolicy Drain
	var n as Integer

	static function create() returns Self
		return Self{n: 6}
	end 'create'

	export function total(mutates self) returns Integer
		self.n = try self.n + 1 otherwise panic("out of range")
		return self.n
	end 'total'
end 'Counter'

interface Probe
	function read(t Tally.handle)
end 'Probe'

type Doubling implements Probe
	let factor as Integer

	static function create(factor Integer) returns Self
		return Self{factor: factor}
	end 'create'

	function read(t Tally.handle)
		for _ in 0 upto self.factor 'sends'
			_ = try t.total() otherwise panic("send total")
		end 'sends'
	end 'read'
end 'Doubling'

type Holder
	export let probe as Probe

	static function create(consumes probe Probe) returns Self
		return Self{probe: probe}
	end 'create'
end 'Holder'

function main() returns ExitCode
	let holder = Holder.create(Doubling.create(2))
	let counter = spawn Counter.create()
	holder.probe.read(counter)
	let result = try (try await counter.total() otherwise 0) as ExitCode otherwise panic("out of range")
	counter.stop()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
9
```

<!-- test: error.a-spawned-service-missing-an-interface-message-is-a-diagnostic -->
A spawned service that declares an interface it does not fully implement is refused like any other partial conformer, naming the missing requirement.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function value() returns Count
		return self.n
	end 'value'
end 'B'

function main() returns ExitCode
	let a = spawn A.create()
	let h = (a.handle) as Pinger.handle
	let b = spawn B.create()
	print("{try await h.ping() otherwise 0}\n")
	print("{try await b.value() otherwise 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/service-registry/error.a-spawned-service-missing-an-interface-message-is-a-diagnostic.maxon:20:9: Partial interface implementation: type 'B' is missing 1 method(s):
  - ping() returns Count
```

<!-- test: error.a-non-conforming-service-spawned-first-is-still-reported-as-partial -->
The same program with the non-conforming service spawned first: the order of the spawns does not decide which diagnostic is reported.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function value() returns Count
		return self.n
	end 'value'
end 'B'

function main() returns ExitCode
	let b = spawn B.create()
	let a = spawn A.create()
	let h = (a.handle) as Pinger.handle
	print("{try await h.ping() otherwise 0}\n")
	print("{try await b.value() otherwise 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/service-registry/error.a-non-conforming-service-spawned-first-is-still-reported-as-partial.maxon:20:9: Partial interface implementation: type 'B' is missing 1 method(s):
  - ping() returns Count
```

<!-- test: error.a-non-conforming-service-as-the-handle-is-reported-as-partial -->
The non-conforming service is declared first and is the one converted to the interface handle.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function value() returns Count
		return self.n
	end 'value'
end 'B'

service A implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

function main() returns ExitCode
	let a = spawn A.create()
	let b = spawn B.create()
	let h = (b.handle) as Pinger.handle
	print("{try await h.ping() otherwise 0}\n")
	print("{try await a.ping() otherwise 0}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/service-registry/error.a-non-conforming-service-as-the-handle-is-reported-as-partial.maxon:8:9: Partial interface implementation: type 'B' is missing 1 method(s):
  - ping() returns Count
```

<!-- test: error.an-interface-message-no-service-implements-is-refused -->
When no service implementing the interface declares the requirement, the handle has no such message to send.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function value() returns Count
		return self.n
	end 'value'
end 'B'

function main() returns ExitCode
	let b = spawn B.create()
	let h = (b.handle) as Pinger.handle
	let v = try await h.ping() otherwise 0
	print("{v}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: <fragment>:8:9: Partial interface implementation: type 'B' is missing 1 method(s):
  - ping() returns Count
```

<!-- test: error.a-withheld-interface-message-is-refused -->
A service that declares the requirement as a private method withholds it: it is not a message, so the service cannot become a `Pinger.handle`, and the conversion is refused.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'B'

function main() returns ExitCode
	let a = spawn A.create()
	let h = (a.handle) as Pinger.handle
	let b = spawn B.create()
	let v = try await h.ping() otherwise 0
	let w = try await b.ping() otherwise 0
	print("{v} {w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3136: <fragment>:34:21: `interface Pinger` requires `ping`, and `service A` implements it, but not as an `export` or `public` instance method — so it is not a message of `A`, and `Pinger.handle` cannot send it to every service behind it. Declare `ping` on `A` as an `export` or `public` instance method
```
<!-- test: an-interface-handle-held-in-an-array-shuts-down-cleanly -->
An interface handle held in an array element, beside a second service, shuts down cleanly when every conformer exports the requirement.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'B'

typealias PingerHandles = Array with Pinger.handle

function main() returns ExitCode
	var handles = PingerHandles.create(0)
	let a = spawn A.create()
	handles.push((a.handle) as Pinger.handle)
	let b = spawn B.create()
	let w = try await b.ping() otherwise 0
	print("{handles.count()} {w}\n")
	b.stop()
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 9
```

<!-- test: an-interface-handle-held-in-a-binding-shuts-down-cleanly -->
An interface handle held in a binding and sent to, beside a second service, shuts down cleanly.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'B'

function main() returns ExitCode
	let a = spawn A.create()
	let h = (a.handle) as Pinger.handle
	let b = spawn B.create()
	let v = try await h.ping() otherwise 0
	let w = try await b.ping() otherwise 0
	print("{v} {w}\n")
	b.stop()
	a.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 9
```

<!-- test: error.a-withheld-interface-message-spawned-first-is-refused -->
The order of the spawns does not decide whether the conversion of a service that withholds a requirement is refused.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'B'

function main() returns ExitCode
	let b = spawn B.create()
	let a = spawn A.create()
	let h = (a.handle) as Pinger.handle
	let v = try await h.ping() otherwise 0
	let w = try await b.ping() otherwise 0
	print("{v} {w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3136: <fragment>:35:21: `interface Pinger` requires `ping`, and `service A` implements it, but not as an `export` or `public` instance method — so it is not a message of `A`, and `Pinger.handle` cannot send it to every service behind it. Declare `ping` on `A` as an `export` or `public` instance method
```
<!-- test: a-service-behind-a-derived-interface-widens-to-the-base-handle -->
A service implementing a derived interface converts to its base interface's handle, beside a service implementing the base directly.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

interface Sub extends Pinger
	function tag() returns Count
end 'Sub'

service A implements Sub has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'

	export function tag() returns Count
		return 1
	end 'tag'
end 'A'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'B'

function main() returns ExitCode
	let b = spawn B.create()
	let a = spawn A.create()
	let h = (a.handle) as Pinger.handle
	let v = try await h.ping() otherwise 0
	let w = try await b.ping() otherwise 0
	print("{v} {w}\n")
	a.stop()
	b.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 9
```

<!-- test: error.a-withheld-interface-message-with-no-send-is-refused -->
The conversion alone is judged. `a.handle` becomes a `Pinger.handle` although `A` withholds `ping` as a private method,
and no message is sent through the handle: the program only keeps the converted handle in an array and awaits `ping` on
`B`, which is a message. The conversion is refused where it is written.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger has stopPolicy Drain
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'B'

typealias PingerHandles = Array with Pinger.handle

function main() returns ExitCode
	let handles = PingerHandles.create(0)
	let a = spawn A.create()
	handles.push((a.handle) as Pinger.handle)
	let b = spawn B.create()
	let w = try await b.ping() otherwise 0
	print("{handles.count()} {w}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3136: <fragment>:37:26: `interface Pinger` requires `ping`, and `service A` implements it, but not as an `export` or `public` instance method — so it is not a message of `A`, and `Pinger.handle` cannot send it to every service behind it. Declare `ping` on `A` as an `export` or `public` instance method
```

<!-- test: a-handler-sends-to-a-service-it-was-given-before-it-replies -->
Each worker holds the ledger's handle as a `Ledger.handle`. Its handler sends `add` before it replies, so the `total` that
`main` sends after both replies is queued behind both adds and answers 3 + 4.
```maxon
typealias Count = int(0 to 1000)

interface Ledger
	function add(mutates self, by Count)
	function total() returns Count
end 'Ledger'

service Tally implements Ledger has stopPolicy Drain
	var n as Count

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function add(mutates self, by Count)
		self.n = try self.n + by otherwise panic("out of range")
	end 'add'

	export function total() returns Count
		return self.n
	end 'total'
end 'Tally'

service Worker has stopPolicy Drain
	let k as Count
	let ledger as Ledger.handle

	static function create(k Count, consumes ledger Ledger.handle) returns Self
		return Self{k: k, ledger: ledger}
	end 'create'

	export function run() returns Count
		try self.ledger.add(self.k) otherwise panic("send add")
		return self.k
	end 'run'
end 'Worker'

function main() returns ExitCode
	let tally = spawn Tally.create()
	let a = spawn Worker.create(3, ledger: (tally.handle) as Ledger.handle)
	let b = spawn Worker.create(4, ledger: (tally.handle) as Ledger.handle)
	let fromA = try await a.run() otherwise 0
	let fromB = try await b.run() otherwise 0
	if fromA != 3 'workerA'
		panic("bad")
	end 'workerA'
	if fromB != 4 'workerB'
		panic("bad")
	end 'workerB'
	let total = try await tally.total() otherwise 0
	print("{total}\n")
	a.stop()
	b.stop()
	tally.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7
```

<!-- test: error.a-service-that-does-not-declare-an-interface-has-no-handle-of-it -->
`Stranger` has a `greet` of the right shape, but it does not declare `implements Greeter`, so its handle is no
`Greeter.handle`: the conversion is refused where it is written.
```maxon
typealias Count = int(0 to 1000)

interface Greeter
	function greet(mutates self) returns Count
end 'Greeter'

service Stranger has stopPolicy Drain
	var calls as Count

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet(mutates self) returns Count
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return 7
	end 'greet'
end 'Stranger'

function main() returns ExitCode
	let stranger = spawn Stranger.create()
	let greeter = (stranger.handle) as Greeter.handle
	let answer = try await greeter.greet() otherwise 0
	stranger.stop()
	return answer as ExitCode
end 'main'
```
```maxoncstderr
error E3005: specs/service-registry/error.a-service-that-does-not-declare-an-interface-has-no-handle-of-it.maxon:23:34: 'Stranger' does not implement 'Greeter', so its handle is no handle of 'Greeter': declare 'service Stranger implements Greeter has stopPolicy Drain'
```

<!-- test: a-worker-forwards-to-a-collector-while-both-drain -->
`main` sends three messages to a worker and ends it; the worker's handler sends each number to the collector through a
`Sink.handle`. The collector is ended after the worker, so it runs the three sends the worker made, in order, before it
stops.
```maxon
typealias Count = int(0 to 1000)

interface Sink
	function put(mutates self, n Count)
end 'Sink'

service Collector implements Sink has stopPolicy Drain
	var received as Count

	static function create() returns Self
		return Self{received: 0}
	end 'create'

	export function put(mutates self, n Count)
		self.received = try self.received + 1 otherwise panic("out of range")
		print("put {n} ({self.received})\n")
	end 'put'
end 'Collector'

service Worker has stopPolicy Drain
	let sink as Sink.handle
	var worked as Count

	static function create(consumes sink Sink.handle) returns Self
		return Self{sink: sink, worked: 0}
	end 'create'

	export function work(mutates self, n Count)
		self.worked = try self.worked + 1 otherwise panic("out of range")
		try self.sink.put(n) otherwise panic("send put")
	end 'work'
end 'Worker'

function main() returns ExitCode
	let collector = spawn Collector.create()
	let worker = spawn Worker.create((collector.handle) as Sink.handle)
	try worker.work(1) otherwise panic("send work 1")
	try worker.work(2) otherwise panic("send work 2")
	try worker.work(3) otherwise panic("send work 3")
	worker.stop()
	collector.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
put 1 (1)
put 2 (2)
put 3 (3)
```

<!-- test: a-frozen-record-may-hold-a-spawned-handle -->
A handle is nothing a share walk refuses: a frozen `Route` holds the handle of a spawned service, and `main` awaits a reply
through it.
```maxon
typealias Count = int(0 to 1000)

interface Greeter
	function greet(mutates self) returns Count
end 'Greeter'

service Polite implements Greeter has stopPolicy Drain
	var calls as Count

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet(mutates self) returns Count
		self.calls = try self.calls + 1 otherwise panic("out of range")
		return 7
	end 'greet'
end 'Polite'

type Route
	export let greeter as Greeter.handle

	static function create(consumes greeter Greeter.handle) returns Self
		return Self{greeter: greeter}
	end 'create'
end 'Route'

function main() returns ExitCode
	let polite = spawn Polite.create()
	let route = freeze(Route.create((polite.handle) as Greeter.handle))
	let answer = try await route.greeter.greet() otherwise 0
	polite.stop()
	return try answer as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-frozen-record-of-a-narrow-int-field-is-read -->
A field of a narrow integer alias is a scalar like any other: the share walk that marks the value before it is frozen has
nothing to follow there.
```maxon
typealias Count = int(0 to 1000)

type Config
	export let n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

function main() returns ExitCode
	let config = freeze(Config.create(3))
	return try config.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```

<!-- test: a-frozen-record-of-a-narrow-int-field-in-a-nested-record-is-read -->
The same narrow field one record down: the walk descends into `inner` and finds only a scalar there.
```maxon
typealias Count = int(0 to 1000)

type Inner
	export let count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Inner'

type Config
	export let inner as Inner

	static function create(count Count) returns Self
		return Self{inner: Inner.create(count)}
	end 'create'
end 'Config'

function main() returns ExitCode
	let config = freeze(Config.create(6))
	return try config.inner.count as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
6
```

<!-- test: a-frozen-value-held-across-a-replacement-stays-valid -->
`held` shares the first snapshot, and `current` is then bound to two other frozen snapshots. The first stays readable
through `held`, and the replaced ones are freed by the time the leak gate reads its counters (a leak would exit 99).
```maxon
typealias Count = int(0 to 1000)

type Snapshot
	export let n as Count
	export let label as String

	static function create(n Count, consumes label String) returns Self
		return Self{n: n, label: label}
	end 'create'
end 'Snapshot'

function main() returns ExitCode
	var current = freeze(Snapshot.create(3, label: "the first snapshot, long enough to be a heap string"))
	let held = share(current)
	current = freeze(Snapshot.create(4, label: "the second snapshot, long enough to be a heap string"))
	current = freeze(Snapshot.create(5, label: "the third snapshot, long enough to be a heap string"))
	if current.n != 5 'latest'
		return 1
	end 'latest'
	print("{held.label}\n")
	return try held.n as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```
```stdout
the first snapshot, long enough to be a heap string
```

<!-- test: a-replaced-frozen-value-is-freed-while-the-holder-lives -->
A variable bound to a thousand frozen snapshots in turn holds the live allocations of its current value and a bounded few
more: each replaced snapshot is freed when the variable is rebound, not kept until the variable ends.
```maxon
typealias Count = int(i64.min to i64.max)

type Snapshot
	export let n as Count
	export let label as String

	static function create(n Count, consumes label String) returns Self
		return Self{n: n, label: label}
	end 'create'
end 'Snapshot'

let publishes = 1000

let allowedGrowth = 16

function main() returns ExitCode
	var current = freeze(Snapshot.create(0, label: "snapshot 0, long enough to be a heap string"))
	let before = try HeapStats.allocationsLive() as Count otherwise panic("out of range")
	var n = 1 as Count
	while n <= publishes 'eachReplace'
		current = freeze(Snapshot.create(n, label: "snapshot {n}, long enough to be a heap string"))
		n = n + 1
	end 'eachReplace'
	let live = try HeapStats.allocationsLive() as Count otherwise panic("out of range")
	let growth = live - before
	if growth > allowedGrowth 'unbounded'
		print("the holder keeps {growth} more live allocations after {publishes} replacements\n")
		return 1
	end 'unbounded'
	print("{current.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1000
```

<!-- test: a-frozen-record-with-a-var-field-behind-a-let-field-is-read-by-a-service -->
`tally` is a `let` field that holds a `Tally` whose `count` is a `var`. A service reads the count through the whole path of
the frozen record, and `main` reads the same record.
```maxon
typealias Count = int(0 to 1000)

type Tally
	export var count as Count

	static function create(count Count) returns Self
		return Self{count: count}
	end 'create'
end 'Tally'

type Config
	export let tally as Tally

	static function create(count Count) returns Self
		return Self{tally: Tally.create(count)}
	end 'create'
end 'Config'

service Reader has stopPolicy Drain
	var reads as Count

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function count(mutates self, config frozen with Config) returns Count
		self.reads = try self.reads + 1 otherwise panic("out of range")
		return config.tally.count
	end 'count'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	let config = freeze(Config.create(3))
	let seen = try await reader.count(share(config)) otherwise 0
	print("service={seen} main={config.tally.count}\n")
	reader.stop()
	return try seen as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
3
```
```stdout
service=3 main=3
```

<!-- test: a-frozen-record-holding-an-array-is-read-by-a-service -->
An `Array` field is frozen with the record: the service walks it with a `for` in each of two messages, and `main` counts
the elements of the second record.
```maxon
typealias Count = int(0 to 1000)

typealias Scores = Array with Count

type Board
	export let scores as Scores

	static function create(top Count) returns Self
		var scores = Scores.create(0)
		scores.push(top)
		scores.push(try top * 2 otherwise panic("out of range"))
		return Self{scores: scores}
	end 'create'
end 'Board'

service Summer has stopPolicy Drain
	var sums as Count

	static function create() returns Self
		return Self{sums: 0}
	end 'create'

	export function total(mutates self, board frozen with Board) returns Count
		var sum = 0 as Count
		for score in board.scores 'eachScore'
			sum = try sum + score otherwise panic("out of range")
		end 'eachScore'
		self.sums = try self.sums + 1 otherwise panic("out of range")
		return sum
	end 'total'
end 'Summer'

function main() returns ExitCode
	let summer = spawn Summer.create()
	let first = freeze(Board.create(1))
	let second = freeze(Board.create(4))
	let before = try await summer.total(share(first)) otherwise 0
	let after = try await summer.total(share(second)) otherwise 0
	print("before={before} after={after} count={second.scores.count()}\n")
	summer.stop()
	return try before * 10 + after as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
42
```
```stdout
before=3 after=12 count=2
```

<!-- test: a-frozen-record-holding-a-map-is-read-by-a-service -->
A `Map` field is frozen with the record: the service looks a key up in each of two frozen records.
```maxon
typealias Count = int(0 to 1000)

typealias Ranks = Map with (String, Count)

type Ladder
	export let ranks as Ranks

	static function create(first Count) returns Self
		var ranks = Ranks.create()
		ranks.upsert("first", value: first)
		return Self{ranks: ranks}
	end 'create'
end 'Ladder'

service Lookup has stopPolicy Drain
	var looks as Count

	static function create() returns Self
		return Self{looks: 0}
	end 'create'

	export function first(mutates self, ladder frozen with Ladder) returns Count
		self.looks = try self.looks + 1 otherwise panic("out of range")
		return try ladder.ranks.get("first") otherwise 0
	end 'first'
end 'Lookup'

function main() returns ExitCode
	let lookup = spawn Lookup.create()
	let before = try await lookup.first(freeze(Ladder.create(1))) otherwise 0
	let after = try await lookup.first(freeze(Ladder.create(6))) otherwise 0
	print("before={before} after={after}\n")
	lookup.stop()
	return try before * 10 + after as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
16
```
```stdout
before=1 after=6
```

<!-- test: a-record-written-before-it-is-frozen-is-read-by-a-service -->
`next` is written while `main` still owns it and then frozen; the service reads the written value, where it read the
first record's own.
```maxon
typealias Count = int(0 to 1000)

type Config
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

service Reader has stopPolicy Drain
	var reads as Count

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function read(mutates self, config frozen with Config) returns Count
		self.reads = try self.reads + 1 otherwise panic("out of range")
		return config.n
	end 'read'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	let before = try await reader.read(freeze(Config.create(2))) otherwise 0
	var next = Config.create(2)
	next.n = try next.n + 5 otherwise panic("out of range")
	let after = try await reader.read(freeze(next)) otherwise 0
	print("before={before} after={after}\n")
	reader.stop()
	return try before * 10 + after as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
27
```
```stdout
before=2 after=7
```

<!-- test: a-frozen-record-holding-a-plain-shape-is-read-while-another-shape-holds-a-function-value -->
In a program that spawns a service, `stepped` converts a `Stepper`, which holds a function value, to a `Shape`, and a
frozen `Config` holds a `Plain` shape. What the frozen record holds is what its freeze judges, so the program reads `1 2`.
```maxon
typealias Tally = int(0 to 1024)

typealias Step = function(Tally) returns Tally

service Door has stopPolicy Drain
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = n
	end 'look'
end 'Door'

interface Shape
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

type Stepper implements Shape
	export let step as Step

	static function create(consumes step Step) returns Self
		return Self{step: step}
	end 'create'

	function area() returns Tally
		return self.step(1)
	end 'area'
end 'Stepper'

type Config
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Config'

function stepped() returns Shape
	return Stepper.create(function(n) gives try n + 1 otherwise panic("out of range"))
end 'stepped'

function main() returns ExitCode
	let door = spawn Door.create()
	door.stop()
	let config = freeze(Config.create(Plain.create()))
	print("{config.shape.area()} {stepped().area()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 2
```

<!-- test: error.a-frozen-record-holding-a-function-value-is-refused-as-a-message-parameter -->
A frozen `Config` holds a function value, which a message could call only by waiting on what it cannot see, so the
`read` message's `frozen with Config` parameter is refused where it is declared.
```maxon
typealias Count = int(0 to 1000)

typealias Step = function(Count) returns Count

type Config
	export let step as Step

	static function create() returns Self
		return Self{step: function(n Count) gives try n + 1 otherwise panic("out of range")}
	end 'create'
end 'Config'

service Reader has stopPolicy Drain
	var reads as Count

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function read(mutates self, config frozen with Config) returns Count
		self.reads = try self.reads + 1 otherwise panic("out of range")
		return config.step(2)
	end 'read'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	let config = freeze(Config.create())
	let seen = try await reader.read(config) otherwise 0
	reader.stop()
	return try seen as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3217: <fragment>:21:18: the parameter 'config' of the message 'read' takes a 'frozen with Config', which cannot cross into a service: 'Step' is a function value, a closure that a message could call only by waiting on what it cannot see; send a value the service owns from then on, or share a 'frozen with T'
```

<!-- test: error.a-record-holding-an-os-handle-is-not-frozen -->
An OS handle is ended by its one owner, so a record that holds a `TcpClient` has no last owner a frozen value could
drop: `freeze` of the `Config` is refused.
```maxon
type Config
	export let client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'
end 'Config'

function wrap(consumes client TcpClient)
	let config = freeze(Config.create(client))
end 'wrap'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/service-registry/error.a-record-holding-an-os-handle-is-not-frozen.maxon:11:15: the value given to 'freeze' must be Droppable, but 'Config' holds 'TcpClient' in its field 'client'; 'TcpClient' has a destructor: a 'TcpClient' is ended only by calling one of its destructors; remove them if its values may be copied and dropped
```

<!-- test: error.a-record-that-holds-a-promise-is-not-put-in-an-interface-value -->
In a program that spawns a service, a `Pending` holds a promise, whose coroutine belongs to the strand that started it. A
`Shape` value crosses between threads with what it holds, so `later` is refused where it converts the `Pending`, before
any `freeze` judges what the frozen record may hold.
```maxon
typealias Tally = int(0 to 1024)

typealias TallyPromise = Promise with Tally

function work() returns Tally
	Scheduler.yield()
	return 7
end 'work'

service Door has stopPolicy Drain
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(mutates self, n Tally)
		self.seen = n
	end 'look'
end 'Door'

interface Shape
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

type Pending implements Shape
	export let pending as TallyPromise

	static function create(consumes pending TallyPromise) returns Self
		return Self{pending: pending}
	end 'create'

	function area() returns Tally
		return 2
	end 'area'
end 'Pending'

type Config
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Config'

function later() returns Shape
	return Pending.create(async work())
end 'later'

function main() returns ExitCode
	let door = spawn Door.create()
	door.stop()
	let config = freeze(Config.create(Plain.create()))
	print("{config.shape.area()} {later().area()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:58:2: a value of 'Pending' cannot be put in a 'Shape' value, which crosses between threads with what it holds: 'Promise with Tally' is a promise, whose coroutine belongs to the strand that started it; keep it at 'Pending'
```

<!-- test: error.a-name-bound-to-a-record-with-only-let-fields-moves-it-before-a-freeze -->
A record that nothing can write is still moved by `let alias = fresh`, not shared: freezing `fresh` afterwards is a use of
a moved value.
```maxon
typealias Count = int(0 to 1000)

type Config
	export let n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

function main() returns ExitCode
	let fresh = Config.create(4)
	let alias = fresh
	let config = freeze(fresh)
	return try alias.n + config.n otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:15:22: use of moved value 'fresh': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: error.a-name-bound-to-a-record-with-a-var-field-moves-it-before-a-freeze -->
`let w = fresh` moves the record, written or not, so freezing `fresh` after it is a use of a moved value.
```maxon
typealias Count = int(0 to 1000)

type Config
	export var n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

function main() returns ExitCode
	var fresh = Config.create(3)
	fresh.n = 4
	let w = fresh
	let config = freeze(fresh)
	return try w.n + config.n otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:22: use of moved value 'fresh': its ownership moved to another binding at an earlier bind or assignment; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-field-store-through-a-frozen-field-is-refused -->
A `Wrap` holds the frozen `Inner` in a `var` field, and `w.inner.x = 9` writes through it: the store is refused, because the
contents of a frozen value are shared with its other owners.
```maxon
typealias Count = int(0 to 1000)

type Inner
	export var x as Count

	static function create(x Count) returns Self
		return Self{x: x}
	end 'create'
end 'Inner'

type Wrap
	export var inner as frozen with Inner

	static function around(consumes inner frozen with Inner) returns Self
		return Self{inner: inner}
	end 'around'
end 'Wrap'

function main() returns ExitCode
	let inner = freeze(Inner.create(1))
	var w = Wrap.around(share(inner))
	w.inner.x = 9
	return try inner.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3197: <fragment>:23:2: 'w.inner.x' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.a-var-bound-to-a-frozen-read-may-not-be-written -->
Binding the frozen record to a `var` does not make it writable: `w` shares the record, so the write through it is
refused.
```maxon
typealias Count = int(0 to 1000)

type Inner
	export var x as Count

	static function create(x Count) returns Self
		return Self{x: x}
	end 'create'
end 'Inner'

type Config
	export var inner as Inner

	static function create(x Count) returns Self
		return Self{inner: Inner.create(x)}
	end 'create'
end 'Config'

function main() returns ExitCode
	let config = freeze(Config.create(1))
	var w = share(config)
	w.inner.x = 9
	return try config.inner.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3197: <fragment>:23:2: 'w.inner.x' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.a-write-through-a-frozen-read-a-function-returned -->
A frozen record that a function hands back is still frozen: the write through the `var` it is bound to is refused.
```maxon
typealias Count = int(0 to 1000)

type Inner
	export var x as Count

	static function create(x Count) returns Self
		return Self{x: x}
	end 'create'
end 'Inner'

type Config
	export var inner as Inner

	static function create(x Count) returns Self
		return Self{inner: Inner.create(x)}
	end 'create'
end 'Config'

function read(config frozen with Config) returns frozen with Config
	return share(config)
end 'read'

function main() returns ExitCode
	let config = freeze(Config.create(1))
	var w = read(config)
	w.inner.x = 9
	return try config.inner.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3197: <fragment>:27:2: 'w.inner.x' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.a-write-through-a-frozen-read-a-function-passed-on -->
What the function returned is still frozen, and so is anything handed on from it: `seen.inner` is refused as the argument
of a `mutates` parameter.
```maxon
typealias Count = int(0 to 1000)

type Inner
	export var x as Count

	static function create(x Count) returns Self
		return Self{x: x}
	end 'create'
end 'Inner'

type Config
	export var inner as Inner

	static function create(x Count) returns Self
		return Self{inner: Inner.create(x)}
	end 'create'
end 'Config'

function bump(mutates i Inner)
	i.x = 9
end 'bump'

function read(config frozen with Config) returns frozen with Config
	return share(config)
end 'read'

function main() returns ExitCode
	let config = freeze(Config.create(1))
	let seen = read(config)
	bump(seen.inner)
	return try config.inner.x as ExitCode otherwise panic("out of range")
end 'main'
```
```maxoncstderr
error E3197: <fragment>:31:12: 'seen.inner' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: error.a-frozen-part-stored-into-a-var-field-is-refused-at-the-store -->
A `var` field may be written by any function the record reaches, and the function that writes it cannot see where its value
came from. So a part of a frozen record, stored into a `var` field, is refused at the store: `adopt` puts the frozen
`Inner` into `h.inner`, and `poke`, which knows only a `Holder`, would write it under every other owner.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Inner'

type Config
	export var inner as Inner

	static function create(x Integer) returns Self
		return Self{inner: Inner.create(x)}
	end 'create'
end 'Config'

type Holder
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create(0)}
	end 'create'
end 'Holder'

function adopt(mutates h Holder, cfg frozen with Config)
	h.inner = cfg.inner
end 'adopt'

function poke(mutates h Holder)
	h.inner.x = 9
end 'poke'

function main() returns ExitCode
	let cfg = freeze(Config.create(1))
	var h = Holder.create()
	adopt(h, cfg: cfg)
	poke(h)
	print("{cfg.inner.x} {h.inner.x}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3901: <fragment>:29:16: 'cfg.inner' is part of a frozen value, which keeps its contents and shares them with its other owners, so it cannot be moved out of it into field 'inner'; use 'cfg.inner.clone()'
```

<!-- test: a-clone-of-a-frozen-part-stored-into-a-var-field-may-be-written -->
The same store of a clone: `poke` writes the copy, and the frozen record keeps its `x`.
```maxon
typealias Integer = int(i64.min to i64.max)

type Inner
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Inner'

type Config
	export var inner as Inner

	static function create(x Integer) returns Self
		return Self{inner: Inner.create(x)}
	end 'create'
end 'Config'

type Holder
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create(0)}
	end 'create'
end 'Holder'

function adopt(mutates h Holder, cfg frozen with Config)
	h.inner = cfg.inner.clone()
end 'adopt'

function poke(mutates h Holder)
	h.inner.x = 9
end 'poke'

function main() returns ExitCode
	let cfg = freeze(Config.create(1))
	var h = Holder.create()
	adopt(h, cfg: cfg)
	poke(h)
	print("{cfg.inner.x} {h.inner.x}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 9
```

<!-- test: error.a-sendable-pool-over-a-type-parameter-in-an-extension-of-its-type -->
An extension of a generic type declares the alias over that type's parameter, and the bound is the type's: `Bag` declares
none, so `Pool with T` is refused where the extension writes it.
```maxon
type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

type Bag uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Bag'

extension Bag
	typealias TPool = Pool with T
end 'Bag'

typealias TallyBag = Bag with Tally

function main() returns ExitCode
	let bag = TallyBag.create(1)
	print("{bag.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to 1024)
```
```maxoncstderr
error E3215: <fragment>:19:12: 'T' of 'Bag' is not bounded `sendable`, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: declare `where T implements sendable` on 'Bag'
```

<!-- test: error.a-sendable-pool-over-a-type-parameter-is-refused-though-a-parameter-above-it-takes-one -->
A parameter typed by the alias is declared above it, and the alias is judged once, where it is declared.
```maxon
type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

type Maker uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function put(consumes c TPool)
		let kept = c
	end 'put'

	typealias TPool = Pool with T
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to 1024)
```
```maxoncstderr
error E3215: <fragment>:21:12: 'T' of 'Maker' is not bounded `sendable`, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: declare `where T implements sendable` on 'Maker'
```

<!-- test: error.a-sendable-pool-over-a-type-parameter-is-refused-though-a-parameter-above-it-is-read -->
A parameter typed by the alias is read above its declaration, and the alias's refusal is the one report.
```maxon
type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

type Maker uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function take(consumes c TPool) returns T
		return c.item
	end 'take'

	typealias TPool = Pool with T
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to 1024)
```
```maxoncstderr
error E3215: <fragment>:21:12: 'T' of 'Maker' is not bounded `sendable`, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: declare `where T implements sendable` on 'Maker'
```

<!-- test: error.a-sendable-pool-over-a-type-parameter-is-refused-though-a-method-above-it-builds-one -->
The alias is judged where it is declared, whatever the body wrote above it.
```maxon
type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

type Maker uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function through(consumes seed T) returns T
		let pool = TPool.create(seed)
		return pool.item
	end 'through'

	typealias TPool = Pool with T
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to 1024)
```
```maxoncstderr
error E3215: <fragment>:22:12: 'T' of 'Maker' is not bounded `sendable`, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: declare `where T implements sendable` on 'Maker'
```

<!-- test: error.a-sendable-pool-over-a-type-parameter-is-refused-though-an-extension-above-it-builds-one -->
A use the compiler reads before the declaration builds nothing: the alias's own refusal is the one report.
```maxon
type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

extension Maker
	function through(consumes seed T) returns T
		let pool = TPool.create(seed)
		return pool.item
	end 'through'
end 'Maker'

type Maker uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	typealias TPool = Pool with T
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to 1024)
```
```maxoncstderr
error E3215: <fragment>:24:12: 'T' of 'Maker' is not bounded `sendable`, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: declare `where T implements sendable` on 'Maker'
```

<!-- test: error.a-sendable-pool-over-a-type-parameter-is-refused-though-another-file-uses-its-values -->
Another file's use of the alias waits on the declaring file's refusal and reports nothing of its own.
```maxon
// --- file: maker.maxon
type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

type Maker uses T
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	typealias TPool = Pool with T
end 'Maker'

typealias TallyMaker = Maker with Tally

typealias Tally = int(0 to 1024)
// --- file: main.maxon
extension Maker
	function put(consumes c TPool)
		let kept = c
	end 'put'

	function take(consumes c TPool) returns T
		return c.item
	end 'take'
end 'Maker'

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: <fragment>:18:12: 'T' of 'Maker' is not bounded `sendable`, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: declare `where T implements sendable` on 'Maker'
```

<!-- test: error.a-sendable-pool-alias-in-an-interface-over-its-type-parameter-is-judged-at-the-conformer -->
An interface's type parameter takes no bound, so the alias is judged once per conformer, with `Item` replaced by the
conformer's binding. `Tasks` binds `Item` to a plain record, so its `SP` is `Pool with Job`, refused where the interface
writes the alias.
```maxon
typealias Tally = int(0 to 1024)

type Job
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Job'

type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

interface Seq uses Item
	typealias SP = Pool with Item

	function first() returns Item
end 'Seq'

type Tasks implements Seq with Job
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'

	function first() returns Job
		return Job.create(self.n)
	end 'first'
end 'Tasks'

function main() returns ExitCode
	let tasks = Tasks.create(4)
	print("{tasks.first().n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: <fragment>:21:12: for the conformer 'Tasks', 'Job' is not sendable, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: a plain value is shared with the caller; use `frozen with Job`, or a value or a service handle
```

<!-- test: error.a-sendable-pool-over-a-container-instance-declared-in-a-generic-type -->
The same element is judged the same way where a generic type's body declares the alias: `Array with Integer` is a plain
value the caller keeps sharing.
```maxon
typealias Integer = int(i64.min to i64.max)

type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

type Maker uses T
	typealias Cells = Pool with Array with Integer
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Maker'

typealias IntegerMaker = Maker with Integer

function main() returns ExitCode
	let maker = IntegerMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3215: <fragment>:13:12: 'Array with Integer' is not sendable, so it cannot be 'T' of 'Pool', which declares `where T implements sendable`: a plain value is shared with the caller; use `frozen with Array with Integer`, or a value or a service handle
```

<!-- test: a-sendable-pool-alias-declared-in-a-generic-type-over-a-concrete-element -->
A `Pool` alias that a generic type's body declares is judged by its own element, here a scalar, and the type builds it.
```maxon
type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

type Maker uses T
	typealias TallyPool = Pool with Tally
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'

	function through(n Tally) returns Tally
		let pool = TallyPool.create(n)
		return pool.item
	end 'through'
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.through(7)}\n")
	return 0
end 'main'

typealias Tally = int(0 to 1024)
```
```exitcode
0
```
```stdout
7
```

<!-- test: a-sendable-pool-alias-in-an-interface-extension-over-another-alias-of-it -->
An interface extension's `Pool` alias over a concrete element, named through a sibling alias, is built on each conformer.
```maxon
typealias Count = int(0 to 1024)

type Pool uses T where T implements sendable
	export var item as T

	static function create(consumes item T) returns Self
		return Self{item: item}
	end 'create'
end 'Pool'

interface Tagged
	function tag() returns Count
end 'Tagged'

export extension Tagged
	typealias Small = int(0 to 9)
	typealias SmallPool = Pool with Small

	function poolTag() returns Small
		let pool = SmallPool.create(3 as Small)
		return pool.item
	end 'poolTag'
end 'Tagged'

type Box implements Tagged
	export var v as Count

	static function create() returns Self
		return Self{v: 2}
	end 'create'

	function tag() returns Count
		return self.v
	end 'tag'
end 'Box'

function main() returns ExitCode
	let b = Box.create()
	print("{b.poolTag()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```
