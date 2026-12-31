# Concurrency: Maxon against Go

An instrument for one question: how do Maxon's coroutines (`async` / `await`) and services (`spawn`)
compare with goroutines, channels and mutexes in Go, on the same work, on the same machine? Eight
workloads exist as one Maxon program (`<workload>.maxon`) and one Go program (`<workload>/main.go`) that
print the same line, `<workload> <value>`; a ninth, `spawn-reply`, sets a second Go program against the
Maxon program of `spawn-many`, and both print that name. `tools/benchrun concurrency` builds both sides, verifies that
the outputs agree, runs them interleaved at matched processor counts and reports wall time, CPU time and
peak memory with the Maxon/Go ratio of each. The ratio is the number the optimization loop drives
at 1.0; rows are logged in `docs/concurrency-benchmark-log.md`.

It is an INSTRUMENT: it exits 0 whatever the ratio is. Non-zero means the measurement itself is invalid.

## Layout

```text
bench/concurrency/
  <workload>.maxon          the Maxon program
  <workload>/main.go        the Go program, the oracle for its output
  internal/argv/argv.go     the Go programs' shared argument reader
  go.mod                    the Go module (maxon.dev/bench/concurrency)
  out/                      builds and the last run (gitignored)
```

The gate's step `examples and benchmarks` compiles the Maxon programs for every target, and the harness checks
their output against the Go programs' on every run that has Go. The harness is not a test: a timing cannot be a
spec case, because `specs/sched-preempt.md` rules out wall-clock budgets and the suite has no Go arm.

Every program reads its sizes from `argv` and falls back to the same defaults in both languages. None
depends on the processor count except worker-pool's worker count, which is the processor count by
definition.

## The workloads

| Workload | Arguments (default) | Output | Go | Maxon | Exercises |
|---|---|---|---|---|---|
| thread-ring | `N` (1000) | the 1-based label of the thread holding the token when it reaches 0, with 503 threads | 503 goroutines, each blocked on its own `sync.Mutex`; the token is handed on by unlocking the next | 503 services; `pass(ring, remaining)` is a reply-less message to the successor, which the node reads out of the frozen ring array the message carries; the holder at 0 reports to a `Reporter` service | send, park, wake |
| ping-pong | `N` (1000000) | the sum of `i+1` over the rounds | two goroutines on unbuffered channels | `main` and one `Partner` service; `try await partner.ping(i)` each round | the reply path: cell, await, completion |
| fan-in | `M` (100000) | the total of `p*M+j` over 64 producers | 64 producer goroutines send to one consumer on a channel of capacity 1024 | 64 `async` producer coroutines of `main` send reply-less messages to one `Sink`, whose mailbox takes every send; each coroutine's promise resolves with its count; then one awaited total | one mailbox under contention, the global lock |
| worker-pool | `T K` (4096 250000) | the sum of the xorshift kernel's results over `T` tasks | `GOMAXPROCS` workers range over a buffered job channel and write a buffered result channel | `Scheduler.processorCount()` `Worker` services; task `t` goes to worker `t mod count`; every reply is awaited and summed | parallel scaling |
| spawn-many | `S` (100000) | the sum of `i*2` over `S` threads | `S` goroutines write into a slice behind a `WaitGroup` | `S` `Doubler` services, one reply method each, all awaited and summed | spawn cost, the stack pool, peak memory |
| spawn-reply | as spawn-many | as spawn-many | `S` goroutines, each with a channel of its own that takes one request; the goroutine answers on the reply channel that the request carries, and ends when its channel is closed | the program of spawn-many | the same, with a message and a reply on both sides |
| coroutine-churn | `N` (100000) | the sum of `i` over `N` coroutines that each yield once | `N` goroutines, each `runtime.Gosched()` once, at `GOMAXPROCS=1` | `N` `async` calls, each `Scheduler.yield()` once; all awaited | `async` spawn, park, await, with no parallelism |
| shared-counter | `M` (100000) | the number of increments, `64*M` | 64 incrementer goroutines send `M` increments each to one counter goroutine that owns the count, on a channel of capacity 1024; each incrementer signals its own `done` channel; then one read request carrying a reply channel | 64 `async` incrementer coroutines of `main` send `M` reply-less `inc()` to one `Counter` service, whose mailbox takes every send; each coroutine's promise resolves with its count; then one awaited `read()` | state owned by one thread, one mailbox under contention |
| send-delay | `N M H` (64 5000 1000) | the number of messages, `N*M`; the median and the 99th percentile of the delay from a send to its handler, in microseconds, go to standard error | `N` goroutines send `M` messages each without a pause to one goroutine, on a channel of capacity 64, whose every message takes `H` nanoseconds | `N` `async` coroutines of `main` send as many to one `Sink`, whose handler takes as long | how long a message waits behind the other senders of a service that cannot keep up |

The worker-pool kernel, identical in both languages:

```text
x := uint64(task) + 1
repeat K times: x ^= x<<13; x ^= x>>7; x ^= x<<17
result = x >> 32
```

### Fairness rulings

Go has channels and mutexes; Maxon has neither. Each Maxon program takes the nearest idiomatic shape and
is NOT bent to dodge a runtime cost, because the cost is what the instrument exists to see.

- **A service is not a goroutine, and a message is not a channel send.** Maxon's tool for a thread of
  its own is a service, and the only way to talk to it is a message handled one at a time from a FIFO
  mailbox.
- **A mailbox has no capacity, and a sender that gets ahead of its receiver parks.** Go's channels in fan-in
  and shared-counter hold 1024 and park a sender on the full channel's `sendq` until the receiver makes
  room. A Maxon mailbox takes every send and the runtime's backpressure slows the sender: once the receiver
  is behind, with 64 messages queued, one of `main`'s coroutines parks at its send until the receiver has
  started what was counted ahead of it (`docs/SUBSET.md`, "Backpressure"). The senders therefore park at
  different points in the two languages, and peak memory holds a different backlog.
- **The senders are coroutines of `main`.** They share `main`'s strand, where Go's 64 sender goroutines
  spread over every processor.
- **spawn-many** pays a message and a reply round trip per Maxon service, where each goroutine writes
  one slice slot, so its ratio is skewed against Maxon by the messaging on top of the spawn. It says what
  a Go programmer pays for many short tasks, against what a Maxon programmer pays for them.
- **spawn-reply** gives Go the work of the Maxon program: a goroutine with an inbox, one request, one
  reply on a channel of its own, and the close of the inbox. It says what a task and its messages cost in
  each runtime. One difference is left, in both workloads: `stop()` in the Maxon program returns once the
  service has ended, so that its services run one after another, while `main` in Go starts every goroutine
  without a wait. More processors can therefore speed up the Go programs and not the Maxon one.
- **thread-ring** cannot await its successor: a message that awaits a reply waits while holding its
  service, which is E3221. The holder at 0 therefore sends a reply-less report to a `Reporter` service,
  `main` parks in `Scheduler.quiesce()` until the ring is idle and then asks the reporter who holds the
  token. No node holds its successor: every message carries the ring as a frozen array of
  handles and the node looks its successor up in it. The Go program reports over a channel.
- **worker-pool** distributes tasks round-robin by `t mod count` at the send. Go's workers pull tasks
  from a channel as they finish; Maxon has no multi-consumer queue, so the load balance is static. The
  tasks are uniform, so the balance is equal. Every task is queued at once, as Go's job channel is sized
  to hold them all. The Maxon/Go ratio is mostly single-thread kernel
  codegen; the scaling signal is `P = N` over `P = 1` within each language.
- **coroutine-churn** compares against Go at `GOMAXPROCS=1` at every processor count. Maxon coroutines
  share one strand and never run in parallel; a Go arm free to use every processor would not be the same
  work. In the log and the tables a trailing `*` on `P` marks the pin.
- **shared-counter** compares an actor to an actor: the Go counter goroutine owns the count as the
  `Counter` service does, an increment is a channel send as `inc()` is a message, and the final read is
  a request carrying a reply channel as `read()` is an awaited reply.
- **The kernel uses `bits(64)`.** `or` and `xor` give a signed `int` (see `specs/bitwise-operators.md`),
  so the Maxon kernel casts each `xor` back `as Word` to keep the following `shr` a zero-filling shift.
  Without the casts the shift sign-fills and the answer is wrong from the seventh round of task 0.
- **Each program reads its sizes with `CommandLine.readOptionalIntArgument`.** `maxon build <file>` compiles that file alone,
  and the stdlib's `CommandLine.readOptionalIntArgument(position, otherwise:)` is the argument reader the programs share, as
  the Go programs share `internal/argv`.

## Sizes

Some Go defaults above are small: spawn-many and coroutine-churn finish in tens of milliseconds, and
thread-ring's `1000` is a smoke value. The harness therefore always passes explicit sizes, chosen so
each Go run takes roughly 0.2 to 2 s on the reference host (Intel Core i7-8700, 6C/12T, 16 GB) at
`P = 1` and `P = 12`. The memory ceiling of that host bounds coroutine-churn: a parked Maxon coroutine costs about
3.4 KB, 2 KB of it stack, so a million asks for 3.4 GB.

| Workload | Arguments the harness passes |
|---|---|
| thread-ring | 3000000 (the Benchmarks Game used 50000000) |
| ping-pong | 1000000 |
| fan-in | 100000 (64 producers, 6.4 million sends) |
| worker-pool | 6000 250000 |
| spawn-many, spawn-reply | 200000 |
| coroutine-churn | 200000 |
| shared-counter | 200000 (64 incrementers, 12.8 million sends) |
| send-delay | 256 4000 1000 (1.024 million sends) |

The sizes live in `allConcurrencyWorkloads` in `tools/benchrun/concurrency.maxon`; the log row for a measurement
records the arguments it used.

## The harness

The harness is the verb `concurrency` of `tools/benchrun`. From the repository's root, after `gate build`:

```bash
maxon-bin/.maxon/maxon build tools/benchrun --output=bin/benchrun
bin/benchrun concurrency                                      # every workload, the slot compiler, 5 runs
bin/benchrun concurrency --runs=3 --filter=ping-pong --filter=fan-in
bin/benchrun concurrency --ref=<pre-change-sha> --note="..."  # A/B: the control commit's compiler and programs vs slot
bin/benchrun concurrency --host=wsl                           # the x64-linux lane, inside WSL (Windows host)
bin/benchrun concurrency --host=wsl --wsl-distribution=Debian # the same, in that distribution, not the default one
bin/benchrun concurrency --host=orb                           # the arm64-linux lane, inside OrbStack (macOS host)
bin/benchrun concurrency --json                               # also out/<host>/last-run.json
```

On Windows the two paths are `maxon-bin\.maxon\maxon.exe` and `bin\benchrun.exe`.

| Lane | Run | Maxon target | Go | `host` in the log |
|---|---|---|---|---|
| x64-windows | on Windows | `x64-windows` | Windows `amd64` | `windows` |
| x64-linux | `--host=wsl` on Windows | `x64-linux`, cross-built by the Windows compiler | cross-built on Windows, run inside WSL | `wsl` |
| arm64-macos | on a Mac | `arm64-macos`, built by the Mac's compiler | macOS `arm64` | `macos` |
| arm64-linux | `--host=orb` on a Mac | `arm64-linux`, cross-built by the Mac's compiler | cross-built on the Mac, run inside an OrbStack machine | `orb` |
| Linux host | on Linux | the host's own target, built by the host's compiler | Linux | `linux` |

- **Go is located** through `MAXON_GO`, then `go` on `PATH`, then `C:\Program Files\Go\bin\go.exe` on
  Windows or `~/.local/go/bin/go` elsewhere. A `MAXON_GO` that names no executable is refused, never
  skipped over. For a guest it is the host's Go, which cross-builds. Go builds land in `out/<host>/go/`,
  cached by a hash of the program's sources, `internal/` and `go.mod`, the `go version` line, the target
  settings `go env` reports (`GOOS`, `GOARCH`, `GOAMD64`, `GOARM64`, `GOEXPERIMENT`, `CGO_ENABLED`) and the
  build flags.
- **Without Go** the Maxon arms run alone. Each output must have the workload's form, `<workload> <digits>`,
  and every run of every arm must print what the first one did; the tables have no Go column and no ratio,
  and the run's last line says what was left out. `--note` is then refused, since a row compares with Go.
- **Maxon is built once per arm** into `out/<host>/maxon/<arm>/`: `slot` (the compiler in
  `maxon-bin/.maxon`), `--ref=<sha>` (a compiler built from that commit in a worktree,
  `out/ref-<sha>/tree/`), or `--compiler=<path> --label=<name>`. The worktree is deleted as soon as the
  compiler is built; what stays in `out/ref-<sha>/` is the binary and the `stdlib/`, `runtime/` and
  `scriptlib/` directories it finds by walking up from itself, and a later run with the same sha reuses it.
  `--keep-refs=N` (default 8) bounds the cache: each run keeps N refs, its own among them, and deletes the
  least recently used beyond that with their arm directories, and any entry that holds no compiler. `out/`
  carries a `.maxonignore`, which the VS Code Test Explorer, the language server and `maxon build` skip;
  `bin/benchrun tidy bench/concurrency/out` marks a directory and prunes it without a run. A run holds an OS
  lock on `out/` for its whole life; a second run on the same `out/` is refused, naming the holder, and takes
  its own `--out-dir`. `--out-dir` may not be a checkout (a directory holding `.git`) or this repository's
  root or one of its parents. A ref is built the way CI builds it, from the seed its
  `tools/scripts/seed-tag` pins. When the invoking tree holds that seed installed whole for the host, its staging is
  copied into the worktree, and its compiler and record to `.bootstrap/maxon` there too, where a commit's
  `build-from-seed.sh` asks for them; otherwise the
  worktree's own `tools/scripts/fetch-seed.sh` downloads it with `curl`, with no sign-in. The worktree's own
  `tools/scripts/build-from-seed.sh`, or its `tools/gate.sh build` where the commit has no such script, then builds `C1` and then
  `C2`, so the control carries its own runtime.
  It is always built on the host the harness runs on, with Git for Windows' `bash` on Windows, and any
  failure is a build failure (exit 2).
- **Each arm compiles its own commit's programs.** A `--ref` arm compiles the workloads as its
  commit holds them, written to `out/ref-<sha>/sources/bench/concurrency/<workload>.maxon`; `slot` and
  `--compiler` arms compile this tree's. Where a workload's source changed between the two commits, an A/B
  therefore compares two PROGRAMS, each built by its own compiler, and the session header's `programs:` line
  names every such workload. A workload the ref's commit does not have is a build failure (exit 2). The Go
  programs are always this tree's. Labels compare case-insensitively, two arms with one label are refused,
  and `go` is reserved for the Go arm; each is a usage error (exit 3).
- **Processor counts.** Every workload runs at `P` in {1, the machine's processor count}, with
  `MAXON_MAX_PROCS=P` matched by `GOMAXPROCS=P`; coroutine-churn's Go arm stays at 1. The machine's count is
  that of the processors the harness may run on (on Linux, its affinity mask), whatever `MAXON_MAX_PROCS`
  says of the harness itself.
- **Verification.** The first run of a workload, Go's at `P=1`, fixes the expected output, which is the
  workload's name and a number. Every run of every arm, warm-ups included, must print it byte for byte and
  exit 0. Every Maxon arm is built with `--count-allocations`, and its leak exit (`leakExitCode` of
  `maxon-bin/backend/abi.tsv`) is reported as a LEAK. Any other mismatch, crash or run past 30 minutes is a
  verification failure (exit 1); a run past its time, and an interrupt, end the program and every process it
  started.
- **Timing.** Each arm runs `--warmup` untimed runs (default 1), then `--runs` timed runs interleaved,
  alternating order each round. It reports three figures per arm as a median with its spread (max - min over
  the median), and the Maxon/Go ratio of the medians:
  - wall time, from the start of the program to the end of the harness's run of it, its process start
    included;
  - CPU time, the user and system time of the process;
  - peak memory, the most memory the process held resident at once (on Windows its peak working set). On
    Linux a child's peak is at least what the run's reaper held, which is a small floor.

  CPU time and peak are what the library's `ProcessUse` reports of the run; a system that gives neither ends
  the harness with a build failure. On a Mac the processor count is the logical core count, efficiency cores
  included, so `P = N` runs some threads on the slower cores in both languages.
- **`--host=wsl`** (Windows only). The Windows compiler cross-builds the Maxon programs for `x64-linux`, the
  Windows Go cross-builds the Go programs, and the checkout's compiler cross-builds `tools/benchrun`, which
  runs inside WSL through `wsl.exe`, in WSL's default distribution or the one that
  `--wsl-distribution=<name>` names; the header's `host` line says which. There it stages every program in
  `~/.cache/maxon-bench-concurrency` (a native filesystem, not `/mnt/c`), measures, and writes what each run
  used to `out/wsl/guest-samples.tsv`; the Windows side prints the tables and appends the rows. Rows from
  the two hosts do not compare with each other. Before building anything the harness refuses, with a build
  failure that says which, a system with no `wsl.exe`, a WSL with no distribution, a name that
  `wsl --list --quiet` does not list (the message lists the installed ones) and a distribution that runs no
  program, each with what `wsl.exe` said, whether it wrote UTF-8 or UTF-16.
- **`--host=orb`** (macOS only). The same, built for `arm64-linux`, inside the OrbStack Linux machine named
  by `--orb-machine` (default `ubuntu`), which reaches the checkout through its `/mnt/mac` mount. The harness
  refuses, before building anything, when `orb` is not on `PATH`, the machine does not exist or it is not
  arm64. The machine drops its cache of the Mac's files before the run, and writes what the run prints to
  files under the out directory, which the harness shows once it has ended, since `orb run` can drop the tail
  of a large piped output. Setting the machine up:
  ```bash
  orb create ubuntu ubuntu          # an arm64 machine on an Apple Silicon Mac
  ```
  The machine shares OrbStack's virtual machine with the others, so its CPU count is the VM's, not the
  Mac's, and its rows compare with no other lane's.
- **A guest's run has a deadline**, far above an honest run, and an interrupt ends it: in WSL through the
  launcher route of the run, in OrbStack by ending the guest's harness, which ends what it runs. The guest's
  exit code is the harness's.
- **`--note="..."`** appends one row per workload and `P` for each Maxon arm to
  `docs/concurrency-benchmark-log.md`, which must exist; the file is only ever appended to, by the tool.
- **Exit codes:** 0 a completed measurement; 1 a verification failure; 2 a build failure (a build step
  that times out included), `--note` without Go, a `MAXON_GO` that names no executable or an unusable guest;
  3 usage (`--host=orb` away from macOS, `--host=wsl` away from Windows, `--wsl-distribution` without
  `--host=wsl` and `--orb-machine` without `--host=orb` included).

Nothing else heavy should run while it measures: the interleaving cancels drift, not contention.

## Provenance and licence

`thread-ring/main.go` derives from the Computer Language Benchmarks Game's Go program for the
thread-ring benchmark, contributed by KP
(https://benchmarksgame-team.pages.debian.net/benchmarksgame/description/threadring.html#threadring),
and keeps its header. Its output line carries the workload name so the harness can verify it. The
Benchmarks Game programs are published under the Revised BSD (3-Clause BSD) licence: see
https://salsa.debian.org/benchmarksgame-team/benchmarksgame/-/blob/master/LICENSE.md before
redistributing it anywhere but here. The other seven Go programs and all seven Maxon programs are original
to this tree.
