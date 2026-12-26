---
feature: http-server
status: experimental
keywords: [http, server, listener, request, response, network]
category: network
---

# HttpServer

## Documentation

HTTP/1.1 server for answering requests over TCP connections, on the same green-thread scheduler
`TcpListener` and `HttpClient` run on.

**Types:**
- `HttpServer` — a bound listener; `serve` hands each connection to a service of its own, and `bindTls` serves HTTPS (`specs/http-tls.md`)
- `HttpHandler` — the interface `serve` calls for each request; it answers through the `HttpExchange` it is handed
- `HttpExchange` — one request (`request`, a `RequestHead`, and `requestBody`) and the connection it is owed on; each way to answer consumes it and gives the `HttpAnswered` the handler returns
- `ServerConfig` — the caps and deadlines a server runs under
- `HttpServing` — what `serve` gives back, ended by `stop`

**Quick usage:**

```text
type HelloHandler implements HttpHandler
	let greeting as String

	static function create(greeting String) returns Self
		return Self{greeting: greeting}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: greeting, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'HelloHandler'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 8080) otherwise return 1
	let serving = server.serve(freeze(HelloHandler.create("hello\n")))
	serving.stop(1000)

	return 0
end 'main'
```

**The HTTP/1.1 subset this server implements:**
- A body is read by its `Content-Length` or decoded from `Transfer-Encoding: chunked`, and handed to the handler whole
- A connection is kept alive after an answer unless the request said `Connection: close`, was HTTP/1.0 without `keep-alive`, or was refused; requests pipelined on one connection are answered in order
- `Expect: 100-continue` is answered `100 Continue` once the body is waited for
- TLS is `HttpServer.bindTls`, which runs each connection's handshake before its request is read

**Limits, and the status each one answers with.** `ServerConfig.create()` is `maxHeadBytes` 32768,
`maxBodyBytes` 1048576, `headDeadlineMs` 10000, `bodyDeadlineMs` 60000 and `writeDeadlineMs` 60000. A request that
breaks one is answered on its connection, which is then closed, and goes no further:

| condition | status |
|---|---|
| no request line, a header line with no `:`, no `Host`, a `Host` that is not a host and an optional port, or a `Content-Length` that is repeated | 400 |
| a head longer than `maxHeadBytes` | 431 |
| a request line longer than `maxRequestLineBytes` | 414 |
| `Content-Length` above `maxBodyBytes` | 413 |
| a head or a body not arrived within `headDeadlineMs` or `bodyDeadlineMs` | 408 |
| an unknown method, or a transfer coding other than `chunked` before a last `chunked` | 501 |
| an HTTP version other than 1 | 505 |

A connection that sent no byte of a head by its deadline is closed with nothing sent. A connection that is refused leaves the
server serving. `stop` ends the listener and every connection and returns when they have ended.

**A header line without a colon is malformed on BOTH sides.** The client shares this server's header
parsing, so `HttpClient` reading a response that carries such a line throws `HttpError.invalidResponse`
rather than dropping the line.

## Tests

### A GET round trip

The floor every other case stands on: a server green thread bound on a kernel-chosen loopback port, the
real `HttpClient` as the peer, and the method, path and query the handler read reported back through the
body.

<!-- test: http-server.get-round-trip -->
<!-- procs: 1 -->
```maxon
type DescribingHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let parts = exchange.request.target().split("?")
		let path = try parts.get(0) otherwise "no-path"
		let query = try parts.get(1) otherwise "none"
		let described = "{exchange.request.method.name} {path} {query}"
		return exchange.respondWith(StatusCode.ok, body: described, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'DescribingHandler'

function fetched(boundPort NetworkPort) returns String
	let response = try HttpClient.get("http://127.0.0.1:{boundPort}/hello?q=1") otherwise (e) 'failed'
		return "failed {e.name}\n"
	end 'failed'
	let connection = try response.header("connection") otherwise "absent"
	return "status={response.statusCode().number()} body={response.body()} connection={connection}\n"
end 'fetched'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(DescribingHandler.create()))
	print(fetched(boundPort))
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=200 body=get /hello q=1 connection=close
```
```exitcode
0
```

### A server on the IPv6 loopback

`HttpServer.bind("::1", port:)` listens on the IPv6 loopback and the real `HttpClient` reaches it by the bracketed
URL. The `Host` field arrives bracketed, so the URL the handler builds from it and the target has the bare address
as `host()` and the brackets in `authorityHost()`.

<!-- test: http-server.an-ipv6-loopback-server-answers-a-bracketed-url -->
<!-- host: ipv6 -->
<!-- procs: 1 -->
```maxon
function hostOf(head RequestHead) returns String
	return match head.field(HttpFieldName.host) 'lookup'
		found(value) gives value.clone()
		absent gives "no-host"
	end 'lookup'
end 'hostOf'

function describe(head RequestHead) returns String
	let url = try URL.parse("http://{hostOf(head)}{head.target()}") otherwise return "no-url"
	let host = try url.host() otherwise "no-host"
	let authorityHost = try url.authorityHost() otherwise "no-host"
	return "host={host} authorityHost={authorityHost} path={url.path}"
end 'describe'

type DescribingHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let described = describe(exchange.request)
		return exchange.respondWith(StatusCode.ok, body: described, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'DescribingHandler'

function fetched(boundPort NetworkPort) returns String
	let response = try HttpClient.get("http://[::1]:{boundPort}/hello") otherwise (e) 'failed'
		return "failed {e.name}\n"
	end 'failed'
	return "status={response.statusCode().number()} body={response.body()}\n"
end 'fetched'

function main() returns ExitCode
	let server = try HttpServer.bind("::1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(DescribingHandler.create()))
	print(fetched(boundPort))
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=200 body=host=::1 authorityHost=[::1] path=/hello
```
```exitcode
0
```

### A POST body arrives whole

⚠ **A BODY LARGER THAN ONE READ IS THE POINT.** A server that answered after its first read would be
right about every short body and wrong about every real one, so the handler answers the byte COUNT it
received and the case pins it against the count the client sent.

<!-- test: http-server.post-body-arrives-whole -->
<!-- procs: 1 -->
```maxon
let ChunkText = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123"

let ChunkCount = 320

function bigBody() returns String
	var body = ""
	var written = 0 as Count
	while written < ChunkCount 'fill'
		body = "{body}{ChunkText}"
		written = written + 1
	end 'fill'
	return body
end 'bigBody'

type CountingHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let received = exchange.requestBody.count()
		return exchange.respondWith(StatusCode.ok, body: "{received}", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'CountingHandler'

function posted(boundPort NetworkPort) returns String
	let sent = bigBody()
	let response = try HttpClient.post("http://127.0.0.1:{boundPort}/upload", body: sent) otherwise (e) 'failed'
		return "failed {e.name}\n"
	end 'failed'
	let agreed = response.body() == "{sent.byteLength()}"
	return "status={response.statusCode().number()} agreed={agreed} sent={sent.byteLength()}\n"
end 'posted'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(CountingHandler.create()))
	print(posted(boundPort))
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=200 agreed=true sent=21120
```
```exitcode
0
```

### Request headers are case-insensitive

<!-- test: http-server.request-headers-are-case-insensitive -->
<!-- procs: 1 -->
```maxon
function valueOf(head RequestHead, name HttpFieldName) returns String
	return match head.field(name) 'lookup'
		found(value) gives value.clone()
		absent gives "absent"
	end 'lookup'
end 'valueOf'

type TagHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let lower = valueOf(exchange.request, name: HttpFieldName from "x-maxon-tag")
		let upper = valueOf(exchange.request, name: HttpFieldName from "X-MAXON-TAG")
		return exchange.respondWith(StatusCode.ok, body: "{lower}/{upper}", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'TagHandler'

function tagged(boundPort NetworkPort) returns String
	var request = try HttpRequest.create(HttpMethod.get, url: "http://127.0.0.1:{boundPort}/tagged") otherwise return "the request was refused\n"
	try request.setHeader("X-Maxon-Tag", value: "mixed") otherwise panic("the tag is a field a head may carry")
	let response = try HttpClient.send(request) otherwise (e) 'failed'
		return "failed {e.name}\n"
	end 'failed'
	return "body={response.body()}\n"
end 'tagged'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(TagHandler.create()))
	print(tagged(boundPort))
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
body=mixed/mixed
```
```exitcode
0
```

### Repeated request headers are combined in order

<!-- test: http-server.repeated-request-headers-are-combined-in-order -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

type AcceptHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let accepted = match exchange.request.field(HttpFieldName.accept) 'lookup'
			found(value) gives value.clone()
			absent gives "absent"
		end 'lookup'
		return exchange.respondWith(StatusCode.ok, body: accepted, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'AcceptHandler'

function seen(boundPort NetworkPort) returns String
	var client = try TcpClient.connect("127.0.0.1", port: boundPort) otherwise return "connect-failed"
	_ = try client.send("GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nAccept: text/html\r\nX-Other: 1\r\nACCEPT: text/plain\r\n\r\n") otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	let answer = String.from(heard)
	let parts = answer.split("\r\n\r\n")
	return (try parts.get(1) otherwise "no-body").clone()
end 'seen'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(AcceptHandler.create()))
	print("accept={seen(boundPort)}\n")
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
accept=text/html, text/plain
```
```exitcode
0
```

### A header block past the cap answers 431

⚠ **THE CLIENT HERE IS A RAW SOCKET, BECAUSE `HttpClient` CANNOT PRODUCE THIS INPUT.** The malformed
and oversize requests below are all ones a conforming client will not send, so the peer writes the
bytes itself and reads the status code back out of the status line as text. The status code is the only
thing pinned; the reason phrase is not, because a phrase is prose and a code is the protocol.

<!-- test: http-server.oversize-headers-answer-431 -->
<!-- procs: 1 -->
```maxon
let HeaderCap = 4096

let PadLines = 400

let ReadBufferBytes = 4096

type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "served", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	return statusCodeOf(String.from(heard))
end 'shout'

function oversizeHeaderBlock() returns String
	var block = "GET / HTTP/1.1\r\nHost: 127.0.0.1\r\n"
	var written = 0 as Count
	while written < PadLines 'pad'
		block = "{block}X-Pad-{written}: aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\r\n"
		written = written + 1
	end 'pad'
	return "{block}\r\n"
end 'oversizeHeaderBlock'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	var config = ServerConfig.create()
	config.maxHeadBytes = HeaderCap
	let port = server.port()
	let serving = server.serve(freeze(PlainHandler.create()), config: config)
	print("status={shout(port, block: oversizeHeaderBlock())}\n")
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=431
```
```exitcode
0
```

### A Content-Length past the cap answers 413

The cap is checked against the DECLARED length, before the body is read, so a client that announced two
megabytes and sent four bytes is still refused.

<!-- test: http-server.oversize-body-answers-413 -->
<!-- procs: 1 -->
```maxon
let DeclaredBodyBytes = 2000000

let ReadBufferBytes = 4096

type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "served", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	return statusCodeOf(String.from(heard))
end 'shout'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let serving = server.serve(freeze(PlainHandler.create()))
	print("status={shout(port, block: "POST /upload HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Length: {DeclaredBodyBytes}\r\n\r\nabcd")}\n")
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=413
```
```exitcode
0
```

### A silent client is closed with nothing and the server serves on

<!-- test: http-server.a-silent-client-is-closed-with-nothing-and-the-server-serves-on -->
<!-- procs: 1 -->
```maxon
let SilentHeadDeadlineMs = 300

let ReadBufferBytes = 4096

type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "second", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function saySilence(port NetworkPort) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	if heard.isEmpty() 'closedSilently'
		return "closed-with-nothing"
	end 'closedSilently'
	return statusCodeOf(String.from(heard))
end 'saySilence'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	var config = ServerConfig.create()
	config.headDeadlineMs = SilentHeadDeadlineMs
	let port = server.port()
	let serving = server.serve(freeze(PlainHandler.create()), config: config)
	let silent = saySilence(port)
	let response = try HttpClient.get("http://127.0.0.1:{port}/after") otherwise 'unanswered'
		serving.stop(1000)
		return 2
	end 'unanswered'
	print("silent={silent} second={response.statusCode().number()} body={response.body()}\n")
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
silent=closed-with-nothing second=200 body=second
```
```exitcode
0
```

### A malformed request line answers 400

<!-- test: http-server.a-malformed-request-line-answers-400 -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "served", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	return statusCodeOf(String.from(heard))
end 'shout'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let serving = server.serve(freeze(PlainHandler.create()))
	print("status={shout(port, block: "GARBAGE\r\n\r\n")}\n")
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=400
```
```exitcode
0
```

### A header line without a colon is malformed, on both sides

⭐ **ONE PROGRAM, TWO DIRECTIONS.** The shared header parser is what makes this one change: a request
carrying such a line is answered 400 and a RESPONSE carrying one is `HttpError.invalidResponse`.
A case that only asserted the server half would leave the client free to go on dropping the line.

<!-- test: http-server.a-header-line-without-a-colon-is-malformed -->
<!-- procs: 1 -->
```maxon
typealias Served = int(0 to 9)

let ReadBufferBytes = 4096

type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "served", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	return statusCodeOf(String.from(heard))
end 'shout'

function answerWithABadHeaderLine(mutates listener TcpListener) returns Served
	var connection = try listener.accept() otherwise return 1
	_ = try connection.readSome(ReadBufferBytes) otherwise 'unread'
		try connection.close() otherwise ignore
		return 2
	end 'unread'
	_ = try connection.send("HTTP/1.1 200 OK\r\nContent-Length: 2\r\nBadHeaderLine\r\n\r\nhi") otherwise 'unsent'
		try connection.close() otherwise ignore
		return 4
	end 'unsent'
	try connection.close() otherwise ignore
	return 3
end 'answerWithABadHeaderLine'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let serverPort = server.port()
	let serving = server.serve(freeze(PlainHandler.create()))
	let status = shout(serverPort, block: "GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nBadHeaderLine\r\n\r\n")
	serving.stop(1000)
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 2
	let listenerPort = listener.port()
	let clientPeer = async answerWithABadHeaderLine(listener)
	var clientSaw = "accepted-a-bad-header-line"
	if let response = try HttpClient.get("http://127.0.0.1:{listenerPort}/") 'answered'
		clientSaw = "status {response.statusCode().number()}"
	end 'answered' else (e) 'refused'
		clientSaw = e.name
	end 'refused'
	let answered = await clientPeer
	try listener.close() otherwise ignore
	print("status={status} clientSaw={clientSaw} answered={answered}\n")
	return 0
end 'main'
```
```stdout
status=400 clientSaw=invalidResponse answered=3
```
```exitcode
0
```

### A head block sent one byte at a time is parsed

The terminator is searched for only in what arrived since the last read, plus the three bytes before it,
so a `\r\n\r\n` split across reads must still be found. The client sends every character of the head as
its own `send` (a `\r\n` is one character, so the terminator arrives as two), and yields between them so
the server's reads come in pieces.

<!-- test: http-server.a-head-block-sent-one-byte-at-a-time-is-parsed -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

let TrickledHead = "GET /trickled HTTP/1.1\r\nHost: 127.0.0.1\r\nX-Note: split\r\n\r\n"

let NoteField = HttpFieldName from "X-Note"

type NotingHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let note = match exchange.request.field(NoteField) 'lookup'
			found(value) gives value.clone()
			absent gives "absent"
		end 'lookup'
		print("path={exchange.request.target()} note={note}\n")
		return exchange.respondWith(StatusCode.ok, body: "served", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'NotingHandler'

function trickle(port NetworkPort) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	for b in TrickledHead.toByteArray() 'eachByte'
		var one = ByteArray.create(0)
		one.push(b)
		_ = try client.send(String.from(one)) otherwise 'unsent'
			try client.close() otherwise ignore
			return "send-failed"
		end 'unsent'
		Scheduler.yield()
	end 'eachByte'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	let answer = String.from(heard)
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'trickle'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(NotingHandler.create()))
	let status = trickle(boundPort)
	serving.stop(1000)
	print("status={status}\n")
	return 0
end 'main'
```
```stdout
path=/trickled note=split
status=200
```
```exitcode
0
```

### A request the server cannot read one way answers 400, and a head past the cap answers 431

A request with no `Host`, a target that is not a path, a `Content-Length` spelled twice with two
values and a `Host` spelled twice leave the server no single reading of the request, so each is refused. A head
block whose terminator arrives in the same read that crosses the cap is still over the cap.

<!-- test: http-server.an-ambiguous-request-answers-400 -->
<!-- procs: 1 -->
```maxon
let HeadCap = 160

let ReadBufferBytes = 4096

type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "served", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	return statusCodeOf(String.from(heard))
end 'shout'

function paddedHead() returns String
	var head = "GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nX-Pad: "
	while head.byteLength() <= HeadCap 'pad'
		head = "{head}aaaaaaaaaa"
	end 'pad'
	return "{head}\r\n\r\n"
end 'paddedHead'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	var config = ServerConfig.create()
	config.maxHeadBytes = HeadCap
	let port = server.port()
	let serving = server.serve(freeze(PlainHandler.create()), config: config)
	let blocks = ["GET / HTTP/1.1\r\n\r\n", "GET @127.0.0.1/ HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n", "POST / HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Length: 2\r\nContent-Length: 3\r\n\r\nhi", "GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nHost: 127.0.0.1\r\n\r\n", paddedHead()]
	for block in blocks 'eachBlock'
		print("status={shout(port, block: block.clone())}\n")
	end 'eachBlock'
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=400
status=400
status=400
status=400
status=431
```
```exitcode
0
```

### A stop ends the serving and releases the port, and a closed server is not served

<!-- test: http-server.stop-ends-serve-and-releases-the-port -->
<!-- procs: 1 -->
```maxon
type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "serving", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function answered(boundPort NetworkPort) returns String
	let response = try HttpClient.get("http://127.0.0.1:{boundPort}/first") otherwise (e) 'failed'
		return "first failed {e.name}"
	end 'failed'
	return "status={response.statusCode().number()} body={response.body()}"
end 'answered'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(PlainHandler.create()))
	let first = answered(boundPort)
	serving.stop(1000)
	let later = try HttpClient.get("http://127.0.0.1:{boundPort}/second") otherwise (e) 'refused'
		print("{first} later={e.name}\n")
		return 0
	end 'refused'
	print("later answered {later.statusCode().number()}\n")
	return 3
end 'main'
```
```stdout
status=200 body=serving later=connectFailed
```
```exitcode
0
```

<!-- test: http-server.error.a-server-passed-on-after-its-close-is-refused -->
<!-- procs: 1 -->
```maxon
type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "unused", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	server.close()
	let serving = server.serve(freeze(PlainHandler.create()))
	serving.stop(1000)
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:19:16: use of moved value 'server': its ownership moved to a destructor
```

### A `Host` that is not an authority answers 400

<!-- test: http-server.a-host-that-is-not-an-authority-answers-400 -->
<!-- procs: 1 -->
```maxon
type PublicHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "public", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PublicHandler'

function statusFor(port NetworkPort, host String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send("GET /public HTTP/1.1\r\nHost: {host}\r\nConnection: close\r\n\r\n") otherwise panic("send failed")
	var answer = ""
	while not answer.contains("\r\n") 'statusLine'
		let part = try client.readSome(4096) otherwise panic("read failed")
		if part.count() == 0 then panic("missing status line")
		answer = "{answer}{String.from(part)}"
	end 'statusLine'
	try client.close() otherwise ignore
	let words = answer.split(" ")
	return (try words.get(1) otherwise panic("missing status code")).clone()
end 'statusFor'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let serving = server.serve(freeze(PublicHandler.create()))
	for host in ["127.0.0.1:99999", "127.0.0.1:8x", "[::1", "[1:2:3:4:5:6:7:8:9]", "[1::2::3]", "[::1]x", "127.0.0.1:65535", "[1:2:3:4:5:6:7:8]", "[1::2:3]"] 'authorities'
		print("{host} {statusFor(port, host: host)}\n")
	end 'authorities'
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
127.0.0.1:99999 400
127.0.0.1:8x 400
[::1 400
[1:2:3:4:5:6:7:8:9] 400
[1::2::3] 400
[::1]x 400
127.0.0.1:65535 200
[1:2:3:4:5:6:7:8] 200
[1::2:3] 200
```
```exitcode
0
```

### A host that is a host is served, and one that is not answers 400

<!-- test: http-server.a-host-that-is-a-host-is-served-and-one-that-is-not-answers-400 -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

function hostOf(head RequestHead) returns String
	return match head.field(HttpFieldName.host) 'lookup'
		found(value) gives value.clone()
		absent gives "absent"
	end 'lookup'
end 'hostOf'

type HostHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let seen = "{hostOf(exchange.request)} {exchange.request.target()}"
		return exchange.respondWith(StatusCode.ok, body: seen, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'HostHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	let answer = String.from(heard)
	let parts = answer.split("\r\n\r\n")
	let body = (try parts.get(1) otherwise "").clone()
	if body.isEmpty() 'bare'
		return "status={statusCodeOf(answer)}"
	end 'bare'
	return "status={statusCodeOf(answer)} [{body}]"
end 'shout'

function requestFor(host String, target String) returns String
	return "GET {target} HTTP/1.1\r\nHost: {host}\r\n\r\n"
end 'requestFor'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let serving = server.serve(freeze(HostHandler.create()))
	let blocks = [requestFor("x/admin?", target: "/public"), requestFor("x#frag", target: "/public"), requestFor("user@x", target: "/public"), requestFor("a b", target: "/public"), requestFor("", target: "/public"), requestFor("x", target: "/a%2"), requestFor("x", target: "/a#b"), requestFor("x", target: "/a b"), requestFor("x", target: "*"), requestFor("[::1]:8080", target: "/public"), requestFor("[::ffff:127.0.0.1]", target: "/public"), requestFor("[v1.fe80::a+en1]", target: "/public"), requestFor("exa%41mple.com", target: "/public"), requestFor("x:", target: "/p?q=/x?y")]
	for block in blocks 'eachBlock'
		print("{shout(port, block: block.clone())}\n")
	end 'eachBlock'
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=400
status=400
status=400
status=400
status=400
status=200 [x /a%2]
status=200 [x /a#b]
status=400
status=400
status=200 [[::1]:8080 /public]
status=200 [[::ffff:127.0.0.1] /public]
status=200 [[v1.fe80::a+en1] /public]
status=200 [exa%41mple.com /public]
status=200 [x: /p?q=/x?y]
```
```exitcode
0
```

### A header name is a token, and a folded line is joined

<!-- test: http-server.a-header-name-is-a-token-and-a-folded-line-is-refused -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

function fieldText(head RequestHead, name HttpFieldName) returns String
	return match head.field(name) 'lookup'
		found(value) gives value.clone()
		absent gives "absent"
	end 'lookup'
end 'fieldText'

type TightHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let body = String.from(exchange.requestBody)
		let folded = fieldText(exchange.request, name: HttpFieldName from "x-folded")
		let tight = fieldText(exchange.request, name: HttpFieldName from "x-tight")
		var seen = "target={exchange.request.target()}"
		if not body.isEmpty() 'hasBody'
			seen = "body={body}"
		end 'hasBody' else if folded != "absent" 'hasFolded'
			seen = "x-folded={folded}"
		end 'hasFolded' else if tight != "absent" 'hasTight'
			seen = "x-tight={tight}"
		end 'hasTight'
		return exchange.respondWith(StatusCode.ok, body: seen, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'TightHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function formatAnswer(answer String) returns String
	let parts = answer.split("\r\n\r\n")
	let body = (try parts.get(1) otherwise "").clone()
	if body.isEmpty() 'bare'
		return "status={statusCodeOf(answer)}"
	end 'bare'
	return "status={statusCodeOf(answer)} [{body}]"
end 'formatAnswer'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	return formatAnswer(String.from(heard))
end 'shout'

function shoutPipelined(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	try client.setReadDeadline(5000) otherwise ignore
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	var all = ByteArray.create(0)
	while true 'reading'
		let chunk = try client.readSome(ReadBufferBytes) otherwise break 'reading'
		if chunk.isEmpty() then break 'reading'
		all.append(chunk)
	end 'reading'
	try client.close() otherwise ignore
	let raw = String.from(all)
	let pieces = raw.split("HTTP/1.1 ")
	var summary = ""
	for i in 1 upto pieces.count() 'each'
		let answer = "HTTP/1.1 {pieces.get(i)}"
		let formatted = formatAnswer(answer)
		summary = "{summary} + {formatted}" if not summary.isEmpty() else formatted
	end 'each'
	return summary
end 'shoutPipelined'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let serving = server.serve(freeze(TightHandler.create()))
	let blocks = ["POST / HTTP/1.1\r\nHost: x\r\nTransfer-Encoding : chunked\r\n\r\n4\r\nabcd\r\n0\r\n\r\n", "POST / HTTP/1.1\r\nHost: x\r\nContent-Length : 5\r\n\r\nhello", "GET / HTTP/1.1\r\nHost : a\r\nHost: b\r\n\r\n", "GET / HTTP/1.1\r\nHost: x\r\nX-Folded: a\r\n b\r\n\r\n", "GET / HTTP/1.1\r\n Host: x\r\n\r\n", "GET / HTTP/1.1\r\nHost: x\r\nX-B@d: 1\r\n\r\n", "GET / HTTP/1.1\r\nHost: x\r\nX-Nul: a\x00b\r\n\r\n", "GET / HTTP/1.1\r\nHost: x\r\nX-Tight:packed\t \r\n\r\n"]
	for block in blocks 'eachBlock'
		print("{shout(port, block: block.clone())}\n")
	end 'eachBlock'
	let next = "GET /next HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n"
	let pipelined = ["GET /first HTTP/1.1\r\nHost: x\r\nX-Folded: a\r\n b\r\n\r\n{next}", "POST /first HTTP/1.1\r\nHost: x\r\nContent-Length:\r\n 2\r\n\r\nhi{next}", "GET /first HTTP/1.1\r\n Host: x\r\n\r\n{next}"]
	for block in pipelined 'eachPipelined'
		print("{shoutPipelined(port, block: block.clone())}\n")
	end 'eachPipelined'
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=400
status=400
status=400
status=200 [x-folded=a b]
status=400
status=400
status=400
status=200 [x-tight=packed]
status=200 [x-folded=a b] + status=200 [target=/next]
status=200 [body=hi] + status=200 [target=/next]
status=400
```
```exitcode
0
```

### The request line is read to its grammar

<!-- test: http-server.the-request-line-is-read-to-its-grammar -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

type LineHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let seen = "{exchange.request.method.name} {exchange.request.target()} [{String.from(exchange.requestBody)}]"
		return exchange.respondWith(StatusCode.ok, body: seen, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'LineHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	let answer = String.from(heard)
	let parts = answer.split("\r\n\r\n")
	let body = (try parts.get(1) otherwise "").clone()
	if body.isEmpty() 'bare'
		return "status={statusCodeOf(answer)}"
	end 'bare'
	return "status={statusCodeOf(answer)} [{body}]"
end 'shout'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let serving = server.serve(freeze(LineHandler.create()))
	let blocks = ["GET /a b HTTP/1.1\r\nHost: x\r\n\r\n", "GET  / HTTP/1.1\r\nHost: x\r\n\r\n", "GET / HTTP/1.1 \r\nHost: x\r\n\r\n", "GET / FTP/1.1\r\nHost: x\r\n\r\n", "GET / HTTP/1.10\r\nHost: x\r\n\r\n", "G(T / HTTP/1.1\r\nHost: x\r\n\r\n", "GET / HTTP/2.0\r\nHost: x\r\n\r\n", "get / HTTP/1.1\r\nHost: x\r\n\r\n", "BREW / HTTP/1.1\r\nHost: x\r\n\r\n", "POST / HTTP/1.1\r\nHost: x\r\nContent-Length: -0\r\n\r\n", "POST / HTTP/1.1\r\nHost: x\r\nContent-Length: +2\r\n\r\nhi", "POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 2 2\r\n\r\nhi", "POST / HTTP/1.1\r\nHost: x\r\nContent-Length: 99999999999999999999999999\r\n\r\nhi", "GET /old HTTP/1.0\r\nHost: x\r\n\r\n", "POST /form HTTP/1.1\r\nHost: x\r\nContent-Length: 2\r\n\r\nhi"]
	for block in blocks 'eachBlock'
		print("{shout(port, block: block.clone())}\n")
	end 'eachBlock'
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=400
status=400
status=400
status=400
status=400
status=400
status=505
status=501
status=501
status=400
status=400
status=400
status=400
status=200 [get /old []]
status=200 [post /form [hi]]
```
```exitcode
0
```

### A HEAD response carries no body

<!-- test: http-server.a-head-response-carries-no-body -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

type HelloHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "hello", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'HelloHandler'

function everythingFrom(mutates client TcpClient) returns String
	var answer = ""
	var open = true
	while open 'untilClosed'
		if let chunk = try client.readSome(ReadBufferBytes) 'more'
			answer = "{answer}{String.from(chunk)}"
			open = not chunk.isEmpty()
		end 'more' else 'closed'
			open = false
		end 'closed'
	end 'untilClosed'
	return answer
end 'everythingFrom'

function headAnswered(boundPort NetworkPort) returns String
	var client = try TcpClient.connect("127.0.0.1", port: boundPort) otherwise return "connect-failed\n"
	_ = try client.send("HEAD /h HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n") otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed\n"
	end 'unsent'
	let answer = everythingFrom(client)
	try client.close() otherwise ignore
	let parts = answer.split("\r\n\r\n")
	let head = try parts.get(0) otherwise "no-head"
	let body = try parts.get(1) otherwise "no-body"
	var length = "absent"
	for line in head.split("\r\n") 'eachLine'
		if line.toLower().startsWith("content-length:") 'theLength'
			length = line.clone()
		end 'theLength'
	end 'eachLine'
	return "{length} body=[{body}]\n"
end 'headAnswered'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(HelloHandler.create()))
	print(headAnswered(boundPort))
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
Content-Length: 5 body=[]
```
```exitcode
0
```

### A handler that returns without answering is refused

<!-- test: http-server.error.a-handler-that-returns-without-answering-is-refused -->
A handler answers through the exchange it is handed and returns the `HttpAnswered` the answer gives, so a path that
returns without answering has no value to return and leaves the exchange unended.
```maxon
let SilentPath = "/silent"

type ForgetfulHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		if exchange.request.target() != SilentPath 'answers'
			return exchange.respondWith(StatusCode.ok, body: "remembered", contentType: HttpFieldValue.plainText)
		end 'answers'
	end 'handle'
end 'ForgetfulHandler'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let serving = server.serve(freeze(ForgetfulHandler.create()))
	serving.stop(1000)
	return 0
end 'main'
```
```maxoncstderr
error E3013: <fragment>:13:11: missing return statement: 'handle'
```

### `serve` answers a protocol fault and serves on

<!-- test: http-server.serve-answers-a-protocol-fault-and-serves-on -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "after", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function refusedOf(boundPort NetworkPort) returns String
	var client = try TcpClient.connect("127.0.0.1", port: boundPort) otherwise return "connect-failed"
	_ = try client.send("GARBAGE\r\n\r\n") otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let refusal = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	return statusCodeOf(String.from(refusal))
end 'refusedOf'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(PlainHandler.create()))
	let refused = refusedOf(boundPort)
	let response = try HttpClient.get("http://127.0.0.1:{boundPort}/next") otherwise 'unanswered'
		serving.stop(1000)
		return 4
	end 'unanswered'
	serving.stop(1000)
	print("refused={refused} next={response.statusCode().number()} body={response.body()}\n")
	return 0
end 'main'
```
```stdout
refused=400 next=200 body=after
```
```exitcode
0
```

### A 408 reaches a peer that is still sending

<!-- test: http-server.a-408-reaches-a-peer-that-is-still-sending -->
<!-- procs: 1 -->
```maxon
let ReadDeadlineMs = 500

let TrickleIntervalMs = 100

let ReadBufferBytes = 4096

let HeadStart = "GET /slow HTTP/1.1\r\nHost: 127.0.0.1\r\nX-Pad: "

type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "served", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function trickle(consumes client TcpClient) returns String
	var client = client
	_ = try client.send(HeadStart) otherwise 'headUnsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'headUnsent'
	while true 'trickling'
		sleep(TrickleIntervalMs)
		_ = try client.send("a") otherwise 'padUnsent'
			try client.close() otherwise ignore
			return "send-failed"
		end 'padUnsent'
		try client.setReadDeadline(1) otherwise 'undeadlined'
			try client.close() otherwise ignore
			return "deadline-failed"
		end 'undeadlined'
		if let answer = try client.readSome(ReadBufferBytes) 'heard'
			try client.close() otherwise ignore
			return statusCodeOf(String.from(answer))
		end 'heard' else (e) 'notYet'
			var ended = false
			match e 'cause'
				timedOut then ended = false
				failed or
				closed or
				outputHeld or
				secure or
				compressed then ended = true
			end 'cause'
			if ended 'peerEnded'
				try client.close() otherwise ignore
				return e.name
			end 'peerEnded'
		end 'notYet'
	end 'trickling'
end 'trickle'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	var config = ServerConfig.create()
	config.headDeadlineMs = ReadDeadlineMs
	let port = server.port()
	let serving = server.serve(freeze(PlainHandler.create()), config: config)
	let client = try TcpClient.connect("127.0.0.1", port: port) otherwise 'unconnected'
		serving.stop(1000)
		return 2
	end 'unconnected'
	print("status={trickle(client)}\n")
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=408
```
```exitcode
0
```

### A 413 reaches a peer that is still sending its body

<!-- test: http-server.a-413-reaches-a-peer-that-is-still-sending-its-body -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

let DeclaredBodyBytes = 2000000

let SentBodyChunks = 3200

let BodyChunk = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123"

type PlainHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "served", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'PlainHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function oversizeRequest() returns String
	var block = "POST /upload HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Length: {DeclaredBodyBytes}\r\n\r\n"
	var written = 0 as Count
	while written < SentBodyChunks 'fill'
		block = "{block}{BodyChunk}"
		written = written + 1
	end 'fill'
	return block
end 'oversizeRequest'

function upload(port NetworkPort) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(oversizeRequest()) otherwise (e) 'sendFailed'
		try client.close() otherwise ignore
		return "send {e.name}"
	end 'sendFailed'
	let answer = try client.readSome(ReadBufferBytes) otherwise (e) 'recvFailed'
		try client.close() otherwise ignore
		return "recv {e.name}"
	end 'recvFailed'
	try client.close() otherwise ignore
	return statusCodeOf(String.from(answer))
end 'upload'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(PlainHandler.create()))
	print("status={upload(boundPort)}\n")
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=413
```
```exitcode
0
```

### A head within the cap is accepted when the body arrives in the same read

<!-- test: http-server.a-head-within-the-cap-arrives-with-a-body-past-it -->
<!-- procs: 1 -->
```maxon
let HeaderCap = 1024

let BodyBytes = 2048

let ReadBufferBytes = 4096

type CountingHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let received = exchange.requestBody.count()
		return exchange.respondWith(StatusCode.ok, body: "{received}", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'CountingHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	let answer = String.from(heard)
	let parts = answer.split("\r\n\r\n")
	return "status={statusCodeOf(answer)} body={(try parts.get(1) otherwise "no-body").clone()}"
end 'shout'

function postWithBody() returns String
	var block = "POST /upload HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Length: {BodyBytes}\r\n\r\n"
	var written = 0 as Count
	while written < BodyBytes 'fill'
		block = "{block}b"
		written = written + 1
	end 'fill'
	return block
end 'postWithBody'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	var config = ServerConfig.create()
	config.maxHeadBytes = HeaderCap
	let boundPort = server.port()
	let serving = server.serve(freeze(CountingHandler.create()), config: config)
	print("{shout(boundPort, block: postWithBody())}\n")
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=200 body=2048
```
```exitcode
0
```

### Absolute-form and `OPTIONS *`

An absolute-form target is handed to the handler as it was sent, and its authority is the request's host: the `Host` the
handler reads is the target's, whatever `Host` came with it (RFC 9112 §3.2.2). `OPTIONS *` reaches the handler as a request whose target is
`*`; the asterisk with any other method is malformed.

<!-- test: http-server.absolute-form-and-options-asterisk -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

function hostOf(head RequestHead) returns String
	return match head.field(HttpFieldName.host) 'lookup'
		found(value) gives value.clone()
		absent gives "absent"
	end 'lookup'
end 'hostOf'

type SeenHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let seen = "{exchange.request.method.name} {exchange.request.target()} host={hostOf(exchange.request)}"
		return exchange.respondWith(StatusCode.ok, body: seen, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'SeenHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	let answer = String.from(heard)
	let parts = answer.split("\r\n\r\n")
	let body = (try parts.get(1) otherwise "").clone()
	if body.isEmpty() 'bare'
		return "status={statusCodeOf(answer)}"
	end 'bare'
	return "status={statusCodeOf(answer)} [{body}]"
end 'shout'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let serving = server.serve(freeze(SeenHandler.create()))
	let blocks = ["GET http://origin.example:8080/p?q=1 HTTP/1.1\r\nHost: ignored.example\r\n\r\n", "GET HTTP://Origin.example HTTP/1.1\r\nHost: ignored.example\r\n\r\n", "GET https://origin.example/p HTTP/1.1\r\nHost: x\r\n\r\n", "GET http://a b/p HTTP/1.1\r\nHost: x\r\n\r\n", "GET http://user@origin.example/p HTTP/1.1\r\nHost: x\r\n\r\n", "GET * HTTP/1.1\r\nHost: x\r\n\r\n", "OPTIONS * HTTP/1.1\r\nHost: x\r\nContent-Length: many\r\n\r\n", "OPTIONS * HTTP/1.1\r\nHost: x\r\nContent-Length: 99999999999999\r\n\r\n", "OPTIONS * HTTP/1.1\r\nHost: x\r\n\r\n", "GET /after HTTP/1.1\r\nHost: x\r\n\r\n"]
	for block in blocks 'eachBlock'
		print("{shout(port, block: block.clone())}\n")
	end 'eachBlock'
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=200 [get http://origin.example:8080/p?q=1 host=origin.example:8080]
status=200 [get HTTP://Origin.example host=Origin.example]
status=200 [get https://origin.example/p host=origin.example]
status=400
status=400
status=400
status=400
status=413
status=200 [options * host=x]
status=200 [get /after host=x]
```
```exitcode
0
```

### An HTTP/1.0 request needs no `Host`, and a leading empty line is ignored

<!-- test: http-server.http-1-0-needs-no-host-and-a-leading-empty-line-is-ignored -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

function hostOf(head RequestHead) returns String
	return match head.field(HttpFieldName.host) 'lookup'
		found(value) gives value.clone()
		absent gives "no-host"
	end 'lookup'
end 'hostOf'

type SeenHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let seen = "{hostOf(exchange.request)} {exchange.request.target()}"
		return exchange.respondWith(StatusCode.ok, body: seen, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'SeenHandler'

function statusCodeOf(answer String) returns String
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	return (try words.get(1) otherwise "no-status-code").clone()
end 'statusCodeOf'

function shout(port NetworkPort, block String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send(block) otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let heard = try client.readSome(ReadBufferBytes) otherwise 'unheard'
		try client.close() otherwise ignore
		return "recv-failed"
	end 'unheard'
	try client.close() otherwise ignore
	let answer = String.from(heard)
	let parts = answer.split("\r\n\r\n")
	let body = (try parts.get(1) otherwise "").clone()
	if body.isEmpty() 'bare'
		return "status={statusCodeOf(answer)}"
	end 'bare'
	return "status={statusCodeOf(answer)} [{body}]"
end 'shout'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let serving = server.serve(freeze(SeenHandler.create()))
	let blocks = ["GET /old HTTP/1.0\r\n\r\n", "GET /new HTTP/1.1\r\n\r\n", "\r\nGET /after-one HTTP/1.1\r\nHost: x\r\n\r\n", "\r\n\r\nGET /after-two HTTP/1.1\r\nHost: x\r\n\r\n", "\r\n\r\n\r\n\r\n\r\nGET /after-five HTTP/1.1\r\nHost: x\r\n\r\n"]
	for block in blocks 'eachBlock'
		print("{shout(port, block: block.clone())}\n")
	end 'eachBlock'
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
status=200 [no-host /old]
status=400
status=200 [x /after-one]
status=200 [x /after-two]
status=400
```
```exitcode
0
```

### A response is held to what its status and its fields allow

A `204` and a `304` carry no content and no `Content-Length` (RFC 9110 §8.6, §15.4.5), so a body offered
with one is not sent. A field name must be a token, and a field value may carry no control byte but a tab,
or one response could be read as two: such a name or value is refused where it is made.

<!-- test: http-server.a-literal-that-is-no-field-panics -->
<!-- tier: stdlib -->
A name or a value written from a literal is checked as one of run-time text is, and `from` cannot throw, so a literal that
would end its line panics where it is made. The program re-runs itself for each literal and prints how the child ended.
Not on `wasm32-wasi`, where the subprocess band is refused at compile time.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function make(which String) returns String
	if which == "value" then return (HttpFieldValue from "1\r\n").value()
	return (HttpFieldName from "X-A: 1").name()
end 'make'

function outcomeOf(which String) returns String
	let me = try Process.executablePath() otherwise panic("the running program has a path")
	var argv = StringArray.create(0)
	argv.push(which.clone())
	var config = Configuration.create(Executable.path(me), deadline: childRunDeadlineMs)
	config.arguments = argv
	let run = try MxSubprocess.runConfiguration(config) otherwise panic("the child could not be spawned")
	let said = run.stderr.contains("Http{"FieldValue" if which == "value" else "FieldName"} from a literal")
	return "exit {run.status.exitCode().unwrap()}, stdout [{run.stdout}], names the literal's door: {said}"
end 'outcomeOf'

function main() returns ExitCode
	let args = CommandLine.args()
	if args.count() > 1 'child'
		print(make(args.get(1)))
		return 0
	end 'child'
	print("value: {outcomeOf("value")}\n")
	print("name: {outcomeOf("name")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
value: exit 2, stdout [], names the literal's door: true
name: exit 2, stdout [], names the literal's door: true
```

<!-- test: http-server.an-answers-fields-are-sent-in-name-order -->
<!-- tier: stdlib/net/http -->
An answer's fields are sent in name order, without regard to case, and those of one name in the order they were added, so
answers whose fields were added in two orders that agree within each name are the same bytes.
```maxon
function addTo(mutates fields HttpFields, name String, value String)
	let named = try HttpFieldName.of(name) otherwise panic("a token names a field")
	let held = try HttpFieldValue.of(value) otherwise panic("the text is a field's value")
	try fields.add(named, value: held) otherwise panic("the handler may state the field")
end 'addTo'

function written(fields HttpFields) returns String
	var out = ByteArray.create(0)
	fields.writeLines(out)
	return String.from(out)
end 'written'

function main() returns ExitCode
	var one = HttpFields.create()
	addTo(one, name: "X-Tag", value: "first")
	addTo(one, name: "Set-Cookie", value: "b=2")
	addTo(one, name: "Vary", value: "Accept")
	addTo(one, name: "x-tag", value: "second")
	addTo(one, name: "content-type", value: "text/plain")
	addTo(one, name: "Set-Cookie", value: "a=1")
	addTo(one, name: "x-Alpha", value: "only")
	addTo(one, name: "X-TAG", value: "third")
	var two = HttpFields.create()
	addTo(two, name: "x-Alpha", value: "only")
	addTo(two, name: "Set-Cookie", value: "b=2")
	addTo(two, name: "X-Tag", value: "first")
	addTo(two, name: "x-tag", value: "second")
	addTo(two, name: "Set-Cookie", value: "a=1")
	addTo(two, name: "X-TAG", value: "third")
	addTo(two, name: "content-type", value: "text/plain")
	addTo(two, name: "Vary", value: "Accept")
	print("the two are the same bytes: {written(one) == written(two)}\n")
	print(written(one).replace("\r\n", with: "\n"))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the two are the same bytes: true
Content-Type: text/plain
Set-Cookie: b=2
Set-Cookie: a=1
Vary: Accept
x-Alpha: only
X-Tag: first
x-tag: second
X-TAG: third
```

<!-- test: http-server.a-response-is-held-to-what-its-status-and-fields-allow -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

type StatusHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let target = exchange.request.target()
		var fields = HttpFields.create()
		try fields.add(HttpFieldName from "x-kind", value: HttpFieldValue from "empty") otherwise panic("a plain field is accepted")
		if target == "/204" 'noContent'
			return exchange.respond(HttpAnswer.create(StatusCode.noContent, fields: fields, body: ""))
		end 'noContent'
		if target == "/304" 'notModified'
			return exchange.respond(HttpAnswer.create(StatusCode.notModified, fields: fields, body: ""))
		end 'notModified'
		if target == "/204-stray" 'strayNoContent'
			return exchange.respond(HttpAnswer.create(StatusCode.noContent, fields: fields, body: "stray"))
		end 'strayNoContent'
		return exchange.respond(HttpAnswer.create(StatusCode.notModified, fields: fields, body: "stray"))
	end 'handle'
end 'StatusHandler'

function everythingFrom(mutates client TcpClient) returns String
	var answer = ""
	var open = true
	while open 'untilClosed'
		if let chunk = try client.readSome(ReadBufferBytes) 'more'
			answer = "{answer}{String.from(chunk)}"
			open = not chunk.isEmpty()
		end 'more' else 'closed'
			open = false
		end 'closed'
	end 'untilClosed'
	return answer
end 'everythingFrom'

function answeredWith(port NetworkPort, target String) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect-failed"
	_ = try client.send("GET {target} HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n") otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let answer = everythingFrom(client)
	try client.close() otherwise ignore
	let lines = answer.split("\r\n")
	let firstLine = try lines.get(0) otherwise return "no-status-line"
	let words = firstLine.split(" ")
	let status = (try words.get(1) otherwise "no-status-code").clone()
	let length = answer.toLower().contains("content-length")
	return "{status} content-length={length} bytes={answer.byteLength()}"
end 'answeredWith'

function nameOf(e HttpFieldError) returns String
	return match e 'e'
		invalidName gives "invalidName"
		invalidValue gives "invalidValue"
		statedByTheConnection gives "statedByTheConnection"
	end 'e'
end 'nameOf'

function refusedName(text String) returns String
	let made = try HttpFieldName.of(text) otherwise (e) 'refused'
		return nameOf(e)
	end 'refused'
	return "made {made.name()}"
end 'refusedName'

function refusedValue(text String) returns String
	let made = try HttpFieldValue.of(text) otherwise (e) 'refused'
		return nameOf(e)
	end 'refused'
	return "made {made.value()}"
end 'refusedValue'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let serving = server.serve(freeze(StatusHandler.create()))
	let targets = ["/204", "/304", "/204-stray", "/304-stray"]
	for target in targets 'eachTarget'
		print("status={answeredWith(port, target: target.clone())}\n")
	end 'eachTarget'
	serving.stop(1000)
	print("name with a space: {refusedName("x bad")}\n")
	print("value with a line break: {refusedValue("a\r\nSet-Cookie: stolen=1")}\n")
	print("value with a control byte: {refusedValue("a\x01b")}\n")
	print("value with a tab: {refusedValue("a\tb")}\n")
	return 0
end 'main'
```
```stdout
status=204 content-length=false bytes=98
status=304 content-length=false bytes=100
status=204 content-length=false bytes=98
status=304 content-length=false bytes=100
name with a space: invalidName
value with a line break: invalidValue
value with a control byte: invalidValue
value with a tab: made a	b
```
```exitcode
0
```

### Bytes past the request are drained before the close

A connection closed while the peer's bytes are still unread can be RESET, and a reset can destroy the
answer on its way to the peer. So a server that received more than the one request it serves drains
before it closes.

<!-- test: http-server.bytes-past-the-request-are-drained-before-the-close -->
<!-- procs: 1 -->
```maxon
let ReadBufferBytes = 4096

let OverflowBytes = 131072

type FirstHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		print("served {exchange.request.target()}\n")
		return exchange.respondWith(StatusCode.ok, body: "first answered", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'FirstHandler'

function everythingFrom(mutates client TcpClient) returns String
	var answer = ""
	var open = true
	while open 'untilClosed'
		if let chunk = try client.readSome(ReadBufferBytes) 'more'
			answer = "{answer}{String.from(chunk)}"
			open = not chunk.isEmpty()
		end 'more' else 'closed'
			open = false
		end 'closed'
	end 'untilClosed'
	return answer
end 'everythingFrom'

function overflowed(boundPort NetworkPort) returns String
	var overflow = ""
	for _ in 0 upto OverflowBytes 'fill'
		overflow = "{overflow}x"
	end 'fill'
	var client = try TcpClient.connect("127.0.0.1", port: boundPort) otherwise return "connect-failed"
	_ = try client.send("POST /first HTTP/1.1\r\nHost: x\r\nConnection: close\r\nContent-Length: 5\r\n\r\nhello{overflow}") otherwise 'unsent'
		try client.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	let answer = everythingFrom(client)
	try client.close() otherwise ignore
	return "answered={answer.endsWith("first answered")}"
end 'overflowed'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let boundPort = server.port()
	let serving = server.serve(freeze(FirstHandler.create()))
	print("{overflowed(boundPort)}\n")
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
served /first
answered=true
```
```exitcode
0
```

<!-- test: http-server.a-silent-client-does-not-delay-another-request -->
<!-- procs: 1 -->
```maxon
let PatientHeadDeadlineMs = 60000

type AnswerHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "answered", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'AnswerHandler'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	var config = ServerConfig.create()
	config.headDeadlineMs = PatientHeadDeadlineMs
	let port = server.port()
	let serving = server.serve(freeze(AnswerHandler.create()), config: config)
	var silent = try TcpClient.connect("127.0.0.1", port: port) otherwise 'unconnected'
		serving.stop(1000)
		return 2
	end 'unconnected'
	let response = try HttpClient.get("http://127.0.0.1:{port}/after") otherwise (error) 'failed'
		print("a request beside a silent client: error {error.name}\n")
		try silent.close() otherwise ignore
		serving.stop(1000)
		return 0
	end 'failed'
	print("a request beside a silent client: {response.statusCode().number()} [{response.body()}]\n")
	try silent.close() otherwise ignore
	serving.stop(1000)
	return 0
end 'main'
```
```stdout
a request beside a silent client: 200 [answered]
```
```exitcode
0
```

<!-- test: http-server.a-handler-that-computes-does-not-delay-another-connection -->
<!-- procs: 1 -->
```maxon
typealias Turns = int(0 to u64.max)

let ReleaseSection = "maxon-spec-http-server-release"

let Released = 1 as SegmentWord

service Gate has stopPolicy Drain
	var entered as bool

	static function create() returns Gate
		return Gate{entered: false}
	end 'create'

	export function enter(mutates self) has backlogPolicy Keep
		self.entered = true
	end 'enter'

	export function hasEntered() returns bool
		return self.entered
	end 'hasEntered'
end 'Gate'

type SpinHandler implements HttpHandler
	let gate as Gate.handle

	static function create(gate Gate.handle) returns Self
		return Self{gate: gate.clone()}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		if exchange.request.target() == "/spin" 'spin'
			let released = try SharedSegment.create(ReleaseSection, bytes: 4096) otherwise panic("a published section is adopted")
			try gate.enter() otherwise panic("the gate is open")
			var turns = 0 as Turns
			while turns == 0 or (try released.readWord(0) otherwise panic("the section has its word")) != Released 'busy'
				turns = try turns + 1 otherwise panic("out of range")
			end 'busy'
			print("spun {turns > 0}\n")
		end 'spin'
		return exchange.respondWith(StatusCode.ok, body: "done", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'SpinHandler'

function answered(port NetworkPort, path String) returns bool
	let response = try HttpClient.get("http://127.0.0.1:{port}{path}") otherwise return false
	return response.statusCode().number() == StatusCode.ok.number()
end 'answered'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let gate = spawn Gate.create()
	let released = try SharedSegment.create(ReleaseSection, bytes: 4096) otherwise panic("a section of its own name is published")
	try released.writeWord(0, value: 0) otherwise panic("the section has its word")
	let serving = server.serve(freeze(SpinHandler.create(gate.handle.clone())))
	let slow = async answered(port, path: "/spin")
	var inside = false
	while not inside 'untilInside'
		inside = try await gate.hasEntered() otherwise panic("the gate is open")
	end 'untilInside'
	let quick = async answered(port, path: "/quick")
	let quickAnswered = await quick
	try released.writeWord(0, value: Released) otherwise panic("the section has its word")
	let slowAnswered = await slow
	print("quick answered beside the loop: {quickAnswered}, spin answered once released: {slowAnswered}\n")
	serving.stop(1000)
	gate.stop()
	return 0
end 'main'
```
```stdout
spun true
quick answered beside the loop: true, spin answered once released: true
```
```exitcode
0
```

<!-- test: http-server.connections-share-state-through-a-service-the-handler-holds -->
<!-- procs: 1 -->
```maxon
service Tally has stopPolicy Drain
	var seen as Count

	static function create() returns Tally
		return Tally{seen: 0}
	end 'create'

	export function record(mutates self) returns Count has backlogPolicy Keep
		self.seen = try self.seen + 1 otherwise panic("out of range")
		return self.seen
	end 'record'

	export function total() returns Count
		return self.seen
	end 'total'
end 'Tally'

type CountingHandler implements HttpHandler
	let tally as Tally.handle

	static function create(tally Tally.handle) returns Self
		return Self{tally: tally.clone()}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		_ = try tally.record() otherwise panic("the tally is open")
		return exchange.respondWith(StatusCode.ok, body: "counted", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'CountingHandler'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let tally = spawn Tally.create()
	let serving = server.serve(freeze(CountingHandler.create(tally.handle.clone())))
	for _ in 0 upto 3 'eachRequest'
		_ = try HttpClient.get("http://127.0.0.1:{port}/count") otherwise 'unanswered'
			serving.stop(1000)
			tally.stop()
			return 2
		end 'unanswered'
	end 'eachRequest'
	serving.stop(1000)
	let total = try await tally.total() otherwise panic("the tally is open")
	print("{total}\n")
	tally.stop()
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: http-server.error.a-handler-that-writes-its-own-fields-is-refused -->
The handler is read by every connection at once, so a conformer whose method writes its own field cannot be shared:
`HttpHandler.handle` is read-only, so the conformer is refused at the requirement.
```maxon
typealias Served = int(0 to 1000000)

type CountingHandler implements HttpHandler
	var served as Served

	static function create() returns Self
		return Self{served: 0}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		self.served = try self.served + 1 otherwise panic("out of range")
		return exchange.respondWith(StatusCode.ok, body: "{self.served}", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'CountingHandler'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let serving = server.serve(freeze(CountingHandler.create()))
	serving.stop(1000)
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/http-server/http-server.error.a-handler-that-writes-its-own-fields-is-refused.maxon:15:11: 'CountingHandler.handle' writes its receiver, but 'HttpHandler.handle' does not declare `mutates self`
```

### A handler may refuse a request from its head

<!-- test: http-server.a-handler-may-refuse-a-request-from-its-head -->
<!-- procs: 1 -->
A handler's refusal comes before the body limit, before `100 Continue`, and before the client sends a body.
A refusal with a body closes the connection after draining, while a refusal without a body can keep it for the next request.
```maxon
let Refusal = "refused"

let Acceptance = "accepted"

let ClientDeadlineMs = 5000

let ReadBufferBytes = 4096

let BodyPrefixBytes = 32768

let BodyTail = "tail"

type AdmissionHandler implements HttpHandler
	static function create() returns Self
		return Self{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		if head.target() == "/refuse" 'refused'
			return HttpAdmission.refused(HttpAnswer.create(StatusCode.forbidden, fields: HttpFields.create(), body: Refusal))
		end 'refused'
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: Acceptance, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'AdmissionHandler'

function connected(port NetworkPort) returns TcpClient
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("a connection to the server")
	try client.setReadDeadline(ClientDeadlineMs) otherwise panic("a client read deadline")
	try client.setWriteDeadline(ClientDeadlineMs) otherwise panic("a client write deadline")
	return client
end 'connected'

function expectAnswer(mutates client TcpClient, statusLine String, body String, closes bool)
	let separator = "\r\n\r\n"
	var answer = ""
	while true 'reading'
		if let endOfHead = try answer.findFirst(separator) 'head'
			let head = answer.sliceBytes(0, endPos: endOfHead.bytePos())
			let lines = "{head}\r\n"
			if not lines.startsWith("{statusLine}\r\n") then panic("unexpected status in {head}")
			if not lines.contains("\r\nContent-Length: {body.byteLength()}\r\n") then panic("unexpected content length in {head}")
			let closesConnection = lines.contains("\r\nConnection: close\r\n")
			if closesConnection != closes then panic("unexpected connection field in {head}")
			let bodyStart = try endOfHead.bytePos() + separator.byteLength() otherwise panic("the body starts after the head")
			let received = answer.sliceBytes(bodyStart, endPos: answer.byteLength())
			if received.byteLength() >= body.byteLength() 'body'
				if received != body then panic("unexpected answer body {received}")
				return
			end 'body'
		end 'head'
		let bytes = try client.readSome(ReadBufferBytes) otherwise panic("the client reads its answer")
		if bytes.isEmpty() then panic("the answer ended before it was complete")
		answer = "{answer}{String.from(bytes)}"
	end 'reading'
end 'expectAnswer'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise panic("a server on the loopback")
	let port = server.port()
	var sending = connected(port)
	// Before the accept loop starts, queue more body bytes than one server read can take.
	var prefix = "0123456789abcdef"
	while prefix.byteLength() < BodyPrefixBytes 'grow'
		prefix = "{prefix}{prefix}"
	end 'grow'
	let bodyLength = prefix.byteLength() + BodyTail.byteLength()
	_ = try sending.send("POST /refuse HTTP/1.1\r\nHost: a\r\nContent-Length: {bodyLength}\r\n\r\n{prefix}") otherwise panic("the first part of the body is queued")
	var config = ServerConfig.create()
	config.maxBodyBytes = 16
	config.lingerMs = ClientDeadlineMs
	let serving = server.serve(freeze(AdmissionHandler.create()), config: config)
	expectAnswer(sending, statusLine: "HTTP/1.1 403 Forbidden", body: Refusal, closes: true)
	_ = try sending.send(BodyTail) otherwise panic("the client can finish sending after the refusal")
	try sending.shutdownWrite() otherwise panic("the client finishes sending")
	let rest = try sending.readSome(ReadBufferBytes) otherwise panic("the connection closes cleanly")
	if not rest.isEmpty() then panic("the server sent bytes after the refusal")
	try sending.close() otherwise ignore

	var unsent = connected(port)
	_ = try unsent.send("POST /refuse HTTP/1.1\r\nHost: a\r\nContent-Length: 8\r\n\r\n") otherwise panic("the head without its body is sent")
	expectAnswer(unsent, statusLine: "HTTP/1.1 403 Forbidden", body: Refusal, closes: true)
	try unsent.close() otherwise ignore

	var expecting = connected(port)
	_ = try expecting.send("POST /refuse HTTP/1.1\r\nHost: a\r\nContent-Length: 32\r\nExpect: 100-continue\r\n\r\n") otherwise panic("the head with Expect is sent")
	expectAnswer(expecting, statusLine: "HTTP/1.1 403 Forbidden", body: Refusal, closes: true)
	try expecting.close() otherwise ignore

	var kept = connected(port)
	_ = try kept.send("GET /refuse HTTP/1.1\r\nHost: a\r\n\r\n") otherwise panic("the bodyless request is sent")
	expectAnswer(kept, statusLine: "HTTP/1.1 403 Forbidden", body: Refusal, closes: false)
	_ = try kept.send("GET /accept HTTP/1.1\r\nHost: a\r\nConnection: close\r\n\r\n") otherwise panic("the next request is sent")
	expectAnswer(kept, statusLine: "HTTP/1.1 200 OK", body: Acceptance, closes: true)
	try kept.close() otherwise ignore
	serving.stop(1000)
	return 0
end 'main'
```
```exitcode
0
```
