---
feature: netpoll-socket
status: experimental
keywords: [socket, netpoll, poller, deadline, park, concurrency, tcp, green-threads, scheduler, listener, accept]
category: system
---

# A socket operation parks its green thread on the poller

## Documentation

A socket is registered with the network poller and driven non-blocking, so `connect`, `readSome` and `send`
PARK the green thread that issued them and hand the processor back. The property is that a green thread
waiting on a socket holds NO machine: it is suspended on the poller until the descriptor is readable or
writable, and never sits inside a kernel call holding the processor it was running on.

`Scheduler.counters().netpollBlocks` counts those parks — how many times a green thread has been
suspended on the network poller waiting for a socket to become ready. It joins the scheduler-state roster
beside `Scheduler.counters().retakes` and `Scheduler.counters().preempts`, which count the sysmon
rescues a blocking socket call provokes instead, and `Scheduler.counters().syscalls`, which counts the
bracketed kernel calls a rescue could be made out of — so it sees a blocking call whether or not the monitor
looked during it.

A parked socket read carries a DEADLINE: `setReadDeadline(milliseconds)` and
`setWriteDeadline(milliseconds)` on `TcpClient` (and on `__ManagedSocket` beneath it) end the wait with
`timedOut` when the peer stays silent; `0` clears the deadline. A read, a send or an accept made once the
deadline has passed is `timedOut` before it takes or sends anything, as Go's is.

The listening side parks the same way. `TcpListener.bind(host, port: p)` binds and listens, and `accept()`
suspends its green thread on the poller until a connection arrives. `p` of `0` asks the kernel for an
ephemeral port and `port()` reports the one it gave, which is how a program reaches a listener whose
address it did not choose — and how two of these cases running at once cannot collide.

## Tests

<!-- test: netpoll-socket.n-concurrent-reads-do-not-serialise -->
<!-- procs: 1 -->
**FOUR ECHO ROUND-TRIPS IN FLIGHT AT ONE PROCESSOR, AND THE MONITOR NEVER FIRES.** A blocking `readSome` holds the
only machine there, so four round-trips cost four times one round-trip and sysmon retakes the processor out of
the kernel call; a reader parked on the poller holds nothing, so the four overlap and nothing is retaken.

⚠⚠ **ONE ROUND-TRIP RUNS BEFORE THE WINDOW OPENS, BECAUSE THE WINDOW MUST HOLD THE SOCKET BAND AND NOTHING
ELSE.** A retake is sysmon doing its job for a genuinely blocking call, and x64-windows' FIRST crossing
carries one that is not this band: Winsock's once-per-process startup sits behind the first socket of the process.
It is a real blocking call and sysmon is right to retake it — it simply says nothing about what a parked
`readSome` does to its processor. So the warm-up pays for it, and the four measured round-trips cross a window
with no first use in it (`a-connect-to-a-literal-address-enters-no-kernel-bracket` counts the brackets of a connect).

⚠ **THE ASSERTION IS EXACTLY ZERO AND MUST STAY SO.** A tolerance would hide the defect this case exists
to catch — the whole reading is *"the monitor never had to rescue a machine"*, and *"rarely had to"* is the
symptom, not the cure.

⭐ **ITS RED IS BEHAVIOURAL — `stuck=true`, the monitor rescuing a machine out of a socket read — RATHER THAN
A MISSING INTRINSIC.** It asserts what a socket call does to the processor it runs on, and a file whose every
case died at the same `E3004` would witness nothing about that.

⚠ **THE CASE RUNS WITH THE MONITOR LIVE, AND THE MONITOR ALSO ANSWERS HOST LOAD.** It fires on wall time: a
host that holds the process off a core for 10 ms preempts the running thread, and a bracketed call that is
slow only because the host is slow is retaken after two monitor laps — both count as `stuck` though neither
is a socket read holding the machine. `preempt: off` is no answer: it removes the preemptions and leaves the
retake of a bracketed call that is slow only because the host is slow. So one ATTEMPT owns its disturbance: a fresh listener,
its peer, the warm-up, the four round-trips and both counter readings; an attempt the monitor disturbed is
not tolerated but DISCARDED — its peer awaited, its listener dropped — and repeated, up to `attemptCap`
times, and only an attempt with EXACTLY ZERO retakes and preemptions prints. A genuine defect fails
every attempt, since a `readSome` that holds the machine is retaken on each one, and exhausting the cap prints
the same `stuck=true` the defect would; an attempt with fewer than four echoes is the case's own
failure and prints at once.
```maxon
typealias Tally = int(0 to u64.max)

// Four in flight at once plus the warm-up, and the peer is done when it has answered exactly that many.
let rounds = 5

let readers = 4

let attemptCap = 5

enum Attempt implements Error
	noListener
	disturbed
end 'Attempt'

function echoRounds(mutates listener TcpListener) returns Tally
	var served = 0 as Tally
	while served < rounds 'serving'
		var conn = try listener.accept() otherwise return served
		let socketValue1 = try conn.readSome(1024) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return served
		end 'connEnded'
		let heard = String.from(socketValue1)
		_ = try conn.send(heard) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return served
		end 'connEnded'
		served = served + 1
		try conn.close() otherwise ignore
	end 'serving'
	return served
end 'echoRounds'

function echoOnce(port NetworkPort, n Tally) returns Tally throws NetworkError
	var client = try TcpClient.connect("127.0.0.1", port: port)
	let msg = "maxon line {n}\n"
	_ = try client.send(msg) otherwise (socketFailure) 'failedExit1'
		try client.close() otherwise ignore
		throw socketFailure
	end 'failedExit1'
	let socketValue2 = try client.readSome(1024) otherwise 'clientEnded'
		try client.close() otherwise ignore
		return 0
	end 'clientEnded'
	let response = String.from(socketValue2)
	if response == msg 'echoed'
		try client.close() otherwise ignore
		return 1
	end 'echoed'
	try client.close() otherwise ignore
	return 0
end 'echoOnce'

// The monitor answers host load as well as a blocking read, so an attempt it disturbed is repeated; a read
// that holds the machine is retaken on every one. The peer is awaited before the verdict so a discarded
// attempt leaves no green thread behind.
function attempt() returns (Tally, bool) throws Attempt
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise throw Attempt.noListener
	let failedExitResult2 = try attemptOver(listener) otherwise (socketFailure) 'failedExit2'
		try listener.close() otherwise ignore
		throw socketFailure
	end 'failedExit2'
	try listener.close() otherwise ignore
	return failedExitResult2
end 'attempt'

function attemptOver(mutates listener TcpListener) returns (Tally, bool) throws Attempt
	let port = listener.port()
	let peer = async echoRounds(listener)
	_ = try echoOnce(port, n: 0) otherwise 0
	let beforeRetake = Scheduler.counters().retakes
	let beforePreempt = Scheduler.counters().preempts
	let p1 = async echoOnce(port, n: 1)
	let p2 = async echoOnce(port, n: 2)
	let p3 = async echoOnce(port, n: 3)
	let p4 = async echoOnce(port, n: 4)
	let r1 = try await p1 otherwise 0
	let r2 = try await p2 otherwise 0
	let r3 = try await p3 otherwise 0
	let r4 = try await p4 otherwise 0
	let ok = try r1 + r2 + r3 + r4 otherwise panic("out of range")
	let retaken = try Scheduler.counters().retakes - beforeRetake otherwise panic("out of range")
	let preempted = try Scheduler.counters().preempts - beforePreempt otherwise panic("out of range")
	let stuck = (try retaken + preempted otherwise panic("out of range")) > 0
	let served = await peer
	if served != rounds 'peer'
		panic("unreachable: every round-trip that returned was answered by this peer")
	end 'peer'
	if ok == readers and stuck 'noise'
		throw Attempt.disturbed
	end 'noise'
	return (ok, stuck)
end 'attemptOver'

function main() returns ExitCode
	var tries = 0 as Tally
	while tries < attemptCap 'attempts'
		tries = tries + 1
		let outcome = try attempt() otherwise (e) 'disturbed'
			match e 'why'
				noListener then return 1
				disturbed then continue
			end 'why'
		end 'disturbed'
		print("ok={outcome.0} stuck={outcome.1}\n")
		return 0
	end 'attempts'
	print("ok={readers} stuck=true\n")
	return 0
end 'main'
```
```stdout
ok=4 stuck=false
```
```exitcode
0
```

<!-- test: netpoll-socket.a-connect-to-a-literal-address-enters-no-kernel-bracket -->
<!-- procs: 1 -->
**A CONNECT TO A LITERAL ADDRESS ENTERS NO KERNEL BRACKET.** A literal address takes no resolver, which on Linux reads its
files in brackets, a connect on a non-blocking socket either ends at once or is waited for on the poller, and it
reads no clock inside a bracket, so the four `TcpClient.connect("127.0.0.1", ...)` calls between the two readings of
`Scheduler.counters().syscalls` enter no bracket. A bracketed call is one `__sysmon` may retake the processor out of, and
a bracket count needs only the call, where a retake needs the monitor to look during it.

⚠ **THE WINDOW HOLDS THE FOUR CONNECTS AND NOTHING ELSE, BECAUSE THE TRANSFERS' CALLS ARE BRACKETED ON PURPOSE.** A socket's
or a pipe's read, send and accept never wait, and each is bracketed as Go brackets `syscall.Read`, so that a program that
repeats one without parking can be retaken out of it. How many reads get `EAGAIN` and are made again depends on timing, so
a count over the whole round-trip is not deterministic; the sends, the receives, the peer and every close stay outside
the window. The connects end on the listener's backlog, which needs no accept, so the peer that answers them starts only
after the window has closed: its accepts, which run whenever the connecting thread parks, would be bracketed calls in it.

The warm-up round-trip, with a peer of its own that is awaited, runs before the window for
`n-concurrent-reads-do-not-serialise`'s reason.
```maxon
typealias Tally = int(0 to u64.max)

let connects = 4 as Tally

function echoRounds(mutates listener TcpListener, rounds Tally) returns Tally
	var served = 0 as Tally
	while served < rounds 'serving'
		var conn = try listener.accept() otherwise return served
		let socketValue1 = try conn.readSome(1024) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return served
		end 'connEnded'
		let heard = String.from(socketValue1)
		_ = try conn.send(heard) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return served
		end 'connEnded'
		served = served + 1
		try conn.close() otherwise ignore
	end 'serving'
	return served
end 'echoRounds'

function connected(port NetworkPort) returns TcpClient
	return try TcpClient.connect("127.0.0.1", port: port) otherwise panic("a connect to a literal address failed")
end 'connected'

function echoOnce(port NetworkPort, n Tally) returns Tally throws NetworkError
	return try echoOn(connected(port), n: n)
end 'echoOnce'

function echoOn(consumes connection TcpClient, n Tally) returns Tally throws NetworkError
	var client = connection
	let msg = "maxon line {n}\n"
	_ = try client.send(msg) otherwise (socketFailure) 'failedExit1'
		try client.close() otherwise ignore
		throw socketFailure
	end 'failedExit1'
	let socketValue2 = try client.readSome(1024) otherwise 'clientEnded'
		try client.close() otherwise ignore
		return 0
	end 'clientEnded'
	let response = String.from(socketValue2)
	if response == msg 'echoed'
		try client.close() otherwise ignore
		return 1
	end 'echoed'
	try client.close() otherwise ignore
	return 0
end 'echoOn'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let port = listener.port()
	let warmUpPeer = async echoRounds(listener, rounds: 1)
	_ = try echoOnce(port, n: 0) otherwise 0
	let warmedUp = await warmUpPeer
	if warmedUp != 1 'warmUp'
		panic("unreachable: the warm-up's peer answered the one round-trip that returned")
	end 'warmUp'
	let before = Scheduler.counters().syscalls
	let c1 = connected(port)
	let c2 = connected(port)
	let c3 = connected(port)
	let c4 = connected(port)
	let after = Scheduler.counters().syscalls
	let peer = async echoRounds(listener, rounds: connects)
	let r1 = try echoOn(c1, n: 1) otherwise 0
	let r2 = try echoOn(c2, n: 2) otherwise 0
	let r3 = try echoOn(c3, n: 3) otherwise 0
	let r4 = try echoOn(c4, n: 4) otherwise 0
	let ok = try r1 + r2 + r3 + r4 otherwise panic("out of range")
	let served = await peer
	let connectBrackets = try after - before otherwise panic("out of range")
	if served != connects 'peer'
		panic("unreachable: every round-trip that returned was answered by this peer")
	end 'peer'
	print("ok={ok} connectBrackets={connectBrackets}\n")
	return 0
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let outcome = exchangeOver(listener)
	try listener.close() otherwise ignore
	return outcome
end 'main'
```
```stdout
ok=4 connectBrackets=0
```
```exitcode
0
```

<!-- test: netpoll-socket.a-parked-reader-is-on-the-poller -->
<!-- procs: 1 -->
**THE `blocked` WITNESS ON ITS OWN: THE PARKS ARE COUNTED, NOT INFERRED FROM A MISSING SYMPTOM.** Its sibling's
`stuck=false` says only that the monitor never had to rescue a machine, and a reader busy-waiting on a
non-blocking socket satisfies that just as well as a reader parked on the poller. This case counts the parks
themselves: two concurrent round-trips must leave at least one poller park each behind them, and both must
still answer correctly — a counter that rises while the data is wrong is measuring the wrong thing.

⚠ **THE PEER RUNS ONLY WHEN A READER YIELDS, WHICH IS WHAT MAKES THE FLOOR A FLOOR.** It shares the readers'
strand, so a reader's `readSome` is always issued before anything has been echoed to it and always finds the
socket empty. The peer's own parks can only add to the count above that floor.
```maxon
typealias Tally = int(0 to u64.max)

// One poller park per reader is the floor: a reader that held its machine never reached the poller at all.
let readers = 2

function echoRounds(mutates listener TcpListener) returns Tally
	var served = 0 as Tally
	while served < readers 'serving'
		var conn = try listener.accept() otherwise return served
		let socketValue1 = try conn.readSome(1024) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return served
		end 'connEnded'
		let heard = String.from(socketValue1)
		_ = try conn.send(heard) otherwise 'connEnded'
			try conn.close() otherwise ignore
			return served
		end 'connEnded'
		served = served + 1
		try conn.close() otherwise ignore
	end 'serving'
	return served
end 'echoRounds'

function echoOnce(port NetworkPort, n Tally) returns Tally throws NetworkError
	var client = try TcpClient.connect("127.0.0.1", port: port)
	let msg = "maxon line {n}\n"
	_ = try client.send(msg) otherwise (socketFailure) 'failedExit1'
		try client.close() otherwise ignore
		throw socketFailure
	end 'failedExit1'
	let socketValue2 = try client.readSome(1024) otherwise 'clientEnded'
		try client.close() otherwise ignore
		return 0
	end 'clientEnded'
	let response = String.from(socketValue2)
	if response == msg 'echoed'
		try client.close() otherwise ignore
		return 1
	end 'echoed'
	try client.close() otherwise ignore
	return 0
end 'echoOnce'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let beforeParks = Scheduler.counters().netpollBlocks
	let port = listener.port()
	let peer = async echoRounds(listener)
	let p1 = async echoOnce(port, n: 1)
	let p2 = async echoOnce(port, n: 2)
	let r1 = try await p1 otherwise 0
	let r2 = try await p2 otherwise 0
	let ok = try r1 + r2 otherwise panic("out of range")
	let parks = try Scheduler.counters().netpollBlocks - beforeParks otherwise panic("out of range")
	let blocked = parks >= readers
	let served = await peer
	if served != readers 'peer'
		panic("unreachable: every round-trip that returned was answered by this peer")
	end 'peer'
	print("ok={ok} blocked={blocked}\n")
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
ok=2 blocked=true
```
```exitcode
0
```

<!-- test: netpoll-socket.a-read-past-its-deadline-takes-nothing-and-loses-nothing -->
<!-- procs: 1 -->
**A READ MADE PAST ITS DEADLINE IS `timedOut`, WHATEVER HAS COME.** The deadline is looked at before the call, as
Go's `prepareRead` does, so the peer's bytes, waiting in the socket, stay there: the read that follows with the
deadline cleared gets every one of them.

⚠ **THE READER RETRIES A TIMEOUT WITH THE DEADLINE CLEARED**, as a program that reads `timedOut` as *"try
again"* does. A read that took the bytes and said `timedOut` would show as `heard=` with one timeout counted, and
one that gave them past the deadline as `timeouts=0`.
```maxon
function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let dialing = async TcpClient.connect("127.0.0.1", port: listener.port())
	var peer = try listener.accept() otherwise 'cancelled3'
		var late = try await dialing otherwise 'noConnection'
			try listener.close() otherwise ignore
			return 1
		end 'noConnection'
		try late.close() otherwise ignore
		try listener.close() otherwise ignore
		return 1
	end 'cancelled3'
	var client = try await dialing otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try peer.close() otherwise ignore
		return 1
	end 'listenerEnded'
	_ = try peer.send("abc") otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try peer.close() otherwise ignore
		try client.close() otherwise ignore
		return 1
	end 'listenerEnded'
	try peer.close() otherwise ignore
	try client.setReadDeadline(1) otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try client.close() otherwise ignore
		return 1
	end 'listenerEnded'
	sleep(100)
	var heard = ""
	var timeouts = 0 as Count
	var open = true
	while open 'reading'
		if let chunk = try client.readSome(1024) 'got'
			heard = "{heard}{String.from(chunk)}"
			open = not chunk.isEmpty()
		end 'got' else (e) 'failed'
			match e 'why'
				timedOut then timeouts = try timeouts + 1 otherwise panic("out of range")
				failed or
				closed or
				outputHeld or
				secure or
				compressed then panic("unreachable: a read of a peer that sent and closed ends in its bytes, its close or its deadline")
			end 'why'
			try client.setReadDeadline(0) otherwise panic("unreachable: the reading side is still open")
		end 'failed'
	end 'reading'
	print("heard={heard} timeouts={timeouts}\n")
	try listener.close() otherwise ignore
	try client.close() otherwise ignore
	return 0
end 'main'
```
```stdout
heard=abc timeouts=1
```
```exitcode
0
```

<!-- test: netpoll-socket.a-send-past-its-deadline-is-refused-though-the-socket-has-room -->
<!-- procs: 1 -->
**A SEND MADE PAST ITS DEADLINE IS `timedOut` AND SENDS NOTHING**, though the socket would take every byte: the
deadline is looked at before the call, as Go's `prepareWrite` does. The peer reads what was sent once the deadline
was cleared, and nothing before it.
```maxon
function sendLate(mutates connection TcpClient) returns String
	_ = try connection.send("late") otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "sent"
end 'sendLate'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let dialing = async TcpClient.connect("127.0.0.1", port: listener.port())
	var peer = try listener.accept() otherwise panic("no connection was accepted")
	var client = try await dialing otherwise panic("the dial failed")
	try client.setWriteDeadline(1) otherwise panic("the write deadline was refused")
	sleep(100)
	let outcome = sendLate(client)
	try client.setWriteDeadline(0) otherwise panic("the write deadline was not cleared")
	_ = try client.send("ok") otherwise panic("the send with no deadline failed")
	let heard = try peer.readSome(1024) otherwise panic("the peer read nothing")
	print("{outcome} then heard={String.from(heard)}\n")
	try client.close() otherwise ignore
	try peer.close() otherwise ignore
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
timedOut then heard=ok
```
```exitcode
0
```

<!-- test: netpoll-socket.an-accept-past-its-deadline-takes-no-connection-that-waits -->
<!-- procs: 1 -->
**AN ACCEPT MADE PAST ITS DEADLINE IS `timedOut` AND TAKES NO CONNECTION**, though one is waiting, as Go's
`prepareRead` has it: the accept that follows with the deadline cleared gets it.
```maxon
function acceptLate(mutates listener TcpListener) returns String
	var early = try listener.accept() otherwise (e) 'refused'
		return e.name
	end 'refused'
	try early.close() otherwise ignore
	return "accepted"
end 'acceptLate'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var client = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise panic("the dial failed")
	try listener.setAcceptDeadline(1) otherwise panic("the accept deadline was refused")
	sleep(100)
	let outcome = acceptLate(listener)
	try listener.setAcceptDeadline(0) otherwise panic("the accept deadline was not cleared")
	_ = try client.send("hello") otherwise panic("the send failed")
	var later = try listener.accept() otherwise panic("the accept with no deadline failed")
	let heard = try later.readSome(1024) otherwise panic("the accepted connection read nothing")
	print("{outcome} then heard={String.from(heard)}\n")
	try later.close() otherwise ignore
	try client.close() otherwise ignore
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
timedOut then heard=hello
```
```exitcode
0
```

<!-- test: netpoll-socket.a-call-that-never-waits-is-timed-out-past-its-deadline -->
<!-- procs: 1 -->
**`readAvailable`, `trySend` AND `tryAccept` ARE `timedOut` PAST THEIR DEADLINE, AND TAKE NOTHING**, as Go's
`RawConn.Read` and `Write` prepare the descriptor before they call the function they are given. Bytes have come
and a connection is waiting all the while.
```maxon
function readNow(mutates connection TcpClient) returns String
	let found = try connection.readAvailable(64) otherwise (e) 'refused'
		return e.displayReason()
	end 'refused'
	return match consumes found 'found'
		bytes(data) gives "read {String.from(data)}"
		wouldBlock gives "nothing yet"
		ended gives "ended"
	end 'found'
end 'readNow'

function sendNow(mutates connection TcpClient) returns String
	let sent = try connection.trySend("late") otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "sent {sent}"
end 'sendNow'

function acceptNow(mutates listener TcpListener) returns String
	let found = try listener.tryAccept() otherwise (e) 'refused'
		return e.name
	end 'refused'
	return match consumes found 'found'
		accepted(client) gives closedAccept(client)
		wouldBlock gives "none yet"
	end 'found'
end 'acceptNow'

function closedAccept(consumes client TcpClient) returns String
	try client.close() otherwise ignore
	return "accepted"
end 'closedAccept'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let dialing = async TcpClient.connect("127.0.0.1", port: listener.port())
	var peer = try listener.accept() otherwise panic("no connection was accepted")
	var client = try await dialing otherwise panic("the dial failed")
	var second = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise panic("the second dial failed")
	_ = try peer.send("abc") otherwise panic("the send failed")
	try client.setReadDeadline(1) otherwise panic("the read deadline was refused")
	try client.setWriteDeadline(1) otherwise panic("the write deadline was refused")
	try listener.setAcceptDeadline(1) otherwise panic("the accept deadline was refused")
	sleep(100)
	print("readAvailable: {readNow(client)}\n")
	print("trySend: {sendNow(client)}\n")
	print("tryAccept: {acceptNow(listener)}\n")
	try client.setReadDeadline(0) otherwise panic("the read deadline was not cleared")
	try listener.setAcceptDeadline(0) otherwise panic("the accept deadline was not cleared")
	print("readAvailable: {readNow(client)}\n")
	print("tryAccept: {acceptNow(listener)}\n")
	try second.close() otherwise ignore
	try client.close() otherwise ignore
	try peer.close() otherwise ignore
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
readAvailable: the stream timed out
trySend: timedOut
tryAccept: timedOut
readAvailable: read abc
tryAccept: accepted
```
```exitcode
0
```

<!-- test: netpoll-socket.a-listener-queues-more-connections-than-128-unaccepted -->
<!-- procs: 1 -->
<!-- unsupported-targets: arm64-macos -->
**A LISTENER'S BACKLOG IS THE SYSTEM'S LIMIT**, as Go's `maxListenerBacklog` reads it, so that 200 clients connect
to a listener that accepts none of them. A connect past a full queue waits, and its deadline ends it. macOS's
limit is 128 unless the system is set otherwise, so it has no more to give there.
```maxon
typealias Clients = Array with TcpClient

let clientCount = 200

let connectWithinMs = 2000

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var clients = Clients.create(0)
	var refused = false
	while clients.count() < clientCount and not refused 'dialing'
		let client = try TcpClient.connect("127.0.0.1", port: listener.port(), deadlineMs: connectWithinMs) otherwise 'full'
			refused = true
			continue
		end 'full'
		clients.push(client)
	end 'dialing'
	print("connected={clients.count()}\n")
	for client in clients.drain() 'closing'
		try client.close() otherwise ignore
	end 'closing'
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
connected=200
```
```exitcode
0
```

<!-- test: netpoll-socket.a-write-deadline-fires-on-a-send-the-peer-never-reads -->
<!-- procs: 1 -->
```maxon
let WriteDeadlineMs = 300

let ChunkBytes = 1048576

let MostChunks = 512

function oneChunk() returns String
	var chunk = ""
	for _ in 0 upto ChunkBytes 'fill'
		chunk = "{chunk}x"
	end 'fill'
	return chunk
end 'oneChunk'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let dialing = async TcpClient.connect("127.0.0.1", port: listener.port())
	let peer = try listener.accept() otherwise 'cancelled17'
		var late = try await dialing otherwise 'noConnection'
			try listener.close() otherwise ignore
			return 1
		end 'noConnection'
		try late.close() otherwise ignore
		try listener.close() otherwise ignore
		return 1
	end 'cancelled17'
	var client = try await dialing otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try peer.close() otherwise ignore
		return 1
	end 'listenerEnded'
	try client.setWriteDeadline(WriteDeadlineMs) otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try peer.close() otherwise ignore
		try client.close() otherwise ignore
		return 1
	end 'listenerEnded'
	let chunk = oneChunk()
	var chunks = 0 as Count
	var fired = false
	while chunks < MostChunks and not fired 'sending'
		_ = try client.send(chunk) otherwise (e) 'failed'
			match e 'why'
				timedOut then fired = true
				default panic("unreachable: a send to a peer that holds its connection open and reads nothing ends in its bytes or its deadline")
			end 'why'
			continue
		end 'failed'
		chunks = chunks + 1
	end 'sending'
	try client.close() otherwise panic("out of range")
	try peer.close() otherwise ignore
	print("timedOut={fired}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
timedOut=true
```
```exitcode
0
```

<!-- test: netpoll-socket.a-connect-deadline-ends-a-handshake-nobody-answers -->
<!-- procs: 1 -->
<!-- env: MAXON_TEST_HOLD_CONNECT=on -->
**A CONNECT DEADLINE ANSWERS `timedOut`.** `MAXON_TEST_HOLD_CONNECT=on` has the connect's wait pass over the system's
answer, so the dial of a listener of the loopback stays unanswered and only its 300 ms deadline can end it. `timedOut`
is only ever the deadline's answer, so the name tells a deadline that fired from an answer the system supplied, and no
elapsed time is compared to a threshold.

⚠ **THE HOLD STANDS IN FOR A PEER THAT ANSWERS NO HANDSHAKE, WHICH NO SOCKET CALL MAKES ON EVERY TARGET.** A listener
whose accept queue is full drops the SYN on Linux, but macOS completes the handshake and resets the connection later,
and Windows refuses it.
```maxon
let deadlineMs = 300

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var client = try TcpClient.connect("127.0.0.1", port: listener.port(), deadlineMs: deadlineMs) otherwise (e) 'dialErr'
		print("{e.name}\n")
		try listener.close() otherwise ignore
		return 0
	end 'dialErr'
	try client.close() otherwise ignore
	try listener.close() otherwise ignore
	print("connected\n")
	return 1
end 'main'
```
```stdout
timedOut
```
```exitcode
0
```

<!-- test: netpoll-socket.cancel-a-parked-reader -->
<!-- procs: 1 -->
**A PROMISE CANCELLED WHILE ITS COROUTINE IS PARKED IN `readSome` DOES NOT HANG THE EXIT.** `main` starts a reader
that connects and then reads from a peer that never writes, waits until that reader is observably parked on
the poller INSIDE the read, and cancels the promise without ever awaiting it. The cancel must unregister the reader
from the poller and end its wait: a reader still registered when its stack is gone is a use-after-free the next
readiness event walks into, and a reader the cancel cannot reach at all leaves the exit's join waiting forever — the
case TIMES OUT rather than failing.

⭐ **THE READER NAMES THE COUNT ITS OWN PARK WILL REACH, SO NO SLEEP HAS TO BE LONG ENOUGH.** `stall`
publishes `parkedFrom` in the one statement before its `readSome`: the count as it stood with the connect already
behind it, plus one. `parkedInRecv()` is then a READING rather than a wait — the count has arrived at that
mark — and only a netpoll commit can move it there. `main` parks on a timer, which this counter does not see;
the listener never accepts and the bind parks nothing; so the reader's read is the one park left to move it.
The count steps where the thread goes onto the direction word and before the suspension returns, so a count
that has arrived says PUBLISHED and not merely about to be.

⭐ **ONE WORD, PUBLISHED ONCE.** A mark and a separate flag would be two stores, and a reader that saw the
flag before the mark would answer about a count that had not been written yet. `parkedFrom` is the one word of a
shared section that both sides map, and it carries both facts — `0` says the read was never announced, anything else
is the count to wait for — so there is no order between them to get right. `main` reads it without parking, as a
reader must that waits for the count to move.

⚠ **THE COUNT MUST BE TAKEN FROM THE READ, BECAUSE THE CONNECT PARKS TOO.** A delta measured from before the
start is satisfied by the dial alone, which says a coroutine parked SOMEWHERE and not that this one is in its
read. Nor is the difference cosmetic: a connect park carries no aimed operation and is deregistered and
ended, where a read park on the overlapped lane holds a transfer the kernel is still serving and is
ended in place behind a cancel. Pinning the reader into its read is what fixes which of the two roads
this case takes.

⚠ **THE WAIT HAS NO BOUND, SO A PARK THAT NEVER ARRIVES IS A TIMEOUT.** A bound in turns or in milliseconds
would be a margin against how long the dial takes to wake, and a slow host would read it as a lost park. The
count only moves when the reader's read commits, so a park that is lost leaves `main` waiting and the runner
reports the case TIMED OUT, which no pass can hide.

⚠ **THE LISTENER IS THE PEER, AND IT NEVER ACCEPTS.** The kernel completes the handshake into the backlog, so
the connection is ESTABLISHED and the reader's `readSome` genuinely parks — while nothing on the other side can
ever write to it, or close it out from under the cancel this case is about.

⚠ **THE COROUTINE ENDS ITS OWN FRAME.** Nothing can unwind a SUSPENDED frame from outside, so the cancel
ENDS the wait and readies the thread: it resumes, the read answers as a cancelled transfer, and the reader closes its
client and returns. The exit code is the witness — a leaked box reports 99.

⚠ **THE WAIT FOR THE COUNT IS WHAT MAKES THIS A POLLER CASE.** A reader that merely yielded at the I/O point
ahead of its kernel call is also "not complete" and is also reachable by the cancel, so the `isComplete()` peek
alone reads GREEN against a runtime with no poller at all. Only the counter
separates a promise cancelled off the POLLER from one cancelled at a plain I/O yield.

⚠ **`reader` MUST BE BOUND.** `_ = async stall()` discards the promise at its own statement and is refused. The peek
pins that the reader really was still parked when it was cancelled — a completed thread reads `1`.
```maxon
let ParkSection = "maxon-spec-netpoll-parked"

function parkedInRecv(parkedFrom SharedSegment) returns bool
	let mark = try parkedFrom.readWord(0) otherwise panic("the section has its word")
	if mark == 0 'notYet'
		return false
	end 'notYet'
	let parks = try Scheduler.counters().netpollBlocks as SegmentWord otherwise panic("out of range")
	return parks >= mark
end 'parkedInRecv'

function stall(listener TcpListener, parkedFrom SharedSegment) returns ExitCode throws NetworkError
	var client = try TcpClient.connect("127.0.0.1", port: listener.port())
	let announced = try (Scheduler.counters().netpollBlocks + 1) as SegmentWord otherwise panic("out of range")
	try parkedFrom.writeWord(0, value: announced) otherwise panic("the section has its word")
	_ = try client.readSome(1024) otherwise 'unread'
		try client.close() otherwise ignore
		return 1
	end 'unread'
	try client.close() otherwise ignore
	return 0
end 'stall'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let parkedFrom = try SharedSegment.create(ParkSection, bytes: 4096) otherwise panic("a section of its own name is published")
	try parkedFrom.writeWord(0, value: 0) otherwise panic("the section has its word")
	let mapped = try SharedSegment.create(ParkSection, bytes: 4096) otherwise panic("a published section is adopted")
	let reader = async stall(listener, parkedFrom: mapped)
	while not parkedInRecv(parkedFrom) 'untilParkedInRecv'
		sleep(1)
	end 'untilParkedInRecv'
	let stillWaiting = not reader.isComplete()
	print("dropped={stillWaiting}\n")
	reader.cancel()
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
dropped=true
```
```exitcode
0
```

<!-- test: netpoll-socket.a-cancelled-reader-does-not-start-a-read-nothing-can-end -->
<!-- procs: 1 -->
**A CANCELLED COROUTINE MAY NOT OPEN A READ NOTHING CAN END.** The cancel is one-shot: it reaches the thread in
whatever state it is in and is then spent. A coroutine cancelled while it is on a TIMER — a `sleep`, or the I/O
yield every blocking operation takes, which is a timer park with a deadline of `now` — has its sleep end at once and
carries on, which is the ruling a cancelled `sleep` has. Here it carries on into a `readSome` on a peer that
never writes, and the wait it then opens has no ender left: the canceller has already spent itself.

⚠ **THE HANG IS SILENT, WHICH IS WHY THE VERDICT IS A TIMEOUT.** The read publishes a waiter, so
the poller's count of waiters stands at one for good; the exit's drain reads that count and never meets, and
the dead-lock check short-circuits on the same term, so nothing reports it. The process sits in the poller
until the harness kills it.

⭐ **THE READER SAYS WHEN IT IS ON THE TIMER, SO NO SLEEP OF `main`'S HAS TO OUTLAST THE DIAL.** `stall` sets
`dialled` in the statement before its `sleep(1000)`, and `main` yields until it reads it. The cancel then lands
with the reader on the timer arm, which is the one road that reaches this defect on every lane and every run,
and nothing times `main`'s wake against the reader's. `main` yields rather than sleeping because a sleep is a
timer of its own to be woken late.

⚠ **THE FLAG IS ALSO THE PROOF THAT THE READER REACHED THE NETWORK.** It is set only after the connect has
returned. What this case turns on is the TIMEOUT above: the read it must not open is opened after the cancel, and
a program that opens it never prints at all. `cancel-a-parked-reader` is the case that pins a reader INTO its
read, and it has to wait for the count to move to do it.

⚠ **`dialled` IS A WORD OF A SECTION BOTH SIDES MAP**, so `main` reads it without parking and the coroutine writes it at
one processor or at several.
```maxon
let DialledSection = "maxon-spec-netpoll-dialled"

function stall(listener TcpListener, dialled SharedSegment) returns ExitCode throws NetworkError
	var client = try TcpClient.connect("127.0.0.1", port: listener.port())
	try dialled.writeWord(0, value: 1) otherwise panic("the section has its word")
	sleep(1000)
	_ = try client.readSome(1024) otherwise 'unread'
		try client.close() otherwise ignore
		return 1
	end 'unread'
	try client.close() otherwise ignore
	return 0
end 'stall'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let dialled = try SharedSegment.create(DialledSection, bytes: 4096) otherwise panic("a section of its own name is published")
	try dialled.writeWord(0, value: 0) otherwise panic("the section has its word")
	let mapped = try SharedSegment.create(DialledSection, bytes: 4096) otherwise panic("a published section is adopted")
	let reader = async stall(listener, dialled: mapped)
	while (try dialled.readWord(0) otherwise panic("the section has its word")) == 0 'untilDialled'
		Scheduler.yield()
	end 'untilDialled'
	let stillWaiting = not reader.isComplete()
	print("dropped={stillWaiting}\n")
	reader.cancel()
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
dropped=true
```
```exitcode
0
```

<!-- test: netpoll-socket.a-socket-lent-to-a-parked-reader-cannot-be-closed-under-it -->
<!-- procs: 1 -->
**A SOCKET HAS ONE OWNER AT A TIME, SO NO ONE CAN CLOSE IT UNDER A PARKED READER.** `async readUntilClosed(client)`
lends the socket to the coroutine that reads it until the promise is awaited or cancelled, so `readOver` closing it
in between is a use of a lent value (E3102). The reader closes its own socket when it returns, and it cannot do that
while it is parked in `readSome`.
```maxon
function readUntilClosed(mutates client TcpClient) returns ExitCode
	_ = try client.readSome(1024) otherwise return 1
	return 0
end 'readUntilClosed'

function readOver(consumes client TcpClient) returns ExitCode
	var client = client
	let reader = async readUntilClosed(client)
	Scheduler.yield()
	try client.close() otherwise ignore
	return await reader
end 'readOver'

function main() returns ExitCode
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let client = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise 'closedExit1'
		try listener.close() otherwise ignore
		return 1
	end 'closedExit1'
	try listener.close() otherwise ignore
	return readOver(client)
end 'main'
```
```maxoncstderr
error E3102: specs/netpoll-socket/netpoll-socket.a-socket-lent-to-a-parked-reader-cannot-be-closed-under-it.maxon:11:6: use of moved value 'client': it is lent to the coroutine of the `async` call at 9:15 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: netpoll-socket.a-cancelled-reader-leaves-its-descriptor-clean-for-the-next-socket -->
<!-- procs: 1 -->
<!-- unsupported-targets: x64-windows -->
**A SOCKET WHOSE PARKED READER WAS CANCELLED IS CLOSED WITH NOTHING STILL WAITING ON IT, SO THE NEXT SOCKET ON
THAT DESCRIPTOR STARTS CLEAN.** The first connection is lent to a reader that parks on it. `stale.cancel()` readies
that reader and waits for it to finish, which returns the socket to its owner, and only then does the owner close it.
The table slot goes on naming the closed socket's record, so `__np_pd_open` on the recycled descriptor hands the SAME
record to the next socket, and a record that still named a waiter would strand the new owner: a hang with the
deadlock detector disarmed.

⭐ **THE DESCRIPTOR REUSE IS DETERMINISTIC, NOT HOPEFUL.** POSIX requires `socket()` to return the
LOWEST-NUMBERED descriptor not currently open by the process. Every other descriptor this program holds —
the listener, and the socket the peer accepted for the first connection — was opened BEFORE the one that is
closed here, and neither `close` nor the `connect` that follows it yields, so the peer cannot release its own
in between. The closed descriptor is therefore the lowest free one when the second connection is made, and
that connection takes it.

⚠ **THE PEER MUST OUTLAST A CONNECTION THAT DIES WITHOUT SPEAKING.** The first connection is closed without ever
writing, so the peer's read of it ends with no bytes or with an error; the peer is finished only once it has ECHOED, which is the
second connection.

⚠ **THE WITNESS IS THAT THE SECOND CONNECTION'S READ COMPLETES AT ALL.** A stranded reader is not a wrong
answer, it is a thread nothing can ever wake, so the shape of the failure is the case never finishing —
the runner reports it as TIMED OUT rather than as a mismatch. The echo is asked for before it is read so that
a read on a HEALTHY socket has an answer waiting for it, which is what makes "never returned" mean the strand
and not the peer.

⚠ **THE OWNER CANCELS ONLY WHEN THE READER IS COUNTED PARKED, AND THE PEER'S OWN PARK IS COUNTED OUT FIRST.** The
peer also commits to the poller, in its `readSome` of this same connection, so a count that moved could be the
peer's. `echoUntilAnswered` publishes `peerFrom` in the statement before that `readSome`, and the owner waits until the
netpoll count has reached it; only then does the owner start the reader, whose `readNothing` publishes
`parkedFrom` before its own `readSome`, and the owner waits for that count too. Nothing else is alive to commit between
the two waits. Neither wait has a bound, so a park that never arrives is a TIMEOUT and no sleep has to outlast the
host. Each mark is a word of a section that the owner and the coroutine map, so the owner reads it without parking.

⚠ **x64-windows IS MARKED BECAUSE A SOCKET HANDLE THERE CARRIES NO LOWEST-FREE PROMISE.** The reuse this
case rests on is POSIX's rule that `socket()` returns the lowest-numbered free descriptor; Winsock says
nothing of the kind, so closing one socket and opening another there need not land on the same record and
the state this case is about would not be built.

```maxon
typealias ReadOutcome = int(0 to 3)

typealias Answered = int(0 to 1)

let MarkSection = "maxon-spec-netpoll-descriptor"

function parkedAt(marks SharedSegment) returns bool
	let mark = try marks.readWord(0) otherwise panic("the section has its word")
	if mark == 0 'notYet'
		return false
	end 'notYet'
	let parks = try Scheduler.counters().netpollBlocks as SegmentWord otherwise panic("out of range")
	return parks >= mark
end 'parkedAt'

function announce(marks SharedSegment)
	let announced = try (Scheduler.counters().netpollBlocks + 1) as SegmentWord otherwise panic("out of range")
	try marks.writeWord(0, value: announced) otherwise panic("the section has its word")
end 'announce'

// Nothing is ever sent on this connection, so this read parks and is still parked when the owner cancels.
function readNothing(mutates client TcpClient, parkedFrom SharedSegment) returns ReadOutcome
	var code = 0 as ReadOutcome
	announce(parkedFrom)
	try client.readSome(1024) otherwise (e) 'readErr'
		match e 'which'
			failed then code = 1
			closed then code = 2
			timedOut then code = 3
			secure then panic("unreachable: a plain socket's read throws no TLS failure")
			outputHeld then panic("unreachable: a socket's read throws no child's held output")
			compressed then panic("unreachable: a socket's read decompresses nothing")
		end 'which'
	end 'readErr'
	return code
end 'readNothing'

function echoUntilAnswered(mutates listener TcpListener, peerFrom SharedSegment) returns Answered
	var answered = 0 as Answered
	while answered == 0 'serving'
		var conn = try listener.accept() otherwise return 0
		announce(peerFrom)
		let heard = try conn.readSome(1024) otherwise 'unheard'
			try conn.close() otherwise ignore
			continue 'serving'
		end 'unheard'
		if heard.isEmpty() 'silent'
			try conn.close() otherwise ignore
			continue 'serving'
		end 'silent'
		_ = try conn.send(String.from(heard)) otherwise 'unsent'
			try conn.close() otherwise ignore
			return 0
		end 'unsent'
		answered = 1
		try conn.close() otherwise ignore
	end 'serving'
	return answered
end 'echoUntilAnswered'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let outcome = reuseOver(listener)
	try listener.close() otherwise ignore
	return outcome
end 'main'

function reuseOver(mutates listener TcpListener) returns ExitCode
	let peerMarks = try SharedSegment.create(MarkSection, bytes: 4096) otherwise panic("a section of its own name is published")
	try peerMarks.writeWord(0, value: 0) otherwise panic("the section has its word")
	let peerView = try SharedSegment.create(MarkSection, bytes: 4096) otherwise panic("a published section is adopted")
	let boundPort = listener.port()
	let peer = async echoUntilAnswered(listener, peerFrom: peerView)
	var first = try TcpClient.connect("127.0.0.1", port: boundPort) otherwise 'firstConnectFailed'
		peer.cancel()
		return 1
	end 'firstConnectFailed'
	let reused = reuseItsDescriptor(first, port: boundPort, peerMarks: peerMarks)
	let answered = await peer
	if answered != 1 'peer'
		panic("unreachable: the read that returned was answered by this peer")
	end 'peer'
	print(reused)
	return 0
end 'reuseOver'

function reuseItsDescriptor(consumes first TcpClient, port NetworkPort, peerMarks SharedSegment) returns String
	var first = first
	while not parkedAt(peerMarks) 'untilPeerParked'
		sleep(1)
	end 'untilPeerParked'
	let readerMarks = try SharedSegment.create(MarkSection, bytes: 4096) otherwise panic("a published section is adopted")
	let readerView = try SharedSegment.create(MarkSection, bytes: 4096) otherwise panic("a published section is adopted")
	// The word holds the peer's mark, which would answer for the reader before it has run.
	try readerMarks.writeWord(0, value: 0) otherwise panic("the section has its word")
	let stale = async readNothing(first, parkedFrom: readerView)
	while not parkedAt(readerMarks) 'untilReaderParked'
		sleep(1)
	end 'untilReaderParked'
	stale.cancel()
	try first.close() otherwise ignore
	// The lowest free descriptor is the one just closed, so this connection inherits the released record.
	var second = try TcpClient.connect("127.0.0.1", port: port) otherwise return "the second connect failed\n"
	_ = try second.send("reuse\n") otherwise 'unsent'
		try second.close() otherwise ignore
		return "the send failed\n"
	end 'unsent'
	let socketValue1 = try second.readSome(1024) otherwise 'unechoed'
		try second.close() otherwise ignore
		return "the echo never arrived\n"
	end 'unechoed'
	try second.close() otherwise ignore
	let echo = String.from(socketValue1)
	return "echoed={echo == "reuse\n"}\n"
end 'reuseItsDescriptor'
```
```stdout
echoed=true
```
```exitcode
0
```

<!-- test: netpoll-socket.a-second-reader-cannot-be-started-on-a-socket-lent-to-the-first -->
<!-- procs: 1 -->
**A SOCKET HAS ONE READER AT A TIME, BECAUSE IT HAS ONE OWNER AT A TIME.** `async readNothing(client)` lends the
socket to the coroutine that reads it until the promise is awaited or cancelled, so `readOver` reading it again in
between is a use of a lent value (E3102). Two reads of one socket are never in flight together.
```maxon
function readNothing(mutates client TcpClient) returns ExitCode
	_ = try client.readSome(1024) otherwise return 1
	return 0
end 'readNothing'

function readOver(mutates client TcpClient) returns ExitCode
	let first = async readNothing(client)
	Scheduler.yield()
	_ = try client.readSome(1024) otherwise 'beforeExit'
		first.cancel()
		return 2
	end 'beforeExit'
	return await first
end 'readOver'

function main() returns ExitCode
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var client = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise 'closedExit1'
		try listener.close() otherwise ignore
		return 1
	end 'closedExit1'
	try listener.close() otherwise ignore
	let socketResult = readOver(client)
	try client.close() otherwise ignore
	return socketResult
end 'main'
```
```maxoncstderr
error E3102: specs/netpoll-socket/netpoll-socket.a-second-reader-cannot-be-started-on-a-socket-lent-to-the-first.maxon:10:10: use of moved value 'client': it is lent to the coroutine of the `async` call at 8:14 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: netpoll-socket.a-socket-is-read-again-once-its-parked-reader-is-cancelled -->
<!-- procs: 1 -->
**ONCE A PARKED READER IS CANCELLED, ITS SOCKET IS THE OWNER'S AGAIN AND READS NORMALLY.** The reader is parked on the
socket's read direction, and `first.cancel()` ends that wait and waits for the reader to finish. The owner's own read
then parks and completes like any other: the cancelled reader left nothing published on the direction word, so the
owner's wait is the only one and the bytes the peer sends arrive whole.

⭐ **THE PARK IS A READING, NOT A SLEEP.** The owner yields once and then reads the netpoll count against the value it
read before starting the reader. A member of a strand gives it up only where it waits, yields or finishes, so the owner
runs again only once the reader has parked on the poller and the cancel lands on a parked reader. A reader that is not
parked after the yield ends the case there, naming it, and no sleep has to outlast the host.

⚠ **THE PEER SENDS ONLY AFTER THE CANCEL.** The reader cannot be the one to take the bytes, so the read that returns
them is the owner's.
```maxon
function readNothing(mutates client TcpClient) returns ExitCode
	_ = try client.readSome(1024) otherwise return 1
	return 0
end 'readNothing'

function readOver(mutates client TcpClient, mutates peer TcpClient) returns String
	let parksBefore = Scheduler.counters().netpollBlocks
	let first = async readNothing(client)
	Scheduler.yield()
	if Scheduler.counters().netpollBlocks == parksBefore 'readerNotParked'
		panic("the reader is not parked on the poller after a yield")
	end 'readerNotParked'
	first.cancel()
	_ = try peer.send("late") otherwise return "the send failed"
	let heard = try client.readSome(1024) otherwise (e) 'unheard'
		return "recv threw {e.name}"
	end 'unheard'
	return "heard={String.from(heard)}"
end 'readOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var client = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		return 2
	end 'listenerEnded'
	var peer = try listener.accept() otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		try client.close() otherwise ignore
		return 3
	end 'listenerEnded'
	print("{readOver(client, peer: peer)}\n")
	try listener.close() otherwise ignore
	try client.close() otherwise ignore
	try peer.close() otherwise ignore
	return 0
end 'main'
```
```stdout
heard=late
```
```exitcode
0
```

<!-- test: netpoll-socket.a-loopback-echo-service-accepts-and-answers -->
<!-- procs: 1 -->
**A LISTENER IN THIS PROCESS IS A PEER LIKE ANY OTHER: BIND, ACCEPT, ANSWER.** The service side of the poller
has to compose with the client side end to end — a bound listener, an `accept` that yields a socket of its
own, and a round-trip over that socket that comes back byte for byte. This is the floor every other listener
case builds on, and the one that says the two halves meet.

⚠ **THE PORT IS THE KERNEL'S TO CHOOSE.** `port: 0` takes an ephemeral one and `port()` reports it, so two
spec workers running this file at the same time cannot land on the same address — a fixed number would turn
a collision into a failure that looks like a defect.
```maxon
typealias Served = int(0 to 1)

function serveOne(mutates listener TcpListener) returns Served
	var conn = try listener.accept() otherwise return 0
	let socketValue1 = try conn.readSome(1024) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return 0
	end 'connEnded'
	let heard = String.from(socketValue1)
	_ = try conn.send(heard) otherwise 'connEnded'
		try conn.close() otherwise ignore
		return 0
	end 'connEnded'
	try conn.close() otherwise ignore
	return 1
end 'serveOne'

function roundTrip(port NetworkPort) returns bool
	let payload = "maxon loopback\n"
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return false
	_ = try client.send(payload) otherwise 'clientEnded'
		try client.close() otherwise ignore
		return false
	end 'clientEnded'
	let socketValue2 = try client.readSome(1024) otherwise 'clientEnded'
		try client.close() otherwise ignore
		return false
	end 'clientEnded'
	let answer = String.from(socketValue2)
	try client.close() otherwise ignore
	return answer == payload
end 'roundTrip'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let port = listener.port()
	let peer = async serveOne(listener)
	let echoed = roundTrip(port)
	let served = await peer
	print("echoed={echoed} served={served}\n")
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
echoed=true served=1
```
```exitcode
0
```

<!-- test: netpoll-socket.a-parked-accept-is-on-the-poller -->
<!-- procs: 1 -->
**THE PARKS ARE COUNTED ON THE ACCEPTING SIDE TOO.** A listener that answers is not yet a listener that PARKS:
an `accept` spun on in a loop, or one left inside a blocking kernel call while sysmon rescues the machine,
answers its connection just as well. The counter is the only thing that separates an accept suspended on the
poller from either of those, and the count reaching the mark the accept names is what this case reads.

⚠ **THE DIAL WAITS FIRST, SO THE ACCEPT IS MEASURED WHILE IT IS PARKED AND NOT MERELY ABOUT TO BE.** A
connection already sitting in the backlog is answered without the poller ever being involved, and the count
would then say nothing. `acceptOne` publishes `parkedFrom` in the statement before its `accept`, and the dialer
dials only once the netpoll count has reached it, as `cancel-a-parked-reader` does for a read. Nothing else can
commit to the poller until the dial, so the count moves only if the accept itself parked. The wait has no
bound, so an accept that held its machine is a TIMEOUT and no sleep has to outlast the host. The mark is a word
of a section that both coroutines map.
```maxon
typealias Served = int(0 to 1)

let ParkSection = "maxon-spec-netpoll-accept"

function parkedInAccept(parkedFrom SharedSegment) returns bool
	let mark = try parkedFrom.readWord(0) otherwise panic("the section has its word")
	if mark == 0 'notYet'
		return false
	end 'notYet'
	let parks = try Scheduler.counters().netpollBlocks as SegmentWord otherwise panic("out of range")
	return parks >= mark
end 'parkedInAccept'

function acceptOne(mutates listener TcpListener, parkedFrom SharedSegment) returns Served
	let announced = try (Scheduler.counters().netpollBlocks + 1) as SegmentWord otherwise panic("out of range")
	try parkedFrom.writeWord(0, value: announced) otherwise panic("the section has its word")
	var conn = try listener.accept() otherwise return 0
	_ = try conn.readSome(1024) otherwise 'unheard'
		try conn.close() otherwise ignore
		return 0
	end 'unheard'
	try conn.close() otherwise ignore
	return 1
end 'acceptOne'

function dialOnceParked(port NetworkPort, parkedFrom SharedSegment) returns bool
	while not parkedInAccept(parkedFrom) 'untilParkedInAccept'
		sleep(1)
	end 'untilParkedInAccept'
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return false
	_ = try client.send("knock\n") otherwise 'unsent'
		try client.close() otherwise ignore
		return false
	end 'unsent'
	try client.close() otherwise ignore
	return true
end 'dialOnceParked'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let port = listener.port()
	let acceptorView = try SharedSegment.create(ParkSection, bytes: 4096) otherwise panic("a section of its own name is published")
	try acceptorView.writeWord(0, value: 0) otherwise panic("the section has its word")
	let dialerView = try SharedSegment.create(ParkSection, bytes: 4096) otherwise panic("a published section is adopted")
	let acceptor = async acceptOne(listener, parkedFrom: acceptorView)
	let dialer = async dialOnceParked(port, parkedFrom: dialerView)
	let served = await acceptor
	let dialled = await dialer
	print("served={served} dialled={dialled}\n")
	return 0
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let outcome = exchangeOver(listener)
	try listener.close() otherwise ignore
	return outcome
end 'main'
```
```stdout
served=1 dialled=true
```
```exitcode
0
```

<!-- test: netpoll-socket.a-listener-serves-two-connections-in-turn -->
<!-- procs: 1 -->
**EACH ACCEPTED SOCKET OWNS ITS OWN DESCRIPTOR, AND THE ANSWER COMES BACK ON THE ONE THE QUESTION ARRIVED ON.**
Both connections are accepted BEFORE either is answered, so the peer holds two live sockets at once — an
`accept` that handed back the listener's own descriptor, or the previous connection's, would cross the two
payloads, and each side checking for its OWN bytes is what catches that.

⚠ **NOTHING HERE DEPENDS ON WHICH CLIENT CONNECTS FIRST.** The peer echoes whatever arrives on each socket,
so the verdict is per-connection identity and not an ordering the scheduler happens to give.
```maxon
typealias Served = int(0 to 2)

function serveBoth(mutates listener TcpListener) returns Served
	var earlier = try listener.accept() otherwise return 0
	var later = try listener.accept() otherwise 'earlierEnded'
		try earlier.close() otherwise ignore
		return 0
	end 'earlierEnded'
	var served = 0 as Served
	let socketValue1 = try earlier.readSome(1024) otherwise 'earlierEnded'
		try earlier.close() otherwise ignore
		try later.close() otherwise ignore
		return served
	end 'earlierEnded'
	let fromEarlier = String.from(socketValue1)
	_ = try earlier.send(fromEarlier) otherwise 'earlierEnded'
		try earlier.close() otherwise ignore
		try later.close() otherwise ignore
		return served
	end 'earlierEnded'
	served = served + 1
	let socketValue2 = try later.readSome(1024) otherwise 'earlierEnded'
		try earlier.close() otherwise ignore
		try later.close() otherwise ignore
		return served
	end 'earlierEnded'
	let fromLater = String.from(socketValue2)
	_ = try later.send(fromLater) otherwise 'earlierEnded'
		try earlier.close() otherwise ignore
		try later.close() otherwise ignore
		return served
	end 'earlierEnded'
	served = served + 1
	try earlier.close() otherwise ignore
	try later.close() otherwise ignore
	return served
end 'serveBoth'

function roundTrip(port NetworkPort, payload String) returns bool
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return false
	_ = try client.send(payload) otherwise 'clientEnded'
		try client.close() otherwise ignore
		return false
	end 'clientEnded'
	let socketValue3 = try client.readSome(1024) otherwise 'clientEnded'
		try client.close() otherwise ignore
		return false
	end 'clientEnded'
	let answer = String.from(socketValue3)
	try client.close() otherwise ignore
	return answer == payload
end 'roundTrip'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let port = listener.port()
	let peer = async serveBoth(listener)
	let earlier = async roundTrip(port, payload: "first payload\n")
	let later = async roundTrip(port, payload: "second payload\n")
	let earlierOk = await earlier
	let laterOk = await later
	let served = await peer
	print("earlier={earlierOk} later={laterOk} served={served}\n")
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
earlier=true later=true served=2
```
```exitcode
0
```

<!-- test: netpoll-socket.cancel-a-parked-accept -->
<!-- procs: 1 -->
**AN ACCEPT IS ENDED ON THE POLLER THE SAME WAY A READ IS.** A listener registers on the poller for
readability just as a socket does, so a coroutine suspended in `accept` is reachable by exactly the machinery
its reading sibling is — and a cancel that knows about sockets but not about listeners strands a thread nothing
can ever wake, which the exit's join then waits on forever.

⚠ **THE LISTENER MUST SURVIVE ITS CANCELLED ACCEPT.** `listener` is lent to the coroutine until the cancel, and a
cancel that took the box down with the wait would close a listener its owner gets back — `bound` asks the listener
for its port after the cancel and gets the same answer it gave before.

⚠ **THE EXIT CODE IS DISTINCTIVE ON PURPOSE.** It is produced at exactly one place, the end of `main`, so a
leaked box (99), a named abort, or a hang cannot be mistaken for the clean exit this case is about.

⚠ **THE WAIT FOR THE COUNT IS WHAT MAKES THIS A POLLER CASE.** An accept that merely yielded ahead of its
kernel call is also "not complete" and is also reachable by the cancel, so the `isComplete()` peek alone reads
green against a runtime whose listener never reached the poller at all. `stall` publishes `parkedFrom` in the
statement before its `accept` and `exchangeOver` waits until the netpoll count has reached it, as
`cancel-a-parked-reader` does; the wait has no bound, so an accept that never parks is a TIMEOUT and no sleep has
to outlast the host. The mark is a word of a section that both map.
```maxon
let cleanExit = 42

let ParkSection = "maxon-spec-netpoll-stall"

function parkedInAccept(parkedFrom SharedSegment) returns bool
	let mark = try parkedFrom.readWord(0) otherwise panic("the section has its word")
	if mark == 0 'notYet'
		return false
	end 'notYet'
	let parks = try Scheduler.counters().netpollBlocks as SegmentWord otherwise panic("out of range")
	return parks >= mark
end 'parkedInAccept'

function stall(mutates listener TcpListener, parkedFrom SharedSegment) returns ExitCode throws NetworkError
	let announced = try (Scheduler.counters().netpollBlocks + 1) as SegmentWord otherwise panic("out of range")
	try parkedFrom.writeWord(0, value: announced) otherwise panic("the section has its word")
	var discardedSocket = try listener.accept()
	try discardedSocket.close() otherwise ignore
	return 0
end 'stall'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let port = listener.port()
	let parkedFrom = try SharedSegment.create(ParkSection, bytes: 4096) otherwise panic("a section of its own name is published")
	try parkedFrom.writeWord(0, value: 0) otherwise panic("the section has its word")
	let mapped = try SharedSegment.create(ParkSection, bytes: 4096) otherwise panic("a published section is adopted")
	let acceptor = async stall(listener, parkedFrom: mapped)
	while not parkedInAccept(parkedFrom) 'untilParkedInAccept'
		sleep(1)
	end 'untilParkedInAccept'
	let stillWaiting = not acceptor.isComplete()
	acceptor.cancel()
	let stillBound = listener.port() == port
	print("dropped={stillWaiting} bound={stillBound}\n")
	return cleanExit as ExitCode
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let outcome = exchangeOver(listener)
	try listener.close() otherwise ignore
	return outcome
end 'main'
```
```stdout
dropped=true bound=true
```
```exitcode
42
```

<!-- test: netpoll-socket.a-listener-lent-to-a-parked-accept-cannot-be-closed-under-it -->
<!-- procs: 1 -->
**A LISTENER HAS ONE OWNER AT A TIME, SO NO ONE CAN CLOSE IT UNDER A PARKED ACCEPT.** `async acceptUntilClosed(listener)`
lends the listener to the coroutine that accepts on it until the promise is awaited or cancelled, so `exchangeOver`
closing it in between is a use of a lent value (E3102). A listener is closed by its owner once the accept is over,
and an accept that is no longer wanted is ended by `cancel()`.
```maxon
function acceptUntilClosed(mutates listener TcpListener) returns ExitCode
	var discardedSocket = try listener.accept() otherwise return 1
	try discardedSocket.close() otherwise ignore
	return 0
end 'acceptUntilClosed'

function exchangeOver(consumes listener TcpListener) returns ExitCode
	var listener = listener
	let acceptor = async acceptUntilClosed(listener)
	Scheduler.yield()
	try listener.close() otherwise ignore
	return await acceptor
end 'exchangeOver'

function main() returns ExitCode
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	return exchangeOver(listener)
end 'main'
```
```maxoncstderr
error E3102: specs/netpoll-socket/netpoll-socket.a-listener-lent-to-a-parked-accept-cannot-be-closed-under-it.maxon:12:6: use of moved value 'listener': it is lent to the coroutine of the `async` call at 10:17 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: netpoll-socket.a-cancelled-acceptor-does-not-start-an-accept-nothing-can-end -->
<!-- procs: 1 -->
**AN ACCEPT A CANCELLED COROUTINE OPENS IS THE SAME UNENDABLE WAIT A READ IS.** A listener registers on the
poller for readability exactly as a socket does, so a coroutine cancelled on a timer and left free to carry on
into `accept` publishes a waiter nothing will ever end — and the exit's join then waits on it forever.

⚠ **THE COROUTINE TOUCHES THE POLLER ONLY AFTER IT IS CANCELLED.** It sleeps and then accepts, so there is no
park before the cancel to read a count from: the peek is what says the acceptor was still alive when the cancel
landed, and the exit code is what says the program ended at all.

⭐ **THE ACCEPTOR SAYS WHEN IT IS ON THE TIMER, SO NO SLEEP OF `exchangeOver`'S HAS TO BE TIMED AGAINST IT.**
`stall` sets `sleeping` in the statement before its `sleep(1000)`, and `exchangeOver` yields until it reads it,
so the cancel lands with the acceptor on the timer arm. `sleeping` is a word of a section that both map.

⚠ **THE EXIT CODE IS DISTINCTIVE ON PURPOSE.** It is produced at exactly one place, the end of `main`, so a
leaked box (99), a named abort, or a hang cannot be mistaken for the clean exit this case is about.
```maxon
let cleanExit = 42

let SleepingSection = "maxon-spec-netpoll-sleeping"

function stall(mutates listener TcpListener, sleeping SharedSegment) returns ExitCode throws NetworkError
	try sleeping.writeWord(0, value: 1) otherwise panic("the section has its word")
	sleep(1000)
	var discardedSocket = try listener.accept()
	try discardedSocket.close() otherwise ignore
	return 0
end 'stall'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let port = listener.port()
	let sleeping = try SharedSegment.create(SleepingSection, bytes: 4096) otherwise panic("a section of its own name is published")
	try sleeping.writeWord(0, value: 0) otherwise panic("the section has its word")
	let mapped = try SharedSegment.create(SleepingSection, bytes: 4096) otherwise panic("a published section is adopted")
	let acceptor = async stall(listener, sleeping: mapped)
	while (try sleeping.readWord(0) otherwise panic("the section has its word")) == 0 'untilSleeping'
		Scheduler.yield()
	end 'untilSleeping'
	let stillWaiting = not acceptor.isComplete()
	acceptor.cancel()
	let stillBound = listener.port() == port
	print("dropped={stillWaiting} bound={stillBound}\n")
	return cleanExit as ExitCode
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let outcome = exchangeOver(listener)
	try listener.close() otherwise ignore
	return outcome
end 'main'
```
```stdout
dropped=true bound=true
```
```exitcode
42
```

<!-- test: netpoll-socket.a-second-accept-cannot-be-started-on-a-listener-lent-to-the-first -->
<!-- procs: 1 -->
**A LISTENER HAS ONE ACCEPTOR AT A TIME, BECAUSE IT HAS ONE OWNER AT A TIME.** `async acceptOnce(listener)` lends the
listener to the coroutine that accepts on it until the promise is awaited or cancelled, so `exchangeOver` accepting
again in between is a use of a lent value (E3102). Two accepts on one listener are never in flight together.
```maxon
function acceptOnce(mutates listener TcpListener) returns ExitCode
	var discardedSocket = try listener.accept() otherwise return 1
	try discardedSocket.close() otherwise ignore
	return 0
end 'acceptOnce'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let first = async acceptOnce(listener)
	Scheduler.yield()
	var discardedSocket = try listener.accept() otherwise 'beforeExit'
		first.cancel()
		return 2
	end 'beforeExit'
	try discardedSocket.close() otherwise ignore
	return await first
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let socketResult = exchangeOver(listener)
	try listener.close() otherwise ignore
	return socketResult
end 'main'
```
```maxoncstderr
error E3102: specs/netpoll-socket/netpoll-socket.a-second-accept-cannot-be-started-on-a-listener-lent-to-the-first.maxon:11:28: use of moved value 'listener': it is lent to the coroutine of the `async` call at 9:14 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: netpoll-socket.a-second-bind-of-a-live-port-is-refused -->
<!-- procs: 1 -->
**A LIVE LISTENER OWNS ITS PORT, AND THE SECOND BIND SAYS SO BY NAME.** A `bind` that quietly succeeded onto a
port already being listened on would split the backlog between two listeners and make which one accepts a
given connection a matter of luck. The refusal is the contract, and it has to arrive as a `NetworkError` the
program can match on rather than as a listener that answers nothing.

⚠ **THE PORT IS THE ONE THE KERNEL GAVE, NOT ONE THIS CASE PICKED.** Binding `0` and reading `port()` back is
what makes "already in use" mean this program's own listener and not another worker's.

⚠ The `default` arm says *unreachable*, and it has to say so with `panic`: a `default throws` in a match whose
error has nowhere to go is silently discarded.
```maxon
function main() returns ExitCode
	let listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let port = listener.port()
	var refused = false
	if let second = try TcpListener.bind("127.0.0.1", port: port) 'bound'
		try second.close() otherwise ignore
	end 'bound' else (e) 'again'
		match e 'which'
			bindFailed then refused = true
			default panic("unreachable: a port this process is already listening on can only refuse a bind")
		end 'which'
	end 'again'
	print("refused={refused}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
refused=true
```
```exitcode
0
```

<!-- test: netpoll-socket.an-accept-deadline-fires -->
<!-- procs: 1 -->
```maxon
let deadlineMs = 300

let clockSlackMs = 20

function connectOnce(port NetworkPort) returns ExitCode
	let client = try TcpClient.connect("127.0.0.1", port: port) otherwise return 1
	try client.close() otherwise ignore
	return 0
end 'connectOnce'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	try listener.setAcceptDeadline(deadlineMs) otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		return 2
	end 'listenerEnded'
	var fired = false
	let start = Clock.nowMs()
	if let early = try listener.accept() 'early'
		try early.close() otherwise ignore
	end 'early' else (e) 'acceptErr'
		match e 'check'
			timedOut then fired = true
			default panic("unreachable: nobody connects, so only the accept deadline can end this accept")
		end 'check'
	end 'acceptErr'
	let tookMs = Clock.elapsedMs(start)
	try listener.setAcceptDeadline(0) otherwise 'listenerEnded'
		try listener.close() otherwise ignore
		return 3
	end 'listenerEnded'
	let peer = async connectOnce(listener.port())
	let accepted = try listener.accept() otherwise 'cancelled28'
		peer.cancel()
		try listener.close() otherwise ignore
		return 4
	end 'cancelled28'
	try accepted.close() otherwise ignore
	let connected = await peer
	print("timedOut={fired} notEarly={(try tookMs + clockSlackMs otherwise panic("out of range")) >= deadlineMs} servedAfterClearing={connected == 0}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
timedOut=true notEarly=true servedAfterClearing=true
```
```exitcode
0
```

<!-- test: netpoll-socket.shutting-down-the-write-side-ends-the-peers-reads-and-leaves-its-own -->
<!-- procs: 1 -->
**`shutdownWrite` ENDS ONE DIRECTION AND ONLY ONE.** The peer's next read sees the end of the stream, the peer can
still send, and the side that shut its writes still reads what arrives. The server's lingering close stands on all
three and reports none of them, so a wrong call or a missing import on a lane is invisible anywhere else.
```maxon
function halfClosed(mutates listener TcpListener) returns String
	var conn = try listener.accept() otherwise return "accept-failed"
	_ = try conn.send("before") otherwise 'unsent'
		try conn.close() otherwise ignore
		return "send-failed"
	end 'unsent'
	try conn.shutdownWrite() otherwise (e) 'unshut'
		try conn.close() otherwise ignore
		return "shutdown threw {e.name}"
	end 'unshut'
	let heard = try conn.readSome(1024) otherwise (e) 'unheard'
		try conn.close() otherwise ignore
		return "recv threw {e.name}"
	end 'unheard'
	try conn.close() otherwise ignore
	return "heard={String.from(heard)}"
end 'halfClosed'

function nextRead(mutates client TcpClient) returns String
	let read = try client.readSome(1024) otherwise (e) 'unread'
		return e.name
	end 'unread'
	if read.isEmpty() 'ended'
		return "ended"
	end 'ended'
	return String.from(read)
end 'nextRead'

function exchangeOver(mutates listener TcpListener) returns ExitCode
	let boundPort = listener.port()
	let peer = async halfClosed(listener)
	var client = try TcpClient.connect("127.0.0.1", port: boundPort) otherwise 'cancelled36'
		peer.cancel()
		return 2
	end 'cancelled36'
	let first = nextRead(client)
	let ended = nextRead(client)
	_ = try client.send("after") otherwise 'cancelled40'
		peer.cancel()
		try client.close() otherwise ignore
		return 4
	end 'cancelled40'
	let served = await peer
	try client.close() otherwise ignore
	print("first={first} then={ended}\n")
	print("{served}\n")
	return 0
end 'exchangeOver'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let outcome = exchangeOver(listener)
	try listener.close() otherwise ignore
	return outcome
end 'main'
```
```stdout
first=before then=ended
heard=after
```
```exitcode
0
```

<!-- test: netpoll-socket.error.a-socket-passed-on-after-its-close-is-refused -->
Once a socket is closed there is nothing left to shut: `close` consumes it, so passing it to a function that shuts its writes afterwards reads a moved value.
```maxon
function shutdownOutcome(mutates conn TcpClient) returns String
	try conn.shutdownWrite() otherwise (e) 'refused'
		return "threw {e.name}"
	end 'refused'
	return "returned"
end 'shutdownOutcome'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	var client = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise 'refused'
		try listener.close() otherwise ignore
		return 2
	end 'refused'
	try client.close() otherwise ignore
	print("shutdown after close {shutdownOutcome(client)}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:16:47: use of moved value 'client': its ownership moved to a destructor
```

<!-- test: netpoll-socket.a-connection-reset-before-it-is-accepted-leaves-the-listener-serving -->
<!-- procs: 1 -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

typealias AcceptRound = int(0 to 8)

let AcceptRounds = 8 as AcceptRound

let Greeting = "hello"

function resetBeforeAccept(port NetworkPort) returns bool
	var argv = StringArray.create(0)
	#if os(Windows)
		argv.push("-NoProfile")
		argv.push("-Command")
		argv.push("$s = New-Object System.Net.Sockets.Socket([System.Net.Sockets.AddressFamily]::InterNetwork, [System.Net.Sockets.SocketType]::Stream, [System.Net.Sockets.ProtocolType]::Tcp); $s.LingerState = New-Object System.Net.Sockets.LingerOption($true, 0); $s.Connect('127.0.0.1', {port}); $s.Close()")
		let helper = Executable.name("powershell")
	#else
		argv.push("-MSocket")
		argv.push("-e")
		argv.push("socket(my $s, PF_INET, SOCK_STREAM, 0) or die; setsockopt($s, SOL_SOCKET, SO_LINGER, pack(\"ii\", 1, 0)) or die; connect($s, pack_sockaddr_in({port}, inet_aton(\"127.0.0.1\"))) or die; close($s)")
		let helper = Executable.name("perl")
	#endif
	let res = try MxSubprocess.run(helper, arguments: argv, deadline: childRunDeadlineMs) otherwise return false
	return res.succeeded()
end 'resetBeforeAccept'

function greet(port NetworkPort) returns ExitCode
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise return 1
	_ = try client.send(Greeting) otherwise 'clientEnded'
		try client.close() otherwise ignore
		return 2
	end 'clientEnded'
	try client.close() otherwise ignore
	return 0
end 'greet'

function greetingOf(mutates conn TcpClient) returns String
	let read = try conn.readSome(1024) otherwise (e) 'unread'
		return e.name
	end 'unread'
	return String.from(read)
end 'greetingOf'

function serveTheGreeting(mutates listener TcpListener) returns String
	for round in 0 upto AcceptRounds 'eachAccept'
		var conn = try listener.accept() otherwise (e) 'refused'
			if e == NetworkError.acceptInterrupted 'retriable'
				continue
			end 'retriable'
			return "ended by {e.name} in round {round}"
		end 'refused'
		let heard = greetingOf(conn)
		try conn.close() otherwise ignore
		if heard == Greeting 'theGreeting'
			return "served"
		end 'theGreeting'
	end 'eachAccept'
	return "no greeting in {AcceptRounds} accepts"
end 'serveTheGreeting'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 1
	let reset = resetBeforeAccept(listener.port())
	let peer = async greet(listener.port())
	let outcome = serveTheGreeting(listener)
	let greeted = await peer
	print("reset={reset} {outcome} greeted={greeted == 0}\n")
	try listener.close() otherwise ignore
	return 0
end 'main'
```
```stdout
reset=true served greeted=true
```
```exitcode
0
```

<!-- test: netpoll-socket.an-accept-out-of-descriptors-is-retriable -->
<!-- procs: 1 -->
<!-- unsupported-targets: x64-windows -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

typealias HeldCount = int(0 to 256)

let HeldLimit = 256

let DescriptorLimit = "ulimit -n 64 && exec \"$0\" child"

let RanOut = "ran-out"

function acceptOutcome(mutates listener TcpListener) returns String
	let conn = try listener.accept() otherwise (e) 'refused'
		return e.name
	end 'refused'
	try conn.close() otherwise ignore
	return "accepted"
end 'acceptOutcome'

function fillThenProbe(mutates listener TcpListener, depth HeldCount) returns String
	if depth >= HeldLimit 'neverRanOut'
		return "filled=false"
	end 'neverRanOut'
	let client = try TcpClient.connect("127.0.0.1", port: listener.port()) otherwise return RanOut
	let below = fillThenProbe(listener, depth: depth + 1)
	if below != RanOut 'probedBelow'
		try client.close() otherwise ignore
		return below
	end 'probedBelow'
	let first = acceptOutcome(listener)
	try client.close() otherwise ignore
	let second = acceptOutcome(listener)
	return "filled=true first={first} second={second}"
end 'fillThenProbe'

function outOfDescriptors() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise return 5
	print("{fillThenProbe(listener, depth: 0)}\n")
	try listener.close() otherwise ignore
	return 0
end 'outOfDescriptors'

function main() returns ExitCode
	if CommandLine.args().count() > 1 'theChild'
		return outOfDescriptors()
	end 'theChild'
	let exe = try Process.executablePath() otherwise return 2
	var argv = StringArray.create(0)
	argv.push("-c")
	argv.push(DescriptorLimit)
	argv.push(exe.path)
	let res = try MxSubprocess.run(Executable.name("sh"), arguments: argv, deadline: childRunDeadlineMs) otherwise return 3
	print(res.stdout)
	return 0 if res.succeeded() else 4
end 'main'
```
```stdout
filled=true first=acceptInterrupted second=accepted
```
```exitcode
0
```

