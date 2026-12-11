# Optimization log

What the compiler's cost has actually done, change by change. **This is `scale-test`'s deliverable.**

**Read the tables downwards.** Each row is one recorded change, dated. A column *is* its history, so
the progression is the thing you see rather than something you have to reconstruct.

`scale-test` renders **no verdict**. There is nothing to pass, no golden to accept, and no light to
turn green — it is an instrument, and this document is what it is an instrument *for*. The last row
of each table below is the previous datapoint: every run reads it and, when that row measured the same
corpus in the same place, reports the delta from it, so you still see exactly what moved, without
anything failing. (Its one verdict, `--check-row`, is about this document, not the numbers: whether the
last row was minted on the tree it is committed with.)

⚠ **When a row's headline was measured on a HAND-BUILT ladder rather than the corpus, the ladder must
be committed, not described.** `scale-test`'s corpus is a list of shapes someone thought to generate,
so most optimizer passes end up building one to answer a question the corpus cannot express — and
every one that threw it away left a number nobody could re-run. The Wave 2 rung reported a base
column that came out **~60× different** when someone rebuilt the ladder: it had measured a different
program, and there was nothing to check that against. **The generators live in
`tests/ladders/` — add yours there and name it in your row.**

⚠ **THE LADDER CORPUS MOVED TO `tests/ladders/` ON 2026-09-02, AND THE ROWS BELOW WERE NOT REWRITTEN.**
Every row dated before then names its generator under the former path `maxon-bin/Testing/ladders/`,
because that is where the script lived on the day the number was taken, and a dated record that says
otherwise is asserting something false. **The generators themselves are unchanged** — same file, same
name, same output — so every measurement below still stands and every script it names is still
findable BY NAME under `tests/ladders/`.

## How rows get here

Rows are **minted by `land.yml`, not by hand**. A commit whose author read the ladder carries its note as
a `Scale-Note: <what changed, and why the numbers moved>` trailer in its final paragraph. After the final
merge onto `main`'s tip, the door runs

```
./maxon-bin/.maxon/maxon scale-test --note="<the commit's Scale-Note>"
```

in the merged tree with the compiler it built there, and the new dated row in all three tables joins the
landed commit. A commit that adds or edits a row by hand is refused at the plan, and the refusal names the
trailer. Every row is minted on one runner, at one path, with one corpus, in one fixed environment, so each
row's deltas print against the row before it.

The author still reads the ladder locally (`maxon scale-test`, which records nothing) and takes its A/B
against a control compiler; it mints nothing. **A run without `--note` records nothing** — scale-test is run
dozens of times a day against dirty trees and abandoned experiments, and a log of all of them would be a log
nobody reads.

**`--note` is an instruction, not a request: if you pass one, the row is written.** Even if the
numbers are identical to the row above it. The run will tell you plainly that nothing moved, and then
record it anyway, because the author is the one who knows whether it is a datapoint and the instrument is
not.

The note is not a formality. The instrument can see exactly *what* moved and can never see *why*,
and six months from now a number with no reason attached is worth almost nothing. So the reason is
demanded at the one moment it is still known: from the author, in the commit. See
[`maxon-bin/Testing/ScaleHistory.maxon`](../maxon-bin/Testing/ScaleHistory.maxon).

**A row is minted on the tree it is committed with, and it is the last row of each table.** Its `tree`
cell is the digest of the sources the measured compiler was built from (see the next section), and
`--note` writes a row only into that tree: run from any other directory, it refuses and records nothing.
The door mints after the merge, so the row's tree is the landed commit's tree. Two checks hold it there:

- `scale-test --check-row` (MCP `run_scale_test` with `checkRow: true`) measures nothing and exits 0
  only when the last row carries the digest of the tree in the current directory; otherwise it exits 1,
  showing the row's tree cell and this tree's digest.
- `scripts/check-scale-rows.sh` checks the history: every row a commit adds is added to all three tables,
  is the last row of each, and carries that commit's tree digest, and no existing row is altered or
  removed. Every push to `main` runs its history checks over each commit pushed (`--range` with
  `--history-only`, in `scale-rows.yml`, which builds nothing). The tree digest is checked where a compiler
  is built: in CI by each `ci.yml` run on `main`, with `--range` over the commits of the push that started
  it. CI does not check it for a push that changes nothing among the paths that start `ci.yml` (this file
  and other prose are not among them), which starts no `ci.yml` run, nor for a push whose pending run a
  newer push replaced, since the newer run ranges over its own push alone.
  This file merges as a union: when two lands add a row concurrently, the door's merge keeps both, the row
  of the land that merges last at the end, and the check catches a row left above another's.

**A row on `main` is never edited.** A correction is a new row, minted from a `Scale-Note:` that names the
row it corrects.

⚠ **One run writes the last row of Allocations, Bytes and CPU together**, so those three rows agree cell
for cell on `date`, `minted at`, `corpus`, `tree` and `change` — and the next run **refuses to read this
file** when they do not, rather than difference itself against two different pasts. The refusal names the
cell that differs and prints a window of both values around the character they part at.

⚠ **What the tool cannot enforce is ATTRIBUTION.** The cost of a change is an A/B against a control
compiler built from the parent commit, run from the same location — the same working directory, the two
binaries swapped into one path in turn — and that figure goes in the note. A delta from one row to the
next is not that figure even when the tool prints it: it also carries every commit that landed between
the two rows' trees.

## `minted at`, `corpus` and `tree` — what a row records about its own measurement

**A row is comparable only with a row of the same corpus minted in the same place.** Every run reads the
last row of each table and decides once, for the whole row, whether it may subtract: when that row's
`corpus` cell and its `minted at` cell both equal this run's, the allocation and byte deltas print;
otherwise every delta is `withheld`, in the report and in the result document, and the reason is printed
under the table — the corpus changed, the row was minted elsewhere, or the row was written before rows
recorded its corpus or its place. The absolute counts and the rung-over-rung ratios print either way;
only the subtraction is refused, and **nothing is normalised**. The `tree` cell never enters the decision.

- **`minted at` is the place**: the absolute path of the compiler that produced the row, and the corpus
  directory it compiled, which sits in the working directory. It is compared as one whole string.
- **`corpus` is a digest of the generated ladder**: each generated file's corpus-relative name and bytes,
  in generation order. The corpus root's path is not in it, so one ladder generated anywhere digests
  alike, and a change to the generator that moves any generated byte moves the digest.
- **`tree` is a digest of the sources the measured compiler was built from**: every `.maxon` source the
  build reads under `maxon-bin/` (output directories and subtrees holding a `.maxonignore` excluded), and
  those under `stdlib/` and `runtime/`, each as its repository-relative path with `/` separators plus its
  bytes, in ordinal path order. One commit digests alike on every host, because `.gitattributes` forces LF
  on every tracked source there. It is not a commit sha: it names the bytes measured, which is what lets
  `--check-row` say whether a row was minted on the tree it is committed with.

Both digests are the first 8 bytes of a SHA-256, written as 16 lower-case hex characters.

### Why the place is compared whole

**A compile allocates the path strings it works with**, and two paths reach it by different routes:

1. **The compiler's own executable path.** `stdlib/` is found by walking up from it, and every library
   source path is derived from what it finds.
2. **The working directory.** The generated corpus is handed to the compiler as a *relative* path, under
   the working directory — and that does **not** keep the checkout out of the counts, because the compiler
   resolves each source path against its working directory itself, per file, per compile.

How much each costs depends on more than a path's length, and the instrument rests on no theory of which
part of a path costs: the key is whole-string equality of the place, so a run is never differenced against
a row minted at any other path. **MEASURED**, one binary, six rungs, each row varying exactly one of the
two paths' lengths:

| | rung 0 | rung 1 | rung 2 | rung 3 | rung 4 | rung 5 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| bytes, two checkouts 44 characters apart | +92,576 | +102,740 | +123,068 | +163,724 | +245,036 | +407,660 |
| bytes, one exe, two working directories 44 apart | +34,515 | +39,960 | +50,850 | +72,630 | +116,190 | +203,310 |
| allocations, either experiment | 0 | 0 | 0 | 0 | 0 | 0 |

The byte term sits in `phase:load` (flat), `phase:signatures` and `phase:parse` (both rising with the
program): it ran from ~2,100 bytes per character at rung 0 to ~9,300 at rung 5, so it is not an offset a
reader could subtract. Both experiments varied a path's **length**, and the allocation column does not
see that. It sees other things. **MEASURED 2026-08-02** (row `A3p`), one
binary — built twice, in two worktrees of one commit, and confirmed byte-identical by hash — run at four
real checkout paths:

| checkout path | rung 0 allocs | … | rung 5 allocs |
| --- | ---: | :-: | ---: |
| 45 characters, 7 path components (a worktree, **and** a synthetic path of the same length and depth) | 778,291 | … | 18,109,206 |
| 46 characters, 5 path components | 778,147 | … | 18,109,062 |
| 45 characters, 3 path components | 778,018 | … | 18,108,933 |
| 14 characters, 3 path components | 778,018 | … | 18,108,933 |

**+273 at every one of six rungs between two paths of the same LENGTH; 0 at every one between paths 31
characters apart.** Every delta lands in `phase:parse` alone. **MEASURED 2026-11-16**, one compiler binary
and one corpus, the allocation delta per rung:

| what differed | rung 0 | rung 1 | rung 2 | rung 3 | rung 4 | rung 5 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| the working directory three path components deeper | +11,927 | +15,067 | +21,347 | +33,907 | +59,027 | +109,267 |
| the whole tree relocated to that depth | +34,466 | … | … | … | … | +131,806 |

The first row's term lands in `phase:load` and `phase:merge` and grows with the rung: it is per source
file, the path identity of each file the compile reads. The second carries the same growing terms plus flat
ones in `insertRangeChecks`, `loadRuntime` and `prepareOutput`. A corpus directory of the same length and
depth under another **name** moved one rung-5 compile by about 1.6 thousand allocations (`signatures` and
unattributed). The compiler binary's own path is the flat part: about +23 allocations at every rung
between the slot path and a `temp/` path. The compiler's depth-dependent allocation cost is a known issue,
maxon-lang/maxon#142.

So **both** columns are spoiled by a mismatched place, by terms that grow with the program, and neither
"equalise the path length" nor "equalise the depth" is the rule. Two things do not move the counts: the
compiler that built the measured compiler (a seed-built compiler and the same source built by itself are
byte-identical), and a repeat at one path (exact). **For an A/B, run both binaries from ONE directory,
swapped into one location.** Equal paths allocate equally.

⚠ **Older rows read `*(unrecorded)*` in the cells that predate them**: `minted at` on every row dated
2026-07-31 or earlier, and `corpus` and `tree` on every row written before rows recorded them. An unrecorded
`minted at` or `corpus` withholds every delta against that row, because an unknown cannot be shown to match
this run's; an unrecorded `tree` withholds nothing, and fails `--check-row` when it is the last row. The
absolutes remain readable and the trend is unbroken: what is gone is only the licence to subtract.

⚠ **A symlink or junction is not a different path.** Windows resolves one before a process sees its own
executable path, so an A/B run through two junctions of different lengths pointing at one tree measures
**nothing** and reads as proof of path-independence. Every reading above comes from real directories.

## Reading the numbers

The rungs are generated programs, each **double** the last, so rung 5 is 32× rung 0. Rung 0 shows
constant-factor wins; only rung 5 shows whether a change bent the curve.

**And because the ladder doubles, the RATIO between two rungs IS the growth.** Divide a rung by the
one before it: **2× is linear, 4× is quadratic**. That is the whole method — there is nothing fitted,
no exponent, no residual, and no threshold for anyone to argue about. `scale-test` prints that ratio
beside every phase; these tables carry the raw counts it is taken from.

| what | how much to trust it |
| --- | --- |
| **allocations** (per rung) | **Exact and bit-for-bit reproducible for ONE place — and NOT comparable across two.** The same source through the same compiler at the same paths makes exactly the same allocations, on an idle machine or a loaded one. Across two places the count moves with the depth and names of the paths a compile works with, by a term that grows with the program (the `minted at` section above), so `scale-test` withholds the delta. Within one place a number that moved, moved for a *reason*. |
| **bytes** (per rung) | **Exact and bit-for-bit reproducible for ONE place — and NOT comparable across two.** A compile allocates the compiler's own path, derives every library source path from it, and resolves every corpus path against its working directory, so this column also carries a term proportional to those paths' *length*: measured at **+98,888 → +435,455 bytes** across two checkouts 47 characters apart. Within one place a movement is as real as an allocation's. |
| **the rung-over-rung ratio** | **Exact**, for the same reason: it is a division of two numbers that cannot move. And it is the one reading the path term barely touches: across those same two checkouts the top rung's byte ratio read **×2.0355 and ×2.0353**. |
| **CPU ticks** (per rung) | **MEASURED on `ubuntu-latest`, the runner every row is minted on, over three rehearsal runs of one tree (`land.yml` runs 44057310001, 44057314801 and 44057319371): the per-rung CPU totals deviate from their median by 11.5% to 20.8%, median 16.5%, worst 20.8%.** The Allocations and Bytes rows of the three runs are identical. The figures are per-rung totals, not phases. **A movement inside the band is NOT a datapoint.** The attributable CPU figure is the A/B against a control compiler, run from one directory on one machine. Rows are the MINIMUM of `--repeat` compiles. |
| **the CPU rung-over-rung RATIO** | **The durable part, and it survives a busy box.** Absolute ticks do NOT: a fully CPU-loaded machine inflated every rung by **+49% to +52%** (cache and SMT contention — this counter ignores preemption, not contention). But it inflated them *uniformly*, so the growth reading came through nearly intact: **loaded ×1.90/×1.98 against idle ×1.86/×2.00.** Compare ratios across dates and boxes; compare absolutes only within one machine's own quiet runs. |
| **wall time** | **Not measured, and never will be here.** It is machine-dependent in the way that matters: it counts every *other* process too, so a dated column of it would compare a loaded box in July against an idle one in August. Measured: one run read `phase:parse` at ×5.03 then ×1.78 across a doubling ladder — preemption, not a curve. For the milliseconds of one compile, use the compiler's own `--log=compiler:debug`, which now prints a `cpu%` column beside the wall `%`; a phase where the two disagree spent its wall time not running. |

These are the compiler's own allocation counts and byte volumes while compiling that rung — the byte
volume being every slab request's, **a box's header included**, in every phase — **not** peak resident
memory, which nothing currently measures.

> ### ⚠ FOUR READING RULES. The first two are the 2026-07-14 Go-growth / raw-counter change; the third is about the CORPUS; the fourth is the byte column's box headers:
>
> **1. ×2.1 — not ×2.00 — is the byte column's LINEAR reading.** `Array` grows by Go's `nextslicecap`
> (double below 256 elements, then ease toward 1.25×), and that ratio is a *function of the buffer's
> size*, so the bytes a buffer allocates over its life are a *rising* multiple of its final size (2.0 at
> the threshold, up to 5.0 as the ratio approaches 1.25). The ladder doubles the program each rung, so
> that multiple climbs each rung, and **a phase whose bytes are perfectly linear reads above ×2.00 while
> it climbs.** It saturates at ×5 — a transient bend, not a superlinearity. So a byte reading around
> ×2.1 is this policy; well past it is still a quadratic. See `ManagedMemoryRuntime.buildManagedGrownCap`.
>
> **2. The `allocs` column counts the RAW allocator layer, and older rows do not.** Every row on or below
> the "three changes rebased onto…" row counts raw+tracked allocations; every row above counts only
> tracked (structs, handles, Strings), so array/string *buffers* were invisible to it. The two are not
> comparable — the one-time step up (~1.06M at rung 5) is the instrument gaining sight of allocations
> that were always there, not the compiler doing more.
>
> **3. THE CORPUS IS PART OF EVERY NUMBER, AND A ROW'S `corpus` CELL SAYS WHICH CORPUS IT MEASURED.**
> Every number here is *this compiler compiling that corpus*, and `ScaleCorpus.maxon` is a source file
> like any other. When it gains a knob or retunes one the generated programs change, so **every column
> moves for a reason that has nothing to do with the compiler**. Two rows whose `corpus` cells differ
> measured different programs: nothing on one side is comparable with anything on the other, and
> `scale-test` withholds the delta across them. Rows whose `corpus` cell reads `*(unrecorded)*` carry no
> such mark, so among them a row that changed the corpus is a boundary only its `change` text can show,
> in words like "CORPUS CHANGED", "CORPUS INSTRUMENT CHANGE", "CORPUS BLIND SPOTS CLOSED", "CORPUS
> RETUNE". ⚠ **Two of those boundaries are easy to miss.** `2026-07-25` *"CORPUS RETUNE, not a compiler
> change: FloatsLivePerSpillLoop 4 -> 12"* opens with prose instead of the usual banner, yet it is a full
> boundary — rung 5 goes 16,020,150 → 16,223,032 across two rows whose compiler is byte-identical. And
> the Windows row dated `2026-11-15`, *"maxon lint: build leaves out the discarded-result rule…"*, says
> nothing of the corpus at all, yet its commit added the `x_discard` file to the generator: a row minted on
> a tree that holds that commit measured a bigger program than one minted on a tree without it, and the
> rows around it in this file are of both kinds (its notes section has the split, and the called-once
> row's says which corpus that row measured).
>
> **4. The `bytes` column counts each box's HEADER with its payload, and older rows do not.** The
> column is the whole compile's bracket, which `PhaseProbe` takes on the process-wide totals
> (`__Builtins.processAllocBytes`) — the whole slab request, exactly as a pool worker's per-thread column
> (`threadAllocBytes`) always has. Rows minted before that summed the header-free per-layer volumes
> instead, for every box including those a pool worker allocated, so the first row minted by a compiler
> that reads the totals steps up once in `bytes` — one header per box — without the compiler doing more.
> The `allocs` column and the frees did not move: both readings sum to the same raw columns.

Frees are measured and reported but not tabulated here: they track allocations almost exactly, so a
third table would be a near-duplicate paid for in width. They are in `--result-json` for anyone who
wants them.

Dates are UTC. The columns assume a six-rung ladder; changing the ladder's length changes what the
numbers mean, so the tool refuses to append a row of a different width rather than make the tables
ragged.

## Allocations

| date | minted at | corpus | tree | change | rung 0 | rung 1 | rung 2 | rung 3 | rung 4 | rung 5 |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2026-09-10 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | OpVariantFacts sized to the whole TargetOp union at creation: one memo lives per regalloc worker, and which functions a worker gets is timing-dependent, so its lazy growth made regalloc memory differ between two compiles of one rung and every ladder since the pool landed read BROKEN RUN. Now identical across repeats. The module-level memo only refuseForRegisterPressure read is gone, and dead allocateOnThisThread/allocateFunction removed. First readable ladder after 6c6ac5c82d (spawn-aware stdlib reachability; this corpus spawns no service, so that change reads 0 here). Allocation totals scale with the host's processor count (one regalloc worker per processor): compare rows from same-core-count hosts only. | 4,051,353 | 6,065,963 | 10,091,698 | 18,146,909 | 34,264,189 | 66,540,997 |
| 2026-09-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | unswitchInvariantGuards (the new Std loop-versioning pass after LICM) made LINEAR in loop count. Its first cut walked the FUNCTION per admitted loop three times over: the exit-phi substitution rebuilt every op of every block per loop, and two function-sized columns (the hoist numbering's canonical map, the clone's value/block substitution columns) were built per loop - x3.70 x3.84 x3.91 allocations across 50/100/200/400 versionable loops in ONE function on tests/ladders/genunswitch.sh, and +400,000 allocations for +4,000 pad ops at a fixed 100 loops. Now an escaping value's reads come off a per-function use index (op sites and edge sites, two CSRs built once), one identity column pair per function is restored after each rewrite in O(what it mapped), and the canonical map is a stamped per-loop map: x2.01 x1.97 x2.00, and flat under pad. THE CORPUS IS BLIND TO THE PASS: no rung holds an element store inside a loop, so it versions 0 loops at rung 0 and rung 5 alike (identical refusal tally, the runtime's own loops). This row's phase:unswitchInvariantGuards moves only by the per-function gather on that constant set of functions: +228 allocations and +29,480 bytes, the same at every rung (the second CSR and the two site columns per gathered function, less the liveOpIndices walk a second nextFreeValueId used to pay). | 3,948,444 | 5,881,226 | 9,742,633 | 17,468,550 | 32,925,679 | 63,878,946 |
| 2026-09-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | refineVersionedRanges (the second refineValueRanges run, after unswitchInvariantGuards) is SCOPED to the functions that pass rewrote: unswitchInvariantGuards answers a per-function column (RewrittenFunctions) that the pipeline hands the second run as its RangeRunScope, so a function versioning left alone - the shape the first run already read - pays nothing. Before, the second run rebuilt the dominator tree, stamps, shape reader and eight value columns for every function holding a word compare: 19,442 / 23,011 / 29,822 / 42,946 / 68,740 / 119,705 allocations (x1.74) and 3.8M to 122M bytes, CPU 45M to 1.2G ticks; now 46 allocations and 2,212 bytes at every rung (the scratch record and its empty columns). The corpus versions 0 loops so the phase visits 0 functions here; on the self-compile it visits 61 of 12,692 and decides the same 44 compares in the same 23 functions as the unscoped run, and 13 hand probes (N straight-line checked accesses at N = 100..800, N versionable loops at 50..400 from tests/ladders/genunswitch.sh, and a for-i-in-0-upto-a.count() twin with 0/2000/4000 pad calls before the loops) emit byte-identical executables before and after. Costs of the contract: the first run pays +1 allocation per module for the scope union, unswitchInvariantGuards +4 allocations and one byte per function for the column. unswitchInvariantGuards also reads the preheader BACKWARDS in preheaderLoadOf (one scan that stops at the nearest load of the field or the first header write, where it was two full scans per hoisted load): the same answer on every probe, and the iterator each withIterator() scan allocated is gone - about 20 allocations per versioned loop on the probes (cl-50 unswitchInvariantGuards 35,739 to 34,731, us-100 76,250 to 74,638), invisible on this corpus, which versions 0 loops. Both runs were already LINEAR before this row - first run x1.81 allocations and x2.09 bytes here, second run x1.74 and x2.09 - and on the acc probes the first run bytes grow x2.07 / x2.28 / x2.15 / x1.96 / x2.16 across 100..3200 accesses on a HEAD control binary as well, the alternating ratio being capacity rounding shared with threadConstantBranches and CSE rather than a term of this change. | 3,954,490 | 5,888,462 | 9,752,182 | 17,482,522 | 32,948,412 | 63,918,958 |
| 2026-09-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Cold-call spilling (round 6): a call in a cold block (BlockHeat.cold — an inlined access's slow arm, a range check's panic, an otherwise-panic handler) no longer confines the values live across it; the colorer plans a save/reload bracket per caller-saved register held across it (ColdCallBracketPlan) and the rewrite splices storeSlotReg/loadRegSlot around the call. The optimize pass then removed two heap boxes from the rewrite's per-op path: ColdCallBracketPlan.takeAt answered a payload-bearing union (ColdCallBracketLookup.none, boxed once per body op) and ReuseCopyPlan.at answered ReuseCopyLookup.none the same way — both answer a bool now (a probe shows Lookup.none calling __mm_alloc exactly as the payload case does) — and the plan's per-register slot tables are sized on a pass's first mint instead of at beginPass. regalloc:rewrite vs the last row: 107,668 to 86,607 allocations at rung 0 and 2,447,890 to 1,973,144 at rung 5, x1.97 unchanged; the ladder taken before the union removal read 135,089 / 3,061,519, so the bracket ops themselves cost about 3,180 allocations at rung 0 and the remainder was the box. regalloc:liveness +66 at every rung is the isCall column of OpVariantFacts, grown per learned variant and not per op; regalloc:coloring +10 to +30 (+4 per rung) is the same column grown where a variant is first learned inside the coloring probe; regalloc:ssaDestruction -40 / -80 / ... / -1280 (halving downward, so per guarded site) is fewer phi-edge moves once the corpus's checked accesses keep their values in caller-saved registers across the cold call; phase:regalloc carries about +1,880 allocations at rung 0 outside every sub-phase probe, ColdCallBracketPlan.create() per function beside ReuseCopyPlan.create(). fannkuch-redux compiles to byte-identical IR and exe with and without the union removal: 49 bracketed cold calls, 230 saves and 230 reloads, every one in an __im_slow arm, six registers the mode. | 3,935,329 | 5,854,971 | 9,690,044 | 17,363,104 | 32,714,359 | 63,455,645 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Cold-block sinking (round 7): BranchCleanup transform 5 lays every cold block after the function's last hot block (a stable partition of func.blockRefs by IrBlock.heat, a no-terminator block glued to its physical successor as one unit) between the unreachable-block drop and the fall-through elision, so the existing conditional inversion turns each guard into a fall-through. phase:branchCleanup vs a control compiler built from d4ed2166: +866 / +934 / +1048 / +1246 / +1599 / +2269 allocations per rung (two BlockRefArrays per function plus their growth), x1.9 per doubling on both; bytes x2.07-2.08 on both; the CPU column at the top rung sits inside the control's own run-to-run spread. fannkuch-redux n=11 2,735 -> 2,521 ms, self-compile 40,589 -> 36,680 ms, census byte-identical. | 3,983,853 | 5,928,222 | 9,812,863 | 17,585,004 | 33,133,958 | 64,268,511 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L5 (one netpoller, untimed idle parks, wakeNetPoller, microsecond sysmon): adds the osNetpoll Std op, whose arms in every pass are O(1) and grouped with osHostSample. The drop from the previous row is the fannkuch optimizer rounds landed upstream in between (cold-block sinking, cold-call spilling, value-range, unswitching), not this change. A green-thread record reclaimed on another machine can still race the next spawn, so one 376-byte allocation can differ between repeats at the top rung (seen once in two runs); the fix is its own commit. | 3,983,939 | 5,928,308 | 9,812,949 | 17,585,090 | 33,134,044 | 64,268,597 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Loop rotation by layout (fannkuch round 8): BranchCleanup transform 6 lays a natural loop's header chain after its physically last hot jmp latch, admitted only where the iteration loses one instruction (a jcc into the body becomes the taken back branch, or the exit block sits right after the latch so the inversion fires); NaturalLoops buckets back edges per header once and the membership worklist is shared, so a loop's collection is O(its own back edges) for all five callers; rotation runs only for functions whose pre-drop topology shows a loop. phase:branchCleanup control (a compiler built by the slot from the c7e0ed04 sources): 31,200 / 44,714 / 71,571 / 125,014 / 231,642 / 444,571 allocations per rung, bytes x2.08 and CPU x2.03 per doubling; the experiment's extra allocations are the second topology build and the rotation tables per looped function. phase:loopInvariantCodeMotion control 52,803 allocations and 31.46 MB at rung 5, bytes x2.28: the bucketed seed trades allocations (one bucket graph per looped function) for bytes. phase:unswitchInvariantGuards is flat at ~3.1k allocations on both (the corpus expresses no versionable loop). | 3,999,466 | 5,946,317 | 9,835,841 | 17,617,602 | 33,185,573 | 64,357,824 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Green-thread records come from their own osAllocPages arena, invisible to the raw columns like stacks, and Go's per-processor gfput/gfget lists are restored: a spawn that found the free list empty cut a record from the COUNTED slab, and whether it was empty depended on thread timing (a reply cell reclaimed on another machine racing the next spawn), so one 376-byte allocation could differ between two compiles of a rung. Three consecutive runs identical at every rung. Also includes the upstream fannkuch round 8 (loop rotation) since the last row. | 3,999,599 | 5,946,450 | 9,835,974 | 17,617,735 | 33,185,706 | 64,357,957 |
| 2026-09-11 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | foldEstablishedGuards (fannkuch round 9): a new Std pass after unswitchInvariantGuards that folds an inlined element access's shape guard, or a constant-index bound guard, whose predicate an earlier guard chain or a successful __managed_set already proved for that record (a forward dataflow per function keyed by record value, cleared by every call the runtime does not describe and every store that is not a bounded element store). Its cost is this row's only new term; the corpus versions no loop and its arrays are pushed between accesses, so few guards fold here. The FIRST implementation held the in-state as two dense blocks x records columns and walked every record per block per round and per clearing call: phase:foldEstablishedGuards bytes 661K / 1.19M / 2.66M / 6.78M / 19.5M / 62.3M (x1.80 x2.23 x2.54 x2.87 x3.20) and CPU x2.2 to x3.7 per doubling. The state is now one arena of per-block RUNS of live (record, facts) entries, written once on a block's first arrival and only narrowed after, so a block costs its live facts rather than every record; the working row is dense per record slot with a live list, so a clear and a load are O(live). The folds are unchanged (the established-guards fragments are byte-identical across the rewrite). phase:unswitchInvariantGuards on the same run is the control for the shared prefilter, tree and reader work. | 4,002,005 | 5,948,905 | 9,838,493 | 17,620,330 | 33,188,392 | 64,360,753 |
| 2026-09-11 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | sweepEstablishedRegisters forbids a def the registers physically LIVE AFTER it (read by name or implicitly by a later op of the block before any op writes them), not only the registers written by name before it: a call writes its result through its clobber mask, and the x64 osPipeCreate lowering stores that result from RAX by name several ops later, so a spill reload defined in that gap could be coloured into RAX (found by fannkuch round 10's self-compile, whose declined victim re-ranking placed such a reload). The cost is one backward O(ops) pass per block into a per-sweep physLiveAfter scratch column grown to the block's op count; the allocation delta against the previous row is +1.6K .. +7.8K allocs and +0.2 .. +2.2 MB over the six rungs, growing under x1.7 per doubling. The fannkuch round-10 spill-weight tournament itself was measured at 0.0% and declined; nothing of it is in this row. | 4,003,583 | 5,950,691 | 9,840,687 | 17,623,332 | 33,193,002 | 64,368,571 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Called-once inlining, optimization pass (rung-5 CPU ticks, control = 2026-09-10 ladder, impl = the change before this pass). (1) The Std CFG gives a Terminator.dead block no physical fall-through successor any more (buildStdSuccessorGraph, dropUnreachableBlocks): an exhaustive match's matchdead miss target fell through into the dispatch test behind it, NaturalLoops read that as a back edge, and the phantom loop's member set spanned the function — main held 1,047 loops of which 341 were phantom, 10.4M member visits in one LICM pass; loopInvariantCodeMotion 2.58e9 (x3.48) -> 2.9e8 (x2.01), unswitchInvariantGuards 3.83e9 (x3.13) -> 8.1e8 (x1.96). (2) A called-once splice empties the callee's block list, so no pass between inlineLeaves and eliminateDeadFunctions walks a moved body twice: pruneDeadBlockArgs 2.07e9 -> 1.10e9, elimTrivialBlockArgs 1.33e9 -> 0.95e9, foldConstants 8.5e8 -> 4.9e8, commonSubexpressionElimination 1.69e9 -> 1.06e9, refineValueRanges 3.47e9 -> 2.33e9. (3) The splitter's ReachCache is generation-stamped (no rows x numBlocks clear and no rowOf refill per peak) and its walk never expands a block whose outermost loop header lies past the peak — a use before the peak is reachable only through a loop holding it: regalloc:splitting 1.09e11 (x3.41) -> 2.3e10 (x2.35), the rung-5 compile 55.6 s -> 26.3 s wall. (4) inlineLeaves computes a caller's liveness, loops and per-site live-across lists once per caller rather than once per (caller, wave); main was a caller in several waves: inlineLeaves 7.06e9 -> 3.43e9 (x2.04), allocations 7.35M -> 4.22M. (5) foldConstants + foldConstOperands re-run after the post-refineValueRanges cleanup, for the phis folded onto one const: +2.9e8 / +5.4e8 ticks and +494K allocations at rung 5, emitted code 3,256,312 -> 3,243,512 bytes. Measured and left: refineValueRanges 2.33e9 against 1.33e9 control, linear — main takes the 8+2 round cap the depth-64 nest needs over the whole program where 279 functions converge in 2; regalloc:liveness 6.8e9 at x2.81 with bytes linear — bitsetCollectRow walks wordsPerRow words per clobber op, O(calls x values/64), stated in RegBits.maxon. | 4,422,490 | 6,760,392 | 11,435,807 | 20,788,258 | 39,514,384 | 77,052,645 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | inlineLeaves constant cut, decisions unchanged (same-program .ir 0-line diff and .exe byte-identical under the pre-change compiler, inliner and unswitcher log lines identical): (1) the called-once splicer no longer walks every caller per wave: the census records each called-once site's block/op coordinates, CallerSiteFacts keeps them plus the caller's fresh-id minter across waves, and a wave splices straight from the site table, re-coordinating the sites it leaves behind a split; (2) StdLiveness is a reusable workspace (per-block live-in lists became one CSR, defs and uses from one walk), its succ/pred graphs shared with FunctionLoops and NaturalLoops; (3) the pressure gate reads a callee body only when the answer turns on it: over budget before the body refuses, a body whose value count cannot reach the budget admits, a one-block body is 0; (4) rawValue on StdOp is a compare chain over ~95 variants and was read twice per copied op and once per scanned op: StdOpMetaMemo answers from a per-variant column; (5) scanLeafBody asks the shape rules in its own early-exiting walk, buildValueColumn's re-walk is a block-count tripwire, a callee that was a caller takes its bound from its minter; (6) StdOpCloner.clone builds a copied op in ONE construction (cloneStdOp, expression-form match: a tail-slot Array bound in a statement-form large match corrupts the scrutinee's decref) and checks the def half against stdOpDefinedValue once per variant; (7) stdFunctionReferenceOf fills a caller-owned record (kind + resolved index) instead of boxing a union per op of the program, for DFE and the census alike (a by-ref out parameter was tried first and corrupted function names: nil name in FunctionNameIndex.build). Self-compile: inlineLeaves 1,420 ms / 4.52e9 ticks / 6.38M allocs -> 899 ms / 2.86e9 / 3.50M; deadFunctions 197 ms / 1.14M allocs -> 165 ms / 62.7K; unswitchInvariantGuards 233 -> 251 ms (noise band; allocations 304,024 -> 303,205). CONTROL = the pre-change compiler on this corpus (temp/inl-before.exe, temp/inl-scale-ctl.log): phase:inlineLeaves rung 5 allocations 4,836,047, bytes 496,577,044, CPU 3.88e9 (x2.08); whole compile rung 5 allocations 78,748,537. | 4,405,239 | 6,733,945 | 11,390,106 | 20,704,443 | 39,354,725 | 76,741,860 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Per-function Std passes on a worker pool (StdPassPool): the twelve perFunction passes from pruneDeadBlockArgs through the block-arg cleanup after refineVersionedRanges run FUNCTION-MAJOR on min(processors, functions) service workers as one stdFanOut pipeline pass. Each function crosses once as a single-function StdModule (StdUnit: every op re-minted through StdOpCloner with owned payloads, blocks with fresh phi arrays, spans sliced per op) and comes home once (ops into the function own slots then the tail via IrModule.placeOp, blocks back by id); the pass bodies are unchanged and take a PassLog sink and DerivedOrigins instead of the logger and Project; per-step tallies and PoolPhaseCosts come home per worker and are folded in index order, logs replayed pass-major, so --log=ir:trace is byte-identical to a serial run and the exe and .ir are byte-identical to the pre-change compiler at 1 and at 16 processors. CONTROL = the pre-change slot binary on the same sources (temp/fan-before.exe, temp/fan-final-old-metrics.tsv): self-compile 41,492 -> 38,702 ms wall; the twelve rows 3,191 ms serial -> 4,778 ms summed over 16 workers inside a 1,401 ms stdFanOut driver wall whose main-thread CPU (extract + splice) is what bounds the pool. Allocations +334,723 at rung 0 / +3,964,610 at rung 5 (x1.93 per doubling for phase:stdFanOut, every pass row x1.9-2.0 above 100k): the unit copy of every op and block, the identity substitution columns, the compactOps forwarding arrays on the worker, and one PhaseProbe record per step per function on the worker, which is why phase:refineVersionedRanges reads ~1 allocation per function where it read 46 flat; phase:strengthReduceDivision +13.5k on the self-compile is the same probe. Worker CPU ticks summed exceed the serial figure (SMT contention); read ratios. | 4,739,968 | 7,185,687 | 12,076,124 | 21,858,866 | 41,445,901 | 80,706,453 |
| 2026-09-12 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | stdFanOut driver trimmed after the fan-out landed (optimize pass over the StdPassPool change; CONTROL = the row above, same sources, temp/fan-scale-3.log). (1) StdUnit.extract deep-clones each op and block (StdOp.clone / IrBlock.clone) instead of re-minting through StdOpCloner: the cloner needs a value column sized by nextFreeValueId, a second full match walk over every op of the function before the first copy, plus two identity columns and a StdDefinedValues per function — all gone; the unit's blockSourceInfo stays empty (no fanned-out pass reads it; BlockSourceInfo.empty() was a record and an array per block). (2) The splice refills one SpliceScratch per drain (IrModule.prepareSplice: live op slots + BlockId->BlockRef column) and the function's own blockRefs in place, where it allocated liveOpIndices, blockRefsById and a fresh blockRefs per function; RegAllocUnit's splice takes the same scratch. (3) PhaseProbe reopens (reopenCounters) and closes into a PoolPhaseCosts-owned PhaseDelta (elapsedInto), so a worker's per-step bracket allocates nothing: phase:refineVersionedRanges returns to flat (169 at every rung — 46 serial plus one RangeScratch growth per worker) and phase:foldEstablishedGuards to x1.02, both of which had read one allocation per function from the probe record minted inside its own bracket. (4) The cloner reverts to splice-only arms (the unit no longer reaches it); ClonePayloads.owned stays for the unswitcher's loop copies made on a worker. Self-compile (--metrics, same sources): stdFanOut driver 1,400.7 -> 1,288.9 ms wall, its allocations 15,545,303 -> 14,199,501; total 252,984,763 -> 251,200,493 allocations; exe and .ir byte-identical to the pre-change compiler. Measured on a pool of ONE (MAXON_MAX_PROCS=1) the twelve pass rows sum to 3,216 ms against 3,191 ms serial, so the 4,778 ms summed over sixteen workers is SMT/memory contention, not work; the driver's remaining main-thread constant is the op deep-clone and the old ops' frees at the splice, with ~12 allocations per unit module from IrModule.create's GtTraceTags.none() default and ~14 from IrFunction.createFromStd's placeholders left as fixed per-function overhead. | 4,662,631 | 7,088,988 | 11,940,603 | 21,645,784 | 41,077,841 | 80,028,307 |
| 2026-09-12 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L10 (poll descriptors, non-blocking POSIX sockets, connect/recv/send parking on the netpoller): this change costs a FLAT +1,351 allocations at every rung, and the whole of it is stdlib/TcpClient.maxon growing by a NetworkError case, two public deadline methods and two timedOut guards — every compile parses the whole stdlib whether or not the program mentions it, so a hello-world pays +982 and a corpus rung pays +1,351, both flat. The compiler-side half measures EXACTLY ZERO in every phase: the new osSocketError Std op, the ~2,400 lines of netpoll/socket/GT runtime emitters, the SyscallClass move and the lowerings. Proved by a hybrid tree — the new compiler binary over the HEAD stdlib — compiling a hello-world under --metrics: D-A is 0 in every phase and B-D is the whole delta. A/B/C/E built by one builder at paths of equal length in one session (temp/ab-{A,B,C,E}), B byte-identical to the slot. The remainder of the delta against the previous row is NOT this change: A-E is 0 at every rung, so every commit since 89f3e076bd costs nothing, and the growing part (+821 at rung 0 to +18,361 at rung 5, doubling with the rung) is 89f3e076bd's own — the per-site splicingWouldWidenTheSafePoint gate in InlineLeaves, which calls isRuntimeFunction on both callee and caller per site at ~2.5 allocations per question, with inliner decisions byte-identical (--log=ir:debug logs identical but for the new refusal counter). phase:inlineLeaves runs x1.98 per doubling before and after and the whole term is 0.024% of a compile, so it is a constant factor and not a bend; the structural fix, when it is worth taking, is that the caller half is invariant across every site a splicer visits and the callee half belongs beside the per-callee verdict column. Emitted-runtime structures are the instrument's blind spot here (the corpus has no sockets): the fd-indexed poll-descriptor table is O(1) per operation and amortised O(1) per open with nothing scanning it, and emitGtTimerStoreRemove stays an O(n) cancel scan now correctly keyed on (gt, tag) — fine at four concurrent waits, but __np_pd_ready_one calls it on every readiness wake including threads that armed no deadline, which is O(N^2) per N events at server-shaped N and is filed as debt. | 4,407,744 | 6,737,010 | 11,394,303 | 20,710,905 | 39,365,715 | 76,761,907 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Instruction selection joins the register allocator's worker pool (BackendPool): ONE backend unit per function. The Std unit (extractUnitModule) crosses to a worker, which runs the isel (StdToX64Lowering / StdToArm64Lowering.lowerUnit over a single-function module), splitCriticalEdges and allocateFunctionCore on the resulting Target module, and replies with that module; the main Target module is ASSEMBLED from replies by appending (spliceBackendUnit), and the .rdata registrations every isel makes (float islands, jump tables, abort blobs) travel home as requests the driver performs in FUNCTION-INDEX order and patches into the ops (RdataRequests) so every label and offset is the serial walk's. RegAllocUnit's round trip is deleted: no re-mint of every op and operand on the way out (soleTargetOp/soleVReg), no rebuilt private module, no harvest arrays � which is where the allocation column drops, -108,279 at rung 0 to -2,597,998 (-3.4%) at rung 5, growing per rung. isel is now a (pool) row measured per unit on the workers (x1.96 allocs per rung, linear) and a breakdown of regalloc; regalloc:criticalEdges moved onto the workers likewise. Coloring re-mints physical operand boxes (colorVRegWith), a small per-op cost inside the same drop. The callee ABI is a name-sorted table bisected on the worker (a Map hashes through a witness slot, E3143) and the census/ordered-block maps became dense columns for the same reason. Emitted code byte-identical to the pre-change compiler on x64 (default and MAXON_MAX_PROCS=1, .exe and .ir) and arm64-macos; tests/parallel-compile 8/8 with the new rdata-order case (sabotage-proved: registering in arrival order turns it red). | 4,554,351 | 6,900,908 | 11,591,801 | 20,975,630 | 39,764,999 | 77,430,353 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Backend pool trimmed after the isel joined it (optimize pass over the BackendPool change; CONTROL = the row above, same sources, temp/bf-scale-2.log). (1) CalleeAbiTable is hashed columns, not a name-sorted array bisected per call op: the isel asks the callee ABI three to four times per call op (outgoing-arg bytes, the argument moves, the class column), and a bisection over 8.5K names walks the shared prefix of thirteen of them per ask - MEASURED at 251 of the isel's ~840 samples in a pool-of-one (MAXON_MAX_PROCS=1) sample profile of the self-compile (compareBytesOrdinally + entryFor). One Array.hash probe over the callee's bytes with linear probing (a Map is refused on the worker path, E3143) reads 85 samples; the names are one flat ByteArray plus a starts column, so a worker's copy is five array clones instead of two allocations per callee per worker, and the comparator-closure sort is gone. (2) lowerUnit starts on the empty TargetModule and RdataRequestLog the previous unit's hand-over left behind, so IrModule.create (7 allocations) and the log (2) are minted once per unit, not twice. (3) The rdata fold returns before minting a label map for a function that logged no request, which is nearly every one (731 jump tables and 88 float islands across 8.5K functions). Self-compile (--metrics, same sources): pool-of-one isel 1,289.5 -> 1,012.9 ms (the serial isel before the pool was 1,207.6), its allocations 7,548,016 -> 7,252,332; 12-worker isel sum 3,379.2 -> 2,634.8 ms; regalloc row allocations 144,382,259 -> 143,740,374 (the table's per-worker copies and its sort); total 253,163,221 -> 252,587,013; exe and .ir byte-identical to the pre-change compiler. The 12-worker isel sum still sits ~1,600 ms above the pool-of-one figure with identical allocation and byte counts at 1 and 12 processors, so that excess is SMT/memory contention and not work: 7.25M isel allocations, one box per Target op, through one allocator. phase:isel allocations -5,504 at rung 0 to -22,909 at rung 5, x1.96 per doubling unchanged. | 4,541,463 | 6,886,512 | 11,574,802 | 20,953,354 | 39,732,152 | 77,376,422 |
| 2026-09-13 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | runtime/ source tier: a second library root read on every compile, plus a per-path provenance memo (QueryDatabase.fileProvenance). The tier's own per-file provenance probe resolves the path and the project root against the working directory and tests containment, at ~100+ allocations a question asked 2-3 times per file per compile; memoizing it takes the tier from +29,732..+49,038 to -24,194..-40,048 allocations against the pre-change compiler across rungs 0-3, emitted code byte-identical. The prior 'about four String allocations per question' figure in StdlibSource.maxon was measured wrong and is corrected at its six citations. | 4,521,415 | 6,864,742 | 11,549,624 | 20,921,378 | 39,686,597 | 77,303,633 |
| 2026-09-13 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Clock family moved from Std-IR builders to runtime/Clock.maxon source (__clock_now_unix_s, __uptime_ms); runtime functions are no longer classified LibraryFacts.unreachable so their bodies lower. Emitted code is byte-identical to the builder's. The sourced body needed a visibility admit-list in SemanticCheck.calleeVisibleFrom, whose first conjunct isCompilerInternalCallee is NOT allocation-free -- it routes through isBuiltinConformanceImplName -> splitQualifiedName at ~23 allocations a call, measured 22.3/23.2/23.8 across rungs 0-2. Asking the ordinary visibility rule FIRST (an admit-list only turns a refusal into an admission, so the orders are equivalent) recovers -23,426/-41,633/-77,961/-150,705 allocations at rungs 0-3. | 4,531,141 | 6,874,696 | 11,560,167 | 20,933,034 | 39,700,434 | 77,321,986 |
| 2026-09-13 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L11 (children and POSIX subprocess pipes join the netpoller; the 64-slot process store and park kind 2 retired): this change measures ZERO in the compiler at every rung. MEASURED against a control, not inferred: the pre-change compiler was built from HEAD sources by the L11 binary, and BOTH were run from the SAME slot path in one session (temp/l11/scale-control.log, temp/l11/scale-change.log), which is the remedy this instrument's own `minted at` note prescribes for the path-length term. Allocation delta change-minus-control by rung: -8, -5, +40, -34, -79, +14 — alternating sign, no growth with the rung, magnitude at most 79 against 4.5M at rung 0 and 77.4M at rung 5. Bytes are 0.0015% LOWER (379,696,912 vs 379,703,052 at rung 0; 8,536,951,094 vs 8,537,079,258 at rung 5), consistent with StdOp.osWaitHandles and its ~80 exhaustive-match arms being deleted across every backend. ⇒ THE GROWING TERM AGAINST THE PREVIOUS ROW IS NOT THIS CHANGE'S: the control reads the same deltas against that row (+10,492 at rung 0 rising to +27,902 at rung 5) as this tree does (+10,488 to +27,924), so the whole of it belongs to the commits landed between that row and HEAD. A reader diffing this row against its predecessor without a control would have attributed it here. Emitted-runtime structures are the instrument's blind spot (the corpus spawns no children and reads no pipes), so what follows is structural and is gated by cases rather than measured here. THE ONE REAL SCALING DEFECT THIS RUNG FOUND AND FIXED is the O(n) timer cancel scan the L10 row filed as debt: emitGtTimerStoreRemove walks the whole live timer heap under __sched_lock, and this change routed two new high-frequency streams through it — every child exit, and every pipe-read readiness, which fires once per chunk boundary of every streamed child output — NEITHER of which ever arms a deadline, so every one of those scans was a search that could only fail (T sleepers streaming M chunks from C children paid O(T*(M+C))). The cancel side now branches on the same "deadline != 0" word the arm side branches on, at all four sites (__np_pd_ready_one's wake, __np_pd_drop's single and group arms, and __np_pd_deadline's re-arm, which had the same defect); a wait that armed nothing costs 0 steps. A NOTE IS NOT A GATE AND THAT IS THE LESSON HERE — L10 recorded this scan as debt in a plan file and the note protected nothing while this rung multiplied its traffic a thousandfold, so the property now has a witness (__Builtins.schedTimerScanStepCount, counting entries INSPECTED rather than cancels attempted, so a guarded call reads 0 where a call count reads the same either way) and a case that reads it with a positive control. What remains filed as debt is the residual O(n) for a cancel that really does have an entry to find; the fix is Go's, storing the heap position back into its owner. The other new runtime structures are bounded by construction: the Windows child-key allocator is a free list threaded through the pd records (O(1) alloc and release, sized by PEAK concurrent children rather than cumulative), and the multi-source park group is capped at 3 members by its fixed scratch, so its walk is bounded by the group and not by anything global. | 4,551,943 | 6,897,502 | 11,586,917 | 20,967,770 | 39,751,098 | 77,404,394 |
| 2026-09-13 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L12 (x64-windows IO folded onto the ONE scheduler netpoll port; overlapped sockets; a pre-existing exit-drain defect fixed): this change measures ZERO in the compiler at every rung. MEASURED AGAINST A CONTROL, NOT INFERRED: the pre-change compiler was built from HEAD sources in this same session and BOTH were run from the SAME slot path (temp/l12-scale-control.log, temp/l12-scale-change.log), which is the remedy this instrument's own note prescribes for the path-length term. Allocation delta change-minus-control by rung: +11, -68, -76, -1, -71, -18 � alternating sign, no growth with the rung, magnitude at most 76 against 4.6M at rung 0 and 77.4M at rung 5. Growth ratios are identical to the control at every rung (x1.50 x1.67 x1.80 x1.89 x1.94). Bytes are 0.017% higher at rung 0 and 0.0015% at rung 5, consistent with one new op (StdOp.osSocketOverlapped) and the socket emitters entering, against StdOp.osIocpCreate and its ~52 exhaustive-match arms leaving. => THE GROWING TERM AGAINST THE PREVIOUS ROW IS NOT THIS CHANGE'S, FOR THE SECOND ROW RUNNING: the control carries essentially the whole of the +71,477 at rung 0, so it belongs to commits landed between that row and HEAD. L11's row warned about exactly this and the warning earned its keep � a reader diffing this row against its predecessor without a control would have attributed it here twice over. Emitted-runtime structures are this instrument's blind spot (the corpus opens no socket and reads no pipe), so what follows is structural and is gated by cases rather than measured here. THE CHANGE IS A NET SCALABILITY WIN AND THE HEADLINE IS DELETION: two UNBOUNDED SPINS are gone � the dropped reader's busy-wait on ioParked == IoParkedDrainDone, and the PAUSE loop in the hand-assembled completion thread � each replaced by a park on the poller, along with the whole second completion port and the OS thread draining it. New structures are bounded by construction: the pd table is INDEXED AND NEVER ITERATED (three readers of the capacity word, all bounds or grow tests), so the parity split that now keys a descriptor at 2*fd costs SLOTS AND NO TIME � memory 2^ceil(log2(2*handle))*8 bytes, bounded by peak handle count because Windows hands out the lowest free handle index; and __np_op_open/__np_op_close per operation is O(1) with no allocation in steady state, since key recycling returns the same index and the record is already carved. WHAT IS FILED AS DEBT: a __mm_alloc/__mm_free pair per socket send and recv for the 24-byte WSABUF scratch, through the FULL managed allocator rather than a slab bump � O(1), roughly 3-5% beside the WSARecv it accompanies, and the fix is to move the WSABUF into the GT struct beside the OVERLAPPED that is already there, which is a layout change next to the hand-assembled chunks and wants its own commit. | 4,623,392 | 6,967,136 | 11,651,835 | 21,024,903 | 39,789,895 | 77,414,565 |
| 2026-09-14 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L13 (server-side TCP: bind/listen/accept/getsockname parking on the netpoller, four native lanes): this change costs a FLAT ~+4,490 allocations at EVERY rung against the L12 row (+4,520 +4,450 +4,464 +4,512 +4,516 +4,464 by rung, the instrument's own delta column), and the compiler-side half measures ESSENTIALLY ZERO. A term whose whole spread is 70 with no trend, across a corpus that grows 32x, is not a scaling term: the ~2,000 lines of new listener/netpoll emitters, the new StdOp.osSocketServe with its ~52 exhaustive-match arms, the four per-lane lowerings and the four new ws2_32 IatSlots cost nothing that scales. Growth ratios are unchanged at every rung (x1.50 x1.67 x1.80 x1.89 x1.94 allocations; x1.66 x1.82 x1.89 x1.95 x1.96 bytes). THE FLAT TERM IS PARSED STDLIB AND IT IS THIS CHANGE'S: every compile parses the whole stdlib whether or not the program mentions it, and this adds ~91 lines of it (stdlib/TcpListener.maxon at 54 lines, +16 in Builtins.maxon for __ManagedListenerError, +21 net in TcpClient.maxon). The L10 row measured the same effect at ~25 stdlib lines for +1,351, i.e. ~54 allocations per line; 91 lines predicts ~4,550 against the ~4,490 measured. ATTRIBUTED WITHOUT A CONTROL, AND THE REASON IS STRUCTURAL RATHER THAN LAZINESS. The two rows before this one both ran a control and both found the growing term belonged to other commits, so the omission is deliberate and argued: (1) the term here is FLAT, which cannot be a scaling defect; (2) neither commit landed since the L12 row (54f1ada5cf, 15ee1f41a0) touches stdlib/ or runtime/ source at all, so neither can own a parsed-source term; (3) the magnitude matches the known per-line cost. AND THE CANONICAL CONTROL IS IMPOSSIBLE FOR THIS CHANGE, WHICH IS WORTH RECORDING: building HEAD sources with the change binary -- the method both previous rows used -- fails with E4016, because the change binary installs the listener runtime and transcribes __ManagedListenerError while HEAD's stdlib declares no such enum. That refusal is the BuiltinErrorOrdinalCheck firing in the direction opposite the seed trap, and it is independent confirmation that these checks are driven by the INSTALLING RUNTIME rather than by scanning the corpus -- the property the whole error-enum design of this rung rests on. Emitted-runtime structures are this instrument's blind spot (the corpus binds no socket and accepts no connection), so what follows is structural and is gated by cases rather than measured here. THE NEW SERVER PATH ADDS NO SCAN: a listener is an ordinary poll descriptor in the same indexed, never-iterated table, accept parks on the listener's OWN record rather than on a per-accept minted source, and the Windows road reuses the existing RegisterWaitForSingleObject band -- so a second acceptor meets the one-waiter-per-direction rule in O(1) instead of stranding. bind/listen/accept/getsockname are O(1) kernel calls with no runtime-side structure behind them. WHAT IS STILL FILED AS DEBT, UNCHANGED BY THIS RUNG: the __mm_alloc/__mm_free pair per socket send and recv for the 24-byte WSABUF scratch (L12's row), and the residual O(n) timer cancel scan for a wait that really did arm a deadline (L11's row). | 4,627,912 | 6,971,586 | 11,656,299 | 21,029,415 | 39,794,411 | 77,419,029 |
| 2026-09-14 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Rung 5 of issue #1 (x64 memory-destination ALU fold; scheduler builders a constant function of RuntimeUsage). The x64 isel fuses loadIndirect -> binOp/binOpImm (add, sub, and, or, xor; qword) -> storeIndirect of one word into x64AluBaseDispReg/Imm32, emitted at the store, refused where a second reader, an intervening memory write (stdOpMayWriteMemory, now the one predicate LICM and GuardedAccessJoin also ask), a SIB address or a fused compare's flag window forbids it. MEASURED AGAINST A CONTROL (HEAD built by the slot, same slot path, interleaved, --repeat=1; temp/rung5/opt-scale-{control,defs}-7..12.log): at rung 5 isel allocations -14,473 (3,481,391 -> 3,466,918), isel bytes +26.3M (+8%), isel CPU x1.16-1.29 across rungs 0-4, total CPU x0.995-1.003, emitted code -14,880 bytes. Isel grows x1.97 per doubling in allocations and bytes, so linear. The isel CPU is the census's one extra op walk, whose largest leaf is stdOpMayWriteMemory (36 of ~30,000 samples): each StdOpMeta read is a match over every StdOp variant. Two defects in the first cut were found by this pass and fixed: memoryDestinationAluOf and memoryIndexScaleOfFactor looped over allCases, which builds an array per read (+456,504 isel allocations at rung 5), and seven per-worker columns copied per-value facts the ops already carry (+145M isel bytes); the census now reads them off the defining op through StdValueDefs, rebuilt per function. The remaining +26M is one StdValueDefs per worker, sized to the largest function it sees. Self-compile 40.5 s -> 40.7 s (two interleaved rounds each, pre-optimize tree); fixpoint byte-identical. The scheduler half is the instrument's blind spot (the corpus runs no green thread): the child-pipe and streaming bodies install in every green-thread program and DFE sweeps them, byte-identical output for five programs, and __gt_park's clock-keeping is guarded by a seeded run-time word, 0.00% on a 20,000-park loop. | 4,726,068 | 7,071,267 | 11,758,790 | 21,137,439 | 39,913,757 | 77,560,963 |
| 2026-09-15 | C:\Users\Eric\Dev\maxon\.claude\worktrees\borrow-check\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.claude\worktrees\borrow-check\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Immutable XOR mutable (storage provenance: per-SSA-value root sets, per-callee summaries as a least fixpoint with stale-only re-traces, access paths with field distinctness where the stores are visible, reachability liveness of immutable names, write-time E3078/E3019/E3159 checks): measured SAME-PATH against the upstream a582138442 binary swapped into this worktree's slot (temp/scale-base.log), because this row is minted in a worktree whose path differs from the previous rows' and a cross-path delta is unattributable. First implementation: +84,738 ... +720,728 allocations by rung (+0.93% at rung 5; parse +543k per-binding site recording plus a DeclaredEnum box per valueIsManagedHeap query on ranged aliases, stdFanOut +162k from ~30 provenance columns copied per Std function, semanticCheck +79k), all linear. Two optimize passes: valueIsBoxedUnion memoised per type name; site facts deferred into reused per-parser scratch and filed only where something can ask; one FiledProvenance box per Std function; dense rank arrays, walk-stamped store slots, scratch reuse; project.opRanges.get no longer called for every op of every function in checkCalls (+583k at rung 5 after the write-time checks landed); indexDefinitions writes definition/hop columns directly instead of two boxes per op; three superlinear scans removed (per-door probing of every binding, per-var-site scan of all write targets, O(D^2) E3077 withdrawal). Residual products bounded by ONE function's size (writes x bindings x reads x (arms+loops) in rootReadAfter; bindings per write in liveLetSharingARecord/liveBorrowerOf; per-query function scans in collectFieldStores and rootPutIntoSlotBefore) cannot move on this corpus, which grows function count not function size; unmeasured here. | 4,603,239 | 6,946,005 | 11,628,437 | 20,996,685 | 39,751,710 | 77,356,111 |
| 2026-09-15 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | PhaseProbe brackets a main-thread phase with the monotonic process totals (processAllocTotal/FreeTotal/AllocBytes): main-thread byte figures now include each box's header, so the byte trend steps up once here by header x boxes | 4,708,821 | 7,053,014 | 11,738,357 | 21,112,443 | 39,878,999 | 77,506,490 |
| 2026-09-16 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Land A: a `let` message argument is LENT, not moved — `__share_<T>` marks the graph shared (2^61, beside the immortal 2^62), a marked record's count steps are atomic, and a static freeze (E3160) refuses every door through which a lent graph could be written: a parse-time tier in the parser and a whole-program tier in StorageProvenance with one memoized BFS per lend over the block graph. Measured on the landing tree. Allocations rise x1.50 to x1.94 per doubling — the corpus's own rate — and the tier is allocation-neutral here because the scale corpus spawns no service, so every freeze door is gated off by `spawnsAnyService()`: this row is a no-regression reading for programs that do not lend, not a measurement of the freeze. The CPU column is NOT comparable with the row above it (different session), and nothing here is attributed to it. | 4,726,258 | 7,077,266 | 11,776,230 | 21,177,430 | 39,998,326 | 77,734,340 |
| 2026-09-16 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | E3019 widened to a callee's field write through its parameter, with the receiver exemption carried transitively (the record-write closure is now taken TWICE over one seed — unexempted for the `let`-global question, exempted for the `let`-binding one) and a union-typed parameter admitted as a mutable scrutinee. Allocations move by +25 to +85 per rung, FLAT across the doubling rather than growing — the fourth mask column is one array per compile, not per-program work; the 83 `let`→`var` and the five loop restructures change no allocation shape. | 4,727,459 | 7,079,224 | 11,779,630 | 21,183,852 | 40,010,640 | 77,758,555 |
| 2026-09-17 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | /land #2 (the defect queue): end labels checked on every block, enum/union header checked, `from` through Set/List/Vector aliases and InitableFromArrayLiteral (the sweep now collects `<Name> from [` heads and interns a vector alias's element array), an inline `i64.min / -1` guard on signed `/` where neither the divisor excludes -1 nor the dividend excludes i64.min, sched debug-stream emitters (no code without --debugstream), float.hash fold, stdlib bound checks. Allocations vs the previous row: +15k at rung 0 rising to +578k at rung 5 (0.7%), the delta growing with the program — a per-program cost, linear (total allocs x1.94 at the top doubling). Not attributed per phase: no control binary was measured. | 4,904,945 | 7,269,643 | 11,995,937 | 21,451,810 | 40,382,009 | 78,336,733 |
| 2026-09-17 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Land B — front-end fan-out: freeze gap closed (B0), transfer walks carry a DAG with a visit table (B1), the per-file parse writes no shared index state and merge renumbers every generic-instance id (B2), a worker-safe parse path (B3), FrontEndPool lex/parse workers with per-worker index clones (B4), E3162, bare calls resolve to their one visible declaration. Allocations +2.2M at rung 0 rising to +13.1M at rung 5, GROWING with the program (≈+17% at rung 5): per-file artifacts own what they carry (ops and index records cloned where they enter an outcome), row-set answers, per-parse ParserAnchors. Every phase stays linear (top-rung ratio ≤ x1.99); frontEndPool x1.88. Self-compile wall 42.3–42.8 s (pre-B4) → 38.6–39.5 s, 3 of 3 interleaved. | 6,974,043 | 9,486,612 | 14,795,788 | 25,497,443 | 47,148,184 | 90,841,926 |
| 2026-09-17 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Land C: checkUnusedExports credits a type name once per reader file (one (reader, name) key set replaces each walk's own visited set; each file's path text, module directory and library bit are taken once), and semanticCheck's provenance walk resolves each body's calls ONCE per body keyed by function index — the walk's passes and the edge staging read those rows instead of hashing the callee name — keeps store slots in a per-walk table keyed by the whole (address, offset) key, and files each body's parameter edges after every fixpoint trace so collectProvenanceParamEdges traces nothing and releases the log once it has read it. READ THE PHASE COLUMNS, not the totals: phase:checkUnusedExports allocations 737,593 -> 289,274 and bytes 46.8 MB -> 16.4 MB at rung 5, phase:semanticCheck allocations 2,079,893 -> 2,079,267 and bytes 166.7 MB -> 171.7 MB (the per-call call-site rows), control and change ladders measured in this session. Against the previous row the whole-compile totals read 90,841,926 -> 91,034,773 allocations and 11.283 GB -> 11.629 GB at rung 5, but two spec-only commits landed between the rows and a total varies run to run with the backend pool's distribution of functions — the control compiler itself measured 91,483,681 / 11.654 GB here. Every phase stays x1.9-2.0 per doubling. Self-compile, three interleaved pairs: semanticCheck 6.20-6.25 s -> 3.00-3.03 s, checkUnusedExports 4.76-4.79 s -> 0.57-0.59 s, output byte-identical. | 7,238,569 | 9,741,008 | 15,041,164 | 25,731,153 | 47,366,532 | 91,034,773 |
| 2026-09-20 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | enum implements clause files a ConformanceDecl; enum witness credit in the library reach walk keyed by interface (index built once per walk), swept conformance index covers enums, declaredConformersOf for the mutation summary | 6,734,366 | 9,757,360 | 15,189,565 | 25,948,724 | 47,726,614 | 91,682,475 |
| 2026-09-20 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Per-file tuple-alias scoping: a tuple typealias resolves in the file that declares it. A per-declaring-file roster maintained incrementally by the single writer of tupleAliases, a three-tier scopedTupleAlias read door (readers-own-file, nameable, bare), a sweep gate that resolves eagerly only a declaration already read in the readers own file, and reader-aware denotedSlotType and sweptStructTypeOf tuple arms. MEASURED AGAINST A CONTROL on this same path, interleaved: stash the change, rebuild, ladder (temp/ctl-scale.log), restore, rebuild, ladder. Allocation delta by rung 1-5: +1,094 +1,088 +1,239 +1,599 +2,440 - FLAT across a 32x corpus and +0.0027 percent at rung 5. multiplyDeclaredTupleAliases stays empty for any program in which no two files declare one name - the first declaration of a name returns on a tupleAliases.get miss before it is touched, and the read door then falls through on a miss on an empty map. nameableTupleAliases does NOT stay empty, and an earlier draft of this row claiming both did is corrected here: its upsert sits ABOVE that early return and fires for every alias nameableFromAnywhere admits, and Parser.typeAliasVisibility forces Visibility.global on every alias in a stdlib source, so stdlib Map alone puts Map.Entry and MapIterator.Entry in it on every compile. Two upserts per compile, which is why the flatness above is unaffected. The sweep gate short-circuits on allFilesFolded in the real parse, so what the delta above actually buys is the sweep-time FilePath.equals, which lower-cases both whole paths on Windows - not a toString, which returns the field and allocates nothing. A contested and a contest-removed program compile to BYTE-IDENTICAL binaries. RUNG 0 IS EXCLUDED, AND THE REASON IS A MEASUREMENT OF THE INSTRUMENT: re-running the ladder on the IDENTICAL binary over the IDENTICAL tree moved rung 0 by +247,561 allocations while rungs 1-5 moved by at most 47, so the noise floor is about 50 allocations from rung 1 up and rung 0 carries none of the precision a delta of this size needs. A rung-0 figure is not evidence about any change, and an earlier draft of this row that attributed one to the preceding commit 5c2cab9116 is WITHDRAWN for that reason. | 7,102,948 | 9,866,630 | 15,200,657 | 25,960,760 | 47,740,650 | 91,700,365 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | PoolSizing: BackendPool, StdPassPool and FrontEndPool derive min(P, jobs) and mint the "W worker(s) over P processor(s)" line through one helper beside PoolDispatch, with one Runtime.processorCount() read and the processors-below-one floor on all three. No pass, IR op or indexed collection was added, so the ladder is read for shape only: rung-over-rung allocation ratios stay at the corpus growth (x1.5 to x1.9 against emitted code growing x1.62 to x1.96), linear. The per-rung delta against the previous row is NOT this change's: that row predates 8f515b17c4, 72e336c5df and 8ab8e3950e, which are where the drop comes from. Three PoolSizing records per compile is the whole allocation cost of this refactor and is below the instrument's ~50-allocation noise floor from rung 1 up. | 6,951,863 | 9,126,850 | 13,779,866 | 23,175,338 | 42,206,844 | 80,574,080 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Fallthrough join reconciled like a merge: a value moved in an arm that ends `and fallthrough` is dropped on the fallen-into arm's dispatch edge, through the existing two-edge idiom (movesALiveBinding, an edge block, reconcileMovesAtTwoEdgeMerge) — no new pass, IR op or indexed collection. Read for shape only. The per-rung allocation delta against the previous row (which is this same tree one refactor earlier) is the cost of the fallthrough dispatch-edge reconciliation on a corpus whose matches fall through rarely; a first draft that allocated an empty array per match arm read +436 to +5,781 across rungs 1-5, doubling per rung, and the reviewer's finding removed it. Ratios stay at the corpus growth: linear. | 6,951,955 | 9,127,061 | 13,780,277 | 23,175,959 | 42,208,245 | 80,576,817 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Fallthrough dispatch-edge reconciliation, final shape: the two-edge join helper is called only under `prevFallthrough and movesALiveBinding`, returns the edge block id, and the per-arm record the previous row's draft minted on every match arm is gone. This row supersedes the previous one; a match with no fallthrough allocates nothing new, and the remaining per-rung delta is the instrument's ~50-allocation noise band. | 6,951,831 | 9,126,864 | 13,779,896 | 23,175,337 | 42,206,843 | 80,574,059 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | FunctionAliasRegistry: function-type aliases file-scoped like ranged ones (rows per declaring file, a shape-contest fixpoint minting one row per distinct shape, scoping at the name-resolution doors, E3063 for an exported contest). Read against a CONTROL built from HEAD in one session: the first shape cost +14.5k allocations at rung 0 and +23.9k at rung 5; per-phase attribution against the control found the growth term was IndexFingerprint.openGroup/closeGroup storing a label String per group per FOLD in valuesOnly mode (6 groups after this change, 5 before) and the constant was nameable filed eagerly on every alias record per fold. Gating the group store on label detail and filing nameable only once a name is contested leave +2.4k at rung 0 and +6.6k at rung 5, linear (rung-over-rung x2.0-2.1 on totals, unchanged), CPU within the noise band. What remains is one allocation per fingerprint.note per fold for the three new registry maps and one declaredNames array per compile. Debt filed: ProgramSignatures.fingerprint() allocates about 170 times per FOLD (43k at rung 0, 180k at rung 5) for a self-consistency check; note() could be allocation-free. | 6,956,288 | 9,131,246 | 13,784,465 | 23,180,362 | 42,213,208 | 80,583,085 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Existential deep clone through a per-conformer clone word in the witness table (header 40 to 48 bytes), a closed-world gate over every conformer of the interface (the gate reads the stamp), an in-flight set in memoizedAggregateCascadeAnswer that turns a hang on a conformer holding its own interface into E4014, and the stamp gate widened to the cloner installer's roster. Read for shape only: rungs 0-5 +530 to +2,156 allocations, doubling with the corpus (linear), against the previous row. The per-compile cost is the interface-slot scan the clone-word stamp is gated on; no corpus program holds an interface-typed field, so the roster walk and the blame walk never run there. | 6,957,210 | 9,132,210 | 13,785,618 | 23,181,828 | 42,215,184 | 80,586,351 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Existential clone gate, after /optimize: the conformer verdict under an enclosing gate walk was recomputed per holder (a blanket in-flight suppression of the memo), giving 17.5 parse allocations per (holder type x conformer) pair — quadratic in program size and invisible to this corpus, which holds no interface-typed field. The new tests/ladders/genexistentialclone.sh (knobs: holders, conformers, padding types; a String-field control) read holders x conformers doubling at x2.16/x2.30/x2.50 before and x1.01/x1.05/x1.10 after; the 64x64 point fell from 176,322 to 1,942 parse allocations. The fix: an ordered walk-root stack with a depth rule (a walk keeps its answer unless it broke a cycle against an ancestor root) and a per-interface memo of the conformer verdict, journaled like deepCloneAnswers. This row supersedes the previous one; the residual against it is about 2 allocations per distinct aggregate name the gate walks (the walk frame and one more map in freshIndexes), linear, attributed by construction rather than measured. | 6,957,703 | 9,132,738 | 13,786,153 | 23,182,575 | 42,216,226 | 80,588,011 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | regalloc: a live row enumerates its live values through a two-level summary (BitRow in RegBits.maxon: one summary word per 64 row words, one top word per 64 summary words; add/remove propagate only on an empty/nonempty transition), replacing bitsetCollectRow's walk over every one of values/64 words at every clobber op of the liveness sweep, every screen-fired op of the splitter's pressure sweep, and every peak/split zeroRow. A rung-5 sample profile put 10.4% of in-text CPU in bitsetCollectRow under applyForbidden and analyzeBlockPressure; the new row-words visited counter (regalloc stats line, --log=codegen:debug) read 47,084,746 at rung 5 with a one-level summary (x3.93 per doubling, 98% the summary scan) and 2,422,482 with the second level (x2.28). Control-normalized over 5 interleaved rounds on the rung-5 corpus: regalloc:liveness 2.46x faster, regalloc:splitting 1.47x faster than BASE 0205680a63; the pre-change ladder read liveness x3.11/x2.92 and splitting x2.74/x2.43 at rungs 3->4/4->5. Emitted bytes identical to BASE over the rung-5 corpus and over maxon-bin itself (cmp: 0 differing bytes). Allocations +24,859 of 80.6M at rung 5 (0.031%): one summary and one topSummary array per BitRow per function (liveness 2 rows, coloring 1, splitter 4), linear in function count; the per-function PressureSweepScratch that owns two of them predates this change. Gate: tests/cli/regalloc-live-row-walks-scale-with-the-live-set (dense walk: 263 row words per extra statement; summary: under the bound of 16). | 6,963,880 | 9,139,602 | 13,794,245 | 23,193,071 | 42,231,475 | 80,612,863 |
| 2026-09-23 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | LSP maxon/projectLoading notification, VS Code status bar, and the Windows subprocess name search (CreateProcessA order, PATHEXT-only for an extensionless name, absolute answers, case-folded environment overrides; new StdOp.osPathQuery lowered on x64-windows only). Measured against a control built the same way from HEAD 22fbb88ab (git archive into temp/, built by the same slot binary): allocations -306 at rung 0 to -12,516 of 83.1M at rung 5, bytes -3.4 to -4.7 MB, emitted code bytes identical at every rung; no phase moved more than 9,265 allocations (signatures -9,265, load -4,740). The ladder corpus spawns no subprocess, so the new walk is not exercised here; the change adds an op arm to each pass and no algorithm. | 7,717,860 | 10,205,209 | 15,040,828 | 24,593,972 | 44,228,954 | 83,092,511 |
| 2026-09-24 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | try over a deferred (unresolved) receiver defers to E3004: DeferralSourceTable gains a chainCallKinds column read by every try door and the _ = door above a per-statement floor; an undeclared callee's try target is deferred and its async promise unresolved instead of an invented int. Measured against a control built the same way from HEAD b930f98da (sources stashed, same slot binary): allocations +1,350 at rung 0 to +8,361 of 83.1M at rung 5 (growth x1.14..x1.78 per doubling, linear); by phase at rung 5 only parse +5,078 (frontEndPool mirrors it) and signatures +3,259 move, the rest within 10. The corpus writes no undefined call, so the deferral paths themselves are not exercised here. | 7,720,908 | 10,209,121 | 15,046,847 | 24,604,233 | 44,246,745 | 83,125,713 |
| 2026-09-24 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | a deferred member chain's argument lists are parsed rather than skipped, so errors inside them are reported (an untyped closure argument defers its parameter types). Measured against a control built the same way from HEAD b19320440 (sources stashed, same slot binary): allocations +10, +24, +79, -1, +24 at rungs 1-5 - flat, within scheduler noise; the corpus writes no undefined call, so the deferred-chain path is not exercised here. | 7,723,580 | 10,212,904 | 15,052,754 | 24,614,505 | 44,265,850 | 83,162,365 |
| 2026-09-24 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | one 'has a definition' fact (ProgramSignatures.definesCallee, declaresCallee asked first) for the parser's deferral doors and SemanticCheck's trace; a contest or static/instance re-key moves EVERY per-declaration sweep fact through one roster (DeclarationSweepFact), so no residue is left on the source key; an extension instance method beside a type-body static registers as the instance member; E9003 for a declaration the sweep missed; a refused function-backed enum case called from another file defers. Against a control built the same way from HEAD 13fb95314: allocations -3,428 at rung 1 to -32,463 of 83.1M at rung 5, all in phase:parse - definesCallee asks the allocation-free declaresCallee before isCompilerInternalCallee (whose splitQualifiedName slicing HEAD ran first on every try target); ~8.3 allocations saved per added try site (3712 at rung 5). The corpus has no extension, contested name or static/instance pair, so the re-key is not exercised here. | 7,721,090 | 10,209,432 | 15,047,373 | 24,605,220 | 44,248,758 | 83,129,856 |
| 2026-09-24 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | E3168: a function declaring throws must be able to throw (some block ends in throwError/propagateError). Phase 1 ORs one flag over the throws-clause loop and allocates nothing in a program whose every clause is honoured; the position-keyed candidate index is built only when a candidate exists. The 15 compiler functions that could never throw lost their clause, and their callers lost their try. Against the previous row: allocations within noise of flat at every rung (+14 at rung 0, -3 to +79 between, +15 at rung 5). The corpus declares no unthrown clause, so phase 2 is not exercised here. | 7,721,104 | 10,209,429 | 15,047,408 | 24,605,299 | 44,248,834 | 83,129,871 |
| 2026-09-23 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Debugger stage 3 optimization pass (spliced bodies carry their bindings). Measured against the stage-3 tree before this pass, same path: rung 5 allocations 91,565,264 -> 88,182,926 (stage 2 was 80.6M); regalloc:rewrite CPU at rung 5 46.3G -> 2.5G ticks, per doubling x5.22 -> x1.81. THREE causes. (1) Every name of a spliced callee's PARAMETER is the caller's argument value, and the harvest touched and ranged each name over the whole caller: one value in main carried 519 names at rung 5 (135/263/519 at rungs 3/4/5), touches grew 270K/682K/1.94M. A name now applies only in blocks whose inline chain holds its site (DebugNameIndex: names grouped by value then site by two counting passes, looked up per enclosing site), touches 192K/383K/764K, linear, and touches are columns bucketed by op anchor instead of a sorted array of records. (2) The stdlib stable sort was O(n^1.5): a typealias nested in an extension loses bits(64) unsignedness, so nodePowerBetween's top-bit scan read 2^63 as negative and every node power was 0, and mergeTopTwo stamped the merged run with the left run's power; with both fixed a 200K-element sort does 5.1M compares instead of 48.2M (spec case array-sort/driftsort-compare-count-grows-as-n-log-n; the nested-alias defect itself is not fixed here). The harvest's two sorts are gone. (3) Only the LAST name of a shared value got live-through runs: main's acc covered 18 percent of the scaleDeepBlocks body it is passed into (3 rows); every applicable name now gets them, and a run opened at block entry starts at the block's first byte so alignment padding no longer splits it: 1 row, 100 percent. Carrier copies removed: link rebased every run into a fresh record (link -640K, now below stage 2), the splice copied every run (resolved in place), and encode merges abutting runs of one name (encode -345K). Rung-5 sidecar 17.64MB -> 17.36MB with full coverage; the compiler's own 17.37MB -> 14.49MB. What remains over stage 2 is owed: regalloc +1.84M and writeDebugInfo +3.52M are the bindings of called-once and multi-site spliced bodies (main holds 279,535 local rows at rung 5), inlineLeaves +169K is one DebugLocalDecl per spliced binding (the per-copy type and folded-record clones are gone). | 7,831,201 | 10,926,127 | 15,723,975 | 25,905,686 | 46,795,529 | 88,182,872 |
| 2026-09-27 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | log-as-a-service /land (registry of replaceable defaults, SharedValue, float union payloads, nanosecond clock, E3176, slog-style stdlib Log replacing the compiler's own logger). Measured against a CONTROL built the same way from BASE 1d3610cc8 at one path (temp/opt-scale-ctl-1.json): +259,623 allocs at rung 0 and +256,969 at rung 5, FLAT across rungs = the larger stdlib (Log, LogHandlers, Clock, Builtins) parsed per compile; the delta to the 2026-09-23 row below also carries the commits landed since. Before the optimize pass it grew with size (+517,804 -> +2,782,873) from: a SpawnGate allocated per token past a default (Queries token walk, 548,649 allocs at rung 3); the whole-program service survey and a per-call service-roster build running for every program because stdlib now declares a default (now keyed on an op-keyed registryUseSites table and a once-built message index); an E3173 closure per global initializer (now one closure); a SourceRange per call in argument widening. Self-compile wall time, 4 interleaved rounds, minimum: control 82,419 ms, before 91,268 ms (+10.7%: live-key digest in the signature memo key and declaration hash forced a full re-parse and a fresh index copy per worker), after 83,170 ms (+0.9%). | 8,941,723 | 11,873,970 | 17,463,481 | 28,260,065 | 50,269,814 | 94,489,348 |
| 2026-09-27 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | hot-path compiler logging removed: the PassLog buffer-and-replay machinery (StdUnit's per-function capturedLog array, per-worker PassLog, beginFunction/beginStep per function, replay), per-op/per-block/per-function trace and debug lines in CSE, foldConstants, foldEstablishedGuards, LICM, refineValueRanges, threadConstantBranches, unswitchInvariantGuards, inlineLeaves (called-once refusal and splice-budget lines), dfe and valueTupleReturn's log-only function walk, and four front-end lines. Per-pass banners/summaries, pool lines, typeNames and the regalloc ring event kept. The delta to the previous row is NOT this change alone: that row predates the log-as-a-service review-fix rounds, which also changed the compiler (every-door handle conversion, closure shapes, the refused-overload set, retain routing). Against a CONTROL built the same way from 9fbb665d9 at one path: -1,539 allocs (-173,330 B) at rung 0 to -4,720 (-578,477 B) at rung 5, all in phase:stdFanOut (reproduced by a second pair of runs); self-compile minimum 83,237 -> 83,395 ms (+0.19%, noise); every x64-windows golden byte-identical. | 8,963,372 | 11,898,395 | 17,492,211 | 28,296,454 | 50,323,020 | 94,576,917 |
| 2026-09-27 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A literal cast to its destination's declared type is E3010; range-check sites carry the resolved alias record, so nested aliases and float-alias fields get guards. Every doubling ratio matches the pre-change control to the third decimal (x1.326 x1.469 x1.617 x1.778 x1.879). insertRangeChecks allocs fall (no alias re-lookup); stdFanOut/releaseIr rise ~5 allocs per Std-tier function for the fresh LiteralCastMap createFromStd owns; parse falls below control from rung 3. | 8,988,098 | 11,921,509 | 17,511,854 | 28,309,191 | 50,322,160 | 94,548,766 |
| 2026-09-28 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Sentinel lookups throw: argSlotPosition/indexOfField/indexOfCase/liveOwnerIndexOf and friends raise MapError instead of answering count() or -1; four duplicate name scans fold into IrInterface.namePositionIn; type-parameter position columns become TypeParamSlots. Emitted code byte-identical. Against a control path-built from 0f27be435 by the same slot: -11,023 allocs at rung 0 to -29,450 at rung 5 (signatures, parse, frontEndPool; insertRangeChecks -578 flat); self-compile min wall 49.4 -> 49.3 s, allocs 226.12M -> 225.96M. | 7,951,630 | 10,770,861 | 16,261,716 | 27,139,992 | 49,525,056 | 94,115,220 |
| 2026-09-30 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | generic mixed-instance layout descriptors: descriptor tables, closure descriptor capture, feed-shape reservation for Self-returning statics, owning by-reference type-parameter cells, template by-reference facts for generic functions | 8,090,988 | 11,019,777 | 16,728,523 | 28,040,180 | 51,296,977 | 97,625,553 |
| 2026-10-03 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | moves for async/send/closure capture, owned closure environments, type-name ambiguity and visibility, the two-stage tree lock; the self-compile at +6.5% versus fa9fa0b0c (51.0 → 54.3 s), accepted by the user because about 1.0 s is the compiler's own growth | 8,461,918 | 11,464,552 | 17,293,426 | 28,831,741 | 52,617,560 | 99,940,669 |
| 2026-10-03 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | duplicate-declaration blame (E3061, E3006, E3169) chosen by path identity in byte order and by role, not load order; type names committed once after the merge in path order. A/B against HEAD from one location (temp/opt-ab/one): +39,485 / +44,207 / +53,646 / +72,514 / +110,159 / +185,576 allocations, all in phase:merge — one pathIdentity (resolve + normalize, ~335 allocations) per source file plus funcSignatureFloors growth (+260 to +324); CPU inside the noise band. The row-to-row delta against the previous row also carries a non-flat location term (+539k at rung 0 with no source change), so it is not this change's cost | 9,025,093 | 11,935,133 | 17,344,372 | 28,897,855 | 52,714,191 | 100,098,260 |
| 2026-10-03 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | x64-windows moves to the wide Win32 entry points with UTF-8⇄UTF-16 conversion at every OS text boundary — runtime/WideText.maxon plus wide builders. A/B against a two-stage HEAD control from one location: a flat +16.9k allocations per compile at every rung (the larger Windows runtime compiled into each program: stdFanOut, lowering, IR cleanup passes); phase:load bytes grow ~720 per source file (WIN32_FIND_DATAW 592 vs 320 bytes, UTF-16 path scratch) with the allocation count unchanged; CPU 0.98–1.01, noise | 9,125,815 | 12,032,838 | 17,432,229 | 29,191,586 | 52,785,774 | 100,151,119 |
| 2026-10-05 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | spec-test speed: in-process cross-program library-parse cache (footprint + structural rebase), determinism fixes in the compiler pools (static job assignment, dispatch-order splice, retired worker handles, log flush barrier), canonical merge order, LineWays layout-order seeding (phase:encode x2.18→x1.96 at rung 5), distinctSwitchTargets open-addressed table (regalloc:blockOrder bytes x2.19→x1.96), name-resolution fixes; the cache's own bookkeeping is a flat per-compile cost in this single-compile instrument | 9,274,357 | 12,194,736 | 17,616,911 | 29,413,767 | 53,029,738 | 100,195,394 |
| 2026-10-06 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | persistent library cache: stdlib/runtime #if views, held parses and a library-first signature baseline persisted under the run-cache root; front-end pool adopts only as many workers as jobs. This single-compile instrument runs a namesOverlap corpus, so it measures the declined-baseline path: vs HEAD swapped into one path, warm −5,016 / +1,529 / +14,420 / +40,455 / +91,716 / +194,973 allocs (≈496 per user file, 0.19% at rung 5: the speculative per-file discovery before the decline); cold rung 0 pays +583,633 once per compiler identity and root (library lex, two baseline builds, pack writes + codec round trip). A pre-fix tree folded every user file twice before declining (+827,533 at rung 5); fixed by an O(1) overlap flag checked per file | 9,853,314 | 12,196,607 | 17,631,803 | 29,454,934 | 53,122,706 | 100,392,659 |
| 2026-10-06 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | whole-function exits share a hash-consed cascade of drop blocks (each exit keeps its innermost release inline, BranchCleanup keeps an emptied exit's own return tail), so a function's error-path code and register allocation are linear in its exits. Self-compile A/B against a HEAD-source control, 3 of 3 interleaved: 57.1-57.2 s -> 49.0-49.7 s wall, regalloc 18.8-19.0 s -> 10.4-10.9 s, code 18,371,373 -> 18,216,047 bytes. tests/cli error-path-drops: code growth per doubling 3.25-3.51x -> linear. Ladder vs the previous row: +75,440 / +113,942 / +197,775 / +365,402 / +700,764 / +1,371,390 allocations (+1.37% at rung 5), doubling per rung - linear: every function with an owned binding at an exit gains its drop nodes, terminal and return tails. | 9,928,754 | 12,310,549 | 17,829,578 | 29,820,336 | 53,823,470 | 101,764,049 |
| 2026-10-06 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | backend pool assigns first-free (per-job isel, drain bookkeeping reserved to pipeline depth) and runs branch cleanup, frame and encode inside each function's job (FunctionEncodingFacts/SpanLineTable travel with the unit; chunks and call-stack bytes carried home; one colour scan per function); Std and front-end pools keep static shares; log flushed inside writeExe/writeDebugInfo/vacate brackets; Array.sort fixed (unsorted on duplicate-heavy inputs, unstable through the n=4/8 networks); spec batches keep a module-var case and a spawn case apart. Self-compile vs a HEAD-source control, 3 of 3 interleaved: 49.3-49.6 s -> 42.7-43.1 s; regalloc driver 10.5 s -> 9.2-9.6 s now including the per-function tail; main-thread encode 3.5 s, prologueEpilogue 1.3 s, branchCleanup 0.4 s moved onto the pool. | 9,893,751 | 12,233,716 | 17,667,933 | 29,489,118 | 53,152,949 | 100,414,764 |
| 2026-10-08 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | the ladder compiles again: the buffer-surface knob stops declaring its own `Byte`, which declaration-identity aliases (4105d4fd1) made a different element type from the library's, so rung 0 was refused with E3005 and every run since was BROKEN; tests/cli/scale-test-rung-zero-compiles-and-every-witness-holds.maxtest gates it. The delta vs the 2026-10-06 row therefore spans every commit since, including 1646b6d7f (protocol shadow contest table moved onto IrInterfaceMap) - not attributable to one change. | 7,699,792 | 10,593,626 | 16,373,275 | 27,978,203 | 51,316,054 | 98,547,780 |
| 2026-10-08 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | a captured enum or union value dispatches its methods and accessors (capturedMethodCall and the accessor door (enumMemberReadableOff, parseEnumAccessor) offer the enum route; one typeIsEnumOrUnion predicate); spans bf83912969 (MCP result documents, no compile-path change) too. Ladder linear (parse allocs x1.90); flat per-rung delta, and the corpus captures no enum, so the feature itself is a blind spot here. | 7,718,643 | 10,610,502 | 16,382,490 | 27,988,229 | 51,327,524 | 98,562,245 |
| 2026-10-10 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | phase:insertRangeChecks made linear: the per-guard rangeCheckMessage spelled each alias through contestedDeclarationSpelling, which walked every claimant of the alias's name (guards x claimants; the corpus's namespace knob gives NsScore one claimant per namespace). A pass-local DeclarationQualifierMemo summarizes each name once. 7-rung reading: insertRangeChecks allocs top ratio x2.83 -> x1.93, bytes x2.40 -> x2.01, CPU x2.62 -> x2.01. Regression ladder tests/ladders/gencontestedalias.sh. | 8,381,695 | 10,673,757 | 16,477,048 | 28,139,087 | 51,566,416 | 98,878,779 |
| 2026-10-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | memory-safety first-principles change: counted borrows decided by hold markers (HoldResolution), E3070 + iteration lock + BorrowCheck deleted, by-ref argument overlap (E3186), library-tier raw surface (E3185), deep read-only provenance for module lets and SharedValue reads, guard pages, declaration-site E3143; lock-heartbeat upkeep excluded from the metered total (it made --repeat nondeterministic by 156 B, also on HEAD). The corpus changed too (bufferSurfaces knob deleted), so the delta vs the previous row is not attributable to the compiler alone. | 7,880,944 | 10,588,186 | 16,008,050 | 26,878,200 | 48,757,798 | 93,079,709 |
| 2026-10-11 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | no-plain-numbers: var births and every rebind are range doors; literal containers carry column bounds; float intervals; ladder warms the library cache and bills lock upkeep outside the totals | 7,996,510 | 11,087,741 | 17,263,358 | 29,660,284 | 54,560,581 | 104,813,274 |
| 2026-10-16 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | let as reference capabilities (stage 1): semanticCheck stays linear; typeImplementsInterface answers one pair from the swept conformance index instead of walking every struct per query, conformers per interface are indexed once (DeclaredConformerIndex), and the var-liveness and keep settles are one ordered pass and one worklist | 8,984,797 | 11,972,387 | 17,933,762 | 29,929,166 | 54,084,943 | 103,033,398 |
| 2026-10-20 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | storage reads a later evaluation in the same statement can free are held: the write-target chain, every operand list (union/struct/tuple/fromName/map key/async/send/indirect/conformance), builtin-method receivers, and omitted defaults that run after the last written argument; read-only provenance follows the record through holds, shares and payloads; 'needs no hold' is one must-fact | 9,014,573 | 12,001,413 | 17,960,779 | 29,952,983 | 54,102,525 | 103,038,588 |
| 2026-10-20 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | a borrowed or not-provably-sole trivial tuple leaving the green thread is copied, through one thread-hand-off decider every spawn-factory, message and publish argument asks; a generic instance's request carries the tuple layouts its arguments name; a tuple literal is typed by the declaration its reader can see; service companions no longer canonicalize tuple names before range contests settle | 8,918,145 | 11,902,867 | 17,858,049 | 29,842,005 | 53,974,961 | 102,878,136 |
| 2026-10-22 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | an interface requirement slot and a with/where binding are one stored file-complete RequirementType that every consumer resolves, and builtinConformerMethod builds only the one matching synthesized protocol method instead of nine protocol interfaces per String-method call (matched HEAD control: -4.6% allocations at rung 5) | 9,337,173 | 12,252,180 | 18,082,219 | 29,749,361 | 53,273,330 | 100,967,053 |
| 2026-10-22 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | the reserved-callee path (isBuiltinConformanceImplName -> supplyingProtocol) builds no protocol array and slices no qualified name per callee: one top-level IntrinsicConformableProtocols list and in-place method comparison (semanticCheck -8.47%, lowerMaxonToStd -5.89% allocations at rung 5 against the same tree before) | 9,335,780 | 12,239,559 | 18,047,146 | 29,669,380 | 53,103,537 | 100,617,632 |
| 2026-10-26 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Vector renamed FixedArray; a FixedArray get/set at a proven index is total (parse-time knownValueOf shared with divisorProof, per-op provenFixedArrayAccesses side table, __managed_set_unchecked) and a generic base+constant displacement fold before isel on x64/arm64/wasm. Against a control built from a1d30e7a4 the same way (seed->C1->C2) the proof costs +5,476 allocations at rung 5 (+0.005%, phase:parse, one KnownValue box per division site), after removing a per-call FixedArrayIndexVerdict box that had cost +28,881; the fold adds one linear walk per function in isel (+~6k isel allocations at rung 5). | 12,469,964 | 15,400,648 | 21,270,043 | 33,027,529 | 56,687,957 | 104,655,833 |
| 2026-10-26 | /Users/estern/Dev/maxon/maxon-bin/.maxon/maxon (corpus /Users/estern/Dev/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Set/List from <array expr> + one writable-state predicate (ProgramSignatures.recordKindIsWritableState, memoized per kind in RecordKindWritability): vs 98e377ea5 interleaved --repeat=3 x2, allocs -30462 (rung 0) to -48556 (rung 5), CPU 0.98-0.99; the tracer's per-name namedTypeIsUnwritable memo and three kind lookups (heldRecordKindOf/heldKindOfValue/heldKindOfPlacedValue) collapsed into heldKindOfValue -> heldRecordKindOfTag | 11,818,573 | 14,713,309 | 20,477,609 | 32,082,592 | 55,455,901 | 105,387,261 |
| 2026-10-26 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | file-scope initialisers parsed by the body parser (scalar fold in the sweep, record probe, __global_init bodies): vs e022ed26a interleaved --repeat=3 x2, phase:signatures +379,228 allocs (rung 0) to +974,119 (rung 5) - a constant ~357k for the ~1,000 library lets plus a linear term (+612 allocs per scalar let vs 375, +1,431 per record let vs 839 in signatures; +636 per record let in parse for its __global_init body); total CPU x1.024 (rung 0) to x1.003 (rung 5); the throwaway initializer Parser now sizes its artifact's type-name interner from the initializer's bytes, not the declaring file's (O(lets x file bytes) -> O(lets); self-compile phase:signatures 1.90 GB -> 1.28 GB allocated, CPU -10%) | 12,903,733 | 15,859,824 | 21,780,285 | 33,639,288 | 57,503,218 | 105,877,958 |
| 2026-10-30 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | C1-C4 of the AES parity work (8962b6bff..3e7e2d7f7): add/sub/mul over known ranges record a proven interval (one binOpBounds per integer arithmetic op in the parser), InlineLeaves charges entry cascades apart and asks callerProvesArg per reliant site, ValueTupleReturn's slot-wise release planning, the inline push/word fast arms, and ScaleCorpus divisors derived with mod (more ops than the and-mask they replace). Every phase stays x1.9-x2.1 per rung at rung 5 (linear); allocation deltas against the 2026-10-26 row are +146k at rung 0 to -2.5M at rung 5, the decrease from the push/tuple fast arms allocating less in the compiler's own runtime | 13,073,995 | 15,966,911 | 21,759,476 | 33,362,033 | 56,712,547 | 104,078,432 |
| 2026-11-07 | C:\Users\Eric\Dev\maxon\temp\sweep-b\tree\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\temp\sweep-b\tree\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | compiler capacity sweep and FixedArray columns, measured against 759b59295 with both binaries in one location: allocs -2.87 percent and bytes -3.20 percent at the top rung, phase:load unchanged, CPU within noise | 13,390,057 | 16,644,760 | 23,160,696 | 36,216,972 | 62,475,294 | 115,608,360 |
| 2026-11-07 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | CommandLine and Process.environmentVariable on wasm32-wasi (environment reader split from the subprocess band), A/B against 656658692 with both binaries swapped into one slot: allocs +4 and bytes +224 at every rung (flat, code bytes unchanged), CPU within noise | 15,698,484 | 19,076,975 | 25,840,459 | 39,400,400 | 66,673,043 | 121,814,851 |
| 2026-11-08 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Union-cases companion recognised structurally in isSynthesizedName (a qualifyingTypeName walk plus a containsEnumInAnyFile probe per declaration, replacing a substring test), and generic instances judge interpolation over a bound type argument for the instantiating caller. Allocations rise by a near-flat 6-9k per compile against the previous row (the per-declaration walk over the constant-size library); every phase stays linear. Not an A/B: delta against the previous logged row, run from this checkout's slot path. | 15,707,152 | 19,085,557 | 25,848,869 | 39,408,466 | 66,680,421 | 121,820,853 |
| 2026-11-12 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Byte streams read through one buffered StreamReader over a ByteSource interface (subprocess via a new subprocessReadAvailable intrinsic, five per-stream subprocess read intrinsics deleted; TcpClient/TlsStream/File/stdin conform), ruling-17 fresh-marking of audited owned-memory intrinsics, and the reach walk crediting witness impls only for constrained instances and enum conformers a reached function mentions (WitnessEvidenceLedger, TypeMentions). Same-location A/B against parent a2941cd6b (both arms two-stage, interleaved, --repeat=1): total allocs +30,709 / +28,839 / +25,147 / +17,654 / +2,757 / -27,162 per rung, rung ratios identical to the control to the third decimal; deriveRuntimeNeeds falls linearly (-12,117 at rung 5), load grows by a flat ~2,500 (three more stdlib files) plus ~115 per rung-0 unit, every other differing phase is flat per compile (signatures +8.4k, frontEndPool +6.3k, merge +5.8k, parse +5.4k, stdFanOut -3.8k). A further ~-1,585 per rung-0 unit sits in no named phase. Absolute columns below are this checkout's slot path. | 16,866,767 | 21,448,656 | 30,605,309 | 48,947,183 | 85,759,737 | 160,020,333 |
| 2026-11-14 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Std fan-out dispatches only the functions holding an op (unreached library bodies no longer become pool jobs), A/B against 989d718 with both binaries in one tree on two fixture programs: stdFanOut 2,729,055 to 2,140 allocs for a program reaching nothing in the library and 2,881,426 to 215,499 for one that formats, sorts and prints; images byte-identical | 13,079,861 | 17,177,387 | 25,368,122 | 41,761,211 | 74,691,882 | 141,147,730 |
| 2026-11-14 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | The shared library-parse key holds only the program facts a library file's parse reads; a corpus file's call openings are walked once at discovery for by-reference hand-offs | 12,955,185 | 17,031,115 | 25,178,806 | 41,485,721 | 74,244,018 | 140,355,277 |
| 2026-11-14 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A program declaring a typealias the library also declares loads the library baseline; the shared-parse key carries the set of contested alias names | 12,955,252 | 17,030,991 | 25,178,264 | 41,484,349 | 74,240,956 | 140,348,805 |
| 2026-11-15 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | The signature index no longer records which functions return a name or a call: the fact had no reader, and its second walk of each such body is gone | 10,284,138 | 14,335,453 | 22,407,124 | 38,572,170 | 71,048,509 | 136,609,121 |
| 2026-11-15 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A library forwarder's fresh-return target is resolved inside the library, and a library forward callee name meets only an author binding in the name-overlap check | 10,370,804 | 14,435,830 | 22,534,881 | 38,754,645 | 71,340,378 | 137,119,736 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A library file never sees a declaration from a layer above it: every parser lookup takes the reading file's layer | 10,469,413 | 14,555,746 | 22,697,436 | 39,002,472 | 71,758,773 | 137,878,391 |
| 2026-11-14 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Each type's unique, linear and reply-holding answer is settled once per type and asked without a visited set until a walk is needed; same-directory A/B against a compiler built from the base commit: total allocations -0.09% at rung 0 to +0.03% at rung 5 (signatures +0.86% to +1.08% for the settle, parse -0.52% to -0.12%, semanticCheck -0.21% to -0.28%), growth ratios identical, emitted code bytes unchanged, images byte-identical at every rung; the corpus declares no unique or linear type, so the saving is read on tests/ladders/gentypeprops.sh and the self-compile | 14,626,494 | 19,107,038 | 28,055,214 | 45,979,705 | 81,961,833 | 154,547,142 |
| 2026-11-15 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | maxon lint: build leaves out the discarded-result rule and the two unused-declaration audits, which each rung's lint: rows measure | 11,164,174 | 15,538,163 | 24,255,682 | 41,712,756 | 76,772,855 | 147,502,626 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | The called-once rule is bounded by inline-site depth (MaxCalledOnceSiteDepth = 32): inlineLeaves keeps one depth column per function the rule asks about, and no corpus function nests past the bound, so code bytes are unchanged | 10,474,470 | 14,564,778 | 22,714,414 | 39,035,343 | 71,823,414 | 138,006,554 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | One roster predicate (RequiredFunctionRoster.names) answers whether a build requires a function, for the printer and the inliner. Against a compiler built from the parent commit at an equal-length path this costs a flat 9 allocations per compile at every rung, all in phase:load (the roster is built twice, once empty with the project and once from the request); inlineLeaves and inlineEmittedBand match the parent exactly. The rest of this row's difference from the row above is not this change: the parent's own compiler shows it too (+23,970 to +2,525,306 allocations), so it entered between that row's measurement and its commit. | 10,498,423 | 14,669,215 | 22,979,935 | 39,623,575 | 73,069,550 | 140,531,843 |
| 2026-11-16 | /home/user/m42/maxon-bin/.maxon/maxon (corpus /home/user/m42/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A debug version follows a folded block argument: the replacement primitive notes folded arguments and one fold forwards the versions that named them; newly located versions add rows in regalloc, encode and writeDebugInfo, and code bytes are unchanged | 10,517,405 | 14,698,407 | 23,029,945 | 39,715,032 | 73,244,120 | 140,872,629 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Seeded Go-style hash (ruling #78): String, Character, Array and Hasher hashes seeded per process on an aes or software tier, FNV-1a and djb2 removed, SHA-256 for output names, emitters walk type registries in name order, compiler digests are KeyedHasher folds through one digestOfBytes; against its parent before the rebase, +0.6% allocations at rung 5 | 10,644,130 | 14,831,929 | 23,176,986 | 39,889,342 | 73,473,448 | 141,210,595 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | bead3004833656be | A row carries its corpus and tree digests, and a delta is withheld across a corpus or a place (maxon 131). Against a control compiler built from the parent commit, both run from one directory and swapped into one path, this change is 3 allocations and 144 bytes FEWER per compile at every rung; nothing in a compile phase moves, since the change is in the ladder tool. That A/B was taken a few main commits before this row's tree. This row's deltas against the row above are withheld by the tool: that row predates the corpus column. | 10,651,630 | 14,840,019 | 23,186,256 | 39,900,972 | 73,489,798 | 141,236,384 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 54a04b0c83a44a59 | #118: a local's debug row covers the code where its location holds its value on every path (one must-hold harvest for slot and register rows; repeated-version search is one sweep per chain) | 10,546,498 | 14,626,140 | 22,753,688 | 39,031,748 | 71,745,458 | 137,740,952 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | eba936bd0b9504d1 | One door for the alias a written name denotes (maxon 124). Against a control compiler built from the parent commit and run from the same checkout, +592 allocations per compile at every rung (+580 at rung 1), constant in program size: the alias key is asked at the static-call and construction doors. The delta against the previous row also spans the six commits landed since it. | 10,556,354 | 14,636,072 | 22,763,793 | 39,042,158 | 71,756,573 | 137,753,465 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | aeff70151b1399de | #66: row-set answers are kept in one round valid while the instance registry's epoch stands, and the type-argument-kind walk shares its interior answers by the SCC rule. Emitted code identical at every rung. Against a compiler built from the parent, phase:parse reads 106 allocations under at rung 0 and 2,338 under at rung 5 (a walk that follows no view builds no visited set) and phase:frontEndPool 424 and 2,222 over (one round per parse overlay); no other phase moves with the rung. The corpus holds no ring of generics: that reading is tests/ladders/genshare.sh ring, in this log's Result of 2026-11-17. | 10,536,111 | 14,615,678 | 22,743,026 | 39,020,596 | 71,733,345 | 137,726,842 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 347717187711ed66 | A declaration's member roster owns lookup by name (maxon 94): a struct of 65,535 fields compiles in 1.35e9 CPU ticks where it took 18.6e9, and naming each of 32,768 enum cases parses in 1.39e9 where it took 52.4e9. The cost to a small program, against a control compiler built from the parent commit and run from a sibling directory of equal depth, interleaved, three runs each, MAXON_MAX_PROCS=1, total allocations per compile: a 16-field type +3,923 to +4,126 on 3.85 million; a 16-field type with a literal and readers +4,038 to +4,133 on 4.22 million; a 16-case enum with readers +3,605 to +3,792 on 3.86 million; fannkuch-redux +8,005 to +8,139 on 5.22 million. It is one roster record per layout instance, however the instance came to exist (declared, cloned by the merge, read from the cache), and one column array per enum layout instance: the merge phase carries +1,065 and +5,320 of it exactly on every run. Parse allocations are +2 per declared type and +7 for the one enum (its column array and that array's growth over 16 pushes), 0 for a program that declares no type. No map exists at or below the ceiling of 32 members, and a lookup allocates nothing. Read this change from that A/B, not from the deltas this row prints against the row above: those also carry whatever landed between the two rows with no row of its own. | 10,544,211 | 14,624,192 | 22,752,368 | 39,031,594 | 71,747,655 | 137,747,776 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 648ac6923f7ea964 | The library cache's packs no longer follow the process hash seed (maxon 178): generated Map and Set writers write in key order, and every settle walk that registers, interns, numbers or fills an array visits its table in key order. Against a control compiler built from the parent commit, run from a sibling directory of equal depth, interleaved, 3 runs, hash seed pinned alike, allocation counts identical across runs: a WARM compile of hello, fannkuch-redux and an HTTPS client allocates 76, 67 and 75 FEWER times and 110,240, 111,216 and 110,704 more bytes (+0.028%, +0.022%, +0.006%); a warm self-compile -12,039 allocations (-0.003%) and +0.002% bytes; a COLD compile that writes every pack +0.24% to +0.59% allocations and +0.22% to +0.63% bytes, one key column per table written. Those figures were taken on the tree before this row's rebase. Read this change from that A/B, not from the deltas this row prints against the row above: those also carry whatever landed between the two rows with no row of its own. | 10,651,109 | 14,756,399 | 22,935,574 | 39,317,976 | 72,244,300 | 138,672,201 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 5dc9888148ba4686 | #164: a sendable or isolated bound is judged from one index answer (standing, then the share walk), and the conformance pass reaches every instance an instantiation holds in a field, a container or a tuple. Emitted code identical at every rung. Against a compiler built from the parent (taken one commit earlier, on 4bc653c), checkDeclarations reads 962 / 1,012 / 1,112 / 1,320 / 1,720 / 2,528 allocations over (differences doubling: the walk's record per site and its per-pass memo); no other phase moves with the rung. The corpus declares no region bound, so this row shows the walk's fixed price and nothing about a bounded program. | 10,651,915 | 14,757,173 | 22,936,284 | 39,318,566 | 72,244,634 | 138,672,031 |
| 2026-11-17 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | 8d76b31a04c59392 | Generic var bindings own their value through the layout descriptor (maxon 218). The ladder is linear (x1.91 at the last doubling). Against the row above it reads +216 allocations at rung 0 to +4,618 at rung 5 (under 0.004%) and fewer bytes, read the same before and after the final review rounds. There is no same-commit A/B against a control built from the parent, so that delta may also carry commits that landed without a row. | 10,710,424 | 14,822,846 | 23,015,951 | 39,427,044 | 72,408,248 | 138,947,841 |
| 2026-11-17 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | 612bfe9923953f80 | #239: a type parameter meets a region bound only from its owner's where clause, judged once where written. Against a compiler built from the parent (832a0f0), checkDeclarations reads 411 / 437 / 489 / 611 / 819 / 1,253 allocations over at the six rungs (the per-site written-instance pre-pass and mention memo, linear), lowerMaxonToStd 32 over at every rung; no other phase moves with the rung. The corpus declares no region bound. | 10,710,867 | 14,823,315 | 23,016,472 | 39,427,687 | 72,409,099 | 138,949,126 |
| 2026-11-18 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | 449092bf87edde5b | #222: every written `Base with Args`, a nested inline one included, is one instantiation site; the region-bound walks are deleted. Against a compiler built from the parent (fc4055e5b2), checkDeclarations reads 2,475 / 2,583 / 2,783 / 3,209 / 4,009 / 5,635 allocations under at the six rungs (the deleted written-instance walk), signatures 85 / 109 / 157 / 253 / 445 / 829 over (a site filed per nested header, linear), lowerMaxonToStd at most 14 over; no other phase moves with the rung. The corpus declares no region bound. | 10,745,389 | 14,861,928 | 23,067,358 | 39,502,457 | 72,533,522 | 139,171,640 |
| 2026-11-18 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | b38418c2d6197f8d | #235 H1: the hold of a lending match follows the value. Against a compiler built from the parent (5426e80ac), parse reads 24,102 / 44,731 / 85,870 / 168,005 / 332,155 / 660,328 allocations over at the six rungs (x2 per rung, about +2.2%; the standings, the root walk and the live-name index), signatures 64,134 to 177,408 over, lint:checkUnusedUnexported 462 to 3,717 over; load, merge, insertRangeChecks and loadRuntime read a constant offset from the two compilers' placement (the parent ran from temp/); CPU does not move. The corpus has no lending match on a non-value payload. | 10,838,331 | 14,979,424 | 23,233,854 | 39,766,793 | 72,993,426 | 140,022,549 |
<!-- scale-history:allocations -->

## Bytes

| date | minted at | corpus | tree | change | rung 0 | rung 1 | rung 2 | rung 3 | rung 4 | rung 5 |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2026-09-10 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | OpVariantFacts sized to the whole TargetOp union at creation: one memo lives per regalloc worker, and which functions a worker gets is timing-dependent, so its lazy growth made regalloc memory differ between two compiles of one rung and every ladder since the pool landed read BROKEN RUN. Now identical across repeats. The module-level memo only refuseForRegisterPressure read is gone, and dead allocateOnThisThread/allocateFunction removed. First readable ladder after 6c6ac5c82d (spawn-aware stdlib reachability; this corpus spawns no service, so that change reads 0 here). Allocation totals scale with the host's processor count (one regalloc worker per processor): compare rows from same-core-count hosts only. | 286,905,620 | 457,666,956 | 814,808,692 | 1,534,223,990 | 3,011,957,699 | 5,932,257,299 |
| 2026-09-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | unswitchInvariantGuards (the new Std loop-versioning pass after LICM) made LINEAR in loop count. Its first cut walked the FUNCTION per admitted loop three times over: the exit-phi substitution rebuilt every op of every block per loop, and two function-sized columns (the hoist numbering's canonical map, the clone's value/block substitution columns) were built per loop - x3.70 x3.84 x3.91 allocations across 50/100/200/400 versionable loops in ONE function on tests/ladders/genunswitch.sh, and +400,000 allocations for +4,000 pad ops at a fixed 100 loops. Now an escaping value's reads come off a per-function use index (op sites and edge sites, two CSRs built once), one identity column pair per function is restored after each rewrite in O(what it mapped), and the canonical map is a stamped per-loop map: x2.01 x1.97 x2.00, and flat under pad. THE CORPUS IS BLIND TO THE PASS: no rung holds an element store inside a loop, so it versions 0 loops at rung 0 and rung 5 alike (identical refusal tally, the runtime's own loops). This row's phase:unswitchInvariantGuards moves only by the per-function gather on that constant set of functions: +228 allocations and +29,480 bytes, the same at every rung (the second CSR and the two site columns per gathered function, less the liveOpIndices walk a second nextFreeValueId used to pay). | 285,895,575 | 457,089,459 | 813,455,497 | 1,533,503,113 | 3,010,366,983 | 5,934,016,277 |
| 2026-09-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | refineVersionedRanges (the second refineValueRanges run, after unswitchInvariantGuards) is SCOPED to the functions that pass rewrote: unswitchInvariantGuards answers a per-function column (RewrittenFunctions) that the pipeline hands the second run as its RangeRunScope, so a function versioning left alone - the shape the first run already read - pays nothing. Before, the second run rebuilt the dominator tree, stamps, shape reader and eight value columns for every function holding a word compare: 19,442 / 23,011 / 29,822 / 42,946 / 68,740 / 119,705 allocations (x1.74) and 3.8M to 122M bytes, CPU 45M to 1.2G ticks; now 46 allocations and 2,212 bytes at every rung (the scratch record and its empty columns). The corpus versions 0 loops so the phase visits 0 functions here; on the self-compile it visits 61 of 12,692 and decides the same 44 compares in the same 23 functions as the unscoped run, and 13 hand probes (N straight-line checked accesses at N = 100..800, N versionable loops at 50..400 from tests/ladders/genunswitch.sh, and a for-i-in-0-upto-a.count() twin with 0/2000/4000 pad calls before the loops) emit byte-identical executables before and after. Costs of the contract: the first run pays +1 allocation per module for the scope union, unswitchInvariantGuards +4 allocations and one byte per function for the column. unswitchInvariantGuards also reads the preheader BACKWARDS in preheaderLoadOf (one scan that stops at the nearest load of the field or the first header write, where it was two full scans per hoisted load): the same answer on every probe, and the iterator each withIterator() scan allocated is gone - about 20 allocations per versioned loop on the probes (cl-50 unswitchInvariantGuards 35,739 to 34,731, us-100 76,250 to 74,638), invisible on this corpus, which versions 0 loops. Both runs were already LINEAR before this row - first run x1.81 allocations and x2.09 bytes here, second run x1.74 and x2.09 - and on the acc probes the first run bytes grow x2.07 / x2.28 / x2.15 / x1.96 / x2.16 across 100..3200 accesses on a HEAD control binary as well, the alternating ratio being capacity rounding shared with threadConstantBranches and CSE rather than a term of this change. | 287,387,049 | 459,843,382 | 819,175,799 | 1,545,266,863 | 3,035,674,070 | 5,986,222,964 |
| 2026-09-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Cold-call spilling (round 6): a call in a cold block (BlockHeat.cold — an inlined access's slow arm, a range check's panic, an otherwise-panic handler) no longer confines the values live across it; the colorer plans a save/reload bracket per caller-saved register held across it (ColdCallBracketPlan) and the rewrite splices storeSlotReg/loadRegSlot around the call. The optimize pass then removed two heap boxes from the rewrite's per-op path: ColdCallBracketPlan.takeAt answered a payload-bearing union (ColdCallBracketLookup.none, boxed once per body op) and ReuseCopyPlan.at answered ReuseCopyLookup.none the same way — both answer a bool now (a probe shows Lookup.none calling __mm_alloc exactly as the payload case does) — and the plan's per-register slot tables are sized on a pass's first mint instead of at beginPass. regalloc:rewrite vs the last row: 107,668 to 86,607 allocations at rung 0 and 2,447,890 to 1,973,144 at rung 5, x1.97 unchanged; the ladder taken before the union removal read 135,089 / 3,061,519, so the bracket ops themselves cost about 3,180 allocations at rung 0 and the remainder was the box. regalloc:liveness +66 at every rung is the isCall column of OpVariantFacts, grown per learned variant and not per op; regalloc:coloring +10 to +30 (+4 per rung) is the same column grown where a variant is first learned inside the coloring probe; regalloc:ssaDestruction -40 / -80 / ... / -1280 (halving downward, so per guarded site) is fewer phi-edge moves once the corpus's checked accesses keep their values in caller-saved registers across the cold call; phase:regalloc carries about +1,880 allocations at rung 0 outside every sub-phase probe, ColdCallBracketPlan.create() per function beside ReuseCopyPlan.create(). fannkuch-redux compiles to byte-identical IR and exe with and without the union removal: 49 bracketed cold calls, 230 saves and 230 reloads, every one in an __im_slow arm, six registers the mode. | 287,364,587 | 459,688,064 | 818,755,751 | 1,544,349,767 | 3,033,800,776 | 5,982,377,871 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Cold-block sinking (round 7): BranchCleanup transform 5 lays every cold block after the function's last hot block (a stable partition of func.blockRefs by IrBlock.heat, a no-terminator block glued to its physical successor as one unit) between the unreachable-block drop and the fall-through elision, so the existing conditional inversion turns each guard into a fall-through. phase:branchCleanup vs a control compiler built from d4ed2166: +866 / +934 / +1048 / +1246 / +1599 / +2269 allocations per rung (two BlockRefArrays per function plus their growth), x1.9 per doubling on both; bytes x2.07-2.08 on both; the CPU column at the top rung sits inside the control's own run-to-run spread. fannkuch-redux n=11 2,735 -> 2,521 ms, self-compile 40,589 -> 36,680 ms, census byte-identical. | 287,726,147 | 459,556,775 | 816,813,868 | 1,538,544,542 | 3,018,038,660 | 5,945,773,604 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L5 (one netpoller, untimed idle parks, wakeNetPoller, microsecond sysmon): adds the osNetpoll Std op, whose arms in every pass are O(1) and grouped with osHostSample. The drop from the previous row is the fannkuch optimizer rounds landed upstream in between (cold-block sinking, cold-call spilling, value-range, unswitching), not this change. A green-thread record reclaimed on another machine can still race the next spawn, so one 376-byte allocation can differ between repeats at the top rung (seen once in two runs); the fix is its own commit. | 287,728,907 | 459,559,535 | 816,816,628 | 1,538,547,302 | 3,018,041,420 | 5,945,776,364 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Loop rotation by layout (fannkuch round 8): BranchCleanup transform 6 lays a natural loop's header chain after its physically last hot jmp latch, admitted only where the iteration loses one instruction (a jcc into the body becomes the taken back branch, or the exit block sits right after the latch so the inversion fires); NaturalLoops buckets back edges per header once and the membership worklist is shared, so a loop's collection is O(its own back edges) for all five callers; rotation runs only for functions whose pre-drop topology shows a loop. phase:branchCleanup control (a compiler built by the slot from the c7e0ed04 sources): 31,200 / 44,714 / 71,571 / 125,014 / 231,642 / 444,571 allocations per rung, bytes x2.08 and CPU x2.03 per doubling; the experiment's extra allocations are the second topology build and the rotation tables per looped function. phase:loopInvariantCodeMotion control 52,803 allocations and 31.46 MB at rung 5, bytes x2.28: the bucketed seed trades allocations (one bucket graph per looped function) for bytes. phase:unswitchInvariantGuards is flat at ~3.1k allocations on both (the corpus expresses no versionable loop). | 288,910,042 | 461,201,914 | 819,390,487 | 1,543,116,331 | 3,025,982,448 | 5,959,380,166 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Green-thread records come from their own osAllocPages arena, invisible to the raw columns like stacks, and Go's per-processor gfput/gfget lists are restored: a spawn that found the free list empty cut a record from the COUNTED slab, and whether it was empty depended on thread timing (a reply cell reclaimed on another machine racing the next spawn), so one 376-byte allocation could differ between two compiles of a rung. Three consecutive runs identical at every rung. Also includes the upstream fannkuch round 8 (loop rotation) since the last row. | 288,926,608 | 461,218,480 | 819,407,053 | 1,543,132,897 | 3,025,999,014 | 5,959,396,732 |
| 2026-09-11 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | foldEstablishedGuards (fannkuch round 9): a new Std pass after unswitchInvariantGuards that folds an inlined element access's shape guard, or a constant-index bound guard, whose predicate an earlier guard chain or a successful __managed_set already proved for that record (a forward dataflow per function keyed by record value, cleared by every call the runtime does not describe and every store that is not a bounded element store). Its cost is this row's only new term; the corpus versions no loop and its arrays are pushed between accesses, so few guards fold here. The FIRST implementation held the in-state as two dense blocks x records columns and walked every record per block per round and per clearing call: phase:foldEstablishedGuards bytes 661K / 1.19M / 2.66M / 6.78M / 19.5M / 62.3M (x1.80 x2.23 x2.54 x2.87 x3.20) and CPU x2.2 to x3.7 per doubling. The state is now one arena of per-block RUNS of live (record, facts) entries, written once on a block's first arrival and only narrowed after, so a block costs its live facts rather than every record; the working row is dense per record slot with a live list, so a clear and a load are O(live). The folds are unchanged (the established-guards fragments are byte-identical across the rewrite). phase:unswitchInvariantGuards on the same run is the control for the shared prefilter, tree and reader work. | 289,534,189 | 462,227,882 | 821,364,731 | 1,547,084,983 | 3,034,126,658 | 5,976,223,578 |
| 2026-09-11 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | sweepEstablishedRegisters forbids a def the registers physically LIVE AFTER it (read by name or implicitly by a later op of the block before any op writes them), not only the registers written by name before it: a call writes its result through its clobber mask, and the x64 osPipeCreate lowering stores that result from RAX by name several ops later, so a spill reload defined in that gap could be coloured into RAX (found by fannkuch round 10's self-compile, whose declined victim re-ranking placed such a reload). The cost is one backward O(ops) pass per block into a per-sweep physLiveAfter scratch column grown to the block's op count; the allocation delta against the previous row is +1.6K .. +7.8K allocs and +0.2 .. +2.2 MB over the six rungs, growing under x1.7 per doubling. The fannkuch round-10 spill-weight tournament itself was measured at 0.0% and declined; nothing of it is in this row. | 289,724,852 | 462,485,180 | 821,754,781 | 1,547,739,598 | 3,035,307,331 | 5,978,443,287 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Called-once inlining, optimization pass (rung-5 CPU ticks, control = 2026-09-10 ladder, impl = the change before this pass). (1) The Std CFG gives a Terminator.dead block no physical fall-through successor any more (buildStdSuccessorGraph, dropUnreachableBlocks): an exhaustive match's matchdead miss target fell through into the dispatch test behind it, NaturalLoops read that as a back edge, and the phantom loop's member set spanned the function — main held 1,047 loops of which 341 were phantom, 10.4M member visits in one LICM pass; loopInvariantCodeMotion 2.58e9 (x3.48) -> 2.9e8 (x2.01), unswitchInvariantGuards 3.83e9 (x3.13) -> 8.1e8 (x1.96). (2) A called-once splice empties the callee's block list, so no pass between inlineLeaves and eliminateDeadFunctions walks a moved body twice: pruneDeadBlockArgs 2.07e9 -> 1.10e9, elimTrivialBlockArgs 1.33e9 -> 0.95e9, foldConstants 8.5e8 -> 4.9e8, commonSubexpressionElimination 1.69e9 -> 1.06e9, refineValueRanges 3.47e9 -> 2.33e9. (3) The splitter's ReachCache is generation-stamped (no rows x numBlocks clear and no rowOf refill per peak) and its walk never expands a block whose outermost loop header lies past the peak — a use before the peak is reachable only through a loop holding it: regalloc:splitting 1.09e11 (x3.41) -> 2.3e10 (x2.35), the rung-5 compile 55.6 s -> 26.3 s wall. (4) inlineLeaves computes a caller's liveness, loops and per-site live-across lists once per caller rather than once per (caller, wave); main was a caller in several waves: inlineLeaves 7.06e9 -> 3.43e9 (x2.04), allocations 7.35M -> 4.22M. (5) foldConstants + foldConstOperands re-run after the post-refineValueRanges cleanup, for the phis folded onto one const: +2.9e8 / +5.4e8 ticks and +494K allocations at rung 5, emitted code 3,256,312 -> 3,243,512 bytes. Measured and left: refineValueRanges 2.33e9 against 1.33e9 control, linear — main takes the 8+2 round cap the depth-64 nest needs over the whole program where 279 functions converge in 2; regalloc:liveness 6.8e9 at x2.81 with bytes linear — bitsetCollectRow walks wordsPerRow words per clobber op, O(calls x values/64), stated in RegBits.maxon. | 371,989,481 | 625,675,423 | 1,150,810,727 | 2,182,969,348 | 4,311,223,887 | 8,466,951,709 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | inlineLeaves constant cut, decisions unchanged (same-program .ir 0-line diff and .exe byte-identical under the pre-change compiler, inliner and unswitcher log lines identical): (1) the called-once splicer no longer walks every caller per wave: the census records each called-once site's block/op coordinates, CallerSiteFacts keeps them plus the caller's fresh-id minter across waves, and a wave splices straight from the site table, re-coordinating the sites it leaves behind a split; (2) StdLiveness is a reusable workspace (per-block live-in lists became one CSR, defs and uses from one walk), its succ/pred graphs shared with FunctionLoops and NaturalLoops; (3) the pressure gate reads a callee body only when the answer turns on it: over budget before the body refuses, a body whose value count cannot reach the budget admits, a one-block body is 0; (4) rawValue on StdOp is a compare chain over ~95 variants and was read twice per copied op and once per scanned op: StdOpMetaMemo answers from a per-variant column; (5) scanLeafBody asks the shape rules in its own early-exiting walk, buildValueColumn's re-walk is a block-count tripwire, a callee that was a caller takes its bound from its minter; (6) StdOpCloner.clone builds a copied op in ONE construction (cloneStdOp, expression-form match: a tail-slot Array bound in a statement-form large match corrupts the scrutinee's decref) and checks the def half against stdOpDefinedValue once per variant; (7) stdFunctionReferenceOf fills a caller-owned record (kind + resolved index) instead of boxing a union per op of the program, for DFE and the census alike (a by-ref out parameter was tried first and corrupted function names: nil name in FunctionNameIndex.build). Self-compile: inlineLeaves 1,420 ms / 4.52e9 ticks / 6.38M allocs -> 899 ms / 2.86e9 / 3.50M; deadFunctions 197 ms / 1.14M allocs -> 165 ms / 62.7K; unswitchInvariantGuards 233 -> 251 ms (noise band; allocations 304,024 -> 303,205). CONTROL = the pre-change compiler on this corpus (temp/inl-before.exe, temp/inl-scale-ctl.log): phase:inlineLeaves rung 5 allocations 4,836,047, bytes 496,577,044, CPU 3.88e9 (x2.08); whole compile rung 5 allocations 78,748,537. | 373,933,753 | 629,801,342 | 1,160,549,295 | 2,204,718,004 | 4,343,738,852 | 8,525,126,001 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Per-function Std passes on a worker pool (StdPassPool): the twelve perFunction passes from pruneDeadBlockArgs through the block-arg cleanup after refineVersionedRanges run FUNCTION-MAJOR on min(processors, functions) service workers as one stdFanOut pipeline pass. Each function crosses once as a single-function StdModule (StdUnit: every op re-minted through StdOpCloner with owned payloads, blocks with fresh phi arrays, spans sliced per op) and comes home once (ops into the function own slots then the tail via IrModule.placeOp, blocks back by id); the pass bodies are unchanged and take a PassLog sink and DerivedOrigins instead of the logger and Project; per-step tallies and PoolPhaseCosts come home per worker and are folded in index order, logs replayed pass-major, so --log=ir:trace is byte-identical to a serial run and the exe and .ir are byte-identical to the pre-change compiler at 1 and at 16 processors. CONTROL = the pre-change slot binary on the same sources (temp/fan-before.exe, temp/fan-final-old-metrics.tsv): self-compile 41,492 -> 38,702 ms wall; the twelve rows 3,191 ms serial -> 4,778 ms summed over 16 workers inside a 1,401 ms stdFanOut driver wall whose main-thread CPU (extract + splice) is what bounds the pool. Allocations +334,723 at rung 0 / +3,964,610 at rung 5 (x1.93 per doubling for phase:stdFanOut, every pass row x1.9-2.0 above 100k): the unit copy of every op and block, the identity substitution columns, the compactOps forwarding arrays on the worker, and one PhaseProbe record per step per function on the worker, which is why phase:refineVersionedRanges reads ~1 allocation per function where it read 46 flat; phase:strengthReduceDivision +13.5k on the self-compile is the same probe. Worker CPU ticks summed exceed the serial figure (SMT contention); read ratios. | 390,171,672 | 653,470,322 | 1,199,022,885 | 2,272,247,331 | 4,470,039,004 | 8,767,572,715 |
| 2026-09-12 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | stdFanOut driver trimmed after the fan-out landed (optimize pass over the StdPassPool change; CONTROL = the row above, same sources, temp/fan-scale-3.log). (1) StdUnit.extract deep-clones each op and block (StdOp.clone / IrBlock.clone) instead of re-minting through StdOpCloner: the cloner needs a value column sized by nextFreeValueId, a second full match walk over every op of the function before the first copy, plus two identity columns and a StdDefinedValues per function — all gone; the unit's blockSourceInfo stays empty (no fanned-out pass reads it; BlockSourceInfo.empty() was a record and an array per block). (2) The splice refills one SpliceScratch per drain (IrModule.prepareSplice: live op slots + BlockId->BlockRef column) and the function's own blockRefs in place, where it allocated liveOpIndices, blockRefsById and a fresh blockRefs per function; RegAllocUnit's splice takes the same scratch. (3) PhaseProbe reopens (reopenCounters) and closes into a PoolPhaseCosts-owned PhaseDelta (elapsedInto), so a worker's per-step bracket allocates nothing: phase:refineVersionedRanges returns to flat (169 at every rung — 46 serial plus one RangeScratch growth per worker) and phase:foldEstablishedGuards to x1.02, both of which had read one allocation per function from the probe record minted inside its own bracket. (4) The cloner reverts to splice-only arms (the unit no longer reaches it); ClonePayloads.owned stays for the unswitcher's loop copies made on a worker. Self-compile (--metrics, same sources): stdFanOut driver 1,400.7 -> 1,288.9 ms wall, its allocations 15,545,303 -> 14,199,501; total 252,984,763 -> 251,200,493 allocations; exe and .ir byte-identical to the pre-change compiler. Measured on a pool of ONE (MAXON_MAX_PROCS=1) the twelve pass rows sum to 3,216 ms against 3,191 ms serial, so the 4,778 ms summed over sixteen workers is SMT/memory contention, not work; the driver's remaining main-thread constant is the op deep-clone and the old ops' frees at the splice, with ~12 allocations per unit module from IrModule.create's GtTraceTags.none() default and ~14 from IrFunction.createFromStd's placeholders left as fixed per-function overhead. | 386,046,339 | 647,693,208 | 1,190,036,255 | 2,256,902,704 | 4,442,143,076 | 8,714,910,985 |
| 2026-09-12 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L10 (poll descriptors, non-blocking POSIX sockets, connect/recv/send parking on the netpoller): this change costs a FLAT +1,351 allocations at every rung, and the whole of it is stdlib/TcpClient.maxon growing by a NetworkError case, two public deadline methods and two timedOut guards — every compile parses the whole stdlib whether or not the program mentions it, so a hello-world pays +982 and a corpus rung pays +1,351, both flat. The compiler-side half measures EXACTLY ZERO in every phase: the new osSocketError Std op, the ~2,400 lines of netpoll/socket/GT runtime emitters, the SyscallClass move and the lowerings. Proved by a hybrid tree — the new compiler binary over the HEAD stdlib — compiling a hello-world under --metrics: D-A is 0 in every phase and B-D is the whole delta. A/B/C/E built by one builder at paths of equal length in one session (temp/ab-{A,B,C,E}), B byte-identical to the slot. The remainder of the delta against the previous row is NOT this change: A-E is 0 at every rung, so every commit since 89f3e076bd costs nothing, and the growing part (+821 at rung 0 to +18,361 at rung 5, doubling with the rung) is 89f3e076bd's own — the per-site splicingWouldWidenTheSafePoint gate in InlineLeaves, which calls isRuntimeFunction on both callee and caller per site at ~2.5 allocations per question, with inliner decisions byte-identical (--log=ir:debug logs identical but for the new refusal counter). phase:inlineLeaves runs x1.98 per doubling before and after and the whole term is 0.024% of a compile, so it is a constant factor and not a bend; the structural fix, when it is worth taking, is that the caller half is invariant across every site a splicer visits and the callee half belongs beside the per-callee verdict column. Emitted-runtime structures are the instrument's blind spot here (the corpus has no sockets): the fd-indexed poll-descriptor table is O(1) per operation and amortised O(1) per open with nothing scanning it, and emitGtTimerStoreRemove stays an O(n) cancel scan now correctly keyed on (gt, tag) — fine at four concurrent waits, but __np_pd_ready_one calls it on every readiness wake including threads that armed no deadline, which is O(N^2) per N events at server-shaped N and is filed as debt. | 374,085,466 | 629,981,598 | 1,160,786,517 | 2,205,069,689 | 4,344,318,382 | 8,526,161,089 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Instruction selection joins the register allocator's worker pool (BackendPool): ONE backend unit per function. The Std unit (extractUnitModule) crosses to a worker, which runs the isel (StdToX64Lowering / StdToArm64Lowering.lowerUnit over a single-function module), splitCriticalEdges and allocateFunctionCore on the resulting Target module, and replies with that module; the main Target module is ASSEMBLED from replies by appending (spliceBackendUnit), and the .rdata registrations every isel makes (float islands, jump tables, abort blobs) travel home as requests the driver performs in FUNCTION-INDEX order and patches into the ops (RdataRequests) so every label and offset is the serial walk's. RegAllocUnit's round trip is deleted: no re-mint of every op and operand on the way out (soleTargetOp/soleVReg), no rebuilt private module, no harvest arrays � which is where the allocation column drops, -108,279 at rung 0 to -2,597,998 (-3.4%) at rung 5, growing per rung. isel is now a (pool) row measured per unit on the workers (x1.96 allocs per rung, linear) and a breakdown of regalloc; regalloc:criticalEdges moved onto the workers likewise. Coloring re-mints physical operand boxes (colorVRegWith), a small per-op cost inside the same drop. The callee ABI is a name-sorted table bisected on the worker (a Map hashes through a witness slot, E3143) and the census/ordered-block maps became dense columns for the same reason. Emitted code byte-identical to the pre-change compiler on x64 (default and MAXON_MAX_PROCS=1, .exe and .ir) and arm64-macos; tests/parallel-compile 8/8 with the new rdata-order case (sabotage-proved: registering in arrival order turns it red). | 379,600,778 | 636,052,811 | 1,167,480,002 | 2,212,208,245 | 4,352,903,262 | 8,537,157,550 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Backend pool trimmed after the isel joined it (optimize pass over the BackendPool change; CONTROL = the row above, same sources, temp/bf-scale-2.log). (1) CalleeAbiTable is hashed columns, not a name-sorted array bisected per call op: the isel asks the callee ABI three to four times per call op (outgoing-arg bytes, the argument moves, the class column), and a bisection over 8.5K names walks the shared prefix of thirteen of them per ask - MEASURED at 251 of the isel's ~840 samples in a pool-of-one (MAXON_MAX_PROCS=1) sample profile of the self-compile (compareBytesOrdinally + entryFor). One Array.hash probe over the callee's bytes with linear probing (a Map is refused on the worker path, E3143) reads 85 samples; the names are one flat ByteArray plus a starts column, so a worker's copy is five array clones instead of two allocations per callee per worker, and the comparator-closure sort is gone. (2) lowerUnit starts on the empty TargetModule and RdataRequestLog the previous unit's hand-over left behind, so IrModule.create (7 allocations) and the log (2) are minted once per unit, not twice. (3) The rdata fold returns before minting a label map for a function that logged no request, which is nearly every one (731 jump tables and 88 float islands across 8.5K functions). Self-compile (--metrics, same sources): pool-of-one isel 1,289.5 -> 1,012.9 ms (the serial isel before the pool was 1,207.6), its allocations 7,548,016 -> 7,252,332; 12-worker isel sum 3,379.2 -> 2,634.8 ms; regalloc row allocations 144,382,259 -> 143,740,374 (the table's per-worker copies and its sort); total 253,163,221 -> 252,587,013; exe and .ir byte-identical to the pre-change compiler. The 12-worker isel sum still sits ~1,600 ms above the pool-of-one figure with identical allocation and byte counts at 1 and 12 processors, so that excess is SMT/memory contention and not work: 7.25M isel allocations, one box per Target op, through one allocator. phase:isel allocations -5,504 at rung 0 to -22,909 at rung 5, x1.96 per doubling unchanged. | 379,221,680 | 635,682,440 | 1,167,003,310 | 2,211,643,200 | 4,352,024,993 | 8,535,793,655 |
| 2026-09-13 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | runtime/ source tier: a second library root read on every compile, plus a per-path provenance memo (QueryDatabase.fileProvenance). The tier's own per-file provenance probe resolves the path and the project root against the working directory and tests containment, at ~100+ allocations a question asked 2-3 times per file per compile; memoizing it takes the tier from +29,732..+49,038 to -24,194..-40,048 allocations against the pre-change compiler across rungs 0-3, emitted code byte-identical. The prior 'about four String allocations per question' figure in StdlibSource.maxon was measured wrong and is corrected at its six citations. | 377,834,787 | 634,154,279 | 1,165,290,619 | 2,209,336,772 | 4,348,678,154 | 8,530,284,447 |
| 2026-09-13 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Clock family moved from Std-IR builders to runtime/Clock.maxon source (__clock_now_unix_s, __uptime_ms); runtime functions are no longer classified LibraryFacts.unreachable so their bodies lower. Emitted code is byte-identical to the builder's. The sourced body needed a visibility admit-list in SemanticCheck.calleeVisibleFrom, whose first conjunct isCompilerInternalCallee is NOT allocation-free -- it routes through isBuiltinConformanceImplName -> splitQualifiedName at ~23 allocations a call, measured 22.3/23.2/23.8 across rungs 0-2. Asking the ordinary visibility rule FIRST (an admit-list only turns a refusal into an admission, so the orders are equivalent) recovers -23,426/-41,633/-77,961/-150,705 allocations at rungs 0-3. | 378,420,552 | 634,749,102 | 1,165,825,657 | 2,209,886,443 | 4,349,253,799 | 8,531,138,606 |
| 2026-09-13 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L11 (children and POSIX subprocess pipes join the netpoller; the 64-slot process store and park kind 2 retired): this change measures ZERO in the compiler at every rung. MEASURED against a control, not inferred: the pre-change compiler was built from HEAD sources by the L11 binary, and BOTH were run from the SAME slot path in one session (temp/l11/scale-control.log, temp/l11/scale-change.log), which is the remedy this instrument's own `minted at` note prescribes for the path-length term. Allocation delta change-minus-control by rung: -8, -5, +40, -34, -79, +14 — alternating sign, no growth with the rung, magnitude at most 79 against 4.5M at rung 0 and 77.4M at rung 5. Bytes are 0.0015% LOWER (379,696,912 vs 379,703,052 at rung 0; 8,536,951,094 vs 8,537,079,258 at rung 5), consistent with StdOp.osWaitHandles and its ~80 exhaustive-match arms being deleted across every backend. ⇒ THE GROWING TERM AGAINST THE PREVIOUS ROW IS NOT THIS CHANGE'S: the control reads the same deltas against that row (+10,492 at rung 0 rising to +27,902 at rung 5) as this tree does (+10,488 to +27,924), so the whole of it belongs to the commits landed between that row and HEAD. A reader diffing this row against its predecessor without a control would have attributed it here. Emitted-runtime structures are the instrument's blind spot (the corpus spawns no children and reads no pipes), so what follows is structural and is gated by cases rather than measured here. THE ONE REAL SCALING DEFECT THIS RUNG FOUND AND FIXED is the O(n) timer cancel scan the L10 row filed as debt: emitGtTimerStoreRemove walks the whole live timer heap under __sched_lock, and this change routed two new high-frequency streams through it — every child exit, and every pipe-read readiness, which fires once per chunk boundary of every streamed child output — NEITHER of which ever arms a deadline, so every one of those scans was a search that could only fail (T sleepers streaming M chunks from C children paid O(T*(M+C))). The cancel side now branches on the same "deadline != 0" word the arm side branches on, at all four sites (__np_pd_ready_one's wake, __np_pd_drop's single and group arms, and __np_pd_deadline's re-arm, which had the same defect); a wait that armed nothing costs 0 steps. A NOTE IS NOT A GATE AND THAT IS THE LESSON HERE — L10 recorded this scan as debt in a plan file and the note protected nothing while this rung multiplied its traffic a thousandfold, so the property now has a witness (__Builtins.schedTimerScanStepCount, counting entries INSPECTED rather than cancels attempted, so a guarded call reads 0 where a call count reads the same either way) and a case that reads it with a positive control. What remains filed as debt is the residual O(n) for a cancel that really does have an entry to find; the fix is Go's, storing the heap position back into its owner. The other new runtime structures are bounded by construction: the Windows child-key allocator is a free list threaded through the pd records (O(1) alloc and release, sized by PEAK concurrent children rather than cumulative), and the multi-source park group is capped at 3 members by its fixed scratch, so its walk is bounded by the group and not by anything global. | 379,706,738 | 636,185,177 | 1,167,547,290 | 2,212,238,690 | 4,352,850,047 | 8,536,949,056 |
| 2026-09-13 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L12 (x64-windows IO folded onto the ONE scheduler netpoll port; overlapped sockets; a pre-existing exit-drain defect fixed): this change measures ZERO in the compiler at every rung. MEASURED AGAINST A CONTROL, NOT INFERRED: the pre-change compiler was built from HEAD sources in this same session and BOTH were run from the SAME slot path (temp/l12-scale-control.log, temp/l12-scale-change.log), which is the remedy this instrument's own note prescribes for the path-length term. Allocation delta change-minus-control by rung: +11, -68, -76, -1, -71, -18 � alternating sign, no growth with the rung, magnitude at most 76 against 4.6M at rung 0 and 77.4M at rung 5. Growth ratios are identical to the control at every rung (x1.50 x1.67 x1.80 x1.89 x1.94). Bytes are 0.017% higher at rung 0 and 0.0015% at rung 5, consistent with one new op (StdOp.osSocketOverlapped) and the socket emitters entering, against StdOp.osIocpCreate and its ~52 exhaustive-match arms leaving. => THE GROWING TERM AGAINST THE PREVIOUS ROW IS NOT THIS CHANGE'S, FOR THE SECOND ROW RUNNING: the control carries essentially the whole of the +71,477 at rung 0, so it belongs to commits landed between that row and HEAD. L11's row warned about exactly this and the warning earned its keep � a reader diffing this row against its predecessor without a control would have attributed it here twice over. Emitted-runtime structures are this instrument's blind spot (the corpus opens no socket and reads no pipe), so what follows is structural and is gated by cases rather than measured here. THE CHANGE IS A NET SCALABILITY WIN AND THE HEADLINE IS DELETION: two UNBOUNDED SPINS are gone � the dropped reader's busy-wait on ioParked == IoParkedDrainDone, and the PAUSE loop in the hand-assembled completion thread � each replaced by a park on the poller, along with the whole second completion port and the OS thread draining it. New structures are bounded by construction: the pd table is INDEXED AND NEVER ITERATED (three readers of the capacity word, all bounds or grow tests), so the parity split that now keys a descriptor at 2*fd costs SLOTS AND NO TIME � memory 2^ceil(log2(2*handle))*8 bytes, bounded by peak handle count because Windows hands out the lowest free handle index; and __np_op_open/__np_op_close per operation is O(1) with no allocation in steady state, since key recycling returns the same index and the record is already carved. WHAT IS FILED AS DEBT: a __mm_alloc/__mm_free pair per socket send and recv for the 24-byte WSABUF scratch, through the FULL managed allocator rather than a slab bump � O(1), roughly 3-5% beside the WSARecv it accompanies, and the fix is to move the WSABUF into the GT struct beside the OVERLAPPED that is already there, which is a layout change next to the hand-assembled chunks and wants its own commit. | 383,624,020 | 640,036,878 | 1,171,124,006 | 2,223,069,775 | 4,354,635,968 | 8,537,605,202 |
| 2026-09-14 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L13 (server-side TCP: bind/listen/accept/getsockname parking on the netpoller, four native lanes): this change costs a FLAT ~+4,490 allocations at EVERY rung against the L12 row (+4,520 +4,450 +4,464 +4,512 +4,516 +4,464 by rung, the instrument's own delta column), and the compiler-side half measures ESSENTIALLY ZERO. A term whose whole spread is 70 with no trend, across a corpus that grows 32x, is not a scaling term: the ~2,000 lines of new listener/netpoll emitters, the new StdOp.osSocketServe with its ~52 exhaustive-match arms, the four per-lane lowerings and the four new ws2_32 IatSlots cost nothing that scales. Growth ratios are unchanged at every rung (x1.50 x1.67 x1.80 x1.89 x1.94 allocations; x1.66 x1.82 x1.89 x1.95 x1.96 bytes). THE FLAT TERM IS PARSED STDLIB AND IT IS THIS CHANGE'S: every compile parses the whole stdlib whether or not the program mentions it, and this adds ~91 lines of it (stdlib/TcpListener.maxon at 54 lines, +16 in Builtins.maxon for __ManagedListenerError, +21 net in TcpClient.maxon). The L10 row measured the same effect at ~25 stdlib lines for +1,351, i.e. ~54 allocations per line; 91 lines predicts ~4,550 against the ~4,490 measured. ATTRIBUTED WITHOUT A CONTROL, AND THE REASON IS STRUCTURAL RATHER THAN LAZINESS. The two rows before this one both ran a control and both found the growing term belonged to other commits, so the omission is deliberate and argued: (1) the term here is FLAT, which cannot be a scaling defect; (2) neither commit landed since the L12 row (54f1ada5cf, 15ee1f41a0) touches stdlib/ or runtime/ source at all, so neither can own a parsed-source term; (3) the magnitude matches the known per-line cost. AND THE CANONICAL CONTROL IS IMPOSSIBLE FOR THIS CHANGE, WHICH IS WORTH RECORDING: building HEAD sources with the change binary -- the method both previous rows used -- fails with E4016, because the change binary installs the listener runtime and transcribes __ManagedListenerError while HEAD's stdlib declares no such enum. That refusal is the BuiltinErrorOrdinalCheck firing in the direction opposite the seed trap, and it is independent confirmation that these checks are driven by the INSTALLING RUNTIME rather than by scanning the corpus -- the property the whole error-enum design of this rung rests on. Emitted-runtime structures are this instrument's blind spot (the corpus binds no socket and accepts no connection), so what follows is structural and is gated by cases rather than measured here. THE NEW SERVER PATH ADDS NO SCAN: a listener is an ordinary poll descriptor in the same indexed, never-iterated table, accept parks on the listener's OWN record rather than on a per-accept minted source, and the Windows road reuses the existing RegisterWaitForSingleObject band -- so a second acceptor meets the one-waiter-per-direction rule in O(1) instead of stranding. bind/listen/accept/getsockname are O(1) kernel calls with no runtime-side structure behind them. WHAT IS STILL FILED AS DEBT, UNCHANGED BY THIS RUNG: the __mm_alloc/__mm_free pair per socket send and recv for the 24-byte WSABUF scratch (L12's row), and the residual O(n) timer cancel scan for a wait that really did arm a deadline (L11's row). | 383,888,122 | 640,248,841 | 1,171,364,300 | 2,223,380,786 | 4,354,974,547 | 8,538,024,100 |
| 2026-09-14 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Rung 5 of issue #1 (x64 memory-destination ALU fold; scheduler builders a constant function of RuntimeUsage). The x64 isel fuses loadIndirect -> binOp/binOpImm (add, sub, and, or, xor; qword) -> storeIndirect of one word into x64AluBaseDispReg/Imm32, emitted at the store, refused where a second reader, an intervening memory write (stdOpMayWriteMemory, now the one predicate LICM and GuardedAccessJoin also ask), a SIB address or a fused compare's flag window forbids it. MEASURED AGAINST A CONTROL (HEAD built by the slot, same slot path, interleaved, --repeat=1; temp/rung5/opt-scale-{control,defs}-7..12.log): at rung 5 isel allocations -14,473 (3,481,391 -> 3,466,918), isel bytes +26.3M (+8%), isel CPU x1.16-1.29 across rungs 0-4, total CPU x0.995-1.003, emitted code -14,880 bytes. Isel grows x1.97 per doubling in allocations and bytes, so linear. The isel CPU is the census's one extra op walk, whose largest leaf is stdOpMayWriteMemory (36 of ~30,000 samples): each StdOpMeta read is a match over every StdOp variant. Two defects in the first cut were found by this pass and fixed: memoryDestinationAluOf and memoryIndexScaleOfFactor looped over allCases, which builds an array per read (+456,504 isel allocations at rung 5), and seven per-worker columns copied per-value facts the ops already carry (+145M isel bytes); the census now reads them off the defining op through StdValueDefs, rebuilt per function. The remaining +26M is one StdValueDefs per worker, sized to the largest function it sees. Self-compile 40.5 s -> 40.7 s (two interleaved rounds each, pre-optimize tree); fixpoint byte-identical. The scheduler half is the instrument's blind spot (the corpus runs no green thread): the child-pipe and streaming bodies install in every green-thread program and DFE sweeps them, byte-identical output for five programs, and __gt_park's clock-keeping is guarded by a seeded run-time word, 0.00% on a 20,000-park loop. | 392,196,596 | 649,303,652 | 1,184,420,689 | 2,247,667,013 | 4,386,909,445 | 8,595,019,290 |
| 2026-09-15 | C:\Users\Eric\Dev\maxon\.claude\worktrees\borrow-check\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.claude\worktrees\borrow-check\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Immutable XOR mutable (storage provenance: per-SSA-value root sets, per-callee summaries as a least fixpoint with stale-only re-traces, access paths with field distinctness where the stores are visible, reachability liveness of immutable names, write-time E3078/E3019/E3159 checks): measured SAME-PATH against the upstream a582138442 binary swapped into this worktree's slot (temp/scale-base.log), because this row is minted in a worktree whose path differs from the previous rows' and a cross-path delta is unattributable. First implementation: +84,738 ... +720,728 allocations by rung (+0.93% at rung 5; parse +543k per-binding site recording plus a DeclaredEnum box per valueIsManagedHeap query on ranged aliases, stdFanOut +162k from ~30 provenance columns copied per Std function, semanticCheck +79k), all linear. Two optimize passes: valueIsBoxedUnion memoised per type name; site facts deferred into reused per-parser scratch and filed only where something can ask; one FiledProvenance box per Std function; dense rank arrays, walk-stamped store slots, scratch reuse; project.opRanges.get no longer called for every op of every function in checkCalls (+583k at rung 5 after the write-time checks landed); indexDefinitions writes definition/hop columns directly instead of two boxes per op; three superlinear scans removed (per-door probing of every binding, per-var-site scan of all write targets, O(D^2) E3077 withdrawal). Residual products bounded by ONE function's size (writes x bindings x reads x (arms+loops) in rootReadAfter; bindings per write in liveLetSharingARecord/liveBorrowerOf; per-query function scans in collectFieldStores and rootPutIntoSlotBefore) cannot move on this corpus, which grows function count not function size; unmeasured here. | 383,863,589 | 640,847,388 | 1,173,210,985 | 2,228,080,149 | 4,365,165,521 | 8,560,045,206 |
| 2026-09-15 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | PhaseProbe brackets a main-thread phase with the monotonic process totals (processAllocTotal/FreeTotal/AllocBytes): main-thread byte figures now include each box's header, so the byte trend steps up once here by header x boxes | 504,307,879 | 818,211,822 | 1,467,060,309 | 2,758,136,027 | 5,353,201,694 | 10,476,048,920 |
| 2026-09-16 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Land A: a `let` message argument is LENT, not moved — `__share_<T>` marks the graph shared (2^61, beside the immortal 2^62), a marked record's count steps are atomic, and a static freeze (E3160) refuses every door through which a lent graph could be written: a parse-time tier in the parser and a whole-program tier in StorageProvenance with one memoized BFS per lend over the block graph. Measured on the landing tree. Allocations rise x1.50 to x1.94 per doubling — the corpus's own rate — and the tier is allocation-neutral here because the scale corpus spawns no service, so every freeze door is gated off by `spawnsAnyService()`: this row is a no-regression reading for programs that do not lend, not a measurement of the freeze. The CPU column is NOT comparable with the row above it (different session), and nothing here is attributed to it. | 505,900,903 | 820,487,311 | 1,470,395,765 | 2,763,883,662 | 5,363,712,039 | 10,496,095,059 |
| 2026-09-16 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | E3019 widened to a callee's field write through its parameter, with the receiver exemption carried transitively (the record-write closure is now taken TWICE over one seed — unexempted for the `let`-global question, exempted for the `let`-binding one) and a union-typed parameter admitted as a mutable scrutinee. Allocations move by +25 to +85 per rung, FLAT across the doubling rather than growing — the fourth mask column is one array per compile, not per-program work; the 83 `let`→`var` and the five loop restructures change no allocation shape. | 505,992,128 | 820,590,327 | 1,470,594,080 | 2,764,173,194 | 5,364,304,214 | 10,497,405,864 |
| 2026-09-17 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | /land #2 (the defect queue): end labels checked on every block, enum/union header checked, `from` through Set/List/Vector aliases and InitableFromArrayLiteral (the sweep now collects `<Name> from [` heads and interns a vector alias's element array), an inline `i64.min / -1` guard on signed `/` where neither the divisor excludes -1 nor the dividend excludes i64.min, sched debug-stream emitters (no code without --debugstream), float.hash fold, stdlib bound checks. Allocations vs the previous row: +15k at rung 0 rising to +578k at rung 5 (0.7%), the delta growing with the program — a per-program cost, linear (total allocs x1.94 at the top doubling). Not attributed per phase: no control binary was measured. | 522,612,351 | 840,285,031 | 1,490,967,357 | 2,796,369,729 | 5,414,004,993 | 10,637,084,114 |
| 2026-09-17 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Land B — front-end fan-out: freeze gap closed (B0), transfer walks carry a DAG with a visit table (B1), the per-file parse writes no shared index state and merge renumbers every generic-instance id (B2), a worker-safe parse path (B3), FrontEndPool lex/parse workers with per-worker index clones (B4), E3162, bare calls resolve to their one visible declaration. Allocations +2.2M at rung 0 rising to +13.1M at rung 5, GROWING with the program (≈+17% at rung 5): per-file artifacts own what they carry (ops and index records cloned where they enter an outcome), row-set answers, per-parse ParserAnchors. Every phase stays linear (top-rung ratio ≤ x1.99); frontEndPool x1.88. Self-compile wall 42.3–42.8 s (pre-B4) → 38.6–39.5 s, 3 of 3 interleaved. | 652,026,319 | 974,696,521 | 1,659,861,821 | 3,030,473,782 | 5,796,309,514 | 11,283,147,144 |
| 2026-09-17 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Land C: checkUnusedExports credits a type name once per reader file (one (reader, name) key set replaces each walk's own visited set; each file's path text, module directory and library bit are taken once), and semanticCheck's provenance walk resolves each body's calls ONCE per body keyed by function index — the walk's passes and the edge staging read those rows instead of hashing the callee name — keeps store slots in a per-walk table keyed by the whole (address, offset) key, and files each body's parameter edges after every fixpoint trace so collectProvenanceParamEdges traces nothing and releases the log once it has read it. READ THE PHASE COLUMNS, not the totals: phase:checkUnusedExports allocations 737,593 -> 289,274 and bytes 46.8 MB -> 16.4 MB at rung 5, phase:semanticCheck allocations 2,079,893 -> 2,079,267 and bytes 166.7 MB -> 171.7 MB (the per-call call-site rows), control and change ladders measured in this session. Against the previous row the whole-compile totals read 90,841,926 -> 91,034,773 allocations and 11.283 GB -> 11.629 GB at rung 5, but two spec-only commits landed between the rows and a total varies run to run with the backend pool's distribution of functions — the control compiler itself measured 91,483,681 / 11.654 GB here. Every phase stays x1.9-2.0 per doubling. Self-compile, three interleaved pairs: semanticCheck 6.20-6.25 s -> 3.00-3.03 s, checkUnusedExports 4.76-4.79 s -> 0.57-0.59 s, output byte-identical. | 702,603,342 | 1,030,174,436 | 1,723,116,096 | 3,123,571,457 | 5,954,520,997 | 11,628,744,875 |
| 2026-09-20 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | enum implements clause files a ConformanceDecl; enum witness credit in the library reach walk keyed by interface (index built once per walk), swept conformance index covers enums, declaredConformersOf for the mutation summary | 663,257,982 | 1,030,665,357 | 1,734,163,207 | 3,140,876,692 | 5,984,858,755 | 11,685,150,351 |
| 2026-09-20 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Per-file tuple-alias scoping: a tuple typealias resolves in the file that declares it. A per-declaring-file roster maintained incrementally by the single writer of tupleAliases, a three-tier scopedTupleAlias read door (readers-own-file, nameable, bare), a sweep gate that resolves eagerly only a declaration already read in the readers own file, and reader-aware denotedSlotType and sweptStructTypeOf tuple arms. MEASURED AGAINST A CONTROL on this same path, interleaved: stash the change, rebuild, ladder (temp/ctl-scale.log), restore, rebuild, ladder. Allocation delta by rung 1-5: +1,094 +1,088 +1,239 +1,599 +2,440 - FLAT across a 32x corpus and +0.0027 percent at rung 5. multiplyDeclaredTupleAliases stays empty for any program in which no two files declare one name - the first declaration of a name returns on a tupleAliases.get miss before it is touched, and the read door then falls through on a miss on an empty map. nameableTupleAliases does NOT stay empty, and an earlier draft of this row claiming both did is corrected here: its upsert sits ABOVE that early return and fires for every alias nameableFromAnywhere admits, and Parser.typeAliasVisibility forces Visibility.global on every alias in a stdlib source, so stdlib Map alone puts Map.Entry and MapIterator.Entry in it on every compile. Two upserts per compile, which is why the flatness above is unaffected. The sweep gate short-circuits on allFilesFolded in the real parse, so what the delta above actually buys is the sweep-time FilePath.equals, which lower-cases both whole paths on Windows - not a toString, which returns the field and allocates nothing. A contested and a contest-removed program compile to BYTE-IDENTICAL binaries. RUNG 0 IS EXCLUDED, AND THE REASON IS A MEASUREMENT OF THE INSTRUMENT: re-running the ladder on the IDENTICAL binary over the IDENTICAL tree moved rung 0 by +247,561 allocations while rungs 1-5 moved by at most 47, so the noise floor is about 50 allocations from rung 1 up and rung 0 carries none of the precision a delta of this size needs. A rung-0 figure is not evidence about any change, and an earlier draft of this row that attributed one to the preceding commit 5c2cab9116 is WITHDRAWN for that reason. | 691,322,163 | 1,038,879,047 | 1,735,028,183 | 3,141,837,484 | 5,985,979,335 | 11,686,602,260 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | PoolSizing: BackendPool, StdPassPool and FrontEndPool derive min(P, jobs) and mint the "W worker(s) over P processor(s)" line through one helper beside PoolDispatch, with one Runtime.processorCount() read and the processors-below-one floor on all three. No pass, IR op or indexed collection was added, so the ladder is read for shape only: rung-over-rung allocation ratios stay at the corpus growth (x1.5 to x1.9 against emitted code growing x1.62 to x1.96), linear. The per-rung delta against the previous row is NOT this change's: that row predates 8f515b17c4, 72e336c5df and 8ab8e3950e, which are where the drop comes from. Three PoolSizing records per compile is the whole allocation cost of this refactor and is below the instrument's ~50-allocation noise floor from rung 1 up. | 697,832,461 | 1,006,505,065 | 1,669,333,781 | 3,003,054,511 | 5,705,911,472 | 11,127,036,813 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Fallthrough join reconciled like a merge: a value moved in an arm that ends `and fallthrough` is dropped on the fallen-into arm's dispatch edge, through the existing two-edge idiom (movesALiveBinding, an edge block, reconcileMovesAtTwoEdgeMerge) — no new pass, IR op or indexed collection. Read for shape only. The per-rung allocation delta against the previous row (which is this same tree one refactor earlier) is the cost of the fallthrough dispatch-edge reconciliation on a corpus whose matches fall through rarely; a first draft that allocated an empty array per match arm read +436 to +5,781 across rungs 1-5, doubling per rung, and the reviewer's finding removed it. Ratios stay at the corpus growth: linear. | 697,862,080 | 1,006,492,667 | 1,669,275,700 | 3,003,079,902 | 5,705,950,540 | 11,127,145,312 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Fallthrough dispatch-edge reconciliation, final shape: the two-edge join helper is called only under `prevFallthrough and movesALiveBinding`, returns the edge block id, and the per-arm record the previous row's draft minted on every match arm is gone. This row supersedes the previous one; a match with no fallthrough allocates nothing new, and the remaining per-rung delta is the instrument's ~50-allocation noise band. | 697,855,572 | 1,006,498,980 | 1,669,276,356 | 3,003,112,276 | 5,705,905,181 | 11,127,046,329 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | FunctionAliasRegistry: function-type aliases file-scoped like ranged ones (rows per declaring file, a shape-contest fixpoint minting one row per distinct shape, scoping at the name-resolution doors, E3063 for an exported contest). Read against a CONTROL built from HEAD in one session: the first shape cost +14.5k allocations at rung 0 and +23.9k at rung 5; per-phase attribution against the control found the growth term was IndexFingerprint.openGroup/closeGroup storing a label String per group per FOLD in valuesOnly mode (6 groups after this change, 5 before) and the constant was nameable filed eagerly on every alias record per fold. Gating the group store on label detail and filing nameable only once a name is contested leave +2.4k at rung 0 and +6.6k at rung 5, linear (rung-over-rung x2.0-2.1 on totals, unchanged), CPU within the noise band. What remains is one allocation per fingerprint.note per fold for the three new registry maps and one declaredNames array per compile. Debt filed: ProgramSignatures.fingerprint() allocates about 170 times per FOLD (43k at rung 0, 180k at rung 5) for a self-consistency check; note() could be allocation-free. | 698,119,369 | 1,006,812,212 | 1,669,533,021 | 3,003,346,945 | 5,706,260,842 | 11,127,499,134 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Existential deep clone through a per-conformer clone word in the witness table (header 40 to 48 bytes), a closed-world gate over every conformer of the interface (the gate reads the stamp), an in-flight set in memoizedAggregateCascadeAnswer that turns a hang on a conformer holding its own interface into E4014, and the stamp gate widened to the cloner installer's roster. Read for shape only: rungs 0-5 +530 to +2,156 allocations, doubling with the corpus (linear), against the previous row. The per-compile cost is the interface-slot scan the clone-word stamp is gated on; no corpus program holds an interface-typed field, so the roster walk and the blame walk never run there. | 698,183,478 | 1,006,823,874 | 1,669,659,783 | 3,003,406,865 | 5,706,333,985 | 11,127,482,240 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Existential clone gate, after /optimize: the conformer verdict under an enclosing gate walk was recomputed per holder (a blanket in-flight suppression of the memo), giving 17.5 parse allocations per (holder type x conformer) pair — quadratic in program size and invisible to this corpus, which holds no interface-typed field. The new tests/ladders/genexistentialclone.sh (knobs: holders, conformers, padding types; a String-field control) read holders x conformers doubling at x2.16/x2.30/x2.50 before and x1.01/x1.05/x1.10 after; the 64x64 point fell from 176,322 to 1,942 parse allocations. The fix: an ordered walk-root stack with a depth rule (a walk keeps its answer unless it broke a cycle against an ancestor root) and a per-interface memo of the conformer verdict, journaled like deepCloneAnswers. This row supersedes the previous one; the residual against it is about 2 allocations per distinct aggregate name the gate walks (the walk frame and one more map in freshIndexes), linear, attributed by construction rather than measured. | 698,163,702 | 1,006,880,338 | 1,669,696,804 | 3,003,401,585 | 5,706,516,773 | 11,127,727,544 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | regalloc: a live row enumerates its live values through a two-level summary (BitRow in RegBits.maxon: one summary word per 64 row words, one top word per 64 summary words; add/remove propagate only on an empty/nonempty transition), replacing bitsetCollectRow's walk over every one of values/64 words at every clobber op of the liveness sweep, every screen-fired op of the splitter's pressure sweep, and every peak/split zeroRow. A rung-5 sample profile put 10.4% of in-text CPU in bitsetCollectRow under applyForbidden and analyzeBlockPressure; the new row-words visited counter (regalloc stats line, --log=codegen:debug) read 47,084,746 at rung 5 with a one-level summary (x3.93 per doubling, 98% the summary scan) and 2,422,482 with the second level (x2.28). Control-normalized over 5 interleaved rounds on the rung-5 corpus: regalloc:liveness 2.46x faster, regalloc:splitting 1.47x faster than BASE 0205680a63; the pre-change ladder read liveness x3.11/x2.92 and splitting x2.74/x2.43 at rungs 3->4/4->5. Emitted bytes identical to BASE over the rung-5 corpus and over maxon-bin itself (cmp: 0 differing bytes). Allocations +24,859 of 80.6M at rung 5 (0.031%): one summary and one topSummary array per BitRow per function (liveness 2 rows, coloring 1, splitter 4), linear in function count; the per-function PressureSweepScratch that owns two of them predates this change. Gate: tests/cli/regalloc-live-row-walks-scale-with-the-live-set (dense walk: 263 row words per extra statement; summary: under the bound of 16). | 698,513,298 | 1,007,270,418 | 1,670,128,430 | 3,004,134,949 | 5,707,431,337 | 11,129,221,602 |
| 2026-09-23 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | LSP maxon/projectLoading notification, VS Code status bar, and the Windows subprocess name search (CreateProcessA order, PATHEXT-only for an extensionless name, absolute answers, case-folded environment overrides; new StdOp.osPathQuery lowered on x64-windows only). Measured against a control built the same way from HEAD 22fbb88ab (git archive into temp/, built by the same slot binary): allocations -306 at rung 0 to -12,516 of 83.1M at rung 5, bytes -3.4 to -4.7 MB, emitted code bytes identical at every rung; no phase moved more than 9,265 allocations (signatures -9,265, load -4,740). The ladder corpus spawns no subprocess, so the new walk is not exercised here; the change adds an op arm to each pass and no algorithm. | 771,986,086 | 1,109,372,521 | 1,791,078,823 | 3,160,780,358 | 5,932,415,774 | 11,457,630,268 |
| 2026-09-24 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | try over a deferred (unresolved) receiver defers to E3004: DeferralSourceTable gains a chainCallKinds column read by every try door and the _ = door above a per-statement floor; an undeclared callee's try target is deferred and its async promise unresolved instead of an invented int. Measured against a control built the same way from HEAD b930f98da (sources stashed, same slot binary): allocations +1,350 at rung 0 to +8,361 of 83.1M at rung 5 (growth x1.14..x1.78 per doubling, linear); by phase at rung 5 only parse +5,078 (frontEndPool mirrors it) and signatures +3,259 move, the rest within 10. The corpus writes no undefined call, so the deferral paths themselves are not exercised here. | 772,064,356 | 1,109,619,086 | 1,791,388,336 | 3,161,373,116 | 5,933,426,083 | 11,459,699,583 |
| 2026-09-24 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | a deferred member chain's argument lists are parsed rather than skipped, so errors inside them are reported (an untyped closure argument defers its parameter types). Measured against a control built the same way from HEAD b19320440 (sources stashed, same slot binary): allocations +10, +24, +79, -1, +24 at rungs 1-5 - flat, within scheduler noise; the corpus writes no undefined call, so the deferred-chain path is not exercised here. | 772,264,962 | 1,109,762,115 | 1,791,750,031 | 3,161,997,023 | 5,934,609,367 | 11,461,945,002 |
| 2026-09-24 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | one 'has a definition' fact (ProgramSignatures.definesCallee, declaresCallee asked first) for the parser's deferral doors and SemanticCheck's trace; a contest or static/instance re-key moves EVERY per-declaration sweep fact through one roster (DeclarationSweepFact), so no residue is left on the source key; an extension instance method beside a type-body static registers as the instance member; E9003 for a declaration the sweep missed; a refused function-backed enum case called from another file defers. Against a control built the same way from HEAD 13fb95314: allocations -3,428 at rung 1 to -32,463 of 83.1M at rung 5, all in phase:parse - definesCallee asks the allocation-free declaresCallee before isCompilerInternalCallee (whose splitQualifiedName slicing HEAD ran first on every try target); ~8.3 allocations saved per added try site (3712 at rung 5). The corpus has no extension, contested name or static/instance pair, so the re-key is not exercised here. | 772,101,310 | 1,109,552,694 | 1,791,347,729 | 3,161,407,429 | 5,933,515,577 | 11,459,842,374 |
| 2026-09-24 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | E3168: a function declaring throws must be able to throw (some block ends in throwError/propagateError). Phase 1 ORs one flag over the throws-clause loop and allocates nothing in a program whose every clause is honoured; the position-keyed candidate index is built only when a candidate exists. The 15 compiler functions that could never throw lost their clause, and their callers lost their try. Against the previous row: allocations within noise of flat at every rung (+14 at rung 0, -3 to +79 between, +15 at rung 5). The corpus declares no unthrown clause, so phase 2 is not exercised here. | 772,094,079 | 1,109,543,565 | 1,791,363,020 | 3,161,401,021 | 5,933,506,809 | 11,459,842,001 |
| 2026-09-23 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Debugger stage 3 optimization pass (spliced bodies carry their bindings). Measured against the stage-3 tree before this pass, same path: rung 5 allocations 91,565,264 -> 88,182,926 (stage 2 was 80.6M); regalloc:rewrite CPU at rung 5 46.3G -> 2.5G ticks, per doubling x5.22 -> x1.81. THREE causes. (1) Every name of a spliced callee's PARAMETER is the caller's argument value, and the harvest touched and ranged each name over the whole caller: one value in main carried 519 names at rung 5 (135/263/519 at rungs 3/4/5), touches grew 270K/682K/1.94M. A name now applies only in blocks whose inline chain holds its site (DebugNameIndex: names grouped by value then site by two counting passes, looked up per enclosing site), touches 192K/383K/764K, linear, and touches are columns bucketed by op anchor instead of a sorted array of records. (2) The stdlib stable sort was O(n^1.5): a typealias nested in an extension loses bits(64) unsignedness, so nodePowerBetween's top-bit scan read 2^63 as negative and every node power was 0, and mergeTopTwo stamped the merged run with the left run's power; with both fixed a 200K-element sort does 5.1M compares instead of 48.2M (spec case array-sort/driftsort-compare-count-grows-as-n-log-n; the nested-alias defect itself is not fixed here). The harvest's two sorts are gone. (3) Only the LAST name of a shared value got live-through runs: main's acc covered 18 percent of the scaleDeepBlocks body it is passed into (3 rows); every applicable name now gets them, and a run opened at block entry starts at the block's first byte so alignment padding no longer splits it: 1 row, 100 percent. Carrier copies removed: link rebased every run into a fresh record (link -640K, now below stage 2), the splice copied every run (resolved in place), and encode merges abutting runs of one name (encode -345K). Rung-5 sidecar 17.64MB -> 17.36MB with full coverage; the compiler's own 17.37MB -> 14.49MB. What remains over stage 2 is owed: regalloc +1.84M and writeDebugInfo +3.52M are the bindings of called-once and multi-site spliced bodies (main holds 279,535 local rows at rung 5), inlineLeaves +169K is one DebugLocalDecl per spliced binding (the per-copy type and folded-record clones are gone). | 788,030,544 | 1,179,639,403 | 1,869,443,871 | 3,312,668,823 | 6,233,521,203 | 12,047,997,781 |
| 2026-09-27 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | log-as-a-service /land (registry of replaceable defaults, SharedValue, float union payloads, nanosecond clock, E3176, slog-style stdlib Log replacing the compiler's own logger). Measured against a CONTROL built the same way from BASE 1d3610cc8 at one path (temp/opt-scale-ctl-1.json): +259,623 allocs at rung 0 and +256,969 at rung 5, FLAT across rungs = the larger stdlib (Log, LogHandlers, Clock, Builtins) parsed per compile; the delta to the 2026-09-23 row below also carries the commits landed since. Before the optimize pass it grew with size (+517,804 -> +2,782,873) from: a SpawnGate allocated per token past a default (Queries token walk, 548,649 allocs at rung 3); the whole-program service survey and a per-call service-roster build running for every program because stdlib now declares a default (now keyed on an op-keyed registryUseSites table and a once-built message index); an E3173 closure per global initializer (now one closure); a SourceRange per call in argument widening. Self-compile wall time, 4 interleaved rounds, minimum: control 82,419 ms, before 91,268 ms (+10.7%: live-key digest in the signature memo key and declaration hash forced a full re-parse and a fresh index copy per worker), after 83,170 ms (+0.9%). | 880,593,377 | 1,259,309,176 | 2,010,433,272 | 3,502,422,447 | 6,529,585,152 | 12,686,061,232 |
| 2026-09-27 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | hot-path compiler logging removed: the PassLog buffer-and-replay machinery (StdUnit's per-function capturedLog array, per-worker PassLog, beginFunction/beginStep per function, replay), per-op/per-block/per-function trace and debug lines in CSE, foldConstants, foldEstablishedGuards, LICM, refineValueRanges, threadConstantBranches, unswitchInvariantGuards, inlineLeaves (called-once refusal and splice-budget lines), dfe and valueTupleReturn's log-only function walk, and four front-end lines. Per-pass banners/summaries, pool lines, typeNames and the regalloc ring event kept. The delta to the previous row is NOT this change alone: that row predates the log-as-a-service review-fix rounds, which also changed the compiler (every-door handle conversion, closure shapes, the refused-overload set, retain routing). Against a CONTROL built the same way from 9fbb665d9 at one path: -1,539 allocs (-173,330 B) at rung 0 to -4,720 (-578,477 B) at rung 5, all in phase:stdFanOut (reproduced by a second pair of runs); self-compile minimum 83,237 -> 83,395 ms (+0.19%, noise); every x64-windows golden byte-identical. | 881,928,530 | 1,262,494,662 | 2,011,979,839 | 3,504,253,765 | 6,532,197,267 | 12,690,153,065 |
| 2026-09-27 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A literal cast to its destination's declared type is E3010; range-check sites carry the resolved alias record, so nested aliases and float-alias fields get guards. Every doubling ratio matches the pre-change control to the third decimal (x1.326 x1.469 x1.617 x1.778 x1.879). insertRangeChecks allocs fall (no alias re-lookup); stdFanOut/releaseIr rise ~5 allocs per Std-tier function for the fresh LiteralCastMap createFromStd owns; parse falls below control from rung 3. | 884,154,794 | 1,264,754,828 | 2,014,350,626 | 3,506,866,783 | 6,535,320,088 | 12,694,266,303 |
| 2026-09-28 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Sentinel lookups throw: argSlotPosition/indexOfField/indexOfCase/liveOwnerIndexOf and friends raise MapError instead of answering count() or -1; four duplicate name scans fold into IrInterface.namePositionIn; type-parameter position columns become TypeParamSlots. Emitted code byte-identical. Against a control path-built from 0f27be435 by the same slot: -11,023 allocs at rung 0 to -29,450 at rung 5 (signatures, parse, frontEndPool; insertRangeChecks -578 flat); self-compile min wall 49.4 -> 49.3 s, allocs 226.12M -> 225.96M. | 784,426,711 | 1,152,291,855 | 1,904,264,128 | 3,405,103,003 | 6,459,552,997 | 12,653,330,116 |
| 2026-09-30 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | generic mixed-instance layout descriptors: descriptor tables, closure descriptor capture, feed-shape reservation for Self-returning statics, owning by-reference type-parameter cells, template by-reference facts for generic functions | 788,236,280 | 1,161,114,416 | 1,921,516,945 | 3,428,858,271 | 6,464,989,649 | 12,687,643,034 |
| 2026-10-03 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | moves for async/send/closure capture, owned closure environments, type-name ambiguity and visibility, the two-stage tree lock; the self-compile at +6.5% versus fa9fa0b0c (51.0 → 54.3 s), accepted by the user because about 1.0 s is the compiler's own growth | 811,830,846 | 1,187,994,457 | 1,963,327,964 | 3,467,073,897 | 6,521,686,547 | 12,782,748,494 |
| 2026-10-03 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | duplicate-declaration blame (E3061, E3006, E3169) chosen by path identity in byte order and by role, not load order; type names committed once after the merge in path order. A/B against HEAD from one location (temp/opt-ab/one): +39,485 / +44,207 / +53,646 / +72,514 / +110,159 / +185,576 allocations, all in phase:merge — one pathIdentity (resolve + normalize, ~335 allocations) per source file plus funcSignatureFloors growth (+260 to +324); CPU inside the noise band. The row-to-row delta against the previous row also carries a non-flat location term (+539k at rung 0 with no source change), so it is not this change's cost | 853,312,177 | 1,222,193,554 | 1,967,582,570 | 3,472,460,708 | 6,529,277,241 | 12,795,374,761 |
| 2026-10-03 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | x64-windows moves to the wide Win32 entry points with UTF-8⇄UTF-16 conversion at every OS text boundary — runtime/WideText.maxon plus wide builders. A/B against a two-stage HEAD control from one location: a flat +16.9k allocations per compile at every rung (the larger Windows runtime compiled into each program: stdFanOut, lowering, IR cleanup passes); phase:load bytes grow ~720 per source file (WIN32_FIND_DATAW 592 vs 320 bytes, UTF-16 path scratch) with the allocation count unchanged; CPU 0.98–1.01, noise | 863,137,217 | 1,229,563,360 | 1,974,631,064 | 3,494,635,278 | 6,535,617,313 | 12,800,207,589 |
| 2026-10-05 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | spec-test speed: in-process cross-program library-parse cache (footprint + structural rebase), determinism fixes in the compiler pools (static job assignment, dispatch-order splice, retired worker handles, log flush barrier), canonical merge order, LineWays layout-order seeding (phase:encode x2.18→x1.96 at rung 5), distinctSwitchTargets open-addressed table (regalloc:blockOrder bytes x2.19→x1.96), name-resolution fixes; the cache's own bookkeeping is a flat per-compile cost in this single-compile instrument | 871,762,917 | 1,236,444,472 | 1,975,428,723 | 3,482,531,973 | 6,482,207,246 | 12,539,457,454 |
| 2026-10-06 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | persistent library cache: stdlib/runtime #if views, held parses and a library-first signature baseline persisted under the run-cache root; front-end pool adopts only as many workers as jobs. This single-compile instrument runs a namesOverlap corpus, so it measures the declined-baseline path: vs HEAD swapped into one path, warm −5,016 / +1,529 / +14,420 / +40,455 / +91,716 / +194,973 allocs (≈496 per user file, 0.19% at rung 5: the speculative per-file discovery before the decline); cold rung 0 pays +583,633 once per compiler identity and root (library lex, two baseline builds, pack writes + codec round trip). A pre-fix tree folded every user file twice before declining (+827,533 at rung 5); fixed by an O(1) overlap flag checked per file | 938,109,104 | 1,226,728,061 | 1,956,173,784 | 3,478,876,041 | 6,486,533,120 | 12,560,025,048 |
| 2026-10-06 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | whole-function exits share a hash-consed cascade of drop blocks (each exit keeps its innermost release inline, BranchCleanup keeps an emptied exit's own return tail), so a function's error-path code and register allocation are linear in its exits. Self-compile A/B against a HEAD-source control, 3 of 3 interleaved: 57.1-57.2 s -> 49.0-49.7 s wall, regalloc 18.8-19.0 s -> 10.4-10.9 s, code 18,371,373 -> 18,216,047 bytes. tests/cli error-path-drops: code growth per doubling 3.25-3.51x -> linear. Ladder vs the previous row: +75,440 / +113,942 / +197,775 / +365,402 / +700,764 / +1,371,390 allocations (+1.37% at rung 5), doubling per rung - linear: every function with an owned binding at an exit gains its drop nodes, terminal and return tails. | 941,849,805 | 1,232,136,349 | 1,967,423,047 | 3,495,235,119 | 6,517,696,959 | 12,635,387,433 |
| 2026-10-06 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | backend pool assigns first-free (per-job isel, drain bookkeeping reserved to pipeline depth) and runs branch cleanup, frame and encode inside each function's job (FunctionEncodingFacts/SpanLineTable travel with the unit; chunks and call-stack bytes carried home; one colour scan per function); Std and front-end pools keep static shares; log flushed inside writeExe/writeDebugInfo/vacate brackets; Array.sort fixed (unsorted on duplicate-heavy inputs, unstable through the n=4/8 networks); spec batches keep a module-var case and a spawn case apart. Self-compile vs a HEAD-source control, 3 of 3 interleaved: 49.3-49.6 s -> 42.7-43.1 s; regalloc driver 10.5 s -> 9.2-9.6 s now including the per-function tail; main-thread encode 3.5 s, prologueEpilogue 1.3 s, branchCleanup 0.4 s moved onto the pool. | 940,814,203 | 1,231,322,575 | 1,964,751,603 | 3,489,042,660 | 6,504,218,349 | 12,608,491,581 |
| 2026-10-08 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | the ladder compiles again: the buffer-surface knob stops declaring its own `Byte`, which declaration-identity aliases (4105d4fd1) made a different element type from the library's, so rung 0 was refused with E3005 and every run since was BROKEN; tests/cli/scale-test-rung-zero-compiles-and-every-witness-holds.maxtest gates it. The delta vs the 2026-10-06 row therefore spans every commit since, including 1646b6d7f (protocol shadow contest table moved onto IrInterfaceMap) - not attributable to one change. | 728,885,142 | 1,082,117,360 | 1,811,238,953 | 3,261,009,492 | 6,162,860,428 | 12,057,335,999 |
| 2026-10-08 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | a captured enum or union value dispatches its methods and accessors (capturedMethodCall and the accessor door (enumMemberReadableOff, parseEnumAccessor) offer the enum route; one typeIsEnumOrUnion predicate); spans bf83912969 (MCP result documents, no compile-path change) too. Ladder linear (parse allocs x1.90); flat per-rung delta, and the corpus captures no enum, so the feature itself is a blind spot here. | 730,350,902 | 1,083,396,040 | 1,811,938,848 | 3,261,785,297 | 6,163,717,906 | 12,058,433,642 |
| 2026-10-10 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | phase:insertRangeChecks made linear: the per-guard rangeCheckMessage spelled each alias through contestedDeclarationSpelling, which walked every claimant of the alias's name (guards x claimants; the corpus's namespace knob gives NsScore one claimant per namespace). A pass-local DeclarationQualifierMemo summarizes each name once. 7-rung reading: insertRangeChecks allocs top ratio x2.83 -> x1.93, bytes x2.40 -> x2.01, CPU x2.62 -> x2.01. Regression ladder tests/ladders/gencontestedalias.sh. | 813,290,740 | 1,087,613,222 | 1,817,737,713 | 3,269,639,078 | 6,174,035,057 | 12,065,161,580 |
| 2026-10-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | memory-safety first-principles change: counted borrows decided by hold markers (HoldResolution), E3070 + iteration lock + BorrowCheck deleted, by-ref argument overlap (E3186), library-tier raw surface (E3185), deep read-only provenance for module lets and SharedValue reads, guard pages, declaration-site E3143; lock-heartbeat upkeep excluded from the metered total (it made --repeat nondeterministic by 156 B, also on HEAD). The corpus changed too (bufferSurfaces knob deleted), so the delta vs the previous row is not attributable to the compiler alone. | 731,250,246 | 1,064,243,496 | 1,728,066,379 | 3,067,752,613 | 5,781,134,978 | 11,309,084,385 |
| 2026-10-11 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | no-plain-numbers: var births and every rebind are range doors; literal containers carry column bounds; float intervals; ladder warms the library cache and bills lock upkeep outside the totals | 747,762,188 | 1,115,283,816 | 1,861,580,636 | 3,355,167,937 | 6,355,127,784 | 12,423,376,147 |
| 2026-10-16 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | let as reference capabilities (stage 1): semanticCheck stays linear; typeImplementsInterface answers one pair from the swept conformance index instead of walking every struct per query, conformers per interface are indexed once (DeclaredConformerIndex), and the var-liveness and keep settles are one ordered pass and one worklist | 853,117,183 | 1,230,787,889 | 1,989,912,002 | 3,540,738,000 | 6,672,303,111 | 13,025,669,898 |
| 2026-10-20 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | storage reads a later evaluation in the same statement can free are held: the write-target chain, every operand list (union/struct/tuple/fromName/map key/async/send/indirect/conformance), builtin-method receivers, and omitted defaults that run after the last written argument; read-only provenance follows the record through holds, shares and payloads; 'needs no hold' is one must-fact | 857,068,872 | 1,235,116,368 | 1,994,052,757 | 3,545,194,751 | 6,677,493,221 | 13,032,506,174 |
| 2026-10-20 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | a borrowed or not-provably-sole trivial tuple leaving the green thread is copied, through one thread-hand-off decider every spawn-factory, message and publish argument asks; a generic instance's request carries the tuple layouts its arguments name; a tuple literal is typed by the declaration its reader can see; service companions no longer canonicalize tuple names before range contests settle | 850,324,701 | 1,228,211,111 | 1,986,849,833 | 3,537,589,906 | 6,668,666,818 | 13,021,674,596 |
| 2026-10-22 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | an interface requirement slot and a with/where binding are one stored file-complete RequirementType that every consumer resolves, and builtinConformerMethod builds only the one matching synthesized protocol method instead of nine protocol interfaces per String-method call (matched HEAD control: -4.6% allocations at rung 5) | 889,207,247 | 1,262,314,212 | 2,017,157,776 | 3,554,626,992 | 6,664,622,455 | 12,977,039,262 |
| 2026-10-22 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | the reserved-callee path (isBuiltinConformanceImplName -> supplyingProtocol) builds no protocol array and slices no qualified name per callee: one top-level IntrinsicConformableProtocols list and in-place method comparison (semanticCheck -8.47%, lowerMaxonToStd -5.89% allocations at rung 5 against the same tree before) | 889,476,857 | 1,262,190,476 | 2,016,247,683 | 3,552,144,003 | 6,658,994,234 | 12,965,121,511 |
| 2026-10-26 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Vector renamed FixedArray; a FixedArray get/set at a proven index is total (parse-time knownValueOf shared with divisorProof, per-op provenFixedArrayAccesses side table, __managed_set_unchecked) and a generic base+constant displacement fold before isel on x64/arm64/wasm. Against a control built from a1d30e7a4 the same way (seed->C1->C2) the proof costs +5,476 allocations at rung 5 (+0.005%, phase:parse, one KnownValue box per division site), after removing a per-call FixedArrayIndexVerdict box that had cost +28,881; the fold adds one linear walk per function in isel (+~6k isel allocations at rung 5). | 1,135,682,186 | 1,513,695,438 | 2,276,432,025 | 3,835,186,204 | 6,976,848,955 | 13,337,525,398 |
| 2026-10-26 | /Users/estern/Dev/maxon/maxon-bin/.maxon/maxon (corpus /Users/estern/Dev/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Set/List from <array expr> + one writable-state predicate (ProgramSignatures.recordKindIsWritableState, memoized per kind in RecordKindWritability): vs 98e377ea5 interleaved --repeat=3 x2, allocs -30462 (rung 0) to -48556 (rung 5), CPU 0.98-0.99; the tracer's per-name namedTypeIsUnwritable memo and three kind lookups (heldRecordKindOf/heldKindOfValue/heldKindOfPlacedValue) collapsed into heldKindOfValue -> heldRecordKindOfTag | 1,044,486,199 | 1,410,102,008 | 2,141,928,813 | 3,641,759,543 | 6,676,958,440 | 13,050,785,311 |
| 2026-10-26 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | file-scope initialisers parsed by the body parser (scalar fold in the sweep, record probe, __global_init bodies): vs e022ed26a interleaved --repeat=3 x2, phase:signatures +379,228 allocs (rung 0) to +974,119 (rung 5) - a constant ~357k for the ~1,000 library lets plus a linear term (+612 allocs per scalar let vs 375, +1,431 per record let vs 839 in signatures; +636 per record let in parse for its __global_init body); total CPU x1.024 (rung 0) to x1.003 (rung 5); the throwaway initializer Parser now sizes its artifact's type-name interner from the initializer's bytes, not the declaring file's (O(lets x file bytes) -> O(lets); self-compile phase:signatures 1.90 GB -> 1.28 GB allocated, CPU -10%) | 1,167,442,517 | 1,547,214,112 | 2,317,593,839 | 3,878,755,658 | 7,033,956,754 | 13,414,683,053 |
| 2026-10-30 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | C1-C4 of the AES parity work (8962b6bff..3e7e2d7f7): add/sub/mul over known ranges record a proven interval (one binOpBounds per integer arithmetic op in the parser), InlineLeaves charges entry cascades apart and asks callerProvesArg per reliant site, ValueTupleReturn's slot-wise release planning, the inline push/word fast arms, and ScaleCorpus divisors derived with mod (more ops than the and-mask they replace). Every phase stays x1.9-x2.1 per rung at rung 5 (linear); allocation deltas against the 2026-10-26 row are +146k at rung 0 to -2.5M at rung 5, the decrease from the push/tuple fast arms allocating less in the compiler's own runtime | 1,191,833,791 | 1,578,708,735 | 2,349,348,961 | 3,912,761,396 | 7,062,088,081 | 13,500,936,096 |
| 2026-11-07 | C:\Users\Eric\Dev\maxon\temp\sweep-b\tree\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\temp\sweep-b\tree\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | compiler capacity sweep and FixedArray columns, measured against 759b59295 with both binaries in one location: allocs -2.87 percent and bytes -3.20 percent at the top rung, phase:load unchanged, CPU within noise | 1,213,573,680 | 1,642,629,008 | 2,510,075,104 | 4,246,050,288 | 7,768,723,472 | 14,893,017,664 |
| 2026-11-07 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | CommandLine and Process.environmentVariable on wasm32-wasi (environment reader split from the subprocess band), A/B against 656658692 with both binaries swapped into one slot: allocs +4 and bytes +224 at every rung (flat, code bytes unchanged), CPU within noise | 1,355,834,720 | 1,792,363,648 | 2,675,899,680 | 4,445,102,448 | 8,034,197,776 | 15,290,040,112 |
| 2026-11-08 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Union-cases companion recognised structurally in isSynthesizedName (a qualifyingTypeName walk plus a containsEnumInAnyFile probe per declaration, replacing a substring test), and generic instances judge interpolation over a bound type argument for the instantiating caller. Allocations rise by a near-flat 6-9k per compile against the previous row (the per-declaration walk over the constant-size library); every phase stays linear. Not an A/B: delta against the previous logged row, run from this checkout's slot path. | 1,356,549,392 | 1,793,070,096 | 2,676,589,584 | 4,445,759,264 | 8,034,788,224 | 15,290,499,744 |
| 2026-11-12 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Byte streams read through one buffered StreamReader over a ByteSource interface (subprocess via a new subprocessReadAvailable intrinsic, five per-stream subprocess read intrinsics deleted; TcpClient/TlsStream/File/stdin conform), ruling-17 fresh-marking of audited owned-memory intrinsics, and the reach walk crediting witness impls only for constrained instances and enum conformers a reached function mentions (WitnessEvidenceLedger, TypeMentions). Same-location A/B against parent a2941cd6b (both arms two-stage, interleaved, --repeat=1): total allocs +30,709 / +28,839 / +25,147 / +17,654 / +2,757 / -27,162 per rung, rung ratios identical to the control to the third decimal; deriveRuntimeNeeds falls linearly (-12,117 at rung 5), load grows by a flat ~2,500 (three more stdlib files) plus ~115 per rung-0 unit, every other differing phase is flat per compile (signatures +8.4k, frontEndPool +6.3k, merge +5.8k, parse +5.4k, stdFanOut -3.8k). A further ~-1,585 per rung-0 unit sits in no named phase. Absolute columns below are this checkout's slot path. | 1,545,878,752 | 2,086,647,216 | 3,168,950,736 | 5,361,656,224 | 9,804,087,360 | 18,718,623,552 |
| 2026-11-14 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Std fan-out dispatches only the functions holding an op (unreached library bodies no longer become pool jobs), A/B against 989d718 with both binaries in one tree on two fixture programs: stdFanOut 2,729,055 to 2,140 allocs for a program reaching nothing in the library and 2,881,426 to 215,499 for one that formats, sorts and prints; images byte-identical | 1,266,188,800 | 1,769,166,848 | 2,778,855,104 | 4,823,355,712 | 8,969,452,816 | 17,287,908,576 |
| 2026-11-14 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | The shared library-parse key holds only the program facts a library file's parse reads; a corpus file's call openings are walked once at discovery for by-reference hand-offs | 1,258,629,440 | 1,760,139,248 | 2,766,693,104 | 4,805,081,296 | 8,938,989,120 | 17,233,021,024 |
| 2026-11-14 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A program declaring a typealias the library also declares loads the library baseline; the shared-parse key carries the set of contested alias names | 1,258,763,584 | 1,760,289,232 | 2,766,899,952 | 4,805,388,800 | 8,939,496,736 | 17,233,927,664 |
| 2026-11-15 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | The signature index no longer records which functions return a name or a call: the fact had no reader, and its second walk of each such body is gone | 1,095,447,120 | 1,595,444,672 | 2,597,388,608 | 4,625,913,360 | 8,742,257,776 | 17,001,165,040 |
| 2026-11-15 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A library forwarder's fresh-return target is resolved inside the library, and a library forward callee name meets only an author binding in the name-overlap check | 1,101,829,024 | 1,602,748,160 | 2,606,533,680 | 4,638,740,016 | 8,762,446,016 | 17,036,074,864 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A library file never sees a declaration from a layer above it: every parser lookup takes the reading file's layer | 1,107,872,432 | 1,609,875,216 | 2,615,829,648 | 4,652,378,928 | 8,784,771,584 | 17,075,723,456 |
| 2026-11-14 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Each type's unique, linear and reply-holding answer is settled once per type and asked without a visited set until a walk is needed; same-directory A/B against a compiler built from the base commit: total allocations -0.09% at rung 0 to +0.03% at rung 5 (signatures +0.86% to +1.08% for the settle, parse -0.52% to -0.12%, semanticCheck -0.21% to -0.28%), growth ratios identical, emitted code bytes unchanged, images byte-identical at every rung; the corpus declares no unique or linear type, so the saving is read on tests/ladders/gentypeprops.sh and the self-compile | 1,402,204,336 | 1,935,298,288 | 3,002,651,296 | 5,165,089,920 | 9,547,507,088 | 18,341,147,696 |
| 2026-11-15 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | maxon lint: build leaves out the discarded-result rule and the two unused-declaration audits, which each rung's lint: rows measure | 1,192,525,568 | 1,717,957,104 | 2,769,790,064 | 4,899,461,024 | 9,217,588,320 | 17,881,208,992 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | The called-once rule is bounded by inline-site depth (MaxCalledOnceSiteDepth = 32): inlineLeaves keeps one depth column per function the rule asks about, and no corpus function nests past the bound, so code bytes are unchanged | 1,108,146,688 | 1,610,372,112 | 2,616,690,096 | 4,654,051,168 | 8,788,063,520 | 17,082,292,496 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | One roster predicate (RequiredFunctionRoster.names) answers whether a build requires a function, for the printer and the inliner. Against a compiler built from the parent commit at an equal-length path this costs a flat 9 allocations per compile at every rung, all in phase:load (the roster is built twice, once empty with the project and once from the request); inlineLeaves and inlineEmittedBand match the parent exactly. The rest of this row's difference from the row above is not this change: the parent's own compiler shows it too (+23,970 to +2,525,306 allocations), so it entered between that row's measurement and its commit. | 1,127,234,112 | 1,633,311,920 | 2,643,714,928 | 4,681,065,760 | 8,831,609,648 | 17,148,280,656 |
| 2026-11-16 | /home/user/m42/maxon-bin/.maxon/maxon (corpus /home/user/m42/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A debug version follows a folded block argument: the replacement primitive notes folded arguments and one fold forwards the versions that named them; newly located versions add rows in regalloc, encode and writeDebugInfo, and code bytes are unchanged | 1,128,034,992 | 1,634,784,288 | 2,646,559,184 | 4,693,704,224 | 8,842,737,120 | 17,215,851,392 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Seeded Go-style hash (ruling #78): String, Character, Array and Hasher hashes seeded per process on an aes or software tier, FNV-1a and djb2 removed, SHA-256 for output names, emitters walk type registries in name order, compiler digests are KeyedHasher folds through one digestOfBytes; against its parent before the rebase, +0.6% allocations at rung 5 | 1,141,850,368 | 1,648,730,016 | 2,663,224,912 | 4,710,294,496 | 8,862,908,496 | 17,243,217,424 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | bead3004833656be | A row carries its corpus and tree digests, and a delta is withheld across a corpus or a place (maxon 131). Against a control compiler built from the parent commit, both run from one directory and swapped into one path, this change is 3 allocations and 144 bytes FEWER per compile at every rung; nothing in a compile phase moves, since the change is in the ladder tool. That A/B was taken a few main commits before this row's tree. This row's deltas against the row above are withheld by the tool: that row predates the corpus column. | 1,142,301,056 | 1,649,214,736 | 2,663,777,696 | 4,710,983,408 | 8,863,869,664 | 17,244,771,488 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 54a04b0c83a44a59 | #118: a local's debug row covers the code where its location holds its value on every path (one must-hold harvest for slot and register rows; repeated-version search is one sweep per chain) | 1,150,121,344 | 1,662,584,064 | 2,688,567,024 | 4,752,073,520 | 8,946,363,984 | 17,379,474,000 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | eba936bd0b9504d1 | One door for the alias a written name denotes (maxon 124). Against a control compiler built from the parent commit and run from the same checkout, +592 allocations per compile at every rung (+580 at rung 1), constant in program size: the alias key is asked at the static-call and construction doors. The delta against the previous row also spans the six commits landed since it. | 1,150,873,856 | 1,663,295,872 | 2,689,185,968 | 4,752,513,712 | 8,946,456,608 | 17,378,853,408 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | aeff70151b1399de | #66: row-set answers are kept in one round valid while the instance registry's epoch stands, and the type-argument-kind walk shares its interior answers by the SCC rule. Emitted code identical at every rung. Against a compiler built from the parent, phase:parse reads 106 allocations under at rung 0 and 2,338 under at rung 5 (a walk that follows no view builds no visited set) and phase:frontEndPool 424 and 2,222 over (one round per parse overlay); no other phase moves with the rung. The corpus holds no ring of generics: that reading is tests/ladders/genshare.sh ring, in this log's Result of 2026-11-17. | 1,149,430,352 | 1,661,878,400 | 2,687,836,992 | 4,751,279,632 | 8,945,463,248 | 17,378,329,856 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 347717187711ed66 | A declaration's member roster owns lookup by name (maxon 94): a struct of 65,535 fields compiles in 1.35e9 CPU ticks where it took 18.6e9, and naming each of 32,768 enum cases parses in 1.39e9 where it took 52.4e9. The cost to a small program, against a control compiler built from the parent commit and run from a sibling directory of equal depth, interleaved, three runs each, MAXON_MAX_PROCS=1, total allocations per compile: a 16-field type +3,923 to +4,126 on 3.85 million; a 16-field type with a literal and readers +4,038 to +4,133 on 4.22 million; a 16-case enum with readers +3,605 to +3,792 on 3.86 million; fannkuch-redux +8,005 to +8,139 on 5.22 million. It is one roster record per layout instance, however the instance came to exist (declared, cloned by the merge, read from the cache), and one column array per enum layout instance: the merge phase carries +1,065 and +5,320 of it exactly on every run. Parse allocations are +2 per declared type and +7 for the one enum (its column array and that array's growth over 16 pushes), 0 for a program that declares no type. No map exists at or below the ceiling of 32 members, and a lookup allocates nothing. Read this change from that A/B, not from the deltas this row prints against the row above: those also carry whatever landed between the two rows with no row of its own. | 1,149,841,440 | 1,662,257,040 | 2,688,150,736 | 4,751,463,584 | 8,945,387,616 | 17,377,735,056 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 648ac6923f7ea964 | The library cache's packs no longer follow the process hash seed (maxon 178): generated Map and Set writers write in key order, and every settle walk that registers, interns, numbers or fills an array visits its table in key order. Against a control compiler built from the parent commit, run from a sibling directory of equal depth, interleaved, 3 runs, hash seed pinned alike, allocation counts identical across runs: a WARM compile of hello, fannkuch-redux and an HTTPS client allocates 76, 67 and 75 FEWER times and 110,240, 111,216 and 110,704 more bytes (+0.028%, +0.022%, +0.006%); a warm self-compile -12,039 allocations (-0.003%) and +0.002% bytes; a COLD compile that writes every pack +0.24% to +0.59% allocations and +0.22% to +0.63% bytes, one key column per table written. Those figures were taken on the tree before this row's rebase. Read this change from that A/B, not from the deltas this row prints against the row above: those also carry whatever landed between the two rows with no row of its own. | 1,158,717,104 | 1,674,347,136 | 2,706,608,592 | 4,782,794,480 | 9,002,714,112 | 17,487,532,720 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 5dc9888148ba4686 | #164: a sendable or isolated bound is judged from one index answer (standing, then the share walk), and the conformance pass reaches every instance an instantiation holds in a field, a container or a tuple. Emitted code identical at every rung. Against a compiler built from the parent (taken one commit earlier, on 4bc653c), checkDeclarations reads 962 / 1,012 / 1,112 / 1,320 / 1,720 / 2,528 allocations over (differences doubling: the walk's record per site and its per-pass memo); no other phase moves with the rung. The corpus declares no region bound, so this row shows the walk's fixed price and nothing about a bounded program. | 1,158,864,576 | 1,674,540,432 | 2,706,893,536 | 4,783,273,792 | 9,003,560,016 | 17,489,133,632 |
| 2026-11-17 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | 8d76b31a04c59392 | Generic var bindings own their value through the layout descriptor (maxon 218). The ladder is linear (x1.91 at the last doubling). Against the row above it reads +216 allocations at rung 0 to +4,618 at rung 5 (under 0.004%) and fewer bytes, read the same before and after the final review rounds. There is no same-commit A/B against a control built from the parent, so that delta may also carry commits that landed without a row. | 1,181,111,392 | 1,697,369,344 | 2,730,781,056 | 4,809,311,856 | 9,033,854,272 | 17,527,886,848 |
| 2026-11-17 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | 612bfe9923953f80 | #239: a type parameter meets a region bound only from its owner's where clause, judged once where written. Against a compiler built from the parent (832a0f0), checkDeclarations reads 411 / 437 / 489 / 611 / 819 / 1,253 allocations over at the six rungs (the per-site written-instance pre-pass and mention memo, linear), lowerMaxonToStd 32 over at every rung; no other phase moves with the rung. The corpus declares no region bound. | 1,181,153,536 | 1,697,412,704 | 2,730,826,848 | 4,809,383,200 | 9,033,935,344 | 17,528,028,032 |
| 2026-11-18 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | 449092bf87edde5b | #222: every written `Base with Args`, a nested inline one included, is one instantiation site; the region-bound walks are deleted. Against a compiler built from the parent (fc4055e5b2), checkDeclarations reads 2,475 / 2,583 / 2,783 / 3,209 / 4,009 / 5,635 allocations under at the six rungs (the deleted written-instance walk), signatures 85 / 109 / 157 / 253 / 445 / 829 over (a site filed per nested header, linear), lowerMaxonToStd at most 14 over; no other phase moves with the rung. The corpus declares no region bound. | 1,184,203,280 | 1,700,449,264 | 2,734,665,968 | 4,814,767,584 | 9,042,515,472 | 17,542,912,848 |
| 2026-11-18 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | b38418c2d6197f8d | #235 H1: the hold of a lending match follows the value. Against a compiler built from the parent (5426e80ac), parse reads 24,102 / 44,731 / 85,870 / 168,005 / 332,155 / 660,328 allocations over at the six rungs (x2 per rung, about +2.2%; the standings, the root walk and the live-name index), signatures 64,134 to 177,408 over, lint:checkUnusedUnexported 462 to 3,717 over; load, merge, insertRangeChecks and loadRuntime read a constant offset from the two compilers' placement (the parent ran from temp/); CPU does not move. The corpus has no lending match on a non-value payload. | 1,190,002,160 | 1,707,612,224 | 2,744,547,872 | 4,830,066,928 | 9,068,661,056 | 17,590,813,664 |
<!-- scale-history:bytes -->

## CPU

**CPU ticks consumed by the compiling thread, per rung.** Added 2026-07-25. This is the only column
here that can see a cost which **allocates nothing** — the class of defect the two tables above are
structurally blind to, and the class that every time-only quadratic in `maxon-bin/PLAN.md` belongs
to (`requireInterfaceForParse` was measured with allocations *identical to the digit*, 1,417,523 both
ways, against a +24.15 ms parse delta).

**It is not wall time, and the distinction is the whole reason it can be here.** Wall time counts
every other process on the box; this counts only the thread doing the compiling, so preemption is
invisible to it. A run whose parse phase reads ×5.03 then ×1.78 on a doubling ladder — which happened
— was measuring the machine.

> ### ⚠ HOW TO READ THIS TABLE, AND IT IS NOT LIKE THE OTHER TWO
>
> **Allocations and bytes are exact: any movement is real. This column has a noise band, and a
> movement inside it is NOT a datapoint.**
>
> **The band, as measured rather than assumed** (three idle runs of `--rungs=3 --repeat=3`, plus one
> against a machine loaded to every core):
>
> | | reading |
> | --- | --- |
> | phases > 50M ticks, idle | **median 1.7%, worst 6.3%** |
> | small phases (~100K ticks), idle | up to **31%** — never read a ratio off one |
> | per-rung total, idle | 6.7% / 2.5% / 0.3% (larger rungs are quieter) |
> | per-rung total, **fully loaded box** | **+49% … +52%** |
> | rung-over-rung RATIO, loaded vs idle | **×1.90/×1.98 vs ×1.86/×2.00** — essentially unchanged |
>
> ⚠ **So "it is immune to a busy machine" is FALSE, and the true statement is better.** This counter
> ignores *preemption*, not *contention*: other cores fighting for cache and SMT siblings make the
> same work take half again as many ticks. What survives is the **ratio**, because the inflation is
> uniform — which is exactly the number the doubling ladder is read for. Trend ratios; treat absolutes
> as a fact about one machine on one day.
>
> Against a claimed few-percent constant-factor win this column is worth nothing — use the allocation
> columns, which are exact. **Memory was bit-identical across all four runs, including the loaded
> one**, which is both the reason those columns are trusted and a live check that the compiler is
> deterministic (`--repeat` asserts it on every run).
>
> **The unit is platform-defined** — TSC ticks on Windows, nanoseconds on POSIX — and there is no
> honest conversion between them (`QueryPerformanceFrequency` is the performance counter's rate, not
> the TSC's). **So compare RATIOS between rungs, which are unit-free, and absolutes only against rows
> measured on the same platform.**

| date | minted at | corpus | tree | change | rung 0 | rung 1 | rung 2 | rung 3 | rung 4 | rung 5 |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2026-09-10 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | OpVariantFacts sized to the whole TargetOp union at creation: one memo lives per regalloc worker, and which functions a worker gets is timing-dependent, so its lazy growth made regalloc memory differ between two compiles of one rung and every ladder since the pool landed read BROKEN RUN. Now identical across repeats. The module-level memo only refuseForRegisterPressure read is gone, and dead allocateOnThisThread/allocateFunction removed. First readable ladder after 6c6ac5c82d (spawn-aware stdlib reachability; this corpus spawns no service, so that change reads 0 here). Allocation totals scale with the host's processor count (one regalloc worker per processor): compare rows from same-core-count hosts only. | 2,225,010,200 | 3,157,755,920 | 5,287,627,420 | 9,733,381,180 | 19,226,164,980 | 38,825,518,080 |
| 2026-09-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | unswitchInvariantGuards (the new Std loop-versioning pass after LICM) made LINEAR in loop count. Its first cut walked the FUNCTION per admitted loop three times over: the exit-phi substitution rebuilt every op of every block per loop, and two function-sized columns (the hoist numbering's canonical map, the clone's value/block substitution columns) were built per loop - x3.70 x3.84 x3.91 allocations across 50/100/200/400 versionable loops in ONE function on tests/ladders/genunswitch.sh, and +400,000 allocations for +4,000 pad ops at a fixed 100 loops. Now an escaping value's reads come off a per-function use index (op sites and edge sites, two CSRs built once), one identity column pair per function is restored after each rewrite in O(what it mapped), and the canonical map is a stamped per-loop map: x2.01 x1.97 x2.00, and flat under pad. THE CORPUS IS BLIND TO THE PASS: no rung holds an element store inside a loop, so it versions 0 loops at rung 0 and rung 5 alike (identical refusal tally, the runtime's own loops). This row's phase:unswitchInvariantGuards moves only by the per-function gather on that constant set of functions: +228 allocations and +29,480 bytes, the same at every rung (the second CSR and the two site columns per gathered function, less the liveOpIndices walk a second nextFreeValueId used to pay). | 2,529,361,216 | 3,593,149,487 | 6,119,176,635 | 11,149,241,386 | 22,121,325,078 | 43,933,707,044 |
| 2026-09-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | refineVersionedRanges (the second refineValueRanges run, after unswitchInvariantGuards) is SCOPED to the functions that pass rewrote: unswitchInvariantGuards answers a per-function column (RewrittenFunctions) that the pipeline hands the second run as its RangeRunScope, so a function versioning left alone - the shape the first run already read - pays nothing. Before, the second run rebuilt the dominator tree, stamps, shape reader and eight value columns for every function holding a word compare: 19,442 / 23,011 / 29,822 / 42,946 / 68,740 / 119,705 allocations (x1.74) and 3.8M to 122M bytes, CPU 45M to 1.2G ticks; now 46 allocations and 2,212 bytes at every rung (the scratch record and its empty columns). The corpus versions 0 loops so the phase visits 0 functions here; on the self-compile it visits 61 of 12,692 and decides the same 44 compares in the same 23 functions as the unscoped run, and 13 hand probes (N straight-line checked accesses at N = 100..800, N versionable loops at 50..400 from tests/ladders/genunswitch.sh, and a for-i-in-0-upto-a.count() twin with 0/2000/4000 pad calls before the loops) emit byte-identical executables before and after. Costs of the contract: the first run pays +1 allocation per module for the scope union, unswitchInvariantGuards +4 allocations and one byte per function for the column. unswitchInvariantGuards also reads the preheader BACKWARDS in preheaderLoadOf (one scan that stops at the nearest load of the field or the first header write, where it was two full scans per hoisted load): the same answer on every probe, and the iterator each withIterator() scan allocated is gone - about 20 allocations per versioned loop on the probes (cl-50 unswitchInvariantGuards 35,739 to 34,731, us-100 76,250 to 74,638), invisible on this corpus, which versions 0 loops. Both runs were already LINEAR before this row - first run x1.81 allocations and x2.09 bytes here, second run x1.74 and x2.09 - and on the acc probes the first run bytes grow x2.07 / x2.28 / x2.15 / x1.96 / x2.16 across 100..3200 accesses on a HEAD control binary as well, the alternating ratio being capacity rounding shared with threadConstantBranches and CSE rather than a term of this change. | 2,533,282,593 | 3,614,129,889 | 6,295,155,499 | 10,960,330,175 | 21,972,866,899 | 43,869,224,812 |
| 2026-09-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Cold-call spilling (round 6): a call in a cold block (BlockHeat.cold — an inlined access's slow arm, a range check's panic, an otherwise-panic handler) no longer confines the values live across it; the colorer plans a save/reload bracket per caller-saved register held across it (ColdCallBracketPlan) and the rewrite splices storeSlotReg/loadRegSlot around the call. The optimize pass then removed two heap boxes from the rewrite's per-op path: ColdCallBracketPlan.takeAt answered a payload-bearing union (ColdCallBracketLookup.none, boxed once per body op) and ReuseCopyPlan.at answered ReuseCopyLookup.none the same way — both answer a bool now (a probe shows Lookup.none calling __mm_alloc exactly as the payload case does) — and the plan's per-register slot tables are sized on a pass's first mint instead of at beginPass. regalloc:rewrite vs the last row: 107,668 to 86,607 allocations at rung 0 and 2,447,890 to 1,973,144 at rung 5, x1.97 unchanged; the ladder taken before the union removal read 135,089 / 3,061,519, so the bracket ops themselves cost about 3,180 allocations at rung 0 and the remainder was the box. regalloc:liveness +66 at every rung is the isCall column of OpVariantFacts, grown per learned variant and not per op; regalloc:coloring +10 to +30 (+4 per rung) is the same column grown where a variant is first learned inside the coloring probe; regalloc:ssaDestruction -40 / -80 / ... / -1280 (halving downward, so per guarded site) is fewer phi-edge moves once the corpus's checked accesses keep their values in caller-saved registers across the cold call; phase:regalloc carries about +1,880 allocations at rung 0 outside every sub-phase probe, ColdCallBracketPlan.create() per function beside ReuseCopyPlan.create(). fannkuch-redux compiles to byte-identical IR and exe with and without the union removal: 49 bracketed cold calls, 230 saves and 230 reloads, every one in an __im_slow arm, six registers the mode. | 2,548,189,260 | 3,617,481,151 | 6,109,423,817 | 11,533,955,880 | 22,179,006,134 | 44,769,649,410 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Cold-block sinking (round 7): BranchCleanup transform 5 lays every cold block after the function's last hot block (a stable partition of func.blockRefs by IrBlock.heat, a no-terminator block glued to its physical successor as one unit) between the unreachable-block drop and the fall-through elision, so the existing conditional inversion turns each guard into a fall-through. phase:branchCleanup vs a control compiler built from d4ed2166: +866 / +934 / +1048 / +1246 / +1599 / +2269 allocations per rung (two BlockRefArrays per function plus their growth), x1.9 per doubling on both; bytes x2.07-2.08 on both; the CPU column at the top rung sits inside the control's own run-to-run spread. fannkuch-redux n=11 2,735 -> 2,521 ms, self-compile 40,589 -> 36,680 ms, census byte-identical. | 2,396,985,492 | 3,588,324,482 | 6,232,911,427 | 11,019,423,313 | 21,262,856,489 | 41,719,324,512 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L5 (one netpoller, untimed idle parks, wakeNetPoller, microsecond sysmon): adds the osNetpoll Std op, whose arms in every pass are O(1) and grouped with osHostSample. The drop from the previous row is the fannkuch optimizer rounds landed upstream in between (cold-block sinking, cold-call spilling, value-range, unswitching), not this change. A green-thread record reclaimed on another machine can still race the next spawn, so one 376-byte allocation can differ between repeats at the top rung (seen once in two runs); the fix is its own commit. | 2,107,659,740 | 2,969,977,780 | 5,082,894,440 | 9,637,913,780 | 20,992,887,200 | 43,286,752,280 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Loop rotation by layout (fannkuch round 8): BranchCleanup transform 6 lays a natural loop's header chain after its physically last hot jmp latch, admitted only where the iteration loses one instruction (a jcc into the body becomes the taken back branch, or the exit block sits right after the latch so the inversion fires); NaturalLoops buckets back edges per header once and the membership worklist is shared, so a loop's collection is O(its own back edges) for all five callers; rotation runs only for functions whose pre-drop topology shows a loop. phase:branchCleanup control (a compiler built by the slot from the c7e0ed04 sources): 31,200 / 44,714 / 71,571 / 125,014 / 231,642 / 444,571 allocations per rung, bytes x2.08 and CPU x2.03 per doubling; the experiment's extra allocations are the second topology build and the rotation tables per looped function. phase:loopInvariantCodeMotion control 52,803 allocations and 31.46 MB at rung 5, bytes x2.28: the bucketed seed trades allocations (one bucket graph per looped function) for bytes. phase:unswitchInvariantGuards is flat at ~3.1k allocations on both (the corpus expresses no versionable loop). | 2,297,563,941 | 3,467,609,111 | 5,942,387,775 | 10,617,092,189 | 20,649,625,196 | 39,949,434,852 |
| 2026-09-11 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Green-thread records come from their own osAllocPages arena, invisible to the raw columns like stacks, and Go's per-processor gfput/gfget lists are restored: a spawn that found the free list empty cut a record from the COUNTED slab, and whether it was empty depended on thread timing (a reply cell reclaimed on another machine racing the next spawn), so one 376-byte allocation could differ between two compiles of a rung. Three consecutive runs identical at every rung. Also includes the upstream fannkuch round 8 (loop rotation) since the last row. | 2,102,350,000 | 2,997,400,860 | 5,069,801,160 | 9,454,741,240 | 18,273,441,140 | 36,376,943,240 |
| 2026-09-11 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | foldEstablishedGuards (fannkuch round 9): a new Std pass after unswitchInvariantGuards that folds an inlined element access's shape guard, or a constant-index bound guard, whose predicate an earlier guard chain or a successful __managed_set already proved for that record (a forward dataflow per function keyed by record value, cleared by every call the runtime does not describe and every store that is not a bounded element store). Its cost is this row's only new term; the corpus versions no loop and its arrays are pushed between accesses, so few guards fold here. The FIRST implementation held the in-state as two dense blocks x records columns and walked every record per block per round and per clearing call: phase:foldEstablishedGuards bytes 661K / 1.19M / 2.66M / 6.78M / 19.5M / 62.3M (x1.80 x2.23 x2.54 x2.87 x3.20) and CPU x2.2 to x3.7 per doubling. The state is now one arena of per-block RUNS of live (record, facts) entries, written once on a block's first arrival and only narrowed after, so a block costs its live facts rather than every record; the working row is dense per record slot with a live list, so a clear and a load are O(live). The folds are unchanged (the established-guards fragments are byte-identical across the rewrite). phase:unswitchInvariantGuards on the same run is the control for the shared prefilter, tree and reader work. | 2,331,926,180 | 3,454,345,707 | 5,946,116,902 | 10,618,177,472 | 20,378,766,384 | 40,244,551,356 |
| 2026-09-11 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | sweepEstablishedRegisters forbids a def the registers physically LIVE AFTER it (read by name or implicitly by a later op of the block before any op writes them), not only the registers written by name before it: a call writes its result through its clobber mask, and the x64 osPipeCreate lowering stores that result from RAX by name several ops later, so a spill reload defined in that gap could be coloured into RAX (found by fannkuch round 10's self-compile, whose declined victim re-ranking placed such a reload). The cost is one backward O(ops) pass per block into a per-sweep physLiveAfter scratch column grown to the block's op count; the allocation delta against the previous row is +1.6K .. +7.8K allocs and +0.2 .. +2.2 MB over the six rungs, growing under x1.7 per doubling. The fannkuch round-10 spill-weight tournament itself was measured at 0.0% and declined; nothing of it is in this row. | 2,306,271,085 | 3,469,712,958 | 5,822,192,044 | 10,607,195,754 | 20,253,485,420 | 40,137,271,972 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Called-once inlining, optimization pass (rung-5 CPU ticks, control = 2026-09-10 ladder, impl = the change before this pass). (1) The Std CFG gives a Terminator.dead block no physical fall-through successor any more (buildStdSuccessorGraph, dropUnreachableBlocks): an exhaustive match's matchdead miss target fell through into the dispatch test behind it, NaturalLoops read that as a back edge, and the phantom loop's member set spanned the function — main held 1,047 loops of which 341 were phantom, 10.4M member visits in one LICM pass; loopInvariantCodeMotion 2.58e9 (x3.48) -> 2.9e8 (x2.01), unswitchInvariantGuards 3.83e9 (x3.13) -> 8.1e8 (x1.96). (2) A called-once splice empties the callee's block list, so no pass between inlineLeaves and eliminateDeadFunctions walks a moved body twice: pruneDeadBlockArgs 2.07e9 -> 1.10e9, elimTrivialBlockArgs 1.33e9 -> 0.95e9, foldConstants 8.5e8 -> 4.9e8, commonSubexpressionElimination 1.69e9 -> 1.06e9, refineValueRanges 3.47e9 -> 2.33e9. (3) The splitter's ReachCache is generation-stamped (no rows x numBlocks clear and no rowOf refill per peak) and its walk never expands a block whose outermost loop header lies past the peak — a use before the peak is reachable only through a loop holding it: regalloc:splitting 1.09e11 (x3.41) -> 2.3e10 (x2.35), the rung-5 compile 55.6 s -> 26.3 s wall. (4) inlineLeaves computes a caller's liveness, loops and per-site live-across lists once per caller rather than once per (caller, wave); main was a caller in several waves: inlineLeaves 7.06e9 -> 3.43e9 (x2.04), allocations 7.35M -> 4.22M. (5) foldConstants + foldConstOperands re-run after the post-refineValueRanges cleanup, for the phis folded onto one const: +2.9e8 / +5.4e8 ticks and +494K allocations at rung 5, emitted code 3,256,312 -> 3,243,512 bytes. Measured and left: refineValueRanges 2.33e9 against 1.33e9 control, linear — main takes the 8+2 round cap the depth-64 nest needs over the whole program where 279 functions converge in 2; regalloc:liveness 6.8e9 at x2.81 with bytes linear — bitsetCollectRow walks wordsPerRow words per clobber op, O(calls x values/64), stated in RegBits.maxon. | 2,566,421,274 | 3,953,857,870 | 6,823,887,955 | 12,585,564,406 | 24,531,045,711 | 48,385,343,899 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | inlineLeaves constant cut, decisions unchanged (same-program .ir 0-line diff and .exe byte-identical under the pre-change compiler, inliner and unswitcher log lines identical): (1) the called-once splicer no longer walks every caller per wave: the census records each called-once site's block/op coordinates, CallerSiteFacts keeps them plus the caller's fresh-id minter across waves, and a wave splices straight from the site table, re-coordinating the sites it leaves behind a split; (2) StdLiveness is a reusable workspace (per-block live-in lists became one CSR, defs and uses from one walk), its succ/pred graphs shared with FunctionLoops and NaturalLoops; (3) the pressure gate reads a callee body only when the answer turns on it: over budget before the body refuses, a body whose value count cannot reach the budget admits, a one-block body is 0; (4) rawValue on StdOp is a compare chain over ~95 variants and was read twice per copied op and once per scanned op: StdOpMetaMemo answers from a per-variant column; (5) scanLeafBody asks the shape rules in its own early-exiting walk, buildValueColumn's re-walk is a block-count tripwire, a callee that was a caller takes its bound from its minter; (6) StdOpCloner.clone builds a copied op in ONE construction (cloneStdOp, expression-form match: a tail-slot Array bound in a statement-form large match corrupts the scrutinee's decref) and checks the def half against stdOpDefinedValue once per variant; (7) stdFunctionReferenceOf fills a caller-owned record (kind + resolved index) instead of boxing a union per op of the program, for DFE and the census alike (a by-ref out parameter was tried first and corrupted function names: nil name in FunctionNameIndex.build). Self-compile: inlineLeaves 1,420 ms / 4.52e9 ticks / 6.38M allocs -> 899 ms / 2.86e9 / 3.50M; deadFunctions 197 ms / 1.14M allocs -> 165 ms / 62.7K; unswitchInvariantGuards 233 -> 251 ms (noise band; allocations 304,024 -> 303,205). CONTROL = the pre-change compiler on this corpus (temp/inl-before.exe, temp/inl-scale-ctl.log): phase:inlineLeaves rung 5 allocations 4,836,047, bytes 496,577,044, CPU 3.88e9 (x2.08); whole compile rung 5 allocations 78,748,537. | 2,743,855,678 | 4,121,542,950 | 7,277,205,263 | 13,245,317,992 | 25,360,751,524 | 50,067,655,751 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Per-function Std passes on a worker pool (StdPassPool): the twelve perFunction passes from pruneDeadBlockArgs through the block-arg cleanup after refineVersionedRanges run FUNCTION-MAJOR on min(processors, functions) service workers as one stdFanOut pipeline pass. Each function crosses once as a single-function StdModule (StdUnit: every op re-minted through StdOpCloner with owned payloads, blocks with fresh phi arrays, spans sliced per op) and comes home once (ops into the function own slots then the tail via IrModule.placeOp, blocks back by id); the pass bodies are unchanged and take a PassLog sink and DerivedOrigins instead of the logger and Project; per-step tallies and PoolPhaseCosts come home per worker and are folded in index order, logs replayed pass-major, so --log=ir:trace is byte-identical to a serial run and the exe and .ir are byte-identical to the pre-change compiler at 1 and at 16 processors. CONTROL = the pre-change slot binary on the same sources (temp/fan-before.exe, temp/fan-final-old-metrics.tsv): self-compile 41,492 -> 38,702 ms wall; the twelve rows 3,191 ms serial -> 4,778 ms summed over 16 workers inside a 1,401 ms stdFanOut driver wall whose main-thread CPU (extract + splice) is what bounds the pool. Allocations +334,723 at rung 0 / +3,964,610 at rung 5 (x1.93 per doubling for phase:stdFanOut, every pass row x1.9-2.0 above 100k): the unit copy of every op and block, the identity substitution columns, the compactOps forwarding arrays on the worker, and one PhaseProbe record per step per function on the worker, which is why phase:refineVersionedRanges reads ~1 allocation per function where it read 46 flat; phase:strengthReduceDivision +13.5k on the self-compile is the same probe. Worker CPU ticks summed exceed the serial figure (SMT contention); read ratios. | 2,351,453,504 | 3,450,794,585 | 5,805,390,609 | 10,391,184,499 | 19,702,622,488 | 38,913,382,710 |
| 2026-09-12 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | stdFanOut driver trimmed after the fan-out landed (optimize pass over the StdPassPool change; CONTROL = the row above, same sources, temp/fan-scale-3.log). (1) StdUnit.extract deep-clones each op and block (StdOp.clone / IrBlock.clone) instead of re-minting through StdOpCloner: the cloner needs a value column sized by nextFreeValueId, a second full match walk over every op of the function before the first copy, plus two identity columns and a StdDefinedValues per function — all gone; the unit's blockSourceInfo stays empty (no fanned-out pass reads it; BlockSourceInfo.empty() was a record and an array per block). (2) The splice refills one SpliceScratch per drain (IrModule.prepareSplice: live op slots + BlockId->BlockRef column) and the function's own blockRefs in place, where it allocated liveOpIndices, blockRefsById and a fresh blockRefs per function; RegAllocUnit's splice takes the same scratch. (3) PhaseProbe reopens (reopenCounters) and closes into a PoolPhaseCosts-owned PhaseDelta (elapsedInto), so a worker's per-step bracket allocates nothing: phase:refineVersionedRanges returns to flat (169 at every rung — 46 serial plus one RangeScratch growth per worker) and phase:foldEstablishedGuards to x1.02, both of which had read one allocation per function from the probe record minted inside its own bracket. (4) The cloner reverts to splice-only arms (the unit no longer reaches it); ClonePayloads.owned stays for the unswitcher's loop copies made on a worker. Self-compile (--metrics, same sources): stdFanOut driver 1,400.7 -> 1,288.9 ms wall, its allocations 15,545,303 -> 14,199,501; total 252,984,763 -> 251,200,493 allocations; exe and .ir byte-identical to the pre-change compiler. Measured on a pool of ONE (MAXON_MAX_PROCS=1) the twelve pass rows sum to 3,216 ms against 3,191 ms serial, so the 4,778 ms summed over sixteen workers is SMT/memory contention, not work; the driver's remaining main-thread constant is the op deep-clone and the old ops' frees at the splice, with ~12 allocations per unit module from IrModule.create's GtTraceTags.none() default and ~14 from IrFunction.createFromStd's placeholders left as fixed per-function overhead. | 2,321,039,184 | 3,451,985,847 | 5,835,425,436 | 10,286,377,673 | 19,794,634,130 | 38,695,595,530 |
| 2026-09-12 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L10 (poll descriptors, non-blocking POSIX sockets, connect/recv/send parking on the netpoller): this change costs a FLAT +1,351 allocations at every rung, and the whole of it is stdlib/TcpClient.maxon growing by a NetworkError case, two public deadline methods and two timedOut guards — every compile parses the whole stdlib whether or not the program mentions it, so a hello-world pays +982 and a corpus rung pays +1,351, both flat. The compiler-side half measures EXACTLY ZERO in every phase: the new osSocketError Std op, the ~2,400 lines of netpoll/socket/GT runtime emitters, the SyscallClass move and the lowerings. Proved by a hybrid tree — the new compiler binary over the HEAD stdlib — compiling a hello-world under --metrics: D-A is 0 in every phase and B-D is the whole delta. A/B/C/E built by one builder at paths of equal length in one session (temp/ab-{A,B,C,E}), B byte-identical to the slot. The remainder of the delta against the previous row is NOT this change: A-E is 0 at every rung, so every commit since 89f3e076bd costs nothing, and the growing part (+821 at rung 0 to +18,361 at rung 5, doubling with the rung) is 89f3e076bd's own — the per-site splicingWouldWidenTheSafePoint gate in InlineLeaves, which calls isRuntimeFunction on both callee and caller per site at ~2.5 allocations per question, with inliner decisions byte-identical (--log=ir:debug logs identical but for the new refusal counter). phase:inlineLeaves runs x1.98 per doubling before and after and the whole term is 0.024% of a compile, so it is a constant factor and not a bend; the structural fix, when it is worth taking, is that the caller half is invariant across every site a splicer visits and the callee half belongs beside the per-callee verdict column. Emitted-runtime structures are the instrument's blind spot here (the corpus has no sockets): the fd-indexed poll-descriptor table is O(1) per operation and amortised O(1) per open with nothing scanning it, and emitGtTimerStoreRemove stays an O(n) cancel scan now correctly keyed on (gt, tag) — fine at four concurrent waits, but __np_pd_ready_one calls it on every readiness wake including threads that armed no deadline, which is O(N^2) per N events at server-shaped N and is filed as debt. | 2,838,129,940 | 4,359,302,620 | 7,401,058,220 | 14,715,034,880 | 25,813,812,300 | 52,793,571,380 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Instruction selection joins the register allocator's worker pool (BackendPool): ONE backend unit per function. The Std unit (extractUnitModule) crosses to a worker, which runs the isel (StdToX64Lowering / StdToArm64Lowering.lowerUnit over a single-function module), splitCriticalEdges and allocateFunctionCore on the resulting Target module, and replies with that module; the main Target module is ASSEMBLED from replies by appending (spliceBackendUnit), and the .rdata registrations every isel makes (float islands, jump tables, abort blobs) travel home as requests the driver performs in FUNCTION-INDEX order and patches into the ops (RdataRequests) so every label and offset is the serial walk's. RegAllocUnit's round trip is deleted: no re-mint of every op and operand on the way out (soleTargetOp/soleVReg), no rebuilt private module, no harvest arrays � which is where the allocation column drops, -108,279 at rung 0 to -2,597,998 (-3.4%) at rung 5, growing per rung. isel is now a (pool) row measured per unit on the workers (x1.96 allocs per rung, linear) and a breakdown of regalloc; regalloc:criticalEdges moved onto the workers likewise. Coloring re-mints physical operand boxes (colorVRegWith), a small per-op cost inside the same drop. The callee ABI is a name-sorted table bisected on the worker (a Map hashes through a witness slot, E3143) and the census/ordered-block maps became dense columns for the same reason. Emitted code byte-identical to the pre-change compiler on x64 (default and MAXON_MAX_PROCS=1, .exe and .ir) and arm64-macos; tests/parallel-compile 8/8 with the new rdata-order case (sabotage-proved: registering in arrival order turns it red). | 2,337,133,552 | 4,648,269,236 | 6,310,187,300 | 10,408,164,679 | 19,273,646,539 | 37,747,786,983 |
| 2026-09-12 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Backend pool trimmed after the isel joined it (optimize pass over the BackendPool change; CONTROL = the row above, same sources, temp/bf-scale-2.log). (1) CalleeAbiTable is hashed columns, not a name-sorted array bisected per call op: the isel asks the callee ABI three to four times per call op (outgoing-arg bytes, the argument moves, the class column), and a bisection over 8.5K names walks the shared prefix of thirteen of them per ask - MEASURED at 251 of the isel's ~840 samples in a pool-of-one (MAXON_MAX_PROCS=1) sample profile of the self-compile (compareBytesOrdinally + entryFor). One Array.hash probe over the callee's bytes with linear probing (a Map is refused on the worker path, E3143) reads 85 samples; the names are one flat ByteArray plus a starts column, so a worker's copy is five array clones instead of two allocations per callee per worker, and the comparator-closure sort is gone. (2) lowerUnit starts on the empty TargetModule and RdataRequestLog the previous unit's hand-over left behind, so IrModule.create (7 allocations) and the log (2) are minted once per unit, not twice. (3) The rdata fold returns before minting a label map for a function that logged no request, which is nearly every one (731 jump tables and 88 float islands across 8.5K functions). Self-compile (--metrics, same sources): pool-of-one isel 1,289.5 -> 1,012.9 ms (the serial isel before the pool was 1,207.6), its allocations 7,548,016 -> 7,252,332; 12-worker isel sum 3,379.2 -> 2,634.8 ms; regalloc row allocations 144,382,259 -> 143,740,374 (the table's per-worker copies and its sort); total 253,163,221 -> 252,587,013; exe and .ir byte-identical to the pre-change compiler. The 12-worker isel sum still sits ~1,600 ms above the pool-of-one figure with identical allocation and byte counts at 1 and 12 processors, so that excess is SMT/memory contention and not work: 7.25M isel allocations, one box per Target op, through one allocator. phase:isel allocations -5,504 at rung 0 to -22,909 at rung 5, x1.96 per doubling unchanged. | 2,273,556,585 | 3,292,599,720 | 5,678,701,077 | 9,926,775,506 | 18,840,442,612 | 37,021,080,737 |
| 2026-09-13 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | runtime/ source tier: a second library root read on every compile, plus a per-path provenance memo (QueryDatabase.fileProvenance). The tier's own per-file provenance probe resolves the path and the project root against the working directory and tests containment, at ~100+ allocations a question asked 2-3 times per file per compile; memoizing it takes the tier from +29,732..+49,038 to -24,194..-40,048 allocations against the pre-change compiler across rungs 0-3, emitted code byte-identical. The prior 'about four String allocations per question' figure in StdlibSource.maxon was measured wrong and is corrected at its six citations. | 2,275,620,806 | 3,307,078,330 | 5,518,802,970 | 9,800,624,536 | 18,881,844,087 | 37,050,014,876 |
| 2026-09-13 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Clock family moved from Std-IR builders to runtime/Clock.maxon source (__clock_now_unix_s, __uptime_ms); runtime functions are no longer classified LibraryFacts.unreachable so their bodies lower. Emitted code is byte-identical to the builder's. The sourced body needed a visibility admit-list in SemanticCheck.calleeVisibleFrom, whose first conjunct isCompilerInternalCallee is NOT allocation-free -- it routes through isBuiltinConformanceImplName -> splitQualifiedName at ~23 allocations a call, measured 22.3/23.2/23.8 across rungs 0-2. Asking the ordinary visibility rule FIRST (an admit-list only turns a refusal into an admission, so the orders are equivalent) recovers -23,426/-41,633/-77,961/-150,705 allocations at rungs 0-3. | 2,384,677,133 | 3,484,603,611 | 5,725,653,170 | 10,120,317,112 | 19,405,298,873 | 37,806,784,353 |
| 2026-09-13 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L11 (children and POSIX subprocess pipes join the netpoller; the 64-slot process store and park kind 2 retired): this change measures ZERO in the compiler at every rung. MEASURED against a control, not inferred: the pre-change compiler was built from HEAD sources by the L11 binary, and BOTH were run from the SAME slot path in one session (temp/l11/scale-control.log, temp/l11/scale-change.log), which is the remedy this instrument's own `minted at` note prescribes for the path-length term. Allocation delta change-minus-control by rung: -8, -5, +40, -34, -79, +14 — alternating sign, no growth with the rung, magnitude at most 79 against 4.5M at rung 0 and 77.4M at rung 5. Bytes are 0.0015% LOWER (379,696,912 vs 379,703,052 at rung 0; 8,536,951,094 vs 8,537,079,258 at rung 5), consistent with StdOp.osWaitHandles and its ~80 exhaustive-match arms being deleted across every backend. ⇒ THE GROWING TERM AGAINST THE PREVIOUS ROW IS NOT THIS CHANGE'S: the control reads the same deltas against that row (+10,492 at rung 0 rising to +27,902 at rung 5) as this tree does (+10,488 to +27,924), so the whole of it belongs to the commits landed between that row and HEAD. A reader diffing this row against its predecessor without a control would have attributed it here. Emitted-runtime structures are the instrument's blind spot (the corpus spawns no children and reads no pipes), so what follows is structural and is gated by cases rather than measured here. THE ONE REAL SCALING DEFECT THIS RUNG FOUND AND FIXED is the O(n) timer cancel scan the L10 row filed as debt: emitGtTimerStoreRemove walks the whole live timer heap under __sched_lock, and this change routed two new high-frequency streams through it — every child exit, and every pipe-read readiness, which fires once per chunk boundary of every streamed child output — NEITHER of which ever arms a deadline, so every one of those scans was a search that could only fail (T sleepers streaming M chunks from C children paid O(T*(M+C))). The cancel side now branches on the same "deadline != 0" word the arm side branches on, at all four sites (__np_pd_ready_one's wake, __np_pd_drop's single and group arms, and __np_pd_deadline's re-arm, which had the same defect); a wait that armed nothing costs 0 steps. A NOTE IS NOT A GATE AND THAT IS THE LESSON HERE — L10 recorded this scan as debt in a plan file and the note protected nothing while this rung multiplied its traffic a thousandfold, so the property now has a witness (__Builtins.schedTimerScanStepCount, counting entries INSPECTED rather than cancels attempted, so a guarded call reads 0 where a call count reads the same either way) and a case that reads it with a positive control. What remains filed as debt is the residual O(n) for a cancel that really does have an entry to find; the fix is Go's, storing the heap position back into its owner. The other new runtime structures are bounded by construction: the Windows child-key allocator is a free list threaded through the pd records (O(1) alloc and release, sized by PEAK concurrent children rather than cumulative), and the multi-source park group is capped at 3 members by its fixed scratch, so its walk is bounded by the group and not by anything global. | 2,361,904,820 | 3,374,786,460 | 5,522,122,380 | 9,733,011,060 | 20,929,824,680 | 44,273,604,680 |
| 2026-09-13 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L12 (x64-windows IO folded onto the ONE scheduler netpoll port; overlapped sockets; a pre-existing exit-drain defect fixed): this change measures ZERO in the compiler at every rung. MEASURED AGAINST A CONTROL, NOT INFERRED: the pre-change compiler was built from HEAD sources in this same session and BOTH were run from the SAME slot path (temp/l12-scale-control.log, temp/l12-scale-change.log), which is the remedy this instrument's own note prescribes for the path-length term. Allocation delta change-minus-control by rung: +11, -68, -76, -1, -71, -18 � alternating sign, no growth with the rung, magnitude at most 76 against 4.6M at rung 0 and 77.4M at rung 5. Growth ratios are identical to the control at every rung (x1.50 x1.67 x1.80 x1.89 x1.94). Bytes are 0.017% higher at rung 0 and 0.0015% at rung 5, consistent with one new op (StdOp.osSocketOverlapped) and the socket emitters entering, against StdOp.osIocpCreate and its ~52 exhaustive-match arms leaving. => THE GROWING TERM AGAINST THE PREVIOUS ROW IS NOT THIS CHANGE'S, FOR THE SECOND ROW RUNNING: the control carries essentially the whole of the +71,477 at rung 0, so it belongs to commits landed between that row and HEAD. L11's row warned about exactly this and the warning earned its keep � a reader diffing this row against its predecessor without a control would have attributed it here twice over. Emitted-runtime structures are this instrument's blind spot (the corpus opens no socket and reads no pipe), so what follows is structural and is gated by cases rather than measured here. THE CHANGE IS A NET SCALABILITY WIN AND THE HEADLINE IS DELETION: two UNBOUNDED SPINS are gone � the dropped reader's busy-wait on ioParked == IoParkedDrainDone, and the PAUSE loop in the hand-assembled completion thread � each replaced by a park on the poller, along with the whole second completion port and the OS thread draining it. New structures are bounded by construction: the pd table is INDEXED AND NEVER ITERATED (three readers of the capacity word, all bounds or grow tests), so the parity split that now keys a descriptor at 2*fd costs SLOTS AND NO TIME � memory 2^ceil(log2(2*handle))*8 bytes, bounded by peak handle count because Windows hands out the lowest free handle index; and __np_op_open/__np_op_close per operation is O(1) with no allocation in steady state, since key recycling returns the same index and the record is already carved. WHAT IS FILED AS DEBT: a __mm_alloc/__mm_free pair per socket send and recv for the 24-byte WSABUF scratch, through the FULL managed allocator rather than a slab bump � O(1), roughly 3-5% beside the WSARecv it accompanies, and the fix is to move the WSABUF into the GT struct beside the OVERLAPPED that is already there, which is a layout change next to the hand-assembled chunks and wants its own commit. | 2,476,693,320 | 3,305,116,500 | 5,264,820,200 | 10,175,570,460 | 20,641,571,880 | 36,103,144,880 |
| 2026-09-14 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | L13 (server-side TCP: bind/listen/accept/getsockname parking on the netpoller, four native lanes): this change costs a FLAT ~+4,490 allocations at EVERY rung against the L12 row (+4,520 +4,450 +4,464 +4,512 +4,516 +4,464 by rung, the instrument's own delta column), and the compiler-side half measures ESSENTIALLY ZERO. A term whose whole spread is 70 with no trend, across a corpus that grows 32x, is not a scaling term: the ~2,000 lines of new listener/netpoll emitters, the new StdOp.osSocketServe with its ~52 exhaustive-match arms, the four per-lane lowerings and the four new ws2_32 IatSlots cost nothing that scales. Growth ratios are unchanged at every rung (x1.50 x1.67 x1.80 x1.89 x1.94 allocations; x1.66 x1.82 x1.89 x1.95 x1.96 bytes). THE FLAT TERM IS PARSED STDLIB AND IT IS THIS CHANGE'S: every compile parses the whole stdlib whether or not the program mentions it, and this adds ~91 lines of it (stdlib/TcpListener.maxon at 54 lines, +16 in Builtins.maxon for __ManagedListenerError, +21 net in TcpClient.maxon). The L10 row measured the same effect at ~25 stdlib lines for +1,351, i.e. ~54 allocations per line; 91 lines predicts ~4,550 against the ~4,490 measured. ATTRIBUTED WITHOUT A CONTROL, AND THE REASON IS STRUCTURAL RATHER THAN LAZINESS. The two rows before this one both ran a control and both found the growing term belonged to other commits, so the omission is deliberate and argued: (1) the term here is FLAT, which cannot be a scaling defect; (2) neither commit landed since the L12 row (54f1ada5cf, 15ee1f41a0) touches stdlib/ or runtime/ source at all, so neither can own a parsed-source term; (3) the magnitude matches the known per-line cost. AND THE CANONICAL CONTROL IS IMPOSSIBLE FOR THIS CHANGE, WHICH IS WORTH RECORDING: building HEAD sources with the change binary -- the method both previous rows used -- fails with E4016, because the change binary installs the listener runtime and transcribes __ManagedListenerError while HEAD's stdlib declares no such enum. That refusal is the BuiltinErrorOrdinalCheck firing in the direction opposite the seed trap, and it is independent confirmation that these checks are driven by the INSTALLING RUNTIME rather than by scanning the corpus -- the property the whole error-enum design of this rung rests on. Emitted-runtime structures are this instrument's blind spot (the corpus binds no socket and accepts no connection), so what follows is structural and is gated by cases rather than measured here. THE NEW SERVER PATH ADDS NO SCAN: a listener is an ordinary poll descriptor in the same indexed, never-iterated table, accept parks on the listener's OWN record rather than on a per-accept minted source, and the Windows road reuses the existing RegisterWaitForSingleObject band -- so a second acceptor meets the one-waiter-per-direction rule in O(1) instead of stranding. bind/listen/accept/getsockname are O(1) kernel calls with no runtime-side structure behind them. WHAT IS STILL FILED AS DEBT, UNCHANGED BY THIS RUNG: the __mm_alloc/__mm_free pair per socket send and recv for the 24-byte WSABUF scratch (L12's row), and the residual O(n) timer cancel scan for a wait that really did arm a deadline (L11's row). | 2,387,079,060 | 3,290,329,940 | 5,297,111,460 | 9,356,294,260 | 17,956,573,200 | 34,674,564,140 |
| 2026-09-14 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Rung 5 of issue #1 (x64 memory-destination ALU fold; scheduler builders a constant function of RuntimeUsage). The x64 isel fuses loadIndirect -> binOp/binOpImm (add, sub, and, or, xor; qword) -> storeIndirect of one word into x64AluBaseDispReg/Imm32, emitted at the store, refused where a second reader, an intervening memory write (stdOpMayWriteMemory, now the one predicate LICM and GuardedAccessJoin also ask), a SIB address or a fused compare's flag window forbids it. MEASURED AGAINST A CONTROL (HEAD built by the slot, same slot path, interleaved, --repeat=1; temp/rung5/opt-scale-{control,defs}-7..12.log): at rung 5 isel allocations -14,473 (3,481,391 -> 3,466,918), isel bytes +26.3M (+8%), isel CPU x1.16-1.29 across rungs 0-4, total CPU x0.995-1.003, emitted code -14,880 bytes. Isel grows x1.97 per doubling in allocations and bytes, so linear. The isel CPU is the census's one extra op walk, whose largest leaf is stdOpMayWriteMemory (36 of ~30,000 samples): each StdOpMeta read is a match over every StdOp variant. Two defects in the first cut were found by this pass and fixed: memoryDestinationAluOf and memoryIndexScaleOfFactor looped over allCases, which builds an array per read (+456,504 isel allocations at rung 5), and seven per-worker columns copied per-value facts the ops already carry (+145M isel bytes); the census now reads them off the defining op through StdValueDefs, rebuilt per function. The remaining +26M is one StdValueDefs per worker, sized to the largest function it sees. Self-compile 40.5 s -> 40.7 s (two interleaved rounds each, pre-optimize tree); fixpoint byte-identical. The scheduler half is the instrument's blind spot (the corpus runs no green thread): the child-pipe and streaming bodies install in every green-thread program and DFE sweeps them, byte-identical output for five programs, and __gt_park's clock-keeping is guarded by a seeded run-time word, 0.00% on a 20,000-park loop. | 2,224,023,396 | 3,300,868,910 | 5,414,222,222 | 9,686,842,826 | 18,579,344,353 | 36,199,923,835 |
| 2026-09-15 | C:\Users\Eric\Dev\maxon\.claude\worktrees\borrow-check\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.claude\worktrees\borrow-check\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Immutable XOR mutable (storage provenance: per-SSA-value root sets, per-callee summaries as a least fixpoint with stale-only re-traces, access paths with field distinctness where the stores are visible, reachability liveness of immutable names, write-time E3078/E3019/E3159 checks): measured SAME-PATH against the upstream a582138442 binary swapped into this worktree's slot (temp/scale-base.log), because this row is minted in a worktree whose path differs from the previous rows' and a cross-path delta is unattributable. First implementation: +84,738 ... +720,728 allocations by rung (+0.93% at rung 5; parse +543k per-binding site recording plus a DeclaredEnum box per valueIsManagedHeap query on ranged aliases, stdFanOut +162k from ~30 provenance columns copied per Std function, semanticCheck +79k), all linear. Two optimize passes: valueIsBoxedUnion memoised per type name; site facts deferred into reused per-parser scratch and filed only where something can ask; one FiledProvenance box per Std function; dense rank arrays, walk-stamped store slots, scratch reuse; project.opRanges.get no longer called for every op of every function in checkCalls (+583k at rung 5 after the write-time checks landed); indexDefinitions writes definition/hop columns directly instead of two boxes per op; three superlinear scans removed (per-door probing of every binding, per-var-site scan of all write targets, O(D^2) E3077 withdrawal). Residual products bounded by ONE function's size (writes x bindings x reads x (arms+loops) in rootReadAfter; bindings per write in liveLetSharingARecord/liveBorrowerOf; per-query function scans in collectFieldStores and rootPutIntoSlotBefore) cannot move on this corpus, which grows function count not function size; unmeasured here. | 2,274,450,860 | 3,425,834,520 | 5,473,685,680 | 10,355,784,700 | 19,188,444,660 | 38,833,080,840 |
| 2026-09-15 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | PhaseProbe brackets a main-thread phase with the monotonic process totals (processAllocTotal/FreeTotal/AllocBytes): main-thread byte figures now include each box's header, so the byte trend steps up once here by header x boxes | 2,510,687,740 | 3,323,691,280 | 5,419,588,120 | 9,898,914,120 | 18,496,795,640 | 36,605,230,900 |
| 2026-09-16 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Land A: a `let` message argument is LENT, not moved — `__share_<T>` marks the graph shared (2^61, beside the immortal 2^62), a marked record's count steps are atomic, and a static freeze (E3160) refuses every door through which a lent graph could be written: a parse-time tier in the parser and a whole-program tier in StorageProvenance with one memoized BFS per lend over the block graph. Measured on the landing tree. Allocations rise x1.50 to x1.94 per doubling — the corpus's own rate — and the tier is allocation-neutral here because the scale corpus spawns no service, so every freeze door is gated off by `spawnsAnyService()`: this row is a no-regression reading for programs that do not lend, not a measurement of the freeze. The CPU column is NOT comparable with the row above it (different session), and nothing here is attributed to it. | 2,574,152,300 | 3,567,501,180 | 5,880,585,500 | 10,879,211,520 | 22,332,893,740 | 45,676,745,180 |
| 2026-09-16 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | E3019 widened to a callee's field write through its parameter, with the receiver exemption carried transitively (the record-write closure is now taken TWICE over one seed — unexempted for the `let`-global question, exempted for the `let`-binding one) and a union-typed parameter admitted as a mutable scrutinee. Allocations move by +25 to +85 per rung, FLAT across the doubling rather than growing — the fourth mask column is one array per compile, not per-program work; the 83 `let`→`var` and the five loop restructures change no allocation shape. | 2,626,165,560 | 3,751,044,600 | 5,743,866,820 | 10,674,987,740 | 22,125,737,120 | 47,007,130,500 |
| 2026-09-17 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | /land #2 (the defect queue): end labels checked on every block, enum/union header checked, `from` through Set/List/Vector aliases and InitableFromArrayLiteral (the sweep now collects `<Name> from [` heads and interns a vector alias's element array), an inline `i64.min / -1` guard on signed `/` where neither the divisor excludes -1 nor the dividend excludes i64.min, sched debug-stream emitters (no code without --debugstream), float.hash fold, stdlib bound checks. Allocations vs the previous row: +15k at rung 0 rising to +578k at rung 5 (0.7%), the delta growing with the program — a per-program cost, linear (total allocs x1.94 at the top doubling). Not attributed per phase: no control binary was measured. | 2,563,288,075 | 3,594,794,006 | 6,378,141,359 | 10,875,885,479 | 19,716,857,297 | 38,400,918,722 |
| 2026-09-17 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Land B — front-end fan-out: freeze gap closed (B0), transfer walks carry a DAG with a visit table (B1), the per-file parse writes no shared index state and merge renumbers every generic-instance id (B2), a worker-safe parse path (B3), FrontEndPool lex/parse workers with per-worker index clones (B4), E3162, bare calls resolve to their one visible declaration. Allocations +2.2M at rung 0 rising to +13.1M at rung 5, GROWING with the program (≈+17% at rung 5): per-file artifacts own what they carry (ops and index records cloned where they enter an outcome), row-set answers, per-parse ParserAnchors. Every phase stays linear (top-rung ratio ≤ x1.99); frontEndPool x1.88. Self-compile wall 42.3–42.8 s (pre-B4) → 38.6–39.5 s, 3 of 3 interleaved. | 2,931,948,900 | 3,410,887,980 | 5,456,316,640 | 9,978,551,860 | 17,986,791,560 | 35,710,528,500 |
| 2026-09-17 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Land C: checkUnusedExports credits a type name once per reader file (one (reader, name) key set replaces each walk's own visited set; each file's path text, module directory and library bit are taken once), and semanticCheck's provenance walk resolves each body's calls ONCE per body keyed by function index — the walk's passes and the edge staging read those rows instead of hashing the callee name — keeps store slots in a per-walk table keyed by the whole (address, offset) key, and files each body's parameter edges after every fixpoint trace so collectProvenanceParamEdges traces nothing and releases the log once it has read it. READ THE PHASE COLUMNS, not the totals: phase:checkUnusedExports allocations 737,593 -> 289,274 and bytes 46.8 MB -> 16.4 MB at rung 5, phase:semanticCheck allocations 2,079,893 -> 2,079,267 and bytes 166.7 MB -> 171.7 MB (the per-call call-site rows), control and change ladders measured in this session. Against the previous row the whole-compile totals read 90,841,926 -> 91,034,773 allocations and 11.283 GB -> 11.629 GB at rung 5, but two spec-only commits landed between the rows and a total varies run to run with the backend pool's distribution of functions — the control compiler itself measured 91,483,681 / 11.654 GB here. Every phase stays x1.9-2.0 per doubling. Self-compile, three interleaved pairs: semanticCheck 6.20-6.25 s -> 3.00-3.03 s, checkUnusedExports 4.76-4.79 s -> 0.57-0.59 s, output byte-identical. | 2,671,468,400 | 3,375,047,520 | 4,685,975,700 | 8,113,800,280 | 15,510,551,200 | 32,517,277,160 |
| 2026-09-20 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | enum implements clause files a ConformanceDecl; enum witness credit in the library reach walk keyed by interface (index built once per walk), swept conformance index covers enums, declaredConformersOf for the mutation summary | 2,469,934,509 | 3,515,226,735 | 5,470,686,736 | 9,512,342,298 | 17,816,557,919 | 34,452,304,938 |
| 2026-09-20 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Per-file tuple-alias scoping: a tuple typealias resolves in the file that declares it. A per-declaring-file roster maintained incrementally by the single writer of tupleAliases, a three-tier scopedTupleAlias read door (readers-own-file, nameable, bare), a sweep gate that resolves eagerly only a declaration already read in the readers own file, and reader-aware denotedSlotType and sweptStructTypeOf tuple arms. MEASURED AGAINST A CONTROL on this same path, interleaved: stash the change, rebuild, ladder (temp/ctl-scale.log), restore, rebuild, ladder. Allocation delta by rung 1-5: +1,094 +1,088 +1,239 +1,599 +2,440 - FLAT across a 32x corpus and +0.0027 percent at rung 5. multiplyDeclaredTupleAliases stays empty for any program in which no two files declare one name - the first declaration of a name returns on a tupleAliases.get miss before it is touched, and the read door then falls through on a miss on an empty map. nameableTupleAliases does NOT stay empty, and an earlier draft of this row claiming both did is corrected here: its upsert sits ABOVE that early return and fires for every alias nameableFromAnywhere admits, and Parser.typeAliasVisibility forces Visibility.global on every alias in a stdlib source, so stdlib Map alone puts Map.Entry and MapIterator.Entry in it on every compile. Two upserts per compile, which is why the flatness above is unaffected. The sweep gate short-circuits on allFilesFolded in the real parse, so what the delta above actually buys is the sweep-time FilePath.equals, which lower-cases both whole paths on Windows - not a toString, which returns the field and allocates nothing. A contested and a contest-removed program compile to BYTE-IDENTICAL binaries. RUNG 0 IS EXCLUDED, AND THE REASON IS A MEASUREMENT OF THE INSTRUMENT: re-running the ladder on the IDENTICAL binary over the IDENTICAL tree moved rung 0 by +247,561 allocations while rungs 1-5 moved by at most 47, so the noise floor is about 50 allocations from rung 1 up and rung 0 carries none of the precision a delta of this size needs. A rung-0 figure is not evidence about any change, and an earlier draft of this row that attributed one to the preceding commit 5c2cab9116 is WITHDRAWN for that reason. | 4,840,658,880 | 6,326,712,340 | 9,605,694,720 | 16,717,587,760 | 31,359,411,840 | 60,717,438,160 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | PoolSizing: BackendPool, StdPassPool and FrontEndPool derive min(P, jobs) and mint the "W worker(s) over P processor(s)" line through one helper beside PoolDispatch, with one Runtime.processorCount() read and the processors-below-one floor on all three. No pass, IR op or indexed collection was added, so the ladder is read for shape only: rung-over-rung allocation ratios stay at the corpus growth (x1.5 to x1.9 against emitted code growing x1.62 to x1.96), linear. The per-rung delta against the previous row is NOT this change's: that row predates 8f515b17c4, 72e336c5df and 8ab8e3950e, which are where the drop comes from. Three PoolSizing records per compile is the whole allocation cost of this refactor and is below the instrument's ~50-allocation noise floor from rung 1 up. | 2,930,081,200 | 3,709,709,720 | 5,674,738,360 | 9,712,771,500 | 18,304,083,200 | 37,306,792,980 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Fallthrough join reconciled like a merge: a value moved in an arm that ends `and fallthrough` is dropped on the fallen-into arm's dispatch edge, through the existing two-edge idiom (movesALiveBinding, an edge block, reconcileMovesAtTwoEdgeMerge) — no new pass, IR op or indexed collection. Read for shape only. The per-rung allocation delta against the previous row (which is this same tree one refactor earlier) is the cost of the fallthrough dispatch-edge reconciliation on a corpus whose matches fall through rarely; a first draft that allocated an empty array per match arm read +436 to +5,781 across rungs 1-5, doubling per rung, and the reviewer's finding removed it. Ratios stay at the corpus growth: linear. | 2,711,315,580 | 3,678,156,800 | 5,334,956,420 | 9,650,997,560 | 18,357,680,300 | 36,736,380,300 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Fallthrough dispatch-edge reconciliation, final shape: the two-edge join helper is called only under `prevFallthrough and movesALiveBinding`, returns the edge block id, and the per-arm record the previous row's draft minted on every match arm is gone. This row supersedes the previous one; a match with no fallthrough allocates nothing new, and the remaining per-rung delta is the instrument's ~50-allocation noise band. | 2,792,070,140 | 3,594,091,680 | 5,537,151,380 | 9,789,303,880 | 18,474,374,500 | 37,484,466,540 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | FunctionAliasRegistry: function-type aliases file-scoped like ranged ones (rows per declaring file, a shape-contest fixpoint minting one row per distinct shape, scoping at the name-resolution doors, E3063 for an exported contest). Read against a CONTROL built from HEAD in one session: the first shape cost +14.5k allocations at rung 0 and +23.9k at rung 5; per-phase attribution against the control found the growth term was IndexFingerprint.openGroup/closeGroup storing a label String per group per FOLD in valuesOnly mode (6 groups after this change, 5 before) and the constant was nameable filed eagerly on every alias record per fold. Gating the group store on label detail and filing nameable only once a name is contested leave +2.4k at rung 0 and +6.6k at rung 5, linear (rung-over-rung x2.0-2.1 on totals, unchanged), CPU within the noise band. What remains is one allocation per fingerprint.note per fold for the three new registry maps and one declaredNames array per compile. Debt filed: ProgramSignatures.fingerprint() allocates about 170 times per FOLD (43k at rung 0, 180k at rung 5) for a self-consistency check; note() could be allocation-free. | 2,782,769,260 | 3,633,097,920 | 5,521,223,300 | 9,860,924,380 | 18,298,717,220 | 37,284,523,080 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Existential deep clone through a per-conformer clone word in the witness table (header 40 to 48 bytes), a closed-world gate over every conformer of the interface (the gate reads the stamp), an in-flight set in memoizedAggregateCascadeAnswer that turns a hang on a conformer holding its own interface into E4014, and the stamp gate widened to the cloner installer's roster. Read for shape only: rungs 0-5 +530 to +2,156 allocations, doubling with the corpus (linear), against the previous row. The per-compile cost is the interface-slot scan the clone-word stamp is gated on; no corpus program holds an interface-typed field, so the roster walk and the blame walk never run there. | 3,082,358,220 | 3,698,823,480 | 5,406,135,360 | 9,719,046,060 | 18,232,444,080 | 36,704,325,780 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Existential clone gate, after /optimize: the conformer verdict under an enclosing gate walk was recomputed per holder (a blanket in-flight suppression of the memo), giving 17.5 parse allocations per (holder type x conformer) pair — quadratic in program size and invisible to this corpus, which holds no interface-typed field. The new tests/ladders/genexistentialclone.sh (knobs: holders, conformers, padding types; a String-field control) read holders x conformers doubling at x2.16/x2.30/x2.50 before and x1.01/x1.05/x1.10 after; the 64x64 point fell from 176,322 to 1,942 parse allocations. The fix: an ordered walk-root stack with a depth rule (a walk keeps its answer unless it broke a cycle against an ancestor root) and a per-interface memo of the conformer verdict, journaled like deepCloneAnswers. This row supersedes the previous one; the residual against it is about 2 allocations per distinct aggregate name the gate walks (the walk frame and one more map in freshIndexes), linear, attributed by construction rather than measured. | 2,768,923,580 | 3,629,862,600 | 5,514,248,020 | 9,746,306,120 | 18,335,414,580 | 37,286,711,500 |
| 2026-09-21 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | regalloc: a live row enumerates its live values through a two-level summary (BitRow in RegBits.maxon: one summary word per 64 row words, one top word per 64 summary words; add/remove propagate only on an empty/nonempty transition), replacing bitsetCollectRow's walk over every one of values/64 words at every clobber op of the liveness sweep, every screen-fired op of the splitter's pressure sweep, and every peak/split zeroRow. A rung-5 sample profile put 10.4% of in-text CPU in bitsetCollectRow under applyForbidden and analyzeBlockPressure; the new row-words visited counter (regalloc stats line, --log=codegen:debug) read 47,084,746 at rung 5 with a one-level summary (x3.93 per doubling, 98% the summary scan) and 2,422,482 with the second level (x2.28). Control-normalized over 5 interleaved rounds on the rung-5 corpus: regalloc:liveness 2.46x faster, regalloc:splitting 1.47x faster than BASE 0205680a63; the pre-change ladder read liveness x3.11/x2.92 and splitting x2.74/x2.43 at rungs 3->4/4->5. Emitted bytes identical to BASE over the rung-5 corpus and over maxon-bin itself (cmp: 0 differing bytes). Allocations +24,859 of 80.6M at rung 5 (0.031%): one summary and one topSummary array per BitRow per function (liveness 2 rows, coloring 1, splitter 4), linear in function count; the per-function PressureSweepScratch that owns two of them predates this change. Gate: tests/cli/regalloc-live-row-walks-scale-with-the-live-set (dense walk: 263 row words per extra statement; summary: under the bound of 16). | 2,827,552,260 | 3,723,954,400 | 5,450,687,700 | 9,731,343,620 | 18,260,153,300 | 36,970,296,520 |
| 2026-09-23 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | LSP maxon/projectLoading notification, VS Code status bar, and the Windows subprocess name search (CreateProcessA order, PATHEXT-only for an extensionless name, absolute answers, case-folded environment overrides; new StdOp.osPathQuery lowered on x64-windows only). Measured against a control built the same way from HEAD 22fbb88ab (git archive into temp/, built by the same slot binary): allocations -306 at rung 0 to -12,516 of 83.1M at rung 5, bytes -3.4 to -4.7 MB, emitted code bytes identical at every rung; no phase moved more than 9,265 allocations (signatures -9,265, load -4,740). The ladder corpus spawns no subprocess, so the new walk is not exercised here; the change adds an op arm to each pass and no algorithm. | 3,234,465,055 | 4,251,268,716 | 6,437,227,854 | 10,880,153,239 | 19,773,033,340 | 37,774,383,047 |
| 2026-09-24 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | try over a deferred (unresolved) receiver defers to E3004: DeferralSourceTable gains a chainCallKinds column read by every try door and the _ = door above a per-statement floor; an undeclared callee's try target is deferred and its async promise unresolved instead of an invented int. Measured against a control built the same way from HEAD b930f98da (sources stashed, same slot binary): allocations +1,350 at rung 0 to +8,361 of 83.1M at rung 5 (growth x1.14..x1.78 per doubling, linear); by phase at rung 5 only parse +5,078 (frontEndPool mirrors it) and signatures +3,259 move, the rest within 10. The corpus writes no undefined call, so the deferral paths themselves are not exercised here. | 3,094,440,370 | 4,129,701,366 | 6,109,944,453 | 10,302,745,350 | 18,717,670,261 | 36,531,761,419 |
| 2026-09-24 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | a deferred member chain's argument lists are parsed rather than skipped, so errors inside them are reported (an untyped closure argument defers its parameter types). Measured against a control built the same way from HEAD b19320440 (sources stashed, same slot binary): allocations +10, +24, +79, -1, +24 at rungs 1-5 - flat, within scheduler noise; the corpus writes no undefined call, so the deferred-chain path is not exercised here. | 3,089,602,890 | 4,078,287,240 | 6,048,100,377 | 10,419,112,164 | 18,826,371,199 | 36,315,058,392 |
| 2026-09-24 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | one 'has a definition' fact (ProgramSignatures.definesCallee, declaresCallee asked first) for the parser's deferral doors and SemanticCheck's trace; a contest or static/instance re-key moves EVERY per-declaration sweep fact through one roster (DeclarationSweepFact), so no residue is left on the source key; an extension instance method beside a type-body static registers as the instance member; E9003 for a declaration the sweep missed; a refused function-backed enum case called from another file defers. Against a control built the same way from HEAD 13fb95314: allocations -3,428 at rung 1 to -32,463 of 83.1M at rung 5, all in phase:parse - definesCallee asks the allocation-free declaresCallee before isCompilerInternalCallee (whose splitQualifiedName slicing HEAD ran first on every try target); ~8.3 allocations saved per added try site (3712 at rung 5). The corpus has no extension, contested name or static/instance pair, so the re-key is not exercised here. | 3,219,553,071 | 4,203,399,251 | 6,461,684,633 | 10,558,614,761 | 19,500,460,430 | 37,107,907,844 |
| 2026-09-24 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | E3168: a function declaring throws must be able to throw (some block ends in throwError/propagateError). Phase 1 ORs one flag over the throws-clause loop and allocates nothing in a program whose every clause is honoured; the position-keyed candidate index is built only when a candidate exists. The 15 compiler functions that could never throw lost their clause, and their callers lost their try. Against the previous row: allocations within noise of flat at every rung (+14 at rung 0, -3 to +79 between, +15 at rung 5). The corpus declares no unthrown clause, so phase 2 is not exercised here. | 3,220,563,283 | 4,041,290,641 | 6,265,544,208 | 10,383,988,756 | 19,141,576,128 | 36,808,315,569 |
| 2026-09-23 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Debugger stage 3 optimization pass (spliced bodies carry their bindings). Measured against the stage-3 tree before this pass, same path: rung 5 allocations 91,565,264 -> 88,182,926 (stage 2 was 80.6M); regalloc:rewrite CPU at rung 5 46.3G -> 2.5G ticks, per doubling x5.22 -> x1.81. THREE causes. (1) Every name of a spliced callee's PARAMETER is the caller's argument value, and the harvest touched and ranged each name over the whole caller: one value in main carried 519 names at rung 5 (135/263/519 at rungs 3/4/5), touches grew 270K/682K/1.94M. A name now applies only in blocks whose inline chain holds its site (DebugNameIndex: names grouped by value then site by two counting passes, looked up per enclosing site), touches 192K/383K/764K, linear, and touches are columns bucketed by op anchor instead of a sorted array of records. (2) The stdlib stable sort was O(n^1.5): a typealias nested in an extension loses bits(64) unsignedness, so nodePowerBetween's top-bit scan read 2^63 as negative and every node power was 0, and mergeTopTwo stamped the merged run with the left run's power; with both fixed a 200K-element sort does 5.1M compares instead of 48.2M (spec case array-sort/driftsort-compare-count-grows-as-n-log-n; the nested-alias defect itself is not fixed here). The harvest's two sorts are gone. (3) Only the LAST name of a shared value got live-through runs: main's acc covered 18 percent of the scaleDeepBlocks body it is passed into (3 rows); every applicable name now gets them, and a run opened at block entry starts at the block's first byte so alignment padding no longer splits it: 1 row, 100 percent. Carrier copies removed: link rebased every run into a fresh record (link -640K, now below stage 2), the splice copied every run (resolved in place), and encode merges abutting runs of one name (encode -345K). Rung-5 sidecar 17.64MB -> 17.36MB with full coverage; the compiler's own 17.37MB -> 14.49MB. What remains over stage 2 is owed: regalloc +1.84M and writeDebugInfo +3.52M are the bindings of called-once and multi-site spliced bodies (main holds 279,535 local rows at rung 5), inlineLeaves +169K is one DebugLocalDecl per spliced binding (the per-copy type and folded-record clones are gone). | 3,281,339,520 | 4,543,919,540 | 7,055,387,040 | 11,314,011,700 | 20,707,594,600 | 42,030,639,860 |
| 2026-09-27 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | log-as-a-service /land (registry of replaceable defaults, SharedValue, float union payloads, nanosecond clock, E3176, slog-style stdlib Log replacing the compiler's own logger). Measured against a CONTROL built the same way from BASE 1d3610cc8 at one path (temp/opt-scale-ctl-1.json): +259,623 allocs at rung 0 and +256,969 at rung 5, FLAT across rungs = the larger stdlib (Log, LogHandlers, Clock, Builtins) parsed per compile; the delta to the 2026-09-23 row below also carries the commits landed since. Before the optimize pass it grew with size (+517,804 -> +2,782,873) from: a SpawnGate allocated per token past a default (Queries token walk, 548,649 allocs at rung 3); the whole-program service survey and a per-call service-roster build running for every program because stdlib now declares a default (now keyed on an op-keyed registryUseSites table and a once-built message index); an E3173 closure per global initializer (now one closure); a SourceRange per call in argument widening. Self-compile wall time, 4 interleaved rounds, minimum: control 82,419 ms, before 91,268 ms (+10.7%: live-key digest in the signature memo key and declaration hash forced a full re-parse and a fresh index copy per worker), after 83,170 ms (+0.9%). | 3,474,397,198 | 4,687,805,047 | 6,997,026,818 | 11,802,205,856 | 21,218,874,976 | 41,629,255,824 |
| 2026-09-27 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | hot-path compiler logging removed: the PassLog buffer-and-replay machinery (StdUnit's per-function capturedLog array, per-worker PassLog, beginFunction/beginStep per function, replay), per-op/per-block/per-function trace and debug lines in CSE, foldConstants, foldEstablishedGuards, LICM, refineValueRanges, threadConstantBranches, unswitchInvariantGuards, inlineLeaves (called-once refusal and splice-budget lines), dfe and valueTupleReturn's log-only function walk, and four front-end lines. Per-pass banners/summaries, pool lines, typeNames and the regalloc ring event kept. The delta to the previous row is NOT this change alone: that row predates the log-as-a-service review-fix rounds, which also changed the compiler (every-door handle conversion, closure shapes, the refused-overload set, retain routing). Against a CONTROL built the same way from 9fbb665d9 at one path: -1,539 allocs (-173,330 B) at rung 0 to -4,720 (-578,477 B) at rung 5, all in phase:stdFanOut (reproduced by a second pair of runs); self-compile minimum 83,237 -> 83,395 ms (+0.19%, noise); every x64-windows golden byte-identical. | 3,882,321,399 | 4,692,059,643 | 7,250,674,557 | 11,757,401,018 | 21,435,942,745 | 41,846,193,349 |
| 2026-09-27 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A literal cast to its destination's declared type is E3010; range-check sites carry the resolved alias record, so nested aliases and float-alias fields get guards. Every doubling ratio matches the pre-change control to the third decimal (x1.326 x1.469 x1.617 x1.778 x1.879). insertRangeChecks allocs fall (no alias re-lookup); stdFanOut/releaseIr rise ~5 allocs per Std-tier function for the fresh LiteralCastMap createFromStd owns; parse falls below control from rung 3. | 3,581,918,463 | 4,710,501,440 | 7,052,357,581 | 11,642,764,501 | 21,386,355,662 | 41,299,613,086 |
| 2026-09-28 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Sentinel lookups throw: argSlotPosition/indexOfField/indexOfCase/liveOwnerIndexOf and friends raise MapError instead of answering count() or -1; four duplicate name scans fold into IrInterface.namePositionIn; type-parameter position columns become TypeParamSlots. Emitted code byte-identical. Against a control path-built from 0f27be435 by the same slot: -11,023 allocs at rung 0 to -29,450 at rung 5 (signatures, parse, frontEndPool; insertRangeChecks -578 flat); self-compile min wall 49.4 -> 49.3 s, allocs 226.12M -> 225.96M. | 3,361,112,470 | 4,283,641,368 | 6,874,357,572 | 11,307,700,527 | 21,027,670,529 | 41,553,384,483 |
| 2026-09-30 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | generic mixed-instance layout descriptors: descriptor tables, closure descriptor capture, feed-shape reservation for Self-returning statics, owning by-reference type-parameter cells, template by-reference facts for generic functions | 3,047,265,128 | 4,236,187,806 | 6,497,036,393 | 11,126,272,992 | 20,695,074,768 | 40,774,261,384 |
| 2026-10-03 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | moves for async/send/closure capture, owned closure environments, type-name ambiguity and visibility, the two-stage tree lock; the self-compile at +6.5% versus fa9fa0b0c (51.0 → 54.3 s), accepted by the user because about 1.0 s is the compiler's own growth | 3,385,260,910 | 4,711,280,875 | 7,382,160,713 | 11,639,330,169 | 21,560,811,533 | 41,800,671,608 |
| 2026-10-03 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | duplicate-declaration blame (E3061, E3006, E3169) chosen by path identity in byte order and by role, not load order; type names committed once after the merge in path order. A/B against HEAD from one location (temp/opt-ab/one): +39,485 / +44,207 / +53,646 / +72,514 / +110,159 / +185,576 allocations, all in phase:merge — one pathIdentity (resolve + normalize, ~335 allocations) per source file plus funcSignatureFloors growth (+260 to +324); CPU inside the noise band. The row-to-row delta against the previous row also carries a non-flat location term (+539k at rung 0 with no source change), so it is not this change's cost | 3,531,097,560 | 4,854,747,380 | 7,456,833,860 | 12,589,890,200 | 23,204,782,080 | 46,628,160,680 |
| 2026-10-03 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | x64-windows moves to the wide Win32 entry points with UTF-8⇄UTF-16 conversion at every OS text boundary — runtime/WideText.maxon plus wide builders. A/B against a two-stage HEAD control from one location: a flat +16.9k allocations per compile at every rung (the larger Windows runtime compiled into each program: stdFanOut, lowering, IR cleanup passes); phase:load bytes grow ~720 per source file (WIN32_FIND_DATAW 592 vs 320 bytes, UTF-16 path scratch) with the allocation count unchanged; CPU 0.98–1.01, noise | 3,458,861,460 | 4,559,464,200 | 7,307,265,860 | 12,446,206,120 | 24,336,055,000 | 51,196,007,300 |
| 2026-10-05 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | spec-test speed: in-process cross-program library-parse cache (footprint + structural rebase), determinism fixes in the compiler pools (static job assignment, dispatch-order splice, retired worker handles, log flush barrier), canonical merge order, LineWays layout-order seeding (phase:encode x2.18→x1.96 at rung 5), distinctSwitchTargets open-addressed table (regalloc:blockOrder bytes x2.19→x1.96), name-resolution fixes; the cache's own bookkeeping is a flat per-compile cost in this single-compile instrument | 3,410,862,900 | 4,596,961,840 | 7,371,702,080 | 12,607,051,380 | 23,308,541,080 | 47,289,375,120 |
| 2026-10-06 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | persistent library cache: stdlib/runtime #if views, held parses and a library-first signature baseline persisted under the run-cache root; front-end pool adopts only as many workers as jobs. This single-compile instrument runs a namesOverlap corpus, so it measures the declined-baseline path: vs HEAD swapped into one path, warm −5,016 / +1,529 / +14,420 / +40,455 / +91,716 / +194,973 allocs (≈496 per user file, 0.19% at rung 5: the speculative per-file discovery before the decline); cold rung 0 pays +583,633 once per compiler identity and root (library lex, two baseline builds, pack writes + codec round trip). A pre-fix tree folded every user file twice before declining (+827,533 at rung 5); fixed by an O(1) overlap flag checked per file | 5,134,711,620 | 6,203,300,120 | 9,441,332,560 | 16,244,603,280 | 30,499,731,000 | 61,559,818,360 |
| 2026-10-06 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | whole-function exits share a hash-consed cascade of drop blocks (each exit keeps its innermost release inline, BranchCleanup keeps an emptied exit's own return tail), so a function's error-path code and register allocation are linear in its exits. Self-compile A/B against a HEAD-source control, 3 of 3 interleaved: 57.1-57.2 s -> 49.0-49.7 s wall, regalloc 18.8-19.0 s -> 10.4-10.9 s, code 18,371,373 -> 18,216,047 bytes. tests/cli error-path-drops: code growth per doubling 3.25-3.51x -> linear. Ladder vs the previous row: +75,440 / +113,942 / +197,775 / +365,402 / +700,764 / +1,371,390 allocations (+1.37% at rung 5), doubling per rung - linear: every function with an owned binding at an exit gains its drop nodes, terminal and return tails. | 3,757,376,160 | 4,445,787,200 | 6,902,584,480 | 11,703,355,140 | 21,967,415,820 | 43,331,589,620 |
| 2026-10-06 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | backend pool assigns first-free (per-job isel, drain bookkeeping reserved to pipeline depth) and runs branch cleanup, frame and encode inside each function's job (FunctionEncodingFacts/SpanLineTable travel with the unit; chunks and call-stack bytes carried home; one colour scan per function); Std and front-end pools keep static shares; log flushed inside writeExe/writeDebugInfo/vacate brackets; Array.sort fixed (unsorted on duplicate-heavy inputs, unstable through the n=4/8 networks); spec batches keep a module-var case and a spawn case apart. Self-compile vs a HEAD-source control, 3 of 3 interleaved: 49.3-49.6 s -> 42.7-43.1 s; regalloc driver 10.5 s -> 9.2-9.6 s now including the per-function tail; main-thread encode 3.5 s, prologueEpilogue 1.3 s, branchCleanup 0.4 s moved onto the pool. | 3,486,677,840 | 4,182,998,580 | 6,186,248,760 | 10,331,257,600 | 19,320,076,280 | 37,304,215,820 |
| 2026-10-08 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | the ladder compiles again: the buffer-surface knob stops declaring its own `Byte`, which declaration-identity aliases (4105d4fd1) made a different element type from the library's, so rung 0 was refused with E3005 and every run since was BROKEN; tests/cli/scale-test-rung-zero-compiles-and-every-witness-holds.maxtest gates it. The delta vs the 2026-10-06 row therefore spans every commit since, including 1646b6d7f (protocol shadow contest table moved onto IrInterfaceMap) - not attributable to one change. | 2,889,620,210 | 3,894,351,101 | 5,961,362,285 | 10,145,492,720 | 18,892,087,827 | 37,464,478,092 |
| 2026-10-08 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | a captured enum or union value dispatches its methods and accessors (capturedMethodCall and the accessor door (enumMemberReadableOff, parseEnumAccessor) offer the enum route; one typeIsEnumOrUnion predicate); spans bf83912969 (MCP result documents, no compile-path change) too. Ladder linear (parse allocs x1.90); flat per-rung delta, and the corpus captures no enum, so the feature itself is a blind spot here. | 2,770,894,640 | 3,733,542,180 | 5,705,024,360 | 10,174,295,940 | 19,246,945,660 | 39,756,164,300 |
| 2026-10-10 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | phase:insertRangeChecks made linear: the per-guard rangeCheckMessage spelled each alias through contestedDeclarationSpelling, which walked every claimant of the alias's name (guards x claimants; the corpus's namespace knob gives NsScore one claimant per namespace). A pass-local DeclarationQualifierMemo summarizes each name once. 7-rung reading: insertRangeChecks allocs top ratio x2.83 -> x1.93, bytes x2.40 -> x2.01, CPU x2.62 -> x2.01. Regression ladder tests/ladders/gencontestedalias.sh. | 3,138,292,700 | 3,736,222,700 | 5,774,878,620 | 10,084,297,880 | 19,129,016,840 | 37,757,773,560 |
| 2026-10-09 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | memory-safety first-principles change: counted borrows decided by hold markers (HoldResolution), E3070 + iteration lock + BorrowCheck deleted, by-ref argument overlap (E3186), library-tier raw surface (E3185), deep read-only provenance for module lets and SharedValue reads, guard pages, declaration-site E3143; lock-heartbeat upkeep excluded from the metered total (it made --repeat nondeterministic by 156 B, also on HEAD). The corpus changed too (bufferSurfaces knob deleted), so the delta vs the previous row is not attributable to the compiler alone. | 2,958,315,274 | 3,881,157,552 | 5,868,930,615 | 9,746,611,476 | 17,907,051,142 | 35,166,296,724 |
| 2026-10-11 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | no-plain-numbers: var births and every rebind are range doors; literal containers carry column bounds; float intervals; ladder warms the library cache and bills lock upkeep outside the totals | 2,762,775,940 | 3,636,600,000 | 5,682,789,420 | 9,863,509,140 | 18,681,408,380 | 37,442,812,460 |
| 2026-10-16 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | let as reference capabilities (stage 1): semanticCheck stays linear; typeImplementsInterface answers one pair from the swept conformance index instead of walking every struct per query, conformers per interface are indexed once (DeclaredConformerIndex), and the var-liveness and keep settles are one ordered pass and one worklist | 3,406,151,280 | 4,128,494,040 | 6,021,642,640 | 10,101,289,580 | 19,334,390,120 | 39,528,922,020 |
| 2026-10-20 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | storage reads a later evaluation in the same statement can free are held: the write-target chain, every operand list (union/struct/tuple/fromName/map key/async/send/indirect/conformance), builtin-method receivers, and omitted defaults that run after the last written argument; read-only provenance follows the record through holds, shares and payloads; 'needs no hold' is one must-fact | 2,972,069,300 | 3,934,140,380 | 5,786,997,580 | 10,181,939,260 | 18,931,253,060 | 36,986,522,520 |
| 2026-10-20 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | a borrowed or not-provably-sole trivial tuple leaving the green thread is copied, through one thread-hand-off decider every spawn-factory, message and publish argument asks; a generic instance's request carries the tuple layouts its arguments name; a tuple literal is typed by the declaration its reader can see; service companions no longer canonicalize tuple names before range contests settle | 2,919,422,960 | 4,015,388,940 | 5,665,593,660 | 9,936,114,600 | 19,015,747,200 | 36,484,834,360 |
| 2026-10-22 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | an interface requirement slot and a with/where binding are one stored file-complete RequirementType that every consumer resolves, and builtinConformerMethod builds only the one matching synthesized protocol method instead of nine protocol interfaces per String-method call (matched HEAD control: -4.6% allocations at rung 5) | 3,436,204,021 | 4,485,505,333 | 6,515,924,387 | 10,590,894,742 | 19,291,642,306 | 36,560,583,898 |
| 2026-10-22 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | the reserved-callee path (isBuiltinConformanceImplName -> supplyingProtocol) builds no protocol array and slices no qualified name per callee: one top-level IntrinsicConformableProtocols list and in-place method comparison (semanticCheck -8.47%, lowerMaxonToStd -5.89% allocations at rung 5 against the same tree before) | 3,401,225,741 | 4,486,915,263 | 6,495,604,491 | 10,617,621,163 | 19,084,001,479 | 36,360,104,609 |
| 2026-10-26 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Vector renamed FixedArray; a FixedArray get/set at a proven index is total (parse-time knownValueOf shared with divisorProof, per-op provenFixedArrayAccesses side table, __managed_set_unchecked) and a generic base+constant displacement fold before isel on x64/arm64/wasm. Against a control built from a1d30e7a4 the same way (seed->C1->C2) the proof costs +5,476 allocations at rung 5 (+0.005%, phase:parse, one KnownValue box per division site), after removing a per-call FixedArrayIndexVerdict box that had cost +28,881; the fold adds one linear walk per function in isel (+~6k isel allocations at rung 5). | 4,892,028,532 | 5,960,746,542 | 8,019,612,793 | 12,305,250,965 | 20,718,783,033 | 38,324,744,010 |
| 2026-10-26 | /Users/estern/Dev/maxon/maxon-bin/.maxon/maxon (corpus /Users/estern/Dev/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Set/List from <array expr> + one writable-state predicate (ProgramSignatures.recordKindIsWritableState, memoized per kind in RecordKindWritability): vs 98e377ea5 interleaved --repeat=3 x2, allocs -30462 (rung 0) to -48556 (rung 5), CPU 0.98-0.99; the tracer's per-name namedTypeIsUnwritable memo and three kind lookups (heldRecordKindOf/heldKindOfValue/heldKindOfPlacedValue) collapsed into heldKindOfValue -> heldRecordKindOfTag | 693,045,028 | 847,302,356 | 1,169,029,754 | 1,828,910,457 | 3,197,461,494 | 5,996,400,346 |
| 2026-10-26 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | file-scope initialisers parsed by the body parser (scalar fold in the sweep, record probe, __global_init bodies): vs e022ed26a interleaved --repeat=3 x2, phase:signatures +379,228 allocs (rung 0) to +974,119 (rung 5) - a constant ~357k for the ~1,000 library lets plus a linear term (+612 allocs per scalar let vs 375, +1,431 per record let vs 839 in signatures; +636 per record let in parse for its __global_init body); total CPU x1.024 (rung 0) to x1.003 (rung 5); the throwaway initializer Parser now sizes its artifact's type-name interner from the initializer's bytes, not the declaring file's (O(lets x file bytes) -> O(lets); self-compile phase:signatures 1.90 GB -> 1.28 GB allocated, CPU -10%) | 4,964,316,582 | 5,923,200,984 | 8,052,062,310 | 12,282,703,265 | 20,832,460,949 | 38,502,613,996 |
| 2026-10-30 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | C1-C4 of the AES parity work (8962b6bff..3e7e2d7f7): add/sub/mul over known ranges record a proven interval (one binOpBounds per integer arithmetic op in the parser), InlineLeaves charges entry cascades apart and asks callerProvesArg per reliant site, ValueTupleReturn's slot-wise release planning, the inline push/word fast arms, and ScaleCorpus divisors derived with mod (more ops than the and-mask they replace). Every phase stays x1.9-x2.1 per rung at rung 5 (linear); allocation deltas against the 2026-10-26 row are +146k at rung 0 to -2.5M at rung 5, the decrease from the push/tuple fast arms allocating less in the compiler's own runtime | 5,137,692,464 | 6,300,571,953 | 8,366,542,243 | 12,647,047,722 | 21,512,206,858 | 38,858,407,265 |
| 2026-11-07 | C:\Users\Eric\Dev\maxon\temp\sweep-b\tree\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\temp\sweep-b\tree\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | compiler capacity sweep and FixedArray columns, measured against 759b59295 with both binaries in one location: allocs -2.87 percent and bytes -3.20 percent at the top rung, phase:load unchanged, CPU within noise | 5,124,159,751 | 6,685,221,364 | 9,419,351,661 | 15,440,218,220 | 27,352,606,766 | 50,138,054,655 |
| 2026-11-07 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | CommandLine and Process.environmentVariable on wasm32-wasi (environment reader split from the subprocess band), A/B against 656658692 with both binaries swapped into one slot: allocs +4 and bytes +224 at every rung (flat, code bytes unchanged), CPU within noise | 5,453,928,535 | 6,988,135,830 | 10,093,115,146 | 15,416,108,430 | 27,538,972,368 | 50,747,768,776 |
| 2026-11-08 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus C:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Union-cases companion recognised structurally in isSynthesizedName (a qualifyingTypeName walk plus a containsEnumInAnyFile probe per declaration, replacing a substring test), and generic instances judge interpolation over a bound type argument for the instantiating caller. Allocations rise by a near-flat 6-9k per compile against the previous row (the per-declaration walk over the constant-size library); every phase stays linear. Not an A/B: delta against the previous logged row, run from this checkout's slot path. | 6,147,320,558 | 7,527,094,764 | 10,442,455,687 | 16,134,656,493 | 27,881,249,440 | 51,210,294,449 |
| 2026-11-12 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Byte streams read through one buffered StreamReader over a ByteSource interface (subprocess via a new subprocessReadAvailable intrinsic, five per-stream subprocess read intrinsics deleted; TcpClient/TlsStream/File/stdin conform), ruling-17 fresh-marking of audited owned-memory intrinsics, and the reach walk crediting witness impls only for constrained instances and enum conformers a reached function mentions (WitnessEvidenceLedger, TypeMentions). Same-location A/B against parent a2941cd6b (both arms two-stage, interleaved, --repeat=1): total allocs +30,709 / +28,839 / +25,147 / +17,654 / +2,757 / -27,162 per rung, rung ratios identical to the control to the third decimal; deriveRuntimeNeeds falls linearly (-12,117 at rung 5), load grows by a flat ~2,500 (three more stdlib files) plus ~115 per rung-0 unit, every other differing phase is flat per compile (signatures +8.4k, frontEndPool +6.3k, merge +5.8k, parse +5.4k, stdFanOut -3.8k). A further ~-1,585 per rung-0 unit sits in no named phase. Absolute columns below are this checkout's slot path. | 5,944,015,129 | 7,675,591,722 | 11,092,048,674 | 18,248,775,940 | 33,030,253,270 | 65,050,835,477 |
| 2026-11-14 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Std fan-out dispatches only the functions holding an op (unreached library bodies no longer become pool jobs), A/B against 989d718 with both binaries in one tree on two fixture programs: stdFanOut 2,729,055 to 2,140 allocs for a program reaching nothing in the library and 2,881,426 to 215,499 for one that formats, sorts and prints; images byte-identical | 1,344,310,011 | 1,782,818,864 | 2,647,656,155 | 4,729,975,361 | 8,869,134,417 | 17,903,054,187 |
| 2026-11-14 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | The shared library-parse key holds only the program facts a library file's parse reads; a corpus file's call openings are walked once at discovery for by-reference hand-offs | 2,008,910,035 | 2,510,881,160 | 3,815,893,746 | 6,449,900,446 | 11,807,234,190 | 22,732,475,233 |
| 2026-11-14 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A program declaring a typealias the library also declares loads the library baseline; the shared-parse key carries the set of contested alias names | 1,900,949,349 | 2,453,380,748 | 3,518,466,247 | 5,847,224,592 | 10,735,567,434 | 20,594,606,080 |
| 2026-11-15 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | The signature index no longer records which functions return a name or a call: the fact had no reader, and its second walk of each such body is gone | 1,634,449,273 | 2,175,131,042 | 3,225,628,008 | 5,554,119,961 | 10,364,940,068 | 20,539,964,345 |
| 2026-11-15 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A library forwarder's fresh-return target is resolved inside the library, and a library forward callee name meets only an author binding in the name-overlap check | 1,713,300,507 | 2,440,862,462 | 3,637,198,662 | 5,889,140,558 | 12,088,468,798 | 21,344,903,217 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A library file never sees a declaration from a layer above it: every parser lookup takes the reading file's layer | 1,593,731,909 | 2,198,554,228 | 3,530,302,749 | 5,706,880,362 | 10,567,712,559 | 20,256,949,477 |
| 2026-11-14 | c:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Each type's unique, linear and reply-holding answer is settled once per type and asked without a visited set until a walk is needed; same-directory A/B against a compiler built from the base commit: total allocations -0.09% at rung 0 to +0.03% at rung 5 (signatures +0.86% to +1.08% for the settle, parse -0.52% to -0.12%, semanticCheck -0.21% to -0.28%), growth ratios identical, emitted code bytes unchanged, images byte-identical at every rung; the corpus declares no unique or linear type, so the saving is read on tests/ladders/gentypeprops.sh and the self-compile | 5,678,014,421 | 7,352,085,686 | 10,656,406,205 | 17,527,837,540 | 31,153,548,494 | 59,034,916,098 |
| 2026-11-15 | C:\Users\Eric\Dev\maxon\maxon-bin\.maxon\maxon.exe (corpus c:\Users\Eric\Dev\maxon\.scale-tmp) | *(unrecorded)* | *(unrecorded)* | maxon lint: build leaves out the discarded-result rule and the two unused-declaration audits, which each rung's lint: rows measure | 4,479,465,135 | 6,035,210,470 | 9,104,994,533 | 15,008,722,008 | 27,204,630,868 | 52,003,627,401 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | The called-once rule is bounded by inline-site depth (MaxCalledOnceSiteDepth = 32): inlineLeaves keeps one depth column per function the rule asks about, and no corpus function nests past the bound, so code bytes are unchanged | 1,738,098,828 | 2,323,158,834 | 3,592,485,855 | 5,950,906,787 | 12,145,758,983 | 21,650,004,570 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | One roster predicate (RequiredFunctionRoster.names) answers whether a build requires a function, for the printer and the inliner. Against a compiler built from the parent commit at an equal-length path this costs a flat 9 allocations per compile at every rung, all in phase:load (the roster is built twice, once empty with the project and once from the request); inlineLeaves and inlineEmittedBand match the parent exactly. The rest of this row's difference from the row above is not this change: the parent's own compiler shows it too (+23,970 to +2,525,306 allocations), so it entered between that row's measurement and its commit. | 1,552,894,555 | 2,326,743,825 | 3,362,301,520 | 6,010,642,971 | 10,981,027,650 | 22,067,952,687 |
| 2026-11-16 | /home/user/m42/maxon-bin/.maxon/maxon (corpus /home/user/m42/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | A debug version follows a folded block argument: the replacement primitive notes folded arguments and one fold forwards the versions that named them; newly located versions add rows in regalloc, encode and writeDebugInfo, and code bytes are unchanged | 1,426,340,163 | 1,936,504,003 | 2,984,239,677 | 5,360,608,679 | 10,234,692,662 | 19,494,112,243 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | *(unrecorded)* | *(unrecorded)* | Seeded Go-style hash (ruling #78): String, Character, Array and Hasher hashes seeded per process on an aes or software tier, FNV-1a and djb2 removed, SHA-256 for output names, emitters walk type registries in name order, compiler digests are KeyedHasher folds through one digestOfBytes; against its parent before the rebase, +0.6% allocations at rung 5 | 1,152,042,899 | 1,479,300,251 | 2,728,221,277 | 4,157,284,015 | 8,338,051,391 | 17,141,882,583 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | bead3004833656be | A row carries its corpus and tree digests, and a delta is withheld across a corpus or a place (maxon 131). Against a control compiler built from the parent commit, both run from one directory and swapped into one path, this change is 3 allocations and 144 bytes FEWER per compile at every rung; nothing in a compile phase moves, since the change is in the ladder tool. That A/B was taken a few main commits before this row's tree. This row's deltas against the row above are withheld by the tool: that row predates the corpus column. | 1,554,078,716 | 2,033,579,499 | 3,117,438,150 | 5,383,688,553 | 10,344,453,887 | 19,167,046,646 |
| 2026-11-16 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 54a04b0c83a44a59 | #118: a local's debug row covers the code where its location holds its value on every path (one must-hold harvest for slot and register rows; repeated-version search is one sweep per chain) | 2,060,327,473 | 2,892,722,983 | 3,907,444,727 | 7,166,839,088 | 12,576,401,628 | 24,449,143,708 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | eba936bd0b9504d1 | One door for the alias a written name denotes (maxon 124). Against a control compiler built from the parent commit and run from the same checkout, +592 allocations per compile at every rung (+580 at rung 1), constant in program size: the alias key is asked at the static-call and construction doors. The delta against the previous row also spans the six commits landed since it. | 2,062,673,489 | 2,278,163,689 | 3,733,635,620 | 6,431,827,804 | 11,909,874,472 | 20,275,809,895 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | aeff70151b1399de | #66: row-set answers are kept in one round valid while the instance registry's epoch stands, and the type-argument-kind walk shares its interior answers by the SCC rule. Emitted code identical at every rung. Against a compiler built from the parent, phase:parse reads 106 allocations under at rung 0 and 2,338 under at rung 5 (a walk that follows no view builds no visited set) and phase:frontEndPool 424 and 2,222 over (one round per parse overlay); no other phase moves with the rung. The corpus holds no ring of generics: that reading is tests/ladders/genshare.sh ring, in this log's Result of 2026-11-17. | 1,645,078,565 | 3,763,855,647 | 4,203,250,595 | 6,927,368,198 | 13,218,052,322 | 22,164,346,735 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 347717187711ed66 | A declaration's member roster owns lookup by name (maxon 94): a struct of 65,535 fields compiles in 1.35e9 CPU ticks where it took 18.6e9, and naming each of 32,768 enum cases parses in 1.39e9 where it took 52.4e9. The cost to a small program, against a control compiler built from the parent commit and run from a sibling directory of equal depth, interleaved, three runs each, MAXON_MAX_PROCS=1, total allocations per compile: a 16-field type +3,923 to +4,126 on 3.85 million; a 16-field type with a literal and readers +4,038 to +4,133 on 4.22 million; a 16-case enum with readers +3,605 to +3,792 on 3.86 million; fannkuch-redux +8,005 to +8,139 on 5.22 million. It is one roster record per layout instance, however the instance came to exist (declared, cloned by the merge, read from the cache), and one column array per enum layout instance: the merge phase carries +1,065 and +5,320 of it exactly on every run. Parse allocations are +2 per declared type and +7 for the one enum (its column array and that array's growth over 16 pushes), 0 for a program that declares no type. No map exists at or below the ceiling of 32 members, and a lookup allocates nothing. Read this change from that A/B, not from the deltas this row prints against the row above: those also carry whatever landed between the two rows with no row of its own. | 1,656,008,159 | 2,306,728,072 | 3,182,689,225 | 5,018,040,548 | 9,699,390,595 | 19,407,156,953 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 648ac6923f7ea964 | The library cache's packs no longer follow the process hash seed (maxon 178): generated Map and Set writers write in key order, and every settle walk that registers, interns, numbers or fills an array visits its table in key order. Against a control compiler built from the parent commit, run from a sibling directory of equal depth, interleaved, 3 runs, hash seed pinned alike, allocation counts identical across runs: a WARM compile of hello, fannkuch-redux and an HTTPS client allocates 76, 67 and 75 FEWER times and 110,240, 111,216 and 110,704 more bytes (+0.028%, +0.022%, +0.006%); a warm self-compile -12,039 allocations (-0.003%) and +0.002% bytes; a COLD compile that writes every pack +0.24% to +0.59% allocations and +0.22% to +0.63% bytes, one key column per table written. Those figures were taken on the tree before this row's rebase. Read this change from that A/B, not from the deltas this row prints against the row above: those also carry whatever landed between the two rows with no row of its own. | 1,651,860,238 | 1,940,002,339 | 3,209,845,431 | 5,352,383,997 | 10,382,930,995 | 19,594,795,046 |
| 2026-11-17 | /home/user/maxon/maxon-bin/.maxon/maxon (corpus /home/user/maxon/.scale-tmp) | 754a05f72ab7c881 | 5dc9888148ba4686 | #164: a sendable or isolated bound is judged from one index answer (standing, then the share walk), and the conformance pass reaches every instance an instantiation holds in a field, a container or a tuple. Emitted code identical at every rung. Against a compiler built from the parent (taken one commit earlier, on 4bc653c), checkDeclarations reads 962 / 1,012 / 1,112 / 1,320 / 1,720 / 2,528 allocations over (differences doubling: the walk's record per site and its per-pass memo); no other phase moves with the rung. The corpus declares no region bound, so this row shows the walk's fixed price and nothing about a bounded program. | 2,196,636,595 | 2,381,380,583 | 4,474,416,981 | 6,914,296,315 | 13,868,530,387 | 25,181,630,903 |
| 2026-11-17 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | 8d76b31a04c59392 | Generic var bindings own their value through the layout descriptor (maxon 218). The ladder is linear (x1.91 at the last doubling). Against the row above it reads +216 allocations at rung 0 to +4,618 at rung 5 (under 0.004%) and fewer bytes, read the same before and after the final review rounds. There is no same-commit A/B against a control built from the parent, so that delta may also carry commits that landed without a row. | 1,423,058,831 | 1,893,181,178 | 3,011,452,116 | 5,221,654,130 | 9,508,868,569 | 18,514,096,513 |
| 2026-11-17 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | 612bfe9923953f80 | #239: a type parameter meets a region bound only from its owner's where clause, judged once where written. Against a compiler built from the parent (832a0f0), checkDeclarations reads 411 / 437 / 489 / 611 / 819 / 1,253 allocations over at the six rungs (the per-site written-instance pre-pass and mention memo, linear), lowerMaxonToStd 32 over at every rung; no other phase moves with the rung. The corpus declares no region bound. | 1,088,935,791 | 1,445,047,277 | 2,185,974,341 | 3,861,508,596 | 7,656,264,770 | 14,192,525,750 |
| 2026-11-18 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | 449092bf87edde5b | #222: every written `Base with Args`, a nested inline one included, is one instantiation site; the region-bound walks are deleted. Against a compiler built from the parent (fc4055e5b2), checkDeclarations reads 2,475 / 2,583 / 2,783 / 3,209 / 4,009 / 5,635 allocations under at the six rungs (the deleted written-instance walk), signatures 85 / 109 / 157 / 253 / 445 / 829 over (a site filed per nested header, linear), lowerMaxonToStd at most 14 over; no other phase moves with the rung. The corpus declares no region bound. | 1,359,293,735 | 1,859,727,568 | 2,948,349,594 | 5,158,025,234 | 9,653,756,035 | 18,692,676,199 |
| 2026-11-18 | /home/runner/work/maxon/maxon/temp/land-branch/tree/maxon-bin/.maxon/maxon (corpus /home/runner/work/maxon/maxon/temp/land-branch/tree/.scale-tmp) | 754a05f72ab7c881 | b38418c2d6197f8d | #235 H1: the hold of a lending match follows the value. Against a compiler built from the parent (5426e80ac), parse reads 24,102 / 44,731 / 85,870 / 168,005 / 332,155 / 660,328 allocations over at the six rungs (x2 per rung, about +2.2%; the standings, the root walk and the live-name index), signatures 64,134 to 177,408 over, lint:checkUnusedUnexported 462 to 3,717 over; load, merge, insertRangeChecks and loadRuntime read a constant offset from the two compilers' placement (the parent ran from temp/); CPU does not move. The corpus has no lending match on a non-value payload. | 1,393,228,441 | 1,924,546,905 | 2,941,784,256 | 5,152,246,421 | 9,864,512,783 | 19,708,061,356 |
<!-- scale-history:cpu -->

Since the suite was introduced, rung 5 has gone **36,897,948 → 14,509,321 allocations** (−61%) and
**2.86 GB → 1.52 GB** (−47%).

## Exponents — CLOSED 2026-07-14. Kept as history; no longer written.

**The tool no longer fits exponents, and no longer records time at all.** The row below is the only
one that was ever machine-written, and it is left exactly as it was measured. Deleting honestly-taken
numbers to tidy up a format change would be the worst of both worlds; they are simply not extended.

Two reasons it went, and they are the same reason twice:

**The ladder DOUBLES, so the ratio between two rungs already IS the growth.** x2.00 is linear, x4.00
is quadratic — read straight off the allocation counts in the tables above, no fit required. An
exponent could tell you nothing those numbers had not already told you, and it dragged in a residual,
which dragged in a NOISY verdict, which got an exemption written for it so it would stop complaining.
That is optimizing the gauge instead of the engine.

**And time can never be trended.** It is machine-dependent, so a dated column of it compares a loaded
box in July against an idle one in August. The `time /` half of every cell below is a fact about the
machine that ran it. (The compiler still times itself — `--log=compiler:debug` and `--metrics=<path>`
report per-phase milliseconds for one compile, which is where a clock is worth reading.)

What replaced it: `scale-test` prints per-phase **allocations and bytes at every rung**, with the
rung-over-rung ratio beside them. `regalloc:liveness` reads **x2.80** and `regalloc:splitting`
**x2.52** where every other phase sits on **x1.98** — the known-superlinear splitter, visible without
a single fitted number.

| date | change | phase:load | phase:lex | phase:parse | phase:merge | phase:resolveTypes | phase:semanticCheck | phase:lowerMaxonToStd | phase:pruneDeadBlockArgs | phase:elimTrivialBlockArgs | phase:foldConstOperands | phase:sugarGate | phase:isel | phase:regalloc | phase:prologueEpilogue | phase:runtimeAugment | phase:encode | phase:link | phase:writeExe | phase:emitIr | regalloc:criticalEdges | regalloc:blockOrder | regalloc:splitting | regalloc:liveness | regalloc:coloring | regalloc:ssaDestruction | regalloc:rewrite | aggregate |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |

## Notes on the changes

The four earliest rows predate the automated log; their numbers are reconstructed from the diffs in
git, so they are accurate but were not written by the tool. They also predate the exponent table,
which is why it starts empty.

**2026-09-17 — LAND C: `checkUnusedExports` AND `semanticCheck` STOPPED REPEATING WORK WHOSE ANSWER CANNOT
CHANGE.** Host x64-windows, 8 cores / 16 logical. The control is the Land B compiler
(`temp/landc-before/maxon.exe`, which reproduces itself byte for byte apart from its commit stamp); both
compilers built the SAME final source, interleaved run by run in one session, `--metrics` per run.

| run | before total | **after** total | before `semanticCheck` | **after** | before `checkUnusedExports` | **after** |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 36.26 s | **28.37 s** | 6.25 s | **3.03 s** | 4.78 s | **0.59 s** |
| 2 | 36.29 s | **28.18 s** | 6.20 s | **3.02 s** | 4.76 s | **0.57 s** |
| 3 | 36.46 s | **28.30 s** | 6.20 s | **3.00 s** | 4.79 s | **0.57 s** |

**3 of 3 faster in both phases and in total.** All six self-builds are byte-identical, exe and `.mxdbg`.
Allocations, per run and identical across runs: `checkUnusedExports` 14,391,156 / 893.9 MB → **1,033,104 /
53.8 MB**; `semanticCheck` 6,080,004 / 534.3 MB → 6,080,123 / 576.8 MB — the +42.5 MB is the call-site rows
below, one per call op.

*Where each phase went, from `scripts/sample_profile.py` call chains aggregated under the phase:*

- **`checkUnusedExports`: 97% was `collectReferences` re-walking a type's whole field and payload graph at
  every mention** — every `Owner.member` callee, every parameter and return type — each walk with a fresh
  visited set. What one walk credits is a function of the name and the reader FILE alone, and credits only
  widen, so one `(reader, name)` key set per pass replaces the per-walk sets exactly
  (`UnusedExportCheck.creditsTypeNameFirst`). Each file's path text, module directory and library bit are
  taken once (`AuditedFile`), and a declaration already read from outside its subtree leaves `noteRead` at
  once.
- **`semanticCheck`, before (565 samples): `buildStorageProvenance` 43%, `collectProvenanceParamEdges` 16%,
  `checkCalls` 16%, `checkStorageDoors` 13%, `checkServiceRules` 5%.** Inside every provenance walk,
  `traceCall` resolved the callee BY NAME at every call of every pass of every trace — two index `contains`,
  two `get`s, the labels against the parameter names, the runtime rosters' comparisons — and `slotOfThisWalk`
  probed a program-lifetime `Map` every walk had filed into: ≈22% and ≈18% of the phase. Now a body's calls
  are resolved on its first walk into rows keyed by function index and read by position (`CallSites`), by the
  walk's passes and by the edge staging alike, and store slots live in a per-walk table keyed by the whole
  `(address, offset)` key (`StoreSlotTable`). `collectProvenanceParamEdges` re-traced every body with a
  record parameter after the fixpoint; the fixpoint's last trace of a body already read every settled
  summary, so its edges and receiver writes are filed after every trace and that pass only assembles the
  latest (`StagedParamEdges`).
- **After (292 samples): `buildStorageProvenance` 45% (of which filing edges 7%), `checkCalls` 21%,
  `checkStorageDoors` 11%, `checkServiceRules` 10%, `collectProvenanceParamEdges` 0.7%.** No single cost
  centre left is 10% of the phase: `checkCalls` is six per-call checks, the largest (`checkSlottedCall` via
  `immutableIdentityOf`'s binding trace) ≈7%; `checkStorageDoors` is the binding trace itself ≈8%.

*The staged edge log is small, and compacting it costs more than it holds.* MEASURED on this compiler:
3,543 identity rows and 59,230 record rows filed, of which 999 and 22,198 are live — ~2 MB, ~1.3 MB of it
superseded by re-traces. Compacting the log read `phase:semanticCheck` at 6,082,057 allocations / 586.2 MB
against 6,080,706 / 580.1 MB for keeping it whole; releasing it where
`collectProvenanceParamEdges` has read it reads 6,080,388 / 576.8 MB, which is what ships.

*A store-slot table keyed by the address alone is quadratic in a record's field count, and nothing in the
corpus says so.* A body that reaches K fields through one address chains K slots on it and walks the chain
per field. MEASURED on a generated program (one record literal of K record fields plus a method writing K
fields through `self`), `phase:semanticCheck` CPU at K = 100 … 6,400: chained by address 29.7M 23.6M 56.5M
78.3M 208M 601M 2,045M ticks (×2.89 ×3.40 over the last two doublings); keyed by the whole key 21.4M 27.4M
38.6M 61.0M 73.6M 130M 266M (×1.77 ×2.04); the program-lifetime stamped `Map` it replaced 33.5M 32.4M 71.0M
102M 144M 325M 564M. No spec case was added: the curve is what the reading is.

*The ladder* (`scale-test`, 6 rungs, `--repeat=1`, control then change, same session):
`phase:checkUnusedExports` allocations 60,876 … 737,593 → **18,711 … 289,274** (×1.47 ×1.64 ×1.78 ×1.87
×1.93) and bytes 46.8 MB → 16.4 MB at rung 5; `phase:semanticCheck` allocations 100,264 … 2,079,893 →
99,522 … 2,079,267 (×1.64 ×1.78 ×1.88 ×1.93 ×1.97) and bytes 166.7 MB → 171.7 MB. Linear before and after.
⚠ **THE WHOLE-COMPILE TOTALS IN THE ROWS ABOVE MOVED MORE THAN THIS CHANGE DID**: against the Land B row,
rung 5 allocations 90,841,926 → 91,034,773 and bytes 11.283 GB → 11.629 GB, but two spec-only commits landed
between the two rows and a whole-compile total varies run to run with the backend pool's distribution of
functions — the control compiler measured 91,483,681 / 11.654 GB on this session's own ladder. The PHASE
columns are what this change moved.

*The `semanticCheck` bimodality Land B recorded (6.7 vs 8.6 s, identical allocations) did not reproduce.*
Land B's metrics files show its signature: in the slow runs thread CPU ticks rose in proportion to wall
(ticks/ns 3.76–3.77 in both modes, so the thread was running, not descheduled), and ONLY `semanticCheck`
moved — `checkUnusedExports`, `merge` and `regalloc` in the same runs were within noise — while all nine
runs of the serial front end before B4 were fast. Here 0 of 18 `semanticCheck` samples of the control
compiler showed that mode (4 plain probes, 8 profiled, 6 interleaved). Four runs were slower by 12–25% in
`semanticCheck` AND `checkUnusedExports` at once, which is the machine; the three of them that were profiled
split `semanticCheck` across its sub-steps in the fast runs' proportions.

⚠ **A DEBT THIS PASS MEASURED AND DID NOT FIX: `Map.remove` and `Set.remove` LEAVE TOMBSTONES THAT NO LOAD
FACTOR COUNTS.** `ensureCapacity` grows on `count` alone, and a probe stops only at an EMPTY slot, so a table
under insert/remove churn loses its empty slots one at a time and every miss ends up probing the whole
capacity. It is why the store-slot table above is a private chained table rather than a `Map` the walk clears
by removing its own keys. The cure is to count tombstones in the load factor and rehash at the same capacity
when they crowd it; that is a stdlib container change with its own gates, not this land's.

**2026-09-16 — LAND B / B4 OPTIMIZATION PASS: THE PARALLEL FRONT END WAS SLOWER THAN THE SERIAL ONE IT
REPLACED, AND THREE COSTS OUTSIDE THE PARSE WERE WHY.** No `scale-test` row: the subject is the self-compile's
wall time on one host (x64-windows, 8 cores / 16 logical), measured with `maxon build maxon-bin -o … --metrics=…`,
the pre-B4 control (`temp/landb-control-b4/maxon.exe`, serial lex + parse) and this compiler **interleaved run by
run in one session**. Wall and allocations are the metrics file's `total` row; the pool rows are `frontEndPool`
(the driver) against the serial `lex` + `directives` + `parse` rows it replaces.

| run | pre-B4 total | **after** total | pre-B4 lex+dir+parse | **after** `frontEndPool` |
|---|---:|---:|---:|---:|
| 1 | 42.28 s | **38.56 s** | 7.29 s | **2.58 s** |
| 2 | 42.67 s | **39.17 s** | 7.06 s | **2.62 s** |
| 3 | 42.78 s | **39.50 s** | 7.27 s | **2.59 s** |

**3 of 3 faster, −3.5 s (−8%) on the whole compile.** Allocations: pre-B4 285.0 M / 25.39 GB; B4 before this
pass, one diagnostic run, 424.1 M / 33.79 GB with `frontEndPool` at 8.27 s and 46.0 s total; after,
**307.9 M / 26.83 GB**. The self-compile is byte-identical — exe and `.mxdbg` — pinned to one processor against
the default, and against the pre-pass B4 compiler.

**Where B4's 8.27 s went — measured with temporary probes around each step of the driver, then removed:**

| step (main thread unless noted) | before | after |
|---|---:|---:|
| lex drain, 263 files | 345 ms | ~320 ms |
| index copies (`signatures.clone()` + the send's soleness walk), 16 of them, all ahead of the first parse | **5,541 ms / 121.3 M allocs** | 7 of them, ~140 ms each, interleaved with dispatch |
| parse drain: token copies for the sends | 477 ms / 21.2 M allocs | (inside the drain below) |
| parse drain: waiting on workers | 1,776 ms | — |
| whole first-round parse drain | 2,253 ms after the copies | **2,003 ms including the copies** |

1. **Every worker's copy of the index copied every file's token stream.** `ProgramSignatures.declTokenStreams`
   (the streams the constant evaluator reads initializer ranges out of) rode in the index, so each clone copied
   ~every token of the program, and the send's soleness walk then COW-detached each token's text from the shared
   source buffer — three allocations per token, per worker. The streams have no reader once
   `evaluateInitializers` has settled every declaration except the module-init span, which is now recorded on the
   `TopLevelDecl` at the sweep (`initRange`); the map is emptied when the evaluation settles. One copy went from
   ~7.6 M to 1.36 M allocations (940 K clone + 421 K detach).
2. **All copies were taken before the first parse was dispatched**, so the longest file waited for sixteen
   serial copies. A worker now adopts its copy immediately before its own first parse
   (`FrontEndPool.requireAdopted`), so the longest file starts after one.
3. **Sixteen workers could not finish before the longest file did, and each cost a serial copy.** A drain cannot
   end before its longest parse, so the parse uses `ceil(total tokens / longest)` of the pool's workers
   (`parseDrainWorkerCount`) — 6-7 here. The lex keeps the whole pool, which costs no copy.

**What bounded the drain next was ONE FILE, and a pre-existing superlinear term inside it.** Per-job landing
times put `Parser.maxon` (378.5 K tokens, 17% of the program's) last, at 2,400 ms. Pinned to one processor it
parsed in 1,877 ms — **5.0 µs/token, as did `SignatureIndex.maxon` (122 K tokens, 615 ms), against 2-3 µs/token
for every other file.** A pinned sampling profile of that window (`scripts/sample_profile.py`, depth-12 stacks)
put 356 of the 998 parser samples outside the declaration sweep under `Parser.declareSelfFieldAliases`:
every instance method installs every field of its type as an alias and re-resolved each field's type through
`fieldTypeOf` (several name-keyed registry probes) per method, i.e. **fields × methods** — 180 × 2,177 for
`Parser`, 147 × 897 for `ProgramSignatures`. The resolved field types are now memoized per layout for the parse
(`Parser.resolveSelfFieldTypes`); the scope installs per method remain. `Parser.maxon` then landed at 1,690 ms,
the `parse` pool row fell 9.2 → 7.8 s and its allocations 36.3 M → 31.9 M, and the drain now ends with the
workers rather than with one file.

**What is left, and why it is a limit rather than a to-do.** (a) The per-worker index copy (~140 ms, serial on the
main thread) is the price of a PRIVATE index per worker: a parse writes the index and restores it, so a shared
read-only one is a different design. The copy's biggest parts are the overload table and `ParamReassignInfo`
(forward-call edges included). (b) The pooled parse costs **1.37-1.40× the CPU cycles** of a pinned one — `parse`
row 24.0 G ticks at `MAXON_MAX_PROCS=1`, 32.9 G at 8, 33.7 G at 16 (7 parse workers in both) — and a profile
of the parallel window shows the same leaf distribution as the pinned one with no lock or allocator entry
standing out: a hash-probe-heavy workload sharing memory bandwidth, not contention in the compiler. (c) `merge`
reads 2.35-2.40 s against the control's 2.16-2.22 s.

**2026-09-01 — W219: THE DRIVER'S TIMED WAITS BECAME INTERRUPTIBLE. A RUNTIME row, and the FIRST one here
whose subject is LATENCY rather than throughput — read MC1's row below first, because this one is its
mirror image and the two pull in opposite directions.** MC1 removed wakeup traffic; this adds a wakeup
back, on the one path where its absence was a WRONG ANSWER. `scale-test` has nothing to say about either.

**What it is.** `__gt_drive_until`'s netpoll has two arms where the driver has nothing runnable and nothing
to WAIT ON — `awaitOtherM` (another M is executing, no timer) and `sleepwait` (a timer deadline). Both were
`osSleepMs`, which waits on no object and therefore cannot be ended early. They are now one shared park:
publish this driver's owner on its P, step `__sched_parked_drivers` (the `lock xadd` is the Dekker pair's
StoreLoad barrier), RE-TEST the exit condition, then `osWaitHandle` on the P's own wake event with the old
interval as the TIMEOUT. `__gt_runner_done` — the one door every finished green thread and every answered
reply passes through — calls `__sched_wake_parked_drivers(owner)`, which is gated to one load when nobody is
parked.

**The defect it closes is a WRONG ANSWER**, and the reproducer
(`scripts/multicore-stress/awaitany-index-torture.maxon` + `awaitany-index-race.sh`) is committed with it.
⚠ **THE NUMBERS ARE IN `scripts/multicore-stress/README.md` UNDER "THE AWAIT-ANY WAKE READINGS" AND ARE NOT REPEATED HERE** —
the reproducer's rate before and after, the 80 ms variant's latency, the wake-removed control and the
send-and-await wall times. That section exists because the first cut of this change scattered five copies of
those readings and two of them disagreed about which configuration they were quoting.

The shape, without the numbers: unfixed, the driver slept through the reply, its own deadline fired during
that sleep, and `awaitAny` then answered the promise that finished SECOND; fixed, the select is clean at
every processor count. Removing only the WAKE — keeping the interruptible wait — puts the reproducer back in
the red, which is what says the signal rather than the wait primitive is the fix. And the throughput effect
is the opposite sign from what an added wakeup suggests, by a factor of sixty: `Sleep(1)` returns on
Windows' scheduler tick, so every await in a send-and-await loop paid one, with process CPU near zero in
both arms — the before arm's wall time was spent NOT RUNNING.

**CPU: free at this resolution, and that is TWO interleaved sessions plus a null control each time.**
`service-torture` at 480,000 messages (`rounds = 40000`), the same `GetProcessTimes` harness MC1's row
describes, medians of 5 and of 7 at `MAXON_MAX_PROCS=16`: session 1 reads **before 812 → after 891** and
session 2 **before 969 → after 844** — the sign FLIPS, which is what a reading inside the band looks like.
The null controls (same bytes in both arms) read **1016 / 938** and **906 / 938** in those same sessions, so
the band on this box is ±8% and both real readings sit inside it. N=1 is **172 both ways** — the control,
since one processor never parks a driver against another M — N=4 reads 750 → 734, wall is 270-275
throughout, `steals` 139k, and `aggregate=5226680` is byte-identical across all 48 runs at exit 42.
⚠ **`service-torture` DOES NOT REACH THE REPLY PATH** (SV1 sends are fire-and-forget, so no reply cell is
ever completed), which is exactly why the second corpus above exists and why its numbers are the ones that
bound the added cost.

**What it costs, stated as code rather than as a number.** One `.data` word (`__sched_parked_drivers`,
`atomicStep`), one P field (`POffParkedDriverOwner`), a load-compare-branch at the tail of
`__gt_runner_done`, and — only when a driver is actually parked — a walk of `__sched_procs` comparing one
word per P. The `.data` word moves the `data {` section of every green-thread golden in the corpus: **331
fragments re-minted across 51 filtered batches**, all of them one label at one offset, and a full run
afterwards reports none still differing.

⛔ **ONE BLIND SLEEP IS KEPT ON PURPOSE, AND IT IS THE DEADLOCK DETECTOR'S.** `confirmQuiet`'s not-proved
edge (`GtRuntime`'s `confirmWait`) still calls `osSleepMs`, because `DeadlockConfirmPolls` was bisected
against that call's real ~35 ms TICK and an interruptible wait there could let sixteen consecutive quiet
polls elapse in microseconds — exit 92 on a live program. It also buys nothing: that edge is reached only
when no M is executing and there is no timer, no parked child and no read in flight, so no party exists that
could signal it. The constant's *"re-bisect it if the poll changes"* is discharged by not changing the poll.

⚠ **arm64-macOS IS CROSS-COMPILED AND DISASSEMBLED, NOT RUN** (Windows host), and it is the lane where the
ordering matters most. The park reads `str x24, [x22, #0xc0]` (arm the slot) → `ldaxr`/`add`/**`stlxr`** (the
gate step, whose STORE-RELEASE is the barrier x86 gets from the `lock` prefix) → `ldr x0, [x19, #0x10]` (the
exit re-test) → `_mrt_darwin_wait_one` on `#0x38` → the atomic decrement → `str xzr, [x22, #0xc0]`.
`__sched_wake_parked_drivers` lowers to the gate load, the bound hoisted out of the loop, `#0xc0` compared
per P and `_mrt_darwin_event_set` on `#0x38`. A census of the emitted image finds **exactly one
`sleep_ms` per drive loop** — the three `confirmWait`s — and none anywhere else in the driver.

**2026-09-01 — MC1: SPINNING-M ACCOUNTING. A RUNTIME row, not a compiler one — no `scale-test` numbers
exist for it and none should be looked for.** `scale-test` measures the COMPILER compiling; this change is
in the scheduler the compiler EMITS, and its subject is a program with twelve services and half a million
messages. The instrument is `scripts/multicore-stress/service-torture.maxon` scaled to 480,000 sends
(`rounds = 40000`), driven by a PowerShell harness that reads **process-wide CPU off `GetProcessTimes`**
(`TotalProcessorTime` / `UserProcessorTime` / `PrivilegedProcessorTime`) rather than a wall clock, with the
two binaries **interleaved rep by rep in one session**. Medians of 3 reps, all times in ms:

| `MAXON_MAX_PROCS` | | CPU | user | kernel | wall | steals |
|---|---|---:|---:|---:|---:|---:|
| 1 | before | 172 | 125 | 47 | 176 | 0 |
| 1 | **after** | **156** | 125 | 31 | **168** | 0 |
| 4 | before | 1516 | 766 | 781 | 604 | 443,053 |
| 4 | **after** | **797** | 406 | **297** | **251** | **120,801** |
| 16 | before | 3172 | 1172 | 2000 | 1244 | 812,867 |
| 16 | **after** | **859** | 531 | **281** | **269** | **143,229** |

**At sixteen processors: −73% CPU, −86% KERNEL, −78% wall, −82% steals, and the aggregate byte-identical
at every count.** The wall gap against one processor closes from ×7.1 to ×1.60. ⚠ **THE NOISE BAND ON THIS
BOX IS ±5-10% ON CPU AND 25-30% ON WALL**, which is why wall is reported but never argued from; every
number above is outside the CPU band by an order of magnitude, and the N=1 row — unchanged, as it must be,
since one processor reaches none of this code — is the control.

**What it is.** Go's `sched.nmspinning` (`proc.go:3228`), ported with its *"delicate dance"*
(`proc.go:3638-3673`): a publisher that sees an M already looking for work skips the wakeup entirely, and
an M going non-spinning decrements FIRST and re-checks every source afterwards. Before it, every publish
`SetEvent`ed an idle M and the woken M found the queue already drained as often as not — one kernel
round trip per message, on work finer-grained than the round trip.

**What it is NOT: the lock — and that reading is INHERITED, not MC1's.** The measure-first pass that
preceded this change built an ablation with `emitSchedLockEnter`/`Leave` emptied — no scheduler lock at
all, the ceiling any lock work could reach — and read **−5.7%** of total CPU at N=16 with the kernel column
barely moved (1953 → 1844), that build exiting 101/139 at N≥2 as the positive control that the lock is
load-bearing. MC1 did not re-take it and the ablation is not committed; it is written down here because it
is the reason the lock was not what got changed.

**Sabotaged, on the column that discriminates.** With the reservation's give-back deleted (one line), the
count leaks on the first exhausted scan and no publish ever wakes anybody again: `steals` reads **12 at
`MAXON_MAX_PROCS=2` and 21-30 at 4, against ~79,000 and ~120,000** with it, the workers sitting out their
park timeouts. ⚠ It is invisible at N=16, and `pin-matrix.sh` does not catch it either — `steals=12`
satisfies its `steals > 0` family assertion. The steal COUNT is the instrument, not the family.

**Two things were measured and deliberately NOT built, and the numbers are the reason.**

- **Go's `pidleget`/`pidleput` idle-P list (`proc.go:7425`/`7454`).** An instrumented build counted every
  `idleFlag` load in the wake scan: **108,322 for the whole 480,000-message run at N=16** — FEWER than the
  **298,552** at N=2, because more processors means the first idle P is found sooner and the gate
  suppresses more calls outright. Against 797-953 ms of CPU an O(1) list can save single-digit
  milliseconds, and it would have to buy them with a lock-free stack whose ABA argument is harder than the
  `idleFlag` protocol it replaces — on the one path that deliberately runs with the run-queue lock
  RELEASED, because that release is the StoreLoad fence.
- **`runnext` (`POffRunnext`, reserved since W212).** Whether the compiler's cooperative model makes Go's
  no-`sysmon` objection inapplicable was settled by a probe rather than by argument: one program, two
  compilers, `MAXON_MAX_PROCS=1` — shipped compiler runs the bystander FIRST on 3 of 3, an experimental
  `runnext` runs it LAST on 3 of 3, after all 4,000 bounces. The 61-schedule fairness check does not rescue
  it: it consults the GLOBAL queue, and the starved thread is in a P's LOCAL RING. ⇒ **the slot was built at
  L8 with a bound the probe's reading forced** (`SchedRuntime.RunnextStreakLimit`): the monitor cannot break
  a pair whose turns contain no frame-reserving function, so the ring gets the same 61-schedule guarantee the
  global queue has. The probe's measurement now lives in
  `specs/sched-runqueue.md`'s `a-runnext-ping-pong-pair-cannot-starve-a-bystander`.

**RE-MEASURED AT MC1's REVIEW, WHICH FOUND A STRANDED CREDIT AND CLOSED IT — AND THE NUMBERS DID NOT
MOVE.** An M that parks publishes `idleFlag = 1` before its re-search; a waker can win that flag and hand
the P a credit in the gap, and if the M's OWN re-search then succeeds it used to run a green thread with
that credit standing on its P — so the gate above wakes nobody for the whole duration of that thread while
nobody is searching (self-healing at the M's next search, or at `ParkTimeoutIdleMs`). Go calls
`resetspinning` before `execute` and does not have the window; `wredeq` now releases through the same CAS,
which steps by zero where no waker intervened. **It was MEASURED, not argued**: a probe build counting the
reclaim reads **5-16 occurrences per 4,800-message run of `service-torture` at N ∈ {2, 4, 12, 16}**, and a
second probe that only READS the word in the unfixed build agrees to within a few counts, so the fix fires
on essentially every occurrence the old code stranded.

The A/B above was then re-taken against the fixed binary, same harness, two interleaved sessions on one
box — medians of 3 and of 5. At N=16 it reads **CPU 891 → 812 (3 reps) and 953 → 922 (5 reps)**, at N=4
**703 → 766 then 750 → 656** — the N=4 sign FLIPS between sessions, which is what a reading inside the
±5-10% band looks like — and N=1 is 172 both ways, the control. `aggregate=5226680` is byte-identical
across all 32 runs and the exit code is 42 throughout. ⇒ **the fix is free at this resolution**, which is
what one `lock cmpxchg` on a path taken a few thousand times in half a million messages should be.

**What still costs, and it is not what an idle-P list would fix.** The residual at N=16 is ~640 ms of CPU
over the one-processor run, and it grows only mildly with the count (734 → 953 ms from N=4 to N=16 while
`numProcs` goes ×4). The work-conservation hand-off — an M that finds work waking another, Go's
`resetspinning` → `wakep` — is a third of it: deleting it reads **625 ms against 922 at an identical wall
and MORE steals**, and it is kept anyway, because what it buys is bounded by `ParkTimeoutIdleMs` and a
bursty producer that goes quiet would otherwise wait 100 ms for its second M. That trade is the next
thing to measure here, and it needs a LATENCY corpus `multicore-stress/` does not have.

**2026-08-11 — CORPUS CHANGE, NO ROW: the scaling corpus grew one statement per SCOPE-FILLER LOCAL, so
rows above this line are not comparable term for term with rows below it.** The `var-should-be-let` spec
port made E3077 (a `var` that is never reassigned) a compile error, and `ScaleCorpus.fillerLocalsDecl`
emitted exactly that shape — the whole ladder stopped compiling, reported as a BROKEN RUN. The filler MUST
stay a `var` or the V dimension it exists to grow disappears (a `let` leaves the parser's mutable-var set,
which IS the O(V) cost), so each filler is now declared empty and assigned (`var lN = 0` / `lN = a + N`)
instead of initialized in one statement. Values, the witness, the knob and the mutable-var count are all
unchanged; the SOURCE and the statement count are not.

No row was appended, deliberately: a row minted across a corpus change measures the instrument and the
compiler at once and can be attributed to neither. The last rows against the one-statement filler are
ARR1/ARRR/ARRG/ARR3a-c (2026-08-11); the next row minted after this note is the new baseline, and a reader
comparing across this line is comparing two different ladders. The tip was read at the port (6 rungs,
`--repeat=1`) and every phase is x1.9-2.0 across a doubling ladder — `phase:parse` x1.94 allocations and
x1.89 CPU — so nothing about the new rule bends a curve; the numbers simply start from a different place.

**2026-08-07 — W41 optimization pass. NO CHANGE SHIPPED, and this note is the result.** No row was
appended because nothing moved the corpus ladder: the pass measured the three constant factors W41's
implementers flagged in words, plus the paths the generated corpus structurally cannot reach, and
every one of them is already linear. It also found two PRE-EXISTING defects, both confirmed against a
pre-W41 build made like-for-like in the same directory. Recorded here because the measurements exist
and would otherwise have to be re-taken.

*The three flagged constant factors — all measured, none worth changing:*

- **The inert `__retain_type_param` on a trivial instantiation costs NOTHING MEASURABLE, so the
  whole-program prune pass that would remove it should not be built.** A/B of the same program written
  generically (`Holder with Integer`, whose `entryAt` builds a `(Element, Integer)` tuple from a
  borrowed opaque, and whose emitted IR was confirmed to contain `x64.callDirect
  __retain_type_param`) against its concrete twin, **20,000,000 executions of that site**: generic
  1147 / 1166 / 1162 ms, concrete 1175 / 1147 / 1179 ms. The generic is not slower — the difference is
  inside noise and the sign favours the generic. Code size 6,012 vs 5,876 bytes, and that +136 is an
  UPPER bound because it also carries every other generic-path difference, not just the call. A
  descriptor word of 0 makes the callee a load, a test and a return, and 20M of them do not show.
- **`substituteInstanceArgsThrough`'s new per-argument interner probe is two O(1) non-allocating
  operations.** `TypeNameInterner.nameOf` is `names.get(id)` — an array index handing back the interned
  `ByteArray`, no copy — and `isTupleTypeName` is a 7-byte prefix compare. Both run only for a
  `structRef`-tagged argument. On `genopaquefields.sh` (25→400 units) `phase:semanticCheck` is
  1.0 / 1.6 / 2.8 / 4.9 / 10.4 ms, ratios ×1.60 ×1.75 ×1.75 ×2.12 — linear.
- **`closeDestructorNeeds` is NOT O(referenced cascades × instances); that premise is stale by one
  refactor.** The shared `CascadeWorklist` (`Compiler/Runtime/CascadeNeeds.maxon`) registers each node
  once and expands it at most once, so the closure is O(types + instances + fields), and it early-outs
  entirely when nothing drops. Measured on `genopaquefields.sh`: `phase:deriveRuntimeNeeds`
  allocations 6,119 / 7,899 / 11,415 / 18,447 / 32,473 at 25 / 50 / 100 / 200 / 400 units — a per-unit
  delta of **71.2, 70.3, 70.3, 70.1**, dead flat. Listing `Map.maxon` added a constant number of nodes
  to a linear registration; it multiplied nothing.

*What the corpus cannot see, measured directly (`stdlib/Map.maxon`'s own algorithms are now in a user
program's hot path for the first time):* `Map with (Count, Count)` built, looked up and iterated at
25k → 400k entries runs 91 / 118 / 159 / 266 / 500 ms wall; net of the ~60 ms fixed process cost that
is ×1.87 ×1.71 ×2.08 ×2.14 per doubling — **linear**. `findSlot`'s probe, `grow()`'s amortized rehash
and `ensureCapacity`'s 75% load factor all behave; final capacity is within 2× of entries, which is
the doubling table's expected slack and not a growth term.

### ⛔⛔ Measured debt found by this pass — PRE-EXISTING, both confirmed against a pre-W41 build

- **A BORROWED OPAQUE `T` HANDED TO A SELF-SIBLING'S PARAMETER ESCAPES THE ARRAY MOVE-IN DOOR
  ENTIRELY, AND `stdlib/Map.maxon` DOES EXACTLY THAT.** The refusal is intra-procedural: it demands the
  value at the store be owned, a parameter answers `valueIsOwnedHeap` true, and nothing checks the
  caller. `Map.grow()` → `insertAtSlot()` is one such hop, so **a `Map` with any managed column double
  frees every entry the moment it crosses its load factor** — `Map with (String, Count)` prints the
  right answer at 12 entries and exits 139 at 13. Reproduced with a 45-line generic holding no `Map` at
  all, on BOTH binaries, so the compiler defect predates W41 — but the same program is **exit 0 at
  128,000 entries** on a pre-W41 build, whose synthesized `Map` had no such body, so **W41 regressed the
  reachable set**. Suite 4769/0 over it: no spec case builds a managed-column map past the load factor.
  Full diagnosis, the reproducer and the cure W41 itself already built (`retainFunc@64` +
  `coOwnBorrowedOpaqueForConsume`, which the field-store door takes and this door does not) are in
  `Parser.referenceBorrowedOpaqueElement`'s header (that door was `requireOwnedOpaqueElement` when this row
  was written; W60 renamed it when the borrowed store stopped being a refusal). **This is a live miscompile,
  not a perf note.**
- **AN INSTANCE ARGUMENT TREE THAT IS A SHARED DAG MAKES `phase:signatures` EXPONENTIAL IN LINES OF
  SOURCE** (`genshareddag.sh`). `typealias P<k> = Pair with (P<k-1>, P<k-1>)` gives the deepest alias a
  structural mangled name of 2^k characters. `phase:signatures` bytes at depth 18 / 20 / 22:
  **36,156,421 → 139,977,003 → 555,220,169**, i.e. **×2 per ADDED LINE**, and CPU 180.4 → 620.9 →
  2410.8 ms (97.4% of the compile at depth 22, on a 31-line file). The `control` mode — same
  declaration count, same instance count, byte-identical allocation counts (31,441 / 23,514), second
  argument a leaf instead of the shared alias — is **1,557,391 → 1,584,775 bytes, dead flat**, which is
  what isolates it to name LENGTH over a shared DAG rather than to a walk. Allocation COUNT is flat in
  both modes; only bytes move. Depth 25 is ~4.4 GB, past the 1.7 GB budget. W41 is exactly flat against
  it (+~250 KB at every depth, independent of depth — the listed module's own constant). **Re-measure
  trigger:** any machine-generated or deeply-composed generic type, or a program that hits the memory
  budget in `phase:signatures`. **Named cure:** the digest that tuple names already use
  (`__Tuple2.Tfcd8090be60770aa.…`, W14) applied to generic-instance mangling.

### ⛔⛔ Measured debt found by the spec-port optimization pass (2026-09-04) — THREE terms. The first two predate this change; the third is a PRE-EXISTING gate whose cost this change newly EXPOSES, because the union `.clone()` door added here routes it through an allocating classifier.

Found by hand-built ladders written to fill the blind spots the 2026-09-04 row above states, on the tree
binary at `maxon-bin/.maxon/maxon`. Every ladder DOUBLES, so the ratio between consecutive MARGINAL
costs (the delta a rung adds over the one below) is the growth: ×2 linear, ×4 quadratic. Every ratio below
is that marginal ratio unless it says otherwise. Allocation counts reproduce byte-for-byte across runs; CPU
is a single sample and moves a few percent.

- ✅ **FIRST, WHAT IS NOT DEBT — the two blind spots that row states are now MEASURED, and both are
  LINEAR.** A ladder of `t = t + Helper.f(3)` statements (N = 1k/2k/4k/8k) puts `phase:parse` marginal
  allocations at **+101,074 → +202,074 → +404,075** — ×1.999, ×2.000, i.e. a flat **101 allocations per
  added statement**, of which **81** is the qualified-static-call's own premium over the same statement
  written `t = t + 3` (a free call's premium is 49; the no-call floor is 316,865). A ladder of
  `let p = async H.bump(1); t = await p` against the identical ladder written `async bump(1)` puts the
  QUALIFIED-spawn premium at **+9,808 / +19,558 / +39,058 / +78,058 allocations — exactly 39 per site,
  flat at every rung**. ⇒ The two boxed unions the resolution split mints per qualified call
  (`CompilerOwnedStaticSurface`, `QualifiedStaticCallee` — a payload-free arm of a boxed union still
  heap-allocates, which is what `ArgLabelRule`'s header measures) are **2 of 81, and constant**. A ladder
  of `let ops = [Op.add(k), …]` (N = 250…2000) puts `phase:signatures` marginal allocations at
  **+13,002 → +26,004 → +52,004**, ×2.0000 twice.

- **`async`/`await` PARSE IS QUADRATIC IN SPAWN SITES PER FUNCTION.** Ladder: N × (`let p = async
  bump(1)` + `t = await p`) in one `main`, N = 250…4000. `phase:parse` allocations **924,089 →
  1,856,987 → 5,416,231 → 19,300,169 → 74,107,828**, marginal **×3.82, ×3.90, ×3.95** — converging on
  4.00 from below, so quadratic with no ambiguity. `phase:parse` CPU **52.9M → 102.1M → 438.6M →
  2,857M → 21,895M** grows FASTER still, marginal **×6.8, ×7.2, ×7.9** (≈ N^2.95); whether that third
  power is a second nested walk or the memory pressure of 74M allocations is not established here. At
  N = 4000 an **8,000-line file takes 22.8 s to compile, 21.9 s of it in parse** — against ~170 s for
  the whole 200k-line self-compile. **TWO HYPOTHESES RULED OUT BY CONTROLS on the same ladder shape:**
  it is not the LOCAL COUNT (N plain `let p = bump(1)` bindings is ×2.00, ×2.00 — dead linear) and it
  is not the OWNED-BINDING POPULATION (spawning N times into ONE reused `var p` gives ×2.92, ×3.57
  total — the identical curve), so the cost is per SPAWN/AWAIT SITE and not per live value. NOT
  attributed to a line: `recordAsyncSpawnSite`, `markValuePromise`, `pendingTempDrops` and
  `GenericInstanceRegistry.intern` are each O(1) per site, so the walk is elsewhere in the async
  emission. **Re-measure trigger:** any function with more than a few dozen spawn sites — a generated
  fan-out, a service dispatcher, a parallel driver.

- **N OWNED MANAGED BINDINGS IN ONE FUNCTION MAKE `phase:parse` CPU QUADRATIC** while allocations stay
  linear — the allocation-free cost class the CPU column exists for. Ladder: N × (`let s = mk()` at
  `String` + a use), N = 250…2000. Allocations **378,604 → 471,106 → 664,078 → 1,070,608** (marginal
  ×2.09, ×2.11) against CPU **28.9M → 38.1M → 72.0M → 198.5M** (marginal ×3.68, ×3.73). Reproduced on a
  second run to ±7% CPU with byte-identical allocations. ~18× smaller than the async term at equal N.

- **THE `.clone()` GATE IS A FULL TYPE-GRAPH WALK PER SITE, AND THE NEW UNION DOOR MAKES IT VISIBLE IN
  ALLOCATIONS.** `ProgramSignatures.aggregateSupportsDeepClone` builds a fresh `ClonerSet` and walks the
  whole reachable graph at EVERY source `.clone()`, so the cost is O(sites × graph). On the STRUCT side
  the per-field probes allocate nothing, so the memory columns read linear (marginal ×2.05, ×2.05 for
  N fields × N clone sites) while parse CPU bends (marginal ×3.68 at C = 100→200). On the UNION side
  both walks that run per site — `unionPayloadsSupportDeepClone` and the new
  `Parser.requireUnionHoldsNoGreenThread` — call `classifyUnionPayload` once per payload, which returns
  a BOXED union, so the same product is quadratic in ALLOCATIONS: marginal **×2.96, ×3.30, ×3.58, ×3.76**
  over C = 25…800 cases × C clone sites. **Named cure:** memoize `aggregateSupportsDeepClone` by aggregate
  name at its FRESH-`visited` entry ONLY — never in `aggregateNameSupportsDeepClone`, whose answer is
  computed under the cycle-break assumption that a name already in flight is clonable and is therefore not
  a stand-alone truth. The green-thread walk needs an answer of its own, because it also carries the
  float-payload refusal and must keep throwing at every site.

- ✅ **THE CURE ABOVE IS IMPLEMENTED — BUT NOT AS NAMED, BECAUSE THE NAMED SHAPE WAS MEASURED AND DOES NOT PAY
  (2026-09-12).** Two things were wrong with the deferral. **First, the bound.** It was *"the population is
  bounded to the point of being empty — 122 `.clone()` sites in the whole compiler + stdlib"*. `.clone()`
  tokens are not the population: the same gate is asked by `Parser.coOwnConcreteRecordForSink` →
  `valueIsAnImageableDeepBox` → `structBoxIsImageableWithSlots` → `structBoxHasADeepCloner`, **once per borrowed
  struct value that reaches a durable sink** — every consumed argument, field store and element push over a
  struct with a container or nested-struct field and no `String` field. **Second, the memo is not simply
  sound.** `instanceGraphSupportsDeepClone`’s trivial-element arm reaches `containerOpaqueElementCanBeManaged`
  → `anyInstanceTypeArgHasKind` → `instanceWithTypeArgKind`, which SCANS `instancesOfBase` and skips
  speculative rows — and `Parser.internGenericInstanceOf` mints rows and clears speculative marks DURING
  parsing. For a name whose graph reaches `Array with <a bare type parameter>` the true answer moves between
  two asks, so an unguarded memo freezes the wrong one: a spurious E2015, or a `direct` stamp whose cascade
  cannot be built.
  **Ladder: `tests/ladders/genclonegate.sh`** (`<sites> <fields> <gate|control>`; `control` appends a `String`
  field, which classifies `notImageable` and short-circuits the `and` before the walk, so the DIFFERENCE
  between the modes is the walk alone). MEASURED x64-windows, interleaved in one session, `phase:parse`:

  | reading | no memo | memo + REGISTRY-REVISION drop | memo + READ flag |
  |---|---|---|---|
  | gate−control allocations, sites 100·200·400 @ fields 8 | 2,686 · 5,378 · 10,803 | 3,999 · 7,991 · 16,016 | 1,694 · 3,386 · 6,811 |
  | gate−control CPU ticks (min of 3), fields 8·64·256 @ sites 400 | 13.5M · 115.0M · **405.4M** | 20.8M · 97.1M · **441.0M** | 9.6M · 21.0M · **−24.6M** |

  ⇒ **A REVISION COUNTER ON THE REGISTRY, DROPPING THE MAP WHENEVER IT MOVES, IS CORRECT AND WORTHLESS.** The
  registry is edited continuously through parsing, which is the same phase the gate is asked in, so every ask
  finds the map empty and pays the walk PLUS the re-creation: **40 allocations per site against 27 with no memo
  at all**, and 441M ticks against 405M. It was implemented, measured, and removed.
  ⇒ **WHAT PAYS IS REFUSING TO CACHE THE VOLATILE ANSWERS RATHER THAN CHASING THEM.** The two doors that read
  a row SET — `instanceWithTypeArgKind` and `genericTypeIsInstantiated` — mark the walk in flight, and only an
  unmarked walk’s answer is kept. Nothing that survives can go stale, so nothing has to be invalidated. The
  graph term is then gone: at 400 sites over a 256-field graph the gate cost **405M ticks, 70% of the whole
  `phase:parse`**, and the two modes now differ by less than the noise band (the delta is NEGATIVE).
  ◑ **A RESIDUAL IS MEASURED AND LEFT: 16.9 allocations per site**, and it is `managedNameCascadeStrategy`,
  the OTHER half of `structBoxHasADeepCloner` — it mints a `__clone_<T>` symbol ByteArray per ask. It is flat
  in `fields` in both columns, which is what says it is the symbol mint and not a graph walk. **Named cure:**
  memoize the per-name strategy on (name, asElement, action), which `structBoxCloneCallee` would share.

- ⚠ **AND THE STANDING INSTRUMENT CANNOT SEE ANY OF THE THREE, FOR ONE STRUCTURAL REASON: `ScaleCorpus`
  GROWS THE NUMBER OF FUNCTIONS, NOT THE SIZE OF ONE.** Every term above is quadratic in a per-FUNCTION-
  BODY population — spawn sites, owned bindings, clone sites — so a ladder that doubles the function
  count at fixed body size reads Δ0 through all of them, in every column it has. That is the
  `floatSpill` knob = 4 lesson in a second dimension: there the knob was too small, here the ladder
  grows the wrong axis. A DEPTH knob — one function whose BODY doubles with the rung — is what would
  make these measurable without a hand-built ladder.

**A name is a slice of the source, not a heap String.** By far the largest win so far.
Token text stopped being a heap `String` and became a zero-copy `ByteArray` slice into the source
bytes already in memory. Note the *shape*: rung 0 fell 14% but rung 5 fell 43%. That did not shave a
constant factor, it bent the curve.

**A byte string literal IS a ByteArray, and may be a global.** A bootstrap fix, not a
compiler optimization. `b"..."` at module scope resolved to an auto-created `__Array_i8` rather than
the stdlib `ByteArray`, which forced byte constants to be rebuilt per occurrence inside accessor
functions. The measurable win is small; the point was making the lexer's keyword table a byte-literal
map at all.

**For-in over an Array is an index counter.** `for x in arr` no longer allocates an
iterator object (a heap `ArrayIterator` wrapping a heap cursor). It lowers to an integer counter over
the backing buffer, in the parser, where the loop is built — replacing a post-monomorphization pass
that pattern-matched the CFG back into a loop and bailed on exactly the loops a compiler actually
runs (arrays of ops, blocks, tokens, strings).

**`EnumDummy` — a `try_call` on an associated-value enum stops allocating a placeholder.** The
biggest single win in the table: −24.6% of *all* allocations at rung 5. The bootstrap lowered a
throwing call returning a union into a heap-allocated dummy enum, a `select` between it and the real
result, and a decref of whichever lost — because a `try_call` returns null on the error path and the
lowering believed scope cleanup needed a real rc=1 allocation to decref. It never did: scope-end
cleanup already emits a null-GUARDED decref, and every managed slot is zeroed on function entry, so a
null slot is already the well-defined "nothing to release" case. On the success path the dummy was
allocated, increffed, decreffed and freed **without ever being read**. Null is what absent means, and
storing it is now the whole lowering.

The dummy was also *leaking* on the error path (see below), so this is a correctness fix wearing an
optimization's clothes.

**2026-07-16 — bootstrap constant resolver, not the compiler: no table row moved, and none could.** This
change is in the **C# bootstrap's** cross-file top-level constant resolver, which `scale-test` does
not measure — the instrument compiles generated programs with **The compiler**, and the compiler was rebuilt
byte-for-byte identically by the patched bootstrap (sha256 `1062b0d…`, forward *and*
`MAXON_SOURCE_ORDER=reverse`). The subject of every row above is unchanged, so there is nothing for
the tool to record. (On this arm64-macOS host the instrument cannot run at all: the compiler's M1 backend
allocates for x64-windows only, so `RegisterAllocator.maxon` panics on the host arch — orthogonal to
this change.)

The regression it fixes was real and superlinear. The rung made cross-file
constant resolution order-independent by folding every reference against a **whole-program-visible**
list of constant declarations; `EvaluateConstant` looked a name up in that list with a linear
`FirstOrDefault`, once per reference — **O(references × constants)**, quadratic in a constant-heavy
project. Measured on a generated corpus of N cross-file constants with `--timing` (the bootstrap's
own per-phase instrument, since `scale-test` measures the wrong compiler here), the `preScan` phase
grew **×4.2 per doubling** at N = 2000→4000 (39 → 164 ms) — a clean quadratic. Replacing the scan
with a name→decl dictionary built once per file (first-wins, so a file's own declaration still
shadows a foreign one of the same name) makes each lookup O(1): that same step is now ×2.4 (15 → 36
ms) and the dominant term is gone. The O(files × constants) that remains is the *same* class as the
pre-existing `SeedFromModule` seed this diff never touched — sub-millisecond at the ~600-constant
scale of a real self-build, and quadratic before this rung too.

**2026-07-17 — the perspective-fold's cache was PER-PARSER, so a foreign perspective was rebuilt in
every parser that read it. No table row moved.** The follow-up folds each
top-level constant in its DECLARER's perspective, resolving that file's private aliases; a foreign
perspective is built by `ConstantDeclSetFor(filePath)`, which scans the whole-program declaration list
once and memoizes the result. The memo was an **instance field** (`_constantDeclSetCache`), and a fresh
`Parser` is created for every file in every pass — so the SAME declarer's perspective was rebuilt once
per parser that folded one of its constants, across both the PreScan and Parse passes. On a deep
cross-file constant chain folded in a seeding-defeating order (which is exactly what
`MAXON_SOURCE_ORDER=reverse` exercises) the cascade re-derives each perspective at every level of every
parser: total perspective-build work grew **super-quadratically**, above the pre-existing and accepted
O(files × constants) baseline.

Measured with a temporary deterministic counter (perspective builds, and decls scanned across them —
exact, load-independent) on a generated chain of N single-constant files, `MAXON_SOURCE_ORDER=reverse`:
builds grew **×2.5–3 per doubling (~N¹·³)** and total decls scanned **×~4.5 (~N²·¹⁶)** — F, the number
of distinct perspective demands, was *larger than the file count* because the cache did not dedupe
across parsers. The fix threads ONE cache through every parser of a compilation
(`Compiler.CompileSources` owns it; scoped to the call, not static, so a reused module — the LSP's
cached stdlib module — never serves a stale set). After it: builds are **exactly linear (×2.00 per
doubling, one build per file)** and decls scanned is **×~4 = O(N²)**, the baseline class restored. At
N = 3200 that is 71.1M → 10.4M decls scanned (**6.85×** less), and reverse-order `preScan` wall-clock
went from **4.56× the parent at N = 3200 to 1.97×** — a bounded constant factor over the parent's own
O(files × constants), where before the gap *widened* with N.

It was a **latent** superlinearity, not a live regression: on realistic input the whole path is inert —
the stdlib (~600 constants) does **0** perspective builds and a real `maxon-the compiler` self-build does **2**
(816 decls scanned), because real cross-file constant references are shallow and mostly fold from a
value already seeded by their declarer. Behaviour is byte-identical: **3041/3041** C# spec tests pass
forward AND `MAXON_SOURCE_ORDER=reverse`, `git status specs/ specs/` empty (codegen unchanged),
the compiler self-build is bit-for-bit `1062b0d…` in both orders, and the three perspective/collision
reopen behaviours hold both ways (`cross-file-exported-reads-own-private` → 42,
`cross-file-exported-cast-to-own-private-alias` → 42, `cross-file-private-constant-name-collision` →
**122**, not 42). No run exited 101. (`scale-test` measures the compiler and cannot run on this arm64-macOS
host anyway — the bootstrap's `--timing` plus the temporary build counter are the right instruments
here, as with the entry above.)

**2026-07-18 — the arm64 encoder stopped building a `RegisterFile` per register operand.**
`scale-test` could not measure this: its corpus is heap/struct/global-heavy and the arm64 M1 backend
panics at `osAllocPages` on rung 0, so the ladder never produces arm64 data on this host. Measured
instead with `--metrics` on a synthetic 200-function scalar module (~36,800 ALU statements, which the
arm64 backend *can* emit), before vs after:

| phase | allocs before | allocs after | bytes before | bytes after |
| --- | ---: | ---: | ---: | ---: |
| encode | 123,130 | 10,913 | 2,636,989 | 841,517 |
| total | 1,527,795 | 1,415,376 | 115,908,333 | 114,109,634 |

**−112,217 allocations in the encode phase (−91%), and the total delta (−112,419) is the same number**
— so essentially every allocation removed was in the encoder. The cause: `arm64RegNumIsGpr` (the class
test every colored operand goes through, via `arm64GprField`/`arm64FpField`) read the GPR/SIMD boundary
as `arm64RegisterFile().firstVector`, **constructing a throwaway `RegisterFile` heap object to read the
compile-time constant 31** — once per register operand of every op, i.e. O(ops) pure-waste heap
objects. The x64 side never had this: `regClassOf` reads the `FirstXmmRegisterNumber` constant directly
and its comment says it does so precisely to avoid building a `RegisterFile` on the encoder's
per-register path. The fix names the arm64 twin (`Arm64FirstVectorRegister = 31`), so `arm64RegisterFile()`
and the encoder share one home for "31" and the hot path allocates nothing (the two non-hot per-function
readers, `arm64CallerSavedMask` and `arm64UsedCalleeSaved`, read the constant too). It is a constant-
factor win, not a bent curve — the count is still linear in ops — but the constant was ~110k objects a
scalar module. Codegen is byte-identical (the module emits the same 154,464 code bytes before and after;
`git status specs/fragments/` empty, so both the x64-windows and arm64-macos goldens are
untouched); the arm64 suite is **489/0**, exit 0 (no leak). x64 is provably neutral — nothing on the x64
path was touched and `arm64RegisterFile()` still returns the same value.

**2026-07-26 — the last two `BlockId`-keyed `Map`s became the dense table the other one already was
(PLAN #123 closed), and the ladder can see only a sliver of it.** `SemanticCheck.buildBlockByIdMap`
and `StdToWasm.BlockDispatchMap` are gone; both now read one `BlockIndexById` built by
`IrModule.blockIndexById` — the inverse of `func.blockRefs` — which is an instantiation of a new
generic `BlockKeyedTable`, and `BlockOffsetTable` is the other. Three hand-rolled copies of
array-pair-plus-presence-column would otherwise have existed; there is now one.

⚠ **`scale-test` structurally cannot see either converted site**, and the Δ0 it reports for them is the
corpus blind spot, not a result: `ScaleCorpus` generates no `async` (so `functionHasAwait` never opens
the gate) and `compileRung` spawns `build` with no `--target` (so the wasm backend never runs). Both
were measured directly with `--metrics`:

| ladder | phase | allocs before | allocs after | bytes before | bytes after |
| --- | --- | ---: | ---: | ---: | ---: |
| `Testing/ladders/genawait.sh 24 400` (x64) | semanticCheck | 2,248 | **712** | 3,191,376 | **258,744** |
| `scale-test --emit-corpus` rung3, `--target=wasm32-wasi` | encode | 123,468 | **116,604** | 24,043,224 | **21,799,335** |

**−1,536 allocations (−68%) and −92% of the bytes** on the await ladder; **−6,864 allocations** on the
wasm rung, and in BOTH compiles the whole-module total moved by exactly that phase's delta and every
other phase read Δ0 — so the attribution is complete, not inferred. The await ladder's `<ifs>` knob is
what names the mechanism: at a fixed 24 functions, allocations used to climb **1,864 → 2,056 → 2,248**
as blocks per function doubled — **+8 per function per doubling**, which is the `Map`'s rehash chain
(one `grow()` per capacity doubling, four fresh columns each) — and are now **FLAT at 712**, because a
pre-sized dense table is two allocations per function however many blocks it has.

**What the ladder DID move is `bytes:encode`, and only that**: −2,328 / −3,608 / −6,168 / −11,288 /
−21,528 / −42,008 down the rungs, with **allocation counts unchanged in every phase**. Divided by
`sizeof(CodeOffset)` those are 291 / 451 / 771 / 1,411 / 2,691 / 5,251 slots — exactly `131 + 160·2^k`,
a constant stdlib component plus a corpus component that doubles precisely with the rung, which is what
a per-chunk constant looks like. The cause is one line: `forBlockCount` now `reserve`s the value column
(`managed.grow(n)`, the exact ask) where it used to `growFilled` it, and `growFilled` routes through
`grownCapacity` → `atLeastMinimum`, which floors at `Array.MinimumCapacity` = 4. So a chunk of fewer
than four blocks no longer rounds its offset column up to four slots. `phase:encode`'s byte curve is
x2.03 before and after — the constant moved, the exponent did not.

⭐ **And the measurement worth keeping is the one about `spreadHash`, because it runs the other way.**
Replaying the real key sequences of a 2,808-function corpus through `Map`'s exact algorithm, these two
maps' keys arrive **perfectly ascending in 2,808/2,808 and 24/24 instances** — Std-tier and Maxon-tier
`blockRefs` layout order IS id order, because the interleaving run comes from the register allocator's
critical-edge split, which neither site sees. That is the case an identity hash gets *perfect*: **1.000
probes/insert**. Under today's `spreadHash` the same keys cost **3.088** and **3.062**. The class-level
mixer is right — it is what makes the trap unreachable for any key order — but on a dense id run it
*costs* about 3× the probes it insures against, which is why the per-site "tidy O(n)" #123 always
preferred was still worth taking after the mixer landed, and not instead of it. Codegen-neutral:
`specs/fragments/` empty after full runs on arm64-macos AND arm64-linux; The compiler **1591/0**
arm64-macos, **1586/0** wasm32-wasi, **1589/0** arm64-linux, C# bootstrap **3104/3104**, all exit 0;
`--workers=1` byte-identical to `--workers=12`.

**2026-10-15 — THE LINUX HOST LOCK READS ITS OWNER FROM THE THREAD BLOCK. This is a RUNTIME row: there are
no `scale-test` numbers for it.**
- **What the lock did.** `mrt_linux_lock_enter` asked the kernel for `gettid` on every enter, to learn its
  recursive owner identity. strace showed 12.25 calls per ping-pong round trip; perf put 85.7% of user samples
  in that one chunk, almost all on the instruction after the `syscall`. That is about 520 ns per call under
  WSL2.
- **What it does now.** Every Linux thread that can enter the lock owns its thread-pointer block from
  process start. The owner token is that block's own address: one `mov rax, fs:[4088]` on x64, `mrs
  tpidr_el0` on arm64.
- **The measurement.** `scripts/bench-concurrency.py --host wsl --ref 9cb941b80 --runs 3`, interleaved
  against a control built from the pre-change commit, x64-linux lane under WSL2 Ubuntu, 12 CPUs, Go 1.27.0.
  Wall time in ms, with the Maxon/Go ratio in brackets:

  | workload | P | control | this change |
  |---|---|---|---|
  | thread-ring | 1 | 12,242 (33.93) | 978 (2.71) |
  | ping-pong | 1 | 6,983 (19.17) | 569 (1.56) |
  | fan-in | 1 | 8,108 (29.69) | 971 (3.56) |
  | spawn-many | 1 | 2,776 (16.80) | 514 (3.11) |
  | coroutine-churn | 1 | 1,396 (5.46) | 375 (1.47) |
  | shared-counter | 1 | 16,077 (103.31) | 1,978 (12.71) |
  | worker-pool | 1 | 2,145 (1.01) | 2,128 (1.00), the control: no lock on its path |

  The full matrix, P=12 and CPU and memory included, is in `docs/concurrency-benchmark-log.md`.

**2026-10-15 — FEWER LOCKED OPERATIONS AND ALLOCATIONS PER MESSAGE. A RUNTIME row.**

The profile at f561e2d8c measured, per ping-pong round trip:
- 12 `__sched_lock` pairs, each with 2 locked `MOffLocks` depth steps, which alone were 15–21% of user time;
- a 16 B envelope allocated and freed per send.

Four changes, landed as one:
1. The depth word has one writer, so it is stepped with a plain RMW.
2. The mailbox links request boxes through their own leading `__next` slot, so it no longer allocates an envelope.
3. Parkers follow Go's order: release the P, fence, then re-scan every queue. That lets a waker skip `__sched_startm` with no lock when no P is idle.
4. One `__sched_lock` hold both registers a park and pops the next strand member.

The measurement: `scripts/bench-concurrency.py --ref f561e2d8c --runs 3`, interleaved, on both lanes. Maxon/Go wall ratio, control → this change:

| workload | P | x64-windows | x64-linux (WSL2) |
|---|---|---|---|
| ping-pong | 1 | 1.99 → 1.29 | 1.56 → 1.01 |
| ping-pong | 12 | 2.01 → 1.61 | 1.49 → 1.19 |
| thread-ring | 1 | 3.76 → 2.55 | 2.75 → 1.94 |
| thread-ring | 12 | 1.08 → 0.87 | 0.91 → 0.75 |
| fan-in | 1 | 4.21 → 2.78 | 3.88 → 2.39 |
| fan-in | 12 | 3.07 → 2.27 | 3.82 → 2.30 |
| shared-counter | 1 | 14.34 → 9.47 | 13.35 → 8.61 |
| shared-counter | 12 | 10.85 → 8.28 | 6.79 → 4.05 |
| coroutine-churn | 1 | 2.55 → 2.56 | 1.46 → 1.24 |
| spawn-many | 1 | 4.63 → 4.46 | 3.14 → 2.82 |
| spawn-many | 12 | 7.66 → 7.18 | 8.80 → **9.62** |
| worker-pool | 1 | 1.00 → 1.00 | 1.00 → 1.00 |

spawn-many at P=12 on Linux REGRESSED by 9% (436 → 476 ms). Every parker now pays an O(P) re-scan, where before only spinners did, and spawn-many parks most often per unit of work. That is a reading, not a profile; the spawn round reads it.

**2026-10-15 — A MAILBOX TAKES ITS OWN LOCK, HOST LOCKS SPIN, A REPLY CELL WRITES ONLY ITS WORDS (bb5d6fd54). A
RUNTIME row, measured on FOUR lanes.**

The measurement was `scripts/bench-concurrency.py --ref 7346b44c7 --runs 3`, interleaved, on:
- x64-windows;
- WSL2 x64-linux;
- arm64-macos (Apple M3, 4P+4E);
- arm64-linux in an OrbStack machine on that Mac.

Maxon/Go wall ratio, control → this change:

| workload | P | x64-windows | x64-linux | arm64-macos | arm64-linux |
|---|---|---|---|---|---|
| spawn-many | N | 6.93 → 4.44 | 10.09 → 5.39 | 12.20 → 9.26 | 1.68 → 1.81 |
| fan-in | N | 2.24 → 1.99 | 2.04 → 1.66 | 1.62 → 1.60 | 2.47 → 2.20 |
| shared-counter | N | 7.90 → 7.18 | 3.84 → 3.14 | 1.32 → 1.29 | 1.53 → 1.42 |
| shared-counter | 1 | 9.20 → 8.56 | 8.29 → 7.72 | 15.83 → 15.71 | 10.80 → 10.61 |
| thread-ring | 1 | 2.55 → **2.80** | 2.01 → **2.23** | see the log | see the log |
| thread-ring | N | 1.10 → **1.25** | 0.75 → **0.87** | 1.14 → **1.22** | 1.55 → **1.65** |
| ping-pong | 1 | 1.27 → **1.37** | 1.08 → **1.13** | 1.54 → **1.67** | 1.28 → 1.30 |
| worker-pool | 1 | 1.00 → 1.00 | 1.01 → 1.01 | 1.05 → 1.07 | 1.00 → 1.00 |

N is 12 on x64, 8 on macOS and 7 on arm64-linux. Every cell is read from the rows this run appended to
`docs/concurrency-benchmark-log.md`.

**THE BOLD CELLS REGRESSED.** A send to a PARKED receiver now takes two locks: the mailbox lock to take and clear
`parkedGt`, then `__sched_lock` in `__gt_ready`. Before, it took one, and thread-ring and ping-pong take that road on
every message. Go pays one, because `goready` takes no lock at all. The next change makes a service's ready
lock-free.

**2026-10-16 — A PARKED SERVICE IS READIED WITHOUT THE SCHEDULER LOCK (03577b04c). A RUNTIME row, measured on
four lanes against 7346b44c7, the tree before bb5d6fd54.** It reads R5 and R5b together, against the regression R5
introduced. `scripts/bench-concurrency.py --ref 7346b44c7 --runs 3`. Maxon/Go wall ratio, control → this tree:

| workload | P | x64-windows | x64-linux | arm64-macos | arm64-linux |
|---|---|---|---|---|---|
| thread-ring | N | 0.90 → 0.92 | 0.74 → 0.77 | 1.18 → 1.08 | 1.67 → 1.72 |
| ping-pong | 1 | 1.30 → 1.29 | 1.03 → **1.08** | 1.54 → **1.61** | 1.28 → 1.27 |
| ping-pong | N | 1.62 → 1.64 | 1.18 → 1.21 | 2.57 → 2.55 | 1.47 → 1.47 |
| fan-in | N | 2.17 → 2.01 | 2.18 → 1.86 | 1.60 → 1.55 | 2.31 → 2.03 |
| spawn-many | N | 6.77 → 4.21 | 9.57 → 5.43 | 14.42 → 10.56 | 1.98 → 2.09 |
| shared-counter | N | 8.27 → 7.08 | 3.91 → 3.33 | 1.30 → 1.27 | 1.57 → 1.46 |

The thread-ring and ping-pong regression is gone on x64-windows and arm64-linux.

**About 4–5% stays at P=1 on x64-linux and arm64-macos.** Inferred, not profiled: a service's park now also
takes its mailbox lock, inside the strand turn's `__sched_lock` hold, for the re-check and publish of `parkedGt`.

**2026-10-16 — THE RECEIVER HOLDS ITS MAILBOX LOCK ACROSS THE PARK, AND A SEND HANDS ITS REQUEST STRAIGHT TO A
PARKED RECEIVER (a69e38248), as Go's `chanparkcommit` and `sendDirect` do. A RUNTIME row, four lanes,
against 7346b44c7, the tree before bb5d6fd54.** It reads R5, R5b and R5c together.

| workload | P | x64-windows | x64-linux | arm64-macos | arm64-linux |
|---|---|---|---|---|---|
| ping-pong | 1 | 1.30 → 1.13 | 1.01 → **0.97** | 1.54 → 1.46 | 1.27 → 1.21 |
| ping-pong | N | 1.59 → 1.43 | 1.18 → 1.11 | 2.59 → 2.38 | 1.45 → 1.37 |
| thread-ring | 1 | 2.57 → 2.12 | 1.96 → 1.77 | see the log | see the log |
| thread-ring | N | 0.87 → 0.76 | 0.74 → 0.67 | 1.17 → **0.94** | 1.54 → 1.48 |
| fan-in | N | 2.27 → 2.00 | 2.25 → 1.87 | 1.50 → 1.47 | 2.44 → 2.29 |
| spawn-many | N | 7.02 → 4.52 | 9.62 → 5.60 | 10.07 → 7.28 | 1.79 → 1.86 |
| shared-counter | N | 8.07 → 7.28 | 3.96 → 3.26 | 1.34 → 1.29 | 1.53 → 1.51 |
| worker-pool | 1 | 1.00 → 1.00 | 1.00 → 1.00 | 1.00 → 1.00 | 1.00 → 1.00 |

The R5 regression is gone on every lane. ping-pong on x64-linux and thread-ring on macOS now run faster than Go.

**2026-10-16 — THE SCHEDULER LOCK COVERS ONLY WHAT GO'S sched.lock COVERS ON THE MESSAGE, SPAWN AND AWAIT PATHS
(92f1c0bc2, R6 stage 1). A RUNTIME row, four lanes, against 5ad514a16.**

| workload | P | x64-windows | x64-linux | arm64-macos | arm64-linux |
|---|---|---|---|---|---|
| ping-pong | 1 | 1.13 → **0.98** | 0.98 → **0.88** | 1.45 → 1.31 | 1.23 → 1.16 |
| ping-pong | N | 1.47 → 1.20 | 1.11 → 1.01 | 2.34 → 1.63 | 1.42 → 1.32 |
| thread-ring | N | 0.78 → 0.64 | 0.67 → 0.60 | 0.91 → **0.64** | 1.52 → 1.37 |
| spawn-many | N | 4.46 → 3.99 | 5.53 → 4.77 | 10.57 → 6.27 | 2.16 → 1.77 |
| fan-in | N | 2.02 → 1.99 | 1.76 → 1.79 | 1.60 → 1.59 | 2.14 → 2.22 |
| coroutine-churn | 1 | 2.59 → **2.64** | 1.18 → **1.24** | 0.72 → **0.78** | 0.57 → **0.61** |
| worker-pool | 1 | 1.00 → 1.00 | 1.00 → 1.00 | 1.00 → 1.00 | 1.07 → 1.07 |

**coroutine-churn regressed 2–8% on every lane.** A coroutine's spawn and every yield now take its strand's
record lock where they took `__sched_lock`. Uncontended, that costs the same lock pair. On x64-windows, every
enter made from a green thread also runs the import shim. Go has no lock on that road: a goroutine goes
straight onto the P's lock-free run queue.

**2026-10-16 — EVERY RUNTIME LOCK IS GO'S lock_spinbit: A ZERO WORD WITH AN INLINE CAS, A SPIN, AND A PER-M
SEMAPHORE ONLY ON CONTENTION (971e5932d, R7 change 1). A RUNTIME row, four lanes, against daf7f1172.**

| workload | P | x64-windows | x64-linux | arm64-macos | arm64-linux |
|---|---|---|---|---|---|
| ping-pong | 1 | 0.97 → 0.84 | 0.88 → 0.83 | 1.31 → 1.11 | 1.17 → 1.12 |
| ping-pong | N | 1.20 → 1.08 | 1.01 → **0.96** | 1.62 → 1.32 | 1.33 → 1.28 |
| thread-ring | N | 0.63 → 0.56 | 0.59 → 0.60 | 0.63 → 0.57 | 1.38 → 1.39 |
| spawn-many | N | 3.99 → 3.76 | 4.76 → 5.01 | 6.16 → 5.05 | 1.49 → 1.60 |
| fan-in | N | 1.96 → 1.27 | 1.79 → 1.79 | 1.57 → 1.23 | 2.16 → **2.51** |
| shared-counter | N | 7.19 → 4.65 | 3.27 → 3.24 | 1.30 → 1.01 | 1.45 → **1.70** |
| coroutine-churn | 1 | 2.66 → 2.56 | 1.33 → 1.32 | 0.76 → 0.60 | 0.69 → 0.64 |
| worker-pool | 1 | 1.00 → 1.00 | 1.01 → 1.01 | 1.00 → 1.00 | 1.03 → 1.07 |

The contended single-mailbox workloads gain most on x64-windows and arm64-macos: fan-in falls 35% and 22%,
shared-counter 35% and 22%. coroutine-churn gains 4%, 22% and 7% on x64-windows, arm64-macos and arm64-linux and holds on x64-linux. On arm64-linux, fan-in and shared-counter
at `P = N` regressed 16% and 17%, with CPU 4.39 → 4.65 and 1.96 → 2.32.

**2026-10-16 — THE RUNTIME LOCK IS GO'S EXACTLY: GO 1.27'S arm64 procyield, Xchg8 FAST PATHS ON GO'S KEY LAYOUT,
LSE ATOMICS ON arm64, AND A LINUX EVENT THAT WAKES ONLY AN ANNOUNCED SLEEPER (144b354df, R7b). A RUNTIME row,
four lanes, against 971e5932d.**

| workload | P | x64-windows | x64-linux | arm64-macos | arm64-linux |
|---|---|---|---|---|---|
| ping-pong | 1 | 0.84 → 0.83 | 0.83 → 0.82 | 1.10 → 1.07 | 1.12 → 1.11 |
| ping-pong | N | 1.10 → 1.09 | 0.95 → 0.95 | 1.34 → 1.27 | 1.28 → 1.29 |
| thread-ring | N | 0.54 → 0.54 | 0.58 → 0.58 | 0.58 → 0.54 | 1.44 → 1.41 |
| spawn-many | N | 3.74 → 3.71 | 5.00 → 4.70 | 5.09 → 4.47 | 1.59 → **1.81** |
| fan-in | 1 | 1.65 → **1.70** | 1.98 → **2.05** | 1.45 → 1.28 | 1.38 → 1.26 |
| fan-in | N | 1.35 → **0.79** | 1.70 → 1.25 | 1.17 → **0.52** | 2.73 → 1.10 |
| shared-counter | 1 | 5.67 → 5.73 | 6.94 → **7.20** | 9.94 → 8.74 | 10.37 → 9.42 |
| shared-counter | N | 4.63 → 2.71 | 3.11 → 2.28 | 0.99 → **0.43** | 1.73 → **0.69** |
| coroutine-churn | 1 | 2.61 → 2.62 | 1.32 → **1.38** | 0.63 → **0.68** | 0.57 → **0.60** |
| worker-pool | 1 | 1.00 → 1.00 | 1.00 → 1.00 | 1.00 → 1.00 | 0.99 → 1.02 |

The contended single-mailbox workloads at `P = N` gain on every lane: fan-in falls 41%, 26%, 56% and 60% on
x64-windows, x64-linux, arm64-macos and arm64-linux, and shared-counter 42%, 27%, 57% and 60%. fan-in now runs
faster than Go on x64-windows and arm64-macos, and shared-counter on both arm64 lanes. CPU follows wall: fan-in
2.44 → 0.99 and 3.49 → 2.29 on the x64 lanes, 5.38 → 0.99 on arm64-linux. The arm64-linux regression R7 change 1
left at `P = N` is gone. coroutine-churn at `P = 1` regressed 5%, 8% and 5% on x64-linux, arm64-macos and
arm64-linux and holds on x64-windows. fan-in at `P = 1` regressed 3% on both x64 lanes while it gained 9–12% on
arm64. spawn-many at `P = N` on arm64-linux regressed 14%, with CPU 1.97 → 1.70.

**2026-10-16 — A COROUTINE'S RECORD KEEPS ITS SEED STACK, SMALL STACKS COME FROM A PER-P CACHE HANDED OUT
ASCENDING, `__gt_free_get` GIVES A SPAWN ITS STACK, AND EACH SEED-WINDOW CLOSE FREES THE GLOBAL FREE LIST'S STACKS
(beea4edf0 + c550796db, R7 change 2 + R7e): GO'S COROUTINE PATH. A RUNTIME row, four lanes, against 144b354df.**

| workload | P | x64-windows | x64-linux | arm64-macos | arm64-linux |
|---|---|---|---|---|---|
| ping-pong | 1 | 0.84 → 0.85 | 0.82 → 0.83 | 1.05 → 1.07 | 1.11 → 1.12 |
| ping-pong | N | 1.06 → 1.08 | 0.95 → 0.95 | 1.24 → 1.25 | 1.27 → 1.26 |
| thread-ring | 1 | 1.63 → 1.64 | 1.52 → 1.55 | 1.89 → 1.94 | 2.01 → 2.00 |
| thread-ring | N | 0.60 → 0.61 | 0.56 → 0.57 | 0.52 → 0.52 | 1.55 → 1.41 |
| spawn-many | 1 | 4.04 → 2.28 | 2.68 → 2.70 | 1.33 → 1.35 | 1.26 → 1.29 |
| spawn-many | N | 3.74 → 3.45 | 4.87 → 4.32 | 4.46 → 3.68 | 1.70 → 1.35 |
| fan-in | 1 | 1.69 → 1.70 | 2.04 → 2.03 | 1.31 → 1.26 | 1.26 → 1.26 |
| fan-in | N | 0.79 → 0.79 | 1.32 → 1.32 | 0.52 → 0.52 | 1.14 → 1.12 |
| shared-counter | 1 | 5.78 → 5.79 | 7.28 → 7.18 | 8.80 → 8.91 | 9.48 → 9.47 |
| shared-counter | N | 2.74 → 2.74 | 2.31 → 2.33 | 0.42 → 0.43 | 0.85 → 0.69 |
| coroutine-churn | 1 | 2.62 → 1.34 | 1.34 → 1.27 | 0.66 → 0.63 | 0.70 → 0.67 |
| worker-pool | 1 | 1.00 → 1.00 | 1.00 → 1.00 | 1.00 → 1.00 | 1.06 → 1.06 |

The x64 columns are one session each, `--ref 144b354df --runs 3`, note "R7 change 2 + R7e: Go coroutine path
(c550796db)". The arm64 columns join two sessions: the left figure is the 144b354df arm of the "R7 change 2: Go
coroutine path (beea4edf0)" session, the right is the slot arm of the "R7e: …" session against beea4edf0. Rows
rot between sessions: arm64-linux shared-counter at `P = N` read 0.69 on BOTH arms of the R7e session, so its move
is session drift, not this change.

coroutine-churn halves on x64-windows, 2.62 → 1.34, and gains 4–5% on every other lane. spawn-many at `P = N` gains
8%, 11%, 17% and 21%; at `P = 1` it falls 44% on x64-windows and holds on the other lanes. Peak memory: thread-ring
at `P = 1` went 0.80 → 1.14 on arm64-macos and 0.71 → 1.21 on arm64-linux at beea4edf0, and c550796db brings it to
0.85 and 0.79; it holds on x64 (0.86 → 0.87, 1.32 → 1.32). Every other workload's memory ratio holds on x64.

**spawn-many at `P = 1` against beea4edf0, `--filter spawn-many --runs 5`** (note "R7e spawn-many check: c550796db
against beea4edf0"): arm64's 5–8% regression (1.25 → 1.35 on arm64-macos, 1.23 → 1.29 on arm64-linux) is not on
x64. x64-windows reads 2.31 → 2.34, inside its ±5% spread. x64-linux reads 5.43 → 2.76: at beea4edf0 every run of
spawn-many at `P = 1` peaks at 1,401 MiB and takes 0.8–1.0 s, against 620 MiB and ~470 ms at both 144b354df and
c550796db. A `--runs 9` rerun shows the same; c550796db is bimodal there, with 7 of 9 runs at 620 MiB and
465–527 ms, and 2 at 1,006 MiB and 621–716 ms.

**2026-10-16 — A SERVICE MESSAGE IS COPIED INTO A RING ITS MAILBOX OWNS, SO A SEND ALLOCATES AND FREES NOTHING
(386e5e1e2, R8). A RUNTIME row, four lanes, against 41a928111.**

| workload | P | x64-windows | x64-linux | arm64-macos | arm64-linux |
|---|---|---|---|---|---|
| ping-pong | 1 | 0.85 → 0.75 | 0.84 → 0.74 | 1.08 → 1.00 | 1.13 → 1.06 |
| ping-pong | N | 1.10 → 0.99 | 0.95 → 0.88 | 1.25 → 1.17 | 1.26 → 1.20 |
| thread-ring | 1 | 1.63 → 1.38 | 1.57 → 1.25 | 1.95 → 1.65 | 2.02 → 1.66 |
| thread-ring | N | 0.61 → 0.53 | 0.58 → 0.50 | 0.51 → 0.44 | 1.51 → 1.23 |
| spawn-many | 1 | 2.27 → **2.41** | 2.77 → **3.03** | 1.32 → 1.21 | 1.29 → 1.19 |
| spawn-many | N | 3.37 → **3.60** | 4.52 → **4.94** | 3.49 → **4.16** | 1.33 → 1.40 |
| fan-in | 1 | 1.70 → 1.12 | 2.03 → 1.36 | 1.27 → 0.72 | 1.26 → 0.75 |
| fan-in | N | 0.79 → 0.41 | 1.29 → 1.01 | 0.47 → 0.27 | 1.09 → 0.65 |
| shared-counter | 1 | 1.69 → 1.09 | 2.24 → 1.31 | 1.26 → 0.70 | 1.24 → 0.74 |
| shared-counter | N | 0.84 → 0.43 | 1.19 → 0.94 | 0.45 → 0.26 | 1.10 → 0.65 |
| coroutine-churn | 1 | 1.34 → 1.35 | 1.27 → 1.26 | 0.59 → 0.59 | 0.60 → 0.60 |
| worker-pool | 1 | 1.00 → 1.00 | 1.01 → 1.01 | 1.00 → 1.00 | 1.00 → 1.01 |
| worker-pool | N | 1.09 → 1.05 | 1.12 → 1.14 | 1.03 → 1.04 | 0.93 → **1.25** |

Each column is one session, `--ref 41a928111 --runs 3`, note "R8: mailbox ring, no per-message allocation".
shared-counter's figures are against the channel-actor Go oracle of 41a928111, so they do not compare with the
shared-counter rows of the entries above.

fan-in and shared-counter gain 33–44% at `P = 1` and 21–49% at `P = N` on every lane, and now run faster than Go
everywhere except at `P = 1` on x64, where they read 1.09–1.36, and fan-in at `P = N` on x64-linux, at 1.01. thread-ring gains 13–20%, ping-pong 5–12%.
coroutine-churn and worker-pool at `P = 1` hold. Peak memory: fan-in falls 297 → 133 MiB on x64-windows and 298 →
129 MiB on x64-linux, shared-counter 596 → 261 and 595 → 257, and their ratios more than halve on both arm64 lanes
(fan-in at `P = 1` 80.81 → 35.68 and 150.59 → 66.19). Every other memory ratio holds within 5%, apart from ping-pong
on x64-linux, whose sub-MiB peak gains 0.1 MiB, and spawn-many at `P = 1`, which rises on all four lanes: 1,795 → 1,845 MiB on x64-windows and 620 → 670 MiB on
x64-linux, the same +49 MiB on both, and 2.73 → 2.94 and 3.56 → 3.84 as ratios on arm64.

The arm64-linux worker-pool regression at `P = N` is not on x64, where the cell moves −4% and +2% inside a ±13%
spread. Its 0.93 is the outlier: the six arms of the three arm64-linux sessions before read 1.09–1.41, and 1.25
sits inside that range.

**spawn-many against 41a928111, `--filter spawn-many --runs 5`** (note "R8 spawn-many check: 386e5e1e2 against
41a928111"): the arm64-macos regression at `P = N` is on x64 too, and x64 also regresses at `P = 1`, where arm64
gained 8–9%. x64-windows reads 3.48 → 3.71 at `P = N` (194 → 207 ms, ±2% both arms) and 2.29 → 2.49 at `P = 1`
(571 → 622 ms). x64-linux reads 4.19 → 4.37 at `P = N` (216 → 225 ms, ±5% and ±8%) and 2.71 → 2.89 at `P = 1`
(465 → 497 ms, the slot arm ±22%). CPU follows wall at `P = 1` on both lanes and holds at `P = N`. The +49 MiB
peak at `P = 1` reproduces on both lanes.

**2026-10-17 — EVERY MAILBOX HOLDS AT MOST 1024 MESSAGES, AND A SEND THAT CANNOT BE DELIVERED THROWS `mailboxFull`
OR `serviceStopped` (7a97a4168, R9, with 29931a815's immutable `let`). A RUNTIME row, x64 lanes, against 6a8d2fe6e.**

| workload | P | x64-windows | x64-linux |
|---|---|---|---|
| ping-pong | 1 | 0.75 → 0.74 | 0.74 → 0.74 |
| ping-pong | N | 1.00 → 1.02 | 0.88 → 0.87 |
| thread-ring | 1 | 1.41 → 1.43 | 1.23 → 1.28 |
| thread-ring | N | 0.47 → 0.48 | 0.49 → 0.51 |
| spawn-many | 1 | 2.45 → 2.40 | 2.93 → 2.86 |
| spawn-many | N | 3.62 → 3.58 | 4.38 → 4.34 |
| fan-in | 1 | 1.12 → **1.51** | 1.34 → **1.52** |
| fan-in | N | 0.40 → **2.73** | 1.10 → **8.05** |
| shared-counter | 1 | 1.08 → **1.47** | 1.35 → **1.47** |
| shared-counter | N | 0.41 → **3.02** | 1.08 → **8.39** |
| coroutine-churn | 1 | 1.36 → 1.34 | 1.54 → 1.32 |
| coroutine-churn | N | 1.33 → 1.34 | 1.34 → 1.35 |
| worker-pool | 1 | 1.00 → 1.00 | 1.01 → 1.01 |
| worker-pool | N | 1.03 → **1.13** | 1.08 → **1.15** |

Each column is one session at head 990357859, `--ref 6a8d2fe6e --runs 3`, note "R9 + 29931a815: bounded mailboxes
(1024), failable sends"; `N` is 12. arm64-macos and arm64-linux are pending: the Mac is unavailable.

**The arms are different programs.** R9 and 29931a815 changed the sources of thread-ring, fan-in, worker-pool,
spawn-many and shared-counter (`try` on a send, `view`, `Promise with (Count)`), and 6a8d2fe6e's compiler rejects the
new spelling, so the ref arm compiles 6a8d2fe6e's own programs and the slot arm this tree's. Only ping-pong and
coroutine-churn are one program in both arms. The Go oracle is this tree's in both.

**fan-in and shared-counter are not like for like with Go.** Their 64 senders now outrun a 1024-message mailbox. A
Maxon producer whose send throws `mailboxFull` calls `Scheduler.yield()` and retries, so it stays runnable and burns
its processor; a Go sender on a full channel parks until the receiver takes one. At `P = N` that is the whole
regression: CPU rises 688 → 18,703 ms (fan-in) and 1,406 → 38,938 ms (shared-counter) on x64-windows, and 2,520 →
37,006 ms and 4,867 → 77,380 ms on x64-linux, against wall times of 2.8–10.4 s. At `P = 1` the retry costs 34–36%
on x64-windows and 10–13% on x64-linux.

**Peak memory is now bounded.** fan-in falls 132.5 → 4.5 MiB at `P = 1` and 132.8 → 5.2 MiB at `P = N` on
x64-windows, 128.9 → 1.0 and 128.7 → 1.2 MiB on x64-linux; shared-counter 260.5 → 4.5 and 260.7 → 5.2 MiB, 256.9 →
1.0 and 256.7 → 1.1 MiB. As ratios to Go, fan-in reads 22.28 → 0.75 and 19.69 → 0.77 on x64-windows and 64.45 → 0.50
and 57.19 → 0.56 on x64-linux; shared-counter 43.68 → 0.75 and 38.79 → 0.77, and 128.45 → 0.50 and 114.11 → 0.50.
Both now use less memory than Go on both lanes. Every other peak holds to 0.2 MiB.

worker-pool at `P = N` moves +9% and +7% inside spreads of ±20% and ±12%. The other workloads hold within their
spreads; coroutine-churn's 1.54 at `P = 1` on x64-linux is the ref arm's ±16% spread.

**R9 alone, against 29931a815, `--filter fan-in --filter shared-counter --filter worker-pool --filter spawn-many
--runs 3`** (note "R9 alone against 29931a815"; again different programs for all four): the whole change is R9's.
x64-windows reads fan-in 1.10 → 1.50 and 0.40 → 2.82, shared-counter 1.08 → 1.47 and 0.42 → 3.13, worker-pool 1.00
→ 1.00 and 1.02 → 1.08, spawn-many 2.50 → 2.46 and 3.59 → 3.61. x64-linux reads fan-in 1.54 → 1.53 and 1.08 → 7.91,
shared-counter 1.41 → 1.47 and 1.04 → 8.05, worker-pool 1.00 → 1.00 and 1.03 → 1.11, spawn-many 2.97 → 2.94 and 4.57
→ 4.62. The peak-memory figures repeat to 0.1 MiB.

## Bugs this uncovered

Removing the dummy exposed a leak it had been half-hiding, and the leak in turn exposed a hole in the
test suite. Both are fixed; both are worth knowing about.

**A routed try-block call leaked one reference per call.** A bare throwing call inside a
`try 'blk' … end 'blk' otherwise (e)` block has its result hoisted into a `__try_block_result_N` temp
that receives the callee's *transferred* reference — so that temp owns it and must release it.
`VarRegistry.KeysSince` excluded exactly those temps from scope-end cleanup, on the theory that a
downstream `let x = <call>` aliased the same slot without increfing. That was true for a struct
return, which was separately handed a `CallReturn` `__call_tmp_` that turned the alias into a *move*,
and false for an associated-value union, which was handed nothing and so increfed like any other
alias. Both special cases are gone: the try-block form now works the way every single-statement `try`
form already did, and the temp that receives the reference is the temp that releases it.

**80% of the spec suite could not see a memory leak.** `mm_leak_check` overrides the process exit code
with 101 when an allocation is still live at exit. But 2311 of the 2886 tests are compiled together
into one batched binary whose per-test verdicts are parsed from stdout markers carrying each test's
own `main` return value — and `TestRunner` discarded the batched binary's process exit code entirely.
The leak checker ran, printed, and had its verdict thrown away. A leaking batched test still emitted a
full set of passing markers. The runner now reads that exit code; because the leak counter is
process-global and cannot say *which* test leaked, a non-zero batch exit invalidates the batch and
re-runs its tests individually, where each one's own leak check attributes it.

## What the profile says is left

From `scale-test --per-type`, which attributes every allocation to the TYPE allocated *and* the SCOPE
that allocated it. **The scope column is the one that finds things** — a `String` row can never tell
you that 150 of them came from `emitFixedToken`.

| what | share | note |
| --- | ---: | --- |
| `OpIndexList` / `BlockRefList` | — | **DONE, and this row is kept only so the claim is not re-derived.** It said `IrBlock.opRefs` and `IrFunction.blockRefs` were *linked lists of integers* costing a heap node per op reference plus a `ListIterator` per traversal, and called `Array` the biggest single win available. They ARE `Array`s now (`IrBlock.maxon:147`, `IrFunction.maxon:89`); the win was taken. Spotted 2026-07-26 by the encode-quadratic pass, which went looking for this ~17% and found it already gone. |
| `stepBackwardOverOp` et al. | ~7% | A superlinear cluster inside the register allocator (fitted exponent ~1.47), not a constant factor. |

`ArrayIterator` (once the single biggest allocating scope, at 102,845) and `EnumDummy` (once ~20% of
all allocations) no longer appear.

## Residency — what the heap HOLDS, and why a peak was never attributable before

Every table above is a **delta of counters that only rise**: what a phase *asked the allocator for*. A
phase that allocates a gigabyte and frees it moves them exactly as far as one that allocates a gigabyte
and keeps it. So a self-compile that peaked at 5.8 GB of process memory was a number with no
attribution — the compiler's own instruments could not say whether the compiler was holding it or the
allocator was.

`__Builtins.slabLiveBytes` / `slabFreeBytes` / `slabCachedFreeBytes` / `slabParkedBytes` /
`slabCommittedBytes` are five **levels** that close that gap, sampled at every phase boundary under
`--metrics` or `--log=compiler:debug` (`CompileMemory.PhaseResidency`, columns 7–11 of the metrics TSV).
`live + free` is every slot of every live span, so the pair is a relation a walk can be checked against
rather than merely plausible. It is a bound and not an equation: a span destroyed by `scavengeMemory()`
takes its slots out of the accounting altogether, and a cross-processor free in flight is counted free from
the moment its count is stepped rather than from the moment it is chained.

### Baseline — 2026-09-17, `maxon build maxon-bin` at `e00cf30f32`

`scripts/peak-rss.sh` on the same build: **peak commit 6,135,508,992 B (5,851 MB), peak working set
6,101,692,416 B (5,819 MB)**. The two agree to within 0.6%, which settles a question that was open:
the memory is genuinely **resident**, not merely committed, so the Windows job object's figure was not
the misleading half of the report.

Peak committed falls at `link`; peak live falls at `inlineLeaves`:

| figure | bytes | share of peak committed |
| --- | ---: | ---: |
| committed (at `link`) | 6,142,951,424 | 100% |
| live | 3,099,318,616 | 50.5% |
| free — on some span's free list | 2,652,568,672 | 43.2% |
| …of which **reachable by an mcache row** | 2,505,080 | **0.04%** |
| …of which whole spans parked on mcentral | 560,698,712 | 9.1% |
| peak live (at `inlineLeaves`) | 3,643,822,952 | — |

**The headline is the fourth row.** Of 2.65 GB of free slots at the peak, 2.5 MB — one part in a
thousand — was in a span some processor's mcache still pointed at. The rest was in spans that ran out of
slots, were dropped from the mcache, and then had almost all their slots freed: **at this commit** a span
was only ever reused once it became *entirely* free, so one surviving object pinned every other slot in it
for the life of the process. 535 MB more was in spans that did become entirely free and were parked on
their own size class's mcentral list, where no other class could take their chunks and where nothing
decommitted them because the compiler never calls `scavengeMemory()`. The Result section below is what
changed both of those.

So the 5.8 GB split roughly in half: **~3.1 GB the compiler was genuinely holding** and **~2.65 GB the
allocator was holding and could not hand back**. `live + free` is 5.75 GB against 6.14 GB committed, so
fragmentation and metadata are under 7% — essentially all of it is object slots.

### Result — 2026-09-18, the peak roughly halved, and what it cost

Four changes land together: the allocator adopts Go's ownership shape (a span is owned only while
cached, exhausted spans go on a per-class partial list any processor may take from, each span carries
its own remote-free stack); a fully free span's chunks return to the arena class-agnostically, reached
through `__Builtins.scavengeMemory()`; eight compiler structures are released as soon as they are dead;
and the backend pool bounds in-flight work by estimated size.

**Measured interleaved, `MAXON_MAX_PROCS=16`, alternating arms, in two sittings.** ⚠ The MEMORY figure is
exact — the new arm reads within 0.01% across every run, because reclamation is now deterministic. The
WALL figure is a RANGE and is quoted as one on purpose: the baseline itself measured 31.7 s in one
sitting and 29.5 s in another, so the ratio moves by three points between sittings while the change
stays put. A single-sitting number here would read as more precise than this machine can support.

| | peak commit | peak working set | wall | objects alive at teardown |
| --- | ---: | ---: | ---: | ---: |
| baseline | 5,775–5,846 MB | 5,706–5,816 MB | 29.5–31.7 s | 36,124,215 |
| this change | **3,242 MB** | **3,231 MB** | 34.0–35.4 s | **4,156,656** |
| | **−44%** | **−44%** | **+12% to +15%** | **−88.5%** |

⚠ **THE CPU COST IS REAL, IT WAS PAID DELIBERATELY, AND IT IS NOT A DEFECT TO BE FOUND LATER.** Every
mechanism here lowers the peak by doing work earlier: reusing a partially free span is allocator work on
the free path, and releasing dead structures moves 34.0M frees onto the critical path instead of leaving
them to process exit. A separate `releaseIr` phase row exists so that work is attributed rather than
landing in `unattributedCost`.

Decomposed across the four compilers, same input, same sitting:

| compiler | wall | vs baseline |
| --- | ---: | ---: |
| baseline | 31.7 s | — |
| + span ownership | 33.8 s | +6.7% |
| + compiler lifetimes | 34.9 s | +10.3% |
| + class-agnostic return, gates | 35.4 s | +11.6% |

⭐ **THE ALLOCATOR HALF COSTS MORE THAN THE COMPILER HALF AND RETURNS LESS PER POINT.** Span ownership
buys ~21% of the peak for 6.7% of the wall; the lifetime releases buy ~23% more for 3.6%.

**What the census says the heap now looks like**, same phase as the baseline table above:

| figure | baseline | after |
| --- | ---: | ---: |
| live | 3,099 MB | unmoved |
| free — on some span's free list | 2,653 MB | 1,645 MB |
| …of which whole spans with no live slot | 535 MB | 721 MB |
| committed | 6,143 MB | 2,456 MB |

**The fourth row is the one that changed character.** A span with one survivor no longer pins its other
slots: any processor may take that span off the partial list and allocate from it. What remains parked
is a bounded backlog — spans whose class nobody has refilled — and `scavengeMemory()` is the one door
that returns their chunks to the page layer for any class to use.

**Scale ladder: linear.** Allocations per doubling 1.39, 1.54, 1.71, 1.84, 1.92 — converging on ×2 from
below, so nothing here is superlinear in program size. ⚠ The run's `allocsDelta` column is not
attributable: the previous row was minted from a different corpus on another path and reports
`bytesComparable: false`.

**Correctness, since this is allocator work:** 900 swept stress runs across 1/2/4/7/16 processors with
no allocator abort, three generation-2 self-compiles, a byte-identical two-generation fixpoint, and
29 of 29 `slab-*` spec cases.

### Result — 2026-09-20, the live heap attributed by allocation tag, and what the instrument costs

`--census-by-tag[=<phase>]` walks every live slab slot at a phase boundary into a 2048-bucket histogram
in the allocator's state region (`__slab_census_tally`), attributes each by the `--debugstream` tag word
when the build carries one and by size class otherwise, and prints the peak-live phase's table beside the
residency levels. The census's own self-check reads `slabLiveBytes()` on the statement after the tally and
the two agree exactly on every run below.

**A `--debugstream` self-compile of the tree (AMD Ryzen 7 5800X, 16 logical processors, x64-windows,
uncommitted tree on `6d3ab4cdc5`), peak-live phase `merge`, live 2,491,060,240 B:**

| tag | live slots | bytes | share |
| --- | ---: | ---: | ---: |
| ArrayRecord | 12,299,021 | 983,921,680 | 39.5% |
| ElementBuffer | 10,383,172 | 638,874,928 | 25.6% |
| MaxonOp | 2,007,854 | 224,879,648 | 9.0% |
| Token | 2,286,270 | 182,901,600 | 7.3% |
| StringRecord | 749,096 | 101,277,616 | 4.1% |
| MaxonType | 1,608,876 | 77,226,048 | 3.1% |
| SourceRange | 861,130 | 55,112,320 | 2.2% |
| IrBlock | 205,934 | 23,064,608 | |
| FilePath | 480,109 | 23,045,232 | |
| ForwardCall | 250,152 | 16,009,728 | |
| IrFunction | 31,360 | 13,045,760 | |
| MaxonReturnType | 266,391 | 12,786,768 | |
| OverloadedDecl | 124,816 | 9,985,280 | |
| Terminator | 205,934 | 9,884,832 | |
| CondBranch | 205,934 | 9,884,832 | |

253 tags in all; `(unattributable)` 37,952 B and `(overflow)` 8,352 B together 0.002%; 40 header-less raw
slots. ⭐ **Two tags are 65% of the peak: the `Array` record and its element buffer.** Every view, every
column and every container is one of each, so the peak is the count of arrays, not of names. `Token`
(2.29M, 183 MB) and `MaxonOp` (2.0M, 225 MB) are the next two, and both are still live at `merge` — the
peak-LIVE phase is `merge`, not `inlineLeaves`, on this tree.

**The instrument's cost, measured on one tree in one sitting:** censusing every boundary 591 s wall vs
43 s control (13.7×); `--census-by-tag=merge` alone buys back only ~8% because `merge` is entered once per
compile unit; size-class mode on an untraced build +6 s. The tag walk visits every live slot at every
boundary, so it is a CPU instrument for a run by hand, never a default. The debugstream build's own heap is
4.3% bigger at the same phase (+103.7 MB of tag words), so a figure read off it is not a shipping build's.

**Ladder, interleaved against a control built through the identical seed chain:** total allocations
+76,360 at rung 0 falling to +63,704 at rung 5 — a flat constant (the tier source the ladder programs
lex/parse/merge), no slope; `phase:semanticCheck` +750 at every rung. ⚠ The first cut carried a
`21,057 + 13,287·2^rung` slope in `semanticCheck` from ONE statement in the new tier code, `_ =
slabWalkSpans(...)`: a discarded DECLARED call anywhere in a program makes `checkDiscardedResults` build
the whole-program effect-free summary, and tier source ships in every program. Consuming the value cured
it. A demand-driven summary (walk only the asking callees' cones) is the follow-up that would relieve
every user program writing `_ = f()`.

### Result — 2026-09-20, inline packed records, and what the settle costs

A `type` whose fields are all `let` unsigned zero-based ranged aliases, `bits(n)` or `bool`, totalling
at most 64 bits, is laid out as one machine word: no box, no refcount, `sizeof` 8, a dense 8-byte array
element. The fact is settled once per signature index (`settleInlineRecordGeometry`, one walk over the
declared types, one alias probe per field in the declaring file) and memoized per `TypeNameId`, so the
per-value questions (`typeIsManaged`, `valueIsAHeapRecord`) stay one array read.

**Ladder against the census tree (`temp/semcheck/after.json`), same path, same session:** total
allocations +13,901 at rung 0 rising to +58,325 at rung 5 — 0.06% at rung 5, in `frontEndPool` (+49,126),
`parse` (+14,930) and `signatures` (+7,279); ratios 1.34 1.54 1.70 1.84 1.92 per doubling, unchanged. The
front-end term is the settle's per-type work and the new index columns each pool worker's index clone
carries. Nothing moved past `signatures`; the emitted code of a program with no qualifying type is
unchanged.

⚠ Two of the compiler's own types qualify the moment it recompiles (`EntryStubCalls`, `ImportGates`),
which is how two defects a spec set cannot see were found: a word-valued field store still classified as a
managed payload (`__mm_incref` on 0 in `Project.create`), and a module-level inline-record `let` reaching
`mixValueTag`'s "unreachable" arm. Both appear only in the compiler the featured compiler builds, so every
verdict here is from a second-generation binary.

### Result — 2026-09-20, the type-name interner on a packed-span name table

`Compiler/NameTable.maxon` holds names as `(offset, size)` spans — an inline packed record, one word each —
into one byte arena, indexed by its own open-addressing table over the arena bytes; no `ByteArray` key
and no view per name. `TypeNameInterner` is rebuilt on it, each file's table pre-sized from its source
byte count (`SourceBytesPerTypeName` 512, `ArenaBytesPerTypeName` 20, floor 128 names — calibrated so no
file of the tree regrows: 1,700 per-file readings, 0 regrowths, ~4.2 MB reserved transiently against
188 KB used), and the pool workers' index clones no longer copy a record per name because the view cache
is released at the send. The thirteen per-op rdata-label views and `qualifiedMethodName`'s three
Strings per ask are gone too.

**Ladder against the stage-2 tree (`temp/inline/ladder2.json`), same path, same session:** total
allocations −39,474 at rung 0 to −181,342 at rung 5 (−0.2%), in `frontEndPool` (−154,377), `parse`
(−104,151) and `signatures` (−20,467); ratios 1.34 1.54 1.70 1.84 1.92 per doubling, unchanged. The
front-end term is the per-worker index clone that used to copy the interner's name column and its map
key column, ~4 records per name per worker; the parse term is the per-name `clone()` at `intern` and
`qualifiedMethodName`.

⚠ A cached VIEW over the arena is the wrong shape: a view shares the arena's buffer, and the next
`intern`'s reserve detaches a shared buffer by copying the whole arena, so interleaved intern/nameOf is
quadratic in the arena. The cache holds owned copies (two objects, once per name ever asked, none for a
name never asked). `tokens.last().endByte` is 0 (EOF carries no span), so the size hint walks back to the
last real token.

### Result — 2026-09-20, every allocation attributed by tag and phase, and what the instrument costs

`--allocations-by-tag[=<phase>]` counts every `__mm_alloc` a `--debugstream` compiler performs, by
allocation tag and by compile phase: the traced `__mm_alloc` steps a 2048-bucket (count, bytes) table at
a `.data` label with two atomic adds, the compiler samples the table at each main-thread phase boundary
and folds the delta into the phase's row, `--metrics` carries it as `churn` rows, and
`__Builtins.mmAllocTotalByTag(i)` / `mmAllocBytesByTag(i)` read it from any program. The residency
census (above) ranks what is LIVE at a boundary; this ranks what was ASKED FOR, which the census cannot
see when the object dies before the boundary.

**The reading** (`--debugstream` self-compile of this tree, AMD Ryzen 7 5800X, x64-windows,
`--log=compiler:debug --allocations-by-tag --metrics`): 308,491,126 allocations across the sampled
boundaries, equal to `mmAllocTotal()` at the last one (the self-check); the TSV `total` row reads
308,518,324, the difference being the report's own formatting after the last boundary. By phase:

| phase | allocations | share |
| --- | ---: | ---: |
| regalloc | 164,329,279 | 53.3% |
| frontEndPool | 58,283,765 | 18.9% |
| merge | 30,704,684 | 10.0% |
| stdFanOut | 16,672,989 | 5.4% |
| lowerMaxonToStd | 7,475,906 | 2.4% |
| semanticCheck | 6,068,753 | 2.0% |
| inlineLeaves | 4,164,122 | 1.4% |
| signatures | 4,128,967 | 1.3% |

Within regalloc, `splitting` is 121,600,046 of the 164M. The whole table at regalloc, top ten:

| tag | allocations | bytes |
| --- | ---: | ---: |
| `__Tuple4.bool.int.bool.int` | 50,711,248 | 1,622,759,936 |
| `__Tuple2.bool.int` | 23,090,847 | 369,453,552 |
| HallVerdict | 18,844,963 | 452,279,112 |
| LiveAcrossSpan | 11,166,605 | 267,998,520 |
| BlockLastUse | 10,796,165 | 172,738,640 |
| TargetVReg | 9,637,625 | 154,202,000 |
| ArrayRecord | 9,389,609 | 450,701,232 |
| ElementBuffer | 7,858,608 | 4,550,863,296 |
| TargetOp | 7,130,590 | 399,313,040 |
| BlockPeakSlot | 3,599,506 | 86,388,144 |

⭐ **74M of the compile's 308M allocations are two anonymous tuple boxes inside the register allocator**
(`__Tuple4.bool.int.bool.int` and `__Tuple2.bool.int`), and another 41M are three small verdict/span
records (`HallVerdict`, `LiveAcrossSpan`, `BlockLastUse`). None of them appears in the residency census
because each dies within the call that made it. The front end's top rows are what the census already
showed — `frontEndPool`: ArrayRecord 20.7M, ElementBuffer 16.2M, Token 4.67M, MaxonType 3.17M,
StringRecord 2.09M; `merge`: ArrayRecord 13.1M, MaxonOp 5.47M, MaxonType 3.31M, ElementBuffer 3.28M,
SourceRange 2.74M; `stdFanOut`: ArrayRecord 6.17M, ElementBuffer 5.02M, StdOp 2.46M.

**Cost.** Traced compiler, self-compile: 40,951 ms without the flag against 48,963 ms with
`--log=compiler:debug --allocations-by-tag --metrics` — an upper bound on the instrument, since the
control carried neither the residency sampling nor the TSV write. The untraced `__mm_alloc` is unchanged
(the `arrays`, `strings`, `stdlib-loading` and `mm-trace` fragments drifted by nothing but the 32 KiB
`.data` table a traced build now carries ahead of `__slab_arena_list`).

**Ladder against a control built from BASE `a218c9c941` through the same compiler, interleaved, two
runs each:** total allocations +383…+442 at every rung — a flat constant (the two reader entries every
heap program installs and optimizes: `installRuntime` +136, `optimizeEmittedBand` +128,
`foldEmittedConstOperands` +88), no slope; ratios 1.34 1.54 1.70 1.84 1.92 per doubling, unchanged.

### Result — 2026-09-20, regalloc's per-op verdicts stop allocating

The reading above put 121.6M of a self-compile's 308M allocations inside the register allocator's
`splitting` sub-phase: per op of the pressure sweep — per block, per op, per split iteration —
`opTransientDefOf` returned a `(bool, ValueId, bool, ValueId)` box, `opConfinedTransient` a
`(bool, ValueId)` box, `hallVerdictAt` and `confinementOnly` a `HallVerdict` union each, and the peak
walk a `LiveAcrossSpan`, a `BlockLastUse` and a `BlockPeakSlot` per candidate. Now the two transient
verdicts are inline packed records naming the def by OPERAND INDEX (34 and 33 bits; two `ValueId`s
would be 128), `BlockLastUse` is an inline record over a `u32` position that `seqAt`'s own bound makes
exact, and `HallVerdict`, `LiveAcrossSpan` and `BlockPeakSlot` are refilled in place on function-owned
scratch (`HallScratch.verdict`, `SplitScratch.span`, two on `PressureIndex` because the verifier holds
both of one index's answers). `OperandIndex` narrowed to `u32` so the records fit a word, and
`packOperand` now refuses a constraint arg past its 8-bit field instead of OR-ing it in unmasked. The
allocator's decisions are unchanged: the rung-0 ladder corpus compiled by the control and by this tree
is byte-identical, and every regalloc golden compared.

⚠ `withIterator()` on the operand list is a heap object per call: with it the sweep read WORSE than
before (12,100 extra allocations for 560 added statements against the baseline's 3,364). A plain index
loop is the shape on a per-op path.

**Gate:** `tests/cli/regalloc-splitting-allocates-per-split-not-per-op` — `splitting` allocations for a
90-statement body against a 650-statement one: 96,175 → 99,539 before (+3,364, at least one box per
op); 26,111 → 26,115 after (+4).

**Self-compile, `--debugstream` with `--allocations-by-tag`, same host as the reading above:**

| | before | after |
| --- | ---: | ---: |
| allocations, whole compile | 308,518,324 | 190,382,674 |
| regalloc | 164,329,279 | 46,191,972 |
| regalloc:splitting | 121,600,046 | 5,630,941 |
| regalloc:liveness | 5,532,587 | 3,344,606 |

At regalloc the tags read `__Tuple4.bool.int.bool.int` 0 (was 50.7M), `__Tuple2.bool.int` 0 (23.1M),
`HallVerdict` 11,597 (18.8M), `LiveAcrossSpan` 11,588 (11.2M), `BlockLastUse` 0 (10.8M),
`BlockPeakSlot` 23,176 (3.6M) — one or two per function, none per op. The peak-allocating phase is now
`frontEndPool` (58.3M); regalloc's remaining rows are `TargetVReg` 9.64M, `ArrayRecord` 9.40M,
`ElementBuffer` 7.86M, `TargetOp` 7.13M, `ColdRunAt` 2.77M — the per-op rebuilds of `colorTargetOp` and
`substituteValueInOp`, and the per-function scratch arrays.

**Ladder against a control built from 13dcc9c76a, interleaved, two runs each:** total allocations
−466,086 at rung 0 (−6.3%) to −11,078,023 at rung 5 (−12.1%), the whole of it in `regalloc`
(26,964,169 → 15,886,108 at rung 5); ratios 1.31 1.51 1.68 1.82 1.91 per doubling (1.34 … 1.92 before —
the per-op term was the steepest). CPU within the noise band (−1.0% at rung 5).

### Result — 2026-09-20, a `bool` half joins the two-register tuple return convention

A tuple element declared `bool` occupies an 8-byte slot but is stored and loaded as `i1`, and
`ValueTupleReturn`'s half predicate admitted only `i64`, so every `(bool, X)` and `(X, bool)` return was a
16-byte box per call while `(Num, Num)` came back in the two return registers. The predicate now admits
`i1` beside `i64` — on x64 an `i1` is `setcc` + `movzx`, on arm64 `cset`, both a clean zero-extended 0/1
in a full general-purpose register, the flag register is moved full width, and wasm coerces at every
push — so the register arms and the in-frame arm take a bool half alike; float stays refused. Cases in
`specs/tuples.md`: `a-bool-half-pair-returns-in-registers` (the in-frame elision), `…-from-two-call-sites`
(the register convention, bool high) and `a-bool-half-pair-return-is-read-back-correctly` (bool low, on
every lane including wasm, where the flag local is `i64` and each consumer wraps).

**Ladder against a control built from 72e336c5df, interleaved, two runs each:** Δ0 in every column
(±30 allocations, noise) and byte-identical code at every rung — the corpus has no two-element tuple
return with a bool half, so the instrument is blind to this change. What it reaches: every user
program returning a `(value, ok)` pair, `stdlib/helpers/sort/pdqsort.maxon`'s `partition` (a box per
partition step before), and the compiler's own `constDefInfo` in `SplitLiveRanges.maxon` on its next
generation (7,092 `__Tuple2.int.bool` boxes per self-compile in the stage-2 reading above).

### Result — 2026-09-22, the sidecar's per-value live runs are grouped once instead of rescanned per value

`MxdbgEmit.mergedLiveRanges` filtered the whole of `DebugFunctionRange.localRanges` by `valueOrdinal`,
and `collectPlacedRows` called it once per named value of the function — an O(n) scan inside an O(n)
walk, so writing one function's local records cost O(values x runs) where the new per-(value, live-run)
rows made both terms grow together. `DebugRunsByOrdinal.over` now groups the rows by ordinal in one
counting pass per function and `mergedLiveRanges` reads only its own group: O(values + runs).

**Interleaved A/B on `maxon build maxon-bin` (the compiler itself, 12.45 MB sidecar, 23,107 functions
with debug locals), control built from the same tree with only `mergedLiveRanges` restored, three
rounds alternating:** `phase:writeDebugInfo` wall 430.0 / 429.7 / 536.9 ms control against
398.7 / 408.7 / 461.8 ms — the fixed binary faster in every round (-7.3% / -4.9% / -14.0%; the third
round's pair is inflated by load, which is why it is reported as a pair rather than dropped).
Allocations are exact and reproducible: 2,088,526 -> 2,157,847 (+69,321) and 238,569,104 ->
244,005,704 bytes. The +69,321 is exactly three arrays per function that has debug locals (3 x 23,107):
the ordinal-start column, the fill cursor and the ordered row copy. It is linear in function count and
it buys the removal of a term that is quadratic in a function's local count.

**Ladder (`run_scale_test`, 6 rungs) against the pre-change run of the same tree at the same path:**
`phase:writeDebugInfo` allocations 52,448 / 67,819 / 100,028 / 161,248 / 286,761 / 537,610 before and
53,261 / 68,680 / 100,985 / 162,397 / 288,294 / 539,911 after — the flat-per-rung +813 rising to +2,301
is the per-function term above, growing with the corpus's function count and not faster. CPU per rung
38.6M / 55.8M / 69.9M / 116.8M / 230.0M / 492.2M before and 33.9M / 43.9M / 72.1M / 116.1M / 227.7M /
456.0M after; the last doubling reads x2.14 before and x2.00 after. **The corpus barely expresses this
change:** its generated functions carry few named values, so `values x runs` is small there and the
term removed is most of a percent rather than most of the phase. The compiler's own source, where a
single function carries tens of locals with several live runs each, is where the A/B above reads it.

### Result — 2026-09-22, the debugger's hold question is free at the dequeue

`emitGtTombstoneHandback`'s `hand` block — the one place `__sched_find_runnable` and `__gt_strand_next`
hand a dequeued green thread over to a machine — now loads `__dbg_ctl` and branches before it returns the
candidate. With a debugger attached and holding that thread, the SCHEDULER puts the candidate back on the
tail of the queue it came off (`__gt_enqueue` for the global queue, `__gt_coro_enqueue` for a strand),
backs the machine off for the shortest interval the host honours, and retries; the thread never leaves the
scheduler's own structures, so `__sched_checkdead` keeps seeing a machine running and a release needs no
wake. With nothing attached — every program that is not being debugged — the whole gate is one load and
one not-taken branch. The carve hook (`__gt_free_get`'s carve arm, which registers a new record on the
agent's roster) sits behind the same load.

**Interleaved A/B, 300 pairs, `service-torture` at 480,000 messages (`rounds = 40000`),
`MAXON_MAX_PROCS=4`, alternating binary by binary so drift lands on both arms.** The control compiler is
this tree with `emitDebugAgentHoldGate` and `emitDebugAgentCarveHook` forced down their no-agent arms and
nothing else changed; both compilers were built by one command from one slot, and both test binaries by
those two compilers. All 1,200 runs exited 42 and `aggregate` was identical throughout.

Wall, hooked against unhooked: medians **334 ms / 333 ms** (+0.30%), means 354.9 / 358.7, minima 322 /
319, p90 427 / 429. The hooked arm was faster in 133 of the 300 pairs.

**The null control is the reading that settles it — the SAME hooked binary in both arms, 300 more pairs:**
medians **332 ms / 331 ms** (+0.45%), minima **321 / 318**, faster in 151 of 300. The null control's
median gap is LARGER than the real one's, and the minima differ by **+3 ms in both comparisons alike** —
so the whole of the observed difference is the arm-order effect this harness has against itself, and the
hook is free at this resolution. ⚠ **A run of `service-torture` is ~334 ms and carries ~139,000 steals, so
the gate is executed on the order of a hundred thousand times per run**; what the measurement bounds is a
load-and-branch at that rate, not the absence of one.

**What it costs, stated as code rather than as a number.** One load and one not-taken branch per
hand-over and per carve, both behind `__dbg_ctl`; and — only while a hold is actually placed — a
re-enqueue plus a `shortSleep` per refused dequeue, which is the documented cost of holding a thread.
⚠ **The stage also lays five `.data` words into every x64-windows program**: `__sched_tls_teb_offset`,
`__sched_allm`, `__sched_preempt_ext_lock` and `__sched_lock`, which the agent reads to find the machines
and to hold them still, and `__ds_base`, which it reads at a stop for the DebugStream trace mark. The first
four were previously laid out only under `usesGt` and the fifth only under `--debugstream`, so the
`data {` block of every golden in the corpus moves by one label; the drift is that and nothing else.
### Result — 2026-09-22, E3167's signature walk resolves a name by map rather than by scan

`checkSignatureVisibility` resolves every named type in every audited signature through
`ProgramSignatures.declaredTypeNameIn`, whose generic-alias and interface arms each SCANNED an
append-only array — `genericAliasDecls` (1,035 entries in this tree) and `interfaceDeclSites` — so the
new pass was O(signature positions × declarations), with the interface arm on the fallthrough that
every name not held by another kind reaches. Both are now keyed by name through an index built
LAZILY at the first lookup and extended from a watermark, which is what keeps the cost off the front
end: built eagerly beside the two pushes, the populated maps travel with every worker's copy of
`ProgramSignatures` and cost +3,144 (rung 0) to +10,071 (rung 5) allocations in `frontEndPool` —
about twelve copies of their entries — which ate most of the win. Built lazily, the workers copy two
empty maps (+~180 allocations, flat across the ladder) and the whole-module pass builds the index once.

Two per-signature strings were also computed on the path where nothing is reported: the function's
diagnostic spelling (`String.from(diagnosticCalleeSpelling(…))`, once per audited function) and the
position phrase (`"in the type of parameter '…'"`, once per parameter). Both are now unions the walk
carries and the message renders — `SignatureSpelling` and `SignaturePosition` — so a compile with no
E3167 builds neither.

**Ladder before/after on one host, same corpus, sequential (not an interleaved two-compiler A/B — the
subject is an uncommitted change, so there is no control binary), `phase:checkSignatureVisibility`:**

| rung | allocs before | allocs after | bytes before | bytes after | CPU before | CPU after |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0 | 43,371 | 37,683 | 3,406,567 | 2,838,604 | 22,244,731 | 18,291,117 |
| 1 | 46,050 | 40,111 | 3,608,070 | 3,015,074 | 23,669,957 | 20,356,660 |
| 2 | 51,408 | 44,967 | 4,011,588 | 3,368,294 | 26,514,668 | 21,363,417 |
| 3 | 62,125 | 54,688 | 4,832,840 | 4,091,870 | 30,916,436 | 27,740,074 |
| 4 | 83,558 | 74,113 | 6,466,556 | 5,524,056 | 42,785,888 | 36,213,880 |
| 5 | 126,424 | 112,971 | 9,756,812 | 8,415,872 | 66,847,818 | 53,619,535 |

The per-rung DELTA doubles on both curves (after: 2,428 / 4,856 / 9,721 / 19,425 / 38,858), so the
phase was linear before and is linear after — what moved is its constant, by −11% in allocations,
−14% in bytes and −20% in CPU at rung 5. Whole-compile allocations −5,497 (rung 0) to −13,271
(rung 5); `phase:signatures` is unchanged to the allocation, and `codeBytes` is identical at every
rung. The ladder's scan lengths are the stdlib's, not the corpus's — 8 interfaces and 19 generic
aliases at rung 0 against this tree's 19 and 1,035 — so it understates what the scans cost a
compiler-sized program.

⚠ **The corpus generator itself was refused by E3167** and is fixed in the same change:
`ScaleCorpus.maxon` declared `ScaleInt` file-private in every generated file while the driver
functions naming it are `public`, and three generated helper types kept an `export` on a `create`
returning their own file-private `Self`. 156 E3167 errors at rung 0, the run exiting 1 before any
reading. `ScaleIntAliasDecl` is now `public`; the three members are file-private, which is what the
types they return already were.

**Filed, not fixed — two contest-only scans of the same shape.**
`ProgramSignatures.scopedGenericAliasDecl` ranks every declaration filed under a name and
`scopedTupleClaimant` ranks a name's claimant map, both per LOOKUP, and both sit behind a contest
probe that misses in every program in the corpus and in the compiler's own sources
(`settleGenericAliasContest`'s fixpoint does not run at all there). Measured: zero on every rung.
The trigger that would make them bend is a program where a generic-alias or tuple-alias name is
declared by two files that disagree AND is referenced across the program — then each reference pays
the declaration count. Curing them means settling the winner per (name, reading file) at
`recordGenericAliasContest` instead of ranking per read, which is the contested-name machinery this
tree has had subtle wrong answers in before; it was left for a change that can gate it on the
contested cases directly.

⛔ **The scale corpus's TEXT moved in this commit, so a row logged before it is not a control for a row
logged after it.** `ScaleCorpus.maxon` now emits `public` on `ScaleInt` and drops `export` from three
generated members, which changes the bytes every rung compiles. Compare against a row minted from this
commit or later, or re-mint the baseline.

### Result — 2026-09-27, the out-of-process debugger REMOVES a fixed cost from every compile

The change that replaces the in-process debug agent with an out-of-process debugger was measured for a
bend and has none. The allocation ladder is linear at every rung — ×1.32 ×1.49 ×1.68 ×1.83 ×1.90 — and
the change is a net **reduction** at every rung, not a cost.

| rung | HEAD `1d3610cc8e` | with the change | delta |
|---|---|---|---|
| 0 | 8,704,332 | 8,059,541 | −644,791 (−7.41%) |
| 1 | 11,893,589 | 10,664,390 | −1,229,199 (−10.33%) |
| 2 | 17,218,080 | 15,892,178 | −1,325,902 (−7.70%) |
| 3 | 28,033,655 | 26,711,357 | −1,322,298 (−4.72%) |
| 4 | 50,054,575 | 48,939,255 | −1,115,320 (−2.23%) |
| 5 | 94,287,844 | 93,225,200 | −1,062,644 (−1.13%) |
| 5 bytes | 12,691,706,842 | 12,597,062,456 | −94,644,386 (−0.75%) |

**The saving is FIXED per compile, and the per-phase deltas are what prove it** — flat across all six
rungs, which is the signature of less library and runtime source being read rather than less work per
element: `phase:regalloc` −207,2xx, `phase:parse` −145,4xx, `phase:stdFanOut` −128,8xx,
`phase:signatures` −104,xxx, `phase:merge` −104,4xx, `phase:inlineLeaves` −51,4xx, `phase:lex` −33,889
(exactly, every rung). The cause is the deletion of `runtime/DebugAgent.maxon` (tier source read on
every compile), `Compiler/Runtime/DebugAgentRuntime.maxon` (−513 lines of emitted runtime, which is the
flat regalloc term), `Compiler/Debug/DebugControlLayout.maxon` (−336), the four hand-assembled agent
chunks in `X64Runtime.maxon` (−294), and one fewer `StdOp` variant off every exhaustive match.

**One term grows with the rung, and it is owed.** `phase:writeDebugInfo` runs −33,823 −34,860 −27,659
−19,391 −2,847 **+30,168** — a flat −34k plus a per-function term worth ~+64k at rung 5, 0.07% of the
compile. `SidecarProvenance.originOf` now asks `isRuntimeSourceFile` before `isLibrarySourceFile` once
per function chunk, so a frame can be filed as `MxdbgOrigin.runtime`. That classification is the whole
point of the v9 origin word: a debugger reading a foreign process must tell a runtime frame from a
library one, and refusing a breakpoint by origin is what replaces the deleted tier's `__symtable` bit.

⛔ **Two readings taken from a SINGLE ladder run were both wrong, and the same instrument corrected
both.** A rung-5 total read +4,995,030 against the 2026-09-23 row and was attributed to this change: the
row was five commits old, three of them runtime commits, and an interleaved A/B shows HEAD alone is
+6,104,918 on it while the change hands ~1.06M back. And `regalloc:splitting` read ×2.54 per doubling,
which named it the only phase above ×2: `DefaultRepeatCount` is 1, that rung-5 CPU sample sat **32%
above the minimum of three**, and the true ratio is ×1.95 with no rung in either arm above ×2.06 — the
exact allocation column agreeing at ×1.86/×1.90. ⇒ **a CPU column from one sample cannot name a bend,
and a log row is a control only for the commit it was minted from.**

**The instrument.** `git archive HEAD` and the working tree built into two arms in the scratchpad from
one seed, each self-compiled to byte stability (ctrl 15,898,397 bytes over three stages; tree
15,840,744 over two), then **swapped into one directory and run from there**, because the allocation
column carries a term in the compiler's own path length. Three interleaved cycles; reproducibility
spread ≤153 allocations out of 8.7M–94M, four orders of magnitude below the deltas above.

**The scheduler's new gate is free when nothing is debugged**, confirmed at machine-op level rather than
by reading source. The hand-off gate is one `__gt_hold_epoch` load, one compare and a not-taken branch,
with every arm behind it `BlockHeat.cold` and emitted 130 lines away; the locked-M road in
`buildSchedLoop` is one load of `m->lockedGt` off an M pointer already live in `rbx`, one not-taken
branch, falling through unchanged. This is emitted runtime, so it is charged to every Maxon program
ever compiled.

**Filed, not fixed.** `SidecarProvenance.originOf` resolves the same file's provenance twice per
function (`Compiler/Debug/MxdbgEmit.maxon:689`), worth about half of the +64k — a constant factor, and
collapsing it needs either a third exported predicate in `Queries.maxon` or the library rule restated at
the call site. `emitLoadGlobalWord` emits `leaRegGlobal` + `loadRegBaseDisp` where x64 has a single
RIP-relative `mov`, which is pre-existing, affects every runtime global read in every program, and is an
isel change with reach far beyond this diff.

### Result — 2026-10-10, the memory-safety change's self-compile cost, attributed

The tree's own compiler building the tree (`build maxon-bin --metrics`), two runs per arm on one machine,
raw: HEAD's compiler on HEAD's tree **57.94 s / 133.0 G ticks** and **56.97 s / 131.1 G**; this tree's
compiler on this tree **61.29 s / 143.2 G** and **61.53 s / 143.3 G** (the stage-2 and stage-3 compilers,
byte-identical, SHA-256 `205C1F2CC2020F5E47E16B12272468AAF093529D1C9E650006E1AE76479317F4`). Before the
optimization pass the same tree read 64.24 s / 152.1 G and 63.71 s / 150.4 G. Mean wall: HEAD 57.45 s,
before 63.97 s (+11.3%), after 61.41 s (+6.9%); against the 56.7 s anchor the figure is +8.3%.

| phase (wall, s) | HEAD | before | after |
|---|---|---|---|
| semanticCheck | 10.05 | 13.82 | 11.61 |
| parse (workers' summed wall) | 20.05 | 22.85 | 21.82 |
| frontEndPool | 5.95 | 6.46 | 6.37 |
| unattributed | 3.46 | 4.49 | 3.99 |
| regalloc / isel / encode | 14.82 / 4.30 / 3.38 | 14.93 / 4.35 / 3.45 | 15.04 / 4.44 / 3.50 |

Allocations: HEAD 303.5 M, before 341.7 M, after 303.0 M. `phase:semanticCheck` allocates 43.5 M on HEAD,
66.2 M before and 29.1 M after.

**Where the remaining +4.0 s is.** The emitted code grew 5.4% (18,709,388 → 19,723,122 bytes) and the
code-proportional phases moved with it (regalloc +1.5%, isel +3%, encode +3.6%, inlineLeaves +5%,
lowerMaxonToStd +6%): 56.7 s scaled by the code growth is 59.8 s, which is what a compiler spending nothing
on the new passes would read. The rest is main-thread `semanticCheck`, +1.56 s over HEAD. Sampling profile
(samples of the main thread's `semanticCheck`, 1,037 on this tree against 869 on HEAD's): `resolveHoldMarkers`
54, the permanence settle 33, `checkStorageDoors` +32, `checkCalls` +37, `settleSummaries` +17; the effect
summary is 365 samples against 399 for HEAD's `checkDiscardedResults`. Parse and lex run on the worker pool, so their summed wall is
not elapsed time; only the pool's drain (`frontEndPool`) is.

**What the optimization pass removed**, each seen as a profile-sample delta and then as a phase delta:

- `ProgramSignatures.settledDeclarations()` returned the record counted, so every read paid a retain and a
  `__destruct_SettledDeclarations` release: parse wall 23.7 → 21.9 s. The accessor hands back no reference
  now (the borrowed field getter, below), so a read through it is a branch and loads with no count traffic.
- `arrayMutationOf` and `runtimeCalleeStoreShape` asked `reservedCalleeReasonOf` per call, whose non-`__` arm
  slices the name apart (~23 allocations a call): `semanticCheck` −37 M allocations in all with the items
  below, the effect summary from +88 samples to +29 over HEAD. They ask the reason's first clause directly,
  `wearsTheCompilerInternalPrefix`; `receiverWritingRuntimeCallee` and the hold judge classify a callee once
  instead of three to five times.
- The unguarded-chain proof read `TargetOp.rawValue` for every op of every function; a per-variant memo
  (`PointerCallMemo`) makes it one column probe (49 → 9 samples on that line).
- `ProvenanceTracer.indexDefinitions` rebuilt the use-count column on every re-index, and the four permanence
  passes re-index every record-returning function; the column is now built when a use-count question is asked.
- `maxonOpResultValue` boxed a union per op in the effect summary, the value-origin recorders and
  `FunctionValueOrigins.fill`; `maxonOpDefinedValue` answers by `throws AbsentError` and the union form wraps it.
- `overloadRegistrationBaseName` split a `String` per call and now slices once; `isBuiltinConformanceImplName`
  slices only a name under `int.` / `float.` / `bool.` / `String.`; the ownership and release callee rosters
  are gated by the prefix every member wears.

**Filed, not fixed.** `resolveHoldMarkers` scans every op of every function twice (events, then windows),
and the four permanence passes each re-index every function that returns a record; curing them means
demand-driven events (only the callees of a marker's window) and one definition index shared by the settles.
The effect summary walks every node twice and is the largest single cost in `semanticCheck`. No scale ladder
was run for this pass: the figures above are the compiler's own self-compile.

### Result — 2026-10-10, the memory-safety change on the same input, and a borrowed field getter

The 5% rule is judged on one input compiled by both compilers, not on each compiler building its own source:
the ladder's generated programs (`.scale-tmp/rung0` to `rung5`, 49 to 452 files, 0.17 to 5.0 MB), compiled from
one directory by HEAD's compiler (`74931c8e2`, built by itself, run from its own checkout so it reads HEAD's
stdlib and runtime) and by this tree's, with `build <rung> --metrics`. Wall and ticks are the `total` row, the
least of three samples for HEAD and two for the tree (rung 0: seven and six), the two compilers alternated.

| rung | HEAD wall (s) | tree wall (s) | | HEAD ticks (G) | tree ticks (G) | | allocations HEAD → tree |
|---|---|---|---|---|---|---|---|
| 0 | 1.341 | 1.341 | −0.0% | 2.792 | 2.813 | +0.8% | 7,548,647 → 7,975,108 (+5.7%) |
| 1 | 2.040 | 2.053 | +0.7% | 3.744 | 3.767 | +0.6% | 10,277,065 → 10,712,802 (+4.2%) |
| 2 | 3.490 | 3.454 | −1.0% | 5.660 | 5.517 | −2.5% | 15,742,326 → 16,183,667 (+2.8%) |
| 3 | 6.618 | 6.467 | −2.3% | 9.672 | 9.358 | −3.2% | 26,705,269 → 27,162,822 (+1.7%) |
| 4 | 12.672 | 12.425 | −1.9% | 17.890 | 17.218 | −3.8% | 48,772,181 → 49,270,552 (+1.0%) |
| 5 | 25.306 | 25.044 | −1.0% | 35.795 | 34.503 | −3.6% | 93,488,508 → 94,075,350 (+0.6%) |

Per-doubling ratios, rung r+1 over rung r, HEAD then tree. Wall: 1.521 / 1.532, 1.711 / 1.682, 1.897 / 1.873,
1.915 / 1.921, 1.997 / 2.016. Ticks: 1.341 / 1.339, 1.512 / 1.464, 1.709 / 1.696, 1.850 / 1.840, 2.001 / 2.004.
Both compilers are linear in the program, and the tree's fixed cost is the +426 K allocations at rung 0 that
the signature fold and the new checks spend on the stdlib.

The emitted programs differ by 658 bytes at every rung (273,015 bytes at rung 0 against 272,357; 3,667,075
against 3,666,417 at rung 5), so the compiler is not compiling more code for the same input.

**What moved the tree from +5% to parity**, each measured as an A/B of two compilers that differ in that change
alone (rung 5, then rungs 3 and 4 in brackets):

- **A method whose every `return` is `self.<field>` hands back no reference.** `ProgramSignatures.settledDeclarations()`
  is one: it returned the record counted, so each of its reads paid a retain and a `__destruct_SettledDeclarations`.
  The sweep proves the shape (an instance method with no parameter but its receiver, not generic, not `throws`, every
  `return` of the form `return self.<ident>`), `Parser.emitOwnedValueReturn` then skips the promotion of the
  returned record, and `Parser.emitCall` treats the call's result as a read of a rebindable slot of its receiver,
  exactly as it treats the field read `receiver.field`. The hold resolver follows the chain through the call to
  the receiver's field, so a hold on the result is deleted where nothing in its window stores to that field or
  releases the receiver, and lowered to a retain otherwise. A name that an interface declares as a requirement
  (`current`, `advance`, `toString`, `hash`, `equals`, `compare`, `clone` among the stdlib's) is excluded, since a
  witness dispatch expects the counted reference. With the accessor read as `self.settledDeclarations()` at all
  419 sites that had been hand-inlined, `Holder.view` in a probe compiles to a load of the flag, a branch and a load
  of the field with no `__destruct`, and the two compilers read: counted accessor 26.390 s / 36.99 G, borrowed
  25.645 s / 36.68 G at rung 5 (−2.8% wall, −0.8% ticks; rungs 3 and 4: −0.5% and −0.6% wall), and the borrowed
  getter against the hand-inlined copies is a tie (25.921 s / 36.73 G, one sample, against 25.645 s / 36.68 G).
  `ir-specs/borrowed-field-getters.md` pins the probe; under the compiler that had the copies both pins fail.
- **`Parser.kindAt` and `Parser.at` read the kind without copying the token.** Both went through `tokenAt`, which
  returns a counted `Token`, so every kind test in the sweep and the parse paid a retain, a release and a
  `__destruct_Token`. `kindAt` now indexes the token array and reads `.kind` of the borrowed element; `at` asks
  `kindAt`. Rung 5: 25.645 s / 36.68 G → 25.239 s / 34.83 G (−1.6% wall, −5.0% ticks; rungs 3 and 4: −3.8% and
  −4.2% wall, −8.1% and −7.3% ticks). The by-reference scan `cellLocalNamesIn` tests the cheap argument-position
  and following-token kinds before it copies a token for `tokenCanBeAName`, and no longer asks that twice.

**For information, the compiler building itself:** 60.3 s for both the stage-3 compiler and the census build
(61.5 s and 61.2 s for the first two stages, 62.6 s for the one built by the pre-`kindAt` compiler), against HEAD's
57.45 s. The emitted code is 19,764,810 bytes against HEAD's 18,709,388 (+5.6%), and the tree has the new
passes to run, which is why that figure is not the gate. The stage-2 and stage-3 compilers are byte-identical
(SHA-256 `257CBE38ABD12F06E3637C554AD19D420192FDC506AE5FDE167C45B77167AE78`).

**Filed, not fixed.** `resolveHoldMarkers` still scans every op of every function twice, and the four
permanence passes still each re-index every function that returns a record. With the ladder at parity neither is
on the gate's path: the hold resolver is 3 of 34 main-thread `semanticCheck` samples at rung 4.

### Result — 2026-10-13, `inlineLeaves`' register-budget checks stop listing live-in sets per block

`inlineLeaves` read ×3.5–4.0 per doubling on every inliner ladder. Its register-budget checks built a whole
function's live-in list per block, blocks times values, for every caller and for every callee whose answer
was not already known; the splice path found a callee's site and re-coordinated the pending sites by scans.

The body half now asks `StdLiveness.peakLiveIn`, which walks each value's live range once, counts only the
queried blocks (loop headers, or every block of a loopless body) and stops once the peak passes what the
budget leaves. The caller half cuts the caller after each call site, so a site's live-across set is its
continuation node's live-in, and caps each site's list at the budget plus one. Both prune a range walk to the
nodes a queried node of higher rank than the value's def reaches. The splice path looks a site up by callee,
sorts once, and finds the nearest spliced site by binary search.

Measured with `phase:inlineLeaves` on `tests/ladders/gentryeach.sh <N> each`, one function of N
`let sᵢ = try make(seed + i) otherwise return 0` sites, N = 500 to 4000:

| | before | after |
|---|---|---|
| ticks at N = 4000 | 9.4 G | 0.29 G |
| bytes allocated at N = 4000 | 3.23 GB | 39 MB |
| per doubling, every ladder | ×3.5–4.0 | ×1.8–2.1 |

Inline decisions are unchanged and the emitted IR is byte-identical. The self-compile is within 0.3%.

### Result — 2026-10-14, exits that leave owners behind share one release chain

Owned-value cleanup at exits cost owners × exits. A `return` handing back a binding from the middle of the
owned stack emitted the drops of every other owner unshared, and each throwing call in a block-form `try`
had its own landing pad releasing every owner bound so far.

Each exit shape now has one lazily built release chain per loop context and floor. Its entries are ranked in
binding order, and the entry at rank r drops that owner and every one below it, down to the shape's exit
terminal or the `try`'s error block. An exit drops its innermost owner inline and branches into the entry
below it, so every exit reuses the nodes the earlier ones built. A handed-off owner is excluded from the
chain rather than removed from the owned stack: with up to three owners above it the exit gets its own copy
of those drops, and deeper it enters a flagged chain that compares a carried skip rank at each step. A move
written to an owner invalidates the chains from that owner's position up.

Measured on `tests/ladders/genreturns.sh <N>`, one function of N owned `String` bindings followed by N
guarded `return sᵢ` exits (the returns ladder), and `tests/ladders/gentryeach.sh <N> block`, N lets bound
by throwing calls inside one `try` block:

| | before | after |
|---|---|---|
| returns ladder, total compile at N = 1000 | 347 s | 3.1 s |
| returns ladder, executable at N = 1000 | 7.28 MB | 487 KB |
| `gentryeach.sh block`, total compile at N = 200 | 17.7 s | 0.47 s |
| total compile per doubling, both ladders | ×3.9 rising to ×7.9 | ×2.0–2.2 |

Runtime benchmarks are unchanged.

### Result — 2026-10-14, a reassigned owner and a routed throw stay on the shared chain

Two exit families still fell off the shared chains. An owner reassigned between exits invalidated every
node from its rank up at each write, and a throw routed to a block-form `try`'s handler was barred from the
flagged chain, so each built its own copies.

A reassigned owner's current value now travels to its node as an edge argument (a lane), and the chain
rechecks only the positions written since the last exit. A routed throw takes the flagged chain, with the
fused error-union phi appended to the skip nodes' edges too.

Measured on `tests/ladders/genownedexits.sh <N> reassign` and `<N> box` at N = 500:

| | before | after |
|---|---|---|
| `reassign`, total compile | panicked after 618 s (`did not converge after 65536 splits`) | 3 s |
| `box`, total compile | 52 s | 3.7 s |
| `box`, executable | 5.76 MB | 662 KB |

### Result — 2026-10-14, cold exits and edge blocks stop fragmenting live ranges

Register-allocator liveness and splitting grew super-linearly on functions with many exits. The layout
interleaved cold panic blocks and critical-edge trampolines between hot blocks, which cut every long-lived
value's live range into Θ(n) layout runs.

The layout now places the cold blocks that reach no hot block after every other block, and each empty
critical-edge block immediately before its target, each partition in reverse postorder. The liveness skip
covers the stretch below a block that all leads forward to it, found with two max-segment-tree descents, and
resumes from the predecessors entering it, found by a merge-sort tree over the predecessor lists.

Measured on `tests/ladders/genownedexits.sh <N> box|fresh|lanes` and `tests/ladders/genreturns.sh <N>`,
splitting / liveness ms at N = 4000:

| | before | after |
|---|---|---|
| `box` | 40672 / 31227 | 9335 / 684 |
| `fresh` | 31516 / 15555 | 17224 / 511 |
| `lanes` | 95098 / 14562 | 76143 / 1325 |
| returns ladder | 5821 / 4844 | 5672 / 330 |
| per doubling, every ladder | | ×1.65–2.16 |

Over the 9 programs whose code changed, instructions grow 0.17%, and edge blocks placed before their target
add about 2% copies by changing the coalescing order. The runtime benchmarks are unchanged and the
self-compile is 0.45% slower.

### Result — 2026-10-19, one resolver answers what a qualified chain names

`scale-test --rungs=5` on arm64-macos, the tree as pushed (rebased on f42e3815b). Rung 5 is left out
because it dies in the arm64 backend's branch patching (`arm64PatchBranch19`, a conditional branch
beyond ±1 MiB), on the control compiler as well as this one.

| rung | allocs | × | bytes | × |
|---|---:|---:|---:|---:|
| 0 | 7,990,654 | – | 761,873,103 | – |
| 1 | 10,751,872 | ×1.34 | 1,122,122,225 | ×1.47 |
| 2 | 16,283,815 | ×1.51 | 1,840,241,286 | ×1.63 |
| 3 | 27,385,646 | ×1.68 | 3,306,587,737 | ×1.79 |
| 4 | 49,719,384 | ×1.81 | 6,275,053,848 | ×1.89 |

The optimizer's A/B on the first implementer round, against 01fe9943e, measured the change's own cost:
+6,332 / +6,879 / +8,022 / +10,148 / +14,504 allocations at rungs 0-4 (about 120 per namespace module in
`parse`). The later rounds removed a second and third resolution of the same chain and rebuilt the
prefix walk incrementally; the ladder above is linear. The corpus has one- and two-segment qualified
type references and qualified calls, but no qualified `spawn`/`async`/statics and no chain naming
nothing, so those paths are argued from reading only.

### Result — 2026-11-01, contested top-level names are indexed rather than scanned

Stage A of the Verona plan (directory-scoped top-level names, minted `<dir>~Name`) plus the optimize pass. Contested names were quadratic in six places: spelling respelling (`respelledText`, per guard message, symbol and type, O(spellings x text)), per-token claim resolution in `authorMintedTokens`, `bareBindingMeaning`'s site scan, one refusal slot per directory in `TypeNameAdmission`, `recordGenericFunctionTemplate`'s dedupe scan and `bareSpellingOf`. Each is now an index: an exact-mint map over word-boundary slices, (name, directory) holders with the full scan as the fallback, one representative user-nominal slot, a swept-site set and a mint-to-position map. Measured on N directories declaring one type name (contested minus control, N=128/256/512): total delta 378k / 747k / 1.49M allocations, against 4.7M / 13.2M / 41.3M at N=32/64/128 before. At 8 directories and 16 to 128 names each, `link` is 7.7k to 57k, against 223k at 64. The standing ladder moves +7.6k allocations at rung 0 to +25.8k at rung 5 (0.02 to 0.06%), because the corpus contests nothing: the new settled fields, roster indexes and per-template site insert.

### Result — 2026-11-02, a returned parameter is borrowed, retain/release pairs are cancelled, and runtime bodies tail-call

`borrowReturnedParameters` and `cancelRetainRelease` (item 15 of the wiki's [Design-refcount-optimization](https://github.com/maxon-lang/maxon/wiki/Design-refcount-optimization)), the `__managed_decref`/`__mm_decref` split into a lean hot path and a guarded `__managed_release`/`__mm_release`, and tail jumps for the compiler's own runtime bodies (`Targets/Shared/TailCalls.maxon`: x64 `jmp`, arm64 `b`, wasm `return_call`). On x64, the AES benchmark's `block-128-into` goes from 17.2 to 11.5 ns per call (0.699 of the control compiler's), and `block-128` reads 0.988 of it. The self-compile is 0.9% faster. The `inlineLeaves` phase, which now holds the two passes, costs 20 to 25% more and grows linearly: `tests/ladders/genreturnedparams.sh` (`straight` and `joins`) puts N retain/release pairs, N bypasses and N image-fork diamonds in one function.

### Result — 2026-11-02, the parser's if/else handling is linear in the number of blocks and arms

Two superlinear terms in the parser's `if`/`else` handling. The doors a binding awaits a read of were copied and re-deduplicated at every join, Θ(N³) over N `if`/`else` blocks; they are now a persistent DAG with a spent memo (`Compiler/MoveSiteLists.maxon`), so a join is O(1). Every arm of an `else if` chain rescanned the rest of the chain for its end and for the names it writes, Θ(N²); the chain's end is now computed once and handed down, and `assignedBindingsIn` reads a per-file index of the writes (`Compiler/WriteSiteIndex.maxon`), taking the cheaper of enumerating the writes in the extent and bisecting each mutable binding.

Measured on `tests/ladders/genifchain.sh <N> managed|arms|scalar`, `phase:parse` in G ticks at N = 8000, control compiler → this tree:

| shape | G ticks | allocations |
|---|---:|---:|
| `managed` (sequential joins) | 205 → 4.1 | 6.33 M → 6.19 M |
| `arms` (`else if` chain) | 309 → 3.0 | 69.1 M → 4.9 M |
| `scalar` (control) | 2.4 → 2.4 | 3.62 M → 3.61 M |

The allocations above the N = 1 floor double exactly per doubling of N in `managed` and `arms`. The self-compile costs +0.77% CPU (210.65 → 212.27 G ticks, mean of 3 interleaved runs).
### Result — 2026-11-02, an inlined element store detaches in line and stores once after the join

`inlineManagedPrimitives` expands an element `set` as its guards, a cold `__im_detach` block that calls `__managed_cow_detach` and rejoins, and ONE store after the join, so the stored value has one consumer, which the wasm lane needs. A checked store whose fast arm does the whole store refuses through the new `__managed_index_refused`, and a proven store at a known stride has no slow arm; a managed element and a stride fork keep the original call. `foldEstablishedGuards` credits the facts a writer's or a detach's return leaves true through one roster column, `managedCalleeReturnShape`. `inlineLeaves` tallies hot and cold ops apart, so the checked-set accessor `putElement` (27 hot ops and 9 cold) stays a leaf. On wasm32-wasi the AES benchmark, measured against Go's bitsliced implementation, reads 1.91x before and 1.18x after on ctr-128-16k, 2.71 and 1.98 on block-128, and 1.70 and about 1.15 on gcm-128-seal-16k; x64 does not move, because its AES runs on AES-NI. Over the IR pins the change moves, hot ops fall by 120 net and cold ops rise by 1,054, and frames grow by 16 to 32 bytes in functions that hold a store. The self-compile is 1.8% slower.

### Result — 2026-11-02, an array created at a known capacity of at most 256 bytes shares one allocation with its record

`__managed_create_sized(elementSize, capacity, length, elementDestroy)` replaces every create-then-reserve or create-then-resize pair, `FixedArray` creation included, and places a buffer of at most 256 bytes after the record in the same `__mm_alloc`. Creating such an array is one allocation and dropping it is one free. `clone` and `slice` of one copy the window, because the bytes end with their record. On x64 the AES benchmark, measured against Go with AES-NI, reads 2.90 before and 2.02 after on block-128 and 1.50 and 1.38 on keysetup-128; wasm32-wasi moves marginally. The self-compile is about 0.5% faster (86.28 s to 85.87 s, mean of 3 interleaved runs against a control compiler built from the base commit). `scale-test` allocations fall 0.53% at rung 0 and 0.55% at rung 5, bytes by under 0.03%, and CPU stays within -0.34% to +1.52% by rung.

### Result — 2026-11-02, a constant live across a cold call is rebuilt after it rather than saved and reloaded

A cold-run bracket (`ColdCallBracketPlan`) rebuilds a register whose holder is an integer constant (`movRegImm`, `movRegImm32`, `arm64MovImm`) with `mov reg, imm` after the run, and mints no save slot for it. Frames of functions that hold an element store shrink by 16 bytes (x64 56 to 40 and 64 to 48; arm64 by the same step), because the register the detach call clobbers holds the stored constant and no longer takes a slot. Over the IR pins the change moves, ops only fall: each constant loses its `storeSlotReg` and its `loadRegSlot` becomes one constant instruction. `regalloc` stays linear. The self-compile is within 1%.

### Result — 2026-11-02, the constant-time AES arm is rewritten in BearSSL `aes_ct64` form

The eight planes are fields of an `AesState` record in place of a `FixedArray`, whose every access paid an ownership check and a call that was not inlined. ShiftRows is two flat stages (rows 1 and 3 rotate by a nibble, then the bytes of rows 2 and 3 swap), the encrypt round fuses ShiftRows, MixColumns and the round key plane by plane (+12.8% on CTR and +10.6% on a block over separate passes), `ortho` is twelve unrolled delta swaps (a helper per swap cost 3.6%), counters are built as words, and the key schedule writes its planes through the closed form of the ortho of four identical blocks. A helper that returns two values is not inlined and costs about 40 ns per call, so the lane readers are two functions. On wasm32-wasi the AES benchmark reads, against Go's portable T-table build, 0.58 on ctr-128-16k, 0.35 to 0.46 on gcm-128-seal-16k, 1.20 on keysetup-128 and 2.05 to 2.52 on block-128, and 0.64 to 0.85 against the same algorithm in Go (`bench/aes/go/bitsliced.go`). The block gap is inherent to bitslicing: one block pays for a whole four-block batch. The software cipher on x64 is about 3 times faster.
### Result — 2026-11-02, `inlineLeaves` splices a pair-returning leaf and a function whose calls are all spliced away

A leaf whose only allocation is its two-word pair box (`TableCallProbe.allocatesAPairBox`, one return exit) is spliced, and `ValueTupleReturn` deletes the box once the pair is destructured. A function whose only refusal was a direct call to a module function becomes a leaf once those calls are spliced away: `followPromotedLeaves` runs a bounded fixpoint of at most 8 rounds that re-scans the touched callers and splices the promoted ones at the sites the first walk watched. The scale ladder stays linear: `inlineLeaves` allocations grow by 1.454 to 1.928 per doubling, the same as the control. At the top rung `inlineLeaves` costs 1.6% more allocations and 2.9% more CPU. The self-compile costs 0.18% to 0.4% more wall and CPU, and the compiler built by the new inliner compiles itself 0.8% faster in wall time and 1.1% faster in CPU. A pair leaf with two returns goes from 6 calls and 4 allocations in the first draft to 2 calls and 0 allocations.

### Result — 2026-11-03, `inlineLeaves` splices a wrapper over standing calls, and a pair keeps the two-register return where some callers need a record

A function whose only blockers are standing calls (the callee is `tooManyOps` or a `notALeaf` that cannot flip, a verdict that never reverts) is a wrapper. A wrapper inside the leaf budget is spliced per site where the caller's frame and register pressure allow it, judged as one batch per caller; a wrapper whose own busiest point is past the register budget is refused outright. A jump to a block with one entering edge that is not cold costs nothing against the leaf budget, since `BranchCleanup` elides it. `ValueTupleReturn` keeps the two-register return for a pair-returning callee when some call sites cannot consume the pair: those sites rebuild the record from the two registers (`buildThePairRecord`), and a callee whose every site would rebuild stays on the heap convention. In the AES software lane `aesShiftRowsWord` is composed of helpers and inlines flat, and `aesSlotLanes`, `aesPackColumns` and `AesState.lanes` return pairs in registers. The self-compile costs +3.33% CPU and +2.5% wall (min of 3, against bc33206e9); `inlineLeaves` costs 40% more, and the growth attributable to the pass is about 4.5%. The compile finds 1873 wrappers and splices 11679 of 16275 judged sites. The scale ladder is a constant factor of 1.007 to 1.14, with no bend. On wasm32-wasi the AES benchmark is neutral or faster on every workload, within ±0.8% noise on gcm-256-seal-16k and ctr-256.

### Result — 2026-11-03, an array is created at its size in one call: `create(n)` and `create(n, zeroed: false)`

`create(n)` builds `n` zero elements and `create(n, zeroed: false)` an empty array with room for `n`, each one `__managed_create_sized` call, and `create(0)` is the empty array `create()` builds. The stdlib's create-then-reserve and create-then-resize pairs, 67 files, are now one call each. The destroy walk is out of line in `__managed_destroy_range`, and `__managed_shrink_length` is the one shrink path of `set_length`, `resize` and `clear`, so the walk's callee-saved registers stay out of the release, clear, resize and set_length frames. On x64 the AES benchmark, as a time ratio to Go with AES-NI against 3ad3ebbe1, reads 2.05 before and 1.85 after on block-128, 1.41 and 1.32 on keysetup-128, and 1.20 and 1.05 on gcm-128-seal-64; wasm32-wasi block-128 reads 2.03 and 1.98. The self-compile costs 0.2% more, and the scale ladder is flat.
### Result — 2026-11-03, the slab doors serve a hit as a frameless leaf, and `__mm_alloc` and `__mm_free` carry the tracked doors' hit path

Every slab door (`__slab_alloc`, `_tracked`, `_scaffold`, `_raw`, and the free doors) serves a hit as a frameless leaf and tail-jumps to `<door>_slow`, the full body, for anything else; the leaf only loads until its credit commits, so a bail double-credits nothing. One row decision (`emitSlabRowDecision`) and one probe (`emitSlabProbe`) serve the leaf and the full body, and the `memFill` ladder tests the 32, 64 and 256 edges first. A free into a `partial` span or another P's pushes onto the span's remote list inside the leaf, because a mass free leaves spans `partial` and bailing there cost two failed tries and the slow body. In a build without `--debugstream`, `__mm_alloc` and `__mm_free` carry the tracked doors' leaves and bail to `__mm_alloc_slow` and `__mm_free_slow`, and `__mm_decref` tail-calls `__mm_free` directly when the box header holds no destructor. A counted door credits the raw columns only and a tracked door the tracked columns only, the tracked byte column holds the request less the box prefix, and the process-wide figures sum the layers. Measured against a control compiler built from 3ad3ebbe1, all through the measure gate: the allocation hit path falls from 89 to 53 instructions on x64 and from 87 to 61 on arm64, and the free hit path from 55 to 41 on x64 and from 55 to 43 on arm64. A 16-byte struct allocated and dropped in a loop goes from 23.83 to 17.70 ns per iteration. A free-heavy probe goes from 22.58 to 19.01 ns per object to allocate and from 18.57 to 14.80 ns to free. A program with a scheduler goes from 23.60 to 17.38 ns per iteration on both the main thread and the workers. The self-compile runs at 0.982 times the control. On x64 the AES benchmark reads 349 to 388 MB/s on block-128 and 424 to 447 on gcm-128-seal-64, and gcm-128-seal-16k on wasm32-wasi gains 3.5%. The scale ladder keeps its shape. Emitted code grows by 1.6 KB per heap program.

### Result — 2026-11-04, a `FixedArray` created by `create()` shares one allocation with its record at any size

`create()` and `create(n)` on a `FixedArray` call `__managed_create_fixed`, the body of `__managed_create_sized` built with `BufferPlacement.always`, which places the buffer after the record whatever its size. Above the largest slab class the record and its buffer are one operating-system block with a 16-byte aligned payload, so the `buffer == record + 56` recognition holds. The 256-byte bound stays for growable arrays, for a `FixedArray` built from a literal, and for the result of `clone`, `slice` or a copy-on-write detach of one. The AES hardware key schedule is `AesSchedule = FixedArray with Byte`, built once at `(rounds + 1) * 32` bytes and never grown, and the AES intrinsics take a `ByteArray` or a byte-stride `FixedArray`. The GCM key block stays a `ByteArray`, because its 256-byte product table must be 16-byte aligned and a co-allocated buffer sits at record + 56, which is 8 mod 16. On x64 the AES benchmark, as a time ratio to Go with AES-NI against 9277afeeb, reads 1.03 before and 0.93 after on keysetup-128 and 1.06 and 0.94 on keysetup-128-into; wasm32-wasi keysetup-128 goes from 1.57 to 1.51 us. A probe of `Aes.create` plus an encrypt goes from 162 to 145 ns. The self-compile is 0.3% faster, and the scale ladder is unchanged.
### Result — 2026-11-04, a union of single-record cases is one tagged word

A union of at most seven cases, each with no payload or one managed record, and no `implements`, is stored as the payload pointer with the case tag in the low three bits instead of a heap box, so constructing one allocates only its payload and the AES key schedule's backing union no longer allocates a box. Measured against a control compiler built from 9277afeeb: the self-compile is 84.3 s on both sides, within 0.1% over 3 interleaved pairs; the scale ladder's allocations fall 4.4% to 4.6% at every rung and double by the same factor per rung; the AES benchmark is neutral on x64 and wasm32-wasi.

### Result — 2026-11-09, `+`, `-` and `*` over a full-width unsigned alias are range-checked at the operation

`+`, `-` and `*` over `int(0 to u64.max)` aliases (`Count`, `ElementIndex`, `BytePos`) test for a carry, a borrow or an overflow where they are computed, unless the parser proves the result fits (an identity operand, constants that do not wrap, a counted loop's interval). An addition compares the sum with its left operand, a subtraction compares the operands, a multiplication by a constant compares the other factor with `floor(u64.max / k)`, and a general multiplication takes one high multiply (`mulHighUnsigned`) on x64 and arm64 and a portable witness built from 32-bit halves on wasm32-wasi. The one high multiply takes `genwrapsites.sh` `onefunc` at n = 4096 from 755,170 to 484,856 isel allocations and from 5.70e9 to 4.78e9 total CPU ticks against the witness. The standing ladder's growth is unchanged (rung 5 allocations +0.54%, bytes +0.66%), because the standing corpus reaches no unsigned guard. The new ladder `tests/ladders/genwrapsites.sh`, read at n = 256 to 4096, is linear in every operation and shape, with `insertRangeChecks` allocations doubling per doubling. The self-compile, measured as 3 interleaved rounds, is within noise: 103.1, 121.2 and 116.3 s for the compiler without the checks against 103.0, 107.1 and 108.3 s with them. The compiler's code grows 1.38% (27,215,980 to 27,591,916 bytes) and the standard library benchmarks' code 1.5%. The fannkuch-redux n = 11 idle medians are 1.852 s without the checks and 1.862 s with them, which is noise.
### Result — 2026-11-09, parse-error recovery is one parse per file however many regions it abandons

A refusal confined to a declaration, a binding or a function body was recovered by parsing the whole file again with that region skipped, so N independent errors in one file cost N+1 parses, and each reported error also scanned every token up to three times to find its enclosing declaration. Recovery now rewinds the parser, the artifact, the signature band and the interner to a mark taken at the region's entry and skips the region in the same parse. The enclosing-declaration lookup reads a per-file head index built once, and explained consequences are dropped by a worklist. An extension with several conformers replays its conformer loop at most once per refusal raised by a later conformer. Diagnostics are byte-identical to the previous compiler on 320 programs: spec programs pinning two or more diagnostics, every `generrors.sh` shape, compiler and example sources with errors injected, and extension conformer orders.

Measured on `tests/ladders/generrors.sh <N> <shape>`, wall seconds for `maxon build`, single runs on an idle machine:

| N | `body`, previous compiler | `body` | `decl` | `semantic` (no recovery) |
|---:|---:|---:|---:|---:|
| 200 | 82.5 | – | – | 2.6 |
| 400 | 373.2 | 4.21 | 4.07 | 3.08 |
| 800 | – | 9.98 | 9.02 | 6.82 |
| 1600 | – | 26.64 | 25.85 | 19.74 |
| 3200 | – | 85.93 | 86.82 | 75.52 |

The previous compiler grew ×4.5 to ×5.9 per doubling at N = 200 → 400 in every recovering shape. The rest of the bend is in the `semantic` control too, which recovers nothing, so it is not recovery's. An error-free compile costs the same (`valid`, 33.37 → 33.16 s at N = 1600). On the `run_scale_test` corpus, measured with `--metrics` against the parent commit's compiler, the change costs +115,818 allocations at rung 0 and +546,802 at rung 5 (0.45%), mostly in `signatures` and `parse`: a few containers per `Parser` plus the always-on memo logs and region marks. The part above the per-parser constant doubles each rung.

### Result — 2026-11-10, `semanticCheck` is linear in calls that land on a set of bodies, and a closure body's phrases stop spelling the file

A call through a capturing closure, a function-typed parameter or field, or an interface value resolved by shape to every agreeing body, and every such site walked them all, so N sites over N same-shape bodies cost N × N in `semanticCheck`. A call through a local `let` closure now resolves to the one closure it names. Landing sets are interned by contents and shared between sites, with shape candidates bucketed by `ShapeAgreement.candidateKey`; a site applies each class of bodies whose summaries and callee profiles key alike once; and the summary fixpoint revisits a set only when it grew since its last visit. Separately, a closure body's `statementStart` stayed at 0, so each use-site phrase in it spelled the file up to the use, by repeated concatenation (`tests/ladders/genclosurepass.sh`), and the capability check's lookup of an undecided result's defining op scanned every undecided result of the function (`tests/ladders/genundecided.sh`).

Measured with `--metrics`, `phase semanticCheck` allocations unless stated, the compiler before this change against the final one; every "after" but `genundecided.sh`'s reads ×2.00 per doubling:

| Ladder | N | before | after |
|---|---:|---:|---:|
| `genlanding.sh files` | 1600 | 9.07 M | 4.02 M |
| `genlanding.sh witness` | 1600 | 21.6 M | 1.18 M |
| `genlanding.sh paramactive` | 800 | 98.0 M | 3.49 M |
| `generrors.sh extvalid` | 1600 | 1730 M | 10.2 M |
| `genclosurepass.sh`, `phase parse` bytes | 480 | 283 G | 220 M |
| `genundecided.sh`, `phase semanticCheck` cputicks | 6400 | 12.8 G | 11.0 G |

Before, `generrors.sh` `valid` and `extvalid` grew ×3.3 to ×4.0 per doubling. `genclosurepass.sh` `phase parse` bytes read 0.79 G, 4.89 G, 36.3 G and 283 G at N = 60, 120, 240 and 480 before, and 141 M, 152 M, 174 M, 220 M and 310 M at N = 60 to 960 after, whose rung differences (11.3 M, 22.4 M, 45.3 M, 90.7 M) double. `genundecided.sh` cputicks in millions at N = 200 to 6400 read 269, 441, 809, 1772, 4356 and 12835 before and 271, 434, 785, 1654, 3950 and 10958 after: the lookup is gone, and what still bends is `checkClosureCycles`, 62% of `semanticCheck` at N = 3200 (816 of 1304 samples under `profile run`, against 280 of 534 at 1600) while the capability checks double with N. Self-compile `semanticCheck` allocations are unchanged within 0.5%.

### Result — 2026-11-10, a closure's cell prescan walks only the closure, and `checkClosureCycles` files a container edge in O(1)

Two Θ(closures²) terms in one function holding many closures (`tests/ladders/genundecided.sh`). In `parse`, each closure's cell prescan (`Parser.cellLocalNamesIn`) walked from the closure's body to the end of the enclosing block, and its indirect-call scan restarted from the enclosing function's body start, so every closure read the rest of the function twice; the walk now ends where the closure's expression ends, and the scan's first-sighting index is shared by every body that starts at the same token (`NonCallNameIndex`). The executables of the ladder rungs and of a probe whose closures declare `var`s handed to `mutable` parameters are byte-identical before and after. One rare shape emits fewer cells: `nameOccursAsAValueBefore` is exact where the old high-water-mark scan over-approximated, so in `h(h, g(z), y)` the old scan answered true for `y` and the name now answers false. In `semanticCheck`, `CycleTrace.addContainerEdge` deduplicated an edge by scanning every edge already filed on the record, and the N closure environments of the ladder all hold the same record; an edge is now interned by holder and op.

Measured with `--metrics`, before → after, deltas between rungs (allocations, cputicks in M):

| N | `parse` allocs | `parse` cputicks | `semanticCheck` allocs | `semanticCheck` cputicks |
|---:|---:|---:|---:|---:|
| 200 | 2,063,155 → 2,063,605 | 3220 → 3106 | 715,904 → 720,098 | 295 → 298 |
| 400 | +250,226 → +238,634 | +1255 → −42 | +387,297 → +391,313 | +242 → +161 |
| 800 | +502,700 → +477,108 | +4396 → +391 | +774,215 → +782,223 | +323 → +308 |
| 1600 | +1,011,064 → +955,072 | +15579 → −434 | +1,548,061 → +1,564,077 | +954 → +568 |

`parse` cputicks are now flat within noise across the ladder (its floor is the standard library); `checkClosureCycles` reads 184 → 356 samples from N = 1600 to 3200 under `profile run` (×1.93). The constant +450 `parse` and +19,728 `signatures` allocations are the two indexes each `Parser` creates; `semanticCheck`'s +4,194 to +32,234 is each trace's edge map.

### Result — 2026-11-15, the share verdict and the instantiation-closure rule are linear in generic bases, owners, door sites and binding chains

Four steps decide E3171 at a share door and E2015 on a growing generic chain:

- `semanticCheck` records each interface conversion and door subject (`ShareConversions`).
- lowering's verdict (`ShareVerdict`, run inside the `deriveRuntimeNeeds` window) closes over the concrete owner instances each recorded conformer resolves to (`ShareOwners`).
- descriptor dependence (`DescriptorDependence`) decides which parameter positions a descriptor and a bound table are keyed by.
- one finite-instantiation-closure predicate (`InstantiationGraph`: parameter-position nodes, expansive edges, one Tarjan pass per closure) serves E3184's laid-out rows, the lowering descriptors, the owner closure and the binding chains (`ShareBindingChain`).

Each closure is memoized per owner and per base once the declaration fold has sealed (`GrowthMemo`), and owners that differ only in positions nothing depends on share one walk.

Read on `tests/ladders/genshare.sh <N> <mode> <out>`, since the `scale-test` corpus holds no share door. The table gives allocations per phase (`--metrics`, field 4) at N = 100 / 200 / 400 / 800, as the ratios of the differences between rungs; every run exits 0:

| Ladder | `semanticCheck` | `deriveRuntimeNeeds` | `lowerMaxonToStd` | `semanticCheck` allocations |
|---|---|---|---|---|
| `bases` | ×2.00, ×2.00 | ×2.00, ×2.00 | ×2.00, ×2.00 | 407,928 / 519,813 / 743,511 / 1,190,823 |
| `owners` | ×2.00, ×2.00 | ×2.00, ×2.00 | ×2.00, ×2.00 | 398,770 / 501,032 / 705,483 / 1,114,362 |
| `returns` | ×1.99, ×2.00 | ×2.00, ×2.00 | ×2.00, ×2.00 | 304,099 / 311,878 / 327,384 / 358,371 |
| `returnsfree` | ×1.99, ×2.00 | ×2.00, ×2.00 | ×2.00, ×2.00 | 302,986 / 309,757 / 323,255 / 350,234 |
| `doors` | ×2.00, ×2.00 | ×2.00, ×2.00 | ×2.00, ×2.00 | 341,028 / 385,983 / 475,825 / 655,503 |
| `closure` | ×2.00, ×2.00 | ×2.00, ×2.00 | ×2.00, ×2.00 | 397,781 / 498,819 / 700,858 / 1,104,913 |
| `dedupe` | ×2.00, ×2.00 | ×2.00, ×2.00 | ×1.98, ×2.00 | 354,971 / 413,006 / 529,034 / 761,078 |
| `cycle` | ×2.00, ×2.00 | ×2.00, ×2.00 | ×2.00, ×2.00 | 388,150 / 479,822 / 663,083 / 1,029,583 |
| `nested` | ×2.00, ×2.00 | ×2.00, ×2.00 | ×1.99, ×2.00 | 361,097 / 426,342 / 556,780 / 817,634 |
| `phantom` | ×2.00, ×2.00 | ×2.00, ×2.00 | ×2.00, ×2.00 | 421,064 / 545,698 / 794,945 / 1,293,393 |

`doors` also reads a doors × fields term in `parse` (×2.94, ×3.27 here; ×3.6, ×3.8 at N = 400 / 800 / 1600), and a compiler built from the parent commit reads the same ×3.6, ×3.8.
### Result — 2026-11-13, where a clean self-compile spends its time: one serial thread

Taken at `fc56ce958` on an i7-8700 (6 cores, 12 threads, 16 GB), the self-built compiler building the tree
(`build maxon-bin --output=<path> --metrics=<path>`), output deleted between runs.

| processors (`MAXON_MAX_PROCS`) | wall |
|---|---|
| 12 | 110.0 s, 107.9 s, 108.6 s |
| 6 | 109.3 s |
| 3 | 119.2 s |
| 1 | 180.4 s |

Twelve processors save 72 s over one and six do as well as twelve: the compile is about 92% serial. Each pool is
bounded by the compiling thread, not by its workers: `frontEndPool` reads 15.5 s and `stdFanOut` 6.3 s at 6 and at
12 processors alike, and `semanticCheck` 30 s at every count. The compile makes 542 M allocations, peaks at 4.76 GB
committed and emits 27.5 MB of code. Its front end folds 8 rounds and parses the library cold (251 library parses),
because the compiler's source declares a name the library means.

A sampling profile of one such compile (`maxon profile run --folded --rate=200`, 58,574 samples of 5 ms CPU each)
puts 30% of all CPU on the compiling thread, about 89 s of the wall time:

| on the compiling thread | CPU-seconds |
|---|---|
| Maxon-tier passes | 34 |
| of which `resolveHoldMarkers` | 6.8 |
| of which `checkCapabilityCalls` (`checkReplyDeferrals` 4.4) | 5.7 |
| of which `checkCalls` (`validatePlainCall` 4.9) | 5.5 |
| of which `checkDiscardedResults` and its effect summary | 5.2 |
| of which `collectCallParamEdges` | 5.2 |
| of which `checkUnusedExports` and `checkUnusedFilePrivate` | 2.3 |
| front-end stages (signature sweep 5.8, the reach check 4.7, row-set answers 3.9, merge 2.8) | 18 |
| lowering and `inlineLeaves` | 13 |
| handing functions to the Std and backend pools and splicing them back | 19.5 |

By kind of work across every thread: reference-count traffic 22% of samples, the allocator 23% (10 points of it, 30
CPU-seconds, waiting on the slab's one lock in `__slab_refill` and `__slab_free_tracked`, almost all on backend
workers), hashing and map probes 8%. Walks asking whether a type holds a unique value, is linear or holds a reply
were 10.5% (30.6 CPU-seconds). `parseGenericTemplate` has no samples and the sweep's `scanBodyFacts` 0.3%.

### Result — 2026-11-14, a type's unique, linear and reply-holding answer is settled once per type

The three questions (`valueHoldsAUnique` and its cause, `valueIsLinear`, `typeHoldsAReply`) re-walked the type's
structure at every use: the one memo there was, for the unique bool, lived for a single file's parse, and the
linear and reply walks kept none. `settleBaseline` now walks every declared struct and union once and records the
unique and linear answers in two tables the parse workers read frozen; the reply walk remembers the names it found
reply-free; and an entry point creates its visited set only when a walk is needed. An answering walk still runs for
a type that holds a unique value, because its cause names the field. No diagnostic, accepted program or emitted
byte moves: `regions-unique`, `linear-types`, `deferred-reply`, `regions-bounds`, `http-responder`, `slot` and
`shared-memory-builtins` read 223 passed, 0 failed.

Both arms below were built by one compiler, the base arm from the base commit's `maxon-bin` and the other from this
tree's, and run from sibling directories on the same input.

The self-compile (both arms compiling this tree's `maxon-bin`, three interleaved rounds):

| | base | this change | |
|---|---|---|---|
| wall | 110.3 s, 110.5 s, 110.4 s | 99.2 s, 99.1 s, 99.4 s | −10.1% |
| CPU ticks | 272.5 G, 273.1 G, 272.8 G | 250.9 G, 250.0 G, 250.6 G | −8.2% |
| allocations | 540,821,549 | 518,865,942 | −4.06% |
| `parse` allocations, and wall summed over workers | 105,753,943, 61.9 s | 90,046,757, 40.3 s | −14.9% |
| `semanticCheck` allocations, and wall | 86,883,928, 30.3 s | 81,115,175, 23.6 s | −6.6% |
| `signatures` allocations, and wall | 20,502,255, 4.8 s | 20,444,270, 4.7 s | −0.3% |
| `frontEndPool` wall | 14.8 s | 10.8 s | |

The allocation counts are the same in all three rounds of an arm. The two arms' output images are byte-identical
when written under one file name.

The standing ladder, allocations by rung (rung 0 to 5): total −0.09%, −0.06%, −0.03%, +0.00%, +0.02%, +0.03%;
`signatures` +0.86% to +1.08%, which is the settle; `parse` −0.52% to −0.12%; `semanticCheck` −0.21% to −0.28%. Growth
per doubling is the same in both arms, the code bytes are equal and the six images are byte-identical. The corpus
declares no unique or linear type and no deferring service, so it prices the settle and cannot show the saving.

`tests/ladders/gentypeprops.sh` can. At N = 250 with chains 16, 32, 64 and 128 types deep:

| mode, phase | base, G ticks | this change, G ticks | base, allocations at 128 | this change |
|---|---|---|---|---|
| `control`, `parse` | 4.14, 6.43, 17.70, 83.46 | 3.69, 4.66, 6.82, 12.39 | 20,286,755 | 13,936,040 |
| `linear`, `parse` | 4.38, 6.64, 15.68, 56.02 | 3.44, 3.75, 5.56, 9.92 | 22,153,636 | 12,617,851 |
| `unique`, `parse` | 3.87, 4.93, 8.23, 18.82 | 3.64, 4.61, 6.83, 12.41 | 15,581,983 | 13,929,646 |
| `linear`, `signatures` | 1.40, 1.79, 2.80, 5.75 | 1.37, 1.72, 2.44, 3.86 | 7,088,077 | 6,907,009 |
| `unique`, `signatures` | 1.48, 1.93, 2.84, 4.72 | 1.49, 1.96, 2.93, 4.84 | 6,790,329 | 6,916,719 |

The base's `parse` grew by ×4.71 over the last doubling in `control` and ×3.57 in `linear`, each walk scanning a
visited list that held the whole chain; this change reads ×1.82 and ×1.78 on a program that itself grows by less
than two. `control` costs the base more than `unique` does because a walk that finds nothing visits everything. At
the default depth of 8 and N = 250 to 2000 `signatures`, `parse` and the total of every mode grow by at most ×1.76 per doubling in both
arms, and at N = 2000 `parse` allocations fall by 2.9% (`unique`), 12.1% (`linear`), 5.3% (`reply`) and 5.0%
(`control`). All 29 ladder programs compile to byte-identical images in both arms and exit 0.

Along the way: the settle as first written re-walked a chain from every root that holds a unique value (`unique`
`signatures` at depth 128 read 10.94 G ticks against 4.93 G once a settling walk stopped at a settled holder), and
`closeLinearParamConsumes` asked the linear question of every parameter before any answer was settled, which is
why the linear settle runs first. `tests/parallelCompile` reads 15 pass, 0 fail, and `verify-recheck` passes on a
reply, a unique and a linear program.

### Result — 2026-11-14, the slab's shared span lists take a lock per size class

The allocator serialised every refill, every relist of an exhausted span, the metadata slab, the arena, the
scavenger and the census under one recursive lock. It now has a raw-row lock (threads holding no processor), one
exclusive lock per size class (that class's partial list and the spans no processor owns) and a heap lock (arena,
metadata slab, map levels, span destruction), taken in that order after `__sched_lock`. A lock per class is what
Go's `mcentral` had before its lists became lock-free span sets (`vendor/go/src/runtime/mspanset.go`); contention
between threads working one class remains and is the next change's subject. No answer, counter or fast-path
instruction changes: one emitted-code pin moves on each lane, `__slab_free_box`, whose two locked arms lose the
recursive lock's owner bookkeeping.

The self-compile on an i7-8700, three interleaved rounds, both arms compiling the base commit's `maxon-bin`. The
base arm is built by the pinned seed and then by itself inside a copy of the base tree, so its own allocator is
the base one:

| | base | this change | |
|---|---|---|---|
| wall | 101.4 s, 100.9 s, 101.7 s | 94.7 s, 96.6 s, 94.6 s | −5.9% |
| CPU ticks | 255.1 G, 254.4 G, 256.7 G | 243.5 G, 246.7 G, 243.4 G | −4.3% |
| `regalloc` (the backend pool's wall) | 13.8 s, 13.8 s, 13.7 s | 11.1 s, 12.1 s, 11.1 s | |
| `stdFanOut` wall | 6.8 s, 6.8 s, 6.9 s | 3.9 s, 4.0 s, 3.9 s | |
| `frontEndPool` wall | 11.2 s, 11.1 s, 11.2 s | 10.5 s, 10.5 s, 10.4 s | |
| `semanticCheck` (compiling thread) | 23.7 s, 23.8 s, 24.0 s | 23.9 s, 24.2 s, 23.8 s | |

A sampling profile of one compile per arm (`maxon profile run --folded --rate=200`): 52,937 samples of 5 ms
against 47,680. Under `__slab_refill` 4,720 samples fall to 2,226 (lock entry 2,685 to 858, release 576 to 181,
spinning 421 to 191); under `__slab_free_tracked` 4,536 fall to 1,821 (lock entry 2,835 to 926, release 672 to
222, spinning 450 to 194). About 1,800 lock-entry samples remain, which is threads meeting on one class.

`scripts/multicore-stress/class-churn-bench.maxon`, 12 services each churning 5,000 rounds, medians of 5 runs,
wall / CPU seconds. `distinct` gives every service its own size classes and `same` gives all of them one:

| host, processors | `distinct` base | `distinct` | `same` base | `same` |
|---|---|---|---|---|
| i7-8700, 12 | 3.45 / 15.66 | 2.78 / 10.14 | 4.16 / 25.81 | 3.95 / 23.42 |
| i7-8700, 6 | 3.45 / 12.72 | 2.83 / 8.59 | 3.68 / 15.14 | 3.45 / 13.62 |
| i7-8700, 1 | 7.72 / 7.66 | 7.10 / 7.03 | 5.18 / 5.13 | 4.48 / 4.44 |
| Apple M3, 8 | 2.42 / 8.38 | 1.73 / 6.80 | 2.34 / 8.15 | 2.24 / 7.11 |
| Apple M3, 1 | 4.67 / 4.66 | 4.65 / 4.63 | 3.31 / 3.30 | 3.30 / 3.30 |

The i7 base column was taken about two hours before the others on the same machine and not interleaved with
them, so its one-processor rows differ by more than the change accounts for; the M3 rows were interleaved.

The state region grows by one 8 KiB chunk for the lock table (a 128-byte slot per lock). The pinned seed refuses
the tree at `requireTierGeometryAgrees`, as it does for any change to the region's size.

### Result — 2026-11-14, the slab's shared span lists are lock-free stacks

Each size class's list of spans with free slots is a stack whose head word packs a span header's address with
that header's push count, as Go's `lfstack` does (`vendor/go/src/runtime/lfstack.go`): a refill pops with a
compare-and-swap loop, a free that finds an exhausted span claims the relist with a compare-and-swap on the
span's owner word and pushes, and the scavenger takes a class's whole stack with one swap. The per-class locks
are gone; the raw-row lock and the heap lock remain. This is not the structure Go's `mcentral` uses: its span
sets are reset under a stop-the-world, which Maxon has none of. No answer or counter changes. One emitted-code
pin moves on each lane, `__slab_free_box`, which loses its lock sweeps.

The self-compile on an i7-8700, six interleaved rounds, both arms compiling the base commit's `maxon-bin`. The
base arm is the compiler built from the base commit, placed inside a copy of the base tree:

| | base (a lock per class) | this change | |
|---|---|---|---|
| wall | 101.7 s, 100.8 s, 99.7 s, 96.6 s, 95.9 s, 94.6 s | 98.9 s, 99.0 s, 94.0 s, 94.6 s, 95.3 s, 92.6 s | −2.5% |
| CPU ticks | 256.2 G, 255.4 G, 253.1 G, 247.6 G, 245.3 G, 243.4 G | 252.9 G, 251.9 G, 243.5 G, 244.2 G, 244.3 G, 239.7 G | −1.6% |
| `regalloc` (the backend pool's wall) | 12.9 s, 12.7 s, 12.3 s, 11.8 s, 11.1 s, 11.0 s | 11.3 s, 11.3 s, 10.0 s, 10.1 s, 11.1 s, 10.0 s | |
| `stdFanOut` wall | 4.2 s, 4.5 s, 4.1 s, 4.3 s, 3.9 s, 3.9 s | 4.1 s, 4.0 s, 3.6 s, 3.6 s, 3.6 s, 3.2 s | |
| `semanticCheck` (compiling thread) | 24.6 s, 24.6 s, 24.3 s, 23.9 s, 24.0 s, 23.8 s | 24.6 s, 24.5 s, 24.0 s, 23.8 s, 24.1 s, 23.8 s | |

The machine was busier during rounds 1 and 2 than during the rest; this change is the faster arm of every pair,
by 0.6 s to 5.7 s.

A sampling profile of one compile per arm (`maxon profile run --folded --rate=200`): 47,961 samples of 5 ms
against 46,526. Under `__slab_refill` 2,387 samples fall to 997 and under `__slab_free_tracked` 2,041 fall to
548; lock entry was 1,070 and 1,150 of those and is none of either now. `__slab_free_to_full`, which holds the
relist claim and the push, rises from 93 to 441. The remote-free path as a whole (`__slab_collect_remote`, the
relist and the push onto a span's remote queue) is about 2% of the compile's samples.

`scripts/multicore-stress/class-churn-bench.maxon`, 12 services each churning 5,000 rounds, wall / CPU seconds.
`distinct` gives every service its own size classes and `same` gives all of them one. The i7-8700 rows are
medians of 5 interleaved runs:

| i7-8700, processors | `distinct` base | `distinct` | `same` base | `same` |
|---|---|---|---|---|
| 12 | 2.75 / 10.03 | 2.77 / 10.08 | 3.93 / 22.67 | 1.24 / 13.73 |
| 6 | 3.38 / 10.03 | 2.77 / 8.91 | 3.46 / 13.70 | 1.72 / 9.16 |
| 2 | 4.14 / 7.08 | 4.28 / 7.08 | 3.30 / 6.45 | 2.74 / 5.39 |
| 1 | 7.11 / 7.08 | 7.11 / 7.08 | 4.47 / 4.44 | 4.52 / 4.48 |

**The pop backs off after a lost swap on arm64, as Go's does there, and the measurement behind keeping it is
small.** Go's `lfstack.pop` calls `procyield` with a count that starts at 128 and grows by half after each lost
swap on arm64, and not at all elsewhere; `__slab_refill` does the same through `mrt_host_spin_pause`. On an
Apple M3 (8 cores), medians of 7 interleaved runs of three arms: one allocator lock (the commit before the
per-class locks), this change with the backoff compiled out, and this change:

| M3, mode, processors | one lock | no backoff | backoff |
|---|---|---|---|
| `same`, 8 | 2.31 / 7.98 | 1.29 / 8.63 | 1.24 / 8.41 |
| `same`, 6 | 2.42 / 7.83 | 1.30 / 7.26 | 1.26 / 7.13 |
| `same`, 4 | 1.71 / 5.87 | 1.06 / 4.11 | 1.08 / 4.17 |
| `same`, 2 | 1.90 / 3.79 | 1.80 / 3.59 | 1.80 / 3.61 |
| `same`, 1 | 3.31 / 3.31 | 3.30 / 3.29 | 3.30 / 3.30 |
| `distinct`, 8 | 2.42 / 8.40 | 1.71 / 6.89 | 1.71 / 6.91 |
| `distinct`, 4 | 1.78 / 5.86 | 1.47 / 5.08 | 1.48 / 5.08 |
| `distinct`, 1 | 4.67 / 4.67 | 4.66 / 4.66 | 4.67 / 4.65 |

With every service on one class at 8 processors the lock-free stack halves the wall time and spends more CPU
than the lock did: the lock's waiters slept in the kernel (2.6 s of system time, 0.02 s now) and the stack's
contenders run. Paired by run, the backoff is 4% faster and 6% cheaper at 8 processors (faster in 6 runs of 7),
3% faster at 6 (7 of 7), and 2% slower at 4 (0 of 7); every other cell is within the run-to-run spread. The
M3's self-compile is 51.0 s with the backoff and 51.3 s without, three interleaved rounds, which is no
difference.

**Holding a span as `moving` costs the benchmark nothing measurable.** A span that is off every stack while a
refill, a relist or the scavenger works on it holds the owner state `moving`, claimed with a compare-and-swap,
and every hold steps the span's version before it releases, which is what lets the census reject a snapshot
taken across one. On the M3 at 8 processors on 2026-11-15, medians of 7 interleaved runs of three arms (one
allocator lock, the stacks without the hold, the stacks with it), wall / CPU seconds:

| M3, mode, processors | one lock | no hold | hold |
|---|---|---|---|
| `same`, 8 | 2.50 / 8.16 | 1.24 / 7.63 | 1.30 / 7.79 |
| `distinct`, 8 | 2.50 / 8.38 | 1.88 / 6.76 | 1.74 / 6.73 |

The two stack arms overlap in both rows (`same`: 1.18 s to 1.90 s without the hold, 1.23 s to 1.81 s with it).
On the i7-8700 at 12 processors the `same` row reads 1.2% slower with the hold, and the version step alone
1.458 s against 1.455 s over 7 interleaved runs, both inside the spread. The allocation hit path has no
instruction of it: the hold is on the refill, the relist and the scavenger.

The state region shrinks by one 8 KiB chunk, the lock table holding two locks instead of one per class. The
pinned seed refuses the tree at `requireTierGeometryAgrees`, as it does for any change to the region's size.

### Result — 2026-11-14, `build` leaves the lint rules to `maxon lint`

`maxon build`, `execute`, `run` and `test` no longer run the discarded-result rule (E3064, E3065, with the
whole-program effect summary built only for it) or the two unused-declaration audits (E3092, E3219).
`maxon lint` runs them with every other check and stops before code generation, as Go keeps `go vet` out of
`go build`. `spec-test`, the MCP `check` tool, the language server, `check-stdlib` and `check-scriptlib` still
enforce them.

The self-compile on an i7-8700, four interleaved rounds, both arms compiling the base commit's `maxon-bin`
from inside a copy of the base tree. The base arm is the compiler of the commit before this one, built by this
change's compiler, so the two differ only in what `build` checks:

| | base | this change | |
|---|---|---|---|
| wall | 95.5 s, 94.5 s, 97.9 s, 92.5 s | 88.7 s, 90.9 s, 86.0 s, 84.2 s | −8.0% |
| CPU ticks | 254.9 G, 252.5 G, 258.1 G, 248.4 G | 232.4 G, 235.5 G, 228.6 G, 222.8 G | −9.3% |
| allocations | 526 M, 524 M, 524 M, 524 M | 495 M in every round | −5.6% |
| `semanticCheck` (compiling thread) | 24.1 s, 24.3 s, 24.5 s, 23.9 s | 20.9 s, 19.2 s, 19.1 s, 18.8 s | |
| `checkUnusedExports` | 1.5 s in every round | 0 | |
| `checkUnusedUnexported` | 1.2 s, 1.2 s, 1.2 s, 1.1 s | 0 | |

A `maxon lint` of the same `maxon-bin` is 60.5 s (60.6 s, 60.4 s) and 291 M allocations: the front end and the
checks, its `semanticCheck` at 23.7 s and the audits at 1.5 s and 1.1 s. That is what a lane's lint step
pays for the compiler's own source; `scripts/lint-tree.sh` over every first-party program, test corpus and
manifest is about 3 min 45 s on this machine.

`scale-test` runs a `maxon lint` of each rung beside its build and reports the three phases the build no longer
measures as `lint:` rows. Allocations per rung, and the growth of the top rung over the one below:

| row | rung 0 | rung 1 | rung 2 | rung 3 | rung 4 | rung 5 | |
|---|---|---|---|---|---|---|---|
| `lint:semanticCheck` | 681,474 | 895,266 | 1,321,741 | 2,173,274 | 3,874,836 | 7,276,258 | ×1.87 |
| `lint:checkUnusedExports` | 116,418 | 126,838 | 147,279 | 188,120 | 269,806 | 433,495 | ×1.60 |
| `lint:checkUnusedUnexported` | 34,597 | 51,164 | 84,120 | 150,145 | 281,857 | 544,963 | ×1.93 |

`lint:semanticCheck` is 16 allocations above the build's `semanticCheck` at every rung: the generated corpus has
no discard site that consults the effect summary, so the ladder does not measure the discarded-result rule,
which is about 5 s of the self-compile above. The ladder took 119 s where it took 85 s when the rows were added, one front-end
compile more per rung.

The ladder row logged with this change is not attributable to it alone. Against the previous row it is lower by
3.5 M allocations at rung 0 and 7.0 M at rung 5, and the two audits this change takes out of the build are
0.15 M and 0.98 M of that; the rest arrived with the commits the branch was rebased onto between the two rows
(directory-scoped visibility with its cached library audit, and a signature index that records less).

The same commit also grew the corpus, and its row does not say so. The generator gained the `x_discard` file,
and rung 5's source went from 7,658,524 to 7,859,393 bytes, so a row minted on a tree that holds this commit
measures a bigger program than any row minted on a tree without it. Measured on 2026-11-16 at rung 5 on one machine: the bigger corpus adds 5,118,346 allocations under
the compiler logic of the commits that follow, and the seven commits `fa735d3..d32c9d9` together save
2,566,871 on the old corpus. The phases that moved most in that saving are the lint audits leaving `build`
(`checkUnusedUnexported` −500,894, `checkUnusedExports` −311,919), `inlineLeaves` −547,719, `semanticCheck`
−408,831 and `deriveRuntimeNeeds` −282,047, with −801,337 unattributed. The net, about +2.55 M, is what the
next Linux row, ce87c40's, reads against the row for 3b699ff, which measured the old corpus.

### Result — 2026-11-15, four whole-program answers the compiling thread recomputed are computed once

A sampling profile of the compiling thread (63.5 s of an 84.2 s self-compile, at about 4.3 ms a sample) named
four computations repeated with unchanged inputs:

| what was repeated | where | samples before | after |
|---|---|---|---|
| the live default keys and spawned type names compared in full on every signature-memo hit, reached once per call argument through `checkOneArgType` | `ProgramSignatures.adoptLiveReach` | 932 | 0 |
| a type's graph walked for deep-clone support from an empty visited set for every row a row-set question asks about | `rowSetAnswersMoved` | 745 | 196 |
| each lazily computed reach set of hold resolution sorted so that membership could binary-search it | `HoldEventSummary.computeReach` | 781 | 145 |
| every reached function's callee marks and witness credits collected again in each of the front end's rounds | `reachableMaxonFunctionNames` | 956 | 474 |

The memo hit adopts the reach only when its revision moved. A round of row-set answers shares the names a
clone walk proved. A reach set is a bitset over the function rows when that is no larger than the list. The
reach walk carries each function's marks and credit candidates across rounds, keyed by the function object
and the signature index they were read under, and replays them against the round's own ledger.

The self-compile on an i7-8700, four interleaved rounds, both arms compiling the base commit's `maxon-bin`
to the same file name in sibling directories. The base arm is the compiler of the commit before this one,
built by this change's compiler:

| | base | this change | |
|---|---|---|---|
| wall | 84.9 s, 85.1 s, 87.7 s, 87.7 s | 70.5 s, 70.6 s, 73.2 s, 73.5 s | −16.6% |
| CPU ticks | 225.7 G, 225.0 G, 231.7 G, 231.7 G | 181.9 G, 182.5 G, 188.5 G, 188.9 G | −18.9% |
| allocations | 504.7 M, 503.3 M, 503.3 M, 503.3 M | 476.9 M in every round | −5.3% |
| `semanticCheck` | 18.8 s, 18.9 s, 19.2 s, 19.1 s | 10.7 s, 10.8 s, 10.9 s, 10.9 s | |
| unattributed | 11.6 s, 11.4 s, 11.8 s, 11.8 s | 6.4 s, 6.5 s, 6.7 s, 6.8 s | |
| front-end pool wall | 7.2 s, 7.2 s, 7.5 s, 7.4 s | 6.5 s, 6.4 s, 6.7 s, 6.7 s | |

The two arms' executables and debug sidecars are byte-identical. The signature sweep (6.4 s), the merge
(3.7 s), `inlineLeaves` (6.8 s), the lowering (3.9 s) and the three pools' walls did not move.

`tests/ladders/gentypeprops.sh <N> services`, `phase semanticCheck` CPU ticks at N = 250, 500, 1000, 2000:
271 M, 475 M, 1,022 M, 2,527 M before (x1.75, x2.15, x2.47 per doubling) and 237 M, 374 M, 668 M, 1,231 M after
(x1.58, x1.78, x1.84), allocations linear in both.

### Result — 2026-11-15, the signature sweep spells a file once, and three smaller repeats go

A second pass over the compiling thread's profile, after the result above. What was repeated:

| what | where | before | after |
|---|---|---|---|
| a `Parser` built for the same file by the sweep and by each later declaration walk, each re-deriving the file's spelled tokens with up to three probes per identifier; the declaration fold preparing tokens the `Parser` already held; a path comparison that lower-cased both paths on every type reference | `signatures` | 6.4 s | 4.7 s |
| a value's capability and iterator verdicts re-derived per call argument | `semanticCheck` | 10.9 s | 10.1 s |
| two liveness censuses of one caller's body, one for its splice sites and one for its staying calls | `inlineLeaves` | 6.9 s | 6.3 s |
| a whole-module walk collecting call edges for the indirect-jump marking, beside the arity gate's walk of the same ops | `callArityGate` and the row that held the marking | 0.3 s + about 0.25 s | 0.3 s |

The spelled tokens of a file are shared by the walks that follow the sweep, in a map that lives for one fold
and is filled only once the contested-name and mint tables are settled. The respelling pass asks only about
names that can carry a mint. One census per caller answers both questions, each cut keeping its own cap.

The self-compile on an i7-8700, four interleaved rounds, both arms compiling the base commit's `maxon-bin`
to the same file name in sibling directories:

| | base | this change | |
|---|---|---|---|
| wall | 71.0 s, 72.7 s, 73.3 s, 73.5 s | 66.7 s, 66.9 s, 69.6 s, 69.7 s | −6.1% |
| CPU ticks | 183.1 G, 187.5 G, 188.3 G, 189.1 G | 171.3 G, 171.7 G, 177.7 G, 178.2 G | −6.6% |
| allocations | 479.9 M, 478.5 M, 478.5 M, 478.5 M | 451.2 M in every round | −5.8% |

The two arms' executables and debug sidecars are byte-identical.

Not taken: the frees at the end of a one-shot build (about 0.9 s after the image is written) cannot be
skipped, because every program that touches the heap is checked for leaks after `main` returns. The
compiler's own source also never starts from the library's cached declarations: it declares about 110 names
the library uses too (`DrivePrefixLength` and `DriveColonByte` trip the rule first), so its sweep folds
the library with the program.

### Result — 2026-11-16, the called-once rule is bounded by inline-site depth, so a chain of single-call functions is linear from `inlineLeaves` on

The called-once rule spliced with no bound, so a chain of functions each called once (a plain `link<k>` calling `link<k+1>`, or a ring of generics whose members but one have a single caller) folded as one path `N` levels deep in the function at its root. Two costs followed, against linear emitted code:

- `inlineLeaves` folds one link per wave, leaves first, and each wave copied the body grown so far: the sum of the depths, `N²/2` bodies.
- every later phase paid once per enclosing inline level. A level's parameters stay live and in scope through every deeper level, so the debug-range harvest in `regalloc`, the encoder's site climbs and the sidecar's local rows were `N²` too: the `.mxdbg` of the ring read 552,237 / 1,697,125 / 6,146,937 / 23,686,525 bytes at N = 100 / 200 / 400 / 800.

The rule now refuses a callee whose splice would give its caller an inline-site height above `MaxCalledOnceSiteDepth` (32); the callee stays a call and its caller stays a candidate, so a long chain becomes runs of 33 links cut at heights counted from the leaves. The height is read off the inline-site tree, each site's depth computed once per run of the rule.

The value rests on measurement: the deepest called-once site height in the compiler's own compile is 10 (2,940 callers at height 1, 852 at 2, 304 at 3, 109 at 4, 43 at 5, 14 at 6, 7 at 7, 1 at 8, 2 at 9, 2 at 10), and 8 over `examples/` (`wc`). The bound refuses nothing there: the self-compile's executable is byte-identical to the one a compiler built from the parent commit produces, and no `ir-specs/` pin moved.

Read on `tests/ladders/genoncechain.sh <N> <out>` and `tests/ladders/genshare.sh <N> ring <out>`, allocations per phase (`--metrics`, field 4), with the ratios of the differences between rungs; every rung exits 0. Before, at N = 100 / 200 / 400 / 800, on the parent commit:

| Ladder | `inlineLeaves` | `regalloc` | `encode` | `writeDebugInfo` |
|---|---|---|---|---|
| chain | 490,316 / 1,593,938 / 5,933,754 / 23,140,064 (×3.93, ×3.96) | 235,267 / 521,489 / 1,603,826 / 5,808,342 (×3.78, ×3.88) | 43,624 / 150,636 / 574,637 / 2,262,608 (×3.96, ×3.98) | 152,823 / 415,533 / 1,423,072 / 5,362,709 (×3.84, ×3.91) |
| `ring` | 575,866 / 1,833,902 / 6,692,513 / 25,776,464 (×3.86, ×3.93) | 848,998 / 1,274,669 / 2,667,953 / 7,612,281 (×3.27, ×3.55) | 80,548 / 213,046 / 718,165 / 2,688,221 (×3.81, ×3.90) | 225,389 / 663,971 / 2,356,311 / 8,979,418 (×3.86, ×3.91) |

After, at N = 100 / 200 / 400 / 800 / 1600 / 3200:

| Ladder | `inlineLeaves` | `regalloc` | `encode` | `writeDebugInfo` |
|---|---|---|---|---|
| chain | 270,772 / 452,829 / 816,078 / 1,544,856 / 3,006,283 / 5,944,372 (×2.00, ×2.01, ×2.01, ×2.01) | 183,642 / 250,965 / 386,942 / 656,243 / 1,195,587 / 2,277,214 (×2.02, ×1.98, ×2.00, ×2.01) | 20,841 / 35,491 / 65,050 / 123,912 / 241,960 / 479,359 (×2.02, ×1.99, ×2.01, ×2.01) | 97,154 / 140,464 / 227,057 / 400,501 / 751,377 / 1,450,217 (×2.00, ×2.00, ×2.02, ×1.99) |
| `ring` | 336,986 / 590,738 / 948,612 / 1,798,388 / 3,501,790 / 6,923,714 (×1.41, ×2.37, ×2.00, ×2.01) | 831,034 / 1,110,933 / 1,375,529 / 2,148,756 / 3,698,186 / 6,798,025 (×0.95, ×2.92, ×2.00, ×2.00) | 56,476 / 88,196 / 133,653 / 239,525 / 451,787 / 877,656 (×1.43, ×2.33, ×2.00, ×2.01) | 142,183 / 244,260 / 346,190 / 629,904 / 1,204,772 / 2,347,708 (×1.00, ×2.78, ×2.03, ×1.99) |

The `ring` ladder's small rungs are not a clean doubling in either direction: its emitted code reads the same ×1.03, ×2.78 before settling at ×2.00, because the `use<k>` chain beside the ring is cut by the pressure budget and the ring by the depth bound at different periods. Read it from N = 800 up. The ring's `.mxdbg` is now 330,217 / 566,849 / 858,541 / 1,590,881 / 3,059,054 / 6,009,186 bytes.

`lowerMaxonToStd` and `synthesizeBodies` stay quadratic on the `ring` ladder (137,303 / 282,671 / 695,602 / 2,006,074 and 91,490 / 136,091 / 286,496 / 829,705 at N = 100…800). That is a different mechanism, a type-argument-kind walk that follows a declaration view around the ring once per parameter, and this change does not touch it.

On `scale-test` the change costs `inlineLeaves` +1,524 / +2,702 / +5,054 / +9,759 / +19,153 / +37,923 allocations per rung against a compiler built without it (one depth column per function the rule asks about), 0.027% of the top rung, with code bytes identical on every rung. The row this change recorded reads +5,057 … +128,163 against the row before it; the difference is not this change's, since no other phase's count moves between the two compilers.

That row measured a tree the commit does not hold. It was minted before the change was rebased: on db2de5b with this change applied, compiling the corpus as it stood before 6048b7e. Measured on 2026-11-16, a compiler rebuilt from that tree reproduces the row to within 0.02%, and a compiler built from 3b699ff's own sources reads +23,963 / +104,447 / +265,531 / +588,242 / +1,246,146 / +2,525,299 allocations above it. The row is comparable with the row for 4d4dafc, which measured the same corpus (the +128,163 at the top rung is against that row), and with no row after it: every later row measures 6048b7e's larger corpus and the commits between db2de5b and 3b699ff (see the notes for 6048b7e).

### Result — 2026-11-16, a debug version follows a folded block argument, and the roster fold is linear

A local's debug record holds versions, each naming one value, and nothing owned that map once the parser had written it. When `elimTrivialBlockArgs` folded a loop-header or join argument into the value every edge carried, the version naming the argument kept naming a value located nowhere and, as a later version, ended the earlier one: `var found = false`, set only on a `break` path, read unavailable throughout its loop.

The replacement primitive now notes each block argument a replacement maps, with its block, and one fold rebuilds the versions that named it to name the survivor, placed at that block's entry. The notes cross the pass pool beside the derived-origin rows and are folded on the main thread. A version whose value an op-result replacement removed (common-subexpression elimination, an identity fold, a retain elision, a hold alias) is not forwarded: its position was the op.

Emitted code is unchanged: the compiler's own executable is byte-identical to the one a compiler built from the parent commit produces (35,441,288 bytes), as are the 84 `tests/debug` fixtures and the scale corpus. Over those fixtures no (binding, PC) that was readable became unreadable, and 128 bindings gained 314,563 bytes of readable range.

`scale-test`, allocations against a compiler built from the parent commit, on one tree:

| | rung 0 | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|---|
| whole compile | +31,458 | +29,214 | +37,643 | +91,869 | +180,204 | +342,758 |
| `writeDebugInfo` | +6,133 | +10,065 | +18,103 | +34,067 | +66,140 | +130,287 |
| `stdFanOut` | +6,824 | +10,109 | +16,731 | +29,964 | +56,410 | +109,291 |
| `regalloc` | +5,666 | +8,724 | +15,012 | +27,522 | +52,636 | +102,864 |
| `encode` | +1,457 | +2,388 | +4,300 | +8,109 | +15,748 | +31,028 |

Every phase's delta approaches ×2 per rung (×1.94 to ×1.97 at the top), and the whole compile's is 0.24% of the top rung. `stdFanOut` is the record and the fold; the other three are the rows of the newly located versions. A build without debug info allocates no record: its `stdFanOut`, `regalloc` and `parse` counts are the parent's.

A first form of this change forwarded a version through every replacement. It read +6,459,683 at the top rung and ×3.4 per doubling, because common-subexpression elimination merges many bindings onto one long-lived value and the debug-range harvest opens a run per (block, name); it also placed such versions wrongly, which is why it was dropped. The harvest's per-name cost for one value is still there for whatever names share a value.

### Result — 2026-11-16, a type's region closure is settled once with its detail, so the ownership settle is linear in chain depth

The ownership settle walks each declared struct and union and records whether it holds a unique value and whether
its region is closed. A "not closed" answer reached below a root that holds a unique value was not settled, and a
settled one carried no detail, so every later root that reached such a type walked its whole subtree again:
`settleOwnership` cost the sum over every type of the types below it. Each walked answer now records the shallowest
in-flight type its cycle cuts assumed. An answer that assumed no cut above itself is settled as it returns, both
facts, with the closure's holder, part and held type; the walk stops at a settled answer. An answer
that leaned on a cut above it settles only what a cut cannot falsify (a unique holder, a closed region), as before.
An answering walk reads a settled closure with its detail instead of walking a type whose cause is settled `none`.

`tests/ladders/gentypeprops.sh 250 <mode> <out> <depth>`, `phase:signatures` allocations, against the slot built
from the parent commit:

| depth | 16 | 32 | 64 | 128 |
|---|---|---|---|---|
| `unique`, before | 2,017,950 | 2,680,937 | 4,713,995 | 11,576,780 |
| `control`, before | 1,877,720 | 2,153,339 | 2,704,349 | 3,805,990 |
| net, before | 140,230 | 527,598 | 2,009,646 | 7,770,790 |
| `unique`, after | 1,888,675 | 2,171,242 | 2,736,112 | 3,865,437 |
| `control`, after | 1,888,366 | 2,170,357 | 2,734,075 | 3,861,096 |
| net, after | 309 | 885 | 2,037 | 4,341 |

The net term read ×3.76, ×3.81, ×3.87 per doubling and reads ×2.86, ×2.30, ×2.13. `unique`'s `signatures` CPU at
depth 128 falls from 6.31 G to 2.02 G ticks, level with `control`'s 2.10 G. `control` rises by 10,646, 17,018, 29,726
and 55,106 allocations, ×1.60, ×1.75, ×1.85 per doubling. At the default depth, N = 250 to 2,000, `unique`'s
`signatures` reads 1,747,270, 1,911,909, 2,255,431, 2,931,122 (before 1,776,797 to 3,184,772), `parse` rises by 48,
176, 504 and 1,000 allocations in both modes, and `semanticCheck` is +66 at every rung in both modes. Every ladder
program compiles and exits 0. The first compile after the rebuild also rebuilt the library cache (0.6 M more
allocations in `signatures`), so the depth-16 `unique` row is a second compile.

**Where `control`'s rise came from, and its removal.** `--allocations-by-tag` on `--debugstream` builds of the parent
and of this change, `control`, N = 250, depth 128, `signatures` +55,237:

- `CascadeWalkBreak` +30,517. `InFlightNames.inFlightDepthOf` returned a fresh record per call, a miss included, and
  `walkedOwnership` asked it on every type it entered, `OwnershipWalk.leave` again, and `enter` reset the cut with
  one more: three records per walked type.
- `WalkedOwnership` +9,990: the record pairing each `done` entry with its assumed cut, one per walked type.
- `TypeOwnership` +9,128 and `UniqueCause` +9,108. A type is now settled as it returns, so a second edge to it in the
  same walk (each chain type has three parents) took `ownershipWithoutWalk`, which builds a new `TypeOwnership` from
  the settled tables, instead of the walk's own answer.
- `ArrayRecord` +1,596, `ElementBuffer` +1,221, `InFlightNames` +547: a stack and a depth map per walk, 547 walks.
- `RegionClosure` −5,212: a settled closure is read back, where a `plainPart` was rebuilt per read.

`parse` moved only by `ArrayRecord` and `ElementBuffer` in equal numbers (+4 each at N = 250, +460 at 2,000), the four
arrays of a `Map` table. The cascade walk's root depth map removed each root as it left, and `Map` counts a tombstone
toward its load, so with 16 slots about every 12th root push rehashed the table at the same capacity.
`semanticCheck`'s +66 is six answering walks, each 4 `CascadeWalkBreak`, 3 `ArrayRecord`, 2 `ElementBuffer`, one
`InFlightNames` and one `WalkedOwnership`.

The follow-up keeps a name's depth in the map until it is pushed again and checks it against the stack
(`InFlightNames.depthOf`, which returns the depth and allocates nothing), so leaving a walk only shortens the roster;
keeps `done` as plain answers and the cut-leaning ones in their own `assumedCuts` map; reuses the walk's own
cut-free answer before the settled tables (`OwnershipWalk.uncutAnswer`); shares one "nothing broke" record per walk;
and gives the settle's root walks one stack between them. Same ladders, where "parent" is the follow-up's base tree
with this change's compiler diff reversed:

| depth | 16 | 32 | 64 | 128 |
|---|---|---|---|---|
| `control` `signatures`, parent | 1,877,352 | 2,152,929 | 2,703,859 | 3,805,460 |
| `control` `signatures`, follow-up | 1,869,623 | 2,144,703 | 2,694,559 | 3,793,616 |
| `unique` `signatures`, follow-up | 1,869,799 | 2,145,086 | 2,695,256 | 3,795,305 |
| net, follow-up | 176 | 383 | 697 | 1,689 |

`control` now reads 7,729 to 11,844 below the parent, and the net term ×2.18, ×1.82, ×2.42 per doubling. At the
default depth, N = 250 to 2,000, `parse` reads 24, 77, 462 and 779 below the parent in both modes (the cascade walk's
in-flight check allocated a record on every miss in the parent too), `control`'s `signatures` 7,318 to 12,819 below,
and `unique`'s 1,732,126, 1,893,387, 2,229,732, 2,891,363. `semanticCheck` is +72 at every rung: each of the six
answering walks builds its own stack, depth map, `assumedCuts` map and "nothing broke" record, the fixed price of
tracking cuts.

One more term moved with this change and stays: `frontEndPool` reads +2,030, 3,182, 5,486 and 10,094 in `control` at
depth 16 to 128, the same with 1, 2 or 6 processors, so once per compile, and exactly 2 allocations per type the
deeper chains add. The one once-per-compile copy in that bracket is `publishedDeclarations`, the clone of the settled
tables handed to the front-end workers, and `settledRegionClosures` is the one table whose value changed, from a bool
to a closure with its holder, part and held type: that copy is the price of the workers reading a closure's detail
instead of walking for it. The `--debugstream` builds do not show this term, so it is not tagged.

### Result — 2026-11-16, a row carries its corpus and tree digests, and a delta is withheld across a corpus or a place

The instrument had three gaps, and the rows for 6048b7e and 3b699ff (their notes sections are above) fell
through them:

- **The corpus was in no key.** A row that changed the generator was marked only by its own note, and
  `scale-test` subtracted across it. 6048b7e's row says nothing of the `x_discard` file its commit added.
- **The tree a row measured was recorded nowhere.** 3b699ff's row measured db2de5b with the change applied,
  on the corpus before 6048b7e, and nothing in the row or the tool could show it.
- **The place caveat was false.** It said an allocation delta across two checkouts carries a constant
  offset, so its shape survives. It carries terms that grow with the program.

What was measured, on one machine:

- The same compiler binary and corpus, run from a working directory three path components deeper,
  allocates more at every rung, and the difference grows with the rung: +11,927 / +15,067 / +21,347 /
  +33,907 / +59,027 / +109,267 at rungs 0 to 5, in `phase:load` and `phase:merge` — a per-file term, the
  path identity of each source file. Relocating the whole tree to the same depth gave +34,466 … +131,806:
  the same growing terms, plus flat ones in `insertRangeChecks`, `loadRuntime` and `prepareOutput`.
- A corpus directory of the same length and depth under another name moved one rung-5 compile by about
  1.6 thousand allocations (`signatures` and unattributed).
- The compiler binary's own path is the flat part: about +23 allocations at every rung between the slot
  path and a `temp/` path.
- The builder does not matter: a seed-built compiler and the same source built by itself are
  byte-identical, and repeats at one path are exact.
- 3b699ff's row is reproduced to within 0.02% by a compiler rebuilt from the tree it measured; a compiler
  built from the commit's own sources reads +23,963 … +2,525,299 allocations above it.
- 6048b7e's larger corpus adds 5,118,346 allocations at rung 5, and the seven commits `fa735d3..d32c9d9`
  save 2,566,871 on the old corpus: net about +2.55 M, the difference between ce87c40's row and 3b699ff's.
  ce87c40's row says that difference entered between that row's measurement and its commit; it did, and
  this is its cause, not 5b23b0c.

What `scale-test` does with this change: each row carries a `corpus` digest and a `tree` digest between
`minted at` and `change`, and every older row reads `*(unrecorded)*` in both. One decision governs
every delta: a run is subtracted from the last row only when the corpus digest and the place both match,
and otherwise the allocation and byte deltas are both withheld, with the reason, while the absolute counts
and rung-over-rung ratios still print. `--note` records a row only in the tree the compiler was built
from; `--check-row` measures nothing and exits 0 only when the last row carries the digest of the tree in
the current directory; and `scripts/check-scale-rows.sh` checks that every row a commit adds is last in its
table and carries that commit's tree digest. The place is compared as one whole string because the
measurements above follow no single rule about which part of a path costs. The compiler's depth-dependent
allocation cost is a separate known issue, maxon-lang/maxon#142.

### Result — 2026-11-16, a local's debug row is the code where its location holds its value, and the repeated-version search is one sweep

Slot rows and register rows of the `.mxdbg` sidecar come from one forward must-hold analysis over the allocated function (#118): a row is the code where its location holds the binding's current version on every path. It replaces a liveness harvest for registers and a whole-scope rule for slots.

Emitted code is unchanged: the compiler's own executable was byte-identical to the one a compiler built from 69354ac produces from the same tree (35,980,832 bytes), two commits before the parent, as are the 102 `tests/debug` fixtures. Rows over those fixtures go from 42,172 (9,072 exact duplicates) to 48,396 with no duplicate; sidecars grow 1.7%.

`scale-test`, against the last row:

| rung | allocations | delta | bytes | delta |
|---:|---:|---:|---:|---:|
| 0 | 10,546,498 | −105,132 | 1,150,121,344 | +7,820,288 |
| 1 | 14,626,140 | −213,879 | 1,662,584,064 | +13,369,328 |
| 2 | 22,753,688 | −432,568 | 2,688,567,024 | +24,789,328 |
| 3 | 39,031,748 | −869,224 | 4,752,073,520 | +41,090,112 |
| 4 | 71,745,458 | −1,744,340 | 8,946,363,984 | +82,494,320 |
| 5 | 137,740,952 | −3,495,432 | 17,379,474,000 | +134,702,512 |

Both deltas double per rung: allocations are 2.5% below the last row at the top rung and bytes 0.8% above it. `regalloc:rewrite` CPU with debug info on read about 1.6 to 1.75 times the parent's on an earlier form of this change, against a compiler built from the parent on one tree; it was not re-taken on the final form.

A cost the allocation columns cannot show. A name reassigned the value it already holds makes a repeated version, and the search for the join that covers it walked, for each version, every earlier version of the chain and their dominance frontiers: cubic CPU in the number of versions of one name in one function, with linear allocations. `tests/ladders/genrepeats.sh` builds the shape (`var k = p`, then `N` arms `if c > i … k = p`); `regalloc:rewrite` CPU ticks with debug info on:

| N | 64 | 128 | 256 | 512 | 1024 | 2048 |
|---|---:|---:|---:|---:|---:|---:|
| per-version walk | 37 M | 232 M | 1.64 G | 12.6 G | 97.1 G | not run |
| one sweep per chain | 4.2 M | 4.3 M | 15.7 M | 19.6 M | 32.8 M | 69.4 M |

The search is now one pass per chain: a member tree with binary lifting gives each join the ordinal it needs covered, and a sweep in ordinal order over a lazy minimum segment tree answers every ahead version, O(n log n) per chain. The raw liveness runs are collected only for the names that read them, and the positionless and later-version checks are one stack sweep per group. The `funcs` mode (N functions of 8 arms) was linear before and after.

### Result — 2026-11-17, a row-set answer is kept while the instance registry's epoch stands, and a ring of generics is walked once

Whether a type parameter ever receives an argument of a kind (#66) is answered by walking the rows that instantiate its declaration, following a row whose argument is another declaration's parameter into that parameter's rows. Nothing was kept outside a parse, and the fold kept only whole questions, so on a ring of `N` generics each handing its flipped parameters to the next, every one of the `2N` questions walked the whole ring: `N × 2N` steps in `lowerMaxonToStd` and again in `synthesizeBodies`.

The answers now live in one round on the index, valid while the instance registry's epoch has not moved. Every function that writes something an answer reads advances the epoch, the registry's own mutators only on a real change; a walk during which it moved keeps nothing, and inside a parse or before the baseline settles nothing is kept at all. The walk shares its interior by the rule of strongly connected components: a parameter that closes with no instance while resting on one still pending stays provisional until that one closes, an instance proves every pending parameter, and a proven answer met mid-walk replaces the recursion. One walk of the ring answers all `2N` questions.

`tests/ladders/genshare.sh <N> <mode> <out>` at N = 100 / 200 / 400 / 800, allocations per phase (`--metrics`, field 4) with the ratios of the differences between rungs, against a compiler built from the parent; every rung exits 0 and each pair of executables is byte-identical:

| mode, phase | parent | this change |
|---|---|---|
| `ring`, `lowerMaxonToStd` | 140,616 / 287,774 / 704,305 / 2,021,977 (×2.83, ×3.16) | 113,031 / 190,015 / 343,772 / 651,070 (×2.00, ×2.00) |
| `ring`, `synthesizeBodies` | 130,154 / 175,671 / 327,944 / 874,849 (×3.35, ×3.59) | 116,152 / 126,469 / 147,142 / 188,447 (×2.00, ×2.00) |
| `ring`, `parse` | 2,104,872 / 2,405,748 / 3,068,419 / 4,636,133 (×2.20, ×2.37) | 2,096,791 / 2,369,929 / 2,918,110 / 4,017,758 (×2.01, ×2.01) |
| `cycle`, `lowerMaxonToStd` | 116,206 / 196,562 / 357,091 / 677,961 (×2.00, ×2.00) | 115,625 / 195,297 / 354,442 / 672,528 (×2.00, ×2.00) |
| `cycle`, `synthesizeBodies` | 117,957 / 130,071 / 154,344 / 202,852 (×2.00, ×2.00) | 116,057 / 126,271 / 146,744 / 187,652 (×2.00, ×2.00) |

The `parse` term on the ring was the same walk asked once per parse-time question with a visited set per ask; a walk that follows no view now builds no set, and one that does builds it on the second parameter it enters. `deriveRuntimeNeeds` reads the same on both compilers, to within 126 allocations on `ring` and exactly on `cycle`.

`scale-test` holds no ring, so its columns show only the fixed price per ask. Emitted code is identical at every rung. Against a compiler built from the parent in a copy of the tree, whose `load`, `signatures`, `merge`, `insertRangeChecks`, `prepareOutput` and `loadRuntime` rows differ by the same constant at every rung for that reason, `phase:parse` reads 106 allocations under it at rung 0 and 2,338 under at rung 5, and `phase:frontEndPool` 424 and 2,222 over; no other phase moves with the rung.
### Result — 2026-11-16, where `Map with String, Count` loses to Go's `map[string]int`: two things the shared body does to a String, not dispatch

A measurement, not a change: the attribution of maxon-lang/maxon#82's `map-string-lookup` and `map-string-insert` rows, taken to decide whether per-instantiation specialisation (#106) is the lever. arm64-macos on an Apple M3, go1.27.3, the `aes` hash tier, best of 7 interleaved rounds of 5 repeats, ns per operation. The same day's rows of `docs/hash-benchmark-log.md` are the unmodified benchmark on that host: lookup 237.60 against Go's 33.40 (7.11x), insert 204.96 against 63.19 (3.24x), and the software tier within 1% of `aes` on both, so the hash function is not the gap.

Method. Every arm is a copy of `Map` in a private staged standard library, run by a one-row-per-process benchmark of the same keys (`"key{i}"`), passes and answers in Maxon and in Go, at 1,000,000, 62,500 and 1,000 entries; every arm's answers equal the baseline's. The arms: **G** `Map with String, Count`; **S** a textual `Key = String`, `Value = Count` copy (the hand-specialised body); **C** S copying the key wherever the shared body does (hit, store, rehash move); **CH** S copying at a hit only; **E** S comparing with `String.equals`; **CE** both; **K** S inlined into the loop with borrowed keys; **L** K with one `{tag, value}` element per slot beside a key column. G and S in this harness read within 2 ns of the benchmark's own binaries.

Lookup, ns per operation and share of the gap:

| component | 1,000,000 | 62,500 | 1,000 |
|---|---:|---:|---:|
| G / Go / gap | 234.14 / 32.01 / 202.14 | 75.65 / 8.16 / 67.49 | 66.92 / 6.37 / 60.55 |
| the shared body against a concrete one doing the same work (G − CE) | 2.63 (1.3%) | 2.84 (4.2%) | 3.08 (5.1%) |
| a heap copy of the stored key at every hit | 16.28 (8.1%) | 6.19 (9.2%) | 11.48 (19.0%) |
| stored keys are scattered copies, one more cache miss per hit | 74.29 (36.8%) | 0.88 (1.3%) | 0.62 (1.0%) |
| equality through `String.equals`, a byte at a time (E − S) | 72.75 (36.0%) | 35.46 (52.5%) | 27.79 (45.9%) |
| copy × equality interaction | −4.41 | 1.80 | −1.35 |
| `get`, `findSlot` and the hash out of line, a retain and release per hit (S − K) | 21.09 (10.4%) | 7.67 (11.4%) | 8.18 (13.5%) |
| four columns against one element per slot (K − L) | 3.30 (1.6%) | 1.12 (1.7%) | 1.00 (1.7%) |
| `__str_eq` against Go's `memequal` | 5.56 (2.7%) | 5.09 (7.5%) | 3.95 (6.5%) |
| hash, net of the loop | 1.22 | 1.01 | 1.34 |
| four checked element reads | 2.45 | 2.42 | 2.30 |
| cache-miss term of L against Go | 4.67 (2.3%) | | |
| unattributed residual | 2.31 (1.1%) | 3.01 (4.5%) | 2.16 (3.6%) |

Insert, with the map growing as the benchmark grows it:

| component | 1,000,000 | 62,500 | 1,000 |
|---|---:|---:|---:|
| G / Go / gap | 196.31 / 68.10 / 128.21 | 139.24 / 43.83 / 95.41 | 126.58 / 38.21 / 88.37 |
| growth beyond Go's (grown − presized, each language) | 54.25 (42.3%) | 46.69 (48.9%) | 38.90 (44.0%) |
| the shared body's store, presized (key copies and dispatch) | 25.70 (20.0%) | 9.31 (9.8%) | 15.86 (17.9%) |
| the insert path out of line (S − K, presized) | 13.34 (10.4%) | 5.96 (6.3%) | 5.65 (6.4%) |
| four columns against one element (K − L) | 0.88 | 4.94 (5.2%) | −0.62 |
| the key store: a retain and an out-of-line `__managed_set` | 8.12 (6.3%) | 7.94 (8.3%) | 7.95 (9.0%) |
| `withIterator()` in the benchmark's own loop | −1.60 | 8.79 (9.2%) | 13.27 (15.0%) |
| cache-miss term of L against Go, presized | 16.37 (12.8%) | | |
| hash, two checked reads, two copies of one source | 3.67 | 4.07 | 2.83 |
| unattributed residual | 7.50 (5.8%) | 7.71 (8.1%) | 4.51 (5.1%) |

Growth per entry is 90.3 / 78.8 / 67.5 ns in G, 82.4 / 45.4 / 46.6 in S and 36.0 / 32.1 / 28.6 in Go; both tables rehash at the same load (0.477 to 0.488 after the fill in both languages), so the count of moves is not the difference, the cost of a move is.

What the census of one lookup shows. In G, `Map.get` and `Map.findSlot` are out of line and take three descriptor pointers; the hash and the equality are indirect calls; the equality is `String.equals`, which reads both strings through one throwing `byteAt` per byte; and a retain of a type-parameter value is, for a String, `__str_clone`, one allocation and copy per hit, freed before `get` returns. A rehash retains every key it moves, so a grown map's stored keys are fresh scattered copies. Measured allocations per 1,000 operations: 1,000 for G's lookups and none for S's; 3,591 for G's inserts and 1,067 for S's. In S there is no indirect call, the columns' `get` and `set` inline to loads and stores (so nothing of `Array`'s shared body is left on the path), a lookup examines 1.45 slots, and Go's `faststr` path buys Go nothing here (a `struct{ s string }` key reads the same).

Two readings that were wrong on the way, and what replaced them. (1) *Int keys show the shared body is fine.* `Map with Count, Count` is 2.4x to 3.5x Go on lookup (50.76 / 17.61 / 16.44 against 21.27 / 6.20 / 4.65) and its hand-specialised copy still 1.8x to 2.3x. `Set with Count` is near Go in the benchmark only because `Set.contains` has one call site there and the called-once rule splices it into the loop, where its descriptors fold and its witness calls become direct; `Map.get` has two call sites and `findSlot` three, so they stay shared. What a generic container costs today depends on how many call sites its methods have in the program. (2) *The 1M excess is lost cache-miss overlap from a longer instruction stream.* Lookups made dependent on the value just read do not collapse the per-mechanism costs. The two measured causes are the scattered key copies (copying at a hit only costs 16 ns at 1M; copying at store and rehash as well costs 90) and the long equality holding the value load behind it (hoisting that load ahead of the compare takes E's miss term from 295 ns to S's 221).

A trap in the measuring, with its mechanism. Two arms read 22 and 59 ns slower at 1M in one binary than the same types in another, with identical code. The `aes` tier's round-key table is emitted at 8-byte alignment, and in those two binaries its 16-byte loads straddled a 16 KiB page: with only a string literal lengthened by 8 bytes, the same code ran a lookup in 29 ns or 44 to 53 ns in cache, and 118 or 190 ns at 1M; under `MAXON_HASH_TIER=software` every layout read alike. The benchmark's own binary and every arm in the tables above have the table clear of a page edge. A second trap is in the allocator: when a size class's cached span has exactly one free slot, each allocate-and-free pair evicts and relists the span and costs 15 ns more (20 against 35 ns for a clone-and-drop), so a loop that allocates per iteration can differ between two processes by one live block. A sampling profile agrees with the arms in cache and for growth; at 1M it charges each miss to whichever instruction reads first (188 ns of "equality" in G), so it corroborates and does not attribute.

Verdict: **revisited**. The rule was set before measuring: #106 is confirmed for #82 if the hand-specialised body removes 70% of the Maxon − Go lookup time, or lands within 2x Go, at both the in-cache and the full size. By the letter: S removes 79.4% and 79.9% at 1,000,000 (two sessions), which meets it; 71.6%, 71.1% and 69.9% at 62,500 and 70.0%, 69.0% and 68.7% at 1,000 (three sessions each), which straddle it; and S is 2.27x, 3.49x and 3.97x Go, so the 2x arm is missed at every size. The decomposition decided, because the specialised copy changed more than dispatch: a concrete body also compares with `__str_eq` and retains with `__str_retain`, where the shared body's String witness compares through `String.equals` (#200) and copies the key (#199). Those two are 93% to 98% of what S removes; the shared body against a concrete one doing the same work is 1% to 5% of the gap. So this measurement does not show what specialisation is worth for #82: that reading is taken again once #199 and #200 have landed.

Causes ranked by measured share of the lookup gap, in cache and at 1,000,000: generic String equality, #200 (46-53%, 36%); the key copy, #199, at a hit (9-19%, 8%) and at store and rehash (1%, 37%); `get`, `findSlot` and the hash out of line plus a retain and release per hit, in concrete code too (11-14%, 10%); `__str_eq` against `memequal`, part of #200 (7%, 3%); the shared body itself (4-5%, 1%); layout (2%); unattributed residual 1.1% to 4.5%. For insert: growth beyond Go's, #207 (42-49%), of which the rehash copy of #199 is 8 to 33 ns; the shared body's store (10-20%); the key store through `__managed_set`, #202 (6-9%); `withIterator()` in the benchmark's loop, #201 (0-15%); unattributed residual 5.1% to 8.1%. With both String defects out of the path, the arms put lookup at S's reading, 2.3x to 4.0x Go, and what remains is in concrete code. The two traps are #204 (the key table's alignment) and #203 (the allocator's one-free-slot state).

### Result — 2026-12-10, an Option of a String is the String's two words, so a URL's optional parts cost no box (#603)

x64-linux, a 4-core container. Three trees, each with its own compiler built by `./tools/gate.sh build` in a worktree of it: A = `29bbeb7f93^` (the optional parts as a has-flag beside a placeholder), B = `origin/main` (each part an Option, a box), C = this change. The program runs one `URL` operation in a loop of 200,000 iterations after 1,000 of warm-up, built with each tree's compiler; the allocations are `HeapStats.threadAllocations()` over the timed loop, per operation. Nine rounds, interleaved A, B, C for each operation, each run executing a fresh copy of the tree's executable; the time is the median of the nine. `short` is a URL whose every part fits a String's two words (`http://u:p@h.io:80/a/b/c?q=1#f`; the references `//g.io:81/x/../y?w#z` and `../x?q#f`), `long` one whose parts do not (`https://user:secret@example.com:8443/a/b/c/d?x=1&y=2#frag`; `//other.example.org:9000/p/q/../r?z=3#f` and `../x/y?q=1#frag`), `rfc` RFC 3986's base `http://a/b/c/d;p?q` with `//g` and `g`. `URL.resolve` parses its reference, so its own allocations are those of `resolve` less those of `URL.parse` of the same reference in the same loop.

| operation, URL | A: ns, allocations | B: ns, allocations | C: ns, allocations |
|---|---|---|---|
| `resolve`, a reference with an authority, short | 1462 / 22 (own 9) | 1442 / 25 (own 8) | 1408 / 21 (own 8) |
| `resolve`, a relative reference, short | 938 / 26 (own 17) | 929 / 31 (own 20) | 928 / 27 (own 18) |
| `resolve`, a reference with an authority, long | 2533 / 30 (own 13) | 2469 / 33 (own 14) | 2371 / 29 (own 14) |
| `resolve`, a relative reference, long | 1377 / 30 (own 21) | 1366 / 35 (own 24) | 1341 / 31 (own 22) |
| `resolve`, a reference with an authority, rfc | 334 / 7 (own 1) | 318 / 10 (own 2) | 316 / 8 (own 2) |
| `resolve`, a relative reference, rfc | 496 / 18 (own 13) | 478 / 20 (own 15) | 481 / 19 (own 14) |
| `equals`, short / long / rfc | 16.5 / 17.5 / 14.5 ns | 23.4 / 22.0 / 20.9 ns | 19.5 / 18.3 / 16.7 ns |

C's `resolve` is at or below A's time in every case. A relative one, and one of `//g`, still makes one allocation more than A: the box of the parsed reference `r`. That box comes from the library, not from #603. `c0fce27` writes `let r = URL.withNoParts() if reference.isEmpty() else (try URL.parse(reference))`, so the parse's result reaches `r` as a block argument. `opt`'s `unboxesResult` then reads it as escaping and does not copy `URL.parse` into `resolve`, and `BoxSlots.findParams` keeps a box that a block parameter joins with another (`mixed`). With `let r = try URL.parse(reference)` the parse is copied in and the box goes. `equals` tests each Option with `isstrniche` and a comparison with 0. A branch on either is now selected as the one compare of the second word and a conditional jump, on x64 and arm64, rather than a flag put in a register and tested again: `URL.equals` went from 13 `setcc` to 1 and from 800 to 672 bytes. Its minimum is still 1.5 to 2 ns over A's (17.3, 17.6 and 16.2 ns against 15.7, 15.8 and 14.0): each test loads the 64-bit niche word with a `movabs` of its own.

The compiler's own allocations, `maxon build maxon-bin` with each tree's compiler built from its own `maxon-bin/`, the build cache off, the process total read before the process exits (`HeapStats.processAllocations()` printed by a build of the compiler in each tree with the same one-line change): B 83,500,559 / 83,500,605 / 83,500,590, C 83,493,412 / 83,493,390 / 83,493,492 in three runs each, 7.2 thousand fewer (0.009%) for a `maxon-bin/` that holds the two commits' code more.

`gate selfab --base=origin/main` (`origin/main` against the working tree at this change), 11 runs each, interleaved: the cached rebuild after touching a leaf module (driver) is 2174.4 ms against 2106.5 ms (B/A 0.9688), after touching a low one (diag) 907.6 ms against 876.8 ms (0.9660); the build with the cache off 4451.8 ms against 4538.3 ms (1.0194, the pairs from 0.9569 to 1.1070, the ranges overlapping). The IR of the compiler each makes of `maxon-bin/` holds 15,527 bounds tests and 188 empty-slot reads (`origin/main`) against 15,540 and 188 (this change).

### Result — 2026-12-10, boxes joined at a block parameter share one set of slots, and the inliner follows them (#603)

x64-linux, a 4-core container, the method of the entry above: A = `29bbeb7f93^`'s executable of that bench, B = `origin/main` and C = this change, each built by its own tree's compiler (B's executable is byte-identical from `3590708` to `09ec931`, C's before and after this change's rebases), 21 rounds interleaved A, B, C with the order rotated, a fresh copy of each executable per run: the median `resolve` time of the 21 (and the minimum), and the rounds where C's time is at or below A's. Instructions are I refs per `resolve` from cachegrind over the whole program: 200,000 timed laps and 1,000 warm-up, the start-up's three base parses included. Own allocations are those of `resolve(base, ref)` less those of `parse(ref)`. #603's "2 allocations" had no recorded method: no bench, log entry or comment defines it, and no shape of `resolve` reachable from a String gives 2. The owed figure is `resolve`'s allocations and time at or below A's.

| `resolve`, URL | A: ns (min), own allocations, instructions | B | C | C <= A |
|---|---|---|---|---|
| authority, short | 1431 (1388), 9, 23,220 | 1383 (1347), 8, 22,756 | 1395 (1338), 7, 22,541 | 16 of 21 |
| relative, short | 904 (894), 17, 14,847 | 924 (887), 18, 15,067 | 896 (876), 17, 14,879 | 14 of 21 |
| authority, long | 2452 (2414), 13, 40,772 | 2407 (2325), 14, 40,242 | 2415 (2352), 13, 40,027 | 14 of 21 |
| relative, long | 1302 (1280), 21, 21,101 | 1299 (1269), 22, 21,568 | 1261 (1234), 21, 21,380 | 18 of 21 |
| authority, rfc | 329 (326), 1, 5,448 | 307 (303), 2, 5,210 | 314 (299), 1, 4,995 | 19 of 21 |
| relative, rfc | 480 (469), 13, 8,048 | 472 (459), 14, 8,132 | 458 (446), 13, 7,944 | 19 of 21 |

The owed figure holds in all six rows: C's own allocations and its median `resolve` time are at or below A's. `URL.resolve`'s `let r = URL.withNoParts() if reference.isEmpty() else (try URL.parse(reference))` now copies `URL.parse` in (`resolve` calls it in B, not in C), and `r`'s `alloc 104` goes.

C's instructions are below B's in every row (188 to 215 fewer) and below A's in the four authority and rfc rows. In the two relative rows they are over A's: 32 more (short) and 279 (long). All of the excess is in `urlRemoveDotSegments`, which the library's `c0fce27` rewrote around `urlStartsWithAt`: copied in, each check of a constant prefix is a loop that reads the prefix's bytes with a bounds test per byte, where A's compared against constant bytes. Per function (callgrind, through `--emit-map`), `urlRemoveDotSegments` is 390 and 594 instructions over A's, and every other function nets below A. C with A's `urlRemoveDotSegments` put back runs 14,489 and 20,786 instructions, below A's.

`resolve` less `parse` ("own" time and instructions) is not used for the time: `URL.parse`'s build of a URL from its parts got cheaper (it moves where it cloned), and `resolve` never runs that build, so the subtraction charges `resolve` with a saving it never had. In the long authority row the own count is 229 instructions over A's, while the whole is 745 below.

The compiler's own allocations, building `maxon-bin/` with the cache off, counted before `finishCompile`'s `Process.exit`, three runs each (within 130 of each other): B 83,519.4k, C 83,610.6k (+91.2k, +0.11%). C's compiler on B's tree makes 16.2k more than B's, and B's compiler on C's tree 75.0k more (the compile of the added code). The compiler's own part was 28.4k while the inliner's plan and `BoxSlots` each held a `BoxJoins`. Each `Optimizer` is made per module, so the arrays of each `BoxJoins`, and of its `ir.Flow`, grew again in every module. The `Optimizer` now holds one, which both find again for the function they are given, and the compiler that C makes is byte-identical to the one it made before.

`gate selfab --base=origin/main` (`09ec931` against the working tree), 11 runs each, interleaved:

- **Cached rebuild after touching a leaf module (driver):** 2372.7 ms against 2328.6 ms (B/A 1.0189, pairs 0.9152 to 1.1289).
- **Cached rebuild after touching a low module (diag):** 792.9 ms against 828.0 ms (0.9576, pairs 0.8511 to 1.1123).
- **Build with the cache off (`--full`):** 4808.5 ms against 4813.7 ms (0.9989, pairs 0.9270 to 1.0951).

The ranges overlap. The IR of the compiler each makes of `maxon-bin/` holds 15,628 bounds tests and 188 empty-slot reads (`origin/main`) against 15,698 and 188 (this change). All 70 are in the code this change adds or rewrites, 65 of them in `BoxJoins`: both compilers make 15,628 of `origin/main`'s tree. The timings were taken before `ir.markDefs` took the marking of `BoxSlots.findBoxes` and the inliner's `findPlanFacts`, after which the compiler C makes of `origin/main`'s tree is byte-identical.

### Result — 2026-12-11, a counted loop is unrolled whatever checks it holds and wherever its counter starts, and a literal's bytes fold (#615)

`URL.resolve`'s relative rows ran over `29bbeb7f93^`'s in the entry above, all of it in `urlRemoveDotSegments`, whose `urlStartsWithAt` compares against a literal in a loop. Four changes fix it by general rules in `maxon-bin/opt`, none of them at the URL site:

- **T1 (`03efec9fd`):** a byte read of a literal String at a known index below its length is a constant, beside the fold of its length; unchecked `(x + a) + b` is `x + (a + b)`, and `(x + y) - x` is `y`; the address of a String's bytes takes one frame box per String register.
- **T2 (`062a87f09`):** a checked `x + C` that passed proves that `x + c` does not wrap for `c` from 0 to `C`, so such a checked sum loses its check, and a branch `x + C <= length` proves `x` below the length by `C`.
- **T3:** a loop with checks is copied, each copy with its own failure blocks, and rounds with a function's budget of 1536 added instructions replace the cap of 4 unrolled loops.
- **T4:** a loop's count is found relative to an unknown start. A value is a register from outside the loop plus a constant, and two of one register compare as their constants where the larger is a sum that cannot wrap: a checked one, or one that a passed checked sum covers (`PassedSums.covers`, the rule by which common subexpression elimination unchecks such a sum, so a bound unchecked in the module a copy comes from still counts). With the count known, the copies keep no test, and the guard that rotation leaves before the loop (`at >= at + 3`) is decided by the same rule. The rule that gathers the constants of unchecked sums now keeps the outer sum's signedness: it made every gathered sum signed, so the proof of an unsigned index below a length missed the last read of an unrolled loop.

x64-linux, the bench and method of the entry above (`urlbench2.maxon`, whole-program cachegrind I refs per `resolve`, 200,000 timed laps and 1,000 warm-up). A is `29bbeb7f93^`'s compiler and library, rebuilt in a worktree of its own (its executable is byte-identical to the one measured above); C is this change. The hand-written column is the entry above's C with A's `urlRemoveDotSegments` put back.

| `resolve`, URL | A | C | hand-written |
|---|---|---|---|
| authority, short | 23,220 | 22,131 | |
| relative, short | 14,847 | 14,392 | 14,489 |
| authority, long | 40,772 | 39,569 | |
| relative, long | 21,101 | 20,730 | 20,786 |
| authority, rfc | 5,448 | 4,969 | |
| relative, rfc | 8,048 | 7,565 | |

All six rows are below A, and both relative rows below the hand-written comparison. `urlRemoveDotSegments` alone (callgrind, through `--emit-map`, 21,000 `resolve` calls) runs 500 instructions per call against A's 667 in the short relative row, and 744 against 901 in the long one. Its IR holds no bounds test (A's: 12), 21 byte reads (as A's) and 1 frame box (A's: 21): each prefix test reads the path's bytes at `pos`, `pos + 1`, ... against constants behind the one test of `pos + N` against the length.

`gate selfab --base=origin/main` (T1 and T2 against T1 to T4), 11 runs each, interleaved:

- **Cached rebuild after touching a leaf module (driver):** 2366.9 ms against 2331.1 ms (B/A 1.0154, pairs 0.9224 to 1.0872).
- **Cached rebuild after touching a low module (diag):** 884.5 ms against 890.3 ms (0.9935, pairs 0.9043 to 1.1530).
- **Build with the cache off (`--full`):** 5028.6 ms against 5002.9 ms (1.0051, pairs 0.9044 to 1.0736).

The ranges overlap. Cachegrind counts the compiler that T3 makes and the one this change makes, each building this tree's `maxon-bin/`, at 106.92 G and 107.07 G instructions (+0.13%). The IR of the compiler each version makes of `maxon-bin/` holds 15,754 bounds tests (`origin/main`) against 16,590 (T1 to T4): T3's copies of loops with checks carry the checks that no fact removes, each copy running once what the loop ran per trip. On this tree, T3's compiler leaves 16,607 bounds tests and 73,352 comparisons, and this change's 16,590 and 73,336.

### Result — 2026-12-11, every array and String copy takes unzeroed storage from one runtime constructor (#609)

A copy writes every byte of what it copies, so zeroing its storage first was paid twice. `copyArray` and `copyPlain` (the backend's copy routines) now call `arrayRoom` (`rt.array.room`), the one body behind `arrayNewWith`: a box and its room in one unzeroed allocation up to `arrayInlineBytes` (232 bytes), a zeroed box and an unzeroed room above it, a box alone for no elements. `copyString` and `__Raw.stringRoom` take `rt.allocUnzeroed`. `copyPlain` copies the bytes in one copy, as it did; `copyArray` keeps its per-column stores. `filled`, `toByteArray` and a byte string literal size their array once (`arrayNewWith`), which made them one allocation up to 232 bytes where they were two.

x64-windows, desky, `clone()` of an `Array with Word` of each size and of an `Array with String` of 64 Strings of about 40 bytes; each size copies 256 MiB in all (the Strings 200,000 times). 21 rounds, the three executables interleaved in each round (A, B, then A again as the control); the median of each column, nanoseconds per `clone()`:

| case | A (`origin/main`) | A again | B (this change) | B/A | A/A |
|---|---:|---:|---:|---:|---:|
| 16 B | 14.5 | 14.5 | 14.1 | 0.976 | 1.002 |
| 232 B | 24.1 | 24.3 | 18.2 | 0.754 | 1.007 |
| 4 KiB | 170.5 | 171.5 | 61.2 | 0.359 | 1.006 |
| 64 KiB | 3,304.2 | 3,294.1 | 945.8 | 0.286 | 0.997 |
| 1 MiB | 79,475.0 | 79,631.6 | 37,827.0 | 0.476 | 1.002 |
| 64 Strings | 1,343.4 | 1,341.9 | 1,205.9 | 0.898 | 0.999 |

A 4 KiB or 64 KiB copy runs at about a third of its cost: the zeroing was a second full pass over storage the copy then wrote. An array of Strings saves less, its per-slot owner counts being most of its cost.

`gate selfab --full --base=origin/main`, 11 runs each, interleaved: 3004.9 ms against 3013.4 ms (B/A 1.0028, pairs 0.9826 to 1.0258), within the noise. The compiler each makes of `maxon-bin/` holds 16,523 bounds tests both.

### Result — 2026-12-11, the `Map` arms re-measured: the shared body is the specialised one, and #106's gate is not confirmed

A measurement, not a change: maxon-lang/maxon#82's arms taken again with the compiler that replaced the one of the 2026-11-16 reading, for #106's gate and #82's close. arm64-macos on an Apple M3, go1.27.4, the `aes` hash tier, ns per operation. The instrument is now committed: `bench/maparms/` and `tools/scripts/bench-maparms.py`, whose arms are the program as it is (**G2**: the shared `Map`, `get` at two call sites as in `bench/hash`), **G1** (`get` at one), **S2** and **S1** (a textual copy of `Map` with `Key` and `Value` written out, derived from the library's own `Map.maxon` at each run and staged as a library module, since `__GroupMemory` is nameable only from the library, E3185), **P** (S2 inserting into a map made at its final size) and **K** (S2 with `get`'s probe written into the lookup loop), with Go's `map[string]int64` and `map[int64]int64` in the same interleaved session. A session is 5 interleaved rounds of every arm, each process the best of 5 repeats of 1,000,000 operations per row; three sessions, none discarded. Today's `bench/hash` rows on this host are in `docs/hash-benchmark-log.md`: `map-string-lookup` 46.54 against Go's 33.19 (1.40x, from 7.11x), `map-string-insert` 114.53 against 64.24 (1.78x, from 3.24x), `set-int-contains` 0.89x.

**#106's gate**, shared lookup over specialised lookup, per session and the medians:

| keys, entries | session 1 | session 2 | session 3 | median G2 / S2 | ratio |
|---|---:|---:|---:|---:|---:|
| `String`, 62,500 | 13.70 / 13.81 | 14.70 / 14.78 | 14.81 / 14.79 | 14.70 / 14.78 | 0.994 |
| `String`, 1,000,000 | 44.98 / 44.55 | 44.90 / 44.66 | 44.30 / 43.99 | 44.90 / 44.55 | 1.008 |
| `Count`, 62,500 | 5.18 / 5.14 | 5.40 / 5.39 | 5.54 / 5.54 | 5.40 / 5.39 | 1.000 |
| `Count`, 1,000,000 | 18.44 / 18.76 | 18.52 / 18.19 | 18.89 / 18.91 | 18.52 / 18.76 | 0.987 |

Verdict: **not confirmed**; no cell is near 1.2. The mechanism is in the IR (`--emit-ir`): the compiler lowers each instance of a generic type's method as a function of its own with the type arguments bound (`findInstances`; the shared arm's functions are named `(MapTable with (String, Count)).valueOf`), so the shared `valueOf` and the copy's are the same 125 lines, differing only in value numbers and a source position, with no witness or descriptor call. What #106 asks for is what the compiler does. For `Array` (#106, "what the plan must cover", item 1) per-instantiation compilation changes nothing: an `Array`'s operations are no functions at all in either arm but IR operations (`length.array`, `elemat`, `elemaddrat`), and the map's group storage is read the same way.

**The call-site effect no longer holds.** `get` at one call site or at two compiles alike and reads alike (G1 against G2: 14.81 / 14.70 and 12.23 / 12.28 in cache; at 1,000,000 G1 is 1.3 ns faster on the same lookup IR, which is the binary's layout, not the program). The inliner decides by body size, not by sites: for `String` keys `lookUpKeys` calls `get` out of line at one site and at two (`valueOf` "stays a call: hot 104 over 28"), and for `Count` keys `get` and its probe are spliced into the loop at one site and at two. In `bench/hash`, `probeInts` holds no call: `Set.contains`, `Map.contains` and `find` are spliced, while `lookUpKeys` and `insertKeys` call `get`.

**#82's lookup gap** (String keys, medians of the three sessions; shares of G2 − Go):

| term | 1,000,000 | 62,500 | 1,000 | issue |
|---|---:|---:|---:|---|
| G2 / Go / gap | 44.90 / 34.74 / 10.17 | 14.70 / 8.50 / 6.20 | 12.28 / 6.34 / 5.95 | |
| the shared body (G2 − S2) | 0.35 (3.4%) | −0.09 | 0.17 (2.9%) | |
| `get` and `valueOf` out of line (S2 − K) | 2.82 (27.8%) | 2.63 (42.4%) | 1.84 (30.9%) | #439, #120 |
| Go finds the same pointer on a hit; Maxon's stored keys are copies (Go over copied keys − Go) | 0.53 (5.2%) | 0.46 (7.4%) | 0.77 (13.0%) | none |
| the String hash against `maphash.String` | 0.81 (7.9%) | 0.35 (5.6%) | 0.81 (13.6%) | #602 |
| the concrete probe in the loop against Go's (K − Go over copied keys − hash) | 5.65 (55.6%) | 2.85 (46.0%) | 2.36 (39.6%) | none |

**#82's insert gap**:

| term | 1,000,000 | 62,500 | 1,000 | issue |
|---|---:|---:|---:|---|
| G2 / Go / gap | 115.28 / 67.97 / 47.31 | 95.53 / 41.52 / 54.01 | 67.44 / 37.54 / 29.90 | |
| the shared body (G2 − S2) | 1.46 (3.1%) | 0.68 (1.3%) | 0.30 (1.0%) | |
| growth beyond Go's ((S2 − P) − (Go − Go presized)) | 8.96 (18.9%) | 33.20 (61.5%) | 9.98 (33.4%) | #82's own table stage only (#207 was folded into it) |
| the key's clone (a borrowed element moves into the map only as a copy, E3900) | 2.83 (6.0%) | 2.69 (5.0%) | 3.25 (10.9%) | none |
| the String hash against Go's | 0.81 (1.7%) | 0.35 (0.6%) | 0.81 (2.7%) | |
| the presized insert path against Go's presized (P − Go presized − clone − hash) | 33.25 (70.3%) | 17.10 (31.7%) | 15.57 (52.1%) | #439, #120 for its out-of-line part; the rest none |

Growth per entry is 44.0 / 64.4 / 38.5 ns in S2 against 35.0 / 31.2 / 28.5 in Go; presized, the insert is 69.9 / 30.4 / 28.7 against 33.0 / 10.3 / 9.0. With `Count` keys Maxon's lookup is faster than Go's at every size (18.52 / 5.40 / 4.24 against 24.22 / 6.18 / 4.57) and its insert 1.40x, 1.39x and 1.00x Go.

What the terms are. *Out of line*: for a `String` key, `get` calls `valueOf`, whose body is over the inliner's budget, so each lookup makes two calls; K, the same probe written into the loop, is call-free. *The copies*: an insert must clone a key it borrows, so every stored key is a record of its own and a hit compares bytes, where Go's map holds the caller's string and its compare returns on the same pointer; over copied keys Go reads 0.46 to 0.77 ns slower. *The probe*: K's loop holds no call (the hash is one runtime operation, five array-length checks, four element reads and an inlined String compare per lookup) and is still 2.4 ns in cache and 5.7 ns at 1,000,000 slower than Go's over copied keys; which of those operations costs it is not attributed by these arms. *Growth*: a table that grows hashes every entry it moves again and places it (`drain`), 1.3 to 2.1 times Go's growth cost per entry.

Verdict on #82: **stays open.** Its close needs every term of 5% or more to name an open issue, and four do not: the concrete probe (40% to 56% of the lookup gap), the key copies at lookup (5% to 13%) and at insert (5% to 11%), and growth (19% to 62% of the insert gap), whose only home is #82's own table stage. The two String defects it waited on are gone from the path: the shared `valueOf` holds no call at all, so neither a key copy nor `String.equals` is left on it. What its first reading expected, about 75 ns at 1,000,000 and 28 to 31 ns in cache, is now 44.9 and 12.3 to 14.7.

### Result — 2026-12-11, a String's drop and copy call its routine only where its word needs it (#634)

A String owns nothing unless its word's owned bit says so, and is its own copy unless that bit or the view bit is set; only the drop of a String value tested its word first, and every other drop and copy called the routine, which then made the test itself. Now one predicate per assembler level decides it, by the bits `RoutineKind.stringBits` names (the owned bit for a drop, the owned or the view bit for a copy): `Selector.skipUnlessStringNeeds` in instruction selection, for the drop and the copy of a value and the drop of a place, and `skipUnlessWordHas` in the routines, for a record's field, a union's payload, an array's element (every slot of a `Map`'s group buffer, empty or not, is now a test where it was a call) and a frozen value's or a service's String. A copy that calls nothing is the source's two words, which join the routine's result. `dropString` and `copyString` keep their entry test, through the same bits, for the callers that reach them through a routine word: an interface's table and the runtime's descriptors test nothing first. x64 and arm64 change together, through the routines' `r*` helpers and the selector's shared ones.

arm64-macos on an Apple M3, `bench/maparms/strings.maxon` (the G2 arm, the program as it is) built by `origin/main`'s compiler (base) and by this change's, interleaved in one session: 5 rounds of the two processes, the order alternating, each process the best of 5 repeats of 1,000,000 operations per row, the session the best of its rounds; two sessions, ns per operation:

| row | session 1 base | change | change − base | session 2 base | change | change − base |
|---|---:|---:|---:|---:|---:|---:|
| insert, 1,000,000 | 116.09 | 112.82 | −3.27 (−2.8%) | 118.00 | 113.01 | −5.00 (−4.2%) |
| insert, 62,500 | 95.21 | 89.80 | −5.41 (−5.7%) | 95.65 | 90.90 | −4.75 (−5.0%) |
| insert, 1,000 | 67.70 | 63.25 | −4.46 (−6.6%) | 66.62 | 62.75 | −3.87 (−5.8%) |
| `cloneKeys`, 1,000,000 | 2.85 | 1.76 | −1.09 (−38.3%) | 2.85 | 1.77 | −1.08 (−37.9%) |
| `cloneKeys`, 62,500 | 2.69 | 1.65 | −1.04 (−38.7%) | 2.69 | 1.65 | −1.04 (−38.6%) |
| `cloneKeys`, 1,000 | 3.25 | 2.20 | −1.05 (−32.3%) | 3.25 | 2.21 | −1.04 (−32.0%) |

Every key, `key{i}`, holds its bytes in its words, so its clone is no call at all: about 1.05 ns of each insert. The rest of the insert's saving, 2.2 to 4.4 ns, is the drop of the group buffers that growth drains and of the map at the end, whose String slots are each a test where each was a call. The lookup and hash rows moved by no more than 2.1%.

`gate selfab --full`, 11 runs each, interleaved: 2100.5 ms against 2087.5 ms (B/A 0.9938, pairs 0.9687 to 1.0254), within the noise. The compiler each makes of `maxon-bin/` holds 16,515 and 16,517 bounds tests.

### Result — 2026-12-11, a grow or a split moves each entry once, unchecked, into a table only a drain can fill (#636)

Growth moved every entry of a table through `place(vacancy(hash))`, which tests the slot it gets and counts each entry into `used` and `growthLeft` with an overflow check, after erasing it from the source (a control byte and `used` written per entry); a split drained the full table twice, once for each half, walking every group twice and hashing every entry left in it again. Now `MapTable.drain` is one pass for a grow and a split alike: each entry is hashed once under the map's seed, its pair taken, and placed by `MovingTable.putFresh` into the first free slot of its probe in a fresh table, with no test and no count, as Go's `uncheckedPutSlot`; the source's controls and counts are never written again, and it is dropped at once, as Go never reads a table it has grown out of. The fresh tables are a type of their own: `MovingTable` holds the `left` and `right` tables of a split (an entry goes to the one its hash's bit names) and is made only by its `create`, empty, which refuses a drain of more entries than a table's growth takes: that one check per drain bounds every probe. A grow's `right` is a one-group table that no entry reaches and `finished` drops, because an `Option`'s payload is a `let` and cannot be handed to `putFresh` to fill. Nothing can erase from a `MovingTable` or insert into it, its `finished` gives the tables back, left first, with their counts set once from the control words, and `MapTable` has no unchecked placement of its own. Placement is unchanged: each table receives its entries in the source's slot order and takes the slot `vacancy` gave in a table with no tombstone, so a walk's order is byte-identical under a pinned seed (three seeds, maps of 1,000 to 300,000 entries with removals, before and after). Go decrements `growthLeft` and panics per entry; Maxon counts once, which is the per-entry `try` the survey's arm E measured.

The drain is a method of the table it empties, and it picks the side itself. Written as a method of `MovingTable` taking the source as a `mutates` parameter, it read the source's groups through that parameter four times per entry, a load of where the table lies before each (the IR's `loadat` of the parameter, where a receiver's groups are one `field`); written to call a `MovingTable.placeMoved` that picked the side, it made two calls per `String` entry, since `putFresh` is over the inliner's budget there (110 ops), so `placeMoved` is no leaf and stays a call. Either left the change 0.3 to 1.7 ns behind ALL on the `String` rows. As it is, its loop is ALL's `drainSplit` op for op: one call per entry and one load of the destination's place.

arm64-macos on an Apple M3, go1.27.4, the `aes` tier, ns per operation, three interleaved sessions of `--rounds 5 --repeats 5`, each with **R** (S2 over `origin/main`'s `Map.maxon`, the arm of `bench-maparms.py` that replaces the survey's A, B, D, DA, E and ALL), S2 (this change) and ALL rebuilt on `origin/main`'s map with the survey's substitutions. Base / change / ALL:

| row | session 1 | session 2 | session 3 | median saving | change − ALL, median |
|---|---:|---:|---:|---:|---:|
| `String` insert, 1,000,000 | 109.17 / 94.22 / 93.80 | 109.07 / 94.10 / 94.17 | 108.90 / 94.12 / 93.76 | 14.95 (13.7%) | +0.36 |
| `String` insert, 62,500 | 90.19 / 75.45 / 75.55 | 90.60 / 75.74 / 75.43 | 90.50 / 76.01 / 75.57 | 14.76 (16.3%) | +0.31 |
| `String` insert, 1,000 | 63.12 / 54.19 / 54.79 | 62.81 / 54.86 / 54.06 | 62.69 / 54.12 / 55.18 | 8.62 (13.7%) | −0.59 |
| `Count` insert, 1,000,000 | 53.23 / 47.26 / 47.19 | 53.12 / 47.36 / 47.11 | 53.26 / 47.15 / 47.07 | 5.97 (11.2%) | +0.08 |
| `Count` insert, 62,500 | 44.22 / 38.13 / 39.21 | 44.30 / 38.93 / 39.27 | 44.32 / 38.80 / 39.44 | 5.50 (12.4%) | −0.64 |
| `Count` insert, 1,000 | 29.20 / 26.05 / 26.02 | 29.21 / 26.50 / 25.64 | 29.07 / 25.46 / 26.08 | 3.15 (10.8%) | +0.02 |

The change is ALL: on every row but one the difference changes sign between sessions or is below 0.5%, and on `Count` at 62,500 the change is ahead in all three (0.35 to 1.07 ns); the IR has no op in the change's loop that ALL's lacks, and both make one call per entry on both key types. Every lookup row is within 0.1 ns (0.8%) of the base.

**The insert gap after the change**, against Go (S2 − Go), and what is left of growth:

| row | gap before | gap after | the walk, `String` (W − S2) − `Count` (W − S2) | C against H (drop and free not timed) |
|---|---:|---:|---:|---:|
| `String`, 1,000,000 | 43.82 | 28.17 | 1.90 − 1.85 = 0.04 (0.2%) | −7.49 |
| `String`, 62,500 | 48.46 | 34.18 | 2.02 − 2.12 = −0.09 (−0.3%) | 0.35 |
| `String`, 1,000 | 25.35 | 16.86 | 2.33 − 1.83 = 0.50 (3.0%) | −1.56 |
| `Count`, 1,000,000 | 14.60 | 8.45 | (no walk) | −7.52 |
| `Count`, 62,500 | 11.86 | 6.64 | (no walk) | −0.86 |
| `Count`, 1,000 | −0.36 | −3.34 | (no walk) | −1.14 |

**The drop walk is not a term of 5%.** W, which clears every slot of each drained table before its drop, is no instrument of the walk itself: a `Count` table's drop has no walk at all (`dropArray` has no loop where no column is managed), yet its W − S2 is 1.8 to 2.1 ns, as large as a `String` table's, so W measures its own clear loop. The walk of a `String` table is therefore its W − S2 less a `Count` table's, which is at most 0.5 ns (3% of the gap after the change) and within the noise on the other two rows: it needs no `__GroupMemory` member and no issue. C stays negative: a table that is kept rather than freed cannot be reused, so drained tables are still freed at once. What remains of the gap is outside growth's moves: the key's clone, a fresh table's allocation and zero fill, the bounds tests of each `__GroupMemory` access (#635) and the take's two zero stores per entry.

`bench/hash`, `tools/scripts/bench-hash.py --compiler <origin/main's map> --tiers aes`, six sessions, base / change: `set-int-insert` 59.15 / 52.77, 59.01 / 52.74, 59.21 / 53.02, 59.38 / 52.73, 61.30 / 55.19, 62.15 / 54.34 (−10.8%); `set-int-contains` 17.99 / 18.03, 17.52 / 18.02, 17.37 / 17.93, 17.96 / 18.04, 18.51 / 18.76, 18.67 / 18.29 (the difference −0.38 to +0.56, within the noise); `map-string-insert` 109.48 / 94.01, 109.54 / 94.57, 109.21 / 93.69 (−14.1%). `gate selfab --full`, 11 runs each, interleaved: B/A 1.0039 (pairs 0.9726 to 1.0682), within the noise.

The harnesses that force a hash tier through `MAXON_HASH_TIER` (`bench-hash.py`, `bench-maparms.py`) built their programs without `--hash-env`, so every arm ran the best tier whatever it was told: the `software` rows of `bench-hash.py` since the compiler's cutover are the `aes` tier's. Both now build with it.
