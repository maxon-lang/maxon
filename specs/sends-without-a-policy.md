---
feature: sends-without-a-policy
status: experimental
keywords: [service, message, policy, post, requirement, E3957]
category: concurrency
---

# Where a send that names no policy is refused

## Documentation

The handler of a posted kind and a method that meets a requirement of an interface that requires service are fed by a source that
cannot be slowed, so each kind that one sends, by its body or by what it runs, names a backlog policy. The error (`E3957`) stands
where the source is let in: at the post, or at the conformance. There is one for each kind, however many sends of it are reached, and
one for each post and each conformance, however many reach one send. So neither the count nor the place hangs on how the program is
split into modules. The error names the kind, and the function that sends it or the first function called on the way.

## Tests

<!-- test: two-conformances-that-reach-one-send-are-each-refused -->
<!-- unsupported-targets: wasm32-wasi -->
`A.handle` and `B.handle` each reach the send that `logs` makes of a kind that names no policy, so each conformance is refused, at its own place.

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

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	log.stop()
	return n
end 'logs'

export type A implements Route
	var k as Tag

	export static function make() returns Self
		return Self{k: 1}
	end 'make'

	export function handle(request Tag) returns Tag
		return logs(request)
	end 'handle'
end 'A'

export type B implements Route
	var k as Tag

	export static function make() returns Self
		return Self{k: 1}
	end 'make'

	export function handle(request Tag) returns Tag
		return logs(request)
	end 'handle'
end 'B'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/sends-without-a-policy/two-conformances-that-reach-one-send-are-each-refused.maxon:31:13: 'A.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/two-conformances-that-reach-one-send-are-each-refused.maxon:43:13: 'B.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: two-conformances-that-reach-one-send-are-each-refused-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above in modules, with the same two errors: the send, which lies in another module than either conformance, has no part in where they stand.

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

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	log.stop()
	return n
end 'logs'

// --- file: a/a.maxon
export type A implements lib.Route
	var k as lib.Tag

	export static function make() returns Self
		return Self{k: 1}
	end 'make'

	export function handle(request lib.Tag) returns lib.Tag
		return lib.logs(request)
	end 'handle'
end 'A'

// --- file: b/b.maxon
export type B implements lib.Route
	var k as lib.Tag

	export static function make() returns Self
		return Self{k: 1}
	end 'make'

	export function handle(request lib.Tag) returns lib.Tag
		return lib.logs(request)
	end 'handle'
end 'B'

// --- file: main.maxon
function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: a/specs/sends-without-a-policy/two-conformances-that-reach-one-send-are-each-refused-split.maxon:33:13: 'A.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: b/specs/sends-without-a-policy/two-conformances-that-reach-one-send-are-each-refused-split.maxon:46:13: 'B.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-conformance-that-reaches-two-kinds-is-refused-for-each -->
<!-- unsupported-targets: wasm32-wasi -->
`logs` sends two kinds that name no policy, and each needs one of its own, so the conformance is refused once for each, in the order of their names.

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

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	try log.note(n) otherwise ignore
	log.stop()
	return n
end 'logs'

export type A implements Route
	var k as Tag

	export static function make() returns Self
		return Self{k: 1}
	end 'make'

	export function handle(request Tag) returns Tag
		return logs(request)
	end 'handle'
end 'A'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/sends-without-a-policy/a-conformance-that-reaches-two-kinds-is-refused-for-each.maxon:32:13: 'A.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.note', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function note' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/a-conformance-that-reaches-two-kinds-is-refused-for-each.maxon:32:13: 'A.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-conformance-that-reaches-two-kinds-is-refused-for-each-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with `logs` in another module, which publishes both kinds.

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

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	try log.note(n) otherwise ignore
	log.stop()
	return n
end 'logs'

// --- file: main.maxon
export type A implements lib.Route
	var k as lib.Tag

	export static function make() returns Self
		return Self{k: 1}
	end 'make'

	export function handle(request lib.Tag) returns lib.Tag
		return lib.logs(request)
	end 'handle'
end 'A'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/sends-without-a-policy/a-conformance-that-reaches-two-kinds-is-refused-for-each-split.maxon:34:13: 'A.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.note', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function note' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/a-conformance-that-reaches-two-kinds-is-refused-for-each-split.maxon:34:13: 'A.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-conformance-that-reaches-one-kind-by-two-sends-is-refused-once -->
<!-- unsupported-targets: wasm32-wasi -->
`logs` and `again` each send `Log.record`, and one line of the kind mends both.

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

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	log.stop()
	return n
end 'logs'

export function again(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	try log.record(n) otherwise ignore
	log.stop()
	return n
end 'again'

export type A implements Route
	var k as Tag

	export static function make() returns Self
		return Self{k: 1}
	end 'make'

	export function handle(request Tag) returns Tag
		return again(logs(request))
	end 'handle'
end 'A'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/sends-without-a-policy/a-conformance-that-reaches-one-kind-by-two-sends-is-refused-once.maxon:39:13: 'A.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: each-post-is-refused-for-each-kind-that-its-handler-reaches -->
<!-- unsupported-targets: wasm32-wasi -->
The runtime feeds `childStopped` from two posts, and its handler reaches two kinds that name no policy: each post is refused for both.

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

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

export service Child has stopPolicy Drain
	var id as Tag

	export static function create(id Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

export function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	try log.note(n) otherwise ignore
	log.stop()
	return n
end 'logs'

export service Sup has stopPolicy Drain
	var seen as Tag

	export static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function first(mutates self, child Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(1)))
	end 'first'

	export function second(mutates self, child Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(2)))
	end 'second'

	export function childStopped(mutates self, id Tag)
		self.seen = logs(id)
	end 'childStopped'
end 'Sup'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/sends-without-a-policy/each-post-is-refused-for-each-kind-that-its-handler-reaches.maxon:44:52: 'Log.note' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'logs' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function note' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/each-post-is-refused-for-each-kind-that-its-handler-reaches.maxon:44:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'logs' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/each-post-is-refused-for-each-kind-that-its-handler-reaches.maxon:48:52: 'Log.note' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'logs' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function note' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/each-post-is-refused-for-each-kind-that-its-handler-reaches.maxon:48:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'logs' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: each-post-is-refused-for-each-kind-that-its-handler-reaches-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with the posts in another module than the sends.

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

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

export service Child has stopPolicy Drain
	var id as Tag

	export static function create(id Tag) returns Self
		return Self{id: id}
	end 'create'
end 'Child'

export function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	try log.note(n) otherwise ignore
	log.stop()
	return n
end 'logs'

// --- file: main.maxon
export service Sup has stopPolicy Drain
	var seen as lib.Tag

	export static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function first(mutates self, child lib.Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(1)))
	end 'first'

	export function second(mutates self, child lib.Child.handle)
		child.notifyStopped(self.handle.post(Sup.Message.childStopped(2)))
	end 'second'

	export function childStopped(mutates self, id lib.Tag)
		self.seen = lib.logs(id)
	end 'childStopped'
end 'Sup'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/sends-without-a-policy/each-post-is-refused-for-each-kind-that-its-handler-reaches-split.maxon:46:52: 'Log.note' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'logs' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function note' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/each-post-is-refused-for-each-kind-that-its-handler-reaches-split.maxon:46:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'logs' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/each-post-is-refused-for-each-kind-that-its-handler-reaches-split.maxon:50:52: 'Log.note' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'logs' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function note' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/each-post-is-refused-for-each-kind-that-its-handler-reaches-split.maxon:50:52: 'Log.record' receives work from a source that cannot be slowed ('Sup.childStopped', which the runtime posts, in a send that 'logs' makes), so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-services-message-that-meets-a-requirement-is-refused-at-the-conformance -->
<!-- unsupported-targets: wasm32-wasi -->
`Desk` is a service, and its message meets a requirement of an interface that requires service, so it is held to the rule as any other method that meets one is.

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

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	try log.note(n) otherwise ignore
	log.stop()
	return n
end 'logs'

export service Desk implements Route has stopPolicy Drain
	var k as Tag

	export static function create() returns Self
		return Self{k: 1}
	end 'create'

	export function handle(request Tag) returns Tag
		return logs(request)
	end 'handle'
end 'Desk'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/sends-without-a-policy/a-services-message-that-meets-a-requirement-is-refused-at-the-conformance.maxon:32:16: 'Desk.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.note', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function note' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/a-services-message-that-meets-a-requirement-is-refused-at-the-conformance.maxon:32:16: 'Desk.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-services-message-that-meets-a-requirement-is-refused-at-the-conformance-split -->
<!-- unsupported-targets: wasm32-wasi -->
The program above with `logs` in another module.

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

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

export interface Route requires service
	function handle(request Tag) returns Tag
end 'Route'

export function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	try log.note(n) otherwise ignore
	log.stop()
	return n
end 'logs'

// --- file: main.maxon
export service Desk implements lib.Route has stopPolicy Drain
	var k as lib.Tag

	export static function create() returns Self
		return Self{k: 1}
	end 'create'

	export function handle(request lib.Tag) returns lib.Tag
		return lib.logs(request)
	end 'handle'
end 'Desk'

function main() returns ExitCode
	print("never\n")
	return 0
end 'main'
```
```maxoncstderr
error E3957: specs/sends-without-a-policy/a-services-message-that-meets-a-requirement-is-refused-at-the-conformance-split.maxon:34:16: 'Desk.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.note', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function note' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
error E3957: specs/sends-without-a-policy/a-services-message-that-meets-a-requirement-is-refused-at-the-conformance-split.maxon:34:16: 'Desk.handle' meets 'Route.handle', a requirement of an interface that requires service, so a message may call it from a source that cannot be slowed, and it sends 'Log.record', in a send that 'logs' makes, which names no policy, so 'Log' must say what happens to that work when it falls behind. Put one of these on the header of 'export function record' (or your own, 'has backlogPolicy YourType', a type that implements 'BacklogPolicy'):
  has backlogPolicy Keep         every message is handled; the source waits for the first slow service it sends to (clients wait, the kernel's buffers fill)
  has backlogPolicy Refuse       a new message is not handled; its sender gets 'busy' at once and can answer "try later"
  has backlogPolicy DropNewest   a new message is thrown away and counted; for telemetry
  has backlogPolicy DropOldest   the longest-waiting message is thrown away, so the newest is handled
  has backlogPolicy Latest       only the newest message is kept; an older undelivered one is replaced
```

<!-- test: a-services-message-that-only-messages-send-may-reach-a-kind-with-no-policy -->
<!-- unsupported-targets: wasm32-wasi -->
The same service without the conformance is accepted: what sends its message can be slowed, so the kinds that it sends need name no policy.

```maxon
typealias Tag = int(0 to 1000000)

service Log has stopPolicy Drain
	var last as Tag

	export static function create() returns Self
		return Self{last: 0}
	end 'create'

	export function record(mutates self, id Tag)
		self.last = id
	end 'record'

	export function note(mutates self, id Tag)
		self.last = id
	end 'note'
end 'Log'

function logs(n Tag) returns Tag
	let log = spawn Log.create()
	try log.record(n) otherwise ignore
	try log.note(n) otherwise ignore
	log.stop()
	return n
end 'logs'

service Desk has stopPolicy Drain
	var k as Tag

	export static function create() returns Self
		return Self{k: 1}
	end 'create'

	export function handle(request Tag) returns Tag
		return logs(request)
	end 'handle'
end 'Desk'

function main() returns ExitCode
	let desk = spawn Desk.create()
	print("{try await desk.handle(3) otherwise 0}\n")
	desk.stop()
	Scheduler.quiesce()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
```
