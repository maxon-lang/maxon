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

## Checking and testing

- `maxon check maxon-bin --program=dev --tests` and `maxon lint maxon-bin --program=dev --tests` take every module of the
  compiler, the development program's among them.
- `maxon test maxon-bin --program=dev` runs the tests below `maxon-bin/dev/` alone; `maxon test maxon-bin` runs the others.
  `maxon selftest` runs both.
- The gate gives `--program=dev` to every step that checks the compiler's source, and runs `fuzz` by `maxon-dev`.
