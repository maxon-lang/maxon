# Benchmarks against Go

The comparison covers the fifteen programs of `tests/bench/` ([COMPILER.md](COMPILER.md#tests) says what they are).
`tests/bench/go/<name>/main.go` holds the Go counterpart of each, which does the same work (the same sizes, keys and
scrambling) and prints the same checksum. Both print the time of each phase of the work as a `<phase> ns <nanoseconds>`
line, and the time of the whole program last as `work ns <nanoseconds>`; the Go programs share `tests/bench/go/phase` for
that. `tools/benchrun/`, a Maxon program, builds both for a target, runs them, and writes the comparison as Markdown
tables. The same tool measures the size and speed of the code maxon generates on its own, and runs the benchmarks of
`bench/`, which need a peer process or the system's limits ([bench/README.md](../bench/README.md)).

## Running it

From the repository root, build the compiler and then the runner. On Windows:

```powershell
.\tools\gate.ps1 build
.\maxon-bin\.maxon\maxon.exe build tools/benchrun --output=bin\benchrun.exe
```

On Linux and macOS:

```sh
./tools/gate.sh build
./maxon-bin/.maxon/maxon build tools/benchrun --output=bin/benchrun
```

The gate's `check` builds both.

`--compiler=<path>` names the compiler that builds the benchmarks, by default `maxon-bin/.maxon/maxon`. The native
runner of a batch is always built by the compiler of the checkout at `--root`, so a compiler older than benchrun's own
source can be measured. Build the checkout's compiler first: a command that builds a batch fails without it.

### Measuring the code generator

`benchrun maxon` needs no Go installation. It defaults to the host target, seven rounds and
`bench-maxon-<target>.txt`. Use `--compiler=<path>` to select the compiler under measurement and `--results=<file>` to
keep separate runs.

```powershell
.\bin\benchrun.exe maxon
.\bin\benchrun.exe maxon --target=x64-linux --program=counted-loop --rounds=11 --results=loop.txt
```

```sh
bin/benchrun maxon
bin/benchrun maxon --program=counted-loop --rounds=11 --results=loop.txt
```

The table gives code size in bytes and two timings in milliseconds, the program's own `work` time and the
whole child process's wall time. Each cell shows the best time, followed in parentheses by the difference
between the slowest and fastest rounds. Code size uses the same measurement as `gate selftime`.

### Comparing with Go

`benchrun run` and `benchrun build` need Go on the build machine: the one `MAXON_GO` names, else the `go` of the `PATH`,
else `~/.local/go/bin/go` (`C:\Program Files\Go\bin\go.exe` on Windows). Both accept the same
`--program=<name>` selection as `benchrun maxon`. Give the filename in `tests/bench/` without its extension.

```powershell
.\bin\benchrun.exe run --target=x64-windows
.\bin\benchrun.exe run --target=x64-linux --rounds=11
.\bin\benchrun.exe report bench-x64-windows.txt bench-x64-linux.txt bench-arm64-linux.txt > report.md
```

```sh
bin/benchrun run --target=x64-linux --rounds=11
bin/benchrun report bench-x64-windows.txt bench-x64-linux.txt bench-arm64-linux.txt > report.md
```

`run` builds, measures and reports, leaving `bench-<target>.txt` by default. Both `run` and `maxon` require the
host target, except that x64 Windows can run x64 Linux through WSL. For other machines, build a batch and
take it to matching hardware.

```powershell
.\bin\benchrun.exe build --target=arm64-linux --out=M:\agents\maxon\in\bench-arm64-linux
```

```sh
bin/benchrun build --target=arm64-linux --out=/mnt/out/bench-arm64-linux
```

The batch contains the executables in `maxon/` and `go/`, a `manifest.txt` with the target, toolchains and expected
output, and the target's native runner. In the batch directory run `./run measure` on Unix or `.\run.exe measure`
on Windows. If the transfer lost the execute bit, use `chmod +x run`. If the share disallows execution, copy
just the runner to a location where it can execute and point it at the batch.

```sh
./run measure --dir=/mnt/in/bench-arm64-linux --rounds=11 --results=bench-arm64-linux.txt
```

### How a batch runs

`measure` defaults to seven rounds and `../../out/bench-<target>.txt` relative to the batch directory.
`BENCH_ROUNDS` and `BENCH_RESULTS` override those defaults, an empty one counts as unset, and command-line flags
take precedence. It writes the report of its results on standard output, which is also the report that `run` and
`maxon` show.

Each round runs every implementation of each program once, alternating which goes first. A run starts from a copy of
the executable. On Windows each run has a fresh copy beside the original, because Windows can reuse a file's code
placement across runs. Elsewhere one copy of each executable serves the whole batch, in the temporary directory; if that
directory does not allow programs to run, set `TMPDIR` to one that does. The child wall time includes process startup
and excludes copying, cleanup and WSL startup.

One run has ten minutes, and the batch as a whole has no time limit. Ctrl-C (or `SIGTERM`) ends the program that is
running, removes the temporary copies and batch, and ends the command; a `SIGHUP` keeps its usual effect, so `nohup`
works for a long campaign.

The results file is tab-separated: phase times, exit status, wall time, peak memory and faults, along with host and
toolchain details. It is opened before the first round and grows after each run, so a batch that is stopped leaves what
it measured. Copy it back for `benchrun report` to compare targets side by side. `report` also shows the table of a
`benchrun maxon` results file, but not in one report with comparisons. If a machine omits its CPU model (as a Linux VM
on a Mac can), `benchrun report --cpu=<name>` supplies it for files that lack one.

### Invalid programs

A run is at fault when the program could not start, did not finish in time, exited with a failure or by a signal,
printed other than its `//>` lines, printed a tab, or printed no `work` time or more than one. The rest of the batch is
still run. An implementation of a program with a fault in any round, or with rounds missing from the file, has no time:
it is left out of the best times and the means, and the report lists why under the table. `run`, `maxon` and `measure`
then exit with 3, after writing the whole results file and the report. `report` exits with 0 for any results it can read.

## What the numbers are

- A time is the best of the rounds, per phase, taken from the program's own clock (`Clock.nowNanos`, `time.Now`), so the
  start of the process and the output are not in it. A ratio is maxon's time over Go's: below 1 maxon is faster.
- The means are geometric. One is of the whole programs (each one's `work` time), the other of every phase whose best time
  is at least a millisecond for both: shorter phases are decided by the clocks' granularity (Go's runtime clock on Windows ticks at a
  fraction of a millisecond), and are listed but not counted.
- Peak memory is the child's peak resident set (peak working set on Windows) in KiB, when available from
  `Subprocess` usage. On Linux it is the largest of the program's own and of each process it waited for, and it has a
  floor: it is at least what the small process of the runtime that starts the program held (a few hundred KB), since the
  kernel carries that figure into the program it runs. The comparison lists whole executable sizes, including Go's
  runtime and symbol tables.

### Where the Go counterpart is not like for like

- Maxon's arithmetic is checked (`try ... otherwise panic`) where Go's wraps; Go has no checked form, so the Go programs
  do the plain operation and Go does less work per step.
- `records-and-unions`: Go has no union, so the shapes are an interface and a type switch, each shape boxed in the interface
  where Maxon's union holds its payload inline in the array.
- `float-calls`: Go's compiler may inline `mix` and devirtualize the call through the function value; the cost of passing
  floats may not be measured at all there.
- `float-dot-and-nbody` and `float-calls`: products are converted to `float64` before they are added, so arm64 does not fuse
  them and every target prints the Maxon checksum; natural Go on arm64 would use fused multiply-adds, a few percent faster.
- `service-messages-to-*`: a service is a goroutine that owns its state and reads a buffered channel of 1,024 messages (the
  mailbox); a reply is a channel of its own. Maxon's services run their messages as behaviours, on every processor.
- `p256-ecdh-and-signatures` and `p384-signatures`: Go's ECDSA takes a hedged random nonce where Maxon's is RFC 6979's, so
  the signatures differ and the checksum counts those that verify (with, for P-256, the first bytes of the ECDH shared
  secrets); Go hashes the message with `sha256.Sum256` or `sha512.Sum384` before each call, where Maxon's `sign` and
  `verify` hash it themselves.
- `string-building`: Go strings are immutable, so the append is a concatenation; `map-operations` uses Go's built-in `map`,
  Maxon's is the library's `Map`.

## Results

`benchrun run` and `benchrun report` make these tables for your compiler and machine. The dated records that the repository
keeps are of other benchmarks:

- [AES and AES-GCM](aes-benchmark-log.md)
- [Concurrency](concurrency-benchmark-log.md)
- [fannkuch-redux](fannkuch-benchmark-log.md)
- [Hashing and SHA-256](hash-benchmark-log.md)
- [The compiler building itself](self-compile-times.md)
