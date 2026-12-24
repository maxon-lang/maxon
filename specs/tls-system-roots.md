---
feature: tls-system-roots
status: experimental
keywords: [tls, TlsClient, system roots, trust store, HttpClient, service, message]
category: network
---

# The system roots are loaded once a process

## Documentation

A client that trusts the system roots reads them from the operating system the first time a connection needs them, and keeps the result for the rest of the process: a read that failed is kept too, and every later connection that trusts the system roots fails with `trustStoreUnavailable` without reading again. The roots are read once a process: the connection that first needs them reads them, and a connection that needs them while it reads waits for it and uses what it keeps. The wait is for that read of local files alone, so a message body, which may not wait on another party, can make a TLS connection and an `HttpClient` request. A connection whose coroutine is cancelled while it reads keeps nothing and fails with `trustStoreUnavailable`, and the next one to need the roots reads them. In a directory of certificates, a link to a name in that same directory is left out, since the file is read by its own name.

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


<!-- test: tls-system-roots.connections-that-start-together-read-the-system-roots-once -->
<!-- tier: stdlib/net/tls -->
Four concurrent calls of the private `tlsSystemRootsStatus` use a reader that holds its read until the other three wait for it. One read is made and all four are settled by it, the next lookup skips the reader, and a TLS connection verifies against the kept root.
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
	var reads as ReadCount

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function arrive(mutates self) returns ReadCount
		self.reads = try self.reads + 1 otherwise panic("too many reads")
		return self.reads
	end 'arrive'

	export function count() returns ReadCount
		return self.reads
	end 'count'
end 'Readers'

// Holds the claim until the other three calls wait for it.
function readRoots(mutates bundle ByteArray, readers Readers.handle) returns Count
	let reads = try await readers.arrive() otherwise panic("the read was not counted")
	if reads != 1 then panic("the system roots were read a second time")
	while __Builtins.systemRootsWaiters() < 3 'held'
		Scheduler.yield()
	end 'held'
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

function statusName(status Count) returns String
	if status == tlsRootsLoaded then return "loaded"
	if status == tlsRootsUnloaded then return "unloaded"
	if status == tlsRootsNone then return "none"
	if status == tlsRootsUnreadable then return "unreadable"
	return "platform"
end 'statusName'

function settled(readers Readers.handle) returns String
	let status = tlsSystemRootsStatus(function(bundle) gives readRoots(bundle, readers: readers))
	return statusName(status)
end 'settled'

function main() returns ExitCode
	let readers = spawn Readers.create()
	let first = async settled(readers.handle.clone())
	let second = async settled(readers.handle.clone())
	let third = async settled(readers.handle.clone())
	let fourth = async settled(readers.handle.clone())
	print("settlers: {await first} {await second} {await third} {await fourth}\n")
	print("cached: {settled(readers.handle.clone())}\n")
	print("reads: {try await readers.count() otherwise panic("the reads were not counted")}\n")
	readers.stop()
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
settlers: loaded loaded loaded loaded
cached: loaded
reads: 1
client: connected
server: [served hello]
```
```exitcode
0
```

<!-- test: tls-system-roots.a-failed-read-that-others-wait-for-fails-them-all -->
<!-- tier: stdlib/net/tls -->
The read that three calls wait for finds nothing and cannot read a file: all four are given that failure, and no second read is made.
```maxon
typealias ReadCount = int(0 to 4)

service Readers has stopPolicy Drain
	var reads as ReadCount

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function arrive(mutates self) returns ReadCount
		self.reads = try self.reads + 1 otherwise panic("too many reads")
		return self.reads
	end 'arrive'

	export function count() returns ReadCount
		return self.reads
	end 'count'
end 'Readers'

function readRoots(mutates bundle ByteArray, readers Readers.handle) returns Count
	let reads = try await readers.arrive() otherwise panic("the read was not counted")
	if reads != 1 then panic("the system roots were read a second time")
	while __Builtins.systemRootsWaiters() < 3 'held'
		Scheduler.yield()
	end 'held'
	bundle.clear()
	return tlsRootsUnreadable
end 'readRoots'

function statusName(status Count) returns String
	if status == tlsRootsLoaded then return "loaded"
	if status == tlsRootsUnloaded then return "unloaded"
	if status == tlsRootsNone then return "none"
	if status == tlsRootsUnreadable then return "unreadable"
	return "platform"
end 'statusName'

function settled(readers Readers.handle) returns String
	let status = tlsSystemRootsStatus(function(bundle) gives readRoots(bundle, readers: readers))
	return statusName(status)
end 'settled'

function main() returns ExitCode
	let readers = spawn Readers.create()
	let first = async settled(readers.handle.clone())
	let second = async settled(readers.handle.clone())
	let third = async settled(readers.handle.clone())
	let fourth = async settled(readers.handle.clone())
	print("settlers: {await first} {await second} {await third} {await fourth}\n")
	print("cached: {settled(readers.handle.clone())}\n")
	print("reads: {try await readers.count() otherwise panic("the reads were not counted")}\n")
	readers.stop()
	return 0
end 'main'
```
```stdout
settlers: unreadable unreadable unreadable unreadable
cached: unreadable
reads: 1
```
```exitcode
0
```

<!-- test: tls-system-roots.a-cancelled-read-keeps-nothing-and-the-next-waiter-reads -->
<!-- tier: stdlib/net/tls -->
The first call's promise is cancelled while its read is held and three calls wait for it. It keeps nothing and is given no roots, the next waiter reads them, and everyone after it is settled by that read.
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

let rootHex = "3082012f3081d6a003020102020101300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a300f310d300b06035504030c04526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000469fd1970f970c21034e836c954aefc78dffef4a3d72650f1ec5e70559cc0663d0722d3408f27d8be5a08ceb432c37b7049cc8758c88c3d85e4db83aa471b62b7a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022053bac2d2f62299dd459d79bce22d671aeeb6ee3ed03a2f344be8a8392fd47b3e022100d8f59bc3b1ba00dc51028c7f1b8e99d86d4bb4126e22717c32988498c07f64d7"

typealias ReadCount = int(0 to 4)

service Readers has stopPolicy Drain
	var reads as ReadCount

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function arrive(mutates self) returns ReadCount
		self.reads = try self.reads + 1 otherwise panic("too many reads")
		return self.reads
	end 'arrive'

	export function count() returns ReadCount
		return self.reads
	end 'count'
end 'Readers'

// Far longer than the case runs: the cancel ends the first read's sleep.
let heldReadMs = 60000

function readRoots(mutates bundle ByteArray, readers Readers.handle) returns Count
	let reads = try await readers.arrive() otherwise panic("the read was not counted")
	if reads == 1 'held'
		sleep(heldReadMs)
		if not __Builtins.coroutineCancelled() then panic("the held read was not cancelled")
	end 'held'
	let text = try Pem.encode("CERTIFICATE", data: fromHex(rootHex)) otherwise panic("the root was not encoded")
	tlsAppendCertificates(bundle, text: text)
	return tlsRootsNone
end 'readRoots'

function statusName(status Count) returns String
	if status == tlsRootsLoaded then return "loaded"
	if status == tlsRootsUnloaded then return "unloaded"
	if status == tlsRootsNone then return "none"
	if status == tlsRootsUnreadable then return "unreadable"
	return "platform"
end 'statusName'

function settled(readers Readers.handle) returns String
	let status = tlsSystemRootsStatus(function(bundle) gives readRoots(bundle, readers: readers))
	return statusName(status)
end 'settled'

function main() returns ExitCode
	let readers = spawn Readers.create()
	let first = async settled(readers.handle.clone())
	let second = async settled(readers.handle.clone())
	let third = async settled(readers.handle.clone())
	let fourth = async settled(readers.handle.clone())
	while __Builtins.systemRootsWaiters() < 3 'untilAllWait'
		Scheduler.yield()
	end 'untilAllWait'
	first.requestCancel()
	print("settlers: {await first} {await second} {await third} {await fourth}\n")
	print("cached: {settled(readers.handle.clone())}\n")
	print("reads: {try await readers.count() otherwise panic("the reads were not counted")}\n")
	readers.stop()
	return 0
end 'main'
```
```stdout
settlers: unloaded loaded loaded loaded
cached: loaded
reads: 2
```
```exitcode
0
```

<!-- test: tls-system-roots.a-cancelled-waiter-is-given-the-kept-status -->
<!-- tier: stdlib/net/tls -->
A call whose promise is cancelled while it waits for another's read waits on, and is given what that read kept.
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

let rootHex = "3082012f3081d6a003020102020101300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a300f310d300b06035504030c04526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000469fd1970f970c21034e836c954aefc78dffef4a3d72650f1ec5e70559cc0663d0722d3408f27d8be5a08ceb432c37b7049cc8758c88c3d85e4db83aa471b62b7a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022053bac2d2f62299dd459d79bce22d671aeeb6ee3ed03a2f344be8a8392fd47b3e022100d8f59bc3b1ba00dc51028c7f1b8e99d86d4bb4126e22717c32988498c07f64d7"

typealias ReadCount = int(0 to 4)

service Readers has stopPolicy Drain
	var reads as ReadCount

	static function create() returns Self
		return Self{reads: 0}
	end 'create'

	export function arrive(mutates self) returns ReadCount
		self.reads = try self.reads + 1 otherwise panic("too many reads")
		return self.reads
	end 'arrive'

	export function count() returns ReadCount
		return self.reads
	end 'count'
end 'Readers'

// Holds the claim until the service is stopped, which `main` does once it has cancelled a waiter.
function readRoots(mutates bundle ByteArray, readers Readers.handle) returns Count
	let reads = try await readers.arrive() otherwise panic("the read was not counted")
	if reads != 1 then panic("the system roots were read a second time")
	await readers.stopped()
	let text = try Pem.encode("CERTIFICATE", data: fromHex(rootHex)) otherwise panic("the root was not encoded")
	tlsAppendCertificates(bundle, text: text)
	return tlsRootsNone
end 'readRoots'

function statusName(status Count) returns String
	if status == tlsRootsLoaded then return "loaded"
	if status == tlsRootsUnloaded then return "unloaded"
	if status == tlsRootsNone then return "none"
	if status == tlsRootsUnreadable then return "unreadable"
	return "platform"
end 'statusName'

function settled(readers Readers.handle) returns String
	let status = tlsSystemRootsStatus(function(bundle) gives readRoots(bundle, readers: readers))
	return "{statusName(status)}, cancelled" if __Builtins.coroutineCancelled() else statusName(status)
end 'settled'

function main() returns ExitCode
	let readers = spawn Readers.create()
	let first = async settled(readers.handle.clone())
	let second = async settled(readers.handle.clone())
	let third = async settled(readers.handle.clone())
	let fourth = async settled(readers.handle.clone())
	while __Builtins.systemRootsWaiters() < 3 'untilAllWait'
		Scheduler.yield()
	end 'untilAllWait'
	second.requestCancel()
	let kept = readers.handle
	readers.stop()
	print("settlers: {await first}; {await second}; {await third}; {await fourth}\n")
	print("cached: {settled(kept)}\n")
	return 0
end 'main'
```
```stdout
settlers: loaded; loaded, cancelled; loaded; loaded
cached: loaded
```
```exitcode
0
```

<!-- test: tls-system-roots.a-read-that-asks-for-the-system-roots-is-fatal -->
<!-- tier: stdlib/net/tls -->
A reader that settles the system roots inside its own read would wait for itself: it ends the program with a fatal error.
```maxon
function readAgain(mutates bundle ByteArray) returns Count
	bundle.clear()
	return tlsSystemRootsStatus(readAgain)
end 'readAgain'

function main() returns ExitCode
	print("claiming\n")
	print("claimed: {tlsSystemRootsStatus(readAgain)}\n")
	return 0
end 'main'
```
```stdout
claiming
```
```stderr
fatal error: the system's roots were claimed again by the green thread that loads them
```
```exitcode
2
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

<!-- test: tls-system-roots.a-link-within-a-directory-of-certificates-is-not-read -->
<!-- tier: stdlib/net/tls -->
<!-- unsupported-targets: x64-windows, wasm32-wasi -->
Of the entries of an `SSL_CERT_DIR`, a certificate's file and a link that leads out of the directory are read, and a link to a name in the same directory is left out, as in Go's `root_test.go`. The program runs itself again with `SSL_CERT_DIR` naming the directory and `SSL_CERT_FILE` a file that is not there.
```maxon
let toolDeadlineMs = 60000 as WaitDeadlineMs

let derLengthBytes = 8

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

let rootHex = "3082012f3081d6a003020102020101300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3234303130313030303030305a170d3334303130313030303030305a300f310d300b06035504030c04526f6f743059301306072a8648ce3d020106082a8648ce3d0301070342000469fd1970f970c21034e836c954aefc78dffef4a3d72650f1ec5e70559cc0663d0722d3408f27d8be5a08ceb432c37b7049cc8758c88c3d85e4db83aa471b62b7a3233021300f0603551d130101ff040530030101ff300e0603551d0f0101ff040403020106300a06082a8648ce3d0403020348003045022053bac2d2f62299dd459d79bce22d671aeeb6ee3ed03a2f344be8a8392fd47b3e022100d8f59bc3b1ba00dc51028c7f1b8e99d86d4bb4126e22717c32988498c07f64d7"

let leafP256Hex = "3082015930820100a00302010202010a300a06082a8648ce3d040302300f310d300b06035504030c04526f6f74301e170d3235303630313030303030305a170d3236303630313030303030305a300f310d300b06035504030c046c6561663059301306072a8648ce3d020106082a8648ce3d030107034200040b019cfdb984d032a96907cca9a63888323695b6404a7ddaacc63b5559364f2ca48f2b5d0e1151b6c0b5d17286d9a522cee437c42f410742ebb8493775fc47e9a34d304b300c0603551d130101ff04023000300e0603551d0f0101ff04040302078030130603551d25040c300a06082b0601050507030130160603551d11040f300d820b6578616d706c652e636f6d300a06082a8648ce3d040302034700304402203bc12c6f77062e5eed59186b72a95e9652f4398685b8845ad8112a5085bb7ab602207c9761426fa260535fb0fa49efe2624a1f34e8e04eb43d8f3c72dd072e736197"

function linkAt(link FilePath, target String)
	var arguments = StringArray.create(0)
	arguments.push("-s")
	arguments.push(target.clone())
	arguments.push(link.path.clone())
	let ran = try Subprocess.run(Executable.name("ln"), arguments: arguments, deadline: toolDeadlineMs) otherwise panic("ln was not run")
	if not ran.succeeded() then panic("the link was not made")
end 'linkAt'

function writeCertificate(path FilePath, der ByteArray)
	let text = try Pem.encode("CERTIFICATE", data: der) otherwise panic("a certificate was not encoded")
	try File.writeText(path, content: text) otherwise panic("a certificate was not written")
end 'writeCertificate'

function childMain()
	var bundle = ByteArray.create(0)
	_ = tlsReadSystemRoots(bundle)
	var inDirectory = 0 as Count
	var outside = 0 as Count
	var at = 0 as ElementIndex
	while at < bundle.count() 'eachCertificate'
		let size = (try bundle.readWord64(at as Count) otherwise panic("a length is not whole")) as Count
		let start = at + derLengthBytes
		at = try start + size otherwise panic("out of range")
		let der = try bundle.slice(start, endIndex: at).toArray() otherwise panic("a certificate is not whole")
		if der == fromHex(rootHex) then inDirectory = try inDirectory + 1 otherwise panic("out of range")
		if der == fromHex(leafP256Hex) then outside = try outside + 1 otherwise panic("out of range")
	end 'eachCertificate'
	print("the directory's file {inDirectory}, the file a link leads out to {outside}\n")
end 'childMain'

function runChild(base FilePath)
	let own = try Process.executablePath() otherwise panic("no path")
	var configuration = Configuration.create(Executable.path(own), deadline: toolDeadlineMs)
	configuration.arguments.push("child")
	var variables = EnvMap.create()
	try variables.insert("SSL_CERT_FILE", value: base.join("missing.pem").path.clone()) otherwise ignore
	try variables.insert("SSL_CERT_DIR", value: base.join("certs").path.clone()) otherwise ignore
	configuration.environment = Environment.inheritUpdating(variables.clone())
	let out = try configuration.run() otherwise panic("the child was not run")
	print(out.stdout)
end 'runChild'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'child'
		childMain()
		return 0
	end 'child'
	let base = try Directory.createTemporary("system-roots-links-*") otherwise return 1
	let certs = base.join("certs")
	let elsewhere = base.join("elsewhere")
	try Directory.createAll(certs) otherwise return 2
	try Directory.createAll(elsewhere) otherwise return 3
	writeCertificate(certs.join("file.pem"), der: fromHex(rootHex))
	writeCertificate(elsewhere.join("other.pem"), der: fromHex(leafP256Hex))
	linkAt(certs.join("inside.pem"), target: "file.pem")
	linkAt(certs.join("outside.pem"), target: "../elsewhere/other.pem")
	runChild(base)
	if not Directory.removeTree(base).isEmpty() then return 4
	return 0
end 'main'
```
```stdout
the directory's file 1, the file a link leads out to 1
```
```exitcode
0
```
