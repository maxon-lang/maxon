Work here is compiler work.

@../../maxon-bin/AGENTS.md

## The table of targets

- `targets/targets.tsv` has one reader in Maxon, `tools/gen/targets`, which `gate generate` copies into
  `tools/gate/hosts`, `tools/ci` and `tools/release`: the gate reads the table in-process, and a workflow that needs a target, a
  runner or a role asks `bin/ci targets list COLUMN [selector...]` or `bin/ci targets json`. No workflow spells a
  target or a runner but `runs-on:` followed by the `services` row's runner (the repository-fact test in
  `tests/servers/cli`).
- `lib/host-binaries.sh` reads it too, in awk, for the shell that runs before a compiler can be fetched (the host's
  target of the seed fetch and `lib/seed.sh`), until maxon-lang/maxon#785 rewrites them. A script that
  sources it asks its functions and parses no row itself.
- The options and selectors of `ci targets` are held by the tests of `tools/ci` (`matrix.maxtest`), and the reader's
  by those of `tools/gen/targets`. A new option or selector gets a case there.
- What CI's workflows run is the program `tools/ci`, not a script here (docs/COMPILER.md, "Continuous integration"), and
  the jobs of a release are the program `tools/release` (docs/RELEASING.md).

## The instruction counter

`instructions/` is a program in Maxon that counts the user-mode instructions a program and its threads retire on x64 and arm64
Linux (docs/COMPILER.md, "Counting a program's instructions"). The gate builds it, lints it and runs its tests (step
`instruction counter`).

## Shell scripts

- Never edit a script while a background job is running it: bash reads a script incrementally by byte
  offset, so an edit shifts the bytes under the live interpreter. Copy it and edit the copy.
- A relative `cd` is written `CDPATH= cd -- <path>`: with a CDPATH, `cd` searches it for the path and prints where it went, so
  the script runs in another checkout, or `$(cd <path> && pwd)` gives two lines.
- Under `set -o pipefail`, an early-exiting reader (`grep -q`, `head -n`, `grep -m`, `sed q`) closes the
  pipe and the writer dies of SIGPIPE, so a pipeline whose `grep` matched reports 141 — only on a big
  input with an early match. Use `grep -q PAT <<<"$VAR"`, a `case` glob, or a temp file; keep `pipefail`.
- `mac-host.sh` delivers the remote script on ssh's stdin (`bash -s`), so a command inside it that reads
  stdin (`orb run`, `ssh`, `read`) swallows the rest of the script and bash exits 0 having run nothing.
  Give such a command `</dev/null`. Only ssh exit 255 means "host unreachable"; exit 0 with no output is a bug.
- `orb run` silently drops the tail of a large stdout or stderr (exit 0, empty stderr), so no script reads a
  guest program's output from its pipes: the guest writes the output to files and the host reads them after
  `orb run` returns (`compiler-workflow` skill, "Running Linux binaries on the Mac inside OrbStack").
- macOS ships bash 3.2 (an empty array under `set -u` is "unbound"; `seq 1 0` counts down) and has no
  `timeout`. A script written on Windows and run on the Mac must have LF line endings: CRLF makes bash die
  at the first `do` or on `set -o pipefail`, which reads as a hang.
- MSYS rewrites a POSIX-looking argument passed to a native Windows executable (`/tmp/x` becomes a Windows
  path). A remote path survives only embedded mid-string; give any command taking one as a bare argument
  `MSYS_NO_PATHCONV=1`, as `tools/scripts/cross-target-gate.sh` does.
- In Git Bash, `ps` lists only MSYS processes. `ps -W` adds native Windows ones and puts their Windows pid in
  column 4, so `ps -W | awk '$1==<pid>'` never matches and reads as "dead". Use `$4`, or `Get-Process -Id <pid>`.
- `awk -v` runs escape processing over the value, so a backslash in it is lost with only a warning on stderr.
  Pass text through `ENVIRON` or `printf '%s\n'`.
- Windows `jq` ends every output line with CRLF, so a value read from it keeps a trailing CR that breaks `$(( ))` and every
  comparison. Every script runs it as `jq -b` (`--binary`: no newline translation, ignored on Linux and macOS) and strips nothing.
  `gh --jq` is gh's own and needs no flag.
