---
name: run-stage
description: The orchestrating (main) session's procedure for executing one stage of the plan, from reading the stage to reporting it; use it when asked to run, start or continue a plan stage. Only for the main session — a subagent following a brief must not use it (it implements directly and never spawns further agents).
---

# Running one stage of the plan

The plan is `C:\Users\Eric\.gemini\antigravity\brain\de77fa0c-5fcc-4f70-b8fd-8c17e7a03ef2\plan.md`. This skill is for the
session that talks to the user. **A subagent never uses it:** it does the brief it was given, implements directly, and
spawns no agents.

## Rules of the session

- **The main session plans, briefs, merges and reports. Every implementation task goes to a subagent.**
- **Model:** `sonnet` by default. `opus` only for design-heavy or subtle work: the scheduled front (plan 1.2a), porting
  the checker's ownership and range analysis, or debugging a failure whose cause is not obvious.
- **Parallel subagents that edit files get their own git worktree only when the state they need is committed.** A
  worktree starts from HEAD, so it lacks every uncommitted or untracked file (`maxon-bin/`, `cmd/`, earlier stages' work), and
  commits happen only when the user asks. Otherwise run the tasks sequentially in the main tree, or give each parallel
  subagent disjoint paths in the main tree. Tightly coupled sequential edits go to one subagent in the main tree.
- **Workflow scripts** (multi-agent) only when the user asked for a workflow; otherwise the Agent tool.
- **Context control.** The main session reads no large file and no dump: maxon's `Parser*.maxon` files are ~600 KB and
  `docs/LANGUAGE_REFERENCE.md` ~420 KB; search them with Grep and read line ranges. Each subagent gets one narrow task,
  file paths (never pasted contents), reads big files only by search and line ranges, passes large intermediate results
  through scratch files, and returns a short summary. A fresh subagent per task; do not reuse one across tasks.
- **A repetitive multi-file change is made by a tool first**: a command of the compiler or of the gate (`gate/`)
  (as the converter is), run once, reviewed by its diff. Hand edits across many files are a sign the tool is missing.
- **Open decisions go to the user**, batched in one message, the recommended option first, before delegating any work
  that depends on them.

## Decisions that hold (do not re-argue)

- The compiler is `maxon-bin/`, built from the seed (`maxon-bin/AGENTS.md`, "Building and testing"). The generators
  (`gen/`) and the gate (`gate/`, started by `.\gate.ps1`) are Maxon programs too; the repository holds no Go but the
  benchmarks' comparison peers.
- Compatible with current maxon (`C:\Users\Eric\Dev\maxon`: `maxon-bin/`, `stdlib/`, `specs/`, `docs/`) except deliberate
  minimaxon changes, recorded in docs/DIFFERENCES.md "Where it differs from Maxon". Where maxon code is not converted it is still
  the reference for behaviour, edge cases and names.
- Maxon code and tests are reused through the converter; converted files are regenerated, never hand-edited.
- Byte-identical output is never a goal. Gates are functional: the suites pass with 0 leaks.
- Testing is minimal (see "Before a commit"). A test is added only when a bug would otherwise come back or nothing in
  the corpus covers a feature. No test-first rule.

## Procedure

1. **Read the stage.** Find its heading in the plan (`Grep "^### Stage"`) and read only that section, plus the sections
   it names and the decisions it depends on (plan section 1 "Core Principle", the generator table). List what is
   undecided and ask the user, batched, before any delegation that depends on it.
2. **Scout cheaply.** Build the work list with Grep and Glob over the paths the stage names, or one Explore subagent
   that writes its findings to a scratch file. Do not read big files.
3. **Split into narrow tasks; decide order and parallelism.** A task is one goal with a path list a subagent can finish
   alone. Independent tasks that touch different files run in parallel (worktrees per the rule above). Tasks that edit the
   same files, or where one needs the other's output, are sequential or one subagent. Put a generator or conversion tool
   task before the tasks that use its output. Choose the model per task (rules above).
4. **Brief each task** with the template below. Name the skills the brief should use: `language-change` (exists) for any
   grammar, syntax or diagnostic change, `convert-from-maxon` (exists) for pulling code or tests from maxon, and
   `write-self` (exists) for any code in `maxon-bin/` or `runtime/`.
5. **Run, monitor and merge.** Start subagents, wait for their short reports, and monitor them (next section) after
   each round, before merging. Subagents in a worktree leave their changes
   uncommitted; transfer each with `git -C <worktree> add -A`, then
   `git -C <worktree> diff --cached --binary --no-renames HEAD > <scratch>/task.patch`, then
   `git apply --3way <scratch>/task.patch` in the main tree (a plain `git diff` after `add -N` breaks when the agent
   moved a file with `git mv`). Resolve conflicts by script where both sides ran a rewrite (take the main tree's side
   and re-run the rewrite on those files), run `.\gate.ps1 generate` on the
   merged tree, then `git worktree remove --force`. The main tree is for merging only: every agent gets a worktree.
   Run git against a worktree with `git -C`, never `cd` into it (the shell's working directory would stay there). Then run the checks once, on the merged tree. A failure goes to a fresh subagent with
   the failing output saved to a scratch file; `opus` when the cause is not obvious.
6. **Update the docs.** `docs/` for what the stage changed (`SUBSET.md`, `CLI_REFERENCE.md`, `COMPILER.md`: packages, pipeline, IR;
   `DIFFERENCES.md`), and the stage's status in the plan, in its heading as the existing ones do
   (for example `— implemented, uncommitted`).
7. **Report to the user and stop.** Say what landed, what the suites showed, what is left or was decided on the way.
   Do not commit unless asked; when asked, commit directly on `main`.

## Monitoring subagents

A standing rule, applied after every task or workflow round and before merging.

- **Check the cheap signals.** Tokens, tool calls and duration (task notification or workflow journal) against what the
  task should take. Read each short report for retries, failed builds and "could not".
- **Counting tool calls from a transcript** (the session's `subagents/` directory: `agent-*.jsonl`, with a `.meta.json`
  naming the task): every `tool_use` appears twice in the JSONL (a streamed row and a final row), so count distinct
  `tool_use` ids.
- **Every subagent starts at about 44k tokens of injected context.** A task that is too small is mostly overhead; do
  not split below a meaningful unit of work.
- **For an outlier, spawn a Sonnet auditor.** It reads the transcript by Grep and line ranges only (never whole:
  transcripts are 400-800 KB) and returns the causes ranked by tokens wasted, each with a fix, in under ~250 words. The
  main session never reads transcripts itself.
- **Fold each fix in before the next brief.** A repo fact (a command, a path, a pattern minimaxon refuses) goes into
  the skill that covers it (`write-self`, `convert-from-maxon`, `language-change`); a briefing lesson goes into the
  brief template or the pitfalls below.

## Brief pitfalls (from the first audit)

- Give exact line ranges for every plan or `docs/` section the task needs, or paste a short digest of what matters;
  never "read section X" alone.
- Name the specific maxon files that are reuse candidates, never "check maxon-bin", and cap exploration (how many
  files, which repos).
- State the working directory, the shell (PowerShell is primary; Bash is Git Bash) and that Go is at
  `C:\Program Files\Go\bin` if not on `PATH`, so agents do not repeat `cd` or rediscover.
- State the standard facts: the `maxon-bin/` modules (re-list with Glob before briefing), the gates (`.\check.ps1`, and
  `.\build.ps1` then `.\maxon-bin\.maxon\maxon.exe check maxon-bin`, which compiles `maxon-bin` without writing an executable and exits 0
  silently when clean), and that the Write tool creates missing directories.
- Ask agents to prefer Read with offset/limit and Grep over `cat`/`sed`/`grep` through the shell. An auto-mode reminder
  tells them otherwise; following it works but costs more output.

## Before a commit

From the repository root (Go is at `C:\Program Files\Go\bin` if not on `PATH`):

```powershell
.\check.ps1
```

It builds the compiler from the seed, regenerates, and runs
every suite (docs/COMPILER.md "Tests"); it must end with `all checks passed`. AGENTS.md's other rules still apply.

## Self compile time

The landing records how long the seed, C1 and C2 take to build `maxon-bin/`: `gate land` runs `.\gate.ps1 selftime`
after each push that changes `maxon-bin/` or `runtime/` and pushes the row of `docs/self-compile-times.md` itself (docs/COMPILER.md,
"Tests"). Do not run it after a task. Report the `Landed:` line's number with the task, and say so when it says `WATCH`: a
jump is looked into only for an algorithmic blow-up.

## Brief template

Copy, fill every field, keep it under ~40 lines. Paths, not contents; apply "Brief pitfalls" above.

```text
Goal: <one sentence>. Plan stage: <number and title in plan.md>; read only that section.
Files to change: <paths or globs>.
Read (by Grep and line ranges; the large ones are never read whole):
  - minimaxon: <paths>
  - maxon reference: <paths under C:\Users\Eric\Dev\maxon>
Decisions that apply: <the relevant ones, quoted short>. Do not re-argue them.
Skills to use: <language-change | write-self | convert-from-maxon | none>.
Rules: AGENTS.md applies (no workarounds, no silent unhandled cases, no magic values, comments say why). Converted
  files are regenerated, never hand-edited. Repetitive changes across many files: write a tool (a command of the compiler or of gate/) first.
Checks when done: .\check.ps1 (it ends with `all checks passed`). Do not commit.
Context: implement directly; do not spawn agents and do not use the run-stage skill. Read big files only by search
  and line ranges. Keep large intermediate output in <scratch path>, not in your reply.
Worktree: <path, changes left uncommitted; or "main tree" and the disjoint paths you own>.
Return: at most 8 lines: what changed (paths), check results, anything unverified or left undone. No file contents.
```

## Worktrees on this machine

The Agent tool's `isolation: "worktree"` is refused here (it creates `.claude/worktrees/agent-<id>` and then rejects
it over the drive letter's case). Make the worktree yourself and brief the agent with its path instead:

```powershell
git worktree add --detach .claude/worktrees/<task> HEAD
```

- The brief names the worktree's absolute path as the agent's tree, says every command starts with `cd` into it and
  every Read/Edit/Write path lies under it, and that the main tree must not be touched.
- An agent's PowerShell and Bash tools start in the main checkout every call, so `.\check.ps1` or `.\specs.ps1`
  written relative runs the main tree's script on the main tree (`specs.ps1` deletes `specs/*.md` first). The brief
  gives each script by its absolute path in the worktree (`pwsh -NoProfile -File <worktree>\check.ps1`).
- A feature task does not regenerate `specs/` in its worktree: parallel regenerations conflict over hundreds of
  files. It measures by converting into a scratch directory and running only the spec files its feature unskips
  (the user wants no full spec run until Phase 3); the main session runs `specs.ps1` after merging, which adds
  the new passes to `specs/passed.txt`.
- `git stash` is one stack shared by every worktree: an agent that stashes to build a "before" compiler can pop
  another agent's work. The brief says never to use it; a "before" measurement is taken first, on the unchanged
  tree, or from a copy of the tree in the scratch directory.
- `.claude/worktrees/` is in `.git/info/exclude`, so the main tree's `git status` and Grep do not see it.
- After merging: `git worktree remove --force .claude/worktrees/<task>` (`git worktree unlock` first for one the
  harness created).

## Parallel agents and the corpus

- Every checkout's `maxon corpus` writes `%TEMP%\minimaxon\<test>.exe`, so agents running the corpus at the same
  time can fail one test with "cannot write ...exe: Access is denied". Say so in each brief (rerun once before treating
  it as real) until the path is made per-process.
- Two parallel tasks must not both restructure the same logic. When one task moves code (a pass, a check) and another
  edits inside it, the second's brief names that code as off limits or the tasks run in sequence; a three-way apply
  only merges edits on different lines.
- In a Bash heredoc that feeds Python, write regex backslashes with care or use the Edit tool: `\d` and `\b` do not
  arrive as written.
- A task that renames shared declarations (generated AST field names, token names, a module's exported API) lands
  before tasks that write new code against those names start. Ports started on the old names each pay a rename
  merge afterwards.
- A patch that deletes a file the main tree has since modified fails `git apply --3way` as a whole: apply with
  `--exclude=<file>` for each such file, then `git rm` them.
