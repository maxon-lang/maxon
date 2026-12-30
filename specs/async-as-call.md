---
feature: async-as-call
status: experimental
keywords: [async, await, coroutine, promise, method, closure, lazy, lend, cancel, trace]
category: concurrency
---

# `async` takes every call

## Documentation

`async f(x)` starts the direct call `f(x)` as a coroutine, and takes and refuses what the direct call does: a method, a
call through an interface or a function value, a built-in, and a call with a lazy parameter. Awaited, it gives the
value and has the effects of the direct call. A promise that is kept holds what the coroutine was given until it is
awaited or cancelled, and a cancel before the coroutine starts drops each value the coroutine owns once.

## Tests

### A method that reads `self`

<!-- test: method-reading-self.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function show(add Integer) returns Integer
		print("in show\n")
		return try self.n + add otherwise 0
	end 'show'
end 'Counter'

function main() returns ExitCode
	let c = Counter.make(40)
	let direct = c.show(2)
	let started = await async c.show(2)
	print("{direct} {started} n {c.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in show
in show
42 42 n 40
```

<!-- test: method-reading-self.kept -->
The receiver is lent to be read, so the caller reads it while the promise is pending.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function show(add Integer) returns Integer
		print("in show\n")
		return try self.n + add otherwise 0
	end 'show'
end 'Counter'

function main() returns ExitCode
	let c = Counter.make(40)
	let p = async c.show(2)
	print("between {c.n}\n")
	let kept = await p
	print("{kept} n {c.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between 40
in show
42 n 40
```

### A method that mutates `self`

<!-- test: method-mutating-self.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function bump(mutates self) returns Integer
		print("in bump\n")
		self.n = try self.n + 1 otherwise 0
		return self.n
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var a = Counter.make(40)
	var b = Counter.make(40)
	let direct = a.bump()
	let started = await async b.bump()
	print("{direct} {started} n {a.n} {b.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in bump
in bump
41 41 n 41 41
```

<!-- test: method-mutating-self.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function bump(mutates self) returns Integer
		print("in bump\n")
		self.n = try self.n + 1 otherwise 0
		return self.n
	end 'bump'
end 'Counter'

function main() returns ExitCode
	var c = Counter.make(40)
	let p = async c.bump()
	print("between\n")
	let kept = await p
	print("{kept} n {c.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in bump
41 n 41
```

### A method that consumes `self`

<!-- test: method-consuming-self.both-forms -->
```maxon
typealias Tag = int(0 to 1000)

type Parcel
	export var label as String

	static function make(n Tag) returns Self
		return Self{label: "parcel number {n}, long enough to lie on the heap"}
	end 'make'

	function open(consumes self) returns String
		print("in open\n")
		return "opened {self.label}"
	end 'open'
end 'Parcel'

function main() returns ExitCode
	let a = Parcel.make(1)
	let b = Parcel.make(1)
	let direct = a.open()
	let started = await async b.open()
	print("{direct}\n{started}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in open
in open
opened parcel number 1, long enough to lie on the heap
opened parcel number 1, long enough to lie on the heap
```

<!-- test: method-consuming-self.kept -->
```maxon
typealias Tag = int(0 to 1000)

type Parcel
	export var label as String

	static function make(n Tag) returns Self
		return Self{label: "parcel number {n}, long enough to lie on the heap"}
	end 'make'

	function open(consumes self) returns String
		print("in open\n")
		return "opened {self.label}"
	end 'open'
end 'Parcel'

function main() returns ExitCode
	let parcel = Parcel.make(1)
	let p = async parcel.open()
	print("between\n")
	let kept = await p
	print("{kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in open
opened parcel number 1, long enough to lie on the heap
```

### A method of a String

A method that an extension gives `String`, and one the compiler lowers in place.

<!-- test: method-of-a-string.both-forms -->
```maxon
typealias Times = int(0 to 1000)

extension String
	function shout(times Times) returns String
		print("in shout\n")
		return "{self}! x{times}"
	end 'shout'
end 'String'

function main() returns ExitCode
	let word = "a word long enough to lie on the heap {1}"
	let direct = word.shout(2)
	let started = await async word.shout(2)
	let size = word.byteLength()
	let startedSize = await async word.byteLength()
	print("{direct}\n{started}\n{size} {startedSize}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in shout
in shout
a word long enough to lie on the heap 1! x2
a word long enough to lie on the heap 1! x2
39 39
```

<!-- test: method-of-a-string.kept -->
```maxon
typealias Times = int(0 to 1000)

extension String
	function shout(times Times) returns String
		print("in shout\n")
		return "{self}! x{times}"
	end 'shout'
end 'String'

function main() returns ExitCode
	let word = "a word long enough to lie on the heap {1}"
	let p = async word.shout(2)
	print("between {word}\n")
	let kept = await p
	let q = async word.byteLength()
	print("between again\n")
	let size = await q
	print("{kept} {size}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between a word long enough to lie on the heap 1
in shout
between again
a word long enough to lie on the heap 1! x2 39
```

### A method that throws

<!-- test: method-that-throws.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

enum Bad implements Error
	empty
end 'Bad'

type Stock
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function take(mutates self) returns Integer throws Bad
		print("in take {self.n}\n")
		if self.n == 0 then throw Bad.empty
		self.n = try self.n - 1 otherwise 0
		return self.n
	end 'take'
end 'Stock'

function main() returns ExitCode
	var a = Stock.make(1)
	var b = Stock.make(1)
	let first = try a.take() otherwise 99
	let second = try a.take() otherwise 99
	let startedFirst = try await async b.take() otherwise 99
	let startedSecond = try await async b.take() otherwise 99
	print("{first} {second} {startedFirst} {startedSecond}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in take 1
in take 0
in take 1
in take 0
0 99 0 99
```

<!-- test: method-that-throws.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

enum Bad implements Error
	empty
end 'Bad'

type Stock
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function take(mutates self) returns Integer throws Bad
		print("in take {self.n}\n")
		if self.n == 0 then throw Bad.empty
		self.n = try self.n - 1 otherwise 0
		return self.n
	end 'take'
end 'Stock'

function main() returns ExitCode
	var stock = Stock.make(1)
	let p = async stock.take()
	print("between\n")
	let first = try await p otherwise 99
	let q = async stock.take()
	print("between again\n")
	let second = try await q otherwise 99
	print("{first} {second}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in take 1
between again
in take 0
0 99
```

### A method of a generic type

<!-- test: method-of-a-generic-type.both-forms -->
```maxon
type Holder uses T where T implements Copyable
	var item as T

	static function of(consumes item T) returns Self
		return Self{item: item}
	end 'of'

	function copied() returns T
		print("in copied\n")
		return self.item.clone()
	end 'copied'
end 'Holder'

typealias NameHolder = Holder with String

function main() returns ExitCode
	let holder = NameHolder.of("a name long enough to lie on the heap {1}")
	let direct = holder.copied()
	let started = await async holder.copied()
	print("{direct}\n{started}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in copied
in copied
a name long enough to lie on the heap 1
a name long enough to lie on the heap 1
```

<!-- test: method-of-a-generic-type.kept -->
```maxon
type Holder uses T where T implements Copyable
	var item as T

	static function of(consumes item T) returns Self
		return Self{item: item}
	end 'of'

	function copied() returns T
		print("in copied\n")
		return self.item.clone()
	end 'copied'
end 'Holder'

typealias NameHolder = Holder with String

function main() returns ExitCode
	let holder = NameHolder.of("a name long enough to lie on the heap {1}")
	let p = async holder.copied()
	print("between\n")
	let kept = await p
	print("{kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in copied
a name long enough to lie on the heap 1
```

### A method of an interface value

<!-- test: method-of-an-interface-value.both-forms -->
```maxon
export typealias Integer = int(i64.min to i64.max)

interface Shape
	function area(k Integer) returns Integer
end 'Shape'

type Box implements Shape
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	export function area(k Integer) returns Integer
		print("in area\n")
		return try self.n * k otherwise 0
	end 'area'
end 'Box'

function use(s Shape)
	let direct = s.area(3)
	let started = await async s.area(3)
	print("{direct} {started}\n")
end 'use'

function main() returns ExitCode
	use(Box.make(14))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in area
in area
42 42
```

<!-- test: method-of-an-interface-value.kept -->
```maxon
export typealias Integer = int(i64.min to i64.max)

interface Shape
	function area(k Integer) returns Integer
end 'Shape'

type Box implements Shape
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	export function area(k Integer) returns Integer
		print("in area\n")
		return try self.n * k otherwise 0
	end 'area'
end 'Box'

function use(s Shape)
	let p = async s.area(3)
	print("between\n")
	let kept = await p
	print("{kept}\n")
end 'use'

function main() returns ExitCode
	use(Box.make(14))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in area
42
```

### A method through a generic bound

<!-- test: method-through-a-generic-bound.both-forms -->
```maxon
export typealias Integer = int(i64.min to i64.max)

interface Shape
	function area(k Integer) returns Integer
end 'Shape'

type Box implements Shape
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	export function area(k Integer) returns Integer
		print("in area\n")
		return try self.n * k otherwise 0
	end 'area'
end 'Box'

function use(s T) uses T where T implements Shape
	let direct = s.area(3)
	let started = await async s.area(3)
	print("{direct} {started}\n")
end 'use'

function main() returns ExitCode
	use(Box.make(14))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in area
in area
42 42
```

<!-- test: method-through-a-generic-bound.kept -->
```maxon
export typealias Integer = int(i64.min to i64.max)

interface Shape
	function area(k Integer) returns Integer
end 'Shape'

type Box implements Shape
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	export function area(k Integer) returns Integer
		print("in area\n")
		return try self.n * k otherwise 0
	end 'area'
end 'Box'

function use(s T) uses T where T implements Shape
	let p = async s.area(3)
	print("between\n")
	let kept = await p
	print("{kept}\n")
end 'use'

function main() returns ExitCode
	use(Box.make(14))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in area
42
```

### A closure

<!-- test: closure.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

function said(x Integer) returns Integer
	print("in closure\n")
	return x
end 'said'

function main() returns ExitCode
	let k = 40 as Integer
	let name = "a captured name long enough to lie on the heap {1}"
	let add = function(x Integer) gives try said(x) + k otherwise 0
	let tagged = function(x Integer) gives "{name}: {said(x)}"
	let direct = add(2)
	let started = await async add(2)
	let text = tagged(3)
	let startedText = await async tagged(3)
	print("{direct} {started}\n{text}\n{startedText}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in closure
in closure
in closure
in closure
42 42
a captured name long enough to lie on the heap 1: 3
a captured name long enough to lie on the heap 1: 3
```

<!-- test: closure.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

function said(x Integer) returns Integer
	print("in closure\n")
	return x
end 'said'

function main() returns ExitCode
	let name = "a captured name long enough to lie on the heap {1}"
	let tagged = function(x Integer) gives "{name}: {said(x)}"
	let p = async tagged(3)
	print("between\n")
	let kept = await p
	print("{kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in closure
a captured name long enough to lie on the heap 1: 3
```

### A closure that changes what it captured

<!-- test: closure-changing-a-capture.both-forms -->
Each of the two closures changes a row of its own. The second call of each shows that the change of the first one stayed.
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

typealias Act = function() returns Integer mutates captures

function step(mutates row Row) returns Integer
	row.n = try row.n + 1 otherwise 0
	print("in closure\n")
	return row.n
end 'step'

function main() returns ExitCode
	var first = Row.make(40)
	var second = Row.make(40)
	var a = (function() gives step(first)) as Act
	var b = (function() gives step(second)) as Act
	let direct = a()
	let started = await async b()
	let againDirect = a()
	let againStarted = b()
	print("{direct} {started} again {againDirect} {againStarted}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in closure
in closure
in closure
in closure
41 41 again 42 42
```

<!-- test: closure-changing-a-capture.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

typealias Act = function() returns Integer mutates captures

function step(mutates row Row) returns Integer
	row.n = try row.n + 1 otherwise 0
	print("in closure\n")
	return row.n
end 'step'

function main() returns ExitCode
	var row = Row.make(40)
	var counter = (function() gives step(row)) as Act
	let p = async counter()
	print("between\n")
	let kept = await p
	let again = counter()
	print("{kept} again {again}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in closure
in closure
41 again 42
```

### A function value

A function value that a call gave, one a parameter holds, and the result of a call, called where it is.

<!-- test: function-value.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Step = function(Integer) returns Integer

function double(x Integer) returns Integer
	print("in double\n")
	return try x * 2 otherwise 0
end 'double'

function pickStep() returns Step
	return double
end 'pickStep'

function apply(f Step)
	let direct = f(21)
	let started = await async f(21)
	print("parameter {direct} {started}\n")
end 'apply'

function main() returns ExitCode
	let f = pickStep()
	let direct = f(21)
	let started = await async f(21)
	print("local {direct} {started}\n")
	apply(double)
	let given = pickStep()(4)
	let startedGiven = await async pickStep()(4)
	print("result {given} {startedGiven}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in double
in double
local 42 42
in double
in double
parameter 42 42
in double
in double
result 8 8
```

<!-- test: function-value.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Step = function(Integer) returns Integer

function double(x Integer) returns Integer
	print("in double\n")
	return try x * 2 otherwise 0
end 'double'

function apply(f Step)
	let p = async f(21)
	print("between\n")
	let kept = await p
	print("{kept}\n")
end 'apply'

function main() returns ExitCode
	apply(double)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in double
42
```

### A built-in method of a value

<!-- test: built-in-method.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Nums = Array with Integer

function main() returns ExitCode
	let nums = Nums from [1, 2, 3]
	let direct = nums.count()
	let started = await async nums.count()
	print("{direct} {started}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3
```

<!-- test: built-in-method.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Nums = Array with Integer

function main() returns ExitCode
	let nums = Nums from [1, 2, 3]
	let p = async nums.count()
	print("between {nums.count()}\n")
	let kept = await p
	print("{kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between 3
3
```

### A built-in function

<!-- test: built-in-function.both-forms -->
```maxon
typealias Real = float(f64.min to f64.max)

function main() returns ExitCode
	let x = 41.5 as Real
	let direct = try trunc(x) otherwise panic("41.5 fits a word")
	let started = try await async trunc(x) otherwise panic("41.5 fits a word")
	print("{direct} {started}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
41 41
```

<!-- test: built-in-function.kept -->
The argument is a scalar, copied at the start: the change after it is not what the coroutine reads.
```maxon
typealias Real = float(f64.min to f64.max)

function main() returns ExitCode
	var x = 41.5 as Real
	let p = async trunc(x)
	x = 7.5
	print("between {x}\n")
	let kept = try await p otherwise panic("41.5 fits a word")
	print("{kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between 7.5
41
```

### A built-in static of a generic type

<!-- test: built-in-generic-static.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Nums = Array with Integer

function main() returns ExitCode
	let direct = Nums.create(3)
	let started = await async Nums.create(3)
	print("{direct.count()} {started.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3 3
```

<!-- test: built-in-generic-static.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Nums = Array with Integer

function main() returns ExitCode
	let p = async Nums.create(3)
	print("between\n")
	let kept = await p
	print("{kept.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
3
```

### `freeze`

<!-- test: built-in-freeze.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function main() returns ExitCode
	let a = Row.make(7)
	let b = Row.make(7)
	let direct = freeze(a)
	let started = await async freeze(b)
	print("{direct.n} {started.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
7 7
```

<!-- test: built-in-freeze.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function main() returns ExitCode
	let row = Row.make(7)
	let p = async freeze(row)
	print("between\n")
	let kept = await p
	print("{kept.n}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
7
```

### `exchange`

Of a scalar and of a String, whose new value is a temporary that the call takes.

<!-- test: built-in-exchange.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	var a = 1 as Integer
	var b = 1 as Integer
	let direct = exchange(a, value: 2)
	let started = await async exchange(b, value: 2)
	print("{direct} {started} now {a} {b}\n")
	var first = "the first name, long enough to lie on the heap {1}"
	var second = "the first name, long enough to lie on the heap {1}"
	let old = exchange(first, value: "the next name {2}")
	let startedOld = await async exchange(second, value: "the next name {2}")
	print("{old}\n{startedOld}\n{first} / {second}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 1 now 2 2
the first name, long enough to lie on the heap 1
the first name, long enough to lie on the heap 1
the next name 2 / the next name 2
```

<!-- test: built-in-exchange.kept -->
```maxon
function main() returns ExitCode
	var name = "the first name, long enough to lie on the heap {1}"
	let p = async exchange(name, value: "the next name {2}")
	print("between\n")
	let old = await p
	print("{old}\n{name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
the first name, long enough to lie on the heap 1
the next name 2
```

### A built-in of the raw surface

<!-- test: built-in-of-the-raw-surface.both-forms -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	let direct = __Builtins.currentProcessId()
	let started = await async __Builtins.currentProcessId()
	print("{direct == started} {direct > 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
true true
```

<!-- test: built-in-of-the-raw-surface.kept -->
<!-- tier: stdlib -->
```maxon
function main() returns ExitCode
	let direct = __Builtins.currentProcessId()
	let p = async __Builtins.currentProcessId()
	print("between\n")
	let kept = await p
	print("{direct == kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
true
```

### A float result

Of a function, a method, a closure, a built-in and an instance of a generic function.

<!-- test: float-result.both-forms -->
```maxon
typealias Real = float(f64.min to f64.max)

type Scale
	export var by as Real

	static function make(by Real) returns Self
		return Self{by: by}
	end 'make'

	function applied(x Real) returns Real
		print("in applied\n")
		return x * self.by
	end 'applied'
end 'Scale'

function half(x Real) returns Real
	print("in half\n")
	return x / 2.0
end 'half'

function same(a T) uses T returns T where T implements Copyable
	print("in same\n")
	return a.clone()
end 'same'

function main() returns ExitCode
	let scale = Scale.make(1.5)
	let third = function(x Real) gives x / 4.0
	let x = 2.5 as Real
	print("{half(5.0)} {await async half(5.0)}\n")
	print("{scale.applied(x)} {await async scale.applied(x)}\n")
	print("{third(x)} {await async third(x)}\n")
	print("{sqrt(16.0)} {await async sqrt(16.0)}\n")
	print("{same(x)} {await async same(x)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in half
in half
2.5 2.5
in applied
in applied
3.75 3.75
0.625 0.625
4.0 4.0
in same
in same
2.5 2.5
```

<!-- test: float-result.kept -->
```maxon
typealias Real = float(f64.min to f64.max)

function half(x Real) returns Real
	print("in half\n")
	return x / 2.0
end 'half'

function same(a T) uses T returns T where T implements Copyable
	print("in same\n")
	return a.clone()
end 'same'

function main() returns ExitCode
	let p = async half(5.0)
	print("between\n")
	let halved = await p
	let q = async sqrt(16.0)
	print("between again\n")
	let root = await q
	let r = async same(2.5 as Real)
	print("between a third time\n")
	let kept = await r
	print("{halved} {root} {kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in half
between again
between a third time
in same
2.5 4.0 2.5
```

### `mutates` of an element

An element of an array of records, and a byte of a byte array.

<!-- test: mutates-an-element.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

typealias Rows = Array with Row

function bump(mutates row Row) returns Integer
	row.n = try row.n + 1 otherwise 0
	print("in bump\n")
	return row.n
end 'bump'

function raise(mutates b Byte)
	b = 9
	print("in raise\n")
end 'raise'

function main() returns ExitCode
	var rows = Rows from [Row.make(1), Row.make(1)]
	var bytes = ByteArray from [1, 1]
	let direct = bump(try rows.get(0) otherwise panic("none"))
	let started = await async bump(try rows.get(1) otherwise panic("none"))
	raise(try bytes.get(0) otherwise panic("none"))
	await async raise(try bytes.get(1) otherwise panic("none"))
	let first = (try rows.get(0) otherwise panic("none")).n
	let second = (try rows.get(1) otherwise panic("none")).n
	print("{direct} {started} rows {first} {second}\n")
	print("bytes {try bytes.get(0) otherwise panic("none")} {try bytes.get(1) otherwise panic("none")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in bump
in bump
in raise
in raise
2 2 rows 2 2
bytes 9 9
```

<!-- test: mutates-an-element.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

typealias Rows = Array with Row

function bump(mutates row Row) returns Integer
	row.n = try row.n + 1 otherwise 0
	print("in bump\n")
	return row.n
end 'bump'

function raise(mutates b Byte)
	b = 9
	print("in raise\n")
end 'raise'

function main() returns ExitCode
	var rows = Rows from [Row.make(1)]
	var bytes = ByteArray from [1]
	let p = async bump(try rows.get(0) otherwise panic("none"))
	print("between\n")
	let kept = await p
	let q = async raise(try bytes.get(0) otherwise panic("none"))
	print("between again\n")
	await q
	let row = (try rows.get(0) otherwise panic("none")).n
	print("{kept} row {row} byte {try bytes.get(0) otherwise panic("none")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in bump
between again
in raise
2 row 2 byte 9
```

### `mutates` of a field of `self`

<!-- test: mutates-a-field-of-self.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function bump(mutates row Row) returns Integer
	row.n = try row.n + 1 otherwise 0
	print("in bump\n")
	return row.n
end 'bump'

type Holder
	export var row as Row

	static function make() returns Self
		return Self{row: Row.make(1)}
	end 'make'

	function run(mutates self)
		let direct = bump(self.row)
		print("{direct} now {self.row.n}\n")
	end 'run'

	function runStarted(mutates self)
		let started = await async bump(self.row)
		print("{started} now {self.row.n}\n")
	end 'runStarted'
end 'Holder'

function main() returns ExitCode
	var a = Holder.make()
	var b = Holder.make()
	a.run()
	b.runStarted()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in bump
2 now 2
in bump
2 now 2
```

<!-- test: mutates-a-field-of-self.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function bump(mutates row Row) returns Integer
	row.n = try row.n + 1 otherwise 0
	print("in bump\n")
	return row.n
end 'bump'

type Holder
	export var row as Row

	static function make() returns Self
		return Self{row: Row.make(1)}
	end 'make'

	function run(mutates self)
		let p = async bump(self.row)
		print("between\n")
		let kept = await p
		print("{kept} now {self.row.n}\n")
	end 'run'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	holder.run()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in bump
2 now 2
```

### `mutates` of a capture

A closure body is one expression, so the promise of such a call is awaited at once and has no kept form.

<!-- test: mutates-a-capture.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function bump(mutates row Row) returns Integer
	row.n = try row.n + 1 otherwise 0
	print("in bump\n")
	return row.n
end 'bump'

typealias Act = function() returns Integer mutates captures

function main() returns ExitCode
	var a = Row.make(1)
	var b = Row.make(1)
	var direct = (function() gives bump(a)) as Act
	var started = (function() gives await async bump(b)) as Act
	let first = direct()
	let startedFirst = started()
	let second = direct()
	let startedSecond = started()
	print("{first} {second} / {startedFirst} {startedSecond}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in bump
in bump
in bump
in bump
2 3 / 2 3
```

### A promise at a `let` parameter

The parameter reads the promise, so the promise stays the caller's to await. The yield lets the job run first, so
both reads see it complete.

<!-- test: a-promise-at-a-let-parameter.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Job = Promise with Integer

function work() returns Integer
	print("in work\n")
	return 7
end 'work'

function peek(p Job) returns bool
	print("in peek\n")
	return p.isComplete()
end 'peek'

function main() returns ExitCode
	let job = async work()
	Scheduler.yield()
	let direct = peek(job)
	let started = await async peek(job)
	print("{direct} {started}\n")
	print("got {await job}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in work
in peek
in peek
true true
got 7
```

<!-- test: a-promise-at-a-let-parameter.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Job = Promise with Integer

function work() returns Integer
	print("in work\n")
	return 7
end 'work'

function peek(p Job) returns bool
	print("in peek\n")
	return p.isComplete()
end 'peek'

function main() returns ExitCode
	let job = async work()
	Scheduler.yield()
	let p = async peek(job)
	print("between\n")
	let kept = await p
	print("{kept} got {await job}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in work
between
in peek
true got 7
```

### A field of a parameter that a closure reads

The call without `async` takes it, and so does the statement that awaits the coroutine it starts. A promise that is kept
is refused (`refused.a-closure-reads-what-the-coroutine-changes`).

<!-- test: a-closure-reads-a-parameter-whose-field-is-passed.awaited-at-once -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function bump(mutates row Row) returns Integer
	row.n = try row.n + 1 otherwise 0
	print("in bump\n")
	return row.n
end 'bump'

type Pair
	export var left as Row

	static function make() returns Self
		return Self{left: Row.make(1)}
	end 'make'
end 'Pair'

function direct(mutates pair Pair)
	let read = function() gives pair.left.n
	let r = bump(pair.left)
	print("{r} closure sees {read()}\n")
end 'direct'

function started(mutates pair Pair)
	let read = function() gives pair.left.n
	let r = await async bump(pair.left)
	print("{r} closure sees {read()}\n")
end 'started'

function main() returns ExitCode
	var a = Pair.make()
	var b = Pair.make()
	direct(a)
	started(b)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in bump
2 closure sees 2
in bump
2 closure sees 2
```

### An error that holds a borrow

The handler reads the walk the error carries, which borrows the caller's array.

<!-- test: an-error-that-holds-a-borrow.both-forms -->
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	print("in check\n")
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		held(w) gives w.current()
	end 'm'
end 'read'

function direct(items Nums)
	let r = try check(items) otherwise (e) 'h'
		print("caught {read(e)}\n")
		return
	end 'h'
	print("got {r}\n")
end 'direct'

function started(items Nums)
	let r = try await async check(items) otherwise (e) 'h'
		print("caught {read(e)}\n")
		return
	end 'h'
	print("got {r}\n")
end 'started'

function main() returns ExitCode
	var items = numbers(8)
	direct(items)
	started(items)
	items.push(1)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in check
caught 8
in check
caught 8
```

<!-- test: an-error-that-holds-a-borrow.kept -->
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	print("in check\n")
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function read(e Bad) returns Num
	return match e 'm'
		held(w) gives w.current()
	end 'm'
end 'read'

function started(items Nums)
	let p = async check(items)
	print("between {items.count()}\n")
	let r = try await p otherwise (e) 'h'
		print("caught {read(e)}\n")
		return
	end 'h'
	print("got {r}\n")
end 'started'

function main() returns ExitCode
	var items = numbers(8)
	started(items)
	items.push(1)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between 2
in check
caught 8
```

### A view of a temporary

The coroutine owns the array the view borrows, when the promise is kept too.

<!-- test: a-view-of-a-temporary.every-form -->
```maxon
typealias Names = Array with String

typealias Seen = ArrayView with String

function names() returns Names
	return ["the first name, long enough to lie on the heap {1}", "second {2}", "third {3}"]
end 'names'

function total(v Seen) returns Count
	var sum = 0 as Count
	for name in v 'each'
		sum = try sum + name.byteLength() otherwise 0
	end 'each'
	print("in total\n")
	return sum
end 'total'

function main() returns ExitCode
	let direct = total(try names().slice(0, endIndex: 2) otherwise panic("slice"))
	let atOnce = await async total(try names().slice(0, endIndex: 2) otherwise panic("slice"))
	let p = async total(try names().slice(0, endIndex: 2) otherwise panic("slice"))
	print("between\n")
	let kept = await p
	print("{direct} {atOnce} {kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in total
in total
between
in total
56 56 56
```

### An element of a temporary

<!-- test: an-element-of-a-temporary.every-form -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var label as String

	static function make(n Integer) returns Self
		return Self{label: "row {n}, long enough to lie on the heap"}
	end 'make'
end 'Row'

typealias Rows = Array with Row

function show(row Row) returns String
	print("in show\n")
	return "shown {row.label}"
end 'show'

function rows() returns Rows
	return [Row.make(5)]
end 'rows'

function main() returns ExitCode
	let direct = show(try rows().get(0) otherwise panic("none"))
	let atOnce = await async show(try rows().get(0) otherwise panic("none"))
	let p = async show(try rows().get(0) otherwise panic("none"))
	print("between\n")
	let kept = await p
	print("{direct}\n{atOnce}\n{kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in show
in show
between
in show
shown row 5, long enough to lie on the heap
shown row 5, long enough to lie on the heap
shown row 5, long enough to lie on the heap
```

### What a method of a temporary lends, and a field of one

A record the statement makes, and a tuple it makes, which is held in place.

<!-- test: a-lend-in-a-temporary.every-form -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Box
	export var name as String

	static function make(n Integer) returns Self
		return Self{name: "box {n}, long enough to lie on the heap"}
	end 'make'

	function label() returns borrowed String
		return self.name
	end 'label'
end 'Box'

function show(text String) returns String
	print("in show\n")
	return "shown {text}"
end 'show'

function pair(n Integer) returns (String, Integer)
	return ("half {n} of a pair, long enough to lie on the heap", n)
end 'pair'

function main() returns ExitCode
	print("{show(Box.make(1).label())}\n")
	print("{await async show(Box.make(1).label())}\n")
	let lent = async show(Box.make(1).label())
	print("between\n")
	print("{await lent}\n")
	print("{show(Box.make(2).name)}\n")
	print("{await async show(Box.make(2).name)}\n")
	let field = async show(Box.make(2).name)
	print("between\n")
	print("{await field}\n")
	print("{show(pair(3).0)}\n")
	print("{await async show(pair(3).0)}\n")
	let part = async show(pair(3).0)
	print("between\n")
	print("{await part}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in show
shown box 1, long enough to lie on the heap
in show
shown box 1, long enough to lie on the heap
between
in show
shown box 1, long enough to lie on the heap
in show
shown box 2, long enough to lie on the heap
in show
shown box 2, long enough to lie on the heap
between
in show
shown box 2, long enough to lie on the heap
in show
shown half 3 of a pair, long enough to lie on the heap
in show
shown half 3 of a pair, long enough to lie on the heap
between
in show
shown half 3 of a pair, long enough to lie on the heap
```

### A place that a method lends to be changed

<!-- test: a-lent-place-that-is-changed.every-form -->
An await gives the place that the call lends, a tuple's, a String's and at an instance a scalar's among them, so a change through it
is a change of the lender.
```maxon
typealias Num = int(0 to 1000)

enum Bad implements Error
	no
end 'Bad'

type Shelf
	var pair as (String, (String, Num))
	var label as String

	static function make() returns Self
		return Self{pair: ("a {1}", ("b {1}", 1)), label: "l {1}"}
	end 'make'

	function lent(ok bool) returns borrowed (String, (String, Num)) throws Bad
		if not ok then throw Bad.no
		return pair
	end 'lent'

	function toChange(mutates self) returns borrowed (String, (String, Num))
		return pair
	end 'toChange'

	function name(mutates self) returns borrowed String
		return label
	end 'name'

	function text() returns String
		return "{label} {pair.0} {pair.1.0} {pair.1.1}"
	end 'text'
end 'Shelf'

type Cell uses T where T implements Droppable and Copyable
	var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	function value() returns borrowed T
		return item
	end 'value'

	static function put(mutates t T, consumes v T)
		t = v
	end 'put'

	function set(mutates self, v T)
		Self.put(await async self.value(), v: v.clone())
	end 'set'
end 'Cell'

typealias Small = int(0 to 200)

typealias SmallCell = Cell with Small

typealias TextCell = Cell with String

typealias Pair = (String, Num)

typealias PairCell = Cell with Pair

function rename(mutates s String)
	s = "renamed {s}"
end 'rename'

function retouch(mutates t Pair)
	t.0 = "touched {t.0}"
	t.1 = 9
end 'retouch'

function direct(mutates s Shelf) throws Bad
	s.toChange().0 = "c {2}"
	print("{s.text()}\n")
	retouch((try s.lent(true)).1)
	rename(s.name())
	print("{s.text()}\n")
	let old = exchange(s.toChange().1, value: ("d {3}", 4))
	print("{old.0} {old.1}: {s.text()}\n")
end 'direct'

function started(mutates s Shelf) throws Bad
	(await async s.toChange()).0 = "c {2}"
	print("{s.text()}\n")
	retouch((try await async s.lent(true)).1)
	rename(await async s.name())
	print("{s.text()}\n")
	let old = exchange((await async s.toChange()).1, value: ("d {3}", 4))
	print("{old.0} {old.1}: {s.text()}\n")
end 'started'

function kept(mutates s Shelf) throws Bad
	let first = async s.toChange()
	(await first).0 = "c {2}"
	print("{s.text()}\n")
	let nested = async s.lent(true)
	retouch((try await nested).1)
	let named = async s.name()
	rename(await named)
	print("{s.text()}\n")
	let whole = async s.toChange()
	let old = exchange((await whole).1, value: ("d {3}", 4))
	print("{old.0} {old.1}: {s.text()}\n")
	let dropped = async s.toChange()
	dropped.cancel()
	(try await async s.lent(false)).0 = "never"
end 'kept'

function main() returns ExitCode
	var a = Shelf.make()
	try direct(a) otherwise return 1
	var b = Shelf.make()
	try started(b) otherwise return 1
	var c = Shelf.make()
	try kept(c) otherwise 'refused'
		print("no: {c.text()}\n")
	end 'refused'
	var number = SmallCell.make(3)
	number.set(150)
	var text = TextCell.make("x {1}")
	text.set("y {2}")
	var pair = PairCell.make(("x {1}", 1))
	pair.set(("z {2}", 2))
	print("{number.value()} {text.value()} {pair.value().0} {pair.value().1}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
l 1 c 2 b 1 1
renamed l 1 c 2 touched b 1 9
touched b 1 9: renamed l 1 c 2 d 3 4
l 1 c 2 b 1 1
renamed l 1 c 2 touched b 1 9
touched b 1 9: renamed l 1 c 2 d 3 4
l 1 c 2 b 1 1
renamed l 1 c 2 touched b 1 9
touched b 1 9: renamed l 1 c 2 d 3 4
no: renamed l 1 c 2 d 3 4
150 y 2 z 2 2
```

### A tuple that a method of a temporary lends

<!-- test: a-tuple-lent-by-a-method-of-a-temporary.leaves-the-function -->
The place lies in the temporary, which moves into the coroutine, and no word of it in the frame that starts the coroutine.
```maxon
typealias Num = int(0 to 1000)

type Holder uses T where T implements Droppable
	export var item as T

	static function make(consumes item T) returns Self
		return Self{item: item}
	end 'make'

	function value() returns borrowed T
		return self.item
	end 'value'

	static function start(consumes item T) returns Promise with Num where T implements Named
		return async Self.look(Self.make(item).value())
	end 'start'

	static function look(x T) returns Num where T implements Named
		return x.size()
	end 'look'
end 'Holder'

interface Named
	function size() returns Num
end 'Named'

type Dog implements Named
	var n as String

	static function make(n Num) returns Self
		return Self{n: "dog {n}"}
	end 'make'

	function size() returns Num
		return try n.byteLength() as Num otherwise 0
	end 'size'
end 'Dog'

typealias DogHolder = Holder with Dog

typealias Pair = (Num, String)

typealias PairHolder = Holder with Pair

function look(p Pair) returns Num
	return try (p.1.byteLength() as Num) + p.0 otherwise 0
end 'look'

function pairStart(n Num) returns Promise with Num
	return async look(PairHolder.make((n, "pair {n}")).value())
end 'pairStart'

function main() returns ExitCode
	let p = DogHolder.start(Dog.make(12))
	let q = pairStart(5)
	let r = pairStart(7)
	r.cancel()
	print("{await p} {await q}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6 11
```

### A `try`'s fallback made in an argument

A fallback that a `try` makes in the argument of a kept `async` call is a temporary of that argument: it moves into the
coroutine, which drops it once. Each case prints what the call without `async` prints and then what the started one does.

<!-- test: a-fallback-made-in-an-argument.returned -->
The promise leaves the function that starts it, on a failure of the `try` and on a success.
```maxon
type Row
	export var label as String

	static function make(label String) returns Self
		return Self{label: "{label} on the heap"}
	end 'make'
end 'Row'

typealias Rows = Array with Row

function rows() returns Rows
	return [Row.make("the row")]
end 'rows'

function len(s String) returns Count
	print("len of '{s}'\n")
	return s.byteLength()
end 'len'

function direct(at Count) returns Count
	return len((try rows().get(at) otherwise Row.make("the fallback row")).label)
end 'direct'

function started(at Count) returns Promise with Count
	return async len((try rows().get(at) otherwise Row.make("the fallback row")).label)
end 'started'

function main() returns ExitCode
	for at in [8 as Count, 0] 'at'
		print("{direct(at)}\n")
		print("{await started(at)}\n")
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
len of 'the fallback row on the heap'
28
len of 'the fallback row on the heap'
28
len of 'the row on the heap'
19
len of 'the row on the heap'
19
```

<!-- test: a-fallback-made-in-an-argument.in-each-place -->
The receiver, two arguments, a fallback that is itself a `try`, a `try` inside a `try`'s value, and a `String` fallback that is written.
```maxon
type Row
	export var label as String

	static function make(label String) returns Self
		return Self{label: "{label} on the heap"}
	end 'make'

	function size() returns Count
		return self.label.byteLength()
	end 'size'
end 'Row'

typealias Rows = Array with Row

function rows() returns Rows
	return [Row.make("the row")]
end 'rows'

function len(s String) returns Count
	return s.byteLength()
end 'len'

function both(a String, b String) returns Count
	print("{a}; {b}\n")
	return b.byteLength()
end 'both'

function receiver(at Count) returns Promise with Count
	return async (try rows().get(at) otherwise Row.make("a receiver")).size()
end 'receiver'

function two(at Count) returns Promise with Count
	return async both((try rows().get(at) otherwise Row.make("first")).label, b: (try rows().get(at) otherwise Row.make("second")).label)
end 'two'

function nested(at Count) returns Promise with Count
	return async len((try rows().get(at) otherwise (try rows().get(at) otherwise Row.make("the inner fallback"))).label)
end 'nested'

function ofANestedTry(at Count) returns Promise with Count
	return async len(try (try rows().get(at) otherwise Row.make("cut at spaces")).label.split(" ").get(3) otherwise "nothing")
end 'ofANestedTry'

function written(at Count) returns Promise with Count
	return async len(try ["first {1}"].get(at) otherwise "fallback {2}")
end 'written'

function main() returns ExitCode
	for at in [8 as Count, 0] 'at'
		print("{(try rows().get(at) otherwise Row.make("a receiver")).size()}\n")
		print("{await receiver(at)}\n")
		print("{both((try rows().get(at) otherwise Row.make("first")).label, b: (try rows().get(at) otherwise Row.make("second")).label)}\n")
		print("{await two(at)}\n")
		print("{len((try rows().get(at) otherwise (try rows().get(at) otherwise Row.make("the inner fallback"))).label)}\n")
		print("{await nested(at)}\n")
		print("{len(try (try rows().get(at) otherwise Row.make("cut at spaces")).label.split(" ").get(3) otherwise "nothing")}\n")
		print("{await ofANestedTry(at)}\n")
		print("{len(try ["first {1}"].get(at) otherwise "fallback {2}")}\n")
		print("{await written(at)}\n")
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
22
22
first on the heap; second on the heap
18
first on the heap; second on the heap
18
30
30
2
2
10
10
19
19
the row on the heap; the row on the heap
19
the row on the heap; the row on the heap
19
19
19
3
3
7
7
```

<!-- test: a-fallback-made-in-an-argument.whose-promise-leaves -->
Kept and then returned, stored in an array, given to a `consumes` parameter, and made by a closure.
```maxon
type Row
	export var label as String

	static function make(label String) returns Self
		return Self{label: "{label} on the heap"}
	end 'make'
end 'Row'

typealias Rows = Array with Row
typealias Jobs = Array with Promise with Count

function rows() returns Rows
	return [Row.make("the row")]
end 'rows'

function len(s String) returns Count
	return s.byteLength()
end 'len'

function keptThenReturned(at Count) returns Promise with Count
	let p = async len((try rows().get(at) otherwise Row.make("kept and returned")).label)
	print("started\n")
	return p
end 'keptThenReturned'

function store(mutates jobs Jobs, at Count)
	jobs.push(async len((try rows().get(at) otherwise Row.make("stored in an array")).label))
end 'store'

function finish(consumes p Promise with Count) returns Count
	return await p
end 'finish'

function main() returns ExitCode
	let base = "made by a closure {1}"
	let closure = function() gives async len((try rows().get(8) otherwise Row.make(base)).label)
	for at in [8 as Count, 0] 'at'
		print("{len((try rows().get(at) otherwise Row.make("kept and returned")).label)}\n")
		print("{await keptThenReturned(at)}\n")
		print("{len((try rows().get(at) otherwise Row.make("stored in an array")).label)}\n")
		var jobs = Jobs.create(0)
		store(jobs, at: at)
		let job = try jobs.pop() otherwise panic("one job")
		print("{await job}\n")
		print("{len((try rows().get(at) otherwise Row.make("given away")).label)}\n")
		let consumed = async len((try rows().get(at) otherwise Row.make("given away")).label)
		print("{finish(consumed)}\n")
		print("{len((try rows().get(8) otherwise Row.make("made by a closure {1}")).label)}\n")
		print("{await closure()}\n")
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
29
started
29
30
30
22
22
31
31
19
started
19
19
19
19
19
31
31
```

<!-- test: a-fallback-made-in-an-argument.from-another-module -->
The call and the fallback are in one module or the other.
```maxon
// --- file: main.maxon
function main() returns ExitCode
	for at in [8 as Count, 0] 'at'
		print("{store.direct(at)}\n")
		print("{await store.started(at)}\n")
		print("{store.len((try store.rows().get(at) otherwise store.Row.make("the fallback of this module")).label)}\n")
		print("{await async store.len((try store.rows().get(at) otherwise store.Row.make("the fallback of this module")).label)}\n")
		let p = async store.len((try store.rows().get(at) otherwise store.Row.make("the fallback of this module")).label)
		print("{await p}\n")
	end 'at'
	return 0
end 'main'

// --- file: store/rows.maxon
export type Row
	export var label as String

	export static function make(label String) returns Self
		return Self{label: "{label} on the heap"}
	end 'make'
end 'Row'

export typealias Rows = Array with Row

export function rows() returns Rows
	return [Row.make("the row")]
end 'rows'

export function len(s String) returns Count
	return s.byteLength()
end 'len'

export function direct(at Count) returns Count
	return len((try rows().get(at) otherwise Row.make("the fallback row")).label)
end 'direct'

export function started(at Count) returns Promise with Count
	return async len((try rows().get(at) otherwise Row.make("the fallback row")).label)
end 'started'
```
```exitcode
0
```
```stdout
28
28
39
39
39
19
19
19
19
19
```

<!-- test: a-fallback-made-in-an-argument.in-generic-code -->
The fallback is of a type parameter, which each instance judges.
```maxon
type Source uses T where T implements Droppable, T implements Copyable
	var seed as T

	typealias Items = Array with T

	static function make(consumes seed T) returns Self
		return Self{seed: seed}
	end 'make'

	function started(at Count) returns Promise with Count
		return async Self.one(try Self.items(self.seed.clone()).get(at) otherwise self.seed.clone())
	end 'started'

	function plain(at Count) returns Count
		return Self.one(try Self.items(self.seed.clone()).get(at) otherwise self.seed.clone())
	end 'plain'

	static function items(consumes value T) returns Items
		var out = Items.create(0)
		out.push(value)
		return out
	end 'items'

	static function one(value T) returns Count
		print("in one\n")
		return 1
	end 'one'
end 'Source'

typealias Texts = Source with String

function main() returns ExitCode
	let texts = Texts.make("seed {1}")
	for at in [8 as Count, 0] 'at'
		print("{texts.plain(at)}\n")
		print("{await texts.started(at)}\n")
		let p = texts.started(at)
		p.cancel()
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in one
1
in one
1
in one
1
in one
1
```

<!-- test: a-fallback-made-in-an-argument.of-each-kind-of-value -->
A slice of the fallback and a view of it, a tuple, an interface value, a frozen value, an empty array and a function value, each started, awaited and cancelled.
```maxon
interface Pet
	function name() returns String
end 'Pet'

type Cat implements Pet
	export var n as Count

	static function make(n Count) returns Self
		return Self{n: n}
	end 'make'

	export function name() returns String
		return "cat number {self.n}"
	end 'name'
end 'Cat'

type Row
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "row number {n} on the heap"}
	end 'make'
end 'Row'

typealias Bytes = Array with Byte
typealias ByteRows = Array with Bytes
typealias Pair = (Count, String)
typealias Pairs = Array with Pair
typealias Pets = Array with Pet
typealias FrozenRow = frozen with Row
typealias FrozenRows = Array with FrozenRow
typealias Counts = Array with Count
typealias CountRows = Array with Counts
typealias Make = function() returns Count
typealias Makes = Array with Make

function byteRows() returns ByteRows
	return [b"abc"]
end 'byteRows'

function pairs() returns Pairs
	return [(1, "one {1}")]
end 'pairs'

function petOf(n Count) returns Pet
	return Cat.make(n)
end 'petOf'

function pets() returns Pets
	return [petOf(1)]
end 'pets'

function frozenRows() returns FrozenRows
	return [freeze(Row.make(1))]
end 'frozenRows'

function countRows() returns CountRows
	return [[1 as Count, 2]]
end 'countRows'

function makes() returns Makes
	let base = 10 as Count
	return [function() gives base]
end 'makes'

function size(v ArrayView with Byte) returns Count
	return v.count()
end 'size'

function second(p Pair) returns Count
	return p.1.byteLength()
end 'second'

function named(p Pet) returns String
	return p.name()
end 'named'

function read(row FrozenRow) returns Count
	return row.label.byteLength()
end 'read'

function howMany(c Counts) returns Count
	return c.count()
end 'howMany'

function called(m Make) returns Count
	return m()
end 'called'

function slice(at Count) returns Promise with Count
	return async size(try (try byteRows().get(at) otherwise b"fallback bytes".clone()).slice(0, endIndex: 3) otherwise panic("short"))
end 'slice'

function view(at Count) returns Promise with Count
	return async size(try byteRows().get(at) otherwise b"fallback bytes".clone())
end 'view'

function tuple(at Count) returns Promise with Count
	return async second(try pairs().get(at) otherwise (7, "seven {7}"))
end 'tuple'

function interfaceValue(at Count) returns Promise with String
	return async named(try pets().get(at) otherwise petOf(7))
end 'interfaceValue'

function frozenValue(at Count) returns Promise with Count
	return async read(try frozenRows().get(at) otherwise freeze(Row.make(12345)))
end 'frozenValue'

function emptyArray(at Count) returns Promise with Count
	return async howMany(try countRows().get(at) otherwise Counts.create(0))
end 'emptyArray'

function functionValue(at Count) returns Promise with Count
	let spare = "spare closure {at}"
	return async called(try makes().get(at) otherwise function() gives spare.byteLength())
end 'functionValue'

function main() returns ExitCode
	for at in [8 as Count, 0] 'at'
		print("{size(try (try byteRows().get(at) otherwise b"fallback bytes".clone()).slice(0, endIndex: 3) otherwise panic("short"))}\n")
		print("{await slice(at)}\n")
		print("{size(try byteRows().get(at) otherwise b"fallback bytes".clone())}\n")
		print("{await view(at)}\n")
		print("{second(try pairs().get(at) otherwise (7, "seven {7}"))}\n")
		print("{await tuple(at)}\n")
		print("{named(try pets().get(at) otherwise petOf(7))}\n")
		print("{await interfaceValue(at)}\n")
		print("{read(try frozenRows().get(at) otherwise freeze(Row.make(12345)))}\n")
		print("{await frozenValue(at)}\n")
		print("{howMany(try countRows().get(at) otherwise Counts.create(0))}\n")
		print("{await emptyArray(at)}\n")
		let spare = "spare closure {at}"
		print("{called(try makes().get(at) otherwise function() gives spare.byteLength())}\n")
		print("{await functionValue(at)}\n")
		slice(at).cancel()
		view(at).cancel()
		tuple(at).cancel()
		interfaceValue(at).cancel()
		frozenValue(at).cancel()
		emptyArray(at).cancel()
		functionValue(at).cancel()
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
3
3
14
14
7
7
cat number 7
cat number 7
28
28
0
0
15
15
3
3
3
3
5
5
cat number 1
cat number 1
24
24
2
2
10
10
```

<!-- test: a-fallback-made-in-an-argument.in-a-loop-that-leaves -->
A later argument that fails after the fallback was made, a `break` and a `return` past the start, on each pass of a loop.
```maxon
type Row
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "row number {n}, long enough to lie on the heap"}
	end 'make'
end 'Row'

typealias Rows = Array with Row

enum Stop implements Error
	stop
end 'Stop'

function rows() returns Rows
	return [Row.make(1)]
end 'rows'

function two(a String, b Count) returns Count
	print("{a} and {b}\n")
	return b
end 'two'

function len(s String) returns Count
	return s.byteLength()
end 'len'

function fails(n Count) returns Count throws Stop
	if n > 0 then throw Stop.stop
	return 3
end 'fails'

function laterFails(at Count)
	for i in 0 upto 4 'loop'
		let p = async two((try rows().get(at) otherwise Row.make(i)).label, b: try fails(i mod 2) otherwise continue 'loop')
		print("{await p}\n")
	end 'loop'
end 'laterFails'

function breaks(at Count)
	for i in 0 upto 4 'loop'
		let p = async len((try rows().get(at) otherwise Row.make(i)).label)
		if i == 2 'leave'
			p.cancel()
			break 'loop'
		end 'leave'
		print("{await p}\n")
	end 'loop'
end 'breaks'

function returns(at Count) returns Count
	for i in 0 upto 4 'loop'
		let p = async len((try rows().get(at) otherwise Row.make(i)).label)
		if i == 1 then return await p
		print("{await p}\n")
	end 'loop'
	return 0
end 'returns'

function main() returns ExitCode
	for at in [8 as Count, 0] 'at'
		print("{two((try rows().get(at) otherwise Row.make(0)).label, b: 3)}\n")
		laterFails(at)
		print("{len((try rows().get(at) otherwise Row.make(0)).label)}\n")
		breaks(at)
		print("{returns(at)}\n")
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
row number 0, long enough to lie on the heap and 3
3
row number 0, long enough to lie on the heap and 3
3
row number 2, long enough to lie on the heap and 3
3
44
44
44
44
44
row number 1, long enough to lie on the heap and 3
3
row number 1, long enough to lie on the heap and 3
3
row number 1, long enough to lie on the heap and 3
3
44
44
44
44
44
```

<!-- test: a-fallback-that-an-earlier-statement-holds-stays-in-its-block -->
A local bound by an earlier statement to a fallback, or to a view of one, is read by the coroutine and again after it.
```maxon
type Row
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "row number {n} on the heap"}
	end 'make'
end 'Row'

typealias Rows = Array with Row
typealias Bytes = Array with Byte
typealias ByteRows = Array with Bytes

function rows() returns Rows
	return [Row.make(1)]
end 'rows'

function len(s String) returns Count
	return s.byteLength()
end 'len'

function size(v ArrayView with Byte) returns Count
	return v.count()
end 'size'

function element(all Rows, at Count)
	let r = try all.get(at) otherwise Row.make(5)
	print("{len(r.label)}\n")
	let p = async len(r.label)
	print("{r.label}\n")
	print("{await p}\n")
	print("{r.label}\n")
end 'element'

function view(all ByteRows, at Count)
	let v = try (try all.get(at) otherwise b"earlier fallback".clone()).slice(0, endIndex: 3) otherwise panic("short")
	print("{size(v)}\n")
	let p = async size(v)
	print("{v.count()}\n")
	print("{await p}\n")
	print("{try v.get(1) otherwise 0}\n")
end 'view'

function besideItsOwn(all Rows, at Count)
	let r = try all.get(at) otherwise Row.make(6)
	print("{len((try all.get(at) otherwise Row.make(777)).label)}\n")
	let p = async len((try all.get(at) otherwise Row.make(777)).label)
	print("{r.label}\n")
	print("{await p}\n")
	print("{r.label}\n")
end 'besideItsOwn'

function main() returns ExitCode
	let all = rows()
	let bytes = [b"abc"]
	for at in [8 as Count, 0] 'at'
		element(all, at: at)
		view(bytes, at: at)
		besideItsOwn(all, at: at)
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
24
row number 5 on the heap
24
row number 5 on the heap
3
3
3
97
26
row number 6 on the heap
26
row number 6 on the heap
24
row number 1 on the heap
24
row number 1 on the heap
3
3
3
98
24
row number 1 on the heap
24
row number 1 on the heap
```

<!-- test: a-fallback-in-which-the-result-or-the-error-may-lie-stays -->
A result lent from the fallback, and a result or an error that borrows it: the promise is tied and the fallback lives in its block, where what the await gives is read.
```maxon
type Row
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "row number {n} on the heap"}
	end 'make'
end 'Row'

typealias Rows = Array with Row
typealias Bytes = Array with Byte
typealias ByteRows = Array with Bytes
typealias Walk = ArrayIterator with Byte

union Bad implements Error
	bad(seen Walk)
end 'Bad'

function pickName(r Row) returns borrowed String
	return r.label
end 'pickName'

function viewOf(b Bytes) returns ArrayView with Byte
	return b.slice(0, endIndex: b.count())
end 'viewOf'

function refuses(b Bytes) returns Count throws Bad
	if b.count() > 3 then throw Bad.bad(try b.createIterator() otherwise panic("none"))
	return b.count()
end 'refuses'

function lent(all Rows, at Count)
	print("{pickName(try all.get(at) otherwise Row.make(5)).byteLength()}\n")
	let p = async pickName(try all.get(at) otherwise Row.make(5))
	let n = await p
	print("{n}\n")
end 'lent'

function held(all ByteRows, at Count)
	print("{viewOf(try all.get(at) otherwise b"fallback".clone()).count()}\n")
	let p = async viewOf(try all.get(at) otherwise b"fallback".clone())
	let v = await p
	print("{v.count()} {try v.get(0) otherwise 0}\n")
end 'held'

function failed(all ByteRows, at Count)
	let direct = try refuses(try all.get(at) otherwise b"fallback".clone()) otherwise (e) 'caught'
		match e 'kind'
			bad(seen) then print("bad {seen.current()}\n")
		end 'kind'
		return
	end 'caught'
	print("{direct}\n")
end 'failed'

function failedStarted(all ByteRows, at Count)
	let p = async refuses(try all.get(at) otherwise b"fallback".clone())
	let n = try await p otherwise (e) 'caught'
		match e 'kind'
			bad(seen) then print("bad {seen.current()}\n")
		end 'kind'
		return
	end 'caught'
	print("{n}\n")
end 'failedStarted'

function main() returns ExitCode
	let all = [Row.make(1)]
	let bytes = [b"abc"]
	for at in [8 as Count, 0] 'at'
		lent(all, at: at)
		held(bytes, at: at)
		failed(bytes, at: at)
		failedStarted(bytes, at: at)
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
24
row number 5 on the heap
8
8 102
bad 102
bad 102
24
row number 1 on the heap
3
3 97
3
3
```

<!-- test: a-fallback-in-which-the-result-may-lie-stays.through-a-temporary-that-only-borrows -->
The result lies in the fallback through an iterator, as an argument and as the receiver, a tuple and a record that hold only a view, and a slice. It is read after the await, where the promise is awaited and where a `let` binds what it gives.
```maxon
typealias Names = Array with String
typealias NameRows = Array with Names
typealias NamesView = ArrayView with String
typealias Walk = ArrayIterator with String
typealias WalkPair = (Walk, Count)

type Look
	export var names as NamesView

	static function of(names NamesView) returns Self
		return Self{names: names}
	end 'of'
end 'Look'

function nameOf(walk Walk) returns borrowed String
	return walk.current()
end 'nameOf'

function pairName(pair WalkPair) returns borrowed String
	return pair.0.current()
end 'pairName'

function lookName(look Look) returns borrowed String
	return try look.names.get(0) otherwise panic("none")
end 'lookName'

function viewName(names NamesView) returns borrowed String
	return try names.get(0) otherwise panic("none")
end 'viewName'

function made(n Count) returns Names
	return ["fallback {n} on the heap", "second {n} on the heap"]
end 'made'

function churn(n Count)
	let a = "churn {n} on the heap 0"
	let b = "churn {n} on the heap 1"
	if a == b then print("no")
end 'churn'

function anIterator(rows NameRows, at Count)
	print("{nameOf(try (try rows.get(at) otherwise made(at)).createIterator() otherwise return)}\n")
	let p = async nameOf(try (try rows.get(at) otherwise made(at)).createIterator() otherwise return)
	churn(at)
	print("{await p}\n")
end 'anIterator'

function theReceiver(rows NameRows, at Count)
	print("{(try (try rows.get(at) otherwise made(at)).createIterator() otherwise return).current()}\n")
	let p = async (try (try rows.get(at) otherwise made(at)).createIterator() otherwise return).current()
	let name = await p
	churn(at)
	print("{name}\n")
end 'theReceiver'

function aTuple(rows NameRows, at Count)
	print("{pairName(((try (try rows.get(at) otherwise made(at)).createIterator() otherwise return), 1))}\n")
	let p = async pairName(((try (try rows.get(at) otherwise made(at)).createIterator() otherwise return), 1))
	let name = await p
	churn(at)
	print("{name}\n")
end 'aTuple'

function aRecord(rows NameRows, at Count)
	print("{lookName(Look.of((try rows.get(at) otherwise made(at))))}\n")
	let p = async lookName(Look.of((try rows.get(at) otherwise made(at))))
	let name = await p
	churn(at)
	print("{name}\n")
end 'aRecord'

function aRecordOfASlice(rows NameRows, at Count)
	print("{lookName(Look.of(try (try rows.get(at) otherwise made(at)).slice(1, endIndex: 2) otherwise return))}\n")
	let p = async lookName(Look.of(try (try rows.get(at) otherwise made(at)).slice(1, endIndex: 2) otherwise return))
	churn(at)
	print("{await p}\n")
end 'aRecordOfASlice'

function aSlice(rows NameRows, at Count)
	print("{viewName(try (try rows.get(at) otherwise made(at)).slice(1, endIndex: 2) otherwise return)}\n")
	let p = async viewName(try (try rows.get(at) otherwise made(at)).slice(1, endIndex: 2) otherwise return)
	let name = await p
	churn(at)
	print("{name}\n")
end 'aSlice'

function whole(rows NameRows, at Count)
	print("{viewName((try rows.get(at) otherwise made(at)))}\n")
	let p = async viewName((try rows.get(at) otherwise made(at)))
	let name = await p
	churn(at)
	print("{name}\n")
end 'whole'

function main() returns ExitCode
	let rows = [made(100)]
	for at in [8 as Count, 0] 'at'
		anIterator(rows, at: at)
		theReceiver(rows, at: at)
		aTuple(rows, at: at)
		aRecord(rows, at: at)
		aRecordOfASlice(rows, at: at)
		aSlice(rows, at: at)
		whole(rows, at: at)
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
fallback 8 on the heap
fallback 8 on the heap
fallback 8 on the heap
fallback 8 on the heap
fallback 8 on the heap
fallback 8 on the heap
fallback 8 on the heap
fallback 8 on the heap
second 8 on the heap
second 8 on the heap
second 8 on the heap
second 8 on the heap
fallback 8 on the heap
fallback 8 on the heap
fallback 100 on the heap
fallback 100 on the heap
fallback 100 on the heap
fallback 100 on the heap
fallback 100 on the heap
fallback 100 on the heap
fallback 100 on the heap
fallback 100 on the heap
second 100 on the heap
second 100 on the heap
second 100 on the heap
second 100 on the heap
fallback 100 on the heap
fallback 100 on the heap
```

<!-- test: a-fallback-in-which-the-result-may-lie-stays.whatever-reads-the-await -->
A clone of what the await gives, a call that measures it, and a coroutine that it is given to.
```maxon
typealias Names = Array with String
typealias NameRows = Array with Names
typealias Walk = ArrayIterator with String

function nameOf(walk Walk) returns borrowed String
	return walk.current()
end 'nameOf'

function len(s String) returns Count
	return s.byteLength()
end 'len'

function made(n Count) returns Names
	return ["fallback {n} on the heap"]
end 'made'

function run(rows NameRows, at Count)
	let name = nameOf(try (try rows.get(at) otherwise made(at)).createIterator() otherwise return)
	print("{name.clone()} {len(name)}\n")
	let copied = async nameOf(try (try rows.get(at) otherwise made(at)).createIterator() otherwise return)
	let copy = (await copied).clone()
	let measured = async nameOf(try (try rows.get(at) otherwise made(at)).createIterator() otherwise return)
	print("{copy} {len(await measured)}\n")
	let passed = async nameOf(try (try rows.get(at) otherwise made(at)).createIterator() otherwise return)
	print("{await async len(await passed)}\n")
	let left = async nameOf(try (try rows.get(at) otherwise made(at)).createIterator() otherwise return)
	left.cancel()
end 'run'

function main() returns ExitCode
	let rows = [made(100)]
	for at in [8 as Count, 0] 'at'
		run(rows, at: at)
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
fallback 8 on the heap 22
fallback 8 on the heap 22
22
fallback 100 on the heap 24
fallback 100 on the heap 24
24
```

<!-- test: a-fallback-under-an-iterator-of-the-program -->
The factory that makes an iterator over the fallback, one that lends its own, `current` through each and `advance`. Where the call gives a value that borrows nothing, the promise takes the fallback with it.
```maxon
typealias Texts = Array with String
typealias TextsView = ArrayView with String

// The iterator of a Bag holds a view of it.
type BagWalk
	export var texts as TextsView
	var at as Count

	static function of(texts TextsView) returns Self
		return Self{texts: texts, at: 0}
	end 'of'

	function current() returns borrowed String
		return try self.texts.get(self.at) otherwise panic("past the end")
	end 'current'

	function advance(mutates self) throws IterationError
		if self.at >= 1 then throw IterationError.exhausted
		self.at = 1
	end 'advance'
end 'BagWalk'

type Bag
	export var texts as Texts

	static function make(n Count) returns Self
		return Self{texts: ["first of {n} on the heap", "second of {n} on the heap"]}
	end 'make'

	function createIterator() returns BagWalk
		return BagWalk.of(self.texts)
	end 'createIterator'
end 'Bag'

// A Shelf lends its iterator, which is a part of it.
type Cursor
	var name as String

	static function make(n Count) returns Self
		return Self{name: "cursor {n} on the heap"}
	end 'make'

	function current() returns borrowed String
		return self.name
	end 'current'
end 'Cursor'

type Shelf
	export var cursor as Cursor

	static function make(n Count) returns Self
		return Self{cursor: Cursor.make(n)}
	end 'make'

	function createIterator() returns borrowed Cursor
		return self.cursor
	end 'createIterator'
end 'Shelf'

typealias Bags = Array with Bag
typealias Shelves = Array with Shelf

function nameOf(w BagWalk) returns borrowed String
	return w.current()
end 'nameOf'

function lenOf(w BagWalk) returns Count
	return w.current().byteLength()
end 'lenOf'

function churn(n Count)
	let a = "churn {n} on the heap 0"
	let b = "churn {n} on the heap 1"
	if a == b then print("no")
end 'churn'

function factory(bags Bags, at Count)
	let walk = (try bags.get(at) otherwise Bag.make(5)).createIterator()
	print("{walk.current()}\n")
	let p = async (try bags.get(at) otherwise Bag.make(5)).createIterator()
	churn(at)
	let started = await p
	churn(at)
	print("{started.current()}\n")
end 'factory'

function lentFactory(shelves Shelves, at Count)
	let cursor = (try shelves.get(at) otherwise Shelf.make(5)).createIterator()
	print("{cursor.current()}\n")
	let p = async (try shelves.get(at) otherwise Shelf.make(5)).createIterator()
	churn(at)
	let started = await p
	churn(at)
	print("{started.current()}\n")
end 'lentFactory'

function current(bags Bags, at Count)
	print("{(try bags.get(at) otherwise Bag.make(5)).createIterator().current()}\n")
	let p = async (try bags.get(at) otherwise Bag.make(5)).createIterator().current()
	let name = await p
	churn(at)
	print("{name}\n")
	print("{nameOf((try bags.get(at) otherwise Bag.make(5)).createIterator())}\n")
	let q = async nameOf((try bags.get(at) otherwise Bag.make(5)).createIterator())
	churn(at)
	print("{await q}\n")
end 'current'

function advance(bags Bags, at Count)
	var direct = (try bags.get(at) otherwise Bag.make(5)).createIterator()
	try direct.advance() otherwise panic("one element")
	print("{direct.current()}\n")
	var started = (try bags.get(at) otherwise Bag.make(5)).createIterator()
	let p = async started.advance()
	try await p otherwise panic("one element")
	print("{started.current()}\n")
end 'advance'

function measured(at Count) returns Promise with Count
	return async lenOf((try [Bag.make(1)].get(at) otherwise Bag.make(50000)).createIterator())
end 'measured'

function main() returns ExitCode
	let bags = [Bag.make(1)]
	let shelves = [Shelf.make(1)]
	for at in [8 as Count, 0] 'at'
		factory(bags, at: at)
		lentFactory(shelves, at: at)
		current(bags, at: at)
		advance(bags, at: at)
		print("{lenOf((try [Bag.make(1)].get(at) otherwise Bag.make(50000)).createIterator())}\n")
		print("{await measured(at)}\n")
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
first of 5 on the heap
first of 5 on the heap
cursor 5 on the heap
cursor 5 on the heap
first of 5 on the heap
first of 5 on the heap
first of 5 on the heap
first of 5 on the heap
second of 5 on the heap
second of 5 on the heap
26
26
first of 1 on the heap
first of 1 on the heap
cursor 1 on the heap
cursor 1 on the heap
first of 1 on the heap
first of 1 on the heap
first of 1 on the heap
first of 1 on the heap
second of 1 on the heap
second of 1 on the heap
22
22
```

<!-- test: a-fallback-that-can-hold-a-reply-stays -->
It never leaves the service code that made it, and the promise is awaited there.
```maxon
typealias Tally = int(0 to 1000)
typealias TallyReply = Reply with Tally
union ReplyState
	pending(reply TallyReply)
	idle
end 'ReplyState'

type Waiting
	export var tag as String
	export var held as ReplyState

	static function none(n Count) returns Self
		return Self{tag: "waiting {n} on the heap", held: ReplyState.idle}
	end 'none'
end 'Waiting'

typealias Waitings = Array with Waiting

function len(s String) returns Count
	return s.byteLength()
end 'len'

function same(s String) returns borrowed String
	return s
end 'same'

service Gate has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function ask(at Count) returns Tally
		var all = Waitings.create(0)
		all.push(Waiting.none(1))
		print("{len((try all.get(at) otherwise Waiting.none(555)).tag)}\n")
		let p = async len((try all.get(at) otherwise Waiting.none(555)).tag)
		print("{await p}\n")
		print("{same((try all.get(at) otherwise Waiting.none(555)).tag)}\n")
		let q = async same((try all.get(at) otherwise Waiting.none(555)).tag)
		print("{await q}\n")
		return 1
	end 'ask'
end 'Gate'

function main() returns ExitCode
	let gate = spawn Gate.create()
	for at in [8 as Count, 0] 'at'
		let asked = try gate.ask(at) otherwise panic("refused")
		_ = await asked
	end 'at'
	gate.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
23
23
waiting 555 on the heap
waiting 555 on the heap
21
21
waiting 1 on the heap
waiting 1 on the heap
```

<!-- test: a-fallback-bound-to-its-green-thread-stays -->
A fallback that may not leave its green thread stays in the block, and the promise is awaited there.
```maxon
typealias Pins = Array with MachinePin
typealias PinsView = ArrayView with MachinePin

type Look
	export var pins as PinsView
	export var label as String

	static function of(pins PinsView) returns Self
		return Self{pins: pins, label: "a look at {pins.count()} pins"}
	end 'of'
end 'Look'

enum Missing implements Error
	missing
end 'Missing'

function pick(at Count, look Look) returns borrowed Look throws Missing
	if at > 0 then throw Missing.missing
	return look
end 'pick'

function len(s String) returns Count
	print("len of '{s}'\n")
	return s.byteLength()
end 'len'

function look(pins Pins, at Count)
	let mine = Look.of(pins)
	print("{len((try pick(at, look: mine) otherwise Look.of(pins)).label)}\n")
	let p = async len((try pick(at, look: mine) otherwise Look.of(pins)).label)
	print("{await p}\n")
end 'look'

function main() returns ExitCode
	var pins = Pins.create(0)
	look(pins, at: 8)
	look(pins, at: 0)
	pins.dropEmpty()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
len of 'a look at 0 pins'
16
len of 'a look at 0 pins'
16
len of 'a look at 0 pins'
16
len of 'a look at 0 pins'
16
```

<!-- test: a-fallback-of-a-type-parameter -->
It moves at an instance whose value may leave its green thread. A variable that holds the value keeps it there at any other.
```maxon
typealias Pins = Array with MachinePin
typealias Counts = Array with Count

type Look uses T
	export var items as View
	export var label as String

	typealias View = ArrayView with T

	static function of(items View) returns Self
		return Self{items: items, label: "a look at {items.count()} items"}
	end 'of'
end 'Look'

enum Missing implements Error
	missing
end 'Missing'

function len(s String) returns Count
	print("len of '{s}'\n")
	return s.byteLength()
end 'len'

type Looker uses T
	export var items as Items

	typealias Items = Array with T
	typealias LookT = Look with T

	static function make(consumes items Items) returns Self
		return Self{items: items}
	end 'make'

	function finish(destructs self)
		self.items.dropEmpty()
	end 'finish'

	static function pick(at Count, look LookT) returns borrowed LookT throws Missing
		if at > 0 then throw Missing.missing
		return look
	end 'pick'

	function lookWithAVariable(at Count)
		let mine = LookT.of(self.items)
		print("{len((try Self.pick(at, look: mine) otherwise LookT.of(self.items)).label)}\n")
		let other = LookT.of(self.items)
		let p = async len((try Self.pick(at, look: mine) otherwise other).label)
		print("{await p}\n")
	end 'lookWithAVariable'

	function lookWithAFallback(at Count)
		let mine = LookT.of(self.items)
		print("{len((try Self.pick(at, look: mine) otherwise LookT.of(self.items)).label)}\n")
		let p = async len((try Self.pick(at, look: mine) otherwise LookT.of(self.items)).label)
		print("{await p}\n")
	end 'lookWithAFallback'
end 'Looker'

typealias CountLooker = Looker with Count
typealias PinLooker = Looker with MachinePin

function main() returns ExitCode
	let counts = CountLooker.make(Counts.create(0))
	counts.lookWithAFallback(8)
	counts.lookWithAFallback(0)
	counts.finish()
	let q = PinLooker.make(Pins.create(0))
	q.lookWithAVariable(8)
	q.lookWithAVariable(0)
	q.finish()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
len of 'a look at 0 items'
17
len of 'a look at 0 items'
17
len of 'a look at 0 items'
17
len of 'a look at 0 items'
17
len of 'a look at 0 items'
17
len of 'a look at 0 items'
17
len of 'a look at 0 items'
17
len of 'a look at 0 items'
17
```

<!-- test: refused.a-fallback-bound-to-its-green-thread-at-an-instance -->
Generic code moves a fallback that a type parameter types, as every other temporary, so an instance that binds it to its green thread is refused. The case above does as the message says.
```maxon
typealias Pins = Array with MachinePin
typealias Counts = Array with Count

type Look uses T
	export var items as View
	export var label as String

	typealias View = ArrayView with T

	static function of(items View) returns Self
		return Self{items: items, label: "a look at {items.count()} items"}
	end 'of'
end 'Look'

enum Missing implements Error
	missing
end 'Missing'

function len(s String) returns Count
	print("len of '{s}'\n")
	return s.byteLength()
end 'len'

type Looker uses T
	export var items as Items

	typealias Items = Array with T
	typealias LookT = Look with T

	static function make(consumes items Items) returns Self
		return Self{items: items}
	end 'make'

	function finish(destructs self)
		self.items.dropEmpty()
	end 'finish'

	static function pick(at Count, look LookT) returns borrowed LookT throws Missing
		if at > 0 then throw Missing.missing
		return look
	end 'pick'

	function look(at Count)
		let mine = LookT.of(self.items)
		print("{len((try Self.pick(at, look: mine) otherwise LookT.of(self.items)).label)}\n")
		let p = async len((try Self.pick(at, look: mine) otherwise LookT.of(self.items)).label)
		print("{await p}\n")
	end 'look'
end 'Looker'

typealias CountLooker = Looker with Count
typealias PinLooker = Looker with MachinePin

function main() returns ExitCode
	let q = PinLooker.make(Pins.create(0))
	q.look(8)
	q.look(0)
	q.finish()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/async-as-call/refused.a-fallback-bound-to-its-green-thread-at-an-instance.maxon:47:17: an argument of this `async` call is made from a 'Look with MachinePin' that ends with the statement, so that value would move into the coroutine, and it is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; bind it to a variable first, and make the argument from that variable. It is given there in the instance '(Looker with MachinePin).look'
```

<!-- test: refused.a-fallback-or-a-collection-that-is-a-local -->
A local is lent, as a fallback and as a collection, so the promise is tied to it.
```maxon
type Row
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "row number {n} on the heap"}
	end 'make'
end 'Row'

typealias Rows = Array with Row

function rows() returns Rows
	return [Row.make(1)]
end 'rows'

function len(s String) returns Count
	return s.byteLength()
end 'len'

function fallbackLocal(at Count) returns Promise with Count
	let spare = Row.make(2)
	return async len((try rows().get(at) otherwise spare).label)
end 'fallbackLocal'

function collectionLocal(at Count) returns Promise with Count
	let all = rows()
	return async len((try all.get(at) otherwise Row.make(3)).label)
end 'collectionLocal'

function main() returns ExitCode
	print("{await fallbackLocal(8)} {await collectionLocal(8)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/async-as-call/refused.a-fallback-or-a-collection-that-is-a-local.maxon:22:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
error E3212: specs/async-as-call/refused.a-fallback-or-a-collection-that-is-a-local.maxon:27:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: refused.a-fallback-that-is-not-droppable -->
Nothing could end the value a fallback holds, with or without `async`.
```maxon
type Conn
	export var name as String

	static function open(name String) returns Self
		return Self{name: name.clone()}
	end 'open'

	function close(destructs self)
		print("close {self.name}\n")
	end 'close'
end 'Conn'

typealias Conns = Array with Conn
typealias Pair = (Count, Conn)
typealias Pairs = Array with Pair

function len(s String) returns Count
	return s.byteLength()
end 'len'

function nameOf(c Conn) returns borrowed String
	return c.name
end 'nameOf'

function direct(all Conns) returns Count
	return len((try all.get(8) otherwise Conn.open("a {1}")).name)
end 'direct'

function atOnce(all Conns) returns Count
	return await async len((try all.get(8) otherwise Conn.open("b {1}")).name)
end 'atOnce'

function kept(all Conns) returns Count
	let p = async len((try all.get(8) otherwise Conn.open("c {1}")).name)
	return await p
end 'kept'

function cancelled(all Conns)
	(async len((try all.get(8) otherwise Conn.open("d {1}")).name)).cancel()
end 'cancelled'

function bound(all Conns) returns Count
	let c = try all.get(8) otherwise Conn.open("e {1}")
	return len(c.name)
end 'bound'

function shown(all Conns)
	print("{nameOf(try all.get(8) otherwise Conn.open("f {1}"))}\n")
end 'shown'

function inATuple(all Pairs) returns Count
	return (try all.get(8) otherwise (1, Conn.open("g {1}"))).0
end 'inATuple'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3919: specs/async-as-call/refused.a-fallback-that-is-not-droppable.maxon:27:44: this value is dropped when the statement ends, because nothing takes it, but 'Conn' cannot be dropped ('Conn' has a destructor); a 'Conn' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/async-as-call/refused.a-fallback-that-is-not-droppable.maxon:31:56: this value is dropped when the statement ends, because nothing takes it, but 'Conn' cannot be dropped ('Conn' has a destructor); a 'Conn' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/async-as-call/refused.a-fallback-that-is-not-droppable.maxon:35:51: this value is dropped when the statement ends, because nothing takes it, but 'Conn' cannot be dropped ('Conn' has a destructor); a 'Conn' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/async-as-call/refused.a-fallback-that-is-not-droppable.maxon:40:44: this value is dropped when the statement ends, because nothing takes it, but 'Conn' cannot be dropped ('Conn' has a destructor); a 'Conn' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/async-as-call/refused.a-fallback-that-is-not-droppable.maxon:44:40: this value is dropped when the statement ends, because nothing takes it, but 'Conn' cannot be dropped ('Conn' has a destructor); a 'Conn' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/async-as-call/refused.a-fallback-that-is-not-droppable.maxon:49:47: this value is dropped when the statement ends, because nothing takes it, but 'Conn' cannot be dropped ('Conn' has a destructor); a 'Conn' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
error E3919: specs/async-as-call/refused.a-fallback-that-is-not-droppable.maxon:53:35: this value is dropped when the statement ends, because nothing takes it, but '(Count, Conn)' cannot be dropped ('(Count, Conn)' holds 'Conn' in its field '1'; 'Conn' has a destructor); a 'Conn' is ended only by calling one of its destructors; remove them if its values may be copied and dropped, or end it with one of its destructors or move it on
```

<!-- test: refused.a-fallback-that-is-a-promise -->
A promise in a fallback is one nothing can await.
```maxon
typealias Jobs = Array with Promise with Count

function one(n Count) returns Count
	print("in one {n}\n")
	return n
end 'one'

function count(p Promise with Count) returns Count
	return 1
end 'count'

function main() returns ExitCode
	var jobs = Jobs.create(0)
	print("{count(try jobs.get(8) otherwise async one(5))}\n")
	while jobs.count() > 0 'drain'
		let j = jobs.pop()
		j.cancel()
	end 'drain'
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/async-as-call/refused.a-fallback-that-is-a-promise.maxon:15:42: this drops a promise that was never awaited, cancelled, stored or returned: `await` it, call `.cancel()` on it, store it or return it
```

### An argument that its parameter takes as an interface value

The box of an interface value that only borrows the argument is in the frame that reads it, which is the coroutine's unless the result may lie
in the box, so the promise of such a call leaves its scope as that of any other does. Each case prints what the call without `async` prints and then what the started one does.

<!-- test: an-argument-taken-as-an-interface-value.that-lies-in-what-moves-in -->
An element, a field, a fallback, a place that a call lends, a frozen value, a temporary and a part of a default, each in a promise that leaves its function, in a local collection, in a loop and cancelled.
```maxon
interface Named
	function name() returns String
end 'Named'

type Row implements Named
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "row {n} on the heap"}
	end 'make'

	export function name() returns String
		return self.label.clone()
	end 'name'
end 'Row'

type Box
	export var row as Row

	static function make(n Count) returns Self
		return Self{row: Row.make(n)}
	end 'make'
end 'Box'

typealias Rows = Array with Row
typealias FrozenRow = frozen with Row
typealias FrozenRows = Array with FrozenRow
typealias Jobs = Array with Promise with String

function rows() returns Rows
	return [Row.make(1)]
end 'rows'

function frozenRows() returns FrozenRows
	return [freeze(Row.make(2))]
end 'frozenRows'

function lent(row Row) returns borrowed Row
	return row
end 'lent'

function shown(n Named) returns String
	return "shown {n.name()}"
end 'shown'

function besides(k Count, n Named = Box.make(3).row) returns String
	return "{k} beside {n.name()}"
end 'besides'

function element(at Count) returns Promise with String
	return async shown(try rows().get(at) otherwise panic("no row"))
end 'element'

function field(at Count) returns Promise with String
	return async shown(Box.make(at).row)
end 'field'

function fallback(at Count) returns Promise with String
	return async shown(try rows().get(at) otherwise Row.make(5))
end 'fallback'

function lentFallback(at Count) returns Promise with String
	return async shown(lent(try rows().get(at) otherwise Row.make(6)))
end 'lentFallback'

function frozenFallback(at Count) returns Promise with String
	return async shown(try frozenRows().get(at) otherwise freeze(Row.make(7)))
end 'frozenFallback'

function temporary(at Count) returns Promise with String
	return async shown(Row.make(at))
end 'temporary'

function omitted(at Count) returns Promise with String
	return async besides(at)
end 'omitted'

function local(rows Rows, at Count)
	print("{shown(try rows.get(at) otherwise Row.make(8))}\n")
	let p = async shown(try rows.get(at) otherwise Row.make(8))
	let q = async shown(try rows.get(0) otherwise panic("no row"))
	print("{await p}\n")
	print("{shown(try rows.get(0) otherwise panic("no row"))}\n")
	print("{await q}\n")
end 'local'

function loops(mutates jobs Jobs)
	for i in 0 upto 4 'loop'
		jobs.push(async shown(try rows().get(i mod 2) otherwise Row.make(i)))
	end 'loop'
end 'loops'

function main() returns ExitCode
	let kept = rows()
	print("{shown(try rows().get(0) otherwise panic("no row"))}\n")
	print("{await element(0)}\n")
	for at in [8 as Count, 0] 'at'
		print("{shown(Box.make(at).row)}\n")
		print("{await field(at)}\n")
		print("{shown(try rows().get(at) otherwise Row.make(5))}\n")
		print("{await fallback(at)}\n")
		print("{shown(lent(try rows().get(at) otherwise Row.make(6)))}\n")
		print("{await lentFallback(at)}\n")
		print("{shown(try frozenRows().get(at) otherwise freeze(Row.make(7)))}\n")
		print("{await frozenFallback(at)}\n")
		print("{shown(Row.make(at))}\n")
		print("{await temporary(at)}\n")
		print("{besides(at)}\n")
		print("{await omitted(at)}\n")
		local(kept, at: at)
		fallback(at).cancel()
		frozenFallback(at).cancel()
		omitted(at).cancel()
	end 'at'
	var jobs = Jobs.create(0)
	loops(jobs)
	for i in 0 upto 4 'loop'
		print("{shown(try rows().get(i mod 2) otherwise Row.make(i))}\n")
		print("{await try jobs.remove(0) otherwise panic("a job for each pass")}\n")
	end 'loop'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
shown row 1 on the heap
shown row 1 on the heap
shown row 8 on the heap
shown row 8 on the heap
shown row 5 on the heap
shown row 5 on the heap
shown row 6 on the heap
shown row 6 on the heap
shown row 7 on the heap
shown row 7 on the heap
shown row 8 on the heap
shown row 8 on the heap
8 beside row 3 on the heap
8 beside row 3 on the heap
shown row 8 on the heap
shown row 8 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 0 on the heap
shown row 0 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 2 on the heap
shown row 2 on the heap
shown row 0 on the heap
shown row 0 on the heap
0 beside row 3 on the heap
0 beside row 3 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 1 on the heap
shown row 3 on the heap
shown row 3 on the heap
```

<!-- test: an-argument-taken-as-an-interface-value.that-the-coroutine-need-not-own -->
A case of an enum, a number, a String literal, a constant and a record that its holder keeps in place, alone and as a fallback. The promises are kept past their function, and cancelled.
```maxon
interface Named
	function name() returns String
end 'Named'

enum Color implements Named
	red
	green

	function name() returns String
		return "color {self.name}"
	end 'name'
end 'Color'

type Point implements Named
	export var x as Count
	export var y as Count

	static function make(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'make'

	function name() returns String
		return "({self.x}, {self.y})"
	end 'name'
end 'Point'

type Line
	export var start as Point
	export var label as String

	static function make(n Count) returns Self
		return Self{start: Point.make(n, y: 7), label: "line {n} on the heap"}
	end 'make'
end 'Line'

extension String implements Named
	function name() returns String
		return "text '{self}'"
	end 'name'
end 'String'

extension int implements Named
	function name() returns String
		return "number {self}"
	end 'name'
end 'int'

typealias Colors = Array with Color
typealias Lines = Array with Line
typealias Texts = Array with String
typealias Jobs = Array with Promise with String

let corner = Point.make(8, y: 9)

function colors() returns Colors
	return [Color.red]
end 'colors'

function lines() returns Lines
	return [Line.make(1)]
end 'lines'

function texts() returns Texts
	return ["a text {1}"]
end 'texts'

function shown(n Named) returns String
	return "shown {n.name()}"
end 'shown'

function start(at Count, mutates jobs Jobs)
	jobs.push(async shown(Color.green))
	jobs.push(async shown(try colors().get(at) otherwise Color.green))
	jobs.push(async shown(at))
	jobs.push(async shown("a literal"))
	jobs.push(async shown(try texts().get(at) otherwise "a literal in its place"))
	jobs.push(async shown(try texts().get(at) otherwise "made for {at}"))
	jobs.push(async shown(corner))
	jobs.push(async shown(Line.make(at).start))
	jobs.push(async shown((try lines().get(at) otherwise Line.make(5)).start))
end 'start'

function direct(at Count)
	print("{shown(Color.green)}\n")
	print("{shown(try colors().get(at) otherwise Color.green)}\n")
	print("{shown(at)}\n")
	print("{shown("a literal")}\n")
	print("{shown(try texts().get(at) otherwise "a literal in its place")}\n")
	print("{shown(try texts().get(at) otherwise "made for {at}")}\n")
	print("{shown(corner)}\n")
	print("{shown(Line.make(at).start)}\n")
	print("{shown((try lines().get(at) otherwise Line.make(5)).start)}\n")
end 'direct'

function main() returns ExitCode
	for at in [8 as Count, 0] 'at'
		direct(at)
		var jobs = Jobs.create(0)
		start(at, jobs: jobs)
		while jobs.count() > 0 'jobs'
			print("{await jobs.remove(0)}\n")
		end 'jobs'
		start(at, jobs: jobs)
		while jobs.count() > 0 'cancelled'
			jobs.pop().cancel()
		end 'cancelled'
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
shown color green
shown color green
shown number 8
shown text 'a literal'
shown text 'a literal in its place'
shown text 'made for 8'
shown (8, 9)
shown (8, 7)
shown (5, 7)
shown color green
shown color green
shown number 8
shown text 'a literal'
shown text 'a literal in its place'
shown text 'made for 8'
shown (8, 9)
shown (8, 7)
shown (5, 7)
shown color green
shown color red
shown number 0
shown text 'a literal'
shown text 'a text 1'
shown text 'a text 1'
shown (8, 9)
shown (0, 7)
shown (1, 7)
shown color green
shown color red
shown number 0
shown text 'a literal'
shown text 'a text 1'
shown text 'a text 1'
shown (8, 9)
shown (0, 7)
shown (1, 7)
```

<!-- test: an-argument-taken-as-an-interface-value.that-the-result-lies-in -->
The box is then in the frame that starts the coroutine, which the promise never leaves. A number that the call lends is read as a value, so its promise may leave.
```maxon
interface Named
	function name() returns String
	function weight() returns borrowed Count
end 'Named'

type Row implements Named
	export var label as String
	export var n as Count

	static function make(n Count) returns Self
		return Self{label: "row {n} on the heap", n: n}
	end 'make'

	export function name() returns String
		return self.label.clone()
	end 'name'

	export function weight() returns borrowed Count
		return self.n
	end 'weight'
end 'Row'

type Point implements Named
	export var x as Count
	export var y as Count

	static function make(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'make'

	export function name() returns String
		return "({self.x}, {self.y})"
	end 'name'

	export function weight() returns borrowed Count
		return self.x
	end 'weight'
end 'Point'

enum Color implements Named
	red
	green

	export function name() returns String
		return "color {self.name}"
	end 'name'

	export function weight() returns borrowed Count
		return 1
	end 'weight'
end 'Color'

typealias Rows = Array with Row
typealias Points = Array with Point

function same(n Named) returns borrowed Named
	Scheduler.yield()
	return n
end 'same'

function weightOf(n Named) returns borrowed Count
	return n.weight()
end 'weightOf'

function weighed(at Count) returns Promise with Count
	return async weightOf((try [Row.make(3)].get(at) otherwise Row.make(4)))
end 'weighed'

function run(rows Rows, points Points, at Count)
	print("{same(try rows.get(at) otherwise Row.make(5)).name()}\n")
	let row = async same(try rows.get(at) otherwise Row.make(5))
	print("{(await row).name()}\n")
	print("{same(try points.get(at) otherwise Point.make(6, y: 7)).name()}\n")
	let point = async same(try points.get(at) otherwise Point.make(6, y: 7))
	let kept = await point
	print("{(await async same(try points.get(at) otherwise Point.make(6, y: 7))).name()}\n")
	print("{kept.name()}\n")
	print("{weightOf(try points.get(at) otherwise Point.make(6, y: 7))}\n")
	print("{await async weightOf(try points.get(at) otherwise Point.make(6, y: 7))}\n")
	let color = Color.green
	print("{same(color).name()}\n")
	let shown = async same(color)
	print("{(await shown).name()}\n")
end 'run'

function main() returns ExitCode
	let rows = [Row.make(1)]
	let points = [Point.make(1, y: 2)]
	for at in [8 as Count, 0] 'at'
		run(rows, points: points, at: at)
		print("{weightOf((try [Row.make(3)].get(at) otherwise Row.make(4)))}\n")
		print("{await weighed(at)}\n")
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
row 5 on the heap
row 5 on the heap
(6, 7)
(6, 7)
(6, 7)
6
6
color green
color green
4
4
row 1 on the heap
row 1 on the heap
(1, 2)
(1, 2)
(1, 2)
1
1
color green
color green
3
3
```

<!-- test: an-argument-taken-as-an-interface-value.by-each-kind-of-call -->
A method, a static function, a function value and generic code, and a call that converts other arguments too: an array to a view, a frozen value to what it holds, beside an argument of a lazy parameter.
```maxon
interface Named
	function name() returns String
end 'Named'

type Row implements Named
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "row {n} on the heap"}
	end 'make'

	export function name() returns String
		return self.label.clone()
	end 'name'
end 'Row'

type Teller
	export var tag as String

	static function make() returns Self
		return Self{tag: "teller"}
	end 'make'

	function tells(n Named) returns String
		return "{self.tag} tells {n.name()}"
	end 'tells'

	static function told(n Named) returns String
		return "told {n.name()}"
	end 'told'
end 'Teller'

type Source uses T where T implements Named and Droppable and Copyable
	var seed as T

	typealias Items = Array with T

	static function make(consumes seed T) returns Self
		return Self{seed: seed}
	end 'make'

	function items() returns Items
		var out = Items.create(0)
		out.push(self.seed.clone())
		return out
	end 'items'

	function plain(at Count) returns String
		return Teller.told(try self.items().get(at) otherwise self.seed.clone())
	end 'plain'

	function started(at Count) returns Promise with String
		return async Teller.told(try self.items().get(at) otherwise self.seed.clone())
	end 'started'
end 'Source'

typealias Rows = Array with Row
typealias RowSource = Source with Row
typealias FrozenRow = frozen with Row
typealias FrozenRows = Array with FrozenRow
typealias Half = float(0.0 to 10.0)
typealias Bytes = Array with Byte
typealias ByteRows = Array with Bytes

function rows() returns Rows
	return [Row.make(1)]
end 'rows'

function frozenRows() returns FrozenRows
	return [freeze(Row.make(2))]
end 'frozenRows'

function byteRows() returns ByteRows
	return [b"abc"]
end 'byteRows'

function each(n Named, bytes ArrayView with Byte, half Half, row Row, on bool, lazy note String) returns String
	return "{n.name()}, {bytes.count()} bytes, {half}, {row.label}, {note.clone() if on else "no note"}"
end 'each'

function ofAMethod(at Count) returns Promise with String
	return async Teller.make().tells(try rows().get(at) otherwise Row.make(5))
end 'ofAMethod'

function ofAStatic(at Count) returns Promise with String
	return async Teller.told(try rows().get(at) otherwise Row.make(5))
end 'ofAStatic'

function ofAFunctionValue(at Count)
	let call = function(n Named) gives "called with {n.name()}"
	print("{call(try rows().get(at) otherwise Row.make(5))}\n")
	let p = async call(try rows().get(at) otherwise Row.make(5))
	print("{await p}\n")
end 'ofAFunctionValue'

function besideEveryOther(at Count)
	print("{each((try rows().get(at) otherwise Row.make(5)), bytes: (try byteRows().get(at) otherwise b"four".clone()), half: 0.5, row: (try frozenRows().get(at) otherwise freeze(Row.make(6))), on: at > 0, note: "note {at}")}\n")
	let p = async each((try rows().get(at) otherwise Row.make(5)), bytes: (try byteRows().get(at) otherwise b"four".clone()), half: 0.5, row: (try frozenRows().get(at) otherwise freeze(Row.make(6))), on: at > 0, note: "note {at}")
	print("{await p}\n")
end 'besideEveryOther'

function main() returns ExitCode
	let source = RowSource.make(Row.make(3))
	for at in [8 as Count, 0] 'at'
		print("{Teller.make().tells(try rows().get(at) otherwise Row.make(5))}\n")
		print("{await ofAMethod(at)}\n")
		print("{Teller.told(try rows().get(at) otherwise Row.make(5))}\n")
		print("{await ofAStatic(at)}\n")
		ofAFunctionValue(at)
		besideEveryOther(at)
		print("{source.plain(at)}\n")
		print("{await source.started(at)}\n")
		source.started(at).cancel()
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
teller tells row 5 on the heap
teller tells row 5 on the heap
told row 5 on the heap
told row 5 on the heap
called with row 5 on the heap
called with row 5 on the heap
row 5 on the heap, 4 bytes, 0.5, row 6 on the heap, note 8
row 5 on the heap, 4 bytes, 0.5, row 6 on the heap, note 8
told row 3 on the heap
told row 3 on the heap
teller tells row 1 on the heap
teller tells row 1 on the heap
told row 1 on the heap
told row 1 on the heap
called with row 1 on the heap
called with row 1 on the heap
row 1 on the heap, 3 bytes, 0.5, row 2 on the heap, no note
row 1 on the heap, 3 bytes, 0.5, row 2 on the heap, no note
told row 3 on the heap
told row 3 on the heap
```

<!-- test: an-argument-taken-as-an-interface-value.of-values-that-a-try-joins -->
A try whose values are of types that join at nothing but the interface, whatever each borrows: an element of a temporary, a value made there, a number, a String literal, a constant, a frozen value, a record that its holder keeps in place, and another try. The promises are returned, stored, pushed past their function, made in a loop and cancelled.
```maxon
interface Named
	function name() returns String
end 'Named'

type Cat implements Named
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "cat {n} on the heap"}
	end 'make'

	function name() returns String
		return self.label.clone()
	end 'name'
end 'Cat'

type Dog implements Named
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "dog {n} on the heap"}
	end 'make'

	function name() returns String
		return self.label.clone()
	end 'name'
end 'Dog'

type Point implements Named
	export var x as Count
	export var y as Count

	static function make(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'make'

	function name() returns String
		return "({self.x}, {self.y})"
	end 'name'
end 'Point'

type Line
	export var start as Point
	export var cat as Cat

	static function make(n Count) returns Self
		return Self{start: Point.make(n, y: 7), cat: Cat.make(n)}
	end 'make'
end 'Line'

enum Color implements Named
	red
	green

	function name() returns String
		return "color {self.name}"
	end 'name'
end 'Color'

extension String implements Named
	function name() returns String
		return "text '{self}'"
	end 'name'
end 'String'

extension int implements Named
	function name() returns String
		return "number {self}"
	end 'name'
end 'int'

typealias FrozenCat = frozen with Cat
typealias Cats = Array with Cat
typealias Dogs = Array with Dog
typealias Points = Array with Point
typealias Colors = Array with Color
typealias Texts = Array with String
typealias FrozenCats = Array with FrozenCat
typealias Nameds = Array with Named
typealias Jobs = Array with Promise with String

type Held
	export var job as Promise with String

	static function make(consumes job Promise with String) returns Self
		return Self{job: job}
	end 'make'

	function ended(consumes self) returns String
		return await self.job
	end 'ended'
end 'Held'

let corner = Point.make(8, y: 9)

function cats() returns Cats
	return [Cat.make(1)]
end 'cats'

function dogs() returns Dogs
	return [Dog.make(2)]
end 'dogs'

function points() returns Points
	return [Point.make(1, y: 2)]
end 'points'

function colors() returns Colors
	return [Color.red]
end 'colors'

function texts() returns Texts
	return ["a text {1}"]
end 'texts'

function frozenCats() returns FrozenCats
	return [freeze(Cat.make(3))]
end 'frozenCats'

function nameds() returns Nameds
	var out = Nameds.create(0)
	out.push(Cat.make(4))
	return out
end 'nameds'

function shown(n Named) returns String
	return "shown {n.name()}"
end 'shown'

function returned(at Count) returns Promise with String
	return async shown(try cats().get(at) otherwise Dog.make(5))
end 'returned'

function stored(at Count) returns Held
	return Held.make(async shown(try points().get(at) otherwise "stored for {at}"))
end 'stored'

function plain(at Count, mutates out Texts)
	out.push(shown(try cats().get(at) otherwise Dog.make(5)))
	out.push(shown(try cats().get(at) otherwise Color.green))
	out.push(shown(try cats().get(at) otherwise at))
	out.push(shown(try cats().get(at) otherwise "a literal"))
	out.push(shown(try cats().get(at) otherwise "made for {at}"))
	out.push(shown(try cats().get(at) otherwise freeze(Dog.make(6))))
	out.push(shown(try cats().get(at) otherwise Point.make(at, y: 4)))
	out.push(shown(try cats().get(at) otherwise corner))
	out.push(shown(try cats().get(at) otherwise Line.make(at).start))
	out.push(shown(try points().get(at) otherwise Line.make(at).cat))
	out.push(shown(try colors().get(at) otherwise Cat.make(7)))
	out.push(shown(try colors().get(at) otherwise at))
	out.push(shown(try texts().get(at) otherwise Cat.make(7)))
	out.push(shown(try frozenCats().get(at) otherwise Dog.make(8)))
	out.push(shown(try nameds().get(at) otherwise "a literal"))
	out.push(shown(try nameds().get(at) otherwise corner))
	out.push(shown(try nameds().get(at) otherwise Color.green))
	out.push(shown(try cats().get(at) otherwise try dogs().get(at) otherwise Point.make(9, y: at)))
	out.push(shown(try cats().get(at) otherwise try points().get(0) otherwise Color.red))
end 'plain'

function start(at Count, mutates jobs Jobs)
	jobs.push(async shown(try cats().get(at) otherwise Dog.make(5)))
	jobs.push(async shown(try cats().get(at) otherwise Color.green))
	jobs.push(async shown(try cats().get(at) otherwise at))
	jobs.push(async shown(try cats().get(at) otherwise "a literal"))
	jobs.push(async shown(try cats().get(at) otherwise "made for {at}"))
	jobs.push(async shown(try cats().get(at) otherwise freeze(Dog.make(6))))
	jobs.push(async shown(try cats().get(at) otherwise Point.make(at, y: 4)))
	jobs.push(async shown(try cats().get(at) otherwise corner))
	jobs.push(async shown(try cats().get(at) otherwise Line.make(at).start))
	jobs.push(async shown(try points().get(at) otherwise Line.make(at).cat))
	jobs.push(async shown(try colors().get(at) otherwise Cat.make(7)))
	jobs.push(async shown(try colors().get(at) otherwise at))
	jobs.push(async shown(try texts().get(at) otherwise Cat.make(7)))
	jobs.push(async shown(try frozenCats().get(at) otherwise Dog.make(8)))
	jobs.push(async shown(try nameds().get(at) otherwise "a literal"))
	jobs.push(async shown(try nameds().get(at) otherwise corner))
	jobs.push(async shown(try nameds().get(at) otherwise Color.green))
	jobs.push(async shown(try cats().get(at) otherwise try dogs().get(at) otherwise Point.make(9, y: at)))
	jobs.push(async shown(try cats().get(at) otherwise try points().get(0) otherwise Color.red))
end 'start'

function loops(mutates jobs Jobs)
	for i in 0 upto 6 'loop'
		jobs.push(async shown(try points().get(i mod 2) otherwise Dog.make(i)))
	end 'loop'
end 'loops'

function main() returns ExitCode
	for at in [8 as Count, 0] 'at'
		print("{shown(try cats().get(at) otherwise Dog.make(5))}\n")
		print("{await returned(at)}\n")
		returned(at).cancel()
		print("{shown(try points().get(at) otherwise "stored for {at}")}\n")
		print("{stored(at).ended()}\n")
		var lines = Texts.create(0)
		var jobs = Jobs.create(0)
		plain(at, out: lines)
		start(at, jobs: jobs)
		for line in lines 'lines'
			print("{line}\n")
			print("{await try jobs.remove(0) otherwise panic("a job for each line")}\n")
		end 'lines'
		start(at, jobs: jobs)
		while jobs.count() > 0 'cancelled'
			jobs.pop().cancel()
		end 'cancelled'
	end 'at'
	var jobs = Jobs.create(0)
	loops(jobs)
	for i in 0 upto 6 'loop'
		print("{shown(try points().get(i mod 2) otherwise Dog.make(i))}\n")
		print("{await try jobs.remove(0) otherwise panic("a job for each pass")}\n")
	end 'loop'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
shown dog 5 on the heap
shown dog 5 on the heap
shown text 'stored for 8'
shown text 'stored for 8'
shown dog 5 on the heap
shown dog 5 on the heap
shown color green
shown color green
shown number 8
shown number 8
shown text 'a literal'
shown text 'a literal'
shown text 'made for 8'
shown text 'made for 8'
shown dog 6 on the heap
shown dog 6 on the heap
shown (8, 4)
shown (8, 4)
shown (8, 9)
shown (8, 9)
shown (8, 7)
shown (8, 7)
shown cat 8 on the heap
shown cat 8 on the heap
shown cat 7 on the heap
shown cat 7 on the heap
shown number 8
shown number 8
shown cat 7 on the heap
shown cat 7 on the heap
shown dog 8 on the heap
shown dog 8 on the heap
shown text 'a literal'
shown text 'a literal'
shown (8, 9)
shown (8, 9)
shown color green
shown color green
shown (9, 8)
shown (9, 8)
shown (1, 2)
shown (1, 2)
shown cat 1 on the heap
shown cat 1 on the heap
shown (1, 2)
shown (1, 2)
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown (1, 2)
shown (1, 2)
shown color red
shown color red
shown color red
shown color red
shown text 'a text 1'
shown text 'a text 1'
shown cat 3 on the heap
shown cat 3 on the heap
shown cat 4 on the heap
shown cat 4 on the heap
shown cat 4 on the heap
shown cat 4 on the heap
shown cat 4 on the heap
shown cat 4 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown (1, 2)
shown (1, 2)
shown dog 1 on the heap
shown dog 1 on the heap
shown (1, 2)
shown (1, 2)
shown dog 3 on the heap
shown dog 3 on the heap
shown (1, 2)
shown (1, 2)
shown dog 5 on the heap
shown dog 5 on the heap
```

<!-- test: an-argument-taken-as-an-interface-value.of-values-that-a-conditional-or-a-match-joins -->
A conditional and a match of such types, alone, one in another, and as the fallback of a try, in promises pushed past their function and cancelled.
```maxon
interface Named
	function name() returns String
end 'Named'

type Cat implements Named
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "cat {n} on the heap"}
	end 'make'

	function name() returns String
		return self.label.clone()
	end 'name'
end 'Cat'

type Dog implements Named
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "dog {n} on the heap"}
	end 'make'

	function name() returns String
		return self.label.clone()
	end 'name'
end 'Dog'

type Point implements Named
	export var x as Count
	export var y as Count

	static function make(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'make'

	function name() returns String
		return "({self.x}, {self.y})"
	end 'name'
end 'Point'

enum Color implements Named
	red
	green

	function name() returns String
		return "color {self.name}"
	end 'name'
end 'Color'

extension String implements Named
	function name() returns String
		return "text '{self}'"
	end 'name'
end 'String'

extension int implements Named
	function name() returns String
		return "number {self}"
	end 'name'
end 'int'

typealias Cats = Array with Cat
typealias Points = Array with Point
typealias Texts = Array with String
typealias Jobs = Array with Promise with String

let corner = Point.make(8, y: 9)

function cats() returns Cats
	return [Cat.make(1)]
end 'cats'

function points() returns Points
	return [Point.make(1, y: 2)]
end 'points'

function shown(n Named) returns String
	return "shown {n.name()}"
end 'shown'

function plain(at Count, c bool, mutates out Texts)
	out.push(shown(Color.green if c else at))
	out.push(shown("a literal" if c else Cat.make(9)))
	out.push(shown(freeze(Dog.make(6)) if c else Cat.make(9)))
	out.push(shown(Point.make(at, y: 5) if c else corner))
	out.push(shown(Point.make(at, y: 5) if c else at))
	out.push(shown(corner if c else "made for {at}"))
	out.push(shown(Cat.make(1) if c else Dog.make(2) if at > 0 else Color.red))
	out.push(shown(try cats().get(at) otherwise (Color.green if c else at)))
	out.push(shown(try cats().get(at) otherwise (corner if c else "a literal")))
	out.push(shown(try points().get(at) otherwise (freeze(Dog.make(6)) if c else Cat.make(3))))
	out.push(shown(match c 'arm'
		true gives Color.red
		false gives at
	end 'arm'))
	out.push(shown(match c 'arm'
		true gives "a literal"
		false gives Point.make(at, y: 6)
	end 'arm'))
	out.push(shown(match c 'arm'
		true gives freeze(Cat.make(4))
		false gives Dog.make(4)
	end 'arm'))
	out.push(shown(try points().get(at) otherwise match c 'arm'
		true gives Dog.make(4)
		false gives at
	end 'arm'))
end 'plain'

function start(at Count, c bool, mutates jobs Jobs)
	jobs.push(async shown(Color.green if c else at))
	jobs.push(async shown("a literal" if c else Cat.make(9)))
	jobs.push(async shown(freeze(Dog.make(6)) if c else Cat.make(9)))
	jobs.push(async shown(Point.make(at, y: 5) if c else corner))
	jobs.push(async shown(Point.make(at, y: 5) if c else at))
	jobs.push(async shown(corner if c else "made for {at}"))
	jobs.push(async shown(Cat.make(1) if c else Dog.make(2) if at > 0 else Color.red))
	jobs.push(async shown(try cats().get(at) otherwise (Color.green if c else at)))
	jobs.push(async shown(try cats().get(at) otherwise (corner if c else "a literal")))
	jobs.push(async shown(try points().get(at) otherwise (freeze(Dog.make(6)) if c else Cat.make(3))))
	jobs.push(async shown(match c 'arm'
		true gives Color.red
		false gives at
	end 'arm'))
	jobs.push(async shown(match c 'arm'
		true gives "a literal"
		false gives Point.make(at, y: 6)
	end 'arm'))
	jobs.push(async shown(match c 'arm'
		true gives freeze(Cat.make(4))
		false gives Dog.make(4)
	end 'arm'))
	jobs.push(async shown(try points().get(at) otherwise match c 'arm'
		true gives Dog.make(4)
		false gives at
	end 'arm'))
end 'start'

function main() returns ExitCode
	for at in [8 as Count, 0] 'at'
		for c in [true, false] 'c'
			var lines = Texts.create(0)
			var jobs = Jobs.create(0)
			plain(at, c: c, out: lines)
			start(at, c: c, jobs: jobs)
			for line in lines 'lines'
				print("{line}\n")
				print("{await try jobs.remove(0) otherwise panic("a job for each line")}\n")
			end 'lines'
			start(at, c: c, jobs: jobs)
			while jobs.count() > 0 'cancelled'
				jobs.pop().cancel()
			end 'cancelled'
		end 'c'
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
shown color green
shown color green
shown text 'a literal'
shown text 'a literal'
shown dog 6 on the heap
shown dog 6 on the heap
shown (8, 5)
shown (8, 5)
shown (8, 5)
shown (8, 5)
shown (8, 9)
shown (8, 9)
shown cat 1 on the heap
shown cat 1 on the heap
shown color green
shown color green
shown (8, 9)
shown (8, 9)
shown dog 6 on the heap
shown dog 6 on the heap
shown color red
shown color red
shown text 'a literal'
shown text 'a literal'
shown cat 4 on the heap
shown cat 4 on the heap
shown dog 4 on the heap
shown dog 4 on the heap
shown number 8
shown number 8
shown cat 9 on the heap
shown cat 9 on the heap
shown cat 9 on the heap
shown cat 9 on the heap
shown (8, 9)
shown (8, 9)
shown number 8
shown number 8
shown text 'made for 8'
shown text 'made for 8'
shown dog 2 on the heap
shown dog 2 on the heap
shown number 8
shown number 8
shown text 'a literal'
shown text 'a literal'
shown cat 3 on the heap
shown cat 3 on the heap
shown number 8
shown number 8
shown (8, 6)
shown (8, 6)
shown dog 4 on the heap
shown dog 4 on the heap
shown number 8
shown number 8
shown color green
shown color green
shown text 'a literal'
shown text 'a literal'
shown dog 6 on the heap
shown dog 6 on the heap
shown (0, 5)
shown (0, 5)
shown (0, 5)
shown (0, 5)
shown (8, 9)
shown (8, 9)
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown (1, 2)
shown (1, 2)
shown color red
shown color red
shown text 'a literal'
shown text 'a literal'
shown cat 4 on the heap
shown cat 4 on the heap
shown (1, 2)
shown (1, 2)
shown number 0
shown number 0
shown cat 9 on the heap
shown cat 9 on the heap
shown cat 9 on the heap
shown cat 9 on the heap
shown (8, 9)
shown (8, 9)
shown number 0
shown number 0
shown text 'made for 0'
shown text 'made for 0'
shown color red
shown color red
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown cat 1 on the heap
shown (1, 2)
shown (1, 2)
shown number 0
shown number 0
shown (0, 6)
shown (0, 6)
shown dog 4 on the heap
shown dog 4 on the heap
shown (1, 2)
shown (1, 2)
```

<!-- test: an-argument-taken-as-an-interface-value.of-joined-values-that-the-result-lies-in -->
The box is in the frame that starts the coroutine, which the promise never leaves, whichever value the try gives. A number that the call lends is read as a value, so its promise may leave.
```maxon
interface Named
	function name() returns String
	function weight() returns borrowed Count
end 'Named'

type Row implements Named
	export var label as String
	export var n as Count

	static function make(n Count) returns Self
		return Self{label: "row {n} on the heap", n: n}
	end 'make'

	export function name() returns String
		return self.label.clone()
	end 'name'

	export function weight() returns borrowed Count
		return self.n
	end 'weight'
end 'Row'

type Point implements Named
	export var x as Count
	export var y as Count

	static function make(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'make'

	export function name() returns String
		return "({self.x}, {self.y})"
	end 'name'

	export function weight() returns borrowed Count
		return self.x
	end 'weight'
end 'Point'

enum Color implements Named
	red
	green

	export function name() returns String
		return "color {self.name}"
	end 'name'

	export function weight() returns borrowed Count
		return 1
	end 'weight'
end 'Color'

typealias Rows = Array with Row
typealias Points = Array with Point

function same(n Named) returns borrowed Named
	Scheduler.yield()
	return n
end 'same'

function weightOf(n Named) returns borrowed Count
	return n.weight()
end 'weightOf'

function weighed(at Count) returns Promise with Count
	return async weightOf(try [Row.make(3)].get(at) otherwise Point.make(4, y: 5))
end 'weighed'

function run(rows Rows, points Points, at Count)
	print("{same(try rows.get(at) otherwise Point.make(6, y: 7)).name()}\n")
	let row = async same(try rows.get(at) otherwise Point.make(6, y: 7))
	let kept = await row
	print("{(await async same(try points.get(at) otherwise Row.make(5))).name()}\n")
	print("{kept.name()}\n")
	let other = async same(try points.get(at) otherwise try rows.get(at) otherwise Color.green)
	print("{same(try points.get(at) otherwise try rows.get(at) otherwise Color.green).name()}\n")
	print("{(await other).name()}\n")
end 'run'

function main() returns ExitCode
	let rows = [Row.make(1)]
	let points = [Point.make(1, y: 2)]
	for at in [8 as Count, 0] 'at'
		run(rows, points: points, at: at)
		print("{weightOf(try [Row.make(3)].get(at) otherwise Point.make(4, y: 5))}\n")
		print("{await weighed(at)}\n")
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
(6, 7)
row 5 on the heap
(6, 7)
color green
color green
4
4
row 1 on the heap
(1, 2)
row 1 on the heap
(1, 2)
(1, 2)
3
3
```

<!-- test: an-argument-taken-as-an-interface-value.of-joined-values-by-each-kind-of-call -->
A method with two such arguments, a static function, a function value, a default and generic code, and a call whose later argument fails once the first has made its box.
```maxon
interface Named
	function name() returns String
end 'Named'

type Cat implements Named
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "cat {n} on the heap"}
	end 'make'

	function name() returns String
		return self.label.clone()
	end 'name'
end 'Cat'

type Dog implements Named
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "dog {n} on the heap"}
	end 'make'

	function name() returns String
		return self.label.clone()
	end 'name'
end 'Dog'

type Point implements Named
	export var x as Count
	export var y as Count

	static function make(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'make'

	function name() returns String
		return "({self.x}, {self.y})"
	end 'name'
end 'Point'

type Teller
	export var tag as String

	static function make() returns Self
		return Self{tag: "teller"}
	end 'make'

	function tells(n Named, m Named) returns String
		return "{self.tag} tells {n.name()} and {m.name()}"
	end 'tells'

	static function told(n Named) returns String
		return "told {n.name()}"
	end 'told'
end 'Teller'

type Source uses T where T implements Named and Droppable and Copyable
	var seed as T

	typealias Items = Array with T

	static function make(consumes seed T) returns Self
		return Self{seed: seed}
	end 'make'

	function items() returns Items
		var out = Items.create(0)
		out.push(self.seed.clone())
		return out
	end 'items'

	function plain(at Count) returns String
		return Teller.told(try self.items().get(at) otherwise Dog.make(6))
	end 'plain'

	function started(at Count) returns Promise with String
		return async Teller.told(try self.items().get(at) otherwise Dog.make(6))
	end 'started'
end 'Source'

typealias Cats = Array with Cat
typealias Points = Array with Point
typealias CatSource = Source with Cat
typealias PointSource = Source with Point

function cats() returns Cats
	return [Cat.make(1)]
end 'cats'

function points() returns Points
	return [Point.make(1, y: 2)]
end 'points'

function besides(k Count, n Named = try cats().get(5) otherwise Point.make(3, y: 4)) returns String
	return "{k} beside {n.name()}"
end 'besides'

function counted(n Named, k Count) returns String
	return "{n.name()} and {k}"
end 'counted'

function even(k Count) returns Count throws ArrayError
	if k mod 2 == 1 then throw ArrayError.emptySlot
	return k
end 'even'

function ofAMethod(at Count) returns Promise with String
	return async Teller.make().tells(try cats().get(at) otherwise Dog.make(5), m: try points().get(at) otherwise Cat.make(6))
end 'ofAMethod'

function ofAStatic(at Count) returns Promise with String
	return async Teller.told(try points().get(at) otherwise Dog.make(5))
end 'ofAStatic'

function ofAFunctionValue(at Count)
	let call = function(n Named) gives "called with {n.name()}"
	print("{call(try points().get(at) otherwise Dog.make(5))}\n")
	let p = async call(try points().get(at) otherwise Dog.make(5))
	print("{await p}\n")
end 'ofAFunctionValue'

function ofADefault(at Count)
	print("{besides(at)}\n")
	let p = async besides(at)
	print("{await p}\n")
end 'ofADefault'

function besideOneThatFails()
	for i in 0 upto 4 'loop'
		print("{counted(try points().get(i) otherwise Dog.make(i), k: try even(i) otherwise continue)}\n")
		let p = async counted(try points().get(i) otherwise Dog.make(i), k: try even(i) otherwise continue)
		print("{await p}\n")
	end 'loop'
end 'besideOneThatFails'

function main() returns ExitCode
	let source = CatSource.make(Cat.make(3))
	let inPlace = PointSource.make(Point.make(3, y: 3))
	for at in [8 as Count, 0] 'at'
		print("{Teller.make().tells(try cats().get(at) otherwise Dog.make(5), m: try points().get(at) otherwise Cat.make(6))}\n")
		print("{await ofAMethod(at)}\n")
		print("{Teller.told(try points().get(at) otherwise Dog.make(5))}\n")
		print("{await ofAStatic(at)}\n")
		ofAFunctionValue(at)
		ofADefault(at)
		print("{source.plain(at)}\n")
		print("{await source.started(at)}\n")
		print("{inPlace.plain(at)}\n")
		print("{await inPlace.started(at)}\n")
		inPlace.started(at).cancel()
	end 'at'
	besideOneThatFails()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
teller tells dog 5 on the heap and cat 6 on the heap
teller tells dog 5 on the heap and cat 6 on the heap
told dog 5 on the heap
told dog 5 on the heap
called with dog 5 on the heap
called with dog 5 on the heap
8 beside (3, 4)
8 beside (3, 4)
told dog 6 on the heap
told dog 6 on the heap
told dog 6 on the heap
told dog 6 on the heap
teller tells cat 1 on the heap and (1, 2)
teller tells cat 1 on the heap and (1, 2)
told (1, 2)
told (1, 2)
called with (1, 2)
called with (1, 2)
0 beside (3, 4)
0 beside (3, 4)
told cat 3 on the heap
told cat 3 on the heap
told (3, 3)
told (3, 3)
(1, 2) and 0
(1, 2) and 0
dog 2 on the heap and 2
dog 2 on the heap and 2
```

<!-- test: an-argument-taken-as-an-interface-value.of-values-with-a-type-of-their-own -->
Values that join at a type of their own go into the interface as that type, once, whether a conditional, a match or a try joins them. A branch written `as` the interface is boxed by itself, and so is each where one would be another kind of number at the join, an enum beside an integer say, where one is a literal that the join would build as another type, or where they are of two typealiases of one instance.
```maxon
interface Named
	function name() returns String
end 'Named'

typealias Amount = int(0 to 100)

enum Level implements Named
	low = 1
	high = 3

	function name() returns String
		return "level {self.name}"
	end 'name'
end 'Level'

extension int implements Named
	function name() returns String
		return "number {self}"
	end 'name'
end 'int'

type Counter uses T
	var n as Amount

	static function make(n Amount) returns Self
		return Self{n: n}
	end 'make'
end 'Counter'

extension Counter implements Named
	function name() returns String
		return "counter {self.n}"
	end 'name'
end 'Counter'

extension String implements Named
	function name() returns String
		return "text '{self}'"
	end 'name'
end 'String'

extension Array implements Named where Element implements Droppable
	function name() returns String
		return "array of {count()}"
	end 'name'
end 'Array'

typealias Amounts = Array with Amount
typealias Wins = Counter with Amount
typealias Losses = Counter with Amount
typealias Levels = Array with Level

function amount() returns Amount
	return 5
end 'amount'

function shown(n Named) returns String
	return "shown {n.name()}"
end 'shown'

function conditional(first bool) returns Promise with String
	return async shown(amount() if first else Level.high)
end 'conditional'

function matched(first bool) returns Promise with String
	return async shown(match first 'first'
		true gives amount()
		false gives Level.high
	end 'first')
end 'matched'

function tried(first bool) returns Promise with String
	return async shown(try [amount()].get(0 if first else 8) otherwise Level.high)
end 'tried'

function ofOneType(first bool) returns Promise with String
	return async shown(try [Level.low].get(0 if first else 8) otherwise Level.high)
end 'ofOneType'

function boxedThere(first bool) returns Promise with String
	return async shown(amount() if first else Level.high as Named)
end 'boxedThere'

function asWritten(first bool) returns Promise with String
	return async shown(["a", "b"] if first else [amount()])
end 'asWritten'

function ofTwoBrands(first bool) returns Promise with String
	return async shown(Wins.make(1) if first else Losses.make(2))
end 'ofTwoBrands'

function chosenText(at Count) returns Promise with String
	return async shown(try [amount()].get(at) otherwise ("a" if at > 5 else "b"))
end 'chosenText'

function main() returns ExitCode
	for first in [true, false] 'first'
		let joined = amount() if first else Level.high
		print("{shown(joined)}\n")
		print("{shown(amount() if first else Level.high)}\n")
		print("{await conditional(first)}\n")
		print("{await matched(first)}\n")
		print("{shown(try [amount()].get(0 if first else 8) otherwise Level.high)}\n")
		print("{await tried(first)}\n")
		print("{shown(try [Level.low].get(0 if first else 8) otherwise Level.high)}\n")
		print("{await ofOneType(first)}\n")
		print("{shown(amount() if first else Level.high as Named)}\n")
		print("{await boxedThere(first)}\n")
		print("{shown(["a", "b"] if first else [amount()])}\n")
		print("{await asWritten(first)}\n")
		print("{shown(Wins.make(1) if first else Losses.make(2))}\n")
		print("{await ofTwoBrands(first)}\n")
	end 'first'
	for at in [8 as Count, 3, 0] 'at'
		print("{shown(try [amount()].get(at) otherwise ("a" if at > 5 else "b"))}\n")
		print("{await chosenText(at)}\n")
	end 'at'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
shown number 5
shown number 5
shown number 5
shown number 5
shown number 5
shown number 5
shown level low
shown level low
shown number 5
shown number 5
shown array of 2
shown array of 2
shown counter 1
shown counter 1
shown number 3
shown level high
shown level high
shown level high
shown level high
shown level high
shown level high
shown level high
shown level high
shown level high
shown array of 1
shown array of 1
shown counter 2
shown counter 2
shown text 'a'
shown text 'a'
shown text 'b'
shown text 'b'
shown number 5
shown number 5
```

<!-- test: an-argument-taken-as-an-interface-handle -->
A handle of a service that a fallback gives, and the owner of one, where the handle of an interface is taken.
```maxon
typealias Tally = int(0 to 1000)

interface Asked
	function ask(mutates self) returns Tally throws ReplyStopped
end 'Asked'

service Answering implements Asked has stopPolicy Discard
	var tally as Tally

	static function create(tally Tally) returns Self
		return Self{tally: tally}
	end 'create'

	export function ask(mutates self) returns Tally throws ReplyStopped
		return self.tally
	end 'ask'
end 'Answering'

typealias Handles = Array with Answering.handle

function handles(h Answering.handle) returns Handles
	return [h.clone()]
end 'handles'

function answer(of Asked.handle) returns Tally
	let reply = try of.ask() otherwise return 0
	return try await reply otherwise 0
end 'answer'

function started(at Count, first Answering.owner, second Answering.owner) returns Promise with Tally
	return async answer(try handles(first.handle).get(at) otherwise second.handle)
end 'started'

function main() returns ExitCode
	let first = spawn Answering.create(3)
	let second = spawn Answering.create(4)
	for at in [8 as Count, 0] 'at'
		print("{answer(try handles(first.handle).get(at) otherwise second.handle)}\n")
		print("{await started(at, first: first, second: second)}\n")
		started(at, first: first, second: second).cancel()
		print("{answer(first)}\n")
		let p = async answer(first)
		print("{await p}\n")
	end 'at'
	first.stop()
	second.stop()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
4
4
3
3
3
3
3
3
```

### The end of a service by its owner

<!-- test: a-service-ended-by-its-owner.both-forms -->
In a task the stop returns once the service has ended. In a message the service adopts the child, and ends only after it.
```maxon
typealias Num = int(0 to 1000)

service Tally has stopPolicy Drain
	var count as Num

	static function create() returns Self
		return Self{count: 0}
	end 'create'

	export function add(mutates self, n Num)
		count = try count + n otherwise count
		print("add {n}\n")
	end 'add'
end 'Tally'

service Parent has stopPolicy Drain
	var runs as Num

	static function create() returns Self
		return Self{runs: 0}
	end 'create'

	export function run(n Num)
		let child = spawn Tally.create()
		try child.add(n) otherwise ignore
		await async child.stop()
	end 'run'
end 'Parent'

function finish(consumes o Tally.owner)
	o.stop()
end 'finish'

function main() returns ExitCode
	let direct = spawn Tally.create()
	try direct.add(1) otherwise ignore
	direct.stop()
	print("ended 1\n")
	let started = spawn Tally.create()
	try started.add(2) otherwise ignore
	await async started.stop()
	print("ended 2\n")
	let helped = spawn Tally.create()
	try helped.add(3) otherwise ignore
	await async finish(helped)
	print("ended 3\n")
	let asked = spawn Tally.create()
	try asked.add(4) otherwise ignore
	let asking = async asked.handle.requestStop()
	await asking
	await async asked.stop()
	print("ended 4\n")
	let parent = spawn Parent.create()
	try parent.run(5) otherwise ignore
	parent.stop()
	print("ended 5\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
add 1
ended 1
add 2
ended 2
add 3
ended 3
add 4
ended 4
add 5
ended 5
```

### A place that a call lends from a temporary that only borrows

A cursor, and a record or a tuple that holds nothing but one, owns nothing that the place could lie in: the place lies in what the
cursor walks. So the temporary moves into the coroutine as any other argument does, and the promise is held to what it borrows.

<!-- test: a-lend-from-a-temporary-iterator.kept -->
```maxon
typealias Names = Array with String

function main() returns ExitCode
	let names = ["the first name {1}, on the heap", "the second name {2}, on the heap"] as Names
	let direct = (try names.createIterator() otherwise panic("none")).current()
	print("{direct}\n")
	let p = async (try names.createIterator() otherwise panic("none")).current()
	print("{await p}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the first name 1, on the heap
the first name 1, on the heap
```

<!-- test: a-lend-through-a-temporary-argument.kept -->
```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

type Walker
	export var walk as Walk

	static function make(names Names) returns Self
		return Self{walk: try names.createIterator() otherwise panic("none")}
	end 'make'

	function name() returns borrowed String
		return self.walk.current()
	end 'name'
end 'Walker'

function nameOf(walk Walk) returns borrowed String
	return walk.current()
end 'nameOf'

function main() returns ExitCode
	let names = ["the first name {1}, on the heap", "the second name {2}, on the heap"] as Names
	let p = async nameOf(try names.createIterator() otherwise panic("none"))
	print("{await p}\n")
	let q = async Walker.make(names).name()
	print("{await q}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the first name 1, on the heap
the first name 1, on the heap
```

<!-- test: a-lend-from-a-temporary-that-only-borrows.every-form -->
```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

typealias Pair = (Walk, Count)

type Walker
	export var walk as Walk

	static function make(names Names) returns Self
		return Self{walk: try names.createIterator() otherwise panic("none")}
	end 'make'

	function name() returns borrowed String
		sleep(1)
		return self.walk.current()
	end 'name'

	function size() returns Count
		sleep(1)
		return self.walk.current().byteLength()
	end 'size'
end 'Walker'

function listed() returns Names
	return ["the first name {1}, on the heap", "the second name {2}, on the heap"]
end 'listed'

function paired(names Names) returns Pair
	return (try names.createIterator() otherwise panic("none"), 3)
end 'paired'

function nameOf(pair Pair) returns borrowed String
	sleep(1)
	return pair.0.current()
end 'nameOf'

function told(walk Walk, lazy message String) returns borrowed String
	sleep(1)
	print("{message}\n")
	return walk.current()
end 'told'

function main() returns ExitCode
	let names = listed()
	let tag = "tag {names.count()}"
	print("{nameOf(paired(names))}\n{await async nameOf(paired(names))}\n")
	let tuple = async nameOf(paired(names))
	let record = async Walker.make(names).name()
	let field = async Walker.make(names).walk.current()
	let lazily = async told(try names.createIterator() otherwise panic("none"), message: "told {tag}")
	sleep(3)
	print("{await tuple}\n{await record}\n{await field}\n{await lazily}\n")
	let unstarted = async told(try names.createIterator() otherwise panic("none"), message: "never told")
	unstarted.cancel()
	let midway = async Walker.make(names).name()
	Scheduler.yield()
	midway.cancel()
	(async Walker.make(names).name()).cancel()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
the first name 1, on the heap
the first name 1, on the heap
told tag 2
the first name 1, on the heap
the first name 1, on the heap
the first name 1, on the heap
the first name 1, on the heap
```

<!-- test: refused.a-change-of-what-a-temporary-that-only-borrows-walks -->
What the temporary walks stays as it is until the await, and for as long as what the await gives is used, a receiver's too.
```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

type Walker
	export var walk as Walk

	static function make(names Names) returns Self
		return Self{walk: try names.createIterator() otherwise panic("none")}
	end 'make'

	function name() returns borrowed String
		sleep(1)
		return self.walk.current()
	end 'name'

	function size() returns Count
		sleep(1)
		return self.walk.current().byteLength()
	end 'size'
end 'Walker'

function listed() returns Names
	return ["the first name {1}, on the heap", "the second name {2}, on the heap"]
end 'listed'

function nameOf(walk Walk) returns borrowed String
	return walk.current()
end 'nameOf'

function argument()
	var names = listed()
	let p = async nameOf(try names.createIterator() otherwise panic("none"))
	names.clear()
	print("{await p}\n")
end 'argument'

function receiver()
	var names = listed()
	let p = async Walker.make(names).name()
	names.clear()
	print("{await p}\n")
end 'receiver'

function result()
	var names = listed()
	let p = async Walker.make(names).name()
	let name = await p
	names.clear()
	print("{name}\n")
end 'result'

function receiverOfANumber()
	var names = listed()
	let p = async Walker.make(names).size()
	names.clear()
	print("{await p}\n")
end 'receiverOfANumber'

function main() returns ExitCode
	argument()
	receiver()
	result()
	receiverOfANumber()
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/async-as-call/refused.a-change-of-what-a-temporary-that-only-borrows-walks.maxon:35:2: 'names' is lent to the coroutine of the `async` call at 34:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the last use of what that await gives, or bind a copy to a variable and pass the coroutine that variable
error E3943: specs/async-as-call/refused.a-change-of-what-a-temporary-that-only-borrows-walks.maxon:42:2: 'names' is lent to the coroutine of the `async` call at 41:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the last use of what that await gives, or bind a copy to a variable and pass the coroutine that variable
error E3186: specs/async-as-call/refused.a-change-of-what-a-temporary-that-only-borrows-walks.maxon:50:2: 'names' is lent to 'name', which is still used at line 51, so 'names' cannot be changed or moved here; copy what 'name' is bound to with '.clone()', or change it after the last use of 'name'
error E3943: specs/async-as-call/refused.a-change-of-what-a-temporary-that-only-borrows-walks.maxon:57:2: 'names' is lent to the coroutine of the `async` call at 56:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: refused.a-lend-from-a-temporary-that-may-hold-the-place -->
A temporary that owns a part of the type of the place may be where the place lies, and it ends with the statement.
```maxon
typealias Names = Array with String

typealias Walk = ArrayIterator with String

type Owner
	export var walk as Walk
	export var own as String

	static function make(names Names) returns Self
		return Self{walk: try names.createIterator() otherwise panic("none"), own: "own {names.count()}"}
	end 'make'

	function name() returns borrowed String
		return self.walk.current()
	end 'name'
end 'Owner'

function listed() returns Names
	return ["the first name {1}, on the heap", "the second name {2}, on the heap"]
end 'listed'

function main() returns ExitCode
	let names = listed()
	let p = async Owner.make(names).name()
	print("{await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-as-call/refused.a-lend-from-a-temporary-that-may-hold-the-place.maxon:25:22: 'p' is the promise of what 'name' lends from this value, which ends with the statement, so an await of 'p' would read it after its end; bind the value to a variable first
```

### A view that the call takes over and returns as borrowed

What a `consumes` or `destructs` parameter takes ends with the call, so the result lies in nothing of it but what it borrows: the
promise and what its await gives are held to the array of the view, as the result of the direct call is.

<!-- test: a-view-taken-over.every-form -->
```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

typealias Turns = int(0 to 1000000)

interface Taken
	function taken(consumes self) returns borrowed Self
end 'Taken'

extension Taken
	function again(consumes self, lazy note String) returns borrowed Self
		if note.count() == 0 then panic("no note")
		return self.taken()
	end 'again'
end 'Taken'

extension ArrayView implements Taken
	function taken(consumes self) returns borrowed Self
		return self
	end 'taken'
end 'ArrayView'

type Held
	export var name as String
	export var part as Part

	static function make(consumes name String, part Part) returns Self
		return Self{name: name, part: part}
	end 'make'

	function out(consumes self) returns borrowed Part
		return self.part
	end 'out'
end 'Held'

type Closed
	export var part as Part

	static function make(part Part) returns Self
		return Self{part: part}
	end 'make'

	function close(destructs self)
		print("close\n")
	end 'close'

	function end(destructs self) returns borrowed Part
		return self.part
	end 'end'
end 'Closed'

function whole(names Names) returns Part
	return try names.slice(0, endIndex: names.count() as ElementIndex) otherwise panic("range")
end 'whole'

function given(consumes p Part) returns borrowed Part
	return p
end 'given'

function ofRecord(consumes h Held) returns borrowed Part
	return h.part
end 'ofRecord'

function ofTuple(consumes t (String, Part)) returns borrowed Part
	return t.1
end 'ofTuple'

function noted(consumes p Part, on bool, lazy note String) returns borrowed Part
	if on then print("{note}\n")
	return p
end 'noted'

function read(p Part) returns String
	return "{p.count()} {try p.get(0) otherwise panic("range")}"
end 'read'

function main() returns ExitCode
	let names = ["the first name {1}, on the heap", "the second name {2}, on the heap"] as Names
	print("direct {read(given(whole(names)))} {read(Closed.make(whole(names)).end())} {read(ofRecord(Held.make("h", part: whole(names))))}\n")
	print("direct {read(ofTuple(("t", whole(names))))} {read(whole(names).taken())} {read(Held.make("h", part: whole(names)).out())}\n")
	print("direct {read(noted(whole(names), on: true, note: "note {names.count()}"))} {read(whole(names).again("n"))}\n")
	print("awaited {read(await async given(whole(names)))} {read(await async Closed.make(whole(names)).end())} {read(await async ofRecord(Held.make("h", part: whole(names))))}\n")
	print("awaited {read(await async ofTuple(("t", whole(names))))} {read(await async whole(names).taken())} {read(await async Held.make("h", part: whole(names)).out())}\n")
	print("awaited {read(await async noted(whole(names), on: true, note: "note {names.count()}"))} {read(await async whole(names).again("n"))}\n")
	let a = async given(whole(names))
	let c = async ofRecord(Held.make("h", part: whole(names)))
	let d = async ofTuple(("t", whole(names)))
	let e = async whole(names).taken()
	let f = async Held.make("h", part: whole(names)).out()
	let g = async noted(whole(names), on: true, note: "kept note")
	let h = async whole(names).again("n")
	let v = whole(names)
	let j = async given(v)
	print("between\n")
	print("kept {read(await a)} {read(await c)} {read(await d)} {read(await e)}\n")
	print("kept {read(await f)} {read(await g)} {read(await h)} {read(await j)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
direct 2 the first name 1, on the heap 2 the first name 1, on the heap 2 the first name 1, on the heap
direct 2 the first name 1, on the heap 2 the first name 1, on the heap 2 the first name 1, on the heap
note 2
direct 2 the first name 1, on the heap 2 the first name 1, on the heap
awaited 2 the first name 1, on the heap 2 the first name 1, on the heap 2 the first name 1, on the heap
awaited 2 the first name 1, on the heap 2 the first name 1, on the heap 2 the first name 1, on the heap
note 2
awaited 2 the first name 1, on the heap 2 the first name 1, on the heap
between
kept note
kept 2 the first name 1, on the heap 2 the first name 1, on the heap 2 the first name 1, on the heap 2 the first name 1, on the heap
kept 2 the first name 1, on the heap 2 the first name 1, on the heap 2 the first name 1, on the heap 2 the first name 1, on the heap
```

<!-- test: a-view-taken-over.of-a-temporary-array -->
```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

typealias Turns = int(0 to 1000000)

interface Taken
	function taken(consumes self) returns borrowed Self
end 'Taken'

extension Taken
	function again(consumes self, lazy note String) returns borrowed Self
		if note.count() == 0 then panic("no note")
		return self.taken()
	end 'again'
end 'Taken'

extension ArrayView implements Taken
	function taken(consumes self) returns borrowed Self
		return self
	end 'taken'
end 'ArrayView'

type Held
	export var name as String
	export var part as Part

	static function make(consumes name String, part Part) returns Self
		return Self{name: name, part: part}
	end 'make'

	function out(consumes self) returns borrowed Part
		return self.part
	end 'out'
end 'Held'

type Closed
	export var part as Part

	static function make(part Part) returns Self
		return Self{part: part}
	end 'make'

	function close(destructs self)
		print("close\n")
	end 'close'

	function end(destructs self) returns borrowed Part
		return self.part
	end 'end'
end 'Closed'

function whole(names Names) returns Part
	return try names.slice(0, endIndex: names.count() as ElementIndex) otherwise panic("range")
end 'whole'

function given(consumes p Part) returns borrowed Part
	return p
end 'given'

function ofTuple(consumes t (String, Part)) returns borrowed Part
	return t.1
end 'ofTuple'

function noted(consumes p Part, on bool, lazy note String) returns borrowed Part
	if on then print("{note}\n")
	return p
end 'noted'

function read(p Part) returns String
	return "{p.count()} {try p.get(0) otherwise panic("range")}"
end 'read'

function other(n Turns) returns Names
	return ["another name {n}, long enough to lie on the heap"]
end 'other'

function main() returns ExitCode
	print("{read(given(whole(other(1))))} {read(await async given(whole(other(1))))}\n")
	print("{read(whole(other(2)).again("n"))} {read(await async whole(other(2)).again("n"))}\n")
	print("{read(ofTuple(("t", whole(other(3)))))} {read(await async ofTuple(("t", whole(other(3)))))}\n")
	print("{read(noted(whole(other(4)), on: true, note: "n"))} {read(await async noted(whole(other(4)), on: true, note: "n"))}\n")
	print("{read(Held.make("h", part: whole(other(5))).out())} {read(await async Held.make("h", part: whole(other(5))).out())}\n")
	print("{read(Closed.make(whole(other(6))).end())} {read(await async Closed.make(whole(other(6))).end())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
1 another name 1, long enough to lie on the heap 1 another name 1, long enough to lie on the heap
1 another name 2, long enough to lie on the heap 1 another name 2, long enough to lie on the heap
1 another name 3, long enough to lie on the heap 1 another name 3, long enough to lie on the heap
n
n
1 another name 4, long enough to lie on the heap 1 another name 4, long enough to lie on the heap
1 another name 5, long enough to lie on the heap 1 another name 5, long enough to lie on the heap
1 another name 6, long enough to lie on the heap 1 another name 6, long enough to lie on the heap
```

<!-- test: cancel.a-view-taken-over -->
```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

typealias Turns = int(0 to 1000000)

interface Taken
	function taken(consumes self) returns borrowed Self
end 'Taken'

extension Taken
	function again(consumes self, lazy note String) returns borrowed Self
		if note.count() == 0 then panic("no note")
		return self.taken()
	end 'again'
end 'Taken'

extension ArrayView implements Taken
	function taken(consumes self) returns borrowed Self
		return self
	end 'taken'
end 'ArrayView'

type Held
	export var name as String
	export var part as Part

	static function make(consumes name String, part Part) returns Self
		return Self{name: name, part: part}
	end 'make'

	function out(consumes self) returns borrowed Part
		return self.part
	end 'out'
end 'Held'

function whole(names Names) returns Part
	return try names.slice(0, endIndex: names.count() as ElementIndex) otherwise panic("range")
end 'whole'

function given(consumes p Part) returns borrowed Part
	return p
end 'given'

function ofRecord(consumes h Held) returns borrowed Part
	return h.part
end 'ofRecord'

function ofTuple(consumes t (String, Part)) returns borrowed Part
	return t.1
end 'ofTuple'

function noted(consumes p Part, on bool, lazy note String) returns borrowed Part
	if on then print("{note}\n")
	return p
end 'noted'

function late(consumes p Part) returns borrowed Part
	sleep(60000)
	return p
end 'late'

function lateOut(consumes t (String, Part), lazy note String) returns borrowed Part
	sleep(60000)
	if note.count() == 0 then panic("no note")
	return t.1
end 'lateOut'

function other() returns Names
	return ["another name {3}, long enough to lie on the heap"]
end 'other'

function beforeTheStart(names Names)
	(async given(whole(names))).cancel()
	(async whole(names).taken()).cancel()
	(async whole(names).again("note {names.count()}")).cancel()
	(async Held.make("held {names.count()}, long enough to lie on the heap", part: whole(names)).out()).cancel()
	let a = async given(whole(names))
	a.cancel()
	let b = async ofRecord(Held.make("held {names.count()}, long enough to lie on the heap", part: whole(names)))
	b.cancel()
	let c = async ofTuple(("tuple {names.count()}, long enough to lie on the heap", whole(names)))
	c.cancel()
	let d = async whole(names).taken()
	d.cancel()
	let e = async whole(names).again("note")
	e.cancel()
	let f = async noted(whole(names), on: true, note: "note")
	f.cancel()
	(async given(whole(other()))).cancel()
	(async whole(other()).taken()).cancel()
end 'beforeTheStart'

function midway(names Names)
	let a = async late(whole(names))
	let b = async lateOut(("tuple {names.count()}, long enough to lie on the heap", whole(names)), note: "note")
	sleep(1)
	a.cancel()
	b.cancel()
end 'midway'

function afterTheEnd(names Names)
	let a = async given(whole(names))
	let b = async whole(names).again("note")
	sleep(1)
	a.cancel()
	b.cancel()
end 'afterTheEnd'

function balance(phase String, before HeapCount)
	let after = HeapStats.allocationsLive()
	print("{phase} {"balanced" if after == before else "{after} live where {before} were"}\n")
end 'balance'

function main() returns ExitCode
	let names = other()
	beforeTheStart(names)
	midway(names)
	afterTheEnd(names)
	let live = HeapStats.allocationsLive()
	beforeTheStart(names)
	balance("before the start", before: live)
	midway(names)
	balance("midway", before: live)
	afterTheEnd(names)
	balance("after the end", before: live)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
before the start balanced
midway balanced
after the end balanced
```

<!-- test: refused.a-change-of-the-array-of-a-view-taken-over -->
```maxon
typealias Names = Array with String

typealias Part = ArrayView with String

typealias Turns = int(0 to 1000000)

interface Taken
	function taken(consumes self) returns borrowed Self
end 'Taken'

extension Taken
	function again(consumes self, lazy note String) returns borrowed Self
		if note.count() == 0 then panic("no note")
		return self.taken()
	end 'again'
end 'Taken'

extension ArrayView implements Taken
	function taken(consumes self) returns borrowed Self
		return self
	end 'taken'
end 'ArrayView'

type Held
	export var name as String
	export var part as Part

	static function make(consumes name String, part Part) returns Self
		return Self{name: name, part: part}
	end 'make'

	function out(consumes self) returns borrowed Part
		return self.part
	end 'out'
end 'Held'

type Closed
	export var part as Part

	static function make(part Part) returns Self
		return Self{part: part}
	end 'make'

	function close(destructs self)
		print("close\n")
	end 'close'

	function end(destructs self) returns borrowed Part
		return self.part
	end 'end'
end 'Closed'

function whole(names Names) returns Part
	return try names.slice(0, endIndex: names.count() as ElementIndex) otherwise panic("range")
end 'whole'

function given(consumes p Part) returns borrowed Part
	return p
end 'given'

function ofRecord(consumes h Held) returns borrowed Part
	return h.part
end 'ofRecord'

function ofTuple(consumes t (String, Part)) returns borrowed Part
	return t.1
end 'ofTuple'

function noted(consumes p Part, on bool, lazy note String) returns borrowed Part
	if on then print("{note}\n")
	return p
end 'noted'

function read(p Part) returns String
	return "{p.count()} {try p.get(0) otherwise panic("range")}"
end 'read'

function other() returns Names
	return ["another name {3}, long enough to lie on the heap"]
end 'other'

function changedBeforeTheAwaitOfGiven()
	var names = other()
	let p = async given(whole(names))
	names = other()
	print("{read(await p)}\n")
end 'changedBeforeTheAwaitOfGiven'

function changedBeforeTheAwaitOfReceiver()
	var names = other()
	let p = async whole(names).taken()
	names = other()
	print("{read(await p)}\n")
end 'changedBeforeTheAwaitOfReceiver'

function changedBeforeTheAwaitOfGeneric()
	var names = other()
	let p = async whole(names).again("n")
	names = other()
	print("{read(await p)}\n")
end 'changedBeforeTheAwaitOfGeneric'

function changedBeforeTheAwaitOfLazy()
	var names = other()
	let p = async noted(whole(names), on: true, note: "n")
	names = other()
	print("{read(await p)}\n")
end 'changedBeforeTheAwaitOfLazy'

function changedBeforeTheAwaitOfRecord()
	var names = other()
	let p = async ofRecord(Held.make("h", part: whole(names)))
	names = other()
	print("{read(await p)}\n")
end 'changedBeforeTheAwaitOfRecord'

function changedBeforeTheAwaitOfTuple()
	var names = other()
	let p = async ofTuple(("t", whole(names)))
	names = other()
	print("{read(await p)}\n")
end 'changedBeforeTheAwaitOfTuple'

function changedBeforeTheAwaitOfNamed()
	var names = other()
	let v = whole(names)
	let p = async given(v)
	names = other()
	print("{read(await p)}\n")
end 'changedBeforeTheAwaitOfNamed'

function changedInUseOfGiven()
	var names = other()
	let a = await async given(whole(names))
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfGiven'

function changedInUseOfReceiver()
	var names = other()
	let a = await async whole(names).taken()
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfReceiver'

function changedInUseOfGeneric()
	var names = other()
	let a = await async whole(names).again("n")
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfGeneric'

function changedInUseOfLazy()
	var names = other()
	let a = await async noted(whole(names), on: true, note: "n")
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfLazy'

function changedInUseOfRecord()
	var names = other()
	let a = await async ofRecord(Held.make("h", part: whole(names)))
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfRecord'

function changedInUseOfTuple()
	var names = other()
	let a = await async ofTuple(("t", whole(names)))
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfTuple'

function changedInUseOfNamed()
	var names = other()
	let v = whole(names)
	let a = await async given(v)
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfNamed'

function changedInUseOfKeptGiven()
	var names = other()
	let p = async given(whole(names))
	let a = await p
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfKeptGiven'

function changedInUseOfKeptGeneric()
	var names = other()
	let p = async whole(names).again("n")
	let a = await p
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfKeptGeneric'

function changedInUseOfKeptLazy()
	var names = other()
	let p = async noted(whole(names), on: true, note: "n")
	let a = await p
	names.push("a")
	print("{read(a)}\n")
end 'changedInUseOfKeptLazy'

function keptOfATemporaryGiven()
	let p = async given(whole(other()))
	print("{read(await p)}\n")
end 'keptOfATemporaryGiven'

function keptOfATemporaryReceiver()
	let p = async whole(other()).taken()
	print("{read(await p)}\n")
end 'keptOfATemporaryReceiver'

function keptOfATemporaryGeneric()
	let p = async whole(other()).again("n")
	print("{read(await p)}\n")
end 'keptOfATemporaryGeneric'

function keptOfATemporaryLazy()
	let p = async noted(whole(other()), on: true, note: "n")
	print("{read(await p)}\n")
end 'keptOfATemporaryLazy'

function keptOfATemporaryRecord()
	let p = async ofRecord(Held.make("h", part: whole(other())))
	print("{read(await p)}\n")
end 'keptOfATemporaryRecord'

function keptOfATemporaryTuple()
	let p = async ofTuple(("t", whole(other())))
	print("{read(await p)}\n")
end 'keptOfATemporaryTuple'

function boundOfATemporaryGiven()
	let a = await async given(whole(other()))
	print("{read(a)}\n")
end 'boundOfATemporaryGiven'

function boundOfATemporaryGeneric()
	let a = await async whole(other()).again("n")
	print("{read(a)}\n")
end 'boundOfATemporaryGeneric'

function escapes() returns borrowed Part
	let names = other()
	let p = async whole(names).taken()
	return await p
end 'escapes'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:86:2: 'names' is lent to the coroutine of the `async` call at 85:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the scope of what that await gives, or bind a copy to a variable and pass the coroutine that variable
error E3943: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:93:2: 'names' is lent to the coroutine of the `async` call at 92:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the scope of what that await gives, or bind a copy to a variable and pass the coroutine that variable
error E3943: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:100:2: 'names' is lent to the coroutine of the `async` call at 99:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the scope of what that await gives, or bind a copy to a variable and pass the coroutine that variable
error E3943: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:107:2: 'names' is lent to the coroutine of the `async` call at 106:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the scope of what that await gives, or bind a copy to a variable and pass the coroutine that variable
error E3943: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:114:2: 'names' is lent to the coroutine of the `async` call at 113:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the scope of what that await gives, or bind a copy to a variable and pass the coroutine that variable
error E3943: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:121:2: 'names' is lent to the coroutine of the `async` call at 120:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the scope of what that await gives, or bind a copy to a variable and pass the coroutine that variable
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:129:2: 'names' is borrowed by 'v', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3943: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:129:2: 'names' is lent to the coroutine of the `async` call at 128:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the scope of what that await gives, or bind a copy to a variable and pass the coroutine that variable
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:136:2: 'names' is borrowed by 'a', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:143:2: 'names' is borrowed by 'a', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:150:2: 'names' is borrowed by 'a', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:157:2: 'names' is borrowed by 'a', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:164:2: 'names' is borrowed by 'a', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:171:2: 'names' is borrowed by 'a', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:179:2: 'names' is borrowed by 'v', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:187:2: 'names' is borrowed by 'a', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:195:2: 'names' is borrowed by 'a', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3186: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:203:2: 'names' is borrowed by 'a', which holds a borrow of it until its scope ends, so 'names' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3927: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:208:22: 'p' is the promise of what 'given' lends from this value, which ends with the statement, so an await of 'p' would read it after its end; bind the value to a variable first
error E3927: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:213:16: 'p' is the promise of what 'taken' lends from this value, which ends with the statement, so an await of 'p' would read it after its end; bind the value to a variable first
error E3927: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:218:16: 'p' is the promise of what 'again' lends from this value, which ends with the statement, so an await of 'p' would read it after its end; bind the value to a variable first
error E3927: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:223:22: 'p' is the promise of what 'noted' lends from this value, which ends with the statement, so an await of 'p' would read it after its end; bind the value to a variable first
error E3927: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:228:30: 'p' is the promise of what 'ofRecord' lends from this value, which ends with the statement, so an await of 'p' would read it after its end; bind the value to a variable first
error E3927: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:233:24: 'p' is the promise of what 'ofTuple' lends from this value, which ends with the statement, so an await of 'p' would read it after its end; bind the value to a variable first
error E3927: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:238:10: 'a' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
error E3927: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:243:10: 'a' holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and make the value from that variable
error E3926: specs/async-as-call/refused.a-change-of-the-array-of-a-view-taken-over.maxon:250:9: this value borrows 'names', which ends when the function returns, so it cannot be returned: it would outlive what it borrows; make it from a parameter the caller lends, or use it where 'names' lives
```

### A temporary that a call would change

A change of a value that ends with the call would be lost, so the direct call is refused, and so is every form of `async`. A new
function value that changes its captures is called where it is made.

<!-- test: refused.a-temporary-receiver-that-changes-itself -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Tally
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function bump(mutates self) returns Integer
		self.n = try self.n + 1 otherwise 0
		return self.n
	end 'bump'
end 'Tally'

function main() returns ExitCode
	let p = async Tally.make(1).bump()
	print("{await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/async-as-call/refused.a-temporary-receiver-that-changes-itself.maxon:18:22: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: refused.a-temporary-that-a-call-would-change -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Names = Array with String

type Tally
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function bump(mutates self) returns Integer
		self.n = try self.n + 1 otherwise 0
		return self.n
	end 'bump'
end 'Tally'

function names() returns Names
	return ["a {1}", "b {2}"]
end 'names'

function bumped(mutates tally Tally) returns Integer
	return tally.bump()
end 'bumped'

function main() returns ExitCode
	print("{Tally.make(1).bump()}\n")
	print("{await async Tally.make(1).bump()}\n")
	(async Tally.make(1).bump()).cancel()
	let p = async names().pop()
	print("{try await p otherwise "none"}\n")
	let q = async names().push("c")
	await q
	let r = async bumped(Tally.make(1))
	print("{await r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/async-as-call/refused.a-temporary-that-a-call-would-change.maxon:28:16: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
error E2013: specs/async-as-call/refused.a-temporary-that-a-call-would-change.maxon:29:28: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
error E2013: specs/async-as-call/refused.a-temporary-that-a-call-would-change.maxon:30:15: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
error E2013: specs/async-as-call/refused.a-temporary-that-a-call-would-change.maxon:31:16: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
error E2013: specs/async-as-call/refused.a-temporary-that-a-call-would-change.maxon:33:16: the 'mutates' parameter 'self' changes its argument, so pass a variable, or a field or an element of one
error E2013: specs/async-as-call/refused.a-temporary-that-a-call-would-change.maxon:35:29: the 'mutates' parameter 'tally' changes its argument, so pass a variable, or a field or an element of one
```

<!-- test: a-new-function-value-that-changes-its-captures.every-form -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Next = function() returns Integer mutates captures

type Tally
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Tally'

function step(mutates tally Tally, name String) returns Integer
	sleep(1)
	tally.n = try tally.n + 1 otherwise 0
	print("{name}\n")
	return tally.n
end 'step'

function counter(n Integer) returns Next
	let tally = Tally.make(n)
	let name = "counter {n}"
	return (function() gives step(tally, name: name)) as Next
end 'counter'

function twice(mutates next Next) returns Integer
	_ = next()
	return next()
end 'twice'

function main() returns ExitCode
	print("{counter(1)()} {await async counter(2)()}\n")
	let p = async counter(3)()
	print("{await p}\n")
	let q = async twice(counter(4))
	print("{await q}\n")
	let r = async counter(5)()
	r.cancel()
	(async twice(counter(6))).cancel()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
counter 1
counter 2
2 3
counter 3
4
counter 4
counter 4
6
```

### A frozen temporary at a parameter that reads what it holds

<!-- test: temporary-frozen-value.kept -->
The coroutine owns the frozen value, and drops it once the function has read what it holds.
```maxon
typealias Integer = int(0 to 1000)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function read(row Row) returns Integer
	return row.n
end 'read'

function main() returns ExitCode
	let p = async read(freeze(Row.make(9)))
	print("{await p}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9
```

<!-- test: temporary-frozen-value.cancelled -->
A cancel before the start drops it once.
```maxon
typealias Integer = int(0 to 1000)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function read(row Row) returns Integer
	return row.n
end 'read'

function main() returns ExitCode
	let p = async read(freeze(Row.make(9)))
	p.cancel()
	print("cancelled\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
cancelled
```

### A lazy argument that is read

The kept form reads the local that the argument reads, which is lent only to be read.

<!-- test: lazy-argument-read.both-forms -->
```maxon
function built(name String) returns String
	print("evaluating\n")
	return "built from {name}"
end 'built'

function logIt(on bool, lazy msg String)
	print("in logIt\n")
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	let name = "a name long enough to lie on the heap {1}"
	logIt(true, msg: built(name))
	await async logIt(true, msg: built(name))
	print("end\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in logIt
evaluating
built from a name long enough to lie on the heap 1
in logIt
evaluating
built from a name long enough to lie on the heap 1
end
```

<!-- test: lazy-argument-read.kept -->
```maxon
function built(name String) returns String
	print("evaluating\n")
	return "built from {name}"
end 'built'

function logIt(on bool, lazy msg String)
	print("in logIt\n")
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	let name = "a name long enough to lie on the heap {1}"
	let p = async logIt(true, msg: built(name))
	print("between {name}\n")
	await p
	print("end\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between a name long enough to lie on the heap 1
in logIt
evaluating
built from a name long enough to lie on the heap 1
end
```

### A lazy argument that is not read

Nothing of it runs, and what it would make is never made.

<!-- test: lazy-argument-not-read.both-forms -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var label as String

	static function make(n Integer) returns Self
		print("making\n")
		return Self{label: "row {n}, long enough to lie on the heap"}
	end 'make'
end 'Row'

function take(consumes row Row) returns String
	print("in take\n")
	return "took {row.label}"
end 'take'

function logIt(on bool, lazy msg String)
	print("in logIt {on}\n")
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	logIt(false, msg: take(Row.make(3)))
	await async logIt(false, msg: take(Row.make(3)))
	print("end\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in logIt false
in logIt false
end
```

<!-- test: lazy-argument-not-read.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var label as String

	static function make(n Integer) returns Self
		print("making\n")
		return Self{label: "row {n}, long enough to lie on the heap"}
	end 'make'
end 'Row'

function take(consumes row Row) returns String
	print("in take\n")
	return "took {row.label}"
end 'take'

function logIt(on bool, lazy msg String)
	print("in logIt {on}\n")
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	let p = async logIt(false, msg: take(Row.make(3)))
	print("between\n")
	await p
	print("end\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in logIt false
end
```

### A lazy parameter's default

<!-- test: lazy-argument-defaulted.both-forms -->
```maxon
function fallback() returns String
	print("in fallback\n")
	return "the fallback message, long enough to lie on the heap {1}"
end 'fallback'

function logIt(on bool, lazy msg String = fallback())
	print("in logIt {on}\n")
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	logIt(true)
	await async logIt(true)
	logIt(false)
	await async logIt(false)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in logIt true
in fallback
the fallback message, long enough to lie on the heap 1
in logIt true
in fallback
the fallback message, long enough to lie on the heap 1
in logIt false
in logIt false
```

<!-- test: lazy-argument-defaulted.kept -->
```maxon
function fallback() returns String
	print("in fallback\n")
	return "the fallback message, long enough to lie on the heap {1}"
end 'fallback'

function logIt(on bool, lazy msg String = fallback())
	print("in logIt {on}\n")
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	let p = async logIt(true)
	print("between\n")
	await p
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in logIt true
in fallback
the fallback message, long enough to lie on the heap 1
```

### A scalar that a lazy argument reads is copied at the start

<!-- test: lazy-argument-reads-the-scalar-of-the-start.kept -->
The caller changes the local before the coroutine runs, and the argument reads the value of the start.
```maxon
typealias Integer = int(i64.min to i64.max)

function logIt(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	var n = 1 as Integer
	logIt(true, msg: "direct reads {n}")
	let p = async logIt(true, msg: "kept reads {n}")
	n = 2
	print("between {n}\n")
	await p
	return 0
end 'main'
```
```exitcode
0
```
```stdout
direct reads 1
between 2
kept reads 1
```

### A lazy argument that calls a function that sleeps

<!-- test: lazy-argument-that-sleeps.both-forms -->
```maxon
function slowName() returns String
	sleep(1)
	print("in slowName\n")
	return "slow"
end 'slowName'

function logIt(on bool, lazy msg String)
	print("in logIt {on}\n")
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	logIt(true, msg: slowName())
	await async logIt(true, msg: slowName())
	print("end\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in logIt true
in slowName
slow
in logIt true
in slowName
slow
end
```

<!-- test: lazy-argument-that-sleeps.kept -->
```maxon
function slowName() returns String
	sleep(1)
	print("in slowName\n")
	return "slow"
end 'slowName'

function logIt(on bool, lazy msg String)
	print("in logIt {on}\n")
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	let p = async logIt(true, msg: slowName())
	print("between\n")
	await p
	print("end\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
in logIt true
in slowName
slow
end
```

### `Logger.info`

A method with lazy parameters and defaults. The level the logger refuses runs no argument.

<!-- test: logger-info.both-forms -->
```maxon
function expensive() returns String
	print("evaluating\n")
	return "expensive"
end 'expensive'

function main() returns ExitCode
	let log = Logger.console(options: LogOptions.create(addTime: false, addSource: false))
	log.info("shown {expensive()}")
	await async log.info("shown {expensive()}")
	log.debug("hidden {expensive()}")
	await async log.debug("hidden {expensive()}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
evaluating
level=INFO msg="shown expensive"
evaluating
level=INFO msg="shown expensive"
```

<!-- test: logger-info.kept -->
```maxon
typealias Integer = int(i64.min to i64.max)

function main() returns ExitCode
	let log = Logger.console(options: LogOptions.create(addTime: false, addSource: false))
	var n = 1 as Integer
	let p = async log.info("kept {n}")
	n = 2
	print("between {n}\n")
	await p
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between 2
level=INFO msg="kept 1"
```

### A lazy argument that reads the receiver

<!-- test: lazy-argument-reads-the-receiver.both-forms -->
```maxon
type Box
	export var name as String

	static function make() returns Self
		return Self{name: "the box, whose name lies on the heap {1}"}
	end 'make'

	function say(loud bool, lazy msg String)
		print("in say\n")
		if loud then print("{msg}\n")
	end 'say'
end 'Box'

function main() returns ExitCode
	let box = Box.make()
	box.say(true, msg: "I am {box.name}")
	await async box.say(true, msg: "I am {box.name}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in say
I am the box, whose name lies on the heap 1
in say
I am the box, whose name lies on the heap 1
```

<!-- test: lazy-argument-reads-the-receiver.kept -->
```maxon
type Box
	export var name as String

	static function make() returns Self
		return Self{name: "the box, whose name lies on the heap {1}"}
	end 'make'

	function say(loud bool, lazy msg String)
		print("in say\n")
		if loud then print("{msg}\n")
	end 'say'
end 'Box'

function main() returns ExitCode
	let box = Box.make()
	let p = async box.say(true, msg: "I am {box.name}")
	print("between {box.name}\n")
	await p
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between the box, whose name lies on the heap 1
in say
I am the box, whose name lies on the heap 1
```

### Each kind of name that a lazy argument reads

<!-- test: names.locals-of-a-loop -->
The element that a loop lends, its index, and the count of a range.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Words = Array with String

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

function main() returns ExitCode
	let words = Words from ["one, on the heap {1}", "two, on the heap {2}"]
	for (i, word) in words.enumerated() 'words'
		_ = say(true, msg: "direct {i} {word}")
		_ = await async say(true, msg: "at once {i} {word}")
		let p = async say(true, msg: "kept {i} {word}")
		print("between\n")
		_ = await p
	end 'words'
	for i in 0 upto 2 'range'
		let p = async say(true, msg: "count {i}")
		_ = await p
	end 'range'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
direct 0 one, on the heap 1
at once 0 one, on the heap 1
between
kept 0 one, on the heap 1
direct 1 two, on the heap 2
at once 1 two, on the heap 2
between
kept 1 two, on the heap 2
count 0
count 1
```

<!-- test: names.an-element-lent-to-be-changed -->
The variable of a `for mutates` is a number, which the start copies.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Numbers = Array with Integer

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

function main() returns ExitCode
	var numbers = Numbers from [1, 2]
	for mutates n in numbers 'each'
		_ = await async say(true, msg: "at once {n}")
		let p = async say(true, msg: "kept {n}")
		n = try n * 10 otherwise 0
		print("between {n}\n")
		_ = await p
	end 'each'
	for n in numbers 'after'
		print("{n}\n")
	end 'after'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
at once 1
between 10
kept 1
at once 2
between 20
kept 2
10
20
```

<!-- test: names.bindings-of-a-match -->
A payload that lies in the subject is lent, and a number is copied, so its promise may leave the arm.
```maxon
typealias Integer = int(i64.min to i64.max)

union Shape
	circle(r Integer)
	named(text String)
end 'Shape'

typealias Told = Promise with Integer

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

function finish(consumes p Told)
	print("between\n")
	_ = await p
end 'finish'

function show(shape Shape)
	match shape 'shape'
		circle(r) then finish(async say(true, msg: "a circle of {r}"))
		named(text) then _ = await async say(true, msg: "a shape named {text}")
	end 'shape'
end 'show'

function main() returns ExitCode
	show(Shape.circle(5))
	show(Shape.named("text on the heap {1}"))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
a circle of 5
a shape named text on the heap 1
```

<!-- test: names.the-error-of-a-handler -->
```maxon
typealias Integer = int(i64.min to i64.max)

union Bad implements Error
	why(text String)
end 'Bad'

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

function risky(n Integer) returns Integer throws Bad
	if n > 0 then throw Bad.why("a reason on the heap {n}")
	return n
end 'risky'

function reason(e Bad) returns String
	return match e 'e'
		why(text) gives text.clone()
	end 'e'
end 'reason'

function handled(n Integer) returns Integer
	return try risky(n) otherwise (e) 'failed'
		_ = await async say(true, msg: "at once {reason(e)}")
		let p = async say(true, msg: "kept {reason(e)} {n}")
		print("between\n")
		return await p
	end 'failed'
end 'handled'

function main() returns ExitCode
	print("{handled(3)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
at once a reason on the heap 3
between
kept a reason on the heap 3 3
1
```

<!-- test: names.self -->
`self` read by a method that only reads it, one that takes it by address to change it, and one that consumes it.
```maxon
typealias Integer = int(i64.min to i64.max)

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

type Dog
	export var tag as String
	export var legs as Integer

	static function make(n Integer) returns Self
		return Self{tag: "dog {n}, whose tag lies on the heap", legs: 4}
	end 'make'

	function named() returns String
		return "named {tag}"
	end 'named'

	function read()
		let p = async say(true, msg: "read {tag} {self.legs} {self.named()}")
		print("reading\n")
		_ = await p
	end 'read'

	function changed(mutates self)
		legs = 5
		_ = await async say(true, msg: "at once {tag} {legs}")
		let p = async say(true, msg: "kept {tag} {legs} {self.named()}")
		print("changing\n")
		_ = await p
		legs = 6
	end 'changed'

	function consumed(consumes self)
		let p = async say(true, msg: "consumed {tag} {legs}")
		print("consuming\n")
		_ = await p
	end 'consumed'
end 'Dog'

function main() returns ExitCode
	var dog = Dog.make(1)
	dog.read()
	dog.changed()
	dog.consumed()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
reading
read dog 1, whose tag lies on the heap 4 named dog 1, whose tag lies on the heap
at once dog 1, whose tag lies on the heap 5
changing
kept dog 1, whose tag lies on the heap 5 named dog 1, whose tag lies on the heap
consuming
consumed dog 1, whose tag lies on the heap 6
```

<!-- test: names.parameters -->
A number that the function was given to change is copied at the start as any other is.
```maxon
typealias Integer = int(i64.min to i64.max)

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

type Dog
	export var tag as String
	export var legs as Integer

	static function make(n Integer) returns Self
		return Self{tag: "dog {n}, whose tag lies on the heap", legs: 4}
	end 'make'
end 'Dog'

function given(n Integer, text String, dog Dog, consumes own Dog, mutates count Integer, mutates name String)
	let p = async say(true, msg: "{n} {text} {dog.tag} {own.legs} {count} {name}")
	count = 99
	print("between {count}\n")
	_ = await p
	name = "renamed {n}"
end 'given'

function main() returns ExitCode
	let dog = Dog.make(1)
	var count = 5 as Integer
	var name = "a name on the heap {1}"
	given(7, text: "a text on the heap {2}", dog: dog, own: Dog.make(2), count: count, name: name)
	print("{count} {name}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between 99
7 a text on the heap 2 dog 1, whose tag lies on the heap 4 5 a name on the heap 1
99 renamed 7
```

<!-- test: names.what-holds-memory -->
A String, a field, a number in a record held in place, an element, a view, an interface value and constants.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Numbers = Array with Integer

let limit = 41 as Integer

let greeting = "a constant"

interface Named
	function named() returns String
end 'Named'

type Point
	export var x as Integer
	export var y as Integer

	static function at(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'at'
end 'Point'

type Cat implements Named
	export var name as String
	export var spot as Point

	static function make(n Integer) returns Self
		return Self{name: "cat {n}, whose name lies on the heap", spot: Point.at(n, y: 7)}
	end 'make'

	export function named() returns String
		return "named {name}"
	end 'named'
end 'Cat'

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

function shown(value Named) returns String
	return value.named()
end 'shown'

function sum(view ArrayView with Integer) returns Integer
	var total = 0 as Integer
	for n in view 'each'
		total = try total + n otherwise 0
	end 'each'
	return total
end 'sum'

function main() returns ExitCode
	let text = "a text on the heap {1}"
	let cat = Cat.make(1)
	let point = Point.at(3, y: 4)
	let value = Cat.make(2) as Named
	let numbers = Numbers from [1, 2, 3, 4]
	let view = try numbers.slice(1, endIndex: 3) otherwise panic("range")
	if numbers.count() > 2 'some'
		let p = async say(true, msg: "{text}, {cat.name}, {cat.spot.y}, {point.x}, {numbers.get(2)}, {sum(view)}, {shown(value)}, {limit}, {greeting}")
		print("between\n")
		_ = await p
	end 'some'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
a text on the heap 1, cat 1, whose name lies on the heap, 7, 3, 3, 5, named cat 2, whose name lies on the heap, 41, a constant
```

<!-- test: names.captures -->
A closure's capture that is a number is copied out of it, so the promise may outlive the closure.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Told = Promise with Integer

typealias Starter = function(Integer) returns Told

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

type Dog
	export var tag as String
	export var legs as Integer

	static function make(n Integer) returns Self
		return Self{tag: "dog {n}, whose tag lies on the heap", legs: 4}
	end 'make'
end 'Dog'

function starter(n Integer) returns Starter
	return function(k Integer) gives async say(true, msg: "captured {n} and given {k}")
end 'starter'

function started() returns Told
	let start = starter(11)
	return start(21)
end 'started'

function lent(dog Dog) returns Integer
	let tell = function(k Integer) gives await async say(true, msg: "captured {dog.tag} and given {k}")
	return tell(12)
end 'lent'

function main() returns ExitCode
	let p = started()
	print("between\n")
	_ = await p
	_ = lent(Dog.make(1))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
captured 11 and given 21
captured dog 1, whose tag lies on the heap and given 12
```

<!-- test: names.a-capture-that-the-closure-changes -->
The closure holds the address of the number, and each start copies what it is then.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Told = Promise with Integer

typealias Act = function() returns Told mutates captures

function say(lazy msg String) returns Integer
	print("{msg}\n")
	return 1
end 'say'

function bump(mutates n Integer) returns Integer
	n = try n + 1 otherwise 0
	return n
end 'bump'

function second(k Integer, consumes p Told) returns Told
	print("bumped to {k}\n")
	return p
end 'second'

function main() returns ExitCode
	var n = 1 as Integer
	var f = (function() gives second(bump(n), p: async say("reads {n}"))) as Act
	let p = f()
	let q = f()
	print("between\n")
	_ = await p
	_ = await q
	return 0
end 'main'
```
```exitcode
0
```
```stdout
bumped to 2
bumped to 3
between
reads 2
reads 3
```

<!-- test: names.a-value-of-a-type-parameter -->
The argument calls the method that the type parameter's bound requires.
```maxon
typealias Integer = int(i64.min to i64.max)

interface Named
	function named() returns String
end 'Named'

type Cat implements Named
	export var name as String

	static function make(n Integer) returns Self
		return Self{name: "cat {n}, on the heap"}
	end 'make'

	export function named() returns String
		return "named {name}"
	end 'named'
end 'Cat'

type Rock implements Named
	export var weight as Integer

	static function make(weight Integer) returns Self
		return Self{weight: weight}
	end 'make'

	export function named() returns String
		return "a rock of {weight}"
	end 'named'
end 'Rock'

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

function tell(value T, count Integer) uses T returns Integer where T implements Named
	_ = await async say(true, msg: "at once {value.named()} {count}")
	let p = async say(true, msg: "kept {value.named()} {count}")
	print("between\n")
	return await p
end 'tell'

function main() returns ExitCode
	_ = tell(Cat.make(1), count: 2)
	_ = tell(Rock.make(3), count: 4)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
at once named cat 1, on the heap 2
between
kept named cat 1, on the heap 2
at once a rock of 3 4
between
kept a rock of 3 4
```

### What a call with lazy arguments may be

<!-- test: forms.two-lazy-parameters-and-a-default -->
Each is made where the function reads it, and only the one it reads. A default is lazy too.
```maxon
typealias Integer = int(i64.min to i64.max)

function noted(what String) returns String
	print("making {what}\n")
	return what.clone()
end 'noted'

function chosen(on bool, lazy a String, lazy b String = noted("the default")) returns String
	print("choosing\n")
	return a.clone() if on else b.clone()
end 'chosen'

function main() returns ExitCode
	let n = 3 as Integer
	let p = async chosen(true, a: noted("a {n}"), b: noted("b {n}"))
	let q = async chosen(false, a: noted("a {n}"))
	print("between\n")
	print("{await p}\n")
	print("{await q}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
choosing
making a 3
choosing
making the default
a 3
the default
```

<!-- test: forms.a-lazy-parameter-read-on-several-paths -->
```maxon
typealias Integer = int(i64.min to i64.max)

function told(n Integer, lazy msg String)
	if n > 1 'big'
		print("big {msg}\n")
	end 'big' else 'small'
		print("small {msg}\n")
	end 'small'
	print("told\n")
end 'told'

function main() returns ExitCode
	let half = 0.5
	let p = async told(3, msg: "three {half}")
	let q = async told(1, msg: "one {half}")
	print("between\n")
	await p
	await q
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
big three 0.5
told
small one 0.5
told
```

<!-- test: forms.a-lazy-argument-inside-a-lazy-argument -->
A direct call and an async call in the argument have lazy arguments of their own.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Told = Promise with Integer

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

function echoed(lazy text String) returns String
	print("echoing\n")
	return text.clone()
end 'echoed'

function awaited(consumes p Told) returns Integer
	return await p
end 'awaited'

function main() returns ExitCode
	let name = "a name on the heap {1}"
	let n = 7 as Integer
	let p = async say(true, msg: "outer {echoed("inner {name} {n}")}")
	print("between\n")
	_ = await p
	let q = async say(true, msg: "outer {awaited(async say(true, msg: "async inner {n}"))}")
	print("between\n")
	_ = await q
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
echoing
outer inner a name on the heap 1 7
between
async inner 7
outer 1
```

<!-- test: forms.results-and-errors -->
A result held in place, a tuple, a lent place and an error come back through a call whose argument is lazy.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Pair = (String, Integer)

typealias Words = Array with String

enum Bad implements Error
	no
end 'Bad'

type Point
	export var x as Integer
	export var y as Integer

	static function at(x Integer, y Integer) returns Self
		return Self{x: x, y: y}
	end 'at'
end 'Point'

function paired(on bool, lazy text String) returns Pair
	if on then return ("paired {text}", 1)
	return ("unread", 2)
end 'paired'

function placed(on bool, lazy point Point) returns Point
	if on then return point.clone()
	return Point.at(0, y: 0)
end 'placed'

function failing(on bool, lazy text String) returns String throws Bad
	if on 'on'
		print("failing {text}\n")
		throw Bad.no
	end 'on'
	return text.clone()
end 'failing'

function firstOf(words Words, lazy text String) returns borrowed String
	print("lending, {text}\n")
	if words.count() > 0 then return words.get(0)
	panic("no words")
end 'firstOf'

function main() returns ExitCode
	let n = 5 as Integer
	let pair = async paired(true, text: "text {n}")
	let (text, count) = await pair
	print("{text} {count}\n")
	let point = Point.at(3, y: 4)
	let made = async placed(true, point: Point.at(point.y, y: point.x))
	print("{(await made).x}\n")
	let lent = async placed(true, point: point)
	print("{(await lent).x}\n")
	let first = async failing(true, text: "text {n}")
	print("{try await first otherwise "caught"}\n")
	let second = async failing(false, text: "text {n}")
	print("{try await second otherwise "caught"}\n")
	let words = Words from ["the first word {n}"]
	let place = async firstOf(words, text: "text {n}")
	print("{await place}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
paired text 5 1
4
3
failing text 5
caught
text 5
lending, text 5
the first word 5
```

<!-- test: forms.a-call-in-a-parallel-loop -->
The body of the loop reads the local around it, and the coroutine reads it through the body.
```maxon
typealias Integer = int(i64.min to i64.max)

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

function main() returns ExitCode
	let name = "a name on the heap {1}"
	parallel i in 0 upto 3 'each'
		let p = async say(i < 9, msg: "in parallel {name}")
		_ = await p
	end 'each'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in parallel a name on the heap 1
in parallel a name on the heap 1
in parallel a name on the heap 1
```

### Lazy arguments beside places and temporaries

A lazy argument reads its places in the coroutine while the call holds a place beside them, or a temporary of the statement.

<!-- test: lazy-argument-beside-a-place.both-forms -->
A change of one field and a lazy read of another go together, as they do in the direct call.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Ints = Array with Integer

type Row
	export var tag as String

	static function make(tag String) returns Self
		return Self{tag: tag.clone()}
	end 'make'

	function shown(lazy message String) returns Count
		sleep(1)
		print("{self.tag}: {message}\n")
		return self.tag.byteLength()
	end 'shown'

	function renamed(mutates self, lazy label String) returns Count
		sleep(1)
		self.tag = label.clone()
		return self.tag.byteLength()
	end 'renamed'
end 'Row'

type Holder
	export var row as Row
	export var next as Row
	export var tag as String

	static function make(tag String) returns Self
		return Self{row: Row.make("row of {tag}"), next: Row.make("next of {tag}"), tag: tag.clone()}
	end 'make'

	function direct(mutates self)
		print("{self.row.shown("{self.tag}")} {self.row.renamed("{self.next.tag}")} {self.row.tag}\n")
	end 'direct'

	function atOnce(mutates self)
		print("{await async self.row.shown("{self.tag}")} {await async self.row.renamed("{self.next.tag}")} {self.row.tag}\n")
	end 'atOnce'

	function kept(mutates self)
		let p = async self.row.shown("{self.tag}")
		sleep(3)
		print("{await p}\n")
		let q = async self.row.renamed("{self.next.tag}")
		sleep(3)
		print("{await q} {self.row.tag}\n")
	end 'kept'

	function cancelled(mutates self)
		let p = async self.row.renamed("{self.next.tag}")
		p.cancel()
		print("{self.row.tag}\n")
		let q = async self.row.renamed("{self.next.tag}")
		Scheduler.yield()
		q.cancel()
		print("{self.row.tag}\n")
	end 'cancelled'
end 'Holder'

function main() returns ExitCode
	var a = Holder.make("a")
	a.direct()
	var b = Holder.make("b")
	b.atOnce()
	var c = Holder.make("c")
	c.kept()
	var d = Holder.make("d")
	d.cancelled()
	var e = Holder.make("e")
	let p = async e.row.renamed("{e.next.tag}")
	print("{await p} {e.row.tag}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
row of a: a
8 9 next of a
row of b: b
8 9 next of b
row of c: c
8
9 next of c
row of d
next of d
9 next of e
```

<!-- test: lazy-argument-beside-a-temporary.every-form -->
Each temporary moves into the coroutine, which drops it once, whether it reads the lazy argument or never starts.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Ints = Array with Integer

type Row
	export var tag as String

	static function make(tag String) returns Self
		return Self{tag: tag.clone()}
	end 'make'

	function shown(lazy message String) returns Count
		sleep(1)
		print("{self.tag}: {message}\n")
		return self.tag.byteLength()
	end 'shown'

	function renamed(mutates self, lazy label String) returns Count
		sleep(1)
		self.tag = label.clone()
		return self.tag.byteLength()
	end 'renamed'
end 'Row'

typealias Rows = Array with Row

function rows() returns Rows
	return [Row.make("first {1}"), Row.make("second {2}")]
end 'rows'

function length(text String, lazy message String = "default {rows().count()}") returns Count
	sleep(1)
	print("{message}\n")
	return text.byteLength()
end 'length'

function counted(view ArrayView with Integer, lazy message String) returns Count
	sleep(1)
	print("{message}\n")
	return view.count()
end 'counted'

function main() returns ExitCode
	let tag = "tag {rows().count()}"
	print("{length((try rows().get(0) otherwise panic("none")).tag, message: "direct {tag}")}\n")
	print("{await async length((try rows().get(0) otherwise panic("none")).tag, message: "at once {tag}")}\n")
	let element = async length((try rows().get(1) otherwise panic("none")).tag, message: "element {tag}")
	print("{await element}\n")
	let view = async counted(try ([1, 2, 3] as Ints).slice(0, endIndex: 2) otherwise panic("none"), message: "view {tag}")
	print("{await view}\n")
	let receiver = async Row.make("receiver {3}").shown("receiver {tag}")
	print("{await receiver}\n")
	let defaulted = async length(Row.make("defaulted {4}").tag)
	print("{await defaulted}\n")
	let unstarted = async length((try rows().get(1) otherwise panic("none")).tag, message: "never {tag}")
	unstarted.cancel()
	let midway = async Row.make("midway {5}").shown("{tag}")
	Scheduler.yield()
	midway.cancel()
	(async Row.make("unstarted {6}").shown("never {tag}")).cancel()
	return 0
end 'main'
```
```exitcode
0
```
```stdout
direct tag 2
7
at once tag 2
7
element tag 2
8
view tag 2
2
receiver 3: receiver tag 2
10
default 2
11
midway 5: tag 2
```

<!-- test: lazy-argument-that-reads-a-promise-a-cursor-or-a-view.every-form -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Ints = Array with Integer

type Row
	export var tag as String

	static function make(tag String) returns Self
		return Self{tag: tag.clone()}
	end 'make'

	function shown(lazy message String) returns Count
		sleep(1)
		print("{self.tag}: {message}\n")
		return self.tag.byteLength()
	end 'shown'

	function renamed(mutates self, lazy label String) returns Count
		sleep(1)
		self.tag = label.clone()
		return self.tag.byteLength()
	end 'renamed'
end 'Row'

typealias Names = Array with String

typealias Job = Promise with Integer

function work(n Integer) returns Integer
	sleep(1)
	return n
end 'work'

function finished(job Job) returns bool
	return job.isComplete()
end 'finished'

function counted(lazy view ArrayView with Integer) returns Count
	sleep(1)
	return view.count()
end 'counted'

function main() returns ExitCode
	let job = async work(4)
	sleep(3)
	let names = ["one {1}", "two {2}"] as Names
	let cursor = try names.createIterator() otherwise panic("none")
	let numbers = [1, 2, 3] as Ints
	let row = Row.make("row")
	print("{row.shown("{finished(job)} {cursor.current()}")} {counted(numbers)}\n")
	print("{await async row.shown("{finished(job)} {cursor.current()}")} {await async counted(numbers)}\n")
	let p = async row.shown("{finished(job)} {cursor.current()}")
	let q = async counted(numbers)
	let r = async counted([1, 2, 3, 4] as Ints)
	print("{await p} {await q} {await r}\n")
	(async row.shown("{finished(job)} {cursor.current()}")).cancel()
	print("{await job}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
row: true one 1
3 3
row: true one 1
3 3
row: true one 1
3 3 4
4
```

<!-- test: refused.a-change-beside-a-place-that-a-lazy-argument-reads -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Ints = Array with Integer

type Row
	export var tag as String

	static function make(tag String) returns Self
		return Self{tag: tag.clone()}
	end 'make'

	function shown(lazy message String) returns Count
		sleep(1)
		print("{self.tag}: {message}\n")
		return self.tag.byteLength()
	end 'shown'

	function renamed(mutates self, lazy label String) returns Count
		sleep(1)
		self.tag = label.clone()
		return self.tag.byteLength()
	end 'renamed'
end 'Row'

type Holder
	export var row as Row
	export var next as Row
	export var tag as String

	static function make(tag String) returns Self
		return Self{row: Row.make("row of {tag}"), next: Row.make("next of {tag}"), tag: tag.clone()}
	end 'make'

	function changesWhatIsRead(mutates self)
		let p = async self.row.shown("{self.tag}")
		self.tag = "new"
		_ = await p
	end 'changesWhatIsRead'

	function readsWhatIsChanged(mutates self)
		_ = await async self.row.renamed("{self.row.tag}")
	end 'readsWhatIsChanged'
end 'Holder'

function main() returns ExitCode
	var h = Holder.make("h")
	h.changesWhatIsRead()
	h.readsWhatIsChanged()
	let p = async h.row.renamed("{h.next.tag}")
	h.next.tag = "new"
	_ = await p
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/async-as-call/refused.a-change-beside-a-place-that-a-lazy-argument-reads.maxon:37:3: 'self' is lent to the coroutine of the `async` call at 36:11, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
error E3983: specs/async-as-call/refused.a-change-beside-a-place-that-a-lazy-argument-reads.maxon:42:24: 'self.row' is changed or taken by this call while the argument of one of its lazy parameters reads it, which the callee may run after the change; bind the lazy argument's value with 'let' before the call and pass the name
error E3102: specs/async-as-call/refused.a-change-beside-a-place-that-a-lazy-argument-reads.maxon:51:2: use of moved value 'h': it is lent to the coroutine of the `async` call at 50:10 until that promise is awaited or cancelled, so await or cancel it before this use
```

### A lazy argument that changes a place is refused in every form

<!-- test: refused.lazy-argument-that-changes -->
```maxon
typealias Integer = int(i64.min to i64.max)

function logIt(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'logIt'

function bump(mutates n Integer) returns Integer
	n = try n + 1 otherwise 0
	return n
end 'bump'

function direct()
	var n = 1 as Integer
	logIt(false, msg: "v {bump(n)}")
end 'direct'

function atOnce()
	var n = 1 as Integer
	await async logIt(false, msg: "v {bump(n)}")
end 'atOnce'

function kept()
	var n = 1 as Integer
	let p = async logIt(false, msg: "v {bump(n)}")
	await p
end 'kept'

function main() returns ExitCode
	direct()
	atOnce()
	kept()
	return 0
end 'main'
```
```maxoncstderr
error E3983: specs/async-as-call/refused.lazy-argument-that-changes.maxon:15:29: the argument of a lazy parameter runs only where the callee reads the parameter, so it may only read the caller's places, and this one passes 'n' to the 'mutates' parameter 'n'; bind the value with 'let' before the call and pass the name
error E3983: specs/async-as-call/refused.lazy-argument-that-changes.maxon:20:41: the argument of a lazy parameter runs only where the callee reads the parameter, so it may only read the caller's places, and this one passes 'n' to the 'mutates' parameter 'n'; bind the value with 'let' before the call and pass the name
error E3983: specs/async-as-call/refused.lazy-argument-that-changes.maxon:25:43: the argument of a lazy parameter runs only where the callee reads the parameter, so it may only read the caller's places, and this one passes 'n' to the 'mutates' parameter 'n'; bind the value with 'let' before the call and pass the name
```

### A lazy argument that takes a value is refused in every form

<!-- test: refused.lazy-argument-that-takes -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function take(consumes row Row) returns Integer
	return row.n
end 'take'

function logIt(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'logIt'

function direct()
	let row = Row.make(1)
	logIt(false, msg: "v {take(row)}")
end 'direct'

function atOnce()
	let row = Row.make(1)
	await async logIt(false, msg: "v {take(row)}")
end 'atOnce'

function kept()
	let row = Row.make(1)
	let p = async logIt(false, msg: "v {take(row)}")
	await p
end 'kept'

function main() returns ExitCode
	direct()
	atOnce()
	kept()
	return 0
end 'main'
```
```maxoncstderr
error E3983: specs/async-as-call/refused.lazy-argument-that-takes.maxon:22:29: the argument of a lazy parameter runs only where the callee reads the parameter, so it may only read the caller's places, and this one moves 'row' into parameter 'row'; bind the value with 'let' before the call and pass the name
error E3983: specs/async-as-call/refused.lazy-argument-that-takes.maxon:27:41: the argument of a lazy parameter runs only where the callee reads the parameter, so it may only read the caller's places, and this one moves 'row' into parameter 'row'; bind the value with 'let' before the call and pass the name
error E3983: specs/async-as-call/refused.lazy-argument-that-takes.maxon:32:43: the argument of a lazy parameter runs only where the callee reads the parameter, so it may only read the caller's places, and this one moves 'row' into parameter 'row'; bind the value with 'let' before the call and pass the name
```

### A lazy argument that awaits is refused in every form

<!-- test: refused.lazy-argument-that-awaits -->
```maxon
typealias Integer = int(i64.min to i64.max)

function slow() returns Integer
	sleep(1)
	return 7
end 'slow'

function logIt(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'logIt'

function direct()
	logIt(false, msg: "v {await async slow()}")
end 'direct'

function atOnce()
	await async logIt(false, msg: "v {await async slow()}")
end 'atOnce'

function kept()
	let p = async logIt(false, msg: "v {await async slow()}")
	await p
end 'kept'

function main() returns ExitCode
	direct()
	atOnce()
	kept()
	return 0
end 'main'
```
```maxoncstderr
error E3984: specs/async-as-call/refused.lazy-argument-that-awaits.maxon:14:24: the argument of a lazy parameter holds an 'await', which runs only where the callee reads the parameter; compute the value with 'let' before the call and pass the name
error E3984: specs/async-as-call/refused.lazy-argument-that-awaits.maxon:18:36: the argument of a lazy parameter holds an 'await', which runs only where the callee reads the parameter; compute the value with 'let' before the call and pass the name
error E3984: specs/async-as-call/refused.lazy-argument-that-awaits.maxon:22:38: the argument of a lazy parameter holds an 'await', which runs only where the callee reads the parameter; compute the value with 'let' before the call and pass the name
```

### A lazy argument that tries is refused in every form

<!-- test: refused.lazy-argument-that-tries -->
```maxon
typealias Integer = int(i64.min to i64.max)

enum Bad implements Error
	no
end 'Bad'

function risky() returns Integer throws Bad
	throw Bad.no
end 'risky'

function logIt(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'logIt'

function direct()
	logIt(false, msg: "v {try risky() otherwise 9}")
end 'direct'

function atOnce()
	await async logIt(false, msg: "v {try risky() otherwise 9}")
end 'atOnce'

function kept()
	let p = async logIt(false, msg: "v {try risky() otherwise 9}")
	await p
end 'kept'

function main() returns ExitCode
	direct()
	atOnce()
	kept()
	return 0
end 'main'
```
```maxoncstderr
error E3984: specs/async-as-call/refused.lazy-argument-that-tries.maxon:17:24: the argument of a lazy parameter holds a 'try', which runs only where the callee reads the parameter; compute the value with 'let' before the call and pass the name
error E3984: specs/async-as-call/refused.lazy-argument-that-tries.maxon:21:36: the argument of a lazy parameter holds a 'try', which runs only where the callee reads the parameter; compute the value with 'let' before the call and pass the name
error E3984: specs/async-as-call/refused.lazy-argument-that-tries.maxon:25:38: the argument of a lazy parameter holds a 'try', which runs only where the callee reads the parameter; compute the value with 'let' before the call and pass the name
```

### What a lazy parameter gives any other parameter

<!-- test: what-a-lazy-parameter-gives-lasts-until-the-await -->
What the read of a lazy parameter gives any other parameter ends with the block of the async call, after the await.
```maxon
function show(msg String)
	print("{msg}\n")
end 'show'

function kept(lazy msg String)
	let p = async show(msg)
	print("between\n")
	await p
end 'kept'

function atOnce(lazy msg String)
	await async show(msg)
end 'atOnce'

function copied(lazy msg String)
	let p = async show(msg.clone())
	await p
end 'copied'

function main() returns ExitCode
	kept("kept {1}")
	atOnce("at once {2}")
	copied("copied {3}")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
between
kept 1
at once 2
copied 3
```

<!-- test: what-a-lazy-parameter-gives.in-a-loop-a-branch-and-an-arm -->
The value ends with the innermost block, a turn of a loop or a branch, and is made only where the call is reached.
```maxon
typealias Integer = int(0 to 1000)

union Shape
	round(n Integer)
	flat
end 'Shape'

function heap(n Integer) returns String
	print("made {n}\n")
	return "a text on the heap for {n}"
end 'heap'

function show(text String)
	print("read {text}\n")
end 'show'

function inLoop(lazy text String)
	for i in 1 to 3 'each'
		print("turn {i}\n")
		if i == 2 'second'
			let p = async show(text)
			print("between\n")
			await p
			break 'each'
		end 'second'
	end 'each'
	print("after\n")
end 'inLoop'

function inBranch(on bool, lazy text String)
	if on 'on'
		let p = async show(text)
		print("between\n")
		await p
	end 'on' else 'off'
		print("off\n")
	end 'off'
	print("after\n")
end 'inBranch'

function inArm(shape Shape, lazy text String)
	match shape 'shape'
		round(_) then await async show(text)
		flat then print("flat\n")
	end 'shape'
end 'inArm'

function main() returns ExitCode
	inLoop(heap(1))
	inBranch(true, text: heap(2))
	inBranch(false, text: heap(3))
	inArm(Shape.round(4), text: heap(4))
	inArm(Shape.flat, text: heap(5))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
turn 1
turn 2
made 1
between
read a text on the heap for 1
after
made 2
between
read a text on the heap for 2
after
off
after
made 4
read a text on the heap for 4
flat
```

<!-- test: what-a-lazy-parameter-gives.where-a-failure-leaves -->
A failure of the coroutine that a `try` takes, that leaves a `try` block, or that leaves the function drops it once.
```maxon
typealias Integer = int(0 to 1000)

enum Failed implements Error
	bad
end 'Failed'

function heap(n Integer) returns String
	print("made {n}\n")
	return "a text on the heap for {n}"
end 'heap'

function show(text String)
	print("read {text}\n")
end 'show'

function check(text String, fails bool) returns Integer throws Failed
	print("checks {text}\n")
	if fails then throw Failed.bad
	return 7
end 'check'

function underTry(fails bool, lazy text String) returns Integer
	let p = async check(text, fails: fails)
	print("between\n")
	return try await p otherwise 1
end 'underTry'

function inTry(fails bool, lazy text String) returns Integer
	var n = 0 as Integer
	try 'body'
		let p = async check(text, fails: fails)
		print("between\n")
		n = await p
	end 'body' otherwise 'failed'
		print("failed\n")
	end 'failed'
	return n
end 'inTry'

function leaves(fails bool, lazy text String) returns Integer throws Failed
	let p = async show(text)
	let q = async check("other {1}", fails: fails)
	let n = try await q otherwise 'failed'
		await p
		throw Failed.bad
	end 'failed'
	await p
	return n
end 'leaves'

function passes(fails bool, lazy text String) returns Integer throws Failed
	let p = async check(text, fails: fails)
	print("between\n")
	return try await p
end 'passes'

function main() returns ExitCode
	print("{underTry(false, text: heap(6))} {underTry(true, text: heap(7))}\n")
	print("{inTry(false, text: heap(8))} {inTry(true, text: heap(9))}\n")
	print("{try leaves(false, text: heap(16)) otherwise 0} {try leaves(true, text: heap(17)) otherwise 0}\n")
	print("{try passes(false, text: heap(18)) otherwise 0} {try passes(true, text: heap(19)) otherwise 0}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
made 6
between
checks a text on the heap for 6
made 7
between
checks a text on the heap for 7
7 1
made 8
between
checks a text on the heap for 8
made 9
between
checks a text on the heap for 9
failed
7 0
made 16
read a text on the heap for 16
checks other 1
made 17
read a text on the heap for 17
checks other 1
7 0
made 18
between
checks a text on the heap for 18
made 19
between
checks a text on the heap for 19
7 0
```

<!-- test: what-a-lazy-parameter-gives.two-in-a-block-and-an-early-return -->
Two of them in one block, and a return between the start and the last await.
```maxon
typealias Integer = int(0 to 1000)

type Box
	export var name as String

	static function make(n Integer) returns Self
		print("made {n}\n")
		return Self{name: "a boxed text on the heap {n}"}
	end 'make'
end 'Box'

function heap(n Integer) returns String
	print("made {n}\n")
	return "a text on the heap for {n}"
end 'heap'

function show(text String)
	print("read {text}\n")
end 'show'

function two(lazy a String, lazy b String)
	let p = async show(a)
	let q = async show(b)
	print("between\n")
	await q
	await p
end 'two'

function early(leave bool, lazy text String) returns Integer
	let p = async show(text)
	if leave 'leaves'
		await p
		return 1
	end 'leaves'
	print("stays\n")
	await p
	return 2
end 'early'

function part(lazy box Box)
	let p = async show(box.name)
	print("between\n")
	await p
end 'part'

function main() returns ExitCode
	two(heap(10), b: heap(11))
	print("{early(true, text: heap(12))} {early(false, text: heap(13))}\n")
	part(Box.make(22))
	let kept = heap(25)
	two(kept, b: kept)
	print("{kept}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
made 10
made 11
between
read a text on the heap for 10
read a text on the heap for 11
made 12
read a text on the heap for 12
made 13
stays
read a text on the heap for 13
1 2
made 22
between
read a boxed text on the heap 22
made 25
between
read a text on the heap for 25
read a text on the heap for 25
a text on the heap for 25
```

<!-- test: what-a-lazy-parameter-gives.cancelled -->
A cancel, before the coroutine starts or after, leaves the value to its block.
```maxon
typealias Integer = int(0 to 1000)

function heap(n Integer) returns String
	print("made {n}\n")
	return "a text on the heap for {n}"
end 'heap'

function show(text String)
	print("read {text}\n")
end 'show'

function earlyCancelled(leave bool, lazy text String) returns Integer
	let p = async show(text)
	if leave 'leaves'
		p.cancel()
		return 1
	end 'leaves'
	print("stays\n")
	await p
	return 2
end 'earlyCancelled'

function cancelled(lazy text String)
	let p = async show(text)
	p.cancel()
	print("cancelled\n")
end 'cancelled'

function startedThenCancelled(lazy text String)
	let p = async show(text)
	Scheduler.yield()
	p.cancel()
	print("cancelled\n")
end 'startedThenCancelled'

function main() returns ExitCode
	print("{earlyCancelled(true, text: heap(14))} {earlyCancelled(false, text: heap(15))}\n")
	cancelled(heap(20))
	startedThenCancelled(heap(21))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
made 14
made 15
stays
read a text on the heap for 15
1 2
made 20
cancelled
made 21
read a text on the heap for 21
cancelled
```

### Refused: what a lazy argument of an async call may not read

<!-- test: refused.a-lazy-argument-that-reads-a-lazy-parameter -->
The argument that the function was given is its caller's, who makes a direct call and may read there what no coroutine may.
```maxon
typealias Integer = int(i64.min to i64.max)

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

function kept(lazy msg String)
	let p = async say(true, msg: msg)
	_ = await p
end 'kept'

function atOnce(lazy msg String)
	_ = await async say(true, msg: "at once {msg}")
end 'atOnce'

function main() returns ExitCode
	let pin = MachinePin.acquire()
	kept("held {pin.held()}")
	atOnce("held {pin.held()}")
	pin.release()
	return 0
end 'main'
```
```maxoncstderr
error E3984: specs/async-as-call/refused.a-lazy-argument-that-reads-a-lazy-parameter.maxon:10:31: the argument of a lazy parameter of `async say(…)` reads 'msg', a lazy parameter of this function: the coroutine is another green thread and would run there what the caller of this function wrote for a direct call; to run it now, before 'say' starts, write 'let m = msg.clone()', under the condition that needs it if there is one, and pass 'm'; to run it where 'say' reads it, take a function value in place of the lazy parameter: declare 'typealias Make = function() returns String', declare the parameter 'msg Make' and pass 'msg()'; or make the call without 'async'
error E3984: specs/async-as-call/refused.a-lazy-argument-that-reads-a-lazy-parameter.maxon:15:43: the argument of a lazy parameter of `async say(…)` reads 'msg', a lazy parameter of this function: the coroutine is another green thread and would run there what the caller of this function wrote for a direct call; to run it now, before 'say' starts, write 'let m = msg.clone()', under the condition that needs it if there is one, and pass 'm'; to run it where 'say' reads it, take a function value in place of the lazy parameter: declare 'typealias Make = function() returns String', declare the parameter 'msg Make' and pass 'msg()'; or make the call without 'async'
```

<!-- test: refused.a-lazy-number-that-is-passed-on -->
A lazy number is its caller's expression too, run where it is read.
```maxon
typealias Integer = int(i64.min to i64.max)

function say(on bool, lazy n Integer)
	if on then print("{n}\n")
end 'say'

function kept(lazy n Integer)
	let p = async say(true, n: n)
	await p
end 'kept'

function atOnce(lazy n Integer)
	await async say(true, n: n)
end 'atOnce'

function main() returns ExitCode
	kept(40)
	atOnce(41)
	return 0
end 'main'
```
```maxoncstderr
error E3984: specs/async-as-call/refused.a-lazy-number-that-is-passed-on.maxon:9:29: the argument of a lazy parameter of `async say(…)` reads 'n', a lazy parameter of this function: the coroutine is another green thread and would run there what the caller of this function wrote for a direct call; to run it now, before 'say' starts, write 'let m = n.clone()', under the condition that needs it if there is one, and pass 'm'; to run it where 'say' reads it, take a function value in place of the lazy parameter: declare 'typealias Make = function() returns Integer', declare the parameter 'n Make' and pass 'n()'; or make the call without 'async'
error E3984: specs/async-as-call/refused.a-lazy-number-that-is-passed-on.maxon:14:27: the argument of a lazy parameter of `async say(…)` reads 'n', a lazy parameter of this function: the coroutine is another green thread and would run there what the caller of this function wrote for a direct call; to run it now, before 'say' starts, write 'let m = n.clone()', under the condition that needs it if there is one, and pass 'm'; to run it where 'say' reads it, take a function value in place of the lazy parameter: declare 'typealias Make = function() returns Integer', declare the parameter 'n Make' and pass 'n()'; or make the call without 'async'
```

<!-- test: refused.a-lazy-parameter-read-inside-a-nested-call-of-a-lazy-argument -->
The read is refused at any depth of the argument.
```maxon
typealias Integer = int(i64.min to i64.max)

function say(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'say'

function wrapped(text String) returns String
	return "[{text}]"
end 'wrapped'

function kept(lazy msg String)
	let p = async say(true, msg: wrapped(wrapped(msg)))
	await p
end 'kept'

function atOnce(lazy msg String)
	await async say(true, msg: "at once {wrapped(msg)}")
end 'atOnce'

function main() returns ExitCode
	let pin = MachinePin.acquire()
	kept("held {pin.held()}")
	atOnce("held {pin.held()}")
	pin.release()
	return 0
end 'main'
```
```maxoncstderr
error E3984: specs/async-as-call/refused.a-lazy-parameter-read-inside-a-nested-call-of-a-lazy-argument.maxon:13:47: the argument of a lazy parameter of `async say(…)` reads 'msg', a lazy parameter of this function: the coroutine is another green thread and would run there what the caller of this function wrote for a direct call; to run it now, before 'say' starts, write 'let m = msg.clone()', under the condition that needs it if there is one, and pass 'm'; to run it where 'say' reads it, take a function value in place of the lazy parameter: declare 'typealias Make = function() returns String', declare the parameter 'msg Make' and pass 'msg()'; or make the call without 'async'
error E3984: specs/async-as-call/refused.a-lazy-parameter-read-inside-a-nested-call-of-a-lazy-argument.maxon:18:47: the argument of a lazy parameter of `async say(…)` reads 'msg', a lazy parameter of this function: the coroutine is another green thread and would run there what the caller of this function wrote for a direct call; to run it now, before 'say' starts, write 'let m = msg.clone()', under the condition that needs it if there is one, and pass 'm'; to run it where 'say' reads it, take a function value in place of the lazy parameter: declare 'typealias Make = function() returns String', declare the parameter 'msg Make' and pass 'msg()'; or make the call without 'async'
```

<!-- test: a-lazy-parameter-passed-on-under-its-condition -->
The value is made first, under the condition that needs it: made for the enabled logger only.
```maxon
function expensive(name String) returns String
	print("evaluating {name}\n")
	return "expensive {name}"
end 'expensive'

function note(log Logger, lazy msg String)
	if log.enabled(LogLevel.debug) 'wanted'
		let m = msg.clone()
		let p = async log.debug(m)
		await p
	end 'wanted'
end 'note'

function main() returns ExitCode
	let quiet = Logger.console(options: LogOptions.create(addTime: false, addSource: false))
	let loud = Logger.console(level: LogLevel.debug, options: LogOptions.create(addTime: false, addSource: false))
	note(quiet, msg: expensive("quiet"))
	note(loud, msg: expensive("loud"))
	return 0
end 'main'
```
```exitcode
0
```
```stdout
evaluating loud
level=DEBUG msg="expensive loud"
```

<!-- test: a-lazy-parameter-passed-on-as-a-value-made-first -->
The value made first is made in this function, before the call that reads it starts: 'evaluating' comes before 'in say'.
```maxon
function note(text String) returns String
	print("evaluating {text}\n")
	return "made {text}"
end 'note'

function say(on bool, lazy msg String) returns Count
	print("in say\n")
	if on then return msg.byteLength()
	return 0
end 'say'

function outer(on bool, lazy msg String) returns Count
	if not on then return 0
	let m = msg.clone()
	return await async say(on, msg: m)
end 'outer'

function main() returns ExitCode
	let who = "ann {1}"
	print("{outer(true, msg: note(who))}\n")
	print("{outer(false, msg: note(who))}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
evaluating ann 1
in say
10
0
```

<!-- test: a-function-value-in-place-of-a-lazy-parameter-passed-on -->
A function value runs where the callee reads the parameter, in the coroutine: 'evaluating' comes after 'in say', and nothing is made where it is not read.
```maxon
typealias Make = function() returns String

function note(text String) returns String
	print("evaluating {text}\n")
	return "made {text}"
end 'note'

function say(on bool, lazy msg String) returns Count
	print("in say\n")
	if on then return msg.byteLength()
	return 0
end 'say'

function outer(on bool, msg Make) returns Count
	return await async say(on, msg: msg())
end 'outer'

function kept(msg Make) returns Count
	let p = async say(true, msg: msg())
	print("started\n")
	return await p
end 'kept'

function main() returns ExitCode
	let who = "ann {1}"
	let other = "bob {2}"
	let make = function() gives note(who)
	print("{outer(true, msg: make)}\n")
	print("{outer(false, msg: function() gives note(other))}\n")
	print("{kept(make)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in say
evaluating ann 1
10
in say
0
started
in say
evaluating ann 1
10
```

<!-- test: refused.a-change-of-each-kind-of-place-that-a-lazy-argument-reads -->
A field, a number in one too, a parameter, `self`, an element's collection, a view's array, and a value moved away.
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Words = Array with String

typealias Numbers = Array with Integer

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

type Dog
	export var tag as String
	export var legs as Integer

	static function make(n Integer) returns Self
		return Self{tag: "dog {n}, whose tag lies on the heap", legs: 4}
	end 'make'
end 'Dog'

type Counter
	export var hits as Integer

	static function make() returns Self
		return Self{hits: 0}
	end 'make'

	function hit(mutates self)
		let p = async say(true, msg: "{hits}")
		hits = 5
		_ = await p
	end 'hit'
end 'Counter'

function eats(consumes dog Dog) returns Integer
	return dog.legs
end 'eats'

function feed(mutates dog Dog)
	dog.legs = 7
end 'feed'

function sum(view ArrayView with Integer) returns Integer
	return view.count()
end 'sum'

function field()
	var dog = Dog.make(1)
	let p = async say(true, msg: "{dog.legs}")
	dog.legs = 9
	_ = await p
end 'field'

function passed()
	var dog = Dog.make(1)
	let p = async say(true, msg: "{dog.tag}")
	feed(dog)
	_ = await p
end 'passed'

function moved()
	let dog = Dog.make(1)
	let p = async say(true, msg: "{dog.legs}")
	_ = eats(dog)
	_ = await p
end 'moved'

function parameter(mutates text String)
	let p = async say(true, msg: "{text}")
	text = "other"
	_ = await p
end 'parameter'

function element()
	var words = Words from ["a word {1}"]
	if words.count() > 0 'some'
		let word = words.get(0)
		let p = async say(true, msg: "{word}")
		words.push("another")
		_ = await p
	end 'some'
end 'element'

function view()
	var numbers = Numbers from [1, 2, 3]
	let part = try numbers.slice(0, endIndex: 2) otherwise panic("range")
	let p = async say(true, msg: "{sum(part)}")
	numbers.push(4)
	_ = await p
end 'view'

function main() returns ExitCode
	field()
	passed()
	moved()
	var text = "a text {1}"
	parameter(text)
	element()
	view()
	var counter = Counter.make()
	counter.hit()
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/async-as-call/refused.a-change-of-each-kind-of-place-that-a-lazy-argument-reads.maxon:31:3: 'self' is lent to the coroutine of the `async` call at 30:11, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
error E3943: specs/async-as-call/refused.a-change-of-each-kind-of-place-that-a-lazy-argument-reads.maxon:51:2: 'dog' is lent to the coroutine of the `async` call at 50:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
error E3943: specs/async-as-call/refused.a-change-of-each-kind-of-place-that-a-lazy-argument-reads.maxon:58:7: 'dog' is lent to the coroutine of the `async` call at 57:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
error E3943: specs/async-as-call/refused.a-change-of-each-kind-of-place-that-a-lazy-argument-reads.maxon:65:11: 'dog' is lent to the coroutine of the `async` call at 64:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
error E3943: specs/async-as-call/refused.a-change-of-each-kind-of-place-that-a-lazy-argument-reads.maxon:71:2: 'text' is lent to the coroutine of the `async` call at 70:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
error E3186: specs/async-as-call/refused.a-change-of-each-kind-of-place-that-a-lazy-argument-reads.maxon:80:3: 'words' is lent to 'word', and 'word' is lent to the coroutine of an `async` call until its promise is awaited, so 'words' cannot be changed or moved here; copy what 'word' is bound to with '.clone()', or change it after the last use of 'word'
error E3186: specs/async-as-call/refused.a-change-of-each-kind-of-place-that-a-lazy-argument-reads.maxon:89:2: 'numbers' is borrowed by 'part', which holds a borrow of it until its scope ends, so 'numbers' cannot be changed or moved here; change it after that scope, or end the borrowing value in a block of its own
error E3943: specs/async-as-call/refused.a-change-of-each-kind-of-place-that-a-lazy-argument-reads.maxon:89:2: 'numbers' is lent to the coroutine of the `async` call at 88:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: refused.a-promise-tied-to-what-a-lazy-argument-reads -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Told = Promise with Integer

function say(on bool, lazy msg String) returns Integer
	if on then print("{msg}\n")
	return 1
end 'say'

type Dog
	export var tag as String
	export var legs as Integer

	static function make(n Integer) returns Self
		return Self{tag: "dog {n}, whose tag lies on the heap", legs: 4}
	end 'make'
end 'Dog'

function returned(dog Dog) returns Told
	return async say(true, msg: "{dog.legs}")
end 'returned'

function inner(on bool)
	var p = async say(true, msg: "first")
	if on 'on'
		let text = "a text of the block {1}"
		_ = await p
		p = async say(true, msg: "{text}")
	end 'on'
	_ = await p
end 'inner'

function main() returns ExitCode
	_ = await returned(Dog.make(1))
	inner(true)
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/async-as-call/refused.a-promise-tied-to-what-a-lazy-argument-reads.maxon:21:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
error E3212: specs/async-as-call/refused.a-promise-tied-to-what-a-lazy-argument-reads.maxon:29:7: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

<!-- test: refused.a-change-by-another-argument-of-what-a-lazy-argument-reads -->
As in the call without `async`, the receiver and every other argument.
```maxon
typealias Integer = int(i64.min to i64.max)

type Counter
	export var hits as Integer

	static function make() returns Self
		return Self{hits: 0}
	end 'make'

	function hit(mutates self, lazy msg String)
		hits = 5
		print("{msg}\n")
	end 'hit'
end 'Counter'

function hitBy(mutates counter Counter, lazy msg String)
	counter.hits = 6
	print("{msg}\n")
end 'hitBy'

function main() returns ExitCode
	var counter = Counter.make()
	counter.hit("{counter.hits}")
	await async counter.hit("{counter.hits}")
	let p = async counter.hit("{counter.hits}")
	await p
	hitBy(counter, msg: "{counter.hits}")
	await async hitBy(counter, msg: "{counter.hits}")
	let q = async hitBy(counter, msg: "{counter.hits}")
	await q
	return 0
end 'main'
```
```maxoncstderr
error E3983: specs/async-as-call/refused.a-change-by-another-argument-of-what-a-lazy-argument-reads.maxon:24:2: 'counter' is changed or taken by this call while the argument of one of its lazy parameters reads it, which the callee may run after the change; bind the lazy argument's value with 'let' before the call and pass the name
error E3983: specs/async-as-call/refused.a-change-by-another-argument-of-what-a-lazy-argument-reads.maxon:25:14: 'counter' is changed or taken by this call while the argument of one of its lazy parameters reads it, which the callee may run after the change; bind the lazy argument's value with 'let' before the call and pass the name
error E3983: specs/async-as-call/refused.a-change-by-another-argument-of-what-a-lazy-argument-reads.maxon:26:16: 'counter' is changed or taken by this call while the argument of one of its lazy parameters reads it, which the callee may run after the change; bind the lazy argument's value with 'let' before the call and pass the name
error E3983: specs/async-as-call/refused.a-change-by-another-argument-of-what-a-lazy-argument-reads.maxon:28:8: 'counter' is changed or taken by this call while the argument of one of its lazy parameters reads it, which the callee may run after the change; bind the lazy argument's value with 'let' before the call and pass the name
error E3983: specs/async-as-call/refused.a-change-by-another-argument-of-what-a-lazy-argument-reads.maxon:29:20: 'counter' is changed or taken by this call while the argument of one of its lazy parameters reads it, which the callee may run after the change; bind the lazy argument's value with 'let' before the call and pass the name
error E3983: specs/async-as-call/refused.a-change-by-another-argument-of-what-a-lazy-argument-reads.maxon:30:22: 'counter' is changed or taken by this call while the argument of one of its lazy parameters reads it, which the callee may run after the change; bind the lazy argument's value with 'let' before the call and pass the name
```

### Refused: a closure reads what the coroutine changes

<!-- test: refused.a-closure-reads-what-the-coroutine-changes -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

type Pair
	export var left as Row

	static function make() returns Self
		return Self{left: Row.make(1)}
	end 'make'
end 'Pair'

function bump(mutates row Row) returns Integer
	row.n = try row.n + 1 otherwise 0
	return row.n
end 'bump'

function demo(mutates pair Pair)
	let read = function() gives pair.left.n
	let p = async bump(pair.left)
	print("{await p} {read()}\n")
end 'demo'

function main() returns ExitCode
	var pair = Pair.make()
	demo(pair)
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/async-as-call/refused.a-closure-reads-what-the-coroutine-changes.maxon:27:26: 'pair.left' is borrowed by 'read', a function value that lives while the coroutine of this `async` call has it, and could reach it then; bind a copy to a variable and pass the coroutine that variable, or end the function value's scope first
```

<!-- test: refused.a-closure-reads-the-receiver-the-coroutine-changes -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function bump(mutates self) returns Integer
		self.n = try self.n + 1 otherwise 0
		return self.n
	end 'bump'
end 'Row'

function demo(mutates row Row)
	let read = function() gives row.n
	let p = async row.bump()
	print("{await p} {read()}\n")
end 'demo'

function main() returns ExitCode
	var row = Row.make(1)
	demo(row)
	return 0
end 'main'
```
```maxoncstderr
error E3186: specs/async-as-call/refused.a-closure-reads-the-receiver-the-coroutine-changes.maxon:19:16: 'row.n' is borrowed by 'read', a function value that reads it when it is called, so 'row' cannot be replaced while that lives; change its fields instead, or replace it after the function value's scope ends
```

### Refused: what may be borrowed from a temporary

<!-- test: refused.a-result-that-may-borrow-a-temporary -->
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function main() returns ExitCode
	let p = async walk(numbers(8))
	let w = await p
	print("{w.current()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-as-call/refused.a-result-that-may-borrow-a-temporary.maxon:17:10: 'p' is the promise of a value that holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and start the call with that variable
```

<!-- test: refused.an-error-that-may-borrow-a-temporary -->
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

union Bad implements Error
	held(walk Walk)
end 'Bad'

function numbers(n Num) returns Nums
	return [n, 9]
end 'numbers'

function walk(items Nums) returns Walk
	return try items.createIterator() otherwise panic("no element")
end 'walk'

function check(items Nums) returns Num throws Bad
	if items.count() > 1 then throw Bad.held(walk(items))
	return 1
end 'check'

function main() returns ExitCode
	let p = async check(numbers(8))
	let r = try await p otherwise 0
	print("{r}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-as-call/refused.an-error-that-may-borrow-a-temporary.maxon:26:10: 'p' is the promise of a call whose error holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and start the call with that variable
```

<!-- test: refused.a-result-that-may-borrow-a-temporary-receiver -->
```maxon
typealias Num = int(0 to 1000000)

typealias Nums = Array with Num

typealias Walk = ArrayIterator with Num

type Shelf
	export var items as Nums

	static function make(n Num) returns Self
		return Self{items: [n, 9]}
	end 'make'

	function walk() returns Walk
		return try self.items.createIterator() otherwise panic("no element")
	end 'walk'
end 'Shelf'

function main() returns ExitCode
	let p = async Shelf.make(8).walk()
	let w = await p
	print("{w.current()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3927: specs/async-as-call/refused.a-result-that-may-borrow-a-temporary-receiver.maxon:21:10: 'p' is the promise of a value that holds a borrow of a value that ends with this statement, or of one the compiler cannot follow here; bind what it borrows to a variable first, and start the call with that variable
```

### Refused: a change of what a pending coroutine holds

<!-- test: refused.a-change-of-what-the-coroutine-reads -->
```maxon
type Row
	export var name as String

	static function make() returns Self
		return Self{name: "a row whose name lies on the heap {1}"}
	end 'make'
end 'Row'

function length(row Row) returns Count
	return row.name.byteLength()
end 'length'

function main() returns ExitCode
	var row = Row.make()
	let p = async length(row)
	row.name = "changed {2}"
	print("{await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/async-as-call/refused.a-change-of-what-the-coroutine-reads.maxon:17:2: 'row' is lent to the coroutine of the `async` call at 16:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: refused.a-use-of-what-the-coroutine-changes -->
```maxon
typealias Integer = int(i64.min to i64.max)

function bump(mutates n Integer)
	n = try n + 1 otherwise 0
end 'bump'

function main() returns ExitCode
	var n = 1 as Integer
	let p = async bump(n)
	print("{n}\n")
	await p
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/async-as-call/refused.a-use-of-what-the-coroutine-changes.maxon:11:10: use of moved value 'n': it is lent to the coroutine of the `async` call at 10:10 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: refused.a-change-of-the-receiver-the-coroutine-reads -->
```maxon
type Row
	export var name as String

	static function make() returns Self
		return Self{name: "a row whose name lies on the heap {1}"}
	end 'make'

	function length() returns Count
		return self.name.byteLength()
	end 'length'
end 'Row'

function main() returns ExitCode
	var row = Row.make()
	let p = async row.length()
	row.name = "changed {2}"
	print("{await p}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/async-as-call/refused.a-change-of-the-receiver-the-coroutine-reads.maxon:17:2: 'row' is lent to the coroutine of the `async` call at 16:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: refused.a-use-of-the-receiver-the-coroutine-changes -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make() returns Self
		return Self{n: 1}
	end 'make'

	function bump(mutates self)
		self.n = try self.n + 1 otherwise 0
	end 'bump'
end 'Row'

function main() returns ExitCode
	var row = Row.make()
	let p = async row.bump()
	print("{row.n}\n")
	await p
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/async-as-call/refused.a-use-of-the-receiver-the-coroutine-changes.maxon:19:10: use of moved value 'row': it is lent to the coroutine of the `async` call at 18:10 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: refused.a-use-of-a-collection-whose-element-the-coroutine-changes -->
An element lends its collection to the coroutine, to it alone.
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

typealias Rows = Array with Row

function bump(mutates row Row)
	row.n = try row.n + 1 otherwise 0
end 'bump'

function main() returns ExitCode
	var rows = Rows from [Row.make(1), Row.make(2)]
	let p = async bump(try rows.get(0) otherwise panic("none"))
	print("{rows.count()}\n")
	await p
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/async-as-call/refused.a-use-of-a-collection-whose-element-the-coroutine-changes.maxon:21:10: use of moved value 'rows': it is lent to the coroutine of the `async` call at 20:10 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: refused.a-use-of-self-whose-field-the-coroutine-changes -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'
end 'Row'

function bump(mutates row Row)
	row.n = try row.n + 1 otherwise 0
end 'bump'

type Holder
	export var row as Row
	export var tag as Integer

	static function make() returns Self
		return Self{row: Row.make(1), tag: 4}
	end 'make'

	function run(mutates self)
		let p = async bump(self.row)
		print("{self.tag}\n")
		await p
	end 'run'
end 'Holder'

function main() returns ExitCode
	var holder = Holder.make()
	holder.run()
	return 0
end 'main'
```
```maxoncstderr
error E3102: specs/async-as-call/refused.a-use-of-self-whose-field-the-coroutine-changes.maxon:26:11: use of moved value 'self': it is lent to the coroutine of the `async` call at 25:11 until that promise is awaited or cancelled, so await or cancel it before this use
```

<!-- test: refused.a-change-of-what-a-lazy-argument-reads -->
```maxon
function logIt(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	var name = "a name long enough to lie on the heap {1}"
	let p = async logIt(true, msg: "read {name}")
	name = "changed {2}"
	await p
	print("{name}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/async-as-call/refused.a-change-of-what-a-lazy-argument-reads.maxon:9:2: 'name' is lent to the coroutine of the `async` call at 8:10, which reads it until that promise is awaited, so it cannot be changed or moved here; change it after the await, or pass the coroutine a copy
```

<!-- test: refused.an-await-of-a-promise-that-a-coroutine-reads -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Job = Promise with Integer

function work() returns Integer
	return 7
end 'work'

function peek(p Job) returns bool
	return p.isComplete()
end 'peek'

function main() returns ExitCode
	let job = async work()
	let seen = async peek(job)
	print("{await job}\n")
	print("{await seen}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3943: specs/async-as-call/refused.an-await-of-a-promise-that-a-coroutine-reads.maxon:17:16: 'job' is lent to the coroutine of the `async` call at 16:13, which reads it until that promise is awaited, so 'job' cannot be awaited, cancelled or passed on here; await the promise of that call first
```

### Refused: a value the coroutine would own that is not `Droppable`

A cancel before the start would have to drop it.

<!-- test: refused.a-destructed-receiver -->
```maxon
typealias Code = int(0 to 999)

type Resp
	var code as Code

	static function create(code Code) returns Self
		return Self{code: code}
	end 'create'

	function fin(destructs self)
		print("fin {self.code}\n")
	end 'fin'
end 'Resp'

function main() returns ExitCode
	let r = Resp.create(1)
	let p = async r.fin()
	await p
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/async-as-call/refused.a-destructed-receiver.maxon:18:10: `async r.fin(…)` gives 'self' a 'Resp', which is not Droppable, and a cancel of the promise before the coroutine starts drops what the function was given: end the value before the call, or pass what the function needs to make it
```

<!-- test: refused.a-consumed-receiver-that-is-not-droppable -->
```maxon
type Conn
	var name as String

	static function open(name String) returns Self
		return Self{name: name.clone()}
	end 'open'

	function close(destructs self)
		print("close {self.name}\n")
	end 'close'

	function drain(destructs self) returns Count
		sleep(1)
		print("drain {self.name}\n")
		return self.name.byteLength()
	end 'drain'

	function ship(consumes self) returns Count
		self.close()
		return 1
	end 'ship'
end 'Conn'

function ended(consumes conn Conn) returns Count
	conn.close()
	return 2
end 'ended'

function receiver()
	let a = Conn.open("a")
	let p = async a.ship()
	print("{await p}\n")
end 'receiver'

function argument()
	let p = async ended(Conn.open("b"))
	print("{await p}\n")
end 'argument'

function receiverAtOnce()
	(async Conn.open("c").ship()).cancel()
end 'receiverAtOnce'

function argumentAtOnce()
	(async ended(Conn.open("d"))).cancel()
end 'argumentAtOnce'

function main() returns ExitCode
	receiver()
	argument()
	receiverAtOnce()
	argumentAtOnce()
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/async-as-call/refused.a-consumed-receiver-that-is-not-droppable.maxon:32:10: `async a.ship(…)` gives 'self' a 'Conn', which is not Droppable, and a cancel of the promise before the coroutine starts drops what the function was given: end the value before the call, or pass what the function needs to make it
error E2015: specs/async-as-call/refused.a-consumed-receiver-that-is-not-droppable.maxon:37:10: `async ended(…)` gives the parameter 'conn' a 'Conn', which is not Droppable, and a cancel of the promise before the coroutine starts drops what the function was given: end the value before the call, or pass what the function needs to make it
error E2015: specs/async-as-call/refused.a-consumed-receiver-that-is-not-droppable.maxon:42:3: `async ...ship(…)` gives 'self' a 'Conn', which is not Droppable, and a cancel of the promise before the coroutine starts drops what the function was given: end the value before the call, or pass what the function needs to make it
error E2015: specs/async-as-call/refused.a-consumed-receiver-that-is-not-droppable.maxon:46:3: `async ended(…)` gives the parameter 'conn' a 'Conn', which is not Droppable, and a cancel of the promise before the coroutine starts drops what the function was given: end the value before the call, or pass what the function needs to make it
```

<!-- test: a-value-that-is-not-droppable.awaited-at-once -->
Nothing cancels the promise of a start that its own statement awaits, whoever cancels the awaiter: the coroutine starts, and ends the value.
```maxon
type Conn
	var name as String

	static function open(name String) returns Self
		return Self{name: name.clone()}
	end 'open'

	function close(destructs self)
		print("close {self.name}\n")
	end 'close'

	function drain(destructs self) returns Count
		sleep(1)
		print("drain {self.name}\n")
		return self.name.byteLength()
	end 'drain'

	function ship(consumes self) returns Count
		self.close()
		return 1
	end 'ship'
end 'Conn'

function ended(consumes conn Conn) returns Count
	conn.close()
	return 2
end 'ended'

function inner(name String) returns Count
	let conn = Conn.open(name)
	return await async conn.drain()
end 'inner'

function main() returns ExitCode
	let a = Conn.open("a")
	await async a.close()
	let b = Conn.open("b")
	print("{await async b.ship()} {await async ended(Conn.open("c"))}\n")
	print("{await async Conn.open("d").drain()}\n")
	let started = async inner("started")
	Scheduler.yield()
	started.cancel()
	let asked = async inner("asked")
	asked.requestCancel()
	print("{await asked}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
close a
close b
close c
1 2
drain d
1
drain started
drain asked
5
```

<!-- test: refused.a-service-ended-by-its-owner-in-a-kept-promise -->
```maxon
typealias Num = int(0 to 1000)

service Tally has stopPolicy Drain
	var count as Num

	static function create() returns Self
		return Self{count: 0}
	end 'create'
end 'Tally'

function main() returns ExitCode
	let kept = spawn Tally.create()
	let p = async kept.stop()
	await p
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/async-as-call/refused.a-service-ended-by-its-owner-in-a-kept-promise.maxon:14:10: `async kept.stop(…)` gives 'self' a 'Tally.owner', which is not Droppable, and a cancel of the promise before the coroutine starts drops what the function was given: end the value before the call, or pass what the function needs to make it
```

### Refused: a `sets` argument

<!-- test: refused.a-sets-argument -->
```maxon
typealias Integer = int(i64.min to i64.max)

function fill(sets out Integer)
	out = 4
end 'fill'

function main() returns ExitCode
	var n as Integer
	let p = async fill(n)
	await p
	print("{n}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2015: specs/async-as-call/refused.a-sets-argument.maxon:10:21: an `async` call takes no argument for the `sets` parameter 'out': the coroutine gives it a value at no point the caller can see; give the variable a value first and pass it to a `mutates` parameter
```

### Refused: a value bound to its green thread

<!-- test: refused.a-receiver-bound-to-its-green-thread -->
```maxon
function main() returns ExitCode
	let pin = MachinePin.acquire()
	let held = async pin.held()
	print("{await held}\n")
	pin.release()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/async-as-call/refused.a-receiver-bound-to-its-green-thread.maxon:4:13: `async pin.held(…)` gives 'self' a 'MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it
```

<!-- test: refused.a-lazy-argument-that-reads-a-value-bound-to-its-green-thread -->
```maxon
function logIt(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'logIt'

function main() returns ExitCode
	let pin = MachinePin.acquire()
	let p = async logIt(true, msg: "held {pin.held()}")
	await p
	pin.release()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/async-as-call/refused.a-lazy-argument-that-reads-a-value-bound-to-its-green-thread.maxon:8:40: `async logIt(…)` reads 'pin' in the argument of a lazy parameter, a 'MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it
```

<!-- test: refused.a-borrow-of-a-value-bound-to-its-green-thread -->
A cursor and a view let the coroutine read what they borrow.
```maxon
typealias Pins = Array with MachinePin

function held(walk ArrayIterator with MachinePin) returns bool
	return walk.current().held()
end 'held'

function counted(view ArrayView with MachinePin) returns Count
	return view.count()
end 'counted'

function started(pins Pins) returns bool
	let p = async held(try pins.createIterator() otherwise return false)
	return await p
end 'started'

function viewed(pins Pins) returns Count
	return await async counted(pins)
end 'viewed'

function captured(pins Pins) returns bool
	let walk = try pins.createIterator() otherwise return false
	let read = function() gives walk.current().held()
	return read()
end 'captured'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/async-as-call/refused.a-borrow-of-a-value-bound-to-its-green-thread.maxon:13:10: `async held(…)` gives the parameter 'walk' a 'ArrayIterator with MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it
error E3217: specs/async-as-call/refused.a-borrow-of-a-value-bound-to-its-green-thread.maxon:18:15: `async counted(…)` gives the parameter 'view' a 'ArrayView with MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it
error E3217: specs/async-as-call/refused.a-borrow-of-a-value-bound-to-its-green-thread.maxon:23:30: the closure captures 'walk', a 'ArrayIterator with MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a closure may run on another green thread, so keep the value out of it and capture what it needs from it
```

### Refused: a `Reply`

<!-- test: refused.a-reply-as-the-receiver -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyReply = Reply with Tally

service Gate has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function ask() returns Tally throws ReplyStopped
		let pending = reply.later()
		let helper = async pending.answer(1)
		await helper
		return
	end 'ask'
end 'Gate'

function main() returns ExitCode
	let gate = spawn Gate.create()
	gate.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3222: specs/async-as-call/refused.a-reply-as-the-receiver.maxon:13:16: `async pending.answer(…)` is called on a value that can hold a Reply: a Reply never leaves the service code that holds it, and a coroutine is not holding code — a coroutine awaiting a Reply while its starter awaits the coroutine would wait on each other for ever; answer the Reply in the message that holds it, and pass the coroutine what the answer needs
```

<!-- test: refused.a-lazy-argument-that-reads-a-reply -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyReply = Reply with Tally

type Waiting
	export var tag as Tally
	export var held as TallyReply

	static function create(tag Tally, consumes held TallyReply) returns Self
		return Self{tag: tag, held: held}
	end 'create'
end 'Waiting'

function described(waiting Waiting) returns Tally
	return waiting.tag
end 'described'

function logIt(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'logIt'

service Gate has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function ask() returns Tally throws ReplyStopped
		let pending = reply.later()
		let waiting = Waiting.create(3, held: pending)
		let helper = async logIt(true, msg: "waiting {described(waiting)}")
		await helper
		return
	end 'ask'
end 'Gate'

function main() returns ExitCode
	let gate = spawn Gate.create()
	gate.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3222: specs/async-as-call/refused.a-lazy-argument-that-reads-a-reply.maxon:31:59: `async logIt(…)` reads 'waiting', which can hold a Reply, in the argument of a lazy parameter: a Reply never leaves the service code that holds it, and a coroutine is not holding code — a coroutine awaiting a Reply while its starter awaits the coroutine would wait on each other for ever; answer the Reply in the message that holds it, and pass the coroutine what the answer needs
```

<!-- test: refused.a-temporary-that-holds-a-reply-and-that-an-argument-lies-in -->
The tuple would move into the coroutine with the text in it.
```maxon
typealias Tally = int(0 to u64.max)

function show(text String)
	print("{text}\n")
end 'show'

service Gate has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function ask() returns Tally throws ReplyStopped
		let pending = reply.later()
		let shown = async show((pending, "a {1}").1)
		await shown
		return
	end 'ask'
end 'Gate'

function main() returns ExitCode
	let gate = spawn Gate.create()
	gate.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3222: specs/async-as-call/refused.a-temporary-that-holds-a-reply-and-that-an-argument-lies-in.maxon:15:21: an argument of this `async` call is made from a '(Reply with Tally, String)' that ends with the statement, so that value would move into the coroutine, and it can hold a Reply, which never leaves the service code that holds it; bind it to a variable first, and make the argument from that variable
```

### Refused: what a type parameter stands for at an instance

Generic code is held to the rules of code that names the type at each instance, at the `async` call, or at the closure that
captures the value.

<!-- test: refused.a-value-bound-to-its-green-thread-at-an-instance -->
```maxon
typealias Integer = int(i64.min to i64.max)

union Slot
	full(p MachinePin)
	empty
end 'Slot'

interface Ends
	function done(mutates self)
end 'Ends'

type Cell implements Ends
	export var slot as Slot

	static function make() returns Self
		return Self{slot: Slot.full(MachinePin.acquire())}
	end 'make'

	export function done(mutates self)
		match consumes exchange(slot, value: Slot.empty) 's'
			full(p) then p.release()
			empty then print("empty\n")
		end 's'
	end 'done'

	function close(consumes self)
		match consumes self.slot 's'
			full(p) then p.release()
			empty then print("closed\n")
		end 's'
	end 'close'
end 'Cell'

function finish(mutates s T) uses T where T implements Ends
	let p = async s.done()
	await p
end 'finish'

function direct(mutates s T) uses T where T implements Ends
	s.done()
end 'direct'

function main() returns ExitCode
	var a = Cell.make()
	direct(a)
	a.close()
	var b = Cell.make()
	finish(b)
	b.close()
	print("end\n")
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/async-as-call/refused.a-value-bound-to-its-green-thread-at-an-instance.maxon:36:10: `async s.done(…)` gives 'self' a 'Cell', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it. It is given there in the instance 'finish[Cell]', made by the use at specs/async-as-call/refused.a-value-bound-to-its-green-thread-at-an-instance.maxon:49:2, which binds 'T' to 'Cell': bind 'T' to a type that a coroutine may have, or make the call without 'async'
```

<!-- test: refused.a-lazy-read-of-a-value-bound-to-its-green-thread-at-an-instance -->
```maxon
interface Holds
	function holds() returns bool
end 'Holds'

extension MachinePin implements Holds
	export function holds() returns bool
		return self.held()
	end 'holds'
end 'MachinePin'

function say(lazy msg String)
	print("{msg}\n")
end 'say'

function ask(s T) uses T where T implements Holds
	let p = async say("pin {s.holds()}")
	await p
end 'ask'

function main() returns ExitCode
	let pin = MachinePin.acquire()
	ask(pin)
	pin.release()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/async-as-call/refused.a-lazy-read-of-a-value-bound-to-its-green-thread-at-an-instance.maxon:17:10: `async say(…)` reads 's' in the argument of a lazy parameter, a 'MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it. It is given there in the instance 'ask[MachinePin] using export', made by the use at specs/async-as-call/refused.a-lazy-read-of-a-value-bound-to-its-green-thread-at-an-instance.maxon:23:2, which binds 'T' to 'MachinePin': bind 'T' to a type that a coroutine may have, or make the call without 'async'
```

<!-- test: refused.a-reply-in-the-receiver-at-an-instance -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Tally = int(0 to u64.max)

typealias TallyReply = Reply with Tally

interface Answers
	function told() returns Tally
end 'Answers'

type Waiting implements Answers
	export var tag as Tally
	export var held as TallyReply

	static function create(tag Tally, consumes held TallyReply) returns Self
		return Self{tag: tag, held: held}
	end 'create'

	export function told() returns Tally
		return tag
	end 'told'

	function finish(consumes self)
		self.held.answer(tag)
	end 'finish'
end 'Waiting'

function ask(s T) uses T returns Tally where T implements Answers
	let p = async s.told()
	return await p
end 'ask'

service Gate has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function get() returns Tally throws ReplyStopped
		let pending = reply.later()
		let waiting = Waiting.create(3, held: pending)
		print("asked {ask(waiting)}\n")
		waiting.finish()
		return
	end 'get'
end 'Gate'

function main() returns ExitCode
	let gate = spawn Gate.create()
	let r = try await gate.handle.get() otherwise panic("x")
	print("{r}\n")
	gate.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3222: specs/async-as-call/refused.a-reply-in-the-receiver-at-an-instance.maxon:30:10: `async s.told(…)` is called on a value that can hold a Reply: a Reply never leaves the service code that holds it, and a coroutine is not holding code — a coroutine awaiting a Reply while its starter awaits the coroutine would wait on each other for ever; answer the Reply in the message that holds it, and pass the coroutine what the answer needs. It is given there in the instance 'ask[Waiting]', made by the use at specs/async-as-call/refused.a-reply-in-the-receiver-at-an-instance.maxon:42:17, which binds 'T' to 'Waiting': bind 'T' to a type that a coroutine may have, or make the call without 'async'
```

<!-- test: refused.a-reply-moved-in-at-an-instance -->
```maxon
typealias Tally = int(0 to u64.max)

function eatit(consumes s T) uses T returns Tally where T implements Droppable
	return 4
end 'eatit'

function geneat(consumes s T) uses T returns Tally where T implements Droppable
	let p = async eatit(s)
	return await p
end 'geneat'

service Gate has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function ask() returns Tally throws ReplyStopped
		let pending = reply.later()
		_ = geneat(pending)
		return
	end 'ask'
end 'Gate'

function main() returns ExitCode
	let gate = spawn Gate.create()
	let r = try await gate.handle.ask() otherwise 77
	print("{r}\n")
	gate.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3222: specs/async-as-call/refused.a-reply-moved-in-at-an-instance.maxon:9:10: `async eatit(…)` takes a parameter that can hold a Reply: a Reply never leaves the service code that holds it, and a coroutine is not holding code — a coroutine awaiting a Reply while its starter awaits the coroutine would wait on each other for ever; answer the Reply in the message that holds it, and pass the coroutine what the answer needs. It is given there in the instance 'geneat[Reply with Tally]', made by the use at specs/async-as-call/refused.a-reply-moved-in-at-an-instance.maxon:20:7, which binds 'T' to 'Reply with Tally': bind 'T' to a type that a coroutine may have, or make the call without 'async'
```

<!-- test: refused.every-way-into-a-coroutine-at-an-instance -->
The field that holds the number is read by the last lazy argument alone, and is no value bound to a green thread.
```maxon
interface Told
	function told() returns bool
end 'Told'

extension MachinePin implements Told
	export function told() returns bool
		return self.held()
	end 'told'
end 'MachinePin'

type Plain implements Told
	export var name as String

	static function make() returns Self
		return Self{name: "plain {1}"}
	end 'make'

	export function told() returns bool
		return self.name.isEmpty()
	end 'told'
end 'Plain'

type Box uses T where T implements Told
	export var value as T
	export var n as Count

	static function make(consumes value T) returns Self
		return Self{value: value, n: 3}
	end 'make'

	function taken(consumes self) returns T
		return self.value
	end 'taken'

	function field() returns bool
		return await async self.value.told()
	end 'field'

	function whole() returns bool
		let p = async self.field()
		return await p
	end 'whole'

	function lazily() returns Count
		return await async shown("{self.value.told()}")
	end 'lazily'

	function beside() returns Count
		return await async shown("{self.n}")
	end 'beside'

	function captured() returns bool
		let told = function() gives self.value.told()
		return await async told()
	end 'captured'
end 'Box'

function shown(lazy message String) returns Count
	let text = message.clone()
	print("{text}\n")
	return text.byteLength()
end 'shown'

function toldOf(value T) uses T returns bool where T implements Told
	return value.told()
end 'toldOf'

function argument(value T) uses T returns bool where T implements Told
	return await async toldOf(value)
end 'argument'

typealias Held = Box with MachinePin

function main() returns ExitCode
	let box = Held.make(MachinePin.acquire())
	print("{box.field()} {box.whole()} {box.lazily()} {box.captured()} {box.beside()}\n")
	let value = box.taken()
	print("{argument(value)}\n")
	value.release()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:37:16: `async self.value.told(…)` gives 'self' a 'MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it. It is given there in the instance '(Box with MachinePin).field using export', made by the use at specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:77:14, which binds 'T' to 'MachinePin': bind 'T' to a type that a coroutine may have, or make the call without 'async'
error E3217: specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:41:11: `async self.field(…)` gives 'self' a 'Box with MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it. It is given there in the instance '(Box with MachinePin).whole using export', made by the use at specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:77:28, which binds 'T' to 'MachinePin': bind 'T' to a type that a coroutine may have, or make the call without 'async'
error E3217: specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:46:16: `async shown(…)` reads 'self.value' in the argument of a lazy parameter, a 'MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it. It is given there in the instance '(Box with MachinePin).lazily using export', made by the use at specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:77:42, which binds 'T' to 'MachinePin': bind 'T' to a type that a coroutine may have, or make the call without 'async'
error E3217: specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:54:31: the closure captures 'self', a 'Box with MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a closure may run on another green thread, so keep the value out of it and capture what it needs from it. It is captured there in the instance '(Box with MachinePin).captured using export', made by the use at specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:77:57, which binds 'T' to 'MachinePin': bind 'T' to a type that a closure may have, or pass the value to the closure's call as an argument
error E3217: specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:70:15: `async toldOf(…)` gives the parameter 'value' a 'MachinePin', which is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; a coroutine is a green thread of its own, so keep the value on this one and pass the coroutine what it needs from it. It is given there in the instance 'argument[MachinePin] using export', made by the use at specs/async-as-call/refused.every-way-into-a-coroutine-at-an-instance.maxon:79:10, which binds 'T' to 'MachinePin': bind 'T' to a type that a coroutine may have, or make the call without 'async'
```

<!-- test: a-type-parameter-that-stands-for-what-a-coroutine-may-have -->
```maxon
interface Told
	function told() returns bool
end 'Told'

type Plain implements Told
	export var name as String

	static function make() returns Self
		return Self{name: "plain {1}"}
	end 'make'

	export function told() returns bool
		return self.name.isEmpty()
	end 'told'
end 'Plain'

type Box uses T where T implements Told
	export var value as T
	export var n as Count

	static function make(consumes value T) returns Self
		return Self{value: value, n: 3}
	end 'make'

	function taken(consumes self) returns T
		return self.value
	end 'taken'

	function field() returns bool
		return await async self.value.told()
	end 'field'

	function whole() returns bool
		let p = async self.field()
		return await p
	end 'whole'

	function lazily() returns Count
		return await async shown("{self.value.told()}")
	end 'lazily'

	function beside() returns Count
		return await async shown("{self.n}")
	end 'beside'

	function captured() returns bool
		let told = function() gives self.value.told()
		return await async told()
	end 'captured'
end 'Box'

function shown(lazy message String) returns Count
	let text = message.clone()
	print("{text}\n")
	return text.byteLength()
end 'shown'

function toldOf(value T) uses T returns bool where T implements Told
	return value.told()
end 'toldOf'

function argument(value T) uses T returns bool where T implements Told
	return await async toldOf(value)
end 'argument'

typealias Held = Box with Plain

function main() returns ExitCode
	let box = Held.make(Plain.make())
	print("{box.field()} {box.whole()} {box.lazily()} {box.captured()} {box.beside()}\n")
	let value = box.taken()
	print("{argument(value)}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
false
3
false false 5 false 1
false
```

<!-- test: refused.a-reply-put-in-an-interface-value-at-an-instance -->
```maxon
typealias Tally = int(0 to u64.max)

typealias TallyReply = Reply with Tally

interface Told requires service
	function told() returns Tally
end 'Told'

type Waiting implements Told
	export var tag as Tally
	export var held as TallyReply

	static function create(tag Tally, consumes held TallyReply) returns Self
		return Self{tag: tag, held: held}
	end 'create'

	export function told() returns Tally
		return tag
	end 'told'

	function finish(consumes self)
		self.held.answer(tag)
	end 'finish'
end 'Waiting'

function shown(value Told) returns Tally
	return value.told()
end 'shown'

function widened(value T) uses T returns Tally where T implements Told, T implements Droppable
	return await async shown(value)
end 'widened'

service Gate has stopPolicy Drain
	static function create() returns Self
		return Self{}
	end 'create'

	export function ask() returns Tally throws ReplyStopped
		let pending = reply.later()
		let waiting = Waiting.create(3, held: pending)
		print("{widened(waiting)}\n")
		waiting.finish()
		return
	end 'ask'
end 'Gate'

function main() returns ExitCode
	let gate = spawn Gate.create()
	print("{try await gate.handle.ask() otherwise 0}\n")
	gate.stop()
	return 0
end 'main'
```
```maxoncstderr
error E3222: specs/async-as-call/refused.a-reply-put-in-an-interface-value-at-an-instance.maxon:32:27: Cannot use a value of 'Waiting' as the interface type 'Told': a value that can hold a Reply cannot stand at an interface type: a Reply never leaves the service code that holds it, and an interface value carries its conformer to whatever code receives it. Keep the Reply-holding type concrete, or answer the Reply before the value is widened to 'Told'. It is put there in the instance 'widened[Waiting]', made by the use at specs/async-as-call/refused.a-reply-put-in-an-interface-value-at-an-instance.maxon:43:11, which binds 'T' to 'Waiting': bind 'T' to a type that crosses between threads, or call the method on the value itself, without the interface value
```

### Refused: what a change through an await ends

<!-- test: refused.what-was-known-before-a-change-through-an-await -->
A table replaced, or a collection emptied, through the place that an await gives ends what was known of its keys and its count, in the
code that writes it and after a call of a function that does.
```maxon
typealias NodeKey = int(0 to i64.max) implements TableKey

typealias Nodes = Table with (NodeKey, Count)

typealias Lists = Array with Nodes

type Tree
	export var direct as Nodes
	export var lists as Lists

	function table() returns borrowed Nodes
		return self.direct
	end 'table'

	function rows() returns borrowed Lists
		return self.lists
	end 'rows'
end 'Tree'

function fresh(mutates n Nodes)
	n = Nodes.create()
end 'fresh'

function clear(mutates t Tree)
	fresh(await async t.table())
end 'clear'

function clearKept(mutates t Tree)
	let p = async t.table()
	fresh(await p)
end 'clearKept'

function here(mutates t Tree) returns Count
	let k = t.direct.push(3)
	fresh(await async t.table())
	return t.direct.get(k)
end 'here'

function hereKept(mutates t Tree) returns Count
	let p = async t.table()
	let q = async t.table()
	let k = (await q).push(3)
	fresh(await p)
	return t.direct.get(k)
end 'hereKept'

function byClear(mutates t Tree) returns Count
	let k = t.direct.push(3)
	clear(t)
	return t.direct.get(k)
end 'byClear'

function byClearKept(mutates t Tree) returns Count
	let k = t.direct.push(3)
	clearKept(t)
	return t.direct.get(k)
end 'byClearKept'

function counted(mutates t Tree) returns Count
	if t.lists.count() == 0 then return 0
	(await async t.rows()).clear()
	return t.lists.get(0).count()
end 'counted'

function main() returns ExitCode
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/async-as-call/refused.what-was-known-before-a-change-through-an-await.maxon:37:21: 't.direct.get(k)' needs 'k' to be a key of 't.direct', and the range analysis does not know it here: a key is known to be a table's where its push gave it, where a 'for' over its keys() walks it, and in a function whose parameters hold one table of the key's type, which every call proves; convert any other with 'try t.direct.check(k)'
error E3057: specs/async-as-call/refused.what-was-known-before-a-change-through-an-await.maxon:45:21: 't.direct.get(k)' needs 'k' to be a key of 't.direct', and the range analysis does not know it here: a key is known to be a table's where its push gave it, where a 'for' over its keys() walks it, and in a function whose parameters hold one table of the key's type, which every call proves; convert any other with 'try t.direct.check(k)'
error E3057: specs/async-as-call/refused.what-was-known-before-a-change-through-an-await.maxon:51:21: 't.direct.get(k)' needs 'k' to be a key of 't.direct', and the range analysis does not know it here: a key is known to be a table's where its push gave it, where a 'for' over its keys() walks it, and in a function whose parameters hold one table of the key's type, which every call proves; convert any other with 'try t.direct.check(k)'
error E3057: specs/async-as-call/refused.what-was-known-before-a-change-through-an-await.maxon:57:21: 't.direct.get(k)' needs 'k' to be a key of 't.direct', and the range analysis does not know it here: a key is known to be a table's where its push gave it, where a 'for' over its keys() walks it, and in a function whose parameters hold one table of the key's type, which every call proves; convert any other with 'try t.direct.check(k)'
error E3057: specs/async-as-call/refused.what-was-known-before-a-change-through-an-await.maxon:63:20: 't.lists.get(0)' needs 0 < t.lists.count(), which is not known here: guard it with 'if 0 < t.lists.count()', or check it with 'try t.lists.get(0) otherwise …'
```

### Refused: the rules of the promise

<!-- test: refused.a-promise-of-a-method-that-is-dropped -->
```maxon
typealias Integer = int(i64.min to i64.max)

type Row
	export var n as Integer

	static function make(n Integer) returns Self
		return Self{n: n}
	end 'make'

	function spent(consumes self) returns Integer
		return self.n
	end 'spent'
end 'Row'

function main() returns ExitCode
	let row = Row.make(1)
	let p = async row.spent()
	return 0
end 'main'
```
```maxoncstderr
error E3213: specs/async-as-call/refused.a-promise-of-a-method-that-is-dropped.maxon:19:2: this drops 'p', which was never awaited, cancelled, stored or returned: `await p`, call `p.cancel()`, store it or return it
```

<!-- test: refused.a-promise-that-was-lent-the-receiver-and-is-returned -->
```maxon
typealias Integer = int(i64.min to i64.max)

typealias Job = Promise with Integer

type Row
	export var name as String

	static function make() returns Self
		return Self{name: "a row whose name lies on the heap {1}"}
	end 'make'

	function length() returns Integer
		return self.name.byteLength() as Integer
	end 'length'
end 'Row'

function start() returns Job
	let row = Row.make()
	let p = async row.length()
	return p
end 'start'

function main() returns ExitCode
	print("{await start()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3212: specs/async-as-call/refused.a-promise-that-was-lent-the-receiver-and-is-returned.maxon:21:9: the promise of this `async` call is tied to the mutable data it was given: it is awaited or cancelled and nothing else, never returned, stored, captured, sent or passed on, because the coroutine still holds the caller's data
```

### Refused: a union case, which calls no function

<!-- test: refused.a-union-case -->
```maxon
typealias Tally = int(0 to 1000)

union Move
	walk(steps Tally)
	stop
end 'Move'

function main() returns ExitCode
	let p = async Move.walk(3)
	return await p
end 'main'
```
```maxoncstderr
error E2015: specs/async-as-call/refused.a-union-case.maxon:10:16: `async Move.walk(…)` makes a case of a union and calls no function, so there is nothing for a coroutine to run: write `Move.walk(…)`, whose value needs no `async` and no `await`
```

### What an await at once gives

<!-- test: gives.a-copy-of-a-frozen-value -->
The copy of a frozen value is another owner of it, awaited at once or kept, and `share`, `thaw` and `freeze` give what they give.
```maxon
typealias Nums = Array with Count
typealias Names = Array with String

interface Named
	function name() returns String
end 'Named'

type Tag implements Named
	var text as String

	static function of(text String) returns Self
		return Self{text: "tag {text} long enough for the heap"}
	end 'of'

	function name() returns String
		return self.text.clone()
	end 'name'

end 'Tag'

type Holder
	var held as frozen with Nums

	static function of(consumes n Nums) returns Self
		return Self{held: freeze(n)}
	end 'of'

	function lent() returns borrowed frozen with Nums
		return self.held
	end 'lent'
end 'Holder'

function copyOf(x T) uses T returns T where T implements Copyable
	return await async x.clone()
end 'copyOf'

function size(f frozen with Nums) returns Count
	return f.count()
end 'size'

function contents(n Nums) returns Count
	return n.count()
end 'contents'

function main() returns ExitCode
	let a = freeze([1, 2] as Nums)
	let b = await async a.clone()
	let c = await async freeze([3, 4, 5] as Nums).clone()
	let p = async a.clone()
	let q = async freeze([3, 4, 5] as Nums).clone()
	let sh = await async share(a)
	let shk = async share(sh)
	print("{sh.count()} {(await shk).count()}\n")
	print("{b.count()} {c.count()} {(await p).count()} {(await q).count()} {a.count()}\n")
	var t = await async thaw(a)
	t.push(9)
	let k = async thaw(a)
	print("{t.count()} {(await k).count()} {await async size(a)} {await async contents(a)} {await async size(a.clone())}\n")
	let f = await async freeze([7] as Nums)
	let g = async freeze([7, 8] as Nums)
	print("{f.count()} {(await g).count()} {(await async copyOf(a)).count()} {copyOf(a).count()} {copyOf(["x"] as Names).count()}\n")
	let h = Holder.of([1, 2, 3, 4])
	let i = await async h.lent().clone()
	let j = async h.lent().clone()
	print("{i.count()} {(await j).count()} {(await async h.lent()).count()} {await async h.lent().count()}\n")
	let s = freeze("a frozen text long enough for the heap")
	print("{await async s.clone()} {await async s.byteLength()} {await async thaw(s)}\n")
	let v = freeze(Tag.of("a"))
	print("{(await async v.clone()).name()} {await async v.name()} {(await async (Tag.of("b") as Named).name())}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
2 2
2 3 2 3 2
3 2 2 2 2
1 2 2 2 1
4 4 4 4
a frozen text long enough for the heap 38 a frozen text long enough for the heap
tag a long enough for the heap tag a long enough for the heap tag b long enough for the heap
```

<!-- test: gives.a-place-to-change -->
The await of a call that lends is the place that the call lends: it is passed to a `mutates` parameter, assigned through, walked by
`for mutates` and returned as borrowed.
```maxon
typealias Ratio = float(0.0 to 100.0)
typealias Level = int(0 to 200)
typealias Words = Array with String
typealias Nums = Array with Count

type Point
	export var x as Count
	export var y as Count

	static function at(x Count, y Count) returns Self
		return Self{x: x, y: y}
	end 'at'
end 'Point'

typealias Points = Array with Point

type Shelf
	var level as Level
	var word as String
	var flag as bool
	var ratio as Ratio
	var at as Point
	var words as Words
	var points as Points

	static function make() returns Self
		return Self{level: 11, word: "a word long enough for the heap", flag: false, ratio: 1.5, at: Point.at(1, y: 2), words: ["one word that is long enough for the heap", "two"] as Words, points: [Point.at(5, y: 6)] as Points}
	end 'make'

	function lentLevel() returns borrowed Level
		return self.level
	end 'lentLevel'

	function lentWord(mutates self) returns borrowed String
		return self.word
	end 'lentWord'

	function lentFlag() returns borrowed bool
		return self.flag
	end 'lentFlag'

	function lentRatio() returns borrowed Ratio
		return self.ratio
	end 'lentRatio'

	function lentAt() returns borrowed Point
		return self.at
	end 'lentAt'

	function lentWords(mutates self) returns borrowed Words
		return self.words
	end 'lentWords'

	function element(mutates self, i Count) returns borrowed String throws ArrayError
		return try self.words.get(i)
	end 'element'

	function point(i Count) returns borrowed Point throws ArrayError
		return try self.points.get(i)
	end 'point'

	function awaitedAt() returns borrowed Point
		return await async self.lentAt()
	end 'awaitedAt'

	function awaitedFlag(mutates self) returns borrowed bool
		return await async self.lentFlag()
	end 'awaitedFlag'

	function awaitedElement(mutates self, i Count) returns borrowed String throws ArrayError
		return try await async self.element(i)
	end 'awaitedElement'

	function show()
		print("{self.level} {self.word} {self.flag} {self.ratio} {self.at.x} {self.at.y} {self.words.joined(separator: ",")}\n")
	end 'show'
end 'Shelf'

function setLevel(mutates x Level, to Level)
	x = to
end 'setLevel'

function setWord(mutates x String, to String)
	x = "{x} {to}"
end 'setWord'

function setFlag(mutates x bool)
	x = not x
end 'setFlag'

function setRatio(mutates x Ratio)
	x = 2.5
end 'setRatio'

function setPoint(mutates x Point)
	x.y = 40
end 'setPoint'

function main() returns ExitCode
	var s = Shelf.make()
	setLevel(await async s.lentLevel(), to: 42)
	setWord(await async s.lentWord(), to: "and more")
	setFlag(await async s.lentFlag())
	setRatio(await async s.lentRatio())
	setPoint(await async s.lentAt())
	(await async s.lentWords()).push("three")
	(await async s.lentAt()).x = 7
	s.show()
	setFlag(await async s.awaitedFlag())
	setPoint(s.awaitedAt())
	(await async s.awaitedAt()).x = 9
	try setWord(await async s.element(1), to: "changed") otherwise panic("none")
	try setWord(try await async s.awaitedElement(0), to: "changed too") otherwise panic("none")
	for mutates w in await async s.lentWords() 'words'
		w = "{w}!"
	end 'words'
	await async setFlag(await async s.lentFlag())
	s.show()
	setPoint(try await async s.point(0) otherwise panic("no point"))
	print("{(try s.point(0) otherwise panic("no point")).y} {await async s.lentLevel()} {(await async s.lentRatio())}\n")
	let p = async s.lentWords()
	(await p).push("kept")
	print("{s.words.count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
42 a word long enough for the heap and more true 2.5 7 40 one word that is long enough for the heap,two,three
42 a word long enough for the heap and more true 2.5 9 40 one word that is long enough for the heap changed too!,two changed!,three!
40 42 2.5
4
```

<!-- test: gives.a-place-to-change-through-a-kept-promise -->
The await of a kept promise gives the place too, but for a scalar's, whose promise holds its value.
```maxon
typealias Level = int(0 to 200)
typealias Nums = Array with Count
typealias Words = Array with String

type Shelf
	var level as Level
	var on as bool
	var cells as Nums
	var words as Words

	static function make() returns Self
		return Self{level: 11, on: false, cells: [1, 2, 3], words: ["a word long enough for the heap {1}"] as Words}
	end 'make'

	function lent() returns borrowed Level
		return self.level
	end 'lent'

	function lentOn() returns borrowed bool
		return self.on
	end 'lentOn'

	function lentCells() returns borrowed Nums
		return self.cells
	end 'lentCells'

	function changed(mutates self) returns borrowed Level
		return self.level
	end 'changed'

	function changedOn(mutates self) returns borrowed bool
		return self.on
	end 'changedOn'

	function cells2(mutates self) returns borrowed Nums
		return self.cells
	end 'cells2'
end 'Shelf'

function set(mutates x Level)
	x = 77
end 'set'

function flip(mutates x bool)
	x = not x
end 'flip'

function grow(mutates x Nums)
	x.push(9)
end 'grow'

function both(mutates x Nums, n Count) returns Count
	x.push(n)
	return x.count()
end 'both'

function main() returns ExitCode
	var s = Shelf.make()
	set(await async s.changed())
	flip(await async s.changedOn())
	let c = async s.cells2()
	grow(await c)
	let d = async s.lentCells()
	(await d).push(4)
	let e = async s.cells2()
	for mutates x in await e 'l'
		x = try x + 1 otherwise 0
	end 'l'
	let f = async s.lentCells()
	print("{both(await f, n: 3)}\n")
	print("{s.level} {s.on} {s.cells.count()} {try s.cells.get(0) otherwise 99}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
6
77 true 6 2
```

<!-- test: refused.a-change-through-what-the-call-lends-to-be-read -->
The await lends with the access that the caller has to the receiver, and the promise of a scalar that is lent to be read holds its
value.
```maxon
typealias Level = int(0 to 200)
typealias Nums = Array with Count
typealias Words = Array with String

type Shelf
	var level as Level
	var on as bool
	var cells as Nums
	var words as Words

	static function make() returns Self
		return Self{level: 11, on: false, cells: [1, 2, 3], words: ["a word long enough for the heap {1}"] as Words}
	end 'make'

	function lent() returns borrowed Level
		return self.level
	end 'lent'

	function lentOn() returns borrowed bool
		return self.on
	end 'lentOn'

	function lentCells() returns borrowed Nums
		return self.cells
	end 'lentCells'

	function changed(mutates self) returns borrowed Level
		return self.level
	end 'changed'

	function changedOn(mutates self) returns borrowed bool
		return self.on
	end 'changedOn'

	function cells2(mutates self) returns borrowed Nums
		return self.cells
	end 'cells2'
end 'Shelf'

function set(mutates x Level)
	x = 77
end 'set'

function flip(mutates x bool)
	x = not x
end 'flip'

function grow(mutates x Nums)
	x.push(9)
end 'grow'

function both(mutates x Nums, n Count) returns Count
	x.push(n)
	return x.count()
end 'both'

function main() returns ExitCode
	let s = Shelf.make()
	let c = async s.lentCells()
	(await c).clear()
	(await async s.lentCells()).clear()
	set(await async s.lent())
	s.lentCells().clear()
	var v = Shelf.make()
	let kept = async v.lent()
	set(await kept)
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/async-as-call/refused.a-change-through-what-the-call-lends-to-be-read.maxon:61:3: 'lentCells' lends with the access its caller has to 's', which may only be read here, so what it gives cannot be passed to the 'mutates' parameter 'self'; call it on a 'var' or a 'mutates' parameter to change what it lends
error E2013: specs/async-as-call/refused.a-change-through-what-the-call-lends-to-be-read.maxon:62:3: 'lentCells' lends with the access its caller has to 's', which may only be read here, so what it gives cannot be passed to the 'mutates' parameter 'self'; call it on a 'var' or a 'mutates' parameter to change what it lends
error E2013: specs/async-as-call/refused.a-change-through-what-the-call-lends-to-be-read.maxon:63:6: 'lent' lends with the access its caller has to 's', which may only be read here, so what it gives cannot be passed to the 'mutates' parameter 'x'; call it on a 'var' or a 'mutates' parameter to change what it lends
error E2013: specs/async-as-call/refused.a-change-through-what-the-call-lends-to-be-read.maxon:64:4: 'lentCells' lends with the access its caller has to 's', which may only be read here, so what it gives cannot be passed to the 'mutates' parameter 'self'; call it on a 'var' or a 'mutates' parameter to change what it lends
error E2013: specs/async-as-call/refused.a-change-through-what-the-call-lends-to-be-read.maxon:67:6: the promise of a call that lends a scalar to be read holds its value and no place, so the 'mutates' parameter 'x' cannot change it through a kept promise; await the call where it is made, as `await async f(…)`, or make the call without `async`
```

<!-- test: refused.a-change-of-what-the-await-lent -->
What the await gave holds the receiver as what the call gives does.
```maxon
typealias Level = int(0 to 200)
typealias Nums = Array with Count
typealias Words = Array with String

type Shelf
	var level as Level
	var on as bool
	var cells as Nums
	var words as Words

	static function make() returns Self
		return Self{level: 11, on: false, cells: [1, 2, 3], words: ["a word long enough for the heap {1}"] as Words}
	end 'make'

	function lent() returns borrowed Level
		return self.level
	end 'lent'

	function lentOn() returns borrowed bool
		return self.on
	end 'lentOn'

	function lentCells() returns borrowed Nums
		return self.cells
	end 'lentCells'

	function changed(mutates self) returns borrowed Level
		return self.level
	end 'changed'

	function changedOn(mutates self) returns borrowed bool
		return self.on
	end 'changedOn'

	function cells2(mutates self) returns borrowed Nums
		return self.cells
	end 'cells2'
end 'Shelf'

function set(mutates x Level)
	x = 77
end 'set'

function flip(mutates x bool)
	x = not x
end 'flip'

function grow(mutates x Nums)
	x.push(9)
end 'grow'

function both(mutates x Nums, n Count) returns Count
	x.push(n)
	return x.count()
end 'both'

function main() returns ExitCode
	set(await async Shelf.make().lent())
	set(Shelf.make().lent())
	var s = Shelf.make()
	let x = await async s.lentCells()
	(await async s.lentCells()).clear()
	print("{x.count()}\n")
	return 0
end 'main'
```
```maxoncstderr
error E2013: specs/async-as-call/refused.a-change-of-what-the-await-lent.maxon:59:6: 'lent' lends with the access its caller has to 'Shelf.make()', which may only be read here, so what it gives cannot be passed to the 'mutates' parameter 'x'; call it on a 'var' or a 'mutates' parameter to change what it lends
error E2013: specs/async-as-call/refused.a-change-of-what-the-await-lent.maxon:60:19: 'lent' lends with the access its caller has to 'Shelf.make()', which may only be read here, so what it gives cannot be passed to the 'mutates' parameter 'x'; call it on a 'var' or a 'mutates' parameter to change what it lends
error E3186: specs/async-as-call/refused.a-change-of-what-the-await-lent.maxon:63:3: 's' is lent to 'x', which is still used at line 64, so 's' cannot be changed or moved here; change it after the last use of 'x', or copy what 'x' is bound to with '.clone()' when the two may change apart; to keep one value, pass it 'mutates' to what changes it, or take it 'consumes' and hand it back
```

<!-- test: gives.what-is-known-of-a-count-and-a-key -->
What is known of the call's value is known of the await's: a count compared, the key that a push of a table gives, a new table.
```maxon
typealias Nums = Array with Count
typealias Key = int(0 to i64.max) implements TableKey
typealias Tab = Table with (Key, Count)
typealias Keys = Array with Key

type Owner
	var nodes as Tab
	var kids as Keys

	static function make() returns Self
		return Self{nodes: await async Tab.create(), kids: await async Keys.create(0)}
	end 'make'
end 'Owner'

function guarded(a Nums) returns Count
	if 1 < await async a.count() 'in'
		return a.get(1)
	end 'in'
	return 0
end 'guarded'

function named(a Nums) returns Count
	let n = await async a.count()
	var sum = 0 as Count
	for i in 0 upto n 'each'
		sum = try sum + a.get(i) otherwise 0
	end 'each'
	return sum
end 'named'

function first(a Nums) returns Count
	if await async a.isEmpty() then return 7
	return await async a.first()
end 'first'

function counted(mutates a Nums) returns Count
	a.clear()
	await async a.push(5)
	await async a.push(6)
	return a.get(1)
end 'counted'

function drained(mutates a Nums) returns Count
	var sum = 0 as Count
	while await async a.count() > 0 'left'
		sum = try sum + await async a.pop() otherwise 0
	end 'left'
	return sum
end 'drained'

function main() returns ExitCode
	print("{guarded([4, 5])} {guarded(Nums.create(0))} {named([4, 5, 6])} {first(Nums.create(0))} {first([9])}\n")
	var a = [1, 2] as Nums
	print("{counted(a)} {drained(a)} {a.count()}\n")
	var o = Owner.make()
	let k = await async o.nodes.push(3)
	o.kids.push(k)
	o.kids.push(await async o.nodes.push(4))
	print("{o.nodes.get(k)} {o.nodes.get(o.kids.get(1))}\n")
	var sum = 0 as Count
	for key in await async o.nodes.keys() 'keys'
		sum = try sum + o.nodes.get(key) otherwise 0
	end 'keys'
	print("{sum}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
5 0 15 7 9
6 11 0
3 4
7
```

<!-- test: refused.a-key-of-a-table-replaced-through-a-kept-promise -->
A change through what a promise lends replaces the table, whose keys are then unknown.
```maxon
typealias Key = int(0 to i64.max) implements TableKey
typealias Tab = Table with (Key, Count)
typealias Keys = Array with Key

function renew(mutates t Tab)
	t = Tab.create()
end 'renew'

type Owner
	var nodes as Tab

	static function make() returns Self
		return Self{nodes: Tab.create()}
	end 'make'

	function lentNodes() returns borrowed Tab
		return self.nodes
	end 'lentNodes'

	function mutNodes(mutates self) returns borrowed Tab
		return self.nodes
	end 'mutNodes'

	function reset(mutates self)
		let p = async self.lentNodes()
		renew(await p)
	end 'reset'
end 'Owner'

function main() returns ExitCode
	var o = Owner.make()
	let k = o.nodes.push(3)
	o.reset()
	print("{o.nodes.get(k)}\n")
	return 0
end 'main'
```
```maxoncstderr
error E3057: specs/async-as-call/refused.a-key-of-a-table-replaced-through-a-kept-promise.maxon:35:21: 'o.nodes.get(k)' needs 'k' to be a key of 'o.nodes', and the range analysis does not know it here: a key is known to be a table's where its push gave it, where a 'for' over its keys() walks it, and in a function whose parameters hold one table of the key's type, which every call proves; convert any other with 'try o.nodes.check(k)'
```

<!-- test: gives.the-type-that-the-place-of-the-result-needs -->
What the place of the result needs reaches the call, through a promise too.
```maxon
typealias Nums = Array with Count
typealias Settled = Promise with Nums

type Box
	var inner as Nums

	static function make() returns Self
		return Self{inner: await async Array.create(0)}
	end 'make'
end 'Box'

function size(n Nums) returns Count
	return n.count()
end 'size'

function made() returns Nums
	return await async Array.create(4)
end 'made'

function started() returns Settled
	return async Array.create(4)
end 'started'

function main() returns ExitCode
	var b = Box.make()
	b.inner = await async Array.create(8)
	b.inner.push(3)
	print("{b.inner.count()} {size(await async Array.create(0))} {made().count()} {(await started()).count()}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
9 0 4 4
```

### Cancel before the start: a consumed receiver

A warm-up round of each kind, then one of each between two readings of the live allocations. A readings' difference
says the cancel dropped what the coroutine owned: a value left is a leak (the run ends 99 too), and a value dropped twice
is what `--sanitize` reports. The method prints only where it runs.

<!-- test: cancel-before-the-start.a-consumed-receiver -->
```maxon
typealias Tag = int(0 to 1000)

type Parcel
	export var label as String

	static function make(n Tag) returns Self
		return Self{label: "parcel number {n}, long enough to lie on the heap"}
	end 'make'

	function open(consumes self) returns String
		print("in open\n")
		return "opened {self.label}"
	end 'open'
end 'Parcel'

function round(stop bool)
	let kept = Parcel.make(1)
	let p = async kept.open()
	if stop 'stop'
		p.cancel()
		let atOnce = Parcel.make(2)
		(async atOnce.open()).cancel()
	end 'stop' else 'run'
		print("{await p}\n")
	end 'run'
end 'round'

function report(phase String, before HeapCount, after HeapCount)
	if after == before 'same'
		print("{phase} balanced\n")
	end 'same' else 'moved'
		print("{phase} {after} live where {before} were\n")
	end 'moved'
end 'report'

function main() returns ExitCode
	round(true)
	round(false)
	let before = HeapStats.allocationsLive()
	round(true)
	let cancelled = HeapStats.allocationsLive()
	round(false)
	let ran = HeapStats.allocationsLive()
	report("cancelled", before: before, after: cancelled)
	report("ran", before: before, after: ran)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in open
opened parcel number 1, long enough to lie on the heap
in open
opened parcel number 1, long enough to lie on the heap
cancelled balanced
ran balanced
```

### Cancel before the start: a temporary receiver

<!-- test: cancel-before-the-start.a-temporary-receiver -->
```maxon
typealias Tag = int(0 to 1000)

type Parcel
	export var label as String

	static function make(n Tag) returns Self
		return Self{label: "parcel number {n}, long enough to lie on the heap"}
	end 'make'

	function size() returns Count
		print("in size\n")
		return self.label.byteLength()
	end 'size'
end 'Parcel'

function round(stop bool)
	let p = async Parcel.make(1).size()
	if stop 'stop'
		p.cancel()
		(async Parcel.make(2).size()).cancel()
	end 'stop' else 'run'
		print("{await p}\n")
	end 'run'
end 'round'

function report(phase String, before HeapCount, after HeapCount)
	if after == before 'same'
		print("{phase} balanced\n")
	end 'same' else 'moved'
		print("{phase} {after} live where {before} were\n")
	end 'moved'
end 'report'

function main() returns ExitCode
	round(true)
	round(false)
	let before = HeapStats.allocationsLive()
	round(true)
	let cancelled = HeapStats.allocationsLive()
	round(false)
	let ran = HeapStats.allocationsLive()
	report("cancelled", before: before, after: cancelled)
	report("ran", before: before, after: ran)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in size
47
in size
47
cancelled balanced
ran balanced
```

### Cancel before the start: a closure

The closure is the result of a call, so the coroutine owns its box and what it captured.

<!-- test: cancel-before-the-start.a-closure -->
```maxon
typealias Tag = int(0 to 1000)

typealias Told = function(Tag) returns String

function told(n Tag) returns Told
	let name = "teller number {n}, long enough to lie on the heap"
	return function(k Tag) gives "{name} says {said(k)}"
end 'told'

function said(k Tag) returns Tag
	print("in closure\n")
	return k
end 'said'

function round(stop bool)
	let p = async told(1)(5)
	if stop 'stop'
		p.cancel()
		(async told(2)(6)).cancel()
	end 'stop' else 'run'
		print("{await p}\n")
	end 'run'
end 'round'

function report(phase String, before HeapCount, after HeapCount)
	if after == before 'same'
		print("{phase} balanced\n")
	end 'same' else 'moved'
		print("{phase} {after} live where {before} were\n")
	end 'moved'
end 'report'

function main() returns ExitCode
	round(true)
	round(false)
	let before = HeapStats.allocationsLive()
	round(true)
	let cancelled = HeapStats.allocationsLive()
	round(false)
	let ran = HeapStats.allocationsLive()
	report("cancelled", before: before, after: cancelled)
	report("ran", before: before, after: ran)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in closure
teller number 1, long enough to lie on the heap says 5
in closure
teller number 1, long enough to lie on the heap says 5
cancelled balanced
ran balanced
```

### Cancel before the start: a temporary that an argument lies in

An element of an array, what a method lends, and a part of a tuple, each of a value the statement makes.

<!-- test: cancel-before-the-start.a-temporary-an-argument-lies-in -->
```maxon
typealias Tag = int(0 to 1000)

type Box
	export var name as String

	static function make(n Tag) returns Self
		return Self{name: "box number {n}, long enough to lie on the heap"}
	end 'make'

	function label() returns borrowed String
		return self.name
	end 'label'
end 'Box'

typealias Boxes = Array with Box

function boxes(n Tag) returns Boxes
	return [Box.make(n)]
end 'boxes'

function pair(n Tag) returns (String, Tag)
	return ("half number {n} of a pair, long enough to lie on the heap", n)
end 'pair'

function show(text String) returns Count
	print("in show\n")
	return text.byteLength()
end 'show'

function shown(box Box) returns Count
	print("in shown\n")
	return box.name.byteLength()
end 'shown'

function round(stop bool)
	let element = async shown(try boxes(1).get(0) otherwise panic("none"))
	if stop 'stopElement'
		element.cancel()
	end 'stopElement' else 'runElement'
		print("{await element}\n")
	end 'runElement'
	let lent = async show(Box.make(2).label())
	if stop 'stopLent'
		lent.cancel()
	end 'stopLent' else 'runLent'
		print("{await lent}\n")
	end 'runLent'
	let part = async show(pair(3).0)
	if stop 'stopPart'
		part.cancel()
	end 'stopPart' else 'runPart'
		print("{await part}\n")
	end 'runPart'
end 'round'

function report(phase String, before HeapCount, after HeapCount)
	if after == before 'same'
		print("{phase} balanced\n")
	end 'same' else 'moved'
		print("{phase} {after} live where {before} were\n")
	end 'moved'
end 'report'

function main() returns ExitCode
	round(true)
	round(false)
	let before = HeapStats.allocationsLive()
	round(true)
	let cancelled = HeapStats.allocationsLive()
	round(false)
	let ran = HeapStats.allocationsLive()
	report("cancelled", before: before, after: cancelled)
	report("ran", before: before, after: ran)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in shown
44
in show
44
in show
55
in shown
44
in show
44
in show
55
cancelled balanced
ran balanced
```

### Cancel before the start: a temporary that a view borrows

<!-- test: cancel-before-the-start.a-temporary-a-view-borrows -->
```maxon
typealias Tag = int(0 to 1000)

typealias Names = Array with String

typealias Seen = ArrayView with String

function names(n Tag) returns Names
	return ["the first name {n}, long enough to lie on the heap", "the second name {n}, long enough too"]
end 'names'

function total(v Seen) returns Count
	print("in total\n")
	return v.count()
end 'total'

function round(stop bool)
	let p = async total(try names(1).slice(0, endIndex: 2) otherwise panic("slice"))
	if stop 'stop'
		p.cancel()
		(async total(try names(2).slice(0, endIndex: 2) otherwise panic("slice"))).cancel()
	end 'stop' else 'run'
		print("{await p}\n")
	end 'run'
end 'round'

function report(phase String, before HeapCount, after HeapCount)
	if after == before 'same'
		print("{phase} balanced\n")
	end 'same' else 'moved'
		print("{phase} {after} live where {before} were\n")
	end 'moved'
end 'report'

function main() returns ExitCode
	round(true)
	round(false)
	let before = HeapStats.allocationsLive()
	round(true)
	let cancelled = HeapStats.allocationsLive()
	round(false)
	let ran = HeapStats.allocationsLive()
	report("cancelled", before: before, after: cancelled)
	report("ran", before: before, after: ran)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in total
2
in total
2
cancelled balanced
ran balanced
```

### Cancel before the start: a default

<!-- test: cancel-before-the-start.a-default -->
```maxon
typealias Tag = int(0 to 1000)

type Greeter
	export var name as String

	static function make() returns Self
		return Self{name: "the greeter, whose name lies on the heap {1}"}
	end 'make'

	function greet(extra String = made(33)) returns Count
		print("in greet\n")
		return self.name.byteLength() + extra.byteLength()
	end 'greet'
end 'Greeter'

function made(n Tag) returns String
	return "made number {n}, long enough to lie on the heap"
end 'made'

function round(stop bool)
	let greeter = Greeter.make()
	let p = async greeter.greet()
	if stop 'stop'
		p.cancel()
		(async greeter.greet()).cancel()
	end 'stop' else 'run'
		print("{await p}\n")
	end 'run'
end 'round'

function report(phase String, before HeapCount, after HeapCount)
	if after == before 'same'
		print("{phase} balanced\n")
	end 'same' else 'moved'
		print("{phase} {after} live where {before} were\n")
	end 'moved'
end 'report'

function main() returns ExitCode
	round(true)
	round(false)
	let before = HeapStats.allocationsLive()
	round(true)
	let cancelled = HeapStats.allocationsLive()
	round(false)
	let ran = HeapStats.allocationsLive()
	report("cancelled", before: before, after: cancelled)
	report("ran", before: before, after: ran)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in greet
88
in greet
88
cancelled balanced
ran balanced
```

### Cancel before the start: an unread lazy argument

What the argument reads stays the caller's, which drops it once, and what the argument would make is never made.

<!-- test: cancel-before-the-start.an-unread-lazy-argument -->
```maxon
typealias Tag = int(0 to 1000)

function made(n Tag) returns String
	print("making\n")
	return "made number {n}, long enough to lie on the heap"
end 'made'

function logIt(on bool, lazy msg String)
	print("in logIt {on}\n")
	if on then print("{msg}\n")
end 'logIt'

function round(stop bool, read bool)
	let held = "held by the caller, long enough to lie on the heap {1}"
	let p = async logIt(read, msg: "{held} and {made(2)}")
	if stop 'stop'
		p.cancel()
		(async logIt(read, msg: "{held} and {made(3)}")).cancel()
	end 'stop' else 'run'
		await p
	end 'run'
	print("{held}\n")
end 'round'

function report(phase String, before HeapCount, after HeapCount)
	if after == before 'same'
		print("{phase} balanced\n")
	end 'same' else 'moved'
		print("{phase} {after} live where {before} were\n")
	end 'moved'
end 'report'

function main() returns ExitCode
	round(true, read: true)
	round(false, read: true)
	let before = HeapStats.allocationsLive()
	round(true, read: true)
	let cancelled = HeapStats.allocationsLive()
	round(false, read: false)
	let unread = HeapStats.allocationsLive()
	round(false, read: true)
	let ran = HeapStats.allocationsLive()
	report("cancelled", before: before, after: cancelled)
	report("unread", before: before, after: unread)
	report("ran", before: before, after: ran)
	return 0
end 'main'
```
```exitcode
0
```
```stdout
held by the caller, long enough to lie on the heap 1
in logIt true
making
held by the caller, long enough to lie on the heap 1 and made number 2, long enough to lie on the heap
held by the caller, long enough to lie on the heap 1
held by the caller, long enough to lie on the heap 1
in logIt false
held by the caller, long enough to lie on the heap 1
in logIt true
making
held by the caller, long enough to lie on the heap 1 and made number 2, long enough to lie on the heap
held by the caller, long enough to lie on the heap 1
cancelled balanced
unread balanced
ran balanced
```

### Cancel before the start: a fallback made in an argument

<!-- test: cancel-before-the-start.a-fallback-made-in-an-argument -->
On a success and on a failure, in a loop: a cancel drops what moved in once, and a run does too.
```maxon
type Row
	export var label as String

	static function make(n Count) returns Self
		return Self{label: "row number {n}, long enough to lie on the heap"}
	end 'make'
end 'Row'

typealias Rows = Array with Row

function rows() returns Rows
	return [Row.make(1)]
end 'rows'

function len(s String) returns Count
	print("in len\n")
	return s.byteLength()
end 'len'

function started(at Count) returns Promise with Count
	return async len((try rows().get(at) otherwise Row.make(50)).label)
end 'started'

function round(stop bool, at Count)
	for i in 0 upto 3 'loop'
		let p = async len((try rows().get(at) otherwise Row.make(i)).label)
		let q = started(at)
		if stop 'cancel'
			p.cancel()
			q.cancel()
		end 'cancel' else 'run'
			print("{await p} {await q}\n")
		end 'run'
	end 'loop'
end 'round'

function report(phase String, before HeapCount, after HeapCount)
	if after == before 'same'
		print("{phase} balanced\n")
	end 'same' else 'moved'
		print("{phase} {after} live where {before} were\n")
	end 'moved'
end 'report'

function main() returns ExitCode
	for at in [8 as Count, 0] 'warm'
		round(true, at: at)
		round(false, at: at)
	end 'warm'
	for at in [8 as Count, 0] 'measured'
		let before = HeapStats.allocationsLive()
		round(true, at: at)
		let cancelled = HeapStats.allocationsLive()
		round(false, at: at)
		let ran = HeapStats.allocationsLive()
		report("cancelled", before: before, after: cancelled)
		report("ran", before: before, after: ran)
	end 'measured'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
in len
in len
in len
in len
in len
44 45
in len
in len
44 45
in len
in len
44 45
in len
in len
in len
in len
in len
44 44
in len
in len
44 44
in len
in len
44 44
in len
in len
in len
in len
in len
44 45
in len
in len
44 45
in len
in len
44 45
cancelled balanced
ran balanced
in len
in len
in len
in len
in len
44 44
in len
in len
44 44
in len
in len
44 44
cancelled balanced
ran balanced
```

### A panic in a method that `async` started

The coroutine's trace names the method and then the function the program wrote the `async` call in.

<!-- test: trace.a-panic-in-a-method -->
```maxon
type Door
	export var name as String

	static function make() returns Self
		return Self{name: "a door"}
	end 'make'

	function slam()
		panic("slammed {self.name}")
	end 'slam'
end 'Door'

function run()
	let door = Door.make()
	let p = async door.slam()
	print("between\n")
	await p
end 'run'

function main() returns ExitCode
	run()
	return 0
end 'main'
```
```exitcode
2
```
```stdout
between
```
```stderr
panic at trace.a-panic-in-a-method.test:10: slammed a door
Stack trace:
  in export::Door.slam
  in export::run
```

### A panic in a closure that `async` started

<!-- test: trace.a-panic-in-a-closure -->
```maxon
typealias Act = function()

function blow()
	panic("blown")
end 'blow'

function fuse() returns Act
	return function() gives blow()
end 'fuse'

function run()
	let f = fuse()
	let p = async f()
	print("between\n")
	await p
end 'run'

function main() returns ExitCode
	run()
	return 0
end 'main'
```
```exitcode
2
```
```stdout
between
```
```stderr
panic at trace.a-panic-in-a-closure.test:5: blown
Stack trace:
  in export::blow
  in export::fuse$fn0
  in export::run
```

### A panic in a lazy argument that `async` started

The argument runs inside the coroutine's start, which the trace names as the function the program wrote.

<!-- test: trace.a-panic-in-a-lazy-argument -->
```maxon
function boom(what String) returns String
	panic("boom {what}")
end 'boom'

function show(on bool, lazy msg String)
	if on then print("{msg}\n")
end 'show'

function run()
	let p = async show(true, msg: boom("lazy"))
	print("between\n")
	await p
end 'run'

function main() returns ExitCode
	run()
	return 0
end 'main'
```
```exitcode
2
```
```stdout
between
```
```stderr
panic at trace.a-panic-in-a-lazy-argument.test:3: boom lazy
Stack trace:
  in export::boom
  in export::run
```

<!-- test: refused.a-fallback-bound-to-its-green-thread-in-a-method-with-a-lazy-parameter -->
A method with a `lazy` parameter is copied into its calls, and is refused at its instance all the same: one error for both calls.
```maxon
typealias Pins = Array with MachinePin
typealias Counts = Array with Count

type Look uses T
	export var items as View
	export var label as String

	typealias View = ArrayView with T

	static function of(items View) returns Self
		return Self{items: items, label: "a look at {items.count()} items"}
	end 'of'
end 'Look'

enum Missing implements Error
	missing
end 'Missing'

function len(s String) returns Count
	print("len of '{s}'\n")
	return s.byteLength()
end 'len'

type Looker uses T
	export var items as Items

	typealias Items = Array with T
	typealias LookT = Look with T

	static function make(consumes items Items) returns Self
		return Self{items: items}
	end 'make'

	function finish(destructs self)
		self.items.dropEmpty()
	end 'finish'

	static function pick(at Count, look LookT) returns borrowed LookT throws Missing
		if at > 0 then throw Missing.missing
		return look
	end 'pick'

	function look(at Count, lazy note String)
		print(note)
		let mine = LookT.of(self.items)
		print("{len((try Self.pick(at, look: mine) otherwise LookT.of(self.items)).label)}\n")
		let p = async len((try Self.pick(at, look: mine) otherwise LookT.of(self.items)).label)
		print("{await p}\n")
	end 'look'
end 'Looker'

typealias CountLooker = Looker with Count
typealias PinLooker = Looker with MachinePin

function main() returns ExitCode
	let q = PinLooker.make(Pins.create(0))
	q.look(8, note: "eight\n")
	q.look(0, note: "zero\n")
	q.finish()
	return 0
end 'main'
```
```maxoncstderr
error E3217: specs/async-as-call/refused.a-fallback-bound-to-its-green-thread-in-a-method-with-a-lazy-parameter.maxon:48:17: an argument of this `async` call is made from a 'Look with MachinePin' that ends with the statement, so that value would move into the coroutine, and it is bound to the green thread that made it: its graph reaches '__ManagedPin', a machine pin is lifted only by the green thread that took it; bind it to a variable first, and make the argument from that variable. It is given there in the instance '(Looker with MachinePin).look'
```
