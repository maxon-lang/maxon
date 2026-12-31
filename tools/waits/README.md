# The waits ledger

A test waits for an event. A loop that sleeps or yields and looks again is either the subject of its test or a wait for which no
event was found, and a loop that ends on time alone is a fixed wait, which only a test about time may hold. This ledger says which,
for every such loop. The gate's step `waits ledger` (`tools/gate/waits/`) holds it to the tree both ways: a loop with no row fails,
and so does a row with no loop. `./tools/gate.sh waits` (`.\tools\gate.ps1 waits`)
runs that step alone, by the `maxon-dev` built from the sources.

## What is held

A loop whose body, nested blocks included, or whose `while` condition calls one of these, or a function or a method of the same file
that calls one, as `maxon-dev waitscan` finds them (`maxon-bin/dev/waitscan/`, whose list this is):

| Call | Who writes it |
|---|---|
| `sleep`, `Scheduler.yield` | a program |
| `sleep.sleep`, `__Builtins.sleep` | the library's own files of tests, which name the module or the built-in |
| `greenSleep`, `greenPause`, `greenYield`, `sleepMicros`, `sleepMs` | a test of the runtime |
| `sysNanosleep`, `osyield`, `__Raw.callImport1("Sleep", ...)` | a test of the runtime that stops or yields its thread, not its green thread |

A call that `async` starts runs beside the loop, which does not wait for it.

Also held is a `while` that **ends on time alone**: at least one way out of it lies under a clock reading (`monotonicNanos`,
`nanotime`, `eventDeadline`, `foreignTicks`, `Clock.nowMs`, `nowNanos`, `elapsedMs`, `elapsedNanos`, `remainingMs`), and every way out under
nothing but clock readings and values that the loop cannot change (MAXON_DEV.md, `waitscan`). A `for` is never one, since its
range or collection ends it. A way out under a state, one under no condition, a call that the scan cannot see into, as one of
another file, and anything else it cannot tell count as a state's, so the step refuses nothing on a guess.

The loops are those of every program, project, stored fixture (`.fixture`) and support file of `tests/`, of every case of `specs/`
that some target runs, and of every file of tests (`.maxtest`) of `maxon-bin/`, `stdlib/`, `tools/` and `apps/`, the ones that are run by
hand among them. A text that the scan cannot read whole fails the step, since a loop of it may go unseen. One rule leaves a program
out: a `.maxon` file that claims a compile error (`// expect-error:`), and a spec case that pins one, run nowhere.

## A row

`waits.tsv` has a line for each loop, sorted: `<file><tab><function or spec case><tab><loop's label><tab><reason>`. The label tells two
loops of one function apart, and their reasons may differ. Two loops of one label in one function, as the branches of an `#if` hold
them, have two rows. A reason is one of

- `subject`: the sleep, the yield or the time is what the test is about, the only reason of a loop that ends on time alone;
- `paced`: it spaces the input or the work, and nothing is waited for;
- `no event: <state>`: the test needs a state that nothing reports, and looks for it again and again.

A loop that looks again for a state that has an event has no reason: it is converted (docs/COMPILER.md, "Tests", names the event of each
kind of party).

## The states that nothing reports

The list is closed: the members of `UnsignalledState` in `tests/support/looks.maxon` and `tests/support/runtime/looks.maxon`, each
with its comment, and the lines of `states.tsv`, `<state><tab><why nothing reports it>`, for a test that names no support file: a
spec case, a file of tests (`.maxtest`). Any other test calls `lookUntil`, and its state is a member: the step refuses `no event`
for a loop of its own. A state is added only when its event was looked for on every host that the test runs on, and a line of
`states.tsv` goes with the last row that names it. The row of `lookUntil` itself names the union, as does that of
`sleepersUntil` in `tests/support/runtime/looks.maxon`, which looks for one of its states where a test may make no box, that of
`awaitAsleepInSystem` there, for a foreign library's worker, which has no scheduler, and that of `othersParkedUntil` there, whose
state `lookUntil` cannot look for: it parks its green thread between looks.

## A hidden name

A case compiled with several support files has one module, so a top-level name of a file of `tests/support/runtime/` that
`runtime/` declares too stands for the file's in all of them. The step refuses such a name, and names both declarations.

## What the step does not see

- A loop inside a string, as a script's or a program's text that a test writes.
- A loop that calls a function of another file which sleeps, as a support file's, or one of its own file that sleeps only through another.
- A loop that looks again without sleep or yield for a state, as one that spins on `__Raw.spinPause` or repeats a blocking call with
  a deadline.
- A wait in no loop, as one `sleep`, which `maxon-dev waitscan` counts and no step judges.
- Whether a row's reason is true, which its reviewer judges.
