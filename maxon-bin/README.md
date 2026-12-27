# The Maxon compiler

The Maxon compiler. It is written in Maxon (`maxon-bin/`), compiles itself, targets x64 Windows, x64 Linux, arm64 Linux and
arm64 macOS (`--target`), and writes a PE, ELF or Mach-O executable directly, with no external assembler, linker or C runtime.

It replaced the old compiler outright; it was built in `maxon-lang/maxon-rewrite-bootstrap`, the archived
repository that holds its history (the commit ids of `docs/self-compile-times.md` name that repository), and it grows into
every surface the old one had. It is compatible with the old compiler except for the language changes made on purpose
(`docs/DIFFERENCES.md`). The runtime is Maxon source too (`runtime/`): it is loaded as a module
of every program, checked, lowered and linked with it. The generators (`tools/gen/`) and the gate (`tools/gate/`) are Maxon programs too;
the only Go is the Go side of the benchmarks' comparisons (`bench/` and `tests/bench/go/`, each a Go module of its own), which
nothing but a benchmark run builds, and the second reader of `probes archives` (`tools/probes/goreference/`, a Go module of its
own), which that verb builds where `go` is on the `PATH`.

The documentation of the compiler is in `docs/`:

- `docs/CLI_REFERENCE.md`: the commands and flags, the targets, the project files, and what the old compiler had that this one
  does not yet.
- `docs/COMPILER.md`: building and gating it (`tools/gate/`, the tests, continuous integration), the packages, the pipeline, the
  build cache, debug info, the IR, the machine IR and the runtime, and how to change the language.
- `docs/SUBSET.md`: the language it implements, feature by feature.
- `docs/DIFFERENCES.md`: where it differs from the old Maxon compiler.

`maxon-bin/AGENTS.md` holds the rules for changing it.

## Building

The compiler is built from the seed that `tools/scripts/seed-tag` pins (fetched by `tools/scripts/fetch-seed.sh` into `.bootstrap/lib-<tag>-<target>/` wherever it is not installed whole):

```powershell
.\tools\gate.ps1 build
.\maxon-bin\.maxon\maxon.exe execute tests/run/arithmetic.maxon
.\tools\gate.ps1 check
```

On Linux and macOS, `./tools/gate.sh build` builds `./maxon-bin/.maxon/maxon` and `./tools/gate.sh check` is the gate. Every command of the
repository is `.\tools\gate.ps1 <command>` (`./tools/gate.sh <command>`); `docs/COMPILER.md` ("Use") has the rest.
