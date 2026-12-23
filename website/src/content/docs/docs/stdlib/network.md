---
title: Networking
description: TCP clients and listeners, the HTTP client, and URLs.
sidebar:
  order: 5
---

## TcpClient

`TcpClient` is a TCP connection over IPv4 or IPv6. It is noncopyable and has a destructor, `close()`, so it cannot be
dropped: a program ends every `TcpClient` by calling `close()` on it, or by moving it to something that does (E3919
otherwise). A connection moves into a [service](/docs/language/async/#services--spawn), a message or a reply, and the
receiving green thread reads and writes it; the network poller wakes that thread wherever it runs. The same holds for a
`TcpListener` and a `TlsStream`.

A host holding a colon is a bare IPv6 literal (`::1`, `2001:db8::7`, `::ffff:192.0.2.1`; no brackets and no
zone id) and connects over an IPv6 socket, an IPv4-mapped one as its IPv4 address; one outside the address
grammar throws `resolveFailed`. A dotted quad connects over IPv4. Any other host is a name, which resolves to
every address it has, IPv4 and IPv6.

`connect` dials the addresses as Go's `Dialer` does (`dialParallel`): they are split by the family of the first
address, the first family's addresses are tried in turn, and the other family's start 300 ms later, or at once
when the first family has failed. The first connection made is kept and the other attempt is ended. A
`deadlineMs` bounds the resolution and the whole dial together, and each address of several is given an equal
share of what is left, at least 2 s while the deadline allows it (Go's `partialDeadline`). Where no connection
is made, the first error of the first family decides what `connect` throws. `TcpListener.bind` binds the first
IPv4 address of a name, else its first address.

Available on `x64-windows`, `arm64-macos`, `arm64-linux` and `x64-linux`; refused at compile time (E3104) on
`wasm32-wasi`. Windows and macOS resolve host names through the platform resolver (`GetAddrInfoW` and
`getaddrinfo`, asked for both address families), which returns every address the name has, in the order the
system gives them; on Windows a call that fails with `WSATRY_AGAIN` is made again, up to two calls within 5 s.
A call of the platform resolver is not bounded by a deadline. On Windows a non-ASCII host name reaches the
resolver in its Unicode form, and Windows applies IDNA to it; the other targets hand the name's UTF-8 bytes to
their resolver as they are.

The two Linux targets link no libc and resolve with a built-in copy of Go's own resolver (the pure-Go resolver
of package `net`):

- **Sources.** The `hosts` line of `/etc/nsswitch.conf` gives the order of `/etc/hosts` and DNS: files, then
  DNS where the file or the line is missing, and a source other than `files` and `dns` reads as DNS. A name
  lists every IPv4 and IPv6 address of the `/etc/hosts` lines that carry it.
- **Configuration.** `/etc/resolv.conf` is read at each lookup: at most 3 `nameserver` lines, each an IPv4 or
  an IPv6 address (127.0.0.1 and `::1` where it names none), the last `search` or `domain` line (the domain
  part of the machine's name where it has none), and the options `ndots:`, `timeout:`, `attempts:`, `rotate`,
  `single-request`, `use-vc` and `trust-ad`.
- **Names.** A name that ends in a dot is asked as it is. Any other is asked as it is first when it holds
  `ndots` dots or more (1 by default), then with each search suffix, and as it is last when it holds fewer: a
  name with no dot is completed by the search list before it is asked alone. DNS is not asked for a name that
  ends in `.onion`.
- **Queries.** `A` and `AAAA` are asked at once (one after the other with `single-request`), each with a random
  ID and an EDNS0 record that advertises 1232 bytes. A query goes out over UDP and, when the answer is
  truncated, again over TCP; with `use-vc` it goes over TCP alone. Each exchange ends after the configuration's
  `timeout` (5 s by default) or at the caller's deadline, whichever comes first, and the servers are asked in
  turn, up to `attempts` times (2 by default). A server that answers with a failure code, or with a referral
  that holds no answer, is followed by the next server; a name that does not exist stops the servers being
  asked for that name. The first name of the list that has any address ends the lookup, and a family that
  fails beside the other's addresses is no failure.
- **Order.** The addresses are sorted by RFC 6724 over the source address each would be reached from on this
  machine, so a destination with no route follows those that have one, and a name with only an `AAAA` record
  is reached over IPv6.

The Linux resolver differs from Go's in four ways: it does not cache the two files, which it reads at each
lookup; it leaves out an IPv6 address whose zone names an interface (`fe80::1%eth0`), and keeps one whose zone
is a number; it does not follow `CNAME` records, using the address records that a recursive server puts in the
same answer; and it always sends the EDNS0 record.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TcpClient.connect(host String, port NetworkPort, deadlineMs SocketDeadlineMs = 0)` | `TcpClient` | `NetworkError` | Resolve `host` and dial every address it has (above). `resolveFailed` or `connectFailed`, or `timedOut` when the resolution and the dial together take longer than `deadlineMs`; `0` waits with no deadline. |
| `TcpClient.adopt(socket)` | `TcpClient` | — | Wrap an already-connected socket; how `TcpListener.accept()` returns its connections. |
| `send(data String)` | `int(0 to u64.max)` | `NetworkError` | Send every byte, looping over partial sends; returns the byte count. |
| `readSome(most ReadCapacity)` | `ByteArray` | `StreamError` | Between one and `most` bytes, and an empty array once the peer has closed: the client is a [`ByteSource`](/docs/stdlib/io/#stream), and `StreamReader.over(client)` reads lines and exact counts from it. A read past the read deadline throws `timedOut`, and an OS error `failed(reason)`. |
| `setReadDeadline(milliseconds SocketDeadlineMs)` | — | `NetworkError` | Make a read that waits longer than this throw `StreamError.timedOut`. Measured from this call; `0` clears it. |
| `setWriteDeadline(milliseconds SocketDeadlineMs)` | — | `NetworkError` | Make a send that waits longer than this throw `timedOut`. A send goes to the OS in 1 MiB slices, so the deadline also ends a large send to a peer that has stopped reading. |
| `shutdownWrite()` | — | `NetworkError` | Stop sending: the peer reads end-of-stream while this side can still read. |
| `close(destructs self)` | — | `NetworkError` | Close the connection and end the value. |
| `setKeepAlivePeriod(milliseconds KeepAlivePeriodMs)` | — | `NetworkError` | Probe the peer once the connection has been idle for `milliseconds`, rounded up to a whole second, and then every 15 s, ending the connection after 9 probes go unanswered; `0` turns keepalive off. `connectionClosed` where the system refuses the option. |
| `sendPair(head String, body String)` | `BytePos` | `NetworkError` | Send all of `head` and then all of `body`, in one vectored send where the socket takes them, and give the byte count. `timedOut` once the write deadline passes, `connectionClosed` where the peer is gone. |
| `sendFile(consumes reader FileStreamReader, deadlineMs SocketDeadlineMs)` | `BytePos` | `NetworkError` | Send the rest of an open file, what its reader holds unread and then the file from where it is, by the system's file send, a slice at a time, each under a write deadline of `deadlineMs` (`0` for none); the file is closed whether or not the send succeeds. `timedOut` past a slice's deadline, `connectionClosed` where the peer is gone, `sendFailed` otherwise. |

A deadline setter and `shutdownWrite` throw `connectionClosed` when the socket is already closed.

A service reads and writes a connection by readiness, without a green thread of its own: it arms the socket with a message that the service's handle posts, handles the message by calling the members that never wait, and arms the socket again when one would. An edge that came before the arm posts the message at once, a message may arrive when there is nothing to take, and a call that waits (`readSome`, `send`) ends the arm of its mode first. A `close` ends the arm, and its message is never handled.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `notifyReadable(consumes message PostedMessage)` | — | — | Post `message` to its service once the connection may have bytes to read, or has ended: once, until it is armed again. |
| `notifyWritable(consumes message PostedMessage)` | — | — | Post `message` to its service once the connection may take bytes again: once, until it is armed again. |
| `readAvailable(most ReadCapacity)` | `ReadAttempt` | `StreamError` | Read up to `most` bytes that have come, never waiting: `wouldBlock` where none have, `ended` once the peer has ended its sending. |
| `readAvailableInto(mutates buffer ByteArray, most ReadCapacity)` | `ReadInto` | `StreamError` | `readAvailable` into `buffer`, after the bytes it holds: it grows to hold them where it must, and otherwise nothing is allocated. `read(count)` gives the bytes added. |
| `trySend(data String)` | `BytePos` | `NetworkError` | Send what the connection takes of `data` now, never waiting, and give the count: `0` where it takes none, which `notifyWritable` waits out. |

| Type | Definition |
|------|------------|
| `KeepAlivePeriodMs` | `int(0 to 32767000)`: the idle time before the first keepalive probe, in milliseconds, `0` meaning no keepalive; 32767 s is the most Linux takes. |

`NetworkPort` is `int(0 to 65535)`. Port `0` asks `TcpListener.bind` for any free port; a live connection
always has a nonzero one. `SocketDeadlineMs` is `int(0 to 4294967295)`, the milliseconds a deadline setter takes.
`ReadCapacity` is `int(1 to i64.max)`: an empty read is how a closed peer is reported, so a read asks for at
least one byte.

### NetworkError

```maxon
enum NetworkError implements Error
	resolveFailed
	connectFailed
	sendFailed
	connectionClosed
	timedOut
	bindFailed
	acceptFailed
	acceptInterrupted
end 'NetworkError'
```

| Case | Meaning |
|------|---------|
| `resolveFailed` | The host name did not resolve. An empty host, or one holding a NUL byte, is always this, for `connect` and `bind` alike |
| `connectFailed` | The connection was refused or could not be made |
| `sendFailed` | The OS reported an error |
| `connectionClosed` | The peer closed the connection, or the socket is closed |
| `timedOut` | A connect, write or accept deadline expired |
| `bindFailed` | The address or port could not be bound |
| `acceptFailed` | The listener can accept nothing more: it is closed, or the OS refused it for good |
| `acceptInterrupted` | The OS refused one connection, for example with the process out of descriptors; the listener can take the next |

These also arise without any OS error: a coroutine whose promise has been dropped or `cancel()`ed throws the
variant of the next operation that would wait on a far end rather than starting it — see
[Cancellation and Dropped Promises](/docs/language/async/#cancellation-and-dropped-promises). `close()` is
unaffected.

### ReadAttempt

What a read that never waits found: bytes, nothing yet, or the end of the peer's sending.

```maxon
union ReadAttempt
	bytes(data ByteArray)
	wouldBlock
	ended
end 'ReadAttempt'
```

### ReadInto

What a read into a lent buffer found: the count of bytes added after the buffer's own, nothing yet, or the end of the peer's sending.

```maxon
union ReadInto
	read(count Count)
	wouldBlock
	ended
end 'ReadInto'
```

## TcpListener

`TcpListener` is a listening socket. It has no `send` or `readSome`; `accept()` returns a `TcpClient` for each
connection. `accept()` parks its green thread until a connection arrives, so a waiting server blocks no OS
thread. It is ended by `close()`, as a `TcpClient` is. Same targets as `TcpClient`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TcpListener.bind(host String, port NetworkPort)` | `TcpListener` | `NetworkError` | Bind and listen. Port `0` takes any free port. A name binds its first IPv4 address, else its first address. A bare IPv6 literal such as `::1` binds an IPv6 socket, as `TcpClient.connect` reads one. |
| `port()` | `NetworkPort` | — | The bound port, as the OS reports it. |
| `accept()` | `TcpClient` | `NetworkError` | The next connection. Throws `timedOut` past the accept deadline, `acceptInterrupted` when the OS refused one connection, and `acceptFailed` when the listener is closed or has failed. |
| `setAcceptDeadline(milliseconds SocketDeadlineMs)` | — | `NetworkError` | Make an `accept()` still waiting `milliseconds` after this call throw `timedOut`; `0` clears it. Throws `acceptFailed` when the listener is closed. |
| `close(destructs self)` | — | `NetworkError` | Stop listening, release the port and end the value. |
| `notifyAcceptable(consumes message PostedMessage)` | — | — | Post `message` to its service once a connection may be waiting to be accepted: once, until it is armed again, as [`TcpClient`](#tcpclient) arms a read. |
| `tryAccept()` | `AcceptAttempt` | `NetworkError` | The next connection, never waiting: `wouldBlock` where none is waiting. `acceptFailed` when the listener can accept nothing more. |

`SO_REUSEADDR` is not set, so binding a port a live listener holds throws `bindFailed`.

```maxon
function echoOnce(mutates listener TcpListener)
	var conn = try listener.accept() otherwise panic("accept failed")
	let data = try conn.readSome(1024) otherwise panic("read failed")
	_ = try conn.send(String.from(data)) otherwise panic("send failed")
	try conn.close() otherwise panic("close failed")
end 'echoOnce'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind failed")
	let port = listener.port()
	let server = async echoOnce(listener)
	var client = try TcpClient.connect("127.0.0.1", port: port) otherwise panic("connect failed")
	try client.setReadDeadline(5000) otherwise panic("deadline failed")
	_ = try client.send("ping") otherwise panic("send failed")
	let reply = try client.readSome(1024) otherwise panic("read failed")
	try client.close() otherwise panic("close failed")
	await server
	try listener.close() otherwise panic("close failed")
	print("{String.from(reply)}\n")
	return 0
end 'main'
```

Output: `ping`.

### AcceptAttempt

What an accept that never waits found: a connection, or none yet.

```maxon
union AcceptAttempt
	accepted(client TcpClient)
	wouldBlock
end 'AcceptAttempt'
```

## TlsClient

`TlsClient` connects to a TLS server: it opens a `TcpClient` connection, runs the handshake and returns a
[`TlsStream`](#tlsstream) that reads and writes the decrypted bytes. TLS 1.3 and TLS 1.2 are enabled; the suites
are ChaCha20-Poly1305, AES-128-GCM and AES-256-GCM (TLS 1.2 with ECDHE and an ECDSA or RSA certificate), over
X25519 and secp256r1. The server's chain is verified for the name the client connects to, against the operating
system's trust unless `TlsClientOptions` names others. Available on `x64-windows`, `arm64-macos`,
`arm64-linux` and `x64-linux`; refused at compile time (E3104) on `wasm32-wasi`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TlsClient.connect(host String, port NetworkPort, options TlsClientOptions = TlsClientOptions.create(), dialDeadlineMs SocketDeadlineMs = 0)` | `TlsStream` | `TlsError` | Resolve `host`, connect, handshake. `dialDeadlineMs` bounds the resolution and the dial together, as `TcpClient.connect`'s `deadlineMs` does: one that takes longer throws `timedOut`; `0` waits with no deadline. The handshake is bounded by the options' [handshake deadline](#tlsclientoptions), and one that outlasts it throws `handshakeTimedOut`. A failure after the connection was made closes it. |

The name the certificate is verified for, and the server name sent in the ClientHello, is `host`; `setServerName`
replaces it. An IP address literal is verified against the certificate's IP addresses, and no server name is
sent for it. A client that gets the server's alert, or sends one, throws the matching [`TlsError`](#tlserror).

### TlsClientOptions

`TlsClientOptions.create()` holds the defaults: the system's trust, TLS 1.3 and TLS 1.2, no ALPN protocol, no
client certificate, the server name of the host, a 30 s handshake deadline, the current time. A setter returns
nothing and replaces what the option held. A configuration that no handshake could use is refused where it is set.

| Member | Throws | Description |
|--------|--------|-------------|
| `TlsClientOptions.create()` | — | The defaults. |
| `setTrustedRoots(roots RootCertificates)` | `TlsError` | The DER roots a server's chain must end in, in place of the system's. An empty list is `invalidConfiguration`. |
| `setServerName(name String)` | `TlsError` | The name to verify and to send, in place of the host. An empty name is `invalidConfiguration`. |
| `setProtocols(protocols TlsProtocolArray)` | `TlsError` | The versions to offer, `TlsProtocol.tls13` and `TlsProtocol.tls12`. An empty array is `invalidConfiguration`. |
| `setCipherSuites(suites TlsCipherSuiteArray)` | `TlsError` | The cipher suites to offer, in order of preference, in place of the defaults. An empty array is `invalidConfiguration`; a suite of a version that is not offered is not sent. |
| `setApplicationProtocols(names StringArray)` | `TlsError` | The ALPN protocol names to offer, in order. A name of no bytes or of more than 255 is `invalidConfiguration`. |
| `setIdentity(identity TlsIdentity)` | — | The certificate chain and key to present when the server asks for a client certificate. |
| `setHandshakeDeadline(milliseconds SocketDeadlineMs)` | — | How long the handshake may take, from when `connect` starts it, before `connect` throws `handshakeTimedOut`; `0` waits with no deadline. |
| `setVerificationTime(seconds UnixSeconds)` | — | The Unix time certificates are checked at, in place of the clock. |

On Linux the library verifies the chain against system roots on disk. macOS and Windows use the platform verifier
(`SecTrustEvaluateWithError` or crypt32's chain engine and SSL policy) unless `SSL_CERT_FILE` or `SSL_CERT_DIR` selects
roots on disk.

When several connections need roots from disk before the process has cached them, each reads them independently.
The process keeps the first result, including a failure, and later connections reuse it. When the system's trust
cannot be read, `connect` throws `trustStoreUnavailable` after the connection was made. A message body may make a
TLS connection or an `HttpClient` request.

```maxon
function main() returns ExitCode
	var options = TlsClientOptions.create()
	try options.setApplicationProtocols(["h2", "http/1.1"]) otherwise return 1
	var stream = try TlsClient.connect("example.com", port: 443, options: options) otherwise return 2
	_ = try stream.send("GET / HTTP/1.1\r\nHost: example.com\r\nConnection: close\r\n\r\n") otherwise panic("send failed")
	let head = try stream.readSome(4096) otherwise panic("read failed")
	stream.close()
	print(String.from(head))
	return 0
end 'main'
```

## TlsListener

`TlsListener` accepts TLS connections: a `TcpListener` whose `accept()` returns a [`TlsStream`](#tlsstream) as
soon as the TCP connection is accepted, and the stream runs the server handshake on its first use. The server presents the chain and key of a [`TlsIdentity`](#tlsidentity). It enables TLS 1.3
and TLS 1.2 and chooses by its own preference: ChaCha20-Poly1305 first, then AES-128-GCM, then AES-256-GCM, and for
ALPN the first of its protocols the client lists. Same targets as `TlsClient`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TlsListener.bind(host String, port NetworkPort, options TlsServerOptions)` | `TlsListener` | `TlsError` | Bind and listen. Port `0` takes any free port. `bindFailed` when the address cannot be bound. |
| `port()` | `NetworkPort` | — | The bound port. |
| `accept()` | `TlsStream` | `TlsError` | The next connection, before its handshake. The handshake's errors surface from the stream's first `send`, `readSome` or `handshake()`, and the listener goes on accepting; `acceptFailed` when the listener is closed or has failed. |
| `setAcceptDeadline(milliseconds SocketDeadlineMs)` | — | `TlsError` | Make an `accept()` still waiting for a connection `milliseconds` after this call throw `timedOut`; `0` clears it. |
| `close(destructs self)` | — | — | Stop listening and end the listener. |

The handshake runs on the stream's first `send`, `readSome`, `shutdownWrite` or `handshake()`, under the options'
handshake deadline (30 s by default), so a client that connects and then stalls holds only its own stream. A server
that accepts in a loop and moves each stream into a service of its own (a `spawn`ed one) answers other
clients meanwhile.

### TlsServerOptions

| Member | Throws | Description |
|--------|--------|-------------|
| `TlsServerOptions.create(identity TlsIdentity)` | — | The chain and key the server presents, TLS 1.3 and TLS 1.2, no ALPN protocol, no client authentication, a 30 s handshake deadline, the current time. |
| `setProtocols(protocols TlsProtocolArray)` | `TlsError` | The versions to accept. An empty array is `invalidConfiguration`. |
| `setCipherSuites(suites TlsCipherSuiteArray)` | `TlsError` | The cipher suites to accept, in order of preference, in place of the defaults. An empty array is `invalidConfiguration`. |
| `setApplicationProtocols(names StringArray)` | `TlsError` | The ALPN protocols, in order of preference. A client that offers ALPN and none of them is refused with `no_application_protocol`; a client that offers none is accepted without one. |
| `requestClientCertificates(roots RootCertificates)` | `TlsError` | Ask clients for a certificate. One that is presented must chain to `roots` for the client authentication purpose, or the handshake ends; a client that presents none is accepted. |
| `requireClientCertificates(roots RootCertificates)` | `TlsError` | The same, and a client that presents none is refused with `certificate_required` (TLS 1.3) or `handshake_failure` (TLS 1.2). No roots is `invalidConfiguration`. |
| `setHandshakeDeadline(milliseconds SocketDeadlineMs)` | — | How long a connection's handshake may take, from its first `send`, `readSome` or `handshake()`, before that call throws `handshakeTimedOut`; `0` waits with no deadline. |
| `setVerificationTime(seconds UnixSeconds)` | — | The Unix time client certificates are checked at, in place of the clock. |

With client certificates asked for, the CertificateRequest names the subjects of `roots`.

```maxon
function serve(mutates listener TlsListener)
	var stream = try listener.accept() otherwise panic("accept failed")
	let request = try stream.readSome(4096) otherwise panic("read failed")
	_ = try stream.send("echo:{String.from(request)}") otherwise panic("send failed")
	stream.close()
end 'serve'

function main() returns ExitCode
	let chain = "-----BEGIN CERTIFICATE-----\n...\n-----END CERTIFICATE-----\n"
	let key = "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n"
	let identity = try TlsIdentity.fromPem(chain, key: key) otherwise return 1
	var listener = try TlsListener.bind("127.0.0.1", port: 8443, options: TlsServerOptions.create(identity)) otherwise return 2
	serve(listener)
	listener.close()
	return 0
end 'main'
```

### TlsIdentity

A `TlsIdentity` is a certificate chain and the private key of its first certificate: what a server presents and
what a client presents to a server that asks. The certificates are DER, the leaf first. The key is accepted as
PKCS #8 (P-256, P-384, Ed25519 or RSA), SEC1 `ECPrivateKey` (P-256 or P-384) or PKCS #1 `RSAPrivateKey`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `TlsIdentity.fromDer(chain ByteArrays, key ByteArray)` | `TlsIdentity` | `TlsError` | `invalidCertificate` for an empty chain or a first certificate that is not X.509; `invalidPrivateKey` for a key that cannot be read (an element left after it, an EC scalar that is zero or not below the curve order, an RSA modulus outside 2048 to 4096 bits, a SEC1 curve that differs from the PKCS #8 one) or whose public key is not the first certificate's. |
| `TlsIdentity.fromPem(certificates String, key String)` | `TlsIdentity` | `TlsError` | The `CERTIFICATE` blocks of `certificates`, in order, and the first `PRIVATE KEY`, `EC PRIVATE KEY` or `RSA PRIVATE KEY` block of `key`, which may be the same text. `invalidPem` for text that is not PEM or a `key` with no key block. |

## TlsStream

`TlsStream` is a TLS connection, the one `TlsClient.connect` and `TlsListener.accept()` return. `connect` returns an
established stream; a stream from `accept()` runs its handshake on its first `send`, `readSome` or `shutdownWrite`, or on
`handshake()`. It is used from one green thread at a time, through a `var`. `send`, `readSome` and the deadlines follow `TcpClient`; the
bytes are the application data, and a write is split into records of at most 16 KiB.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `send(data String)`, `sendBytes(data ByteArray)` | `BytePos` | `TlsError` | Send every byte; returns the count. `closed` after `close` or `shutdownWrite`. A send that fails part-way, at its write deadline or on a transport error, fails the write side for good: this call throws the failure and every later `send` and `shutdownWrite` throws the same one, because the peer may hold part of a record. |
| `handshake()` | — | `TlsError` | Run the handshake if it has not run; a stream whose handshake has completed returns at once. `send`, `readSome` and `shutdownWrite` run it first. A failure is thrown here, closes the connection, and every later call throws `closed`. |
| `readSome(most ReadCapacity)` | `ByteArray` | `StreamError` | Between one and `most` bytes of application data; the stream is a [`ByteSource`](/docs/stdlib/io/#stream). After the peer's close_notify and the data before it, an empty array; a TCP connection that ends without one throws `secure(truncated)`. `timedOut` past the read deadline, `closed` once the stream is closed, and `secure(error)` for every other `TlsError`, a failed handshake included. |
| `protocol()` | `TlsProtocol` | `TlsError` | `tls13` or `tls12`, whichever was negotiated. `handshakePending` until the handshake has completed. |
| `cipherSuite()` | `TlsCipherSuite` | `TlsError` | `tls13(suite)` with a `Tls13CipherSuite`, or `tls12(suite)` with a `Tls12CipherSuite`. `handshakePending` until the handshake has completed. |
| `applicationProtocol()` | `TlsApplicationProtocol` | `TlsError` | `negotiated(name)` or `unnegotiated`. `handshakePending` until the handshake has completed. |
| `peerCertificates()` | `ByteArrays` | `TlsError` | The chain the peer presented, DER, in the order sent: the server's for a client, the client's (none when it presented none) for a server. `handshakePending` until the handshake has completed. |
| `setReadDeadline(milliseconds SocketDeadlineMs)` | — | `TlsError` | A read that waits longer than this throws `timedOut`; the stream stays usable. Measured from this call; `0` clears it. Set before the handshake has completed, it applies from the moment the handshake completes. `closed` once the stream is closed. |
| `setWriteDeadline(milliseconds SocketDeadlineMs)` | — | `TlsError` | A write that cannot finish within this many milliseconds of this call throws `timedOut` and fails the write side (see `send`). Measured from this call; `0` clears it. Set before the handshake has completed, it applies from the moment the handshake completes. `closed` once the stream is closed. |
| `shutdownWrite()` | — | `TlsError` | Send close_notify and stop sending: the peer reads the end of the stream while this side can still read. The close_notify is written under a write deadline of 5 seconds, which replaces the one set; a peer that has stopped reading ends it with `timedOut`. |
| `close(destructs self)` | — | — | Send close_notify, under a write deadline of 5 seconds, close the connection and end the stream; a stream whose write side has failed sends none. It never throws, since the peer may already be gone. |

A `TlsStream` has a destructor, so it cannot be dropped: `close()` ends it, and sends the close_notify that tells a peer the
data is complete (a connection that ends without one the peer reads as `truncated`). A fatal alert, from the peer
or found by this side, ends the stream: the error is thrown once and every later call, the deadline setters included, throws `closed`.

```maxon
function main() returns ExitCode
	var stream = try TlsClient.connect("example.com", port: 443) otherwise return 1
	let negotiated = try stream.cipherSuite() otherwise panic("handshake")
	let protocol = try stream.protocol() otherwise panic("handshake")
	let suite = match negotiated 'suite'
		tls13(chosen) gives chosen.name
		tls12(chosen) gives chosen.name
	end 'suite'
	print("{protocol.name} {suite}\n")
	stream.close()
	return 0
end 'main'
```

### TlsApplicationProtocol

The ALPN protocol a handshake settled on.

```maxon
union TlsApplicationProtocol
	unnegotiated
	negotiated(name String)
end 'TlsApplicationProtocol'
```

### TlsProtocol

A TLS version, which `protocol()` answers and `setProtocols` takes in a `TlsProtocolArray`.

```maxon
enum TlsProtocol
	tls13
	tls12
end 'TlsProtocol'
```

| Type | Definition |
|------|------------|
| `TlsProtocolArray` | `Array with TlsProtocol`: the TLS versions a client or server enables. |
| `TlsCipherSuiteArray` | `Array with TlsCipherSuite`: cipher suites in order of preference, as `setCipherSuites` takes them. |
| `TlsVersionCode` | `int(0 to u16.max)`: a protocol version code point, carried as sent; `0x0304` is TLS 1.3. |
| `TlsKeyBytes` | `int(16 to 32)`: the size of a cipher suite's AEAD key. |
| `TlsIvBytes` | `int(4 to 12)`: the size of a cipher suite's IV, 12, or the 4-byte implicit part of a TLS 1.2 AES-GCM nonce. |
| `TlsSequenceNumber` | `int(0 to u64.max)`: the number of a record in one direction, the next one a record protection seals or opens. |
| `TlsPaddingLength` | `int(0 to u32.max)`: how many zero bytes of padding a TLS 1.3 record carries after its content type. |

### TlsCipherSuite

The cipher suite a handshake negotiated, of either version.

```maxon
union TlsCipherSuite
	tls13(suite Tls13CipherSuite)
	tls12(suite Tls12CipherSuite)
end 'TlsCipherSuite'
```

### Tls13CipherSuite

A TLS 1.3 cipher suite, with its code point as the raw value.

```maxon
enum Tls13CipherSuite
	aes128GcmSha256 = 0x1301
	aes256GcmSha384 = 0x1302
	chaCha20Poly1305Sha256 = 0x1303
end 'Tls13CipherSuite'
```

| `Tls13CipherSuite` member | Returns | Description |
|---------------------------|---------|-------------|
| `hashAlgorithm()` | `HashAlgorithm` | The hash of the suite's key schedule and transcript: SHA-256, or SHA-384 for `aes256GcmSha384`. |
| `keyBytes()` | `TlsKeyBytes` | The size of the suite's AEAD key: 16, or 32. |
| `ivBytes()` | `TlsIvBytes` | The size of the suite's IV, always 12. |

### Tls12CipherSuite

A TLS 1.2 ECDHE cipher suite with an AEAD, with its code point as the raw value.

```maxon
enum Tls12CipherSuite
	ecdheEcdsaAes128GcmSha256 = 0xC02B
	ecdheRsaAes128GcmSha256 = 0xC02F
	ecdheEcdsaAes256GcmSha384 = 0xC02C
	ecdheRsaAes256GcmSha384 = 0xC030
	ecdheEcdsaChaCha20Poly1305Sha256 = 0xCCA9
	ecdheRsaChaCha20Poly1305Sha256 = 0xCCA8
end 'Tls12CipherSuite'
```

| `Tls12CipherSuite` member | Returns | Description |
|---------------------------|---------|-------------|
| `hashAlgorithm()` | `HashAlgorithm` | The hash of the suite's PRF and transcript: SHA-256, or SHA-384 for the AES-256 suites. |
| `keyBytes()` | `TlsKeyBytes` | The size of the suite's AEAD key: 16, or 32. |
| `ivBytes()` | `TlsIvBytes` | The size of the suite's implicit IV: 4 for AES-GCM, 12 for ChaCha20-Poly1305. |

### Tls13RecordProtection

One direction's TLS 1.3 record protection (RFC 8446 section 5): it seals or opens one record at a time and numbers the records itself, so a program that speaks the record layer over a transport of its own drives one for each direction.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `Tls13RecordProtection.create(suite Tls13CipherSuite, key ByteArray, iv ByteArray, sequenceNumber TlsSequenceNumber = 0)` | `Tls13RecordProtection` | `TlsRecordError` | A protection for `key` and the 12-byte `iv`, whose first record is number `sequenceNumber`. `invalidKeyLength` or `invalidIvLength` where they are not the suite's sizes. |
| `seal(contentType TlsContentType, plaintext ArrayView with Byte, paddingLength TlsPaddingLength = 0)` | `ByteArray` | `TlsRecordError` | The protected record of `plaintext`, with `paddingLength` zero bytes after the inner content type; `invalidContentType` for `changeCipherSpec`, `emptyFragment` for an empty handshake or alert, `recordOverflow` past a record's size, `sequenceNumberExhausted` after the last number. |
| `open(record ByteArray)` | `TlsOpenedRecord` | `TlsRecordError` | The content type and plaintext of one whole protected record. `badRecordMac` where it does not authenticate, `decodeError` where its length field is not its size, `recordOverflow` where it is longer than a record can be, `unexpectedMessage` where its outer or inner type is none a protection holds. |

### TlsOpenedRecord

The content type and plaintext of one opened record.

| Member | Returns | Description |
|--------|---------|-------------|
| `contentType` | `TlsContentType` | The record's content type; for TLS 1.3, the inner one. |
| `plaintext()` | `ByteArray` | The record's plaintext, the TLS 1.3 padding removed; borrowed from the record. |

### TlsContentType

A record's content type, with its wire value as the raw value. `changeCipherSpec` is never protected.

```maxon
enum TlsContentType
	changeCipherSpec = 20
	alert = 21
	handshake = 22
	applicationData = 23
end 'TlsContentType'
```

### TlsRecordError

Why a record protection refused a key, a record or a plaintext: the first check that failed.

```maxon
enum TlsRecordError implements Error
	invalidKeyLength
	invalidIvLength
	invalidContentType
	emptyFragment
	recordOverflow
	decodeError
	unexpectedMessage
	protocolVersion
	badRecordMac
	sequenceNumberExhausted
end 'TlsRecordError'
```

| Case | Meaning |
|------|---------|
| `invalidKeyLength`, `invalidIvLength` | The key or the IV is not the size its suite takes. |
| `invalidContentType` | A record of `changeCipherSpec` was asked to be protected. |
| `emptyFragment` | A handshake or alert record of no bytes. |
| `recordOverflow` | A record, or the plaintext of one, is longer than a record can be. |
| `decodeError` | A record whose length field is not the size of its body, or that is shorter than its header. |
| `unexpectedMessage` | A protected record whose outer or inner content type is not one a protection holds, or whose plaintext is all padding. |
| `protocolVersion` | A TLS 1.2 record whose version is not TLS 1.2. |
| `badRecordMac` | The record does not authenticate. |
| `sequenceNumberExhausted` | The direction has sealed or opened the last record number. |

## TlsError

Every failure of `TlsClient`, `TlsListener` and `TlsStream` is a `TlsError`, a union. A handshake that fails sends
the peer the alert that names the failure (`TlsAlert`) and closes the connection. Before it closes, the refusing side shuts down its write side and reads what the peer still sends, for at most 500 ms and 256 KiB, so a peer that is not speaking TLS and is still sending hears the alert and not a reset.

```maxon
union TlsError implements Error
	resolveFailed
	connectFailed
	bindFailed
	acceptFailed
	acceptInterrupted
	timedOut
	handshakeTimedOut
	sendFailed
	recvFailed
	connectionClosed
	truncated
	closed
	handshakePending
	trustStoreUnavailable
	entropyUnavailable
	invalidConfiguration
	invalidCertificate
	invalidPrivateKey
	invalidPem
	certificateRejected(reason X509VerifyError)
	protocolError(alert TlsAlert)
	peerAlert(alert TlsAlert)
	peerAlertUnrecognised(code Byte)
end 'TlsError'
```

| Case | Meaning |
|------|---------|
| `resolveFailed`, `connectFailed`, `bindFailed`, `acceptFailed`, `acceptInterrupted`, `timedOut`, `sendFailed` | The `NetworkError` case of the same name. `timedOut` is a connect, accept, read or write deadline that passed. |
| `recvFailed` | Reading the TCP connection failed. |
| `handshakeTimedOut` | A connection was made and its handshake did not finish within its deadline. A stream from a listener throws this from the call that runs its handshake, and `accept()` throws `timedOut` when no connection arrived, so a caller can tell the two apart. |
| `connectionClosed` | The transport refused a write because the peer had gone. |
| `truncated` | The TCP connection ended without a close_notify, so the data may be incomplete. |
| `closed` | The stream was closed, or ended in an error that was already thrown. |
| `handshakePending` | `protocol()`, `cipherSuite()`, `applicationProtocol()` or `peerCertificates()` was called on a stream whose handshake has not completed. |
| `trustStoreUnavailable` | The system's trust cannot be read. |
| `entropyUnavailable` | The operating system refused the random bytes the handshake needs, before anything was sent: no alert goes out. |
| `invalidConfiguration` | An option no handshake could use. |
| `invalidCertificate`, `invalidPrivateKey`, `invalidPem` | A `TlsIdentity` input could not be used. |
| `certificateRejected(reason)` | This side refused the peer's chain, for the `X509VerifyError` `reason`: `hostnameMismatch`, `unknownAuthority`, `expired`, and the others. The alert sent is `bad_certificate`, `unknown_ca`, `certificate_expired` or `unsupported_certificate`. |
| `protocolError(alert)` | This side ended the connection and sent `alert`: a malformed or unexpected message, no common version (`protocolVersion`), no common ALPN protocol (`noApplicationProtocol`), a missing client certificate (`certificateRequired`, `handshakeFailure`), a record longer than a record can be (`recordOverflow`). |
| `peerAlert(alert)` | The peer sent a fatal alert, or close_notify before the handshake finished. In TLS 1.3 a server decides about a client certificate after the client's handshake is complete, so the client reads that alert from its first `readSome`. |
| `peerAlertUnrecognised(code)` | The peer sent an alert whose code `TlsAlert` does not name. |

A record header is checked as it is read: content type, version and length are bounded before any body is waited for,
so input that is not TLS, or a header that declares more than a record holds, ends with `protocolError` at once.
A handshake message is bounded the same way: one that announces more than 65536 bytes, or more than 262144 for a
Certificate, ends with `protocolError(internalError)` as soon as its 4-byte header is read, so a peer cannot make the
connection buffer megabytes. An alert or application data that arrives inside an unfinished handshake message, and more
than 16 records in a row that change nothing (a dropped `change_cipher_spec`, an ignored alert, a skipped TLS 1.2
HelloRequest), end with `protocolError(unexpectedMessage)`.

### TlsAlert

A TLS alert description (RFC 8446 section 6), with its code point as the raw value.

```maxon
enum TlsAlert
	closeNotify = 0
	unexpectedMessage = 10
	badRecordMac = 20
	recordOverflow = 22
	handshakeFailure = 40
	badCertificate = 42
	unsupportedCertificate = 43
	certificateRevoked = 44
	certificateExpired = 45
	certificateUnknown = 46
	illegalParameter = 47
	unknownCa = 48
	accessDenied = 49
	decodeError = 50
	decryptError = 51
	protocolVersion = 70
	insufficientSecurity = 71
	internalError = 80
	inappropriateFallback = 86
	userCanceled = 90
	noRenegotiation = 100
	missingExtension = 109
	unsupportedExtension = 110
	unrecognizedName = 112
	badCertificateStatusResponse = 113
	unknownPskIdentity = 115
	certificateRequired = 116
	noApplicationProtocol = 120
end 'TlsAlert'
```

## HttpClient

An HTTP/1.1 client over `TcpClient`, and over [`TlsStream`](#tlsstream) for an `https` URL. A request carries
`Host` and `Connection: close` unless it sets its own, and a `Content-Length` whenever it has a body. `Host` leaves
out the port when it is the default of the URL's scheme, 80 for `http` and 443 for `https`. An IPv6 literal in the
URL (`http://[::1]:8080/`) is connected to, and verified against a certificate, as the bare address `::1`, and
`Host` carries it bracketed: `Host: [::1]:8080`.

A response body is `Content-Length` bytes, or a `Transfer-Encoding: chunked` one, which is decoded (a chunk
extension after `;` is ignored, and the trailer section is discarded), or is read until the server closes the
connection where the response has neither. A response to `HEAD`, and a `204` or `304`,
ends at its head. Interim `1xx` responses before the final one are skipped, at most 8 of them.
`HttpError.invalidResponse` is thrown for a `101 Switching Protocols`, response heads over 64 KiB, the interim ones and the
final one together, a head or a trailer section of more than 100 field lines, a body over 1 TiB
(`HttpLargestBodyBytes`), a connection that closes before the body is complete, and a response that two readers could
end at two places: one with both a `Content-Length` and a `Transfer-Encoding`, two lengths, equal or not, a coding other
than one `chunked`, `chunked` in HTTP/1.0, a status line that is not HTTP/1.x's, or a chunk line or trailer that is malformed.

Every exchange has a deadline: `HttpClientLimits.timeoutMs`, 30000 by default, covers the whole exchange from
connect to the last body byte, and throws `HttpError.timedOut` when it passes, also where the server never stops sending. A body longer than
`HttpClientLimits.maxBodyBytes` throws `HttpError.bodyTooLarge`, however it is framed; the default is
`HttpBodyCap.unbounded`.

Limitations: a URL whose scheme is neither `http` nor `https` throws `HttpError.unsupportedScheme` before any
connection is attempted. A 3xx is returned as is, across `http` and `https` too, so a request's `Authorization`, `Cookie`
and `Host` go only to the server its own URL names; a program that follows a `Location` makes a new request and chooses
which of them it carries. A user name and password in a URL are not sent: set `Authorization`. The whole response is held in
memory. The URL's port defaults to 80 for `http` and 443 for `https`. Every request is its own connection, over
TLS as over TCP.

### HttpClient

| Method | Returns | Description |
|--------|---------|-------------|
| `HttpClient.send(request HttpRequest, limits HttpClientLimits = HttpClientLimits.create(), tls TlsClientOptions = TlsClientOptions.create())` | `HttpResponse` | Send a request within `limits`; `tls` configures the handshake of an `https` URL and is not read for an `http` one. |
| `HttpClient.get(url String)` | `HttpResponse` | `GET`. |
| `HttpClient.post(url String, body String)` | `HttpResponse` | `POST` with a body. |
| `HttpClient.put(url String, body String)` | `HttpResponse` | `PUT` with a body. |
| `HttpClient.delete(url String)` | `HttpResponse` | `DELETE`. |

All throw `HttpError`. `get`, `post`, `put` and `delete` use the default limits and the default TLS options.

### HTTPS

An `https` URL is fetched over TLS: the client dials the URL's port (443 by default), runs the handshake, and sends
the request inside the session. The URL's host is the server name sent in the ClientHello (SNI) and the name the
server's certificate must match; an IP address literal is matched against the certificate's IP addresses and
sends no server name. The client offers the ALPN protocol `http/1.1`, whatever `tls` lists. The chain is verified
against the system's trust, at the current time, unless `tls` says otherwise.

`tls` is a [`TlsClientOptions`](#tlsclientoptions), so every option of `TlsClient` applies:

| Option | Effect |
|--------|--------|
| `setTrustedRoots(roots)` | Verify against these DER roots in place of the system's. |
| `setServerName(name)` | Verify and send this name in place of the URL's host. |
| `setIdentity(identity)` | Present this client certificate to a server that asks for one (mutual TLS). |
| `setProtocols(protocols)` | Offer only these TLS versions. |
| `setHandshakeDeadline(milliseconds)` | Bound the handshake by this deadline, or by what remains of the timeout when that is sooner. |
| `setVerificationTime(seconds)` | Check certificates at this Unix time in place of the clock. |

The handshake's deadline is `tls`'s handshake deadline capped at what remains of `HttpClientLimits.timeoutMs`, and
a handshake that outlasts it, or a read that outlasts the timeout, throws `HttpError.timedOut`. Every other TLS failure throws `HttpError.tlsFailed(error)`, which
carries the [`TlsError`](#tlserror): `certificateRejected(reason)` for a chain the client refused (`unknownAuthority`,
`hostnameMismatch`, `expired`), `protocolError` and `peerAlert` for an alert, `truncated` for a connection that
ended without close_notify while a response was still being read, which includes a body that ends with the
connection. A server that requires a client certificate and gets none answers with an alert, which TLS 1.3
delivers on the first read, still as `tlsFailed(peerAlert(certificateRequired))`.

```maxon
function describe(error HttpError) returns String
	return match error 'which'
		tlsFailed(cause) gives "TLS failed: {cause.name}"
		invalidUrl or
		connectFailed or
		sendFailed or
		recvFailed or
		invalidResponse or
		unsupportedScheme or
		timedOut or
		bodyTooLarge gives error.name
	end 'which'
end 'describe'

function main() returns ExitCode
	let request = try HttpRequest.create(HttpMethod.get, url: "https://example.com/") otherwise return 1
	let response = try HttpClient.send(request) otherwise (error) 'failed'
		print("request failed: {describe(error)}\n")
		return 1
	end 'failed'
	print("{response.statusCode().number()} {response.body().byteLength()} bytes\n")
	return 0
end 'main'
```

With a root of your own and a client certificate:

```maxon
function fetch(url String, root ByteArray, identity TlsIdentity) returns String
	var tls = TlsClientOptions.create()
	try tls.setTrustedRoots(RootCertificates from [root.clone()]) otherwise return "no usable root"
	tls.setIdentity(identity)
	let request = try HttpRequest.create(HttpMethod.get, url: url) otherwise return "bad url"
	let response = try HttpClient.send(request, tls: tls) otherwise return "request failed"
	return response.body()
end 'fetch'
```

### HttpClientLimits

| Member | Type | Description |
|--------|------|-------------|
| `HttpClientLimits.create()` | `HttpClientLimits` | The defaults: `timeoutMs` 30000, `maxBodyBytes` `unbounded`. |
| `timeoutMs` | `HttpExchangeDeadlineMs` | Milliseconds for the whole exchange, connect included. `int(1 to 4294967295)`. |
| `maxBodyBytes` | `HttpBodyCap` | `unbounded`, or `atMost(bytes HttpByteCap)`. |

### HttpRequest

| Member | Returns | Description |
|--------|---------|-------------|
| `HttpRequest.create(method HttpMethod, url String)` | `HttpRequest` | Throws `HttpError.invalidUrl` where the URL does not parse, or its path or query holds a byte a request's target cannot: a space, a control byte, or one that is not ASCII. Write such a byte percent-encoded. |
| `setHeader(name String, value String)` | — | Set a header, as `HttpHeaders.set` does: throws `HttpFieldError`. |
| `setBody(body String)` | — | Set the body. |
| `method()` | `HttpMethod` | |
| `url()` | `URL` | |
| `headers()` | `HttpHeaders` | |
| `body()` | `String` | |

### HttpResponse

| Member | Returns | Description |
|--------|---------|-------------|
| `HttpResponse.create(code StatusCode, reasonPhrase String, responseHeaders HttpHeaders, responseBody String)` | `HttpResponse` | Build a response. |
| `statusCode()` | `StatusCode` | |
| `reason()` | `String` | The reason phrase, such as `OK`. |
| `headers()` | `HttpHeaders` | |
| `body()` | `String` | |
| `header(name String)` | `String` | Throws `HttpError` when absent. |

### HttpHeaders

The fields of a head, in name order, a value to a name. A name is one in any case, and no name or value that `set` takes
can end its line or its head.

| Member | Returns | Description |
|--------|---------|-------------|
| `HttpHeaders.create()` | `HttpHeaders` | No fields. |
| `set(name String, value String)` | — | Set a field, replacing the one of its name in any case. Throws `HttpFieldError`: `invalidName` where the name is no token (RFC 9110 section 5.1), `invalidValue` where the value holds a control byte other than a tab, or where a `Host` is not a host and an optional port. |
| `get(name String)` | `String` | The field's value; those of a field that came on several lines joined by `, `, and `Set-Cookie`'s by a line feed. Throws `HttpError` when absent. |
| `has(name String)` | `bool` | Presence test. |
| `remove(name String)` | `bool` | Remove the field; true when there was one. |
| `names()` | `StringArray` | The names of the fields, in lower case and in name order. |

```maxon
function serveOnce(mutates listener TcpListener)
	var conn = try listener.accept() otherwise panic("accept failed")
	_ = try conn.readSome(4096) otherwise panic("read failed")
	_ = try conn.send("HTTP/1.1 200 OK\r\nX-Demo: yes\r\nContent-Length: 2\r\n\r\nhi") otherwise panic("send failed")
	try conn.close() otherwise panic("close failed")
end 'serveOnce'

function main() returns ExitCode
	var listener = try TcpListener.bind("127.0.0.1", port: 0) otherwise panic("bind failed")
	let port = listener.port()
	let server = async serveOnce(listener)
	let response = try HttpClient.get("http://127.0.0.1:{port}/hello") otherwise (e) 'failed'
		print("request failed: {e}\n")
		server.cancel()
		try listener.close() otherwise panic("close failed")
		return 1
	end 'failed'
	await server
	try listener.close() otherwise panic("close failed")
	let demo = try response.header("x-demo") otherwise "absent"
	print("{response.statusCode().number()} {response.reason()} {response.body()} {demo}\n")
	return 0
end 'main'
```

Output: `200 OK hi yes`.

### HttpMethod

A request's method; each case is the method of its name in capitals.

```maxon
enum HttpMethod
	get
	post
	put
	delete
	head
	patch
	options
end 'HttpMethod'
```

### HttpError

A union, matched and not compared with `==`. `tlsFailed` carries the `TlsError` of a handshake or a TLS session that failed.

```maxon
union HttpError
	invalidUrl
	connectFailed
	sendFailed
	recvFailed
	invalidResponse
	unsupportedScheme
	timedOut
	bodyTooLarge
	tlsFailed(error TlsError)
end 'HttpError'
```

| Case | Meaning |
|------|---------|
| `invalidUrl` | The URL does not parse, has no host, or holds a byte that a request's head cannot. |
| `unsupportedScheme` | The URL's scheme is neither `http` nor `https`. |
| `connectFailed` | The connection could not be made: the host did not resolve, or the connection was refused. |
| `sendFailed` | The request could not be sent: the peer closed the connection or the transport failed. |
| `recvFailed` | Reading the response failed. |
| `invalidResponse` | The response is malformed or ends before its body is complete; also what `HttpHeaders.get` and `HttpResponse.header` throw for a header that is absent. |
| `timedOut` | The exchange outlasted `HttpClientLimits.timeoutMs`. |
| `bodyTooLarge` | The body is longer than `HttpClientLimits.maxBodyBytes`. |
| `tlsFailed(error)` | A TLS failure other than a timeout; `error` is the `TlsError`. |

### StatusCode

A response's status. `number()` gives the code as an `HttpStatusNumber`, and a status with no named case is `other(code HttpStatusNumber)`.

```maxon
union StatusCode
	ok
	created
	accepted
	noContent
	movedPermanently
	found
	notModified
	badRequest
	unauthorized
	forbidden
	notFound
	methodNotAllowed
	requestTimeout
	conflict
	gone
	lengthRequired
	payloadTooLarge
	tooManyRequests
	headerFieldsTooLarge
	internalServerError
	notImplemented
	badGateway
	serviceUnavailable
	httpVersionNotSupported
	other(code HttpStatusNumber)
end 'StatusCode'
```

| Member | Returns | Description |
|--------|---------|-------------|
| `number()` | `HttpStatusNumber` | The status number: `ok` 200, `created` 201, `accepted` 202, `noContent` 204, `movedPermanently` 301, `found` 302, `notModified` 304, `badRequest` 400, `unauthorized` 401, `forbidden` 403, `notFound` 404, `methodNotAllowed` 405, `requestTimeout` 408, `conflict` 409, `gone` 410, `lengthRequired` 411, `payloadTooLarge` 413, `tooManyRequests` 429, `headerFieldsTooLarge` 431, `internalServerError` 500, `notImplemented` 501, `badGateway` 502, `serviceUnavailable` 503, `httpVersionNotSupported` 505, and the number of `other`. |

| Type | Definition |
|------|------------|
| `HttpStatusNumber` | `int(200 to 999)`: a status code's three-digit number; an informational status (1xx) is never a response's. |
| `HttpExchangeDeadlineMs` | `int(1 to 4294967295)`: the milliseconds of an exchange's deadline. |

### HttpBodyCap

The largest response body `HttpClient.send` accepts.

```maxon
union HttpBodyCap
	unbounded
	atMost(bytes HttpByteCap)
end 'HttpBodyCap'
```

### Free functions

| Function | Returns | Description |
|----------|---------|-------------|
| `reasonPhraseOf(code StatusCode)` | `String` | The reason phrase HTTP/1.1 pairs with a status code, such as `Not Found` for 404; empty for `other`. |
| `statusCodeOf(number HttpStatusNumber)` | `StatusCode` | The named case for `number`, or `other(number)`. |

### Header parsing

A header line is `name:value`. The name is an HTTP token, and the value is trimmed of spaces and tabs at both
ends, so a line with no space after its colon is a valid header. A value may hold any byte but a control
character, tab excepted. A line that breaks one of these rules, or has no colon, is malformed: `HttpClient`
reading such a response throws `HttpError.invalidResponse`, and `HttpServer` answers such a request `400`.

A header that arrives more than once is read as one, its values joined by `, ` in arrival order.
`Set-Cookie` values are joined by a line feed, since a cookie's own value can hold a comma.
`Content-Length` repeated is malformed, whether its values are equal or not.
A request with more than one `Host` line is malformed.

A line that opens with a space or tab continues the header above it (obsolete line folding). In a response it is joined to that
header with one space before the value is read, and the header still counts as one line. In a request it is malformed.

A `Host` header set with `HttpRequest.setHeader` is sent as set, and is a host and an optional port alone: the URL's
authority supplies `Host` only when the caller set none.

A request's `Host` line leads its head, and the fields the client states itself follow it. The caller's other fields
are written in name order, by the names' bytes without regard to case, whatever order they were set in; so are a
response's, after those its head states. A head states its body's length itself, so a caller's `Content-Length` and
`Transfer-Encoding` are left out of it: give the body as it is, unframed.

## HttpServer

An HTTP/1.1 server over a listening socket, on the same green-thread scheduler `TcpClient` and `HttpClient` run on,
serving HTTPS when it is bound with `bindTls`. Its connections are services that read their sockets by readiness, so an
idle connection holds no green thread. A connection is kept alive after an answer, and a request's body, framed by
`Content-Length` or chunked, is read whole before the handler is called, up to the configured cap. Framing is strict: a
request that breaks it is refused with the status the RFC names (400, 408, 413, 414, 417, 431, 501 or 505) before the handler
runs. Every answer carries a `Date` field.

A handler answers through a linear exchange and returns the token the answer gives, so answering twice, or not at all, is
refused at compile time:

```maxon
type Hello implements HttpHandler
	let greeting as String

	static function create(greeting String) returns Hello
		return Hello{greeting: greeting.clone()}
	end 'create'

	function admit(head RequestHead) returns HttpAdmission
		return HttpAdmission.accepted
	end 'admit'

	function handle(consumes exchange HttpExchange) returns HttpAnswered
		let target = exchange.request.target()
		return exchange.respondWith(StatusCode.ok, body: "{greeting} {target}", contentType: HttpFieldValue.plainText)
	end 'handle'
end 'Hello'

function main() returns ExitCode
	let server = try HttpServer.bind("127.0.0.1", port: 0) otherwise panic("bind failed")
	let port = server.port()
	let serving = server.serve(freeze(Hello.create("hello")))
	let response = try HttpClient.get("http://127.0.0.1:{port}/world") otherwise panic("request failed")
	print("{response.statusCode().number()} {response.body()}\n")
	serving.stop(1000)
	return 0
end 'main'
```

Output: `200 hello /world`.

### HttpServer

An `HttpServer` is a bound listener that is not yet serving. It holds the listening socket, so it is ended by `serve` or
`close`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HttpServer.bind(host String, port NetworkPort)` | `HttpServer` | `NetworkError` | Bind and listen. `port: 0` takes whichever free port the kernel gives. |
| `HttpServer.bindTls(host String, port NetworkPort, options TlsServerOptions)` | `HttpServer` | `TlsError` | Bind and serve HTTPS: each accepted connection runs the TLS handshake under `options` before its request is read, offering the ALPN protocol `http/1.1`. See [HTTPS](#https-server). |
| `port()` | `NetworkPort` | — | The port this server is bound to. |
| `serve(destructs self, consumes handler frozen with HttpHandler, config ServerConfig = ServerConfig.create())` | `HttpServing` | — | Serve the connections that come, each a service of its own under `config`, until `stop` on what this gives. Every connection calls `handler`, which they share frozen, for each request it reads. |
| `close(destructs self)` | — | — | Stop listening and release the port, serving nothing. |

The handler is one read-only value every connection reads at once, so `serve` takes it `frozen with HttpHandler`: build it
with `freeze(...)`. State the connections share lives in a [service](/docs/language/async/#services--spawn) the handler
holds a handle to.

### HttpServing

An `HttpServing` holds the owner of the server's accept loop, so it cannot be dropped: a program ends it with `wait()` or
`stop(deadlineMs)` before `main` returns. A `stop` stops the server too in a coroutine that was asked to stop or cancelled.

| Member | Returns | Description |
|--------|---------|-------------|
| `stop(destructs self, deadlineMs SocketDeadlineMs)` | — | Close the listener at once and an idle connection at once; a connection busy with a request finishes its answer and closes. One still open `deadlineMs` after the stop is closed then. Returns once every connection has ended. |
| `wait(destructs self)` | — | Wait until the server has stopped. Nothing but a stop ends a server, so a `wait()` serves for as long as the process runs. |

### ServerConfig

`ServerConfig.create()` gives the defaults, sized for clients that misbehave by bug, not for attackers; its fields are
public and `var`.

| Member | Returns | Description |
|--------|---------|-------------|
| `ServerConfig.create()` | `ServerConfig` | The defaults of the fields below. |

| Field | Type | Default | Meaning |
|-------|------|---------|---------|
| `headDeadlineMs` | `SocketDeadlineMs` | 10000 | A request's head must have arrived this long after the connection opened, or after its first byte past an idle wait: 408 and a close otherwise. |
| `maxHeadBytes` | `HttpByteCap` | 32768 | The most bytes of a request's head: 431 past it. |
| `maxRequestLineBytes` | `HttpByteCap` | 8192 | The most bytes of a request line: 414 past it. |
| `maxHeaderCount` | `Count` | 100 | The most header lines: 431 past it. |
| `bodyDeadlineMs` | `SocketDeadlineMs` | 60000 | A request's body must have arrived this long after its head: 408 and a close otherwise. |
| `maxBodyBytes` | `HttpByteCap` | 1048576 | The most bytes of a request's body: 413 and a close past it. |
| `writeDeadlineMs` | `SocketDeadlineMs` | 60000 | A send that makes no progress for this long fails, and the connection closes. |
| `idleTimeoutMs` | `SocketDeadlineMs` | 75000 | A kept-alive connection with no request coming is closed after this long. |
| `lingerMs`, `lingerBytes` | `SocketDeadlineMs`, `HttpByteCap` | 500, 262144 | A connection closed with bytes still coming reads and drops them for at most this long and this many bytes first, so the close does not reset the answer. |
| `maxConnections` | `ConnectionCap` | `unlimited` | `unlimited` or `atMost(connections)`: at the cap the server accepts no more until one ends, and the kernel's backlog holds the rest. |

### ConnectionCap

How many connections a server keeps open at once. At the cap it accepts no more until one ends, and the kernel's backlog holds the rest.

```maxon
union ConnectionCap
	unlimited
	atMost(connections Count)
end 'ConnectionCap'
```

### HTTPS server

`HttpServer.bindTls(host, port:, options:)` takes the [`TlsServerOptions`](#tlsserveroptions) of a
[`TlsListener`](#tlslistener): the identity it presents, the TLS versions, and whether clients are asked for a
certificate (`requestClientCertificates`) or must present one (`requireClientCertificates`). The server offers the ALPN
protocol `http/1.1` whatever `options` lists, so a client that offers only other protocols (`h2`) is refused by the
handshake, and a client that offers none is served. The handshake runs under the head deadline, a failure sends its alert
and closes, and a peer's close_notify is the end of the connection. A handler reads what the handshake settled, and the chain
a client presented, from [`exchange.security()`](#httpexchange).

### Requests

A request line is `METHOD target HTTP/x.y`. An unknown method is 501, and so is one of more than 34 bytes, and a transfer
coding other than `chunked` before a last `chunked`; a version other than 1 is 505, and an expectation other
than `100-continue` is 417; `Expect: 100-continue` is answered `100 Continue` once the server would wait for the body, and not
where any of it came with the head, however the reads split what came. The target is handed to
the handler as it was sent, in `exchange.request.target()`. An absolute-form target (`http://example.com/a`) names the request's
host itself (RFC 9112 section 3.2.2): the value of the head's `Host` is then the target's authority, whatever `Host` came.
An HTTP/1.0 request with such a target may carry no `Host`, and its head then has none: the host is in `target()` alone.
Up to four empty lines ahead of the request line are skipped. Header lines follow [Header parsing](#header-parsing).

HTTP/1.1 requires exactly one `Host` field. HTTP/1.0 permits it to be absent. The value must contain a nonempty
host name, an IPv4 address or a bracketed IPv6 or IPvFuture literal. An optional port follows a colon and may be
empty or a decimal number from 0 to 65535, as in `Host: [::1]:8080`. If `Host` is missing when required, repeated
or malformed, the server answers `400 Bad Request` before calling the handler.

### RequestHead

A request's head, over its bytes: the handler reads it from `exchange.request`.

| `RequestHead` member | Returns | Description |
|----------------------|---------|-------------|
| `method` | `HttpMethod` | The method. |
| `minorVersion` | `Count` | 0 or 1; a minor version above 1 is read as 1. |
| `framing` | `BodyFraming` | `none`, `length(bytes)` or `chunked`. |
| `closes` | `bool` | Whether the connection closes after the answer. |
| `expectsContinue` | `bool` | Whether the request asked to be told to send its body. |
| `target()` | `String` | The request target, as it was sent. |
| `fieldCount()`, `fieldName(at)`, `fieldValue(at)` | `Count`, `HttpFieldName`, `HttpFieldValue` | The field lines in the order they came, walked with `for i in 0 upto head.fieldCount()`; nothing is allocated until a name or value is asked for. |
| `field(name HttpFieldName)` | `FieldLookup` | `found(value)`, the values of its lines joined by `, `, or `absent`. The name is matched without regard to case. `Host` is the authority of an absolute-form target. |
| `hasField(name HttpFieldName)` | `bool` | Whether the head has a field of that name; allocates nothing. |

### BodyFraming

How a request's body is framed: none, a length, or chunks (RFC 9112 section 7.1), whose length is known once the last has come.

```maxon
union BodyFraming
	none
	length(bytes Count)
	chunked
end 'BodyFraming'
```

### FieldLookup

What looking a field up found: its value, the values of its lines joined by `, ` where it has several, or nothing.

```maxon
union FieldLookup
	found(value String)
	absent
end 'FieldLookup'
```

### HeadParse

What reading a head out of the bytes that have come found: the head and the count of bytes it took, more to wait for, or a request to refuse with a status.

```maxon
union HeadParse
	parsed(head RequestHead, through Count)
	needsMore
	refused(status StatusCode)
end 'HeadParse'
```

The server reads each head with `parseRequestHead`, which a program can call on bytes of its own:

| Function | Returns | Description |
|----------|---------|-------------|
| `parseRequestHead(bytes ByteArray, from Count, maxHead Count, maxLine Count, maxFields Count, mutates fields HeadFields)` | `HeadParse` | Read a request's head out of `bytes` from `from`, the bytes before it being those of requests already read: `parsed(head, through)`, where `through` is where the head ends; `needsMore`; or `refused(status)`, a 431 past `maxHead` bytes of head or `maxFields` field lines and a 414 past `maxLine` of request line. Its field lines are read into `fields`, whose room each parse into it reuses, and the head keeps a copy of its own. |

### HeadFields

The fields of a request's head as `parseRequestHead` reads them, kept from one request to the next: a connection holds one, so their room is made once, and each head read into it keeps a copy of its own.

| Member | Returns | Description |
|--------|---------|-------------|
| `HeadFields.create()` | `HeadFields` | None yet, with room for a few field lines: `var fields = HeadFields.create()`, then `parseRequestHead(bytes, from: 0, maxHead: 32768, maxLine: 8192, maxFields: 100, fields: fields)` for each request. |

### HttpExchange

An `HttpExchange` owns the request and the connection's socket for the handler's call. Each way to answer consumes it and
gives the one `HttpAnswered` the handler returns. A send that fails is the connection's, which closes, so answering
throws nothing.

| Member | Returns | Description |
|--------|---------|-------------|
| `request` | `RequestHead` | The request's head. |
| `requestBody` | `ByteArray` | The request's body, whole, read up to `ServerConfig.maxBodyBytes`. |
| `security(mutates self)` | `HttpConnectionSecurity` | What the connection the request arrived on settled: `plaintext` over a plain connection, and over TLS the protocol and cipher suite negotiated, the ALPN protocol and the chain the client presented. It reads the exchange without answering it, and throws nothing: the handshake has completed by the time a request is read. |
| `respond(consumes self, answer HttpAnswer)` | `HttpAnswered` | Answer with `answer`: its status, with the status's reason, its fields and its body. The connection states the body's length and whether the connection is kept. A body on a status that has none (204, 304) is left out, as the answer to a `HEAD` leaves out every body. |
| `respondWith(consumes self, code StatusCode, body String, contentType HttpFieldValue)` | `HttpAnswered` | Answer with `code`, its reason phrase and `body` of the type `contentType`. |
| `fail(consumes self, code StatusCode)` | `HttpAnswered` | Answer with `code` and no body: `return exchange.fail(StatusCode.internalServerError)`. |
| `respondFile(consumes self, consumes opened FileStreamReader, contentType HttpFieldValue)` | `HttpAnswered` | Answer 200 with the rest of an open file, sent by the system's file send, its length read from the open file. Exactly that many bytes are sent, whatever becomes of the file meanwhile: of one that grows no more goes, and one that has become shorter ends the connection after what it had. A file whose size the system gives as 0, as those of Linux's `/proc`, is answered with an empty body. The file is closed within the call. |
| `abandon(consumes self)` | `HttpAnswered` | Close the connection with no answer. |
| `respondLater(consumes self)` | `(HttpResponder, HttpAnswered)` | Defer the answer: the handler returns the `HttpAnswered`, and whoever holds the `HttpResponder` answers later. The connection reads nothing more until then. |

### HttpConnectionSecurity

What a handler can tell of the connection a request arrived on, from `exchange.security()`.

```maxon fragment
public union HttpConnectionSecurity
	plaintext
	tls(protocol TlsProtocol, cipherSuite TlsCipherSuite, applicationProtocol TlsApplicationProtocol, peerCertificates ByteArrays)
end 'HttpConnectionSecurity'
```

| Case | Meaning |
|------|---------|
| `plaintext` | The request arrived over a plain connection. |
| `tls(protocol, cipherSuite, applicationProtocol, peerCertificates)` | The request arrived over TLS: the [`TlsProtocol`](#tlsprotocol) and [`TlsCipherSuite`](#tlsciphersuite) negotiated, the ALPN protocol (`TlsApplicationProtocol`: `negotiated(name)` or `unnegotiated`), and the DER chain the client presented in the order sent, empty for a client that presented none. |

### HttpAnswer

A server's answer to a request: a final status, its fields and its body. Its reason is the status's own (`reasonPhraseOf`), its length and `Connection` field are the connection's to state, and a body on a status that has none (204, 304) is not sent, so every answer can be sent as it is.

| Member | Returns | Description |
|--------|---------|-------------|
| `HttpAnswer.create(status StatusCode, fields HttpFields, body String)` | `HttpAnswer` | An answer of `status` with `fields` and `body`. |
| `status` | `StatusCode` | The answer's status. |
| `fields` | `HttpFields` | The answer's fields. |
| `body` | `String` | The answer's body. |

### HttpFields

The fields of an answer, each sent as one line, in name order (by the names' bytes, without regard to case), those of
one name in the order they were added.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HttpFields.create()` | `HttpFields` | — | No fields. |
| `add(mutates self, name HttpFieldName, value HttpFieldValue)` | — | `HttpFieldError` | Add a field, after those of its name added before it; `statedByTheConnection` for `Content-Length`, `Connection`, `Transfer-Encoding` and `Date`, which the connection states as the answer, its keep-alive and its clock say. |

### HttpFieldError

Why a part of an answer cannot be made.

```maxon
enum HttpFieldError implements Error
	invalidName
	invalidValue
	statedByTheConnection
end 'HttpFieldError'
```

| Case | Meaning |
|------|---------|
| `invalidName` | A field's name holds a byte that is no token's (RFC 9110 section 5.1), or none. |
| `invalidValue` | A field's value holds a control byte other than a tab (RFC 9110 section 5.5), or a `Host` is not a host and an optional port (section 7.2). |
| `statedByTheConnection` | The field is one the connection states itself: `Content-Length`, `Connection`, `Transfer-Encoding` or `Date`. |

### HttpFieldName

A field's name (RFC 9110 section 5.1): a common one, or `custom` with its text. It implements `Equatable`, `Hashable` and `InitableFromStringLiteral`, so `HttpFieldName from "X-Made-By"` is the door of a literal, which panics where `of` would throw. Either door gives the common case for text that spells one in any case, so `HttpFieldName from "content-type"` is `HttpFieldName.contentType`, and a custom name equals another and hashes as it does whatever their case.

```maxon fragment
union HttpFieldName implements Equatable, Hashable, InitableFromStringLiteral
	accept
	acceptEncoding
	acceptLanguage
	authorization
	cacheControl
	connection
	contentDisposition
	contentEncoding
	contentLength
	contentType
	cookie
	date
	etag
	expires
	host
	ifModifiedSince
	ifNoneMatch
	lastModified
	location
	origin
	range
	referer
	server
	setCookie
	transferEncoding
	userAgent
	vary
	xForwardedFor
	custom(name HttpCustomName)
end 'HttpFieldName'
```

Each common case is the field of its name as RFC 9110 spells it: `accept` is `Accept`, `etag` is `ETag`, `ifModifiedSince` is `If-Modified-Since`, `referer` is `Referer`, `xForwardedFor` is `X-Forwarded-For`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HttpFieldName.of(name String)` | `HttpFieldName` | `HttpFieldError` | The name `name`, or `invalidName` where it is empty or holds a byte that is no token's; the common case where it spells a common name, in any case. |
| `name()` | `String` | — | The name as it is sent: a common one's usual spelling, a custom one's text. |
| `equals(other HttpFieldName)` | `bool` | — | Whether `other` is the same name: the same common case, or two custom names whose text is the same without regard to case. |
| `hash()` | `HashValue` | — | A hash that equal names share. |

### HttpFieldValue

A field's value (RFC 9110 section 5.5): a common one, the content types each with its usual charset, or `text` with its text. It implements `Equatable`, `Hashable` and `InitableFromStringLiteral`; `HttpFieldValue from "max-age=60"` is the door of a literal, which panics where `of` would throw, and either door gives the common case for text that is a common value exactly.

```maxon fragment
union HttpFieldValue implements Equatable, Hashable, InitableFromStringLiteral
	plainText
	html
	css
	javascript
	json
	octetStream
	formUrlEncoded
	noCache
	noStore
	text(value HttpCustomValue)
end 'HttpFieldValue'
```

The common cases are the values `text/plain; charset=utf-8`, `text/html; charset=utf-8`, `text/css; charset=utf-8`, `text/javascript; charset=utf-8`, `application/json`, `application/octet-stream`, `application/x-www-form-urlencoded`, `no-cache` and `no-store`, in that order.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `HttpFieldValue.of(value String)` | `HttpFieldValue` | `HttpFieldError` | The value `value`, or `invalidValue` where it holds a CR, an LF or a NUL; the common case where it is a common value. |
| `value()` | `String` | — | The value as it is sent. |
| `equals(other HttpFieldValue)` | `bool` | — | Whether `other` is the same value: the same common case, or two values of the same text. |
| `hash()` | `HashValue` | — | A hash that equal values share. |

| Type | Definition |
|------|------------|
| `HttpCustomName` | The text of a field's name that is no common one: token bytes only, as it is sent, compared and hashed without regard to case. Only `HttpFieldName.of` and `HttpFieldName from` make one. |
| `HttpCustomValue` | The text of a field's value that is no common one: no CR, LF or NUL. Only `HttpFieldValue.of` and `HttpFieldValue from` make one. |

### HttpResponder

`exchange.respondLater()` returns an `HttpResponder`, the right to answer one request later and the duty to. It is linear:
each of `respond(answer)`, `respondWith(code, body:, contentType:)`, `fail(code)` and `abandon()` ends it, once, so dropping
it unanswered is refused at compile time. An answer is a message to the connection that keeps no reply, so it never waits
and any message may send it; a coroutine that was asked to stop or cancelled sends it too. An answer to a connection that has
ended goes nowhere.

| Member | Returns | Description |
|--------|---------|-------------|
| `respond(destructs self, answer HttpAnswer)` | — | Answer with `answer`, as `HttpExchange.respond` does. |
| `respondWith(destructs self, code StatusCode, body String, contentType HttpFieldValue)` | — | Answer with `code`, its reason phrase, and `body` of the type `contentType`, as `HttpExchange.respondWith` does. |
| `fail(destructs self, code StatusCode)` | — | Answer with `code` and its reason phrase, and no body. |
| `abandon(destructs self)` | — | Close the connection with no answer. |

### HttpHandler

| Requirement | Description |
|-------------|-------------|
| `admit(head RequestHead)` returns `HttpAdmission` | Decide on the parsed head before the body size check, any `100 Continue` and any read of the body. |
| `handle(consumes exchange HttpExchange)` returns `HttpAnswered` | Answer one exchange. It throws nothing: a handler answers its own failures. |

`HttpHandler` requires `service`, so a connection may call it. Neither method waits on another service. A handler is shared,
frozen, by every connection of its server, and is read only.

### HttpAdmission

```maxon
union HttpAdmission
	accepted
	refused(answer HttpAnswer)
end 'HttpAdmission'
```

Return `HttpAdmission.accepted` to let the connection read the body and call `handle` on a complete request.
Return `HttpAdmission.refused(answer)` to send the answer immediately and skip `handle`. If the request
declares a nonempty body or uses chunked framing, the connection lingers and closes after sending the answer.
Otherwise the usual keep-alive rules apply.

### HttpServerError

The failure of `httpBuildResponseHead`, and the cases of a server's connections that a handler's own code may name.

```maxon
union HttpServerError implements Error
	acceptFailed
	malformedRequest
	headersTooLarge
	bodyTooLarge
	unsupportedTransferEncoding
	readTimedOut
	connectionClosed
	sendFailed
	listenerClosed
	acceptTimedOut
	alreadyResponded
	unsupportedMethod
	unsupportedVersion
	acceptInterrupted
	invalidResponse
	deferralUnavailable
	tlsFailed(error TlsError)
end 'HttpServerError'
```

| Case | Meaning |
|------|---------|
| `invalidResponse` | A response that cannot be sent: a body on a status that has none, or a reason phrase or header that holds a byte that would end its line. |
| `acceptFailed`, `malformedRequest`, `headersTooLarge`, `bodyTooLarge`, `unsupportedTransferEncoding`, `readTimedOut`, `connectionClosed`, `sendFailed`, `listenerClosed`, `acceptTimedOut`, `alreadyResponded`, `unsupportedMethod`, `unsupportedVersion`, `acceptInterrupted`, `deferralUnavailable`, `tlsFailed(error)` | The failures of a server's connections and of reading a request. No public function throws them. |

The head of a response, for a program that serves HTTP over a transport of its own:

| Function | Returns | Throws | Description |
|----------|---------|--------|-------------|
| `httpBuildResponseHead(response HttpResponse)` | `String` | `HttpServerError` | The head of `response` as it is sent: `HTTP/1.1`, its status and reason, `Content-Length` where the status has a body, `Connection: close`, and its fields in name order, then the empty line. `invalidResponse` where it cannot be sent. |

## URL

`URL` parses, prints and resolves URI references following RFC 3986. It implements `Equatable` and
`Stringable`.

| Member | Returns | Throws | Description |
|--------|---------|--------|-------------|
| `URL.parse(input String)` | `URL` | `URLError` | Parse an absolute URL or a relative reference. |
| `URL.resolve(base URL, reference String)` | `URL` | `URLError` | Resolve `reference` against `base` (RFC 3986 section 5). The URL is the one its `toString()` parses to: a path that starts with two slashes and has no authority before it, which the text would name, is given `/.` before it (`/.//a`). |
| `scheme` | `String` | — | A field: `""` for a relative reference. |
| `path` | `String` | — | A field: always present, possibly empty. |
| `host()` | `String` | `URLError.fieldNotPresent` | The host with an IP literal's brackets removed: `::1` for `http://[::1]/`, the address a socket connects to. |
| `authorityHost()` | `String` | `URLError.fieldNotPresent` | The host as the authority spells it, an IP literal keeping its brackets: `[::1]`. It is what `toString()` writes and what a `Host` header carries. |
| `port()` | `int(0 to 65535)` | `URLError.fieldNotPresent` | |
| `userinfo()` | `String` | `URLError.fieldNotPresent` | The part before `@`. |
| `query()` | `String` | `URLError.fieldNotPresent` | Without the `?`. |
| `fragment()` | `String` | `URLError.fieldNotPresent` | Without the `#`. |
| `toString()` | `String` | — | The serialized URL. |
| `equals(other URL)` | `bool` | — | Component-wise equality. |

### URLError

```maxon
enum URLError implements Error
	invalidScheme
	invalidHost
	invalidPort
	invalidEncoding
	emptyInput
	relativeWithoutBase
	fieldNotPresent
	invalidPath
end 'URLError'
```

| Case | Meaning |
|------|---------|
| `emptyInput` | The input is empty or only whitespace |
| `invalidScheme` | The scheme does not start with a letter or has invalid characters |
| `invalidHost` | A host outside RFC 3986's grammar: a character a host cannot hold (a space, say), an empty host before `:port`, an IP literal that is unclosed or an invalid IPv6 or IPvFuture address, or text between `]` and the port |
| `invalidPort` | A port holding a non-digit, or above 65535 |
| `invalidEncoding` | Malformed percent-encoding, such as `%GG` |
| `relativeWithoutBase` | `resolve` was given a schemeless base |
| `fieldNotPresent` | An accessor was called for a component the URL lacks |
| `invalidPath` | A path that must open with `/` and opens with something else. No call throws it |

```maxon
function main() returns ExitCode
	let url = try URL.parse("https://user@example.com:8080/a/b?q=1#top") otherwise return 1
	let host = try url.host() otherwise ""
	let port = try url.port() otherwise 0
	let query = try url.query() otherwise ""
	print("{url.scheme} {host} {port} {url.path} {query} {url}\n")
	let base = try URL.parse("http://a/b/c/d?q") otherwise return 1
	let resolved = try URL.resolve(base, reference: "../g") otherwise return 1
	let mail = try URL.parse("mailto:someone@example.com") otherwise return 1
	let mailHost = try mail.host() otherwise "no host"
	print("{resolved} {mailHost}\n")
	return 0
end 'main'
```

Output: `https example.com 8080 /a/b q=1 https://user@example.com:8080/a/b?q=1#top` and `http://a/b/g no host`.
