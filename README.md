# Maxon

> ### *You* Aren't Going To Write It.
> Maxon makes a bet: the AI writes the code, so the code has to answer for itself.

Maxon is a statically-typed, compiled programming language with a from-scratch
**native backend** — **written by AI, for AI**. The compiler, standard library, and
documentation were all authored by AI coding agents.

Because the AI writes the code, Maxon optimizes for **review, not keystrokes**. Where
another language is terse, Maxon is explicit: every constraint is stated, every block is
named, nothing is implicit to puzzle out later. Whatever you go looking for — a bound, a
failure path, where a block ends — is on the page rather than reconstructed. The same
explicitness that makes it checkable makes it hard to get wrong — exactly the property you
want when a model is generating the code. [Philosophy and policies](docs/PHILOSOPHY.md) says what follows from this, and what
you can count on from one release to the next.

**[maxon.dev](https://maxon.dev)**&nbsp;&nbsp;·&nbsp;&nbsp;[Documentation](https://maxon.dev/docs)&nbsp;&nbsp;·&nbsp;&nbsp;[Examples](https://maxon.dev/examples)&nbsp;&nbsp;·&nbsp;&nbsp;[Discussions](https://github.com/maxon-lang/maxon/discussions)

```maxon
typealias Port = int(0 to 65535)

function main() returns ExitCode
	let port = 8080 as Port
	print("listening on {port}\n")
	return 0
end 'main'
```

## What makes it legible for AI

**Constraints live in the type system.** Domain bounds are part of the type, not a comment —
so an agent can't silently construct an invalid value.

```maxon
typealias Port = int(0 to 65535)

let port = 8080 as Port // 70000 as Port is a compile error
```

**No null to forget.** Fallible reads must be resolved explicitly with `try … otherwise`.
There's no value to forget to check, so "missing null check" bugs can't occur.

<!-- within:
typealias Real = float(f64.min to f64.max)

typealias Vector = Array with Real

function element(inputVector Vector, col ElementIndex) returns Real
	...
	return value
end 'element'
-->
```maxon fragment
let value = try inputVector.get(col) otherwise 0.0
```

**Unambiguous structure.** Every block names what it closes, so structure reads back
clearly — for a human or a model.

<!-- within:
typealias Real = float(f64.min to f64.max)

typealias Vector = Array with Real

function applyAtA(previous Vector, mutates inputVector Vector, dimension Count)
end 'applyAtA'

function powerIteration(previous Vector, mutates current Vector, size Count, iteration Count)
	...
end 'powerIteration'
-->
```maxon fragment
while iteration < 10 'iterate'
	applyAtA(previous, inputVector: current, dimension: size)
end 'iterate'
```

## A serious language underneath

The AI story only holds up because the compiler does. Maxon is a real,
statically-typed, compiled language:

- **Native backend** — compiles straight to standalone executables, writing the object format
  itself. No LLVM, no VM, no assembler or linker, no external runtime.
- **Owned memory** — each value has one owner, checked at compile time, and is freed where the owner ends.
  No garbage collector, no pauses.
- **Strong inference + ranged types** — static typing that stays terse, with ranged type
  aliases that encode real domain bounds into the types themselves.
- **Structured diagnostics** — stable error codes; the signal an agent uses to read a
  failure and correct itself.
- **Self-hosting** — Maxon compiles Maxon, and the compiler is a fixed point of itself: the gate builds it
  with itself twice and requires the two binaries to be byte-identical.
- **Tooling** — a formatter, a debugger, a test runner, a language server (`maxon lsp`) and a VS Code extension.

## Project components

- **Compiler (`maxon-bin`)** — the Maxon compiler, written in Maxon, which builds to
  `maxon-bin/.maxon/maxon`. It emits standalone executables for every target it supports, with no
  external runtime — see [docs/CLI_REFERENCE.md](docs/CLI_REFERENCE.md) for the current list.
- **Language Server (LSP)** — `maxon lsp` (`maxon-bin/lsp/`), which the Claude Code plugin starts; see
  [docs/CLI_REFERENCE.md](docs/CLI_REFERENCE.md), "The language server".
- **Model Context Protocol (MCP)** server — `maxon mcp` (`maxon-bin/mcp/`), which the repository's `.mcp.json` starts; see
  [docs/CLI_REFERENCE.md](docs/CLI_REFERENCE.md), "The MCP server".
- **Debug Adapter (DAP)** — `maxon dap` serves the Debug Adapter Protocol and runs a program where `maxon debug` does: on x64
  Windows, x64 and arm64 Linux and arm64 macOS.
- **VS Code extension** (`vscode-extension/`) and **Claude Code plugin** — the plugin gives Claude Code the language
  server; the extension gives syntax highlighting, language-server features through `maxon lsp`, debugging through `maxon dap`
  and a Test Explorer.

## Install

```bash
curl -fsSL https://maxon.dev/install.sh | sh        # macOS and Linux
```

```powershell
irm https://maxon.dev/install.ps1 | iex             # Windows, in PowerShell
```

Both install into `~/.maxon` (`%USERPROFILE%\.maxon` on Windows) and put `maxon` on your PATH; where the current
terminal cannot see it yet, the script prints the line to run. `maxon upgrade` updates the install later. There is also
`brew install maxon-lang/tap/maxon`, and an image, `ghcr.io/maxon-lang/maxon`. Archives, a specific version and
uninstalling are on the [installation page](https://maxon.dev/docs/getting-started/installation/).

## Building from source

Maxon is written in Maxon, so building it needs a Maxon compiler. There is no second implementation
to fall back on — a frozen seed compiler, pinned in the repository, is what seeds a build, and no binary is committed.

With the latest release installed (above), a clone builds in two steps:

```sh
git clone -c core.longpaths=true https://github.com/maxon-lang/maxon.git
cd maxon
maxon run build                                                  # builds maxon-bin/.maxon/maxon (maxon.exe on Windows)
```

The installed `maxon` compiles none of the tree: `maxon run build` starts the repository's launcher, `tools\gate.ps1 build` on
Windows and `tools/gate.sh build` on Linux and macOS, which downloads the seed `tools/scripts/seed-tag` pins from its public
release, checks it against the release's `SHA256SUMS`, and builds the compiler through it. The task shows the launcher's output
as it runs and exits with its code. Beyond the release and the clone it needs only the system's own tools: Windows
PowerShell on Windows, and `sh`, `bash`, `curl`, `tar` and `gzip` on Linux and macOS. No `gh`, no sign-in and no Git Bash. The
seed is published for x64 Windows, x64 and arm64 Linux, and arm64 macOS. Once a compiler is built there, `maxon run build` has it build the next one where it can, and starts from the seed where it cannot.

**Prerequisites for the rest of the repository's commands**

- Git (on Windows, **Git for Windows**, whose `bash` runs the scripts that the gate's other commands start)
- Node.js 22+ (only needed to build the VS Code extension)

**Build and run.** Every command of the repository is `.\tools\gate.ps1 <command>` (`./tools/gate.sh <command>`): the launcher fetches
the seed `tools/scripts/seed-tag` pins for this host into `.bootstrap/lib-<tag>-<target>/` where it is not installed whole,
builds the gate, and runs the command.

```powershell
.\tools\gate.ps1 build                                                  # through the seed: the seed builds C1, C1 builds maxon-bin/ into maxon-bin\.maxon\maxon.exe
.\maxon-bin\.maxon\maxon.exe execute examples/basic.maxon    # compile if needed, then run it
.\maxon-bin\.maxon\maxon.exe build examples/basic.maxon      # or produce a binary to keep
.\tools\gate.ps1 check                                                  # the gate: every check before a commit
```

```bash
./tools/gate.sh build                                              # builds maxon-bin/.maxon/maxon
./maxon-bin/.maxon/maxon execute examples/basic.maxon
./tools/gate.sh check                                                   # the gate on Linux and macOS
```

⛔ **Run a compiler that lives INSIDE this checkout — never one installed on your PATH.** The
compiler finds `stdlib/` and `runtime/` by walking up from its own executable, so an installed `maxon` compiles this
repository's sources against the RELEASE's standard library. It succeeds and exits 0, having built a compiler from a
library that is not this tree's.

See [docs/CLI_REFERENCE.md](docs/CLI_REFERENCE.md) for every command and flag, [docs/COMPILER.md](docs/COMPILER.md) for how the
compiler is built and gated, or the [installation guide](https://maxon.dev/docs/getting-started/installation/) for a
step-by-step walkthrough.

## Tests

The gate (`.\tools\gate.ps1 check`, `./tools/gate.sh check`) runs the compiler's own tests, the corpus of whole programs, diagnostics and claims
about the optimized IR under [`tests/`](tests/), and every spec test of [`specs/`](specs/) (see
[docs/SPECS.md](docs/SPECS.md)); [docs/COMPILER.md](docs/COMPILER.md) ("Tests") lists them. Run one program or directory of
the corpus with the compiler you built; the spec tests are run by `maxon-dev`, the development program, which
`gate build --dev` builds beside it ([docs/MAXON_DEV.md](docs/MAXON_DEV.md)):

```bash
maxon-bin/.maxon/maxon test maxon-bin/check
maxon-bin/.maxon/maxon-dev spec-test specs/<file>.md
```

When you change behaviour, add the case that covers it and make sure the gate passes.

## History

This repository starts at v0.1.0. Everything before it — the C# bootstrap compiler that first
compiled Maxon, the first self-hosted compiler written in Maxon, and the ~5,800 commits that got
from one to the other — is archived read-only at
[maxon-lang/maxon-bootstrap](https://github.com/maxon-lang/maxon-bootstrap).

Nothing here depends on it. It is kept because a language that compiles itself has to have been
compiled by something else first, and that is worth being able to look at.

The languages, projects and papers that Maxon took ideas from are named in
[Inspirations and credits](docs/INSPIRATIONS.md).

## Contributing

Maxon is written by AI and built in the open — so **we prefer a fix to a bug report**. An AI
coding agent pointed at this repository can usually turn a failing program into a pull request,
and the fix reaches everyone sooner than a report would. Clearer docs and real programs written in
Maxon are welcome too, and so is a report of a bug you cannot fix. Start with
[CONTRIBUTING.md](CONTRIBUTING.md),
join the [discussions](https://github.com/maxon-lang/maxon/discussions), or read the
[contributing guide](https://maxon.dev/docs/contributing) on the site.

## License

Licensed under either of

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or <http://www.apache.org/licenses/LICENSE-2.0>)
- MIT license ([LICENSE-MIT](LICENSE-MIT) or <http://opensource.org/licenses/MIT>)

at your option.

Unless you explicitly state otherwise, any contribution intentionally submitted for
inclusion in the work by you, as defined in the Apache-2.0 license, shall be dual licensed
as above, without any additional terms or conditions.
