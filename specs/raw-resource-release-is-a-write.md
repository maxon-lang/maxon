---
feature: raw-resource-release-is-a-write
status: experimental
keywords: [SharedSegment, DebugPort, SampleTimer, close, release, raw memory, drop, E3900]
category: memory
---

# Releasing a resource

## Documentation

A `SharedSegment`, a `DebugPort`, a `ProcessTrace`, a `SampleTimer` and a `MachinePin` own an operating-system resource: a
mapping, a window of scratch pages, a timer's state of being open, a green thread's binding to its machine.

- A `SharedSegment` has no `close()`: its drop unmaps the view, closes the handle and, for the segment that published
  the name, withdraws it. Its owner releases it by ending its scope, or sooner by passing it to a function that
  consumes it. A function handed a segment only borrows it, so it cannot release it (E3900).
- A `DebugPort`, a `ProcessTrace` and a `SampleTimer` are closed by `close()`, which declares `mutates self`: it
  changes what the value stands for without storing into a field, so it takes a `var`.
- A `MachinePin` is released by `release()`, which consumes the pin.

A resource that no one released is released when its last owner drops.

## Tests

<!-- test: a-let-segment-is-released-by-its-owners-scope -->
The owner of a `let` segment releases it by ending its scope: the drop withdraws the name, so the same name is published again by the next owner, which a segment still held would refuse.
```maxon
function hold() returns ExitCode
	let segment = try SharedSegment.publish("maxon-spec-raw-let", bytes: 4096) otherwise return 1
	try segment.writeWord(0, value: 7) otherwise return 2
	return 0
end 'hold'

function main() returns ExitCode
	try SharedSegment.withdraw("maxon-spec-raw-let") otherwise panic("the name is portable")
	let first = hold()
	let second = hold()
	return try (first + second) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
0
```

<!-- test: error.a-borrowed-segment-cannot-be-released-by-its-reader -->
A segment a function was handed is borrowed from its owner, so a reader cannot release it under the other holders: passing it to a function that consumes it is refused.
```maxon
function release(consumes segment SharedSegment)
	print("{segment.segmentName()}\n")
end 'release'

function reader(segment SharedSegment)
	release(segment)
end 'reader'

function main() returns ExitCode
	let segment = try SharedSegment.publish("maxon-spec-raw-reader", bytes: 4096) otherwise return 1
	reader(segment)
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:7:10: 'segment' is borrowed, not owned, so it cannot be moved into parameter 'segment'; 'SharedSegment' cannot be copied ('SharedSegment' is declared 'is noncopyable'), so move the whole value instead of copying it
```

<!-- test: a-let-pin-is-released -->
A `MachinePin` owns the binding of a green thread to its machine, and `release()` consumes the pin, so the call that unpins it is accepted on a `let` and the pin is not used afterwards.
wasm32-wasi has no green threads, so it answers `E3104` for `MachinePin`; the case is pinned on the native lanes.
```maxon
function main() returns ExitCode
	let pin = MachinePin.acquire()
	pin.release()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-var-segment-is-released-by-handing-it-to-a-consumer -->
The owner of a `var` segment releases it sooner than its scope ends by passing it to a function that consumes it: the name is withdrawn at once, so the same name is published again in the same scope.
```maxon
function release(consumes segment SharedSegment)
	print("{segment.segmentName()}\n")
end 'release'

function main() returns ExitCode
	try SharedSegment.withdraw("maxon-spec-raw-var") otherwise panic("the name is portable")
	var segment = try SharedSegment.publish("maxon-spec-raw-var", bytes: 4096) otherwise return 1
	release(segment)
	segment = try SharedSegment.publish("maxon-spec-raw-var", bytes: 4096) otherwise return 2
	try segment.writeWord(0, value: 7) otherwise return 3
	return 0
end 'main'
```
```exitcode
0
```
```stdout
maxon-spec-raw-var
```

<!-- test: a-var-debug-port-is-closed-by-its-owner -->
A `DebugPort` frees its scratch pages in `close()`: a port is closed by its owner and answers `isReady()` false afterwards.

```maxon
function main() returns ExitCode
	var port = DebugPort.create()
	port.close()
	print("{port.isReady()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false
```

<!-- test: a-let-sample-timer-is-closed -->
<!-- unsupported-targets: wasm32-wasi -->
wasm32-wasi has no sampler: the library declares no `SampleTimer` there.

A `SampleTimer`'s `close()` writes it (`mutates self`: it marks the timer closed), so the timer is a `var`.

```maxon
function main() returns ExitCode
	var timer = SampleTimer.create(1000000)
	timer.close()
	return 0
end 'main'
```
```exitcode
0
```

<!-- test: a-var-process-trace-is-closed-by-its-owner -->
A `ProcessTrace` frees its scratch pages in `close()`: a trace is closed by its owner and answers `isReady()` false afterwards.

```maxon
function main() returns ExitCode
	var trace = ProcessTrace.create()
	trace.close()
	print("{trace.isReady()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false
```
