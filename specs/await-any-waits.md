---
feature: await-any-waits
status: experimental
keywords: [awaitAny, select, wait, yield, message, HttpClient, E3221]
category: concurrency
---

# `awaitAny` is a wait

## Documentation

`promises.awaitAny()` parks the caller until some promise of the array has completed, so a function that calls it yields. It is judged by its promises' origins, as `await` is: a promise that is the reply of a message the function sends, or a coroutine that waits on another party, makes the function wait on another party, and a message or spawn factory that does so is refused (E3221) because it would park while holding its own service; a coroutine that waits on no other party does not, so a message may select over coroutines it started itself. `main` and a plain coroutine hold nothing and may select.

A message body may make an `HttpClient` request: the client waits on no other party, so a request over `http` and one over `https` are both accepted there.

## Tests

<!-- test: await-any-waits.error.parallel-and-closure-waiters -->
```maxon
typealias Jobs = Array with Promise with ExitCode

function work() returns ExitCode
	return 1
end 'work'

function concurrent()
	var jobs = Jobs.create(0)
	jobs.push(async work())
	parallel i in 0 upto 2 'both'
		_ = jobs.awaitAny()
	end 'both'
end 'concurrent'

function captured()
	var jobs = Jobs.create(0)
	jobs.push(async work())
	let wait = function() gives jobs.awaitAny()
	_ = wait()
end 'captured'

function main() returns ExitCode
	concurrent()
	captured()
	return 0
end 'main'
```
```maxoncstderr
error E3963: specs/await-any-waits/await-any-waits.error.parallel-and-closure-waiters.maxon:12:7: the body of a parallel loop reads 'jobs' on several threads at once, and 'Promise with ExitCode' is a promise, whose coroutine belongs to the strand that started it; read what it needs into a value that crosses before the loop
error E3141: specs/await-any-waits/await-any-waits.error.parallel-and-closure-waiters.maxon:19:30: the closure would own 'jobs', and 'Array with (Promise with ExitCode)' holds 'Promise with ExitCode' as its elements: a promise's coroutine belongs to the green thread that started it, and a closure may be stored or sent anywhere while its type says nothing of what it owns. Await or cancel the promise before the closure, capture only the fields the closure reads, or pass the value to the closure's call as an argument
error E3210: specs/await-any-waits/await-any-waits.error.parallel-and-closure-waiters.maxon:19:30: function value for 'fn() returns ElementIndex' writes data it captured, but 'fn() returns ElementIndex' does not declare `mutates captures`
```

<!-- test: await-any-waits.error.a-message-that-selects-over-replies-is-refused -->
`select` sends a request to `Peer`, then parks on the array of replies while holding `Probe`'s own service.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Replies = Array with Promise with Integer

service Peer has stopPolicy Drain
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function ping() returns Integer
		return 1
	end 'ping'
end 'Peer'

service Probe has stopPolicy Drain
	var n as Integer

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	export function select(p Peer.handle) returns Integer
		var ps = Replies.create(0)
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
error E3221: specs/await-any-waits/await-any-waits.error.a-message-that-selects-over-replies-is-refused.maxon:25:2: the message 'select' may wait on another party while holding its own service: it keeps or awaits a reply of a service, waits for a service to end or for every other green thread, or starts a service whose factory throws; send the request with this service's handle and handle the reply in another message, and call through a function value or an interface only what a message may wait for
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

service Fetcher has stopPolicy Drain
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
		fetcher.stop()
		return 2
	end 'refused'
	print("fetched {length} bytes, peer {await peer}\n")
	try listener.close() otherwise ignore
	fetcher.stop()
	return 0
end 'main'
```
```stdout
fetched 5 bytes, peer served
```
```exitcode
0
```
