---
feature: stack-trace-frames
status: stable
keywords: [stack-trace, backtrace, panic, function-value, interface, inline, async, stack-overflow]
category: runtime
---

# The names a trace gives each kind of call

## Documentation

A `Stack trace:` block names the calls of the thread that failed, innermost first. A call keeps its name however it was made: through a function value, through a value of an interface type, in the body of an `async` call, or folded into its caller by the optimizer.

## Tests

<!-- test: a-function-called-through-a-function-value-is-named -->
The call through `f` is named by the function it holds, under the function that made it.
```maxon
typealias Amount = int(0 to 1000)

typealias Small = int(0 to 10)

typealias Narrowing = function(Amount) returns Small

function halved(n Amount) returns Small
	return try (n / 2) as Small otherwise panic("half does not fit")
end 'halved'

function same(n Amount) returns Small
	return try n as Small otherwise panic("does not fit")
end 'same'

function apply(f Narrowing, n Amount) returns Small
	return f(n)
end 'apply'

function main() returns ExitCode
	print("{apply(halved, n: 8)}\n")
	print("{apply(same, n: 50)}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stdout
4
```
```stderr
panic at a-function-called-through-a-function-value-is-named.test:13: does not fit
Stack trace:
  in export::same
  in export::apply
  in export::main
```

<!-- test: a-function-that-changes-what-its-caller-lends-is-named-alone-however-it-is-called -->
Nothing that the compiler puts between a call through a function value, or through an interface, and the function that it runs is
named.
```maxon
typealias Amount = int(0 to 1000)

typealias Changer = function(mutates Amount, mutates Amount)

interface Changes
	function change(mutates held Amount, mutates rest Amount)
end 'Changes'

type Halver implements Changes
	var least as Amount

	static function make(least Amount) returns Self
		return Self{least: least}
	end 'make'

	function change(mutates held Amount, mutates rest Amount)
		rest = held mod 2
		held = held / 2
		if held < least then panic("{held} is below {least}")
	end 'change'
end 'Halver'

function thirds(mutates held Amount, mutates rest Amount)
	let halver = Halver.make(6)
	rest = held mod 3
	held = held / 3
	apply(halver, held: held)
end 'thirds'

function apply(changes Changes, mutates held Amount)
	var rest = 0 as Amount
	changes.change(held, rest: rest)
	print("{held} {rest}\n")
end 'apply'

function through(change Changer, held Amount) returns Amount
	var kept = held
	var rest = 0 as Amount
	change(kept, rest)
	return kept
end 'through'

function main() returns ExitCode
	print("{through(thirds, held: 50)}\n")
	print("{through(thirds, held: 30)}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stdout
8 0
8
```
```stderr
panic at a-function-that-changes-what-its-caller-lends-is-named-alone-however-it-is-called.test:20: 5 is below 6
Stack trace:
  in export::Halver.change
  in export::apply
  in export::thirds
  in export::through
  in export::main
```

<!-- test: an-interface-method-called-through-an-interface-value-is-named-by-its-type -->
A method reached through a value of an interface type is named by the type that implements it, never by the interface.
```maxon
typealias Amount = int(0 to 1000)

typealias Small = int(0 to 10)

interface Narrower
	function narrow(n Amount) returns Small
end 'Narrower'

type Halver implements Narrower
	var unused as bool

	static function create() returns Halver
		return Halver{unused: false}
	end 'create'

	function narrow(n Amount) returns Small
		return try (n / 2) as Small otherwise panic("half does not fit")
	end 'narrow'
end 'Halver'

type Keeper implements Narrower
	var unused as bool

	static function create() returns Keeper
		return Keeper{unused: false}
	end 'create'

	function narrow(n Amount) returns Small
		return try n as Small otherwise panic("does not fit")
	end 'narrow'
end 'Keeper'

function apply(narrower Narrower, n Amount) returns Small
	return narrower.narrow(n)
end 'apply'

function main() returns ExitCode
	print("{apply(Halver.create(), n: 8)}\n")
	print("{apply(Keeper.create(), n: 50)}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stdout
4
```
```stderr
panic at an-interface-method-called-through-an-interface-value-is-named-by-its-type.test:30: does not fit
Stack trace:
  in export::Keeper.narrow
  in export::apply
  in export::main
```

<!-- test: a-small-callee-folded-into-its-caller-is-named -->
`narrowed` is called twice and is small, so it may be folded into `total`, and `total` into `main`. The trace names each of them.
```maxon
typealias Amount = int(0 to 1000)

typealias Small = int(0 to 10)

function narrowed(n Amount) returns Small
	return try n as Small otherwise panic("does not fit")
end 'narrowed'

function total(first Amount, second Amount) returns Amount
	return narrowed(first) + narrowed(second)
end 'total'

function main() returns ExitCode
	print("{total(1, second: 2)}\n")
	print("{total(3, second: 50)}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stdout
3
```
```stderr
panic at a-small-callee-folded-into-its-caller-is-named.test:7: does not fit
Stack trace:
  in export::narrowed
  in export::total
  in export::main
```

<!-- test: a-panic-in-the-body-of-an-async-call-ends-the-trace-at-the-called-function -->
The thread that failed is the green thread of the `async` call, so its calls end at the function that the `async` called.
```maxon
typealias Amount = int(0 to 1000)

typealias Small = int(0 to 10)

function narrowed(n Amount) returns Small
	return try n as Small otherwise panic("does not fit")
end 'narrowed'

function work(n Amount) returns Small
	sleep(1)
	return narrowed(n)
end 'work'

function main() returns ExitCode
	let promise = async work(50)
	let got = await promise
	print("{got}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic at a-panic-in-the-body-of-an-async-call-ends-the-trace-at-the-called-function.test:7: does not fit
Stack trace:
  in export::narrowed
  in export::work
```

<!-- test: an-overflow-through-two-callers-names-them-under-the-outermost-calls -->
<!-- unsupported-targets: wasm32-wasi -->
`main` calls `launch`, which calls `descend`, which calls only itself until the main thread's stack runs out. A trace lists the innermost 50 calls and the outermost 50, and the runtime's calls below `main` are counted among the outermost without being named, so the block holds 45 calls of `descend` above `launch` and `main`. On wasm32-wasi the engine owns the call stack.
```maxon
typealias Depth = int(0 to i64.max)

function descend(depth Depth) returns Depth
	return try descend(try depth + 1 otherwise panic("out of range")) + 1 otherwise panic("out of range")
end 'descend'

function launch() returns Depth
	return try descend(0) + 1 otherwise panic("out of range")
end 'launch'

function main() returns ExitCode
	let reached = launch()
	print("{reached}\n")
	return 0
end 'main'
```
```exitcode
2
```
```stderr
panic: stack overflow
Stack trace:
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  ...N left out...
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::descend
  in export::launch
  in export::main
```
