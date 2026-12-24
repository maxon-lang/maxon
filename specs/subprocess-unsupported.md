---
feature: subprocess-unsupported
status: selfhosted
keywords: [subprocess, wasm, wasi, diagnostics, target]
category: diagnostics
---

# Subprocess Unsupported on wasm32-wasi

## Documentation

The `Subprocess` API spawns child processes, which requires a host
process-spawn primitive. WASI (wasm32-wasi) provides no such primitive, so
any user program that calls into the `Subprocess` family fails to compile for
that target with **E3104**, the refusal of a call that lowers to a runtime entry the target
has no implementation of.

The check fires at user call sites into the public subprocess API
(`Subprocess.run`, `Configuration.run`, `StreamingSubprocess.spawn`, etc.) and
only when the compile target lacks the entry the call lowers to. On every native target
the program compiles and runs normally; on wasm32-wasi the call is rejected at
compile time rather than failing at run time with `spawnFailed`. The diagnostic carries the
`file:line:col` of the offending call and names the entry (`rt.subprocess.resolveOnPath`, `rt.subprocess.spawn`, ...), so each
refused call site is named.

Guard a subprocess call with `#if not os(Wasi)` (compile it only on non-WASI
targets) to provide a wasm-safe fallback.

## Tests

The case makes sense only on wasm32-wasi — on native targets the same program
compiles and runs — so it excludes the four native lanes.

<!-- test: subprocess-unsupported-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
```maxon
let childRunDeadlineMs = 60000 as WaitDeadlineMs

function main() returns ExitCode
	let exe = Executable.name("cmd")
	var argv = StringArray.create(0)
	argv.push("/c")
	argv.push("echo")
	let result = try MxSubprocess.run(exe, arguments: argv, deadline: childRunDeadlineMs) otherwise return 1
	if not result.succeeded() 'check'
		return 2
	end 'check'
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/subprocess-unsupported/subprocess-unsupported-on-wasm.maxon:9:32: 'MxSubprocess.run' lowers to the runtime entry 'rt.subprocess.resolveOnPath', which has no wasm32-wasi implementation
```
