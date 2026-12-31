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
(`E3957`), whatever each calls. These rules take a function called by what it does at its own type parameters, however deep the type
arguments nest: a wait or a send that it reaches past the depth is refused, and the depth is reported only where the check refused
nothing else. The error names the depth where a call is written with type arguments that deep. That holds
whether or not the message or the method has type parameters of its own, and whether or not anything makes its type, sends it or
calls it, or the call that nests too deep ever runs, as it does for a wait within that depth. The answer is the same however the
program is split into modules, since a function of another module is judged by what the check of that module published of it, at
its own type parameters too. Each program here is written in one module and split.

## Tests

<!-- test: a-wait-past-a-call-nested-too-deep-is-the-messages -->
<!-- unsupported-targets: wasm32-wasi -->
`entry` at the type `ask` gives it calls `park` at one that nests too deep for an instance of it to be made. `park` awaits a reply whatever type it is given, so the message is refused for the wait (E3221), and not for the depth (E3906).

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Log has stopPolicy Drain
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
	log.stop()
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

service Child has stopPolicy Drain
	var id as Tag

	static function create(id Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup has stopPolicy Drain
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
	sup.stop()
	child.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-send-past-a-call-nested-too-deep-is-a-first-hop.maxon:55:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'sends' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-send-past-a-call-nested-too-deep-is-a-first-hop-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules, which names the call of the function that makes the send.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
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
service Child has stopPolicy Drain
	var id as lib.Tag

	static function create(id lib.Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup has stopPolicy Drain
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
	sup.stop()
	child.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-send-past-a-call-nested-too-deep-is-a-first-hop-split.maxon:57:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'entry' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: methods-that-share-a-type-parameter-are-each-judged-at-what-their-calls-give-it -->
<!-- unsupported-targets: wasm32-wasi -->
`first` and `second` of `Box` are both called too deep, `first` at a type whose method waits for nothing and `second` at one whose method awaits a reply. `second` calls no method, so nothing waits, and the depth is what the program is refused for.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3906: specs/waits-past-nested-calls/methods-that-share-a-type-parameter-are-each-judged-at-what-their-calls-give-it.maxon:58:20: 'Box.first' is called at type arguments that nest more than 16 levels deep, and no instance of a generic is made that deep; where a generic calls itself with a larger type each time, pass the same type argument on or end the recursion, and otherwise nest the type less deeply
```

<!-- test: methods-that-share-a-type-parameter-are-each-judged-at-what-their-calls-give-it-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3906: lib/specs/waits-past-nested-calls/methods-that-share-a-type-parameter-are-each-judged-at-what-their-calls-give-it-split.maxon:59:20: 'Box.first' is called at type arguments that nest more than 16 levels deep, and no instance of a generic is made that deep; where a generic calls itself with a larger type each time, pass the same type argument on or end the recursion, and otherwise nest the type less deeply
```

<!-- test: a-send-that-an-argument-given-past-a-call-nested-too-deep-brings-is-a-first-hop -->
<!-- unsupported-targets: wasm32-wasi -->
The one send is that of `Sendy`'s method, which `entry` reaches only by the type that its own call, nested too deep, gives it.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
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

service Child has stopPolicy Drain
	var id as Tag

	static function create(id Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup has stopPolicy Drain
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
	sup.stop()
	child.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-send-that-an-argument-given-past-a-call-nested-too-deep-brings-is-a-first-hop.maxon:91:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'sends' makes past a call of 'entry' at type arguments that nest more than 16 levels deep), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-send-that-an-argument-given-past-a-call-nested-too-deep-brings-is-a-first-hop-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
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
service Child has stopPolicy Drain
	var id as lib.Tag

	static function create(id lib.Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup has stopPolicy Drain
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
	sup.stop()
	child.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-send-that-an-argument-given-past-a-call-nested-too-deep-brings-is-a-first-hop-split.maxon:93:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'entry' makes past a call at type arguments that nest more than 16 levels deep), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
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
error E3210: specs/waits-past-nested-calls/a-requirements-method-waits-past-a-call-nested-too-deep.maxon:29:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'idles', which it calls); take the reply in another message, or leave the wait out of the method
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
error E3210: specs/waits-past-nested-calls/a-requirements-method-waits-past-a-call-nested-too-deep-split.maxon:31:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it calls 'entry', which may wait on another party or call what the check cannot see); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-requirements-method-sends-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
A method that meets a requirement of an interface that requires service sends, past a call nested too deep, a kind that names no policy.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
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
error E3957: specs/waits-past-nested-calls/a-requirements-method-sends-past-a-call-nested-too-deep.maxon:55:11: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-requirements-method-sends-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules: the conformance is refused where it is declared. The call that nests too deep stands in the module of
the method, which has no other fault, and a depth is refused only of a program that the check found clean.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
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
error E3957: specs/waits-past-nested-calls/a-requirements-method-sends-past-a-call-nested-too-deep-split.maxon:57:11: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-program-refused-for-its-depth-alone-is-refused-at-one-call -->
<!-- unsupported-targets: wasm32-wasi -->
Two calls nest too deep, one in `near`, which `entry` calls first, and one in `entry` after it: what a call reaches is followed before the next call, so the one in `near` is refused. Nothing waits past either.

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

service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3906: specs/waits-past-nested-calls/a-program-refused-for-its-depth-alone-is-refused-at-one-call.maxon:18:13: 'last' is called at type arguments that nest more than 16 levels deep, and no instance of a generic is made that deep; where a generic calls itself with a larger type each time, pass the same type argument on or end the recursion, and otherwise nest the type less deeply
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
service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3906: lib/specs/waits-past-nested-calls/a-program-refused-for-its-depth-alone-is-refused-at-one-call-split.maxon:19:13: 'last' is called at type arguments that nest more than 16 levels deep, and no instance of a generic is made that deep; where a generic calls itself with a larger type each time, pass the same type argument on or end the recursion, and otherwise nest the type less deeply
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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

export service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/two-methods-that-make-one-call-too-deep-are-each-judged-at-their-own-argument.maxon:88:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'Gen.two' at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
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
export service Peer has stopPolicy Drain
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
	peer.stop()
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

export service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/two-methods-that-make-one-call-too-deep-are-each-judged-at-their-own-argument-split.maxon:90:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'Gen.two' at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: two-methods-that-make-one-call-too-deep-are-judged-alike-in-either-order -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the two calls of the message the other way around: the refusal is the same.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

export service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/two-methods-that-make-one-call-too-deep-are-judged-alike-in-either-order.maxon:88:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'Gen.two' at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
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
export service Peer has stopPolicy Drain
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
	peer.stop()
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

export service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/two-methods-that-make-one-call-too-deep-are-judged-alike-in-either-order-split.maxon:90:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'Gen.two' at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
`handle` meets a requirement that may not wait, and calls the two methods as the message above does.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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
error E3210: specs/waits-past-nested-calls/a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep.maxon:85:13: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'Gen.two' at type arguments that nest more than 16 levels deep); take the reply in another message, or leave the wait out of the method
error E3957: specs/waits-past-nested-calls/a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep.maxon:85:13: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Peer.value', in a send that 'awaits' makes past a call of 'Gen.two' at type arguments that nest more than 16 levels deep, which names no policy, so 'Peer' must say what happens to that work when it falls behind. Put one of these on the header of 'export function value' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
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
export service Peer has stopPolicy Drain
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
	peer.stop()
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
error E3210: specs/waits-past-nested-calls/a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep-split.maxon:87:13: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'Gen.two' at type arguments that nest more than 16 levels deep); take the reply in another message, or leave the wait out of the method
error E3957: specs/waits-past-nested-calls/a-requirements-method-is-judged-at-each-method-that-makes-one-call-too-deep-split.maxon:87:13: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Peer.value', in a send that 'awaits' makes past a call of 'Gen.two' at type arguments that nest more than 16 levels deep, which names no policy, so 'Peer' must say what happens to that work when it falls behind. Put one of these on the header of 'export function value' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: defaults-that-make-one-call-too-deep-are-each-judged-at-their-own-argument -->
<!-- unsupported-targets: wasm32-wasi -->
`a` and `b` of `Two` have the same default, which calls a function too deep whose own default waits for a reply at `Busy` alone. The message leaves out the argument of both.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

export service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/defaults-that-make-one-call-too-deep-are-each-judged-at-their-own-argument.maxon:109:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'Two.b' at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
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
export service Peer has stopPolicy Drain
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
	peer.stop()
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

export service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/defaults-that-make-one-call-too-deep-are-each-judged-at-their-own-argument-split.maxon:111:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'Two.b' at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-loops-source-past-a-call-nested-too-deep-waits -->
<!-- unsupported-targets: wasm32-wasi -->
The loop of `inner` asks its source for the iterator, and that method calls the one of the value the source holds, which awaits a reply.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-loops-source-past-a-call-nested-too-deep-waits.maxon:96:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'inner' at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-loops-source-past-a-call-nested-too-deep-waits-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-loops-source-past-a-call-nested-too-deep-waits-split.maxon:98:2: the message 'ask' may wait on another party while holding its own service: it calls 'Busy.tap', which may wait on another party or call what the check cannot see, past a call at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-closure-given-to-a-sort-past-a-call-nested-too-deep-waits -->
<!-- unsupported-targets: wasm32-wasi -->
Past the call nested too deep, the closure that orders the array calls the method of `y`, whose type nests nothing.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-closure-given-to-a-sort-past-a-call-nested-too-deep-waits.maxon:70:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'inner' at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-closure-given-to-a-sort-past-a-call-nested-too-deep-waits-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-closure-given-to-a-sort-past-a-call-nested-too-deep-waits-split.maxon:72:2: the message 'ask' may wait on another party while holding its own service: it calls 'Busy.tap', which may wait on another party or call what the check cannot see, past a call at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-close-past-a-call-nested-too-deep-waits -->
<!-- unsupported-targets: wasm32-wasi -->
`entry` holds a `Sock` too deep for an instance of its methods, and `close` awaits a reply.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-close-past-a-call-nested-too-deep-waits.maxon:76:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-close-past-a-call-nested-too-deep-waits-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-close-past-a-call-nested-too-deep-waits-split.maxon:78:2: the message 'ask' may wait on another party while holding its own service: it calls 'Busy.tap', which may wait on another party or call what the check cannot see, past a call at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-wait-that-a-cycle-carries-from-one-type-parameter-to-another-is-the-messages -->
<!-- unsupported-targets: wasm32-wasi -->
`a` calls itself with its arguments moved around and one of them wrapped, so the value whose method awaits a reply reaches `z` in the second call.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-fields-default-past-a-call-nested-too-deep-waits.maxon:60:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls, past a call of 'Hold.make' at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-fields-default-past-a-call-nested-too-deep-waits-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in two modules.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-fields-default-past-a-call-nested-too-deep-waits-split.maxon:62:2: the message 'ask' may wait on another party while holding its own service: it calls 'entry', which may wait on another party or call what the check cannot see, past a call at type arguments that nest more than 16 levels deep; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-closure-made-by-the-caller-and-run-past-a-call-nested-too-deep-waits -->
<!-- unsupported-targets: wasm32-wasi -->
`apply` is called too deep and runs the closure of `entry`, which calls the method of a type parameter of `entry`.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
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
	peer.stop()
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

service Asker has stopPolicy Drain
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
	asker.stop()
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

export service Peer has stopPolicy Drain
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
	peer.stop()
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
service Asker has stopPolicy Drain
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
	asker.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-closure-made-by-the-caller-and-run-past-a-call-nested-too-deep-waits-split.maxon:72:2: the message 'ask' may wait on another party while holding its own service: it calls 'Busy.tap', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-that-nothing-sends-waits-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
`Holder` is spawned and nothing sends it `ask`, so no instance of `ask` is made and none is refused for its depth. The rule is on what the message calls, as it is where the wait lies within the depth.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

service Holder uses T has stopPolicy Drain
	var n as Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns Tag
		return 7
	end 'other'

	export function ask(request Tag) returns Tag
		return entry(self.n)
	end 'ask'
end 'Holder'

typealias TagHolder = Holder with Tag

function main() returns ExitCode
	let holder = spawn TagHolder.create()
	print("{try await holder.other() otherwise 0}\n")
	holder.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-that-nothing-sends-waits-past-a-call-nested-too-deep.maxon:54:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-that-nothing-sends-waits-past-a-call-nested-too-deep-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(x))
end 'entry'

service Holder uses T has stopPolicy Drain
	var n as Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns Tag
		return 7
	end 'other'

	export function ask(request Tag) returns Tag
		return entry(self.n)
	end 'ask'
end 'Holder'

typealias TagHolder = Holder with Tag

function main() returns ExitCode
	let holder = spawn TagHolder.create()
	print("{try await holder.other() otherwise 0}\n")
	holder.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-that-nothing-sends-waits-past-a-call-nested-too-deep-within.maxon:54:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-that-nothing-sends-waits-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

service Holder uses T has stopPolicy Drain
	var n as lib.Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns lib.Tag
		return 7
	end 'other'

	export function ask(request lib.Tag) returns lib.Tag
		return entry(self.n)
	end 'ask'
end 'Holder'

typealias TagHolder = Holder with lib.Tag

function main() returns ExitCode
	let holder = spawn TagHolder.create()
	print("{try await holder.other() otherwise 0}\n")
	holder.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-that-nothing-sends-waits-past-a-call-nested-too-deep-split.maxon:56:2: the message 'ask' may wait on another party while holding its own service: it calls 'settle', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-waits-past-a-call-nested-too-deep-after-every-arm-returns -->
<!-- unsupported-targets: wasm32-wasi -->
`ask` is sent, and its call of `entry` stands after an `if` whose arms all return, so no instance of `entry` is made. A call that never runs counts all the same, as it does where the wait lies within the depth.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

service Holder uses T has stopPolicy Drain
	var n as Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns Tag
		return 7
	end 'other'

	export function ask(request Tag) returns Tag
		if request > 5 'big'
			return 5
		end 'big' else 'small'
			return request
		end 'small'
		return entry(self.n)
	end 'ask'
end 'Holder'

typealias TagHolder = Holder with Tag

function main() returns ExitCode
	let holder = spawn TagHolder.create()
	print("{try await holder.ask(2) otherwise 0}\n")
	holder.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-waits-past-a-call-nested-too-deep-after-every-arm-returns.maxon:54:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-waits-past-a-call-nested-too-deep-after-every-arm-returns-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(x))
end 'entry'

service Holder uses T has stopPolicy Drain
	var n as Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns Tag
		return 7
	end 'other'

	export function ask(request Tag) returns Tag
		if request > 5 'big'
			return 5
		end 'big' else 'small'
			return request
		end 'small'
		return entry(self.n)
	end 'ask'
end 'Holder'

typealias TagHolder = Holder with Tag

function main() returns ExitCode
	let holder = spawn TagHolder.create()
	print("{try await holder.ask(2) otherwise 0}\n")
	holder.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-waits-past-a-call-nested-too-deep-after-every-arm-returns-within.maxon:54:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-waits-past-a-call-nested-too-deep-after-every-arm-returns-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

service Holder uses T has stopPolicy Drain
	var n as lib.Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns lib.Tag
		return 7
	end 'other'

	export function ask(request lib.Tag) returns lib.Tag
		if request > 5 'big'
			return 5
		end 'big' else 'small'
			return request
		end 'small'
		return entry(self.n)
	end 'ask'
end 'Holder'

typealias TagHolder = Holder with lib.Tag

function main() returns ExitCode
	let holder = spawn TagHolder.create()
	print("{try await holder.ask(2) otherwise 0}\n")
	holder.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-waits-past-a-call-nested-too-deep-after-every-arm-returns-split.maxon:56:2: the message 'ask' may wait on another party while holding its own service: it calls 'settle', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-that-is-sent-waits-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
`ask` is sent, so its instance would need a call nested too deep (E3906). It is refused for its wait first.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

service Holder uses T has stopPolicy Drain
	var n as Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns Tag
		return 7
	end 'other'

	export function ask(request Tag) returns Tag
		return entry(self.n)
	end 'ask'
end 'Holder'

typealias TagHolder = Holder with Tag

function main() returns ExitCode
	let holder = spawn TagHolder.create()
	print("{try await holder.ask(2) otherwise 0}\n")
	holder.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-that-is-sent-waits-past-a-call-nested-too-deep.maxon:54:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-that-is-sent-waits-past-a-call-nested-too-deep-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(x))
end 'entry'

service Holder uses T has stopPolicy Drain
	var n as Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns Tag
		return 7
	end 'other'

	export function ask(request Tag) returns Tag
		return entry(self.n)
	end 'ask'
end 'Holder'

typealias TagHolder = Holder with Tag

function main() returns ExitCode
	let holder = spawn TagHolder.create()
	print("{try await holder.ask(2) otherwise 0}\n")
	holder.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-that-is-sent-waits-past-a-call-nested-too-deep-within.maxon:54:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-that-is-sent-waits-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

service Holder uses T has stopPolicy Drain
	var n as lib.Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns lib.Tag
		return 7
	end 'other'

	export function ask(request lib.Tag) returns lib.Tag
		return entry(self.n)
	end 'ask'
end 'Holder'

typealias TagHolder = Holder with lib.Tag

function main() returns ExitCode
	let holder = spawn TagHolder.create()
	print("{try await holder.ask(2) otherwise 0}\n")
	holder.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-that-is-sent-waits-past-a-call-nested-too-deep-split.maxon:56:2: the message 'ask' may wait on another party while holding its own service: it calls 'settle', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-types-requirement-that-nothing-calls-waits-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
`Keeper with Tag` is made and nothing calls its `handle`, which meets a requirement of an interface that requires service.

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return entry(request)
	end 'handle'
end 'Keeper'

typealias TagKeeper = Keeper with Tag

function main() returns ExitCode
	print("{TagKeeper.make(3).other()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-generic-types-requirement-that-nothing-calls-waits-past-a-call-nested-too-deep.maxon:33:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'idles', which it calls); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-generic-types-requirement-that-nothing-calls-waits-past-a-call-nested-too-deep-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(x))
end 'entry'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return entry(request)
	end 'handle'
end 'Keeper'

typealias TagKeeper = Keeper with Tag

function main() returns ExitCode
	print("{TagKeeper.make(3).other()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-generic-types-requirement-that-nothing-calls-waits-past-a-call-nested-too-deep-within.maxon:33:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'idles', which it calls); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-generic-types-requirement-that-nothing-calls-waits-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns lib.Tag
		return 7
	end 'other'

	function handle(request lib.Tag) returns lib.Tag
		return entry(request)
	end 'handle'
end 'Keeper'

typealias TagKeeper = Keeper with lib.Tag

function main() returns ExitCode
	print("{TagKeeper.make(3).other()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-generic-types-requirement-that-nothing-calls-waits-past-a-call-nested-too-deep-split.maxon:35:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it calls 'settle', which may wait on another party or call what the check cannot see); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-generic-types-requirement-waits-past-a-call-nested-too-deep-after-every-arm-returns -->
<!-- unsupported-targets: wasm32-wasi -->
`handle` is called, and its call of `entry` stands after an `if` whose arms all return.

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		if request > 5 'big'
			return 5
		end 'big' else 'small'
			return request
		end 'small'
		return entry(request)
	end 'handle'
end 'Keeper'

typealias TagKeeper = Keeper with Tag

function main() returns ExitCode
	print("{TagKeeper.make(3).handle(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-generic-types-requirement-waits-past-a-call-nested-too-deep-after-every-arm-returns.maxon:33:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'idles', which it calls); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-generic-types-requirement-waits-past-a-call-nested-too-deep-after-every-arm-returns-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(x))
end 'entry'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		if request > 5 'big'
			return 5
		end 'big' else 'small'
			return request
		end 'small'
		return entry(request)
	end 'handle'
end 'Keeper'

typealias TagKeeper = Keeper with Tag

function main() returns ExitCode
	print("{TagKeeper.make(3).handle(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-generic-types-requirement-waits-past-a-call-nested-too-deep-after-every-arm-returns-within.maxon:33:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'idles', which it calls); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-generic-types-requirement-waits-past-a-call-nested-too-deep-after-every-arm-returns-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns lib.Tag
		return 7
	end 'other'

	function handle(request lib.Tag) returns lib.Tag
		if request > 5 'big'
			return 5
		end 'big' else 'small'
			return request
		end 'small'
		return entry(request)
	end 'handle'
end 'Keeper'

typealias TagKeeper = Keeper with lib.Tag

function main() returns ExitCode
	print("{TagKeeper.make(3).handle(2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-generic-types-requirement-waits-past-a-call-nested-too-deep-after-every-arm-returns-split.maxon:35:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it calls 'settle', which may wait on another party or call what the check cannot see); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-generic-type-that-nothing-makes-waits-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
Nothing makes a `Keeper`. The conformance is judged where it is declared.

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return entry(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-generic-type-that-nothing-makes-waits-past-a-call-nested-too-deep.maxon:33:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'idles', which it calls); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-generic-type-that-nothing-makes-waits-past-a-call-nested-too-deep-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(x))
end 'entry'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return entry(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-generic-type-that-nothing-makes-waits-past-a-call-nested-too-deep-within.maxon:33:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'idles', which it calls); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-generic-type-that-nothing-makes-waits-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable
	return idles()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns lib.Tag
		return 7
	end 'other'

	function handle(request lib.Tag) returns lib.Tag
		return entry(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/waits-past-nested-calls/a-generic-type-that-nothing-makes-waits-past-a-call-nested-too-deep-split.maxon:35:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it and it may not wait on another party, which it does (it calls 'settle', which may wait on another party or call what the check cannot see); take the reply in another message, or leave the wait out of the method
```

<!-- test: a-generic-services-message-calls-its-type-parameters-method-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
Past the call nested too deep, `park` calls a method of what it is given: of the type parameter of `Holder`, through the `Wrap`s around it. The check cannot see that method.

```maxon
export typealias Tag = int(0 to 1000000)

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

service Holder uses T where T implements Droppable, T implements Tap has stopPolicy Drain
	var n as Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns Tag
		return self.n
	end 'other'

	export function ask(consumes v T) returns Tag
		return entry(v)
	end 'ask'
end 'Holder'

function main() returns ExitCode
	print("never spawned\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-calls-its-type-parameters-method-past-a-call-nested-too-deep.maxon:57:2: the message 'ask' may wait on another party while holding its own service: it calls what the check cannot see, in 'entry', which it calls: a function value, an interface that does not require service or a method of a type parameter, which may wait on another party; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-calls-its-type-parameters-method-past-a-call-nested-too-deep-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

```maxon
export typealias Tag = int(0 to 1000000)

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return settle(Wrap.make(x))
end 'entry'

service Holder uses T where T implements Droppable, T implements Tap has stopPolicy Drain
	var n as Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns Tag
		return self.n
	end 'other'

	export function ask(consumes v T) returns Tag
		return entry(v)
	end 'ask'
end 'Holder'

function main() returns ExitCode
	print("never spawned\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-calls-its-type-parameters-method-past-a-call-nested-too-deep-within.maxon:57:2: the message 'ask' may wait on another party while holding its own service: it calls what the check cannot see, in 'entry', which it calls: a function value, an interface that does not require service or a method of a type parameter, which may wait on another party; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-services-message-calls-its-type-parameters-method-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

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

export function settle(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return park(Wrap.make(Wrap.make(x)))
end 'settle'

export function park(consumes x T) uses T returns Tag where T implements Droppable, T implements Tap
	return x.tap()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable, T implements lib.Tap
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

service Holder uses T where T implements Droppable, T implements lib.Tap has stopPolicy Drain
	var n as lib.Tag

	static function create() returns Self
		return Self{n: 3}
	end 'create'

	export function other() returns lib.Tag
		return self.n
	end 'other'

	export function ask(consumes v T) returns lib.Tag
		return entry(v)
	end 'ask'
end 'Holder'

function main() returns ExitCode
	print("never spawned\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/a-generic-services-message-calls-its-type-parameters-method-past-a-call-nested-too-deep-split.maxon:59:2: the message 'ask' may wait on another party while holding its own service: it calls what the check cannot see, in 'entry', which it calls: a function value, an interface that does not require service or a method of a type parameter, which may wait on another party; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-types-requirement-sends-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
Past the call nested too deep, `handle` sends a kind that names no policy.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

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
	return sends()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return entry(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-generic-types-requirement-sends-past-a-call-nested-too-deep.maxon:47:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-generic-types-requirement-sends-past-a-call-nested-too-deep-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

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
	return sends()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(x))
end 'entry'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return entry(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-generic-types-requirement-sends-past-a-call-nested-too-deep-within.maxon:47:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-generic-types-requirement-sends-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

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
	return sends()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns lib.Tag
		return 7
	end 'other'

	function handle(request lib.Tag) returns lib.Tag
		return entry(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-generic-types-requirement-sends-past-a-call-nested-too-deep-split.maxon:49:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'settle' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-conformance-to-a-method-of-a-generic-type-that-sends-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
The conformance is declared apart from the method that sends, and is refused for what the method's module published of it.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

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
	return sends()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export type Keeper uses T
	export var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function handle(request Tag) returns Tag
		return entry(request)
	end 'handle'
end 'Keeper'

extension Keeper implements Route
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-conformance-to-a-method-of-a-generic-type-that-sends-past-a-call-nested-too-deep.maxon:59:11: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-conformance-to-a-method-of-a-generic-type-that-sends-past-a-call-nested-too-deep-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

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
	return sends()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(x))
end 'entry'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export type Keeper uses T
	export var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function handle(request Tag) returns Tag
		return entry(request)
	end 'handle'
end 'Keeper'

extension Keeper implements Route
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-conformance-to-a-method-of-a-generic-type-that-sends-past-a-call-nested-too-deep-within.maxon:59:11: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-conformance-to-a-method-of-a-generic-type-that-sends-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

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
	return sends()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export type Keeper uses T
	export var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function handle(request Tag) returns Tag
		return entry(request)
	end 'handle'
end 'Keeper'

// --- file: main.maxon
extension lib.Keeper implements lib.Route
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-conformance-to-a-method-of-a-generic-type-that-sends-past-a-call-nested-too-deep-split.maxon:61:11: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-posted-kind-of-a-generic-service-sends-past-a-call-nested-too-deep -->
<!-- unsupported-targets: wasm32-wasi -->
The runtime posts `childStopped`, whose send of a kind that names no policy lies past a call nested too deep that never runs.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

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
	return sends()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))
end 'entry'

service Child has stopPolicy Drain
	var id as Tag

	static function create(id Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup uses T has stopPolicy Drain
	var seen as Tag

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function watch(mutates self, child Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(1)))
	end 'watch'

	export function childStopped(mutates self, id Tag)
		if id > 5 'big'
			return
		end 'big' else 'small'
			return
		end 'small'
		self.seen = entry(id)
	end 'childStopped'
end 'Sup'

typealias TagSup = Sup with Tag

function main() returns ExitCode
	let sup = spawn TagSup.create()
	let child = spawn Child.create(1)
	try sup.watch(child.handle) otherwise ignore
	sup.stop()
	child.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-posted-kind-of-a-generic-service-sends-past-a-call-nested-too-deep.maxon:59:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'sends' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3229: specs/waits-past-nested-calls/a-posted-kind-of-a-generic-service-sends-past-a-call-nested-too-deep.maxon:68:3: unreachable code after the if 'big', whose every branch leaves
```

<!-- test: a-posted-kind-of-a-generic-service-sends-past-a-call-nested-too-deep-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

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
	return sends()
end 'park'

export function entry(consumes x T) uses T returns Tag where T implements Droppable
	return settle(Wrap.make(x))
end 'entry'

service Child has stopPolicy Drain
	var id as Tag

	static function create(id Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup uses T has stopPolicy Drain
	var seen as Tag

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function watch(mutates self, child Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(1)))
	end 'watch'

	export function childStopped(mutates self, id Tag)
		if id > 5 'big'
			return
		end 'big' else 'small'
			return
		end 'small'
		self.seen = entry(id)
	end 'childStopped'
end 'Sup'

typealias TagSup = Sup with Tag

function main() returns ExitCode
	let sup = spawn TagSup.create()
	let child = spawn Child.create(1)
	try sup.watch(child.handle) otherwise ignore
	sup.stop()
	child.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-posted-kind-of-a-generic-service-sends-past-a-call-nested-too-deep-within.maxon:59:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'sends' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3229: specs/waits-past-nested-calls/a-posted-kind-of-a-generic-service-sends-past-a-call-nested-too-deep-within.maxon:68:3: unreachable code after the if 'big', whose every branch leaves
```

<!-- test: a-posted-kind-of-a-generic-service-sends-past-a-call-nested-too-deep-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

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
	return sends()
end 'park'

// --- file: main.maxon
export function entry(consumes x T) uses T returns lib.Tag where T implements Droppable
	return lib.settle(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))
end 'entry'

service Child has stopPolicy Drain
	var id as lib.Tag

	static function create(id lib.Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

service Sup uses T has stopPolicy Drain
	var seen as lib.Tag

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function watch(mutates self, child Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(1)))
	end 'watch'

	export function childStopped(mutates self, id lib.Tag)
		if id > 5 'big'
			return
		end 'big' else 'small'
			return
		end 'small'
		self.seen = entry(id)
	end 'childStopped'
end 'Sup'

typealias TagSup = Sup with lib.Tag

function main() returns ExitCode
	let sup = spawn TagSup.create()
	let child = spawn Child.create(1)
	try sup.watch(child.handle) otherwise ignore
	sup.stop()
	child.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-posted-kind-of-a-generic-service-sends-past-a-call-nested-too-deep-split.maxon:61:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'settle' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3229: specs/waits-past-nested-calls/a-posted-kind-of-a-generic-service-sends-past-a-call-nested-too-deep-split.maxon:70:3: unreachable code after the if 'big', whose every branch leaves
```

<!-- test: every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots -->
<!-- unsupported-targets: wasm32-wasi -->
The factory, the finish and each message of `Holder` reach a wait, or a call the check cannot see, by one of the ways code can run past a call nested too deep.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function stepCall(consumes x T) uses T returns Tag where T implements Droppable
	return byCall(Wrap.make(Wrap.make(x)))
end 'stepCall'

export function byCall(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'byCall'

export function stepDefault(consumes x T) uses T returns Tag where T implements Droppable
	return byDefault(Wrap.make(Wrap.make(x)))
end 'stepDefault'

export function byDefault(consumes x T, n Tag = awaits()) uses T returns Tag where T implements Droppable
	return n
end 'byDefault'

export type Hold uses T
	export var inner as T
	export var n = awaits() as Tag

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Hold'

export function stepField(consumes x T) uses T returns Tag where T implements Droppable
	return byField(Wrap.make(Wrap.make(x)))
end 'stepField'

export function byField(consumes x T) uses T returns Tag where T implements Droppable
	return Hold.make(x).n
end 'byField'

export type Stamp
	export var n = awaits() as Tag

	export static let first = Self{}
end 'Stamp'

export function stepConstant(consumes x T) uses T returns Tag where T implements Droppable
	return byConstant(Wrap.make(Wrap.make(x)))
end 'stepConstant'

export function byConstant(consumes x T) uses T returns Tag where T implements Droppable
	return Stamp.first.n
end 'byConstant'

export function stepStart(consumes x T) uses T returns Tag where T implements Droppable
	return byStart(Wrap.make(Wrap.make(x)))
end 'stepStart'

export function byStart(consumes x T) uses T returns Tag where T implements Droppable
	let p = async awaits()
	return await p
end 'byStart'

export function stepAny(consumes x T) uses T returns Tag where T implements Droppable
	return byAny(Wrap.make(Wrap.make(x)))
end 'stepAny'

export function byAny(consumes x T) uses T returns Tag where T implements Droppable
	var ps = [async awaits()]
	let ready = ps.awaitAny()
	let done = try ps.remove(ready) otherwise panic("no promise")
	return await done
end 'byAny'

export enum Refusal
	full
end 'Refusal'

export service Late has stopPolicy Drain
	var n as Tag

	export static function create(n Tag) returns Self throws Refusal
		if n > 5 then throw Refusal.full
		return Self{n: n}
	end 'create'
end 'Late'

export function stepFactory(consumes x T) uses T returns Tag where T implements Droppable
	return byFactory(Wrap.make(Wrap.make(x)))
end 'stepFactory'

export function byFactory(consumes x T) uses T returns Tag where T implements Droppable
	let late = try spawn Late.create(1) otherwise return 0
	late.stop()
	return 1
end 'byFactory'

export type Cursor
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
end 'Cursor'

export type Bag uses T
	var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function createIterator() returns Cursor throws IterationError
		return Cursor.make(awaits())
	end 'createIterator'
end 'Bag'

export function stepLoop(consumes x T) uses T returns Tag where T implements Droppable
	return byLoop(Wrap.make(Wrap.make(x)))
end 'stepLoop'

export function byLoop(consumes x T) uses T returns Tag where T implements Droppable
	var last = 0 as Tag
	for i in Bag.make(x) 'each'
		last = i
	end 'each'
	return last
end 'byLoop'

export function stepClosure(consumes x T) uses T returns Tag where T implements Droppable
	return byClosure(Wrap.make(Wrap.make(x)))
end 'stepClosure'

export function byClosure(consumes x T) uses T returns Tag where T implements Droppable
	var ks = [3 as Tag, 2, 1]
	ks.sortBy(function(a Tag, b Tag) gives a.compare(b) if awaits() == 1 else b.compare(a))
	return 1
end 'byClosure'

export typealias Work = function() returns Tag

export type Job
	export var work as Work

	export static function make() returns Self
		return Self{work: function() gives 1}
	end 'make'
end 'Job'

export function stepValue(consumes x T) uses T returns Tag where T implements Droppable
	return byValue(Wrap.make(Wrap.make(x)))
end 'stepValue'

export function byValue(consumes x T) uses T returns Tag where T implements Droppable
	let job = Job.make()
	return job.work()
end 'byValue'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Calm implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return self.n
	end 'tap'
end 'Calm'

export function stepInterface(consumes x T) uses T returns Tag where T implements Droppable
	return byInterface(Wrap.make(Wrap.make(x)))
end 'stepInterface'

export function byInterface(consumes x T) uses T returns Tag where T implements Droppable
	let t = Calm.make() as Tap
	return t.tap()
end 'byInterface'

extension Wrap
	export function reads() returns Tag
		return awaits()
	end 'reads'
end 'Wrap'

export function stepExtension(consumes x T) uses T returns Tag where T implements Droppable
	return byExtension(Wrap.make(Wrap.make(x)))
end 'stepExtension'

export function byExtension(consumes x T) uses T returns Tag where T implements Droppable
	return Wrap.make(x).reads()
end 'byExtension'

export type Sock is noncopyable uses T where T implements Droppable
	var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'

	export function close(destructs self)
		_ = awaits()
	end 'close'
end 'Sock'

export function stepClose(consumes x T) uses T returns Tag where T implements Droppable
	return byClose(Wrap.make(Wrap.make(x)))
end 'stepClose'

export function byClose(consumes x T) uses T returns Tag where T implements Droppable
	let s = Sock.make(x)
	s.close()
	return 1
end 'byClose'

service Holder uses T implements Ends where T implements Droppable has stopPolicy Drain
	var n as Tag

	static function create(consumes v T) returns Self
		return Self{n: stepCall(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))}
	end 'create'

	export function other() returns Tag
		return self.n
	end 'other'

	export function callWaits(consumes v T) returns Tag
		return stepCall(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'callWaits'

	export function defaultWaits(consumes v T) returns Tag
		return stepDefault(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'defaultWaits'

	export function fieldWaits(consumes v T) returns Tag
		return stepField(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'fieldWaits'

	export function constantWaits(consumes v T) returns Tag
		return stepConstant(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'constantWaits'

	export function startWaits(consumes v T) returns Tag
		return stepStart(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'startWaits'

	export function anyWaits(consumes v T) returns Tag
		return stepAny(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'anyWaits'

	export function factoryWaits(consumes v T) returns Tag
		return stepFactory(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'factoryWaits'

	export function loopWaits(consumes v T) returns Tag
		return stepLoop(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'loopWaits'

	export function closureWaits(consumes v T) returns Tag
		return stepClosure(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'closureWaits'

	export function valueWaits(consumes v T) returns Tag
		return stepValue(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'valueWaits'

	export function interfaceWaits(consumes v T) returns Tag
		return stepInterface(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'interfaceWaits'

	export function extensionWaits(consumes v T) returns Tag
		return stepExtension(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'extensionWaits'

	export function closeWaits(consumes v T) returns Tag
		return stepClose(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(v))))))))))))))))
	end 'closeWaits'

	function finish(consumes self)
		_ = stepCall(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(self.n))))))))))))))))
	end 'finish'
end 'Holder'

function main() returns ExitCode
	print("never spawned\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:254:2: the factory 'create' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:262:2: the message 'callWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:266:2: the message 'defaultWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:270:2: the message 'fieldWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:274:2: the message 'constantWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:278:2: the message 'startWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:282:2: the message 'anyWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:286:2: the message 'factoryWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'byFactory', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:290:2: the message 'loopWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:294:2: the message 'closureWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:298:2: the message 'valueWaits' may wait on another party while holding its own service: it calls what the check cannot see, in 'byValue', which it calls: a function value, an interface that does not require service or a method of a type parameter, which may wait on another party; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:302:2: the message 'interfaceWaits' may wait on another party while holding its own service: it calls through the interface 'Tap', whose conformers the check cannot see, in 'byInterface', which it calls; declare the interface 'requires service' (after its 'extends' and 'where' clauses), which holds every method that meets its requirements to a message's rules, or send the request with this service's handle and handle the reply in another message
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:306:2: the message 'extensionWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:310:2: the message 'closeWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots.maxon:314:2: the finish 'finish' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the wait within the depth: the same verdict.

```maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function stepCall(consumes x T) uses T returns Tag where T implements Droppable
	return byCall(Wrap.make(Wrap.make(x)))
end 'stepCall'

export function byCall(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'byCall'

export function stepDefault(consumes x T) uses T returns Tag where T implements Droppable
	return byDefault(Wrap.make(Wrap.make(x)))
end 'stepDefault'

export function byDefault(consumes x T, n Tag = awaits()) uses T returns Tag where T implements Droppable
	return n
end 'byDefault'

export type Hold uses T
	export var inner as T
	export var n = awaits() as Tag

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Hold'

export function stepField(consumes x T) uses T returns Tag where T implements Droppable
	return byField(Wrap.make(Wrap.make(x)))
end 'stepField'

export function byField(consumes x T) uses T returns Tag where T implements Droppable
	return Hold.make(x).n
end 'byField'

export type Stamp
	export var n = awaits() as Tag

	export static let first = Self{}
end 'Stamp'

export function stepConstant(consumes x T) uses T returns Tag where T implements Droppable
	return byConstant(Wrap.make(Wrap.make(x)))
end 'stepConstant'

export function byConstant(consumes x T) uses T returns Tag where T implements Droppable
	return Stamp.first.n
end 'byConstant'

export function stepStart(consumes x T) uses T returns Tag where T implements Droppable
	return byStart(Wrap.make(Wrap.make(x)))
end 'stepStart'

export function byStart(consumes x T) uses T returns Tag where T implements Droppable
	let p = async awaits()
	return await p
end 'byStart'

export function stepAny(consumes x T) uses T returns Tag where T implements Droppable
	return byAny(Wrap.make(Wrap.make(x)))
end 'stepAny'

export function byAny(consumes x T) uses T returns Tag where T implements Droppable
	var ps = [async awaits()]
	let ready = ps.awaitAny()
	let done = try ps.remove(ready) otherwise panic("no promise")
	return await done
end 'byAny'

export enum Refusal
	full
end 'Refusal'

export service Late has stopPolicy Drain
	var n as Tag

	export static function create(n Tag) returns Self throws Refusal
		if n > 5 then throw Refusal.full
		return Self{n: n}
	end 'create'
end 'Late'

export function stepFactory(consumes x T) uses T returns Tag where T implements Droppable
	return byFactory(Wrap.make(Wrap.make(x)))
end 'stepFactory'

export function byFactory(consumes x T) uses T returns Tag where T implements Droppable
	let late = try spawn Late.create(1) otherwise return 0
	late.stop()
	return 1
end 'byFactory'

export type Cursor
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
end 'Cursor'

export type Bag uses T
	var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function createIterator() returns Cursor throws IterationError
		return Cursor.make(awaits())
	end 'createIterator'
end 'Bag'

export function stepLoop(consumes x T) uses T returns Tag where T implements Droppable
	return byLoop(Wrap.make(Wrap.make(x)))
end 'stepLoop'

export function byLoop(consumes x T) uses T returns Tag where T implements Droppable
	var last = 0 as Tag
	for i in Bag.make(x) 'each'
		last = i
	end 'each'
	return last
end 'byLoop'

export function stepClosure(consumes x T) uses T returns Tag where T implements Droppable
	return byClosure(Wrap.make(Wrap.make(x)))
end 'stepClosure'

export function byClosure(consumes x T) uses T returns Tag where T implements Droppable
	var ks = [3 as Tag, 2, 1]
	ks.sortBy(function(a Tag, b Tag) gives a.compare(b) if awaits() == 1 else b.compare(a))
	return 1
end 'byClosure'

export typealias Work = function() returns Tag

export type Job
	export var work as Work

	export static function make() returns Self
		return Self{work: function() gives 1}
	end 'make'
end 'Job'

export function stepValue(consumes x T) uses T returns Tag where T implements Droppable
	return byValue(Wrap.make(Wrap.make(x)))
end 'stepValue'

export function byValue(consumes x T) uses T returns Tag where T implements Droppable
	let job = Job.make()
	return job.work()
end 'byValue'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Calm implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return self.n
	end 'tap'
end 'Calm'

export function stepInterface(consumes x T) uses T returns Tag where T implements Droppable
	return byInterface(Wrap.make(Wrap.make(x)))
end 'stepInterface'

export function byInterface(consumes x T) uses T returns Tag where T implements Droppable
	let t = Calm.make() as Tap
	return t.tap()
end 'byInterface'

extension Wrap
	export function reads() returns Tag
		return awaits()
	end 'reads'
end 'Wrap'

export function stepExtension(consumes x T) uses T returns Tag where T implements Droppable
	return byExtension(Wrap.make(Wrap.make(x)))
end 'stepExtension'

export function byExtension(consumes x T) uses T returns Tag where T implements Droppable
	return Wrap.make(x).reads()
end 'byExtension'

export type Sock is noncopyable uses T where T implements Droppable
	var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'

	export function close(destructs self)
		_ = awaits()
	end 'close'
end 'Sock'

export function stepClose(consumes x T) uses T returns Tag where T implements Droppable
	return byClose(Wrap.make(Wrap.make(x)))
end 'stepClose'

export function byClose(consumes x T) uses T returns Tag where T implements Droppable
	let s = Sock.make(x)
	s.close()
	return 1
end 'byClose'

service Holder uses T implements Ends where T implements Droppable has stopPolicy Drain
	var n as Tag

	static function create(consumes v T) returns Self
		return Self{n: stepCall(Wrap.make(v))}
	end 'create'

	export function other() returns Tag
		return self.n
	end 'other'

	export function callWaits(consumes v T) returns Tag
		return stepCall(Wrap.make(v))
	end 'callWaits'

	export function defaultWaits(consumes v T) returns Tag
		return stepDefault(Wrap.make(v))
	end 'defaultWaits'

	export function fieldWaits(consumes v T) returns Tag
		return stepField(Wrap.make(v))
	end 'fieldWaits'

	export function constantWaits(consumes v T) returns Tag
		return stepConstant(Wrap.make(v))
	end 'constantWaits'

	export function startWaits(consumes v T) returns Tag
		return stepStart(Wrap.make(v))
	end 'startWaits'

	export function anyWaits(consumes v T) returns Tag
		return stepAny(Wrap.make(v))
	end 'anyWaits'

	export function factoryWaits(consumes v T) returns Tag
		return stepFactory(Wrap.make(v))
	end 'factoryWaits'

	export function loopWaits(consumes v T) returns Tag
		return stepLoop(Wrap.make(v))
	end 'loopWaits'

	export function closureWaits(consumes v T) returns Tag
		return stepClosure(Wrap.make(v))
	end 'closureWaits'

	export function valueWaits(consumes v T) returns Tag
		return stepValue(Wrap.make(v))
	end 'valueWaits'

	export function interfaceWaits(consumes v T) returns Tag
		return stepInterface(Wrap.make(v))
	end 'interfaceWaits'

	export function extensionWaits(consumes v T) returns Tag
		return stepExtension(Wrap.make(v))
	end 'extensionWaits'

	export function closeWaits(consumes v T) returns Tag
		return stepClose(Wrap.make(v))
	end 'closeWaits'

	function finish(consumes self)
		_ = stepCall(Wrap.make(self.n))
	end 'finish'
end 'Holder'

function main() returns ExitCode
	print("never spawned\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:254:2: the factory 'create' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:262:2: the message 'callWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:266:2: the message 'defaultWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:270:2: the message 'fieldWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:274:2: the message 'constantWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:278:2: the message 'startWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:282:2: the message 'anyWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:286:2: the message 'factoryWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'byFactory', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:290:2: the message 'loopWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:294:2: the message 'closureWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:298:2: the message 'valueWaits' may wait on another party while holding its own service: it calls what the check cannot see, in 'byValue', which it calls: a function value, an interface that does not require service or a method of a type parameter, which may wait on another party; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:302:2: the message 'interfaceWaits' may wait on another party while holding its own service: it calls through the interface 'Tap', whose conformers the check cannot see, in 'byInterface', which it calls; declare the interface 'requires service' (after its 'extends' and 'where' clauses), which holds every method that meets its requirements to a message's rules, or send the request with this service's handle and handle the reply in another message
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:306:2: the message 'extensionWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:310:2: the message 'closeWaits' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-within.maxon:314:2: the finish 'finish' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws, in 'awaits', which it calls; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same verdict.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Peer has stopPolicy Drain
	var n as Tag

	export static function create() returns Self
		return Self{n: 1}
	end 'create'

	export function value() returns Tag
		return self.n
	end 'value'
end 'Peer'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function awaits() returns Tag
	let peer = spawn Peer.create()
	let n = try await peer.value() otherwise 0
	peer.stop()
	return n
end 'awaits'

export function stepCall(consumes x T) uses T returns Tag where T implements Droppable
	return byCall(Wrap.make(Wrap.make(x)))
end 'stepCall'

export function byCall(consumes x T) uses T returns Tag where T implements Droppable
	return awaits()
end 'byCall'

export function stepDefault(consumes x T) uses T returns Tag where T implements Droppable
	return byDefault(Wrap.make(Wrap.make(x)))
end 'stepDefault'

export function byDefault(consumes x T, n Tag = awaits()) uses T returns Tag where T implements Droppable
	return n
end 'byDefault'

export type Hold uses T
	export var inner as T
	export var n = awaits() as Tag

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Hold'

export function stepField(consumes x T) uses T returns Tag where T implements Droppable
	return byField(Wrap.make(Wrap.make(x)))
end 'stepField'

export function byField(consumes x T) uses T returns Tag where T implements Droppable
	return Hold.make(x).n
end 'byField'

export type Stamp
	export var n = awaits() as Tag

	export static let first = Self{}
end 'Stamp'

export function stepConstant(consumes x T) uses T returns Tag where T implements Droppable
	return byConstant(Wrap.make(Wrap.make(x)))
end 'stepConstant'

export function byConstant(consumes x T) uses T returns Tag where T implements Droppable
	return Stamp.first.n
end 'byConstant'

export function stepStart(consumes x T) uses T returns Tag where T implements Droppable
	return byStart(Wrap.make(Wrap.make(x)))
end 'stepStart'

export function byStart(consumes x T) uses T returns Tag where T implements Droppable
	let p = async awaits()
	return await p
end 'byStart'

export function stepAny(consumes x T) uses T returns Tag where T implements Droppable
	return byAny(Wrap.make(Wrap.make(x)))
end 'stepAny'

export function byAny(consumes x T) uses T returns Tag where T implements Droppable
	var ps = [async awaits()]
	let ready = ps.awaitAny()
	let done = try ps.remove(ready) otherwise panic("no promise")
	return await done
end 'byAny'

export enum Refusal
	full
end 'Refusal'

export service Late has stopPolicy Drain
	var n as Tag

	export static function create(n Tag) returns Self throws Refusal
		if n > 5 then throw Refusal.full
		return Self{n: n}
	end 'create'
end 'Late'

export function stepFactory(consumes x T) uses T returns Tag where T implements Droppable
	return byFactory(Wrap.make(Wrap.make(x)))
end 'stepFactory'

export function byFactory(consumes x T) uses T returns Tag where T implements Droppable
	let late = try spawn Late.create(1) otherwise return 0
	late.stop()
	return 1
end 'byFactory'

export type Cursor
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
end 'Cursor'

export type Bag uses T
	var item as T

	export static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function createIterator() returns Cursor throws IterationError
		return Cursor.make(awaits())
	end 'createIterator'
end 'Bag'

export function stepLoop(consumes x T) uses T returns Tag where T implements Droppable
	return byLoop(Wrap.make(Wrap.make(x)))
end 'stepLoop'

export function byLoop(consumes x T) uses T returns Tag where T implements Droppable
	var last = 0 as Tag
	for i in Bag.make(x) 'each'
		last = i
	end 'each'
	return last
end 'byLoop'

export function stepClosure(consumes x T) uses T returns Tag where T implements Droppable
	return byClosure(Wrap.make(Wrap.make(x)))
end 'stepClosure'

export function byClosure(consumes x T) uses T returns Tag where T implements Droppable
	var ks = [3 as Tag, 2, 1]
	ks.sortBy(function(a Tag, b Tag) gives a.compare(b) if awaits() == 1 else b.compare(a))
	return 1
end 'byClosure'

export typealias Work = function() returns Tag

export type Job
	export var work as Work

	export static function make() returns Self
		return Self{work: function() gives 1}
	end 'make'
end 'Job'

export function stepValue(consumes x T) uses T returns Tag where T implements Droppable
	return byValue(Wrap.make(Wrap.make(x)))
end 'stepValue'

export function byValue(consumes x T) uses T returns Tag where T implements Droppable
	let job = Job.make()
	return job.work()
end 'byValue'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Calm implements Tap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return self.n
	end 'tap'
end 'Calm'

export function stepInterface(consumes x T) uses T returns Tag where T implements Droppable
	return byInterface(Wrap.make(Wrap.make(x)))
end 'stepInterface'

export function byInterface(consumes x T) uses T returns Tag where T implements Droppable
	let t = Calm.make() as Tap
	return t.tap()
end 'byInterface'

extension Wrap
	export function reads() returns Tag
		return awaits()
	end 'reads'
end 'Wrap'

export function stepExtension(consumes x T) uses T returns Tag where T implements Droppable
	return byExtension(Wrap.make(Wrap.make(x)))
end 'stepExtension'

export function byExtension(consumes x T) uses T returns Tag where T implements Droppable
	return Wrap.make(x).reads()
end 'byExtension'

export type Sock is noncopyable uses T where T implements Droppable
	var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'

	export function close(destructs self)
		_ = awaits()
	end 'close'
end 'Sock'

export function stepClose(consumes x T) uses T returns Tag where T implements Droppable
	return byClose(Wrap.make(Wrap.make(x)))
end 'stepClose'

export function byClose(consumes x T) uses T returns Tag where T implements Droppable
	let s = Sock.make(x)
	s.close()
	return 1
end 'byClose'

// --- file: main.maxon
service Holder uses T implements Ends where T implements Droppable has stopPolicy Drain
	var n as lib.Tag

	static function create(consumes v T) returns Self
		return Self{n: lib.stepCall(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))}
	end 'create'

	export function other() returns lib.Tag
		return self.n
	end 'other'

	export function callWaits(consumes v T) returns lib.Tag
		return lib.stepCall(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'callWaits'

	export function defaultWaits(consumes v T) returns lib.Tag
		return lib.stepDefault(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'defaultWaits'

	export function fieldWaits(consumes v T) returns lib.Tag
		return lib.stepField(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'fieldWaits'

	export function constantWaits(consumes v T) returns lib.Tag
		return lib.stepConstant(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'constantWaits'

	export function startWaits(consumes v T) returns lib.Tag
		return lib.stepStart(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'startWaits'

	export function anyWaits(consumes v T) returns lib.Tag
		return lib.stepAny(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'anyWaits'

	export function factoryWaits(consumes v T) returns lib.Tag
		return lib.stepFactory(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'factoryWaits'

	export function loopWaits(consumes v T) returns lib.Tag
		return lib.stepLoop(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'loopWaits'

	export function closureWaits(consumes v T) returns lib.Tag
		return lib.stepClosure(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'closureWaits'

	export function valueWaits(consumes v T) returns lib.Tag
		return lib.stepValue(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'valueWaits'

	export function interfaceWaits(consumes v T) returns lib.Tag
		return lib.stepInterface(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'interfaceWaits'

	export function extensionWaits(consumes v T) returns lib.Tag
		return lib.stepExtension(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'extensionWaits'

	export function closeWaits(consumes v T) returns lib.Tag
		return lib.stepClose(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(v))))))))))))))))
	end 'closeWaits'

	function finish(consumes self)
		_ = lib.stepCall(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(self.n))))))))))))))))
	end 'finish'
end 'Holder'

function main() returns ExitCode
	print("never spawned\n")
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:256:2: the factory 'create' may wait on another party while holding its own service: it calls 'stepCall', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:264:2: the message 'callWaits' may wait on another party while holding its own service: it calls 'stepCall', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:268:2: the message 'defaultWaits' may wait on another party while holding its own service: it calls 'stepDefault', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:272:2: the message 'fieldWaits' may wait on another party while holding its own service: it calls 'stepField', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:276:2: the message 'constantWaits' may wait on another party while holding its own service: it calls 'stepConstant', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:280:2: the message 'startWaits' may wait on another party while holding its own service: it calls 'stepStart', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:284:2: the message 'anyWaits' may wait on another party while holding its own service: it calls 'stepAny', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:288:2: the message 'factoryWaits' may wait on another party while holding its own service: it calls 'stepFactory', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:292:2: the message 'loopWaits' may wait on another party while holding its own service: it calls 'stepLoop', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:296:2: the message 'closureWaits' may wait on another party while holding its own service: it calls 'stepClosure', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:300:2: the message 'valueWaits' may wait on another party while holding its own service: it calls what the check cannot see, in 'stepValue', which it calls: a function value, an interface that does not require service or a method of a type parameter, which may wait on another party; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:304:2: the message 'interfaceWaits' may wait on another party while holding its own service: it calls what the check cannot see, in 'stepInterface', which it calls: a function value, an interface that does not require service or a method of a type parameter, which may wait on another party; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:308:2: the message 'extensionWaits' may wait on another party while holding its own service: it calls 'stepExtension', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:312:2: the message 'closeWaits' may wait on another party while holding its own service: it calls 'stepClose', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
error E3221: specs/waits-past-nested-calls/every-way-to-wait-past-a-call-nested-too-deep-is-a-held-roots-split.maxon:316:2: the finish 'finish' may wait on another party while holding its own service: it calls 'stepCall', which may wait on another party or call what the check cannot see; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: a-generic-types-requirement-that-sends-past-two-calls-nested-too-deep-is-refused-for-each -->
<!-- unsupported-targets: wasm32-wasi -->
`fork` makes two calls that nest too deep. `hops`, the first, sends to `Log` past one more; `jumps` sends to `Notes` itself. Each kind needs a policy, so the conformance is refused for both, in the order of the kinds' names.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function hops(consumes x T) uses T returns Tag where T implements Droppable
	return logs(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'hops'

export function logs(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'logs'

export function jumps(consumes x T) uses T returns Tag where T implements Droppable
	return jots()
end 'jumps'

export function fork(consumes x T) uses T returns Tag where T implements Droppable
	let r = hops(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	return r if r == 1 else jumps(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Tag))))))))))))))))))
end 'fork'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return fork(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-generic-types-requirement-that-sends-past-two-calls-nested-too-deep-is-refused-for-each.maxon:71:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes past a call of 'hops' at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/a-generic-types-requirement-that-sends-past-two-calls-nested-too-deep-is-refused-for-each.maxon:71:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jots' makes past a call of 'jumps' at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-generic-types-requirement-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-reversed -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with its declarations in the reverse order: the same errors.

```maxon
function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return fork(request)
	end 'handle'
end 'Keeper'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function fork(consumes x T) uses T returns Tag where T implements Droppable
	let r = hops(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	return r if r == 1 else jumps(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Tag))))))))))))))))))
end 'fork'

export function jumps(consumes x T) uses T returns Tag where T implements Droppable
	return jots()
end 'jumps'

export function logs(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'logs'

export function hops(consumes x T) uses T returns Tag where T implements Droppable
	return logs(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'hops'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.stop()
	return 1
end 'sends'

export service Log has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export typealias Tag = int(0 to 1000000)
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-generic-types-requirement-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-reversed.maxon:7:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes past a call of 'hops' at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/a-generic-types-requirement-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-reversed.maxon:7:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jots' makes past a call of 'jumps' at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-generic-types-requirement-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same errors.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function hops(consumes x T) uses T returns Tag where T implements Droppable
	return logs(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'hops'

export function logs(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'logs'

export function jumps(consumes x T) uses T returns Tag where T implements Droppable
	return jots()
end 'jumps'

// --- file: main.maxon
export function fork(consumes x T) uses T returns lib.Tag where T implements Droppable
	let r = lib.hops(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))))
	return r if r == 1 else lib.jumps(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(1 as lib.Tag))))))))))))))))))
end 'fork'

interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns lib.Tag
		return 7
	end 'other'

	function handle(request lib.Tag) returns lib.Tag
		return fork(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-generic-types-requirement-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-split.maxon:73:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'hops' makes at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/a-generic-types-requirement-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-split.maxon:73:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jumps' makes at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-requirements-method-that-sends-past-two-calls-nested-too-deep-is-refused-for-each -->
<!-- unsupported-targets: wasm32-wasi -->
The two calls of the program above, reached by a method of a type with no type parameter.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function hops(consumes x T) uses T returns Tag where T implements Droppable
	return logs(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'hops'

export function logs(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'logs'

export function jumps(consumes x T) uses T returns Tag where T implements Droppable
	return jots()
end 'jumps'

export function fork(consumes x T) uses T returns Tag where T implements Droppable
	let r = hops(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	return r if r == 1 else jumps(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Tag))))))))))))))))))
end 'fork'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper implements Route
	var item as Tag

	static function make(item Tag) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return fork(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-requirements-method-that-sends-past-two-calls-nested-too-deep-is-refused-for-each.maxon:71:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes past a call of 'hops' at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/a-requirements-method-that-sends-past-two-calls-nested-too-deep-is-refused-for-each.maxon:71:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jots' makes past a call of 'jumps' at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-requirements-method-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-reversed -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with its declarations in the reverse order: the same errors.

```maxon
function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'

type Keeper implements Route
	var item as Tag

	static function make(item Tag) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return fork(request)
	end 'handle'
end 'Keeper'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function fork(consumes x T) uses T returns Tag where T implements Droppable
	let r = hops(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
	return r if r == 1 else jumps(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Tag))))))))))))))))))
end 'fork'

export function jumps(consumes x T) uses T returns Tag where T implements Droppable
	return jots()
end 'jumps'

export function logs(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'logs'

export function hops(consumes x T) uses T returns Tag where T implements Droppable
	return logs(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'hops'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.stop()
	return 1
end 'sends'

export service Log has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export typealias Tag = int(0 to 1000000)
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-requirements-method-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-reversed.maxon:7:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes past a call of 'hops' at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/a-requirements-method-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-reversed.maxon:7:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jots' makes past a call of 'jumps' at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-requirements-method-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same errors.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function hops(consumes x T) uses T returns Tag where T implements Droppable
	return logs(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'hops'

export function logs(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'logs'

export function jumps(consumes x T) uses T returns Tag where T implements Droppable
	return jots()
end 'jumps'

// --- file: main.maxon
export function fork(consumes x T) uses T returns lib.Tag where T implements Droppable
	let r = lib.hops(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))))
	return r if r == 1 else lib.jumps(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(1 as lib.Tag))))))))))))))))))
end 'fork'

interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

type Keeper implements Route
	var item as lib.Tag

	static function make(item lib.Tag) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns lib.Tag
		return 7
	end 'other'

	function handle(request lib.Tag) returns lib.Tag
		return fork(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-requirements-method-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-split.maxon:73:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'hops' makes at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/a-requirements-method-that-sends-past-two-calls-nested-too-deep-is-refused-for-each-split.maxon:73:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jumps' makes at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-cycle-that-sends-past-calls-nested-too-deep-is-refused-for-each-functions-send -->
<!-- unsupported-targets: wasm32-wasi -->
`zig` and `zag` call each other, and each makes a call nested too deep that sends. `handle` calls `zig`, which runs both sends.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function hops(consumes x T) uses T returns Tag where T implements Droppable
	return logs(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'hops'

export function logs(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'logs'

export function jumps(consumes x T) uses T returns Tag where T implements Droppable
	return jots()
end 'jumps'

export function zig(n Tag) returns Tag
	if n > 5 then return zag(n)
	return hops(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(n))))))))))))))))))
end 'zig'

export function zag(n Tag) returns Tag
	if n > 5 then return zig(n)
	return jumps(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(n))))))))))))))))))
end 'zag'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return zig(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-cycle-that-sends-past-calls-nested-too-deep-is-refused-for-each-functions-send.maxon:76:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes past a call of 'hops' at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/a-cycle-that-sends-past-calls-nested-too-deep-is-refused-for-each-functions-send.maxon:76:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jots' makes past a call of 'jumps' at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-cycle-that-sends-past-calls-nested-too-deep-is-refused-for-each-functions-send-reversed -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with its declarations in the reverse order: the same errors.

```maxon
function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return zig(request)
	end 'handle'
end 'Keeper'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function zag(n Tag) returns Tag
	if n > 5 then return zig(n)
	return jumps(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(n))))))))))))))))))
end 'zag'

export function zig(n Tag) returns Tag
	if n > 5 then return zag(n)
	return hops(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(n))))))))))))))))))
end 'zig'

export function jumps(consumes x T) uses T returns Tag where T implements Droppable
	return jots()
end 'jumps'

export function logs(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'logs'

export function hops(consumes x T) uses T returns Tag where T implements Droppable
	return logs(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'hops'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.stop()
	return 1
end 'sends'

export service Log has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export typealias Tag = int(0 to 1000000)
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-cycle-that-sends-past-calls-nested-too-deep-is-refused-for-each-functions-send-reversed.maxon:7:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes past a call of 'hops' at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/a-cycle-that-sends-past-calls-nested-too-deep-is-refused-for-each-functions-send-reversed.maxon:7:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jots' makes past a call of 'jumps' at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-cycle-that-sends-past-calls-nested-too-deep-is-refused-for-each-functions-send-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same errors.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function hops(consumes x T) uses T returns Tag where T implements Droppable
	return logs(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))))
end 'hops'

export function logs(consumes x T) uses T returns Tag where T implements Droppable
	return sends()
end 'logs'

export function jumps(consumes x T) uses T returns Tag where T implements Droppable
	return jots()
end 'jumps'

// --- file: main.maxon
export function zig(n lib.Tag) returns lib.Tag
	if n > 5 then return zag(n)
	return lib.hops(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(n))))))))))))))))))
end 'zig'

export function zag(n lib.Tag) returns lib.Tag
	if n > 5 then return zig(n)
	return lib.jumps(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(n))))))))))))))))))
end 'zag'

interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns lib.Tag
		return 7
	end 'other'

	function handle(request lib.Tag) returns lib.Tag
		return zig(request)
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/a-cycle-that-sends-past-calls-nested-too-deep-is-refused-for-each-functions-send-split.maxon:78:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'hops' makes at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/a-cycle-that-sends-past-calls-nested-too-deep-is-refused-for-each-functions-send-split.maxon:78:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jumps' makes at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: sends-that-a-type-argument-brings-past-calls-nested-too-deep-are-each-named -->
<!-- unsupported-targets: wasm32-wasi -->
`fork` calls two methods of its type parameter past two calls nested too deep, and `Loud` sends in each: `tap`, past one more such call, and `rap`. The conformance is refused for the kind that each sends.

```maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export interface Rap
	function rap() returns Tag
end 'Rap'

export type Loud implements Tap, Rap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return sends()
	end 'tap'

	export function rap() returns Tag
		return jots()
	end 'rap'
end 'Loud'

export function one(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	return oneEnd(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on)
end 'one'

export function oneEnd(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	return on.tap()
end 'oneEnd'

export function two(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	return on.rap()
end 'two'

export function fork(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	let r = one(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on)
	return r if r == 1 else two(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Tag))))))))))))))))), on: on)
end 'fork'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return fork(request, on: Loud.make())
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/sends-that-a-type-argument-brings-past-calls-nested-too-deep-are-each-named.maxon:95:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes past a call at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/sends-that-a-type-argument-brings-past-calls-nested-too-deep-are-each-named.maxon:95:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jots' makes past a call at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: sends-that-a-type-argument-brings-past-calls-nested-too-deep-are-each-named-reversed -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with its declarations in the reverse order: the same errors.

```maxon
function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns Tag
		return 7
	end 'other'

	function handle(request Tag) returns Tag
		return fork(request, on: Loud.make())
	end 'handle'
end 'Keeper'

interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function fork(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	let r = one(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on)
	return r if r == 1 else two(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(1 as Tag))))))))))))))))), on: on)
end 'fork'

export function two(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	return on.rap()
end 'two'

export function oneEnd(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	return on.tap()
end 'oneEnd'

export function one(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	return oneEnd(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on)
end 'one'

export type Loud implements Tap, Rap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return sends()
	end 'tap'

	export function rap() returns Tag
		return jots()
	end 'rap'
end 'Loud'

export interface Rap
	function rap() returns Tag
end 'Rap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function sends() returns Tag
	let log = spawn Log.create()
	try log.record(1) otherwise ignore
	log.stop()
	return 1
end 'sends'

export service Log has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Log'

export typealias Tag = int(0 to 1000000)
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/sends-that-a-type-argument-brings-past-calls-nested-too-deep-are-each-named-reversed.maxon:7:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'sends' makes past a call at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/sends-that-a-type-argument-brings-past-calls-nested-too-deep-are-each-named-reversed.maxon:7:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'jots' makes past a call at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: sends-that-a-type-argument-brings-past-calls-nested-too-deep-are-each-named-split -->
<!-- unsupported-targets: wasm32-wasi -->
The first program in two modules: the same errors.

```maxon
// --- file: lib/lib.maxon
export typealias Tag = int(0 to 1000000)

export service Log has stopPolicy Drain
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
	log.stop()
	return 1
end 'sends'

export service Notes has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'
end 'Notes'

export function jots() returns Tag
	let note = spawn Notes.create()
	try note.record(1) otherwise ignore
	note.stop()
	return 1
end 'jots'

export type Wrap uses T
	export var inner as T

	export static function make(consumes inner T) returns Self
		return Self{inner: inner}
	end 'make'
end 'Wrap'

export interface Tap
	function tap() returns Tag
end 'Tap'

export interface Rap
	function rap() returns Tag
end 'Rap'

export type Loud implements Tap, Rap
	var n as Tag

	export static function make() returns Self
		return Self{n: 2}
	end 'make'

	export function tap() returns Tag
		return sends()
	end 'tap'

	export function rap() returns Tag
		return jots()
	end 'rap'
end 'Loud'

export function one(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	return oneEnd(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(Wrap.make(x))))))))))))))))), on: on)
end 'one'

export function oneEnd(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	return on.tap()
end 'oneEnd'

export function two(consumes x T, on B) uses T, B returns Tag where T implements Droppable, B implements Tap, B implements Rap
	return on.rap()
end 'two'

// --- file: main.maxon
export function fork(consumes x T, on B) uses T, B returns lib.Tag where T implements Droppable, B implements lib.Tap, B implements lib.Rap
	let r = lib.one(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(x))))))))))))))))), on: on)
	return r if r == 1 else lib.two(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(lib.Wrap.make(1 as lib.Tag))))))))))))))))), on: on)
end 'fork'

interface Route requires service
	function handle(request lib.Tag) returns lib.Tag
end 'Route'

type Keeper uses T implements Route where T implements Droppable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	export function other() returns lib.Tag
		return 7
	end 'other'

	function handle(request lib.Tag) returns lib.Tag
		return fork(request, on: lib.Loud.make())
	end 'handle'
end 'Keeper'

function main() returns ExitCode
	print("never made\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/waits-past-nested-calls/sends-that-a-type-argument-brings-past-calls-nested-too-deep-are-each-named-split.maxon:97:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'Loud.tap' makes past a call at type arguments that nest more than 16 levels deep, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/waits-past-nested-calls/sends-that-a-type-argument-brings-past-calls-nested-too-deep-are-each-named-split.maxon:97:6: 'Keeper.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Notes.record', in a send that 'Loud.rap' makes past a call at type arguments that nest more than 16 levels deep, which names no policy, so 'Notes' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```
