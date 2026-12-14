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

**A red lane on main is labelled `ci-red` and fixed ahead of everything else.** A red that an open task takes
joins that task: the orchestrator sends its worker a `CI-RED` and labels the fleet task `ci-red`, and no public
issue is filed. A red no open task takes is an issue labelled `ci-red`, `bug`, `accepted` and `P0`. Either way its
**Repro** is the run URL, the lane and the failing case; its **Suspects** are the code commits this red verdict is
the first on, back to the previous decided verdict of either colour (the commit status `ci/main-verdict` of main's
commits, which a commit with an undecided verdict does not settle).

**The orchestrator decides who fixes a red.** It reads the failing job and gives it, to the culprit or to the
worker best placed to fix it; it learns whose a suspect is from the `Landed:` line or `DONE`
naming the sha, so report every landing with its sha. No worker investigates, bisects or fixes a red on main
unless it is assigned to it: two workers taking one red waste both.

**A worker given a red** fixes it before its next push, ahead of the rest of its task, and lands that fix on its
own. When the red is the very defect its task fixes, the fix is the task's commit, landed as soon as that is green. A worker that meets a red on main without being assigned it, its own gate failing on a step main fails too,
sends a `FOUND` naming the run and the lane, files and claims nothing, and goes on with its task; it lands over a
red that has an owner, naming it.
