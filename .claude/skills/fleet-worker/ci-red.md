# Known issues and CI reds in the fleet

The orchestrator files, claims and assigns every known issue (the `file-issue` and `assign-task` skills).
A worker's part is the `FOUND` that reports one and the answer when a red is asked about.

## The fields a `FOUND` carries

An unrelated defect (`/land` §10's test) becomes an issue labelled `bug` and `accepted` plus its area
(`compiler`, `codegen`, `runtime`, `stdlib`, `tooling`, `performance`). The `FOUND` gives the orchestrator
what the issue needs:

- **Title:** the one-line symptom.
- **Where:** `file:line`.
- **Seen:** how, and by which change.
- **Repro:** a program that reproduces it: the fixing land's red set.

## CI reds — the `ci-red` label, and the culprit takes its own

**A red lane on main is an issue labelled `ci-red`, `bug`, `accepted` and `priority: high`**, assigned
ahead of every other. Its **Repro** is the run URL, the lane and the failing case; its **Suspects** are the
code commits this red verdict is the first on, back to the previous decided verdict of either colour (the commit
status `ci/main-verdict` of main's commits, which a commit with an undecided verdict does not settle).

**The orchestrator asks only the worker whose landing is a suspect**, known by that worker's own `Landed:` line
or `DONE` naming the sha. No other worker is asked, so report every landing with its sha. The `PING ci-red`
names the run and your landing. A landing on a main that is already red is not asked when the next red verdict
fails only lanes that the previous one failed, while that red's `ci-red` issue is open: its owner has it.

**A worker asked that answers it.** Read the failing job. If your landing broke it, say so: the orchestrator
assigns you the issue, and you fix the red before your next push, ahead of the rest of your task. If it did not,
say what the red is. A worker that meets a red on main without being asked sends a `FOUND` naming the run and the
lane, and files and claims nothing.

**When the answer is "not mine", or none has come by the orchestrator's next wake,** it assigns the issue to the
next free worker, ahead of everything else.
