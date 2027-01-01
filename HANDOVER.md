# Handover: closures and handlers get the promotions of ordinary functions; a pair in registers (#440)

Never landed: delete this file before landing. Surveyed at 3eaa15c7.

## Where it stands

- **Open 1 landed: 7fbe626b (parent 11c54199), as an earlier landing.** The four promotions run on each body, with SSA construction of each body right after its own promotion (Ssa.partSlots holds one function's slots). The code on this branch is the same change on an older base: go on from main, not from here.
  Measured against 3eaa15c7: two-arm record closure 25.5 to 19 instructions a call (0.725 s to 0.497 s); the sort with a two-arm factory 168M to 127M; boxed closure by a factory unchanged at 124.
  Passed before the rebase: tests of opt and resolve, heldwidths, sanitizeinterp, 50 ownership seeds plain and 50 native sanitized, 540 affected programs compiled under --verify-ir --debug-info. Passed on the rebased commit: the new IR test, the step `debug info`, the gate of an earlier landing.
- **Ruled:** order is Open 1, then non-leaf inlining into bodies as its own piece where the boxed case needs it. Handlers are struck out. Records of 2 to 4 words in registers become an issue of their own once the areas of #1261 have settled; its figures are below (count, most frequent callees, tuple timing 21 against 32 instructions).
- **Left, in order:**
  1. Non-leaf inlining into bodies: written, one commit over main on the branch `wip/1097-final` (40d75e3e). It builds through C1. Boxed closure by a factory: 124 to 25 instructions a call, 0.673 s to 0.158 s.
     Passed on 40d75e3e: tests of opt and resolve, tests/ir compiled with their claims, 540 affected programs under --verify-ir --debug-info, 50 ownership seeds plain and 50 native sanitized, 50 plain native seeds, 200 service graphs, heldwidths, sanitizeinterp.
     Not done on 40d75e3e: the one review over both landings (started, no result yet) and the step `debug info`.
  2. Fix what the review finds. With no result of it here, start it again: both commits, looking first at optimizer state that one body leaves to the next, and at bodies whose declaration is the enclosing function's.
  3. The step `debug info`, which the focused gate does not plan for this change: `./tools/gate.sh check --focused --since=26352794^ --only='debug info'` (5 minutes).
  4. The last landing, from the branch `wip/1097-final`: `./tools/gate.sh land --completes=7fbe626b`.
  5. Self build counted by the coordinator: 11c54199 against 7fbe626b for the first piece, and the last landing against its parent.
  6. Delete the branches wip/1097, wip/1097-calls (an older step) and wip/1097-final.

## State of the survey

- Survey of both parts: done (read from the code, nothing run), whole below.
- Measurements: done on the base, whole at the end; the programs are in `handover-programs/` (never landed either).
- The count of record-returning calls that stay: done on the base, section "Count" at the end.
- The question of which part goes first is with the coordinator; not answered yet. Recommended: bodies first, records in registers last.
- Handlers: no gap measured. Their part can be struck out.
- The boxed closure (124 against 25 instructions) keeps a call of a factory that is no leaf, so it also needs the non-leaf inlining into bodies (open item 2), not the promotions alone. Read from the IR and `--explain-inline`, not tried.
- The closure with a record made on two arms (25.5 against 19) keeps a joined frame area: open item 1. Not tried either.
- Checks passed: none beyond a build of the base. No ruling has been made and no plan approved.

## What the issue still asks for

Done already, to be struck out:
- A message handler's own method is an ordinary function and gets every pass. Only its behaviour wrapper (`$whenN`) is a body.
- Bodies get slot-address and tuple-area promotion before inlining, all of `refine`, and leaf inlining.
- A tuple of 2 to 4 one-word scalars comes back in registers for calls by name (28c60c87, #1179).

Open:
1. In `maxon-bin/opt/inline.maxon`, `inlineInto` (about 1901) promotes frame areas and slot addresses, and `copyInto` (about 2180) boxes and arrays, in the top-level function only. `inlineLeavesInto` copies leaves into bodies and runs none of them. Checked by reading the code: no condition refuses bodies and no comment gives a reason.
2. Bodies take leaves only, not non-leaf inlining (`bodies: false`).
3. A record of scalar fields, tuples with other elements or more than 4, and every call by address still use the lent area.

## Proposed order (a recommendation, to be confirmed by the figures)

1. Run the four promotions on each body, recursively, with construct and fold after each as for the function. Likely small, and worth landing alone.
   To verify first: that `joins`, `looks` and `own` accept a body; that `copyInto` enters with `changed` true when only a body changed; that a body without copies still gets boxes and arrays.
2. Records in registers, by widening `registerElements` in the lowering, only if the count and the timings justify it. The convention must stay a function of signature and target, since modules are cached apart.
   It overlaps the handed-results design: a record moved to registers loses in-place writes to its final place.

The figures and the plan go to the coordinator as a question before code.


---

# Survey: are promotions done in closure and message-handler bodies? (#440)

Read-only; nothing built or run. Paths are under maxon-bin unless they start with docs/ or tests/.
Marked "(inferred)" = not read directly. The doc claim is docs/COMPILER.md:6552.

## 0. Vocabulary: what is a "body"

- A closure's body is a nested `IrFunction` in `f.bodies`, made by `visitClosureExpr` (ir/closures.maxon:15-41) through
  `lowerNested` (ir/sharing.maxon:104). Name `{enclosing}$closureN` (ast/tables.maxon:523).
- A "message handler" has two parts:
  - the **behaviour wrapper body**, in `f.bodies` of the SENDING function: `lowerServiceBody` (ir/services.maxon:745-838),
    `closeBehaviour` (ir/sharing.maxon:115-128), name `...$whenN` (ir/sharing.maxon:41);
  - the **handler method**, an ordinary declared function, called by name from the wrapper (`callLending`,
    ir/services.maxon:~819). It is compiled like any function, so every pass below applies to it.
- Other bodies: parallel-loop chunks (ir/parallel.maxon:258), start bodies (ir/startbody.maxon:610), foreign callbacks
  (ir/foreigncallback.maxon:186). These are built by `bodyLowerer` with `declIsEnclosing` (ir/sharing.maxon:65-82).

So "handlers are not promoted" can only be true of the wrapper body. A handler method is not affected, whether or not it
awaits. No pass in opt/ has any condition on suspension (grep "suspend|await": only debug "awaiting" in unassigned.maxon,
ownership of await results, and a worklist in valueranges.maxon).

## 1 and 2. The drivers and the passes

Drivers:
- `optimizeModule` -> `optimizeFunction` (opt/optimizer.maxon:243, :336-345): before the source form. Recurses into bodies.
- `inlineModule` -> `copyInto` (opt/inline.maxon:2198) -> `inlineInto` (:1904), then receivers/boxes/arrays.
  **This is where bodies are left out.**
- `emittedCode` -> `finishFunction` -> `refine` (opt/optimizer.maxon:582-660). `refine` recurses into `f.bodies` (:586-588).
  The only refusal is `f.refusals.count() > 0` (:585), which means the function is never compiled.

| pass | entry | runs in closure/wrapper body? |
|---|---|---|
| Slot addresses, pre-source | `promoteSlots` opt/optimizer.maxon:358 -> `SlotAddrs.promote` (opt/slotaddrs.maxon) | YES, recurses :359-361 |
| Frame areas of register tuples, pre-source | `promoteTupleAreas` opt/optimizer.maxon:348 | YES, recurses :349-351; gate is `f.passesTupleWords` |
| **Frame areas after inlining** | `o.areas.promote` opt/inline.maxon:1928 -> `FrameAreas.promote` (opt/frameareas.maxon:60) | **NO**: `inlineInto` calls it on `f` only |
| **Slot addresses after inlining** | `o.addrs.promote` opt/inline.maxon:1932 | **NO**: same |
| **Boxes made slots** | `o.boxes.choose/promote` opt/inline.maxon:2219-2226 -> `BoxSlots` (opt/boxes.maxon:52,:75; boxjoins.maxon) | **NO**: `copyInto` passes `f`; boxes.maxon never reads `.bodies` |
| **Arrays made frame areas** | `o.frames.promote` opt/inline.maxon:2228 -> `ArrayFrames.promote` (opt/arrayframes.maxon:66) | **NO**: same |
| Receiver's place read once | `o.receivers.readOnce` opt/inline.maxon:2212 -> opt/receiverplace.maxon:64 | NO: called on `f` only, and `takesGrowableReceiver` refuses captures and non-own params (:23-24) |
| Parameter frames (array stays put) | `ParamFrames.findFramed` opt/paramframes.maxon:56 | NO for closures (`entry.isClosure`, :269); wrappers are never in `fns` |
| Value made in its place (hand-over) | `o.handOver.find/give` in `refine` (opt/optimizer.maxon ~:650), opt/handed.maxon:228 | YES, no closure condition. Only `givesBytes` (:1395) needs `ownDecl` for an own-area destination |
| Copy elision | `o.copies.elide` opt/optimizer.maxon ~:642, opt/copies.maxon:86 | YES |
| Element slots, buffers, licm, cse, switches, select, frame boxes | `refine` | YES |
| Leaf inlining | `inlineLeavesInto` opt/inline.maxon:1946-1951 | YES for leaves only |
| Non-leaf "body" inlining | `inlineRound(... bodies: false)` opt/inline.maxon:1950 | NO |

So the part of the issue that is already done: pre-source slot-address and tuple-area promotion, hand-over, copy elision,
element slots, and everything in `refine`. Still true: areas, slot addresses, boxes and arrays **after inlining**. That is
the promotion that matters, since leaf copies land in bodies (:1946) and leave `framearea`/`addr` behind.

A related gap (inferred from the same lines): the caller-side case "a pair returned by a call that stays" (an area filled by
one call, frameareas.maxon header) also goes through `o.areas.promote` at :1928 and so is not promoted in a body unless
`promoteTupleAreas` covered it.

Git: the clone is shallow (.git/shallow, 54 commits) and `git log -S` for each of these lines lands on the boundary commit
01b01540. No introducing commit can be named.

## 3. Reasons for each refusal

- **Frame areas, slot addresses, boxes, arrays after inlining.** No comment states any reason. It is not a condition: the
  code simply does not iterate `f.bodies`. (inferred) A case nobody took. Evidence that it is plumbing and not soundness:
  - `SlotAddrs.promote` and `FrameAreas.promote` already run on bodies pre-source (optimizer.maxon:348-362), followed by
    `o.checked` on a body;
  - `Ssa.construct` handles bodies (opt/ssa.maxon:130-160), and `refine` calls `construct` on a body as a top-level function;
  - the ownership verifier recurses into bodies (opt/ownership.maxon:~803);
  - a captured value reaches a body as a field read of the closure box, not as an `alloc`, so BoxSlots has nothing of the
    capture to promote; a box or address that is captured by a nested closure is an operand of `closure`, which keeps it
    (slotaddrs.maxon:18: "A slot is kept in the frame when its address goes anywhere else").
  - What is needed (inferred): iterate bodies around :1924-1940 and :2212-2230, each followed by `construct` + fold on that
    body; `changed`, `trim` and `layout.lay` (:2230-2236) handled per body. `o.joins`, `looks` and `own` are per-module
    and take any IrFunction; I did not verify that none of them assumes a top-level function.
- **Body (non-leaf) inlining in bodies** (inline.maxon:1950). Comment :1944-1945 only says "replaces the calls of leaves in f,
  the body of a closure or a behaviour". No reason. (inferred) Plan facts (loops, isCalledFromLoop) are keyed by the
  module's function places (`o.plan.calls`), which a body does not have. Partly real.
- **Receiver read once.** opt/receiverplace.maxon:19-21: "A loop's chunk, a start body, a behaviour and a closure are none."
  Real in effect: these have no receiver parameter; param 0 is the closure box or the state address. A closure that captured
  `self` by address could in principle read it once, but the E3186 argument (:1-8) is about a method's parameter.
- **Parameter frames.** opt/paramframes.maxon:23-24: "Only an array or a view of a declared function's parameter is a
  candidate: not of an instance of a generic function, a closure, a function a link may replace ... a lazy or a `consumes`
  parameter." And :11 refuses on "a closure's or a behaviour's capture, a spawn, a send, a call through an interface value or a
  function value". Real: a caller of a function value does not know the callee, so a per-callee fact cannot be used.
- **Tuple results in registers** (lowering, not opt): ir/wordpassing.maxon:124 refuses `entry.isClosure`; comment above:
  "one whose own code a call by its name runs". Real: calls through a function value follow the type's convention.
- **Hand-over comment**, opt/handed.maxon:1393-1394: "A body of no declaration of its own, such as a closure's, has nothing
  that says what its result is." Closure bodies are lowered by `nestedLowerer`, which does not set `declIsEnclosing`
  (ir/sharing.maxon:55-61), so `ownDecl` (ir/function.maxon:538) should succeed for them. The comment looks inaccurate
  (inferred; verify before relying on it).
- Not a body rule but related: a function with `bodies` is never copied (`measure`, opt/inline.maxon:605).

## 4. Captures and service state

Closure captures (ir/closures.maxon):
- Param 0 is the closure box (`closureEnvParam`, ir/bindings.maxon:24).
- `captureRead` (:116-128) is `readField` on the box with a `StoragePlaceKind.capture` place (ir/places.maxon:520-523):
  a borrow of the held value, or the ADDRESS of a variable.
- By address: `capturesAddress` (:132-134): a `mutates` capture, or `self` taken by address. Reads and writes then go through
  that address (`loadat`/`storeat`) (write path inferred). Owned (`consumes`) captures live in the box word itself, and
  `refAddress` (:~138) gives that word's address.
- `closureLayout` (:~55-72) lays out address / owned / borrowed words.

Handler state (ir/services.maxon):
- The wrapper's param 0 is the address of the state word (`paramReg(inner, 0, RegForm.address)`).
- The receiver is `lentWordAt(state)` = `loadat` (ir/services.maxon:801-803, ir/lowerer.maxon:1130-1134), taken after the
  arguments are out of a pending box; the method gets it as an ordinary `self` and uses `field`/`setfield`.
- A factory stores the state with `storeat` (:~823).

Alias and effects:
- opt/motion.maxon (used by cse, licm, rotate, carries): :13-19 "A call of any kind ... may write through every address it is
  given and every box its arguments reach ... So every call ends every read". No special case for capture places or state.
  Suspension is a runtime call, so it ends reads (inferred: rt await entries are not in `ir.onlyReads`). Preemption:
  motion.maxon:~38-43, "Only a call lets a function see what another task did".
- Services: two messages of one service never run at once (ir/services.maxon:1-5), also across a suspension, since a
  behaviour holds its service until it ends.
- opt/effects.maxon is purity facts for discards; it follows closure bodies bound to parameters (:1262-1290, :1356-1390).
- SlotAddrs/FrameAreas/BoxSlots do their own escape analysis: any other use of the address keeps it in memory.

## 5. Inlining, specialisation, wrappers

- Closures known at the call site are NOT inlined or specialised. `findInlinee` takes only `opCall` (opt/inline.maxon:857-858),
  so `callvalue` is never copied; grep for devirtual/specialis in opt/ and ir/ finds no such pass.
- A non-escaping closure is made in the caller's frame (`frameclosure`/`endclosure`, ir/closures.maxon:~44-49), but is still
  called indirectly. A local captured by a mutating closure therefore stays in memory in the enclosing function.
- Handlers: yes, wrapper body plus ordinary method (section 0). A leaf method is copied into the wrapper (:1946), after
  which its `framearea`s/`addr`s are not promoted.

## 6. Wiki designs: what to keep out of

Design-Handed-Results (#1252, "approved, being built", BASE 50712b08): the hand-over pass. Its files: opt/handed.maxon,
opt/optimizer.maxon (phase `handing`), driver/tasks.maxon (`inlineTask`), ir/verifyplaces.maxon, ir/verifyhanded.maxon,
ir/verify.maxon, opt/handed.maxtest, tests/ir|run|modules. The code is already in the tree.

Design-Arms-And-Literals-In-Place (#1261, APPROVED 2027-01-01, BASE f8c64072): two landings, all in opt/handed.maxon and
opt/handedways.maxon, plus opt/handed.maxtest, ir/verifyhanded.maxtest, two tests/ir files, tests/run, and
docs/COMPILER.md "Results handed their place" and debug info. It says opt/frameareas.maxon, ir/lower*, ast/holding are not
touched. Piece 1 appears landed (handedways.maxon and tests/ir/a-value-made-in-the-frame-is-written-where-it-is-kept.maxon
exist); piece 2 not (no tests/ir/each-arm-*).

Keep out of: opt/handed.maxon, opt/handedways.maxon, their maxtests, ir/verifyhanded.*, and the hand-over text of
docs/COMPILER.md. Safe for #440: opt/inline.maxon, and the #440 sentence at docs/COMPILER.md:6552 (in the "Slot addresses
made slots" entry, :6543). Caveat: Arms' table cites opt/inline.maxon:1927-1928 ("Areas are made slots only in a function
that something was copied into") as a fact it relies on. Extending promotion to bodies changes which bodies' areas reach
hand-over, so its pins could move if they involve closures (inferred; its cases as listed use none).

## 7. Tests that pin things

No spec or test found that pins "a closure/wrapper body is NOT promoted"; no `expect-ir` names a `$closure`/`$when` body.
I did not check whether `expect-ir` can name a body.

tests/ir near this:
- a-closure-that-is-only-lent-is-made-in-the-frame-of-its-caller.maxon
- a-function-value-that-captures-nothing-is-a-box-in-the-data.maxon
- a-local-handed-to-a-function-value-takes-no-cell.maxon
- a-local-an-inlined-helper-mutates-stays-in-a-register.maxon (slot addresses; top-level functions only)
- a-local-array-an-inlined-helper-replaces-stays-in-the-frame.maxon
- a-record-a-caller-only-reads-has-no-box.maxon, a-record-chosen-between-two-{fresh-records-has-no-box,records-both-live-keeps-their-boxes}.maxon
- a-fixed-array-that-only-its-elements-name-is-a-frame-area.maxon, an-array-lent-*.maxon
- a-helper-that-returns-a-pair-is-copied-with-no-area.maxon
- a-call-writes-its-result-where-it-is-returned-or-kept.maxon, a-place-that-a-call-may-read-keeps-its-copy.maxon
- a-method-that-cannot-grow-its-array-reads-it-once.maxon

maxtests in opt/:
- frameareas.maxtest (8 tests), parts.maxtest:19
- boxjoins.maxtest (3), splitdebug.maxtest:98-318 (BoxSlots, FrameAreas)
- opt.maxtest:426, namesakes.maxtest:209, narrow.maxtest:83 (SlotAddrs); narrow.maxtest:299 (ArrayFrames)
- receiverplace.maxtest (9; :327-329 builds a closure)
- handed.maxtest (27), handedways.maxtest (7), frameboxes.maxtest (3), inline.maxtest
- ownership.maxtest:289-320,:1866 (behaviour and runtime-called bodies)
None of the promotion tests promotes inside a body.

---

# Survey: two-word results (issue #440)

Read at HEAD 3eaa15c7 (the clone is shallow, 54 commits). Nothing was built or run. Paths are under `maxon-bin/` unless they
start with `docs/`, `specs/` or `tests/`. "(inferred)" marks what was not read directly.

## 0. Headline

The issue (opened 2026-12-05, still open) is partly done. 28c60c87 (2026-12-30, #1179, "A returned tuple of up to four words
comes back in registers") returns a non-lent **tuple** of at most 4 one-word scalars in registers, for a call by name, throwing
functions included (commit found through the GitHub API, the local graft hides it). What still goes to a lent area: a **record**
of two scalar fields, a tuple with a float, String, record or managed element, and every call by address (function value,
interface table, `__Raw.codeAddress`). The second half of #440 (promotions in closures and handlers) was not surveyed.
`docs/COMPILER.md:6552` still says flatly "A pair returned by a call that stays is written to the caller's frame area";
`docs/COMPILER.md:7375` says tuples of words come back in registers. The first sentence is stale for tuples.

## 1. How each kind of result comes back

Registers (`backend/targets.tsv` convention rows): x64 result r8, second r9, error r10, float xmm0, word results rdx rsi rdi.
arm64 x0, x1, x9, d0, x2 x3 x4. wasm32: two value words, error, up to 3 given words (`backend/wasm_words.maxon:197-258`).

| kind | how | decided by |
|---|---|---|
| scalar (int, bool, enum, float) | result or float result register | `ir/convention.maxon` `funcSignatureIn` (~230-290); `backend/isel.maxon:2502` `emitRet` |
| String (also Character, cstring) | two registers r8+r9 / x0+x1 | `ast/holding.maxon:162` `valueForm` = formString; `isel.maxon:2504-2505`, `:568-574`; `backend/machine.maxon:493-497` |
| number with its case (`unionPair`) | same two registers (it is a String-kind register) | `ast/holding.maxon:520` `unionForm`, `:532`; `docs/COMPILER.md:7564-7575`; 0196880f |
| union with one-word payload / optional (there is no `Option` type) | one word: niche, null, tagged or box address; String-niche form is two registers | `ast/holding.maxon:520-546`, `:162-178` |
| throwing function | value as above, error flag in r10 / x9 | `isel.maxon:2512` `emitThrow` zeroes the result registers |
| tuple of 2..4 one-word scalars | element 0 in result register, rest in word registers; no area | `ir/wordpassing.maxon:110-120` `registerElements`, `:123-129` `mayGiveWords`, `:132` `isOneWord` |
| record of two scalar fields (held in place) | caller lends a frame area; callee writes it and returns its address | `ast/holding.maxon:275` `heldInPlace`, `:726` `takesResultArea`; `ir/inplace.maxon:115` `pushResultArea`, `:345-362` `callArea` |
| record with a managed field / destructor | heap box, one word (not held in place) | `ast/holding.maxon:266-275` |
| other tuple held in place (float element, >4 elements) | area | `registerElements` refuses; `docs/COMPILER.md:7375-7385` |

Who decides: the **declaration** alone. `ir.WordPlan.findIn` (`ir/wordpassing.maxon:73-94`) for registers, `ast.takesResultArea`
for the area. Lowering asks at `ir/lowerer.maxon:1317-1339` (`emitCall`) and `ir/lower.maxon:46-56` (`givesResult`: `takesArea`,
`passesTupleWords`); the IR signature at `ir/convention.maxon` `funcSignatureIn`; the back end at `isel.maxon:1690-1713`
(`takeWords`, `giveWords`) and `:2574` (`mir.wordResults`); wasm at `backend/wasm_emit.maxon:648` `wasmOwnGiven`.
Target enters only as the count of word registers (`p.wordResults()`, 3 on every target).

Excluded from register return (`mayGiveWords`): intrinsics, closures, stubs, foreign, lent results, deferred replies, expanded
generics.

## 2. The two existing two-word mechanisms

### String (`kindString`)
- IR: `strmake`/`strptr`/`strword`/`strniche`/`isstrniche` (`ir/ops.tsv:623-629`); one IR register, two words.
- Isel: a second virtual register per String register (`isel.maxon:550-560` `pairStrings`), `takeResult` `:568`, `emitRet`
  `:2502`, `emitThrow` `:2512`, `jumpWithReturned` `:756`.
- Register allocation: ordinary vregs and a return-use mask (`machine.maxon:493-497`). No special allocator rule (inferred).
- Wasm: the two "value words" (`wasm_ops.maxon:100` `wasmTakeResults`).
- Interpreter: a String is **one object**, not two words; a `unionPair` is an object of `kindPair`
  (`docs/COMPILER.md:7575-7583`, `dev/interp/ownership.maxon:494`).
- Coroutine thunk: `backend/routines.maxon:2578` `boxResultString`.

Could a pair of fields reuse it? Poor fit (inferred from the above). The interpreter cannot hold two arbitrary words as a String;
drop and copy of a String read bits of the second word; field reads would need `strword` with each field's type; no floats.
`unionPair` works only because its second word is a case word whose owned bits are clear.

### Word tuples (GiveElement / TakeElement), the better base
- IR: `ir/ops.tsv:764-768`; callee `giveBack` `ir/wordpassing.maxon:235`; caller `takeElements` `:270` and `placeElements` `:284`.
- Both sides keep a frame area, which `opt.promoteTupleAreas` makes registers right after SSA (`opt/optimizer.maxon:341-355`,
  `opt/frameareas.maxon:7`).
- Rules: `backend/x64.rules:49-50`, `backend/arm64.rules:56-57`.
- Interpreter: `dev/interp/machine.maxon:48-54` (same as words).

**Where the change would sit:** the lowering, not an optimizer pass. Widen `registerElements` (`ir/wordpassing.maxon:110`) from
tuples to records held in place whose every field is one word. Then widen what assumes "tuple" (inferred list):
`elementHolds` (`ir/convention.maxon:191`) and `wasmOwnGiven` read `typeArgs`; `giveBack` needs field types with generic binding
(`boundType`) and `resultSize.steps() == elementCount` (`lower.maxon:53`); a record with an inline nested record has different
steps; `ast.isTupleType` branches (`ir/inplace.maxon:351`). `needsStartBody`, `closures.maxon:100` and `interfaces.maxon:153`
follow by themselves, since they ask `givesWords`.

**Cost to weigh:** a record returned by registers passes no area, so the #1252/#1261 hand-over (`opt/handed.maxon:1351` uses
`resultAreaWord`) no longer writes it straight into `return f()`, a box field or an outer literal. The words would be taken into
a frame area and then stored (see section 5).

## 3. Takers of the convention and the lent area

| taker | where | what it assumes |
|---|---|---|
| IR verifier, words | `ir/verify.maxon:1096-1145` `expectWords` | give/take count and order match `WordPlan` |
| IR verifier, parted words | `ir/wordpassing.maxon` `partedWords`, `firstGiven`, `lastOfCall` | gives stand right before ret/throw, takes right behind call |
| verifier, representations | `ir/verifyrepresentations.maxon:486-487` | element ops read the **tuple** `retTy` |
| verifier, floats | `ir/verifyfloats.maxon:497,517` | TakeElement is never shown as a float source |
| verifier, lent / handed / addresses | `ir/verifylent.maxon:46,99`; `ir/verifyhanded.maxon:85-95` (area = argument past declared words, none when elements are taken); `ir/verifyaddresses.maxon:125` | area word exists iff `takesResultArea` and no elements |
| parameter words and access | `ir/access.maxon:36-42` `paramWords`, `:129,139` `takesArea`; `ir/convention.maxon:68-71,316` | area follows declared params |
| optimizer | `opt/effects.maxon:812-818` `areaArgs`; `opt/handed.maxon:1351`; `opt/ssa.maxon:738`; `opt/motion.maxon:263`; `opt/fold.maxon:589`; `opt/ownership.maxon:101`; `opt/selectloops.maxon:197` | elements are words, takes stay with call |
| inlining | `ir/relocate.maxon:103`, `opt/splice.maxon` (touched by 28c60c87) | `passesTupleWords` travels with copied code |
| sanitizer | `opt/sanitizereads.maxon:282-284` | element ops listed; frame areas are not tracked as heap |
| fingerprint (cache) | `ir/fingerprint.maxon:95-96` | hashes `takesArea`, `passesTupleWords` |
| build cache keys | `driver/cache.maxon:234-244` compiler identity in every key | a convention change needs no format bump (inferred) |
| isel / MIR | `backend/isel.maxon:568,1690-1713,2502-2575`; `backend/machine.maxon:493-522`; `backend/classes.maxon:206-208` | word registers named by the `system` row |
| debug info | `backend/locals.maxon:942` (parameter word's register is past the elements'); `ir/wordpassing.maxon:510` | register index = position in WordPlan |
| debugger | `debugger/engine.maxon:1805-2178` | `finish`/step-out follow return addresses; no read of a returned value was found by grep (inferred) |
| return preemption | `backend/green.maxon:430` `emitReturnPreempt` | preserves every register and flag, so count-agnostic |
| wipe test hook | `backend/green.maxon:291`, `backend/green_arm64.maxon:213` | stores all word result registers |
| coroutine thunk | `backend/routines.maxon:2458-2479` `startedFunction`, `:2489-2600` | handles result, String second word, error and `placed` box; **not** word results: such a callee must get a start body (`ir/startbody.maxon:150-163`) |
| async area | `ir/startbody.maxon:380-395` `pushStartArea`; `ir/async.maxon:94` | result area is a box the promise owns |
| method thunks | `backend/routines.maxon:2038,2149` `resultAreasOf` | 0 or 1 area word after params |
| function values / closures | `ir/lower_expr.maxon:1321-1339,1414`; `ir/convention.maxon` `valueSignature`; `ir/closures.maxon:100` stub | area convention by result type; never registers |
| interface tables | `ir/interfaces.maxon:153` stub, `pushWitnessArea`, `:526-528` `placedResult` | same |
| C callbacks | `ir/foreigncallback.maxon:296-303` calls a function value with `pushResultArea` | area convention |
| C / foreign stubs | `backend/foreignstubs*.maxon` host conventions | do not use the internal result registers (inferred) |
| runtime entries | `ir/lower.maxon:1744-1746`, `lowerer` `ownEntryFunction` | one taking an area is not exposed by name; one giving words panics; routines are hand written for r8/r9 |
| services, sends | `ir/services.maxon:387-1806` use `emitCall` for ordinary calls; replies go through the reply cell | a send does not use result registers (inferred); thunks pass words |
| wasm | `backend/wasm_words.maxon:202-258`, `wasm_emit.maxon:379,648`, `wasm_ops.maxon:1765` | 2 value words + error + given |
| interpreter | `dev/interp/machine.maxon:48-54`, `program.maxon:36` `fnPlacesResult = takesArea`, `placetypes.maxon:506,601` | runs lowered IR; it sees the lowering choice |
| machine model | `dev/model/machine.maxon:1330-1345`, `dev/model/areas.maxon:114` | takes read in order behind a call |
| fuzzer | `dev/fuzz/` tupled shapes (added by 28c60c87) | draws word tuples only |
| trace, coverage | no result-register reader found by grep (inferred); counters go through the `Editor`, which keeps gives/takes adjacent (`opt/edit.maxon` `follow`) |

## 4. Can a pass with direct calls only know all callers?

No. Modules are lowered, inlined and cached separately. The callers of a module are lowered after it, and "a module's IR must not
depend on its dependents" (`opt/inline.maxon:~2244`, `isCalledFromLoop`). Published bodies are copied across modules
(`opt/inline.maxon:194` `isCopied`) and restored modules come from the cache (`driver/tasks.maxon:575-590`). The library has its
own cache. The handed-results design records the old compiler's module-wide verdict for pairs as the lesson not to repeat.
**So the convention must be a function of the signature (and target) alone**, which `WordPlan` already is. A whole-program
rewrite of callee and callers has no place to run today (inferred).

## 5. Wiki pages

- **Design-Handed-Results** (#1252, landed; `opt/handed.maxon` exists). Decides: an optimizer pass on compiled code only gives a
  call that already has an area the final place. "Lowering is not changed". It refuses lowering hand-down (A, C) and running
  before modules copy. It does not rule on result registers and does not refuse this. Overlap: its subject is exactly calls that
  take an area; records moved to registers leave its reach. Its text says "no verdict is shared, since a callee cannot tell which
  place it was given" (the old compiler's `ValueTupleReturn.maxon` lesson).
- **Design-Arms-And-Literals-In-Place** (#1261, approved 2027-01-01; piece 1 landed as 26352794; no arm code was found in
  `opt/handed.maxon` by grep, so piece 2 seems pending, inferred). Same pass, no lowering change, no statement on result
  registers. Its acceptance counts (`framearea`, `setfield` on 8-word records) would not move for a 2-word change, but its
  "1, 2 and 5 words" measurements and small-record cases would (inferred).
- **Design-unions-of-words** (#656, approved). Decides that a number with its case (form P) is a String's two words and "returned
  in two registers"; forms N and I are one word. Thrown P is boxed. No overlap with records or lent areas. On wasm32 it keeps P
  as a String's two words.
- `Design-remove-sets.md:284` restates the 4-word tuple rule.

## 6. Counting cheaply

- `docs/MAXON_DEV.md` has no command for this. `maxon-dev ircount <file.ir> op=NAME|call=SYMBOL` counts lines of an `--emit-ir`
  file, not result kinds.
- Without a code change: `maxon build maxon-bin --emit-ir` writes the optimized IR beside the executable (`driver/driver.maxon:85`),
  and a script can count calls whose last argument is a `framearea 16` (`ir/ops.tsv:695`). It misses the type (two scalars or
  one String-sized thing) and was not tried.
- With a few temporary lines: after `driver/tasks.maxon:2097` (`work.code` is the post-inline code that is compiled), for each
  `opCall`, `try ir.resultAreaWord(view, ms, ir.callCallee(f, x))` (`ir/inplace.maxon:367`), then classify the callee's `retTy`
  (record whose fields are all `isOneWord`, count 2..4; other). Walk `f.bodies` too. Build with the cache off so every module is
  compiled. `opCallValue`/`opCallWitness` can be counted beside it as the calls that cannot benefit. Static **declarations**
  could instead be counted at `ir/lower.maxon:51`.
- A build of `maxon-bin` reaches only the part of the library it uses; a function has IR only where the compile lowered it.

## 7. Existing pins

- `tests/ir/a-tuple-of-words-comes-back-in-registers.maxon` (2..4 in registers, 5 in an area, throwing, beside parameter words).
- `tests/run/a-returned-tuple-of-words-is-the-same-however-its-function-is-called.maxon` and `...-started-by-async.maxon`.
- `tests/ir/a-tuple-in-registers-stays-in-registers-in-the-copy-of-an-expanded-function.maxon`.
- Area pins: `tests/ir/a-helper-that-returns-a-pair-is-copied-with-no-area.maxon`,
  `a-call-writes-its-result-where-it-is-returned-or-kept.maxon`, `a-value-made-in-the-frame-is-written-where-it-is-kept.maxon`,
  `a-local-takes-the-area-its-call-wrote-its-result-in.maxon`, `a-lent-result-is-copied-to-where-it-is-returned.maxon`,
  `a-spliced-pair-returned-through-an-exit-cascade-has-no-framearea.maxon`; `opt/handed.maxtest`, `ir/verifyhanded.maxtest`.
  Which of these use records (and would change) was not checked case by case.
- `specs/tuples.md:219` (pair written to the caller's area), `:262-575` (value-tuple and bool-half cases, in `specs/passed.txt`).
  Their prose at `:265-275` and `:438-445` describes the old compiler's two-register convention and says a throwing tuple keeps
  the heap: stale against the code.
- `tests/run/a-call-writes-its-result-in-the-place-it-is-for*.maxon` (behaviour, should stay green).

---

# Issue #440: what is true today (x64 Linux, maxon-bin/.maxon/maxon, 4 CPUs)

Programs, IR (`*.ir`), scripts (`bench.py`, `mk.py`, `mkd.py`, `ext.py`, `dis.sh`, `build.sh`): `temp/1097/measure/` (gitignored).
No tracked file edited, no compiler rebuild, no test suite or gate. No compiler defect met: every program built and each group prints the same value.
Time: median wall of 5 runs. Instructions: callgrind at N=100k and 200k, difference per iteration (startup cancels); sort rows: total at n=100k.

## Figures
| program | shape | N | time s | instructions | output |
|---|---|---|---|---|---|
| a_closure | straight-line record in closure | 4e8 | 0.488 | 18.0/it | 15333376 |
| a_fnviaclosure | same body in a function, called by a closure | 4e8 | 0.500 | 18.0 | same |
| a_fn / a_locals | direct loop (no indirect call) | 4e8 | 0.309 / 0.309 | 16.0 / 16.0 | same |
| a2_closure | factory with two arms (area joined), in closure | 4e8 | 0.725 | 25.5 | 16499200 |
| a2_fnviaclosure | same in a function, via closure | 4e8 | 0.501 | 19.0 | same |
| a2_fn | direct loop | 4e8 | 0.322 | 17.0 | same |
| a3_closure | record with String field (boxed), in closure | 1e8 | 0.685 | 124.0 | 11579008 |
| a3_fnviaclosure | same in a function, via closure | 1e8 | 0.160 | 25.0 | same |
| a3_locals | `x * 3` in closure | 1e8 | 0.122 | 11.0 | same |
| b_handler | handler loop over state fields | 1e9 | 0.695 | 12.0 | 6307072 |
| b_method | same method on a plain type | 1e9 | 0.695 | 11.0 | same |
| b_fn | function with locals | 1e9 | 0.708 | 11.0 | same |
| b_copy | handler copying state to locals and back | 1e9 | 0.697 | 7.97 | same |
| b2_handler | handler loop with two-arm record factory | 4e8 | 0.315 | 13.8 | 16499200 |
| b2_fn | same loop in a function | 4e8 | 0.319 | 17.0 | same |
| c_record | sort, closure builds 2 records, comparator stays a call | 3e6 | 0.829 | 185.1M | 8267460 |
| c_record_viafn | closure calls a function that does that | 3e6 | 0.882 | 197.1M | same |
| c_tuple / c_tuple_viafn | same with tuples | 3e6 | 0.831 / 0.880 | 185.1M / 197.1M | same |
| c_plain | comparison without records | 3e6 | 0.728 | 120.5M | same |
| c_join | closure, two-arm factory, comparator a leaf | 3e6 | 1.140 | 167.7M | 12997218 |
| c_join_viafn | closure calls a function that does that | 3e6 | 1.173 | 138.9M | same |
| d_record | call that stays returns record of 2 ints | 4e8 | 0.590 | 32.0 | 15333376 |
| d_tuple | returns (I64, I64) | 4e8 | 0.396 | 21.0 | same |
| d_packed | returns one packed int | 4e8 | 0.498 | 26.0 | same |
| d_error | I64 throws | 4e8 | 0.462 | 24.0 | 14428936 |
| d_union | union some(I64)/none | 4e8 | 0.583 | 34.0 | same |
| d_sentinel | I64 with sentinel | 4e8 | 0.425 | 23.0 | same |
| d_tupleerror | (I64, I64) throws | 4e8 | 0.588 | 31.0 | 9112666 |
| d_packsent | packed int with sentinel | 4e8 | 0.582 | 31.0 | same |

c_join time does not follow its instruction count (the viafn form has one more call level per comparison); c times are 3e6 elements, mostly sort machinery.

## What remains in the hot bodies (optimized IR; D also disassembled)
- a_closure: `main$fn0` is pure arithmetic. No area, load, store or allocation. The 16 vs 18 / 0.31 vs 0.49 against a_fn is the indirect call.
- a2_closure: `main$fn0` keeps `framearea 2`, a `setfield` pair on each arm, 2 `field ... reread` at the join. `body` (ordinary function) has `select`s only. **Gap.**
- a3_closure: `main$fn0` keeps `call Named.create` (allocation), `field %1+16 reread`, `drop %1 Named`. Ordinary `body` has no allocation (`str "n"` + drop of a constant). `--explain-inline`: `Named.create: calls through Alloc` (not a leaf). **Gap.**
- b_handler: `main$when1` is the method inlined: per iteration 2 `field` loads and 2 `setfield` stores of self (total, count), `step` hoisted. No allocation. `Summer.run` in b_method has the same loop, so this is not handler-specific: fields of a record parameter are not kept in registers over a loop. b_copy removes them (8 vs 11 instructions, same time).
- b2_handler: `Summer.run` stays a call from `main$when1`, and is optimized like any function: no area, no load or store in the loop. **No handler gap.**
- c_record / c_tuple: `once$fn0` has 2 areas, 4 stores, `call byKey(%2, %5)`. The ordinary `viaFn` is identical: `byKey` stays a call, so the records must be in memory. Not a closure gap.
- c_join: `once$fn0` keeps 2 areas, 4 stores (per arm), 4 reloads. `viaFn` passes the words as block parameters, no memory. **Gap.** No allocations.
- d_record: `two(x, area)`: the callee stores 2 words to the caller's area, the caller reloads 2 per iteration. The area is taken from a per-thread bump region (`fs:` access in `run`'s prologue and epilogue), not plain stack. **Claim 2 holds for records.**
- d_tuple: `call two` + `takeelement 1`, registers (r8, rdx), no memory. **Done for tuples.**
- d_error: value and error in registers (`call check(x) error %7`), then a `select`. **Done.**
- d_union: `find` returns 2 words in registers (r8:r9, `strmake`), no area, no allocation. The caller still tests the tag and has a conditional drop (`and r9,1; call`).
- d_tupleerror: the call returns in registers, but `run` then stores the 2 words into a frame area and the `otherwise` tuple into a second one, and reads through the joined pointer (`b5(%39)`; COMPILER.md says an area "that a join of two tuples chooses between" stays). This is in an ordinary function.

## Why (source)
- `maxon-bin/opt/optimizer.maxon`: `promoteSlots` (357) and `promoteTupleAreas` (348) do recurse into `f.bodies` (before inlining); `refine` (584) does too.
- `maxon-bin/opt/inline.maxon`: `inlineLeavesInto` (1946) gives a body one round of leaf copies only (`bodies: false`), with no `areas.promote` / `addrs.promote`. `inlineInto` (1925-1941) and `copyInto` (receivers, boxes, array frames, 2207-2231) run those on `f` only, not on `f.bodies`.
- So the straight-line case is cleaned up by the later passes, and what stays is: joined areas, boxes, and calls that only the "cheap body" inlining or a second round would copy.
- A message method is an ordinary function and gets everything; only the thunk `main$when1` is a body, and it holds nothing but the call or the copied leaf.
- `docs/COMPILER.md` line ~6552 still says "closures and message handlers are not promoted (#440)".

## Not measured
Slot addresses inside a closure body (an expression closure declares no local, so I did not build a case), and array frame areas in a closure body.

## Status of the issue
1. Closures: partly out of date. Pre-inline slot and tuple-area promotion and straight-line record copies are clean; boxes, joined areas and non-leaf cheap calls are still not handled (a3: 5x instructions, 4x time).
   Handlers: out of date in practice (the handler's code is the method, a normal function).
2. Two-word results: done for tuples of words, scalar + error, union with a number. Still true for records (a lent area), and a tuple that joins with an `otherwise` tuple goes back to memory.

---

# Count of calls that write their result into a lent area

After optimization, static sites in everything lowered when building `maxon-bin/` at 3eaa15c7, inlined copies included. Counted with temporary lines after the post-inline passes, cache off; validated on a program of 18 known sites.

| result | library and runtime (throwing, in a loop) | maxon-bin (throwing, in a loop) | by address |
|---|---|---|---|
| flat record, 2 one-word scalars | 8 (6, 1) | 1880 (708, 246) | 0 |
| flat record, 3 to 4 | 18 (11, 4) | 710 (403, 181) | 0 |
| 2 to 4 words with a float, counted field or String | 0 | 0 | - |
| tuples still in the area | 6 (0, 2) | 0 | 0 |
| more than 4 flat fields / not flat / 1 field | 35 / 15 / 1 | 775 / 1130 / 21 | 3 |
| total | 83 | 4516 | 3 |

Most sites, 2 words: Selector.edgeTo 145, spanWithin 86, I128.sub 80, siteOf 77, Hasher.digest 54. 3 to 4 words: Parser.expect 91, Parser.next 64, intTextRead 23.

Limits: the library counts only what maxon-bin reaches; a record with a String or counted field is a heap box and never uses an area; the "not flat" records were not sized; tests are not included.
