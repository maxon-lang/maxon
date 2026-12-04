---
feature: service-registry
status: experimental
keywords: [default, registry, service, interface, handle, current, register, SharedValue, concurrency]
category: concurrency
---

# Service registry — replaceable program-wide defaults, and `SharedValue with T`

## Documentation

A service type that `implements I` is reached through `I.handle`, and a `T.handle` converts to `I.handle` at
every door. A top-level `default Key = <expression>` declares the program-wide default for `Key`: a spawn
of a service implementing the interface `Key`, or a value of the type `Key`. `Key.current()`
looks it up from any thread, and `Key.register(x)` replaces it for every later lookup. A default is built
before `main` only when something reaches its key, and the program's own default wins over the stdlib's.
`SharedValue with T` is the same live slot made at run time: `current()`, `publish(v)`, and the conditional
`publish(v, replacing: old)`.

A registry value and a `SharedValue`'s value are read by every thread at once. Their type may hold `var`
fields, `Array`s and `Map`s, and every read — `Key.current()`, `cell.current()`, or a function returning
either — hands back the published value as immutable data, the same as a module-level `let`'s
record. Every write through it is refused: assigning a field of it or of anything reached through it, also
through a `var` bound to it (E3197); calling a method that writes its receiver on it or on anything reached
through it (E3207); passing it to a parameter the callee writes (E3207, naming the root binding the
read was bound to); storing it, or anything reached through it, into a field not declared `immutable` (E3196),
since the function that later writes the field cannot see where its value came from; and a function that hands
it back declares `returns immutable` (E3209). A store written on the read itself, `cell.current().inner.x = 9`, is not a statement at
all: an assignment's target begins at a binding (E2001), so every write reaches the view through one. The
view is the published record itself, so a read copies nothing; `.clone()` makes a value of one's own to
change.

A type whose graph a share walk cannot mark — one reaching an OS handle, a function value or a promise —
cannot be a registry value or a `SharedValue` (E3171). A value handed to `register` or `publish` must be
solely owned (E3174).

## Tests

<!-- test: an-interface-handle-sends-and-awaits -->
A handle at interface type sends a requirement that has no reply and awaits a returning one, exactly as the
service's own handle would.
```maxon
interface Tally
	function add(mutates self, by Integer)
	function total(mutates self) returns Integer
end 'Tally'

service Counter implements Tally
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
	counter.handle.shutdown()
	counter.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
9
```

<!-- test: a-handle-converts-to-its-interface-at-every-door -->
<!-- skip: language difference: a service has one owner, which the scope that holds it ends, and the conversion writes the end only where a local holds the owner: here a holder keeps it, a field of an owned value, an element or a service's state, or what its handle was handed on to (README, Where it differs from Maxon: Services) -->
A `Fixed.handle` becomes a `Source.handle` at an argument, a return, a field initializer, an array element and
a message argument; each path ends in an awaited reply, and the replies are distinct powers of two. The message
argument comes back in the message's reply, because a message body never waits for another service's reply.
```maxon
interface Source
	function value() returns Integer
end 'Source'

service Fixed implements Source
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

	static function create(concrete Fixed.handle) returns Self
		return Self{source: concrete}
	end 'create'
end 'Holder'

service Relay
	var asked as Integer

	static function create() returns Self
		return Self{asked: 0}
	end 'create'

	export function ask(source Source.handle) returns Source.handle
		self.asked = self.asked + 1
		return source.clone()
	end 'ask'
end 'Relay'

typealias SourceArray = Array with Source.handle

function viaArgument(source Source.handle) returns Integer
	return try await source.value() otherwise 0
end 'viaArgument'

function viaReturn() returns Source.handle
	let fixed = spawn Fixed.create(2)
	return fixed.handle
end 'viaReturn'

function main() returns ExitCode
	let fixed2 = spawn Fixed.create(1)
	let fromArgument = viaArgument(fixed2.handle)
	let returned = viaReturn()
	let fromReturn = try await returned.value() otherwise 0
	let fixed3 = spawn Fixed.create(4)
	let holder = Holder.create(fixed3.handle)
	let fromField = try await holder.source.value() otherwise 0
	let sources = SourceArray.create(0)
	let fixed4 = spawn Fixed.create(8)
	sources.push(fixed4.handle)
	let element = try sources.get(0) otherwise panic("sources.get(0)")
	let fromElement = try await element.value() otherwise 0
	let relay = spawn Relay.create()
	let fixed5 = spawn Fixed.create(16)
	let kept = try await relay.ask(fixed5.handle) otherwise panic("the relay answers")
	let fromMessage = try await kept.value() otherwise 0
	return (fromArgument + fromReturn + fromField + fromElement + fromMessage) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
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

service Counter implements Bumper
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
	counter.handle.shutdown()
	counter.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: a-service-default-is-started-before-main-and-looked-up -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
```maxon
interface Greeter
	function greet(mutates self) returns Integer
end 'Greeter'

service Polite implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 7
	end 'greet'
end 'Polite'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Greeter = spawn Polite.create()

function main() returns ExitCode
	let answer = try await Greeter.current().greet() otherwise 0
	return answer as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: a-value-default-is-built-before-main-and-looked-up -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(7)

function main() returns ExitCode
	return Config.current().n as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: a-handler-reaches-the-registered-service-without-a-handle -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
Each worker's handler sends to the registered `Ledger` before it replies, so the `total` `main` sends after
both replies is queued behind both adds.
```maxon
interface Ledger
	function add(mutates self, by Integer)
	function total(mutates self) returns Integer
end 'Ledger'

service Tally implements Ledger
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function add(by Integer)
		self.n = self.n + by
	end 'add'

	export function total() returns Integer
		return self.n
	end 'total'
end 'Tally'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Ledger = spawn Tally.create()

service Worker
	let k as Integer

	static function create(k Integer) returns Self
		return Self{k: k}
	end 'create'

	export function run() returns Integer
		try Ledger.current().add(self.k) otherwise panic("send add")
		return self.k
	end 'run'
end 'Worker'

function main() returns ExitCode
	let a = spawn Worker.create(3)
	let b = spawn Worker.create(4)
	let fromA = try await a.run() otherwise 0
	let fromB = try await b.run() otherwise 0
	if fromA + fromB != 7 'workers'
		return 1
	end 'workers'
	let total = try await Ledger.current().total() otherwise 0
	return total as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: a-handler-may-register -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
```maxon
interface Greeter
	function greet(mutates self) returns Integer
end 'Greeter'

service Polite implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 7
	end 'greet'
end 'Polite'

service Rude implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 9
	end 'greet'
end 'Rude'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Greeter = spawn Polite.create()

service Installer
	var installs as Integer

	static function create() returns Self
		return Self{installs: 0}
	end 'create'

	export function install() returns Integer
		let rude = spawn Rude.create()
		Greeter.register(rude.handle)
		self.installs = self.installs + 1
		return self.installs
	end 'install'
end 'Installer'

function main() returns ExitCode
	let installer = spawn Installer.create()
	let installs = try await installer.install() otherwise 0
	let answer = try await Greeter.current().greet() otherwise 0
	return (answer * 10 + installs) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
91
```

<!-- test: register-replaces-the-service-for-later-lookups -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
```maxon
interface Greeter
	function greet(mutates self) returns Integer
end 'Greeter'

service Polite implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 7
	end 'greet'
end 'Polite'

service Rude implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 9
	end 'greet'
end 'Rude'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Greeter = spawn Polite.create()

function main() returns ExitCode
	let first = try await Greeter.current().greet() otherwise 0
	let rude = spawn Rude.create()
	Greeter.register(rude.handle)
	let second = try await Greeter.current().greet() otherwise 0
	return (first * 10 + second) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
79
```

<!-- test: a-lookup-taken-before-register-keeps-the-old-service -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
A lookup is a snapshot: the handle taken before the register still reaches the old service, which keeps
running until its last holder drops it.
```maxon
interface Greeter
	function greet(mutates self) returns Integer
end 'Greeter'

service Polite implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 7
	end 'greet'
end 'Polite'

service Rude implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 9
	end 'greet'
end 'Rude'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Greeter = spawn Polite.create()

function main() returns ExitCode
	let old = Greeter.current()
	let rude = spawn Rude.create()
	Greeter.register(rude.handle)
	let fromOld = try await old.greet() otherwise 0
	let fromNew = try await Greeter.current().greet() otherwise 0
	return (fromOld * 10 + fromNew) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
79
```

<!-- test: a-registered-handle-is-a-box-only-the-registry-owns -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- procs: 1 -->
<!-- preempt: off -->
The registry slot holds a handle box of its own, with its own share of the mailbox, so the registering
frame's drop of its reference and any thread's replace or release of the slot step different counts.
<!-- MmTrace -->
```maxon
interface Greeter
	function greet(mutates self) returns Integer
end 'Greeter'

service Polite implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 7
	end 'greet'
end 'Polite'

service Rude implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 9
	end 'greet'
end 'Rude'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Greeter = spawn Polite.create()

function main() returns ExitCode
	let rude = spawn Rude.create()
	Greeter.register(rude)
	let answer = try await Greeter.current().greet() otherwise 0
	return answer as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
9
```
```mm-trace
mm_alloc ServiceStartRecord #1 size=8
mm_alloc Polite.handle #2 size=8
mm_alloc tag=0 #3 size=16
mm_decref Polite.handle #2 rc=0
mm_free Polite.handle #2
mm_alloc ServiceStartRecord #4 size=8
mm_alloc Rude.handle #5 size=8
mm_alloc tag=0 #6 size=16
mm_alloc tag=0 #7 size=16
mm_decref tag=0 #3 rc=0
mm_free tag=0 #3
mm_decref tag=0 #6 rc=0
mm_free tag=0 #6
mm_alloc tag=0 #8 size=16
mm_alloc Rude #9 size=8
mm_decref ServiceStartRecord #4 rc=0
mm_free ServiceStartRecord #4
mm_decref tag=0 #8 rc=0
mm_free tag=0 #8
mm_decref Rude.handle #5 rc=0
mm_free Rude.handle #5
mm_alloc Polite #10 size=8
mm_decref ServiceStartRecord #1 rc=0
mm_free ServiceStartRecord #1
mm_decref Polite #10 rc=0
mm_free Polite #10
mm_decref tag=0 #7 rc=0
mm_free tag=0 #7
mm_decref Rude #9 rc=0
mm_free Rude #9
```

<!-- test: a-conditional-register-fails-when-the-value-moved -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
`register(new, replacing: old)` publishes only while `old` is still current: after `a` was replaced by the
value 3 it answers `false` and 3 stays; replacing the current value answers `true`.
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function main() returns ExitCode
	let a = Config.current()
	Config.register(Config.create(3))
	let stale = Config.register(Config.create(2), replacing: a)
	let afterStale = Config.current().n
	let c = Config.current()
	let fresh = Config.register(Config.create(5), replacing: c)
	if stale or not fresh 'outcomes'
		return 1
	end 'outcomes'
	return (afterStale * 10 + Config.current().n) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
35
```

<!-- test: a-registered-value-is-seen-live-by-every-thread -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

service Reader
	var reads as Integer

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function read() returns Integer
		self.reads = self.reads + 1
		return Config.current().n
	end 'read'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	let before = try await reader.read() otherwise 0
	Config.register(Config.create(6))
	let after = try await reader.read() otherwise 0
	return (before * 10 + after) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
16
```

<!-- test: an-unreached-default-is-never-started -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
Nothing reaches `Greeter` or `Config`, so neither factory runs: no service is spawned and nothing prints.
```maxon
interface Greeter
	function greet(mutates self) returns Integer
end 'Greeter'

service Loud implements Greeter
	var calls as Integer

	static function create() returns Self
		print("started\n")
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 9
	end 'greet'
end 'Loud'

type Config
	export let n as Integer

	static function create(n Integer) returns Self
		print("built\n")
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Greeter = spawn Loud.create()

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function main() returns ExitCode
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
```

<!-- test: a-program-default-wins-over-a-stdlib-default -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
```maxon
// --- stdlib-overlay: core/Interfaces.maxon
public typealias TonePitch = int(i64.min to i64.max)

public interface Tone
	function pitch(mutates self) returns TonePitch
end 'Tone'

public service Soft implements Tone
	var calls as TonePitch

	public static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function pitch() returns TonePitch
		self.calls = self.calls + 1
		return 3
	end 'pitch'
end 'Soft'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Tone = spawn Soft.create()
// --- file: main.maxon
service Loud implements Tone
	var calls as TonePitch

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function pitch() returns TonePitch
		self.calls = self.calls + 1
		return 9
	end 'pitch'
end 'Loud'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Tone = spawn Loud.create()

function main() returns ExitCode
	let pitch = try await Tone.current().pitch() otherwise 0
	return pitch as ExitCode
end 'main'
```
```exitcode
9
```

<!-- test: the-registered-service-drains-at-exit -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
`main` sends and returns at once; the exit drain runs the registered service's queue out, in FIFO order.
```maxon
interface Journal
	function write(mutates self, line Integer)
end 'Journal'

service Console implements Journal
	var written as Integer

	static function create() returns Self
		return Self{written: 0}
	end 'create'

	export function write(line Integer)
		self.written = self.written + 1
		print("line {line} ({self.written})\n")
	end 'write'
end 'Console'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Journal = spawn Console.create()

function main() returns ExitCode
	try Journal.current().write(1) otherwise panic("send write 1")
	try Journal.current().write(2) otherwise panic("send write 2")
	try Journal.current().write(3) otherwise panic("send write 3")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
line 1 (1)
line 2 (2)
line 3 (3)
```

<!-- test: a-value-default-may-hold-a-spawned-handle -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
```maxon
interface Greeter
	function greet(mutates self) returns Integer
end 'Greeter'

service Polite implements Greeter
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 7
	end 'greet'
end 'Polite'

type Route
	export let greeter as Greeter.handle

	static function create(greeter Greeter.handle) returns Self
		return Self{greeter: greeter}
	end 'create'
end 'Route'

let polite = spawn Polite.create()

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Route = Route.create(polite.handle)

function main() returns ExitCode
	let answer = try await Route.current().greeter.greet() otherwise 0
	return answer as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
7
```

<!-- test: a-value-default-of-a-record-with-a-narrow-int-field -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
A field of a narrow integer alias is a scalar like any other: the share walk that marks the value before it
is published has nothing to follow there.
```maxon
typealias Count = int(0 to 1000)

type Config
	export let n as Count

	static function create(n Count) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(3)

function main() returns ExitCode
	return Config.current().n as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: a-value-default-of-a-record-with-a-narrow-int-field-in-a-nested-record -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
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

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(4)

function main() returns ExitCode
	return Config.current().inner.count as ExitCode
end 'main'
```
```exitcode
4
```

<!-- test: a-shared-value-is-read-and-published-across-threads -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

service Reader
	let cell as ConfigCell

	static function create(cell ConfigCell) returns Self
		return Self{cell: cell}
	end 'create'

	export function read() returns Integer
		return self.cell.current().n
	end 'read'
end 'Reader'

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	let reader = spawn Reader.create(cell.clone())
	let before = try await reader.read() otherwise 0
	cell.publish(Config.create(6))
	let after = try await reader.read() otherwise 0
	return (before * 10 + after) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
16
```

<!-- test: a-shared-value-read-across-a-publish-stays-valid -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
A value read before two publishes stays readable, and the replaced values are freed by the time the leak
gate reads its counters (a leak would exit 101).
```maxon
type Snapshot
	export let n as Integer
	export let label as String

	static function create(n Integer, label String) returns Self
		return Self{n: n, label: label}
	end 'create'
end 'Snapshot'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias SnapshotCell = SharedValue with Snapshot

function main() returns ExitCode
	let cell = SnapshotCell.create(Snapshot.create(3, label: "the first snapshot, long enough to be a heap string"))
	let held = cell.current()
	cell.publish(Snapshot.create(4, label: "the second snapshot, long enough to be a heap string"))
	cell.publish(Snapshot.create(5, label: "the third snapshot, long enough to be a heap string"))
	if cell.current().n != 5 'latest'
		return 1
	end 'latest'
	print("{held.label}\n")
	return held.n as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
3
```
```stdout
the first snapshot, long enough to be a heap string
```

<!-- test: a-replaced-value-is-freed-while-the-cell-lives -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
A cell published a thousand times holds the live allocations of its current value and a bounded few
more: a replaced value is freed once no reader can still be between loading it and retaining it, not kept
until the cell ends.
```maxon
type Snapshot
	export let n as Integer
	export let label as String

	static function create(n Integer, label String) returns Self
		return Self{n: n, label: label}
	end 'create'
end 'Snapshot'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias SnapshotCell = SharedValue with Snapshot

let publishes = 1000

let allowedGrowth = 16

function main() returns ExitCode
	let cell = SnapshotCell.create(Snapshot.create(0, label: "snapshot 0, long enough to be a heap string"))
	let before = HeapStats.allocationsLive() as Integer
	var n = 1 as Integer
	while n <= publishes 'eachPublish'
		cell.publish(Snapshot.create(n, label: "snapshot {n}, long enough to be a heap string"))
		n = n + 1
	end 'eachPublish'
	let growth = (HeapStats.allocationsLive() as Integer) - before
	if growth > allowedGrowth 'unbounded'
		print("the cell holds {growth} more live allocations after {publishes} publishes\n")
		return 1
	end 'unbounded'
	print("{cell.current().n}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```stdout
1000
```

<!-- test: a-conditional-publish-fails-when-the-value-moved -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	let a = cell.current()
	cell.publish(Config.create(3))
	let stale = cell.publish(Config.create(2), replacing: a)
	let afterStale = cell.current().n
	let c = cell.current()
	let fresh = cell.publish(Config.create(5), replacing: c)
	if stale or not fresh 'outcomes'
		return 1
	end 'outcomes'
	return (afterStale * 10 + cell.current().n) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
35
```

<!-- test: a-handler-looks-up-the-registry-during-the-exit-drain -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
`main` returns with three messages still queued; the exit drain runs them, and each handler reads the value
key, which must still be live then.
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(5)

service Printer
	var said as Integer

	static function create() returns Self
		return Self{said: 0}
	end 'create'

	export function say(n Integer)
		self.said = self.said + 1
		print("{n + Config.current().n}\n")
	end 'say'
end 'Printer'

function main() returns ExitCode
	let printer = spawn Printer.create()
	try printer.say(1) otherwise panic("send say 1")
	try printer.say(2) otherwise panic("send say 2")
	try printer.say(3) otherwise panic("send say 3")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
6
7
8
```

<!-- test: a-handler-sends-through-the-registry-during-the-exit-drain -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
The service-key sibling: during the exit drain the worker's handler looks up `Sink` and sends to it, so the
registered service must still be reachable and must drain too. One worker sends into one collector, so the
lines keep their order.
```maxon
interface Sink
	function put(mutates self, n Integer)
end 'Sink'

service Collector implements Sink
	var received as Integer

	static function create() returns Self
		return Self{received: 0}
	end 'create'

	export function put(n Integer)
		self.received = self.received + 1
		print("put {n} ({self.received})\n")
	end 'put'
end 'Collector'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Sink = spawn Collector.create()

service Worker
	var worked as Integer

	static function create() returns Self
		return Self{worked: 0}
	end 'create'

	export function work(n Integer)
		self.worked = self.worked + 1
		try Sink.current().put(n) otherwise panic("send put")
	end 'work'
end 'Worker'

function main() returns ExitCode
	let worker = spawn Worker.create()
	try worker.work(1) otherwise panic("send work 1")
	try worker.work(2) otherwise panic("send work 2")
	try worker.work(3) otherwise panic("send work 3")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
put 1 (1)
put 2 (2)
put 3 (3)
```

<!-- test: a-handle-converts-at-a-callees-argument -->
`probe(spawn Counter.create())` converts the `Counter.handle` to the `Tally.handle` that `probe` declares,
and `probeNumber` takes a plain number.
```maxon
interface Tally
	function total(mutates self) returns Integer
end 'Tally'

service Counter implements Tally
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
	counter.handle.shutdown()
	counter.wait()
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

service Counter implements Tally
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

service Ledger implements Tally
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
	ledger.handle.shutdown()
	ledger.wait()
	counter.handle.shutdown()
	counter.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
117
```

<!-- test: error.an-await-cycle-through-a-second-implementer -->
<!-- skip: language difference: a method that meets a requirement may wait on another party unless its interface requires service, where maxon refuses every requirement that waits (E3210), so what is left is the E3221 of the message that waits while it holds its service (README, Where it differs from Maxon: Services) -->
<!-- positions: moved -->
`Innocent`, the first implementer of `Echo`, awaits nothing. `Relay`, the second, awaits `Bouncer`, and
`Bouncer` awaits through an `Echo.handle`, which may hold a `Relay`, so the two could wait on each other. A
message never waits, so `Relay.echo` and `Bouncer.back` are each refused, and the await through the interface
handle is refused whichever implementer the handle holds, not only the first. A requirement never waits, so
`Relay.echo` is also refused at `Echo.echo`.
```maxon
interface Echo
	function echo(mutates self) returns Integer
end 'Echo'

service Innocent implements Echo
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function echo() returns Integer
		self.calls = self.calls + 1
		return 1
	end 'echo'
end 'Innocent'

service Relay implements Echo
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function echo() returns Integer
		self.calls = self.calls + 1
		let innocent = spawn Innocent.create()
		return try await spawnBouncer().back(innocent.handle) otherwise 0
	end 'echo'
end 'Relay'

service Bouncer
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function back(e Echo.handle) returns Integer
		self.calls = self.calls + 1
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
	return answer as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3210: <fragment>:26:18: 'Relay.echo' may wait (it awaits a reply from 'Bouncer' at line 28), but a requirement never waits or yields
error E3221: <fragment>:26:18: the message 'echo' may wait (it awaits a reply from 'Bouncer' at line 28) while holding its own service; send the request with this service's handle and handle the reply in another message
error E3221: <fragment>:39:18: the message 'back' may wait (it awaits a reply from 'Echo' at line 41) while holding its own service; send the request with this service's handle and handle the reply in another message
```

<!-- test: a-shared-value-of-a-string -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
A `String` is immutable, so it can be a `SharedValue`'s value: a literal at creation, an interpolated string
at publish.
```maxon
// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias Label = SharedValue with String

function main() returns ExitCode
	let label = Label.create("abc")
	let before = label.current()
	let n = 7
	label.publish("x{n}")
	let after = label.current()
	print("{before} {after}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
abc x7
```

<!-- test: error.current-reached-through-a-function-from-a-global-initializer -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
A global initializer that calls anything is refused (E3220), including a call that reaches `Config.current()`: `limit`'s
initializer calls `Limits.read`, which reads the registry.
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(7)

type Limits
	export let n as Integer

	static function read() returns Limits
		return Self{n: Config.current().n}
	end 'read'
end 'Limits'

let limit = Limits.read()

function main() returns ExitCode
	return limit.n as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3220: <fragment>:20:13: the initializer of 'limit' calls 'Limits.read': a module-level or static `let` initializer calls nothing, so write a literal, or build the value where it is used
```

<!-- test: error.a-key-type-declaring-its-own-current -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
A `default` key's `current` and `register` belong to the registry, so the key type may not declare its own
static `current`.
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'

	static function current() returns Config
		return Config.create(0)
	end 'current'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(7)

function main() returns ExitCode
	return Config.current().n as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3175: <fragment>:9:18: `Config` is a `default` key, so `Config.current` and `Config.register` are the registry's — its own static `current` would be hidden; rename it
note: <fragment>:14:9: the `default` for `Config`
```

<!-- test: a-message-with-a-float-parameter -->
A message with no reply takes a `float` argument. A reply cell carries one integer word (E3140), so the
awaited answer is the average in hundredths.
```maxon
service Averager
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
		return trunc(average * 100.0)
	end 'averageHundredths'
end 'Averager'

function main() returns ExitCode
	let h = spawn Averager.create()
	try h.take(20.25) otherwise panic("send take 20.25")
	try h.take(21.5) otherwise panic("send take 21.5")
	try h.take(22.75) otherwise panic("send take 22.75")
	let hundredths = try await h.averageHundredths() otherwise 0
	print("{hundredths}\n")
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
2150
```

<!-- test: error.implementers-of-one-interface-that-disagree-on-a-reply -->
<!-- skip: language difference: a service is held to an interface's requirements where its handle becomes the interface's handle, every requirement a message that takes, gives and fails with what the requirement declares, never by a search of the program for the services a send through the interface handle may reach (README, Where it differs from Maxon) -->
<!-- positions: moved -->
A send through `Worker.handle` builds one request and awaits one reply for whichever implementer the handle
holds. `Left` and `Right` both satisfy the abstract `throws Error`, but each throws its own enum, so their
replies differ and no one send can serve both.
```maxon
enum LeftError implements Error
	refused
end 'LeftError'

enum RightError implements Error
	busy
end 'RightError'

interface Worker
	function work(mutates self) returns Integer throws Error
end 'Worker'

service Left implements Worker
	var runs as Integer

	static function create() returns Self
		return Self{runs: 0}
	end 'create'

	export function work() returns Integer throws LeftError
		self.runs = self.runs + 1
		if self.runs > 5 'tooMany'
			throw LeftError.refused
		end 'tooMany'
		return 1
	end 'work'
end 'Left'

service Right implements Worker
	var runs as Integer

	static function create() returns Self
		return Self{runs: 0}
	end 'create'

	export function work() returns Integer throws RightError
		self.runs = self.runs + 1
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
	return (ask(left.handle) + ask(right.handle)) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3177: <fragment>:51:21: `Worker.work` cannot be sent through `Worker.handle`: `Right` and `Left` declare it with different parameter, return or `throws` types, so one request and one reply cannot serve both — send it through each service's own handle
```

<!-- test: a-handle-converts-at-a-function-value-call -->
A call through a function value is a door too: the `Fixed.handle` argument converts to the `Source.handle`
the function type declares.
```maxon
interface Source
	function value() returns Integer
	function bump(mutates self, by Integer)
end 'Source'

service Fixed implements Source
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
	second.handle.shutdown()
	second.wait()
	first.handle.shutdown()
	first.wait()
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

service Fixed implements Source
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
	fixed.handle.shutdown()
	fixed.wait()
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

service Counter implements Tally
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
	counter.handle.shutdown()
	counter.wait()
	return result
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
9
```

<!-- test: error.a-spawned-service-missing-an-interface-message-is-a-diagnostic -->
<!-- positions: moved -->
A spawned service that declares an interface it does not fully implement is refused like any other partial conformer, naming the missing requirement.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger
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
error E3016: <fragment>:20:6: Partial interface implementation: type 'B' is missing 1 method(s):
  - ping() returns Count
```

<!-- test: error.a-non-conforming-service-spawned-first-is-still-reported-as-partial -->
<!-- positions: moved -->
The same program with the non-conforming service spawned first: the order of the spawns does not decide which diagnostic is reported.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger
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
error E3016: <fragment>:20:6: Partial interface implementation: type 'B' is missing 1 method(s):
  - ping() returns Count
```

<!-- test: error.a-non-conforming-service-as-the-handle-is-reported-as-partial -->
<!-- positions: moved -->
The non-conforming service is declared first and is the one converted to the interface handle.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service B implements Pinger
	let n as Count

	static function create() returns Self
		return Self{n: 9}
	end 'create'

	export function value() returns Count
		return self.n
	end 'value'
end 'B'

service A implements Pinger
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
error E3016: <fragment>:8:6: Partial interface implementation: type 'B' is missing 1 method(s):
  - ping() returns Count
```

<!-- test: error.an-interface-message-no-service-implements-is-refused -->
<!-- skip: language difference: a service is held to an interface's requirements where its handle becomes the interface's handle, every requirement a message that takes, gives and fails with what the requirement declares, never by a search of the program for the services a send through the interface handle may reach (README, Where it differs from Maxon) -->
<!-- positions: moved -->
When no service implementing the interface declares the requirement, the handle has no such message to send.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service B implements Pinger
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
error E3016: <fragment>:8:6: Partial interface implementation: type 'B' is missing 1 method(s):
  - ping() returns Count
error E3136: <fragment>:22:22: `interface Pinger` requires `ping`, but no service implementing it declares `ping` as an `export` instance method, so `Pinger.handle` has no such message to send. Implement it on the service
```

<!-- test: error.a-withheld-interface-message-is-refused -->
<!-- skip: language difference: a service is held to an interface's requirements where its handle becomes the interface's handle, every requirement a message that takes, gives and fails with what the requirement declares, never by a search of the program for the services a send through the interface handle may reach (README, Where it differs from Maxon) -->
<!-- positions: moved -->
A service that declares the requirement as a private method withholds it: it is not a message, so the handle cannot send it.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger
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
error E3136: <fragment>:35:22: `interface Pinger` requires `ping`, and `type A` implements it, but not as an `export` instance method — so it is not a message of `A`, and `Pinger.handle` cannot send it to every service behind it. Declare `ping` on `A` as an `export` instance method
```
<!-- test: a-withheld-interface-message-with-no-send-compiles -->
<!-- skip: language difference: a service is held to an interface's requirements where its handle becomes the interface's handle, every requirement a message that takes, gives and fails with what the requirement declares, never by a search of the program for the services a send through the interface handle may reach (README, Where it differs from Maxon) -->
The same conformers compile when nothing sends the withheld requirement through the handle.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger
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
```exitcode
0
```
```stdout
1 9
```
<!-- test: an-interface-handle-held-in-an-array-shuts-down-cleanly -->
An interface handle held in an array element, beside a second service, shuts down cleanly when every conformer exports the requirement.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger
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
	b.handle.shutdown()
	b.wait()
	a.handle.shutdown()
	a.wait()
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

service A implements Pinger
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	export function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger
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
	b.handle.shutdown()
	b.wait()
	a.handle.shutdown()
	a.wait()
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
<!-- skip: language difference: a service is held to an interface's requirements where its handle becomes the interface's handle, every requirement a message that takes, gives and fails with what the requirement declares, never by a search of the program for the services a send through the interface handle may reach (README, Where it differs from Maxon) -->
<!-- positions: moved -->
The order of the spawns does not decide whether the withheld requirement is refused.
```maxon
typealias Count = int(0 to 1000)

interface Pinger
	function ping() returns Count
end 'Pinger'

service A implements Pinger
	let n as Count

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	function ping() returns Count
		return self.n
	end 'ping'
end 'A'

service B implements Pinger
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
error E3136: <fragment>:35:22: `interface Pinger` requires `ping`, and `type A` implements it, but not as an `export` instance method — so it is not a message of `A`, and `Pinger.handle` cannot send it to every service behind it. Declare `ping` on `A` as an `export` instance method
```
<!-- test: error.a-withheld-message-behind-a-default-is-refused-in-either-order -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
A service reached only through a `default` still withholds a private requirement from the interface handle.
```maxon
typealias TonePitch = int(0 to 100)

interface Tone
	function pitch(mutates self) returns TonePitch
end 'Tone'

service Loud implements Tone
	var calls as TonePitch

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function pitch() returns TonePitch
		self.calls = self.calls + 1
		return 9
	end 'pitch'
end 'Loud'

service Soft implements Tone
	var calls as TonePitch

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	function pitch() returns TonePitch
		self.calls = self.calls + 1
		return 3
	end 'pitch'
end 'Soft'

function main() returns ExitCode
	let loud = spawn Loud.create()
	let h = (loud.handle) as Tone.handle
	let pitch = try await h.pitch() otherwise 0
	return pitch
end 'main'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Tone = spawn Soft.create()
```
```maxoncstderr
error E3136: <fragment>:36:26: `interface Tone` requires `pitch`, and `type Soft` implements it, but not as an `export` instance method — so it is not a message of `Soft`, and `Tone.handle` cannot send it to every service behind it. Declare `pitch` on `Soft` as an `export` instance method
```

<!-- test: error.a-withheld-message-behind-a-default-declared-first-is-refused -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
The same program with the `default` declared before `main`.
```maxon
typealias TonePitch = int(0 to 100)

interface Tone
	function pitch(mutates self) returns TonePitch
end 'Tone'

service Loud implements Tone
	var calls as TonePitch

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function pitch() returns TonePitch
		self.calls = self.calls + 1
		return 9
	end 'pitch'
end 'Loud'

service Soft implements Tone
	var calls as TonePitch

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	function pitch() returns TonePitch
		self.calls = self.calls + 1
		return 3
	end 'pitch'
end 'Soft'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Tone = spawn Soft.create()

function main() returns ExitCode
	let loud = spawn Loud.create()
	let h = (loud.handle) as Tone.handle
	let pitch = try await h.pitch() otherwise 0
	return pitch
end 'main'
```
```maxoncstderr
error E3136: <fragment>:38:26: `interface Tone` requires `pitch`, and `type Soft` implements it, but not as an `export` instance method — so it is not a message of `Soft`, and `Tone.handle` cannot send it to every service behind it. Declare `pitch` on `Soft` as an `export` instance method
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

service A implements Sub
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

service B implements Pinger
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
	a.handle.shutdown()
	a.wait()
	b.handle.shutdown()
	b.wait()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 9
```

<!-- test: error.two-defaults-for-one-key -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
// --- file: a.maxon
typealias Integer = int(i64.min to i64.max)

type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)
// --- file: b.maxon
// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(2)

function main() returns ExitCode
	return Config.current().n as ExitCode
end 'main'
```
```maxoncstderr
error E3169: <fragment>:15:9: two `default` declarations for `Config` in one program — delete one of them
note: <fragment>:13:9: the other `default` for `Config`
```

<!-- test: error.two-defaults-for-one-key-are-blamed-in-path-order -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
The blamed `default` is the one in the file whose path sorts later byte for byte, not the one declared later.
```maxon
// --- file: b.maxon
typealias Integer = int(i64.min to i64.max)

type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)
// --- file: a.maxon
// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(2)

function main() returns ExitCode
	return Config.current().n as ExitCode
end 'main'
```
```maxoncstderr
error E3169: <fragment>:13:9: two `default` declarations for `Config` in one program — delete one of them
note: <fragment>:15:9: the other `default` for `Config`
```

<!-- test: error.a-default-whose-service-does-not-implement-its-key -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
`Stranger` has a `greet` of the right shape, but it does not declare `implements Greeter`.
```maxon
interface Greeter
	function greet(mutates self) returns Integer
end 'Greeter'

service Stranger
	var calls as Integer

	static function create() returns Self
		return Self{calls: 0}
	end 'create'

	export function greet() returns Integer
		self.calls = self.calls + 1
		return 7
	end 'greet'
end 'Stranger'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Greeter = spawn Stranger.create()

function main() returns ExitCode
	let answer = try await Greeter.current().greet() otherwise 0
	return answer as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3170: <fragment>:19:9: the `default` for `Greeter` spawns `Stranger`, which does not implement `Greeter` — declare `type Stranger implements Greeter`, or spawn a type that does
```

<!-- test: a-value-default-of-a-writable-type-is-read-by-a-service -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
A `var` field does not keep a type out of the registry: every reader gets a read-only view of the value.
```maxon
type Config
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(3)

service Reader
	var reads as Integer

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function read() returns Integer
		self.reads = self.reads + 1
		return Config.current().n
	end 'read'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	let seen = try await reader.read() otherwise 0
	print("service={seen} main={Config.current().n}\n")
	return seen as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
3
```
```stdout
service=3 main=3
```

<!-- test: error.defaults-that-reach-each-other -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
type Left
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Left'

type Right
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Right'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Left = Left.create(Right.current().n + 1)

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Right = Right.create(Left.current().n + 1)

function main() returns ExitCode
	return (Left.current().n + Right.current().n) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3172: <fragment>:18:9: the `default`s for `Left` and `Right` reach each other — build one of them without looking up the other
```

<!-- test: error.current-from-a-global-initializer -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(7)

let limit = Config.current().n

function main() returns ExitCode
	return limit as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3173: <fragment>:12:13: `Config.current()` is reached from the initializer of `limit`, which runs before any `default` is built — call it from `main`, or from a function `main` calls
```

<!-- test: error.register-from-a-global-initializer -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(7)

let first = Config.create(1)

let swapped = Config.register(Config.create(9), replacing: first)

function main() returns ExitCode
	return 0 if swapped else 1
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3220: <fragment>:12:13: the initializer of 'first' calls 'Config.create': a module-level or static `let` initializer calls nothing, so write a literal, or build the value where it is used
error E3173: <fragment>:13:15: `Config.register()` is reached from the initializer of `swapped`, which runs before any `default` is built — call it from `main`, or from a function `main` calls
```

<!-- test: error.a-registered-value-that-is-not-solely-owned -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
`alias` still names the record, so publishing it would hand every thread a value this one can still reach.
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function main() returns ExitCode
	let fresh = Config.create(4)
	let alias = fresh
	Config.register(fresh)
	return (alias.n + Config.current().n) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3174: <fragment>:15:18: the value published to `Config` is not solely owned here — publish a `.clone()`
```

<!-- test: a-shared-value-of-a-writable-type-is-read-across-threads -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
`next` is written while `main` still owns it, then published; the spawned reader sees each published value.
```maxon
type Config
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

service Reader
	let cell as ConfigCell

	static function create(cell ConfigCell) returns Self
		return Self{cell: cell}
	end 'create'

	export function read() returns Integer
		return self.cell.current().n
	end 'read'
end 'Reader'

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(2))
	let reader = spawn Reader.create(cell.clone())
	let before = try await reader.read() otherwise 0
	let next = Config.create(2)
	next.n = next.n + 5
	cell.publish(next)
	let after = try await reader.read() otherwise 0
	print("before={before} after={after}\n")
	return (before * 10 + after) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
27
```
```stdout
before=2 after=7
```

<!-- test: a-value-default-whose-let-field-holds-a-writable-type-is-read-by-a-service -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
`tally` holds a `Tally` whose `count` is a `var`; a service reads through the whole path.
```maxon
type Tally
	export var count as Integer

	static function create(count Integer) returns Self
		return Self{count: count}
	end 'create'
end 'Tally'

type Config
	export let tally as Tally

	static function create(count Integer) returns Self
		return Self{tally: Tally.create(count)}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(3)

service Reader
	var reads as Integer

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function count() returns Integer
		self.reads = self.reads + 1
		return Config.current().tally.count
	end 'count'
end 'Reader'

function main() returns ExitCode
	let reader = spawn Reader.create()
	let seen = try await reader.count() otherwise 0
	print("service={seen} main={Config.current().tally.count}\n")
	return seen as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
3
```
```stdout
service=3 main=3
```

<!-- test: a-shared-value-of-a-type-holding-an-array-is-read-across-threads -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
An `Array` field is published like any other; the spawned reader walks it with a `for`.
```maxon
typealias Scores = Array with Integer

type Board
	export let scores as Scores

	static function create(top Integer) returns Self
		let scores = Scores.create(0)
		scores.push(top)
		scores.push(top * 2)
		return Self{scores: scores}
	end 'create'
end 'Board'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias BoardCell = SharedValue with Board

service Summer
	let cell as BoardCell

	static function create(cell BoardCell) returns Self
		return Self{cell: cell}
	end 'create'

	export function total() returns Integer
		var sum = 0 as Integer
		for score in self.cell.current().scores 'eachScore'
			sum = sum + score
		end 'eachScore'
		return sum
	end 'total'
end 'Summer'

function main() returns ExitCode
	let cell = BoardCell.create(Board.create(1))
	let summer = spawn Summer.create(cell.clone())
	let before = try await summer.total() otherwise 0
	cell.publish(Board.create(4))
	let after = try await summer.total() otherwise 0
	print("before={before} after={after} count={cell.current().scores.count()}\n")
	return (before * 10 + after) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
42
```
```stdout
before=3 after=12 count=2
```

<!-- test: a-shared-value-of-a-type-holding-a-map-is-read-across-threads -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
The same for a `Map`: the spawned reader looks a key up in the published value.
```maxon
typealias Ranks = Map with (String, Integer)

type Ladder
	export let ranks as Ranks

	static function create(first Integer) returns Self
		let ranks = Ranks.create()
		ranks.upsert("first", value: first)
		return Self{ranks: ranks}
	end 'create'
end 'Ladder'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias LadderCell = SharedValue with Ladder

service Lookup
	let cell as LadderCell

	static function create(cell LadderCell) returns Self
		return Self{cell: cell}
	end 'create'

	export function first() returns Integer
		return try self.cell.current().ranks.get("first") otherwise 0
	end 'first'
end 'Lookup'

function main() returns ExitCode
	let cell = LadderCell.create(Ladder.create(1))
	let lookup = spawn Lookup.create(cell.clone())
	let before = try await lookup.first() otherwise 0
	cell.publish(Ladder.create(6))
	let after = try await lookup.first() otherwise 0
	print("before={before} after={after}\n")
	return (before * 10 + after) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
16
```
```stdout
before=1 after=6
```

<!-- test: error.a-value-default-whose-graph-reaches-a-function-value -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
A function value is a closure record that owns what it captures, and no share walk can mark it.
```maxon
typealias Step = function(Integer) returns Integer

type Config
	export let step as Step

	static function create() returns Self
		return Self{step: function(n Integer) gives n + 1}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create()

function main() returns ExitCode
	return Config.current().step(2) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3171: <fragment>:12:9: `Config` cannot be a registry value or a `SharedValue`: it is a `Config` whose graph reaches a function value, a closure record that owns what it captures and does not cross to another thread — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches
```

<!-- test: error.a-shared-value-whose-graph-reaches-a-function-value -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
```maxon
typealias Step = function(Integer) returns Integer

type Config
	export let step as Step

	static function create() returns Self
		return Self{step: function(n Integer) gives n + 1}
	end 'create'
end 'Config'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

function main() returns ExitCode
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3171: <fragment>:12:24: `Config` cannot be a registry value or a `SharedValue`: it is a `Config` whose graph reaches a function value, a closure record that owns what it captures and does not cross to another thread — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches
```

<!-- test: error.publish-of-an-interface-whose-converted-conformer-holds-a-function-value -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
wasm32-wasi answers E3104 for the `spawn` before any share door is judged, and the door is judged for this cause only in a program that spawns a service.

`stepped` converts a `Stepper` to `Shape`, so a published `Config` may reach a function value. The alias is accepted, because an interface field is judged at the door that shares the value; the `create` that makes the cell is such a door too, so it is refused beside the `publish`.
```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(n Tally)
		self.seen = self.seen + n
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

	static function create(step Step) returns Self
		return Self{step: step}
	end 'create'

	function area() returns Tally
		return self.step(1)
	end 'area'
end 'Stepper'

type Config
	export let shape as Shape

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Config'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias Cell = SharedValue with Config

function stepped() returns Shape
	return Stepper.create(function(n Tally) gives n + 1)
end 'stepped'

function main() returns ExitCode
	let door = spawn Door.create()
	door.shutdown()
	let cell = Cell.create(Config.create(Plain.create()))
	cell.publish(Config.create(Plain.create()))
	print("{cell.current().shape.area()} {stepped().area()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:60:25: `Config` cannot be published to a `SharedValue`: its `shape` is a `Shape`, and `Stepper` stands at `Shape` but no share walk can mark it: its `step` is a function value, a closure record that owns what it captures and does not cross to another thread — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Hold that part in a service, or use a separate interface
note: <fragment>:54:9: `Stepper` is converted to `Shape` here
error E3171: <fragment>:61:15: `Config` cannot be published to a `SharedValue`: its `shape` is a `Shape`, and `Stepper` stands at `Shape` but no share walk can mark it: its `step` is a function value, a closure record that owns what it captures and does not cross to another thread — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Hold that part in a service, or use a separate interface
note: <fragment>:54:9: `Stepper` is converted to `Shape` here
```

<!-- test: error.a-value-default-holding-an-interface-whose-conformer-holds-a-function-value -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
wasm32-wasi answers E3104 for the `spawn` before any share door is judged, and the door is judged for this cause only in a program that spawns a service.

The `default` holds a `Plain`, but `stepped` converts a `Stepper` to `Shape`, so the registry value may reach a function value.
```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(n Tally)
		self.seen = self.seen + n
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

	static function create(step Step) returns Self
		return Self{step: step}
	end 'create'

	function area() returns Tally
		return self.step(1)
	end 'area'
end 'Stepper'

type Config
	export let shape as Shape

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(Plain.create())

function stepped() returns Shape
	return Stepper.create(function(n Tally) gives n + 1)
end 'stepped'

function main() returns ExitCode
	let door = spawn Door.create()
	door.shutdown()
	print("{Config.current().shape.area()} {stepped().area()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:51:9: `Config` cannot be a registry value or a `SharedValue`: its `shape` is a `Shape`, and `Stepper` stands at `Shape` but no share walk can mark it: its `step` is a function value, a closure record that owns what it captures and does not cross to another thread — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Hold that part in a service, or use a separate interface
note: <fragment>:54:9: `Stepper` is converted to `Shape` here
```

<!-- test: error.a-field-store-through-a-shared-value-read -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
**A READ IS A READ-ONLY VIEW.** `around` builds a record of its own around the `Inner` the shared value
holds, so the field store through `w.inner` would change the value under every other reader; the field is declared `immutable` because the read is.
```maxon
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

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

type Wrap
	export var inner as frozen with Inner

	static function around(cell ConfigCell) returns Self
		return Self{inner: cell.current().inner}
	end 'around'
end 'Wrap'

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	var w = Wrap.around(cell)
	w.inner.x = 9
	return cell.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:31:2: cannot write 'x' through 'w.inner', which is immutable
```

<!-- test: error.a-field-store-through-a-value-default-read -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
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

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

type Wrap
	export var inner as frozen with Inner

	static function around() returns Self
		return Self{inner: Config.current().inner}
	end 'around'
end 'Wrap'

function main() returns ExitCode
	var w = Wrap.around()
	w.inner.x = 9
	return Config.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:30:2: cannot write 'x' through 'w.inner', which is immutable
```

<!-- test: error.a-mutating-method-through-a-shared-value-read -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
A method that writes its receiver is a write too, on anything reached through the read.
```maxon
typealias Items = Array with Integer

type Config
	export var items as Items

	static function create() returns Self
		var items = Items.create(0)
		items.push(1)
		return Self{items: items}
	end 'create'
end 'Config'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create())
	cell.current().items.push(2)
	return cell.current().items.count() as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3207: <fragment>:18:23: 'push' needs a writable receiver; 'items' is immutable
```

<!-- test: error.a-mutating-method-through-a-value-default-read -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
typealias Items = Array with Integer

type Config
	export var items as Items

	static function create() returns Self
		var items = Items.create(0)
		items.push(1)
		return Self{items: items}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create()

function main() returns ExitCode
	Config.current().items.push(2)
	return Config.current().items.count() as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3207: <fragment>:17:25: 'push' needs a writable receiver; 'items' is immutable
```

<!-- test: error.a-shared-value-read-passed-to-a-writing-parameter -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
`bump` writes its parameter, so handing it a record reached through the read is refused at the call.
```maxon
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

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

function bump(i Inner)
	i.x = 9
end 'bump'

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	bump(cell.current().inner)
	return cell.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3207: <fragment>:26:7: 'bump' writes 'i' (line 21: `i.x = 9`); 'cell' is immutable
```

<!-- test: error.a-value-default-read-passed-to-a-writing-parameter -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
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

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function bump(i Inner)
	i.x = 9
end 'bump'

function main() returns ExitCode
	bump(Config.current().inner)
	return Config.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3207: <fragment>:25:7: 'bump' writes 'i' (line 21: `i.x = 9`); 'Config' is immutable
```

<!-- test: error.a-var-bound-to-a-shared-value-read -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
The read is immutable data, so binding it to a `var` does not make it writable: the write through the `var` is refused.
```maxon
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

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	var w = cell.current()
	w.inner.x = 9
	return cell.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:23:2: cannot write 'x' through 'w.inner', which is immutable
```

<!-- test: error.a-var-bound-to-a-value-default-read -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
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

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function main() returns ExitCode
	var w = Config.current()
	w.inner.x = 9
	return Config.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:22:2: cannot write 'x' through 'w.inner', which is immutable
```

<!-- test: error.a-var-bound-to-a-field-of-a-shared-value-read -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
A field reached through the read is the shared value's own storage too.
```maxon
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

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	var m = cell.current().inner
	m.x = 9
	return cell.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:23:2: cannot write 'x' through 'm', which is immutable
```

<!-- test: error.a-var-bound-to-a-field-of-a-value-default-read -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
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

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function main() returns ExitCode
	var m = Config.current().inner
	m.x = 9
	return Config.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:22:2: cannot write 'x' through 'm', which is immutable
```

<!-- test: a-var-bound-to-a-clone-of-a-shared-value-read-may-be-written -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
**THE CONTROL.** A `.clone()` of the read is a value of its own; writing it leaves the published value as it was.
```maxon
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

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	let w = cell.current().clone()
	w.inner.x = 9
	print("copy={w.inner.x} shared={cell.current().inner.x}\n")
	return cell.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
1
```
```stdout
copy=9 shared=1
```

<!-- test: a-var-bound-to-a-clone-of-a-value-default-read-may-be-written -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
```maxon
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

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function main() returns ExitCode
	let w = Config.current().clone()
	w.inner.x = 9
	print("copy={w.inner.x} registry={Config.current().inner.x}\n")
	return Config.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
1
```
```stdout
copy=9 registry=1
```

<!-- test: error.a-write-through-a-shared-value-read-a-function-returned -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
The view rides the value through a function that returns it.
```maxon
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

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

function read(cell ConfigCell) returns frozen with Config
	return cell.current()
end 'read'

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	var w = read(cell)
	w.inner.x = 9
	return cell.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:27:2: cannot write 'x' through 'w.inner', which is immutable
```

<!-- test: error.a-write-through-a-value-default-read-a-function-returned -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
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

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function read() returns frozen with Config
	return Config.current()
end 'read'

function main() returns ExitCode
	var w = read()
	w.inner.x = 9
	return Config.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3197: <fragment>:26:2: cannot write 'x' through 'w.inner', which is immutable
```

<!-- test: error.a-write-through-a-value-default-read-a-function-passed-on -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
What the function returned is still the view, and so is anything handed on from it.
```maxon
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

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function read() returns frozen with Config
	return Config.current()
end 'read'

function bump(i Inner)
	i.x = 9
end 'bump'

function main() returns ExitCode
	bump(read().inner)
	return Config.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3207: <fragment>:29:7: 'bump' writes 'i' (line 25: `i.x = 9`); 'read' is immutable
```

<!-- test: error.a-shared-value-read-stored-into-a-var-field-is-refused-at-the-store -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
A `var` field may be written by any function the record reaches, and the function that writes it cannot
see where the field's value came from. So storing a record reached through a read into a `var` field is
refused at the store: `adopt` puts the published `Inner` into `h.inner`, and `poke`, which knows only a
`Holder`, would write it under every other reader.
```maxon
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

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

type Holder
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create(0)}
	end 'create'
end 'Holder'

function adopt(h Holder, cell ConfigCell)
	h.inner = cell.current().inner
end 'adopt'

function poke(h Holder)
	h.inner.x = 9
end 'poke'

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	var h = Holder.create()
	adopt(h, cell: cell)
	poke(h)
	return cell.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3196: <fragment>:29:12: cannot store an immutable 'Inner' into 'inner', which holds a mutable 'Inner'; declare the field `immutable Inner`
```

<!-- test: error.a-value-default-read-stored-into-a-var-field-is-refused-at-the-store -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
```maxon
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

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

type Holder
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create(0)}
	end 'create'
end 'Holder'

function adopt(h Holder)
	h.inner = Config.current().inner
end 'adopt'

function poke(h Holder)
	h.inner.x = 9
end 'poke'

function main() returns ExitCode
	var h = Holder.create()
	adopt(h)
	poke(h)
	return Config.current().inner.x as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3196: <fragment>:29:12: cannot store an immutable 'Inner' into 'inner', which holds a mutable 'Inner'; declare the field `immutable Inner`
```

<!-- test: a-clone-of-a-shared-value-read-stored-into-a-var-field-may-be-written -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
The same store of a clone: `poke` writes the copy, and the published value keeps its `x`.
```maxon
type Inner
	export var x as Integer

	static function create(x Integer) returns Self
		return Self{x: x}
	end 'create'
end 'Inner'

type Config
	export let inner as Inner

	static function create(x Integer) returns Self
		return Self{inner: Inner.create(x)}
	end 'create'
end 'Config'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

type Holder
	export var inner as Inner

	static function create() returns Self
		return Self{inner: Inner.create(0)}
	end 'create'
end 'Holder'

function adopt(h Holder, cell ConfigCell)
	h.inner = cell.current().inner.clone()
end 'adopt'

function poke(h Holder)
	h.inner.x = 9
end 'poke'

function main() returns ExitCode
	let cell = ConfigCell.create(Config.create(1))
	let h = Holder.create()
	adopt(h, cell: cell)
	poke(h)
	print("{cell.current().inner.x} {h.inner.x}\n")
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
0
```
```stdout
1 9
```

<!-- test: error.a-shared-value-holding-an-os-handle-is-refused -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
An OS handle is closed by its one owner, and a share walk cannot mark it for every thread at once.
```maxon
type Config
	export let client as TcpClient

	static function create(consumes client TcpClient) returns Self
		return Self{client: client}
	end 'create'
end 'Config'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias ConfigCell = SharedValue with Config

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:10:24: `Config` cannot be a registry value or a `SharedValue`: it is a `Config` whose graph reaches an OS handle — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches
```

<!-- test: error.a-value-default-holding-a-promise-is-refused -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
A promise owns a green thread that exactly one owner may reclaim, so it cannot be read by every thread.
```maxon
typealias IntPromise = Promise with Integer

function work() returns Integer
	Scheduler.yield()
	return 7
end 'work'

type Config
	export let pending as IntPromise

	static function create() returns Self
		return Self{pending: async work()}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create()

function main() returns ExitCode
	return 0
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3171: <fragment>:17:9: `Config` cannot be a registry value or a `SharedValue`: it is a `Config` whose graph reaches a promise, which owns a green thread that exactly one owner may reclaim — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches
```

<!-- test: error.create-of-an-interface-whose-converted-conformer-holds-an-os-handle -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
wasm32-wasi answers E3104 for the `spawn` and `TcpListener.bind` before any share door is judged, and the door is judged for this cause only in a program that spawns a service.

The cell is made holding a `Plain`, but `open` converts a `Port` to `Shape`, so a `Config` may reach a listening socket. The alias is accepted: an interface field is judged at the door that shares the value.
```maxon
typealias Tally = int(0 to u64.max)

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(n Tally)
		self.seen = self.seen + n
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

type Port implements Shape
	export let listener as TcpListener

	static function create(consumes listener TcpListener) returns Self
		return Self{listener: listener}
	end 'create'

	function area() returns Tally
		return 2
	end 'area'
end 'Port'

type Config
	export let shape as Shape

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Config'

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias Cell = SharedValue with Config

function open(mutates listener TcpListener) returns Shape
	return Port.create(listener)
end 'open'

function main() returns ExitCode
	let door = spawn Door.create()
	door.shutdown()
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let cell = Cell.create(Config.create(Plain.create()))
	print("{cell.current().shape.area()} {open(listener).area()}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:60:25: `Config` cannot be published to a `SharedValue`: its `shape` is a `Shape`, and `Port` stands at `Shape` but no share walk can mark it: its `listener` is a `TcpListener`, which holds an OS handle — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Hold that part in a service, or use a separate interface
note: <fragment>:53:9: `Port` is converted to `Shape` here
```

<!-- test: error.register-of-an-interface-whose-converted-conformer-holds-a-promise -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
<!-- unsupported-targets: wasm32-wasi -->
wasm32-wasi answers E3104 for the `spawn`, the `async` spawn that makes the promise and `Scheduler.yield` before the registration is judged.

`later` converts a `Pending` to `Shape`, so a registered `Config` may reach a promise. The `default` is a share door too, so it is refused beside the `register`.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

function work() returns Tally
	Scheduler.yield()
	return 7
end 'work'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(n Tally)
		self.seen = self.seen + n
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

	static function create(pending TallyPromise) returns Self
		return Self{pending: pending}
	end 'create'

	function area() returns Tally
		return 2
	end 'area'
end 'Pending'

type Config
	export let shape as Shape

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(Plain.create())

function later() returns Shape
	return Pending.create(async work())
end 'later'

function main() returns ExitCode
	let door = spawn Door.create()
	door.shutdown()
	Config.register(Config.create(Plain.create()))
	print("{Config.current().shape.area()} {later().area()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:56:9: `Config` cannot be a registry value or a `SharedValue`: its `shape` is a `Shape`, and `Pending` stands at `Shape` but no share walk can mark it: its `pending` is a promise, which owns a green thread that exactly one owner may reclaim — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Hold that part in a service, or use a separate interface
note: <fragment>:59:9: `Pending` is converted to `Shape` here
error E3171: <fragment>:65:18: `Config` cannot be registered under `Config`: its `shape` is a `Shape`, and `Pending` stands at `Shape` but no share walk can mark it: its `pending` is a promise, which owns a green thread that exactly one owner may reclaim — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Hold that part in a service, or use a separate interface
note: <fragment>:59:9: `Pending` is converted to `Shape` here
```

<!-- test: a-registered-immutable-value-that-has-been-viewed-is-shared -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
`Config` has only `let` fields, so nothing can write the record `w` has viewed: publishing `fresh` shares it with every thread, and `w` stays valid.
```maxon
type Config
	export let n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function main() returns ExitCode
	var fresh = Config.create(3)
	fresh = Config.create(4)
	let w = fresh
	Config.register(fresh)
	return (w.n + Config.current().n) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```exitcode
8
```

<!-- test: error.a-registered-writable-value-that-has-been-viewed -->
<!-- skip: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry) -->
<!-- positions: moved -->
`Config` has a `var` field, so its record may be written, and `let w = fresh` moves `fresh` into `w`: publishing `fresh` afterwards would hand every thread a record `w` still reaches, so the publish is refused as a use of a moved value.
```maxon
type Config
	export var n as Integer

	static function create(n Integer) returns Self
		return Self{n: n}
	end 'create'
end 'Config'

// TODO: language difference: maxon's program-wide registry (a top-level default declaration) is dropped: a program passes its services' handles explicitly (README, Where it differs from Maxon: there is no program-wide registry)
default Config = Config.create(1)

function main() returns ExitCode
	var fresh = Config.create(3)
	fresh.n = 4
	let w = fresh
	Config.register(fresh)
	return (w.n + Config.current().n) as ExitCode
end 'main'

typealias Integer = int(i64.min to i64.max)
```
```maxoncstderr
error E3102: <fragment>:16:18: use of moved value 'fresh': its ownership moved to another binding at an earlier bind or assignment
```

<!-- test: a-shared-value-alias-declared-in-a-generic-type-over-a-concrete-element -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
A `SharedValue` alias a generic type's body declares is judged by its own element, here a scalar.
```maxon
type Maker uses T
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TallyCell = SharedValue with Tally
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function through(n Tally) returns Tally
		let cell = TallyCell.create(n)
		return cell.current()
	end 'through'
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.through(7)}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```exitcode
0
```
```stdout
7
```

<!-- test: error.a-shared-value-over-an-unbounded-type-parameter -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
A `SharedValue` whose element is a type parameter of the enclosing type is judged against that parameter's
bound, at the alias: no share walk can be chosen for a `T` nothing bounds.
```maxon
type Maker uses T
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3171: <fragment>:3:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Maker`
```

<!-- test: error.a-shared-value-over-a-sendable-type-parameter-is-not-built -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- skip: region bound 'sendable' in where clause is not supported in minimaxon -->
<!-- positions: moved -->
With the bound the alias is still refused: a `SharedValue` is built over a concrete type only.
```maxon
// TODO: region bound 'sendable' in where clause is not supported in minimaxon
type Maker uses T where T implements sendable
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3171: <fragment>:3:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker`, and a `SharedValue` cannot be built over a type parameter — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Write the alias over a concrete type
```

<!-- test: error.a-shared-value-over-a-type-parameter-bounded-isolated -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- skip: region bound 'isolated' in where clause is not supported in minimaxon -->
<!-- positions: moved -->
An `isolated` bound is not the `sendable` one.
```maxon
// TODO: region bound 'isolated' in where clause is not supported in minimaxon
type Maker uses T where T implements isolated
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3171: <fragment>:3:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Maker`
```

<!-- test: error.a-shared-value-over-a-type-parameter-is-refused-though-a-method-above-it-builds-one -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
The alias is judged where it is declared, whatever the body wrote above it.
```maxon
type Maker uses T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function through() returns T
		let cell = TCell.create(self.item)
		return cell.current()
	end 'through'
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.through()}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3171: <fragment>:15:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Maker`
```

<!-- test: error.a-shared-value-over-an-interfaces-type-parameter -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
An interface's type parameter takes no `sendable` bound, so the alias is written over a concrete type.
```maxon
interface Holder uses Element
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias Cell = SharedValue with Element
	function only() returns Element
end 'Holder'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:3:19: `Element` cannot be a registry value or a `SharedValue`: it is a type parameter of `Holder`, and a `SharedValue` cannot be built over a type parameter — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Write the alias over a concrete type
```

<!-- test: error.a-shared-value-over-an-interfaces-type-parameter-in-its-extension -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
```maxon
interface Holder uses Element
	function only() returns Element
end 'Holder'

extension Holder
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias Cell = SharedValue with Element
end 'Holder'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:7:19: `Element` cannot be a registry value or a `SharedValue`: it is a type parameter of `Holder`, and a `SharedValue` cannot be built over a type parameter — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Write the alias over a concrete type
```

<!-- test: error.a-shared-value-over-a-type-parameter-whose-instantiation-is-unwalkable -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
The alias is refused where it is declared, before any instantiation is looked at.
```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Stepper implements Shape
	export let step as Step

	static function create(step Step) returns Self
		return Self{step: step}
	end 'create'

	function area() returns Tally
		return self.step(1)
	end 'area'
end 'Stepper'

service Door
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function look(n Tally)
		self.seen = self.seen + n
	end 'look'
end 'Door'

type Holder
	export let shape as Shape

	static function create(shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

type Maker uses T
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T

	static function cell(x T) returns Tally
		let c = TCell.create(x)
		return 1
	end 'cell'
end 'Maker'

typealias HolderMaker = Maker with Holder

function main() returns ExitCode
	let h = spawn Door.create()
	h.shutdown()
	print("{HolderMaker.cell(Holder.create(Stepper.create(function(n Tally) gives n + 1)))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:32:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Maker`
```

<!-- test: error.a-shared-value-over-a-type-parameter-is-refused-though-an-extension-above-it-builds-one -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
A use the compiler reads before the declaration builds nothing: the alias's own refusal is the one report.
```maxon
extension Maker
	function through() returns T
		let cell = TCell.create(self.item)
		return cell.current()
	end 'through'
end 'Maker'

type Maker uses T
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.through()}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3171: <fragment>:11:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Maker`
```

<!-- test: error.a-shared-value-over-a-type-parameter-in-an-extension-of-its-type -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
An extension of a generic type declares the alias over that type's parameter, and the bound is the type's.
```maxon
type Bag uses T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Bag'

extension Bag
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T
end 'Bag'

typealias TallyBag = Bag with Tally

function main() returns ExitCode
	let bag = TallyBag.create(1)
	print("{bag.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3171: <fragment>:11:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Bag` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Bag`
```

<!-- test: error.a-shared-value-over-a-container-instance -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
```maxon
typealias Integer = int(i64.min to i64.max)

// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
typealias Cells = SharedValue with Array with Integer

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:3:19: `Array with int` cannot be a registry value or a `SharedValue`: it is neither a record, a `String`, a handle nor a scalar — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches
```

<!-- test: error.a-shared-value-over-a-container-instance-declared-in-a-generic-type -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
The same element is judged the same way where a generic type's body declares the alias.
```maxon
typealias Integer = int(i64.min to i64.max)

type Maker uses T
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias Cells = SharedValue with Array with Integer
	export var item as T

	static function create(item T) returns Self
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
error E3171: <fragment>:5:20: `Array with int` cannot be a registry value or a `SharedValue`: it is neither a record, a `String`, a handle nor a scalar — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches
```

<!-- test: error.a-shared-value-over-a-type-parameter-is-refused-though-a-parameter-above-it-is-published-to -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
A value typed by the alias builds nothing either, whichever member is asked of it.
```maxon
type Maker uses T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function put(c TCell)
		c.publish(self.item)
	end 'put'
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3171: <fragment>:13:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Maker`
```

<!-- test: error.a-shared-value-over-a-type-parameter-is-refused-though-a-parameter-above-it-is-read -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
```maxon
type Maker uses T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'

	function take(c TCell) returns T
		return c.current()
	end 'take'
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3171: <fragment>:13:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Maker`
```

<!-- test: error.a-shared-value-over-a-type-parameter-nested-in-another-alias -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
The element is judged wherever an alias writes the `SharedValue`, here as another alias's argument.
```maxon
type Maker uses T
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias Cells = Array with SharedValue with T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Maker'

typealias TallyMaker = Maker with Tally

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'

typealias Tally = int(0 to u64.max)
```
```maxoncstderr
error E3171: <fragment>:3:31: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Maker`
```

<!-- test: a-shared-value-alias-in-an-interface-extension-over-another-alias-of-it -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
An interface extension's `SharedValue` alias over a concrete element, named through a sibling alias, is
built on each conformer.
```maxon
typealias Count = int(0 to u64.max)

interface Tagged
	function tag() returns Count
end 'Tagged'

export extension Tagged
	typealias Small = int(0 to 9)
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias SmallCell = SharedValue with Small

	function cellTag() returns Small
		let c = SmallCell.create(3 as Small)
		return c.current()
	end 'cellTag'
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
	print("{b.cellTag()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```

<!-- test: error.a-shared-value-over-a-type-parameter-is-refused-though-another-file-uses-its-values -->
<!-- skip: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue) -->
<!-- positions: moved -->
Another file's use of the alias waits on the declaring file's refusal and reports nothing of its own.
```maxon
// --- file: maker.maxon
type Maker uses T
	// TODO: language difference: maxon's SharedValue, a mutable cell that every thread reads and writes, is dropped: a setting that changes lives in one service and changing it is a message, and a reader that needs it on a hot path keeps its own copy, refreshed by a message (README, Where it differs from Maxon: there is no SharedValue)
	typealias TCell = SharedValue with T
	export var item as T

	static function create(item T) returns Self
		return Self{item: item}
	end 'create'
end 'Maker'

typealias TallyMaker = Maker with Tally

typealias Tally = int(0 to u64.max)

// --- file: main.maxon
extension Maker
	function put(c TCell)
		c.publish(self.item)
	end 'put'

	function take(c TCell) returns T
		return c.current()
	end 'take'
end 'Maker'

function main() returns ExitCode
	let maker = TallyMaker.create(1)
	print("{maker.item}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3171: <fragment>:4:20: `T` cannot be a registry value or a `SharedValue`: it is a type parameter of `Maker` that is not bounded `sendable` — a shared value is read by every thread at once, so a share walk must be able to mark everything it reaches. Declare `where T is sendable` on `Maker`
```
