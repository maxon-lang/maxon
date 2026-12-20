---
feature: process-namespace
status: stable
keywords: [process, Process.namespace, processNamespace, pid namespace, machine identity, introspection]
category: system
---

# `Process.namespace()` — the pid space the running process's ids are drawn from

## Documentation

| Function | Meaning |
|---|---|
| `Process.namespace() returns String` | the name of the pid space this process belongs to; empty when the host cannot say |

Two processes may probe each other's ids only when they share a pid space. Equal answers mean that both draw
their ids from one space on one machine; on Linux, macOS and Windows a reboot keeps the name, so an id read from
elsewhere may name a later process that reused it, after a reboot as within one boot. An empty answer means
the process may judge no id it read from elsewhere. What names a space differs per host:

- **Linux**: the machine's identity and the target of the `/proc/self/ns/pid` link, joined by `/`, such as
  `4c4c4544004a3110804bb4c04f4e3332/pid:[4026531836]`. The machine's identity is the first line of
  `/etc/machine-id`, else of `/var/lib/dbus/machine-id`, else of the kernel's boot id
  (`/proc/sys/kernel/random/boot_id`), which alone a reboot changes: the first whose line is hexadecimal digits
  and dashes, which a machine-id systemd has not yet set (`uninitialized`) is not. The answer is empty when the
  link or every one of the three is unreadable. Two machines, two containers or two WSL distributions on one kernel have
  different ones.
- **macOS**: the platform UUID (`gethostuuid`) in upper case, such as `C5F6D0B2-6A3E-4F0C-9D1B-2E7A8B4C1D3F`.
  A Mac has one pid space, and the UUID names the machine.
- **Windows**: the machine's `MachineGuid` (`HKLM\SOFTWARE\Microsoft\Cryptography`), such as
  `9b7f1c2e-3a4d-4e5f-8a6b-7c8d9e0f1a2b`. A Windows machine has one pid space, and the GUID names the machine.
- **wasm32-wasi** does not provide it, and a call is refused with `E3104` at its span.

The answer is host-specific, so the cases below assert properties of it rather than a value. Its body is the
library-tier intrinsic `__Builtins.processNamespace()`; the case pinning that intrinsic's arity compiles as
a library-tier source (`<!-- tier: stdlib -->`).

## Tests

<!-- test: process-namespace.is-named -->
The call answers a non-empty name.
```maxon
function main() returns ExitCode
	let name = Process.namespace()
	if name.isEmpty() 'unnamed'
		return 1
	end 'unnamed'
	return 3
end 'main'
```
```exitcode
3
```

<!-- test: process-namespace.names-the-host-specific-identity -->
On Linux the answer is the machine's identity, then `/` and the pid-namespace link target, `pid:[<inode>]`; on
macOS and Windows it is a UUID: 36 bytes in five groups joined by `-`.
```maxon
function main() returns ExitCode
	let name = Process.namespace()
	#if os(Linux)
		if name.contains("/pid:[") and name.endsWith("]") 'aMachineAndPidNamespaceLink'
			return 3
		end 'aMachineAndPidNamespaceLink'
	#endif
	#if os(Macos) or os(Windows)
		if name.byteLength() == 36 and name.split("-").count() == 5 'aUuid'
			return 3
		end 'aUuid'
	#endif
	return 1
end 'main'
```
```exitcode
3
```

<!-- test: process-namespace.is-stable-across-calls -->
Two calls in one process answer the same name.
```maxon
function main() returns ExitCode
	let first = Process.namespace()
	let second = Process.namespace()
	if first == second 'same'
		return 3
	end 'same'
	return 1
end 'main'
```
```exitcode
3
```

<!-- test: process-namespace.arity-checked -->
<!-- tier: stdlib -->
The intrinsic takes no arguments.
```maxon
function main() returns ExitCode
	let name = String.init(__Builtins.processNamespace(1))
	return name.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3036: specs/process-namespace/process-namespace.arity-checked.maxon:3:36: '__Builtins.processNamespace' expects 0 argument(s) but 1 were provided
```

<!-- test: process-namespace.rejected-on-wasm -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
A wasm32-wasi component has no pid space to name, so the call is refused at the span the program wrote.
```maxon
function main() returns ExitCode
	let name = Process.namespace()
	return name.count() as ExitCode
end 'main'
```
```maxoncstderr
error E3104: specs/process-namespace/process-namespace.rejected-on-wasm.maxon:3:21: 'Process.namespace' lowers to the runtime entry 'rt.os.processNamespace', which has no wasm32-wasi implementation
```
