# AES: Maxon against Go

An instrument for one question: how fast are the stdlib's `Aes` and `AesGcm` against Go's, on the same
work, on the same machine, on each lane? One Maxon program (`aes.maxon`) and one Go program (`go/`) run
the same fifteen workloads and print the same lines. `benchrun aes` (the Maxon program `tools/benchrun/`) builds both,
verifies that every arm prints the same iteration counts and digests, runs the arms interleaved and reports each
workload's throughput with the Maxon/Go ratio against every Go arm. The ratios are the numbers the AES parity work
drives to 1.0 or below; rows are logged in `docs/aes-benchmark-log.md`.

It is an INSTRUMENT: it exits 0 whatever the ratio is. Non-zero means the measurement itself is invalid.

## Layout

```text
bench/aes/
  aes.maxon            the Maxon program: its fixtures and workloads; the shared half is bench/common/BenchProgram.maxon
  go/main.go           the Go program (crypto/aes, crypto/cipher); the shared half is bench/common/go
  go/go.mod            the Go module (maxon.dev/bench/aes), which needs Go 1.27 or newer, and replaces
                       maxon.dev/bench/common with ../../common/go
  out/                 builds, ref compilers and profiles (gitignored)
```

The gate's step `examples and benchmarks` compiles the Maxon program, with `bench/common/BenchProgram.maxon`, for
every target. The harness checks every line but the time against the Go program's on every run.

## The workloads

Every input is a fixed byte pattern, identical in both languages: a 128-bit and a 256-bit key, a 12-byte
nonce, a 13-byte AAD, and 64-byte, 1 KiB and 16 KiB messages.

| Workload | Bytes per op | Base iterations | One op |
|---|---|---|---|
| `keysetup-128` | 0 | 20000 | expand a 128-bit key, then encrypt one block with it |
| `keysetup-128-into` | 0 | 20000 | the same, encrypting into a buffer the loop reuses (`encryptBlockInto`; Go `Encrypt(dst, src)`) |
| `block-128` | 16 | 200000 | encrypt one block with AES-128; each op encrypts the previous op's output |
| `block-128-into` | 16 | 200000 | the same, in place over the block itself (`encryptBlockInto`; Go `Encrypt(buf, buf)`) |
| `ctr-128-16k` | 16384 | 1000 | AES-128 CTR over 16 KiB, counter 2 |
| `ctr-256-16k` | 16384 | 1000 | AES-256 CTR over 16 KiB, counter 2 |
| `gcm-128-seal-64` | 64 | 100000 | AES-128-GCM seal of 64 bytes |
| `gcm-128-seal-64-into` | 64 | 100000 | the same, into a buffer the loop reuses (`sealInto`; Go `Seal(dst[:0], ...)`) |
| `gcm-128-seal-1k` | 1024 | 10000 | AES-128-GCM seal of 1 KiB |
| `gcm-128-seal-1k-into` | 1024 | 10000 | the same, into a reused buffer |
| `gcm-128-seal-16k` | 16384 | 1000 | AES-128-GCM seal of 16 KiB |
| `gcm-128-seal-16k-into` | 16384 | 1000 | the same, into a reused buffer |
| `gcm-128-open-16k` | 16384 | 1000 | AES-128-GCM open of a sealed 16 KiB message |
| `gcm-256-seal-16k` | 16384 | 1000 | AES-256-GCM seal of 16 KiB |
| `gcm-256-seal-16k-into` | 16384 | 1000 | the same, into a reused buffer |

A plain row returns a fresh array on the Maxon side and a fresh slice on the Go side, so it prices the allocation
of the answer with the cipher. An `-into` row hands both sides a buffer they reuse from one op to the next, and
prices the cipher and its per-call work alone.

## The programs

```text
aes [repeats [divisor]]                       the Maxon program; both default to 5 and 1
aes [repeats [divisor]]                       the Go program
```

Each workload runs `base iterations / divisor` ops (at least 1), `repeats` times, and prints one line:

```text
workload bytesPerOp iterations repeats bestNanos digest
```

`bestNanos` is the fastest of the repeats. `digest` sums each byte of the last op's output times its
1-based position, modulo 2^24, so two arms that computed different bytes print different lines.

Before the workload lines each program prints one line, `clock resolutionNanos`, the smallest step its timing
clock makes (both halves of the program live in `bench/common`, which `bench/common/README.md` describes). The Maxon program reads `Clock.nowNanos()` and measures the smallest step between two distinct
readings. The Go program times with `QueryPerformanceCounter` on Windows, because `time.Now` there moves in
0.5 ms steps and biases a short row low; the counter's period is the resolution. Elsewhere it times with
`time.Since` and measures the smallest step between two distinct readings.

On wasm the Maxon program reads no arguments and runs 5 repeats at divisor 10. ⚠ **These are coupled to
the harness:** `defaultRepeats` and `wasmDivisor` in `bench/common/BenchProgram.maxon` equal `aesRepeats` and
`aesWasmDivisor` in `tools/benchrun/aes.maxon`, which hands them to the Go arms. A mismatch fails the run's agreement
check on iterations and repeats.

## The arms

| Lane | Maxon | Go arms |
|---|---|---|
| `x64` | the native build | `go-purego` (built with `-tags purego`), `go-aesni` (the default build) |
| `arm64` | the native build | `go-purego`, `go-armv8` (the default build) |
| `wasm` | `--target=wasm32-wasi` | `go-std` (`GOOS=wasip1 GOARCH=wasm`) |

- **`portable`** (`go-purego`, and `go-std` on wasm, whose standard build is Go's portable code) is Go's
  table AES with constant-time GHASH.
- **`hardware`** (`go-aesni`, `go-armv8`) is AES-NI and PCLMULQDQ on x64 and the ARMv8 Crypto Extensions
  on arm64. It runs on the native lanes.

## The harness

From the repository's root, once the compiler is built:

```bash
./maxon-bin/.maxon/maxon build tools/benchrun --output=bin/benchrun
bin/benchrun aes                                        # this host's native lane, the slot compiler, 5 runs
bin/benchrun aes --lane=wasm                            # the wasm lane, under vendor/wasmtime
bin/benchrun aes --lane=arm64                           # on an x64 host: runs on the shared Mac
bin/benchrun aes --ref=<pre-change-sha> --note="..."    # A/B: the control commit's compiler vs slot
bin/benchrun aes --profile                              # also profile each Maxon arm (native lanes)
bin/benchrun aes --check-go                             # locate Go and print its version
```

The arms' flags, the output directory, the verification of the rows and the exit codes are those of every harness
([docs/benchmarks.md](../../docs/benchmarks.md#the-harnesses)).

- **Each Go variant** lands in `out/<lane>/go/`, cached by a hash of `go/`'s and `bench/common/go`'s sources,
  the `go version` line, the target settings `go env` reports and the build flags.
- **Maxon is built once per arm** into `out/<lane>/<arm>/`: `slot`, `--ref=<sha>`, or `--compiler=<path>
  --label=<name>`. Each arm compiles its own checkout's `bench/aes/aes.maxon` together with
  `bench/common/BenchProgram.maxon`; a `--ref` arm compiles what its commit holds: its own `aes.maxon`, and the shared
  source only if the commit has it.
- **A control compiler** built before a workload existed may omit it: its cells read `-` and it gets no log row for it.
  One built before the `clock` line existed prints none and is reported as not gated. A workload too short for its arm's
  clock is raised in `aes.maxon` and `go/main.go` together.
- **A cell** is the best `bestNanos` over the runs, shown as MB/s, or as microseconds per op for a workload that
  encrypts no bytes (the key setups). `--warmup` is 0 by default: each process already takes the best of its repeats.
- **`--profile`** runs `maxon profile run` on each Maxon arm at repeats 20, divisor 1, which computes for a second or more, saves the report as
  `out/<lane>/<arm>/profile.txt` and prints its hot-function table. It needs a host that runs the lane
  natively.
- **`--lane=wasm`** needs `vendor/wasmtime` (build `tools/release` as described in [the release program](../../docs/RELEASING.md#the-release-program), then run `bin/release fetch-vendor wasmtime`); the log's `host` carries the
  wasmtime version.
- **`--lane=arm64` on an x64 host** ships the run to the shared Mac through `tools/scripts/mac-host.sh`. HEAD
  must be on a remote branch and the tree clean apart from the log, because the Mac clones the pushed
  commit. The harness clones a session with the seed, takes the host lock, runs a job that builds the slot
  from the seed, then benchrun, then runs this verb there, polls the job, fetches the rows the job wrote with
  `mac-host.sh fetch`, drops the session, and appends the rows to the local log. `--compiler`, `--out-dir` and
  `--rows-file` are refused there, because each names a file of this host; use `--ref` for another compiler. The session
  is dropped however the run ends. While a job of it is still running on the Mac the drop is refused, and the run says
  which command drops it later.
- **`--note="..."`** appends one row per workload for each Maxon arm to `docs/aes-benchmark-log.md`; the
  file is only ever appended to, by the tool.
- **Without Go** the Maxon arms run alone and the run says last what was left out; `--note` and `--check-go` are
  then refused. A run on the Mac exits with the Mac job's code.

Rows measured before `bench/common` took over the timing loop and rows measured after are not strictly comparable: the
Go program now calls `runtime.GC()` before each repeat, outside the timer, and the Maxon program now releases the
previous repeat's bytes after its clock read, where the old loop released them in the interval it timed.

Measure on an otherwise idle machine: the interleaving cancels drift, and contention stays in the numbers.
