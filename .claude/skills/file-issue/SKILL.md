---
name: file-issue
description: File a defect or planned work on maxon-lang/maxon, from a worker's FOUND or your own finding. Checks for an existing issue that already records it, decides whether it is one instance of a class another issue owns, chooses its priority (P0-P3), then files it with `.claude/roadmap/file.mjs`. Also the procedure for an issue found on the Roadmap without a priority. Invoke as `/file-issue <the report, or an issue number>`.
---

# File an issue

A filing is four judgments, then one command. Do them in order: a duplicate filed with a priority still
costs a worker a task.

## 0. Does it join the task that found it?

A finding from a worker's task, or a follow-up the planner names for it, is not filed when the worker
holding the task is the right one to do it now. It joins the task when all of these hold:
- it is the same class or mechanism as the task's own change, or sits in code the task is already
  rewriting, so a second worker would have to learn again what this one knows;
- no other open task's change is already fixing it;
- the task still lands as one coherent commit, and its landing is not held up for long: a P0, or a task
  other work waits on, takes nothing that delays it.

Then widen the task instead (the orchestrator's `FOUND` row): no new issue. A finding with its own
mechanism, one another task's change is already fixing, or large enough to be planned by itself, is filed.

## 1. Is it already recorded?

Search open issues, and closed ones from the last few weeks, for its subject, not its wording:
- the function, pass or file it names (`gh issue list -R maxon-lang/maxon --search "<name> in:body" --state all`);
- the diagnostic code;
- the symptom in plain words ("leak", "panic", "exit 101", "wrong value").

The same defect seen again, even from another program, is a **sighting**: add it to the existing issue
as a comment (the new repro, and where it was seen), and reply with that issue's number. A closed issue
that the new report shows is not fixed is reopened, with the report as its comment. Only a defect with
its own mechanism gets a new issue.

## 2. Does it belong to a class?

Ask whether an open issue already owns the decision this defect gets wrong. That means one predicate, one
table or one rule that several sites make, such as #18 (layer and origin decided by name) or #45
(consequential refusals).
- If one does, file the new issue as an instance and say so in its body ("an instance of #<n>'s class;
  plan it with #<n>"), and give it that issue's priority.
- If the report shows a new class (the same mistake at several sites, with no owner), say that in the
  body. The `planner` reviews it before anything is assigned.

## 3. Choose its priority

Every open issue on the Maxon Roadmap carries one `Priority`. Work is taken from the highest level
first, so the priority decides what the fleet does next. The tools refuse an issue without one
(`file.mjs`, `status.mjs`).

### The four levels

The maintainer's ruling (2026-12-16): **P0 is bugs, P1 is parity, everything else is P2 or P3.** Parity
is the release gate: the `v0.7.0` milestone is cut once the compiler reaches parity with the old one (#445).

| Level | Meaning | Ask |
|---|---|---|
| **P0** bugs | every defect in what the compiler, runtime, library or tools do: a red CI lane; a crash, panic, hang or flake; wrong output; a soundness hole; a wrong refusal or false diagnostic; a leak; a tool that fails or leaves state behind. It carries the `bug` label, and only a defect carries `bug`. | Does it do something wrong today? |
| **P1** parity | work that brings the compiler to parity with the old one (#445): a `returns-later` feature, an old corpus (#421), an old command or option, or the skipped-spec survey (#451). It carries `returns-later` (or is #445 or #421) and joins the `v0.7.0` milestone. | Did the old compiler have it, and does this one lack it? |
| **P2** normal | a design or enhancement that is neither: a redesign, a new feature, a misleading diagnostic's wording, a latent hazard no program hits yet, a gap in test coverage | Would a user or the fleet miss it soon? |
| **P3** later | cleanup; duplication; docs drift; tooling; performance work | Would the language behave the same if it waited? |

### Deciding

1. **A defect is P0, whatever else it is.** A defect in a parity feature is P0, not P1.
2. **Not a defect, so not `bug`:** cleanup, duplication, a sentinel or other hazard no program hits, a
   missing test, docs drift and performance work carry `enhancement` (and `performance` where it fits),
   never `bug`.
3. **Unverified suspicions:** a suspected soundness hole, leak or miscompile is P0 until its repro confirms
   or refutes it, because the repro is the first step.
4. **Design issues** take the priority of their remaining implementation work, not of the design.
5. **Performance** is P3, unless a ladder bends (superlinear compile time or memory), which is a defect and P0.
6. **Instances of a class:** an issue that is one instance of a decision another issue centralises takes that issue's priority, and is planned with it.

### Worked examples

- A red Windows lane where a fault escapes the handler: **P0**.
- The compiler panics on a generic alias inside a generic type: **P0**.
- A wrong refusal of `BidirectionalIterator with Int`: **P0**.
- A struct with 65,536 fields takes ~100 s against ~1 s for its neighbours: **P0** (superlinear).
- WebAssembly output, which the old compiler had: **P1** (`returns-later`).
- An old corpus slice: **P1** (#421).
- Removing `Option` from the language: **P2** (a redesign).
- E3005 naming a type by an unrelated library alias: **P2** (wording).
- Short-string hashing at 1.6x Go, with no regression: **P3** (performance).
- Six hand-written copies of one error string: **P3** (duplication).

### When to ask

Send it to the `planner` when whether it is a defect, or whether the old compiler had it, is unclear and
the answer changes what runs next.

## 4. File it

Write the body in a file in your scratchpad, using the `land` skill's "Recording" fields (Where, Seen,
Repro, Expected), plus the class line from step 2 when it applies. Keep fleet details out: no session,
machine, account or usage figure. Then:

```
node .claude/roadmap/file.mjs --title "<the defect, stated as the wrong behaviour>" --body-file <path> --label bug --label accepted [--label compiler|runtime|…] --priority P<k>
```

An accepted bug or design goes on the Roadmap with its priority, and any other issue lands on the
Backlog. **An issue the fleet's own work found belongs on the Roadmap whatever its kind:** file it with
`--label accepted`, then `node .claude/roadmap/status.mjs <n> Ready P<k>`. The Backlog is for an idea
from outside that work. A hook refuses a raw `gh issue create` on this repository, so this is the only way to file.
Reply to the reporter with the number, and do not assign the issue to it mid-task.

**An issue already on the Roadmap without a priority** (wake step 5) skips steps 1 and 4: do step 2,
choose its priority in step 3, and set it with `node .claude/roadmap/status.mjs <n> <its status> <P>`.
