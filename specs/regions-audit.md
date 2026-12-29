---
feature: regions-audit
status: experimental
keywords: [freeze, frozen, interface, function value, spawn, consumes, promise, indirect call]
category: semantics
---

# Stage B soundness audit

## Documentation

Each case below is a program that a soundness audit found accepted where it should be refused, kept as the compiler refuses
it now. `freeze` takes only what the caller gives up: a plain parameter or a by-reference argument is refused
(`E3900`), a plain value is refused by a `frozen with` parameter, a `spawn` factory's included (`E3005`, and `E3179`
where the parameter is `frozen with T`), and a record that holds a promise cannot be frozen (`E3171`), nor can a conformer
that holds one be put in an interface value (`E3919`). A place that an interface requirement lends cannot be written
through (`E2013`), a `consumes` parameter cannot be pushed to (`E2013`), and a closure that answers frozen data does not
have the type of a function that answers plain data (`E3005`). A closure that makes its own data, or a clone of it,
answers a writable result, and a function-typed parameter that is only read through accepts a closure over thawed frozen
data.

## Tests

<!-- test: error.freezing-a-plain-parameter-is-refused -->
A plain parameter is only borrowed, so `freeze` cannot take the array it names: the caller still owns it, and a frozen value is shared and never changes. Take the parameter `consumes`, or freeze a copy.

```maxon
typealias LineArray = Array with String

function f(lines LineArray)
	_ = freeze(lines)
end 'f'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:5:13: 'lines' is borrowed, not owned, so it cannot be moved into parameter 'x'; use 'lines.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-write-through-the-place-an-interface-requirement-lends-is-refused -->
`h.part()` lends a place of the interface value's own data, so a variable bound to it borrows that place and cannot write through it: the data may belong to a frozen `Shelf`.

```maxon
typealias Tally = int(0 to u64.max)

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Part'

interface Holder
	function part() returns borrowed Part
end 'Holder'

type Shelf implements Holder
	var held as Part

	static function create() returns Self
		return Self{held: Part.create()}
	end 'create'

	function part() returns borrowed Part
		return self.held
	end 'part'
end 'Shelf'

function poke(h Holder)
	var p = h.part()
	p.n = 1
end 'poke'

function main() returns ExitCode
	let s = freeze(Shelf.create())
	poke(s)
	return 0
end 'main'
```
```maxoncstderr
error E2013: <fragment>:30:2: 'p' borrows part of what the call it is bound to lends from and cannot be changed; change the subject itself instead of a binding of it, or copy it into a var first: 'var x = p.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: error.a-plain-argument-to-a-frozen-type-parameter-is-refused -->
`look` takes `frozen with T`, so a plain record that another name may still write cannot be handed to it; freeze it first.

```maxon
typealias Tally = int(0 to u64.max)

type Row
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Row'

function look(_ frozen with T) uses T returns Tally
	return 1
end 'look'

function main() returns ExitCode
	var row = Row.create(1)
	print("{look(row)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3179: specs/regions-audit/error.a-plain-argument-to-a-frozen-type-parameter-is-refused.maxon:18:10: the type argument 'T' of 'look' is fixed neither by the arguments nor by where the result goes: the parameter takes 'frozen with T' but the argument is a 'Row', which is not frozen: pass a frozen value, which 'freeze(...)' makes
```

<!-- test: error.a-spawn-argument-that-is-not-frozen-is-refused-by-a-frozen-factory-parameter -->
`Sorter.create` takes its settings `frozen`, so `spawn` refuses a plain record, as a call does; freeze it first.

```maxon
typealias Tally = int(0 to u64.max)

type Settings
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Settings'

service Sorter has stopPolicy Drain
	var settings as frozen with Settings

	static function create(consumes settings frozen with Settings) returns Self
		return Self{settings: settings}
	end 'create'

	export function ping() returns Tally
		return self.settings.n
	end 'ping'
end 'Sorter'

function main() returns ExitCode
	var s = Settings.create(1)
	let h = spawn Sorter.create(s)
	h.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:26:23: argument type mismatch for 'settings': expected 'frozen with Settings', got 'Settings'
```

<!-- test: error.a-closure-returning-frozen-data-is-refused-where-the-function-type-returns-plain-data -->
`getPart()` is declared to answer a plain `Part`, so a closure that answers frozen data does not have the type: frozen and plain data are different types, and the closure is refused where it is handed over.

```maxon
typealias Tally = int(0 to u64.max)

typealias PartGetter = function() returns Part

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Part'

function poke(getPart PartGetter)
	var p = getPart()
	p.n = 1
end 'poke'

function main() returns ExitCode
	let frozen = freeze(Part.create())
	poke(function() gives frozen)
	return 0
end 'main'
```
```maxoncstderr
error E3005: specs/regions-audit/error.a-closure-returning-frozen-data-is-refused-where-the-function-type-returns-plain-data.maxon:21:24: Cannot return 'frozen with Part' from closure whose result is 'Part'
```

<!-- test: a-result-through-a-function-value-over-mutable-captures-is-writable -->
A closure over mutable data hands its result back mutable, so the function-typed parameter that is written through is mutable-only and the mutable closure meets it.

```maxon
typealias Tally = int(0 to u64.max)

typealias PartGetter = function() returns Part

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Part'

function poke(getPart PartGetter) returns Tally
	var p = getPart()
	p.n = 5
	return p.n
end 'poke'

function main() returns ExitCode
	let held = Part.create()
	print("{poke(function() gives held.clone())}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: a-result-through-a-function-value-that-captures-nothing-is-writable -->
A closure that captures nothing is a clean value, so it meets a function-typed parameter that is written through.

```maxon
typealias Tally = int(0 to u64.max)

typealias PartMaker = function() returns Part

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Part'

function poke(make PartMaker) returns Tally
	var p = make()
	p.n = 7
	return p.n
end 'poke'

function main() returns ExitCode
	print("{poke(function() gives Part.create())}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-frozen-function-value-is-read-through-a-function-typed-parameter -->
A function-typed parameter that is only read through accepts a closure over frozen data.

```maxon
typealias Tally = int(0 to u64.max)

typealias PartGetter = function() returns Part

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 3}
	end 'create'
end 'Part'

function look(getPart PartGetter) returns Tally
	let p = getPart()
	return p.n
end 'look'

function main() returns ExitCode
	let frozen = freeze(Part.create())
	print("{look(function() gives thaw(frozen))}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: error.a-by-reference-argument-cannot-be-moved-into-what-freeze-takes -->
`pin` takes `part` by reference, so `Wrapper.around(part)` cannot take it: the caller still owns `part` and writes it after the freeze, which the frozen value must never see. Pass `part.clone()` instead.

```maxon
typealias Tally = int(0 to u64.max)

type Part
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Part'

type Wrapper
	export var part as Part

	static function around(consumes part Part) returns Self
		return Self{part: part}
	end 'around'
end 'Wrapper'

function pin(mutates part Part) returns Tally
	let frozen = freeze(Wrapper.around(part))
	part.n = 9
	return frozen.part.n
end 'pin'

function main() returns ExitCode
	var part = Part.create()
	print("{pin(part)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3900: <fragment>:21:37: 'part' is borrowed, not owned, so it cannot be moved into parameter 'part'; use 'part.clone()' to give it its own copy when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-promise-whose-payload-is-not-sendable-is-not-a-clean-input -->
`Holder` holds a promise of a function value, which cannot cross a thread, so a record built from it cannot be frozen.

```maxon
typealias Tally = int(0 to u64.max)

typealias Maker = function() returns Tally

typealias MakerPromise = Promise with Maker

type Holder
	export var pending as MakerPromise

	static function around(consumes pending MakerPromise) returns Self
		return Self{pending: pending}
	end 'around'
end 'Holder'

function make() returns Maker
	sleep(1)
	return function() gives 4
end 'make'

function main() returns ExitCode
	let pending = async make()
	let held = freeze(Holder.around(pending))
	print("{held.pending}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3171: specs/regions-audit/a-promise-whose-payload-is-not-sendable-is-not-a-clean-input.maxon:23:27: 'Holder' cannot be frozen: 'Promise with Maker' is a promise, whose coroutine belongs to the strand that started it; a frozen value is read by every thread at once, so it may hold only what crosses between threads. Hold that part in a service, or freeze a value without it
```

<!-- test: error.a-promise-held-by-a-conformer-is-refused-in-an-interface-value -->
A promise belongs to the strand that started it, so a `Pending` that holds one cannot be put in a `Shape` value, which crosses between threads with what it holds: it is refused where `Pending` becomes a `Shape`, whether or not a service runs.

```maxon
typealias Tally = int(0 to u64.max)

typealias TallyPromise = Promise with Tally

interface Shape
	function area() returns Tally
end 'Shape'

type Pending implements Shape
	export var pending as TallyPromise

	static function around(consumes pending TallyPromise) returns Self
		return Self{pending: pending}
	end 'around'

	function area() returns Tally
		return 1
	end 'area'
end 'Pending'

type Holder
	export let shape as Shape

	static function create(consumes shape Shape) returns Self
		return Self{shape: shape}
	end 'create'
end 'Holder'

function make() returns Tally
	sleep(1)
	return 4
end 'make'

function main() returns ExitCode
	let pending = async make()
	let held = freeze(Holder.create(Pending.around(pending)))
	print("{held.shape.area()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:37:27: a value of 'Pending' cannot be put in a 'Shape' value, which crosses between threads with what it holds: 'Promise with Tally' is a promise, whose coroutine belongs to the strand that started it; keep it at 'Pending'
```

<!-- test: error.distinguishes-a-record-holding-a-promise-from-an-interface-of-the-same-name -->
```maxon
// --- file: api/view.maxon
export interface View
	function size() returns Count
end 'View'

// --- file: main.maxon
type View
	var job as Promise with String
end 'View'

function show(v View) returns api.View
	return v
end 'show'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: <fragment>:13:2: a value of 'View' cannot be put in a 'api.View' value, which crosses between threads with what it holds: 'Promise with String' is a promise, whose coroutine belongs to the strand that started it; keep it at 'View'
```
