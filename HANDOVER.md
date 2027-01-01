# Handover: a command compares what two compilers say about random programs (maxon-lang/maxon#1274)

This branch is never landed. The code is on `wip/1111-compare`; the scripts that the command replaces are in `handover/`.

## The goal

A command of `maxon-dev` draws random programs, gives each to two compilers and reports each difference: the diagnostics word for word, and the IR of those that are accepted. The issue is the plan. It is run by hand, by no gate.

## Pieces, each a landing with `gate land --earlier`, but for the last

1. The driver, with the generator of ownership and lends: `1105-own-random.py` and `1079-own.py` (two generators by two authors), `1105-rand.py`.
2. Ranges with groups and relations: `1079-rel.py`, `1079-fuzz.py`, `1079-loops.py`.
3. Generic types with bounds and instances, and brands with interfaces: no script exists. The last landing, with `--completes=` and `Fixes #1274`, after one review of the whole.

## What holds for each piece

- The generators are in Maxon beside the lanes of `maxon-bin/dev/fuzz`, and share what those draw. Not the shapes of the optimizer's lanes, nor of `opt/handed`: others have those.
- The other compiler is given by its path. Seeds and count as in the other lanes. A difference prints its seed and the program, and goes through the reducer.
- Valid programs, and programs with one thing broken; about half of each.
- Each generator is shown to find a planted difference in the rule that it is for: a rule broken by hand in one of the two compilers, the seeds that find it, in the commit's message.
- The rules of `maxon-bin/dev`: `fuzzsamples.maxtest`, `fuzzwalk/walk.maxtest`, the CommandList, `docs/COMPILER.md`. The `land` skill gets two lines on when to run it.

## Learned with the scripts

- About 2,000 programs find what there is to find; a run takes minutes.
- Random programs are too often refused: with errors in 75 to 87% of them, few reach the comparison of the IR. Repairing a program by taking out the lines that are refused gives a valid one, and the diagnostics on the way are compared too.
- What found faults: states that differ at a join, writes after a branch, loops, returns in the middle. Ask often which of several equal causes a message names.
- Messages that name a path of a file differ between two trees: run both compilers on the same file.

## State

Paused 2027-01-01.

### Piece 1, branch `wip/1111-compare`, head 886bbd0d, builds
`maxon-dev compare --base=<path>` runs with the generator of ownership and lends (`maxon-bin/dev/compare.maxon`, `comparison.maxon`, `fuzz/compareown.maxon` and `.txt`, `fuzz/repair.maxon`). Seeds 1 to 2,000, by `maxon check`: 976 valid programs all accepted, 1,024 broken ones all refused; one answered other than it was written for is a finding. Design and how a generator is added: `handover/1111-driver.md`. Left, in order:
1. Plant three broken rules of ownership, one at a time, in a second build, and find each; a rule not found means a shape is missing. None is tried yet.
2. With no generator named, `compare` draws from every one in turn by seed; one flag with a closed set of names; the summary counts for each generator what was compared, refused and reached the IR. See whether that is in.
3. A test of the comparison on a fixed pair of answers; `fuzzsamples.maxtest`, `fuzzwalk/walk.maxtest`, CommandList, `docs/MAXON_DEV.md`, `docs/COMPILER.md`, two lines in the `land` skill, `gate site`.
4. generate, fmt, lint, waits, layers, dupes; one commit; rebase; `gate land --earlier`.

### Beside it, branch `wip/1111-orders`: a red of the nightly lane of moving stacks
Run 53130210079 at 8e48af38, `move-stacks (arm64-macos)`: `tests/runtime/macos-in-no-order-of-ticks-and-answers-are-the-calls-of-a-thread-that-computes-on-owed-two-periods.maxon` outlived its 60 s with `--move-stacks=13 --no-model`, MAXON_HASH_SEED=fc12cc90eb3a605a. **It is time, not a hang:** 0.92 s a run without the mode; with it a copy with a deadline of 600 s ended run 1 after 72 s, compile included, 49 s of them in the system. The second walk has 14,578 states and 21.7 million ticks, each tick makes about 12 stack checks, and every 13th check maps a new stack. Only 233,652 of the ticks differ in what the account reads.

No code is written: `wip/1111-orders` is main at c44b26b3, and is not on origin. The mend that is planned: keep the result of `testTaken` by the words that it reads and the tick, so that each that differs is worked out once. It holds only if those words are all that `testTaken` reads and all that it writes is in the result: show that by reading first. Every state is still walked, with no longer deadline and no skip. Then: the times of the two other cases that walk orders, in that mode; a rule broken by hand to see the case red; one commit; `gate land --earlier`, by itself. Figures: `handover/1111-orders.md`.
