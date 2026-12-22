# Ruling for maxon#858: fuzzing across modules

1. **A new lane, `fuzz --modules`.** Refused: changing generator.maxon or lends.maxon.

2. **One type for a generated program.** `fuzz.GeneratedProgram` holds `files`, each a relative path and a text, `main.maxon` first.
   A one-module program is one file.
   - One driver function makes the project from it, for the interpreter and for native builds alike (today loadedGenerated and
     compareNative decide it separately). One file goes through the one-file discovery; several through discoverFilesInto /
     compileFilesWith at root `<generated>` with `SourceFiles.whole`, as driver/spec.maxon does.
   - Staging is decided once, by `FuzzLane.stagesInLibrary()`: every existing lane stages as today; `--modules` does NOT stage:
     it is compiled as a user's project is.
   - Keep, fail and runChunk write a program in its own form: `seed<N>.maxon` for one file, a directory `seed<N>/` (main.maxon,
     left/left.maxon, ...) for several, which `maxon run` reproduces. The one-module twin is kept as `seed<N>-joined.maxon`, an
     edited program as `seed<N>-edited/`.
   - `--dump` and the printed report write each file under the spec's `// --- file: <path>` marker, numbered per file.
   Refused: a second source type; a joined file inside `seed<N>/`; staging the lane in the library.

3. **The warm build** (a later piece). The split program is built natively into a cache directory of the worker's own, registered with
   shared.scratches; one drawn edit is applied; it is built warm (takeCache on that directory) and clean (no cache). The two executables
   must be equal byte for byte; where they differ both are run and the fault names the first offset and the two outputs.
   Edits: a call moves between two modules' functions of one name inside a thin function another module copies; one side's body
   changes; a constant or a default changes.
   Refused: comparing only the output; the user's cache store.

4. **Shapes.** A program has main, left and right, plus `shared` when a shape needs a module both build from. The twin renames each
   clashing name by its side (`LeftShape`, `leftWeight`). One drawing and one renderer serve both forms; only the naming differs.
   Refused: a renderer that branches on the form beyond naming.
   For b8f999c80 (#854):
   - left.Shape and right.Shape (interfaces) boxed for one value;
   - extensions of both by one module;
   - casts told apart: `Box with` each; `Source with Count` against `Source with String`; two function typealiases of one shape;
     mutating and plain closures; two modules' float typealiases (also inside Option, array, tuple and frozen);
   - left and right each extending int or float, called through a bound in `shared`;
   - an integer typealias of one name and range (the cast between them stays legal).
   For 6f45641f7:
   - left and right each boxing one `shared` type whose method `returns borrowed` behind one interface;
   - each widening one type to `Bag with (Integer, Cursor with Integer)`;
   - each declaring its own conformance for the widened result;
   - each starting a coroutine of one `shared` function that is lent a byte.

5. **Where it runs.** Gate step "fuzz modules": `fuzz --modules --native --count=<n>`, n measured to take no longer than "fuzz
   ownership" (about 100 expected). Nightly: a job of its own, `fuzz-modules`, 10,000 seeds sharded, under 60 of its 120 minutes.
   Refused: adding the lane to an existing nightly job.

6. **Refusals.** The lane aims at none: any compile error of the split, the twin or the edited program fails the run, naming a form
   accepted where the other is refused; so do an internal error, and interpreter against native or split against twin disagreeing in
   output or exit code. A timeout is kept, as in other lanes. No list of aimed refusals and no accepted-share check.
   Refused: excusing any code.
