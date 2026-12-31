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
A connect that fails inside an `async` call reaches `try await` as its fallback. The dial is to port 1 of the loopback
address, which nothing listens on, so it is refused without a live host.
```maxon
function tryConnect() returns ExitCode throws NetworkError
	var discardedSocket = try TcpClient.connect("127.0.0.1", port: 1)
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
<!-- procs: 1 -->
<!-- preempt: off -->
<!-- schedule: held -->
Verify that a connect to a single-family address parks once, to dial it, and that its failure still reaches `try await`. The
address is a literal, so the dial has no fallback address and runs inline as Go's dialParallel does, whatever families the
host's resolver gives a name, and starts no racer. The held schedule holds the monitor, which makes no round, so it never
takes the processor from the dial, and no processor's stop or start lands among the lines. The dial is to port 1, which nothing listens on, so it is refused
without a live host: a port a listener let go is free to any program running beside the case, which may
answer the dial, but port 1 is below the range of ports every system hands out. The held schedule keeps the processor until
the refusal has come, so the dial always parks and nothing stops meanwhile.
```maxon
function connect(port NetworkPort) returns ExitCode throws NetworkError
	var discardedSocket = try TcpClient.connect("127.0.0.1", port: port)
	try discardedSocket.close() otherwise ignore
	return 0
end 'connect'

function main() returns ExitCode
	let p = async connect(1)
	let result = try await p otherwise 99
	return result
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
GoBlockRecv g=1 p=0
GoStart g=2 p=0
GoBlockNet g=2 p=0
GoUnblock g=2 p=0
GoStart g=2 p=0
GoEnd g=2 p=0
GoUnblock g=1 p=0
GoStart g=1 p=0
GoEnd g=1 p=0
ProcStop p=0
ProcStart p=0
```

<!-- test: async-tcp.trace-mixed-io -->
<!-- AsyncTrace -->
<!-- procs: 1 -->
<!-- preempt: off -->
<!-- schedule: held -->
Verify that of mixed file and network I/O only the network parks: the file probe and the closes are blocking system
calls, which park nothing, as Go's do not, and the dial blocks on the network (`GoBlockNet`). The peer is the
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
ProcStart p=0
GoCreate g=1 p=0
GoStart g=1 p=0
GoCreate g=2 p=0
GoBlockRecv g=1 p=0
GoStart g=2 p=0
GoBlockNet g=2 p=0
GoUnblock g=2 p=0
GoStart g=2 p=0
GoEnd g=2 p=0
GoUnblock g=1 p=0
GoStart g=1 p=0
GoEnd g=1 p=0
ProcStop p=0
ProcStart p=0
```

<!-- test: async-tcp.trace-send-and-recv -->
<!-- AsyncTrace -->
<!-- procs: 1 -->
<!-- preempt: off -->
<!-- schedule: held -->
Verify which of a dial, an accept, a send and a receive park, and that each park is a block on the network
(`GoBlockNet`) that its readiness ends. One thread plays both
ends of the connection, one call after another, so every line is ordered by the program text: a second thread
would add lines that land wherever the poller wakes it. The listener is the program's own, on a literal
address, so the bind does not park and the dial parks once. The kernel may bring the handshake's end to the listener, and
the bytes to the socket, after the call that takes them: the held schedule has the accept and the receive wait for them in place. The closes are blocking system calls, which park nothing.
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
ProcStart p=0
GoCreate g=1 p=0
GoStart g=1 p=0
GoBlockNet g=1 p=0
GoUnblock g=1 p=0
GoStart g=1 p=0
GoEnd g=1 p=0
ProcStop p=0
ProcStart p=0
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
