---
feature: clock
status: experimental
keywords: [clock, time, monotonic, duration, elapsed]
category: system
---

# Clock

## Documentation

The `Clock` type exposes one monotonic clock in two units. Both readings have an
absolute value that is platform-defined and only meaningful when two readings are
subtracted, and both come from the same source: the runtime's nanosecond clock,
`QueryPerformanceCounter` scaled to nanoseconds on Windows,
`clock_gettime(CLOCK_MONOTONIC)` on Linux and `clock_gettime(CLOCK_UPTIME_RAW)` on
macOS, and the WASI monotonic clock on wasm32-wasi.

`Clock.nowMs()` is that reading in whole milliseconds (nanoseconds divided by
1,000,000).

```text
let start = Clock.nowMs()
// ... work ...
let elapsed = Clock.elapsedMs(start)  // milliseconds since `start`
```

`Clock.nowNanos()` is the same reading in nanoseconds.

```text
let start = Clock.nowNanos()
// ... work ...
let elapsed = Clock.elapsedNanos(start)  // nanoseconds since `start`
```

Prefer `nowNanos()` for anything you intend to measure: `nowMs()` truncates to
whole milliseconds, so a sub-millisecond operation measures as 0 ms or 1 ms
depending on where the millisecond boundary fell. `nowMs()` is the right choice
for timeouts and deadlines expressed in milliseconds.

Note that `nowNanos()`'s UNIT is nanoseconds but its PERIOD is platform-defined —
100 ns on a typical Windows machine, 1 ns on Linux and macOS, and the WASI host's
monotonic-clock resolution on wasm32-wasi — so two back-to-back readings can
legitimately compare equal.

`Clock.elapsedMs(since)` / `Clock.elapsedNanos(since)` return the time elapsed
since a prior reading from the matching clock, clamping to 0 if the source
somehow moves backwards (it never does on a monotonic clock, but the guard
protects against bugs).

### WallClock — the calendar

`Clock` is a stopwatch. `WallClock` is a calendar, and they are different
instruments.

Every reading `Clock` gives you is monotonic: its absolute value is meaningless
(time since a platform-defined origin such as boot) and only the DIFFERENCE
between two readings means anything. That makes it exactly right for "how long
did this take" and useless for "what is today's date" — no arithmetic turns an
uptime into a calendar day.

`WallClock.nowUnixSeconds()` returns whole seconds since the Unix epoch
(1970-01-01 UTC), read from `GetSystemTimeAsFileTime` on Windows,
`clock_gettime(CLOCK_REALTIME)` on macOS/Linux and the WASI wall clock on wasm32-wasi.

```text
let now = WallClock.nowUnixSeconds()  // e.g. 1783990842
```

It must never be used to measure a duration. A wall clock can step BACKWARDS —
NTP corrects a drift, a user changes the timezone, a VM resumes from a snapshot —
and a duration measured across such a step comes out negative or absurd. That is
precisely the bug `Clock`'s monotonic guarantee exists to prevent.

    duration → Clock.elapsedNanos / Clock.elapsedMs
    date     → WallClock.nowUnixSeconds

No timezone is applied. The caller converts if it wants local time, because the
offset is a policy decision the stdlib has no business guessing.

## Tests

<!-- test: clock.now-monotonic -->
A monotonic clock never moves backwards: each successive reading is `>=` the
previous one. The origin is platform-defined, so only ordering is asserted, never
a particular magnitude.

```maxon
function main() returns ExitCode
	let a = Clock.nowMs()
	let b = Clock.nowMs()
	let c = Clock.nowMs()
	var score = 0 as Count
	if b >= a 'nondecreasing1'
		score = score + 1
	end 'nondecreasing1'
	if c >= b 'nondecreasing2'
		score = score + 1
	end 'nondecreasing2'
	print("score={score}\n")
	return 0
end 'main'
```
```stdout
score=2
```

<!-- test: clock.elapsed-after-sleep -->
After sleeping ~30 ms the elapsed time is non-zero and within a generous upper
bound, proving the clock measures real wall time rather than returning a
constant.

```maxon
function main() returns ExitCode
	let start = Clock.nowMs()
	sleep(30)
	let elapsed = Clock.elapsedMs(start)
	var score = 0 as Count
	if elapsed > 0 'advanced'
		score = score + 1
	end 'advanced'
	if elapsed < 10000 'bounded'
		score = score + 1
	end 'bounded'
	print("score={score}\n")
	return 0
end 'main'
```
```stdout
score=2
```

<!-- test: clock.elapsed-clamps-on-equal -->
Two back-to-back readings with no work between them elapse 0 ms (or a tiny
positive amount); `elapsedMs` never returns a negative value.

```maxon
function main() returns ExitCode
	let start = Clock.nowMs()
	let elapsed = Clock.elapsedMs(start)
	var ok = 0 as Count
	if elapsed < 10000 'bounded'
		ok = 1
	end 'bounded'
	print("ok={ok}\n")
	return 0
end 'main'
```
```stdout
ok=1
```

<!-- test: clock.now-nanos-monotonic -->
The high-resolution clock is monotonic too: each successive reading is `>=` the
previous one. As with `nowMs`, the epoch is target-dependent, so only ordering is
asserted — never a particular magnitude.

```maxon
function main() returns ExitCode
	let a = Clock.nowNanos()
	let b = Clock.nowNanos()
	let c = Clock.nowNanos()
	var score = 0 as Count
	if b >= a 'nondecreasing1'
		score = score + 1
	end 'nondecreasing1'
	if c >= b 'nondecreasing2'
		score = score + 1
	end 'nondecreasing2'
	print("score={score}\n")
	return 0
end 'main'
```
```stdout
score=2
```

<!-- test: clock.nanos-resolves-sub-millisecond -->
The whole point of `nowNanos`: it must actually resolve durations shorter than a
millisecond. This walks a tight loop, records the SMALLEST non-zero delta
between two successive readings — which is precisely the counter's period — and
asserts it is under 1 ms.

A clock backed by the Windows tick counter would fail this: `GetTickCount64`
advances in ~15.6 ms steps, so its smallest observable non-zero delta is
~15,600,000 ns. Passing therefore proves the reading comes from a high-resolution
counter and not from a coarse tick source.

```maxon
function main() returns ExitCode
	var smallest = 0 as InstantNanos
	var prev = Clock.nowNanos()
	var i = 0 as Count
	while i < 200000 'sample'
		let now = Clock.nowNanos()
		let delta = try now - prev otherwise panic("out of range")
		if delta > 0 'advanced'
			if smallest == 0 or delta < smallest 'newMin'
				smallest = delta
			end 'newMin'
			prev = now
		end 'advanced'
		i = i + 1
	end 'sample'
	var ok = 0 as Count
	if smallest > 0 and smallest < 1000000 'subMillisecond'
		ok = 1
	end 'subMillisecond'
	print("subMs={ok}\n")
	return 0
end 'main'
```
```stdout
subMs=1
```

<!-- test: clock.elapsed-nanos-after-sleep -->
`sleep(N)` NEVER returns early: after `sleep(30)` the nanosecond clock must report
at least 30 ms of elapsed real time. This is the sleep's actual contract — a
duration is a floor, not an estimate — and asserting it here also proves the clock
measures real wall time in the UNITS it claims.

The lower bound doubles as a scale check. Had the reading been raw
`QueryPerformanceCounter` ticks (~300,000 for 30 ms at a 10 MHz counter),
microseconds (~30,000), or milliseconds (~30), every one of those falls far short
of 30,000,000 and the test fails.

Only the LOWER bound is tight, because only the lower bound is a correctness
property. A loaded machine can make any sleep run arbitrarily long — the scheduler
just doesn't get to the timer promptly — so a tight upper bound would be a flaky
assertion about the host, not about the compiler. The 10 s ceiling exists solely to
catch a grossly mis-scaled counter, not to police wake latency.

The scheduler anchors a sleep's wake deadline to the monotonic nanosecond clock. A
deadline computed from a coarse ~15.6 ms tick (`GetTickCount64`) could expire a full
tick before the requested duration had elapsed, returning from `sleep(30)` after as
little as ~17 ms.

**The sleep is PHASE-SWEPT, and that is what gives this test teeth.** A tick-derived
deadline only expires early when the call lands LATE within a tick — the deadline is
anchored to the tick edge already behind you, so the later in the tick you call, the
more of the requested duration is eaten. Sleeps naturally synchronise to the tick edge
and then stay in phase, so a single `sleep(30)`, or a fixed-cadence loop of them,
samples essentially ONE phase: against a tick-derived deadline, a lone `sleep(30)` or
a fixed-cadence loop of them returns early only some of the time, and a test that
passes some of the time on a broken compiler is not a gate. Busy-spinning a growing
amount before each sleep walks the call site across the whole tick period, so a
tick-derived deadline returns early on most of the iterations.

```maxon
function main() returns ExitCode
	let requestedNanos = 30000000
	let reps = 16
	var early = 0 as Count
	var slowest = 0 as DurationNanos
	var spins = 0 as Count
	for i in 0 upto reps 'sweep'
		let spinStart = Clock.nowNanos()
		while Clock.elapsedNanos(spinStart) < i * 1000000 'burn'
			spins = try spins + 1 otherwise panic("out of range")
		end 'burn'
		let start = Clock.nowNanos()
		sleep(30)
		let elapsed = Clock.elapsedNanos(start)
		if elapsed < requestedNanos 'tooSoon'
			early = early + 1
		end 'tooSoon'
		if elapsed > slowest 'newSlowest'
			slowest = elapsed
		end 'newSlowest'
	end 'sweep'
	var score = 0 as Count
	if early == 0 'neverEarly'
		score = score + 1
	end 'neverEarly'
	if slowest < 10000000000 'bounded'
		score = score + 1
	end 'bounded'
	if spins > 0 'sweptTheTick'
		score = score + 1
	end 'sweptTheTick'
	print("score={score}\n")
	return 0
end 'main'
```
```stdout
score=3
```

<!-- test: clock.wall-clock-is-a-calendar-time -->
`WallClock.nowUnixSeconds()` returns a real calendar time, and the bounds are the
whole test.

The LOWER bound is what catches the regression this exists for: a wall clock
silently wired to the monotonic source. A monotonic reading counts from an origin
such as BOOT, so seconds-since-boot on any real machine is at most a few million —
a host would have to have been powered on continuously since 1970 to reach
1735689600. Any monotonic source fails this by four orders of magnitude.

The UPPER bound catches the other half: a mis-scaled unit. Had the reading come
back in milliseconds (~1.78e12) or nanoseconds (~1.78e18) rather than seconds, it
would sail past 2100 and fail.

```maxon
function main() returns ExitCode
	let now = WallClock.nowUnixSeconds()
	var score = 0 as Count
	if now > 1735689600 'afterKnownPast'
		score = score + 1
	end 'afterKnownPast'
	if now < 4102444800 'beforeFarFuture'
		score = score + 1
	end 'beforeFarFuture'
	print("score={score}\n")
	return 0
end 'main'
```
```stdout
score=2
```

<!-- test: clock.wall-clock-advances -->
The clock is live, not a constant folded in at compile time. Sleeping 1.1 s must
cross at least one whole-second boundary no matter where in the current second the
first reading landed.

```maxon
function main() returns ExitCode
	let before = WallClock.nowUnixSeconds()
	sleep(1100)
	let after = WallClock.nowUnixSeconds()
	var ok = 0 as Count
	if after >= (try before + 1 otherwise panic("out of range")) 'advanced'
		ok = 1
	end 'advanced'
	print("ok={ok}\n")
	return 0
end 'main'
```
```stdout
ok=1
```

<!-- test: clock.now-unix-nanos-agrees-with-seconds -->
`WallClock.nowUnixNanos()` reads the same calendar clock as `nowUnixSeconds()`, at nanosecond resolution:
read after the seconds, its whole seconds are the same second or the next one.

```maxon
function main() returns ExitCode
	let seconds = WallClock.nowUnixSeconds()
	let nanos = WallClock.nowUnixNanos()
	let wholeSeconds = (nanos / 1_000_000_000) as UnixSeconds
	if wholeSeconds >= seconds and wholeSeconds <= seconds + 1 'agree'
		print("ok\n")
		return 0
	end 'agree'
	print("seconds={seconds} nanos={nanos}\n")
	return 1
end 'main'
```
```exitcode
0
```
```stdout
ok
```

<!-- test: clock.wall-clock-nanos-agree-with-seconds-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
On wasm32-wasi both calendar readings come from WASI's `wall-clock`: the nanosecond reading, taken after
the seconds, falls in the same second or the next one.
```maxon
function main() returns ExitCode
	let s = WallClock.nowUnixSeconds()
	let n = WallClock.nowUnixNanos()
	let drift = try (n / 1_000_000_000) as UnixSeconds - s otherwise panic("out of range")
	if drift == 0 or drift == 1 'sameOrNextSecond'
		return 4
	end 'sameOrNextSecond'
	return 1
end 'main'
```
```exitcode
4
```

<!-- test: clock.now-unix-nanos-has-sub-second-resolution -->
The nanosecond reading carries a real sub-second part: a clock that multiplied whole seconds, or whole
milliseconds, up to nanoseconds reads zero below the millisecond every time. One reading in a thousand with a
non-zero sub-millisecond part is enough; a clock ticking every 100 ns fails to give one with negligible odds.

```maxon
function main() returns ExitCode
	for _ in 0 upto 1000 'eachReading'
		let nanos = WallClock.nowUnixNanos()
		if nanos mod 1_000_000 != 0 'subMillisecond'
			print("ok\n")
			return 0
		end 'subMillisecond'
	end 'eachReading'
	print("every reading was a whole millisecond\n")
	return 1
end 'main'
```
```exitcode
0
```
```stdout
ok
```

<!-- test: clock.rfc3339-formats-fixed-instants -->
RFC 3339 in UTC: milliseconds for `rfc3339Millis`, nanoseconds for `rfc3339Nanos`, truncated rather than
rounded. The instants are the epoch, the leap day 2000-02-29 with a sub-second part, a time of day, and the
leap day 2024-02-29.

```maxon
function main() returns ExitCode
	print("{WallClock.rfc3339Millis(0)}\n")
	print("{WallClock.rfc3339Nanos(0)}\n")
	print("{WallClock.rfc3339Millis(951782400123456789)}\n")
	print("{WallClock.rfc3339Nanos(951782400123456789)}\n")
	print("{WallClock.rfc3339Millis(1234567890123000000)}\n")
	print("{WallClock.rfc3339Nanos(1234567890123000000)}\n")
	print("{WallClock.rfc3339Millis(1709164800000000000)}\n")
	print("{WallClock.rfc3339Nanos(1709164800000000000)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1970-01-01T00:00:00.000Z
1970-01-01T00:00:00.000000000Z
2000-02-29T00:00:00.123Z
2000-02-29T00:00:00.123456789Z
2009-02-13T23:31:30.123Z
2009-02-13T23:31:30.123000000Z
2024-02-29T00:00:00.000Z
2024-02-29T00:00:00.000000000Z
```

<!-- test: clock.civil-date-round-trips -->
`CivilDate.fromDays` maps days since the Unix epoch to a proleptic Gregorian date, and `days()` maps it
back, on both sides of the epoch.

```maxon
function show(days UnixDays)
	let date = CivilDate.fromDays(days)
	print("{days}: {date.year}-{date.month}-{date.day} -> {date.days()}\n")
end 'show'

function main() returns ExitCode
	show(0)
	show(11016)
	show(19782)
	show(-1)
	show(-719162)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0: 1970-1-1 -> 0
11016: 2000-2-29 -> 11016
19782: 2024-2-29 -> 19782
-1: 1969-12-31 -> -1
-719162: 1-1-1 -> -719162
```

<!-- test: clock.civil-date-create-refuses-an-impossible-day -->
`CivilDate.create` checks the day against its month in its year and throws
`CivilDateError.impossibleDay` for a day the month does not have: February 29 exists only in a leap year
(1900 is not one, 2000 and 2024 are), and April has 30 days.

```maxon
function show(year CivilYear, month CivilMonth, day CivilDay)
	let date = try CivilDate.create(year, month: month, day: day) otherwise (e) 'refused'
		match e 'why'
			impossibleDay then print("{year}-{month}-{day}: refused\n")
		end 'why'
		return
	end 'refused'
	print("{date.year}-{date.month}-{date.day}: accepted\n")
end 'show'

function main() returns ExitCode
	show(2023, month: 2, day: 29)
	show(2023, month: 4, day: 31)
	show(1900, month: 2, day: 29)
	show(2024, month: 2, day: 29)
	show(2000, month: 2, day: 29)
	show(2023, month: 12, day: 31)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2023-2-29: refused
2023-4-31: refused
1900-2-29: refused
2024-2-29: accepted
2000-2-29: accepted
2023-12-31: accepted
```

<!-- test: clock.count-endpoints-civil -->
The first and last civil days are the first and last dates of the supported years.

```maxon
function show(days UnixDays, year CivilYear, month CivilMonth, day CivilDay)
	let date = CivilDate.fromDays(days)
	let direct = try CivilDate.create(year, month: month, day: day) otherwise panic("valid endpoint")
	print("{date.year}-{date.month}-{date.day} {date.days()} {direct.days()}\n")
end 'show'

function main() returns ExitCode
	show(-109572750719528, year: -300000000000, month: 1, day: 1)
	show(109572749280837, year: 300000000000, month: 12, day: 31)
	print("{fits(-109572750719529, year: -300000000001)} {fits(109572749280838, year: 300000000001)}\n")
	return 0
end 'main'

typealias Wide = int(i64.min to i64.max)

function fits(days Wide, year Wide) returns bool
	let outsideDays = try days as UnixDays otherwise 'checkYear'
		let outsideYear = try year as CivilYear otherwise 'neither'
			return false
		end 'neither'
		return (outsideYear as Wide) == year
	end 'checkYear'
	return (outsideDays as Wide) == days
end 'fits'
```
```exitcode
0
```
```stdout
-300000000000-1-1 -109572750719528 -109572750719528
300000000000-12-31 109572749280837 109572749280837
false false
```

<!-- test: clock.count-endpoints-nanos -->
The earliest count of nanoseconds has a negative floor second and a positive remainder.

```maxon
function main() returns ExitCode
	let first = Timestamp.fromUnixNanos(i64.min)
	let last = Timestamp.fromUnixNanos(i64.max)
	print("{first.seconds} {first.nanos} {last.seconds} {last.nanos}\n")
	print("{WallClock.rfc3339Millis(i64.min)} {WallClock.rfc3339Nanos(i64.min)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-9223372037 145224192 9223372036 854775807
1677-09-21T00:12:43.145Z 1677-09-21T00:12:43.145224192Z
```

<!-- test: clock.count-endpoints-inverse -->
The nanosecond count fits exactly up to both endpoints, including the partial first second.

```maxon
function show(seconds UnixSeconds, nanos NanosOfSecond)
	let moment = Timestamp.create(seconds, nanos: nanos)
	let count = try moment.unixNanos() otherwise 'outside'
		print("overflow\n")
		return
	end 'outside'
	print("{count}\n")
end 'show'

function main() returns ExitCode
	show(-9223372037, nanos: 145224191)
	show(-9223372037, nanos: 145224192)
	show(9223372036, nanos: 854775807)
	show(9223372036, nanos: 854775808)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
overflow
-9223372036854775808
9223372036854775807
overflow
```

<!-- test: clock.timestamp-rfc3339-vectors -->
Each input gives the UTC second, nanoseconds into it and canonical text. An offset can put a valid
moment outside the four-digit UTC years. Such a moment can be read but cannot be written.

```maxon
function show(text String)
	let moment = try Timestamp.fromRfc3339(text) otherwise 'invalid'
		print("{text} -> refused\n")
		return
	end 'invalid'
	let utc = try moment.toRfc3339() otherwise "outside"
	print("{text} -> {moment.seconds} {moment.nanos} {utc}\n")
end 'show'

function main() returns ExitCode
	show("0000-01-01T00:00:00Z")
	show("0000-01-01T00:00:00+00:01")
	show("9999-12-31T23:59:59.999999999Z")
	show("9999-12-31T23:59:59-00:01")
	show("1969-12-31T23:59:59.999999999Z")
	show("1970-01-01T00:00:00Z")
	show("1970-01-01T00:00:00.000000001Z")
	show("1970-01-01T00:00:00.1-00:00")
	show("1970-01-01T00:00:00.0000000009Z")
	show("1970-01-01T00:00:00.123456789987654321+00:00")
	show("1970-01-01T00:00:00.0100+23:59")
	show("1969-12-31T23:59:59-23:59")
	show("2000-02-29T00:00:00Z")
	show("2024-02-29T00:00:00Z")
	show("2024-03-01T01:00:00+01:30")
	show("")
	show("2024")
	show("2024-01-01")
	show("000-01-01T00:00:00Z")
	show("10000-01-01T00:00:00Z")
	show("2024-1-01T00:00:00Z")
	show("2024-01-1T00:00:00Z")
	show("2024-00-01T00:00:00Z")
	show("2024-13-01T00:00:00Z")
	show("2024-01-00T00:00:00Z")
	show("2024-01-32T00:00:00Z")
	show("2024-04-31T00:00:00Z")
	show("1900-02-29T00:00:00Z")
	show("2024/01/01T00:00:00Z")
	show("2024-01-01t00:00:00Z")
	show("2024-01-01 00:00:00Z")
	show("2024-01-01T00:00:00z")
	show("2024-01-01T1:00:00Z")
	show("2024-01-01T00:1:00Z")
	show("2024-01-01T00:00:1Z")
	show("2024-01-01T24:00:00Z")
	show("2024-01-01T00:60:00Z")
	show("2024-01-01T23:59:60Z")
	show("2024-01-01T00:00Z")
	show("2024-01-01T00-00-00Z")
	show("2024-01-01T0a:00:00Z")
	show("2024-01-01T٠٠:00:00Z")
	show("2024-01-01T00:00:00")
	show("2024-01-01T00:00:00.Z")
	show("2024-01-01T00:00:00,1Z")
	show("2024-01-01T00:00:00.1234567890xZ")
	show("2024-01-01T00:00:00Z ")
	show("2024-01-01T00:00:00Z+01:00")
	show("2024-01-01T00:00:00+24:00")
	show("2024-01-01T00:00:00-00:60")
	show("2024-01-01T00:00:00+0130")
	show("2024-01-01T00:00:00+1:00")
	show("2024-01-01T00:00:00-00:0")
	show("2024-01-01T00:00:00+")
	show("2024-01-01T00:00:00-00:")
	show("2024-01-01T00:00:00-00:00Z")
	show("2024-01-01T00:00:0001:00")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0000-01-01T00:00:00Z -> -62167219200 0 0000-01-01T00:00:00Z
0000-01-01T00:00:00+00:01 -> -62167219260 0 outside
9999-12-31T23:59:59.999999999Z -> 253402300799 999999999 9999-12-31T23:59:59.999999999Z
9999-12-31T23:59:59-00:01 -> 253402300859 0 outside
1969-12-31T23:59:59.999999999Z -> -1 999999999 1969-12-31T23:59:59.999999999Z
1970-01-01T00:00:00Z -> 0 0 1970-01-01T00:00:00Z
1970-01-01T00:00:00.000000001Z -> 0 1 1970-01-01T00:00:00.000000001Z
1970-01-01T00:00:00.1-00:00 -> 0 100000000 1970-01-01T00:00:00.1Z
1970-01-01T00:00:00.0000000009Z -> 0 0 1970-01-01T00:00:00Z
1970-01-01T00:00:00.123456789987654321+00:00 -> 0 123456789 1970-01-01T00:00:00.123456789Z
1970-01-01T00:00:00.0100+23:59 -> -86340 10000000 1969-12-31T00:01:00.01Z
1969-12-31T23:59:59-23:59 -> 86339 0 1970-01-01T23:58:59Z
2000-02-29T00:00:00Z -> 951782400 0 2000-02-29T00:00:00Z
2024-02-29T00:00:00Z -> 1709164800 0 2024-02-29T00:00:00Z
2024-03-01T01:00:00+01:30 -> 1709249400 0 2024-02-29T23:30:00Z
 -> refused
2024 -> refused
2024-01-01 -> refused
000-01-01T00:00:00Z -> refused
10000-01-01T00:00:00Z -> refused
2024-1-01T00:00:00Z -> refused
2024-01-1T00:00:00Z -> refused
2024-00-01T00:00:00Z -> refused
2024-13-01T00:00:00Z -> refused
2024-01-00T00:00:00Z -> refused
2024-01-32T00:00:00Z -> refused
2024-04-31T00:00:00Z -> refused
1900-02-29T00:00:00Z -> refused
2024/01/01T00:00:00Z -> refused
2024-01-01t00:00:00Z -> refused
2024-01-01 00:00:00Z -> refused
2024-01-01T00:00:00z -> refused
2024-01-01T1:00:00Z -> refused
2024-01-01T00:1:00Z -> refused
2024-01-01T00:00:1Z -> refused
2024-01-01T24:00:00Z -> refused
2024-01-01T00:60:00Z -> refused
2024-01-01T23:59:60Z -> refused
2024-01-01T00:00Z -> refused
2024-01-01T00-00-00Z -> refused
2024-01-01T0a:00:00Z -> refused
2024-01-01T٠٠:00:00Z -> refused
2024-01-01T00:00:00 -> refused
2024-01-01T00:00:00.Z -> refused
2024-01-01T00:00:00,1Z -> refused
2024-01-01T00:00:00.1234567890xZ -> refused
2024-01-01T00:00:00Z  -> refused
2024-01-01T00:00:00Z+01:00 -> refused
2024-01-01T00:00:00+24:00 -> refused
2024-01-01T00:00:00-00:60 -> refused
2024-01-01T00:00:00+0130 -> refused
2024-01-01T00:00:00+1:00 -> refused
2024-01-01T00:00:00-00:0 -> refused
2024-01-01T00:00:00+ -> refused
2024-01-01T00:00:00-00: -> refused
2024-01-01T00:00:00-00:00Z -> refused
2024-01-01T00:00:0001:00 -> refused
```

<!-- test: clock.timestamp-rfc3339-round-trip -->
Writing and reading preserve both fields over the UTC calendar range. The limits of signed seconds
are outside that range.

```maxon
function show(seconds UnixSeconds)
	let text = try Timestamp.fromUnixSeconds(seconds).toRfc3339() otherwise "outside"
	print("{seconds} {text}\n")
end 'show'

function main() returns ExitCode
	show(i64.min)
	show(i64.max)
	var random = SeededRandom.create(3339)
	for _ in 0 upto 512 'moments'
		let seconds = random.between(-62167219200, high: 253402300799) as UnixSeconds
		let nanos = try random.below(1000000000) as NanosOfSecond otherwise panic("below a second")
		let moment = Timestamp.create(seconds, nanos: nanos)
		let text = try moment.toRfc3339() otherwise panic("inside four-digit UTC years")
		let decoded = try Timestamp.fromRfc3339(text) otherwise panic("invalid output")
		if decoded != moment then panic("round trip of {moment} through {text} gave {decoded}")
	end 'moments'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
-9223372036854775808 outside
9223372036854775807 outside
```
