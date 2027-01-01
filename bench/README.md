# Benchmarks of whole programs

The micro-benchmarks of the code generator are `tests/bench/` ([`benchrun maxon`](../docs/benchmarks.md#measuring-the-code-generator)). This directory holds the benchmarks that
need a peer process or the system's limits, and the programs of the harnesses that compare one compiler with another on one
area ([docs/benchmarks.md](../docs/benchmarks.md#the-harnesses); `hash` in [hash/README.md](hash/README.md), `aes` in
[aes/README.md](aes/README.md), `maparms` in [maparms/README.md](maparms/README.md), `concurrency` in
[concurrency/README.md](concurrency/README.md), `fannkuch` in [fannkuch/README.md](fannkuch/README.md)).

`idle`, `timers`, `http`, `rps`, `slice` and `push` are verbs of `benchrun` (`tools/benchrun/`), run from the repository's
root once the compiler is built (`./tools/gate.sh build`, `.\tools\gate.ps1 build`; on Windows the output is
`bin\benchrun.exe`):

```sh
./maxon-bin/.maxon/maxon build tools/benchrun --output=bin/benchrun
bin/benchrun push
```

Each builds its programs into `bin/`, the Maxon ones with `--compiler=<file>` (by default `maxon-bin/.maxon/maxon`), and
takes its sizes as flags, which `bin/benchrun help` lists. A lane that fails fails the run, and whatever ends the run ends
its servers. Go is the one `MAXON_GO` names, else the `go` of the `PATH`, else `~/.local/go/bin/go`
(`C:\Program Files\Go\bin\go.exe` on Windows). Without it `push`, `slice`, `http` and `timers` run maxon's lanes and say
last what was left out; `rps` and `idle`, where Go does the measuring, fail.

## idle: idle connections

What an idle connection costs a maxon server whose connections are each a service armed with a posted message
(`stdlib/net/net/TcpClient.maxon`), against Go's goroutine per connection, at a scale that
needs no root.

- `bench/idle/server.maxon` listens on 127.0.0.1, takes a control connection, then accepts N connections, each into its own
  `Conn` service, which arms `client.notifyReadable(self.handle.post(Conn.Message.readable))` and on a wake reads what came,
  echoes it with `trySend` and arms again. No green thread waits for a connection.
- `bench/idle/peer` (Go, `go build` only) starts the server, opens the N connections, keeping fewer than the listen backlog
  (128) unaccepted, and reports: the server's memory before and after, per connection (`ps -o rss` and `footprint` on
  macOS, `RssAnon` on Linux), its OS threads, the accept rate, its user and system CPU over an idle period with keepalive on
  (both servers probe after 15 s, every 15 s), and the round trip of a 1-byte echo on a random sample of the connections
  while the rest stay idle. `peer goserver` is the Go baseline with the same protocol.
- `benchrun idle` builds both and runs the maxon server and then the Go one; `--n`, `--wake`, `--idle` and `--port` set
  the lane (16000 connections fits macOS's 16384 ephemeral ports on 127.0.0.1), and `--server` and `--peer` give built
  programs in place of building them. It needs no root and changes no limit: the maxon runtime and Go each raise their soft
  open-file limit to the hard one. The peer ends each server before it resets its own connections, so no port is left in
  TIME_WAIT for the next run.

The proposed acceptance is a user-space cost of at most 512 bytes a connection and no green thread while idle. A green
thread would show as its stack in the memory per connection: at least the page it has touched, 16 KiB on macOS arm64
and 4 KiB on Linux.

What an idle connection costs (16000 connections, macOS and arm64 Linux): 7 heap boxes with 456 B asked, about 512 B with
their 8-byte headers, and the connection's 128-byte event entry, carved from the scheduler's blocks and not counted by the
heap: about 535 B of RSS a connection (530-544 measured), against Go's 3600 (a goroutine's stack, its netFD and pollDesc).
Those were measured with the 128-byte entry the three systems then had; the entry is 64 bytes on Linux and macOS now (Windows keeps its
two OVERLAPPEDs and 128), and x64 Linux (WSL, 16000 connections) went from 604-608 to 540-544 B of RSS a connection.

The Linux wake latency depends on where the kernel puts the two threads, not on the runtime. In a VM (OrbStack, 7 vCPUs)
a wake that crosses to another, halted vCPU costs about 10 µs each way, so a run whose server thread and peer thread
settle on different vCPUs measures p50 about 25 µs, and one where they share a vCPU about 7 µs, for either server: pinned
to different CPUs, maxon 25.3-25.9 µs and Go 28.4-30 µs; pinned to one, maxon 6.7-7.0 µs and Go 8.2-11 µs. The
server's own path from the epoll return to its send is 1.0-1.6 µs. Unpinned, Go's pair has always settled on one vCPU and
maxon's in about a third of the runs, so for a comparison pin the whole run: `taskset -c 2 bin/benchrun idle`.

### On Windows

`benchrun idle` runs the lane there as elsewhere, without the line of the open-file limits.

The peer measures the server by its working set (`rss`) and its private bytes (`footprint`), its user and kernel CPU, its threads,
and the system's nonpaged pool (the kernel's memory for each connection's sockets and for the requests of its readiness, which
both ends of every connection charge, so it is the same order for either server). It times a wake by the performance counter,
since Go's monotonic clock on Windows ticks with the system's timer, and opens each connection from a port below the dynamic
range (20000 and up) of one of 127.0.0.2 and 127.0.0.3: a bind of port 0 takes one of the dynamic range's 16384 ports whatever
the address, less those the system holds, which fails a run of 16000 connections.

What an idle connection costs (16000 connections, Windows 11 on x64, 12 logical processors): the server's private bytes grow by
1.1 KB a connection (1.0 KB of working set), 7 heap boxes with 461 B asked, against Go's 10.8 KB (10.7 KB of working set); the
system's nonpaged pool grows by 7.5 KB a connection for either server, 7.6 KB for Go's, each connection being two sockets, and
by 9.9 and 9.3 KB once 10000 of them have each carried a byte. The server holds 3 to 6 threads, Go's 14; each end of an idle
connection costs the system about the same for either (the poll of AFD that arms a maxon connection holds about 1.1 KB of
nonpaged pool that the process is charged for, `runtime/README.md`, "The readiness of a socket on Windows", where Go's overlapped
read of no bytes holds about 0.5 KB, but the system's pool as a whole grows by less for the poll, 0.8 KB against 1.3 KB when each is measured
alone). Over 30 idle seconds with keepalive on (a probe after 15 s) the server uses 0.03 s of kernel time and none of user time,
Go's none, and a wake's round trip is p50 67 µs, p99 101 µs for maxon and p50 66 µs, p99 96 µs for Go.

## timers: service timers

What a service timer (`stdlib/services/Timer.maxon`) costs on the timers' heaps, a 4-ary heap of 16-byte slots for each
processor under the processor's timers' lock (`runtime/timers.maxon`), against Go's `time.AfterFunc`, `Reset` and `Stop` on its per-P heaps.

- `bench/timers/timers.maxon run <count> <workers> <stormMs> <churnServices> <churnTimers> <churnMs>` runs five lanes on
  `workers` services, every timer posting to the service that armed it, or in xcancel to the one it is handed to:
  - **arm**: each worker arms its share of `count` timers 1 to 2 hours out, at random, all at once, so the heap grows to
    `count`; the result is the wall time of the slowest worker over `count`, nanoseconds a timer for the whole set.
  - **reset**: for `stormMs` each worker resets random timers of its own to a random deadline 1 to 2 hours out, so about
    half move later and half earlier, each under the timer's lock alone; resets a second in all.
    Then **cancel** frees them all.
  - **fire**: `count` timers armed again toward one instant far enough out that every arm is made before it (the result
    says how far past it the arms ran, always 0 here); the time from that instant to the last handler over `count`.
  - **xcancel**: each worker arms its share of `count` timers 1 to 2 hours out toward the next worker and hands each to it
    as it is armed; then every worker cancels the timers it was handed, all at once, so a cancel is of a timer on the heap
    of the processor that ran the worker that armed it, mostly not its own (Go's: each goroutine stops the timers that the
    one before it made).
  - **churn**: `churnServices` services each keep `churnTimers` 1 ms one-shots, each re-armed by the handler of its own fire
    (`rearm`), for `churnMs`; fires a second in all. 16 × 4096 timers ask for 65 million fires a second, so the lane measures
    what the runtime can fire, not the timers' period. Each handler counts its window's fires itself, reading the clock
    every 256 fires, and main asks for the count only once the churn has stopped, since a send to a service that its own
    timers keep behind never returns (below).
- `bench/timers/timers.maxon idle <count>` arms `count` timers an hour out toward one service when it reads `a` on its
  standard input, and says what the heap holds then.
- `bench/timers/gobench` (Go, `go build` only) is the baseline: `run` is the same five lanes with `AfterFunc` on goroutines,
  `Reset` and `Stop`, a churn's callback calling `Reset(1ms)` on its own timer; `idlechild` is the idle side; and `idle`
  drives either, reading the program's memory (`ps -o rss` and `footprint`) before and after its arms and its user and
  system CPU over an idle period after them.
- `benchrun timers` builds both and runs each processor count of `--procs` (`MAXON_MAX_PROCS` and `GOMAXPROCS`, one worker
  a processor) at each count of `--counts`, the churn once a processor count, then the idle lanes; `--storm-ms`,
  `--churn-services`, `--churn-timers`, `--churn-ms`, `--idle-n` and `--idle` set the rest, and `--timers` and `--gobench`
  give built programs in place of building them. The whole lane takes about a minute.
- `idle` reads the program through `bench/procstat`, which bench/idle's peer shares: the working set and private bytes,
  CPU and threads on Windows, as `ps`, `footprint` and `/proc` give them elsewhere. `footprintPerTimer` is `none` where
  there is no footprint, as on Linux.

Measured on an Apple M3 (arm64 macOS, 4 performance and 4 efficiency cores, 24 GB), one run of the whole lane at its default
sizes, with the per-processor heaps; ns are the wall time of the whole set over its count, so they fall as the
processors share the work and rise where they contend:

| lane | procs 1 | procs 2 | procs 4 | procs 8 |
|---|---|---|---|---|
| arm, 1e5 armed, ns a timer: maxon / Go | 68 / 179 | 36 / 126 | 19 / 58 | 17 / 55 |
| arm, 1e6 armed | 71 / 175 | 38 / 84 | 22 / 52 | 18 / 39 |
| fire, 1e5 due at once, ns a fire | 177 / 627 | 156 / 491 | 97 / 282 | 85 / 294 |
| fire, 1e6 due at once | 269 / 566 | 164 / 475 | 92 / 240 | 105 / 276 |
| cancel, 1e5 armed, ns a timer | 11 / 6 | 5 / 3 | 3 / 7 | 9 / 8 |
| cancel, 1e6 armed | 10 / 6 | 5 / 5 | 5 / 4 | 15 / 8 |
| xcancel, 1e5 armed by another worker, ns a timer | 13 / 7 | 9 / 14 | 9 / 12 | 7 / 3 |
| xcancel, 1e6 | 56 / 19 | 23 / 10 | 15 / 6 | 24 / 9 |
| reset storm on 1e5 armed, millions a second | 45.2 / 37.6 | 91.0 / 73.1 | 182 / 120 | 298 / 192 |
| reset storm on 1e6 armed | 12.3 / 8.6 | 22.6 / 17.6 | 41.7 / 31.2 | 66.4 / 49.8 |
| churn, 16 services × 4096 1 ms one-shots, millions of fires a second | 7.1 / 3.7 | 13.9 / 4.6 | 23.6 / 6.3 | 23.1 / 6.4 |

Idle, 1e6 timers armed an hour out: maxon's RSS grows by 257 B a timer (4 heap boxes, 200 B asked: the 56-byte timer
record, its posted record and message, and the array's 8-byte slot of the handle), Go's by 161-170 B. Over an idle 5 s
maxon used 10 ms of CPU, so once and not while idle, with 4 threads; Go none, with 10-11.

The timers are on a heap for each processor (runtime/timers.maxon, Go's p.timers): an arm goes on the heap of the processor
that makes it, a thread that looks for work runs its own processor's due timers and steals the other processors' due ones,
and, as in Go, a cancel, a reset or an arm anew of a timer on a heap takes the timer's own lock alone, from whichever
processor makes it: a cancel leaves the timer dead on its heap (Go's zombie), which the heap's owner takes off as it comes
to the top or when the dead are a quarter of the heap, and a move to earlier lowers the heap's earliest modified when,
which makes the owner put the moved timers in their places when it is due. On one processor a timer costs less than Go's
to arm, reset and fire (68 against 179 ns an arm, 177 against 627 a fire, where Go's callback starts a goroutine). Arms,
cancels and fires scale with the processors where on the one heap they fell (an arm took 176 ns at 8 processors, a cancel
144, a fire 185), and the churn runs 23.1 million fires a second at 8 processors, 3.3 times the 7.1 of one, where the one
heap ran 2.68, 0.35 times. Before the per-P heaps a sample of the churn at 8 processors had about 85% of the busy threads'
samples in `spinLock`'s `yieldThread` under the one timers' lock; with them about 4% are in `spinLock` at all. The xcancel
lane, each worker cancelling the timers another armed, took 30 to 35 ns a timer at 1 processor and 13 to 15 at 8 at 1e5
when such a cancel took the lock of the timer's heap; the lazy cancel takes 13 and 7 to 9. The fire lane follows the cancel
lane, whose cancels leave their timers dead on the heaps until a sweep, which its fires pay for.

A bug the churn found, which the runtime has not fixed: a send from main to a service whose own timers keep it behind
never returns: the send is slowed by backpressure until the
service's queue empties, and a service whose handlers re-arm timers that are already due is refilled by their posts as
fast as it drains, so its queue never empties. With one service of n 1 ms one-shots that re-arm themselves, main's send of
an ordinary message after 200 ms returns in 2 ms at n = 16384 and never at n = 24576 or 32768, at 1 or 4 processors; a
`sleep` in main still returns on time.

## http: the HTTP codec, pipelining and requests a second

What the library's server parser (stdlib/net/http, `requestHead.maxon`) costs to read a request, what its HTTP codec converted
from the old library's (`helpers/http/httpHelpers.maxon`) costs to write a response, and what a connection of the server costs a
request when many come in one write, against Go's net/http.

- `bench/http/codec.maxon <rounds>` runs four lanes, each `rounds` times, and prints `result <lane> <ns a request>`:
  - **parse-get**: a GET with a dozen headers, parsed in place from its bytes by `parseRequestHead` (method, version, framing,
    the fields as ranges of the head) and its target made a String, as a connection hands it to a handler;
  - **parse-post-64k**: a POST of a 64 KiB body, its head parsed so and its body, framed by its Content-Length, copied out
    once as bytes, as a connection gives it (and as Go's `io.ReadAll` does);
  - **write-small**: a 200 with four headers and a 12-byte body, its head built by `httpBuildResponseHead` and joined to the body;
  - **write-64k**: the same with a 64 KiB body.
- `bench/http/pipeline.maxon <rounds> <requests>...` serves on the loopback and, for each count, sends that many small GETs in
  one write on one kept connection and reads their answers, `rounds` times, printing `result pipeline-<requests> <ns a
  request>`; `gobench pipeline <rounds> <requests>...` is the same against net/http's server.
- `bench/http/gobench` (Go, `go build` only) is the baseline: `http.ReadRequest` on a `bufio.Reader` over the request's bytes,
  the POST's body read by `io.ReadAll`, and `http.Response.Write` into a buffer.
- `benchrun http` builds them and runs each; `--rounds` sets the requests a codec lane times (100000 by default) and
  `--pipeline-rounds` the rounds of the pipelining lanes (200).

Measured on an Apple M3 (arm64 macOS), ns a request, the median of three interleaved runs, the codec with 50000 rounds.
The old-maxon column is measured with the old compiler `maxon dev (e1209d7b3 2026-11-17)` on the same four codec lanes
written in its dialect, over its own library and parser:

| lane | maxon | old-maxon | Go |
|---|---|---|---|
| parse-get | 1173 | 50364 | 1917 |
| parse-post-64k | 3426 | 163806 | 10728 |
| write-small | 1131 | 2975 | 792 |
| write-64k | 17988 | 28525 | 12192 |

parse-get is 0.61 times Go's: the parser scans the head's bytes once, keeps its fields as ranges of one copy of the head and
makes a String only of what the handler is handed. parse-post-64k is 0.32 times Go's: the body's 64 KiB are copied once, by
`toArray()` of its slice; it was 12475 while the body was also made a String (`String.from`, a second copy that also checks
the bytes are UTF-8, about 9 µs of the 64 KiB), and 126383 before `Array.slice` copied a span of plain data in one copy (`rt.array.appendSpan`).
The writes are the converted codec's, 1.4 to 1.5 times Go's; write-64k reads about 4% slower after the parse lanes than alone,
as the heap they leave lays the 64 KiB strings out differently.

Pipelining, `pipeline 200 1 10 100 1000`, ns a request, before and after a connection read each request where it lies:

| requests in one write | maxon, compacting after each answer | maxon, read in place | Go |
|---|---|---|---|
| 1 | 56295 | 58128 | 58966 |
| 10 | 8395 | 8744 | 9146 |
| 100 | 3485 | 3460 | 5035 |
| 1000 | 3877 | 3584 | 3832 |

One request is a round trip on the loopback, two wakes; with many in a write the cost is the answers' sends, one system call
each. From 100 to 1000 a request costs 4% more read in place, against 11% more when the bytes left after each answer were
copied to the front of the buffer, which copied each request's bytes once for every request before it in the same read (a
read takes at most 16 KiB, which bounded it).

### Requests a second

What the library's server answers a second over kept connections, against Go's net/http: every
request a `GET /` and every answer a 200 of `text/plain; charset=utf-8` with the 13 bytes `Hello, world!`.

- `bench/http/hello.maxon <port>` is the maxon server: a handler that answers `exchange.respondWith(StatusCode.ok,
  body: "Hello, world!", contentType: HttpFieldValue.plainText)`, served by `server.serve(freeze(Hello.create()))` with the
  default `ServerConfig`. `gobench serve <port>` is net/http's `http.Server` with a handler that sets the content type and
  writes the body. Both add a `Date` field, maxon's since the Date commit below.
- `gobench load` (bench/http/gobench/load.go) is the load generator: it holds `-c` connections, each sending a request and
  reading its answer before it sends the next (no pipelining), runs a warmup (1 s), then counts for `-d` (5 s) the answers
  that end in the window, and prints the answers a second and the p50 and p99 of each answer's latency, from its request's
  write to its answer's last byte. With `-pid` it adds the server's CPU over the window (ps's user and system time: its share
  of one processor, and µs an answer). With `-close` each request opens a connection of its own and asks `Connection: close`,
  and its latency counts the connect; the client closes with a reset, so the lane leaves no port in TIME_WAIT. With
  `-chunked` each request is a `POST /` of a 1 KiB body in four chunks of 256 bytes (`Transfer-Encoding: chunked`) on a kept
  connection; Go's handler reads the body whole (`io.Copy` to `io.Discard`, which a GET's empty body costs nothing), as
  maxon's server reads it before it calls its handler.
- `benchrun rps` builds both servers and the load generator, and runs `--rounds` (3) interleaved rounds, each starting each
  server and loading it at 1, 8, 64 and 256 kept connections (`--conns`), then with `-chunked` at the same counts
  (`--chunked-conns`), and then at 1, 8 and 64 with `-close` (`--close-conns`), for `--duration` after `--warmup`; it ends
  with each lane's medians. Every server is given `--workers` (4) processors, `MAXON_MAX_PROCS=4` for maxon and
  `GOMAXPROCS=4` for Go, and the load generator `--client-procs` (4, `GOMAXPROCS`), so the two halves share the M3's
  eight cores (4 performance, 4 efficiency) half and half.

Measured on an Apple M3 (arm64 macOS), the median of three interleaved rounds of 5 s each; requests a second, latency in µs,
and the server's CPU in µs an answer (user + system). The old-maxon columns are measured with the old library's HttpServer
built by the old compiler `maxon dev (e1209d7b3 2026-11-17)`, a server that answers one request a connection and closes it
(its `HttpServer.maxon`: "One connection carries one request", every answer carries `Connection: close`), so they are of a
connection a request alone, where the kernel's connect and close dominate:

| kept connections | maxon req/s | p50 | p99 | CPU µs | Go req/s | p50 | p99 | CPU µs |
|---|---|---|---|---|---|---|---|---|
| 1 | 66682 | 14.2 | 26.5 | 3.2 + 11.2 | 49562 | 19.6 | 33.0 | 6.7 + 13.1 |
| 8 | 180838 | 41.9 | 93.9 | 3.6 + 9.1 | 158162 | 48.2 | 102.8 | 6.2 + 10.2 |
| 64 | 216429 | 273.9 | 711.9 | 4.0 + 12.1 | 211956 | 270.7 | 832.0 | 5.6 + 11.5 |
| 256 | 217604 | 1139.4 | 2105.9 | 3.7 + 12.5 | 213765 | 1137.8 | 2839.8 | 5.6 + 11.5 |

| a connection a request | maxon req/s | p50 | p99 | Go req/s | p50 | p99 | old-maxon req/s | p50 | p99 |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 18369 | 47.7 | 66.0 | 17852 | 48.8 | 64.7 | 15188 | 59.0 | 76.0 |
| 8 | 41448 | 165.9 | 270.9 | 42407 | 160.1 | 271.5 | 40860 | 170.1 | 288.5 |
| 64 | 42148 | 1342.5 | 1753.9 | 44064 | 1294.1 | 1754.1 | 41603 | 1322.5 | 1815.0 |

No lane had an error. From 64 connections both kept-connection servers sit at about 215 000 a second with their four
processors 350-365% busy, and the load generator's four take the rest of the machine, so the plateau is the machine's, not
either server's alone; below it maxon answers 1.35 times Go's a second on one connection and 1.14 times on eight. Its
user time is 3.2-4.0 µs an answer against Go's 5.6-6.7; the system time, the read, writev and kevent calls, is 9-12.5 µs
for both and is most of the cost. Without a connection kept, the connect and close cost about 25 µs of system time an
answer whichever the server, and all three level at about 42 000 a second; the old server spends 17-26 µs of user time an answer,
against maxon's 9-11 and Go's 14-16. As a cross-check, `ab -k -c 64 -n 400000` (one client thread) measured maxon
at 242 305-244 692 and Go at 214 121-215 452 a second (three runs each).

Where the time goes: macOS `sample <pid> 10` of the maxon server at 64 kept connections (207 399 a second under the
sampler), its frames named by the build's `--emit-map`. Of the 30 268 samples on a processor (those parked in
`__psynch_cvwait` and the monitor's `nanosleep` left out):

| what | samples | share |
|---|---|---|
| `read` (two an answer: the request's and the one that finds nothing, before the arm) | 10 094 | 33.3% |
| `writev`, the answer's head and body in one send | 9 476 | 31.3% |
| `kevent`, the event queue's poll, its waits among them | 4 120 | 13.6% |
| user space, all of it | 6 578 | 21.7% |
| of which: the read buffer's 16 KiB reserved a request (`bytesReserve`), 1 536 of it zeroing it (`zeroRange`) | 1 633 | 5.4% |
| the connection's timers: a new `Timer` for each arm, the old one cancelled, its record queued and run cancelled, the heaps' upkeep | about 1 750 | 5.8% |
| parsing the head (`Conn.parseHead`) | 711 | 2.3% |
| the readable message's posted record: made, listed, run, dropped | about 250 | 0.8% |
| building the answer's head (`answerHead`) and the rest of `respondWith` outside the send | about 400 | 1.3% |
| the clock (`nanotime`, the deadlines) | 306 | 1.0% |

So an answer costs about 11.5 µs in the system and 3.2 µs in user space, of which the read buffer's reserve is about 0.8 µs
and the timers about 0.85 µs; the readable message's own record is about 0.12 µs, and no String is made of bytes on this
path (a GET has no body), so neither a reused posted record for readiness nor a String adopting a ByteArray's buffer shows
here, while a pool of read buffers (or a reserve that does not zero) and one timer moved by `reset` in place of a new one
for each phase would each take a quarter of the user time.

The three costs the profile found, fixed one commit each (b668ceb9, 4fb28c21, 82f59f2f), the same kept-connection lanes
after each, maxon's requests a second and its user µs an answer (Go's stayed at 48 000-49 600, 154 000-158 900 and
210 000-213 800 a second, 5.6-7.3 µs, through the runs):

| kept connections | as measured above | one timer, moved by reset | no zeroing of a buffer's room | one read per readiness |
|---|---|---|---|---|
| 1 | 66682 / 3.15 | 66714 / 2.40 | 69271 / 1.65 | 73422 / 1.40 |
| 8 | 180838 / 3.62 | 215575 / 1.67 | 241211 / 1.06 | 239439 / 0.96 |
| 64 | 216429 / 4.03 | 221586 / 2.24 | 234821 / 1.35 | 245633 / 1.14 |
| 256 | 217604 / 3.71 | 217594 / 2.87 | 220202 / 1.98 | 223197 / 1.58 |

The timer fix took the system time an answer down too (at 8 connections from 9.1 to 3.0 µs): the cancelled timers' records,
queued as messages, woke idle processors. After the three, at 64 connections the server uses 152% of its four processors
(from 350%), 1.14 µs of user time and 5.0 µs of system time an answer, and the lanes from 64 connections are the load
generator's.

A `Date` field on every answer (RFC 9110 §6.6.1; `runtime/httpdate.maxon`: each processor formats the IMF-fixdate once a
second and keeps it, an answer reads the clock and copies it), the kept-connection lanes before (7390d0c5) and after, two
sets of two interleaved rounds each, maxon's requests a second and user µs an answer, each set's median (Go's stayed at
42 700-49 600, 150 000-158 100, 208 700-211 200 and 209 700-213 000 a second, 5.6-7.3 µs, through the runs):

| kept connections | before | after |
|---|---|---|
| 1 | 71299 / 1.47, 71111 / 1.50 | 69274 / 1.62, 66441 / 1.64 |
| 8 | 230992 / 1.04, 186802 / 1.05 | 238615 / 1.06, 228771 / 1.08 |
| 64 | 239151 / 1.23, 229687 / 1.24 | 238519 / 1.27, 238919 / 1.27 |
| 256 | 219555 / 1.72, 219534 / 1.70 | 218894 / 1.78, 222626 / 1.75 |

From 8 connections it is 0.02-0.06 µs an answer, within the spread of the runs, and the requests a second do not move. At one
connection it is 0.15 µs: three rounds each of variants of `osHttpDate` put 0.05-0.08 of it on the field itself (the 37 bytes
more in the head, returned as a literal, 1.55 µs), about 0.04 on the copy into a String of its own (no clock read, 1.57-1.66)
and about 0.04 on the clock read (as committed, 1.61-1.64); the processors' formatting, once a second each, does not show.

On Linux the Date's clock read allocated a timespec and freed it on every answer (`clockNanosOf`); it now allocates
nothing, still a raw `clock_gettime` with no vDSO (docs/DIFFERENCES.md, "The HTTP server": not yet). Measured
natively on Linux: a linux-arm64 build of `hello.maxon` and the load generator in one arm64 container of OrbStack's docker on
the M3 (virtualised, not emulated; 8 processors, the server given 4, the load 4), four interleaved rounds of 5 s, user µs an
answer, each lane's median (requests a second about 195 000, 247 000, 263 000 and 291 000 for both):

| kept connections | before | after |
|---|---|---|
| 1 | 1.36 (1.32-2.15) | 1.38 (1.31-1.40) |
| 8 | 1.12 (1.10-1.15) | 1.14 (1.11-1.18) |
| 64 | 1.08 (1.07-1.10) | 1.11 (1.08-1.14) |
| 256 | 1.10 (1.08-1.11) | 1.10 (1.07-1.12) |

The change is inside the spread of the runs (ps's ticks are 10 ms): a small box's alloc and free is tens of nanoseconds,
and the system call it surrounds, with the system time of 1.4-1.8 µs an answer, is what the vDSO would take away.

The Date field is then written into the buffer the head is sent from (`__Builtins.httpDateInto`, over a placeholder in the
head), where it was a String of its own joined into the head: a process-wide count of allocations over 1000 and 2000 kept
answers of `hello.maxon`'s handler, the client's included, gives 45 an answer before and 44 after, in three runs each. At one
kept connection, six interleaved rounds of 5 s on macOS, user µs an answer is 1.44-1.63 (median 1.58) before and 1.50-1.64
(1.60) after; five in the Linux container put both at 1.19-1.30 in the rounds the kernel placed well (the lane there is
bimodal by where the two threads land). The String's 29 bytes were about 0.04 µs (above), inside the spread.

The chunked-POST lane (`-chunked`: a 1 KiB body in four chunks of 256 bytes, on kept connections), from a full run of the
requests-a-second lanes at the Date commit and the lane's, the median of three interleaved rounds of 5 s; requests a second, latency in µs, and the
server's CPU in µs an answer (user + system), with the GET lanes of the same run:

| kept connections | maxon chunked req/s | p50 | p99 | CPU µs | Go chunked req/s | p50 | p99 | CPU µs | maxon GET | Go GET |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 60777 | 16.5 | 21.0 | 2.91 + 4.61 | 46683 | 20.9 | 35.0 | 7.88 + 13.81 | 69802 / 1.63 | 48474 / 7.14 |
| 8 | 204458 | 38.7 | 75.5 | 2.08 + 2.82 | 154846 | 49.4 | 108.1 | 7.00 + 10.13 | 237728 / 1.06 | 157665 / 6.29 |
| 64 | 218753 | 284.0 | 592.4 | 2.57 + 6.45 | 210692 | 266.6 | 902.8 | 6.25 + 10.86 | 242148 / 1.26 | 212501 / 5.59 |
| 256 | 218677 | 1153.9 | 2034.9 | 3.25 + 10.26 | 213667 | 1132.8 | 2877.1 | 6.19 + 10.89 | 220454 / 1.77 | 214077 / 5.60 |

(The GET columns are requests a second / user µs.) No lane had an error. A chunked body costs maxon 1.0-1.5 µs of user
time more than a GET, the decoding (`stdlib/net/http/chunked.maxon`): its size lines read byte by byte and three of the four
chunks moved down over the framing before them, a byte at a time, the first left where it lies; Go's costs it 0.6-1.0 µs
more. At one connection maxon answers 1.30 times Go's a second and at eight 1.32 times; from 64 the machine's plateau
holds both. Leaving the first chunk in place took 0.04-0.27 µs off (2.88-2.89 against 2.93-2.97 at one connection, 2.53-2.56
against 2.73-2.83 at 64, in two rounds each before the lane's commit).

The allocations of a kept answer (GET /, a 13-byte body, the client in a child process; the server's process-wide count over
two runs of 1000 and 2000 answers on one connection each): 40 an answer, then 38 with the read buffer kept from one answer to
the next request (released once the connection is idle past IdleBufferGraceMs, 1 s), 31 with the answer written into a buffer
the Wire keeps and sent from it alone, 29 with a whole request answered at once, its head never held, and 27 with the head
deadline armed only where the head is not whole. tests/run/a-kept-answer-allocates-only-the-boxes-the-compiler-has-yet-to-place
holds 27 and names each box left, all the compiler's or the runtime's to place. The requests-a-second lanes before and after, the medians of
three interleaved rounds of 5 s, requests a second / user µs an answer:

| kept connections | before | after |
|---|---|---|
| 1 | 70638 / 1.64 | 70869 / 1.67 |
| 8 | 231676 / 1.06 | 239079 / 1.10 |
| 64 | 245998 / 1.25 | 243028 / 1.28 |

Both are within the spread of the runs (Go's lanes moved as much). The thirteen boxes are about what the head now costs
written a byte at a time (`writeText`: a push and a byte read for each of its 120 bytes), where the joins copied by words;
an append of a String's bytes to a ByteArray in one copy (the IR's arrayAppendText, which no built-in exposes) would take that
back.

### HTTPS against Go

The library's HttpServer over TLS (`HttpServer.bindTls`) against Go's net/http over `tls.NewListener`, on the same
certificate (`bench/crypto/go/tlscert`) with X25519 alone on both sides, the same server program shape (a handler that
answers 200 and `Hello, world!`) and the same clients:
- requests a second: `bench/http/hello.maxon <port> tls` and `gobench serve <port> tls`, each with 4 processors, driven by
  `gobench load -tls` (4 processors) over kept connections, each handshaken once, 2 s of warmup and 5 s counted, 3
  interleaved rounds;
- an idle connection: `bench/idle/httpserver.maxon <port> <n> tls` and `peer gohttp <port> <n> tls`, driven by `peer http
  -tls` (`bench/idle/peer`): 4000 connections, each handshaken, sent one GET, answered and left idle; the server's RSS before,
  and 3.5 s after the last answer, when a maxon connection has given back the buffers of its request (`IdleBufferGraceMs`).
  Without `-tls` the same lanes measure plain HTTP.

Each side settles on its own suite: maxon's TLS_CHACHA20_POLY1305_SHA256 (its default prefers ChaCha20), Go's
TLS_AES_128_GCM_SHA256. On the Mac (arm64-macos, Go 1.27.4; requests a second the median of 3 rounds), after 4675afdb:

| | maxon | Go | maxon / Go |
|---|---|---|---|
| https requests a second, 64 kept connections | 211,931 | 207,398 | 1.02 |
| https requests a second, 256 kept connections | 218,667 | 211,923 | 1.03 |
| server CPU an https request, 64 connections | 13.9 µs | 17.3 µs | 0.80 |
| bytes an idle https connection (RSS), before the handshake was dropped at its end (ChaCha20) | 10,240 | 32,309 | 0.32 |
| bytes an idle https connection (RSS), after it, AES-128-GCM (both sides) | 5,546 | 32,309 | 0.17 |
| bytes an idle https connection (RSS), after it, ours ChaCha20 | 4,444 | 32,309 | 0.14 |
| bytes an idle http connection (RSS) | 2,261 | 20,640 | 0.11 |
| new https connections a second, one client, each handshaken and sent a request | 579 | 3,192 | 0.18 |

- At 64 and 256 connections both servers sit at the machine's plateau, as plain HTTP does (above).
- An idle Go connection holds its goroutine's stack and the bufio reader and writer of net/http (4 KiB each), and over TLS
  its crypto/tls Conn's buffers; a maxon one holds its service and its TLS state (below).
- New connections are the handshake: the server's samples are the curves, X25519's field squaring (`feSquareTimes`) and
  P-256's inversion (`MontgomeryModulus.power`, `loadMontgomery`), portable limb arithmetic against Go's assembly, as in the
  handshake row of the table above.

What an idle https connection holds (the RSS a piece adds, built 2000 at a time in one process, `HeapStats.scavenge`d, the
server's connection handshaken in memory against maxon's client), measured before and after two changes:
the TLS 1.2 flow, with its own copy of the server's configuration and entropy, made only once a hello settles
on TLS 1.2, where every handshake made it beside the TLS 1.3 one; and the handshake dropped at its end, its session going on
in a `TlsEstablishedEndpoint` without the transcript (`TlsConnection.settle`). The bench/idle lane is at 4000 connections.

| bytes a connection | before, AES-128-GCM | before, ChaCha20 | after, AES-128-GCM | after, ChaCha20 |
|---|---|---|---|---|
| idle https connection, bench/idle lane (RSS) | 11,239 | 10,441 | 5,546 | 4,444 |
| a connection's TLS, handshake begun (the server's flight sent, the client's Finished not come) | 8,224 | 7,348 | 6,348 | 5,447 |
| a connection's TLS, established and idle | 8,232 | 7,331 | 2,949 | 2,088 |
| a connection's TLS before any byte came | 4,759 | 4,784 | 2,859 | 2,859 |

By holder: the HTTP connection's own service, Wire and event entry, 2,261 (the plain lane); a copy of the server's
configuration (the certificate chain, the key and the lists of suites, groups and schemes), 1,286, and of the handshake's
entropy, 696-720, of which a TLS 1.3 handshake now holds one each until it ends and an established connection none; the
AEAD of each direction, 2 × 581 with AES-128-GCM (one key block of 432 bytes, below) and 2 × 139-229 with
ChaCha20-Poly1305 (its 32-byte key; the reading varies between runs); the application traffic secrets that a KeyUpdate
derives the next keys from, about 245 for the two; and the rest of the session that the connection keeps, its record layer,
the negotiated suite and protocol, the ALPN choice and whether the peer was verified, about 1,400. The peer chain is an empty
array without a client certificate, and with one the client's chain, 407 bytes of DER for a P-256 certificate like ours. The
rest of the 4,444-5,546 is what the server's reads and sends leave between the connection and the allocator's pages.

AES-128-GCM's key block (`AesGcmHardware.maxon`, `runtime/aes.maxon`) is 432 bytes: 256 of GHASH's table, the eight powers
H^1 to H^8 of the hash subkey, each beside its Karatsuba half (the XOR of its two lanes), so that an octet of blocks folds
with eight products, and the 176 bytes of the 11 round keys. The keys of the two directions differ, so no table is shared.
A table of the powers alone, 128 bytes, each half made from its power as it is read, measured with bench/crypto/aes-gcm.maxon
(best of 3, Apple M3): seal at 16 KiB 8,000 to 7,757 MB/s (-3%), open at 16 KiB 8,462 to 7,937 MB/s (-6%), seal at 64 B 950
to 951 MB/s, open at 64 B 1,196 to 1,212 MB/s. It saves 128 bytes a direction and costs the 16 KiB speed, so it was not
kept; four powers in place of eight would save the same 128 bytes and halve the products an octet folds at once.

## slice: copying a span of an array

What copying a span out of an array (`slice(a, endIndex: b).toArray()`; a slice alone is a view and copies nothing) costs a
byte, against Go's `make` and `copy` of the same.

- `bench/slice/slice.maxon <rounds>` copies out the whole of a 64 KiB `ByteArray`, and of an `Array with Count` of 8192
  elements (64 KiB of words), `rounds` times each, and prints `result <lane> <ns a round> <ps a byte>`.
- `bench/slice/gobench` (Go, `go build` only) makes a new slice of the length and copies the array into it.
- `benchrun slice` builds both and runs each; `--rounds` sets the rounds (20000 by default).

Measured on an Apple M3 (arm64 macOS), 20000 rounds, the median of three runs:

| lane | maxon | Go |
|---|---|---|
| slice-bytes-64k | 2837 ns, 43 ps a byte | 2554 ns, 39 ps a byte |
| slice-words-64k | 2922 ns, 44 ps a byte | 2544 ns, 38 ps a byte |

Both are one allocation and one copy of the bytes (`rt.array.appendSpan`, then the runtime's `copyBytes`). Before, a slice of
bytes pushed one element at a time, 1803 ps a byte, and a slice of words 275.

## push: an element pushed into the room an array keeps

What a push costs an element, the array cleared and filled again into its capacity, against Go's append of the same.

- `bench/push/push.maxon <rounds>` pushes 4096 elements into a `ByteArray` and into an `Array with Count`, `rounds` times each,
  and prints `result <lane> <ns a round> <ps an element>`.
- `bench/push/gobench` (Go, `go build` only) cuts a slice to length 0 and appends the same elements into the capacity it keeps.
- `benchrun push` builds both and runs each; `--rounds` sets the rounds (20000 by default).

Measured on an Apple M3 (arm64 macOS), 20000 rounds, three runs:

| lane | before | now | Go |
|---|---|---|---|
| push-bytes-4k | 1732 ps an element | 741-796 | 518-534 |
| push-words-4k | 1729-1737 | 514-568 | 277-285 |

A push reads the array's length and capacity and then stores the length (isel's pushInPlace). The arm64 encoder made the two
reads one ldp, and an ldp of 16 bytes cannot take its value from the 8-byte store of the round before: it waited for the store
to retire, 1.7 ns a time (a C loop of `ldp; add; str` to one header: 1.73 ns, of `ldr; ldr; add; str`: 0.27 to 0.31). It no
longer pairs two loads over a store through the same base earlier in their block or in a loop around it, nor two stores under
a narrower load after them (`stp` then an 8-byte `ldr` of one word: 1.99 ns, against 1.11 for two `str`), arm64PairForwards in
maxon-bin/backend/encode_arm64.maxon. What is left against Go is the per-element reads of the header and store of the length, which
a loop that only pushes to an array of its own could keep in registers.

## crypto: the graduated crypto against the old compiler

The same program on both sides shows whether conversion preserves the old compiler's speed.
`bench/crypto/aes-gcm.maxon` measures AES-128-GCM seal and open apart, at 16 KiB messages (1 GiB each way) and at 64-byte
messages (10,000,000 each way); `bench/crypto/crypto.maxon` measures SHA-256 and SHA-512 of 16 KiB, a ChaCha20-Poly1305 seal
of 16 KiB, HKDF-SHA-256 (32 bytes out), X25519 and P-256 ECDH shared secrets and an RSA-2048 PKCS #1 v1.5 SHA-256 verify (the
key and the signature are generated test values written into the file). Each line is one measurement, MB/s or ops/s and the
milliseconds it took; the programs check nothing and have no `//>` lines, so they are not in `tests/bench`.

`bench/crypto/maxon/` holds the original source of each, in the old dialect, which its `.maxonignore` leaves out of the
gate's layout and compile steps and of every source walk; the maxon files are its conversion
(the converter, `tools/convert/`, then `maxon fix`, which only changes a let to a var and adds the tries of checked arithmetic). Build and run
each three times on an otherwise idle machine:

    <old-compiler> build bench/crypto/maxon/aes-gcm.maxon --output=<dir>/aes-gcm-old-maxon      # from outside the old compiler's checkout
    maxon-bin/.maxon/maxon build bench/crypto/aes-gcm.maxon --output=<dir>/aes-gcm-maxon
    (the same for crypto.maxon; on Windows maxon-bin\.maxon\maxon.exe and maxon.exe)

To convert again: `maxon-bin/.maxon/maxon build tools/convert --output=bin/convert`, `MAXON_COMPILER=$PWD/bin/maxon bin/convert bench/crypto/maxon/aes-gcm.maxon > bench/crypto/aes-gcm.maxon`,
then `maxon-bin/.maxon/maxon fix bench/crypto/aes-gcm.maxon`.

On the Mac (arm64-macos, M-series, best of 3), after 2cd8b340:

| | old-maxon | maxon |
|---|---|---|
| AES-128-GCM seal, 16 KiB | 7876 MB/s | 8062 MB/s |
| AES-128-GCM open, 16 KiB | 8000 MB/s | 8462 MB/s |
| AES-128-GCM seal, 64 B | 1412 MB/s (23.1 M ops/s) | 956 MB/s (15.7 M ops/s) |
| AES-128-GCM open, 64 B | 1967 MB/s (32.3 M ops/s) | 1186 MB/s (19.2 M ops/s) |
| SHA-256, 16 KiB | 2782 MB/s | 2708 MB/s |
| SHA-512, 16 KiB | 330 MB/s | 404 MB/s |
| ChaCha20-Poly1305 seal, 16 KiB | 45 MB/s | 864 MB/s (310 on the portable rounds) |
| HKDF-SHA-256, 32 B | 510,204 ops/s | 542,005 ops/s |
| X25519 ECDH | 2,836 ops/s | 2,541 ops/s |
| P-256 ECDH | 940 ops/s | 1,365 ops/s |
| RSA-2048 verify | 219 ops/s | 1,254 ops/s |

Before 2cd8b340, AES-128-GCM gave 521 and 1530 MB/s at 16 KiB and 312 and 606 MB/s at 64 B: the library grew its output one
zeroed byte at a time.

### Loopback TLS

`bench/crypto/tlsloopback.maxon` sends 64 MB of application data one way through a TlsStream over TCP on 127.0.0.1, in 16 KiB
writes, a client to a server that is a service of the same program (on a strand of its own, in parallel), once with TLS 1.3
and once with TLS 1.2, and
prints the suite the handshake settled on, the MB/s and the time from the first write to the server's last read (a certificate
for `localhost` on a P-256 key is written into the file). The public API cannot force a suite, and both sides prefer
ChaCha20-Poly1305, so both runs measure it: 4867 (0x1303) is TLS_CHACHA20_POLY1305_SHA256, 52393 (0xCCA9)
ECDHE-ECDSA-CHACHA20-POLY1305; AES-GCM over TLS is not measured. `bench/crypto/maxon/tlsloopback.maxon` is the old compiler's version; the
maxon form is its conversion with the closes of the linear streams and listener written by hand where a failure leaves
them. Built and run as above.

On the Mac (arm64-macos, M-series, 3 runs each, every run within 2% of the others), after 59c0d838:

| | old-maxon | maxon |
|---|---|---|
| TLS 1.3, TLS_CHACHA20_POLY1305_SHA256, 64 MB | 21 MB/s (3010 ms) | 130 MB/s (486-500 ms) |
| TLS 1.2, ECDHE-ECDSA-CHACHA20-POLY1305, 64 MB | 21 MB/s (2989-2992 ms) | 129 MB/s (490-501 ms) |

### TLS against Go

The same programs on both sides: `bench/crypto/tlsloopback.maxon` and `bench/crypto/tlshandshakes.maxon`, and Go's
`bench/crypto/go/tlsloopback` and `bench/crypto/go/tlshandshakes` (crypto/tls; `go -C bench run ./crypto/go/tlsloopback`),
with one ECDSA P-256 certificate (`bench/crypto/go/tlscert`), X25519, client and server in one process over 127.0.0.1, and
for the handshakes a new TCP connection each and no resumption. Both sides' defaults settle on AES-128-GCM on
this processor; TLS 1.2 is also run with both held to one suite (maxon's setCipherSuites, Go's CipherSuites), and
maxon's TLS 1.3 to ChaCha20, which crypto/tls cannot be held to. On the Mac (arm64-macos, Go 1.27.4, best of 3; the loopback rows again with the open in place):

| | maxon | Go | Go / maxon |
|---|---|---|---|
| 64 MB loopback, TLS 1.3, defaults (both AES-128-GCM) | 3047 MB/s (941 before) | 2909 MB/s | 1.0× (2.8× before) |
| 64 MB loopback, TLS 1.2, both held to ECDHE-ECDSA-AES128-GCM | 2560 MB/s (1015 before) | 2782 MB/s | 1.1× (2.6× before) |
| 64 MB loopback, TLS 1.2, both held to ECDHE-ECDSA-CHACHA20-POLY1305 | 627 MB/s (247 on the portable rounds) | 790 MB/s | 1.3× (3.1× before) |
| 64 MB loopback, TLS 1.3, ours held to CHACHA20 (Go takes no 1.3 suite) | 653 MB/s (248 on the portable rounds) | — | |
| 1 GiB loopback, TLS 1.3, AES-128-GCM | 3020 MB/s (2836 before the seal in place, 2844 before the open in place, 2694 before the read path's copies, 940 before) | — | |
| full handshakes a second, TLS 1.3 | 1287 (270 before the curves' fields) | 3742 | 2.9× (13.9× before) |
| full handshakes a second, TLS 1.2 | 1249 (269 before the curves' fields) | 3560 | 2.9× (13.1× before) |

Since the default suites follow the processor (AES-GCM first with the AES instructions), both sides settle on AES-128-GCM
here; `tlsloopback` also holds each side to one suite with `setCipherSuites`. Before that, ours settled on ChaCha20 for
TLS 1.3 at 135 MB/s, 19.7× behind Go's AES-GCM.

`tlshandshakes.maxon`'s server is a service of its own too (`Acceptor`), as Go's is a goroutine. Unlike the transfer, the
handshake rate did not move with it (TLS 1.3 916-946 before and after): a handshake is flights each side waits for, so both
programs use about one core, maxon real 4.39 s, user 3.63 s, sys 0.30 s for the two runs, Go real 1.09 s, user 0.89 s,
sys 0.22 s.

The "before" figures of the transfer had two causes, each about half the gap (1 GiB, TLS 1.3, AES-128-GCM, best of 3):
- The server was an `async` call of main's, a coroutine of main's strand, so the client's seals and sends and the server's
  reads and opens took turns on one thread (1.1 cores: real 1.03 s, user 0.75 s, sys 0.41 s), where Go's server goroutine runs on
  a core of its own. `tlsloopback.maxon`'s server is now a service (`Drainer`), whose message reads on a strand of its own
  while main writes: 940 to 1,855 MB/s. Go's side already ran its server on a goroutine of its own.
- The record path copied each 16 KiB record about six times on its way out and nine on its way in. A record is now sealed
  into its own bytes (`AesGcm.sealInto` behind `TlsRecordState.sealInto`, TLS 1.3 and 1.2), whole data that is one fragment
  is sealed with no slice cut first, a writer's records and a session's received plaintext are moved out
  (`exchange`) rather than cloned, the received plaintext is the opened record's own bytes, cut at the content type
  (`truncate`), the first record to send is moved into an empty buffer, and a TlsStream's read is fed to its connection
  without a copy (`TlsConnection.feedOwned`). A record through a TlsRecordWriter, AES-128-GCM, 16 KiB, best of 3: 4.27 to
  3.05 µs; opened by its protection: 2.92 to 2.71 µs; the AEAD alone seals in 2.05 µs. With both: 2,645-2,708 MB/s, with the
  coroutine and the copies fixed 1,390.
- After that, the copies that `rt.copyBytes` made were 24% of the busy samples of a 1 GiB loopback (`sample`, the
  callers by `debug --symbolize image=`), and nearly none of them were an array growing (`collectionMove`'s 33 of 698):
  they were the data moved on. A read went into a chunk of its own and was appended to the connection's bytes after a
  record that had not come whole (`feedOwned`); the plaintext went into the stream's backlog and out of it again for the
  reader (`ByteBacklog.append`, `take`); and a TLS 1.3 seal cloned the plaintext, whose clone zeroed its buffer first
  (`zeroRange`, 5%). Now a read appends to the connection's own bytes in place (`TcpClient.readSomeInto`, a blocking read
  after the bytes a buffer holds; `TlsConnection.takeInbound`), a read whose backlog is empty takes the plaintext as it
  came, and the seal's inner plaintext is made unzeroed. `rt.copyBytes` is 14% now, the copies left the record cut from the
  connection's bytes, its body cut from its header for the AEAD, the open's output (the ciphertext the routine decrypts
  in place) and the seal's (the plaintext it encrypts in place): 2,694 to 2,828 MB/s, best of 3.
- A record is now opened where it lies in the connection's bytes (`TlsConnection.cutRecords` gives the endpoint its range,
  `TlsEndpoint.receiveIn`, and the protection opens it there, `Tls13RecordProtection.openIn` on the AEAD's `openInPlace`):
  the record's and the body's slices and the open's output are gone, and the plaintext cut out of the record is the one
  copy. `rt.copyBytes` went from 12.7% to 10.5% of the busy samples of an 8 GiB transfer (two `sample`s of 2 s), and the 1
  GiB row from 2,844 to 2,884 MB/s, best of 3 alternated runs. That open checked the tag before it wrote a byte, so its
  GHASH was a pass of its own ahead of the counter mode (`aesGhash`, 15.5%), where the copying open stitched the two.
- The open in place is now one pass, as Go's assembly is: the counter mode with GHASH stitched in, each octet hashed before
  it is decrypted where it lies, and a tag that does not match zeroes the range (`aesGcmRangePass`); ChaCha20-Poly1305
  hashes and decrypts a 4 KiB stretch at a time (`Poly1305Aead`). Against the two-pass open (bf47ea0a), best of 3: an
  AES-128-GCM open of a 16 KiB record 2,495 to 1,692 ns, and ChaCha20-Poly1305's 16.87 to 16.95 µs, its Poly1305 and its
  key stream already reading the range where it lies. In an 8 GiB transfer (two `sample`s of 2 s) `aesGhash` went from
  17.5% of the busy samples to 0.3% and the receiver's samples under `cutRecords` from 1,115 to 685, now below the
  sender's 889 under `writeFragments`; `rt.copyBytes` is 9.0% (9.4% before). The transfer is the sender's now, its seal and
  its socket writes, so the 1 GiB row stays where it was (best of 3 alternated runs, 2,852 before, 2,805 after): the open's
  saving shows as the receiver waiting in `read` (10.5% to 17.8%). ChaCha20's rows are within their runs' spread.
- A record is now sealed where it is built (`Tls13RecordProtection.seal`, `Tls12RecordProtection.seal`): the header, the
  plaintext, the content type and the tag's room are written into the record's own bytes and the AEAD seals the range
  there (`sealInPlace`), ChaCha20-Poly1305 a 4 KiB stretch at a time in one pass, so the inner plaintext, the sealed array
  and its append are gone and the plaintext copied in is the one copy. Against 594eed68, best of 3 alternated runs: a
  16 KiB TLS 1.3 record sealed in 2,419 to 2,212 ns with AES-128-GCM and 19,450 to 18,610 ns with ChaCha20-Poly1305; the
  1 GiB row 2,836 to 3,020 MB/s; and in an 8 GiB transfer (two `sample`s of 2 s) the sender's samples under
  `writeFragments` 858 to 741 (29.5% to 25.5% of the busy ones), below the receiver's 836 under `cutRecords`, which bounds
  the transfer again. The 64 MB rows are the table's, Go's taken in the same runs.

The records are 16 KiB whole (4,096 a way for 64 MB, 16,406 bytes on the wire; the server reads 2,087 chunks of 32 KiB), so
`aesGhash` folds only the last octet of a record and the block of the lengths, 9 of its 1,025 blocks; the rest is the
stitched GHASH of `aesCtr`, which hashes each octet as it writes the next. The preemption counts
(the scheduler's asks and signals, schedPreemptAsksOffset and schedPreemptStopsOffset, read by a probe that is not committed),
1 GiB with the coroutine: 348 asks and 590 signals in 1.09 s, about 3.2 asks a 10 ms slice where the design is one; with the
service: 21 asks and 209 signals in 0.57 s, most of them asks again of a thread that has not yet taken its stop.

Where the time goes (`sample` of a build that wrote its debug info, symbolized with `maxon debug --symbolize`):
- The transfer, with the same suite: the ChaCha20 key stream. It ran on a portable loop over 32-bit words, where Go's is
  NEON assembly, and now runs four blocks at a time on the vectors (`runtime/chacha.maxon`, `__Builtins.chacha20Xor`): the key
  stream alone 1,240 MB/s at 16 KiB, Poly1305 3,790 MB/s (64-bit limbs with `mulHigh`), so a seal is three quarters ChaCha20.
  A quarter round's rotations by 12 and 7 are two masked shifts of the 64-bit lanes here; the shifts of 32-bit lanes
  (`__Raw.vectorShiftLanes32Left`/`Right`, which the seed does not know yet) make them one each way, which measured 1,460 MB/s
  for the key stream, 992 MB/s for the seal and 653 MB/s for the TLS 1.2 loopback, once the seed is renewed.
- A handshake: the curves, the CPU's samples being X25519's field squaring (`feSquareTimes`, 42%) and P-256's inversion and
  Montgomery loads (`MontgomeryModulus.power`, `loadMontgomery`, `nistLimbsFromBytes`, 35%): four X25519 operations and an
  ECDSA sign and verify, portable limb arithmetic against Go's assembly. The rest of the process waits on the other side.

#### Where a TLS 1.3 handshake's CPU goes, after the curves' own fields (main at 4864b0e1)

A handshake of `tlshandshakes` (TLS 1.3, X25519, the ECDSA P-256 certificate, client and server in one process) cost
1,040 µs of CPU, both sides together (2,000 handshakes: user 1.79 s, sys 0.29 s), where Go's costs 279 µs (8,000: user
1.81 s, sys 0.42 s). Timed by a clock around each step (a measurement build, not committed), per handshake, then and now
(the optimizer's promotions of d9e651bf and e0ef7092, then the client's and the listener's entropy drawing only the key pairs
they send, then the roots parsed once, then a one-shot SHA-256 for a short message, with HMAC on it, at 39cd3ea2, then verify's u2 Q in Jacobian coordinates):

| phase | calls | µs | µs now | Go's same work, µs | what would close it |
|---|---|---|---|---|---|
| key exchange, X25519 (publicKey 95 µs, sharedSecret 94 µs, each side one of each; now 65 each) | 4 | 378 | 258 | 106 (26.5 each) | the field: Fe25519 is 25 ns a multiplication, written in the shape the optimizer does not inline (tuple returns, mutated locals; `curve25519FieldTimes`, the manual bench of `stdlib/crypto/curves/Benches.manual.maxtest`, times it); its one-word form would be about 10 ns |
| key shares made and never sent: a P-256 key pair on each side | 2 | 129 | 0 | 0 | done: the entropy a client and a listener make draws only the pairs they send (`forHandshake`, beside maxon's `fresh`, in `TlsClientConfig.maxon` and `TlsServerConfig.maxon`), and another group's where it is needed (`tlsSecretDrawn`) |
| certificate verify, ECDSA P-256 (the client's CertificateVerify) | 1 | 195 | 161 | 40 | variable time is allowed here, and u2 Q now takes it: Jacobian coordinates, whose doubling for a = -3 is 3 multiplications and 5 squarings where the complete one is 8, 3 and two by b, and signed windows of 5 bits (a width-5 NAF) over the odd multiples Q to 15Q, some 43 additions where the fixed window of 4 bits made 64 (`p256DoubleMultiple`: 191 µs, now 155). Of the 155, u2 Q's 256 doublings and additions are 90 (some 0.3 µs a doubling, of which the field's additions and subtractions are near half), u1 G's comb 43, the tables 6 and the inversion to affine 5; what is left is the field (20 ns a multiplication against Go's assembly) and the comb's complete additions |
| signature, ECDSA P-256 sign (the server's CertificateVerify) | 1 | 82 | 83 | 17 | the field, and a wider comb |
| HMAC (HKDF's expansions and extractions, the Finished keys) | 49 | 44 | 35 | 10 (0.21 each) | the digest's fixed cost: a SHA-256 of 32 bytes was 310 ns, against Go's 40 ns, `Digest.finalize` padding a byte at a time and cloning its pending bytes. Now a message of up to 247 bytes is padded once and compressed in one call (`sha256HardwareOnce`), and an HMAC of up to 183 bytes takes that path: 191 ns a digest, 674 ns an HMAC (from 884), and the HKDF of crypto.maxon 1.41 µs (from 1.83). What is left is the digest's allocations and the HMAC's four digests where Go keeps the keyed states |
| X.509 parse (the client's root, again each handshake, and the server's leaf twice; now the leaf alone) | 3, now 2 | 22 | 14 | — | done for the roots: the client's options and a listener's settings parse them once into a frozen pool that each connection's peer shares. The leaf is parsed by `tlsAuthenticateChain` and again by `X509.verifyUnder`; giving the second its parse changes the `TlsPeerAuthenticator` interface, which the converted replay's peer implements. The server's identity is parsed once already, with its options; its configuration is cloned twice a connection, at 159 ns a clone |
| transcript hash | 10 | 6 | 5 | — | the same digest cost; the streaming `Digest.finalize` now pads in one step and takes its pending bytes rather than cloning them |
| record seal and open (AES-128-GCM, seven small records) | 7 | 1 | 1 | — | nothing |
| the rest: the codecs and the state machines, allocation, the socket (sys alone 145, now 65) | | 183 | 96 | | |
| the whole handshake, CPU | | 1,040 | 660 | 279 | |

The last column's total is the TLS 1.3 run alone, untimed (2,000 handshakes: user 1.19 s, sys 0.13 s, best of 3; 1.25 s
and 0.13 s before verify's Jacobian windows). The one-shot digest's 11 µs was within that run's noise, as was its change to
`tlshandshakes`; verify's 36 µs is not: best of 3 alternated runs, 1,234 and 1,204 handshakes a second before, 1,297 and
1,259 after (TLS 1.3, TLS 1.2), and crypto.maxon's p256-verify 5,154 and 6,493 operations a second.

Go's figures are its own primitives timed the same way (crypto/ecdh, crypto/ecdsa, crypto/hmac on this Mac); its server is
held to X25519 (`CurvePreferences`), so it makes no P-256 key share.

P-256's fixed base, stage 1 (the generator's tables in Go's purego layout: 64 window tables of j 16^w G, j from 0 to 15,
so k G is 64 masked lookups and complete additions with no doubling, read from the generated tables where they are, where
the comb took 32 complete doublings and 64 additions over 8 tables copied into its workspace each call). Measured in one
session, main and the change and Go alternated, on a busier Mac than the table's (Go's handshake 315 µs there, 279 here):
`EcdhP256.publicKey` 76.5 to 60.0 µs, ECDSA sign 90.3 to 73.2 µs (Go 20.4), verify 180.7 to 168.3 µs (Go 48.6, its u1 G by
the same tables, the zero digits skipped), and the TLS 1.3 handshake, best of 3 of 2,000, 735 to 705 µs of CPU (Go 315).
The dudect check of k G (tests/library, by hand): t = -1.08.

Neither sampling profiler gives this split here. `sample` of a build that wrote its debug info (two runs of 7 s, 8,622 busy samples)
put 43% of the busy samples in the digests (`runtime::shaCompress` 17%, `Digest.finalize` 10%, `hmac` 9%), 22% in
allocation and copies (`runtime::alloc` 5%, `free` 4%, `collectionExtend`, `collectionReserve`), 15% in `read`, and 4% in
the curves, against the clock's 76% for the curves; Go's pprof of its own program put 81% in `syscall.rawsyscalln` and
none above 10 ms in its curves. Both lean to the code around the system calls on this host. Two notes for whoever symbolizes
`sample`'s output: the offsets that `sample` prints are from the image's start, so pass them as `image=0x...` to
`debug --symbolize`, which takes the place of `__text` (0x400 in on macOS) off each (a bare offset is from `__text`; without it, `Digest.finalize`'s padding
loop names itself `Digest.loadHardwareState` and `shaCompress`'s samples a socket stub); and `runtime::shaCompress` is
the hardware SHA-256 (its disassembly is `sha256h`, `sha256h2`, `sha256su0` and `sha256su1`, 16 of each round pair a block),
about 20 ns a block. Five handshakes compress 1,610 blocks, one at a time, 322 a handshake, of 64 bytes each but for the
transcript's (852 at most).

#### Where the TLS 1.3 handshake stands (2026-11-30, main at b86095ae, Go 1.27.4)

The speed work stopped here, the handshake being close to Go's. Measured in one session on this Mac (macOS 26.5, arm64),
main and Go alternated, µs of CPU (the handshake both sides together, best of 3 of 2,000; the primitives per operation):

| | maxon | Go 1.27.4 |
|---|---|---|
| TLS 1.3 handshake (X25519, ECDSA P-256 certificate) | 385–390 | 285–290 |
| X25519, each (four a handshake) | 38 | 31.4 |
| ECDSA P-256 sign | 41.0 | 17.9 |
| ECDSA P-256 verify | 95.5 | 42.6 |
| ECDH P-256 k G, with the affine form | 32.3 | 8.2 |
| HMAC-SHA-256 of 32 bytes | 0.385 | 0.255 |

The X25519 row is from the session before (B3's, on a busier Mac, Go 31.3 there). From 705 µs that morning, the landings
were: the running transcript hash (a6b21c60); the carry pairs in either order, a plain sum as their word and chains lifted
together (06808efb, -70 µs); P-256's field and order multiply and square in fiat's rows (7b1b0ada, its field now faster than
Go's pure-Go fiat, 16.3 against 18.1 ns a multiplication); arm64's zero register for a carry's word of 0 (899ae8e3); the
inlining of straight-line hot code (ed117630, X25519 76 to 38 µs, -155 µs); HMAC's keyed states (1e303604, -15 µs); and a
copy of a module constant that is only lent being the constant (b86095ae, the 96 KB table of the generator copied twice a
handshake, -196 KB and -10 µs). Go's P-256 on arm64 is assembly (a field multiplication about 10.5 ns), which is most of what
is left of sign and verify.

Known items not done, by their size a handshake:

- P-256's k G in Go's full table design (43 affine tables of 32 points, signed 6-bit windows, the complete mixed addition of
  Renes, Costello and Batina for a = -3, a constant-time select reading the frozen table in place): 10 to 15 µs of sign.
- X25519's loop calls `feSwap` twice a bit, which still calls `feLoad` (a five-word tuple returned through a frame area) and
  `feStore` out of line, all in one module: about 15 µs, a gap of the compiler's inlining.
- Three shapes the carry pairs and the selection miss: a carry with no sum (`_, c = Add64(...)`), adds, cset and cmp where
  one adds feeding the next adcs is due (4 a multiplication); a row's top word, high plus carry, cset and add where an adc of
  xzr is due (8 a multiplication); and a constant written again before both the mul and the umulh of one product. 2 to 3 µs.
- Verify's x compared as r Z^2 against X (and r + n), which saves its inversion to affine, and a variable-time inverse of the
  public s, which costs about what Go's addition chain does: 4 to 5 µs together.
- The handshake allocates 5,762 times (276 KB) where Go's allocates 830 times (74 KB): of what is avoidable by ownership, the
  DER and X.509 readers clone the bytes they only read (466 a handshake), `TlsReader` clones its buffer for each sub-vector
  (161), and the records' constructors clone their parameters (about 100, with Map growth), about 8 µs; the rest is inherent.

## ffi: what crossing to C costs

`bench/ffi/ffi.maxon` times the ways across the safe FFI ([Foreign Libraries](../docs/LANGUAGE_REFERENCE.md#foreign-libraries))
over the system's C library on Windows, Linux and macOS: a call of `abs`, a callback (a `qsort` of 10,000 numbers over its
comparisons), and 8 MiB lent, lent and copied by C, lent with `mutates` and written into a block with `writeBlock`. It prints
the time of one of each, the best of five batches. No `benchrun` verb drives it:

```sh
./maxon-bin/.maxon/maxon build bench/ffi/ffi.maxon --output=bin/ffi
bin/ffi
```
