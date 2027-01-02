---
feature: await-any-success
status: stable
keywords: [async, promise, awaitAnySuccess, FallibleAwaitable]
category: concurrency
---

# Waiting for a successful promise

## Documentation

`awaitAnySuccess()` borrows an array or slots exclusively and returns the lowest index at which
the scan finds a completed success. It skips empty slots and failures. If no promise remains
that can succeed, it throws `PromiseError.noSuccess`. Every promise stays in place.

## Tests

<!-- test: bounds.infallible-array -->
```maxon
function select(mutates jobs Array with Promise with ExitCode) returns ElementIndex
	return try jobs.awaitAnySuccess() otherwise panic("no success")
end 'select'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/await-any-success/bounds.infallible-array.maxon:3:18: the type argument 'Promise with ExitCode' for 'Element' must be FallibleAwaitable, but only a promise that can fail is: use a 'Promise with (T, E)' here
```

<!-- test: bounds.an-interface-cannot-make-a-promise -->
```maxon
interface Ready extends Awaitable
end 'Ready'

type Token implements Ready
	export var value as ExitCode

	static function create() returns Self
		return Self{value: 0}
	end 'create'
end 'Token'

function pick(mutates jobs Array with T) uses T returns ElementIndex where T implements Ready
	return jobs.awaitAny()
end 'pick'

function counterfeit()
	var tokens = [Token.create()]
	_ = pick(tokens)
end 'counterfeit'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3921: specs/await-any-success/bounds.an-interface-cannot-make-a-promise.maxon:2:25: only a promise is Awaitable: remove it from 'extends' and require it on a type parameter with 'where T implements Awaitable'
error E3004: specs/await-any-success/bounds.an-interface-cannot-make-a-promise.maxon:14:14: call to undefined function 'Array with T.awaitAny'
```

<!-- test: bounds.fallibility-cannot-be-declared -->
```maxon
interface Ready extends FallibleAwaitable
end 'Ready'

type Token implements FallibleAwaitable
	export var value as ExitCode
end 'Token'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3921: specs/await-any-success/bounds.fallibility-cannot-be-declared.maxon:2:25: only a promise that can fail is FallibleAwaitable: remove it from 'extends' and require it on a type parameter with 'where T implements FallibleAwaitable'
error E3921: specs/await-any-success/bounds.fallibility-cannot-be-declared.maxon:5:23: only a promise that can fail is FallibleAwaitable: remove it from 'implements' and require it on a type parameter with 'where T implements FallibleAwaitable'
```

<!-- test: bounds.infallible-slots-and-nonpromises -->
```maxon
function select(mutates jobs Slots with Promise with ExitCode, mutates values Array with ExitCode, mutates slots Slots with ExitCode) throws PromiseError
	_ = try jobs.awaitAnySuccess()
	_ = try values.awaitAnySuccess()
	_ = try slots.awaitAnySuccess()
end 'select'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/await-any-success/bounds.infallible-slots-and-nonpromises.maxon:3:15: the type argument 'Promise with ExitCode' for 'T' must be FallibleAwaitable, but only a promise that can fail is: use a 'Promise with (T, E)' here
error E3017: specs/await-any-success/bounds.infallible-slots-and-nonpromises.maxon:4:17: the type argument 'ExitCode' for 'Element' must be FallibleAwaitable, but only a promise that can fail is: use a 'Promise with (T, E)' here
error E3017: specs/await-any-success/bounds.infallible-slots-and-nonpromises.maxon:5:16: the type argument 'ExitCode' for 'T' must be FallibleAwaitable, but only a promise that can fail is: use a 'Promise with (T, E)' here
```

<!-- test: bounds.awaitable-alone-is-insufficient -->
```maxon
function select(mutates jobs Array with T, mutates slots Slots with T) uses T throws PromiseError where T implements Awaitable
	_ = try jobs.awaitAnySuccess()
	_ = try slots.awaitAnySuccess()
end 'select'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3017: specs/await-any-success/bounds.awaitable-alone-is-insufficient.maxon:3:15: the type parameter 'T' is not known to be FallibleAwaitable, which the type argument for 'Element' must be: add the bound, 'T implements FallibleAwaitable'
error E3017: specs/await-any-success/bounds.awaitable-alone-is-insufficient.maxon:4:16: the type parameter 'T' is not known to be FallibleAwaitable, which the type argument for 'T' must be: add the bound, 'T implements FallibleAwaitable'
```

<!-- test: bounds.exclusive-receivers -->
```maxon
typealias Job = Promise with (ExitCode, PromiseError)

function select(jobs Array with Job, slots Slots with Job) throws PromiseError
	_ = try jobs.awaitAnySuccess()
	_ = try slots.awaitAnySuccess()
end 'select'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/await-any-success/bounds.exclusive-receivers.maxon:5:10: 'jobs' cannot be changed because 'jobs' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
error E2013: specs/await-any-success/bounds.exclusive-receivers.maxon:6:10: 'slots' cannot be changed because 'slots' is a let parameter; write 'mutates' before it to change the caller's value, or copy it into a var
```

<!-- test: bounds.conformance-needs-fallibility -->
```maxon
interface Successes
	function awaitAnySuccess(mutates self) returns ElementIndex throws PromiseError
end 'Successes'

extension Slots implements Successes where T implements Awaitable
end 'Slots'

extension Array implements Successes where Element implements Awaitable
end 'Array'

function first(mutates jobs X) uses X returns ElementIndex throws PromiseError where X implements Successes
	return try jobs.awaitAnySuccess()
end 'first'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/await-any-success/bounds.conformance-needs-fallibility.maxon:6:11: 'Slots' says it implements Successes where T implements Awaitable, but its method 'awaitAnySuccess' needs where T implements FallibleAwaitable, which those do not give: declare the conformance with that 'where'
error E3016: specs/await-any-success/bounds.conformance-needs-fallibility.maxon:9:11: 'Array' says it implements Successes where Element implements Awaitable, but its method 'awaitAnySuccess' needs where Element implements FallibleAwaitable, which those do not give: declare the conformance with that 'where'
```

<!-- test: bounds.fallible-implies-awaitable -->
```maxon
typealias Job = Promise with (ExitCode, PromiseError)

typealias Queue = Slots with Job

function answer() returns ExitCode throws PromiseError
	return 7
end 'answer'

function first(mutates jobs Array with T, mutates slots Slots with T) uses T returns ElementIndex throws PromiseError where T implements FallibleAwaitable
	let at = try jobs.awaitAnySuccess()
	if jobs.awaitAny() != at then panic("unstable array index")
	let slot = try slots.awaitAnySuccess()
	if slots.awaitAny() != slot then panic("unstable slot index")
	return slot
end 'first'

function failed(error E) uses E returns ExitCode where E implements Error
	return 1
end 'failed'

function main() returns ExitCode
	var jobs = [async answer()]
	var slots = Queue.create(2)
	try slots.put(1, value: async answer()) otherwise panic("empty slot")
	let slot = try first(jobs, slots: slots) otherwise (error) 'failure'
		return failed(error)
	end 'failure'
	let job = try slots.take(slot) otherwise panic("successful slot")
	return try await job otherwise panic("success")
end 'main'
```
```exitcode
7
```

<!-- test: bounds.wasi-rejects-selection -->
<!-- unsupported-targets: x64-windows, x64-linux, arm64-linux, arm64-macos -->
```maxon
typealias Jobs = Array with Promise with (ExitCode, PromiseError)

function main() returns ExitCode
	var jobs = Jobs.create(0)
	_ = try jobs.awaitAnySuccess() otherwise return 1
	return 0
end 'main'
```
```maxoncstderr
error E3104: specs/await-any-success/bounds.wasi-rejects-selection.maxon:6:15: 'jobs.awaitAnySuccess' lowers to the runtime entry 'rt.async.awaitAnySuccess', which has no wasm32-wasi implementation
```
