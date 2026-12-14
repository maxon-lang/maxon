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
| The MCP server's other tools | the `rebuild` tool | [MCP Server](/docs/cli/mcp-server/): `maxon mcp` over stdio or `--http`, and the same commands run directly |
| Debugger on Linux and macOS | `maxon debug` | the debugger on x64 Windows; `--symbolize` and `--dump-info` everywhere |
| WebAssembly output | `--target=wasm32-wasi` | native targets: x64 and arm64 on Linux, x64 on Windows, arm64 on macOS |
| Scripts' shared packages | scriptlib and `maxon check-scriptlib` | a script is one file; a top-level directory named `scriptlib` is refused (`E3182`) |
| Profiling command | `maxon profile run <exe>` | the compiler repository's `tools/sampler/` over the library's `Sampler` |
| Sanitizer | a sanitizing build | none |
| Diagnostic and measurement options of `build` | `--async-trace`, `--poison-freed`, `--census-by-tag`, `--allocations-by-tag` | `--timings`, `--metrics=<file>`, `--trace=<file>`, `--emit-ir`, `--emit-ir-function=<symbol>`, `--log=` |
| The up-to-date build's staging and tree lock | the output renamed out of `.staging-<hex>/`, `maxon.previous`, the tree lock (`E6002`) and the MCP rebuild tool | `Up to date -> <path>`, `--rebuild` and the output's lock, the output, its sidecar and its map replaced whole (written beside and renamed over) |

[Breaking Changes in v0.6.0](/docs/release-notes/) lists every difference from the previous compiler, and
[the CLI reference](/docs/cli/) lists what this compiler has.
