---
feature: http-client
status: experimental
keywords: [http, client, request, response, network, url]
category: network
---

# HttpClient

## Documentation

HTTP/1.1 client for making HTTP requests over TCP connections.

**Types:**
- `HttpClient` — stateless HTTP client with static methods for making requests
- `HttpRequest` — represents an HTTP request with method, URL, headers, body
- `HttpResponse` — represents an HTTP response with status code, headers, body
- `HttpHeaders` — case-insensitive header map
- `HttpMethod` — enum of HTTP methods (get, post, put, delete, head, patch)
- `HttpError` — error union for HTTP operations: `invalidUrl`, `connectFailed`, `sendFailed`, `recvFailed`,
  `invalidResponse`, `unsupportedScheme`, `timedOut`, `bodyTooLarge`, and `tlsFailed(error TlsError)` for a TLS
  failure, which carries the `TlsError`
- `StatusCode` — union of named status codes plus `other(code HttpStatusNumber)`; `number()` gives the code
- `HttpClientLimits` — `timeoutMs` bounds the whole exchange, connect included (default 30000);
  `maxBodyBytes` caps the response body (default `HttpBodyCap.unbounded`)

**Quick usage:**

```text
function fetchData() returns ExitCode throws HttpError
  let response = try HttpClient.get("http://httpbin.org/get")
  print(response.body())
  return 0
end 'fetchData'
```

**Building requests manually:**

```text
function postData() returns ExitCode throws HttpError
  var request = try HttpRequest.create(HttpMethod.post, url: "http://httpbin.org/post")
  request.setHeader("content-type", value: "application/json")
  request.setBody("hello=world")
  let response = try HttpClient.send(request)
  print(response.statusCode().number())
  return 0
end 'postData'
```

**HTTPS:** an `https` URL is fetched over TLS (`specs/http-tls.md`): port 443 unless the URL names one, the URL's host
as the server name and the name the certificate must match, ALPN `http/1.1`, the system roots unless
`HttpClient.send(request, limits:, tls:)` is given its own `TlsClientOptions`.

**Limitations:**
- A URL whose scheme is neither `http` nor `https` throws `HttpError.unsupportedScheme` before any connection is
  attempted
- A request is sent with `Connection: close` unless the caller sets `Connection`; a response is read to its
  `Content-Length`, through its chunked framing, or to the close when it declares neither. A `101 Switching
  Protocols` is refused (`invalidResponse`)
- No redirect following (returns 3xx as-is)
- No streaming — entire response buffered in memory

## Tests

### Invalid URL

<!-- test: http-client.invalid-url -->
```maxon
function main() returns ExitCode
	if let response = try HttpClient.get("not a url") 'ok'
		return 1
	end 'ok' else 'err'
		return 0
	end 'err'
end 'main'
```
```exitcode
0
```

### A scheme other than http and https is refused

<!-- test: http-client.an-ftp-url-is-refused-before-connecting -->
⛔ **ONLY `http` AND `https` ARE FETCHED.** Nothing listens on port 1, so a client that ignored the scheme would
dial and answer `connectFailed`; only a refusal decided before the connect answers `unsupportedScheme`, which is the
one arm that exits 7. An `https` URL to the same port is dialled, and is a `connectFailed` (exit 3).
```maxon
function exitOf(url String) returns ExitCode
	let response = try HttpClient.get(url) otherwise (e) 'refused'
		return match e 'why'
			unsupportedScheme gives 7
			invalidUrl gives 2
			connectFailed gives 3
			sendFailed gives 4
			recvFailed gives 5
			invalidResponse gives 6
			timedOut gives 8
			bodyTooLarge gives 9
			tlsFailed gives 10
		end 'why'
	end 'refused'
	print("answered with a body of {response.body().byteLength()} bytes\n")
	return 1
end 'exitOf'

function main() returns ExitCode
	print("ftp={exitOf("ftp://127.0.0.1:1/")} https={exitOf("https://127.0.0.1:1/")}\n")
	return 0
end 'main'
```
```stdout
ftp=7 https=3
```
```exitcode
0
```

### Request Building

<!-- test: http-client.build-request -->
```maxon
function main() returns ExitCode
	let request = try HttpRequest.create(HttpMethod.get, url: "http://example.com/path?q=1") otherwise 'err'
		return 1
	end 'err'
	let url = request.url()
	let host = try url.host() otherwise ""
	if host != "example.com" 'badHost'
		return 2
	end 'badHost'
	let path = url.path
	if path != "/path" 'badPath'
		return 3
	end 'badPath'
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: http-client.a-caller-set-connection-header-is-sent -->
<!-- tier: stdlib/net/http -->
```maxon
function connectionLines(request HttpRequest) returns String
	var found = ""
	let target = try httpConnectTargetOf(request.url()) otherwise return "no-target"
	for line in httpBuildRequest(request, target: target).split("\r\n") 'eachLine'
		var lowered = line.clone()
		lowered = lowered.toLower()
		if lowered.startsWith("connection:") 'aConnectionLine'
			found = "{found}[{lowered}]"
		end 'aConnectionLine'
	end 'eachLine'
	return found
end 'connectionLines'

function main() returns ExitCode
	let plain = try HttpRequest.create(HttpMethod.get, url: "http://example.com/") otherwise return 1
	var chosen = try HttpRequest.create(HttpMethod.get, url: "http://example.com/") otherwise return 2
	chosen.setHeader("Connection", value: "keep-alive")
	print("default={connectionLines(plain)} chosen={connectionLines(chosen)}\n")
	return 0
end 'main'
```
```stdout
default=[connection: close] chosen=[connection: keep-alive]
```
```exitcode
0
```

<!-- test: http-client.the-default-port-follows-the-scheme -->
<!-- tier: stdlib/net/http -->
An `https` URL without a port dials 443 and an `http` one dials 80, and the `Host` header leaves out the port only
when it is the default of the URL's own scheme: `:443` is kept on an `http` URL and `:80` on an `https` one.
```maxon
function hostLine(url String) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "no-request"
	let target = try httpConnectTargetOf(request.url()) otherwise return "no-target"
	var found = ""
	for line in httpBuildRequest(request, target: target).split("\r\n") 'eachLine'
		if line.startsWith("Host:") 'aHostLine'
			found = "{found}[{line}]"
		end 'aHostLine'
	end 'eachLine'
	return "{target.host}:{target.port} {found}"
end 'hostLine'

function main() returns ExitCode
	print("{hostLine("https://example.com/")}\n")
	print("{hostLine("https://example.com:443/")}\n")
	print("{hostLine("https://example.com:8443/")}\n")
	print("{hostLine("https://example.com:80/")}\n")
	print("{hostLine("http://example.com/")}\n")
	print("{hostLine("http://example.com:443/")}\n")
	return 0
end 'main'
```
```stdout
example.com:443 [Host: example.com]
example.com:443 [Host: example.com]
example.com:8443 [Host: example.com:8443]
example.com:80 [Host: example.com:80]
example.com:80 [Host: example.com]
example.com:443 [Host: example.com:443]
```
```exitcode
0
```

<!-- test: http-client.an-ipv6-url-dials-the-bare-address-and-names-itself-in-brackets -->
<!-- tier: stdlib/net/http -->
An IPv6 literal in a URL is bracketed to keep its colons apart from the port, and the brackets are the URL's, not the
address's: the connect target and the TLS server name are the bare address, and the `Host` header, which is an authority,
keeps the brackets and drops the port only when it is the scheme's default.
```maxon
function hostLine(url String) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "no-request"
	let target = try httpConnectTargetOf(request.url()) otherwise return "no-target"
	var found = ""
	for line in httpBuildRequest(request, target: target).split("\r\n") 'eachLine'
		if line.startsWith("Host:") 'aHostLine'
			found = "{found}[{line}]"
		end 'aHostLine'
	end 'eachLine'
	return "{target.host} {target.port} {found}"
end 'hostLine'

function main() returns ExitCode
	print("{hostLine("http://[::1]/")}\n")
	print("{hostLine("http://[::1]:8080/")}\n")
	print("{hostLine("https://[2001:db8::1]/")}\n")
	print("{hostLine("https://[2001:db8::1]:80/")}\n")
	print("{hostLine("http://[v1.fe]:81/")}\n")
	return 0
end 'main'
```
```stdout
::1 80 [Host: [::1]]
::1 8080 [Host: [::1]:8080]
2001:db8::1 443 [Host: [2001:db8::1]]
2001:db8::1 80 [Host: [2001:db8::1]:80]
v1.fe 81 [Host: [v1.fe]:81]
```
```exitcode
0
```

<!-- test: http-client.an-ipv6-loopback-server-is-reached-by-its-bracketed-url -->
<!-- procs: 1 -->
<!-- host: ipv6 -->
`http://[::1]:<port>/` reaches a server listening on the IPv6 loopback: the client connects to `::1` and sends the
authority `[::1]:<port>` as `Host`. The peer is a raw listener so the case reads the `Host` line the client wrote.
```maxon
let RequestBytes = 4096

function answer(mutates listener TcpListener) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	let socketValue1 = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	let request = String.from(socketValue1)
	_ = try conn.send("HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nhi") otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	var hostLine = "no-host-line"
	for line in request.split("\r\n") 'eachLine'
		if line.startsWith("Host:") 'aHostLine'
			hostLine = line.clone()
		end 'aHostLine'
	end 'eachLine'
	try conn.close() otherwise ignore
	return hostLine
end 'answer'

function main() returns ExitCode
	var listener = try TcpListener.bind("::1", port: 0) otherwise return 1
	let port = listener.port()
	let peer = async answer(listener)
	let response = try HttpClient.get("http://[::1]:{port}/x") otherwise (e) 'failed'
		print("failed {e.name}\n")
		peer.cancel()
		try listener.close() otherwise ignore
		return 2
	end 'failed'
	let hostLine = await peer
	print("status={response.statusCode().number()} body={response.body()} host-line-ok={hostLine == "Host: [::1]:{port}"}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
status=200 body=hi host-line-ok=true
```
```exitcode
0
```

<!-- test: http-client.a-kept-alive-response-ends-at-its-declared-length -->
<!-- procs: 1 -->
**A RESPONSE WITH A `Content-Length` ENDS AT THAT LENGTH, NOT AT THE CLOSE.** A caller that asks for
`Connection: keep-alive` gets a server that keeps the connection open after answering, so a client reading to
the close would wait as long as the server holds it. The peer here answers, then holds the connection open until
the client leaves, with no deadline of its own: a client reading by the length answers and leaves, so the peer
sees the close, and one reading to the close would wait for a peer that waits for it, until its own deadline
ended the exchange with `timedOut`.

⚠ **A `HEAD` RESPONSE HAS NO BODY WHATEVER ITS `Content-Length` SAYS.** The length describes the body a `GET`
would have received (RFC 9112 section 6.3), so a client that waited for those bytes would wait for the close
here too.
```maxon
let RequestBytes = 4096

function answerAndHold(mutates listener TcpListener, answer String) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	_ = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	_ = try conn.send(answer) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	while true 'held'
		let chunk = try conn.readSome(RequestBytes) otherwise (e) 'left'
			try conn.close() otherwise ignore
			return e.name
		end 'left'
		if chunk.isEmpty() 'clientLeft'
			try conn.close() otherwise ignore
			return "connectionClosed"
		end 'clientLeft'
	end 'held'
end 'answerAndHold'

function fetch(port NetworkPort, method HttpMethod) returns String
	var request = try HttpRequest.create(method, url: "http://127.0.0.1:{port}/") otherwise return "bad-url"
	request.setHeader("Connection", value: "keep-alive")
	let response = try HttpClient.send(request) otherwise (e) 'failed'
		return e.name
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}]"
end 'fetch'

function exchange(mutates listener TcpListener, method HttpMethod, answer String) returns String
	let boundPort = listener.port()
	let peer = async answerAndHold(listener, answer: answer)
	let got = fetch(boundPort, method: method)
	let held = await peer
	return "{got} peer={held}"
end 'exchange'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	print("get={exchange(listener, method: HttpMethod.get, answer: "HTTP/1.1 200 OK\r\nContent-Length: 5\r\nConnection: keep-alive\r\n\r\nhello")}\n")
	print("head={exchange(listener, method: HttpMethod.head, answer: "HTTP/1.1 200 OK\r\nContent-Length: 5\r\nConnection: keep-alive\r\n\r\n")}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
get=200 [hello] peer=connectionClosed
head=200 [] peer=connectionClosed
```
```exitcode
0
```

<!-- test: http-client.an-unlisted-status-is-carried-by-its-number -->
<!-- procs: 1 -->
**A FINAL STATUS THE CLIENT HAS NO NAME FOR IS STILL A RESPONSE.** Any three-digit status is valid HTTP, so a
`299` is carried in `StatusCode.other` with its number, and has an empty reason phrase, as Go's
`http.StatusText` does; a listed status keeps its named case.
```maxon
let RequestBytes = 4096

function answer(mutates listener TcpListener, reply String) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	_ = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	_ = try conn.send(reply) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	try conn.close() otherwise ignore
	return "answered"
end 'answer'

function exchange(mutates listener TcpListener, reply String) returns String
	let boundPort = listener.port()
	let peer = async answer(listener, reply: reply)
	let response = try HttpClient.get("http://127.0.0.1:{boundPort}/") otherwise (e) 'failed'
		return "{e.name} peer={await peer}"
	end 'failed'
	let code = response.statusCode()
	return "{code.name} {code.number()} phrase=[{reasonPhraseOf(code)}] [{response.body()}] peer={await peer}"
end 'exchange'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	print("listed={exchange(listener, reply: "HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok")}\n")
	print("unlisted={exchange(listener, reply: "HTTP/1.1 299 Custom\r\nContent-Length: 2\r\n\r\nhi")}\n")
	print("two-digits={exchange(listener, reply: "HTTP/1.1 99 Short\r\nContent-Length: 2\r\n\r\nhi")}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
listed=ok 200 phrase=[OK] [ok] peer=answered
unlisted=other 299 phrase=[] [hi] peer=answered
two-digits=invalidResponse peer=answered
```
```exitcode
0
```

<!-- test: http-client.every-named-status-round-trips-through-its-number -->
```maxon
typealias NamedCount = int(0 to 100)

function successor(code StatusCode) returns StatusCode
	return match code 'which'
		ok gives StatusCode.created
		created gives StatusCode.accepted
		accepted gives StatusCode.noContent
		noContent gives StatusCode.movedPermanently
		movedPermanently gives StatusCode.found
		found gives StatusCode.notModified
		notModified gives StatusCode.badRequest
		badRequest gives StatusCode.unauthorized
		unauthorized gives StatusCode.forbidden
		forbidden gives StatusCode.notFound
		notFound gives StatusCode.methodNotAllowed
		methodNotAllowed gives StatusCode.requestTimeout
		requestTimeout gives StatusCode.conflict
		conflict gives StatusCode.gone
		gone gives StatusCode.lengthRequired
		lengthRequired gives StatusCode.payloadTooLarge
		payloadTooLarge gives StatusCode.tooManyRequests
		tooManyRequests gives StatusCode.headerFieldsTooLarge
		headerFieldsTooLarge gives StatusCode.internalServerError
		internalServerError gives StatusCode.notImplemented
		notImplemented gives StatusCode.badGateway
		badGateway gives StatusCode.serviceUnavailable
		serviceUnavailable gives StatusCode.httpVersionNotSupported
		httpVersionNotSupported or
		other gives StatusCode.other(999)
	end 'which'
end 'successor'

function main() returns ExitCode
	var code = StatusCode.ok
	var named = 0 as NamedCount
	while code.number() != 999 'eachNamed'
		let back = statusCodeOf(code.number())
		if reasonPhraseOf(back) != reasonPhraseOf(code) or back.number() != code.number() 'lost'
			print("{code.number()} [{reasonPhraseOf(code)}] came back as {back.number()} [{reasonPhraseOf(back)}]\n")
			return 1
		end 'lost'
		named = try named + 1 otherwise panic("out of range")
		code = successor(code)
	end 'eachNamed'
	print("{named} named statuses round-trip\n")
	return 0
end 'main'
```
```stdout
24 named statuses round-trip
```
```exitcode
0
```

<!-- test: http-client.the-client-deadline-covers-the-whole-exchange -->
<!-- procs: 1 -->
**`HttpClientLimits.timeoutMs` BOUNDS THE WHOLE EXCHANGE, SO A PEER THAT NEVER ANSWERS ENDS IT WITH
`timedOut`.** The peer accepts and then answers nothing, with no deadline of its own, so only the client's
leaving can end it: an exchange that returns `timedOut` with the peer seeing the client leave is the deadline,
and a client that waited for the peer would never return.

⚠ **THE DEADLINE MAY EXPIRE IN ANY PHASE, SO THE PEER'S ACCEPT IS ENDED BY THE CLIENT'S RETURN.** A client that
times out before its connection is made leaves nothing for the peer to accept, and a peer waiting in `accept`
for ever would hang the case. `exchangeOver` closes the listener once the client has returned, which ends an
accept that nothing will ever answer and leaves an accepted connection alone: a client that dialled leaves a
peer reading until the client's socket closes, so a client that kept its socket open still hangs the case.
Either end is the peer released by the client's return, and which one a run takes is the dial's business and
not the property.
```maxon
let ClientLimitMs = 200

let RequestBytes = 4096

function staySilent(mutates listener TcpListener) returns String
	var conn = try listener.accept() otherwise return "unaccepted"
	while true 'held'
		let chunk = try conn.readSome(RequestBytes) otherwise (e) 'left'
			try conn.close() otherwise ignore
			return e.name
		end 'left'
		if chunk.isEmpty() 'clientLeft'
			try conn.close() otherwise ignore
			return "connectionClosed"
		end 'clientLeft'
	end 'held'
end 'staySilent'

function clientOutcome(request HttpRequest, limits HttpClientLimits) returns String
	let response = try HttpClient.send(request, limits: limits) otherwise (e) 'failed'
		return "client={e.name}"
	end 'failed'
	return "client=answered {response.statusCode().number()}"
end 'clientOutcome'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let boundPort = listener.port()
	let peer = async staySilent(listener)
	let request = try HttpRequest.create(HttpMethod.get, url: "http://127.0.0.1:{boundPort}/") otherwise 'cancelled23'
		peer.cancel()
		return 2
	end 'cancelled23'
	var limits = HttpClientLimits.create()
	limits.timeoutMs = ClientLimitMs
	let outcome = clientOutcome(request, limits: limits)
	let ended = await peer
	print("{outcome} peer-released={ended == "connectionClosed" or ended == "unaccepted"}\n")
	return 0
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let listenerResult = exchangeOver(listener)
	try listener.close() otherwise ignore
	return listenerResult
end 'main'
```
```stdout
client=timedOut peer-released=true
```
```exitcode
0
```

<!-- test: http-client.a-body-over-the-callers-cap-is-refused -->
<!-- procs: 1 -->
**A BODY LONGER THAN `HttpClientLimits.maxBodyBytes` IS REFUSED WITH `bodyTooLarge`, HOWEVER IT IS FRAMED.**
A declared length over the cap is refused before its bytes are read; a chunked or close-delimited body is refused
once what arrived passes the cap. The cap is off by default, as Go's client has none, so the same body is read
whole without one.
```maxon
let RequestBytes = 4096

let TenBytes = "0123456789"

function answer(mutates listener TcpListener, reply String) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	_ = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	_ = try conn.send(reply) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	try conn.close() otherwise ignore
	return "answered"
end 'answer'

function exchange(mutates listener TcpListener, reply String, limits HttpClientLimits) returns String
	let boundPort = listener.port()
	let peer = async answer(listener, reply: reply)
	let request = try HttpRequest.create(HttpMethod.get, url: "http://127.0.0.1:{boundPort}/") otherwise 'cancelled14'
		peer.cancel()
		return "bad-url"
	end 'cancelled14'
	let response = try HttpClient.send(request, limits: limits) otherwise (e) 'failed'
		return "{e.name} peer={await peer}"
	end 'failed'
	return "[{response.body()}] peer={await peer}"
end 'exchange'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let declared = "HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\n{TenBytes}"
	let chunked = "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n4\r\n0123\r\n6\r\n456789\r\n0\r\n\r\n"
	let closeDelimited = "HTTP/1.1 200 OK\r\n\r\n{TenBytes}"
	let uncapped = HttpClientLimits.create()
	var capped = HttpClientLimits.create()
	capped.maxBodyBytes = HttpBodyCap.atMost(4)
	var roomy = HttpClientLimits.create()
	roomy.maxBodyBytes = HttpBodyCap.atMost(10)
	print("declared-uncapped={exchange(listener, reply: declared, limits: uncapped)}\n")
	print("declared-at-the-cap={exchange(listener, reply: declared, limits: roomy)}\n")
	print("declared-over={exchange(listener, reply: declared, limits: capped)}\n")
	print("chunked-over={exchange(listener, reply: chunked, limits: capped)}\n")
	print("chunked-at-the-cap={exchange(listener, reply: chunked, limits: roomy)}\n")
	print("close-delimited-over={exchange(listener, reply: closeDelimited, limits: capped)}\n")
	print("close-delimited-at-the-cap={exchange(listener, reply: closeDelimited, limits: roomy)}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
declared-uncapped=[0123456789] peer=answered
declared-at-the-cap=[0123456789] peer=answered
declared-over=bodyTooLarge peer=answered
chunked-over=bodyTooLarge peer=answered
chunked-at-the-cap=[0123456789] peer=answered
close-delimited-over=bodyTooLarge peer=answered
close-delimited-at-the-cap=[0123456789] peer=answered
```
```exitcode
0
```

<!-- test: http-client.a-chunked-response-is-decoded -->
<!-- procs: 1 -->
**A `Transfer-Encoding: chunked` BODY IS DECODED, AND IT ENDS AT THE LAST CHUNK.** Each chunk is a hex size, any
extensions after a `;` ignored, the data and a CRLF; a zero size ends the body, and the trailer fields after it
are read and discarded. `Transfer-Encoding` overrides a `Content-Length` sent beside it (RFC 9112 section 6.3),
so the length says nothing about the body. The peer holds the connection open after a kept-alive answer until the
client leaves, with no deadline of its own, so a client that read to the close would wait for a peer that waits for
it, until its own deadline ended the exchange with `timedOut`; a size that is not hex is an invalid response, and the
client leaves at once.
```maxon
let RequestBytes = 4096

function answer(mutates listener TcpListener, reply String, hold bool) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	_ = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	_ = try conn.send(reply) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	if not hold 'closing'
		try conn.close() otherwise ignore
		return "closed"
	end 'closing'
	while true 'held'
		let chunk = try conn.readSome(RequestBytes) otherwise (e) 'left'
			try conn.close() otherwise ignore
			return e.name
		end 'left'
		if chunk.isEmpty() 'clientLeft'
			try conn.close() otherwise ignore
			return "connectionClosed"
		end 'clientLeft'
	end 'held'
end 'answer'

function fetch(port NetworkPort) returns String
	var request = try HttpRequest.create(HttpMethod.get, url: "http://127.0.0.1:{port}/") otherwise return "bad-url"
	request.setHeader("Connection", value: "keep-alive")
	let response = try HttpClient.send(request) otherwise (e) 'failed'
		return e.name
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}]"
end 'fetch'

function exchange(mutates listener TcpListener, reply String, hold bool) returns String
	let boundPort = listener.port()
	let peer = async answer(listener, reply: reply, hold: hold)
	let got = fetch(boundPort)
	let held = await peer
	return "{got} peer={held}"
end 'exchange'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let chunks = "5;name=value\r\nhello\r\n6\r\n world\r\n0\r\nX-Checksum: 1\r\n\r\n"
	print("chunked={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n{chunks}", hold: false)}\n")
	print("chunked-with-length={exchange(listener, reply: "HTTP/1.1 200 OK\r\nContent-Length: 5\r\nTransfer-Encoding: chunked\r\n\r\n{chunks}", hold: false)}\n")
	print("chunked-kept-alive={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\n{chunks}", hold: true)}\n")
	print("chunked-with-an-empty-element={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked,\r\nConnection: keep-alive\r\n\r\n{chunks}", hold: true)}\n")
	print("bad-size={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\nzz\r\nhello\r\n0\r\n\r\n", hold: true)}\n")
	print("blank-before-an-extension={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\n5 \t;name\r\nhello\r\n0\r\n\r\n", hold: true)}\n")
	print("text-after-the-size={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\n5 junk\r\nhello\r\n0\r\n\r\n", hold: true)}\n")
	print("upper-case-size={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\nA\r\n0123456789\r\n0\r\n\r\n", hold: true)}\n")
	print("signed-size={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\n-0\r\n\r\n", hold: true)}\n")
	print("plus-size={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\n+5\r\nhello\r\n0\r\n\r\n", hold: true)}\n")
	print("prefixed-size={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\n0x5\r\nhello\r\n0\r\n\r\n", hold: true)}\n")
	print("size-past-the-word={exchange(listener, reply: "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: keep-alive\r\n\r\n10000000000000000\r\nhello\r\n0\r\n\r\n", hold: true)}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
chunked=200 [hello world] peer=closed
chunked-with-length=200 [hello world] peer=closed
chunked-kept-alive=200 [hello world] peer=connectionClosed
chunked-with-an-empty-element=200 [hello world] peer=connectionClosed
bad-size=invalidResponse peer=connectionClosed
blank-before-an-extension=200 [hello] peer=connectionClosed
text-after-the-size=invalidResponse peer=connectionClosed
upper-case-size=200 [0123456789] peer=connectionClosed
signed-size=invalidResponse peer=connectionClosed
plus-size=invalidResponse peer=connectionClosed
prefixed-size=invalidResponse peer=connectionClosed
size-past-the-word=invalidResponse peer=connectionClosed
```
```exitcode
0
```

<!-- test: http-client.an-interim-response-is-skipped -->
<!-- procs: 1 -->
**A 1xx RESPONSE IS INTERIM, AND THE CLIENT READS PAST IT TO THE FINAL ONE** (RFC 9110 section 15.2). A `103 Early
Hints` carries header fields and no body, and the response the request is answered with follows it on the same
connection. Eight interim responses are read past; a ninth is an invalid response.
```maxon
typealias InterimCount = int(0 to 16)

let RequestBytes = 4096

let EarlyHints = "HTTP/1.1 103 Early Hints\r\nLink: </style.css>; rel=preload\r\n\r\n"

function answer(mutates listener TcpListener, interimCount InterimCount) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	_ = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	var reply = ""
	for _ in 0 upto interimCount 'eachInterim'
		reply = "{reply}{EarlyHints}"
	end 'eachInterim'
	reply = "{reply}HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok"
	_ = try conn.send(reply) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	try conn.close() otherwise ignore
	return "answered"
end 'answer'

function exchange(mutates listener TcpListener, interimCount InterimCount) returns String
	let boundPort = listener.port()
	let peer = async answer(listener, interimCount: interimCount)
	let response = try HttpClient.get("http://127.0.0.1:{boundPort}/") otherwise (e) 'failed'
		return "{e.name} peer={await peer}"
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}] peer={await peer}"
end 'exchange'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	print("one={exchange(listener, interimCount: 1)}\n")
	print("eight={exchange(listener, interimCount: 8)}\n")
	print("nine={exchange(listener, interimCount: 9)}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
one=200 [ok] peer=answered
eight=200 [ok] peer=answered
nine=invalidResponse peer=answered
```
```exitcode
0
```

<!-- test: http-client.a-switching-protocols-response-is-refused -->
<!-- procs: 1 -->
**A `101 Switching Protocols` IS NOT AN INTERIM RESPONSE TO THIS CLIENT, AND IT IS REFUSED.** After a 101 the
connection speaks another protocol, which this client does not, so reading on for a final HTTP response would
wait on bytes that never come. The peer holds the connection open after the 101, with no deadline of its own, until
the client leaves: `invalidResponse` with a peer that saw the client leave is the refusal, and a client that read
on would wait for a peer that waits for it, until its own deadline ended the exchange with `timedOut`.
```maxon
let RequestBytes = 4096

function switchAndHold(mutates listener TcpListener) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	_ = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	_ = try conn.send("HTTP/1.1 101 Switching Protocols\r\nConnection: Upgrade\r\nUpgrade: websocket\r\n\r\n") otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	while true 'held'
		let chunk = try conn.readSome(RequestBytes) otherwise (e) 'left'
			try conn.close() otherwise ignore
			return e.name
		end 'left'
		if chunk.isEmpty() 'clientLeft'
			try conn.close() otherwise ignore
			return "connectionClosed"
		end 'clientLeft'
	end 'held'
end 'switchAndHold'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let boundPort = listener.port()
	let peer = async switchAndHold(listener)
	var request = try HttpRequest.create(HttpMethod.get, url: "http://127.0.0.1:{boundPort}/") otherwise 'cancelled16'
		peer.cancel()
		return 2
	end 'cancelled16'
	request.setHeader("Connection", value: "Upgrade")
	request.setHeader("Upgrade", value: "websocket")
	let outcome = try HttpClient.send(request) otherwise (e) 'refused'
		print("client={e.name} peer={await peer}\n")
		return 0
	end 'refused'
	print("client=answered {outcome.statusCode().number()} peer={await peer}\n")
	return 0
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let listenerResult = exchangeOver(listener)
	try listener.close() otherwise ignore
	return listenerResult
end 'main'
```
```stdout
client=invalidResponse peer=connectionClosed
```
```exitcode
0
```

<!-- test: http-client.an-endless-response-head-is-refused-at-its-cap -->
<!-- procs: 1 -->
**A RESPONSE HEAD THAT NEVER ENDS IS REFUSED, NOT BUFFERED.** The peer streams header fields with no blank line
after them. The client stops at its head cap and answers `invalidResponse`, and the peer's sends fail when the
client goes, long before the peer has sent everything it would.
```maxon
let RequestBytes = 4096

let MostLines = 65536

function streamAHead(mutates listener TcpListener) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	_ = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	_ = try conn.send("HTTP/1.1 200 OK\r\n") otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	var line = ""
	line = "{line}X-Padding: "
	for _ in 0 upto 100 'pad'
		line = "{line}x"
	end 'pad'
	line = "{line}\r\n"
	let field = line
	var sent = 0 as Count
	while sent < MostLines 'stream'
		_ = try conn.send(field) otherwise break
		sent = sent + 1
	end 'stream'
	try conn.close() otherwise ignore
	return "stoppedEarly={sent < MostLines}"
end 'streamAHead'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let boundPort = listener.port()
	let peer = async streamAHead(listener)
	let outcome = try HttpClient.get("http://127.0.0.1:{boundPort}/") otherwise (e) 'failed'
		print("client={e.name} peer={await peer}\n")
		return 0
	end 'failed'
	print("client=answered {outcome.statusCode().number()} peer={await peer}\n")
	return 0
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let listenerResult = exchangeOver(listener)
	try listener.close() otherwise ignore
	return listenerResult
end 'main'
```
```stdout
client=invalidResponse peer=stoppedEarly=true
```
```exitcode
0
```

<!-- test: http-client.repeated-response-headers-are-combined -->
<!-- tier: stdlib/net/http -->
```maxon
function finalResponseOf(head String) returns HttpResponse throws HttpError
	match try httpResponseStatusOf(head) 'status'
		final(response) then return response.clone()
		interim then throw HttpError.invalidResponse
	end 'status'
end 'finalResponseOf'

function main() returns ExitCode
	let response = try finalResponseOf("HTTP/1.1 200 OK\r\nVary: Accept\r\nContent-Length: 2\r\nSet-Cookie: a=1; Expires=Wed, 21 Oct 2026 07:28:00 GMT\r\nVARY: Origin\r\nSet-Cookie: b=2\r\nContent-Length: 2") otherwise return 1
	let vary = try response.header("vary") otherwise "absent"
	let cookies = try response.header("set-cookie") otherwise "absent"
	let length = try response.header("content-length") otherwise "absent"
	print("vary={vary}\n")
	print("cookies={cookies.split("\n").count()}\n")
	for cookie in cookies.split("\n") 'eachCookie'
		print("cookie={cookie}\n")
	end 'eachCookie'
	print("length={length}\n")
	return 0
end 'main'
```
```stdout
vary=Accept, Origin
cookies=2
cookie=a=1; Expires=Wed, 21 Oct 2026 07:28:00 GMT
cookie=b=2
length=2
```
```exitcode
0
```

<!-- test: http-client.conflicting-repeated-singleton-headers-are-refused -->
```maxon
function verdict(head String) returns String
	var fields = HeadFields.create()
	return match consumes parseRequestHead("{head}\r\n\r\n".toByteArray(), from: 0, maxHead: 32768, maxLine: 8192, maxFields: 100, fields: fields) 'parsed'
		parsed gives "accepted"
		needsMore gives "unfinished"
		refused(status) gives "refused {status.number()}"
	end 'parsed'
end 'verdict'

function main() returns ExitCode
	print("host-once={verdict("GET / HTTP/1.1\r\nHost: a")}\n")
	print("host-twice={verdict("GET / HTTP/1.1\r\nHost: a\r\nHost: a")}\n")
	print("length-agreeing={verdict("POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 2\r\nContent-Length: 2")}\n")
	print("length-conflicting={verdict("POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 2\r\nContent-Length: 3")}\n")
	return 0
end 'main'
```
```stdout
host-once=accepted
host-twice=refused 400
length-agreeing=refused 400
length-conflicting=refused 400
```
```exitcode
0
```

<!-- test: http-client.a-response-header-name-is-a-token-and-host-is-a-request-rule -->
<!-- tier: stdlib/net/http -->
```maxon
function finalResponseOf(head String) returns HttpResponse throws HttpError
	match try httpResponseStatusOf(head) 'status'
		final(response) then return response.clone()
		interim then throw HttpError.invalidResponse
	end 'status'
end 'finalResponseOf'

function verdict(raw String) returns String
	let response = try finalResponseOf(raw) otherwise (e) 'refused'
		return e.name
	end 'refused'
	let host = try response.header("host") otherwise "absent"
	return "accepted host={host}"
end 'verdict'

function unfolded(raw String) returns String
	let response = try finalResponseOf(raw) otherwise (e) 'refused'
		return e.name
	end 'refused'
	let folded = try response.header("x-folded") otherwise "absent"
	return "accepted x-folded=[{folded.replace(NoBreakSpace, with: NoBreakSpaceSpelling)}]"
end 'unfolded'

let NoBreakSpace = " "

let NoBreakSpaceSpelling = "<nbsp>"

function main() returns ExitCode
	print("space-before-colon={verdict("HTTP/1.1 200 OK\r\nX-Bad : 1\r\n\r\n")}\n")
	print("folded={unfolded("HTTP/1.1 200 OK\r\nX-Folded: a\r\n b\r\n\t c\r\n\r\n")}\n")
	print("folded-keeps-a-no-break-space={unfolded("HTTP/1.1 200 OK\r\nX-Folded: a\r\n  b \r\n\r\n")}\n")
	print("folded-with-nothing-to-continue={unfolded("HTTP/1.1 200 OK\r\n b\r\n\r\n")}\n")
	print("control={verdict("HTTP/1.1 200 OK\r\nX-Ctl: a\x01b\r\n\r\n")}\n")
	print("host-twice={verdict("HTTP/1.1 200 OK\r\nHost: a\r\nHost: b\r\n\r\n")}\n")
	print("no-reason={verdict("HTTP/1.1 204\r\n\r\n")}\n")
	return 0
end 'main'
```
```stdout
space-before-colon=invalidResponse
folded=accepted x-folded=[a b c]
folded-keeps-a-no-break-space=accepted x-folded=[a <nbsp>b<nbsp>]
folded-with-nothing-to-continue=invalidResponse
control=invalidResponse
host-twice=accepted host=a, b
no-reason=accepted host=absent
```
```exitcode
0
```

### HTTP GET

<!-- test: http-client.get -->
<!-- network: live -->
```maxon
function doGet() returns ExitCode throws HttpError
	let response = try HttpClient.get("http://httpbin.org/get")
	if response.statusCode().number() == 200 'ok'
		return 0
	end 'ok'
	return 1
end 'doGet'

function main() returns ExitCode
	let p = async doGet()
	let result = try await p otherwise 99
	return result
end 'main'
```
```exitcode
0
```

### HTTP POST

<!-- test: http-client.post -->
<!-- network: live -->
```maxon
function doPost() returns ExitCode throws HttpError
	let response = try HttpClient.post("http://httpbin.org/post", body: "hello=world")
	if response.statusCode().number() == 200 'ok'
		return 0
	end 'ok'
	return 1
end 'doPost'

function main() returns ExitCode
	let p = async doPost()
	let result = try await p otherwise 99
	return result
end 'main'
```
```exitcode
0
```

### Status 404

<!-- test: http-client.status-404 -->
<!-- network: live -->
```maxon
function doGet() returns ExitCode throws HttpError
	let response = try HttpClient.get("http://httpbin.org/status/404")
	if response.statusCode().number() == 404 'notFound'
		return 0
	end 'notFound'
	return 1
end 'doGet'

function main() returns ExitCode
	let p = async doGet()
	let result = try await p otherwise 99
	return result
end 'main'
```
```exitcode
0
```

### Response Body Contains Expected Content

<!-- test: http-client.response-body -->
<!-- network: live -->
```maxon
function doGet() returns ExitCode throws HttpError
	let response = try HttpClient.get("http://httpbin.org/get")
	let body = response.body()
	if body.contains("httpbin.org") 'hasContent'
		return 0
	end 'hasContent'
	return 1
end 'doGet'

function main() returns ExitCode
	let p = async doGet()
	let result = try await p otherwise 99
	return result
end 'main'
```
```exitcode
0
```

### Async HTTP with Concurrent File I/O

Verify the interleaving of a file probe and an HTTP connect on one processor: the probe is a blocking system call,
which parks nothing, and the connect blocks on the network (`GoBlockNet`), so `main` runs again between the dial and
its refusal, and the request's failure still reaches `try await`.

<!-- test: http-client.async-trace-interleave -->
<!-- AsyncTrace -->
<!-- procs: 1 -->
<!-- preempt: off -->
<!-- schedule: held -->
⭐⭐ **A TRACE CASE AND A LIVE HOST ARE INCOMPATIBLE.** A trace pins an INTERLEAVING, and a live host makes
that interleaving a function of somebody else's latency. So the target is a port this program binds on
`127.0.0.1`, at a port the kernel picks, and closes before the dial, so the kernel refuses the connection
with no live host and the case needs no `--network`. `async-tcp.md` keeps the same separation: its
`AsyncTrace` cases carry no `network: live`, and its `network: live` case carries no trace.

⚠ **THE DIAL IS REFUSED, BECAUSE A REQUEST THAT REACHED A PEER WOULD HAVE MORE PARKS THAN ANYTHING ORDERS.**
Once a dial completes the HTTP task parks again for its send and its receive, and ending that request takes
a second party, a timer or a closing listener, whose lines would land among those parks wherever the machine
happened to run them. A refused dial ends the HTTP task at the connect's resume, so its last traced line is
that resume and nothing else is running to meet it. `async-tcp.md`'s `trace-send-and-recv` pins the send and
receive pairs on one thread, where no other line can arrive between them.

⚠ **THE `sleep` COMES LAST, BECAUSE NOTHING ORDERS A TIMER AGAINST A POLLER.** `main` sleeps after
`try await` has returned, with every other thread finished, so its `GoSleep`, the processor's stop and start
while nothing runs, and its wake are ordered by `main` alone. The held schedule ends the dial's park before the
processor stops and the sleep's after it. No preemption, so the monitor never takes the processor from the file probe's
system call.

Both addresses are literals, which wait on no resolver, so the bind does not park and the HTTP connect
parks once, for the dial.
```maxon
let napMs = 1

function doHttp(port NetworkPort) returns ExitCode throws HttpError
	let response = try HttpClient.get("http://127.0.0.1:{port}/get")
	if response.statusCode().number() == StatusCode.ok.number() 'ok'
		return 0
	end 'ok'
	return 1
end 'doHttp'

function doFileIo() returns ExitCode
	let exists = File.exists(FilePath from "no_such_file.txt")
	if exists 'found'
		return 1
	end 'found'
	return 0
end 'doFileIo'

function main() returns ExitCode
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let port = listener.port()
	try listener.close() otherwise ignore
	let fileTask = async doFileIo()
	let httpTask = async doHttp(port)
	let fileResult = await fileTask
	let httpResult = try await httpTask otherwise 99
	sleep(napMs)
	return try httpResult + fileResult otherwise panic("out of range")
end 'main'
```
```exitcode
99
```
```stderr
ProcStart p=0
GoCreate g=1 p=0
GoStart g=1 p=0
GoCreate g=2 p=0
GoCreate g=3 p=0
GoBlockRecv g=1 p=0
GoStart g=2 p=0
GoEnd g=2 p=0
GoUnblock g=1 p=0
GoStart g=3 p=0
GoBlockNet g=3 p=0
GoStart g=1 p=0
GoBlockRecv g=1 p=0
GoUnblock g=3 p=0
GoStart g=3 p=0
GoEnd g=3 p=0
GoUnblock g=1 p=0
GoStart g=1 p=0
GoSleep g=1 p=0
ProcStop p=0
ProcStart p=0
GoUnblock g=1 p=0
GoStart g=1 p=0
GoEnd g=1 p=0
ProcStop p=0
ProcStart p=0
```

### Response Headers

<!-- test: http-client.response-headers -->
<!-- network: live -->
```maxon
function doGet() returns ExitCode throws HttpError
	let response = try HttpClient.get("http://httpbin.org/get")
	let contentType = try response.header("content-type")
	if contentType.contains("application/json") 'ok'
		return 0
	end 'ok'
	return 1
end 'doGet'

function main() returns ExitCode
	let p = async doGet()
	let result = try await p otherwise 99
	return result
end 'main'
```
```exitcode
0
```
