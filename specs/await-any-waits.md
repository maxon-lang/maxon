---
feature: await-any-waits
status: experimental
keywords: [awaitAny, select, wait, yield, message, modify, acquire, one-call open, HttpClient, E3221, E3205]
category: concurrency
---

# `awaitAny` is a wait

## Documentation

`promises.awaitAny()` parks the caller until some promise of the array has completed, so a function that calls it yields. It is judged by its promises' origins, as `await` is: a promise that is the reply of a message the function sends, or a coroutine that waits on another party, makes the function wait on another party, and a message or spawn factory that does so is refused (E3221) because it would park while holding its own service; a coroutine that waits on no other party does not, so a message may select over coroutines it started itself. Inside a `modify` block, a one-call open or an `acquire` block it is refused (E3205), directly or through a callee. `main` and a plain coroutine hold nothing and may select.

A message body may make an `HttpClient` request: the client waits on no other party, so a request over `http` and one over `https` are both accepted there.

## Tests

<!-- test: await-any-waits.error.a-message-that-selects-over-replies-is-refused -->
`select` sends a request to `Peer`, then parks on the array of replies while holding `Probe`'s own service.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Replies = Array with Promise with Integer

service Peer
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping() returns Integer
		return 1
	end 'ping'
end 'Peer'

service Probe
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function select(p Peer.handle) returns Integer
		let ps = Replies.create(0)
		ps.push(try p.ping() otherwise return 0)
		let ready = ps.awaitAny()
		let winner = try ps.remove(ready) otherwise return 0
		winner.cancel()
		return ready as Integer
	end 'select'
end 'Probe'

function main() returns ExitCode
	let probe = spawn Probe.create()
	let peer = spawn Peer.create()
	return 0
end 'main'
```
```maxoncstderr
error E3221: specs/await-any-waits/await-any-waits.error.a-message-that-selects-over-replies-is-refused.maxon:25:2: the message 'select' may wait on another party (it awaits a reply from a service, waits for one to end, starts one whose factory throws, or calls what may, or what the check cannot see) while holding its own service; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
```

<!-- test: await-any-waits.error.a-select-inside-a-modify-block-is-refused -->
<!-- skip: modify blocks are not supported in minimaxon -->
Another coroutine could run while the select parks, so `batch` may not stay open across it.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Tally = int(0 to u64.max)

typealias Jobs = Array with Promise with Integer

type Batch
	export var done as Tally

	static function create() returns Batch
		return Self{done: 0}
	end 'create'
end 'Batch'

function work(n Integer) returns Integer
	sleep(5)
	return n
end 'work'

function main() returns ExitCode
	let batch = Batch.create() as Batch
	let ps = Jobs.create(0)
	ps.push(async work(1))
	// TODO: modify blocks are not supported in minimaxon
	modify batch 'edit'
		let ready = ps.awaitAny()
		batch.done = batch.done + (ready as Tally)
	end 'edit'
	let winner = try ps.remove(0) otherwise return 1
	_ = await winner
	return 0
end 'main'
```
```maxoncstderr
error E3205: <fragment>:24:18: cannot wait inside 'edit'; another coroutine could run while 'batch' is open. Await before or after the block
```

<!-- test: await-any-waits.error.a-one-call-open-around-a-method-that-selects-is-refused -->
<!-- skip: language difference: the regions of maxon, its immutable, isolated and unique values and its modify blocks, are replaced by owned values, borrows and frozen values, so the rule behind the code does not exist (docs/DIFFERENCES.md: No alias subtyping (an alias implementing another), characters, region capabilities) -->
`spin` selects over its helper coroutines, which could not run while `slot` is open for the call.

```maxon
typealias Tally = int(0 to u64.max)

typealias Jobs = Array with Promise with Tally

type Slot
	var count as Tally

	static function create() returns Slot
		return Self{count: 0}
	end 'create'

	function spin() returns Tally
		let jobs = Jobs.create(0)
		jobs.push(async delayed())
		let ready = jobs.awaitAny()
		let winner = try jobs.remove(ready) otherwise return 0
		let got = await winner
		self.count = got
		return got
	end 'spin'
end 'Slot'

function delayed() returns Tally
	sleep(10)
	return 7
end 'delayed'

function runSlot(consumes slot Slot) returns Tally
	return slot.spin()
end 'runSlot'

function main() returns ExitCode
	let slot = Slot.create() as Slot
	let work = async runSlot(slot)
	let laps = await work
	print("laps={laps}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3205: <fragment>:31:14: cannot call 'spin' inside 'slot'; it may wait (it selects over promises whose coroutines it cannot see, at line 15). Call it before or after the block
```

<!-- test: await-any-waits.error.a-select-inside-an-acquire-block-is-refused -->
<!-- skip: language difference: the test pins a rule of maxon's regions on the states an acquire block holds, and the regions are replaced by owned values, borrows and frozen values, so the rule does not exist (docs/DIFFERENCES.md: maxon's codes for the rules of its regions are not raised) -->
An `acquire` block holds its services, so it may not park on a select.

```maxon
typealias Tally = int(0 to u64.max)

typealias Jobs = Array with Promise with Tally

service Ledger
	var total as Tally

	static function create(total Tally) returns Self
		return Self{total: total}
	end 'create'

	export function size() returns Tally
		return self.total
	end 'size'
end 'Ledger'

function delayed() returns Tally
	sleep(10)
	return 7
end 'delayed'

function work(s Ledger.handle) returns Tally
	// TODO: language difference: maxon's acquire block, which takes the states of several services at once, is dropped: states that share an invariant are one service (docs/DIFFERENCES.md: there is no acquire)
	acquire s 'held'
		let jobs = Jobs.create(0)
		jobs.push(async delayed())
		let ready = jobs.awaitAny()
		let winner = try jobs.remove(ready) otherwise return 0
		return await winner
	end 'held' otherwise 'stopped'
		return 0
	end 'stopped'
end 'work'

function main() returns ExitCode
	let ledger = spawn Ledger.create(10)
	print("{work(ledger)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3205: <fragment>:26:13: cannot wait inside 'held'; an acquire block holds its services and may not wait or acquire again. Await before or after the block
```

<!-- test: await-any-waits.a-select-over-coroutines-runs-in-main-and-in-a-plain-coroutine -->
`main` and `firstOf`, a coroutine of `main`, hold no service, so both may select. The index names the job that finished first, and awaiting every job afterwards drains the array.

```maxon
typealias Tally = int(0 to u64.max)

typealias Jobs = Array with Promise with Tally

function delayed(ms Tally, answer Tally) returns Tally
	sleep(ms as Milliseconds)
	return answer
end 'delayed'

function firstOf() returns Tally
	var jobs = Jobs.create(0)
	jobs.push(async delayed(200, answer: 1))
	jobs.push(async delayed(1, answer: 2))
	let ready = jobs.awaitAny()
	var sum = 0 as Tally
	for job in jobs.drain() 'eachJob'
		sum = try sum + await job otherwise panic("out of range")
	end 'eachJob'
	return try ready as Tally * 100 + sum otherwise panic("out of range")
end 'firstOf'

function main() returns ExitCode
	var jobs = Jobs.create(0)
	jobs.push(async delayed(200, answer: 3))
	jobs.push(async delayed(1, answer: 4))
	let ready = jobs.awaitAny()
	var sum = 0 as Tally
	for job in jobs.drain() 'eachJob'
		sum = try sum + await job otherwise panic("out of range")
	end 'eachJob'
	let inner = async firstOf()
	let innerAnswer = await inner
	print("main ready={ready} sum={sum} coroutine={innerAnswer}\n")
	return 0
end 'main'
```
```stdout
main ready=1 sum=7 coroutine=103
```
```exitcode
0
```

<!-- test: await-any-waits.a-message-body-may-make-an-http-request -->
`fetch` runs in `Fetcher`'s message body and makes an `HttpClient` request over `http` to a peer coroutine of `main`. The client reaches no wait, so the message is accepted.

```maxon
typealias Tally = int(0 to u64.max)

let RequestBytes = 4096

service Fetcher
	var seen as Tally

	static function create() returns Self
		return Self{seen: 0}
	end 'create'

	export function fetch(mutates self, url String) returns Tally
		let response = try HttpClient.get(url) otherwise return 0
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return response.body().byteLength() as Tally
	end 'fetch'
end 'Fetcher'

function answer(mutates listener TcpListener) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	_ = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	_ = try conn.send("HTTP/1.1 200 OK\r\nContent-Length: 5\r\nConnection: close\r\n\r\nhello") otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	try conn.close() otherwise ignore
	return "served"
end 'answer'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let port = listener.port()
	let peer = async answer(listener)
	let fetcher = spawn Fetcher.create()
	let length = try await fetcher.fetch("http://127.0.0.1:{port}/") otherwise 'refused'
		peer.cancel()
		try listener.close() otherwise ignore
		fetcher.handle.shutdown()
		fetcher.wait()
		return 2
	end 'refused'
	print("fetched {length} bytes, peer {await peer}\n")
	try listener.close() otherwise ignore
	fetcher.handle.shutdown()
	fetcher.wait()
	return 0
end 'main'
```
```stdout
fetched 5 bytes, peer served
```
```exitcode
0
```
