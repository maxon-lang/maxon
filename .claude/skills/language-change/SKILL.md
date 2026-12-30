---
name: language-change
description: Checklist for changing maxon's language — a keyword, syntax, layout, a rule or a diagnostic — across the grammar, maxon-bin/, runtime/, the seed and the converter (tools/convert/). Use for any edit to Maxon.g4 or to what programs may say, however small (for example renaming `is` to `implements`).
---

# Changing the language

A language change reaches the grammar, the checker's messages, every program that uses the construct (corpus,
`maxon-bin/`, `runtime/`, the program generator), the converter, and the docs. Work through the list; skip a step only when
it clearly does not apply.

The compiler is `maxon-bin/`, built from the seed (`maxon-bin/AGENTS.md`, "Building and testing"): the seed builds C1 against its own
release's `runtime/` and `stdlib/`, and C1 builds every compiler after it against the tree's. The seed has the old language, so a change
that `maxon-bin/` must follow takes two commits: first the compiler accepts the new form while `maxon-bin/` still uses the old one, and
`.\tools\seed.ps1` (`./tools/seed.sh`) publishes a new seed; then `maxon-bin/` moves to the new form in the commit of its pin, and the
old one goes. `runtime/` and `stdlib/` are compiled only by C1 and the compilers after it, so they may use a new row, intrinsic or
language form in the commit that adds it. A change that `maxon-bin/` does not use needs no new seed, a change of a layout that the code
a compiler makes shares with the runtime (a String's two words) included. `maxon-bin/` may use a library API only once a seed's library
has it; where the seed's library and the tree's differ in something `maxon-bin/` uses, the code writes both spellings, the seed's under
`#if bootstrap(true)` and the tree's under `#else`, and the commit of the new pin deletes the `bootstrap(true)` branches, since a build by the renewed seed compiles them against a library that no longer has the spelling they name.

## 0. Look at current maxon first

maxon is compatible with the old compiler except for deliberate language changes. Before
choosing a spelling, rule or message, see how maxon does it, and follow maxon unless the change is deliberate:

- Syntax: `Grep` the construct in `docs/BNF_SYNTAX.md` and `docs/LANGUAGE_REFERENCE.md` (the reference is ~420 KB:
  search it, never read it whole). Stdlib and `specs/` show real usage; the parser is `maxon-bin/syntax/` (the old compiler's source is `maxon-bin/Compiler/` as of the commit before the cutover (`git show 385da0e54d^:<path>`) for how the old parser did it).
- Codes and messages: `maxon-bin/diag/codes.tsv` and `messages.tsv`; the old compiler's registry is `git show 385da0e54d^:maxon-bin/Compiler/ErrorCodeRegistry.maxon`.
- A deliberate difference goes in docs/DIFFERENCES.md "Where it differs from Maxon" in the same change. Where maxon code is not
  converted, it is still the reference for behaviour, edge cases and names.

## 1. Programs first, while the old syntax still lexes

- **A keyword rename:** run the token-aware rewrite before touching the grammar. It covers the corpus, `maxon-bin/`,
  `runtime/`, and the code spans and untagged or `maxon` blocks of the docs:

  ```powershell
  .\tools\gate.ps1 build ; .\maxon-bin\.maxon\maxon.exe rewrite --keyword=old=new tests maxon-bin runtime docs
  ```

  It changes only keyword tokens (not names, labels, comments, string text or Markdown prose) and names what it could
  not lex but that contains the word: fix those by hand. It refuses once `old` is no longer reserved. Rewriting
  `maxon-bin/` and `runtime/` belongs to the second commit (see above).
- **A layout change** (spaces, joins, indentation, blank lines, comments) is a change of the formatter's normal form, and
  the compiler checks none of it: change `gapBefore`, the `BlankRule`/`BlankFault` machinery (`lineFault`, `endFault`) and
  `directiveTabs` in `maxon-bin/syntax/parser.maxon` (or `Maxon.g4`'s `noSpaceBefore`/`^`), and `Formatter` in
  `maxon-bin/syntax/format.maxon`. Then `fmt .` rewrites every program in the new form and `fmt --check .` holds the tree:

  ```powershell
  .\tools\gate.ps1 build ; .\maxon-bin\.maxon\maxon.exe fmt . ; .\maxon-bin\.maxon\maxon.exe fmt --check .
  ```

  `fmt` over a directory leaves alone a file that does not parse, and lists it. A rule that must stay an error (indentation,
  one statement per line, labels, directives at the start of their line) is not layout: it is the grammar's, and its
  diagnostic is the parser's generic `E2010` or the lexer's `E2001`.
- **Other syntax changes:** no tool yet. Edit by hand, or write a throwaway script in the scratchpad (a reusable one
  is a command of the compiler or of the gate, `tools/gate/`). Match on declaration shapes, never bare words,
  and read the diff for prose hits in `.md` files.

## 2. The grammar and what it generates

- Edit `maxon-bin/syntax/Maxon.g4`, then `.\tools\gate.ps1 generate`. Never edit a `*_gen.*` file.
- That regenerates, by `tools/gen/grammar`, `maxon-bin/ast/nodes_gen.maxon` (`nodes.maxon`), `maxon-bin/syntax/tokens_gen.maxon`
  (`tokens.maxon`), `maxon-bin/syntax/parser_gen.maxon` (`parser.maxon`) and the keywords the converter reserves
  (`tools/convert/reserved_gen.maxon`, `reserved.maxon`), and with `maxon-bin/syntax/keywords.tsv` the editor's grammar
  (`vscode-extension/syntaxes/maxon.tmLanguage.json`, `textmate.maxon`): a new keyword gets its row and class there, or generation
  fails naming it, and a name the parser reads as a word in one place gets a `contextual` row naming that place. The gate's step
  `generators` fails when a checked-in generated file is
  stale.
- `maxon-bin/`'s hand-written code that uses the construct is rewritten with step 1's tools (`rewrite`, `fmt`) or a script,
  so it compiles under the new grammar. A `maxon-bin/` file that the converter produced is regenerated by it, never
  hand-edited.

## 3. Words the compiler says

- Grep `maxon-bin/check` (and `maxon-bin/resolve`, `maxon-bin/ir`) for messages that spell the old syntax as a fix:
  `grep -rn "'[^']*old[^']*'" maxon-bin --include=*.maxon`. Diagnostics name the fix, so they quote syntax often.
- Identifiers named after a keyword (`convMutates`): rename them too, so the code reads like the language.
- A new diagnostic takes maxon's code and message text where maxon has one (the old compiler's `ErrorCodeRegistry.maxon`). A code with no
  maxon equivalent takes a number the registry does not use: check with
  `git show 385da0e54d^:maxon-bin/Compiler/ErrorCodeRegistry.maxon | grep -n '"E3xxx"'` before adding its row to
  `maxon-bin/diag/codes.tsv` (and its text to `messages.tsv` where maxon words it), then `.\tools\gate.ps1 generate`. A
  deliberately different message or code goes in "Where it differs from Maxon".

## 4. Programs built as text

- The program generator (`maxon-bin/dev/fuzz`) spells each keyword it writes through one named constant
  (`maxon-bin/dev/fuzz/keywords.maxon`), so a rename edits that constant.
- Anything else that builds Maxon in strings (the self tests, the generators' tests over tiny grammars): grep for
  the old form; the tests catch what grep misses.
- **A new form that holds or borrows a value fills its row in the tables of forms** (`maxon-bin/dev/fuzz/heldforms.maxon`,
  `collectionforms.maxon`, `functionforms.maxon`): a new kind of expression, a new place that keeps a value, a new way to end
  or change one, a collection that lends. The build or a test stops where a match has no answer for it; answer each cell by
  what `docs/SUBSET.md` says, never by what the check does today.

## 5. The converter

The converter (`tools/convert/`, a Maxon program of its own) ports code from the old compiler to maxon (`maxon-bin\.maxon\maxon.exe build tools/convert
-o bin\convert.exe`, then `bin\convert.exe [--write] [--check] [--out=DIR] [<path>...]`; it lays out its output with
`maxon.exe fmt`, so build the compiler first). Its rules are in `tools/convert/*.maxon`, tested by `tools/convert/convert.maxtest`:

- Converting maxon code must produce the new form: add or change the rule for the construct (`transformStmtAndExpr`,
  `transformFunctionHeader`, `transformTypealias`, the header transforms, `isReservedWord`, `renderFallbackLayout`).
- A change that makes maxon match the old compiler removes the rule that rewrote it, and its test case. Convert must leave
  what now matches maxon alone.
- Update the affected case in `tools/convert/convert.maxtest`, then `maxon-bin\.maxon\maxon.exe test tools/convert`.

## 6. Tests

- Minimal testing: add a test only when a bug would otherwise come back or nothing in the corpus covers a feature.
  A new rule or diagnostic does not need its own test by default; when one is added, an error test carries
  `// expect-error: CODE at L:C` and a behaviour test goes in `tests/run/`.
- Test files named after the old syntax (`generic-mutates-argument-is-a-let.maxon`) are renamed with `git mv`.
- The spec tests (`specs/*.md`) are edited directly, as any test is: a spec test that the change makes wrong is
  rewritten in its file to the new form (a tool for many files), or deleted from it when the language no longer has what it
  tests (the commit message names the test and says why); no skip line leaves it out. Never edit `specs/passed.txt` for it: `gate specs
  --record` writes the list again. No conversion writes `specs/`.

## 7. Docs

- `docs/SUBSET.md`: the subset, layout, examples, reserved words; `docs/DIFFERENCES.md`: where it differs from Maxon; `docs/CLI_REFERENCE.md`: commands.
- `docs/regions.md` when the memory model's syntax changes.
- Reread every edited prose line: articles ("a `mutable`", not "an `mutable`") and English uses of the word are the
  usual mistakes.

## 8. Finish

A change to a soundness rule gets the adversarial review of the `land` skill ("The order of a landing", step 1)
before it lands.

```powershell
.\tools\gate.ps1 check --update-positions
```

It runs every check (docs/COMPILER.md "Tests"), stopping at the first failure; the corpus step receives the arguments.
`--update-positions` moves `expect-error` positions that a change of line length shifted; read what moved. Before a
commit, `.\tools\gate.ps1 check` passes. Commit only when asked, on `main`.
