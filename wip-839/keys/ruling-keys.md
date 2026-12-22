# Ruling (maxon-lang/maxon#839): keys through lends, and four places where SUBSET.md and the checker disagree

Read: AGENTS.md, maxon-bin/AGENTS.md; docs/SUBSET.md "Tables" (1731-1840), "Borrowing values" (744-830), "Exclusivity"
(912-930), "What the coroutine takes of its caller" (3010-3035); maxon-bin/check/keyowners.maxon (whole);
check/paths.maxon (lenders, standsForBorrows, placeBases); check/ownership_stmts.maxon (requireLentByParameters);
check/ownership.maxon and ownership_expr.maxon (CallAccess, requireExclusive); check/ownership_async.maxon (whole);
check/changes.maxon and ranges_expr.maxon (rangeChangedKeeping, addTablesWithin); ast/types.maxon (lendsByAddress,
isProjectionCall, isPlainRecord); ast/builtins_functions.tsv (the `lends` fact); maxon-bin/fuzz/lends.maxon (settle,
keyStoredCase, lendOverlapCase, lendAsync*); commits 5062b4fc and 9fa31a5f0; tests named below; Go's
cmd/compile/internal/ssa/prove.go; the old compiler's tree (385da0e54d^), which has no keyed tables. No `design` issue and
no wiki `Design-*` page covers table owners (searched: design-labelled issues, the wiki's Design pages), so SUBSET.md
"Tables" and commit 5062b4fc are the record.

The built compiler (maxon-bin/.maxon/maxon, 09:12) predates 9fa31a5f0's checker changes: it still refuses
tests/run/a-key-stored-through-what-a-mutates-self-method-lends-is-one-of-its-table-s.maxon. Every hole below is an
acceptance, which that commit only widened, so the holes stand on main. Probes are in
(scratch)/r839/ (pre.txt, pre2.txt, mains*.txt, run.sh).

---------------------------------------------------------------------------------------------------------------------------

## Question 1: a key reaches an owner through a lend that hides the owner

### The structural cause

Three rules of owners walk up from a part to the owner of its key: a store proves its keys (rule 2,
`rangeCheckStore` keyowners.maxon:620 and `rangeCheckGiven` :841, through `KeyHolders` :643), the owner's table is
replaced only whole (rule 4, the same walk, `isTable`/`keysElsewhere` :686-696), and a read knows its keys (rule 3,
`ownerKeyTable` :311). All three step from a part to what holds it in one function, `holderOf` (:212). Its step through
a call that lends (`lendsByAddress`, :244) goes straight to the receiver and assumes that no owner lies between the
lent place and the receiver. A method's body can put one there: `Wrap.keys()` lends `self.owner.kids`, inside the owner
`Wrap.owner`. Its step through a requirement or an interface value (`callBound`/`callValue`, :236) returns
`Holder.none`, which the walk reads as "this part lies in no owner". Both are the same missing fact: **the walk has no
notion of a step whose path it cannot see.** Stores, replacements and reads each go wrong at that step, by every door
that reaches the walk.

### The class, probed under `maxon interp` (hole = accepted, and the interpreter reports "proven access out of range")

| Way a key-typed value reaches a place inside an owner | Verdict |
|---|---|
| push through a holder's lend `w.keys().push(n)` (adv4_keysCast), field through it `w.at().to = n` (adv4_atCast) | hole |
| the same lend given to a `mutates` parameter `addTo(w.keys(), k: n)` (mutarg) | hole |
| given to an async call's `mutates` parameter (asyncm) | hole |
| inside a closure `run(function() gives push1(w.keysX(), k: n))` (closure) | hole |
| `for mutates x in w.keys()` (formut) | hole |
| `exchange(w.keys(), value: fresh)` (exch), `try w.keys().set(0, value: n)` (setthru) | hole |
| a method added by an extension (extstore) | hole (same step) |
| through a bound: `s.lent().push(key)` in a generic function (boundstore) | hole |
| through an interface value, read back by the owner's own method (ifaceval2) | hole |
| an owner's table replaced through a holder's lend: `fresh(w.table())` (tableExch) | hole (rule 4) |
| a key read through a lend of an owner that holds an inner owner of the same key: `o.nodes.get(try o.lent().get(0) ...)` (nestedread), and a store into that lend (nestedL) | hole (rule 3, the wrong owner's table) |
| another module's lending method | the same `lendsByAddress` step: a hole by construction (not probed) |
| a lend of the owner itself `w.own().kids.push(k)`, `b.lent().kids.push(k)` on `Box with Owner` (viaown, boxowner) | refused: the owner is found at the call before the hidden step |
| a capture of the owner, an array of owners, a tuple part, a direct `mutates` argument (closureDirect, arrOfOwners, tupleLend) | refused, correctly |
| a let bound to a lend `let ks = w.keys(); ks.push(n)` | E2013: a let bound to a lend is never changed |
| a lend of another parameter by a `mutates self` method | E3926: a place lent to be changed lies in `self` |
| an iterator's `current`, a lent tuple, a match payload | read-only lends, so no store. Their reads go through `ownerKeyTable`, which the same step fixes |

### Ruling

**A step of the owner walk through a call whose path to the lent place the analysis does not read is a hidden step.**
At a hidden step, an owner that may hold the lent place is one the analysis cannot see. A hidden step is:

1. a call through a requirement, on a value of a type parameter or of an interface (`callBound`, `callValue`). It hides
   every key type.
2. a call of a method that is no built-in and lends a place (a `returns borrowed` method, `lendsByAddress` or not). It
   hides the key type K where the receiver's type R holds a record that owns a table of K, strictly inside R and at any
   depth (fields, elements, payloads, type arguments, passing into owners of any key), and that record has a place of
   the lent result's type. It also hides K where R holds a type parameter. A built-in that lends (a row with the
   `lends` fact) hides nothing: its place is the element itself.

One predicate, `hidesOwner(receiverType, lentType, K)`, decides this. Like `keyMentions`, it keeps its answers in
`Ranges`. `holderOf` reports the hidden step instead of `Holder.none` or a plain `Holder.at(receiver)`. It is the only
place where the analysis steps through a lend. All three walks then act on it:

- **Stores (rule 2, every door: an assignment, a built-in store, `exchange`, `for mutates`, a `mutates` or async
  `mutates` argument, a closure).** `KeyHolders` reaches a hidden step for a key K that the part holds and no nearer
  owner has claimed. It yields K with an unseen owner, whose table is none. The existing proof then refuses any value
  that holds a key of K (E3057), because no key is proven of an unnamed table. It accepts a value that holds none:
  `Option.none`, an empty array, a key-less record. A function given the part is refused unless it stores no keys
  (`storesNoKeys`), as for any owner. The zeros of `resize` are refused as they are now.
- **Replacements (rule 4).** A part reached through a hidden step for K that is a table of K, or holds one, is not given
  to an assignment or a call that may replace it. The exception is the case where the hidden owner is known to hold no
  key of K elsewhere: every record that owns K inside R has no other field that holds K (`keysElsewhere` over each).
  For a requirement or an interface value, that is never known.
- **Reads (rule 3).** `ownerKeyTable` stops at a hidden step for K and knows nothing. A key read there is converted with
  `try t.check(k)`.

The new E3057 message names the lend, names what it may hide (an owner of K inside R, or a place a requirement lends),
and names the fix. To store through the owner by name: `w.owner.kids.push(k)`. To store in a method of the holder:
`function addKid(mutates self, k NodeKey)`, whose key parameter is tied to the one table of its key under `self`, so
every call proves it (probe fixTied runs, and fixTiedBad is E3976). Through a requirement, the requirement stores and
the owner meets it with `try self.nodes.check(k)` (probe fixReq).

**Reason.** SUBSET.md already says that "an assignment to a part of an owner at any depth ... proves each key", and that
a call the analysis "cannot name ... counts as storing". The checker skipped exactly the steps where it could not see
the owner. A key is the one value whose proof Maxon trusts later, so a key may never get in where no proof ran: a
compile error over a memory bug.

**Rules out.** (a) Trusting an unknown holder, today's behaviour. (b) Refusing at the lender or the conformance (option
(b) of the brief): it would refuse declarations that are never used to store, and it misses another module's methods
and later callers. (c) Following the lend's body to the exact owner, for now. That needs a new per-method fact, the path
from `self` that each return names. The fact would be inferred with `check.lendsInSelf`/`decideLenders`, carried across
modules in the typing and cached. It is a feature, not a fix. Recommended as an issue of its own: "A method that lends
one field path of its receiver is followed by the owner walk". It would accept again R1 and R4 below where the path is
one field chain.

**Extends** SUBSET.md "Tables" (rules 2-4) and commit 5062b4fc, which judged the stored value by the part's type but
never asked whether the walk could see the owner.

### Is it the written rule, or a refusal of programs that are right today?

Plainly, **both, so `needs-approval`.** It closes holes the written rule already forbids, and it also refuses some
programs that are right today because the checker cannot see the owner. No check at the store can save them: a
`try t.check(k)` needs a table to name, and at a hidden step there is none. The shapes refused that may be right:

- **R1**: a key-holding value stored, by any door, through a non-built-in lend whose receiver holds an inner owner of
  the key with a place of the lent type. Example: `w.keys().push(k)` with `k` from `w.owner.nodes.push`. Today it is
  accepted (probes wrapok, wrapcheck) because no proof runs at all.
- **R2**: the same through a requirement or an interface value, in generic or interface code
  (`s.lent().push(k)`, `v.lentKids().push(k)`).
- **R3**: a table of K reached through a hidden step, given to be replaced or assigned, where an inner owner of K holds
  keys elsewhere or the step is a requirement or interface value.
- **R4**: a key read through such a lend, for example `o.nodes.get(try o.lentMine().get(0) ...)` where `Outer` also
  holds an inner owner of the same key. It loses its proof and needs `try o.nodes.check(k)`.

Counts, from a search of every file that names a table type (one in stdlib, 12 in maxon-bin, 77 in tests, one in
specs): the shapes refused are in the table below. maxon-bin and stdlib own no keyed table: the matches are the
compiler's intrinsic names and `MapTable`. Every key store through a lend in tests is on an owner that holds no inner
owner. They are the two `Tree` tests, tests/run/a-key-stored-through-what-a-mutates-self-method-lends-is-one-of-its-table-s.maxon
and tests/errors/a-key-stored-through-what-a-mutates-self-method-lends-is-proven.maxon, and they keep their verdicts. The
three nested-owner tests found (Tree in Forest; Wrap in Tree) store only `Count` values and tables through lends:
tests/errors/a-key-is-not-the-table-s-after-a-lent-place-replaces-it.maxon and
tests/run/a-change-through-what-a-call-lends-keeps-what-it-cannot-change.maxon. Their lines are already E3057 or store no
key, so codes and lines are expected to stay; the author confirms it with the gate.

| Shape | stdlib/ | tests/ | specs/ | maxon-bin/ |
|---|---|---|---|---|
| R1 | 0 | 0 | 0 | 0 |
| R2 | 0 | 0 | 0 | 0 |
| R3 | 0 | 0 | 0 | 0 |
| R4 | 0 | 0 | 0 | 0 |

The fuzz lane (maxon-bin/fuzz/lends.maxon) draws none of them today: `keyStoredCase` stores only into the owner itself.
`lendProven` replaces a `Nodes` through racks, but its shelf holds no keys elsewhere, so the exception above keeps its
verdict.

Recommendation to the maintainer: approve. It is the written rule applied where the walk was blind, it has no corpus
cost, and the fix the message names is one line. The release note says that a key stored, a table replaced or a key
read through a lend that may hide the owner of its key is E3057 where it was accepted.

### What SUBSET.md "Tables" must now say (in the bullets at 1788-1812)

Add a bullet after "A read knows its keys":

> **A lend may hide the owner.** A call through a requirement, on a value of a type parameter or an interface, hides
> every owner. A method that lends a place, and is no built-in, hides the owners of a key K that its receiver's type
> holds inside it (or a type parameter that may be one), where one of them has a place of the lent type: the method's
> body says which place it lends, and the analysis does not read it. Through such a call a store of a value that holds
> a key of K is refused (`E3057`), whatever the key, and so is a replacement of a table of K where such an owner holds
> keys of it elsewhere. A key of K read through it is not known to be any table's. Store the key through the owner by
> name (`w.owner.kids.push(k)`), in a method of the holder whose key parameter is tied to the table, or through a
> requirement that the owner meets with `try self.t.check(k)`.

Amend "A read knows its keys": in "a method that lends a place in its receiver", add "and hides no owner of its key
(below)".

Design record: a new `design` issue, "Table owners: a lend that may hide the owner of a key", holding this ruling. No
wiki page exists to amend.

Refused: a key-holding value stored through a non-built-in lend whose receiver's type holds, strictly inside, an owner of the key with a place of the lent type (R1).
Refused: a key-holding value stored through a requirement's lend on a type-parameter or interface value (R2).
Refused: a table of a key replaced through a hidden lend where an inner owner holds keys of it elsewhere, or through a requirement's or an interface value's lend (R3).
Refused: no store; a key read through a hidden lend is no longer known to be a table's (R4, E3057 at the access).

---------------------------------------------------------------------------------------------------------------------------

## Question 2: a scalar lent from a view (viewscalar.maxon)

**Which is right: SUBSET.md.** The checker is wrong, and so is the fuzz generator's exclusion (lends.maxon:195, "SUBSET.md
does not say whether a scalar's place in a view is a place").

Cause, as read. `lenders` (check/paths.maxon:357-377) counts every `let` argument of a borrowed call as a lender, and
the index argument is one of them. A view's `get` (builtins_functions.tsv:201-206) lends by no address, so it misses the
`inSelf` branch (:362). With a managed result, `mayLend` (:380) drops the scalar index; with a scalar result it keeps
it. `requireLenderLent` (ownership_stmts.maxon:957) then judges the literal `1` as "a value made here" (E3926 at
viewscalar.maxon:13:28, the column of the `1`). The same cause gives a wrong E3186 in a plain caller.
`bump(i, x: try v.get(i) ...)` is refused ("'i' and 'i' overlap"), while the same call on the array is accepted (probes
q2b, q2c). The single point is the built-in table: "`lends`: the method gives a place in its receiver"
(builtins_functions.tsv:44).

**Ruling.** A built-in that lends (a row with `lends`) lends from its receiver alone. `lenders` takes it as it takes a
place that lies in `self`, so no argument of a built-in's lend is ever a lender. A scalar lent from a view is then
judged by the view. Like a managed one, it lies in what the view borrows, which must be a place the caller lent. It is
read as a value, so it holds nothing after the read.

SUBSET.md ("A function can return a borrowed place", 757-760) says: "...and a place lent from a view, of any element type,
lies in what the view borrows, which must then be such a place; a built-in's lend lies in its receiver alone, so its
index lends nothing". The generator drops its exclusion, and `lendRead` draws a scalar word through `LentPlace.view`.

Refused: nothing new; viewscalar.maxon and `bump(i, x: try v.get(i) otherwise 0)` are accepted.

---------------------------------------------------------------------------------------------------------------------------

## Question 3: a scalar lend beside a scalar of its receiver (scalarbeside.maxon)

**Which is right: the checker. The document is incomplete.**

Cause, as read. `CallAccess.copiedOutOf` (check/ownership.maxon:753-758) lets a scalar `let` read go beside a `mutates`
argument only when that argument is not itself a scalar. A method that lends a scalar to be changed may lend any scalar
place of its receiver of its type (writableAs, SUBSET.md:809), and which one is in its body. So `s.beside` may be the
very place `s.lent()` gives, which is `raise(n, by: n)`, refused "as maxon decides". An array lend cannot be a scalar,
so a scalar beside it is copied. The checker also refuses a scalar of another type beside it (probe q3:
`both(s.lent(), y: s.other)` with `other as Count`). That is conservative, but deterministic, and its message names the
fix (`.clone()`).

**Ruling.** Keep the checker. SUBSET.md "Exclusivity" (after 922) adds: "A scalar that a method lends to be changed stands
for every scalar place of its receiver, since which one it is lies in the method's body. A scalar read out of the same
receiver beside it is refused as its own place is (`E3186`); pass a copy (`.clone()`) or a local." Refining this by
type would accept `y: s.other`. It is not worth a rule now, and is not recommended.

The generator's comment at lends.maxon:933-935 goes. `lendOverlap` draws a scalar beside a scalar lend of the same
receiver, ruled E3186, not breaking.

Refused: (unchanged) a scalar read out of a receiver beside a scalar that a method of that receiver lends to be changed.

---------------------------------------------------------------------------------------------------------------------------

## Question 4: a lent place given to an async call's `let` parameter (asynclend.maxon, asyncplace.maxon)

**Which is right: SUBSET.md** ("a place passed to a `let` parameter is lent to be read until the promise is awaited",
3011-3013). The checker treats a borrowed result or an element as a temporary that the coroutine owns, then refuses to
move it (E3900, E3901).

Cause, as read. `movesIntoCoroutine` (ownership_async.maxon:157-162) calls every managed argument whose `pathOf` is no
place a temporary. A projection (`isProjectionOwn`, paths.maxon:274) has no path of its own, so `ownedLets` marks it
consumed (:133-153), and the move check refuses it. `lendToRead` (:219-229) lends only `pathOf(arg).root`, and panics
on anything else. `lendToChange` (:246-273) already lends a projection's `lentPaths`.

**Ruling.** A projection (a borrowed result, an element, a lent try with no value fallback) at a `let` parameter is a
place. It is no temporary, and the coroutine does not own it. `lendToRead` lends each root of its `lentPaths` to read
until the await, as `lendToChange` lends them to change. A change of the receiver or the collection before the await is
then E3943, as for a named place. Through a requirement or an interface value the lenders are the call's `let`
arguments, its receiver among them (`lenders`), so `viaBound` and `viaValue` lend `s`. A lent try with a value fallback
lends its held local as `lentPaths` gives it.

Go copies an argument at the `go` statement (a slice header shares its array), and the old compiler shared by count.
Maxon's model lends the place until the await (#567, `Design-async-arguments`), and an element is a place of its
collection's root. Assumed, not read: the lowering of an async call passes a projection at a `let` parameter as it
passes it to a direct call. The task's native and interpreter tests prove it or find the defect, which the task then
fixes.

SUBSET.md 3011: "a place passed to a `let` parameter, a field, an element or what a method lends among them, is lent...".
`lendAsync` (`lendAsyncRead`) also gives the lend itself, not only a let bound to it, and gives an element of an array of
arrays.

Refused: nothing new; asynclend.maxon and asyncplace.maxon are accepted. A change of what the place lies in before the await is E3943.

---------------------------------------------------------------------------------------------------------------------------

## Question 5: a growth through a generic type's lend forgets the table's keys (growgen.maxon)

**Which is right: SUBSET.md, read correctly.** Its "a place whose type a type parameter decides ... count[s] as a
replacement" (1779) belongs to the inference of a function's flags before bodies are typed, where `T` is unknown. At a
call on `Kept with Nodes`, the instance decides the field's type.

Cause, as read. A change through a lend is a change "around" the receiver (changes.maxon:162-168). It keeps the tables
inside only through `tablesWithin` (ranges_expr.maxon:1102-1122). `addTablesWithin` stops at
`not ast.isPlainRecord(content)` (:1115), which is false for any instance of a generic record (ast/types.maxon:2339-2341).
So a push, even a `reserve`, through `s.lent()` forgets `k < s.word.count()`. The probes g1 and g2 show it: a read
through the same lend keeps it, a reserve does not. `Plain` keeps it. This is the analysis's only use of `isPlainRecord`.

**Ruling.** `addTablesWithin` follows the fields of an instance of a generic record as a plain record's, each field at
the type the instance gives it (`ast.boundType` against the instance, as `heldPayloadType` does, keyowners.maxon:574).
A field whose bound type still names a type parameter holds no table the analysis follows. SUBSET.md 1779: "...a
`sets` parameter and, in the inference, a place whose type a type parameter decides all count as a replacement; at a
call, a field of an instance of a generic record has the type the instance gives it, so the growth of a table there
keeps its keys". Go's prove pass runs on the instantiated function (prove.go:1573), so it sees the instance's types too.

`lendProven`, with `generic` and `genericChain` reaches, rules a growth (not a replacement) through the lend as keeping
the proof.

Refused: nothing new; growgen.maxon is accepted.

---------------------------------------------------------------------------------------------------------------------------

## Plan

Each piece is one commit, green alone. The pieces run in the order given, because they share docs/SUBSET.md,
RELEASE_NOTES.md and maxon-bin/fuzz/lends.maxon (different sections).

**P1, Q5: an instance's tables survive a growth through its lend.** Area: maxon-bin/check/ranges_expr.maxon
(`addTablesWithin`); SUBSET.md 1779; lends.maxon `lendProven` truth for generic reaches. Depends on nothing. Red
before: tests/run/a-table-of-a-generic-instance-grows-through-its-lend-and-keeps-its-keys.maxon (growgen's three
functions, run under interp and native).

**P2, Q2: a built-in lends from its receiver alone.** Area: maxon-bin/check/paths.maxon (`lenders`); SUBSET.md 757-760;
lends.maxon `settle` (drop the view exclusion), `lendRead`. Red before:
tests/run/a-scalar-lent-from-a-view-is-returned-and-its-index-lends-nothing.maxon (viewscalar; `bump(i, x: try
v.get(i) ...)`).

**P3, Q3: document what the checker does.** Area: SUBSET.md "Exclusivity"; lends.maxon `lendOverlapCase`. Red before:
none. Pin it with tests/errors/a-scalar-a-method-lends-stands-for-every-scalar-of-its-receiver.maxon, expecting E3186
at scalarbeside's three lines and q3's line.

**P4, Q4: a lent place at an async `let` parameter is lent.** Area: maxon-bin/check/ownership_async.maxon
(`movesIntoCoroutine`, `lendToRead`); SUBSET.md 3011; lends.maxon `lendAsyncRead`. Red before:
tests/run/a-coroutine-reads-a-place-a-method-lends-or-an-element.maxon (asynclend, asyncplace; interp, native and
`--sanitize`), and tests/errors/a-change-of-what-a-coroutine-reads-through-a-lend-is-refused.maxon (E3943).

**P5, Q1: a lend that may hide the owner (`needs-approval`; assign nothing until the maintainer lifts it).** Area:
maxon-bin/check/keyowners.maxon only (`holderOf` reports the hidden step; `hidesOwner`; `KeyHolders` yields an unseen
owner; `ownerKeyTable` stops; the rule-4 exception; one message); `Ranges` keeps the predicate's answers;
SUBSET.md "Tables"; RELEASE_NOTES.md (the breaking note). Red before:

- tests/errors/a-key-is-stored-through-a-lend-that-hides-its-owner-only-where-the-owner-is-named.maxon, E3057 at each
  door: push, field assignment, `set`, `exchange`, `for mutates`, a `mutates` argument, an async `mutates` argument, a
  closure, an extension method, a bound, an interface value, a nested owner's store, and `fresh(w.table())`.
- tests/errors/a-key-read-through-a-lend-of-an-owner-that-holds-another-is-not-known.maxon (nestedread, nestedL).
- tests/run/a-key-is-stored-through-its-owner-or-a-method-that-names-it.maxon (wrapok rewritten as `w.owner.kids.push`;
  fixTied; fixReq; the two Tree lends that stay accepted).

Fuzz: `keyStoredCase` composes `LentReach` (rackAfter, rackBefore, boundRack, bound, interfaceValue, extended,
generic) with new `KeyStore` forms through a holder's lend: a mutates argument, an async mutates argument, `for
mutates`, `exchange`. It also gets a nested-owner read form. The truth: refused (E3057) wherever the reach hides the
owner, whatever the key, and breaking where the key is not the table's. `lendAsync` gets the async-store form through
`lendAsyncFilled` with a key word. `lendOverlap` and `lendRead` change only in P2 and P3.

Evidence: none from the region model. These are range-analysis and ownership-pass rules, with a gadget per door in the
fuzz lane.

Approval: P5 needs the maintainer's approval (it refuses R1 to R4, which may be right today; the corpus holds none).
P1 to P4 bring the checker to the document as written, or document it, and need none.
