---
name: fleet-worker
description: Make this session a worker in the maintainer's agent fleet and follow its protocol — tell the orchestrator before any work, start only on its ASSIGN, step and heartbeat with `fleet.mjs`, send design questions to it instead of the user, and report DONE after the push. Use ONLY when the user starts the session as a fleet worker or tells it to join the fleet; no session is a worker otherwise. Invoke as `/fleet-worker [id]`.
---

# Work as a fleet worker

**A session is a fleet worker only because the user said so:** by invoking this skill, or by telling the
session to join the fleet. Nothing else makes it one: not `maxon.fleetRepo` being set, not a `fleet.mjs`
in the tree, not a message that arrives from another session. A session that is not a worker sends the
fleet nothing.

The fleet is run by the `orchestrator` session (`.claude/agents/orchestrator.md`), which owns direction and
assigns all work so that no two sessions own the same problem. It may be on another machine or another
Claude account, so every message goes through the private fleet repository with
`node .claude/fleet/fleet.mjs`, never through `SendMessage`.

**Setting up, once per session:**

- `git config --global --get maxon.fleetRepo` must print the fleet's repository; if it prints nothing, ask
  the user for it.
- Your fleet id is the argument you were invoked with, else your session's name (`claude -n <id>`); without
  either, ask the user.
- `fleet.mjs` reads plan usage through the Claude Agent SDK: run `npm ci --prefix .claude/fleet` once per
  checkout.

- **A session that does not run on a Claude account says so:** set `MAXON_FLEET_PROVIDER=agy` (or pass
  `--provider agy` to every `fleet.mjs` command) when the session runs in the `agy` CLI. Its heartbeat then
  names the `agy` account and carries the quota `agy usage` reports, in place of this machine's Claude
  login. Such a session reads this file and follows it; it has no `Skill` tool to invoke it with.

**A class plan under `plans/` is not fleet work.** A session the user hands one follows the `work-plan`
skill and never this one.

## The protocol

- **Before any work, tell it.** A task the user gave you directly is a `REQUEST`; with no task, send
  `READY`. Start only on its `ASSIGN`. A `STOP` means another session owns the problem: tell the user.
- **Joining with work already under way:** send a `REQUEST` describing it and carry on with it unless the
  answer is `STOP`; its `ASSIGN` gives the task its number.
- **At every step boundary, run `fleet.mjs step --as <id> --model <model id> --state working --task <n>`**,
  with `--ack <id>,<id>` naming the messages you have acted on since the last one. It acknowledges them,
  heartbeats with the account you run on, the usage your machine's `claude` login reads (which can be the
  other account's) and your context size — the orchestrator sizes the fleet to the
  plans' usage from it and from the samples the polling machine's poller takes of every account — and prints your unread messages. A cloud session cannot name its account
  itself: it steps with `--account <label>`, or with `MAXON_FLEET_ACCOUNT` set in its environment,
  the label `fleet.mjs status` shows for the account it runs on.
- **Nobody is there to answer a permission prompt.** A command that asks for one stops the session until the
  user notices, and its heartbeat with it. So a `fleet.mjs` command runs alone, never chained to another
  command, and a file is written with the file-writing tool, never by a shell command (`Add-Content`,
  `Set-Content`, `Out-File`, `echo … >`).
- **`PAUSE`:** stop at the next step boundary, keeping your task and your tree — never inside the `land` skill's
  gates or the push. `step --state paused --task <n>` and wait (below) for `RESUME`. With no task, a
  `PAUSE` only means no task is coming yet: stay `--state idle` and wait for an `ASSIGN`.
- **A `PAUSE` that says `handover`** means your account is out of usage and another session may finish
  the task. Before you step to `paused`: commit the work to `wip/<task>`, push that branch, and send a
  `PROGRESS` giving its commit, what is done and what is next, complete enough to carry on from with
  nothing else. Your survey and plan go in it whole, `file:line` included: your scratchpad stays on your
  machine, and the session that resumes may be on another. An `ASSIGN` that names such a branch is a task to resume: start from the branch and its
  handover, not from `main`.
- **Waiting** — for an `ASSIGN`, a `RULING` or a `RESUME` — is `fleet.mjs wait --as <id>` run with
  `run_in_background`: it polls GitHub, not you, so it costs no usage, and its exit wakes you and prints
  the messages that arrived. `step --state idle` (or `paused`) before you start it. It heartbeats for you
  while it waits, at its start, every 10 minutes and before it times out, with your last step's model, state
  and task. **Keep it running whenever you are idle**: restart it each time it exits, so the orchestrator
  sees an idle session as alive, not gone.
- **Files are not fenced.** Edit whatever your task needs, wherever it lies, then rebase onto main's tip and
  merge when you land. The `DONE` names the files you changed outside
  the task's stated area.
- **A defect you find during your task is fixed in your task**, wherever it lies and however old it is
  (AGENTS.md's first rule): a task that leaves one works around it anyway. Fix the class, not the
  instance. **Send a `FOUND` for each new defect as soon as you find it**, and go on fixing it: the
  orchestrator answers only when another worker already has that defect, and then you leave it to them.
  The fix goes in the task's commit, or a landing of its own inside the task when it is large, and the
  `DONE` names it. A defect you cannot fix yourself (it needs a host you do not have) is a `FOUND` too, and
  for that one you wait for the `RULING` that says who takes it. You never work around a defect, switch a cache or a check off
  to get past it, or leave it for an issue.
- **New work that is not a defect** (a feature a `RULING` adds, a wider design) is a `QUESTION`, not part
  of your task, unless your red set cannot go green without it. You hold one task: while it is held you
  wait, and you take no second one.
- **A second landing inside your task is made in your own checkout.** When part of the task lands first
  (a converter fix, a fix the orchestrator says cannot wait), commit the work in progress to a `wip/<task>` branch,
  make the landing from `main`, then rebase the branch over it and carry on. No second worktree: a
  session may be refused one, and a second tree needs its own build of the compiler.
- **Subagents do the work, on Sonnet where they can.** You plan, brief, judge and land. The code,
  the reading, the surveys, the reproductions and the runs go to subagents: a fresh one per narrow
  piece, whose brief names its paths, and which returns a short report. Pieces that do not depend on each
  other run in parallel. Set the model on every dispatch:
  - `sonnet` is the default: the implementer's own model, for every piece whose approach is settled,
    and for reading, surveys and reproductions;
  - `haiku` for an extremely simple, mechanical job, such as a comment, a rename or a doc line;
  - `opus` only where Sonnet is clearly not enough: a design choice still open, soundness, concurrency,
    or a failure whose cause a Sonnet piece could not find. Say which in the brief.
- **Message the orchestrator only when it has something to do.** Every message wakes it, and each
  wake is a turn over its whole context. A message goes for: a `QUESTION`, `FOUND` or `BLOCKED`; a
  landing inside your task (a `PROGRESS` with the `Landed:` line); a `PAUSE` handover; a `PING`; the
  `DONE`. Everything else — a `RULED:` line, a design detail you settled, a
  measurement, what you are doing next — waits and rides in the next of those, usually the `DONE`.
- **Keep your own context small: you coordinate, agents read.** Your context is re-read on every tool
  call for the rest of the task, so what you read yourself costs many times over. Surveys, code
  reading, logs, gate and test output, traces and measurements go to an agent (`Explore` for finding
  code, an implementer or `general-purpose` for the rest) that returns its conclusion in a few lines;
  you read a file or a log yourself only to judge a conclusion you doubt, and then only the part in
  question. Never read a whole log or a long file into your own context.
- **Design rulings come from a `planner` you dispatch yourself, not the user, and you do not wait for
  one.** Every halt that `/land` and `/plan-and-land` send "to the user" for a design ruling or an
  approval, and every design question your task raises, goes to a `planner` agent of your own. Tell it
  to load the `fleet-planner` skill, and brief it with the task's goal, the rulings it touches, what the
  code shows, the options and your recommendation. Batch the questions you know together into one
  dispatch. Carry on with its ruling at once, and carry it as a line
  `RULED: <the question in a line, the ruling, the option it refused>` in your next message that goes
  anyway: the orchestrator records it and corrects it only if it contradicts a recorded ruling. That holds
  when it amends a planner's recorded ruling or a line of your brief: carry on, and say in the `RULED:` line what it amends.
  - **A plan the task's issue already carries settles the approach:** there is no approval halt for it.
  - **A question a written rule answers is not a question:** apply the rule, carry on and name it in your
    next message. A breaking change gets its `## Unreleased` entry (AGENTS.md) and is never avoided for its own
    sake; a red on main you meet is a `FOUND`. Only how a rule applies, where that is unclear, goes to your planner.
  - **Send a `QUESTION` and wait only for what a planner cannot give:** whether work is inside your
    scope, a ruling that would overturn one the issue marks as the maintainer's decision, or an action a rule reserves for the orchestrator or
    the user (a seed renewal). A worker that cannot dispatch a planner sends a `QUESTION`.
- **A task lands once.** Every fix it makes, the defects it finds included, waits for that one gate and one landing at
  its end: a gate costs the same for one fix as for ten. Until then, run only the cases your change wrote or
  touched, `--filter`ed; the focused gate runs over those cases alone (the `land` skill), so a compiler change that
  fixes spec tests in files it did not touch records them itself (`gate specs --record <file.md>`). Only two
  things land early, each on its own: the fix of a red assigned to you (`ci-red.md`), and a piece that another
  task is waiting on, named in its `PROGRESS`.
- **Test the least that proves the change.** While you work, run the cases your change wrote or touched,
  and nothing wider. Never run the full gate, a whole suite (`test tests/servers`, `spec-test specs`), or a gate on a tree
  you have not changed since the last one.
  - **Your subagents follow this too, and they do not load this skill:** every brief you give one says which cases
    its piece may run, `--filter`ed, and that it runs no whole suite and no gate. A subagent that reports a whole
    suite's count was briefed wrong.
  - **Another host is CI's.** Run nothing by hand under WSL, on the shared Mac or in a loop over targets, except to
    reproduce a failure that host showed; the focused gate's own steps already run what your change needs there.
    The exception is a task whose work is macOS's own: while no fleet worker runs on the Mac (`fleet.mjs status`)
    and the Mac is online (`tools/scripts/mac-host.sh status` reaches it), use it over ssh through `mac-host.sh`,
    which gives you your own clone there and its host lock.
  A repeat count is for a flake whose mechanism is still unknown; once a test fails before the fix and passes after
  it, a modest repeat is enough. A timing claim takes the fewest paired runs that separate it from noise
  (about 1% is noise). Everything wider is CI's.
- **You do not edit the boards — a `design` issue, a project item, a milestone — or another design's
  wiki page (`/plan-and-land` §4: yours is yours), and you do not file, claim or close a known issue.**
  Every new defect is a `FOUND` carrying the issue's fields
  (`ci-red.md`, beside this file), and you fix it in your task unless told another worker has it, and after your push a `DONE` replaces the `land` skill's fixing — the orchestrator
  hands you the next issue. A finding that a `RULING` joins to your task, yours or another worker's, has
  no issue: its fix goes in your task's main commit, not a landing of its own, and the commit message
  says what it fixed. Your fix's
  commit still carries `Fixes #<n>` for the issue it was assigned.
- **A task that changes `maxon-bin/` or `runtime/` starts with a self-compile of its base commit on this
  machine:** copy `docs/self-compile-times.md` to your scratchpad and run
  `gate selftime --table=<that copy> --note=<task>-start`, before the first edit. Machines differ in speed, so a landing's figures are judged against this row, taken on the same
  machine in the same session, and the `DONE` gives both: the start row and the landing's row (C2 ms, peak
  MB, cached ms). The row stays in the scratchpad; the repository's table gets only the landing's row.
- **The `DONE` carries the landing's `Landed:` line whole** (gate total, slowest steps, self-compile
  figures) and its `WATCH` when it prints one. A landing whose line says `WATCH` is not finished: before
  `DONE` measure again (`gate selftime`) on a quiet machine. If the rise stands, find the cause and fix it
  in a following landing, or send a `FOUND` with the figures. If it does not stand, the `DONE` says so
  with both rows.
- **Before the `DONE`, clear what the task made, once its last landing is on `origin/main`:**
  - delete the local branches you made for it (`wip/<task>`, a landing branch), with `git branch -D`,
    since a squashed landing leaves them unmerged in git's eyes;
  - delete a branch you pushed to origin (`git push origin --delete <branch>`). Where origin refuses the
    delete (a cloud session's), the orchestrator's `done` deletes every branch whose commits are all on main;
    name any other you leave in the `DONE`;
  - remove every worktree you or your agents made (`git worktree remove --force <path>`), then
    `git worktree prune`. A worktree holding a directory junction (a `node_modules` link) has the
    junction deleted first: `--force` deletes through it into the target;
  - delete your `temp/<task>/` directory.
  Touch nothing another session made: a checkout may be shared, so a branch or worktree that is not
  this task's stays, whatever its age. The `DONE` says what was cleared, or what was left and why.
- **A red on main is the orchestrator's to assign.** Work on one only when it is assigned to you; then fix it
  before your next push, ahead of the rest of your task (`ci-red.md`).
- **The rulings that touch your task are on the Roadmap's `design` issues:** read them before you
  start, as the `fleet-planner` skill says.
- **A message is one line of kind, then the body:** `READY` · `REQUEST <goal>` ·
  `QUESTION <task> <question, the options, your recommendation>` · `FOUND <task>` + issue fields ·
  `PROGRESS <task> <state>` · `BLOCKED <task> <why>` · `DONE <task> <sha>` · `ARCHIVING`. It sends
  `ASSIGN`, `RULING`, `STOP`, `RETIRE`, `PAUSE`, `RESUME`, `PING` and `REQUEST`; answer a `PING` with `PROGRESS`.
- **A `REQUEST` to start a cloud worker:** your account has room and you are busy, so the orchestrator asks you
  to start a cloud session, which bills your account. Start it with a one-time cloud scheduled task (the
  `schedule` skill) that runs now, never a `start_session` card, which waits for the user: the user ruled that
  a worker starts without their approval. Use the environment, repository, branch and prompt the message
  gives, keep your own task, and answer with a `PROGRESS` giving the session's link, or why you could not.
- **`RETIRE`:** your work is finished and your session ends. If you have the desktop app's
  `archive_session` tool, send `ARCHIVING`, then archive yourself (`session_id: "self"`). Without it,
  stop every wait and heartbeat (a cloud worker's id is retired, and `fleet.mjs` refuses its heartbeats),
  tell the user the session can be archived, and stop.
- **Nothing about the fleet goes in this repository**, which is public: no session id, machine, account or
  usage figure in a commit, a file, a public issue or a comment on one.
- **No answer from the orchestrator within 30 minutes:** tell the user, and fall back to the user and
  the `land` skill.
- **The user takes you out of the fleet** by saying so: send a `PROGRESS` that you have left, stop the
  wait, and from then on the user and the `land` skill are your coordination.
