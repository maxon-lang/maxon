---
title: Returns in a Later Release
description: The commands and options of the previous compiler that the new one does not have yet, and where each is described.
sidebar:
  order: 9
---

The compiler of v0.6.0 is a new one, written in Maxon, and it does not carry everything the previous one had. Each of these returns in a
later release, and a command or option that is not here is refused, never ignored.

| What | Returns as | Until then |
|------|-----------|------------|
| Debug adapter | `maxon dap-server` | the command-line debugger of [Debugging and Profiling](/docs/cli/debugging/) |
| The MCP server's other tools and its HTTP transport | the `spec_test`, `debug_*`, `breaking_changes`, `rebuild` and `run_scale_test` tools, and the loopback HTTP transport | [MCP Server](/docs/cli/mcp-server/): `maxon mcp` on standard input and output, and the same commands run directly |
| Debugger on Linux and macOS | `maxon debug` | the debugger on x64 Windows; `--symbolize` and `--dump-info` everywhere |
| WebAssembly output | `--target=wasm32-wasi` | native targets: x64 and arm64 on Linux, x64 on Windows, arm64 on macOS |
| Coverage | `maxon coverage run`, `coverage report`, `build --coverage` | none |
| Lint | `maxon lint`, with `--fix` | `maxon check` reports the rules the generated code depends on |
| Scripts' shared packages | scriptlib and `maxon check-scriptlib` | a script is one file; a top-level directory named `scriptlib` is refused (`E3182`) |
| Profiling command | `maxon profile run <exe>` | the compiler repository's `tools/sampler/` over the library's `Sampler` |
| Sanitizer | a sanitizing build | none |
| Scale test | `scale-test` | none |
| Diagnostic and measurement options of `build` | `--async-trace`, `--poison-freed`, `--census-by-tag`, `--allocations-by-tag`, `--metrics`, `--log=`, `--emit-ir-function=` | `--timings`, `--trace=<file>`, `--emit-ir` |
| The up-to-date build | `Up to date -> <path>` and `--rebuild`, with the tree and build locks | every `build` compiles, quickly from the module cache |

Lint's rules that a `build` left to `lint` (a discarded pure result `E3064`, an impure result dropped by a bare call `E3065`, an `export` nothing
outside its subtree uses `E3092`, an unmarked declaration nothing names `E3219`) are not checked in this release.

[Breaking Changes in v0.6.0](/docs/release-notes/) lists every difference from the previous compiler, and
[the CLI reference](/docs/cli/) lists what this compiler has.
