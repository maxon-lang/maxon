---
title: Debug Stream
description: The shared-memory event ring a --debugstream build writes and maxon monitor reads — its wire format, producer and consumer.
sidebar:
  order: 5
---

A program built with `--debugstream` writes events into a shared-memory ring that `maxon monitor` reads while
the program runs. What the flags and the command do for a user is under
[Commands](../CLI_REFERENCE.md#commands).

## The wire format

The format is frozen: the producer and the consumer are compiled separately and must agree byte for byte.
The producer's constants live in `runtime/debugstream.maxon`, the consumer's decoder and constants live in
`maxon-bin/debugger/stream.maxon`, and compile-time lowering lives in `maxon-bin/ir/debugstream.maxon`.
The schema version is 2.

**Segment.** A 128-byte header, a 2 MiB ring and a 64 KiB reserve that nothing writes, kept so both sides map
the same length (2,162,816 bytes total). An entry at absolute cursor position `c` lives at
`base + 128 + (c & (ringSize - 1))`.

| Offset | Header field |
| --- | --- |
| 0 | magic, `0x4D58444253545200` |
| 8 | schema version the monitor expects |
| 16 | ring size |
| 24 | write cursor (absolute; never wraps) |
| 32 | read cursor |
| 40 | flags: bit 0 is "producer alive" |
| 48 (`0x30`) | producer claim: 0 until the one process that writes this ring sets it to 1 |
| 56 | start timestamp, in monotonic milliseconds (`monotonicNanos() / 1_000_000`) |
| 64, 72 | total and dropped events |
| 96 | peak ring use |
| 104 | schema version the producer announces |

**Entry header**, one 64-bit word: bits 0–7 the event type, 8–15 flags (bit 8 of the word is *committed*),
16–31 the entry's total size in bytes, 8-aligned, and 32–63 milliseconds since the start timestamp. An entry
never straddles the ring's end; the producer fills the tail with a padding entry (type 255), born committed.

The ring carries the log family (`0x60`–`0x63`). Every entry carries the green thread id at offset 8, the
processor id at offset 16, and a packed 64-bit fields word at offset 24:

| Code | Event | Size | Fields word and payload |
| --- | --- | --- | --- |
| `0x60` | phase begin | 32 bytes | 16-bit `nameId` (bits 0–15) and 32-bit `unitId` (bits 32–63) |
| `0x61` | phase end | 32 bytes | 16-bit `nameId` (bits 0–15) and 32-bit `unitId` (bits 32–63) |
| `0x62` | event | 48 bytes | `category` (0–7), `level` (8–15), `nameId` (16–31), `unitId` (32–63); `arg0` at offset 32 and `arg1` at offset 40 |
| `0x63` | text | 32 + 8-aligned text bytes (max 65,496 bytes) | `category` (0–7), `level` (8–15), 16-bit byte length (16–31), `unitId` (32–63); UTF-8 text at offset 32 |

The 16-bit `nameId` field bounds the name table below to 65,535 entries.

## Names

Names travel in the executable, not the ring. `__DebugStream.nameId("…")` is interned at compile time by the
checker (`c.nameIds.idOf` in `maxon-bin/check/debugstream.maxon`); `maxon-bin/ir/debugstream.maxon` lowers it
to a constant and builds the `MXDS_STRS` table (`debugStreamNameBlob`: magic, NUL, 16-bit count and
length-prefixed strings; index 0 means "no name"), which is written into the entry unit's data and kept alive
by the entry stub (`keepDebugStreamNames` in `maxon-bin/backend/start.maxon`). The monitor reads this table
from the executable it launched (`traceNamesOf` and `traceNamesIn` in `maxon-bin/debugger/stream.maxon`).

## The producer

A build carries the producer whenever `--debugstream` is passed (`p.debugStream` in
`maxon-bin/ir/debugstream.maxon`). It stays dark until the first `__DebugStream` call runs `dsBase()` and
`dsAttach()` (`runtime/debugstream.maxon`), synchronized through `schedDebugStreamOffset`. `dsAttach` adopts
the shared-memory segment named by `MAXON_DEBUGSTREAM`, checks the magic, announces `dsSchemaVersion` at
offset 104 before checking the monitor's version at offset 8, wins the claim compare-and-swap from 0 to 1 at
offset 48, and sets bit 0 ("producer alive") at offset 40.

A segment serves exactly one producer process for its life. The first process to compare-and-swap the claim
from 0 to 1 writes the ring; any other process that finds the segment emits nothing. The claim is never
released, so a process the program starts, which inherits `MAXON_DEBUGSTREAM`, stays dark whether the
program is still running or has exited.

- **Without `--debugstream`**, emit sites compile to nothing: no load, no call (`lowerDebugStream` returns 0).
- **With `--debugstream`**, each site calls its runtime entry (`debugStreamEnabled`, `debugStreamPhase`,
  `debugStreamEvent`, `debugStreamText` in `runtime/debugstream.maxon`), which checks whether the ring is
  dark (`dsBase() == dsDark`).

`dsOpenEntry` and `dsReserve` claim space under the ring's runtime lock (`lock`, Go's lock2), write the header uncommitted and
advance the write cursor; the emitter writes the identity and payload (`dsWriteIdentity`); `dsCommit` sets
the committed bit. The producer never overwrites unread data: with no room `dsDropped` drops the event and
counts it. Log entries carry the current green thread and processor id, 0 and 0 outside the scheduler.

The write cursor and the commit bit are published with release stores, so the monitor sees a header before
the cursor that reaches it and a payload before the bit that commits it. The producer reads the monitor's read
cursor with an acquire load before it reuses the space behind it. The monitor reads and writes these words
through `SharedSegment.readWord` (an acquire) and `writeWord` (a release). The lock orders producers
against each other only.

## The monitor

`maxon monitor` creates and seeds the segment — version, ring size, start timestamp, unclaimed claim, and
magic written last so a half-written header is never seen — before it spawns the program with
`MAXON_DEBUGSTREAM` naming it (`md<space>-<pid>-<serial>` via `segmentName` in
`stdlib/system/pidspace/PidSpace.maxon`, which makes every name of this process that another may meet, so the name carries the pid space and fits the 31 bytes every system takes). On Linux and macOS a segment's
name outlives a publisher that is killed, and only an ended process of this id and pid space can have left one of these names,
so `publishTraceSegment` meets a name already taken (`createFailed`) by withdrawing it (`SharedSegment.withdraw`) and publishing
once more; a second refusal refuses the trace. On Windows a section ends with its last handle, so no name is left behind. It
refuses a producer announcing another schema version. Only the program
the monitor spawns reports into the ring; the processes that program starts report none.

Each drain (`drainTrace` in `maxon-bin/debugger/stream.maxon`) reads the committed prefix of the ring one
entry at a time (8-byte header, then payload, relying on tail padding and the 64 KiB reserve so no entry
straddles the wrap), stops at the first uncommitted entry, and publishes the read cursor. An uncommitted entry
left by a producer that exited is stepped over and counted as abandoned. The summary reports events, drops,
abandoned entries and peak ring use. A ring the wire format does not allow — an entry shorter than its header
or reaching past the write cursor, a write cursor behind the read cursor, a log entry shorter than its fields,
a negative count or a peak past the ring — is refused like another schema: the monitor stops draining, names
what it found on standard error once the program has ended, and exits with 2 (`TraceFault` in
`maxon-bin/debugger/stream.maxon`, mapped to exit code 2 by `maxon-bin/driver/monitor.maxon`).

The interactive debugger ([Debugger](debugger.md)) uses the same ring for `maxon debug --trace`: it calls
`openTrace`, passes `MAXON_DEBUGSTREAM` in the debuggee's environment, and drains the ring directly via
`TraceRing.drain` into a 4,096-line buffer (`traceLinesKept`, default `trace` reply 20 lines).
