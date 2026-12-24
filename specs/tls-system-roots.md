---
feature: tls-system-roots
status: experimental
keywords: [tls, TlsClient, system roots, trust store, HttpClient, service, message]
category: network
---

# The system roots are settled without waiting

## Documentation

A client that trusts the system roots reads them from the operating system the first time a connection needs them, and keeps the result for the rest of the process: a read that failed is kept too, and every later connection that trusts the system roots fails with `trustStoreUnavailable` without reading again. The read is made by the connection that needs it, on its own thread, and no connection waits for another's: connections that start together while nothing is kept each read the source, one result is kept, and a later connection uses it. A message body, which may not wait on another party, can therefore make a TLS connection and an `HttpClient` request.

## Tests

<!-- test: tls-system-roots.the-system-roots-are-read-once-for-every-connection -->
Two connections made with default options, which trust the system roots, read the roots from the operating system once between them: the second connection verifies against the roots the first one loaded, though the file they came from is gone by then. The program runs itself again with `SSL_CERT_FILE` naming a bundle of the case's root and `SSL_CERT_DIR` an empty directory (the variables are read at the first use only, and on macOS and Windows they override the platform), and the child removes the bundle between the connections.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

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
		entropyUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function readFault(error StreamError) returns String
	return match error 'error'
		secure(reason) gives describe(reason)
		failed(reason) gives "failed({reason})"
		timedOut or
		closed or
		outputHeld gives error.name
	end 'error'
end 'readFault'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function trustedServer(identity TlsIdentity) returns TlsServerOptions
	var options = TlsServerOptions.create(identity)
	options.setVerificationTime(1767225600)
	return options
end 'trustedServer'

let rootHex = "3082012f3081d6a003020102020101300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a300f310d300b06035504030c04526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000469fd1970f970c21034e836c954aefc78dffef4a3d72650f1ec5e70559cc0663d0722d3408f27d8be5a08ceb432c37b7049cc8758c88c3d85e4db83aa471b62b7a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022053bac2d2f62299dd459d79bce22d671aeeb6ee3ed03a2f344be8a8392fd47b3e022100d8f59bc3b1ba00dc51028c7f1b8e99d86d4bb4126e22717c32988498c07f64d7"

let leafP256Hex = "3082015930820100a00302010202010a300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a300f310d300b06035504030c046c6561663059301306072a8648ce3d020106082a8648ce3d030107034200040b019cfdb984d032a96907cca9a63888323695b6404a7ddaacc63b5559364f2ca48f2b5d0e1151b6c0b5d17286d9a522cee437c42f410742ebb8493775fc47e9a34d304b300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b0601050507030130160603551d11040f300d820b6578616d706c652e636f6d300a06082a8648ce3d040302034700304402203bc12c6f77062e5eed59186b72a95e9652f4398685b8845ad8112a5085bb7ab602207c9761426fa260535fb0fa49efe2624a1f34e8e04eb43d8f3c72dd072e736197"

let keyP256Hex = "3041020100301306072a8648ce3d020106082a8648ce3d0301070427302502010104200f9999d9198528f9f986f8315fe0c7aaf7b2aef840198d77b859dc4f4a8c4a2b"

function serveTwice(mutates listener TlsListener) returns String
	var report = ""
	for attempt in 1 to 2 'eachAttempt'
		var stream = try listener.accept() otherwise (error) 'refused'
			report = "{report}[accept {attempt}: {describe(error)}]"
			continue
		end 'refused'
		let heardBytes = try stream.readSome(1024) otherwise (error) 'unheard'
			report = "{report}[recv {attempt}: {readFault(error)}]"
			stream.close()
			continue
		end 'unheard'
		let heard = String.from(heardBytes)
		report = "{report}[served {attempt}: {heard}]"
		stream.close()
	end 'eachAttempt'
	return report
end 'serveTwice'

function dial(port NetworkPort) returns String
	var options = TlsClientOptions.create()
	try options.setServerName("example.com") otherwise panic("the case's server name was refused")
	options.setVerificationTime(1767225600)
	var stream = try TlsClient.connect("127.0.0.1", port: port, options: options) otherwise (error) 'refused'
		return "connect: {describe(error)}"
	end 'refused'
	_ = try stream.send("hello") otherwise (error) 'unsent'
		stream.close()
		return "send: {describe(error)}"
	end 'unsent'
	stream.close()
	return "connected"
end 'dial'

function runChild(rootsPath String, directory String) returns String
	let own = try Process.executablePath() otherwise return "no path"
	var configuration = Configuration.create(Executable.path(own), deadline: childRunDeadlineMs)
	configuration.arguments.push("child")
	var variables = EnvMap.create()
	try variables.insert("SSL_CERT_FILE", value: rootsPath.clone()) otherwise ignore
	try variables.insert("SSL_CERT_DIR", value: directory.clone()) otherwise ignore
	configuration.environment = Environment.inheritUpdating(variables.clone())
	let out = try configuration.run() otherwise return "not run"
	return out.stdout.clone()
end 'runChild'

function writeRoots(rootsPath FilePath)
	let bundle = try Pem.encode("CERTIFICATE", data: fromHex(rootHex)) otherwise panic("the root was not encoded")
	try File.writeText(rootsPath, content: bundle) otherwise panic("the roots were not written")
end 'writeRoots'

function childMain(rootsPath FilePath) returns ExitCode
	var listener = try TlsListener.bind("127.0.0.1", port: 0, options: trustedServer(identityOf(leafP256Hex, keyHex: keyP256Hex))) otherwise return 1
	let listenerPort = listener.port()
	let peer = async serveTwice(listener)
	print("first: {dial(listenerPort)}\n")
	try File.delete(rootsPath) otherwise panic("the roots file was not removed")
	print("second: {dial(listenerPort)}\n")
	print("server: {await peer}\n")
	listener.close()
	return 0
end 'childMain'

function main() returns ExitCode
	let rootsPath = (try Directory.currentPath() otherwise panic("no working directory")).join("system-roots-once.pem")
	if CommandLine.args().count() > 1 'child'
		return childMain(rootsPath)
	end 'child'
	let empty = (try Directory.currentPath() otherwise panic("no working directory")).join("system-roots-once-empty")
	try Directory.createAll(empty) otherwise panic("cannot make the directory")
	writeRoots(rootsPath)
	print(runChild(rootsPath.path.clone(), directory: empty.path.clone()))
	try File.delete(rootsPath) otherwise ignore
	try Directory.delete(empty) otherwise ignore
	return 0
end 'main'
```
```stdout
first: connected
second: connected
server: [served 1: hello][served 2: hello]
```
```exitcode
0
```


<!-- test: tls-system-roots.connections-that-start-together-each-settle-the-system-roots-without-waiting -->
<!-- tier: stdlib/net/tls -->
Four concurrent calls to the private `tlsSystemRootsStatus` use a reader that holds each read open until all four have entered it. Each caller must read for itself before any can publish the roots. All four settle, the next lookup skips the reader, and a TLS connection verifies against the kept root.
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
		entropyUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function readFault(error StreamError) returns String
	return match error 'error'
		secure(reason) gives describe(reason)
		failed(reason) gives "failed({reason})"
		timedOut or
		closed or
		outputHeld gives error.name
	end 'error'
end 'readFault'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function trustedServer(identity TlsIdentity) returns TlsServerOptions
	var options = TlsServerOptions.create(identity)
	options.setVerificationTime(1767225600)
	return options
end 'trustedServer'

let rootHex = "3082012f3081d6a003020102020101300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a300f310d300b06035504030c04526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000469fd1970f970c21034e836c954aefc78dffef4a3d72650f1ec5e70559cc0663d0722d3408f27d8be5a08ceb432c37b7049cc8758c88c3d85e4db83aa471b62b7a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022053bac2d2f62299dd459d79bce22d671aeeb6ee3ed03a2f344be8a8392fd47b3e022100d8f59bc3b1ba00dc51028c7f1b8e99d86d4bb4126e22717c32988498c07f64d7"

let leafP256Hex = "3082015930820100a00302010202010a300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a300f310d300b06035504030c046c6561663059301306072a8648ce3d020106082a8648ce3d030107034200040b019cfdb984d032a96907cca9a63888323695b6404a7ddaacc63b5559364f2ca48f2b5d0e1151b6c0b5d17286d9a522cee437c42f410742ebb8493775fc47e9a34d304b300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b0601050507030130160603551d11040f300d820b6578616d706c652e636f6d300a06082a8648ce3d040302034700304402203bc12c6f77062e5eed59186b72a95e9652f4398685b8845ad8112a5085bb7ab602207c9761426fa260535fb0fa49efe2624a1f34e8e04eb43d8f3c72dd072e736197"

let keyP256Hex = "3041020100301306072a8648ce3d020106082a8648ce3d0301070427302502010104200f9999d9198528f9f986f8315fe0c7aaf7b2aef840198d77b859dc4f4a8c4a2b"

typealias ReadCount = int(0 to 4)

service Readers has stopPolicy Drain
	var arrived as ReadCount

	static function create() returns Self
		return Self{arrived: 0}
	end 'create'

	export function arrive(mutates self) returns bool
		self.arrived = try self.arrived + 1 otherwise panic("too many reads")
		return self.arrived == 4
	end 'arrive'
end 'Readers'

function readRoots(mutates bundle ByteArray, readers Readers.handle) returns Count
	let last = try await readers.arrive() otherwise panic("read after the roots settled")
	if last then readers.requestStop()
	await readers.stopped()
	let text = try Pem.encode("CERTIFICATE", data: fromHex(rootHex)) otherwise panic("the root was not encoded")
	tlsAppendCertificates(bundle, text: text)
	return tlsRootsNone
end 'readRoots'

function serveOne(mutates listener TlsListener) returns String
	var stream = try listener.accept() otherwise (error) 'refused'
		return "[accept: {describe(error)}]"
	end 'refused'
	let heardBytes = try stream.readSome(1024) otherwise (error) 'unheard'
		stream.close()
		return "[recv: {readFault(error)}]"
	end 'unheard'
	let heard = String.from(heardBytes)
	stream.close()
	return "[served {heard}]"
end 'serveOne'

function dial(port NetworkPort) returns String
	var options = TlsClientOptions.create()
	try options.setServerName("example.com") otherwise panic("the case's server name was refused")
	options.setVerificationTime(1767225600)
	var stream = try TlsClient.connect("127.0.0.1", port: port, options: options) otherwise (error) 'refused'
		return "connect: {describe(error)}"
	end 'refused'
	_ = try stream.send("hello") otherwise (error) 'unsent'
		stream.close()
		return "send: {describe(error)}"
	end 'unsent'
	stream.close()
	return "connected"
end 'dial'

function settled(readers Readers.handle) returns String
	let status = tlsSystemRootsStatus(function(bundle) gives readRoots(bundle, readers: readers))
	return "settled" if status == tlsRootsLoaded else "failed"
end 'settled'

function main() returns ExitCode
	let readers = spawn Readers.create()
	let first = async settled(readers.handle.clone())
	let second = async settled(readers.handle.clone())
	let third = async settled(readers.handle.clone())
	let fourth = async settled(readers.handle.clone())
	print("settlers: {await first} {await second} {await third} {await fourth}\n")
	let kept = readers.handle
	readers.stop()
	print("cached: {settled(kept)}\n")
	var listener = try TlsListener.bind("127.0.0.1", port: 0, options: trustedServer(identityOf(leafP256Hex, keyHex: keyP256Hex))) otherwise return 1
	let port = listener.port()
	let peer = async serveOne(listener)
	print("client: {dial(port)}\n")
	print("server: {await peer}\n")
	listener.close()
	return 0
end 'main'
```
```stdout
settlers: settled settled settled settled
cached: settled
client: connected
server: [served hello]
```
```exitcode
0
```

<!-- test: tls-system-roots.a-failed-read-of-the-system-roots-is-kept -->
A roots bundle that cannot be read fails the connection that asked with `trustStoreUnavailable`, and the failure is kept: the next connection fails the same way though the bundle is there by then. The program runs itself again with `SSL_CERT_FILE` naming a file that is not there and `SSL_CERT_DIR` an empty directory, and the child writes the bundle between the connections.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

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
		entropyUnavailable or
		invalidConfiguration or
		invalidCertificate or
		invalidPrivateKey or
		invalidPem gives error.name
	end 'error'
end 'describe'

function identityOf(chainHex String, keyHex String) returns TlsIdentity
	return try TlsIdentity.fromDer(ByteArrays from [fromHex(chainHex)], key: fromHex(keyHex)) otherwise panic("the case's identity was refused")
end 'identityOf'

function trustedServer(identity TlsIdentity) returns TlsServerOptions
	var options = TlsServerOptions.create(identity)
	options.setVerificationTime(1767225600)
	return options
end 'trustedServer'

let rootHex = "3082012f3081d6a003020102020101300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a300f310d300b06035504030c04526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000469fd1970f970c21034e836c954aefc78dffef4a3d72650f1ec5e70559cc0663d0722d3408f27d8be5a08ceb432c37b7049cc8758c88c3d85e4db83aa471b62b7a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022053bac2d2f62299dd459d79bce22d671aeeb6ee3ed03a2f344be8a8392fd47b3e022100d8f59bc3b1ba00dc51028c7f1b8e99d86d4bb4126e22717c32988498c07f64d7"

let leafP256Hex = "3082015930820100a00302010202010a300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a300f310d300b06035504030c046c6561663059301306072a8648ce3d020106082a8648ce3d030107034200040b019cfdb984d032a96907cca9a63888323695b6404a7ddaacc63b5559364f2ca48f2b5d0e1151b6c0b5d17286d9a522cee437c42f410742ebb8493775fc47e9a34d304b300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b0601050507030130160603551d11040f300d820b6578616d706c652e636f6d300a06082a8648ce3d040302034700304402203bc12c6f77062e5eed59186b72a95e9652f4398685b8845ad8112a5085bb7ab602207c9761426fa260535fb0fa49efe2624a1f34e8e04eb43d8f3c72dd072e736197"

let keyP256Hex = "3041020100301306072a8648ce3d020106082a8648ce3d0301070427302502010104200f9999d9198528f9f986f8315fe0c7aaf7b2aef840198d77b859dc4f4a8c4a2b"

function dial(port NetworkPort) returns String
	var options = TlsClientOptions.create()
	try options.setServerName("example.com") otherwise panic("the case's server name was refused")
	options.setVerificationTime(1767225600)
	var stream = try TlsClient.connect("127.0.0.1", port: port, options: options) otherwise (error) 'refused'
		return "connect: {describe(error)}"
	end 'refused'
	_ = try stream.send("hello") otherwise (error) 'unsent'
		stream.close()
		return "send: {describe(error)}"
	end 'unsent'
	stream.close()
	return "connected"
end 'dial'

function runChild(rootsPath String, directory String) returns String
	let own = try Process.executablePath() otherwise return "no path"
	var configuration = Configuration.create(Executable.path(own), deadline: childRunDeadlineMs)
	configuration.arguments.push("child")
	var variables = EnvMap.create()
	try variables.insert("SSL_CERT_FILE", value: rootsPath.clone()) otherwise ignore
	try variables.insert("SSL_CERT_DIR", value: directory.clone()) otherwise ignore
	configuration.environment = Environment.inheritUpdating(variables.clone())
	let out = try configuration.run() otherwise return "not run"
	return out.stdout.clone()
end 'runChild'

function writeRoots(rootsPath FilePath)
	let bundle = try Pem.encode("CERTIFICATE", data: fromHex(rootHex)) otherwise panic("the root was not encoded")
	try File.writeText(rootsPath, content: bundle) otherwise panic("the roots were not written")
end 'writeRoots'

function childMain(rootsPath FilePath) returns ExitCode
	var listener = try TlsListener.bind("127.0.0.1", port: 0, options: trustedServer(identityOf(leafP256Hex, keyHex: keyP256Hex))) otherwise return 1
	let listenerPort = listener.port()
	print("first: {dial(listenerPort)}\n")
	writeRoots(rootsPath)
	print("second: {dial(listenerPort)}\n")
	listener.close()
	return 0
end 'childMain'

function main() returns ExitCode
	let rootsPath = (try Directory.currentPath() otherwise panic("no working directory")).join("system-roots-kept.pem")
	if CommandLine.args().count() > 1 'child'
		return childMain(rootsPath)
	end 'child'
	let empty = (try Directory.currentPath() otherwise panic("no working directory")).join("system-roots-kept-empty")
	try Directory.createAll(empty) otherwise panic("cannot make the directory")
	print(runChild(rootsPath.path.clone(), directory: empty.path.clone()))
	try File.delete(rootsPath) otherwise ignore
	try Directory.delete(empty) otherwise ignore
	return 0
end 'main'
```
```stdout
first: connect: trustStoreUnavailable
second: connect: trustStoreUnavailable
```
```exitcode
0
```

