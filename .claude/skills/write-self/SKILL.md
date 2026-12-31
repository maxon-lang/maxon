---
name: write-self
description: How to write and extend the compiler in maxon-bin/ (diag, table, ast, syntax, project, resolve, check, ir, backend, driver, dev, dev.interp, dev.fuzz) and runtime/ in the Maxon subset maxon compiles. Use when adding to or changing any part of maxon-bin/ or runtime/, or when fixing maxon-bin/ code that the compiler refuses.
---

# Writing `maxon-bin/`

`maxon-bin/` is maxon: the compiler, written in Maxon and compiled by itself from the seed (`maxon-bin/AGENTS.md`, "Building and testing"). It
grows from the subset it implements into the full Maxon compiler. `runtime/` is its runtime, Maxon source compiled
with every program.

## 1. Before writing: does maxon already have it?

- Look in the old compiler (`git show 385da0e54d^:<path>`, its source being `maxon-bin/Compiler/` before the cutover) and in `stdlib/` for code doing the same job: the PE writer
  (`maxon-bin/Compiler/Targets/Windows/PeWriter.maxon`), the x64 tables (`maxon-bin/Compiler/Targets/X64/`), the CRT
  command-line splitter (`Compiler/Runtime/CommandLineRuntime.maxon`), UTF-8 and UTF-16 conversion
  (`Compiler/Runtime/HostTextRuntime.maxon`), the error messages (`Compiler/ErrorCodeRegistry.maxon`), and stdlib
  files (`stdlib/collections/map/Map.maxon` in place of `maxon-bin/table/`).
- If it fits `maxon-bin/`'s architecture, convert it with the converter (skill `convert-from-maxon`). Converted files are
  regenerated, never hand-edited.
- If it does not fit, or needs a feature the compiler lacks, it is still the reference: follow its behaviour, edge
  cases and names unless docs/DIFFERENCES.md "Where it differs from Maxon" records a deliberate change.
- Search maxon's big files (`Parser*.maxon` ~600 KB, `docs/LANGUAGE_REFERENCE.md` ~420 KB) with Grep and line ranges.

## 2. The patterns of the subset

Follow what `maxon-bin/` does now; `docs/SUBSET.md` ("Ownership", "Generics", "Primitives") and `docs/DIFFERENCES.md` are the rules.

| Need | In `maxon-bin/` |
|---|---|
| a record | `export type` with `export var` fields and a `static function make(...)` or `new()` returning `Self{...}` (`maxon-bin/ast/tree.maxon`) |
| a list | `Array with T`, named by a typealias (`typealias Counts = Array with Count`); flat records indexed by handles, as `ast.Tree`'s 16-byte `Record` |
| a map | `table.StringMap with V` / `table.IntMap with V` (`maxon-bin/table/map.maxon`), until `stdlib/collections/map/Map.maxon` converts. Never the built-in `map`, `list` or `pool`, nor `frozen`/`cown`/`when`: they have no native code (`E9900`) |
| a closed set of kinds | a `union` with payload cases and methods that `match self` (`ast.Decl` in `maxon-bin/ast/decls.maxon`), or an `enum`; code over every member matches on every one, or ends an `if` chain in `panic` (`maxon-bin/resolve/resolve.maxon`) |
| a reference to a shared thing | a handle: `ast.FuncID`, `ast.TypeID`, `ast.NodeID`, `diag.ModuleID`, an index into a table the owner holds |
| a compile error | append to a `mutates errs diag.ErrorList` with `diag.pushSiteError` (or `check.checkFail`) and return |
| a result that can fail | `throws` the package's error (`table.MapMiss`, a package's `Miss.notFound`), taken with `try … otherwise …`; in the front end, a result union (`LexResult`, `ParseResult`: `ok(...)` / `err(...)`), taken with `match consumes`; a value absent where it is stored: a union of its owner's whose cases name the states |
| a broken invariant | `panic("what broke")`, also as `try ... otherwise panic("...")` on a cast that cannot fail |
| an integer of a width | typealiased ranges (`diag.U32`, `ast.U16`); arithmetic that can fail takes `try`, `try x as T otherwise ...` |

Programs use maxon's built-in names (`Array`, `Map`, `push`, `append(other)`, `contains`, `clone()`, `ByteArray`,
`File.readText(path)` with `FilePath`, `Subprocess.run`), built-ins that fail throw (`try a.pop() otherwise ...`), error
enums and `throws` exist (docs/SUBSET.md "Errors of the program"), there is no `Option` (a lookup that can miss throws, and a presence test asks a `bool` predicate), and another
module's names are always qualified (`ast.Tree`; `maxon qualify maxon-bin` writes missing qualifiers). `maxon
rename` rewrites built-in names by what the checker resolved. New code follows the error style of the code around it
(result unions in the front end).

## 3. Ownership that compiles

- One owner per value. Shared state is passed down, never held: `mutates p ast.Project, mutates errs diag.ErrorList`.
- Store a value with `consumes` and pass a fresh value or `.copy()`; strings and records into constructors are
  `consumes` parameters.
- Take an owned value out of a field or element with `exchange(place, value: fresh)` (`check.checkerStartMod`), out
  of a union with `match consumes`.
- A `consumes` parameter is not mutable: `var mc = c` first.
- `a[i]` borrows: bind a scalar freely (`let n = a[i]`), `.copy()` anything else, assign through `a[i] = v`.
- Exclusivity (`E3186`): an argument passed `mutates`/`consumes` may not overlap another argument, and
  `a[i]` overlaps `a[j]`. Read the index or the scalar into a local before the call.
- A borrowed place is held while later operands are evaluated: compute the call that changes it into a local first.
- A function returns what it makes: several values as a tuple (no allocation where each is a word with nothing to drop),
  a miss as a `throws`, a presence test as a `bool`; `var x as T` for a value assigned later.
- Every block carries a label (`if c 'name'` ... `end 'name'`); labelled arguments after the first.
- An if of one simple statement (a call, an assignment, `_ =`, `return`, `break`, `continue`, `throw`) with no else is
  written on one line with no label, `if n == 0 then return`, whenever that line is at most 120 columns (a tab counts
  four) and nothing needs a comment there: the block form is for more statements, an else, a declaration or a block
  inside, a comment, a `break`/`continue` that names the if's own label, or a longer line. `maxon rewrite
  --single-line-if <path>` writes the form wherever it applies (docs/SUBSET.md, "The subset").

## 4. Rules of the design

- **The runtime is Maxon source** in `runtime/`, compiled with every program. The intrinsics (raw load and store,
  address arithmetic, DLL import calls) are legal only there. Only drop and copy routines and the entry stub are
  compiler-emitted. `runtime/README.md` has its rules.
- **A release store is no full fence:** a store followed by an acquire load of a word that another thread stores before
  it reads the first takes `storeSequential` (`runtime/heap.maxon`), not `__Raw.storeRelease`.
- **Collections over layout descriptors:** runtime arrays, maps and lists take a descriptor of the element's size and
  layout; only thin typed wrappers are per type.
- **One instance per project:** a project-wide instance table keyed by type arguments, claimed once; the claimer
  lowers it, others reference its symbol. Drop and copy routines are made the same way during generate.
- **Generated parts come from the generators, never by hand:** the parser, tokens and nodes from
  `maxon-bin/syntax/Maxon.g4`; the diagnostics from `maxon-bin/diag/codes.tsv` and `messages.tsv`; the IR records and printer from
  `maxon-bin/ir/ops.tsv`; the x64 and arm64 encoders from `maxon-bin/backend/x64.tsv` and `arm64.tsv`; the ABI layouts from
  `maxon-bin/backend/abi.tsv`; the built-in types from `maxon-bin/ast/builtins_types.tsv`, the runtime's entries from `maxon-bin/ir/runtime_entries.tsv` and the built-in functions from `maxon-bin/ast/builtins_functions.tsv`, `builtins_library.tsv` and `builtins_raw.tsv`. Run
  `.\tools\gate.ps1 generate` after an edit. A generator that is missing is written first, as a module of `tools/gen/`
  (`tools/gen/README.md`), which the gate's step `generators` runs and diffs.
- **The seed must compile `maxon-bin/` against its own release's `runtime/` and `stdlib/`.** A language feature, a built-in or a library API
  reaches `maxon-bin/` only after `.\tools\seed.ps1` (`./tools/seed.sh`) has published a seed that has it and its pin is committed
  (`maxon-bin/AGENTS.md`, "Building and testing"), so the feature is written first without using it, and where the seed's library and the
  tree's differ in something `maxon-bin/` uses, the code writes both spellings: the seed's under `#if bootstrap(true)` and the tree's under
  `#else`, and the commit of the new pin deletes the `bootstrap(true)` branches, since a build by the renewed seed compiles them against a library that no longer has the spelling they name. `runtime/` and `stdlib/` are compiled only by C1 and the compilers after
  it, so they may use a new row, intrinsic or language form in the commit that adds it.

## 5. Testing

- `.\tools\gate.ps1 build` builds `maxon-bin\.maxon\maxon.exe` from the seed; `.\maxon-bin\.maxon\maxon.exe check maxon-bin`, `.\maxon-bin\.maxon\maxon.exe test maxon-bin` and
  `.\maxon-bin\.maxon\maxon.exe fmt --check maxon-bin runtime` are the quick checks, and `.\maxon-bin\.maxon\maxon.exe fmt maxon-bin` fixes the layout.
- A test of a part is a `test 'name'` declaration in a `.maxtest` file of its module's directory, run by
  `.\maxon-bin\.maxon\maxon.exe test maxon-bin/<module>`, a module below `dev/` by `maxon-dev test` (all of them by `test maxon-bin` of `maxon` and `test maxon-bin --program=dev` of `maxon-dev`); add one only when a bug would come back or nothing
  in the corpus covers the feature. A behaviour is a `tests/run/` program, a diagnostic a
  `tests/errors/` program.
- Before a commit, run the focused tests: the cases your change wrote or touched. A change lands through `gate land` (the `land`
  skill), which runs the focused gate; the full gate (`.\tools\gate.ps1 check`) is CI's. Do not commit unless asked.

## Speed: what the first profile found

`maxon-bin\.maxon\maxon.exe check maxon-bin` took 134 s until three things were fixed (now 1.3 s). Profile before guessing:
`.\maxon-bin\.maxon\maxon.exe build maxon-bin --output=bin\prof.exe` writes the executable and its `.mxdbg` sidecar, and
`.\maxon-bin\.maxon\maxon.exe profile run --rate=1000 bin\prof.exe -- check maxon-bin` has it take a CPU profile of itself, a sample
for each millisecond that a thread computes, and prints the report alone on standard output (`=== hot functions (self time) ===`, `=== call tree ===`,
`=== stacks ===`; `--json` or `--folded` for a tool; the program's output goes to standard error). The profile reads the sidecar,
so build without `--no-debug-info`. For callgrind on Linux, `build ... --emit-map` writes `bin\prof.exe.map`, the map of the
code, to run `bin\prof.exe check maxon-bin` under (with `MAXON_PREEMPT=off`).

- Never write `try ... otherwise <fallback>` inside a hash or mixing function: the fallback becomes the hash of nearly
  every key. Keep the operands 32-bit so a product cannot overflow, as maxon's stdlib does.
- A fact every node has belongs in an array indexed by the node; keep `IntMap` and `StringMap` for sparse keys.
- Never copy a record out of a table to read one field: read through the element, or add an accessor that reads in
  place (`ast.declName`, `ast.declLevel`). `IntMap.get` copies its value: a reader takes it in place with `find` and `valueAt` (or `expect`, which panics on a miss).
- Every record value is a heap box in the compiled code, so a copy allocates. Pass by `mutates` or read in place on hot
  paths.
- The backend writes the common case of array, byte-array and string length, element read and write, and push at the
  end in place (`backend.emitCallRuntime`); the runtime entry is only the slow path (panic, growth, insert in
  the middle). Keep those entries' behaviour and the inline code in step, and index or `count()` freely.
- Every other runtime call, and every `alloc`/`free` (a kernel32 heap call), is a real cost: after the second profile
  they are about 40% of a build. Never build an array or a list by pushing one element at a time where `clone()` or a
  read in place does (`ast.cloneTypeArgs`, `ast.typeArgAt`): that one fix was 10% of `build maxon-bin`.
