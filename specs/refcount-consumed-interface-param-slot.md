---
feature: consumed-interface-param
status: stable
keywords: [interface, param, consumes, clone, loop, borrow, memory]
category: memory-safety
---

# A Consumed Interface Parameter Is Owned Once

## Documentation

A `consumes` parameter of interface type is a value the function owns. It reaches one consumer by a move, and a
function that gives it away more than once clones it for every consumer but the last (`Payload extends Copyable`):

- **Pre-loop borrow + loop consume.** A function that lends the parameter to a callee before a loop and gives a clone
  of it away on every trip reads the same parameter each time, and drops the one reference it owns once, at its
  exit.
- **Straight-line multiple consume.** A function that gives the parameter to two containers clones it for the first and
  moves it into the last; moving it twice is a use after the move (E3102).

Both cases run on every target, `wasm32-wasi` included, and return **34** and **22** there as everywhere else.

## Tests

<!-- test: pre-loop-borrow-then-loop-consume -->
A consumed interface parameter borrowed before a loop and given away inside it: each trip of the loop hands the callee
a clone of the parameter, so the one reference the function owns is dropped once at its exit, after the loop has
re-read it.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias ItemArray = Array with Integer

interface Payload extends Copyable
	function tag() returns Integer
end 'Payload'

type Desc implements Payload
	export var v as Integer

	static function create(x Integer) returns Desc
		return Self{v: x}
	end 'create'

	function tag() returns Integer
		return self.v
	end 'tag'
end 'Desc'

type Holder
	export var p as Payload

	static function create(consumes p Payload) returns Holder
		return Holder{p: p}
	end 'create'

	function run() returns Integer
		return self.p.tag()
	end 'run'
end 'Holder'

function borrowCount(p Payload, base Integer) returns Integer
	var acc = base
	for _ in 0 upto 2 'r'
		acc = try acc + p.tag() otherwise panic("out of range")
	end 'r'
	return acc
end 'borrowCount'

function forFunc(item Integer, consumes p Payload) returns Integer
	let h = Holder.create(p)
	return try h.run() + item otherwise panic("out of range")
end 'forFunc'

function withTarget(items ItemArray, consumes p Payload) returns Integer
	let n = borrowCount(p, base: items.count() as Integer)
	if n == 0 'empty'
		return 0
	end 'empty'
	var total = 0 as Integer
	for item in items 'each'
		total = try total + forFunc(item, p: p.clone()) otherwise panic("out of range")
	end 'each'
	return try total + n otherwise panic("out of range")
end 'withTarget'

function withX64(items ItemArray) returns Integer
	let p = Desc.create(5)
	return withTarget(items, p: p)
end 'withX64'

function main() returns ExitCode
	var items = ItemArray.create(0)
	items.push(1)
	items.push(2)
	items.push(3)
	return try withX64(items) as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
34
```

<!-- test: straight-line-multiple-consume -->
A consumed interface parameter moved into two separate containers is cloned for all but the last, so the one
reference the function owns is moved once, to the last consumer.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Payload extends Copyable
	function tag() returns Integer
end 'Payload'

type Desc implements Payload
	export var v as Integer

	static function create(x Integer) returns Desc
		return Self{v: x}
	end 'create'

	function tag() returns Integer
		return self.v
	end 'tag'
end 'Desc'

type Holder
	export var p as Payload

	static function create(consumes p Payload) returns Holder
		return Holder{p: p}
	end 'create'

	function run() returns Integer
		return self.p.tag()
	end 'run'
end 'Holder'

function twice(item Integer, consumes p Payload) returns Integer
	let h1 = Holder.create(p.clone())
	let a = h1.run()
	let h2 = Holder.create(p)
	let b = h2.run()
	return try a + b + item otherwise panic("out of range")
end 'twice'

function driver() returns Integer
	let p = Desc.create(9)
	return twice(4, p: p)
end 'driver'

function main() returns ExitCode
	return try driver() as ExitCode otherwise panic("out of range")
end 'main'
```
```exitcode
22
```
