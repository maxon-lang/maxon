# probes

The probes of the scheduler, the allocator, the debug stream, the layouts of C records and the library's archives and
compressed streams: readings that a spec case, run once, cannot take. Most verbs build programs of `tools/stress/` with a
compiler under test and judge what they do at chosen processor counts, many times over or at chosen pacings. People run them.
The gate builds and lints the programs and runs none of them (its steps `stress programs` and `lint tools/stress`), runs the
tests and the lint of probes itself (`probes' tests` and `lint tools/probes`), and of the verbs runs `archives` alone: over a
few hundred seeds in a landing that changes `stdlib/archive/`, `stdlib/compress/` or probes (`archive probe`), and over many
more in CI's fuzz part (`fuzz archives`).

```bash
./tools/gate.sh program tools/probes
bin/probes help
```

The first command builds `bin/probes` (on Windows, `.\tools\gate.ps1 program tools/probes` builds `bin\probes.exe`). `bin/probes help`
lists every verb with its flags. `--compiler=<file>` names another compiler, such as one built from a parent commit for a reading to
compare with; it finds `runtime/` and `stdlib/` above its own path. `archives` takes none: it tries the library it was built with.

## What each verb proves

- **`compile`**: every program of `tools/stress/` builds, or lints clean, with its preludes, and the directory holds the files of
  the program table and no other.
- **`multicore`**: a program gives one answer at every processor count, run after run. Every run ends with its program's own exit
  status, prints its figures, one `aggregate=` line and `leaked=0` where it has them, and leaves nothing live. Where a program prints
  the scheduler's readings: above one processor one that spawns services reaches a second worker and steals, and at one processor a
  program has one worker unless the system monitor stepped in, and steals nothing.
- **`awaitany`**: a machine with nothing to run is woken by a reply from another thread and does not wait out its timer.
  `awaitAny` over a slow and a quick service answers with the quick one, in time. The program prints nothing, since a print disturbs
  the window, so its exit status is the whole reading. The window needs a second machine: the gated processor counts judge, and the
  others are controls.
- **`debugstream`**: the monitor never reads a half-written entry. Each entry of a busy producer is checked against its own payload,
  none torn, lost or duplicated; a run that dropped events says nothing about the counts, so one pacing at least must drop none. A
  producer killed while the monitor follows it does not hang the monitor. A traced run of `alloc-torture` at one processor logs one
  `alloc-task` event for each task and drops none. The racing runs have `MAXON_MAX_PROCS` unset whatever the shell has; on a
  machine that gives one processor nothing races, and the pacing checks fail.
- **`peak`**: the most memory a command held, which the allocator cannot say of itself (`HeapStats.scavenge` answers only with what
  it handed back).
- **`shellanswers`**: `maxon-bin/dev/model/shellanswers.tsv`, which the machine model's shell is held to, is what the real `sh` of this
  system gives for each rule of `tools/probes/shellanswers/rules.maxon`, the same in ten runs; `--write` writes it. Linux with `strace`.
- **`layouts`**: the sizes, alignments and offsets of the records of `tests/support/cheader/records.c`, as each target's C compilers
  give them, are those of the table of the target beside it. It asks `cl` for Windows, gcc (a program or a container image) and
  clang for Linux on x64, and clang for the two arm64 targets; no program of a target is run. `--write` writes the tables, and
  `--target=` asks one. Where two compilers answer a query differently, both answers stand in the table.
- **`archives`**: `TarReader`, `TarWriter`, `ZipReader`, `ZipWriter`, `GzipReader`, `GzipWriter`, `DeflateReader` and
  `DeflateWriter` give back what was written, and take damaged data for no more than it is; `Archive.extractFrom` does with a
  directory what a model of it says, and a refusal leaves the directory as it was. "Archives and compressed streams" below.

## Archives and compressed streams

```bash
bin/probes archives --seed=1 --count=600
```

Each seed makes, from `SeededRandom`, and so the same on every host:

- entries of every kind, names up to past what a header holds, and contents of mixed structure, written by `TarWriter` plain and
  through a `GzipWriter`, in one piece and in pieces, and read back; the writer refuses what it cannot write, a sink that fails
  stays failed, and content that is not of its entry's size is `sizeDiffers`;
- an archive of the forms that `TarWriter` does not write, put together block by block: GNU tar's long names, the old format,
  base-256 numbers, signed checksums, pax records, global records and volume labels;
- zip: drawn entries written by `ZipWriter` at a drawn effort, whole and in pieces, and read back through a store of short
  reads and time-outs; an archive of the forms that `ZipWriter` does not write, put together record by record (the four data
  descriptors, ZIP64 items and end records, Unicode Path fields, bytes in front, gaps, zeros behind, entries out of the order
  of their data); where Go is, an archive that Go's writer makes of drawn entries, with and without descriptors, and in one
  seed of a thousand one of more than 65,535 entries, by Go's writer or `ZipWriter`;
- DEFLATE streams and gzip files of the library's writers, at every effort for a short content, written whole and in pieces,
  and into a sink that fails; DEFLATE streams of an encoder of the probe's own (random codes of up to 15 bits, empty and
  longest stored blocks) and gzip files of one to a few members with every optional part of a header;
- damage: cuts, changed, added and removed bytes; for tar damage aimed at sizes, type flags, numbers, extended headers and
  the order of blocks, most changed headers with their checksum put right; for zip damage aimed at the number of any field,
  at the bytes of names and extra fields, and a second end record; and a zip with one rule of the format broken, which has
  to be refused;
- extraction: a tree in a new temporary directory, with files, directories, links that lead inside and outside, on Linux and
  macOS now and then a named pipe, a marker
  beside the directory that is extracted into and one behind a link in it, and a tar or `.tar.gz` archive of up to a dozen
  entries, whose names are of a few letters, `.`, `..`, long and deep ones, so that they meet each other's and the tree's,
  sometimes cut or changed. `Archive.extractFrom` extracts it with each rule of `ExistingFiles`, under limits about what is
  needed. A refusal is a typed error that leaves the whole tree as it was. An extraction gives the tree that a model of the
  probe's own gives (a map of paths, `extractmodel.maxon`), with no link of the archive leading out, and extracted again
  with `replace` the same tree. Where the system makes no link, the trees hold none, and those seeds are counted. Some
  seeds extract such an archive as a zip too, without the hard links and special files that a zip has none of, with one
  rule.

A stream of `DeflateWriter` is no longer than its content and 5 bytes for each 16 KB of it, and one more, and
`Gzip.decompress` ends a damaged gzip file as a `GzipReader` does.

Every reading ends with entries or content, or with a typed error that stays; the same bytes read the same however the source
gives them, in pieces or with timeouts; no call of a reader allocates past 256 KiB and 64 bytes for each byte it has been given;
no process of the run holds more than 256 MiB, and none hangs past its deadline. Where `go` is on the `PATH`, the verb builds
`tools/probes/goreference/` and Go's `archive/tar`, `archive/zip`, `compress/flate` and `compress/gzip` read the same data:
sound data must read the same, and on damaged data a difference is no fault, but counted and printed by its kind.

Go reads zip by other rules in places, and the comparison of sound zips leaves those out. Go takes the 32 bits of the
extended timestamp as unsigned where the field is signed, so a time before 1970 is compared only as being one. Go knows no
Unicode Path field, so it is compared by the stored name. An archive of the probe's forms that Go reads otherwise
altogether is not compared, and is counted: a DOS date that names no date and no timestamp, which Go carries over into another
date; an entry of method 8 with no data; ZIP64 records behind bytes that the offsets do not count, or a locator of 0 disks;
an end record in the comment; and more zeros behind the archive than Go searches.

The verb prints whether it compares with Go. Where `go` is not on the `PATH` it says so and goes on, unless it is given
`--require-go`, which fails it: the gate's `fuzz archives` gives it in CI, whose jobs of the part `fuzz` set up the Go that
`tools/scripts/go-version` names, so that CI never passes without the comparison.

The seeds run in a process for each processor. A failure names its seed and the command that repeats it,
`bin/probes archives --seed=<seed> --count=1`, and `--in-process` runs the seeds in the one process that a debugger or a profiler
follows.

- **`macros`**: the macros that each system's C libraries define in the headers that `maxon-bin/cheader/include/` brings in their place
  are those of the tables `maxon-bin/cheader/predefined/library.<system>.tsv`, and each library defines every macro that Maxon's header of
  the name does. It asks the libraries of `libraries.tsv` with `clang`, gcc's own glibc, and the UCRT of each `--ucrt=` with `cl`: with the
  widest and the narrowest feature macros, with each name defined that a conditional of the headers asks for, and with each name
  changed after a header that defines it, many thousand runs of a preprocessor in some hours. A name is sure only where every
  library says the same, so a row of `libraries.tsv` is the oldest, the newest or a turning point of a library. A table names each library,
  compiler and command. `--write` writes the tables, which `gate generate` then packs, and `--system=` asks one.

  `--libraries=` is a directory of headers alone, one folder for each source that `libraries.tsv` names: of a container image, its
  `/usr/include` as `include` and the compiler's own headers as `compiler` (and `compiler-fixed`), copied out of a container of
  it, or of the packages that the row names, unpacked inside one, with each link followed; of a zig archive, its `lib/include` and `lib/libc/include`. A
  row whose directory is not there ends the probe.

## Reading a verdict

An `async` call starts a coroutine on the caller's strand, which no other machine takes: a program of coroutines alone asks for no
second worker. A `spawn` starts a green thread that another machine can take. A program's row in `programs.maxon` says which it is,
and so what `multicore` holds it to.

`MAXON_MAX_PROCS=N` sets the processor count exactly, above the machine's own too. `default` in `--procs` leaves it unset.

No reading counts a free made by another thread: `HeapStats` gives only what the heap counts, so a run that frees across threads
shows that it was driven there, not that it was taken.

Some programs judge themselves and end with 0, or with the number of what failed: `cown-handoff-torture` 3 for a wrong count, 4 for a
message out of its sender's order, 5 for a wrong checksum; `cown-close-race-torture` 3 for an accepted message that never ran.

Two programs say what they assert only in their code:

- `drop-sleeping-torture` drops promises whose coroutines sleep or wait on a socket read, sweeping each drop across the moment the
  deadline fires or the data arrives, so that the drop and the waker race to ready one parked coroutine. `leaked=` is its assertion.
- `service-async-strand-torture` ends services in batches after a handler awaited a coroutine it started. `leaked=` is how far the
  scheduler's carved thread records run past the most that a runtime which reclaims every one carves. The coroutine holds a heap
  `String`, so the leak check is a second witness.

## Adding a program

1. Write `tools/stress/<name>.maxon`, its header saying what it proves. It ends with 42, or with 0 where it judges itself, and never
   with the leak check's 99. It takes the preludes whose declarations it calls and no other, since what a program does not call is an
   unused declaration in it: `monitor-witness` for the scheduler's readings, `worker-arrival` for a program that spawns,
   `leak-witness` for `leaked=`, `harness` with `sum-replies` and `mixed-sum` for shared work and totals.
2. Add its row to `programs()` in `programs.maxon`: name, preludes, family (which gives the exit status) and the figures it prints.
   `compile` and a test hold the table to the files of `tools/stress/`: every file is a row or a prelude, and the reverse.
3. `bin/probes compile lint`, then the verb that runs its family.
