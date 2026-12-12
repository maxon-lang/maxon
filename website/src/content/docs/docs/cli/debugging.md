---
title: Debugging and Profiling
description: The debugger on x64 Windows, debug info on every target, the memory monitor and the sampler; the rest returns in a later release.
sidebar:
  order: 8
---

:::caution[Part of this returns in a later release]
The interactive debugger runs on x64 Windows only in this release; on Linux and macOS it returns later. Coverage, the `maxon profile`
command and the sanitizer are also not in this release.
:::

## What works

- **Debug info on every target.** `maxon build` writes the executable's debug info beside it, as `<out>.mxdbg`, and leaves
  the executable byte for byte the one `maxon build --no-debug-info` makes.
- **The debugger on x64 Windows.** `maxon debug [--stop-timeout=<seconds>] <exe> [-- <args>...]` is a conversation at a prompt, and
  `maxon debug --batch --commands=<cmd;cmd;...|@file|-> <exe>` runs commands without one (`-` reads them from standard input).
  Both take `--env=<NAME=VALUE>` (repeatable) to set a variable for the program and `--cwd=<dir>` to start it in another directory.
- **The debug stream in a session.** `maxon debug --trace <exe>` runs a program built with `--debugstream` with its debug stream on,
  and `trace [n]` prints the latest `n` lines it wrote there (20 by default, at most 4096), as `maxon monitor` prints them.
- **Symbolizing on every host.** `maxon debug --symbolize <exe> <offset>` names the function, the file, line and column of a code
  offset, and `maxon debug --dump-info <exe>` prints the sidecar's sections, on Linux and macOS as well.
- **Completion on every host.** `maxon debug --complete=<partial line> <exe>` prints the completions of a command line, one to a
  line: the commands for its first word, and the program's functions after `break`, `clear` or `until`.
- **The memory monitor.** A program built with `--debugstream` is run under `maxon monitor <exe>`, which prints the log events and the
  allocator's.
- **Sampling.** `--emit-map` writes the map of a build's code, and the compiler repository's `tools/sampler/` program samples a running
  executable against it and reports where its CPU time went. Building it is described in
  [Compiler development](/docs/cli/compiler-development/).

See [the CLI reference](/docs/cli/) for every flag.

## Returns in a later release

- **The debugger on Linux and macOS.** Debug info is written and read there, and `--symbolize` works, but `maxon debug` does not yet
  run a program under the debugger.
- **`maxon dap-server`**, which drives the debugger from an editor ([Editor Support](/docs/cli/editor/)).
- **`maxon coverage run` and `maxon coverage report`**, and the `--coverage` build option.
- **`maxon profile run <exe>`**. The library's `Sampler` it is built on is in this release.
- **The sanitizer, and `--async-trace`, `--poison-freed`, `--census-by-tag`, `--allocations-by-tag`, `--metrics` and `--log=`** among the
  diagnostic options of `build`. `--timings` and `--trace=<file>` replace the timing ones.
- **Debug info for the locals of an inlined callee**, and of a record whose box the optimizer split into slots, which read as optimized out.
