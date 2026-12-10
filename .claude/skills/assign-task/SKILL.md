---
name: assign-task
description: The orchestrator's procedure for giving a free fleet worker its next task — whether it may take one (the account's budget), which issue it gets (priority, dependencies, areas, host), the planner's structural review, claiming the public issue, the fleet task issue's fields, and the ASSIGN message. Invoke as `/assign-task <worker id>` on a READY, after a DONE, or on a budget `start`.
---

# Assign a task to a worker

A task is one `/land` (or one `/plan-and-land`), never a slice of one. No two open tasks share an area,
and no issue is assigned twice.

## 1. May this worker take a task?

- Run `node .claude/fleet/fleet.mjs budget`. If the worker's account reads `stop`, start nothing on it:
  reply `PAUSE` and stop here. `pause` only means no new worker session is started on the account: an
  existing worker there still takes its next task. An account with no worker on a task reads `start 1` until a window reaches its
  limit (99%, or 95% on the orchestrator's account), so each account always has one. A resumed task (the orchestrator's "Sizing") goes before any new
  issue. An account the user is burning
  down to a reset (a standing ruling on the fleet issue) is the exception: it takes work whatever its
  pacing says.
- `fleet.mjs send` enforces this: it refuses an `ASSIGN` to a worker whose account reads `stop`. Pass
  `--over-budget yes` only on the user's explicit word, such as the burn-down exception. A worker with no
  heartbeat yet needs `--account <label>`.
- Never reuse a long-running session the user has retired.

## 2. Which issue?

An open `metrics` finding for this worker's own landing comes before any other issue
("Watching the compiler's speed and memory" in the orchestrator's instructions). Otherwise take the
highest priority first (`P0`, then `P1`, `P2`, `P3`; the Roadmap's `Priority` field). Within one
priority prefer:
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
- **clear of every open task's area.** If the best candidate overlaps an active task, take the next one.
  If only overlapping work is left, park the worker, or the task, behind it (step 5's `Waits on:`).
- **for a worker that holds no other open task.** A held task is cleared, or reopened for the next free
  worker, first.
- **runnable on this worker's host.** An OS-specific defect needs a worker on that OS. Otherwise the host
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

## 4. Claim it

- `gh issue edit <n> -R maxon-lang/maxon --add-assignee @me`. Never assign one someone else holds.
- `node .claude/roadmap/status.mjs <n> "In progress"` (it keeps the issue's priority and takes it off
  the Backlog).

## 5. Open the fleet task

Write the body in your scratchpad and run `gh issue create -R <fleet repository> --label task
--title "<worker>: <goal> (fixes maxon#<n>)" --body-file <path>`. The title's `<worker>: ` prefix is how
the panel and `fleet.mjs` find the owner. The body holds:

1. `Owner: <worker> (account)`;
2. the goal, one line;
3. the process: `/land <goal>`, or `/plan-and-land <problem>` when the approach still needs the worker's
   survey. Where the issue already carries a plan, name it and say there is no approval halt. For a task
   that is a series, say how few landings it should take;
4. **the area**: the passes, directories or files it will change, as tightly as you can state them;
5. every Roadmap ruling it touches, quoted with its issue number;
6. what it must not touch, naming the tasks that own neighbouring areas;
7. `Waits on: #<task>, …` as the first line, if it is parked behind other tasks;
8. `Scope:` the goal as written, plus every defect the worker finds while doing it: a finding is fixed
   in this task (AGENTS.md's first rule), since a task that leaves one works around it anyway. The one
   exception is a fix in files another open task owns. New work a ruling adds that is not a defect is
   a new task, unless this task's red set cannot go green without it;
9. `Report:` the `DONE` carries the `Landed:` line whole, with its `WATCH`, and, for a task that changes
   `maxon-bin/` or `runtime/`, the self-compile row the worker took on its machine before its first edit;
10. for a worker that pushes a branch the orchestrator lands: `Landing:` rebase the one commit onto main's
    tip immediately before the `DONE`, then stay on the channel until told it landed, and rebase and push
    again when asked.

## 6. Send ASSIGN

Write the message to a file and send it with `fleet.mjs send --as orchestrator --to <worker> --file <path>`:

```
ASSIGN <task> /land maxon-lang/maxon#<n> — <one-line goal>

<the task body>

Your scope is this task as written, plus every defect you find while doing it: fix it in this task and
never work around it. A fix in files another open task owns is a FOUND instead, and you wait for the
answer. New work that is not a defect is a QUESTION.
A design question goes to a planner you dispatch yourself: carry on with its ruling. Land as few times
as the task allows.
Message me only for a QUESTION, FOUND or BLOCKED, a landing (PROGRESS with its Landed: line), and the
DONE: a RULED: line, a defect you fixed and a detail you settled ride in the next of those.
Keep your context small: surveys, code reading, logs, gate output and traces go to agents that return
their conclusion; read only what you must to judge it.
Split the /land into pieces and pick each piece's model (AGENTS.md). Heartbeat with --task <task>.
Test only what your change touches: `--filter`ed specs while you work, the focused gate (`gate land`) once at the end.
The full gate (`.\tools\gate.ps1 check`, `./tools/gate.sh check`) is CI's.
Push to a branch of your own if you cannot push main, then DONE <task> <sha> <branch>.
```

## Afterwards

- A `PROGRESS` that reports full-suite runs, repeated gate runs on an unchanged tree, or gates before the
  change is finished gets the testing line back.
- A task returned to open sets its issue back to `Ready` and unassigns it.
- A task moved to another worker is never retitled: close its fleet task issue (`not planned`, naming
  why) and open a fresh one for the new owner, so the panel's clock and the title's owner both start over.
- The fix's `Fixes #<n>` closes the issue, and `fleet.mjs land` closes the task and releases its waiters.
