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
- `HttpHeaders` — a head's fields by name, without regard to case; `set` refuses a name or a value that would end its line
- `HttpMethod` — enum of HTTP methods (get, post, put, delete, head, patch)
- `HttpError` — error union for HTTP operations: `invalidUrl`, `connectFailed`, `sendFailed`, `recvFailed`,
  `invalidResponse`, `unsupportedScheme`, `timedOut`, `bodyTooLarge`, `tlsFailed(error TlsError)` for a TLS
  failure, which carries the `TlsError`, and `redirectRefused(reason, location)` for a redirect that is not followed
- `StatusCode` — union of named status codes plus `other(code HttpStatusNumber)`; `number()` gives the code
- `HttpClientLimits` — `timeoutMs` bounds the whole `send`, connect and redirects included (default 30000);
  `maxBodyBytes` caps the body of the response returned (default `HttpBodyCap.unbounded`)
- `HttpRedirects` — `followed(atMost)`, the default with 10, or `returned`; a followed redirect that leaves the first
  request's origin takes no credentials with it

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
  try request.setHeader("content-type", value: "application/json") otherwise return 1
  request.setBody("hello=world")
  let response = try HttpClient.send(request)
  print(response.statusCode().number())
  return 0
end 'postData'
```

**HTTPS:** an `https` URL is fetched over TLS (`specs/http-tls.md`): port 443 unless the URL names one, the URL's host
as the server name and the name the certificate must match, ALPN `http/1.1`, the system roots unless
`HttpClient.send(request, limits:, tls:, redirects:)` is given its own `TlsClientOptions`.

**Limitations:**
- A URL whose scheme is neither `http` nor `https` throws `HttpError.unsupportedScheme` before any connection is
  attempted
- A request is sent with `Connection: close` unless the caller sets `Connection`; a response is read to its
  `Content-Length`, through its chunked framing, or to the close when it declares neither. A `101 Switching
  Protocols` is refused (`invalidResponse`)
- A redirect to `http` from `https` is not followed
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
			proxyFailed gives 12
			unsupportedScheme gives 7
			invalidUrl gives 2
			connectFailed gives 3
			sendFailed gives 4
			recvFailed gives 5
			invalidResponse gives 6
			timedOut gives 8
			bodyTooLarge gives 9
			tlsFailed gives 10
			redirectRefused gives 11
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
	try chosen.setHeader("Connection", value: "keep-alive") otherwise panic("the choice is a field a head may carry")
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
	try request.setHeader("Connection", value: "keep-alive") otherwise panic("the choice is a field a head may carry")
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
		found gives StatusCode.seeOther
		seeOther gives StatusCode.notModified
		notModified gives StatusCode.temporaryRedirect
		temporaryRedirect gives StatusCode.permanentRedirect
		permanentRedirect gives StatusCode.badRequest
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
27 named statuses round-trip
```
```exitcode
0
```

<!-- test: http-client.a-chain-of-redirects-is-followed -->
<!-- procs: 1 -->
**A REDIRECT IS FOLLOWED, AND THE ANSWER SAYS WHICH URL GAVE IT.** The `301` makes a `GET` without its body of the
`POST`, the `307` keeps what it is given, and each request has a connection of its own. The body of a redirect that
is followed is not the response's.
```maxon
let RequestBytes = 4096

typealias ReplyCount = int(0 to 100)

// answer serves a connection for each request, each with the next of `replies`, until one asks for /end.
function answer(mutates listener TcpListener, replies StringArray) returns String
	var seen = ""
	var next = 0 as ReplyCount
	while true 'eachRequest'
		var conn = try listener.accept() otherwise return "{seen}accept-failed\n"
		let bytes = try conn.readSome(RequestBytes) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return "{seen}recv-failed\n"
		end 'connEnded'
		let request = String.from(bytes)
		let lines = request.split("\r\n")
		let line = try lines.get(0) otherwise panic("a split gives a part")
		let ends = line.startsWith("GET /end ")
		var reply = "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"
		if not ends 'listed'
			seen = "{seen}{line} body={request.endsWith("hello")}\n"
			reply = (try replies.get(next as ElementIndex) otherwise "HTTP/1.1 500 Unexpected\r\nContent-Length: 0\r\n\r\n").clone()
			next = try next + 1 otherwise panic("more requests than the case makes")
		end 'listed'
		_ = try conn.send(reply) otherwise 'unsent'
			try conn.close() otherwise ignore
			return "{seen}send-failed\n"
		end 'unsent'
		try conn.close() otherwise ignore
		if ends then break 'eachRequest'
	end 'eachRequest'
	return seen
end 'answer'

function outcomeOf(request HttpRequest, port NetworkPort) returns String
	let response = try HttpClient.send(request) otherwise (e) 'failed'
		return "failed {e.name}"
	end 'failed'
	let answeredBy = match response.url() 'answered'
		some(from) gives from.toString()
		none gives "no url"
	end 'answered'
	return "{response.statusCode().number()} [{response.body()}] url-ok={answeredBy == "http://127.0.0.1:{port}/c?q=1"}"
end 'outcomeOf'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let port = listener.port()
	var request = try HttpRequest.create(HttpMethod.post, url: "http://127.0.0.1:{port}/a") otherwise panic("a request")
	request.setBody("hello")
	let peer = async answer(listener, replies: ["HTTP/1.1 301 Moved Permanently\r\nLocation: /b\r\nContent-Length: 6\r\n\r\nunread", "HTTP/1.1 307 Temporary Redirect\r\nLocation: c?q=1\r\nContent-Length: 0\r\n\r\n", "HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\ndone"])
	let outcome = outcomeOf(request, port: port)
	_ = try HttpClient.get("http://127.0.0.1:{port}/end") otherwise panic("the peer takes the last request")
	print("{await peer}{outcome}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
POST /a HTTP/1.1 body=true
GET /b HTTP/1.1 body=false
GET /c?q=1 HTTP/1.1 body=false
200 [done] url-ok=true
```
```exitcode
0
```

<!-- test: http-client.a-redirect-past-the-limit-is-refused -->
<!-- procs: 1 -->
**THE LIMIT COUNTS THE REDIRECTS FOLLOWED, SO A CHAIN THAT NEVER ENDS MAKES ONE REQUEST MORE THAN IT.** The peer
redirects every request to itself until the program asks for `/end`: `followed(3)` makes 4 requests and the default 11,
and either ends in `redirectRefused(tooMany)`. It carries the `Location` as it came, never the URL that it resolves to,
which here holds the user name and password of the request's URL.
```maxon
typealias RequestCount = int(0 to 100)

let RequestBytes = 4096

function redirectEveryRequest(mutates listener TcpListener) returns RequestCount
	var requests = 0 as RequestCount
	while true 'eachRequest'
		var conn = try listener.accept() otherwise break 'eachRequest'
		let bytes = try conn.readSome(RequestBytes) otherwise 'connEnded'
			try conn.close() otherwise ignore
			break 'eachRequest'
		end 'connEnded'
		let ends = String.from(bytes).startsWith("GET /end ")
		if not ends then requests = try requests + 1 otherwise panic("a chain that the limit did not end")
		let reply = "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n" if ends else "HTTP/1.1 302 Found\r\nLocation: /again\r\nContent-Length: 0\r\n\r\n"
		_ = try conn.send(reply) otherwise 'unsent'
			try conn.close() otherwise ignore
			break 'eachRequest'
		end 'unsent'
		try conn.close() otherwise ignore
		if ends then break 'eachRequest'
	end 'eachRequest'
	return requests
end 'redirectEveryRequest'

function sent(request HttpRequest, byDefault bool, redirects HttpRedirects) returns HttpResponse throws HttpError
	if byDefault then return try HttpClient.send(request)
	return try HttpClient.send(request, redirects: redirects)
end 'sent'

function outcomeOf(request HttpRequest, byDefault bool, redirects HttpRedirects) returns String
	let response = try sent(request, byDefault: byDefault, redirects: redirects) otherwise (e) 'refused'
		return match e 'why'
			redirectRefused(reason, location) gives "{reason.name} [{location}]"
			invalidUrl or
			proxyFailed or
			connectFailed or
			sendFailed or
			recvFailed or
			invalidResponse or
			unsupportedScheme or
			timedOut or
			bodyTooLarge or
			tlsFailed gives e.name
		end 'why'
	end 'refused'
	return "answered {response.statusCode().number()}"
end 'outcomeOf'

// chaseOn sends one request into the endless chain: with `send`'s own redirects where `byDefault`, else with `redirects`.
function chaseOn(byDefault bool, redirects HttpRedirects) returns String
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return "bind-failed"
	let outcome = chase(listener, byDefault: byDefault, redirects: redirects)
	try listener.close() otherwise ignore
	return outcome
end 'chaseOn'

function chase(mutates listener TcpListener, byDefault bool, redirects HttpRedirects) returns String
	let port = listener.port()
	let request = try HttpRequest.create(HttpMethod.get, url: "http://user:secret@127.0.0.1:{port}/") otherwise panic("a request")
	let peer = async redirectEveryRequest(listener)
	let outcome = outcomeOf(request, byDefault: byDefault, redirects: redirects)
	_ = try HttpClient.get("http://127.0.0.1:{port}/end") otherwise panic("the peer takes the last request")
	return "{outcome} requests={await peer}"
end 'chase'

function main() returns ExitCode
	print("followed(3): {chaseOn(false, redirects: HttpRedirects.followed(3))}\n")
	print("default: {chaseOn(true, redirects: HttpRedirects.returned)}\n")
	print("returned: {chaseOn(false, redirects: HttpRedirects.returned)}\n")
	return 0
end 'main'
```
```stdout
followed(3): tooMany [/again] requests=4
default: tooMany [/again] requests=11
returned: answered 302 requests=1
```
```exitcode
0
```

<!-- test: http-client.credentials-do-not-follow-a-redirect-to-another-port -->
<!-- procs: 1 -->
**ANOTHER PORT IS ANOTHER ORIGIN, AND WHAT A REDIRECT THERE DROPPED STAYS DROPPED BACK AT THE FIRST.** The first
server redirects to the second and the second back: `Authorization` and `Cookie` reach the first request alone, and
a field the client knows nothing of reaches all three. A request is sent with the default redirects.
```maxon
let RequestBytes = 4096

function seenIn(request String) returns String
	var seen = ""
	for line in request.split("\r\n") 'eachLine'
		if line.startsWith("GET ") 'requestLine'
			seen = line.clone()
		end 'requestLine'
		if line.startsWith("Authorization:") or line.startsWith("Cookie:") or line.startsWith("X-Demo:") 'aWatchedField'
			seen = "{seen} [{line}]"
		end 'aWatchedField'
	end 'eachLine'
	return seen
end 'seenIn'

typealias ReplyCount = int(0 to 100)

// answer serves a connection for each request, each with the next of `replies`, until one asks for /end.
function answer(mutates listener TcpListener, replies StringArray) returns String
	var seen = ""
	var next = 0 as ReplyCount
	while true 'eachRequest'
		var conn = try listener.accept() otherwise return "{seen}accept-failed\n"
		let bytes = try conn.readSome(RequestBytes) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return "{seen}recv-failed\n"
		end 'connEnded'
		let line = seenIn(String.from(bytes))
		let ends = line.startsWith("GET /end ")
		var reply = "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"
		if not ends 'listed'
			seen = "{seen}{line}\n"
			reply = (try replies.get(next as ElementIndex) otherwise "HTTP/1.1 500 Unexpected\r\nContent-Length: 0\r\n\r\n").clone()
			next = try next + 1 otherwise panic("more requests than the case makes")
		end 'listed'
		_ = try conn.send(reply) otherwise 'unsent'
			try conn.close() otherwise ignore
			return "{seen}send-failed\n"
		end 'unsent'
		try conn.close() otherwise ignore
		if ends then break 'eachRequest'
	end 'eachRequest'
	return seen
end 'answer'

function redirectTo(location String) returns String
	return "HTTP/1.1 307 Temporary Redirect\r\nLocation: {location}\r\nContent-Length: 0\r\n\r\n"
end 'redirectTo'

function outcomeOf(request HttpRequest) returns String
	let response = try HttpClient.send(request) otherwise (e) 'failed'
		return "failed {e.name}"
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}]"
end 'outcomeOf'

function endPeer(port NetworkPort)
	_ = try HttpClient.get("http://127.0.0.1:{port}/end") otherwise panic("the peer takes the last request")
end 'endPeer'

function exchange(mutates first TcpListener, mutates second TcpListener)
	let firstPort = first.port()
	let secondPort = second.port()
	var request = try HttpRequest.create(HttpMethod.get, url: "http://127.0.0.1:{firstPort}/a") otherwise panic("a request")
	try request.setHeader("Authorization", value: "Bearer t") otherwise panic("a field")
	try request.setHeader("Cookie", value: "s=1") otherwise panic("a field")
	try request.setHeader("X-Demo", value: "kept") otherwise panic("a field")
	let atFirst = async answer(first, replies: [redirectTo("http://127.0.0.1:{secondPort}/b"), "HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\ndone"])
	let atSecond = async answer(second, replies: [redirectTo("http://127.0.0.1:{firstPort}/c")])
	let outcome = outcomeOf(request)
	endPeer(firstPort)
	endPeer(secondPort)
	print("first:\n{await atFirst}second:\n{await atSecond}{outcome}\n")
end 'exchange'

function main() returns ExitCode
	var first = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("a listener")
	var second = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("a listener")
	exchange(first, second: second)
	try first.close() otherwise ignore
	try second.close() otherwise ignore
	return 0
end 'main'
```
```stdout
first:
GET /a HTTP/1.1 [Authorization: Bearer t] [Cookie: s=1] [X-Demo: kept]
GET /c HTTP/1.1 [X-Demo: kept]
second:
GET /b HTTP/1.1 [X-Demo: kept]
200 [done]
```
```exitcode
0
```

<!-- test: http-client.each-redirect-status-makes-its-own-request -->
<!-- procs: 1 -->
**THE STATUS SAYS WHAT THE NEXT REQUEST KEEPS.** Every request is sent with a body and a `Content-Type`, and each line
reads what the origin got from `get`, `head`, `post`, `put` and `delete` in turn. `301` and `302` make a `GET` of a
`POST` alone, `303` of every method but `HEAD`, each without the body and its `Content-Type`; `307` and `308` change
nothing.
```maxon
let Echoed = HttpFieldName from "X-Echo"

let Methods = [HttpMethod.get, HttpMethod.head, HttpMethod.post, HttpMethod.put, HttpMethod.delete]

type OriginHandler implements HttpHandler
	static function create() returns OriginHandler
		return OriginHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		var fields = HttpFields.create()
		let target = live.request.target()
		if target == "/echo" 'echo'
			let contentType = match live.request.field(HttpFieldName.contentType) 'type'
				found(value) gives value.clone()
				absent gives "-"
			end 'type'
			let echo = try HttpFieldValue.of("{live.request.method.name}({String.from(live.requestBody)},{contentType})") otherwise return live.fail(StatusCode.internalServerError)
			try fields.add(Echoed, value: echo) otherwise return live.fail(StatusCode.internalServerError)
			return live.respond(HttpAnswer.create(StatusCode.ok, fields: fields, body: ""))
		end 'echo'
		try fields.add(HttpFieldName.location, value: HttpFieldValue from "/echo") otherwise return live.fail(StatusCode.internalServerError)
		return live.respond(HttpAnswer.create(statusFor(target), fields: fields, body: ""))
	end 'handle'
end 'OriginHandler'

function statusFor(target String) returns StatusCode
	if target == "/301" then return StatusCode.movedPermanently
	if target == "/302" then return StatusCode.found
	if target == "/303" then return StatusCode.seeOther
	if target == "/307" then return StatusCode.temporaryRedirect
	if target == "/308" then return StatusCode.permanentRedirect
	return StatusCode.notFound
end 'statusFor'

function echoOf(method HttpMethod, url String) returns String
	var request = try HttpRequest.create(method, url: url) otherwise panic("a request")
	try request.setHeader("Content-Type", value: "text/plain") otherwise panic("a field")
	request.setBody("hi")
	let response = try HttpClient.send(request) otherwise (e) 'failed'
		return "failed-{e.name}"
	end 'failed'
	return try response.header("X-Echo") otherwise "no-echo-{response.statusCode().number()}"
end 'echoOf'

function originOver(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(OriginHandler.create()))
end 'originOver'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	let port = server.port()
	let origin = originOver(server)
	for status in ["301", "302", "303", "307", "308"] 'eachStatus'
		var line = "{status}:"
		for method in Methods 'eachMethod'
			line = "{line} {echoOf(method, url: "http://127.0.0.1:{port}/{status}")}"
		end 'eachMethod'
		print("{line}\n")
	end 'eachStatus'
	origin.stop(1000)
	return 0
end 'main'
```
```stdout
301: get(hi,text/plain) head(hi,text/plain) get(,-) put(hi,text/plain) delete(hi,text/plain)
302: get(hi,text/plain) head(hi,text/plain) get(,-) put(hi,text/plain) delete(hi,text/plain)
303: get(,-) head(,-) get(,-) get(,-) get(,-)
307: get(hi,text/plain) head(hi,text/plain) post(hi,text/plain) put(hi,text/plain) delete(hi,text/plain)
308: get(hi,text/plain) head(hi,text/plain) post(hi,text/plain) put(hi,text/plain) delete(hi,text/plain)
```
```exitcode
0
```

<!-- test: http-client.a-redirect-that-is-not-followed-is-the-response -->
<!-- procs: 1 -->
**WHAT IS NO REDIRECT TO FOLLOW IS THE RESPONSE, AS IT CAME.** A `300` or a `304` with a `Location`, a `302` without
one or with an empty one, and under `returned` any redirect: each `send` makes one request, gives the answer's status,
body and `Location`, and `url()` is the URL that was asked. A response that a program made has no URL.
```maxon
let RequestBytes = 4096

typealias ReplyCount = int(0 to 100)

// answer serves a connection for each request, each with the next of `replies`, until one asks for /end.
function answer(mutates listener TcpListener, replies StringArray) returns ReplyCount
	var next = 0 as ReplyCount
	while true 'eachRequest'
		var conn = try listener.accept() otherwise break 'eachRequest'
		let bytes = try conn.readSome(RequestBytes) otherwise 'connEnded'
			try conn.close() otherwise ignore
			break 'eachRequest'
		end 'connEnded'
		let ends = String.from(bytes).startsWith("GET /end ")
		var reply = "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"
		if not ends 'listed'
			reply = (try replies.get(next as ElementIndex) otherwise "HTTP/1.1 500 Unexpected\r\nContent-Length: 0\r\n\r\n").clone()
			next = try next + 1 otherwise panic("more requests than the case makes")
		end 'listed'
		_ = try conn.send(reply) otherwise 'unsent'
			try conn.close() otherwise ignore
			break 'eachRequest'
		end 'unsent'
		try conn.close() otherwise ignore
		if ends then break 'eachRequest'
	end 'eachRequest'
	return next
end 'answer'

function outcomeOf(url String, redirects HttpRedirects) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise panic("a request")
	let response = try HttpClient.send(request, redirects: redirects) otherwise (e) 'failed'
		return "failed {e.name}"
	end 'failed'
	let location = try response.header("Location") otherwise "-"
	let asked = match response.url() 'answered'
		some(from) gives from.toString() == url
		none gives false
	end 'answered'
	return "{response.statusCode().number()} [{response.body()}] location=[{location}] asked-url={asked}"
end 'outcomeOf'

function exchange(mutates listener TcpListener)
	let port = listener.port()
	let url = "http://127.0.0.1:{port}/a"
	let peer = async answer(listener, replies: ["HTTP/1.1 300 Multiple Choices\r\nLocation: /b\r\nContent-Length: 4\r\n\r\nmany", "HTTP/1.1 304 Not Modified\r\nLocation: /b\r\n\r\n", "HTTP/1.1 302 Found\r\nContent-Length: 4\r\n\r\nnone", "HTTP/1.1 302 Found\r\nLocation: \r\nContent-Length: 5\r\n\r\nempty", "HTTP/1.1 302 Found\r\nLocation: /b\r\nContent-Length: 5\r\n\r\nmoved"])
	let followed = HttpRedirects.followed(10)
	print("{outcomeOf(url, redirects: followed)}\n{outcomeOf(url, redirects: followed)}\n{outcomeOf(url, redirects: followed)}\n{outcomeOf(url, redirects: followed)}\n")
	print("returned: {outcomeOf(url, redirects: HttpRedirects.returned)}\n")
	_ = try HttpClient.get("http://127.0.0.1:{port}/end") otherwise panic("the peer takes the last request")
	print("requests={await peer}\n")
end 'exchange'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	exchange(listener)
	try listener.close() otherwise ignore
	let made = HttpResponse.create(StatusCode.found, reasonPhrase: "", responseHeaders: HttpHeaders.create(), responseBody: "")
	match made.url() 'made'
		some(from) then print("made: {from.toString()}\n")
		none then print("made: no url\n")
	end 'made'
	return 0
end 'main'
```
```stdout
300 [many] location=[/b] asked-url=true
304 [] location=[/b] asked-url=true
302 [none] location=[-] asked-url=true
302 [empty] location=[] asked-url=true
returned: 302 [moved] location=[/b] asked-url=true
requests=5
made: no url
```
```exitcode
0
```

<!-- test: http-client.a-location-that-names-a-host-replaces-the-callers -->
<!-- procs: 1 -->
**A `Host` THE CALLER SET GOES ON ONLY WHERE `Location` NAMES NO HOST.** Behind a relative `Location` the credentials and
the `Host` are all kept. One that spells the first server's own host and port keeps the credentials and takes that
authority as its `Host`. A `//` one that leads to another port takes neither.
```maxon
let RequestBytes = 4096

typealias ReplyCount = int(0 to 100)

function seenIn(request String) returns String
	var seen = ""
	for line in request.split("\r\n") 'eachLine'
		if line.startsWith("GET ") 'requestLine'
			seen = line.clone()
		end 'requestLine'
		if line.startsWith("Host:") or line.startsWith("Authorization:") or line.startsWith("Cookie:") 'aWatchedField'
			seen = "{seen} [{line}]"
		end 'aWatchedField'
	end 'eachLine'
	return seen
end 'seenIn'

// answer serves a connection for each request, each with the next of `replies`, until one asks for /end.
function answer(mutates listener TcpListener, replies StringArray) returns String
	var seen = ""
	var next = 0 as ReplyCount
	while true 'eachRequest'
		var conn = try listener.accept() otherwise return "{seen}accept-failed\n"
		let bytes = try conn.readSome(RequestBytes) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return "{seen}recv-failed\n"
		end 'connEnded'
		let line = seenIn(String.from(bytes))
		let ends = line.startsWith("GET /end ")
		var reply = "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"
		if not ends 'listed'
			seen = "{seen}{line}\n"
			reply = (try replies.get(next as ElementIndex) otherwise "HTTP/1.1 500 Unexpected\r\nContent-Length: 0\r\n\r\n").clone()
			next = try next + 1 otherwise panic("more requests than the case makes")
		end 'listed'
		_ = try conn.send(reply) otherwise 'unsent'
			try conn.close() otherwise ignore
			return "{seen}send-failed\n"
		end 'unsent'
		try conn.close() otherwise ignore
		if ends then break 'eachRequest'
	end 'eachRequest'
	return seen
end 'answer'

function redirectTo(location String) returns String
	return "HTTP/1.1 307 Temporary Redirect\r\nLocation: {location}\r\nContent-Length: 0\r\n\r\n"
end 'redirectTo'

function fetch(url String)
	var request = try HttpRequest.create(HttpMethod.get, url: url) otherwise panic("a request")
	try request.setHeader("Host", value: "demo.test") otherwise panic("a field")
	try request.setHeader("Authorization", value: "Bearer t") otherwise panic("a field")
	try request.setHeader("Cookie", value: "s=1") otherwise panic("a field")
	_ = try HttpClient.send(request) otherwise (e) 'failed'
		print("failed {e.name}\n")
		return
	end 'failed'
end 'fetch'

function endPeer(port NetworkPort)
	_ = try HttpClient.get("http://127.0.0.1:{port}/end") otherwise panic("the peer takes the last request")
end 'endPeer'

function exchange(mutates first TcpListener, mutates second TcpListener)
	let firstPort = first.port()
	let secondPort = second.port()
	let done = "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"
	let atFirst = async answer(first, replies: [redirectTo("/next"), done.clone(), redirectTo("http://127.0.0.1:{firstPort}/next"), done.clone(), redirectTo("//127.0.0.1:{secondPort}/next")])
	let atSecond = async answer(second, replies: [done.clone()])
	for _ in 0 upto 3 'eachLocation'
		fetch("http://127.0.0.1:{firstPort}/a")
	end 'eachLocation'
	endPeer(firstPort)
	endPeer(secondPort)
	let seen = "first:\n{await atFirst}second:\n{await atSecond}"
	print(seen.replace("127.0.0.1:{firstPort}", with: "first").replace("127.0.0.1:{secondPort}", with: "second"))
end 'exchange'

function main() returns ExitCode
	var first = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("a listener")
	var second = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("a listener")
	exchange(first, second: second)
	try first.close() otherwise ignore
	try second.close() otherwise ignore
	return 0
end 'main'
```
```stdout
first:
GET /a HTTP/1.1 [Host: demo.test] [Authorization: Bearer t] [Cookie: s=1]
GET /next HTTP/1.1 [Host: demo.test] [Authorization: Bearer t] [Cookie: s=1]
GET /a HTTP/1.1 [Host: demo.test] [Authorization: Bearer t] [Cookie: s=1]
GET /next HTTP/1.1 [Host: first] [Authorization: Bearer t] [Cookie: s=1]
GET /a HTTP/1.1 [Host: demo.test] [Authorization: Bearer t] [Cookie: s=1]
second:
GET /next HTTP/1.1 [Host: second]
```
```exitcode
0
```

<!-- test: http-client.a-location-is-encoded-or-refused -->
<!-- procs: 1 -->
**A SPACE OR A BYTE THAT IS NOT ASCII IN A `Location`'S PATH IS PERCENT-ENCODED, AND ONE THAT IS NO URL FOR A REQUEST
IS REFUSED.** A fragment that `Location` lacks is taken from the URL before. Two lines, a bad percent escape and a
scheme other than `http` and `https` are `redirectRefused`, which carries the `Location` as it came.
```maxon
let RequestBytes = 4096

typealias ReplyCount = int(0 to 100)

// answer serves a connection for each request, each with the next of `replies`, until one asks for /end.
function answer(mutates listener TcpListener, replies StringArray) returns String
	var seen = ""
	var next = 0 as ReplyCount
	while true 'eachRequest'
		var conn = try listener.accept() otherwise return "{seen} accept-failed"
		let bytes = try conn.readSome(RequestBytes) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return "{seen} recv-failed"
		end 'connEnded'
		let request = String.from(bytes)
		let line = (try request.split("\r\n").get(0) otherwise panic("a split gives a part")).clone()
		let ends = line.startsWith("GET /end ")
		var reply = "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"
		if not ends 'listed'
			seen = "{seen} <{line}>"
			reply = (try replies.get(next as ElementIndex) otherwise "HTTP/1.1 500 Unexpected\r\nContent-Length: 0\r\n\r\n").clone()
			next = try next + 1 otherwise panic("more requests than the case makes")
		end 'listed'
		_ = try conn.send(reply) otherwise 'unsent'
			try conn.close() otherwise ignore
			return "{seen} send-failed"
		end 'unsent'
		try conn.close() otherwise ignore
		if ends then break 'eachRequest'
	end 'eachRequest'
	return seen
end 'answer'

function outcomeOf(url String) returns String
	let response = try HttpClient.get(url) otherwise (e) 'refused'
		return match e 'why'
			redirectRefused(reason, location) gives "{reason.name} [{location}]"
			invalidUrl or
			proxyFailed or
			connectFailed or
			sendFailed or
			recvFailed or
			invalidResponse or
			unsupportedScheme or
			timedOut or
			bodyTooLarge or
			tlsFailed gives e.name
		end 'why'
	end 'refused'
	return match response.url() 'answered'
		some(from) gives "{response.statusCode().number()} {from.toString()}"
		none gives "no url"
	end 'answered'
end 'outcomeOf'

// fetchThrough prints what comes of a redirect whose `Location` lines are `locations`, and the requests that were made.
function fetchThrough(mutates listener TcpListener, label String, locations String)
	let port = listener.port()
	let peer = async answer(listener, replies: ["HTTP/1.1 302 Found\r\n{locations}Content-Length: 0\r\n\r\n", "HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"])
	let outcome = outcomeOf("http://127.0.0.1:{port}/a#top")
	_ = try HttpClient.get("http://127.0.0.1:{port}/end") otherwise panic("the peer takes the last request")
	print("{label}:{await peer} {outcome.replace("127.0.0.1:{port}", with: "peer")}\n")
end 'fetchThrough'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	fetchThrough(listener, label: "space", locations: "Location: /b c\r\n")
	fetchThrough(listener, label: "not-ascii", locations: "Location: /\u00E9\r\n")
	fetchThrough(listener, label: "own-fragment", locations: "Location: /b#own\r\n")
	fetchThrough(listener, label: "two-lines", locations: "Location: /b\r\nLocation: /c\r\n")
	fetchThrough(listener, label: "bad-escape", locations: "Location: /%zz\r\n")
	fetchThrough(listener, label: "ftp", locations: "Location: ftp://127.0.0.1/b\r\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
space: <GET /a HTTP/1.1> <GET /b%20c HTTP/1.1> 200 http://peer/b%20c#top
not-ascii: <GET /a HTTP/1.1> <GET /%C3%A9 HTTP/1.1> 200 http://peer/%C3%A9#top
own-fragment: <GET /a HTTP/1.1> <GET /b HTTP/1.1> 200 http://peer/b#own
two-lines: <GET /a HTTP/1.1> invalidLocation [/b, /c]
bad-escape: <GET /a HTTP/1.1> invalidLocation [/%zz]
ftp: <GET /a HTTP/1.1> unsupportedScheme [ftp://127.0.0.1/b]
```
```exitcode
0
```

<!-- test: http-client.the-deadline-covers-every-request-of-a-chain -->
<!-- procs: 1 -->
**`timeoutMs` IS ONE DEADLINE FOR THE WHOLE CHAIN, NOT ONE FOR EACH REQUEST.** The peer holds every request for less
than the deadline, two of them for more, and only ever answers with another redirect, so `send` ends in `timedOut`
however slow the machine is. A deadline for each request would let the chain run on to its limit of 2, and
end in `redirectRefused(tooMany)`.
```maxon
let RequestBytes = 4096

let HeldMs = 700

let ClientLimitMs = 1200

function holdEveryRequest(mutates listener TcpListener)
	while true 'eachRequest'
		var conn = try listener.accept() otherwise break 'eachRequest'
		let bytes = try conn.readSome(RequestBytes) otherwise 'connEnded'
			try conn.close() otherwise ignore
			break 'eachRequest'
		end 'connEnded'
		if String.from(bytes).startsWith("GET /end ") 'last'
			_ = try conn.send("HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n") otherwise 'unsent'
				try conn.close() otherwise ignore
				break 'eachRequest'
			end 'unsent'
			try conn.close() otherwise ignore
			break 'eachRequest'
		end 'last'
		sleep(HeldMs)
		// The client may have left by now, which is what the case is about.
		_ = try conn.send("HTTP/1.1 302 Found\r\nLocation: /again\r\nContent-Length: 0\r\n\r\n") otherwise 'left'
			try conn.close() otherwise ignore
			continue 'eachRequest'
		end 'left'
		try conn.close() otherwise ignore
	end 'eachRequest'
end 'holdEveryRequest'

function outcomeOf(request HttpRequest) returns String
	var limits = HttpClientLimits.create()
	limits.timeoutMs = ClientLimitMs
	let response = try HttpClient.send(request, limits: limits, redirects: HttpRedirects.followed(2)) otherwise (e) 'failed'
		return e.name
	end 'failed'
	return "answered {response.statusCode().number()}"
end 'outcomeOf'

function exchange(mutates listener TcpListener)
	let port = listener.port()
	let request = try HttpRequest.create(HttpMethod.get, url: "http://127.0.0.1:{port}/") otherwise panic("a request")
	let peer = async holdEveryRequest(listener)
	let outcome = outcomeOf(request)
	_ = try HttpClient.get("http://127.0.0.1:{port}/end") otherwise panic("the peer takes the last request")
	await peer
	print("{outcome}\n")
end 'exchange'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	exchange(listener)
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
timedOut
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
are read and discarded. A `Content-Length` sent beside it gives the body two ends, and is an invalid response (RFC 9112
section 6.3). The peer holds the connection open after a kept-alive answer until the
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
	try request.setHeader("Connection", value: "keep-alive") otherwise panic("the choice is a field a head may carry")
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
chunked-with-length=invalidResponse peer=closed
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
	try request.setHeader("Connection", value: "Upgrade") otherwise panic("the choice is a field a head may carry")
	try request.setHeader("Upgrade", value: "websocket") otherwise panic("the protocol is a field a head may carry")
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
		final(response, _) then return response.clone()
		interim then throw HttpError.invalidResponse
	end 'status'
end 'finalResponseOf'

function main() returns ExitCode
	let response = try finalResponseOf("HTTP/1.1 200 OK\r\nVary: Accept\r\nContent-Length: 2\r\nSet-Cookie: a=1; Expires=Wed, 21 Oct 2026 07:28:00 GMT\r\nVARY: Origin\r\nSet-Cookie: b=2") otherwise return 1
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

<!-- test: http-client.a-head-of-the-same-fields-is-the-same-bytes -->
<!-- tier: stdlib/net/http -->
A head's fields are written in name order, whatever order they were set in: a request's after `Host`, which leads them,
and the fields the client states itself, and a response's after those its head states. Names are ordered without regard
to case. The program builds a request and a response with their fields set in one order and in the reverse, and prints
one of each with each CRLF written out.
```maxon
typealias Names = Array with String

function requestHead(names Names) returns String
	var request = try HttpRequest.create(HttpMethod.get, url: "http://example.com/") otherwise panic("the URL is one")
	request.setBody("hi")
	for name in names 'eachName'
		var lowered = name.clone()
		lowered = lowered.toLower()
		try request.setHeader(name, value: "of-{lowered}") otherwise panic("the name is a field a head may carry")
	end 'eachName'
	let target = try httpConnectTargetOf(request.url()) otherwise panic("the target is one")
	return httpBuildRequest(request, target: target)
end 'requestHead'

function responseHead(names Names) returns String
	var headers = HttpHeaders.create()
	for name in names 'eachName'
		var lowered = name.clone()
		lowered = lowered.toLower()
		try headers.set(name, value: "of-{lowered}") otherwise panic("the name is a field a head may carry")
	end 'eachName'
	let response = HttpResponse.create(StatusCode.ok, reasonPhrase: "OK", responseHeaders: headers, responseBody: "hi")
	return try httpBuildResponseHead(response) otherwise panic("the response is sendable")
end 'responseHead'

function reversed(names Names) returns Names
	var back = Names.create(0)
	for name in names 'eachName'
		back.insert(0, value: name.clone())
	end 'eachName'
	return back
end 'reversed'

function shown(head String) returns String
	return head.replace("\r\n", with: "\\r\\n\n")
end 'shown'

function main() returns ExitCode
	let requestNames = Names from ["X-Beta", "Accept", "x-alpha", "User-Agent", "Host", "X-Alpha-2"]
	let request = requestHead(requestNames)
	print("request heads are the same bytes: {request == requestHead(reversed(requestNames))}\n")
	print(shown(request))
	print("\n")
	let responseNames = Names from ["Vary", "x-kind", "Content-Type", "Set-Cookie", "ETag", "X-Kin"]
	let response = responseHead(responseNames)
	print("response heads are the same bytes: {response == responseHead(reversed(responseNames))}\n")
	print(shown(response))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
request heads are the same bytes: true
GET / HTTP/1.1\r\n
Host: of-host\r\n
Connection: close\r\n
Content-Length: 2\r\n
Accept: of-accept\r\n
User-Agent: of-user-agent\r\n
x-alpha: of-x-alpha\r\n
X-Alpha-2: of-x-alpha-2\r\n
X-Beta: of-x-beta\r\n
\r\n
hi
response heads are the same bytes: true
HTTP/1.1 200 OK\r\n
Content-Length: 2\r\n
Connection: close\r\n
Content-Type: of-content-type\r\n
ETag: of-etag\r\n
Set-Cookie: of-set-cookie\r\n
Vary: of-vary\r\n
X-Kin: of-x-kin\r\n
x-kind: of-x-kind\r\n
\r\n
```

<!-- test: http-client.a-field-or-a-url-that-would-end-its-line-is-refused -->
`HttpHeaders.set` and `HttpRequest.setHeader` refuse a name that is no token and a value that holds a control byte but a
tab, and `HttpRequest.create` refuses a URL whose path or query holds a byte a request's target cannot: a space, a control
byte or one that is not ASCII. So nothing a program gives ends a line of a head early. A colon or a tab in a value is the
value's own. A `Host` is a host and an optional port alone, by the rule `HttpServer` reads one by.
```maxon
function refusalOfSet(name String, value String) returns String
	var headers = HttpHeaders.create()
	try headers.set(name, value: value) otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "set"
end 'refusalOfSet'

function refusalOfSetHeader(name String, value String) returns String
	var request = try HttpRequest.create(HttpMethod.get, url: "http://example.com/") otherwise panic("the URL is one")
	try request.setHeader(name, value: value) otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "set"
end 'refusalOfSetHeader'

function refusalOfUrl(url String) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "made, path {request.url().path}"
end 'refusalOfUrl'

function shown(text String) returns String
	return text.replace("\r", with: "\\r").replace("\n", with: "\\n").replace("\t", with: "\\t").replace("\x00", with: "\\0").replace("\x7f", with: "\\x7f")
end 'shown'

typealias Field = (String, String)

typealias Fields = Array with Field

function main() returns ExitCode
	let fields = Fields from [("X-A", "1\r\nb"), ("X-A", "1\nb"), ("X-A", "1\rb"), ("X-A", "a\x00b"), ("X-A\r\nX-B", "1"), ("Content-Length: 0", "1"), ("X A", "1"), ("", "1"), ("X-A", "a: b\tc"), ("Host", "h:81"), ("host", "h, i"), ("Host", "u@h"), ("Host", "h/p"), ("Host", "")]
	for (name, value) in fields 'eachField'
		print("[{shown(name)}] [{shown(value)}] {refusalOfSet(name, value: value)} {refusalOfSetHeader(name, value: value)}\n")
	end 'eachField'
	for url in ["http://h/a\r\nb", "http://h/a b", "http://h/?q=1\nx", "http://h/a?q=\x7f", "http://h/\u00e9", "http://h/%0d%0a?q=%20"] 'eachUrl'
		print("[{shown(url)}] {refusalOfUrl(url)}\n")
	end 'eachUrl'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[X-A] [1\r\nb] invalidValue invalidValue
[X-A] [1\nb] invalidValue invalidValue
[X-A] [1\rb] invalidValue invalidValue
[X-A] [a\0b] invalidValue invalidValue
[X-A\r\nX-B] [1] invalidName invalidName
[Content-Length: 0] [1] invalidName invalidName
[X A] [1] invalidName invalidName
[] [1] invalidName invalidName
[X-A] [a: b\tc] set set
[Host] [h:81] set set
[host] [h, i] invalidValue invalidValue
[Host] [u@h] invalidValue invalidValue
[Host] [h/p] invalidValue invalidValue
[Host] [] invalidValue invalidValue
[http://h/a\r\nb] invalidUrl
[http://h/a b] invalidUrl
[http://h/?q=1\nx] invalidUrl
[http://h/a?q=\x7f] invalidUrl
[http://h/é] invalidUrl
[http://h/%0d%0a?q=%20] made, path /%0d%0a
```

<!-- test: http-client.a-head-states-its-length-once -->
<!-- tier: stdlib/net/http -->
A field is one by its name in any case, so a caller's `Content-Length`, `Connection` or `Transfer-Encoding` never stands
beside the head's own statement: a length or a coding the caller gives is left out, a request's `Connection` takes the
place of the client's, and a response states its own. `names` lists what is held, and `remove` takes a field by any
spelling. A response read with two `Set-Cookie` lines gives them joined by a line feed, which `set` refuses, and sends
each on a line of its own.
```maxon
typealias Field = (String, String)

typealias Fields = Array with Field

function responseOf(head String) returns HttpResponse throws HttpError
	match try httpResponseStatusOf(head) 'status'
		final(response, _) then return response.clone()
		interim then throw HttpError.invalidResponse
	end 'status'
end 'responseOf'

function shown(head String) returns String
	return head.replace("\r\n", with: "\\r\\n\n")
end 'shown'

function main() returns ExitCode
	let fields = Fields from [("content-length", "0"), ("Content-Length", "7"), ("CONNECTION", "keep-alive"), ("Transfer-Encoding", "chunked"), ("X-Kept", "1"), ("x-gone", "2")]
	var headers = HttpHeaders.create()
	var request = try HttpRequest.create(HttpMethod.post, url: "http://example.com/") otherwise panic("the URL is one")
	request.setBody("hi")
	for (name, value) in fields 'eachField'
		try headers.set(name, value: value) otherwise panic("a field a head may carry")
		try request.setHeader(name, value: value) otherwise panic("a field a head may carry")
	end 'eachField'
	print("names: {headers.names().joined(separator: ", ")}\n")
	print("has Content-LENGTH: {headers.has("Content-LENGTH")}, removed X-Gone: {headers.remove("X-Gone")}, again: {headers.remove("x-gone")}\n")
	let response = HttpResponse.create(StatusCode.ok, reasonPhrase: "OK", responseHeaders: headers, responseBody: "hello")
	print(shown(try httpBuildResponseHead(response) otherwise panic("the response is sendable")))
	let target = try httpConnectTargetOf(request.url()) otherwise panic("the target is one")
	print(shown(httpBuildRequest(request, target: target)))
	print("\n")
	let read = try responseOf("HTTP/1.1 200 OK\r\nSet-Cookie: a=1\r\nSet-Cookie: b=2\r\n\r\n") otherwise panic("a response")
	let cookies = try read.header("set-cookie") otherwise panic("it has cookies")
	var again = HttpHeaders.create()
	try again.set("set-cookie", value: cookies) otherwise (e) 'refused'
		print("set of the joined cookies: {e.name}\n")
	end 'refused'
	print(shown(try httpBuildResponseHead(read) otherwise panic("the response read is sendable")))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
names: connection, content-length, transfer-encoding, x-gone, x-kept
has Content-LENGTH: true, removed X-Gone: true, again: false
HTTP/1.1 200 OK\r\n
Content-Length: 5\r\n
Connection: close\r\n
X-Kept: 1\r\n
\r\n
POST / HTTP/1.1\r\n
Host: example.com\r\n
Content-Length: 2\r\n
Connection: keep-alive\r\n
x-gone: 2\r\n
X-Kept: 1\r\n
\r\n
hi
set of the joined cookies: invalidValue
HTTP/1.1 200 OK\r\n
Content-Length: 0\r\n
Connection: close\r\n
Set-Cookie: a=1\r\n
Set-Cookie: b=2\r\n
\r\n
```

<!-- test: http-client.a-response-with-two-readings-is-refused -->
<!-- procs: 1 -->
A response is read by the rules the server reads a request by, so no two readers take its fields or its end two ways: a
status line that is not HTTP/1.x's or whose reason holds a control byte, a `Content-Length` beside a `Transfer-Encoding`,
two lengths or a list of them, equal or not, a coding other than one `chunked`, `chunked` in HTTP/1.0, a line that ends in a
bare CR or LF, and a chunk's extension or a trailer outside its grammar are each `invalidResponse` (RFC 9112 §2.2, §4, §6.1,
§6.3, §7.1). A missing reason has one reading, and is read. A field line folded over several is joined with a space before its
value is read (§5.2), in the head and in the trailer section, and the value is then judged as any other: a length folded
onto a second line that adds nothing to it is a length, and one that holds two numbers is none.
```maxon
let RequestBytes = 4096

let Ok = "HTTP/1.1 200 OK\r\n"

let Chunked = "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n"

function answer(mutates listener TcpListener, reply String)
	var conn = try listener.accept() otherwise panic("the client connects")
	_ = try conn.readSome(RequestBytes) otherwise panic("the client sends its request")
	_ = try conn.send(reply) otherwise 0
	try conn.close() otherwise ignore
end 'answer'

function reading(mutates listener TcpListener, reply String) returns String
	let port = listener.port()
	let peer = async answer(listener, reply: reply)
	let response = try HttpClient.get("http://127.0.0.1:{port}/") otherwise (e) 'refused'
		await peer
		return e.name
	end 'refused'
	await peer
	return "{response.statusCode().number()} [{response.reason()}] [{response.body()}]"
end 'reading'

typealias Reply = (String, String)

typealias Replies = Array with Reply

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let replies = Replies from [
		("another protocol", "ICY 200 OK\r\nContent-Length: 2\r\n\r\nhi"),
		("another major version", "HTTP/2.0 200 OK\r\nContent-Length: 2\r\n\r\nhi"),
		("no reason", "HTTP/1.1 200\r\nContent-Length: 2\r\n\r\nhi"),
		("a bare LF in the reason", "HTTP/1.1 200 a\nb\r\nContent-Length: 2\r\n\r\nhi"),
		("one length twice", "{Ok}Content-Length: 2\r\nContent-Length: 2\r\n\r\nhi"),
		("two lengths", "{Ok}Content-Length: 2\r\nContent-Length: 1\r\n\r\nhi"),
		("a list of lengths", "{Ok}Content-Length: 2, 2\r\n\r\nhi"),
		("a length and a coding", "{Ok}Content-Length: 1\r\nTransfer-Encoding: chunked\r\n\r\n2\r\nhi\r\n0\r\n\r\n"),
		("an unknown coding", "{Ok}Transfer-Encoding: gzip\r\n\r\nhi"),
		("an unknown coding, then chunked", "{Ok}Transfer-Encoding: gzip, chunked\r\n\r\n2\r\nhi\r\n0\r\n\r\n"),
		("chunked, then an unknown coding", "{Ok}Transfer-Encoding: chunked, gzip\r\n\r\n2\r\nhi\r\n0\r\n\r\n"),
		("chunked twice", "{Ok}Transfer-Encoding: chunked\r\nTransfer-Encoding: chunked\r\n\r\n2\r\nhi\r\n0\r\n\r\n"),
		("chunked in HTTP/1.0", "HTTP/1.0 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n2\r\nhi\r\n0\r\n\r\n"),
		("a bare LF in a field", "{Ok}X-A: 1\nX-B: 2\r\nContent-Length: 2\r\n\r\nhi"),
		("a fold", "{Ok}X-A: 1\r\n 2\r\nContent-Length: 2\r\n\r\nhi"),
		("a fold in a length", "{Ok}Content-Length: 2\r\n 2\r\n\r\nhi"),
		("a fold before a length", "{Ok}Content-Length:\r\n\t2\r\n\r\nhi"),
		("a fold before the first field", "{Ok} X-A: 1\r\nContent-Length: 2\r\n\r\nhi"),
		("a fold in a coding", "{Ok}Transfer-Encoding: chunked\r\n , gzip\r\n\r\n2\r\nhi\r\n0\r\n\r\n"),
		("a bare LF in an extension", "{Chunked}2;a\nb\r\nhi\r\n0\r\n\r\n"),
		("an extension with no name", "{Chunked}2;=b\r\nhi\r\n0\r\n\r\n"),
		("a trailer", "{Chunked}2\r\nhi\r\n0\r\nX-T: 1\r\n\r\n"),
		("a trailer with no colon", "{Chunked}2\r\nhi\r\n0\r\nX-T\r\n\r\n"),
		("a bare LF in a trailer", "{Chunked}2\r\nhi\r\n0\r\nX-T: 1\n\r\n\r\n"),
		("a fold in a trailer", "{Chunked}2\r\nhi\r\n0\r\nX-T: 1\r\n 2\r\n\r\n"),
		("a fold before the first trailer", "{Chunked}2\r\nhi\r\n0\r\n X-T: 1\r\n\r\n")
	]
	for (name, reply) in replies 'eachReply'
		print("{name}: {reading(listener, reply: reply)}\n")
	end 'eachReply'
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```
```stdout
another protocol: invalidResponse
another major version: invalidResponse
no reason: 200 [] [hi]
a bare LF in the reason: invalidResponse
one length twice: invalidResponse
two lengths: invalidResponse
a list of lengths: invalidResponse
a length and a coding: invalidResponse
an unknown coding: invalidResponse
an unknown coding, then chunked: invalidResponse
chunked, then an unknown coding: invalidResponse
chunked twice: invalidResponse
chunked in HTTP/1.0: invalidResponse
a bare LF in a field: invalidResponse
a fold: 200 [OK] [hi]
a fold in a length: invalidResponse
a fold before a length: 200 [OK] [hi]
a fold before the first field: invalidResponse
a fold in a coding: invalidResponse
a bare LF in an extension: invalidResponse
an extension with no name: invalidResponse
a trailer: 200 [OK] [hi]
a trailer with no colon: invalidResponse
a bare LF in a trailer: invalidResponse
a fold in a trailer: 200 [OK] [hi]
a fold before the first trailer: invalidResponse
```

<!-- test: http-client.a-response-with-no-body-is-not-refused-for-its-framing -->
<!-- tier: stdlib/net/http -->
The answer to a HEAD, a 204 and a 304 end with their heads whatever their fields say of a body, and so does an interim
response (RFC 9112 §6.3), so two framings in one are no reason to refuse it. The same fields are refused where there is a body.
```maxon
function reading(head String, method HttpMethod) returns String
	let status = try httpResponseStatusOf(head) otherwise (e) 'refused'
		return e.name
	end 'refused'
	match status 'status'
		interim then return "interim"
		final(response, facts) then return bodyOf(response, facts: facts, method: method)
	end 'status'
end 'reading'

function bodyOf(response HttpResponse, facts FieldFacts, method HttpMethod) returns String
	let framing = try httpResponseFramingOf(response, facts: facts, method: method) otherwise (e) 'refused'
		return e.name
	end 'refused'
	return framing.name
end 'bodyOf'

function main() returns ExitCode
	for fields in ["Content-Length: 1\r\nTransfer-Encoding: chunked", "Content-Length: 1\r\nContent-Length: 2", "Content-Length: none", "Transfer-Encoding: gzip"] 'eachFields'
		let ok = "HTTP/1.1 200 OK\r\n{fields}"
		print("[{fields.replace("\r\n", with: ", ")}]\n")
		print("200: {reading(ok, method: HttpMethod.get)}, to a HEAD: {reading(ok, method: HttpMethod.head)}")
		for code in ["204", "304", "103"] 'eachCode'
			print(", {code}: {reading("HTTP/1.1 {code} X\r\n{fields}", method: HttpMethod.get)}")
		end 'eachCode'
		print("\n")
	end 'eachFields'
	let old = "HTTP/1.0 200 OK\r\nTransfer-Encoding: chunked"
	print("chunked in HTTP/1.0: {reading(old, method: HttpMethod.get)}, to a HEAD: {reading(old, method: HttpMethod.head)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[Content-Length: 1, Transfer-Encoding: chunked]
200: invalidResponse, to a HEAD: bodiless, 204: bodiless, 304: bodiless, 103: interim
[Content-Length: 1, Content-Length: 2]
200: invalidResponse, to a HEAD: bodiless, 204: bodiless, 304: bodiless, 103: interim
[Content-Length: none]
200: invalidResponse, to a HEAD: bodiless, 204: bodiless, 304: bodiless, 103: interim
[Transfer-Encoding: gzip]
200: invalidResponse, to a HEAD: bodiless, 204: bodiless, 304: bodiless, 103: interim
chunked in HTTP/1.0: invalidResponse, to a HEAD: bodiless
```

<!-- test: http-client.a-head-is-read-within-its-bounds -->
<!-- procs: 1 -->
A response's head has at most the 100 field lines that `HttpServer` takes of a request, and so has its trailer section, and
the interim heads before it share its 64 KiB: a response past one of these is `invalidResponse`. The fields that came under
one name keep the order they came in. A line folded onto another counts against the bytes of the head, and as no line of its
own.
```maxon
let RequestBytes = 4096

let Ok = "HTTP/1.1 200 OK\r\nContent-Length: 2\r\n"

function answer(mutates listener TcpListener, reply String)
	var conn = try listener.accept() otherwise panic("the client connects")
	_ = try conn.readSome(RequestBytes) otherwise panic("the client sends its request")
	_ = try conn.send(reply) otherwise 0
	try conn.close() otherwise ignore
end 'answer'

function reading(mutates listener TcpListener, reply String) returns String
	let port = listener.port()
	let peer = async answer(listener, reply: reply)
	let response = try HttpClient.get("http://127.0.0.1:{port}/") otherwise (e) 'refused'
		await peer
		return e.name
	end 'refused'
	await peer
	let one = try response.header("x-1") otherwise "none"
	return "{response.statusCode().number()} [{response.body()}] names: {response.headers().names().count()}, x-1: {one}"
end 'reading'

// lines is `count` field lines under seven names in turn, each with its number for its value.
function lines(count Count) returns String
	var text = ""
	for i in 0 upto count 'eachLine'
		text = "{text}X-{i mod 7}: {i}\r\n"
	end 'eachLine'
	return text
end 'lines'

function folds(count Count) returns String
	var text = ""
	for _ in 0 upto count 'eachFold'
		text = "{text} 1\r\n"
	end 'eachFold'
	return text
end 'folds'

function interim(bytes Count) returns String
	var pad = "x"
	while pad.byteLength() < bytes 'pad'
		pad = "{pad}{pad}"
	end 'pad'
	return "HTTP/1.1 103 Early Hints\r\nX-Pad: {pad}\r\n\r\n"
end 'interim'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let chunks = "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n2\r\nhi\r\n0\r\n"
	print("100 lines: {reading(listener, reply: "{Ok}{lines(99)}\r\nhi")}\n")
	print("101 lines: {reading(listener, reply: "{Ok}{lines(100)}\r\nhi")}\n")
	print("100 lines, one of them folded over 200: {reading(listener, reply: "{Ok}{lines(98)}X-F: 1\r\n{folds(199)}\r\nhi")}\n")
	print("64 KiB of folds: {reading(listener, reply: "{Ok}X-F: 1\r\n{folds(16384)}\r\nhi")}\n")
	print("100 trailer lines: {reading(listener, reply: "{chunks}{lines(100)}\r\n")}\n")
	print("101 trailer lines: {reading(listener, reply: "{chunks}{lines(101)}\r\n")}\n")
	print("an interim head of 32 KiB: {reading(listener, reply: "{interim(32768)}{Ok}\r\nhi")}\n")
	print("two of them: {reading(listener, reply: "{interim(32768)}{interim(32768)}{Ok}\r\nhi")}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```exitcode
0
```
```stdout
100 lines: 200 [hi] names: 8, x-1: 1, 8, 15, 22, 29, 36, 43, 50, 57, 64, 71, 78, 85, 92
101 lines: invalidResponse
100 lines, one of them folded over 200: 200 [hi] names: 9, x-1: 1, 8, 15, 22, 29, 36, 43, 50, 57, 64, 71, 78, 85, 92
64 KiB of folds: invalidResponse
100 trailer lines: 200 [hi] names: 1, x-1: none
101 trailer lines: invalidResponse
an interim head of 32 KiB: 200 [hi] names: 1, x-1: none
two of them: invalidResponse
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
		final(response, _) then return response.clone()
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
	print("keeps-a-no-break-space={unfolded("HTTP/1.1 200 OK\r\nX-Folded: a  b \r\n\r\n")}\n")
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
keeps-a-no-break-space=accepted x-folded=[a <nbsp>b<nbsp>]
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

### A request goes by a proxy

<!-- test: http-client.a-request-goes-by-the-proxy-it-names -->
A proxy that the program names is asked for the whole URL, without the URL's own user name and password, and is the
one that reads the `Proxy-Authorization`: its own credentials, in place of the caller's.
```maxon
let RequestBytes = 4096

// The peer is the proxy: it answers the one head it reads, and gives that head back with a bar for each line's end.
function proxyPeer(mutates listener TcpListener, answer String) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	var head = ""
	while not head.endsWith("\r\n\r\n") 'head'
		let part = try conn.readSome(RequestBytes) otherwise ByteArray.create(0)
		if part.isEmpty() then break 'head'
		head = "{head}{String.from(part)}"
	end 'head'
	_ = try conn.send(answer) otherwise 0
	try conn.close() otherwise ignore
	let lines = head.split("\r\n")
	return lines.joined("|")
end 'proxyPeer'

// A client that never dialled would leave the peer waiting to accept.
function knock(port NetworkPort)
	var conn = try TcpClient.connect("127.0.0.1", port: port) otherwise return
	try conn.close() otherwise ignore
end 'knock'

function fetchThrough(port NetworkPort) returns String
	var request = try HttpRequest.create(HttpMethod.get, url: "http://user:pw@127.0.0.1:1/a?q=1#part") otherwise return "bad-url"
	try request.setHeader("X-Demo", value: "here") otherwise return "bad-field"
	try request.setHeader("Proxy-Authorization", value: "Basic Y2FsbGVyOg==") otherwise return "bad-field"
	let server = try HttpProxyServer.at("http://ann:p%40ss@127.0.0.1:{port}") otherwise return "bad-proxy"
	let response = try HttpClient.send(request, proxy: HttpProxy.through(server)) otherwise (error) 'failed'
		return "error {error.name}"
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}]"
end 'fetchThrough'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let port = listener.port()
	let peer = async proxyPeer(listener, answer: "HTTP/1.1 200 OK\r\nContent-Length: 7\r\n\r\nby-way!")
	print("{fetchThrough(port)}\n")
	knock(port)
	print("{await peer}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
200 [by-way!]
GET http://127.0.0.1:1/a?q=1 HTTP/1.1|Host: 127.0.0.1:1|Connection: close|Proxy-Authorization: Basic YW5uOnBAc3M=|X-Demo: here||
```
```exitcode
0
```

<!-- test: http-client.a-proxy-of-the-environment-that-asks-for-credentials-refuses -->
`HTTP_PROXY` names the proxy of an http URL, and a 407 to the request is the proxy's refusal, `proxyFailed`, and no
response of the server's.
```maxon
let RequestBytes = 4096

function proxyPeer(mutates listener TcpListener, answer String) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	var head = ""
	while not head.endsWith("\r\n\r\n") 'head'
		let part = try conn.readSome(RequestBytes) otherwise ByteArray.create(0)
		if part.isEmpty() then break 'head'
		head = "{head}{String.from(part)}"
	end 'head'
	_ = try conn.send(answer) otherwise 0
	try conn.close() otherwise ignore
	let lines = head.split("\r\n")
	let line = try lines.get(0) otherwise "no line"
	return line.clone()
end 'proxyPeer'

function knock(port NetworkPort)
	var conn = try TcpClient.connect("127.0.0.1", port: port) otherwise return
	try conn.close() otherwise ignore
end 'knock'

function describeProxy(cause HttpProxyError) returns String
	return match cause 'cause'
		refused(status) gives "refused({status.number()})"
		invalidAddress or
		unsupportedScheme or
		invalidCredentials or
		untrustedInCgi or
		connectFailed gives cause.name
	end 'cause'
end 'describeProxy'

function describeHttp(error HttpError) returns String
	match error 'error'
		proxyFailed(cause) then return "proxyFailed({describeProxy(cause)})"
		invalidUrl or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge or
		tlsFailed or
		redirectRefused then return error.name
	end 'error'
end 'describeHttp'

// 0.0.0.0 is no loopback address by the rule, so the environment's proxy is asked for it, and it names this machine.
function fetch() returns String
	let response = try HttpClient.get("http://0.0.0.0:1/private") otherwise (error) 'failed'
		return describeHttp(error)
	end 'failed'
	return "answered {response.statusCode().number()}"
end 'fetch'

function main() returns ExitCode
	for name in ["HTTP_PROXY", "http_proxy", "HTTPS_PROXY", "https_proxy", "NO_PROXY", "no_proxy", "REQUEST_METHOD"] 'proxyVariables'
		try Process.removeEnvironmentVariable(name) otherwise return 1
	end 'proxyVariables'
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 2
	let port = listener.port()
	try Process.setEnvironmentVariable("HTTP_PROXY", value: "127.0.0.1:{port}") otherwise panic("the variable is set")
	let peer = async proxyPeer(listener, answer: "HTTP/1.1 407 Proxy Authentication Required\r\nProxy-Authenticate: Basic\r\nContent-Length: 4\r\n\r\nwho?")
	print("{fetch()}\n")
	knock(port)
	print("{await peer}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
proxyFailed(refused(407))
GET http://0.0.0.0:1/private HTTP/1.1
```
```exitcode
0
```

<!-- test: http-client.the-environment-names-the-proxy -->
`HTTP_PROXY` names the proxy of an http URL and `HTTPS_PROXY` that of an https one, in upper case or lower, and each
`send` reads them anew. An empty variable is unset, a value that is no proxy's address refuses the request that would
take it, and `REQUEST_METHOD` refuses the `HTTP_PROXY` of a CGI program. A named proxy and `HttpProxy.direct` take none
of it.
```maxon
let RequestBytes = 4096

let SecondProxy = "B"

// A proxy that answers each request with its own name, and a CONNECT with a refusal of its own, until one asks for /end.
function proxyPeer(mutates listener TcpListener, name String, connectStatus String)
	while true 'eachRequest'
		var conn = try listener.accept() otherwise return
		var head = ""
		while not head.endsWith("\r\n\r\n") 'head'
			let part = try conn.readSome(RequestBytes) otherwise ByteArray.create(0)
			if part.isEmpty() then break 'head'
			head = "{head}{String.from(part)}"
		end 'head'
		if head.startsWith("GET /end ") 'over'
			try conn.close() otherwise ignore
			break 'eachRequest'
		end 'over'
		let status = connectStatus.clone() if head.startsWith("CONNECT ") else "200 OK"
		_ = try conn.send("HTTP/1.1 {status}\r\nContent-Length: {name.byteLength()}\r\n\r\n{name}") otherwise 0
		try conn.close() otherwise ignore
	end 'eachRequest'
end 'proxyPeer'

function stopPeer(port NetworkPort)
	var conn = try TcpClient.connect("127.0.0.1", port: port) otherwise return
	_ = try conn.send("GET /end HTTP/1.1\r\n\r\n") otherwise 'unsent'
		try conn.close() otherwise ignore
		return
	end 'unsent'
	try conn.close() otherwise ignore
end 'stopPeer'

function describeProxy(cause HttpProxyError) returns String
	return match cause 'cause'
		refused(status) gives "refused({status.number()})"
		invalidAddress or
		unsupportedScheme or
		invalidCredentials or
		untrustedInCgi or
		connectFailed gives cause.name
	end 'cause'
end 'describeProxy'

function describeHttp(error HttpError) returns String
	match error 'error'
		proxyFailed(cause) then return "proxyFailed({describeProxy(cause)})"
		invalidUrl or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge or
		tlsFailed or
		redirectRefused then return error.name
	end 'error'
end 'describeHttp'

function outcomeOf(url String, proxy HttpProxy) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad-url"
	let response = try HttpClient.send(request, proxy: proxy) otherwise (error) 'failed'
		return describeHttp(error)
	end 'failed'
	return "{response.statusCode().number()} {response.body()}"
end 'outcomeOf'

function clearProxyVariables()
	for name in ["HTTP_PROXY", "http_proxy", "HTTPS_PROXY", "https_proxy", "NO_PROXY", "no_proxy", "REQUEST_METHOD"] 'proxyVariables'
		try Process.removeEnvironmentVariable(name) otherwise panic("a variable is removed")
	end 'proxyVariables'
end 'clearProxyVariables'

// Each setting is `NAME=value`, in the order it is set; the values `A` and `B` stand for the two proxies' addresses.
function setVariables(settings String, a String, b String)
	clearProxyVariables()
	for setting in settings.split(" ") 'eachSetting'
		if setting.isEmpty() then continue 'eachSetting'
		let parts = setting.split("=")
		let name = try parts.get(0) otherwise panic("a setting has a name")
		let spelled = try parts.get(1) otherwise panic("a setting has a value")
		var value = spelled.clone()
		if spelled == "A" then value = a.clone()
		if spelled == SecondProxy then value = b.clone()
		try Process.setEnvironmentVariable(name, value: value) otherwise panic("a variable is set")
	end 'eachSetting'
end 'setVariables'

function main() returns ExitCode
	var first = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var second = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("a listener on the loopback")
	let firstPort = first.port()
	let secondPort = second.port()
	let peerA = async proxyPeer(first, name: "A", connectStatus: "403 Forbidden")
	let peerB = async proxyPeer(second, name: "B", connectStatus: "451 Unavailable")
	let a = "127.0.0.1:{firstPort}"
	let b = "127.0.0.1:{secondPort}"
	// A host that only a proxy can take, and an address that no connection reaches, which a request for it says by
	// connectFailed where it goes direct.
	let origin = "http://origin.test/"
	let unreached = "http://255.255.255.255:9/"
	let rows = [("", unreached.clone()), ("HTTP_PROXY=A", origin.clone()), ("http_proxy=B", origin.clone()), ("http_proxy=B HTTP_PROXY=A", origin.clone()), ("HTTP_PROXY= http_proxy=B", origin.clone()), ("HTTP_PROXY= http_proxy=", unreached.clone()), ("HTTP_PROXY=http://", origin.clone()), ("HTTP_PROXY=https://127.0.0.1:1", origin.clone()), ("HTTPS_PROXY=A", "https://origin.test/"), ("https_proxy=B", "https://origin.test/"), ("HTTP_PROXY=A NO_PROXY=255.255.255.255", unreached.clone()), ("HTTP_PROXY=A no_proxy=255.255.255.255", unreached.clone()), ("HTTP_PROXY=A REQUEST_METHOD=GET", origin.clone()), ("HTTP_PROXY=A REQUEST_METHOD=GET NO_PROXY=255.255.255.255", unreached.clone())]
	for (settings, url) in rows 'rows'
		setVariables(settings, a: a, b: b)
		print("[{settings}] {url}: {outcomeOf(url, proxy: HttpProxy.fromEnvironment)}\n")
	end 'rows'
	let named = try HttpProxyServer.at(b) otherwise panic("a proxy's address")
	setVariables("HTTP_PROXY=A REQUEST_METHOD=GET NO_PROXY=*", a: a, b: b)
	print("named: {outcomeOf(origin, proxy: HttpProxy.through(named))}\n")
	setVariables("HTTP_PROXY=A", a: a, b: b)
	print("direct: {outcomeOf(unreached, proxy: HttpProxy.direct)}\n")
	clearProxyVariables()
	stopPeer(firstPort)
	stopPeer(secondPort)
	await peerA
	await peerB
	try first.close() otherwise ignore
	try second.close() otherwise ignore
	return 0
end 'main'
```
```stdout
[] http://255.255.255.255:9/: connectFailed
[HTTP_PROXY=A] http://origin.test/: 200 A
[http_proxy=B] http://origin.test/: 200 B
[http_proxy=B HTTP_PROXY=A] http://origin.test/: 200 A
[HTTP_PROXY= http_proxy=B] http://origin.test/: 200 B
[HTTP_PROXY= http_proxy=] http://255.255.255.255:9/: connectFailed
[HTTP_PROXY=http://] http://origin.test/: proxyFailed(invalidAddress)
[HTTP_PROXY=https://127.0.0.1:1] http://origin.test/: proxyFailed(unsupportedScheme)
[HTTPS_PROXY=A] https://origin.test/: proxyFailed(refused(403))
[https_proxy=B] https://origin.test/: proxyFailed(refused(451))
[HTTP_PROXY=A NO_PROXY=255.255.255.255] http://255.255.255.255:9/: connectFailed
[HTTP_PROXY=A no_proxy=255.255.255.255] http://255.255.255.255:9/: connectFailed
[HTTP_PROXY=A REQUEST_METHOD=GET] http://origin.test/: proxyFailed(untrustedInCgi)
[HTTP_PROXY=A REQUEST_METHOD=GET NO_PROXY=255.255.255.255] http://255.255.255.255:9/: connectFailed
named: 200 B
direct: connectFailed
```
```exitcode
0
```

<!-- test: http-client.a-chain-by-a-proxy -->
Each request of a chain of redirects is judged by its own URL: one that `NO_PROXY` covers goes direct where the one
before it went by the proxy. A second request that does go by the proxy has the proxy's credentials again, though it is
for another origin, and the caller's `Authorization` only the first has.
```maxon
let RequestBytes = 4096

// The proxy: it redirects the request for /narrowed to an address that no connection reaches and the one for /start to
// another host, and answers anything else, until one asks for /end. It gives the heads it read, each on a line.
function proxyPeer(mutates listener TcpListener) returns String
	var heads = ""
	while true 'eachRequest'
		var conn = try listener.accept() otherwise return heads
		var head = ""
		while not head.endsWith("\r\n\r\n") 'head'
			let part = try conn.readSome(RequestBytes) otherwise ByteArray.create(0)
			if part.isEmpty() then break 'head'
			head = "{head}{String.from(part)}"
		end 'head'
		if head.startsWith("GET /end ") 'over'
			try conn.close() otherwise ignore
			break 'eachRequest'
		end 'over'
		let lines = head.split("\r\n")
		heads = "{heads}{lines.joined("|")}\n"
		var answer = "HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\ndone"
		if head.contains("/narrowed ") then answer = "HTTP/1.1 302 Found\r\nLocation: http://255.255.255.255:9/next\r\nContent-Length: 0\r\n\r\n"
		if head.contains("/start ") then answer = "HTTP/1.1 302 Found\r\nLocation: http://two.test/next\r\nContent-Length: 0\r\n\r\n"
		_ = try conn.send(answer) otherwise 0
		try conn.close() otherwise ignore
	end 'eachRequest'
	return heads
end 'proxyPeer'

function stopPeer(port NetworkPort)
	var conn = try TcpClient.connect("127.0.0.1", port: port) otherwise return
	_ = try conn.send("GET /end HTTP/1.1\r\n\r\n") otherwise 'unsent'
		try conn.close() otherwise ignore
		return
	end 'unsent'
	try conn.close() otherwise ignore
end 'stopPeer'

function describeProxy(cause HttpProxyError) returns String
	return match cause 'cause'
		refused(status) gives "refused({status.number()})"
		invalidAddress or
		unsupportedScheme or
		invalidCredentials or
		untrustedInCgi or
		connectFailed gives cause.name
	end 'cause'
end 'describeProxy'

function describeHttp(error HttpError) returns String
	match error 'error'
		proxyFailed(cause) then return "proxyFailed({describeProxy(cause)})"
		invalidUrl or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge or
		tlsFailed or
		redirectRefused then return error.name
	end 'error'
end 'describeHttp'

function fetch(url String) returns String
	var request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad-url"
	try request.setHeader("Authorization", value: "Bearer mine") otherwise return "bad-field"
	let response = try HttpClient.send(request) otherwise (error) 'failed'
		return describeHttp(error)
	end 'failed'
	return "{response.statusCode().number()} {response.body()}"
end 'fetch'

function main() returns ExitCode
	for name in ["HTTP_PROXY", "http_proxy", "HTTPS_PROXY", "https_proxy", "NO_PROXY", "no_proxy", "REQUEST_METHOD"] 'proxyVariables'
		try Process.removeEnvironmentVariable(name) otherwise return 1
	end 'proxyVariables'
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 2
	let port = listener.port()
	let peer = async proxyPeer(listener)
	try Process.setEnvironmentVariable("HTTP_PROXY", value: "http://ann:secret@127.0.0.1:{port}") otherwise panic("the variable is set")
	try Process.setEnvironmentVariable("NO_PROXY", value: "255.255.255.255") otherwise panic("the variable is set")
	print("{fetch("http://one.test/narrowed")}\n")
	print("{fetch("http://one.test/start")}\n")
	stopPeer(port)
	print(await peer)
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
connectFailed
200 done
GET http://one.test/narrowed HTTP/1.1|Host: one.test|Connection: close|Authorization: Bearer mine|Proxy-Authorization: Basic YW5uOnNlY3JldA==||
GET http://one.test/start HTTP/1.1|Host: one.test|Connection: close|Authorization: Bearer mine|Proxy-Authorization: Basic YW5uOnNlY3JldA==||
GET http://two.test/next HTTP/1.1|Host: two.test|Connection: close|Proxy-Authorization: Basic YW5uOnNlY3JldA==||
```
```exitcode
0
```

<!-- test: http-client.what-a-proxy-does-not-let-through -->
A 502 to an http request is the response. A `CONNECT` answered with 407 is the proxy's refusal, `refused`; a proxy that
closes without an answer to it is `invalidResponse`, one that never answers is `timedOut` when the send's time is up,
and one that no connection reaches is `connectFailed`, both of them `proxyFailed`'s.
```maxon
let RequestBytes = 4096

// The proxy, which answers by the host it is asked for, until a request asks for /end.
function proxyPeer(mutates listener TcpListener)
	while true 'eachRequest'
		var conn = try listener.accept() otherwise return
		var head = ""
		while not head.endsWith("\r\n\r\n") 'head'
			let part = try conn.readSome(RequestBytes) otherwise ByteArray.create(0)
			if part.isEmpty() then break 'head'
			head = "{head}{String.from(part)}"
		end 'head'
		if head.startsWith("GET /end ") 'over'
			try conn.close() otherwise ignore
			break 'eachRequest'
		end 'over'
		if head.contains("bad-gateway.test") then _ = try conn.send("HTTP/1.1 502 Bad Gateway\r\nContent-Length: 4\r\n\r\ngone") otherwise 0
		if head.contains("unknown.test") then _ = try conn.send("HTTP/1.1 407 Proxy Authentication Required\r\n\r\n") otherwise 0
		// The client is left waiting until it gives up and closes.
		while head.contains("silent.test") 'silent'
			let part = try conn.readSome(RequestBytes) otherwise ByteArray.create(0)
			if part.isEmpty() then break 'silent'
		end 'silent'
		try conn.close() otherwise ignore
	end 'eachRequest'
end 'proxyPeer'

function stopPeer(port NetworkPort)
	var conn = try TcpClient.connect("127.0.0.1", port: port) otherwise return
	_ = try conn.send("GET /end HTTP/1.1\r\n\r\n") otherwise 'unsent'
		try conn.close() otherwise ignore
		return
	end 'unsent'
	try conn.close() otherwise ignore
end 'stopPeer'

function describeProxy(cause HttpProxyError) returns String
	return match cause 'cause'
		refused(status) gives "refused({status.number()})"
		invalidAddress or
		unsupportedScheme or
		invalidCredentials or
		untrustedInCgi or
		connectFailed gives cause.name
	end 'cause'
end 'describeProxy'

function describeHttp(error HttpError) returns String
	match error 'error'
		proxyFailed(cause) then return "proxyFailed({describeProxy(cause)})"
		invalidUrl or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge or
		tlsFailed or
		redirectRefused then return error.name
	end 'error'
end 'describeHttp'

function outcomeOf(url String, port NetworkPort, limits HttpClientLimits) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad-url"
	let server = try HttpProxyServer.at("127.0.0.1:{port}") otherwise return "bad-proxy"
	let response = try HttpClient.send(request, limits: limits, proxy: HttpProxy.through(server)) otherwise (error) 'failed'
		return describeHttp(error)
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}]"
end 'outcomeOf'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let port = listener.port()
	let peer = async proxyPeer(listener)
	var closing = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("a listener on the loopback")
	let closed = closing.port()
	try closing.close() otherwise ignore
	for url in ["http://bad-gateway.test/", "https://unknown.test/", "https://closes.test/"] 'answers'
		print("{url} {outcomeOf(url, port: port, limits: HttpClientLimits.create())}\n")
	end 'answers'
	var soon = HttpClientLimits.create()
	soon.timeoutMs = 300
	print("https://silent.test/ {outcomeOf("https://silent.test/", port: port, limits: soon)}\n")
	print("a closed port {outcomeOf("http://origin.test/", port: closed, limits: HttpClientLimits.create())}\n")
	stopPeer(port)
	await peer
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
http://bad-gateway.test/ 502 [gone]
https://unknown.test/ proxyFailed(refused(407))
https://closes.test/ invalidResponse
https://silent.test/ timedOut
a closed port proxyFailed(connectFailed)
```
```exitcode
0
```
