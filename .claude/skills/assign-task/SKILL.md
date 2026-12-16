---
name: assign-task
description: The orchestrator's procedure for giving a free fleet worker its next task — whether it may take one (the account's budget), which issue it gets (priority, dependencies, areas, host), the planner's structural review, claiming the public issue, the fleet task issue's fields, and the ASSIGN message. Invoke as `/assign-task <worker id>` on a READY, after a DONE, or on a budget `start`.
---

# Assign a task to a worker

A task is one `/land` (or one `/plan-and-land`), never a slice of one. No two open tasks do the same work (one issue,
one defect, one design), and no issue is assigned twice. Tasks may change the same files: each worker rebases onto
main's tip and merges when it lands.

## 1. May this worker take a task?

- Run `node .claude/fleet/fleet.mjs budget`. If the worker's account reads `pause` or `stop`, start nothing on it:
  reply `PAUSE` and stop here. An account with no real-machine session on a task reads `start 1` while one is idle,
  until a window reaches its limit (99%, or 95% on the orchestrator's account), so each account always runs one task on a
  real machine; the pacing decides only additional tasks, and a cloud worker is started only for those. A resumed task (the orchestrator's "Sizing") goes before any new
  issue. An account the user is burning
  down to a reset (a standing ruling on the fleet issue) is the exception: it takes work whatever its
  pacing says.
- `fleet.mjs assign` and `send` enforce this: they refuse an `ASSIGN` to a worker whose account reads `pause`,
  `stop` or `held`. Pass `--over-budget yes` only on the user's explicit word, such as the burn-down exception. A
  worker with no heartbeat and no recorded cloud request needs `--account <label>`.
- Never reuse a long-running session the user has retired.

## 2. Which issue?

An open `metrics` finding for this worker's own landing comes before any other issue
("Watching the compiler's speed and memory" in the orchestrator's instructions). Otherwise
`fleet.mjs next` lists the candidates in this order, with every rule below that a script can check already
applied (Ready, unassigned, a priority, no class work, nothing open blocking it, no open task naming it);
areas and host are yours to judge. By the maintainer's ruling the priority says it all: `P0` (bugs) first,
then `P1` (parity with the old compiler, the `v0.7.0` release), then `P2` and `P3` (the `file-issue`
skill), with `performance` issues last within a level. Within one priority prefer:
1. work that unblocks other tasks;
2. the next milestone's open issues;
3. the oldest.

It must be:
- **on the Roadmap, `Ready` and unassigned.** Nothing on the Backlog is assigned; moving an issue from
  the Backlog to the Roadmap is the user's decision.
- **not a class issue, nor a stage of one.** An issue with sub-issues is a class plan, and each
  sub-issue is one stage of it. The maintainer starts a session per class, which lands the stages in
  order; they are assigned to the maintainer and are never the fleet's. A fleet task whose area a running
  class holds is parked behind it.
- **not blocked.** Every issue in its "Blocked by" list is closed
  (`gh api repos/maxon-lang/maxon/issues/<n>/dependencies/blocked_by -q '[.[]|select(.state=="open")|.number]'`
  prints `[]`).
- **not work an open task is doing.** A candidate whose defect, design or code another open task's change is
  already fixing or rewriting waits behind it (step 4's `Waits on:`). Sharing files is no reason to wait.
- **for a worker that holds no other open task.** A held task is cleared, or reopened for the next free
  worker, first.
- **runnable on this worker's host.** An OS-specific defect needs a worker on that OS. A macOS one goes to the
  worker on the Mac when one runs there (`fleet.mjs status`). While none does and the Mac is online
  (`tools/scripts/mac-host.sh status` reaches it), any worker takes it and does its macOS work on the Mac over ssh
  through `mac-host.sh`. Otherwise the host
  only breaks ties when several workers are free: the heavier task goes to a desktop machine. Nothing a
  landing waits on goes to a host that may go offline. Never make work wait for a particular host.

## 3. Planner's structural review

Before you assign the issue, the `planner` examines it for its structural cause. Is it one instance of a
decision made in several places, or of a rule no single place owns? The planner designs the fix at that
one point, folds in the issue's siblings, and splits the work into tasks, each one `/land`, with each
task's area and dependencies.
- Close or retitle the sibling issues a plan absorbs.
- No issue skips this, however small its stated fix: the stated fix is often the per-instance patch.
- An issue the sweep already reviewed, and whose plan is recorded, needs no second review.

## 4. Write the task body

Write it in your scratchpad. It starts after the `Owner:` line, which `fleet.mjs assign` writes, and holds:

1. the goal, one line;
2. the process: `/land <goal>`, or `/plan-and-land <problem>` when the approach still needs the worker's
   survey. Where the issue already carries a plan, name it and say there is no approval halt. A task
   lands once (the `fleet-worker` skill): work too large for one landing is split into tasks here;
3. **the area**: the passes, directories or files it is expected to change: a guide, never a fence;
4. every Roadmap ruling it touches, quoted with its issue number;
5. `Waits on: #<task>, …` on a line of its own, if it is parked behind other tasks;
6. `Scope:` the goal as written, plus every defect the worker finds while doing it: a finding is fixed
   in this task (AGENTS.md's first rule), since a task that leaves one works around it anyway. The one
   exception is a defect the worker cannot fix itself (it needs a host the worker does not have). New work a ruling adds that is not a defect is
   a new task, unless this task's red set cannot go green without it;
7. `Report:` the `DONE` carries the `Landed:` line whole, with its `WATCH`, and, for a task that changes
   `maxon-bin/` or `runtime/`, the self-compile row the worker took on its machine before its first edit;
8. for a worker that pushes a branch the orchestrator lands: `Landing:` rebase the one commit onto main's
   tip immediately before the `DONE`, then stay on the channel until told it landed, and rebase and push
   again when asked.

## 5. Assign it

```
node .claude/fleet/fleet.mjs assign --to <worker> --issue <n>[,<m>] --goal "<one line>" --body-file <path> [--process plan-and-land]
```

Before it writes anything it refuses: a worker holding another open task, an issue another open task names, an
issue that is not open on the Roadmap, a class plan's, or held by someone else, and an account that may take no
work. Then it opens the task issue, titled `<worker>: <goal> (maxon#<n>)` (the prefix is how the panel and
`fleet.mjs` find the owner), with the `Owner:` line and, for a cloud worker, its `Cloud:` note; claims each issue
(assignee and `In progress`); and sends the `ASSIGN`, which ends with `.claude/fleet/assign-trailer.md`.

## Afterwards

- A `PROGRESS` that reports full-suite runs, repeated gate runs on an unchanged tree, or gates before the
  change is finished gets the testing line back.
- A task returned to open sets its issue back to `Ready` and unassigns it.
- A task moved to another worker is never retitled: close its fleet task issue (`not planned`, naming
  why) and open a fresh one for the new owner, so the panel's clock and the title's owner both start over.
- On the `DONE`, `fleet.mjs done` closes the task, checks the issues its commit fixes are closed, sets one it left open back to `Ready`, and releases its waiters.
