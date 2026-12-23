---
title: Maxon Documentation
description: Documentation for the Maxon programming language — getting started, the language reference, standard library, and CLI.
sidebar:
  order: 0
  label: Overview
---

Welcome to the Maxon documentation. Maxon is a statically-typed, compiled language with
from-scratch native backends — written by AI, and designed so AI can write correct code
in it.

## Start here

- [Introduction](/docs/getting-started/introduction/) — what Maxon is and why it's built this way.
- [Installation](/docs/getting-started/installation/) — install Maxon with one command.
- [Your first program](/docs/getting-started/first-program/) — a guided walk-through.

## Reference

- [Language Reference](/docs/language/overview/) — the complete language, section by section.
- [Ownership and Borrowing](/docs/language/ownership-and-borrowing/) — one owner for each value, what moves and what is borrowed.
- [Concurrency](/docs/language/async/) — `async` and `await`, `parallel` loops and services.
- [Testing](/docs/language/testing/) — writing and running a project's own tests.
- [Standard Library](/docs/stdlib/) — strings, collections, files, networking, and more.
- [CLI Reference](/docs/cli/) — every `maxon` command and flag.
- [Targets](/docs/cli/targets/) — the platforms Maxon compiles for, and cross-compiling.
- [Debugging and Profiling](/docs/cli/debugging/) — the debugger on x64 Windows, Linux and arm64 macOS, debug info, the memory monitor and sampling.
- [Editor Support](/docs/cli/editor/) — the language server (`maxon lsp`), how it finds a file's project, and the VS Code extension.
- [MCP Server](/docs/cli/mcp-server/) — `maxon mcp`, the tools an agent calls to build, run, test, format and check a project.
- [Process Management](/docs/stdlib/process-management/) and [Interrupts](/docs/stdlib/interrupts/) — listing, signalling and ending processes, and taking Ctrl-C.
- [Compiler Development](/docs/cli/compiler-development/) — the seed, the gate and how a change lands.
- [Error Codes](/docs/cli/error-codes/) — what each compiler diagnostic means.
- [Best Practices](/docs/best-practices/writing-maxon-code/) — how to write idiomatic Maxon.
- [BNF Specification](/docs/spec/bnf-syntax/) — the formal grammar.
