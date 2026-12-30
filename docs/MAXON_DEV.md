# maxon-dev

`maxon-dev` is the compiler's development program: the tool for working on the compiler itself. It is not part of a release.

It holds every command of `maxon` ([CLI_REFERENCE.md](CLI_REFERENCE.md)), `fuzz` among them, and runs under its own name: help,
usage lines, the version line, the answers to an unknown command or option and `rerun:` lines say `maxon-dev`.

## Sources

The compiler's source, `maxon-bin/`, is a source root with a program directory
([Several programs in one source root](CLI_REFERENCE.md#several-programs-in-one-source-root)). `maxon-bin/Main.maxon` is the
`main` of `maxon`. `maxon-bin/dev/` is `maxon-dev`: its `main`, `maxon-bin/dev/Main.maxon`, and what only it holds, which
`--program=dev` compiles beside the modules it names. A compile of `maxon` takes nothing of it.

## Building

From the root of the repository:

```powershell
.\tools\gate.ps1 build --dev
```

(`./tools/gate.sh build --dev` on Linux and macOS) builds `maxon` and then `maxon-dev`, both in `maxon-bin/.maxon/`. It builds
neither again while the sources are unchanged ([COMPILER.md](COMPILER.md)). With a `maxon` of the checkout alone:

```text
maxon build maxon-bin --program=dev --output=maxon-bin/.maxon/maxon-dev
```

The executable finds `stdlib/` and `runtime/` by walking up from where it is, so it stays inside the checkout.

`./tools/gate.sh cross-build <target>` builds `maxon` and `maxon-dev` for another target into `bin/cross-built/`, with
`maxon-dev.stamp`, which says that the two and the sources belong together. `gate suites` given that `maxon` takes the
`maxon-dev` beside it, and refuses one whose stamp says otherwise. CI cross-builds the compiler of a target so.

## Checking and testing

- `maxon check maxon-bin --program=dev --tests` and `maxon lint maxon-bin --program=dev --tests` take every module of the
  compiler, the development program's among them.
- `maxon test maxon-bin --program=dev` runs the tests below `maxon-bin/dev/` alone; `maxon test maxon-bin` runs the others.
  `maxon selftest` runs both.
- The gate gives `--program=dev` to every step that checks the compiler's source, and runs `fuzz` by `maxon-dev`. So do CI
  and the nightly fuzz.
- The gate's step `selftest` runs `maxon test maxon-bin`, and then `maxon-dev test maxon-bin --program=dev`: the tests of the
  development program run commands of `maxon-dev`. A file of tests below `maxon-bin/dev/` that a landing runs is run by
  `maxon-dev` too.
- A server test that runs a command of `maxon-dev` takes it from the variable `MAXON_DEV_COMPILER`, which the gate sets. To
  run one by hand, set it to a `maxon-dev` built from your sources.
