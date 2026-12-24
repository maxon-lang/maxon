---
feature: http-responder
status: experimental
keywords: [http, server, responder, respondLater, linear, continuation, finalizer]
category: network
---

# HttpResponder

## Documentation

A handler that must consult a service defers its answer: `exchange.respondLater()` consumes the exchange and gives an
`HttpResponder` beside the `HttpAnswered` the handler returns, and whoever holds the responder answers the request
later, with `respond(answer)`, `respondWith(code, body:, contentType:)`, `fail(code)` or `abandon()`. The responder is a
[linear value](linear-types.md): each of those ends it, and every path consumes it exactly once. It is held in a local,
a parameter or a message argument that takes it `consumes`, and a type that holds one is linear too, so a service that
consults another service carries it in each continuation message.

An answer is a message to the connection that fails nowhere in the answering code: a failed send is the connection's,
which closes, and an answer to a connection that has ended goes nowhere. `HttpServer.serve` does not wait for a deferred
answer: the connection reads nothing more until the answer arrives, and there is no deadline for it.

## Tests

<!-- test: the-responder-travels-through-two-services-in-continuation-messages -->
<!-- procs: 1 -->
`Auth` passes the responder on to `Directory` in another message, and `Directory` answers. No message waits for the answer.
```maxon
typealias Looks = int(0 to 1000000)

service Directory has stopPolicy Drain
	var looked as Looks

	static function create() returns Self
		return Self{looked: 0}
	end 'create'

	export function lookup(mutates self, name String, consumes responder HttpResponder) has backlogPolicy Keep
		self.looked = try self.looked + 1 otherwise panic("out of range")
		responder.respondWith(StatusCode.ok, body: "found {name}", contentType: HttpFieldValue.plainText)
	end 'lookup'

	export function lookedUp() returns Looks
		return self.looked
	end 'lookedUp'
end 'Directory'

service Auth has stopPolicy Drain
	let directory as Directory.handle

	static function create(directory Directory.handle) returns Self
		return Self{directory: directory.clone()}
	end 'create'

	export function check(token String, consumes responder HttpResponder) has backlogPolicy Keep
		try self.directory.lookup(token.clone(), responder: responder) otherwise (e) 'busy'
			match consumes e 'why'
				serviceStopped(_, back) then back.fail(StatusCode.serviceUnavailable)
				cancelled(_, back) then back.fail(StatusCode.serviceUnavailable)
			end 'why'
		end 'busy'
	end 'check'
end 'Auth'

type AuthHandler implements HttpHandler
	let auth as Auth.handle

	static function create(auth Auth.handle) returns AuthHandler
		return AuthHandler{auth: auth.clone()}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let token = exchange.request.target().clone()
		let (responder, answered) = exchange.respondLater()
		try self.auth.check(token, responder: responder) otherwise (e) 'busy'
			match consumes e 'why'
				serviceStopped(_, back) then back.fail(StatusCode.serviceUnavailable)
				cancelled(_, back) then back.fail(StatusCode.serviceUnavailable)
			end 'why'
		end 'busy'
		return answered
	end 'handle'
end 'AuthHandler'

function answers(port NetworkPort) returns String
	let first = try HttpClient.get("http://127.0.0.1:{port}/alice") otherwise return "no answer to alice"
	let second = try HttpClient.get("http://127.0.0.1:{port}/bob") otherwise return "no answer to bob"
	return "{first.statusCode().number()} {first.body()} {second.statusCode().number()} {second.body()}"
end 'answers'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let directory = spawn Directory.create()
	let auth = spawn Auth.create(directory.handle)
	let serving = server.serve(freeze(AuthHandler.create(auth.handle)))
	let report = answers(port)
	serving.stop(1000)
	let looked = try await directory.lookedUp() otherwise panic("the directory answers")
	print("{report} looked={looked}\n")
	auth.stop()
	directory.stop()
	return 0
end 'main'
```
```stdout
200 found /alice 200 found /bob looked=2
```
```exitcode
0
```

<!-- test: a-responder-left-by-an-early-return-is-refused -->
A handler that defers its answer and then returns on a path that has not answered through the responder leaves a linear value unended, on that path alone.
```maxon
type HastyHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let skip = exchange.request.target() == "/skip"
		let (responder, answered) = exchange.respondLater()
		if skip 'skip'
			return answered
		end 'skip'
		responder.respondWith(StatusCode.ok, body: "hasty", contentType: HttpFieldValue.plainText)
		return answered
	end 'handle'
end 'HastyHandler'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let serving = server.serve(freeze(HastyHandler.create()))
	serving.stop(0)
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:15:4: 'responder' still holds its value at this 'return', which drops it, but 'HttpResponder' cannot be dropped ('HttpResponder' has a destructor); a 'HttpResponder' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: answering-twice-is-refused -->
Each way a responder answers ends it, so a second answer through the same responder reads a moved value.
```maxon
function answerTwice(consumes responder HttpResponder)
	responder.respondWith(StatusCode.ok, body: "first", contentType: HttpFieldValue.plainText)
	responder.respondWith(StatusCode.ok, body: "second", contentType: HttpFieldValue.plainText)
end 'answerTwice'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:4:2: use of moved value 'responder': its ownership moved to a destructor
```

<!-- test: a-type-that-holds-a-responder-cannot-be-dropped -->
A type that holds a responder in a field is itself a value that cannot be dropped, so a function that builds one and lets it go leaves the responder unanswered, which is refused where the value goes out of scope.
```maxon
type Parked
	var waiting as HttpResponder

	static function create(consumes responder HttpResponder) returns Self
		return Self{waiting: responder}
	end 'create'
end 'Parked'

function park(consumes responder HttpResponder)
	let parked = Parked.create(responder)
end 'park'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:11:2: 'parked' still holds its value when its scope ends, which drops it, but 'Parked' cannot be dropped ('Parked' holds 'HttpResponder' in its field 'waiting'; 'HttpResponder' has a destructor); a 'HttpResponder' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: a-handler-cannot-keep-its-exchange-in-a-container -->
A handler is given its exchange for one call, and the exchange holds the connection, so a function that takes it cannot keep it in a container: the container would hold what must be ended.
```maxon
typealias ExchangeArray = Array with HttpExchange

export function keep(consumes exchange HttpExchange)
	var kept = ExchangeArray.create(0)
	kept.push(exchange)
end 'keep'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/http-responder/a-handler-cannot-keep-its-exchange-in-a-container.maxon:5:2: 'kept' still holds its value when its scope ends, which drops it, but 'Array with HttpExchange' cannot be dropped ('Array with HttpExchange' holds 'HttpExchange' as its elements; 'HttpExchange' holds 'Wire' in its field 'held'; 'Wire' holds 'TcpClient' in its field 'client'; 'TcpClient' has a destructor); take each value out and end it, then end the empty collection with 'dropEmpty()', or move it on
```
