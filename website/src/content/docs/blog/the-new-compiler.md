---
title: The New Compiler
description: Maxon's compiler is now written in Maxon and replaces the one that came before it. What changed, why, what is faster, what is missing for now, and how to upgrade.
date: 2026-12-05
tags:
  - release
  - compiler
excerpt: The compiler that builds your Maxon programs is a new one, written in Maxon. It keeps the language and changes the parts that were holding it back.
---

Starting with v0.6.0, the compiler that builds your programs is a new one. It is written in Maxon and compiles itself, and it
replaces the compiler that has been in the repository since the first release. It is the same language and the same standard
library, at the same address. What changed is underneath, and in a list of places where the language got better on purpose.

## Why replace a compiler that worked

The old compiler grew out of the language's first bootstraps, and it carried their shape: names and values shared by reference
counts, and a memory model that leaned on checks at run time. We would not make those decisions again, and they were in the way of
three goals.

- **Safety by proof.** Indexing, arithmetic and ownership are decided at compile time. A value has one owner, a borrow ends at its
  last use, and an operation that could fail is either proven in range or written with a `try`. Nothing is left to a check that
  runs while your program does.
- **A compiler that scales with your cores.** The new compiler works a module at a time: each module goes through its stages while its
  data is hot in a core's cache, modules run in parallel and each waits only for the modules it names, and the code of a module whose
  inputs have not changed comes from the build cache.
- **Programs that run on a server for a long time.** Services, the scheduler, the network poller and the HTTP server are built on what
  Go does for the same problems, and an idle connection holds no thread.

## What is faster

The compiler builds itself in a few seconds on a desktop, about 2.7 seconds without a cache, and a rebuild after a change to one module
is quicker still because every module whose inputs are the same is linked from the cache. `maxon check` runs the same stages as a
build without generating code. Programs get their speed from what the compiler can prove: a loop whose indexes are known in range pays
for no test, and a value that the optimizer can keep in registers never touches the heap.

## What changed in the language

Most programs need no change, and `maxon check` names the rest, with the code for each. The changes that you will meet first:

- Attributes have no brackets: `@workers n`. A parameter says what a function does to it with a verb: `mutates`, `consumes`, `sets`. A
  loop that changes its elements says so: `for mutates x in xs`.
- A service is declared with `service`, and its owner is a value that you end. `parallel` is a loop that runs its iterations across the
  processors.
- A `let` is a read-only place, a value has one owner, and a copy is written `.clone()`.
- `Timestamp` is seconds and nanoseconds, a file's close throws, and the HTTP server hands each request to a handler as an exchange
  that the handler must answer.
- Arithmetic that can overflow needs a `try` or a proof, where the old compiler wrapped.

The [release notes](/docs/release-notes/) list every breaking change by area with how to fix it, and the compiler's repository holds the
complete list with the reason for each in `docs/DIFFERENCES.md`.

## New in this release

Two things that had no counterpart in Maxon are new in the library. [Process management](/docs/stdlib/process-management/) lists
the processes of the host and opens any one the user may open, to read it, wait for its end, signal it or end the tree under it, and
[interrupts](/docs/stdlib/interrupts/) take Ctrl-C and the other signals as Go's `os/signal` does and deliver them into a service. Both
state where Windows, Linux and macOS differ.

## What is missing for now

Some commands of the old compiler are not in this release. A command that is not there is refused, and each returns in a later
release.

- The language server and the VS Code features that need it, the debug adapter, and the MCP server.
- The debugger on Linux and macOS. `maxon debug` runs on x64 Windows, and `--symbolize` and `--dump-info` work everywhere.
- WebAssembly output, coverage, `maxon lint`, scriptlib and `maxon profile`.

[Returns in a Later Release](https://github.com/maxon-lang/maxon/blob/v0.6.0/website/src/content/docs/docs/cli/later-releases.md) has the full list and what to use until then. Syntax highlighting, `maxon fmt`
and `maxon check` work in your editor today.

## How to upgrade

```bash
maxon upgrade
```

runs the install script again against the install it runs from, and says so when you already have the newest release. On a machine
without Maxon, the commands on the [installation page](/docs/getting-started/installation/) install it. Your first step after the
upgrade is `maxon check` in each project, and `maxon rewrite --services` and `maxon rewrite --owners` make two of the larger changes
for you.

If something that worked before does not, or a diagnostic does not say how to fix it, open an issue on
[GitHub](https://github.com/maxon-lang/maxon/issues).
