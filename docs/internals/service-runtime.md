---
title: Service Runtime
description: How a service runs - the service record and table, a message as a behaviour, the request chain, the gate word, the turn, slowed senders, stops, and the end of a program.
sidebar:
  order: 9
---

What a service means for a user is in [Services](../LANGUAGE_REFERENCE.md#services--spawn) and in `docs/SUBSET.md`
("Services", "Backlog policies", "Stops"). This page is the map of the runtime underneath: which record holds a service,
how a send reaches it, who runs its messages and when it ends.

## What a service is

A service is a **cown** of Verona's behaviour-oriented concurrency (Cheeseman et al., OOPSLA 2023): a record that holds the
service's state, and the one kind of cown there is. Each message is a **behaviour** on that one cown. A behaviour holds its
service from the moment it is at the head of the service's queue until its thunk releases it, so two messages of one service
never run at once, preempted or not; messages to different services run in parallel. No green thread belongs to a service:
an idle service holds none, and a busy one holds the one that runs its current turn.

| File | What it holds |
| --- | --- |
| `maxon-bin/ir/services.maxon` | What `spawn`, a send, a reply and a stop lower to: the `when queued body service [%record] captures [...]` instruction, the reserve before it, the `when parked` of a task that waits and the failure blocks |
| `maxon-bin/backend` (`emitWhen`, `emitBehaviourThunk`) | The behaviour's record and its thunk |
| `runtime/mailbox.maxon` | The queue: `serviceAcquire`, which queues a behaviour, and `releaseService`, which hands the service on |
| `runtime/service.maxon` | The gate, the start and release of a behaviour, slowed senders, backlog policies, shedding, stops, watches of a stop, posted messages |
| `runtime/servicetable.maxon` | The service table: records, handles, the grace period, completion |
| `runtime/green.maxon`, `runtime/sched.maxon` | The green thread a behaviour runs on (`runTurn`) and the run queues |
| `runtime/deadlock.maxon`, `runtime/quiesce.maxon` | The scheduler's deadlock and `Scheduler.quiesce` |

The layouts of the records are rows of `maxon-bin/backend/abi.tsv` (`service*Offset`, `behaviour*Offset`, `request*Offset`).

## The service record and the table

Every service's record comes from the service table. A **handle** is one word: the record's index in the table and its
generation above it, never the record's address. The table is type-stable (its segments never go back to the heap), so a
record's address is a service's record for the life of the process, and a handle whose generation is not the record's names
a service that has ended: a send through it fails `serviceStopped`, a watch of it is given at once, a stop does nothing. A
freed record is reused only after a grace period, once every processor has passed a scheduling point since the free, since a
sender reads the record and compares the generation in runtime code with no park between.

Each processor keeps records of its own and moves them from and to the table a batch at a time, as Go's `gfget` and
`gfput` do dead goroutines (the header of `runtime/servicetable.maxon`).

| Word | Holds |
| --- | --- |
| `serviceCountOffset` | The holds that keep the record: the service's life hold, one for the behaviour that runs or is runnable, and one for each posted record that is not queued yet |
| `serviceTailOffset` | The newest request slot queued on the service, or 0 when the service is idle |
| `serviceEndingOffset` | The service's `Ends` finish, or 0 (`serviceBatchOffset` once the record is freed) |
| `serviceStateOffset` | The state, which a behaviour is given the address of |
| `serviceGateOffset` | The gate word (below) |
| `serviceHandleOffset` | The service's own handle |
| `serviceHandledOffset` | How many of its messages have started |
| `serviceReleaseAtOffset`, `serviceMutedOffset`, `serviceRingServicesOffset`, `serviceWaitOffset`, `serviceLinkOffset`, `serviceMarkOffset`, `serviceOnOffset`, `serviceHoldsOffset`, `serviceDrainToOffset`, `serviceKeptOffset`, `serviceMostOffset` | Slowed senders and muting (below) |
| `serviceArmedOffset`, `servicePostedOffset`, `serviceSpareOffset` | Posted messages (below) |
| `serviceWatchesOffset`, `serviceWatchLockOffset` | The watches of the service's stop that nothing has taken, and their lock (below) |
| `serviceChildrenOffset`, `serviceParentOffset` | Completion: the services this one ended as their owner that have not completed |
| `servicePendingOffset` | The pending words of the kinds of a coalescing policy |

A service **completes** once it has ended itself and every service it ended as their owner has completed; then its
generation steps, the watches of its stop are given and its parent's count steps down. An owner's `stop()`, `stopped()` and
`notifyStopped` come only after that. The record goes back to the table once it has completed and its last drop, which is
always a behaviour thunk's in compiled code that knows the state's type, has run.

A **watch** of a stop is on the list of the service it watches until one taker takes it off under that service's watches'
lock: the service's completion, which gives its watches in the order they were made; the cancel of a `stopped()` promise; or,
for a `notifyStopped` watch, the end of the service it tells, whose armed list holds its record ("Posted messages"). So an end
and a cancel look at their own watches alone. The lock of an armed list is taken before the lock of a service's watches, and
no lock is taken under the latter.

An owner's end makes the service whose code runs it the parent (`serviceAdopt`). The child may end itself at the same moment,
and the word that holds its parent is, once it has completed, the link of the lists of freed records. So the adoption first counts
itself in the child's `serviceChildrenOffset`, by a compare-exchange that fails once the child has completed, and writes nothing
before it. While it is counted the child cannot complete: the adoption steps the parent's count, writes the parent, and takes its
own count off in the step that sets `serviceParented`, completing the child where nothing else was left.

## A message is a behaviour

A send lowers to two steps. First it takes a **place** in the mailbox, `rt.service.reserve` (`serviceReserve`), a
compare-exchange of the gate that fails with `SendError` once the service is closed, dropping the arguments. It gives the service's
record, and one comparison with `sendRecordFloor` tells that from every other answer. Then the `when` instruction allocates the
behaviour's **record**: the run queue's link, `run` (the address of the thunk), a request slot `{service, next, owner}`, the
service, then the captures, each in the bytes of its type, which move into it, and queues it (`serviceAcquire`).

Where a task has to wait, its place is taken parked and the reserve answers `sendWaits` in place of the record. Off the straight path
the send then asks `rt.service.waitedOn` for the service, makes the same record by a second `when`, of the same body, and waits
with it (`servicePark`). Whoever lets the task go has queued the record, so the task only goes on, and the send ends as any
other does. A send that is cancelled before that, or that a cancelled coroutine makes, gives its place back and fails with
`SendError.cancelled`: the runtime frees the record and drops nothing it holds, since the arguments are the
sender's still, and the sender ends the cell of the reply, which no behaviour will give.

A reply is a cell shaped like an awaited green thread that the behaviour finishes with what the handler gave,
so an await of a reply is an await of a coroutine.

A spawn whose factory cannot throw runs it as the service's first behaviour, which stores the state; one whose factory throws
calls it where the spawn is, and the service starts with what it made.

## The request chain

The behaviours waiting on a service are a chain of their request slots, an MCS queue with no lock word, the newest at the
service's tail.

- `serviceAcquire` fills in the record's slot and exchanges it into the tail. When the tail was 0 the service was idle: the
  behaviour takes its hold on the service and is pushed on a run queue. Otherwise it stores its slot into the old tail's
  `next` with a store-release.
- A behaviour's thunk calls the body with the address of the state and the captures, then `behaviourRelease`, then frees the
  record. It drops the behaviour's hold on the service where the release did not pass it on (`releaseHolds`).
- `releaseService` follows `next` with a load-acquire. When no slot is linked it sets the tail back to 0 by a compare-exchange
  from its own slot; when that fails, a sender has exchanged itself in and is about to link, so it spins for the link. The
  compare-exchange and a concurrent acquire's exchange are locked operations on one word, so exactly one of them wins.
- The hold on the service goes to the next behaviour with the service (`releasePassed`), so a service that runs through its
  queue steps no count, and the drop that ends a service is the one after the last behaviour that names it. Another thread may
  end the service at once, so nothing on the releaser's side touches it after. The thunk of a posted message parks its record on
  the service, so its release takes a hold for the next behaviour and leaves it its own.
- Messages one thread sends to one service run in the order it sent them.

## The gate word

`serviceGateOffset` packs the mailbox's admission state into one word, so a decision and its update are one compare-exchange.

| Bits | Name | Meaning |
| --- | --- | --- |
| 63 | `serviceEndStarted` | With `serviceClosed`: the behaviour that ends the state has started, so what starts from then on was queued behind the end |
| 62 | `serviceClosed` | The service has been asked to stop; later sends fail `serviceStopped` |
| 61 | `serviceBehind` | A turn ended at `turnBehaviours` with more than `slackLine` (32) messages left, sent and posted, until a start leaves that many or fewer; or the service drains on while it is listed on another, until such a start once it is listed on none, or an empty queue |
| 60 | `serviceMuted` | A message of the service waits, its release kept, on a service it sent to |
| 59 | `serviceStoppedNow` | With `serviceClosed`: the queued messages are not handled, as a `Discard` stop has it |
| 32 to 58 | `serviceParked` | The places of slowed tasks whose messages are not queued: while there is one, another task has only its share |
| 0 to 31 | `serviceQueued` | Places taken and not yet started |

A mailbox has no capacity. A place counts a sent message from its reservation until its behaviour starts
(`serviceStart`, which gives the place back and steps `serviceHandledOffset`). Posted messages and a factory's behaviour take
no place; the behaviour that a stop queues takes its place in the stop's own exchange (below).

## The turn

A runnable behaviour runs on a green thread of the behaviour kind. After it, `runTurn` runs on the same green thread the
behaviours that the releases hand to it (`handOn`), so the messages queued on a busy service run one after another with no
run queue, no switch and no other green thread between them. A turn is at most `turnBehaviours` (64) behaviours; it ends
sooner when the system monitor has asked the green thread to stop, or when a behaviour made a coroutine whose strand the green
thread now roots. The behaviour handed on then goes to the tail of the processor's run queue, behind what waited meanwhile,
and a turn that ended at 64 with more than `slackLine` messages left marks the service behind. A behaviour may be preempted or park,
holding only its own service.

Runtime code is never stopped by the monitor or a signal: a preemption that finds a green thread there asks, and has it stop
once the call has returned to the program (docs/COMPILER.md, "Green threads"). So the stretches that read a record and compare-exchange its words, and the spin for a
link in `releaseService`, never wait on a stopped green thread.

## Slowed senders

The runtime slows the senders of a service that falls behind, as Pony's runtime does, so overload moves upstream and no
program chooses a number. `runtime/service.maxon`'s header carries the rules, their bounds in messages and the argument that
muting never stops the program; in short:

- A send is slowed when the word it took its place with holds a flag below `serviceClosed`, or `slowingLine` (64) places
  besides the parked ones (`slowsAt`). A word under `slowingLine` holds neither, so one comparison lets a send to a service
  that is not behind through.
- A slowed **task** (a green thread that works for no service: `main`, its coroutines and the helpers of its loops) parks at
  the send with its place taken and its message made (`servicePark`), until the receiver lets it go. Whoever lets it go queues the message
  under the list's lock and takes the place off the parked ones (`queueParked`), and the task only goes on, as a sender of a Go channel does
  once the receiver has moved its value into the buffer. A parked place, whose message is not queued, is in no length and in no mark.
- While a place is parked, any other task has a **share** (the one in force, above the count in `serviceRingServicesOffset`): `shareNanos` (2 us) of the receiver's time in messages, by
  the receiver's speed, from one up, and no limit (`noShare`) from `fullShare` (33) on. A task counts what it sends beside others in its own
  record (`greenSentOffset`), one count for all services, from 1 as any lets it go, since the count bounds how long a task that runs sends
  before it waits, and one that has sent its share parks as a slowed task does, though the receiver is not
  behind. It decides again under the list's lock (`waitsItsTurn`) and goes on where the share has room, no other waits, or the mailbox holds
  no message: no start would let it go there. A send under `slowingLine` with no place parked reads none of this. A release measures the
  speed (`shareMeasured`), which reads the clock once in `slackLine` starts, or in `quickStarts` (256) while there is no limit.
  `underLoad()` and the policies (`serviceTryReserve`) see nothing of a share, and a list that holds a service gives none.
- A list of tasks alone goes at a **pace**, the oldest first, so that each finds room for its share. A start that leaves
  `slackLine` messages, that passes the oldest's mark (the count of started messages once those ahead of it have) or that reaches the
  release point (`serviceReleaseAtOffset`) decides under the list's lock (`startPasses`, `takeProgress`), and so does the release that
  empties the queue (`caughtUpIfSlowing`), which lets one go and has it run next on its processor. A start lets as many go, in one batch, as fill
  the pace by their shares (`roomLeaves`), each with an equal part of it where too few wait. Each release sets the pace of the next
  (`tasksLeave`, `servicePaceOffset`), before which no start lets a task go, though it leaves `slackLine` again, but one by which a service that
  fell behind since catches up. The tasks that a start lets go with a share of more than a message are readied on its own
  processor (`tasksGoHere`) while no other processor is idle, so that they run at its turn's end before it goes on; others go on the global run queue. A list that holds a service goes by the marks: every entry whose mark a start has passed, and all at an empty queue.
- The tasks of an idle service are a chain: the message of the one let go, queued as it goes, lets the next go, whether or not the first has
  run by then. A task hands on the rest of a mute's list that it carries before it waits for its strand (`parkAtSend`).
  A coroutine or a loop's helper of a message works for the message's service, however deeply nested: `messageOf` goes up
  from it to the thread that runs the message.
- A slowed **service** is listed on each receiver that is behind and that it sends to, and **muted** at the end of its handler until all of them have
  let it go (ponyc's `ponyint_sched_mute` and `ponyint_sched_unmute_senders`): its behaviour's release is kept (`serviceKeptOffset`), so
  it holds its record and runs no next message, and no handler ever waits. Its unmute resumes the release
  (`behaviourResumed`). A listed service that slows its own senders or has some on its list drains on before
  it is muted (`drainsOn`): it is made behind and then notes how many messages will have started once those it holds have (`serviceDrainToOffset`,
  `drainLeft`), and is muted at that count, whatever is queued then. So it passes on no refill, though timers and sockets post to it, and no start lets its
  own senders go meanwhile. The count stands where the receiver lets the service go and it is listed again, and any mute spends it. A listed service
  that sends to its receiver again has its mark raised where it stands on the list, and the start that comes to it puts it at the end (`raisedGoBack`), so
  one listed behind it goes at its own mark. Where several
  entries go at once, a turn's worth at a time goes onto the global run queue in one batch (`unmuteFrom`).
- Its entry on the first ring is its own record, and on each further one a **hold** (`holdFor`): a box laid out as the record's words from
  `serviceLinkOffset` to `serviceOnOffset`, which a ring reads alike. The holds are on a list of the service's own (`serviceHoldsOffset`) that only
  grows, one that is on no ring is used again, and all are freed as the record is reused, past the grace period, with its pending words. A service has
  at most as many as the slowed sends of one listing. `serviceWaitOffset` counts the entries and has `waitMuted` above them while the service is
  muted. Whoever takes an entry off a ring clears its `serviceOnOffset` and then steps the count down, and the one step that leaves `waitMuted` alone
  unmutes the service (`entriesLeave`).
- A **closed** service is slowed by no receiver. The stop takes it off the list of each receiver that holds it and so unmutes
  it (`letGoOfReceiver`), and a send of it lists it nowhere. A stop may also come between that send's look at the gate and
  its listing, where the stop finds it on no list: a release therefore reads the gate once it has offered its record
  (`keepsRelease`). The stop exchanges the gate and then reads the entries, the release adds to the wait word and then
  reads the gate, so one of the two sees the other.
- A type's backlog policies (`has backlogPolicy`) decide what a send does while its service is behind: queue, refuse, discard, replace
  the pending message of a coalescing kind, or let a shedding policy drop queued messages as a message starts.

## Stops

A service ends as its stop policy says, whoever asks (`docs/SUBSET.md`, "How a service ends"), so
the compiled code picks the entry from the service's type. A `Drain` stop sets `serviceClosed` once and, in
the same exchange, takes the place of the behaviour that ends the state (`stopReserved`): the messages queued before it
still run, and the service has not ended until that behaviour has started. A `Discard` stop closes it the same
way and sets `serviceStoppedNow`: each queued behaviour still runs its thunk, in order, but instead of the handler it drops
what it holds, or runs the message's unrun body, and fails its reply's await with `serviceStopped`. A state type that
implements `Ends` has its finish called in place of the state's drop.

A service with a stop policy of the program's own closes as a `Drain` one does, and each behaviour decides as it starts:
`rt.service.stopAsked` reads `serviceClosed`, and where it is set the message is lent to the policy's `atStop`. A dropped
one calls `rt.service.stopDropped`, which ends the program unless the service is closed, and then does what a `Discard`
behaviour does. A message that a shedding policy marked is not asked.

Every stop lets go at once every sender the service slows (`letSendersGo`), and the service itself where receivers slow
it (`letGoOfReceiver`, "Slowed senders"). Nothing slows it from then on, so what it still sends is queued, once each and
in order, and its end waits only for its own work and for the services it stopped as their owner.

An owner's `stop()` is three steps. `rt.service.adopt` (`serviceAdopt`) makes the service whose code runs, if any, the
parent of the owner's service, and says whether one did; the stop follows; and where no service took the child, in a task,
the caller watches the service's end and awaits it, which no cancel ends. A one-shot does the same, and `requestStop()`
is the stop alone.

`self.handle` names the service that the running thread works for, with no check that the state it is read on is that
service's: the compiler refuses every program in which it is not (E3972 and its companions,
"A service's state" in `docs/SUBSET.md`). A state that a throwing factory makes, and may throw, is in the task that spawns it,
where no service works: `self.handle` panics there.

## Posted messages

A posted message is a behaviour that no send queued and no sender awaits: the runtime queues it once what it waits for comes,
a timer, a socket's readiness, an interrupt, a process's end or a watched service's end. Its record holds a hold on its
service, it takes no place in the gate and is never slowed, and the service's armed list lets its end take every arm back. A
posted message's start (`servicePostedStart`) gives one of three answers. It is **dropped** where the record was marked
cancelled (a cancel, a reset, a re-arm, a closed socket, or an arm the service's end took back) or where it comes behind the
end (`endStarted`: the behaviour that ends the state has started, which its own start marks in the gate, `serviceEndStart`). The
gate's places do not tell: a send that took its place before the close may queue its message behind the end, and that message
runs, or runs its unrun body, on the state, which the last of them ends.
Else it runs its **unrun body** where the service was stopped at once, so that it was queued ahead of the end, and else it
runs its **handler**. Cancelled is asked first, so a body that cancels the timer of a tick further back means that tick runs
nothing. A dropped one runs its thunk all the same, which drops what it holds.

## How a program ends

When `main` returns the process ends on the thread that ran it, as Go's does: every other green thread, behaviour and timer is
cut off where it is and no service's finish runs. An owner is never dropped (`E3919`), so `main` ends each owner it holds
with `stop()`, which waits for the service's end, before it returns. In a build given `--count-allocations`
the return of `main` stops the start of any message instead, and the entry goes on once the end of the program is decided: a behaviour
or green thread still live then (queued, parked or sleeping) is reported with how many and the exit is 99, and otherwise the
leak check counts the boxes left (docs/COMPILER.md, "Counting allocations").

Green threads that can never run again before `main` returns, with no timer or wait on an event pending, are the scheduler's
deadlock, Go's fatal error and exit code 2 (`runtime/deadlock.maxon`, Go's `checkdead`); the same finding with a green thread in
`Scheduler.quiesce` answers it with the count of what is live.

## Where to look when it breaks

The programs are in `tools/stress/`; `probes multicore` builds them with the leak check and runs each at several processor
counts (`tools/probes/README.md`).

- A message handled twice, or never: the gate's count and the start that gives the place back. `cown-close-race-torture`
  races a stop against a burst and checks that the victim ran every message a send accepted.
- A send delivered out of order: the tail exchange and the `next` link. `cown-handoff-torture` checks each sender's order.
- One service starving another at one processor: the turn of 64 and the run queue after it. The spec case
  `a-service-yields-its-processor-after-a-batch` (`specs/services.md`) pins it.
- A lost step of a hold or a count across threads: `service-torture` (one sender, twelve services) and
  `service-fanin-torture` (twelve senders, one service), whose exit code is the leak check's.
- A behaviour's coroutine left behind on a service's green thread: `service-async-strand-torture`.
