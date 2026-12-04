---
feature: async-tcp
status: experimental
keywords: [async, await, tcp, network, concurrency]
category: concurrency
---

# Async TCP Networking

## Documentation

Network I/O operations (`TcpClient.connect`, `send`, `readSome`, `close`) are non-blocking when called from green threads. The descriptor itself is non-blocking and registered with the scheduler's network poller, so a call that cannot finish at once PARKS its green thread on that descriptor and hands the processor back; the poller readies it when the descriptor becomes readable or writable. A green thread waiting for a peer therefore holds no machine at all. (`specs/netpoll-socket.md` is that mechanism's own oracle.)

This enables `async`/`await` with TCP networking:

```text
function echo() returns ExitCode throws NetworkError
  let client = try TcpClient.connect("host", port: 4242)
  _ = try client.send("Hello\n")
  let response = try client.readSome(1024) otherwise return 1
  print(String.from(response))
  return 0
end 'echo'

function main() returns ExitCode
  var p = async echo()
  let result = try await p otherwise 1
  return result
end 'main'
```

## Tests

<!-- test: async-tcp.connect-error -->
<!-- skip: language difference: minimaxon has no TEST-NET-1 short-circuit: a connect to 192.0.2.1 dials as Go's does and the OS's timeout applies, where maxon's runtime refuses the address without dialling (README, Where it differs from Maxon) -->
```maxon
function tryConnect() returns ExitCode throws NetworkError
	var discardedSocket = try TcpClient.connect("192.0.2.1", port: 1)
	try discardedSocket.close() otherwise ignore
	return 0
end 'tryConnect'

function main() returns ExitCode
	let p = async tryConnect()
	let result = try await p otherwise 99
	return result
end 'main'
```
```exitcode
99
```

<!-- test: async-tcp.resolve-error -->
```maxon
function resolve() returns ExitCode throws NetworkError
	var discardedSocket = try TcpClient.connect("this.host.does.not.exist.invalid", port: 80)
	try discardedSocket.close() otherwise ignore
	return 0
end 'resolve'

function main() returns ExitCode
	let p = async resolve()
	let result = try await p otherwise 42
	return result
end 'main'
```
```exitcode
42
```

<!-- test: async-tcp.trace-connect-error -->
<!-- AsyncTrace -->
Verify that a connect to a HOSTNAME parks twice, once to resolve the name and once to dial it, and that
its failure still reaches `try await`. `localhost` is a name, so the listener's bind parks on the resolver
too. That listener exists only to hand out a free port, and it is closed before the dial, so the dial is
refused without a live host.
```maxon
function connect(port NetworkPort) returns ExitCode throws NetworkError
	var discardedSocket = try TcpClient.connect("localhost", port: port)
	try discardedSocket.close() otherwise ignore
	return 0
end 'connect'

function main() returns ExitCode
	let listener = try TcpListener.bind("localhost", port: 0) otherwise return 1
	let port = listener.port()
	try listener.close() otherwise ignore
	let p = async connect(port)
	let result = try await p otherwise 99
	return result
end 'main'
```
```exitcode
99
```
```stderr
io_yield #0 [net_listen]
io_resume #0 [net_listen]
io_yield #0 [net_close]
io_resume #0 [net_close]
spawn #1
io_yield #1 [net_connect]
io_resume #1 [net_connect]
io_yield #1 [net_connect]
io_resume #1 [net_connect]
try_await #1 [yield]
```

<!-- test: async-tcp.trace-mixed-io -->
<!-- AsyncTrace -->
Verify that mixed file and network I/O shows distinct operation names in the trace. The peer is the
program's own listener, which never accepts: the kernel completes the handshake into its backlog, so the
dial parks and succeeds with no live host. Both addresses are literals, which wait on no resolver, so the
bind does not park and the connect parks once, for the dial.
```maxon
function mixedIo(port NetworkPort) returns ExitCode throws NetworkError
	_ = File.exists(FilePath from "nofile.txt")
	var discardedSocket = try TcpClient.connect("127.0.0.1", port: port)
	try discardedSocket.close() otherwise ignore
	return 0
end 'mixedIo'

function main() returns ExitCode
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let p = async mixedIo(listener.port())
	let result = try await p otherwise 99
	try listener.close() otherwise ignore
	return result
end 'main'
```
```exitcode
0
```
```stderr
spawn #1
io_yield #1 [file_exists]
io_resume #1 [file_exists]
io_yield #1 [net_connect]
io_resume #1 [net_connect]
io_yield #1 [net_close]
io_resume #1 [net_close]
try_await #1 [yield]
io_yield #0 [net_close]
io_resume #0 [net_close]
```

<!-- test: async-tcp.trace-send-and-recv -->
<!-- AsyncTrace -->
<!-- procs: 1 -->
Verify that an accept, a send and a receive each park under their own operation name. One thread plays both
ends of the connection, one call after another, so every line is ordered by the program text: a second thread
would add lines that land wherever the poller wakes it. The listener is the program's own, on a literal
address, so the bind does not park and the dial parks once.
```maxon
function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var client = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		return 2
	end 'listenerEnded'
	var server = try listener.accept() otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try client.close() otherwise ignore
		return 3
	end 'listenerEnded'
	_ = try client.send("ping") otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try client.close() otherwise ignore
		try server.close() otherwise ignore
		return 4
	end 'listenerEnded'
	let heard = try server.readSome(16) otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try client.close() otherwise ignore
		try server.close() otherwise ignore
		return 5
	end 'listenerEnded'
	if String.from(heard) == "ping" 'echoed'
		try listener.close() otherwise ignore
		try client.close() otherwise ignore
		try server.close() otherwise ignore
		return 0
	end 'echoed'
	try listener.close() otherwise ignore
	try client.close() otherwise ignore
	try server.close() otherwise ignore
	return 6
end 'main'
```
```exitcode
0
```
```stderr
io_yield #1 [net_connect]
io_resume #1 [net_connect]
io_yield #1 [net_accept]
io_resume #1 [net_accept]
io_yield #1 [net_send]
io_resume #1 [net_send]
io_yield #1 [net_recv]
io_resume #1 [net_recv]
io_yield #1 [net_close]
io_resume #1 [net_close]
io_yield #1 [net_close]
io_resume #1 [net_close]
io_yield #1 [net_close]
io_resume #1 [net_close]
```

<!-- test: async-tcp.echo -->
<!-- network: live -->
```maxon
function echo() returns ExitCode throws NetworkError
	var client = try TcpClient.connect("tcpbin.com", port: 4242)
	_ = try client.send("Hello Async\n") otherwise (socketFailure) 'failedExit1'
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
end 'echo'

function main() returns ExitCode
	let p = async echo()
	let result = try await p otherwise 1
	return result
end 'main'
```
```exitcode
0
```
```stdout
Hello Async
```
