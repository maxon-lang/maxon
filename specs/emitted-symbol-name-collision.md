---
feature: emitted-symbol-name-collision
status: stable
keywords: [naming, linking, backend, function]
category: diagnostics
---

# A declaration may take a name the compiler lays out

## Documentation

The compiler lays some bodies into every program that are no declaration of it: the entry stub (`mrt_start`), the runtime's
chunks (`mrt_runtime_init`, `mrt_fault_handler`, and others that depend on the target), and the symbol table. A declaration's
link name starts with its module (`docs/COMPILER.md`, "Link names"), so no name a program declares is one of those symbols: a
function that carries such a name is the program's own, a call to it or a value of it reaches that function and never the
chunk, and the program computes what its source says.

Which chunks exist depends on the target and on what the program uses, so each case's `<!-- unsupported-targets: -->`
marker names the targets that lay no chunk under its name. A name that no chunk claims on any target is the program's own on
every one.

Every case reaches its function through a record field of function type and differs from the control below in
exactly one thing: the name.

## Tests

<!-- test: a-function-named-like-a-runtime-chunk-is-its-own -->
A function may carry the name of a chunk the compiler lays out into every program: here `mrt_runtime_init`. A declaration's link name starts with its module, so the program's own function is the one its call reaches, and the program returns 7, where a second body under the one name would have bound the call to the runtime's chunk and returned 127 with the build exiting 0.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

function mrt_runtime_init() returns Integer
	return 7
end 'mrt_runtime_init'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_runtime_init as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	return try hooks.emitted() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-function-named-like-the-entry-stub-is-its-own -->
The entry stub's own name, `mrt_start`, taken as a value by a function of the program: the program's function is the one the hook holds, and the program returns 7. The name is no collision on any native target, since the link name of the declaration starts with its module.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

function mrt_start() returns Integer
	return 7
end 'mrt_start'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_start as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	return try hooks.emitted() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```

<!-- test: a-service-program-takes-a-function-named-like-the-entry-stub-as-a-value -->
The same name in a program that spawns a service: the function named `mrt_start` is the program's own, the service answers 7, and the program returns 14.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

service Calc has stopPolicy Drain
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function mrt_start() returns Integer
	return 7
end 'mrt_start'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_start as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	let h = spawn Calc.create()
	let t = try await h.total() otherwise 0
	h.stop()
	return try (hooks.emitted() + t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: a-service-program-calls-a-function-named-like-the-entry-stub-directly -->
The same name called directly, recursively, beside a spawned service: the function walks five levels and the service answers 7, so the program returns 12.

```maxon
typealias Tally = int(0 to 1000)

service Calc has stopPolicy Drain
	var count as Tally

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Tally
		return self.count
	end 'total'
end 'Calc'

function mrt_start(n Tally) returns Tally
	if n == 0 'done'
		return 0
	end 'done'
	return try 1 + mrt_start(n - 1) otherwise panic("out of range")
end 'mrt_start'

function main() returns ExitCode
	let h = spawn Calc.create()
	let walked = mrt_start(5)
	let t = try await h.total() otherwise 0
	h.stop()
	return try (walked + t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
12
```

<!-- test: a-service-program-takes-a-function-named-like-the-preempt-handler-as-a-value -->
<!-- unsupported-targets: x64-windows -->
The preempt handler's name, `mrt_preempt_handler`, which the native lanes other than x64-windows lay out: a function of the program that carries the name is its own, the service answers 7, and the program returns 14.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

service Calc has stopPolicy Drain
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function mrt_preempt_handler() returns Integer
	return 7
end 'mrt_preempt_handler'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_preempt_handler as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	let h = spawn Calc.create()
	let t = try await h.total() otherwise 0
	h.stop()
	return try (hooks.emitted() + t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: a-service-program-runs-a-function-named-like-the-other-lanes-preempt-handler -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
x64-windows lays no chunk named `mrt_preempt_handler`, so the function is the program's own and its address is priced like any other function value; on the other lanes the program's function is its own too (see the neighbouring case), and wasm32-wasi answers E3104 for the `spawn`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

service Calc has stopPolicy Drain
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function mrt_preempt_handler() returns Integer
	return 7
end 'mrt_preempt_handler'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_preempt_handler as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	let h = spawn Calc.create()
	let t = try await h.total() otherwise 0
	let result = try (hooks.emitted() + t) as ExitCode otherwise panic("out of range")
	h.stop()
	return result
end 'main'
```
```exitcode
14
```

<!-- test: a-service-program-takes-a-function-named-like-the-fault-handler-as-a-value -->
<!-- unsupported-targets: x64-windows -->
The fault handler's name, `mrt_fault_handler`, which the native lanes other than x64-windows lay out: a function of the program that carries the name is its own, the service answers 7, and the program returns 14.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

service Calc has stopPolicy Drain
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function mrt_fault_handler() returns Integer
	return 7
end 'mrt_fault_handler'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_fault_handler as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	let h = spawn Calc.create()
	let t = try await h.total() otherwise 0
	h.stop()
	return try (hooks.emitted() + t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: a-service-program-runs-a-function-named-like-the-other-lanes-fault-handler -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
x64-windows lays no chunk named `mrt_fault_handler`, so the function is the program's own; on the other lanes it is its own too (see the neighbouring case), and wasm32-wasi answers E3104 for the `spawn`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

service Calc has stopPolicy Drain
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function mrt_fault_handler() returns Integer
	return 7
end 'mrt_fault_handler'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_fault_handler as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	let h = spawn Calc.create()
	let t = try await h.total() otherwise 0
	let result = try (hooks.emitted() + t) as ExitCode otherwise panic("out of range")
	h.stop()
	return result
end 'main'
```
```exitcode
14
```

<!-- test: a-service-program-takes-a-function-named-like-the-fault-thunk-as-a-value -->
<!-- unsupported-targets: x64-linux, arm64-macos, arm64-linux -->
Only x64-windows lays a chunk named `mrt_fault_thunk`; a function of the program that carries the name is its own, the service answers 7, and the program returns 14.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

service Calc has stopPolicy Drain
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function mrt_fault_thunk() returns Integer
	return 7
end 'mrt_fault_thunk'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_fault_thunk as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	let h = spawn Calc.create()
	let t = try await h.total() otherwise 0
	h.stop()
	return try (hooks.emitted() + t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: a-service-program-runs-a-function-named-like-windows-fault-thunk -->
<!-- unsupported-targets: x64-windows -->
Only x64-windows lays a chunk named `mrt_fault_thunk`, so on every other native lane the function is the program's own; on x64-windows it is its own too (see the neighbouring case), and wasm32-wasi answers E3104 for the `spawn`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

service Calc has stopPolicy Drain
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function mrt_fault_thunk() returns Integer
	return 7
end 'mrt_fault_thunk'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_fault_thunk as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	let h = spawn Calc.create()
	let t = try await h.total() otherwise 0
	let result = try (hooks.emitted() + t) as ExitCode otherwise panic("out of range")
	h.stop()
	return result
end 'main'
```
```exitcode
14
```

<!-- test: a-service-program-takes-a-function-named-like-the-sigreturn-chunk-as-a-value -->
<!-- unsupported-targets: x64-windows, arm64-macos, arm64-linux -->
Only x64-linux lays a chunk named `mrt_rt_sigreturn`; a function of the program that carries the name is its own, the service answers 7, and the program returns 14.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

service Calc has stopPolicy Drain
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function mrt_rt_sigreturn() returns Integer
	return 7
end 'mrt_rt_sigreturn'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_rt_sigreturn as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	let h = spawn Calc.create()
	let t = try await h.total() otherwise 0
	h.stop()
	return try (hooks.emitted() + t) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
14
```

<!-- test: a-service-program-runs-a-function-named-like-x64-linux-sigreturn -->
<!-- unsupported-targets: x64-linux -->
Only x64-linux lays a chunk named `mrt_rt_sigreturn`, so on every other native lane the function is the program's own; on x64-linux it is its own too (see the neighbouring case), and wasm32-wasi answers E3104 for the `spawn`.

```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

service Calc has stopPolicy Drain
	var count as Integer

	static function create() returns Self
		return Self{count: 7}
	end 'create'

	export function total() returns Integer
		return self.count
	end 'total'
end 'Calc'

function mrt_rt_sigreturn() returns Integer
	return 7
end 'mrt_rt_sigreturn'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_rt_sigreturn as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	let h = spawn Calc.create()
	let t = try await h.total() otherwise 0
	let result = try (hooks.emitted() + t) as ExitCode otherwise panic("out of range")
	h.stop()
	return result
end 'main'
```
```exitcode
14
```

<!-- test: an-unemitted-lookalike-name-is-legal -->
A name no chunk claims: `mrt_not_a_chunk` is spelled exactly like the names of the cases above, is laid down exactly as they are, and is the program's own, so it compiles and runs on every target, and this one carries no `unsupported-targets:` marker for that reason.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Hook = function() returns Integer

function mrt_not_a_chunk() returns Integer
	return 7
end 'mrt_not_a_chunk'

type Hooks
	export let emitted as Hook

	static function create() returns Self
		return Self{emitted: mrt_not_a_chunk as Hook}
	end 'create'
end 'Hooks'

function main() returns ExitCode
	let hooks = Hooks.create()
	return try hooks.emitted() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
7
```
