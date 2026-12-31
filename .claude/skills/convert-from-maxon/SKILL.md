---
name: convert-from-maxon
description: How to port code and tests from the old compiler in git history to maxon with tools/convert/. Use for manual ports, for triaging conversion warnings and for changes to the converter.
---

# Converting from the old compiler

Use `tools/convert/` to port source files from git history (`git show 3837104a4e:<path>`). It rewrites syntax and layout
for maxon and flags constructs that need attention. The old compiler is the reference for behaviour, edge cases and names
except for deliberate differences in `docs/DIFFERENCES.md`.

Fix a conversion in the tool or the compiler, then regenerate the output. Keep the input intact.

**Standard library.** Every file has graduated. Edit these files directly and keep their entries in `stdlib/files.txt`.
The converter uses that listing with `--listing` to decide which declarations other modules need exported.
The gate builds and tests the converter. Ports are manual, including the crypto example in `bench/README.md`.

## Running the tool

The tool lays out what it converts with the compiler's `fmt`, so build `maxon-bin\.maxon\maxon.exe` first (`.\tools\gate.ps1 build`), or name a
compiler in the environment variable `MAXON_COMPILER`, then build the tool itself.
For the commands below, replace `<old>` with the scratch directory holding the source files. Run from the repository's root.

```powershell
maxon-bin\.maxon\maxon.exe build tools/convert --output=bin\convert.exe
bin\convert.exe --out=C:\temp\conv <old>\stdlib\Math.maxon   # one file, to a scratch dir
bin\convert.exe --check <old>\stdlib                          # each warning kind, its count and files
```

- Input: files or directories (directories are walked for `*.maxon` and `*.maxtest`, skipping dot-directories, sorted by path). No path or
  `-` reads stdin and writes stdout. A single file with no flag writes stdout.
- `--out=DIR` (or `-o DIR`) writes each file to `DIR/<path relative to the given directory>`, creating directories.
  Several files need `--out`, `--write` or `--check`.
- `-w`/`--write` rewrites the input in place. Use it on a working copy of a file you want to convert again.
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
- The tool handles `.maxon` and `.maxtest` files; it converts no spec file (see "Spec tests").

## Where outputs go

- A library file belongs in its module under `stdlib/`, including the group directory, for example `stdlib/crypto/chacha/`.
- A compiler component belongs under `maxon-bin/<package>/`, such as the PE writer in `maxon-bin/backend/`.
- Runtime pieces (the command-line splitter, UTF-16 conversion) go to `runtime/`. The old compiler's emitter form (`maxon-bin/Compiler/Runtime/*.maxon`, read with `git show 3837104a4e:<path>`) must be
  rewritten into plain runtime source, so convert, then adapt in the tool or the compiler, not in the output.
- Convert into a scratch directory with `--out`, read the warnings, and copy into `maxon-bin/` only a file that converts
  without a warning (or whose warnings are all for features the plan lands before that package is used).

## Recording where a file came from

Name the old compiler's source file in the commit message.

## Triaging warnings

Each warning is one of two kinds. Decide per message, not per file.

1. **An unsupported construct.** Verify the warning against the compiler and `docs/DIFFERENCES.md`.
   For example, the converter warns about a loop over `graphemes()` because a String itself iterates over grapheme clusters.
   Do not hand-edit the TODO away.
2. **A rewrite the tool should do.** Check for a reserved word used as a name,
   a layout the formatter rejects, or a shape `tools/convert/convert.maxtest` does not
   cover. Fix `tools/convert/`, run `maxon-bin\.maxon\maxon.exe test tools/convert`, then regenerate. Add a `convert.maxtest` case only when the
   construct is not covered or the bug would come back.
   Many files that get a warning for the same construct mean a tool fix, not many edits.

**The converter and `maxon fix` split the work.** `tools/convert/` makes every rewrite that the tokens of one file decide, and
holds no table of types. A rewrite that needs a type, a range or an ownership fact (a bare number given a range, an
`append` of a String, a value that must be cloned or consumed) is `maxon fix`'s: a fix of the compiler with a `tests/fix`
pair, never a rule of `tools/convert/`. A conversion is `convert`, then `maxon qualify`, then `maxon fix`. A bare `int` is
written as it was, with no rewrite and no warning, and so is everything a type would decide in the Maxon source of a
literal: the tool brings a literal's program to the current syntax and layout only.

When the language changes, check the affected input with `--check`. A warning for a feature that works is a bug in the tool.
After converting a multi-module project, run `maxon qualify <dir>`. The converter works one file at a time and leaves
another module's names bare where maxon requires them qualified.

## Spec tests

The spec tests are `specs/*.md`. Each is front matter, prose, then a
`## Tests` section of `<!-- test: name -->` followed by optional directive comments, a ```` ```maxon ```` block (several
files when it holds `// --- file:` markers) and its expected result in ```` ```exitcode ````, ```` ```stdout ````,
```` ```stderr ```` or ```` ```maxoncstderr ```` (a compile error, with `<fragment>:L:C` positions) blocks. The format is
maxon's `docs/SPECS.md`.

`specs/` holds them, and they are **edited directly**, as any test is:
no step of the gate converts or rewrites a spec file. A language change
that makes a listed test wrong edits that test in its file, never a skip line (the runner reads none but
one that names the filed issue a case waits on) and never
`specs/passed.txt`, which `.\tools\gate.ps1 specs --record` writes again. `maxon-dev.exe spec-test specs` runs them
(docs/COMPILER.md "Tests"). The runner holds a `maxoncstderr` block to the compiler's diagnostics exactly, so a block
of maxon's text stays until it is minted: `maxon fix` writes the compiler's text into the block of a test whose fixed program reports its
codes in order, and `maxon-dev spec-test <file.md> --update-errors` does the same for any test that fails only for the text; a block
that lists other codes is fixed in the program, and no line marks its positions as moved.


## Finish

Before a commit, `.\tools\gate.ps1 check` passes: it writes the generated files again first, then runs every check and stops at the
first failure. Commit only when asked, on `main`. A change to what the converter does updates the line of `docs/COMPILER.md` that describes it.
