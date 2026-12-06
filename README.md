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
want when a model is generating the code.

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
let port = 8080 as Port      // 70000 as Port is a compile error
```

**No null to forget.** Fallible reads must be resolved explicitly with `try … otherwise`.
There's no value to forget to check, so "missing null check" bugs can't occur.

```maxon
let value = try inputVector.get(col) otherwise 0.0
```

**Unambiguous structure.** Every block names what it closes, so structure reads back
clearly — for a human or a model.

```maxon
while iteration < 10 'iterate'
    applyAtA(previous, inputVector: current, dimension: size)
end 'iterate'
```

## A serious language underneath

The AI story only holds up because the compiler does. Maxon is a real, fast,
statically-typed, compiled language:

- **Native backend** — compiles straight to standalone executables, writing the object format
  itself. No LLVM, no VM, no assembler or linker, no external runtime.
- **Owned memory** — a value has one owner and is cleaned up deterministically where its owner ends.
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
- **Debug Adapter (DAP)** — returns in a later release of the compiler (`docs/CLI_REFERENCE.md`, "Not yet in this compiler");
  the debugger runs on x64 Windows meanwhile.
- **VS Code extension** (`vscode-extension/`) and **Claude Code plugin** — the plugin gives Claude Code the language
  server; the extension gives syntax highlighting, and its language-server features come back when it starts `maxon lsp`.

## Install

```bash
curl -fsSL https://maxon.dev/install.sh | sh        # macOS and Linux
```

```powershell
irm https://maxon.dev/install.ps1 | iex             # Windows, in PowerShell
```

Both install into `~/.maxon` (`%USERPROFILE%\.maxon` on Windows) and put `maxon` on your PATH, in the
terminal you ran them from as well as in new ones; `maxon upgrade` updates the install later. There is also `brew install maxon-lang/tap/maxon`, and an image,
`ghcr.io/maxon-lang/maxon`. Archives, a specific version and uninstalling are on the
[installation page](https://maxon.dev/docs/getting-started/installation/).

## Building from source

Maxon is written in Maxon, so building it needs a Maxon compiler. There is no second implementation
to fall back on — a frozen seed compiler, pinned in the repository, is what seeds a build, and no binary is committed.

**Prerequisites**

- Git (on Windows, **Git for Windows**, whose `bash` runs the scripts)
- An authenticated [`gh`](https://cli.github.com/), which `tools/scripts/fetch-seed.sh` uses to download the seed
- Node.js 20+ (only needed to build the VS Code extension)

**Build and run.** `tools/gate.ps1` (Windows) and `tools/gate.sh` (Linux and macOS) run `tools/scripts/fetch-seed.sh --if-stale` to ensure
`.bootstrap/maxon` holds the seed `tools/scripts/seed-tag` pins for this host (checked via `<seed>.tag`), build the gate, and run
the command. Every command of the repository is `.\tools\gate.ps1 <command>` (`./tools/gate.sh <command>`):

```powershell
.\tools\gate.ps1 build                                                  # the seed builds C1, C1 builds maxon-bin/ into maxon-bin\.maxon\maxon.exe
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
the corpus with the compiler you built:

```bash
maxon-bin/.maxon/maxon test maxon-bin/check
maxon-bin/.maxon/maxon spec-test specs/<file>.md
```

When you change behaviour, add the case that covers it and make sure the gate passes.

## History

This repository starts at v0.1.0. Everything before it — the C# bootstrap compiler that first
compiled Maxon, the first self-hosted compiler written in Maxon, and the ~5,800 commits that got
from one to the other — is archived read-only at
[maxon-lang/maxon-bootstrap](https://github.com/maxon-lang/maxon-bootstrap).

Nothing here depends on it. It is kept because a language that compiles itself has to have been
compiled by something else first, and that is worth being able to look at.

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
