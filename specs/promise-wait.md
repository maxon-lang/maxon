---
feature: promise-wait
status: experimental
keywords: [async, await, promise, concurrency]
category: concurrency
---

# Waiting for one promise

## Documentation

`p.wait(deadline)` observes completion under an exclusive borrow. The caller still owns the promise
and must end it even when the wait succeeds. Every loan lasts until the await or cancel.

## Tests

<!-- test: promise-wait.tied-binding -->
```maxon
function set(mutates n ExitCode)
	n = 42
end 'set'

function main() returns ExitCode
	var n = 0 as ExitCode
	var p = async set(n)
	if not p.wait(WaitDeadline.none) then panic("unbounded wait expired")
	await p
	return n
end 'main'
```
```exitcode
42
```

<!-- test: promise-wait.exclusive-through-async -->
```maxon
function work() returns ExitCode
	return 42
end 'work'

function observe(mutates p Promise with T) uses T returns bool
	return p.wait(WaitDeadline.none)
end 'observe'

function main() returns ExitCode
	var p = async work()
	let waiting = async p.wait(WaitDeadline.none)
	if not await waiting then panic("an unbounded wait expired")
	if not observe(p) then panic("a second wait lost completion")
	return await p
end 'main'
```
```exitcode
42
```

<!-- test: promise-wait.excludes-second-waiter -->
```maxon
function work() returns ExitCode
	return 42
end 'work'

function main() returns ExitCode
	var p = async work()
	let waiting = async p.wait(WaitDeadline.none)
	_ = p.wait(WaitDeadline.within(1))
	_ = await waiting
	return await p
end 'main'
```
```maxoncstderr
error E3102: specs/promise-wait/promise-wait.excludes-second-waiter.maxon:9:6: use of moved value 'p': it is lent to the coroutine of the `async` call at 8:16 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: promise-wait.keeps-loan -->
```maxon
function set(mutates n ExitCode)
	n = 42
end 'set'

function main() returns ExitCode
	var n = 0 as ExitCode
	var p = async set(n)
	if p.wait(WaitDeadline.within(1)) then print("{n}")
	await p
	return n
end 'main'
```
```maxoncstderr
error E3102: specs/promise-wait/promise-wait.keeps-loan.maxon:9:49: use of moved value 'n': it is lent to the coroutine of the `async` call at 8:10 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: promise-wait.requires-exclusive-access -->
```maxon
function observe(p Promise with ExitCode) returns bool
	return p.wait(WaitDeadline.none)
end 'observe'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/promise-wait/promise-wait.requires-exclusive-access.maxon:3:9: 'p' cannot be changed because 'p' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: promise-wait.still-must-use -->
```maxon
function work() returns ExitCode
	return 42
end 'work'

function main() returns ExitCode
	var p = async work()
	_ = p.wait(WaitDeadline.none)
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/promise-wait/promise-wait.still-must-use.maxon:9:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p`, call `p.cancel()`, store it or return it
```

<!-- test: promise-wait.service-reply -->
```maxon
service Peer has stopPolicy Drain
	var n as ExitCode

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping() returns ExitCode
		return 1
	end 'ping'

	export function ask(other Peer.handle) returns ExitCode
		var reply = try other.ping() otherwise return 0
		_ = reply.wait(WaitDeadline.within(1))
		return await reply
	end 'ask'
end 'Peer'

function main() returns ExitCode
	let peer = spawn Peer.create()
	peer.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/promise-wait/promise-wait.service-reply.maxon:13:2: the message 'ask' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: promise-wait.wasi -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
```maxon
function observe(mutates p Promise with ExitCode) returns bool
	return p.wait(WaitDeadline.none)
end 'observe'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/promise-wait/promise-wait.wasi.maxon:3:11: 'p.wait' lowers to the runtime entry 'rt.async.waitFor', which has no wasm32-wasi implementation
```
