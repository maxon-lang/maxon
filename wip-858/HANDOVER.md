# Handover of maxon#858: the fuzzers generate programs of two modules

**The first landing is ready and has NOT landed.** The branch is two commits over main:

1. "Fuzz programs of several modules, each held to the same program written as one": the lane, whole. It is what lands.
2. This directory, which never lands: delete it with the work that uses it.

**To land the first commit**, on a host that can download VS Code (the step `driver tasks` runs the extension's end-to-end suite, and
update.code.visualstudio.com is not reachable from a cloud VM): take a branch at the first commit, not at this branch's tip, run
`npm ci` in `website/` and `vscode-extension/`, then `./tools/gate.sh land`. A cloud VM ran the focused gate over it with
`--skip="driver tasks"`; the two tasks of that step that ran before the download, `build` and `build-extension`, passed.

| File | What it is |
|---|---|
| `ruling.md` | the design ruling the work follows, with what it refused |
| `plants/p1.patch` | the link names of b8f999c8 (#854) undone |
| `plants/p1b.patch` | the same, and the stop on one symbol of two bodies switched off, so that programs run wrong instead |
| `plants/p2.patch` | 6f45641f undone: a stub is named by the module that asks for it |
| `warm/moduleedits.maxon`, `warm/modules-stub.patch` | a draft of the warm build's edits. NEVER COMPILED OR TESTED |

## Done, in the first commit

The lane `fuzz --modules`: `maxon-bin/fuzz/modules.maxon` (generator), `maxon-bin/driver/fuzzmodules.maxon` (judge), its gate step
"fuzz modules" and its nightly job `fuzz-modules`. Each plant fails at seed 1. The issue's "done when" is met; its "expected" list is not.

## Next, in this order

1. **Border shapes**, in `fuzz/modules.maxon`: defaults, constants and closures of one module used in another, and lent places beyond the
   shape `lends`. None of the first three is written. Each is a `ModuleShape` with a renderer that differs between the forms in naming
   alone. A closure or coroutine of another module's function is judged by its published facts, which is what these must reach.
2. **The shape `coroutine` is weak**: it fails p2 in 1 of 20 programs of that shape alone (seed 10). p2 needs one generic body that both
   sides build; draw that always.
3. **The warm build** (`ruling.md`, point 3). `ModulePrograms` gets `edited`, the split program after one edit. The split build that is
   compared with the interpreter fills a cache of the worker's own; the edited program is built on it and with no cache, and the two
   executables must be equal byte for byte. First show that the cache is taken for a program in memory: a cache that is silently off
   passes and tests nothing, so the lane must fail when the warm build hits no entry. Its plant is the cache part of b8f999c8 (a called
   function named in a module's summary without its module, `driver/cache.maxon`), which is not made yet. In the draft the module `relay`
   makes thin calls to `left` and `right`, and the edit exchanges them, changes a body, a constant or a default.
4. **Not part of #858**: a second module in `fuzz --ownership` (`wip-839/HELD.md` on `wip/held-839`). `fuzzjudge.unitAt` finds a unit by
   its line alone, and would need the file too.

## Learned

- **The loader.** `driver/fuzz.maxon` `discoverGenerated` is the one place that makes a project of a generated program: one file through
  `project.discoverSourceInto`, several through `project.discoverFilesInto` at the root `<generated>` with `SourceFiles.whole`. Staging
  goes between discovery and `project.parseModules`; `loadFilesInto` parses too early for that.
- **Native.** `compileDiscovered` takes the same discovered project. `nativeRuntime` gives no cache directory; tests switch a cache on with
  `takeCache` (`driver/cache.maxon`), and `cache.maxtest` compares a rebuild after an edit with an uncached build.
- **A plant** is a worktree outside the checkout: `git worktree add --detach <dir> HEAD`, copy `.bootstrap/` into it,
  `git apply --3way <patch>`, `./tools/gate.sh build`, then its `maxon-bin/.maxon/maxon fuzz --modules --native --count=60`.
- **A kept directory** is reproduced by `maxon interp` or `maxon build`; `maxon run` runs tasks only.
- Words of the language that a generator writes are spelled only in `fuzz/keywords.maxon`.
- Reported by an agent and not looked into: `0.5 as Ratio` is E3057, where docs/SUBSET.md is said to call a fitting constant legal.
