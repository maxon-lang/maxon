## Summary

- Verdict: PAUSED, unfinished. `maxon-dev compare` with the ownership generator builds and runs; no planted rule has
  been tried, and there are no tests and no documentation yet.
- Branch `wip/1111-compare`. Commits: 6f57063522, 4831b5ec57, then an empty commit that marks the pause. Tree clean.
- Files: `maxon-bin/dev/compare.maxon`, `comparison.maxon`, `fuzz/compareown.maxon`, `fuzz/compareown.txt`,
  `fuzz/repair.maxon` (new); `devcommands.maxon`, `casecompiler.maxon` (changed).
- Cases: none added to any suite.
- Runs (logs in the scratchpad): check of the development program `1111-check.log` exit 0; `gate build --dev`
  `1111-build.log` exit 0; `compare --seed=800 --count=100` `1111-run.log` exit 0, no finding; expectations of seeds
  1..2000 against `maxon check`: 976 written to be accepted all accepted, 1024 written broken all refused. A longer
  run over 14000 seeds was stopped at the pause and has no result.
- Last build: of 4831b5ec57's sources, exit 0, no source edited after it.
- Unrelated defects found: none.
- Claims made without reading: none about the compiler; the three planted edits below are not compiled.

## Command

`maxon-dev compare --base=<path> [--compiler=<path>] [--generator=ownership] [--seed=<n>] [--count=<n>] [--keep=<dir>]
[--dump]`. Exit 0 nothing found, 1 something found, 2 refused or not carried out. About 140 to 160 programs a minute
on 8 cores. Of 2000 seeds 51% are written with a rule broken; of 100 compared, all reached the IR.

## Design

- `dev/compare.maxon`: `CompareGenerator` (:32), the closed set the flag takes, each seed the next of them;
  `ComparedCompiler` (:147), the run's copy of a compiler, its home's directories replaced in what it says;
  `judged`/`answersJudged` (:248, :256), check of both, then build with IR of both where accepted;
  `writtenFate` (:326), the program as written; `repairedRounds` (:348), repair while both refuse alike;
  `differingFate` (:364), reduction that keeps the difference; `comparedRange` (:475), several seeds at a time.
- `dev/comparison.maxon`: `CompilerAnswer` (:7, a compiler that broke differs from every answer), `answerDifference`
  (:62), `Expected` (:75) and `misjudgement` (:113): answers alike and not what the program was written for are the
  findings `valid and refused` and `broken and accepted`. Those two are not reduced: nothing says what a smaller
  program was written to be.
- `dev/fuzz/compareown.maxon`: `OwnedWriter` (:290) keeps the state of every name; `generateOwned` (:1728) writes
  about half the programs with one rule of `OwnedBreak` (:31) broken. `fuzz/compareown.txt` is its library.
- `dev/fuzz/repair.maxon`: `repaired` (:124) takes out what the first error names.

## How a generator is added

A member of `CompareGenerator` with its `libraryFile` and `drawn`; `drawn` gives a `ComparedProgram` (source and
`Expected`). Both matches have no default arm, so a new member fails the build until both are written. The flag's names,
the summary line per generator and the mixing by seed follow from the enum. A generator of programs that must all be
accepted gives `Expected.accepted`.

## What is proven

- The tree's `maxon` and `maxon-dev` answer alike on every program compared so far.
- The generator's expectations held on seeds 1..2000. The three that did not before were all mistakes of the generator:
  a move in a loop after the same iteration assigns the name (lawful, E3102 ends when the name is assigned again), and
  a push to an outer array of destructed values in a loop that then breaks (rightly refused, E3919).

## Left, in order

1. The three planted rules, none tried yet, each in a copy of the sources under `temp/1111/`, built with the tree's
   `maxon`, its `stdlib` and `runtime` beside it:
   - a move in one arm of an `if` is not seen after it (`check/ownership_stmts.maxon`, the `ifStmt` arm of `stmt`:
     take the state of the other path where neither is dead, instead of the join);
   - a `return` in the middle does not ask of a value that must be ended (`leaveByReturn`: skip `requireEnded` for a
     returned literal other than 0, which is what the generated mid returns give);
   - a lend is forgotten at a join (`mergeLists`: leave out `lends.join`). Expected hard to find: a promise is awaited in
     the block that starts it, so two paths lend different things only in a program that is already refused. If it is
     not found, the generator lacks a shape, or the planted edit drops every lend after an `if`.
2. The long check of expectations over more seeds.
3. Tests: `compare.maxtest` (the comparison and the misjudgement on fixed answers), a sample in `fuzzsamples.maxtest`,
   `fuzzwalk/walk.maxtest`.
4. `docs/MAXON_DEV.md`, `docs/COMPILER.md`, two lines in `.claude/skills/land/SKILL.md`, `gate site` if a source of the
   site changed.
5. `generate` if needed, `fmt --check` and lint on the changed files, `waits`, `layers`, `dupes`; then one commit.
