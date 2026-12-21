---
feature: tcp-client
status: experimental
keywords: tcp, network, socket, client, connect
category: system
---
# TcpClient

## Documentation

TCP client networking over a socket that exactly one owner closes.

**Types:**
- `TcpClient` — TCP client connection, a linear value that only its `close()` ends
- `NetworkError` — Error enum for network operations
- `NetworkPort` — Typed range for port numbers (0 to 65535; `0` is what `TcpListener.bind` asks for when it wants an ephemeral port)

**NetworkError cases:**
- `resolveFailed` — DNS resolution failed
- `connectFailed` — TCP connection failed
- `sendFailed` — Send operation failed
- `connectionClosed` — Remote peer closed the connection

**API:**

```text
// Connect to a TCP server
var client = try TcpClient.connect("hostname", port: 4242)

// Send a string
let bytesSent = try client.send("Hello\n")

// Receive up to 1024 bytes; an empty answer is the end of the connection
let response = String.from(try client.readSome(1024))

// Close it: every path ends the connection once
try client.close() otherwise ignore
```

**Closing:** `TcpClient` wraps a `__ManagedSocket` builtin type, a linear value with no copy and no drop: nothing closes it but `close()`, which throws `NetworkError` where the system's close reports an error, and a path that leaves it open is refused at compile time (E3919).

## Tests

<!-- test: tcp-client.echo -->
<!-- network: live -->
```maxon
function runEcho() returns ExitCode throws NetworkError
	var client = try TcpClient.connect("tcpbin.com", port: 4242)
	let msg = "Hello Maxon\n"
	_ = try client.send(msg) otherwise (socketFailure) 'failedExit1'
		try client.close() otherwise ignore
		throw socketFailure
	end 'failedExit1'
	let response = try client.readSome(1024) otherwise 'clientEnded'
		try client.close() otherwise ignore
		return 1
	end 'clientEnded'
	print(String.from(response))
	try client.close() otherwise ignore
	return 0
end 'runEcho'

function main() returns ExitCode
	let result = try runEcho() otherwise 1
	return result
end 'main'
```
```exitcode
0
```
```stdout
Hello Maxon
```

<!-- test: tcp-client.connect-error -->
A connect to a port nothing listens on is `connectFailed`. The dial is to port 1 of the loopback address, which is refused
without a live host: a port a listener let go is free to any program running beside the case, which may answer the dial, but
port 1 is below the range of ports every system hands out. The `default` arm says *unreachable*, and in a function declaring
no `throws` it says so with `panic`, since `main` has no error channel.
```maxon
function main() returns ExitCode
	if let client = try TcpClient.connect("127.0.0.1", port: 1) 'ok'
		try client.close() otherwise ignore
		return 1
	end 'ok' else (e) 'err'
		match e 'check'
			connectFailed then return 0
			default panic("unreachable: TcpClient.connect reports only resolveFailed or connectFailed")
		end 'check'
	end 'err'
end 'main'
```
```exitcode
0
```

<!-- test: tcp-client.resolve-error -->
⚠ The `default` arm says *unreachable*, and in a function declaring no `throws` it has to say so with
`panic` rather than `throws`: `main` has no error channel, so a `default throws` here is silently discarded —
and with a payload-carrying error it leaks the box (`exit 101`). E3059 refuses it.
```maxon
function main() returns ExitCode
	if let client = try TcpClient.connect("this.host.does.not.exist.invalid", port: 1) 'ok'
		try client.close() otherwise ignore
		return 1
	end 'ok' else (e) 'err'
		match e 'check'
			resolveFailed then return 0
			default panic("unreachable: TcpClient.connect reports only resolveFailed or connectFailed")
		end 'check'
	end 'err'
end 'main'
```
```exitcode
0
```

<!-- test: tcp-client.a-host-holding-a-nul-resolves-to-nothing-not-its-prefix -->
A host holding a NUL names no host on any lane: the connect fails to resolve rather than reaching the host
the bytes before the NUL name, or the local machine an empty name means to some resolvers. The listener
the prefix names is live, so a connect that reached it would answer `connected`.
```maxon
function main() returns ExitCode
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 2
	if let client = try TcpClient.connect("127.0.0.1\0junk", port: listener.port()) 'ok'
		print("connected\n")
		try client.close() otherwise ignore
	end 'ok' else (e) 'err'
		print("refused {e.name}\n")
	end 'err'
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
refused resolveFailed
```
```exitcode
0
```

<!-- test: tcp-client.a-listener-host-holding-a-nul-resolves-to-nothing-not-its-prefix -->
A listener's host holding a NUL names no address on any lane: the bind fails to resolve rather than binding
the address the bytes before the NUL name, or every local address an empty name means to some resolvers.
```maxon
function main() returns ExitCode
	if let listener = try TcpListener.bind("127.0.0.1\0junk", port: 0) 'ok'
		print("bound {listener.port() > 0}\n")
		try listener.close() otherwise ignore
	end 'ok' else (e) 'err'
		print("refused {e.name}\n")
	end 'err'
	return 0
end 'main'
```
```stdout
refused resolveFailed
```
```exitcode
0
```

<!-- test: tcp-client.an-ipv6-literal-binds-connects-and-echoes-in-every-spelling -->
<!-- procs: 1 -->
<!-- host: ipv6 -->
A bare IPv6 literal is an address, not a name: `TcpListener.bind` and `TcpClient.connect` take it as `::1` and talk
over an `AF_INET6` socket, whatever way the address is written. Every spelling below is the loopback address, so
each client reaches the one listener and its echo comes back; `port()` reads the kernel's choice back off the
IPv6 socket.
```maxon
let RequestBytes = 64

function echoOnce(mutates listener TcpListener) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	let socketValue1 = try conn.readSome(RequestBytes) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "recv-failed"
	end 'connEnded'
	let heard = String.from(socketValue1)
	_ = try conn.send(heard) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'connEnded'
	try conn.close() otherwise ignore
	return heard
end 'echoOnce'

function reach(spelling String, port NetworkPort, mutates listener TcpListener) returns String
	let peer = async echoOnce(listener)
	var client = try TcpClient.connect(spelling, port: port) otherwise (e) 'refused'
		peer.cancel()
		return "refused {e.name}"
	end 'refused'
	_ = try client.send("ping") otherwise 'cancelled17'
		peer.cancel()
		try client.close() otherwise ignore
		return "send-failed"
	end 'cancelled17'
	let answer = try client.readSome(RequestBytes) otherwise 'cancelled18'
		peer.cancel()
		try client.close() otherwise ignore
		return "recv-failed"
	end 'cancelled18'
	let heard = await peer
	try client.close() otherwise ignore
	return "{String.from(answer)}/{heard}"
end 'reach'

function main() returns ExitCode
	var listener = try TcpListener.bind("::1", port: 0) otherwise return 1
	let port = listener.port()
	let spellings = ["::1", "0:0:0:0:0:0:0:1", "0::1", "0:0:0:0:0:0::1", "0000:0000:0000:0000:0000:0000:0000:0001", "::0.0.0.1", "0:0:0:0:0:0:0.0.0.1", "0:0:0:0:0::0.0.0.1"]
	for spelling in spellings 'eachSpelling'
		print("{spelling} -> {reach(spelling, port: port, listener: listener)}\n")
	end 'eachSpelling'
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
::1 -> ping/ping
0:0:0:0:0:0:0:1 -> ping/ping
0::1 -> ping/ping
0:0:0:0:0:0::1 -> ping/ping
0000:0000:0000:0000:0000:0000:0000:0001 -> ping/ping
::0.0.0.1 -> ping/ping
0:0:0:0:0:0:0.0.0.1 -> ping/ping
0:0:0:0:0::0.0.0.1 -> ping/ping
```
```exitcode
0
```

<!-- test: tcp-client.an-ipv6-literal-is-read-to-the-address-grammar -->
A host holding a colon is an IPv6 literal or nothing: a spelling outside the grammar fails to resolve without ever
being handed to a name resolver, and a well-formed one that no local interface owns is a bind failure, so the two
verdicts tell a rejected spelling from an accepted one. The accepted spellings mix hex case, drop leading zeros,
compress at either end and embed a dotted quad; the rejected ones are two `::`, a short or long group list, a group
over four digits or holding a sign, a prefix or an underscore, a stray single colon, a bad or misplaced dotted quad, a zone, brackets and a name.
```maxon
function verdict(host String) returns String
	if let listener = try TcpListener.bind(host, port: 0) 'bound'
		let socketResult = "bound {listener.port() > 0}"
		try listener.close() otherwise ignore
		return socketResult
	end 'bound' else (e) 'refused'
		return e.name
	end 'refused'
end 'verdict'

function main() returns ExitCode
	let spellings = ["2001:DB8:abcd:EF01::1", "2001:db8:0:0:0:0:0:1", "2001:db8::1.2.3.4", "1:2:3:4:5:6:7::", "::1:2:3:4:5:6:7", "1:2:3:4:5:6:1.2.3.4", "::1::", "1:2:3:4:5:6:7", "1:2:3:4:5:6:7:8:9", "1:2:3:4:5:6:7::8", ":1", "1:", "::1:", ":::", "12345::1", "::g", "1::2::3", "::1.2.3", "::1.2.3.4.5", "::1.2.3.256", "1.2.3.4::", "1:2:3:4:5:6:1.2.3.4:5", "::1%eth0", "[::1]", "host:80", "::-0", "::-1", "::+1", "::0x1", "::1_0", "::-0.1.2.3"]
	for spelling in spellings 'eachSpelling'
		print("{spelling} -> {verdict(spelling)}\n")
	end 'eachSpelling'
	return 0
end 'main'
```
```stdout
2001:DB8:abcd:EF01::1 -> bindFailed
2001:db8:0:0:0:0:0:1 -> bindFailed
2001:db8::1.2.3.4 -> bindFailed
1:2:3:4:5:6:7:: -> bindFailed
::1:2:3:4:5:6:7 -> bindFailed
1:2:3:4:5:6:1.2.3.4 -> bindFailed
::1:: -> resolveFailed
1:2:3:4:5:6:7 -> resolveFailed
1:2:3:4:5:6:7:8:9 -> resolveFailed
1:2:3:4:5:6:7::8 -> resolveFailed
:1 -> resolveFailed
1: -> resolveFailed
::1: -> resolveFailed
::: -> resolveFailed
12345::1 -> resolveFailed
::g -> resolveFailed
1::2::3 -> resolveFailed
::1.2.3 -> resolveFailed
::1.2.3.4.5 -> resolveFailed
::1.2.3.256 -> resolveFailed
1.2.3.4:: -> resolveFailed
1:2:3:4:5:6:1.2.3.4:5 -> resolveFailed
::1%eth0 -> resolveFailed
[::1] -> resolveFailed
host:80 -> resolveFailed
::-0 -> resolveFailed
::-1 -> resolveFailed
::+1 -> resolveFailed
::0x1 -> resolveFailed
::1_0 -> resolveFailed
::-0.1.2.3 -> resolveFailed
```
```exitcode
0
```

<!-- test: tcp-client.a-non-ascii-host-name-resolves-through-its-unicode-form -->
<!-- network: live -->
<!-- unsupported-targets: x64-linux, arm64-linux, arm64-macos -->
A host name holding non-ASCII characters reaches the Windows resolver as the characters it spells, so
`münchen.de` resolves as its IDNA form `xn--mnchen-3ya.de` does; the ASCII form is the control that proves
the network answers. The other lanes pass the name's bytes to the resolver unchanged and no POSIX resolver
applies IDNA, so the case is about the Windows code-page boundary.
```maxon
let ConnectDeadlineMs = 10000 as SocketDeadlineMs

function report(label String, host String)
	if let client = try TcpClient.connect(host, port: 80, deadlineMs: ConnectDeadlineMs) 'ok'
		try client.close() otherwise ignore
		print("{label}: connected\n")
	end 'ok' else (e) 'err'
		print("{label}: refused {e.name}\n")
	end 'err'
end 'report'

function main() returns ExitCode
	report("ascii form", host: "xn--mnchen-3ya.de")
	report("unicode form", host: "münchen.de")
	return 0
end 'main'
```
```stdout
ascii form: connected
unicode form: connected
```
```exitcode
0
```
