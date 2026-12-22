# Ruling: a use of a constant that takes a value of its own copies the let; only a use at another type builds the literal again

For maxon-lang/maxon#839 (found while working it). Branch wip/839-consts (c3deb87c6) and origin/main (7603f547e).

## The ruling (to stand alone, for the `design` issue of constants of bare numbers)

**Decided.** A `let` bound to a literal of bare numbers (or a conditional of such literals) is a constant. A use of it that takes
a value **of the let's own type** (a closure's capture, a move into an element, field, payload, `consumes` argument or receiver,
`return`, another `let`, a branch) gets **the let's value as it is at that use**:

- it **moves** the let where no later use on any path reads the let, as for any other `let`;
- it **copies** the let (a deep copy, as `.clone()` makes) where a later use reads it, and always inside a closure that took
  it as a capture, since the closure keeps its capture for its next call.

Only a use that needs **another type** (an array, map or tuple of other integer types, a view parameter's array, a join with a
written type, a `try`'s fallback at the call's type) builds the literal again as that type. That rebuild runs only where every
number of the literal is known at compile time (`fitsShape`, `check/refits.maxon:155`), so it computes nothing and reads no variable.

In a closure that changes a constant it captured (`mutates captures`, and a change through the capture), the capture is no
constant: a use there that would build the literal again at another type is refused, with the fix "give `a` a written type,
`Numbers from [...]`" (**needs-approval**, piece 2).

**Reason.** The literal is the let's value only while nothing has computed, moved or changed anything it reads. A rebuild re-runs
the literal's expressions at the use: a call runs twice (l5), a `var` is read as it is by then (l5, h1), and a name inside the
literal is moved a second time (h2, l7: native segfault). A copy reads what the let holds, so it is right whatever the literal
computes, and it sees a closure's change (m1 gives 2 1). This is the copy main already makes when a module constant is consumed
(`settle`, `ir/lower_expr.maxon:79-83`, `copyValue` at `:1572`). Moving at the last use keeps every program main accepted at
main's cost (kB: `let k = [...]; return k` stays a move).

**Rules out.** Building a literal again for a use of the let's own type, anywhere; `holdsConstants` as a guard (no rebuild needs
it); a capture that rebuilds; a constant in a closure that changes it.

**Changes existing rulings.** SUBSET.md, "Array and map literals": "a closure's capture of it reads the `let` as it is" now holds
(main rebuilt instead). Replace the branch's sentence "a use that would move a constant ... builds the literal again" by the copy
rule above; keep the joins, the `otherwise` fallback, and the view-parameter sentences (those are uses at another type).

**Wiki page** (the constants design page, or `Design-` page for literals if none): the three cases (own type: move at last use,
else copy; capture: copy inside the closure; another type: rebuild, known numbers only), and the refusal in a changing closure
once approved. STATUS: piece 1 landed / pieces 2, 3 open.

## Why the class is one place

Structural cause: **`name.refit` is set without asking whether the literal can be evaluated again**. Two setters on main:
`carryConstant` (`check/refits.maxon:71-78`, called from `captureLocal`, `check/captures.maxon:73`) sets it unguarded; `refitConstant`
(`check/refits.maxon:133-147`) guards with `fitsShape` (`:137`). Lowering rebuilds any name with `refit != 0`
(`ir/lower_expr.maxon:665`); the ownership pass treats it as a fresh value and walks nothing inside (`check/ownership_expr.maxon:1431`).
The fix: a take of the let's own type is never a refit. One marker on the use node (`copies the constant`), read by the
ownership pass (a read, not a consume) and by `settle` (a consumed read of it copies, beside the datum case). `refit` stays for
other-type uses only, whose sole setter is guarded by `fitsShape`.

## The class on main, each checked (programs in (scratch)/planner and review-consts/; main binary (tree)/temp/466/maxon-land1)

| Shape | Hole on main | Program |
|---|---|---|
| capture of a literal computing from a call | yes: call runs twice (`called 3` x2) | review-consts/l5.maxon, l9.maxon (x3) |
| capture of a literal reading a `var` | yes: reads 4, right is 1 | l5.maxon (`b`), planner/h1.maxon |
| capture after what the literal reads was moved | yes: interp use-of-moved, native segfault | review-consts/l7.maxon |
| nested literal whose element is a computed literal | yes: 4 for 1 | planner/h1.maxon `[[n mod 5, 1], [2]]` |
| literal whose element is a name (`[a, [2, 1]]`) | yes: interp "move out of the slot ... moved out already"; native runs over a double owner | planner/h2.maxon |
| merge with a computed arm | yes: call runs twice | planner/h3.maxon |
| tuple | yes | planner/h4.maxon |
| closure in a closure | yes: x3 | planner/h5.maxon |
| `let` of a `let` (`let b = a`) | no: `letLiteral` needs a literal or a merge of literals (`check/refits.maxon:36-52`) | - |
| other-type use (argument, join) of a computed literal | no: `fitsShape` refuses, E3005 | planner/p1.maxon |
| `parallel` loop | no: its body reads the outer local in its own scopes (`useLocal` `own` path, `check/captures.maxon:8-11`); only closures enter a nested frame (`enterNested`, sole caller `check/closures.maxon:248`) | - |
| coroutine / async call | no capture: arguments are uses at their parameter's type (guarded refit) or plain moves | not compiled |
| parameter default | cannot name a local | not compiled |
| m5: other-type use in a closure that changes the capture | wrong value (3 3 77) | review-consts/m5.maxon (piece 2) |

**Release 0.6.0 has the hole:** `git show v0.6.0:maxon-bin/check/refits.maxon` lines 68-78 hold the same unguarded
`carryConstant`, called from `check/captures.maxon:67`; `letLiteral`/`bareLiteral` are unchanged since. (Source read, no
release binary run.)

## Pieces

### Piece 1: a capture copies the constant (lands alone, on origin/main, first)
- Goal: a closure's capture of a constant copies the let's value; no capture rebuilds.
- Area: `check/refits.maxon` (`carryConstant`), `check/captures.maxon` (`captureLocal`), the marker in `ast/` (a field on
  `NameInfo` beside `refit`, or a node set on `Typing`; `ast/cache_gen.maxon` if serialized), `check/ownership_expr.maxon`
  (`nameExprOwn`: the marked node is a read of the let, as `refit` is today), `ir/lower_expr.maxon` (`settle`: a consumed read of
  a marked node is `copyValue`). docs/SUBSET.md needs no change (it already says the capture reads the let as it is).
- Depends on: none.
- Decisions: copy always at the capture (piece 3 refines to move at last use). Inside the closure, uses keep main's rules
  (another type rebuilds through the guarded `refitConstant`). Merges are copied too (no `mergeCondSlot` read at the capture).
  Refuses nothing; accepts nothing new.
- Red before: l5 (one `called 3`, `1 4`), l7 (prints, no segfault), l9 (one call), h1 (1), h2 (no violation under interp,
  clean under --sanitize), h3, h4, h5 (one call each). A tests/run file holding them with expected output under interp, native and --sanitize.
- Review should try: a capture of each shape above in a `mutates captures` closure (owned copy, changed each call); a capture
  of a capture three levels deep; a capture of a merge whose condition is computed; an escaping closure (`returns Tally`)
  holding the copy after the let's function returned; a map literal capture; a capture inside a loop (one copy per closure).

### Piece 2: a closure that changes a captured constant has no constant (needs-approval)
- Goal: m5 is refused, not wrong.
- Area: `check/ownership_stmts.maxon` (`refuseChangedConstants`, after `run` in `runNested`), `check/ownership_expr.maxon`
  (`requireMutable` notes the changed capture, `nameExprOwn` notes the rebuilt name), `check/ownership.maxon` (the two fields).
- Depends on: piece 3 (same files).
- Decisions: refuse only names with `refit != 0` (another type) reading a capture the closure changes; a take of the own type
  copies (piece 3), never refused. Message as above; code E3005 (what the use gets for a value that is no constant), not E3900.
- Refuses programs that run right today (a closure that makes the other-type use before its change, called once). Counts with
  the branch's broader refusal, a superset: stdlib 0 (no `mutates captures`), tests 0 (28 files with `mutates captures`
  checked; the only hit is the branch's own new test), specs 0 (67 extracted blocks with `mutates captures`), maxon-bin 0 (the
  branch's compiler builds itself).
- If the maintainer declines: the alternative that refuses none is a converted copy (each element widened to the use's type;
  total, since the let's element type is the span of its literal numbers and `fitsShape` checked them all): new lowering
  for arrays, maps, tuples and nesting, a task of its own. Accepting wrong values is not an option.

### Piece 3: a take of a constant moves at its last use and copies otherwise (the branch's expansion, redone)
- Goal: a constant moved and then read again is accepted (no E3102), and a capture inside a closure can be given away (no E3900),
  with no copy where main moved.
- Area: `check/ownership_expr.maxon` (`consume`, `readRoot`, `copiesAtMove`), `check/captures.maxon`, `check/refits.maxon`
  (remove `holdsConstants`, `listHoldsConstants`, the move path of `buildAgain`), `check/args.maxon`, `check/match.maxon`,
  `check/expr.maxon` (`checkFallback`), `docs/SUBSET.md`, the branch's tests reworked.
- Depends on: piece 1.
- Decisions:
  - Last use is at hand by flow: `consume` records the moved expression in `OwnFact.movedAt`
    (`check/ownership_expr.maxon:303-304`, for the dests `copiesAtMove` lists, `:6-8`), and `readRoot`'s E3102 already offers
    "copy at the move" as its fix (`:69`, `movedCloneFix` `:174-177`). For a constant let, record the expression at every dest,
    and where `readRoot` meets the moved fact, mark that expression with piece 1's marker and go on without a refusal. Marks
    only remove moves, so the walk stays monotone; a move in a loop marks itself on the second walk of the body.
  - The capture joins the rule: it moves the let where no later use reads it, else copies (piece 1's "always" becomes this).
  - Inside a closure, a take of a carried capture copies (the closure keeps it), in place of main's E3900 and the branch's rebuild.
  - Keep from the branch: commit aeb7d3b2a's joins at a written type (`constantGiven` in `expectedGiven`, `checkFallback`) and
    its `E3005`/`E3059` fallback rule; commit faac0d261's view parameter built as its array (`coerceArg`); commit c3deb87c6's
    "a closure inside a closure that changes the capture changes it where it lies" (`changes` in `captureLocal`) and
    `carriedConstants` without its `holdsConstants` condition. Drop: `rebuildsConstant`, `holdsConstants`, the move uses of
    `buildAgain`, `noteBuiltCapture` for moves.
  - Is it worth it: yes, in this piece, not an issue of its own. Without it every `let k = [...]; return k` (kB) pays a copy
    where main moved; the copy elider does not turn a copy of a dying local into a move (`opt/copies.maxon:1-24`: lent copies
    and field copies only).
- Red before: the branch's tests for moves and captures given away (re-expected: values as the let holds them), m1 (2 1),
  m3/m6/m7 shapes that the copy makes legal, kA/kB/kC timed equal to main (kB 0.11 s, not 0.23 s).
- Model evidence (accepts programs main refuses with E3102 and E3900): the switch (auto-copy in `readRoot`, the closure-take
  copy) and its tests; a hand corpus of constants moved then read, in loops, branches and closures; one gadget for takes of a
  constant at 2,000 programs per oracle (interp, native --sanitize); a mutation gate per switch (drop the mark: E3102 returns;
  mark without copying: a use-after-move under interp); a verdict diff over the corpus programs holding a constant let.
- Review should try: a move in one branch and a read after the join; a move in a loop body of a let outside the loop; a move
  then a lend held (`let v = ...view of k`, `keep(k)`, read `v`); a constant moved into a coroutine's argument and read after;
  a capture moved out of a `mutates captures` closure, called three times; a merge let moved twice.

## What was read and taught
- Old compiler (`git show '385da0e54d^:specs/closure-capture.md'`, `specs/immutable-constants.md`): a managed local moves into
  a closure and a later read is E3102; a local `let` of a compile-time literal is immutable image data, and a use needing a
  mutable value is refused with the fix `.clone()`. It never rebuilt a literal. Maxon departs by copying implicitly, because
  SUBSET's ruling makes the constant act like its literal, which a written `.clone()` would contradict; it keeps the old
  compiler's move for a last use.
- Go: arrays are values; an assignment or a pass copies them, and a closure reads the variable, never re-runs its initializer.
  Maxon adopts the copy; it departs from Go's by-reference capture because a Maxon closure owns what it captures.
- Main's own precedent: a consumed module constant is copied (`settle`, `ir/lower_expr.maxon:79-83`).
- inspirations.md has no row for constants of bare numbers: their source is the old compiler ("maxon's merge of literals",
  SUBSET.md); add the row with Go's array value semantics.

## Assumed, not read
- That the ownership pass walks a loop body until its facts settle, so that a move in a loop meets its own moved fact (piece 3
  must show it with a test).
- That the lowering's drop of a `let` follows its slot, so that a move turned into a copy leaves the let dropped at its scope's
  end (piece 1 and 3 under --sanitize).
- How closure creation lowers a capture node (through `exprValue`/`settle` or its own path): piece 1's author puts the copy
  wherever that read is made.

Refused: a use that builds a constant's literal again at the constant's own type (a capture, a move), anywhere.
Refused: `holdsConstants` or any test of a literal's elements as a guard for a take; a take never evaluates the literal.
Refused: piece 1 moving the let at the capture (option 1a): it refuses l6, which runs right today.
Refused: in a closure that changes its captured constant, building the literal again at another type (piece 2, needs-approval).
Refused: keeping m5's wrong values (option 2c).
Refused: a copy where main moved (the branch's cost on kB); the last use moves.
