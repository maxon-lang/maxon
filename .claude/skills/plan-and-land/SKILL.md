---
name: plan-and-land
description: Plan a change, get the design approved, then carry it to a pushed commit — survey the sources and the spec surface with dispatched agents, choose the approach yourself, halt for the user's approval, then implement it and land it with `gate land` (the `land` skill). Use for a change whose APPROACH is not yet decided, or where the user wants to approve the design before any code is written. When the approach is already known, write it and use `/land` directly. Invoke as `/plan-and-land <the problem>`, or with the path to an existing plan file to resume one.
---

# Plan it, approve it, then land it

**One invocation = one approved design, carried to one pushed commit.** You plan; dispatched agents
read; `gate land` (the `land` skill) does the focused gate, the rebase and the push. This skill
adds what a landing lacks: **approach selection, an approval halt, and a way for an implementer to say
the design is wrong.**

> ## ⛔ YOU PLAN. YOU DO NOT READ THE CODEBASE.
>
> The reading is dispatched (§2). You read **reports** and write the **plan**. A coordinator
> who starts reading a third file to form a hypothesis has stopped coordinating. You reach §6 still
> owing the implementation and the `land` skill's **focused gate**: spend what is left on judgement, not greps.

| | | who |
|---|---|---|
| **0** | Orient — your branch on `origin/main`, clean, record `BASE` | **you** |
| **1** | State the problem and what would prove it | **you** |
| **2** | **SURVEY** — the sources and the spec surface | **2–3 agents** |
| **3** | **CHOOSE** — approach · blast radius · obligations · acceptance · staging | **you, never delegated** |
| **4** | Write the plan file | **you** |
| **5** | ⛔ **HALT** — present it and wait | **the user** |
| **6** | Implement each stage, red first, and land it with `gate land` | **you, with implementer agents** |
| **7** | Stamp `STATUS:` — next stage, or stop | **you** |

⭐ **§6 can send you back.** An agent may halt on a refuted design: a wrong FACT is amended and §6
resumes; a refuted APPROACH returns to §3, then to §5 for re-approval. That is the one loop here.

---

## 0. Orient — yours

`git status` is clean and `git fetch` shows nothing behind `origin/main`. Record
`BASE=$(git rev-parse HEAD)`.

⛔ **Do not build** (the one exception is §2's check of a claim that something is open): nothing in
planning reads the binary. **Given a plan-file path instead of a problem**, this is a RESUME: read it,
then go to the resume box in §4. If the ask is ambiguous **in a way that changes the approach**, ask now.

## 1. State the problem — yours, one paragraph

What is wrong or missing, and **what would prove it fixed**. For a bug, state the reproduction **as a
program**, never as something you ran.

> ⛔ **PLANNING RUNS NO SPEC TESTS AND NO PROBES** (bar §2's re-check of a stale-prone claim, which runs the
> claim's own reproduction). What the compiler does today is what §6's red run of the acceptance cases
> shows. A planning-phase run is a claim nobody can attribute and a red nobody watched.

## 2. Dispatch the surveys — in parallel

Two briefs; three when the change spans unrelated subsystems. ⚠ **Agents run in the background by
default — pass `run_in_background: false`**: the plan cannot be written without their answers.

**A — SOURCE** (`general-purpose`). FACTS, not a recommendation: which passes and files own the behaviour, with
`file:line`; the call sites; what each existing mechanism already does; which targets have an arm;
whether this lands in `runtime/`, `stdlib/` or plain compiler source, **and which of the obligations in
`maxon-bin/AGENTS.md` and the `write-self` skill that triggers**.

**B — SPEC SURFACE** (`general-purpose`): which `specs` files own this behaviour; every existing case that
touches it with file + line and **the verbatim text** of any that already pins it; what the neighbouring
cases look like; which cases a target, a host or a flag holds out of a run today and for what reason.
For a change to `stdlib/`: the saved Canra specs whose `covers:` line names a path it touches, and where none does, what
`maxon spec search` finds for the behaviour.

Both: read-only · write nothing into the checkout · run nothing · `file:line` for every claim. Each
writes its report as a file in the scratchpad and returns only its conclusion, in a few lines, and the path;
the plan cites the paths.

⚠ **An issue, residual or TODO saying something is open is a claim about the past, and nothing re-checks
it.** Before planning around one, build the compiler and run its own minimal reproduction; correct a stale
claim and do not plan a wave around it. Verify a dependency edge ("blocked on X") the same way. This is
the one exception to §0's no-build and §1's no-probes: it runs the claim's own reproduction, not a probe
of your own devising, and it is you or a dedicated agent that runs it, never the two survey agents.

A recorded blocker moves as neighbouring changes land: one more than a change old is a hypothesis. When the
claim is "X blocks Y", the settling check is to apply the candidate cure (delete the refusal, cherry-pick the
mechanism), rebuild and re-run Y's own reproduction: it shows what really stands behind the refusal.

**A survey confirms what the design rests on.** When the approach depends on a property of the code (a
digest covers what a caller reads, a handle is stable across an edit), name it in a brief as a claim to
confirm or disprove with `file:line`. A design approved on an unchecked property is found wrong in §6.

## 3. Choose the approach — yours, never delegated

Decide and write down: **the mechanism**, named — what it extends, what new vocabulary it needs (an IR
op, an `ErrorCode` case and its band, a tier entry); **the alternatives rejected**, one line each; **the
blast radius** — the file list, and for more than one implementer the **disjoint partition** (never two
agents in one checkout on overlapping files); **the obligations** inherited from `maxon-bin/AGENTS.md`
and the `write-self` skill; **the acceptance set** — file, case name, assertion, and **why it must be RED
today**; **the staging decision**.

- **A blocker you measured is the first blocker, never the count**: the rest are invisible until it clears.
  Size work by clearing blockers in a scratch tree until the shape is visible, before choosing a route.
- **Before scoping a mechanism as "build it", ask whether the compiler or runtime already computes it** and
  only lacks the door: read the runtime's headers and grep for the capability behind a missing surface.
- **A diagnostic that claims something about the author's intent (dead, unused, redundant) has its premise put
  to the user before it is built.** A green suite cannot show a lint is asking the wrong question, and the
  answer may be a language change.

> ⛔ **THE PLAN NAMES THE MECHANISM AND THE FILES. IT DOES NOT WRITE THE CODE.** A fenced code block that
> is not a quote of code existing today means the plan has overrun — delete it and name the mechanism in
> a sentence. Pseudocode and ordered edit lists hand the implementer a script to follow when the **red**
> is the acceptance.

## 4. Write the plan file

**The plan is a page on the repository's wiki, `Design-<slug>.md`** — public, readable by every
contributor and by the orchestrator on any machine, and outside the checkout: `gate land` wants a clean
tree, so an in-repo plan file would be either dirt or swept into the commit.
Work in a clone of the wiki in your scratchpad (`git clone https://github.com/maxon-lang/maxon.wiki.git`),
and commit and push every edit to the page at once — an unpushed page is invisible to everyone else.
Not deleted after landing; the `STATUS:` line is stamped instead. Nothing private goes on the page: no
session, machine or account name.

```text
# <the change in one line>          <- the line every brief carries
STATUS: AWAITING APPROVAL | APPROVED <date> | STAGE n/N LANDED <sha> | LANDED <sha> | ABANDONED - <why>
REV:    <n>                        <- bumped by a re-design; approval is against a REVISION
BASE:   <sha>, tree clean, <date>  <- the staleness anchor for the surveys
```

| § | Section | Feeds |
|---|---|---|
| 1 | The problem, as a program with actual-vs-expected | §5 |
| 2a | **SOURCE facts**, `file:line` per claim | every brief's diagnosis |
| 2b | **SPEC-SURFACE facts** — owning files, existing cases, neighbours | the acceptance set |
| 3 | The approach; the alternatives and why they lost | the approval; every brief |
| 4 | Blast radius — file list; disjoint partition if >1 implementer | each brief's exclusive file list |
| 5 | Obligations — cross-target arms · diagnostics in `maxon-bin/diag/codes.tsv` and `messages.tsv` · `runtime/` (and the seed, which compiles it) · generated files regenerated by `gate generate` · which `docs/` source owns the surface · for `stdlib/`, whether it belongs there and what its Canra spec owes (`maxon-bin/AGENTS.md`, "Working in this repository") | every brief |
| 6 | Acceptance — file, case, assertion, **why RED today** | §6's red run |
| 7 | Staging — `ONE landing` (default), or N stages with justification | §6 |
| 8 | Open questions — what approval is actually being asked for | §5 |
| 9 | **Amendments** — a dated line per amended fact; per re-design, what refuted the last approach | §5; a fresh session |

> ### RESUMING FROM A PLAN FILE
> `BASE` + §2a + §2b + §3 + §4 + §6 are the resume token. ⚠ **A resume re-checks `BASE` first**: run
> §6's staleness diff, and if `specs/` or any file in §4 moved, **re-survey narrowly on what moved** and
> amend §2a/§2b. Never blanket-trust a plan across a fetch.

## 5. ⛔ HALT — present it and wait

**In chat** — the file is the record, the halt is the conversation — in this order:

1. **The change, one line.** If N > 1 stages: **`<N> STAGES — <named condition>`** as the very first thing.
2. **The mechanism**, 2–4 sentences.
3. **Alternatives rejected**, one line each. *(This is what makes the approval mean something.)*
4. **Blast radius** — file count, notable files by name.
5. **The acceptance** — spec file + case names, one line on why each is red today.
6. **Obligations** — cross-target arms; a new error code and its band; a `runtime/` change; which `docs/` surface it owes.
7. **The plan-file path.**
8. **The question, explicitly:** approve as planned · change the approach · change the staging · change the acceptance.

Resume in the **same session** by default; a fresh session resumes off the plan file.

## 6. Implement it and land it — once per stage

**Run the staleness diff before you rely on the surveys.** Non-empty means re-survey narrowly on what
moved and amend §2b first; the failure mode of a stale survey is a **missing** case, and a missing case
reads green.

```bash
git diff --stat <BASE>..HEAD -- specs/
```

1. **Red first.** Write the acceptance cases of plan §6 (specs, module tests, corpus programs) and run
   them: each fails today, for the reason being fixed. A case that passes before the change proves
   nothing; replace it. A red that contradicts the approved approach is a halt (below).
2. **Write the code**, yourself or through `implementer` agents on disjoint file lists. Every brief
   carries: the change's one line; plan §2a and §3 as the diagnosis; its **exclusive file list** from §4;
   the obligations of §5 that fall in its files; the acceptance cases it must turn green and the narrow
   command that runs them; the stop rule (stop when those cases are green); and the design-flaw halt,
   quoted:

   > "You are implementing an APPROVED DESIGN, named in your brief. HALT AND REPORT — do not work around
   > it, do not substitute a design of your own, do not carry on and mention it at the end — the moment
   > you find something in the tree that makes that design UNABLE to produce the acceptance cases.
   > Report: the approved mechanism, the thing that refutes it with file:line, what you tried, and what
   > you believe the tree actually requires. Leave your edits in place and touch nothing outside your
   > file list. This is a REFUTATION, not a difficulty: 'bigger than the plan said', 'more files than my
   > list', 'a cleaner design occurred to me' and 'this wants a refactor first' are NOT it — for those,
   > carry on and say so in your report."

3. **The author of each piece writes its comments and its docs** with the code (`AGENTS.md`, "Comments"
   and "Documentation"). There is no separate pass for them.
4. **Read evidence, not reports.** Run the acceptance cases yourself and check exit codes; never grep
   for a success string.
5. **Land the stage** as the `land` skill says: one commit, `gate land`, its `Landed:` line. Of N stages only the last is a
   substantial landing: each before it lands with `gate land --earlier`, and the last with
   `gate land --completes=<the commits of the earlier stages>`, which gates the whole change. One review, before the last landing,
   over all the stages' changes, a soundness rule included; the earlier stages get none.

> ### ⛔ FROM HERE YOU ARE NO LONGER A PLANNER. YOU READ EXIT CODES, NOT REPORTS.
> §2–§4 were spent believing agent reports, which is right for facts and fatal for gates.

A multi-stage plan re-runs the staleness diff, and re-surveys what moved, before each next stage.

## 7. Close the plan

Stamp `STATUS:` — `LANDED <sha>`, `STAGE n/N LANDED <sha>`, or `ABANDONED — <reason>` — on the wiki page,
pushed at once, after every stage. ⛔ It is never a commit to the repository.

⛔ **Do not wait for CI** — not after the last stage, and not between stages: the next stage starts from
the pushed commit.

Unrelated defects found on the way are fixed **after the LAST stage** (never between stages) and before
the landing, in the change's own commit (`AGENTS.md`). A gap in the
converter is the exception: it is fixed when it is met (`maxon-bin/AGENTS.md`).

---

## The design-flaw halt — an agent can send the design back

The design is **approved before the implementing agent exists**, which creates a failure a plain landing
never meets: an implementer that discovers the approved design cannot work. Without a halt it grinds on
against a refuted design, or silently substitutes one the user never approved — and **the substitution
is invisible in the report.** ⇒ **the halt quoted in §6's brief.** It binds every dispatched agent.

> ⭐ **THE TEST IS REFUTATION, NOT DIFFICULTY: the approved mechanism CANNOT produce the acceptance
> cases**, and something in the tree — named, with `file:line` — is why. Cost, size and elegance are not
> on this list.
>
> ⛔ **NOT a design-flaw halt, and each will be offered as one:** it is bigger than the plan said · it
> touches more files than §4 listed · a cleaner design occurred to me · the plan did not mention X · this
> wants a refactor first · a pre-existing defect is in the way (fixed now if it blocks the acceptance,
> after the last stage in the same commit if it does not). Each of those is **carry on and say so in the report**.

| What the report refutes | Do | User? |
|---|---|---|
| a **FACT** in §2a/§2b | amend the plan file in place, re-brief the same agent | no |
| the **APPROACH** in §3 | re-design at §3 — re-survey first if it lands in unsurveyed code — bump `REV:`, return to the **§5 halt** | ⛔ **yes, re-approve** |
| neither (a defect, a difficulty) | it was not a halt; re-brief to carry on | no |

⛔ **A re-design is re-approved, not waved through**, and its §5 presentation leads with **what refuted
the first approach**. ⚠ Do not re-design *from the agent's proposal*: its report is a lead, not a
verdict. The agent names what the tree requires; **you** decide what to build.

⚠ **Mind the tree.** The agent halts mid-edit, so `git status` is dirty and `gate land` wants it clean.
Amending a fact keeps the work; a dead approach discards it — `git checkout -- <that agent's exclusive
file list>`, **never a blanket reset**, because another implementer may be live on disjoint files.

⭐ **A halt does not throw away the red.** Those cases were chosen to fail *for the reason being fixed*,
and a re-designed mechanism usually fixes the same reason — re-examine the set against the new approach;
do not rewrite it by reflex.

---

## Staging

> ## Staging is decided before the first line of code; a stage in progress is never split.
> From the moment a stage starts its unit is fixed: one change, finished, in one commit.

> ## ⭐ THE ONLY TEST: **stage N+1's code CANNOT BE WRITTEN until stage N's commit exists.**
> Not "easier", not "cleaner" — **cannot**. Only three things make it true, and a staging plan must NAME
> which and show the evidence: **the SEED WALL** (a declaration the pinned seed does not know is refused by
> it — a new seed is frozen and published by `tools/seed.ps1` (`tools/seed.sh`) through the coordinating session, never by hand) ·
> **a PRE-EXISTING RED you did not cause** (its fix is its own commit first — name it **stage 0**) ·
> **a USER RULING** that the halves are two deliverables.
> ⚠ Building the compiler through C1 and C2 is NOT on this list — `gate land` does it inside one landing, no commit between.
>
> ⛔ **NOT staging reasons, each already offered as one:** it turned out large · several passes · new IR
> ops · easier review · the first half is "independently useful" · a faster gate per stage ·
> **"land the refactor first, the feature after"**: an export without its consumer is a refactor nobody
> can judge.

⭐ **The default is ONE stage, and more than one is the user's call, not yours.**

---

## ⛔ HALT AND ASK

What the `land` skill sends to the coordinating session first still goes there. This skill adds three:

- **§5, always** — the approval halt.
- **A §6 red that invalidates the approved approach** — report the red, the contradiction and the
  options; do not re-plan silently.
- **A dispatched agent's design-flaw halt** — the only one that can arrive *after* approval.

⚠ **Not on that list:** "it turned out bigger than the plan said" (carry on) · "the plan was wrong about
a file" (amend §2a and carry on) · "this would be cleaner in two commits" (the staging box).

## Anti-patterns, each cheaper to name than to pay for

- **A plan with code in it.** The implementer follows the plan instead of the red.
- **An implementer that worked around the design instead of halting.** The user approved something else.
- **A design resting on a property nobody confirmed.** The survey could have disproved it for the price of a brief.
- **A survey re-run in §6.** Those facts were already bought; read them.
- **A stale survey trusted, not checked.** The failure is a missing case, and a missing case reads green.
- **A plan approved on a sentence.** If the user cannot see the mechanism, the file count and the
  acceptance, they approved nothing.
- **Staging as a schedule.** Two stages that could have been one is two gates for one change.
