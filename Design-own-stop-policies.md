# A program writes its own stop policy, which says for each queued message whether it runs or is dropped

STATUS: AWAITING APPROVAL
REV: 1
BASE: 8fa260f0, 2026-12-24
Issue: maxon-lang/maxon#969. Builds on Design-declaration-clauses (3.6) and Design-service-ends (D1a).

**The problem.** `type SavesOnly implements StopPolicy` compiles, and `service Store has stopPolicy SavesOnly` is refused (E3947): a clause takes the library's `Drain` or `Discard` alone. So a service cannot finish its saves and drop its progress updates. The two programs of section 8 are what has to compile and print what they say.

**What approval is asked for:** the names of section 7. **Staging:** ONE landing, no renewal of the seed. Nothing here has been compiled yet: the facts are read from the source, and section 10 lists what is assumed.


Read: issue #969 (no comments), #968, #785 and its design page Design-service-ends (Decided, Part 2, Settled since),
Design-declaration-clauses 3.6, and the source cited below at origin/main 8fa260f0. The checkout is shallow
(50 commits): the old compiler (`385da0e54d^`) is not reachable, and `vendor/go` is not staged; both are named under
"Sources" as read second-hand or from memory.

## 0. Structural cause

The stop policy today is one bool, `TypeEntry.discards` (maxon-bin/ast/types.maxon:757), and every reader asks one of two
different questions of it: "may a stop drop this message?" (E3958, E3959, await errors, E3958 at an instance) and "which
runtime entry and which prologue?" (stopEntry, handlerStops). A third kind of policy makes the two questions disagree
(an own policy may drop, but stops as Drain does). The fix is one owner for each question:

- `ast.declaredStop(nt) returns StopEnd` (enum `drains`, `discards`, `asks`), replacing `declaredDiscards` and the field
  `discards`; and one predicate `ast.stopMayDrop(nt)` = `discards or asks`, unless the policy is unsettled. Every reader of
  "may drop" asks `stopMayDrop`; only the lowering reads `declaredStop`.
- One predicate for "a policy named as a type has a value the compiler can make" (a `type` with no fields), shared by
  `shed` (E3949 today, maxon-bin/check/functions.maxon:662) and `atStop`.
- One function in the lowering that asks the policy (`askStopPolicy`) and one that lends the message of a behaviour as a
  value of the union wherever the behaviour holds it (parameters, pending box, shedding record, posted box), used by all
  four behaviour shapes.
- `ast.sendPolicyHooks` (maxon-bin/ast/policies.maxon:432) stays the one list of hooks a send may run; it gains the stop
  hook, so generic instances, the interpreter's hook count and the language server see it with no second list.

Open issues it absorbs: none filed. A suspected sibling, found by reading only: a `SheddingPolicy` that is an `enum` or
`union` named as a type passes E3949 (it counts fields, maxon-bin/check/functions.maxon:662) and reaches `builtinRecord`
(maxon-bin/ir/services.maxon:1286, maxon-bin/ir/os.maxon:37), which makes records only. If a case confirms it, it is fixed in
this task by the shared predicate (a defect found during a task is fixed in that task).

## 1. Ruling

### 1.1 The interface (names need the maintainer's approval, section 7)

```maxon
/// @category Services
public interface StopPolicy uses Message requires service
	function atStop(mutates self, message Message) returns StopDecision
end 'StopPolicy'

/// @category Services
public enum StopDecision
	run
	drop
end 'StopDecision'

public type Drain uses Message implements StopPolicy with Message
	public function atStop(mutates self, message Message) returns StopDecision
		return StopDecision.run
	end 'atStop'
end 'Drain'

public type Discard uses Message implements StopPolicy with Message
	public function atStop(mutates self, message Message) returns StopDecision
		return StopDecision.drop
	end 'atStop'
end 'Discard'
```

- Decided: the shape of #969's sketch, `SavesOnly implements StopPolicy with Store.Message`, and the shape of the
  library's backlog types (`Keep uses Message implements BacklogPolicy with Message`, stdlib/services/Backlog.maxon:90).
  `Drain` and `Discard` implement it honestly, and the compiler still never calls them: it lowers them as today and keeps
  their static effects (Drain: no `serviceStopped`, no unrun body; Discard: both).
- A bare `Drain` or `Discard` in the clause needs no `Message`: `clauseOperand` already returns the declaration of a bare
  generic type where the clause reads no union (maxon-bin/check/policies.maxon:37-47, `messages == noType`), and the
  library pair is identified by origin (`isLibraryServiceType`, :83). `has stopPolicy Drain` is written as today; no
  declaration of the repository is written again (as #968 and Design-declaration-clauses 3.6 promised).
- `requires service` puts `atStop` under the rules of every requirement of such an interface, at the conformance, with no
  new code: no wait on another party E3210, nothing the check cannot see E3221, no send of a kind without a policy E3957
  (maxon-bin/check/requirements.maxon:60-85).
- An implementation may leave out `mutates`: `witnessMatches` compares parameters, result and error, and the receiver's
  convention only through `meetsResult` (maxon-bin/check/generics.maxon:680-705). The lowering then passes the receiver by
  address only where `takesSelfByAddress` says so, as `runShed` does (maxon-bin/ir/services.maxon:1281). Assumed from
  reading; a case pins it.
- The hook throws nothing (the requirement declares no `throws`, so a throwing method meets nothing, E3016): a throw would
  leave the message neither run nor dropped. A panic ends the process, as everywhere.
- Other mentions of the types: the hover case (tests/servers/lsp/hover-a-stop-policy-shows-the-librarys-type.maxtest) shows
  the generic declaration; `type X implements StopPolicy` with no `with` is refused by the ordinary error for a generic
  interface named bare, and then E3947 at the clause (two tests rewrite, section 6). Nothing in maxon-bin/, runtime/ or
  tools/ names `StopPolicy` as a type (checked by grep), so the seed is not concerned (section 5).

### 1.2 The clause

- `has stopPolicy T` takes a type, and `has stopPolicy self.field` a field of the service that its factory sets, as
  `has backlogPolicy self.field` does. Grammar: the service clause of `typeDecl` (maxon-bin/syntax/Maxon.g4:208) takes
  `(policyOfSelf='self' ^'.' policyField=Name | policy=typeRef)`, copied from `funcDecl` (Maxon.g4:147). No other form.
- The policy is the declaration's: the declaration alone decides the effects below, whatever field value a factory sets.
  A field lets two instances of one service answer differently, which the maintainer has accepted (#969); the effects do
  not differ, which is why D1a of Design-service-ends keeps the policy off `spawn`, and this keeps that reason whole.
- Accepted operands: the library's `Drain`, `Discard` (by origin), and any non-interface type that implements
  `StopPolicy with S.Message` for its own service S, named as a type or held in a field. Refused, each by an existing code:
  - a type that implements no `StopPolicy`, an interface, a tuple, a backlog policy: E3947;
  - one that reads another service's union: E3950 (as `resolvePolicy`, maxon-bin/check/policies.maxon:295-300);
  - `self.field` naming no field: E3018 (as :250); a field whose type is no stop policy: E3947;
  - a `let` field where `atStop` takes `mutates self`: E2013 with the `var` fix (as :675-679 for shed);
  - a policy named as a type that has fields, or is no `type` (an enum, a union): E3949, by the shared predicate.
  Refused: an interface-typed field (`var p as StopPolicy with S.Message`): one rule for both clauses (E3947 refuses an
  interface as a backlog policy, :206), the lowering calls the hook directly, and the code that decides stays named in the
  declaration.

### 1.3 What the checker decides, and when

- **Early, by name, as today** (`declareStopPolicies`, first thing in declare, maxon-bin/check/declare.maxon:1358): the
  operand is classified. The library `Drain` or `Discard`: settled as `drains` or `discards`. A tuple or a name that
  resolves to nothing: refused as today. Anything else, `self.field` included: `asks`, with `stopUnsettled` left true.
  The early phase cannot do more: fields and conformances are declared later, by `declareDecl`.
- **Late** (`resolveStopPolicies`, new, in `check/policies.maxon`, called in `declareModule` immediately before
  `resolvePolicies`, maxon-bin/check/declare.maxon:1373, where `resolvePolicy` already reads fields and conformances): the
  rules of 1.2. Accepted: `stopUnsettled` cleared, and the TypeEntry records `stopPolicy` (the type, at the service's own
  parameters as `atOwnParams` gives it) and `stopField` (`noPolicyField` or field + 1). Refused: `stopUnsettled` stays, so
  every reader treats the end as unknown (`awaitUnsettled`, maxon-bin/ast/policies.maxon:524) and reports no consequence.
- The only reader before the late phase is `refuseStrayUnrun` (in `declareDecl`, maxon-bin/check/functions.maxon:212), which
  already accepts any unrun body where `stopUnsettled` holds (:390). Every other reader (await errors in
  `declareMessageErrors`, E3958, E3177, E3005 and E3956 texts) runs after `resolvePolicies`. The implementer confirms with a
  grep that no other reader runs earlier.
- The two fields `stopPolicy`, `stopField` and the enum replace `discards` in the TypeEntry (cached, regenerated by
  `gate generate`), because a SENDING module lowers the behaviour and its prologue (`lowerServiceBody` at the send,
  maxon-bin/ir/services.maxon:636), so another module must read them.

### 1.4 The effects (fixed by the declaration, whatever the policy answers)

An own policy is one that may drop, even one that always answers `run`: the compiler does not read its code.

- Every await of a reply of the service fails with `serviceStopped` too: `awaitFailureOf` reads `stopMayDrop`
  (maxon-bin/check/servicemembers.maxon:416), so `X.m.awaitError`, E3177 for an interface handle (`messageDisagreement`,
  maxon-bin/check/handles.maxon:162-177) and the merged errors follow with no further change.
- Each message with a parameter that cannot be dropped has an `unrun` body: E3958 at the declaration
  (`requireNoDropOfLinears`, maxon-bin/check/services.maxon:735) and at a generic instance (maxon-bin/ast/crossing.maxon:1391),
  both by `stopMayDrop`. Any message may have one (no E3959).
- A policy may drop a message and run a later one that relied on it: the reference says it is the author's to answer for.

### 1.5 When the policy is asked (the mechanism)

**Asked once per message, at that message's start, in its behaviour's compiled prologue, on the service's thread, where
the start finds the service asked to stop.** Never by a walk of the queue at the stop.

- "Asked to stop" is the gate's existing `serviceClosed` bit, set only by a stop (`shutdownRecord`, `stopNowRecord`,
  runtime/service.maxon:656, :692), which is what `isStopRequested()` reads (`serviceIsStopRequested`, :588). So the policy
  is asked exactly for the messages whose start would see `self.handle.isStopRequested()` true.
- The race this rules out: a start that reads the gate just before the stop's compare-exchange runs its message unasked.
  That message is indistinguishable from one that was already running as the stop came, which runs to its end under every
  policy (docs/LANGUAGE_REFERENCE.md, "Stopping a Service"). A start that reads after it sees the bit (acquire), and the
  bit is final. Nothing else can make a start miss a stop that came before it.
- A stop of an `asks` service closes it as Drain does: `stopEntry` (maxon-bin/ir/handles.maxon:18-23) gives
  `rtServiceShutdown`, or `rtServiceStopSelf` where `running`, for `drains` and `asks`; `rtServiceStopNow`/`StopNowSelf` for
  `discards` alone. `serviceStoppedNow` is never set on an `asks` service, so none of its readers changes meaning:
  `stoppedAtOnce`, `serviceShedStart`'s `shedStopped` (:461), `postedStatus` (:1030), `onlyDropped` (:1039).
- Refused: reusing `serviceStoppedNow`, whose every reader means "every message is dropped". Refused: a new gate bit: the
  word has none free (flags 59-63 are used by EndStarted, Closed, Behind, Muted, StoppedNow, and 32-58 by the parked count,
  runtime/service.maxon:151-167), and none is needed.

**Two runtime entries, both called only by behaviours of an `asks` type** (rows in maxon-bin/ir/runtime_entries.tsv, Go
reference not applicable: no lock, wait or allocation):
- `rt.service.stopAsked(state address) -> bool`: whether the service of the running message has been asked to stop,
  `isClosed` of the state's record (one acquire load). Interpreter: reads the closed gate of the service's shared data
  (`closeService`, maxon-bin/interp/strands.maxon:1406).
- `rt.service.stopDropped(state address)`: called on the drop branch, before what is dropped is ended. Native: a check that
  the service is closed, `runtimeFatal` otherwise (one load on a path that runs only after a stop). Interpreter: the
  delivery was counted by the start entry, so it counts nothing again; it sets `owesUnrun` where the body runs an unrun body,
  as `stoppedAtStart` does (maxon-bin/interp/strands.maxon:1582-1588), so the exactly-once oracle checks that the unrun body
  of every dropped message ran (`noteBehaviourRan`, maxon-bin/interp/oracles.maxon:452).

**The prologue, by shape** (maxon-bin/ir/services.maxon; one helper `askStopPolicy` returns the answer word, one helper
lends the message):
1. *Sent, of a type with no shedding kind:* `rt.service.start` as today, then `stopAsked`; where true, the message is built in
   a frame area from the behaviour's argument registers, as `arrivingMessage` builds it from captures for `admit`
   (:535-549), lent to `atStop`, and the answer branches. No record holds a new word.
2. *Sent, of a type with shedding kinds:* `startShedding` as today (:1167); in its `run` block, `stopAsked`; the message is
   lent in place from the record, where case and arguments already lie at `messageOffset` (runtime/service.maxon:442).
3. *Coalesced (a pending word, `Latest`):* the box is taken from the word first (`serviceTakePending`), once; the message is
   built from the box's fields and lent; `run` hands the same box to the handler, `drop` to the unrun body or the drop.
   `dropUnhandled`, `dropArguments` and `runUnrun` (:1300-1360) take an already-taken box instead of taking it themselves.
4. *Posted:* in `lowerPostedBody`'s run path (after `postedStart` answered run), `stopAsked`; the boxed union the record
   holds is lent as it is; `drop` runs the case's unrun body where it has one (`postedCaseCall`), else drops the box.

**The receiver of `atStop`:** the field, by address where `takesSelfByAddress`, else as `fieldReceiver` gives it; for a
policy named as a type, a fresh value made by `builtinRecord` and dropped after the call, as `runShed` does (:1279-1290).
The policy type is taken at the instance by `ast.atInstance`.

**The answers:**
- `run` is exactly the message under Drain: the handler runs, its reply is answered.
- `drop` is exactly the message under Discard: `stopDropped`, then `dropUnhandled` with `serviceStoppedCaseName` and the
  kind's unrun body (maxon-bin/ir/services.maxon:1228-1236, :1300-1320): the unrun body takes the arguments or they are
  dropped, then a kept reply fails with `serviceStopped`.

### 1.6 How it meets the other mechanisms

- **A shed mark stands before the policy.** A message a shedding policy marked is not asked; it answers `busy` and runs no
  body, as under Drain (`serviceShedStart` returns the mark before anything else on a service not stopped at once,
  runtime/service.maxon:458-477). Sheds stay due after the stop, as under Drain (the due test reads `serviceBehind` and the
  queued count, :473). Reason: the mark is a decision already made about that message; asking it again would let one
  message be both shed and handled, and Drain, the other policy that runs messages at a stop, keeps the mark.
  (Discard asks the stop first because it drops everything; that order stays for Discard.)
- **A coalesced word** is asked about once, with the content it holds when its behaviour starts. A send after the stop
  that finds the word full fails `serviceStopped` with its own box back (runtime/service.maxon:387), as today.
- **Posted:** one queued ahead of the end is asked; one behind the end, or cancelled, is dropped unasked (`postedStatus`
  answers dropped before anything, runtime/service.maxon:1031), as under every policy.
- **A send that reserved before the close and links behind the end behaviour** is asked like any other (the gate is closed
  when it starts; the state is kept for it, `serviceStateEnds`, :802).
- **After `main` has returned** (a counted build after a failed test): nothing changes. `onlyDropped` is false for an
  unmarked message of an `asks` service, so it does not start, as under Drain (runtime/service.maxon:1039-1047,
  runtime/sched.maxon:519-524; interpreter maxon-bin/interp/sched.maxon:578-584). The hook is program code, and no program
  code starts then.
- **The factory** is never asked; it runs whatever stopped the service, as today.
- **Two stops:** the second finds the gate closed and does nothing; the entry is fixed per type. **A stop from inside a
  message** (`self.handle.requestStop()`, a one-shot's factory with `running: true`): the running message ends as it would,
  every later start is asked. **Messages of one turn** each pass their own prologue. **A one-shot** `_ = spawn W.f()`:
  what the factory sent itself is asked.

### 1.7 What the hook may do (soundness)

- **Keep the message:** no. It is a plain parameter, so it is lent: moving it or a payload reached through it on is E3900
  (tests/errors/policy-admit-keeps-the-arriving-message.maxon:50); changing it is E2013; it never drops it, since a
  borrower owns nothing. A message with a payload that cannot be dropped is lent like any other; the hook only reads it.
  The lowering lends a frame area or the record's words and the arguments then go on to the handler or the unrun body,
  owned as before.
- **Wait:** no (E3210, E3221 at the conformance). **Send:** to another service, queued and never slowed, since a service
  asked to stop is slowed by no receiver; to its own service, the send fails `serviceStopped` (the gate is closed); kinds
  without a policy E3957, as every requires-service requirement. **Stop:** `requestStop()` on its own service does nothing.
- **State:** `atStop` changes its receiver alone: the field, or a fresh value. A handler and an unrun body may change the
  same field (it is the service's); the hook and they never run at once, since the hook runs in the prologue on the
  service's thread before the handler is called. The same field may be both the backlog policy and the stop policy: `shed`
  and `atStop` run one after the other in one prologue, each taking the field alone. `finish` gets the field with the
  state.
- **Generic services and policies:** the field's type and a bare generic policy are taken at the instance (`atInstance`),
  the hook's instance is noted at every send and post through `sendPolicyHooks` (1.8).

### 1.8 Hooks list and tools

- `ast.sendPolicyHooks` returns the stop hook of an `asks` service for every kind (a hook now carries its policy type and
  home module, not only its kind); `notePolicies` (maxon-bin/ir/services.maxon:513) notes generic instances from it, and the
  posted body notes it too (posts note no hook today, maxon-bin/lsp/calls.maxon:380). `ast.isPolicyHook` counts `atStop`, so
  the interpreter's hook count (maxon-bin/interp/program.maxon:53) covers it.
- Language server: definition and rename of `self.field` in a service clause (maxon-bin/lsp/written.maxon:312-351 reads
  messages only), the call hierarchy where it lists `admit` and `shed`, tokens. Formatter: the clause as written.

### 1.9 Diagnostics: no new code

| code | now | becomes |
|---|---|---|
| E3947 | `has stopPolicy` takes `Drain` or `Discard` | ...or a type that implements `StopPolicy with S.Message`, named as a type or held in a field (stopPolicyTaken, maxon-bin/check/policies.maxon:258) |
| E3949 | SheddingPolicy with fields named as a type | a policy named as a type whose hook takes `self` (`shed`, `atStop`) is a `type` with no fields: state is a field, `self.field` |
| E3950 | `has backlogPolicy` reads another union | either clause |
| E3958 | stop policy `Discard` | a stop policy that may drop: `Discard` or the program's own; the message names the declared policy |
| E3959 | only a Discard service's message | Discard's or an own policy's; the Drain text and fix stay |
| E3994 | lists StopPolicy | adds `atStop` to the examples of hooks |
| E3908 | names Drain and Discard | text unchanged; the row adds "or a stop policy of its own" |
| E3018, E2013, E3016, E3210, E3221, E3957, E3900 | | serve unchanged |

`declaredServiceHeader` (maxon-bin/ast/policies.maxon:498), reader by reader: it writes the header as the declaration
writes its operand. For `asks` that is the operand's own text (`SavesOnly`, `self.closing`), read from the declaration
(`moduleDecl(...).record()`, as `headerPolicySpelling` reads it, :486-494). Its readers keep their wording:
`unendingBoundText` (maxon-bin/check/generics.maxon:1489), E3956 (maxon-bin/ast/crossing.maxon:1195,
maxon-bin/check/services.maxon:833), the no-handle E3005 (maxon-bin/check/handles.maxon:106). `messageDisagreement`'s
"since a stop of X drops the queued messages" becomes "may drop".

### 1.10 Contradiction with recorded rulings

None. Design-declaration-clauses 3.6 recorded the refusal of a program's `StopPolicy` as this step's to lift. Design-
service-ends D1a keeps the policy of the declaration; it still is, effects included. Its "Refused: always running a message
that holds an undroppable value" is about Discard; under an own policy a dropped one runs its unrun body, which E3958
requires, so "the unrun body covers the only way an accepted message is lost" still holds. #968's "no declaration is
written again" holds. This is no amendment of a model-checked design: no region rule changes, the lent message is an
ordinary borrow. The fuzz evidence Design-service-ends owes (2,000 programs per oracle per new surface, one mutation per
switch) is owed for the new surface.

## 2. Refused

- Refused: asking every queued message at the stop by a walk of the queue: records of non-shedding types hold no case
  (`addMark` returns early, maxon-bin/ir/services.maxon:1125), the walk would run program code on the stopper's thread or
  hold the service, it misses sends that link late and posted messages, and it decides before earlier messages ran.
- Refused: a `PendingView`-like view at the stop: the same, and a view lends only shedding records.
- Refused: a static hook with no state: the maintainer asked for `self.field`.
- Refused: treating a policy that always answers `run` as Drain: the compiler does not read the hook's code.
- Refused: asking shed-marked messages, or letting the stop beat the mark: section 1.6.
- Refused: asking after `main` has returned: no program code starts then.
- Refused: reusing `serviceStoppedNow`, and a new gate bit: section 1.5.
- Refused: an interface-typed field as the stop policy: section 1.2.
- Refused: `bool` as the answer: `true` reads neither as run nor as drop at the call.
- Refused: a throwing hook: a throw leaves the message neither run nor dropped.
- Refused: splitting `StopPolicy` into a marker and a deciding interface so that `Drain` stays non-generic: two names for
  one family, against the sketch's `StopPolicy with Message`.
- Refused: deciding `asks` late: unrun bodies are judged from the start of declare (3.6 "As built").
- Refused: new diagnostic codes: the existing ones say each refusal.
- Refused: the policy chosen at `spawn` (maintainer, #969 and D1a).

## 3. Sources

- **Go** (from memory; `vendor/go` is not staged here): a worker that must stop checks `ctx.Err()` or `ctx.Done()` at the
  start of each item and decides itself whether to do it; `http.Server.Shutdown` lets running work finish and serves no new
  one. Maxon adopts the per-item check at each message's start, the same instant `isStopRequested()` (#541, modelled on
  `cancelCtx.Err`, runtime/service.maxon:583-591) reads, and moves the decision out of every handler into one hook, so
  that a dropped message fails its reply and ends its values by the unrun body, which Go leaves to each worker.
- **The old compiler** (as Design-service-ends "What the sources taught" records it; not reachable in this shallow clone):
  it had only the draining end and could not drop waiting work. Nothing to adopt; Maxon departs by the maintainer's
  decision.
- **Verona** (inspirations: services are cowns, messages behaviours): a behaviour runs when its cowns are acquired; the
  decision at the behaviour's own start is Verona's shape, where a queue walk is not.
- **Erlang** `gen_server` (from memory): `terminate` sees no mailbox; leftover messages are lost unless the server drains
  them with selective receive, per message. Akka (from memory): `PoisonPill` drains, `stop` discards. Both confirm the two
  library policies; neither has a per-message policy, which Maxon adds by decision.
- **Maxon's own backlog policies** are the source this copies: hooks lent the message union, `requires service`, state in
  a field, a fresh value for a type with no fields (stdlib/services/Backlog.maxon, maxon-bin/ir/services.maxon:1261-1290).

## 4. Plan: one task, one landing

**T1. A program writes its own stop policy (#969).** `/land`: the approach is decided here. One commit, since a checker
that accepts own policies without the lowering would compile unsound programs, and the lowering has nothing to lower
without the checker. Depends on nothing.

Area: stdlib/services/Stops.maxon; maxon-bin/syntax/Maxon.g4 (typeDecl clause), maxon-bin/syntax/parser.maxon, the
formatter; maxon-bin/ast/types.maxon, maxon-bin/ast/policies.maxon, maxon-bin/ast/crossing.maxon; maxon-bin/check/policies.maxon,
check/declare.maxon, check/functions.maxon, check/servicemembers.maxon, check/services.maxon, check/handles.maxon,
check/generics.maxon (text only); maxon-bin/ir/services.maxon, ir/handles.maxon, ir/runtime_entries.tsv; runtime/service.maxon;
maxon-bin/interp/strands.maxon, interp/posted.maxon, interp/oracles.maxon (text); maxon-bin/lsp/written.maxon, lsp/calls.maxon,
lsp/tokens.maxon; maxon-bin/driver/services.maxon and the services fuzz lane; maxon-bin/diag/codes.tsv; tests; docs.

Pieces for the implementation (exclusive files; the implementer may merge them):
- A. Library: Stops.maxon (1.1). Alone.
- B. Syntax: grammar, parser, TypeDecl fields, formatter, LSP definition/rename/tokens (1.2, 1.8). Alone.
- C. Runtime and interpreter: the two entries and their mirrors (1.5). Alone.
- D. Checker: StopEnd, stopMayDrop, early and late resolution, shared E3949 predicate, readers, texts, codes.tsv (1.3,
  1.4, 1.9). After A and B.
- E. Lowering: stopEntry, the four prologues, askStopPolicy, the lent message, the box refactor, sendPolicyHooks and
  notePolicies, isPolicyHook (1.5, 1.8). After C and D.
- F. Fuzz lane: a third ending `asks` in the services lane (driver/services.maxon `DoorEndCase`, the lane's declarations),
  a policy that drops by a rule over the counted tokens, and the interpreter oracle's wording. After E.
- G. Tests and documents. After D (errors) and E (runs).

Design decisions the implementer follows: sections 1.1-1.9 as written; no new diagnostic code; no change to Drain or Discard
lowering; the shed mark before the policy; no ask after main; the receiver as `runShed` gives it.

Risks: (1) a reader of the stop policy that runs before the late phase and does not tolerate `stopUnsettled`: grep every
reader of `declaredDiscards` and `stopUnsettled`; (2) the coalesced box must be taken once on every path; (3) the
interpreter counting a dropped message twice: `stopDropped` counts nothing; (4) hook instances of a generic policy reached
only by a post; (5) cached TypeEntry layout: regenerate.

Evidence (no region-model round; no full corpora): the switches' tests below; one gadget, the `asks` ending of the services
lane, at 2,000 programs per oracle; one mutation per switch, each caught: ask nothing (`stopAsked` false), ignore the answer
(always run; always drop), ask a marked message, skip `stopDropped` (the oracle must catch the missing unrun), take the
pending box twice; the standing tests.

## 5. Seed

No renewal. maxon-bin/ and tools/ declare `has stopPolicy Drain` and use no own policy; the seed compiles them against its
own release's stdlib, where `Drain` is the old type, and the new stage compiles them against the new stdlib, where a bare
`Drain` is its declaration (clauseOperand, maxon-bin/check/policies.maxon:40-41). The grammar change adds an alternative
that maxon-bin's sources do not use.

## 6. Acceptance cases

Every case with a service ends `// unsupported-targets: wasm32-wasi`, and is held by self-sends made before the message's
own `self.handle.requestStop()`, or by a rendezvous (`// with: rendezvous`, as
tests/run/a-discarding-service-s-stop-drops-what-waits-and-fails-each-reply.maxon), never by timing.

Run (tests/run/):
1. `a-service-s-own-stop-policy-runs-its-saves-and-drops-its-progress.maxon`: the worked example of section 8a; saves queued
   at the stop run in order, progress updates run their unrun bodies, finish after all.
2. `a-reply-of-a-message-an-own-stop-policy-drops-fails-with-service-stopped.maxon`: rendezvous-held; main keeps replies of a
   save and a progress queued behind the held message; the save's await gives its value, the progress's fails
   `serviceStopped`.
3. `two-instances-of-a-service-end-as-the-policy-their-factory-set-in-a-field.maxon`: section 8b; `has stopPolicy
   self.closing`, two instances, one keeps progress, one drops it; a handler changes the field before the stop; `finish`
   prints the policy's count of asks.
4. `an-own-stop-policy-is-asked-only-about-messages-that-start-after-the-stop.maxon`: the message that asks for the stop and
   those before it are not asked; the count of asks equals the messages queued behind it.
5. `a-message-an-own-stop-policy-drops-ends-its-token-in-its-unrun-body.maxon`: a Token with a destructor; dropped ones run
   their unrun bodies once, in order; run ones end it in the handler.
6. `an-own-stop-policy-never-sees-a-message-its-backlog-policy-shed.maxon`: DropOldest with more than a turn of self-sends
   before the stop (the due test reads the queued count, runtime/service.maxon:473); marked messages answer busy and are
   not counted by the policy; the rest are asked.
7. `an-own-stop-policy-is-asked-once-about-a-coalesced-message.maxon`: a `Latest` kind; its word is asked once, with its
   newest content. If self-sends do not reach `admit`, the implementer holds the service with a rendezvous and sends from main.
8. `a-posted-message-queued-at-a-stop-is-asked-by-the-own-stop-policy.maxon`: a posted message ahead of the end is asked
   (run or unrun per answer); one posted behind the end is dropped unasked.
9. `one-field-is-the-backlog-policy-and-the-stop-policy-of-its-service.maxon`: a type implementing SheddingPolicy and
   StopPolicy in one field; both hooks change it; finish reads both counts.
10. `a-generic-service-with-an-own-stop-policy-drops-at-its-instance.maxon`.

Errors (tests/errors/):
11. `every-await-of-a-service-with-its-own-stop-policy-fails-with-service-stopped.maxon`: a policy that always answers run;
    a match on the await error without `serviceStopped` is refused as for Discard (tests/errors/stops-now-await-handles-service-stopped.maxon).
12. `a-message-of-a-service-with-its-own-stop-policy-that-takes-a-value-that-cannot-be-dropped-needs-an-unrun-body.maxon`: E3958; plus a generic instance.
13. `an-own-stop-policy-may-not-wait-on-another-party.maxon`: E3210 (mirror of policy-shed-may-not-wait-on-another-party).
14. `an-own-stop-policy-keeps-no-message-it-is-lent.maxon`: E3900.
15. `an-own-stop-policy-with-state-is-a-field-of-its-service.maxon`: E3949 for a type with fields, and for an enum, named as a type.
16. `an-own-stop-policy-in-a-field-the-service-lacks-or-that-holds-no-policy.maxon`: E3018, E3947.
17. `an-own-stop-policy-that-changes-itself-is-held-in-a-var-field.maxon`: E2013 with the fix.
18. `an-own-stop-policy-reads-its-own-service-s-messages.maxon`: E3950.
19. `an-interface-is-no-stop-policy.maxon`: E3947, as type and as field type.
20. `an-own-stop-policy-throws-nothing.maxon`: E3016.
21. An extension that adds `atStop`: added to the E3994 cases in specs/services.md:2851-3040.
Rewritten: tests/errors/a-service-s-stop-policy-is-drain-or-discard-of-the-library.maxon (becomes
`a-stop-policy-is-a-type-that-implements-stop-policy-with-its-service-s-messages.maxon`: `Saves implements StopPolicy` with
no `with`, `Latest`, a tuple: E3947 with the new text) and tests/errors/a-program-s-own-drain-is-no-stop-policy.maxon (an own
`Drain` that does not implement `StopPolicy with S.Message` is no stop policy; one that does is an own policy, and the
advice to write `stdlib.Drain` stays). An unrun body on a message of an own-policy service is accepted (case 1).
Language server: definition and rename of the field in `has stopPolicy self.closing`; hover of an own policy.
Unit: `rt.service.stopAsked`/`stopDropped` mirrors in the interpreter's entry checks; parser and format cases of the clause.

## 7. Approval

**Needs the maintainer's approval (new names, one line for the label):** the interface's requirement name, the answer
type and its cases, and `Drain`/`Discard` becoming `uses Message` types. My choice first, ONE alternative each:
- requirement: `atStop(mutates self, message Message)`; alternative `onStop`.
- answer type: `StopDecision`; alternative `StopAnswer`.
- cases: `run` and `drop` (the verbs the reference already uses: "Drain runs them", "a stop drops the message");
  alternative `drain` and `discard` (named for the library policy whose treatment the message gets).
Settled (the maintainer's decision, or by this ruling): `has stopPolicy self.field`; asked at each message's start after the
stop; the effects; the mark before the policy; no new code; one landing; no seed renewal.

## 8. Worked examples (syntax checked against tests/run/service-policy-a-program-writes-its-own.maxon,
service-policy-a-program-sheds-with-state.maxon, a-discarding-service-runs-the-unrun-body-of-each-message-its-end-drops-once-and-in-order.maxon;
the no-payload arm `go gives` is assumed by analogy with enum arms; the implementer compiles both)

### 8a. Stateless, named as a type

```maxon
// A Store's own stop policy runs the saves queued at a stop and drops its progress updates. go sends the others to its own
// service and asks for the end, so each waits at the stop.
// schedules: 6
//> saved 1
//> saved 2
//> finished: 2 saved, 2 updates dropped
typealias Percent = int(0 to 100)
typealias Tally = int(0 to 1000000)

type SavesOnly implements StopPolicy with Store.Message
	function atStop(mutates self, message Store.Message) returns StopDecision
		return match message 'm'
			save(_) gives StopDecision.run
			progress(_) gives StopDecision.drop
			go gives StopDecision.drop
		end 'm'
	end 'atStop'
end 'SavesOnly'

service Store implements Ends has stopPolicy SavesOnly
	var saved as Tally
	var dropped as Tally

	static function create() returns Self
		return Self{saved: 0, dropped: 0}
	end 'create'

	export function go()
		try self.handle.save(1) otherwise ignore
		try self.handle.progress(50) otherwise ignore
		try self.handle.save(2) otherwise ignore
		try self.handle.progress(100) otherwise ignore
		self.handle.requestStop()
	end 'go'

	export function save(mutates self, id Tally)
		self.saved = try self.saved + 1 otherwise 0
		print("saved {id}\n")
	end 'save'

	export function progress(mutates self, done Percent)
		print("progress {done}\n")
	end 'progress' unrun 'dropped'
		self.dropped = try self.dropped + 1 otherwise 0
	end 'dropped'

	function finish(consumes self)
		print("finished: {self.saved} saved, {self.dropped} updates dropped\n")
	end 'finish'
end 'Store'

function main() returns ExitCode
	let store = spawn Store.create()
	try store.go() otherwise panic("a running service takes the send")
	await store.stopped()
	store.stop()
	return 0
end 'main'

// unsupported-targets: wasm32-wasi
```

### 8b. State in a field, and a value that cannot be dropped

```maxon
// The policy is a field that the factory sets, so two Stores end differently; archive takes a Token, which a dropped
// message ends in its unrun body.
// schedules: 6
//> keeping: saved 1, progress 50, archived 7, finished after 3 asks
//> closing: saved 1, token 7 ended unrun, finished after 3 asks
typealias Percent = int(0 to 100)
typealias Tally = int(0 to 1000000)

type Token
	let id as Tally

	static function make(id Tally) returns Self
		return Self{id: id}
	end 'make'

	function end(destructs self)
	end 'end'
end 'Token'

type Closing implements StopPolicy with Store.Message
	var keepAll as bool
	var asked as Tally

	static function create(keepAll bool) returns Self
		return Self{keepAll: keepAll, asked: 0}
	end 'create'

	function atStop(mutates self, message Store.Message) returns StopDecision
		self.asked = try self.asked + 1 otherwise 0
		return match message 'm'
			save(_) gives StopDecision.run
			progress(_) gives StopDecision.run if self.keepAll else StopDecision.drop
			archive(_) gives StopDecision.run if self.keepAll else StopDecision.drop
			go gives StopDecision.drop
		end 'm'
	end 'atStop'
end 'Closing'

service Store implements Ends has stopPolicy self.closing
	var closing as Closing
	var log as String

	static function create(keepAll bool) returns Self
		return Self{closing: Closing.create(keepAll), log: ""}
	end 'create'

	export function go()
		try self.handle.save(1) otherwise ignore
		try self.handle.progress(50) otherwise ignore
		try self.handle.archive(Token.make(7)) otherwise (e) 'unsent'
			match consumes e 'why'
				serviceStopped(token) then token.end()
				cancelled(token) then token.end()
			end 'why'
		end 'unsent'
		self.handle.requestStop()
	end 'go'

	export function save(mutates self, id Tally)
		self.log = "{self.log}saved {id}, "
	end 'save'

	export function progress(mutates self, done Percent)
		self.log = "{self.log}progress {done}, "
	end 'progress'

	export function archive(mutates self, consumes token Token)
		self.log = "{self.log}archived {token.id}, "
		token.end()
	end 'archive' unrun 'dropped'
		self.log = "{self.log}token {token.id} ended unrun, "
		token.end()
	end 'dropped'

	function finish(consumes self)
		print("{self.log}finished after {self.closing.asked} asks\n")
	end 'finish'
end 'Store'

function run(keepAll bool, name String)
	let store = spawn Store.create(keepAll)
	print("{name}: ")
	try store.go() otherwise panic("a running service takes the send")
	await store.stopped()
	store.stop()
end 'run'

function main() returns ExitCode
	run(true, name: "keeping")
	run(false, name: "closing")
	return 0
end 'main'

// unsupported-targets: wasm32-wasi
```

(`progress` has no unrun body: its parameter can be dropped, so none is required; the implementer adjusts the expected lines
to what `print` order gives, and the `go` mutating `self.log` is not needed since go only sends.)

## 9. What the record must say

- #969 (to be labelled `design`): this ruling, sections 1, 2 and 7.
- Wiki Design-service-ends: D1a's sentence "A policy that a program writes itself ... is maxon-lang/maxon#969" gains
  "decided: see 'Own stop policies'"; a new section "Own stop policies (#969)" with 1.1-1.7 and the Refused list; STATUS
  line amended when it lands. Design-declaration-clauses 3.6: "#969 lifted the refusal: LANDED <sha>".
- Documents in the commit (the documents that name a stop policy): docs/LANGUAGE_REFERENCE.md (clause table :110, "Stopping a Service"
  :7333-7350 with a third policy and the hook's rules, "The Unrun Body" :7406-7458, await errors :7496-7498);
  docs/STDLIB_REFERENCE.md :8519-8539 (StopPolicy with its requirement, StopDecision, Drain and Discard rows);
  docs/SUBSET.md "Stops", "How a service ends", "The unrun body"; docs/BNF_SYNTAX.md :81-82, :186-202, :270-281;
  docs/DIFFERENCES.md :254-260, :326, :2119; the BUILTINS row behind docs/BUILTINS_gen.md:370; docs/WRITING_MAXON_CODE.md
  :1544, :1582, :1593; docs/BEST_PRACTICES.md :1165; docs/QUICK_REFERENCE.md :1513-1551; docs/MEMORY_MANAGEMENT.md :314;
  docs/COMPILER.md :7009-7047; maxon-bin/diag/codes.tsv rows of 1.9; stdlib/services/Stops.maxon's comments; RELEASE_NOTES.md,
  the stop-policy entry under Unreleased (no `Fix:`, nothing released changes); then `gate site`.

## 10. Assumed without reading, or not verified

- That `type X implements StopPolicy` with no `with` gives a generic-arity error and not a crash.
- That an implementation without `mutates` meets the requirement (read in witnessMatches, not compiled).
- That an enum or union shedding policy named as a type reaches `builtinRecord` (suspected defect, section 0).
- That self-sends reach `admit` of `Latest` (case 7 has a fallback).
- That no reader of the stop policy other than `refuseStrayUnrun` runs before `resolvePolicies` (risk 1).
- Go, Erlang, Akka and the old compiler: from memory or from Design-service-ends, not from source.
