---
feature: waits-past-nested-calls
status: experimental
keywords: [service, message, wait, generic, E3221, E3210, E3957, E3906]
category: concurrency
---

# What a message reaches past a call whose type arguments nest too deep

## Documentation

An instance of a generic function is made only while its type arguments nest at most 16 levels deep, and a program that needs a
deeper one is refused (`E3906`). A message, a factory and a method that meets a requirement of an interface that requires service
may not wait on another party (`E3221`, `E3210`), and the handler of a posted kind may send only kinds that name a policy
(`E3957`), whatever each calls. Past a call that nests too deep these rules read the function called at its own type parameters:
a wait or a send that it reaches there is refused, and the depth is reported only where the check refused nothing else. The
answer is the same however the program is split into modules, since a function of another module is judged by what the check of
that module published of it, at its own type parameters too. Each program here is written in one module and split.

## Tests

<!-- test: a-wait-past-a-call-nested-too-deep-is-the-messages -->
<!-- unsupported-targets: wasm32-wasi -->
`entry` at the type `ask` gives it calls `park` at one that nests too deep for an instance of it to be made. `park` awaits a reply whatever type it is given, so the message is refused for the wait (E3221), and not for the depth (E3906).

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'entry'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Tag))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-past-a-call-nested-too-deep-is-the-messages.maxon:46:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-past-a-call-nested-too-deep-is-the-messages-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules: the verdict that the check of `lib` published of `entry` says the same.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'entry'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.entry(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(1 as lib.Tag))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-past-a-call-nested-too-deep-is-the-messages-split.maxon:48:2: the message 'ask' may wait on another party while holding its own service: it calls 'entry', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-that-every-caller-reaches-past-a-call-nested-too-deep-is-the-messages -->
<!-- unsupported-targets: wasm32-wasi -->
`settle` is called only at a type fifteen deep, where its own call of `park` nests too deep, so `entry` waits at no instance that can be made. The wait it would reach is named, and not the depth.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(1 as Tag)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-that-every-caller-reaches-past-a-call-nested-too-deep-is-the-messages.maxon:50:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-that-every-caller-reaches-past-a-call-nested-too-deep-is-the-messages-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in three modules, where `entry` calls the `settle` of another: what the check of `mid` published of `entry` keeps the wait past the call.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

// --- file: mid/mid.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = mid.entry(1 as lib.Tag)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-that-every-caller-reaches-past-a-call-nested-too-deep-is-the-messages-split.maxon:53:2: the message 'ask' may wait on another party while holding its own service: it calls 'entry', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-of-a-bounds-method-past-a-call-nested-too-deep-is-the-messages -->
<!-- unsupported-targets: wasm32-wasi -->
Past the call nested too deep, `inner` calls a method through the bound of its type parameter. It is judged at what the call gives `inner`: a `Wrap` calls the method of what it holds, down to `Busy`, whose method awaits a reply.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return inner(Wrap.make(Wrap.make(x)))
end 'entry'

export function inner(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'inner'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Busy.make()))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-of-a-bounds-method-past-a-call-nested-too-deep-is-the-messages.maxon:68:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-of-a-bounds-method-past-a-call-nested-too-deep-is-the-messages-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules: `lib` publishes the bound call of `entry`, and the check of the message judges it at `Busy`.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return inner(Wrap.make(Wrap.make(x)))
end 'entry'

export function inner(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'inner'

// --- file: main.maxon
export type Busy implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return lib.awaits()
	end 'tap'
end 'Busy'

service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.entry(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(Busy.make()))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-of-a-bounds-method-past-a-call-nested-too-deep-is-the-messages-split.maxon:70:2: the message 'ask' may wait on another party while holding its own service: it calls 'awaits', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-in-a-cycle-whose-type-argument-grows-is-the-messages -->
<!-- unsupported-targets: wasm32-wasi -->
`down` and `up` call each other at a type argument that `down` wraps once more each time, and `up` awaits a reply after its call of `down`: the growth is met before the wait, and is not reported beside it.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function down(consumes x T, n Tag) uses T returns Tag where T implements Droppable
	if n == 0 then return 0
	return up(Wrap.make(x), n: (n - 1) as Tag)
end 'down'

export function up(consumes x T, n Tag) uses T returns Tag where T implements Droppable
	if n > 1 then return down(x, n: n)
	return awaits()
end 'up'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = down(1 as Tag, n: 3)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-in-a-cycle-whose-type-argument-grows-is-the-messages.maxon:48:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-in-a-cycle-whose-type-argument-grows-is-the-messages-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the cycle in another module.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function down(consumes x T, n Tag) uses T returns Tag where T implements Droppable
	if n == 0 then return 0
	return up(Wrap.make(x), n: (n - 1) as Tag)
end 'down'

export function up(consumes x T, n Tag) uses T returns Tag where T implements Droppable
	if n > 1 then return down(x, n: n)
	return awaits()
end 'up'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.down(1 as lib.Tag, n: 3)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-in-a-cycle-whose-type-argument-grows-is-the-messages-split.maxon:50:2: the message 'ask' may wait on another party while holding its own service: it calls 'down', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-default-that-waits-past-a-call-nested-too-deep-is-the-messages -->
<!-- unsupported-targets: wasm32-wasi -->
`inner`, called too deep, leaves out an argument whose default awaits a reply: the default runs in the frame of the call.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return inner(Wrap.make(Wrap.make(x)))
end 'entry'

export function inner(consumes x T, n Tag = awaits()) uses T returns Tag where T implements Droppable
	return n
end 'inner'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Tag))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-default-that-waits-past-a-call-nested-too-deep-is-the-messages.maxon:46:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-default-that-waits-past-a-call-nested-too-deep-is-the-messages-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return inner(Wrap.make(Wrap.make(x)))
end 'entry'

export function inner(consumes x T, n Tag = awaits()) uses T returns Tag where T implements Droppable
	return n
end 'inner'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.entry(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(1 as lib.Tag))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-default-that-waits-past-a-call-nested-too-deep-is-the-messages-split.maxon:48:2: the message 'ask' may wait on another party while holding its own service: it calls 'entry', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-send-past-a-call-nested-too-deep-is-a-first-hop -->
<!-- unsupported-targets: wasm32-wasi -->
The handler of a posted kind reaches, past a call nested too deep, a send of a kind that names no policy.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.shutdown()
	return 1
end 'sends'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return relay(Wrap.make(Wrap.make(x)))
end 'entry'

export function relay(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'relay'

service Child
	var id as Tag

	static function create(id Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup
	var seen as Tag

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function watch(mutates self, child Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(1)))
	end 'watch'

	export function childStopped(mutates self, id Tag)
		self.seen = entry(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(id))))))))))))))))
	end 'childStopped'
end 'Sup'

function main() returns ExitCode
	let sup = spawn Sup.create()
	let child = spawn Child.create(1)
	try sup.watch(child.handle) otherwise ignore
	sup.shutdown()
	child.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-send-past-a-call-nested-too-deep-is-a-first-hop.maxon:18:10: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts), so 'Log' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-send-past-a-call-nested-too-deep-is-a-first-hop-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules, which names the call of the function that makes the send.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.shutdown()
	return 1
end 'sends'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return relay(Wrap.make(Wrap.make(x)))
end 'entry'

export function relay(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'relay'

// --- file: main.maxon
service Child
	var id as lib.Tag

	static function create(id lib.Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup
	var seen as lib.Tag

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function watch(mutates self, child Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(1)))
	end 'watch'

	export function childStopped(mutates self, id lib.Tag)
		self.seen = lib.entry(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(id))))))))))))))))
	end 'childStopped'
end 'Sup'

function main() returns ExitCode
	let sup = spawn Sup.create()
	let child = spawn Child.create(1)
	try sup.watch(child.handle) otherwise ignore
	sup.shutdown()
	child.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-send-past-a-call-nested-too-deep-is-a-first-hop-split.maxon:61:19: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'entry' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: methods-that-share-a-type-parameter-are-each-judged-at-what-their-calls-give-it -->
<!-- unsupported-targets: wasm32-wasi -->
`first` and `second` of `Box` are both called too deep, `first` at a type whose method waits for nothing and `second` at one whose method awaits a reply. `second` calls no method, so nothing waits, and the depth is what the program is refused for.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export type Box uses T where T implements Droppable, T implements Tap
	var held as Tag

	export static function first(consumes x T) returns Tag
		return x.tap()
	end 'first'

	export static function second(consumes x T) returns Tag
		return 0
	end 'second'
end 'Box'

export type Go uses T where T implements Droppable, T implements Tap
	var held as Tag
	typealias Deep = Box with (Wrap with (Wrap with T))

	export static function one(consumes x T) returns Tag
		return Deep.first(Wrap.make(Wrap.make(x)))
	end 'one'

	export static function two(consumes x T) returns Tag
		return Deep.second(Wrap.make(Wrap.make(x)))
	end 'two'
end 'Go'

export type Calm implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return self.n
	end 'tap'
end 'Calm'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

typealias CalmGo = Go with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with Calm)))))))))))))))

typealias BusyGo = Go with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with Busy)))))))))))))))

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = CalmGo.one(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Calm.make())))))))))))))))) if self.got == 0 else BusyGo.two(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Busy.make()))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/waits-past-nested-calls/methods-that-share-a-type-parameter-are-each-judged-at-what-their-calls-give-it.maxon:58:10: Unsupported: 'Box.first' is called on an instance of 'Box' whose type arguments build on the type parameters of 'Box', and whose methods reach 'Box' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: methods-that-share-a-type-parameter-are-each-judged-at-what-their-calls-give-it-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export type Box uses T where T implements Droppable, T implements Tap
	var held as Tag

	export static function first(consumes x T) returns Tag
		return x.tap()
	end 'first'

	export static function second(consumes x T) returns Tag
		return 0
	end 'second'
end 'Box'

export type Go uses T where T implements Droppable, T implements Tap
	var held as Tag
	typealias Deep = Box with (Wrap with (Wrap with T))

	export static function one(consumes x T) returns Tag
		return Deep.first(Wrap.make(Wrap.make(x)))
	end 'one'

	export static function two(consumes x T) returns Tag
		return Deep.second(Wrap.make(Wrap.make(x)))
	end 'two'
end 'Go'

// --- file: main.maxon
export type Calm implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return self.n
	end 'tap'
end 'Calm'

export type Busy implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return lib.awaits()
	end 'tap'
end 'Busy'

typealias CalmGo = lib.Go with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with Calm)))))))))))))))

typealias BusyGo = lib.Go with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with (lib.Wrap with Busy)))))))))))))))

service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = CalmGo.one(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(Calm.make())))))))))))))))) if self.got == 0 else BusyGo.two(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(Busy.make()))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E2015: lib/specs/waits-past-nested-calls/methods-that-share-a-type-parameter-are-each-judged-at-what-their-calls-give-it-split.maxon:59:10: Unsupported: 'Box.first' is called on an instance of 'Box' whose type arguments build on the type parameters of 'Box', and whose methods reach 'Box' again — so composing its layout descriptor at a concrete instantiation would build an unbounded chain of ever-deeper instances. Give that type argument a concrete type, or pass the value it wraps as a type parameter of its own
```

<!-- test: a-send-that-an-argument-given-past-a-call-nested-too-deep-brings-is-a-first-hop -->
<!-- unsupported-targets: wasm32-wasi -->
The one send is that of `Sendy`'s method, which `entry` reaches only by the type that its own call, nested too deep, gives it.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.shutdown()
	return 1
end 'sends'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export type Calm implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return self.n
	end 'tap'
end 'Calm'

export type Sendy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return sends()
	end 'tap'
end 'Sendy'

export function entry(consumes x T, n Tag) uses T returns Tag where T implements Droppable, T implements Tap
	if n == 1 then return entry(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Sendy.make()))))))))))))))))), n: 0)
	return helper(Wrap.make(x), n: n)
end 'entry'

export function helper(consumes x T, n Tag) uses T returns Tag where T implements Droppable, T implements Tap
	if n == 3 then return entry(Wrap.make(x), n: 1)
	return x.tap()
end 'helper'

service Child
	var id as Tag

	static function create(id Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup
	var seen as Tag

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function watch(mutates self, child Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(1)))
	end 'watch'

	export function childStopped(mutates self, id Tag)
		self.seen = entry(Calm.make(), n: 3)
	end 'childStopped'
end 'Sup'

function main() returns ExitCode
	let sup = spawn Sup.create()
	let child = spawn Child.create(1)
	try sup.watch(child.handle) otherwise ignore
	sup.shutdown()
	child.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-send-that-an-argument-given-past-a-call-nested-too-deep-brings-is-a-first-hop.maxon:18:10: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts), so 'Log' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-send-that-an-argument-given-past-a-call-nested-too-deep-brings-is-a-first-hop-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.shutdown()
	return 1
end 'sends'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export type Calm implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return self.n
	end 'tap'
end 'Calm'

export type Sendy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return sends()
	end 'tap'
end 'Sendy'

export function entry(consumes x T, n Tag) uses T returns Tag where T implements Droppable, T implements Tap
	if n == 1 then return entry(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Sendy.make()))))))))))))))))), n: 0)
	return helper(Wrap.make(x), n: n)
end 'entry'

export function helper(consumes x T, n Tag) uses T returns Tag where T implements Droppable, T implements Tap
	if n == 3 then return entry(Wrap.make(x), n: 1)
	return x.tap()
end 'helper'

// --- file: main.maxon
service Child
	var id as lib.Tag

	static function create(id lib.Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup
	var seen as lib.Tag

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function watch(mutates self, child Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(1)))
	end 'watch'

	export function childStopped(mutates self, id lib.Tag)
		self.seen = lib.entry(lib.Calm.make(), n: 3)
	end 'childStopped'
end 'Sup'

function main() returns ExitCode
	let sup = spawn Sup.create()
	let child = spawn Child.create(1)
	try sup.watch(child.handle) otherwise ignore
	sup.shutdown()
	child.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-send-that-an-argument-given-past-a-call-nested-too-deep-brings-is-a-first-hop-split.maxon:97:19: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'entry' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-requirements-method-waits-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
A method that meets a requirement of an interface that requires service is held to a message's rules past such a call too.

```maxon
export typealias Tag = int(0 to 1000000)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function idles() returns Tag
	Scheduler.quiesce()
	return 1
end 'idles'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'entry'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper implements Route
	var item as Tag

	static function make(consumes item Tag) returns Self
		return Self{item: item}
	end 'make'

	function handle(request Tag) returns Tag
		return entry(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(request))))))))))))))))
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	let keeper = Keeper.make(1)
	print("{keeper.handle(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-requirements-method-waits-past-a-call-nested-too-deep.maxon:36:2: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'idles', which it calls); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-requirements-method-waits-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function idles() returns Tag
	Scheduler.quiesce()
	return 1
end 'idles'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'entry'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

// --- file: main.maxon
interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

type Keeper implements Route
	var item as lib.Tag

	static function make(consumes item lib.Tag) returns Self
		return Self{item: item}
	end 'make'

	function handle(request lib.Tag) returns lib.Tag
		return lib.entry(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(request))))))))))))))))
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	let keeper = Keeper.make(1)
	print("{keeper.handle(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-requirements-method-waits-past-a-call-nested-too-deep-split.maxon:38:2: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it calls 'entry', which may wait on another party or call what the check cannot see); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-requirements-method-sends-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
A method that meets a requirement of an interface that requires service sends, past a call nested too deep, a kind that names no policy.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.shutdown()
	return 1
end 'sends'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return relay(Wrap.make(Wrap.make(x)))
end 'entry'

export function relay(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'relay'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export type Keeper
	var k as Tag

	export static function make() returns Self
		return Self{k: 1}
	end 'make'

	export function handle(request Tag) returns Tag
		return entry(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(request)))))))))))))))) if request > self.k else 0
	end 'handle'
end 'Keeper'

extension Keeper implements Route
end 'Keeper'

function main() returns ExitCode
	print("{Keeper.make().handle(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3906: to be minted
error E3957: to be minted
```
```Maxoncstderr:x64-linux
error E3957: specs/waits-past-nested-calls/a-requirements-method-sends-past-a-call-nested-too-deep.maxon:18:10: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-requirements-method-sends-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules: the conformance is refused where it is declared, and the call for its depth in the module of the
method, which is built apart.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.shutdown()
	return 1
end 'sends'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return relay(Wrap.make(Wrap.make(x)))
end 'entry'

export function relay(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'relay'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export type Keeper
	var k as Tag

	export static function make() returns Self
		return Self{k: 1}
	end 'make'

	export function handle(request Tag) returns Tag
		return entry(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(request)))))))))))))))) if request > self.k else 0
	end 'handle'
end 'Keeper'

// --- file: main.maxon
extension lib.Keeper implements lib.Route
end 'Keeper'

function main() returns ExitCode
	print("{lib.Keeper.make().handle(1)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3906: to be minted
error E3957: to be minted
```
```Maxoncstderr:x64-linux
error E3906: lib/specs/waits-past-nested-calls/a-requirements-method-sends-past-a-call-nested-too-deep-split.maxon:33:14: 'relay' needs a type that nests more than 16 levels deep, so the generic grows its own type argument without end; pass the same type argument on, or end the recursion
error E3957: specs/waits-past-nested-calls/a-requirements-method-sends-past-a-call-nested-too-deep-split.maxon:57:11: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the line above 'export function record' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-program-refused-for-its-depth-alone-is-refused-at-one-call -->
<!-- unsupported-targets: wasm32-wasi -->
Two calls nest too deep, one in `near`, which `entry` calls first, and one in `entry`, which is found first since each instance's calls are followed after those of the instance that needs it. Nothing waits past either.

```maxon
export typealias Tag = int(0 to 1000000)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T, n Tag) uses T returns Tag where T implements Droppable
	if n == 1 then return near(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x)))))))))
	return last(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x)))))))))))))))))
end 'entry'

export function near(consumes x T) uses T returns Tag where T implements Droppable
	return last(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x)))))))))
end 'near'

export function last(consumes x T) uses T returns Tag where T implements Droppable
	return 1
end 'last'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(Wrap.make(1 as Tag), n: 2)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3906: specs/waits-past-nested-calls/a-program-refused-for-its-depth-alone-is-refused-at-one-call.maxon:14:13: 'last' needs a type that nests more than 16 levels deep, so the generic grows its own type argument without end; pass the same type argument on, or end the recursion
```

<!-- test: a-program-refused-for-its-depth-alone-is-refused-at-one-call-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules is refused at the same call.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function entry(consumes x T, n Tag) uses T returns Tag where T implements Droppable
	if n == 1 then return near(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x)))))))))
	return last(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x)))))))))))))))))
end 'entry'

export function near(consumes x T) uses T returns Tag where T implements Droppable
	return last(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x)))))))))
end 'near'

export function last(consumes x T) uses T returns Tag where T implements Droppable
	return 1
end 'last'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.entry(lib.Wrap.make(1 as lib.Tag), n: 2)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3906: lib/specs/waits-past-nested-calls/a-program-refused-for-its-depth-alone-is-refused-at-one-call-split.maxon:15:13: 'last' needs a type that nests more than 16 levels deep, so the generic grows its own type argument without end; pass the same type argument on, or end the recursion
```

<!-- test: a-message-may-grow-a-type-argument-that-nothing-reads -->
<!-- unsupported-targets: wasm32-wasi -->
`walk` reads no value of `T`, so every step of its chain is one instance, which nests nothing: a message may call it, as `main` may.

```maxon
export typealias Tag = int(0 to 1000000)

type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

type Ghost uses T
	export var held as Tag
	typealias Next = Ghost with (Wrap with T)

	export static function walk(n Tag) returns Tag
		if n == 0 then return 7
		return Next.walk((n - 1) as Tag)
	end 'walk'
end 'Ghost'

typealias TagGhost = Ghost with Tag

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = TagGhost.walk(30)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```stdout
7
```

<!-- test: a-message-may-grow-a-type-argument-that-nothing-reads-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export type Ghost uses T
	export var held as Tag
	typealias Next = Ghost with (Wrap with T)

	export static function walk(n Tag) returns Tag
		if n == 0 then return 7
		return Next.walk((n - 1) as Tag)
	end 'walk'
end 'Ghost'

// --- file: main.maxon
typealias TagGhost = lib.Ghost with lib.Tag

service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = TagGhost.walk(30)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```stdout
7
```

<!-- test: two-methods-that-make-one-call-too-deep-are-each-judged-at-their-own-argument -->
<!-- unsupported-targets: wasm32-wasi -->
`one` and `two` of `Gen` make the same call too deep, and the message calls `one` where nothing waits and then `two` where the method that `work` calls awaits a reply: what is known of the call from `one` does not answer for `two`.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Quiet implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return 3
	end 'tap'
end 'Quiet'

export function work(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'work'

export type Gen uses T where T implements Droppable, T implements Tap
	var held as T

	export static function one(consumes x T) returns Tag
		return work(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	end 'one'

	export static function two(consumes x T) returns Tag
		return work(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	end 'two'
end 'Gen'

export service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = Gen.one(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Quiet.make()))))))))))))))))))
		self.got = Gen.two(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Busy.make()))))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/two-methods-that-make-one-call-too-deep-are-each-judged-at-their-own-argument.maxon:88:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: two-methods-that-make-one-call-too-deep-are-each-judged-at-their-own-argument-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with `work` in another module.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export function work(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'work'

// --- file: main.maxon
export service Peer
	var n as lib.Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns lib.Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns lib.Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Busy implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Quiet implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return 3
	end 'tap'
end 'Quiet'

export type Gen uses T where T implements Droppable, T implements lib.Tap
	var held as T

	export static function one(consumes x T) returns lib.Tag
		return lib.work(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))))
	end 'one'

	export static function two(consumes x T) returns lib.Tag
		return lib.work(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))))
	end 'two'
end 'Gen'

export service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = Gen.one(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(Quiet.make()))))))))))))))))))
		self.got = Gen.two(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(Busy.make()))))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/two-methods-that-make-one-call-too-deep-are-each-judged-at-their-own-argument-split.maxon:90:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: two-methods-that-make-one-call-too-deep-are-judged-alike-in-either-order -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the two calls of the message the other way around: the refusal is the same.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Quiet implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return 3
	end 'tap'
end 'Quiet'

export function work(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'work'

export type Gen uses T where T implements Droppable, T implements Tap
	var held as T

	export static function one(consumes x T) returns Tag
		return work(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	end 'one'

	export static function two(consumes x T) returns Tag
		return work(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	end 'two'
end 'Gen'

export service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = Gen.two(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Busy.make()))))))))))))))))))
		self.got = Gen.one(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Quiet.make()))))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/two-methods-that-make-one-call-too-deep-are-judged-alike-in-either-order.maxon:88:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: two-methods-that-make-one-call-too-deep-are-judged-alike-in-either-order-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with `work` in another module.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export function work(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'work'

// --- file: main.maxon
export service Peer
	var n as lib.Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns lib.Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns lib.Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Busy implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Quiet implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return 3
	end 'tap'
end 'Quiet'

export type Gen uses T where T implements Droppable, T implements lib.Tap
	var held as T

	export static function one(consumes x T) returns lib.Tag
		return lib.work(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))))
	end 'one'

	export static function two(consumes x T) returns lib.Tag
		return lib.work(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))))
	end 'two'
end 'Gen'

export service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = Gen.two(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(Busy.make()))))))))))))))))))
		self.got = Gen.one(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(Quiet.make()))))))))))))))))))
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/two-methods-that-make-one-call-too-deep-are-judged-alike-in-either-order-split.maxon:90:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
`handle` meets a requirement that may not wait, and calls the two methods as the message above does.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Quiet implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return 3
	end 'tap'
end 'Quiet'

export function work(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'work'

export type Gen uses T where T implements Droppable, T implements Tap
	var held as T

	export static function one(consumes x T) returns Tag
		return work(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	end 'one'

	export static function two(consumes x T) returns Tag
		return work(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	end 'two'
end 'Gen'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export type Keeper implements Route
	var item as Tag

	export static function make(item Tag) returns Self
		return Self{item: item}
	end 'make'

	export function handle(request Tag) returns Tag
		if request == 1 then return Gen.one(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Quiet.make()))))))))))))))))))
		return Gen.two(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Busy.make()))))))))))))))))))
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("{Keeper.make(1).handle(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep.maxon:18:25: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Peer.value', which names no policy, so 'Peer' must say what happens to that work when it falls behind. Put one of these on the line above 'export function value' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
error E3210: specs/waits-past-nested-calls/a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep.maxon:92:2: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with `work` in another module.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export function work(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'work'

// --- file: main.maxon
export service Peer
	var n as lib.Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns lib.Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns lib.Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Busy implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Quiet implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return 3
	end 'tap'
end 'Quiet'

export type Gen uses T where T implements Droppable, T implements lib.Tap
	var held as T

	export static function one(consumes x T) returns lib.Tag
		return lib.work(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))))
	end 'one'

	export static function two(consumes x T) returns lib.Tag
		return lib.work(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))))
	end 'two'
end 'Gen'

export interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

export type Keeper implements Route
	var item as lib.Tag

	export static function make(item lib.Tag) returns Self
		return Self{item: item}
	end 'make'

	export function handle(request lib.Tag) returns lib.Tag
		if request == 1 then return Gen.one(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(Quiet.make()))))))))))))))))))
		return Gen.two(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(Busy.make()))))))))))))))))))
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("{Keeper.make(1).handle(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep-split.maxon:42:25: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Peer.value', which names no policy, so 'Peer' must say what happens to that work when it falls behind. Put one of these on the line above 'export function value' (or your own, '@policy YourType', a type that implements 'OverloadPolicy'):
  @policy Keep         every message is handled; the source waits (clients wait, the kernel's buffers fill)
  @policy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  @policy DropNewest   a new message is thrown away and counted; for telemetry
  @policy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  @policy Latest       only the newest message is kept; an older undelivered one is replaced
error E3210: specs/waits-past-nested-calls/a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep-split.maxon:94:2: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls); take the reply in another message, or leave the wait out of the method
```

<!-- test: defaults-that-make-one-call-too-deep-are-each-judged-at-their-own-argument -->
<!-- unsupported-targets: wasm32-wasi -->
`a` and `b` of `Two` have the same default, which calls a function too deep whose own default waits for a reply at `Busy` alone. The message leaves out the argument of both.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Quiet implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return 3
	end 'tap'
end 'Quiet'

export type Probe uses U where U implements Tap, U implements Droppable
	export var k as Tag
	typealias Us = Array with U
	export static function run() returns Tag
		let items = Us.create(0)
		for x in items 'e'
			return x.tap()
		end 'e'
		return 0
	end 'run'
end 'Probe'

export typealias DeepT = Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with Tag))))))))))))))))

export type Third uses A, B where B implements Tap, B implements Droppable
	export var k as Tag
	typealias P = Probe with B
	export static function c(n Tag, m Tag = P.run()) returns Tag
		return m
	end 'c'
end 'Third'

export type Two uses A, B where B implements Tap, B implements Droppable
	export var k as Tag
	typealias T3 = Third with (DeepT, B)
	export static function a(n Tag, m Tag = T3.c(1)) returns Tag
		return m
	end 'a'
	export static function b(n Tag, m Tag = T3.c(1)) returns Tag
		return m
	end 'b'
end 'Two'

export typealias QTwo = Two with (DeepT, Quiet)

export typealias BTwo = Two with (DeepT, Busy)

export service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = QTwo.a(1)
		self.got = BTwo.b(1)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/defaults-that-make-one-call-too-deep-are-each-judged-at-their-own-argument.maxon:109:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: defaults-that-make-one-call-too-deep-are-each-judged-at-their-own-argument-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the types of the calls in another module.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Quiet implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return 3
	end 'tap'
end 'Quiet'

export type Probe uses U where U implements Tap, U implements Droppable
	export var k as Tag
	typealias Us = Array with U
	export static function run() returns Tag
		let items = Us.create(0)
		for x in items 'e'
			return x.tap()
		end 'e'
		return 0
	end 'run'
end 'Probe'

export typealias DeepT = Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with (Wrap with Tag))))))))))))))))

export type Third uses A, B where B implements Tap, B implements Droppable
	export var k as Tag
	typealias P = Probe with B
	export static function c(n Tag, m Tag = P.run()) returns Tag
		return m
	end 'c'
end 'Third'

export type Two uses A, B where B implements Tap, B implements Droppable
	export var k as Tag
	typealias T3 = Third with (DeepT, B)
	export static function a(n Tag, m Tag = T3.c(1)) returns Tag
		return m
	end 'a'
	export static function b(n Tag, m Tag = T3.c(1)) returns Tag
		return m
	end 'b'
end 'Two'

export typealias QTwo = Two with (DeepT, Quiet)

// --- file: main.maxon
export service Peer
	var n as lib.Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns lib.Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns lib.Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Busy implements lib.Tap
	var n as lib.Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns lib.Tag
		return awaits()
	end 'tap'
end 'Busy'

export typealias BTwo = lib.Two with (lib.DeepT, Busy)

export service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.QTwo.a(1)
		self.got = BTwo.b(1)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/defaults-that-make-one-call-too-deep-are-each-judged-at-their-own-argument-split.maxon:111:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-loops-source-past-a-call-nested-too-deep-waits -->
<!-- unsupported-targets: wasm32-wasi -->
The loop of `inner` asks its source for the iterator, and that method calls the one of the value the source holds, which awaits a reply.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Cur
	var n as Tag
	export static function make(n Tag) returns Self
		return Self{n: n}
	end 'make'
	export function current() returns Tag
		return self.n
	end 'current'
	export function advance(mutates self) throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'Cur'

export type Bag uses T where T implements Droppable, T implements Tap, T implements Copyable
	var left as T
	var n as Tag
	export static function make(consumes x T) returns Self
		return Self{left: x, n: 1}
	end 'make'
	export function createIterator() returns Cur throws IterationError
		return Cur.make(self.left.tap())
	end 'createIterator'
end 'Bag'

export function inner(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap, T implements Copyable
	var s = 0 as Tag
	for i in Bag.make(x) 'e'
		s = i
	end 'e'
	return s
end 'inner'

export function entry(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap, T implements Copyable
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'entry'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(Busy.make())
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-loops-source-past-a-call-nested-too-deep-waits.maxon:96:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-loops-source-past-a-call-nested-too-deep-waits-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Cur
	var n as Tag
	export static function make(n Tag) returns Self
		return Self{n: n}
	end 'make'
	export function current() returns Tag
		return self.n
	end 'current'
	export function advance(mutates self) throws IterationError
		throw IterationError.exhausted
	end 'advance'
end 'Cur'

export type Bag uses T where T implements Droppable, T implements Tap, T implements Copyable
	var left as T
	var n as Tag
	export static function make(consumes x T) returns Self
		return Self{left: x, n: 1}
	end 'make'
	export function createIterator() returns Cur throws IterationError
		return Cur.make(self.left.tap())
	end 'createIterator'
end 'Bag'

export function inner(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap, T implements Copyable
	var s = 0 as Tag
	for i in Bag.make(x) 'e'
		s = i
	end 'e'
	return s
end 'inner'

export function entry(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap, T implements Copyable
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'entry'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.entry(lib.Busy.make())
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-loops-source-past-a-call-nested-too-deep-waits-split.maxon:98:2: the message 'ask' may wait on another party while holding its own service: it calls 'Busy.tap', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-closure-given-to-a-sort-past-a-call-nested-too-deep-waits -->
<!-- unsupported-targets: wasm32-wasi -->
Past the call nested too deep, the closure that orders the array calls the method of `y`, whose type nests nothing.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export function inner(consumes x T, y U) uses T, U returns Tag where T implements Droppable, U implements Tap
	var ks = [3 as Tag, 2, 1]
	ks.sortBy(function(a Tag, b Tag) gives a.compare(b) if y.tap() == 1 else b.compare(a))
	return 1
end 'inner'

export function entry(consumes x T, y U) uses T, U returns Tag where T implements Droppable, U implements Tap
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), y: y)
end 'entry'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(1 as Tag, y: Busy.make())
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-closure-given-to-a-sort-past-a-call-nested-too-deep-waits.maxon:70:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-closure-given-to-a-sort-past-a-call-nested-too-deep-waits-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export function inner(consumes x T, y U) uses T, U returns Tag where T implements Droppable, U implements Tap
	var ks = [3 as Tag, 2, 1]
	ks.sortBy(function(a Tag, b Tag) gives a.compare(b) if y.tap() == 1 else b.compare(a))
	return 1
end 'inner'

export function entry(consumes x T, y U) uses T, U returns Tag where T implements Droppable, U implements Tap
	return inner(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), y: y)
end 'entry'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.entry(1 as lib.Tag, y: lib.Busy.make())
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-closure-given-to-a-sort-past-a-call-nested-too-deep-waits-split.maxon:72:2: the message 'ask' may wait on another party while holding its own service: it calls 'Busy.tap', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-close-past-a-call-nested-too-deep-waits -->
<!-- unsupported-targets: wasm32-wasi -->
`entry` holds a `Sock` too deep for an instance of its methods, and `close` awaits a reply.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Sock is noncopyable uses T where T implements Droppable, T implements Tap
	var inner as T
	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
	export function close(destructs self)
		_ = self.inner.tap()
	end 'close'
end 'Sock'

export function entry(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	let s = Sock.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	s.close()
	return 1
end 'entry'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(Busy.make())
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-close-past-a-call-nested-too-deep-waits.maxon:76:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-close-past-a-call-nested-too-deep-waits-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Sock is noncopyable uses T where T implements Droppable, T implements Tap
	var inner as T
	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
	export function close(destructs self)
		_ = self.inner.tap()
	end 'close'
end 'Sock'

export function entry(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	let s = Sock.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	s.close()
	return 1
end 'entry'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.entry(lib.Busy.make())
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-close-past-a-call-nested-too-deep-waits-split.maxon:78:2: the message 'ask' may wait on another party while holding its own service: it calls 'Busy.tap', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-that-a-cycle-carries-from-one-type-parameter-to-another-is-the-messages -->
<!-- unsupported-targets: wasm32-wasi -->
`a` calls itself with its arguments moved around and one of them wrapped, so the value whose method awaits a reply reaches `z` in the second call.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Quiet implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return 3
	end 'tap'
end 'Quiet'

export function a(consumes x T, consumes y U, consumes z V, n Tag) uses T, U, V returns Tag where T implements Droppable, U implements Droppable, V implements Droppable, T implements Tap, U implements Tap, V implements Tap
	if n == 0 then return z.tap()
	return a(y, y: Wrap.make(z), z: x, n: (n - 1) as Tag)
end 'a'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = a(Quiet.make(), y: Busy.make(), z: Quiet.make(), n: 3)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-that-a-cycle-carries-from-one-type-parameter-to-another-is-the-messages.maxon:77:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-that-a-cycle-carries-from-one-type-parameter-to-another-is-the-messages-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export type Quiet implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return 3
	end 'tap'
end 'Quiet'

export function a(consumes x T, consumes y U, consumes z V, n Tag) uses T, U, V returns Tag where T implements Droppable, U implements Droppable, V implements Droppable, T implements Tap, U implements Tap, V implements Tap
	if n == 0 then return z.tap()
	return a(y, y: Wrap.make(z), z: x, n: (n - 1) as Tag)
end 'a'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.a(lib.Quiet.make(), y: lib.Busy.make(), z: lib.Quiet.make(), n: 3)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-wait-that-a-cycle-carries-from-one-type-parameter-to-another-is-the-messages-split.maxon:79:2: the message 'ask' may wait on another party while holding its own service: it calls 'Busy.tap', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-fields-default-past-a-call-nested-too-deep-waits -->
<!-- unsupported-targets: wasm32-wasi -->
`make` of a `Hold` nested too deep leaves out `n`, whose default awaits a reply.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Hold uses T
	export var inner as T
	export var n = awaits() as Tag
	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Hold'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return Hold.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x)))))))))))))))))).n
end 'entry'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(1 as Tag)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-fields-default-past-a-call-nested-too-deep-waits.maxon:60:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-fields-default-past-a-call-nested-too-deep-waits-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Hold uses T
	export var inner as T
	export var n = awaits() as Tag
	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Hold'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return Hold.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x)))))))))))))))))).n
end 'entry'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.entry(1 as lib.Tag)
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-fields-default-past-a-call-nested-too-deep-waits-split.maxon:62:2: the message 'ask' may wait on another party while holding its own service: it calls 'entry', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-closure-made-by-the-caller-and-run-past-a-call-nested-too-deep-waits -->
<!-- unsupported-targets: wasm32-wasi -->
`apply` is called too deep and runs the closure of `entry`, which calls the method of a type parameter of `entry`.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export typealias Fn = function() returns Tag

export function apply(consumes x T, f Fn) uses T returns Tag where T implements Droppable
	return f()
end 'apply'

export function entry(consumes x T, y T) uses T returns Tag where T implements Droppable, T implements Tap
	return apply(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), f: function() gives y.tap())
end 'entry'

service Asker
	var got as Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns Tag
		self.got = entry(Busy.make(), y: Busy.make())
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-closure-made-by-the-caller-and-run-past-a-call-nested-too-deep-waits.maxon:70:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-closure-made-by-the-caller-and-run-past-a-call-nested-too-deep-waits-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.shutdown()
	return n
end 'awaits'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

extension Wrap implements Tap where T implements Tap
	export function tap() returns Tag
		return self.inner.tap()
	end 'tap'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Busy implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return awaits()
	end 'tap'
end 'Busy'

export typealias Fn = function() returns Tag

export function apply(consumes x T, f Fn) uses T returns Tag where T implements Droppable
	return f()
end 'apply'

export function entry(consumes x T, y T) uses T returns Tag where T implements Droppable, T implements Tap
	return apply(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), f: function() gives y.tap())
end 'entry'

// --- file: main.maxon
service Asker
	var got as lib.Tag

	static function create() returns Self
		return Self{got: 0}
	end 'create'

	export function ask(mutates self) returns lib.Tag
		self.got = lib.entry(lib.Busy.make(), y: lib.Busy.make())
		return self.got
	end 'ask'
end 'Asker'

function main() returns ExitCode
	let asker = spawn Asker.create()
	print("{try await asker.ask() otherwise 0}\n")
	asker.shutdown()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-closure-made-by-the-caller-and-run-past-a-call-nested-too-deep-waits-split.maxon:72:2: the message 'ask' may wait on another party while holding its own service: it calls 'Busy.tap', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```
