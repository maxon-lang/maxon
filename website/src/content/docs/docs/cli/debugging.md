---
title: Debugging and Profiling
description: The debugger on x64 Windows, x64 and arm64 Linux and arm64 macOS, debug info on every native target, coverage, the monitor, the profilers and the sanitizer.
sidebar:
  order: 8
---

## What works

- **Debug info on every native target.** `maxon build` writes the executable's debug info beside it, as `<out>.mxdbg`, and leaves
  the executable byte for byte the one `maxon build --no-debug-info` makes. A `wasm32-wasi` build has none.
- **The debugger on x64 Windows, x64 and arm64 Linux and arm64 macOS.** `maxon debug [--stop-timeout=<seconds>] <exe> [-- <args>...]` is a conversation at a prompt, and
  `maxon debug --batch --commands=<cmd;cmd;...|@file|-> <exe>` runs commands without one (`-` reads them from standard input).
  Both take `--env=<NAME=VALUE>` (repeatable) to set a variable for the program and `--cwd=<dir>` to start it in another directory.
  `print` and `locals` show a value's parts to a bounded depth and mark a deeper one `too-deep`; `print` of its path shows it.
- **The session's commands** set breakpoints (`break <target> [if <condition>]`, `clear`), move the program (`continue`, `step`,
  `next`, `finish`, `until`, `pause`), read it (`backtrace`, `frame`, `locals`, `print`) and follow its green threads (`threads`,
  `gt`, `gt-backtrace`, `gt-park`, `gt-resume`). `help` lists them all. A breakpoint on a line is hit once each time the
  statement that starts on it runs, and a loop's header once for each test for another round. It is not hit on a way that the
  optimizer left without an instruction to stop at, such as one where a call runs straight into the code after an `if` whose
  answer is already known, and a loop that the compiler unrolled may miss a round. Where the compiler cannot show that a run has
  stopped already, it keeps the breakpoint, so a run may be hit twice. `next`, `finish` and `until` stop early at a breakpoint
  they come to, also in a function that was inlined into the lines they pass.
- **The debug adapter.** `maxon dap` serves the Debug Adapter Protocol over standard input and output, launching an executable,
  a `.maxon` source, a project directory or a selected test (`test: {path, select}`) on the same session as `maxon debug`.
- **The debug stream in a session.** `maxon debug --trace <exe>` runs a program built with `--debugstream` with its debug stream on,
  and `trace [n]` prints the latest `n` lines it wrote there (20 by default, at most 4096), as `maxon monitor` prints them.
- **Symbolizing on every host.** `maxon debug --symbolize <exe> <offset>` names the function, the file, line and column of a code
  offset; a fault's line, `panic: ... at rip=0x<address> diag_base=0x<address>`, is symbolized by pasting its two addresses,
  `maxon debug --symbolize <exe> rip=0x<address> diag_base=0x<address>`. `maxon debug --dump-info <exe>` prints the sidecar's sections, on Linux and macOS as well.
- **Stack traces.** A program that ends by a panic, a fault or a fatal error writes `stack trace, build <id>` and its calls as
  offsets in the code, then, where its `.mxdbg` sidecar is beside it, names them itself, with their files and lines. For a
  program that ran without one, `maxon debug --symbolize <exe> "<text>"` takes the lines as one quoted argument and names the
  calls, so keep the sidecar of each build you ship ([the CLI reference](/docs/cli/#stack-traces) describes the text and what a
  shipped sidecar gives away).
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
- **The monitor.** A program built with `--debugstream` or `--async-trace` is run under `maxon monitor <exe>`, which prints the
  events it writes and its scheduler's ([Traces](/docs/cli/#traces)).
- **The sanitizer.** `maxon build --sanitize` (also `execute` and `run`) builds an executable that checks its accesses, its frees and
  its leaks as it runs, and the first check that fails writes a `sanitizer:` report and exits with 66
  ([The Sanitizer](/docs/cli/#the-sanitizer)). `--poison-freed` fills every box the program frees with the byte `0x3F`, so that a
  read after a free shows.
- **Sampling.** `maxon profile run <exe> [-- <args>...]` reports where a program's CPU time goes, with nothing instrumented
  ([Profiles](/docs/cli/#profiles)). `--emit-map` writes the map of a build's code, for a profiler of your own.
- **The heap profile.** `maxon build --heap-profile` builds an executable that samples what it allocates, and `maxon heap run|report`
  says which stacks allocated it ([Profiles](/docs/cli/#profiles)).
- **The diagnostic options of `build`.** `--async-trace` writes the green threads' scheduler events to standard error, and `--timings`,
  `--metrics=<file>` and `--trace=<file>` show where a compile spends its time.

See [the CLI reference](/docs/cli/) for every flag.
