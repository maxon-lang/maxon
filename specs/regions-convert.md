---
feature: regions-convert
status: experimental
keywords: [function type, interface, conformer, closure, mutates self, mutates captures, frozen, conversion]
category: semantics
---

# Converting closures and conformers to function types and requirements

## Documentation

A function type and an interface requirement carry the conventions of their parameters: a function whose parameter is
`mutates` or `consumes` does not convert to a function type that declares it plain, and the other way round, whatever the
callee does with it (`E3005`). A closure writes what it captured only where its function type is `mutates captures`; a
write elsewhere is `E3210`, and a value of a `mutates captures` type cannot be called through frozen or read-only data
(`E3197`). Frozen data is another type than plain data, so a frozen argument at a plain parameter, or an assignment of
frozen data to a plain variable, is `E3005`. A function type promises nothing about waiting: a function that awaits
converts to it. A requirement whose conformers write the receiver is declared `mutates self`, and a requirement that
takes an argument `consumes` moves the caller's value into the call. Every fact is local to the declaration, so
separately compiled libraries stay sound.

## Tests

<!-- test: conformer-writing-receiver-needs-mutable-self -->
`Bag.grow` writes its receiver, and `Grows.grow` is read-only unless declared `mutates self`.

```maxon
typealias Tally = int(0 to u64.max)

interface Grows
	function grow(by Tally)
end 'Grows'

type Bag implements Grows
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function grow(by Tally)
		self.total = try self.total + by otherwise panic("out of range")
	end 'grow'

	function size() returns Tally
		return self.total
	end 'size'
end 'Bag'

function stretch(g Grows)
	g.grow(5)
end 'stretch'

function main() returns ExitCode
	var bag = Bag.create()
	stretch(bag)
	print("{bag.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: specs/regions-convert/conformer-writing-receiver-needs-mutable-self.maxon:15:11: 'Bag.grow' writes its receiver, but 'Grows.grow' does not declare `mutates self`
```

<!-- test: mutable-function-type-accepts-writer -->
`Tallier` is a `mutates captures` function type, so a closure that writes the record it captured converts to it, and the running total survives between the two calls.

```maxon
typealias Tally = int(0 to u64.max)

typealias Tallier = function(Tally) returns Tally mutates captures

type Total
	var sum as Tally

	static function create() returns Self
		return Self{sum: 0}
	end 'create'

	function bump(mutates self, n Tally) returns Tally
		self.sum = try self.sum + n otherwise panic("out of range")
		return self.sum
	end 'bump'
end 'Total'

function feed(mutates tallier Tallier) returns Tally
	let first = tallier(3)
	let second = tallier(4)
	return try first + second otherwise panic("out of range")
end 'feed'

function main() returns ExitCode
	let total = Total.create()
	let result = feed(function(n) gives total.bump(n))
	print("{result}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
10
```

<!-- test: a-function-that-awaits-converts-to-a-function-type -->
`slow` awaits a coroutine, and a function type promises nothing about waiting, so `slow` converts to `Step` and the call through it returns what the coroutine answered.

```maxon
typealias Tally = int(0 to u64.max)

typealias Step = function(Tally) returns Tally

function work(n Tally) returns Tally
	sleep(1)
	return try n + 1 otherwise panic("out of range")
end 'work'

function slow(n Tally) returns Tally
	let pending = async work(n)
	return await pending
end 'slow'

function apply(step Step) returns Tally
	return step(1)
end 'apply'

function main() returns ExitCode
	let n = apply(slow)
	print("{n}\n")
	return 0
end 'main'
```
```stdout
2
```
```exitcode
0
```

<!-- test: mutates-captures-function-called-through-frozen -->
A function of a `mutates captures` type may write what it captured, so it cannot be called through frozen data.

```maxon
typealias Tally = int(0 to u64.max)

typealias Tallier = function(Tally) returns Tally mutates captures

type Holder
	export var tallier as Tallier

	static function create() returns Self
		return Self{tallier: function(n Tally) gives try n + 1 otherwise panic("out of range")}
	end 'create'
end 'Holder'

function bump(holder frozen with Holder) returns Tally
	return holder.tallier(1)
end 'bump'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3197: <fragment>:15:16: calling 'holder.tallier' changes the state its closure holds, since 'Tallier' mutates captures, so it needs a place that may be changed: 'holder.tallier' is part of a frozen value, whose contents are immutable and shared with its other owners; change a copy instead: 'var c = thaw(...)'
```

<!-- test: frozen-argument-to-a-mutates-function-parameter-refused -->
`Edit` declares its parameter `mutates`, so the call `edit(pinned)` with a frozen box is refused where it is written: frozen data is not the plain type the parameter takes.

```maxon
typealias Tally = int(0 to u64.max)

typealias Edit = function(mutates Box)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function bump(mutates b Box)
	b.n = try b.n + 1 otherwise panic("out of range")
end 'bump'

function run(edit Edit)
	var pinned = freeze(Box.create(1))
	edit(pinned)
end 'run'

function main() returns ExitCode
	run(bump)
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-convert/frozen-argument-to-a-mutates-function-parameter-refused.maxon:20:7: the mutates parameter '1' of 'Edit' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: a-local-array-handed-to-a-consumes-requirement-parameter-is-moved -->
`Sink.take` declares `items` `consumes`, so `spare` moves into the call and the read of it afterwards is refused.

```maxon
typealias LineArray = Array with String

interface Sink
	function take(mutates self, consumes items LineArray)
end 'Sink'

type Counter implements Sink
	var total as Count

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function take(mutates self, consumes items LineArray)
		self.total = try self.total + items.count() otherwise panic("out of range")
	end 'take'
end 'Counter'

function feed(consumes sink Sink)
	var target = sink
	var spare = LineArray.create(0)
	spare.push("a")
	target.take(spare)
	print("{spare.count()}\n")
end 'feed'

function main() returns ExitCode
	feed(Counter.create())
	return 0
end 'main'
```
```maxoncstderr
error E3102: <fragment>:25:10: use of moved value 'spare': its ownership moved to parameter 'items'; copy it with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: a-function-with-a-consumes-parameter-does-not-fit-a-plain-function-type -->
`count` takes its array `consumes`, and `Take` declares a plain parameter, so `count` is not a `Take`: the convention of a parameter is part of the function type.

```maxon
typealias LineArray = Array with String

typealias Take = function(LineArray)

function count(consumes items LineArray)
	print("{items.count()}\n")
end 'count'

function feed(take Take)
	var spare = LineArray.create(0)
	spare.push("a")
	take(spare)
end 'feed'

function main() returns ExitCode
	feed(count)
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:17:2: argument type mismatch for 'take': expected 'fn(Array with String)', got 'fn(consumes Array with String)'
```

<!-- test: closure-writing-a-capture-needs-a-mutates-captures-type -->
A closure whose body writes what it captured is refused where its type does not declare `mutates captures`; a `let` bound to it has the plain type the closure is inferred at.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function touch(mutates box Box) returns Tally
	box.n = try box.n + 1 otherwise panic("out of range")
	return box.n
end 'touch'

function main() returns ExitCode
	var e = Box.create(0)
	let bump = function() gives touch(e)
	print("{bump()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3210: <fragment>:19:36: function value for 'fn() returns Tally' writes data it captured, but 'fn() returns Tally' does not declare `mutates captures`
```

<!-- test: a-variable-the-back-edge-assigns-frozen-data-is-refused-whatever-closure-captures-it -->
Each trip builds `bump` over `e`, and `e = pinned` hands the next trip frozen data: frozen data is another type than the plain `Box` that `e` holds, so the assignment is refused.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function touch(mutates box Box) returns Tally
	box.n = try box.n + 1 otherwise panic("out of range")
	return box.n
end 'touch'

function edit(pinned frozen with Box, rounds Tally) returns Tally
	var e = Box.create(0)
	var i = 0 as Tally
	var sum = 0 as Tally
	while i < rounds 'again'
		let bump = function() gives touch(e)
		sum = try sum + bump() otherwise panic("out of range")
		e = pinned
		i = try i + 1 otherwise panic("out of range")
	end 'again'
	return sum
end 'edit'

function main() returns ExitCode
	let pinned = freeze(Box.create(1))
	print("{edit(pinned, rounds: 2)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3005: <fragment>:24:3: cannot assign a value of type 'frozen with Box' to variable 'e', which holds 'Box'
```

<!-- test: mutates-captures-closure-writing-frozen-data-it-captured-is-refused -->
`Bump` is a `mutates captures` type, but `e` holds frozen data, which `touch` cannot take where it takes a plain `Box`, so the closure is refused where it writes through it.

```maxon
typealias Tally = int(0 to u64.max)

typealias Bump = function() returns Tally mutates captures

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

function touch(mutates box Box) returns Tally
	box.n = try box.n + 1 otherwise panic("out of range")
	return box.n
end 'touch'

function call(mutates bump Bump) returns Tally
	return bump()
end 'call'

function main() returns ExitCode
	var e = freeze(Box.create(1))
	print("{call(function() gives touch(e))}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3197: specs/regions-convert/mutates-captures-closure-writing-frozen-data-it-captured-is-refused.maxon:25:38: the mutates parameter 'box' of 'touch' would change or keep the contents of a frozen value, which are immutable and shared; pass an owned copy: 'thaw(...)'
```

<!-- test: conformer-leaving-an-isolated-requirement-parameter-unmarked-is-refused -->
A conformer that leaves the requirement's `mutates self` and `consumes` parameter unmarked does not conform, and the refusal prints what differs.

```maxon
typealias Tally = int(0 to u64.max)

type Box
	export var n as Tally

	static function create(n Tally) returns Self
		return Self{n: n}
	end 'create'
end 'Box'

interface Sink
	function take(mutates self, consumes box Box)
end 'Sink'

type Counter implements Sink
	var total as Tally

	static function create() returns Self
		return Self{total: 0}
	end 'create'

	function take(box Box)
		self.total = self.total + box.n
	end 'take'

	function size() returns Tally
		return self.total
	end 'size'
end 'Counter'

function main() returns ExitCode
	var counter = Counter.create()
	counter.take(Box.create(3))
	print("{counter.size()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3016: specs/regions-convert/conformer-leaving-an-isolated-requirement-parameter-unmarked-is-refused.maxon:16:6: Partial interface implementation: type 'Counter' has 1 method(s) with wrong signature:
  - take(box Box) returns void (expected take(mutates self, consumes box Box) returns void)
```

<!-- test: mutable-function-alias-declared-in-an-extension-is-called-with-two-arguments -->
`Joiner` is a `mutates captures` function alias declared inside an extension, and `join(first, second)` calls it with two arguments through the alias's function type like any other function value.

```maxon
extension Array
	typealias Joiner = function(Element, Element) returns Ordering mutates captures

	function best(mutates join Joiner) returns Ordering
		return join(try self.get(0) otherwise panic("first"), try self.get(1) otherwise panic("second"))
	end 'best'
end 'Array'

function main() returns ExitCode
	let xs = [1 as Count, 2 as Count]
	let order = xs.best(function(a, b) gives a.compare(b))
	print("{order.name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
lessThan
```
