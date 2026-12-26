---
feature: canra-http-client
status: stable
keywords: [http, HttpClient, HttpRequest, HttpResponse, HttpError, redirect, rfc9110, rfc9112, canra, SavedSpec, test vectors]
category: network
---

# `HttpClient` held to the saved spec `canra/http-client`

## Documentation

`HttpClient` (`stdlib/net/http/HttpClient.maxon`) answers the vectors of the saved spec `canra/http-client`, and `SpecText` is
that spec's text. `AwaitingText` is `specs/awaiting/http-client.jsonl`: `parse_response` of a status that has no body, which the
spec publishes for `request` alone. The case is compiled in the library's module, so it reads the head that a request is sent with.

| Function of the spec | Asked of the library | Its answer |
|---|---|---|
| `build_request` | `HttpRequest.create`, `setHeader` and `setBody`, then the head that `HttpClient.send` would write | the method, URL, fields and body, or the spec's name of the error |
| `parse_response` | `HttpClient.send` with `HttpRedirects.returned`, to a server that answers with the vector's bytes and closes | the status, reason, fields and body, or the spec's name of the `HttpError` |
| `request` | `HttpClient.send`, to a server that follows the vector's script | what the vector states of the response and of the requests that came |

The scripted server is an `http` proxy on the loopback, so every host name of a vector leads to it. The library adds no
`User-Agent`, `Accept` or `Content-Type` of its own: the case sets the ones the spec's `build_request` adds, as a caller would. Fields
of different names have no order (RFC 9110 section 5.3), so the case gives them in the spec's.

The case leaves out what `HttpMethod` cannot name, a limit of no redirects, an interim response given as the final one, and the
connections over TLS, which `specs/http-tls.md` holds. It disputes what the library decides otherwise:

- A response with both `Transfer-Encoding` and `Content-Length` is refused, since a peer on the way may have taken the other for the
  body's end (RFC 9112 section 6.3).
- A response of HTTP/1.2 or later is read as one of HTTP/1.1 (RFC 9110 section 2.5).
- A status from 600 to 999 is a response: RFC 9110 section 15 has a client read one as it reads a 5xx.
- A 301 or 302 changes a POST into a GET, and no other method (RFC 9110 sections 15.4.2 and 15.4.3).
- A redirect that could not be followed says why, also where the limit is reached.
- The text of a `URL` leaves out an empty port.

## Tests

<!-- test: canra-http-client.vectors -->
<!-- vectors: canra/http-client awaiting -->
<!-- covers: stdlib/net/http -->
<!-- tier: stdlib/net/http -->
```maxon
let RequestBytes = 4096

let LongestHangMs = 1500

let HeadEnd = "\r\n\r\n"

let HttpStart = "http://"

let TextType = "text/plain; charset=utf-8"

let BytesType = "application/octet-stream"

let DefaultAgent = "canra-http-client/1.0"

// The fields that build_request adds, in its order.
let AddedFields = StringArray from ["host", "content-length", "content-type", "user-agent", "accept", "connection"]

typealias ReplyDelayMs = int(0 to 10000)

type ScriptedReply
	let bytes as String
	let delayMs as ReplyDelayMs
	// Whether the server says nothing and waits for the client to leave.
	let hangs as bool

	static function of(consumes bytes String, delayMs ReplyDelayMs, hangs bool) returns Self
		return Self{bytes: bytes, delayMs: delayMs, hangs: hangs}
	end 'of'
end 'ScriptedReply'

typealias ScriptedReplies = Array with ScriptedReply

type NamedField
	let name as String
	let value as String

	static function of(consumes name String, consumes value String) returns Self
		return Self{name: name, value: value}
	end 'of'
end 'NamedField'

typealias NamedFields = Array with NamedField

union RequestOutcome
	made(request HttpRequest, target HttpConnectTarget)
	refused(error String)
end 'RequestOutcome'

union SendOutcome
	answered(response HttpResponse)
	failed(error String)
end 'SendOutcome'

type HttpAnswers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"build_request" then return try builtAnswer(vector.given)
			"parse_response" then return try parsedAnswer(vector)
			"request" then return try requestAnswer(vector)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'HttpAnswers'

function methodNamed(name String) returns HttpMethod throws SpecProblem
	for method in HttpMethod.allCases 'each'
		if httpMethodToString(method) == name then return method
	end 'each'
	throw SpecProblem.argument("method", problem: "is none of HttpMethod")
end 'methodNamed'

// The request of the arguments, with the fields that the spec's build_request adds and the library leaves to its caller.
function requestAsked(given SpecValue) returns RequestOutcome throws SpecProblem
	let method = try methodNamed(try given.textAt("method"))
	let address = try given.textAt("url")
	var request = try HttpRequest.create(method, url: address) otherwise return RequestOutcome.refused("InvalidUrl")
	let target = try httpConnectTargetOf(request.url()) otherwise return RequestOutcome.refused("InvalidUrl")
	var defaults = NamedFields from [NamedField.of("User-Agent", value: DefaultAgent), NamedField.of("Accept", value: "*/*")]
	if let body = try given.at("body") 'body'
		if body.has("Text") 'text'
			request.setBody(try body.textAt("Text"))
			defaults.push(NamedField.of("Content-Type", value: TextType))
		end 'text' else 'bytes'
			request.setBody(String.from(try hexBytes(try body.textAt("Bytes"))))
			defaults.push(NamedField.of("Content-Type", value: BytesType))
		end 'bytes'
	end 'body'
	for field in try callerFields(given) 'eachField'
		try request.setHeader(field.name, value: field.value) otherwise return RequestOutcome.refused("RequestBuildError")
	end 'eachField'
	for field in defaults 'eachDefault'
		if request.headers().has(field.name) then continue 'eachDefault'
		try request.setHeader(field.name, value: field.value) otherwise panic("a default field")
	end 'eachDefault'
	return RequestOutcome.made(request, target: target)
end 'requestAsked'

function hexBytes(digits String) returns ByteArray throws SpecProblem
	return try Hex.decode(digits) otherwise throw SpecProblem.argument("Bytes", problem: "is no hexadecimal text")
end 'hexBytes'

function callerFields(given SpecValue) returns NamedFields throws SpecProblem
	var fields = NamedFields.create(0)
	let options = try given.at("options") otherwise return fields
	let stated = try options.itemsAt("headers") otherwise return fields
	for field in stated 'each'
		fields.push(NamedField.of(try field.textAt("name"), value: try field.textAt("value")))
	end 'each'
	return fields
end 'callerFields'

function builtAnswer(given SpecValue) returns SpecAnswer throws SpecProblem
	match consumes try requestAsked(given) 'request'
		refused(error) then return SpecAnswer.refuses(error)
		made(request, target) then return SpecAnswer.gives(try requestRecord(request, target: target, given: given))
	end 'request'
end 'builtAnswer'

function requestRecord(request HttpRequest, target HttpConnectTarget, given SpecValue) returns SpecValue throws SpecProblem
	let lines = headLines(httpBuildRequest(request, target: target))
	var names = StringArray.create(0)
	for field in try callerFields(given) 'eachField'
		names.push(field.name.toLower())
	end 'eachField'
	for name in AddedFields 'eachAdded'
		if not names.contains(name) then names.push(name.clone())
	end 'eachAdded'
	return SpecValue.record([
		SpecField.create("method", value: SpecValue.text(wordOf(lines, at: 0))),
		SpecField.create("url", value: SpecValue.text("{request.url()}")),
		SpecField.create("headers", value: fieldsRecord(fieldsOf(lines), order: names)),
		SpecField.create("body", value: try given.at("body") otherwise SpecValue.text("None"))
	])
end 'requestRecord'

// The lines of a message's head, without the empty one that ends it.
function headLines(message String) returns StringArray
	let parts = message.split(HeadEnd)
	return (try parts.get(0) otherwise panic("a split gives a part")).split("\r\n")
end 'headLines'

// A word of a head's first line.
function wordOf(lines StringArray, at ElementIndex) returns String
	return (try lines.get(0).split(" ").get(at) otherwise "").clone()
end 'wordOf'

function fieldsOf(lines StringArray) returns NamedFields
	var fields = NamedFields.create(0)
	for i in 1 upto lines.count() 'eachLine'
		var parts = lines.get(i).split(": ")
		let name = (try parts.remove(0) otherwise panic("a split gives a part")).toLower()
		fields.push(NamedField.of(name, value: parts.joined(": ")))
	end 'eachLine'
	return fields
end 'fieldsOf'

// The spec's list of the fields, those of the names in `order` first and in its order.
function fieldsRecord(fields NamedFields, order StringArray) returns SpecValue
	var records = SpecValues.create(0)
	for name in order 'eachName'
		for field in fields 'eachField'
			if field.name == name then records.push(fieldRecord(field))
		end 'eachField'
	end 'eachName'
	for field in fields 'rest'
		if not order.contains(field.name) then records.push(fieldRecord(field))
	end 'rest'
	return SpecValue.list(records)
end 'fieldsRecord'

function fieldRecord(field NamedField) returns SpecValue
	return SpecValue.record([
		SpecField.create("name", value: SpecValue.text(field.name.clone())),
		SpecField.create("value", value: SpecValue.text(field.value.clone()))
	])
end 'fieldRecord'

function parsedAnswer(vector SpecVector) returns SpecAnswer throws SpecProblem
	let reply = ScriptedReply.of(String.from(try vector.given.bytesAt("data")), delayMs: 0, hangs: false)
	let request = try HttpRequest.create(HttpMethod.get, url: "http://a.test/") otherwise panic("a URL")
	let (outcome, _) = converse(request, replies: [reply], limits: HttpClientLimits.create(), redirects: HttpRedirects.returned)
	match outcome 'outcome'
		failed(error) then return SpecAnswer.refuses(error.clone())
		answered(response) then return SpecAnswer.gives(responseRecord(response, order: expectedNames(vector.expected)))
	end 'outcome'
end 'parsedAnswer'

// The names of the fields that a vector expects, each once.
function expectedNames(expected SpecValue) returns StringArray
	var names = StringArray.create(0)
	let result = try expected.at("result") otherwise return names
	let fields = try result.itemsAt("headers") otherwise return names
	for field in fields 'each'
		let name = try field.textAt("name") otherwise continue 'each'
		if not names.contains(name) then names.push(name)
	end 'each'
	return names
end 'expectedNames'

function responseRecord(response HttpResponse, order StringArray) returns SpecValue
	var fields = NamedFields.create(0)
	for field in response.responseHeaders.fields 'each'
		var value = ByteArray.create(0)
		field.value.writeTo(value)
		fields.push(NamedField.of(field.name.name().toLower(), value: String.from(value)))
	end 'each'
	return SpecValue.record([
		SpecField.create("status", value: SpecValue.number("{response.statusCode().number()}")),
		SpecField.create("reason", value: SpecValue.text(response.reason())),
		SpecField.create("headers", value: fieldsRecord(fields, order: order)),
		SpecField.create("body", value: bytesRecord(response.body())),
		SpecField.create("url", value: SpecValue.text("")),
		SpecField.create("redirects", value: SpecValue.number("0"))
	])
end 'responseRecord'

function bytesRecord(body String) returns SpecValue
	return SpecValue.record([SpecField.create("Bytes", value: SpecValue.text(Hex.encode(body.toByteArray())))])
end 'bytesRecord'

function requestAnswer(vector SpecVector) returns SpecAnswer throws SpecProblem
	match consumes try requestAsked(vector.given) 'request'
		refused(error) then return SpecAnswer.refuses(error)
		made(request, _) then return try sentAnswer(vector, request: request)
	end 'request'
end 'requestAnswer'

function sentAnswer(vector SpecVector, request HttpRequest) returns SpecAnswer throws SpecProblem
	let limits = try limitsOf(vector.given)
	let redirects = try redirectsOf(vector.given)
	if not vector.beside.has("network") 'unscripted'
		return match sent(request, limits: limits, redirects: redirects, proxy: HttpProxy.direct) 'outcome'
			failed(error) gives SpecAnswer.refuses(error.clone())
			answered panic("a vector without a script reaches no server")
		end 'outcome'
	end 'unscripted'
	let replies = try repliesOf(try vector.beside.itemsAt("network"))
	let (outcome, arrived) = converse(request, replies: replies, limits: limits, redirects: redirects)
	match outcome 'outcome'
		failed(error) then return SpecAnswer.refuses(error.clone())
		answered(response) then return SpecAnswer.gives(statedOf(response, arrived: arrived, expected: try vector.expected.at("result") otherwise SpecValue.absent))
	end 'outcome'
end 'sentAnswer'

function limitsOf(given SpecValue) returns HttpClientLimits throws SpecProblem
	var limits = HttpClientLimits.create()
	let options = try given.at("options") otherwise return limits
	if options.has("timeout_ms") 'timed'
		let stated = try options.integerAt("timeout_ms")
		limits.timeoutMs = try stated as HttpExchangeDeadlineMs otherwise throw SpecProblem.argument("timeout_ms", problem: "is no deadline of HttpClientLimits")
	end 'timed'
	return limits
end 'limitsOf'

function redirectsOf(given SpecValue) returns HttpRedirects throws SpecProblem
	let options = try given.at("options") otherwise return HttpRedirects.followed(DefaultRedirectLimit)
	if options.has("follow_redirects") 'policy'
		let follows = try options.flagAt("follow_redirects")
		if not follows then return HttpRedirects.returned
	end 'policy'
	if not options.has("max_redirects") then return HttpRedirects.followed(DefaultRedirectLimit)
	let stated = try options.integerAt("max_redirects")
	let limit = try stated as HttpRedirectLimit otherwise throw SpecProblem.argument("max_redirects", problem: "is no HttpRedirectLimit")
	return HttpRedirects.followed(limit)
end 'redirectsOf'

function repliesOf(entries SpecValues) returns ScriptedReplies throws SpecProblem
	var replies = ScriptedReplies.create(0)
	for entry in entries 'each'
		let hangs = entry.has("fault")
		if hangs and (try entry.textAt("fault")) != "hang" then throw SpecProblem.argument("network", problem: "asks for a fault that the server cannot make")
		var bytes = ""
		if not hangs 'speaks'
			if let raw = try entry.bytesAt("respond") 'raw'
				bytes = String.from(raw)
			end 'raw' else 'made'
				bytes = try replyText(try entry.at("respond"))
			end 'made'
		end 'speaks'
		var delayMs = 0 as ReplyDelayMs
		if entry.has("delay_ms") 'late'
			let stated = try entry.integerAt("delay_ms")
			delayMs = try stated as ReplyDelayMs otherwise throw SpecProblem.argument("network", problem: "asks for a delay past the server's longest")
		end 'late'
		replies.push(ScriptedReply.of(bytes, delayMs: delayMs, hangs: hangs))
	end 'each'
	return replies
end 'repliesOf'

function replyText(respond SpecValue) returns String throws SpecProblem
	let body = try respond.textAt("body") otherwise ""
	let fields = try respond.itemsAt("headers") otherwise SpecValues.create(0)
	var head = "HTTP/1.1 {try respond.integerAt("status")} Scripted\r\n"
	var statesLength = false
	for field in fields 'each'
		let name = try textItem(field, index: 0)
		if name == "content-length" then statesLength = true
		head = "{head}{name}: {try textItem(field, index: 1)}\r\n"
	end 'each'
	if not statesLength then head = "{head}content-length: {body.byteLength()}\r\n"
	return "{head}connection: close\r\n\r\n{body}"
end 'replyText'

function textItem(pair SpecValue, index ElementIndex) returns String throws SpecProblem
	return try textOf(itemAt(pair, index: index))
end 'textItem'

function textOf(value SpecValue) returns String throws SpecProblem
	return try SpecValue.record([SpecField.create("item", value: value.clone())]).textAt("item")
end 'textOf'

function itemAt(value SpecValue, index ElementIndex) returns SpecValue
	match value 'value'
		list(items) then return try items.get(index).clone() otherwise SpecValue.absent
		absent or
		flag or
		number or
		text or
		bytes or
		record then return SpecValue.absent
	end 'value'
end 'itemAt'

function sent(request HttpRequest, limits HttpClientLimits, redirects HttpRedirects, proxy HttpProxy) returns SendOutcome
	let response = try HttpClient.send(request, limits: limits, redirects: redirects, proxy: proxy) otherwise (error) 'failed'
		return SendOutcome.failed(specNameOf(error))
	end 'failed'
	return SendOutcome.answered(response)
end 'sent'

function specNameOf(error HttpError) returns String
	return match error 'error'
		invalidUrl or
		unsupportedScheme gives "InvalidUrl"
		connectFailed or
		sendFailed or
		recvFailed or
		proxyFailed gives "ConnectionFailed"
		invalidResponse gives "InvalidResponse"
		timedOut gives "Timeout"
		tlsFailed gives "TlsError"
		redirectRefused(reason, _) gives redirectNameOf(reason)
		bodyTooLarge gives error.name
	end 'error'
end 'specNameOf'

function redirectNameOf(reason HttpRedirectRefusal) returns String
	return match reason 'reason'
		tooMany gives "TooManyRedirects"
		invalidLocation or
		unsupportedScheme gives "InvalidUrl"
		insecure gives reason.name
	end 'reason'
end 'redirectNameOf'

// What comes of the request where a server follows the script, and the requests that reached it.
function converse(request HttpRequest, replies ScriptedReplies, limits HttpClientLimits, redirects HttpRedirects) returns (SendOutcome, StringArray)
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("a listener on the loopback")
	let port = listener.port()
	let serving = async serve(listener, replies: replies)
	let server = try HttpProxyServer.at("127.0.0.1:{port}") otherwise panic("a proxy's address")
	let outcome = sent(request, limits: limits, redirects: redirects, proxy: HttpProxy.through(server))
	knock(port)
	let arrived = await serving
	try listener.close() otherwise ignore
	return (outcome, arrived)
end 'converse'

// A connection that asks nothing ends the server.
function knock(port NetworkPort)
	var conn = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("the server listens until it is told to end")
	try conn.close() otherwise ignore
end 'knock'

function serve(mutates listener TcpListener, replies ScriptedReplies) returns StringArray
	var arrived = StringArray.create(0)
	while true 'eachConnection'
		var conn = try listener.accept() otherwise panic("the server accepts")
		let request = requestFrom(conn)
		if request.isEmpty() 'knocked'
			try conn.close() otherwise ignore
			return arrived
		end 'knocked'
		if let reply = try replies.get(arrived.count()).clone() 'scripted'
			if reply.delayMs > 0 then sleep(reply.delayMs as Milliseconds)
			if reply.hangs then waitForLeave(conn)
			// A client that has given up leaves nobody to send to.
			if not reply.bytes.isEmpty() then _ = try conn.send(reply.bytes) otherwise 0
		end 'scripted'
		arrived.push(request)
		try conn.close() otherwise ignore
	end 'eachConnection'
end 'serve'

// Says nothing until the client leaves, within a bound: the check also asks a vector without its `timeout_ms`.
function waitForLeave(mutates conn TcpClient)
	try conn.setReadDeadline(LongestHangMs) otherwise panic("an open connection")
	_ = try conn.readSome(RequestBytes) otherwise ByteArray.create(0)
end 'waitForLeave'

// A request's head and the body that its Content-Length states.
function requestFrom(mutates conn TcpClient) returns String
	var request = ""
	while not isWhole(request) 'reads'
		let part = try conn.readSome(RequestBytes) otherwise ByteArray.create(0)
		if part.isEmpty() then break 'reads'
		request = "{request}{String.from(part)}"
	end 'reads'
	return request
end 'requestFrom'

function isWhole(request String) returns bool
	if not request.contains(HeadEnd) then return false
	let length = valueOf(fieldsOf(headLines(request)), name: "content-length")
	return "{bodyOf(request).byteLength()}" == length or length.isEmpty()
end 'isWhole'

function bodyOf(message String) returns String
	var parts = message.split(HeadEnd)
	_ = try parts.remove(0) otherwise panic("a split gives a part")
	return parts.joined(HeadEnd)
end 'bodyOf'

// The value of the field, and no text where the head has none.
function valueOf(fields NamedFields, name String) returns String
	for field in fields 'each'
		if field.name == name then return field.value.clone()
	end 'each'
	return ""
end 'valueOf'

// What the vector states of the answer: a field that it does not state is not compared.
function statedOf(response HttpResponse, arrived StringArray, expected SpecValue) returns SpecValue
	var fields = SpecFields from [SpecField.create("status", value: SpecValue.number("{response.statusCode().number()}"))]
	match response.url() 'final'
		some(final) then fields.push(SpecField.create("url", value: SpecValue.text("{final}")))
		none then panic("a response that came from a server names its URL")
	end 'final'
	fields.push(SpecField.create("redirects", value: SpecValue.number("{try arrived.count() - 1 otherwise 0}")))
	if expected.has("body") then fields.push(SpecField.create("body", value: bytesRecord(response.body())))
	let stated = try expected.itemsAt("sent") otherwise SpecValues.create(0)
	var requests = SpecValues.create(0)
	for (i, request) in arrived.enumerated() 'eachRequest'
		requests.push(arrivedRecord(request, stated: try stated.get(i).clone() otherwise SpecValue.absent))
	end 'eachRequest'
	fields.push(SpecField.create("sent", value: SpecValue.list(requests)))
	return SpecValue.record(fields)
end 'statedOf'

// A request that came to the proxy, whose line names the whole URL, as one that came to the server.
function arrivedRecord(request String, stated SpecValue) returns SpecValue
	let lines = headLines(request)
	let fields = fieldsOf(lines)
	var target = wordOf(lines, at: 1).replace(HttpStart, with: "").split("/")
	_ = try target.remove(0) otherwise panic("a split gives a part")
	var record = SpecFields from [
		SpecField.create("method", value: SpecValue.text(wordOf(lines, at: 0))),
		SpecField.create("url", value: SpecValue.text("{HttpStart}{valueOf(fields, name: "host")}/{target.joined("/")}")),
		SpecField.create("body", value: SpecValue.text(bodyOf(request)))
	]
	if let wanted = try stated.at("headers") 'headers'
		record.push(SpecField.create("headers", value: SpecValue.record(statedFields(wanted, fields: fields))))
	end 'headers'
	if let names = try stated.itemsAt("headers_absent") 'absent'
		record.push(SpecField.create("headers_absent", value: SpecValue.list(absentOf(names, fields: fields))))
	end 'absent'
	return SpecValue.record(record)
end 'arrivedRecord'

// The fields that came of those the vector names.
function statedFields(wanted SpecValue, fields NamedFields) returns SpecFields
	var came = SpecFields.create(0)
	for field in fields 'each'
		if wanted.has(field.name) then came.push(SpecField.create(field.name.clone(), value: SpecValue.text(field.value.clone())))
	end 'each'
	return came
end 'statedFields'

function absentOf(names SpecValues, fields NamedFields) returns SpecValues
	var absent = SpecValues.create(0)
	for name in names 'each'
		let wanted = try textOf(name) otherwise panic("a name of `headers_absent` is a text")
		var came = false
		for field in fields 'eachField'
			if field.name == wanted then came = true
		end 'eachField'
		if not came then absent.push(name.clone())
	end 'each'
	return absent
end 'absentOf'

function checkHttpClient() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/http-client")
	try spec.awaitingText(AwaitingText, path: "specs/awaiting/http-client.jsonl")
	for name in ["BREW", "GE T", "", "GET\r\nHost: evil", "ge:t", "GET/"] 'methods'
		spec.leaveOut(SpecSet.argument("method", value: name.clone()), reason: "HttpMethod names no such method, so the call does not compile")
	end 'methods'
	spec.leaveOut(SpecSet.argument("options.max_redirects", value: "0"), reason: "HttpRedirectLimit starts at 1; HttpRedirects.returned follows none")
	spec.leaveOut(SpecSet.vectors(["parse-020"]), reason: "HttpClient reads past an interim response, and gives none")
	spec.leaveOut(SpecSet.vectors(["net-conn-001"]), reason: "the script's server is a proxy, which cannot refuse the connection to a server behind it")
	let overTls = ["net-tls-001", "net-tls-002", "net-tls-003", "net-tls-004", "net-tls-006", "net-tls-007", "net-tls-008", "net-tls-009", "net-auth-003", "net-auth-004", "net-https-http-001"]
	spec.leaveOut(SpecSet.vectors(overTls), reason: "the script's server speaks no TLS")
	spec.dispute(["build-029"], reason: "the text of a URL names no empty port")
	spec.dispute(["parse-err-023"], reason: "a client reads a minor version past its own as its own (RFC 9110 section 2.5)")
	spec.dispute(["parse-013"], reason: "a response with both Transfer-Encoding and Content-Length has two readings")
	spec.dispute(["parse-err-030", "parse-err-031", "net-invalid-002"], reason: "a client reads a status past 599 as it reads a 5xx (RFC 9110 section 15)")
	spec.dispute(["net-method-301-put"], reason: "a 301 changes no method but POST (RFC 9110 section 15.4.2)")
	spec.dispute(["net-order-002"], reason: "a redirect that could not be followed says why, at the limit too")
	try spec.check(HttpAnswers.create())
end 'checkHttpClient'

function main() returns ExitCode
	try checkHttpClient() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
