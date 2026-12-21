---
title: Debugging and Profiling
description: The debugger on x64 Windows and arm64 macOS, debug info on every target, coverage, the memory monitor, the profilers and the sanitizer; the debugger on Linux returns in a later release.
sidebar:
  order: 8
---

:::caution[The debugger on Linux returns in a later release]
The interactive debugger runs on x64 Windows and arm64 macOS in this release; on Linux it returns later.
:::

## What works

- **Debug info on every target.** `maxon build` writes the executable's debug info beside it, as `<out>.mxdbg`, and leaves
  the executable byte for byte the one `maxon build --no-debug-info` makes.
- **The debugger on x64 Windows and arm64 macOS.** `maxon debug [--stop-timeout=<seconds>] <exe> [-- <args>...]` is a conversation at a prompt, and
  `maxon debug --batch --commands=<cmd;cmd;...|@file|-> <exe>` runs commands without one (`-` reads them from standard input).
  Both take `--env=<NAME=VALUE>` (repeatable) to set a variable for the program and `--cwd=<dir>` to start it in another directory.
- **The debug adapter.** `maxon dap` serves the Debug Adapter Protocol over standard input and output, launching an executable,
  a `.maxon` source, a project directory or a selected test (`test: {path, select}`) on the same session as `maxon debug`.
- **The debug stream in a session.** `maxon debug --trace <exe>` runs a program built with `--debugstream` with its debug stream on,
  and `trace [n]` prints the latest `n` lines it wrote there (20 by default, at most 4096), as `maxon monitor` prints them.
- **Symbolizing on every host.** `maxon debug --symbolize <exe> <offset>` names the function, the file, line and column of a code
  offset; a fault's line, `panic: ... at rip=0x<address> diag_base=0x<address>`, is symbolized by pasting its two addresses,
  `maxon debug --symbolize <exe> rip=0x<address> diag_base=0x<address>`. `maxon debug --dump-info <exe>` prints the sidecar's sections, on Linux and macOS as well.
- **Completion on every host.** `maxon debug --complete=<partial line> <exe>` prints the completions of a command line, one to a
  line: the commands for its first word, and the program's functions after `break`, `clear` or `until`.
- **Coverage.** `maxon build --coverage` builds an executable that counts the statements and the branch arms of
  your own modules that it runs, and writes the counts beside it, as `<out>.mxcov`, when it ends: by `main` returning,
  `Process.exit` or a panic. It needs the debug info, so it is refused with `--no-debug-info`. `maxon coverage run <exe> [-- <args>...]`
  runs the program and prints each line of each source file with the number of times it ran, then each `if` and `match` with its arms.
  `#####` marks code that never ran, a function that is never called among it, and `-----` code that the optimizer removed. The summary
  counts lines and arms. A run that ended in a panic or a fault is marked `PARTIAL`, its counts stopping where it died.
  `maxon coverage report <exe>` prints the report of a run that already happened. Both take `--json`; `run` takes `--timeout=<ms>`
  (120000 by default) and `report` takes `--data=<file>`. The counts, the debug info and the executable must all be of one build, and
  any mismatch is refused.
- **The memory monitor.** A program built with `--debugstream` is run under `maxon monitor <exe>`, which prints the log events and the
  allocator's.
- **The sanitizer.** `maxon build --sanitize` (also `execute` and `run`) builds an executable that tests, as the interpreter does, each access at
  an index that the checker proved in range and the code does not test, and each read that takes its slot to be filled. The first test that fails
  writes `sanitizer: <kind> at <function>[ (<file>:<line>:<col>)]: <detail>` on standard error, then the stack of every green thread, and exits
  with 66. A build without the flag carries none of it, and the flag adds no debug info; the place of the access has a file, line and column
  where the build has it. `maxon spec-test --sanitize` and `maxon corpus --sanitize` build each program that passes again with it and fail one only for a
  report or a timeout.
- **Sampling.** `maxon profile run [--json | --folded] <exe> [-- <args>...]` runs a program under the sampling profiler and reports where
  its CPU time goes: the hot functions by self time, the call tree and the stacks. `--emit-map` writes the map of a build's code,
  `<out>.map`, one line for each function with its address, size and symbol, so that a profiler of the executable (valgrind's callgrind on
  Linux, a system profiler elsewhere) can name the code an address is in. The library's `Sampler`, which `profile run` is built on, holds a
  thread of another process, reads its registers and memory, and lets it run on.
- **The heap profile.** `maxon build --heap-profile` builds an executable that samples the boxes its heap allocates, each with the stack
  that allocated it, and `maxon heap run|report` reads the profile. It stands for the previous compiler's `--census-by-tag` and
  `--allocations-by-tag`, whose tag was a compile phase; here a tag is the stack that allocated a box.
- **The diagnostic options of `build`.** `--async-trace` writes the green threads' scheduler events to standard error, and `--timings`,
  `--metrics=<file>` and `--trace=<file>` show where a compile spends its time.

See [the CLI reference](/docs/cli/) for every flag.

## Returns in a later release

- **The debugger on Linux.** Debug info is written and read there, and `--symbolize` and `--dump-info` work, but `maxon debug`,
  `maxon dap` and the MCP `debug_*` tools do not yet run a program under the debugger.
