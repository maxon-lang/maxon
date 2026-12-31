---
feature: returned-parameters
status: stable
keywords: [parameter, return, ownership, clone, consumes, leak]
category: memory
---

# A function that returns its parameter

A function whose every return hands back one parameter returns the record it was given: a parameter it consumes is
handed on as it is, and a parameter it only borrows or mutates is returned as a `clone()`. A `var` rebound through such a
call (`last = step(last)`) ends a loop holding one record.

These cases pin that nothing observable changes: every record is released exactly once (exit 0, never the leak
check's 99), a write through a name lands in the record that name owns, and a function that is reached other than by a
direct call, through a closure, a function value, an interface, a spawn or a generic instance, returns the same record.

## Tests

<!-- test: a-rebound-var-keeps-its-record-across-a-loop -->
`last = touch(last)` returns a record that `last` already held, a thousand times. The record is written through each time, the loop ends with one record, and the leak check finds nothing.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function touch(mutates cells TallyArray) returns TallyArray
	try cells.set(0, value: try (try cells.get(0) otherwise panic("get")) + 1 otherwise panic("out of range")) otherwise panic("set")
	return cells.clone()
end 'touch'

function main() returns ExitCode
	var last = TallyArray.create(0)
	last.push(0)
	for _ in 0 upto 1000 'each'
		last = touch(last)
	end 'each'
	print("{try last.get(0) otherwise 0} {last.count()}\n")
	return 0
end 'main'
```
```stdout
1000 1
```
```exitcode
0
```

<!-- test: a-consumed-parameter-is-handed-on-through-every-name -->
A function that returns the parameter it consumes hands the record on: `touch(a)` spends `a`, `touch(b)` spends `b`, and the one record is written through `c` and released once when `c` goes.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function touch(consumes cells TallyArray) returns TallyArray
	return cells
end 'touch'

function main() returns ExitCode
	var a = TallyArray.create(0)
	a.push(1)
	let b = touch(a)
	var c = touch(b)
	c.push(2)
	print("{c.count()}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: a-returned-parameter-also-stored-as-a-copy-in-a-field-is-released-once-for-each -->
`keep` stores a copy of its consumed parameter in a field and returns the parameter itself, so the field's record and the returned record are two records, released once each. The write through `again` does not reach the field, and the reassigned `cells` is a third.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Shelf
	export var held as TallyArray

	static function create() returns Shelf
		return Self{held: TallyArray.create(0)}
	end 'create'

	function keep(mutates self, consumes cells TallyArray) returns TallyArray
		self.held = cells.clone()
		return cells
	end 'keep'
end 'Shelf'

function main() returns ExitCode
	var shelf = Shelf.create()
	var cells = TallyArray.create(0)
	cells.push(5)
	var again = shelf.keep(cells)
	again.push(6)
	cells = TallyArray.create(0)
	print("{shelf.held.count()} {again.count()} {cells.count()}\n")
	return 0
end 'main'
```
```stdout
1 2 0
```
```exitcode
0
```

<!-- test: a-function-that-returns-a-parameter-on-one-path-only-still-balances -->
`pick` returns a copy of its parameter on one path and a fresh record on the other, so it is not a function that returns only its parameter; both paths hand back one record, and every record is released once.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function pick(cells TallyArray, keepIt bool) returns TallyArray
	if keepIt 'keep'
		return cells.clone()
	end 'keep'
	var fresh = TallyArray.create(0)
	fresh.push(9)
	return fresh
end 'pick'

function main() returns ExitCode
	var last = TallyArray.create(0)
	last.push(1)
	for round in 0 upto 6 'each'
		last = pick(last, keepIt: round mod 2 == 0)
	end 'each'
	print("{try last.get(0) otherwise 0} {last.count()}\n")
	return 0
end 'main'
```
```stdout
9 1
```
```exitcode
0
```

<!-- test: a-returned-parameter-reached-through-a-function-value-is-counted -->
`touch` is passed as a function value, so it is also reached through a pointer. Calling it directly and through the value must both leave one owner per name.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

typealias Step = function(mutates TallyArray) returns TallyArray

function touch(mutates cells TallyArray) returns TallyArray
	cells.push(1)
	return cells.clone()
end 'touch'

function apply(step Step, mutates cells TallyArray) returns TallyArray
	return step(cells)
end 'apply'

function main() returns ExitCode
	var last = TallyArray.create(0)
	for _ in 0 upto 4 'each'
		last = touch(last)
		last = apply(touch, cells: last)
	end 'each'
	print("{last.count()}\n")
	return 0
end 'main'
```
```stdout
8
```
```exitcode
0
```

<!-- test: a-returned-parameter-reached-through-an-interface-is-counted -->
`Stepper.advance` returns its parameter and implements an interface requirement, so a call through the interface and a call on the concrete type must both hand back a record, released once.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

interface Advances
	function advance(mutates cells TallyArray) returns TallyArray
end 'Advances'

type Stepper implements Advances
	export let bump as Tally

	static function create() returns Stepper
		return Self{bump: 1}
	end 'create'

	function advance(mutates cells TallyArray) returns TallyArray
		cells.push(self.bump)
		return cells.clone()
	end 'advance'
end 'Stepper'

function throughTheInterface(advancer Advances, mutates cells TallyArray) returns TallyArray
	return advancer.advance(cells)
end 'throughTheInterface'

function main() returns ExitCode
	let stepper = Stepper.create()
	var last = TallyArray.create(0)
	for _ in 0 upto 5 'each'
		last = stepper.advance(last)
		last = throughTheInterface(stepper, cells: last)
	end 'each'
	print("{last.count()}\n")
	return 0
end 'main'
```
```stdout
10
```
```exitcode
0
```

<!-- test: a-returned-parameter-that-is-a-field-read-survives-the-field-being-replaced -->
`touch(shelf.held)` returns a copy of the record the field holds while `reset` replaces that field. The result keeps the old contents: it still reads 7 after the field holds the new, empty array.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Shelf
	export var held as TallyArray

	static function create() returns Shelf
		var held = TallyArray.create(0)
		held.push(7)
		return Self{held: held}
	end 'create'

	function reset(mutates self)
		self.held = TallyArray.create(0)
	end 'reset'
end 'Shelf'

function touch(cells TallyArray) returns TallyArray
	return cells.clone()
end 'touch'

function main() returns ExitCode
	var shelf = Shelf.create()
	let seen = touch(shelf.held)
	shelf.reset()
	print("{try seen.get(0) otherwise 0} {shelf.held.count()}\n")
	return 0
end 'main'
```
```stdout
7 0
```
```exitcode
0
```

<!-- test: two-parameters-one-consumed-and-one-mutated-return-the-first -->
`first` consumes `a`, writes to `b` and returns `a`; it is called with two distinct records, and the returned record is handed back through the second call. Neither parameter name stands for the other's record.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function first(consumes a TallyArray, mutates b TallyArray) returns TallyArray
	b.push(a.count() as Tally)
	return a
end 'first'

function main() returns ExitCode
	var cells = TallyArray.create(0)
	cells.push(4)
	var other = TallyArray.create(0)
	var out = first(cells, b: other)
	out = first(out, b: other)
	print("{out.count()} {other.count()}\n")
	return 0
end 'main'
```
```stdout
1 2
```
```exitcode
0
```

<!-- test: a-throwing-function-that-returns-its-parameter-balances-on-both-edges -->
`touch` throws on an odd count and returns its parameter otherwise, so a call releases what it must whether it returns or throws.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

enum Refused implements Error
	odd
end 'Refused'

function touch(cells TallyArray) returns TallyArray throws Refused
	if cells.count() mod 2 == 1 'odd'
		throw Refused.odd
	end 'odd'
	return cells.clone()
end 'touch'

function main() returns ExitCode
	var last = TallyArray.create(0)
	last.push(1)
	last.push(2)
	for _ in 0 upto 3 'each'
		last = try touch(last) otherwise last
	end 'each'
	last.push(3)
	last = try touch(last) otherwise TallyArray.create(0)
	print("{last.count()}\n")
	return 0
end 'main'
```
```stdout
0
```
```exitcode
0
```

<!-- test: a-record-handed-on-by-reassigning-its-old-name-survives -->
`b = touch(a)` names a record that `a` held, and `a` is then given a new record. The record `b` holds must still be there, whole and writable, after `a`'s reassignment.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function touch(cells TallyArray) returns TallyArray
	return cells.clone()
end 'touch'

function main() returns ExitCode
	var a = TallyArray.create(0)
	a.push(3)
	var b = touch(a)
	a = TallyArray.create(0)
	b.push(4)
	print("{a.count()} {b.count()} {b.get(0)}\n")
	return 0
end 'main'
```
```stdout
0 2 3
```
```exitcode
0
```

<!-- test: a-write-through-the-result-before-the-old-name-is-released-is-kept -->
A write through the result lands before the old name is released, and the record that outlives `a` sees it.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function touch(cells TallyArray) returns TallyArray
	return cells.clone()
end 'touch'

function main() returns ExitCode
	var a = TallyArray.create(0)
	a.push(3)
	var b = touch(a)
	b.push(4)
	b.push(5)
	a = TallyArray.create(0)
	print("{a.count()} {b.count()}\n")
	return 0
end 'main'
```
```stdout
0 3
```
```exitcode
0
```

<!-- test: a-result-stored-in-a-container-outlives-the-name-it-came-from -->
`holder.push(touch(a))` stores the result of a call on `a`, and `a` is then reassigned. The container's record must be intact after `a` is given a new one.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

typealias TallyArrays = Array with TallyArray

function touch(cells TallyArray) returns TallyArray
	return cells.clone()
end 'touch'

function main() returns ExitCode
	var holder = TallyArrays.create(0)
	var a = TallyArray.create(0)
	a.push(8)
	holder.push(touch(a))
	a = TallyArray.create(0)
	a.push(1)
	a.push(2)
	let kept = holder.get(0)
	print("{kept.count()} {try kept.get(0) otherwise 0} {a.count()}\n")
	return 0
end 'main'
```
```stdout
1 8 2
```
```exitcode
0
```

<!-- test: a-call-nested-in-a-call-of-the-same-function-balances -->
`touch(touch(last))` hands the record of the inner call to the outer one, and `last` takes the outer result: every step of the chain hands one record on, and one is released.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function fill(mutates cells TallyArray, count Tally)
	for i in 0 upto count 'each'
		cells.push(i)
	end 'each'
end 'fill'

function touch(mutates cells TallyArray) returns TallyArray
	fill(cells, count: 1)
	return cells.clone()
end 'touch'

function main() returns ExitCode
	var last = TallyArray.create(0)
	var other = TallyArray.create(0)
	for _ in 0 upto 5 'each'
		var array = touch(last)
		last = touch(array)
		other = touch(other)
	end 'each'
	print("{last.count()} {other.count()}\n")
	return 0
end 'main'
```
```stdout
10 5
```
```exitcode
0
```

<!-- test: an-image-literal-passed-through-a-returning-function-is-written-through-a-copy -->
`b"abc"` is an immortal record in read-only memory: reading it is free and writing it is refused. The caller writes a `.clone()`, a private copy passed through `touch`; the writes, and the rebinds that follow, must not fault or reach the literal.
```maxon
function touch(bytes ByteArray) returns ByteArray
	return bytes.clone()
end 'touch'

function main() returns ExitCode
	var last = touch(b"abc".clone())
	last.push(100)
	for _ in 0 upto 3 'each'
		last = touch(last)
		last.push(7)
	end 'each'
	print("{last.count()} {touch(b"abc").count()}\n")
	return 0
end 'main'
```
```stdout
7 3
```
```exitcode
0
```

<!-- test: a-module-constant-array-passed-through-a-returning-function-leaves-the-constant-alone -->
The module-level array is an image record. Passing it through `touch` into a `var`, writing through the
`var` and rebinding it repeatedly must leave the constant at three elements.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

let Seed = TallyArray from [1, 2, 3]

function touch(cells TallyArray) returns TallyArray
	return cells.clone()
end 'touch'

function main() returns ExitCode
	let kept = touch(Seed)
	var last = Seed.clone()
	last.push(4)
	for _ in 0 upto 3 'each'
		last = touch(last)
		last.push(5)
	end 'each'
	print("{last.count()} {Seed.count()} {kept.count()}\n")
	return 0
end 'main'
```
```stdout
7 3 3
```
```exitcode
0
```

<!-- test: a-struct-method-that-returns-self-rebinds-without-a-reference -->
`bump` returns a copy of `self`, the plain-box form of a returned parameter. A loop rebinding its `var` to the result must end with one record whose count is the lap count.
```maxon
typealias Tally = int(0 to u64.max)

type Plain
	export var hits as Tally

	static function create() returns Plain
		return Self{hits: 0}
	end 'create'

	function bump(mutates self) returns Plain
		self.hits = try self.hits + 1 otherwise panic("out of range")
		return self.clone()
	end 'bump'
end 'Plain'

function main() returns ExitCode
	var last = Plain.create()
	for _ in 0 upto 25 'each'
		last = last.bump()
	end 'each'
	print("{last.hits}\n")
	return 0
end 'main'
```
```stdout
25
```
```exitcode
0
```

<!-- test: a-closure-that-returns-its-argument-through-a-returning-function-balances -->
A closure calls `touch` and a free function value is built from `touch` itself, so both a direct call inside a closure body and a call through a function value reach the function. The `mutates` parameter is passed through each, and the twelve pushes land in the one array.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

typealias Step = function(mutates TallyArray) returns TallyArray

function touch(mutates cells TallyArray) returns TallyArray
	cells.push(1)
	return cells.clone()
end 'touch'

function main() returns ExitCode
	let viaClosure = function(mutates cells TallyArray) gives touch(cells)
	let viaValue = touch as Step
	var last = TallyArray.create(0)
	for _ in 0 upto 4 'each'
		last = viaClosure(last)
		last = viaValue(last)
		last = touch(last)
	end 'each'
	print("{last.count()}\n")
	return 0
end 'main'
```
```stdout
12
```
```exitcode
0
```

<!-- test: an-async-spawn-of-a-returning-function-hands-back-a-counted-record -->
`async touch(array)` runs the function on another green thread and `await` returns what it returned; the record it hands back is bound to the awaiting `var` and released once.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function touch(mutates cells TallyArray) returns TallyArray
	cells.push(1)
	return cells.clone()
end 'touch'

function main() returns ExitCode
	var last = TallyArray.create(0)
	for _ in 0 upto 3 'each'
		var array = last.clone()
		let pending = async touch(array)
		last = await pending
	end 'each'
	print("{last.count()}\n")
	return 0
end 'main'
```
```stdout
3
```
```exitcode
0
```

<!-- test: a-generic-instantiation-of-a-returning-function-balances -->
`Pass with TallyArray` instantiates a method that returns its parameter. The instance is a distinct function, called directly and through the instance's own methods.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Pass uses Element
	export let marker as Tally

	static function create() returns Self
		return Self{marker: 1}
	end 'create'

	function through(item Element) returns Element where Element implements Copyable
		return item.clone()
	end 'through'
end 'Pass'

typealias CellsPass = Pass with TallyArray

function main() returns ExitCode
	let pass = CellsPass.create()
	var last = TallyArray.create(0)
	last.push(0)
	for _ in 0 upto 6 'each'
		last = pass.through(last)
		last.push(pass.marker)
	end 'each'
	print("{last.count()}\n")
	return 0
end 'main'
```
```stdout
7
```
```exitcode
0
```

<!-- test: a-slice-passed-through-a-returning-function-detaches-on-write -->
A slice shares its parent's buffer until a write. Passing one through `touch` and writing to the result
must leave the parent as it was.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function touch(cells TallyArray) returns TallyArray
	return cells.clone()
end 'touch'

function main() returns ExitCode
	var parent = TallyArray.create(0)
	parent.push(1)
	parent.push(2)
	parent.push(3)
	var part = touch(parent.slice(0, endIndex: 2).toArray())
	part.push(9)
	for _ in 0 upto 2 'each'
		part = touch(part)
		part.push(8)
	end 'each'
	print("{parent.count()} {part.count()}\n")
	return 0
end 'main'
```
```stdout
3 5
```
```exitcode
0
```

<!-- test: a-retain-in-code-nothing-reaches-is-unreachable-code -->
The statement after the exhaustive `if`/`else` returns is never reached, and `lint` reports it (E3229). `build` accepts it:
`tests/run/a-retain-in-code-nothing-reaches-is-left-alone` holds that its call to `touch` neither changes the answer nor
troubles the checks of the reachable paths.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function touch(cells TallyArray) returns TallyArray
	return cells.clone()
end 'touch'

function pick(flag bool, cells TallyArray) returns TallyArray
	var last = cells.clone()
	if flag 'yes'
		return last
	end 'yes' else 'no'
		return touch(last)
	end 'no'
	last = touch(last)
	return last
end 'pick'

function main() returns ExitCode
	var cells = TallyArray.create(0)
	cells.push(2)
	cells = pick(true, cells: cells)
	cells = pick(false, cells: cells)
	print("{cells.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3229: specs/returned-parameters/a-retain-in-code-nothing-reaches-is-unreachable-code.maxon:17:2: unreachable code after the if 'yes', whose every branch leaves
```

<!-- test: a-rebind-in-one-arm-of-a-branch-beside-an-image-literal-in-the-other-is-written-through-a-copy -->
`route` rebinds `last` through `touch` in one arm and takes `touch(b"xyz".clone())` in the other, so the join is reached from a predecessor that holds a record and one that holds the literal's copy. Each call writes to its result; none may write to the literal, and the counts must not drift between calls.
```maxon
function touch(bytes ByteArray) returns ByteArray
	return bytes.clone()
end 'touch'

function route(flag bool) returns ByteArray
	var last = ByteArray.create(0)
	last.push(1)
	if flag 'again'
		last = touch(last)
	end 'again' else 'first'
		last = touch(b"xyz".clone())
	end 'first'
	last.push(9)
	return last
end 'route'

function main() returns ExitCode
	print("{route(true).count()} {route(false).count()} {route(false).count()} {touch(b"xyz").count()}\n")
	return 0
end 'main'
```
```stdout
2 4 4 3
```
```exitcode
0
```

<!-- test: a-struct-with-a-managed-field-rebinds-through-a-method-that-returns-self -->
`bump` returns a copy of `self` for a struct that owns an array, so the copy and its release run the field's own release. A loop rebinding through `bump` and through a free function that returns its parameter must keep each struct's array whole.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

type Counter
	export var hits as Tally
	export var log as TallyArray

	static function create() returns Counter
		return Self{hits: 0, log: TallyArray.create(0)}
	end 'create'

	function bump(mutates self) returns Counter
		self.hits = try self.hits + 1 otherwise panic("out of range")
		self.log.push(self.hits)
		return self.clone()
	end 'bump'
end 'Counter'

function spin(mutates counter Counter, laps Tally)
	for _ in 0 upto laps 'each'
		counter.hits = try counter.hits + 1 otherwise panic("out of range")
	end 'each'
end 'spin'

function adopt(mutates counter Counter) returns Counter
	spin(counter, laps: 2)
	return counter.clone()
end 'adopt'

function main() returns ExitCode
	var first = Counter.create()
	var second = Counter.create()
	for _ in 0 upto 10 'eachFirst'
		first = adopt(first)
	end 'eachFirst'
	for _ in 0 upto 20 'eachSecond'
		second = second.bump()
	end 'eachSecond'
	print("{first.hits} {first.log.count()} {second.hits} {second.log.count()}\n")
	return 0
end 'main'
```
```stdout
20 0 20 20
```
```exitcode
0
```

<!-- test: a-parameter-stored-as-a-copy-in-a-container-and-returned-keeps-one-owner-per-holder -->
`stash` pushes a copy of its consumed parameter into a container and returns the parameter. Rebinding the name through `stash` repeatedly leaves the container holding three copies, each as long as the record was when it was stashed (0, 1 and 2 elements).
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

typealias TallyArrays = Array with TallyArray

function stash(mutates holder TallyArrays, consumes cells TallyArray) returns TallyArray
	holder.push(cells.clone())
	return cells
end 'stash'

function main() returns ExitCode
	var holder = TallyArrays.create(0)
	var last = TallyArray.create(0)
	for _ in 0 upto 3 'each'
		last = stash(holder, cells: last)
		last.push(1)
	end 'each'
	let kept = try holder.get(2) otherwise TallyArray.create(0)
	print("{holder.count()} {last.count()} {kept.count()}\n")
	return 0
end 'main'
```
```stdout
3 3 2
```
```exitcode
0
```

<!-- test: a-closure-that-returns-a-small-value-tuple-is-read-through-a-function-value -->
A closure builds a small value tuple, with the second element chosen by a conditional, and is called directly
and through a function value. Both calls must read the same pair back.
```maxon
typealias Num = int(0 to 1000)

typealias PairOp = function(Num, Num) returns (Num, Num)

function apply(op PairOp, a Num, b Num) returns Num
	let pair = op(a, b)
	return try pair.0 + pair.1 otherwise panic("out of range")
end 'apply'

function main() returns ExitCode
	let widen = function(a Num, b Num) gives (try a + 1 otherwise panic("out of range"), (try b + 2 otherwise panic("out of range")) if a > 5 else b)
	let direct = widen(10, 20)
	let miss = widen(1, 2)
	print("{direct.0} {direct.1} {miss.0} {miss.1} {apply(widen, a: 10, b: 20)}\n")
	return 0
end 'main'
```
```stdout
11 22 2 2 33
```
```exitcode
0
```

<!-- test: a-closure-that-returns-its-parameter-balances-through-a-rebound-var -->
The closure's whole body is its array parameter, so the function behind the value returns one of its parameters. The caller rebinds its `var` through the closure on every lap and writes through the result.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function main() returns ExitCode
	let same = function(cells TallyArray) gives cells.clone()
	var last = TallyArray.create(0)
	for _ in 0 upto 9 'each'
		last = same(last)
		last.push(1)
	end 'each'
	print("{last.count()}\n")
	return 0
end 'main'
```
```stdout
9
```
```exitcode
0
```

<!-- test: a-recursive-function-that-returns-its-parameter-balances -->
`descend` recurses, consuming its parameter and handing it on: each level moves the record into a `var`, pushes, and returns what the inner call returned, so the five pushes and five zeros land in one array and it is released once.
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyArray = Array with Tally

function descend(consumes cells TallyArray, depth Tally) returns TallyArray
	if depth == 0 'bottom'
		return cells
	end 'bottom'
	var own = cells
	own.push(depth)
	var inner = descend(own, depth: depth - 1)
	inner.push(0)
	return inner
end 'descend'

function main() returns ExitCode
	var cells = TallyArray.create(0)
	cells = descend(cells, depth: 5)
	print("{cells.count()}\n")
	return 0
end 'main'
```
```stdout
10
```
```exitcode
0
```
