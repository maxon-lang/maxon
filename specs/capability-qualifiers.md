---
feature: capability-qualifiers
keywords: [mutates, frozen, function type, interface, conformer, E3005, E3016]
category: semantics
---

# Words at boundaries with no body

## Documentation

A call through a function value or an interface method has no body the checker can read, so the boundary declares
what the callee does with its values:

- `mutates` on a parameter: the callee writes through it. On the receiver it is `mutates self`.
- `frozen with T` on a parameter or a result: the callee reads frozen data, or hands frozen data back.

A parameter or a result with neither word is read-only or owned, and a function value whose parameters or result differ
from its function type's is refused at the conversion (`E3005`), as is a conformer's method whose signature differs from
its requirement's (`E3016`).

## Tests

<!-- test: capability-qualifiers.a-function-value-that-writes-its-parameter-converts-to-a-mutable-alias -->
`Step` declares its parameter `mutates`, so `advance` converts to it, and the counter handed through `apply` is written both times.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(mutates Counter) returns Tally

type Counter
	var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'

	function bump(mutates self) returns Tally
		self.n = try self.n + 1 otherwise panic("out of range")
		return self.n
	end 'bump'
end 'Counter'

function advance(mutates counter Counter) returns Tally
	return counter.bump()
end 'advance'

function apply(step Step, mutates counter Counter) returns Tally
	return step(counter)
end 'apply'

function main() returns ExitCode
	var counter = Counter.create()
	let first = apply(advance, counter: counter)
	let second = apply(advance, counter: counter)
	print("{first} {second}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: capability-qualifiers.a-conformer-that-writes-its-receiver-is-accepted-when-the-requirement-declares-mutates-self -->
`Grows.grow` declares `mutates self`, so `Bag.grow`, which writes its receiver, conforms, and `stretch` writes the interface value it was handed: the bag inside it is the one that grew.

```maxon
typealias Tally = int(0 to u64.max)

interface Grows
	function grow(mutates self, by Tally)
end 'Grows'

type Bag implements Grows
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function grow(mutates self, by Tally)
		self.total = try self.total + by otherwise panic("out of range")
	end 'grow'

	function size() returns Tally
		return self.total
	end 'size'
end 'Bag'

function stretch(mutates g Grows)
	g.grow(5)
end 'stretch'

function main() returns ExitCode
	var g = Bag.create() as Grows
	stretch(g)
	let bag = try g as Bag otherwise panic("not a bag")
	print("{bag.size()}\n")
	return 0
end 'main'
```
```stdout
5
```
```exitcode
0
```

<!-- test: capability-qualifiers.error.a-function-returning-frozen-data-is-refused-where-an-owned-result-is-declared -->
`Make` promises an owned result the caller may change, and `build` hands back frozen data that other names reach, so a caller could not rely on it.

```maxon
typealias Tally = int(0 to u64.max)

typealias Make = function() returns Box

type Box
	export var n as Tally

	static function create() returns Self
		return Self{n: 0}
	end 'create'
end 'Box'

function build() returns frozen with Box
	return freeze(Box.create())
end 'build'

function run(make Make) returns Tally
	var box = make()
	box.n = 3
	return box.n
end 'run'

function main() returns ExitCode
	let n = run(build)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:25:10: argument type mismatch for 'make': expected 'fn() returns Box', got 'fn() returns frozen with Box'
```

<!-- test: capability-qualifiers.a-function-value-declaring-an-isolated-result-converts-to-an-isolated-alias -->
`fresh` returns an owned `Box`, so it converts to `Make`, and `run` reads the box it hands back.

```maxon
typealias Tally = int(0 to u64.max)

typealias Make = function() returns Box

type Box
	var n as Tally

	static function create() returns Self
		return Self{n: 7}
	end 'create'

	function count() returns Tally
		return self.n
	end 'count'
end 'Box'

function fresh() returns Box
	return Box.create()
end 'fresh'

function run(make Make) returns Tally
	let box = make()
	return box.count()
end 'run'

function main() returns ExitCode
	let n = run(fresh)
	print("{n}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: capability-qualifiers.error.a-function-returning-an-owned-box-is-refused-where-a-frozen-result-is-declared -->
`Frozen` promises a frozen result, and `current` hands back a `Box` its caller owns and may change.

```maxon
typealias Tally = int(0 to u64.max)

typealias Frozen = function() returns frozen with Box

type Box
	export var n as Tally

	static function create() returns Self
		return Self{n: 1}
	end 'create'
end 'Box'

function current() returns Box
	return Box.create()
end 'current'

function run(look Frozen) returns Tally
	let box = look()
	return box.n
end 'run'

function main() returns ExitCode
	let n = run(current)
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:24:10: argument type mismatch for 'look': expected 'fn() returns frozen with Box', got 'fn() returns Box'
```

<!-- test: capability-qualifiers.error.a-capability-alias-of-a-value-type-is-refused -->
An alias of `int` names its range in parentheses, so `typealias A = int` is refused where the line ends.

```maxon
typealias A = int

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E2010: specs/capability-qualifiers/capability-qualifiers.error.a-capability-alias-of-a-value-type-is-refused.maxon:2:18: Expected '(' but got '\n'
```

<!-- test: capability-qualifiers.a-frozen-tuple-element-in-a-parameter-a-field-and-a-result-runs -->
`(frozen with Box, Box)` makes its first element frozen wherever a tuple type is written: a parameter, a field and a result all read the frozen element and write the live one, and the live one is owned by the tuple.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

type Holder
	var pair as (frozen with Box, Box)

	static function create(first frozen with Box, consumes second Box) returns Self
		return Self{pair: (first.clone(), second)}
	end 'create'

	function weigh(mutates self) returns Tally
		self.pair.1.n = try self.pair.1.n + 1 otherwise panic("out of range")
		return try self.pair.0.n + self.pair.1.n otherwise panic("out of range")
	end 'weigh'
end 'Holder'

function pairOf(first frozen with Box, consumes second Box) returns (frozen with Box, Box)
	return (first.clone(), second)
end 'pairOf'

function total(pair (frozen with Box, Box)) returns Tally
	return try pair.0.n + pair.1.n otherwise panic("out of range")
end 'total'

function main() returns ExitCode
	let frozen = freeze(Box.create(1))
	let live = Box.create(2)
	var holder = Holder.create(frozen, second: live.clone())
	print("{total(pairOf(frozen, second: live.clone()))} {holder.weigh()} {live.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 4 2
```

<!-- test: capability-qualifiers.a-generic-method-takes-its-arguments-after-the-receiver -->
A receiver is not a parameter: a generic method binds its first argument to the first parameter it declares.

```maxon
typealias Level = int(0 to 100)

type Box
	let n as Level

	static function create(n Level) returns Self
		return Self{n: n}
	end 'create'

	function pick(consumes item T, extra Level) uses T returns T
		if extra > self.n 'taller'
			return item
		end 'taller'
		return item
	end 'pick'
end 'Box'

function main() returns ExitCode
	let box = Box.create(1)
	let word = "five"
	print("{box.pick(7, extra: 9)} {box.pick(word, extra: 5)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 five
```
