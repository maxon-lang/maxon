You do not care if a defect is pre-existing. Just debug and fix it. One found while a change is in
progress, and not related to it, is fixed in that change's own commit, with no landing of its own, and
named in the commit message and your report (the `land` skill).

A symptom with no mechanism (a one-off hang, a flake that will not reproduce) is the next thing to debug,
not a risk to record: never ship it described as "unexplained". A hang and a crash in the same subsystem
are one wild pointer until shown otherwise. A clean re-run bounds the probe, not the bug: ask what shape
of run would make it certain (a process's first spawn, the first lap).

A reproduction spawned through a different process chain from the failure can refute a correct hypothesis:
a shell or runtime may rewrite the environment for a child it recognises, so the parent is part of the
input. Insert the same intermediary before believing a green repro.

Do not use "cmd /c" to run commands

Do not use heredocs or here-strings (a hook refuses them): write the text with the file-writing tool and
pass the file (`git commit -F <path>`).

**Nothing an agent makes for itself goes in the workspace.** Logs, a file's backup before an edit, diffs,
commit messages and notes go in the scratchpad directory your system prompt names, which is outside the
repository; without one, in a directory of your own under the system temp directory. **The exception is
a compiler binary**, and a project staged for one: `stdlib/` is found by walking up from the executable,
so it must sit inside the tree. It goes under `temp/<task>/` — one directory per task, never a loose
file at the top of `temp/` — and that directory is deleted when the task is finished. A SessionStart
hook deletes any `temp/` entry untouched for three days.

There are no time constraints. Complexity doesn't matter. If you are fixing a defect then fix it properly. No workarounds.

**Maxon never avoids a breaking change.** A language that refuses to break cannot improve, and Maxon is
written with agents, which fix what a release breaks. Make the better design: keep no old spelling, no
compatibility shim, no deprecation period, and never reject a design because existing code would have to
change. Because Maxon's authors are agents, a compile error costs one round trip: prefer a deterministic
error that names the deficit and the fix over silently slower or degraded code. The error must be a
property of the program, not of a heuristic search, so the author's rewrite loop converges. A change that breaks what the latest
release shipped — Maxon source that release compiled now fails to compile or runs differently — owes its
entry under `## Unreleased` in `RELEASE_NOTES.md` — the change and its `Fix:` — in the same commit
(`docs/RELEASING.md`, "The release notes"). The latest release is the newest `## X.Y.Z` heading there.
A change to something added since that release owes none, even when it breaks code written against
`main`: no released program can meet it. A change to a command, flag, tool output or event stream is
not such an entry; it updates its `docs/` source.

**A syntax error gets the parser's generic error, never a dedicated diagnostic.** A word the grammar does
not accept in a position — a removed spelling, a capability word where none is allowed, a keyword out of
place — fails exactly as any stray word there would. Dedicated diagnostics are for rules about a program
the grammar accepts.

## Where the rules live

This file holds what binds EVERY tree in the repository. The compiler is a project inside it, with its
own build, gates and traps, and those rules load with it:

- **`maxon-bin/AGENTS.md`** — the compiler (`maxon-bin/`, written in Maxon and compiling itself) and every tree it
  builds and checks: `runtime/`, `stdlib/`, `specs/`, `tests/`, `tools/` and `examples/`.
  It says how to build it (`.\tools\gate.ps1 build`, `./tools/gate.sh build`: the fetched seed builds C1, C1 builds
  `maxon-bin/.maxon/maxon`), the gate (`.\tools\gate.ps1 check`, `./tools/gate.sh check`), landing (`gate land`), the seed (the `seed-*`
  pre-release `tools/scripts/seed-tag` pins, renewed by `tools/seed.ps1` or `tools/seed.sh`) and the targets. **Where it and this file differ, it wins
  for those trees**: its rules on comments, `match` arms, tests and landing replace the ones below there.
- **the compiler's skills** — `land` (the gate and `gate land`), `write-self` (writing `maxon-bin/` and `runtime/`),
  `language-change` (a keyword, syntax, rule or diagnostic), `convert-from-maxon` (bringing code and tests of the old
  compiler, from git history, through `tools/convert/`) and `run-stage`.
- **the skills** — each named skill is `.claude/skills/<name>/SKILL.md`. An agent that cannot invoke a
  skill reads that file and follows it.

⇒ **Touching the compiler means those rules apply whether or not they are in front of you.** If you are
about to build, gate or measure it and have not read `maxon-bin/AGENTS.md` this session, read it first.

## Documentation

**A user-visible change updates its documentation in the same commit.** User-visible means a command, flag or
help text; a diagnostic; syntax or semantics; a `public` stdlib API; a runtime environment variable; target
support; LSP, VS Code or MCP behaviour.

- **The author of the change does this**, with the change, before the commit.
- **A new row of `maxon-bin/diag/codes.tsv` carries its description**, written for a user who hit the
  diagnostic: what was refused and what makes it legal. `gate generate` fails on a code without one.
- **Edit the SOURCE, never the site.** `website/MAINTAINING.md`'s "what changed → which source" map names the
  `docs/*.md` file that owns each surface; the error codes' page comes from `maxon-bin/diag/codes.tsv` and `messages.tsv`.
- **Then regenerate the site:** `./tools/gate.sh site` (`.\tools\gate.ps1 site`). The reference pages are generated from
  those sources and `website.yml` fails on drift, so a hand edit to a generated page is overwritten.
- **Grep the docs for what changed:** a statement the change made false is found that way. The doc-coverage checks
  live in `tests/servers/cli/cli-reference-*`, `tests/servers/mcp/reference-documents-*` and
  `maxon-bin/driver/stdlibreference.maxtest`.

## Code Quality

Apply these standards when writing or reviewing any code:

- **Fix the class, not the instance.** Before fixing a defect, ask where else the same decision is made,
  and whether one place should make it so that no caller can get it wrong. If one place should, fix it
  there (one predicate, one constructor, one table) and route every caller through it. A per-site patch
  that leaves the sibling sites to fail the same way is not a fix.
- **Eliminate duplicated code** — refactor shared logic into helper methods. This includes
  pre-existing duplication.
- **No silent unhandled cases** — `match`/`if` chains that don't cover all cases must throw on the
  unhandled path, not return a default value. A `match` over a closed set names every member with no default
  arm, so a new member fails the build where it is not handled yet.
- **No silent `else` fallthrough** — if an `else` branch should never be reached, throw an error.
- **`try/otherwise` that should never fail** must use `otherwise panic("reason")`.
- **No skipped work** — look for comments implying something was skipped, deferred, or not fully
  implemented, and address them.
- **No dropped tests** — the tests are how the rewritten compiler is known to work. A test, a spec case or
  an assertion is never deleted, skipped, parked as manual or weakened because it fails, is slow, or
  cannot be made deterministic. A case whose timing the test cannot control is a design problem: give
  the test a way to hold the program at that point. A case goes only when what it pins no longer exists
  in the compiler, and the commit message names it and says why.
- **typealias names describe purpose**, not type — e.g. `BytePos` not `Offset`.
- **Typed ranges should be as specific as possible** — e.g. `int(0 to 100)` instead of
  `int(0 to u64.max)`. Use the narrowest range correct for the domain. Wide ranges are fine when there
  is no clear limit.
- **Fix all IDE-reported problems and compiler warnings.**
- **Cross-target consistency** — any change to target-specific code (e.g. x64) must have an equivalent
  change in all other targets (e.g. arm64) where applicable.
- **Consolidate redundant match arms** — collapse multiple cases with the same result into one.
- **No thin wrapper functions** — remove functions that do nothing but delegate to one other call.
- **No sentinel return values** — a result is a sentinel when it stands for none, failed, or not found
  and some caller acts on that by comparing it with `""`, `-1`, or similar. A function that can find nothing,
  or fail, throws a named error, which the caller takes with `try … otherwise …`; a value that may be absent
  where it is stored (a field, an element, a parameter) is a union declared beside its owner whose cases name
  its states; a result is a named union only when each outcome is a state worth naming and none is a failure
  (`LineOrEnd.ended`, `ProcessWait.stillRunning`), never a union generic in its one payload (but for
  `ForeignMaybeNull`, where C gives null). To ask only whether a pure lookup would find something, call a
  `bool` predicate (`contains`, `has…`), never the lookup. Not sentinels: text every caller only concatenates
  or prints (an empty report, a hint suffix, an empty executable suffix), a three-way compare's `-1`, the
  empty text of the token past the last one, the anonymous identity (`UnnamedTypeId`), and real domain
  values.
- **Blank lines for readability** — around control flow statements and between logical sections.
- **No magic values** — replace bare literal constants with named `static` constants that describe
  their meaning. Group a related set into a `static enum` rather than scattering them.

### Comments — few, written by the author of the change

**The agent that writes the code writes its comments**, once the code has its final shape and before the
commit. There is no separate pass and no separate agent for them. Most declarations end with no comment.
The rules below bind every comment anyone writes or touches:

- **A comment earns its place in one of four ways:** an ordering (X must run before Y, and what silently
  breaks otherwise); an invariant that holds outside this function and that its signature cannot state; a
  gate that will fail (wording or output pinned by a named spec or pin); a deliberate asymmetry that
  invites a wrong "fix". Anything else is left out.

- **Minimal and concise.** The default is **no comment**. Write one only where the code cannot carry
  the point by itself, and then in as few words as it takes. A comment per line, a banner over every
  section, and a restated signature above a function are all noise — and noise is unverified prose
  that rots while the code keeps working.
- **"Why", never "how".** The code is the "how". Comment what the reader cannot recover from it: the
  constraint, the invariant, the reason this order/bound/branch is correct, the cost that motivated an
  unobvious shape.
- ⛔ **NO HISTORY. Describe the CURRENT state only.** No "used to", "previously", "changed from",
  "renamed", "now that we…", "this was a workaround for…", no dated narration of an edit, no reference
  to a former name. **Git holds the history; a comment holds the present.** The reason a guard exists
  is a *why* and belongs — but state the constraint that still binds ("callers may hand this an
  unsorted list"), never the edit that introduced it. *(Documentation follows the same rule: it states what
  the software does — not what it used to do, and not what it doesn't do. Commit messages, `docs/optimization-log.md` and a
  release's release notes entry are where a measurement, an incident and a correction get recorded.)*
- **No exact counts, file paths or line numbers.** A comment must survive a count moving from 103 to
  104 and a file being renamed. A size that matters is approximate (`~100`); a figure or a place is
  spelled exactly only when it is itself the constraint, and a place then by its shortest stable name
  (a spec's name, a type, a function), never a path or a line.
- **Edit an existing comment only when its CONTENT must change** — a fact made false, history, a fact
  that does not belong. Rewrite the sentences that carry it, or delete them. Formatting alone (bold,
  capitals, wrap width, wording) is never a reason to touch a comment whose content is right.

