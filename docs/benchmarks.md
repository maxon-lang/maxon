# Benchmarks against Go

The comparison covers the fifteen programs of `tests/bench/` ([COMPILER.md](COMPILER.md#tests) says what they are).
`tests/bench/go/<name>/main.go` holds the Go counterpart of each, which does the same work (the same sizes, keys and
scrambling) and prints the same checksum. Both print the time of each phase of the work as a `<phase> ns <nanoseconds>`
line, and the time of the whole program last as `work ns <nanoseconds>`; the Go programs share `tests/bench/go/phase` for
that. `tools/benchrun/`, a Maxon program, builds both for a target, runs them, and writes the comparison as Markdown
tables. `tools/bench.ps1` is the other use of the same programs: the size and time of maxon's own code generator, over
the runs of one compiler.

## Running it

From the repository's root, with `maxon-bin\.maxon\maxon.exe` and `bin\benchrun.exe` built (`.\tools\gate.ps1 check` builds both; by hand,
`.\tools\gate.ps1 build` and then `.\maxon-bin\.maxon\maxon.exe build tools/benchrun --output=bin\benchrun.exe`) and Go on the `PATH`, which builds the
Go counterparts (without it `benchrun` says so and stops):

```powershell
.\bin\benchrun.exe run --target=x64-windows                 # builds, runs 7 rounds here, reports; leaves bench-x64-windows.txt
.\bin\benchrun.exe run --target=x64-linux --rounds=11       # the same through WSL's default distribution
.\bin\benchrun.exe report bench-x64-windows.txt bench-x64-linux.txt bench-arm64-linux.txt > report.md
```

`benchrun run` refuses an arm64 target on a machine that is not arm64: an emulator's timings are the emulator's. For
those, and for any machine the repository is not on, build a batch and run it there:

```powershell
.\bin\benchrun.exe build --target=arm64-linux --out=M:\agents\maxon\in\bench-arm64-linux
```

The batch directory holds `maxon/` and `go/` (an executable of each program, static, so nothing is installed on the
other side), `manifest.txt` (the target, the toolchains, each program's expected output), `run.sh`, `run.ps1` and
`freshcopy.ps1`, which `run.ps1` dot-sources. On the machine that has the hardware, in a Linux VM or container that mounts
the directory (for Linux, a POSIX `sh`, `awk`, `date`, `cp`, `chmod`, `mktemp`, `wc`, `getconf` and, optionally, GNU
`/usr/bin/time` for the peak memory, which is `apt install time` where it is missing):

```sh
cd <batch directory>
sh run.sh            # BENCH_ROUNDS=11 sh run.sh for more rounds; BENCH_RESULTS=<file> to say where the results go
```

`run.sh` copies the executables to a temporary directory (a share may not allow them to execute), runs every program once
with each implementation in a round, the one that goes first alternating from round to round, seven rounds by default, and
writes `../../out/bench-<target>.txt`, relative to the batch directory, which `benchrun report` reads. `run.ps1` does the same
on Windows, each run of a fresh copy of the program in a directory of its own (`tools/freshcopy.ps1`): Windows keeps one
placement of the code for each executable file, a bias that more rounds cannot cancel. Each run's phase times,
exit code, wall time (where `date` has nanoseconds) and peak resident set are in the file, with `uname -a`, the CPU model,
the core count and the toolchains. Copy the file back and run `benchrun report` on it with the other targets' to put the
targets side by side.
A Linux VM on a Mac gives no CPU model, and its file has none: `benchrun report --cpu=<name>` names it for the files that lack one.

## What the numbers are

- A time is the best of the rounds, per phase, taken from the program's own clock (`Clock.nowNanos`, `time.Now`), so the
  start of the process and the output are not in it. A ratio is maxon's time over Go's: below 1 maxon is faster.
- The means are geometric. One is of the whole programs (each one's `work` time), the other of every phase whose best time
  is at least a millisecond for both: shorter phases are decided by the clocks' granularity (Go's runtime clock on Windows ticks at a
  fraction of a millisecond), and are listed but not counted.
- Peak memory is `/usr/bin/time -v`'s maximum resident set on Linux, the peak working set on Windows; the sizes are of the
  executable files (Go's carries its runtime and the symbol tables).
- A program's output is compared with its `//>` line; a run that failed or printed something else is listed under its table
  and its times mean nothing.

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
