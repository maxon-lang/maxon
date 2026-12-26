---
feature: http-tls
status: experimental
keywords: [http, https, tls, HttpClient, HttpServer, HttpExchange, HttpConnectionSecurity, HttpError, mutual tls, alpn, network]
category: network
---

# HTTPS -- `HttpClient` and `HttpServer` over TLS

## Documentation

`HttpClient` speaks HTTPS to an `https` URL, and `HttpServer.bindTls(host, port:, options:)` serves it. Both run the
HTTP/1.1 code of `specs/http-client.md` and `specs/http-server.md` over a `TlsStream` instead of a `TcpClient`.

**The client.** An `https` URL dials port 443, or the URL's port, runs the TLS handshake with the URL's host as the
server name (SNI) and as the name the certificate must match, and offers the ALPN protocol `http/1.1`. The
certificate chain is verified against the system roots unless the caller passes its own `TlsClientOptions` to
`HttpClient.send(request, limits:, tls:)`: custom roots, a different server name, a client certificate for mutual TLS,
the TLS versions, the verification time. The options' ALPN list is replaced by `http/1.1`. A failed handshake or a TLS
failure after it is `HttpError.tlsFailed(error)`, which carries the `TlsError` (a rejected chain is
`certificateRejected(reason)`, an alert is `protocolError` or `peerAlert`). A handshake that outlasts
`HttpClientLimits.timeoutMs` is `HttpError.timedOut`. A redirect from `http` to `https` is followed, under the same
options; one from `https` to `http` is `HttpError.redirectRefused(insecure)`; and one to another origin takes neither
the client certificate nor the server name of the options. A request is sent with `Connection: close`, over `https` as
over `http`.

**The server.** `HttpServer.bindTls(host, port:, options:)` takes `TlsServerOptions` (the identity, the TLS versions, client
authentication) and offers the ALPN protocol `http/1.1`. The handshake of each connection runs when its request is
first read; a connection whose handshake fails is closed, and `serve`, which serves each connection in a service of its
own, goes on accepting. The server hands a handler the request's target as sent, an absolute-form one included.
`HttpExchange.security()` tells a handler whether the request arrived over TLS, with which protocol and cipher suite,
which ALPN protocol, and the client's certificate chain when client authentication is on; it is what tells a handler that
the request's URL, built from `exchange.request`, is `https://<Host><target>`, and a handler refuses a target whose scheme
disagrees with it.

Every case runs a server, served by `serve` on a port the kernel chose, and the real client on the main
thread. The certificates are a P-256 root and a leaf for `localhost` and `127.0.0.1` made for these cases, and canra's
`tls-handshake` PKI (a leaf for `example.com`, a second root, a client root with a client leaf), as hex.

## Tests

<!-- test: http-tls.get-and-post-round-trip -->
<!-- procs: 1 -->
An `HttpServer` bound with TLS options answers the real `HttpClient` over `https://`: a GET with a query, a POST with a body and a GET by IP address, each against a client that trusts the case's root. The URL's host is the name the certificate is verified for (`localhost` and `127.0.0.1` are in its SAN), the handler sees `https` in the URL it builds from its request and `HttpConnectionSecurity.tls` from `exchange.security()` with TLS 1.3 and the ALPN protocol `http/1.1`, and the response carries `Connection: close`.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function alpnName(protocol TlsApplicationProtocol) returns String
	return match protocol 'protocol'
		negotiated(name) gives name.clone()
		unnegotiated gives "none"
	end 'protocol'
end 'alpnName'

function describeSecurity(security HttpConnectionSecurity) returns String
	return match security 'security'
		plaintext gives "plaintext"
		tls(protocol, _, alpn, chain) gives "{protocol.name} alpn={alpnName(alpn)} peers={chain.count()}"
	end 'security'
end 'describeSecurity'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = try describeRequest(live.request, body: live.requestBody, security: security) otherwise return live.fail(StatusCode.badRequest)
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function describeRequest(request RequestHead, body ByteArray, security HttpConnectionSecurity) returns String throws URLError
	let scheme = match security 'scheme'
		plaintext gives "http"
		tls(_, _, _, _) gives "https"
	end 'scheme'
	let authority = match request.field(HttpFieldName.host) 'authority'
		found(value) gives value.clone()
		absent gives "-"
	end 'authority'
	let target = request.target()
	let absolute = target.startsWith("https://") or target.startsWith("http://")
	let address = try URL.parse(target if absolute else "{scheme}://{authority}{target}")
	if address.scheme != scheme then throw URLError.invalidScheme
	let query = try address.query() otherwise "-"
	let host = try address.host() otherwise "-"
	return "{request.method.name} {address.scheme}://{host}{address.path}?{query} body={body.count()} {describeSecurity(security)}"
end 'describeRequest'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

function fetch(method HttpMethod, url String, body String, options TlsClientOptions) returns String
	var request = try HttpRequest.create(method, url: url) otherwise return "bad-url"
	request.setBody(body)
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let connection = try response.header("connection") otherwise "absent"
	return "{response.statusCode().number()} connection={connection} [{response.body()}]"
end 'fetch'

function exchangeOver(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serving(server)
	print("get: {fetch(HttpMethod.get, url: "https://localhost:{port}/hello?q=1", body: "", options: clientOptions())}\n")
	print("post: {fetch(HttpMethod.post, url: "https://localhost:{port}/submit", body: "name=maxon", options: clientOptions())}\n")
	print("ip: {fetch(HttpMethod.get, url: "https://127.0.0.1:{port}/ip", body: "", options: clientOptions())}\n")
	peer.stop(1000)
	return 0
end 'exchangeOver'

function main() returns ExitCode
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 1
	return exchangeOver(server)
end 'main'
```
```stdout
get: 200 connection=close [get https://localhost/hello?q=1 body=0 tls13 alpn=http/1.1 peers=0]
post: 200 connection=close [post https://localhost/submit?- body=10 tls13 alpn=http/1.1 peers=0]
ip: 200 connection=close [get https://127.0.0.1/ip?- body=0 tls13 alpn=http/1.1 peers=0]
```
```exitcode
0
```

<!-- test: http-tls.tls12-and-tls13 -->
<!-- procs: 1 -->
Client and server restricted to one TLS version each negotiate that version, and the handler reports it. A client that supports only TLS 1.2 against a server that supports only TLS 1.3, and the reverse, fail with the typed `HttpError.tlsFailed`, while the server keeps serving until it is closed.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function alpnName(protocol TlsApplicationProtocol) returns String
	return match protocol 'protocol'
		negotiated(name) gives name.clone()
		unnegotiated gives "none"
	end 'protocol'
end 'alpnName'

function describeSecurity(security HttpConnectionSecurity) returns String
	return match security 'security'
		plaintext gives "plaintext"
		tls(protocol, _, alpn, chain) gives "{protocol.name} alpn={alpnName(alpn)} peers={chain.count()}"
	end 'security'
end 'describeSecurity'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = try describeRequest(live.request, body: live.requestBody, security: security) otherwise return live.fail(StatusCode.badRequest)
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function describeRequest(request RequestHead, body ByteArray, security HttpConnectionSecurity) returns String throws URLError
	let scheme = match security 'scheme'
		plaintext gives "http"
		tls(_, _, _, _) gives "https"
	end 'scheme'
	let authority = match request.field(HttpFieldName.host) 'authority'
		found(value) gives value.clone()
		absent gives "-"
	end 'authority'
	let target = request.target()
	let absolute = target.startsWith("https://") or target.startsWith("http://")
	let address = try URL.parse(target if absolute else "{scheme}://{authority}{target}")
	if address.scheme != scheme then throw URLError.invalidScheme
	let query = try address.query() otherwise "-"
	let host = try address.host() otherwise "-"
	return "{request.method.name} {address.scheme}://{host}{address.path}?{query} body={body.count()} {describeSecurity(security)}"
end 'describeRequest'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

function fetch(method HttpMethod, url String, body String, options TlsClientOptions) returns String
	var request = try HttpRequest.create(method, url: url) otherwise return "bad-url"
	request.setBody(body)
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let connection = try response.header("connection") otherwise "absent"
	return "{response.statusCode().number()} connection={connection} [{response.body()}]"
end 'fetch'

function fetchOver(consumes server HttpServer, client TlsClientOptions) returns String
	let boundPort = server.port()
	let peer = serving(server)
	let result = fetch(HttpMethod.get, url: "https://localhost:{boundPort}/v", body: "", options: client)
	peer.stop(1000)
	return result
end 'fetchOver'

function scenario(label String, serverProtocol TlsProtocol, clientProtocol TlsProtocol) returns String
	var options = serverOptions()
	try options.setProtocols(TlsProtocolArray from [serverProtocol]) otherwise return "{label}: the server protocols were refused"
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: options) otherwise return "{label}: bind failed"
	var client = clientOptions()
	try client.setProtocols(TlsProtocolArray from [clientProtocol]) otherwise 'serverEnded'
		server.close()
		return "{label}: the client protocols were refused"
	end 'serverEnded'
	return "{label}: {fetchOver(server, client: client)}"
end 'scenario'

function main() returns ExitCode
	print("{scenario("1.3 and 1.3", serverProtocol: TlsProtocol.tls13, clientProtocol: TlsProtocol.tls13)}\n")
	print("{scenario("1.2 and 1.2", serverProtocol: TlsProtocol.tls12, clientProtocol: TlsProtocol.tls12)}\n")
	print("{scenario("server 1.3, client 1.2", serverProtocol: TlsProtocol.tls13, clientProtocol: TlsProtocol.tls12)}\n")
	print("{scenario("server 1.2, client 1.3", serverProtocol: TlsProtocol.tls12, clientProtocol: TlsProtocol.tls13)}\n")
	return 0
end 'main'
```
```stdout
1.3 and 1.3: 200 connection=close [get https://localhost/v?- body=0 tls13 alpn=http/1.1 peers=0]
1.2 and 1.2: 200 connection=close [get https://localhost/v?- body=0 tls12 alpn=http/1.1 peers=0]
server 1.3, client 1.2: error tlsFailed(peerAlert(protocolVersion))
server 1.2, client 1.3: error tlsFailed(peerAlert(protocolVersion))
```
```exitcode
0
```

<!-- test: http-tls.a-large-body-round-trips -->
<!-- procs: 1 -->
<!-- runs: alone -->
A 2 MiB request body goes through TLS to a handler that echoes it, and the 2 MiB response comes back byte for byte: the server's caps are raised for the body and the client's budget for the time the pure-Maxon record protection takes.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

let PayloadRows = 32768

type BodyEchoHandler implements HttpHandler
	static function create() returns BodyEchoHandler
		return BodyEchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let body = String.from(exchange.requestBody)
		return exchange.respondWith(StatusCode.ok, body: body, contentType: HttpFieldValue.octetStream)
	end 'handle'
end 'BodyEchoHandler'

function payload() returns String
	var text = ""
	for row in 0 upto PayloadRows 'eachRow'
		text = "{text}{row:08x}0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-\n"
	end 'eachRow'
	return text
end 'payload'

function serveEcho(consumes server HttpServer) returns HttpServing
	var config = ServerConfig.create()
	config.maxBodyBytes = 8388608
	config.headDeadlineMs = 110000
	config.bodyDeadlineMs = 110000
	config.writeDeadlineMs = 110000
	return server.serve(freeze(BodyEchoHandler.create()), config: config)
end 'serveEcho'

function exchangeOver(consumes server HttpServer) returns ExitCode
	let boundPort = server.port()
	let peer = serveEcho(server)
	let sent = payload()
	var request = try HttpRequest.create(HttpMethod.post, url: "https://localhost:{boundPort}/echo") otherwise 'refused2x158'
		peer.stop(1000)
		return 2
	end 'refused2x158'
	request.setBody(sent)
	var limits = HttpClientLimits.create()
	limits.timeoutMs = 110000
	let response = try HttpClient.send(request, limits: limits, tls: clientOptions()) otherwise (error) 'failed'
		print("error {describeHttp(error)}\n")
		peer.stop(1000)
		return 3
	end 'failed'
	peer.stop(1000)
	print("status={response.statusCode().number()} sent={sent.byteLength()} received={response.body().byteLength()} identical={response.body() == sent}\n")
	return 0
end 'exchangeOver'

function main() returns ExitCode
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 1
	return exchangeOver(server)
end 'main'
```
```stdout
status=200 sent=2359296 received=2359296 identical=true
```
```exitcode
0
```

<!-- test: http-tls.several-requests-are-served -->
<!-- procs: 1 -->
Five requests in a row are each a connection and a handshake of their own, since the server and the client send `Connection: close` over TLS as over plain TCP: each answers `connection=close` and the server serves them all until it is closed.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function alpnName(protocol TlsApplicationProtocol) returns String
	return match protocol 'protocol'
		negotiated(name) gives name.clone()
		unnegotiated gives "none"
	end 'protocol'
end 'alpnName'

function describeSecurity(security HttpConnectionSecurity) returns String
	return match security 'security'
		plaintext gives "plaintext"
		tls(protocol, _, alpn, chain) gives "{protocol.name} alpn={alpnName(alpn)} peers={chain.count()}"
	end 'security'
end 'describeSecurity'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = try describeRequest(live.request, body: live.requestBody, security: security) otherwise return live.fail(StatusCode.badRequest)
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function describeRequest(request RequestHead, body ByteArray, security HttpConnectionSecurity) returns String throws URLError
	let scheme = match security 'scheme'
		plaintext gives "http"
		tls(_, _, _, _) gives "https"
	end 'scheme'
	let authority = match request.field(HttpFieldName.host) 'authority'
		found(value) gives value.clone()
		absent gives "-"
	end 'authority'
	let target = request.target()
	let absolute = target.startsWith("https://") or target.startsWith("http://")
	let address = try URL.parse(target if absolute else "{scheme}://{authority}{target}")
	if address.scheme != scheme then throw URLError.invalidScheme
	let query = try address.query() otherwise "-"
	let host = try address.host() otherwise "-"
	return "{request.method.name} {address.scheme}://{host}{address.path}?{query} body={body.count()} {describeSecurity(security)}"
end 'describeRequest'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

function fetch(method HttpMethod, url String, body String, options TlsClientOptions) returns String
	var request = try HttpRequest.create(method, url: url) otherwise return "bad-url"
	request.setBody(body)
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let connection = try response.header("connection") otherwise "absent"
	return "{response.statusCode().number()} connection={connection} [{response.body()}]"
end 'fetch'

function exchangeOver(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serving(server)
	for number in 1 to 5 'eachRequest'
		print("{number}: {fetch(HttpMethod.get, url: "https://localhost:{port}/n?{number}", body: "", options: clientOptions())}\n")
	end 'eachRequest'
	peer.stop(1000)
	return 0
end 'exchangeOver'

function main() returns ExitCode
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 1
	return exchangeOver(server)
end 'main'
```
```stdout
1: 200 connection=close [get https://localhost/n?1 body=0 tls13 alpn=http/1.1 peers=0]
2: 200 connection=close [get https://localhost/n?2 body=0 tls13 alpn=http/1.1 peers=0]
3: 200 connection=close [get https://localhost/n?3 body=0 tls13 alpn=http/1.1 peers=0]
4: 200 connection=close [get https://localhost/n?4 body=0 tls13 alpn=http/1.1 peers=0]
5: 200 connection=close [get https://localhost/n?5 body=0 tls13 alpn=http/1.1 peers=0]
```
```exitcode
0
```

<!-- test: http-tls.mutual-tls -->
<!-- procs: 1 -->
With `requireClientCertificates` a client that presents no certificate is refused (the typed `tlsFailed` carries the alert), the server goes on, and a client with the case's client certificate is served: the handler reads the client's chain from `exchange.security()` and finds alice's leaf. With `requestClientCertificates` the anonymous client is served too, and the handler sees an empty chain.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function toHex(bytes ByteArray) returns String
	var text = ""
	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'
	return text
end 'toHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let clientRootHex = "3082017e30820124a003020102020164300a06082a8648ce3d04030230163114301206035504030c0b436c69656e7420526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30163114301206035504030c0b436c69656e7420526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000440dc1caaaee821a08a60dcb74b34befd018659bdb88f3c7b77e9884ebfb821dd99d3cb7909555d3f0ef6f05a87ec68cff0756403703002efe4607c9b92f86252a3633061300f0603551d130101ff040530030101ff301f0603551d23041830168014b403e63e7c1c8a1890af5fb031868a5afe1d8376301d0603551d0e04160414b403e63e7c1c8a1890af5fb031868a5afe1d8376300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502202b34aae7b62e533d12661be590a736eee7cd71c02124401b1d03f88e0455fa3b022100a9e9fee45aa249f83c6b148e6f1fab78dbfccea918ebcdedf797ec772e634bed"

let clientLeafHex = "3082016b30820111a00302010202016e300a06082a8648ce3d04030230163114301206035504030c0b436c69656e7420526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a3010310e300c06035504030c05616c6963653059301306072a8648ce3d020106082a8648ce3d0301070342000445ed538d789570081e327a105a4f0b3a8c146e68fa5b4fa852c5f006f1294b0ccfb91515422cdd61c2e34f354d7ff50528a1e80aad5b4ea3b0f2c6d4fed662d6a3563054300c0603551d130101ff04023000301f0603551d23041830168014b403e63e7c1c8a1890af5fb031868a5afe1d8376300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070302300a06082a8648ce3d04030203480030450221009a640c79afa46ecd65e2ce7f2f960e2c3963a7a3e1383c34ae3958623f1f1c5002207775c241b743bde620aed311c3c7d90a60587c23e70d1aae306966873f7e7d91"

let clientKeyHex = "3041020100301306072a8648ce3d020106082a8648ce3d030107042730250201010420fd7e8e00621840dac0226ea921c19c18e46a79d944d6a3308b3f64cf009d82da"

let verificationTime = 1767225600

function fetch(method HttpMethod, url String, body String, options TlsClientOptions) returns String
	var request = try HttpRequest.create(method, url: url) otherwise return "bad-url"
	request.setBody(body)
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let connection = try response.header("connection") otherwise "absent"
	return "{response.statusCode().number()} connection={connection} [{response.body()}]"
end 'fetch'

function chainSummary(chain ByteArrays) returns String
	let leaf = try chain.first() otherwise 'anonymous'
		return "no client certificate"
	end 'anonymous'
	return "{chain.count()} certificate, leaf is alice={toHex(leaf) == clientLeafHex}"
end 'chainSummary'

type ChainHandler implements HttpHandler
	static function create() returns ChainHandler
		return ChainHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let body = match live.security() 'security'
			plaintext gives "plaintext"
			tls(_, _, _, chain) gives chainSummary(chain)
		end 'security'
		return live.respondWith(StatusCode.ok, body: body, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'ChainHandler'

function serveChains(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(ChainHandler.create()))
end 'serveChains'

function clientWithCertificate() returns TlsClientOptions
	var options = clientOptions()
	options.setIdentity(identityOf(clientLeafHex, keyHex: clientKeyHex))
	return options
end 'clientWithCertificate'

function scenario(label String, consumes server HttpServer) returns String
	let port = server.port()
	let peer = serveChains(server)
	let anonymous = fetch(HttpMethod.get, url: "https://localhost:{port}/who", body: "", options: clientOptions())
	let certified = fetch(HttpMethod.get, url: "https://localhost:{port}/who", body: "", options: clientWithCertificate())
	peer.stop(1000)
	return "{label}\n  anonymous client: {anonymous}\n  client with a certificate: {certified}"
end 'scenario'

function main() returns ExitCode
	var required = serverOptions()
	try required.requireClientCertificates(RootCertificates from [fromHex(clientRootHex)]) otherwise return 1
	var requested = serverOptions()
	try requested.requestClientCertificates(RootCertificates from [fromHex(clientRootHex)]) otherwise return 2
	let requiredServer = try HttpServer.bindTls("127.0.0.1", port: 0, options: required) otherwise return 3
	let requestedServer = try HttpServer.bindTls("127.0.0.1", port: 0, options: requested) otherwise 'requiredServerEnded'
		requiredServer.close()
		return 4
	end 'requiredServerEnded'
	print("{scenario("required", server: requiredServer)}\n")
	print("{scenario("requested", server: requestedServer)}\n")
	return 0
end 'main'
```
```stdout
required
  anonymous client: error tlsFailed(peerAlert(certificateRequired))
  client with a certificate: 200 connection=close [1 certificate, leaf is alice=true]
requested
  anonymous client: 200 connection=close [no client certificate]
  client with a certificate: 200 connection=close [1 certificate, leaf is alice=true]
```
```exitcode
0
```

<!-- test: http-tls.untrusted-misnamed-and-expired-certificates-are-refused -->
<!-- procs: 1 -->
A client refuses a server certificate its roots do not lead to (`unknownAuthority`), one issued for another name (`hostnameMismatch`, from the options' server name, and from the URL's host when the certificate has only a DNS name) and one that has expired at the verification time (`expired`), each as `HttpError.tlsFailed(certificateRejected(reason))`. The server survives each refused handshake and serves the trusted client that follows.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function alpnName(protocol TlsApplicationProtocol) returns String
	return match protocol 'protocol'
		negotiated(name) gives name.clone()
		unnegotiated gives "none"
	end 'protocol'
end 'alpnName'

function describeSecurity(security HttpConnectionSecurity) returns String
	return match security 'security'
		plaintext gives "plaintext"
		tls(protocol, _, alpn, chain) gives "{protocol.name} alpn={alpnName(alpn)} peers={chain.count()}"
	end 'security'
end 'describeSecurity'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let exampleRootHex = "3082012f3081d6a003020102020101300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a300f310d300b06035504030c04526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000469fd1970f970c21034e836c954aefc78dffef4a3d72650f1ec5e70559cc0663d0722d3408f27d8be5a08ceb432c37b7049cc8758c88c3d85e4db83aa471b62b7a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022053bac2d2f62299dd459d79bce22d671aeeb6ee3ed03a2f344be8a8392fd47b3e022100d8f59bc3b1ba00dc51028c7f1b8e99d86d4bb4126e22717c32988498c07f64d7"

let exampleLeafHex = "3082015930820100a00302010202010a300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a300f310d300b06035504030c046c6561663059301306072a8648ce3d020106082a8648ce3d030107034200040b019cfdb984d032a96907cca9a63888323695b6404a7ddaacc63b5559364f2ca48f2b5d0e1151b6c0b5d17286d9a522cee437c42f410742ebb8493775fc47e9a34d304b300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b0601050507030130160603551d11040f300d820b6578616d706c652e636f6d300a06082a8648ce3d040302034700304402203bc12c6f77062e5eed59186b72a95e9652f4398685b8845ad8112a5085bb7ab602207c9761426fa260535fb0fa49efe2624a1f34e8e04eb43d8f3c72dd072e736197"

let exampleKeyHex = "3041020100301306072a8648ce3d020106082a8648ce3d0301070427302502010104200f9999d9198528f9f986f8315fe0c7aaf7b2aef840198d77b859dc4f4a8c4a2b"

let otherRootHex = "308201313081d8a003020102020102300a06082a8648ce3d0403023010310e300c06035504030c054f74686572301e170d3234303130313030303030305a170d3334303130313030303030305a3010310e300c06035504030c054f746865723059301306072a8648ce3d020106082a8648ce3d030107034200047432c1205849f970ce2416f602690f3d19e6790708c1f3b18f50978b340cbd90510d403ed2cd0b1fd6e43d92da9cf7ab7ad0c5e0bf2e39cbc3176966857e9780a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022100e0bb40fbfa3b426334dd4d96ef7d4d8e7973b1cc725b15bf0870f30a38d66cc60220403efa1ce958392af9fc8e0cebf8676fac6c55cd865874fcef051b635310e43c"

let verificationTime = 1767225600

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = try describeRequest(live.request, body: live.requestBody, security: security) otherwise return live.fail(StatusCode.badRequest)
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function describeRequest(request RequestHead, body ByteArray, security HttpConnectionSecurity) returns String throws URLError
	let scheme = match security 'scheme'
		plaintext gives "http"
		tls(_, _, _, _) gives "https"
	end 'scheme'
	let authority = match request.field(HttpFieldName.host) 'authority'
		found(value) gives value.clone()
		absent gives "-"
	end 'authority'
	let target = request.target()
	let absolute = target.startsWith("https://") or target.startsWith("http://")
	let address = try URL.parse(target if absolute else "{scheme}://{authority}{target}")
	if address.scheme != scheme then throw URLError.invalidScheme
	let query = try address.query() otherwise "-"
	let host = try address.host() otherwise "-"
	return "{request.method.name} {address.scheme}://{host}{address.path}?{query} body={body.count()} {describeSecurity(security)}"
end 'describeRequest'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

function fetch(method HttpMethod, url String, body String, options TlsClientOptions) returns String
	var request = try HttpRequest.create(method, url: url) otherwise return "bad-url"
	request.setBody(body)
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let connection = try response.header("connection") otherwise "absent"
	return "{response.statusCode().number()} connection={connection} [{response.body()}]"
end 'fetch'

function untrustingClient() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(otherRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'untrustingClient'

function misnamingClient() returns TlsClientOptions
	var options = clientOptions()
	try options.setServerName("other.example") otherwise panic("the case's name was refused")
	return options
end 'misnamingClient'

function lateClient() returns TlsClientOptions
	var options = clientOptions()
	options.setVerificationTime(1800000000)
	return options
end 'lateClient'

function exampleOptions() returns TlsServerOptions
	return TlsServerOptions.create(identityOf(exampleLeafHex, keyHex: exampleKeyHex))
end 'exampleOptions'

function exampleClient() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(exampleRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'exampleClient'

function exchangeOver(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serving(server)
	print("untrusted root: {fetch(HttpMethod.get, url: "https://localhost:{port}/", body: "", options: untrustingClient())}\n")
	print("another name: {fetch(HttpMethod.get, url: "https://localhost:{port}/", body: "", options: misnamingClient())}\n")
	print("after the certificate expired: {fetch(HttpMethod.get, url: "https://localhost:{port}/", body: "", options: lateClient())}\n")
	print("trusted: {fetch(HttpMethod.get, url: "https://localhost:{port}/", body: "", options: clientOptions())}\n")
	peer.stop(1000)
	return 0
end 'exchangeOver'

function nameFromTheUrl() returns ExitCode
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: exampleOptions()) otherwise return 2
	return namedExchange(server)
end 'nameFromTheUrl'

function namedExchange(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serving(server)
	print("host from the url: {fetch(HttpMethod.get, url: "https://127.0.0.1:{port}/", body: "", options: exampleClient())}\n")
	var named = exampleClient()
	try named.setServerName("example.com") otherwise 'refused3x226'
		peer.stop(1000)
		return 3
	end 'refused3x226'
	print("named in the options: {fetch(HttpMethod.get, url: "https://127.0.0.1:{port}/", body: "", options: named)}\n")
	peer.stop(1000)
	return 0
end 'namedExchange'

function main() returns ExitCode
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 1
	let first = exchangeOver(server)
	if first != 0 then return first
	return nameFromTheUrl()
end 'main'
```
```stdout
untrusted root: error tlsFailed(certificateRejected(unknownAuthority))
another name: error tlsFailed(certificateRejected(hostnameMismatch))
after the certificate expired: error tlsFailed(certificateRejected(expired))
trusted: 200 connection=close [get https://localhost/?- body=0 tls13 alpn=http/1.1 peers=0]
host from the url: error tlsFailed(certificateRejected(hostnameMismatch))
named in the options: 200 connection=close [get https://127.0.0.1/?- body=0 tls13 alpn=http/1.1 peers=0]
```
```exitcode
0
```

<!-- test: http-tls.a-plain-peer-on-a-tls-port-is-refused-cleanly -->
<!-- procs: 1 -->
A plain HTTP client that reaches the TLS port is refused with the alert and nothing else, and the server keeps serving: a peer that goes on sending 200 KB after the refusal still hears the unexpected_message alert record (the server drains what the peer sent before it closes), `HttpClient` over `http://` gets `invalidResponse`, and the https request that follows is answered. The reverse, an `https` URL on a plain server, is a typed TLS failure on the client, and the plain server keeps serving too.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function toHex(bytes ByteArray) returns String
	var text = ""
	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'
	return text
end 'toHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function alpnName(protocol TlsApplicationProtocol) returns String
	return match protocol 'protocol'
		negotiated(name) gives name.clone()
		unnegotiated gives "none"
	end 'protocol'
end 'alpnName'

function describeSecurity(security HttpConnectionSecurity) returns String
	return match security 'security'
		plaintext gives "plaintext"
		tls(protocol, _, alpn, chain) gives "{protocol.name} alpn={alpnName(alpn)} peers={chain.count()}"
	end 'security'
end 'describeSecurity'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = try describeRequest(live.request, body: live.requestBody, security: security) otherwise return live.fail(StatusCode.badRequest)
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function describeRequest(request RequestHead, body ByteArray, security HttpConnectionSecurity) returns String throws URLError
	let scheme = match security 'scheme'
		plaintext gives "http"
		tls(_, _, _, _) gives "https"
	end 'scheme'
	let authority = match request.field(HttpFieldName.host) 'authority'
		found(value) gives value.clone()
		absent gives "-"
	end 'authority'
	let target = request.target()
	let absolute = target.startsWith("https://") or target.startsWith("http://")
	let address = try URL.parse(target if absolute else "{scheme}://{authority}{target}")
	if address.scheme != scheme then throw URLError.invalidScheme
	let query = try address.query() otherwise "-"
	let host = try address.host() otherwise "-"
	return "{request.method.name} {address.scheme}://{host}{address.path}?{query} body={body.count()} {describeSecurity(security)}"
end 'describeRequest'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

function fetch(method HttpMethod, url String, body String, options TlsClientOptions) returns String
	var request = try HttpRequest.create(method, url: url) otherwise return "bad-url"
	request.setBody(body)
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let connection = try response.header("connection") otherwise "absent"
	return "{response.statusCode().number()} connection={connection} [{response.body()}]"
end 'fetch'

let ExtraBytes = 200000

function filler() returns String
	var text = ""
	for row in 0 upto ExtraBytes / 16 'eachRow'
		text = "{text}{row:08x}-padding\n"
	end 'eachRow'
	return text
end 'filler'

function plainBytesHeard(port NetworkPort) returns String
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect failed"
	let heard = exchangePlainBytes(client)
	try client.close() otherwise ignore
	return heard
end 'plainBytesHeard'

function exchangePlainBytes(mutates client TcpClient) returns String
	let padding = filler()
	_ = try client.send("GET / HTTP/1.1\r\nHost: x\r\n\r\n") otherwise (error) 'headUnsent'
		return "send {error.name}"
	end 'headUnsent'
	let alert = try client.readSome(1024) otherwise (error) 'unanswered'
		return "no alert {error.name}"
	end 'unanswered'
	_ = try client.send(padding) otherwise (error) 'unsent'
		return "send {error.name}"
	end 'unsent'
	var heard = alert
	while true 'reading'
		let chunk = try client.readSome(1024) otherwise break
		if chunk.isEmpty() 'ended'
			break
		end 'ended'
		heard.append(chunk)
	end 'reading'
	return "heard {toHex(heard)}"
end 'exchangePlainBytes'

function plainClientOnTheTlsPort() returns ExitCode
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 1
	return plainExchange(server)
end 'plainClientOnTheTlsPort'

function plainExchange(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serving(server)
	print("raw plain bytes: {plainBytesHeard(port)}\n")
	let plain = try HttpClient.post("http://127.0.0.1:{port}/", body: filler()) otherwise (error) 'refused'
		print("HttpClient over http: error {describeHttp(error)}\n")
		print("then over https: {fetch(HttpMethod.get, url: "https://localhost:{port}/after", body: "", options: clientOptions())}\n")
		peer.stop(1000)
		return 0
	end 'refused'
	print("a plain client was answered {plain.statusCode().number()}\n")
	peer.stop(1000)
	return 4
end 'plainExchange'

function tlsClientOnThePlainPort() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 1
	return secureExchange(server)
end 'tlsClientOnThePlainPort'

function secureExchange(consumes server HttpServer) returns ExitCode
	let port = server.port()
	var config = ServerConfig.create()
	config.maxHeadBytes = 128
	let peer = server.serve(freeze(EchoHandler.create()), config: config)
	print("HttpClient over https to a plain server: {fetch(HttpMethod.get, url: "https://127.0.0.1:{port}/", body: "", options: clientOptions())}\n")
	let plain = try HttpClient.get("http://127.0.0.1:{port}/still") otherwise 'refused2x240'
		peer.stop(1000)
		return 2
	end 'refused2x240'
	print("then over http: {plain.statusCode().number()} [{plain.body()}]\n")
	peer.stop(1000)
	return 0
end 'secureExchange'

function main() returns ExitCode
	let first = plainClientOnTheTlsPort()
	if first != 0 'failed'
		return first
	end 'failed'
	return tlsClientOnThePlainPort()
end 'main'
```
```stdout
raw plain bytes: heard 1503030002020a
HttpClient over http: error invalidResponse
then over https: 200 connection=close [get https://localhost/after?- body=0 tls13 alpn=http/1.1 peers=0]
HttpClient over https to a plain server: error tlsFailed(protocolError(unexpectedMessage))
then over http: 200 [get http://127.0.0.1/still?- body=0 plaintext]
```
```exitcode
0
```

<!-- test: http-tls.a-fatal-alert-from-the-client-is-no-refusal-the-server-sent -->
<!-- procs: 1 -->
A client that sends a fatal alert record in the handshake's place leaves the server nothing to answer with: it queues no alert for an alert it received, so there is no refusal to linger behind. The server closes the connection at once, where it lingers after a refusal that it sent (the case above): with the server's cap at one connection and a linger far longer than the case, a second client is served as soon as the first sees the connection end, though the first holds its socket open.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

// A fatal handshake_failure alert record, as a client sends one in place of its hello.
let fatalAlertHex = "15030300020228"

let ServerLingerMs = 30000

let ClientWaitMs = 5000

type ServedHandler implements HttpHandler
	static function create() returns ServedHandler
		return ServedHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		return live.respondWith(StatusCode.ok, body: "served", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'ServedHandler'

function afterTheAlert(port NetworkPort) returns String
	var first = try TcpClient.connect("127.0.0.1", port: port) otherwise return "connect failed"
	let ended = exchangeAlert(first)
	let served = fetch(port)
	try first.close() otherwise ignore
	return "{ended}, then {served}"
end 'afterTheAlert'

function exchangeAlert(mutates client TcpClient) returns String
	_ = try client.send(String.from(fromHex(fatalAlertHex))) otherwise (error) 'unsent'
		return "send {error.name}"
	end 'unsent'
	while true 'reading'
		let chunk = try client.readSome(1024) otherwise (error) 'unended'
			return "no end of the connection: {error.name}"
		end 'unended'
		if chunk.isEmpty() then return "the server ended the connection"
	end 'reading'
	return "unreachable"
end 'exchangeAlert'

function fetch(port NetworkPort) returns String
	var request = try HttpRequest.create(HttpMethod.get, url: "https://localhost:{port}/") otherwise return "bad-url"
	var limits = HttpClientLimits.create()
	limits.timeoutMs = ClientWaitMs
	let response = try HttpClient.send(request, limits: limits, tls: clientOptions()) otherwise (error) 'failed'
		return "error {error.name}"
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}]"
end 'fetch'

function main() returns ExitCode
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 1
	let port = server.port()
	var config = ServerConfig.create()
	config.lingerMs = ServerLingerMs
	config.maxConnections = ConnectionCap.atMost(1)
	let peer = server.serve(freeze(ServedHandler.create()), config: config)
	print("after a client's fatal alert: {afterTheAlert(port)}\n")
	peer.stop(1000)
	return 0
end 'main'
```
```stdout
after a client's fatal alert: the server ended the connection, then 200 [served]
```
```exitcode
0
```

<!-- test: http-tls.a-redirect-to-https-is-returned-as-is -->
<!-- procs: 1 -->
With `redirects: HttpRedirects.returned`, a plain server's `301` to the TLS server's URL is returned as the response, with its `Location`; fetching that location is a second request that gets the TLS server's answer.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function alpnName(protocol TlsApplicationProtocol) returns String
	return match protocol 'protocol'
		negotiated(name) gives name.clone()
		unnegotiated gives "none"
	end 'protocol'
end 'alpnName'

function describeSecurity(security HttpConnectionSecurity) returns String
	return match security 'security'
		plaintext gives "plaintext"
		tls(protocol, _, alpn, chain) gives "{protocol.name} alpn={alpnName(alpn)} peers={chain.count()}"
	end 'security'
end 'describeSecurity'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = try describeRequest(live.request, body: live.requestBody, security: security) otherwise return live.fail(StatusCode.badRequest)
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function describeRequest(request RequestHead, body ByteArray, security HttpConnectionSecurity) returns String throws URLError
	let scheme = match security 'scheme'
		plaintext gives "http"
		tls(_, _, _, _) gives "https"
	end 'scheme'
	let authority = match request.field(HttpFieldName.host) 'authority'
		found(value) gives value.clone()
		absent gives "-"
	end 'authority'
	let target = request.target()
	let absolute = target.startsWith("https://") or target.startsWith("http://")
	let address = try URL.parse(target if absolute else "{scheme}://{authority}{target}")
	if address.scheme != scheme then throw URLError.invalidScheme
	let query = try address.query() otherwise "-"
	let host = try address.host() otherwise "-"
	return "{request.method.name} {address.scheme}://{host}{address.path}?{query} body={body.count()} {describeSecurity(security)}"
end 'describeRequest'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

function fetch(method HttpMethod, url String, body String, options TlsClientOptions) returns String
	var request = try HttpRequest.create(method, url: url) otherwise return "bad-url"
	request.setBody(body)
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let connection = try response.header("connection") otherwise "absent"
	return "{response.statusCode().number()} connection={connection} [{response.body()}]"
end 'fetch'

type RedirectHandler implements HttpHandler
	let location as String

	static function create(location String) returns RedirectHandler
		return RedirectHandler{location: location.clone()}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var fields = HttpFields.create()
		let value = try HttpFieldValue.of(self.location) otherwise return exchange.fail(StatusCode.internalServerError)
		try fields.add(HttpFieldName.location, value: value) otherwise return exchange.fail(StatusCode.internalServerError)
		return exchange.respond(HttpAnswer.create(StatusCode.movedPermanently, fields: fields, body: ""))
	end 'handle'
end 'RedirectHandler'

function redirecting(consumes server HttpServer, location String) returns HttpServing
	return server.serve(freeze(RedirectHandler.create(location)))
end 'redirecting'

function main() returns ExitCode
	let secure = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 1
	let plain = try HttpServer.bind("127.0.0.1", port: 0) otherwise 'secureEnded'
		secure.close()
		return 2
	end 'secureEnded'
	return exchangeOver(secure, plain: plain)
end 'main'

function exchangeOver(consumes secure HttpServer, consumes plain HttpServer) returns ExitCode
	let securePort = secure.port()
	let plainPort = plain.port()
	let securePeer = serving(secure)
	let location = "https://localhost:{securePort}/moved"
	let plainPeer = redirecting(plain, location: location)
	let asked = try HttpRequest.create(HttpMethod.get, url: "http://127.0.0.1:{plainPort}/") otherwise panic("a request")
	let redirect = try HttpClient.send(asked, redirects: HttpRedirects.returned) otherwise 'refused3x192'
		plainPeer.stop(1000)
		securePeer.stop(1000)
		return 3
	end 'refused3x192'
	let target = try redirect.header("location") otherwise "absent"
	print("plain server: {redirect.statusCode().number()} location matches={target == location} body={redirect.body().byteLength()} bytes\n")
	print("the location, fetched: {fetch(HttpMethod.get, url: target, body: "", options: clientOptions())}\n")
	plainPeer.stop(1000)
	securePeer.stop(1000)
	return 0
end 'exchangeOver'
```
```stdout
plain server: 301 location matches=true body=0 bytes
the location, fetched: 200 connection=close [get https://localhost/moved?- body=0 tls13 alpn=http/1.1 peers=0]
```
```exitcode
0
```

<!-- test: http-tls.a-redirect-is-followed-to-https-and-refused-from-it -->
<!-- procs: 1 -->
A plain server's `301` to the TLS server is followed under the options that the request was sent with, and `url()` is the `https` URL that answered. The TLS server's `301` to a plain listener is `redirectRefused(insecure)`, and the listener's first connection is the one that the program makes to it afterwards.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function alpnName(protocol TlsApplicationProtocol) returns String
	return match protocol 'protocol'
		negotiated(name) gives name.clone()
		unnegotiated gives "none"
	end 'protocol'
end 'alpnName'

function describeSecurity(security HttpConnectionSecurity) returns String
	return match security 'security'
		plaintext gives "plaintext"
		tls(protocol, _, alpn, chain) gives "{protocol.name} alpn={alpnName(alpn)} peers={chain.count()}"
	end 'security'
end 'describeSecurity'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = try describeRequest(live.request, body: live.requestBody, security: security) otherwise return live.fail(StatusCode.badRequest)
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function describeRequest(request RequestHead, body ByteArray, security HttpConnectionSecurity) returns String throws URLError
	let scheme = match security 'scheme'
		plaintext gives "http"
		tls(_, _, _, _) gives "https"
	end 'scheme'
	let authority = match request.field(HttpFieldName.host) 'authority'
		found(value) gives value.clone()
		absent gives "-"
	end 'authority'
	let target = request.target()
	let absolute = target.startsWith("https://") or target.startsWith("http://")
	let address = try URL.parse(target if absolute else "{scheme}://{authority}{target}")
	if address.scheme != scheme then throw URLError.invalidScheme
	let query = try address.query() otherwise "-"
	let host = try address.host() otherwise "-"
	return "{request.method.name} {address.scheme}://{host}{address.path}?{query} body={body.count()} {describeSecurity(security)}"
end 'describeRequest'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

type RedirectHandler implements HttpHandler
	let location as String

	static function create(location String) returns RedirectHandler
		return RedirectHandler{location: location.clone()}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var fields = HttpFields.create()
		let value = try HttpFieldValue.of(self.location) otherwise return exchange.fail(StatusCode.internalServerError)
		try fields.add(HttpFieldName.location, value: value) otherwise return exchange.fail(StatusCode.internalServerError)
		return exchange.respond(HttpAnswer.create(StatusCode.movedPermanently, fields: fields, body: ""))
	end 'handle'
end 'RedirectHandler'

function redirecting(consumes server HttpServer, location String) returns HttpServing
	return server.serve(freeze(RedirectHandler.create(location)))
end 'redirecting'

function firstLineOf(request String) returns String
	return (try request.split("\r\n").get(0) otherwise panic("a split gives a part")).clone()
end 'firstLineOf'

// linesSeen is the request line of every connection, up to the one that asks for /marker.
function linesSeen(mutates listener TcpListener) returns String
	var seen = ""
	while true 'eachRequest'
		var conn = try listener.accept() otherwise return "{seen}accept-failed"
		let bytes = try conn.readSome(4096) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return "{seen}recv-failed"
		end 'connEnded'
		let line = firstLineOf(String.from(bytes))
		seen = "{seen}<{line}>"
		_ = try conn.send("HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n") otherwise 'unsent'
			try conn.close() otherwise ignore
			return "{seen}send-failed"
		end 'unsent'
		try conn.close() otherwise ignore
		if line.startsWith("GET /marker ") then break 'eachRequest'
	end 'eachRequest'
	return seen
end 'linesSeen'

function followedToHttps(plainPort NetworkPort, location String) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: "http://127.0.0.1:{plainPort}/") otherwise return "bad-url"
	let response = try HttpClient.send(request, tls: clientOptions()) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let answered = match response.url() 'answered'
		some(from) gives from.toString() == location
		none gives false
	end 'answered'
	return "{response.statusCode().number()} [{response.body()}] url-is-the-location={answered}"
end 'followedToHttps'

function refusedFromHttps(securePort NetworkPort, location String) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: "https://localhost:{securePort}/") otherwise return "bad-url"
	let response = try HttpClient.send(request, tls: clientOptions()) otherwise (error) 'refused'
		return match error 'why'
			redirectRefused(reason, sent) gives "{reason.name} location-as-sent={sent == location}"
			invalidUrl or
			proxyFailed or
			connectFailed or
			sendFailed or
			recvFailed or
			invalidResponse or
			unsupportedScheme or
			timedOut or
			bodyTooLarge or
			tlsFailed gives describeHttp(error)
		end 'why'
	end 'refused'
	return "answered {response.statusCode().number()}"
end 'refusedFromHttps'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	upgrade()
	downgrade(listener)
	try listener.close() otherwise ignore
	return 0
end 'main'

function upgrade()
	let secure = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise panic("a TLS server")
	let securePort = secure.port()
	let securePeer = serving(secure)
	let location = "https://localhost:{securePort}/moved"
	let plain = try HttpServer.bind("127.0.0.1", port: 0) otherwise panic("a server")
	let plainPort = plain.port()
	let plainPeer = redirecting(plain, location: location)
	print("http to https: {followedToHttps(plainPort, location: location)}\n")
	plainPeer.stop(1000)
	securePeer.stop(1000)
end 'upgrade'

function downgrade(mutates listener TcpListener)
	let plainPort = listener.port()
	let location = "http://127.0.0.1:{plainPort}/away"
	let secure = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise panic("a TLS server")
	let securePort = secure.port()
	let securePeer = redirecting(secure, location: location)
	let plainPeer = async linesSeen(listener)
	print("https to http: {refusedFromHttps(securePort, location: location)}\n")
	_ = try HttpClient.get("http://127.0.0.1:{plainPort}/marker") otherwise panic("the listener takes the last request")
	print("the plain server saw: {await plainPeer}\n")
	securePeer.stop(1000)
end 'downgrade'
```
```stdout
http to https: 200 [get https://localhost/moved?- body=0 tls13 alpn=http/1.1 peers=0] url-is-the-location=true
https to http: insecure location-as-sent=true
the plain server saw: <GET /marker HTTP/1.1>
```
```exitcode
0
```

<!-- test: http-tls.a-redirect-to-another-port-takes-no-client-certificate -->
<!-- procs: 1 -->
Both servers ask for a client certificate. The first sees the client's and redirects, saying in `Location` how many certificates it saw: to its own origin, where the client presents it again, and to the other server's port, another origin, where the client presents none.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

let clientRootHex = "3082017e30820124a003020102020164300a06082a8648ce3d04030230163114301206035504030c0b436c69656e7420526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30163114301206035504030c0b436c69656e7420526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000440dc1caaaee821a08a60dcb74b34befd018659bdb88f3c7b77e9884ebfb821dd99d3cb7909555d3f0ef6f05a87ec68cff0756403703002efe4607c9b92f86252a3633061300f0603551d130101ff040530030101ff301f0603551d23041830168014b403e63e7c1c8a1890af5fb031868a5afe1d8376301d0603551d0e04160414b403e63e7c1c8a1890af5fb031868a5afe1d8376300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502202b34aae7b62e533d12661be590a736eee7cd71c02124401b1d03f88e0455fa3b022100a9e9fee45aa249f83c6b148e6f1fab78dbfccea918ebcdedf797ec772e634bed"

let clientLeafHex = "3082016b30820111a00302010202016e300a06082a8648ce3d04030230163114301206035504030c0b436c69656e7420526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a3010310e300c06035504030c05616c6963653059301306072a8648ce3d020106082a8648ce3d0301070342000445ed538d789570081e327a105a4f0b3a8c146e68fa5b4fa852c5f006f1294b0ccfb91515422cdd61c2e34f354d7ff50528a1e80aad5b4ea3b0f2c6d4fed662d6a3563054300c0603551d130101ff04023000301f0603551d23041830168014b403e63e7c1c8a1890af5fb031868a5afe1d8376300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070302300a06082a8648ce3d04030203480030450221009a640c79afa46ecd65e2ce7f2f960e2c3963a7a3e1383c34ae3958623f1f1c5002207775c241b743bde620aed311c3c7d90a60587c23e70d1aae306966873f7e7d91"

let clientKeyHex = "3041020100301306072a8648ce3d020106082a8648ce3d030107042730250201010420fd7e8e00621840dac0226ea921c19c18e46a79d944d6a3308b3f64cf009d82da"

function toHex(bytes ByteArray) returns String
	var text = ""
	for byte in bytes 'eachByte'
		text = "{text}{byte:02x}"
	end 'eachByte'
	return text
end 'toHex'

function clientWithCertificate() returns TlsClientOptions
	var options = clientOptions()
	options.setIdentity(identityOf(clientLeafHex, keyHex: clientKeyHex))
	return options
end 'clientWithCertificate'

function chainSummary(chain ByteArrays) returns String
	let leaf = try chain.first() otherwise 'anonymous'
		return "no client certificate"
	end 'anonymous'
	return "{chain.count()} certificate, leaf is alice={toHex(leaf) == clientLeafHex}"
end 'chainSummary'

type CertificateHandler implements HttpHandler
	let elsewhere as String

	static function create(elsewhere String) returns CertificateHandler
		return CertificateHandler{elsewhere: elsewhere.clone()}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = match security 'summary'
			plaintext gives "plaintext"
			tls(_, _, _, chain) gives chainSummary(chain)
		end 'summary'
		let seen = match security 'seen'
			plaintext gives 0
			tls(_, _, _, chain) gives chain.count()
		end 'seen'
		let target = live.request.target()
		if target.startsWith("/who") then return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
		let to = "{self.elsewhere.clone() if target == "/away" else ""}/who?saw={seen}"
		var fields = HttpFields.create()
		let value = try HttpFieldValue.of(to) otherwise return live.fail(StatusCode.internalServerError)
		try fields.add(HttpFieldName.location, value: value) otherwise return live.fail(StatusCode.internalServerError)
		return live.respond(HttpAnswer.create(StatusCode.found, fields: fields, body: ""))
	end 'handle'
end 'CertificateHandler'

function servingCertificates(consumes server HttpServer, elsewhere String) returns HttpServing
	return server.serve(freeze(CertificateHandler.create(elsewhere)))
end 'servingCertificates'

function fetch(url String) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad-url"
	let response = try HttpClient.send(request, tls: clientWithCertificate()) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let query = match response.url() 'answered'
		some(from) gives try from.query() otherwise "-"
		none gives "no url"
	end 'answered'
	return "{response.statusCode().number()} {query} [{response.body()}]"
end 'fetch'

function askingOptions() returns TlsServerOptions
	var options = serverOptions()
	try options.requestClientCertificates(RootCertificates from [fromHex(clientRootHex)]) otherwise panic("the case's root was refused")
	return options
end 'askingOptions'

function main() returns ExitCode
	let other = try HttpServer.bindTls("127.0.0.1", port: 0, options: askingOptions()) otherwise return 1
	let otherPort = other.port()
	let otherPeer = servingCertificates(other, elsewhere: "")
	let origin = try HttpServer.bindTls("127.0.0.1", port: 0, options: askingOptions()) otherwise 'otherEnded'
		otherPeer.stop(1000)
		return 2
	end 'otherEnded'
	let port = origin.port()
	let originPeer = servingCertificates(origin, elsewhere: "https://localhost:{otherPort}")
	print("the same origin: {fetch("https://localhost:{port}/here")}\n")
	print("another port: {fetch("https://localhost:{port}/away")}\n")
	originPeer.stop(1000)
	otherPeer.stop(1000)
	return 0
end 'main'
```
```stdout
the same origin: 200 saw=1 [1 certificate, leaf is alice=true]
another port: 200 saw=1 [no client certificate]
```
```exitcode
0
```

<!-- test: http-tls.stalled-handshakes-are-bounded -->
<!-- procs: 1 -->
A server that accepts the connection and never answers the ClientHello makes `HttpClient.send` throw `timedOut` once `HttpClientLimits.timeoutMs` has passed, and the server sees the client leave. A client that connects to the TLS server and sends nothing holds only its own connection: with no handshake deadline, so that nothing but the client's own `close()` can end it, the server serves the next request beside it.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function alpnName(protocol TlsApplicationProtocol) returns String
	return match protocol 'protocol'
		negotiated(name) gives name.clone()
		unnegotiated gives "none"
	end 'protocol'
end 'alpnName'

function describeSecurity(security HttpConnectionSecurity) returns String
	return match security 'security'
		plaintext gives "plaintext"
		tls(protocol, _, alpn, chain) gives "{protocol.name} alpn={alpnName(alpn)} peers={chain.count()}"
	end 'security'
end 'describeSecurity'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = try describeRequest(live.request, body: live.requestBody, security: security) otherwise return live.fail(StatusCode.badRequest)
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function describeRequest(request RequestHead, body ByteArray, security HttpConnectionSecurity) returns String throws URLError
	let scheme = match security 'scheme'
		plaintext gives "http"
		tls(_, _, _, _) gives "https"
	end 'scheme'
	let authority = match request.field(HttpFieldName.host) 'authority'
		found(value) gives value.clone()
		absent gives "-"
	end 'authority'
	let target = request.target()
	let absolute = target.startsWith("https://") or target.startsWith("http://")
	let address = try URL.parse(target if absolute else "{scheme}://{authority}{target}")
	if address.scheme != scheme then throw URLError.invalidScheme
	let query = try address.query() otherwise "-"
	let host = try address.host() otherwise "-"
	return "{request.method.name} {address.scheme}://{host}{address.path}?{query} body={body.count()} {describeSecurity(security)}"
end 'describeRequest'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

function fetch(method HttpMethod, url String, body String, options TlsClientOptions) returns String
	var request = try HttpRequest.create(method, url: url) otherwise return "bad-url"
	request.setBody(body)
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	let connection = try response.header("connection") otherwise "absent"
	return "{response.statusCode().number()} connection={connection} [{response.body()}]"
end 'fetch'

let ClientBudgetMs = 600

let RequestBytes = 65536

function holdOpen(mutates listener TcpListener) returns String
	var connection = try listener.accept() otherwise return "accept failed"
	while true 'held'
		let chunk = try connection.readSome(RequestBytes) otherwise (cause) 'left'
			try connection.close() otherwise ignore
			return cause.name
		end 'left'
		if chunk.isEmpty() 'ended'
			try connection.close() otherwise ignore
			return "ended"
		end 'ended'
	end 'held'
end 'holdOpen'

function stalledServer() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let listenerPort = listener.port()
	let peer = async holdOpen(listener)
	let request = try HttpRequest.create(HttpMethod.get, url: "https://127.0.0.1:{listenerPort}/") otherwise 'refused2x178'
		peer.cancel()
		try listener.close() otherwise ignore
		return 2
	end 'refused2x178'
	var limits = HttpClientLimits.create()
	limits.timeoutMs = ClientBudgetMs
	let response = try HttpClient.send(request, limits: limits, tls: clientOptions()) otherwise (error) 'failed'
		print("a server that never answers the hello: error {describeHttp(error)}\n")
		let left = await peer
		print("the peer saw the client leave: {left}\n")
		try listener.close() otherwise ignore
		return 0
	end 'failed'
	print("a stalled server was answered {response.statusCode().number()}\n")
	_ = await peer
	try listener.close() otherwise ignore
	return 3
end 'stalledServer'

function patientServerOptions() returns TlsServerOptions
	var options = serverOptions()
	options.setHandshakeDeadline(0)
	return options
end 'patientServerOptions'

function stalledClient() returns ExitCode
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: patientServerOptions()) otherwise return 4
	return silentExchange(server)
end 'stalledClient'

function silentExchange(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serving(server)
	var silent = try TcpClient.connect("127.0.0.1", port: port) otherwise 'refused5x212'
		peer.stop(1000)
		return 5
	end 'refused5x212'
	print("after a client that sends nothing: {fetch(HttpMethod.get, url: "https://localhost:{port}/after", body: "", options: clientOptions())}\n")
	try silent.close() otherwise ignore
	peer.stop(1000)
	return 0
end 'silentExchange'

function main() returns ExitCode
	let first = stalledServer()
	if first != 0 then return first
	return stalledClient()
end 'main'
```
```stdout
a server that never answers the hello: error timedOut
the peer saw the client leave: ended
after a client that sends nothing: 200 connection=close [get https://localhost/after?- body=0 tls13 alpn=http/1.1 peers=0]
```
```exitcode
0
```

<!-- test: http-tls.alpn-and-the-request-target-follow-the-protocol -->
<!-- procs: 1 -->
A `TlsClient` talking HTTP to the server by hand: ALPN `http/1.1` is negotiated when offered, nothing is negotiated when nothing is offered, `h2` alone is refused by the handshake, and the server hands the handler an absolute-form request target as sent. The handler takes the scheme `https` from `exchange.security()` and answers `400` to a target whose scheme disagrees with it: an `https://` target is served and an `http://` one is refused by the handler.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function alpnName(protocol TlsApplicationProtocol) returns String
	return match protocol 'protocol'
		negotiated(name) gives name.clone()
		unnegotiated gives "none"
	end 'protocol'
end 'alpnName'

function describeSecurity(security HttpConnectionSecurity) returns String
	return match security 'security'
		plaintext gives "plaintext"
		tls(protocol, _, alpn, chain) gives "{protocol.name} alpn={alpnName(alpn)} peers={chain.count()}"
	end 'security'
end 'describeSecurity'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let security = live.security()
		let summary = try describeRequest(live.request, body: live.requestBody, security: security) otherwise return live.fail(StatusCode.badRequest)
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function describeRequest(request RequestHead, body ByteArray, security HttpConnectionSecurity) returns String throws URLError
	let scheme = match security 'scheme'
		plaintext gives "http"
		tls(_, _, _, _) gives "https"
	end 'scheme'
	let authority = match request.field(HttpFieldName.host) 'authority'
		found(value) gives value.clone()
		absent gives "-"
	end 'authority'
	let target = request.target()
	let absolute = target.startsWith("https://") or target.startsWith("http://")
	let address = try URL.parse(target if absolute else "{scheme}://{authority}{target}")
	if address.scheme != scheme then throw URLError.invalidScheme
	let query = try address.query() otherwise "-"
	let host = try address.host() otherwise "-"
	return "{request.method.name} {address.scheme}://{host}{address.path}?{query} body={body.count()} {describeSecurity(security)}"
end 'describeRequest'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

function rawExchange(port NetworkPort, protocols StringArray, request String) returns String
	var options = clientOptions()
	try options.setApplicationProtocols(protocols) otherwise return "protocols refused"
	var stream = try TlsClient.connect("localhost", port: port, options: options) otherwise (error) 'refused'
		return "connect: {describe(error)}"
	end 'refused'
	_ = try stream.send(request) otherwise (error) 'unsent'
		stream.close()
		return "send: {describe(error)}"
	end 'unsent'
	var heard = ""
	while true 'reading'
		let chunk = try stream.readSome(4096) otherwise break
		if chunk.isEmpty() 'ended'
			break
		end 'ended'
		heard = "{heard}{String.from(chunk)}"
	end 'reading'
	let lines = heard.split("\r\n")
	let status = try lines.first() otherwise "-"
	let parts = heard.split("\r\n\r\n")
	let body = try parts.get(parts.count() - 1) otherwise "-"
	let alpn = try stream.applicationProtocol() otherwise (error) 'unnegotiated'
		stream.close()
		return "alpn: {describe(error)}"
	end 'unnegotiated'
	stream.close()
	return "alpn={alpnName(alpn)} {status} | {body}"
end 'rawExchange'

function exchangeOver(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serving(server)
	let plainRequest = "GET /raw HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n"
	print("offering http/1.1: {rawExchange(port, protocols: ["http/1.1"], request: plainRequest)}\n")
	print("offering nothing: {rawExchange(port, protocols: StringArray.create(0), request: plainRequest)}\n")
	print("offering h2 and http/1.1: {rawExchange(port, protocols: ["h2", "http/1.1"], request: plainRequest)}\n")
	print("offering only h2: {rawExchange(port, protocols: ["h2"], request: plainRequest)}\n")
	print("absolute-form https: {rawExchange(port, protocols: ["http/1.1"], request: "GET https://origin.example/p?x=1 HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")}\n")
	print("absolute-form http: {rawExchange(port, protocols: ["http/1.1"], request: "GET http://origin.example/p HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")}\n")
	peer.stop(1000)
	return 0
end 'exchangeOver'

function main() returns ExitCode
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 1
	return exchangeOver(server)
end 'main'
```
```stdout
offering http/1.1: alpn=http/1.1 HTTP/1.1 200 OK | get https://localhost/raw?- body=0 tls13 alpn=http/1.1 peers=0
offering nothing: alpn=none HTTP/1.1 200 OK | get https://localhost/raw?- body=0 tls13 alpn=none peers=0
offering h2 and http/1.1: alpn=http/1.1 HTTP/1.1 200 OK | get https://localhost/raw?- body=0 tls13 alpn=http/1.1 peers=0
offering only h2: connect: peerAlert(noApplicationProtocol)
absolute-form https: alpn=http/1.1 HTTP/1.1 200 OK | get https://origin.example/p?x=1 body=0 tls13 alpn=http/1.1 peers=0
absolute-form http: alpn=http/1.1 HTTP/1.1 400 Bad Request | 
```
```exitcode
0
```

<!-- test: http-tls.a-plain-server-reports-plaintext-security -->
<!-- procs: 1 -->
A handler served by `HttpServer.bind`, which has no TLS, reads `plaintext` from `exchange.security()`, where the TLS server's handlers read `tls(...)`: the real `HttpClient` fetches an `http://` URL and the body is what the handler's `security()` gave.
```maxon
type SecurityHandler implements HttpHandler
	static function create() returns SecurityHandler
		return SecurityHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let body = match live.security() 'security'
			plaintext gives "plaintext"
			tls(_, _, _, _) gives "tls"
		end 'security'
		return live.respondWith(StatusCode.ok, body: body, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'SecurityHandler'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(SecurityHandler.create()))
end 'serving'

function exchangeOver(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serving(server)
	let response = try HttpClient.get("http://127.0.0.1:{port}/who") otherwise 'refused'
		peer.stop(1000)
		return 1
	end 'refused'
	print("plain server: {response.statusCode().number()} [{response.body()}]\n")
	peer.stop(1000)
	return 0
end 'exchangeOver'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise return 2
	return exchangeOver(server)
end 'main'
```
```stdout
plain server: 200 [plaintext]
```
```exitcode
0
```

<!-- test: http-tls.an-ipv6-loopback-server-is-reached-over-https -->
<!-- procs: 1 -->
<!-- host: ipv6 -->
An `https://[::1]:<port>/` URL reaches a TLS server bound on the IPv6 loopback: the client dials the bare `::1`, runs the
handshake with `::1` as the name the certificate must match (a leaf of its own, a CA-flagged P-256 certificate trusted as
its own root, whose SAN holds `localhost`, `127.0.0.1` and `::1`), and the handler sees the bracketed authority in
the URL it builds from its request. The control trusts the case set's other root, so the handshake runs and the chain is refused.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

type EchoHandler implements HttpHandler
	static function create() returns EchoHandler
		return EchoHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let scheme = match live.security() 'security'
			plaintext gives "http"
			tls(_, _, _, _) gives "https"
		end 'security'
		let authority = match live.request.field(HttpFieldName.host) 'authority'
			found(value) gives value.clone()
			absent gives "-"
		end 'authority'
		let url = try URL.parse("{scheme}://{authority}{live.request.target()}") otherwise return live.fail(StatusCode.badRequest)
		let host = try url.host() otherwise "-"
		let authorityHost = try url.authorityHost() otherwise "-"
		let summary = "{url.scheme} host={host} authorityHost={authorityHost} path={url.path}"
		return live.respondWith(StatusCode.ok, body: summary, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'EchoHandler'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(EchoHandler.create()))
end 'serving'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(try TlsIdentity.fromDer(ByteArrays from [fromHex(ipv6LeafHex)], key: fromHex(ipv6KeyHex)) otherwise panic("the case's identity was refused"))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientTrusting(rootHex String) returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(rootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientTrusting'

function fetch(url String, options TlsClientOptions) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad-url"
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}]"
end 'fetch'

function exchangeOver(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serving(server)
	print("trusted: {fetch("https://[::1]:{port}/hello", options: clientTrusting(ipv6LeafHex))}\n")
	print("untrusted: {fetch("https://[::1]:{port}/hello", options: clientTrusting(otherRootHex))}\n")
	peer.stop(1000)
	return 0
end 'exchangeOver'

function main() returns ExitCode
	let server = try HttpServer.bindTls("::1", port: 0, options: serverOptions()) otherwise return 1
	return exchangeOver(server)
end 'main'

let ipv6LeafHex = "3082017e30820123a003020102020101300a06082a8648ce3d04030230143112301006035504030c096c6f63616c686f7374301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d0301070342000447d4c97c85edaf10936c536fbac9dec9e04fc5b9b89327147779dee7a4a3951b94853517a6e5800399ea7b9b3ff9055227e60709b45909d937de3ab8c49a2fd3a3663064300f0603551d130101ff040530030101ff300e0603551d0f0101ff04040302028430130603551d25040c300a06082b06010505070301302c0603551d110425302382096c6f63616c686f737487047f000001871000000000000000000000000000000001300a06082a8648ce3d0403020349003046022100fd6656f0ec0b0409247e47ff0b4da57ea839883176ae0658015eef00caede8e5022100a7da1239fffe62baf5373ad68208aa218a274fc9c34fc0d3fcf9eb7d7a1134a4"

let ipv6KeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b0201010420bf08be140ec271e232c1081101d26a091bc64c958e318d34a3f21bdade6ba412a1440342000447d4c97c85edaf10936c536fbac9dec9e04fc5b9b89327147779dee7a4a3951b94853517a6e5800399ea7b9b3ff9055227e60709b45909d937de3ab8c49a2fd3"

let otherRootHex = "308201313081d8a003020102020102300a06082a8648ce3d0403023010310e300c06035504030c054f74686572301e170d3234303130313030303030305a170d3334303130313030303030305a3010310e300c06035504030c054f746865723059301306072a8648ce3d020106082a8648ce3d030107034200047432c1205849f970ce2416f602690f3d19e6790708c1f3b18f50978b340cbd90510d403ed2cd0b1fd6e43d92da9cf7ab7ad0c5e0bf2e39cbc3176966857e9780a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022100e0bb40fbfa3b426334dd4d96ef7d4d8e7973b1cc725b15bf0870f30a38d66cc60220403efa1ce958392af9fc8e0cebf8676fac6c55cd865874fcef051b635310e43c"

let verificationTime = 1767225600
```
```stdout
trusted: 200 [https host=::1 authorityHost=[::1] path=/hello]
untrusted: error tlsFailed(certificateRejected(unknownAuthority))
```
```exitcode
0
```

<!-- test: http-tls.binding-a-taken-port-throws-bindfailed -->
A second TLS bind on a port a TLS server already holds throws `TlsError.bindFailed`.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

function main() returns ExitCode
	let first = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 1
	let second = try HttpServer.bindTls("127.0.0.1", port: first.port(), options: serverOptions()) otherwise (error) 'taken'
		print("a second bind on the same port: {describe(error)}\n")
		first.close()
		return 0
	end 'taken'
	second.close()
	first.close()
	return 2
end 'main'
```
```stdout
a second bind on the same port: bindFailed
```
```exitcode
0
```

<!-- test: http-tls.a-silent-client-does-not-delay-another-clients-request -->
<!-- procs: 1 -->
`HttpServer.serve` serves each connection in its own coroutine, so a client that connects to a TLS server and never sends its ClientHello holds only its own connection: with no handshake deadline, so that nothing but the client's own `close()` can end the silent connection, a request made beside it is still answered, and `serve` goes on until `stop`.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function describe(error TlsError) returns String
	return match error 'error'
		certificateRejected(reason) gives "certificateRejected({reason.name})"
		protocolError(alert) gives "protocolError({alert.name})"
		peerAlert(alert) gives "peerAlert({alert.name})"
		peerAlertUnrecognised(code) gives "peerAlertUnrecognised({code})"
		resolveFailed or
		connectFailed or
		bindFailed or
		acceptFailed or
		acceptInterrupted or
		timedOut or
		handshakeTimedOut or
		sendFailed or
		recvFailed or
		connectionClosed or
		truncated or
		closed or
		handshakePending or
		trustStoreUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function describeHttp(error HttpError) returns String
	return match error 'error'
		tlsFailed(cause) gives "tlsFailed({describe(cause)})"
		redirectRefused(reason, _) gives "redirectRefused({reason.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'error'
end 'describeHttp'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function serverOptions() returns TlsServerOptions
	var options = TlsServerOptions.create(identityOf(httpLeafHex, keyHex: httpKeyHex))
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type AnswerHandler implements HttpHandler
	static function create() returns AnswerHandler
		return AnswerHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		return exchange.respondWith(StatusCode.ok, body: "answered", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'AnswerHandler'

function serveAnswers(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(AnswerHandler.create()))
end 'serveAnswers'

function fetchOnce(url String, options TlsClientOptions) returns String
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad-url"
	let response = try HttpClient.send(request, tls: options) otherwise (error) 'failed'
		return "error {describeHttp(error)}"
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}]"
end 'fetchOnce'

function main() returns ExitCode
	var options = serverOptions()
	options.setHandshakeDeadline(0)
	let server = try HttpServer.bindTls("127.0.0.1", port: 0, options: options) otherwise return 1
	return exchangeOver(server)
end 'main'

function exchangeOver(consumes server HttpServer) returns ExitCode
	let port = server.port()
	let peer = serveAnswers(server)
	var silent = try TcpClient.connect("127.0.0.1", port: port) otherwise 'refused2x160'
		peer.stop(1000)
		return 2
	end 'refused2x160'
	print("a request beside a silent client: {fetchOnce("https://localhost:{port}/after", options: clientOptions())}\n")
	try silent.close() otherwise ignore
	peer.stop(1000)
	return 0
end 'exchangeOver'
```
```stdout
a request beside a silent client: 200 [answered]
```
```exitcode
0
```


<!-- test: http-tls.a-callers-proxy-authorization-reaches-a-proxy-alone -->
A `Proxy-Authorization` that the caller set reaches no server, neither on a direct request nor through a tunnel, and
is absent from the `CONNECT` that asks for one. It is sent on an http request to a proxy that has no credentials of its
own. A tunnel carries a handshake that verifies the server's name, so a certificate for another name is `tlsFailed`.
```maxon
function digit(symbol Byte) returns Byte
	if symbol >= 0x61 'letter'
		return symbol - 0x57
	end 'letter'
	return try symbol - 0x30 otherwise panic("out of range")
end 'digit'

function fromHex(hex String) returns ByteArray
	var bytes = ByteArray.create(0)
	var high = 0 as Byte
	var isHigh = true
	for symbol in hex.bytes() 'eachSymbol'
		if isHigh 'first'
			high = digit(symbol)
		end 'first' else 'second'
			bytes.push(try high * 16 + digit(symbol) otherwise panic("out of range"))
		end 'second'
		isHigh = not isHigh
	end 'eachSymbol'
	return bytes
end 'fromHex'

function serverOptions() returns TlsServerOptions
	let identity = try TlsIdentity.fromDer(ByteArrays from [fromHex(httpLeafHex)], key: fromHex(httpKeyHex)) otherwise panic("the case's identity was refused")
	var options = TlsServerOptions.create(identity)
	options.setVerificationTime(verificationTime)
	return options
end 'serverOptions'

function clientOptions() returns TlsClientOptions
	var options = TlsClientOptions.create()
	try options.setTrustedRoots(RootCertificates from [fromHex(httpRootHex)]) otherwise panic("the case's root was refused")
	options.setVerificationTime(verificationTime)
	return options
end 'clientOptions'

let httpRootHex = "308201393081e0a003020102020101300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a30143112301006035504030c094874747020526f6f743059301306072a8648ce3d020106082a8648ce3d030107034200042add37c17913cb18b549a69580089eb9323de7f22de2c3181db98b7b1af13c6b78135256dd11551b86c4f86e3dae6cfcf245eaf6442184dae9ea608c2f3c004aa3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d040302034800304502206d7b3dc25a0ad07455032b4f016cfd69ff1cbc4e021961faeb5b09bf70c9c4a2022100ac903b13c31af0fcbbc8fd0200ef73a4e7877e9f1cd46fdf7e837272898dd63e"

let httpLeafHex = "308201673082010ea003020102020102300a06082a8648ce3d04030230143112301006035504030c094874747020526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a30143112301006035504030c096c6f63616c686f73743059301306072a8648ce3d020106082a8648ce3d03010703420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042ea351304f300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b06010505070301301a0603551d110413301187047f00000182096c6f63616c686f7374300a06082a8648ce3d04030203470030440220497a1f88f2932abb12b4accf346bd317243ca613a4fa172595c9956b4fde24790220354de8edd3761aae3fd7480214164f9f348b6310a675ae89043a325099c7c49c"

let httpKeyHex = "308187020100301306072a8648ce3d020106082a8648ce3d030107046d306b02010104207dd23c58ab3675629f5831918dc3ab1f33f01b146b91cf0a5a86d9e701dba53ea14403420004f497701f24f5e42fd21956fde64826c0fc9f7c509714de2f66013c4035563f2626251fd4d3af54f434ef90687ba04a87bbe7ea32e2d44a0ba71f96d2be49042e"

let verificationTime = 1767225600

type FieldHandler implements HttpHandler
	static function create() returns FieldHandler
		return FieldHandler{}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		var live = exchange
		let seen = match live.request.field(HttpFieldName from "Proxy-Authorization") 'field'
			found(value) gives value.clone()
			absent gives "none"
		end 'field'
		let body = "{live.request.method.name} {live.request.target()} proxy-authorization={seen}"
		return live.respondWith(StatusCode.ok, body: body, contentType: HttpFieldValue.plainText)
	end 'handle'
end 'FieldHandler'

let RelayBytes = 16384

typealias OpenSides = int(0 to 2)

// The tunnel's two connections, each side's bytes copied to the other as they come, until both sides have ended.
service Relay implements Ends has stopPolicy Drain
	var near as TcpClient
	var far as TcpClient
	var sides as OpenSides

	static function create(consumes near TcpClient, consumes far TcpClient) returns Self
		return Self{near: near, far: far, sides: 2}
	end 'create'

	export function begin(mutates self)
		self.near.notifyReadable(self.handle.post(Relay.Message.fromClient))
		self.far.notifyReadable(self.handle.post(Relay.Message.fromServer))
	end 'begin'

	export function fromClient(mutates self)
		var more = true
		while more 'reads'
			match consumes try self.near.readAvailable(RelayBytes) otherwise ReadAttempt.ended 'read'
				bytes(data) then _ = try self.far.send(String.from(data)) otherwise 0
				wouldBlock then more = false
				ended then break 'reads'
			end 'read'
		end 'reads'
		if not more 'waits'
			self.near.notifyReadable(self.handle.post(Relay.Message.fromClient))
			return
		end 'waits'
		try self.far.shutdownWrite() otherwise ignore
		self.ended(self.handle)
	end 'fromClient'

	export function fromServer(mutates self)
		var more = true
		while more 'reads'
			match consumes try self.far.readAvailable(RelayBytes) otherwise ReadAttempt.ended 'read'
				bytes(data) then _ = try self.near.send(String.from(data)) otherwise 0
				wouldBlock then more = false
				ended then break 'reads'
			end 'read'
		end 'reads'
		if not more 'waits'
			self.far.notifyReadable(self.handle.post(Relay.Message.fromServer))
			return
		end 'waits'
		try self.near.shutdownWrite() otherwise ignore
		self.ended(self.handle)
	end 'fromServer'

	function ended(mutates self, me Relay.handle)
		self.sides = try self.sides - 1 otherwise panic("a side ends once")
		if self.sides == 0 then me.requestStop()
	end 'ended'

	function finish(consumes self)
		var client = self.near
		var server = self.far
		try client.close() otherwise ignore
		try server.close() otherwise ignore
	end 'finish'
end 'Relay'

// The proxy: it answers a `CONNECT` with a tunnel to the server, on the loopback, and copies the bytes through it, and
// any other request itself, until one asks for /end. It gives the heads it read, each on a line, a bar for each line's end.
function tunnelProxy(mutates listener TcpListener, port NetworkPort) returns String
	var heads = ""
	while true 'eachRequest'
		var near = try listener.accept() otherwise return heads
		var head = ""
		while not head.endsWith("\r\n\r\n") 'head'
			let part = try near.readSome(RelayBytes) otherwise ByteArray.create(0)
			if part.isEmpty() then break 'head'
			head = "{head}{String.from(part)}"
		end 'head'
		if head.startsWith("GET /end ") 'over'
			try near.close() otherwise ignore
			break 'eachRequest'
		end 'over'
		let lines = head.split("\r\n")
		heads = "{heads}{lines.joined("|")}\n"
		if not head.startsWith("CONNECT ") 'notAsked'
			_ = try near.send("HTTP/1.1 200 OK\r\nContent-Length: 8\r\n\r\nby-proxy") otherwise 0
			try near.close() otherwise ignore
			continue 'eachRequest'
		end 'notAsked'
		var far = try TcpClient.connect("127.0.0.1", port: port) otherwise 'unreached'
			try near.close() otherwise ignore
			continue 'eachRequest'
		end 'unreached'
		_ = try near.send("HTTP/1.1 200 Connection established\r\n\r\n") otherwise 0
		let relay = spawn Relay.create(near, far: far)
		let stopped = relay.stopped()
		try relay.begin() otherwise panic("a running service takes the send")
		await stopped
		relay.stop()
	end 'eachRequest'
	return heads
end 'tunnelProxy'

function stopProxy(port NetworkPort)
	var conn = try TcpClient.connect("127.0.0.1", port: port) otherwise return
	_ = try conn.send("GET /end HTTP/1.1\r\n\r\n") otherwise 'unsent'
		try conn.close() otherwise ignore
		return
	end 'unsent'
	try conn.close() otherwise ignore
end 'stopProxy'

function describeHttp(error HttpError) returns String
	return match error 'why'
		tlsFailed(cause) gives "tlsFailed({cause.name})"
		invalidUrl or
		proxyFailed or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge or
		redirectRefused gives error.name
	end 'why'
end 'describeHttp'

function outcomeOf(url String, proxy HttpProxy) returns String
	var request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad-url"
	try request.setHeader("Proxy-Authorization", value: "Basic Y2FsbGVyOg==") otherwise return "bad-field"
	let response = try HttpClient.send(request, tls: clientOptions(), proxy: proxy) otherwise (error) 'failed'
		return describeHttp(error)
	end 'failed'
	return "{response.statusCode().number()} [{response.body()}]"
end 'outcomeOf'

function proxyAt(port NetworkPort, named bool) returns HttpProxy
	var server = try HttpProxyServer.at("127.0.0.1:{port}") otherwise panic("a proxy's address")
	if named then try server.setCredentials("ann", password: "p@ss") otherwise panic("a user name and password")
	return HttpProxy.through(server)
end 'proxyAt'

function serving(consumes server HttpServer) returns HttpServing
	return server.serve(freeze(FieldHandler.create()))
end 'serving'

function main() returns ExitCode
	for name in ["HTTP_PROXY", "http_proxy", "HTTPS_PROXY", "https_proxy", "NO_PROXY", "no_proxy", "REQUEST_METHOD"] 'proxyVariables'
		try Process.removeEnvironmentVariable(name) otherwise return 1
	end 'proxyVariables'
	let secure = try HttpServer.bindTls("127.0.0.1", port: 0, options: serverOptions()) otherwise return 2
	let securePort = secure.port()
	let secureOrigin = serving(secure)
	let plain = try HttpServer.bind("127.0.0.1", port: 0) otherwise panic("a server on the loopback")
	let plainPort = plain.port()
	let plainOrigin = serving(plain)
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("a listener on the loopback")
	let proxyPort = listener.port()
	let proxy = async tunnelProxy(listener, port: securePort)
	print("direct https: {outcomeOf("https://localhost:{securePort}/direct", proxy: HttpProxy.direct)}\n")
	print("direct http: {outcomeOf("http://localhost:{plainPort}/direct", proxy: HttpProxy.direct)}\n")
	for named in [false, true] 'eachProxy'
		print("tunnel: {outcomeOf("https://localhost:{securePort}/tunnelled", proxy: proxyAt(proxyPort, named: named))}\n")
		print("http: {outcomeOf("http://origin.test/", proxy: proxyAt(proxyPort, named: named))}\n")
	end 'eachProxy'
	print("another name: {outcomeOf("https://other.test:{securePort}/", proxy: proxyAt(proxyPort, named: false))}\n")
	stopProxy(proxyPort)
	let heads = await proxy
	print(heads.replace(":{securePort}", with: ":PORT"))
	try listener.close() otherwise ignore
	secureOrigin.stop(1000)
	plainOrigin.stop(1000)
	return 0
end 'main'
```
```stdout
direct https: 200 [get /direct proxy-authorization=none]
direct http: 200 [get /direct proxy-authorization=none]
tunnel: 200 [get /tunnelled proxy-authorization=none]
http: 200 [by-proxy]
tunnel: 200 [get /tunnelled proxy-authorization=none]
http: 200 [by-proxy]
another name: tlsFailed(certificateRejected)
CONNECT localhost:PORT HTTP/1.1|Host: localhost:PORT||
GET http://origin.test/ HTTP/1.1|Host: origin.test|Connection: close|Proxy-Authorization: Basic Y2FsbGVyOg==||
CONNECT localhost:PORT HTTP/1.1|Host: localhost:PORT|Proxy-Authorization: Basic YW5uOnBAc3M=||
GET http://origin.test/ HTTP/1.1|Host: origin.test|Connection: close|Proxy-Authorization: Basic YW5uOnBAc3M=||
CONNECT other.test:PORT HTTP/1.1|Host: other.test:PORT||
```
```exitcode
0
```
