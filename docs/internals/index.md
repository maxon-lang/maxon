---
title: Compiler Internals
description: How the Maxon compiler works inside, subsystem by subsystem, for people changing it.
sidebar:
  order: 0
---

How the Maxon compiler works inside, for people changing it. The compiler is written in Maxon and lives
in `maxon-bin/`, with its runtime in `runtime/` and standard library in `stdlib/`. These pages describe
mechanisms and the invariants they rely on; what a command, flag or diagnostic does for a user is in the
[CLI reference](../CLI_REFERENCE.md).

## From source to machine code

The driver (`maxon-bin/driver/`) compiles a project through a staged module-and-project task graph
(`Stage` in `maxon-bin/driver/graph.maxon`), scheduled across per-module `Station` services
(`maxon-bin/driver/executor.maxon`) with a disk module cache (`maxon-bin/driver/cache.maxon`) and a
pre-parse library names index (`maxon-bin/driver/libindex.maxon`):

| Stage | Directory | Role |
| --- | --- | --- |
| Front end | `maxon-bin/syntax/`, `maxon-bin/ast/`, `maxon-bin/project/` | Tokenize (`lexer.maxon`), evaluate `#if` directives, discover reachable stdlib modules (`libindex.maxon`), and parse each file into an AST (`parser.maxon`, `ast/nodes_gen.maxon`) |
| Checking | `maxon-bin/check/` | Name resolution, type checking, range proofs, ownership and borrowing (`ownership*.maxon`, `borrows.maxon`), wait analysis (`waits.maxon`), service rules (`services.maxon`), and unused-declaration audits (`references.maxon`) |
| Lowering | `maxon-bin/ir/` | Lower the typed AST to function-local IR (`lower.maxon`, `lower_expr.maxon`, `services.maxon`, `datums.maxon`) with explicit frame slots and dense virtual registers ([Names and Values](names-and-values.md)) |
| Optimization | `maxon-bin/opt/` | Cytron SSA construction (`ssa.maxon`), constant folding, rewrite rules, and dead block/parameter/instruction removal (`fold.maxon`), copy elision (`copies.maxon`), CSE (`cse.maxon`), LICM (`licm.maxon`), inlining (`inline.maxon`), and frame-area promotion |
| Back end | `maxon-bin/backend/` | Instruction selection (`isel.maxon`, `x64.rules`, `arm64.rules`), [register allocation](register-allocation.md), block layout (`branches.maxon`), machine encoding (`encode_x64.maxon`, `encode_arm64.maxon`), linking (`linker.maxon`), and `.mxdbg` debug info (`sidecar.maxon`) |

Native targets are x64 (Windows, Linux) and arm64 (macOS, Linux), defined in `maxon-bin/backend/targets.tsv`.

## Pages

- [Names and Values](names-and-values.md) — AST lowering, SSA construction, register numbering, union layout and link names
- [Register Allocation](register-allocation.md) — spilling, colouring, verification and SSA destruction on x64 and arm64
- [Memory Allocator](memory-allocator.md) — per-thread heaps, the page heap, zeroing and scavenging
- [Cown Runtime](cown-runtime.md) — how a service runs as a cown: the service table, the request chain, the gate word, the turn, slowed senders, shutdown and stop
- [Debug Stream](debug-stream.md) — the shared-memory event ring behind `--debugstream` and `maxon monitor`
- [Debugger](debugger.md) — the parts of `maxon debug`
