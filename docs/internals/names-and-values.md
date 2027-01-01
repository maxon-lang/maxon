---
title: Names and Values
description: AST lowering, Cytron SSA construction, dense register numbering, union layouts and link names.
sidebar:
  order: 2
---

## From AST to SSA

`maxon-bin/syntax/parser.maxon` parses each source file into an AST (`maxon-bin/ast/nodes_gen.maxon`). Type
checking, range proofs, and ownership and borrowing checks (`maxon-bin/check/ownership*.maxon`,
`borrows.maxon`) run on the AST before IR lowering.

1. **Lowering (`maxon-bin/ir/lower.maxon`, `lower_expr.maxon`).** Lowers each function into function-local
   IR (`IrFunction` in `maxon-bin/ir/function.maxon`), using explicit frame slots (`newSlot`, slot loads,
   stores, moves and `dropslot`) for mutable locals and block-scoped values.
2. **SSA construction (`maxon-bin/opt/ssa.maxon`).** Runs Cytron's `mem2reg` algorithm: computes dominance
   frontiers, places pruned block parameters (`Ssa.place`), and renames non-address-taken slots to virtual
   registers along the dominator tree.
3. **Cleanup and folding (`maxon-bin/opt/fold.maxon`).** Runs one worklist pass (`Fold`) that folds constants,
   propagates copies, folds branches and switches on constants, decides guards and checks with constant
   operands, applies `generic.rules` (and `pressure.rules` past source form), drops drops of known 0, and
   removes unreachable blocks, trivial or dead block parameters, and dead instructions.

Hot loops whose own work still holds more values at once than the target's register pool are refused with `E5001`
(`maxon-bin/backend/pressure.maxon`, `spill.maxon`). Where a loop of the optimized IR is over the pool,
`selectOrRefuse` (`maxon-bin/backend/isel.maxon`) tests the same loop of the unoptimized IR, and refuses it
only if it is over there too, so pressure an optimization adds spills instead of issuing a false `E5001`.

## Dense register numbering and IR representation

Each function mints dense virtual registers `ir.Reg` via `IrFunction.newReg` (`maxon-bin/ir/function.maxon`),
with each register's `IrKind` (`kindScalar`, `kindManaged`, `kindString`, `kindVector`, `kindVector256`) stored
in `IrFunction.regs`. Block parameters live in `IrFunction.blockParams`.

Instructions (`ir.Instr`) and terminators (`ir.Term`) are flat fixed-field `type` records generated into
`maxon-bin/ir/ir_gen.maxon` from `maxon-bin/ir/ops.tsv`, discriminated by `Opcode` and `TermKind` enums.

Per-register and per-block optimizer and backend facts (`Fold`, `Ssa`, `Licm`, `Liveness`, `Spiller`,
`Colourer`) are stored in dense `Array`s indexed by `Reg` or `BlockID` and compressed sparse graphs (`table.Csr`). `Cse` (`maxon-bin/opt/cse.maxon`)
uses a function-stamped open-addressed table for expression lookup, hashed through the process-seeded `table.WordHash`, and `ir.CallUses`
(`maxon-bin/ir/uses.maxon`) uses `table.IntMap`.

## Value and union layouts

`maxon-bin/ast/holding.maxon` (`unionForm`) selects how each union is represented:

| Form | Condition | Representation |
| --- | --- | --- |
| `unionCases` | Payload-free union | Bare integer tag |
| `unionNull` | 2-case union: one payload-free case, one managed pointer payload | Single word (0 for the empty case) |
| `unionNiche` | 2-case union: one payload-free case, one scalar payload that `ast.scalarNiche` admits (`bool`, an enum, a `float32`, an integer of at most 4 bytes, or one of 8 bytes whose least value is from -2147483647 to 2147483647 and whose greatest is at most `i64.max`) | The payload, with the niche for the empty case; twice the payload's bytes where the payload's own have no spare pattern |
| `unionString` | 2-case union: one payload-free case, one `String`, `Character`, or `cstring` payload | Two-word `String` using the string niche |
| `unionNiche` | Any count of cases, one that carries one number (integer, `bits`, `bool`, enum, float) and the others nothing, where the number's bytes have a spare pattern for each of them; a union of that one case alone too | The number, with the j-th pattern for the j-th empty case in declaration order |
| `unionPair` | Any count of cases, each with at most one number (integer, `bits`, `bool`, enum, float), one of them wider than 4 bytes; but not a `unionNiche` | Two words, with no box: the payload (0 for a case without one) and a word that says the case |
| `unionTagged` | 1 to 7 cases, not one of the forms above: every case carries no payload or one value that is a box's address (record, array, map groups, cursor, frozen, promise, service handle, function or interface value) | Single word: the payload's address with the case's key (declaration index + 1) in its low three bits, or the key alone |
| `unionBoxed` | Message unions, a case with several payloads, a payload case in a union of more than 7 cases that is not a `unionPair` or a `unionNiche`, or a payload no form above takes | Heap box holding the case index and payload |

Flat records without destructors are held in place (`heldInPlace`) up to nesting depth 16
(`maxon-bin/ast/holding.maxon`).

## Identifiers and link names

Identifiers are ASCII `[A-Za-z_][A-Za-z0-9_]*` (`maxon-bin/syntax/lexer.maxon`, `ast/tree.maxon`). Names
starting with `__` are reserved for library and compiler-internal declarations (`__Raw`, `__Builtins`,
`__Managed*`) and refused outside the library tier with `E2051` (`maxon-bin/check/raw.maxon`,
`maxon-bin/diag/codes.tsv`).

Link names (`maxon-bin/ast/project.maxon`, `ast/tables.maxon`, `backend/routines.maxon`) use characters that
cannot appear in user identifiers:

| Separator / form | Meaning | Example |
| --- | --- | --- |
| `::` (`linkSeparator`) | Module path and top-level declaration | `geometry::area`, `stdlib::Count` |
| `.` | Type and method | `export::Counter.inc` |
| `with` | Generic type instantiation | `(export::Box with stdlib::Count).make` |
| `[...]` | Generic function instantiation | `export::swap[stdlib::Count, export::Counter]` |
| `$fn` / `$when` | Lifted closure / `when` behaviour body | `closureSuffix`, `behaviourSuffix` |
| `rt.*` | Runtime entry symbol (`maxon-bin/ir/runtime_entries.tsv`) | `rt.alloc`, `rt.hash.draw` |
| `drop <T>` / `copy <T>` | Generated type drop and copy routines (`maxon-bin/backend/routines.maxon`) | `drop export::Node` |

A type is written in full where that takes at most 250 bytes (`wholeSpellingBound`, `maxon-bin/ast/spelled.maxon`), in a link
name as `stdlib::Array with (stdlib::Array with String)` and in a message as `Array with (Array with String)`. A longer name
writes a nested type once: each part that itself has a part with parts takes a number where its text begins and is `^N` after
that, as in `(export::Pair with (export::Pair with (export::Leaf, export::Leaf), export::Leaf), ^1)`, shortened here. Replacing
each reference with its numbered text gives the name in full. A debugger, a profile and a stack trace show the name as it is,
and a breakpoint takes the spelling that is shown.

Default parameter expressions are lowered inline at each call site (`lowerDefault` in
`maxon-bin/ir/lower_expr.maxon`) rather than lifted into helper functions, and witness tables are emitted as
indexed `WitnessTable` datums (`maxon-bin/ir/interfaces.maxon`).
