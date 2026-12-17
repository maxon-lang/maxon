---
name: convert-from-maxon
description: How to pull code and tests from the old compiler's checkout into minimaxon with the converter (tools/convert/). Use when bringing a stdlib file or a self-contained maxon-bin piece into maxon-bin/, when triaging convert warnings, or when changing the converter itself.
---

# Converting from maxon

Maxon code and tests come through the converter (`tools/convert/`, a Maxon program of its own), not by hand (plan, "Reuse"). The converter rewrites maxon's syntax and
layout into minimaxon's and marks what minimaxon cannot say. Where a piece is not converted it is still the reference
for behaviour, edge cases and names, unless the difference is a deliberate change recorded in docs/DIFFERENCES.md "Where it differs
from Maxon".

Converted files are regenerated from the maxon repository and never hand-edited. A needed change goes to the tool (or,
for a missing feature, to `maxon-bin/`), then the file is regenerated.

**Graduation.** Conversion is part of implementing a file, not an ongoing process. When a converted file of `stdlib/` is
complete (it has every name of maxon's file that minimaxon can have, and what its specs still fail is outside it) it
graduates, one group directory at a time: write `graduated` at the end of its line of `stdlib/files.txt`. From then on the
file is hand-edited and the regeneration neither converted, wrote nor compared it again (every file has graduated, and the
regeneration of `stdlib/` is gone: `gate stdlib` now writes only the curves' `CombTables.maxon`); keep its line in the listing, since `tools/convert/library.maxon` reads the listing as the files
converted and present, and a file that left it makes the files still converted over-export. Landing a graduation also
deletes each conversion rule keyed to a type or function name whose last converted user has graduated (with its test in `tools/convert/convert.maxtest`),
and the docs that describe it (docs/COMPILER.md "The standard library", AGENTS.md); prove the library's IR is unchanged (`build
<program> --emit-ir` before and after, on a program that reaches every module of the group) and that the spec step loses no
test. A file that was split by `stdlib/split.txt` graduates with its other half (`String.maxon`: `text/string/String.maxon`
and `core/String.maxon`; `Array.maxon`: `collections/array/Array.maxon` and `core/Array.maxon`; `FilePath.maxon`: `system/filepath/FilePath.maxon` and
`core/FilePath.maxon`; `Subprocess.maxon`: its `Pid` went to `system/process`; the routes stay in the table as the record of the
layout, and no run reads it any more: the converter's `--split` went with the last file that had a route), and a side file that only existed to survive the
regeneration is folded into the file of the type it extends (`String`'s `Comparable` and iterator in `core/String.maxon`,
`split` in `text/string/String.maxon`, `trim` by a `CharacterSet` in `text/characterset/CharacterSet.maxon`, `Array`'s
`Cloneable` and element-wise `equals` in `core/Array.maxon`, `TcpClient`'s keepalive, readiness and sending in
`net/net/TcpClient.maxon`, `TcpListener`'s readiness in `net/net/TcpListener.maxon` and `Pid`, the side file that the split of
`Subprocess.maxon` wrote to `system/process`, in `system/process/Process.maxon`), with every declaration and comment. A helper file that only
the graduated group's modules use graduates with it (`_helpers/slotScan.maxon`, used by `map` and `set`). A generated file
of a graduated group (`crypto/curves/CombTables.maxon`) stays generated and
compared. Never convert a graduated file again: to bring in what maxon changed, read maxon's file and edit the graduated
one. To find the rules that a graduation leaves without a user, turn a candidate rule off in `tools/convert/`, build it again and
convert the files that stay converted and the specs: a rule whose removal changes neither is dead once the files have
graduated. Search for the names, not only the rules: the entries of a table (a name in
`extendedBuiltinRecords`, `extendedBuiltinEnums`, `builtinParamTypes`, `localsHidingModules`, `fileEndings`, which went with `File.maxon`, `FilePath.maxon` and `HeapStats.maxon`, as did `dropUnprovidedMembers` and the tables of the built-in's methods and of the library's raw members that only it read (`builtinMethods`, `libraryRawMembers`, which builtingen wrote); the rule that exported a helper's `public` and kept the codec's names `public` went with `httpHelpers.maxon`, and `Process` of `extendedBuiltinRecords` and the rule that left out a conditional region of built-in names (maxon's `ExitCode`) with `Process.maxon`; `renameBesideBuiltins` (the file's side of the `Mx` prefix), `namesHidingModules` (a field named `stream` is `which`) and the `toString().cstr()` of a path went with `Subprocess.maxon`, while the program's side of the prefix, `typeNamesHere`, `rewriteWithIterator` and `spawnedTypeAfter` stay for the spec conversion): search `tools/convert/` for each name the graduating files
declare, delete the entries, and prove that converting what stays (each file of `files.txt` that has not graduated, with
`--listing`) and the spec conversion (`--specs`) write the same bytes before and after, (an entry the spec conversion needs stays:
`CivilDate` of `unsupportedExtensionTargets`, `typeNamesHere`, and, found by turning each off and comparing the spec conversion,
`rewriteFileBuffers` with `fileCallLabels` and `dropRawBufferCasts`). A rule that has no user left but that is not keyed to a name
(`dropBuiltinDeclarations`, `dropLiteralMarkers`, the cases of `library.maxon`) is a general rule of the tool and stays. The groups `crypto/`, `text/` and
`collections/` have graduated, and so have the files at the library's root (the `core`'s `Interfaces.maxon`, `Hash.maxon`,
`Hasher.maxon`, `PrimitiveExtensions.maxon` and `StringHash.maxon`, `_helpers/ByteOrder.maxon` and `math/Math.maxon`), and
the complete files of `system/` (`Clock.maxon`, `Sleep.maxon`, `Directory.maxon`, `Process.maxon`, `Subprocess.maxon`,
`osErrorCodes.maxon`, `fileWriter.maxon`), and `net/` (`urlHelpers.maxon`, `URL.maxon`, `TcpClient.maxon`,
`TcpListener.maxon`, `httpHelpers.maxon`), and so have `File.maxon`, `FilePath.maxon` (with `core/FilePath.maxon`,
the core's half) and `HeapStats.maxon` of `system/`, and maxon's `helpers/string/unicodeCategory.maxon` and `helpers/string/grapheme.maxon` (in
`text/characterset` and `text/unicode`): `HttpClient.maxon` of `net/http/` and the TLS helpers of `net/tls` (maxon's `helpers/tls`) have graduated too: what is still
converted is `Testing.maxon`, of which only `TestFailure` is kept (`providedDeclarations`). `split.txt`'s routes of the graduated
files (`String.maxon`, `Array.maxon`, `FilePath.maxon` and `Pid` out of `Subprocess.maxon`) stay as the record, and nothing reads them. A rule can have a user that only shows when
the spec conversion is run too (`dropBufferCStrings`, which `Process.maxon` needed and a spec test still does, and
`rewriteWithIterator`, which `Subprocess.maxon` needed and `FilePath.maxon` and many spec tests still do): run both.

## Running the tool

The tool lays out what it converts with the compiler's `fmt`, so build `maxon-bin\.maxon\maxon.exe` first (`.\tools\gate.ps1 build`), or name a
compiler in the environment variable `MAXON_COMPILER`, then the tool itself (the gate builds it the same way, once in each run that
converts). `<old>` below is the root of the old compiler's checkout. Run from the repository's root:

```powershell
maxon-bin\.maxon\maxon.exe build tools/convert --output=bin\convert.exe
bin\convert.exe --out=C:\temp\conv <old>\stdlib\Math.maxon   # one file, to a scratch dir
bin\convert.exe --check <old>\stdlib                          # each warning kind, its count and files
```

The conversion of `stdlib/` ended at the cutover, when its last file graduated: nothing regenerates the library from maxon's,
and a file brought over from git history is converted once into its module (the module's directory under `stdlib/`, group
directory included: `crypto/chacha`), finished by hand and committed as hand-edited source.

- Input: files or directories (directories are walked for `*.maxon` and `*.maxtest`, skipping dot-directories, sorted by path). No path or
  `-` reads stdin and writes stdout. A single file with no flag writes stdout.
- `--out=DIR` (or `-o DIR`) writes each file to `DIR/<path relative to the given directory>`, creating directories.
  Several files need `--out`, `--write` or `--check`.
- `-w`/`--write` rewrites the input in place. Never point it at the maxon repository; it is for files already in
  minimaxon (for example a file converted earlier that the tool now converts differently).
- `--check` writes nothing and exits 1 if any file would change or warned (exit 2 is a usage error). It cannot be
  combined with `--write` or `--out`. On stdout it prints one line per kind of warning (its message): the count, the
  number of files it appears in, then the message, most frequent first, and last how many files would change. Each
  warning still goes to stderr, so `2>$null` leaves the summary, the list of what blocks the most files.
- Warnings go to stderr as `file:line: warning: message`; the same message is left in the output as an inline
  `// TODO: message` comment on that line, so a converted file shows what blocks it.
- The output is passed through the compiler's strict formatter (`fmt`). If the formatter rejects it, the unformatted
  candidate is written (`ConvertResult.formatted` is false); treat that as a failure to fix in the tool, not as a file to keep.
- A string or byte-string literal that holds Maxon source (more than one line, the first code line starting at column 0
  with a declaration's word), a test's document among them, is converted as a program is, syntax and layout, and written
  back into its literal. Its warnings go on the literal's line, never into its text, as do the notes that say which of its
  lines moved or changed, so a case that asks a position of it is checked. A rewrite reaches a literal's source only when
  the current language refuses the form as written for every program; being decidable from the tokens is not enough, so
  any other form keeps the bytes the case wrote. The type names a file's literals declare are read from all of them
  together, as a program's files are. A literal that does not parse after the
  conversion (one the case means to be a syntax error, or a piece the program joins to another), one built by
  interpolation, one with an escape the tool does not read and one that holds a carriage return (which the current
  language refuses in source) are left as written, with a warning that says which.
- Without `--specs` the tool handles `.maxon` and `.maxtest`; `--specs` converted maxon's spec files, and is no longer run (see "Spec tests").

## Where outputs go

- A stdlib file or a self-contained `maxon-bin/` piece goes under `maxon-bin/<package>/` (for example the PE writer and x64
  tables to `maxon-bin/backend/`, the diagnostic messages to `maxon-bin/diag/`, `stdlib/collections/map/Map.maxon` in place of `maxon-bin/table/`).
- Runtime pieces (the command-line splitter, UTF-16 conversion) go to `runtime/`. maxon's emitter form (`maxon-bin/Compiler/Runtime/*.maxon` of the old compiler, in the reference checkout `../maxon-old` that `maxon-bin/AGENTS.md` describes) must be
  rewritten into plain runtime source, so convert, then adapt in the tool or the compiler, not in the output.
- Convert into a scratch directory with `--out`, read the warnings, and copy into `maxon-bin/` only a file that converts
  without a warning (or whose warnings are all for features the plan lands before that package is used).

## Recording where a file came from

Name the maxon source file in the commit message.

## Triaging warnings

Each warning is one of two kinds. Decide per message, not per file.

1. **A feature minimaxon lacks.** The messages say "not supported in minimaxon": floats, tuples, closures,
   default parameters, `static let`, `test` declarations, `#if`, union errors, `default throws`, `if try`, a block
   handler (`otherwise (e) 'label'`) inside brackets, iterator `for` loops, byte strings, `CharacterSet` and a trim of one, format
   specifiers, array/map literals, capabilities, `extends`, and so on. docs/DIFFERENCES.md "Where it differs from Maxon" lists what
   minimaxon still lacks and what it spells differently on purpose; the converter rewrites the second and warns of the
   first, and nothing else. Leave the file out, or skip
   that test, until the feature lands in `maxon-bin/`'s plan. Do not hand-edit the TODO away.
2. **A rewrite the tool should do.** The construct exists in minimaxon in another form, or the tool misses it: a
   reserved word used as a name ("rename it"), a layout the formatter rejects, a shape `tools/convert/convert.maxtest` does not
   cover. Fix `tools/convert/`, run `maxon-bin\.maxon\maxon.exe test tools/convert`, then regenerate. Add a `convert.maxtest` case only when the
   construct is not covered or the bug would come back.
   Many files that get a warning for the same construct mean a tool fix, not many edits.

**The converter and `maxon fix` split the work.** `tools/convert/` makes every rewrite that the tokens of one file decide, and
holds no table of types. A rewrite that needs a type, a range or an ownership fact (a bare number given a range, an
`append` of a String, a value that must be cloned or consumed) is `maxon fix`'s: a fix of the compiler with a `tests/fix`
pair, never a rule of `tools/convert/`. A conversion is `convert`, then `maxon qualify`, then `maxon fix`. A bare `int` is
written as it was, with no rewrite and no warning, and so is everything a type would decide in the Maxon source of a
literal: the tool brings a literal's program to the current syntax and layout only.

Stage 1.2a realigned minimaxon with maxon: the syntax (`implements`, bare alias type arguments, quoted labels,
`panic` of a string, keyword argument labels), error `throws`, `try ... otherwise`, the built-in names and the
module visibility all match, so the tool neither rewrites nor warns about them. When a stage lands a feature or changes
a spelling, re-run `--check` over `stdlib` and remove the rule or the warning for what now matches; a warning for a
feature that works is a bug in the tool.

`--check` over a whole tree is the to-do list: its summary shows which missing feature blocks the most files. After
converting a multi-module project, run `maxon qualify <dir>`: the tool works one file at a time and leaves another
module's names bare as Maxon writes them, where minimaxon requires them qualified.

## Spec tests

The spec tests are `specs/*.md`. Each is front matter, prose, then a
`## Tests` section of `<!-- test: name -->` followed by optional directive comments, a ```` ```maxon ```` block (several
files when it holds `// --- file:` markers) and its expected result in ```` ```exitcode ````, ```` ```stdout ````,
```` ```stderr ```` or ```` ```maxoncstderr ```` (a compile error, with `<fragment>:L:C` positions) blocks. The format is
maxon's `docs/SPECS.md`.

`specs/` holds them as they were converted up to the cutover, and from then on they are **edited directly**, as any test is:
no step of the gate converts or rewrites a spec file, and the converter's `--specs` mode is no longer run. A language change
that makes a listed test wrong edits that test in its file (or skips it there, `<!-- skip: reason -->` after its marker), never
`specs/passed.txt`, which `.\tools\gate.ps1 specs --record` writes again. `maxon.exe spec-test specs` runs them
(docs/COMPILER.md "Tests"). The runner holds a `maxoncstderr` block to the compiler's diagnostics exactly, so a converted
block is maxon's text until it is minted: `maxon fix` writes the compiler's text into the block of a test whose fixed program reports its
codes in order, and `maxon spec-test <file.md> --update-errors` does the same for any test that fails only for the text; a block
that lists other codes is fixed in the program or skipped, and no line marks its positions as moved.


## Finish

Before a commit, `.\tools\gate.ps1 check` passes: it writes the generated files again first, then runs every check and stops at the
first failure. Commit only when asked, on `main`. A change to what the converter does updates the line of `docs/COMPILER.md` that describes it.
