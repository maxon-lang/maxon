# AES: Maxon against Go

An instrument for one question: how fast are the stdlib's `Aes` and `AesGcm` against Go's, on the same
work, on the same machine, on each lane? One Maxon program (`aes.maxon`) and one Go program (`go/`) run
the same fifteen workloads and print the same lines. `tools/scripts/bench-aes.py` builds both, verifies that every
arm prints the same iteration counts and digests, runs the arms interleaved and reports each workload's
throughput with the Maxon/Go ratio against every Go arm. The ratios are the numbers the AES parity work
drives to 1.0 or below; rows are logged in `docs/aes-benchmark-log.md`.

It is an INSTRUMENT: it exits 0 whatever the ratio is. Non-zero means the measurement itself is invalid.

## Layout

```
bench/aes/
  aes.maxon            the Maxon program: its fixtures and workloads; the shared half is bench/common/BenchProgram.maxon
  go/main.go           the Go program (crypto/aes, crypto/cipher); the shared half is bench/common/go
  go/go.mod            the Go module (maxon.dev/bench/aes), which needs Go 1.27 or newer, and replaces
                       maxon.dev/bench/common with ../../common/go
  out/                 builds, ref compilers and profiles (gitignored)
tests/examples/bench-aes.maxtest
                       builds aes.maxon and checks every line but the time against Go crypto/aes's
                       output at a small size (correctness only)
```

The Maxon program is guarded by `./maxon-bin/.maxon/maxon test tests/examples --filter=bench-aes`.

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

```
aes [repeats [divisor]]                       the Maxon program; both default to 5 and 1
aes [repeats [divisor]]                       the Go program
```

Each workload runs `base iterations / divisor` ops (at least 1), `repeats` times, and prints one line:

```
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
the harness:** `defaultRepeats` and `wasmDivisor` in `bench/common/BenchProgram.maxon` equal `REPEATS` and `WASM_DIVISOR` in
`tools/scripts/bench-aes.py`, which hands them to the Go arms. A mismatch fails the run's agreement check on
iterations and repeats.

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

```
python tools/scripts/bench-aes.py                                  # this host's native lane, the slot compiler, 5 runs
python tools/scripts/bench-aes.py --lane wasm                      # the wasm lane, under vendor/wasmtime
python tools/scripts/bench-aes.py --lane arm64                     # on an x64 host: runs on the shared Mac
python tools/scripts/bench-aes.py --ref <pre-change-sha> --note "..."   # A/B: the control commit's compiler vs slot
python tools/scripts/bench-aes.py --profile                        # also profile each Maxon arm (native lanes)
python tools/scripts/bench-aes.py --check-go                       # locate Go and print its version
```

The script needs Python 3 and only the standard library.

- **Go is located** by `tools/scripts/bench_common.py`: `MAXON_GO`, then `go` on `PATH`, then
  `C:\Program Files\Go\bin\go.exe` on Windows or `~/.local/go/bin/go` elsewhere. It builds with
  `GOTOOLCHAIN=local`. Each Go variant lands in `out/<lane>/go/`, cached by a hash of `go/`'s and `bench/common/go`'s sources,
  the `go version` line, the target settings `go env` reports and the build flags.
- **Maxon is built once per arm** into `out/<lane>/<arm>/`: `slot`, `--ref <sha>` (a compiler built from
  that commit, the way every bench harness builds one), or `--compiler <path> --label <name>`. Each arm
  compiles its own checkout's `bench/aes/aes.maxon` together with `bench/common/BenchProgram.maxon`; a `--ref` arm compiles what its commit holds: its own `aes.maxon`, and the shared source only if the commit has it.
- **A ref's compiler is kept as the binary plus the `stdlib/`, `runtime/` and `scriptlib/` directories
  it finds by walking up from itself**, in `out/ref-<sha>/`; the worktree it was built in is deleted as
  soon as it is built. A later run with the same sha reuses it. `--keep-refs N` (default 8) bounds the
  cache: each run keeps N refs, its own among them, and deletes the least recently used beyond that
  with their arm directories, and any entry that holds no compiler. `out/` carries a `.maxonignore`,
  which the VS Code Test Explorer, the language server and `maxon build` skip.
  `python tools/scripts/bench_common.py bench/aes/out` marks a directory and prunes it without a run. A run
  holds an OS lock on `out/` for its whole life; a second run on the same `out/` is refused, naming the
  holder, and takes its own `--out-dir`. `--out-dir` may not be a checkout (a directory holding `.git`)
  or this repository's root or one of its parents.
- **Verification.** Every run of every arm must exit 0; a Maxon arm's exit 101 is reported as a LEAK.
  For each workload, every arm must print the same bytes per op, iterations, repeats and digest, and
  every Go arm must print every workload, and so must a Maxon arm unless it is a control compiler built
  before the workload existed, whose cells then read `-` and which gets no log row for it. Every Go arm must
  print exactly one `clock` line, and so must a Maxon arm unless it is a control built from a commit before
  the line existed, which prints none and is reported as not gated. A workload whose best repetition is under
  1000 times its arm's clock resolution is refused, naming the row and the arm: raise that workload's base
  iterations in `aes.maxon` and `go/main.go` together. Each lane prints its arms' resolutions before the
  tables. Any failure is a verification failure (exit 1).
- **Timing.** `--warmup` untimed runs per arm (default 0: each process already takes the best of its
  repeats), then `--runs` timed runs interleaved. A cell is the best `bestNanos` over the runs, shown as
  MB/s, or as microseconds per op for `keysetup-128`.
- **`--profile`** runs `maxon profile run` on each Maxon arm at repeats 1, divisor 10, saves the report as
  `out/<lane>/<arm>/profile.txt` and prints its hot-function table. It needs a host that runs the lane
  natively.
- **`--lane wasm`** needs `vendor/wasmtime` (`tools/scripts/fetch-vendor.sh`); the log's `host` carries the
  wasmtime version.
- **`--lane arm64` on an x64 host** ships the run to the shared Mac through `tools/scripts/mac-host.sh`. HEAD
  must be on a remote branch and the tree clean apart from the log, because the Mac clones the pushed
  commit. The harness clones a session with the seed, takes the host lock, runs a job that builds the slot
  from the seed and then this script, polls the job, fetches the rows the job wrote with
  `mac-host.sh fetch`, drops the session, and appends the rows to the local log. `--compiler` is refused
  there, because it names a binary on this host; use `--ref`.
- **`--note "..."`** appends one row per workload for each Maxon arm to `docs/aes-benchmark-log.md`; the
  file is only ever appended to, by the tool.
- **Exit codes:** 0 a completed measurement; 1 a verification failure; 2 a build failure, no Go toolchain
  or no wasmtime; 3 usage. A run on the Mac exits with the Mac job's code.

Rows measured before `bench/common` took over the timing loop and rows measured after are not strictly comparable: the
Go program now calls `runtime.GC()` before each repeat, outside the timer, and the Maxon program now releases the
previous repeat's bytes after its clock read, where the old loop released them in the interval it timed.

Measure on an otherwise idle machine: the interleaving cancels drift, and contention stays in the numbers.
