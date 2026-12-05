---
title: Query Spine
description: The memoized queries a compile is made of, how they are keyed, and the rules that keep them linear and sound.
sidebar:
  order: 2
---

A compile is a chain of memoized queries (`maxon-bin/Compiler/Queries.maxon`). A query returns its cached
value when that value is still valid and otherwise computes and caches it. The memos live in the
`QueryDatabase` on a `Project` (`QueryDatabase.maxon`), and a `Project` that compiles more than once — the
language server, the MCP `check` tool, `run`'s cache — reuses them.

## Queries

| Query | Scope | Produces |
| --- | --- | --- |
| `queryTokens` | per file | the file's tokens |
| `queryActiveTokens` | per file | the tokens left once `#if` blocks are resolved; every token consumer reads through it, so the declaration sweep and the parse cannot disagree about a file |
| `queryProgramSignatures` | whole program | the signature index: every declaration in the program, read from tokens |
| `queryParseOps` | per file | the file's parse artifact |
| `FrontEndRun` | whole program | the merged module; every file is parsed before any is merged, and the run advances as the front-end pool's answers arrive |

The inputs are the source files themselves, registered by `fileChanged`. A failed lex is never cached; a
failed `#if` resolution is, so its diagnostic is reported once. A parse is cached whatever it refused: its
artifact carries the regions it abandoned, the refusal that ended it and the diagnostics it recorded, and
every fold that merges the artifact reports them again. The language server reads them from the artifact
too, so a memo hit reports exactly what the parse that filed it did.

## Keys

Memos are keyed by content hash, not by a revision counter: a memo is valid while the hash it was stored
under equals its input's current hash. This needs no coordination between threads. There is no dependency
graph either: each memo names its own inputs in the one function that computes its key
(`QueryEngine.maxon`).

- A file's tokens are keyed on its content hash.
- The signature index and the merged module are keyed on a composite hash of every (path, content hash)
  pair, so renaming a file invalidates them.
- A file's parse is keyed on its content hash, the signature index's own hash, whether bodies are built,
  whether the build instruments for coverage, and the program-wide answers the file is parsed with where
  its own parse answered a question otherwise.

The signature index's hash covers declarations, not sources. Editing a function's body moves only that file's
content hash, so only that file re-parses; editing a return type moves the index hash, and every file
re-parses. The index also carries a few facts derived from bodies, which ride its hash too.

### Mix what a reader copies

A fact rides the signature index's hash if and only if changing it changes what *another* file compiles to
while that file's own bytes stay put. The hash keys every parse, so each extra fact makes more edits re-parse
the whole program, and each missing one lets a stale parse survive.

- A `let` constant's value is copied into every reader as a literal, so the value rides.
- A parameter default's expression does not ride: a caller emits a call to the default's helper, the same
  bytes whatever the expression. The helper's return type and the parameter's name and presence do.
- An interface body's private type aliases do not ride: no parse copies them, and their one consumer, the
  conformance check, memoizes nothing.

Mixing more than readers copy is sound and wrong: every keystroke would re-parse the program.
`verify-warm-rebuild` pins this with paired probes that expect opposite re-parse counts.

## Order-independent visibility

`queryProgramSignatures` sweeps every file's tokens for declarations before any file is parsed, so a file can
use a declaration from any other file whatever order the files arrive in. The sweep runs a `Parser` over the
tokens, so the sweep and the real parse cannot drift apart. Files are partitioned by provenance — the
library's files and then the program's onto the [library baseline](#the-library-baseline), or user files and
then standard-library files for a program whose names must win a contest against the library's — and
within each group the order is whatever the filesystem returned.

The loader does not sort files, deliberately. Sorting would not remove an order dependence, only hide it
reliably. Where an order genuinely matters it is made canonical where it is decided: the merge folds the
files in `Queries.sourceFilesInEmissionOrder`, keyed on each file's tier (author, then standard library,
then runtime) and its path relative to that tier's namespace anchor, compared component by component, so
one program compiles to the same bytes on every host. An author file outside the project root keys by its
resolved path.

## The body-demand fixpoint

A standard-library file's function bodies are built once the program reaches one of its functions; until
then its parse skips them. Whether a parse builds bodies is part of its key, so `FrontEndRun` folds to a
fixpoint. The first round merges every file with every library body skipped. A
reachability walk over the merged module then marks each library file a reached function lives in, and the
next round re-parses those files with their bodies, so the walk sees one call level deeper. The demand only
grows and is bounded by the library's functions, so the rounds end. A `runtime/` file's bodies are always
built.

Each fold keeps the merge of every file before the first one, in emission order, whose parse changed: an
unchanged parse is a memo hit on the same artifact, so that part of the module already holds its ops. The
fold truncates the module and the tables parallel to its ops to that point, then merges the rest. The
registries the merge fills are rebuilt by replaying the kept files' commits, so their first-wins and append
order match a full merge. A fold against a different signature index merges every file.

Every fold reports the diagnostics and refusals of every artifact it merges. A fold that does not stand is
rolled back at once, and the fold a round stood is withdrawn when the next round folds
(`FoldLedger.withdrawStandingFold`), so each diagnostic stands once however many rounds the demand takes.

## Whole-program queries under per-file ones

Every `queryParseOps` validates the signature index before validating itself, so a whole-program query that
sits under a per-file one is asked once per file. Any O(program) work done inside it becomes
O(files × program). That is why the composite hash is memoized, and why program-wide work the back end needs
— laying out the `.data` section's globals (`declaredGlobals`) and the managed globals (`managedGlobals`) —
is asked once per compile from `prepareLowering`, not from inside the index.

## The memo is shared

A memo's value is read by every later compile of the same `Project`, so nothing may mutate it in place. A
pass that writes into a structure it got from a memo corrupts what the next compile reads.

The merged module is the one exception, and it is handled by dropping it: type resolution and managed-global
setup do mutate it, so `invalidateAllModuleCache` discards it as each compile takes it. Re-folding it is cheap,
and every expensive memo underneath survives. Parse artifacts are also rewritten on their first merge, which
is safe only within one `Project`, and that renumbering is the only write a parse artifact takes. A fact a
later pass derives about a parse goes in a `Project` table the fold resets (`Project.rangeSiteFacts`), and a
function copied out of a parse copies a column before its first write to it (`IrFunction.makePrivate`).

Across `Project`s, two stores outlive a compile. The one a `CompileSession` carries (`CompileSession.fileMemos`)
— one per spec worker process, one for the language server's document projects, one per MCP session — holds
the library's tokens, `#if` views and producer masks, keyed by content hash. Each library file's parse, the
library baselines, the audit verdicts and the opened disk packs live in the `SharedLibraryCache`, one frozen store for the process,
held as a registry `default`: every compile reads that one store, and a change publishes a whole successor in
its place, retried until it lands (`publishToSharedLibrary`). It holds at most 512 files (`MostSharedFiles`) with
at most 6 parse variants of one file (`MostKeysPerLibraryParse`, one of them from a staged tier), 4 baselines and 4 audit verdicts of
the installed tiers and 2 of each of a staged tier, and 24 packs, and past a bound it drops the entry of that kind or tier
published longest ago. A staged tier is a `stdlib/` and `runtime/` copy other than the compiler's own, which only the
project staged over it asks for again, so its entries never displace an installed tier's. Only a miss publishes,
so a hit changes neither the store nor the order of eviction. A parse embeds
index-numbered facts the asking program's own declarations shift (type-name ids, generic-instance ids, the
interface indexes witness dispatches carry), so a held parse records a footprint of them, taken while its
names are still file-local, and a hit is rebased onto the current program; a row or a told answer that moved
is a miss. Its key is a signature hash over the library alone, since the whole-program hash moves with every
user declaration, mixed with the facts of the asking program that a library file's parse reads: the answers
the file is parsed with, the instances the program requests of the library's generic functions, whether the
program spawns a service, which of the file's `default`s it builds, the library typealiases the program
declares too, and the by-reference conventions the library's own call sites meet. A program declares a
library typealias too when a typealias of its own has the name and the form (ranged, function, tuple or
generic) of the library's one typealias of that name: the library's declaration keeps its identity and the
bare entries of that name, and the program's takes a mint of its own, so what a library file's parse reads
turns on which such names the program declares, whatever range, shape or element each is declared over
(`ProgramSignatures.contestedAliasesDigest`). Those conventions are a program function taking a `mutable` parameter, or a
program field holding a function value, under a name a library call hands a `var` to; a free function taking
a `mutable` parameter at a position where a library call through a function value hands a `var`; and a
program type's method named like a method of a library interface. Two programs that agree on those facts
share every library parse, whatever else each declares. A held parse is frozen and deep-cloned at every hit, because the merge renumbers an
artifact in place; the store of a one-shot `maxon build` hands the decoded parse over instead, since that
compile is its last. A program that shadows a library name, declares one the library
means in any other way, or is rooted inside `stdlib/` parses the library cold. One file's swept declarations stay with their
`Project`. A compile's state lives on its `Project` and its `CompileSession`, which lets the language server
run project checks in services of their own beside its main loop; a `fileMemos` store serves one compile at a
time, and the shared library store serves every compile at once.

### The library baseline

The library's declarations are swept once, into a `ProgramSignatures` holding the library alone
(`LibraryBaseline.maxon`). A program starts from a copy of it and folds only its own files on top, then
runs the whole-program tail. A program that shadows a library type, declares a name the library means, or
is rooted inside `stdlib/` needs its names settled before the library folds, so it is swept user first.
A typealias with the name and form of the library's one typealias of that name folds on top of the baseline:
the library means that name as its own declaration whichever program is compiled. Every other meeting of an
author name and a library name is swept user first: an alias named like a library type, a runtime-tier type
or a name the library only mentions, an alias of another form, a name the library declares twice, and any
type or function overlap. A name the library spells only as the callee of a returned call
(`return name(…)`) meets an author top-level binding of that name, the one author declaration a bare library
call can reach; an author function or method of that name folds on top of the baseline.
It finds that out per file, through a flag the index sets the moment an author name meets a name the
library means, and the facts already discovered for its files are handed to the user-first sweep, so each
file is discovered once.

There are two baselines. The complete one holds every library file; the core one leaves out the files that
declare generic function templates, because their fold depends on the instances the program requests. A
program requesting one of those templates starts from the core baseline and folds the remaining files after
adopting its instances.

### The disk tier

The store has a disk tier (`LibraryCacheStore.maxon`) under the run cache's root, so a new process starts
warm. It holds the library files' `#if` views, the held parses, both baselines and the library's
unused-declaration verdict, packed one file per kind and library state, since per-file I/O dominates on
Windows. A token stream is written only as a view, and a baseline names the views its token streams come
from. A view carries the facts read off the file's raw stream, `#if` branches included — its declared type
names, its `__` spellings, and each identifier spelled in a conditional block with its count in the raw
stream — so a warm compile respells a diagnostic exactly as a cold one, and E3219 credits a name spelled
only in a branch the target excludes. Every entry carries a schema fingerprint over the codecs that wrote
it, and a reader rejects, deletes and rewrites an entry that is damaged, was written under another schema or
holds a number outside the range it is read into, and the compile goes on as a cold one. A compile that
writes an entry goes on with the decoded copy, so a warm and a cold compile emit the same bytes, and a later
fold round of that compile is served the parses an earlier round encoded.

The codecs are generated into the compiler's sources by `tools/scripts/library-cache/generate-codecs.py`, between
`// @generated library-cache` markers; the hand-written ones live in `LibraryCacheCodecs.maxon`,
`LibraryCacheFormat.maxon` and `ContentHash.maxon`. A cached record that gains a field stops compiling until
the generator runs again. A generated writer writes a `Map` or `Set` in the order of its keys, so an entry is
a function of the library and the stored seed alone; the generator takes each key type's order from
`KEY_ORDERINGS` in `tools/scripts/library-cache/codec_config.py` and refuses a key type missing from that table.

The verdict entry holds the library half of E3219 for one library state. It is read and written only when
the program's names do not overlap the library's (`LibraryParseSharing.shareable`); otherwise the
library's declarations are audited together with the program's, since a program name can then be what a
library spelling means.

The tier is bounded: each kind keeps its 4 newest entries (16 for parses), a process holds at most 4
baselines and 4 audit verdicts of the installed tiers and 2 of each of a staged one, and the 16 most recently written
compiler lineages (one per compiler path and target) are kept.
The sweep that enforces the lineage bound, and removes builds of the same lineage and cache formats a
newer compiler superseded, runs when a compiler build first creates its own directory in the cache, so a
compile in steady state does not walk the host's shared cache directories and its allocation counts do not
depend on what other compilers have put there.
`verify-warm-rebuild` runs without the disk tier, because its memo counters assume every memo lives in the
process.

## The parallel front end

`FrontEndRun` opens a pool of workers for its duration (`FrontEndPool.maxon`) and lexes and parses the
files that missed their memo on it. `MAXON_MAX_PROCS=1` gives a pool of one worker, not a separate path.

- Every worker reads one published, read-only signature index and the settled declarations, both shared
  by all workers. A parse writes only into an overlay of its own over that
  index (`ProgramSignatures.overlaying`), whose accessors read the overlay's rows first and the shared
  rows second. A walk over the whole program (`requireWholeProgramIndex`) belongs to the settle and the
  fold on the compiling thread, and panics on an overlay.
- A name or generic instance an overlay mints is numbered from the shared index's counts and renumbered
  in source-path order when the compiling thread adopts the parse (`adoptParseMints`), so the numbering
  does not depend on which worker parsed a file.
- Results are merged in emission order on the compiling thread, so the output is the same whatever order
  the workers finish in. The shared `Project` is written on the compiling thread alone.
- Identical compiles report identical allocation totals whichever worker finishes first. Every pool
  splices replies in dispatch order, so the arrays a splice grows come out the same. The front-end and Std
  pools hand each worker a fixed share of the jobs (worker `w` takes dispatch positions `w`,
  `w + workers`, …), because their workers keep scratch across jobs; the backend pool hands each job to
  the first free worker, which sizes its scratch from that job alone. Worker handles are released only
  after the compile's measurement closes.

## Verification

Two gates exercise the spine the spec suite cannot:

- **`verify-warm-rebuild`** checks that two cold compiles are byte-identical; that re-asking every query on
  an unchanged `Project` hits every memo; that each kind of edit invalidates exactly the memos it should;
  that a warm compile after an edit equals a cold one and leaves every parse it reuses as merged; and that
  later programs in one session are served every library parse and still equal a cold compile of each.
  Over a program that does not compile it runs the cache-hit and invalidation checks, prints `NOT RUN` for
  the other three and fails.
- **`verify-recheck`** runs the whole pipeline repeatedly on one `Project`, as an editor does: the diagnostic
  count must be stable, an error that is fixed must stop being reported, and two live `Project`s checked in
  turn must not affect each other.
