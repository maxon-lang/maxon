---
feature: process-id
status: stable
keywords: [process, Process.id, currentProcessId, pid, introspection]
category: system
---

# `Process.id()` — the running process's own id

## Documentation

| Function | Meaning |
|---|---|
| `Process.id() returns Pid` | the OS-assigned id of the RUNNING process |
| `Process.idForName(pid Pid) returns String` | the text of an id in a name: ten digits, zero-filled |
| `Process.idFromName(field String) returns Pid` | the id that field holds; throws `ParseError.invalidFormat` or `outOfRange` |

`Process.id()` takes no arguments and cannot fail. It lowers to the runtime entry `rt.os.processId`, as the
built-in `__Builtins.currentProcessId()` does, which only a source file under `stdlib/` or `runtime/` may call;
a program calls `Process.id()`.

### The id is MACHINE- AND RUN-SPECIFIC, so every case of `Process.id()` asserts a PROPERTY

There is no literal to compare against — the value differs on every run of every case — so the
properties asserted below are all that cannot vary:

- it is POSITIVE. Zero is not a process id on any host, and a call that never happened would
  leave whatever the result register held;
- it FITS IN A DWORD. `GetCurrentProcessId` answers a 32-bit `DWORD` and `getpid()` a 32-bit
  `pid_t`, so a sign-extension or a stale high half shows up here as a value past `2^32` rather than
  as a plausible-looking id nobody would question;
- it is STABLE. Every call in one process answers the same id, which is what makes it usable as a
  lock token at all;
- it DIFFERS FROM A CHILD'S. A spawned child has an id of its own, which `Subprocess.run` reports in
  `CollectedOutput.pid` — so a constant, or a lowering that answered some other process's id, cannot
  pass.

### The child comparison is the only in-language ORACLE, and it is a discriminator rather than an equality

Nothing a program can reach reports "the id the OS has for this process" independently of
`Process.id()` itself. What IS reachable is a SECOND process whose id the OS reports through a different
entry point entirely (the spawn's own process record), and a running process's id is never handed to
another process. That falsifies every wrong answer of the shape "a constant", "the same id for
everybody" and "the child's id".

### Where it is served

A call on a target whose system has no implementation of the entry (`maxon-bin/ir/runtime_entries.tsv`) is
refused with `E3104` at the call's own span. WASI is refused because a component has no process identity to
report.

⚠ **`fits-in-a-dword` RESTS ON A WIDENING IN THE RUNTIME.** A `DWORD` or C `int` return leaves the upper half of
its register unspecified, so the runtime masks `GetCurrentProcessId`'s answer to its low half (`dword`) and
sign-extends macOS's `getpid` from it (`intResult`).

The `arity-checked` case pins the arity check of `__Builtins.currentProcessId`, so it compiles as a library-tier
source (`<!-- tier: stdlib -->`).

## Tests

<!-- test: process-id.is-positive -->
The weakest property, and the one a missing lowering fails first: the call answers a number above
zero rather than whatever the result register happened to hold.
```maxon
function main() returns ExitCode
	let pid = Process.id()
	if pid > 0 'positive'
		return 3
	end 'positive'
	return 1
end 'main'
```
```exitcode
3
```

<!-- test: process-id.fits-in-a-dword -->
`GetCurrentProcessId` answers a 32-bit `DWORD` and `getpid()` a 32-bit `pid_t`. The id must therefore
land in `[1, 2^32)`, which a stale high half would break. A wrong answer of that shape is still
positive and still stable, so this is the case that separates it from a real id. ⚠ It is the WIDENING
in the runtime that keeps it true, not the ABI; see the section above.
```maxon
function main() returns ExitCode
	let pid = Process.id()
	let dwordLimit = 4294967296
	var score = 0 as Count
	if pid > 0 'aboveZero'
		score = score + 1
	end 'aboveZero'
	if pid < dwordLimit 'belowTheDwordCeiling'
		score = score + 2
	end 'belowTheDwordCeiling'
	return score as ExitCode
end 'main'
```
```exitcode
3
```

<!-- test: process-id.is-stable-across-calls -->
Three independent calls in one process agree. This is what makes an id usable as a token, and it is
what a lowering that read a THREAD id, or that answered a fresh counter, would fail.
```maxon
function main() returns ExitCode
	let first = Process.id()
	let second = Process.id()
	let third = Process.id()
	var score = 0 as Count
	if first == second 'firstPair'
		score = score + 1
	end 'firstPair'
	if second == third 'secondPair'
		score = score + 3
	end 'secondPair'
	return score as ExitCode
end 'main'
```
```exitcode
4
```

<!-- test: process-id.differs-from-a-child -->
The only oracle a program can reach: run a child and read ITS id off the spawn (`CollectedOutput.pid`).
This process is alive for the whole case, so its id belongs to no other process — a constant, an answer
that was the child's id, or the same id for every process cannot pass. wasm32-wasi cannot host a child process
and answers `E3074`, which no skip counts, so the case is pinned on the other lanes.
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	#if os(Windows)
		let exe = Executable.name("cmd")
		var argv = StringArray.create(0)
		argv.push("/c")
		argv.push("exit")
		argv.push("0")
	#else
		let exe = Executable.path(try FilePath.from("/bin/sh") otherwise return 20)
		var argv = StringArray.create(0)
		argv.push("-c")
		argv.push("exit 0")
	#endif
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 21
	let childPid = result.pid
	let selfPid = Process.id()
	var score = 0 as Count
	if childPid > 0 'childHasAnId'
		score = score + 1
	end 'childHasAnId'
	if selfPid > 0 'selfHasAnId'
		score = score + 2
	end 'selfHasAnId'
	if selfPid != childPid 'twoDistinctProcesses'
		score = score + 4
	end 'twoDistinctProcesses'
	return score as ExitCode
end 'main'
```
```exitcode
7
```

<!-- test: process-id.spelled-for-a-name -->
`Process.idForName` writes an id in ten digits, zero-filled, and `Process.idFromName` reads that field back. Neither asks the
host for an id, so both are served on every target, wasm32-wasi among them.
```maxon
function main() returns ExitCode
	let short = Process.idForName(4242 as Pid)
	print("{short}\n")
	print("{Process.idForName(2147483647 as Pid)}\n")
	let read = try Process.idFromName(short) otherwise return 1
	print("{read}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
0000004242
2147483647
4242
```

<!-- test: process-id.an-id-that-opens-no-process-is-not-spelled -->
0 opens no process and is no `Pid`, nor is anything past 2147483647, so `Process.idForName` is given neither: a constant of one
is refused where the program writes it.
```maxon
function main() returns ExitCode
	print(Process.idForName(0))
	print(Process.idForName(2147483648))
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/process-id/process-id.an-id-that-opens-no-process-is-not-spelled.maxon:3:16: Value 0 is outside the range of 'Pid' (int(1 to 2147483647))
error E3005: specs/process-id/process-id.an-id-that-opens-no-process-is-not-spelled.maxon:4:16: Value 2147483648 is outside the range of 'Pid' (int(1 to 2147483647))
```

<!-- test: process-id.arity-checked -->
<!-- tier: stdlib -->
The built-in takes no arguments, and a call that passes one is `E3036`.
```maxon
function main() returns ExitCode
	return __Builtins.currentProcessId(1) as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/process-id/process-id.arity-checked.maxon:3:20: '__Builtins.currentProcessId' expects 0 argument(s) but 1 were provided
```

<!-- test: process-id.rejected-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
wasm32-wasi has no process-introspection substrate, so the call is refused at the span the program wrote
with `E3104`, naming the library function and the runtime entry that has no lowering there — never a
panic from inside the wasm backend.
```maxon
function main() returns ExitCode
	let pid = Process.id()
	return pid as ExitCode
end 'main'
```
```maxoncstderr
error E3104: specs/process-id/process-id.rejected-on-wasm.maxon:3:20: 'Process.id' lowers to the runtime entry 'rt.os.processId', which has no wasm32-wasi implementation
```
